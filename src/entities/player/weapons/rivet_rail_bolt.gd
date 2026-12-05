class_name RivetRailBolt
extends Area2D

const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

var direction: Vector2 = Vector2.UP
var damage: float = 45.0
var charge_tier: int = 0
var speed: float = 780.0
var pierce_left: int = 0
var knockback: float = 110.0

var _is_beam: bool = false
var _beam_end_local: Vector2 = Vector2.ZERO
var _beam_age: float = 0.0
var _beam_duration: float = 0.28
var _lifetime: float = 1.4
var _hit_enemy_ids: Dictionary = {}
var _tex: Texture2D = null
var _trail_points: Array[Vector2] = []


func setup(
	origin: Vector2,
	aim_dir: Vector2,
	dmg: float,
	tier: int
) -> void:
	global_position = origin
	direction = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP
	damage = dmg
	charge_tier = tier
	z_index = 18

	collision_layer = 8
	collision_mask = 3
	add_to_group("player_projectiles")

	_load_texture()

	if charge_tier >= 3:
		_is_beam = true
		_beam_duration = 0.32 if charge_tier >= 4 else 0.26
		_fire_full_screen_beam()
	else:
		_is_beam = false
		speed = 860.0 if charge_tier == 2 else 780.0
		pierce_left = 1 if charge_tier == 2 else 0
		knockback = 155.0 if charge_tier == 2 else 95.0
		rotation = direction.angle()
		_setup_bolt_collider()
		body_entered.connect(_on_body_entered)
		queue_redraw()


func _load_texture() -> void:
	if not ResourceLoader.exists(SPRITE_LIBRARY_PATH):
		return
	var lib: Script = load(SPRITE_LIBRARY_PATH)
	if lib != null:
		_tex = lib.call("get_projectile_texture", "rail_bolt")


func _setup_bolt_collider() -> void:
	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0 if charge_tier == 2 else 6.0
	shape_node.shape = circle
	add_child(shape_node)


func _fire_full_screen_beam() -> void:
	var max_dist := 760.0
	var target_end := global_position + direction * max_dist
	var hit_wall := false
	var wall_normal := -direction

	var space := get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(global_position, target_end, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			target_end = hit["position"]
			wall_normal = hit["normal"]
			hit_wall = true

	_beam_end_local = to_local(target_end)

	# Collect enemies along the full-screen piercing lance
	var seg := target_end - global_position
	var seg_len := maxf(seg.length(), 1.0)
	var beam_half_width := 22.0 if charge_tier >= 4 else 18.0

	var hits: Array[Dictionary] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		var enemy_2d := enemy as Node2D
		var rel: Vector2 = enemy_2d.global_position - global_position
		var proj: float = rel.dot(direction)
		if proj < -12.0 or proj > seg_len + 14.0:
			continue
		var closest: Vector2 = global_position + direction * clampf(proj, 0.0, seg_len)
		var perp: float = enemy_2d.global_position.distance_to(closest)
		if perp <= beam_half_width + 12.0:
			hits.append({"enemy": enemy_2d, "proj": proj})

	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["proj"]) < float(b["proj"]))

	var arena := _find_arena()
	for entry in hits:
		var enemy_ref: Variant = entry.get("enemy")
		if not is_instance_valid(enemy_ref) or not (enemy_ref is Node2D):
			continue
		var enemy: Node2D = enemy_ref as Node2D
		var result := {}
		if enemy.has_method("take_hit"):
			result = enemy.take_hit(damage, direction, "weapon", false, 240.0, charge_tier)
		var was_blocked: bool = bool(result.get("blocked", false))
		var was_killed: bool = bool(result.get("killed", false))
		var is_boss: bool = bool(enemy.get("is_boss"))
		# Pin non-boss enemies toward the wall for a bonus Wall-Slam hit!
		if not was_blocked and not was_killed and not is_boss and is_instance_valid(enemy):
			var pin_target := target_end - direction * 18.0
			if arena != null and arena.has_method("clamp_point_inside_arena"):
				pin_target = arena.clamp_point_inside_arena(pin_target, 16.0)
			var move_dist := enemy.global_position.distance_to(pin_target)
			enemy.global_position = pin_target
			if hit_wall and move_dist >= 20.0:
				var slam_dmg := damage * 0.35
				if enemy.has_method("take_hit"):
					enemy.take_hit(slam_dmg, direction, "wall_slam", true, 0.0, charge_tier)
				VFXManager.spawn_damage_number(pin_target + Vector2(0, -14), "PIN SLAM!", Color(0.45, 0.96, 1.0), true)
				VFXManager.spawn_burst(pin_target, Color(0.45, 0.96, 1.0), 10, 150.0, wall_normal, 120.0)

	if hit_wall:
		var beam_color := Color(1.0, 0.88, 0.38) if charge_tier >= 4 else Color(0.38, 0.95, 1.0)
		if arena != null and arena.has_method("flash_wall_impact"):
			arena.flash_wall_impact(target_end, wall_normal, beam_color)
		VFXManager.spawn_burst(target_end, beam_color, 14, 175.0, wall_normal, 130.0)

	VFXManager.trigger_hitstop(0.036 if charge_tier >= 4 else 0.028)
	VFXManager.add_camera_shake(0.55 if charge_tier >= 4 else 0.42, -direction)
	queue_redraw()


func _find_arena() -> Node:
	var tree := get_tree()
	if tree != null:
		var grp := tree.get_first_node_in_group("arena")
		if grp != null:
			return grp
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Sector1Dungeon")


func _physics_process(delta: float) -> void:
	if _is_beam:
		_beam_age += delta
		queue_redraw()
		if _beam_age >= _beam_duration:
			queue_free()
		return

	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return

	var prev_pos := global_position
	var step := direction * speed * delta
	var next_pos := prev_pos + step

	# Anti-tunnel wall raycast
	var space := get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector2 = hit["position"]
			var normal: Vector2 = hit["normal"]
			var col := Color(0.95, 0.88, 0.42) if charge_tier == 2 else Color(0.32, 0.92, 1.0)
			VFXManager.spawn_burst(hit_pos, col, 7, 130.0, normal, 120.0)
			var arena := _find_arena()
			if arena != null and arena.has_method("flash_wall_impact"):
				arena.flash_wall_impact(hit_pos, normal, col)
			queue_free()
			return

	_trail_points.append(prev_pos)
	if _trail_points.size() > 6:
		_trail_points.remove_at(0)

	global_position = next_pos
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _is_beam or not is_instance_valid(body):
		return
	if body.is_in_group("walls"):
		VFXManager.spawn_burst(global_position, Color(0.32, 0.92, 1.0), 6, 115.0, -direction, 120.0)
		queue_free()
		return
	if body.is_in_group("enemies"):
		var eid := body.get_instance_id()
		if _hit_enemy_ids.has(eid):
			return
		_hit_enemy_ids[eid] = true
		var result := {}
		if body.has_method("take_hit"):
			result = body.take_hit(damage, direction, "weapon", false, knockback, charge_tier)
		_apply_gravity_snare_pull(body.global_position)
		if bool(result.get("blocked", false)):
			VFXManager.spawn_burst(global_position, Color(0.75, 0.85, 0.95), 6, 120.0, -direction, 110.0)
			queue_free()
			return
		VFXManager.spawn_burst(global_position, Color(0.38, 0.96, 1.0), 8, 135.0, direction, 70.0)
		if pierce_left > 0:
			pierce_left -= 1
		else:
			queue_free()


func _apply_gravity_snare_pull(center: Vector2) -> void:
	var lv := RunManager.get_trait_level("gravity_snare")
	if lv <= 0:
		return
	var radius := 75.0 + float(lv) * 25.0
	var strength := 55.0 + float(lv) * 28.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("apply_pull"):
			if enemy.global_position.distance_to(center) <= radius:
				enemy.apply_pull(center, strength)


func _draw() -> void:
	if _is_beam:
		var t := clampf(_beam_age / _beam_duration, 0.0, 1.0)
		var alpha := clampf(1.0 - t * t, 0.0, 1.0)
		var outer_col := Color(1.0, 0.84, 0.30, alpha * 0.42) if charge_tier >= 4 else Color(0.24, 0.88, 1.0, alpha * 0.42)
		var mid_col := Color(1.0, 0.94, 0.55, alpha * 0.78) if charge_tier >= 4 else Color(0.55, 0.96, 1.0, alpha * 0.78)
		var core_col := Color(1.0, 1.0, 1.0, alpha)
		var width_mult := 1.25 if charge_tier >= 4 else 1.0
		draw_line(Vector2.ZERO, _beam_end_local, outer_col, 24.0 * width_mult * alpha)
		draw_line(Vector2.ZERO, _beam_end_local, mid_col, 12.0 * width_mult * alpha)
		draw_line(Vector2.ZERO, _beam_end_local, core_col, 5.0 * width_mult * alpha)
		draw_circle(Vector2.ZERO, 14.0 * alpha, core_col)
		draw_circle(_beam_end_local, 16.0 * alpha, mid_col)
		return

	# Draw motion streak behind bolt
	var bolt_col := Color(1.0, 0.88, 0.36) if charge_tier == 2 else Color(0.32, 0.94, 1.0)
	var streak_len := 24.0 if charge_tier == 2 else 16.0
	draw_line(Vector2(-streak_len, 0.0), Vector2(4.0, 0.0), Color(bolt_col.r, bolt_col.g, bolt_col.b, 0.45), 6.0 if charge_tier == 2 else 4.0)

	if _tex != null:
		var sz := _tex.get_size()
		var sc := 1.35 if charge_tier == 2 else 1.0
		draw_texture_rect(_tex, Rect2(-sz * 0.5 * sc, sz * sc), false)
	else:
		var sc := 1.35 if charge_tier == 2 else 1.0
		var poly := PackedVector2Array([
			Vector2(10.0 * sc, 0.0),
			Vector2(-6.0 * sc, -4.0 * sc),
			Vector2(-3.0 * sc, 0.0),
			Vector2(-6.0 * sc, 4.0 * sc),
		])
		draw_colored_polygon(poly, bolt_col)
		draw_line(Vector2(-4.0 * sc, 0.0), Vector2(9.0 * sc, 0.0), Color.WHITE, 2.0)
