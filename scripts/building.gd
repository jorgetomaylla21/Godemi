extends Node2D

signal floor_state_changed(building_name: String, floor_name: String, is_inside: bool)
signal lab_hatch_activated

const PickupCrateScript = preload("res://scripts/pickup_crate.gd")

@export var building_name: String = "Building"
@export var footprint: Vector2 = Vector2(400.0, 290.0)
@export var door_side: String = "south" # north, south, east, west
@export var door_width: float = 96.0
@export var roof_color: Color = Color(0.24, 0.26, 0.30, 1.0)
@export var wall_color: Color = Color(0.30, 0.32, 0.37, 1.0)
@export var has_terminal_marker: bool = false
@export var has_lab_hatch_marker: bool = false
@export var has_kestrel_npc: bool = false

var floor_names: Array[String] = ["Floor 1", "Floor 2", "Rooftop"]
var ground_floor_idx: int = 0
var current_floor_idx: int = 0
var _player_inside: bool = false

var _wall_thickness: float = 18.0
var _roof_node: Node2D
var _roof_tween: Tween
var _door_blocker: StaticBody2D
var _floor_nodes: Array[Node2D] = []
var _floor_colliders: Array[Array] = [] # per floor -> Array[StaticBody2D]
var _stairs_up_area: Area2D
var _stairs_down_area: Area2D
var _player_in_up: bool = false
var _player_in_down: bool = false
var _player_near_hatch: bool = false
var _prompt_label: Label
var _outside_dim: Polygon2D
var _stair_cooldown: float = 0.0


func setup(config: Dictionary) -> void:
	building_name = config.get("name", "Building")
	footprint = config.get("size", Vector2(400.0, 290.0))
	position = config.get("pos", Vector2.ZERO)
	door_side = config.get("door_side", "south")
	roof_color = config.get("roof_color", Color(0.24, 0.26, 0.30, 1.0))
	has_terminal_marker = config.get("has_terminal", false)
	has_lab_hatch_marker = config.get("has_lab_hatch", false)
	has_kestrel_npc = config.get("has_kestrel", false)

	floor_names.clear()
	for fn in config.get("floors", ["Floor 1", "Floor 2", "Rooftop"]):
		floor_names.append(str(fn))

	ground_floor_idx = floor_names.find("Floor 1")
	if ground_floor_idx == -1:
		ground_floor_idx = 0
	current_floor_idx = ground_floor_idx


func _ready() -> void:
	_build_outside_dim_veil()
	_build_floors()
	_build_exterior_walls()
	_build_roof()
	_build_entry_sensor()
	_build_prompt_label()
	_apply_floor_state(false)


func _process(delta: float) -> void:
	if _stair_cooldown > 0.0:
		_stair_cooldown -= delta

	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside or get_tree().paused or _stair_cooldown > 0.0:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		if _player_near_hatch and has_lab_hatch_marker and floor_names[current_floor_idx] == "Sub-Basement":
			_stair_cooldown = 0.4
			Sfx.play_step()
			lab_hatch_activated.emit()
		elif _player_in_up and current_floor_idx < floor_names.size() - 1:
			_change_floor(current_floor_idx + 1)
		elif _player_in_down and current_floor_idx > 0:
			_change_floor(current_floor_idx - 1)


func _build_outside_dim_veil() -> void:
	# Darkens surroundings subtly when viewing Basement / Sub-Basement
	_outside_dim = Polygon2D.new()
	var s := 2200.0
	_outside_dim.polygon = PackedVector2Array([
		Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)
	])
	_outside_dim.color = Color(0.02, 0.03, 0.05, 0.72)
	_outside_dim.z_index = -3
	_outside_dim.visible = false
	add_child(_outside_dim)


func _build_floors() -> void:
	_floor_nodes.clear()
	_floor_colliders.clear()

	var hw := footprint.x * 0.5
	var hh := footprint.y * 0.5
	var inset := _wall_thickness * 0.5
	var stair_x := -hw + 74.0
	var stair_y := -hh + 68.0

	for i in range(floor_names.size()):
		var f_name := floor_names[i]
		var floor_node := Node2D.new()
		floor_node.name = "Floor_%d_%s" % [i, f_name.replace(" ", "_")]
		floor_node.z_index = -2
		add_child(floor_node)

		var colliders: Array[StaticBody2D] = []

		# Floor deck styling by floor type
		var floor_col := Color(0.18, 0.19, 0.22, 1.0)
		var trim_col := Color(0.24, 0.26, 0.30, 1.0)
		if f_name.contains("Basement"):
			floor_col = Color(0.11, 0.115, 0.13, 1.0)
			trim_col = Color(0.17, 0.18, 0.20, 1.0)
		elif f_name == "Rooftop":
			floor_col = roof_color.lightened(0.08)
			trim_col = roof_color.lightened(0.22)
		elif i > ground_floor_idx:
			floor_col = Color(0.21, 0.20, 0.19, 1.0)
			trim_col = Color(0.28, 0.26, 0.24, 1.0)

		floor_node.add_child(_make_rect_poly(Vector2.ZERO, footprint - Vector2(inset, inset), floor_col))
		# Interior floor tile striping
		var tx := -hw + 48.0
		while tx < hw - 24.0:
			floor_node.add_child(_make_rect_poly(Vector2(tx, 0.0), Vector2(2.0, footprint.y - _wall_thickness), Color(trim_col.r, trim_col.g, trim_col.b, 0.35)))
			tx += 56.0

		# Interior partition wall & furniture cover (leaving stairwell & doorway clear)
		if f_name != "Rooftop":
			var wall_pos := Vector2(hw * 0.22, -hh * 0.08 if (i % 2 == 0) else hh * 0.12)
			var part := _make_static_rect(wall_pos, Vector2(16.0, footprint.y * 0.42), wall_color.lightened(0.06))
			floor_node.add_child(part)
			colliders.append(part)

			# Interior desk / crate cover prop
			var desk := _make_static_rect(Vector2(hw - 78.0, -hh + 62.0 if (i % 2 == 0) else hh - 62.0), Vector2(68.0, 28.0), Color(0.32, 0.26, 0.20, 1.0))
			floor_node.add_child(desk)
			colliders.append(desk)
		else:
			# Rooftop parapet vents / AC unit cover
			var ac := _make_static_rect(Vector2(hw - 88.0, -hh + 70.0), Vector2(56.0, 42.0), Color(0.35, 0.38, 0.42, 1.0))
			floor_node.add_child(ac)
			colliders.append(ac)

		# Story markers ready for Steps 9 & 10
		if has_terminal_marker and i == floor_names.size() - 1:
			var term := _make_rect_poly(Vector2(hw - 78.0, 0.0), Vector2(28.0, 40.0), Color(0.18, 0.52, 0.58, 1.0))
			floor_node.add_child(term)
			var glow := _make_rect_poly(Vector2(hw - 78.0, 0.0), Vector2(16.0, 22.0), Color(0.35, 0.95, 0.90, 0.9))
			floor_node.add_child(glow)

		if has_lab_hatch_marker and f_name == "Sub-Basement":
			var hatch_pos := Vector2(hw - 98.0, 0.0)
			var hatch_frame := _make_rect_poly(hatch_pos, Vector2(74.0, 74.0), Color(0.24, 0.24, 0.26, 1.0))
			var hatch_inner := _make_rect_poly(hatch_pos, Vector2(56.0, 56.0), Color(0.06, 0.08, 0.09, 1.0))
			var hazard := _make_rect_poly(hatch_pos + Vector2(0.0, -34.0), Vector2(66.0, 6.0), Color(0.95, 0.72, 0.20, 0.9))
			floor_node.add_child(hatch_frame)
			floor_node.add_child(hatch_inner)
			floor_node.add_child(hazard)

			var hatch_area := Area2D.new()
			hatch_area.position = hatch_pos
			hatch_area.collision_layer = 0
			hatch_area.collision_mask = 2 # player
			var h_shape := CollisionShape2D.new()
			var h_rect := RectangleShape2D.new()
			h_rect.size = Vector2(110.0, 110.0)
			h_shape.shape = h_rect
			hatch_area.add_child(h_shape)
			hatch_area.body_entered.connect(func(b: Node2D) -> void:
				if b.is_in_group("player"):
					_player_near_hatch = true
			)
			hatch_area.body_exited.connect(func(b: Node2D) -> void:
				if b.is_in_group("player"):
					_player_near_hatch = false
			)
			floor_node.add_child(hatch_area)

		if has_kestrel_npc and i == floor_names.size() - 1:
			var npc_root := Node2D.new()
			npc_root.position = Vector2(hw - 96.0, 0.0)
			var npc_pts := PackedVector2Array()
			for s in range(20):
				var a := TAU * float(s) / 20.0
				npc_pts.append(Vector2(cos(a), sin(a)) * 18.0)
			var npc_body := Polygon2D.new()
			npc_body.polygon = npc_pts
			npc_body.color = Color(0.95, 0.68, 0.24, 1.0)
			var npc_gun := _make_rect_poly(Vector2(-18.0, 0.0), Vector2(28.0, 7.0), Color(0.62, 0.56, 0.48, 1.0))
			var npc_lbl := Label.new()
			npc_lbl.text = "KESTREL"
			npc_lbl.position = Vector2(-28.0, -36.0)
			npc_lbl.add_theme_font_size_override("font_size", 11)
			npc_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.45, 0.95))
			npc_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
			npc_lbl.add_theme_constant_override("outline_size", 3)
			npc_root.add_child(npc_gun)
			npc_root.add_child(npc_body)
			npc_root.add_child(npc_lbl)
			floor_node.add_child(npc_root)

		# Visual stairwell treads on this floor
		var can_go_up := i < floor_names.size() - 1
		var can_go_down := i > 0
		if can_go_up:
			_add_stair_visual(floor_node, Vector2(stair_x, stair_y), true)
		if can_go_down:
			_add_stair_visual(floor_node, Vector2(stair_x + 74.0, stair_y), false)

		# Reward crate on top floor or basement
		if i == floor_names.size() - 1 or f_name == "Basement":
			var crate := Area2D.new()
			crate.set_script(PickupCrateScript)
			crate.crate_type = 1 if f_name == "Basement" else 0
			crate.lifetime = 9999.0
			crate.position = Vector2(hw - 78.0, hh - 64.0 if f_name != "Basement" else -hh + 64.0)
			crate.z_index = 2
			floor_node.add_child(crate)

		_floor_nodes.append(floor_node)
		_floor_colliders.append(colliders)

	# Shared stairwell trigger areas (up = left bay, down = right bay)
	_stairs_up_area = _make_stair_area(Vector2(stair_x, stair_y), true)
	_stairs_down_area = _make_stair_area(Vector2(stair_x + 74.0, stair_y), false)
	add_child(_stairs_up_area)
	add_child(_stairs_down_area)


func _add_stair_visual(parent: Node2D, pos: Vector2, is_up: bool) -> void:
	var pad_col := Color(0.16, 0.24, 0.22, 1.0) if is_up else Color(0.24, 0.18, 0.16, 1.0)
	var line_col := Color(0.38, 0.90, 0.72, 0.75) if is_up else Color(0.95, 0.62, 0.35, 0.75)
	parent.add_child(_make_rect_poly(pos, Vector2(54.0, 62.0), pad_col))
	for s in range(5):
		var y_off := -22.0 + float(s) * 11.0
		parent.add_child(_make_rect_poly(pos + Vector2(0.0, y_off), Vector2(44.0, 3.0), Color(1.0, 1.0, 1.0, 0.28)))

	var arrow := Polygon2D.new()
	if is_up:
		arrow.polygon = PackedVector2Array([Vector2(0, -10), Vector2(9, 6), Vector2(-9, 6)])
	else:
		arrow.polygon = PackedVector2Array([Vector2(0, 10), Vector2(9, -6), Vector2(-9, -6)])
	arrow.color = line_col
	arrow.position = pos
	parent.add_child(arrow)


func _make_stair_area(pos: Vector2, is_up: bool) -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2 # player
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(54.0, 62.0)
	shape.shape = rect
	area.add_child(shape)

	if is_up:
		area.body_entered.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_in_up = true
		)
		area.body_exited.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_in_up = false
		)
	else:
		area.body_entered.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_in_down = true
		)
		area.body_exited.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_in_down = false
		)
	return area


func _build_exterior_walls() -> void:
	var walls := Node2D.new()
	walls.name = "ExteriorWalls"
	walls.z_index = 2
	add_child(walls)

	var w := footprint.x
	var h := footprint.y
	var hw := w * 0.5
	var hh := h * 0.5
	var t := _wall_thickness
	var dw := door_width

	# Build each wall, splitting the side with the doorway
	_add_wall_side(walls, "north", Vector2(0.0, -hh), w, t, true, door_side == "north", dw)
	_add_wall_side(walls, "south", Vector2(0.0, hh), w, t, true, door_side == "south", dw)
	_add_wall_side(walls, "west", Vector2(-hw, 0.0), h, t, false, door_side == "west", dw)
	_add_wall_side(walls, "east", Vector2(hw, 0.0), h, t, false, door_side == "east", dw)

	# Doorway blocker active only when NOT on Floor 1 (keeps player inside upper/lower floors)
	var b_pos := Vector2.ZERO
	var b_size := Vector2.ZERO
	match door_side:
		"north":
			b_pos = Vector2(0.0, -hh)
			b_size = Vector2(dw, t)
		"south":
			b_pos = Vector2(0.0, hh)
			b_size = Vector2(dw, t)
		"west":
			b_pos = Vector2(-hw, 0.0)
			b_size = Vector2(t, dw)
		_:
			b_pos = Vector2(hw, 0.0)
			b_size = Vector2(t, dw)

	_door_blocker = _make_static_rect(b_pos, b_size, Color(0.24, 0.26, 0.30, 0.85))
	_door_blocker.collision_layer = 0
	_door_blocker.visible = false
	walls.add_child(_door_blocker)


func _add_wall_side(parent: Node2D, side_name: String, center: Vector2, length: float, t: float, horizontal: bool, has_door: bool, dw: float) -> void:
	if not has_door:
		var size := Vector2(length + t, t) if horizontal else Vector2(t, length + t)
		parent.add_child(_make_static_rect(center, size, wall_color))
		return

	var seg_len := (length - dw) * 0.5
	var offset := dw * 0.5 + seg_len * 0.5
	if horizontal:
		parent.add_child(_make_static_rect(center + Vector2(-offset, 0.0), Vector2(seg_len + t * 0.5, t), wall_color))
		parent.add_child(_make_static_rect(center + Vector2(offset, 0.0), Vector2(seg_len + t * 0.5, t), wall_color))
	else:
		parent.add_child(_make_static_rect(center + Vector2(0.0, -offset), Vector2(t, seg_len + t * 0.5), wall_color))
		parent.add_child(_make_static_rect(center + Vector2(0.0, offset), Vector2(t, seg_len + t * 0.5), wall_color))

	# Subtle welcome mat / doorway threshold highlight
	var thresh_size := Vector2(dw - 6.0, 12.0) if horizontal else Vector2(12.0, dw - 6.0)
	var thresh := _make_rect_poly(center, thresh_size, Color(0.88, 0.78, 0.42, 0.55))
	thresh.z_index = -1
	thresh.name = "DoorThreshold_%s" % side_name
	parent.add_child(thresh)


func _build_roof() -> void:
	_roof_node = Node2D.new()
	_roof_node.name = "Roof"
	_roof_node.z_index = 8
	add_child(_roof_node)

	# Drop shadow around building base
	_roof_node.add_child(_make_rect_poly(Vector2(10.0, 12.0), footprint + Vector2(18.0, 18.0), Color(0.0, 0.0, 0.0, 0.34)))
	# Main roof slab
	_roof_node.add_child(_make_rect_poly(Vector2.ZERO, footprint + Vector2(18.0, 18.0), roof_color))
	# Recessed rooftop panel
	_roof_node.add_child(_make_rect_poly(Vector2.ZERO, footprint - Vector2(22.0, 22.0), roof_color.darkened(0.14)))
	# Rooftop HVAC / skylight details
	_roof_node.add_child(_make_rect_poly(Vector2(-footprint.x * 0.25, -footprint.y * 0.18), Vector2(54.0, 38.0), roof_color.lightened(0.12)))
	_roof_node.add_child(_make_rect_poly(Vector2(footprint.x * 0.22, footprint.y * 0.16), Vector2(68.0, 44.0), Color(0.18, 0.24, 0.28, 0.9)))

	# Building nameplate label on roof
	var lbl := Label.new()
	lbl.text = building_name.to_upper()
	lbl.position = Vector2(-footprint.x * 0.42, -footprint.y * 0.44)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.72))
	_roof_node.add_child(lbl)


func _build_entry_sensor() -> void:
	var area := Area2D.new()
	area.name = "EntryArea"
	area.collision_layer = 0
	area.collision_mask = 2 # player
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = footprint - Vector2(22.0, 22.0)
	shape.shape = rect
	area.add_child(shape)
	area.body_entered.connect(_on_entry_body_entered)
	area.body_exited.connect(_on_entry_body_exited)
	add_child(area)


func _build_prompt_label() -> void:
	_prompt_label = Label.new()
	_prompt_label.visible = false
	_prompt_label.z_index = 22
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 3)
	_prompt_label.position = Vector2(-footprint.x * 0.5 + 16.0, -footprint.y * 0.5 + 8.0)
	add_child(_prompt_label)


func _on_entry_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	_fade_roof(0.0)
	floor_state_changed.emit(building_name, floor_names[current_floor_idx], true)


func _on_entry_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if current_floor_idx != ground_floor_idx:
		return
	_player_inside = false
	_player_in_up = false
	_player_in_down = false
	_prompt_label.visible = false
	_fade_roof(1.0)
	floor_state_changed.emit("", "", false)


func _fade_roof(target_alpha: float) -> void:
	if _roof_tween != null and _roof_tween.is_valid():
		_roof_tween.kill()
	_roof_tween = create_tween()
	_roof_tween.tween_property(_roof_node, "modulate:a", target_alpha, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _change_floor(new_idx: int) -> void:
	current_floor_idx = clampi(new_idx, 0, floor_names.size() - 1)
	_stair_cooldown = 0.28
	Sfx.play_step()
	_apply_floor_state(true)


func _apply_floor_state(emit_signal: bool) -> void:
	for i in range(_floor_nodes.size()):
		var active := i == current_floor_idx
		_floor_nodes[i].visible = active
		_floor_nodes[i].process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		for col in _floor_colliders[i]:
			col.collision_layer = 1 if active else 0
		for child in _floor_nodes[i].get_children():
			if child is Area2D:
				child.monitoring = active

	var on_ground := current_floor_idx == ground_floor_idx
	_door_blocker.collision_layer = 0 if on_ground else 1
	_door_blocker.visible = not on_ground

	var f_name := floor_names[current_floor_idx]
	_outside_dim.visible = _player_inside and f_name.contains("Basement")

	if emit_signal:
		floor_state_changed.emit(building_name, f_name, _player_inside)


func _update_prompt() -> void:
	if not _player_inside:
		_prompt_label.visible = false
		return

	if _player_near_hatch and has_lab_hatch_marker and floor_names[current_floor_idx] == "Sub-Basement":
		if StoryState.get_flag("has_basement_code"):
			_prompt_label.text = "[E] Code Accepted → Descend to Underground Lab"
		else:
			_prompt_label.text = "[E] Force Hatch → Descend to Underground Lab"
		_prompt_label.visible = true
	elif _player_in_up and current_floor_idx < floor_names.size() - 1:
		_prompt_label.text = "[E] Go Up → %s" % floor_names[current_floor_idx + 1]
		_prompt_label.visible = true
	elif _player_in_down and current_floor_idx > 0:
		_prompt_label.text = "[E] Go Down → %s" % floor_names[current_floor_idx - 1]
		_prompt_label.visible = true
	else:
		_prompt_label.visible = false


func _make_static_rect(pos: Vector2, size: Vector2, color: Color) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1 # world
	body.collision_mask = 0
	body.position = pos

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)

	body.add_child(_make_rect_poly(Vector2.ZERO, size, color))
	return body


func _make_rect_poly(pos: Vector2, size: Vector2, color: Color) -> Polygon2D:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var poly := Polygon2D.new()
	poly.position = pos
	poly.polygon = PackedVector2Array([
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh),
	])
	poly.color = color
	return poly
