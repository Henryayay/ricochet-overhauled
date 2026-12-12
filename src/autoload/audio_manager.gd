extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 14
const PENTATONIC_PITCHES: Array[float] = [1.0, 1.122, 1.335, 1.498]

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _streams: Dictionary = {}
var _last_play_msec: Dictionary = {}

const THROTTLED_SFX_MSEC := {
	"hit": 35,
	"crit": 35,
	"bounce": 30,
	"bounce_chime": 45,
	"pickup_xp": 35,
	"pickup_shard": 35,
	"graze": 45,
}

var _sfx_bus_idx: int = -1
var _sfx_volume_linear: float = 1.0
var _lowpass_effect: AudioEffectLowPassFilter = null
var _current_cutoff: float = 20000.0
var _target_cutoff: float = 20000.0
var _last_ticks_usec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ticks_usec = Time.get_ticks_usec()
	_setup_bus()
	_setup_pool()
	_synthesize_all()


func _exit_tree() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_streams.clear()


func _setup_bus() -> void:
	_sfx_bus_idx = AudioServer.get_bus_index("SFX")
	if _sfx_bus_idx < 0:
		return
	var count := AudioServer.get_bus_effect_count(_sfx_bus_idx)
	for i in range(count):
		var eff := AudioServer.get_bus_effect(_sfx_bus_idx, i)
		if eff is AudioEffectLowPassFilter:
			_lowpass_effect = eff
			_current_cutoff = _lowpass_effect.cutoff_hz
			_target_cutoff = 20000.0
			break


func _setup_pool() -> void:
	var bus_name := "SFX" if _sfx_bus_idx >= 0 else "Master"
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = bus_name
		add_child(p)
		_players.append(p)


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_delta := clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, 0.05)
	_last_ticks_usec = now_usec
	if _lowpass_effect != null and absf(_current_cutoff - _target_cutoff) > 5.0:
		_current_cutoff = lerpf(_current_cutoff, _target_cutoff, clampf(real_delta * 16.0, 0.0, 1.0))
		_lowpass_effect.cutoff_hz = _current_cutoff


func set_focus_muffle(active: bool) -> void:
	_target_cutoff = 900.0 if active else 20000.0


func set_sfx_volume(linear: float) -> void:
	_sfx_volume_linear = clampf(linear, 0.0, 1.0)
	var bus_idx := _sfx_bus_idx if _sfx_bus_idx >= 0 else 0
	if bus_idx < 0 or bus_idx >= AudioServer.bus_count:
		return
	if _sfx_volume_linear <= 0.001:
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(_sfx_volume_linear))


func get_sfx_volume() -> float:
	return _sfx_volume_linear


func _play_stream(key: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _streams.has(key) or _players.is_empty():
		return
	var min_gap: int = int(THROTTLED_SFX_MSEC.get(key, 0))
	if min_gap > 0:
		var now_ms := Time.get_ticks_msec()
		var last_ms: int = int(_last_play_msec.get(key, -9999))
		if now_ms - last_ms < min_gap:
			return
		_last_play_msec[key] = now_ms
	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = _streams[key]
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.4, 2.5)
	player.play()


func play_bounce(charge_tier: int = 1) -> void:
	var idx := clampi(charge_tier - 1, 0, PENTATONIC_PITCHES.size() - 1)
	var pitch: float = PENTATONIC_PITCHES[idx]
	_play_stream("bounce", -3.5, pitch)
	if MetaManager != null and MetaManager.has_method("get_selected_sector_id") and MetaManager.get_selected_sector_id() == "sector_2":
		_play_stream("stone_bell", -6.5, pitch * 0.92)
	if charge_tier >= 3:
		_play_stream("bounce_chime", -5.0, pitch * (1.12 if charge_tier >= 4 else 1.0))


func play_launch(power_ratio: float = 1.0) -> void:
	_play_stream("launch", -4.5, 0.88 + clampf(power_ratio, 0.0, 1.0) * 0.28)


func play_rail_shot(charge_tier: int = 0) -> void:
	var pitch := 0.94 + float(clampi(charge_tier, 0, 4)) * 0.08
	_play_stream("rail_shot", -2.5, pitch)
	if charge_tier >= 3:
		_play_stream("bounce_chime", -5.5, 1.25)


func play_flak_shot(charge_tier: int = 0) -> void:
	var pitch := 1.04 - float(clampi(charge_tier, 0, 4)) * 0.05
	_play_stream("flak_shot", -2.0, pitch)


func play_shield_block() -> void:
	_play_stream("shield_block", -3.0, randf_range(0.95, 1.08))


func play_hit(is_crit: bool = false) -> void:
	if is_crit:
		_play_stream("crit", -2.5, randf_range(0.97, 1.06))
	else:
		_play_stream("hit", -5.5, randf_range(0.92, 1.10))


func play_enemy_die(is_boss: bool = false) -> void:
	if is_boss:
		_play_stream("boss_die", -1.0, 1.0)
	else:
		_play_stream("enemy_die", -4.5, randf_range(0.90, 1.14))


func play_player_hurt() -> void:
	_play_stream("player_hurt", -1.5, 1.0)


func play_pickup(kind: String = "xp") -> void:
	match kind:
		"shard":
			_play_stream("pickup_shard", -5.0, randf_range(0.96, 1.06))
		"fusion_core":
			_play_stream("pickup_fusion", -2.0, 1.0)
		"heal":
			_play_stream("pickup_heal", -3.5, 1.0)
		_:
			_play_stream("pickup_xp", -7.0, randf_range(0.94, 1.16))


func play_level_up() -> void:
	_play_stream("level_up", -2.5, 1.0)


func play_fusion() -> void:
	_play_stream("fusion", -1.5, 1.0)


func play_ui_click() -> void:
	_play_stream("ui_click", -6.0, randf_range(0.96, 1.05))


func play_shockwave() -> void:
	_play_stream("shockwave", -3.5, randf_range(0.94, 1.06))


func play_graze() -> void:
	_play_stream("graze", -4.5, randf_range(1.0, 1.18))


func play_boss_roar(pitch_scale: float = 1.0) -> void:
	_play_stream("boss_roar", -1.5, pitch_scale)


func play_perilous_glint(pitch_scale: float = 1.0) -> void:
	_play_stream("perilous_glint", -2.5, pitch_scale)


func play_posture_break() -> void:
	_play_stream("posture_break", -1.2, 1.0)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synthesize_all() -> void:
	_streams["bounce"] = _synth_bounce()
	_streams["bounce_chime"] = _synth_bounce_chime()
	_streams["launch"] = _synth_launch()
	_streams["rail_shot"] = _synth_rail_shot()
	_streams["flak_shot"] = _synth_flak_shot()
	_streams["shield_block"] = _synth_shield_block()
	_streams["hit"] = _synth_hit()
	_streams["crit"] = _synth_crit()
	_streams["enemy_die"] = _synth_enemy_die()
	_streams["boss_die"] = _synth_boss_die()
	_streams["player_hurt"] = _synth_player_hurt()
	_streams["pickup_xp"] = _synth_pickup_xp()
	_streams["pickup_shard"] = _synth_pickup_shard()
	_streams["pickup_fusion"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.085, 0.38)
	_streams["pickup_heal"] = _synth_arpeggio([440.0, 554.37, 659.25], 0.065, 0.24)
	_streams["level_up"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.09, 0.44)
	_streams["fusion"] = _synth_arpeggio([440.0, 554.37, 659.25, 880.0, 1174.66], 0.095, 0.56)
	_streams["ui_click"] = _synth_ui_click()
	_streams["shockwave"] = _synth_shockwave()
	_streams["graze"] = _synth_graze()
	_streams["boss_roar"] = _synth_boss_roar()
	_streams["perilous_glint"] = _synth_perilous_glint()
	_streams["posture_break"] = _synth_posture_break()
	_streams["stone_bell"] = _synth_stone_bell()


func _synth_bounce() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 28.0)
		var freq := 440.0 + 180.0 * exp(-t * 45.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var tone := sin(phase) * 0.65 + sin(phase * 2.0) * 0.25
		var click := (1.0 - minf(t * 200.0, 1.0)) * 0.35
		out[i] = clampf((tone + click) * env * 0.72, -1.0, 1.0)
	return _make_wav(out)


func _synth_bounce_chime() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 11.0) * minf(t * 180.0, 1.0)
		var s := sin(TAU * 880.0 * t) * 0.45 + sin(TAU * 1318.5 * t) * 0.35 + sin(TAU * 1760.0 * t) * 0.20
		out[i] = clampf(s * env * 0.62, -1.0, 1.0)
	return _make_wav(out)


func _synth_launch() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.15)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(minf(t / 0.15, 1.0) * PI) * exp(-t * 8.0)
		var freq := lerpf(190.0, 620.0, t / 0.15)
		phase += TAU * freq / float(SAMPLE_RATE)
		var noise := rng.randf_range(-1.0, 1.0) * 0.28
		out[i] = clampf((sin(phase) * 0.6 + noise) * env * 0.68, -1.0, 1.0)
	return _make_wav(out)


func _synth_rail_shot() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.26)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var phase := 0.0
	var sub_phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 12.0)
		var freq := 1350.0 * exp(-t * 18.0) + 160.0
		phase += TAU * freq / float(SAMPLE_RATE)
		sub_phase += TAU * (135.0 * exp(-t * 7.0) + 55.0) / float(SAMPLE_RATE)
		var zap := clampf(sin(phase) * 1.4, -1.0, 1.0) * 0.48
		var boom := sin(sub_phase) * 0.45
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.35
		out[i] = clampf((zap + boom + crack) * env * 0.80, -1.0, 1.0)
	return _make_wav(out)


func _synth_flak_shot() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var low_pass := 0.0
	var sub_phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 13.0)
		var white := rng.randf_range(-1.0, 1.0)
		low_pass = lerpf(low_pass, white, 0.35)
		sub_phase += TAU * (115.0 * exp(-t * 9.0) + 42.0) / float(SAMPLE_RATE)
		var crunch := (white * 0.45 + low_pass * 0.55) * 0.65
		var thump := sin(sub_phase) * 0.55
		out[i] = clampf((crunch + thump) * env * 0.82, -1.0, 1.0)
	return _make_wav(out)


func _synth_shield_block() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.14)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 24.0)
		var clink := sin(TAU * 1480.0 * t) * 0.45 + sin(TAU * 2310.0 * t) * 0.35 + sin(TAU * 3420.0 * t) * 0.20
		out[i] = clampf(clink * env * 0.72, -1.0, 1.0)
	return _make_wav(out)


func _synth_hit() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.085)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 36.0)
		phase += TAU * (260.0 * exp(-t * 22.0) + 80.0) / float(SAMPLE_RATE)
		var s := sin(phase) * 0.7 + rng.randf_range(-1.0, 1.0) * 0.25
		out[i] = clampf(s * env * 0.72, -1.0, 1.0)
	return _make_wav(out)


func _synth_crit() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.19)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 14.0)
		var f := 987.77 if t < 0.055 else 1479.98
		var s := sin(TAU * f * t) * 0.55 + sin(TAU * f * 2.0 * t) * 0.25
		out[i] = clampf(s * env * 0.70, -1.0, 1.0)
	return _make_wav(out)


func _synth_enemy_die() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 18.0)
		var freq := 520.0 * exp(-t * 14.0) + 110.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var s := sin(phase) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.30 * exp(-t * 22.0)
		out[i] = clampf(s * env * 0.74, -1.0, 1.0)
	return _make_wav(out)


func _synth_boss_die() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.68)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var lp := 0.0
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 4.2)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.14)
		phase += TAU * (130.0 * exp(-t * 4.0) + 38.0) / float(SAMPLE_RATE)
		var shimmer := sin(TAU * 1046.5 * t) * exp(-t * 9.0) * 0.22
		out[i] = clampf((lp * 0.65 + sin(phase) * 0.45 + shimmer) * env * 0.88, -1.0, 1.0)
	return _make_wav(out)


func _synth_player_hurt() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.25)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 11.0)
		var freq := lerpf(240.0, 75.0, minf(t / 0.25, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		var sq := 1.0 if sin(phase) >= 0.0 else -1.0
		out[i] = clampf((sq * 0.45 + sin(phase * 0.5) * 0.45) * env * 0.74, -1.0, 1.0)
	return _make_wav(out)


func _synth_pickup_xp() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.075)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 34.0)
		phase += TAU * lerpf(780.0, 1180.0, t / 0.075) / float(SAMPLE_RATE)
		out[i] = clampf(sin(phase) * env * 0.55, -1.0, 1.0)
	return _make_wav(out)


func _synth_pickup_shard() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.13)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 18.0)
		var f := 1046.5 if t < 0.045 else 1567.98
		out[i] = clampf((sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.2) * env * 0.62, -1.0, 1.0)
	return _make_wav(out)


func _synth_arpeggio(notes: Array, step_sec: float, total_sec: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * total_sec)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		for k in range(notes.size()):
			var start := float(k) * step_sec
			if t >= start:
				var dt := t - start
				var env := exp(-dt * 9.5) * minf(dt * 240.0, 1.0)
				s += (sin(TAU * notes[k] * dt) * 0.55 + sin(TAU * notes[k] * 2.0 * dt) * 0.22) * env
		out[i] = clampf(s * 0.48, -1.0, 1.0)
	return _make_wav(out)


func _synth_ui_click() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.045)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 75.0)
		out[i] = clampf(sin(TAU * 680.0 * t) * env * 0.55, -1.0, 1.0)
	return _make_wav(out)


func _synth_shockwave() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.28)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 10.0)
		phase += TAU * (180.0 * exp(-t * 10.0) + 48.0) / float(SAMPLE_RATE)
		out[i] = clampf(sin(phase) * env * 0.82, -1.0, 1.0)
	return _make_wav(out)


func _synth_graze() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.065)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 42.0)
		out[i] = clampf((sin(TAU * 1650.0 * t) * 0.5 + sin(TAU * 2475.0 * t) * 0.35) * env * 0.58, -1.0, 1.0)
	return _make_wav(out)


func _synth_boss_roar() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.48)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var attack := minf(t * 20.0, 1.0)
		var env := attack * exp(-t * 4.4)
		var bend := 1.0 - 0.14 * minf(t / 0.48, 1.0)
		p1 += TAU * (73.42 * bend) / float(SAMPLE_RATE)
		p2 += TAU * (110.0 * bend) / float(SAMPLE_RATE)
		p3 += TAU * (146.83 * bend) / float(SAMPLE_RATE)
		var brass := tanh((sin(p1) * 0.65 + sin(p2) * 0.48 + sin(p3) * 0.36) * 1.9)
		var rumble := rng.randf_range(-1.0, 1.0) * 0.22 * exp(-t * 6.5)
		out[i] = clampf((brass * 0.78 + rumble) * env * 0.86, -1.0, 1.0)
	return _make_wav(out)


func _synth_perilous_glint() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.20)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := minf(t * 220.0, 1.0) * exp(-t * 16.0)
		var ring := sin(TAU * 1174.66 * t) * 0.46 + sin(TAU * 1760.0 * t) * 0.36 + sin(TAU * 2637.02 * t) * 0.22
		out[i] = clampf(ring * env * 0.76, -1.0, 1.0)
	return _make_wav(out)


func _synth_posture_break() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.34)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 9.5)
		sub_p += TAU * (165.0 * exp(-t * 11.0) + 52.0) / float(SAMPLE_RATE)
		var bell := sin(TAU * 784.0 * t) * 0.35 + sin(TAU * 1174.66 * t) * 0.28 + sin(TAU * 1567.98 * t) * 0.20
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 26.0) * 0.42
		out[i] = clampf((sin(sub_p) * 0.55 + bell * 0.48 + crack) * env * 0.88, -1.0, 1.0)
	return _make_wav(out)


func _synth_stone_bell() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.30)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := minf(t * 160.0, 1.0) * exp(-t * 9.0)
		var chime := sin(TAU * 587.33 * t) * 0.50 + sin(TAU * 880.0 * t) * 0.34 + sin(TAU * 1318.5 * t) * 0.16
		out[i] = clampf(chime * env * 0.62, -1.0, 1.0)
	return _make_wav(out)
