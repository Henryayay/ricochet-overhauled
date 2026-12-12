class_name BasaltSnapperMiniboss
extends BaseEnemy

enum TurtleState {
	PROWL,
	BREATH_WINDUP,
	SLAM_LEAP,
	SPIN_WINDUP,
	SHELL_SPIN,
	STAGGER_EXPOSED,
	RECOVER,
}

const ORB_SPEED := 134.0
const SPIN_SPEED := 295.0
const MAX_CRANES := 4

var _phase: int = 1
var _state: TurtleState = TurtleState.PROWL
var _state_timer: float = 1.2
var _state_duration: float = 1.2
var _pattern_idx: int = 0
var _spin_dir: Vector2 = Vector2.DOWN
var _spin_shot_accum: float = 0.0
var _summoned_cranes: Array[BaseEnemy] = []


func _configure_stats() -> void:
	enemy_id = "basalt_snapper"
	display_name = "XUANWU, BASALT TORTOISE"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.58
	boss_posture_max = 5.6
	rotate_sprite_to_facing = true
	collision_radius = 29.0
	var endless_extra := float(maxi(0, wave_number - 5)) * 200.0
	max_hp = 1280.0 + endless_extra
	move_speed = 46.0
	xp_value = 125.0
	shard_value = 24
	contact_damage = 1
	knockback_resistance = 0.88
	rear_crit_multiplier = 2.05
	guaranteed_fusion_core = true
	guaranteed_grimoires = 1
	drop_heal_chance = 1.0
	death_burst_color = Color(0.24, 0.90, 0.82)


func _on_spawn_ready() -> void:
	var p := get_player()
	if p != null:
		var d := p.global_position - global_position
		if d.length_squared() > 1.0:
			facing_dir = d.normalized()
	_phase = 1
	_enter_state(TurtleState.PROWL, 1.25)
	_emit_boss_hp(true)
	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(0.92)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("XUANWU, BASALT TORTOISE", "Ancient Pagoda Guardian of Yunshui", Color(0.28, 0.94, 0.88))


func _enter_state(st: TurtleState, dur: float) -> void:
	_state = st
	_state_duration = maxf(dur, 0.05)
	_state_timer = _state_duration


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)
	if _phase == 1 and hp <= max_hp * 0.55 and hp > 0.0:
		_phase = 2
		display_name = "XUANWU • SHELL TYPHOON"
		move_speed = 54.0
		boss_posture_damage = 0.0
		_emit_boss_hp(true)
		_summon_cranes(2)
		if AudioManager != null and AudioManager.has_method("play_boss_roar"):
			AudioManager.play_boss_roar(0.75)
		if VFXManager != null:
			VFXManager.spawn_shockwave_ring(global_position, 140.0, Color(0.24, 0.96, 0.92), 0.36, 0.0, false)


func _tick_ai(delta: float, player: Node2D) -> void:
	_state_timer -= delta
	var spd := get_effective_speed()
	var cadence := get_depth_cadence_multiplier()
	var bspd := ORB_SPEED * get_depth_bullet_speed_multiplier()
	set_attack_anim(_state != TurtleState.PROWL and _state != TurtleState.STAGGER_EXPOSED)

	match _state:
		TurtleState.PROWL:
			if player != null:
				var to_p := player.global_position - global_position
				if to_p.length() > 1.0:
					rotate_facing_toward(to_p.normalized(), 1.15, delta)
			velocity = facing_dir * spd
			if _state_timer <= 0.0:
				_pattern_idx = (_pattern_idx + 1) % 3
				if _pattern_idx == 0:
					_enter_state(TurtleState.BREATH_WINDUP, 0.90 * cadence)
				elif _pattern_idx == 1 and _phase >= 2:
					_enter_state(TurtleState.SPIN_WINDUP, 0.72 * cadence)
				else:
					_enter_state(TurtleState.SLAM_LEAP, 0.85 * cadence)

		TurtleState.BREATH_WINDUP:
			velocity = -facing_dir * 12.0
			if _state_timer <= 0.0:
				var base := facing_dir.normalized()
				for deg in [-28.0, -14.0, 0.0, 14.0, 28.0]:
					var d := base.rotated(deg_to_rad(deg))
					spawn_bullet(global_position + d * (collision_radius + 4.0), d * (bspd * 1.18), "enemy_orb", 1)
				_enter_state(TurtleState.RECOVER, 0.85 * cadence)

		TurtleState.SLAM_LEAP:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				for i in range(8):
					var d := Vector2.from_angle(float(i) * (TAU / 8.0))
					spawn_bullet(global_position + d * (collision_radius + 4.0), d * bspd, "enemy_orb", 1)
				if _arena_ref != null and _arena_ref.has_method("spawn_temp_bumper"):
					var off := Vector2(-68.0, 0.0) if (_pattern_idx % 2 == 0) else Vector2(68.0, 0.0)
					_arena_ref.call("spawn_temp_bumper", global_position + off, 12.0)
				_summon_cranes(1)
				VFXManager.spawn_shockwave_ring(global_position, 82.0, Color(0.28, 0.94, 0.90), 0.28, 0.0, false)
				_enter_state(TurtleState.RECOVER, 0.95 * cadence)

		TurtleState.SPIN_WINDUP:
			velocity = Vector2.ZERO
			if player != null:
				_spin_dir = (player.global_position - global_position).normalized()
			if _state_timer <= 0.0:
				_spin_shot_accum = 0.0
				_enter_state(TurtleState.SHELL_SPIN, 2.45)

		TurtleState.SHELL_SPIN:
			velocity = _spin_dir * SPIN_SPEED
			if is_hit_wall():
				_spin_dir = _spin_dir.bounce(get_last_slide_collision().get_normal() if get_slide_collision_count() > 0 else -_spin_dir).normalized()
				velocity = _spin_dir * SPIN_SPEED
			facing_dir = facing_dir.rotated(8.5 * delta).normalized()
			_spin_shot_accum += delta
			if _spin_shot_accum >= 0.42 * cadence:
				_spin_shot_accum = 0.0
				for ang in [0.0, PI]:
					var d := facing_dir.rotated(ang)
					spawn_bullet(global_position + d * (collision_radius + 4.0), d * bspd, "enemy_orb", 1)
			if _state_timer <= 0.0:
				shield_cracked_timer = 1.45
				_force_overheat_crit = true
				_enter_state(TurtleState.STAGGER_EXPOSED, 1.45)

		TurtleState.STAGGER_EXPOSED:
			velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
			if _state_timer <= 0.0:
				_force_overheat_crit = false
				_enter_state(TurtleState.PROWL, 1.0)

		TurtleState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 160.0 * delta)
			if _state_timer <= 0.0:
				_enter_state(TurtleState.PROWL, 1.1)


func _summon_cranes(count: int) -> void:
	var root := get_entities_root()
	if root == null:
		return
	for i in range(_summoned_cranes.size() - 1, -1, -1):
		if not is_instance_valid(_summoned_cranes[i]) or _summoned_cranes[i]._is_dead:
			_summoned_cranes.remove_at(i)
	for i in range(count):
		if _summoned_cranes.size() >= MAX_CRANES:
			break
		var crane := JadeCrane.new()
		crane.setup_context(_arena_ref, root, get_player(), wave_number)
		crane.global_position = global_position + Vector2((-52.0 if i % 2 == 0 else 52.0), -28.0)
		root.add_child(crane)
		_summoned_cranes.append(crane)


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	_emit_boss_hp(false)
	if _arena_ref != null and _arena_ref.has_method("clear_temp_bumpers"):
		_arena_ref.call("clear_temp_bumpers")
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			b.queue_free()
	for c in _summoned_cranes:
		if is_instance_valid(c) and not c._is_dead:
			c.queue_free()
	_summoned_cranes.clear()


func _draw_custom_overlay(canvas: Node2D) -> void:
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.85)
	var pulse := 0.72 + 0.28 * sin(_age * 10.0)
	canvas.draw_circle(back_pos, 9.0 * pulse, Color(0.24, 0.98, 1.0, 0.42))
	canvas.draw_circle(back_pos, 4.0, Color(0.90, 1.0, 1.0, 0.96))
	if _state == TurtleState.BREATH_WINDUP:
		var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		for deg in [-28.0, 0.0, 28.0]:
			var d := facing_dir.rotated(deg_to_rad(deg))
			canvas.draw_line(d * 20.0, d * (80.0 + 70.0 * prog), Color(0.28, 0.96, 0.88, 0.68), 2.2)
	elif _state == TurtleState.STAGGER_EXPOSED:
		canvas.draw_arc(Vector2.ZERO, collision_radius + 8.0, 0.0, TAU, 28, Color(1.0, 0.88, 0.30, 0.92), 2.6)
