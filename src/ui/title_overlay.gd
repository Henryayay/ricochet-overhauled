class_name TitleOverlay
extends CanvasLayer

## Atmospheric HD Front Page for Ricochet Zero (360x640 logical portrait, layer = 36).
## Features animated ember ambience, an arcane geometric crest, Cinzel title lockup,
## optional best-floor pill, and clean Start/Continue, Settings, and Reset Save actions.

signal play_requested
signal settings_requested
signal reset_save_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _root: Control
var _ember_bg: _EmberBackdrop
var _content_vbox: VBoxContainer
var _top_sp: Control
var _bot_sp: Control
var _progress_pill: PanelContainer
var _progress_lbl: Label
var _play_btn: Button
var _settings_btn: Button
var _reset_btn: Button
var _pulse_time: float = 0.0


class _EmberBackdrop extends Control:
	var _t: float = 0.0
	var _embers: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP
		_rng.seed = 40771
		for _i in range(28):
			_embers.append({
				"x": _rng.randf_range(10.0, 350.0),
				"y": _rng.randf_range(0.0, 640.0),
				"vy": _rng.randf_range(14.0, 36.0),
				"sway": _rng.randf_range(6.0, 18.0),
				"phase": _rng.randf_range(0.0, TAU),
				"radius": _rng.randf_range(1.1, 2.5),
				"warm": _rng.randf() > 0.25,
			})

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dt := clampf(delta, 0.0, 0.05)
		_t += dt
		var h := size.y if size.y > 1.0 else 640.0
		for e in _embers:
			e["y"] = float(e["y"]) - float(e["vy"]) * dt
			if float(e["y"]) < -12.0:
				e["y"] = h + 12.0
				e["x"] = _rng.randf_range(14.0, 346.0)
		queue_redraw()

	func _draw() -> void:
		var w := size.x if size.x > 1.0 else 360.0
		var h := size.y if size.y > 1.0 else 640.0
		# Smooth layered obsidian atmosphere (zero horizontal seam lines)
		draw_rect(Rect2(0, 0, w, h), UITheme.BG_DEEP)
		for g_idx in range(5):
			var r_top := 110.0 + float(g_idx) * 58.0
			draw_circle(Vector2(w * 0.5, 118.0), r_top, Color(0.11, 0.08, 0.19, 0.055 - float(g_idx) * 0.009))
			var r_bot := 95.0 + float(g_idx) * 56.0
			draw_circle(Vector2(w * 0.5, h + 30.0), r_bot, Color(0.32, 0.10, 0.05, 0.065 - float(g_idx) * 0.011))

		# Subtle concentric glow halos behind title crest
		var crest_c := Vector2(w * 0.5, h * 0.335)
		var pulse := 0.5 + 0.5 * sin(_t * 1.9)
		for i in range(4):
			var r := 48.0 + float(i) * 34.0 + pulse * 4.0
			var a := 0.075 - float(i) * 0.016
			draw_circle(crest_c, r, Color(0.92, 0.58, 0.20, maxf(a, 0.01)))

		# Crisp arcane diamond crest behind logo
		var d_outer := 74.0
		var d_inner := 56.0
		var pts_outer := PackedVector2Array([
			crest_c + Vector2(0, -d_outer),
			crest_c + Vector2(d_outer * 0.78, 0),
			crest_c + Vector2(0, d_outer),
			crest_c + Vector2(-d_outer * 0.78, 0),
			crest_c + Vector2(0, -d_outer),
		])
		var pts_inner := PackedVector2Array([
			crest_c + Vector2(0, -d_inner),
			crest_c + Vector2(d_inner * 0.78, 0),
			crest_c + Vector2(0, d_inner),
			crest_c + Vector2(-d_inner * 0.78, 0),
			crest_c + Vector2(0, -d_inner),
		])
		draw_polyline(pts_outer, Color(0.91, 0.74, 0.33, 0.16 + pulse * 0.06), 1.2, true)
		draw_polyline(pts_inner, Color(0.91, 0.36, 0.17, 0.14 + pulse * 0.05), 1.0, true)

		# Subtle ricochet trajectory hairline accent
		draw_line(
			Vector2(28.0, crest_c.y + 76.0),
			crest_c + Vector2(-24.0, -34.0),
			Color(0.33, 0.84, 0.95, 0.08),
			1.0,
			true
		)
		draw_line(
			crest_c + Vector2(-24.0, -34.0),
			Vector2(w - 28.0, crest_c.y - 62.0),
			Color(0.91, 0.74, 0.33, 0.10),
			1.0,
			true
		)

		# Rising ambient embers
		for e in _embers:
			var y: float = float(e["y"])
			var x: float = float(e["x"]) + sin(_t * 1.4 + float(e["phase"])) * float(e["sway"])
			var alpha: float = clampf(sin(clampf(y / h, 0.0, 1.0) * PI) * (0.45 + 0.35 * sin(_t * 3.5 + float(e["phase"]))), 0.04, 0.85)
			var col: Color = Color(1.0, 0.62, 0.24, alpha) if bool(e["warm"]) else Color(0.98, 0.84, 0.44, alpha)
			var rad: float = float(e["radius"])
			draw_circle(Vector2(x, y), rad * 2.2, Color(col.r, col.g, col.b, alpha * 0.22))
			draw_circle(Vector2(x, y), rad, col)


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
	visible = true
	if _root != null:
		_root.visible = true
	set_process(true)
	if _content_vbox != null:
		_content_vbox.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_content_vbox, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func hide_title() -> void:
	visible = false
	if _root != null:
		_root.visible = false
	set_process(false)


func refresh_meta_display() -> void:
	var has_prog := MetaManager.has_any_progress()
	if _play_btn != null:
		_play_btn.text = "CONTINUE" if has_prog else "START GAME"
	if _reset_btn != null:
		_reset_btn.visible = has_prog
	if _progress_pill != null and _progress_lbl != null:
		if MetaManager.best_wave > 0 or MetaManager.total_runs > 0:
			_progress_pill.visible = true
			_progress_lbl.text = "Best Floor F%d  •  %d %s" % [
				MetaManager.best_wave,
				MetaManager.total_runs,
				"Run" if MetaManager.total_runs == 1 else "Runs",
			]
		else:
			_progress_pill.visible = false


func _process(delta: float) -> void:
	if not visible or _play_btn == null:
		return
	_pulse_time += clampf(delta, 0.0, 0.05)
	if not bool(_play_btn.get_meta("_spring_hover", false)):
		var s := 1.0 + sin(_pulse_time * 3.0) * 0.012
		_play_btn.pivot_offset = _play_btn.size * 0.5
		_play_btn.scale = Vector2(s, s)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	_ember_bg = _EmberBackdrop.new()
	_ember_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_ember_bg)

	_content_vbox = VBoxContainer.new()
	_content_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_content_vbox.add_theme_constant_override("separation", 0)
	_content_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_content_vbox)

	# Upper visual spacer
	_top_sp = Control.new()
	_top_sp.custom_minimum_size = Vector2(0, 146)
	_top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(_top_sp)

	# Bold Pixelated Arcade Title Lockup (no tagline clutter)
	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 6)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(title_box)

	var title_top := Label.new()
	title_top.text = "RICOCHET"
	title_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_arcade_logo_label(title_top, 28, UITheme.GOLD_BRIGHT)
	title_box.add_child(title_top)

	var zero_row := HBoxContainer.new()
	zero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	zero_row.add_theme_constant_override("separation", 10)
	zero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(zero_row)

	var wing_l := ColorRect.new()
	wing_l.custom_minimum_size = Vector2(44, 2)
	wing_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wing_l.color = Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.72)
	wing_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zero_row.add_child(wing_l)

	var title_bot := Label.new()
	title_bot.text = "ZERO"
	title_bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_arcade_logo_label(title_bot, 22, UITheme.EMBER_BRIGHT)
	zero_row.add_child(title_bot)

	var wing_r := ColorRect.new()
	wing_r.custom_minimum_size = Vector2(44, 2)
	wing_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wing_r.color = Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.72)
	wing_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zero_row.add_child(wing_r)

	# Optional progress pill
	var pill_wrap := CenterContainer.new()
	pill_wrap.custom_minimum_size = Vector2(0, 40)
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(pill_wrap)

	_progress_pill = PanelContainer.new()
	UITheme.apply_surface_style(_progress_pill, "pill", 5, 12, 4, UITheme.GOLD)
	_progress_pill.visible = false
	pill_wrap.add_child(_progress_pill)

	_progress_lbl = Label.new()
	UITheme.apply_arcade_sub_label(_progress_lbl, 12, UITheme.TEXT_PRIMARY)
	_progress_pill.add_child(_progress_lbl)

	# Middle breathing room
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(mid_sp)

	# Clean Vertical Menu Stack
	var menu_center := CenterContainer.new()
	menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(menu_center)

	var menu_vbox := VBoxContainer.new()
	menu_vbox.custom_minimum_size = Vector2(246, 0)
	menu_vbox.add_theme_constant_override("separation", 11)
	menu_center.add_child(menu_vbox)

	_play_btn = Button.new()
	_play_btn.text = "START GAME"
	_play_btn.custom_minimum_size = Vector2(246, 48)
	UITheme.apply_button_style(_play_btn, "ember", Color(1.0, 0.97, 0.92), 14, 10)
	_play_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		play_requested.emit()
	)
	menu_vbox.add_child(_play_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "SETTINGS"
	_settings_btn.custom_minimum_size = Vector2(246, 42)
	UITheme.apply_button_style(_settings_btn, "iron", UITheme.TEXT_PRIMARY, 12, 10)
	_settings_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		settings_requested.emit()
	)
	menu_vbox.add_child(_settings_btn)

	_reset_btn = Button.new()
	_reset_btn.text = "RESET SAVE"
	_reset_btn.custom_minimum_size = Vector2(246, 36)
	UITheme.apply_button_style(_reset_btn, "ghost", Color(0.92, 0.56, 0.58), 11, 10)
	_reset_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		reset_save_requested.emit()
	)
	menu_vbox.add_child(_reset_btn)

	# Bottom breathing room
	_bot_sp = Control.new()
	_bot_sp.custom_minimum_size = Vector2(0, 62)
	_bot_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(_bot_sp)


func _layout_for_viewport() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var insets := UITheme.get_safe_insets(vp)
	if _top_sp != null:
		_top_sp.custom_minimum_size = Vector2(0.0, 146.0 + insets.x)
	if _bot_sp != null:
		_bot_sp.custom_minimum_size = Vector2(0.0, 62.0 + insets.y)
