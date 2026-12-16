extends Node

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")
const TownWorld := preload("res://src/ui/sanctuary_town_world.gd")

const ENV_SPRITE_FILENAMES: Array[String] = [
	"grass_0.png", "grass_1.png", "grass_2.png", "grass_3.png", "grass_4.png", "grass_5.png",
	"forest_floor_0.png", "forest_floor_1.png", "forest_floor_2.png",
	"water_0.png", "water_1.png", "water_2.png",
	"fountain_0.png", "fountain_1.png",
	"road_cobble_sheet.png", "plaza_center.png", "bridge_ns.png", "bridge_ew.png", "yard_pad.png",
	"lamp_post.png", "signpost.png", "bench.png", "cart_hay.png", "crates_barrels.png",
	"bush_flowers.png", "bush_green.png", "rock_moss.png", "fence_h.png", "fence_v.png",
	"tree_blossom.png", "tree_oak.png", "tree_pine.png",
	"waygate_active.png", "waygate_dormant.png", "villagers.png",
]

var _checks: int = 0
var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		push_error("ASSET ASSERT FAILED: " + msg)


func _ready() -> void:
	call_deferred("_run_all")


func _check_texture_asset(label: String, res_path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(res_path)
	_assert(FileAccess.file_exists(abs_path), "%s missing on disk: %s" % [label, res_path])
	_assert(ResourceLoader.exists(res_path), "%s missing from ResourceLoader: %s" % [label, res_path])
	var tex := SpriteLibrary._load_texture(res_path)
	_assert(tex != null and tex.get_width() > 0 and tex.get_height() > 0, "%s failed to load texture: %s" % [label, res_path])


func _run_all() -> void:
	SpriteLibrary.clear_cache()

	# 1. SpriteLibrary spec dictionaries
	var spec_groups: Array[Dictionary] = [
		{"name": "HERO_SPECS", "dict": SpriteLibrary.HERO_SPECS},
		{"name": "HERO_PORTRAIT_SPECS", "dict": SpriteLibrary.HERO_PORTRAIT_SPECS},
		{"name": "ENEMY_SPECS", "dict": SpriteLibrary.ENEMY_SPECS},
		{"name": "PICKUP_SPECS", "dict": SpriteLibrary.PICKUP_SPECS},
		{"name": "PROJECTILE_SPECS", "dict": SpriteLibrary.PROJECTILE_SPECS},
		{"name": "TILE_SPECS", "dict": SpriteLibrary.TILE_SPECS},
		{"name": "BACKDROP_SPECS", "dict": SpriteLibrary.BACKDROP_SPECS},
	]
	for grp in spec_groups:
		var gname: String = grp["name"]
		var d: Dictionary = grp["dict"]
		for key in d.keys():
			var spec: Dictionary = d[key]
			var p: String = str(spec.get("path", ""))
			_check_texture_asset("%s[%s]" % [gname, key], p)

	# 2. Trait & evolution icons
	for icon_id in SpriteLibrary.TRAIT_ICON_IDS:
		var path := SpriteLibrary.ICON_ROOT + str(icon_id) + ".png"
		_check_texture_asset("TRAIT_ICON[%s]" % str(icon_id), path)

	# 2b. Title screen pixel-art UI assets
	for ui_name in ["title_logo.png", "title_pedestal.png", "title_slime.png", "title_btn_red.png", "title_btn_indigo.png", "title_btn_slate.png"]:
		_check_texture_asset("TITLE_UI[%s]" % ui_name, "res://assets/ui/" + ui_name)

	# 3. Bundled UI fonts
	var font_paths: Array[String] = [
		UITheme.FONT_ARCADE_LOGO_PATH,
		UITheme.FONT_DISPLAY_PATH,
		UITheme.FONT_ARCADE_SUB_PATH,
		UITheme.FONT_UI_BOLD_PATH,
		UITheme.FONT_UI_SEMI_PATH,
		UITheme.FONT_UI_REG_PATH,
	]
	for fp in font_paths:
		var abs_fp := ProjectSettings.globalize_path(fp)
		_assert(FileAccess.file_exists(abs_fp), "Font missing on disk: " + fp)
		_assert(ResourceLoader.exists(fp), "Font missing from ResourceLoader: " + fp)
		var loaded := ResourceLoader.load(fp)
		_assert(loaded is FontFile, "Font failed to load as FontFile: " + fp)

	# 4. Sanctuary buildings & environment sprites across both zones
	var prev_zone := MetaManager.active_zone_id
	var zone_defs: Array[Dictionary] = [
		{"id": "zone_1", "buildings": MetaManager.VALID_BUILDING_IDS},
		{"id": "zone_2", "buildings": MetaManager.ZONE_2_BUILDING_IDS},
	]
	for zd in zone_defs:
		var zid: String = zd["id"]
		MetaManager.active_zone_id = zid
		var b_root := TownWorld._zone_building_root()
		var e_root := TownWorld._zone_env_root()
		var b_ids: Array[String] = zd["buildings"]
		for bid in b_ids:
			for tier in range(1, MetaManager.MAX_BUILDING_TIER + 1):
				var fname := "%s_t%d.png" % [bid, tier]
				var res_path := b_root + fname
				_assert(FileAccess.file_exists(ProjectSettings.globalize_path(res_path)), "Building missing on disk [%s]: %s" % [zid, res_path])
				_assert(ResourceLoader.exists(res_path), "Building missing in ResourceLoader [%s]: %s" % [zid, res_path])
				var btex := TownWorld.load_building_tex(fname)
				_assert(btex != null and btex.get_width() > 0, "Building texture null [%s]: %s" % [zid, fname])

		for env_name in ENV_SPRITE_FILENAMES:
			var env_path := e_root + env_name
			_assert(FileAccess.file_exists(ProjectSettings.globalize_path(env_path)), "Env sprite missing on disk [%s]: %s" % [zid, env_path])
			_assert(ResourceLoader.exists(env_path), "Env sprite missing in ResourceLoader [%s]: %s" % [zid, env_path])
			var etex := TownWorld.load_env_tex(env_name)
			_assert(etex != null and etex.get_width() > 0, "Env texture null [%s]: %s" % [zid, env_name])

	MetaManager.active_zone_id = prev_zone

	if _failures.is_empty():
		print("ALL %d ASSET INTEGRITY CHECKS PASSED" % _checks)
		get_tree().quit(0)
	else:
		printerr("ASSET CHECK FAILURES (%d / %d):" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		get_tree().quit(1)
