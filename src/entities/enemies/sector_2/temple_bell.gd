class_name TempleBell
extends BaseEnemy

const PULSE_INTERVAL := 3.8
const CHARGE_DURATION := 0.65
const BULLET_SPEED := 115.0

var _pulse_timer: float = 2.6
var _is_charging: bool = false
var _diagonal_cross: bool = false
var _waypoint: Vector2 = Vector2(180.0, 260.0)
var _wait_timer: float = 0.0


func _configure_stats() -> void:
	enemy_id = "temple_bell"
	display_name = "Temple Bell"
	is_bumper = true
	collision_radius = 16.0
	max_hp = 165.0 + float(wave_number) * 40.0
	move_speed = 24.0
	xp_value = 30.0
	shard_value = 9
	contact_damage = 0
	knockback_resistance = 0.88
	death_burst_color = Color(0.95, 0.80, 0.34)


func _on_spawn_ready() -> void:
	_pulse_timer = randf_range(2.0, PULSE_INTERVAL)
	_pick_next_waypoint()


func _pick_next_waypoint() -> void:
	_waypoint = Vector2(randf_range(76.0, 284.0), randf_range(120.0, 470.0))


func trigger_bumper_flash() -> void:
	super.trigger_bumper_flash()
	# Tolling the bell clears light enemy bullets within 52px and chimes!
	var tree := get_tree()
	if tree != null:
		for b in tree.get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(b) and b is Node2D and (b as Node2D).global_position.distance_to(global_position) <= 52.0:
				if b.has_method("destroy_bullet"):
					b.call("destroy_bullet", true)
				else:
					b.queue_free()
	if VFXManager != null and VFXManager.has_method("spawn_shockwave_ring"):
		VFXManager.spawn_shockwave_ring(global_position, 52.0, Color(0.96, 0.84, 0.36), 0.24, 0.0, false)


func _tick_ai(delta: float, _player: Node2D) -> void:
	var spd := get_effective_speed()
	if _wait_timer > 0.0:
		_wait_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 90.0 * delta)
	else:
		var to_wp := _waypoint - global_position
		if to_wp.length() <= 14.0:
			_wait_timer = randf_range(1.2, 2.3)
			_pick_next_waypoint()
			velocity = Vector2.ZERO
		else:
			velocity = to_wp.normalized() * spd

	_pulse_timer -= delta
	if _pulse_timer <= CHARGE_DURATION and not _is_charging:
		_is_charging = true
	set_attack_anim(_is_charging)

	if _pulse_timer <= 0.0:
		_fire_bell_ring()
		_is_charging = false
		_diagonal_cross = not _diagonal_cross
		_pulse_timer = PULSE_INTERVAL * get_depth_cadence_multiplier()


func _fire_bell_ring() -> void:
	var base_angle := (PI * 0.25) if _diagonal_cross else 0.0
	var spd := BULLET_SPEED * get_depth_bullet_speed_multiplier()
	for i in range(6):
		var ang := base_angle + float(i) * (TAU / 6.0)
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * spd, "enemy_orb", 1)
	_hit_squash = Vector2(1.20, 0.84)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(0.96, 0.82, 0.36), 10, 105.0, Vector2.ZERO, 360.0)
