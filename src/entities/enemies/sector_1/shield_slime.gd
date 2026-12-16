class_name ShieldSlime
extends BaseEnemy

enum SlimeState { MARCH, WINDUP, LUNGE, RECOVER }

const TURN_SPEED_RAD := 0.85
const LUNGE_COOLDOWN := 3.3
const WINDUP_DURATION := 0.45
const LUNGE_DURATION := 0.65
const RECOVER_DURATION := 0.90

var _state: SlimeState = SlimeState.MARCH
var _state_timer: float = 0.0
var _lunge_cd: float = 2.0


func _configure_stats() -> void:
	enemy_id = "shield_slime"
	display_name = "Ironclad Vanguard"
	has_front_shield = true
	shield_arc_dot = 0.65
	rotate_sprite_to_facing = false
	collision_radius = 14.0
	max_hp = 44.0 + float(wave_number) * 14.0
	move_speed = 40.0 + minf(float(wave_number) * 1.2, 14.0)
	xp_value = 17.0
	shard_value = 3
	contact_damage = 1
	knockback_resistance = 0.35
	rear_crit_multiplier = 1.65
	death_burst_color = Color(0.84, 0.24, 0.20)


func _on_spawn_ready() -> void:
	_lunge_cd = randf_range(1.6, 2.8)
	var p := get_player()
	if p != null:
		var to_p := p.global_position - global_position
		if to_p.length_squared() > 1.0:
			facing_dir = to_p.normalized()


func _tick_ai(delta: float, player: Node2D) -> void:
	set_attack_anim(_state == SlimeState.WINDUP or _state == SlimeState.LUNGE)
	var spd := get_effective_speed()
	var turn_rate := TURN_SPEED_RAD * (1.0 - (chill_slow_ratio * 0.65 if chill_timer > 0.0 else 0.0))

	match _state:
		SlimeState.MARCH:
			_lunge_cd -= delta
			if player != null:
				var to_p := player.global_position - global_position
				var dist := to_p.length()
				if dist > 1.0:
					rotate_facing_toward(to_p / dist, turn_rate, delta)
				velocity = facing_dir * spd
				if _lunge_cd <= 0.0 and dist < 175.0 and dist > 38.0:
					var align_dot := facing_dir.dot(to_p.normalized())
					if align_dot > 0.72:
						_state = SlimeState.WINDUP
						_state_timer = WINDUP_DURATION
						velocity = Vector2.ZERO
			else:
				velocity = facing_dir * spd * 0.4

		SlimeState.WINDUP:
			# Turn-locks on windup start so player can clearly read the bank window!
			velocity = -facing_dir * 18.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = SlimeState.LUNGE
				_state_timer = LUNGE_DURATION
				_hit_squash = Vector2(1.22, 0.82)

		SlimeState.LUNGE:
			# Committed straight 0.7s lunge with ZERO turning -> huge fair flank/bank angle!
			var lunge_spd := spd * 2.85
			velocity = facing_dir * lunge_spd
			_state_timer -= delta
			if _state_timer <= 0.0 or is_hit_wall():
				_state = SlimeState.RECOVER
				_state_timer = RECOVER_DURATION
				_lunge_cd = LUNGE_COOLDOWN + randf_range(-0.35, 0.45)

		SlimeState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 280.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = SlimeState.MARCH


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Crisp extra glow on the rear cyan weak-spot crystal
	var back_pos := -facing_dir.normalized() * (collision_radius * 0.86)
	var pulse := 0.72 + 0.28 * sin(_age * 6.5)
	canvas.draw_circle(back_pos, 5.5 * pulse, Color(0.24, 0.96, 1.0, 0.32))
	canvas.draw_circle(back_pos, 2.5, Color(0.82, 1.0, 1.0, 0.88))

	# Telegraph arrow during turn-lock windup / lunge
	if _state == SlimeState.WINDUP or _state == SlimeState.LUNGE:
		var dir := facing_dir.normalized()
		var col := Color(1.0, 0.32, 0.45, 0.78) if _state == SlimeState.WINDUP else Color(1.0, 0.55, 0.28, 0.55)
		var p1 := dir * (collision_radius + 5.0)
		var p2 := dir * (collision_radius + 26.0)
		canvas.draw_line(p1, p2, col, 2.0)
		var left_wing := p2 - dir.rotated(0.55) * 6.0
		var right_wing := p2 - dir.rotated(-0.55) * 6.0
		canvas.draw_line(p2, left_wing, col, 2.0)
		canvas.draw_line(p2, right_wing, col, 2.0)
