class_name EnemyData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var role_tag: String = ""
@export var base_hp: float = 30.0
@export var hp_per_wave: float = 8.0
@export var move_speed: float = 55.0
@export var xp_value: float = 10.0
@export var shard_value: int = 3
@export var is_swarmer: bool = false
@export var is_spiked: bool = false
@export var is_bumper: bool = false
@export var is_boss: bool = false
@export var has_front_shield: bool = false
@export var shield_arc_dot: float = 0.35
@export var contact_damage: int = 1
@export var collision_radius: float = 12.0


func get_hp_for_wave(wave: int) -> float:
	return base_hp + hp_per_wave * float(maxi(wave, 1))
