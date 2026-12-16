class_name RoyalSlimeMiniboss
extends BaseEnemy

enum BossState {
	MARCH,
	COMBO_WINDUP,
	COMBO_LUNGE,
	WALL_EMBED_STAGGER,
	CRESCENT_WINDUP,
	ANVIL_WINDUP,
	RECOVER,
}

const P1_TURN_SPEED_RAD := 1.18
const P2_TURN_SPEED_RAD := 1.48
const BASE_LUNGE_SPEED := 315.0
const FINISHER_LUNGE_SPEED := 395.0
const ORB_SPEED := 128.0
const NEEDLE_SPEED := 248.0
const ANVIL_BLAST_RADIUS := 74.0
const MAX_ACTIVE_BATS := 4

var _phase: int = 1
var _state: BossState = BossState.MARCH
var _state_timer: float = 1.35
var _state_duration: float = 1.35
var _attack_index: int = 0
var _combo_step: int = 0
var _combo_max: int = 2
var _windup_locked: bool = false
var _ring_angle_offset: float = 0.0
var _anvil_diagonal: bool = false
var _summoned_bats: Array[BaseEnemy] = []


func _configure_stats() -> void:
	enemy_id = "royal_slime"
	display_name = "DREAD IRONLORD"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.62
	boss_posture_max = 5.2
	rotate_sprite_to_facing = false
	collision_radius = 28.0
	var endless_extra := float(maxi(0, wave_number - 5)) * 165.0
	max_hp = 1050.0 + endless_extra
	move_speed = 50.0
	xp_value = 105.0
	shard_value = 20
	contact_damage = 1
	knockback_resistance = 0.84
	rear_crit_multiplier = 2.0
	guaranteed_fusion_core = true
	guaranteed_grimoires = 1
	drop_heal_chance = 1.0
	death_burst_color = Color(0.92, 0.32, 0.22)


func _on_spawn_ready() -> void:
	var p := get_player()
	if p != null:
		var to_p := p.global_position - global_position
		if to_p.length_squared() > 1.0:
			facing_dir = to_p.normalized()
	_phase = 1
	_state = BossState.MARCH
	_state_duration = 1.35
	_state_timer = 1.35
	_emit_boss_hp(true)
	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(0.96)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("DREAD IRONLORD", "Oathbreaker of the Iron Vault", Color(1.0, 0.78, 0.30))
	if VFXManager != null:
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 96.0, Color(1.0, 0.80, 0.28), 0.38, 0.0, false)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.36, Vector2.DOWN)


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)
	if _phase == 1 and hp <= max_hp * 0.55 and hp > 0.0:
		_enter_phase_2()


func _enter_phase_2() -> void:
	_phase = 2
	display_name = "DREAD IRONLORD • UNCHAINED"
	move_speed = 58.0
	boss_posture_damage = 0.0
	_state = BossState.MARCH
	_state_duration = 0.82
	_state_timer = 0.82
	_emit_boss_hp(true)

	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(1.10)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("BLOOD OATH UNSEALED", "Dread Ironlord • Unchained Fury", Color(1.0, 0.32, 0.24))

	if VFXManager != null:
		if VFXManager.has_method("trigger_hitstop"):
			VFXManager.trigger_hitstop(0.075)
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.55, Vector2.DOWN)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 145.0, Color(1.0, 0.26, 0.22), 0.44, 0.0, true)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.36, 0.18), 24, 195.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -34.0), "BLOOD OATH UNSEALED!", Color(1.0, 0.36, 0.24), true)

	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			if b.has_method("destroy_bullet"):
				b.call("destroy_bullet", true)
			else:
				b.queue_free()

	# Drop 2 tactical side Anvil Bumpers so skilled snipers can carve deep Phase 2 bank angles!
	if _arena_ref != null and _arena_ref.has_method("spawn_temp_bumper"):
		_arena_ref.call("spawn_temp_bumper", Vector2(52.0, 304.0), 18.0)
		_arena_ref.call("spawn_temp_bumper", Vector2(308.0, 304.0), 18.0)


func _tick_ai(delta: float, player: Node2D) -> void:
	var active_atk := (
		_state == BossState.COMBO_WINDUP
		or _state == BossState.COMBO_LUNGE
		or _state == BossState.CRESCENT_WINDUP
		or _state == BossState.ANVIL_WINDUP
	)
	set_attack_anim(active_atk)
	var spd := get_effective_speed()
	var base_turn := P1_TURN_SPEED_RAD if _phase == 1 else P2_TURN_SPEED_RAD
	var turn_rate := base_turn * (1.0 - (chill_slow_ratio * 0.50 if chill_timer > 0.0 else 0.0))
	var cadence := get_depth_cadence_multiplier()

	match _state:
		BossState.MARCH:
			if player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					rotate_facing_toward(to_p.normalized(), turn_rate, delta)
			velocity = facing_dir * spd
			_state_timer -= delta
			if _state_timer <= 0.0:
				_pick_next_attack(player)

		BossState.COMBO_WINDUP:
			var is_delayed_finisher := (_phase == 2 and _combo_step == _combo_max)
			var lock_threshold := 0.33 if is_delayed_finisher else 0.24
			if _state_timer > lock_threshold and player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					var track_spd := 4.4 if is_delayed_finisher else 3.2
					rotate_facing_toward(to_p.normalized(), track_spd, delta)
			elif not _windup_locked:
				_windup_locked = true
				trigger_perilous_flash(lock_threshold, 1.22 if is_delayed_finisher else 1.0)
			velocity = -facing_dir * (30.0 if is_delayed_finisher else 22.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = BossState.COMBO_LUNGE
				_state_duration = 0.68 if is_delayed_finisher else 0.58
				_state_timer = _state_duration
				_hit_squash = Vector2(1.32, 0.74)

		BossState.COMBO_LUNGE:
			var is_finisher := (_combo_step >= _combo_max)
			var raw_lunge := FINISHER_LUNGE_SPEED if (_phase == 2 and is_finisher) else (BASE_LUNGE_SPEED + float(_combo_step - 1) * 28.0)
			var lunge_spd := raw_lunge * (1.0 - (chill_slow_ratio * 0.35 if chill_timer > 0.0 else 0.0))
			velocity = facing_dir * lunge_spd
			_state_timer -= delta
			var hit_wall := is_hit_wall()
			if hit_wall or _state_timer <= 0.0:
				if hit_wall:
					_fire_wall_crash_wake()
				if _combo_step < _combo_max:
					# Immediate FromSoft combo chain into follow-up lunge!
					_combo_step += 1
					_windup_locked = false
					_state = BossState.COMBO_WINDUP
					var next_is_delayed := (_phase == 2 and _combo_step == _combo_max)
					_state_duration = (0.68 if next_is_delayed else 0.32) * cadence
					_state_timer = _state_duration
				else:
					if hit_wall:
						# Nintendo skill reward: baiting the final charge into masonry embeds his shield!
						_enter_wall_embed_stagger(cadence)
					else:
						_enter_state(BossState.RECOVER, 0.56 * cadence)

		BossState.WALL_EMBED_STAGGER:
			velocity = velocity.move_toward(Vector2.ZERO, 340.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(BossState.MARCH, (1.15 if _phase == 1 else 0.90) * cadence)

		BossState.CRESCENT_WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, 220.0 * delta)
			if _state_timer > 0.22 and player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					rotate_facing_toward(to_p.normalized(), 3.6, delta)
			elif not _windup_locked:
				_windup_locked = true
			_state_timer -= delta
			if _state_timer <= 0.0:
				_fire_crescent_and_gates()
				_enter_state(BossState.RECOVER, 0.58 * cadence)

		BossState.ANVIL_WINDUP:
			velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_anvil_slam(player)
				_enter_state(BossState.RECOVER, 0.62 * cadence)

		BossState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 280.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(BossState.MARCH, (1.22 if _phase == 1 else 0.92) * cadence)


func _enter_state(next_state: BossState, duration: float) -> void:
	_state = next_state
	_state_duration = maxf(duration, 0.05)
	_state_timer = _state_duration


func _pick_next_attack(player: Node2D) -> void:
	var cadence := get_depth_cadence_multiplier()
	var choice := _attack_index % 3
	_attack_index += 1
	_windup_locked = false

	match choice:
		0:
			_combo_step = 1
			_combo_max = 2 if _phase == 1 else 3
			if player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					facing_dir = facing_dir.lerp(to_p.normalized(), 0.55).normalized()
			_enter_state(BossState.COMBO_WINDUP, 0.48 * cadence)
		1:
			_enter_state(BossState.CRESCENT_WINDUP, 0.52 * cadence)
		_:
			trigger_perilous_flash(0.45, 0.92)
			_enter_state(BossState.ANVIL_WINDUP, 0.62 * cadence)


func _fire_wall_crash_wake() -> void:
	var f := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	for deg in [-105.0, -72.0, 72.0, 105.0]:
		var dir := f.rotated(deg_to_rad(deg))
		spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * 210.0, "enemy_needle", 1)
	if _phase == 2:
		_fire_orb_ring(6, ORB_SPEED * 0.92, 0.25)
	if VFXManager != null:
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.36, f)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, 64.0, Color(1.0, 0.28, 0.36), 0.24, 0.0, false)


func _enter_wall_embed_stagger(cadence: float) -> void:
	_enter_state(BossState.WALL_EMBED_STAGGER, 1.30 * cadence)
	velocity = Vector2.ZERO
	_hit_squash = Vector2(0.80, 1.24)
	if AudioManager != null and AudioManager.has_method("play_shield_block"):
		AudioManager.play_shield_block()
	if VFXManager != null:
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -34.0), "SHIELD EMBEDDED!", Color(0.36, 0.96, 1.0), true)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position + facing_dir * collision_radius, Color(1.0, 0.78, 0.28), 14, 150.0, -facing_dir, 130.0)


func _fire_crescent_and_gates() -> void:
	var aim := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	# Directed 5-needle Oathbreaker Crescent Slash wave
	var angles_deg: Array[float] = [-28.0, -14.0, 0.0, 14.0, 28.0]
	var speeds: Array[float] = [196.0, 224.0, NEEDLE_SPEED, 224.0, 196.0]
	for i in range(angles_deg.size()):
		var d := aim.rotated(deg_to_rad(angles_deg[i]))
		spawn_bullet(global_position + d * (collision_radius + 6.0), d * speeds[i], "enemy_needle", 1)

	# Interlocking rotating keyhole gate ring
	_fire_orb_ring(8, ORB_SPEED)
	if _phase == 2:
		_fire_orb_ring(8, ORB_SPEED * 0.76, PI / 8.0)


func _execute_anvil_slam(player: Node2D) -> void:
	if AudioManager != null and AudioManager.has_method("play_shockwave"):
		AudioManager.play_shockwave()
	if VFXManager != null:
		if VFXManager.has_method("add_camera_shake"):
			VFXManager.add_camera_shake(0.42, Vector2.DOWN)
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, ANVIL_BLAST_RADIUS, Color(1.0, 0.26, 0.34), 0.28, 0.0, false)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.42, 0.20), 16, 155.0, Vector2.ZERO, 360.0)

	# Close-quarters shockwave punish inside clearly telegraphed 74px Anvil circle (1 HP)
	if player != null and is_instance_valid(player):
		if player.global_position.distance_to(global_position) <= ANVIL_BLAST_RADIUS:
			if player.has_method("take_damage"):
				player.call("take_damage", 1, global_position)

	# 8-way alternating cardinal / offset lance cross
	var base_ang := (PI / 8.0) if _anvil_diagonal else 0.0
	_anvil_diagonal = not _anvil_diagonal
	var spokes := 8 if _phase == 2 else 6
	for i in range(spokes):
		var ang := base_ang + float(i) * (TAU / float(spokes))
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * (collision_radius + 5.0), dir * 162.0, "enemy_orb", 1)

	if _count_living_bats() < MAX_ACTIVE_BATS:
		_summon_shadow_bats(2)


func _fire_orb_ring(count: int, speed: float, extra_offset: float = 0.0) -> void:
	_ring_angle_offset += 0.38
	for i in range(count):
		var ang := _ring_angle_offset + extra_offset + float(i) * (TAU / float(count))
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * (collision_radius + 5.0), dir * speed, "enemy_orb", 1)
	_hit_squash = Vector2(1.22, 0.82)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(1.0, 0.18, 0.49), 10, 120.0, Vector2.ZERO, 360.0)


func _count_living_bats() -> int:
	var alive := 0
	for i in range(_summoned_bats.size() - 1, -1, -1):
		if is_instance_valid(_summoned_bats[i]) and not _summoned_bats[i]._is_dead:
			alive += 1
		else:
			_summoned_bats.remove_at(i)
	return alive


func _summon_shadow_bats(count: int) -> void:
	var root := get_entities_root()
	if root == null:
		return
	var spawn_spots: Array[Vector2] = [
		Vector2(clampf(global_position.x - 68.0, 48.0, 312.0), clampf(global_position.y - 38.0, 82.0, 420.0)),
		Vector2(clampf(global_position.x + 68.0, 48.0, 312.0), clampf(global_position.y - 38.0, 82.0, 420.0)),
	]
	for i in range(count):
		if _count_living_bats() >= MAX_ACTIVE_BATS:
			break
		var bat := ShadowBat.new()
		bat.setup_context(_arena_ref, root, get_player(), wave_number)
		bat.global_position = spawn_spots[i % spawn_spots.size()]
		bat.weave_phase = float(i) * PI
		bat.xp_value = 4.0
		bat.shard_value = 1
		root.add_child(bat)
		_summoned_bats.append(bat)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(0.75, 0.42, 1.0), 12, 130.0, Vector2.ZERO, 360.0)


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	_emit_boss_hp(false)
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
					VFXManager.spawn_burst(bat.global_position, Color(0.85, 0.55, 1.0), 8, 110.0, Vector2.ZERO, 360.0)
				bat.queue_free()
	_summoned_bats.clear()


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Phase 2 smoldering Blood-Oath aura
	if _phase == 2:
		var ember_p := 0.5 + 0.5 * sin(_age * 9.0)
		canvas.draw_circle(Vector2.ZERO, collision_radius + 7.0 + ember_p * 3.0, Color(1.0, 0.18, 0.14, 0.14 + 0.08 * ember_p))

	# Radiant rear weak-spot aqua crystal halo (flashes double-bright while shield is embedded in masonry!)
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.82)
	var embed_boost := 1.45 if _state == BossState.WALL_EMBED_STAGGER else 1.0
	var pulse := 0.72 + 0.28 * sin(_age * (15.0 if _state == BossState.WALL_EMBED_STAGGER else 7.5))
	canvas.draw_circle(back_pos, 8.5 * pulse * embed_boost, Color(0.24, 0.98, 1.0, 0.38 * embed_boost))
	canvas.draw_circle(back_pos, 3.8 * embed_boost, Color(0.88, 1.0, 1.0, 0.96))

	if _state == BossState.COMBO_WINDUP or _state == BossState.COMBO_LUNGE:
		var dir := facing_dir.normalized()
		var is_finisher := (_phase == 2 and _combo_step == _combo_max)
		var reach := 125.0 if is_finisher else 78.0
		var col := Color(1.0, 0.92, 0.42, 0.92) if (_windup_locked and is_finisher) else (Color(1.0, 0.24, 0.38, 0.88) if _state == BossState.COMBO_WINDUP else Color(1.0, 0.62, 0.22, 0.62))
		var p1 := dir * (collision_radius + 6.0)
		var p2 := dir * (collision_radius + reach)
		canvas.draw_line(p1, p2, col, 3.6 if is_finisher else 2.8)
		canvas.draw_line(p2, p2 - dir.rotated(0.52) * 11.0, col, 2.6)
		canvas.draw_line(p2, p2 - dir.rotated(-0.52) * 11.0, col, 2.6)
	elif _state == BossState.CRESCENT_WINDUP:
		var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		var fang := facing_dir.angle()
		var arc_col := Color(1.0, 0.20, 0.44, 0.42 + 0.50 * prog)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 14.0 + prog * 8.0, fang - deg_to_rad(32.0), fang + deg_to_rad(32.0), 16, arc_col, 3.0)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 6.0 + (1.0 - prog) * 10.0, 0.0, TAU, 24, Color(1.0, 0.18, 0.49, 0.32 + 0.45 * prog), 1.8)
	elif _state == BossState.ANVIL_WINDUP:
		var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		var warn_col := Color(1.0, 0.24, 0.30, 0.30 + 0.55 * prog)
		canvas.draw_circle(Vector2.ZERO, ANVIL_BLAST_RADIUS * prog, Color(1.0, 0.16, 0.24, 0.10 + 0.14 * prog))
		canvas.draw_arc(Vector2.ZERO, ANVIL_BLAST_RADIUS, 0.0, TAU, 32, warn_col, 2.2)
		var spokes := 8 if _phase == 2 else 6
		var base_ang := (PI / 8.0) if _anvil_diagonal else 0.0
		for i in range(spokes):
			var d := Vector2.from_angle(base_ang + float(i) * (TAU / float(spokes)))
			canvas.draw_line(d * (collision_radius + 4.0), d * (collision_radius + 12.0 + 16.0 * prog), warn_col, 1.8)
