class_name TraitData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var short_desc: String = ""
@export var level_descriptions: Array[String] = []
@export var accent_color: Color = Color(0.4, 0.85, 1.0)
@export var category: String = "ricochet"
@export var kind: String = "rune" # "rune" or "passive"
@export var aspect: String = "crimson" # "crimson" | "volt" | "prism" | "abyss"
@export var is_rare: bool = false
@export var max_level: int = 3


func is_rune() -> bool:
	return kind == "rune"


func is_passive() -> bool:
	return kind == "passive"


func get_description_for_level(level: int) -> String:
	if level_descriptions.is_empty():
		return short_desc
	var idx: int = clampi(level - 1, 0, level_descriptions.size() - 1)
	return level_descriptions[idx]
