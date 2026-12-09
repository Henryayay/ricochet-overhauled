class_name CrystalWardenBoss
extends BaseEnemy

enum WardenState {
	HOVER,
	SPIRAL_CURTAIN,
	CENTER_LASER_MOVE,
	CENTER_LASER_TELEGRAPH,
	CENTER_LASER_FIRE,
	CRISSCROSS_TELEGRAPH,
	CRISSCROSS_FIRE,
	CHARGE_WINDUP,
	CHARGE_DASH,
	OVERHEAT_STUN,
}

const CENTER_LASER_ANCHOR := Vector2(180.0, 152.0)
const CENTER_LASER_HALF_WIDTH := 28.0
const MAX_WARDEN_BATS := 5

var _phase: int = 1
var _state: WardenState = WardenState.HOVER
var _state_timer: float = 1.4
var _pattern_index: int = 0

var _spiral_angle: float = 0.0
var _spiral_shot_accum: float = 0.0
var _bumper_refresh_timer: float = 12.5
var _laser_hit_cooldown: float = 0.0
var _charge_dir: Vector2 = Vector2.DOWN

# Phase 2 crisscrossing laser lines: Array of {origin: Vector2, target: Vector2}
var _crisscross_lines: Array[Dictionary] = []
var _summoned_bats: Array[BaseEnemy] = []


func _configure_stats() -> void:
	enemy_id = "crystal_warden"
	display_name = "THE OBSIDIAN WARDEN"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.65
	rotate_sprite_to_facing = true
	collision_radius = 38.0
	var endless_extra := float(maxi(0, wave_number - 10)) * 340.0
	max_hp = 2100.0 + endless_extra
	move_speed = 48.0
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
	_state = WardenState.HOVER
	_state_timer = 1.35
	_emit_boss_hp(true)
	_spawn_side_bumpers()
	if VFXManager != null:
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 140.0, Color(0.45, 0.95, 1.0), 0.45, 0.0, false)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.45, Vector2.DOWN)


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _spawn_side_bumpers() -> void:
	if _arena_ref != null and _arena_ref.has_method("spawn_temp_bumper"):
		_arena_ref.call("spawn_temp_bumper", Vector2(46.0, 276.0), 14.0)
		_arena_ref.call("spawn_temp_bumper", Vector2(314.0, 276.0), 14.0)
	_bumper_refresh_timer = 12.8


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)
	if _phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
		_enter_phase_2()


func _enter_phase_2() -> void:
	_phase = 2
	shield_arc_dot = 0.65 # One Bastion plate shatters off -> wider exposed golden weak spot!
	_pattern_index = 0
	_crisscross_lines.clear()
	_state = WardenState.HOVER
	_state_timer = 0.95

	# Dramatic hit-stop + shatter burst + fair bullet clear on transition!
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
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -34.0), "BASTION SHATTERED!", Color(1.0, 0.88, 0.28), true)

	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			if b.has_method("destroy_bullet"):
				b.call("destroy_bullet", true)
			else:
				b.queue_free()

	_spawn_side_bumpers()


func _tick_ai(delta: float, player: Node2D) -> void:
	if _laser_hit_cooldown > 0.0:
		_laser_hit_cooldown = maxf(0.0, _laser_hit_cooldown - delta)

	# Keep side bank-shot bumpers refreshed throughout the boss encounter!
	_bumper_refresh_timer -= delta
	if _bumper_refresh_timer <= 0.0:
		_spawn_side_bumpers()

	var spd := get_effective_speed()
	set_attack_anim(_state != WardenState.HOVER and _state != WardenState.OVERHEAT_STUN)
	var base_turn := 1.05 if _phase == 1 else 1.65
	var turn_rate := base_turn * (1.0 - (chill_slow_ratio * 0.45 if chill_timer > 0.0 else 0.0))

	match _state:
		WardenState.HOVER:
			var target_pos := Vector2(180.0 + sin(_age * 1.1) * 58.0, 168.0 + cos(_age * 1.5) * 20.0)
			var to_target := target_pos - global_position
			velocity = to_target.normalized() * minf(spd * 1.5, to_target.length() * 4.0) if to_target.length() > 4.0 else Vector2.ZERO
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate, delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_pattern(player)

		WardenState.SPIRAL_CURTAIN:
			var anchor := Vector2(180.0 + sin(_age * 0.9) * 32.0, 182.0)
			var to_anchor := anchor - global_position
			velocity = to_anchor.normalized() * minf(spd, to_anchor.length() * 3.0) if to_anchor.length() > 4.0 else Vector2.ZERO
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate * 0.75, delta)

			_spiral_angle += (1.75 if _phase == 1 else 2.25) * delta
			_spiral_shot_accum -= delta
			if _spiral_shot_accum <= 0.0:
				_spiral_shot_accum = (0.24 if _phase == 1 else 0.21) * get_depth_cadence_multiplier()
				var arms := 2 if _phase == 1 else 3
				var bullet_spd := 112.0 if _phase == 1 else 120.0
				for i in range(arms):
					var ang := _spiral_angle + float(i) * (TAU / float(arms))
					var dir := Vector2.from_angle(ang)
					spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * bullet_spd, "enemy_orb", 1)

			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = WardenState.HOVER
				_state_timer = (1.15 if _phase == 1 else 0.85) * get_depth_cadence_multiplier()

		WardenState.CENTER_LASER_MOVE:
			var to_center := CENTER_LASER_ANCHOR - global_position
			if to_center.length() <= 8.0 or _state_timer <= 0.0:
				global_position = CENTER_LASER_ANCHOR
				velocity = Vector2.ZERO
				facing_dir = Vector2.DOWN
				_state = WardenState.CENTER_LASER_TELEGRAPH
				_state_timer = 1.15
			else:
				velocity = to_center.normalized() * (spd * 2.4)
				rotate_facing_toward(Vector2.DOWN, turn_rate * 2.5, delta)
				_state_timer -= delta

		WardenState.CENTER_LASER_TELEGRAPH:
			velocity = Vector2.ZERO
			facing_dir = Vector2.DOWN
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = WardenState.CENTER_LASER_FIRE
				_state_timer = 0.9
				if VFXManager != null and VFXManager.has_method("add_camera_shake"):
					VFXManager.add_camera_shake(0.35, Vector2.DOWN)

		WardenState.CENTER_LASER_FIRE:
			velocity = Vector2.ZERO
			facing_dir = Vector2.DOWN
			if player != null and _laser_hit_cooldown <= 0.0:
				if player.global_position.y >= global_position.y + 8.0 and absf(player.global_position.x - global_position.x) <= CENTER_LASER_HALF_WIDTH:
					if player.has_method("take_damage"):
						player.call("take_damage", 1, Vector2(global_position.x, player.global_position.y))
						_laser_hit_cooldown = 0.35
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = WardenState.HOVER
				_state_timer = 1.15

		WardenState.CRISSCROSS_TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 220.0 * delta)
			if player != null:
				rotate_facing_toward((player.global_position - global_position).normalized(), turn_rate * 0.6, delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = WardenState.CRISSCROSS_FIRE
				_state_timer = 0.55
				if VFXManager != null and VFXManager.has_method("add_camera_shake"):
					VFXManager.add_camera_shake(0.32, Vector2.DOWN)

		WardenState.CRISSCROSS_FIRE:
			velocity = Vector2.ZERO
			if player != null and _laser_hit_cooldown <= 0.0:
				for seg in _crisscross_lines:
					var p_a: Vector2 = seg["origin"]
					var p_b: Vector2 = seg["target"]
					var d := _point_to_segment_dist(player.global_position, p_a, p_b)
					if d <= 15.0:
						if player.has_method("take_damage"):
							player.call("take_damage", 1, global_position)
							_laser_hit_cooldown = 0.35
							break
			_state_timer -= delta
			if _state_timer <= 0.0:
				_crisscross_lines.clear()
				_state = WardenState.HOVER
				_state_timer = 0.85

		WardenState.CHARGE_WINDUP:
			velocity = -_charge_dir * 20.0
			facing_dir = _charge_dir
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = WardenState.CHARGE_DASH
				_state_timer = 0.95
				_hit_squash = Vector2(1.28, 0.76)

		WardenState.CHARGE_DASH:
			velocity = _charge_dir * 290.0
			facing_dir = _charge_dir
			_state_timer -= delta
			var slammed_wall := is_hit_wall()
			if slammed_wall or _state_timer <= 0.0:
				_enter_overheat_stun()

		WardenState.OVERHEAT_STUN:
			# 2.5s glowing Golden Overheat Stun Window — 3x Charge Brake & Fire MELTS it!
			velocity = velocity.move_toward(Vector2.ZERO, 360.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_force_overheat_crit = false
				_state = WardenState.HOVER
				_state_timer = 1.0


func _choose_next_pattern(player: Node2D) -> void:
	var idx := _pattern_index
	_pattern_index += 1

	if _phase == 1:
		# Phase 1 alternates Sweeping Spiral Curtain and Telegraphed Wide Center Vertical Laser
		if idx % 2 == 0:
			_state = WardenState.SPIRAL_CURTAIN
			_state_timer = 3.1
			_spiral_shot_accum = 0.15
		else:
			_state = WardenState.CENTER_LASER_MOVE
			_state_timer = 1.4
	else:
		# Phase 2 cycles: Bat Swarm + Crisscross Lasers -> Enraged Spiral -> Heavy Charge + 2.5s Overheat Stun!
		var p2_choice := idx % 3
		match p2_choice:
			0:
				_summon_bats_wave(3)
				_build_crisscross_lasers(player)
				_state = WardenState.CRISSCROSS_TELEGRAPH
				_state_timer = 1.15
			1:
				_state = WardenState.SPIRAL_CURTAIN
				_state_timer = 2.6
				_spiral_shot_accum = 0.12
			_:
				if player != null:
					var to_p := player.global_position - global_position
					_charge_dir = to_p.normalized() if to_p.length_squared() > 1.0 else Vector2.DOWN
				else:
					_charge_dir = Vector2.DOWN
				facing_dir = _charge_dir
				_state = WardenState.CHARGE_WINDUP
				_state_timer = 0.65


func _enter_overheat_stun() -> void:
	_state = WardenState.OVERHEAT_STUN
	_state_timer = 2.5
	shield_cracked_timer = 2.5
	_force_overheat_crit = true
	velocity = Vector2.ZERO

	if VFXManager != null:
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.5, _charge_dir)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 110.0, Color(1.0, 0.85, 0.25), 0.35, 0.0, false)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.84, 0.28), 18, 165.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -34.0), "OVERHEATED!", Color(1.0, 0.9, 0.25), true)


func _build_crisscross_lasers(player: Node2D) -> void:
	_crisscross_lines.clear()
	var focus := player.global_position if player != null else Vector2(180.0, 440.0)
	var focus_y := clampf(focus.y, 260.0, 560.0)
	# Two dramatic diagonal crisscrossing lasers intersecting near the player's band
	_crisscross_lines.append({
		"origin": Vector2(20.0, clampf(focus_y - 190.0, 52.0, 420.0)),
		"target": Vector2(340.0, clampf(focus_y + 170.0, 220.0, 620.0)),
	})
	_crisscross_lines.append({
		"origin": Vector2(340.0, clampf(focus_y - 190.0, 52.0, 420.0)),
		"target": Vector2(20.0, clampf(focus_y + 170.0, 220.0, 620.0)),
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
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			if b.has_method("destroy_bullet"):
				b.call("destroy_bullet", true)
			else:
				b.queue_free()
	for i in range(_summoned_bats.size()):
		var bat_ref: Variant = _summoned_bats[i]
		if is_instance_valid(bat_ref) and bat_ref is BaseEnemy:
			var bat: BaseEnemy = bat_ref as BaseEnemy
			if not bat._is_dead:
				if VFXManager != null and VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(bat.global_position, Color(1.0, 0.85, 0.35), 8, 120.0, Vector2.ZERO, 360.0)
				bat.queue_free()
	_summoned_bats.clear()


func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return p.distance_to(closest)


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Radiant golden Heart-Crystal weak-spot glow on rear/flanks
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.78)
	var pulse := 0.72 + 0.28 * sin(_age * 8.0)
	canvas.draw_circle(back_pos, 10.0 * pulse, Color(1.0, 0.86, 0.26, 0.38))
	canvas.draw_circle(back_pos, 4.5, Color(1.0, 0.98, 0.72, 0.94))

	# Wide Center Vertical Laser (Phase 1 signature)
	if _state == WardenState.CENTER_LASER_TELEGRAPH:
		var prog := 1.0 - clampf(_state_timer / 1.15, 0.0, 1.0)
		var rect := Rect2(-CENTER_LASER_HALF_WIDTH, 16.0, CENTER_LASER_HALF_WIDTH * 2.0, 500.0)
		canvas.draw_rect(rect, Color(1.0, 0.16, 0.3, 0.12 + 0.22 * prog))
		var edge_x := CENTER_LASER_HALF_WIDTH * lerpf(1.2, 1.0, prog)
		var line_col := Color(1.0, 0.25, 0.38, 0.5 + 0.45 * prog)
		canvas.draw_line(Vector2(-edge_x, 16.0), Vector2(-edge_x, 516.0), line_col, 2.0)
		canvas.draw_line(Vector2(edge_x, 16.0), Vector2(edge_x, 516.0), line_col, 2.0)
		canvas.draw_line(Vector2(0.0, 16.0), Vector2(0.0, 516.0), Color(1.0, 0.9, 0.92, 0.45 * prog), 1.5)
	elif _state == WardenState.CENTER_LASER_FIRE:
		var wobble := sin(_age * 50.0) * 3.0
		var outer_w := (CENTER_LASER_HALF_WIDTH + wobble) * 2.0
		canvas.draw_rect(Rect2(-outer_w * 0.5, 16.0, outer_w, 500.0), Color(1.0, 0.14, 0.36, 0.78))
		var inner_w := CENTER_LASER_HALF_WIDTH * 0.85
		canvas.draw_rect(Rect2(-inner_w * 0.5, 16.0, inner_w, 500.0), Color(1.0, 0.94, 0.96, 0.95))

	# Phase 2 Crisscrossing Red Lasers
	if _state == WardenState.CRISSCROSS_TELEGRAPH or _state == WardenState.CRISSCROSS_FIRE:
		for seg in _crisscross_lines:
			var a := to_local(seg["origin"])
			var b := to_local(seg["target"])
			if _state == WardenState.CRISSCROSS_TELEGRAPH:
				var prog := 1.0 - clampf(_state_timer / 1.15, 0.0, 1.0)
				var blink := 0.5 + 0.5 * sin(_age * 36.0)
				canvas.draw_line(a, b, Color(1.0, 0.18, 0.34, 0.35 + 0.5 * prog * blink), 2.5)
			else:
				canvas.draw_line(a, b, Color(1.0, 0.16, 0.36, 0.88), 16.0)
				canvas.draw_line(a, b, Color(1.0, 0.94, 0.96, 0.95), 6.0)

	# Heavy Bastion Charge Telegraph
	if _state == WardenState.CHARGE_WINDUP or _state == WardenState.CHARGE_DASH:
		var dir := _charge_dir.normalized()
		var col := Color(1.0, 0.24, 0.36, 0.88) if _state == WardenState.CHARGE_WINDUP else Color(1.0, 0.75, 0.24, 0.65)
		canvas.draw_line(dir * (collision_radius + 6.0), dir * 240.0, col, 3.5)

	# 2.5s Overheat Stun Golden Weak-Spot Beacon!
	if _state == WardenState.OVERHEAT_STUN:
		var stun_pulse := 0.5 + 0.5 * sin(_age * 16.0)
		canvas.draw_circle(Vector2.ZERO, collision_radius + 10.0 + stun_pulse * 6.0, Color(1.0, 0.85, 0.22, 0.22))
		canvas.draw_arc(Vector2.ZERO, collision_radius + 9.0 + stun_pulse * 5.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.32, 0.95), 3.0)
