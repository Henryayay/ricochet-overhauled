extends Node

var _failures: Array[String] = []
var _checks_run: int = 0


func _assert(cond: bool, msg: String) -> void:
	_checks_run += 1
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _approx(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var save_path := MetaManager.SAVE_PATH
	var had_save := FileAccess.file_exists(save_path)
	var backup_text := ""
	if had_save:
		var rf := FileAccess.open(save_path, FileAccess.READ)
		if rf != null:
			backup_text = rf.get_as_text()
			rf.close()

	_test_meta_economy()
	_test_run_progression()
	_test_enemy_combat_and_lethality()
	await _test_randomiser_and_arena()

	# Wait one frame for queue_free cleanup before quitting
	await get_tree().process_frame

	# Restore original user save cleanly
	if had_save:
		var wf := FileAccess.open(save_path, FileAccess.WRITE)
		if wf != null:
			wf.store_string(backup_text)
			wf.close()
	elif FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	_assert(_checks_run >= 25, "Expected >=25 checks to actually execute, ran %d" % _checks_run)

	if _failures.is_empty():
		print("ALL %d REBALANCE & RANDOMISER CHECKS PASSED" % _checks_run)
		get_tree().quit(0)
	else:
		printerr("FAILED CHECKS (%d / %d):" % [_failures.size(), _checks_run])
		for f in _failures:
			printerr("  - " + f)
		get_tree().quit(1)


func _test_meta_economy() -> void:
	MetaManager._init_empty_town()
	MetaManager.relic_shards = 2000
	MetaManager.blueprints = 20
	MetaManager.best_wave = 10

	var expected_tp: Array[float] = [0.0, 1.0, 2.0, 3.5, 5.5, 8.0]
	_assert(MetaManager.TIER_POWER == expected_tp, "TIER_POWER flattened curve mismatch")
	_assert(_approx(MetaManager.get_elite_blueprint_chance(), 0.10), "Base Elite BP chance should be 0.10")

	var cost0 := MetaManager.get_build_cost("forge")
	_assert(cost0 == 45, "Forge base cost should be 45, got %d" % cost0)
	_assert(MetaManager.build_at_tile("forge", Vector2i(8, 8)), "Build first forge T1")
	_assert(MetaManager.build_at_tile("forge", Vector2i(9, 8)), "Build second forge T1")
	var cost_before_merge := MetaManager.get_build_cost("forge")

	var saved_shards := MetaManager.relic_shards
	MetaManager.relic_shards = 44
	var fail_res := MetaManager.merge_tiles(Vector2i(8, 8), Vector2i(9, 8))
	_assert(not bool(fail_res.get("ok", false)) and str(fail_res.get("reason", "")) == "insufficient_shards", "T1->T2 merge must enforce 45 SHD")

	MetaManager.relic_shards = saved_shards
	var shd_before := MetaManager.relic_shards
	var ok_res := MetaManager.merge_tiles(Vector2i(8, 8), Vector2i(9, 8))
	_assert(bool(ok_res.get("ok", false)) and int(ok_res.get("tier", 0)) == 2, "T1->T2 merge succeeds with shards")
	_assert(MetaManager.relic_shards == shd_before - 45, "T1->T2 merge deducts 45 SHD")

	var cost_after_merge := MetaManager.get_build_cost("forge")
	_assert(cost_after_merge == cost_before_merge, "Build cost must NOT decrease after merge (%d vs %d)" % [cost_after_merge, cost_before_merge])

	_assert(MetaManager.build_at_tile("forge", Vector2i(8, 8)), "Build forge T1 #3")
	_assert(MetaManager.build_at_tile("forge", Vector2i(8, 9)), "Build forge T1 #4")
	var ok_t2b := MetaManager.merge_tiles(Vector2i(8, 8), Vector2i(8, 9))
	_assert(bool(ok_t2b.get("ok", false)), "Second T2 forge succeeds")

	MetaManager.blueprints = 1
	var fail_bp := MetaManager.can_merge_tiles(Vector2i(9, 8), Vector2i(8, 9))
	_assert(not bool(fail_bp.get("ok", false)) and str(fail_bp.get("reason", "")) == "insufficient_blueprints", "T2->T3 must require 2 BP")
	MetaManager.blueprints = 5
	var shd2 := MetaManager.relic_shards
	var ok_t3 := MetaManager.merge_tiles(Vector2i(9, 8), Vector2i(8, 9))
	_assert(bool(ok_t3.get("ok", false)) and int(ok_t3.get("tier", 0)) == 3, "T2->T3 succeeds with Shards+BP")
	_assert(MetaManager.relic_shards == shd2 - 130 and MetaManager.blueprints == 3, "T2->T3 deducts 130 SHD + 2 BP")

	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 2}
	_assert(MetaManager.get_max_rune_slots() == 3 and not MetaManager.are_rare_runes_unlocked(), "Apothecary T2 should NOT unlock 4th slot or Rare Runes")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 3}
	_assert(MetaManager.get_max_rune_slots() == 4 and MetaManager.are_rare_runes_unlocked() and not MetaManager.are_apex_hybrids_unlocked(), "Apothecary T3 unlocks 4th slot+Rare but NOT Apex")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 4}
	_assert(MetaManager.are_apex_hybrids_unlocked() and MetaManager.get_max_rune_slots() == 4, "Apothecary T4 unlocks Apex Hybrids")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 5}
	_assert(MetaManager.get_max_rune_slots() == 5, "Apothecary T5 unlocks 5th Rune slot")

	MetaManager.town_buildings["11,10"] = {"type": "church", "tier": 3}
	_assert(not MetaManager.has_blood_shield_perk(), "Church T3 should NOT unlock Blood Shield")
	MetaManager.town_buildings["11,10"] = {"type": "church", "tier": 4}
	_assert(MetaManager.has_blood_shield_perk(), "Church T4 unlocks Blood Shield")
	MetaManager.town_buildings["12,10"] = {"type": "market", "tier": 3}
	_assert(_approx(MetaManager.get_elite_blueprint_chance(), 0.16), "Market T3 Elite BP chance should be 0.16")


func _test_run_progression() -> void:
	MetaManager._init_empty_town()
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 4}
	RunManager.start_run("kip")

	var xp1 := RunManager._calc_xp_needed(1)
	var xp5 := RunManager._calc_xp_needed(5)
	_assert(_approx(xp1, 45.0), "Lv1->2 XP should be 45, got %f" % xp1)
	_assert(xp5 > 200.0, "Lv5 XP curve should be steeper (>200), got %f" % xp5)
	_assert(_approx(RunManager.get_charge_multiplier(3), 2.10), "Charge T3 mult should be 2.10")

	RunManager.add_or_upgrade_rune("crimson_fang")
	RunManager.add_or_upgrade_rune("crimson_fang")
	RunManager.add_or_upgrade_rune("crimson_fang")
	RunManager.add_or_upgrade_rune("ember_brand")
	RunManager.add_or_upgrade_rune("ember_brand")
	RunManager.add_or_upgrade_rune("ember_brand")
	_assert(RunManager.get_used_rune_slots() == 2, "Before evo, 2 runes occupy 2 slots")
	_assert(RunManager.execute_fusion("hemo_pyre"), "Forge Hemopyre Tier-1")
	_assert(RunManager.get_used_rune_slots() == 1 and RunManager.get_free_rune_slots() == 3, "Hemopyre occupies 1 Rune slot (4 max -> 3 free)")

	RunManager.add_or_upgrade_rune("vampiric_rune")
	RunManager.add_or_upgrade_rune("vampiric_rune")
	RunManager.add_or_upgrade_rune("vampiric_rune")
	RunManager.add_or_upgrade_rune("executioner_brand")
	RunManager.add_or_upgrade_rune("executioner_brand")
	RunManager.add_or_upgrade_rune("executioner_brand")
	_assert(RunManager.execute_fusion("reaper_oath"), "Forge Reaper's Oath Tier-1")
	_assert(RunManager.get_used_rune_slots() == 2, "Two Tier-1 Evolutions occupy 2 Rune slots")
	_assert(RunManager.execute_fusion("crimson_sovereign"), "Forge Crimson Sovereign Apex")
	_assert(RunManager.get_used_rune_slots() == 1, "Apex Hybrid occupies 1 Rune slot")
	_assert(RunManager.get_max_charge_tier() == 4, "Crimson Sovereign unlocks Charge T4")


func _test_enemy_combat_and_lethality() -> void:
	MetaManager._init_empty_town()
	RunManager.start_run("kip")

	var e5 := ShadowBat.new()
	e5.wave_number = 5
	_assert(_approx(e5.get_depth_cadence_multiplier(), 1.0), "F5 cadence mult = 1.0")
	_assert(_approx(e5.get_depth_bullet_speed_multiplier(), 1.0), "F5 bullet speed mult = 1.0")

	var e20 := ShadowBat.new()
	e20.wave_number = 20
	_assert(_approx(e20.get_depth_cadence_multiplier(), 0.65, 0.02), "F20 cadence mult ~0.65, got %f" % e20.get_depth_cadence_multiplier())
	_assert(_approx(e20.get_depth_bullet_speed_multiplier(), 1.25, 0.02), "F20 bullet speed mult ~1.25, got %f" % e20.get_depth_bullet_speed_multiplier())

	var dummy := BaseEnemy.new()
	dummy.max_hp = 50000.0
	dummy.hp = 50000.0
	var direct_crits := 0
	for _i in range(50):
		var r := dummy.take_hit(20.0, Vector2.UP, "weapon", false, 0.0, 1, false)
		if bool(r.get("crit", false)):
			direct_crits += 1
	_assert(direct_crits == 0, "Direct non-flank hits must NEVER random crit (got %d)" % direct_crits)

	var bank_crits := 0
	for _i in range(50):
		var r := dummy.take_hit(20.0, Vector2.UP, "weapon", false, 0.0, 1, true)
		if bool(r.get("crit", false)):
			bank_crits += 1
	_assert(bank_crits >= 10, "Bank Shots should crit reliably (got %d/50)" % bank_crits)

	var dual := ShieldSlime.new()
	dual.wave_number = 15
	dual.make_elite("armored", "bullet_wall")
	_assert(dual.has_affix("armored") and dual.has_affix("bullet_wall"), "Dual-affix elite must register both affixes")
	_assert(not dual.guaranteed_fusion_core and _approx(dual.fusion_core_drop_chance, 0.15), "Normal Elite should NOT guarantee Fusion Core")

	e5.free()
	e20.free()
	dummy.free()
	dual.free()


func _test_randomiser_and_arena() -> void:
	MetaManager._init_empty_town()
	RunManager.start_run("kip")

	var arena := Sector1Dungeon.new()
	var entities := Node2D.new()
	var spawner := WaveSpawner.new()
	get_tree().root.add_child(arena)
	get_tree().root.add_child(entities)
	get_tree().root.add_child(spawner)
	spawner.setup(arena, entities, null)

	var prev_layout := ""
	var prev_event := ""
	var event_count := 0
	var simulated_floors := 100

	for f in range(1, simulated_floors + 1):
		spawner.start_wave(f)
		var lay := spawner.get_current_layout_id()
		var ev := spawner.get_current_event_id()
		if f == 1 or f % 5 == 0:
			_assert(lay == "classic_crypt", "F%d must use classic_crypt, got %s" % [f, lay])
			_assert(ev == "", "F%d must not roll Special Floor Event, got %s" % [f, ev])
		else:
			if prev_layout != "classic_crypt" and prev_layout != "":
				_assert(lay != prev_layout, "Consecutive non-boss floors repeated layout %s at F%d" % [lay, f])
		if ev != "":
			_assert(f >= 3 and prev_event == "", "Special event cannot trigger back-to-back or <F3 (F%d)" % f)
			event_count += 1

		for _s in range(6):
			var pt: Vector2 = arena.call("get_safe_spawn_point", 100.0, Vector2(180.0, 490.0))
			for bpos in arena._layout_bumper_positions:
				_assert(pt.distance_to(bpos) >= 40.0, "Spawn point overlapped layout bumper on F%d" % f)

		prev_layout = lay
		prev_event = ev
		spawner.clear_all_enemies_and_bullets()

	_assert(event_count >= 6 and event_count <= 35, "Expected ~10-30 special events over 100 floors, got %d" % event_count)

	spawner.queue_free()
	entities.queue_free()
	arena.queue_free()
	await get_tree().process_frame
