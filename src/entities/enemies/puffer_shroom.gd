class_name PufferShroom
extends BaseEnemy

const DEATH_ORB_SPEED := 105.0

var _drift_dir: Vector2 = Vector2.RIGHT


func _configure_stats() -> void:
	enemy_id = "puffer_shroom"
	display_name = "Spiky Puffer-Shroom"
	is_spiked = true
	collision_radius = 12.0
	max_hp = 50.0 + float(wave_number) * 14.0
	move_speed = 52.0 + minf(float(wave_number) * 1.5, 18.0)
	xp_value = 17.0
	shard_value = 5
	contact_damage = 1
	knockback_resistance = 0.35
	death_burst_color = Color(1.0, 0.24, 0.34)


func _on_spawn_ready() -> void:
	var ang := randf_range(0.25, 0.9) * (1.0 if randf() > 0.5 else -1.0)
	if randf() > 0.5:
		ang += PI
	_drift_dir = Vector2.from_angle(ang).normalized()


func _tick_ai(delta: float, player: Node2D) -> void:
	var spd := get_effective_speed()

	# Bounce patrol across lanes with subtle drift toward player's band
	if global_position.x <= ARENA_MIN.x + 18.0 and _drift_dir.x < 0.0:
		_drift_dir.x = absf(_drift_dir.x)
	elif global_position.x >= ARENA_MAX.x - 18.0 and _drift_dir.x > 0.0:
		_drift_dir.x = -absf(_drift_dir.x)
	if global_position.y <= ARENA_MIN.y + 24.0 and _drift_dir.y < 0.0:
		_drift_dir.y = absf(_drift_dir.y)
	elif global_position.y >= ARENA_MAX.y - 28.0 and _drift_dir.y > 0.0:
		_drift_dir.y = -absf(_drift_dir.y)

	if player != null:
		var to_p := (player.global_position - global_position).normalized()
		if to_p.length_squared() > 0.01:
			_drift_dir = _drift_dir.lerp(to_p, clampf(delta * 0.35, 0.0, 1.0)).normalized()

	velocity = _drift_dir * spd
	facing_dir = _drift_dir


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	# Explodes into 4 slow radial magenta bullets on death!
	var base_ang := randf() * (PI * 0.5)
	for i in range(4):
		var ang := base_ang + float(i) * (PI * 0.5)
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * 8.0, dir * DEATH_ORB_SPEED, "enemy_orb", 1)
	if VFXManager != null and VFXManager.has_method("spawn_shockwave_ring"):
		VFXManager.spawn_shockwave_ring(global_position, 44.0, Color(1.0, 0.22, 0.42), 0.24, 0.0, false)


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Pulsing crimson spike warning aura: unmistakable "DO NOT RAM!" silhouette
	var pulse := 0.5 + 0.5 * sin(_age * 7.5)
	var aura_r := collision_radius + 4.0 + pulse * 3.0
	canvas.draw_circle(Vector2.ZERO, aura_r, Color(1.0, 0.16, 0.26, 0.14 + 0.1 * pulse))
	canvas.draw_arc(Vector2.ZERO, aura_r, 0.0, TAU, 18, Color(1.0, 0.22, 0.32, 0.55 + 0.35 * pulse), 1.5)

	# 8 tiny radial warning thorn ticks
	for i in range(8):
		var ang := float(i) * (TAU / 8.0) + _age * 0.65
		var p1 := Vector2.from_angle(ang) * (collision_radius + 1.0)
		var p2 := Vector2.from_angle(ang) * (collision_radius + 5.0 + pulse * 2.0)
		canvas.draw_line(p1, p2, Color(1.0, 0.32, 0.42, 0.8), 1.4)
