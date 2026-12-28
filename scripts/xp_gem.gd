extends Area2D

@export var xp_value: int = 10
@export var lifetime: float = 20.0

var _age: float = 0.0
var _player: Node2D
var _collected: bool = false
var _magnet_speed: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # player
	monitoring = true
	monitorable = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	add_child(shape)

	_player = get_tree().get_first_node_in_group("player")
	body_entered.connect(_on_body_entered)
	z_index = 1
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	if _age > lifetime - 3.0:
		modulate.a = 0.35 if fmod(_age, 0.24) < 0.12 else 1.0

	if is_instance_valid(_player):
		var magnet_radius := 115.0
		var r = _player.get("xp_magnet_radius")
		if r != null:
			magnet_radius = float(r)

		var dist := global_position.distance_to(_player.global_position)
		if dist < magnet_radius:
			_magnet_speed = minf(_magnet_speed + 900.0 * delta, 520.0)
			global_position += global_position.direction_to(_player.global_position) * _magnet_speed * delta
			if dist < 24.0:
				_collect()


func _draw() -> void:
	var color := Color(0.45, 0.95, 0.78, 1.0)
	if xp_value >= 25:
		color = Color(0.88, 0.48, 1.0, 1.0)
	elif xp_value >= 16:
		color = Color(0.35, 0.78, 1.0, 1.0)

	var pts := PackedVector2Array([
		Vector2(0.0, -7.0),
		Vector2(5.5, 0.0),
		Vector2(0.0, 7.0),
		Vector2(-5.5, 0.0),
	])
	draw_colored_polygon(pts, color)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 1.0, 1.0, 0.6), 1.0)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_collect()


func _collect() -> void:
	if _collected:
		return
	_collected = true

	var game = get_tree().current_scene
	if is_instance_valid(game) and game.has_method("add_xp"):
		game.add_xp(xp_value)
	Sfx.play_xp()
	queue_free()
