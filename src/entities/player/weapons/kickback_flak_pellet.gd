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
var wall_bounces_left: int = 1
var bounces_used: int = 0
var force_bank_shot: bool = false

var _lifetime: float = 0.54
var _age: float = 0.0
var _tex: Texture2D = null
var _consumed: bool = false
var _swarmer_pierces_left: int = 0
var _hit_ids: Dictionary = {}


func setup(
	origin: Vector2,
	aim_dir: Vector2,
	dmg: float,
	tier: int,
	kb: float = 115.0,
	crack_shield: bool = false,
	slag_explode: bool = false,
	p_wall_bounces: int = 1,
	p_force_bank: bool = false
) -> void:
	global_position = origin
	direction = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP
	damage = dmg
	charge_tier = tier
	knockback = kb
	can_crack_shield = crack_shield
	explosive_slag = slag_explode
	wall_bounces_left = maxi(0, p_wall_bounces)
	bounces_used = 0
	force_bank_shot = p_force_bank
	_swarmer_pierces_left = 1 if tier >= 2 else 0
	_hit_ids.clear()
	speed = randf_range(615.0, 695.0) * (1.08 if tier >= 3 else 1.0)
	_lifetime = 0.68 if tier >= 3 else (0.60 if tier == 2 else 0.54)
	rotation = direction.angle()
	z_index = 17

	collision_layer = 8
	collision_mask = 3
	add_to_group("player_projectiles")

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.5 if tier >= 3 else 3.5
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

	speed = maxf(320.0, speed * (1.0 - delta * 0.72))
	var prev_pos := global_position
	var next_pos := prev_pos + direction * speed * delta

	var space := get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			if wall_bounces_left > 0:
				_bounce_off_wall(hit["position"], (hit["normal"] as Vector2).normalized(), hit.get("collider"))
			else:
				_detonate_at(hit["position"], hit["normal"], null)
			return

	global_position = next_pos
	queue_redraw()


func _bounce_off_wall(hit_pos: Vector2, normal: Vector2, wall_collider: Variant) -> void:
	wall_bounces_left -= 1
	bounces_used += 1
	var n := normal.normalized() if normal.length_squared() > 0.001 else -direction
	direction = direction.bounce(n).normalized()
	rotation = direction.angle()
	global_position = hit_pos + n * 2.5
	_lifetime += 0.22
	speed = maxf(speed * 0.95, 460.0)
	if is_instance_valid(wall_collider) and wall_collider.has_method("pulse_impact"):
		wall_collider.call("pulse_impact")
	VFXManager.spawn_burst(hit_pos, Color(1.0, 0.84, 0.28), 5, 125.0, n, 110.0)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _consumed or not is_instance_valid(body):
		return
	if body.is_in_group("walls"):
		if wall_bounces_left > 0:
			_bounce_off_wall(global_position, -direction, body)
		else:
			_detonate_at(global_position, -direction, null)
		return
	if body.is_in_group("enemies"):
		var body_id := body.get_instance_id()
		if _hit_ids.has(body_id):
			return
		_hit_ids[body_id] = true
		var is_bank := force_bank_shot or bounces_used >= 1
		var hit_dmg := damage
		if is_bank:
			hit_dmg *= (1.0 + 0.18 * float(bounces_used))
		elif _age <= 0.16:
			# Close-quarters Cinder point-blank bonus (+18% at muzzle, tapering smoothly to 1.0x by ~95px)
			var pb_t := 1.0 - clampf(_age / 0.16, 0.0, 1.0)
			hit_dmg *= (1.0 + 0.18 * pb_t)
		var is_swarmer := bool(body.get("is_swarmer"))
		var result := {}
		if body.has_method("take_hit"):
			result = body.take_hit(hit_dmg, direction, "weapon", can_crack_shield, knockback, charge_tier, is_bank)
		if not bool(result.get("blocked", false)):
			var tree := get_tree()
			if tree != null:
				tree.call_group("trait_engine", "on_weapon_hit_enemy", body, direction, charge_tier, result)
		if is_instance_valid(body):
			if explosive_slag:
				_apply_slag_explosion(body.global_position, body)
			else:
				VFXManager.spawn_burst(global_position, Color(1.0, 0.82, 0.28) if is_bank else Color(1.0, 0.58, 0.22), 5, 115.0, -direction, 120.0)
		if is_swarmer and bool(result.get("killed", false)) and _swarmer_pierces_left > 0:
			_swarmer_pierces_left -= 1
			damage *= 0.65
			return
		_consumed = true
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
	VFXManager.spawn_burst(center, Color(1.0, 0.45, 0.14), 6, 115.0)
	var splash_radius := 20.0
	var splash_dmg := damage * 0.28
	var is_bank := bounces_used >= 1
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		var enemy_2d := enemy as Node2D
		if enemy_2d.global_position.distance_to(center) <= splash_radius:
			if enemy_2d != direct_enemy and enemy_2d.has_method("take_hit"):
				var delta_v: Vector2 = enemy_2d.global_position - center
				var push_dir: Vector2 = delta_v.normalized() if delta_v.length_squared() > 0.001 else direction
				var splash_res: Dictionary = enemy_2d.take_hit(splash_dmg, push_dir, "explosion", can_crack_shield, knockback * 0.5, charge_tier, is_bank)
				if not bool(splash_res.get("blocked", false)):
					var tree := get_tree()
					if tree != null:
						tree.call_group("trait_engine", "on_weapon_hit_enemy", enemy_2d, push_dir, charge_tier, splash_res)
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


func _draw() -> void:
	var alpha := clampf(1.0 - (_age / _lifetime) * 0.55, 0.35, 1.0)
	var bank_tint := Color(1.15, 0.98, 0.62, alpha) if bounces_used > 0 else Color(1, 1, 1, alpha)
	if _tex != null:
		var sz := _tex.get_size()
		var sc := 1.25 if explosive_slag else 1.0
		draw_texture_rect(_tex, Rect2(-sz * 0.5 * sc, sz * sc), false, bank_tint)
	else:
		var r := 5.0 if explosive_slag else 3.8
		draw_circle(Vector2.ZERO, r + 1.5, Color(1.0, 0.36, 0.12, alpha * 0.5))
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.88, 0.34, alpha) if bounces_used > 0 else Color(1.0, 0.72, 0.24, alpha))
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
