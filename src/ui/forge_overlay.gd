class_name ForgeOverlay
extends CanvasLayer

## Blood Forge — Permanent Between-Run Meta-Upgrade Shop (360x640 Portrait).
## Spend Relic Shards earned in runs to permanently increase Weapon DMG, Ram DMG,
## Max HP, Crit Chance/DMG, Relic Greed, and Aim Focus so every return pushes deeper.

signal forge_closed
signal upgrade_purchased(upgrade_id: String, new_level: int)

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _panel: PanelContainer
var _shards_lbl: Label
var _depth_lbl: Label
var _list_vbox: VBoxContainer
var _close_btn: Button


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func open_forge() -> void:
	_rebuild_list()
	visible = true
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


func close_forge() -> void:
	visible = false
	forge_closed.emit()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.025, 0.032, 0.90)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.position = Vector2(12, 16)
	_panel.size = Vector2(336, 608)
	_panel.pivot_offset = Vector2(168, 304)
	UITheme.apply_panel_style(_panel, "gold", 12, 10)
	_backdrop.add_child(_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 7)
	_panel.add_child(root_vbox)

	# Header
	var title := Label.new()
	title.text = "Blood Forge"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(title, 30, Color(0.98, 0.78, 0.32))
	root_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Permanent upgrades carry into every descent."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(sub, 11, Color(0.78, 0.74, 0.70))
	root_vbox.add_child(sub)

	# Currency strip
	var bank_panel := PanelContainer.new()
	UITheme.apply_panel_style(bank_panel, "stone", 10, 7)
	root_vbox.add_child(bank_panel)

	var bank_row := HBoxContainer.new()
	bank_panel.add_child(bank_row)

	_shards_lbl = Label.new()
	_shards_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(_shards_lbl, 10, Color(0.98, 0.80, 0.34), true)
	bank_row.add_child(_shards_lbl)

	_depth_lbl = Label.new()
	_depth_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_pixel_label(_depth_lbl, 8, Color(0.78, 0.74, 0.70), false)
	bank_row.add_child(_depth_lbl)

	# Upgrade list
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_vbox)

	# Close button
	_close_btn = Button.new()
	_close_btn.text = "RETURN TO CRYPT"
	_close_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.apply_button_style(_close_btn, "iron", Color(0.95, 0.91, 0.84), 10)
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_forge()
	)
	root_vbox.add_child(_close_btn)


func _rebuild_list() -> void:
	_shards_lbl.text = "SHARDS: %d" % MetaManager.relic_shards
	_depth_lbl.text = "BEST: F%d" % MetaManager.best_wave

	for c in _list_vbox.get_children():
		c.queue_free()

	for def in MetaManager.get_upgrade_defs():
		_list_vbox.add_child(_build_upgrade_row(def))


func _build_upgrade_row(def: Dictionary) -> Control:
	var uid: String = str(def["id"])
	var lv: int = MetaManager.get_upgrade_level(uid)
	var maxed: bool = lv >= MetaManager.MAX_UPGRADE_LEVEL
	var cost: int = MetaManager.get_upgrade_cost(uid)
	var can_afford: bool = (not maxed) and MetaManager.relic_shards >= cost
	var accent: Color = def["color"]

	var card := PanelContainer.new()
	UITheme.apply_panel_style(card, "stone", 10, 8, Color(1.06, 1.04, 1.02) if can_afford else Color(0.92, 0.90, 0.94))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hbox.add_child(info)

	var top_row := HBoxContainer.new()
	info.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = str(def["name"]).to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(name_lbl, 9, accent.lightened(0.20), true)
	top_row.add_child(name_lbl)

	var lv_lbl := Label.new()
	lv_lbl.text = "LV %d/%d" % [lv, MetaManager.MAX_UPGRADE_LEVEL]
	UITheme.apply_pixel_label(lv_lbl, 8, Color(0.98, 0.84, 0.42) if maxed else Color(0.76, 0.72, 0.68), false)
	top_row.add_child(lv_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "%s (%s)" % [str(def["desc"]), str(def["value_fmt"])]
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(desc_lbl, 11, Color(0.88, 0.84, 0.80))
	info.add_child(desc_lbl)

	# Level progress bar strip
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0, 4)
	bar_bg.color = Color(0.05, 0.04, 0.06, 1.0)
	info.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.anchor_right = float(lv) / float(MetaManager.MAX_UPGRADE_LEVEL)
	bar_fill.anchor_bottom = 1.0
	bar_fill.color = accent
	bar_bg.add_child(bar_fill)

	# Buy button
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(80, 44)
	btn.disabled = not can_afford
	btn.text = "MAXED" if maxed else ("FORGE\n%d SHD" % cost)
	if can_afford:
		UITheme.apply_button_style(btn, "gold", Color(1.0, 0.96, 0.86), 8)
	else:
		UITheme.apply_button_style(btn, "iron", Color(0.56, 0.52, 0.50), 8)

	btn.pressed.connect(func() -> void:
		if MetaManager.buy_upgrade(uid):
			AudioManager.play_level_up()
			upgrade_purchased.emit(uid, MetaManager.get_upgrade_level(uid))
			_rebuild_list()
	)
	hbox.add_child(btn)
	return card
