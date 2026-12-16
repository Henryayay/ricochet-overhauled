class_name CombatHUD
extends CanvasLayer

## Sleek HD Combat HUD & Pause Modal for Ricochet Zero (360x640 logical portrait, layer = 10).
## - Minimal 3px top XP bar + 36px translucent header (Hearts/LV, Floor/Boss, Shards, Pause).
## - Permanent [F1] button removed for clean combat framing (F1 hotkey remains active).
## - Crimson translucent Boss HP bar + non-blocking floating Floor Modifier toast banner.
## - Pause Modal featuring an inline Loadout Glance, Settings button, Restart Run, and Return to Hub.

signal pause_toggled
signal settings_requested
signal debug_toggle_requested
signal restart_requested
signal return_to_title_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

const VIEWPORT_W := 360.0
const VIEWPORT_H := 640.0

var _root: Control
var _top_safe_bg: ColorRect
var _xp_bg: ColorRect
var _header: Panel
var _xp_fill: ColorRect
var _xp_tween: Tween = null

var _hearts_widget: HeartsBarWidget
var _wave_label: Label
var _wave_icon: WaveBadgeIcon
var _level_label: Label
var _shards_label: Label
var _pause_btn: Button

var _boss_container: PanelContainer
var _boss_name_label: Label
var _boss_hp_ghost_fill: ColorRect
var _boss_hp_fill: ColorRect
var _boss_hp_text: Label
var _boss_visible_target: bool = false
var _boss_ghost_hold: float = 0.0
var _boss_target_width: float = 308.0
var _boss_notch_a: ColorRect
var _boss_notch_b: ColorRect

var _boss_banner_panel: PanelContainer
var _boss_banner_title: Label
var _boss_banner_sub: Label
var _boss_banner_tween: Tween = null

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
var _pause_card: PanelContainer
var _pause_sub_lbl: Label
var _pause_loadout_flow: HFlowContainer
var _pause_empty_lbl: Label

var _current_hp: int = 5
var _max_hp: int = 5


class HeartsBarWidget extends Control:
	var current_hp: int = 5
	var max_hp: int = 5
	var god_mode: bool = false
	var flash_timer: float = 0.0
	var shake_timer: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(96, 15)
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
		var spacing: float = minf(13.0, 94.0 / float(maxi(max_hp, 1)))
		var start_x: float = 5.0 + shake_x
		var cy: float = 7.5
		for i in range(max_hp):
			var filled := i < current_hp
			var cx := start_x + float(i) * spacing
			_draw_heart(Vector2(cx, cy), filled, flash_timer > 0.0)

	func _draw_heart(c: Vector2, filled: bool, white_flash: bool) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0, 4.8),
			c + Vector2(-4.6, 0.2),
			c + Vector2(-4.6, -2.3),
			c + Vector2(-2.4, -4.3),
			c + Vector2(0, -2.0),
			c + Vector2(2.4, -4.3),
			c + Vector2(4.6, -2.3),
			c + Vector2(4.6, 0.2),
		])
		var fill_col: Color
		if white_flash:
			fill_col = Color.WHITE
		elif filled:
			fill_col = Color(1.0, 0.84, 0.30, 1.0) if god_mode else Color(0.95, 0.24, 0.32, 1.0)
		else:
			fill_col = Color(0.20, 0.19, 0.26, 0.85)
		draw_colored_polygon(pts, fill_col)
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		draw_polyline(loop, Color(0.04, 0.03, 0.06, 0.85), 1.1, true)
		if filled and not white_flash:
			draw_circle(c + Vector2(-1.8, -1.8), 1.1, Color(1.0, 0.90, 0.92, 0.85))


class WaveBadgeIcon extends Control:
	var mode: String = "normal" # "normal" | "crown" | "skull" | "abyss"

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
				draw_colored_polygon(pts, Color(1.0, 0.82, 0.26))
			"skull":
				draw_circle(Vector2(7, 6), 4.8, Color(0.98, 0.30, 0.36))
				draw_rect(Rect2(4.2, 9, 5.6, 3.2), Color(0.98, 0.30, 0.36))
				draw_circle(Vector2(5.2, 6.0), 1.1, Color(0.08, 0.06, 0.10))
				draw_circle(Vector2(8.8, 6.0), 1.1, Color(0.08, 0.06, 0.10))
			"abyss":
				var pts := PackedVector2Array([
					Vector2(7, 1), Vector2(13, 7), Vector2(7, 13), Vector2(1, 7),
				])
				draw_colored_polygon(pts, Color(0.72, 0.44, 1.0))
				draw_circle(Vector2(7, 7), 2.0, Color.WHITE)


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_connect_signals()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_for_viewport):
		vp.size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()
	call_deferred("_layout_for_viewport")
	refresh_all()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	# 0. Top Safe-Area Backdrop Extension (behind iOS status bar / Dynamic Island)
	_top_safe_bg = ColorRect.new()
	_top_safe_bg.position = Vector2(0, 0)
	_top_safe_bg.size = Vector2(VIEWPORT_W, 0)
	_top_safe_bg.color = UITheme.SURFACE_BAR
	_top_safe_bg.visible = false
	_top_safe_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_safe_bg)

	# 1. Slim 3px Full-Width Amber XP Bar with subtle track slot (y = 0..3)
	_xp_bg = ColorRect.new()
	_xp_bg.position = Vector2(0, 0)
	_xp_bg.size = Vector2(VIEWPORT_W, 3)
	_xp_bg.color = Color(0.11, 0.10, 0.16, 0.98)
	_xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.position = Vector2(0, 0)
	_xp_fill.size = Vector2(0, 3)
	_xp_fill.color = UITheme.GOLD_BRIGHT
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bg.add_child(_xp_fill)

	# 2. Sleek Translucent Top Header Strip (y = 3..39)
	_header = Panel.new()
	_header.position = Vector2(0, 3)
	_header.size = Vector2(VIEWPORT_W, 36)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_header, "bar_top", 0, 0, 0)
	_root.add_child(_header)

	# Left: HP Hearts + Level
	var left_box := VBoxContainer.new()
	left_box.position = Vector2(8, 3)
	left_box.size = Vector2(114, 30)
	left_box.add_theme_constant_override("separation", 1)
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(left_box)

	_hearts_widget = HeartsBarWidget.new()
	left_box.add_child(_hearts_widget)

	_level_label = Label.new()
	_level_label.text = "LV 1"
	UITheme.apply_ui_label(_level_label, 9, UITheme.CYAN, true)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_child(_level_label)

	# Center: Floor / Boss Badge
	var center_box := HBoxContainer.new()
	center_box.position = Vector2(124, 7)
	center_box.size = Vector2(112, 22)
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 4)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(center_box)

	_wave_icon = WaveBadgeIcon.new()
	_wave_icon.visible = false
	center_box.add_child(_wave_icon)

	_wave_label = Label.new()
	_wave_label.text = "FLOOR 1"
	UITheme.apply_arcade_sub_label(_wave_label, 14, UITheme.TEXT_PRIMARY)
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(_wave_label)

	# Right: Pixel Shard Icon + Count + Minimal Pause Button (permanent [F1] removed!)
	var right_box := HBoxContainer.new()
	right_box.position = Vector2(240, 6)
	right_box.size = Vector2(112, 24)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 5)
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(right_box)

	right_box.add_child(UITheme.make_currency_icon("shard", 13))

	_shards_label = Label.new()
	_shards_label.text = "0"
	UITheme.apply_ui_label(_shards_label, 11, UITheme.GOLD_BRIGHT, true)
	_shards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(_shards_label)

	_pause_btn = Button.new()
	_pause_btn.text = ""
	_pause_btn.custom_minimum_size = Vector2(28, 24)
	UITheme.apply_button_style(_pause_btn, "ghost", UITheme.TEXT_PRIMARY, 10, 5)
	_pause_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		pause_toggled.emit()
	)
	var p_bars := HBoxContainer.new()
	p_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_bars.alignment = BoxContainer.ALIGNMENT_CENTER
	p_bars.add_theme_constant_override("separation", 3)
	p_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for _b in range(2):
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(3, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.color = UITheme.TEXT_PRIMARY
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_bars.add_child(bar)
	_pause_btn.add_child(p_bars)
	right_box.add_child(_pause_btn)

	# 3. Compact Translucent Crimson Boss HP Bar (28px tall, sits in dedicated header lane above arena)
	_boss_container = PanelContainer.new()
	_boss_container.position = Vector2(16, 42)
	_boss_container.size = Vector2(328, 28)
	_boss_container.visible = false
	_boss_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_boss_container, "crimson", 8, 10, 4, UITheme.CRIMSON)
	_root.add_child(_boss_container)

	var boss_vbox := VBoxContainer.new()
	boss_vbox.add_theme_constant_override("separation", 3)
	boss_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_container.add_child(boss_vbox)

	var boss_top := HBoxContainer.new()
	boss_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(boss_top)

	_boss_name_label = Label.new()
	_boss_name_label.text = "THE RUNIC CRYSTAL WARDEN"
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_ui_label(_boss_name_label, 9, UITheme.GOLD_BRIGHT, true)
	_boss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_top.add_child(_boss_name_label)

	_boss_hp_text = Label.new()
	_boss_hp_text.text = "2600 / 2600"
	UITheme.apply_ui_label(_boss_hp_text, 9, Color(1.0, 0.80, 0.84), true)
	_boss_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_top.add_child(_boss_hp_text)

	var bar_track := Control.new()
	bar_track.custom_minimum_size = Vector2(308, 5)
	bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(bar_track)

	var bar_bg := ColorRect.new()
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.color = Color(0.12, 0.05, 0.08, 0.95)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(bar_bg)

	_boss_hp_ghost_fill = ColorRect.new()
	_boss_hp_ghost_fill.position = Vector2(0, 0)
	_boss_hp_ghost_fill.size = Vector2(308, 5)
	_boss_hp_ghost_fill.color = Color(1.0, 0.86, 0.34, 0.92)
	_boss_hp_ghost_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(_boss_hp_ghost_fill)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(0, 0)
	_boss_hp_fill.size = Vector2(308, 5)
	_boss_hp_fill.color = UITheme.CRIMSON
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(_boss_hp_fill)

	_boss_notch_a = ColorRect.new()
	_boss_notch_a.position = Vector2(169, -1)
	_boss_notch_a.size = Vector2(2, 7)
	_boss_notch_a.color = UITheme.GOLD_BRIGHT
	_boss_notch_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(_boss_notch_a)

	_boss_notch_b = ColorRect.new()
	_boss_notch_b.position = Vector2(86, -1)
	_boss_notch_b.size = Vector2(2, 7)
	_boss_notch_b.color = UITheme.GOLD_BRIGHT
	_boss_notch_b.visible = false
	_boss_notch_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_track.add_child(_boss_notch_b)

	# 3b. Non-blocking FromSoftware-inspired Cinematic Boss Awakening / Phase Banner
	_boss_banner_panel = PanelContainer.new()
	_boss_banner_panel.position = Vector2(24, 74)
	_boss_banner_panel.size = Vector2(312, 36)
	_boss_banner_panel.visible = false
	_boss_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_boss_banner_panel, "elevated", 6, 10, 4, UITheme.GOLD)
	_root.add_child(_boss_banner_panel)

	var banner_vb := VBoxContainer.new()
	banner_vb.add_theme_constant_override("separation", 1)
	banner_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner_panel.add_child(banner_vb)

	_boss_banner_title = Label.new()
	_boss_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_arcade_sub_label(_boss_banner_title, 11, UITheme.GOLD_BRIGHT)
	_boss_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_vb.add_child(_boss_banner_title)

	_boss_banner_sub = Label.new()
	_boss_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_boss_banner_sub, 8, UITheme.TEXT_SECONDARY, true)
	_boss_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_vb.add_child(_boss_banner_sub)

	# 4. Bottom Unobtrusive Equipped Badges Strip (tucked cleanly along bottom margin)
	_traits_row = HBoxContainer.new()
	_traits_row.position = Vector2(8, 613)
	_traits_row.size = Vector2(228, 22)
	_traits_row.add_theme_constant_override("separation", 4)
	_traits_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_traits_row)

	_fusions_row = HBoxContainer.new()
	_fusions_row.position = Vector2(240, 613)
	_fusions_row.size = Vector2(112, 22)
	_fusions_row.alignment = BoxContainer.ALIGNMENT_END
	_fusions_row.add_theme_constant_override("separation", 4)
	_fusions_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fusions_row)

	# 5. Slim Wave 1 Control Hint Pill (fades cleanly on first brake/fire)
	_hint_panel = PanelContainer.new()
	_hint_panel.position = Vector2(24, 558)
	_hint_panel.size = Vector2(312, 28)
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_hint_panel, "pill", 999, 12, 4)
	_root.add_child(_hint_panel)

	var hint_lbl := Label.new()
	hint_lbl.text = "Drag: Dash  •  Tap / Space: Brake & Fire"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(hint_lbl, 10, UITheme.TEXT_PRIMARY, false)
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(hint_lbl)

	# 6. Non-Blocking Floor Modifier Toast Pill (hidden when Boss bar active)
	_floor_toast_panel = PanelContainer.new()
	_floor_toast_panel.position = Vector2(34, 48)
	_floor_toast_panel.size = Vector2(292, 32)
	_floor_toast_panel.visible = false
	_floor_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_surface_style(_floor_toast_panel, "elevated", 12, 12, 5, UITheme.GOLD)
	_root.add_child(_floor_toast_panel)

	var toast_vbox := VBoxContainer.new()
	toast_vbox.add_theme_constant_override("separation", 1)
	toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_toast_panel.add_child(toast_vbox)

	_floor_toast_title = Label.new()
	_floor_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_ui_label(_floor_toast_title, 10, UITheme.TEXT_PRIMARY, true)
	_floor_toast_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_child(_floor_toast_title)

	_floor_toast_event = Label.new()
	_floor_toast_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_toast_event.visible = false
	UITheme.apply_ui_label(_floor_toast_event, 9, UITheme.GOLD_BRIGHT, true)
	_floor_toast_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_child(_floor_toast_event)

	# 7. Redesigned Pause Modal with Loadout Glance & Settings
	_build_pause_modal()


func _build_pause_modal() -> void:
	_pause_modal = ColorRect.new()
	_pause_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.color = UITheme.BG_BACKDROP
	_pause_modal.visible = false
	_pause_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_pause_modal)

	_pause_card = PanelContainer.new()
	_pause_card.position = Vector2(32, 146)
	_pause_card.size = Vector2(296, 348)
	UITheme.apply_forged_panel(_pause_card, "gold", 18, 16)
	_pause_modal.add_child(_pause_card)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 10)
	_pause_card.add_child(p_vbox)

	var hdr_vbox := VBoxContainer.new()
	hdr_vbox.add_theme_constant_override("separation", 2)
	p_vbox.add_child(hdr_vbox)

	var p_title := Label.new()
	p_title.text = "PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(p_title, 24, UITheme.GOLD_BRIGHT)
	hdr_vbox.add_child(p_title)

	_pause_sub_lbl = Label.new()
	_pause_sub_lbl.text = "Floor 1  •  Vael"
	_pause_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(_pause_sub_lbl, 11, UITheme.TEXT_MUTED)
	hdr_vbox.add_child(_pause_sub_lbl)

	# Compact Loadout Glance Strip
	var loadout_box := PanelContainer.new()
	UITheme.apply_surface_style(loadout_box, "subtle", 10, 10, 8)
	p_vbox.add_child(loadout_box)

	var lv_vbox := VBoxContainer.new()
	lv_vbox.add_theme_constant_override("separation", 6)
	loadout_box.add_child(lv_vbox)

	var lv_hdr := Label.new()
	lv_hdr.text = "CURRENT BUILD"
	UITheme.apply_ui_label(lv_hdr, 9, UITheme.TEXT_MUTED, true)
	lv_vbox.add_child(lv_hdr)

	_pause_loadout_flow = HFlowContainer.new()
	_pause_loadout_flow.add_theme_constant_override("h_separation", 5)
	_pause_loadout_flow.add_theme_constant_override("v_separation", 5)
	lv_vbox.add_child(_pause_loadout_flow)

	_pause_empty_lbl = Label.new()
	_pause_empty_lbl.text = "No upgrades equipped yet."
	UITheme.apply_body_label(_pause_empty_lbl, 10, UITheme.TEXT_MUTED)
	lv_vbox.add_child(_pause_empty_lbl)

	# Action Buttons
	var resume_btn := Button.new()
	resume_btn.text = "RESUME"
	resume_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.apply_button_style(resume_btn, "ember", Color(1.0, 0.97, 0.92), 12, 8)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		pause_toggled.emit()
	)
	p_vbox.add_child(resume_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS"
	settings_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.apply_button_style(settings_btn, "iron", UITheme.TEXT_PRIMARY, 11, 8)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		settings_requested.emit()
	)
	p_vbox.add_child(settings_btn)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART RUN"
	restart_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.apply_button_style(restart_btn, "iron", UITheme.TEXT_PRIMARY, 11, 8)
	restart_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_pause_menu_visible(false)
		restart_requested.emit()
	)
	p_vbox.add_child(restart_btn)

	var hub_btn := Button.new()
	hub_btn.text = "RETURN TO HUB"
	hub_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_button_style(hub_btn, "ghost", Color(0.96, 0.62, 0.64), 11, 8)
	hub_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_pause_menu_visible(false)
		return_to_title_requested.emit()
	)
	p_vbox.add_child(hub_btn)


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
	if RunManager.has_signal("boss_banner_requested") and not RunManager.boss_banner_requested.is_connected(_on_boss_banner_requested):
		RunManager.boss_banner_requested.connect(_on_boss_banner_requested)
	if RunManager.has_signal("floor_modifiers_changed") and not RunManager.floor_modifiers_changed.is_connected(_on_floor_modifiers_changed):
		RunManager.floor_modifiers_changed.connect(_on_floor_modifiers_changed)


func _process(delta: float) -> void:
	if _hearts_widget != null and _hearts_widget.god_mode != RunManager.god_mode:
		_hearts_widget.god_mode = RunManager.god_mode
		_hearts_widget.queue_redraw()

	if _boss_hp_ghost_fill != null and _boss_container != null and _boss_container.visible:
		if _boss_ghost_hold > 0.0:
			_boss_ghost_hold = maxf(0.0, _boss_ghost_hold - delta)
		elif _boss_hp_ghost_fill.size.x > _boss_target_width:
			_boss_hp_ghost_fill.size.x = maxf(_boss_target_width, _boss_hp_ghost_fill.size.x - 185.0 * delta)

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
	if _pause_modal == null:
		return
	var was_vis := _pause_modal.visible
	_pause_modal.visible = v
	if v:
		_refresh_pause_loadout()
		if not was_vis:
			UITheme.animate_modal_in(_pause_card, _pause_modal, 0.14)


func _refresh_pause_loadout() -> void:
	var hero := DataRegistry.get_hero(RunManager.current_hero_id)
	var hname := hero.display_name if hero != null else RunManager.current_hero_id.capitalize()
	if _pause_sub_lbl != null:
		_pause_sub_lbl.text = "Floor %d  •  %s  •  LV %d" % [RunManager.current_wave, hname, RunManager.level]

	if _pause_loadout_flow == null:
		return
	for c in _pause_loadout_flow.get_children():
		c.queue_free()

	var count := 0
	for aid in RunManager.apex_hybrids:
		_pause_loadout_flow.add_child(UITheme.make_icon_badge(str(aid), 0, "apex", 28))
		count += 1
	for eid in RunManager.evolved_runes:
		_pause_loadout_flow.add_child(UITheme.make_icon_badge(str(eid), 0, "evolution", 28))
		count += 1
	for rid in RunManager.equipped_runes.keys():
		_pause_loadout_flow.add_child(UITheme.make_icon_badge(str(rid), int(RunManager.equipped_runes[rid]), "rune", 28))
		count += 1
	for pid in RunManager.equipped_passives.keys():
		_pause_loadout_flow.add_child(UITheme.make_icon_badge(str(pid), int(RunManager.equipped_passives[pid]), "passive", 28))
		count += 1

	_pause_loadout_flow.visible = count > 0
	if _pause_empty_lbl != null:
		_pause_empty_lbl.visible = count == 0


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
	_level_label.text = "LV %d" % RunManager.level
	_current_hp = RunManager.current_hp
	_max_hp = RunManager.max_hp
	_hearts_widget.god_mode = RunManager.god_mode
	_hearts_widget.set_hp(_current_hp, _max_hp, false)


func _on_xp_changed(current_xp: float, xp_needed: float, level: int) -> void:
	var target_ratio := clampf(current_xp / maxf(xp_needed, 1.0), 0.0, 1.0)
	_level_label.text = "LV %d" % level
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
		UITheme.apply_arcade_sub_label(_wave_label, 14, UITheme.CRIMSON)
		_wave_icon.set_mode("skull")
	elif wave % 5 == 0:
		_wave_label.text = "CRYPT F%d" % wave
		UITheme.apply_arcade_sub_label(_wave_label, 14, UITheme.GOLD_BRIGHT)
		_wave_icon.set_mode("crown")
	else:
		_wave_label.text = "FLOOR %d" % wave
		UITheme.apply_arcade_sub_label(_wave_label, 14, UITheme.TEXT_PRIMARY)
		_wave_icon.set_mode("normal")

	if wave == 1:
		show_control_hint(9.0)


func _on_relic_shards_changed(run_shards: int) -> void:
	_shards_label.text = str(run_shards)


func _on_boss_hp_changed(boss_name: String, current_hp: float, max_hp: float, active: bool) -> void:
	if not active:
		if _boss_banner_panel != null:
			_boss_banner_panel.visible = false
		if _boss_visible_target:
			_boss_visible_target = false
			var tw := create_tween()
			tw.tween_property(_boss_container, "modulate:a", 0.0, 0.22)
			tw.tween_callback(func() -> void:
				if not _boss_visible_target:
					_boss_container.visible = false
			)
		return

	var is_fresh_open := not _boss_visible_target
	if is_fresh_open:
		_boss_visible_target = true
		if _floor_toast_panel != null:
			_floor_toast_panel.visible = false
		_boss_container.visible = true
		_boss_container.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_boss_container, "modulate:a", 1.0, 0.20)

	var upper_name := boss_name.to_upper()
	_boss_name_label.text = upper_name
	var is_warden := upper_name.contains("WARDEN")
	if _boss_notch_a != null and _boss_notch_b != null:
		if is_warden:
			_boss_notch_a.position.x = roundf(308.0 * 0.62) - 1.0
			_boss_notch_b.position.x = roundf(308.0 * 0.28) - 1.0
			_boss_notch_b.visible = true
		else:
			_boss_notch_a.position.x = roundf(308.0 * 0.55) - 1.0
			_boss_notch_b.visible = false

	var clamped_hp := maxf(current_hp, 0.0)
	var ratio := clampf(clamped_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var new_w := 308.0 * ratio
	if is_fresh_open or (_boss_hp_ghost_fill != null and new_w > _boss_hp_ghost_fill.size.x):
		if _boss_hp_ghost_fill != null:
			_boss_hp_ghost_fill.size.x = new_w
		_boss_ghost_hold = 0.0
	elif _boss_hp_ghost_fill != null and new_w < _boss_target_width - 1.5:
		_boss_ghost_hold = 0.24
	_boss_target_width = new_w
	_boss_hp_fill.size.x = new_w
	if is_warden and ratio <= 0.28:
		_boss_hp_fill.color = UITheme.VIOLET
	elif ratio <= (0.62 if is_warden else 0.55):
		_boss_hp_fill.color = UITheme.EMBER_BRIGHT
	else:
		_boss_hp_fill.color = UITheme.CRIMSON
	_boss_hp_text.text = "%d / %d" % [int(ceilf(clamped_hp)), int(ceilf(max_hp))]


func _on_boss_banner_requested(title: String, subtitle: String, accent_color: Color) -> void:
	if _boss_banner_panel == null:
		return
	UITheme.apply_surface_style(_boss_banner_panel, "elevated", 6, 10, 4, accent_color)
	_boss_banner_title.text = title.to_upper()
	UITheme.apply_arcade_sub_label(_boss_banner_title, 11, accent_color)
	_boss_banner_sub.text = subtitle
	_boss_banner_sub.visible = subtitle != ""

	if _boss_banner_tween != null and _boss_banner_tween.is_valid():
		_boss_banner_tween.kill()
	_boss_banner_panel.visible = true
	_boss_banner_panel.modulate.a = 0.0
	_boss_banner_tween = create_tween()
	_boss_banner_tween.tween_property(_boss_banner_panel, "modulate:a", 1.0, 0.18)
	_boss_banner_tween.tween_interval(1.35)
	_boss_banner_tween.tween_property(_boss_banner_panel, "modulate:a", 0.0, 0.32)
	_boss_banner_tween.tween_callback(func() -> void:
		if _boss_banner_panel != null:
			_boss_banner_panel.visible = false
	)


func _layout_for_viewport() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_h := maxf(vp.get_visible_rect().size.y, VIEWPORT_H)
	var insets := UITheme.get_safe_insets(vp)
	var top_in := insets.x
	var bot_in := insets.y

	if _top_safe_bg != null:
		_top_safe_bg.visible = top_in > 0.5
		_top_safe_bg.size = Vector2(VIEWPORT_W, top_in)
	if _xp_bg != null:
		_xp_bg.position = Vector2(0.0, top_in)
	if _header != null:
		_header.position = Vector2(0.0, top_in + 3.0)
	if _boss_container != null:
		_boss_container.position = Vector2(16.0, top_in + 42.0)
	if _boss_banner_panel != null:
		_boss_banner_panel.position = Vector2(24.0, top_in + 74.0)
	if _floor_toast_panel != null:
		_floor_toast_panel.position = Vector2(34.0, top_in + 42.0)
	if _traits_row != null:
		_traits_row.position = Vector2(8.0, vp_h - bot_in - 27.0)
	if _fusions_row != null:
		_fusions_row.position = Vector2(240.0, vp_h - bot_in - 27.0)
	if _hint_panel != null:
		_hint_panel.position = Vector2(24.0, vp_h - bot_in - 82.0)
	if _pause_card != null:
		_pause_card.position = Vector2(32.0, maxf(top_in + 20.0, (vp_h - _pause_card.size.y) * 0.5))


func _on_floor_modifiers_changed(_wave: int, layout_name: String, theme_name: String, event_id: String, event_title: String) -> void:
	if _floor_toast_panel == null or _boss_visible_target:
		return
	_floor_toast_title.text = "%s  •  %s" % [layout_name, theme_name]
	if event_id != "" and event_title != "":
		_floor_toast_event.visible = true
		_floor_toast_event.text = event_title if event_id == "z2_guide" else ("★ %s" % event_title.to_upper())
		var ev_col := UITheme.CYAN if event_id == "z2_guide" else (UITheme.GOLD_BRIGHT if (event_id == "gilded_swarm" or event_id == "jade_flock") else UITheme.CRIMSON)
		UITheme.apply_ui_label(_floor_toast_event, 9, ev_col, true)
		_floor_toast_panel.size = Vector2(292, 40)
	else:
		_floor_toast_event.visible = false
		_floor_toast_panel.size = Vector2(292, 26)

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

	for rid in RunManager.equipped_runes.keys():
		var lv: int = int(RunManager.equipped_runes[rid])
		_traits_row.add_child(UITheme.make_icon_badge(str(rid), lv, "rune", 22))

	for pid in RunManager.equipped_passives.keys():
		var lv: int = int(RunManager.equipped_passives[pid])
		_traits_row.add_child(UITheme.make_icon_badge(str(pid), lv, "passive", 22))

	for eid in RunManager.evolved_runes:
		_fusions_row.add_child(UITheme.make_icon_badge(str(eid), 0, "evolution", 22))

	for aid in RunManager.apex_hybrids:
		_fusions_row.add_child(UITheme.make_icon_badge(str(aid), 0, "apex", 22))
