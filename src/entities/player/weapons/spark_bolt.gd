class_name SparkBolt
extends Area2D

const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

var direction: Vector2 = Vector2.UP
var damage: float = 24.0
var speed: float = 540.0
var pierce_remaining: int = 0
var homing_target: Node = null
var color: Color = Color(0.35, 0.92, 1.0)

var _lifetime: float = 1.65
var _hit_enemy_ids: Dictionary = {}
var _tex: Texture2D = null
var _initialized: bool = false


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	z_index = 16
	collision_layer = 8
	collision_mask = 3
	if not is_in_group("player_projectiles"):
		add_to_group("player_projectiles")

	var has_shape := false
	for child in get_children():
		if child is CollisionShape2D:
			has_shape = true
			break
	if not has_shape:
		var shape_node := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 5.5
		shape_node.shape = circle
		add_child(shape_node)

	if ResourceLoader.exists(SPRITE_LIBRARY_PATH):
		var lib: Script = load(SPRITE_LIBRARY_PATH)
		if lib != null:
			_tex = lib.call("get_projectile_texture", "spark_bolt")

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	queue_redraw()


func setup(
	aim_dir: Vector2,
	dmg: float = 24.0,
	p_homing_target: Node = null,
	spd: float = 540.0,
	pierce: int = 0,
	tint: Color = Color(0.35, 0.92, 1.0)
) -> void:
	direction = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP
	damage = dmg
	homing_target = p_homing_target
	speed = spd
	pierce_remaining = maxi(pierce_remaining, pierce)
	color = tint
	_ensure_initialized()
	rotation = direction.angle()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return

	if homing_target != null:
		var target_node: Node2D = homing_target as Node2D if is_instance_valid(homing_target) else _find_nearest_enemy()
		if target_node != null and is_instance_valid(target_node):
			var to_tgt := target_node.global_position - global_position
			if to_tgt.length_squared() > 1.0:
				direction = direction.lerp(to_tgt.normalized(), clampf(delta * 11.0, 0.0, 1.0)).normalized()
				rotation = direction.angle()

	var prev_pos := global_position
	var next_pos := prev_pos + direction * speed * delta

	var space := get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			VFXManager.spawn_burst(hit["position"], color, 5, 95.0, hit["normal"], 110.0)
			queue_free()
			return

	global_position = next_pos
	queue_redraw()


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d2 := INF
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if _hit_enemy_ids.has(enemy.get_instance_id()):
			continue
		var d2 := global_position.distance_squared_to(enemy.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy
	return best


func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	if body.is_in_group("walls"):
		VFXManager.spawn_burst(global_position, color, 4, 85.0, -direction, 110.0)
		queue_free()
		return
	if body.is_in_group("enemies"):
		var eid := body.get_instance_id()
		if _hit_enemy_ids.has(eid):
			return
		_hit_enemy_ids[eid] = true
		var result := {}
		if body.has_method("take_hit"):
			result = body.take_hit(damage, direction, "spark", false, 55.0, 1)
		VFXManager.spawn_burst(global_position, color, 5, 105.0, direction, 90.0)
		if bool(result.get("blocked", false)):
			queue_free()
			return
		if pierce_remaining > 0:
			pierce_remaining -= 1
		else:
			queue_free()


func _draw() -> void:
	draw_line(Vector2(-12.0, 0.0), Vector2(4.0, 0.0), Color(color.r, color.g, color.b, 0.45), 3.5)
	if _tex != null:
		var sz := _tex.get_size()
		draw_texture(_tex, -sz * 0.5)
	else:
		var poly := PackedVector2Array([
			Vector2(7.0, 0.0),
			Vector2(0.0, -3.5),
			Vector2(-6.0, 0.0),
			Vector2(0.0, 3.5),
		])
		draw_colored_polygon(poly, color)
		draw_circle(Vector2(2.0, 0.0), 2.0, Color.WHITE)
