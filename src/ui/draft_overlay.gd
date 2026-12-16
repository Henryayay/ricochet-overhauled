class_name DraftOverlay
extends CanvasLayer

## Sleek HD Level-Up & Fusion Core Drafting Screen (360x640 logical portrait, layer = 25).
## - Concise "how it works" copy + at most 1 bold key highlight per card.
## - Clean layered accent-bar cards with 45ms staggered slide/pop entrances.
## - Matching Codex drawer, slim Rune/Passive slot rows, and springy Reroll/Banish controls.

signal draft_opened
signal draft_closed

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _panel_root: Control
var _title_lbl: Label
var _subtitle_lbl: Label
var _codex_btn: Button

var _cards_vbox: VBoxContainer
var _codex_panel: PanelContainer
var _codex_vbox: VBoxContainer

var _rune_hdr_lbl: Label
var _rune_slots_hbox: HBoxContainer
var _passive_hdr_lbl: Label
var _passive_slots_hbox: HBoxContainer
var _aspect_row: HBoxContainer
var _reroll_btn: Button
var _banish_btn: Button

var _pending_queue: Array[Dictionary] = []
var _is_open: bool = false
var _current_mode: String = "level_up"
var _banish_mode: bool = false
var _codex_open: bool = false
var _current_offers: Array[Dictionary] = []
var _drafts_since_rare: int = 0
var _used_pinned_rare_this_run: bool = false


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
	_drafts_since_rare = 0
	_used_pinned_rare_this_run = false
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
		_title_lbl.text = "APEX RELIC"
		UITheme.apply_display_label(_title_lbl, 22, UITheme.GOLD_BRIGHT)
		_subtitle_lbl.text = "Forge an Evolution, Apex Hybrid, or upgrade."
	else:
		_title_lbl.text = "LEVEL %d" % lv
		UITheme.apply_display_label(_title_lbl, 22, UITheme.GOLD_BRIGHT)
		_subtitle_lbl.text = "Choose an upgrade  •  Pair LV 3 Runes to evolve"

	_sync_codex_visibility()
	_generate_offers()
	_rebuild_cards(true)
	_rebuild_bottom_strip()

	visible = true
	draft_opened.emit()

	_backdrop.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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


func _layout_for_viewport() -> void:
	if _panel_root == null:
		return
	var margin := _panel_root.get_node_or_null("SafeMargin") as MarginContainer
	if margin == null:
		return
	var insets := UITheme.get_safe_insets(get_viewport())
	margin.add_theme_constant_override("margin_top", 22 + int(roundf(insets.x)))
	margin.add_theme_constant_override("margin_bottom", 14 + int(roundf(insets.y)))


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.026, 0.022, 0.042, 0.96)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_panel_root = Control.new()
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_backdrop.add_child(_panel_root)

	var margin := MarginContainer.new()
	margin.name = "SafeMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel_root.add_child(margin)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_for_viewport):
		vp.size_changed.connect(_layout_for_viewport)
	call_deferred("_layout_for_viewport")

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# 1. Clean Frameless Header (no enclosing stone box!)
	var hdr_vbox := VBoxContainer.new()
	hdr_vbox.add_theme_constant_override("separation", 2)
	root_vbox.add_child(hdr_vbox)

	var hdr_top := HBoxContainer.new()
	hdr_top.add_theme_constant_override("separation", 8)
	hdr_vbox.add_child(hdr_top)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_display_label(_title_lbl, 22, UITheme.GOLD_BRIGHT)
	hdr_top.add_child(_title_lbl)

	_codex_btn = Button.new()
	_codex_btn.text = "CODEX"
	_codex_btn.custom_minimum_size = Vector2(74, 28)
	UITheme.apply_button_style(_codex_btn, "iron", UITheme.GOLD_BRIGHT, 10, 999)
	_codex_btn.pressed.connect(_on_codex_toggled)
	hdr_top.add_child(_codex_btn)

	_subtitle_lbl = Label.new()
	UITheme.apply_body_label(_subtitle_lbl, 11, UITheme.TEXT_MUTED)
	hdr_vbox.add_child(_subtitle_lbl)

	# 2. Middle Stage: 3 Spacious Cards OR Codex Drawer
	var mid_stage := Control.new()
	mid_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid_stage)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards_vbox.add_theme_constant_override("separation", 10)
	mid_stage.add_child(_cards_vbox)

	_codex_panel = PanelContainer.new()
	_codex_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_panel.visible = false
	UITheme.apply_forged_panel(_codex_panel, "gold", 12, 10)
	mid_stage.add_child(_codex_panel)

	var codex_scroll := ScrollContainer.new()
	codex_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(codex_scroll)
	_codex_panel.add_child(codex_scroll)

	var codex_pad := MarginContainer.new()
	codex_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_pad.add_theme_constant_override("margin_right", 6)
	codex_scroll.add_child(codex_pad)

	_codex_vbox = VBoxContainer.new()
	_codex_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_vbox.add_theme_constant_override("separation", 7)
	codex_pad.add_child(_codex_vbox)

	# 3. Slim Bottom Loadout Strip + Reroll / Banish
	var bottom_card := PanelContainer.new()
	UITheme.apply_surface_style(bottom_card, "glass", 12, 10, 9)
	root_vbox.add_child(bottom_card)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 7)
	bottom_card.add_child(b_vbox)

	# Row 1: Runes + Evolutions
	var rune_row := HBoxContainer.new()
	rune_row.add_theme_constant_override("separation", 6)
	b_vbox.add_child(rune_row)

	_rune_hdr_lbl = Label.new()
	_rune_hdr_lbl.custom_minimum_size = Vector2(76, 26)
	_rune_hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_rune_hdr_lbl, 9, UITheme.CYAN, true)
	rune_row.add_child(_rune_hdr_lbl)

	_rune_slots_hbox = HBoxContainer.new()
	_rune_slots_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rune_slots_hbox.add_theme_constant_override("separation", 5)
	rune_row.add_child(_rune_slots_hbox)

	# Row 2: Passives
	var pass_row := HBoxContainer.new()
	pass_row.add_theme_constant_override("separation", 6)
	b_vbox.add_child(pass_row)

	_passive_hdr_lbl = Label.new()
	_passive_hdr_lbl.custom_minimum_size = Vector2(76, 26)
	_passive_hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_passive_hdr_lbl, 9, UITheme.VIOLET, true)
	pass_row.add_child(_passive_hdr_lbl)

	_passive_slots_hbox = HBoxContainer.new()
	_passive_slots_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_slots_hbox.add_theme_constant_override("separation", 5)
	pass_row.add_child(_passive_slots_hbox)

	# Row 2b: Aspect Resonance Strip (CRIMSON / VOLT / PRISM / ABYSS)
	_aspect_row = HBoxContainer.new()
	_aspect_row.add_theme_constant_override("separation", 5)
	b_vbox.add_child(_aspect_row)

	# Row 3: Reroll & Banish
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	b_vbox.add_child(act_row)

	_reroll_btn = Button.new()
	_reroll_btn.custom_minimum_size = Vector2(0, 32)
	_reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_reroll_btn, "iron", UITheme.CYAN, 10, 8)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	act_row.add_child(_reroll_btn)

	_banish_btn = Button.new()
	_banish_btn.custom_minimum_size = Vector2(0, 32)
	_banish_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_banish_btn, "danger", Color(1.0, 0.86, 0.86), 10, 8)
	_banish_btn.pressed.connect(_on_banish_pressed)
	act_row.add_child(_banish_btn)


func _on_codex_toggled() -> void:
	AudioManager.play_ui_click()
	_codex_open = not _codex_open
	if _codex_open:
		_rebuild_codex()
	_sync_codex_visibility()


func _sync_codex_visibility() -> void:
	if _codex_panel != null:
		_codex_panel.visible = _codex_open
		if _codex_open:
			UITheme.animate_modal_in(_codex_panel, null, 0.14)
	if _cards_vbox != null:
		_cards_vbox.visible = not _codex_open
	if _codex_btn != null:
		_codex_btn.text = "BACK" if _codex_open else "CODEX"
		UITheme.apply_button_style(_codex_btn, "ember" if _codex_open else "iron", Color.WHITE if _codex_open else UITheme.GOLD_BRIGHT, 10, 999)


func _rebuild_codex() -> void:
	for c in _codex_vbox.get_children():
		c.queue_free()

	var t1_hdr := Label.new()
	t1_hdr.text = "TIER-1 EVOLUTIONS (LV.3 + LV.3)"
	UITheme.apply_ui_label(t1_hdr, 10, UITheme.GOLD_BRIGHT, true)
	_codex_vbox.add_child(t1_hdr)

	for recipe in DataRegistry.get_tier1_evolutions():
		_codex_vbox.add_child(_build_codex_row(recipe, false))

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = UITheme.BORDER_SUBTLE
	_codex_vbox.add_child(div)

	var t2_hdr := Label.new()
	t2_hdr.text = "TIER-2 APEX HYBRIDS (2 EVOLUTIONS)"
	UITheme.apply_ui_label(t2_hdr, 10, Color(1.0, 0.56, 0.76), true)
	_codex_vbox.add_child(t2_hdr)

	if not MetaManager.are_apex_hybrids_unlocked():
		var lock_lbl := Label.new()
		lock_lbl.text = "Unlock at Alchemist T4 in Sanctuary."
		UITheme.apply_body_label(lock_lbl, 10, UITheme.GOLD_BRIGHT)
		_codex_vbox.add_child(lock_lbl)

	for recipe in DataRegistry.get_tier2_apex_hybrids():
		_codex_vbox.add_child(_build_codex_row(recipe, true))


func _build_codex_row(recipe: FusionRecipe, is_apex: bool) -> Control:
	var status_txt := ""
	var status_col := UITheme.TEXT_MUTED
	var status_filled := false

	var a_name := DataRegistry.get_display_name(recipe.trait_a)
	var b_name := DataRegistry.get_display_name(recipe.trait_b)

	if not is_apex:
		var lv_a: int = int(RunManager.equipped_runes.get(recipe.trait_a, 0))
		var lv_b: int = int(RunManager.equipped_runes.get(recipe.trait_b, 0))
		if RunManager.has_evolution(recipe.id):
			status_txt = "ACTIVE"
			status_col = UITheme.EMERALD
			status_filled = true
		elif lv_a >= 3 and lv_b >= 3:
			status_txt = "READY"
			status_col = UITheme.GOLD_BRIGHT
			status_filled = true
		else:
			status_txt = "%d/3 • %d/3" % [lv_a, lv_b]
			status_col = UITheme.CYAN if (lv_a > 0 or lv_b > 0) else UITheme.TEXT_MUTED
	else:
		var apex_unlocked := MetaManager.are_apex_hybrids_unlocked()
		var has_a := RunManager.evolved_runes.has(recipe.trait_a)
		var has_b := RunManager.evolved_runes.has(recipe.trait_b)
		if RunManager.has_apex_hybrid(recipe.id):
			status_txt = "FORGED"
			status_col = UITheme.CRIMSON
			status_filled = true
		elif not apex_unlocked:
			status_txt = "ALCH T4"
			status_col = UITheme.GOLD
		elif has_a and has_b:
			status_txt = "READY"
			status_col = UITheme.EMBER_BRIGHT
			status_filled = true
		else:
			var have_cnt := (1 if has_a else 0) + (1 if has_b else 0)
			status_txt = "%d/2 EVOS" % have_cnt
			status_col = UITheme.VIOLET if have_cnt > 0 else UITheme.TEXT_MUTED

	var row_panel := PanelContainer.new()
	UITheme.apply_surface_style(row_panel, "accent_left", 9, 10, 7, recipe.accent_color)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	row_panel.add_child(h)

	var badge := UITheme.make_icon_badge(recipe.id, 0, "apex" if is_apex else "evolution", 30)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(badge)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_ui_label(name_lbl, 11, recipe.accent_color.lightened(0.22), true)
	top.add_child(name_lbl)

	top.add_child(UITheme.make_chip(status_txt, status_col, status_filled, 8))

	var pair_lbl := Label.new()
	pair_lbl.text = "%s + %s" % [a_name, b_name]
	UITheme.apply_body_label(pair_lbl, 10, UITheme.TEXT_SECONDARY)
	v.add_child(pair_lbl)

	return row_panel


func _generate_offers() -> void:
	_current_offers.clear()

	# 1. Check Tier-2 Apex Hybrids FIRST
	var apex_list := RunManager.get_available_apex_hybrids()
	if not apex_list.is_empty():
		apex_list.shuffle()
		_current_offers.append({"kind": "apex", "recipe": apex_list[0]})

	# 2. Check Tier-1 Lv.3 Evolutions NEXT
	var evo_list := RunManager.get_available_evolutions()
	if not evo_list.is_empty() and _current_offers.size() < 3:
		evo_list.shuffle()
		_current_offers.append({"kind": "evolution", "recipe": evo_list[0]})

	# 3. Gather eligible Active Runes & Tactical Passives respecting slot caps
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

	var rare_weight: float = MetaManager.get_rare_rune_weight()
	var dl_lv := RunManager.get_passive_level("dredgers_luck") if RunManager != null and RunManager.has_method("get_passive_level") else 0
	if dl_lv > 0:
		rare_weight *= (1.0 + [0.0, 0.15, 0.30, 0.45][clampi(dl_lv, 0, 3)])
	var pair_chance: float = MetaManager.get_evolution_pair_chance()

	passive_candidates.shuffle()

	var rune_pool: Array[TraitData] = []
	if not rune_pair_candidates.is_empty():
		var has_standard_pair := false
		for p_trait in rune_pair_candidates:
			if not p_trait.is_rare:
				has_standard_pair = true
				break
		var effective_pair_chance: float = pair_chance if has_standard_pair else (pair_chance * rare_weight)
		if randf() < effective_pair_chance:
			var picked_pair := _pop_weighted_rune(rune_pair_candidates, rare_weight)
			if picked_pair != null:
				rune_pool.append(picked_pair)

	var rune_rest: Array[TraitData] = []
	rune_rest.append_array(rune_pair_candidates)
	rune_rest.append_array(rune_other_candidates)
	rune_pool.append_array(_build_weighted_rune_order(rune_rest, rare_weight))

	# Canal Silk Market T2+: Rare Rune Pin guarantees pinned Rare Rune once per run at Lv2+
	if not _used_pinned_rare_this_run and RunManager.level >= 2 and MetaManager != null and MetaManager.has_method("get_pinned_rare_rune_id"):
		var pin_id: String = str(MetaManager.call("get_pinned_rare_rune_id"))
		if pin_id != "":
			for idx in range(rune_pool.size()):
				if rune_pool[idx].id == pin_id:
					var pinned_td := rune_pool[idx]
					rune_pool.remove_at(idx)
					rune_pool.insert(0, pinned_td)
					_used_pinned_rare_this_run = true
					break

	# Jade Apothecary T2+: Rare Pity guarantees a Rare Rune offer after N non-Rare drafts
	var pity_thresh := MetaManager.get_rare_pity_threshold() if MetaManager != null and MetaManager.has_method("get_rare_pity_threshold") else 0
	if pity_thresh > 0 and _drafts_since_rare >= pity_thresh:
		for idx in range(rune_pool.size()):
			if rune_pool[idx].is_rare:
				var pity_td := rune_pool[idx]
				rune_pool.remove_at(idx)
				rune_pool.insert(0, pity_td)
				break

	var picked_traits: Array[TraitData] = []
	var slots_left: int = 3 - _current_offers.size()

	if slots_left >= 2 and not rune_pool.is_empty() and not passive_candidates.is_empty():
		picked_traits.append(rune_pool.pop_front())
		picked_traits.append(passive_candidates.pop_front())
		slots_left -= 2

	if slots_left > 0:
		var combined: Array[TraitData] = []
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

	var offered_rare := false
	for offer in _current_offers:
		if str(offer.get("kind", "")) == "trait":
			var td: TraitData = offer.get("trait")
			if td != null and td.is_rare:
				offered_rare = true
				break
	_drafts_since_rare = 0 if offered_rare else (_drafts_since_rare + 1)

	if _current_offers.is_empty():
		_current_offers.append({"kind": "overflow"})


func _rebuild_cards(animate: bool = false) -> void:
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

	if animate:
		UITheme.animate_stagger_children(_cards_vbox, 0.045, 10.0, 0.16)


func _build_fusion_card(recipe: FusionRecipe, is_apex: bool) -> Control:
	var btn := Button.new()
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 118)
	btn.text = ""
	UITheme.apply_card_button_style(btn, "crimson" if is_apex else "gold", recipe.accent_color, 12, true)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	var badge := UITheme.make_icon_badge(recipe.id, 0, "apex" if is_apex else "evolution", 44)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	UITheme.apply_arcade_sub_label(name_lbl, 15, UITheme.GOLD_BRIGHT)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	top_row.add_child(UITheme.make_chip("APEX" if is_apex else "EVOLUTION", UITheme.CRIMSON if is_apex else UITheme.GOLD_BRIGHT, true, 8))

	var formula_lbl := Label.new()
	formula_lbl.text = "%s + %s" % [
		DataRegistry.get_display_name(recipe.trait_a),
		DataRegistry.get_display_name(recipe.trait_b),
	]
	UITheme.apply_ui_label(formula_lbl, 10, Color(1.0, 0.78, 0.86) if is_apex else UITheme.EMERALD, true)
	formula_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(formula_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = DataRegistry.get_fusion_concise(recipe.id)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, UITheme.TEXT_PRIMARY)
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
	var concise := DataRegistry.get_trait_concise(trait_data.id, next_lv)

	var accent := UITheme.CRIMSON if _banish_mode else (UITheme.GOLD if (is_pair or trait_data.is_rare) else trait_data.accent_color)

	var btn := Button.new()
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 116)
	btn.text = ""
	UITheme.apply_card_button_style(btn, "crimson" if _banish_mode else "accent_left", accent, 12, true)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	var badge := UITheme.make_icon_badge(trait_data.id, cur_lv, "passive" if is_passive else "rune", 44)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 3)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	# Row 1: Name + Type Pill
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = trait_data.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	UITheme.apply_arcade_sub_label(name_lbl, 15, UITheme.TEXT_PRIMARY)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	var asp_def: Dictionary = DataRegistry.get_aspect_def(trait_data.aspect)
	var asp_name := str(asp_def.get("name", "CRIMSON"))
	var asp_col: Color = asp_def.get("color", UITheme.CYAN)
	top_row.add_child(UITheme.make_chip(asp_name, asp_col, false, 8))

	if _banish_mode:
		top_row.add_child(UITheme.make_chip("BANISH", UITheme.CRIMSON, true, 8))
	elif is_passive:
		top_row.add_child(UITheme.make_chip("PASSIVE", UITheme.VIOLET, false, 8))
	elif trait_data.is_rare:
		top_row.add_child(UITheme.make_chip("RARE", UITheme.GOLD_BRIGHT, true, 8))
	else:
		top_row.add_child(UITheme.make_chip("RUNE", UITheme.CYAN, false, 8))

	# Row 2: Level Pips + Key Highlight Chip
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 6)
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(meta_row)

	var lv_lbl := Label.new()
	lv_lbl.text = "NEW" if cur_lv == 0 else ("LV %d → %d" % [cur_lv, next_lv])
	UITheme.apply_ui_label(lv_lbl, 9, UITheme.EMERALD if cur_lv == 0 else UITheme.CYAN, true)
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(lv_lbl)

	for i in range(trait_data.max_level):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(9, 4)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < cur_lv:
			pip.color = UITheme.VIOLET if is_passive else UITheme.CYAN
		elif i == cur_lv:
			pip.color = UITheme.GOLD_BRIGHT
		else:
			pip.color = Color(1.0, 1.0, 1.0, 0.14)
		meta_row.add_child(pip)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(sp)

	var hl_txt := str(concise.get("highlight", ""))
	if hl_txt != "":
		var hl_lbl := Label.new()
		hl_lbl.text = hl_txt
		UITheme.apply_ui_label(hl_lbl, 10, UITheme.GOLD_BRIGHT, true)
		hl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta_row.add_child(hl_lbl)

	# Row 3: Concise 1-line "how it works"
	var desc_lbl := Label.new()
	desc_lbl.text = str(concise.get("how", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, UITheme.TEXT_SECONDARY)
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(desc_lbl)

	# Optional Row 4: Compact Synergy Line
	if is_pair and not _banish_mode:
		var partner_name := DataRegistry.get_display_name(pair_recipe.get_partner(trait_data.id))
		var pair_lbl := Label.new()
		pair_lbl.text = "★ Pairs with %s → %s" % [partner_name, pair_recipe.display_name]
		pair_lbl.clip_text = true
		UITheme.apply_ui_label(pair_lbl, 9, UITheme.GOLD_BRIGHT, true)
		pair_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(pair_lbl)

	btn.pressed.connect(func() -> void:
		if _banish_mode:
			if RunManager.banish_trait(trait_data.id):
				AudioManager.play_ui_click()
				_banish_mode = false
				_generate_offers()
				_rebuild_cards(true)
				_rebuild_bottom_strip()
			return
		RunManager.add_or_upgrade_trait(trait_data.id)
		AudioManager.play_ui_click()
		_close_current_draft()
	)
	return btn


func _build_overflow_card() -> Control:
	var btn := Button.new()
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 112)
	btn.text = "ARCANE OVERFLOW  •  +25 SHARDS & FULL HEAL"
	UITheme.apply_button_style(btn, "gold", Color(1.0, 0.98, 0.90), 12, 12)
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
	_rune_hdr_lbl.text = "RUNES %d/%d" % [used_runes, max_runes]

	var filled := 0
	for aid in RunManager.apex_hybrids:
		if filled >= max_runes:
			break
		_rune_slots_hbox.add_child(UITheme.make_icon_badge(str(aid), 0, "apex", 26))
		filled += 1
	for eid in RunManager.evolved_runes:
		if filled >= max_runes:
			break
		_rune_slots_hbox.add_child(UITheme.make_icon_badge(str(eid), 0, "evolution", 26))
		filled += 1
	for rid_var in RunManager.equipped_runes.keys():
		if filled >= max_runes:
			break
		var rid := str(rid_var)
		_rune_slots_hbox.add_child(UITheme.make_icon_badge(rid, int(RunManager.equipped_runes[rid]), "rune", 26))
		filled += 1
	while filled < max_runes:
		_rune_slots_hbox.add_child(_make_empty_slot(26))
		filled += 1

	var max_pass: int = RunManager.get_max_passive_slots()
	var used_pass: int = RunManager.get_used_passive_slots()
	_passive_hdr_lbl.text = "PASSIVES %d/%d" % [used_pass, max_pass]

	var pass_keys: Array = RunManager.equipped_passives.keys()
	for i in range(max_pass):
		if i < pass_keys.size():
			var pid := str(pass_keys[i])
			_passive_slots_hbox.add_child(UITheme.make_icon_badge(pid, int(RunManager.equipped_passives[pid]), "passive", 26))
		else:
			_passive_slots_hbox.add_child(_make_empty_slot(26))

	if _aspect_row != null:
		for c in _aspect_row.get_children():
			c.queue_free()
		var asp_counts := RunManager.get_aspect_counts()
		for aid in DataRegistry.get_aspect_order():
			var def := DataRegistry.get_aspect_def(aid)
			var cnt := int(asp_counts.get(aid, 0))
			var tier := RunManager.get_aspect_tier(aid)
			var col: Color = def.get("color", UITheme.TEXT_MUTED)
			var star := "★★" if tier >= 2 else ("★" if tier == 1 else "")
			var txt := "%s %d%s" % [str(def.get("name", aid)).substr(0, 3), cnt, star]
			var chip := UITheme.make_chip(txt, col if cnt > 0 else UITheme.TEXT_MUTED, tier >= 1, 8)
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_aspect_row.add_child(chip)

	_reroll_btn.text = "REROLL (%d)" % RunManager.rerolls_left
	_reroll_btn.disabled = RunManager.rerolls_left <= 0

	_banish_btn.text = "CANCEL BANISH" if _banish_mode else ("BANISH (%d)" % RunManager.banishes_left)
	_banish_btn.disabled = (RunManager.banishes_left <= 0 and not _banish_mode)


func _make_empty_slot(size_px: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(size_px, size_px)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, 0.03)
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _on_reroll_pressed() -> void:
	if not RunManager.use_reroll():
		return
	AudioManager.play_ui_click()
	_banish_mode = false
	_codex_open = false
	_sync_codex_visibility()
	_generate_offers()
	_rebuild_cards(true)
	_rebuild_bottom_strip()


func _on_banish_pressed() -> void:
	AudioManager.play_ui_click()
	_codex_open = false
	_sync_codex_visibility()
	_banish_mode = not _banish_mode
	_rebuild_cards(false)
	_rebuild_bottom_strip()


func _get_rune_draft_weight(trait_data: TraitData, rare_weight: float) -> float:
	if trait_data == null:
		return 0.0
	return rare_weight if trait_data.is_rare else 1.0


func _pop_weighted_rune(candidates: Array[TraitData], rare_weight: float) -> TraitData:
	if candidates.is_empty():
		return null
	var total_weight := 0.0
	for c in candidates:
		total_weight += _get_rune_draft_weight(c, rare_weight)
	if total_weight <= 0.0:
		return candidates.pop_front()
	var roll := randf() * total_weight
	var acc := 0.0
	for i in range(candidates.size()):
		acc += _get_rune_draft_weight(candidates[i], rare_weight)
		if roll <= acc or i == candidates.size() - 1:
			var picked := candidates[i]
			candidates.remove_at(i)
			return picked
	return candidates.pop_back()


func _build_weighted_rune_order(candidates: Array[TraitData], rare_weight: float) -> Array[TraitData]:
	var remaining: Array[TraitData] = []
	remaining.append_array(candidates)
	var ordered: Array[TraitData] = []
	while not remaining.is_empty():
		var picked := _pop_weighted_rune(remaining, rare_weight)
		if picked != null:
			ordered.append(picked)
	return ordered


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
