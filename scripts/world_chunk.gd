extends Node2D

const PickupCrateScript = preload("res://scripts/pickup_crate.gd")
const GROUND_TEX_RES := 48

var coords: Vector2i = Vector2i.ZERO
var chunk_size: float = 768.0

var _ground_texture: ImageTexture
var _patches: Array[Dictionary] = []
var _details: Array[Dictionary] = []
var _landmark_pos: Vector2 = Vector2.ZERO
var _has_landmark: bool = false


func setup(
	chunk_coords: Vector2i,
	size: float,
	world_gen: Node2D,
	rng: RandomNumberGenerator,
	safe_zones: Array[Dictionary],
	is_crate_collected: Callable,
	on_crate_collected: Callable
) -> void:
	coords = chunk_coords
	chunk_size = size
	position = Vector2(coords.x * chunk_size, coords.y * chunk_size)
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED

	_build_ground_texture(world_gen)
	_generate_ground_details(world_gen, rng)
	_generate_obstacles_and_landmark(world_gen, rng, safe_zones, is_crate_collected, on_crate_collected)
	queue_redraw()


func _build_ground_texture(world_gen: Node2D) -> void:
	var img := Image.create_empty(GROUND_TEX_RES, GROUND_TEX_RES, false, Image.FORMAT_RGB8)
	var inv := 1.0 / float(GROUND_TEX_RES - 1)

	# Sample border pixels at exact world edge (u = 0.0 and u = 1.0) so adjacent chunks match seamlessly
	for iy in range(GROUND_TEX_RES):
		var wy := position.y + float(iy) * inv * chunk_size
		for ix in range(GROUND_TEX_RES):
			var wx := position.x + float(ix) * inv * chunk_size
			var col: Color = world_gen.sample_ground_color(Vector2(wx, wy))
			img.set_pixel(ix, iy, col)

	_ground_texture = ImageTexture.create_from_image(img)


func _generate_ground_details(world_gen: Node2D, rng: RandomNumberGenerator) -> void:
	_patches.clear()
	_details.clear()

	# Keep patch polygons padded inside chunk bounds so none ever clip at chunk seams
	var patch_count := rng.randi_range(5, 9)
	for i in range(patch_count):
		var pts := PackedVector2Array()
		var rx := rng.randf_range(28.0, 72.0)
		var ry := rng.randf_range(22.0, 58.0)
		var pad_x := rx * 1.25 + 10.0
		var pad_y := ry * 1.25 + 10.0
		var center := Vector2(
			rng.randf_range(pad_x, chunk_size - pad_x),
			rng.randf_range(pad_y, chunk_size - pad_y)
		)
		var sides := rng.randi_range(6, 9)
		for s in range(sides):
			var a := TAU * float(s) / float(sides)
			var wobble := rng.randf_range(0.78, 1.18)
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry) * wobble)

		var accent: Color = world_gen.sample_biome_color(position + center, "accent")
		var alpha := rng.randf_range(0.22, 0.42)
		_patches.append({"points": pts, "color": Color(accent.r, accent.g, accent.b, alpha)})

	var detail_count := rng.randi_range(22, 34)
	for i in range(detail_count):
		var local_pos := Vector2(rng.randf_range(16.0, chunk_size - 16.0), rng.randf_range(16.0, chunk_size - 16.0))
		var fleck: Color = world_gen.sample_biome_color(position + local_pos, "obstacle_top").lightened(0.08)
		fleck.a = 0.24
		_details.append({
			"pos": local_pos,
			"radius": rng.randf_range(2.0, 5.5),
			"angle": rng.randf_range(0.0, TAU),
			"kind": rng.randi_range(0, 2),
			"color": fleck,
		})


func _generate_obstacles_and_landmark(
	world_gen: Node2D,
	rng: RandomNumberGenerator,
	safe_zones: Array[Dictionary],
	is_crate_collected: Callable,
	on_crate_collected: Callable
) -> void:
	var placed_positions: Array[Vector2] = []
	var margin := 68.0

	# Optional landmark pad + loot crate
	if rng.randf() < 0.38:
		for attempt in range(8):
			var local_pos := Vector2(rng.randf_range(120.0, chunk_size - 120.0), rng.randf_range(120.0, chunk_size - 120.0))
			var world_pos := position + local_pos
			if _is_in_safe_zone(world_pos, 90.0, safe_zones):
				continue
			_has_landmark = true
			_landmark_pos = local_pos
			placed_positions.append(local_pos)

			var crate_key := "%d_%d_lm" % [coords.x, coords.y]
			if not is_crate_collected.call(crate_key):
				var crate := Area2D.new()
				crate.set_script(PickupCrateScript)
				var roll := rng.randf()
				if roll < 0.4:
					crate.crate_type = 0 # HEALTH
				elif roll < 0.72:
					crate.crate_type = 1 # AMMO
				else:
					crate.crate_type = 2 # OVERCHARGE
				crate.lifetime = 9999.0 # landmark crates stay until picked up
				crate.z_as_relative = false
				crate.z_index = 0
				crate.position = local_pos
				crate.collected.connect(func() -> void: on_crate_collected.call(crate_key))
				add_child(crate)
			break

	# Cover obstacles sampled per-position so styles & colors blend across biome borders
	var target_obstacles := rng.randi_range(3, 6)
	for i in range(target_obstacles):
		for attempt in range(12):
			var local_pos := Vector2(rng.randf_range(margin, chunk_size - margin), rng.randf_range(margin, chunk_size - margin))
			var world_pos := position + local_pos
			var radius := rng.randf_range(26.0, 44.0)

			if _is_in_safe_zone(world_pos, radius + 24.0, safe_zones):
				continue

			var too_close := false
			for other in placed_positions:
				if other.distance_to(local_pos) < radius + 125.0:
					too_close = true
					break
			if too_close:
				continue

			placed_positions.append(local_pos)
			_spawn_obstacle(world_gen, local_pos, radius, rng)
			break


func _is_in_safe_zone(world_pos: Vector2, pad: float, safe_zones: Array[Dictionary]) -> bool:
	for zone in safe_zones:
		var z_pos: Vector2 = zone["pos"]
		var z_rad: float = zone["radius"]
		if world_pos.distance_to(z_pos) < z_rad + pad:
			return true
	return false


func _spawn_obstacle(world_gen: Node2D, local_pos: Vector2, radius: float, rng: RandomNumberGenerator) -> void:
	var world_pos := position + local_pos
	var local_biome: Dictionary = world_gen.get_biome_at_world_pos(world_pos)
	var b_id: String = local_biome["id"]
	var obs_color: Color = world_gen.sample_biome_color(world_pos, "obstacle")
	var obs_top_color: Color = world_gen.sample_biome_color(world_pos, "obstacle_top")

	var body := StaticBody2D.new()
	body.collision_layer = 1 # world
	body.collision_mask = 0
	body.position = local_pos
	body.z_as_relative = false
	body.z_index = -1

	var use_rect := b_id == "ruins" or (b_id == "frost" and rng.randf() < 0.55)
	if use_rect:
		var w := radius * rng.randf_range(1.6, 2.5)
		var h := radius * rng.randf_range(1.0, 1.8)
		body.rotation = rng.randf_range(-0.3, 0.3) if b_id == "ruins" else rng.randf_range(0.0, TAU)

		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(w, h)
		shape.shape = rect
		body.add_child(shape)

		var hw := w * 0.5
		var hh := h * 0.5
		_add_poly(body, PackedVector2Array([Vector2(-hw + 5, -hh + 6), Vector2(hw + 5, -hh + 6), Vector2(hw + 5, hh + 6), Vector2(-hw + 5, hh + 6)]), Color(0, 0, 0, 0.32))
		_add_poly(body, PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]), obs_color)
		_add_poly(body, PackedVector2Array([Vector2(-hw + 4, -hh + 4), Vector2(hw - 4, -hh + 4), Vector2(hw - 6, hh - 7), Vector2(-hw + 6, hh - 7)]), obs_top_color)
	else:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius * 0.9
		shape.shape = circle
		body.add_child(shape)

		var sides := rng.randi_range(6, 9)
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var shadow := PackedVector2Array()
		var rot_offset := rng.randf_range(0.0, TAU)
		for s in range(sides):
			var a := rot_offset + TAU * float(s) / float(sides)
			var r := radius * rng.randf_range(0.84, 1.1)
			var p := Vector2(cos(a), sin(a)) * r
			outer.append(p)
			inner.append(p * 0.68 + Vector2(-3.0, -4.0))
			shadow.append(p + Vector2(6.0, 7.0))

		_add_poly(body, shadow, Color(0, 0, 0, 0.32))
		_add_poly(body, outer, obs_color)
		_add_poly(body, inner, obs_top_color)

	add_child(body)


func _add_poly(parent: Node2D, points: PackedVector2Array, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	parent.add_child(poly)


func _draw() -> void:
	# Tiny 0.5px overlap eliminates subpixel camera hairlines between chunks
	if _ground_texture != null:
		draw_texture_rect(_ground_texture, Rect2(Vector2(-0.5, -0.5), Vector2(chunk_size + 1.0, chunk_size + 1.0)), false)

	for patch in _patches:
		draw_colored_polygon(patch["points"], patch["color"])

	# Unified subtle tile grid so chunk borders never show color steps
	var grid_color := Color(1.0, 1.0, 1.0, 0.032)
	var step := 64.0
	var line_x := 0.0
	while line_x < chunk_size:
		draw_line(Vector2(line_x, 0.0), Vector2(line_x, chunk_size), grid_color, 1.0)
		line_x += step
	var line_y := 0.0
	while line_y < chunk_size:
		draw_line(Vector2(0.0, line_y), Vector2(chunk_size, line_y), grid_color, 1.0)
		line_y += step

	# Subtle biome-blended pebbles / flecks / cracks
	for d in _details:
		var p: Vector2 = d["pos"]
		var r: float = d["radius"]
		var a: float = d["angle"]
		var kind: int = d["kind"]
		var fleck_color: Color = d["color"]
		if kind == 0:
			draw_circle(p, r, fleck_color)
		elif kind == 1:
			var dir := Vector2(cos(a), sin(a)) * r * 1.8
			draw_line(p - dir, p + dir, fleck_color, 1.5)
		else:
			var p2 := p + Vector2(cos(a + 0.8), sin(a + 0.8)) * r * 1.2
			draw_circle(p, r * 0.7, fleck_color)
			draw_circle(p2, r * 0.5, fleck_color)

	# Landmark stone ring pad
	if _has_landmark:
		draw_circle(_landmark_pos, 42.0, Color(0.0, 0.0, 0.0, 0.2))
		draw_arc(_landmark_pos, 38.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.45, 0.26), 2.5)
		draw_arc(_landmark_pos, 26.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.14), 1.5)
