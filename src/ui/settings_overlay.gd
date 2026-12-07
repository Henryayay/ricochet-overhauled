class_name SettingsOverlay
extends CanvasLayer

## Minimalist HD Settings Modal (SFX Volume + Screen Shake) & Reusable 2-Step Reset Confirm Dialog.
## Layer 38 — renders cleanly over Front Page, Connected Hub, or in-run Pause Modal.

signal closed

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _backdrop: ColorRect
var _settings_card: PanelContainer
var _confirm_card: PanelContainer

var _vol_slider: HSlider
var _vol_pct_lbl: Label
var _shake_btn: Button

var _confirm_callback: Callable = Callable()
var _active_mode: String = "" # "" | "settings" | "confirm_reset"


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_for_viewport):
		vp.size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()
	call_deferred("_layout_for_viewport")
	visible = false


func _layout_for_viewport() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_h := maxf(vp.get_visible_rect().size.y, 640.0)
	if _settings_card != null:
		_settings_card.position = Vector2(28.0, (vp_h - _settings_card.size.y) * 0.5)
	if _confirm_card != null:
		_confirm_card.position = Vector2(28.0, (vp_h - _confirm_card.size.y) * 0.5)


func is_open() -> bool:
	return visible and _active_mode != ""


func open_settings() -> void:
	_active_mode = "settings"
	_sync_controls_from_meta()
	_confirm_card.visible = false
	_settings_card.visible = true
	visible = true
	UITheme.animate_modal_in(_settings_card, _backdrop, 0.15)


func open_confirm_reset(on_confirmed: Callable) -> void:
	_confirm_callback = on_confirmed
	_active_mode = "confirm_reset"
	_settings_card.visible = false
	_confirm_card.visible = true
	visible = true
	UITheme.animate_modal_in(_confirm_card, _backdrop, 0.15)


func close_if_open() -> bool:
	if not is_open():
		return false
	close_modal()
	return true


func close_modal() -> void:
	if not visible:
		return
	var card: Control = _settings_card if _active_mode == "settings" else _confirm_card
	_active_mode = ""
	UITheme.animate_modal_out(card, _backdrop, func() -> void:
		if _active_mode == "":
			visible = false
			closed.emit()
	, 0.11)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = UITheme.BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	_build_settings_card()
	_build_confirm_card()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			AudioManager.play_ui_click()
			close_modal()


func _build_settings_card() -> void:
	_settings_card = PanelContainer.new()
	_settings_card.position = Vector2(28, 206)
	_settings_card.size = Vector2(304, 226)
	_settings_card.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_forged_panel(_settings_card, "gold", 18, 16)
	_backdrop.add_child(_settings_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_settings_card.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_display_label(title, 20, UITheme.GOLD_BRIGHT)
	hdr.add_child(title)

	var x_btn := Button.new()
	x_btn.text = "✕"
	x_btn.custom_minimum_size = Vector2(28, 28)
	UITheme.apply_button_style(x_btn, "ghost", UITheme.TEXT_SECONDARY, 12, 8)
	x_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_modal()
	)
	hdr.add_child(x_btn)

	# Subtle divider
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = UITheme.BORDER_SUBTLE
	vbox.add_child(div)

	# Row 1: SFX Volume
	var vol_block := VBoxContainer.new()
	vol_block.add_theme_constant_override("separation", 6)
	vbox.add_child(vol_block)

	var vol_top := HBoxContainer.new()
	vol_block.add_child(vol_top)

	var vol_lbl := Label.new()
	vol_lbl.text = "SFX Volume"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_ui_label(vol_lbl, 12, UITheme.TEXT_PRIMARY, true)
	vol_top.add_child(vol_lbl)

	_vol_pct_lbl = Label.new()
	_vol_pct_lbl.text = "100%"
	UITheme.apply_ui_label(_vol_pct_lbl, 11, UITheme.GOLD_BRIGHT, true)
	vol_top.add_child(_vol_pct_lbl)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.step = 5.0
	_vol_slider.value = 100.0
	_vol_slider.custom_minimum_size = Vector2(0, 22)
	_vol_slider.focus_mode = Control.FOCUS_NONE
	_vol_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_slider(_vol_slider)
	_vol_slider.value_changed.connect(_on_volume_changed)
	_vol_slider.drag_ended.connect(_on_volume_drag_ended)
	vol_block.add_child(_vol_slider)

	# Row 2: Screen Shake
	var shake_row := HBoxContainer.new()
	shake_row.add_theme_constant_override("separation", 10)
	vbox.add_child(shake_row)

	var shake_lbl := Label.new()
	shake_lbl.text = "Screen Shake"
	shake_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(shake_lbl, 12, UITheme.TEXT_PRIMARY, true)
	shake_row.add_child(shake_lbl)

	_shake_btn = Button.new()
	_shake_btn.custom_minimum_size = Vector2(76, 30)
	_shake_btn.pressed.connect(_on_shake_toggled)
	shake_row.add_child(_shake_btn)

	# Done CTA
	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.apply_button_style(done_btn, "iron", UITheme.TEXT_PRIMARY, 12, 8)
	done_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_modal()
	)
	vbox.add_child(done_btn)


func _build_confirm_card() -> void:
	_confirm_card = PanelContainer.new()
	_confirm_card.position = Vector2(28, 220)
	_confirm_card.size = Vector2(304, 198)
	_confirm_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_card.visible = false
	UITheme.apply_forged_panel(_confirm_card, "crimson", 18, 16)
	_backdrop.add_child(_confirm_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_confirm_card.add_child(vbox)

	var title := Label.new()
	title.text = "RESET SAVE?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(title, 20, Color(1.0, 0.56, 0.58))
	vbox.add_child(title)

	var body := Label.new()
	body.text = "Erases all Shards, Blueprints, Best Floor, and Town Sanctuary buildings. Your Settings stay untouched."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(body, 11, UITheme.TEXT_SECONDARY)
	vbox.add_child(body)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.apply_button_style(cancel_btn, "iron", UITheme.TEXT_PRIMARY, 11, 8)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		close_modal()
	)
	btn_row.add_child(cancel_btn)

	var reset_btn := Button.new()
	reset_btn.text = "RESET"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.apply_button_style(reset_btn, "danger", Color(1.0, 0.88, 0.90), 11, 8)
	reset_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		var cb := _confirm_callback
		_confirm_callback = Callable()
		close_modal()
		if cb.is_valid():
			cb.call()
	)
	btn_row.add_child(reset_btn)


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = UITheme.SURFACE_SUBTLE
	track.set_corner_radius_all(4)
	track.set_border_width_all(1)
	track.border_color = UITheme.BORDER_SUBTLE
	track.content_margin_top = 4
	track.content_margin_bottom = 4

	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GOLD
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4

	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = UITheme.GOLD_BRIGHT

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	var knob_norm := _make_slider_knob_tex(UITheme.GOLD_BRIGHT, UITheme.BG_DEEP)
	var knob_hi := _make_slider_knob_tex(Color.WHITE, UITheme.GOLD)
	slider.add_theme_icon_override("grabber", knob_norm)
	slider.add_theme_icon_override("grabber_highlight", knob_hi)


func _make_slider_knob_tex(ring_col: Color, core_col: Color) -> ImageTexture:
	var sz := 14
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(sz - 1) * 0.5, float(sz - 1) * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x), float(y)).distance_to(c)
			if d <= 3.4:
				img.set_pixel(x, y, core_col)
			elif d <= 6.0:
				img.set_pixel(x, y, ring_col)
			elif d <= 6.8:
				var a := clampf((6.8 - d) / 0.8, 0.0, 1.0)
				img.set_pixel(x, y, Color(ring_col.r, ring_col.g, ring_col.b, a * 0.9))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _sync_controls_from_meta() -> void:
	var pct := roundf(MetaManager.sfx_volume * 100.0)
	_vol_slider.set_value_no_signal(pct)
	_vol_pct_lbl.text = "MUTE" if pct <= 0.5 else ("%d%%" % int(pct))
	_refresh_shake_button()


func _refresh_shake_button() -> void:
	var on := MetaManager.screen_shake_enabled
	_shake_btn.text = "ON" if on else "OFF"
	if on:
		UITheme.apply_button_style(_shake_btn, "gold", Color(1.0, 0.98, 0.90), 11, 5)
	else:
		UITheme.apply_button_style(_shake_btn, "ghost", UITheme.TEXT_MUTED, 11, 5)


func _on_volume_changed(val: float) -> void:
	MetaManager.set_sfx_volume(val / 100.0)
	_vol_pct_lbl.text = "MUTE" if val <= 0.5 else ("%d%%" % int(roundf(val)))


func _on_volume_drag_ended(_value_changed: bool) -> void:
	if MetaManager.sfx_volume > 0.01:
		AudioManager.play_ui_click()


func _on_shake_toggled() -> void:
	MetaManager.set_screen_shake_enabled(not MetaManager.screen_shake_enabled)
	AudioManager.play_ui_click()
	_refresh_shake_button()
