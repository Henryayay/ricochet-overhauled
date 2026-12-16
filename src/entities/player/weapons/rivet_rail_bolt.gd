class_name RivetRailBolt
extends Area2D

const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"
const MAX_SEGMENT_DIST := 860.0

var direction: Vector2 = Vector2.UP
var damage: float = 45.0
var charge_tier: int = 0
var wall_bounces: int = 1
var knockback: float = 115.0
var force_bank_shot: bool = false

var _beam_points_local: PackedVector2Array = PackedVector2Array()
var _crackle_points_local: PackedVector2Array = PackedVector2Array()
var _bounce_points_local: Array[Vector2] = []
var _beam_age: float = 0.0
var _beam_duration: float = 0.28


func setup(
	p_pos: Vector2,
	p_dir: Vector2,
	p_dmg: float,
	p_tier: int = 0,
	p_wall_bounces: int = 1,
	p_force_bank: bool = false
) -> void:
	global_position = p_pos
	direction = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.UP
	damage = p_dmg
	charge_tier = p_tier
	wall_bounces = maxi(0, p_wall_bounces)
	force_bank_shot = p_force_bank
	knockback = 185.0 if charge_tier >= 3 else (140.0 if charge_tier >= 2 else 105.0)
	z_index = 18

	collision_layer = 8
	collision_mask = 3
	add_to_group("player_projectiles")

	_beam_duration = 0.34 if charge_tier >= 4 else (0.30 if charge_tier >= 3 else (0.26 if charge_tier >= 2 else 0.23))
	_fire_ricochet_sniper_beam()


func _get_war_hall_mastery_tier() -> int:
	if MetaManager != null and MetaManager.has_method("get_war_hall_mastery_tier"):
		return int(MetaManager.call("get_war_hall_mastery_tier"))
	return 0


func _fire_ricochet_sniper_beam() -> void:
	_beam_points_local.clear()
	_crackle_points_local.clear()
	_bounce_points_local.clear()
	_beam_points_local.append(Vector2.ZERO)
	_crackle_points_local.append(Vector2.ZERO)

	var space := get_world_2d().direct_space_state
	var arena := _find_arena()
	var mastery_tier := _get_war_hall_mastery_tier()
	var execute_mult := 1.70 if mastery_tier >= 2 else 1.45
	var beam_half_width := 4.0 + float(clampi(charge_tier, 0, 4)) * 1.0
	var spark_color := _get_beam_accent_color()

	var cur_pos := global_position
	var cur_dir := direction
	var last_hit_seg: Dictionary = {}
	var any_execute := false

	for seg_idx in range(wall_bounces + 1):
		var target_end := cur_pos + cur_dir * MAX_SEGMENT_DIST
		var hit_wall := false
		var wall_normal := -cur_dir
		var wall_collider: Variant = null

		if space != null:
			var query := PhysicsRayQueryParameters2D.create(cur_pos, target_end, 1)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				target_end = hit["position"]
				wall_normal = (hit["normal"] as Vector2).normalized()
				wall_collider = hit.get("collider")
				hit_wall = true

		var local_start := to_local(cur_pos)
		var local_end := to_local(target_end)
		_beam_points_local.append(local_end)
		_append_crackle_segment(local_start, local_end)

		# Collect & pierce every enemy along this sniper segment
		var seg := target_end - cur_pos
		var seg_len := maxf(seg.length(), 1.0)
		var hits: Array[Dictionary] = []
		var tree := get_tree()
		if tree != null:
			for enemy_var in tree.get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy_var) or not (enemy_var is Node2D):
					continue
				var enemy_2d := enemy_var as Node2D
				var eid := enemy_2d.get_instance_id()
				if int(last_hit_seg.get(eid, -1)) == seg_idx:
					continue
				var rel: Vector2 = enemy_2d.global_position - cur_pos
				var proj: float = rel.dot(cur_dir)
				var min_proj := 8.0 if (seg_idx > 0 and last_hit_seg.has(eid)) else -10.0
				if proj < min_proj or proj > seg_len + 12.0:
					continue
				var closest: Vector2 = cur_pos + cur_dir * clampf(proj, 0.0, seg_len)
				var enemy_rad: float = float(enemy_2d.get("collision_radius")) if enemy_2d.get("collision_radius") != null else 12.0
				var perp: float = enemy_2d.global_position.distance_to(closest)
				if perp <= beam_half_width + enemy_rad * 0.55:
					hits.append({"enemy": enemy_2d, "proj": proj})

		hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["proj"]) < float(b["proj"]))

		for entry in hits:
			var enemy_ref: Variant = entry.get("enemy")
			if not is_instance_valid(enemy_ref) or not (enemy_ref is Node2D):
				continue
			var enemy: Node2D = enemy_ref as Node2D
			var eid := enemy.get_instance_id()
			last_hit_seg[eid] = seg_idx

			var was_marked := false
			if enemy.has_method("is_marked"):
				was_marked = bool(enemy.call("is_marked"))
			elif enemy.get("mark_stacks") != null:
				was_marked = int(enemy.get("mark_stacks")) > 0

			# Bank-Shot Crit on reflected segments (seg_idx >= 1) or Bagua Sanctuary shots; direct shots stay flat 1.0x!
			var is_bank_shot := force_bank_shot or seg_idx >= 1
			var seg_dmg := damage * (1.0 + 0.18 * float(seg_idx))
			if was_marked:
				seg_dmg *= execute_mult
				any_execute = true

			var result := {}
			if enemy.has_method("take_hit"):
				result = enemy.call("take_hit", seg_dmg, cur_dir, "weapon", charge_tier >= 2 or was_marked, knockback, charge_tier, is_bank_shot)

			var was_blocked: bool = bool(result.get("blocked", false))
			if not was_blocked and tree != null:
				tree.call_group("trait_engine", "on_weapon_hit_enemy", enemy, cur_dir, charge_tier, result)

			if was_marked and is_instance_valid(enemy):
				VFXManager.spawn_damage_number(
					enemy.global_position + Vector2(0.0, -22.0),
					"EXECUTE!",
					Color(1.0, 0.86, 0.30),
					true
				)
				VFXManager.spawn_burst(enemy.global_position, Color(1.0, 0.86, 0.32), 10, 175.0, cur_dir, 80.0)
			elif is_instance_valid(enemy):
				VFXManager.spawn_burst(enemy.global_position, spark_color, 6, 130.0, cur_dir, 60.0)

			# Apply Hunter's Mark after hit so follow-up shots or ricochets execute!
			var was_killed: bool = bool(result.get("killed", false)) or not is_instance_valid(enemy) or ("_is_dead" in enemy and bool(enemy.get("_is_dead")))
			if not was_killed and is_instance_valid(enemy) and enemy.has_method("apply_mark"):
				enemy.call("apply_mark", 1)

			# High-charge final segment still pins non-boss targets into the wall
			var is_boss: bool = bool(enemy.get("is_boss")) if is_instance_valid(enemy) else false
			if seg_idx == wall_bounces and charge_tier >= 3 and not was_blocked and not was_killed and not is_boss and is_instance_valid(enemy):
				var pin_target := target_end - cur_dir * 18.0
				if arena != null and arena.has_method("clamp_point_inside_arena"):
					pin_target = arena.call("clamp_point_inside_arena", pin_target, 16.0)
				var move_dist := enemy.global_position.distance_to(pin_target)
				enemy.global_position = pin_target
				if hit_wall and move_dist >= 22.0:
					var slam_dmg := damage * 0.35
					if enemy.has_method("take_hit"):
						var slam_res: Dictionary = enemy.call("take_hit", slam_dmg, cur_dir, "wall_slam", true, 0.0, charge_tier, true)
						if not bool(slam_res.get("blocked", false)) and tree != null:
							tree.call_group("trait_engine", "on_weapon_hit_enemy", enemy, cur_dir, charge_tier, slam_res)
					VFXManager.spawn_damage_number(pin_target + Vector2(0, -14), "PIN SLAM!", Color(0.45, 0.96, 1.0), true)
					VFXManager.spawn_burst(pin_target, Color(0.45, 0.96, 1.0), 10, 150.0, wall_normal, 120.0)

		if not hit_wall:
			break

		# Crisp wall bounce impact sparks + arena rim pulse at EVERY wall bounce point
		_bounce_points_local.append(local_end)
		if arena != null and arena.has_method("flash_wall_impact"):
			arena.call("flash_wall_impact", target_end, wall_normal, spark_color)
		if is_instance_valid(wall_collider) and wall_collider.has_method("pulse_impact"):
			wall_collider.call("pulse_impact")
		VFXManager.spawn_burst(target_end, spark_color, 10 + charge_tier * 2, 165.0, wall_normal, 125.0)
		VFXManager.spawn_burst(target_end, Color(1.0, 0.96, 0.84), 4, 190.0, wall_normal, 75.0)

		cur_dir = cur_dir.bounce(wall_normal).normalized()
		cur_pos = target_end + wall_normal * 2.0

	if any_execute or charge_tier >= 3:
		VFXManager.trigger_hitstop(0.034 if charge_tier >= 4 else 0.026)
		VFXManager.add_camera_shake(0.44 if charge_tier >= 3 else 0.28, -direction)
	else:
		VFXManager.trigger_hitstop(0.014)
		VFXManager.add_camera_shake(0.16, -direction)
	queue_redraw()


func _append_crackle_segment(a: Vector2, b: Vector2) -> void:
	var seg := b - a
	var seg_len := seg.length()
	if seg_len < 12.0:
		_crackle_points_local.append(b)
		return
	var steps := clampi(int(seg_len / 26.0), 2, 14)
	var perp := Vector2(-seg.y, seg.x) / seg_len
	var amp := 2.4 + float(clampi(charge_tier, 0, 4)) * 0.85
	for i in range(1, steps):
		var frac := float(i) / float(steps)
		var jitter := randf_range(-amp, amp)
		_crackle_points_local.append(a.lerp(b, frac) + perp * jitter)
	_crackle_points_local.append(b)


func _get_beam_accent_color() -> Color:
	if charge_tier >= 4:
		return Color(1.0, 0.92, 0.44)
	if charge_tier == 3:
		return Color(1.0, 0.82, 0.32)
	if charge_tier == 2:
		return Color(0.55, 0.96, 1.0)
	return Color(0.32, 0.90, 1.0)


func _find_arena() -> Node:
	var tree := get_tree()
	if tree != null:
		var grp := tree.get_first_node_in_group("arena")
		if grp != null:
			return grp
	var scene := get_tree().current_scene if tree != null else null
	if scene == null:
		return null
	return scene.get_node_or_null("Sector1Dungeon")


func _physics_process(delta: float) -> void:
	_beam_age += delta
	queue_redraw()
	if _beam_age >= _beam_duration:
		queue_free()


func _draw() -> void:
	if _beam_points_local.size() < 2:
		return

	var t := clampf(_beam_age / maxf(_beam_duration, 0.01), 0.0, 1.0)
	var alpha := clampf(1.0 - t * t, 0.0, 1.0)
	var accent := _get_beam_accent_color()

	var outer_col := Color(accent.r, accent.g, accent.b, alpha * 0.36)
	var mid_col := Color(lerpf(accent.r, 1.0, 0.38), lerpf(accent.g, 1.0, 0.38), lerpf(accent.b, 1.0, 0.38), alpha * 0.82)
	var core_col := Color(1.0, 1.0, 1.0, alpha)
	var crackle_col := Color(1.0, 0.90, 0.42, alpha * 0.78) if charge_tier >= 2 else Color(0.75, 0.98, 1.0, alpha * 0.72)

	var tier_w := 1.0 + float(clampi(charge_tier, 0, 4)) * 0.22
	var outer_w := 11.0 * tier_w * alpha
	var mid_w := 4.8 * tier_w * alpha
	var core_w := 2.1 * tier_w * alpha

	# Multi-segment sniper rail beam polyline
	draw_polyline(_beam_points_local, outer_col, maxf(1.5, outer_w))
	draw_polyline(_beam_points_local, mid_col, maxf(1.2, mid_w))
	draw_polyline(_beam_points_local, core_col, maxf(1.0, core_w))

	# Crisp lightning-rail crackle filament along all segments
	if _crackle_points_local.size() >= 2:
		draw_polyline(_crackle_points_local, crackle_col, maxf(1.0, 1.35 * alpha))

	# Muzzle flash at origin
	draw_circle(Vector2.ZERO, (7.5 + float(charge_tier) * 1.5) * alpha, mid_col)
	draw_circle(Vector2.ZERO, (3.8 + float(charge_tier) * 0.8) * alpha, core_col)

	# Glowing starburst impact nodes at EVERY wall bounce point
	for bp in _bounce_points_local:
		var r_ring := lerpf(4.0, 14.0 + float(charge_tier) * 2.0, t)
		draw_arc(bp, r_ring, 0.0, TAU, 16, Color(accent.r, accent.g, accent.b, alpha * 0.75), 1.6)
		draw_circle(bp, (6.5 + float(charge_tier) * 1.2) * alpha, mid_col)
		draw_circle(bp, 3.0 * alpha, core_col)
