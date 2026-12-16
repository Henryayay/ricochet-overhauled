extends Node

signal run_started(hero_id: String)
signal wave_started(wave: int, total_waves: int, is_endless: bool)
signal wave_cleared(wave: int)
signal xp_changed(current_xp: float, xp_needed: float, level: int)
signal hp_changed(current_hp: int, max_hp: int)
signal relic_shards_changed(run_shards: int)
signal blueprints_changed(run_blueprints: int)
signal level_up_requested(new_level: int)
signal fusion_core_picked_up()
signal traits_changed()
signal evolution_forged(fusion_id: String, tier: int)
signal boss_hp_changed(boss_name: String, current_hp: float, max_hp: float, active: bool)
signal boss_banner_requested(title: String, subtitle: String, accent_color: Color)
signal run_ended(victory: bool, wave_reached: int, run_shards: int, run_grimoires: int)
signal floor_modifiers_changed(wave: int, layout_name: String, theme_name: String, event_id: String, event_title: String)
signal debug_command(cmd: String, arg: Variant)

const MAX_TRAIT_SLOTS := 4 # Legacy fallback constant
const TOTAL_SECTOR_WAVES := 10

const GLASS_FANG_MULT: Array[float] = [1.0, 1.18, 1.32, 1.48]
const RICOCHET_TIER_BONUS: Array[float] = [0.0, 0.12, 0.24, 0.38]
const DEADEYE_CRIT_DMG: Array[float] = [0.0, 0.18, 0.36, 0.55]
const IRON_SPURS_RAM: Array[float] = [0.0, 0.18, 0.36, 0.55]
const TOLL_ELITE_MULT: Array[float] = [1.0, 1.12, 1.24, 1.38]
const TOLL_SHARD_MULT: Array[float] = [1.0, 1.10, 1.20, 1.32]
const CHALICE_KILL_THRESHOLDS: Array[int] = [0, 36, 28, 22]

var is_run_active: bool = false
var current_hero_id: String = "kip"
var current_wave: int = 0
var total_waves: int = TOTAL_SECTOR_WAVES
var is_endless: bool = false
var active_floor_event: String = ""
var floor_loot_multiplier: float = 1.0

var level: int = 1
var current_xp: float = 0.0
var xp_needed: float = 35.0
var current_hp: int = 5
var max_hp: int = 5
var blood_shield_available: bool = false

var run_shards: int = 0
var run_blueprints: int = 0
var run_grimoires: int = 0
var enemies_slain: int = 0
var bank_shot_kills: int = 0
var fusions_triggered: int = 0

# Dual-Track Loadout (Ball x Pit)
var equipped_runes: Dictionary = {} # rune_id -> level (1..3)
var equipped_passives: Dictionary = {} # passive_id -> level (1..3)
var evolved_runes: Array[String] = [] # Active Tier-1 Evolution IDs (available to combine into Apex Hybrids)
var apex_hybrids: Array[String] = [] # Active Tier-2 Apex Hybrid IDs
var _fused_trait_levels: Dictionary = {} # Component rune IDs retained at Lv.3 after Tier-1 evolution
var _fused_evolutions: Array[String] = [] # Component Tier-1 Evolution IDs retained after Tier-2 Apex Hybrid

# Backward-compatible mirrors (kept synced automatically via _sync_legacy_collections)
var equipped_traits: Dictionary = {}
var active_fusions: Array[String] = []

var banished_traits: Array[String] = []
var rerolls_left: int = 1
var banishes_left: int = 0
var god_mode: bool = false
var _elite_reroll_granted_this_floor: bool = false


func _ready() -> void:
	if not wave_started.is_connected(_on_wave_started_reset_floor):
		wave_started.connect(_on_wave_started_reset_floor)


func _on_wave_started_reset_floor(_wave: int, _total: int, _endless: bool) -> void:
	_elite_reroll_granted_this_floor = false


func start_run(hero_id: String = "") -> void:
	if hero_id != "":
		current_hero_id = hero_id
	else:
		current_hero_id = MetaManager.selected_hero_id
	MetaManager.selected_hero_id = current_hero_id
	MetaManager.save_data()

	is_run_active = true
	current_wave = 0
	total_waves = 0
	is_endless = true
	active_floor_event = ""
	floor_loot_multiplier = 1.0

	level = 1
	current_xp = 0.0
	xp_needed = _calc_xp_needed(level)

	var hero := DataRegistry.get_hero(current_hero_id)
	max_hp = hero.base_hp + MetaManager.get_max_hp_bonus()
	current_hp = max_hp
	blood_shield_available = MetaManager.has_blood_shield_perk()

	run_shards = 0
	run_blueprints = 0
	run_grimoires = 0
	enemies_slain = 0
	bank_shot_kills = 0
	fusions_triggered = 0

	equipped_runes.clear()
	equipped_passives.clear()
	evolved_runes.clear()
	apex_hybrids.clear()
	_fused_trait_levels.clear()
	_fused_evolutions.clear()
	equipped_traits.clear()
	active_fusions.clear()
	banished_traits.clear()

	rerolls_left = MetaManager.get_starting_rerolls()
	banishes_left = MetaManager.get_starting_banishes()
	_elite_reroll_granted_this_floor = false

	VFXManager.set_base_time_scale(1.0)
	AudioManager.set_focus_muffle(false)

	run_started.emit(current_hero_id)
	hp_changed.emit(current_hp, max_hp)
	xp_changed.emit(current_xp, xp_needed, level)
	relic_shards_changed.emit(run_shards)
	blueprints_changed.emit(run_blueprints)
	traits_changed.emit()
	boss_hp_changed.emit("", 0.0, 1.0, false)


func end_run(victory: bool) -> void:
	if not is_run_active:
		return
	is_run_active = false
	VFXManager.set_base_time_scale(1.0)
	AudioManager.set_focus_muffle(false)
	if victory and not is_endless:
		run_grimoires += 2
	MetaManager.add_relic_shards(run_shards)
	MetaManager.add_blueprints(run_blueprints)
	MetaManager.add_grimoires(run_grimoires)
	MetaManager.record_run_result(current_wave)
	boss_hp_changed.emit("", 0.0, 1.0, false)
	run_ended.emit(victory, current_wave, run_shards, run_grimoires)


func start_endless_mode() -> void:
	is_endless = true
	is_run_active = true
	VFXManager.set_base_time_scale(1.0)
	AudioManager.set_focus_muffle(false)


func consume_blood_shield() -> bool:
	if not blood_shield_available:
		return false
	blood_shield_available = false
	return true


func _calc_xp_needed(for_level: int) -> float:
	return 45.0 + float(for_level - 1) * 32.0 + pow(float(maxi(for_level - 2, 0)), 1.35) * 14.0


func add_xp(amount: float) -> void:
	if not is_run_active or amount <= 0.0:
		return
	current_xp += amount * MetaManager.get_greed_multiplier() * floor_loot_multiplier
	var leveled := false
	while current_xp >= xp_needed:
		current_xp -= xp_needed
		level += 1
		xp_needed = _calc_xp_needed(level)
		leveled = true
	xp_changed.emit(current_xp, xp_needed, level)
	if leveled:
		AudioManager.play_level_up()
		level_up_requested.emit(level)


func add_run_shards(amount: int) -> void:
	if amount <= 0:
		return
	var mult: float = MetaManager.get_greed_multiplier() * get_shard_bonus_multiplier() * floor_loot_multiplier
	var scaled: int = maxi(1, int(round(float(amount) * mult)))
	run_shards += scaled
	relic_shards_changed.emit(run_shards)


func add_run_blueprints(amount: int) -> void:
	if amount <= 0:
		return
	run_blueprints += amount
	blueprints_changed.emit(run_blueprints)


func add_run_grimoires(amount: int) -> void:
	if amount <= 0:
		return
	run_grimoires += amount


func record_enemy_kill(was_bank_kill: bool = false) -> void:
	enemies_slain += 1
	if was_bank_kill:
		bank_shot_kills += 1


func notify_fusion_core_pickup() -> void:
	if not is_run_active:
		return
	fusion_core_picked_up.emit()


# ------------------------------------------------------------------------------
# Dual-Track Slot Getters (Dynamic from MetaManager Sanctuary)
# ------------------------------------------------------------------------------

func get_max_rune_slots() -> int:
	return MetaManager.get_max_rune_slots()


func get_used_rune_slots() -> int:
	return equipped_runes.size() + evolved_runes.size() + apex_hybrids.size()


func get_free_rune_slots() -> int:
	return maxi(0, get_max_rune_slots() - get_used_rune_slots())


func get_max_passive_slots() -> int:
	return MetaManager.get_max_passive_slots()


func get_used_passive_slots() -> int:
	return equipped_passives.size()


func get_free_passive_slots() -> int:
	return maxi(0, get_max_passive_slots() - equipped_passives.size())


# Legacy compat slot helpers
func get_used_slots() -> int:
	return get_used_rune_slots() + equipped_passives.size()


func get_free_slots() -> int:
	return get_free_rune_slots() + get_free_passive_slots()


# ------------------------------------------------------------------------------
# Rune, Passive, Evolution & Apex Hybrid Queries
# ------------------------------------------------------------------------------

func get_rune_level(rune_id: String) -> int:
	var eq_lv: int = int(equipped_runes.get(rune_id, 0))
	var fused_lv: int = int(_fused_trait_levels.get(rune_id, 0))
	return maxi(eq_lv, fused_lv)


func get_passive_level(passive_id: String) -> int:
	return int(equipped_passives.get(passive_id, 0))


func get_trait_level(trait_id: String) -> int:
	var rune_lv: int = get_rune_level(trait_id)
	var pass_lv: int = get_passive_level(trait_id)
	return maxi(rune_lv, pass_lv)


func has_evolution(id: String) -> bool:
	return evolved_runes.has(id) or _fused_evolutions.has(id)


func has_apex_hybrid(id: String) -> bool:
	return apex_hybrids.has(id)


func has_fusion(id: String) -> bool:
	return evolved_runes.has(id) or apex_hybrids.has(id) or _fused_evolutions.has(id)


func _sync_legacy_collections() -> void:
	equipped_traits.clear()
	for k in equipped_runes.keys():
		equipped_traits[k] = equipped_runes[k]
	for k in equipped_passives.keys():
		equipped_traits[k] = equipped_passives[k]

	active_fusions.clear()
	for id in evolved_runes:
		if not active_fusions.has(id):
			active_fusions.append(id)
	for id in _fused_evolutions:
		if not active_fusions.has(id):
			active_fusions.append(id)
	for id in apex_hybrids:
		if not active_fusions.has(id):
			active_fusions.append(id)


# ------------------------------------------------------------------------------
# Equipping, Upgrading, Banishing & Rerolling
# ------------------------------------------------------------------------------

func add_or_upgrade_rune(rune_id: String) -> bool:
	var data := DataRegistry.get_trait(rune_id)
	if data == null or data.kind != "rune":
		return false
	return add_or_upgrade_trait(rune_id)


func add_or_upgrade_passive(passive_id: String) -> bool:
	var data := DataRegistry.get_trait(passive_id)
	if data == null or data.kind != "passive":
		return false
	return add_or_upgrade_trait(passive_id)


func add_or_upgrade_trait(trait_id: String) -> bool:
	var data := DataRegistry.get_trait(trait_id)
	if data == null:
		return false
	if data.kind == "passive":
		if equipped_passives.has(trait_id):
			var cur: int = int(equipped_passives[trait_id])
			if cur >= data.max_level:
				return false
			equipped_passives[trait_id] = cur + 1
		else:
			if equipped_passives.size() >= get_max_passive_slots():
				return false
			equipped_passives[trait_id] = 1
			if trait_id == "glass_fang":
				max_hp = maxi(1, max_hp - 1)
				current_hp = mini(current_hp, max_hp)
				hp_changed.emit(current_hp, max_hp)
	else:
		if equipped_runes.has(trait_id):
			var cur: int = int(equipped_runes[trait_id])
			if cur >= data.max_level:
				return false
			equipped_runes[trait_id] = cur + 1
		else:
			if get_used_rune_slots() >= get_max_rune_slots():
				return false
			equipped_runes[trait_id] = 1
	_sync_legacy_collections()
	traits_changed.emit()
	return true


func banish_trait(trait_id: String) -> bool:
	if banishes_left <= 0 or banished_traits.has(trait_id):
		return false
	banishes_left -= 1
	banished_traits.append(trait_id)
	return true


func use_reroll() -> bool:
	if rerolls_left <= 0:
		return false
	rerolls_left -= 1
	return true


func try_grant_elite_reroll() -> bool:
	if not is_run_active or _elite_reroll_granted_this_floor:
		return false
	if get_passive_level("executioner_toll") < 2:
		return false
	_elite_reroll_granted_this_floor = true
	rerolls_left += 1
	return true


# ------------------------------------------------------------------------------
# Kinetic Alchemy Aspect Resonance (Hades-inspired Cross-Slot Thresholds)
# ------------------------------------------------------------------------------

func get_aspect_counts() -> Dictionary:
	var counts: Dictionary = {
		"crimson": 0,
		"volt": 0,
		"prism": 0,
		"abyss": 0,
	}
	var seen_ids: Dictionary = {}
	for dict_ref in [equipped_runes, equipped_passives, _fused_trait_levels]:
		for tid_var in (dict_ref as Dictionary).keys():
			var tid := str(tid_var)
			var lv: int = clampi(int((dict_ref as Dictionary)[tid_var]), 0, 3)
			if lv <= 0:
				continue
			var prev_lv: int = int(seen_ids.get(tid, 0))
			if lv > prev_lv:
				seen_ids[tid] = lv
	for tid_key in seen_ids.keys():
		var td := DataRegistry.get_trait(str(tid_key))
		if td != null and counts.has(td.aspect):
			counts[td.aspect] = int(counts[td.aspect]) + int(seen_ids[tid_key])
	return counts


func get_aspect_tier(aspect_id: String) -> int:
	var cnt: int = int(get_aspect_counts().get(aspect_id, 0))
	if cnt >= 6:
		return 2
	if cnt >= 3:
		return 1
	return 0


func get_crimson_multi_status_bonus() -> float:
	var t := get_aspect_tier("crimson")
	return 0.30 if t >= 2 else (0.18 if t == 1 else 0.0)


func get_prism_bank_crit_bonus() -> float:
	return 0.15 if get_aspect_tier("prism") >= 1 else 0.0


func get_prism_extra_bounces() -> int:
	return 1 if get_aspect_tier("prism") >= 1 else 0


func get_abyss_slam_bonus() -> float:
	return 0.35 if get_aspect_tier("abyss") >= 1 else 0.0


# ------------------------------------------------------------------------------
# Strict Ball x Pit Evolution & Apex Hybrid Forging
# ------------------------------------------------------------------------------

func get_available_evolutions() -> Array[FusionRecipe]:
	var result: Array[FusionRecipe] = []
	for recipe in DataRegistry.get_tier1_evolutions():
		if has_evolution(recipe.id):
			continue
		var lv_a: int = int(equipped_runes.get(recipe.trait_a, 0))
		var lv_b: int = int(equipped_runes.get(recipe.trait_b, 0))
		if lv_a >= 3 and lv_b >= 3:
			result.append(recipe)
	return result


func get_available_apex_hybrids() -> Array[FusionRecipe]:
	var result: Array[FusionRecipe] = []
	if not MetaManager.are_apex_hybrids_unlocked():
		return result
	for recipe in DataRegistry.get_tier2_apex_hybrids():
		if apex_hybrids.has(recipe.id):
			continue
		if evolved_runes.has(recipe.trait_a) and evolved_runes.has(recipe.trait_b):
			result.append(recipe)
	return result


# Backward-compatible combined getter (enforces strict Lv.3 Evolution + Tier-2 Apex Hybrid rules)
func get_available_fusions(_min_level: int = 3) -> Array[FusionRecipe]:
	var result: Array[FusionRecipe] = []
	result.append_array(get_available_apex_hybrids())
	result.append_array(get_available_evolutions())
	return result


func execute_fusion(fusion_id: String) -> bool:
	var recipe := DataRegistry.get_fusion(fusion_id)
	if recipe == null:
		return false
	if recipe.tier == 1:
		if has_evolution(fusion_id):
			return false
		var lv_a: int = int(equipped_runes.get(recipe.trait_a, 0))
		var lv_b: int = int(equipped_runes.get(recipe.trait_b, 0))
		if lv_a < 3 or lv_b < 3:
			return false
		# Retain component Lv.3 rune effects while freeing BOTH rune slots!
		_fused_trait_levels[recipe.trait_a] = maxi(int(_fused_trait_levels.get(recipe.trait_a, 0)), 3)
		_fused_trait_levels[recipe.trait_b] = maxi(int(_fused_trait_levels.get(recipe.trait_b, 0)), 3)
		equipped_runes.erase(recipe.trait_a)
		equipped_runes.erase(recipe.trait_b)
		evolved_runes.append(fusion_id)
		fusions_triggered += 1
		_sync_legacy_collections()
		traits_changed.emit()
		evolution_forged.emit(fusion_id, 1)
		return true
	elif recipe.tier == 2:
		if not MetaManager.are_apex_hybrids_unlocked():
			return false
		if apex_hybrids.has(fusion_id):
			return false
		if not evolved_runes.has(recipe.trait_a) or not evolved_runes.has(recipe.trait_b):
			return false
		# Consume both Tier-1 Evolutions into Apex Hybrid while keeping their effects active via _fused_evolutions!
		evolved_runes.erase(recipe.trait_a)
		evolved_runes.erase(recipe.trait_b)
		if not _fused_evolutions.has(recipe.trait_a):
			_fused_evolutions.append(recipe.trait_a)
		if not _fused_evolutions.has(recipe.trait_b):
			_fused_evolutions.append(recipe.trait_b)
		apex_hybrids.append(fusion_id)
		fusions_triggered += 1
		_sync_legacy_collections()
		traits_changed.emit()
		evolution_forged.emit(fusion_id, 2)
		return true
	return false


# ------------------------------------------------------------------------------
# Combat, Passive & Charge Scaling Helpers
# ------------------------------------------------------------------------------

func get_global_damage_multiplier() -> float:
	var lv: int = clampi(get_passive_level("glass_fang"), 0, 3)
	return GLASS_FANG_MULT[lv]


func get_ricochet_charge_bonus_per_tier() -> float:
	var lv: int = clampi(get_passive_level("ricochet_mastery"), 0, 3)
	return RICOCHET_TIER_BONUS[lv]


func get_bounce_retention_bonus() -> float:
	return float(get_passive_level("ricochet_mastery")) * 0.04


func get_crit_chance() -> float:
	return minf(0.60, MetaManager.get_crit_chance() + float(get_passive_level("deadeye_scope")) * 0.08)


func get_crit_damage_bonus() -> float:
	var lv: int = clampi(get_passive_level("deadeye_scope"), 0, 3)
	return MetaManager.get_crit_damage_bonus() + DEADEYE_CRIT_DMG[lv]


func get_ram_passive_bonus() -> float:
	var lv: int = clampi(get_passive_level("iron_spurs"), 0, 3)
	return IRON_SPURS_RAM[lv]


func get_boss_elite_damage_multiplier() -> float:
	var lv: int = clampi(get_passive_level("executioner_toll"), 0, 3)
	return TOLL_ELITE_MULT[lv]


func get_shard_bonus_multiplier() -> float:
	var lv: int = clampi(get_passive_level("executioner_toll"), 0, 3)
	return TOLL_SHARD_MULT[lv]


func get_focus_recharge_multiplier() -> float:
	return 1.0 + float(get_passive_level("tempo_surge")) * 0.25 + MetaManager.get_focus_recharge_bonus()


func get_blood_chalice_kill_threshold() -> int:
	var lv: int = clampi(get_passive_level("blood_chalice"), 0, 3)
	return CHALICE_KILL_THRESHOLDS[lv]


func get_status_potency_multiplier() -> float:
	return 1.0 + MetaManager.get_status_potency_bonus()


func get_max_charge_tier() -> int:
	if has_apex_hybrid("crimson_sovereign") or has_apex_hybrid("sovereign_of_the_deep"):
		return 4
	return 3


func get_charge_multiplier(charge_tier: int) -> float:
	var base_mult: float = 1.0
	if charge_tier <= 1:
		base_mult = 1.0
	elif charge_tier == 2:
		base_mult = 1.45
	elif charge_tier == 3:
		base_mult = 2.10
	else:
		base_mult = 2.85
	var tier_bonus: float = float(maxi(charge_tier, 0)) * get_ricochet_charge_bonus_per_tier()
	return base_mult + tier_bonus


func get_weapon_damage(base_damage: float, charge_tier: int, is_elite_or_boss: bool = false) -> float:
	var meta_mult: float = 1.0 + MetaManager.get_damage_bonus()
	var global_mult: float = get_global_damage_multiplier()
	var elite_mult: float = get_boss_elite_damage_multiplier() if is_elite_or_boss else 1.0
	return base_damage * meta_mult * global_mult * elite_mult * get_charge_multiplier(charge_tier)


func get_ram_damage(base_ram: float, charge_tier: int, is_elite_or_boss: bool = false) -> float:
	var meta_mult: float = 1.0 + MetaManager.get_ram_bonus() + get_ram_passive_bonus()
	var global_mult: float = get_global_damage_multiplier()
	var elite_mult: float = get_boss_elite_damage_multiplier() if is_elite_or_boss else 1.0
	var charge_bonus: float = 1.0 + (0.35 + get_ricochet_charge_bonus_per_tier() * 0.5) * float(maxi(charge_tier, 0))
	return base_ram * meta_mult * global_mult * elite_mult * charge_bonus
