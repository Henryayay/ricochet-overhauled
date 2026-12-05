class_name KickbackFlakPellet
extends Area2D

const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

var direction: Vector2 = Vector2.UP
var damage: float = 18.0
var charge_tier: int = 0
var speed: float = 610.0
var knockback: float = 110.0
var can_crack_shield: bool = false
var explosive_slag: bool = false

var _lifetime: float = 0.44
var _age: float = 0.0
var _tex: Texture2D = null
var _consumed: bool = false


func setup(
	origin: Vector2,
	aim_dir: Vector2,
	dmg: float,
	tier: int,
	kb: float = 115.0,
	crack_shield: bool = false,
	slag_explode: bool = false
) -> void:
	global_position = origin
	direction = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP
	damage = dmg
	charge_tier = tier
	knockback = kb
	can_crack_shield = crack_shield
	explosive_slag = slag_explode
	speed = randf_range(560.0, 660.0) * (1.08 if tier >= 3 else 1.0)
	_lifetime = 0.56 if tier >= 3 else (0.48 if tier == 2 else 0.42)
	rotation = direction.angle()
	z_index = 17

	collision_layer = 8
	collision_mask = 3
	add_to_group("player_projectiles")

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.5 if tier >= 3 else 5.0
	shape_node.shape = circle
	add_child(shape_node)

	_load_texture()
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _load_texture() -> void:
	if not ResourceLoader.exists(SPRITE_LIBRARY_PATH):
		return
	var lib: Script = load(SPRITE_LIBRARY_PATH)
	if lib != null:
		_tex = lib.call("get_projectile_texture", "flak_pellet")


func _physics_process(delta: float) -> void:
	if _consumed:
		return
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return

	speed = maxf(240.0, speed * (1.0 - delta * 1.15))
	var prev_pos := global_position
	var next_pos := prev_pos + direction * speed * delta

	var space := get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			_detonate_at(hit["position"], hit["normal"], null)
			return

	global_position = next_pos
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _consumed or not is_instance_valid(body):
		return
	if body.is_in_group("walls"):
		_detonate_at(global_position, -direction, null)
		return
	if body.is_in_group("enemies"):
		_consumed = true
		if body.has_method("take_hit"):
			body.take_hit(damage, direction, "weapon", can_crack_shield, knockback, charge_tier)
		_apply_gravity_snare_pull(body.global_position)
		if explosive_slag:
			_apply_slag_explosion(body.global_position, body)
		else:
			VFXManager.spawn_burst(global_position, Color(1.0, 0.58, 0.22), 5, 115.0, -direction, 120.0)
		queue_free()


func _detonate_at(pos: Vector2, normal: Vector2, direct_enemy: Node2D) -> void:
	if _consumed:
		return
	_consumed = true
	if explosive_slag:
		_apply_slag_explosion(pos, direct_enemy)
	else:
		VFXManager.spawn_burst(pos, Color(1.0, 0.56, 0.20), 4, 95.0, normal, 120.0)
	queue_free()


func _apply_slag_explosion(center: Vector2, direct_enemy: Node2D) -> void:
	VFXManager.spawn_burst(center, Color(1.0, 0.45, 0.14), 8, 135.0)
	var splash_radius := 46.0
	var splash_dmg := damage * 0.38
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		var enemy_2d := enemy as Node2D
		if enemy_2d.global_position.distance_to(center) <= splash_radius:
			if enemy_2d != direct_enemy and enemy_2d.has_method("take_hit"):
				var delta_v: Vector2 = enemy_2d.global_position - center
				var push_dir: Vector2 = delta_v.normalized() if delta_v.length_squared() > 0.001 else direction
				enemy_2d.take_hit(splash_dmg, push_dir, "explosion", can_crack_shield, knockback * 0.5, charge_tier)
			_ignite_enemy(enemy_2d, damage * 0.18)


func _ignite_enemy(enemy: Node2D, tick_dmg: float) -> void:
	if not is_instance_valid(enemy):
		return
	var existing := enemy.get_node_or_null("SlagIgnite")
	if existing != null and existing.has_method("refresh"):
		existing.refresh(tick_dmg)
		return
	var burn := _SlagIgniteNode.new()
	burn.name = "SlagIgnite"
	burn.configure(enemy, tick_dmg)
	enemy.add_child(burn)


func _apply_gravity_snare_pull(center: Vector2) -> void:
	var lv := RunManager.get_trait_level("gravity_snare")
	if lv <= 0:
		return
	var radius := 70.0 + float(lv) * 20.0
	var strength := 32.0 + float(lv) * 16.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("apply_pull"):
			if enemy.global_position.distance_to(center) <= radius:
				enemy.apply_pull(center, strength)


func _draw() -> void:
	var alpha := clampf(1.0 - (_age / _lifetime) * 0.55, 0.35, 1.0)
	if _tex != null:
		var sz := _tex.get_size()
		var sc := 1.25 if explosive_slag else 1.0
		draw_texture_rect(_tex, Rect2(-sz * 0.5 * sc, sz * sc), false, Color(1, 1, 1, alpha))
	else:
		var r := 5.0 if explosive_slag else 3.8
		draw_circle(Vector2.ZERO, r + 1.5, Color(1.0, 0.36, 0.12, alpha * 0.5))
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.72, 0.24, alpha))
		draw_circle(Vector2(1.0, 0.0), r * 0.45, Color(1.0, 0.98, 0.85, alpha))


class _SlagIgniteNode extends Node:
	var _target: Node2D = null
	var _tick_dmg: float = 4.0
	var _ticks_left: int = 3
	var _timer: float = 0.38

	func configure(target: Node2D, tick_dmg: float) -> void:
		_target = target
		_tick_dmg = maxf(tick_dmg, 2.0)
		_ticks_left = 3
		_timer = 0.35

	func refresh(tick_dmg: float) -> void:
		_tick_dmg = maxf(_tick_dmg, tick_dmg)
		_ticks_left = 3

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(_target):
			queue_free()
			return
		_timer -= delta
		if _timer <= 0.0:
			_timer = 0.38
			_ticks_left -= 1
			if _target.has_method("take_hit"):
				_target.take_hit(_tick_dmg, Vector2.UP, "burn", true, 0.0, 0)
			VFXManager.spawn_burst(_target.global_position, Color(1.0, 0.45, 0.14), 3, 65.0)
			if _ticks_left <= 0:
				queue_free()
