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
	_test_kinetic_alchemy_aspects()
	_test_rare_rune_weighting()
	_test_enemy_combat_and_lethality()
	await _test_bosses_shotgun_and_altar()
	await _test_randomiser_and_arena()
	await _test_zone_2_expansion()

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

	_assert(MetaManager.are_rare_runes_unlocked(), "Rare Runes must be available from Run 1 (T0)")
	_assert(_approx(MetaManager.get_rare_rune_weight(), 0.15), "Apothecary T0 rare rune weight should be 0.15")
	_assert(_approx(MetaManager.get_evolution_pair_chance(), 0.25), "Apothecary T0 evo pair chance should be 0.25")
	_assert(MetaManager.get_max_rune_slots() == 3, "Apothecary T0 starts with 3 Rune slots")

	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 1}
	_assert(_approx(MetaManager.get_rare_rune_weight(), 0.25) and _approx(MetaManager.get_evolution_pair_chance(), 0.32), "Apothecary T1 rare weight 0.25 / evo pair 0.32")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 2}
	_assert(MetaManager.get_max_rune_slots() == 3 and MetaManager.are_rare_runes_unlocked(), "Apothecary T2 keeps 3 slots")
	_assert(_approx(MetaManager.get_rare_rune_weight(), 0.38) and _approx(MetaManager.get_evolution_pair_chance(), 0.40), "Apothecary T2 rare weight 0.38 / evo pair 0.40")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 3}
	_assert(MetaManager.get_max_rune_slots() == 4 and not MetaManager.are_apex_hybrids_unlocked(), "Apothecary T3 unlocks 4th slot but NOT Apex")
	_assert(_approx(MetaManager.get_rare_rune_weight(), 0.55) and _approx(MetaManager.get_evolution_pair_chance(), 0.48), "Apothecary T3 rare weight 0.55 / evo pair 0.48")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 4}
	_assert(MetaManager.are_apex_hybrids_unlocked() and MetaManager.get_max_rune_slots() == 4, "Apothecary T4 unlocks Apex Hybrids")
	_assert(_approx(MetaManager.get_rare_rune_weight(), 0.75) and _approx(MetaManager.get_evolution_pair_chance(), 0.56), "Apothecary T4 rare weight 0.75 / evo pair 0.56")
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 5}
	_assert(MetaManager.get_max_rune_slots() == 5, "Apothecary T5 unlocks 5th Rune slot")
	_assert(_approx(MetaManager.get_rare_rune_weight(), 1.00) and _approx(MetaManager.get_evolution_pair_chance(), 0.65), "Apothecary T5 rare weight 1.00 / evo pair 0.65")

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


func _test_kinetic_alchemy_aspects() -> void:
	MetaManager._init_empty_town()
	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 4}
	RunManager.start_run("kip")

	# 1. Every Trait must map to one of the 4 Aspects & expose concise copy
	var valid_aspects := ["crimson", "volt", "prism", "abyss"]
	for t in DataRegistry.get_all_traits():
		_assert(valid_aspects.has(t.aspect), "Trait %s has invalid aspect: %s" % [t.id, t.aspect])
		for lv in [1, 2, 3]:
			var info := DataRegistry.get_trait_concise(t.id, lv)
			_assert(str(info.get("how", "")) != "" and str(info.get("highlight", "")) != "", "Trait %s lv%d concise copy missing" % [t.id, lv])
	for f in DataRegistry.get_all_fusions():
		_assert(DataRegistry.get_fusion_concise(f.id) != "", "Fusion %s concise copy missing" % f.id)

	# 2. Aspect Pip Counting & Tier I (3+) / Tier II (6+) Thresholds + Fused Trait Retention
	RunManager.add_or_upgrade_rune("crimson_fang")
	RunManager.add_or_upgrade_rune("crimson_fang")
	RunManager.add_or_upgrade_rune("crimson_fang") # 3 crimson pips -> Tier I
	_assert(int(RunManager.get_aspect_counts().get("crimson", 0)) == 3, "3x Lv.1-3 crimson_fang = 3 Crimson pips")
	_assert(RunManager.get_aspect_tier("crimson") == 1, "3 Crimson pips unlocks Tier I")
	_assert(_approx(RunManager.get_crimson_multi_status_bonus(), 0.18), "Crimson Tier I multi-status bonus = 0.18")

	RunManager.add_or_upgrade_rune("ember_brand")
	RunManager.add_or_upgrade_rune("ember_brand")
	RunManager.add_or_upgrade_rune("ember_brand") # +3 = 6 crimson pips -> Tier II
	_assert(RunManager.get_aspect_tier("crimson") == 2, "6 Crimson pips unlocks Tier II")
	_assert(_approx(RunManager.get_crimson_multi_status_bonus(), 0.30), "Crimson Tier II multi-status bonus = 0.30")

	_assert(RunManager.execute_fusion("hemo_pyre"), "Forge Hemopyre for aspect retention check")
	_assert(int(RunManager.get_aspect_counts().get("crimson", 0)) == 6, "Retained fused Lv.3 traits preserve 6 Crimson pips")

	# 3. Executioner's Toll Lv.2+ floor-capped Elite reroll
	_assert(not RunManager.try_grant_elite_reroll(), "Cannot grant elite reroll without Executioner's Toll Lv.2+")
	RunManager.add_or_upgrade_passive("executioner_toll")
	_assert(not RunManager.try_grant_elite_reroll(), "Executioner's Toll Lv.1 does not grant elite reroll")
	RunManager.add_or_upgrade_passive("executioner_toll")
	var rr_before := RunManager.rerolls_left
	_assert(RunManager.try_grant_elite_reroll() and RunManager.rerolls_left == rr_before + 1, "Executioner's Toll Lv.2 grants +1 elite reroll")
	_assert(not RunManager.try_grant_elite_reroll(), "Elite reroll capped at 1 per floor")
	RunManager.wave_started.emit(2, 0, true)
	_assert(RunManager.try_grant_elite_reroll(), "New floor resets elite reroll cap")


func _test_rare_rune_weighting() -> void:
	seed(42)
	MetaManager._init_empty_town()
	RunManager.start_run("kip")

	var draft := DraftOverlay.new()
	var avail_runes := DataRegistry.get_available_runes(MetaManager.are_rare_runes_unlocked())
	_assert(avail_runes.size() == 14, "All 14 Runes including 6 Rare Runes must be available at T0, got %d" % avail_runes.size())

	var vamp := DataRegistry.get_trait("vampiric_rune")
	var fang := DataRegistry.get_trait("crimson_fang")
	_assert(_approx(draft._get_rune_draft_weight(vamp, 0.15), 0.15), "Rare Rune weight at T0 should be 0.15")
	_assert(_approx(draft._get_rune_draft_weight(fang, 0.15), 1.0), "Standard Rune weight should be 1.0")
	_assert(_approx(draft._get_rune_draft_weight(vamp, 1.00), 1.0), "Rare Rune weight at T5 should equal standard (1.0)")

	var rare_first_t0 := 0
	var rare_first_t5 := 0
	var trials := 600
	for _i in range(trials):
		var ord_t0: Array[TraitData] = draft._build_weighted_rune_order(avail_runes, 0.15)
		if not ord_t0.is_empty() and ord_t0[0].is_rare:
			rare_first_t0 += 1
		var ord_t5: Array[TraitData] = draft._build_weighted_rune_order(avail_runes, 1.00)
		if not ord_t5.is_empty() and ord_t5[0].is_rare:
			rare_first_t5 += 1

	_assert(rare_first_t0 > 0 and rare_first_t0 < 110, "T0 first-pick Rare count over 600 rolls (6/14 Rare pool @ 0.15) should be >0 and <110, got %d" % rare_first_t0)
	_assert(rare_first_t5 >= 210 and rare_first_t5 <= 305, "T5 first-pick Rare count over 600 rolls should be ~43%% (210-305), got %d" % rare_first_t5)

	# Verify Rare-only partner scaling (owning vampiric_rune does not bypass rare_weight for executioner_brand)
	RunManager.add_or_upgrade_rune("vampiric_rune")
	var partner_seen_t0 := 0
	for _j in range(400):
		draft._generate_offers()
		for offer in draft._current_offers:
			if str(offer.get("kind", "")) == "trait":
				var td: TraitData = offer.get("trait", null)
				if td != null and (td.id == "executioner_brand" or td.id == "abyssal_resonance"):
					partner_seen_t0 += 1

	MetaManager.town_buildings["10,10"] = {"type": "apothecary", "tier": 5}
	var partner_seen_t5 := 0
	for _k in range(400):
		draft._generate_offers()
		for offer in draft._current_offers:
			if str(offer.get("kind", "")) == "trait":
				var td: TraitData = offer.get("trait", null)
				if td != null and (td.id == "executioner_brand" or td.id == "abyssal_resonance"):
					partner_seen_t5 += 1

	_assert(partner_seen_t0 > 0 and partner_seen_t0 < 80, "T0 Rare-only Evo partner offer rate should stay low (<20%%), got %d/400" % partner_seen_t0)
	_assert(partner_seen_t5 > 200, "T5 Rare Evo partner offer rate should exceed 50%%, got %d/400" % partner_seen_t5)

	draft.free()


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


func _test_bosses_shotgun_and_altar() -> void:
	MetaManager._init_empty_town()
	RunManager.start_run("bramble")

	# 1. Puffer-Shroom reduced HP curve (~50% lighter than old 50 + 14*wave)
	var shroom := PufferShroom.new()
	shroom.wave_number = 6
	shroom._configure_stats()
	var sniper := LanternEye.new()
	sniper.wave_number = 6
	sniper._configure_stats()
	_assert(_approx(shroom.max_hp, 28.0 + 6.0 * 6.5), "Puffer-Shroom W6 base HP should be 67.0, got %f" % shroom.max_hp)
	_assert(shroom.max_hp < sniper.max_hp, "Spiky Puffer-Shroom must have strictly less HP than Lantern-Eye sniper")
	var reg_shroom := DataRegistry.get_enemy("puffer_shroom")
	_assert(reg_shroom != null and _approx(reg_shroom.base_hp, 28.0) and _approx(reg_shroom.hp_per_wave, 6.5), "DataRegistry Puffer-Shroom HP synced")
	shroom.free()
	sniper.free()

	# 2. Torin Cinder Blunderbuss balanced buff checks
	var torin := DataRegistry.get_hero("bramble")
	_assert(torin != null and _approx(torin.base_weapon_damage, 62.0), "Torin base weapon damage should be 62.0")
	var pellet_t1 := KickbackFlakPellet.new()
	var pellet_t2 := KickbackFlakPellet.new()
	get_tree().root.add_child(pellet_t1)
	get_tree().root.add_child(pellet_t2)
	pellet_t1.setup(Vector2(180, 400), Vector2.UP, 22.0, 1, 125.0, false, false, 1)
	pellet_t2.setup(Vector2(180, 400), Vector2.UP, 22.0, 2, 230.0, true, false, 1)
	_assert(pellet_t1._swarmer_pierces_left == 0 and pellet_t2._swarmer_pierces_left == 1, "T2+ flak pellets gain 1 swarmer punch-through")
	_assert(pellet_t1._lifetime >= 0.52 and pellet_t2._lifetime >= 0.58, "Flak pellets have reach to complete wall-bank shots")
	pellet_t1.queue_free()
	pellet_t2.queue_free()

	# 3. Cursed Altar dark-fantasy pixel-art texture & prop setup
	var altar_tex := SpriteLibrary.get_tile_texture("cursed_altar")
	_assert(altar_tex != null and altar_tex.get_width() == 68 and altar_tex.get_height() == 68, "Cursed Altar 68x68 pixel-art texture must load")
	var arena := Sector1Dungeon.new()
	var entities := Node2D.new()
	get_tree().root.add_child(arena)
	get_tree().root.add_child(entities)
	var altar := arena.spawn_cursed_altar(Vector2(180.0, 320.0), entities)
	_assert(altar != null and altar.get("_tex") != null, "Spawned Cursed Altar prop must hold loaded pixel-art texture")

	# 4. Dread Ironlord (F5) Posture & Phase 2 Blood-Oath Awakening
	var ironlord := RoyalSlimeMiniboss.new()
	ironlord.setup_context(arena, entities, null, 5)
	entities.add_child(ironlord)
	ironlord.facing_dir = Vector2.DOWN
	_assert(ironlord.shard_value == 20 and ironlord.guaranteed_fusion_core, "Dread Ironlord loot budget locked")
	# Two uncharged T0 frontal pellets must NOT instantly shatter Boss Posture!
	ironlord.take_hit(20.0, Vector2.UP, "weapon", false, 0.0, 0, false)
	ironlord.take_hit(20.0, Vector2.UP, "weapon", false, 0.0, 0, false)
	_assert(ironlord.shield_cracked_timer <= 0.0 and ironlord.boss_posture_damage > 0.0, "Boss greatshield must resist 2 casual T0 frontal pokes via Posture")
	# Rear weak-spot hit bypasses front shield for 2.0x+ crit!
	var rear_res := ironlord.take_hit(40.0, Vector2.DOWN, "weapon", false, 0.0, 1, true)
	_assert(bool(rear_res.get("crit", false)) and float(rear_res.get("actual_damage", 0.0)) >= 85.0, "Rear bank shot on Dread Ironlord must score 2.0x+ weak-spot crit")
	# Heavy T3 strikes break Boss Posture!
	ironlord.take_hit(40.0, Vector2.UP, "weapon", true, 0.0, 3, true)
	ironlord.take_hit(40.0, Vector2.UP, "weapon", true, 0.0, 3, true)
	_assert(ironlord.shield_cracked_timer > 0.0, "Sustained heavy charged strikes must trigger Boss Posture Break")
	# Push below 55% HP -> Phase 2 Blood Oath Unsealed
	ironlord.hp = ironlord.max_hp * 0.56
	ironlord.take_hit(ironlord.max_hp * 0.12, Vector2.DOWN, "weapon", false, 0.0, 2, true)
	_assert(ironlord._phase == 2, "Dread Ironlord must awaken Phase 2 below 55% HP")
	ironlord.queue_free()

	# 5. The Obsidian Warden (F10) 3-Phase Escalation & Aegis Prism Shatter Stun
	var warden := CrystalWardenBoss.new()
	warden.setup_context(arena, entities, null, 10)
	entities.add_child(warden)
	warden.facing_dir = Vector2.DOWN
	_assert(warden.shard_value == 55 and warden.guaranteed_fusion_core, "Obsidian Warden loot budget locked")
	warden.hp = warden.max_hp * 0.63
	warden.take_hit(warden.max_hp * 0.08, Vector2.DOWN, "weapon", false, 0.0, 2, true)
	_assert(warden._phase == 2 and warden._count_living_prisms() == 2, "Obsidian Warden Phase 2 must deploy 2 Aegis Prisms")
	_assert(_approx(warden.boss_aegis_shield_mult, 0.45), "Living Aegis Prisms fortify non-crit damage to 0.45x")
	for prism in warden._aegis_prisms.duplicate():
		if is_instance_valid(prism):
			_assert(prism.is_bumper and prism.contact_damage == 0 and prism.shard_value == 0, "Aegis Prisms must be safe 0-loot ricochet bumpers")
			prism.take_hit(9999.0, Vector2.UP, "weapon", true, 0.0, 3, true)
	warden._sync_aegis_prism_ward()
	_assert(warden._state == CrystalWardenBoss.WardenState.OVERHEAT_STUN and _approx(warden.boss_aegis_shield_mult, 1.0), "Shattering both Aegis Prisms must trigger Overheat Stun")
	warden.hp = warden.max_hp * 0.29
	warden.take_hit(warden.max_hp * 0.08, Vector2.DOWN, "weapon", false, 0.0, 2, true)
	_assert(warden._phase == 3, "Obsidian Warden must enter Phase 3 Eclipse Core below 28% HP")

	warden.queue_free()
	entities.queue_free()
	arena.queue_free()
	await get_tree().process_frame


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


func _test_zone_2_expansion() -> void:
	MetaManager._init_empty_town()
	MetaManager.debug_unlock_zone_2 = false

	# 1. DataRegistry Zone 2 roster, sector, runes, passives, evolutions & apex checks
	_assert(DataRegistry.get_all_runes().size() == 14, "Expected 14 total Runes after Zone 2, got %d" % DataRegistry.get_all_runes().size())
	_assert(DataRegistry.get_all_passives().size() == 12, "Expected 12 total Passives after Zone 2, got %d" % DataRegistry.get_all_passives().size())
	_assert(DataRegistry.get_tier1_evolutions().size() == 13, "Expected 13 Tier-1 Evolutions, got %d" % DataRegistry.get_tier1_evolutions().size())
	_assert(DataRegistry.get_tier2_apex_hybrids().size() == 6, "Expected 6 Tier-2 Apex Hybrids, got %d" % DataRegistry.get_tier2_apex_hybrids().size())
	var s2 := DataRegistry.get_sector("sector_2")
	_assert(s2 != null and s2.id == "sector_2", "Sector 2 Sunken Temple must be registered")
	for eid in ["jade_crane", "censer_toad", "stone_shishi", "temple_bell", "armored_koi", "basalt_snapper", "leviathan_sluice"]:
		_assert(DataRegistry.get_enemy(eid) != null, "Zone 2 enemy %s must be registered" % eid)
		var eframes := SpriteLibrary.get_enemy_frames(eid)
		_assert(eframes != null and eframes.has_animation("idle"), "SpriteLibrary enemy frames for %s must load" % eid)

	# 2. SpriteLibrary Zone 2 arena props, backdrop & icons
	var z2_bg := SpriteLibrary.get_background_texture("sector2_arena")
	_assert(z2_bg != null and z2_bg.get_width() == 720 and z2_bg.get_height() == 1280, "Zone 2 720x1280 backdrop must load")
	var pillar_tex := SpriteLibrary.get_tile_frame("pillar_z2", 0)
	var shrine_tex := SpriteLibrary.get_tile_texture("sunken_shrine_altar")
	var seg_tex := SpriteLibrary.get_tile_frame("leviathan_segment", 0)
	_assert(pillar_tex != null and shrine_tex != null and seg_tex != null, "Zone 2 pillar/shrine/dragon textures must load")
	for ic in ["tidal_crest", "maelstrom_core", "current_rider", "riptide_crusher", "leviathan_maelstrom", "sovereign_of_the_deep"]:
		var itex := SpriteLibrary.get_trait_icon(ic)
		_assert(itex != null and itex.get_width() == 24 and itex.get_height() == 24, "Zone 2 icon %s (24x24) must load" % ic)

	# 3. MetaManager v4 unlock gate, cross-town bonuses, BP Transmute & Rare Pin
	_assert(not MetaManager.can_unlock_zone_2(), "Fresh save cannot unlock Zone 2")
	MetaManager.best_wave = 10
	MetaManager.town_buildings["8,8"] = {"type": "forge", "tier": 3}
	MetaManager.town_buildings["9,8"] = {"type": "bakery", "tier": 3}
	_assert(not MetaManager.can_unlock_zone_2(), "Zone 2 unlock requires 3x T3+ Zone 1 trades, not 2")
	MetaManager.town_buildings["10,8"] = {"type": "market", "tier": 3}
	_assert(MetaManager.can_unlock_zone_2(), "Zone 2 unlocks cleanly after F10 + 3x T3 Zone 1 trades")

	MetaManager.relic_shards = 1500
	MetaManager.blueprints = 10
	_assert(MetaManager.switch_zone("zone_2"), "Switching to Yunshui Cloister succeeds")
	_assert(MetaManager.build_at_tile("reef_mason", Vector2i(8, 8)), "Build Zone 2 Stonecarver Kiln")
	MetaManager.town_buildings["9,8"] = {"type": "dredger_market", "tier": 3}
	MetaManager.town_buildings["10,8"] = {"type": "pearl_alchemist", "tier": 4}
	_assert(MetaManager.get_bank_base_bonus() > 0.0 and MetaManager.get_damage_bonus() > 0.0, "Cross-town Zone 1 Forge + Zone 2 Kiln stack globally")
	_assert(MetaManager.is_rare_pin_unlocked() and MetaManager.is_bp_transmute_unlocked(), "Dredger Market T3 unlocks Rare Pin & BP Transmute")
	var bp_before := MetaManager.blueprints
	_assert(MetaManager.transmute_blueprint() and MetaManager.blueprints == bp_before + 1, "BP Transmute converts 120 SHD -> 1 BP")

	# 4. Sector2SunkenTemple aqueduct water, rising/sinking pillars & Zone 2 WaveSpawner + Bosses
	var arena2 := Sector2SunkenTemple.new()
	var entities2 := Node2D.new()
	var spawner2 := WaveSpawner.new()
	get_tree().root.add_child(arena2)
	get_tree().root.add_child(entities2)
	get_tree().root.add_child(spawner2)
	spawner2.setup(arena2, entities2, null)

	_assert(arena2.is_point_in_water(Vector2(84.0, 300.0)), "West Dragon Canal must be water")
	_assert(arena2.is_point_in_water(Vector2(276.0, 300.0)), "East Dragon Canal must be water")
	_assert(arena2.is_point_in_water(Vector2(130.0, 100.0)), "North Dragon-Spout Feeder must be water")
	_assert(not arena2.is_point_in_water(Vector2(180.0, 138.0)), "Upper dry courtyard stone must NOT be water")
	_assert(not arena2.is_point_in_water(Vector2(180.0, 312.0)), "Dry center Bagua platform must NOT be water")
	_assert(arena2.is_point_in_water(Vector2(224.0, 312.0)), "Bagua annular moat must be water")
	_assert(arena2.get_water_flow_vector(Vector2(84.0, 300.0)).y > 0.5, "Canal flow vector points downstream")
	_assert(arena2.is_point_on_bagua_pad(Vector2(180.0, 312.0)), "Center Bagua medallion pad detected")
	_assert(arena2.is_bagua_ready() and arena2.consume_bagua_resonance(), "Bagua Bank-Shot pad triggers once when ready")
	_assert(not arena2.is_bagua_ready() and not arena2.consume_bagua_resonance(), "Bagua pad enters cooldown after consumption")
	arena2._surge_timer = 2.0
	_assert(arena2.get_tidal_surge_state() == "calm", "Surge state calm at t=2s")
	arena2._surge_timer = 9.0
	_assert(arena2.get_tidal_surge_state() == "telegraph", "Surge state telegraph at t=9s")
	arena2._surge_timer = 11.0
	_assert(arena2.get_tidal_surge_state() == "surging", "Surge state surging at t=11s")
	var lname := arena2.apply_arena_layout("dragon_gates")
	_assert(lname == "Dragon Sluice Gates" and arena2._layout_bumper_positions.size() == 4, "Dragon Sluice Gates spawns 4 Tidal Pillars")

	RunManager.start_run("kip")
	spawner2.start_wave(1)
	_assert(spawner2.get_current_layout_id() == "aqueduct_courtyard", "Zone 2 F1 uses aqueduct_courtyard")
	spawner2.clear_all_enemies_and_bullets()

	spawner2.start_wave(5)
	var found_xuanwu := false
	for e in spawner2.active_enemies:
		if is_instance_valid(e) and e.enemy_id == "basalt_snapper":
			found_xuanwu = true
			break
	_assert(found_xuanwu, "Zone 2 W5 must spawn Xuanwu, Basalt Tortoise mini-boss")
	spawner2.clear_all_enemies_and_bullets()

	spawner2.start_wave(10)
	var found_dragon := false
	for e in spawner2.active_enemies:
		if is_instance_valid(e) and e.enemy_id == "leviathan_sluice":
			found_dragon = true
			_assert((e as LeviathanSluiceBoss)._body_segments.size() == 4 and is_instance_valid((e as LeviathanSluiceBoss)._tail_core), "Ao-Run spawns 4 dragon segments + tail pearl core")
			break
	_assert(found_dragon, "Zone 2 W10 must spawn Ao-Run, Jade Water-Dragon boss")

	RunManager.apex_hybrids.append("sovereign_of_the_deep")
	_assert(RunManager.get_max_charge_tier() == 4, "Sovereign of the Deep unlocks Charge Tier 4")

	spawner2.clear_all_enemies_and_bullets()
	spawner2.queue_free()
	entities2.queue_free()
	arena2.queue_free()
	await get_tree().process_frame
