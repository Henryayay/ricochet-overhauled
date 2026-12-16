class_name SanctuaryOverlay
extends Control

## Full-Bleed Unobstructed 20x20 Town Sanctuary View (360x550 inside HubOverlay Tab 1).
## Town fills 100% of the canvas with minimal corner pills and collapsible bottom drawers:
## - Build Drawer: tap any of the 6 trades to preview its effect, key highlight, and cost
##   BEFORE confirming Build (never blind-buys on first tap).
## - Building Inspector: tap any placed building to inspect, merge with twins, or salvage.
## - Tap outside or empty ground to dismiss drawers and enjoy the open living town.

signal sanctuary_updated

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")
const TOWN_WORLD_SCRIPT := preload("res://src/ui/sanctuary_town_world.gd")

const TIER_COLORS: Array[Color] = [
	Color(0.60, 0.60, 0.66),
	Color(0.76, 0.78, 0.84), # T1
	Color(0.38, 0.88, 1.00), # T2
	Color(0.76, 0.52, 1.00), # T3
	Color(1.00, 0.80, 0.26), # T4
	Color(1.00, 0.36, 0.42), # T5
]

var _vp_container: SubViewportContainer
var _sub_viewport: SubViewport
var _town_world: Node2D

# Minimal Floating Corner Pills (Zone travel happens ONLY via the physical portal in the map!)
var _portal_btn: Button
var _bonuses_btn: Button
var _bonuses_popover: PanelContainer
var _bonuses_vbox: VBoxContainer
var _zoom_lbl: Label
var _build_fab: Button
var _build_fab_dot: Panel

# Dedicated Physical Zone Crossing Cinematic Overlay
var _travel_overlay: _ZoneTravelOverlay = null
var _is_traveling: bool = false

# Auto-fading Toast
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween = null

# Collapsible Bottom Drawers
var _drawer_mode: String = "none" # "none" | "build" | "inspect"
var _build_drawer: PanelContainer
var _build_plot_lbl: Label
var _trade_row: HBoxContainer
var _built_drawer_zone: String = ""
var _trade_buttons: Dictionary = {} # btype -> Button
var _preview_name_lbl: Label
var _preview_tier_chip_host: Control
var _preview_summary_lbl: Label
var _preview_highlight_lbl: Label
var _preview_confirm_btn: Button
var _preview_btn_verb_lbl: Label
var _preview_btn_icon: TextureRect
var _preview_btn_cost_lbl: Label
var _preview_btype: String = "forge"

var _inspect_drawer: PanelContainer
var _inspect_vbox: VBoxContainer
var _drawer_tween: Tween = null

# Selection, Drag & Multi-Touch Pinch State
var _selected_cell: Vector2i = Vector2i(8, 9)
var _left_down: bool = false
var _right_pan_down: bool = false
var _drag_mode: String = "none" # "none" | "pan" | "building"
var _press_pos: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _press_tile: Vector2i = Vector2i(-1, -1)
var _active_touches: Dictionary = {} # touch_index: int -> Vector2
var _pinch_active: bool = false
var _pinch_prev_dist: float = 0.0
var _pinch_prev_mid: Vector2 = Vector2.ZERO
var _touch_suppress_mouse_until_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true
	_build_ui()
	resized.connect(_on_resized)
	call_deferred("_sync_viewport_size")


func activate_view() -> void:
	_selected_cell = _find_default_selection()
	_left_down = false
	_right_pan_down = false
	_drag_mode = "none"
	_active_touches.clear()
	_pinch_active = false
	_is_traveling = false
	if _travel_overlay != null:
		_travel_overlay.visible = false
	_bonuses_popover.visible = false
	_set_drawer_mode("none", false)
	_sync_viewport_size()
	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _town_world != null:
		_town_world.set_simulation_active(true)
		_town_world.reset_camera()
		_town_world.rebuild_town()
	refresh_all()


func deactivate_view() -> void:
	_left_down = false
	_right_pan_down = false
	_drag_mode = "none"
	_active_touches.clear()
	_pinch_active = false
	_is_traveling = false
	if _travel_overlay != null:
		_travel_overlay.visible = false
	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _town_world != null:
		_town_world.set_simulation_active(false)


func get_viewport_rect_size() -> Vector2:
	return _vp_container.size if _vp_container != null else Vector2.ZERO


func get_preview_building_id() -> String:
	return _preview_btype


func is_build_drawer_open() -> bool:
	return _drawer_mode == "build"


func _on_resized() -> void:
	_sync_viewport_size()
	_reposition_floating_elements()


func _sync_viewport_size() -> void:
	# SubViewportContainer.stretch = true automatically syncs SubViewport size to full-bleed rect
	_reposition_floating_elements()


func _reposition_floating_elements() -> void:
	var w := size.x if size.x > 10.0 else 360.0
	var h := size.y if size.y > 10.0 else 550.0
	if _build_fab != null:
		_build_fab.position = Vector2(w - _build_fab.size.x - 12.0, h - _build_fab.size.y - 12.0)
	if _build_drawer != null:
		_build_drawer.size.x = w
		var target_y := h - _build_drawer.size.y if _drawer_mode == "build" else h + 16.0
		if _drawer_tween == null or not _drawer_tween.is_valid():
			_build_drawer.position = Vector2(0.0, target_y)
	if _inspect_drawer != null:
		_inspect_drawer.size.x = w
		var target_iy := h - _inspect_drawer.size.y if _drawer_mode == "inspect" else h + 16.0
		if _drawer_tween == null or not _drawer_tween.is_valid():
			_inspect_drawer.position = Vector2(0.0, target_iy)


func _find_default_selection() -> Vector2i:
	var nearest := MetaManager.find_nearest_empty_tile(Vector2i(8, 8))
	if MetaManager.is_valid_tile(nearest):
		return nearest
	return Vector2i(8, 8)


func _build_ui() -> void:
	# 1. Full-Bleed Town Sandbox Viewport (100% of available 360x550 area)
	_vp_container = SubViewportContainer.new()
	_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vp_container.gui_input.connect(_on_viewport_gui_input)
	add_child(_vp_container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.size = Vector2i(360, 550)
	_sub_viewport.handle_input_locally = false
	_sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp_container.add_child(_sub_viewport)

	_town_world = TOWN_WORLD_SCRIPT.new()
	_sub_viewport.add_child(_town_world)

	# 2. Floating HUD Overlay Layer (non-blocking except corner controls)
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(hud)

	# Top-Left: Compact Waygate Pill + Bonuses Info Pill
	var tl_row := HBoxContainer.new()
	tl_row.position = Vector2(10, 10)
	tl_row.add_theme_constant_override("separation", 6)
	tl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(tl_row)

	_portal_btn = Button.new()
	_portal_btn.text = "Gate 0/6"
	_portal_btn.custom_minimum_size = Vector2(78, 26)
	UITheme.apply_button_style(_portal_btn, "iron", UITheme.TEXT_PRIMARY, 10, 5)
	_portal_btn.pressed.connect(_on_portal_pressed)
	tl_row.add_child(_portal_btn)

	_bonuses_btn = Button.new()
	_bonuses_btn.text = "Bonuses"
	_bonuses_btn.custom_minimum_size = Vector2(72, 26)
	UITheme.apply_button_style(_bonuses_btn, "iron", UITheme.TEXT_PRIMARY, 10, 5)
	_bonuses_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_bonuses_popover.visible = not _bonuses_popover.visible
		_refresh_pills()
		if _bonuses_popover.visible:
			_refresh_bonuses_popover()
			UITheme.animate_modal_in(_bonuses_popover, null, 0.13)
	)
	tl_row.add_child(_bonuses_btn)

	# Floating Town Bonuses Popover (forged gothic frame, hidden by default)
	_bonuses_popover = PanelContainer.new()
	_bonuses_popover.position = Vector2(10, 42)
	_bonuses_popover.custom_minimum_size = Vector2(210, 0)
	_bonuses_popover.visible = false
	_bonuses_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_forged_panel(_bonuses_popover, "gold", 14, 11)
	hud.add_child(_bonuses_popover)

	_bonuses_vbox = VBoxContainer.new()
	_bonuses_vbox.add_theme_constant_override("separation", 5)
	_bonuses_popover.add_child(_bonuses_vbox)

	# Top-Right: Crisp Centered Translucent Zoom Pill
	var zoom_card := PanelContainer.new()
	zoom_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom_card.offset_left = -44
	zoom_card.offset_right = -10
	zoom_card.offset_top = 10
	zoom_card.offset_bottom = 122
	UITheme.apply_surface_style(zoom_card, "glass", 6, 3, 5)
	hud.add_child(zoom_card)

	var zoom_col := VBoxContainer.new()
	zoom_col.alignment = BoxContainer.ALIGNMENT_CENTER
	zoom_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_col.add_theme_constant_override("separation", 2)
	zoom_card.add_child(zoom_col)

	var zoom_specs := [
		{"txt": "+", "fn": func() -> void: _step_zoom(1.22)},
		{"txt": "-", "fn": func() -> void: _step_zoom(0.82)},
		{"txt": "◎", "fn": _on_reset_camera_pressed},
	]
	for z_idx in range(zoom_specs.size()):
		var spec: Dictionary = zoom_specs[z_idx]
		var zb := Button.new()
		zb.text = str(spec["txt"])
		zb.custom_minimum_size = Vector2(26, 24)
		zb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		zb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		zb.focus_mode = Control.FOCUS_NONE
		zb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		zb.add_theme_font_override("font", UITheme.get_ui_bold_font())
		zb.add_theme_font_size_override("font_size", 13)
		zb.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		zb.add_theme_color_override("font_hover_color", UITheme.GOLD_BRIGHT)
		zb.add_theme_color_override("font_pressed_color", UITheme.GOLD)
		zb.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var z_hov := StyleBoxFlat.new()
		z_hov.bg_color = Color(1.0, 1.0, 1.0, 0.09)
		z_hov.set_corner_radius_all(4)
		zb.add_theme_stylebox_override("hover", z_hov)
		zb.add_theme_stylebox_override("pressed", z_hov)
		zb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		UITheme.attach_spring_button(zb, 1.08, 0.92)
		zb.pressed.connect(spec["fn"] as Callable)
		zoom_col.add_child(zb)
		if z_idx < zoom_specs.size() - 1:
			var z_sep := ColorRect.new()
			z_sep.custom_minimum_size = Vector2(18, 1)
			z_sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			z_sep.color = UITheme.BORDER_SUBTLE
			z_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			zoom_col.add_child(z_sep)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "0.8x"
	_zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_ui_label(_zoom_lbl, 8, UITheme.TEXT_SECONDARY, true)
	zoom_col.add_child(_zoom_lbl)

	# Top-Center Auto-Fading Feedback Toast
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -132
	_toast_panel.offset_right = 132
	_toast_panel.offset_top = 44
	_toast_panel.offset_bottom = 70
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_toast_panel, "elevated", 999, 12, 4, UITheme.GOLD)
	hud.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.clip_text = true
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_ui_label(_toast_lbl, 10, UITheme.TEXT_PRIMARY, true)
	_toast_panel.add_child(_toast_lbl)

	# Bottom-Right Floating "+ BUILD" Action Pill (beveled arcade CTA)
	_build_fab = Button.new()
	_build_fab.text = "+ BUILD"
	_build_fab.size = Vector2(98, 36)
	_build_fab.position = Vector2(250, 502)
	UITheme.apply_button_style(_build_fab, "ember", Color(1.0, 0.97, 0.90), 12, 5)
	_build_fab.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		open_build_drawer()
	)
	hud.add_child(_build_fab)

	_build_fab_dot = UITheme.make_circle_dot(8, UITheme.GOLD_BRIGHT)
	_build_fab_dot.position = Vector2(91, -3)
	_build_fab_dot.visible = false
	_build_fab.add_child(_build_fab_dot)

	# 3. Collapsible Build Drawer (Pre-Purchase Preview) & Building Inspector Sheet
	_build_build_drawer(hud)
	_build_inspect_drawer(hud)

	# 4. Full-Viewport Physical Zone Travel Cinematic Overlay (hidden until crossing gate)
	_travel_overlay = _ZoneTravelOverlay.new()
	_travel_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_travel_overlay.visible = false
	add_child(_travel_overlay)


func _build_build_drawer(parent: Control) -> void:
	_build_drawer = PanelContainer.new()
	_build_drawer.position = Vector2(0, 566)
	_build_drawer.custom_minimum_size = Vector2(360, 238)
	_build_drawer.size = Vector2(360, 238)
	_build_drawer.clip_contents = true
	_build_drawer.visible = false
	_build_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_forged_panel(_build_drawer, "drawer", 10, 10)
	parent.add_child(_build_drawer)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 7)
	_build_drawer.add_child(vbox)

	# Header row
	var hdr := HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(hdr)

	_build_plot_lbl = Label.new()
	_build_plot_lbl.text = "SANCTUARY PLOT"
	_build_plot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_plot_lbl.clip_text = true
	UITheme.apply_arcade_sub_label(_build_plot_lbl, 13, UITheme.GOLD_BRIGHT)
	hdr.add_child(_build_plot_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(26, 24)
	UITheme.apply_button_style(close_btn, "ghost", UITheme.TEXT_PRIMARY, 11, 4)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_drawers()
	)
	hdr.add_child(close_btn)

	# Row 1: 6 Horizontal Trade Selector Tiles — sized cleanly to fit 340px inner width with ZERO clipping!
	_trade_row = HBoxContainer.new()
	_trade_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_row.add_theme_constant_override("separation", 3)
	vbox.add_child(_trade_row)
	_rebuild_build_trade_row()

	# Row 2: Live Pre-Purchase Preview Card (strictly fits 340px width with clean wrapping!)
	var prev_card := PanelContainer.new()
	prev_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_surface_style(prev_card, "subtle", 5, 9, 8)
	vbox.add_child(prev_card)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 5)
	prev_card.add_child(pv)

	var p_top := HBoxContainer.new()
	p_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_top.add_theme_constant_override("separation", 6)
	pv.add_child(p_top)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_name_lbl.custom_minimum_size = Vector2(0, 0)
	_preview_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_arcade_sub_label(_preview_name_lbl, 12, UITheme.TEXT_PRIMARY)
	p_top.add_child(_preview_name_lbl)

	_preview_tier_chip_host = HBoxContainer.new()
	_preview_tier_chip_host.size_flags_horizontal = Control.SIZE_SHRINK_END
	p_top.add_child(_preview_tier_chip_host)

	_preview_summary_lbl = Label.new()
	_preview_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_summary_lbl.custom_minimum_size = Vector2(0, 0)
	_preview_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(_preview_summary_lbl, 10, UITheme.TEXT_SECONDARY)
	pv.add_child(_preview_summary_lbl)

	var p_bot := HBoxContainer.new()
	p_bot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_bot.add_theme_constant_override("separation", 6)
	pv.add_child(p_bot)

	_preview_highlight_lbl = Label.new()
	_preview_highlight_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_highlight_lbl.custom_minimum_size = Vector2(0, 0)
	_preview_highlight_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_highlight_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_preview_highlight_lbl, 9, UITheme.GOLD_BRIGHT, true)
	p_bot.add_child(_preview_highlight_lbl)

	_preview_confirm_btn = Button.new()
	_preview_confirm_btn.text = ""
	_preview_confirm_btn.custom_minimum_size = Vector2(106, 32)
	_preview_confirm_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_preview_confirm_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_confirm_btn.pressed.connect(func() -> void:
		confirm_build_selected()
	)
	p_bot.add_child(_preview_confirm_btn)

	var btn_inner := HBoxContainer.new()
	btn_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_inner.add_theme_constant_override("separation", 5)
	btn_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_confirm_btn.add_child(btn_inner)

	_preview_btn_verb_lbl = Label.new()
	_preview_btn_verb_lbl.text = "BUILD"
	_preview_btn_verb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_arcade_sub_label(_preview_btn_verb_lbl, 13, Color(1.0, 0.98, 0.90))
	btn_inner.add_child(_preview_btn_verb_lbl)

	_preview_btn_icon = UITheme.make_currency_icon("shard", 13)
	btn_inner.add_child(_preview_btn_icon)

	_preview_btn_cost_lbl = Label.new()
	_preview_btn_cost_lbl.text = "45"
	_preview_btn_cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_ui_label(_preview_btn_cost_lbl, 12, Color(1.0, 0.96, 0.82), true)
	btn_inner.add_child(_preview_btn_cost_lbl)


func _rebuild_build_trade_row() -> void:
	if _trade_row == null:
		return
	var z := MetaManager.active_zone_id
	if _built_drawer_zone == z and not _trade_buttons.is_empty():
		return
	_built_drawer_zone = z
	_trade_buttons.clear()
	for c in _trade_row.get_children():
		c.queue_free()

	var defs := MetaManager.get_building_defs(z)
	if not defs.is_empty():
		var valid := MetaManager.get_valid_building_ids(z)
		if not valid.has(_preview_btype):
			_preview_btype = str(defs[0].get("id", "forge"))

	for def in defs:
		var btype := str(def.get("id", "forge"))
		var short_name := str(def.get("short_name", btype.to_upper()))
		var bcol: Color = def.get("color", UITheme.GOLD)

		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(46, 70)
		tb.text = ""
		tb.focus_mode = Control.FOCUS_NONE
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_trade_buttons[btype] = tb

		var tv := VBoxContainer.new()
		tv.set_anchors_preset(Control.PRESET_FULL_RECT)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 1)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tb.add_child(tv)

		var stage := Control.new()
		stage.custom_minimum_size = Vector2(40, 38)
		stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(stage)

		var glow := TextureRect.new()
		glow.texture = UITheme.get_pedestal_glow_tex(bcol)
		glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(glow)

		var tex := TOWN_WORLD_SCRIPT.load_building_tex("%s_t1.png" % btype)
		if tex != null:
			var tr := TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.offset_left = 2
			tr.offset_right = -2
			tr.offset_top = 1
			tr.offset_bottom = -1
			tr.texture = tex
			stage.add_child(tr)

		var n_lbl := Label.new()
		n_lbl.name = "NameLbl"
		n_lbl.text = short_name
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_ui_label(n_lbl, 7 if short_name.length() > 6 else 8, UITheme.TEXT_PRIMARY, true)
		tv.add_child(n_lbl)

		var cost_row := HBoxContainer.new()
		cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_row.add_theme_constant_override("separation", 2)
		cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(cost_row)

		cost_row.add_child(UITheme.make_currency_icon("shard", 9))

		var c_lbl := Label.new()
		c_lbl.name = "CostLbl"
		c_lbl.text = "45"
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_ui_label(c_lbl, 8, UITheme.GOLD_BRIGHT, true)
		cost_row.add_child(c_lbl)

		tb.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			select_preview_building(btype)
		)
		UITheme.attach_spring_button(tb, 1.04, 0.95)
		_trade_row.add_child(tb)


func _build_inspect_drawer(parent: Control) -> void:
	_inspect_drawer = PanelContainer.new()
	_inspect_drawer.position = Vector2(0, 566)
	_inspect_drawer.custom_minimum_size = Vector2(360, 158)
	_inspect_drawer.size = Vector2(360, 158)
	_inspect_drawer.visible = false
	_inspect_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_forged_panel(_inspect_drawer, "drawer", 14, 12)
	parent.add_child(_inspect_drawer)

	_inspect_vbox = VBoxContainer.new()
	_inspect_vbox.add_theme_constant_override("separation", 7)
	_inspect_drawer.add_child(_inspect_vbox)


# ==============================================================================
# DRAWER STATE & PRE-PURCHASE PREVIEW
# ==============================================================================

func open_build_drawer(preview_btype: String = "") -> void:
	_bonuses_popover.visible = false
	var valid_ids := MetaManager.get_valid_building_ids(MetaManager.active_zone_id)
	if preview_btype != "" and valid_ids.has(preview_btype):
		_preview_btype = preview_btype
	elif not valid_ids.has(_preview_btype):
		_preview_btype = valid_ids[0] if not valid_ids.is_empty() else "forge"
	_refresh_build_drawer()
	_set_drawer_mode("build", true)


func open_inspector_drawer(cell: Vector2i) -> void:
	_bonuses_popover.visible = false
	_selected_cell = cell
	_refresh_inspector_drawer(cell)
	_set_drawer_mode("inspect", true)


func close_drawers() -> void:
	_bonuses_popover.visible = false
	_set_drawer_mode("none", true)


func select_preview_building(btype: String) -> void:
	if not MetaManager.get_valid_building_ids(MetaManager.active_zone_id).has(btype):
		return
	_preview_btype = btype
	_refresh_build_drawer()


func confirm_build_selected() -> bool:
	return _on_build_pressed(_preview_btype)


func _set_drawer_mode(new_mode: String, animate: bool) -> void:
	_drawer_mode = new_mode
	var w := size.x if size.x > 10.0 else 360.0
	var h := size.y if size.y > 10.0 else 550.0
	if _build_fab != null:
		_build_fab.visible = (_drawer_mode == "none")

	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()

	var show_build := (_drawer_mode == "build")
	var show_inspect := (_drawer_mode == "inspect")

	var build_h := clampf(_build_drawer.get_combined_minimum_size().y, 238.0, 272.0)
	_build_drawer.size = Vector2(w, build_h)
	var inspect_h := clampf(_inspect_drawer.get_combined_minimum_size().y, 158.0, 198.0)
	_inspect_drawer.size = Vector2(w, inspect_h)

	if not animate:
		_build_drawer.visible = show_build
		_build_drawer.position = Vector2(0.0, (h - build_h) if show_build else (h + 16.0))
		_inspect_drawer.visible = show_inspect
		_inspect_drawer.position = Vector2(0.0, (h - inspect_h) if show_inspect else (h + 16.0))
		return

	_drawer_tween = create_tween()
	_drawer_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_drawer_tween.set_parallel(true)

	var any_anim := false
	if show_build:
		if not _build_drawer.visible:
			_build_drawer.position = Vector2(0.0, h + 16.0)
			_build_drawer.visible = true
		_drawer_tween.tween_property(_build_drawer, "position:y", h - build_h, 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		any_anim = true
	elif _build_drawer.visible:
		_drawer_tween.tween_property(_build_drawer, "position:y", h + 16.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		any_anim = true

	if show_inspect:
		if not _inspect_drawer.visible:
			_inspect_drawer.position = Vector2(0.0, h + 16.0)
			_inspect_drawer.visible = true
		_drawer_tween.tween_property(_inspect_drawer, "position:y", h - inspect_h, 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		any_anim = true
	elif _inspect_drawer.visible:
		_drawer_tween.tween_property(_inspect_drawer, "position:y", h + 16.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		any_anim = true

	if any_anim:
		_drawer_tween.chain().tween_callback(func() -> void:
			if _drawer_mode != "build":
				_build_drawer.visible = false
			if _drawer_mode != "inspect":
				_inspect_drawer.visible = false
		)
	else:
		_drawer_tween.kill()


func _show_toast(msg: String, color: Color = UITheme.TEXT_PRIMARY) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	UITheme.apply_ui_label(_toast_lbl, 10, color, true)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.28)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null:
			_toast_panel.visible = false
	)


# ==============================================================================
# REFRESH PIPELINE
# ==============================================================================

func refresh_all() -> void:
	_refresh_pills()
	_refresh_world()
	_refresh_zoom_label()
	if _bonuses_popover != null and _bonuses_popover.visible:
		_refresh_bonuses_popover()
	if _drawer_mode == "build":
		_refresh_build_drawer()
	elif _drawer_mode == "inspect":
		if _is_selected_occupied():
			_refresh_inspector_drawer(_selected_cell)
		else:
			_set_drawer_mode("none", true)


func _refresh_pills() -> void:
	var done_cnt := MetaManager.get_completed_t5_count()
	var total_trades := MetaManager.get_valid_building_ids(MetaManager.active_zone_id).size()
	if _portal_btn != null:
		if MetaManager.is_zone_complete():
			_portal_btn.text = "T5 Done!"
			UITheme.apply_button_style(_portal_btn, "gold", Color(1.0, 0.98, 0.88), 10, 5)
		else:
			_portal_btn.text = "Landmarks %d/%d" % [done_cnt, total_trades]
			UITheme.apply_button_style(_portal_btn, "iron", UITheme.TEXT_PRIMARY, 10, 5)
	if _bonuses_btn != null:
		var pop_open := _bonuses_popover != null and _bonuses_popover.visible
		UITheme.apply_button_style(_bonuses_btn, "gold" if pop_open else "iron", Color(1.0, 0.98, 0.90) if pop_open else UITheme.TEXT_PRIMARY, 10, 5)
	if _build_fab_dot != null:
		_build_fab_dot.visible = MetaManager.has_any_mergeable_pair() or MetaManager.can_afford_any_action()


func _refresh_bonuses_popover() -> void:
	for c in _bonuses_vbox.get_children():
		c.queue_free()

	var hdr := Label.new()
	hdr.text = "GLOBAL TOWN BONUSES"
	UITheme.apply_ui_label(hdr, 10, UITheme.GOLD_BRIGHT, true)
	_bonuses_vbox.add_child(hdr)

	var dmg_pct := int(round(MetaManager.get_damage_bonus() * 100.0))
	var bank_pct := int(round(MetaManager.get_bank_base_bonus() * 100.0))
	var posture_pct := int(round(MetaManager.get_posture_break_bonus() * 100.0))
	var hp_bonus := MetaManager.get_max_hp_bonus()
	var rare_pct := int(round(MetaManager.get_rare_rune_weight() * 100.0))
	var rune_slots := MetaManager.get_max_rune_slots()
	var pass_slots := MetaManager.get_max_passive_slots()

	for pair in [
		["Weapon DMG", "+%d%%" % dmg_pct, UITheme.EMBER_BRIGHT],
		["Bank / Posture", "+%d%% / +%d%%" % [bank_pct, posture_pct], UITheme.CYAN],
		["Max HP", "+%d" % hp_bonus, UITheme.EMERALD],
		["Rare Odds", "%.2fx" % (float(rare_pct) * 0.01), UITheme.GOLD_BRIGHT],
		["Slots (R / P)", "%d/5 • %d/4" % [rune_slots, pass_slots], UITheme.VIOLET],
	]:
		var r := HBoxContainer.new()
		_bonuses_vbox.add_child(r)
		var l := Label.new()
		l.text = str(pair[0])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_body_label(l, 10, UITheme.TEXT_SECONDARY)
		r.add_child(l)
		var v := Label.new()
		v.text = str(pair[1])
		UITheme.apply_ui_label(v, 10, pair[2] as Color, true)
		r.add_child(v)

	# Canal Silk Market T2+: Rare Rune Pin selector
	if MetaManager.is_rare_pin_unlocked():
		var cur_pin := MetaManager.get_pinned_rare_rune_id()
		var pin_name := DataRegistry.get_display_name(cur_pin) if cur_pin != "" else "None"
		var pin_btn := Button.new()
		pin_btn.text = "Rare Pin: %s" % pin_name
		pin_btn.custom_minimum_size = Vector2(0, 24)
		UITheme.apply_button_style(pin_btn, "iron", UITheme.GOLD_BRIGHT, 9, 4)
		pin_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			var rares: Array[String] = [""]
			for td in DataRegistry.get_all_runes():
				if td.is_rare:
					rares.append(td.id)
			var idx := rares.find(MetaManager.get_pinned_rare_rune_id())
			var next_id := rares[(idx + 1) % rares.size()]
			MetaManager.set_pinned_rare_rune(next_id)
			_refresh_bonuses_popover()
		)
		_bonuses_vbox.add_child(pin_btn)

	# Canal Silk Market T3+: Shard -> Blueprint Transmutation (120 SHD -> 1 BP)
	if MetaManager.is_bp_transmute_unlocked():
		var tr_btn := Button.new()
		tr_btn.text = "Transmute 120 SHD -> 1 BP"
		tr_btn.custom_minimum_size = Vector2(0, 24)
		tr_btn.disabled = not MetaManager.can_transmute_blueprint()
		UITheme.apply_button_style(tr_btn, "gold" if not tr_btn.disabled else "iron", UITheme.TEXT_PRIMARY, 9, 4)
		tr_btn.pressed.connect(func() -> void:
			if MetaManager.transmute_blueprint():
				AudioManager.play_level_up()
				_show_toast("Transmuted +1 Blueprint!", UITheme.GOLD_BRIGHT)
				sanctuary_updated.emit()
				_refresh_bonuses_popover()
		)
		_bonuses_vbox.add_child(tr_btn)


func _refresh_world() -> void:
	if _town_world == null:
		return
	var twins: Array[Vector2i] = []
	if _is_selected_occupied():
		twins = MetaManager.find_matching_twin_tiles(_selected_cell)
	_town_world.set_selection_state(_selected_cell, twins)


func _refresh_zoom_label() -> void:
	if _zoom_lbl != null and _town_world != null:
		_zoom_lbl.text = "%.1fx" % _town_world.get_zoom_value()


func _refresh_build_drawer() -> void:
	_rebuild_build_trade_row()
	var target_cell := _resolve_build_target_tile()
	var has_plot := MetaManager.is_valid_tile(target_cell)
	var free_cnt := MetaManager.get_empty_unlocked_tile_count()
	if has_plot:
		if free_cnt <= 6:
			_build_plot_lbl.text = "SANCTUARY PLOT  •  %d LEFT" % free_cnt
		else:
			_build_plot_lbl.text = "SANCTUARY PLOT"
		UITheme.apply_arcade_sub_label(_build_plot_lbl, 13, UITheme.GOLD_BRIGHT)
	else:
		_build_plot_lbl.text = "TOWN FULL — MERGE TWINS"
		UITheme.apply_arcade_sub_label(_build_plot_lbl, 13, UITheme.CRIMSON)

	for def in MetaManager.get_building_defs():
		var btype := str(def.get("id", "forge"))
		if not _trade_buttons.has(btype):
			continue
		var tb: Button = _trade_buttons[btype]
		var cost := MetaManager.get_build_cost(btype)
		var affordable := has_plot and MetaManager.relic_shards >= cost
		var is_sel := (btype == _preview_btype)
		var bcol: Color = def.get("color", UITheme.GOLD)

		if is_sel:
			UITheme.apply_card_button_style(tb, "gold", bcol, 5, false)
		elif affordable:
			UITheme.apply_card_button_style(tb, "card", Color(0.55, 0.50, 0.66, 0.50), 5, false)
		else:
			UITheme.apply_card_button_style(tb, "subtle", Color.TRANSPARENT, 5, false)

		var n_lbl := tb.find_child("NameLbl", true, false) as Label
		if n_lbl != null:
			var n_sz := 7 if n_lbl.text.length() > 6 else 8
			UITheme.apply_ui_label(n_lbl, n_sz, bcol.lightened(0.28) if is_sel else (UITheme.TEXT_PRIMARY if affordable else UITheme.TEXT_MUTED), true)
		var c_lbl := tb.find_child("CostLbl", true, false) as Label
		if c_lbl != null:
			c_lbl.text = "%d" % cost
			UITheme.apply_ui_label(c_lbl, 8, UITheme.GOLD_BRIGHT if affordable else Color(0.90, 0.44, 0.46), true)

	# Update Live Pre-Purchase Preview Card
	var pdef := MetaManager.get_building_def(_preview_btype)
	var pcost := MetaManager.get_build_cost(_preview_btype)
	var pcol: Color = pdef.get("color", UITheme.GOLD)
	var max_t := MetaManager.get_building_max_tier(_preview_btype)
	var t1_name := MetaManager.get_building_tier_name(_preview_btype, 1)

	_preview_name_lbl.text = "%s • %s" % [str(pdef.get("name", _preview_btype.capitalize())), t1_name]
	UITheme.apply_arcade_sub_label(_preview_name_lbl, 12, pcol.lightened(0.26))

	for c in _preview_tier_chip_host.get_children():
		c.queue_free()
	var badge_txt := ("BEST T%d" % max_t) if max_t > 0 else "NEW"
	var badge_col := TIER_COLORS[clampi(max_t, 0, 5)] if max_t > 0 else UITheme.EMERALD
	_preview_tier_chip_host.add_child(UITheme.make_chip(badge_txt, badge_col, false, 8))

	_preview_summary_lbl.text = str(pdef.get("summary", pdef.get("short_role", "")))
	_preview_highlight_lbl.text = str(pdef.get("highlight", ""))

	var can_buy := has_plot and MetaManager.relic_shards >= pcost
	_preview_confirm_btn.disabled = not can_buy
	if not has_plot:
		UITheme.apply_button_style(_preview_confirm_btn, "iron", UITheme.TEXT_MUTED, 10, 5)
		_preview_btn_verb_lbl.text = "TOWN FULL"
		UITheme.apply_arcade_sub_label(_preview_btn_verb_lbl, 12, UITheme.TEXT_MUTED)
		_preview_btn_icon.visible = false
		_preview_btn_cost_lbl.visible = false
	elif can_buy:
		UITheme.apply_button_style(_preview_confirm_btn, "gold", Color(1.0, 0.98, 0.90), 11, 5)
		_preview_btn_verb_lbl.text = "BUILD"
		UITheme.apply_arcade_sub_label(_preview_btn_verb_lbl, 13, Color(1.0, 0.98, 0.90))
		_preview_btn_icon.visible = true
		_preview_btn_cost_lbl.visible = true
		_preview_btn_cost_lbl.text = "%d" % pcost
		UITheme.apply_ui_label(_preview_btn_cost_lbl, 12, Color(1.0, 0.97, 0.86), true)
	else:
		UITheme.apply_button_style(_preview_confirm_btn, "iron", Color(0.92, 0.56, 0.56), 10, 5)
		_preview_btn_verb_lbl.text = "NEED"
		UITheme.apply_arcade_sub_label(_preview_btn_verb_lbl, 12, Color(0.94, 0.58, 0.58))
		_preview_btn_icon.visible = true
		_preview_btn_cost_lbl.visible = true
		_preview_btn_cost_lbl.text = "%d" % pcost
		UITheme.apply_ui_label(_preview_btn_cost_lbl, 11, Color(0.94, 0.58, 0.58), true)


func _refresh_inspector_drawer(cell: Vector2i) -> void:
	for c in _inspect_vbox.get_children():
		c.queue_free()

	var data := MetaManager.get_tile(cell)
	if data.is_empty():
		return
	var btype := str(data.get("type", "forge"))
	var tier := clampi(int(data.get("tier", 1)), 1, MetaManager.MAX_BUILDING_TIER)
	var def := MetaManager.get_building_def(btype)
	var tier_name := MetaManager.get_building_tier_name(btype, tier)
	var bcol: Color = def.get("color", UITheme.GOLD)
	var twins := MetaManager.find_matching_twin_tiles(cell)
	var is_best := MetaManager.is_tile_best_of_type(cell)

	# Top row: Sprite + Name + Badges + Close
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_inspect_vbox.add_child(top)

	var tex := TOWN_WORLD_SCRIPT.load_building_tex("%s_t%d.png" % [btype, tier])
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(32, 32)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		top.add_child(tr)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	top.add_child(title_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	title_col.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = "%s (T%d)" % [tier_name, tier]
	UITheme.apply_ui_label(name_lbl, 12, bcol.lightened(0.24), true)
	name_row.add_child(name_lbl)

	if is_best:
		name_row.add_child(UITheme.make_chip("BEST TIER", UITheme.EMERALD, false, 8))
	else:
		name_row.add_child(UITheme.make_chip("+PROSPERITY", UITheme.CYAN, false, 8))

	var hl_lbl := Label.new()
	hl_lbl.text = str(def.get("highlight", def.get("short_role", "")))
	UITheme.apply_ui_label(hl_lbl, 10, UITheme.GOLD_BRIGHT, true)
	title_col.add_child(hl_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(26, 26)
	UITheme.apply_button_style(close_btn, "ghost", UITheme.TEXT_SECONDARY, 11, 6)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_drawers()
	)
	top.add_child(close_btn)

	# Concise effect line (responsive wrapping inside 360px drawer)
	var desc_lbl := Label.new()
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.custom_minimum_size = Vector2(0, 0)
	desc_lbl.text = str(def.get("summary", def.get("short_role", "")))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, UITheme.TEXT_SECONDARY)
	_inspect_vbox.add_child(desc_lbl)

	# Action Row: Merge CTA (when twin exists) + Salvage + Build New
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	_inspect_vbox.add_child(act_row)

	if tier >= MetaManager.MAX_BUILDING_TIER:
		var max_chip := UITheme.make_chip("T5 LANDMARK COMPLETE", UITheme.EMERALD, false, 9)
		max_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_row.add_child(max_chip)
	elif not twins.is_empty():
		var costs := MetaManager.get_merge_costs(tier)
		var shd_cost := int(costs.get("shards", 0))
		var bp_cost := int(costs.get("bp", 0))
		var cost_str := _format_merge_cost(shd_cost, bp_cost)
		var can_merge := MetaManager.relic_shards >= shd_cost and MetaManager.blueprints >= bp_cost
		var merge_btn := Button.new()
		merge_btn.text = "MERGE → T%d (%s)" % [tier + 1, cost_str]
		merge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		merge_btn.custom_minimum_size = Vector2(0, 32)
		merge_btn.disabled = not can_merge
		UITheme.apply_button_style(merge_btn, "gold" if can_merge else "iron", Color(1.0, 0.98, 0.88) if can_merge else UITheme.TEXT_MUTED, 10, 8)
		var target_twin: Vector2i = twins[0]
		merge_btn.pressed.connect(func() -> void: _attempt_merge(cell, target_twin))
		act_row.add_child(merge_btn)
	else:
		var build_twin_btn := Button.new()
		build_twin_btn.text = "BUILD ANOTHER"
		build_twin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		build_twin_btn.custom_minimum_size = Vector2(0, 32)
		UITheme.apply_button_style(build_twin_btn, "iron", UITheme.TEXT_PRIMARY, 10, 8)
		build_twin_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			var empty_cell := MetaManager.find_nearest_empty_tile(cell)
			if MetaManager.is_valid_tile(empty_cell):
				_selected_cell = empty_cell
			open_build_drawer(btype)
		)
		act_row.add_child(build_twin_btn)

	var refund := MetaManager.get_salvage_refund_tile(cell)
	var salvage_btn := Button.new()
	salvage_btn.text = "SALVAGE +%d" % refund
	salvage_btn.custom_minimum_size = Vector2(106, 32)
	UITheme.apply_button_style(salvage_btn, "danger", Color(1.0, 0.82, 0.82), 10, 8)
	salvage_btn.pressed.connect(func() -> void: _on_salvage_pressed(cell))
	act_row.add_child(salvage_btn)


# ==============================================================================
# TOWN ACTIONS, CAMERA, DRAG & MERGE
# ==============================================================================

func _step_zoom(factor: float) -> void:
	if _town_world == null or _vp_container == null:
		return
	AudioManager.play_ui_click()
	_town_world.set_zoom_around_point(_town_world.get_zoom_value() * factor, _vp_container.size * 0.5, _vp_container.size)
	_refresh_zoom_label()


func _on_reset_camera_pressed() -> void:
	AudioManager.play_ui_click()
	if _town_world != null:
		_town_world.reset_camera()
	_refresh_zoom_label()


func _is_selected_occupied() -> bool:
	return MetaManager.is_valid_tile(_selected_cell) and MetaManager.is_tile_unlocked(_selected_cell) and not MetaManager.get_tile(_selected_cell).is_empty()


func _is_twin_tile(a: Vector2i, b: Vector2i) -> bool:
	if a == b or not MetaManager.is_tile_unlocked(a) or not MetaManager.is_tile_unlocked(b):
		return false
	var da := MetaManager.get_tile(a)
	var db := MetaManager.get_tile(b)
	if da.is_empty() or db.is_empty():
		return false
	var ta := int(da.get("tier", 0))
	var tb := int(db.get("tier", 0))
	return str(da.get("type", "")) == str(db.get("type", "")) and ta == tb and ta >= 1 and ta < MetaManager.MAX_BUILDING_TIER


func _resolve_build_target_tile() -> Vector2i:
	if MetaManager.is_valid_tile(_selected_cell) and MetaManager.is_tile_unlocked(_selected_cell) and MetaManager.get_tile(_selected_cell).is_empty():
		return _selected_cell
	return MetaManager.find_nearest_empty_tile(Vector2i(10, 10))


func _on_build_pressed(btype: String) -> bool:
	var target := _resolve_build_target_tile()
	if not MetaManager.is_valid_tile(target):
		AudioManager.play_shield_block()
		_show_toast("Town full — merge twins or climb deeper!", UITheme.EMBER_BRIGHT)
		return false
	var cost := MetaManager.get_build_cost(btype)
	if MetaManager.relic_shards < cost:
		AudioManager.play_shield_block()
		_show_toast("Need %d Shards to build." % cost, UITheme.CRIMSON)
		return false
	if MetaManager.build_at_tile(btype, target):
		AudioManager.play_ui_click()
		_selected_cell = target
		var tname := MetaManager.get_building_tier_name(btype, 1)
		_show_toast("Built %s!" % tname, UITheme.EMERALD)
		if _town_world != null:
			_town_world.rebuild_town()
			_town_world.play_bounce(target, 1.18)
		sanctuary_updated.emit()
		open_inspector_drawer(target)
		refresh_all()
		return true
	return false


func _on_salvage_pressed(cell: Vector2i) -> void:
	var data := MetaManager.get_tile(cell)
	if data.is_empty():
		return
	var btype := str(data.get("type", ""))
	var tier := int(data.get("tier", 1))
	var tname := MetaManager.get_building_tier_name(btype, tier)
	var refund := MetaManager.salvage_tile(cell)
	if refund > 0:
		AudioManager.play_ui_click()
		_show_toast("Salvaged %s (+%d SHD)" % [tname, refund], UITheme.GOLD_BRIGHT)
		if _town_world != null:
			_town_world.rebuild_town()
		sanctuary_updated.emit()
		close_drawers()
		refresh_all()


func trigger_zone_portal_travel(instant_for_test: bool = false) -> bool:
	if _is_traveling or _town_world == null:
		return false
	if MetaManager.active_zone_id == "zone_1" and not MetaManager.is_zone_2_unlocked():
		AudioManager.play_shield_block()
		var t3 := MetaManager.get_zone_t3_count("zone_1")
		_town_world.focus_waygate()
		_refresh_zoom_label()
		_show_toast("Portal Sealed: Beat F10 (F%d/10) + 3x T3 (%d/3)" % [MetaManager.best_wave, t3], UITheme.GOLD_BRIGHT)
		return false

	var from_zone := MetaManager.active_zone_id
	var next_zone := "zone_2" if from_zone == "zone_1" else "zone_1"
	close_drawers()
	_bonuses_popover.visible = false

	if instant_for_test:
		MetaManager.switch_zone(next_zone)
		_selected_cell = _find_default_selection()
		_rebuild_build_trade_row()
		_town_world.reset_camera()
		_town_world.rebuild_town()
		sanctuary_updated.emit()
		refresh_all()
		return true

	_is_traveling = true
	_left_down = false
	_right_pan_down = false
	_drag_mode = "none"
	_active_touches.clear()
	_pinch_active = false
	AudioManager.play_level_up()

	var hero_id := MetaManager.selected_hero_id
	var wg_pos: Vector2 = _town_world.get_zone_portal_world_pos()
	# Phase 1: Camera glides & zooms into the physical portal while the hero walks through the arch
	_town_world.animate_camera_to(wg_pos + Vector2(0.0, -34.0), 1.12, 0.55)
	_town_world.play_travel_hero_enter(hero_id, 0.55)

	if _travel_overlay != null:
		_travel_overlay.start_journey(from_zone, next_zone, hero_id, func() -> void:
			# Midpoint swap while mist veil covers screen: physically arrive in destination zone!
			MetaManager.switch_zone(next_zone)
			_selected_cell = _find_default_selection()
			_rebuild_build_trade_row()
			if _town_world != null:
				_town_world.rebuild_town()
				var arr_pos: Vector2 = _town_world.get_zone_portal_world_pos()
				_town_world.camera.position = arr_pos + Vector2(0.0, -34.0)
				_town_world.camera.zoom = Vector2(1.10, 1.10)
				_town_world._target_zoom = 1.10
				_town_world.play_travel_hero_exit(hero_id, 0.65)
			sanctuary_updated.emit()
			refresh_all()
		, func() -> void:
			# Phase 3 complete: glide smoothly from arrival portal to town plaza!
			_is_traveling = false
			if _town_world != null:
				_town_world.animate_camera_to(Vector2(10.0 * 64.0, 10.0 * 64.0), TOWN_WORLD_SCRIPT.DEFAULT_ZOOM, 0.55)
			_refresh_zoom_label()
			_show_toast("Arrived at %s!" % MetaManager.get_zone_display_name(next_zone), UITheme.CYAN)
		)
	return true


func _on_portal_pressed() -> void:
	if _town_world != null:
		_town_world.focus_waygate()
		_refresh_zoom_label()
	if MetaManager.is_zone_complete():
		AudioManager.play_level_up()
		_show_toast("All 6 T5 Landmarks complete! Tap the Waygate on the map to cross.", UITheme.CYAN)
	else:
		AudioManager.play_ui_click()
		var done := MetaManager.get_completed_t5_count()
		var total := MetaManager.get_valid_building_ids(MetaManager.active_zone_id).size()
		_show_toast("Landmarks %d/%d T5 • Tap the physical Waygate Arch to travel." % [done, total], UITheme.GOLD_BRIGHT)
	_refresh_pills()


func _on_viewport_gui_input(event: InputEvent) -> void:
	if _town_world == null or _vp_container == null or _is_traveling:
		return
	var vp_size := _vp_container.size

	# 1. Native Trackpad / OS Pinch & Pan Gestures
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		_town_world.set_zoom_around_point(_town_world.get_zoom_value() * mg.factor, mg.position, vp_size)
		_refresh_zoom_label()
		accept_event()
		return

	if event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_town_world.pan_by_screen_delta(-pg.delta * 18.0)
		accept_event()
		return

	# 2. Mobile / Touchscreen Multi-Touch 2-Finger Pinch-to-Zoom & 2-Finger Pan!
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		_touch_suppress_mouse_until_msec = Time.get_ticks_msec() + 350
		if te.pressed:
			_active_touches[te.index] = te.position
			if _active_touches.size() >= 2:
				# Cancel any 1-finger tap or building drag cleanly when second finger touches down!
				_left_down = false
				if _drag_mode == "building":
					_town_world.set_drag_state(false, Vector2i(-1, -1), Vector2i(-1, -1))
				_drag_mode = "none"
				_pinch_active = true
				var pts := _get_two_touch_points()
				_pinch_prev_dist = maxf(pts[0].distance_to(pts[1]), 1.0)
				_pinch_prev_mid = (pts[0] + pts[1]) * 0.5
				accept_event()
				return
			else:
				_bonuses_popover.visible = false
				_left_down = true
				_drag_mode = "none"
				_press_pos = te.position
				_last_drag_pos = te.position
				_press_tile = _town_world.screen_to_tile(te.position, vp_size)
		else:
			_active_touches.erase(te.index)
			if _pinch_active:
				if _active_touches.size() < 2:
					_pinch_active = false
					_left_down = false
					_drag_mode = "none"
				else:
					var pts := _get_two_touch_points()
					_pinch_prev_dist = maxf(pts[0].distance_to(pts[1]), 1.0)
					_pinch_prev_mid = (pts[0] + pts[1]) * 0.5
				accept_event()
				return
			elif _left_down:
				var drop_tile: Vector2i = _town_world.screen_to_tile(te.position, vp_size)
				if _drag_mode == "building":
					_town_world.set_drag_state(false, Vector2i(-1, -1), Vector2i(-1, -1))
					_handle_building_drop(_press_tile, drop_tile)
				elif _drag_mode == "none":
					_handle_map_tap(te.position, _press_tile, vp_size)
				_left_down = false
				_drag_mode = "none"
		accept_event()
		return

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		_touch_suppress_mouse_until_msec = Time.get_ticks_msec() + 350
		_active_touches[de.index] = de.position
		if _active_touches.size() >= 2:
			var pts := _get_two_touch_points()
			var cur_dist := maxf(pts[0].distance_to(pts[1]), 1.0)
			var cur_mid := (pts[0] + pts[1]) * 0.5
			if not _pinch_active:
				_pinch_active = true
				_left_down = false
				_drag_mode = "none"
				_pinch_prev_dist = cur_dist
				_pinch_prev_mid = cur_mid
			else:
				var mid_delta := cur_mid - _pinch_prev_mid
				if mid_delta.length_squared() > 0.01:
					_town_world.pan_by_screen_delta(mid_delta)
				if _pinch_prev_dist > 6.0:
					var ratio := clampf(cur_dist / _pinch_prev_dist, 0.72, 1.38)
					if absf(ratio - 1.0) > 0.002:
						_town_world.set_zoom_around_point(_town_world.get_zoom_value() * ratio, cur_mid, vp_size)
						_refresh_zoom_label()
				_pinch_prev_dist = cur_dist
				_pinch_prev_mid = cur_mid
			accept_event()
			return
		elif _left_down and not _pinch_active:
			_handle_single_pointer_drag(de.position, vp_size)
		accept_event()
		return

	# 3. Desktop Mouse Controls (ignore emulated touch-mouse events right after real touch input!)
	if Time.get_ticks_msec() < _touch_suppress_mouse_until_msec:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_town_world.set_zoom_around_point(_town_world.get_zoom_value() * 1.14, mb.position, vp_size)
			_refresh_zoom_label()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_town_world.set_zoom_around_point(_town_world.get_zoom_value() / 1.14, mb.position, vp_size)
			_refresh_zoom_label()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_right_pan_down = mb.pressed
			_last_drag_pos = mb.position
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_bonuses_popover.visible = false
				_left_down = true
				_drag_mode = "none"
				_press_pos = mb.position
				_last_drag_pos = mb.position
				_press_tile = _town_world.screen_to_tile(mb.position, vp_size)
			else:
				var drop_tile: Vector2i = _town_world.screen_to_tile(mb.position, vp_size)
				if _drag_mode == "building":
					_town_world.set_drag_state(false, Vector2i(-1, -1), Vector2i(-1, -1))
					_handle_building_drop(_press_tile, drop_tile)
				elif _drag_mode == "none" and _left_down:
					_handle_map_tap(mb.position, _press_tile, vp_size)
				_left_down = false
				_drag_mode = "none"
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _right_pan_down:
			_town_world.pan_by_screen_delta(mm.position - _last_drag_pos)
			_last_drag_pos = mm.position
			return
		if _left_down:
			_handle_single_pointer_drag(mm.position, vp_size)


func _get_two_touch_points() -> Array[Vector2]:
	var keys := _active_touches.keys()
	keys.sort()
	return [_active_touches[keys[0]] as Vector2, _active_touches[keys[1]] as Vector2]


func _handle_single_pointer_drag(pos: Vector2, vp_size: Vector2) -> void:
	if _drag_mode == "none" and pos.distance_to(_press_pos) > 8.0:
		if MetaManager.is_valid_tile(_press_tile) and MetaManager.is_tile_unlocked(_press_tile) and not MetaManager.get_tile(_press_tile).is_empty():
			_drag_mode = "building"
			_selected_cell = _press_tile
			_refresh_world()
		else:
			_drag_mode = "pan"
	if _drag_mode == "pan":
		_town_world.pan_by_screen_delta(pos - _last_drag_pos)
		_last_drag_pos = pos
	elif _drag_mode == "building":
		var hover: Vector2i = _town_world.screen_to_tile(pos, vp_size)
		_town_world.set_drag_state(true, _press_tile, hover)


func _handle_map_tap(local_pos: Vector2, cell: Vector2i, vp_size: Vector2) -> void:
	var wpos: Vector2 = _town_world.screen_to_world(local_pos, vp_size)
	if _town_world.is_world_pos_on_zone_portal(wpos):
		trigger_zone_portal_travel(false)
		return
	_handle_tile_tap(cell)


func _handle_building_drop(src: Vector2i, dst: Vector2i) -> void:
	if src == dst or not MetaManager.is_valid_tile(dst):
		return
	if not MetaManager.is_tile_unlocked(dst):
		AudioManager.play_shield_block()
		_show_toast("Reach Floor %d to expand onto that tile." % MetaManager.get_tile_unlock_depth(dst), UITheme.GOLD_BRIGHT)
		return
	var dst_data := MetaManager.get_tile(dst)
	if dst_data.is_empty():
		var moved := MetaManager.get_tile(src)
		if MetaManager.move_tile(src, dst):
			AudioManager.play_ui_click()
			var tname := MetaManager.get_building_tier_name(str(moved.get("type", "")), int(moved.get("tier", 1)))
			_selected_cell = dst
			_show_toast("Moved %s" % tname, UITheme.CYAN)
			_town_world.rebuild_town()
			_town_world.play_bounce(dst, 1.14)
			sanctuary_updated.emit()
			refresh_all()
	elif _is_twin_tile(src, dst):
		_attempt_merge(src, dst)
	else:
		AudioManager.play_shield_block()
		_show_toast("Tile occupied by another building.", UITheme.EMBER_BRIGHT)


func _handle_tile_tap(cell: Vector2i) -> void:
	if not MetaManager.is_valid_tile(cell):
		close_drawers()
		return
	if not MetaManager.is_tile_unlocked(cell):
		if _drawer_mode != "none":
			close_drawers()
			return
		AudioManager.play_shield_block()
		_show_toast("Reach Floor %d to reclaim this plot." % MetaManager.get_tile_unlock_depth(cell), UITheme.GOLD_BRIGHT)
		return

	var tapped := MetaManager.get_tile(cell)
	var sel_occupied := _is_selected_occupied() and _drawer_mode == "inspect"

	if tapped.is_empty():
		AudioManager.play_ui_click()
		if _drawer_mode != "none" and _selected_cell == cell:
			close_drawers()
			return
		_selected_cell = cell
		open_build_drawer()
		refresh_all()
		return

	if sel_occupied and _is_twin_tile(_selected_cell, cell):
		_attempt_merge(_selected_cell, cell)
		return

	if _drawer_mode == "inspect" and _selected_cell == cell:
		AudioManager.play_ui_click()
		close_drawers()
		return

	AudioManager.play_ui_click()
	open_inspector_drawer(cell)
	refresh_all()


func _format_merge_cost(shard_cost: int, bp_cost: int) -> String:
	if bp_cost > 0 and shard_cost > 0:
		return "%d SHD + %d BP" % [shard_cost, bp_cost]
	if bp_cost > 0:
		return "%d BP" % bp_cost
	if shard_cost > 0:
		return "%d SHD" % shard_cost
	return "FREE"


func _attempt_merge(cell_a: Vector2i, cell_b: Vector2i) -> void:
	var res := MetaManager.merge_tiles(cell_a, cell_b)
	if bool(res.get("ok", false)):
		AudioManager.play_level_up()
		var btype := str(res.get("type", ""))
		var new_tier := int(res.get("tier", 2))
		var tname := MetaManager.get_building_tier_name(btype, new_tier)
		_selected_cell = cell_b
		_show_toast("Merged → %s (T%d)!" % [tname, new_tier], UITheme.GOLD_BRIGHT)
		if _town_world != null:
			_town_world.rebuild_town()
			_town_world.play_bounce(cell_b, 1.26)
		sanctuary_updated.emit()
		open_inspector_drawer(cell_b)
		refresh_all()
	else:
		var reason := str(res.get("reason", ""))
		var bp_need := int(res.get("bp_cost", 0))
		var shd_need := int(res.get("shard_cost", 0))
		if reason == "insufficient_both":
			AudioManager.play_shield_block()
			_show_toast("Need %s to merge!" % _format_merge_cost(shd_need, bp_need), UITheme.CRIMSON)
		elif reason == "insufficient_blueprints":
			AudioManager.play_shield_block()
			_show_toast("Need %d BP (Boss / Elite drops)" % bp_need, UITheme.CRIMSON)
		elif reason == "insufficient_shards":
			AudioManager.play_shield_block()
			_show_toast("Need %d SHD to merge!" % shd_need, UITheme.CRIMSON)
		else:
			AudioManager.play_ui_click()
			open_inspector_drawer(cell_b)
			refresh_all()


# ==============================================================================
# DEDICATED PHYSICAL ZONE JOURNEY CINEMATIC OVERLAY
# ==============================================================================

class _ZoneTravelOverlay extends Control:
	var _active: bool = false
	var _t: float = 0.0
	var _total_dur: float = 2.05
	var _swapped: bool = false
	var _from_zone: String = "zone_1"
	var _to_zone: String = "zone_2"
	var _hero_id: String = "kip"
	var _hero_tex_frames: Array[Texture2D] = []
	var _on_mid: Callable = Callable()
	var _on_done: Callable = Callable()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visible = false

	func start_journey(from_zone: String, to_zone: String, hero_id: String, on_midpoint: Callable, on_done: Callable) -> void:
		_from_zone = from_zone
		_to_zone = to_zone
		_hero_id = hero_id
		_on_mid = on_midpoint
		_on_done = on_done
		_t = 0.0
		_swapped = false
		_active = true
		visible = true
		_hero_tex_frames.clear()
		var sf := SpriteLibrary.get_hero_frames(hero_id)
		if sf != null and sf.has_animation("flight_dash_e"):
			for i in range(sf.get_frame_count("flight_dash_e")):
				_hero_tex_frames.append(sf.get_frame_texture("flight_dash_e", i))
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		var dt := clampf(delta, 0.0, 0.05)
		_t += dt
		if not _swapped and _t >= 0.92:
			_swapped = true
			if _on_mid.is_valid():
				_on_mid.call()
		if _t >= _total_dur:
			_active = false
			visible = false
			set_process(false)
			if _on_done.is_valid():
				_on_done.call()
			return
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var w := size.x if size.x > 10.0 else 360.0
		var h := size.y if size.y > 10.0 else 550.0
		var going_z2 := (_to_zone == "zone_2")

		# Smooth mist curtain opacity: clear during portal walk-in (0..0.42), full scenic pass (0.72..1.58), parts (1.58..2.05)
		var alpha := 0.0
		if _t < 0.42:
			alpha = 0.0
		elif _t < 0.78:
			alpha = smoothstep(0.42, 0.78, _t)
		elif _t < 1.58:
			alpha = 1.0
		else:
			alpha = 1.0 - smoothstep(1.58, _total_dur, _t)

		if alpha <= 0.01:
			return

		# 1. Atmospheric Shanshui / Citadel mountain-pass sky backdrop
		var bg_top := Color(0.06, 0.14, 0.19, alpha) if going_z2 else Color(0.11, 0.09, 0.15, alpha)
		var bg_bot := Color(0.14, 0.34, 0.36, alpha) if going_z2 else Color(0.24, 0.18, 0.15, alpha)
		for band in range(16):
			var frac := float(band) / 15.0
			var y0 := h * (float(band) / 16.0)
			var bh := h / 16.0 + 1.0
			draw_rect(Rect2(0.0, y0, w, bh), bg_top.lerp(bg_bot, frac))

		# 2. Parallax misty mountain peaks scrolling opposite travel direction!
		var scroll := (_t - 0.42) * (110.0 if going_z2 else -110.0)
		var mtn_far := Color(0.10, 0.24, 0.28, alpha * 0.85) if going_z2 else Color(0.16, 0.14, 0.20, alpha * 0.85)
		var mtn_near := Color(0.07, 0.18, 0.22, alpha * 0.92) if going_z2 else Color(0.12, 0.10, 0.14, alpha * 0.92)
		for i in range(-1, 5):
			var px := fposmod(float(i) * 140.0 - scroll * 0.45, w + 180.0) - 90.0
			var pts := PackedVector2Array([
				Vector2(px - 80.0, h * 0.68),
				Vector2(px, h * 0.34 + float((i * 29) % 36)),
				Vector2(px + 85.0, h * 0.68),
			])
			draw_colored_polygon(pts, mtn_far)
		for i in range(-1, 5):
			var px2 := fposmod(float(i) * 120.0 - scroll * 0.75, w + 160.0) - 80.0
			var pts2 := PackedVector2Array([
				Vector2(px2 - 70.0, h * 0.76),
				Vector2(px2, h * 0.48 + float((i * 19) % 28)),
				Vector2(px2 + 75.0, h * 0.76),
			])
			draw_colored_polygon(pts2, mtn_near)

		# 3. Drifting luminous mist clouds & wind streaks
		for c_i in range(6):
			var cx := fposmod(float(c_i) * 95.0 - scroll * (0.9 + float(c_i % 3) * 0.25), w + 160.0) - 80.0
			var cy := h * (0.36 + float(c_i) * 0.08)
			draw_circle(Vector2(cx, cy), 34.0 + float(c_i % 3) * 12.0, Color(0.76, 0.96, 0.94, alpha * 0.11))
		for s_i in range(8):
			var sx := fposmod(float(s_i) * 68.0 - scroll * 1.9, w + 80.0) - 40.0
			var sy := h * (0.28 + float(s_i) * 0.065)
			draw_line(Vector2(sx, sy), Vector2(sx + 28.0, sy), Color(0.82, 0.98, 1.0, alpha * 0.28), 1.4)

		# 4. Arched Stone Pass Bridge spanning across the valley!
		var bridge_y := h * 0.62
		draw_rect(Rect2(0.0, bridge_y, w, 14.0), Color(0.24, 0.24, 0.28, alpha))
		draw_rect(Rect2(0.0, bridge_y, w, 3.0), Color(0.84, 0.82, 0.74, alpha))
		for post_i in range(9):
			var bx := fposmod(float(post_i) * 48.0 - scroll * 1.25, w + 48.0) - 24.0
			draw_rect(Rect2(bx, bridge_y - 10.0, 5.0, 10.0), Color(0.72, 0.70, 0.64, alpha))
			if post_i % 2 == 0:
				draw_circle(Vector2(bx + 2.5, bridge_y - 12.0), 4.5, Color(1.0, 0.72, 0.28, alpha * 0.45))
				draw_circle(Vector2(bx + 2.5, bridge_y - 12.0), 2.0, Color(1.0, 0.92, 0.56, alpha))

		# 5. Player's Animated Soul Knight Chibi Hero physically running across the bridge!
		var travel_frac := clampf((_t - 0.52) / 1.10, 0.0, 1.0)
		var hx := lerpf(36.0, w - 36.0, travel_frac) if going_z2 else lerpf(w - 36.0, 36.0, travel_frac)
		var hop := absf(sin(_t * 16.0)) * 4.0
		if not _hero_tex_frames.is_empty():
			var f_idx := int(floor(_t * 14.0)) % _hero_tex_frames.size()
			var tex := _hero_tex_frames[f_idx]
			var sz := 58.0
			var draw_r := Rect2(hx - sz * 0.5, bridge_y - sz + 6.0 - hop, sz, sz)
			if not going_z2:
				draw_set_transform(Vector2(hx, 0.0), 0.0, Vector2(-1.0, 1.0))
				draw_texture_rect(tex, Rect2(-sz * 0.5, bridge_y - sz + 6.0 - hop, sz, sz), false, Color(1.0, 1.0, 1.0, alpha))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_texture_rect(tex, draw_r, false, Color(1.0, 1.0, 1.0, alpha))

		# 6. Journey Destination Banner & Physical Route Progress Track!
		var title_font := UITheme.get_display_font()
		var ui_font := UITheme.get_ui_bold_font()
		var sub_lbl := "CROSSING THE MISTY PASS" if going_z2 else "RETURNING THROUGH THE GATE"
		var dest_name := "YUNSHUI CLOISTER" if going_z2 else "IRONHAVEN"
		var dest_sub := "Zone II  •  Shanshui Canal Sanctuary" if going_z2 else "Zone I  •  Sunlit Citadel Valley"
		var accent := Color(0.45, 0.96, 0.94, alpha) if going_z2 else Color(1.0, 0.84, 0.40, alpha)

		draw_string(ui_font, Vector2(0.0, h * 0.22), sub_lbl, HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(0.86, 0.90, 0.94, alpha * 0.88))
		draw_string(title_font, Vector2(0.0, h * 0.28), dest_name, HORIZONTAL_ALIGNMENT_CENTER, w, 24, accent)
		draw_string(ui_font, Vector2(0.0, h * 0.32), dest_sub, HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(0.95, 0.94, 0.90, alpha * 0.90))

		# Route progress bar with origin & destination nodes
		var bar_y := h * 0.77
		var bar_x0 := 56.0
		var bar_x1 := w - 56.0
		draw_line(Vector2(bar_x0, bar_y), Vector2(bar_x1, bar_y), Color(1.0, 1.0, 1.0, alpha * 0.22), 3.0)
		var fill_x := lerpf(bar_x0, bar_x1, travel_frac)
		draw_line(Vector2(bar_x0, bar_y), Vector2(fill_x, bar_y), accent, 3.5)
		draw_circle(Vector2(bar_x0, bar_y), 5.0, Color(0.92, 0.88, 0.78, alpha))
		draw_circle(Vector2(bar_x1, bar_y), 5.0, accent)
		draw_circle(Vector2(fill_x, bar_y), 6.0, Color(1.0, 1.0, 1.0, alpha))
		var from_short := "IRONHAVEN" if going_z2 else "YUNSHUI"
		var to_short := "YUNSHUI" if going_z2 else "IRONHAVEN"
		draw_string(ui_font, Vector2(bar_x0 - 36.0, bar_y + 18.0), from_short, HORIZONTAL_ALIGNMENT_CENTER, 72.0, 9, Color(0.80, 0.80, 0.86, alpha * 0.85))
		draw_string(ui_font, Vector2(bar_x1 - 36.0, bar_y + 18.0), to_short, HORIZONTAL_ALIGNMENT_CENTER, 72.0, 9, accent)
