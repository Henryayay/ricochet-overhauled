class_name ShockwaveRing
extends Node2D

var _max_radius: float = 90.0
var _current_radius: float = 8.0
var _color: Color = Color(0.40, 0.92, 1.0)
var _duration: float = 0.25
var _age: float = 0.0
var _damage: float = 0.0
var _clear_bullets: bool = true
var _knockback: float = 160.0
var _hit_enemy_ids: Dictionary = {}


func setup(
	max_radius: float,
	color: Color = Color(0.40, 0.92, 1.0),
	duration: float = 0.25,
	damage: float = 0.0,
	clear_bullets: bool = true,
	knockback: float = 160.0
) -> void:
	_max_radius = maxf(max_radius, 12.0)
	_color = color
	_duration = maxf(duration, 0.08)
	_damage = maxf(damage, 0.0)
	_clear_bullets = clear_bullets
	_knockback = knockback
	_current_radius = 10.0
	_age = 0.0
	_hit_enemy_ids.clear()
	z_index = 25
	_sweep_targets()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_age += delta
	var t := clampf(_age / _duration, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 2.0)
	_current_radius = lerpf(10.0, _max_radius, eased)
	_sweep_targets()
	queue_redraw()
	if _age >= _duration:
		queue_free()


func _sweep_targets() -> void:
	if _clear_bullets:
		for bullet in get_tree().get_nodes_in_group("enemy_projectiles"):
			if not is_instance_valid(bullet) or not (bullet is Node2D):
				continue
			if global_position.distance_to(bullet.global_position) <= _current_radius + 8.0:
				if bullet.has_method("destroy_bullet"):
					bullet.destroy_bullet(true)
				else:
					VFXManager.spawn_burst(bullet.global_position, Color(1.0, 0.45, 0.78), 4, 85.0)
					bullet.queue_free()

	if _damage > 0.0:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or not (enemy is Node2D):
				continue
			var eid := enemy.get_instance_id()
			if _hit_enemy_ids.has(eid):
				continue
			if global_position.distance_to(enemy.global_position) <= _current_radius + 16.0:
				_hit_enemy_ids[eid] = true
				var hit_dir: Vector2 = enemy.global_position - global_position
				if hit_dir.length_squared() < 0.001:
					hit_dir = Vector2.UP
				else:
					hit_dir = hit_dir.normalized()
				if enemy.has_method("take_hit"):
					enemy.take_hit(_damage, hit_dir, "shockwave", false, _knockback, 0)


func _draw() -> void:
	var t := clampf(_age / _duration, 0.0, 1.0)
	var alpha := clampf(1.0 - t, 0.0, 1.0)

	var fill := _color
	fill.a = alpha * 0.14
	draw_circle(Vector2.ZERO, _current_radius, fill)

	var halo := _color
	halo.a = alpha * 0.48
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 48, halo, maxf(1.5, 9.0 * alpha))

	var core := Color(1.0, 1.0, 1.0, alpha * 0.92)
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 48, core, maxf(1.0, 2.8 * alpha))

	if _current_radius > 16.0:
		var inner := _color
		inner.a = alpha * 0.35
		draw_arc(Vector2.ZERO, _current_radius * 0.72, 0.0, TAU, 36, inner, 1.5)
