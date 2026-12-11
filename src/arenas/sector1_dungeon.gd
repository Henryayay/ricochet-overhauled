class_name Sector1Dungeon
extends Node2D

const ARENA_RECT := Rect2(16.0, 44.0, 328.0, 560.0)
const CHAMFER_SIZE := 34.0
const WALL_THICKNESS := 48.0
const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

var _wall_body: StaticBody2D = null
var _bumpers_root: Node2D = null
var _layout_bumpers_root: Node2D = null
var _event_props_root: Node2D = null
var _layout_bumper_positions: Array[Vector2] = []
var _cursed_altar_pos: Vector2 = Vector2(-999.0, -999.0)
var _blood_moon_active: bool = false
var _arena_poly: PackedVector2Array = PackedVector2Array()
var _wall_flashes: Array[Dictionary] = []
var _floor_scorches: Array[Dictionary] = []
var _torch_time: float = 0.0
var _fx_redraw_accum: float = 0.0
var _decal_redraw_accum: float = 0.0
var _decal_layer: _ArenaDecalLayer = null
var _fx_layer: _ArenaFxLayer = null
var _closed_arena_poly: PackedVector2Array = PackedVector2Array()

var _floor_tex: Texture2D = null
var _wall_tex: Texture2D = null
var _bumper_tex: Texture2D = null
var _cursed_altar_tex: Texture2D = null
var _arena_backdrop_tex: Texture2D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not is_in_group("arena"):
		add_to_group("arena")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rng.randomize()
	_arena_poly = get_arena_polygon()
	_closed_arena_poly = _arena_poly.duplicate()
	if not _closed_arena_poly.is_empty():
		_closed_arena_poly.append(_arena_poly[0])
	_load_tile_textures()
	_build_walls()
	_decal_layer = _ArenaDecalLayer.new()
	_decal_layer.name = "DecalLayer"
	_decal_layer.owner_arena = self
	add_child(_decal_layer)
	_fx_layer = _ArenaFxLayer.new()
	_fx_layer.name = "DynamicFxLayer"
	_fx_layer.owner_arena = self
	add_child(_fx_layer)
	_bumpers_root = get_node_or_null("TempBumpers")
	if _bumpers_root == null:
		_bumpers_root = Node2D.new()
		_bumpers_root.name = "TempBumpers"
		add_child(_bumpers_root)
	_layout_bumpers_root = get_node_or_null("LayoutBumpers")
	if _layout_bumpers_root == null:
		_layout_bumpers_root = Node2D.new()
		_layout_bumpers_root.name = "LayoutBumpers"
		add_child(_layout_bumpers_root)
	_event_props_root = get_node_or_null("EventProps")
	if _event_props_root == null:
		_event_props_root = Node2D.new()
		_event_props_root.name = "EventProps"
		add_child(_event_props_root)
	queue_redraw()
	if _decal_layer != null:
		_decal_layer.queue_redraw()
	if _fx_layer != null:
		_fx_layer.queue_redraw()


static func get_arena_polygon() -> PackedVector2Array:
	var x0 := ARENA_RECT.position.x
	var y0 := ARENA_RECT.position.y
	var x1 := ARENA_RECT.end.x
	var y1 := ARENA_RECT.end.y
	var c := CHAMFER_SIZE
	return PackedVector2Array([
		Vector2(x0 + c, y0),
		Vector2(x1 - c, y0),
		Vector2(x1, y0 + c),
		Vector2(x1, y1 - c),
		Vector2(x1 - c, y1),
		Vector2(x0 + c, y1),
		Vector2(x0, y1 - c),
		Vector2(x0, y0 + c),
	])


func _load_tile_textures() -> void:
	if not ResourceLoader.exists(SPRITE_LIBRARY_PATH):
		return
	var lib: Script = load(SPRITE_LIBRARY_PATH)
	if lib == null:
		return
	_floor_tex = lib.call("get_tile_texture", "floor")
	_wall_tex = lib.call("get_tile_texture", "wall")
	_bumper_tex = lib.call("get_tile_texture", "bumper")
	_cursed_altar_tex = lib.call("get_tile_texture", "cursed_altar")
	_arena_backdrop_tex = lib.call("get_background_texture", "sector1_arena")


func _build_walls() -> void:
	_wall_body = get_node_or_null("Walls")
	if _wall_body == null:
		_wall_body = StaticBody2D.new()
		_wall_body.name = "Walls"
		add_child(_wall_body)
	_wall_body.collision_layer = 1
	_wall_body.collision_mask = 0
	if not _wall_body.is_in_group("walls"):
		_wall_body.add_to_group("walls")

	for child in _wall_body.get_children():
		child.queue_free()

	var count := _arena_poly.size()
	for i in range(count):
		var a: Vector2 = _arena_poly[i]
		var b: Vector2 = _arena_poly[(i + 1) % count]
		var edge := b - a
		var tangent := edge.normalized()
		var outward := Vector2(edge.y, -edge.x).normalized()
		var p0 := a - tangent * 10.0
		var p1 := b + tangent * 10.0
		var p2 := p1 + outward * WALL_THICKNESS
		var p3 := p0 + outward * WALL_THICKNESS

		var col := CollisionPolygon2D.new()
		col.name = "WallSeg_%d" % i
		col.polygon = PackedVector2Array([p0, p1, p2, p3])
		_wall_body.add_child(col)


func _process(delta: float) -> void:
	_torch_time += delta
	var had_flashes := not _wall_flashes.is_empty()
	for i in range(_wall_flashes.size() - 1, -1, -1):
		var f: Dictionary = _wall_flashes[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			_wall_flashes.remove_at(i)

	var decals_animating := false
	for i in range(_floor_scorches.size() - 1, -1, -1):
		var sc: Dictionary = _floor_scorches[i]
		var age: float = float(sc.get("age", 0.0))
		if age < 6.0:
			sc["age"] = minf(6.0, age + delta)
			decals_animating = true
		if bool(sc.get("fading", false)):
			decals_animating = true
			var fa := float(sc.get("fade_alpha", 1.0)) - delta * 0.85
			if fa <= 0.0:
				_floor_scorches.remove_at(i)
			else:
				sc["fade_alpha"] = fa

	if decals_animating:
		_decal_redraw_accum += delta
		if _decal_redraw_accum >= 0.10:
			_decal_redraw_accum = 0.0
			if _decal_layer != null:
				_decal_layer.queue_redraw()
	else:
		_decal_redraw_accum = 0.0

	if had_flashes or not _wall_flashes.is_empty():
		_fx_redraw_accum = 0.0
		if _fx_layer != null:
			_fx_layer.queue_redraw()
	else:
		_fx_redraw_accum += delta
		if _fx_redraw_accum >= 0.05:
			_fx_redraw_accum = 0.0
			if _fx_layer != null:
				_fx_layer.queue_redraw()


func _is_organic_blood_tint(tint: Color) -> bool:
	# Constructs (cyan Rune Totem, golden Crystal Warden, neutral stone/grey) leave dark ash/soot scorches
	if tint.g >= 0.50:
		return false
	var spread := maxf(tint.r, maxf(tint.g, tint.b)) - minf(tint.r, minf(tint.g, tint.b))
	if spread < 0.14:
		return false
	return tint.r >= 0.35


func add_floor_scorch(
	world_pos: Vector2,
	radius: float = 10.0,
	tint: Color = Color(0.55, 0.14, 0.12),
	hit_dir: Vector2 = Vector2.ZERO
) -> void:
	var lp := to_local(world_pos).round()
	var is_blood := _is_organic_blood_tint(tint)
	var spray_dir := hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector2.from_angle(_rng.randf_range(0.0, TAU))
	var r_scale := clampf(radius / 10.0, 0.78, 2.05)

	# 1. Irregular coagulated central pool (6-10 overlapping pixel-snapped micro-rectangles, never a circle)
	var pool_rects: Array[Dictionary] = []
	var pool_count := _rng.randi_range(6, 10)
	var base_angle := spray_dir.angle()
	for i in range(pool_count):
		var lobe_ang := base_angle + _rng.randf_range(-PI, PI)
		var dist := _rng.randf_range(0.0, 5.2 * r_scale)
		var bias := spray_dir * _rng.randf_range(0.0, 3.2 * r_scale)
		var rw := roundf(clampf(float(_rng.randi_range(3, 6)) * lerpf(1.05, r_scale * 1.25, 0.50), 3.0, 9.0))
		var rh := roundf(clampf(float(_rng.randi_range(2, 4)) * lerpf(1.05, r_scale * 1.25, 0.50), 2.0, 7.0))
		if _rng.randf() < 0.45:
			var tmp := rw
			rw = rh
			rh = tmp
		var px := roundf(lp.x + cos(lobe_ang) * dist + bias.x - rw * 0.5)
		var py := roundf(lp.y + sin(lobe_ang) * dist + bias.y - rh * 0.5)
		var center_world := to_global(Vector2(px + rw * 0.5, py + rh * 0.5))
		if not is_point_inside_arena(center_world, 3.0):
			continue
		pool_rects.append({
			"rect": Rect2(px, py, rw, rh),
			"shade": 0 if (i < 2 or _rng.randf() < 0.35) else 1,
		})

	# 2. Directional arterial spray fan along hit_dir (±38 deg, radius*1.4 .. radius*3.4)
	var spray_rects: Array[Dictionary] = []
	var spray_count := _rng.randi_range(6, 14)
	var max_fan := deg_to_rad(38.0)
	for _j in range(spray_count):
		var fan_ang := base_angle + _rng.randf_range(-max_fan, max_fan)
		var dir_vec := Vector2.from_angle(fan_ang)
		var dist_frac := _rng.randf()
		var dist := lerpf(radius * 1.4, radius * 3.4, dist_frac)
		var sw := 1.0
		var sh := 1.0
		if dist_frac < 0.42:
			if absf(dir_vec.x) >= absf(dir_vec.y):
				sw = float(_rng.randi_range(2, 3))
				sh = float(_rng.randi_range(1, 2))
			else:
				sw = float(_rng.randi_range(1, 2))
				sh = float(_rng.randi_range(2, 3))
		elif dist_frac < 0.74:
			if _rng.randf() < 0.55:
				sw = 2.0
				sh = 2.0
			elif absf(dir_vec.x) >= absf(dir_vec.y):
				sw = 2.0
				sh = 1.0
			else:
				sw = 1.0
				sh = 2.0
		var sx := roundf(lp.x + dir_vec.x * dist - sw * 0.5)
		var sy := roundf(lp.y + dir_vec.y * dist - sh * 0.5)
		var s_world := to_global(Vector2(sx + sw * 0.5, sy + sh * 0.5))
		if not is_point_inside_arena(s_world, 3.0):
			continue
		spray_rects.append({
			"rect": Rect2(sx, sy, sw, sh),
			"t": dist_frac,
		})

	# 3. 2-4 tiny fresh wet crimson sheen pixels inside the central pool
	var sheen_rects: Array[Rect2] = []
	if not pool_rects.is_empty():
		var sheen_count := _rng.randi_range(2, 4)
		for _k in range(sheen_count):
			var host: Rect2 = pool_rects[_rng.randi_range(0, pool_rects.size() - 1)]["rect"]
			var hx := roundf(host.position.x + _rng.randf_range(0.0, maxf(0.0, host.size.x - 1.0)))
			var hy := roundf(host.position.y + _rng.randf_range(0.0, maxf(0.0, host.size.y - 1.0)))
			var hw := 2.0 if (host.size.x >= 3.0 and _rng.randf() < 0.35) else 1.0
			sheen_rects.append(Rect2(hx, hy, hw, 1.0))

	_floor_scorches.append({
		"pos": lp,
		"r": radius,
		"col": tint,
		"is_blood": is_blood,
		"pool": pool_rects,
		"spray": spray_rects,
		"sheen": sheen_rects,
		"age": 0.0,
		"fading": false,
		"fade_alpha": 1.0,
	})

	# Cap active non-fading stains at 24 per room; gently fade oldest when cap exceeded
	var active_count := 0
	for sc in _floor_scorches:
		if not bool(sc.get("fading", false)):
			active_count += 1
	if active_count > 24:
		var to_fade := active_count - 24
		for sc in _floor_scorches:
			if to_fade <= 0:
				break
			if not bool(sc.get("fading", false)):
				sc["fading"] = true
				to_fade -= 1
	while _floor_scorches.size() > 30:
		_floor_scorches.remove_at(0)
	if _decal_layer != null:
		_decal_layer.queue_redraw()


func flash_wall_impact(world_pos: Vector2, normal: Vector2, color: Color = Color(0.98, 0.62, 0.22)) -> void:
	var local_pos := to_local(world_pos)
	var tangent := Vector2(-normal.y, normal.x).normalized()
	_wall_flashes.append({
		"pos": local_pos,
		"normal": normal.normalized(),
		"tangent": tangent,
		"color": color,
		"life": 0.30,
		"max_life": 0.30,
	})
	if _wall_flashes.size() > 16:
		_wall_flashes.remove_at(0)
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func is_point_inside_arena(world_pos: Vector2, margin: float = 0.0) -> bool:
	var p := to_local(world_pos)
	var x0 := ARENA_RECT.position.x + margin
	var y0 := ARENA_RECT.position.y + margin
	var x1 := ARENA_RECT.end.x - margin
	var y1 := ARENA_RECT.end.y - margin
	if p.x < x0 or p.x > x1 or p.y < y0 or p.y > y1:
		return false
	var c := CHAMFER_SIZE + margin * 1.4142
	var ax0 := ARENA_RECT.position.x
	var ay0 := ARENA_RECT.position.y
	var ax1 := ARENA_RECT.end.x
	var ay1 := ARENA_RECT.end.y
	if (p.x - ax0) + (p.y - ay0) < c:
		return false
	if (ax1 - p.x) + (p.y - ay0) < c:
		return false
	if (p.x - ax0) + (ay1 - p.y) < c:
		return false
	if (ax1 - p.x) + (ay1 - p.y) < c:
		return false
	return true


func clamp_point_inside_arena(world_pos: Vector2, margin: float = 16.0) -> Vector2:
	var p := to_local(world_pos)
	p.x = clampf(p.x, ARENA_RECT.position.x + margin, ARENA_RECT.end.x - margin)
	p.y = clampf(p.y, ARENA_RECT.position.y + margin, ARENA_RECT.end.y - margin)
	var c := CHAMFER_SIZE + margin * 1.4142
	var ax0 := ARENA_RECT.position.x
	var ay0 := ARENA_RECT.position.y
	var ax1 := ARENA_RECT.end.x
	var ay1 := ARENA_RECT.end.y

	var d_tl := (p.x - ax0) + (p.y - ay0)
	if d_tl < c:
		var push := (c - d_tl) * 0.5
		p += Vector2(push, push)
	var d_tr := (ax1 - p.x) + (p.y - ay0)
	if d_tr < c:
		var push := (c - d_tr) * 0.5
		p += Vector2(-push, push)
	var d_bl := (p.x - ax0) + (ay1 - p.y)
	if d_bl < c:
		var push := (c - d_bl) * 0.5
		p += Vector2(push, -push)
	var d_br := (ax1 - p.x) + (ay1 - p.y)
	if d_br < c:
		var push := (c - d_br) * 0.5
		p += Vector2(-push, -push)
	return to_global(p)


func get_safe_spawn_point(min_dist: float = 110.0, player_pos: Vector2 = Vector2(180.0, 480.0)) -> Vector2:
	var margin := 28.0
	var best_pt := ARENA_RECT.get_center() + Vector2(0.0, -90.0)
	var best_dist := -1.0
	for _attempt in range(44):
		var cand := Vector2(
			_rng.randf_range(ARENA_RECT.position.x + margin, ARENA_RECT.end.x - margin),
			_rng.randf_range(ARENA_RECT.position.y + margin, ARENA_RECT.end.y - margin)
		)
		if not is_point_inside_arena(cand, margin):
			continue
		var world_cand := to_global(cand)
		var dist := world_cand.distance_to(player_pos)
		var near_bumper := false
		if _bumpers_root != null:
			for b in _bumpers_root.get_children():
				if b is Node2D and world_cand.distance_to(b.global_position) < 40.0:
					near_bumper = true
					break
		if not near_bumper:
			for lpos in _layout_bumper_positions:
				if world_cand.distance_to(lpos) < 42.0:
					near_bumper = true
					break
		if not near_bumper and _cursed_altar_pos.x > 0.0 and world_cand.distance_to(_cursed_altar_pos) < 42.0:
			near_bumper = true
		if near_bumper:
			continue
		if dist >= min_dist:
			return world_cand
		if dist > best_dist:
			best_dist = dist
			best_pt = world_cand
	return best_pt


func spawn_temp_bumper(world_pos: Vector2, duration: float = 14.0) -> StaticBody2D:
	if _bumper_tex == null:
		_load_tile_textures()
	var bumper := _TempBumper.new()
	bumper.global_position = clamp_point_inside_arena(world_pos, 32.0)
	if _bumpers_root != null:
		_bumpers_root.add_child(bumper)
	else:
		add_child(bumper)
	bumper.configure(_bumper_tex, duration)
	_push_player_out_of_bumper(bumper.global_position, 15.0)
	return bumper


func _push_player_out_of_bumper(bumper_pos: Vector2, bumper_radius: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var p := tree.get_first_node_in_group("player")
	if not is_instance_valid(p) or not (p is Node2D):
		return
	var p2d := p as Node2D
	var min_dist := bumper_radius + 12.0 + 6.0
	var offset := p2d.global_position - bumper_pos
	var dist := offset.length()
	if dist < min_dist:
		var push_dir := offset / dist if dist > 0.001 else (ARENA_RECT.get_center() - bumper_pos).normalized()
		if push_dir.length_squared() < 0.001:
			push_dir = Vector2.DOWN
		p2d.global_position = clamp_point_inside_arena(bumper_pos + push_dir * min_dist, 16.0)


func clear_temp_bumpers() -> void:
	_floor_scorches.clear()
	_wall_flashes.clear()
	if _decal_layer != null:
		_decal_layer.queue_redraw()
	if _fx_layer != null:
		_fx_layer.queue_redraw()
	if _bumpers_root == null:
		return
	for child in _bumpers_root.get_children():
		child.queue_free()


func clear_floor_props() -> void:
	_layout_bumper_positions.clear()
	_cursed_altar_pos = Vector2(-999.0, -999.0)
	_blood_moon_active = false
	_floor_scorches.clear()
	if _layout_bumpers_root != null:
		for child in _layout_bumpers_root.get_children():
			child.queue_free()
	if _event_props_root != null:
		for child in _event_props_root.get_children():
			child.queue_free()
	if _decal_layer != null:
		_decal_layer.queue_redraw()
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func set_blood_moon_active(active: bool) -> void:
	_blood_moon_active = active
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func get_layout_display_name(layout_id: String) -> String:
	match layout_id:
		"twin_pillars":
			return "Twin Pillars"
		"diamond_vault":
			return "Diamond Vault"
		"funnel_gates":
			return "Ricochet Funnel"
		"cross_bastion":
			return "Cross Bastion"
		"prism_triad":
			return "Prism Triad"
		_:
			return "Classic Crypt"


func apply_arena_layout(layout_id: String) -> String:
	if _bumper_tex == null:
		_load_tile_textures()
	_layout_bumper_positions.clear()
	if _layout_bumpers_root != null:
		for child in _layout_bumpers_root.get_children():
			child.queue_free()

	var pts: Array[Vector2] = []
	match layout_id:
		"twin_pillars":
			pts = [Vector2(116.0, 290.0), Vector2(244.0, 290.0)]
		"diamond_vault":
			pts = [Vector2(180.0, 195.0), Vector2(106.0, 325.0), Vector2(254.0, 325.0), Vector2(180.0, 425.0)]
		"funnel_gates":
			pts = [Vector2(94.0, 215.0), Vector2(266.0, 215.0), Vector2(122.0, 385.0), Vector2(238.0, 385.0)]
		"cross_bastion":
			pts = [Vector2(180.0, 310.0), Vector2(102.0, 185.0), Vector2(258.0, 185.0)]
		"prism_triad":
			pts = [Vector2(180.0, 220.0), Vector2(114.0, 380.0), Vector2(246.0, 380.0)]
		_:
			pts = []

	for raw_p in pts:
		var clamped := clamp_point_inside_arena(raw_p, 34.0)
		_layout_bumper_positions.append(clamped)
		var bumper := _TempBumper.new()
		bumper.global_position = clamped
		if _layout_bumpers_root != null:
			_layout_bumpers_root.add_child(bumper)
		else:
			add_child(bumper)
		bumper.configure(_bumper_tex, -1.0, true)
		_push_player_out_of_bumper(clamped, 16.0)

	return get_layout_display_name(layout_id)


func spawn_cursed_altar(world_pos: Vector2, entities_root: Node = null) -> Node2D:
	if _event_props_root == null:
		_event_props_root = Node2D.new()
		_event_props_root.name = "EventProps"
		add_child(_event_props_root)
	var clamped := clamp_point_inside_arena(world_pos, 38.0)
	_cursed_altar_pos = clamped
	var altar := _CursedAltar.new()
	altar.global_position = clamped
	if _cursed_altar_tex == null:
		_load_tile_textures()
	altar.configure(entities_root, func() -> void: _cursed_altar_pos = Vector2(-999.0, -999.0), _cursed_altar_tex)
	_event_props_root.add_child(altar)
	return altar


func _draw() -> void:
	# 1. Outer weathered dark crypt masonry backdrop (oversized to seamlessly cover tall phone screens & boss framing)
	var bg_rect := Rect2(-128.0, -256.0, 616.0, 1152.0)
	if _wall_tex != null:
		var wall_pts := PackedVector2Array([
			bg_rect.position,
			Vector2(bg_rect.end.x, bg_rect.position.y),
			bg_rect.end,
			Vector2(bg_rect.position.x, bg_rect.end.y),
		])
		var wall_uv := PackedVector2Array([
			wall_pts[0] / 32.0,
			wall_pts[1] / 32.0,
			wall_pts[2] / 32.0,
			wall_pts[3] / 32.0,
		])
		draw_polygon(
			wall_pts,
			PackedColorArray([Color(0.45, 0.42, 0.46, 1.0)]),
			wall_uv,
			_wall_tex
		)
	else:
		draw_rect(bg_rect, Color(0.05, 0.045, 0.065, 1.0))

	# 2. Full-chamber Krita 2x Gothic Crypt Arena Painting (720x1280 -> exact 360x640 world alignment!)
	if _arena_backdrop_tex != null:
		draw_texture_rect(_arena_backdrop_tex, Rect2(0.0, 0.0, 360.0, 640.0), false, Color.WHITE)
		return

	# Fallback procedural floor if full-chamber backdrop is missing
	if _arena_poly.size() >= 8:
		if _floor_tex != null:
			var uvs := PackedVector2Array()
			for pt in _arena_poly:
				uvs.append(pt / 32.0)
			draw_polygon(_arena_poly, PackedColorArray([Color(0.84, 0.80, 0.76, 1.0)]), uvs, _floor_tex)
		else:
			draw_colored_polygon(_arena_poly, Color(0.11, 0.105, 0.115, 1.0))

		# 3. Subtle carved crypt sigil & battle-worn cracks on the stone floor
		var center := ARENA_RECT.get_center()
		var sigil_col := Color(0.38, 0.30, 0.24, 0.18)
		draw_arc(center, 78.0, 0.0, TAU, 36, sigil_col, 1.5)
		draw_arc(center, 54.0, 0.0, TAU, 28, Color(0.32, 0.24, 0.20, 0.14), 1.0)
		draw_line(center + Vector2(-66, 0), center + Vector2(66, 0), Color(0.35, 0.28, 0.22, 0.12), 1.0)
		draw_line(center + Vector2(0, -66), center + Vector2(0, 66), Color(0.35, 0.28, 0.22, 0.12), 1.0)

		# 5. Heavy iron & weathered stone beveled perimeter rim (static)
		if _closed_arena_poly.size() >= 9:
			draw_polyline(_closed_arena_poly, Color(0.03, 0.025, 0.03, 0.98), 8.0)
			draw_polyline(_closed_arena_poly, Color(0.24, 0.22, 0.23, 1.0), 4.5)
			draw_polyline(_closed_arena_poly, Color(0.46, 0.38, 0.32, 0.72), 1.5)


func _draw_decals(canvas: Node2D) -> void:
	if _floor_scorches.is_empty():
		return
	# Realistic pixel-snapped coagulated blood stains & construct ash scorches
	for sc in _floor_scorches:
		var age: float = float(sc.get("age", 0.0))
		var fade_a: float = clampf(float(sc.get("fade_alpha", 1.0)), 0.0, 1.0)
		var dry_t: float = clampf(age / 6.0, 0.0, 1.0)
		var is_blood: bool = bool(sc.get("is_blood", true))
		var pool_list: Array = sc.get("pool", [])
		var spray_list: Array = sc.get("spray", [])
		var sheen_list: Array = sc.get("sheen", [])

		if is_blood:
			var deep_col := Color(0.42, 0.045, 0.062, 0.92).lerp(Color(0.20, 0.036, 0.044, 0.82), dry_t)
			var core_col := Color(0.64, 0.082, 0.108, 0.94).lerp(Color(0.29, 0.050, 0.060, 0.86), dry_t)
			var drop_col := Color(0.56, 0.072, 0.095, 0.90).lerp(Color(0.25, 0.044, 0.054, 0.78), dry_t)
			var sheen_col := Color(0.84, 0.16, 0.20, lerpf(0.84, 0.14, dry_t) * fade_a)
			deep_col.a *= fade_a
			core_col.a *= fade_a
			drop_col.a *= fade_a

			for entry in pool_list:
				var rect: Rect2 = entry["rect"]
				var shade: int = int(entry.get("shade", 1))
				canvas.draw_rect(rect, deep_col if shade == 0 else core_col)
			for entry in spray_list:
				var srect: Rect2 = entry["rect"]
				var d_alpha := lerpf(1.0, 0.72, float(entry.get("t", 0.0)))
				var c := drop_col
				c.a *= d_alpha
				canvas.draw_rect(srect, c)
			if sheen_col.a > 0.02:
				for hrect in sheen_list:
					canvas.draw_rect(hrect, sheen_col)
		else:
			var soot_deep := Color(0.055, 0.050, 0.060, 0.80).lerp(Color(0.035, 0.032, 0.040, 0.64), dry_t)
			var soot_core := Color(0.130, 0.115, 0.110, 0.72).lerp(Color(0.075, 0.070, 0.078, 0.56), dry_t)
			var scol: Color = sc.get("col", Color(0.45, 0.42, 0.38))
			var dust_col := Color(scol.r * 0.45, scol.g * 0.40, scol.b * 0.36, lerpf(0.58, 0.10, dry_t) * fade_a)
			soot_deep.a *= fade_a
			soot_core.a *= fade_a

			for entry in pool_list:
				var rect: Rect2 = entry["rect"]
				var shade: int = int(entry.get("shade", 1))
				canvas.draw_rect(rect, soot_deep if shade == 0 else soot_core)
			for entry in spray_list:
				var srect: Rect2 = entry["rect"]
				canvas.draw_rect(srect, soot_core)
			if dust_col.a > 0.02:
				for hrect in sheen_list:
					canvas.draw_rect(hrect, dust_col)


func _draw_dynamic_fx(canvas: Node2D) -> void:
	if _arena_poly.size() >= 8:
		var center := ARENA_RECT.get_center()
		# Warm flickering torchlight pools cast from the 4 chamfered wall braziers
		for idx in [1, 3, 5, 7]:
			var a: Vector2 = _arena_poly[idx]
			var b: Vector2 = _arena_poly[(idx + 1) % _arena_poly.size()]
			var mid := (a + b) * 0.5
			var inward := (center - mid).normalized()
			var flicker := 0.86 + 0.14 * sin(_torch_time * 9.5 + float(idx) * 2.1) + 0.06 * sin(_torch_time * 23.0 + float(idx))
			var light_center := mid + inward * 14.0
			canvas.draw_circle(light_center, 76.0 * flicker, Color(0.96, 0.46, 0.12, 0.055 * flicker))
			canvas.draw_circle(light_center, 42.0 * flicker, Color(1.0, 0.56, 0.16, 0.085 * flicker))
			canvas.draw_circle(light_center, 18.0 * flicker, Color(1.0, 0.72, 0.26, 0.12 * flicker))

		# Subtle Blood Moon crimson aura when Special Floor Event is active
		if _blood_moon_active:
			var bm_pulse := 0.55 + 0.45 * sin(_torch_time * 4.2)
			canvas.draw_colored_polygon(_arena_poly, Color(0.55, 0.04, 0.08, 0.09 + 0.05 * bm_pulse))
			if _closed_arena_poly.size() >= 9:
				canvas.draw_polyline(_closed_arena_poly, Color(0.95, 0.14, 0.22, 0.35 + 0.25 * bm_pulse), 3.0)

		# Corner iron torch sconces with live flickering flames
		for idx in [1, 3, 5, 7]:
			var a: Vector2 = _arena_poly[idx]
			var b: Vector2 = _arena_poly[(idx + 1) % _arena_poly.size()]
			var mid := (a + b) * 0.5
			var flicker := 0.85 + 0.15 * sin(_torch_time * 13.0 + float(idx) * 1.7)
			canvas.draw_circle(mid, 6.2, Color(0.06, 0.05, 0.06, 0.95))
			canvas.draw_circle(mid, 4.6, Color(0.28, 0.24, 0.22, 1.0))
			canvas.draw_circle(mid + Vector2(0, -1.0), 3.6 * flicker, Color(0.95, 0.36, 0.10, 0.92))
			canvas.draw_circle(mid + Vector2(0, -1.5), 2.1 * flicker, Color(1.0, 0.78, 0.28, 0.96))

	# Wall impact molten spark pulses
	for f in _wall_flashes:
		var ratio := clampf(float(f["life"]) / float(f["max_life"]), 0.0, 1.0)
		var pos: Vector2 = f["pos"]
		var tan_v: Vector2 = f["tangent"]
		var norm: Vector2 = f["normal"]
		var col: Color = f["color"]
		var span := lerpf(48.0, 18.0, ratio)
		var glow := col
		glow.a = ratio * 0.52
		canvas.draw_line(pos - tan_v * span, pos + tan_v * span, glow, 10.0 * ratio)
		var core := Color(1.0, 0.94, 0.78, ratio * 0.96)
		canvas.draw_line(pos - tan_v * (span * 0.65), pos + tan_v * (span * 0.65), core, 3.2 * ratio)
		canvas.draw_arc(pos + norm * 2.0, lerpf(28.0, 4.0, ratio), 0.0, TAU, 18, glow, 2.2)


class _ArenaDecalLayer extends Node2D:
	var owner_arena: Node = null

	func _draw() -> void:
		if owner_arena != null and owner_arena.has_method("_draw_decals"):
			owner_arena.call("_draw_decals", self)


class _ArenaFxLayer extends Node2D:
	var owner_arena: Node = null

	func _draw() -> void:
		if owner_arena != null and owner_arena.has_method("_draw_dynamic_fx"):
			owner_arena.call("_draw_dynamic_fx", self)


class _TempBumper extends StaticBody2D:
	var _tex: Texture2D = null
	var _duration: float = 14.0
	var _is_layout: bool = false
	var _age: float = 0.0
	var _pulse: float = 0.0
	var _radius: float = 15.0
	var _visual_scale: float = 1.0
	var _spawn_tween: Tween = null

	func configure(tex: Texture2D, duration: float, is_layout: bool = false) -> void:
		_tex = tex
		_duration = duration
		_is_layout = is_layout
		_radius = 16.0 if is_layout else 15.0
		collision_layer = 1
		collision_mask = 0
		add_to_group("walls")
		add_to_group("bumper")
		z_index = 6

		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = _radius
		shape.shape = circle
		add_child(shape)

		scale = Vector2.ONE
		if is_inside_tree():
			_visual_scale = 0.1
			_spawn_tween = create_tween()
			if _spawn_tween != null:
				_spawn_tween.tween_property(self, "_visual_scale", 1.12, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				_spawn_tween.tween_property(self, "_visual_scale", 1.0, 0.08)
		else:
			_visual_scale = 1.0

	func pulse_impact() -> void:
		if is_instance_valid(_spawn_tween):
			_spawn_tween.kill()
		_pulse = 1.0
		_visual_scale = 1.25
		queue_redraw()

	func _process(delta: float) -> void:
		_age += delta
		var needs_redraw := absf(_visual_scale - 1.0) > 0.002
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 5.0)
			_visual_scale = lerpf(_visual_scale, 1.0, clampf(delta * 16.0, 0.0, 1.0))
			if _pulse <= 0.0:
				_visual_scale = 1.0
			needs_redraw = true
		if needs_redraw:
			queue_redraw()
		if _duration > 0.0:
			if _age >= _duration:
				queue_free()
				return
			if _duration - _age < 1.2:
				modulate.a = 0.45 + 0.55 * absf(sin(_age * 14.0))

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_visual_scale, _visual_scale))
		var glow_col := Color(0.98, 0.72, 0.22, 0.30 + _pulse * 0.58) if _is_layout else Color(0.28, 0.95, 1.0, 0.35 + _pulse * 0.55)
		draw_circle(Vector2.ZERO, _radius + 3.0 + _pulse * 4.0, glow_col)
		if _tex != null and not _is_layout:
			var sz := _tex.get_size()
			var tint := Color.WHITE.lerp(Color(1.4, 1.5, 1.6), _pulse)
			draw_texture(_tex, -sz * 0.5, tint)
		else:
			var pts := PackedVector2Array()
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + PI / 8.0
				pts.append(Vector2.from_angle(ang) * _radius)
			var base_fill := Color(0.22, 0.18, 0.20) if _is_layout else Color(0.20, 0.28, 0.42)
			var flash_fill := Color(1.0, 0.86, 0.42) if _is_layout else Color(0.7, 0.98, 1.0)
			var rim_col := Color(0.96, 0.74, 0.26) if _is_layout else Color(0.32, 0.96, 1.0)
			draw_colored_polygon(pts, base_fill.lerp(flash_fill, _pulse))
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, rim_col, 2.2)
			draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.92, 0.62) if _is_layout else Color(0.85, 1.0, 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _CursedAltar extends Node2D:
	var _entities_root: Node = null
	var _on_consumed: Callable
	var _tex: Texture2D = null
	var _age: float = 0.0
	var _warn_cd: float = 0.0
	var _consumed: bool = false
	var _player_near: bool = false

	func configure(entities_root: Node, on_consumed: Callable, tex: Texture2D = null) -> void:
		_entities_root = entities_root
		_on_consumed = on_consumed
		_tex = tex
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 5

	func _physics_process(delta: float) -> void:
		if _consumed:
			return
		_age += delta
		if _warn_cd > 0.0:
			_warn_cd = maxf(0.0, _warn_cd - delta)
		queue_redraw()

		var tree := get_tree()
		if tree == null:
			return
		var player := tree.get_first_node_in_group("player")
		if player == null or not is_instance_valid(player) or not (player is Node2D):
			_player_near = false
			return
		var p2d := player as Node2D
		var dist := p2d.global_position.distance_to(global_position)
		_player_near = dist <= 68.0
		if dist <= 24.0:
			var cur_hp := int(player.get("hp")) if "hp" in player else RunManager.current_hp
			var max_hp := int(player.get("max_hp")) if "max_hp" in player else RunManager.max_hp
			if cur_hp <= 1:
				if _warn_cd <= 0.0:
					_warn_cd = 1.4
					if VFXManager != null and VFXManager.has_method("spawn_damage_number"):
						VFXManager.spawn_damage_number(global_position + Vector2(0.0, -26.0), "NEED >1 HP!", Color(1.0, 0.42, 0.42), false)
				return
			_consumed = true
			var new_hp := cur_hp - 1
			if "hp" in player:
				player.set("hp", new_hp)
			RunManager.current_hp = new_hp
			RunManager.max_hp = max_hp
			RunManager.hp_changed.emit(new_hp, max_hp)
			RunManager.add_run_shards(20)
			if AudioManager != null and AudioManager.has_method("play_player_hurt"):
				AudioManager.play_player_hurt()
			if VFXManager != null:
				VFXManager.trigger_hitstop(0.05)
				VFXManager.add_camera_shake(0.36, Vector2.UP)
				if VFXManager.has_method("spawn_shockwave_ring"):
					VFXManager.spawn_shockwave_ring(global_position, 72.0, Color(0.96, 0.22, 0.34), 0.32, 0.0, false)
				VFXManager.spawn_burst(global_position, Color(0.96, 0.18, 0.34), 20, 180.0, Vector2.ZERO, 360.0)
				VFXManager.spawn_burst(global_position, Color(1.0, 0.82, 0.32), 10, 145.0, Vector2.UP, 150.0)
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -26.0), "BLOOD PACT! -1 HP", Color(1.0, 0.32, 0.42), true)
			var drop_root := _entities_root if is_instance_valid(_entities_root) else get_tree().current_scene
			if drop_root != null:
				Pickup.spawn_into(drop_root, global_position, "fusion_core", 1.0)
			if _on_consumed.is_valid():
				_on_consumed.call()
			queue_free()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_age * 3.8)
		var flicker := 0.86 + 0.14 * sin(_age * 11.5) + 0.06 * sin(_age * 23.0)
		var sigil_boost := 0.22 if _player_near else 0.0

		# 1. Grounded elliptical crypt shadow & carved occult blood-hexagram floor sigil
		draw_set_transform(Vector2(0.0, 10.0), 0.0, Vector2(1.0, 0.52))
		draw_circle(Vector2.ZERO, 24.0, Color(0.02, 0.015, 0.025, 0.62))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Warm crimson-amber ritual brazier pool on the stone floor
		draw_circle(Vector2(0.0, 2.0), 30.0 * flicker, Color(0.68, 0.08, 0.14, (0.10 + 0.05 * pulse + sigil_boost * 0.4) * flicker))
		draw_circle(Vector2(0.0, 1.0), 19.0 * flicker, Color(0.92, 0.22, 0.18, (0.11 + 0.05 * pulse) * flicker))

		# Carved floor hexagram (perspective-flattened 0.72y so it lies flat on the 70-deg crypt tiles!)
		var rune_col := Color(0.84, 0.16, 0.24, 0.36 + 0.20 * pulse + sigil_boost)
		var gold_col := Color(0.94, 0.72, 0.28, 0.26 + 0.14 * pulse + sigil_boost * 0.5)
		draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.72))
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 28, rune_col, 1.3)
		draw_arc(Vector2.ZERO, 20.5, 0.0, TAU, 24, gold_col, 1.0)
		var rot := _age * 0.35
		for tri in range(2):
			var base_a := rot + float(tri) * (PI / 3.0)
			var tpts := PackedVector2Array()
			for v in range(4):
				var ang := base_a + float(v % 3) * (TAU / 3.0)
				tpts.append(Vector2.from_angle(ang) * 20.0)
			draw_polyline(tpts, rune_col if tri == 0 else gold_col, 1.1)
		for k in range(8):
			var ang := float(k) * (TAU / 8.0) - rot * 0.5
			draw_line(Vector2.from_angle(ang) * 20.8, Vector2.from_angle(ang) * 24.2, gold_col, 1.1)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. High-craft 2x pixel-art Sacrificial Blood Reliquary sprite (68x68 @ 0.5x = 34x34 world)
		if _tex != null:
			var sz := _tex.get_size() * 0.5
			draw_texture_rect(_tex, Rect2(-sz * 0.5 + Vector2(0.0, -2.0), sz), false, Color.WHITE)
		else:
			# Crisp multi-step pixel-snapped obsidian & bone fallback if texture missing
			draw_rect(Rect2(-15, -8, 30, 20), Color(0.09, 0.08, 0.12))
			draw_rect(Rect2(-13, -10, 26, 16), Color(0.18, 0.16, 0.22))
			draw_rect(Rect2(-8, -6, 16, 8), Color(0.68, 0.10, 0.16))

		# 3. Twin flickering candle halos on the rear corners (-7, -14) & (+7, -14)
		for cx_c in [-7.0, 7.0]:
			var cf := 0.85 + 0.15 * sin(_age * 14.0 + cx_c)
			var cpos := Vector2(cx_c, -14.0)
			draw_circle(cpos, 5.5 * cf, Color(1.0, 0.52, 0.16, 0.20 * cf))
			draw_rect(Rect2(roundf(cpos.x - 1.0), roundf(cpos.y - 1.0), 2.0, 2.0), Color(1.0, 0.90, 0.52, 0.92))

		# 4. Levitating faceted Blood-Ruby Relic hovering above the chalice bowl
		var bob := sin(_age * 3.2) * 2.2
		var gem_c := Vector2(0.0, -7.5 + bob)
		draw_circle(gem_c, 6.2 + pulse * 1.4, Color(0.96, 0.16, 0.28, 0.22 + 0.12 * pulse))
		var diamond_outer := PackedVector2Array([
			gem_c + Vector2(0.0, -5.0),
			gem_c + Vector2(3.6, 0.0),
			gem_c + Vector2(0.0, 5.0),
			gem_c + Vector2(-3.6, 0.0),
		])
		var diamond_inner := PackedVector2Array([
			gem_c + Vector2(0.0, -3.2),
			gem_c + Vector2(2.1, 0.0),
			gem_c + Vector2(0.0, 3.2),
			gem_c + Vector2(-2.1, 0.0),
		])
		draw_colored_polygon(diamond_outer, Color(0.48, 0.05, 0.10, 0.96))
		draw_colored_polygon(diamond_inner, Color(0.98, 0.24, 0.36, 0.98))
		draw_polyline(PackedVector2Array([diamond_outer[0], diamond_outer[1], diamond_outer[2], diamond_outer[3], diamond_outer[0]]), Color(1.0, 0.82, 0.36, 0.88), 1.1)
		draw_rect(Rect2(roundf(gem_c.x - 1.0), roundf(gem_c.y - 2.0), 2.0, 2.0), Color(1.0, 0.95, 0.90, 0.95))

		# 5. Rising pixel-snapped crimson soul embers
		for i in range(4):
			var m_t := fmod(_age * 0.65 + float(i) * 0.25, 1.0)
			var mx := roundf(sin(_age * 2.4 + float(i) * 1.9) * 8.0)
			var my := roundf(-2.0 - m_t * 20.0)
			var mcol := Color(1.0, 0.78, 0.32, (1.0 - m_t) * 0.82) if i == 0 else Color(0.98, 0.22, 0.34, (1.0 - m_t) * 0.85)
			draw_rect(Rect2(mx, my, 2.0, 2.0), mcol)

		# 6. Crisp proximity Blood-Pact plaque when player approaches
		if _player_near:
			var font := ThemeDB.fallback_font
			if font != null:
				var label := "BLOOD PACT • -1 HP"
				var fsize := 7
				var tsize := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				var bx := -tsize.x * 0.5
				var by := -25.0
				draw_rect(Rect2(bx - 3.0, by - tsize.y + 1.0, tsize.x + 6.0, tsize.y + 2.0), Color(0.06, 0.04, 0.07, 0.88))
				draw_rect(Rect2(bx - 3.0, by + 2.0, tsize.x + 6.0, 1.0), Color(0.94, 0.24, 0.34, 0.85))
				draw_string(font, Vector2(bx, by), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1.0, 0.84, 0.42, 0.96))
