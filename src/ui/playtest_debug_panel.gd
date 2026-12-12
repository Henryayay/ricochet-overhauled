class_name PlaytestDebugPanel
extends CanvasLayer

## Compact semi-transparent Playtest Debug Panel (toggled via F1 or HUD [F1] Test button).
## Emits RunManager.debug_command(cmd, arg) so Main / WaveSpawner / Player execute actions cleanly.

var _panel: PanelContainer
var _god_btn: Button
var _hero_btn: Button
var _zone2_btn: Button
var _status_lbl: Label


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	set_panel_visible(false)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.position = Vector2(140, 48)
	_panel.size = Vector2(212, 374)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.15, 0.90)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.border_color = Color(0.36, 0.80, 0.96, 0.92)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "PLAYTEST DEBUG [F1]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	hdr.add_child(title)

	var close_btn := _make_btn("X", Color(0.35, 0.14, 0.22), Color(1.0, 0.8, 0.85))
	close_btn.custom_minimum_size = Vector2(22, 20)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_panel_visible(false)
	)
	hdr.add_child(close_btn)

	# Wave jumps
	var wave_row := HBoxContainer.new()
	wave_row.add_theme_constant_override("separation", 4)
	vbox.add_child(wave_row)

	var next_w := _make_btn("Next Wave", Color(0.16, 0.28, 0.44), Color.WHITE)
	next_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_w.pressed.connect(func() -> void: _send("next_wave", 0, "Skipped to Next Wave"))
	wave_row.add_child(next_w)

	var w5_btn := _make_btn("Jump W5", Color(0.38, 0.28, 0.12), Color(1.0, 0.90, 0.45))
	w5_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w5_btn.pressed.connect(func() -> void: _send("jump_wave", 5, "Jumped to W5 Mini-Boss"))
	wave_row.add_child(w5_btn)

	var w10_btn := _make_btn("Jump W10 Sector Boss", Color(0.42, 0.14, 0.24), Color(1.0, 0.82, 0.86))
	w10_btn.pressed.connect(func() -> void: _send("jump_wave", 10, "Jumped to W10 Crystal Warden"))
	vbox.add_child(w10_btn)

	# Draft & Fusion triggers
	var lvl_btn := _make_btn("Trigger Level-Up Draft", Color(0.14, 0.36, 0.38), Color(0.75, 1.0, 0.95))
	lvl_btn.pressed.connect(func() -> void: _send("level_up", 0, "Triggered Level-Up Draft"))
	vbox.add_child(lvl_btn)

	var fus_btn := _make_btn("Spawn Fusion Core", Color(0.42, 0.32, 0.10), Color(1.0, 0.92, 0.42))
	fus_btn.pressed.connect(func() -> void: _send("spawn_fusion_core", 0, "Spawned Fusion Core"))
	vbox.add_child(fus_btn)

	# Hero swap
	_hero_btn = _make_btn("Swap Hero (Kip <-> Bramble)", Color(0.24, 0.20, 0.42), Color(0.92, 0.88, 1.0))
	_hero_btn.pressed.connect(func() -> void: _send("swap_hero", 0, "Swapped Hero"))
	vbox.add_child(_hero_btn)

	# Survivability row
	var surv_row := HBoxContainer.new()
	surv_row.add_theme_constant_override("separation", 4)
	vbox.add_child(surv_row)

	var heal_btn := _make_btn("Heal Full", Color(0.14, 0.38, 0.24), Color(0.76, 1.0, 0.82))
	heal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal_btn.pressed.connect(func() -> void: _send("heal_full", 0, "Healed to Full HP"))
	surv_row.add_child(heal_btn)

	_god_btn = _make_btn("God Mode: OFF", Color(0.24, 0.26, 0.34), Color(0.90, 0.92, 0.98))
	_god_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_god_btn.pressed.connect(_on_toggle_god_mode)
	surv_row.add_child(_god_btn)

	# Instant 3x Charge
	var chg_btn := _make_btn("Instant 3x Charge", Color(0.16, 0.42, 0.56), Color(0.72, 0.98, 1.0))
	chg_btn.pressed.connect(func() -> void: _send("max_charge", 0, "Charged to 3x MAX!"))
	vbox.add_child(chg_btn)

	# Zone 2 Sunken Temple Unlock & Switch Toggle
	_zone2_btn = _make_btn("Zone 2: OFF", Color(0.14, 0.36, 0.34), Color(0.65, 0.98, 0.92))
	_zone2_btn.pressed.connect(func() -> void:
		_send("toggle_zone_2", 0, "Toggled Zone 2: Sunken Temple")
		call_deferred("_refresh_god_button")
	)
	vbox.add_child(_zone2_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready for rapid playtesting."
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 9)
	_status_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
	vbox.add_child(_status_lbl)


func toggle_panel() -> void:
	set_panel_visible(not _panel.visible)


func set_panel_visible(v: bool) -> void:
	if _panel != null:
		_panel.visible = v
	visible = v
	if v:
		_refresh_god_button()


func is_panel_open() -> bool:
	return _panel != null and _panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		toggle_panel()
		get_viewport().set_input_as_handled()


func _on_toggle_god_mode() -> void:
	AudioManager.play_ui_click()
	RunManager.god_mode = not RunManager.god_mode
	_refresh_god_button()
	RunManager.debug_command.emit("god_mode", RunManager.god_mode)
	_status_lbl.text = "God Mode: %s" % ("ON" if RunManager.god_mode else "OFF")


func _refresh_god_button() -> void:
	if _god_btn == null:
		return
	if RunManager.god_mode:
		_god_btn.text = "God: ON"
		_style_btn(_god_btn, Color(0.54, 0.40, 0.10), Color(1.0, 0.94, 0.48))
	else:
		_god_btn.text = "God: OFF"
		_style_btn(_god_btn, Color(0.24, 0.26, 0.34), Color(0.90, 0.92, 0.98))
	if _zone2_btn != null and MetaManager != null:
		if MetaManager.debug_unlock_zone_2:
			_zone2_btn.text = "Zone 2: ON (Temple)"
			_style_btn(_zone2_btn, Color(0.14, 0.50, 0.46), Color(0.75, 1.0, 0.96))
		else:
			_zone2_btn.text = "Zone 2: OFF"
			_style_btn(_zone2_btn, Color(0.18, 0.26, 0.30), Color(0.72, 0.90, 0.90))


func _send(cmd: String, arg: Variant, msg: String) -> void:
	AudioManager.play_ui_click()
	_status_lbl.text = msg
	RunManager.debug_command.emit(cmd, arg)


func _make_btn(text: String, bg: Color, fg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 26)
	btn.add_theme_font_size_override("font_size", 10)
	_style_btn(btn, bg, fg)
	return btn


func _style_btn(btn: Button, bg: Color, fg: Color) -> void:
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_width_left = 1
	normal.border_width_right = 1
	normal.border_width_top = 1
	normal.border_width_bottom = 2
	normal.border_color = bg.lightened(0.32)
	normal.corner_radius_top_left = 4
	normal.corner_radius_top_right = 4
	normal.corner_radius_bottom_left = 4
	normal.corner_radius_bottom_right = 4
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.14)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.14)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
