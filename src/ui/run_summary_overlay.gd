class_name RunSummaryOverlay
extends CanvasLayer

## Victory / Defeat Run Summary Screen for 360x640 Portrait.
## Displays run stats, offers Blood Forge upgrades, instant 1-tap DESCEND AGAIN,
## and CRYPT ENTRANCE hero selection return.

signal descend_deeper_requested
signal forge_requested
signal play_again_requested
signal change_hero_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _card: PanelContainer
var _banner_lbl: Label
var _sub_lbl: Label
var _stats_vbox: VBoxContainer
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
	_backdrop.color = Color(0.03, 0.025, 0.04, 0.86)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.position = Vector2(18, 66)
	_card.size = Vector2(324, 508)
	_card.pivot_offset = Vector2(162, 254)
	UITheme.apply_panel_style(_card, "crimson", 14, 14)
	_backdrop.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_card.add_child(vbox)

	_banner_lbl = Label.new()
	_banner_lbl.text = "Fallen at Depth 1"
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(_banner_lbl, 26, Color(0.96, 0.34, 0.28))
	vbox.add_child(_banner_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Build & merge in the Crypt Sanctuary & descend deeper!"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(_sub_lbl, 11, Color(0.88, 0.84, 0.80))
	vbox.add_child(_sub_lbl)

	var stats_panel := PanelContainer.new()
	UITheme.apply_panel_style(stats_panel, "stone", 12, 10)
	vbox.add_child(stats_panel)

	_stats_vbox = VBoxContainer.new()
	_stats_vbox.add_theme_constant_override("separation", 7)
	stats_panel.add_child(_stats_vbox)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_forge_btn = Button.new()
	_forge_btn.text = "CRYPT SANCTUARY - MERGE/BUILD!"
	_forge_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.apply_button_style(_forge_btn, "gold", Color(1.0, 0.96, 0.84), 9)
	_forge_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		forge_requested.emit()
	)
	vbox.add_child(_forge_btn)

	_descend_btn = Button.new()
	_descend_btn.text = "DESCEND DEEPER"
	_descend_btn.custom_minimum_size = Vector2(0, 38)
	_descend_btn.visible = false
	UITheme.apply_button_style(_descend_btn, "gold", Color(1.0, 0.94, 0.72), 10)
	_descend_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		descend_deeper_requested.emit()
	)
	vbox.add_child(_descend_btn)

	_play_again_btn = Button.new()
	_play_again_btn.text = "DESCEND AGAIN"
	_play_again_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.apply_button_style(_play_again_btn, "ember", Color(1.0, 0.96, 0.88), 11)
	_play_again_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		play_again_requested.emit()
	)
	vbox.add_child(_play_again_btn)

	_change_hero_btn = Button.new()
	_change_hero_btn.text = "CRYPT ENTRANCE"
	_change_hero_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.apply_button_style(_change_hero_btn, "iron", Color(0.88, 0.84, 0.80), 9)
	_change_hero_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		visible = false
		change_hero_requested.emit()
	)
	vbox.add_child(_change_hero_btn)


func show_summary(victory: bool, stats: Dictionary) -> void:
	_last_stats = stats.duplicate()
	var wave_reached: int = int(stats.get("wave_reached", 1))
	var hero_name: String = str(stats.get("hero_name", "Vael"))

	UITheme.apply_panel_style(_card, "gold" if victory else "crimson", 14, 14)
	_banner_lbl.text = "Fallen in the Crypt"
	UITheme.apply_display_label(_banner_lbl, 28, Color(0.98, 0.36, 0.28))
	_sub_lbl.text = "%s fell on Floor %d. Build & merge in the Crypt Sanctuary!" % [hero_name, wave_reached]

	_populate_stats_rows()
	_descend_btn.visible = false

	visible = true
	_card.scale = Vector2(0.88, 0.88)
	_card.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.15)


func refresh_shard_display() -> void:
	if not visible or _last_stats.is_empty():
		return
	_populate_stats_rows()


func _populate_stats_rows() -> void:
	var wave_reached: int = int(_last_stats.get("wave_reached", 1))
	var enemies_slain: int = int(_last_stats.get("enemies_slain", 0))
	var bank_kills: int = int(_last_stats.get("bank_kills", 0))
	var fusions_count: int = int(_last_stats.get("fusions_triggered", RunManager.active_fusions.size()))
	var run_shards: int = int(_last_stats.get("run_shards", 0))
	var run_blueprints: int = int(_last_stats.get("run_blueprints", RunManager.run_blueprints))

	for c in _stats_vbox.get_children():
		c.queue_free()

	_add_stat_row("Depth Reached", "F%d (BEST %d)" % [wave_reached, MetaManager.best_wave], Color(0.96, 0.88, 0.72))
	_add_stat_row("Enemies Slain", str(enemies_slain), Color(0.92, 0.88, 0.82))
	_add_stat_row("Bank-Shot Kills", str(bank_kills), Color(0.96, 0.68, 0.28))
	_add_stat_row("Evolutions", str(fusions_count), Color(0.96, 0.78, 0.30))
	_add_stat_row("Relic Shards", "+%d (BANK %d)" % [run_shards, MetaManager.relic_shards], Color(1.0, 0.84, 0.34))
	_add_stat_row("Boss Blueprints", "+%d (BANK %d)" % [run_blueprints, MetaManager.blueprints], Color(0.45, 0.92, 1.0))

	if _forge_btn != null:
		var action_ready := MetaManager.has_any_mergeable_pair() or MetaManager.can_afford_any_action()
		if action_ready:
			_forge_btn.text = "CRYPT SANCTUARY - MERGE/BUILD!"
			UITheme.apply_button_style(_forge_btn, "gold", Color(1.0, 0.96, 0.84), 8)
		else:
			_forge_btn.text = "CRYPT SANCTUARY (%d SHD)" % MetaManager.relic_shards
			UITheme.apply_button_style(_forge_btn, "iron", Color(0.84, 0.80, 0.74), 9)


func _add_stat_row(label_text: String, val_text: String, val_color: Color) -> void:
	var row := HBoxContainer.new()
	_stats_vbox.add_child(row)

	var l := Label.new()
	l.text = label_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_body_label(l, 12, Color(0.78, 0.78, 0.84))
	row.add_child(l)

	var v := Label.new()
	v.text = val_text
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_pixel_label(v, 9, val_color, true)
	row.add_child(v)
