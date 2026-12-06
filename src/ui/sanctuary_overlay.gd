class_name SanctuaryOverlay
extends CanvasLayer

## Town Sanctuary 20x20 Zoomable Sandbox Hub (360x640 Portrait, layer = 38).
## Lets players zoom/pan across a lively 20x20 town, construct 6 daily-life trades,
## freely drag buildings anywhere on unlocked territory, merge identical twins (T1->T5),
## and unlock the Zone Waygate once all 6 trades reach T5.

signal sanctuary_closed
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

var _backdrop: ColorRect
var _main_frame: PanelContainer
var _subtitle_lbl: Label
var _shards_lbl: Label
var _bp_lbl: Label
var _best_lbl: Label
var _t5_lbl: Label

var _vp_container: SubViewportContainer
var _sub_viewport: SubViewport
var _town_world: Node2D
var _zoom_lbl: Label
var _portal_btn: Button

var _dock_panel: PanelContainer
var _dock_vbox: VBoxContainer
var _totals_lbl: Label

var _selected_cell: Vector2i = Vector2i(8, 9)
var _force_build_dock: bool = false
var _status_message: String = ""
var _status_color: Color = Color(0.86, 0.84, 0.78)

# Viewport pan / building free-drag state
var _left_down: bool = false
var _right_pan_down: bool = false
var _drag_mode: String = "none" # "none" | "pan" | "building"
var _press_pos: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _press_tile: Vector2i = Vector2i(-1, -1)


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func open_sanctuary() -> void:
	_selected_cell = _find_default_selection()
	_force_build_dock = false
	_left_down = false
	_right_pan_down = false
	_drag_mode = "none"
	_status_message = "Drag buildings freely, pinch/wheel to zoom, merge twins!"
	_status_color = Color(0.86, 0.84, 0.78)
	if _town_world != null:
		_town_world.reset_camera()
		_town_world.rebuild_town()
	_refresh_all()
	visible = true

	_main_frame.scale = Vector2(0.92, 0.92)
	_main_frame.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_main_frame, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_main_frame, "modulate:a", 1.0, 0.14)


func close_sanctuary() -> void:
	visible = false
	sanctuary_closed.emit()


func _find_default_selection() -> Vector2i:
	var nearest := MetaManager.find_nearest_empty_tile(Vector2i(8, 9))
	if MetaManager.is_valid_tile(nearest):
		return nearest
	return Vector2i(8, 9)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.025, 0.035, 0.94)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_main_frame = PanelContainer.new()
	_main_frame.position = Vector2(8, 8)
	_main_frame.size = Vector2(344, 624)
	_main_frame.pivot_offset = Vector2(172, 312)
	UITheme.apply_panel_style(_main_frame, "gold", 8, 6)
	_backdrop.add_child(_main_frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 4)
	_main_frame.add_child(root_vbox)

	# 1. Header
	var header_vbox := VBoxContainer.new()
	header_vbox.add_theme_constant_override("separation", 1)
	root_vbox.add_child(header_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "Town Sanctuary"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(title_lbl, 24, Color(0.98, 0.82, 0.36))
	header_vbox.add_child(title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "Drag buildings freely, pinch/wheel to zoom, merge twins!"
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.clip_text = true
	UITheme.apply_body_label(_subtitle_lbl, 11, Color(0.86, 0.84, 0.78))
	header_vbox.add_child(_subtitle_lbl)

	var curr_panel := PanelContainer.new()
	UITheme.apply_panel_style(curr_panel, "stone", 6, 3)
	header_vbox.add_child(curr_panel)

	var curr_hbox := HBoxContainer.new()
	curr_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	curr_hbox.add_theme_constant_override("separation", 6)
	curr_panel.add_child(curr_hbox)

	_shards_lbl = Label.new()
	UITheme.apply_pixel_label(_shards_lbl, 8, Color(1.0, 0.84, 0.34), true)
	curr_hbox.add_child(_shards_lbl)

	_add_sep(curr_hbox)

	_bp_lbl = Label.new()
	UITheme.apply_pixel_label(_bp_lbl, 8, Color(0.42, 0.90, 1.0), true)
	curr_hbox.add_child(_bp_lbl)

	_add_sep(curr_hbox)

	_best_lbl = Label.new()
	UITheme.apply_pixel_label(_best_lbl, 8, Color(0.82, 0.80, 0.76), false)
	curr_hbox.add_child(_best_lbl)

	_add_sep(curr_hbox)

	_t5_lbl = Label.new()
	UITheme.apply_pixel_label(_t5_lbl, 8, Color(0.62, 1.0, 0.74), true)
	curr_hbox.add_child(_t5_lbl)

	# 2. Zoomable / Pannable 20x20 Town Sandbox Viewport
	var vp_frame := PanelContainer.new()
	vp_frame.custom_minimum_size = Vector2(328, 250)
	UITheme.apply_panel_style(vp_frame, "stone", 2, 2)
	root_vbox.add_child(vp_frame)

	var vp_holder := Control.new()
	vp_holder.custom_minimum_size = Vector2(324, 246)
	vp_holder.clip_contents = true
	vp_frame.add_child(vp_holder)

	_vp_container = SubViewportContainer.new()
	_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vp_container.gui_input.connect(_on_viewport_gui_input)
	vp_holder.add_child(_vp_container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.size = Vector2i(324, 246)
	_sub_viewport.handle_input_locally = false
	_sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_sub_viewport)

	_town_world = TOWN_WORLD_SCRIPT.new()
	_sub_viewport.add_child(_town_world)

	# Floating HUD controls inside viewport corners
	var hud_overlay := Control.new()
	hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_holder.add_child(hud_overlay)

	var top_left_row := HBoxContainer.new()
	top_left_row.position = Vector2(5, 5)
	top_left_row.add_theme_constant_override("separation", 4)
	top_left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_overlay.add_child(top_left_row)

	var zoom_pill := PanelContainer.new()
	zoom_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_panel_style(zoom_pill, "stone", 4, 2)
	top_left_row.add_child(zoom_pill)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "0.8x"
	_zoom_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_pixel_label(_zoom_lbl, 8, Color(0.86, 0.88, 0.94), false)
	zoom_pill.add_child(_zoom_lbl)

	_portal_btn = Button.new()
	_portal_btn.text = "GATE 0/6"
	_portal_btn.custom_minimum_size = Vector2(72, 20)
	_portal_btn.focus_mode = Control.FOCUS_NONE
	_portal_btn.pressed.connect(_on_portal_pressed)
	top_left_row.add_child(_portal_btn)

	var zoom_row := HBoxContainer.new()
	zoom_row.position = Vector2(236, 5)
	zoom_row.add_theme_constant_override("separation", 3)
	zoom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_overlay.add_child(zoom_row)

	for spec in [
		{"txt": "+", "fn": func() -> void: _step_zoom(1.25)},
		{"txt": "-", "fn": func() -> void: _step_zoom(0.8)},
		{"txt": "CTR", "fn": _on_reset_camera_pressed},
	]:
		var zb := Button.new()
		zb.text = str(spec["txt"])
		zb.custom_minimum_size = Vector2(26 if str(spec["txt"]) != "CTR" else 30, 20)
		zb.focus_mode = Control.FOCUS_NONE
		UITheme.apply_button_style(zb, "iron", Color(0.95, 0.94, 0.90), 8)
		zb.pressed.connect(spec["fn"] as Callable)
		zoom_row.add_child(zb)

	# 3. Context Action / 6-Building Dock
	_dock_panel = PanelContainer.new()
	_dock_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock_panel.custom_minimum_size = Vector2(0, 174)
	UITheme.apply_panel_style(_dock_panel, "stone", 6, 5)
	root_vbox.add_child(_dock_panel)

	_dock_vbox = VBoxContainer.new()
	_dock_vbox.add_theme_constant_override("separation", 4)
	_dock_panel.add_child(_dock_vbox)

	# 4. Option-A Totals Strip
	var totals_panel := PanelContainer.new()
	UITheme.apply_panel_style(totals_panel, "stone", 5, 3)
	root_vbox.add_child(totals_panel)

	_totals_lbl = Label.new()
	_totals_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_totals_lbl.clip_text = true
	UITheme.apply_pixel_label(_totals_lbl, 8, Color(0.88, 0.86, 0.80), false)
	totals_panel.add_child(_totals_lbl)

	# 5. Return to Crypt CTA
	var return_btn := Button.new()
	return_btn.text = "RETURN TO CRYPT"
	return_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_button_style(return_btn, "ember", Color(1.0, 0.96, 0.88), 10)
	return_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_sanctuary()
	)
	root_vbox.add_child(return_btn)


func _add_sep(parent: Control) -> void:
	var sep := Label.new()
	sep.text = "|"
	UITheme.apply_pixel_label(sep, 8, Color(0.46, 0.44, 0.50), false)
	parent.add_child(sep)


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


func _refresh_zoom_label() -> void:
	if _zoom_lbl != null and _town_world != null:
		_zoom_lbl.text = "%.1fx" % _town_world.get_zoom_value()


func _set_status(msg: String, color: Color = Color(0.86, 0.84, 0.78)) -> void:
	_status_message = msg
	_status_color = color
	if _subtitle_lbl != null:
		_subtitle_lbl.text = msg
		UITheme.apply_body_label(_subtitle_lbl, 11, color)


func _refresh_all() -> void:
	_refresh_header()
	_refresh_world()
	_refresh_dock()
	_refresh_totals()
	_refresh_zoom_label()


func _refresh_header() -> void:
	if _shards_lbl != null:
		_shards_lbl.text = "SHD:%d" % MetaManager.relic_shards
	if _bp_lbl != null:
		_bp_lbl.text = "BP:%d" % MetaManager.blueprints
	if _best_lbl != null:
		_best_lbl.text = "BEST:F%d" % MetaManager.best_wave
	var done_cnt := MetaManager.get_completed_t5_count()
	var total_trades := MetaManager.VALID_BUILDING_IDS.size()
	if _t5_lbl != null:
		_t5_lbl.text = "T5:%d/%d" % [done_cnt, total_trades]
	if _portal_btn != null:
		if MetaManager.is_zone_complete():
			_portal_btn.text = "PORTAL READY!"
			UITheme.apply_button_style(_portal_btn, "gold", Color(1.0, 0.96, 0.80), 8)
		else:
			_portal_btn.text = "GATE %d/%d" % [done_cnt, total_trades]
			UITheme.apply_button_style(_portal_btn, "iron", Color(0.74, 0.78, 0.86), 8)
	if _subtitle_lbl != null:
		_subtitle_lbl.text = _status_message
		UITheme.apply_body_label(_subtitle_lbl, 11, _status_color)


func _refresh_world() -> void:
	if _town_world == null:
		return
	var twins: Array[Vector2i] = []
	if _is_selected_occupied() and not _force_build_dock:
		twins = MetaManager.find_matching_twin_tiles(_selected_cell)
	_town_world.set_selection_state(_selected_cell, twins)


func _refresh_totals() -> void:
	if _totals_lbl == null:
		return
	var dmg_pct := int(round(MetaManager.get_damage_bonus() * 100.0))
	var hp_bonus := MetaManager.get_max_hp_bonus()
	var prosp_pct := int(round(MetaManager.get_town_prosperity_bonus() * 100.0))
	var rune_slots := MetaManager.get_max_rune_slots()
	var pass_slots := MetaManager.get_max_passive_slots()
	_totals_lbl.text = "+%d%% DMG | +%d HP | +%d%% PROSP | R:%d/5 | P:%d/4" % [
		dmg_pct,
		hp_bonus,
		prosp_pct,
		rune_slots,
		pass_slots,
	]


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


func _refresh_dock() -> void:
	for c in _dock_vbox.get_children():
		c.queue_free()
	if _is_selected_occupied() and not _force_build_dock:
		_build_occupied_inspector(_selected_cell)
	else:
		_build_tier1_dock()


func _build_tier1_dock() -> void:
	var target_cell := _resolve_build_target_tile()
	var hdr_row := HBoxContainer.new()
	_dock_vbox.add_child(hdr_row)

	var hdr := Label.new()
	if MetaManager.is_valid_tile(target_cell):
		hdr.text = "BUILD T1 @ (%d,%d)" % [target_cell.x + 1, target_cell.y + 1]
	else:
		hdr.text = "TOWN FULL - MERGE TWINS!"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(hdr, 8, Color(0.98, 0.82, 0.36) if MetaManager.is_valid_tile(target_cell) else Color(0.98, 0.48, 0.34), true)
	hdr_row.add_child(hdr)

	var b_count := MetaManager.get_town_building_count()
	var free_cnt := MetaManager.get_empty_unlocked_tile_count()
	var plots_lbl := Label.new()
	plots_lbl.text = "BLDG:%d | FREE:%d" % [b_count, free_cnt]
	UITheme.apply_pixel_label(plots_lbl, 8, Color(0.72, 0.78, 0.86), false)
	hdr_row.add_child(plots_lbl)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock_vbox.add_child(grid)

	for def in MetaManager.get_building_defs():
		var btype := str(def.get("id", "forge"))
		var cost := MetaManager.get_build_cost(btype)
		var can_afford := MetaManager.is_valid_tile(target_cell) and MetaManager.relic_shards >= cost
		var short_name := str(def.get("short_name", btype.to_upper()))
		var bcol: Color = def.get("color", Color(0.95, 0.75, 0.35))

		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.text = ""
		if can_afford:
			UITheme.apply_panel_button_style(b, "gold", Color(0.96, 0.94, 0.92, 1.0), Color(1.14, 1.10, 1.04, 1.0))
		else:
			UITheme.apply_panel_button_style(b, "stone", Color(0.72, 0.70, 0.75, 0.94), Color(0.86, 0.84, 0.88, 0.98))

		var hbox := HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 3)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hbox)

		var tex := TOWN_WORLD_SCRIPT.load_building_tex("%s_t1.png" % btype)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(32, 32)
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(tr)

		var tvbox := VBoxContainer.new()
		tvbox.alignment = BoxContainer.ALIGNMENT_CENTER
		tvbox.add_theme_constant_override("separation", 1)
		tvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(tvbox)

		var n_lbl := Label.new()
		n_lbl.text = short_name
		UITheme.apply_pixel_label(n_lbl, 8, bcol.lightened(0.22) if can_afford else Color(0.72, 0.70, 0.74), true)
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvbox.add_child(n_lbl)

		var c_lbl := Label.new()
		c_lbl.text = "%d SHD" % cost
		UITheme.apply_pixel_label(c_lbl, 8, Color(1.0, 0.86, 0.34) if can_afford else Color(0.86, 0.42, 0.38), false)
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvbox.add_child(c_lbl)

		b.pressed.connect(func() -> void: _on_build_pressed(btype))
		grid.add_child(b)

	var tip := Label.new()
	if MetaManager.has_any_mergeable_pair():
		tip.text = "Tap/drag matching twins to merge! Extra buildings boost Prosperity."
		UITheme.apply_body_label(tip, 10, Color(1.0, 0.86, 0.36))
	else:
		tip.text = "Drag buildings anywhere on unlocked cobbles. Pan empty ground."
		UITheme.apply_body_label(tip, 10, Color(0.78, 0.80, 0.86))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.clip_text = true
	_dock_vbox.add_child(tip)


func _build_occupied_inspector(cell: Vector2i) -> void:
	var data := MetaManager.get_tile(cell)
	var btype := str(data.get("type", "forge"))
	var tier := clampi(int(data.get("tier", 1)), 1, MetaManager.MAX_BUILDING_TIER)
	var def := MetaManager.get_building_def(btype)
	var tier_name := MetaManager.get_building_tier_name(btype, tier)
	var bcol: Color = def.get("color", Color(0.95, 0.80, 0.35))
	var twins := MetaManager.find_matching_twin_tiles(cell)
	var is_best := MetaManager.is_tile_best_of_type(cell)

	# Row 1: Tier Name + Option-A Role Tag
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	_dock_vbox.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = "%s (T%d)" % [tier_name.to_upper(), tier]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	UITheme.apply_pixel_label(name_lbl, 9, bcol.lightened(0.22), true)
	top_row.add_child(name_lbl)

	var role_lbl := Label.new()
	if is_best:
		role_lbl.text = "BEST TIER"
		UITheme.apply_pixel_label(role_lbl, 8, Color(0.55, 1.0, 0.72), true)
	else:
		role_lbl.text = "+PROSPERITY"
		UITheme.apply_pixel_label(role_lbl, 8, Color(0.45, 0.88, 1.0), false)
	top_row.add_child(role_lbl)

	# Row 2: Active Effect & Milestone Description
	var desc_lbl := Label.new()
	desc_lbl.text = str(def.get("milestone_desc", def.get("short_role", "")))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UITheme.apply_body_label(desc_lbl, 11, Color(0.88, 0.90, 0.94))
	_dock_vbox.add_child(desc_lbl)

	# Row 3: Merge Hint
	var hint_lbl := Label.new()
	hint_lbl.clip_text = true
	if tier >= MetaManager.MAX_BUILDING_TIER:
		hint_lbl.text = "MAX TIER LANDMARK - COUNTS TOWARD ZONE PORTAL!"
		UITheme.apply_pixel_label(hint_lbl, 8, Color(0.55, 1.0, 0.74), true)
	elif not twins.is_empty():
		var costs := MetaManager.get_merge_costs(tier)
		var shd_cost := int(costs.get("shards", 0))
		var bp_cost := int(costs.get("bp", 0))
		var cost_str := _format_merge_cost(shd_cost, bp_cost)
		if MetaManager.relic_shards >= shd_cost and MetaManager.blueprints >= bp_cost:
			hint_lbl.text = "TAP OR DRAG GLOWING TWIN TO MERGE (%s)!" % cost_str
			UITheme.apply_pixel_label(hint_lbl, 8, Color(1.0, 0.84, 0.28), true)
		else:
			hint_lbl.text = "TWIN READY - NEED %s TO MERGE" % cost_str
			UITheme.apply_pixel_label(hint_lbl, 8, Color(0.98, 0.48, 0.34), true)
	else:
		var short_n := str(def.get("short_name", btype.to_upper()))
		hint_lbl.text = "BUILD ANOTHER T%d %s TO MERGE -> T%d" % [tier, short_n, tier + 1]
		UITheme.apply_pixel_label(hint_lbl, 8, Color(0.62, 0.88, 1.0), false)
	_dock_vbox.add_child(hint_lbl)

	# Row 4: Actions
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	_dock_vbox.add_child(act_row)

	var refund := MetaManager.get_salvage_refund_tile(cell)
	var salvage_btn := Button.new()
	salvage_btn.text = "SALVAGE (+%d SHD)" % refund
	salvage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	salvage_btn.custom_minimum_size = Vector2(0, 28)
	UITheme.apply_button_style(salvage_btn, "iron", Color(1.0, 0.78, 0.74), 8)
	salvage_btn.pressed.connect(func() -> void: _on_salvage_pressed(cell))
	act_row.add_child(salvage_btn)

	var build_new_btn := Button.new()
	build_new_btn.text = "BUILD NEW"
	build_new_btn.custom_minimum_size = Vector2(106, 28)
	var has_empty := MetaManager.get_empty_unlocked_tile_count() > 0
	UITheme.apply_button_style(build_new_btn, "gold" if has_empty else "iron", Color(1.0, 0.96, 0.84), 8)
	build_new_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_force_build_dock = true
		var empty_cell := MetaManager.find_nearest_empty_tile(_selected_cell)
		if MetaManager.is_valid_tile(empty_cell):
			_selected_cell = empty_cell
			_force_build_dock = false
		_refresh_all()
	)
	act_row.add_child(build_new_btn)


func _resolve_build_target_tile() -> Vector2i:
	if MetaManager.is_valid_tile(_selected_cell) and MetaManager.is_tile_unlocked(_selected_cell) and MetaManager.get_tile(_selected_cell).is_empty():
		return _selected_cell
	return MetaManager.find_nearest_empty_tile(Vector2i(10, 10))


func _on_build_pressed(btype: String) -> void:
	var target := _resolve_build_target_tile()
	if not MetaManager.is_valid_tile(target):
		AudioManager.play_shield_block()
		_set_status("Town courtyard full! Merge twins or reach deeper Floors.", Color(0.98, 0.56, 0.36))
		return
	var cost := MetaManager.get_build_cost(btype)
	if MetaManager.relic_shards < cost:
		AudioManager.play_shield_block()
		var def := MetaManager.get_building_def(btype)
		_set_status("Need %d SHD to build %s." % [cost, str(def.get("name", btype))], Color(0.98, 0.52, 0.38))
		return
	if MetaManager.build_at_tile(btype, target):
		AudioManager.play_ui_click()
		_selected_cell = target
		_force_build_dock = false
		var tname := MetaManager.get_building_tier_name(btype, 1)
		_set_status("Built %s at (%d,%d)!" % [tname, target.x + 1, target.y + 1], Color(0.62, 1.0, 0.78))
		if _town_world != null:
			_town_world.rebuild_town()
			_town_world.play_bounce(target, 1.18)
		sanctuary_updated.emit()
		_refresh_all()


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
		_force_build_dock = false
		_set_status("Salvaged %s for +%d SHD." % [tname, refund], Color(1.0, 0.84, 0.38))
		if _town_world != null:
			_town_world.rebuild_town()
		sanctuary_updated.emit()
		_refresh_all()


func _on_portal_pressed() -> void:
	if MetaManager.is_zone_complete():
		AudioManager.play_level_up()
		if _town_world != null:
			_town_world.focus_waygate()
			_refresh_zoom_label()
		_set_status("All 6 T5 Landmarks complete! Zone 2 Waygate unlocks in Phase 3.", Color(0.45, 0.96, 1.0))
	else:
		AudioManager.play_ui_click()
		var done := MetaManager.get_completed_t5_count()
		var total := MetaManager.VALID_BUILDING_IDS.size()
		_set_status("Upgrade all 6 trades to T5 (%d/%d) to activate the Zone Portal!" % [done, total], Color(0.98, 0.82, 0.38))
	_refresh_header()


func _on_viewport_gui_input(event: InputEvent) -> void:
	if _town_world == null or _vp_container == null:
		return
	var vp_size := _vp_container.size

	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		_town_world.set_zoom_around_point(_town_world.get_zoom_value() * mg.factor, mg.position, vp_size)
		_refresh_zoom_label()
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
					_handle_tile_tap(_press_tile)
				_left_down = false
				_drag_mode = "none"
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _right_pan_down:
			_town_world.pan_by_screen_delta(mm.position - _last_drag_pos)
			_last_drag_pos = mm.position
			return
		if _left_down:
			if _drag_mode == "none" and mm.position.distance_to(_press_pos) > 8.0:
				if MetaManager.is_valid_tile(_press_tile) and MetaManager.is_tile_unlocked(_press_tile) and not MetaManager.get_tile(_press_tile).is_empty():
					_drag_mode = "building"
					_selected_cell = _press_tile
					_force_build_dock = false
					_refresh_world()
					_refresh_dock()
				else:
					_drag_mode = "pan"
			if _drag_mode == "pan":
				_town_world.pan_by_screen_delta(mm.position - _last_drag_pos)
				_last_drag_pos = mm.position
			elif _drag_mode == "building":
				var hover: Vector2i = _town_world.screen_to_tile(mm.position, vp_size)
				_town_world.set_drag_state(true, _press_tile, hover)


func _handle_building_drop(src: Vector2i, dst: Vector2i) -> void:
	if src == dst or not MetaManager.is_valid_tile(dst):
		return
	if not MetaManager.is_tile_unlocked(dst):
		AudioManager.play_shield_block()
		var req := MetaManager.get_tile_unlock_depth(dst)
		_set_status("Reach Floor %d to expand town onto that tile!" % req, Color(0.98, 0.72, 0.36))
		_refresh_header()
		return
	var dst_data := MetaManager.get_tile(dst)
	if dst_data.is_empty():
		var moved := MetaManager.get_tile(src)
		if MetaManager.move_tile(src, dst):
			AudioManager.play_ui_click()
			var tname := MetaManager.get_building_tier_name(str(moved.get("type", "")), int(moved.get("tier", 1)))
			_selected_cell = dst
			_force_build_dock = false
			_set_status("Moved %s to (%d,%d)." % [tname, dst.x + 1, dst.y + 1], Color(0.62, 0.92, 1.0))
			_town_world.rebuild_town()
			_town_world.play_bounce(dst, 1.14)
			sanctuary_updated.emit()
			_refresh_all()
	elif _is_twin_tile(src, dst):
		_attempt_merge(src, dst)
	else:
		AudioManager.play_shield_block()
		_set_status("Tile occupied by a different building.", Color(0.98, 0.56, 0.36))
		_refresh_header()


func _handle_tile_tap(cell: Vector2i) -> void:
	if not MetaManager.is_valid_tile(cell):
		return
	if not MetaManager.is_tile_unlocked(cell):
		AudioManager.play_shield_block()
		var req := MetaManager.get_tile_unlock_depth(cell)
		_set_status("Reach Floor %d to reclaim this plot." % req, Color(0.98, 0.72, 0.36))
		_refresh_header()
		return

	var tapped := MetaManager.get_tile(cell)
	var sel_occupied := _is_selected_occupied() and not _force_build_dock

	if tapped.is_empty():
		AudioManager.play_ui_click()
		_selected_cell = cell
		_force_build_dock = false
		_set_status("Tile (%d,%d) selected - pick a trade below to build." % [cell.x + 1, cell.y + 1], Color(0.88, 0.86, 0.80))
		_refresh_all()
		return

	if sel_occupied and _is_twin_tile(_selected_cell, cell):
		_attempt_merge(_selected_cell, cell)
		return

	if _selected_cell == cell and not _force_build_dock:
		AudioManager.play_ui_click()
		_force_build_dock = true
		_set_status("Pick a trade below or drag buildings anywhere!", Color(0.86, 0.84, 0.78))
		_refresh_all()
		return

	AudioManager.play_ui_click()
	_selected_cell = cell
	_force_build_dock = false
	var btype := str(tapped.get("type", ""))
	var tier := int(tapped.get("tier", 1))
	var tname := MetaManager.get_building_tier_name(btype, tier)
	var twins := MetaManager.find_matching_twin_tiles(cell)
	if not twins.is_empty() and tier < MetaManager.MAX_BUILDING_TIER:
		var costs := MetaManager.get_merge_costs(tier)
		var cost_str := _format_merge_cost(int(costs.get("shards", 0)), int(costs.get("bp", 0)))
		_set_status("%s selected - tap/drag glowing twin to merge (%s)!" % [tname, cost_str], Color(1.0, 0.86, 0.34))
	else:
		_set_status("%s (T%d) selected - drag onto any empty tile to move." % [tname, tier], Color(0.86, 0.88, 0.94))
	_refresh_all()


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
		_force_build_dock = false
		_set_status("MERGED -> %s (T%d)!" % [tname, new_tier], Color(1.0, 0.88, 0.32))
		if _town_world != null:
			_town_world.rebuild_town()
			_town_world.play_bounce(cell_b, 1.26)
		sanctuary_updated.emit()
		_refresh_all()
	else:
		var reason := str(res.get("reason", ""))
		var bp_need := int(res.get("bp_cost", 0))
		var shd_need := int(res.get("shard_cost", 0))
		if reason == "insufficient_both":
			AudioManager.play_shield_block()
			_set_status("Need %s to merge!" % _format_merge_cost(shd_need, bp_need), Color(0.98, 0.44, 0.34))
			_refresh_header()
		elif reason == "insufficient_blueprints":
			AudioManager.play_shield_block()
			_set_status("Need %d BP (Drop from Bosses/Elites)" % bp_need, Color(0.98, 0.44, 0.34))
			_refresh_header()
		elif reason == "insufficient_shards":
			AudioManager.play_shield_block()
			_set_status("Need %d SHD to merge!" % shd_need, Color(0.98, 0.44, 0.34))
			_refresh_header()
		else:
			AudioManager.play_ui_click()
			_selected_cell = cell_b
			_force_build_dock = false
			_refresh_all()
