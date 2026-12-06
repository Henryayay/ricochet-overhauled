class_name DraftOverlay
extends CanvasLayer

## Level-Up & Fusion Core Dual-Track Drafting Screen (360x640 Portrait).
## Supports Active Runes + Tactical Passives, Tier-1 Lv.3 Evolutions (freeing 2 Rune slots!),
## Tier-2 Apex Hybrids, an interactive Evolution & Apex Codex drawer, dual slot rows,
## Reroll, and Banish.

signal draft_opened
signal draft_closed

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _panel_root: Control
var _header_panel: PanelContainer
var _title_lbl: Label
var _subtitle_lbl: Label
var _codex_btn: Button

var _cards_vbox: VBoxContainer
var _codex_panel: PanelContainer
var _codex_vbox: VBoxContainer

var _rune_hdr_lbl: Label
var _evo_count_lbl: Label
var _rune_slots_hbox: HBoxContainer
var _passive_hdr_lbl: Label
var _passive_slots_hbox: HBoxContainer
var _reroll_btn: Button
var _banish_btn: Button

var _pending_queue: Array[Dictionary] = []
var _is_open: bool = false
var _current_mode: String = "level_up"
var _banish_mode: bool = false
var _codex_open: bool = false
var _current_offers: Array[Dictionary] = []


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false
	_connect_signals()


func _connect_signals() -> void:
	if not RunManager.level_up_requested.is_connected(_on_level_up_requested):
		RunManager.level_up_requested.connect(_on_level_up_requested)
	if not RunManager.fusion_core_picked_up.is_connected(_on_fusion_core_picked_up):
		RunManager.fusion_core_picked_up.connect(_on_fusion_core_picked_up)


func is_draft_open() -> bool:
	return _is_open


func clear_queue() -> void:
	_pending_queue.clear()
	_is_open = false
	_banish_mode = false
	_codex_open = false
	if _codex_panel != null:
		_codex_panel.visible = false
	if _cards_vbox != null:
		_cards_vbox.visible = true
	visible = false


func _on_level_up_requested(new_level: int) -> void:
	_enqueue_draft({"mode": "level_up", "level": new_level})


func _on_fusion_core_picked_up() -> void:
	_enqueue_draft({"mode": "fusion_core", "level": RunManager.level})


func _enqueue_draft(req: Dictionary) -> void:
	if not RunManager.is_run_active:
		return
	if _is_open:
		_pending_queue.append(req)
		return
	_open_draft(req)


func _open_draft(req: Dictionary) -> void:
	_is_open = true
	_banish_mode = false
	_codex_open = false
	_current_mode = str(req.get("mode", "level_up"))
	var lv: int = int(req.get("level", RunManager.level))

	if _current_mode == "fusion_core":
		UITheme.apply_panel_style(_header_panel, "gold", 10, 7)
		_title_lbl.text = "APEX RELIC ACQUIRED"
		UITheme.apply_pixel_label(_title_lbl, 10, Color(1.0, 0.84, 0.32), true)
		_subtitle_lbl.text = "Paused - forge an Evolution, Apex Hybrid, or upgrade."
	else:
		UITheme.apply_panel_style(_header_panel, "stone", 10, 7)
		_title_lbl.text = "LEVEL %d - DRAFT" % lv
		UITheme.apply_pixel_label(_title_lbl, 11, Color(0.98, 0.86, 0.54), true)
		_subtitle_lbl.text = "Paused - level paired Runes to Lv.3 to evolve!"

	_sync_codex_visibility()
	_generate_offers()
	_rebuild_cards()
	_rebuild_bottom_strip()

	visible = true
	draft_opened.emit()

	_panel_root.scale = Vector2(0.88, 0.88)
	_panel_root.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_panel_root, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel_root, "modulate:a", 1.0, 0.13)


func _close_current_draft() -> void:
	_banish_mode = false
	_codex_open = false
	_sync_codex_visibility()
	if not _pending_queue.is_empty() and RunManager.is_run_active:
		var next_req: Dictionary = _pending_queue.pop_front()
		_open_draft(next_req)
		return
	_is_open = false
	visible = false
	draft_closed.emit()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.025, 0.035, 0.94)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_panel_root = Control.new()
	_panel_root.position = Vector2(0, 0)
	_panel_root.size = Vector2(360, 640)
	_panel_root.pivot_offset = Vector2(180, 340)
	_panel_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop.add_child(_panel_root)

	# 1. Opaque 9-slice Header Banner (y = 26..94 — cleanly covers Boss HP bar underneath)
	_header_panel = PanelContainer.new()
	_header_panel.position = Vector2(10, 26)
	_header_panel.size = Vector2(340, 68)
	UITheme.apply_panel_style(_header_panel, "stone", 10, 7)
	_panel_root.add_child(_header_panel)

	var hdr_vbox := VBoxContainer.new()
	hdr_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_vbox.add_theme_constant_override("separation", 3)
	_header_panel.add_child(hdr_vbox)

	var hdr_top := HBoxContainer.new()
	hdr_top.add_theme_constant_override("separation", 6)
	hdr_vbox.add_child(hdr_top)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(_title_lbl, 11, Color(0.98, 0.86, 0.54), true)
	hdr_top.add_child(_title_lbl)

	_codex_btn = Button.new()
	_codex_btn.text = "CODEX"
	_codex_btn.custom_minimum_size = Vector2(62, 24)
	UITheme.apply_button_style(_codex_btn, "gold", Color(1.0, 0.96, 0.84), 8)
	_codex_btn.pressed.connect(_on_codex_toggled)
	hdr_top.add_child(_codex_btn)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_subtitle_lbl.clip_text = true
	UITheme.apply_body_label(_subtitle_lbl, 11, Color(0.86, 0.84, 0.80))
	hdr_vbox.add_child(_subtitle_lbl)

	# 2. 3 Cards stack in middle thumb zone (y = 98..486)
	_cards_vbox = VBoxContainer.new()
	_cards_vbox.position = Vector2(10, 98)
	_cards_vbox.size = Vector2(340, 388)
	_cards_vbox.add_theme_constant_override("separation", 6)
	_panel_root.add_child(_cards_vbox)

	# 2b. Opaque 9-slice Interactive Evolution & Apex Codex Drawer (covers cards when toggled)
	_codex_panel = PanelContainer.new()
	_codex_panel.position = Vector2(10, 98)
	_codex_panel.size = Vector2(340, 388)
	_codex_panel.visible = false
	UITheme.apply_panel_style(_codex_panel, "gold", 9, 8)
	_panel_root.add_child(_codex_panel)

	var codex_scroll := ScrollContainer.new()
	codex_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_codex_panel.add_child(codex_scroll)

	_codex_vbox = VBoxContainer.new()
	_codex_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_vbox.add_theme_constant_override("separation", 5)
	codex_scroll.add_child(_codex_vbox)

	# 3. Bottom Dual-Track Slot Strip + Reroll / Banish (y = 492..632)
	var bottom_panel := PanelContainer.new()
	bottom_panel.position = Vector2(8, 492)
	bottom_panel.size = Vector2(344, 140)
	UITheme.apply_panel_style(bottom_panel, "stone", 8, 7)
	_panel_root.add_child(bottom_panel)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 5)
	bottom_panel.add_child(b_vbox)

	# Row 1: Runes + Evolution count
	var rune_row := HBoxContainer.new()
	rune_row.add_theme_constant_override("separation", 4)
	b_vbox.add_child(rune_row)

	var rune_meta := VBoxContainer.new()
	rune_meta.custom_minimum_size = Vector2(74, 34)
	rune_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	rune_meta.add_theme_constant_override("separation", 1)
	rune_row.add_child(rune_meta)

	_rune_hdr_lbl = Label.new()
	_rune_hdr_lbl.text = "RUNES 0/3"
	UITheme.apply_pixel_label(_rune_hdr_lbl, 8, Color(0.45, 0.92, 1.0), true)
	rune_meta.add_child(_rune_hdr_lbl)

	_evo_count_lbl = Label.new()
	_evo_count_lbl.text = "EVO: 0"
	UITheme.apply_pixel_label(_evo_count_lbl, 8, Color(1.0, 0.82, 0.28), false)
	rune_meta.add_child(_evo_count_lbl)

	_rune_slots_hbox = HBoxContainer.new()
	_rune_slots_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rune_slots_hbox.add_theme_constant_override("separation", 3)
	_rune_slots_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	rune_row.add_child(_rune_slots_hbox)

	# Row 2: Passives
	var pass_row := HBoxContainer.new()
	pass_row.add_theme_constant_override("separation", 4)
	b_vbox.add_child(pass_row)

	_passive_hdr_lbl = Label.new()
	_passive_hdr_lbl.text = "PASS 0/2"
	_passive_hdr_lbl.custom_minimum_size = Vector2(74, 34)
	_passive_hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(_passive_hdr_lbl, 8, Color(0.76, 0.62, 1.0), true)
	pass_row.add_child(_passive_hdr_lbl)

	_passive_slots_hbox = HBoxContainer.new()
	_passive_slots_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_slots_hbox.add_theme_constant_override("separation", 3)
	_passive_slots_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	pass_row.add_child(_passive_slots_hbox)

	# Row 3: Reroll & Banish buttons
	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	b_vbox.add_child(actions_row)

	_reroll_btn = Button.new()
	_reroll_btn.text = "REROLL (1)"
	_reroll_btn.custom_minimum_size = Vector2(0, 28)
	_reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_reroll_btn, "iron", Color(0.86, 0.94, 1.0), 9)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	actions_row.add_child(_reroll_btn)

	_banish_btn = Button.new()
	_banish_btn.text = "BANISH (0)"
	_banish_btn.custom_minimum_size = Vector2(0, 28)
	_banish_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_banish_btn, "ember", Color(1.0, 0.90, 0.84), 9)
	_banish_btn.pressed.connect(_on_banish_pressed)
	actions_row.add_child(_banish_btn)


func _on_codex_toggled() -> void:
	AudioManager.play_ui_click()
	_codex_open = not _codex_open
	if _codex_open:
		_rebuild_codex()
	_sync_codex_visibility()


func _sync_codex_visibility() -> void:
	if _codex_panel != null:
		_codex_panel.visible = _codex_open
	if _cards_vbox != null:
		_cards_vbox.visible = not _codex_open
	if _codex_btn != null:
		_codex_btn.text = "BACK" if _codex_open else "CODEX"
		UITheme.apply_button_style(
			_codex_btn,
			"ember" if _codex_open else "gold",
			Color(1.0, 0.96, 0.88),
			8
		)


func _rebuild_codex() -> void:
	for c in _codex_vbox.get_children():
		c.queue_free()

	# Section 1: Tier-1 Evolutions (6)
	var t1_hdr := Label.new()
	t1_hdr.text = "TIER-1 EVOLUTIONS (LV.3 + LV.3 RUNES)"
	UITheme.apply_pixel_label(t1_hdr, 8, Color(1.0, 0.84, 0.32), true)
	_codex_vbox.add_child(t1_hdr)

	for recipe in DataRegistry.get_tier1_evolutions():
		_codex_vbox.add_child(_build_codex_row(recipe, false))

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 2)
	div.color = Color(0.45, 0.34, 0.20, 0.85)
	_codex_vbox.add_child(div)

	# Section 2: Tier-2 Apex Hybrids (3)
	var t2_hdr := Label.new()
	t2_hdr.text = "TIER-2 APEX HYBRIDS (2 EVOLUTIONS)"
	UITheme.apply_pixel_label(t2_hdr, 8, Color(1.0, 0.46, 0.68), true)
	_codex_vbox.add_child(t2_hdr)

	var apex_unlocked := MetaManager.are_apex_hybrids_unlocked()
	if not apex_unlocked:
		var lock_lbl := Label.new()
		lock_lbl.text = "Unlock at Arcane Spire T3 in Crypt Sanctuary."
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_body_label(lock_lbl, 11, Color(0.98, 0.72, 0.34))
		_codex_vbox.add_child(lock_lbl)

	for recipe in DataRegistry.get_tier2_apex_hybrids():
		_codex_vbox.add_child(_build_codex_row(recipe, true))


func _build_codex_row(recipe: FusionRecipe, is_apex: bool) -> Control:
	var row_panel := PanelContainer.new()
	row_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.08, 0.12, 0.96) if is_apex else Color(0.09, 0.09, 0.12, 0.96)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5

	var status_txt := ""
	var status_bg := Color(0.22, 0.24, 0.30)
	var status_fg := Color(0.84, 0.86, 0.90)
	var border_col := Color(0.32, 0.34, 0.42)

	var a_name := DataRegistry.get_display_name(recipe.trait_a)
	var b_name := DataRegistry.get_display_name(recipe.trait_b)

	if not is_apex:
		var lv_a: int = int(RunManager.equipped_runes.get(recipe.trait_a, 0))
		var lv_b: int = int(RunManager.equipped_runes.get(recipe.trait_b, 0))
		if RunManager.has_evolution(recipe.id):
			status_txt = "EVOLVED"
			status_bg = Color(0.20, 0.62, 0.38)
			status_fg = Color(0.96, 1.0, 0.94)
			border_col = Color(0.42, 0.92, 0.58)
		elif lv_a >= 3 and lv_b >= 3:
			status_txt = "READY!"
			status_bg = Color(0.96, 0.74, 0.16)
			status_fg = Color(0.08, 0.05, 0.02)
			border_col = Color(1.0, 0.84, 0.28)
		else:
			status_txt = "%d/3 %d/3" % [lv_a, lv_b]
			if lv_a > 0 or lv_b > 0:
				status_bg = Color(0.16, 0.34, 0.46)
				status_fg = Color(0.64, 0.96, 1.0)
				border_col = Color(0.36, 0.70, 0.86)
	else:
		var apex_unlocked := MetaManager.are_apex_hybrids_unlocked()
		var has_a := RunManager.evolved_runes.has(recipe.trait_a)
		var has_b := RunManager.evolved_runes.has(recipe.trait_b)
		if RunManager.has_apex_hybrid(recipe.id):
			status_txt = "FORGED"
			status_bg = Color(0.92, 0.28, 0.52)
			status_fg = Color(1.0, 0.96, 0.92)
			border_col = Color(1.0, 0.72, 0.30)
		elif not apex_unlocked:
			status_txt = "SPIRE T3"
			status_bg = Color(0.28, 0.20, 0.16)
			status_fg = Color(0.96, 0.70, 0.34)
			border_col = Color(0.42, 0.30, 0.24)
		elif has_a and has_b:
			status_txt = "READY!"
			status_bg = Color(0.96, 0.30, 0.42)
			status_fg = Color(1.0, 0.96, 0.86)
			border_col = Color(1.0, 0.54, 0.32)
		else:
			var have_cnt := (1 if has_a else 0) + (1 if has_b else 0)
			status_txt = "%d/2 EVOS" % have_cnt
			if have_cnt > 0:
				status_bg = Color(0.38, 0.20, 0.46)
				status_fg = Color(0.96, 0.74, 1.0)
				border_col = Color(0.76, 0.42, 0.88)

	sb.border_color = border_col
	row_panel.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	row_panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name.to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(name_lbl, 8, recipe.accent_color.lightened(0.18), true)
	top.add_child(name_lbl)

	top.add_child(_make_tag_pill(status_txt, status_bg, status_fg))

	var pair_lbl := Label.new()
	pair_lbl.text = "%s + %s" % [a_name, b_name]
	pair_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(pair_lbl, 11, Color(0.88, 0.88, 0.92))
	v.add_child(pair_lbl)

	return row_panel


func _generate_offers() -> void:
	_current_offers.clear()

	# 1. Check Tier-2 Apex Hybrids FIRST!
	var apex_list := RunManager.get_available_apex_hybrids()
	if not apex_list.is_empty():
		apex_list.shuffle()
		_current_offers.append({"kind": "apex", "recipe": apex_list[0]})

	# 2. Check Tier-1 Lv.3 Evolutions NEXT!
	var evo_list := RunManager.get_available_evolutions()
	if not evo_list.is_empty() and _current_offers.size() < 3:
		evo_list.shuffle()
		_current_offers.append({"kind": "evolution", "recipe": evo_list[0]})

	# 3. Gather eligible Active Runes & Tactical Passives respecting separate slot caps
	var rune_pair_candidates: Array[TraitData] = []
	var rune_other_candidates: Array[TraitData] = []
	var has_free_rune := RunManager.get_free_rune_slots() > 0
	for r in DataRegistry.get_available_runes(MetaManager.are_rare_runes_unlocked()):
		if RunManager.banished_traits.has(r.id):
			continue
		var eq_lv: int = int(RunManager.equipped_runes.get(r.id, 0))
		var eligible := (eq_lv > 0 and eq_lv < r.max_level) or (eq_lv == 0 and has_free_rune)
		if not eligible:
			continue
		if _find_equipped_evolution_partner(r.id) != null:
			rune_pair_candidates.append(r)
		else:
			rune_other_candidates.append(r)

	var passive_candidates: Array[TraitData] = []
	var has_free_passive := RunManager.get_free_passive_slots() > 0
	for p in DataRegistry.get_all_passives():
		if RunManager.banished_traits.has(p.id):
			continue
		var eq_lv: int = int(RunManager.equipped_passives.get(p.id, 0))
		var eligible := (eq_lv > 0 and eq_lv < p.max_level) or (eq_lv == 0 and has_free_passive)
		if eligible:
			passive_candidates.append(p)

	rune_pair_candidates.shuffle()
	rune_other_candidates.shuffle()
	passive_candidates.shuffle()

	var rune_pool: Array[TraitData] = []
	if not rune_pair_candidates.is_empty() and randf() < 0.40:
		rune_pool.append(rune_pair_candidates.pop_front())
	var rune_rest: Array[TraitData] = []
	rune_rest.append_array(rune_pair_candidates)
	rune_rest.append_array(rune_other_candidates)
	rune_rest.shuffle()
	rune_pool.append_array(rune_rest)

	# Smart balanced Dual-Track selection: guarantee at least 1 Rune and 1 Passive when available
	var picked_traits: Array[TraitData] = []
	var slots_left: int = 3 - _current_offers.size()

	if slots_left >= 2 and not rune_pool.is_empty() and not passive_candidates.is_empty():
		picked_traits.append(rune_pool.pop_front())
		picked_traits.append(passive_candidates.pop_front())
		slots_left -= 2

	if slots_left > 0:
		var combined: Array[TraitData] = []
		# Slight priority to remaining runes (especially pairs) while keeping passives healthy
		if not rune_pool.is_empty():
			combined.append(rune_pool.pop_front())
		if not passive_candidates.is_empty():
			combined.append(passive_candidates.pop_front())
		combined.shuffle()
		combined.append_array(rune_pool)
		combined.append_array(passive_candidates)
		for t in combined:
			if picked_traits.size() >= (3 - _current_offers.size()):
				break
			if not picked_traits.has(t):
				picked_traits.append(t)

	for t in picked_traits:
		if _current_offers.size() >= 3:
			break
		_current_offers.append({"kind": "trait", "trait": t})

	# 4. Safety fallback if every rune & passive is maxed / banished
	if _current_offers.is_empty():
		_current_offers.append({"kind": "overflow"})


func _rebuild_cards() -> void:
	for c in _cards_vbox.get_children():
		c.queue_free()

	for offer in _current_offers:
		var kind: String = str(offer.get("kind", "trait"))
		if kind == "apex":
			_cards_vbox.add_child(_build_fusion_card(offer["recipe"], true))
		elif kind == "evolution":
			_cards_vbox.add_child(_build_fusion_card(offer["recipe"], false))
		elif kind == "trait":
			_cards_vbox.add_child(_build_trait_card(offer["trait"]))
		else:
			_cards_vbox.add_child(_build_overflow_card())


func _build_fusion_card(recipe: FusionRecipe, is_apex: bool) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 124)
	btn.text = ""
	if is_apex:
		UITheme.apply_panel_button_style(btn, "crimson", Color(1.06, 0.96, 1.0, 1.0), Color(1.20, 1.10, 1.08, 1.0))
	else:
		UITheme.apply_panel_button_style(btn, "gold", Color.WHITE, Color(1.16, 1.12, 1.04, 1.0))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 9)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	var icon_border := Color(1.0, 0.44, 0.62) if is_apex else Color(1.0, 0.84, 0.28)
	hbox.add_child(_build_icon_box(recipe.id, icon_border, true))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name.to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	var title_col := Color(1.0, 0.82, 0.42) if is_apex else Color(1.0, 0.90, 0.40)
	UITheme.apply_pixel_label(name_lbl, 9, title_col, true)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	if is_apex:
		top_row.add_child(_make_tag_pill("APEX HYBRID", Color(0.94, 0.24, 0.42), Color(1.0, 0.96, 0.86)))
	else:
		top_row.add_child(_make_tag_pill("LV.3 EVO", Color(0.96, 0.72, 0.14), Color(0.08, 0.05, 0.02)))

	var a_name := DataRegistry.get_display_name(recipe.trait_a)
	var b_name := DataRegistry.get_display_name(recipe.trait_b)

	var formula_lbl := Label.new()
	if is_apex:
		formula_lbl.text = "%s + %s -> TIER-2 APEX!" % [a_name, b_name]
		UITheme.apply_body_label(formula_lbl, 11, Color(1.0, 0.76, 0.86))
	else:
		formula_lbl.text = "%s + %s -> FREES 2 RUNE SLOTS!" % [a_name, b_name]
		UITheme.apply_body_label(formula_lbl, 11, Color(0.56, 1.0, 0.78))
	formula_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	formula_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(formula_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = recipe.short_desc
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, Color(0.98, 0.95, 0.86))
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(desc_lbl)

	btn.pressed.connect(func() -> void:
		if _banish_mode:
			return
		RunManager.execute_fusion(recipe.id)
		AudioManager.play_fusion()
		VFXManager.add_camera_shake(0.32 if is_apex else 0.26)
		_close_current_draft()
	)
	return btn


func _build_trait_card(trait_data: TraitData) -> Control:
	var is_passive := trait_data.is_passive()
	var cur_lv: int = int(RunManager.equipped_passives.get(trait_data.id, 0)) if is_passive else int(RunManager.equipped_runes.get(trait_data.id, 0))
	var next_lv: int = clampi(cur_lv + 1, 1, trait_data.max_level)
	var pair_recipe: FusionRecipe = null if is_passive else _find_equipped_evolution_partner(trait_data.id)
	var is_pair := pair_recipe != null

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 124)
	btn.text = ""
	if _banish_mode:
		UITheme.apply_panel_button_style(btn, "crimson", Color.WHITE, Color(1.18, 1.08, 1.08, 1.0))
	elif is_pair or trait_data.is_rare:
		UITheme.apply_panel_button_style(btn, "gold", Color.WHITE, Color(1.15, 1.12, 1.05, 1.0))
	else:
		UITheme.apply_panel_button_style(btn, "stone", Color.WHITE, Color(1.14, 1.12, 1.12, 1.0))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 9)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	hbox.add_child(_build_icon_box(trait_data.id, trait_data.accent_color, false))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = trait_data.display_name.to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	UITheme.apply_pixel_label(name_lbl, 9, Color(0.98, 0.95, 0.90), true)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	if _banish_mode:
		top_row.add_child(_make_tag_pill("BANISH", Color(0.88, 0.20, 0.28), Color.WHITE))
	elif is_passive:
		top_row.add_child(_make_tag_pill("PASSIVE", Color(0.46, 0.34, 0.72), Color(0.96, 0.92, 1.0)))
	elif trait_data.is_rare:
		top_row.add_child(_make_tag_pill("RARE RUNE", Color(0.94, 0.72, 0.16), Color(0.08, 0.05, 0.02)))
	else:
		top_row.add_child(_make_tag_pill("RUNE", Color(0.18, 0.56, 0.74), Color(0.92, 0.98, 1.0)))

	# Level pips + EVO PAIR badge row
	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 4)
	lv_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(lv_row)

	var lv_text := "NEW->LV.1" if cur_lv == 0 else ("LV.%d->LV.%d" % [cur_lv, next_lv])
	var lv_lbl := Label.new()
	lv_lbl.text = lv_text
	UITheme.apply_pixel_label(lv_lbl, 8, Color(0.45, 0.94, 1.0) if cur_lv > 0 else Color(0.55, 1.0, 0.72), false)
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_row.add_child(lv_lbl)

	for i in range(trait_data.max_level):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(7, 5)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < cur_lv:
			pip.color = Color(0.36, 0.92, 1.0) if not is_passive else Color(0.76, 0.58, 1.0)
		elif i == cur_lv:
			pip.color = Color(1.0, 0.90, 0.34)
		else:
			pip.color = Color(0.22, 0.24, 0.30)
		lv_row.add_child(pip)

	if is_pair and not _banish_mode:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_row.add_child(sp)
		lv_row.add_child(_make_tag_pill("EVO PAIR!", Color(1.0, 0.80, 0.18), Color(0.10, 0.06, 0.02)))

	if is_pair and not _banish_mode:
		var partner_id := pair_recipe.get_partner(trait_data.id)
		var partner_name := DataRegistry.get_display_name(partner_id)
		var pair_hint := Label.new()
		pair_hint.text = "+ %s (Lv.3) = %s" % [partner_name, pair_recipe.display_name]
		pair_hint.clip_text = true
		UITheme.apply_body_label(pair_hint, 11, Color(1.0, 0.86, 0.38))
		pair_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(pair_hint)

	var desc_lbl := Label.new()
	desc_lbl.text = trait_data.get_description_for_level(next_lv)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, Color(0.88, 0.90, 0.96))
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(desc_lbl)

	btn.pressed.connect(func() -> void:
		if _banish_mode:
			if RunManager.banish_trait(trait_data.id):
				AudioManager.play_ui_click()
				_banish_mode = false
				_generate_offers()
				_rebuild_cards()
				_rebuild_bottom_strip()
			return
		RunManager.add_or_upgrade_trait(trait_data.id)
		AudioManager.play_ui_click()
		_close_current_draft()
	)
	return btn


func _build_overflow_card() -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 118)
	btn.text = "ARCANE OVERFLOW\n+25 RELIC SHARDS & FULL HEAL"
	UITheme.apply_button_style(btn, "gold", Color(1.0, 0.96, 0.84), 9)
	btn.pressed.connect(func() -> void:
		RunManager.add_run_shards(25)
		RunManager.debug_command.emit("heal_full", 0)
		AudioManager.play_pickup("heal")
		_close_current_draft()
	)
	return btn


func _rebuild_bottom_strip() -> void:
	for c in _rune_slots_hbox.get_children():
		c.queue_free()
	for c in _passive_slots_hbox.get_children():
		c.queue_free()

	var max_runes: int = RunManager.get_max_rune_slots()
	var used_runes: int = RunManager.get_used_rune_slots()
	var total_evos: int = RunManager.evolved_runes.size() + RunManager.apex_hybrids.size()
	_rune_hdr_lbl.text = "RUNES %d/%d" % [used_runes, max_runes]
	_evo_count_lbl.text = "EVO:%d APX:%d" % [RunManager.evolved_runes.size(), RunManager.apex_hybrids.size()] if RunManager.apex_hybrids.size() > 0 else ("EVOS: %d" % total_evos)

	var rune_slot_w: int = 47 if max_runes >= 5 else 54
	var filled_slots := 0
	for aid in RunManager.apex_hybrids:
		if filled_slots >= max_runes:
			break
		_rune_slots_hbox.add_child(_make_fusion_slot_pill(str(aid), rune_slot_w, true))
		filled_slots += 1
	for eid in RunManager.evolved_runes:
		if filled_slots >= max_runes:
			break
		_rune_slots_hbox.add_child(_make_fusion_slot_pill(str(eid), rune_slot_w, false))
		filled_slots += 1
	var rune_keys: Array = RunManager.equipped_runes.keys()
	for rid_var in rune_keys:
		if filled_slots >= max_runes:
			break
		var rid: String = str(rid_var)
		var lv: int = int(RunManager.equipped_runes[rid])
		_rune_slots_hbox.add_child(_make_slot_pill(rid, lv, rune_slot_w, Color(0.36, 0.88, 1.0)))
		filled_slots += 1
	while filled_slots < max_runes:
		_rune_slots_hbox.add_child(_make_empty_slot_pill(rune_slot_w))
		filled_slots += 1

	var max_pass: int = RunManager.get_max_passive_slots()
	var used_pass: int = RunManager.get_used_passive_slots()
	_passive_hdr_lbl.text = "PASS %d/%d" % [used_pass, max_pass]

	var pass_keys: Array = RunManager.equipped_passives.keys()
	var pass_slot_w: int = 58 if max_pass <= 4 else 47
	for i in range(max_pass):
		if i < pass_keys.size():
			var pid: String = str(pass_keys[i])
			var lv: int = int(RunManager.equipped_passives[pid])
			_passive_slots_hbox.add_child(_make_slot_pill(pid, lv, pass_slot_w, Color(0.74, 0.56, 1.0)))
		else:
			_passive_slots_hbox.add_child(_make_empty_slot_pill(pass_slot_w))

	_reroll_btn.text = "REROLL (%d)" % RunManager.rerolls_left
	_reroll_btn.disabled = RunManager.rerolls_left <= 0

	if _banish_mode:
		_banish_btn.text = "CANCEL"
	else:
		_banish_btn.text = "BANISH (%d)" % RunManager.banishes_left
	_banish_btn.disabled = (RunManager.banishes_left <= 0 and not _banish_mode)


func _make_slot_pill(tid: String, lv: int, min_w: int, fallback_border: Color) -> PanelContainer:
	var slot_box := PanelContainer.new()
	slot_box.custom_minimum_size = Vector2(min_w, 32)
	slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tdata := DataRegistry.get_trait(tid)
	var s_sb := StyleBoxFlat.new()
	s_sb.bg_color = Color(0.11, 0.11, 0.15, 0.96)
	s_sb.border_width_left = 1
	s_sb.border_width_right = 1
	s_sb.border_width_top = 1
	s_sb.border_width_bottom = 2
	s_sb.border_color = tdata.accent_color if tdata != null else fallback_border
	s_sb.content_margin_left = 3
	s_sb.content_margin_right = 3
	s_sb.content_margin_top = 2
	s_sb.content_margin_bottom = 2
	slot_box.add_theme_stylebox_override("panel", s_sb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	slot_box.add_child(row)

	var tex := _load_icon_safe(tid)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(18, 18)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(tr)

	var lv_lbl := Label.new()
	lv_lbl.text = "L%d" % lv
	UITheme.apply_pixel_label(lv_lbl, 8, Color(1.0, 0.88, 0.36) if lv >= 3 else Color(0.92, 0.96, 1.0), true)
	row.add_child(lv_lbl)
	return slot_box


func _make_fusion_slot_pill(fid: String, min_w: int, is_apex: bool) -> PanelContainer:
	var slot_box := PanelContainer.new()
	slot_box.custom_minimum_size = Vector2(min_w, 32)
	slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fdata := DataRegistry.get_fusion(fid)
	var s_sb := StyleBoxFlat.new()
	s_sb.bg_color = Color(0.18, 0.10, 0.16, 0.96) if is_apex else Color(0.16, 0.13, 0.08, 0.96)
	s_sb.border_width_left = 1
	s_sb.border_width_right = 1
	s_sb.border_width_top = 1
	s_sb.border_width_bottom = 2
	s_sb.border_color = fdata.accent_color if fdata != null else Color(1.0, 0.82, 0.30)
	s_sb.content_margin_left = 3
	s_sb.content_margin_right = 3
	s_sb.content_margin_top = 2
	s_sb.content_margin_bottom = 2
	slot_box.add_theme_stylebox_override("panel", s_sb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	slot_box.add_child(row)

	var tex := _load_icon_safe(fid)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(18, 18)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(tr)

	var tag_lbl := Label.new()
	tag_lbl.text = "APX" if is_apex else "EVO"
	UITheme.apply_pixel_label(tag_lbl, 8, Color(1.0, 0.62, 0.90) if is_apex else Color(1.0, 0.86, 0.34), true)
	row.add_child(tag_lbl)
	return slot_box


func _make_empty_slot_pill(min_w: int) -> PanelContainer:
	var slot_box := PanelContainer.new()
	slot_box.custom_minimum_size = Vector2(min_w, 32)
	slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s_sb := StyleBoxFlat.new()
	s_sb.bg_color = Color(0.06, 0.055, 0.08, 0.85)
	s_sb.border_width_left = 1
	s_sb.border_width_right = 1
	s_sb.border_width_top = 1
	s_sb.border_width_bottom = 2
	s_sb.border_color = Color(0.24, 0.25, 0.30, 0.85)
	s_sb.content_margin_left = 2
	s_sb.content_margin_right = 2
	s_sb.content_margin_top = 2
	s_sb.content_margin_bottom = 2
	slot_box.add_theme_stylebox_override("panel", s_sb)

	var empty_lbl := Label.new()
	empty_lbl.text = "OPEN"
	empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(empty_lbl, 8, Color(0.48, 0.48, 0.54), false)
	slot_box.add_child(empty_lbl)
	return slot_box


func _on_reroll_pressed() -> void:
	if not RunManager.use_reroll():
		return
	AudioManager.play_ui_click()
	_banish_mode = false
	_codex_open = false
	_sync_codex_visibility()
	_generate_offers()
	_rebuild_cards()
	_rebuild_bottom_strip()


func _on_banish_pressed() -> void:
	AudioManager.play_ui_click()
	_codex_open = false
	_sync_codex_visibility()
	_banish_mode = not _banish_mode
	_rebuild_cards()
	_rebuild_bottom_strip()


func _find_equipped_evolution_partner(rune_id: String) -> FusionRecipe:
	for recipe in DataRegistry.get_tier1_evolutions():
		if not recipe.involves(rune_id):
			continue
		if RunManager.has_evolution(recipe.id):
			continue
		var partner_id := recipe.get_partner(rune_id)
		if RunManager.equipped_runes.has(partner_id):
			return recipe
	return null


func _build_icon_box(icon_id: String, border_col: Color, is_fusion: bool) -> Control:
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(46, 46)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.15, 0.06) if is_fusion else Color(0.06, 0.06, 0.09)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = border_col
	frame.add_theme_stylebox_override("panel", sb)

	var tex := _load_icon_safe(icon_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.position = Vector2(3, 3)
		tr.size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)
	else:
		var lbl := Label.new()
		lbl.text = icon_id.substr(0, 3).to_upper()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UITheme.apply_pixel_label(lbl, 9, Color(0.95, 0.91, 0.84), true)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(lbl)

	return frame


func _make_tag_pill(text: String, bg: Color, fg: Color) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = Color("#08060A")
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_theme_font_override("font", UITheme.get_pixel_bold_font())
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func _load_icon_safe(icon_id: String) -> Texture2D:
	return SpriteLibrary.get_trait_icon(icon_id)
