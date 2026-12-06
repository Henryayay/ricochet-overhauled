class_name CombatHUD
extends CanvasLayer

## Top XP bar, dungeon stone header (HP hearts, Wave/Boss badge, Shards, Pause, [F1] Test),
## crimson 9-slice Boss HP bar with 50% phase notch, bottom Trait/Fusion badges,
## Wave 1 control hint, and stone 9-slice Pause modal.

signal pause_toggled
signal debug_toggle_requested
signal restart_requested
signal return_to_title_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

const VIEWPORT_W := 360.0
const VIEWPORT_H := 640.0

var _root: Control
var _xp_fill: ColorRect
var _xp_ratio: float = 0.0
var _xp_tween: Tween = null

var _hearts_widget: HeartsBarWidget
var _wave_label: Label
var _wave_icon: WaveBadgeIcon
var _level_label: Label
var _shards_label: Label
var _pause_btn: Button
var _debug_btn: Button

var _boss_container: PanelContainer
var _boss_name_label: Label
var _boss_hp_fill: ColorRect
var _boss_hp_text: Label
var _boss_visible_target: bool = false

var _traits_row: HBoxContainer
var _fusions_row: HBoxContainer

var _hint_panel: PanelContainer
var _hint_timer: float = 0.0
var _hint_active: bool = false

var _floor_toast_panel: PanelContainer
var _floor_toast_title: Label
var _floor_toast_event: Label
var _floor_toast_tween: Tween = null

var _pause_modal: ColorRect

var _current_hp: int = 5
var _max_hp: int = 5


class HeartsBarWidget extends Control:
	var current_hp: int = 5
	var max_hp: int = 5
	var god_mode: bool = false
	var flash_timer: float = 0.0
	var shake_timer: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(96, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_hp(cur: int, mx: int, hurt: bool) -> void:
		current_hp = clampi(cur, 0, maxi(mx, 1))
		max_hp = maxi(mx, 1)
		if hurt:
			flash_timer = 0.22
			shake_timer = 0.24
		else:
			flash_timer = 0.0
			shake_timer = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		var dirty := false
		if flash_timer > 0.0:
			flash_timer = maxf(0.0, flash_timer - delta)
			dirty = true
		if shake_timer > 0.0:
			shake_timer = maxf(0.0, shake_timer - delta)
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var shake_x: float = sin(shake_timer * 70.0) * 3.0 * (shake_timer / 0.24) if shake_timer > 0.0 else 0.0
		var spacing: float = 13.0 if max_hp <= 7 else 11.0
		var start_x: float = 4.0 + shake_x
		var cy: float = 8.0
		for i in range(max_hp):
			var filled := i < current_hp
			var cx := start_x + float(i) * spacing
			_draw_heart(Vector2(cx, cy), filled, flash_timer > 0.0)

	func _draw_heart(c: Vector2, filled: bool, white_flash: bool) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0, 5.2),
			c + Vector2(-5.0, 0.2),
			c + Vector2(-5.0, -2.5),
			c + Vector2(-2.6, -4.6),
			c + Vector2(0, -2.2),
			c + Vector2(2.6, -4.6),
			c + Vector2(5.0, -2.5),
			c + Vector2(5.0, 0.2),
		])
		var outline := Color(0.05, 0.04, 0.07, 0.95)
		var fill_col: Color
		if white_flash:
			fill_col = Color(1.0, 1.0, 1.0, 1.0)
		elif filled:
			fill_col = Color(1.0, 0.84, 0.30, 1.0) if god_mode else Color(0.95, 0.20, 0.28, 1.0)
		else:
			fill_col = Color(0.18, 0.16, 0.22, 0.88)
		draw_colored_polygon(pts, fill_col)
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		draw_polyline(loop, outline, 1.3)
		if filled and not white_flash:
			draw_rect(Rect2(c + Vector2(-2.8, -2.8), Vector2(2.0, 1.6)), Color(1.0, 0.88, 0.90, 0.9))


class WaveBadgeIcon extends Control:
	## Draws a tiny golden crown (W5 mini-boss), crimson skull (W10 boss), or abyss diamond (W11+).
	var mode: String = "normal" # "normal", "crown", "skull", "abyss"

	func _init() -> void:
		custom_minimum_size = Vector2(14, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_mode(new_mode: String) -> void:
		mode = new_mode
		visible = (mode != "normal")
		queue_redraw()

	func _draw() -> void:
		match mode:
			"crown":
				var pts := PackedVector2Array([
					Vector2(1, 11), Vector2(1, 4), Vector2(4, 7),
					Vector2(7, 2), Vector2(10, 7), Vector2(13, 4), Vector2(13, 11),
				])
				draw_colored_polygon(pts, Color(1.0, 0.82, 0.22))
				draw_rect(Rect2(2, 11, 10, 2), Color(0.85, 0.56, 0.12))
			"skull":
				draw_circle(Vector2(7, 6), 5.0, Color(0.98, 0.28, 0.34))
				draw_rect(Rect2(4, 9, 6, 3.5), Color(0.98, 0.28, 0.34))
				draw_rect(Rect2(4.2, 5.0, 2.0, 2.0), Color(0.08, 0.06, 0.10))
				draw_rect(Rect2(7.8, 5.0, 2.0, 2.0), Color(0.08, 0.06, 0.10))
			"abyss":
				var pts := PackedVector2Array([
					Vector2(7, 1), Vector2(13, 7), Vector2(7, 13), Vector2(1, 7),
				])
				draw_colored_polygon(pts, Color(0.72, 0.40, 1.0))
				draw_circle(Vector2(7, 7), 2.2, Color(1.0, 0.95, 1.0))


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_connect_signals()
	refresh_all()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# 1. Top 4px full-width ember XP bar (y = 0..4)
	var xp_bg := ColorRect.new()
	xp_bg.position = Vector2(0, 0)
	xp_bg.size = Vector2(VIEWPORT_W, 4)
	xp_bg.color = Color(0.05, 0.04, 0.05, 0.98)
	xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.position = Vector2(0, 0)
	_xp_fill.size = Vector2(0, 4)
	_xp_fill.color = Color(0.96, 0.64, 0.20, 1.0)
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bg.add_child(_xp_fill)

	# 2. Compact top safe-area forged-stone header strip (y = 4..42)
	var header := Panel.new()
	header.position = Vector2(0, 4)
	header.size = Vector2(VIEWPORT_W, 38)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h_style := StyleBoxFlat.new()
	h_style.bg_color = Color(0.085, 0.078, 0.095, 0.96)
	h_style.border_width_top = 1
	h_style.border_width_bottom = 2
	h_style.border_color = Color(0.32, 0.34, 0.40, 0.98)
	header.add_theme_stylebox_override("panel", h_style)
	_root.add_child(header)

	# Left: HP hearts + Level tag
	var left_box := VBoxContainer.new()
	left_box.position = Vector2(6, 4)
	left_box.size = Vector2(104, 30)
	left_box.add_theme_constant_override("separation", 2)
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(left_box)

	_hearts_widget = HeartsBarWidget.new()
	left_box.add_child(_hearts_widget)

	_level_label = Label.new()
	_level_label.text = "LV.1"
	UITheme.apply_pixel_label(_level_label, 8, Color(0.48, 0.94, 0.88), true)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_child(_level_label)

	# Center: Floor/Boss wave badge + crown/skull icon
	var center_box := HBoxContainer.new()
	center_box.position = Vector2(110, 8)
	center_box.size = Vector2(122, 22)
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 4)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(center_box)

	_wave_icon = WaveBadgeIcon.new()
	_wave_icon.visible = false
	center_box.add_child(_wave_icon)

	_wave_label = Label.new()
	_wave_label.text = "FLOOR 1"
	UITheme.apply_pixel_label(_wave_label, 10, Color(0.95, 0.92, 0.86), true)
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(_wave_label)

	# Right: Shards + [F1] + ||
	var right_box := HBoxContainer.new()
	right_box.position = Vector2(232, 7)
	right_box.size = Vector2(122, 24)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 4)
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(right_box)

	var shard_dot := ColorRect.new()
	shard_dot.custom_minimum_size = Vector2(7, 7)
	shard_dot.color = Color(1.0, 0.82, 0.25)
	shard_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shard_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(shard_dot)

	_shards_label = Label.new()
	_shards_label.text = "0"
	_shards_label.custom_minimum_size = Vector2(28, 0)
	UITheme.apply_pixel_label(_shards_label, 9, Color(1.0, 0.86, 0.38), true)
	_shards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(_shards_label)

	_debug_btn = Button.new()
	_debug_btn.text = "[F1]"
	_debug_btn.custom_minimum_size = Vector2(38, 22)
	UITheme.apply_button_style(_debug_btn, "iron", Color(0.62, 0.90, 1.0), 8)
	_debug_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		debug_toggle_requested.emit()
	)
	right_box.add_child(_debug_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "||"
	_pause_btn.custom_minimum_size = Vector2(24, 22)
	UITheme.apply_button_style(_pause_btn, "iron", Color(0.96, 0.93, 0.86), 9)
	_pause_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		pause_toggled.emit()
	)
	right_box.add_child(_pause_btn)

	# 3. Crimson 9-Slice Boss HP Bar (below header: y = 46..84)
	_boss_container = PanelContainer.new()
	_boss_container.position = Vector2(16, 46)
	_boss_container.size = Vector2(328, 38)
	_boss_container.visible = false
	_boss_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_panel_style(_boss_container, "crimson", 10, 7)
	_root.add_child(_boss_container)

	var boss_vbox := VBoxContainer.new()
	boss_vbox.add_theme_constant_override("separation", 4)
	boss_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_container.add_child(boss_vbox)

	var boss_top := HBoxContainer.new()
	boss_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(boss_top)

	_boss_name_label = Label.new()
	_boss_name_label.text = "THE RUNIC CRYSTAL WARDEN"
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pixel_label(_boss_name_label, 10, Color(1.0, 0.88, 0.48), true)
	_boss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_top.add_child(_boss_name_label)

	_boss_hp_text = Label.new()
	_boss_hp_text.text = "2600 / 2600"
	_boss_hp_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pixel_label(_boss_hp_text, 8, Color(1.0, 0.78, 0.82), true)
	_boss_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_top.add_child(_boss_hp_text)

	var bar_track := Control.new()
	bar_track.custom_minimum_size = Vector2(308, 8)
	bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(bar_track)

	var bar_bg := ColorRect.new()
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.color = Color(0.14, 0.06, 0.08, 1.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(bar_bg)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(0, 0)
	_boss_hp_fill.size = Vector2(308, 8)
	_boss_hp_fill.color = Color(0.94, 0.22, 0.26, 1.0)
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(_boss_hp_fill)

	# 50% Phase Notch
	var notch := ColorRect.new()
	notch.position = Vector2(153, -1)
	notch.size = Vector2(2, 10)
	notch.color = Color(1.0, 0.94, 0.72, 0.95)
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(notch)

	# 4. Bottom unobtrusive Dual-Track Rune/Passive & Evolution/Apex icon badges
	_traits_row = HBoxContainer.new()
	_traits_row.position = Vector2(8, 609)
	_traits_row.size = Vector2(226, 24)
	_traits_row.add_theme_constant_override("separation", 3)
	_traits_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_traits_row)

	_fusions_row = HBoxContainer.new()
	_fusions_row.position = Vector2(238, 609)
	_fusions_row.size = Vector2(114, 24)
	_fusions_row.alignment = BoxContainer.ALIGNMENT_END
	_fusions_row.add_theme_constant_override("separation", 3)
	_fusions_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fusions_row)

	# 5. Wave 1 quick control hint (stone 9-slice, fades out cleanly)
	_hint_panel = PanelContainer.new()
	_hint_panel.position = Vector2(8, 556)
	_hint_panel.size = Vector2(344, 38)
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_panel_style(_hint_panel, "stone", 8, 6)
	_root.add_child(_hint_panel)

	var hint_lbl := Label.new()
	hint_lbl.text = "Drag: 360° Dash  |  Tap Mid-Dash / Space: Brake & Fire"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(hint_lbl, 11, Color(0.95, 0.88, 0.76))
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(hint_lbl)

	# 5.5 Sleek Floor Modifier Toast Banner (auto-hidden when Boss HP bar is active)
	_floor_toast_panel = PanelContainer.new()
	_floor_toast_panel.position = Vector2(28, 46)
	_floor_toast_panel.size = Vector2(304, 34)
	_floor_toast_panel.visible = false
	_floor_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_panel_style(_floor_toast_panel, "stone", 8, 5)
	_root.add_child(_floor_toast_panel)

	var toast_vbox := VBoxContainer.new()
	toast_vbox.add_theme_constant_override("separation", 1)
	toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_toast_panel.add_child(toast_vbox)

	_floor_toast_title = Label.new()
	_floor_toast_title.text = "CLASSIC CRYPT • CRYPT SKIRMISH"
	_floor_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(_floor_toast_title, 8, Color(0.95, 0.90, 0.80), true)
	_floor_toast_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_child(_floor_toast_title)

	_floor_toast_event = Label.new()
	_floor_toast_event.text = ""
	_floor_toast_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_toast_event.visible = false
	UITheme.apply_pixel_label(_floor_toast_event, 8, Color(1.0, 0.36, 0.42), true)
	_floor_toast_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_child(_floor_toast_event)

	# 6. Stone 9-Slice Pause Modal
	_pause_modal = ColorRect.new()
	_pause_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.color = Color(0.03, 0.025, 0.04, 0.76)
	_pause_modal.visible = false
	_pause_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_pause_modal)

	var p_card := PanelContainer.new()
	p_card.position = Vector2(56, 212)
	p_card.size = Vector2(248, 212)
	UITheme.apply_panel_style(p_card, "stone", 14, 12)
	_pause_modal.add_child(p_card)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 10)
	p_card.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "Dungeon Paused"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(p_title, 26, Color(0.98, 0.82, 0.36))
	p_vbox.add_child(p_title)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME"
	resume_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.apply_button_style(resume_btn, "ember", Color(1.0, 0.96, 0.88), 11)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		pause_toggled.emit()
	)
	p_vbox.add_child(resume_btn)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART RUN"
	restart_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_button_style(restart_btn, "iron", Color(0.94, 0.91, 0.86), 10)
	restart_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_pause_menu_visible(false)
		restart_requested.emit()
	)
	p_vbox.add_child(restart_btn)

	var title_btn := Button.new()
	title_btn.text = "CHANGE HERO"
	title_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_button_style(title_btn, "iron", Color(0.98, 0.78, 0.76), 10)
	title_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_pause_menu_visible(false)
		return_to_title_requested.emit()
	)
	p_vbox.add_child(title_btn)


func _connect_signals() -> void:
	if not RunManager.xp_changed.is_connected(_on_xp_changed):
		RunManager.xp_changed.connect(_on_xp_changed)
	if not RunManager.hp_changed.is_connected(_on_hp_changed):
		RunManager.hp_changed.connect(_on_hp_changed)
	if not RunManager.wave_started.is_connected(_on_wave_started):
		RunManager.wave_started.connect(_on_wave_started)
	if not RunManager.relic_shards_changed.is_connected(_on_relic_shards_changed):
		RunManager.relic_shards_changed.connect(_on_relic_shards_changed)
	if not RunManager.traits_changed.is_connected(_on_traits_changed):
		RunManager.traits_changed.connect(_on_traits_changed)
	if not RunManager.boss_hp_changed.is_connected(_on_boss_hp_changed):
		RunManager.boss_hp_changed.connect(_on_boss_hp_changed)
	if RunManager.has_signal("floor_modifiers_changed") and not RunManager.floor_modifiers_changed.is_connected(_on_floor_modifiers_changed):
		RunManager.floor_modifiers_changed.connect(_on_floor_modifiers_changed)


func _process(delta: float) -> void:
	if _hearts_widget != null and _hearts_widget.god_mode != RunManager.god_mode:
		_hearts_widget.god_mode = RunManager.god_mode
		_hearts_widget.queue_redraw()

	if _hint_active and not get_tree().paused:
		_hint_timer -= delta
		if _hint_timer <= 1.5 and _hint_timer > 0.0:
			_hint_panel.modulate.a = clampf(_hint_timer / 1.5, 0.0, 1.0)
		elif _hint_timer <= 0.0:
			_hint_active = false
			_hint_panel.visible = false


func set_hud_visible(v: bool) -> void:
	visible = v


func set_pause_menu_visible(v: bool) -> void:
	if _pause_modal != null:
		_pause_modal.visible = v


func show_control_hint(duration: float = 8.5) -> void:
	_hint_timer = duration
	_hint_active = true
	if _hint_panel != null:
		_hint_panel.visible = true
		_hint_panel.modulate.a = 1.0


func dismiss_control_hint() -> void:
	if _hint_active:
		_hint_timer = minf(_hint_timer, 1.2)


func refresh_all() -> void:
	_on_traits_changed()
	_boss_container.visible = false
	_boss_visible_target = false
	if _floor_toast_panel != null:
		_floor_toast_panel.visible = false
	_xp_fill.size.x = VIEWPORT_W * clampf(RunManager.current_xp / maxf(RunManager.xp_needed, 1.0), 0.0, 1.0)
	_shards_label.text = str(RunManager.run_shards)
	_level_label.text = "LV.%d" % RunManager.level
	_current_hp = RunManager.current_hp
	_max_hp = RunManager.max_hp
	_hearts_widget.god_mode = RunManager.god_mode
	_hearts_widget.set_hp(_current_hp, _max_hp, false)


func _on_xp_changed(current_xp: float, xp_needed: float, level: int) -> void:
	var target_ratio := clampf(current_xp / maxf(xp_needed, 1.0), 0.0, 1.0)
	_xp_ratio = target_ratio
	_level_label.text = "LV.%d" % level
	if _xp_tween != null and _xp_tween.is_valid():
		_xp_tween.kill()
	_xp_tween = create_tween()
	_xp_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_xp_tween.tween_property(_xp_fill, "size:x", VIEWPORT_W * target_ratio, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_hp_changed(current_hp: int, max_hp: int) -> void:
	var hurt := current_hp < _current_hp and not (max_hp < _max_hp and current_hp == max_hp)
	_current_hp = current_hp
	_max_hp = max_hp
	_hearts_widget.god_mode = RunManager.god_mode
	_hearts_widget.set_hp(current_hp, max_hp, hurt)


func _on_wave_started(wave: int, _total_waves: int, _is_endless: bool) -> void:
	if wave % 10 == 0:
		_wave_label.text = "BOSS F%d" % wave
		UITheme.apply_pixel_label(_wave_label, 10, Color(0.98, 0.34, 0.26), true)
		_wave_icon.set_mode("skull")
	elif wave % 5 == 0:
		_wave_label.text = "CRYPT F%d" % wave
		UITheme.apply_pixel_label(_wave_label, 10, Color(0.98, 0.78, 0.28), true)
		_wave_icon.set_mode("crown")
	else:
		_wave_label.text = "FLOOR %d" % wave
		UITheme.apply_pixel_label(_wave_label, 10, Color(0.94, 0.90, 0.84), true)
		_wave_icon.set_mode("normal")

	if wave == 1:
		show_control_hint(9.0)


func _on_relic_shards_changed(run_shards: int) -> void:
	_shards_label.text = str(run_shards)


func _on_boss_hp_changed(boss_name: String, current_hp: float, max_hp: float, active: bool) -> void:
	if not active:
		if _boss_visible_target:
			_boss_visible_target = false
			var tw := create_tween()
			tw.tween_property(_boss_container, "modulate:a", 0.0, 0.25)
			tw.tween_callback(func() -> void:
				if not _boss_visible_target:
					_boss_container.visible = false
			)
		return

	if not _boss_visible_target:
		_boss_visible_target = true
		if _floor_toast_panel != null:
			_floor_toast_panel.visible = false
		_boss_container.visible = true
		_boss_container.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_boss_container, "modulate:a", 1.0, 0.22)

	_boss_name_label.text = boss_name.to_upper()
	var clamped_hp := maxf(current_hp, 0.0)
	var ratio := clampf(clamped_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_boss_hp_fill.size.x = 308.0 * ratio
	_boss_hp_fill.color = Color(0.94, 0.22, 0.28) if ratio > 0.5 else Color(1.0, 0.46, 0.16)
	_boss_hp_text.text = "%d/%d" % [int(ceilf(clamped_hp)), int(ceilf(max_hp))]


func _on_floor_modifiers_changed(_wave: int, layout_name: String, theme_name: String, event_id: String, event_title: String) -> void:
	if _floor_toast_panel == null or _boss_visible_target:
		return
	_floor_toast_title.text = "%s • %s" % [layout_name.to_upper(), theme_name.to_upper()]
	if event_id != "" and event_title != "":
		_floor_toast_event.visible = true
		_floor_toast_event.text = "★ %s" % event_title.to_upper()
		var ev_col := Color(1.0, 0.84, 0.26) if event_id == "gilded_swarm" else Color(1.0, 0.34, 0.42)
		UITheme.apply_pixel_label(_floor_toast_event, 8, ev_col, true)
		_floor_toast_panel.size = Vector2(304, 38)
	else:
		_floor_toast_event.visible = false
		_floor_toast_panel.size = Vector2(304, 24)

	if _floor_toast_tween != null and _floor_toast_tween.is_valid():
		_floor_toast_tween.kill()
	_floor_toast_panel.visible = true
	_floor_toast_panel.modulate.a = 0.0
	_floor_toast_tween = create_tween()
	_floor_toast_tween.tween_property(_floor_toast_panel, "modulate:a", 1.0, 0.18)
	_floor_toast_tween.tween_interval(2.0)
	_floor_toast_tween.tween_property(_floor_toast_panel, "modulate:a", 0.0, 0.35)
	_floor_toast_tween.tween_callback(func() -> void:
		if _floor_toast_panel != null:
			_floor_toast_panel.visible = false
	)


func _on_traits_changed() -> void:
	if _traits_row == null or _fusions_row == null:
		return
	for c in _traits_row.get_children():
		c.queue_free()
	for c in _fusions_row.get_children():
		c.queue_free()

	# Equipped Active Runes (cyan border) & Tactical Passives (violet border) — up to 9 fit cleanly in 226px
	for rid in RunManager.equipped_runes.keys():
		var lv: int = int(RunManager.equipped_runes[rid])
		_traits_row.add_child(_make_badge(str(rid), lv, "rune"))

	for pid in RunManager.equipped_passives.keys():
		var lv: int = int(RunManager.equipped_passives[pid])
		_traits_row.add_child(_make_badge(str(pid), lv, "passive"))

	# Active Tier-1 Evolutions (gold border) & Tier-2 Apex Hybrids (crimson-gold border)
	for eid in RunManager.evolved_runes:
		_fusions_row.add_child(_make_badge(str(eid), 0, "evolution"))

	for aid in RunManager.apex_hybrids:
		_fusions_row.add_child(_make_badge(str(aid), 0, "apex"))


func _make_badge(icon_id: String, level: int, badge_kind: String) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(22, 22)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	match badge_kind:
		"apex":
			sb.bg_color = Color(0.24, 0.08, 0.14, 0.96)
			sb.border_color = Color(1.0, 0.36, 0.56, 1.0)
		"evolution":
			sb.bg_color = Color(0.18, 0.12, 0.06, 0.95)
			sb.border_color = Color(1.0, 0.82, 0.24, 1.0)
		"passive":
			sb.bg_color = Color(0.11, 0.08, 0.16, 0.94)
			sb.border_color = Color(0.72, 0.50, 0.98, 0.98)
		_:
			sb.bg_color = Color(0.08, 0.10, 0.13, 0.94)
			sb.border_color = Color(0.32, 0.88, 1.0, 0.98)
	panel.add_theme_stylebox_override("panel", sb)

	var tex := _load_icon_safe(icon_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.position = Vector2(2, 2)
		tr.size = Vector2(18, 18)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tr)
	else:
		var lbl := Label.new()
		lbl.text = icon_id.substr(0, 2).to_upper()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UITheme.apply_pixel_label(lbl, 8, Color(0.95, 0.91, 0.84), true)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)

	if (badge_kind == "rune" or badge_kind == "passive") and level > 0:
		var pip_col := Color(0.45, 0.94, 1.0) if badge_kind == "rune" else Color(0.82, 0.64, 1.0)
		for i in range(clampi(level, 1, 3)):
			var pip := ColorRect.new()
			pip.position = Vector2(3 + i * 6, 17)
			pip.size = Vector2(4, 3)
			pip.color = pip_col
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(pip)
	elif badge_kind == "evolution":
		var star := ColorRect.new()
		star.position = Vector2(16, 2)
		star.size = Vector2(4, 4)
		star.color = Color(1.0, 0.90, 0.34)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(star)
	elif badge_kind == "apex":
		var star_a := ColorRect.new()
		star_a.position = Vector2(16, 2)
		star_a.size = Vector2(4, 4)
		star_a.color = Color(1.0, 0.86, 0.30)
		star_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(star_a)
		var star_b := ColorRect.new()
		star_b.position = Vector2(2, 2)
		star_b.size = Vector2(4, 4)
		star_b.color = Color(1.0, 0.36, 0.56)
		star_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(star_b)

	return panel


func _load_icon_safe(icon_id: String) -> Texture2D:
	return SpriteLibrary.get_trait_icon(icon_id)
