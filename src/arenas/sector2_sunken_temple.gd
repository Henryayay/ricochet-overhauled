class_name Sector2SunkenTemple
extends Node2D

## Sector 2: Sunken Temple (Dragon-Spout Aqueduct & Tidal Pillars)
## Features recessed shallow aqueduct channels (Hydro-Skim + Soak) and
## rising/sinking Stone Pillar Bumpers that phase cleanly through Raised -> Sinking -> Submerged -> Rising.

const ARENA_RECT := Rect2(16.0, 44.0, 328.0, 560.0)
const CHAMFER_SIZE := 34.0
const WALL_THICKNESS := 48.0
const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

# Aqueduct water channels matching the Dragon-Spout Sunken Temple courtyard layout
const WATER_RECTS: Array[Rect2] = [
	Rect2(166.0, 48.0, 28.0, 178.0),   # North Dragon-Spout Feeder Canal
	Rect2(60.0, 128.0, 240.0, 24.0),   # Upper Horizontal Sluice Crossing
	Rect2(26.0, 236.0, 24.0, 212.0),   # West Recessed Drainage Channel
	Rect2(310.0, 236.0, 24.0, 212.0),  # East Recessed Drainage Channel
	Rect2(166.0, 412.0, 28.0, 178.0),  # South Sluice Spillway
]
const BAGUA_POOL_CENTER := Vector2(180.0, 320.0)
const BAGUA_POOL_INNER_R := 32.0
const BAGUA_POOL_OUTER_R := 58.0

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
var _anim_time: float = 0.0
var _fx_redraw_accum: float = 0.0
var _decal_redraw_accum: float = 0.0
var _decal_layer: _ArenaDecalLayer = null
var _fx_layer: _ArenaFxLayer = null
var _closed_arena_poly: PackedVector2Array = PackedVector2Array()

var _floor_tex: Texture2D = null
var _wall_tex: Texture2D = null
var _pillar_raised_tex: Texture2D = null
var _pillar_cracked_tex: Texture2D = null
var _pillar_submerged_tex: Texture2D = null
var _shrine_altar_tex: Texture2D = null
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

	_bumpers_root = Node2D.new()
	_bumpers_root.name = "TempBumpers"
	add_child(_bumpers_root)

	_layout_bumpers_root = Node2D.new()
	_layout_bumpers_root.name = "LayoutBumpers"
	add_child(_layout_bumpers_root)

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
	_floor_tex = lib.call("get_tile_texture", "floor_z2")
	_wall_tex = lib.call("get_tile_texture", "wall_z2")
	_pillar_raised_tex = lib.call("get_tile_frame", "pillar_z2", 0)
	_pillar_cracked_tex = lib.call("get_tile_frame", "pillar_z2", 1)
	_pillar_submerged_tex = lib.call("get_tile_texture", "pillar_submerged_z2")
	_shrine_altar_tex = lib.call("get_tile_texture", "sunken_shrine_altar")
	_arena_backdrop_tex = lib.call("get_background_texture", "sector2_arena")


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
	_anim_time += delta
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

	_fx_redraw_accum += delta
	if not _wall_flashes.is_empty() or _fx_redraw_accum >= 0.055:
		_fx_redraw_accum = 0.0
		if _fx_layer != null:
			_fx_layer.queue_redraw()


func is_point_in_water(world_pos: Vector2) -> bool:
	var lp := to_local(world_pos)
	for rect in WATER_RECTS:
		if rect.has_point(lp):
			return true
	var d := lp.distance_to(BAGUA_POOL_CENTER)
	return d >= BAGUA_POOL_INNER_R and d <= BAGUA_POOL_OUTER_R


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
				if b is Node2D and world_cand.distance_to(b.global_position) < 42.0:
					near_bumper = true
					break
		if not near_bumper:
			for lpos in _layout_bumper_positions:
				if world_cand.distance_to(lpos) < 44.0:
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
	if _pillar_raised_tex == null:
		_load_tile_textures()
	var pillar := _TidalPillar.new()
	pillar.global_position = clamp_point_inside_arena(world_pos, 32.0)
	if _bumpers_root != null:
		_bumpers_root.add_child(pillar)
	else:
		add_child(pillar)
	pillar.configure(_pillar_raised_tex, _pillar_cracked_tex, _pillar_submerged_tex, duration, false, 0.0, self)
	_push_player_out_of_bumper(pillar.global_position, 16.0)
	return pillar


func _push_player_out_of_bumper(bumper_pos: Vector2, bumper_radius: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var p := tree.get_first_node_in_group("player")
	if not is_instance_valid(p) or not (p is Node2D):
		return
	var p2d := p as Node2D
	var min_dist := bumper_radius + 14.0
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
	if _bumpers_root != null:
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
		"dragon_gates":
			return "Dragon Sluice Gates"
		"lotus_ring":
			return "Bagua Lotus Pillars"
		"sunken_colonnade":
			return "Tidal Colonnade"
		"bagua_quartet":
			return "Bagua Quartet"
		"jade_cross":
			return "Jade Sanctuary Cross"
		"twin_pillars":
			return "Twin Tidal Pillars"
		"diamond_vault":
			return "Bagua Quartet"
		"funnel_gates":
			return "Dragon Sluice Gates"
		"cross_bastion":
			return "Jade Sanctuary Cross"
		"prism_triad":
			return "Tidal Colonnade"
		_:
			return "Aqueduct Courtyard"


func apply_arena_layout(layout_id: String) -> String:
	if _pillar_raised_tex == null:
		_load_tile_textures()
	_layout_bumper_positions.clear()
	if _layout_bumpers_root != null:
		for child in _layout_bumpers_root.get_children():
			child.queue_free()

	var pts: Array[Vector2] = []
	match layout_id:
		"dragon_gates", "funnel_gates":
			pts = [Vector2(96.0, 200.0), Vector2(264.0, 200.0), Vector2(118.0, 398.0), Vector2(242.0, 398.0)]
		"lotus_ring", "twin_pillars":
			pts = [Vector2(106.0, 320.0), Vector2(254.0, 320.0)]
		"sunken_colonnade", "prism_triad":
			pts = [Vector2(180.0, 210.0), Vector2(104.0, 385.0), Vector2(256.0, 385.0)]
		"bagua_quartet", "diamond_vault":
			pts = [Vector2(114.0, 208.0), Vector2(246.0, 208.0), Vector2(114.0, 424.0), Vector2(246.0, 424.0)]
		"jade_cross", "cross_bastion":
			pts = [Vector2(180.0, 320.0), Vector2(104.0, 188.0), Vector2(256.0, 188.0)]
		_:
			pts = [Vector2(112.0, 260.0), Vector2(248.0, 260.0)]

	for i in range(pts.size()):
		var clamped := clamp_point_inside_arena(pts[i], 36.0)
		_layout_bumper_positions.append(clamped)
		var pillar := _TidalPillar.new()
		pillar.global_position = clamped
		if _layout_bumpers_root != null:
			_layout_bumpers_root.add_child(pillar)
		else:
			add_child(pillar)
		# Stagger tidal rising/sinking phase per pillar so rebound lanes continuously evolve
		var phase_offset := float(i) * 2.75
		pillar.configure(_pillar_raised_tex, _pillar_cracked_tex, _pillar_submerged_tex, -1.0, true, phase_offset, self)
		_push_player_out_of_bumper(clamped, 17.0)

	return get_layout_display_name(layout_id)


func spawn_cursed_altar(world_pos: Vector2, entities_root: Node = null) -> Node2D:
	return spawn_sunken_shrine(world_pos, entities_root)


func spawn_sunken_shrine(world_pos: Vector2, entities_root: Node = null) -> Node2D:
	if _event_props_root == null:
		_event_props_root = Node2D.new()
		_event_props_root.name = "EventProps"
		add_child(_event_props_root)
	var clamped := clamp_point_inside_arena(world_pos, 38.0)
	_cursed_altar_pos = clamped
	var shrine := _SunkenShrine.new()
	shrine.global_position = clamped
	if _shrine_altar_tex == null:
		_load_tile_textures()
	shrine.configure(entities_root, func() -> void: _cursed_altar_pos = Vector2(-999.0, -999.0), _shrine_altar_tex)
	_event_props_root.add_child(shrine)
	return shrine


func add_floor_scorch(world_pos: Vector2, radius: float = 10.0, tint: Color = Color(0.22, 0.72, 0.76), _hit_dir: Vector2 = Vector2.ZERO) -> void:
	var lp := to_local(world_pos).round()
	_floor_scorches.append({
		"pos": lp,
		"radius": radius,
		"color": tint,
		"age": 0.0,
		"fading": false,
		"fade_alpha": 1.0,
	})
	while _floor_scorches.size() > 28:
		_floor_scorches.remove_at(0)
	if _decal_layer != null:
		_decal_layer.queue_redraw()


func flash_wall_impact(world_pos: Vector2, normal: Vector2, tint: Color = Color(0.28, 0.94, 0.90)) -> void:
	var lp := to_local(world_pos)
	var norm := normal.normalized() if normal.length_squared() > 0.001 else Vector2.UP
	var tan_v := Vector2(-norm.y, norm.x)
	_wall_flashes.append({
		"pos": lp,
		"normal": norm,
		"tangent": tan_v,
		"color": tint,
		"life": 0.24,
		"max_life": 0.24,
	})
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func _draw() -> void:
	var bg_rect := Rect2(-128.0, -256.0, 616.0, 1152.0)
	if _wall_tex != null:
		var wall_pts := PackedVector2Array([
			bg_rect.position,
			Vector2(bg_rect.end.x, bg_rect.position.y),
			bg_rect.end,
			Vector2(bg_rect.position.x, bg_rect.end.y),
		])
		var wall_uv := PackedVector2Array([wall_pts[0] / 32.0, wall_pts[1] / 32.0, wall_pts[2] / 32.0, wall_pts[3] / 32.0])
		draw_polygon(wall_pts, PackedColorArray([Color(0.36, 0.42, 0.40, 1.0)]), wall_uv, _wall_tex)
	else:
		draw_rect(bg_rect, Color(0.05, 0.12, 0.13, 1.0))

	if _arena_backdrop_tex != null:
		draw_texture_rect(_arena_backdrop_tex, Rect2(0.0, 0.0, 360.0, 640.0), false, Color.WHITE)
		return

	if _arena_poly.size() >= 8:
		if _floor_tex != null:
			var uvs := PackedVector2Array()
			for pt in _arena_poly:
				uvs.append(pt / 32.0)
			draw_polygon(_arena_poly, PackedColorArray([Color(0.84, 0.90, 0.86, 1.0)]), uvs, _floor_tex)
		else:
			draw_colored_polygon(_arena_poly, Color(0.14, 0.20, 0.19, 1.0))


func _draw_decals(canvas: Node2D) -> void:
	for sc in _floor_scorches:
		var pos: Vector2 = sc.get("pos", Vector2.ZERO)
		var r: float = float(sc.get("radius", 9.0))
		var col: Color = sc.get("color", Color(0.24, 0.80, 0.82))
		var fa: float = float(sc.get("fade_alpha", 1.0))
		col.a = 0.28 * fa
		canvas.draw_circle(pos, r, col)
		canvas.draw_arc(pos, r * 1.15, 0.0, TAU, 16, Color(0.55, 0.96, 0.94, 0.22 * fa), 1.0)


func _draw_dynamic_fx(canvas: Node2D) -> void:
	# 1. Delicate animated water shimmer ripples strictly aligned with bg_sector2_arena.png's painted canals!
	var canal_paths: Array[Array] = [
		[Vector2(130.0, 82.0), Vector2(130.0, 114.0), Vector2(84.0, 162.0), Vector2(84.0, 476.0), Vector2(130.0, 524.0), Vector2(130.0, 588.0)],
		[Vector2(230.0, 82.0), Vector2(230.0, 114.0), Vector2(276.0, 162.0), Vector2(276.0, 476.0), Vector2(230.0, 524.0), Vector2(230.0, 588.0)],
	]
	for path_pts in canal_paths:
		var seg_phase := fmod(_anim_time * 32.0, 44.0)
		for s_idx in range(path_pts.size() - 1):
			var p0: Vector2 = path_pts[s_idx]
			var p1: Vector2 = path_pts[s_idx + 1]
			var seg_len := p0.distance_to(p1)
			if seg_len < 4.0:
				continue
			var dir := (p1 - p0) / seg_len
			var d := seg_phase
			while d < seg_len - 4.0:
				var sp := p0 + dir * d
				canvas.draw_line(sp, sp + dir * 5.0, Color(0.72, 0.98, 0.96, 0.34), 1.3)
				d += 44.0

	# Subtle animated foam rings at the two dragon spout waterfalls
	var spout_p := 0.5 + 0.5 * sin(_anim_time * 5.5)
	for sx in [130.0, 230.0]:
		canvas.draw_arc(Vector2(sx, 96.0), 5.0 + spout_p * 3.0, 0.0, TAU, 14, Color(0.80, 1.0, 0.98, 0.28 * (1.0 - spout_p * 0.4)), 1.2)

	# Bagua circular basin gentle surface sparkle
	var ring_pulse := 0.5 + 0.5 * sin(_anim_time * 2.8)
	canvas.draw_arc(Vector2(180.0, 312.0), 44.0, _anim_time * 0.6, _anim_time * 0.6 + 1.1, 14, Color(0.75, 1.0, 0.98, 0.22 + 0.10 * ring_pulse), 1.3)
	canvas.draw_arc(Vector2(180.0, 312.0), 44.0, _anim_time * 0.6 + PI, _anim_time * 0.6 + PI + 1.1, 14, Color(0.75, 1.0, 0.98, 0.22 + 0.10 * ring_pulse), 1.3)

	# 2. Warm flickering amber corner temple lantern glow pools matching bg_sector2_arena.png lanterns!
	for lpos in [Vector2(72.0, 86.0), Vector2(288.0, 86.0), Vector2(72.0, 558.0), Vector2(288.0, 558.0)]:
		var flicker := 0.88 + 0.12 * sin(_anim_time * 7.2 + lpos.x * 0.05 + lpos.y * 0.03)
		canvas.draw_circle(lpos, 40.0 * flicker, Color(1.0, 0.68, 0.28, 0.065 * flicker))
		canvas.draw_circle(lpos, 16.0 * flicker, Color(1.0, 0.84, 0.44, 0.11 * flicker))

	if _arena_poly.size() >= 8:
		if _blood_moon_active:
			var bm_pulse := 0.55 + 0.45 * sin(_anim_time * 4.2)
			canvas.draw_colored_polygon(_arena_poly, Color(0.10, 0.52, 0.58, 0.10 + 0.05 * bm_pulse))
			if _closed_arena_poly.size() >= 9:
				canvas.draw_polyline(_closed_arena_poly, Color(0.28, 0.96, 0.90, 0.38 + 0.24 * bm_pulse), 2.8)

	# 3. Wall impact jade ripple pulses
	for f in _wall_flashes:
		var ratio := clampf(float(f["life"]) / float(f["max_life"]), 0.0, 1.0)
		var pos: Vector2 = f["pos"]
		var tan_v: Vector2 = f["tangent"]
		var norm: Vector2 = f["normal"]
		var col: Color = f["color"]
		var span := lerpf(46.0, 16.0, ratio)
		var glow := col
		glow.a = ratio * 0.52
		canvas.draw_line(pos - tan_v * span, pos + tan_v * span, glow, 9.0 * ratio)
		canvas.draw_line(pos - tan_v * (span * 0.65), pos + tan_v * (span * 0.65), Color(0.88, 1.0, 0.98, ratio * 0.95), 3.0 * ratio)
		canvas.draw_arc(pos + norm * 2.0, lerpf(26.0, 4.0, ratio), 0.0, TAU, 18, glow, 2.0)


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


class _TidalPillar extends StaticBody2D:
	enum PillarState { RAISED, SINKING, SUBMERGED, RISING }

	const CYCLE_PERIOD := 11.0
	const T_RAISED_END := 5.6
	const T_SINK_END := 7.1
	const T_SUBMERGED_END := 9.8

	var _raised_tex: Texture2D = null
	var _cracked_tex: Texture2D = null
	var _submerged_tex: Texture2D = null
	var _duration: float = 14.0
	var _is_layout: bool = false
	var _phase_offset: float = 0.0
	var _age: float = 0.0
	var _pulse: float = 0.0
	var _radius: float = 16.0
	var _visual_scale: float = 1.0
	var _state: PillarState = PillarState.RAISED
	var _col_shape: CollisionShape2D = null
	var _arena_owner: Sector2SunkenTemple = null
	var _spawn_tween: Tween = null

	func configure(
		raised_tex: Texture2D,
		cracked_tex: Texture2D,
		submerged_tex: Texture2D,
		duration: float,
		is_layout: bool,
		phase_offset: float,
		arena_owner: Sector2SunkenTemple
	) -> void:
		_raised_tex = raised_tex
		_cracked_tex = cracked_tex
		_submerged_tex = submerged_tex
		_duration = duration
		_is_layout = is_layout
		_phase_offset = phase_offset
		_arena_owner = arena_owner
		_radius = 16.5 if is_layout else 15.0

		collision_layer = 1
		collision_mask = 0
		add_to_group("walls")
		add_to_group("bumper")
		add_to_group("pillar")
		z_index = 6

		_col_shape = CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = _radius
		_col_shape.shape = circle
		add_child(_col_shape)

		_visual_scale = 0.25 if is_inside_tree() else 1.0
		if is_inside_tree():
			_spawn_tween = create_tween()
			if _spawn_tween != null:
				_spawn_tween.tween_property(self, "_visual_scale", 1.12, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				_spawn_tween.tween_property(self, "_visual_scale", 1.0, 0.08)

	func pulse_impact() -> void:
		if is_instance_valid(_spawn_tween):
			_spawn_tween.kill()
		_pulse = 1.0
		_visual_scale = 1.24
		queue_redraw()

	func _set_solid(active: bool) -> void:
		collision_layer = 1 if active else 0
		if _col_shape != null:
			_col_shape.disabled = not active
		if active:
			if not is_in_group("walls"):
				add_to_group("walls")
			if not is_in_group("bumper"):
				add_to_group("bumper")
			if _arena_owner != null:
				_arena_owner._push_player_out_of_bumper(global_position, _radius)
		else:
			if is_in_group("walls"):
				remove_from_group("walls")
			if is_in_group("bumper"):
				remove_from_group("bumper")

	func _process(delta: float) -> void:
		_age += delta
		if _duration > 0.0 and _age >= _duration:
			queue_free()
			return

		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 5.0)
			_visual_scale = lerpf(_visual_scale, 1.0, clampf(delta * 16.0, 0.0, 1.0))

		if _is_layout:
			var cycle_t := fmod(_age + _phase_offset, CYCLE_PERIOD)
			var next_state := PillarState.RISING
			if cycle_t < T_RAISED_END:
				next_state = PillarState.RAISED
			elif cycle_t < T_SINK_END:
				next_state = PillarState.SINKING
			elif cycle_t < T_SUBMERGED_END:
				next_state = PillarState.SUBMERGED
			if next_state != _state:
				_state = next_state
				_set_solid(_state == PillarState.RAISED or _state == PillarState.SINKING)
				if _state == PillarState.RAISED:
					_pulse = 0.75
					_visual_scale = 1.15
		queue_redraw()

	func _draw() -> void:
		if _state == PillarState.SUBMERGED:
			if _submerged_tex != null:
				var sz := _submerged_tex.get_size() * 0.5
				draw_texture_rect(_submerged_tex, Rect2(-sz * 0.5, sz), false, Color(0.85, 0.98, 1.0, 0.85))
			else:
				draw_circle(Vector2.ZERO, _radius * 0.85, Color(0.16, 0.45, 0.52, 0.7))
			var rip := 0.5 + 0.5 * sin(_age * 5.0)
			draw_arc(Vector2.ZERO, _radius + rip * 4.0, 0.0, TAU, 24, Color(0.55, 0.98, 0.96, 0.35), 1.1)
			return

		var draw_scale := Vector2(_visual_scale, _visual_scale)
		var jitter := Vector2.ZERO
		if _state == PillarState.SINKING:
			jitter = Vector2(sin(_age * 42.0) * 1.1, cos(_age * 36.0) * 0.8)
		elif _state == PillarState.RISING:
			draw_scale *= 0.82
			jitter = Vector2(0.0, 2.0)

		draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.48))
		draw_circle(Vector2.ZERO, _radius + 3.0, Color(0.02, 0.04, 0.05, 0.55))
		draw_set_transform(jitter, 0.0, draw_scale)

		var tex := _cracked_tex if (_state == PillarState.SINKING and _cracked_tex != null) else _raised_tex
		if tex != null:
			var sz := tex.get_size() * 0.5
			var tint := Color(0.76, 0.98, 1.0, 0.85) if _state == PillarState.RISING else Color.WHITE
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
		else:
			draw_circle(Vector2.ZERO, _radius, Color(0.42, 0.40, 0.34))
			draw_arc(Vector2.ZERO, _radius - 2.0, 0.0, TAU, 20, Color(0.24, 0.90, 0.88), 1.6)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _state == PillarState.SINKING:
			var warn := 0.4 + 0.6 * absf(sin(_age * 10.0))
			draw_arc(Vector2.ZERO, _radius + 3.0, 0.0, TAU, 24, Color(1.0, 0.72, 0.24, warn), 1.4)
		elif _state == PillarState.RISING:
			draw_arc(Vector2.ZERO, _radius + 4.0, 0.0, TAU, 24, Color(0.32, 0.96, 0.94, 0.72), 1.5)
		elif _pulse > 0.02:
			draw_arc(Vector2.ZERO, _radius + (1.0 - _pulse) * 10.0, 0.0, TAU, 20, Color(0.45, 0.98, 0.96, _pulse), 2.0)


class _SunkenShrine extends Node2D:
	var _entities_root: Node = null
	var _on_consumed: Callable
	var _tex: Texture2D = null
	var _age: float = 0.0
	var _consumed: bool = false
	var _player_near: bool = false

	func configure(entities_root: Node, on_consumed: Callable, tex: Texture2D = null) -> void:
		_entities_root = entities_root
		_on_consumed = on_consumed
		_tex = tex
		z_index = 5

	func _process(delta: float) -> void:
		if _consumed:
			return
		_age += delta
		var tree := get_tree()
		if tree == null:
			queue_redraw()
			return
		var p := tree.get_first_node_in_group("player")
		if is_instance_valid(p) and (p is Node2D):
			var dist := global_position.distance_to((p as Node2D).global_position)
			_player_near = dist <= 46.0
			var spd := 0.0
			if "velocity" in p:
				spd = Vector2(p.get("velocity")).length()
			if dist <= 22.0 and spd >= 140.0 and RunManager.current_hp > 1:
				_consumed = true
				if p.has_method("take_damage"):
					p.call("take_damage", 1, global_position)
				if VFXManager != null:
					VFXManager.spawn_shockwave_ring(global_position, 82.0, Color(0.28, 0.94, 0.90), 0.34, 0.0, false)
					VFXManager.spawn_burst(global_position, Color(0.45, 1.0, 0.95), 14, 155.0, Vector2.UP, 160.0)
					VFXManager.spawn_damage_number(global_position + Vector2(0.0, -24.0), "TIDE OFFERING!", Color(0.36, 0.96, 0.94), true)
				var drop_root := _entities_root if is_instance_valid(_entities_root) else get_tree().current_scene
				if drop_root != null:
					Pickup.spawn_into(drop_root, global_position, "fusion_core", 1.0)
				if _on_consumed.is_valid():
					_on_consumed.call()
				queue_free()
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_age * 3.5)
		draw_set_transform(Vector2(0.0, 9.0), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 24.0, Color(0.02, 0.04, 0.05, 0.58))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 28, Color(0.24, 0.92, 0.88, 0.35 + 0.25 * pulse), 1.4)

		if _tex != null:
			var sz := _tex.get_size() * 0.5
			draw_texture_rect(_tex, Rect2(-sz * 0.5 + Vector2(0.0, -2.0), sz), false, Color.WHITE)
		else:
			draw_rect(Rect2(-14, -10, 28, 20), Color(0.22, 0.48, 0.46))

		var gem_c := Vector2(0.0, -8.0 + sin(_age * 3.2) * 2.0)
		draw_circle(gem_c, 6.0 + pulse * 1.2, Color(0.28, 0.96, 0.92, 0.28))
		draw_circle(gem_c, 3.2, Color(0.80, 1.0, 0.98, 0.96))

		if _player_near:
			var font := ThemeDB.fallback_font
			if font != null:
				var label := "TIDE SHRINE • -1 HP"
				var fsize := 7
				var tsize := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				var bx := -tsize.x * 0.5
				var by := -25.0
				draw_rect(Rect2(bx - 3.0, by - tsize.y + 1.0, tsize.x + 6.0, tsize.y + 2.0), Color(0.03, 0.08, 0.10, 0.9))
				draw_string(font, Vector2(bx, by), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.45, 0.98, 0.95, 0.98))
