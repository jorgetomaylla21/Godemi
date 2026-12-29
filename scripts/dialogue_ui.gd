extends Control

signal sequence_finished(sequence_id: String)

var is_playing: bool = false

var _sequence_id: String = ""
var _steps: Array[Dictionary] = []
var _step_idx: int = 0
var _on_finish: Callable
var _player: Node2D
var _camera: Camera2D
var _saved_offset: Vector2 = Vector2.ZERO

var _full_text: String = ""
var _visible_chars: float = 0.0
var _typing: bool = false
var _blip_accum: float = 0.0
var _voice_pitch: float = 1.0
var _waiting_for_choice: bool = false
var _waiting_for_advance: bool = false
var _current_choices: Array[Dictionary] = []

var _fade_rect: ColorRect
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _panel: PanelContainer
var _portrait_bg: ColorRect
var _portrait_label: Label
var _speaker_label: Label
var _text_label: Label
var _continue_label: Label
var _choices_box: HBoxContainer
var _choice_buttons: Array[Button] = []

const SPEAKER_STYLES := {
	"Mira": {"color": Color(0.32, 0.92, 0.86, 1.0), "pitch": 1.18, "tag": "M"},
	"Kestrel": {"color": Color(0.98, 0.72, 0.28, 1.0), "pitch": 0.84, "tag": "K"},
	"Dr. Vance": {"color": Color(0.45, 0.90, 0.56, 1.0), "pitch": 0.94, "tag": "V"},
	"System": {"color": Color(0.96, 0.36, 0.36, 1.0), "pitch": 0.68, "tag": "!"},
	"You": {"color": Color(0.55, 0.82, 0.98, 1.0), "pitch": 1.0, "tag": "?"},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_set_bars(0.0, false)
	_panel.visible = false
	_fade_rect.modulate.a = 0.0


func _build_ui() -> void:
	# Black screen fade overlay
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

	# Cinematic letterbox bars
	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.0, 0.0, 0.0, 0.96)
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_top = -68.0
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.0, 0.0, 0.0, 0.96)
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_top = 0.0
	_bottom_bar.offset_bottom = 68.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_bar)

	# Dialogue box positioned cleanly above bottom letterbox bar
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.11, 0.94)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.32, 0.42, 0.54, 0.85)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -360.0
	_panel.offset_right = 360.0
	_panel.offset_top = -226.0
	_panel.offset_bottom = -80.0
	add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	_panel.add_child(hbox)

	# Portrait frame
	_portrait_bg = ColorRect.new()
	_portrait_bg.custom_minimum_size = Vector2(68.0, 68.0)
	_portrait_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_bg.color = Color(0.18, 0.24, 0.30, 1.0)
	hbox.add_child(_portrait_bg)

	_portrait_label = Label.new()
	_portrait_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait_label.add_theme_font_size_override("font_size", 32)
	_portrait_bg.add_child(_portrait_label)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	hbox.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_speaker_label = Label.new()
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.add_theme_font_size_override("font_size", 17)
	top_row.add_child(_speaker_label)

	_continue_label = Label.new()
	_continue_label.text = "[Space / Click]"
	_continue_label.add_theme_font_size_override("font_size", 12)
	_continue_label.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88, 0.72))
	top_row.add_child(_continue_label)

	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(0.0, 44.0)
	_text_label.add_theme_font_size_override("font_size", 16)
	_text_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
	vbox.add_child(_text_label)

	_choices_box = HBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 12)
	_choices_box.visible = false
	vbox.add_child(_choices_box)

	for i in range(3):
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		btn.add_theme_font_size_override("font_size", 14)
		var idx := i
		btn.pressed.connect(func() -> void: _pick_choice(idx))
		_choices_box.add_child(btn)
		_choice_buttons.append(btn)


func start_sequence(seq_id: String, steps: Array[Dictionary], on_finish: Callable = Callable()) -> void:
	if is_playing:
		return

	_sequence_id = seq_id
	_steps = steps
	_step_idx = 0
	_on_finish = on_finish
	is_playing = true

	_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player):
		_camera = _player.get_node_or_null("Camera2D") as Camera2D
		if _camera != null:
			_saved_offset = _camera.offset

	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_set_bars(1.0, true)
	_run_current_step()


func _process(delta: float) -> void:
	if not is_playing:
		return

	if _typing:
		_visible_chars += 46.0 * delta
		var count := mini(int(_visible_chars), _full_text.length())
		_text_label.visible_characters = count
		_blip_accum += delta
		if _blip_accum >= 0.065 and count < _full_text.length():
			_blip_accum = 0.0
			Sfx.play_voice_blip(_voice_pitch)
		if count >= _full_text.length():
			_finish_typing()


func _input(event: InputEvent) -> void:
	if not is_playing:
		return

	if _waiting_for_choice and not _typing:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1:
					_pick_choice(0)
					get_viewport().set_input_as_handled()
				KEY_2:
					_pick_choice(1)
					get_viewport().set_input_as_handled()
				KEY_3:
					_pick_choice(2)
					get_viewport().set_input_as_handled()
		return

	var advance := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			advance = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true

	if advance:
		if _typing:
			_text_label.visible_characters = _full_text.length()
			_finish_typing()
			get_viewport().set_input_as_handled()
		elif _waiting_for_advance:
			_waiting_for_advance = false
			_advance_step()
			get_viewport().set_input_as_handled()


func _run_current_step() -> void:
	if _step_idx >= _steps.size():
		_end_sequence()
		return

	var step := _steps[_step_idx]
	var kind: String = step.get("type", "line")

	match kind:
		"fade_from_black":
			_panel.visible = false
			_fade_rect.modulate.a = 1.0
			var dur: float = step.get("duration", 1.1)
			var tw := create_tween()
			tw.tween_property(_fade_rect, "modulate:a", 0.0, dur)
			tw.tween_callback(_advance_step)
		"camera_pan":
			_panel.visible = false
			var target: Vector2 = step.get("target", Vector2.ZERO)
			var dur: float = step.get("duration", 0.9)
			if _camera != null and is_instance_valid(_player):
				var goal_offset := target - _player.global_position
				var tw := create_tween()
				tw.tween_property(_camera, "offset", goal_offset, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				tw.tween_callback(_advance_step)
			else:
				_advance_step()
		"camera_reset":
			_panel.visible = false
			var dur: float = step.get("duration", 0.65)
			if _camera != null:
				var tw := create_tween()
				tw.tween_property(_camera, "offset", _saved_offset, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				tw.tween_callback(_advance_step)
			else:
				_advance_step()
		"wait":
			var dur: float = step.get("duration", 0.4)
			var tw := create_tween()
			tw.tween_interval(dur)
			tw.tween_callback(_advance_step)
		"callback":
			var cb: Callable = step.get("callback", Callable())
			if cb.is_valid():
				cb.call()
			_advance_step()
		"line":
			_show_line(step)
		"choice":
			_show_line(step, true)
		_:
			_advance_step()


func _show_line(step: Dictionary, has_choices: bool = false) -> void:
	var speaker: String = step.get("speaker", "You")
	var style_info: Dictionary = SPEAKER_STYLES.get(speaker, SPEAKER_STYLES["You"])
	var accent: Color = style_info["color"]

	_voice_pitch = style_info["pitch"]
	_speaker_label.text = speaker.to_upper()
	_speaker_label.add_theme_color_override("font_color", accent)
	_portrait_bg.color = accent.darkened(0.62)
	_portrait_label.text = style_info["tag"]
	_portrait_label.add_theme_color_override("font_color", accent)

	_full_text = step.get("text", "")
	_text_label.text = _full_text
	_text_label.visible_characters = 0
	_visible_chars = 0.0
	_blip_accum = 0.0
	_typing = true
	_waiting_for_advance = false
	_waiting_for_choice = false
	_choices_box.visible = false
	_continue_label.visible = false
	_panel.visible = true

	if has_choices:
		_current_choices.clear()
		for ch in step.get("choices", []):
			_current_choices.append(ch)
		_waiting_for_choice = true
		for i in range(_choice_buttons.size()):
			if i < _current_choices.size():
				_choice_buttons[i].text = "[%d] %s" % [i + 1, _current_choices[i]["label"]]
				_choice_buttons[i].visible = true
			else:
				_choice_buttons[i].visible = false


func _finish_typing() -> void:
	_typing = false
	if _waiting_for_choice:
		_choices_box.visible = true
		_continue_label.visible = false
	else:
		_waiting_for_advance = true
		_continue_label.visible = true


func _pick_choice(index: int) -> void:
	if not _waiting_for_choice or _typing or index < 0 or index >= _current_choices.size():
		return

	var choice := _current_choices[index]
	_waiting_for_choice = false
	_choices_box.visible = false
	Sfx.play_pickup()

	var cb: Callable = choice.get("callback", Callable())
	if cb.is_valid():
		cb.call()

	# Allow choice-specific follow-up lines inserted right after this step
	var reply_steps: Array = choice.get("next", [])
	if not reply_steps.is_empty():
		var insert_at := _step_idx + 1
		for rs in reply_steps:
			_steps.insert(insert_at, rs)
			insert_at += 1

	_advance_step()


func _advance_step() -> void:
	_step_idx += 1
	_run_current_step()


func _end_sequence() -> void:
	is_playing = false
	_panel.visible = false
	_choices_box.visible = false
	_fade_rect.modulate.a = 0.0
	_set_bars(0.0, true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if _camera != null:
		_camera.offset = _saved_offset

	var finished_id := _sequence_id
	var cb := _on_finish
	_on_finish = Callable()

	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	sequence_finished.emit(finished_id)
	if cb.is_valid():
		cb.call()


func _set_bars(amount: float, animate: bool) -> void:
	var top_target := lerpf(-68.0, 0.0, amount)
	var bot_target := lerpf(0.0, -68.0, amount)
	if animate:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_top_bar, "offset_top", top_target, 0.25).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_top_bar, "offset_bottom", top_target + 68.0, 0.25).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_bottom_bar, "offset_top", bot_target, 0.25).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_bottom_bar, "offset_bottom", bot_target + 68.0, 0.25).set_trans(Tween.TRANS_QUAD)
	else:
		_top_bar.offset_top = top_target
		_top_bar.offset_bottom = top_target + 68.0
		_bottom_bar.offset_top = bot_target
		_bottom_bar.offset_bottom = bot_target + 68.0
