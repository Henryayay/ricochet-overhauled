extends Node

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _failures: Array[String] = []
var _checks: int = 0


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		push_error("UI ASSERT FAILED: " + msg)


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var save_path := MetaManager.SAVE_PATH
	var set_path := MetaManager.SETTINGS_PATH
	var had_save := FileAccess.file_exists(save_path)
	var had_set := FileAccess.file_exists(set_path)
	var save_backup := _read_file_text(save_path) if had_save else ""
	var set_backup := _read_file_text(set_path) if had_set else ""

	# 1. Bold Pixel-Arcade & Angular UI Font verification
	for font_res in [
		UITheme.get_arcade_logo_font(),
		UITheme.get_display_font(),
		UITheme.get_arcade_sub_font(),
		UITheme.get_ui_bold_font(),
		UITheme.get_ui_semibold_font(),
		UITheme.get_body_font(),
	]:
		var base_ff: FontFile = null
		if font_res is FontFile:
			base_ff = font_res as FontFile
		elif font_res is FontVariation and (font_res as FontVariation).base_font is FontFile:
			base_ff = (font_res as FontVariation).base_font as FontFile
		_assert(base_ff != null, "Expected HD FontFile (or FontVariation wrapping FontFile) to load")
		if base_ff != null:
			_assert(base_ff.antialiasing == TextServer.FONT_ANTIALIASING_GRAY, "HD font must use gray antialiasing")

	_assert(UITheme.get_currency_tex("shard").get_size() == Vector2(12, 12), "Pixel shard currency icon must be 12x12")
	_assert(UITheme.get_currency_tex("bp").get_size() == Vector2(12, 12), "Pixel blueprint currency icon must be 12x12")
	_assert(str(MetaManager.get_building_def("apothecary").get("name", "")) == "Alchemist", "ALCH card must match Alchemist display name")

	# 2. Concise copy helpers verification
	var hero_sum := DataRegistry.get_hero_summary("kip")
	_assert(str(hero_sum.get("subtitle", "")) != "" and (hero_sum.get("chips", []) as Array).size() == 3, "Hero summary must expose subtitle & 3 chips")
	var trait_sum := DataRegistry.get_trait_concise("crimson_fang", 1)
	_assert(str(trait_sum.get("how", "")) != "" and str(trait_sum.get("highlight", "")) != "", "Trait concise helper must return how + highlight")
	_assert(DataRegistry.get_fusion_concise("hemo_pyre") != "", "Fusion concise helper must return text")

	# 3. Boot Main Scene cleanly
	var main_packed: PackedScene = load("res://src/main.tscn")
	_assert(main_packed != null, "Failed to load res://src/main.tscn")
	var main_inst := main_packed.instantiate()
	add_child(main_inst)
	await get_tree().process_frame
	await get_tree().process_frame

	var title_ov: TitleOverlay = main_inst.get_node("TitleOverlay")
	var hub_ov: HubOverlay = main_inst.get_node("HubOverlay")
	var set_ov: SettingsOverlay = main_inst.get_node("SettingsOverlay")
	var hud: CombatHUD = main_inst.get_node("CombatHUD")
	var draft: DraftOverlay = main_inst.get_node("DraftOverlay")
	var summary: RunSummaryOverlay = main_inst.get_node("RunSummaryOverlay")

	_assert(title_ov.visible and not hub_ov.visible and not hud.visible, "Game must boot onto Front Page")
	_assert(get_tree().paused, "Game tree must be paused on Front Page")

	# 4. Front Page -> Connected Tabbed Hub
	title_ov.play_requested.emit()
	await get_tree().process_frame
	_assert(not title_ov.visible and hub_ov.visible and hub_ov.get_active_tab() == 0, "Play transitions to Hub Heroes tab")

	# 5. Full-Bleed Sanctuary & Pre-Purchase Preview
	MetaManager.reset_all_progress()
	MetaManager.relic_shards = 200
	hub_ov.switch_tab(1, false)
	await get_tree().process_frame
	var sanct: SanctuaryOverlay = hub_ov.sanctuary_view
	_assert(sanct != null, "HubOverlay must embed SanctuaryOverlay")
	var vp_sz := sanct.get_viewport_rect_size()
	_assert(vp_sz.x >= 340.0 and vp_sz.y >= 480.0, "Sanctuary viewport should be full-bleed (>=340x480), got %s" % str(vp_sz))

	sanct.open_build_drawer()
	await get_tree().create_timer(0.24, true).timeout
	sanct.select_preview_building("apothecary")
	_assert(sanct._build_drawer.visible and sanct._build_drawer.position.y >= 260.0 and sanct._build_drawer.position.y <= 360.0, "Build Preview Drawer must slide cleanly into bottom view (y=%s, h=%s)" % [str(sanct._build_drawer.position.y), str(sanct._build_drawer.size.y)])
	_assert(sanct._build_drawer.get_combined_minimum_size().x <= 362.0, "Build Preview Drawer must never overflow 360px viewport width (min_x=%.1f)" % sanct._build_drawer.get_combined_minimum_size().x)
	_assert(not hub_ov._sanctuary_dot.visible, "Sanctuary notification dot must hide while already on Sanctuary tab")
	_assert(MetaManager.relic_shards == 200, "Selecting a trade in Build Drawer must preview ONLY without deducting Shards")
	_assert(sanct.get_preview_building_id() == "apothecary", "Preview selection should track apothecary")
	_assert(sanct.confirm_build_selected(), "Confirming build must place the previewed building")
	_assert(MetaManager.relic_shards < 200 and MetaManager.get_town_building_count() == 1, "Confirming build must deduct shards and add 1 building")

	# 5b. 2-Finger Multi-Touch Pinch-to-Zoom & Physical Zone 2 Portal verification
	sanct.close_drawers()
	await get_tree().process_frame
	var zoom_before: float = sanct._town_world.get_zoom_value()
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(140.0, 260.0)
	sanct._on_viewport_gui_input(t0)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(220.0, 260.0)
	sanct._on_viewport_gui_input(t1)
	var d1 := InputEventScreenDrag.new()
	d1.index = 1
	d1.position = Vector2(260.0, 260.0)
	sanct._on_viewport_gui_input(d1)
	var zoom_after_pinch_out: float = sanct._town_world.get_zoom_value()
	_assert(zoom_after_pinch_out > zoom_before + 0.05, "2-finger pinch spread must zoom in (before=%.3f, after=%.3f)" % [zoom_before, zoom_after_pinch_out])
	var d2 := InputEventScreenDrag.new()
	d2.index = 1
	d2.position = Vector2(180.0, 260.0)
	sanct._on_viewport_gui_input(d2)
	var zoom_after_pinch_in: float = sanct._town_world.get_zoom_value()
	_assert(zoom_after_pinch_in < zoom_after_pinch_out - 0.05, "2-finger pinch close must zoom out (before=%.3f, after=%.3f)" % [zoom_after_pinch_out, zoom_after_pinch_in])
	t0.pressed = false
	t1.pressed = false
	sanct._on_viewport_gui_input(t0)
	sanct._on_viewport_gui_input(t1)

	# 5c. Physical Zone 2 Portal Travel & Zone 2 Build Drawer selection
	MetaManager.debug_unlock_zone_2 = true
	MetaManager._refresh_zone_unlocks()
	_assert(sanct.trigger_zone_portal_travel(true), "Physical Zone Portal travel to Zone 2 must succeed when unlocked")
	_assert(MetaManager.active_zone_id == "zone_2", "Portal travel must switch active_zone_id to zone_2")
	sanct.open_build_drawer("pearl_alchemist")
	await get_tree().process_frame
	_assert(sanct.get_preview_building_id() == "pearl_alchemist", "Zone 2 Build Drawer must allow selecting Zone 2 buildings")
	sanct.close_drawers()
	MetaManager.debug_unlock_zone_2 = false
	MetaManager.switch_zone("zone_1")

	# 6. Codex Tab
	hub_ov.switch_tab(2, false)
	await get_tree().process_frame
	_assert(hub_ov.get_active_tab() == 2, "Hub switches cleanly to Codex tab")

	# 7. Settings Persistence & Reset Save Isolation
	MetaManager.set_sfx_volume(0.35)
	MetaManager.set_screen_shake_enabled(false)
	_assert(absf(AudioManager.get_sfx_volume() - 0.35) < 0.01, "AudioManager SFX volume synced")
	_assert(not VFXManager.screen_shake_enabled, "VFXManager screen shake flag synced")

	set_ov.open_settings()
	_assert(set_ov.is_open(), "SettingsOverlay opens cleanly")
	_assert(set_ov.close_if_open(), "SettingsOverlay closes via close_if_open()")

	MetaManager.reset_all_progress()
	_assert(MetaManager.relic_shards == 0 and MetaManager.get_town_building_count() == 0, "Reset save clears currencies and town")
	_assert(absf(MetaManager.sfx_volume - 0.35) < 0.01 and not MetaManager.screen_shake_enabled, "Reset save preserves user audio/shake settings")

	# 8. Start Run -> Clean CombatHUD (no permanent [F1] button)
	hub_ov.launch_requested.emit("kip")
	await get_tree().process_frame
	_assert(hud.visible and not hub_ov.visible and not get_tree().paused, "Launching run hides Hub, shows HUD, unpauses")
	_assert(not _has_button_with_text(hud, "[F1]"), "CombatHUD must not contain permanent [F1] button")

	# 8b. Boss HP Bar Clearance (must never overlap upper arena wall)
	RunManager.boss_hp_changed.emit("THE RUNIC CRYSTAL WARDEN", 2600.0, 2600.0, true)
	await get_tree().create_timer(0.30, true).timeout
	var boss_bot: float = hud._boss_container.position.y + hud._boss_container.size.y
	var cam: Camera2D = main_inst.get_node("Camera2D")
	var vp_h_cur: float = main_inst.get_viewport().get_visible_rect().size.y
	var arena_top_screen: float = (Sector1Dungeon.ARENA_RECT.position.y - cam.position.y) * cam.zoom.y + vp_h_cur * 0.5
	_assert(hud._boss_container.visible, "Boss HP bar becomes visible on boss_hp_changed")
	_assert(arena_top_screen >= boss_bot, "Arena top wall (screen y=%.1f) must sit below Boss HP bar bottom (%.1f)" % [arena_top_screen, boss_bot])
	RunManager.boss_hp_changed.emit("", 0.0, 1.0, false)
	await get_tree().create_timer(0.30, true).timeout

	# 9. Pause Modal with Loadout Glance + Settings access
	RunManager.add_or_upgrade_trait("crimson_fang")
	RunManager.add_or_upgrade_trait("deadeye_scope")
	hud.pause_toggled.emit()
	await get_tree().process_frame
	_assert(get_tree().paused and hud._pause_modal.visible, "Pause opens modal and pauses tree")
	_assert(hud._pause_loadout_flow.get_child_count() == 2, "Pause Loadout Glance must display 2 equipped badges")
	hud.settings_requested.emit()
	_assert(set_ov.is_open(), "Pause Settings button opens SettingsOverlay")
	set_ov.close_if_open()
	hud.pause_toggled.emit()
	await get_tree().process_frame
	_assert(not get_tree().paused, "Unpausing resumes run")

	# 10. Draft Overlay
	RunManager.level_up_requested.emit(2)
	await get_tree().process_frame
	_assert(draft.is_draft_open() and get_tree().paused, "Level-up opens DraftOverlay and pauses tree")
	draft.clear_queue()

	# 11. Run Summary -> Sanctuary Tab navigation
	RunManager.run_ended.emit(false, 4, 30, 0)
	await get_tree().process_frame
	_assert(summary.visible, "Run end displays redesigned RunSummaryOverlay")
	summary.forge_requested.emit()
	await get_tree().process_frame
	_assert(not summary.visible and hub_ov.visible and hub_ov.get_active_tab() == 1, "Summary Sanctuary CTA jumps to Hub Sanctuary tab")

	# Cleanup instantiated main scene before restoring saves
	main_inst.queue_free()
	await get_tree().process_frame

	# Restore user saves & settings cleanly
	_restore_file(save_path, had_save, save_backup)
	_restore_file(set_path, had_set, set_backup)
	MetaManager.load_data()
	MetaManager.load_settings()
	MetaManager.apply_settings()

	_assert(_checks >= 20, "Expected >=20 UI checks, ran %d" % _checks)
	if _failures.is_empty():
		print("ALL %d UI REDESIGN CHECKS PASSED" % _checks)
		get_tree().quit(0)
	else:
		printerr("UI CHECK FAILURES (%d / %d):" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		get_tree().quit(1)


func _has_button_with_text(node: Node, target_text: String) -> bool:
	if node is Button and (node as Button).text == target_text:
		return true
	for c in node.get_children():
		if _has_button_with_text(c, target_text):
			return true
	return false


func _read_file_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt := f.get_as_text()
	f.close()
	return txt


func _restore_file(path: String, existed: bool, content: String) -> void:
	if existed:
		var wf := FileAccess.open(path, FileAccess.WRITE)
		if wf != null:
			wf.store_string(content)
			wf.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
