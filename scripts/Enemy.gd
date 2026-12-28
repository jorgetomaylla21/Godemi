extends CharacterBody2D

signal died(score_value: int)
signal split_spawned(child_enemy: Node2D)

enum EnemyType { CHASER, SPRINTER, TANK, SHOOTER, SPLITTER, MINI_CHASER }

const PickupCrateScript = preload("res://scripts/pickup_crate.gd")
const EnemyBulletScript = preload("res://scripts/enemy_bullet.gd")
const XpGemScript = preload("res://scripts/xp_gem.gd")

@export var enemy_type: EnemyType = EnemyType.CHASER
@export var speed: float = 150.0
@export var max_health: int = 3
@export var contact_damage: int = 20
@export var score_value: int = 10
@export var xp_value: int = 10
@export var knockback_strength: float = 240.0
@export var knockback_resistance: float = 0.0
@export var drop_chance: float = 0.14

var health: int = 0
var player: CharacterBody2D
var _radius: float = 20.0
var _flash_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _base_body_color: Color = Color(0.92, 0.25, 0.28, 1.0)
var _configured: bool = false

# Sprinter state
var _dash_cooldown: float = 1.6
var _dash_telegraph: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT

# Shooter state
var _shoot_cooldown: float = 1.8
var _shoot_telegraph: float = 0.0
var _strafe_sign: float = 1.0

@onready var body_poly: Polygon2D = $Body
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
	if not _configured:
		configure(enemy_type)
	else:
		_apply_visuals()

	player = get_tree().get_first_node_in_group("player")
	_strafe_sign = -1.0 if randf() < 0.5 else 1.0


func configure(type: EnemyType) -> void:
	enemy_type = type
	_configured = true

	match enemy_type:
		EnemyType.CHASER:
			_radius = 20.0
			max_health = 3
			speed = 150.0
			contact_damage = 20
			score_value = 10
			xp_value = 10
			knockback_resistance = 0.0
			_base_body_color = Color(0.92, 0.25, 0.28, 1.0)
			drop_chance = 0.12
		EnemyType.SPRINTER:
			_radius = 17.0
			max_health = 2
			speed = 190.0
			contact_damage = 16
			score_value = 15
			xp_value = 12
			knockback_resistance = 0.0
			_base_body_color = Color(0.98, 0.85, 0.22, 1.0)
			_dash_cooldown = randf_range(1.1, 2.0)
			drop_chance = 0.12
		EnemyType.TANK:
			_radius = 28.0
			max_health = 12
			speed = 86.0
			contact_damage = 30
			score_value = 35
			xp_value = 28
			knockback_resistance = 0.78
			_base_body_color = Color(0.62, 0.34, 0.92, 1.0)
			drop_chance = 0.28
		EnemyType.SHOOTER:
			_radius = 20.0
			max_health = 4
			speed = 120.0
			contact_damage = 15
			score_value = 25
			xp_value = 20
			knockback_resistance = 0.15
			_base_body_color = Color(1.0, 0.54, 0.18, 1.0)
			_shoot_cooldown = randf_range(1.2, 2.2)
			drop_chance = 0.16
		EnemyType.SPLITTER:
			_radius = 23.0
			max_health = 5
			speed = 125.0
			contact_damage = 18
			score_value = 20
			xp_value = 16
			knockback_resistance = 0.1
			_base_body_color = Color(0.24, 0.82, 0.42, 1.0)
			drop_chance = 0.16
		EnemyType.MINI_CHASER:
			_radius = 13.0
			max_health = 2
			speed = 215.0
			contact_damage = 10
			score_value = 8
			xp_value = 8
			knockback_resistance = 0.0
			_base_body_color = Color(0.48, 0.95, 0.45, 1.0)
			drop_chance = 0.06

	health = max_health
	if is_node_ready():
		_apply_visuals()


func _apply_visuals() -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.visible = false
	health_bar.offset_left = -_radius
	health_bar.offset_right = _radius
	health_bar.offset_top = -_radius - 14.0
	health_bar.offset_bottom = -_radius - 8.0

	var circle := CircleShape2D.new()
	circle.radius = _radius
	collision_shape.shape = circle

	body_poly.color = _base_body_color
	body_poly.rotation = 0.0

	match enemy_type:
		EnemyType.SPRINTER:
			body_poly.polygon = PackedVector2Array([
				Vector2(_radius * 1.25, 0.0),
				Vector2(-_radius * 0.95, -_radius * 0.82),
				Vector2(-_radius * 0.55, 0.0),
				Vector2(-_radius * 0.95, _radius * 0.82),
			])
		EnemyType.TANK:
			var hex := PackedVector2Array()
			for i in range(6):
				var a := TAU * float(i) / 6.0 + PI / 6.0
				hex.append(Vector2(cos(a), sin(a)) * _radius)
			body_poly.polygon = hex
		EnemyType.SHOOTER:
			body_poly.polygon = PackedVector2Array([
				Vector2(0.0, -_radius * 1.1),
				Vector2(_radius * 1.1, 0.0),
				Vector2(0.0, _radius * 1.1),
				Vector2(-_radius * 1.1, 0.0),
			])
		_:
			var pts := PackedVector2Array()
			for i in range(28):
				var angle := TAU * float(i) / 28.0
				pts.append(Vector2(cos(angle), sin(angle)) * _radius)
			body_poly.polygon = pts


func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			body_poly.color = _base_body_color

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 1200.0 * delta)

	var move_vel := Vector2.ZERO
	if is_instance_valid(player):
		var to_player := global_position.direction_to(player.global_position)
		var dist := global_position.distance_to(player.global_position)

		match enemy_type:
			EnemyType.SPRINTER:
				move_vel = _update_sprinter(delta, to_player)
			EnemyType.SHOOTER:
				move_vel = _update_shooter(delta, to_player, dist)
			_:
				move_vel = to_player * speed

	velocity = move_vel + _knockback_velocity
	move_and_slide()


func _update_sprinter(delta: float, to_player: Vector2) -> Vector2:
	if _dash_timer > 0.0:
		_dash_timer -= delta
		body_poly.rotation = _dash_dir.angle()
		return _dash_dir * 385.0

	if _dash_telegraph > 0.0:
		_dash_telegraph -= delta
		body_poly.rotation = _dash_dir.angle()
		if _flash_timer <= 0.0:
			body_poly.color = _base_body_color.lightened(0.45)
		if _dash_telegraph <= 0.0:
			body_poly.color = _base_body_color
			_dash_timer = 0.36
			_dash_cooldown = randf_range(1.9, 2.7)
		return Vector2.ZERO

	body_poly.rotation = to_player.angle()
	_dash_cooldown -= delta
	if _dash_cooldown <= 0.0:
		_dash_dir = to_player
		_dash_telegraph = 0.28
		return Vector2.ZERO

	return to_player * speed


func _update_shooter(delta: float, to_player: Vector2, dist: float) -> Vector2:
	var move_vel := Vector2.ZERO
	if dist > 390.0:
		move_vel = to_player * speed
	elif dist < 225.0:
		move_vel = -to_player * speed * 0.9
	else:
		var tangent := Vector2(-to_player.y, to_player.x) * _strafe_sign
		move_vel = tangent * speed * 0.6

	if _shoot_telegraph > 0.0:
		_shoot_telegraph -= delta
		if _flash_timer <= 0.0:
			body_poly.color = Color(1.0, 0.92, 0.55, 1.0)
		if _shoot_telegraph <= 0.0:
			body_poly.color = _base_body_color
			_fire_enemy_bullet(to_player)
			_shoot_cooldown = randf_range(1.9, 2.8)
		return move_vel * 0.35

	_shoot_cooldown -= delta
	if _shoot_cooldown <= 0.0 and dist < 560.0:
		_shoot_telegraph = 0.42

	return move_vel


func _fire_enemy_bullet(dir: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return

	var bullet := Area2D.new()
	bullet.set_script(EnemyBulletScript)
	bullet.direction = dir if dir != Vector2.ZERO else Vector2.RIGHT
	bullet.damage = 15
	bullet.speed = 360.0
	parent.call_deferred("add_child", bullet)
	bullet.position = global_position + dir * (_radius + 6.0)


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO, knockback_mult: float = 1.0) -> void:
	if health <= 0:
		return

	health = max(health - amount, 0)
	health_bar.value = health
	health_bar.visible = health > 0 and health < max_health

	_flash_timer = 0.09
	body_poly.color = Color(1.0, 1.0, 1.0, 1.0)

	if knockback_dir != Vector2.ZERO:
		_knockback_velocity = knockback_dir.normalized() * knockback_strength * knockback_mult * (1.0 - knockback_resistance)

	_spawn_damage_number(amount)

	if health <= 0:
		Sfx.play_enemy_pop()
		_shake_player_camera(6.5 if enemy_type == EnemyType.TANK else 4.5)
		_spawn_death_burst()
		_spawn_xp_gem()
		_maybe_drop_crate()
		if enemy_type == EnemyType.SPLITTER:
			_spawn_split_children()
		died.emit(score_value)
		queue_free()
	else:
		Sfx.play_hit()
		_shake_player_camera(1.8)


func _spawn_split_children() -> void:
	var parent := get_parent()
	if parent == null or scene_file_path.is_empty():
		return

	var packed := load(scene_file_path) as PackedScene
	if packed == null:
		return

	var perp := Vector2.RIGHT
	if is_instance_valid(player):
		var to_p := global_position.direction_to(player.global_position)
		perp = Vector2(-to_p.y, to_p.x)

	for s in [-1.0, 1.0]:
		var child = packed.instantiate()
		child.configure(EnemyType.MINI_CHASER)
		child.position = global_position + perp * s * 16.0
		child._knockback_velocity = perp * s * 190.0
		parent.call_deferred("add_child", child)
		split_spawned.emit(child)


func _spawn_xp_gem() -> void:
	var parent := get_parent()
	if parent == null:
		return

	var gem := Area2D.new()
	gem.set_script(XpGemScript)
	gem.xp_value = xp_value
	gem.position = global_position + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	parent.call_deferred("add_child", gem)


func _maybe_drop_crate() -> void:
	if randf() > drop_chance:
		return
	var parent := get_parent()
	if parent == null:
		return

	var crate := Area2D.new()
	crate.set_script(PickupCrateScript)
	var roll := randf()
	if roll < 0.45:
		crate.crate_type = 0 # HEALTH
	elif roll < 0.75:
		crate.crate_type = 1 # AMMO
	else:
		crate.crate_type = 2 # OVERCHARGE
	crate.position = global_position
	parent.call_deferred("add_child", crate)


func _shake_player_camera(amount: float) -> void:
	if is_instance_valid(player) and player.has_method("add_shake"):
		player.add_shake(amount)


func _spawn_damage_number(amount: int) -> void:
	var parent := get_parent()
	if parent == null:
		return

	var label := Label.new()
	label.text = str(amount)
	label.z_index = 20
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	label.global_position = global_position + Vector2(randf_range(-10.0, 10.0), -_radius - 8.0)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 32.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


func _spawn_death_burst() -> void:
	var parent := get_parent()
	if parent == null:
		return

	var particles := CPUParticles2D.new()
	particles.z_index = 15
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 20 if enemy_type == EnemyType.TANK else 14
	particles.lifetime = 0.45
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 90.0
	particles.initial_velocity_max = 240.0 if enemy_type == EnemyType.TANK else 220.0
	particles.damping_min = 180.0
	particles.damping_max = 260.0
	particles.scale_amount_min = 4.0 if enemy_type == EnemyType.TANK else 3.0
	particles.scale_amount_max = 8.0 if enemy_type == EnemyType.TANK else 6.0
	particles.color = _base_body_color
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles)
	particles.global_position = global_position
	particles.emitting = true
