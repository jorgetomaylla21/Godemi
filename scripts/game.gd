extends Node2D

const EnemyScript = preload("res://scripts/Enemy.gd")

@export var enemy_scene: PackedScene = preload("res://scenes/Enemy.tscn")
@export var initial_spawn_interval: float = 2.0
@export var min_spawn_interval: float = 0.45
@export var spawn_acceleration: float = 0.025
@export var max_enemies: int = 40
@export var spawn_margin: float = 80.0

const UPGRADE_POOL := [
	{"id": "rapid_fire", "title": "Rapid Fire", "desc": "+18% Fire Rate"},
	{"id": "heavy_rounds", "title": "Heavy Rounds", "desc": "+1 Bullet Damage"},
	{"id": "swift_boots", "title": "Swift Boots", "desc": "+12% Move Speed"},
	{"id": "vitality", "title": "Vitality", "desc": "+25 Max HP & Heal"},
	{"id": "sleight", "title": "Sleight of Hand", "desc": "-20% Reload & -18% Dash CD"},
	{"id": "magnet", "title": "Magnet Field", "desc": "+60 XP Magnet Range"},
]

var score: int = 0
var survival_time: float = 0.0
var is_game_over: bool = false
var is_level_up_open: bool = false

var level: int = 1
var xp: int = 0
var xp_to_next: int = 40
var _current_choices: Array[Dictionary] = []

var _spawn_timer: float = 0.0
var _health_fill_style: StyleBoxFlat

@onready var player: CharacterBody2D = $Player
@onready var world: Node2D = $World
@onready var health_bar: ProgressBar = $HUD/MarginContainer/VBoxContainer/HealthBar
@onready var health_label: Label = $HUD/MarginContainer/VBoxContainer/HealthBar/HealthLabel
@onready var xp_bar: ProgressBar = $HUD/MarginContainer/VBoxContainer/XPBar
@onready var xp_label: Label = $HUD/MarginContainer/VBoxContainer/XPBar/XPLabel
@onready var score_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/ScoreLabel
@onready var time_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/TimeLabel
@onready var biome_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/BiomeLabel
@onready var game_over_overlay: ColorRect = $HUD/GameOverOverlay
@onready var final_stats_label: Label = $HUD/GameOverOverlay/CenterContainer/VBoxContainer/FinalStatsLabel
@onready var restart_button: Button = $HUD/GameOverOverlay/CenterContainer/VBoxContainer/RestartButton
@onready var level_up_overlay: ColorRect = $HUD/LevelUpOverlay
@onready var card_buttons: Array[Button] = [
	$HUD/LevelUpOverlay/CenterContainer/VBoxContainer/CardsRow/Card1,
	$HUD/LevelUpOverlay/CenterContainer/VBoxContainer/CardsRow/Card2,
	$HUD/LevelUpOverlay/CenterContainer/VBoxContainer/CardsRow/Card3,
]
@onready var crosshair: Control = $HUD/Crosshair
@onready var weapon_name_label: Label = $HUD/BottomLeft/VBoxContainer/WeaponPanel/VBoxContainer/TopRow/WeaponNameLabel
@onready var ammo_label: Label = $HUD/BottomLeft/VBoxContainer/WeaponPanel/VBoxContainer/TopRow/AmmoLabel
@onready var reload_bar: ProgressBar = $HUD/BottomLeft/VBoxContainer/WeaponPanel/VBoxContainer/ReloadBar
@onready var weapon_slots_label: RichTextLabel = $HUD/BottomLeft/VBoxContainer/WeaponPanel/VBoxContainer/WeaponSlotsLabel
@onready var dash_bar: ProgressBar = $HUD/BottomLeft/VBoxContainer/DashBar
@onready var buff_label: Label = $HUD/BottomLeft/VBoxContainer/BuffLabel


func _ready() -> void:
	get_tree().paused = false
	game_over_overlay.visible = false
	level_up_overlay.visible = false
	crosshair.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_spawn_timer = initial_spawn_interval

	var fill_box = health_bar.get_theme_stylebox("fill")
	if fill_box is StyleBoxFlat:
		_health_fill_style = fill_box.duplicate()
		health_bar.add_theme_stylebox_override("fill", _health_fill_style)

	player.health_changed.connect(_on_player_health_changed)
	player.weapon_changed.connect(_on_weapon_changed)
	player.dash_changed.connect(_on_dash_changed)
	player.buff_changed.connect(_on_buff_changed)
	player.shot.connect(crosshair.pulse)
	player.died.connect(_on_player_died)
	world.biome_changed.connect(_on_biome_changed)
	restart_button.pressed.connect(_on_restart_pressed)

	for i in range(card_buttons.size()):
		card_buttons[i].pressed.connect(func() -> void: _choose_upgrade(i))

	for enemy in get_tree().get_nodes_in_group("enemies"):
		_connect_enemy_signals(enemy)

	_on_player_health_changed(player.health, player.max_health)
	player._emit_weapon_state()
	_on_dash_changed(1.0)
	_on_buff_changed("", 0.0)
	_on_biome_changed(world.get_current_biome_name())
	_update_xp_bar()
	_update_score_label()
	_update_time_label()


func _process(delta: float) -> void:
	if is_game_over or is_level_up_open:
		return

	survival_time += delta
	_update_time_label()

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var current_interval := maxf(min_spawn_interval, initial_spawn_interval - survival_time * spawn_acceleration)
		_spawn_timer = current_interval
		if get_tree().get_nodes_in_group("enemies").size() < max_enemies:
			_spawn_enemy()


func _connect_enemy_signals(enemy: Node) -> void:
	if enemy.has_signal("died") and not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)
	if enemy.has_signal("split_spawned") and not enemy.split_spawned.is_connected(_on_enemy_split_spawned):
		enemy.split_spawned.connect(_on_enemy_split_spawned)


func _on_enemy_split_spawned(child_enemy: Node2D) -> void:
	_connect_enemy_signals(child_enemy)


func _spawn_enemy() -> void:
	if not is_instance_valid(player):
		return

	var enemy = enemy_scene.instantiate()
	enemy.configure(_pick_enemy_type())
	add_child(enemy)
	enemy.global_position = _get_offscreen_spawn_position()
	_connect_enemy_signals(enemy)


func _pick_enemy_type() -> int:
	var biome: String = world.get_current_biome_name()

	# Weights for [CHASER, SPRINTER, TANK, SHOOTER, SPLITTER]
	var w_chaser := 50.0
	var w_sprinter := 20.0
	var w_tank := 0.0
	var w_shooter := 0.0
	var w_splitter := 0.0

	if survival_time >= 10.0:
		w_shooter = 16.0
		w_splitter = 16.0
	if survival_time >= 22.0:
		w_tank = 12.0
	if survival_time >= 45.0:
		w_chaser = 32.0
		w_sprinter = 26.0
		w_shooter = 22.0
		w_splitter = 20.0
		w_tank = 18.0

	# Subtle biome flavor
	match biome:
		"Ruins":
			w_shooter *= 1.5
			w_tank *= 1.35
		"Desert":
			w_sprinter *= 1.55
			w_shooter *= 1.25
		"Frost":
			w_tank *= 1.6
			w_splitter *= 1.4
		_:
			w_splitter *= 1.25

	var weights := [w_chaser, w_sprinter, w_tank, w_shooter, w_splitter]
	var total := 0.0
	for w in weights:
		total += w

	var roll := randf() * total
	var acc := 0.0
	for i in range(weights.size()):
		acc += weights[i]
		if roll <= acc:
			return i # matches Enemy.EnemyType enum order
	return EnemyScript.EnemyType.CHASER


func _get_offscreen_spawn_position() -> Vector2:
	var half_size := get_viewport_rect().size * 0.5
	var camera = player.get_node_or_null("Camera2D")
	if camera is Camera2D and camera.zoom != Vector2.ZERO:
		half_size /= camera.zoom

	var center := player.global_position
	var space_state := get_world_2d().direct_space_state
	var candidate := center

	for attempt in range(6):
		var side := randi_range(0, 3)
		match side:
			0: # Top
				candidate = Vector2(randf_range(center.x - half_size.x, center.x + half_size.x), center.y - half_size.y - spawn_margin)
			1: # Bottom
				candidate = Vector2(randf_range(center.x - half_size.x, center.x + half_size.x), center.y + half_size.y + spawn_margin)
			2: # Left
				candidate = Vector2(center.x - half_size.x - spawn_margin, randf_range(center.y - half_size.y, center.y + half_size.y))
			_: # Right
				candidate = Vector2(center.x + half_size.x + spawn_margin, randf_range(center.y - half_size.y, center.y + half_size.y))

		var query := PhysicsPointQueryParameters2D.new()
		query.position = candidate
		query.collision_mask = 1 # world obstacles
		if space_state.intersect_point(query, 1).is_empty():
			return candidate

	return candidate


func add_xp(amount: int) -> void:
	if is_game_over:
		return

	xp += amount
	if xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.35 + 15.0))
		_update_xp_bar()
		_open_level_up()
	else:
		_update_xp_bar()


func _open_level_up() -> void:
	is_level_up_open = true
	var pool := UPGRADE_POOL.duplicate()
	pool.shuffle()
	_current_choices.clear()

	for i in range(card_buttons.size()):
		var choice: Dictionary = pool[i]
		_current_choices.append(choice)
		card_buttons[i].text = "[%d] %s\n%s" % [i + 1, choice["title"], choice["desc"]]

	crosshair.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	level_up_overlay.visible = true
	get_tree().paused = true


func _choose_upgrade(index: int) -> void:
	if not is_level_up_open or index < 0 or index >= _current_choices.size():
		return

	var choice := _current_choices[index]
	if is_instance_valid(player) and player.has_method("apply_upgrade"):
		player.apply_upgrade(choice["id"])

	Sfx.play_pickup()
	level_up_overlay.visible = false
	is_level_up_open = false
	crosshair.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false

	# Handle chained level-ups cleanly if lots of XP was gathered
	if xp >= xp_to_next:
		add_xp(0)


func _update_xp_bar() -> void:
	xp_bar.max_value = xp_to_next
	xp_bar.value = xp
	xp_label.text = "LVL %d  (%d / %d XP)" % [level, xp, xp_to_next]


func _on_player_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "%d / %d" % [current, maximum]

	if _health_fill_style != null and maximum > 0:
		var ratio := float(current) / float(maximum)
		if ratio > 0.5:
			_health_fill_style.bg_color = Color(0.25, 0.85, 0.45, 1.0)
		elif ratio > 0.25:
			_health_fill_style.bg_color = Color(0.95, 0.72, 0.2, 1.0)
		else:
			_health_fill_style.bg_color = Color(0.92, 0.25, 0.28, 1.0)


func _on_weapon_changed(weapon_index: int, weapon_name: String, ammo: int, mag_size: int, is_reloading: bool, reload_progress: float) -> void:
	weapon_name_label.text = weapon_name
	if is_reloading:
		ammo_label.text = "RELOADING..."
		reload_bar.visible = true
		reload_bar.value = reload_progress * 100.0
	else:
		reload_bar.visible = false
		if mag_size > 0:
			ammo_label.text = "%d / %d" % [ammo, mag_size]
		else:
			ammo_label.text = "INF"

	var slot_parts: Array[String] = []
	for i in range(player.weapons.size()):
		var w_name: String = player.weapons[i].weapon_name
		if i == weapon_index:
			slot_parts.append("[color=#ffe65a][lb]%d[rb] %s[/color]" % [i + 1, w_name])
		else:
			slot_parts.append("[color=#9aa4b2][lb]%d[rb] %s[/color]" % [i + 1, w_name])
	weapon_slots_label.text = "  ".join(slot_parts)


func _on_dash_changed(ready_ratio: float) -> void:
	dash_bar.value = ready_ratio * 100.0


func _on_buff_changed(buff_name: String, time_left: float) -> void:
	if buff_name.is_empty() or time_left <= 0.0:
		buff_label.visible = false
	else:
		buff_label.visible = true
		buff_label.text = "%s  %.1fs" % [buff_name, time_left]


func _on_biome_changed(biome_name: String) -> void:
	biome_label.text = biome_name


func _on_enemy_died(points: int) -> void:
	score += points
	_update_score_label()


func _on_player_died() -> void:
	is_game_over = true
	is_level_up_open = false
	level_up_overlay.visible = false
	crosshair.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	final_stats_label.text = "Score: %d  |  Time: %s  |  Level: %d" % [score, _format_time(survival_time), level]
	game_over_overlay.visible = true
	get_tree().paused = true


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _update_score_label() -> void:
	score_label.text = "Score: %d" % score


func _update_time_label() -> void:
	time_label.text = _format_time(survival_time)


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	var mins := total / 60
	var secs := total % 60
	return "%02d:%02d" % [mins, secs]
