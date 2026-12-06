class_name ShadowBat
extends BaseEnemy

var weave_phase: float = 0.0
var weave_amp: float = 54.0
var weave_freq: float = 3.4
var dive_dir: Vector2 = Vector2.DOWN
var is_gilded: bool = false
var escape_timer: float = -1.0
var _dive_timer: float = 0.0


func _configure_stats() -> void:
	enemy_id = "shadow_bat"
	display_name = "Gilded Bat" if is_gilded else "Shadow Bat"
	is_swarmer = true
	collision_radius = 10.0
	max_hp = 20.0 + float(wave_number) * 4.0
	move_speed = (108.0 if is_gilded else 88.0) + minf(float(wave_number) * 2.5, 28.0)
	xp_value = 7.5
	shard_value = 5 if is_gilded else 1
	contact_damage = 1
	knockback_resistance = 0.0
	death_burst_color = Color(1.0, 0.84, 0.24) if is_gilded else Color(0.76, 0.36, 0.96)


func _on_spawn_ready() -> void:
	if weave_phase == 0.0:
		weave_phase = randf() * TAU
	if dive_dir.length_squared() < 0.01:
		dive_dir = Vector2.DOWN
	if is_gilded:
		modulate = Color(1.35, 1.15, 0.45, 1.0)


func _tick_ai(delta: float, player: Node2D) -> void:
	_dive_timer += delta
	var spd := get_effective_speed()

	if is_gilded and escape_timer > 0.0:
		escape_timer -= delta
		if escape_timer <= 0.0:
			_is_dead = true
			remove_from_group("enemies")
			if VFXManager != null and VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, Color(1.0, 0.86, 0.30), 10, 130.0, Vector2.ZERO, 360.0)
			queue_free()
			return

	# Start by weaving downward in V-formation; gilded bats flee laterally/away while normal bats steer toward player
	var target_dir := dive_dir
	if is_gilded and player != null:
		var away := (global_position - player.global_position).normalized()
		if away.length_squared() > 0.01:
			target_dir = dive_dir.lerp(away, clampf(delta * 1.4, 0.0, 1.0)).normalized()
			dive_dir = target_dir
	elif player != null and (_dive_timer > 1.1 or global_position.y > 420.0):
		var to_player := (player.global_position - global_position).normalized()
		if to_player.length_squared() > 0.01:
			target_dir = dive_dir.lerp(to_player, clampf(delta * 2.4, 0.0, 1.0)).normalized()
			dive_dir = target_dir

	# Bounce cleanly off arena walls if pushed into an edge
	if global_position.x <= ARENA_MIN.x + 12.0 and dive_dir.x < 0.0:
		dive_dir.x = absf(dive_dir.x)
	elif global_position.x >= ARENA_MAX.x - 12.0 and dive_dir.x > 0.0:
		dive_dir.x = -absf(dive_dir.x)
	if global_position.y >= ARENA_MAX.y - 26.0 and dive_dir.y > 0.0:
		dive_dir.y = -absf(dive_dir.y) * 0.8
	elif global_position.y <= ARENA_MIN.y + 18.0 and dive_dir.y < 0.0:
		dive_dir.y = absf(dive_dir.y)

	var perp := Vector2(-target_dir.y, target_dir.x)
	var weave_vel := perp * cos(_age * weave_freq + weave_phase) * weave_amp
	velocity = target_dir * spd + weave_vel
	if velocity.length_squared() > 1.0:
		facing_dir = velocity.normalized()
