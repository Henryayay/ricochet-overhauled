class_name CharacterData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var title: String = ""
@export var bio: String = ""
@export var weapon_name: String = ""
@export var passive_name: String = ""
@export var passive_desc: String = ""
@export var physics_tag: String = ""
@export var playable: bool = true
@export var accent_color: Color = Color(0.25, 0.9, 1.0)
@export var secondary_color: Color = Color(1.0, 0.85, 0.25)

@export var base_hp: int = 5
@export var max_launch_speed: float = 690.0
@export var brake_damping: float = 0.15
@export var wall_bounce_retention: float = 0.98
@export var base_weapon_damage: float = 42.0
@export var base_ram_damage: float = 28.0
@export var magnet_radius: float = 68.0
@export var focus_duration: float = 1.2
