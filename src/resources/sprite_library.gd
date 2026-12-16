class_name SpriteLibrary
extends RefCounted
## Central sprite-sheet & icon loader for Ricochet Zero.
## Slices horizontal pixel-art strips via AtlasTexture and caches SpriteFrames/Texture2D
## resources with safe dual-path loading (imported ResourceLoader + raw Image fallback)
## and crisp procedural fallback textures so callers never receive null.

const HERO_SHEET_ROOT := "res://assets/heroes/sheets/"
const HERO_PORTRAIT_ROOT := "res://assets/heroes/portraits/"
const ENEMY_S1_ROOT := "res://assets/enemies/sector_1/"
const ENEMY_S2_ROOT := "res://assets/enemies/sector_2/"
const PICKUP_ROOT := "res://assets/combat/pickups/"
const PROJECTILE_ROOT := "res://assets/combat/projectiles/"
const TILE_S1_ROOT := "res://assets/combat/tiles/sector_1/"
const TILE_S2_ROOT := "res://assets/combat/tiles/sector_2/"
const BACKDROP_ROOT := "res://assets/backgrounds/"
const ICON_ROOT := "res://assets/icons/traits/"

const HERO_PORTRAIT_SPECS: Dictionary = {
	"kip": {
		"path": HERO_PORTRAIT_ROOT + "kip_portrait.png",
		"size": Vector2i(80, 80),
		"ui_scale": 2.0,
		"color": Color("#22DBFF"),
		"accent": Color("#FFCB3B"),
	},
	"bramble": {
		"path": HERO_PORTRAIT_ROOT + "bramble_portrait.png",
		"size": Vector2i(80, 80),
		"ui_scale": 2.0,
		"color": Color("#DE2F3E"),
		"accent": Color("#E6A93C"),
	},
	"vesper": {
		"path": HERO_PORTRAIT_ROOT + "vesper_portrait.png",
		"size": Vector2i(80, 80),
		"ui_scale": 2.0,
		"color": Color("#934FFF"),
		"accent": Color("#F2E8FF"),
	},
	"volt": {
		"path": HERO_PORTRAIT_ROOT + "volt_portrait.png",
		"size": Vector2i(80, 80),
		"ui_scale": 2.0,
		"color": Color("#F5A623"),
		"accent": Color("#1CE8D0"),
	},
}

const HERO_SPECS: Dictionary = {
	"kip": {
		"path": HERO_SHEET_ROOT + "kip_sheet.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.62,
		"color": Color("#22DBFF"),
		"accent": Color("#FFCB3B"),
	},
	"bramble": {
		"path": HERO_SHEET_ROOT + "bramble_sheet.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.62,
		"color": Color("#DE2F3E"),
		"accent": Color("#E6A93C"),
	},
	"vesper": {
		"path": HERO_SHEET_ROOT + "vesper_sheet.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.62,
		"color": Color("#934FFF"),
		"accent": Color("#F2E8FF"),
	},
	"volt": {
		"path": HERO_SHEET_ROOT + "volt_sheet.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.62,
		"color": Color("#F5A623"),
		"accent": Color("#1CE8D0"),
	},
}

const ENEMY_SPECS: Dictionary = {
	"shadow_bat": {
		"path": ENEMY_S1_ROOT + "shadow_bat.png",
		"size": Vector2i(48, 48),
		"base_scale": 0.5,
		"color": Color("#7B3BC4"),
		"accent": Color("#FF2E7E"),
	},
	"shield_slime": {
		"path": ENEMY_S1_ROOT + "shield_slime.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.5,
		"color": Color("#36B8A6"),
		"accent": Color("#22DBFF"),
	},
	"rune_totem": {
		"path": ENEMY_S1_ROOT + "rune_totem.png",
		"size": Vector2i(56, 56),
		"base_scale": 0.5,
		"color": Color("#5F6B85"),
		"accent": Color("#22DBFF"),
	},
	"lantern_eye": {
		"path": ENEMY_S1_ROOT + "lantern_eye.png",
		"size": Vector2i(48, 48),
		"base_scale": 0.5,
		"color": Color("#E6A93C"),
		"accent": Color("#FF2E7E"),
	},
	"puffer_shroom": {
		"path": ENEMY_S1_ROOT + "puffer_shroom.png",
		"size": Vector2i(48, 48),
		"base_scale": 0.5,
		"color": Color("#D9233E"),
		"accent": Color("#FFFFFF"),
	},
	"royal_slime": {
		"path": ENEMY_S1_ROOT + "royal_slime.png",
		"size": Vector2i(128, 128),
		"base_scale": 0.515,
		"color": Color("#635EE8"),
		"accent": Color("#FFCB3B"),
	},
	"crystal_warden": {
		"path": ENEMY_S1_ROOT + "crystal_warden.png",
		"size": Vector2i(192, 192),
		"base_scale": 0.5,
		"color": Color("#546282"),
		"accent": Color("#FFD54F"),
	},
	# Zone 2 Sunken Temple Mythic Units
	"jade_crane": {
		"path": ENEMY_S2_ROOT + "jade_crane.png",
		"size": Vector2i(48, 48),
		"base_scale": 0.5,
		"color": Color("#46B8A6"),
		"accent": Color("#D8FFF4"),
	},
	"censer_toad": {
		"path": ENEMY_S2_ROOT + "censer_toad.png",
		"size": Vector2i(56, 56),
		"base_scale": 0.5,
		"color": Color("#6A7D56"),
		"accent": Color("#28E8D6"),
	},
	"stone_shishi": {
		"path": ENEMY_S2_ROOT + "stone_shishi.png",
		"size": Vector2i(64, 64),
		"base_scale": 0.5,
		"color": Color("#8A8374"),
		"accent": Color("#2EE6E6"),
	},
	"temple_bell": {
		"path": ENEMY_S2_ROOT + "temple_bell.png",
		"size": Vector2i(56, 56),
		"base_scale": 0.5,
		"color": Color("#C28A38"),
		"accent": Color("#4BF2E6"),
	},
	"armored_koi": {
		"path": ENEMY_S2_ROOT + "armored_koi.png",
		"size": Vector2i(48, 48),
		"base_scale": 0.5,
		"color": Color("#D85432"),
		"accent": Color("#FFD15C"),
	},
	"basalt_snapper": {
		"path": ENEMY_S2_ROOT + "basalt_snapper.png",
		"size": Vector2i(128, 128),
		"base_scale": 0.515,
		"color": Color("#384B4E"),
		"accent": Color("#28F0E8"),
	},
	"leviathan_sluice": {
		"path": ENEMY_S2_ROOT + "leviathan_sluice.png",
		"size": Vector2i(192, 192),
		"base_scale": 0.5,
		"color": Color("#2B9E8F"),
		"accent": Color("#FFCF4A"),
	},
}

const ENEMY_ALIASES: Dictionary = {
	"royal_slime_miniboss": "royal_slime",
	"crystal_warden_boss": "crystal_warden",
	"basalt_snapper_miniboss": "basalt_snapper",
	"leviathan_sluice_boss": "leviathan_sluice",
}

const PICKUP_SPECS: Dictionary = {
	"xp": {
		"path": PICKUP_ROOT + "pickup_xp.png",
		"size": Vector2i(12, 12),
		"color": Color("#2EE69B"),
		"accent": Color("#A3FFD6"),
	},
	"shard": {
		"path": PICKUP_ROOT + "pickup_shard.png",
		"size": Vector2i(12, 12),
		"color": Color("#FFCB3B"),
		"accent": Color("#FFF294"),
	},
	"fusion_core": {
		"path": PICKUP_ROOT + "pickup_fusion_core.png",
		"size": Vector2i(18, 18),
		"color": Color("#FFD54F"),
		"accent": Color("#22DBFF"),
	},
	"heal": {
		"path": PICKUP_ROOT + "pickup_heal.png",
		"size": Vector2i(14, 14),
		"color": Color("#DE2F3E"),
		"accent": Color("#FF7EB6"),
	},
}

const PROJECTILE_SPECS: Dictionary = {
	"rail_bolt": {
		"path": PROJECTILE_ROOT + "proj_rail_bolt.png",
		"size": Vector2i(24, 10),
		"color": Color("#22DBFF"),
		"accent": Color("#FFFFFF"),
	},
	"flak_pellet": {
		"path": PROJECTILE_ROOT + "proj_flak_pellet.png",
		"size": Vector2i(10, 10),
		"color": Color("#FF9F29"),
		"accent": Color("#FFF7B2"),
	},
	"spark_bolt": {
		"path": PROJECTILE_ROOT + "proj_spark_bolt.png",
		"size": Vector2i(14, 8),
		"color": Color("#8CF7FF"),
		"accent": Color("#FFCB3B"),
	},
	"enemy_orb": {
		"path": PROJECTILE_ROOT + "proj_enemy_orb.png",
		"size": Vector2i(12, 12),
		"color": Color("#FF2E7E"),
		"accent": Color("#FFFFFF"),
	},
	"enemy_needle": {
		"path": PROJECTILE_ROOT + "proj_enemy_needle.png",
		"size": Vector2i(18, 6),
		"color": Color("#FF3B30"),
		"accent": Color("#FFFFFF"),
	},
}

const TILE_SPECS: Dictionary = {
	"floor": {
		"path": TILE_S1_ROOT + "tile_floor.png",
		"size": Vector2i(32, 32),
		"color": Color("#1A2033"),
		"accent": Color("#222940"),
	},
	"wall": {
		"path": TILE_S1_ROOT + "tile_wall.png",
		"size": Vector2i(32, 32),
		"color": Color("#3C4663"),
		"accent": Color("#22DBFF"),
	},
	"bumper": {
		"path": TILE_S1_ROOT + "tile_bumper.png",
		"size": Vector2i(28, 28),
		"color": Color("#22DBFF"),
		"accent": Color("#FFFFFF"),
	},
	"cursed_altar": {
		"path": TILE_S1_ROOT + "cursed_altar.png",
		"size": Vector2i(68, 68),
		"color": Color("#7A141C"),
		"accent": Color("#F0C256"),
	},
	"floor_z2": {
		"path": TILE_S2_ROOT + "tile_floor_z2.png",
		"size": Vector2i(32, 32),
		"color": Color("#4C5446"),
		"accent": Color("#22A89C"),
	},
	"wall_z2": {
		"path": TILE_S2_ROOT + "tile_wall_z2.png",
		"size": Vector2i(32, 32),
		"color": Color("#5A584A"),
		"accent": Color("#36C4B8"),
	},
	"pillar_z2": {
		"path": TILE_S2_ROOT + "tile_pillar_z2.png",
		"size": Vector2i(56, 56),
		"color": Color("#6B6452"),
		"accent": Color("#32E6D6"),
	},
	"pillar_submerged_z2": {
		"path": TILE_S2_ROOT + "tile_pillar_submerged_z2.png",
		"size": Vector2i(56, 56),
		"color": Color("#246874"),
		"accent": Color("#64E8E0"),
	},
	"sunken_shrine_altar": {
		"path": TILE_S2_ROOT + "sunken_shrine_altar.png",
		"size": Vector2i(68, 68),
		"color": Color("#2F7B78"),
		"accent": Color("#FFE066"),
	},
	"leviathan_segment": {
		"path": ENEMY_S2_ROOT + "leviathan_segment.png",
		"size": Vector2i(96, 96),
		"color": Color("#2A9284"),
		"accent": Color("#F5C443"),
	},
	"leviathan_tail_core": {
		"path": ENEMY_S2_ROOT + "leviathan_tail_core.png",
		"size": Vector2i(96, 96),
		"color": Color("#248A82"),
		"accent": Color("#38F8FF"),
	},
}

const BACKDROP_SPECS: Dictionary = {
	"title": {
		"path": BACKDROP_ROOT + "bg_title_screen.png",
		"size": Vector2i(720, 1280),
	},
	"sector1_arena": {
		"path": BACKDROP_ROOT + "bg_sector1_arena.png",
		"size": Vector2i(720, 1280),
	},
	"sector2_arena": {
		"path": BACKDROP_ROOT + "bg_sector2_arena.png",
		"size": Vector2i(720, 1280),
	},
}

const TRAIT_ICON_IDS: Array = [
	# 8 Active Runes
	"crimson_fang",
	"ember_brand",
	"rime_shard",
	"storm_conduit",
	"phantom_echo",
	"void_tether",
	"vampiric_rune",
	"executioner_brand",
	# 8 Tactical Passives
	"ricochet_mastery",
	"deadeye_scope",
	"parry_guard",
	"blood_chalice",
	"iron_spurs",
	"glass_fang",
	"tempo_surge",
	"executioner_toll",
	# 6 Tier-1 Evolutions
	"hemo_pyre",
	"glacial_storm",
	"astral_lance",
	"abyssal_maul",
	"frost_shatter",
	"reaper_oath",
	# 3 Tier-2 Apex Hybrids
	"eclipse_singularity",
	"tempest_of_ruin",
	"crimson_sovereign",
	# Zone 2: 6 Active Runes (2 Standard + 4 Rare)
	"tidal_crest",
	"sandstone_seal",
	"maelstrom_core",
	"shatterglass_tide",
	"sunken_oath",
	"abyssal_resonance",
	# Zone 2: 4 Passives
	"current_rider",
	"pillar_breaker",
	"acute_geometry",
	"dredgers_luck",
	# Zone 2: 7 Tier-1 Evolutions
	"riptide_crusher",
	"monsoon_arc",
	"crystalline_tomb",
	"abyssal_whirlpool",
	"prismatic_undertow",
	"trench_guillotine",
	"sirens_chalice",
	# Zone 2: 3 Tier-2 Apex Hybrids
	"leviathan_maelstrom",
	"sovereign_of_the_deep",
	"tempest_refraction",
]

static var _tex_cache: Dictionary = {}
static var _hero_frames_cache: Dictionary = {}
static var _hero_portrait_frames_cache: Dictionary = {}
static var _enemy_frames_cache: Dictionary = {}
static var _fallback_cache: Dictionary = {}


const HERO_DIR_ROWS: Array[String] = ["e", "s", "n", "se", "ne"]

## Returns cached 10-frame x 5-row (8-angle via flip_h) high-craft 2x SpriteFrames for a playable hero:
## idle_focus_<dir> ([0..3] 7fps), flight_dash_<dir> ([4..6] 16fps), wall_squish_<dir> ([7]), brake_fire_<dir> ([8..9] 16fps).
## Also populates unsuffixed aliases ("default", "idle_focus", etc.) mapped to row 0 ("e") for UI spotlights.
static func get_hero_frames(hero_id: String) -> SpriteFrames:
	var key := hero_id.to_lower()
	if not HERO_SPECS.has(key):
		key = "kip"
	if _hero_frames_cache.has(key):
		return _hero_frames_cache[key] as SpriteFrames

	var spec: Dictionary = HERO_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		sheet = _make_fallback_texture(frame_size, spec["color"] as Color, spec["accent"] as Color)

	var frames := SpriteFrames.new()
	for row_idx in range(HERO_DIR_ROWS.size()):
		var dkey: String = HERO_DIR_ROWS[row_idx]
		var idle_tex := [
			_slice_frame(sheet, 0, frame_size, row_idx),
			_slice_frame(sheet, 1, frame_size, row_idx),
			_slice_frame(sheet, 2, frame_size, row_idx),
			_slice_frame(sheet, 3, frame_size, row_idx),
		]
		var dash_tex := [
			_slice_frame(sheet, 4, frame_size, row_idx),
			_slice_frame(sheet, 5, frame_size, row_idx),
			_slice_frame(sheet, 6, frame_size, row_idx),
		]
		var squish_tex := [_slice_frame(sheet, 7, frame_size, row_idx)]
		var fire_tex := [
			_slice_frame(sheet, 8, frame_size, row_idx),
			_slice_frame(sheet, 9, frame_size, row_idx),
		]
		_configure_anim(frames, "idle_focus_" + dkey, idle_tex, 7.0, true)
		_configure_anim(frames, "flight_dash_" + dkey, dash_tex, 16.0, true)
		_configure_anim(frames, "wall_squish_" + dkey, squish_tex, 1.0, false)
		_configure_anim(frames, "brake_fire_" + dkey, fire_tex, 16.0, false)
		if row_idx == 0:
			_configure_anim(frames, "default", idle_tex, 7.0, true)
			_configure_anim(frames, "idle_focus", idle_tex, 7.0, true)
			_configure_anim(frames, "flight_dash", dash_tex, 16.0, true)
			_configure_anim(frames, "wall_squish", squish_tex, 1.0, false)
			_configure_anim(frames, "brake_fire", fire_tex, 16.0, false)

	_hero_frames_cache[key] = frames
	return frames


## Returns base world scale for a hero sprite so 2x pixel-art preserves exact arena footprint.
static func get_hero_base_scale(hero_id: String) -> float:
	var key := hero_id.to_lower()
	if not HERO_SPECS.has(key):
		key = "kip"
	return float(HERO_SPECS[key].get("base_scale", 0.5))


## Returns cached 8-frame full-body 3/4-front chunky arcade SpriteFrames for the Character Selection Menu:
## "idle" ([0..5] 8fps grounded loop) and "ready" ([6..7] 6fps one-shot combat-ready flourish).
static func get_hero_portrait_frames(hero_id: String) -> SpriteFrames:
	var key := hero_id.to_lower()
	if not HERO_PORTRAIT_SPECS.has(key):
		key = "kip"
	if _hero_portrait_frames_cache.has(key):
		return _hero_portrait_frames_cache[key] as SpriteFrames

	var spec: Dictionary = HERO_PORTRAIT_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		return get_hero_frames(key)

	var idle_tex := [
		_slice_frame(sheet, 0, frame_size),
		_slice_frame(sheet, 1, frame_size),
		_slice_frame(sheet, 2, frame_size),
		_slice_frame(sheet, 3, frame_size),
		_slice_frame(sheet, 4, frame_size),
		_slice_frame(sheet, 5, frame_size),
	]
	var ready_tex := [
		_slice_frame(sheet, 6, frame_size),
		_slice_frame(sheet, 7, frame_size),
	]
	var frames := SpriteFrames.new()
	_configure_anim(frames, "default", idle_tex, 8.0, true)
	_configure_anim(frames, "idle", idle_tex, 8.0, true)
	_configure_anim(frames, "ready", ready_tex, 5.5, false)

	_hero_portrait_frames_cache[key] = frames
	return frames


## Returns exact integer UI display scale for a hero's full-body select-screen portrait.
static func get_hero_portrait_scale(hero_id: String) -> float:
	var key := hero_id.to_lower()
	if not HERO_PORTRAIT_SPECS.has(key):
		key = "kip"
	return float(HERO_PORTRAIT_SPECS[key].get("ui_scale", 2.0))


## Returns a single hero frame Texture2D (useful for UI portraits & hero cards).
static func get_hero_texture(hero_id: String, frame_index: int = 0) -> Texture2D:
	var key := hero_id.to_lower()
	if not HERO_SPECS.has(key):
		key = "kip"
	var spec: Dictionary = HERO_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		return _make_fallback_texture(frame_size, spec["color"] as Color, spec["accent"] as Color)
	return _slice_frame(sheet, clampi(frame_index, 0, 9), frame_size)


## Returns cached 6-frame high-craft 2x SpriteFrames for an enemy/boss:
## "idle" ([0..3] 8fps loop) and "attack" ([4..5] 12fps loop for telegraphs/lunges/lasers).
static func get_enemy_frames(enemy_id: String) -> SpriteFrames:
	var key := _resolve_enemy_key(enemy_id)
	if _enemy_frames_cache.has(key):
		return _enemy_frames_cache[key] as SpriteFrames

	var spec: Dictionary = ENEMY_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		sheet = _make_fallback_texture(frame_size, spec["color"] as Color, spec["accent"] as Color)

	var idle_tex := [
		_slice_frame(sheet, 0, frame_size),
		_slice_frame(sheet, 1, frame_size),
		_slice_frame(sheet, 2, frame_size),
		_slice_frame(sheet, 3, frame_size),
	]
	var atk_tex := [
		_slice_frame(sheet, 4, frame_size),
		_slice_frame(sheet, 5, frame_size),
	]
	var frames := SpriteFrames.new()
	_configure_anim(frames, "default", idle_tex, 8.0, true)
	_configure_anim(frames, "idle", idle_tex, 8.0, true)
	_configure_anim(frames, "attack", atk_tex, 12.0, true)

	_enemy_frames_cache[key] = frames
	return frames


## Returns base world scale for an enemy/boss sprite (0.5 standard 1:1 world footprint; ~0.5-0.515 for 1.5x bosses).
static func get_enemy_base_scale(enemy_id: String) -> float:
	var key := _resolve_enemy_key(enemy_id)
	return float(ENEMY_SPECS[key].get("base_scale", 0.5))


## Returns frame 0 Texture2D for an enemy/boss.
static func get_enemy_texture(enemy_id: String) -> Texture2D:
	var key := _resolve_enemy_key(enemy_id)
	var spec: Dictionary = ENEMY_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		return _make_fallback_texture(frame_size, spec["color"] as Color, spec["accent"] as Color)
	return _slice_frame(sheet, 0, frame_size)


## Returns pickup Texture2D for "xp", "shard", "fusion_core", or "heal".
static func get_pickup_texture(kind: String) -> Texture2D:
	var key := kind.to_lower()
	if not PICKUP_SPECS.has(key):
		key = "xp"
	var spec: Dictionary = PICKUP_SPECS[key]
	var tex := _load_texture(spec["path"] as String)
	if tex != null:
		return tex
	return _make_fallback_texture(spec["size"] as Vector2i, spec["color"] as Color, spec["accent"] as Color)


## Returns projectile Texture2D for "rail_bolt", "flak_pellet", "spark_bolt", "enemy_orb", "enemy_needle".
static func get_projectile_texture(kind: String) -> Texture2D:
	var key := kind.to_lower()
	if not PROJECTILE_SPECS.has(key):
		key = "rail_bolt"
	var spec: Dictionary = PROJECTILE_SPECS[key]
	var tex := _load_texture(spec["path"] as String)
	if tex != null:
		return tex
	return _make_fallback_texture(spec["size"] as Vector2i, spec["color"] as Color, spec["accent"] as Color)


## Returns arena tile/prop Texture2D for "floor", "wall", "bumper", or "cursed_altar".
static func get_tile_texture(kind: String) -> Texture2D:
	var key := kind.to_lower()
	if not TILE_SPECS.has(key):
		key = "floor"
	var spec: Dictionary = TILE_SPECS[key]
	var tex := _load_texture(spec["path"] as String)
	if tex != null:
		return tex
	return _make_fallback_texture(spec["size"] as Vector2i, spec["color"] as Color, spec["accent"] as Color)


## Returns a specific frame sliced from a multi-frame tile/prop spritesheet (e.g., pillar_z2, leviathan_segment).
static func get_tile_frame(kind: String, frame_index: int = 0) -> Texture2D:
	var key := kind.to_lower()
	if not TILE_SPECS.has(key):
		key = "floor"
	var spec: Dictionary = TILE_SPECS[key]
	var frame_size: Vector2i = spec["size"]
	var sheet := _load_texture(spec["path"] as String)
	if sheet == null:
		return _make_fallback_texture(frame_size, spec["color"] as Color, spec["accent"] as Color)
	if sheet.get_width() >= (frame_index + 1) * frame_size.x:
		return _slice_frame(sheet, frame_index, frame_size)
	return sheet


## Returns full-bleed HD 2x backdrop Texture2D ("title" or "sector1_arena").
static func get_background_texture(kind: String) -> Texture2D:
	var key := kind.to_lower()
	if not BACKDROP_SPECS.has(key):
		return null
	var spec: Dictionary = BACKDROP_SPECS[key]
	return _load_texture(spec["path"] as String)


## Returns 24x24 pixel-art icon Texture2D for any Active Rune, Passive, Evolution, or Apex Hybrid.
static func get_trait_icon(id: String) -> Texture2D:
	var key := id.to_lower()
	var path := ICON_ROOT + key + ".png"
	var tex := _load_texture(path)
	if tex != null:
		return tex
	var col := Color("#FFCB3B")
	var td := DataRegistry.get_trait(key)
	if td != null:
		col = td.accent_color
	else:
		var fd := DataRegistry.get_fusion(key)
		if fd != null:
			col = fd.accent_color
	return _make_fallback_texture(Vector2i(24, 24), col, Color("#FFFFFF"))


## Clears cached textures/frames (handy for hot-reloading sprites during dev).
static func clear_cache() -> void:
	_tex_cache.clear()
	_hero_frames_cache.clear()
	_hero_portrait_frames_cache.clear()
	_enemy_frames_cache.clear()
	_fallback_cache.clear()


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

static func _resolve_enemy_key(enemy_id: String) -> String:
	var key := enemy_id.to_lower()
	if ENEMY_ALIASES.has(key):
		key = ENEMY_ALIASES[key] as String
	if not ENEMY_SPECS.has(key):
		key = "shadow_bat"
	return key


static func _load_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	# Fallback for unimported raw PNGs (e.g., fresh headless runs before .godot/imported exists)
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				tex = ImageTexture.create_from_image(img)

	if tex != null:
		_tex_cache[res_path] = tex
	return tex


static func _slice_frame(sheet: Texture2D, frame_index: int, frame_size: Vector2i, row_index: int = 0) -> Texture2D:
	if sheet == null:
		return _make_fallback_texture(frame_size, Color("#22DBFF"), Color("#FFFFFF"))
	var req_x := frame_index * frame_size.x
	var req_y := row_index * frame_size.y
	if sheet.get_height() < req_y + frame_size.y:
		req_y = 0
	if sheet.get_width() >= req_x + frame_size.x and sheet.get_height() >= req_y + frame_size.y:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(req_x, req_y, frame_size.x, frame_size.y)
		atlas.filter_clip = true
		return atlas
	return sheet


static func _configure_anim(
	frames: SpriteFrames,
	anim_name: String,
	textures: Array,
	fps: float,
	loop: bool,
) -> void:
	if frames.has_animation(anim_name):
		frames.clear(anim_name)
	else:
		frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for tex in textures:
		if tex is Texture2D:
			frames.add_frame(anim_name, tex as Texture2D)


static func _make_fallback_texture(size: Vector2i, primary: Color, accent: Color) -> Texture2D:
	var cache_key := "%dx%d_%s_%s" % [size.x, size.y, primary.to_html(), accent.to_html()]
	if _fallback_cache.has(cache_key):
		return _fallback_cache[cache_key] as Texture2D

	var w := maxi(4, size.x)
	var h := maxi(4, size.y)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var outline := Color("#0B0D14")
	var center := Vector2(w * 0.5, h * 0.5)
	var rx := maxf(1.5, w * 0.42)
	var ry := maxf(1.5, h * 0.42)

	for y in range(h):
		for x in range(w):
			var dx := (x + 0.5 - center.x) / rx
			var dy := (y + 0.5 - center.y) / ry
			var d := dx * dx + dy * dy
			if d <= 0.25:
				img.set_pixel(x, y, accent)
			elif d <= 0.85:
				img.set_pixel(x, y, primary)
			elif d <= 1.05:
				img.set_pixel(x, y, outline)

	var tex := ImageTexture.create_from_image(img)
	_fallback_cache[cache_key] = tex
	return tex
