extends Area2D

signal collected

enum Type { HEALTH, AMMO, OVERCHARGE }

@export var crate_type: Type = Type.HEALTH
@export var lifetime: float = 15.0

var _age: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # player
	monitoring = true
	monitorable = false

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 24)
	shape.shape = rect
	add_child(shape)

	_base_y = position.y
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	position.y = _base_y + sin(_age * 4.5) * 3.0
	if _age > lifetime - 3.0:
		modulate.a = 0.35 if fmod(_age, 0.24) < 0.12 else 1.0


func _draw() -> void:
	var bg_color := Color(0.16, 0.18, 0.24, 0.95)
	var accent := _get_accent_color()

	draw_rect(Rect2(-12, -12, 24, 24), bg_color, true)
	draw_rect(Rect2(-12, -12, 24, 24), accent, false, 2.5)

	match crate_type:
		Type.HEALTH:
			draw_rect(Rect2(-7, -2.5, 14, 5), accent, true)
			draw_rect(Rect2(-2.5, -7, 5, 14), accent, true)
		Type.AMMO:
			draw_rect(Rect2(-6, -5, 3, 10), accent, true)
			draw_rect(Rect2(-1.5, -5, 3, 10), accent, true)
			draw_rect(Rect2(3, -5, 3, 10), accent, true)
		Type.OVERCHARGE:
			var pts := PackedVector2Array([
				Vector2(2, -8),
				Vector2(-5, 1),
				Vector2(0, 1),
				Vector2(-2, 8),
				Vector2(5, -1),
				Vector2(0, -1),
			])
			draw_colored_polygon(pts, accent)


func _get_accent_color() -> Color:
	match crate_type:
		Type.HEALTH:
			return Color(0.28, 0.9, 0.48, 1.0)
		Type.AMMO:
			return Color(0.32, 0.85, 1.0, 1.0)
		_:
			return Color(1.0, 0.78, 0.2, 1.0)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	var text := ""
	match crate_type:
		Type.HEALTH:
			if body.has_method("heal"):
				body.heal(25)
			text = "+25 HP"
		Type.AMMO:
			if body.has_method("refill_all_ammo"):
				body.refill_all_ammo()
			text = "RELOADED"
		Type.OVERCHARGE:
			if body.has_method("activate_overcharge"):
				body.activate_overcharge(8.0)
			text = "OVERCHARGE!"

	Sfx.play_pickup()
	_spawn_pickup_text(text, _get_accent_color())
	collected.emit()
	queue_free()


func _spawn_pickup_text(text: String, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return

	var label := Label.new()
	label.text = text
	label.z_index = 25
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	label.global_position = global_position + Vector2(-28.0, -26.0)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 34.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)
