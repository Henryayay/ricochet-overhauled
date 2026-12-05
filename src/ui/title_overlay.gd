class_name TitleOverlay
extends CanvasLayer

## Dark-Fantasy Crypt Start Screen (360x640 Portrait).
## Stylized RICOCHET ZERO gothic banner, Vael & Torin animated pixel-art selector cards,
## crisp 3-line Controls Card, Blood Forge button, and glowing ember DESCEND CTA.

signal launch_requested(hero_id: String)
signal forge_requested

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _selected_hero_id: String = "kip"
var _hero_buttons: Dictionary = {} # hero_id -> Button
var _hero_badges: Dictionary = {}  # hero_id -> Label
var _meta_lbl: Label
var _forge_btn: Button
var _launch_btn: Button
var _pulse_time: float = 0.0


func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_selected_hero_id = MetaManager.selected_hero_id
	if _selected_hero_id != "kip" and _selected_hero_id != "bramble":
		_selected_hero_id = "kip"
	_build_ui()
	_refresh_selection()


func show_title() -> void:
	_selected_hero_id = MetaManager.selected_hero_id
	if _selected_hero_id != "kip" and _selected_hero_id != "bramble":
		_selected_hero_id = "kip"
	_refresh_meta()
	_refresh_selection()
	visible = true


func hide_title() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible or _launch_btn == null:
		return
	_pulse_time += delta
	var s := 1.0 + sin(_pulse_time * 4.2) * 0.018
	_launch_btn.scale = Vector2(s, s)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.055, 0.048, 0.060, 0.95)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	# Stylized Title Banner (y = 8..96)
	var banner := PanelContainer.new()
	banner.position = Vector2(12, 8)
	banner.size = Vector2(336, 88)
	UITheme.apply_panel_style(banner, "gold", 10, 6)
	bg.add_child(banner)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 1)
	banner.add_child(b_vbox)

	var title := Label.new()
	title.text = "Ricochet Zero"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(title, 36, Color(0.98, 0.80, 0.36))
	b_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ENDLESS CRYPT RICOCHET ROGUELITE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(subtitle, 8, Color(0.90, 0.44, 0.24), false)
	b_vbox.add_child(subtitle)

	_meta_lbl = Label.new()
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_body_label(_meta_lbl, 11, Color(0.86, 0.82, 0.74))
	b_vbox.add_child(_meta_lbl)

	# Hero Selector Section label (y = 99..115)
	var pick_lbl := Label.new()
	pick_lbl.text = "CHOOSE YOUR DELVER"
	pick_lbl.position = Vector2(12, 99)
	pick_lbl.size = Vector2(336, 16)
	pick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(pick_lbl, 9, Color(0.84, 0.78, 0.70), true)
	bg.add_child(pick_lbl)

	# Hero Cards (y = 117..395 — taller so 11px PixelifySans bios fit with zero crowding)
	var heroes_row := HBoxContainer.new()
	heroes_row.position = Vector2(12, 117)
	heroes_row.size = Vector2(336, 278)
	heroes_row.add_theme_constant_override("separation", 10)
	bg.add_child(heroes_row)

	for hero_id in ["kip", "bramble"]:
		var hero_data := DataRegistry.get_hero(hero_id)
		heroes_row.add_child(_build_hero_card(hero_data))

	# Controls Card (y = 401..510)
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.position = Vector2(12, 401)
	ctrl_panel.size = Vector2(336, 109)
	UITheme.apply_panel_style(ctrl_panel, "stone", 10, 8)
	bg.add_child(ctrl_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 3)
	ctrl_panel.add_child(c_vbox)

	var c_hdr := Label.new()
	c_hdr.text = "COMBAT CONTROLS (360° AIM)"
	c_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(c_hdr, 8, Color(0.96, 0.74, 0.30), true)
	c_vbox.add_child(c_hdr)

	var lines := [
		"• Drag: Slow-Mo 360° Aim + Bank Preview -> Dash",
		"• Tap / RMB / Space: Stop & Fire (even standing!)",
		"• Wall Bounces charge up to 3x! Break shields or Crit!",
	]
	for ln in lines:
		var l := Label.new()
		l.text = ln
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_body_label(l, 11, Color(0.88, 0.84, 0.78))
		c_vbox.add_child(l)

	# Permanent Blood Forge Upgrade Shop button (y = 517..563)
	_forge_btn = Button.new()
	_forge_btn.position = Vector2(18, 517)
	_forge_btn.size = Vector2(324, 46)
	_forge_btn.text = "BLOOD FORGE • 0 SHARDS"
	UITheme.apply_button_style(_forge_btn, "iron", Color(0.86, 0.82, 0.76), 9)
	_forge_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		forge_requested.emit()
	)
	bg.add_child(_forge_btn)

	# Big DESCEND INTO THE CRYPT button (y = 570..626)
	_launch_btn = Button.new()
	_launch_btn.position = Vector2(18, 570)
	_launch_btn.size = Vector2(324, 56)
	_launch_btn.pivot_offset = Vector2(162, 28)
	_launch_btn.text = "DESCEND INTO THE CRYPT"
	UITheme.apply_button_style(_launch_btn, "ember", Color(1.0, 0.96, 0.86), 11)
	_launch_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		MetaManager.selected_hero_id = _selected_hero_id
		MetaManager.save_data()
		visible = false
		launch_requested.emit(_selected_hero_id)
	)
	bg.add_child(_launch_btn)
	_refresh_meta()


func _build_hero_card(hero: CharacterData) -> Control:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(162, 278)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	_hero_buttons[hero.id] = btn

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	# Selected status pill
	var sel_lbl := Label.new()
	sel_lbl.text = "[ SELECTED ]"
	sel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_pixel_label(sel_lbl, 8, Color(0.98, 0.78, 0.32), true)
	sel_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sel_lbl)
	_hero_badges[hero.id] = sel_lbl

	# Animated Pixel-Art Portrait Stage
	var stage := Panel.new()
	stage.custom_minimum_size = Vector2(62, 56)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var st_sb := StyleBoxFlat.new()
	st_sb.bg_color = Color(0.06, 0.055, 0.08, 0.96)
	st_sb.border_width_left = 2
	st_sb.border_width_right = 2
	st_sb.border_width_top = 2
	st_sb.border_width_bottom = 2
	st_sb.border_color = hero.accent_color
	stage.add_theme_stylebox_override("panel", st_sb)
	vbox.add_child(stage)

	var anim := AnimatedSprite2D.new()
	anim.position = Vector2(31, 30)
	anim.scale = Vector2(1.65, 1.65)
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := _load_hero_frames_safe(hero.id)
	if frames != null:
		anim.sprite_frames = frames
		if frames.has_animation("idle_focus"):
			anim.play("idle_focus")
	stage.add_child(anim)

	var name_lbl := Label.new()
	name_lbl.text = hero.display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_label(name_lbl, 24, hero.accent_color)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	var role_lbl := Label.new()
	role_lbl.text = hero.title
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(role_lbl, 11, Color(0.96, 0.88, 0.56))
	role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(role_lbl)

	var weap_lbl := Label.new()
	weap_lbl.text = hero.weapon_name
	weap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(weap_lbl, 11, Color(0.62, 0.94, 1.0))
	weap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(weap_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = hero.physics_tag
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(tag_lbl, 11, Color(1.0, 0.80, 0.42))
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tag_lbl)

	var bio_lbl := Label.new()
	bio_lbl.text = hero.bio
	bio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_body_label(bio_lbl, 11, Color(0.82, 0.86, 0.94))
	bio_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bio_lbl)

	btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_selected_hero_id = hero.id
		MetaManager.selected_hero_id = hero.id
		_refresh_selection()
	)
	return btn


func _refresh_selection() -> void:
	for hid in _hero_buttons.keys():
		var btn: Button = _hero_buttons[hid]
		var badge: Label = _hero_badges[hid]
		var selected := (str(hid) == _selected_hero_id)

		if selected:
			UITheme.apply_panel_button_style(btn, "gold", Color.WHITE, Color(1.12, 1.10, 1.06, 1.0))
		else:
			UITheme.apply_panel_button_style(btn, "stone", Color(0.86, 0.84, 0.88, 0.96), Color(1.08, 1.06, 1.08, 1.0))

		badge.text = "[ SELECTED ]" if selected else "TAP TO SELECT"
		UITheme.apply_pixel_label(badge, 8, Color(0.98, 0.78, 0.32) if selected else Color(0.60, 0.56, 0.54), selected)


func refresh_meta_display() -> void:
	_refresh_meta()


func _refresh_meta() -> void:
	if _meta_lbl != null:
		_meta_lbl.text = "Shards: %d  •  Best Depth: F%d  •  Runs: %d" % [
			MetaManager.relic_shards,
			MetaManager.best_wave,
			MetaManager.total_runs,
		]
	if _forge_btn != null:
		var affordable := false
		for def in MetaManager.get_upgrade_defs():
			var uid: String = str(def["id"])
			if MetaManager.get_upgrade_level(uid) < MetaManager.MAX_UPGRADE_LEVEL and MetaManager.relic_shards >= MetaManager.get_upgrade_cost(uid):
				affordable = true
				break
		_forge_btn.text = ("BLOOD FORGE • UPGRADE! (%d)" % MetaManager.relic_shards) if affordable else ("BLOOD FORGE • %d SHARDS" % MetaManager.relic_shards)
		if affordable:
			UITheme.apply_button_style(_forge_btn, "gold", Color(1.0, 0.96, 0.84), 9)
		else:
			UITheme.apply_button_style(_forge_btn, "iron", Color(0.84, 0.80, 0.74), 9)


func _make_teaser_chip(text: String, accent: Color) -> Control:
	var p := PanelContainer.new()
	UITheme.apply_panel_style(p, "stone", 6, 3)
	var l := Label.new()
	l.text = text
	UITheme.apply_pixel_label(l, 8, accent.lightened(0.2), false)
	p.add_child(l)
	return p


func _load_hero_frames_safe(hero_id: String) -> SpriteFrames:
	return SpriteLibrary.get_hero_frames(hero_id)
