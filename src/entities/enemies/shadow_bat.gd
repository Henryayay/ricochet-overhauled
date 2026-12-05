class_name ShadowBat
extends BaseEnemy

var weave_phase: float = 0.0
var weave_amp: float = 54.0
var weave_freq: float = 3.4
var dive_dir: Vector2 = Vector2.DOWN
var _dive_timer: float = 0.0


func _configure_stats() -> void:
	enemy_id = "shadow_bat"
	display_name = "Shadow Bat"
	is_swarmer = true
	collision_radius = 10.0
	max_hp = 20.0 + float(wave_number) * 4.0
	move_speed = 88.0 + minf(float(wave_number) * 2.5, 28.0)
	xp_value = 9.0
	shard_value = 2
	contact_damage = 1
	knockback_resistance = 0.0
	death_burst_color = Color(0.76, 0.36, 0.96)


func _on_spawn_ready() -> void:
	if weave_phase == 0.0:
		weave_phase = randf() * TAU
	if dive_dir.length_squared() < 0.01:
		dive_dir = Vector2.DOWN


func _tick_ai(delta: float, player: Node2D) -> void:
	_dive_timer += delta
	var spd := get_effective_speed()

	# Start by weaving downward in V-formation; gently steer toward player after 1.1s or in lower arena
	var target_dir := dive_dir
	if player != null and (_dive_timer > 1.1 or global_position.y > 420.0):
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
