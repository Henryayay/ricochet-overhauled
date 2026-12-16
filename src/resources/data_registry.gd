class_name DataRegistry
extends RefCounted

static var _initialized: bool = false
static var _heroes: Dictionary = {}
static var _hero_order: Array[String] = ["kip", "bramble", "vesper", "volt"]

const ASPECT_ORDER: Array[String] = ["crimson", "volt", "prism", "abyss"]
const ASPECT_DEFS: Dictionary = {
	"crimson": {
		"id": "crimson",
		"name": "CRIMSON",
		"color": Color(0.96, 0.28, 0.34),
		"t1_title": "Blood Catalyst",
		"t1_desc": "3+ Pips: Foes with 2+ statuses take +18% status & crit DMG.",
		"t2_title": "Crimson Dominion",
		"t2_desc": "6+ Pips: +30% multi-status DMG; Bank kills build +2 Blood Surge / Chalice.",
	},
	"volt": {
		"id": "volt",
		"name": "VOLT",
		"color": Color(0.30, 0.90, 1.0),
		"t1_title": "Kinetic Overclock",
		"t1_desc": "3+ Pips: Every 2nd bounce grants +12% speed & +0.15s Focus.",
		"t2_title": "Arc Surge",
		"t2_desc": "6+ Pips: Every 2nd bounce fires an aimed static lance down your exit path.",
	},
	"prism": {
		"id": "prism",
		"name": "PRISM",
		"color": Color(0.74, 0.62, 1.0),
		"t1_title": "Refraction Edge",
		"t1_desc": "3+ Pips: +15% Bank Crit DMG & +1 bounce on refracted shards/echoes.",
		"t2_title": "Mirror Facet",
		"t2_desc": "6+ Pips: Bank Crits refract twin ±22 deg aimed prism rays (0.4s CD).",
	},
	"abyss": {
		"id": "abyss",
		"name": "ABYSS",
		"color": Color(0.92, 0.72, 0.34),
		"t1_title": "Tectonic Weight",
		"t1_desc": "3+ Pips: Wall-slams & enemy collisions deal +35% crush DMG & stagger.",
		"t2_title": "Breaker Mantle",
		"t2_desc": "6+ Pips: Charge T2+ slams crack front shields & deal +35% Boss Posture DMG.",
	},
}

static var _traits: Dictionary = {}
static var _rune_order: Array[String] = [
	"crimson_fang",
	"ember_brand",
	"rime_shard",
	"storm_conduit",
	"phantom_echo",
	"void_tether",
	"vampiric_rune",
	"executioner_brand",
	# Zone 2 Sunken Temple Runes (2 Standard + 4 Rare)
	"tidal_crest",
	"sandstone_seal",
	"maelstrom_core",
	"shatterglass_tide",
	"sunken_oath",
	"abyssal_resonance",
]
static var _passive_order: Array[String] = [
	"ricochet_mastery",
	"deadeye_scope",
	"parry_guard",
	"blood_chalice",
	"iron_spurs",
	"glass_fang",
	"tempo_surge",
	"executioner_toll",
	# Zone 2 Sunken Temple Passives
	"current_rider",
	"pillar_breaker",
	"acute_geometry",
	"dredgers_luck",
]
static var _trait_order: Array[String] = []

static var _fusions: Dictionary = {}
static var _tier1_evolution_order: Array[String] = [
	"hemo_pyre",
	"glacial_storm",
	"astral_lance",
	"abyssal_maul",
	"frost_shatter",
	"reaper_oath",
	# Zone 2 Sunken Temple Evolutions
	"riptide_crusher",
	"monsoon_arc",
	"crystalline_tomb",
	"abyssal_whirlpool",
	"prismatic_undertow",
	"trench_guillotine",
	"sirens_chalice",
]
static var _tier2_apex_order: Array[String] = [
	"eclipse_singularity",
	"tempest_of_ruin",
	"crimson_sovereign",
	# Zone 2 Sunken Temple Apex Hybrids
	"leviathan_maelstrom",
	"sovereign_of_the_deep",
	"tempest_refraction",
]
static var _fusion_order: Array[String] = []

static var _enemies: Dictionary = {}
static var _sectors: Dictionary = {}


static func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_trait_order.clear()
	_trait_order.append_array(_rune_order)
	_trait_order.append_array(_passive_order)
	_fusion_order.clear()
	_fusion_order.append_array(_tier1_evolution_order)
	_fusion_order.append_array(_tier2_apex_order)
	_init_heroes()
	_init_traits()
	_init_fusions()
	_init_enemies()
	_init_sectors()


static func _init_heroes() -> void:
	var kip := CharacterData.new()
	kip.id = "kip"
	kip.display_name = "Vael"
	kip.title = "Precision Sniper-Assassin"
	kip.bio = "A grim crypt stalker wielding a Runed Rail-Lance. Stops on a dime to thread ricocheting piercers."
	kip.weapon_name = "Runed Rail-Lance"
	kip.passive_name = "Hunter's Momentum"
	kip.passive_desc = "1 ricocheting piercing beam per launch; Max Charge phases through bullets."
	kip.physics_tag = "Dead Stop (0.12x) • 1 Ricochet Beam"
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
	bramble.title = "Heavy Recoil-Brawler"
	bramble.bio = "Scarred dungeon sapper hauling a Cinder Blunderbuss. Blasts backward off heavy flak shells."
	bramble.weapon_name = "Cinder Blunderbuss"
	bramble.passive_name = "Forge Recoil"
	bramble.passive_desc = "2 recoil flak shells per launch; close blasts & wall-slams hit harder."
	bramble.physics_tag = "Recoil Blast (-0.58x) • 2 Flak Shells"
	bramble.playable = true
	bramble.accent_color = Color(0.92, 0.34, 0.18)
	bramble.secondary_color = Color(0.96, 0.72, 0.26)
	bramble.base_hp = 6
	bramble.max_launch_speed = 505.0
	bramble.brake_damping = -0.58
	bramble.wall_bounce_retention = 0.90
	bramble.base_weapon_damage = 62.0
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
	# --------------------------------------------------------------------------
	# 14 Active Runes (8 Standard + 6 Rare, kind = "rune", max_level = 3)
	# 100% universal across Zone 1 & Zone 2 with distinct kinetic mechanics.
	# --------------------------------------------------------------------------
	_add_trait(
		"crimson_fang",
		"Crimson Fang",
		"Inflicts Bleed; rams & heavy knocks Rupture bleeding foes for burst DMG.",
		[
			"Hits inflict 1 Bleed stack; moving foes bleed +50% faster; rams/knocks Rupture (+12%/stack).",
			"Hits inflict 2 Bleed stacks; Rupture deals +18% per stack.",
			"Hits inflict 3 Bleed stacks; Rupture deals +24% per stack.",
		],
		Color(0.92, 0.20, 0.28),
		"bleed",
		"rune",
		false,
		"crimson"
	)
	_add_trait(
		"ember_brand",
		"Ember Brand",
		"Ignites foes; burning kills erupt (26px) & drop Cinder Coals that superheat Burn.",
		[
			"Hits inflict Burn DoT; burning kills splash 26px & drop 2.5s Cinder Coals (+25% Burn).",
			"Stronger Burn (+40% DoT); consuming Cinder Coals grants +35% Burn.",
			"Searing Burn (+80% DoT); consuming Cinder Coals grants +45% Burn & spreads embers.",
		],
		Color(1.0, 0.46, 0.16),
		"burn",
		"rune",
		false,
		"crimson"
	)
	_add_trait(
		"rime_shard",
		"Rime Shard",
		"Chills & Brittle (+DMG); Bank-hitting Brittle foes fires a Cryo-Crack ice shard.",
		[
			"Hits inflict Frostbite (-25% speed) & Brittle (+20% DMG); Bank hits fire a Cryo shard (+0.2s Focus).",
			"Frostbite (-35% speed) & Brittle (+28% DMG); stronger Cryo shard (42% DMG).",
			"Frostbite (-45% speed) & Brittle (+35% DMG); piercing Cryo shard (52% DMG).",
		],
		Color(0.45, 0.88, 1.0),
		"frost",
		"rune",
		false,
		"prism"
	)
	_add_trait(
		"storm_conduit",
		"Storm Conduit",
		"Chain lightning on hits; 2 wall bounces stitch an Arc Wire across the arena.",
		[
			"Hits & bounces arc chain lightning to 1 foe; 2 wall bounces stitch a 1.8s Arc Wire.",
			"Chain lightning jumps to 2 foes (+12% arc); stronger Arc Wire (40% DMG).",
			"Chain lightning jumps to 3 foes (+24% arc); high-voltage Arc Wire (52% DMG).",
		],
		Color(0.42, 0.82, 1.0),
		"lightning",
		"rune",
		false,
		"volt"
	)
	_add_trait(
		"phantom_echo",
		"Phantom Echo",
		"Delayed echo strike along aim; firing through an echo wake boosts power +20%.",
		[
			"Fires a delayed echo strike at 38% power; overlapping an active echo boosts +20%.",
			"Delayed echo deals 50% power (+1 Vael bounce) with sharper impact.",
			"Delayed echo deals 65% power (+1 Vael bounce) and copies Rune statuses.",
		],
		Color(0.76, 0.56, 1.0),
		"echo",
		"rune",
		false,
		"prism"
	)
	_add_trait(
		"void_tether",
		"Void Tether",
		"Micro-pull grouping foes into bank lines; collided foes Clack for crush DMG.",
		[
			"Hits & bounces emit a 32px pull; pulled foes colliding within 26px Clack (25% DMG).",
			"Stronger 40px pull; Clack deals 35% Weapon DMG.",
			"Dense 48px pull; Clack deals 45% Weapon DMG.",
		],
		Color(0.62, 0.36, 0.96),
		"void",
		"rune",
		false,
		"abyss"
	)
	_add_trait(
		"vampiric_rune",
		"Vampiric Rune",
		"Rare: Bleed & Bank-Crit kills charge Blood Surge (+1 HP & +1 Charge pulse).",
		[
			"Bleed & Bank-Crit kills build Blood Surge (+1.0/kill; 18 = +1 HP & 44px Charge pulse).",
			"Faster Blood Surge (+1.4 charge per Bleed/Bank-Crit kill; 18 = +1 HP).",
			"Rapid Blood Surge (+1.8 charge per Bleed/Bank-Crit kill; 18 = +1 HP).",
		],
		Color(0.84, 0.14, 0.34),
		"blood",
		"rune",
		true,
		"crimson"
	)
	_add_trait(
		"executioner_brand",
		"Executioner's Brand",
		"Rare: Stacks Hunter's Mark, executes low-HP foes, and refunds +1 launch shot.",
		[
			"Hits stack Hunter's Mark (+12% DMG/stack); executes <15% HP & refunds +1 shot (1/launch).",
			"Hunter's Mark stacks; executes non-bosses below 20% HP & refunds +1 shot.",
			"Hunter's Mark stacks; executes non-bosses below 24% HP & refunds +1 shot.",
		],
		Color(0.98, 0.78, 0.24),
		"execute",
		"rune",
		true,
		"crimson"
	)
	_add_trait(
		"tidal_crest",
		"Tidal Crest",
		"Weapon hits & Brake-Fire launch a 36px Hydro-Surge that Soaks & shoves foes.",
		[
			"Weapon hits & Brake-Fire surge 36px forward, Soaking (+25% Volt/Prism/Tide DMG) & shoving.",
			"Hydro-Surge deals 35% Weapon DMG with stronger knockback toward walls.",
			"Hydro-Surge deals 45% Weapon DMG with heavy knockback (+30% Soaked DMG).",
		],
		Color(0.22, 0.80, 0.96),
		"tide",
		"rune",
		false,
		"volt"
	)
	_add_trait(
		"sandstone_seal",
		"Sandstone Seal",
		"Calcifies foes (-speed) & amplifies ALL wall, corner, and pillar slam crushes.",
		[
			"Hits Calcify (-20% speed) & deal +30% wall/corner/pillar slam crush DMG.",
			"Stronger Calcify (-28% speed) & +48% wall-slam crush DMG.",
			"Heavy Calcify (-35% speed) & +68% slam DMG; wall slams Petrify non-bosses (0.6s).",
		],
		Color(0.84, 0.68, 0.42),
		"earth",
		"rune",
		false,
		"abyss"
	)
	_add_trait(
		"maelstrom_core",
		"Maelstrom Core",
		"Rare: Bank hits plant 3.2s Maelstrom Beacons; shooting or dashing them pulls & crushes.",
		[
			"Rare: Bank hits plant 3.2s Beacons (max 2); hit/dash them for 42px whirlpool pull & crush.",
			"Stronger 46px whirlpool dealing 48% Hydro crush DMG to dragged targets.",
			"Dense 50px whirlpool grinding packed foes for 60% Hydro crush DMG.",
		],
		Color(0.20, 0.88, 0.84),
		"vortex",
		"rune",
		true,
		"abyss"
	)
	_add_trait(
		"shatterglass_tide",
		"Shatterglass Tide",
		"Rare: Hitting any status-afflicted foe refracts 2-3 aimed rebound Prism Splinters.",
		[
			"Rare: Hitting any statused foe refracts 2 aimed rebound splinters (32% DMG, 1 bounce).",
			"Refracts 3 aimed rebound splinters (38% Weapon DMG, 1 bounce).",
			"Refracts 3 piercing splinters (45% Weapon DMG) down mirrored bank vectors.",
		],
		Color(0.60, 0.94, 1.0),
		"crystal",
		"rune",
		true,
		"prism"
	)
	_add_trait(
		"sunken_oath",
		"Sunken Oath",
		"Rare: Every wall, corner, or pillar rebound stacks Oath (+Bank DMG & Boss Posture).",
		[
			"Rare: Each rebound stacks Oath (+10% Bank DMG, max 4) & +20% Boss Posture break.",
			"+14% Bank DMG per rebound (max 4) & +32% Boss Posture break.",
			"+18% Bank DMG per rebound (max 4) & +45% Boss Posture break.",
		],
		Color(0.92, 0.78, 0.34),
		"oath",
		"rune",
		true,
		"abyss"
	)
	_add_trait(
		"abyssal_resonance",
		"Abyssal Resonance",
		"Rare: Wall bounces emit a 46px Sonar Ring cancelling bullets & pinging foes.",
		[
			"Rare: Every 3rd wall bounce emits a 46px Sonar Ring (30% DMG, cancels bullets, 1.6x Soaked).",
			"Triggers every 2nd wall bounce (38% DMG) and marks first pinged target.",
			"Every 2nd bounce emits a 52px Sonar Ring (48% DMG, 1.6x vs Soaked).",
		],
		Color(0.38, 0.64, 1.0),
		"resonance",
		"rune",
		true,
		"volt"
	)

	# --------------------------------------------------------------------------
	# 12 Tactical Passives (3 per Aspect, kind = "passive", max_level = 3)
	# --------------------------------------------------------------------------
	_add_trait(
		"ricochet_mastery",
		"Ricochet Mastery",
		"+12%/+24%/+38% DMG per Charge Tier & +4% bounce retention per level.",
		[
			"+12% DMG per Charge Tier & +4% wall bounce speed retention.",
			"+24% DMG per Charge Tier & +8% wall bounce speed retention.",
			"+38% DMG per Charge Tier & +12% wall bounce speed retention.",
		],
		Color(0.36, 0.92, 0.88),
		"ricochet",
		"passive",
		false,
		"prism"
	)
	_add_trait(
		"deadeye_scope",
		"Deadeye Scope",
		"+8%/+16%/+24% Bank-Shot Crit Chance & +18%/+36%/+55% Crit DMG.",
		[
			"+8% Bank-Shot Crit Chance & +18% Crit Damage.",
			"+16% Bank-Shot Crit Chance & +36% Crit Damage.",
			"+24% Bank-Shot Crit Chance & +55% Crit Damage.",
		],
		Color(1.0, 0.82, 0.26),
		"crit",
		"passive",
		false,
		"prism"
	)
	_add_trait(
		"parry_guard",
		"Parry Guard",
		"Skill-timed Brake reflects nearby bullets straight back as golden bolts.",
		[
			"Brake reflects enemy bullets within 32px straight back as golden bolts (2.5s CD).",
			"Deflect radius 38px; reflected bolts +1 Charge Tier & 1 bounce (2.0s CD).",
			"Deflect radius 44px; lethal reflected bolts +1 Charge Tier & 1 bounce (1.5s CD).",
		],
		Color(0.96, 0.86, 0.42),
		"defense",
		"passive",
		false,
		"volt"
	)
	_add_trait(
		"blood_chalice",
		"Blood Chalice",
		"Restore +1 HP every 36/28/22 kills; at full HP grants Overblood next-shot DMG.",
		[
			"Restore +1 HP every 36 kills; full-HP procs empower next shot +15% (Overblood).",
			"Restore +1 HP every 28 kills; full-HP Overblood empowers next shot +22%.",
			"Restore +1 HP every 22 kills; full-HP Overblood empowers next shot +30%.",
		],
		Color(0.86, 0.22, 0.30),
		"sustain",
		"passive",
		false,
		"crimson"
	)
	_add_trait(
		"iron_spurs",
		"Iron Spurs",
		"Ramming cracks shields, deals +18%/+36%/+55% ram DMG & inflicts Bleed.",
		[
			"Ramming cracks front shields, deals +18% Ram DMG & inflicts 1 Bleed stack.",
			"Ramming shatters shields, deals +36% Ram DMG & inflicts 2 Bleed stacks.",
			"Ramming shatters shields, deals +55% Ram DMG & inflicts 3 Bleed stacks.",
		],
		Color(0.92, 0.56, 0.24),
		"ram",
		"passive",
		false,
		"abyss"
	)
	_add_trait(
		"glass_fang",
		"Glass Fang",
		"+18%/+32%/+48% ALL damage, -1 Max HP risk-reward.",
		[
			"+18% ALL Weapon & Ram DMG, -1 Max HP (min 1 HP).",
			"+32% ALL Weapon & Ram DMG.",
			"+48% ALL Weapon & Ram DMG.",
		],
		Color(0.98, 0.30, 0.48),
		"risk",
		"passive",
		false,
		"crimson"
	)
	_add_trait(
		"tempo_surge",
		"Tempo Surge",
		"+25%/+50%/+75% Focus recharge & bullet grazing grants +1 Charge Tier.",
		[
			"+25% Focus recharge; grazing bullets during Focus grants +1 Charge Tier.",
			"+50% Focus recharge; grazing restores +18% Focus & +1 Charge Tier.",
			"+75% Focus recharge; grazing restores +30% Focus & +1 Charge Tier.",
		],
		Color(0.48, 0.88, 1.0),
		"focus",
		"passive",
		false,
		"volt"
	)
	_add_trait(
		"executioner_toll",
		"Executioner's Toll",
		"+12%/+24%/+38% Boss/Elite DMG, +Shards & Lv.2+ Elite kills grant +1 Reroll/floor.",
		[
			"+12% DMG vs Elites & Bosses; +10% Relic Shards earned.",
			"+24% DMG vs Elites & Bosses; +20% Shards; first Elite kill/floor grants +1 Reroll.",
			"+38% DMG vs Elites & Bosses; +32% Shards; first Elite kill/floor grants +1 Reroll.",
		],
		Color(0.84, 0.64, 0.98),
		"greed",
		"passive",
		false,
		"crimson"
	)
	_add_trait(
		"current_rider",
		"Slipstream Stride",
		"High-speed dashing (0.28s) or water triggers Slipstream (+speed & +next shot DMG).",
		[
			"Dashing fast (0.28s) or skimming water grants +18% speed & +12% next shot DMG.",
			"+24% Slipstream speed & +20% next shot DMG.",
			"+32% Slipstream speed, +30% next shot DMG & 34px Soak wake.",
		],
		Color(0.28, 0.88, 0.94),
		"mobility",
		"passive",
		false,
		"volt"
	)
	_add_trait(
		"pillar_breaker",
		"Cornerstone Breaker",
		"45-deg corner, pillar & bumper bounces boost next shot (+20/32/46%) & emit tremor.",
		[
			"45-deg corner & pillar bounces add +20% next shot DMG & 36px tremor wave.",
			"+32% Corner/Pillar-Bounce DMG & stronger 40px tremor wave.",
			"+46% Corner/Pillar-Bounce DMG & 44px tremor staggering nearby foes.",
		],
		Color(0.90, 0.66, 0.34),
		"impact",
		"passive",
		false,
		"abyss"
	)
	_add_trait(
		"acute_geometry",
		"Acute Geometry",
		"Rapid consecutive wall rebounds boost Bank-Shot Crit DMG (+25%/40%/55%).",
		[
			"Rebounds within 0.45s add +25% Bank-Shot Crit DMG.",
			"Rebounds within 0.55s add +40% Bank-Shot Crit DMG.",
			"Rebounds within 0.65s add +55% Bank-Shot Crit DMG & +10% bounce speed.",
		],
		Color(0.54, 0.96, 0.72),
		"ricochet",
		"passive",
		false,
		"prism"
	)
	_add_trait(
		"dredgers_luck",
		"Relic Diver",
		"Raises Rare Rune odds & Relic Shards dropped by ANY status-afflicted foe.",
		[
			"+15% Rare Rune odds & +15% Shards from status-afflicted foes.",
			"+30% Rare Rune odds & +25% Shards from status-afflicted foes.",
			"+45% Rare Rune odds, +35% statused Shards & +12% Elite BP chance.",
		],
		Color(1.0, 0.84, 0.36),
		"economy",
		"passive",
		false,
		"abyss"
	)


static func _add_trait(
	id: String,
	display_name: String,
	short_desc: String,
	level_descs: Array[String],
	color: Color,
	category: String,
	kind: String = "rune",
	is_rare: bool = false,
	aspect: String = "crimson"
) -> void:
	var t := TraitData.new()
	t.id = id
	t.display_name = display_name
	t.short_desc = short_desc
	t.level_descriptions = level_descs
	t.accent_color = color
	t.category = category
	t.kind = kind
	t.aspect = aspect
	t.is_rare = is_rare
	t.max_level = 3
	_traits[id] = t


static func _init_fusions() -> void:
	# --------------------------------------------------------------------------
	# 6 Tier-1 Evolutions (tier = 1, require BOTH Runes at Lv.3)
	# --------------------------------------------------------------------------
	_add_fusion(
		"hemo_pyre",
		"Hemopyre",
		"crimson_fang",
		"ember_brand",
		"Bleeding & burning foes erupt in blazing blood-fire detonations on kill or at 5+ stacks!",
		Color(1.0, 0.32, 0.18),
		1
	)
	_add_fusion(
		"glacial_storm",
		"Glacial Storm",
		"rime_shard",
		"storm_conduit",
		"Chain lightning shatters Brittle targets with cryo-arc overloads (+60% arc DMG)!",
		Color(0.42, 0.94, 1.0),
		1
	)
	_add_fusion(
		"astral_lance",
		"Astral Lance",
		"phantom_echo",
		"storm_conduit",
		"Echo strikes unleash supercharged lightning lances that arc between every hit enemy!",
		Color(0.68, 0.72, 1.0),
		1
	)
	_add_fusion(
		"abyssal_maul",
		"Abyssal Maul",
		"void_tether",
		"crimson_fang",
		"Void pulls lacerate dragged enemies with heavy Bleed stacks & +40% cluster DMG!",
		Color(0.76, 0.24, 0.72),
		1
	)
	_add_fusion(
		"frost_shatter",
		"Permafrost Spike",
		"rime_shard",
		"ember_brand",
		"Thermal shock! Igniting Frostbitten foes triggers violent 2.6x Shatter spikes!",
		Color(0.64, 0.88, 1.0),
		1
	)
	_add_fusion(
		"reaper_oath",
		"Reaper's Oath",
		"vampiric_rune",
		"executioner_brand",
		"Executions trigger instant Blood Surge healing and burst nearby marked foes!",
		Color(0.96, 0.24, 0.42),
		1
	)
	_add_fusion(
		"riptide_crusher",
		"Riptide Crusher",
		"tidal_crest",
		"sandstone_seal",
		"Wave Splashes slam Soaked foes into walls & pillars for 2.4x Hydro-Crush DMG!",
		Color(0.32, 0.84, 0.88),
		1
	)
	_add_fusion(
		"monsoon_arc",
		"Monsoon Arc",
		"tidal_crest",
		"storm_conduit",
		"Chain lightning arcs fiercely across Soaked enemies with +65% Monsoon Surge DMG!",
		Color(0.30, 0.90, 1.0),
		1
	)
	_add_fusion(
		"crystalline_tomb",
		"Crystalline Tomb",
		"sandstone_seal",
		"rime_shard",
		"Calcified & Brittle foes shatter on wall impact, firing razor cryo-stone splinters!",
		Color(0.68, 0.92, 0.98),
		1
	)
	_add_fusion(
		"abyssal_whirlpool",
		"Abyssal Whirlpool",
		"maelstrom_core",
		"void_tether",
		"Whirlpools fuse with Void pulls (54px cap), grinding packed enemies down clean corridors!",
		Color(0.36, 0.72, 0.96),
		1
	)
	_add_fusion(
		"prismatic_undertow",
		"Prismatic Undertow",
		"shatterglass_tide",
		"phantom_echo",
		"Echo strikes split along bank trajectories into 3 crystal rebound rays!",
		Color(0.72, 0.86, 1.0),
		1
	)
	_add_fusion(
		"trench_guillotine",
		"Trench Guillotine",
		"sunken_oath",
		"executioner_brand",
		"3+ Oath Bank-Shots cleave Shishi & Tortoise shields and crush Boss Posture (+55%)!",
		Color(0.98, 0.80, 0.28),
		1
	)
	_add_fusion(
		"sirens_chalice",
		"Siren's Chalice",
		"abyssal_resonance",
		"vampiric_rune",
		"Sonar rings drain resonant droplets from bleeding Soaked foes into rapid Blood Surges!",
		Color(0.84, 0.34, 0.64),
		1
	)

	# --------------------------------------------------------------------------
	# 6 Tier-2 Apex Hybrids (tier = 2, require 2 Tier-1 Evolutions + Alchemist T4+)
	# --------------------------------------------------------------------------
	_add_fusion(
		"eclipse_singularity",
		"Eclipse Singularity",
		"abyssal_maul",
		"hemo_pyre",
		"APEX: Tight Void core compresses bleeding, burning foes into a collapsing crimson nova!",
		Color(1.0, 0.42, 0.86),
		2
	)
	_add_fusion(
		"tempest_of_ruin",
		"Tempest of Ruin",
		"glacial_storm",
		"astral_lance",
		"APEX: Wall bounces fire twin aimed ricochet Storm Lances that shatter Chilled foes!",
		Color(0.55, 0.96, 1.0),
		2
	)
	_add_fusion(
		"crimson_sovereign",
		"Crimson Sovereign",
		"reaper_oath",
		"hemo_pyre",
		"APEX: Unlock Charge T4; Hemopyre & Executes launch 3 aimed piercing ricochet crimson daggers!",
		Color(1.0, 0.76, 0.24),
		2
	)
	_add_fusion(
		"leviathan_maelstrom",
		"Leviathan Maelstrom",
		"abyssal_whirlpool",
		"monsoon_arc",
		"APEX: Whirlpools conduct aimed Monsoon lightning lances down your shot vector through Soaked packs!",
		Color(0.24, 0.96, 0.92),
		2
	)
	_add_fusion(
		"sovereign_of_the_deep",
		"Sovereign of the Deep",
		"trench_guillotine",
		"sirens_chalice",
		"APEX: Unlock Charge T4; 3+ Bank Rebounds launch twin piercing Jade Trident rays & surge +HP!",
		Color(0.96, 0.84, 0.36),
		2
	)
	_add_fusion(
		"tempest_refraction",
		"Tempest Refraction",
		"prismatic_undertow",
		"crystalline_tomb",
		"APEX: Shattered & Calcified targets refract aimed weapon shots along +25/-25 deg crystal rays!",
		Color(0.68, 0.98, 1.0),
		2
	)


static func _add_fusion(
	id: String,
	display_name: String,
	trait_a: String,
	trait_b: String,
	short_desc: String,
	color: Color,
	tier: int = 1
) -> void:
	var f := FusionRecipe.new()
	f.id = id
	f.display_name = display_name
	f.trait_a = trait_a
	f.trait_b = trait_b
	f.short_desc = short_desc
	f.accent_color = color
	f.tier = tier
	_fusions[id] = f


static func _init_enemies() -> void:
	_add_enemy("shadow_bat", "Shadow Bat", "Swarmer", 20.0, 4.0, 72.0, 8.0, 2, true, false, false, false, false, 0.35, 1, 10.0)
	_add_enemy("shield_slime", "Shield-Slime", "Front Shield", 60.0, 18.0, 42.0, 18.0, 5, false, false, false, false, true, 0.35, 1, 14.0)
	_add_enemy("rune_totem", "Rune Totem", "Live Bumper", 140.0, 35.0, 26.0, 26.0, 8, false, false, true, false, false, 0.35, 1, 15.0)
	_add_enemy("lantern_eye", "Lantern-Eye", "Sniper", 45.0, 12.0, 54.0, 16.0, 5, false, false, false, false, false, 0.35, 1, 12.0)
	_add_enemy("puffer_shroom", "Puffer-Shroom", "Spiked Hazard", 28.0, 6.5, 38.0, 15.0, 2, false, true, false, false, false, 0.35, 1, 12.0)
	_add_enemy("royal_slime", "Dread Ironlord", "Mini-Boss", 1050.0, 165.0, 50.0, 105.0, 20, false, false, false, true, true, 0.65, 1, 28.0)
	_add_enemy("crystal_warden", "The Obsidian Warden", "Sector Boss", 2750.0, 400.0, 52.0, 220.0, 55, false, false, false, true, true, 0.65, 1, 38.0)
	# Zone 2: Sunken Temple Mythic Roster
	_add_enemy("jade_crane", "Jade Crane", "Swarmer", 24.0, 4.8, 78.0, 9.0, 2, true, false, false, false, false, 0.35, 1, 10.0)
	_add_enemy("censer_toad", "Censer Toad", "Tide Spitter", 52.0, 14.0, 48.0, 18.0, 5, false, false, false, false, false, 0.35, 1, 13.0)
	_add_enemy("stone_shishi", "Stone Shishi", "Guardian Lion", 72.0, 21.0, 40.0, 21.0, 6, false, false, false, false, true, 0.35, 1, 15.0)
	_add_enemy("temple_bell", "Temple Bell", "Resonant Bumper", 165.0, 40.0, 24.0, 30.0, 9, false, false, true, false, false, 0.35, 1, 16.0)
	_add_enemy("armored_koi", "Armored Koi", "Spiked Swimmer", 36.0, 8.0, 64.0, 16.0, 4, false, true, false, false, false, 0.35, 1, 12.0)
	_add_enemy("basalt_snapper", "Xuanwu, Basalt Tortoise", "Mini-Boss", 1280.0, 200.0, 46.0, 125.0, 24, false, false, false, true, true, 0.60, 1, 29.0)
	_add_enemy("leviathan_sluice", "Ao-Run, Jade Water-Dragon", "Sector Boss", 3350.0, 460.0, 56.0, 260.0, 68, false, false, false, true, true, 0.58, 1, 36.0)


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

	var s2 := SectorData.new()
	s2.id = "sector_2"
	s2.display_name = "Sunken Temple"
	s2.subtitle = "Sector 2 — Dragon-Spout Aqueduct & Tidal Pillars"
	s2.total_waves = 10
	s2.arena_rect = Rect2(16, 44, 328, 560)
	s2.chamfer_size = 34.0
	s2.floor_tint = Color(0.08, 0.24, 0.26, 1.0)
	s2.rune_color = Color(0.24, 0.92, 0.88, 1.0)
	_sectors[s2.id] = s2


# ------------------------------------------------------------------------------
# Hero Getters
# ------------------------------------------------------------------------------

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


# ------------------------------------------------------------------------------
# Trait / Rune / Passive Getters
# ------------------------------------------------------------------------------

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


static func get_all_runes() -> Array[TraitData]:
	_ensure_initialized()
	var result: Array[TraitData] = []
	for id in _rune_order:
		result.append(_traits[id])
	return result


static func get_all_passives() -> Array[TraitData]:
	_ensure_initialized()
	var result: Array[TraitData] = []
	for id in _passive_order:
		result.append(_traits[id])
	return result


static func get_available_runes(include_rare: bool) -> Array[TraitData]:
	_ensure_initialized()
	var result: Array[TraitData] = []
	for id in _rune_order:
		var t: TraitData = _traits[id]
		if include_rare or not t.is_rare:
			result.append(t)
	return result


static func get_aspect_order() -> Array[String]:
	return ASPECT_ORDER


static func get_aspect_def(aspect_id: String) -> Dictionary:
	return ASPECT_DEFS.get(aspect_id, ASPECT_DEFS["crimson"])


# ------------------------------------------------------------------------------
# Evolution & Apex Hybrid Getters
# ------------------------------------------------------------------------------

static func get_fusion(id: String) -> FusionRecipe:
	_ensure_initialized()
	return _fusions.get(id, null)


static func get_all_fusions() -> Array[FusionRecipe]:
	_ensure_initialized()
	var result: Array[FusionRecipe] = []
	for id in _fusion_order:
		result.append(_fusions[id])
	return result


static func get_tier1_evolutions() -> Array[FusionRecipe]:
	_ensure_initialized()
	var result: Array[FusionRecipe] = []
	for id in _tier1_evolution_order:
		result.append(_fusions[id])
	return result


static func get_tier2_apex_hybrids() -> Array[FusionRecipe]:
	_ensure_initialized()
	var result: Array[FusionRecipe] = []
	for id in _tier2_apex_order:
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


static func get_display_name(id: String) -> String:
	_ensure_initialized()
	if _traits.has(id):
		return (_traits[id] as TraitData).display_name
	if _fusions.has(id):
		return (_fusions[id] as FusionRecipe).display_name
	return id


# ------------------------------------------------------------------------------
# Enemy & Sector Getters
# ------------------------------------------------------------------------------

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


# ------------------------------------------------------------------------------
# Concise UI Copy Helpers (1-line "how it works" + at most 1 key highlight)
# ------------------------------------------------------------------------------

static func get_hero_summary(hero_id: String) -> Dictionary:
	_ensure_initialized()
	match hero_id:
		"bramble":
			return {
				"subtitle": "Cinder Blunderbuss • Heavy Recoil",
				"how": "Fires twin flak shells that blast you backward.",
				"chips": ["6 HP", "Recoil Blast", "2 Shells"],
			}
		_:
			return {
				"subtitle": "Runed Rail-Lance • Piercing Ricochet",
				"how": "Stops dead mid-dash to thread piercing bank beams.",
				"chips": ["5 HP", "Dead Stop", "1 Beam"],
			}


static func get_trait_concise(trait_id: String, level: int = 1) -> Dictionary:
	_ensure_initialized()
	var lv := clampi(level, 1, 3)
	match trait_id:
		# 14 Active Runes (Universal across Zone 1 & Zone 2)
		"crimson_fang":
			return {
				"how": "Inflicts Bleed; rams & knocks Rupture bleeding foes for burst DMG.",
				"highlight": ["1 Bleed • +12% Rupt", "2 Bleed • +18% Rupt", "3 Bleed • +24% Rupt"][lv - 1],
			}
		"ember_brand":
			return {
				"how": "Ignites foes; burning kills erupt (26px) & drop Cinder Coals.",
				"highlight": ["Burn + Coals", "+40% • +35% Coal", "+80% • Spreads"][lv - 1],
			}
		"rime_shard":
			return {
				"how": "Chills & Brittle (+DMG); Bank hits fire a Cryo-Crack ice shard.",
				"highlight": ["+20% Brittle • Shard", "+28% Brittle • 42%", "+35% Brittle • Pierce"][lv - 1],
			}
		"storm_conduit":
			return {
				"how": "Arcs chain lightning; 2 wall bounces stitch a 1.8s Arc Wire.",
				"highlight": ["1 Arc • Wire 30%", "2 Arcs • Wire 40%", "3 Arcs • Wire 52%"][lv - 1],
			}
		"phantom_echo":
			return {
				"how": "Delayed echo along aim; firing through an echo boosts +20%.",
				"highlight": ["38% Power", "50% +1 Bounce", "65% +Statuses"][lv - 1],
			}
		"void_tether":
			return {
				"how": "Pulls foes into lines; colliding enemies Clack for crush DMG.",
				"highlight": ["32px Pull • 25% Clack", "40px Pull • 35% Clack", "48px Pull • 45% Clack"][lv - 1],
			}
		"vampiric_rune":
			return {
				"how": "Bleed & Bank-Crit kills build Blood Surge (+1 HP & +1 Charge pulse).",
				"highlight": ["+1.0 Surge / Kill", "+1.4 Surge / Kill", "+1.8 Surge / Kill"][lv - 1],
			}
		"executioner_brand":
			return {
				"how": "Marks targets, executes low-HP foes & refunds +1 launch shot.",
				"highlight": ["Exec <15% • +1 Shot", "Exec <20% • +1 Shot", "Exec <24% • +1 Shot"][lv - 1],
			}
		"tidal_crest":
			return {
				"how": "Hits & Brake-Fire launch a 36px Hydro-Surge that Soaks & shoves.",
				"highlight": ["25% Surge • Soak", "35% Surge • Shove", "45% • +30% Soak DMG"][lv - 1],
			}
		"sandstone_seal":
			return {
				"how": "Calcifies foes (-speed) & amplifies ALL wall, corner & pillar slams.",
				"highlight": ["+30% Slam DMG", "+48% Slam DMG", "+68% • Petrify"][lv - 1],
			}
		"maelstrom_core":
			return {
				"how": "Bank hits plant 3.2s Beacons; hit or dash them for whirlpool crush.",
				"highlight": ["42px Pull • 38%", "46px Pull • 48%", "50px Pull • 60%"][lv - 1],
			}
		"shatterglass_tide":
			return {
				"how": "Hitting ANY status-afflicted foe refracts aimed Prism Splinters.",
				"highlight": ["2 Splinters • 32%", "3 Splinters • 38%", "3 Piercing • 45%"][lv - 1],
			}
		"sunken_oath":
			return {
				"how": "Wall, corner & pillar rebounds stack Oath (+Bank DMG & Posture).",
				"highlight": ["+10%/Bnc • +20% Post", "+14%/Bnc • +32% Post", "+18%/Bnc • +45% Post"][lv - 1],
			}
		"abyssal_resonance":
			return {
				"how": "Wall bounces emit a Sonar Ring cancelling bullets & pinging foes.",
				"highlight": ["3rd Bnc • 46px Ring", "2nd Bnc • Marks", "2nd Bnc • 52px Ring"][lv - 1],
			}
		# 12 Tactical Passives
		"ricochet_mastery":
			return {
				"how": "Boosts charged shot damage and preserves bounce speed.",
				"highlight": ["+12% / Tier", "+24% / Tier", "+38% / Tier"][lv - 1],
			}
		"deadeye_scope":
			return {
				"how": "Increases Bank-Shot critical strike chance and power.",
				"highlight": ["+8% Crit • +18% DMG", "+16% Crit • +36% DMG", "+24% Crit • +55% DMG"][lv - 1],
			}
		"parry_guard":
			return {
				"how": "Timed Brake reflects nearby enemy bullets back as golden bolts.",
				"highlight": ["32px • 2.5s CD", "38px • 2.0s CD", "44px • 1.5s CD"][lv - 1],
			}
		"blood_chalice":
			return {
				"how": "Heals +1 HP per N kills; at full HP grants Overblood shot DMG.",
				"highlight": ["36 Kills • +15% Over", "28 Kills • +22% Over", "22 Kills • +30% Over"][lv - 1],
			}
		"iron_spurs":
			return {
				"how": "Dash rams shatter enemy shields and inflict Bleed.",
				"highlight": ["+18% Ram DMG", "+36% Ram DMG", "+55% Ram DMG"][lv - 1],
			}
		"glass_fang":
			return {
				"how": "Boosts all weapon and ram damage at the cost of Max HP.",
				"highlight": ["+18% DMG, -1 HP", "+32% All DMG", "+48% All DMG"][lv - 1],
			}
		"tempo_surge":
			return {
				"how": "Recharges Focus faster; grazing bullets adds Charge.",
				"highlight": ["+25% Focus", "+50% Focus", "+75% Focus"][lv - 1],
			}
		"executioner_toll":
			return {
				"how": "Bonus Boss/Elite DMG, extra Shards & +1 Reroll on Elite kill/floor.",
				"highlight": ["+12% Boss • +10% SHD", "+24% • +1 Reroll", "+38% • +32% SHD"][lv - 1],
			}
		"current_rider":
			return {
				"how": "Fast dashing (0.28s) or skimming water boosts speed & next shot DMG.",
				"highlight": ["+18% Spd • +12% Shot", "+24% Spd • +20% Shot", "+32% • Soak Wake"][lv - 1],
			}
		"pillar_breaker":
			return {
				"how": "45-deg corner, pillar & bumper bounces boost next shot & emit tremor.",
				"highlight": ["+20% • 36px Tremor", "+32% • 40px Tremor", "+46% • Stagger"][lv - 1],
			}
		"acute_geometry":
			return {
				"how": "Rapid consecutive rebounds empower Bank-Shot Critical Damage.",
				"highlight": ["+25% Bank Crit", "+40% Bank Crit", "+55% • +10% Spd"][lv - 1],
			}
		"dredgers_luck":
			return {
				"how": "Raises Rare Rune odds & Relic Shards from ANY status-afflicted foe.",
				"highlight": ["+15% Rare • +15% SHD", "+30% Rare • +25% SHD", "+45% • +12% BP"][lv - 1],
			}
		_:
			var td := get_trait(trait_id)
			return {
				"how": td.short_desc if td != null else "",
				"highlight": "",
			}


static func get_fusion_concise(fusion_id: String) -> String:
	_ensure_initialized()
	match fusion_id:
		"hemo_pyre":
			return "Bleeding, burning foes erupt in blazing blood-fire blasts."
		"glacial_storm":
			return "Chain lightning overloads Brittle targets for +60% arc damage."
		"astral_lance":
			return "Echo strikes fire lightning lances arcing between hit foes."
		"abyssal_maul":
			return "Void pulls shred grouped foes with Bleed and +40% damage."
		"frost_shatter":
			return "Igniting chilled enemies triggers 2.6x thermal shatter spikes."
		"reaper_oath":
			return "Executions trigger instant Blood Surge heals and area bursts."
		"riptide_crusher":
			return "Hydro-Surges slam Soaked foes into walls for 2.4x Hydro-Crush."
		"monsoon_arc":
			return "Chain lightning overloads Soaked targets for +65% Monsoon Surge."
		"crystalline_tomb":
			return "Calcified & Brittle foes shatter on wall slams into cryo-splinters."
		"abyssal_whirlpool":
			return "Maelstrom Beacons fuse with Void pulls (54px) to crush packed foes."
		"prismatic_undertow":
			return "Echo & Brake strikes split into 3 aimed crystal rebound rays."
		"trench_guillotine":
			return "3+ Oath Bank-Shots cleave front shields & crush Boss Posture (+55%)."
		"sirens_chalice":
			return "Sonar rings drain resonant blood from Soaked & bleeding foes."
		"eclipse_singularity":
			return "Void core compresses bleeding, burning foes into a crimson nova."
		"tempest_of_ruin":
			return "Wall bounces fire twin aimed storm lances that shatter chilled foes."
		"crimson_sovereign":
			return "Unlocks Charge T4; procs fire 3 aimed piercing crimson daggers."
		"leviathan_maelstrom":
			return "Maelstroms fire aimed Monsoon lightning lances down your shot vector."
		"sovereign_of_the_deep":
			return "Unlocks Charge T4; T3+ shots fire twin piercing Jade Trident rays."
		"tempest_refraction":
			return "Chilled & Calcified hits refract aimed +-25 deg piercing crystal rays."
		_:
			var fr := get_fusion(fusion_id)
			return fr.short_desc if fr != null else ""
