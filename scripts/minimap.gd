extends Control

var player: Node2D
var world: Node2D
var is_in_lab: bool = false
var active_extraction_alliance: String = ""
var lab_origin: Vector2 = Vector2(0.0, 12000.0)
var lab_size: Vector2 = Vector2(1380.0, 920.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	player = get_tree().get_first_node_in_group("player")
	world = get_tree().current_scene.get_node_or_null("World")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if is_in_lab:
		_draw_lab_map()
		return

	if not is_instance_valid(world):
		return

	var center := size * 0.5
	var map_r := minf(size.x, size.y) * 0.46
	var island_r: float = float(world.island_radius)
	var z1_r: float = float(world.zone_1_radius)
	var z2_r: float = float(world.zone_2_radius)
	var scale_f := map_r / island_r

	draw_circle(center, map_r + 5.0, Color(0.03, 0.06, 0.10, 0.84))
	draw_circle(center, map_r, Color(0.18, 0.12, 0.13, 0.92)) # Outer Ring
	draw_circle(center, z2_r * scale_f, Color(0.13, 0.14, 0.17, 0.95)) # Mid-City
	draw_circle(center, z1_r * scale_f, Color(0.18, 0.21, 0.22, 0.98)) # Center Plaza

	var road_col := Color(1.0, 1.0, 1.0, 0.14)
	draw_line(center + Vector2(-map_r, 0.0), center + Vector2(map_r, 0.0), road_col, 1.5)
	draw_line(center + Vector2(0.0, -map_r), center + Vector2(0.0, map_r), road_col, 1.5)

	# Enterable buildings with color-coded labels (R=Mira, K=Kestrel, M=Lab Annex)
	var font := ThemeDB.fallback_font
	if "buildings" in world:
		for b in world.buildings:
			if not is_instance_valid(b):
				continue
			var b_pos: Vector2 = center + b.position * scale_f
			var b_size: Vector2 = b.footprint * scale_f
			var b_name: String = str(b.building_name)
			var col := Color(0.58, 0.65, 0.74, 0.82)
			var tag := ""
			if b_name.contains("Relay"):
				col = Color(0.28, 0.90, 0.86, 0.92)
				tag = "R"
			elif b_name.contains("Kestrel"):
				col = Color(0.98, 0.72, 0.26, 0.92)
				tag = "K"
			elif b_name.contains("Maint"):
				col = Color(0.95, 0.44, 0.34, 0.92)
				tag = "M"
			draw_rect(Rect2(b_pos - b_size * 0.5, b_size), col, true)
			if not tag.is_empty() and font != null:
				draw_string(font, b_pos + Vector2(-4.0, 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.04, 0.05, 0.07, 1.0))

	draw_arc(center, map_r, 0.0, TAU, 48, Color(0.58, 0.62, 0.68, 0.92), 2.5)

	# Extraction landmarks: A (Dock E), B (Helipad N), C (Gate W)
	var e_pos := center + Vector2(map_r, 0.0)
	var h_pos := center + Vector2(0.0, -map_r + 2.0)
	var g_pos := center + Vector2(-map_r, 0.0)
	draw_circle(e_pos, 4.0, Color(0.22, 0.92, 0.72, 1.0))
	draw_circle(h_pos, 4.0, Color(0.98, 0.84, 0.28, 1.0))
	draw_circle(g_pos, 4.0, Color(0.95, 0.26, 0.26, 1.0))

	if not active_extraction_alliance.is_empty():
		var pulse_r := 6.0 + sin(Time.get_ticks_msec() * 0.008) * 3.0
		var b_pos := e_pos
		var b_col := Color(0.22, 0.92, 0.72, 0.95)
		if active_extraction_alliance == "resistance":
			b_pos = h_pos
			b_col = Color(0.98, 0.84, 0.28, 0.95)
		elif active_extraction_alliance == "lone_wolf":
			b_pos = g_pos
			b_col = Color(0.96, 0.34, 0.30, 0.95)
		draw_arc(b_pos, pulse_r, 0.0, TAU, 18, b_col, 2.0)

	if is_instance_valid(player):
		var p_offset: Vector2 = player.global_position * scale_f
		if p_offset.length() > map_r - 2.0:
			p_offset = p_offset.normalized() * (map_r - 2.0)
		var p_pos := center + p_offset
		var fwd := Vector2.RIGHT.rotated(player.rotation) * 6.5
		draw_line(p_pos, p_pos + fwd, Color(1.0, 0.96, 0.75, 0.95), 2.0)
		draw_circle(p_pos, 3.6, Color(0.22, 0.78, 0.95, 1.0))
		draw_arc(p_pos, 3.6, 0.0, TAU, 12, Color(1.0, 1.0, 1.0, 0.9), 1.0)


func _draw_lab_map() -> void:
	var box_w := size.x - 10.0
	var box_h := box_w * (lab_size.y / lab_size.x)
	var top_left := Vector2(5.0, (size.y - box_h) * 0.5)
	draw_rect(Rect2(top_left - Vector2(3, 3), Vector2(box_w + 6, box_h + 6)), Color(0.02, 0.03, 0.05, 0.88), true)
	draw_rect(Rect2(top_left, Vector2(box_w, box_h)), Color(0.08, 0.12, 0.14, 0.95), true)
	draw_rect(Rect2(top_left, Vector2(box_w, box_h)), Color(0.95, 0.42, 0.32, 0.85), false, 2.0)

	# Elevator (West) & Observation Console (East)
	draw_circle(top_left + Vector2(10.0, box_h * 0.5), 3.5, Color(0.28, 0.92, 0.62, 1.0))
	draw_circle(top_left + Vector2(box_w - 14.0, box_h * 0.5), 3.5, Color(0.32, 0.92, 0.84, 1.0))

	if is_instance_valid(player):
		var rel := (player.global_position - lab_origin) + lab_size * 0.5
		var nx := clampf(rel.x / lab_size.x, 0.0, 1.0)
		var ny := clampf(rel.y / lab_size.y, 0.0, 1.0)
		var p_pos := top_left + Vector2(nx * box_w, ny * box_h)
		draw_circle(p_pos, 3.6, Color(0.22, 0.78, 0.95, 1.0))
