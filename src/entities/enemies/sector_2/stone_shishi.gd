class_name StoneShishi
extends BaseEnemy

enum ShishiState { PATROL, ROAR_WINDUP, PILLAR_CHARGE, RECOVER }

const TURN_SPEED := 0.92
const WINDUP_DUR := 0.52
const CHARGE_DUR := 0.72

var _state: ShishiState = ShishiState.PATROL
var _state_timer: float = 0.0
var _charge_cd: float = 2.0


func _configure_stats() -> void:
	enemy_id = "stone_shishi"
	display_name = "Stone Shishi"
	has_front_shield = true
	shield_arc_dot = 0.35
	rotate_sprite_to_facing = false
	collision_radius = 15.0
	max_hp = 72.0 + float(wave_number) * 21.0
	move_speed = 40.0 + minf(float(wave_number) * 1.1, 14.0)
	xp_value = 21.0
	shard_value = 6
	contact_damage = 1
	knockback_resistance = 0.48
	rear_crit_multiplier = 1.80
	death_burst_color = Color(0.30, 0.92, 0.88)


func _on_spawn_ready() -> void:
	_charge_cd = randf_range(1.4, 2.5)
	var p := get_player()
	if p != null:
		var to_p := p.global_position - global_position
		if to_p.length_squared() > 1.0:
			facing_dir = to_p.normalized()


func _tick_ai(delta: float, player: Node2D) -> void:
	set_attack_anim(_state == ShishiState.ROAR_WINDUP or _state == ShishiState.PILLAR_CHARGE)
	var spd := get_effective_speed()
	var turn_rate := TURN_SPEED * (1.0 - (chill_slow_ratio * 0.65 if chill_timer > 0.0 else 0.0))

	match _state:
		ShishiState.PATROL:
			_charge_cd -= delta
			if player != null:
				var to_p := player.global_position - global_position
				var dist := to_p.length()
				if dist > 1.0:
					rotate_facing_toward(to_p / dist, turn_rate, delta)
				velocity = facing_dir * spd
				if _charge_cd <= 0.0 and dist < 185.0 and dist > 42.0 and facing_dir.dot(to_p.normalized()) > 0.76:
					_state = ShishiState.ROAR_WINDUP
					_state_timer = WINDUP_DUR
					velocity = Vector2.ZERO
			else:
				velocity = facing_dir * spd * 0.4
		ShishiState.ROAR_WINDUP:
			velocity = -facing_dir * 16.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = ShishiState.PILLAR_CHARGE
				_state_timer = CHARGE_DUR
				_hit_squash = Vector2(1.24, 0.80)
		ShishiState.PILLAR_CHARGE:
			velocity = facing_dir * (spd * 3.15)
			_state_timer -= delta
			if _state_timer <= 0.0 or is_hit_wall():
				if is_hit_wall():
					_hit_squash = Vector2(0.75, 1.32)
					for side in [-0.35, 0.35]:
						var sd := (-facing_dir).rotated(side)
						spawn_bullet(global_position + sd * 14.0, sd * (120.0 * get_depth_bullet_speed_multiplier()), "enemy_orb", 1)
				_state = ShishiState.RECOVER
				_state_timer = 0.95
				_charge_cd = 2.6 * get_depth_cadence_multiplier()
				velocity = Vector2.ZERO
		ShishiState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 180.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = ShishiState.PATROL


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Glowing cyan weak-spot talisman on -X tail when shield is up
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.82)
	var pulse := 0.72 + 0.28 * sin(_age * 7.5)
	canvas.draw_circle(back_pos, 5.5 * pulse, Color(0.24, 0.96, 1.0, 0.38))
	canvas.draw_circle(back_pos, 2.5, Color(0.88, 1.0, 1.0, 0.95))
	if _state == ShishiState.ROAR_WINDUP:
		var prog := 1.0 - clampf(_state_timer / WINDUP_DUR, 0.0, 1.0)
		canvas.draw_line(facing_dir * 14.0, facing_dir * (48.0 + 70.0 * prog), Color(1.0, 0.36, 0.42, 0.75), 2.4)
