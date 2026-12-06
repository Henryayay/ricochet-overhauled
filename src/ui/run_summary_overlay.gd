class_name RunSummaryOverlay
extends CanvasLayer

## Sleek HD Victory / Defeat Post-Run Summary Screen (360x640 logical portrait, layer = 30).
## Displays staggered 2-column combat metrics, highlighted loot earned, and smooth CTAs
## to Descend Again, jump straight into the Sanctuary tab, or return to the Hub.

signal descend_deeper_requested
signal forge_requested
signal play_again_requested
signal change_hero_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _card: PanelContainer
var _banner_lbl: Label
var _sub_lbl: Label
var _stats_grid: GridContainer
var _loot_hbox: HBoxContainer
var _forge_btn: Button
var _descend_btn: Button
var _play_again_btn: Button
var _change_hero_btn: Button
var _last_stats: Dictionary = {}


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = UITheme.BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.position = Vector2(22, 82)
	_card.size = Vector2(316, 478)
	UITheme.apply_forged_panel(_card, "crimson", 18, 18)
	_backdrop.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_card.add_child(vbox)

	# Header
	var hdr := VBoxContainer.new()
	hdr.add_theme_constant_override("separation", 3)
	vbox.add_child(hdr)

	_banner_lbl = Label.new()
	_banner_lbl.text = "FALLEN ON FLOOR 1"
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(_banner_lbl, 22, Color(1.0, 0.50, 0.48))
	hdr.add_child(_banner_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Vael • Crypt Descent"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(_sub_lbl, 11, UITheme.TEXT_MUTED)
	hdr.add_child(_sub_lbl)

	# 2-Column Metric Grid (zero nested stone boxes!)
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 8)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_stats_grid)

	# Highlighted Loot Earned Strip
	var loot_panel := PanelContainer.new()
	UITheme.apply_surface_style(loot_panel, "subtle", 10, 12, 9, UITheme.GOLD)
	vbox.add_child(loot_panel)

	_loot_hbox = HBoxContainer.new()
	_loot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_loot_hbox.add_theme_constant_override("separation", 16)
	loot_panel.add_child(_loot_hbox)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Action Buttons
	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_col)

	_descend_btn = Button.new()
	_descend_btn.text = "DESCEND DEEPER"
	_descend_btn.custom_minimum_size = Vector2(0, 42)
	_descend_btn.visible = false
	UITheme.apply_button_style(_descend_btn, "gold", Color(1.0, 0.98, 0.90), 12, 9)
	_descend_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		descend_deeper_requested.emit()
	)
	btn_col.add_child(_descend_btn)

	_play_again_btn = Button.new()
	_play_again_btn.text = "DESCEND AGAIN"
	_play_again_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.apply_button_style(_play_again_btn, "ember", Color(1.0, 0.97, 0.92), 13, 9)
	_play_again_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		play_again_requested.emit()
	)
	btn_col.add_child(_play_again_btn)

	_forge_btn = Button.new()
	_forge_btn.text = "OPEN SANCTUARY"
	_forge_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.apply_button_style(_forge_btn, "gold", Color(1.0, 0.98, 0.90), 11, 9)
	_forge_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		forge_requested.emit()
	)
	btn_col.add_child(_forge_btn)

	_change_hero_btn = Button.new()
	_change_hero_btn.text = "RETURN TO HUB"
	_change_hero_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_button_style(_change_hero_btn, "ghost", UITheme.TEXT_SECONDARY, 11, 9)
	_change_hero_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		change_hero_requested.emit()
	)
	btn_col.add_child(_change_hero_btn)


func show_summary(victory: bool, stats: Dictionary) -> void:
	_last_stats = stats.duplicate()
	var wave_reached: int = int(stats.get("wave_reached", 1))
	var hero_name: String = str(stats.get("hero_name", "Vael"))

	UITheme.apply_forged_panel(_card, "gold" if victory else "crimson", 18, 18)
	if victory:
		_banner_lbl.text = "FLOOR %d CLEARED" % wave_reached
		UITheme.apply_display_label(_banner_lbl, 22, UITheme.GOLD_BRIGHT)
	else:
		_banner_lbl.text = "FALLEN ON FLOOR %d" % wave_reached
		UITheme.apply_display_label(_banner_lbl, 22, Color(1.0, 0.50, 0.48))

	_sub_lbl.text = "%s  •  Best Depth F%d" % [hero_name, MetaManager.best_wave]

	_populate_stats()
	_descend_btn.visible = false

	visible = true
	UITheme.animate_modal_in(_card, _backdrop, 0.18)
	UITheme.animate_stagger_children(_stats_grid, 0.04, 8.0, 0.14)


func refresh_shard_display() -> void:
	if not visible or _last_stats.is_empty():
		return
	_populate_stats()


func _populate_stats() -> void:
	var wave_reached: int = int(_last_stats.get("wave_reached", 1))
	var enemies_slain: int = int(_last_stats.get("enemies_slain", 0))
	var bank_kills: int = int(_last_stats.get("bank_kills", 0))
	var fusions_count: int = int(_last_stats.get("fusions_triggered", RunManager.active_fusions.size()))
	var run_shards: int = int(_last_stats.get("run_shards", 0))
	var run_blueprints: int = int(_last_stats.get("run_blueprints", RunManager.run_blueprints))

	for c in _stats_grid.get_children():
		c.queue_free()

	_add_metric_tile("DEPTH", "F%d" % wave_reached, UITheme.GOLD_BRIGHT)
	_add_metric_tile("SLAIN", str(enemies_slain), UITheme.TEXT_PRIMARY)
	_add_metric_tile("BANK KILLS", str(bank_kills), UITheme.EMBER_BRIGHT)
	_add_metric_tile("EVOLUTIONS", str(fusions_count), UITheme.CYAN)

	for c in _loot_hbox.get_children():
		c.queue_free()

	_add_loot_item("shard", "+%d" % run_shards, "Bank %d" % MetaManager.relic_shards, UITheme.GOLD_BRIGHT)
	_add_loot_item("bp", "+%d" % run_blueprints, "Bank %d" % MetaManager.blueprints, UITheme.CYAN)

	if _forge_btn != null:
		var action_ready := MetaManager.has_any_mergeable_pair() or MetaManager.can_afford_any_action()
		if action_ready:
			_forge_btn.text = "SANCTUARY  •  UPGRADE READY"
			UITheme.apply_button_style(_forge_btn, "gold", Color(1.0, 0.98, 0.90), 11, 9)
		else:
			_forge_btn.text = "OPEN SANCTUARY"
			UITheme.apply_button_style(_forge_btn, "iron", UITheme.TEXT_PRIMARY, 11, 9)


func _add_metric_tile(label_text: String, val_text: String, val_color: Color) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_surface_style(tile, "subtle", 10, 10, 8)
	_stats_grid.add_child(tile)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	tile.add_child(v)

	var lbl := Label.new()
	lbl.text = label_text
	UITheme.apply_ui_label(lbl, 9, UITheme.TEXT_MUTED, true)
	v.add_child(lbl)

	var val := Label.new()
	val.text = val_text
	UITheme.apply_ui_label(val, 16, val_color, true)
	v.add_child(val)


func _add_loot_item(icon_kind: String, main_text: String, sub_text: String, col: Color) -> void:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	_loot_hbox.add_child(v)

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 5)
	v.add_child(top)

	top.add_child(UITheme.make_currency_icon(icon_kind, 14))

	var m := Label.new()
	m.text = main_text
	UITheme.apply_ui_label(m, 14, col, true)
	top.add_child(m)

	var s := Label.new()
	s.text = sub_text
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(s, 10, UITheme.TEXT_MUTED)
	v.add_child(s)
