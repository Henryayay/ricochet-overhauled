class_name RuneTotem
extends BaseEnemy

const PULSE_INTERVAL := 3.5
const CHARGE_DURATION := 0.6
const BULLET_SPEED := 112.0

var _pulse_timer: float = 2.4
var _is_charging: bool = false
var _diagonal_cross: bool = false
var _waypoint: Vector2 = Vector2(180.0, 260.0)
var _wait_timer: float = 0.0


func _configure_stats() -> void:
	enemy_id = "rune_totem"
	display_name = "Sleepy Rune Totem"
	is_bumper = true
	collision_radius = 14.0
	max_hp = 140.0 + float(wave_number) * 35.0
	move_speed = 24.0
	xp_value = 20.0
	shard_value = 3
	contact_damage = 0 # Safe bouncy charge-granting mobile bumper!
	knockback_resistance = 0.85
	death_burst_color = Color(0.32, 0.94, 0.88)


func _on_spawn_ready() -> void:
	_pulse_timer = randf_range(1.9, PULSE_INTERVAL)
	_pick_next_waypoint()


func _pick_next_waypoint() -> void:
	_waypoint = Vector2(
		randf_range(76.0, 284.0),
		randf_range(120.0, 480.0)
	)


func _tick_ai(delta: float, _player: Node2D) -> void:
	var spd := get_effective_speed()

	# Gentle drift into open arena lanes
	if _wait_timer > 0.0:
		_wait_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 90.0 * delta)
	else:
		var to_wp := _waypoint - global_position
		if to_wp.length() <= 14.0:
			_wait_timer = randf_range(1.2, 2.4)
			_pick_next_waypoint()
			velocity = Vector2.ZERO
		else:
			velocity = to_wp.normalized() * spd

	# 4-orb magenta bullet cross every 3.5s with 0.6s glowing telegraph
	_pulse_timer -= delta
	if _pulse_timer <= CHARGE_DURATION and not _is_charging:
		_is_charging = true
	set_attack_anim(_is_charging)

	if _pulse_timer <= 0.0:
		_fire_bullet_cross()
		_is_charging = false
		_diagonal_cross = not _diagonal_cross
		_pulse_timer = PULSE_INTERVAL * get_depth_cadence_multiplier()


func _fire_bullet_cross() -> void:
	var base_angle := (PI * 0.25) if _diagonal_cross else 0.0
	for i in range(4):
		var ang := base_angle + float(i) * (PI * 0.5)
		var dir := Vector2.from_angle(ang)
		spawn_bullet(global_position + dir * (collision_radius + 4.0), dir * BULLET_SPEED, "enemy_orb", 1)
	_hit_squash = Vector2(1.18, 0.86)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(1.0, 0.18, 0.49), 8, 95.0, Vector2.ZERO, 360.0)


func _draw_custom_overlay(canvas: Node2D) -> void:
	# Always show crisp cyan bumper rim so players recognize it gives +1 Charge!
	var rim_alpha := 0.92 if _bumper_flash_timer > 0.0 else 0.46
	var rim_w := 3.0 if _bumper_flash_timer > 0.0 else 1.6
	canvas.draw_arc(Vector2.ZERO, collision_radius + 3.0, 0.0, TAU, 20, Color(0.28, 0.96, 1.0, rim_alpha), rim_w)

	# 0.6s charge-up crosshair telegraph before firing the 4-orb cross
	if _is_charging:
		var charge_t := clampf(1.0 - (_pulse_timer / CHARGE_DURATION), 0.0, 1.0)
		var base_angle := (PI * 0.25) if _diagonal_cross else 0.0
		var col := Color(1.0, 0.18, 0.49, 0.35 + 0.6 * charge_t)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 4.0 + (1.0 - charge_t) * 8.0, 0.0, TAU, 20, col, 2.0)
		for i in range(4):
			var ang := base_angle + float(i) * (PI * 0.5)
			var dir := Vector2.from_angle(ang)
			canvas.draw_line(
				dir * (collision_radius + 2.0),
				dir * (collision_radius + 8.0 + 10.0 * charge_t),
				col,
				2.0
			)
