extends Node

signal run_started(hero_id: String)
signal wave_started(wave: int, total_waves: int, is_endless: bool)
signal wave_cleared(wave: int)
signal xp_changed(current_xp: float, xp_needed: float, level: int)
signal hp_changed(current_hp: int, max_hp: int)
signal relic_shards_changed(run_shards: int)
signal level_up_requested(new_level: int)
signal fusion_core_picked_up()
signal traits_changed()
signal boss_hp_changed(boss_name: String, current_hp: float, max_hp: float, active: bool)
signal run_ended(victory: bool, wave_reached: int, run_shards: int, run_grimoires: int)
signal debug_command(cmd: String, arg: Variant)

const MAX_TRAIT_SLOTS := 4
const TOTAL_SECTOR_WAVES := 10

var is_run_active: bool = false
var current_hero_id: String = "kip"
var current_wave: int = 0
var total_waves: int = TOTAL_SECTOR_WAVES
var is_endless: bool = false

var level: int = 1
var current_xp: float = 0.0
var xp_needed: float = 35.0
var current_hp: int = 5
var max_hp: int = 5

var run_shards: int = 0
var run_grimoires: int = 0
var enemies_slain: int = 0
var bank_shot_kills: int = 0
var fusions_triggered: int = 0

var equipped_traits: Dictionary = {}
var _fused_trait_levels: Dictionary = {}
var active_fusions: Array[String] = []
var banished_traits: Array[String] = []
var rerolls_left: int = 2
var banishes_left: int = 1
var god_mode: bool = false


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

	level = 1
	current_xp = 0.0
	xp_needed = _calc_xp_needed(level)

	var hero := DataRegistry.get_hero(current_hero_id)
	max_hp = hero.base_hp + MetaManager.get_max_hp_bonus()
	current_hp = max_hp

	run_shards = 0
	run_grimoires = 0
	enemies_slain = 0
	bank_shot_kills = 0
	fusions_triggered = 0

	equipped_traits.clear()
	_fused_trait_levels.clear()
	active_fusions.clear()
	banished_traits.clear()
	rerolls_left = 2
	banishes_left = 1

	VFXManager.set_base_time_scale(1.0)
	AudioManager.set_focus_muffle(false)

	run_started.emit(current_hero_id)
	hp_changed.emit(current_hp, max_hp)
	xp_changed.emit(current_xp, xp_needed, level)
	relic_shards_changed.emit(run_shards)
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
	MetaManager.add_grimoires(run_grimoires)
	MetaManager.record_run_result(current_wave)
	boss_hp_changed.emit("", 0.0, 1.0, false)
	run_ended.emit(victory, current_wave, run_shards, run_grimoires)


func start_endless_mode() -> void:
	is_endless = true
	is_run_active = true
	VFXManager.set_base_time_scale(1.0)
	AudioManager.set_focus_muffle(false)


func _calc_xp_needed(for_level: int) -> float:
	return 32.0 + float(for_level - 1) * 24.0 + float(maxi(for_level - 3, 0)) * 12.0


func add_xp(amount: float) -> void:
	if not is_run_active or amount <= 0.0:
		return
	current_xp += amount * MetaManager.get_greed_multiplier()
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
	var scaled := maxi(1, int(round(float(amount) * MetaManager.get_greed_multiplier())))
	run_shards += scaled
	relic_shards_changed.emit(run_shards)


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


func get_trait_level(trait_id: String) -> int:
	var eq_lv: int = int(equipped_traits.get(trait_id, 0))
	var fused_lv: int = int(_fused_trait_levels.get(trait_id, 0))
	return maxi(eq_lv, fused_lv)


func has_fusion(fusion_id: String) -> bool:
	return active_fusions.has(fusion_id)


func get_used_slots() -> int:
	return equipped_traits.size()


func get_free_slots() -> int:
	return maxi(0, MAX_TRAIT_SLOTS - equipped_traits.size())


func add_or_upgrade_trait(trait_id: String) -> bool:
	var data := DataRegistry.get_trait(trait_id)
	if data == null:
		return false
	if equipped_traits.has(trait_id):
		var cur: int = int(equipped_traits[trait_id])
		if cur >= data.max_level:
			return false
		equipped_traits[trait_id] = cur + 1
	else:
		if equipped_traits.size() >= MAX_TRAIT_SLOTS:
			return false
		equipped_traits[trait_id] = 1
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


func get_available_fusions(min_level: int = 1) -> Array[FusionRecipe]:
	var result: Array[FusionRecipe] = []
	for recipe in DataRegistry.get_all_fusions():
		if active_fusions.has(recipe.id):
			continue
		var lv_a: int = int(equipped_traits.get(recipe.trait_a, 0))
		var lv_b: int = int(equipped_traits.get(recipe.trait_b, 0))
		if lv_a >= min_level and lv_b >= min_level:
			result.append(recipe)
	return result


func execute_fusion(fusion_id: String) -> bool:
	var recipe := DataRegistry.get_fusion(fusion_id)
	if recipe == null or active_fusions.has(fusion_id):
		return false
	var lv_a: int = int(equipped_traits.get(recipe.trait_a, 0))
	var lv_b: int = int(equipped_traits.get(recipe.trait_b, 0))
	if lv_a <= 0 or lv_b <= 0:
		return false
	# Retain passive component power while freeing both slots in equipped_traits!
	_fused_trait_levels[recipe.trait_a] = maxi(int(_fused_trait_levels.get(recipe.trait_a, 0)), maxi(lv_a, 2))
	_fused_trait_levels[recipe.trait_b] = maxi(int(_fused_trait_levels.get(recipe.trait_b, 0)), maxi(lv_b, 2))
	equipped_traits.erase(recipe.trait_a)
	equipped_traits.erase(recipe.trait_b)
	active_fusions.append(fusion_id)
	fusions_triggered += 1
	traits_changed.emit()
	return true


func get_max_charge_tier() -> int:
	if get_trait_level("overclock_capacitor") > 0 or has_fusion("chrono_surge"):
		return 4
	return 3


func get_charge_multiplier(charge_tier: int) -> float:
	if charge_tier <= 1:
		return 1.0
	if charge_tier == 2:
		return 1.75
	if charge_tier == 3:
		return 3.0
	return 4.5


func get_weapon_damage(base_damage: float, charge_tier: int) -> float:
	var meta_mult := 1.0 + MetaManager.get_damage_bonus()
	return base_damage * meta_mult * get_charge_multiplier(charge_tier)


func get_ram_damage(base_ram: float, charge_tier: int) -> float:
	var meta_mult := 1.0 + MetaManager.get_ram_bonus()
	var charge_bonus := 1.0 + 0.35 * float(maxi(charge_tier, 0))
	return base_ram * meta_mult * charge_bonus
