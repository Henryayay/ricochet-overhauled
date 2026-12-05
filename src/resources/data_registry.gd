class_name DataRegistry
extends RefCounted

static var _initialized: bool = false
static var _heroes: Dictionary = {}
static var _hero_order: Array[String] = ["kip", "bramble", "vesper", "volt"]
static var _traits: Dictionary = {}
static var _trait_order: Array[String] = [
	"wall_spark",
	"shockwave_brake",
	"cryo_wake",
	"split_shot",
	"phase_graze",
	"kinetic_leech",
	"overclock_capacitor",
	"gravity_snare",
]
static var _fusions: Dictionary = {}
static var _fusion_order: Array[String] = [
	"prism_storm",
	"shatter_nova",
	"chrono_surge",
	"singularity_pinball",
	"seismic_resonance",
]
static var _enemies: Dictionary = {}
static var _sectors: Dictionary = {}


static func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_init_heroes()
	_init_traits()
	_init_fusions()
	_init_enemies()
	_init_sectors()


static func _init_heroes() -> void:
	var kip := CharacterData.new()
	kip.id = "kip"
	kip.display_name = "Vael"
	kip.title = "The Ashbound Hunter"
	kip.bio = "A grim crypt stalker armed with a runed iron arbalest. Stops on a dime to loose piercing bolts."
	kip.weapon_name = "Runed Iron Rail-Bow"
	kip.passive_name = "Hunter's Momentum"
	kip.passive_desc = "Wall ricochets sharpen speed (+5%/bounce) and build Charge Tiers for devastating piercers."
	kip.physics_tag = "Dead Stop (0.12x) • Piercing Rail Lance"
	kip.playable = true
	kip.accent_color = Color(0.45, 0.82, 0.92)
	kip.secondary_color = Color(0.92, 0.72, 0.34)
	kip.base_hp = 5
	kip.max_launch_speed = 535.0
	kip.brake_damping = 0.12
	kip.wall_bounce_retention = 0.90
	kip.base_weapon_damage = 50.0
	kip.base_ram_damage = 34.0
	kip.magnet_radius = 74.0
	kip.focus_duration = 2.0
	_heroes[kip.id] = kip

	var bramble := CharacterData.new()
	bramble.id = "bramble"
	bramble.display_name = "Torin"
	bramble.title = "The Cinder Breacher"
	bramble.bio = "Scarred dungeon sapper hauling a furnace blunderbuss. Blasts backward off heavy flak volleys."
	bramble.weapon_name = "Cinder Blunderbuss"
	bramble.passive_name = "Forge Recoil"
	bramble.passive_desc = "Slamming a wall within 0.55s of Firing grants +1 Charge Tier & +30% Focus!"
	bramble.physics_tag = "Recoil Blast (-0.58x) • Shield-Shattering Flak"
	bramble.playable = true
	bramble.accent_color = Color(0.92, 0.34, 0.18)
	bramble.secondary_color = Color(0.96, 0.72, 0.26)
	bramble.base_hp = 6
	bramble.max_launch_speed = 505.0
	bramble.brake_damping = -0.58
	bramble.wall_bounce_retention = 0.90
	bramble.base_weapon_damage = 58.0
	bramble.base_ram_damage = 40.0
	bramble.magnet_radius = 70.0
	bramble.focus_duration = 2.0
	_heroes[bramble.id] = bramble

	var vesper := CharacterData.new()
	vesper.id = "vesper"
	vesper.display_name = "Vesper"
	vesper.title = "The Blood-Moon Blade"
	vesper.bio = "Silent executioner who carves triple bank angles with rebounding obsidian chakrams."
	vesper.weapon_name = "Obsidian Chakrams"
	vesper.passive_name = "Crimson Geometry"
	vesper.passive_desc = "Chakrams gain +35% damage per wall ricochet."
	vesper.physics_tag = "Glide Brake (0.38x) • Rebounding Blades"
	vesper.playable = false
	vesper.accent_color = Color(0.72, 0.36, 0.88)
	vesper.secondary_color = Color(0.92, 0.88, 0.94)
	vesper.base_hp = 5
	vesper.max_launch_speed = 545.0
	vesper.brake_damping = 0.38
	vesper.wall_bounce_retention = 0.90
	vesper.base_weapon_damage = 42.0
	vesper.base_ram_damage = 28.0
	vesper.magnet_radius = 76.0
	vesper.focus_duration = 2.1
	_heroes[vesper.id] = vesper

	var volt := CharacterData.new()
	volt.id = "volt"
	volt.display_name = "Marrow"
	volt.title = "The Iron Reliquary"
	volt.bio = "Bound knight-automaton anchoring cursed storm pylons into dungeon masonry."
	volt.weapon_name = "Storm Pylons"
	volt.passive_name = "Iron Circuit"
	volt.passive_desc = "Linking 3 wall pylons ignites a crackling lightning snare across the chamber."
	volt.physics_tag = "Anchor Stop (0.0x) • Arc Tether"
	volt.playable = false
	volt.accent_color = Color(0.92, 0.68, 0.22)
	volt.secondary_color = Color(0.32, 0.82, 0.76)
	volt.base_hp = 6
	volt.max_launch_speed = 495.0
	volt.brake_damping = 0.0
	volt.wall_bounce_retention = 0.88
	volt.base_weapon_damage = 44.0
	volt.base_ram_damage = 36.0
	volt.magnet_radius = 80.0
	volt.focus_duration = 2.0
	_heroes[volt.id] = volt


static func _init_traits() -> void:
	_add_trait(
		"wall_spark",
		"Rune-Spark",
		"Wall bounces fire perpendicular arcane sparks into the arena.",
		[
			"Wall bounces fire 1 perpendicular Rune-Spark into the arena.",
			"Wall bounces fire 2 perpendicular Rune-Sparks (+20% damage).",
			"Wall bounces fire 3 piercing Rune-Sparks (+40% damage).",
		],
		Color(0.32, 0.88, 1.0),
		"ricochet"
	)
	_add_trait(
		"shockwave_brake",
		"Quake Brake",
		"Brake & Fire unleashes a bullet-clearing shockwave blast.",
		[
			"Brake & Fire emits a 75px shockwave that clears enemy bullets.",
			"Brake & Fire emits a 105px shockwave (+35% blast damage).",
			"Brake & Fire emits a massive 135px shockwave (+70% blast damage).",
		],
		Color(1.0, 0.62, 0.24),
		"brake"
	)
	_add_trait(
		"cryo_wake",
		"Frost Wake",
		"High-speed flight leaves icy slipstream zones that chill enemies.",
		[
			"Flying >400 px/s drops frost zones chilling enemies (-30% speed, 3s).",
			"Frost zones chill enemies by -45% speed and deal light frostbite.",
			"Frost zones chill enemies by -60% speed and widen their slipstream.",
		],
		Color(0.48, 0.92, 1.0),
		"momentum"
	)
	_add_trait(
		"split_shot",
		"Volley Split",
		"Brake & Fire launches additional angled side projectiles.",
		[
			"Brake & Fire adds +1 angled side shot (-20% damage per split).",
			"Brake & Fire adds +2 angled side shots (-20% damage per split).",
			"Brake & Fire adds +3 wide-fan side shots (-20% damage per split).",
		],
		Color(0.98, 0.85, 0.30),
		"brake"
	)
	_add_trait(
		"phase_graze",
		"Blink Graze",
		"Grazing enemy bullets during Focus Ring refills Focus & grants Charge.",
		[
			"Grazing bullets in Focus Ring restores 20% Focus & +1 Charge Tier.",
			"Grazing bullets in Focus Ring restores 30% Focus & +1 Charge Tier.",
			"Grazing bullets in Focus Ring restores 40% Focus & +1 Charge Tier.",
		],
		Color(0.80, 0.50, 1.0),
		"focus"
	)
	_add_trait(
		"kinetic_leech",
		"Soul Leech",
		"High-speed ramming restores momentum and detonates slain foes.",
		[
			"Ramming boosts speed +15% and triggers a mini-blast on kill.",
			"Ramming boosts speed +22% and triggers a wider blast on kill.",
			"Ramming boosts speed +30% and triggers a fierce blast on kill.",
		],
		Color(0.32, 0.96, 0.62),
		"momentum"
	)
	_add_trait(
		"overclock_capacitor",
		"Overcharge Rune",
		"Unlocks Tier 4 OVERDRIVE (4.5x) and boosts bounce speed retention.",
		[
			"Unlocks Tier 4 OVERDRIVE (4.5x dmg) & +6% bounce speed retention.",
			"Tier 4 OVERDRIVE (4.5x dmg) & +10% bounce speed retention.",
			"Tier 4 OVERDRIVE (4.5x dmg) & +14% bounce speed retention.",
		],
		Color(1.0, 0.92, 0.32),
		"ricochet"
	)
	_add_trait(
		"gravity_snare",
		"Vortex Snare",
		"Weapon hits and Brake & Fire pull nearby enemies inward.",
		[
			"Weapon hits & Brake & Fire gently pull nearby foes inward (95px).",
			"Stronger inward vortex pull across 125px radius.",
			"Crushing gravity snare across 155px radius.",
		],
		Color(0.62, 0.42, 1.0),
		"brake"
	)


static func _add_trait(
	id: String,
	display_name: String,
	short_desc: String,
	level_descs: Array[String],
	color: Color,
	category: String
) -> void:
	var t := TraitData.new()
	t.id = id
	t.display_name = display_name
	t.short_desc = short_desc
	t.level_descriptions = level_descs
	t.accent_color = color
	t.category = category
	t.max_level = 3
	_traits[id] = t


static func _init_fusions() -> void:
	_add_fusion(
		"prism_storm",
		"Prism Storm",
		"wall_spark",
		"split_shot",
		"Every wall bounce fires a 3-way fan of your Signature Weapon at 50% power!",
		Color(0.45, 0.95, 1.0)
	)
	_add_fusion(
		"shatter_nova",
		"Shatter Nova",
		"shockwave_brake",
		"cryo_wake",
		"Brake & Fire detonates ALL active Frost Wake nodes simultaneously for 3x Shatter damage!",
		Color(0.55, 0.92, 1.0)
	)
	_add_fusion(
		"chrono_surge",
		"Chrono Surge",
		"phase_graze",
		"overclock_capacitor",
		"Reaching Tier 3+ grants 0.5s bullet-eating Overdrive; grazing fires homing lightning sparks!",
		Color(1.0, 0.88, 0.35)
	)
	_add_fusion(
		"singularity_pinball",
		"Singularity Pinball",
		"kinetic_leech",
		"gravity_snare",
		"Ramming sweeps nearby foes into a trailing vortex; Brake & Fire obliterates the cluster!",
		Color(0.82, 0.45, 1.0)
	)
	_add_fusion(
		"seismic_resonance",
		"Seismic Resonance",
		"wall_spark",
		"shockwave_brake",
		"Your last 2 wall bounce points echo your Brake & Fire shockwave simultaneously!",
		Color(1.0, 0.65, 0.25)
	)


static func _add_fusion(
	id: String,
	display_name: String,
	trait_a: String,
	trait_b: String,
	short_desc: String,
	color: Color
) -> void:
	var f := FusionRecipe.new()
	f.id = id
	f.display_name = display_name
	f.trait_a = trait_a
	f.trait_b = trait_b
	f.short_desc = short_desc
	f.accent_color = color
	_fusions[id] = f


static func _init_enemies() -> void:
	_add_enemy("shadow_bat", "Shadow Bat", "Swarmer", 20.0, 4.0, 72.0, 8.0, 2, true, false, false, false, false, 0.35, 1, 10.0)
	_add_enemy("shield_slime", "Shield-Slime", "Front Shield", 60.0, 18.0, 42.0, 18.0, 5, false, false, false, false, true, 0.35, 1, 14.0)
	_add_enemy("rune_totem", "Rune Totem", "Live Bumper", 140.0, 35.0, 26.0, 26.0, 8, false, false, true, false, false, 0.35, 1, 15.0)
	_add_enemy("lantern_eye", "Lantern-Eye", "Sniper", 45.0, 12.0, 54.0, 16.0, 5, false, false, false, false, false, 0.35, 1, 12.0)
	_add_enemy("puffer_shroom", "Puffer-Shroom", "Spiked Hazard", 50.0, 14.0, 38.0, 18.0, 5, false, true, false, false, false, 0.35, 1, 12.0)
	_add_enemy("royal_slime", "Royal Shield-Slime", "Mini-Boss", 850.0, 0.0, 48.0, 85.0, 30, false, false, false, true, true, 0.35, 1, 21.0)
	_add_enemy("crystal_warden", "The Runic Crystal Warden", "Sector Boss", 2600.0, 0.0, 34.0, 180.0, 75, false, false, false, true, true, 0.35, 1, 29.0)


static func _add_enemy(
	id: String,
	display_name: String,
	role_tag: String,
	base_hp: float,
	hp_per_wave: float,
	move_speed: float,
	xp_value: float,
	shard_value: int,
	is_swarmer: bool,
	is_spiked: bool,
	is_bumper: bool,
	is_boss: bool,
	has_front_shield: bool,
	shield_arc_dot: float,
	contact_damage: int,
	collision_radius: float
) -> void:
	var e := EnemyData.new()
	e.id = id
	e.display_name = display_name
	e.role_tag = role_tag
	e.base_hp = base_hp
	e.hp_per_wave = hp_per_wave
	e.move_speed = move_speed
	e.xp_value = xp_value
	e.shard_value = shard_value
	e.is_swarmer = is_swarmer
	e.is_spiked = is_spiked
	e.is_bumper = is_bumper
	e.is_boss = is_boss
	e.has_front_shield = has_front_shield
	e.shield_arc_dot = shield_arc_dot
	e.contact_damage = contact_damage
	e.collision_radius = collision_radius
	_enemies[id] = e


static func _init_sectors() -> void:
	var s1 := SectorData.new()
	s1.id = "sector_1"
	s1.display_name = "Mossy Rune Pit"
	s1.subtitle = "Sector 1 — 45° Chamfered Dungeon Vault"
	s1.total_waves = 10
	s1.arena_rect = Rect2(16, 44, 328, 580)
	s1.chamfer_size = 34.0
	s1.floor_tint = Color(0.11, 0.13, 0.20, 1.0)
	s1.rune_color = Color(0.24, 0.85, 0.96, 1.0)
	_sectors[s1.id] = s1


static func get_hero(id: String) -> CharacterData:
	_ensure_initialized()
	if _heroes.has(id):
		return _heroes[id]
	return _heroes["kip"]


static func get_all_heroes() -> Array[CharacterData]:
	_ensure_initialized()
	var result: Array[CharacterData] = []
	for id in _hero_order:
		result.append(_heroes[id])
	return result


static func get_playable_heroes() -> Array[CharacterData]:
	_ensure_initialized()
	var result: Array[CharacterData] = []
	for id in _hero_order:
		var hero: CharacterData = _heroes[id]
		if hero.playable:
			result.append(hero)
	return result


static func get_trait(id: String) -> TraitData:
	_ensure_initialized()
	return _traits.get(id, null)


static func get_all_traits() -> Array[TraitData]:
	_ensure_initialized()
	var result: Array[TraitData] = []
	for id in _trait_order:
		result.append(_traits[id])
	return result


static func get_all_trait_ids() -> Array[String]:
	_ensure_initialized()
	return _trait_order.duplicate()


static func get_fusion(id: String) -> FusionRecipe:
	_ensure_initialized()
	return _fusions.get(id, null)


static func get_all_fusions() -> Array[FusionRecipe]:
	_ensure_initialized()
	var result: Array[FusionRecipe] = []
	for id in _fusion_order:
		result.append(_fusions[id])
	return result


static func get_fusions_involving(trait_id: String) -> Array[FusionRecipe]:
	_ensure_initialized()
	var result: Array[FusionRecipe] = []
	for id in _fusion_order:
		var recipe: FusionRecipe = _fusions[id]
		if recipe.involves(trait_id):
			result.append(recipe)
	return result


static func find_fusion_for_pair(a: String, b: String) -> FusionRecipe:
	_ensure_initialized()
	for id in _fusion_order:
		var recipe: FusionRecipe = _fusions[id]
		if (recipe.trait_a == a and recipe.trait_b == b) or (recipe.trait_a == b and recipe.trait_b == a):
			return recipe
	return null


static func get_enemy(id: String) -> EnemyData:
	_ensure_initialized()
	return _enemies.get(id, null)


static func get_all_enemies() -> Array[EnemyData]:
	_ensure_initialized()
	var result: Array[EnemyData] = []
	for e in _enemies.values():
		result.append(e)
	return result


static func get_sector(id: String = "sector_1") -> SectorData:
	_ensure_initialized()
	return _sectors.get(id, _sectors["sector_1"])
