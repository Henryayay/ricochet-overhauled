class_name RoyalSlimeMiniboss
extends BaseEnemy

enum BossState { MARCH, LUNGE_WINDUP, LUNGE, RING_CHARGE, SUMMON_CHARGE, RECOVER }

const TURN_SPEED_RAD := 0.88
const LUNGE_SPEED := 220.0
const ORB_SPEED := 118.0
const MAX_ACTIVE_BATS := 4

var _state: BossState = BossState.MARCH
var _state_timer: float = 1.6
var _attack_index: int = 0
var _ring_angle_offset: float = 0.0
var _summoned_bats: Array[BaseEnemy] = []


func _configure_stats() -> void:
	enemy_id = "royal_slime"
	display_name = "DREAD IRONLORD"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.65
	rotate_sprite_to_facing = true
	collision_radius = 28.0
	var endless_extra := float(maxi(0, wave_number - 5)) * 125.0
	max_hp = 720.0 + endless_extra
	move_speed = 42.0
	xp_value = 105.0
	shard_value = 20
	contact_damage = 1
	knockback_resistance = 0.82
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
	_state = BossState.MARCH
	_state_timer = 1.8
	_emit_boss_hp(true)
	if VFXManager != null and VFXManager.has_method("spawn_shockwave_ring"):
		VFXManager.spawn_shockwave_ring(global_position, 90.0, Color(1.0, 0.84, 0.28), 0.38, 0.0, false)


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)


func _tick_ai(delta: float, player: Node2D) -> void:
	set_attack_anim(_state == BossState.LUNGE_WINDUP or _state == BossState.LUNGE or _state == BossState.RING_CHARGE or _state == BossState.SUMMON_CHARGE)
	var spd := get_effective_speed()
	var turn_rate := TURN_SPEED_RAD * (1.0 - (chill_slow_ratio * 0.55 if chill_timer > 0.0 else 0.0))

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

		BossState.LUNGE_WINDUP:
			# Turn-locked heavy lunge telegraph -> huge bank opportunity!
			velocity = -facing_dir * 22.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = BossState.LUNGE
				_state_timer = 0.85
				_hit_squash = Vector2(1.26, 0.78)

		BossState.LUNGE:
			var lunge_spd := LUNGE_SPEED * (1.0 - (chill_slow_ratio * 0.35 if chill_timer > 0.0 else 0.0))
			velocity = facing_dir * lunge_spd
			_state_timer -= delta
			var hit_wall := is_hit_wall()
			if _state_timer <= 0.0 or hit_wall:
				if hit_wall:
					_fire_orb_ring(6, ORB_SPEED)
					if VFXManager != null:
						if VFXManager.has_method("add_camera_shake"):
							VFXManager.add_camera_shake(0.32, facing_dir)
						if VFXManager.has_method("spawn_shockwave_ring"):
							VFXManager.spawn_shockwave_ring(global_position, 68.0, Color(1.0, 0.25, 0.52), 0.26, 0.0, false)
				_state = BossState.RECOVER
				_state_timer = 0.75 * get_depth_cadence_multiplier()

		BossState.RING_CHARGE:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_fire_orb_ring(6, ORB_SPEED)
				if hp <= max_hp * 0.5:
					# Enraged second staggered ring below 50% HP
					_fire_orb_ring(6, ORB_SPEED * 0.78, PI / 6.0)
				_state = BossState.RECOVER
				_state_timer = 0.7 * get_depth_cadence_multiplier()

		BossState.SUMMON_CHARGE:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_summon_shadow_bats(2)
				_state = BossState.RECOVER
				_state_timer = 0.65 * get_depth_cadence_multiplier()

		BossState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = BossState.MARCH
				_state_timer = (1.55 if hp > max_hp * 0.5 else 1.2) * get_depth_cadence_multiplier()


func _pick_next_attack(player: Node2D) -> void:
	# Clean rotation: Heavy Lunge -> 6-Orb Ring -> Summon 2 Bats
	var choice := _attack_index % 3
	_attack_index += 1

	match choice:
		0:
			if player != null:
				var to_p := player.global_position - global_position
				if to_p.length_squared() > 1.0:
					facing_dir = facing_dir.lerp(to_p.normalized(), 0.55).normalized()
			_state = BossState.LUNGE_WINDUP
			_state_timer = 0.55
		1:
			_state = BossState.RING_CHARGE
			_state_timer = 0.48
		_:
			if _count_living_bats() < MAX_ACTIVE_BATS:
				_state = BossState.SUMMON_CHARGE
				_state_timer = 0.5
			else:
				_state = BossState.RING_CHARGE
				_state_timer = 0.45


func _fire_orb_ring(count: int, speed: float, extra_offset: float = 0.0) -> void:
	_ring_angle_offset += 0.35
	for i in range(count):
		var ang := _ring_angle_offset + extra_offset + float(i) * (TAU / float(count))
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * (collision_radius + 5.0), dir * speed, "enemy_orb", 1)
	_hit_squash = Vector2(1.2, 0.84)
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
		Vector2(clampf(global_position.x - 64.0, 48.0, 312.0), clampf(global_position.y - 36.0, 82.0, 420.0)),
		Vector2(clampf(global_position.x + 64.0, 48.0, 312.0), clampf(global_position.y - 36.0, 82.0, 420.0)),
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
	# Clear boss bullets & pop summoned escorts for a super satisfying mini-boss takedown!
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
	# Radiant rear weak-spot aqua crystal halo
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.82)
	var pulse := 0.72 + 0.28 * sin(_age * 7.5)
	canvas.draw_circle(back_pos, 8.0 * pulse, Color(0.24, 0.98, 1.0, 0.35))
	canvas.draw_circle(back_pos, 3.6, Color(0.85, 1.0, 1.0, 0.92))

	if _state == BossState.LUNGE_WINDUP or _state == BossState.LUNGE:
		var dir := facing_dir.normalized()
		var col := Color(1.0, 0.26, 0.4, 0.85) if _state == BossState.LUNGE_WINDUP else Color(1.0, 0.65, 0.25, 0.6)
		var p1 := dir * (collision_radius + 6.0)
		var p2 := dir * (collision_radius + 54.0)
		canvas.draw_line(p1, p2, col, 3.0)
		canvas.draw_line(p2, p2 - dir.rotated(0.5) * 9.0, col, 2.5)
		canvas.draw_line(p2, p2 - dir.rotated(-0.5) * 9.0, col, 2.5)
	elif _state == BossState.RING_CHARGE:
		var t := clampf(1.0 - (_state_timer / 0.48), 0.0, 1.0)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 6.0 + (1.0 - t) * 14.0, 0.0, TAU, 24, Color(1.0, 0.18, 0.49, 0.4 + 0.55 * t), 2.5)
	elif _state == BossState.SUMMON_CHARGE:
		var t := clampf(1.0 - (_state_timer / 0.5), 0.0, 1.0)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 8.0 + t * 12.0, 0.0, TAU, 24, Color(0.75, 0.42, 1.0, 0.85 * (1.0 - t * 0.3)), 2.2)
