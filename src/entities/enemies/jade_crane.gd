class_name JadeCrane
extends BaseEnemy

var weave_phase: float = 0.0
var _dive_timer: float = 1.6


func _configure_stats() -> void:
	enemy_id = "jade_crane"
	display_name = "Jade Crane"
	is_swarmer = true
	collision_radius = 10.0
	max_hp = 24.0 + float(wave_number) * 4.8
	move_speed = 78.0 + minf(float(wave_number) * 1.4, 24.0)
	xp_value = 9.0
	shard_value = 2
	contact_damage = 1
	knockback_resistance = 0.0
	death_burst_color = Color(0.28, 0.90, 0.78)


func _on_spawn_ready() -> void:
	weave_phase = randf() * TAU
	_dive_timer = randf_range(0.8, 2.2)


func _tick_ai(delta: float, player: Node2D) -> void:
	if player == null:
		velocity = Vector2.ZERO
		return
	var to_p := player.global_position - global_position
	var dist := to_p.length()
	if dist < 1.0:
		velocity = Vector2.ZERO
		return
	var forward := to_p / dist
	var perp := Vector2(-forward.y, forward.x)
	_dive_timer -= delta
	var swoop := sin(_age * 5.2 + weave_phase) * (0.48 if _dive_timer > 0.0 else 0.16)
	facing_dir = (forward + perp * swoop).normalized()
	set_attack_anim(dist < 72.0)
	velocity = facing_dir * get_effective_speed()
	if _sprite != null:
		_sprite.flip_h = facing_dir.x < 0.0
