class_name DraftOverlay
extends CanvasLayer

## Level-Up & Fusion Core Drafting Screen (360x640 Portrait, middle-lower thumb zone).
## Supports 3 crisp dark-fantasy 9-slice Trait Cards, FUSION PAIR! badges, radiant golden
## APEX FUSION cards (freeing inventory slots!), 4 Equipped Slot display, Reroll, and Banish.

signal draft_opened
signal draft_closed

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _panel_root: Control
var _header_panel: PanelContainer
var _title_lbl: Label
var _subtitle_lbl: Label
var _cards_vbox: VBoxContainer
var _slots_hbox: HBoxContainer
var _reroll_btn: Button
var _banish_btn: Button

var _pending_queue: Array[Dictionary] = []
var _is_open: bool = false
var _current_mode: String = "level_up"
var _banish_mode: bool = false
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
	_current_mode = str(req.get("mode", "level_up"))
	var lv: int = int(req.get("level", RunManager.level))

	if _current_mode == "fusion_core":
		UITheme.apply_panel_style(_header_panel, "gold", 10, 8)
		_title_lbl.text = "APEX RELIC ACQUIRED"
		UITheme.apply_pixel_label(_title_lbl, 12, Color(1.0, 0.84, 0.32), true)
		_subtitle_lbl.text = "Game paused — forge an Apex Fusion or upgrade a Trait."
	else:
		UITheme.apply_panel_style(_header_panel, "stone", 10, 8)
		_title_lbl.text = "LEVEL %d - CHOOSE A TRAIT" % lv
		UITheme.apply_pixel_label(_title_lbl, 11, Color(0.98, 0.86, 0.54), true)
		_subtitle_lbl.text = "Game paused — pair matching Traits to unlock Apex Fusions."

	_generate_offers()
	_rebuild_cards()
	_rebuild_bottom_strip()

	visible = true
	draft_opened.emit()

	# Snappy 0.15s scale-in tween
	_panel_root.scale = Vector2(0.88, 0.88)
	_panel_root.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_panel_root, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel_root, "modulate:a", 1.0, 0.13)


func _close_current_draft() -> void:
	_banish_mode = false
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

	# Opaque 9-slice Header Banner (y = 30..98 — cleanly covers dimmed Boss HP bar underneath)
	_header_panel = PanelContainer.new()
	_header_panel.position = Vector2(10, 30)
	_header_panel.size = Vector2(340, 68)
	UITheme.apply_panel_style(_header_panel, "stone", 10, 8)
	_panel_root.add_child(_header_panel)

	var hdr_vbox := VBoxContainer.new()
	hdr_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_vbox.add_theme_constant_override("separation", 3)
	_header_panel.add_child(hdr_vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(_title_lbl, 11, Color(0.98, 0.86, 0.54), true)
	hdr_vbox.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(_subtitle_lbl, 11, Color(0.86, 0.84, 0.80))
	hdr_vbox.add_child(_subtitle_lbl)

	# 3 Cards stack in middle-lower thumb zone (y = 104..496)
	_cards_vbox = VBoxContainer.new()
	_cards_vbox.position = Vector2(10, 104)
	_cards_vbox.size = Vector2(340, 392)
	_cards_vbox.add_theme_constant_override("separation", 8)
	_panel_root.add_child(_cards_vbox)

	# Bottom strip: 4 Equipped Trait Slot Boxes + Reroll / Banish buttons (y = 502..630, wide to mask HUD icons)
	var bottom_panel := PanelContainer.new()
	bottom_panel.position = Vector2(8, 502)
	bottom_panel.size = Vector2(344, 128)
	UITheme.apply_panel_style(bottom_panel, "stone", 10, 9)
	_panel_root.add_child(bottom_panel)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 7)
	bottom_panel.add_child(b_vbox)

	var slots_hdr := HBoxContainer.new()
	b_vbox.add_child(slots_hdr)

	var sl_lbl := Label.new()
	sl_lbl.text = "EQUIPPED TRAIT SLOTS (MAX 4)"
	sl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(sl_lbl, 8, Color(0.76, 0.78, 0.84), false)
	slots_hdr.add_child(sl_lbl)

	_slots_hbox = HBoxContainer.new()
	_slots_hbox.add_theme_constant_override("separation", 6)
	_slots_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	b_vbox.add_child(_slots_hbox)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	b_vbox.add_child(actions_row)

	_reroll_btn = Button.new()
	_reroll_btn.text = "REROLL (2)"
	_reroll_btn.custom_minimum_size = Vector2(0, 30)
	_reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_reroll_btn, "iron", Color(0.86, 0.94, 1.0), 9)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	actions_row.add_child(_reroll_btn)

	_banish_btn = Button.new()
	_banish_btn.text = "BANISH (1)"
	_banish_btn.custom_minimum_size = Vector2(0, 30)
	_banish_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_style(_banish_btn, "ember", Color(1.0, 0.90, 0.84), 9)
	_banish_btn.pressed.connect(_on_banish_pressed)
	actions_row.add_child(_banish_btn)


func _generate_offers() -> void:
	_current_offers.clear()

	# 1. Check eligible Apex Fusions
	var fusion_min_lv := 1 if _current_mode == "fusion_core" else 2
	var fusions := RunManager.get_available_fusions(fusion_min_lv)
	if not fusions.is_empty():
		fusions.shuffle()
		var chosen_fusion: FusionRecipe = fusions[0]
		_current_offers.append({"kind": "fusion", "recipe": chosen_fusion})

	# 2. Gather eligible Trait candidates
	var candidates: Array[TraitData] = []
	var has_free_slot := RunManager.get_free_slots() > 0
	for t in DataRegistry.get_all_traits():
		if RunManager.banished_traits.has(t.id):
			continue
		var eq_lv: int = int(RunManager.equipped_traits.get(t.id, 0))
		if eq_lv > 0:
			if eq_lv < t.max_level:
				candidates.append(t)
		elif has_free_slot:
			candidates.append(t)

	# Weight fusion-pair candidates slightly toward the top so players feel exciting build synergies!
	var pair_candidates: Array[TraitData] = []
	var other_candidates: Array[TraitData] = []
	for t in candidates:
		if _find_equipped_fusion_partner(t.id) != null:
			pair_candidates.append(t)
		else:
			other_candidates.append(t)
	pair_candidates.shuffle()
	other_candidates.shuffle()

	var ordered: Array[TraitData] = []
	if not pair_candidates.is_empty():
		ordered.append(pair_candidates.pop_front())
	var remainder: Array[TraitData] = []
	remainder.append_array(pair_candidates)
	remainder.append_array(other_candidates)
	remainder.shuffle()
	ordered.append_array(remainder)

	for t in ordered:
		if _current_offers.size() >= 3:
			break
		_current_offers.append({"kind": "trait", "trait": t})

	# 3. Safety fallback if every trait is maxed / banished
	if _current_offers.is_empty():
		_current_offers.append({"kind": "overflow"})


func _rebuild_cards() -> void:
	for c in _cards_vbox.get_children():
		c.queue_free()

	for offer in _current_offers:
		var kind: String = str(offer.get("kind", "trait"))
		if kind == "fusion":
			_cards_vbox.add_child(_build_fusion_card(offer["recipe"]))
		elif kind == "trait":
			_cards_vbox.add_child(_build_trait_card(offer["trait"]))
		else:
			_cards_vbox.add_child(_build_overflow_card())


func _build_fusion_card(recipe: FusionRecipe) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 124)
	btn.text = ""
	UITheme.apply_panel_button_style(btn, "gold", Color.WHITE, Color(1.16, 1.12, 1.04, 1.0))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	hbox.add_child(_build_icon_box(recipe.id, Color(1.0, 0.84, 0.28), true))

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
	UITheme.apply_pixel_label(name_lbl, 10, Color(1.0, 0.90, 0.40), true)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	var badge := _make_tag_pill("APEX!", Color(0.95, 0.68, 0.12), Color(0.08, 0.05, 0.02))
	top_row.add_child(badge)

	var ta := DataRegistry.get_trait(recipe.trait_a)
	var tb := DataRegistry.get_trait(recipe.trait_b)
	var a_name := ta.display_name if ta != null else recipe.trait_a
	var b_name := tb.display_name if tb != null else recipe.trait_b

	var formula_lbl := Label.new()
	formula_lbl.text = "%s + %s -> +1 FREE SLOT!" % [a_name, b_name]
	formula_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(formula_lbl, 11, Color(0.56, 1.0, 0.78))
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
		VFXManager.add_camera_shake(0.28)
		_close_current_draft()
	)
	return btn


func _build_trait_card(trait_data: TraitData) -> Control:
	var cur_lv: int = int(RunManager.equipped_traits.get(trait_data.id, 0))
	var next_lv: int = clampi(cur_lv + 1, 1, trait_data.max_level)
	var pair_recipe := _find_equipped_fusion_partner(trait_data.id)
	var is_pair := pair_recipe != null

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 124)
	btn.text = ""
	if _banish_mode:
		UITheme.apply_panel_button_style(btn, "crimson", Color.WHITE, Color(1.18, 1.08, 1.08, 1.0))
	elif is_pair:
		UITheme.apply_panel_button_style(btn, "gold", Color.WHITE, Color(1.15, 1.12, 1.05, 1.0))
	else:
		UITheme.apply_panel_button_style(btn, "stone", Color.WHITE, Color(1.14, 1.12, 1.12, 1.0))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)

	hbox.add_child(_build_icon_box(trait_data.id, trait_data.accent_color, false))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 5)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = trait_data.display_name.to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(name_lbl, 10, Color(0.98, 0.95, 0.90), true)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	if _banish_mode:
		top_row.add_child(_make_tag_pill("BANISH", Color(0.88, 0.20, 0.28), Color.WHITE))
	elif is_pair:
		top_row.add_child(_make_tag_pill("PAIR!", Color(1.0, 0.80, 0.18), Color(0.10, 0.06, 0.02)))

	# Level pips row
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
			pip.color = Color(0.36, 0.92, 1.0)
		elif i == cur_lv:
			pip.color = Color(1.0, 0.90, 0.34)
		else:
			pip.color = Color(0.22, 0.24, 0.30)
		lv_row.add_child(pip)

	if is_pair and not _banish_mode:
		var partner_id := pair_recipe.get_partner(trait_data.id)
		var partner := DataRegistry.get_trait(partner_id)
		var partner_name := partner.display_name if partner != null else partner_id
		var pair_hint := Label.new()
		pair_hint.text = "+ %s = %s" % [partner_name, pair_recipe.display_name]
		pair_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	for c in _slots_hbox.get_children():
		c.queue_free()

	var equipped_keys: Array = RunManager.equipped_traits.keys()
	for i in range(RunManager.MAX_TRAIT_SLOTS):
		var slot_box := PanelContainer.new()
		slot_box.custom_minimum_size = Vector2(75, 40)
		slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var s_sb := StyleBoxFlat.new()
		s_sb.border_width_left = 1
		s_sb.border_width_right = 1
		s_sb.border_width_top = 1
		s_sb.border_width_bottom = 2
		s_sb.content_margin_left = 4
		s_sb.content_margin_right = 4
		s_sb.content_margin_top = 3
		s_sb.content_margin_bottom = 3

		if i < equipped_keys.size():
			var tid: String = str(equipped_keys[i])
			var lv: int = int(RunManager.equipped_traits[tid])
			var tdata := DataRegistry.get_trait(tid)
			s_sb.bg_color = Color(0.11, 0.11, 0.15, 0.96)
			s_sb.border_color = tdata.accent_color if tdata != null else Color(0.45, 0.82, 0.96)
			slot_box.add_theme_stylebox_override("panel", s_sb)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			slot_box.add_child(row)

			var tex := _load_icon_safe(tid)
			if tex != null:
				var tr := TextureRect.new()
				tr.texture = tex
				tr.custom_minimum_size = Vector2(22, 22)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				row.add_child(tr)

			var lv_lbl := Label.new()
			lv_lbl.text = "LV.%d" % lv
			UITheme.apply_pixel_label(lv_lbl, 8, Color(0.92, 0.96, 1.0), true)
			row.add_child(lv_lbl)
		else:
			s_sb.bg_color = Color(0.06, 0.055, 0.08, 0.85)
			s_sb.border_color = Color(0.24, 0.25, 0.30, 0.85)
			slot_box.add_theme_stylebox_override("panel", s_sb)
			var empty_lbl := Label.new()
			empty_lbl.text = "OPEN"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UITheme.apply_pixel_label(empty_lbl, 8, Color(0.50, 0.50, 0.56), false)
			slot_box.add_child(empty_lbl)

		_slots_hbox.add_child(slot_box)

	_reroll_btn.text = "REROLL (%d)" % RunManager.rerolls_left
	_reroll_btn.disabled = RunManager.rerolls_left <= 0

	if _banish_mode:
		_banish_btn.text = "CANCEL"
	else:
		_banish_btn.text = "BANISH (%d)" % RunManager.banishes_left
	_banish_btn.disabled = (RunManager.banishes_left <= 0 and not _banish_mode)


func _on_reroll_pressed() -> void:
	if not RunManager.use_reroll():
		return
	AudioManager.play_ui_click()
	_banish_mode = false
	_generate_offers()
	_rebuild_cards()
	_rebuild_bottom_strip()


func _on_banish_pressed() -> void:
	AudioManager.play_ui_click()
	_banish_mode = not _banish_mode
	_rebuild_cards()
	_rebuild_bottom_strip()


func _find_equipped_fusion_partner(trait_id: String) -> FusionRecipe:
	for recipe in DataRegistry.get_fusions_involving(trait_id):
		if RunManager.has_fusion(recipe.id):
			continue
		var partner_id := recipe.get_partner(trait_id)
		if RunManager.equipped_traits.has(partner_id):
			return recipe
	return null


func _build_icon_box(icon_id: String, border_col: Color, is_fusion: bool) -> Control:
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(48, 48)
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
		tr.position = Vector2(4, 4)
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
	sb.content_margin_left = 5
	sb.content_margin_right = 5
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
