extends Area2D

@export var speed: float = 360.0
@export var damage: int = 15
@export var lifetime: float = 4.5
@export var radius: float = 6.5

var direction: Vector2 = Vector2.RIGHT
var _age: float = 0.0


func _ready() -> void:
	collision_layer = 16 # enemy_bullet
	collision_mask = 3 # world + player
	monitoring = true
	monitorable = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)

	var notifier := VisibleOnScreenNotifier2D.new()
	notifier.rect = Rect2(-radius - 2.0, -radius - 2.0, (radius + 2.0) * 2.0, (radius + 2.0) * 2.0)
	notifier.screen_exited.connect(queue_free)
	add_child(notifier)

	body_entered.connect(_on_body_entered)
	z_index = 6
	queue_redraw()


func _physics_process(delta: float) -> void:
	var step := direction.normalized() * speed * delta
	var next_pos := global_position + step

	# Swept wall check so enemy bullets never tunnel through thin walls or corners
	var query := PhysicsRayQueryParameters2D.create(global_position, next_pos, 1)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return

	global_position = next_pos
	_age += delta
	if _age >= lifetime:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 2.0, Color(1.0, 0.35, 0.1, 0.35))
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.45, 0.12, 1.0))
	draw_circle(Vector2.ZERO, radius * 0.45, Color(1.0, 0.94, 0.72, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()
