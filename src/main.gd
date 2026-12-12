extends Node2D

## Root gameplay orchestrator for Ricochet Zero.
## Wires Camera2D, Sector1Dungeon, Entities, Player, WaveSpawner, TraitEngine,
## FocusVignetteLayer, Front Page (TitleOverlay), Connected Tabbed Hub (HubOverlay),
## SettingsOverlay, CombatHUD, DraftOverlay, and RunSummaryOverlay.

const PLAYER_START_POS := Vector2(180.0, 490.0)
const FOCUS_FADE_SPEED := 12.5 # ~80ms smooth fade-in / fade-out
const HUB_OVERLAY_SCRIPT := preload("res://src/ui/hub_overlay.gd")
const SETTINGS_OVERLAY_SCRIPT := preload("res://src/ui/settings_overlay.gd")
const SECTOR_2_ARENA_SCRIPT := preload("res://src/arenas/sector2_sunken_temple.gd")
const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

@onready var camera: Camera2D = $Camera2D
@onready var arena: Node2D = $Sector1Dungeon
var _sector1_arena: Node2D = null
var _sector2_arena: Node2D = null
var _active_sector_id: String = "sector_1"
@onready var entities: Node2D = $Entities
@onready var player: Node2D = $Player
@onready var wave_spawner: Node = $WaveSpawner
@onready var trait_engine: TraitEngine = $TraitEngine
@onready var focus_vignette_rect: ColorRect = $FocusVignetteLayer/FocusVignetteRect
@onready var combat_hud: CombatHUD = $CombatHUD
@onready var draft_overlay: DraftOverlay = $DraftOverlay
@onready var title_overlay: TitleOverlay = $TitleOverlay
@onready var run_summary_overlay: RunSummaryOverlay = $RunSummaryOverlay
@onready var debug_panel: PlaytestDebugPanel = $PlaytestDebugPanel

var _hub_overlay: HubOverlay = null
var _settings_overlay: SettingsOverlay = null

var _on_title: bool = true
var _on_hub: bool = false
var _is_paused_manual: bool = false
var _is_summary_open: bool = false
var _vignette_intensity: float = 0.0
var _last_ticks_usec: int = 0
var _boss_bar_active: bool = false
var _cam_frame_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ticks_usec = Time.get_ticks_usec()
	_sector1_arena = arena

	# Keep all gameplay nodes PAUSABLE so get_tree().paused truly freezes combat
	for gameplay_node in [arena, entities, player, wave_spawner, trait_engine]:
		if gameplay_node != null:
			gameplay_node.process_mode = Node.PROCESS_MODE_PAUSABLE

	# 1. Assign main Camera2D to VFXManager for directional trauma & shake
	if camera != null:
		camera.position = Vector2(180.0, 320.0)
		camera.enabled = true
		VFXManager.camera = camera

	# 2. Initialize Focus Vignette shader cleanly (hidden when inactive to skip fullscreen pass)
	if focus_vignette_rect != null:
		if focus_vignette_rect.material is ShaderMaterial:
			(focus_vignette_rect.material as ShaderMaterial).set_shader_parameter("intensity", 0.0)
		focus_vignette_rect.visible = false

	# 3. Wire WaveSpawner & TraitEngine
	if wave_spawner != null and wave_spawner.has_method("setup"):
		wave_spawner.setup(arena, entities, player)
	if trait_engine != null:
		trait_engine.setup(player, entities, arena)

	# 4. Wire Player -> HUD hint dismiss
	if player != null and player.has_signal("brake_fired"):
		if not player.is_connected("brake_fired", _on_player_brake_fired):
			player.connect("brake_fired", _on_player_brake_fired)

	# 5. Mount Connected Tabbed Hub (Layer 34) & Minimalist Settings Modal (Layer 38)
	_hub_overlay = HUB_OVERLAY_SCRIPT.new()
	_hub_overlay.name = "HubOverlay"
	add_child(_hub_overlay)
	_hub_overlay.launch_requested.connect(_start_new_run)
	_hub_overlay.back_to_title_requested.connect(_return_to_title)
	_hub_overlay.settings_requested.connect(_open_settings)
	_hub_overlay.sanctuary_updated.connect(_on_sanctuary_updated)

	_settings_overlay = SETTINGS_OVERLAY_SCRIPT.new()
	_settings_overlay.name = "SettingsOverlay"
	add_child(_settings_overlay)

	# 6. Wire Front Page, Combat HUD, Draft, and Run Summary
	title_overlay.play_requested.connect(func() -> void: _open_hub(0))
	title_overlay.settings_requested.connect(_open_settings)
	title_overlay.reset_save_requested.connect(_request_reset_save)

	combat_hud.pause_toggled.connect(_toggle_pause)
	combat_hud.settings_requested.connect(_open_settings)
	combat_hud.debug_toggle_requested.connect(func() -> void: debug_panel.toggle_panel())
	combat_hud.restart_requested.connect(func() -> void: _start_new_run(RunManager.current_hero_id))
	combat_hud.return_to_title_requested.connect(func() -> void: _open_hub(0))

	draft_overlay.draft_opened.connect(_sync_pause_state)
	draft_overlay.draft_closed.connect(_on_draft_closed)

	run_summary_overlay.descend_deeper_requested.connect(_descend_deeper)
	run_summary_overlay.forge_requested.connect(func() -> void: _open_hub(1))
	run_summary_overlay.play_again_requested.connect(func() -> void: _start_new_run(RunManager.current_hero_id))
	run_summary_overlay.change_hero_requested.connect(func() -> void: _open_hub(0))

	# 7. Wire RunManager Lifecycle & Debug Commands
	if not RunManager.run_ended.is_connected(_on_run_ended):
		RunManager.run_ended.connect(_on_run_ended)
	if not RunManager.debug_command.is_connected(_on_debug_command):
		RunManager.debug_command.connect(_on_debug_command)
	if not RunManager.boss_hp_changed.is_connected(_on_boss_hp_changed_cam):
		RunManager.boss_hp_changed.connect(_on_boss_hp_changed_cam)

	# 7b. Responsive portrait viewport expansion & camera framing (fills tall mobile screens, keeps Boss HP bar clear of arena)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_sync_responsive_viewport(false)
	call_deferred("_sync_responsive_viewport", false)

	# 8. Boot cleanly onto Front Page
	_return_to_title()


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_delta := clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, 0.05)
	_last_ticks_usec = now_usec

	# Smooth 80ms Focus Vignette fade driven by real_delta so 0.2x slow-mo stays snappy
	var focus_active := false
	if not get_tree().paused and is_instance_valid(player) and "is_focus_active" in player:
		focus_active = bool(player.is_focus_active)

	var target := 1.0 if focus_active else 0.0
	if absf(_vignette_intensity - target) > 0.002:
		_vignette_intensity = move_toward(_vignette_intensity, target, FOCUS_FADE_SPEED * real_delta)
		if focus_vignette_rect != null:
			var show_vig := _vignette_intensity > 0.002
			focus_vignette_rect.visible = show_vig
			if focus_vignette_rect.material is ShaderMaterial:
				(focus_vignette_rect.material as ShaderMaterial).set_shader_parameter("intensity", _vignette_intensity if show_vig else 0.0)
	elif focus_vignette_rect != null and _vignette_intensity <= 0.002 and focus_vignette_rect.visible:
		_vignette_intensity = 0.0
		focus_vignette_rect.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _settings_overlay != null and _settings_overlay.close_if_open():
			get_viewport().set_input_as_handled()
			return
		if not _on_title and not _on_hub and not _is_summary_open and not draft_overlay.is_draft_open():
			_toggle_pause()
			get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	if _on_title or _on_hub or _is_summary_open or draft_overlay.is_draft_open():
		return
	_is_paused_manual = not _is_paused_manual
	_sync_pause_state()


func _open_settings() -> void:
	if _settings_overlay != null:
		_settings_overlay.open_settings()


func _request_reset_save() -> void:
	if _settings_overlay != null:
		_settings_overlay.open_confirm_reset(_on_reset_save_confirmed)


func _on_reset_save_confirmed() -> void:
	MetaManager.reset_all_progress()
	if title_overlay != null:
		title_overlay.refresh_meta_display()
	if _hub_overlay != null:
		_hub_overlay.refresh_all()


func _on_sanctuary_updated() -> void:
	if title_overlay != null and title_overlay.has_method("refresh_meta_display"):
		title_overlay.refresh_meta_display()
	if run_summary_overlay != null and run_summary_overlay.has_method("refresh_shard_display"):
		run_summary_overlay.refresh_shard_display()


func _on_draft_closed() -> void:
	_sync_pause_state()
	if not get_tree().paused and is_instance_valid(player) and player.has_method("grant_brief_grace"):
		player.call("grant_brief_grace", 0.45)


func _sync_pause_state() -> void:
	var draft_open := draft_overlay != null and draft_overlay.is_draft_open()
	var should_pause := _on_title or _on_hub or _is_paused_manual or _is_summary_open or draft_open
	get_tree().paused = should_pause

	if should_pause:
		VFXManager.set_base_time_scale(1.0)
		AudioManager.set_focus_muffle(false)
		if is_instance_valid(player) and player.has_method("cancel_aim_for_pause"):
			player.call("cancel_aim_for_pause")

	if combat_hud != null:
		var show_pause_modal := _is_paused_manual and not _on_title and not _on_hub and not _is_summary_open and not draft_open
		combat_hud.set_pause_menu_visible(show_pause_modal)


func _return_to_title() -> void:
	_on_title = true
	_on_hub = false
	_is_paused_manual = false
	_is_summary_open = false
	RunManager.is_run_active = false

	_clear_arena_entities()
	draft_overlay.clear_queue()
	run_summary_overlay.visible = false
	combat_hud.set_hud_visible(false)
	combat_hud.set_pause_menu_visible(false)
	if _hub_overlay != null:
		_hub_overlay.close_hub()

	if is_instance_valid(player):
		player.global_position = PLAYER_START_POS
		player.visible = false

	title_overlay.show_title()
	_sync_pause_state()


func _open_hub(initial_tab: int = 0) -> void:
	_on_title = false
	_on_hub = true
	_is_paused_manual = false
	_is_summary_open = false
	RunManager.is_run_active = false

	_clear_arena_entities()
	draft_overlay.clear_queue()
	title_overlay.hide_title()
	run_summary_overlay.visible = false
	combat_hud.set_hud_visible(false)
	combat_hud.set_pause_menu_visible(false)

	if is_instance_valid(player):
		player.global_position = PLAYER_START_POS
		player.visible = false

	if _hub_overlay != null:
		_hub_overlay.open_hub(initial_tab)
	_sync_pause_state()


func _start_new_run(hero_id: String) -> void:
	_on_title = false
	_on_hub = false
	_is_paused_manual = false
	_is_summary_open = false

	title_overlay.hide_title()
	if _hub_overlay != null:
		_hub_overlay.close_hub()
	run_summary_overlay.visible = false
	draft_overlay.clear_queue()

	var target_sector := MetaManager.get_selected_sector_id() if MetaManager != null and MetaManager.has_method("get_selected_sector_id") else "sector_1"
	_ensure_arena_for_sector(target_sector)
	_clear_arena_entities()
	RunManager.start_run(hero_id)

	if is_instance_valid(player):
		player.visible = true
		if player.has_method("reset_for_run"):
			player.reset_for_run(RunManager.current_hero_id, PLAYER_START_POS)
		else:
			player.global_position = PLAYER_START_POS
			if "velocity" in player:
				player.velocity = Vector2.ZERO
			if player.has_method("setup_hero"):
				player.setup_hero(RunManager.current_hero_id)

	if trait_engine != null:
		trait_engine.reset()

	combat_hud.set_hud_visible(true)
	combat_hud.refresh_all()
	_sync_pause_state()

	if wave_spawner != null and wave_spawner.has_method("start_wave"):
		wave_spawner.start_wave(1)


func _descend_deeper() -> void:
	_is_summary_open = false
	_is_paused_manual = false
	run_summary_overlay.visible = false

	if arena != null:
		if arena.has_method("clear_temp_bumpers"):
			arena.clear_temp_bumpers()
		if arena.has_method("clear_floor_props"):
			arena.clear_floor_props()
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			b.queue_free()

	RunManager.start_endless_mode()
	if is_instance_valid(player) and player.has_method("heal"):
		player.heal(2)

	_sync_pause_state()
	if wave_spawner != null and wave_spawner.has_method("start_wave"):
		wave_spawner.start_wave(maxi(RunManager.current_wave + 1, 11))


func _on_run_ended(victory: bool, wave_reached: int, run_shards: int, run_grimoires: int) -> void:
	_is_summary_open = true
	_is_paused_manual = false
	draft_overlay.clear_queue()
	_sync_pause_state()

	var hero := DataRegistry.get_hero(RunManager.current_hero_id)
	var stats := {
		"wave_reached": wave_reached,
		"enemies_slain": RunManager.enemies_slain,
		"bank_kills": RunManager.bank_shot_kills,
		"fusions_triggered": RunManager.fusions_triggered,
		"run_shards": run_shards,
		"run_blueprints": RunManager.run_blueprints,
		"run_grimoires": run_grimoires,
		"is_endless": RunManager.is_endless,
		"hero_name": hero.display_name if hero != null else RunManager.current_hero_id.capitalize(),
	}
	run_summary_overlay.show_summary(victory, stats)


func _on_player_brake_fired(_origin: Vector2, _aim_dir: Vector2, _charge_tier: int, _hero_id: String) -> void:
	if combat_hud != null:
		combat_hud.dismiss_control_hint()


func _on_debug_command(cmd: String, arg: Variant) -> void:
	match cmd:
		"next_wave":
			if not RunManager.is_run_active:
				return
			if wave_spawner != null and wave_spawner.has_method("skip_to_wave"):
				wave_spawner.skip_to_wave(RunManager.current_wave + 1)
		"jump_wave":
			if not RunManager.is_run_active:
				return
			var target_w := maxi(int(arg), 1)
			if target_w > 10 and not RunManager.is_endless:
				RunManager.is_endless = true
			if wave_spawner != null and wave_spawner.has_method("skip_to_wave"):
				wave_spawner.skip_to_wave(target_w)
		"level_up":
			if not RunManager.is_run_active:
				return
			RunManager.level += 1
			RunManager.xp_changed.emit(RunManager.current_xp, RunManager.xp_needed, RunManager.level)
			AudioManager.play_level_up()
			RunManager.level_up_requested.emit(RunManager.level)
		"spawn_fusion_core":
			if not RunManager.is_run_active:
				return
			var spawn_pos := Vector2(180.0, 260.0)
			if is_instance_valid(player):
				spawn_pos = (player.global_position + Vector2(0.0, -56.0)).clamp(Vector2(56.0, 96.0), Vector2(304.0, 560.0))
			if wave_spawner != null and wave_spawner.has_method("spawn_fusion_core"):
				wave_spawner.spawn_fusion_core(spawn_pos)
			else:
				RunManager.notify_fusion_core_pickup()
		"swap_hero":
			var next_id := "bramble" if RunManager.current_hero_id == "kip" else "kip"
			RunManager.current_hero_id = next_id
			MetaManager.selected_hero_id = next_id
			if is_instance_valid(player) and player.has_method("setup_hero"):
				player.setup_hero(next_id)
				if "hp" in player and "max_hp" in player:
					RunManager.max_hp = int(player.max_hp)
					RunManager.current_hp = int(player.hp)
					RunManager.hp_changed.emit(RunManager.current_hp, RunManager.max_hp)
		"heal_full":
			if is_instance_valid(player) and player.has_method("heal"):
				player.heal(99)
			RunManager.current_hp = RunManager.max_hp
			RunManager.hp_changed.emit(RunManager.current_hp, RunManager.max_hp)
		"god_mode":
			RunManager.god_mode = bool(arg)
		"max_charge":
			if is_instance_valid(player) and player.has_method("add_charge_tier"):
				player.add_charge_tier(RunManager.get_max_charge_tier())
		"toggle_zone_2":
			var z2_on := MetaManager.toggle_debug_zone_2() if MetaManager != null and MetaManager.has_method("toggle_debug_zone_2") else false
			var target_sector := "sector_2" if z2_on else "sector_1"
			_ensure_arena_for_sector(target_sector)
			if _hub_overlay != null and _hub_overlay.visible:
				_hub_overlay.open_hub(1)
			elif RunManager.is_run_active and wave_spawner != null and wave_spawner.has_method("start_wave"):
				_clear_arena_entities()
				wave_spawner.start_wave(maxi(RunManager.current_wave, 1))


func _ensure_arena_for_sector(sector_id: String) -> void:
	if _active_sector_id == sector_id and is_instance_valid(arena):
		return
	var desired: Node2D = null
	if sector_id == "sector_2":
		if _sector2_arena == null or not is_instance_valid(_sector2_arena):
			_sector2_arena = SECTOR_2_ARENA_SCRIPT.new()
			_sector2_arena.name = "Sector2SunkenTemple"
			_sector2_arena.process_mode = Node.PROCESS_MODE_PAUSABLE
		desired = _sector2_arena
	else:
		desired = _sector1_arena

	if desired == null or desired == arena:
		_active_sector_id = sector_id
		return

	var parent_idx := arena.get_index() if is_instance_valid(arena) else 1
	if is_instance_valid(arena) and arena.get_parent() == self:
		arena.clear_temp_bumpers()
		arena.clear_floor_props()
		remove_child(arena)
	if desired.get_parent() != self:
		add_child(desired)
		move_child(desired, mini(parent_idx, get_child_count() - 1))
	arena = desired
	_active_sector_id = sector_id
	if wave_spawner != null and wave_spawner.has_method("setup"):
		wave_spawner.setup(arena, entities, player)
	if trait_engine != null:
		trait_engine.setup(player, entities, arena)


func _clear_arena_entities() -> void:
	if arena != null:
		if arena.has_method("clear_temp_bumpers"):
			arena.clear_temp_bumpers()
		if arena.has_method("clear_floor_props"):
			arena.clear_floor_props()
	if wave_spawner != null:
		if wave_spawner.has_method("reset"):
			wave_spawner.reset()
		elif wave_spawner.has_method("clear_all_enemies_and_bullets"):
			wave_spawner.clear_all_enemies_and_bullets()
	if entities != null:
		for child in entities.get_children():
			if child.name == "TraitEffectDrawer":
				continue
			child.queue_free()
	if trait_engine != null:
		trait_engine.reset()
	_boss_bar_active = false
	RunManager.boss_hp_changed.emit("", 0.0, 1.0, false)
	_update_camera_framing(false)


func _on_viewport_size_changed() -> void:
	_sync_responsive_viewport(false)


func _on_boss_hp_changed_cam(_boss_name: String, _current_hp: float, _max_hp: float, active: bool) -> void:
	if _boss_bar_active == active:
		return
	_boss_bar_active = active
	_update_camera_framing(true)


func _sync_responsive_viewport(animate_cam: bool = false) -> void:
	var root_win := get_tree().root
	if root_win != null:
		var win_sz := DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0:
			var aspect := float(win_sz.y) / float(win_sz.x)
			var desired_aspect: Window.ContentScaleAspect = Window.CONTENT_SCALE_ASPECT_EXPAND if aspect > (640.0 / 360.0) + 0.005 else Window.CONTENT_SCALE_ASPECT_KEEP
			if root_win.content_scale_aspect != desired_aspect:
				root_win.content_scale_aspect = desired_aspect
	_update_camera_framing(animate_cam)


func _update_camera_framing(animate: bool = false) -> void:
	if camera == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_h := maxf(vp.get_visible_rect().size.y, 640.0)
	var insets := UITheme.get_safe_insets(vp)
	var top_in := insets.x
	var bot_in := insets.y

	const ARENA_H := 560.0
	const ARENA_CENTER_Y := 324.0
	var top_clear_normal := top_in + 44.0
	var top_clear_boss := top_in + 74.0
	var bot_clear := vp_h - bot_in - 32.0

	var target_zoom := 1.0
	var target_cam_y := 320.0

	if bot_clear - top_clear_boss >= ARENA_H:
		# Tall phone screen: arena fits 1:1 completely below the Boss HP bar lane
		var target_center_y := (top_clear_boss + bot_clear) * 0.5
		target_cam_y = ARENA_CENTER_Y - (target_center_y - vp_h * 0.5)
	elif _boss_bar_active:
		# 9:16 screen during Boss fight: subtle camera pull-back so Boss HP bar never overlaps the top wall
		var avail_h := maxf(bot_clear - top_clear_boss, 420.0)
		target_zoom = clampf(avail_h / ARENA_H, 0.86, 1.0)
		var target_center_y := (top_clear_boss + bot_clear) * 0.5
		target_cam_y = ARENA_CENTER_Y - (target_center_y - vp_h * 0.5) / target_zoom
	elif top_in <= 0.5 and bot_in <= 0.5 and absf(vp_h - 640.0) <= 1.0:
		target_zoom = 1.0
		target_cam_y = 320.0
	else:
		var avail_h := maxf(bot_clear - top_clear_normal, 420.0)
		target_zoom = minf(1.0, clampf(avail_h / ARENA_H, 0.86, 1.0))
		var target_center_y := (top_clear_normal + bot_clear) * 0.5
		target_cam_y = ARENA_CENTER_Y - (target_center_y - vp_h * 0.5) / target_zoom

	var target_pos := Vector2(180.0, target_cam_y)
	var target_zoom_v := Vector2(target_zoom, target_zoom)

	if _cam_frame_tween != null and _cam_frame_tween.is_valid():
		_cam_frame_tween.kill()

	if not animate or not is_inside_tree():
		camera.position = target_pos
		camera.zoom = target_zoom_v
		return

	_cam_frame_tween = create_tween()
	_cam_frame_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cam_frame_tween.set_parallel(true)
	_cam_frame_tween.tween_property(camera, "position", target_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cam_frame_tween.tween_property(camera, "zoom", target_zoom_v, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
