extends Node

const SAVE_PATH := "user://ricochet_zero_save.json"
const MAX_UPGRADE_LEVEL := 10

var relic_shards: int = 0
var grimoires: int = 0
var selected_hero_id: String = "kip"
var best_wave: int = 0
var total_runs: int = 0

var upgrades: Dictionary = {
	"damage": 0,
	"ram": 0,
	"max_hp": 0,
	"crit": 0,
	"greed": 0,
	"focus": 0,
	"magnet": 0,
}


func _ready() -> void:
	load_data()


func get_damage_bonus() -> float:
	return float(upgrades.get("damage", 0)) * 0.15


func get_ram_bonus() -> float:
	return float(upgrades.get("ram", 0)) * 0.18


func get_max_hp_bonus() -> int:
	return int(upgrades.get("max_hp", 0))


func get_crit_chance() -> float:
	return float(upgrades.get("crit", 0)) * 0.07


func get_crit_damage_bonus() -> float:
	return float(upgrades.get("crit", 0)) * 0.12


func get_greed_multiplier() -> float:
	return 1.0 + float(upgrades.get("greed", 0)) * 0.20


func get_focus_bonus() -> float:
	return float(upgrades.get("focus", 0)) * 0.25


func get_magnet_bonus() -> float:
	return float(upgrades.get("magnet", 0)) * 12.0 + float(upgrades.get("focus", 0)) * 14.0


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
			"desc": "+15% Weapon Damage",
			"value_fmt": "+%d%% DMG" % int(round(get_damage_bonus() * 100.0)),
			"color": Color(0.92, 0.36, 0.22),
		},
		{
			"id": "ram",
			"name": "IRON IMPACT",
			"desc": "+18% Dash Ram Damage",
			"value_fmt": "+%d%% RAM" % int(round(get_ram_bonus() * 100.0)),
			"color": Color(0.95, 0.62, 0.22),
		},
		{
			"id": "max_hp",
			"name": "BLOOD VITALITY",
			"desc": "+1 Starting Max HP",
			"value_fmt": "+%d HP" % get_max_hp_bonus(),
			"color": Color(0.86, 0.22, 0.28),
		},
		{
			"id": "crit",
			"name": "EXECUTIONER",
			"desc": "+7% Crit Chance, +12% Crit DMG",
			"value_fmt": "%d%% CRIT" % int(round(get_crit_chance() * 100.0)),
			"color": Color(0.96, 0.78, 0.28),
		},
		{
			"id": "greed",
			"name": "RELIC GREED",
			"desc": "+20% Shards & XP Earned",
			"value_fmt": "+%d%% LOOT" % int(round((get_greed_multiplier() - 1.0) * 100.0)),
			"color": Color(0.72, 0.56, 0.94),
		},
		{
			"id": "focus",
			"name": "CHRONOS EYE",
			"desc": "+0.25s Aim Focus & +14px Magnet",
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
	return true


func add_relic_shards(amount: int) -> void:
	if amount <= 0:
		return
	relic_shards += amount
	save_data()


func add_grimoires(amount: int) -> void:
	if amount <= 0:
		return
	grimoires += amount
	save_data()


func record_run_result(wave_reached: int) -> void:
	total_runs += 1
	if wave_reached > best_wave:
		best_wave = wave_reached
	save_data()


func save_data() -> void:
	var payload := {
		"relic_shards": relic_shards,
		"grimoires": grimoires,
		"selected_hero_id": selected_hero_id,
		"best_wave": best_wave,
		"total_runs": total_runs,
		"upgrades": upgrades,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func load_data() -> void:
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
	relic_shards = int(data.get("relic_shards", 0))
	grimoires = int(data.get("grimoires", 0))
	selected_hero_id = str(data.get("selected_hero_id", "kip"))
	if selected_hero_id != "kip" and selected_hero_id != "bramble":
		selected_hero_id = "kip"
	best_wave = int(data.get("best_wave", 0))
	total_runs = int(data.get("total_runs", 0))
	var loaded_upgrades: Variant = data.get("upgrades", {})
	if typeof(loaded_upgrades) == TYPE_DICTIONARY:
		for key in upgrades.keys():
			upgrades[key] = clampi(int(loaded_upgrades.get(key, 0)), 0, MAX_UPGRADE_LEVEL)
