class_name LanternEye
extends BaseEnemy

enum SniperState { REPOSITION, AIMING, COOLDOWN }

const AIM_DURATION := 1.2
const AIM_LOCK_WINDOW := 0.35
const NEEDLE_SPEED := 320.0

var _state: SniperState = SniperState.REPOSITION
var _state_timer: float = 0.0
var _anchor_pos: Vector2 = Vector2(58.0, 96.0)
var _aim_dir: Vector2 = Vector2.DOWN
var _aim_locked: bool = false


func _configure_stats() -> void:
	enemy_id = "lantern_eye"
	display_name = "Cyclops Lantern-Eye"
	collision_radius = 11.0
	max_hp = 45.0 + float(wave_number) * 12.0
	move_speed = 76.0
	xp_value = 14.0
	shard_value = 2
	contact_damage = 1
	knockback_resistance = 0.25
	death_burst_color = Color(1.0, 0.26, 0.56)


func _on_spawn_ready() -> void:
	_pick_flank_anchor()
	_state = SniperState.REPOSITION
	_state_timer = randf_range(0.6, 1.3)


func _pick_flank_anchor() -> void:
	var corners: Array[Vector2] = [
		Vector2(56.0, 92.0),
		Vector2(304.0, 92.0),
		Vector2(54.0, 210.0),
		Vector2(306.0, 210.0),
		Vector2(180.0, 88.0),
		Vector2(56.0, 340.0),
		Vector2(304.0, 340.0),
	]
	var player := get_player()
	var best: Vector2 = corners[randi() % corners.size()]
	if player != null:
		# Prefer an upper corner/flank that has breathing room from the player
		var candidates: Array[Vector2] = []
		for c in corners:
			if c.distance_to(player.global_position) >= 135.0:
				candidates.append(c)
		if not candidates.is_empty():
			best = candidates[randi() % candidates.size()]
	_anchor_pos = best + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))


func _tick_ai(delta: float, player: Node2D) -> void:
	set_attack_anim(_state == SniperState.AIMING)
	var spd := get_effective_speed()

	match _state:
		SniperState.REPOSITION:
			var to_anchor := _anchor_pos - global_position
			if to_anchor.length() > 10.0:
				velocity = to_anchor.normalized() * spd
			else:
				velocity = Vector2(0.0, sin(_age * 3.5) * 14.0)
				_state_timer -= delta
				if _state_timer <= 0.0 and player != null:
					_state = SniperState.AIMING
					_state_timer = maxf(0.78, AIM_DURATION * get_depth_cadence_multiplier())
					_aim_locked = false
					var to_p := player.global_position - global_position
					if to_p.length_squared() > 1.0:
						_aim_dir = to_p.normalized()

		SniperState.AIMING:
			# Subtle hover while charging red telegraph laser
			velocity = Vector2(0.0, sin(_age * 5.0) * 10.0)
			_state_timer -= delta
			if _state_timer > AIM_LOCK_WINDOW:
				# Smoothly track player until final 0.35s lock-on window
				if player != null:
					var to_p := (player.global_position - global_position).normalized()
					if to_p.length_squared() > 0.01:
						_aim_dir = _aim_dir.lerp(to_p, clampf(delta * 8.0, 0.0, 1.0)).normalized()
			else:
				_aim_locked = true

			facing_dir = _aim_dir
			if _state_timer <= 0.0:
				_fire_needle()
				_state = SniperState.COOLDOWN
				_state_timer = randf_range(1.1, 1.7) * get_depth_cadence_multiplier()
				_pick_flank_anchor()

		SniperState.COOLDOWN:
			var to_anchor := _anchor_pos - global_position
			velocity = to_anchor.normalized() * (spd * 0.72) if to_anchor.length() > 12.0 else Vector2.ZERO
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = SniperState.REPOSITION
				_state_timer = randf_range(0.35, 0.75) * get_depth_cadence_multiplier()


func _fire_needle() -> void:
	var dir := _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else Vector2.DOWN
	spawn_bullet(global_position + dir * (collision_radius + 5.0), dir * NEEDLE_SPEED, "enemy_needle", 1)
	_hit_squash = Vector2(0.82, 1.24)
	_knockback_vel -= dir * 42.0
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position + dir * 10.0, Color(1.0, 0.23, 0.28), 6, 120.0, dir, 40.0)


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Subtle warm flickering torch-ember halo so Brazier Watcher pops in dark crypt corners
	var flicker := clampf(0.5 + 0.35 * sin(_age * 7.5) + 0.15 * sin(_age * 19.0), 0.0, 1.0)
	var outer_r := collision_radius + 7.5 + flicker * 2.2
	var inner_r := collision_radius + 3.0 + flicker * 1.4
	canvas.draw_circle(Vector2.ZERO, outer_r, Color(1.0, 0.32, 0.14, 0.10 + 0.04 * flicker))
	canvas.draw_circle(Vector2.ZERO, inner_r, Color(1.0, 0.54, 0.20, 0.12 + 0.04 * flicker))

	if _state != SniperState.AIMING:
		return

	var dir := _aim_dir.normalized()
	var laser_len := 640.0
	var start_p := dir * (collision_radius + 3.0)
	var end_p := dir * laser_len

	if _aim_locked:
		# Final 0.35s locked-in warning: crisp flashing bright crimson-white laser!
		var flash := 0.55 + 0.45 * sin(_age * 42.0)
		canvas.draw_line(start_p, end_p, Color(1.0, 0.16, 0.32, 0.45 + 0.45 * flash), 3.2)
		canvas.draw_line(start_p, end_p, Color(1.0, 0.92, 0.95, 0.85 * flash), 1.1)
		canvas.draw_circle(start_p, 4.2, Color(1.0, 0.92, 0.95, 0.95))
	else:
		# Tracking phase: crisp thin red telegraph line
		var aim_dur := maxf(0.78, AIM_DURATION * get_depth_cadence_multiplier())
		var progress := 1.0 - clampf(_state_timer / aim_dur, 0.0, 1.0)
		canvas.draw_line(start_p, end_p, Color(1.0, 0.2, 0.34, 0.35 + 0.38 * progress), 1.35)
		canvas.draw_circle(start_p, 2.5 + 1.5 * progress, Color(1.0, 0.22, 0.4, 0.7))
