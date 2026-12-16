class_name CrystalWardenBoss
extends BaseEnemy

enum WardenState {
	HOVER,
	SPIRAL_CURTAIN,
	SCISSOR_MOVE,
	SCISSOR_TELEGRAPH,
	SCISSOR_SWEEP,
	CRISSCROSS_TELEGRAPH,
	CRISSCROSS_FIRE,
	CHARGE_WINDUP,
	CHARGE_DASH,
	OVERHEAT_STUN,
}

const SCISSOR_ANCHOR := Vector2(180.0, 142.0)
const SCISSOR_LENGTH := 540.0
const SCISSOR_BEAM_RADIUS := 12.5
const SCISSOR_START_ANGLE := 0.92
const SCISSOR_END_ANGLE := 0.13
const MAX_WARDEN_BATS := 5

var _phase: int = 1
var _state: WardenState = WardenState.HOVER
var _state_timer: float = 1.35
var _state_duration: float = 1.35
var _pattern_index: int = 0

var _spiral_angle: float = 0.0
var _counter_spiral_angle: float = 0.0
var _spiral_shot_accum: float = 0.0
var _sniper_check_accum: float = 1.1
var _bumper_refresh_timer: float = 12.5
var _laser_hit_cooldown: float = 0.0
var _scissor_pulse_accum: float = 0.0

var _charge_dir: Vector2 = Vector2.DOWN
var _charge_locked: bool = false
var _charge_dashes_left: int = 0
var _lattice_waves_left: int = 0
var _lattice_orthogonal: bool = false

# Cathedral laser lines: Array of {origin: Vector2, target: Vector2}
var _crisscross_lines: Array[Dictionary] = []
var _summoned_bats: Array[BaseEnemy] = []
var _aegis_prisms: Array[BaseEnemy] = []
var _aegis_was_active: bool = false


func _configure_stats() -> void:
	enemy_id = "crystal_warden"
	display_name = "THE OBSIDIAN WARDEN"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.60
	boss_posture_max = 6.5
	rotate_sprite_to_facing = false
	collision_radius = 38.0
	var endless_extra := float(maxi(0, wave_number - 10)) * 400.0
	max_hp = 2750.0 + endless_extra
	move_speed = 52.0
	xp_value = 220.0
	shard_value = 55
	contact_damage = 1
	knockback_resistance = 0.90
	rear_crit_multiplier = 2.0
	guaranteed_fusion_core = true
	guaranteed_grimoires = 2
	drop_heal_chance = 1.0
	death_burst_color = Color(1.0, 0.64, 0.22)


func _on_spawn_ready() -> void:
	facing_dir = Vector2.DOWN
	_phase = 1
	_enter_state(WardenState.HOVER, 1.30)
	_emit_boss_hp(true)
	_spawn_side_bumpers()
	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(0.88)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("THE OBSIDIAN WARDEN", "Reliquary Sovereign of Sector I", Color(1.0, 0.84, 0.34))
	if VFXManager != null:
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 145.0, Color(0.45, 0.95, 1.0), 0.45, 0.0, false)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.45, Vector2.DOWN)


func _enter_state(next_state: WardenState, duration: float) -> void:
	_state = next_state
	_state_duration = maxf(duration, 0.05)
	_state_timer = _state_duration


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _spawn_side_bumpers() -> void:
	if _arena_ref != null and _arena_ref.has_method("spawn_temp_bumper"):
		_arena_ref.call("spawn_temp_bumper", Vector2(46.0, 316.0), 15.0)
		_arena_ref.call("spawn_temp_bumper", Vector2(314.0, 316.0), 15.0)
	_bumper_refresh_timer = 13.5


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)
	if hp <= 0.0:
		return
	if _phase == 1 and hp <= max_hp * 0.62:
		_enter_phase_2()
	elif _phase == 2 and hp <= max_hp * 0.28:
		_enter_phase_3()


func _enter_phase_2() -> void:
	_phase = 2
	display_name = "OBSIDIAN WARDEN • AEGIS UNBOUND"
	boss_posture_damage = 0.0
	_pattern_index = 0
	_crisscross_lines.clear()
	_enter_state(WardenState.HOVER, 0.95)
	_emit_boss_hp(true)

	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(1.02)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("AEGIS PRISMS DEPLOYED", "Shatter the Twin Relays or Flank the Core", Color(1.0, 0.76, 0.26))

	if VFXManager != null:
		if VFXManager.has_method("trigger_hitstop"):
			VFXManager.trigger_hitstop(0.08)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.65, Vector2.DOWN)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 180.0, Color(1.0, 0.82, 0.25), 0.48, 0.0, true)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.85, 0.3), 26, 210.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -36.0), "AEGIS WARD ENGAGED!", Color(1.0, 0.88, 0.28), true)

	_clear_enemy_bullets()
	_spawn_side_bumpers()
	_spawn_aegis_prisms()


func _enter_phase_3() -> void:
	_phase = 3
	display_name = "OBSIDIAN WARDEN • ECLIPSE CORE"
	move_speed = 60.0
	boss_posture_damage = 0.0
	_pattern_index = 0
	_crisscross_lines.clear()
	_enter_state(WardenState.HOVER, 0.85)
	_emit_boss_hp(true)

	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(1.18)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("FINAL ACT • ECLIPSE CORE", "Sovereign Overdrive Unsealed", Color(0.78, 0.52, 1.0))

	if VFXManager != null:
		if VFXManager.has_method("trigger_hitstop"):
			VFXManager.trigger_hitstop(0.09)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.72, Vector2.DOWN)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 200.0, Color(0.78, 0.46, 1.0), 0.50, 0.0, true)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(0.84, 0.56, 1.0), 30, 225.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -38.0), "ECLIPSE OVERDRIVE!", Color(0.86, 0.62, 1.0), true)

	_clear_enemy_bullets()
	_spawn_side_bumpers()
	if _count_living_prisms() == 0:
		_spawn_aegis_prisms()


func _clear_enemy_bullets() -> void:
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			if b.has_method("destroy_bullet"):
				b.call("destroy_bullet", true)
			else:
				b.queue_free()


func _spawn_aegis_prisms() -> void:
	var root := get_entities_root()
	if root == null:
		return
	var anchors: Array[Vector2] = [Vector2(68.0, 220.0), Vector2(292.0, 220.0)]
	for i in range(anchors.size()):
		var prism := _AegisPrismNode.new()
		prism.setup_context(_arena_ref, root, get_player(), wave_number)
		prism.anchor_pos = anchors[i]
		prism.hover_phase = float(i) * PI
		prism.global_position = anchors[i]
		root.add_child(prism)
		_aegis_prisms.append(prism)
	_aegis_was_active = true
	boss_aegis_shield_mult = 0.45


func _count_living_prisms() -> int:
	var alive := 0
	for i in range(_aegis_prisms.size() - 1, -1, -1):
		if is_instance_valid(_aegis_prisms[i]) and not _aegis_prisms[i]._is_dead:
			alive += 1
		else:
			_aegis_prisms.remove_at(i)
	return alive


func _sync_aegis_prism_ward() -> void:
	var alive := _count_living_prisms()
	if alive > 0:
		boss_aegis_shield_mult = 0.45
	else:
		boss_aegis_shield_mult = 1.0
		if _aegis_was_active:
			_aegis_was_active = false
			_crisscross_lines.clear()
			_enter_overheat_stun(1.85, "AEGIS SHATTERED!")


func _tick_ai(delta: float, player: Node2D) -> void:
	if _laser_hit_cooldown > 0.0:
		_laser_hit_cooldown = maxf(0.0, _laser_hit_cooldown - delta)

	_sync_aegis_prism_ward()

	_bumper_refresh_timer -= delta
	if _bumper_refresh_timer <= 0.0:
		_spawn_side_bumpers()

	var spd := get_effective_speed()
	var cadence := get_depth_cadence_multiplier()
	set_attack_anim(_state != WardenState.HOVER and _state != WardenState.OVERHEAT_STUN)
	var base_turn := 1.15 if _phase == 1 else (1.55 if _phase == 2 else 1.85)
	var turn_rate := base_turn * (1.0 - (chill_slow_ratio * 0.45 if chill_timer > 0.0 else 0.0))

	match _state:
		WardenState.HOVER:
			var target_pos := Vector2(180.0 + sin(_age * 1.25) * 62.0, 162.0 + cos(_age * 1.6) * 20.0)
			var to_target := target_pos - global_position
			velocity = to_target.normalized() * minf(spd * 1.6, to_target.length() * 4.0) if to_target.length() > 4.0 else Vector2.ZERO
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate, delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_pattern(player)

		WardenState.SPIRAL_CURTAIN:
			var anchor := Vector2(180.0 + sin(_age * 1.0) * 36.0, 174.0)
			var to_anchor := anchor - global_position
			velocity = to_anchor.normalized() * minf(spd, to_anchor.length() * 3.0) if to_anchor.length() > 4.0 else Vector2.ZERO
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate * 0.75, delta)

			_spiral_angle += (1.95 if _phase == 1 else 2.45) * delta
			_counter_spiral_angle -= 1.65 * delta
			_spiral_shot_accum -= delta
			if _spiral_shot_accum <= 0.0:
				_spiral_shot_accum = (0.23 if _phase == 1 else (0.20 if _phase == 2 else 0.18)) * cadence
				var arms := 3
				var bullet_spd := 124.0 if _phase == 1 else 134.0
				for i in range(arms):
					var ang := _spiral_angle + float(i) * (TAU / float(arms))
					var dir := Vector2.from_angle(ang)
					spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * bullet_spd, "enemy_orb", 1)
				if _phase >= 2:
					# Counter-rotating inner gate orbs for genuine bullet-curtain weaving!
					for k in range(2):
						var c_ang := _counter_spiral_angle + float(k) * PI
						var c_dir := Vector2.from_angle(c_ang)
						spawn_bullet(global_position + c_dir * (collision_radius + 4.0), c_dir * 98.0, "enemy_orb", 1)

			# Periodic aimed Crimson Punish Needles prevent passive bottom-wall camping
			_sniper_check_accum -= delta
			if _sniper_check_accum <= 0.0 and player != null:
				_sniper_check_accum = (1.20 if _phase == 1 else 0.95) * cadence
				var aim := (player.global_position - global_position).normalized()
				if aim.length_squared() < 0.01:
					aim = Vector2.DOWN
				var fan: Array[float] = [-0.24, 0.0, 0.24] if _phase >= 2 else [-0.16, 0.16]
				for off in fan:
					var nd := aim.rotated(off)
					spawn_bullet(global_position + nd * (collision_radius + 6.0), nd * 260.0, "enemy_needle", 1)

			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(WardenState.HOVER, (0.95 if _phase == 1 else 0.72) * cadence)

		WardenState.SCISSOR_MOVE:
			var to_center := SCISSOR_ANCHOR - global_position
			if to_center.length() <= 8.0 or _state_timer <= 0.0:
				global_position = SCISSOR_ANCHOR
				velocity = Vector2.ZERO
				facing_dir = Vector2.DOWN
				trigger_perilous_flash(0.48, 0.95)
				_enter_state(WardenState.SCISSOR_TELEGRAPH, 0.92 * cadence)
			else:
				velocity = to_center.normalized() * (spd * 2.7)
				rotate_facing_toward(Vector2.DOWN, turn_rate * 2.5, delta)
				_state_timer -= delta

		WardenState.SCISSOR_TELEGRAPH:
			velocity = Vector2.ZERO
			facing_dir = Vector2.DOWN
			_state_timer -= delta
			if _state_timer <= 0.0:
				_scissor_pulse_accum = 0.15
				_enter_state(WardenState.SCISSOR_SWEEP, 1.15 if _phase <= 2 else 1.02)
				if VFXManager != null and VFXManager.has_method("add_camera_shake"):
					VFXManager.add_camera_shake(0.38, Vector2.DOWN)

		WardenState.SCISSOR_SWEEP:
			velocity = Vector2.ZERO
			facing_dir = Vector2.DOWN
			var sweep_t := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
			var cur_half_ang := lerpf(SCISSOR_START_ANGLE, SCISSOR_END_ANGLE, sweep_t)

			# Timed center-lane check orbs so players actively time the scissor eye!
			_scissor_pulse_accum -= delta
			if _scissor_pulse_accum <= 0.0:
				_scissor_pulse_accum = 0.36 * cadence
				spawn_bullet(global_position + Vector2(0.0, collision_radius + 6.0), Vector2.DOWN * 168.0, "enemy_orb", 1)

			if player != null and _laser_hit_cooldown <= 0.0:
				for side in [-1.0, 1.0]:
					var beam_dir := Vector2.DOWN.rotated(side * cur_half_ang)
					var p_a := global_position + beam_dir * 18.0
					var p_b := global_position + beam_dir * SCISSOR_LENGTH
					if _point_to_segment_dist(player.global_position, p_a, p_b) <= SCISSOR_BEAM_RADIUS:
						if player.has_method("take_damage"):
							player.call("take_damage", 1, global_position)
							_laser_hit_cooldown = 0.35
							break

			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(WardenState.HOVER, 0.88 * cadence)

		WardenState.CRISSCROSS_TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate * 0.65, delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(WardenState.CRISSCROSS_FIRE, 0.48)
				if VFXManager != null and VFXManager.has_method("add_camera_shake"):
					VFXManager.add_camera_shake(0.36, Vector2.DOWN)

		WardenState.CRISSCROSS_FIRE:
			velocity = Vector2.ZERO
			if player != null and _laser_hit_cooldown <= 0.0:
				for seg in _crisscross_lines:
					var p_a: Vector2 = seg["origin"]
					var p_b: Vector2 = seg["target"]
					if _point_to_segment_dist(player.global_position, p_a, p_b) <= 13.5:
						if player.has_method("take_damage"):
							player.call("take_damage", 1, global_position)
							_laser_hit_cooldown = 0.35
							break
			_state_timer -= delta
			if _state_timer <= 0.0:
				_crisscross_lines.clear()
				if _lattice_waves_left > 0:
					_lattice_waves_left -= 1
					_lattice_orthogonal = not _lattice_orthogonal
					_build_crisscross_lasers(player, _lattice_orthogonal)
					trigger_perilous_flash(0.36, 1.16)
					_enter_state(WardenState.CRISSCROSS_TELEGRAPH, 0.76 * cadence)
				else:
					_enter_state(WardenState.HOVER, 0.78 * cadence)

		WardenState.CHARGE_WINDUP:
			if _state_timer > 0.32 and player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					_charge_dir = _charge_dir.lerp(to_p.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
			elif not _charge_locked:
				_charge_locked = true
				trigger_perilous_flash(0.32, 1.14)
			velocity = -_charge_dir * 26.0
			facing_dir = _charge_dir
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(WardenState.CHARGE_DASH, 0.85)
				_hit_squash = Vector2(1.30, 0.75)

		WardenState.CHARGE_DASH:
			var dash_spd := 380.0 if _phase >= 3 else 345.0
			velocity = _charge_dir * dash_spd
			facing_dir = _charge_dir
			_state_timer -= delta
			var slammed_wall := is_hit_wall()
			if slammed_wall or _state_timer <= 0.0:
				if slammed_wall:
					_fire_crash_orb_burst(8, 138.0)
				if _charge_dashes_left > 0:
					_charge_dashes_left -= 1
					_charge_locked = false
					if player != null:
						var to_p := player.global_position - global_position
						_charge_dir = to_p.normalized() if to_p.length_squared() > 1.0 else Vector2.DOWN
					facing_dir = _charge_dir
					_enter_state(WardenState.CHARGE_WINDUP, 0.44 * cadence)
				else:
					_enter_overheat_stun(1.65 if _phase <= 2 else 1.75, "OVERHEATED!")

		WardenState.OVERHEAT_STUN:
			velocity = velocity.move_toward(Vector2.ZERO, 360.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_force_overheat_crit = false
				_enter_state(WardenState.HOVER, 0.85 * cadence)


func _choose_next_pattern(player: Node2D) -> void:
	var cadence := get_depth_cadence_multiplier()
	var idx := _pattern_index
	_pattern_index += 1

	if _phase == 1:
		var p1_choice := idx % 3
		match p1_choice:
			0:
				_spiral_shot_accum = 0.12
				_sniper_check_accum = 0.85
				_enter_state(WardenState.SPIRAL_CURTAIN, 2.85)
			1:
				_enter_state(WardenState.SCISSOR_MOVE, 1.25)
			_:
				_lattice_waves_left = 0
				_lattice_orthogonal = false
				_build_crisscross_lasers(player, false)
				trigger_perilous_flash(0.42, 1.0)
				_enter_state(WardenState.CRISSCROSS_TELEGRAPH, 0.96 * cadence)
	else:
		var p2_choice := idx % 4
		match p2_choice:
			0:
				_summon_bats_wave(2 if _phase == 2 else 3)
				_lattice_waves_left = 1 if _phase >= 3 else 0
				_lattice_orthogonal = false
				_build_crisscross_lasers(player, false)
				trigger_perilous_flash(0.42, 1.05)
				_enter_state(WardenState.CRISSCROSS_TELEGRAPH, 0.90 * cadence)
			1:
				_enter_state(WardenState.SCISSOR_MOVE, 1.15)
			2:
				_spiral_shot_accum = 0.10
				_sniper_check_accum = 0.75
				_enter_state(WardenState.SPIRAL_CURTAIN, 2.55)
			_:
				if player != null:
					var to_p := player.global_position - global_position
					_charge_dir = to_p.normalized() if to_p.length_squared() > 1.0 else Vector2.DOWN
				else:
					_charge_dir = Vector2.DOWN
				facing_dir = _charge_dir
				_charge_locked = false
				_charge_dashes_left = 1 if _phase >= 3 else 0
				_enter_state(WardenState.CHARGE_WINDUP, 0.60 * cadence)


func _fire_crash_orb_burst(count: int, speed: float) -> void:
	var offset := randf() * (TAU / float(count))
	for i in range(count):
		var dir := Vector2.from_angle(offset + float(i) * (TAU / float(count)))
		spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * speed, "enemy_orb", 1)
	if VFXManager != null and VFXManager.has_method("add_camera_shake"):
		VFXManager.add_camera_shake(0.42, _charge_dir)


func _enter_overheat_stun(duration: float = 1.65, callout: String = "OVERHEATED!") -> void:
	_enter_state(WardenState.OVERHEAT_STUN, duration)
	shield_cracked_timer = duration
	_force_overheat_crit = true
	velocity = Vector2.ZERO

	if AudioManager != null and AudioManager.has_method("play_posture_break"):
		AudioManager.play_posture_break()
	if VFXManager != null:
		if VFXManager.has_method("trigger_hitstop"):
			VFXManager.trigger_hitstop(0.05)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.50, _charge_dir)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 118.0, Color(1.0, 0.85, 0.25), 0.35, 0.0, false)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.84, 0.28), 20, 175.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -36.0), callout, Color(1.0, 0.90, 0.25), true)


func _build_crisscross_lasers(player: Node2D, orthogonal: bool = false) -> void:
	_crisscross_lines.clear()
	var focus := player.global_position if player != null else Vector2(180.0, 440.0)
	var focus_y := clampf(focus.y, 240.0, 545.0)
	if not orthogonal:
		# Wave A: Diagonal X-Cathedral Cage + Horizontal Cutoff Bar
		_crisscross_lines.append({
			"origin": Vector2(20.0, clampf(focus_y - 185.0, 52.0, 410.0)),
			"target": Vector2(340.0, clampf(focus_y + 165.0, 220.0, 598.0)),
		})
		_crisscross_lines.append({
			"origin": Vector2(340.0, clampf(focus_y - 185.0, 52.0, 410.0)),
			"target": Vector2(20.0, clampf(focus_y + 165.0, 220.0, 598.0)),
		})
		if _phase >= 2:
			var bar_y := clampf(focus_y + (58.0 if focus_y < 430.0 else -64.0), 180.0, 565.0)
			_crisscross_lines.append({
				"origin": Vector2(20.0, bar_y),
				"target": Vector2(340.0, bar_y),
			})
	else:
		# Wave B (Phase 3 Follow-Up): Orthogonal Vault Pillars + Player-Band Crossbar
		_crisscross_lines.append({
			"origin": Vector2(112.0, 54.0),
			"target": Vector2(112.0, 596.0),
		})
		_crisscross_lines.append({
			"origin": Vector2(248.0, 54.0),
			"target": Vector2(248.0, 596.0),
		})
		_crisscross_lines.append({
			"origin": Vector2(20.0, focus_y),
			"target": Vector2(340.0, focus_y),
		})


func _count_living_bats() -> int:
	var alive := 0
	for i in range(_summoned_bats.size() - 1, -1, -1):
		if is_instance_valid(_summoned_bats[i]) and not _summoned_bats[i]._is_dead:
			alive += 1
		else:
			_summoned_bats.remove_at(i)
	return alive


func _summon_bats_wave(count: int) -> void:
	var root := get_entities_root()
	if root == null:
		return
	var spots: Array[Vector2] = [
		Vector2(66.0, 102.0),
		Vector2(180.0, 84.0),
		Vector2(294.0, 102.0),
	]
	for i in range(count):
		if _count_living_bats() >= MAX_WARDEN_BATS:
			break
		var bat := ShadowBat.new()
		bat.setup_context(_arena_ref, root, get_player(), wave_number)
		bat.global_position = spots[i % spots.size()]
		bat.weave_phase = float(i) * 2.1
		bat.xp_value = 4.0
		bat.shard_value = 1
		root.add_child(bat)
		_summoned_bats.append(bat)


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	_emit_boss_hp(false)
	_crisscross_lines.clear()
	if _arena_ref != null and _arena_ref.has_method("clear_temp_bumpers"):
		_arena_ref.call("clear_temp_bumpers")
	_clear_enemy_bullets()
	for i in range(_summoned_bats.size()):
		var bat_ref: Variant = _summoned_bats[i]
		if is_instance_valid(bat_ref) and bat_ref is BaseEnemy:
			var bat: BaseEnemy = bat_ref as BaseEnemy
			if not bat._is_dead:
				if VFXManager != null and VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(bat.global_position, Color(1.0, 0.85, 0.35), 8, 120.0, Vector2.ZERO, 360.0)
				bat.queue_free()
	_summoned_bats.clear()
	for i in range(_aegis_prisms.size()):
		var prism_ref: Variant = _aegis_prisms[i]
		if is_instance_valid(prism_ref) and prism_ref is BaseEnemy:
			var prism: BaseEnemy = prism_ref as BaseEnemy
			if not prism._is_dead:
				prism._is_dead = true
				prism.remove_from_group("enemies")
				if VFXManager != null and VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(prism.global_position, Color(1.0, 0.86, 0.32), 12, 145.0, Vector2.ZERO, 360.0)
				prism.queue_free()
	_aegis_prisms.clear()


func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return p.distance_to(closest)


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Phase 3 Eclipse Sovereign aura
	if _phase >= 3:
		var ep := 0.5 + 0.5 * sin(_age * 10.0)
		canvas.draw_circle(Vector2.ZERO, collision_radius + 9.0 + ep * 4.0, Color(0.72, 0.38, 1.0, 0.16 + 0.08 * ep))

	# Golden Aegis Prism tether beams + protective ward halo while Relay Prisms stand
	var living_prisms := 0
	for prism in _aegis_prisms:
		if is_instance_valid(prism) and not prism._is_dead:
			living_prisms += 1
			var rel := to_local(prism.global_position)
			var t_pulse := 0.65 + 0.35 * sin(_age * 11.0)
			canvas.draw_line(Vector2.ZERO, rel, Color(1.0, 0.82, 0.28, 0.30 * t_pulse), 4.5)
			canvas.draw_line(Vector2.ZERO, rel, Color(1.0, 0.96, 0.75, 0.72 * t_pulse), 1.6)
	if living_prisms > 0:
		canvas.draw_arc(Vector2.ZERO, collision_radius + 7.5, 0.0, TAU, 28, Color(1.0, 0.84, 0.32, 0.52), 1.8)

	# Radiant golden Heart-Crystal weak-spot glow on rear/flanks
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.78)
	var pulse := 0.72 + 0.28 * sin(_age * 8.0)
	canvas.draw_circle(back_pos, 10.0 * pulse, Color(1.0, 0.86, 0.26, 0.40))
	canvas.draw_circle(back_pos, 4.5, Color(1.0, 0.98, 0.72, 0.95))

	# Twin Sweeping Scissor-Lasers
	if _state == WardenState.SCISSOR_TELEGRAPH:
		var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		for side in [-1.0, 1.0]:
			var start_dir := Vector2.DOWN.rotated(side * SCISSOR_START_ANGLE)
			var end_dir := Vector2.DOWN.rotated(side * SCISSOR_END_ANGLE)
			var line_col := Color(1.0, 0.20, 0.36, 0.35 + 0.55 * prog)
			canvas.draw_line(start_dir * 18.0, start_dir * SCISSOR_LENGTH, line_col, 2.6)
			canvas.draw_line(end_dir * 18.0, end_dir * 190.0, Color(1.0, 0.82, 0.34, 0.20 + 0.25 * prog), 1.2)
			var arc_a := start_dir.angle()
			var arc_b := end_dir.angle()
			canvas.draw_arc(Vector2.ZERO, 96.0, minf(arc_a, arc_b), maxf(arc_a, arc_b), 12, Color(1.0, 0.32, 0.42, 0.38 * prog), 1.6)
	elif _state == WardenState.SCISSOR_SWEEP:
		var sweep_t := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		var cur_half_ang := lerpf(SCISSOR_START_ANGLE, SCISSOR_END_ANGLE, sweep_t)
		for side in [-1.0, 1.0]:
			var beam_dir := Vector2.DOWN.rotated(side * cur_half_ang)
			var a := beam_dir * 18.0
			var b := beam_dir * SCISSOR_LENGTH
			canvas.draw_line(a, b, Color(1.0, 0.14, 0.36, 0.85), 18.0)
			canvas.draw_line(a, b, Color(1.0, 0.94, 0.96, 0.96), 7.0)

	# Cathedral Laser Lattice
	if _state == WardenState.CRISSCROSS_TELEGRAPH or _state == WardenState.CRISSCROSS_FIRE:
		for seg in _crisscross_lines:
			var a := to_local(seg["origin"])
			var b := to_local(seg["target"])
			if _state == WardenState.CRISSCROSS_TELEGRAPH:
				var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
				var blink := 0.55 + 0.45 * sin(_age * 38.0)
				canvas.draw_line(a, b, Color(1.0, 0.18, 0.34, 0.32 + 0.58 * prog * blink), 2.6)
			else:
				canvas.draw_line(a, b, Color(1.0, 0.16, 0.36, 0.88), 16.0)
				canvas.draw_line(a, b, Color(1.0, 0.94, 0.96, 0.95), 6.0)

	# Bastion Meteor Rush Telegraph
	if _state == WardenState.CHARGE_WINDUP or _state == WardenState.CHARGE_DASH:
		var dir := _charge_dir.normalized()
		var col := Color(1.0, 0.88, 0.36, 0.92) if _charge_locked else (Color(1.0, 0.24, 0.36, 0.88) if _state == WardenState.CHARGE_WINDUP else Color(1.0, 0.75, 0.24, 0.65))
		canvas.draw_line(dir * (collision_radius + 6.0), dir * 260.0, col, 3.6)

	# Overheat Stun Golden Weak-Spot Beacon
	if _state == WardenState.OVERHEAT_STUN:
		var stun_pulse := 0.5 + 0.5 * sin(_age * 16.0)
		canvas.draw_circle(Vector2.ZERO, collision_radius + 10.0 + stun_pulse * 6.0, Color(1.0, 0.85, 0.22, 0.22))
		canvas.draw_arc(Vector2.ZERO, collision_radius + 9.0 + stun_pulse * 5.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.32, 0.95), 3.0)


class _AegisPrismNode extends BaseEnemy:
	var anchor_pos: Vector2 = Vector2(68.0, 220.0)
	var hover_phase: float = 0.0

	func _configure_stats() -> void:
		enemy_id = "rune_totem"
		display_name = "Aegis Prism"
		is_bumper = true
		collision_radius = 14.0
		max_hp = 135.0
		move_speed = 28.0
		xp_value = 0.0
		shard_value = 0
		contact_damage = 0 # Safe ricochet-charging bumper relay crystal!
		knockback_resistance = 1.0
		guaranteed_fusion_core = false
		fusion_core_drop_chance = 0.0
		death_burst_color = Color(1.0, 0.84, 0.28)

	func _on_spawn_ready() -> void:
		if _sprite != null:
			_sprite.modulate = Color(1.22, 1.02, 0.58, 1.0)
		if VFXManager != null and VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.86, 0.34), 12, 135.0, Vector2.ZERO, 360.0)

	func _tick_ai(_delta: float, _player: Node2D) -> void:
		var target := anchor_pos + Vector2(0.0, sin(_age * 2.4 + hover_phase) * 16.0)
		var diff := target - global_position
		velocity = diff * 4.0 if diff.length() > 1.0 else Vector2.ZERO

	func _draw_custom_overlay(canvas: Node2D) -> void:
		var pulse := 0.5 + 0.5 * sin(_age * 7.5 + hover_phase)
		var rim_col := Color(0.36, 0.96, 1.0, 0.90) if _bumper_flash_timer > 0.0 else Color(1.0, 0.84, 0.28, 0.72 + 0.22 * pulse)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 3.2, 0.0, TAU, 20, rim_col, 2.2)
		var d := collision_radius * 0.62
		var diamond := PackedVector2Array([
			Vector2(0.0, -d),
			Vector2(d * 0.75, 0.0),
			Vector2(0.0, d),
			Vector2(-d * 0.75, 0.0),
			Vector2(0.0, -d),
		])
		canvas.draw_polyline(diamond, Color(1.0, 0.96, 0.72, 0.92), 1.4)
