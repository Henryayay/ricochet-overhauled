class_name HubOverlay
extends CanvasLayer

## Connected Tabbed Hub for Ricochet Zero (360x640 logical portrait, layer = 34).
## Persistent slim Top Bar (Back to Title, Shards, BP, Best Floor, Settings) +
## Smoothly sliding 360x550 content track across 3 dedicated sections:
##   Tab 0: Heroes / Embark (Hero Spotlight, concise chips, Descend CTA)
##   Tab 1: Sanctuary (Full-bleed 20x20 interactive Town Sanctuary)
##   Tab 2: Codex (Evolutions & Apex Hybrids recipe browser)
## + Persistent slim Bottom Navigation Bar with animated gold active underline.

signal launch_requested(hero_id: String)
signal back_to_title_requested
signal settings_requested
signal sanctuary_updated

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")
const SANCTUARY_SCRIPT := preload("res://src/ui/sanctuary_overlay.gd")

const VIEW_W := 360.0
const TOP_BAR_H := 38.0
const BOT_BAR_H := 52.0
const CONTENT_H := 640.0 - TOP_BAR_H - BOT_BAR_H # 550.0

var _root: Control
var _top_safe_bg: ColorRect
var _top_bar: PanelContainer
var _bot_bar: PanelContainer
var _bot_safe_bg: ColorRect
var _tab_heroes: Control
var _tab_codex: Control
var _shards_lbl: Label
var _bp_lbl: Label
var _best_lbl: Label

var _slide_clip: Control
var _slide_track: Control
var _slide_tween: Tween = null
var _active_tab: int = 0

# Bottom Nav
var _nav_buttons: Array[Button] = []
var _nav_labels: Array[Label] = []
var _nav_indicator: ColorRect
var _sanctuary_dot: Panel

# Tab 0: Heroes
var _selected_hero_id: String = "kip"
var _hero_seg_btns: Dictionary = {} # hero_id -> Button
var _spotlight_bg: _HeroSpotlightBackdrop
var _hero_sprite: AnimatedSprite2D
var _hero_name_lbl: Label
var _hero_sub_lbl: Label
var _hero_how_lbl: Label
var _hero_chips_hbox: HBoxContainer
var _sector_1_btn: Button
var _sector_2_btn: Button
var _descend_btn: Button

# Tab 1: Sanctuary
var sanctuary_view: SanctuaryOverlay = null

# Tab 2: Codex
var _codex_filter: String = "evo" # "evo" | "apex" | "aspects"
var _codex_evo_btn: Button
var _codex_apex_btn: Button
var _codex_aspects_btn: Button
var _codex_list_vbox: VBoxContainer


class _HeroSpotlightBackdrop extends Control:
	var accent: Color = Color(0.33, 0.84, 0.95)
	var _t: float = 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += clampf(delta, 0.0, 0.05)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var pulse := 0.5 + 0.5 * sin(_t * 2.4)
		# Soft multi-ring radial hero aura behind full-body portrait
		for i in range(4):
			var r := 38.0 + float(i) * 22.0 + pulse * 3.5
			var a := 0.15 - float(i) * 0.032
			draw_circle(c + Vector2(0, -6), r, Color(accent.r, accent.g, accent.b, maxf(a, 0.015)))

		# Glowing perspective rune pedestal grounded right beneath the hero's boots
		var ped_c := c + Vector2(0, 56.0)
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		var shadow_pts := PackedVector2Array()
		for k in range(36):
			var ang := float(k) / 36.0 * TAU
			outer_pts.append(ped_c + Vector2(cos(ang) * 66.0, sin(ang) * 16.5))
			inner_pts.append(ped_c + Vector2(cos(ang) * 53.0, sin(ang) * 13.0))
			shadow_pts.append(ped_c + Vector2(cos(ang) * 48.0, sin(ang) * 11.5))
		outer_pts.append(outer_pts[0])
		inner_pts.append(inner_pts[0])
		draw_colored_polygon(shadow_pts, Color(0.02, 0.015, 0.04, 0.72))
		draw_polyline(outer_pts, Color(accent.r, accent.g, accent.b, 0.42 + pulse * 0.14), 1.6, true)
		draw_polyline(inner_pts, Color(accent.r, accent.g, accent.b, 0.22 + pulse * 0.08), 1.1, true)

		# 8 subtle rotating arcane rune notches around the pedestal ring
		for r_idx in range(8):
			var r_ang := float(r_idx) * (TAU / 8.0) + _t * 0.28
			var p0 := ped_c + Vector2(cos(r_ang) * 55.0, sin(r_ang) * 13.5)
			var p1 := ped_c + Vector2(cos(r_ang) * 64.0, sin(r_ang) * 15.8)
			draw_line(p0, p1, Color(accent.r, accent.g, accent.b, 0.36 + pulse * 0.16), 1.2, true)

		# Crisp floating 2x2 pixel motes drifting gently upward around the hero
		for m in range(6):
			var phase := fposmod(_t * 0.32 + float(m) * 0.17, 1.0)
			var mx := c.x + sin(float(m) * 2.3 + _t * 0.8) * (44.0 + float(m % 3) * 14.0)
			var my := (ped_c.y - 6.0) - phase * 118.0
			var ma := sin(phase * PI) * 0.55
			draw_rect(Rect2(Vector2(roundf(mx), roundf(my)), Vector2(2.0, 2.0)), Color(accent.r, accent.g, accent.b, ma))


func _ready() -> void:
	layer = 34
	process_mode = Node.PROCESS_MODE_ALWAYS
	_selected_hero_id = MetaManager.selected_hero_id
	if _selected_hero_id != "kip" and _selected_hero_id != "bramble":
		_selected_hero_id = "kip"
	_build_ui()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_for_viewport):
		vp.size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()
	call_deferred("_layout_for_viewport")
	visible = false
	if _root != null:
		_root.visible = false
	if _spotlight_bg != null:
		_spotlight_bg.set_process(false)


func open_hub(initial_tab: int = 0) -> void:
	_selected_hero_id = MetaManager.selected_hero_id
	if _selected_hero_id != "kip" and _selected_hero_id != "bramble":
		_selected_hero_id = "kip"
	refresh_all()
	_layout_for_viewport()
	visible = true
	if _root != null:
		_root.visible = true
	switch_tab(clampi(initial_tab, 0, 2), false)
	if _root != null:
		_root.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_root, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_hub() -> void:
	visible = false
	if _root != null:
		_root.visible = false
	if _spotlight_bg != null:
		_spotlight_bg.set_process(false)
	if sanctuary_view != null:
		sanctuary_view.deactivate_view()


func get_active_tab() -> int:
	return _active_tab


func switch_tab(tab_idx: int, animate: bool = true) -> void:
	var target := clampi(tab_idx, 0, 2)
	_active_tab = target
	_refresh_nav_styles()

	if _spotlight_bg != null:
		_spotlight_bg.set_process(visible and target == 0)
	if sanctuary_view != null:
		if target == 1:
			sanctuary_view.activate_view()
		else:
			sanctuary_view.deactivate_view()
	if target == 2:
		_rebuild_codex()
	elif target == 0:
		_refresh_hero_spotlight()

	var target_x := -float(target) * VIEW_W
	var ind_x := float(target) * (VIEW_W / 3.0) + 18.0
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()

	if not animate:
		_slide_track.position.x = target_x
		_nav_indicator.position.x = ind_x
		return

	_slide_tween = create_tween()
	_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tween.set_parallel(true)
	_slide_tween.tween_property(_slide_track, "position:x", target_x, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_nav_indicator, "position:x", ind_x, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func refresh_all() -> void:
	_refresh_top_bar()
	_refresh_hero_spotlight()
	_refresh_nav_styles()
	if _active_tab == 1 and sanctuary_view != null:
		sanctuary_view.refresh_all()
	elif _active_tab == 2:
		_rebuild_codex()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = UITheme.BG_DEEP
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(bg)

	# 0. Top Safe-Area Backdrop Extension
	_top_safe_bg = ColorRect.new()
	_top_safe_bg.position = Vector2.ZERO
	_top_safe_bg.size = Vector2(VIEW_W, 0.0)
	_top_safe_bg.color = UITheme.SURFACE_BAR
	_top_safe_bg.visible = false
	_top_safe_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_safe_bg)

	# 1. Persistent Slim Top Bar (y = 0..38)
	_build_top_bar(_root)

	# 2. Clipped Horizontal Sliding Viewport (dynamically fills tall mobile viewports)
	_slide_clip = Control.new()
	_slide_clip.position = Vector2(0, TOP_BAR_H)
	_slide_clip.size = Vector2(VIEW_W, CONTENT_H)
	_slide_clip.clip_contents = true
	_root.add_child(_slide_clip)

	_slide_track = Control.new()
	_slide_track.position = Vector2.ZERO
	_slide_track.size = Vector2(VIEW_W * 3.0, CONTENT_H)
	_slide_clip.add_child(_slide_track)

	# Tab 0: Heroes / Embark
	_tab_heroes = _build_heroes_tab()
	_tab_heroes.position = Vector2(0, 0)
	_tab_heroes.size = Vector2(VIEW_W, CONTENT_H)
	_slide_track.add_child(_tab_heroes)

	# Tab 1: Sanctuary (Full-Bleed)
	sanctuary_view = SANCTUARY_SCRIPT.new()
	sanctuary_view.name = "SanctuaryView"
	sanctuary_view.position = Vector2(VIEW_W, 0)
	sanctuary_view.size = Vector2(VIEW_W, CONTENT_H)
	sanctuary_view.sanctuary_updated.connect(func() -> void:
		_refresh_top_bar()
		_refresh_nav_styles()
		sanctuary_updated.emit()
	)
	_slide_track.add_child(sanctuary_view)

	# Tab 2: Codex
	_tab_codex = _build_codex_tab()
	_tab_codex.position = Vector2(VIEW_W * 2.0, 0)
	_tab_codex.size = Vector2(VIEW_W, CONTENT_H)
	_slide_track.add_child(_tab_codex)

	# 3. Persistent Slim Bottom Navigation Bar + Bottom Safe-Area Extension
	_build_bottom_nav(_root)

	_bot_safe_bg = ColorRect.new()
	_bot_safe_bg.position = Vector2(0.0, 640.0)
	_bot_safe_bg.size = Vector2(VIEW_W, 0.0)
	_bot_safe_bg.color = UITheme.SURFACE_BAR
	_bot_safe_bg.visible = false
	_bot_safe_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bot_safe_bg)


func _layout_for_viewport() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_h := maxf(vp.get_visible_rect().size.y, 640.0)
	var insets := UITheme.get_safe_insets(vp)
	var top_in := insets.x
	var bot_in := insets.y
	var content_h := maxf(vp_h - top_in - bot_in - TOP_BAR_H - BOT_BAR_H, 420.0)

	if _top_safe_bg != null:
		_top_safe_bg.visible = top_in > 0.5
		_top_safe_bg.size = Vector2(VIEW_W, top_in)
	if _top_bar != null:
		_top_bar.position = Vector2(0.0, top_in)
	if _slide_clip != null:
		_slide_clip.position = Vector2(0.0, top_in + TOP_BAR_H)
		_slide_clip.size = Vector2(VIEW_W, content_h)
	if _slide_track != null:
		_slide_track.size = Vector2(VIEW_W * 3.0, content_h)
	if _tab_heroes != null:
		_tab_heroes.size = Vector2(VIEW_W, content_h)
	if sanctuary_view != null:
		sanctuary_view.size = Vector2(VIEW_W, content_h)
	if _tab_codex != null:
		_tab_codex.size = Vector2(VIEW_W, content_h)
	if _bot_bar != null:
		_bot_bar.position = Vector2(0.0, top_in + TOP_BAR_H + content_h)
	if _bot_safe_bg != null:
		_bot_safe_bg.visible = bot_in > 0.5
		_bot_safe_bg.position = Vector2(0.0, top_in + TOP_BAR_H + content_h + BOT_BAR_H)
		_bot_safe_bg.size = Vector2(VIEW_W, bot_in + 4.0)


func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.position = Vector2(0, 0)
	_top_bar.size = Vector2(VIEW_W, TOP_BAR_H)
	UITheme.apply_surface_style(_top_bar, "bar_top", 0, 8, 4)
	parent.add_child(_top_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_top_bar.add_child(row)

	var back_btn := Button.new()
	back_btn.text = "‹"
	back_btn.custom_minimum_size = Vector2(28, 26)
	UITheme.apply_button_style(back_btn, "ghost", UITheme.TEXT_SECONDARY, 14, 7)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		back_to_title_requested.emit()
	)
	row.add_child(back_btn)

	# Center Currency Strip
	var curr_row := HBoxContainer.new()
	curr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	curr_row.add_theme_constant_override("separation", 10)
	row.add_child(curr_row)

	# Shards (crisp 14x14 pixel crystal icon)
	var shd_pair := HBoxContainer.new()
	shd_pair.add_theme_constant_override("separation", 4)
	curr_row.add_child(shd_pair)
	shd_pair.add_child(UITheme.make_currency_icon("shard", 14))
	_shards_lbl = Label.new()
	UITheme.apply_ui_label(_shards_lbl, 12, UITheme.GOLD_BRIGHT, true)
	shd_pair.add_child(_shards_lbl)

	# Blueprints (crisp 14x14 pixel arcane blueprint icon)
	var bp_pair := HBoxContainer.new()
	bp_pair.add_theme_constant_override("separation", 4)
	curr_row.add_child(bp_pair)
	bp_pair.add_child(UITheme.make_currency_icon("bp", 14))
	_bp_lbl = Label.new()
	UITheme.apply_ui_label(_bp_lbl, 12, UITheme.CYAN, true)
	bp_pair.add_child(_bp_lbl)

	# Best Floor
	_best_lbl = Label.new()
	UITheme.apply_ui_label(_best_lbl, 10, UITheme.TEXT_SECONDARY, true)
	curr_row.add_child(_best_lbl)

	# Settings Gear Button
	var set_btn := Button.new()
	set_btn.text = "⚙"
	set_btn.custom_minimum_size = Vector2(28, 26)
	UITheme.apply_button_style(set_btn, "ghost", UITheme.TEXT_SECONDARY, 13, 7)
	set_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		settings_requested.emit()
	)
	row.add_child(set_btn)


func _build_heroes_tab() -> Control:
	var page := Control.new()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 18)
	page.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Segmented Hero Switcher (Vael | Torin)
	var seg_wrap := PanelContainer.new()
	UITheme.apply_surface_style(seg_wrap, "subtle", 10, 4, 4)
	vbox.add_child(seg_wrap)

	var seg_row := HBoxContainer.new()
	seg_row.add_theme_constant_override("separation", 6)
	seg_wrap.add_child(seg_row)

	for hero_id in ["kip", "bramble"]:
		var hdata := DataRegistry.get_hero(hero_id)
		var hb := Button.new()
		hb.text = hdata.display_name.to_upper() if hdata != null else hero_id.to_upper()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.custom_minimum_size = Vector2(0, 34)
		hb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			_selected_hero_id = hero_id
			MetaManager.selected_hero_id = hero_id
			MetaManager.save_data()
			_refresh_hero_spotlight(true)
		)
		_hero_seg_btns[hero_id] = hb
		seg_row.add_child(hb)

	# Uncluttered Hero Spotlight Stage (no enclosing box!)
	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(0, 182)
	stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_holder.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_ui_click()
			_play_hero_ready_flourish()
	)
	vbox.add_child(stage_holder)

	_spotlight_bg = _HeroSpotlightBackdrop.new()
	_spotlight_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage_holder.add_child(_spotlight_bg)

	var sprite_center := Control.new()
	sprite_center.set_anchors_preset(Control.PRESET_CENTER)
	sprite_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_holder.add_child(sprite_center)

	_hero_sprite = AnimatedSprite2D.new()
	_hero_sprite.position = Vector2(0, -10)
	_hero_sprite.scale = Vector2(2.0, 2.0) # 80x80 chunky arcade full-body portrait @ 2x integer pixel scale (160x160 UI)
	_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero_sprite.animation_finished.connect(func() -> void:
		if _hero_sprite != null and _hero_sprite.animation == &"ready":
			if _hero_sprite.sprite_frames != null and _hero_sprite.sprite_frames.has_animation("idle"):
				_hero_sprite.play("idle")
	)
	sprite_center.add_child(_hero_sprite)

	# Hero Identity Block (Name + 1-line subtitle + 1-line how-it-works + 3 chips)
	var id_vbox := VBoxContainer.new()
	id_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	id_vbox.add_theme_constant_override("separation", 6)
	vbox.add_child(id_vbox)

	_hero_name_lbl = Label.new()
	_hero_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(_hero_name_lbl, 28, UITheme.GOLD_BRIGHT)
	id_vbox.add_child(_hero_name_lbl)

	_hero_sub_lbl = Label.new()
	_hero_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_hero_sub_lbl, 11, UITheme.CYAN, true)
	id_vbox.add_child(_hero_sub_lbl)

	_hero_how_lbl = Label.new()
	_hero_how_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_how_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(_hero_how_lbl, 12, UITheme.TEXT_SECONDARY)
	id_vbox.add_child(_hero_how_lbl)

	var chips_center := CenterContainer.new()
	chips_center.custom_minimum_size = Vector2(0, 30)
	id_vbox.add_child(chips_center)

	_hero_chips_hbox = HBoxContainer.new()
	_hero_chips_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_hero_chips_hbox.add_theme_constant_override("separation", 6)
	chips_center.add_child(_hero_chips_hbox)

	# Subtle 1-line control whisper (no bulky box!)
	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "Drag to Dash  •  Tap or Space to Brake & Fire"
	ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(ctrl_lbl, 10, UITheme.TEXT_MUTED)
	vbox.add_child(ctrl_lbl)

	# Sector Selector Row (Sector 1 vs Sector 2 Sunken Temple)
	var sector_row := HBoxContainer.new()
	sector_row.add_theme_constant_override("separation", 6)
	vbox.add_child(sector_row)

	_sector_1_btn = Button.new()
	_sector_1_btn.text = "I: RUNE PIT"
	_sector_1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sector_1_btn.custom_minimum_size = Vector2(0, 28)
	_sector_1_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		MetaManager.set_selected_sector("sector_1")
		_refresh_hero_spotlight()
	)
	sector_row.add_child(_sector_1_btn)

	_sector_2_btn = Button.new()
	_sector_2_btn.text = "II: SUNKEN TEMPLE"
	_sector_2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sector_2_btn.custom_minimum_size = Vector2(0, 28)
	_sector_2_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		if MetaManager.is_zone_2_unlocked():
			MetaManager.set_selected_sector("sector_2")
			_refresh_hero_spotlight()
	)
	sector_row.add_child(_sector_2_btn)

	# Primary Ember Embark CTA
	_descend_btn = Button.new()
	_descend_btn.text = "DESCEND"
	_descend_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.apply_button_style(_descend_btn, "ember", Color(1.0, 0.97, 0.92), 14, 10)
	_descend_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		MetaManager.selected_hero_id = _selected_hero_id
		MetaManager.save_data()
		launch_requested.emit(_selected_hero_id)
	)
	vbox.add_child(_descend_btn)

	return page


func _build_codex_tab() -> Control:
	var page := Control.new()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	page.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	# Segmented Filter (Evolutions | Apex Hybrids)
	var seg_wrap := PanelContainer.new()
	UITheme.apply_surface_style(seg_wrap, "subtle", 10, 4, 4)
	vbox.add_child(seg_wrap)

	var seg_row := HBoxContainer.new()
	seg_row.add_theme_constant_override("separation", 6)
	seg_wrap.add_child(seg_row)

	_codex_evo_btn = Button.new()
	_codex_evo_btn.text = "EVOLUTIONS (13)"
	_codex_evo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_evo_btn.custom_minimum_size = Vector2(0, 32)
	_codex_evo_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_codex_filter = "evo"
		_rebuild_codex()
	)
	seg_row.add_child(_codex_evo_btn)

	_codex_apex_btn = Button.new()
	_codex_apex_btn.text = "APEX (6)"
	_codex_apex_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_apex_btn.custom_minimum_size = Vector2(0, 32)
	_codex_apex_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_codex_filter = "apex"
		_rebuild_codex()
	)
	seg_row.add_child(_codex_apex_btn)

	_codex_aspects_btn = Button.new()
	_codex_aspects_btn.text = "ASPECTS (4)"
	_codex_aspects_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_aspects_btn.custom_minimum_size = Vector2(0, 32)
	_codex_aspects_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_codex_filter = "aspects"
		_rebuild_codex()
	)
	seg_row.add_child(_codex_aspects_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(scroll)
	vbox.add_child(scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 6)
	scroll.add_child(list_pad)

	_codex_list_vbox = VBoxContainer.new()
	_codex_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_list_vbox.add_theme_constant_override("separation", 8)
	list_pad.add_child(_codex_list_vbox)

	return page


func _build_bottom_nav(parent: Control) -> void:
	_bot_bar = PanelContainer.new()
	_bot_bar.position = Vector2(0, TOP_BAR_H + CONTENT_H)
	_bot_bar.size = Vector2(VIEW_W, BOT_BAR_H)
	UITheme.apply_surface_style(_bot_bar, "bar_bottom", 0, 0, 0)
	parent.add_child(_bot_bar)

	var nav_holder := Control.new()
	nav_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bot_bar.add_child(nav_holder)

	# Animated gold active top indicator bar
	_nav_indicator = ColorRect.new()
	_nav_indicator.size = Vector2(VIEW_W / 3.0 - 36.0, 2.0)
	_nav_indicator.position = Vector2(18.0, 0.0)
	_nav_indicator.color = UITheme.GOLD_BRIGHT
	_nav_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav_holder.add_child(_nav_indicator)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	nav_holder.add_child(row)

	var specs := [
		{"idx": 0, "label": "HEROES"},
		{"idx": 1, "label": "SANCTUARY"},
		{"idx": 2, "label": "CODEX"},
	]
	_nav_buttons.clear()
	_nav_labels.clear()
	for sp in specs:
		var idx: int = int(sp["idx"])
		var btn := Button.new()
		btn.text = ""
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			if _active_tab != idx:
				AudioManager.play_ui_click()
				switch_tab(idx, true)
		)
		UITheme.attach_spring_button(btn, 1.03, 0.96)
		row.add_child(btn)
		_nav_buttons.append(btn)

		var inner := HBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 5)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(inner)

		var lbl := Label.new()
		lbl.text = str(sp["label"])
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_arcade_sub_label(lbl, 13, UITheme.TEXT_MUTED)
		inner.add_child(lbl)
		_nav_labels.append(lbl)

		if idx == 1:
			_sanctuary_dot = UITheme.make_circle_dot(6, UITheme.GOLD_BRIGHT)
			_sanctuary_dot.visible = false
			inner.add_child(_sanctuary_dot)


# ==============================================================================
# REFRESH HELPERS
# ==============================================================================

func _refresh_top_bar() -> void:
	if _shards_lbl != null:
		_shards_lbl.text = "%d" % MetaManager.relic_shards
	if _bp_lbl != null:
		_bp_lbl.text = "%d" % MetaManager.blueprints
	if _best_lbl != null:
		_best_lbl.text = "BEST F%d" % MetaManager.best_wave


func _refresh_nav_styles() -> void:
	for i in range(_nav_labels.size()):
		var lbl := _nav_labels[i]
		var active := (i == _active_tab)
		UITheme.apply_arcade_sub_label(lbl, 13, UITheme.GOLD_BRIGHT if active else UITheme.TEXT_MUTED)
	if _sanctuary_dot != null:
		# Hide Sanctuary alert dot while already viewing the Sanctuary tab
		_sanctuary_dot.visible = (_active_tab != 1) and (MetaManager.has_any_mergeable_pair() or MetaManager.can_afford_any_action())


func _refresh_hero_spotlight(animate_pop: bool = false) -> void:
	var hero := DataRegistry.get_hero(_selected_hero_id)
	if hero == null:
		return
	var summary := DataRegistry.get_hero_summary(_selected_hero_id)

	for hid in _hero_seg_btns.keys():
		var hb: Button = _hero_seg_btns[hid]
		var is_sel := (str(hid) == _selected_hero_id)
		if is_sel:
			UITheme.apply_button_style(hb, "gold", Color(1.0, 0.98, 0.90), 11, 8)
		else:
			UITheme.apply_button_style(hb, "ghost", UITheme.TEXT_MUTED, 11, 8)

	if _spotlight_bg != null:
		_spotlight_bg.accent = hero.accent_color
		_spotlight_bg.queue_redraw()

	if _hero_sprite != null:
		var frames := SpriteLibrary.get_hero_portrait_frames(_selected_hero_id)
		var base_sc := SpriteLibrary.get_hero_portrait_scale(_selected_hero_id)
		if frames != null:
			_hero_sprite.sprite_frames = frames
			if animate_pop and frames.has_animation("ready"):
				_hero_sprite.play("ready")
			elif frames.has_animation("idle"):
				_hero_sprite.play("idle")
			elif frames.has_animation("idle_focus"):
				_hero_sprite.play("idle_focus")
		_hero_sprite.scale = Vector2(base_sc, base_sc)
		_hero_sprite.modulate = Color.WHITE
		if animate_pop and _hero_sprite.is_inside_tree():
			_play_hero_ready_flourish(false)

	_hero_name_lbl.text = hero.display_name.to_upper()
	UITheme.apply_display_label(_hero_name_lbl, 30, hero.accent_color.lightened(0.28))

	_hero_sub_lbl.text = str(summary.get("subtitle", hero.weapon_name))
	UITheme.apply_arcade_sub_label(_hero_sub_lbl, 13, UITheme.GOLD_BRIGHT)

	_hero_how_lbl.text = str(summary.get("how", ""))

	for c in _hero_chips_hbox.get_children():
		c.queue_free()
	var chips: Array = summary.get("chips", [])
	for chip_txt in chips:
		_hero_chips_hbox.add_child(UITheme.make_chip(str(chip_txt), hero.accent_color, false, 10))

	if _sector_1_btn != null and _sector_2_btn != null:
		var z2_open := MetaManager.is_zone_2_unlocked()
		var sel_sec := MetaManager.get_selected_sector_id()
		UITheme.apply_button_style(_sector_1_btn, "gold" if sel_sec == "sector_1" else "ghost", Color(1.0, 0.98, 0.90) if sel_sec == "sector_1" else UITheme.TEXT_MUTED, 10, 6)
		_sector_2_btn.disabled = not z2_open
		if not z2_open:
			_sector_2_btn.text = "II: LOCKED (F10)"
			UITheme.apply_button_style(_sector_2_btn, "ghost", UITheme.TEXT_MUTED, 10, 6)
		else:
			_sector_2_btn.text = "II: SUNKEN TEMPLE"
			UITheme.apply_button_style(_sector_2_btn, "gold" if sel_sec == "sector_2" else "ghost", Color(0.55, 0.98, 0.94) if sel_sec == "sector_2" else UITheme.TEXT_SECONDARY, 10, 6)
		if _descend_btn != null:
			_descend_btn.text = "DESCEND • SUNKEN TEMPLE" if sel_sec == "sector_2" else "DESCEND"


func _play_hero_ready_flourish(restart_anim: bool = true) -> void:
	if _hero_sprite == null or not _hero_sprite.is_inside_tree():
		return
	var base_sc := SpriteLibrary.get_hero_portrait_scale(_selected_hero_id)
	if restart_anim and _hero_sprite.sprite_frames != null and _hero_sprite.sprite_frames.has_animation("ready"):
		_hero_sprite.frame = 0
		_hero_sprite.play("ready")
	_hero_sprite.scale = Vector2(base_sc * 0.90, base_sc * 1.07)
	_hero_sprite.modulate = Color(1.22, 1.22, 1.22, 1.0)
	var tw := _hero_sprite.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_hero_sprite, "scale", Vector2(base_sc, base_sc), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hero_sprite, "modulate", Color.WHITE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _rebuild_codex() -> void:
	if _codex_list_vbox == null:
		return
	var is_apex := (_codex_filter == "apex")
	var is_aspects := (_codex_filter == "aspects")
	_codex_evo_btn.text = "EVOS (%d)" % DataRegistry.get_tier1_evolutions().size()
	_codex_apex_btn.text = "APEX (%d)" % DataRegistry.get_tier2_apex_hybrids().size()
	if _codex_aspects_btn != null:
		_codex_aspects_btn.text = "ASPECTS (%d)" % DataRegistry.get_aspect_order().size()
	UITheme.apply_button_style(_codex_evo_btn, "gold" if _codex_filter == "evo" else "ghost", Color(1.0, 0.98, 0.90) if _codex_filter == "evo" else UITheme.TEXT_MUTED, 10, 8)
	UITheme.apply_button_style(_codex_apex_btn, "ember" if is_apex else "ghost", Color(1.0, 0.98, 0.90) if is_apex else UITheme.TEXT_MUTED, 10, 8)
	if _codex_aspects_btn != null:
		UITheme.apply_button_style(_codex_aspects_btn, "iron" if is_aspects else "ghost", UITheme.CYAN if is_aspects else UITheme.TEXT_MUTED, 10, 8)

	for c in _codex_list_vbox.get_children():
		c.queue_free()

	if is_aspects:
		var intro := PanelContainer.new()
		UITheme.apply_surface_style(intro, "subtle", 6, 10, 7, UITheme.CYAN)
		var intro_lbl := Label.new()
		intro_lbl.text = "Every Rune and Passive adds 1-3 Aspect Pips. Reach 3 Pips (Tier I) and 6 Pips (Tier II) to awaken Aspect Resonances."
		intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_body_label(intro_lbl, 11, UITheme.TEXT_PRIMARY)
		intro.add_child(intro_lbl)
		_codex_list_vbox.add_child(intro)
		for aid in DataRegistry.get_aspect_order():
			_codex_list_vbox.add_child(_build_aspect_codex_card(DataRegistry.get_aspect_def(aid)))
		UITheme.animate_stagger_children(_codex_list_vbox, 0.035, 8.0, 0.14)
		return

	if is_apex and not MetaManager.are_apex_hybrids_unlocked():
		var lock_banner := PanelContainer.new()
		UITheme.apply_surface_style(lock_banner, "subtle", 6, 10, 7, UITheme.GOLD)
		var l_lbl := Label.new()
		l_lbl.text = "Unlock Apex Hybrids by upgrading Alchemist to T4 in Sanctuary."
		l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_body_label(l_lbl, 11, UITheme.GOLD_BRIGHT)
		lock_banner.add_child(l_lbl)
		_codex_list_vbox.add_child(lock_banner)

	var recipes := DataRegistry.get_tier2_apex_hybrids() if is_apex else DataRegistry.get_tier1_evolutions()
	for recipe in recipes:
		_codex_list_vbox.add_child(_build_codex_card(recipe, is_apex))

	UITheme.animate_stagger_children(_codex_list_vbox, 0.035, 8.0, 0.14)


func _build_aspect_codex_card(def: Dictionary) -> Control:
	var col: Color = def.get("color", UITheme.CYAN)
	var card := PanelContainer.new()
	UITheme.apply_surface_style(card, "accent_left", 10, 10, 9, col)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	card.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	info.add_child(top)
	var name_lbl := Label.new()
	name_lbl.text = str(def.get("name", "ASPECT")) + " ASPECT"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_arcade_sub_label(name_lbl, 14, col.lightened(0.22))
	top.add_child(name_lbl)
	top.add_child(UITheme.make_chip("3 / 6 PIPS", col, false, 8))

	var t1_lbl := Label.new()
	t1_lbl.text = "TIER I • %s: %s" % [str(def.get("t1_title", "")), str(def.get("t1_desc", ""))]
	t1_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(t1_lbl, 11, UITheme.TEXT_PRIMARY)
	info.add_child(t1_lbl)

	var t2_lbl := Label.new()
	t2_lbl.text = "TIER II • %s: %s" % [str(def.get("t2_title", "")), str(def.get("t2_desc", ""))]
	t2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(t2_lbl, 11, UITheme.GOLD_BRIGHT)
	info.add_child(t2_lbl)
	return card


func _build_codex_card(recipe: FusionRecipe, is_apex: bool) -> Control:
	var card := PanelContainer.new()
	UITheme.apply_surface_style(card, "accent_left", 10, 10, 9, recipe.accent_color)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var icon_box := UITheme.make_icon_badge(recipe.id, 0, "apex" if is_apex else "evolution", 38)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(icon_box)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hbox.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	info.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_arcade_sub_label(name_lbl, 14, recipe.accent_color.lightened(0.24))
	top.add_child(name_lbl)

	if is_apex and not MetaManager.are_apex_hybrids_unlocked():
		top.add_child(UITheme.make_chip("ALCH T4", UITheme.GOLD, false, 8))

	var pair_lbl := Label.new()
	pair_lbl.text = "%s  +  %s" % [
		DataRegistry.get_display_name(recipe.trait_a),
		DataRegistry.get_display_name(recipe.trait_b),
	]
	UITheme.apply_ui_label(pair_lbl, 10, UITheme.GOLD_BRIGHT, false)
	info.add_child(pair_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = DataRegistry.get_fusion_concise(recipe.id)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, UITheme.TEXT_SECONDARY)
	info.add_child(desc_lbl)

	return card
