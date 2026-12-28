extends Control

var _spread: float = 0.0
var _base_gap: float = 6.0
var _tick_length: float = 7.0
var _color: Color = Color(1.0, 1.0, 1.0, 0.92)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_spread = maxf(_spread - 32.0 * delta, 0.0)
	queue_redraw()


func pulse() -> void:
	_spread = minf(_spread + 5.5, 10.0)


func _draw() -> void:
	var pos := get_local_mouse_position()
	var g := _base_gap + _spread
	var l := _tick_length
	var shadow := Color(0.0, 0.0, 0.0, 0.55)

	# Dark outline for visibility on bright surfaces
	draw_line(pos + Vector2(-g - l, 0), pos + Vector2(-g, 0), shadow, 3.5)
	draw_line(pos + Vector2(g, 0), pos + Vector2(g + l, 0), shadow, 3.5)
	draw_line(pos + Vector2(0, -g - l), pos + Vector2(0, -g), shadow, 3.5)
	draw_line(pos + Vector2(0, g), pos + Vector2(0, g + l), shadow, 3.5)

	# Crisp white ticks
	draw_line(pos + Vector2(-g - l, 0), pos + Vector2(-g, 0), _color, 1.8)
	draw_line(pos + Vector2(g, 0), pos + Vector2(g + l, 0), _color, 1.8)
	draw_line(pos + Vector2(0, -g - l), pos + Vector2(0, -g), _color, 1.8)
	draw_line(pos + Vector2(0, g), pos + Vector2(0, g + l), _color, 1.8)

	# Center dot
	draw_circle(pos, 2.5, shadow)
	draw_circle(pos, 1.5, Color(1.0, 0.9, 0.3, 0.95))
