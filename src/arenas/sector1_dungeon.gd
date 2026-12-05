class_name Sector1Dungeon
extends Node2D

const ARENA_RECT := Rect2(16.0, 44.0, 328.0, 580.0)
const CHAMFER_SIZE := 34.0
const WALL_THICKNESS := 48.0
const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"

var _wall_body: StaticBody2D = null
var _bumpers_root: Node2D = null
var _arena_poly: PackedVector2Array = PackedVector2Array()
var _wall_flashes: Array[Dictionary] = []
var _floor_scorches: Array[Dictionary] = []
var _torch_time: float = 0.0

var _floor_tex: Texture2D = null
var _wall_tex: Texture2D = null
var _bumper_tex: Texture2D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not is_in_group("arena"):
		add_to_group("arena")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rng.randomize()
	_arena_poly = get_arena_polygon()
	_load_tile_textures()
	_build_walls()
	_bumpers_root = get_node_or_null("TempBumpers")
	if _bumpers_root == null:
		_bumpers_root = Node2D.new()
		_bumpers_root.name = "TempBumpers"
		add_child(_bumpers_root)
	queue_redraw()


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
	for i in range(_wall_flashes.size() - 1, -1, -1):
		var f: Dictionary = _wall_flashes[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			_wall_flashes.remove_at(i)
	queue_redraw()


func add_floor_scorch(world_pos: Vector2, radius: float = 10.0, tint: Color = Color(0.55, 0.14, 0.12)) -> void:
	var lp := to_local(world_pos)
	_floor_scorches.append({
		"pos": lp,
		"r": radius,
		"col": tint,
	})
	while _floor_scorches.size() > 26:
		_floor_scorches.remove_at(0)
	queue_redraw()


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
	queue_redraw()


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
				if b is Node2D and world_cand.distance_to(b.global_position) < 38.0:
					near_bumper = true
					break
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
	return bumper


func clear_temp_bumpers() -> void:
	_floor_scorches.clear()
	if _bumpers_root == null:
		return
	for child in _bumpers_root.get_children():
		child.queue_free()


func _draw() -> void:
	# 1. Outer weathered dark crypt masonry backdrop
	if _wall_tex != null:
		var wall_uv := PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(360.0 / 32.0, 0.0),
			Vector2(360.0 / 32.0, 640.0 / 32.0),
			Vector2(0.0, 640.0 / 32.0),
		])
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(360, 0), Vector2(360, 640), Vector2(0, 640)]),
			PackedColorArray([Color(0.76, 0.72, 0.68, 1.0)]),
			wall_uv,
			_wall_tex
		)
	else:
		draw_rect(Rect2(0, 0, 360, 640), Color(0.07, 0.065, 0.075, 1.0))

	# 2. Chamfered octagonal weathered stone floor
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

		# Gritty battle scorch & blood-ash floor scars from defeated foes
		for sc in _floor_scorches:
			var sp: Vector2 = sc["pos"]
			var sr: float = float(sc["r"])
			var scol: Color = sc["col"]
			draw_circle(sp, sr * 1.15, Color(0.04, 0.03, 0.035, 0.42))
			draw_circle(sp, sr * 0.72, Color(scol.r * 0.45, scol.g * 0.22, scol.b * 0.20, 0.34))

		# 4. Warm flickering torchlight pools cast from the 4 chamfered wall braziers
		for idx in [1, 3, 5, 7]:
			var a: Vector2 = _arena_poly[idx]
			var b: Vector2 = _arena_poly[(idx + 1) % _arena_poly.size()]
			var mid := (a + b) * 0.5
			var inward := (center - mid).normalized()
			var flicker := 0.86 + 0.14 * sin(_torch_time * 9.5 + float(idx) * 2.1) + 0.06 * sin(_torch_time * 23.0 + float(idx))
			var light_center := mid + inward * 14.0
			draw_circle(light_center, 76.0 * flicker, Color(0.96, 0.46, 0.12, 0.055 * flicker))
			draw_circle(light_center, 42.0 * flicker, Color(1.0, 0.56, 0.16, 0.085 * flicker))
			draw_circle(light_center, 18.0 * flicker, Color(1.0, 0.72, 0.26, 0.12 * flicker))

		# 5. Heavy iron & weathered stone beveled perimeter rim
		var closed := _arena_poly.duplicate()
		closed.append(_arena_poly[0])
		draw_polyline(closed, Color(0.03, 0.025, 0.03, 0.98), 8.0)
		draw_polyline(closed, Color(0.24, 0.22, 0.23, 1.0), 4.5)
		draw_polyline(closed, Color(0.46, 0.38, 0.32, 0.72), 1.5)

		# Corner iron torch sconces with live flickering flames
		for idx in [1, 3, 5, 7]:
			var a: Vector2 = _arena_poly[idx]
			var b: Vector2 = _arena_poly[(idx + 1) % _arena_poly.size()]
			var mid := (a + b) * 0.5
			var flicker := 0.85 + 0.15 * sin(_torch_time * 13.0 + float(idx) * 1.7)
			draw_circle(mid, 6.2, Color(0.06, 0.05, 0.06, 0.95))
			draw_circle(mid, 4.6, Color(0.28, 0.24, 0.22, 1.0))
			draw_circle(mid + Vector2(0, -1.0), 3.6 * flicker, Color(0.95, 0.36, 0.10, 0.92))
			draw_circle(mid + Vector2(0, -1.5), 2.1 * flicker, Color(1.0, 0.78, 0.28, 0.96))

	# 6. Wall impact molten spark pulses
	for f in _wall_flashes:
		var ratio := clampf(float(f["life"]) / float(f["max_life"]), 0.0, 1.0)
		var pos: Vector2 = f["pos"]
		var tan_v: Vector2 = f["tangent"]
		var norm: Vector2 = f["normal"]
		var col: Color = f["color"]
		var span := lerpf(48.0, 18.0, ratio)
		var glow := col
		glow.a = ratio * 0.52
		draw_line(pos - tan_v * span, pos + tan_v * span, glow, 10.0 * ratio)
		var core := Color(1.0, 0.94, 0.78, ratio * 0.96)
		draw_line(pos - tan_v * (span * 0.65), pos + tan_v * (span * 0.65), core, 3.2 * ratio)
		draw_arc(pos + norm * 2.0, lerpf(28.0, 4.0, ratio), 0.0, TAU, 18, glow, 2.2)


class _TempBumper extends StaticBody2D:
	var _tex: Texture2D = null
	var _duration: float = 14.0
	var _age: float = 0.0
	var _pulse: float = 0.0
	var _radius: float = 15.0

	func configure(tex: Texture2D, duration: float) -> void:
		_tex = tex
		_duration = duration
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

		if is_inside_tree():
			scale = Vector2(0.1, 0.1)
			var tw := create_tween()
			if tw != null:
				tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(self, "scale", Vector2.ONE, 0.08)
		else:
			scale = Vector2.ONE

	func pulse_impact() -> void:
		_pulse = 1.0
		scale = Vector2(1.25, 1.25)
		queue_redraw()

	func _process(delta: float) -> void:
		_age += delta
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 5.0)
			scale = scale.lerp(Vector2.ONE, clampf(delta * 16.0, 0.0, 1.0))
			queue_redraw()
		if _duration > 0.0:
			if _age >= _duration:
				queue_free()
				return
			if _duration - _age < 1.2:
				modulate.a = 0.45 + 0.55 * absf(sin(_age * 14.0))

	func _draw() -> void:
		var glow_col := Color(0.28, 0.95, 1.0, 0.35 + _pulse * 0.55)
		draw_circle(Vector2.ZERO, _radius + 3.0 + _pulse * 4.0, glow_col)
		if _tex != null:
			var sz := _tex.get_size()
			var tint := Color.WHITE.lerp(Color(1.4, 1.5, 1.6), _pulse)
			draw_texture(_tex, -sz * 0.5, tint)
		else:
			var pts := PackedVector2Array()
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + PI / 8.0
				pts.append(Vector2.from_angle(ang) * _radius)
			draw_colored_polygon(pts, Color(0.20, 0.28, 0.42).lerp(Color(0.7, 0.98, 1.0), _pulse))
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, Color(0.32, 0.96, 1.0), 2.0)
			draw_circle(Vector2.ZERO, 4.5, Color(0.85, 1.0, 1.0))
