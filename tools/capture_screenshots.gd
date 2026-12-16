extends Node

## Captures real rendered screenshots of every core screen in Ricochet Zero.
## Set SCREENSHOT_OUT_DIR env var to choose the output folder.
## Backs up and restores the player's save and settings automatically.

var _out_dir: String = ""


func _ready() -> void:
	_out_dir = OS.get_environment("SCREENSHOT_OUT_DIR")
	if _out_dir == "":
		_out_dir = ProjectSettings.globalize_path("res://tmp_screenshots")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_capture")


func _snap(filename: String, frames_wait: int = 4) -> void:
	for _i in range(frames_wait):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _out_dir.path_join(filename)
		var err := img.save_png(path)
		if err == OK:
			print("CAPTURED: %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
		else:
			printerr("FAILED SAVE %s: err=%d" % [path, err])


func _run_capture() -> void:
	var save_path := MetaManager.SAVE_PATH
	var set_path := MetaManager.SETTINGS_PATH
	var had_save := FileAccess.file_exists(save_path)
	var had_set := FileAccess.file_exists(set_path)
	var save_backup := _read_text(save_path) if had_save else ""
	var set_backup := _read_text(set_path) if had_set else ""

	# Prepare a rich test save so all screens show populated UI, buildings, and Zone 2
	MetaManager.reset_all_progress()
	MetaManager.relic_shards = 1500
	MetaManager.blueprints = 25
	MetaManager.best_wave = 12
	MetaManager.total_runs = 8
	MetaManager.debug_unlock_zone_2 = true
	MetaManager._refresh_zone_unlocks()

	# Populate Zone 1 Ironhaven with varied buildings T1-T5
	MetaManager.switch_zone("zone_1")
	MetaManager.town_buildings = {
		"8,8": {"type": "forge", "tier": 3},
		"11,8": {"type": "bakery", "tier": 2},
		"8,11": {"type": "church", "tier": 4},
		"11,11": {"type": "tavern", "tier": 3},
		"7,9": {"type": "apothecary", "tier": 5},
		"12,9": {"type": "market", "tier": 1},
	}
	MetaManager._sync_active_zone_to_dict()

	# Populate Zone 2 Yunshui Cloister with varied buildings T1-T5
	MetaManager.switch_zone("zone_2")
	MetaManager.town_buildings = {
		"8,8": {"type": "reef_mason", "tier": 3},
		"11,8": {"type": "kelp_bakery", "tier": 2},
		"8,11": {"type": "tide_shrine", "tier": 4},
		"11,11": {"type": "diver_tavern", "tier": 3},
		"7,9": {"type": "pearl_alchemist", "tier": 5},
		"12,9": {"type": "dredger_market", "tier": 1},
	}
	MetaManager._sync_active_zone_to_dict()
	MetaManager.switch_zone("zone_1")

	var main_packed: PackedScene = load("res://src/main.tscn")
	var main_inst := main_packed.instantiate()
	add_child(main_inst)
	await _snap("01_title.png", 6)

	var title_ov: TitleOverlay = main_inst.get_node("TitleOverlay")
	var hub_ov: HubOverlay = main_inst.get_node("HubOverlay")
	var set_ov: SettingsOverlay = main_inst.get_node("SettingsOverlay")
	var hud: CombatHUD = main_inst.get_node("CombatHUD")
	var draft: DraftOverlay = main_inst.get_node("DraftOverlay")

	# 2. Hub - Heroes Tab (Vael / Kip)
	title_ov.play_requested.emit()
	await _snap("02_hub_heroes_kip.png", 6)

	# 2b. Hub - Heroes Tab (Torin / Bramble)
	if hub_ov._hero_seg_btns.has("bramble"):
		(hub_ov._hero_seg_btns["bramble"] as Button).pressed.emit()
		await _snap("02b_hub_heroes_bramble.png", 5)

	# 3. Hub - Sanctuary Zone 1 (open view)
	hub_ov.switch_tab(1, false)
	await _snap("03_sanctuary_z1.png", 8)

	# 4. Hub - Sanctuary Zone 1 with Build Drawer open
	var sanct: SanctuaryOverlay = hub_ov.sanctuary_view
	sanct.open_build_drawer("apothecary")
	await get_tree().create_timer(0.28, true).timeout
	await _snap("04_sanctuary_z1_build.png", 4)

	# 5. Hub - Sanctuary Zone 1 with Inspector Drawer open
	sanct.open_inspector_drawer(Vector2i(8, 8))
	await get_tree().create_timer(0.28, true).timeout
	await _snap("05_sanctuary_z1_inspect.png", 4)
	sanct.close_drawers()
	await get_tree().create_timer(0.24, true).timeout

	# 6. Physical Zone Portal Journey Cinematic (mid-crossing!) & Sanctuary Zone 2
	sanct.trigger_zone_portal_travel(false)
	await get_tree().create_timer(1.15, true).timeout
	await _snap("05b_travel_cinematic.png", 3)
	await get_tree().create_timer(1.35, true).timeout
	await _snap("06_sanctuary_z2.png", 6)

	# 6b. Zone 2 Build Drawer open
	sanct.open_build_drawer("pearl_alchemist")
	await get_tree().create_timer(0.28, true).timeout
	await _snap("06b_sanctuary_z2_build.png", 4)
	sanct.close_drawers()
	await get_tree().create_timer(0.22, true).timeout

	# 7. Hub - Codex Tab
	hub_ov.switch_tab(2, false)
	await _snap("07_hub_codex.png", 6)

	# 8. Combat Sector 1 with enemies + Boss HP Bar
	MetaManager.set_selected_sector("sector_1")
	hub_ov.launch_requested.emit("kip")
	await get_tree().create_timer(0.5, true).timeout
	RunManager.boss_hp_changed.emit("THE RUNIC CRYSTAL WARDEN", 1850.0, 2600.0, true)
	await get_tree().create_timer(0.35, true).timeout
	await _snap("08_combat_s1.png", 5)

	# 9. Draft Overlay
	RunManager.add_or_upgrade_trait("crimson_fang")
	RunManager.add_or_upgrade_trait("deadeye_scope")
	RunManager.level_up_requested.emit(2)
	await get_tree().create_timer(0.35, true).timeout
	await _snap("09_draft.png", 5)
	draft.clear_queue()
	main_inst._sync_pause_state()

	# 10. Pause Modal
	hud.pause_toggled.emit()
	await _snap("10_pause.png", 5)

	# 11. Settings Modal
	set_ov.open_settings()
	await _snap("11_settings.png", 5)
	set_ov.close_if_open()
	hud.pause_toggled.emit()

	# 12. Combat Sector 2 with enemies
	MetaManager.set_selected_sector("sector_2")
	main_inst._start_new_run("bramble")
	await get_tree().create_timer(0.5, true).timeout
	await _snap("12_combat_s2.png", 5)

	main_inst.queue_free()
	await get_tree().process_frame

	_restore_text(save_path, had_save, save_backup)
	_restore_text(set_path, had_set, set_backup)
	MetaManager.load_data()
	MetaManager.load_settings()
	MetaManager.apply_settings()
	print("ALL_SCREENSHOTS_CAPTURED")
	get_tree().quit(0)


func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var s := f.get_as_text()
	f.close()
	return s


func _restore_text(path: String, existed: bool, content: String) -> void:
	if existed:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(content)
			f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
