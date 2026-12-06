class_name FusionRecipe
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var trait_a: String = ""
@export var trait_b: String = ""
@export var short_desc: String = ""
@export var accent_color: Color = Color(1.0, 0.82, 0.25)
@export var tier: int = 1 # 1 = Tier-1 Evolution (2x Lv.3 Runes), 2 = Tier-2 Apex Hybrid (2x Tier-1 Evolutions)


func involves(trait_id: String) -> bool:
	return trait_a == trait_id or trait_b == trait_id


func get_partner(trait_id: String) -> String:
	if trait_a == trait_id:
		return trait_b
	if trait_b == trait_id:
		return trait_a
	return ""


func is_apex() -> bool:
	return tier >= 2
