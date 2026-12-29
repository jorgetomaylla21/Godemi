extends Node2D

signal zone_changed(zone_name: String, zone_index: int)
signal floor_state_changed(building_name: String, floor_name: String, is_inside: bool)
signal lab_hatch_activated
signal extraction_requested(alliance: String)

const WorldChunkScript = preload("res://scripts/world_chunk.gd")
const BuildingScript = preload("res://scripts/building.gd")

@export var world_seed: int = 1337
@export var chunk_size: float = 768.0
@export var load_radius: int = 1

@export var island_radius: float = 3000.0
@export var zone_1_radius: float = 650.0
@export var zone_2_radius: float = 1850.0
@export var wall_thickness: float = 92.0

var _edge_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _chunks: Dictionary = {} # Vector2i -> Node2D
var _collected_crates: Dictionary = {} # String -> bool
var _last_player_chunk: Vector2i = Vector2i(999999, 999999)
var _current_zone_name: String = ""
var _current_zone_index: int = 0
var _player: Node2D
var _safe_zones: Array[Dictionary] = []
var buildings: Array[Node2D] = []

var _boat_node: Polygon2D
var _gate_left: Polygon2D
var _gate_right: Polygon2D
var _extraction_beacon: Node2D
var _extraction_prompt: Label
var _active_alliance: String = ""
var _extraction_unlocked: bool = false
var _player_at_extraction: bool = false
var _helicopter_node: Node2D
var _heli_rotor: Node2D

const ZONES := {
	"plaza": {
		"index": 1,
		"id": "plaza",
		"name": "Center Plaza",
		"ground": Color(0.14, 0.16, 0.17, 1.0),
		"accent": Color(0.18, 0.22, 0.19, 1.0),
		"obstacle": Color(0.28, 0.30, 0.32, 1.0),
		"obstacle_top": Color(0.40, 0.43, 0.46, 1.0),
	},
	"mid_city": {
		"index": 2,
		"id": "mid_city",
		"name": "Mid-City",
		"ground": Color(0.11, 0.12, 0.14, 1.0),
		"accent": Color(0.15, 0.17, 0.20, 1.0),
		"obstacle": Color(0.26, 0.27, 0.31, 1.0),
		"obstacle_top": Color(0.37, 0.39, 0.44, 1.0),
	},
	"outer_ring": {
		"index": 3,
		"id": "outer_ring",
		"name": "Outer Ring",
		"ground": Color(0.12, 0.10, 0.11, 1.0),
		"accent": Color(0.18, 0.13, 0.13, 1.0),
		"obstacle": Color(0.29, 0.25, 0.26, 1.0),
		"obstacle_top": Color(0.42, 0.35, 0.34, 1.0),
	},
	"ocean": {
		"index": 4,
		"id": "ocean",
		"name": "Ocean",
		"ground": Color(0.04, 0.08, 0.13, 1.0),
		"accent": Color(0.06, 0.12, 0.18, 1.0),
		"obstacle": Color(0.18, 0.24, 0.30, 1.0),
		"obstacle_top": Color(0.26, 0.34, 0.42, 1.0),
	},
}


func _ready() -> void:
	_edge_noise = FastNoiseLite.new()
	_edge_noise.seed = world_seed
	_edge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_edge_noise.frequency = 0.0014

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = world_seed + 303
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.0048

	_player = get_tree().get_first_node_in_group("player")

	# Safe spawn around center plaza and initial enemies
	_safe_zones.append({"pos": Vector2.ZERO, "radius": 240.0})
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			_safe_zones.append({"pos": enemy.global_position, "radius": 90.0})

	_build_plaza_monument()
	_build_enterable_buildings()
	_build_perimeter_wall_and_landmarks()
	_update_chunks(true)


func _process(delta: float) -> void:
	if is_instance_valid(_heli_rotor):
		_heli_rotor.rotation += delta * 16.0

	if _extraction_beacon != null and _extraction_beacon.visible:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.14
		_extraction_beacon.scale = Vector2(pulse, pulse)

	if not is_instance_valid(_player):
		return

	_update_chunks(false)

	var zone := get_zone_at_world_pos(_player.global_position)
	if zone["name"] != _current_zone_name:
		_current_zone_name = zone["name"]
		_current_zone_index = zone["index"]
		zone_changed.emit(_current_zone_name, _current_zone_index)

	if _extraction_unlocked and not _active_alliance.is_empty():
		var target_pos := get_extraction_pos(_active_alliance)
		_player_at_extraction = _player.global_position.distance_to(target_pos) <= 135.0
		if _extraction_prompt != null:
			_extraction_prompt.visible = _player_at_extraction
	elif _extraction_prompt != null:
		_extraction_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if _extraction_unlocked and _player_at_extraction:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
			_extraction_unlocked = false
			if _extraction_prompt != null:
				_extraction_prompt.visible = false
			extraction_requested.emit(_active_alliance)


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

	var zone := get_zone_at_world_pos(p_pos)
	if zone["name"] != _current_zone_name:
		_current_zone_name = zone["name"]
		_current_zone_index = zone["index"]
		zone_changed.emit(_current_zone_name, _current_zone_index)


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


func sample_warped_radius(world_pos: Vector2) -> float:
	var r := world_pos.length()
	var warp := _edge_noise.get_noise_2d(world_pos.x, world_pos.y) * 85.0
	# Keep perimeter edge tight near the physical wall
	var wall_blend := clampf(1.0 - absf(r - island_radius) / 260.0, 0.0, 1.0)
	return r + warp * (1.0 - wall_blend)


func sample_ground_color(world_pos: Vector2) -> Color:
	var r := world_pos.length()
	var wr := sample_warped_radius(world_pos)

	var t_12 := smoothstep(zone_1_radius - 130.0, zone_1_radius + 130.0, wr)
	var t_23 := smoothstep(zone_2_radius - 170.0, zone_2_radius + 170.0, wr)
	var t_ocean := smoothstep(island_radius - 10.0, island_radius + 60.0, r)

	var base: Color = ZONES["plaza"]["ground"]
	base = base.lerp(ZONES["mid_city"]["ground"], t_12)
	base = base.lerp(ZONES["outer_ring"]["ground"], t_23)

	var accent: Color = ZONES["plaza"]["accent"]
	accent = accent.lerp(ZONES["mid_city"]["accent"], t_12)
	accent = accent.lerp(ZONES["outer_ring"]["accent"], t_23)

	var mottle := _detail_noise.get_noise_2d(world_pos.x, world_pos.y) * 0.5 + 0.5
	var col := base.lerp(accent, mottle * 0.45)

	# Painted ring roads and cardinal avenues inside the island
	if r < island_radius - 40.0:
		var road_mask := 0.0
		var ring_radii := [zone_1_radius, 1250.0, zone_2_radius, 2500.0]
		for rr in ring_radii:
			var d_ring := absf(r - rr)
			if d_ring < 44.0:
				road_mask = maxf(road_mask, 1.0 - smoothstep(26.0, 44.0, d_ring))

		if r > 170.0:
			var d_x := absf(world_pos.x)
			var d_y := absf(world_pos.y)
			if d_x < 48.0:
				road_mask = maxf(road_mask, 1.0 - smoothstep(30.0, 48.0, d_x))
			if d_y < 48.0:
				road_mask = maxf(road_mask, 1.0 - smoothstep(30.0, 48.0, d_y))

		if road_mask > 0.0:
			var road_color := Color(0.085, 0.09, 0.105, 1.0)
			# Subtle dashed lane marking along center of avenues
			var stripe := 0.0
			if r > 220.0 and ((absf(world_pos.x) < 2.8 and fmod(absf(world_pos.y), 48.0) < 22.0) or (absf(world_pos.y) < 2.8 and fmod(absf(world_pos.x), 48.0) < 22.0)):
				stripe = 0.25
			col = col.lerp(road_color, road_mask * 0.82)
			if stripe > 0.0:
				col = col.lerp(Color(0.88, 0.78, 0.42, 1.0), stripe)

	# Blend cleanly into dark ocean water beyond the perimeter wall
	if t_ocean > 0.0:
		var wave := sin(r * 0.045) * 0.5 + 0.5
		var ocean_col: Color = ZONES["ocean"]["ground"].lerp(ZONES["ocean"]["accent"], wave * 0.45)
		col = col.lerp(ocean_col, t_ocean)

	return col


func sample_zone_color(world_pos: Vector2, prop: String) -> Color:
	var wr := sample_warped_radius(world_pos)
	var t_12 := smoothstep(zone_1_radius - 130.0, zone_1_radius + 130.0, wr)
	var t_23 := smoothstep(zone_2_radius - 170.0, zone_2_radius + 170.0, wr)

	var c: Color = ZONES["plaza"][prop]
	c = c.lerp(ZONES["mid_city"][prop], t_12)
	c = c.lerp(ZONES["outer_ring"][prop], t_23)
	return c


func get_zone_at_world_pos(world_pos: Vector2) -> Dictionary:
	var r := world_pos.length()
	if r >= island_radius:
		return ZONES["ocean"]
	var wr := sample_warped_radius(world_pos)
	if wr < zone_1_radius:
		return ZONES["plaza"]
	elif wr < zone_2_radius:
		return ZONES["mid_city"]
	else:
		return ZONES["outer_ring"]


func get_zone_index_at(world_pos: Vector2) -> int:
	return get_zone_at_world_pos(world_pos)["index"]


func get_current_zone_name() -> String:
	return _current_zone_name


func is_on_road(world_pos: Vector2) -> bool:
	var r := world_pos.length()
	if r > island_radius - 120.0:
		return true
	if r > 170.0 and (absf(world_pos.x) < 64.0 or absf(world_pos.y) < 64.0):
		return true
	for rr in [zone_1_radius, 1250.0, zone_2_radius, 2500.0]:
		if absf(r - rr) < 58.0:
			return true
	return false


func _build_plaza_monument() -> void:
	var plaza := Node2D.new()
	plaza.name = "CenterPlazaMonument"
	plaza.z_index = -5
	add_child(plaza)

	var outer := _make_circle_poly(155.0, 40, Color(0.20, 0.22, 0.24, 1.0))
	var ring := _make_circle_poly(138.0, 40, Color(0.15, 0.17, 0.19, 1.0))
	var inner := _make_circle_poly(52.0, 28, Color(0.24, 0.27, 0.30, 1.0))
	var accent := _make_circle_poly(40.0, 28, Color(0.12, 0.18, 0.20, 1.0))
	plaza.add_child(outer)
	plaza.add_child(ring)
	plaza.add_child(inner)
	plaza.add_child(accent)


func _build_enterable_buildings() -> void:
	var root := Node2D.new()
	root.name = "Buildings"
	add_child(root)

	var specs := [
		{
			"name": "Corner Block",
			"pos": Vector2(360.0, -340.0),
			"size": Vector2(380.0, 260.0),
			"door_side": "south",
			"floors": ["Floor 1", "Floor 2", "Rooftop"],
			"roof_color": Color(0.24, 0.27, 0.31, 1.0),
		},
		{
			"name": "Kestrel's Apt",
			"pos": Vector2(-880.0, -860.0),
			"size": Vector2(430.0, 310.0),
			"door_side": "east",
			"floors": ["Floor 1", "Floor 2", "Floor 3"],
			"roof_color": Color(0.29, 0.25, 0.24, 1.0),
			"has_kestrel": true,
		},
		{
			"name": "Relay Office",
			"pos": Vector2(920.0, 840.0),
			"size": Vector2(420.0, 290.0),
			"door_side": "north",
			"floors": ["Basement", "Floor 1", "Floor 2"],
			"roof_color": Color(0.20, 0.26, 0.30, 1.0),
			"has_terminal": true,
		},
		{
			"name": "Maint. Annex",
			"pos": Vector2(-940.0, 880.0),
			"size": Vector2(440.0, 310.0),
			"door_side": "north",
			"floors": ["Sub-Basement", "Basement", "Floor 1", "Floor 2"],
			"roof_color": Color(0.25, 0.23, 0.26, 1.0),
			"has_lab_hatch": true,
		},
	]

	for spec in specs:
		var b := Node2D.new()
		b.set_script(BuildingScript)
		b.name = str(spec["name"]).replace(" ", "_").replace("'", "").replace(".", "")
		b.setup(spec)
		b.floor_state_changed.connect(func(b_name: String, f_name: String, inside: bool) -> void:
			floor_state_changed.emit(b_name, f_name, inside)
		)
		b.lab_hatch_activated.connect(func() -> void:
			lab_hatch_activated.emit()
		)
		root.add_child(b)
		buildings.append(b)

		var sz: Vector2 = spec["size"]
		_safe_zones.append({"pos": spec["pos"], "radius": sz.length() * 0.5 + 80.0})


func _build_perimeter_wall_and_landmarks() -> void:
	var wall_root := Node2D.new()
	wall_root.name = "PerimeterWall"
	wall_root.z_index = 2
	add_child(wall_root)

	var segments := 64
	var seg_len := (TAU * island_radius / float(segments)) + 10.0

	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		var pos := Vector2(cos(angle), sin(angle)) * island_radius

		var body := StaticBody2D.new()
		body.collision_layer = 1 # world
		body.collision_mask = 0
		body.position = pos
		body.rotation = angle

		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(wall_thickness, seg_len)
		shape.shape = rect
		body.add_child(shape)

		var hw := wall_thickness * 0.5
		var hl := seg_len * 0.5
		body.add_child(_make_poly(PackedVector2Array([Vector2(-hw - 8, -hl), Vector2(hw + 8, -hl), Vector2(hw + 8, hl), Vector2(-hw - 8, hl)]), Color(0.0, 0.0, 0.0, 0.36)))
		body.add_child(_make_poly(PackedVector2Array([Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)]), Color(0.26, 0.28, 0.32, 1.0)))
		body.add_child(_make_poly(PackedVector2Array([Vector2(-hw + 12, -hl + 2), Vector2(hw - 12, -hl + 2), Vector2(hw - 12, hl - 2), Vector2(-hw + 12, hl - 2)]), Color(0.39, 0.42, 0.46, 1.0)))
		# Subtle inner hazard strip facing the city
		body.add_child(_make_poly(PackedVector2Array([Vector2(-hw, -hl + 6), Vector2(-hw + 7, -hl + 6), Vector2(-hw + 7, hl - 6), Vector2(-hw, hl - 6)]), Color(0.75, 0.56, 0.2, 0.65)))

		wall_root.add_child(body)

	# Landmark A (East): Seawall Boat Dock (Ending A — Mira)
	_build_boat_dock(wall_root)
	# Landmark B (North): Wall Tower Helipad (Ending B — Kestrel / Vance)
	_build_helipad(wall_root)
	# Landmark C (West): Main Perimeter Gate (Ending C — Lone Wolf)
	_build_main_gate(wall_root)


func _build_boat_dock(parent: Node2D) -> void:
	var dock := Node2D.new()
	dock.name = "BoatDock_EndingA"
	dock.position = Vector2(island_radius - 60.0, 0.0)
	dock.z_index = 1
	parent.add_child(dock)

	# Wooden pier extending past the seawall into the ocean
	dock.add_child(_make_poly(PackedVector2Array([Vector2(-60, -56), Vector2(210, -56), Vector2(210, 56), Vector2(-60, 56)]), Color(0.30, 0.22, 0.16, 1.0)))
	# Small waiting boat silhouette moored outside
	_boat_node = _make_poly(PackedVector2Array([Vector2(228, -28), Vector2(310, -24), Vector2(345, 0), Vector2(310, 24), Vector2(228, 28)]), Color(0.82, 0.85, 0.88, 1.0))
	_boat_node.add_child(_make_poly(PackedVector2Array([Vector2(246, -16), Vector2(288, -16), Vector2(288, 16), Vector2(246, 16)]), Color(0.18, 0.30, 0.36, 1.0)))
	dock.add_child(_boat_node)
	# Teal beacon lights on inner pier
	dock.add_child(_make_circle_poly(10.0, 14, Color(0.22, 0.92, 0.72, 0.95), Vector2(-28, -46)))
	dock.add_child(_make_circle_poly(10.0, 14, Color(0.22, 0.92, 0.72, 0.95), Vector2(-28, 46)))


func _build_helipad(parent: Node2D) -> void:
	var heli := Node2D.new()
	heli.name = "Helipad_EndingB"
	heli.position = Vector2(0.0, -island_radius + 145.0)
	heli.z_index = 0
	parent.add_child(heli)

	heli.add_child(_make_circle_poly(108.0, 32, Color(0.22, 0.24, 0.28, 1.0)))
	heli.add_child(_make_circle_poly(96.0, 32, Color(0.16, 0.18, 0.21, 1.0)))
	# Yellow H pad marking
	heli.add_child(_make_poly(PackedVector2Array([Vector2(-34, -44), Vector2(-18, -44), Vector2(-18, 44), Vector2(-34, 44)]), Color(0.95, 0.78, 0.22, 0.9)))
	heli.add_child(_make_poly(PackedVector2Array([Vector2(18, -44), Vector2(34, -44), Vector2(34, 44), Vector2(18, 44)]), Color(0.95, 0.78, 0.22, 0.9)))
	heli.add_child(_make_poly(PackedVector2Array([Vector2(-22, -8), Vector2(22, -8), Vector2(22, 8), Vector2(-22, 8)]), Color(0.95, 0.78, 0.22, 0.9)))
	# Corner beacon lights
	for p in [Vector2(-82, -82), Vector2(82, -82), Vector2(-82, 82), Vector2(82, 82)]:
		heli.add_child(_make_circle_poly(7.0, 12, Color(0.98, 0.85, 0.28, 0.95), p))


func _build_main_gate(parent: Node2D) -> void:
	var gate := Node2D.new()
	gate.name = "MainGate_EndingC"
	gate.position = Vector2(-island_radius, 0.0)
	gate.z_index = 3
	parent.add_child(gate)

	# Reinforced double blast door frame
	gate.add_child(_make_poly(PackedVector2Array([Vector2(-58, -110), Vector2(68, -110), Vector2(68, 110), Vector2(-58, 110)]), Color(0.18, 0.19, 0.22, 1.0)))
	_gate_left = _make_poly(PackedVector2Array([Vector2(-46, -94), Vector2(56, -94), Vector2(56, -4), Vector2(-46, -4)]), Color(0.32, 0.30, 0.30, 1.0))
	_gate_right = _make_poly(PackedVector2Array([Vector2(-46, 4), Vector2(56, 4), Vector2(56, 94), Vector2(-46, 94)]), Color(0.32, 0.30, 0.30, 1.0))
	gate.add_child(_gate_left)
	gate.add_child(_gate_right)
	# Red lockdown lamps
	gate.add_child(_make_circle_poly(11.0, 14, Color(0.95, 0.24, 0.24, 0.95), Vector2(58, -96)))
	gate.add_child(_make_circle_poly(11.0, 14, Color(0.95, 0.24, 0.24, 0.95), Vector2(58, 96)))


func get_extraction_pos(alliance: String) -> Vector2:
	match alliance:
		"mira":
			return Vector2(island_radius - 130.0, 0.0)
		"resistance":
			return Vector2(0.0, -island_radius + 145.0)
		_:
			return Vector2(-island_radius + 115.0, 0.0)


func show_extraction_beacon(alliance: String) -> void:
	_active_alliance = alliance
	var pos := get_extraction_pos(alliance)
	var col := Color(0.22, 0.92, 0.72, 0.85)
	if alliance == "resistance":
		col = Color(0.98, 0.84, 0.28, 0.85)
	elif alliance == "lone_wolf":
		col = Color(0.96, 0.34, 0.30, 0.85)

	if _extraction_beacon != null:
		_extraction_beacon.queue_free()

	_extraction_beacon = Node2D.new()
	_extraction_beacon.position = pos
	_extraction_beacon.z_index = 4
	var ring := _make_circle_poly(78.0, 32, Color(col.r, col.g, col.b, 0.16))
	var inner := _make_circle_poly(48.0, 28, Color(col.r, col.g, col.b, 0.24))
	_extraction_beacon.add_child(ring)
	_extraction_beacon.add_child(inner)
	add_child(_extraction_beacon)


func unlock_extraction(alliance: String) -> void:
	_active_alliance = alliance
	_extraction_unlocked = true
	var pos := get_extraction_pos(alliance)

	if _extraction_prompt == null:
		_extraction_prompt = Label.new()
		_extraction_prompt.z_index = 26
		_extraction_prompt.add_theme_font_size_override("font_size", 16)
		_extraction_prompt.add_theme_color_override("font_color", Color(1.0, 0.94, 0.60, 1.0))
		_extraction_prompt.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		_extraction_prompt.add_theme_constant_override("outline_size", 3)
		add_child(_extraction_prompt)

	match alliance:
		"mira":
			_extraction_prompt.text = "[E] Board Boat & Escape"
		"resistance":
			_extraction_prompt.text = "[E] Board Helicopter & Escape"
		_:
			_extraction_prompt.text = "[E] Breach Main Gate & Escape"

	_extraction_prompt.position = pos + Vector2(-105.0, -92.0)
	_extraction_prompt.visible = false


func play_ending_animation(alliance: String) -> void:
	match alliance:
		"mira":
			if is_instance_valid(_boat_node):
				var tw := create_tween()
				tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw.tween_property(_boat_node, "position:x", 420.0, 2.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"resistance":
			var heli_pos := get_extraction_pos("resistance")
			_helicopter_node = Node2D.new()
			_helicopter_node.position = heli_pos + Vector2(0.0, -340.0)
			_helicopter_node.z_index = 18
			_helicopter_node.add_child(_make_poly(PackedVector2Array([Vector2(-24, -44), Vector2(24, -44), Vector2(28, 12), Vector2(8, 56), Vector2(-8, 56), Vector2(-28, 12)]), Color(0.24, 0.30, 0.34, 1.0)))
			_helicopter_node.add_child(_make_poly(PackedVector2Array([Vector2(-16, -34), Vector2(16, -34), Vector2(18, -8), Vector2(-18, -8)]), Color(0.32, 0.72, 0.82, 0.9)))
			_heli_rotor = Node2D.new()
			_heli_rotor.add_child(_make_poly(PackedVector2Array([Vector2(-78, -5), Vector2(78, -5), Vector2(78, 5), Vector2(-78, 5)]), Color(0.08, 0.09, 0.11, 0.85)))
			_heli_rotor.add_child(_make_poly(PackedVector2Array([Vector2(-5, -78), Vector2(5, -78), Vector2(5, 78), Vector2(-5, 78)]), Color(0.08, 0.09, 0.11, 0.85)))
			_helicopter_node.add_child(_heli_rotor)
			add_child(_helicopter_node)
			var rotor_tw := create_tween()
			rotor_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			rotor_tw.set_loops()
			rotor_tw.tween_property(_heli_rotor, "rotation", TAU, 0.38).as_relative()
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(_helicopter_node, "position", heli_pos, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.9)
			tw.tween_property(_helicopter_node, "position:y", heli_pos.y - 420.0, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_:
			if is_instance_valid(_gate_left) and is_instance_valid(_gate_right):
				var tw := create_tween()
				tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw.set_parallel(true)
				tw.tween_property(_gate_left, "position:y", -84.0, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
				tw.tween_property(_gate_right, "position:y", 84.0, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _make_poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	return poly


func _make_circle_poly(radius: float, sides: int, color: Color, offset: Vector2 = Vector2.ZERO) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in range(sides):
		var a := TAU * float(i) / float(sides)
		pts.append(offset + Vector2(cos(a), sin(a)) * radius)
	return _make_poly(pts, color)
