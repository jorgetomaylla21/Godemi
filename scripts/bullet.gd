extends Area2D

@export var speed: float = 850.0
@export var damage: int = 1
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var pierce_left: int = 0
var explosion_radius: float = 0.0
var knockback_multiplier: float = 1.0
var bullet_radius: float = 5.0
var bullet_color: Color = Color(1.0, 0.9, 0.3, 1.0)

var _age: float = 0.0
var _hit_ids: Dictionary = {}
var _has_exploded: bool = false

@onready var body_poly: Polygon2D = $Body
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var notifier: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D


func _ready() -> void:
	_apply_visuals()


func setup(weapon: Resource, dir: Vector2) -> void:
	direction = dir.normalized()
	rotation = direction.angle()
	speed = weapon.bullet_speed
	damage = weapon.damage
	lifetime = weapon.bullet_lifetime
	pierce_left = weapon.pierce_count
	explosion_radius = weapon.explosion_radius
	knockback_multiplier = weapon.knockback_multiplier
	bullet_radius = weapon.bullet_radius
	bullet_color = weapon.bullet_color
	_apply_visuals()


func _apply_visuals() -> void:
	if not is_node_ready():
		return

	var circle := CircleShape2D.new()
	circle.radius = bullet_radius
	collision_shape.shape = circle

	var r := bullet_radius
	notifier.rect = Rect2(-r - 2.0, -r - 2.0, (r + 2.0) * 2.0, (r + 2.0) * 2.0)

	body_poly.color = bullet_color
	if pierce_left > 0:
		body_poly.polygon = PackedVector2Array([
			Vector2(-11.0, -2.5),
			Vector2(10.0, -1.6),
			Vector2(13.0, 0.0),
			Vector2(10.0, 1.6),
			Vector2(-11.0, 2.5),
		])
	else:
		var points := PackedVector2Array()
		for i in range(16):
			var angle := TAU * i / 16
			points.append(Vector2(cos(angle), sin(angle)) * r)
		body_poly.polygon = points


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		if explosion_radius > 0.0:
			_explode()
		else:
			queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _has_exploded:
		return

	if explosion_radius > 0.0:
		_explode()
		return

	var id := body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true

	if body.has_method("take_damage"):
		body.take_damage(damage, direction, knockback_multiplier)
		if pierce_left > 0:
			pierce_left -= 1
			return

	queue_free()


func _explode() -> void:
	if _has_exploded:
		return
	_has_exploded = true

	var center := global_position
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var dist := center.distance_to(enemy.global_position)
		if dist <= explosion_radius:
			var falloff := 1.0 - clampf((dist - explosion_radius * 0.4) / (explosion_radius * 0.6), 0.0, 1.0)
			var dealt := maxi(1, int(round(float(damage) * lerpf(0.5, 1.0, falloff))))
			var push_dir := center.direction_to(enemy.global_position)
			if push_dir == Vector2.ZERO:
				push_dir = Vector2.RIGHT
			if enemy.has_method("take_damage"):
				enemy.take_damage(dealt, push_dir, knockback_multiplier * lerpf(0.65, 1.15, falloff))

	var player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and player.has_method("add_shake"):
		player.add_shake(9.5)

	Sfx.play_explosion()
	_spawn_explosion_fx(center)
	queue_free()


func _spawn_explosion_fx(center: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return

	# Expanding blast circle
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(28):
		var angle := TAU * i / 28
		pts.append(Vector2(cos(angle), sin(angle)) * explosion_radius)
	ring.polygon = pts
	ring.color = Color(1.0, 0.55, 0.18, 0.55)
	ring.z_index = 12
	parent.add_child(ring)
	ring.global_position = center
	ring.scale = Vector2(0.15, 0.15)

	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)

	# Fiery debris burst
	var particles := CPUParticles2D.new()
	particles.z_index = 16
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 22
	particles.lifetime = 0.48
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 120.0
	particles.initial_velocity_max = 310.0
	particles.damping_min = 220.0
	particles.damping_max = 320.0
	particles.scale_amount_min = 4.0
	particles.scale_amount_max = 8.0
	particles.color = Color(1.0, 0.72, 0.22, 1.0)
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles)
	particles.global_position = center
	particles.emitting = true


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()
