extends Node

signal sanctuary_changed()
signal currencies_changed()
signal settings_changed()

const SAVE_PATH := "user://ricochet_zero_save.json"
const SETTINGS_PATH := "user://ricochet_zero_settings.json"
const SAVE_VERSION := 4
const TOWN_GRID_COLS := 20
const TOWN_GRID_ROWS := 20
const GRID_COLS := 4
const GRID_ROWS := 4
const GRID_SIZE := 16
const MAX_BUILDING_TIER := 5
const MAX_UPGRADE_LEVEL := 10 # Kept for legacy UI compatibility

# Flattened curve: meaningful mastery without late-game god-mode stats
const TIER_POWER: Array[float] = [0.0, 1.0, 2.0, 3.5, 5.5, 8.0]
const RARE_RUNE_WEIGHTS: Array[float] = [0.15, 0.25, 0.38, 0.55, 0.75, 1.00]
const EVO_PAIR_CHANCES: Array[float] = [0.25, 0.32, 0.40, 0.48, 0.56, 0.65]

# Indexed by current tier before merge:
# T1+T1->T2: 45 SHD, 0 BP | T2+T2->T3: 130 SHD + 2 BP | T3+T3->T4: 280 SHD + 5 BP | T4+T4->T5: 550 SHD + 10 BP
const MERGE_SHARD_COSTS: Array[int] = [0, 45, 130, 280, 550, 0]
const MERGE_BLUEPRINT_COSTS: Array[int] = [0, 0, 2, 5, 10, 0]

const VALID_BUILDING_IDS: Array[String] = [
	"forge",
	"bakery",
	"church",
	"tavern",
	"apothecary",
	"market",
]

const ZONE_2_BUILDING_IDS: Array[String] = [
	"reef_mason",
	"kelp_bakery",
	"tide_shrine",
	"diver_tavern",
	"pearl_alchemist",
	"dredger_market",
]

const ALL_BUILDING_IDS: Array[String] = [
	"forge",
	"bakery",
	"church",
	"tavern",
	"apothecary",
	"market",
	"reef_mason",
	"kelp_bakery",
	"tide_shrine",
	"diver_tavern",
	"pearl_alchemist",
	"dredger_market",
]

const BP_TRANSMUTE_SHARD_COST := 120

const LEGACY_BUILDING_MAP: Dictionary = {
	"forge": "forge",
	"spire": "apothecary",
	"chapel": "church",
	"war_hall": "tavern",
	"vault": "market",
}

const MAX_TOWN_PROSPERITY_BONUS := 0.15

var relic_shards: int = 0
var blueprints: int = 0
var grimoires: int = 0 # Kept for compatibility
var selected_hero_id: String = "kip"
var best_wave: int = 0
var total_runs: int = 0

# Persisted user preferences (stored independently of gameplay save)
var sfx_volume: float = 1.0
var screen_shake_enabled: bool = true

# Multi-zone persistent state
var active_zone_id: String = "zone_1"
var selected_sector_id: String = "sector_1"
var unlocked_zones: Array[String] = ["zone_1"]
var pinned_rare_rune_id: String = ""
var debug_unlock_zone_2: bool = false
# Sparse map for active zone: "x,y" -> {"type": String, "tier": int}
var town_buildings: Dictionary = {}
# Stored per-zone dictionaries: zone_id -> {"buildings": Dictionary, "completed": bool}
var zones_data: Dictionary = {}

# Legacy 16-slot array kept only for v2 migration compatibility
var sanctuary_grid: Array = []

# Kept for backward compatibility with legacy Blood Forge UI
var upgrades: Dictionary = {
	"damage": 0,
	"ram": 0,
	"max_hp": 0,
	"crit": 0,
	"greed": 0,
	"focus": 0,
	"magnet": 0,
}


func _init() -> void:
	_init_empty_town()


func _ready() -> void:
	_init_empty_town()
	load_data()
	load_settings()
	call_deferred("apply_settings")


func _init_empty_town() -> void:
	town_buildings.clear()
	active_zone_id = "zone_1"
	selected_sector_id = "sector_1"
	unlocked_zones = ["zone_1"]
	pinned_rare_rune_id = ""
	zones_data = {
		"zone_1": {"buildings": {}, "completed": false},
		"zone_2": {"buildings": {}, "completed": false},
	}
	sanctuary_grid.clear()
	for _i in range(GRID_SIZE):
		sanctuary_grid.append({})


# ------------------------------------------------------------------------------
# Multi-Zone Town Helpers
# ------------------------------------------------------------------------------

func get_zone_display_name(zone_id: String = active_zone_id) -> String:
	return "Yunshui Cloister" if zone_id == "zone_2" else "Ironhaven"


func get_valid_building_ids(zone_id: String = active_zone_id) -> Array[String]:
	if zone_id == "zone_2":
		return ZONE_2_BUILDING_IDS
	return VALID_BUILDING_IDS


func get_zone_t3_count(zone_id: String) -> int:
	var count: int = 0
	for btype in get_valid_building_ids(zone_id):
		if get_building_max_tier_in_zone(btype, zone_id) >= 3:
			count += 1
	return count


func can_unlock_zone_2() -> bool:
	return best_wave >= 10 and get_zone_t3_count("zone_1") >= 3


func is_zone_2_unlocked() -> bool:
	return debug_unlock_zone_2 or unlocked_zones.has("zone_2") or can_unlock_zone_2()


func _refresh_zone_unlocks() -> void:
	if (can_unlock_zone_2() or debug_unlock_zone_2) and not unlocked_zones.has("zone_2"):
		unlocked_zones.append("zone_2")


func switch_zone(zone_id: String) -> bool:
	if zone_id != "zone_1" and zone_id != "zone_2":
		return false
	if zone_id == "zone_2" and not is_zone_2_unlocked():
		return false
	_sync_active_zone_to_dict()
	if zone_id != active_zone_id:
		active_zone_id = zone_id
		town_buildings.clear()
		var raw_entry: Variant = zones_data.get(active_zone_id, {})
		if typeof(raw_entry) == TYPE_DICTIONARY:
			var raw_bldgs: Variant = (raw_entry as Dictionary).get("buildings", {})
			if typeof(raw_bldgs) == TYPE_DICTIONARY:
				for k in (raw_bldgs as Dictionary).keys():
					var cell := parse_tile_key(str(k))
					var val: Variant = (raw_bldgs as Dictionary)[k]
					if is_valid_tile(cell) and typeof(val) == TYPE_DICTIONARY:
						var btype := str((val as Dictionary).get("type", ""))
						var tier := clampi(int((val as Dictionary).get("tier", 0)), 0, MAX_BUILDING_TIER)
						if get_valid_building_ids(active_zone_id).has(btype) and tier >= 1:
							town_buildings[tile_key(cell)] = {"type": btype, "tier": tier}
	save_data()
	sanctuary_changed.emit()
	return true


func set_selected_sector(sector_id: String) -> void:
	if sector_id == "sector_2" and is_zone_2_unlocked():
		selected_sector_id = "sector_2"
	else:
		selected_sector_id = "sector_1"
	save_data()


func get_selected_sector_id() -> String:
	if selected_sector_id == "sector_2" and is_zone_2_unlocked():
		return "sector_2"
	return "sector_1"


func toggle_debug_zone_2() -> bool:
	debug_unlock_zone_2 = not debug_unlock_zone_2
	if debug_unlock_zone_2:
		_refresh_zone_unlocks()
		selected_sector_id = "sector_2"
		switch_zone("zone_2")
	else:
		selected_sector_id = "sector_1"
		switch_zone("zone_1")
	return debug_unlock_zone_2


func _sync_active_zone_to_dict() -> void:
	zones_data[active_zone_id] = {
		"buildings": town_buildings.duplicate(true),
		"completed": is_zone_complete(active_zone_id),
	}


# ------------------------------------------------------------------------------
# Building Definitions & Costs (6 Zone 1 Trades + 6 Zone 2 Cloister Trades)
# ------------------------------------------------------------------------------

func get_building_defs(zone_id: String = "") -> Array[Dictionary]:
	var target_zone: String = active_zone_id if zone_id == "" else zone_id
	if target_zone == "zone_2":
		return _get_zone_2_building_defs()
	return [
		{
			"id": "forge",
			"name": "Blacksmith",
			"short_name": "SMITH",
			"tier_names": [
				"Ashen Anvil",
				"Runed Furnace",
				"Crimson Foundry",
				"Obsidian Crucible",
				"Hellfire Citadel",
			],
			"short_role": "+DMG, +Crit & +Ram",
			"color": Color(0.95, 0.40, 0.25),
			"base_cost": 45,
			"cost_step": 14,
			"summary": "Raises weapon, bank-crit, and ram damage across every run.",
			"highlight": "+8% Weapon DMG / tier",
			"milestone_desc": "Best tier scales Weapon DMG (+8%/pwr), Bank-Crit Chance (+2%/pwr), Crit DMG (+4%/pwr) & Ram (+5%/pwr).",
		},
		{
			"id": "bakery",
			"name": "Bakery",
			"short_name": "BAKERY",
			"tier_names": [
				"Clay Bread Oven",
				"Village Bakery",
				"Windmill Bakehouse",
				"Grand Patisserie",
				"Royal Cake House",
			],
			"short_role": "Max HP, Meals & Magnet",
			"color": Color(1.00, 0.66, 0.30),
			"base_cost": 45,
			"cost_step": 14,
			"summary": "Adds starting Max HP, wider pickup reach, and boss heals.",
			"highlight": "T2: +1 Boss Heal • T4: +2",
			"milestone_desc": "T2: +1 Boss Meal Heal • T4: +2 Boss Meal Heal. Best tier scales Starting Max HP & Pickup Magnet.",
		},
		{
			"id": "church",
			"name": "Church",
			"short_name": "CHURCH",
			"tier_names": [
				"Garden Shrine",
				"Village Chapel",
				"Bell-Tower Parish",
				"Golden Sanctuary",
				"Grand Cathedral",
			],
			"short_role": "Divine Shield & Focus",
			"color": Color(0.40, 0.70, 1.00),
			"base_cost": 50,
			"cost_step": 15,
			"summary": "Speeds up Focus recharge and grants a fatal-hit save at T4.",
			"highlight": "T4: 1 Fatal Save / Run",
			"milestone_desc": "T2: +15% Focus Recharge • T3: +1 HP • T4: Divine Shield (1 fatal save/run) & +28% Focus Recharge • T5: +1 HP.",
		},
		{
			"id": "tavern",
			"name": "Tavern",
			"short_name": "TAVERN",
			"tier_names": [
				"Campfire Camp",
				"Mug Taproom",
				"Beer-Garden Inn",
				"Festival Alehouse",
				"Grand Mead Lodge",
			],
			"short_role": "Hero Mastery & Focus",
			"color": Color(0.35, 0.84, 0.52),
			"base_cost": 50,
			"cost_step": 15,
			"summary": "Powers up hero signature skills, dash rams, and aim Focus.",
			"highlight": "+6% Ram DMG / tier",
			"milestone_desc": "T1-T3: Hero Signature Mastery • T4: +0.30s Aim Focus. Best tier scales Dash Ram (+6%/pwr).",
		},
		{
			"id": "apothecary",
			"name": "Alchemist",
			"short_name": "ALCH",
			"tier_names": [
				"Potion Cart",
				"Herb Cottage",
				"Brewshop",
				"Elixir House",
				"Potion Greenhouse",
			],
			"short_role": "Rare Odds, Synergy & Slots",
			"color": Color(0.72, 0.50, 1.00),
			"base_cost": 55,
			"cost_step": 16,
			"summary": "Boosts Rare Rune odds, Evolution Pair synergy, Status Potency, and unlocks extra Rune slots & Apex fusions.",
			"highlight": "Rare Odds ↑ • Pair 32–65% • T3 Slot • T4 Apex",
			"milestone_desc": "Scales Rare Rune weight (0.15→1.00), Evo Pair chance (25%→65%) & +5% Status Potency/pwr. T3: 4th Rune Slot • T4: Apex Hybrids • T5: 5th Rune Slot.",
		},
		{
			"id": "market",
			"name": "Market",
			"short_name": "MARKET",
			"tier_names": [
				"Peddler's Stall",
				"Merchant Shop",
				"Bazaar Stalls",
				"Covered Market",
				"Grand Bazaar",
			],
			"short_role": "Passives, Rerolls & Loot",
			"color": Color(1.00, 0.82, 0.30),
			"base_cost": 52,
			"cost_step": 16,
			"summary": "Adds Draft rerolls, banishes, Passive slots, and loot greed.",
			"highlight": "T1: +1 Reroll • T2: 3rd Passive",
			"milestone_desc": "T1: +1 Reroll • T2: 3rd Passive +1 Banish • T3: 4th Passive, +1 Reroll, +6% Elite BP • T4: +1 Banish.",
		},
	]


func _get_zone_2_building_defs() -> Array[Dictionary]:
	return [
		{
			"id": "reef_mason",
			"name": "Stonecarver Kiln",
			"short_name": "KILN",
			"tier_names": [
				"Mossy Quarry",
				"Carved Stone Yard",
				"Pagoda Kiln",
				"Jade-Tile Workshop",
				"Imperial Dragon Kiln",
			],
			"short_role": "Bank Crit, Posture & Wall Slam",
			"color": Color(0.84, 0.72, 0.42),
			"base_cost": 95,
			"cost_step": 24,
			"summary": "Carves temple jade seals to boost Bank Crits, wall slams, and Boss Posture breaks.",
			"highlight": "+10% Slam & +8% Posture / pwr",
			"milestone_desc": "Scales Bank-Crit Base (+4%/pwr), Wall-Slam DMG (+10%/pwr) & Boss Posture break (+8%/pwr).",
		},
		{
			"id": "kelp_bakery",
			"name": "Lotus Tea-House",
			"short_name": "TEAHOUSE",
			"tier_names": [
				"Bamboo Tea Stall",
				"Steaming Pavilion",
				"Moon-Bridge Kitchen",
				"Imperial Jade Teahouse",
				"Nine-Petal Celestial Hall",
			],
			"short_role": "Max HP, Tidal Grace & Meals",
			"color": Color(0.96, 0.62, 0.46),
			"base_cost": 95,
			"cost_step": 24,
			"summary": "Stacks extra Max HP, widens Tidal Grace windows, and upgrades Boss Meals.",
			"highlight": "T2/T4 Boss Meal • +Max HP",
			"milestone_desc": "Stacks Starting Max HP (+1/+2/+3) & Boss Meals. T3/T5 add Tidal Grace protection.",
		},
		{
			"id": "tide_shrine",
			"name": "Belltower Shrine",
			"short_name": "SHRINE",
			"tier_names": [
				"Water-Bowl Altar",
				"Incense Bell Pavilion",
				"Tidal Drum Tower",
				"Jade Guanyin Shrine",
				"Grand Heavenly Belltower",
			],
			"short_role": "Dash I-Frames, Graze & Save",
			"color": Color(0.32, 0.88, 0.86),
			"base_cost": 105,
			"cost_step": 26,
			"summary": "Extends dash invulnerability, empowers bullet grazing, and grants a Cloister Revival Bell.",
			"highlight": "T2/T4 +iFrames • T4 Cloister Bell",
			"milestone_desc": "T2: +0.05s Dash iFrames • T3: +25% Focus Graze • T4: Cloister Revival Bell & +0.10s iFrames.",
		},
		{
			"id": "diver_tavern",
			"name": "Riverbank Inn",
			"short_name": "RIVER INN",
			"tier_names": [
				"Bamboo Raft Pier",
				"Lantern Tea-Boat",
				"Canal Courtyard Inn",
				"Crimson Eaves Pavilion",
				"Cloud-Water Grand Inn",
			],
			"short_role": "Hydro-Skim, Pillar Hit & Focus",
			"color": Color(0.38, 0.84, 0.62),
			"base_cost": 105,
			"cost_step": 26,
			"summary": "Amplifies Hydro-Skim canal momentum, Pillar rebound impact, and Focus duration.",
			"highlight": "+6% Skim & +8% Pillar / pwr",
			"milestone_desc": "Scales Hydro-Skim speed (+6%/pwr), Pillar-Bounce DMG (+8%/pwr) & Ram (+5%/pwr). T4: +0.25s Focus.",
		},
		{
			"id": "pearl_alchemist",
			"name": "Jade Apothecary",
			"short_name": "JADE ALCH",
			"tier_names": [
				"Lotus Mortar Cart",
				"Herbal Medicine Hall",
				"Celadon Pill Kiln",
				"Cinnabar Alchemy Tower",
				"Immortal Elixir Pagoda",
			],
			"short_role": "Rare Pity, Evo & Statuses",
			"color": Color(0.68, 0.54, 1.0),
			"base_cost": 115,
			"cost_step": 28,
			"summary": "Boosts Rare Rune odds, triggers Rare Draft Pity, increases Evo Pair rates, and unlocks Apex/Statuses.",
			"highlight": "T2 Rare Pity • +Evo Pair • T4 Apex",
			"milestone_desc": "Stacks Rare Rune odds (+8%/pwr), Evo Pair (+5%/pwr), Status (+5%/pwr). T2: Rare Draft Pity • T4: Apex Unlocks.",
		},
		{
			"id": "dredger_market",
			"name": "Canal Silk Market",
			"short_name": "CANAL MKT",
			"tier_names": [
				"Sampan Peddler",
				"Silk Lantern Stall",
				"Jade Harbor Guild",
				"Golden Junk Wharf",
				"Dragon-Gate Exchange",
			],
			"short_role": "Rare Pin, BP Transmute & Loot",
			"color": Color(1.0, 0.80, 0.30),
			"base_cost": 110,
			"cost_step": 26,
			"summary": "Unlocks Rare Rune Pinning, Shard-to-Blueprint transmutation, extra Draft utility, and loot greed.",
			"highlight": "T2 Rare Pin • T3 BP Transmute",
			"milestone_desc": "T1: +1 Reroll • T2: Rare Rune Pin & +1 Banish • T3: BP Transmute (120 SHD->1 BP) & +4% Elite BP.",
		},
	]


func get_building_def(btype: String, zone_id: String = "") -> Dictionary:
	for def in get_building_defs(zone_id):
		if str(def.get("id", "")) == btype:
			return def
	for zid in ["zone_1", "zone_2"]:
		for def in get_building_defs(zid):
			if str(def.get("id", "")) == btype:
				return def
	return {}


func get_building_tier_name(btype: String, tier: int) -> String:
	var def: Dictionary = get_building_def(btype)
	if def.is_empty():
		return btype.capitalize()
	var names: Array = def.get("tier_names", [])
	if names.is_empty():
		return str(def.get("name", btype.capitalize()))
	var idx: int = clampi(tier - 1, 0, names.size() - 1)
	return str(names[idx])


func get_building_tier_units(btype: String) -> int:
	var units: int = 0
	for entry in town_buildings.values():
		if typeof(entry) == TYPE_DICTIONARY and str((entry as Dictionary).get("type", "")) == btype:
			var t: int = clampi(int((entry as Dictionary).get("tier", 1)), 1, MAX_BUILDING_TIER)
			units += int(round(pow(2.0, float(t - 1))))
	return units


func get_build_cost(btype: String) -> int:
	var def: Dictionary = get_building_def(btype)
	if def.is_empty():
		return 9999
	var base_cost: int = int(def.get("base_cost", 45))
	var cost_step: int = int(def.get("cost_step", 14))
	# Scale off cumulative tier-units (2^(tier-1)) so merging 2xT1 -> 1xT2 NEVER resets price downward
	return base_cost + mini(get_building_tier_units(btype), 12) * cost_step


func get_merge_costs(tier: int) -> Dictionary:
	var idx: int = clampi(tier, 0, MAX_BUILDING_TIER)
	return {
		"shards": MERGE_SHARD_COSTS[idx],
		"bp": MERGE_BLUEPRINT_COSTS[idx],
	}


# ------------------------------------------------------------------------------
# Massive 20x20 Town Coordinate Grid API
# ------------------------------------------------------------------------------

static func tile_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


static func parse_tile_key(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(int(parts[0]), int(parts[1]))


func is_valid_tile(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < TOWN_GRID_COLS and cell.y >= 0 and cell.y < TOWN_GRID_ROWS


func get_tile_unlock_depth(cell: Vector2i) -> int:
	if not is_valid_tile(cell):
		return 999
	# Central 10x10 (5..14) open immediately; expands to 14x14 (F3), 18x18 (F6), full 20x20 (F10)
	if cell.x >= 5 and cell.x <= 14 and cell.y >= 5 and cell.y <= 14:
		return 0
	if cell.x >= 3 and cell.x <= 16 and cell.y >= 3 and cell.y <= 16:
		return 3
	if cell.x >= 1 and cell.x <= 18 and cell.y >= 1 and cell.y <= 18:
		return 6
	return 10


func is_tile_unlocked(cell: Vector2i) -> bool:
	if not is_valid_tile(cell):
		return false
	return best_wave >= get_tile_unlock_depth(cell)


func get_tile(cell: Vector2i) -> Dictionary:
	if not is_valid_tile(cell):
		return {}
	var key := tile_key(cell)
	var entry: Variant = town_buildings.get(key, {})
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {}


func get_unlocked_tile_count() -> int:
	var count: int = 0
	for y in range(TOWN_GRID_ROWS):
		for x in range(TOWN_GRID_COLS):
			if is_tile_unlocked(Vector2i(x, y)):
				count += 1
	return count


func get_empty_unlocked_tile_count() -> int:
	return maxi(0, get_unlocked_tile_count() - town_buildings.size())


func find_nearest_empty_tile(near: Vector2i = Vector2i(10, 10)) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := 999999
	for y in range(TOWN_GRID_ROWS):
		for x in range(TOWN_GRID_COLS):
			var c := Vector2i(x, y)
			if is_tile_unlocked(c) and get_tile(c).is_empty():
				var d := absi(c.x - near.x) + absi(c.y - near.y)
				if d < best_dist:
					best_dist = d
					best = c
	return best


func get_building_max_tier_in_zone(btype: String, zone_id: String) -> int:
	var max_t: int = 0
	var source: Dictionary = town_buildings if zone_id == active_zone_id else (zones_data.get(zone_id, {}) as Dictionary).get("buildings", {})
	for entry in source.values():
		if typeof(entry) == TYPE_DICTIONARY:
			var cell: Dictionary = entry
			if str(cell.get("type", "")) == btype:
				var t: int = int(cell.get("tier", 0))
				if t > max_t:
					max_t = t
	return max_t


func get_global_building_max_tier(btype: String) -> int:
	if VALID_BUILDING_IDS.has(btype):
		return get_building_max_tier_in_zone(btype, "zone_1")
	if ZONE_2_BUILDING_IDS.has(btype):
		return get_building_max_tier_in_zone(btype, "zone_2")
	return maxi(get_building_max_tier_in_zone(btype, "zone_1"), get_building_max_tier_in_zone(btype, "zone_2"))


func get_global_building_effective_power(btype: String) -> float:
	var max_t: int = clampi(get_global_building_max_tier(btype), 0, MAX_BUILDING_TIER)
	return TIER_POWER[max_t]


func get_building_max_tier(btype: String) -> int:
	return get_global_building_max_tier(btype) if ALL_BUILDING_IDS.has(btype) else 0


func get_building_effective_power(btype: String) -> float:
	## Option A: Only the highest-tier structure of each trade contributes combat power.
	var max_t: int = clampi(get_building_max_tier(btype), 0, MAX_BUILDING_TIER)
	return TIER_POWER[max_t]


func get_building_total_power(btype: String) -> float:
	return get_building_effective_power(btype)


func is_tile_best_of_type(cell: Vector2i) -> bool:
	var data := get_tile(cell)
	if data.is_empty():
		return false
	var btype := str(data.get("type", ""))
	var tier := int(data.get("tier", 0))
	return tier > 0 and tier == get_building_max_tier(btype)


func get_building_count(btype: String) -> int:
	var count: int = 0
	for entry in town_buildings.values():
		if typeof(entry) == TYPE_DICTIONARY and str((entry as Dictionary).get("type", "")) == btype:
			count += 1
	return count


func get_town_building_count() -> int:
	return town_buildings.size()


func get_town_liveliness_score() -> int:
	var score: int = 0
	for entry in town_buildings.values():
		if typeof(entry) == TYPE_DICTIONARY:
			var tier: int = clampi(int((entry as Dictionary).get("tier", 1)), 1, MAX_BUILDING_TIER)
			score += 1 + tier
	return score


func get_town_prosperity_bonus() -> float:
	## Extra buildings across unlocked towns add capped Town Prosperity (max +20% Loot/XP).
	var score_total := get_town_liveliness_score()
	var count := get_town_building_count()
	var other_zone := "zone_2" if active_zone_id == "zone_1" else "zone_1"
	var other_bldgs: Dictionary = (zones_data.get(other_zone, {}) as Dictionary).get("buildings", {})
	for entry in other_bldgs.values():
		if typeof(entry) == TYPE_DICTIONARY:
			var t: int = clampi(int((entry as Dictionary).get("tier", 1)), 1, MAX_BUILDING_TIER)
			count += 1
			score_total += 1 + t
	if count <= 0:
		return 0.0
	var raw := float(maxi(0, count - 1)) * 0.02 + float(score_total) * 0.004
	return minf(MAX_TOWN_PROSPERITY_BONUS, raw)


func get_completed_t5_count(zone_id: String = active_zone_id) -> int:
	var done: int = 0
	for btype in get_valid_building_ids(zone_id):
		if get_building_max_tier_in_zone(btype, zone_id) >= MAX_BUILDING_TIER:
			done += 1
	return done


func is_zone_complete(zone_id: String = active_zone_id) -> bool:
	var valid_ids := get_valid_building_ids(zone_id)
	return get_completed_t5_count(zone_id) >= valid_ids.size()


func can_build_at_tile(btype: String, cell: Vector2i) -> bool:
	if not get_valid_building_ids(active_zone_id).has(btype):
		return false
	if not is_tile_unlocked(cell):
		return false
	if not get_tile(cell).is_empty():
		return false
	return relic_shards >= get_build_cost(btype)


func build_at_tile(btype: String, cell: Vector2i) -> bool:
	if not can_build_at_tile(btype, cell):
		return false
	var cost: int = get_build_cost(btype)
	relic_shards -= cost
	town_buildings[tile_key(cell)] = {"type": btype, "tier": 1}
	save_data()
	sanctuary_changed.emit()
	currencies_changed.emit()
	return true


func can_merge_tiles(cell_a: Vector2i, cell_b: Vector2i) -> Dictionary:
	if cell_a == cell_b:
		return {"ok": false, "reason": "same_plot", "bp_cost": 0, "shard_cost": 0, "next_tier": 0}
	if not is_tile_unlocked(cell_a) or not is_tile_unlocked(cell_b):
		return {"ok": false, "reason": "locked", "bp_cost": 0, "shard_cost": 0, "next_tier": 0}
	var a: Dictionary = get_tile(cell_a)
	var b: Dictionary = get_tile(cell_b)
	if a.is_empty() or b.is_empty():
		return {"ok": false, "reason": "empty", "bp_cost": 0, "shard_cost": 0, "next_tier": 0}
	var type_a: String = str(a.get("type", ""))
	var type_b: String = str(b.get("type", ""))
	if type_a != type_b or not get_valid_building_ids(active_zone_id).has(type_a):
		return {"ok": false, "reason": "mismatch_type", "bp_cost": 0, "shard_cost": 0, "next_tier": 0}
	var tier_a: int = int(a.get("tier", 0))
	var tier_b: int = int(b.get("tier", 0))
	if tier_a != tier_b:
		return {"ok": false, "reason": "mismatch_tier", "bp_cost": 0, "shard_cost": 0, "next_tier": 0}
	if tier_a < 1 or tier_a >= MAX_BUILDING_TIER:
		return {"ok": false, "reason": "max_tier", "bp_cost": 0, "shard_cost": 0, "next_tier": MAX_BUILDING_TIER}
	var costs: Dictionary = get_merge_costs(tier_a)
	var shard_cost: int = int(costs.get("shards", 0))
	var bp_cost: int = int(costs.get("bp", 0))
	var next_tier: int = tier_a + 1
	var lack_bp := blueprints < bp_cost
	var lack_shards := relic_shards < shard_cost
	if lack_bp and lack_shards:
		return {"ok": false, "reason": "insufficient_both", "bp_cost": bp_cost, "shard_cost": shard_cost, "next_tier": next_tier}
	if lack_bp:
		return {"ok": false, "reason": "insufficient_blueprints", "bp_cost": bp_cost, "shard_cost": shard_cost, "next_tier": next_tier}
	if lack_shards:
		return {"ok": false, "reason": "insufficient_shards", "bp_cost": bp_cost, "shard_cost": shard_cost, "next_tier": next_tier}
	return {"ok": true, "reason": "", "bp_cost": bp_cost, "shard_cost": shard_cost, "next_tier": next_tier}


func merge_tiles(cell_a: Vector2i, cell_b: Vector2i) -> Dictionary:
	var check: Dictionary = can_merge_tiles(cell_a, cell_b)
	if not bool(check.get("ok", false)):
		return {
			"ok": false,
			"reason": str(check.get("reason", "invalid")),
			"bp_cost": int(check.get("bp_cost", 0)),
			"shard_cost": int(check.get("shard_cost", 0)),
			"next_tier": int(check.get("next_tier", 0)),
			"type": "",
			"tier": 0,
		}
	var src: Dictionary = get_tile(cell_a)
	var btype: String = str(src.get("type", ""))
	var bp_cost: int = int(check.get("bp_cost", 0))
	var shard_cost: int = int(check.get("shard_cost", 0))
	var next_tier: int = int(check.get("next_tier", 2))
	relic_shards -= shard_cost
	blueprints -= bp_cost
	town_buildings.erase(tile_key(cell_a))
	town_buildings[tile_key(cell_b)] = {"type": btype, "tier": next_tier}
	_refresh_zone_unlocks()
	save_data()
	sanctuary_changed.emit()
	currencies_changed.emit()
	return {"ok": true, "type": btype, "tier": next_tier, "bp_cost": bp_cost, "shard_cost": shard_cost}


func move_tile(cell_a: Vector2i, cell_b: Vector2i) -> bool:
	if cell_a == cell_b:
		return false
	if not is_tile_unlocked(cell_a) or not is_tile_unlocked(cell_b):
		return false
	var a: Dictionary = get_tile(cell_a)
	var b: Dictionary = get_tile(cell_b)
	if a.is_empty() or not b.is_empty():
		return false
	town_buildings[tile_key(cell_b)] = a.duplicate()
	town_buildings.erase(tile_key(cell_a))
	save_data()
	sanctuary_changed.emit()
	return true


func get_salvage_refund_tile(cell: Vector2i) -> int:
	if not is_tile_unlocked(cell):
		return 0
	var data: Dictionary = get_tile(cell)
	if data.is_empty():
		return 0
	var btype: String = str(data.get("type", ""))
	var tier: int = clampi(int(data.get("tier", 1)), 1, MAX_BUILDING_TIER)
	var def: Dictionary = get_building_def(btype)
	var base_cost: int = int(def.get("base_cost", 45))
	var raw_refund: int = int(round(float(base_cost) * 0.45 * pow(2.0, float(tier - 1))))
	return mini(raw_refund, base_cost * 5)


func salvage_tile(cell: Vector2i) -> int:
	var refund: int = get_salvage_refund_tile(cell)
	if refund <= 0:
		return 0
	town_buildings.erase(tile_key(cell))
	relic_shards += refund
	save_data()
	sanctuary_changed.emit()
	currencies_changed.emit()
	return refund


func find_matching_twin_tiles(cell: Vector2i) -> Array[Vector2i]:
	var twins: Array[Vector2i] = []
	if not is_tile_unlocked(cell):
		return twins
	var src: Dictionary = get_tile(cell)
	if src.is_empty():
		return twins
	var btype: String = str(src.get("type", ""))
	var tier: int = int(src.get("tier", 0))
	if tier < 1 or tier >= MAX_BUILDING_TIER:
		return twins
	for key in town_buildings.keys():
		var other_cell := parse_tile_key(str(key))
		if other_cell == cell or not is_tile_unlocked(other_cell):
			continue
		var other: Dictionary = get_tile(other_cell)
		if not other.is_empty() and str(other.get("type", "")) == btype and int(other.get("tier", 0)) == tier:
			twins.append(other_cell)
	return twins


func has_any_mergeable_pair() -> bool:
	var keys := town_buildings.keys()
	for i in range(keys.size()):
		var ca := parse_tile_key(str(keys[i]))
		if not is_tile_unlocked(ca):
			continue
		for j in range(i + 1, keys.size()):
			var cb := parse_tile_key(str(keys[j]))
			if not is_tile_unlocked(cb):
				continue
			if bool(can_merge_tiles(ca, cb).get("ok", false)):
				return true
	return false


func can_afford_any_action() -> bool:
	if has_any_mergeable_pair():
		return true
	if get_empty_unlocked_tile_count() > 0:
		for btype in get_valid_building_ids(active_zone_id):
			if relic_shards >= get_build_cost(btype):
				return true
	return false


# ------------------------------------------------------------------------------
# Legacy 4x4 Plot Helpers (Mapped to Center Courtyard for Backward Compatibility)
# ------------------------------------------------------------------------------

func _legacy_idx_to_tile(idx: int) -> Vector2i:
	return Vector2i(8 + (idx % GRID_COLS), 8 + (idx / GRID_COLS))


func is_valid_plot(idx: int) -> bool:
	return idx >= 0 and idx < GRID_SIZE


func is_plot_unlocked(idx: int) -> bool:
	return is_valid_plot(idx) and is_tile_unlocked(_legacy_idx_to_tile(idx))


func get_plot(idx: int) -> Dictionary:
	return get_tile(_legacy_idx_to_tile(idx)) if is_valid_plot(idx) else {}


func get_unlocked_plot_count() -> int:
	return get_unlocked_tile_count()


func get_empty_unlocked_plot_count() -> int:
	return get_empty_unlocked_tile_count()


# ------------------------------------------------------------------------------
# Dynamic Town Stat & Unlock Getters (Option A: Best Tier Counts + Capped Prosperity)
# ------------------------------------------------------------------------------

func get_damage_bonus() -> float:
	return get_global_building_effective_power("forge") * 0.08 + get_global_building_effective_power("reef_mason") * 0.03


func get_ram_bonus() -> float:
	return get_global_building_effective_power("forge") * 0.05 + get_global_building_effective_power("tavern") * 0.06 + get_global_building_effective_power("diver_tavern") * 0.05


func get_crit_chance() -> float:
	return minf(0.35, get_global_building_effective_power("forge") * 0.02 + get_global_building_effective_power("reef_mason") * 0.015)


func get_crit_damage_bonus() -> float:
	return get_global_building_effective_power("forge") * 0.04 + get_global_building_effective_power("reef_mason") * 0.04


func get_status_potency_bonus() -> float:
	return get_global_building_effective_power("apothecary") * 0.05 + get_global_building_effective_power("pearl_alchemist") * 0.05


func get_max_rune_slots() -> int:
	return 3 + (1 if get_global_building_max_tier("apothecary") >= 3 else 0) + (1 if get_global_building_max_tier("apothecary") >= 5 else 0)


func are_rare_runes_unlocked() -> bool:
	return true


func get_rare_rune_weight() -> float:
	var t: int = clampi(get_global_building_max_tier("apothecary"), 0, MAX_BUILDING_TIER)
	var base_w: float = RARE_RUNE_WEIGHTS[t]
	var z2_pwr: float = get_global_building_effective_power("pearl_alchemist")
	return minf(1.35, base_w + z2_pwr * 0.06)


func get_rare_pity_threshold() -> int:
	var pt := get_global_building_max_tier("pearl_alchemist")
	if pt >= 4:
		return 3
	if pt >= 2:
		return 4
	return 0


func get_evolution_pair_chance() -> float:
	var t: int = clampi(get_global_building_max_tier("apothecary"), 0, MAX_BUILDING_TIER)
	var z2_pwr: float = get_global_building_effective_power("pearl_alchemist")
	return minf(0.85, EVO_PAIR_CHANCES[t] + z2_pwr * 0.025)


func are_apex_hybrids_unlocked() -> bool:
	return get_global_building_max_tier("apothecary") >= 4 or get_global_building_max_tier("pearl_alchemist") >= 4


func get_max_hp_bonus() -> int:
	var bakery_hp := int(floorf(sqrt(get_global_building_effective_power("bakery") * 1.4)))
	var church_hp := (1 if get_global_building_max_tier("church") >= 3 else 0) + (1 if get_global_building_max_tier("church") >= 5 else 0)
	var kelp_hp := int(floorf(sqrt(get_global_building_effective_power("kelp_bakery") * 1.1)))
	return bakery_hp + church_hp + kelp_hp


func get_boss_heal_bonus() -> int:
	var b1 := (1 if get_global_building_max_tier("bakery") >= 2 else 0) + (1 if get_global_building_max_tier("bakery") >= 4 else 0)
	var b2 := (1 if get_global_building_max_tier("kelp_bakery") >= 2 else 0) + (1 if get_global_building_max_tier("kelp_bakery") >= 4 else 0)
	return b1 + b2


func has_blood_shield_perk() -> bool:
	return get_global_building_max_tier("church") >= 4 or get_global_building_max_tier("tide_shrine") >= 4


func get_extra_fatal_saves() -> int:
	return (1 if get_global_building_max_tier("church") >= 4 else 0) + (1 if get_global_building_max_tier("tide_shrine") >= 4 else 0)


func get_war_hall_mastery_tier() -> int:
	return maxi(get_global_building_max_tier("tavern"), get_global_building_max_tier("diver_tavern"))


func get_max_passive_slots() -> int:
	return 2 + (1 if get_global_building_max_tier("market") >= 2 else 0) + (1 if get_global_building_max_tier("market") >= 3 else 0)


func is_codex_unlocked() -> bool:
	return true


func get_starting_rerolls() -> int:
	var m1 := (1 if get_global_building_max_tier("market") >= 1 else 0) + (1 if get_global_building_max_tier("market") >= 3 else 0)
	var m2 := (1 if get_global_building_max_tier("dredger_market") >= 1 else 0) + (1 if get_global_building_max_tier("dredger_market") >= 3 else 0)
	return 1 + m1 + m2


func get_starting_banishes() -> int:
	var m1 := (1 if get_global_building_max_tier("market") >= 2 else 0) + (1 if get_global_building_max_tier("market") >= 4 else 0)
	var m2 := (1 if get_global_building_max_tier("dredger_market") >= 2 else 0) + (1 if get_global_building_max_tier("dredger_market") >= 4 else 0)
	return m1 + m2


func get_greed_multiplier() -> float:
	return 1.0 + get_global_building_effective_power("market") * 0.03 + get_global_building_effective_power("dredger_market") * 0.03 + get_town_prosperity_bonus()


func get_elite_blueprint_chance() -> float:
	return 0.10 + (0.06 if get_global_building_max_tier("market") >= 3 else 0.0) + (0.04 if get_global_building_max_tier("dredger_market") >= 3 else 0.0)


func get_focus_bonus() -> float:
	return (0.30 if get_global_building_max_tier("tavern") >= 4 else 0.0) + (0.25 if get_global_building_max_tier("diver_tavern") >= 4 else 0.0)


func get_focus_recharge_bonus() -> float:
	var t := get_global_building_max_tier("church")
	var base := 0.28 if t >= 4 else (0.15 if t >= 2 else 0.0)
	return base + get_global_building_effective_power("kelp_bakery") * 0.02


func get_magnet_bonus() -> float:
	return get_global_building_effective_power("bakery") * 2.5 + get_global_building_effective_power("kelp_bakery") * 2.0


# Zone 2 Non-Overlapping Cloister Getters
func get_bank_base_bonus() -> float:
	return get_global_building_effective_power("reef_mason") * 0.035


func get_posture_break_bonus() -> float:
	return get_global_building_effective_power("reef_mason") * 0.08


func get_wall_slam_bonus() -> float:
	return get_global_building_effective_power("reef_mason") * 0.10


func get_tidal_grace_window() -> float:
	var t := get_global_building_max_tier("kelp_bakery")
	return 0.16 if t >= 5 else (0.08 if t >= 3 else 0.0)


func get_dash_iframe_bonus() -> float:
	var t := get_global_building_max_tier("tide_shrine")
	return 0.10 if t >= 4 else (0.05 if t >= 2 else 0.0)


func get_focus_graze_bonus() -> float:
	return 0.25 if get_global_building_max_tier("tide_shrine") >= 3 else 0.0


func get_hydro_skim_bonus() -> float:
	return get_global_building_effective_power("diver_tavern") * 0.06


func get_pillar_impact_bonus() -> float:
	return get_global_building_effective_power("diver_tavern") * 0.08


func is_rare_pin_unlocked() -> bool:
	return get_global_building_max_tier("dredger_market") >= 2


func get_pinned_rare_rune_id() -> String:
	if not is_rare_pin_unlocked():
		return ""
	return pinned_rare_rune_id


func set_pinned_rare_rune(rune_id: String) -> bool:
	if not is_rare_pin_unlocked():
		return false
	pinned_rare_rune_id = rune_id if pinned_rare_rune_id != rune_id else ""
	save_data()
	sanctuary_changed.emit()
	return true


func is_bp_transmute_unlocked() -> bool:
	return get_global_building_max_tier("dredger_market") >= 3


func can_transmute_blueprint() -> bool:
	return is_bp_transmute_unlocked() and relic_shards >= BP_TRANSMUTE_SHARD_COST


func transmute_blueprint() -> bool:
	if not can_transmute_blueprint():
		return false
	relic_shards -= BP_TRANSMUTE_SHARD_COST
	blueprints += 1
	save_data()
	currencies_changed.emit()
	return true


# ------------------------------------------------------------------------------
# Currencies & Run Tracking
# ------------------------------------------------------------------------------

func add_relic_shards(amount: int) -> void:
	if amount <= 0:
		return
	relic_shards += amount
	save_data()
	currencies_changed.emit()


func add_blueprints(amount: int) -> void:
	if amount <= 0:
		return
	blueprints += amount
	save_data()
	currencies_changed.emit()


func add_grimoires(amount: int) -> void:
	if amount <= 0:
		return
	grimoires += amount
	save_data()


func record_run_result(wave_reached: int) -> void:
	total_runs += 1
	var unlocked_before: int = get_unlocked_tile_count()
	if wave_reached > best_wave:
		best_wave = wave_reached
	_refresh_zone_unlocks()
	save_data()
	if get_unlocked_tile_count() != unlocked_before:
		sanctuary_changed.emit()


# ------------------------------------------------------------------------------
# Legacy Blood Forge Compatibility Shims
# ------------------------------------------------------------------------------

func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))


func get_upgrade_cost(upgrade_id: String) -> int:
	var lv: int = get_upgrade_level(upgrade_id)
	return 20 + lv * 25 + lv * lv * 5


func get_upgrade_defs() -> Array[Dictionary]:
	return [
		{
			"id": "damage",
			"name": "FORGED EDGE",
			"desc": "+8% Weapon Damage per Blacksmith Power",
			"value_fmt": "+%d%% DMG" % int(round(get_damage_bonus() * 100.0)),
			"color": Color(0.92, 0.36, 0.22),
		},
		{
			"id": "ram",
			"name": "IRON IMPACT",
			"desc": "Dash Ram from Blacksmith & Tavern",
			"value_fmt": "+%d%% RAM" % int(round(get_ram_bonus() * 100.0)),
			"color": Color(0.95, 0.62, 0.22),
		},
		{
			"id": "max_hp",
			"name": "HEARTY RATIONS",
			"desc": "Starting Max HP from Bakery & Church",
			"value_fmt": "+%d HP" % get_max_hp_bonus(),
			"color": Color(0.86, 0.22, 0.28),
		},
		{
			"id": "crit",
			"name": "EXECUTIONER",
			"desc": "Crit Chance & DMG from Blacksmith",
			"value_fmt": "%d%% CRIT" % int(round(get_crit_chance() * 100.0)),
			"color": Color(0.96, 0.78, 0.28),
		},
		{
			"id": "greed",
			"name": "TOWN PROSPERITY",
			"desc": "Loot & XP from Market + Town Liveliness",
			"value_fmt": "+%d%% LOOT" % int(round((get_greed_multiplier() - 1.0) * 100.0)),
			"color": Color(0.72, 0.56, 0.94),
		},
		{
			"id": "focus",
			"name": "TAVERN REFLEX",
			"desc": "+0.30s Aim Focus at Tavern T4",
			"value_fmt": "+%.2fs" % get_focus_bonus(),
			"color": Color(0.42, 0.80, 0.90),
		},
	]


func buy_upgrade(upgrade_id: String) -> bool:
	if not upgrades.has(upgrade_id):
		return false
	var lv: int = get_upgrade_level(upgrade_id)
	if lv >= MAX_UPGRADE_LEVEL:
		return false
	var cost: int = get_upgrade_cost(upgrade_id)
	if relic_shards < cost:
		return false
	relic_shards -= cost
	upgrades[upgrade_id] = lv + 1
	save_data()
	currencies_changed.emit()
	return true


# ------------------------------------------------------------------------------
# Persistence (save_version = 3 with graceful v2 -> v3 migration)
# ------------------------------------------------------------------------------

func save_data() -> void:
	_refresh_zone_unlocks()
	_sync_active_zone_to_dict()
	var payload := {
		"save_version": SAVE_VERSION,
		"relic_shards": relic_shards,
		"blueprints": blueprints,
		"grimoires": grimoires,
		"selected_hero_id": selected_hero_id,
		"best_wave": best_wave,
		"total_runs": total_runs,
		"active_zone_id": active_zone_id,
		"selected_sector_id": selected_sector_id,
		"unlocked_zones": unlocked_zones,
		"pinned_rare_rune_id": pinned_rare_rune_id,
		"zones_data": zones_data,
		"upgrades": upgrades,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func load_data() -> void:
	_init_empty_town()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	var loaded_version: int = int(data.get("save_version", 1))
	relic_shards = maxi(0, int(data.get("relic_shards", 0)))
	blueprints = maxi(0, int(data.get("blueprints", 0)))
	grimoires = maxi(0, int(data.get("grimoires", 0)))
	selected_hero_id = str(data.get("selected_hero_id", "kip"))
	if selected_hero_id != "kip" and selected_hero_id != "bramble":
		selected_hero_id = "kip"
	best_wave = maxi(0, int(data.get("best_wave", 0)))
	total_runs = maxi(0, int(data.get("total_runs", 0)))

	var loaded_upgrades: Variant = data.get("upgrades", {})
	if typeof(loaded_upgrades) == TYPE_DICTIONARY:
		var up_dict: Dictionary = loaded_upgrades
		for key in upgrades.keys():
			upgrades[key] = clampi(int(up_dict.get(key, 0)), 0, MAX_UPGRADE_LEVEL)

	if loaded_version >= 3:
		active_zone_id = str(data.get("active_zone_id", "zone_1"))
		if active_zone_id != "zone_1" and active_zone_id != "zone_2":
			active_zone_id = "zone_1"
		selected_sector_id = str(data.get("selected_sector_id", "sector_1"))
		pinned_rare_rune_id = str(data.get("pinned_rare_rune_id", ""))
		var raw_uz: Variant = data.get("unlocked_zones", ["zone_1"])
		if typeof(raw_uz) == TYPE_ARRAY:
			unlocked_zones.clear()
			for z in (raw_uz as Array):
				unlocked_zones.append(str(z))
			if not unlocked_zones.has("zone_1"):
				unlocked_zones.insert(0, "zone_1")

		var raw_zd: Variant = data.get("zones_data", {})
		if typeof(raw_zd) == TYPE_DICTIONARY:
			zones_data = (raw_zd as Dictionary).duplicate(true)
		if not zones_data.has("zone_2"):
			zones_data["zone_2"] = {"buildings": {}, "completed": false}
		var active_entry: Variant = zones_data.get(active_zone_id, {})
		var valid_for_active := get_valid_building_ids(active_zone_id)
		if typeof(active_entry) == TYPE_DICTIONARY:
			var raw_bldgs: Variant = (active_entry as Dictionary).get("buildings", {})
			if typeof(raw_bldgs) == TYPE_DICTIONARY:
				for k in (raw_bldgs as Dictionary).keys():
					var cell := parse_tile_key(str(k))
					if not is_valid_tile(cell):
						continue
					var val: Variant = (raw_bldgs as Dictionary)[k]
					if typeof(val) == TYPE_DICTIONARY:
						var btype := _normalize_building_id(str((val as Dictionary).get("type", "")), active_zone_id)
						var tier := clampi(int((val as Dictionary).get("tier", 0)), 0, MAX_BUILDING_TIER)
						if valid_for_active.has(btype) and tier >= 1:
							town_buildings[tile_key(cell)] = {"type": btype, "tier": tier}
		_refresh_zone_unlocks()
	elif loaded_version == 2:
		# Migrate 4x4 sanctuary_grid into center of 20x20 grid (x: 8..11, y: 8..11) and remap old IDs
		var raw_grid: Variant = data.get("sanctuary_grid", [])
		if typeof(raw_grid) == TYPE_ARRAY:
			var arr: Array = raw_grid
			for i in range(mini(GRID_SIZE, arr.size())):
				var entry: Variant = arr[i]
				if typeof(entry) == TYPE_DICTIONARY:
					var cell_dict: Dictionary = entry
					var btype := _normalize_building_id(str(cell_dict.get("type", "")))
					var tier := clampi(int(cell_dict.get("tier", 0)), 0, MAX_BUILDING_TIER)
					if VALID_BUILDING_IDS.has(btype) and tier >= 1:
						var dest := _legacy_idx_to_tile(i)
						town_buildings[tile_key(dest)] = {"type": btype, "tier": tier}
		save_data()
	else:
		save_data()


func _normalize_building_id(raw_id: String, zone_id: String = "zone_1") -> String:
	if ALL_BUILDING_IDS.has(raw_id):
		return raw_id
	if LEGACY_BUILDING_MAP.has(raw_id):
		return str(LEGACY_BUILDING_MAP[raw_id])
	return ""


# ------------------------------------------------------------------------------
# Settings Persistence & Progress Reset
# ------------------------------------------------------------------------------

func has_any_progress() -> bool:
	return total_runs > 0 or relic_shards > 0 or blueprints > 0 or best_wave > 0 or not town_buildings.is_empty()


func reset_all_progress() -> void:
	relic_shards = 0
	blueprints = 0
	grimoires = 0
	selected_hero_id = "kip"
	best_wave = 0
	total_runs = 0
	active_zone_id = "zone_1"
	unlocked_zones = ["zone_1"]
	for key in upgrades.keys():
		upgrades[key] = 0
	_init_empty_town()
	save_data()
	sanctuary_changed.emit()
	currencies_changed.emit()


func set_sfx_volume(linear: float) -> void:
	sfx_volume = clampf(linear, 0.0, 1.0)
	if is_instance_valid(AudioManager) and AudioManager.has_method("set_sfx_volume"):
		AudioManager.set_sfx_volume(sfx_volume)
	save_settings()
	settings_changed.emit()


func set_screen_shake_enabled(enabled: bool) -> void:
	screen_shake_enabled = enabled
	if is_instance_valid(VFXManager) and VFXManager.has_method("set_screen_shake_enabled"):
		VFXManager.set_screen_shake_enabled(screen_shake_enabled)
	save_settings()
	settings_changed.emit()


func apply_settings() -> void:
	if is_instance_valid(AudioManager) and AudioManager.has_method("set_sfx_volume"):
		AudioManager.set_sfx_volume(sfx_volume)
	if is_instance_valid(VFXManager) and VFXManager.has_method("set_screen_shake_enabled"):
		VFXManager.set_screen_shake_enabled(screen_shake_enabled)


func save_settings() -> void:
	var payload := {
		"sfx_volume": sfx_volume,
		"screen_shake_enabled": screen_shake_enabled,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	sfx_volume = clampf(float(data.get("sfx_volume", 1.0)), 0.0, 1.0)
	screen_shake_enabled = bool(data.get("screen_shake_enabled", true))
