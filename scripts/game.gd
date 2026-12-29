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
var is_ending_shown: bool = false
var is_in_lab: bool = false
var _warden_spawned: bool = false
var _warden_defeated: bool = false
var _pending_ending_alliance: String = ""
var _return_surface_pos: Vector2 = Vector2.ZERO
var _surface_enemies_stashed: Array[Node2D] = []

var level: int = 1
var xp: int = 0
var xp_to_next: int = 40
var _current_choices: Array[Dictionary] = []

var _spawn_timer: float = 0.0
var _health_fill_style: StyleBoxFlat

@onready var player: CharacterBody2D = $Player
@onready var world: Node2D = $World
@onready var lab: Node2D = $UndergroundLab
@onready var health_bar: ProgressBar = $HUD/MarginContainer/VBoxContainer/HealthBar
@onready var health_label: Label = $HUD/MarginContainer/VBoxContainer/HealthBar/HealthLabel
@onready var xp_bar: ProgressBar = $HUD/MarginContainer/VBoxContainer/XPBar
@onready var xp_label: Label = $HUD/MarginContainer/VBoxContainer/XPBar/XPLabel
@onready var score_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/ScoreLabel
@onready var time_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/TimeLabel
@onready var zone_label: Label = $HUD/MarginContainer/VBoxContainer/StatsRow/ZoneLabel
@onready var floor_badge: Label = $HUD/MarginContainer/VBoxContainer/FloorBadge
@onready var minimap: Control = $HUD/Minimap
@onready var objective_label: Label = $HUD/ObjectiveLabel
@onready var alert_tint: ColorRect = $HUD/AlertTint
@onready var boss_bar_container: VBoxContainer = $HUD/BossBarContainer
@onready var boss_name_label: Label = $HUD/BossBarContainer/BossNameLabel
@onready var boss_health_bar: ProgressBar = $HUD/BossBarContainer/BossHealthBar
@onready var dialogue_ui: Control = $HUD/DialogueUI
@onready var ending_overlay: ColorRect = $HUD/EndingOverlay
@onready var ending_title_label: Label = $HUD/EndingOverlay/CenterContainer/VBoxContainer/EndingTitle
@onready var ending_epilogue_label: Label = $HUD/EndingOverlay/CenterContainer/VBoxContainer/EndingEpilogue
@onready var ending_stats_label: Label = $HUD/EndingOverlay/CenterContainer/VBoxContainer/EndingStats
@onready var ending_trust_label: Label = $HUD/EndingOverlay/CenterContainer/VBoxContainer/EndingTrust
@onready var play_again_button: Button = $HUD/EndingOverlay/CenterContainer/VBoxContainer/PlayAgainButton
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
	ending_overlay.visible = false
	boss_bar_container.visible = false
	alert_tint.visible = false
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
	world.zone_changed.connect(_on_zone_changed)
	world.floor_state_changed.connect(_on_floor_state_changed)
	world.lab_hatch_activated.connect(_enter_underground_lab)
	world.extraction_requested.connect(_play_ending_cutscene)
	lab.exit_requested.connect(_exit_underground_lab)
	lab.generator_activated.connect(_on_lab_generator_activated)
	lab.log_requested.connect(_on_lab_log_requested)
	lab.reveal_requested.connect(_play_lab_reveal_cutscene)
	StoryState.objective_changed.connect(_on_objective_changed)
	dialogue_ui.sequence_finished.connect(_on_cutscene_finished)
	restart_button.pressed.connect(_on_restart_pressed)
	play_again_button.pressed.connect(_on_restart_pressed)

	minimap.player = player
	minimap.world = world

	for i in range(card_buttons.size()):
		card_buttons[i].pressed.connect(func() -> void: _choose_upgrade(i))

	for enemy in get_tree().get_nodes_in_group("enemies"):
		_connect_enemy_signals(enemy)

	_on_player_health_changed(player.health, player.max_health)
	player._emit_weapon_state()
	_on_dash_changed(1.0)
	_on_buff_changed("", 0.0)
	_on_zone_changed(world.get_current_zone_name(), world.get_zone_index_at(player.global_position))
	_on_objective_changed(StoryState.current_objective)
	_update_xp_bar()
	_update_score_label()
	_update_time_label()

	if not StoryState.has_seen("opening"):
		call_deferred("_play_opening_cutscene")


func _process(delta: float) -> void:
	if is_game_over or is_level_up_open or is_ending_shown or dialogue_ui.is_playing:
		return

	survival_time += delta
	_update_time_label()

	if is_in_lab:
		return

	if is_instance_valid(player) and not StoryState.has_seen("wall_lockdown"):
		if player.global_position.length() >= float(world.island_radius) - 320.0:
			_play_wall_lockdown_cutscene()

	# Spawn finale Wall Warden when approaching active extraction landmark with Master Key
	if StoryState.get_flag("has_lab_key") and not _warden_spawned and is_instance_valid(player):
		var alliance: String = str(StoryState.get_flag("alliance", "lone_wolf"))
		var target_pos: Vector2 = world.get_extraction_pos(alliance)
		if player.global_position.distance_to(target_pos) <= 460.0:
			_spawn_wall_warden(alliance, target_pos)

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

	var spawn_pos := _get_offscreen_spawn_position()
	var zone_idx: int = world.get_zone_index_at(spawn_pos)

	var enemy = enemy_scene.instantiate()
	enemy.configure(_pick_enemy_type(zone_idx))

	# Enemies get tougher the farther out from Center Plaza you explore
	var hp_mult := 1.0
	if zone_idx == 2:
		hp_mult = 1.25
	elif zone_idx >= 3:
		hp_mult = 1.6
	if hp_mult > 1.0:
		enemy.max_health = maxi(1, int(round(float(enemy.max_health) * hp_mult)))
		enemy.health = enemy.max_health

	add_child(enemy)
	enemy.global_position = spawn_pos
	_connect_enemy_signals(enemy)


func _pick_enemy_type(zone_idx: int) -> int:
	# Weights for [CHASER, SPRINTER, TANK, SHOOTER, SPLITTER]
	var w_chaser := 70.0
	var w_sprinter := 18.0
	var w_tank := 0.0
	var w_shooter := 0.0
	var w_splitter := 0.0

	if zone_idx == 2:
		# Mid-City: varied urban patrols
		w_chaser = 38.0
		w_sprinter = 26.0
		w_shooter = 20.0
		w_splitter = 18.0
		w_tank = 8.0 if survival_time >= 15.0 else 0.0
	elif zone_idx >= 3:
		# Outer Ring: heavy perimeter security
		w_chaser = 20.0
		w_sprinter = 26.0
		w_shooter = 28.0
		w_splitter = 20.0
		w_tank = 22.0
	elif survival_time >= 20.0:
		# Plaza stays gentler, adds slight variety later
		w_shooter = 10.0
		w_splitter = 10.0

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
	var max_spawn_r: float = world.island_radius - 135.0
	var space_state := get_world_2d().direct_space_state
	var candidate := center

	for attempt in range(10):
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

		if candidate.length() > max_spawn_r:
			continue

		var query := PhysicsPointQueryParameters2D.new()
		query.position = candidate
		query.collision_mask = 1 # world obstacles
		if space_state.intersect_point(query, 1).is_empty():
			return candidate

	# Fallback clamped safely inside the island wall
	var fallback_dir := center.direction_to(Vector2.ZERO)
	if fallback_dir == Vector2.ZERO:
		fallback_dir = Vector2.RIGHT
	return (center + fallback_dir * 420.0).limit_length(max_spawn_r)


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


func _on_zone_changed(zone_name: String, zone_index: int) -> void:
	match zone_index:
		1:
			zone_label.text = "%s (Low Threat)" % zone_name
			zone_label.add_theme_color_override("font_color", Color(0.72, 0.90, 0.80, 0.92))
		2:
			zone_label.text = "%s (Moderate)" % zone_name
			zone_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.45, 0.95))
		3:
			zone_label.text = "%s (High Threat)" % zone_name
			zone_label.add_theme_color_override("font_color", Color(0.96, 0.45, 0.40, 0.95))
		_:
			zone_label.text = zone_name
			zone_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 0.92))


func _on_floor_state_changed(b_name: String, f_name: String, is_inside: bool) -> void:
	if is_inside:
		floor_badge.text = "%s · %s" % [b_name, f_name]
		floor_badge.visible = true

		if b_name == "Relay Office" and f_name == "Floor 2" and not StoryState.has_seen("mira_radio"):
			_play_mira_radio_cutscene()
		elif b_name == "Kestrel's Apt" and f_name == "Floor 3" and not StoryState.has_seen("kestrel_meet"):
			_play_kestrel_cutscene()
	else:
		floor_badge.visible = false


func _on_objective_changed(text: String) -> void:
	objective_label.text = "OBJECTIVE: %s" % text


func _on_cutscene_finished(seq_id: String) -> void:
	if seq_id.begins_with("ending_"):
		_show_ending_overlay(_pending_ending_alliance)
		return
	if not is_game_over and not is_level_up_open and not is_ending_shown:
		crosshair.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _play_opening_cutscene() -> void:
	StoryState.mark_seen("opening")
	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "fade_from_black", "duration": 1.15},
		{"type": "line", "speaker": "You", "text": "...Where am I? My head is pounding. Concrete walls... all the way around this city."},
		{"type": "camera_pan", "target": Vector2(360.0, -340.0), "duration": 0.9},
		{"type": "line", "speaker": "You", "text": "Something feels wrong out here. That building nearby looks open — I need answers, and a way off this island."},
		{"type": "camera_reset", "duration": 0.65},
	]
	dialogue_ui.start_sequence("opening", steps)


func _play_mira_radio_cutscene() -> void:
	StoryState.mark_seen("mira_radio")
	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "line", "speaker": "Mira", "text": "*static* ...Wait. Is someone actually moving inside the Relay Office? You're awake?"},
		{"type": "line", "speaker": "Mira", "text": "Listen closely. The whole city is sealed behind that outer wall. I can help get us to the East Boat Dock — just share your terminal ping."},
		{
			"type": "choice",
			"speaker": "Mira",
			"text": "Send your location signal so I can track you?",
			"choices": [
				{
					"label": "Share location",
					"callback": _on_mira_share,
					"next": [
						{"type": "line", "speaker": "Mira", "text": "Got your signal. Sending a supply pulse your way. Be careful — the farther out you go, the worse they get."},
					],
				},
				{
					"label": "Stay silent & cut link",
					"callback": _on_mira_refuse,
					"next": [
						{"type": "line", "speaker": "Mira", "text": "...Smart. Or paranoid. Either way, don't expect free favors at the wall."},
					],
				},
			],
		},
	]
	dialogue_ui.start_sequence("mira_radio", steps)


func _on_mira_share() -> void:
	StoryState.set_trust("mira", 1)
	StoryState.set_flag("shared_location", true)
	player.heal(25)
	player.refill_all_ammo()
	StoryState.set_objective("Reach Kestrel's Apt (NW) or test the Outer Wall")


func _on_mira_refuse() -> void:
	StoryState.set_trust("mira", -1)
	StoryState.set_flag("shared_location", false)
	StoryState.set_objective("Explore Kestrel's Apt (NW) or check the Outer Wall")


func _play_kestrel_cutscene() -> void:
	StoryState.mark_seen("kestrel_meet")
	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "line", "speaker": "Kestrel", "text": "Hold it right there! ...Wait. Lower the barrel. You've got that faded mark on your sleeve."},
		{"type": "line", "speaker": "Kestrel", "text": "Let me guess — someone on a radio promised to get you out? Those walls aren't keeping something out. They're keeping YOU in."},
		{
			"type": "choice",
			"speaker": "Kestrel",
			"text": "Trust Kestrel and ask about the island?",
			"choices": [
				{
					"label": "Trust Kestrel",
					"callback": _on_kestrel_trust,
					"next": [
						{"type": "line", "speaker": "Kestrel", "text": "Good call. Take this basement code for the Maintenance Annex southwest of here. Go down far enough and you'll see the truth."},
					],
				},
				{
					"label": "Push back & leave",
					"callback": _on_kestrel_refuse,
					"next": [
						{"type": "line", "speaker": "Kestrel", "text": "Suit yourself. Don't say nobody warned you when the gates lock you out."},
					],
				},
			],
		},
	]
	dialogue_ui.start_sequence("kestrel_meet", steps)


func _on_kestrel_trust() -> void:
	StoryState.set_trust("kestrel", 1)
	StoryState.set_flag("has_basement_code", true)
	StoryState.set_objective("Inspect the Outer Wall or Maint. Annex (SW)")


func _on_kestrel_refuse() -> void:
	StoryState.set_trust("kestrel", -1)
	StoryState.set_objective("Reach the Outer Wall perimeter")


func _play_wall_lockdown_cutscene() -> void:
	StoryState.mark_seen("wall_lockdown")
	crosshair.visible = false
	var wall_target: Vector2 = player.global_position.normalized() * float(world.island_radius)
	var follow_speaker := "Kestrel" if StoryState.trust_kestrel > 0 else "Mira"
	var follow_line := (
		"Told you. Only way to override that wall is underneath the Maintenance Annex, southwest side. Head down to the Sub-Basement."
		if follow_speaker == "Kestrel"
		else "Lockdown triggered! You need Master Clearance from the facility under the Maintenance Annex in the southwest district."
	)
	var steps: Array[Dictionary] = [
		{"type": "camera_pan", "target": wall_target, "duration": 0.85},
		{"type": "line", "speaker": "System", "text": "UNREGISTERED SUBJECT DETECTED. PERIMETER SEAL ACTIVE. REQUIRED: UNDERGROUND MASTER CLEARANCE."},
		{"type": "line", "speaker": follow_speaker, "text": follow_line},
		{"type": "camera_reset", "duration": 0.65},
		{"type": "callback", "callback": _on_wall_lockdown_done},
	]
	dialogue_ui.start_sequence("wall_lockdown", steps)


func _on_wall_lockdown_done() -> void:
	StoryState.set_objective("Descend to the Sub-Basement in Maint. Annex (SW)")


func _enter_underground_lab() -> void:
	if is_in_lab:
		return
	is_in_lab = true
	_return_surface_pos = player.global_position

	# Pause & hide surface enemies while underground
	_surface_enemies_stashed.clear()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.y < 6000.0:
			e.visible = false
			e.process_mode = Node.PROCESS_MODE_DISABLED
			_surface_enemies_stashed.append(e)

	world.visible = false
	lab.activate_lab()
	player.global_position = lab.get_entry_world_pos()
	player.get_node("Camera2D").reset_smoothing()
	minimap.is_in_lab = true
	zone_label.text = "Underground Lab (High Threat)"
	zone_label.add_theme_color_override("font_color", Color(0.96, 0.45, 0.40, 0.95))
	floor_badge.text = "Sub-Level · Lab"
	floor_badge.visible = true

	if not StoryState.has_seen("lab_enter"):
		StoryState.mark_seen("lab_enter")
		crosshair.visible = false
		var steps: Array[Dictionary] = [
			{"type": "fade_from_black", "duration": 0.95},
			{"type": "line", "speaker": "You", "text": "Emergency lights... cracked glass pods. This whole facility was built underneath the city."},
			{"type": "line", "speaker": "System", "text": "RESERVE POWER OFFLINE. ACTIVATE 2 BACKUP GENERATORS TO ACCESS CENTRAL OBSERVATION."},
			{"type": "callback", "callback": _on_lab_enter_done},
		]
		dialogue_ui.start_sequence("lab_enter", steps)


func _on_lab_enter_done() -> void:
	if not StoryState.get_flag("has_lab_key"):
		StoryState.set_objective("Activate 2 Backup Generators (0 / 2)")


func _exit_underground_lab() -> void:
	if not is_in_lab:
		return
	is_in_lab = false
	lab.deactivate_lab()
	world.visible = true
	player.global_position = _return_surface_pos
	player.get_node("Camera2D").reset_smoothing()
	minimap.is_in_lab = false

	for e in _surface_enemies_stashed:
		if is_instance_valid(e):
			e.visible = true
			e.process_mode = Node.PROCESS_MODE_INHERIT
	_surface_enemies_stashed.clear()

	_on_zone_changed(world.get_current_zone_name(), world.get_zone_index_at(player.global_position))
	floor_badge.text = "Maint. Annex · Sub-Basement"
	floor_badge.visible = true

	if StoryState.get_flag("has_lab_key") and not StoryState.has_seen("surface_alert"):
		_play_surface_alert_cutscene()


func _on_lab_generator_activated(done_count: int, total_count: int) -> void:
	if done_count < total_count:
		StoryState.set_objective("Activate 2 Backup Generators (%d / %d)" % [done_count, total_count])
	else:
		StoryState.set_objective("Inspect Central Observation Console (East)")


func _on_lab_log_requested(speaker: String, text: String) -> void:
	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "line", "speaker": speaker, "text": text},
	]
	dialogue_ui.start_sequence("lab_log", steps)


func _play_lab_reveal_cutscene() -> void:
	StoryState.mark_seen("lab_reveal")
	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "line", "speaker": "Dr. Vance", "text": "Stop. Don't shoot. I've been waiting in the dark for Subject 04 to finally make it back down here."},
		{"type": "line", "speaker": "Dr. Vance", "text": "This entire island is a walled testing ground. Your amnesia wasn't an accident — every step toward the wall was measured."},
		{"type": "line", "speaker": "Dr. Vance", "text": "Mira ran the observation channel from above. Kestrel figured out the lockdown. Now you hold the Master Override."},
		{
			"type": "choice",
			"speaker": "Dr. Vance",
			"text": "Who do you side with before we pull the key?",
			"choices": [
				{
					"label": "Side with Mira (Boat)",
					"callback": _on_alliance_mira,
					"next": [
						{"type": "line", "speaker": "Mira", "text": "Smart choice. Pull the key and meet me at the East Boat Dock. We leave quietly."},
					],
				},
				{
					"label": "Vance & Kestrel (Heli)",
					"callback": _on_alliance_resistance,
					"next": [
						{"type": "line", "speaker": "Dr. Vance", "text": "Thank you! Broadcast sent. Fight to the North Helipad — Kestrel's bird is inbound!"},
					],
				},
				{
					"label": "Trust nobody (Gate)",
					"callback": _on_alliance_lone_wolf,
					"next": [
						{"type": "line", "speaker": "You", "text": "I'm done taking orders from any of you. I'm breaking straight through the West Main Gate."},
					],
				},
			],
		},
		{"type": "line", "speaker": "System", "text": "WARNING: UNAUTHORIZED OVERRIDE. LAB LOCKDOWN ENGAGED. DEFEAT SECURITY GUARDIAN."},
		{"type": "callback", "callback": _start_lab_lockdown_fight},
	]
	dialogue_ui.start_sequence("lab_reveal", steps)


func _on_alliance_mira() -> void:
	StoryState.set_flag("alliance", "mira")
	StoryState.set_trust("mira", StoryState.trust_mira + 1)


func _on_alliance_resistance() -> void:
	StoryState.set_flag("alliance", "resistance")
	StoryState.set_trust("vance", 1)
	StoryState.set_trust("kestrel", StoryState.trust_kestrel + 1)


func _on_alliance_lone_wolf() -> void:
	StoryState.set_flag("alliance", "lone_wolf")


func _start_lab_lockdown_fight() -> void:
	lab.set_lockdown(true)
	StoryState.set_objective("Defeat the Lab Security Guardian!")

	var guardian = enemy_scene.instantiate()
	guardian.configure_lab_guardian()
	add_child(guardian)
	guardian.global_position = lab.get_boss_spawn_world_pos()
	guardian.died.connect(_on_lab_guardian_defeated)
	guardian.boss_health_changed.connect(_on_boss_health_changed)
	_connect_enemy_signals(guardian)
	_show_boss_bar("LAB SECURITY GUARDIAN", guardian.max_health)

	var escorts: Array[Vector2] = lab.get_escort_spawn_positions()
	for i in range(escorts.size()):
		var esc = enemy_scene.instantiate()
		esc.configure(EnemyScript.EnemyType.SHOOTER if i % 2 == 0 else EnemyScript.EnemyType.SPRINTER)
		add_child(esc)
		esc.global_position = escorts[i]
		_connect_enemy_signals(esc)


func _on_lab_guardian_defeated(_pts: int) -> void:
	boss_bar_container.visible = false
	StoryState.set_flag("has_lab_key", true)
	lab.set_lockdown(false)
	Sfx.play_pickup()
	player.heal(35)
	player.refill_all_ammo()

	var alliance: String = str(StoryState.get_flag("alliance", "lone_wolf"))
	match alliance:
		"mira":
			StoryState.set_objective("Master Key Acquired! Surface → East Boat Dock")
		"resistance":
			StoryState.set_objective("Master Key Acquired! Surface → North Helipad")
		_:
			StoryState.set_objective("Master Key Acquired! Surface → West Main Gate")


func _show_boss_bar(boss_title: String, max_hp: int) -> void:
	boss_name_label.text = boss_title
	boss_health_bar.max_value = max_hp
	boss_health_bar.value = max_hp
	boss_bar_container.visible = true


func _on_boss_health_changed(current: int, maximum: int) -> void:
	boss_health_bar.max_value = maximum
	boss_health_bar.value = current


func _play_surface_alert_cutscene() -> void:
	StoryState.mark_seen("surface_alert")
	var alliance: String = str(StoryState.get_flag("alliance", "lone_wolf"))
	var target_pos: Vector2 = world.get_extraction_pos(alliance)

	# Surface atmospheric alert tint reflecting Act III decision
	alert_tint.visible = true
	match alliance:
		"mira":
			alert_tint.color = Color(0.08, 0.28, 0.34, 0.16)
		"resistance":
			alert_tint.color = Color(0.45, 0.20, 0.08, 0.16)
		_:
			alert_tint.color = Color(0.42, 0.08, 0.10, 0.18)

	world.show_extraction_beacon(alliance)
	minimap.active_extraction_alliance = alliance

	var speaker := "Mira"
	var msg := "The city is on alert! Get to the East Boat Dock — the Wall Warden is moving to intercept you."
	if alliance == "resistance":
		speaker = "Kestrel"
		msg = "Broadcast is live! Every radio on the island is screaming! Fight north to the Helipad!"
	elif alliance == "lone_wolf":
		speaker = "System"
		msg = "MASTER KEY OVERRIDE DETECTED. FULL ISLAND LOCKDOWN. ALL UNITS CONVERGE ON WEST MAIN GATE."

	crosshair.visible = false
	var steps: Array[Dictionary] = [
		{"type": "camera_pan", "target": target_pos, "duration": 0.95},
		{"type": "line", "speaker": speaker, "text": msg},
		{"type": "camera_reset", "duration": 0.65},
	]
	dialogue_ui.start_sequence("surface_alert", steps)


func _spawn_wall_warden(alliance: String, target_pos: Vector2) -> void:
	_warden_spawned = true
	var to_center := target_pos.direction_to(Vector2.ZERO)
	if to_center == Vector2.ZERO:
		to_center = Vector2.RIGHT
	var spawn_pos := target_pos + to_center * 150.0

	var warden = enemy_scene.instantiate()
	warden.configure_wall_warden()
	add_child(warden)
	warden.global_position = spawn_pos
	warden.died.connect(_on_wall_warden_defeated)
	warden.boss_health_changed.connect(_on_boss_health_changed)
	_connect_enemy_signals(warden)
	_show_boss_bar("WALL WARDEN", warden.max_health)

	# Escort pair
	var perp := Vector2(-to_center.y, to_center.x)
	for s in [-1.0, 1.0]:
		var esc = enemy_scene.instantiate()
		esc.configure(EnemyScript.EnemyType.SPRINTER if s < 0 else EnemyScript.EnemyType.SHOOTER)
		add_child(esc)
		esc.global_position = spawn_pos + perp * s * 95.0
		_connect_enemy_signals(esc)

	StoryState.set_objective("Defeat the WALL WARDEN to unlock extraction!")
	player.add_shake(10.0)
	Sfx.play_explosion()


func _on_wall_warden_defeated(_pts: int) -> void:
	_warden_defeated = true
	boss_bar_container.visible = false
	Sfx.play_explosion()
	player.add_shake(12.0)
	player.heal(30)
	player.refill_all_ammo()

	var alliance: String = str(StoryState.get_flag("alliance", "lone_wolf"))
	world.unlock_extraction(alliance)
	match alliance:
		"mira":
			StoryState.set_objective("Wall Warden Down! Press [E] at the East Boat Dock")
		"resistance":
			StoryState.set_objective("Wall Warden Down! Press [E] at the North Helipad")
		_:
			StoryState.set_objective("Wall Warden Down! Press [E] at the West Main Gate")


func _play_ending_cutscene(alliance: String) -> void:
	_pending_ending_alliance = alliance
	crosshair.visible = false
	var target_pos: Vector2 = world.get_extraction_pos(alliance)
	world.play_ending_animation(alliance)

	var steps: Array[Dictionary] = []
	match alliance:
		"mira":
			steps = [
				{"type": "camera_pan", "target": target_pos + Vector2(180.0, 0.0), "duration": 0.9},
				{"type": "line", "speaker": "Mira", "text": "You made it. Climb aboard — the mainland lights are just across the water."},
				{"type": "wait", "duration": 0.8},
				{"type": "line", "speaker": "System", "text": "...TRANSMISSION LOGGED. SUBJECT 04 TRACKER SIGNAL: STILL ACTIVE."},
			]
		"resistance":
			steps = [
				{"type": "camera_pan", "target": target_pos, "duration": 0.8},
				{"type": "line", "speaker": "Kestrel", "text": "We're clear! Climb in! Vance's broadcast just hit every frequency on the mainland!"},
				{"type": "line", "speaker": "Dr. Vance", "text": "No more walls. No more pods. They'll never run another GoDemi Project again."},
				{"type": "wait", "duration": 0.9},
			]
		_:
			steps = [
				{"type": "camera_pan", "target": target_pos - Vector2(60.0, 0.0), "duration": 0.8},
				{"type": "callback", "callback": _trigger_gate_explosion_sfx},
				{"type": "line", "speaker": "You", "text": "No handlers. No codes. Just open sky and a way out."},
				{"type": "wait", "duration": 0.7},
				{"type": "line", "speaker": "You", "text": "Whoever built this island... I'm finally free of it."},
			]
	dialogue_ui.start_sequence("ending_" + alliance, steps)


func _trigger_gate_explosion_sfx() -> void:
	Sfx.play_explosion()
	player.add_shake(14.0)


func _show_ending_overlay(alliance: String) -> void:
	is_ending_shown = true
	crosshair.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	alert_tint.visible = false
	boss_bar_container.visible = false

	match alliance:
		"mira":
			ending_title_label.text = "ENDING A — CLEAN EXTRACTION"
			ending_title_label.add_theme_color_override("font_color", Color(0.28, 0.92, 0.78, 1.0))
			ending_epilogue_label.text = "You slipped away on a small boat across dark water toward the mainland — quiet, safe, and still silently monitored."
		"resistance":
			ending_title_label.text = "ENDING B — BURN IT DOWN"
			ending_title_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30, 1.0))
			ending_epilogue_label.text = "A helicopter lifted you, Kestrel, and Dr. Vance over the collapsing perimeter wall while the truth flooded every radio on the mainland."
		_:
			ending_title_label.text = "ENDING C — LONE SURVIVOR"
			ending_title_label.add_theme_color_override("font_color", Color(0.96, 0.42, 0.36, 1.0))
			ending_epilogue_label.text = "You blasted straight through the Main Perimeter Gate under fire and stepped into the unknown alone — free at last."

	ending_stats_label.text = "Score: %d  |  Time: %s  |  Level: %d" % [score, _format_time(survival_time), level]
	ending_trust_label.text = "Trust  —  Mira: %+d   |   Kestrel: %+d   |   Dr. Vance: %+d" % [StoryState.trust_mira, StoryState.trust_kestrel, StoryState.trust_vance]
	ending_overlay.visible = true
	get_tree().paused = true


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
	StoryState.reset()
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
