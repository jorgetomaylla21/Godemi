extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 8

var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

var _shoot_wav: AudioStreamWAV
var _hit_wav: AudioStreamWAV
var _enemy_pop_wav: AudioStreamWAV
var _player_hurt_wav: AudioStreamWAV
var _reload_wav: AudioStreamWAV
var _pickup_wav: AudioStreamWAV
var _explosion_wav: AudioStreamWAV
var _dash_wav: AudioStreamWAV
var _xp_wav: AudioStreamWAV
var _step_wav: AudioStreamWAV
var _blip_wav: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_shoot_wav = _build_shoot()
	_hit_wav = _build_hit()
	_enemy_pop_wav = _build_enemy_pop()
	_player_hurt_wav = _build_player_hurt()
	_reload_wav = _build_reload()
	_pickup_wav = _build_pickup()
	_explosion_wav = _build_explosion()
	_dash_wav = _build_dash()
	_xp_wav = _build_xp()
	_step_wav = _build_step()
	_blip_wav = _build_blip()


func play_shoot() -> void:
	_play(_shoot_wav, -11.0, 0.92, 1.08)


func play_hit() -> void:
	_play(_hit_wav, -12.0, 0.90, 1.12)


func play_enemy_pop() -> void:
	_play(_enemy_pop_wav, -9.0, 0.88, 1.10)


func play_player_hurt() -> void:
	_play(_player_hurt_wav, -8.0, 0.94, 1.04)


func play_reload() -> void:
	_play(_reload_wav, -10.0, 0.96, 1.04)


func play_pickup() -> void:
	_play(_pickup_wav, -10.0, 0.98, 1.06)


func play_explosion() -> void:
	_play(_explosion_wav, -6.0, 0.85, 1.05)


func play_dash() -> void:
	_play(_dash_wav, -12.0, 0.95, 1.12)


func play_xp() -> void:
	_play(_xp_wav, -17.0, 0.94, 1.18)


func play_step() -> void:
	_play(_step_wav, -12.0, 0.92, 1.08)


func play_voice_blip(pitch: float = 1.0) -> void:
	_play(_blip_wav, -19.0, pitch * 0.95, pitch * 1.05)


func _play(stream: AudioStreamWAV, volume_db: float, min_pitch: float, max_pitch: float) -> void:
	if _players.is_empty() or stream == null:
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(min_pitch, max_pitch)
	p.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_shoot() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(620.0, 140.0, t)
		phase += TAU * freq / SAMPLE_RATE
		var tone := sin(phase) * 0.55
		var noise := randf_range(-1.0, 1.0) * 0.45 * (1.0 - t)
		var env := pow(1.0 - t, 1.6)
		out[i] = (tone + noise) * env * 0.85
	return _make_wav(out)


func _build_hit() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.065)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(210.0, 65.0, t)
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 2.0)
		out[i] = (sin(phase) * 0.8 + randf_range(-0.2, 0.2) * (1.0 - t)) * env
	return _make_wav(out)


func _build_enemy_pop() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(320.0, 52.0, pow(t, 0.7))
		phase += TAU * freq / SAMPLE_RATE
		var tone := sin(phase) * 0.65
		var burst := randf_range(-1.0, 1.0) * 0.55 * pow(1.0 - t, 2.5)
		var env := pow(1.0 - t, 1.4)
		out[i] = (tone + burst) * env * 0.9
	return _make_wav(out)


func _build_player_hurt() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(190.0, 58.0, t)
		phase += TAU * freq / SAMPLE_RATE
		var sq := 1.0 if sin(phase) >= 0.0 else -1.0
		var env := pow(1.0 - t, 1.5)
		out[i] = (sq * 0.4 + sin(phase * 0.5) * 0.4) * env * 0.8
	return _make_wav(out)


func _build_reload() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.14)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t := float(i) / float(count)
		var click := 0.0
		if t < 0.22:
			var env1 := 1.0 - t / 0.22
			click = sin(TAU * 900.0 * (float(i) / SAMPLE_RATE)) * env1 * 0.6
		elif t > 0.55 and t < 0.82:
			var lt := (t - 0.55) / 0.27
			var env2 := 1.0 - lt
			click = sin(TAU * 1350.0 * (float(i) / SAMPLE_RATE)) * env2 * 0.7
		out[i] = click
	return _make_wav(out)


func _build_pickup() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := 520.0 if t < 0.45 else 780.0
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 1.1)
		out[i] = sin(phase) * env * 0.65
	return _make_wav(out)


func _build_explosion() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.36)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var smooth_noise := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(135.0, 32.0, pow(t, 0.55))
		phase += TAU * freq / SAMPLE_RATE
		smooth_noise = lerpf(smooth_noise, randf_range(-1.0, 1.0), 0.18)
		var env := pow(1.0 - t, 1.35)
		out[i] = (sin(phase) * 0.55 + smooth_noise * 0.85) * env * 0.95
	return _make_wav(out)


func _build_dash() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.13)
	var out := PackedFloat32Array()
	out.resize(count)
	var smooth := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		smooth = lerpf(smooth, randf_range(-1.0, 1.0), lerpf(0.08, 0.45, t))
		var env := sin(t * PI)
		out[i] = smooth * env * 0.85
	return _make_wav(out)


func _build_xp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.075)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(680.0, 1120.0, t)
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - t, 1.6)
		out[i] = sin(phase) * env * 0.5
	return _make_wav(out)


func _build_step() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t := float(i) / float(count)
		var val := 0.0
		if t < 0.25:
			var lt := t / 0.25
			val = sin(TAU * 135.0 * (float(i) / SAMPLE_RATE)) * (1.0 - lt) * 0.55
		elif t > 0.45 and t < 0.72:
			var lt2 := (t - 0.45) / 0.27
			val = sin(TAU * 165.0 * (float(i) / SAMPLE_RATE)) * (1.0 - lt2) * 0.6
		out[i] = val
	return _make_wav(out)


func _build_blip() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.036)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t := float(i) / float(count)
		var phase := TAU * 420.0 * (float(i) / SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		out[i] = (sin(phase) * 0.75 + (0.25 if sin(phase) >= 0.0 else -0.25)) * env * 0.65
	return _make_wav(out)
