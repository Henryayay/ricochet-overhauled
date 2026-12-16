class_name TitleOverlay
extends CanvasLayer

## 1:1 Pixel-Arcade Front Page for Ricochet Zero (360x640 logical portrait, layer = 36).
## Matches the reference composition:
## - Cosmic indigo-navy sky with rotating sunburst rays, nebula dust, and twinkling stars
## - Animated electric-cyan ricochet laser firing from Vael's blade behind RICOCHET ZERO
## - Levitating sandstone rune pedestal with Aqua Slime, Torin (left), Vael (right), & 2 Shadow Bats
## - 3D-extruded RICOCHET ZERO pixel logo with sweeping specular sheen & corner star glints
## - Crisp 3D pixel-beveled START GAME, SETTINGS, and RESET SAVE buttons

signal play_requested
signal settings_requested
signal reset_save_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

const TITLE_LOGO_PATH := "res://assets/ui/title_logo.png"
const TITLE_PEDESTAL_PATH := "res://assets/ui/title_pedestal.png"
const TITLE_SLIME_PATH := "res://assets/ui/title_slime.png"
const BTN_RED_PATH := "res://assets/ui/title_btn_red.png"
const BTN_INDIGO_PATH := "res://assets/ui/title_btn_indigo.png"
const BTN_SLATE_PATH := "res://assets/ui/title_btn_slate.png"

var _root: Control
var _backdrop: _CosmicBackdrop
var _laser_layer: _RicochetLaserLayer
var _stage_ctrl: Control
var _pedestal_sprite: TextureRect
var _slime_sprite: AnimatedSprite2D
var _torin_sprite: AnimatedSprite2D
var _vael_sprite: AnimatedSprite2D
var _bat_left: AnimatedSprite2D
var _bat_right: AnimatedSprite2D
var _logo_holder: Control
var _logo_tex_rect: TextureRect
var _logo_sheen: _LogoSheenOverlay
var _progress_lbl: Label
var _btn_stack: VBoxContainer
var _play_btn: Button
var _settings_btn: Button
var _reset_btn: Button

var _anim_t: float = 0.0
var _beam_intro_t: float = 0.45


class _CosmicBackdrop extends Control:
	var _t: float = 0.0
	var _stars: Array[Dictionary] = []
	var _motes: Array[Dictionary] = []
	var _streak_timer: float = 1.6
	var _streak: Dictionary = {}
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP
		_rng.seed = 90421
		for _i in range(74):
			_stars.append({
				"x": _rng.randf_range(6.0, 354.0),
				"y": _rng.randf_range(6.0, 634.0),
				"phase": _rng.randf_range(0.0, TAU),
				"speed": _rng.randf_range(1.6, 4.2),
				"size": _rng.randf_range(0.9, 1.8),
				"sparkle": _rng.randf() < 0.22,
				"tint": _rng.randi() % 3,
			})
		for _j in range(22):
			_motes.append({
				"x": _rng.randf_range(44.0, 316.0),
				"y": _rng.randf_range(290.0, 445.0),
				"vy": _rng.randf_range(8.0, 18.0),
				"phase": _rng.randf_range(0.0, TAU),
				"rad": _rng.randf_range(1.0, 2.0),
			})

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dt := clampf(delta, 0.0, 0.05)
		_t += dt
		for m in _motes:
			m["y"] = float(m["y"]) - float(m["vy"]) * dt
			if float(m["y"]) < 268.0:
				m["y"] = 438.0
				m["x"] = _rng.randf_range(54.0, 306.0)
		if _streak.is_empty():
			_streak_timer -= dt
			if _streak_timer <= 0.0:
				_streak_timer = _rng.randf_range(2.8, 5.2)
				var sx := _rng.randf_range(40.0, 260.0)
				var sy := _rng.randf_range(24.0, 210.0)
				_streak = {"p0": Vector2(sx, sy), "dir": Vector2(-0.85, 0.52).normalized(), "t": 0.0, "dur": 0.42}
		else:
			_streak["t"] = float(_streak["t"]) + dt
			if float(_streak["t"]) >= float(_streak["dur"]):
				_streak.clear()
		queue_redraw()

	func _draw() -> void:
		var w := size.x if size.x > 1.0 else 360.0
		var h := size.y if size.y > 1.0 else 640.0

		# 1. Deep indigo-navy cosmic vertical sky gradient
		var bands := 14
		for i in range(bands):
			var y0 := h * float(i) / float(bands)
			var y1 := h * float(i + 1) / float(bands)
			var t := float(i) / float(bands - 1)
			var col := Color(0.09, 0.09, 0.21).lerp(Color(0.16, 0.14, 0.34), sin(t * PI))
			if t > 0.72:
				col = col.lerp(Color(0.11, 0.10, 0.22), (t - 0.72) / 0.28)
			draw_rect(Rect2(0.0, y0, w, y1 - y0 + 1.0), col)

		# 2. Soft cosmic center nebula & lower-corner purple/teal dust clouds
		var center := Vector2(w * 0.5, h * 0.42)
		draw_circle(center, 165.0, Color(0.22, 0.22, 0.48, 0.28))
		draw_circle(center, 105.0, Color(0.24, 0.30, 0.58, 0.20))
		draw_circle(Vector2(36.0, h * 0.80), 120.0, Color(0.18, 0.36, 0.44, 0.16))
		draw_circle(Vector2(w - 28.0, h * 0.84), 135.0, Color(0.32, 0.16, 0.38, 0.20))

		# 3. Slowly rotating radial sunburst beams fanning out from center
		var ray_count := 20
		var rot := _t * 0.045
		for i in range(ray_count):
			if i % 2 != 0:
				continue
			var a0 := rot + float(i) * (TAU / float(ray_count))
			var a1 := a0 + (TAU / float(ray_count)) * 0.48
			var p1 := center + Vector2.from_angle(a0) * 520.0
			var p2 := center + Vector2.from_angle(a1) * 520.0
			draw_colored_polygon(PackedVector2Array([center, p1, p2]), Color(0.04, 0.04, 0.12, 0.26))

		# 4. Twinkling pixel/dot stars & 4-point sparkles
		for st in _stars:
			var tw := 0.38 + 0.62 * (0.5 + 0.5 * sin(_t * float(st["speed"]) + float(st["phase"])))
			var pos := Vector2(float(st["x"]) * (w / 360.0), float(st["y"]) * (h / 640.0))
			var tint_idx := int(st["tint"])
			var scol := Color(0.95, 0.97, 1.0, tw)
			if tint_idx == 1:
				scol = Color(1.0, 0.88, 0.44, tw)
			elif tint_idx == 2:
				scol = Color(0.55, 0.94, 1.0, tw)
			var r := float(st["size"])
			draw_circle(pos, r, scol)
			if bool(st["sparkle"]) and tw > 0.72:
				var fl := r * 2.8
				draw_line(pos - Vector2(fl, 0.0), pos + Vector2(fl, 0.0), Color(scol.r, scol.g, scol.b, tw * 0.7), 1.0)
				draw_line(pos - Vector2(0.0, fl), pos + Vector2(0.0, fl), Color(scol.r, scol.g, scol.b, tw * 0.7), 1.0)

		# 5. Subtle shooting star streak
		if not _streak.is_empty():
			var p0: Vector2 = _streak["p0"]
			var sdir: Vector2 = _streak["dir"]
			var st_t := clampf(float(_streak["t"]) / maxf(float(_streak["dur"]), 0.01), 0.0, 1.0)
			var head := p0 + sdir * (st_t * 110.0)
			var tail := head - sdir * 26.0
			var sa := sin(st_t * PI)
			draw_line(tail, head, Color(0.76, 0.96, 1.0, sa * 0.85), 1.6)
			draw_circle(head, 1.8, Color(1.0, 1.0, 1.0, sa))

		# 6. Warm golden underglow & rising dust motes around levitating pedestal
		var ped_c := Vector2(w * 0.5, h * 0.60)
		draw_set_transform(ped_c + Vector2(0.0, 32.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 136.0, Color(0.92, 0.60, 0.18, 0.09))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for m in _motes:
			var mx := float(m["x"]) + sin(_t * 2.0 + float(m["phase"])) * 4.5
			var my := float(m["y"])
			var ma := clampf(sin(clampf((440.0 - my) / 170.0, 0.0, 1.0) * PI), 0.0, 1.0) * 0.68
			draw_circle(Vector2(mx, my), float(m["rad"]), Color(1.0, 0.86, 0.42, ma))


class _RicochetLaserLayer extends Control:
	var owner_overlay: TitleOverlay = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_overlay == null:
			return
		var w := size.x if size.x > 1.0 else 360.0
		var h := size.y if size.y > 1.0 else 640.0
		var sx := w / 360.0
		var sy := h / 640.0
		var bob := sin(owner_overlay._anim_t * 2.1) * 2.4

		# Exact 1:1 bounce vertices matching the reference!
		var pts := PackedVector2Array([
			Vector2(224.0 * sx, (351.0 + bob) * sy), # P0: Vael's glowing cyan blade tip
			Vector2(304.0 * sx, 320.0 * sy),          # P1: Right-lower bounce
			Vector2(138.0 * sx, 256.0 * sy),          # P2: Mid-left bounce
			Vector2(302.0 * sx, 146.0 * sy),          # P3: Right-upper bounce below ZERO
			Vector2(-18.0 * sx, 26.0 * sy),           # P4: Exit top-left behind RICOCHET ZERO
		])

		var sweep := clampf(owner_overlay._beam_intro_t / 0.44, 0.0, 1.0)
		var draw_pts := _clip_polyline_by_fraction(pts, sweep)
		if draw_pts.size() < 2:
			return

		var pulse := 0.85 + 0.15 * sin(owner_overlay._anim_t * 9.0)
		# Multi-layer electric cyan plasma beam
		draw_polyline(draw_pts, Color(0.10, 0.86, 1.0, 0.22 * pulse), 13.0)
		draw_polyline(draw_pts, Color(0.24, 0.94, 1.0, 0.56 * pulse), 6.2)
		draw_polyline(draw_pts, Color(0.74, 0.99, 1.0, 0.94), 3.0)
		draw_polyline(draw_pts, Color(1.0, 1.0, 1.0, 0.98), 1.4)

		# Traveling energy pulse dot gliding along the zig-zag beam
		if sweep >= 0.99:
			var travel_t := fmod(owner_overlay._anim_t * 0.52, 1.0)
			var pulse_pos := _sample_polyline(pts, travel_t)
			draw_circle(pulse_pos, 6.5, Color(0.32, 0.96, 1.0, 0.55))
			draw_circle(pulse_pos, 3.0, Color.WHITE)

		# Starburst flares & tiny sparks at P0 (muzzle) and bounce vertices P1, P2, P3
		var flare_pts := [pts[0]]
		if sweep > 0.22:
			flare_pts.append(pts[1])
		if sweep > 0.48:
			flare_pts.append(pts[2])
		if sweep > 0.78:
			flare_pts.append(pts[3])

		for fi in range(flare_pts.size()):
			var fp: Vector2 = flare_pts[fi]
			var f_pulse := 0.82 + 0.18 * sin(owner_overlay._anim_t * 11.0 + float(fi) * 1.4)
			var len_h := (20.0 if fi == 0 or fi == 3 else 15.0) * f_pulse
			var len_v := (22.0 if fi == 0 or fi == 3 else 17.0) * f_pulse
			draw_circle(fp, 9.0 * f_pulse, Color(0.35, 0.96, 1.0, 0.34))
			draw_line(fp - Vector2(len_h, 0.0), fp + Vector2(len_h, 0.0), Color(0.88, 1.0, 1.0, 0.95), 2.0)
			draw_line(fp - Vector2(0.0, len_v), fp + Vector2(0.0, len_v), Color(0.88, 1.0, 1.0, 0.95), 2.0)
			draw_line(fp - Vector2(len_h * 0.55, len_v * 0.55), fp + Vector2(len_h * 0.55, len_v * 0.55), Color(0.45, 0.96, 1.0, 0.78), 1.3)
			draw_line(fp - Vector2(len_h * 0.55, -len_v * 0.55), fp + Vector2(len_h * 0.55, -len_v * 0.55), Color(0.45, 0.96, 1.0, 0.78), 1.3)
			draw_circle(fp, 3.8 * f_pulse, Color.WHITE)
			# Radiating spark specks
			for sp_i in range(4):
				var ang := owner_overlay._anim_t * 2.2 + float(sp_i) * (PI * 0.5) + float(fi)
				var sp_r := fmod(owner_overlay._anim_t * 18.0 + float(sp_i) * 4.5, 16.0) + 5.0
				var sp_pos := fp + Vector2.from_angle(ang) * sp_r
				draw_rect(Rect2(sp_pos.x - 1.0, sp_pos.y - 1.0, 2.0, 2.0), Color(1.0, 0.95, 0.65, 1.0 - (sp_r - 5.0) / 16.0))

	func _clip_polyline_by_fraction(pts: PackedVector2Array, frac: float) -> PackedVector2Array:
		if frac >= 0.999 or pts.size() < 2:
			return pts
		var total := 0.0
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		var target := total * clampf(frac, 0.0, 1.0)
		var out := PackedVector2Array([pts[0]])
		var accum := 0.0
		for i in range(pts.size() - 1):
			var sl := pts[i].distance_to(pts[i + 1])
			if accum + sl >= target:
				var seg_t := clampf((target - accum) / maxf(sl, 0.001), 0.0, 1.0)
				out.append(pts[i].lerp(pts[i + 1], seg_t))
				break
			out.append(pts[i + 1])
			accum += sl
		return out

	func _sample_polyline(pts: PackedVector2Array, frac: float) -> Vector2:
		var total := 0.0
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		var target := total * clampf(frac, 0.0, 1.0)
		var accum := 0.0
		for i in range(pts.size() - 1):
			var sl := pts[i].distance_to(pts[i + 1])
			if accum + sl >= target or i == pts.size() - 2:
				return pts[i].lerp(pts[i + 1], clampf((target - accum) / maxf(sl, 0.001), 0.0, 1.0))
			accum += sl
		return pts[0]


class _LogoSheenOverlay extends Control:
	var t: float = 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x if size.x > 1.0 else 300.0
		# Corner 4-point star sparkles matching the reference (top-left of R & bottom-right of T)
		for sp_idx in range(2):
			var pos := Vector2(18.0, 14.0) if sp_idx == 0 else Vector2(w - 18.0, 54.0)
			var tw := 0.45 + 0.55 * absf(sin(t * 2.8 + float(sp_idx) * 1.9))
			var len_s := 10.0 * tw
			draw_line(pos - Vector2(len_s, 0.0), pos + Vector2(len_s, 0.0), Color(1.0, 0.96, 0.72, tw), 1.4)
			draw_line(pos - Vector2(0.0, len_s), pos + Vector2(0.0, len_s), Color(1.0, 0.96, 0.72, tw), 1.4)
			draw_circle(pos, 2.2 * tw, Color.WHITE)


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_for_viewport):
		vp.size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()
	call_deferred("_layout_for_viewport")
	refresh_meta_display()


func show_title() -> void:
	refresh_meta_display()
	_beam_intro_t = 0.45
	visible = true
	if _root != null:
		_root.visible = true
	set_process(true)
	if _root != null:
		_root.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_root, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func hide_title() -> void:
	visible = false
	if _root != null:
		_root.visible = false
	set_process(false)


func refresh_meta_display() -> void:
	var has_prog := MetaManager.has_any_progress()
	if _play_btn != null:
		_play_btn.text = "START GAME"
	if _reset_btn != null:
		_reset_btn.visible = true
		_reset_btn.disabled = not has_prog
		_reset_btn.modulate = Color.WHITE if has_prog else Color(0.80, 0.82, 0.88, 0.68)
	if _progress_lbl != null:
		if MetaManager.best_wave > 0 or MetaManager.total_runs > 0:
			_progress_lbl.visible = true
			_progress_lbl.text = "BEST F%d  •  %d %s" % [
				MetaManager.best_wave,
				MetaManager.total_runs,
				"RUN" if MetaManager.total_runs == 1 else "RUNS",
			]
		else:
			_progress_lbl.visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := clampf(delta, 0.0, 0.05)
	_anim_t += dt
	if _beam_intro_t < 0.45:
		_beam_intro_t = minf(0.45, _beam_intro_t + dt)
	if _laser_layer != null:
		_laser_layer.queue_redraw()
	if _logo_sheen != null:
		_logo_sheen.t = _anim_t
		_logo_sheen.queue_redraw()

	var bob := sin(_anim_t * 2.1) * 2.4
	if _stage_ctrl != null:
		_stage_ctrl.position.y = bob
	if _logo_holder != null:
		_logo_holder.position.y = _base_logo_y() + sin(_anim_t * 1.6 + 0.8) * 1.8
	if _bat_left != null:
		_bat_left.position = _bat_left_base() + Vector2(sin(_anim_t * 2.5) * 4.5, cos(_anim_t * 3.4) * 3.5)
	if _bat_right != null:
		_bat_right.position = _bat_right_base() + Vector2(cos(_anim_t * 2.3) * 4.5, sin(_anim_t * 3.2) * 3.5)

	if _play_btn != null and not bool(_play_btn.get_meta("_spring_hover", false)):
		var s := 1.0 + sin(_anim_t * 3.2) * 0.012
		_play_btn.pivot_offset = _play_btn.size * 0.5
		_play_btn.scale = Vector2(s, s)


func _base_logo_y() -> float:
	var vp := get_viewport()
	var insets := UITheme.get_safe_insets(vp) if vp != null else Vector2.ZERO
	return 48.0 + insets.x


func _bat_left_base() -> Vector2:
	var w := _root.size.x if (_root != null and _root.size.x > 1.0) else 360.0
	var h := _root.size.y if (_root != null and _root.size.y > 1.0) else 640.0
	return Vector2(96.0 * (w / 360.0), 302.0 * (h / 640.0))


func _bat_right_base() -> Vector2:
	var w := _root.size.x if (_root != null and _root.size.x > 1.0) else 360.0
	var h := _root.size.y if (_root != null and _root.size.y > 1.0) else 640.0
	return Vector2(256.0 * (w / 360.0), 274.0 * (h / 640.0))


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# Layer 1: Cosmic Sky + Sunburst Rays + Stars
	_backdrop = _CosmicBackdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_backdrop)

	# Layer 2: Live Electric-Cyan Ricochet Laser (BEHIND Logo!)
	_laser_layer = _RicochetLaserLayer.new()
	_laser_layer.owner_overlay = self
	_laser_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_laser_layer)

	# Layer 3: Levitating Pedestal & Cast (Slime + Torin + Vael + 2 Bats)
	_stage_ctrl = Control.new()
	_stage_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage_ctrl)

	var ped_tex := SpriteLibrary._load_texture(TITLE_PEDESTAL_PATH)
	_pedestal_sprite = TextureRect.new()
	_pedestal_sprite.texture = ped_tex
	_pedestal_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pedestal_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pedestal_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_ctrl.add_child(_pedestal_sprite)

	_slime_sprite = AnimatedSprite2D.new()
	_slime_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	_slime_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_slime_sprite.sprite_frames = _build_slime_frames()
	_slime_sprite.play("idle")
	_stage_ctrl.add_child(_slime_sprite)

	_torin_sprite = AnimatedSprite2D.new()
	_torin_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	_torin_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_torin_sprite.sprite_frames = SpriteLibrary.get_hero_portrait_frames("bramble")
	_torin_sprite.flip_h = true
	if _torin_sprite.sprite_frames != null and _torin_sprite.sprite_frames.has_animation("idle"):
		_torin_sprite.play("idle")
	_stage_ctrl.add_child(_torin_sprite)

	_vael_sprite = AnimatedSprite2D.new()
	_vael_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	_vael_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vael_sprite.sprite_frames = SpriteLibrary.get_hero_portrait_frames("kip")
	_vael_sprite.flip_h = false
	if _vael_sprite.sprite_frames != null and _vael_sprite.sprite_frames.has_animation("idle"):
		_vael_sprite.play("idle")
	_stage_ctrl.add_child(_vael_sprite)

	_bat_left = AnimatedSprite2D.new()
	_bat_left.process_mode = Node.PROCESS_MODE_ALWAYS
	_bat_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bat_left.sprite_frames = SpriteLibrary.get_enemy_frames("shadow_bat")
	if _bat_left.sprite_frames != null and _bat_left.sprite_frames.has_animation("idle"):
		_bat_left.play("idle")
	_root.add_child(_bat_left)

	_bat_right = AnimatedSprite2D.new()
	_bat_right.process_mode = Node.PROCESS_MODE_ALWAYS
	_bat_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bat_right.sprite_frames = SpriteLibrary.get_enemy_frames("shadow_bat")
	_bat_right.flip_h = true
	if _bat_right.sprite_frames != null and _bat_right.sprite_frames.has_animation("idle"):
		_bat_right.play("idle")
	_root.add_child(_bat_right)

	# Layer 4: RICOCHET ZERO Pixel Logo (IN FRONT of final beam!)
	_logo_holder = Control.new()
	_logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_logo_holder)

	_logo_tex_rect = TextureRect.new()
	_logo_tex_rect.texture = SpriteLibrary._load_texture(TITLE_LOGO_PATH)
	_logo_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_holder.add_child(_logo_tex_rect)

	_logo_sheen = _LogoSheenOverlay.new()
	_logo_sheen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_holder.add_child(_logo_sheen)

	# Discreet progress whisper below pedestal (only when player has runs)
	_progress_lbl = Label.new()
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_progress_lbl, 10, Color(0.82, 0.88, 1.0, 0.78), true)
	_progress_lbl.visible = false
	_progress_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress_lbl)

	# Layer 5: Exact 3-Button Stack (START GAME, SETTINGS, RESET SAVE)
	_btn_stack = VBoxContainer.new()
	_btn_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_stack.add_theme_constant_override("separation", 10)
	_btn_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_btn_stack)

	_play_btn = Button.new()
	_play_btn.text = "START GAME"
	_play_btn.custom_minimum_size = Vector2(244, 48)
	_play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_pixel_btn_style(_play_btn, BTN_RED_PATH, Color.WHITE, 15, true)
	_play_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		play_requested.emit()
	)
	_btn_stack.add_child(_play_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "SETTINGS"
	_settings_btn.custom_minimum_size = Vector2(244, 38)
	_settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_pixel_btn_style(_settings_btn, BTN_INDIGO_PATH, Color(0.95, 0.96, 1.0), 12, false)
	_settings_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		settings_requested.emit()
	)
	_btn_stack.add_child(_settings_btn)

	_reset_btn = Button.new()
	_reset_btn.text = "RESET SAVE"
	_reset_btn.custom_minimum_size = Vector2(114, 26)
	_reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_pixel_btn_style(_reset_btn, BTN_SLATE_PATH, Color(0.76, 0.80, 0.90), 9, false)
	_reset_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		reset_save_requested.emit()
	)
	_btn_stack.add_child(_reset_btn)


func _apply_pixel_btn_style(btn: Button, tex_path: String, font_col: Color, font_size: int, is_arcade: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex := SpriteLibrary._load_texture(tex_path)
	if tex != null:
		var normal := StyleBoxTexture.new()
		normal.texture = tex
		normal.texture_margin_left = 12.0
		normal.texture_margin_right = 12.0
		normal.texture_margin_top = 12.0
		normal.texture_margin_bottom = 14.0
		var hover := normal.duplicate() as StyleBoxTexture
		hover.modulate_color = Color(1.12, 1.12, 1.12, 1.0)
		var pressed := normal.duplicate() as StyleBoxTexture
		pressed.modulate_color = Color(0.86, 0.86, 0.90, 1.0)
		var disabled := normal.duplicate() as StyleBoxTexture
		disabled.modulate_color = Color(0.70, 0.72, 0.78, 0.65)
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("disabled", disabled)

	if is_arcade:
		btn.add_theme_font_override("font", UITheme.get_arcade_logo_font())
	else:
		btn.add_theme_font_override("font", UITheme.get_ui_bold_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.92, 0.96))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.68, 0.76, 0.7))
	btn.add_theme_color_override("font_shadow_color", Color(0.06, 0.04, 0.08, 0.92))
	btn.add_theme_constant_override("shadow_offset_x", 1)
	btn.add_theme_constant_override("shadow_offset_y", 2)
	UITheme.attach_spring_button(btn, 1.03, 0.96)


func _build_slime_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 6.0)
	frames.set_animation_loop("idle", true)
	var sheet := SpriteLibrary._load_texture(TITLE_SLIME_PATH)
	if sheet != null:
		for i in range(4):
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(i * 48, 0, 48, 48)
			frames.add_frame("idle", at)
	return frames


func _layout_for_viewport() -> void:
	var vp := get_viewport()
	if vp == null or _root == null:
		return
	var r := vp.get_visible_rect().size
	var w := maxf(r.x, 360.0)
	var h := maxf(r.y, 640.0)
	var sx := w / 360.0
	var sy := h / 640.0
	var insets := UITheme.get_safe_insets(vp)

	if _logo_holder != null:
		var logo_w := minf(312.0 * sx, w - 24.0)
		var logo_h := logo_w * (248.0 / 600.0)
		_logo_holder.position = Vector2((w - logo_w) * 0.5, _base_logo_y())
		_logo_holder.size = Vector2(logo_w, logo_h)

	if _pedestal_sprite != null:
		var ped_w := 260.0 * sx
		var ped_h := 108.0 * sy
		_pedestal_sprite.position = Vector2((w - ped_w) * 0.5, 336.0 * sy)
		_pedestal_sprite.size = Vector2(ped_w, ped_h)

	if _slime_sprite != null:
		_slime_sprite.position = Vector2(86.0 * sx, 362.0 * sy)
		_slime_sprite.scale = Vector2(0.66 * sx, 0.66 * sy)

	if _torin_sprite != null:
		_torin_sprite.position = Vector2(144.0 * sx, 338.0 * sy)
		_torin_sprite.scale = Vector2(0.82 * sx, 0.82 * sy)

	if _vael_sprite != null:
		_vael_sprite.position = Vector2(202.0 * sx, 338.0 * sy)
		_vael_sprite.scale = Vector2(0.82 * sx, 0.82 * sy)

	if _bat_left != null:
		_bat_left.position = _bat_left_base()
		_bat_left.scale = Vector2(0.66 * sx, 0.66 * sy)

	if _bat_right != null:
		_bat_right.position = _bat_right_base()
		_bat_right.scale = Vector2(0.60 * sx, 0.60 * sy)

	if _progress_lbl != null:
		_progress_lbl.position = Vector2(0.0, 456.0 * sy)
		_progress_lbl.size = Vector2(w, 20.0)

	if _btn_stack != null:
		var stack_w := 250.0 * sx
		_btn_stack.position = Vector2((w - stack_w) * 0.5, minf(482.0 * sy, h - 142.0 - insets.y))
		_btn_stack.size = Vector2(stack_w, 134.0)
