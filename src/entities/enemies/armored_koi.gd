class_name ArmoredKoi
extends BaseEnemy

var _swim_phase: float = 0.0
var _waypoint: Vector2 = Vector2(180.0, 280.0)


func _configure_stats() -> void:
	enemy_id = "armored_koi"
	display_name = "Armored Koi"
	is_spiked = true
	rotate_sprite_to_facing = true
	collision_radius = 12.0
	max_hp = 36.0 + float(wave_number) * 8.0
	move_speed = 64.0
	xp_value = 16.0
	shard_value = 4
	contact_damage = 1
	knockback_resistance = 0.25
	death_burst_color = Color(0.95, 0.42, 0.24)


func _on_spawn_ready() -> void:
	_swim_phase = randf() * TAU
	_pick_aqueduct_waypoint()


func _pick_aqueduct_waypoint() -> void:
	var canal_pts: Array[Vector2] = [
		Vector2(180.0, 138.0), Vector2(68.0, 140.0), Vector2(292.0, 140.0),
		Vector2(38.0, 320.0), Vector2(322.0, 320.0), Vector2(180.0, 480.0),
	]
	_waypoint = canal_pts[randi() % canal_pts.size()]


func _tick_ai(delta: float, player: Node2D) -> void:
	var spd := get_effective_speed()
	if soak_timer > 0.0:
		spd *= 1.22

	var to_wp := _waypoint - global_position
	if to_wp.length() <= 18.0:
		_pick_aqueduct_waypoint()
		to_wp = _waypoint - global_position

	var desired := to_wp.normalized() if to_wp.length_squared() > 1.0 else Vector2.DOWN
	if player != null and player.global_position.distance_to(global_position) < 120.0:
		desired = desired.lerp((player.global_position - global_position).normalized(), 0.45).normalized()

	var perp := Vector2(-desired.y, desired.x)
	var swim := (desired + perp * (sin(_age * 4.6 + _swim_phase) * 0.35)).normalized()
	facing_dir = swim
	set_attack_anim(soak_timer > 0.0)
	velocity = swim * spd
