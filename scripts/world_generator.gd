extends Node2D

signal biome_changed(biome_name: String)

const WorldChunkScript = preload("res://scripts/world_chunk.gd")

@export var world_seed: int = 1337
@export var chunk_size: float = 768.0
@export var load_radius: int = 1

var _noise: FastNoiseLite
var _warp_noise_x: FastNoiseLite
var _warp_noise_y: FastNoiseLite
var _detail_noise: FastNoiseLite

var _chunks: Dictionary = {} # Vector2i -> Node2D
var _collected_crates: Dictionary = {} # String -> bool
var _last_player_chunk: Vector2i = Vector2i(999999, 999999)
var _current_biome_name: String = ""
var _player: Node2D
var _safe_zones: Array[Dictionary] = []

const BIOMES := {
	"grass": {
		"id": "grass",
		"name": "Grasslands",
		"ground": Color(0.09, 0.14, 0.10, 1.0),
		"accent": Color(0.14, 0.22, 0.15, 1.0),
		"grid": Color(0.75, 1.0, 0.78, 0.04),
		"obstacle": Color(0.24, 0.27, 0.25, 1.0),
		"obstacle_top": Color(0.34, 0.39, 0.35, 1.0),
	},
	"ruins": {
		"id": "ruins",
		"name": "Ruins",
		"ground": Color(0.11, 0.12, 0.15, 1.0),
		"accent": Color(0.17, 0.18, 0.22, 1.0),
		"grid": Color(0.85, 0.9, 1.0, 0.048),
		"obstacle": Color(0.28, 0.30, 0.35, 1.0),
		"obstacle_top": Color(0.40, 0.42, 0.48, 1.0),
	},
	"desert": {
		"id": "desert",
		"name": "Desert",
		"ground": Color(0.17, 0.13, 0.09, 1.0),
		"accent": Color(0.24, 0.18, 0.11, 1.0),
		"grid": Color(1.0, 0.88, 0.65, 0.04),
		"obstacle": Color(0.34, 0.24, 0.16, 1.0),
		"obstacle_top": Color(0.46, 0.33, 0.22, 1.0),
	},
	"frost": {
		"id": "frost",
		"name": "Frost",
		"ground": Color(0.08, 0.13, 0.18, 1.0),
		"accent": Color(0.13, 0.21, 0.29, 1.0),
		"grid": Color(0.7, 0.92, 1.0, 0.05),
		"obstacle": Color(0.25, 0.37, 0.48, 1.0),
		"obstacle_top": Color(0.40, 0.56, 0.70, 1.0),
	},
}


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = world_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.00055

	# Organic domain warp so biome borders meander naturally instead of forming blobs
	_warp_noise_x = FastNoiseLite.new()
	_warp_noise_x.seed = world_seed + 101
	_warp_noise_x.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise_x.frequency = 0.0011

	_warp_noise_y = FastNoiseLite.new()
	_warp_noise_y.seed = world_seed + 202
	_warp_noise_y.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise_y.frequency = 0.0011

	# Fine-scale ground mottling so transitions and interiors feel rich & textured
	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = world_seed + 303
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.0042

	_player = get_tree().get_first_node_in_group("player")

	# Keep the player spawn and initial test enemies free of boulders
	if is_instance_valid(_player):
		_safe_zones.append({"pos": _player.global_position, "radius": 210.0})
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			_safe_zones.append({"pos": enemy.global_position, "radius": 85.0})

	_update_chunks(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return

	_update_chunks(false)

	# Update HUD biome smoothly as player crosses blended biome borders (not just chunk edges)
	var biome := get_biome_at_world_pos(_player.global_position)
	if biome["name"] != _current_biome_name:
		_current_biome_name = biome["name"]
		biome_changed.emit(_current_biome_name)


func _update_chunks(force: bool) -> void:
	var p_pos := _player.global_position if is_instance_valid(_player) else Vector2.ZERO
	var player_chunk := _world_to_chunk(p_pos)
	if not force and player_chunk == _last_player_chunk:
		return

	_last_player_chunk = player_chunk

	var needed: Dictionary = {}
	for cy in range(player_chunk.y - load_radius, player_chunk.y + load_radius + 1):
		for cx in range(player_chunk.x - load_radius, player_chunk.x + load_radius + 1):
			var c := Vector2i(cx, cy)
			needed[c] = true
			if not _chunks.has(c):
				_load_chunk(c)

	var to_remove: Array[Vector2i] = []
	for existing in _chunks.keys():
		if not needed.has(existing):
			to_remove.append(existing)

	for key in to_remove:
		var node: Node = _chunks[key]
		if is_instance_valid(node):
			node.queue_free()
		_chunks.erase(key)

	var biome := get_biome_at_world_pos(p_pos)
	if biome["name"] != _current_biome_name:
		_current_biome_name = biome["name"]
		biome_changed.emit(_current_biome_name)


func _load_chunk(coords: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(coords.x, coords.y, world_seed))

	var chunk := Node2D.new()
	chunk.set_script(WorldChunkScript)
	chunk.name = "Chunk_%d_%d" % [coords.x, coords.y]
	add_child(chunk)
	chunk.setup(
		coords,
		chunk_size,
		self,
		rng,
		_safe_zones,
		func(key: String) -> bool: return _collected_crates.has(key),
		func(key: String) -> void: _collected_crates[key] = true
	)
	_chunks[coords] = chunk


func _world_to_chunk(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / chunk_size)), int(floor(world_pos.y / chunk_size)))


func sample_biome_value(world_pos: Vector2) -> float:
	var wx := world_pos.x + _warp_noise_x.get_noise_2d(world_pos.x, world_pos.y) * 120.0
	var wy := world_pos.y + _warp_noise_y.get_noise_2d(world_pos.x, world_pos.y) * 120.0
	return _noise.get_noise_2d(wx, wy)


func sample_ground_color(world_pos: Vector2) -> Color:
	var n := sample_biome_value(world_pos)
	var base := _blend_biome_color(n, "ground")
	var accent := _blend_biome_color(n, "accent")

	# Soft organic mottling + subtle highlight along biome transition bands
	var mottle := _detail_noise.get_noise_2d(world_pos.x, world_pos.y) * 0.5 + 0.5
	var col := base.lerp(accent, mottle * 0.42)
	var fine := (_detail_noise.get_noise_2d(world_pos.x * 2.1 + 71.0, world_pos.y * 2.1 - 37.0)) * 0.012
	col.r = clampf(col.r + fine, 0.0, 1.0)
	col.g = clampf(col.g + fine, 0.0, 1.0)
	col.b = clampf(col.b + fine, 0.0, 1.0)
	return col


func sample_biome_color(world_pos: Vector2, prop: String) -> Color:
	return _blend_biome_color(sample_biome_value(world_pos), prop)


func _blend_biome_color(n: float, prop: String) -> Color:
	# Wide smoothstep transition bands so borders mesh seamlessly
	var t_gr := smoothstep(-0.27, -0.03, n)
	var t_rd := smoothstep(0.03, 0.27, n)
	var t_df := smoothstep(0.33, 0.57, n)

	var c: Color = BIOMES["grass"][prop]
	c = c.lerp(BIOMES["ruins"][prop], t_gr)
	c = c.lerp(BIOMES["desert"][prop], t_rd)
	c = c.lerp(BIOMES["frost"][prop], t_df)
	return c


func get_biome_at_world_pos(world_pos: Vector2) -> Dictionary:
	var n := sample_biome_value(world_pos)
	if n < -0.15:
		return BIOMES["grass"]
	elif n < 0.15:
		return BIOMES["ruins"]
	elif n < 0.45:
		return BIOMES["desert"]
	else:
		return BIOMES["frost"]


func get_current_biome_name() -> String:
	return _current_biome_name
