extends Node2D

signal exit_requested
signal generator_activated(done_count: int, total_count: int)
signal log_requested(speaker: String, text: String)
signal reveal_requested

const LAB_ORIGIN := Vector2(0.0, 12000.0)
const LAB_SIZE := Vector2(1380.0, 920.0)

var generators_active: int = 0
var generators_total: int = 2
var reveal_triggered: bool = false
var elevator_unlocked: bool = true # always allow going back up if player needs to retreat, locked only during boss fight!
var lockdown_active: bool = false

var _gen_states: Array[bool] = [false, false]
var _gen_lights: Array[Polygon2D] = []
var _gen_areas: Array[Area2D] = []
var _player_near_gen: int = -1
var _player_near_exit: bool = false
var _player_near_reveal: bool = false
var _player_near_log: int = -1

var _prompt_label: Label
var _flicker_lights: Array[Polygon2D] = []
var _flicker_time: float = 0.0
var _elevator_beacon: Polygon2D

const LOG_TEXTS := [
	"LOG 04-A: Subject escaped pod 04 during brownout. Amnesia held. Relocated to Center Plaza to measure outdoor stress response.",
	"LOG 04-B: Outer wall seals until Underground Master Clearance is pulled from Central Observation. Do NOT trust radio handlers.",
]


func _ready() -> void:
	position = LAB_ORIGIN
	_build_shell()
	_build_decorations_and_pods()
	_build_interactables()
	_build_prompt()
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func activate_lab() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


func deactivate_lab() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	_player_near_exit = false
	_player_near_gen = -1
	_player_near_reveal = false
	_player_near_log = -1
	_prompt_label.visible = false


func get_entry_world_pos() -> Vector2:
	return LAB_ORIGIN + Vector2(-LAB_SIZE.x * 0.5 + 110.0, 0.0)


func get_boss_spawn_world_pos() -> Vector2:
	return LAB_ORIGIN + Vector2(LAB_SIZE.x * 0.5 - 320.0, 0.0)


func get_escort_spawn_positions() -> Array[Vector2]:
	return [
		LAB_ORIGIN + Vector2(180.0, -250.0),
		LAB_ORIGIN + Vector2(180.0, 250.0),
		LAB_ORIGIN + Vector2(-120.0, -260.0),
		LAB_ORIGIN + Vector2(-120.0, 260.0),
	]


func set_lockdown(active: bool) -> void:
	lockdown_active = active
	elevator_unlocked = not active
	if _elevator_beacon != null:
		_elevator_beacon.color = Color(0.95, 0.24, 0.24, 0.9) if active else Color(0.28, 0.92, 0.62, 0.95)


func _process(delta: float) -> void:
	_flicker_time += delta
	for i in range(_flicker_lights.size()):
		var light := _flicker_lights[i]
		var wave := sin(_flicker_time * (2.6 + float(i) * 0.9) + float(i) * 1.7)
		var glitch := 0.25 if (fmod(_flicker_time * 3.1 + float(i), 5.3) < 0.08) else 1.0
		light.modulate.a = (0.28 + 0.22 * (wave * 0.5 + 0.5)) * glitch

	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		if _player_near_exit and elevator_unlocked:
			Sfx.play_step()
			exit_requested.emit()
		elif _player_near_gen >= 0 and not _gen_states[_player_near_gen]:
			_activate_generator(_player_near_gen)
		elif _player_near_log >= 0:
			log_requested.emit("System", LOG_TEXTS[_player_near_log])
		elif _player_near_reveal and not reveal_triggered and generators_active >= generators_total:
			reveal_triggered = true
			reveal_requested.emit()


func _activate_generator(idx: int) -> void:
	_gen_states[idx] = true
	generators_active += 1
	_gen_lights[idx].color = Color(0.25, 0.95, 0.55, 1.0)
	Sfx.play_pickup()
	generator_activated.emit(generators_active, generators_total)


func _build_shell() -> void:
	var hw := LAB_SIZE.x * 0.5
	var hh := LAB_SIZE.y * 0.5
	var t := 44.0

	# Deep black void backing surrounding the entire underground lab
	var bg := _make_rect_poly(Vector2.ZERO, LAB_SIZE + Vector2(2800.0, 2200.0), Color(0.02, 0.025, 0.035, 1.0))
	bg.z_index = -12
	add_child(bg)

	# Concrete tile lab floor
	var floor_poly := _make_rect_poly(Vector2.ZERO, LAB_SIZE, Color(0.09, 0.11, 0.125, 1.0))
	floor_poly.z_index = -10
	add_child(floor_poly)

	# Grid lines on lab floor
	var grid_root := Node2D.new()
	grid_root.z_index = -9
	add_child(grid_root)
	var gx := -hw + 64.0
	while gx < hw:
		grid_root.add_child(_make_rect_poly(Vector2(gx, 0.0), Vector2(2.0, LAB_SIZE.y), Color(0.45, 0.62, 0.65, 0.07)))
		gx += 64.0
	var gy := -hh + 64.0
	while gy < hh:
		grid_root.add_child(_make_rect_poly(Vector2(0.0, gy), Vector2(LAB_SIZE.x, 2.0), Color(0.45, 0.62, 0.65, 0.07)))
		gy += 64.0

	# Outer steel walls (layer 1 = world)
	var wall_col := Color(0.20, 0.23, 0.26, 1.0)
	add_child(_make_static_rect(Vector2(0.0, -hh), Vector2(LAB_SIZE.x + t, t), wall_col))
	add_child(_make_static_rect(Vector2(0.0, hh), Vector2(LAB_SIZE.x + t, t), wall_col))
	add_child(_make_static_rect(Vector2(-hw, 0.0), Vector2(t, LAB_SIZE.y + t), wall_col))
	add_child(_make_static_rect(Vector2(hw, 0.0), Vector2(t, LAB_SIZE.y + t), wall_col))

	# Interior cover walls separating hallways and observation chamber
	add_child(_make_static_rect(Vector2(-240.0, -210.0), Vector2(26.0, 220.0), wall_col.lightened(0.08)))
	add_child(_make_static_rect(Vector2(-240.0, 210.0), Vector2(26.0, 220.0), wall_col.lightened(0.08)))
	add_child(_make_static_rect(Vector2(240.0, -240.0), Vector2(26.0, 200.0), wall_col.lightened(0.08)))
	add_child(_make_static_rect(Vector2(240.0, 240.0), Vector2(26.0, 200.0), wall_col.lightened(0.08)))

	# Subtle emergency floor light pools
	for lp in [Vector2(-460, 0), Vector2(0, -260), Vector2(0, 260), Vector2(460, 0)]:
		var glow := _make_circle_poly(145.0, 24, Color(0.95, 0.36, 0.22, 0.14), lp)
		glow.z_index = -8
		add_child(glow)
		_flicker_lights.append(glow)


func _build_decorations_and_pods() -> void:
	# 6 containment pods (central pod 04 is shattered!)
	var pod_positions: Array[Vector2] = [
		Vector2(-70.0, -150.0), Vector2(70.0, -150.0),
		Vector2(-70.0, 0.0), Vector2(70.0, 0.0),
		Vector2(-70.0, 150.0), Vector2(70.0, 150.0),
	]
	for i in range(pod_positions.size()):
		var p := pod_positions[i]
		var shattered := i == 2 # Pod 04!
		var base := _make_circle_poly(28.0, 18, Color(0.22, 0.26, 0.28, 1.0), p)
		base.z_index = -1
		var glass_col := Color(0.45, 0.18, 0.18, 0.72) if shattered else Color(0.18, 0.56, 0.52, 0.58)
		var glass := _make_circle_poly(21.0, 18, glass_col, p)
		glass.z_index = -1
		add_child(base)
		add_child(glass)

		if shattered:
			var tag := Label.new()
			tag.text = "POD 04\n[EMPTY]"
			tag.position = p + Vector2(-24.0, -48.0)
			tag.add_theme_font_size_override("font_size", 10)
			tag.add_theme_color_override("font_color", Color(1.0, 0.58, 0.42, 0.92))
			add_child(tag)

	# Dr. Vance NPC in East Central Observation Chamber
	var vance_root := Node2D.new()
	vance_root.position = Vector2(LAB_SIZE.x * 0.5 - 125.0, -80.0)
	var v_body := _make_circle_poly(18.0, 20, Color(0.38, 0.86, 0.54, 1.0))
	var v_coat := _make_rect_poly(Vector2(0.0, 8.0), Vector2(22.0, 10.0), Color(0.86, 0.90, 0.88, 0.92))
	var v_lbl := Label.new()
	v_lbl.text = "DR. VANCE"
	v_lbl.position = Vector2(-34.0, -38.0)
	v_lbl.add_theme_font_size_override("font_size", 11)
	v_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68, 0.95))
	v_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	v_lbl.add_theme_constant_override("outline_size", 3)
	vance_root.add_child(v_coat)
	vance_root.add_child(v_body)
	vance_root.add_child(v_lbl)
	add_child(vance_root)


func _build_interactables() -> void:
	var hw := LAB_SIZE.x * 0.5
	var hh := LAB_SIZE.y * 0.5

	# West Return Elevator
	var exit_pos := Vector2(-hw + 90.0, 0.0)
	add_child(_make_rect_poly(exit_pos, Vector2(92.0, 112.0), Color(0.22, 0.24, 0.28, 1.0)))
	_elevator_beacon = _make_circle_poly(11.0, 14, Color(0.28, 0.92, 0.62, 0.95), exit_pos + Vector2(34.0, -40.0))
	add_child(_elevator_beacon)
	var exit_area := _make_trigger(exit_pos, Vector2(100.0, 120.0))
	exit_area.body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near_exit = true
	)
	exit_area.body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near_exit = false
	)
	add_child(exit_area)

	# 2 Backup Generators (North & South)
	var gen_positions: Array[Vector2] = [Vector2(-10.0, -hh + 100.0), Vector2(-10.0, hh - 100.0)]
	for i in range(gen_positions.size()):
		var g_pos := gen_positions[i]
		add_child(_make_static_rect(g_pos, Vector2(68.0, 44.0), Color(0.25, 0.28, 0.32, 1.0)))
		var light := _make_rect_poly(g_pos, Vector2(40.0, 14.0), Color(0.95, 0.68, 0.18, 1.0))
		add_child(light)
		_gen_lights.append(light)

		var area := _make_trigger(g_pos, Vector2(124.0, 112.0))
		var idx := i
		area.body_entered.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_near_gen = idx
		)
		area.body_exited.connect(func(b: Node2D) -> void:
			if b.is_in_group("player") and _player_near_gen == idx:
				_player_near_gen = -1
		)
		add_child(area)
		_gen_areas.append(area)

	# 2 Environmental Story Logs
	var log_positions: Array[Vector2] = [Vector2(-420.0, -290.0), Vector2(-420.0, 290.0)]
	for i in range(log_positions.size()):
		var l_pos := log_positions[i]
		add_child(_make_rect_poly(l_pos, Vector2(28.0, 22.0), Color(0.75, 0.85, 0.90, 0.9)))
		var l_area := _make_trigger(l_pos, Vector2(78.0, 78.0))
		var l_idx := i
		l_area.body_entered.connect(func(b: Node2D) -> void:
			if b.is_in_group("player"):
				_player_near_log = l_idx
		)
		l_area.body_exited.connect(func(b: Node2D) -> void:
			if b.is_in_group("player") and _player_near_log == l_idx:
				_player_near_log = -1
		)
		add_child(l_area)

	# East Central Observation Console (Dr. Vance Reveal)
	var rev_pos := Vector2(hw - 165.0, 0.0)
	add_child(_make_static_rect(rev_pos, Vector2(46.0, 96.0), Color(0.18, 0.34, 0.38, 1.0)))
	add_child(_make_rect_poly(rev_pos, Vector2(24.0, 62.0), Color(0.32, 0.92, 0.84, 0.92)))
	var rev_area := _make_trigger(rev_pos, Vector2(150.0, 175.0))
	rev_area.body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near_reveal = true
	)
	rev_area.body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_near_reveal = false
	)
	add_child(rev_area)


func _build_prompt() -> void:
	_prompt_label = Label.new()
	_prompt_label.visible = false
	_prompt_label.z_index = 25
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 3)
	add_child(_prompt_label)


func _update_prompt() -> void:
	if not visible:
		_prompt_label.visible = false
		return

	var text := ""
	var anchor := Vector2.ZERO
	if _player_near_exit:
		text = "[E] Return to Surface" if elevator_unlocked else "LOCKDOWN ACTIVE — Defeat Guardian!"
		anchor = Vector2(-LAB_SIZE.x * 0.5 + 32.0, -78.0)
	elif _player_near_gen >= 0 and not _gen_states[_player_near_gen]:
		text = "[E] Activate Backup Generator"
		anchor = _gen_lights[_player_near_gen].position + Vector2(-95.0, -52.0)
	elif _player_near_log >= 0:
		text = "[E] Read Lab Log"
		anchor = Vector2(-480.0, -335.0 if _player_near_log == 0 else 245.0)
	elif _player_near_reveal and not reveal_triggered:
		if generators_active >= generators_total:
			text = "[E] Inspect Observation Console (Dr. Vance)"
		else:
			text = "Console Offline (%d / %d Generators)" % [generators_active, generators_total]
		anchor = Vector2(LAB_SIZE.x * 0.5 - 310.0, -135.0)

	if text.is_empty():
		_prompt_label.visible = false
	else:
		_prompt_label.text = text
		_prompt_label.position = anchor
		_prompt_label.visible = true


func _make_trigger(pos: Vector2, size: Vector2) -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2 # player
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	area.add_child(shape)
	return area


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
		Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh),
	])
	poly.color = color
	return poly


func _make_circle_poly(radius: float, sides: int, color: Color, offset: Vector2 = Vector2.ZERO) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in range(sides):
		var a := TAU * float(i) / float(sides)
		pts.append(offset + Vector2(cos(a), sin(a)) * radius)
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = color
	return poly
