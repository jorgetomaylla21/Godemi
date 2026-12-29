extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal weapon_changed(weapon_index: int, weapon_name: String, ammo: int, mag_size: int, is_reloading: bool, reload_progress: float)
signal dash_changed(ready_ratio: float)
signal buff_changed(buff_name: String, time_left: float)
signal shot
signal died

@export var speed: float = 300.0
@export var max_health: int = 100
@export var invulnerability_duration: float = 0.75
@export var look_ahead_distance: float = 70.0
@export var look_ahead_smoothing: float = 8.0
@export var shake_decay: float = 28.0

@export var dash_speed: float = 920.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 1.1

# Upgradeable stats (boosted by Level-Up cards)
var fire_rate_multiplier: float = 1.0
var bonus_damage: int = 0
var reload_multiplier: float = 1.0
var xp_magnet_radius: float = 115.0

@export var weapons: Array[Resource] = [
	preload("res://resources/weapons/pistol.tres"),
	preload("res://resources/weapons/shotgun.tres"),
	preload("res://resources/weapons/smg.tres"),
	preload("res://resources/weapons/sniper.tres"),
	preload("res://resources/weapons/launcher.tres"),
]

var health: int = 0
var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

var _current_weapon_idx: int = 0
var _ammo_by_weapon: Array[int] = []
var _fire_cooldown: float = 0.0
var _is_reloading: bool = false
var _reload_timer: float = 0.0
var _overcharge_timer: float = 0.0

var _invulnerable_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_ghost_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.RIGHT

var _muzzle_flash_timer: float = 0.0
var _shake_strength: float = 0.0
var _look_offset: Vector2 = Vector2.ZERO
var _is_dead: bool = false

@onready var body_poly: Polygon2D = $Body
@onready var gun: Polygon2D = $Gun
@onready var muzzle: Marker2D = $Muzzle
@onready var muzzle_flash: Polygon2D = $Muzzle/MuzzleFlash
@onready var hurtbox: Area2D = $Hurtbox
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	health = max_health
	var points := PackedVector2Array()
	var radius := 20.0

	for i in range(32):
		var angle := TAU * i / 32
		points.append(Vector2(cos(angle), sin(angle)) * radius)

	body_poly.polygon = points

	_ammo_by_weapon.clear()
	for w in weapons:
		_ammo_by_weapon.append(w.mag_size)

	_equip_weapon(0, true)
	health_changed.emit(health, max_health)
	dash_changed.emit(1.0)
	buff_changed.emit("", 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or get_tree().paused:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				_equip_weapon(0)
			KEY_2:
				_equip_weapon(1)
			KEY_3:
				_equip_weapon(2)
			KEY_4:
				_equip_weapon(3)
			KEY_5:
				_equip_weapon(4)
			KEY_R:
				_start_reload()
			KEY_SPACE, KEY_SHIFT:
				_try_dash()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_equip_weapon((_current_weapon_idx - 1 + weapons.size()) % weapons.size())
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_equip_weapon((_current_weapon_idx + 1) % weapons.size())


func _physics_process(delta: float) -> void:
	_update_camera(delta)

	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0:
			muzzle_flash.visible = false

	gun.position.x = lerpf(gun.position.x, 0.0, 20.0 * delta)

	if _is_dead:
		return

	_update_timers(delta)

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _dash_timer > 0.0:
		collision_mask = 1 # pass cleanly through enemies while dashing
		velocity = _dash_direction * dash_speed
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_dash_ghost_timer = 0.032
			_spawn_dash_ghost()
	else:
		collision_mask = 5 # world + enemy
		velocity = input_dir * speed
	move_and_slide()

	var mouse_direction := global_position.direction_to(get_global_mouse_position())
	if mouse_direction != Vector2.ZERO:
		rotation = mouse_direction.angle()

	_handle_firing(mouse_direction)

	if _invulnerable_timer > 0.0:
		_invulnerable_timer -= delta
		if _invulnerable_timer <= 0.0:
			_invulnerable_timer = 0.0
			modulate.a = 1.0
		else:
			modulate.a = 0.35 if fmod(_invulnerable_timer, 0.14) < 0.07 else 1.0
	elif _dash_timer <= 0.0:
		_check_contact_damage()


func _update_timers(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)

	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
		var ratio := 1.0 - (_dash_cooldown_timer / dash_cooldown) if dash_cooldown > 0.0 else 1.0
		dash_changed.emit(clampf(ratio, 0.0, 1.0))

	if _overcharge_timer > 0.0:
		_overcharge_timer = maxf(_overcharge_timer - delta, 0.0)
		if _overcharge_timer > 0.0:
			buff_changed.emit("OVERCHARGE", _overcharge_timer)
		else:
			buff_changed.emit("", 0.0)

	if _is_reloading:
		var w = _get_current_weapon()
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_is_reloading = false
			_ammo_by_weapon[_current_weapon_idx] = w.mag_size
			_emit_weapon_state()
		else:
			var total_reload := maxf(w.reload_time * reload_multiplier, 0.15)
			var progress := 1.0 - (_reload_timer / total_reload)
			weapon_changed.emit(_current_weapon_idx, w.weapon_name, _ammo_by_weapon[_current_weapon_idx], w.mag_size, true, clampf(progress, 0.0, 1.0))


func _handle_firing(mouse_direction: Vector2) -> void:
	if weapons.is_empty() or _is_reloading or _fire_cooldown > 0.0:
		return

	var w = _get_current_weapon()
	var wants_fire := Input.is_action_pressed("shoot") if w.automatic else Input.is_action_just_pressed("shoot")
	if not wants_fire:
		return

	if _overcharge_timer <= 0.0 and w.mag_size > 0 and _ammo_by_weapon[_current_weapon_idx] <= 0:
		_start_reload()
		return

	var fire_dir := mouse_direction if mouse_direction != Vector2.ZERO else Vector2.RIGHT.rotated(rotation)
	shoot(w, fire_dir)


func shoot(w: Resource, dir: Vector2) -> void:
	var spread_rad := deg_to_rad(w.spread_degrees)
	for i in range(maxi(1, w.pellets)):
		var offset := randf_range(-spread_rad * 0.5, spread_rad * 0.5) if spread_rad > 0.0 else 0.0
		var pellet_dir := dir.rotated(offset)
		var bullet = bullet_scene.instantiate()
		get_parent().add_child(bullet)
		bullet.global_position = muzzle.global_position
		bullet.setup(w, pellet_dir)
		bullet.damage += bonus_damage

	var rate_mult := fire_rate_multiplier * (1.5 if _overcharge_timer > 0.0 else 1.0)
	_fire_cooldown = 1.0 / maxf(w.fire_rate * rate_mult, 0.1)

	if _overcharge_timer <= 0.0 and w.mag_size > 0:
		_ammo_by_weapon[_current_weapon_idx] = maxi(_ammo_by_weapon[_current_weapon_idx] - 1, 0)

	muzzle_flash.visible = true
	muzzle_flash.scale = Vector2(randf_range(0.85, 1.35), randf_range(0.75, 1.25))
	_muzzle_flash_timer = 0.045
	gun.position.x = -minf(8.0, 3.0 + w.screen_shake * 0.55)

	add_shake(w.screen_shake)
	Sfx.play_shoot()
	shot.emit()

	if _overcharge_timer <= 0.0 and w.mag_size > 0 and _ammo_by_weapon[_current_weapon_idx] <= 0:
		_start_reload()
	else:
		_emit_weapon_state()


func _equip_weapon(index: int, force: bool = false) -> void:
	if weapons.is_empty():
		return
	index = clampi(index, 0, weapons.size() - 1)
	if not force and index == _current_weapon_idx:
		_emit_weapon_state()
		return

	_current_weapon_idx = index
	_is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = minf(_fire_cooldown, 0.12)

	var w = _get_current_weapon()
	var l: float = w.gun_length
	var hw: float = w.gun_width * 0.5
	gun.polygon = PackedVector2Array([
		Vector2(8.0, -hw),
		Vector2(l, -hw * 0.8),
		Vector2(l, hw * 0.8),
		Vector2(8.0, hw),
	])
	gun.color = w.gun_color
	muzzle.position = Vector2(l + 2.0, 0.0)
	_emit_weapon_state()


func _start_reload() -> void:
	if _is_reloading or weapons.is_empty():
		return
	var w = _get_current_weapon()
	if w.mag_size <= 0 or _ammo_by_weapon[_current_weapon_idx] >= w.mag_size:
		return

	_is_reloading = true
	_reload_timer = maxf(w.reload_time * reload_multiplier, 0.15)
	Sfx.play_reload()
	weapon_changed.emit(_current_weapon_idx, w.weapon_name, _ammo_by_weapon[_current_weapon_idx], w.mag_size, true, 0.0)


func _try_dash() -> void:
	if _dash_cooldown_timer > 0.0 or _dash_timer > 0.0:
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_direction = input_dir.normalized() if input_dir != Vector2.ZERO else Vector2.RIGHT.rotated(rotation)
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	_dash_ghost_timer = 0.0
	add_shake(2.5)
	Sfx.play_dash()
	dash_changed.emit(0.0)


func _spawn_dash_ghost() -> void:
	var parent := get_parent()
	if parent == null:
		return

	var ghost := Polygon2D.new()
	ghost.polygon = body_poly.polygon
	ghost.color = Color(0.22, 0.78, 0.95, 0.45)
	ghost.z_index = -1
	parent.add_child(ghost)
	ghost.global_position = global_position

	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tween.tween_callback(ghost.queue_free)


func heal(amount: int) -> void:
	if _is_dead:
		return
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)


func refill_all_ammo() -> void:
	_is_reloading = false
	_reload_timer = 0.0
	for i in range(weapons.size()):
		_ammo_by_weapon[i] = weapons[i].mag_size
	_emit_weapon_state()


func activate_overcharge(duration: float) -> void:
	_overcharge_timer = maxf(_overcharge_timer, duration)
	_is_reloading = false
	_reload_timer = 0.0
	_emit_weapon_state()
	buff_changed.emit("OVERCHARGE", _overcharge_timer)


func apply_upgrade(upgrade_id: String) -> void:
	match upgrade_id:
		"rapid_fire":
			fire_rate_multiplier *= 1.18
		"heavy_rounds":
			bonus_damage += 1
		"swift_boots":
			speed *= 1.12
		"vitality":
			max_health += 25
			health = mini(health + 25, max_health)
			health_changed.emit(health, max_health)
		"sleight":
			reload_multiplier = maxf(reload_multiplier * 0.8, 0.35)
			dash_cooldown = maxf(dash_cooldown * 0.82, 0.35)
		"magnet":
			xp_magnet_radius += 60.0


func _get_current_weapon() -> Resource:
	return weapons[_current_weapon_idx]


func _emit_weapon_state() -> void:
	if weapons.is_empty():
		return
	var w = _get_current_weapon()
	weapon_changed.emit(_current_weapon_idx, w.weapon_name, _ammo_by_weapon[_current_weapon_idx], w.mag_size, _is_reloading, 0.0)


func _update_camera(delta: float) -> void:
	var target_look := Vector2.ZERO
	if not _is_dead:
		var mouse_offset := get_global_mouse_position() - global_position
		target_look = (mouse_offset * 0.2).limit_length(look_ahead_distance)
	_look_offset = _look_offset.lerp(target_look, look_ahead_smoothing * delta)

	var shake_vec := Vector2.ZERO
	if _shake_strength > 0.0:
		shake_vec = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_strength
		_shake_strength = maxf(_shake_strength - shake_decay * delta, 0.0)

	camera.offset = _look_offset + shake_vec


func add_shake(amount: float) -> void:
	_shake_strength = minf(_shake_strength + amount, 18.0)


func _check_contact_damage() -> void:
	for body in hurtbox.get_overlapping_bodies():
		if body.is_in_group("enemies"):
			var dmg = body.get("contact_damage")
			take_damage(dmg if dmg != null else 20)
			if body.has_method("apply_knockback"):
				var push_dir := global_position.direction_to(body.global_position)
				if push_dir == Vector2.ZERO:
					push_dir = Vector2.RIGHT
				body.apply_knockback(push_dir, 280.0)
			break


func take_damage(amount: int) -> void:
	if _is_dead or _invulnerable_timer > 0.0 or _dash_timer > 0.0:
		return

	health = max(health - amount, 0)
	health_changed.emit(health, max_health)
	Sfx.play_player_hurt()
	add_shake(9.0)

	if health <= 0:
		_is_dead = true
		modulate.a = 1.0
		died.emit()
	else:
		_invulnerable_timer = invulnerability_duration
