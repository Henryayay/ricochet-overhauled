class_name WaveSpawner
extends Node

const TOTAL_SECTOR_WAVES := 10
const BREATHER_DURATION := 1.2
const VICTORY_DELAY := 1.35
const ELITE_AFFIXES: Array[String] = ["armored", "teleporter", "splitter", "enraging", "bullet_wall"]
const LAYOUT_POOL: Array[String] = ["twin_pillars", "diamond_vault", "funnel_gates", "cross_bastion", "prism_triad"]
const LAYOUT_POOL_Z2: Array[String] = ["dragon_gates", "lotus_ring", "sunken_colonnade", "bagua_quartet", "jade_cross"]
const THEME_POOL: Array[String] = ["swarm_tide", "phalanx_march", "crossfire_gallery", "minefield_crypt", "elite_vanguard"]
const THEME_POOL_Z2: Array[String] = ["crane_flock", "shishi_phalanx", "toad_crossfire", "koi_rapids", "temple_vanguard"]
const EVENT_POOL: Array[String] = ["gilded_swarm", "blood_moon", "cursed_altar"]
const EVENT_POOL_Z2: Array[String] = ["jade_flock", "tidal_monsoon", "sunken_shrine"]
const SPECIAL_EVENT_CHANCE := 0.22
const SPECIAL_EVENT_COOLDOWN := 2

var current_wave: int = 0
var total_waves: int = TOTAL_SECTOR_WAVES
var is_endless: bool = false
var is_wave_active: bool = false
var active_enemies: Array[BaseEnemy] = []

var _arena: Node = null
var _entities_root: Node = null
var _player: Node2D = null

var _subwaves: Array[Dictionary] = []
var _subwave_timer: float = 0.0
var _awaiting_next_wave: bool = false
var _breather_timer: float = 0.0
var _awaiting_victory_end: bool = false
var _victory_timer: float = 0.0
var _affix_cycle_idx: int = 0

var _layout_bag: Array[String] = []
var _theme_bag: Array[String] = []
var _event_bag: Array[String] = []
var _last_layout_id: String = ""
var _last_theme_id: String = ""
var _current_layout_id: String = "classic_crypt"
var _current_theme_id: String = "warm_up"
var _current_event_id: String = ""
var _floors_since_event: int = 99


func setup(arena: Node, entities_root: Node, player: Node) -> void:
	_arena = arena
	_entities_root = entities_root
	if player is Node2D:
		_player = player
	reset()


func reset() -> void:
	clear_all_enemies_and_bullets()
	current_wave = 0
	is_endless = false
	is_wave_active = false
	_subwaves.clear()
	_subwave_timer = 0.0
	_awaiting_next_wave = false
	_breather_timer = 0.0
	_awaiting_victory_end = false
	_victory_timer = 0.0
	_affix_cycle_idx = randi() % ELITE_AFFIXES.size()
	_layout_bag.clear()
	_theme_bag.clear()
	_event_bag.clear()
	_last_layout_id = ""
	_last_theme_id = ""
	_current_layout_id = "classic_crypt"
	_current_theme_id = "warm_up"
	_current_event_id = ""
	_floors_since_event = 99


func get_current_layout_id() -> String:
	return _current_layout_id


func get_current_theme_id() -> String:
	return _current_theme_id


func get_current_event_id() -> String:
	return _current_event_id


func stop_spawning() -> void:
	is_wave_active = false
	_subwaves.clear()
	_awaiting_next_wave = false
	_awaiting_victory_end = false


func _is_sector_2() -> bool:
	if _arena != null and is_instance_valid(_arena):
		return _arena is Sector2SunkenTemple or str(_arena.name) == "Sector2SunkenTemple"
	if MetaManager != null and MetaManager.has_method("get_selected_sector_id"):
		return MetaManager.get_selected_sector_id() == "sector_2"
	return false


func start_wave(wave_num: int) -> void:
	current_wave = maxi(wave_num, 1)
	is_endless = true
	is_wave_active = true
	_awaiting_next_wave = false
	_awaiting_victory_end = false
	_subwaves.clear()
	_subwave_timer = 0.0

	RunManager.current_wave = current_wave
	RunManager.is_endless = true
	RunManager.active_floor_event = ""
	RunManager.floor_loot_multiplier = 1.0
	if is_instance_valid(_player) and _player.has_method("reset_wave_mechanics"):
		_player.call("reset_wave_mechanics")
	var z2 := _is_sector_2()

	if _arena != null:
		if _arena.has_method("clear_floor_props"):
			_arena.call("clear_floor_props")
		if _arena.has_method("clear_temp_bumpers") and (current_wave % 5 == 0):
			_arena.call("clear_temp_bumpers")

	# 1. Roll Arena Layout, Wave Theme & rare Special Floor Event via shuffled bags
	var is_boss_floor := (current_wave % 5 == 0)
	if current_wave <= 1 or is_boss_floor:
		_current_layout_id = "aqueduct_courtyard" if z2 else "classic_crypt"
	else:
		var lpool := LAYOUT_POOL_Z2 if z2 else LAYOUT_POOL
		_current_layout_id = _draw_bag_pick(_layout_bag, lpool, _last_layout_id)
		_last_layout_id = _current_layout_id

	var layout_name := _get_layout_display_name(_current_layout_id)
	if _arena != null and _arena.has_method("apply_arena_layout"):
		layout_name = str(_arena.call("apply_arena_layout", _current_layout_id))

	if current_wave <= 1:
		_current_theme_id = "warm_up"
	elif current_wave % 10 == 0:
		_current_theme_id = "sector_boss"
	elif current_wave % 5 == 0:
		_current_theme_id = "mini_boss"
	else:
		var eligible := _get_eligible_themes(current_wave, z2)
		var tpool := THEME_POOL_Z2 if z2 else THEME_POOL
		_current_theme_id = _draw_bag_pick(_theme_bag, tpool, _last_theme_id, eligible)
		_last_theme_id = _current_theme_id
	var theme_name := _get_theme_display_name(_current_theme_id)

	_current_event_id = ""
	if current_wave >= 3 and not is_boss_floor and _floors_since_event >= SPECIAL_EVENT_COOLDOWN and randf() < SPECIAL_EVENT_CHANCE:
		var epool := EVENT_POOL_Z2 if z2 else EVENT_POOL
		_current_event_id = _draw_bag_pick(_event_bag, epool, "")
		_floors_since_event = 0
	else:
		_floors_since_event += 1
	var event_title := _get_event_display_title(_current_event_id)

	_apply_floor_event(_current_event_id)
	var toast_ev_id := _current_event_id
	var toast_ev_title := event_title
	if z2 and current_wave == 1 and toast_ev_id == "":
		toast_ev_id = "z2_guide"
		toast_ev_title = "CANALS: SURF FOR CHARGE  •  BAGUA PAD: BANK SHOT"

	RunManager.wave_started.emit(current_wave, 0, true)
	RunManager.floor_modifiers_changed.emit(current_wave, layout_name, theme_name, toast_ev_id, toast_ev_title)

	var plan := _build_zone2_wave_plan(current_wave) if z2 else _build_wave_plan(current_wave)
	if not plan.is_empty():
		var first: Dictionary = plan.pop_front()
		_spawn_subwave(first)
		_subwaves = plan
		if not _subwaves.is_empty():
			_subwave_timer = float(_subwaves[0].get("delay", 5.5))

	if _current_event_id == "gilded_swarm":
		_spawn_gilded_bat_swarm(5)
	elif _current_event_id == "jade_flock":
		_spawn_gilded_crane_flock(5)


func skip_to_wave(wave_num: int) -> void:
	clear_all_enemies_and_bullets()
	if _arena != null and _arena.has_method("clear_temp_bumpers"):
		_arena.call("clear_temp_bumpers")
	RunManager.boss_hp_changed.emit("", 0.0, 1.0, false)
	_subwaves.clear()
	_awaiting_next_wave = false
	_awaiting_victory_end = false
	start_wave(wave_num)


func clear_all_enemies_and_bullets() -> void:
	active_enemies.clear()
	var tree := get_tree()
	if tree == null:
		return
	for e in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()
	for b in tree.get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			b.queue_free()


func vacuum_all_pickups() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for p in tree.get_nodes_in_group("pickups"):
		if is_instance_valid(p) and p.has_method("force_vacuum"):
			p.call("force_vacuum")


func spawn_fusion_core(pos: Vector2) -> Pickup:
	var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
	if root == null:
		return null
	var clamped := pos
	if _arena != null and _arena.has_method("clamp_point_inside_arena"):
		clamped = _arena.call("clamp_point_inside_arena", pos, 26.0)
	return Pickup.spawn_into(root, clamped, "fusion_core", 1.0)


func _process(delta: float) -> void:
	if not RunManager.is_run_active:
		return

	# Clean any freed references from active_enemies
	for i in range(active_enemies.size() - 1, -1, -1):
		if not is_instance_valid(active_enemies[i]):
			active_enemies.remove_at(i)

	# Post-Wave-10 dramatic victory delay before RunSummaryOverlay
	if _awaiting_victory_end:
		_victory_timer -= delta
		if _victory_timer <= 0.0:
			_awaiting_victory_end = false
			RunManager.end_run(true)
		return

	# 1.2s breather between waves while pickups vacuum in
	if _awaiting_next_wave:
		_breather_timer -= delta
		if _breather_timer <= 0.0:
			_awaiting_next_wave = false
			start_wave(current_wave + 1)
		return

	if not is_wave_active:
		return

	# Release queued sub-wave either on timer or early when arena is nearly clear!
	if not _subwaves.is_empty():
		_subwave_timer -= delta
		var trigger_alive: int = int(_subwaves[0].get("trigger_at_alive", 2))
		if _subwave_timer <= 0.0 or active_enemies.size() <= trigger_alive:
			var next_sub: Dictionary = _subwaves.pop_front()
			_spawn_subwave(next_sub)
			if not _subwaves.is_empty():
				_subwave_timer = float(_subwaves[0].get("delay", 5.5))
		return

	# Check wave clear once all subwaves are spawned and all enemies defeated
	if active_enemies.is_empty() and _count_group_enemies() == 0:
		_on_wave_cleared()


func _count_group_enemies() -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var count := 0
	for e in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			count += 1
	return count


func _on_wave_cleared() -> void:
	is_wave_active = false
	RunManager.wave_cleared.emit(current_wave)
	vacuum_all_pickups()

	# Clear lingering enemy bullets gently between waves
	var tree := get_tree()
	if tree != null:
		for b in tree.get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(b):
				if b.has_method("destroy_bullet"):
					b.call("destroy_bullet", true)
				else:
					b.queue_free()

	# Award modest wave-clear Relic Shards (tight grind curve rewards pushing deep)
	var clear_bonus := 3 + current_wave
	RunManager.add_run_shards(clear_bonus)

	# Seamless endless descent: clearing a major Boss floor (W10, W20, W30...) heals & surges onward!
	if current_wave % 10 == 0:
		var boss_heal := 2
		if MetaManager != null and MetaManager.has_method("get_boss_heal_bonus"):
			boss_heal += int(MetaManager.call("get_boss_heal_bonus"))
		if is_instance_valid(_player) and _player.has_method("heal"):
			_player.call("heal", boss_heal)
		if VFXManager != null and VFXManager.has_method("spawn_damage_number") and is_instance_valid(_player):
			VFXManager.spawn_damage_number(_player.global_position + Vector2(0, -28), "DEPTH %d CLEARED! +%d HP" % [current_wave, boss_heal], Color(1.0, 0.78, 0.28), true)

	_awaiting_next_wave = true
	_breather_timer = BREATHER_DURATION


func _on_enemy_died(enemy: BaseEnemy, _world_pos: Vector2, _was_bank_kill: bool) -> void:
	active_enemies.erase(enemy)


func _build_wave_plan(wave: int) -> Array[Dictionary]:
	if wave <= 1:
		# W1: Warm-up (Shadow Bats + Shield-Slimes)
		return [
			{"entries": [{"type": "bat_v", "count": 4}, {"type": "shield_slime", "count": 2}]},
			{"delay": 6.5, "trigger_at_alive": 1, "entries": [{"type": "bat_v", "count": 4}, {"type": "shield_slime", "count": 1}]},
		]
	if wave == 5:
		# W5: Royal Slime Mini-Boss + escorts (GUARANTEED Fusion Core + Blueprint)
		return [
			{"entries": [{"type": "royal_slime", "count": 1}, {"type": "bat_v", "count": 3}, {"type": "lantern_eye", "count": 1}]},
		]
	if wave == 10:
		# W10: Sector Boss — The Obsidian Warden
		return [
			{"entries": [{"type": "crystal_warden", "count": 1}]},
		]
	if wave > 10 and wave % 10 == 0:
		return [
			{"entries": [{"type": "crystal_warden", "count": 1}, {"type": "bat_v", "count": 5}]},
		]
	if wave > 10 and wave % 5 == 0:
		var depth_boss := wave - total_waves
		return [
			{"entries": [{"type": "royal_slime", "count": 1}, {"type": "rune_totem", "count": 1}, {"type": "lantern_eye", "count": 1, "elite": true}, {"type": "lantern_eye", "count": 1}]},
			{"delay": 5.5, "trigger_at_alive": 3, "entries": [{"type": "bat_v", "count": mini(7 + depth_boss, 14)}, {"type": "puffer_shroom", "count": 2}]},
		]
	return _build_themed_wave_plan(wave, _current_theme_id)


func _build_zone2_wave_plan(wave: int) -> Array[Dictionary]:
	if wave <= 1:
		return [
			{"entries": [{"type": "jade_crane", "count": 4}, {"type": "stone_shishi", "count": 2}]},
			{"delay": 6.2, "trigger_at_alive": 1, "entries": [{"type": "jade_crane", "count": 4}, {"type": "censer_toad", "count": 1}]},
		]
	if wave == 5:
		return [
			{"entries": [{"type": "basalt_snapper", "count": 1}, {"type": "jade_crane", "count": 3}, {"type": "censer_toad", "count": 1}]},
		]
	if wave == 10:
		return [
			{"entries": [{"type": "leviathan_sluice", "count": 1}]},
		]
	if wave > 10 and wave % 10 == 0:
		return [
			{"entries": [{"type": "leviathan_sluice", "count": 1}, {"type": "jade_crane", "count": 5}]},
		]
	if wave > 10 and wave % 5 == 0:
		var depth_boss := wave - total_waves
		return [
			{"entries": [{"type": "basalt_snapper", "count": 1}, {"type": "temple_bell", "count": 1}, {"type": "censer_toad", "count": 1, "elite": true}]},
			{"delay": 5.5, "trigger_at_alive": 3, "entries": [{"type": "jade_crane", "count": mini(7 + depth_boss, 14)}, {"type": "armored_koi", "count": 2}]},
		]
	return _build_zone2_themed_plan(wave, _current_theme_id)


func _build_zone2_themed_plan(wave: int, theme_id: String) -> Array[Dictionary]:
	var depth := maxi(0, wave - 2)
	var crane_base := mini(4 + int(floorf(float(depth) * 0.9)), 14)
	var shishi_base := mini(2 + int(floorf(float(depth) * 0.35)), 5)
	var bell_base := mini(1 + int(floorf(float(depth) * 0.25)), 3)
	var toad_base := 0 if wave < 3 else mini(1 + int(floorf(float(wave - 2) * 0.35)), 4)
	var koi_base := 0 if wave < 3 else mini(1 + int(floorf(float(wave - 2) * 0.35)), 4)
	var elites_base := 0 if wave < 4 else mini(1 + int(floorf(float(wave - 4) * 0.25)), 4)

	var sub_a: Array = []
	var sub_b: Array = []
	match theme_id:
		"crane_flock":
			sub_a.append({"type": "jade_crane", "count": mini(crane_base + 4, 15)})
			sub_a.append({"type": "stone_shishi", "count": maxi(1, shishi_base - 1)})
			if wave >= 3:
				sub_a.append({"type": "temple_bell", "count": 1})
			sub_b.append({"type": "jade_crane", "count": mini(crane_base + 4, 15)})
			if elites_base >= 1:
				sub_b.append({"type": "stone_shishi", "count": 1, "elite": true})
			if koi_base >= 1:
				sub_b.append({"type": "armored_koi", "count": koi_base})
		"shishi_phalanx":
			sub_a.append({"type": "stone_shishi", "count": shishi_base + 1})
			sub_a.append({"type": "temple_bell", "count": bell_base})
			if elites_base >= 1:
				sub_a.append({"type": "stone_shishi", "count": 1, "elite": true})
			sub_b.append({"type": "jade_crane", "count": crane_base})
			sub_b.append({"type": "stone_shishi", "count": shishi_base})
			if toad_base >= 1:
				sub_b.append({"type": "censer_toad", "count": toad_base})
		"toad_crossfire":
			sub_a.append({"type": "censer_toad", "count": maxi(2, toad_base + 1)})
			sub_a.append({"type": "temple_bell", "count": maxi(1, bell_base)})
			sub_a.append({"type": "stone_shishi", "count": maxi(1, shishi_base - 1)})
			sub_b.append({"type": "jade_crane", "count": crane_base})
			sub_b.append({"type": "censer_toad", "count": maxi(1, toad_base)})
			if elites_base >= 1:
				sub_b.append({"type": "censer_toad", "count": 1, "elite": true})
		"koi_rapids":
			sub_a.append({"type": "armored_koi", "count": maxi(2, koi_base + 1)})
			sub_a.append({"type": "stone_shishi", "count": shishi_base})
			if elites_base >= 1:
				sub_a.append({"type": "armored_koi", "count": 1, "elite": true})
			sub_b.append({"type": "jade_crane", "count": crane_base})
			sub_b.append({"type": "armored_koi", "count": maxi(1, koi_base)})
			if toad_base >= 1:
				sub_b.append({"type": "censer_toad", "count": toad_base})
		_: # "temple_vanguard"
			sub_a.append({"type": "stone_shishi", "count": 1, "elite": true})
			sub_a.append({"type": "censer_toad", "count": 1, "elite": wave >= 6})
			sub_a.append({"type": "temple_bell", "count": maxi(1, bell_base)})
			sub_a.append({"type": "jade_crane", "count": maxi(3, crane_base - 2)})
			sub_b.append({"type": "stone_shishi", "count": shishi_base})
			sub_b.append({"type": "armored_koi", "count": maxi(1, koi_base)})
			if elites_base >= 2:
				sub_b.append({"type": "censer_toad" if (wave % 2 == 1) else "armored_koi", "count": 1, "elite": true})

	var sub_delay := maxf(3.4, 6.2 - float(depth) * 0.16)
	var trigger_alive := 2 if wave <= 4 else (3 if wave <= 8 else 4)
	return [
		{"entries": sub_a},
		{"delay": sub_delay, "trigger_at_alive": trigger_alive, "entries": sub_b},
	]


func _build_themed_wave_plan(wave: int, theme_id: String) -> Array[Dictionary]:
	var depth := maxi(0, wave - 2)
	var bat_base := mini(4 + int(floorf(float(depth) * 0.9)), 14)
	var slime_base := mini(2 + int(floorf(float(depth) * 0.35)), 5)
	var totem_base := mini(1 + int(floorf(float(depth) * 0.25)), 3)
	var sniper_base := 0 if wave < 3 else mini(1 + int(floorf(float(wave - 2) * 0.35)), 4)
	var shroom_base := 0 if wave < 3 else mini(1 + int(floorf(float(wave - 2) * 0.35)), 4)
	var elites_base := 0 if wave < 4 else mini(1 + int(floorf(float(wave - 4) * 0.25)), 4)

	var sub_a: Array = []
	var sub_b: Array = []

	match theme_id:
		"swarm_tide":
			sub_a.append({"type": "bat_v", "count": mini(bat_base + 4, 16)})
			sub_a.append({"type": "shield_slime", "count": maxi(1, slime_base - 1)})
			if totem_base >= 1 and wave >= 3:
				sub_a.append({"type": "rune_totem", "count": 1})
			sub_b.append({"type": "bat_v", "count": mini(bat_base + 5, 16)})
			if elites_base >= 1:
				sub_b.append({"type": "elite_shield_slime", "count": 1})
			if shroom_base >= 1:
				sub_b.append({"type": "puffer_shroom", "count": shroom_base})
		"phalanx_march":
			sub_a.append({"type": "shield_slime", "count": slime_base + 1})
			sub_a.append({"type": "rune_totem", "count": totem_base})
			if elites_base >= 1:
				sub_a.append({"type": "elite_shield_slime", "count": 1})
			sub_b.append({"type": "bat_v", "count": bat_base})
			sub_b.append({"type": "shield_slime", "count": slime_base})
			if sniper_base >= 1:
				sub_b.append({"type": "lantern_eye", "count": sniper_base})
		"crossfire_gallery":
			sub_a.append({"type": "lantern_eye", "count": maxi(2, sniper_base + 1)})
			sub_a.append({"type": "rune_totem", "count": maxi(1, totem_base)})
			sub_a.append({"type": "shield_slime", "count": maxi(1, slime_base - 1)})
			sub_b.append({"type": "bat_v", "count": bat_base})
			sub_b.append({"type": "lantern_eye", "count": maxi(1, sniper_base)})
			if elites_base >= 1:
				sub_b.append({"type": "lantern_eye", "count": 1, "elite": true})
		"minefield_crypt":
			sub_a.append({"type": "puffer_shroom", "count": maxi(2, shroom_base + 1)})
			sub_a.append({"type": "shield_slime", "count": slime_base})
			if elites_base >= 1:
				sub_a.append({"type": "puffer_shroom", "count": 1, "elite": true})
			sub_b.append({"type": "bat_v", "count": bat_base})
			sub_b.append({"type": "puffer_shroom", "count": maxi(1, shroom_base)})
			if sniper_base >= 1:
				sub_b.append({"type": "lantern_eye", "count": sniper_base})
		_: # "elite_vanguard"
			sub_a.append({"type": "elite_shield_slime", "count": 1})
			sub_a.append({"type": "lantern_eye", "count": 1, "elite": wave >= 6})
			sub_a.append({"type": "rune_totem", "count": maxi(1, totem_base)})
			sub_a.append({"type": "bat_v", "count": maxi(3, bat_base - 2)})
			sub_b.append({"type": "shield_slime", "count": slime_base})
			sub_b.append({"type": "puffer_shroom", "count": maxi(1, shroom_base)})
			if elites_base >= 2:
				sub_b.append({"type": "lantern_eye" if (wave % 2 == 1) else "puffer_shroom", "count": 1, "elite": true})

	# Add extra elite in high depth endless if needed
	if elites_base >= 3 and theme_id != "elite_vanguard":
		sub_b.append({"type": "elite_shield_slime", "count": 1})

	var sub_delay := maxf(3.4, 6.2 - float(depth) * 0.16)
	var trigger_alive := 2 if wave <= 4 else (3 if wave <= 8 else 4)
	return [
		{"entries": sub_a},
		{"delay": sub_delay, "trigger_at_alive": trigger_alive, "entries": sub_b},
	]


func _get_eligible_themes(wave: int, z2: bool = false) -> Array[String]:
	if z2:
		var eligible_z2: Array[String] = ["crane_flock", "shishi_phalanx"]
		if wave >= 3:
			eligible_z2.append("toad_crossfire")
			eligible_z2.append("koi_rapids")
		if wave >= 4:
			eligible_z2.append("temple_vanguard")
		return eligible_z2
	var eligible: Array[String] = ["swarm_tide", "phalanx_march"]
	if wave >= 3:
		eligible.append("crossfire_gallery")
		eligible.append("minefield_crypt")
	if wave >= 4:
		eligible.append("elite_vanguard")
	return eligible


func _draw_bag_pick(bag: Array[String], pool: Array[String], avoid_id: String, allowed: Array[String] = []) -> String:
	for _retry in range(2):
		if bag.is_empty():
			var fresh := pool.duplicate()
			fresh.shuffle()
			bag.append_array(fresh)
		for i in range(bag.size()):
			var cand := bag[i]
			if cand == avoid_id:
				continue
			if not allowed.is_empty() and not allowed.has(cand):
				continue
			bag.remove_at(i)
			return cand
		bag.clear()
	if not allowed.is_empty():
		for c in allowed:
			if c != avoid_id:
				return c
		return allowed[0]
	return pool[0]


func _get_layout_display_name(layout_id: String) -> String:
	match layout_id:
		"twin_pillars":
			return "Twin Pillars"
		"diamond_vault":
			return "Diamond Vault"
		"funnel_gates":
			return "Ricochet Funnel"
		"cross_bastion":
			return "Cross Bastion"
		"prism_triad":
			return "Prism Triad"
		"dragon_gates":
			return "Dragon Sluice Gates"
		"lotus_ring":
			return "Bagua Lotus Pillars"
		"sunken_colonnade":
			return "Tidal Colonnade"
		"bagua_quartet":
			return "Bagua Quartet"
		"jade_cross":
			return "Jade Sanctuary Cross"
		"aqueduct_courtyard":
			return "Aqueduct Courtyard"
		_:
			return "Classic Crypt"


func _get_theme_display_name(theme_id: String) -> String:
	match theme_id:
		"swarm_tide":
			return "Swarm Tide"
		"phalanx_march":
			return "Phalanx March"
		"crossfire_gallery":
			return "Crossfire Gallery"
		"minefield_crypt":
			return "Minefield Crypt"
		"elite_vanguard":
			return "Elite Vanguard"
		"crane_flock":
			return "Jade Crane Flock"
		"shishi_phalanx":
			return "Shishi Guardian March"
		"toad_crossfire":
			return "Censer Toad Crossfire"
		"koi_rapids":
			return "Koi Aqueduct Rapids"
		"temple_vanguard":
			return "Cloister Elite Vanguard"
		"mini_boss":
			return "Temple Tortoise" if _is_sector_2() else "Crypt Guardian"
		"sector_boss":
			return "Jade Water-Dragon" if _is_sector_2() else "Abyss Boss"
		_:
			return "Temple Skirmish" if _is_sector_2() else "Crypt Skirmish"


func _get_event_display_title(event_id: String) -> String:
	match event_id:
		"gilded_swarm":
			return "GILDED SWARM"
		"jade_flock":
			return "GILDED CRANES"
		"blood_moon":
			return "BLOOD MOON (+50% LOOT)"
		"tidal_monsoon":
			return "TIDAL MONSOON (+50% LOOT)"
		"cursed_altar":
			return "CURSED ALTAR"
		"sunken_shrine":
			return "SUNKEN TIDE SHRINE"
		_:
			return ""


func _apply_floor_event(event_id: String) -> void:
	match event_id:
		"blood_moon", "tidal_monsoon":
			RunManager.active_floor_event = event_id
			RunManager.floor_loot_multiplier = 1.5
			if _arena != null and _arena.has_method("set_blood_moon_active"):
				_arena.call("set_blood_moon_active", true)
		"cursed_altar", "sunken_shrine":
			if _arena != null and _arena.has_method("spawn_cursed_altar"):
				var player_pos := _player.global_position if is_instance_valid(_player) else Vector2(180.0, 490.0)
				var altar_pos := Vector2(180.0, 305.0)
				if _arena.has_method("get_safe_spawn_point"):
					altar_pos = _arena.call("get_safe_spawn_point", 105.0, player_pos)
				var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
				_arena.call("spawn_cursed_altar", altar_pos, root)


func _spawn_gilded_crane_flock(count: int) -> void:
	var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
	if root == null:
		return
	var player_pos := _player.global_position if is_instance_valid(_player) else Vector2(180.0, 490.0)
	for i in range(count):
		var crane := JadeCrane.new()
		crane.setup_context(_arena, root, _player, current_wave)
		crane.global_position = _arena.call("get_safe_spawn_point", 115.0, player_pos) if (_arena != null and _arena.has_method("get_safe_spawn_point")) else Vector2(70.0 + float(i) * 50.0, 140.0)
		crane.shard_value = 6
		crane.xp_value = 18.0
		crane.modulate = Color(1.0, 0.90, 0.42, 1.0)
		root.add_child(crane)
		_register_enemy(crane)


func _spawn_gilded_bat_swarm(count: int) -> void:
	var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
	if root == null:
		return
	var player_pos := _player.global_position if is_instance_valid(_player) else Vector2(180.0, 490.0)
	var apex_x := 180.0 + randf_range(-40.0, 40.0)
	var apex_y := 112.0 if player_pos.y > 260.0 else 500.0
	var dive_sign := 1.0 if apex_y < 300.0 else -1.0
	for i in range(count):
		var rank := int(floorf(float(i + 1) * 0.5))
		var side := -1.0 if (i % 2 == 1) else 1.0
		if i == 0:
			side = 0.0
		var pos := Vector2(apex_x + side * float(rank) * 24.0, apex_y - dive_sign * float(rank) * 16.0)
		if _arena != null and _arena.has_method("clamp_point_inside_arena"):
			pos = _arena.call("clamp_point_inside_arena", pos, 24.0)
		var bat := ShadowBat.new()
		bat.is_gilded = true
		bat.escape_timer = 9.5
		bat.setup_context(_arena, root, _player, current_wave)
		bat.global_position = pos
		bat.dive_dir = Vector2(side * 0.35, dive_sign).normalized()
		bat.weave_phase = float(i) * 0.75
		root.add_child(bat)
		_register_enemy(bat)


func _next_elite_affix() -> String:
	var affix: String = ELITE_AFFIXES[_affix_cycle_idx % ELITE_AFFIXES.size()]
	_affix_cycle_idx += 1
	return affix


func _spawn_subwave(subwave: Dictionary) -> void:
	var entries: Array = subwave.get("entries", [])
	for entry in entries:
		var etype: String = str(entry.get("type", "shadow_bat"))
		var count: int = int(entry.get("count", 1))
		var force_elite: bool = bool(entry.get("elite", false))
		var forced_affix: String = str(entry.get("affix", ""))
		if etype == "bat_v":
			_spawn_bat_v_formation(count)
		else:
			for i in range(count):
				_spawn_single_enemy(etype, i, count, force_elite, forced_affix)


func _spawn_bat_v_formation(count: int) -> void:
	var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
	if root == null:
		return

	var player_pos := _player.global_position if is_instance_valid(_player) else Vector2(180.0, 490.0)
	var apex_x := 180.0 + randf_range(-42.0, 42.0)
	var apex_y := 118.0 if player_pos.y > 260.0 else 510.0
	var dive_sign := 1.0 if apex_y < 300.0 else -1.0

	for i in range(count):
		var rank := int(floorf(float(i + 1) * 0.5))
		var side := -1.0 if (i % 2 == 1) else 1.0
		if i == 0:
			side = 0.0
		var pos := Vector2(
			apex_x + side * float(rank) * 26.0,
			apex_y - dive_sign * float(rank) * 18.0
		)
		if _arena != null and _arena.has_method("clamp_point_inside_arena"):
			pos = _arena.call("clamp_point_inside_arena", pos, 24.0)
		else:
			pos = pos.clamp(Vector2(42.0, 74.0), Vector2(318.0, 588.0))

		var bat := ShadowBat.new()
		bat.setup_context(_arena, root, _player, current_wave)
		bat.global_position = pos
		bat.dive_dir = Vector2(side * 0.14, dive_sign).normalized()
		bat.weave_phase = float(i) * 0.85
		root.add_child(bat)
		_register_enemy(bat)


func _spawn_single_enemy(
	etype: String,
	index: int,
	total: int,
	force_elite: bool = false,
	forced_affix: String = ""
) -> BaseEnemy:
	var root := _entities_root if is_instance_valid(_entities_root) else get_parent()
	if root == null:
		return null

	var enemy: BaseEnemy = null
	var spawn_pos := _get_safe_spawn_for(etype, index, total)

	match etype:
		"shadow_bat":
			enemy = ShadowBat.new()
		"shield_slime":
			enemy = ShieldSlime.new()
		"elite_shield_slime":
			enemy = ShieldSlime.new()
		"rune_totem":
			enemy = RuneTotem.new()
		"lantern_eye":
			enemy = LanternEye.new()
		"puffer_shroom":
			enemy = PufferShroom.new()
		"royal_slime":
			enemy = RoyalSlimeMiniboss.new()
		"crystal_warden":
			enemy = CrystalWardenBoss.new()
		"jade_crane":
			enemy = JadeCrane.new()
		"censer_toad":
			enemy = CenserToad.new()
		"stone_shishi":
			enemy = StoneShishi.new()
		"temple_bell":
			enemy = TempleBell.new()
		"armored_koi":
			enemy = ArmoredKoi.new()
		"basalt_snapper":
			enemy = BasaltSnapperMiniboss.new()
		"leviathan_sluice":
			enemy = LeviathanSluiceBoss.new()
		_:
			enemy = JadeCrane.new() if _is_sector_2() else ShadowBat.new()

	enemy.setup_context(_arena, root, _player, current_wave)
	enemy.global_position = spawn_pos
	root.add_child(enemy)

	if etype == "elite_shield_slime" or force_elite:
		var affix := forced_affix
		if affix == "" and current_wave >= 4:
			affix = _next_elite_affix()
		var secondary_affix := ""
		if current_wave >= 12 and affix != "":
			var dual_prob := clampf(0.50 + float(current_wave - 12) * 0.085, 0.50, 1.0)
			if randf() < dual_prob:
				for _try in range(ELITE_AFFIXES.size()):
					var cand := _next_elite_affix()
					if cand != affix:
						secondary_affix = cand
						break
		enemy.make_elite(affix, secondary_affix)

	_register_enemy(enemy)
	return enemy


func _register_enemy(enemy: BaseEnemy) -> void:
	if enemy == null:
		return
	active_enemies.append(enemy)
	if not enemy.enemy_died.is_connected(_on_enemy_died):
		enemy.enemy_died.connect(_on_enemy_died)


func _get_safe_spawn_for(etype: String, index: int, total: int) -> Vector2:
	var player_pos := _player.global_position if is_instance_valid(_player) else Vector2(180.0, 490.0)

	# Bosses always enter with dramatic centered positioning away from player
	if etype == "crystal_warden" or etype == "royal_slime" or etype == "basalt_snapper" or etype == "leviathan_sluice":
		var boss_y := 162.0 if player_pos.y > 290.0 else 470.0
		var pos := Vector2(180.0, boss_y)
		if _arena != null and _arena.has_method("clamp_point_inside_arena"):
			return _arena.call("clamp_point_inside_arena", pos, 44.0)
		return pos

	# Snipers love corners / upper flanks
	if etype == "lantern_eye" or etype == "censer_toad":
		var flanks: Array[Vector2] = [
			Vector2(58.0, 96.0),
			Vector2(302.0, 96.0),
			Vector2(58.0, 224.0),
			Vector2(302.0, 224.0),
		]
		var pick := flanks[index % flanks.size()]
		if pick.distance_to(player_pos) >= 115.0:
			return pick

	# Live Bumpers spawn comfortably in mid-arena bounce lanes
	if etype == "rune_totem" or etype == "temple_bell":
		var lane_x := 112.0 if (index % 2 == 0) else 248.0
		if total == 1:
			lane_x = 180.0
		var lane_y := 250.0 if player_pos.y > 320.0 else 390.0
		var cand := Vector2(lane_x + randf_range(-20.0, 20.0), lane_y + randf_range(-28.0, 28.0))
		if cand.distance_to(player_pos) >= 110.0:
			return cand

	if _arena != null and _arena.has_method("get_safe_spawn_point"):
		return _arena.call("get_safe_spawn_point", 125.0, player_pos)

	# Clean fallback if arena lacks helper
	for _attempt in range(20):
		var cand := Vector2(randf_range(50.0, 310.0), randf_range(84.0, 560.0))
		if cand.distance_to(player_pos) >= 120.0:
			return cand
	return Vector2(180.0, 140.0)
