class_name SanctuaryTownWorld
extends Node2D

## Interactive 20x20 Y-sorted storybook pixel-art town world rendered inside SanctuaryOverlay's SubViewport.
## Pre-bakes seamless meadow, forest floor, auto-connected cobblestone roads, sun-compass plaza,
## valley brook & bridges into a cached terrain texture, then layers Y-sorted props, lighting,
## ambient nature life, chimney smoke, and road-strolling pixel townsfolk.

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")
const SANCTUARY_TEX_ROOT := "res://assets/sanctuary/"

const TILE_SIZE := 64.0
const SUB_TILE := 32
const GRID_COLS := 20
const GRID_ROWS := 20
const WORLD_W := TILE_SIZE * GRID_COLS
const WORLD_H := TILE_SIZE * GRID_ROWS

# Extra 10 sub-tile margin (320 px) on every side -> 60x60 sub-tiles = 1920x1920 baked ground canvas
const MARGIN_SUBTILES := 10
const TOTAL_SUBTILES := GRID_COLS * 2 + MARGIN_SUBTILES * 2
const GROUND_ORIGIN := Vector2(-MARGIN_SUBTILES * SUB_TILE, -MARGIN_SUBTILES * SUB_TILE)

const MIN_ZOOM := 0.45
const MAX_ZOOM := 2.0
const DEFAULT_ZOOM := 0.75

const TIER_COLORS: Array[Color] = [
	Color(0.60, 0.60, 0.66),
	Color(0.76, 0.78, 0.84), # T1
	Color(0.38, 0.88, 1.00), # T2
	Color(0.76, 0.52, 1.00), # T3
	Color(1.00, 0.80, 0.26), # T4
	Color(1.00, 0.36, 0.42), # T5
]

const VILLAGER_COLORS: Dictionary = {
	"forge": Color(0.86, 0.36, 0.24),
	"bakery": Color(0.98, 0.66, 0.30),
	"church": Color(0.38, 0.68, 0.98),
	"tavern": Color(0.32, 0.82, 0.50),
	"apothecary": Color(0.72, 0.48, 0.98),
	"market": Color(0.98, 0.82, 0.28),
	"reef_mason": Color(0.84, 0.70, 0.40),
	"kelp_bakery": Color(0.96, 0.60, 0.44),
	"tide_shrine": Color(0.30, 0.90, 0.88),
	"diver_tavern": Color(0.34, 0.84, 0.60),
	"pearl_alchemist": Color(0.68, 0.54, 1.00),
	"dredger_market": Color(1.00, 0.82, 0.32),
}

const PENNANT_COLORS: Array[Color] = [
	Color(0.96, 0.30, 0.34),
	Color(0.98, 0.80, 0.24),
	Color(0.32, 0.78, 0.96),
	Color(0.42, 0.88, 0.46),
	Color(0.84, 0.46, 0.96),
]

static var _tex_cache: Dictionary = {}
static var _env_tex_cache: Dictionary = {}
static var _env_img_cache: Dictionary = {}

var camera: Camera2D
var _target_zoom: float = DEFAULT_ZOOM
var _anim_time: float = 0.0

var _y_sort_root: Node2D
var _overlay_layer: _TownOverlayDrawer
var _building_nodes: Dictionary = {} # "x,y" -> Node2D
var _prop_nodes: Array[Node2D] = []
var _sway_trees: Array[Dictionary] = []
var _fountain_spr: Sprite2D = null
var _fountain_frames: Array[Texture2D] = []
var _water_frames: Array[Texture2D] = []
var _water_subtiles: Array[Vector2i] = []
var _road_cells: Dictionary = {} # Vector2i -> true
var _lamp_positions: Array[Vector2] = []
var _plaza_lamp_tops: Array[Vector2] = []
var _ground_tex: ImageTexture = null

var _villagers: Array[_TownVillager] = []
var _villager_sheet: Texture2D = null
var _koi_fish: Array[Dictionary] = []
var _lotus_blooms: Array[Dictionary] = []
var _portal_spr: Sprite2D = null
var _portal_world_pos: Vector2 = Vector2(640.0, 384.0)
var _travel_hero_spr: AnimatedSprite2D = null
var _portal_ripple_t: float = 0.0
var _portal_ripple_active: bool = false
var _smoke_puffs: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _sun_motes: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _cloud_shadows: Array[Dictionary] = []
var _smoke_accum: float = 0.0

var selected_cell: Vector2i = Vector2i(8, 9)
var twin_cells: Array[Vector2i] = []
var drag_active: bool = false
var drag_source_cell: Vector2i = Vector2i(-1, -1)
var drag_hover_cell: Vector2i = Vector2i(-1, -1)
var drag_tex: Texture2D = null

var _rng := RandomNumberGenerator.new()
var _sim_active: bool = false
var _last_ground_sig: String = ""
var _loaded_env_zone: String = ""


func set_simulation_active(active: bool) -> void:
	_sim_active = active
	set_process(active)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()

	camera = Camera2D.new()
	camera.enabled = true
	camera.position = Vector2(10.0 * TILE_SIZE, 10.0 * TILE_SIZE)
	camera.zoom = Vector2(DEFAULT_ZOOM, DEFAULT_ZOOM)
	add_child(camera)

	_y_sort_root = Node2D.new()
	_y_sort_root.y_sort_enabled = true
	add_child(_y_sort_root)

	_overlay_layer = _TownOverlayDrawer.new()
	_overlay_layer.world = self
	_overlay_layer.z_index = 20
	add_child(_overlay_layer)

	_reload_zone_anim_frames()

	_init_ambient_life()
	set_process(_sim_active)


func _reload_zone_anim_frames() -> void:
	var cur_zone := MetaManager.active_zone_id if MetaManager != null else "zone_1"
	if _loaded_env_zone == cur_zone and not _water_frames.is_empty():
		return
	_loaded_env_zone = cur_zone
	_water_frames.clear()
	_fountain_frames.clear()
	for wf_name in ["water_0.png", "water_1.png", "water_2.png"]:
		var wt := load_env_tex(wf_name)
		if wt != null:
			_water_frames.append(wt)
	for ff_name in ["fountain_0.png", "fountain_1.png"]:
		var ft := load_env_tex(ff_name)
		if ft != null:
			_fountain_frames.append(ft)
	_villager_sheet = load_env_tex("villagers.png")


func _init_ambient_life() -> void:
	_butterflies.clear()
	var b_cols: Array[Color] = [
		Color(1.0, 0.88, 0.36),
		Color(1.0, 0.62, 0.82),
		Color(0.58, 0.90, 1.0),
		Color(0.98, 0.98, 0.90),
	]
	for i in range(12):
		_butterflies.append({
			"anchor": Vector2(_rng.randf_range(340.0, 940.0), _rng.randf_range(340.0, 940.0)),
			"radius": _rng.randf_range(16.0, 42.0),
			"speed": _rng.randf_range(0.9, 1.7),
			"phase": _rng.randf_range(0.0, TAU),
			"col": b_cols[i % b_cols.size()],
		})

	_sun_motes.clear()
	for i in range(16):
		_sun_motes.append({
			"pos": Vector2(_rng.randf_range(260.0, 1020.0), _rng.randf_range(260.0, 1020.0)),
			"phase": _rng.randf_range(0.0, TAU),
			"speed": _rng.randf_range(0.6, 1.4),
		})

	_birds.clear()
	for i in range(3):
		_birds.append({
			"pos": Vector2(_rng.randf_range(-100.0, 1280.0), _rng.randf_range(80.0, 1180.0)),
			"vel": Vector2(_rng.randf_range(22.0, 34.0), _rng.randf_range(-11.0, -4.0)),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_cloud_shadows.clear()
	for i in range(3):
		_cloud_shadows.append({
			"pos": Vector2(float(i) * 520.0 - 100.0, _rng.randf_range(180.0, 1100.0)),
			"rx": _rng.randf_range(130.0, 210.0),
			"ry": _rng.randf_range(70.0, 110.0),
			"speed": _rng.randf_range(9.0, 15.0),
		})


func _process(delta: float) -> void:
	if not _sim_active:
		return
	_anim_time += delta
	var cur_z := camera.zoom.x
	if absf(cur_z - _target_zoom) > 0.002:
		var nz := lerpf(cur_z, _target_zoom, clampf(delta * 14.0, 0.0, 1.0))
		camera.zoom = Vector2(nz, nz)

	for v in _villagers:
		v.step(delta, _rng)

	# Gentle breeze sway on Y-sorted trees
	for td in _sway_trees:
		var t_spr: Sprite2D = td["node"] as Sprite2D
		if is_instance_valid(t_spr):
			var ph: float = float(td["phase"])
			t_spr.rotation = sin(_anim_time * 1.45 + ph) * 0.022

	# 2-frame fountain splash swap
	if is_instance_valid(_fountain_spr) and _fountain_frames.size() >= 2:
		var f_idx := int(floor(_anim_time * 3.6)) % 2
		if _fountain_spr.texture != _fountain_frames[f_idx]:
			_fountain_spr.texture = _fountain_frames[f_idx]

	_step_ambient_particles(delta)
	if _portal_ripple_active:
		_portal_ripple_t += delta
	for kf in _koi_fish:
		var ang := float(kf["angle"]) + float(kf["speed"]) * delta
		kf["angle"] = ang
	queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func _step_ambient_particles(delta: float) -> void:
	# Chimney smoke & magical sparkles rising from placed buildings
	_smoke_accum += delta
	if _smoke_accum >= 0.34 and not MetaManager.town_buildings.is_empty():
		_smoke_accum = 0.0
		var keys := MetaManager.town_buildings.keys()
		var pick_k: String = str(keys[_rng.randi() % keys.size()])
		var cell := MetaManager.parse_tile_key(pick_k)
		var data := MetaManager.get_tile(cell)
		if not data.is_empty():
			var bt := str(data.get("type", "forge"))
			if bt in ["forge", "bakery", "tavern", "apothecary", "church", "reef_mason", "kelp_bakery", "tide_shrine", "diver_tavern", "pearl_alchemist"] and _smoke_puffs.size() < 28:
				var p_col := Color(0.82, 0.84, 0.88, 0.65)
				var is_spark := false
				if bt == "forge" or bt == "reef_mason":
					p_col = Color(1.0, 0.56, 0.24, 0.78) if _rng.randf() < 0.38 else Color(0.55, 0.52, 0.56, 0.62)
				elif bt == "bakery" or bt == "kelp_bakery":
					p_col = Color(0.98, 0.94, 0.88, 0.68)
				elif bt == "apothecary" or bt == "pearl_alchemist":
					p_col = Color(0.32, 0.96, 0.90, 0.78)
					is_spark = true
				elif bt == "church" or bt == "tide_shrine":
					p_col = Color(0.42, 0.94, 1.0, 0.78) if bt == "tide_shrine" else Color(1.0, 0.90, 0.44, 0.78)
					is_spark = true
				_smoke_puffs.append({
					"pos": Vector2((cell.x + 0.5) * TILE_SIZE + _rng.randf_range(-10.0, 10.0), (cell.y + 0.28) * TILE_SIZE),
					"vel": Vector2(_rng.randf_range(4.0, 10.0), _rng.randf_range(-18.0, -11.0)),
					"life": 0.0,
					"max_life": _rng.randf_range(1.4, 2.3),
					"size": 2.0 if is_spark else _rng.randf_range(2.5, 4.0),
					"col": p_col,
				})

	for i in range(_smoke_puffs.size() - 1, -1, -1):
		var sp: Dictionary = _smoke_puffs[i]
		sp["life"] = float(sp["life"]) + delta
		if float(sp["life"]) >= float(sp["max_life"]):
			_smoke_puffs.remove_at(i)
		else:
			sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta

	for b in _birds:
		var p := (b["pos"] as Vector2) + (b["vel"] as Vector2) * delta
		if p.x > WORLD_W + 260.0:
			p.x = -240.0
			p.y = _rng.randf_range(160.0, 1220.0)
		elif p.y < -240.0:
			p.y = WORLD_H + 220.0
		b["pos"] = p

	for cs in _cloud_shadows:
		var cp := cs["pos"] as Vector2
		cp.x += float(cs["speed"]) * delta
		if cp.x > WORLD_W + 320.0:
			cp.x = -320.0
			cp.y = _rng.randf_range(120.0, 1180.0)
		cs["pos"] = cp


func reset_camera() -> void:
	camera.position = Vector2(10.0 * TILE_SIZE, 10.0 * TILE_SIZE)
	_target_zoom = DEFAULT_ZOOM
	camera.zoom = Vector2(DEFAULT_ZOOM, DEFAULT_ZOOM)


func get_zone_portal_world_pos() -> Vector2:
	if MetaManager != null and MetaManager.active_zone_id == "zone_2":
		# Southern Gatehouse returning South to Ironhaven (visible at bottom of default view)
		return Vector2(10.0 * TILE_SIZE, 14.35 * TILE_SIZE)
	# Northern Shanshui Waygate Bridge leading North to Yunshui Cloister (fully visible inside default frame!)
	return Vector2(10.0 * TILE_SIZE, 6.75 * TILE_SIZE)


func get_zone_portal_hit_rect() -> Rect2:
	var p := get_zone_portal_world_pos()
	return Rect2(p.x - 66.0, p.y - 122.0, 132.0, 136.0)


func is_world_pos_on_zone_portal(wpos: Vector2) -> bool:
	return get_zone_portal_hit_rect().has_point(wpos)


func is_zone_portal_open() -> bool:
	if MetaManager == null:
		return false
	if MetaManager.active_zone_id == "zone_2":
		return true
	return MetaManager.is_zone_2_unlocked()


func focus_waygate() -> void:
	var p := get_zone_portal_world_pos()
	camera.position = p + Vector2(0.0, -40.0)
	_target_zoom = clampf(maxf(_target_zoom, 0.95), MIN_ZOOM, MAX_ZOOM)
	_clamp_camera()


func animate_camera_to(target_pos: Vector2, target_zoom: float, duration: float) -> Tween:
	_target_zoom = clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(camera, "position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(camera, "zoom", Vector2(_target_zoom, _target_zoom), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return tw


func play_travel_hero_enter(hero_id: String, duration: float = 0.55) -> void:
	clear_travel_hero()
	var p := get_zone_portal_world_pos()
	var going_north := (MetaManager == null or MetaManager.active_zone_id == "zone_1")
	var start_pos := p + Vector2(0.0, 62.0 if going_north else -76.0)
	var end_pos := p + Vector2(0.0, -34.0)

	_travel_hero_spr = AnimatedSprite2D.new()
	_travel_hero_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_travel_hero_spr.sprite_frames = SpriteLibrary.get_hero_frames(hero_id)
	_travel_hero_spr.scale = Vector2(0.72, 0.72)
	_travel_hero_spr.position = start_pos
	_travel_hero_spr.z_index = 18
	var anim_name := "flight_dash_n" if going_north else "flight_dash_s"
	if _travel_hero_spr.sprite_frames != null and _travel_hero_spr.sprite_frames.has_animation(anim_name):
		_travel_hero_spr.play(anim_name)
	_y_sort_root.add_child(_travel_hero_spr)

	_portal_ripple_active = true
	_portal_ripple_t = 0.0

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_travel_hero_spr, "position", end_pos, duration * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_travel_hero_spr, "scale", Vector2(0.18, 0.18), duration * 0.45).set_delay(duration * 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_travel_hero_spr, "modulate:a", 0.0, duration * 0.35).set_delay(duration * 0.55)


func play_travel_hero_exit(hero_id: String, duration: float = 0.60) -> void:
	clear_travel_hero()
	var p := get_zone_portal_world_pos()
	var arriving_in_z2 := (MetaManager != null and MetaManager.active_zone_id == "zone_2")
	var start_pos := p + Vector2(0.0, -34.0)
	var end_pos := p + Vector2(0.0, -90.0 if arriving_in_z2 else 68.0)

	_travel_hero_spr = AnimatedSprite2D.new()
	_travel_hero_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_travel_hero_spr.sprite_frames = SpriteLibrary.get_hero_frames(hero_id)
	_travel_hero_spr.scale = Vector2(0.22, 0.22)
	_travel_hero_spr.modulate = Color(0.85, 1.0, 1.0, 0.0)
	_travel_hero_spr.position = start_pos
	_travel_hero_spr.z_index = 18
	var anim_name := "flight_dash_n" if arriving_in_z2 else "flight_dash_s"
	if _travel_hero_spr.sprite_frames != null and _travel_hero_spr.sprite_frames.has_animation(anim_name):
		_travel_hero_spr.play(anim_name)
	_y_sort_root.add_child(_travel_hero_spr)

	_portal_ripple_active = true
	_portal_ripple_t = 0.0

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_travel_hero_spr, "modulate", Color.WHITE, duration * 0.30)
	tw.tween_property(_travel_hero_spr, "scale", Vector2(0.72, 0.72), duration * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_travel_hero_spr, "position", end_pos, duration * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(_travel_hero_spr, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(clear_travel_hero)


func clear_travel_hero() -> void:
	_portal_ripple_active = false
	if is_instance_valid(_travel_hero_spr):
		_travel_hero_spr.queue_free()
	_travel_hero_spr = null


func get_zoom_value() -> float:
	return _target_zoom


func set_zoom_around_point(new_zoom: float, local_pos: Vector2, vp_size: Vector2) -> void:
	var clamped := clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	var before_world := screen_to_world(local_pos, vp_size)
	_target_zoom = clamped
	camera.zoom = Vector2(clamped, clamped)
	var after_world := screen_to_world(local_pos, vp_size)
	camera.position += (before_world - after_world)
	_clamp_camera()


func pan_by_screen_delta(screen_delta: Vector2) -> void:
	camera.position -= screen_delta / maxf(camera.zoom.x, 0.1)
	_clamp_camera()


func focus_cell(cell: Vector2i) -> void:
	if MetaManager.is_valid_tile(cell):
		camera.position = Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 0.5) * TILE_SIZE)
		_clamp_camera()


func _clamp_camera() -> void:
	camera.position.x = clampf(camera.position.x, -40.0, WORLD_W + 40.0)
	camera.position.y = clampf(camera.position.y, -80.0, WORLD_H + 80.0)


func screen_to_world(local_pos: Vector2, vp_size: Vector2) -> Vector2:
	return camera.position + (local_pos - vp_size * 0.5) / maxf(camera.zoom.x, 0.1)


func screen_to_tile(local_pos: Vector2, vp_size: Vector2) -> Vector2i:
	var wpos := screen_to_world(local_pos, vp_size)
	return Vector2i(floori(wpos.x / TILE_SIZE), floori(wpos.y / TILE_SIZE))


func set_selection_state(sel: Vector2i, twins: Array[Vector2i]) -> void:
	selected_cell = sel
	twin_cells = twins.duplicate()
	queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func set_drag_state(active: bool, src_cell: Vector2i, hover_cell: Vector2i) -> void:
	drag_active = active
	drag_source_cell = src_cell
	drag_hover_cell = hover_cell
	drag_tex = null
	if active and MetaManager.is_valid_tile(src_cell):
		var data := MetaManager.get_tile(src_cell)
		if not data.is_empty():
			var btype := str(data.get("type", "forge"))
			var tier := clampi(int(data.get("tier", 1)), 1, MetaManager.MAX_BUILDING_TIER)
			drag_tex = load_building_tex("%s_t%d.png" % [btype, tier])
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func rebuild_town() -> void:
	_reload_zone_anim_frames()
	for k in _building_nodes.keys():
		var n: Node = _building_nodes[k]
		if is_instance_valid(n):
			n.queue_free()
	_building_nodes.clear()

	for p in _prop_nodes:
		if is_instance_valid(p):
			p.queue_free()
	_prop_nodes.clear()
	_sway_trees.clear()
	_fountain_spr = null

	var ground_sig := _compute_ground_signature()
	if _ground_tex == null or ground_sig != _last_ground_sig:
		_last_ground_sig = ground_sig
		_bake_ground_texture()
	_rebuild_scenery()

	for key in MetaManager.town_buildings.keys():
		var cell := MetaManager.parse_tile_key(str(key))
		if not MetaManager.is_valid_tile(cell):
			continue
		var data := MetaManager.get_tile(cell)
		if data.is_empty():
			continue
		var btype := str(data.get("type", "forge"))
		var tier := clampi(int(data.get("tier", 1)), 1, MetaManager.MAX_BUILDING_TIER)
		var tex := load_building_tex("%s_t%d.png" % [btype, tier])

		var holder := Node2D.new()
		holder.position = Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 1.0) * TILE_SIZE)
		_y_sort_root.add_child(holder)

		if tex != null:
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.offset = Vector2(-float(tex.get_width()) * 0.5, -float(tex.get_height()) + 6.0)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			holder.add_child(spr)

		var badge := Label.new()
		badge.text = "T%d" % tier
		badge.position = Vector2(14.0, -14.0)
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		badge.add_theme_font_override("font", UITheme.get_pixel_bold_font())
		badge.add_theme_font_size_override("font_size", 8)
		badge.add_theme_color_override("font_color", TIER_COLORS[tier])
		badge.add_theme_color_override("font_outline_color", Color("#08060A"))
		badge.add_theme_constant_override("outline_size", 3)
		holder.add_child(badge)

		_building_nodes[str(key)] = holder

	_sync_villagers()
	queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func _compute_ground_signature() -> String:
	var bkeys: Array = MetaManager.town_buildings.keys()
	bkeys.sort()
	return "%s|%d|%d|%s" % [MetaManager.active_zone_id, MetaManager.get_unlocked_tile_count(), MetaManager.unlocked_zones.size(), ",".join(bkeys)]


func _spatial_hash(sx: int, sy: int, salt: int = 0) -> int:
	return (((sx + 100) * 73856093) ^ ((sy + 100) * 19349663) ^ (salt * 83492791)) & 0x7FFFFFFF


func _is_brook_subtile(sx: int, sy: int) -> bool:
	if MetaManager != null and MetaManager.active_zone_id == "zone_2":
		# Auto-yield river canals if player built on a tile
		var t_cell := Vector2i(floori(float(sx) / 2.0), floori(float(sy) / 2.0))
		if MetaManager.is_valid_tile(t_cell) and not MetaManager.get_tile(t_cell).is_empty():
			return false
		# Lush Shanshui Jiangnan Lotus Canals framing the visible courtyard (like z2_town_shanshui_raw.jpg!)
		if sx >= 8 and sx <= 31 and (sy == 12 or sy == 13 or sy == 26 or sy == 27):
			return true
		if sy >= 12 and sy <= 27 and (sx == 8 or sx == 9 or sx == 30 or sx == 31):
			return true
		# Outer cloister garden canal ring
		var wob_n := 0 if (sx >= 17 and sx <= 22) else int(round(sin(float(sx) * 0.28) * 0.7))
		if sx >= 4 and sx <= 36 and (sy == 4 + wob_n or sy == 5 + wob_n):
			return true
		if sx >= 4 and sx <= 36 and (sy == 34 - wob_n or sy == 35 - wob_n):
			return true
		var wob_ew := 0 if (sy >= 17 and sy <= 22) else int(round(sin(float(sy) * 0.28) * 0.7))
		if sy >= 4 and sy <= 35 and (sx == 4 + wob_ew or sx == 5 + wob_ew or sx == 34 - wob_ew or sx == 35 - wob_ew):
			return true
	# Gentle E-W brook along southern meadow edge (sy 41..42) and N-S brook along eastern edge (sx 41..42)
	var wob_s := 0
	if sx < 17 or sx > 22:
		wob_s = int(round(sin(float(sx) * 0.35) * 0.7))
	if sx <= 42 + wob_s and (sy == 41 + wob_s or sy == 42 + wob_s):
		return true
	var wob_e := 0
	if sy < 17 or sy > 22:
		wob_e = int(round(sin(float(sy) * 0.35) * 0.7))
	if sy <= 42 and (sx == 41 + wob_e or sx == 42 + wob_e):
		return true
	return false


func _build_road_network() -> void:
	_road_cells.clear()
	var trunk_pts: Array[Vector2i] = []

	# 1. King's Road: Northern Waygate down through Plaza across Southern Bridge
	for sy in range(-1, 45):
		for sx in [19, 20]:
			var pt := Vector2i(sx, sy)
			_road_cells[pt] = true
			if sy >= 2 and sy <= 40:
				trunk_pts.append(pt)

	# 2. Market Street: Western Valley across Plaza and Eastern Bridge
	for sx in range(-4, 45):
		for sy in [19, 20]:
			var pt := Vector2i(sx, sy)
			_road_cells[pt] = true
			if sx >= 2 and sx <= 40:
				trunk_pts.append(pt)

	# 3. Courtyard Ring Lane around central 10x10 town (subtiles 10..29)
	for sy in range(10, 30):
		for sx in [10, 29]:
			var pt := Vector2i(sx, sy)
			_road_cells[pt] = true
			trunk_pts.append(pt)
	for sx in range(10, 30):
		for sy in [10, 29]:
			var pt := Vector2i(sx, sy)
			_road_cells[pt] = true
			trunk_pts.append(pt)

	# 4. Dynamic building connector footpaths from every building doorway to nearest street
	for key in MetaManager.town_buildings.keys():
		var cell := MetaManager.parse_tile_key(str(key))
		if not MetaManager.is_valid_tile(cell):
			continue
		var door_l := Vector2i(cell.x * 2, cell.y * 2 + 1)
		var door_r := Vector2i(cell.x * 2 + 1, cell.y * 2 + 1)
		_road_cells[door_l] = true
		_road_cells[door_r] = true

		# Pick nearest trunk point from south doorstep
		var best_target := Vector2i(19, 19)
		var best_dist := 9999
		for tp in trunk_pts:
			var d := absi(tp.x - door_l.x) + absi(tp.y - door_l.y)
			if d < best_dist:
				best_dist = d
				best_target = tp

		if best_dist > 0 and best_dist <= 10:
			var cur := door_l
			var steps := 0
			while cur != best_target and steps < 10:
				steps += 1
				if absi(best_target.y - cur.y) >= absi(best_target.x - cur.x) and cur.y != best_target.y:
					cur.y += 1 if best_target.y > cur.y else -1
				elif cur.x != best_target.x:
					cur.x += 1 if best_target.x > cur.x else -1
				if _is_brook_subtile(cur.x, cur.y):
					break
				_road_cells[cur] = true
				if _road_cells.has(cur) and steps > 1 and trunk_pts.has(cur):
					break


func _bake_ground_texture() -> void:
	var canvas_px := TOTAL_SUBTILES * SUB_TILE
	var ground_img := Image.create(canvas_px, canvas_px, false, Image.FORMAT_RGBA8)

	var grass_imgs: Array[Image] = []
	for i in range(6):
		var gi := _load_env_img("grass_%d.png" % i)
		if gi != null:
			grass_imgs.append(gi)

	var forest_imgs: Array[Image] = []
	for i in range(3):
		var fi := _load_env_img("forest_floor_%d.png" % i)
		if fi != null:
			forest_imgs.append(fi)

	_water_subtiles.clear()
	_build_road_network()
	var water0 := _load_env_img("water_0.png")

	# 1. Fill grass / forest floor / brook base
	for sy in range(-MARGIN_SUBTILES, GRID_ROWS * 2 + MARGIN_SUBTILES):
		for sx in range(-MARGIN_SUBTILES, GRID_COLS * 2 + MARGIN_SUBTILES):
			var dst_pos := Vector2i((sx + MARGIN_SUBTILES) * SUB_TILE, (sy + MARGIN_SUBTILES) * SUB_TILE)
			var t_cell := Vector2i(floori(float(sx) / 2.0), floori(float(sy) / 2.0))
			var is_unlocked := MetaManager.is_valid_tile(t_cell) and MetaManager.is_tile_unlocked(t_cell)
			var h := _spatial_hash(sx, sy, 13)

			var tile_img: Image = null
			if _is_brook_subtile(sx, sy) and water0 != null:
				tile_img = water0
				_water_subtiles.append(Vector2i(sx, sy))
			elif is_unlocked and not grass_imgs.is_empty():
				# Weighted grass mix: plain meadow more frequent than flower tiles
				var roll := h % 12
				var g_idx := 0
				if roll <= 4:
					g_idx = 0
				elif roll <= 6:
					g_idx = 1
				elif roll == 7:
					g_idx = 2
				elif roll == 8:
					g_idx = 3
				elif roll == 9:
					g_idx = 4
				else:
					g_idx = 5
				tile_img = grass_imgs[g_idx % grass_imgs.size()]
			elif not forest_imgs.is_empty():
				tile_img = forest_imgs[h % forest_imgs.size()]

			if tile_img != null:
				ground_img.blit_rect(tile_img, Rect2i(0, 0, SUB_TILE, SUB_TILE), dst_pos)

	# 2. Blend 4-bit autotiled cobblestones
	var cobble_sheet := _load_env_img("road_cobble_sheet.png")
	if cobble_sheet != null:
		for key_v in _road_cells.keys():
			var sc: Vector2i = key_v
			if sc.x < -MARGIN_SUBTILES or sc.x >= GRID_COLS * 2 + MARGIN_SUBTILES or sc.y < -MARGIN_SUBTILES or sc.y >= GRID_ROWS * 2 + MARGIN_SUBTILES:
				continue
			if _is_brook_subtile(sc.x, sc.y):
				continue
			var mask := 0
			if _road_cells.has(Vector2i(sc.x, sc.y - 1)):
				mask |= 1
			if _road_cells.has(Vector2i(sc.x + 1, sc.y)):
				mask |= 2
			if _road_cells.has(Vector2i(sc.x, sc.y + 1)):
				mask |= 4
			if _road_cells.has(Vector2i(sc.x - 1, sc.y)):
				mask |= 8
			var src_rect := Rect2i((mask % 4) * SUB_TILE, (mask / 4) * SUB_TILE, SUB_TILE, SUB_TILE)
			var dst := Vector2i((sc.x + MARGIN_SUBTILES) * SUB_TILE, (sc.y + MARGIN_SUBTILES) * SUB_TILE)
			ground_img.blend_rect(cobble_sheet, src_rect, dst)

	# 3. Central sun-compass plaza centered at (10 * 64, 10 * 64)
	var plaza_img := _load_env_img("plaza_center.png")
	if plaza_img != null:
		var plaza_world := Vector2i(int(10.0 * TILE_SIZE) - 64, int(10.0 * TILE_SIZE) - 64)
		var plaza_dst := plaza_world + Vector2i(MARGIN_SUBTILES * SUB_TILE, MARGIN_SUBTILES * SUB_TILE)
		ground_img.blend_rect(plaza_img, Rect2i(0, 0, plaza_img.get_width(), plaza_img.get_height()), plaza_dst)

	# 4. Bridges spanning Southern & Eastern Brook (+ Yunshui Cloister Shan-Shui Arched Moon Bridges!)
	# Exclude bridge subtiles from animated water redraw so bridges span cleanly OVER the water!
	var bridge_subtiles: Dictionary = {}
	var b_ns := _load_env_img("bridge_ns.png")
	if b_ns != null:
		var ns_ys: Array[int] = [41]
		if MetaManager != null and MetaManager.active_zone_id == "zone_2":
			ns_ys.append_array([4, 12, 26, 34])
		for bridge_sy in ns_ys:
			var zdst := Vector2i(19 * SUB_TILE, bridge_sy * SUB_TILE) + Vector2i(MARGIN_SUBTILES * SUB_TILE, MARGIN_SUBTILES * SUB_TILE)
			ground_img.blend_rect(b_ns, Rect2i(0, 0, 64, 64), zdst)
			for dy in range(2):
				for dx in range(2):
					bridge_subtiles[Vector2i(19 + dx, bridge_sy + dy)] = true
	var b_ew := _load_env_img("bridge_ew.png")
	if b_ew != null:
		var ew_xs: Array[int] = [41]
		if MetaManager != null and MetaManager.active_zone_id == "zone_2":
			ew_xs.append_array([4, 8, 30, 34])
		for bridge_sx in ew_xs:
			var zdst2 := Vector2i(bridge_sx * SUB_TILE, 19 * SUB_TILE) + Vector2i(MARGIN_SUBTILES * SUB_TILE, MARGIN_SUBTILES * SUB_TILE)
			ground_img.blend_rect(b_ew, Rect2i(0, 0, 64, 64), zdst2)
			for dy in range(2):
				for dx in range(2):
					bridge_subtiles[Vector2i(bridge_sx + dx, 19 + dy)] = true
	if not bridge_subtiles.is_empty():
		var filtered_water: Array[Vector2i] = []
		for ws in _water_subtiles:
			if not bridge_subtiles.has(ws):
				filtered_water.append(ws)
		_water_subtiles = filtered_water

	# 5. Cobblestone yard pads beneath placed buildings
	var yard_img := _load_env_img("yard_pad.png")
	if yard_img != null:
		for key in MetaManager.town_buildings.keys():
			var cell := MetaManager.parse_tile_key(str(key))
			if MetaManager.is_valid_tile(cell):
				var y_dst := Vector2i(int(cell.x * TILE_SIZE), int(cell.y * TILE_SIZE)) + Vector2i(MARGIN_SUBTILES * SUB_TILE, MARGIN_SUBTILES * SUB_TILE)
				ground_img.blend_rect(yard_img, Rect2i(0, 0, 64, 64), y_dst)

	if _ground_tex == null:
		_ground_tex = ImageTexture.create_from_image(ground_img)
	else:
		_ground_tex.set_image(ground_img)


func _has_building_at_world(wpos: Vector2) -> bool:
	var cell := Vector2i(floori(wpos.x / TILE_SIZE), floori(wpos.y / TILE_SIZE))
	return MetaManager.is_valid_tile(cell) and not MetaManager.get_tile(cell).is_empty()


func _spawn_prop(tex_name: String, bottom_center: Vector2, is_sway_tree: bool = false, auto_yield: bool = true) -> Sprite2D:
	if auto_yield and _has_building_at_world(bottom_center):
		return null
	var tex := load_env_tex(tex_name)
	if tex == null:
		return null
	var holder := Node2D.new()
	holder.position = bottom_center
	_y_sort_root.add_child(holder)

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.offset = Vector2(-float(tex.get_width()) * 0.5, -float(tex.get_height()))
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(spr)

	_prop_nodes.append(holder)
	if is_sway_tree:
		_sway_trees.append({"node": spr, "phase": float(_spatial_hash(int(bottom_center.x), int(bottom_center.y), 7) % 100) * 0.06})
	return spr


func _get_unlocked_bounds() -> Vector2i:
	# Returns (min_tile, max_tile) inclusive for current floor ring
	var bw := MetaManager.best_wave
	if bw >= 10:
		return Vector2i(0, 19)
	if bw >= 6:
		return Vector2i(1, 18)
	if bw >= 3:
		return Vector2i(3, 16)
	return Vector2i(5, 14)


func _rebuild_scenery() -> void:
	_lamp_positions.clear()
	_plaza_lamp_tops.clear()

	# 1. Town Square Centerpiece Fountain (auto-yields if any of center 4 plaza tiles holds a building)
	var plaza_occupied := (
		not MetaManager.get_tile(Vector2i(9, 9)).is_empty()
		or not MetaManager.get_tile(Vector2i(10, 9)).is_empty()
		or not MetaManager.get_tile(Vector2i(9, 10)).is_empty()
		or not MetaManager.get_tile(Vector2i(10, 10)).is_empty()
	)
	if not plaza_occupied:
		_fountain_spr = _spawn_prop("fountain_0.png", Vector2(10.0 * TILE_SIZE, 10.0 * TILE_SIZE + 14.0), false, false)

	# 2. Streetlamps around Plaza + along King's Road & Market Street
	var plaza_lamp_coords: Array[Vector2] = [
		Vector2(578.0, 594.0),
		Vector2(702.0, 594.0),
		Vector2(578.0, 696.0),
		Vector2(702.0, 696.0),
	]
	for lp in plaza_lamp_coords:
		if _spawn_prop("lamp_post.png", lp) != null:
			_lamp_positions.append(lp + Vector2(3.0, -30.0))
			_plaza_lamp_tops.append(lp + Vector2(3.0, -32.0))

	var avenue_lamps: Array[Vector2] = [
		Vector2(598.0, 340.0),
		Vector2(682.0, 340.0),
		Vector2(598.0, 956.0),
		Vector2(682.0, 956.0),
		Vector2(342.0, 600.0),
		Vector2(940.0, 600.0),
		Vector2(598.0, 140.0),
		Vector2(682.0, 140.0),
	]
	for lp in avenue_lamps:
		if _spawn_prop("lamp_post.png", lp) != null:
			_lamp_positions.append(lp + Vector2(3.0, -30.0))

	# 3. Curated Town Furniture & Props around Central Plaza & Courtyard (auto-yield on build)
	var furniture: Array[Array] = [
		["signpost.png", Vector2(560.0, 622.0)],
		["bench.png", Vector2(526.0, 622.0)],
		["bench.png", Vector2(754.0, 622.0)],
		["cart_hay.png", Vector2(768.0, 686.0)],
		["crates_barrels.png", Vector2(512.0, 688.0)],
		["bush_flowers.png", Vector2(552.0, 588.0)],
		["bush_flowers.png", Vector2(728.0, 588.0)],
		["bush_flowers.png", Vector2(552.0, 712.0)],
		["bush_flowers.png", Vector2(728.0, 712.0)],
		["bush_flowers.png", Vector2(308.0, 342.0)],
		["bush_flowers.png", Vector2(972.0, 342.0)],
		["crates_barrels.png", Vector2(686.0, 962.0)],
		["rock_moss.png", Vector2(468.0, 1180.0)],
		["rock_moss.png", Vector2(812.0, 1170.0)],
	]
	for item in furniture:
		_spawn_prop(str(item[0]), item[1] as Vector2)

	# 4. Dynamic Frontier Fences framing unlocked town bounds (leaving King's Road & Market Street gates clear!)
	var bounds := _get_unlocked_bounds()
	var b_min: int = bounds.x
	var b_max: int = bounds.y
	if b_max < GRID_COLS - 1:
		var top_y := float(b_min) * TILE_SIZE + 8.0
		var bot_y := float(b_max + 1) * TILE_SIZE - 4.0
		var left_x := float(b_min) * TILE_SIZE + 8.0
		var right_x := float(b_max + 1) * TILE_SIZE - 8.0
		for t in range(b_min, b_max + 1):
			if t != 9 and t != 10:
				_spawn_prop("fence_h.png", Vector2((t + 0.25) * TILE_SIZE, top_y))
				_spawn_prop("fence_h.png", Vector2((t + 0.75) * TILE_SIZE, top_y))
				_spawn_prop("fence_h.png", Vector2((t + 0.25) * TILE_SIZE, bot_y))
				_spawn_prop("fence_h.png", Vector2((t + 0.75) * TILE_SIZE, bot_y))
				_spawn_prop("fence_v.png", Vector2(left_x, (t + 0.5) * TILE_SIZE))
				_spawn_prop("fence_v.png", Vector2(right_x, (t + 0.5) * TILE_SIZE))

	# 5. Scattered Sunny Pocket Trees inside outer unlocked meadow (never on buildings/roads/plaza)
	var meadow_pockets: Array[Array] = [
		["tree_blossom.png", Vector2(352.0, 412.0)],
		["tree_oak.png", Vector2(932.0, 412.0)],
		["tree_oak.png", Vector2(352.0, 916.0)],
		["tree_blossom.png", Vector2(932.0, 916.0)],
		["tree_blossom.png", Vector2(418.0, 740.0)],
		["tree_oak.png", Vector2(868.0, 540.0)],
	]
	if MetaManager != null and MetaManager.active_zone_id == "zone_2":
		meadow_pockets.append_array([
			["tree_oak.png", Vector2(246.0, 240.0)],
			["tree_pine.png", Vector2(1038.0, 240.0)],
			["rock_moss.png", Vector2(238.0, 1020.0)],
			["tree_blossom.png", Vector2(1042.0, 1020.0)],
			["tree_pine.png", Vector2(544.0, 246.0)],
			["tree_pine.png", Vector2(736.0, 246.0)],
		])
	for mp in meadow_pockets:
		var pos := mp[1] as Vector2
		var st := Vector2i(floori(pos.x / SUB_TILE), floori(pos.y / SUB_TILE))
		if not _road_cells.has(st) and not _is_brook_subtile(st.x, st.y):
			_spawn_prop(str(mp[0]), pos, true)

	# 6. Lush Wildwood Trees & Rocks on Locked Frontier Rings & Outer Valley Margin
	for ty in range(-3, GRID_ROWS + 3):
		for tx in range(-3, GRID_COLS + 3):
			# Skip King's Road & Market Street corridors and brook
			if tx == 9 or tx == 10 or ty == 9 or ty == 10:
				continue
			if ty == 20 or ty == 21 or tx == 20 or tx == 21:
				continue
			var tile := Vector2i(tx, ty)
			if MetaManager.is_valid_tile(tile) and MetaManager.is_tile_unlocked(tile):
				continue
			var h := _spatial_hash(tx, ty, 91)
			if (h % 10) >= 4:
				continue
			var pos := Vector2(
				(float(tx) + 0.5) * TILE_SIZE + float((h % 17) - 8),
				(float(ty) + 0.85) * TILE_SIZE + float(((h / 17) % 13) - 6)
			)
			var pick := (h / 29) % 10
			if pick <= 3:
				_spawn_prop("tree_pine.png", pos, true, false)
			elif pick <= 6:
				_spawn_prop("tree_oak.png", pos, true, false)
			elif pick == 7:
				_spawn_prop("tree_blossom.png", pos, true, false)
			elif pick == 8:
				_spawn_prop("bush_green.png", pos, false, false)
			else:
				_spawn_prop("rock_moss.png", pos, false, false)

	# 7. Grand Interactive Physical Zone Crossing Waygate Archway (immediately visible on avenue!)
	_portal_world_pos = get_zone_portal_world_pos()
	var wg_name := "waygate_active.png" if is_zone_portal_open() else "waygate_dormant.png"
	_portal_spr = _spawn_prop(wg_name, _portal_world_pos, false, false)
	# Frame the physical crossing archway with twin lanterns & blossoming trees
	_spawn_prop("lamp_post.png", _portal_world_pos + Vector2(-72.0, -4.0), false, true)
	_spawn_prop("lamp_post.png", _portal_world_pos + Vector2(72.0, -4.0), false, true)
	_spawn_prop("tree_blossom.png", _portal_world_pos + Vector2(-98.0, -14.0), true, true)
	_spawn_prop("tree_pine.png", _portal_world_pos + Vector2(98.0, -14.0), true, true)
	_lamp_positions.append(_portal_world_pos + Vector2(-70.0, -34.0))
	_lamp_positions.append(_portal_world_pos + Vector2(70.0, -34.0))

	# 8. Shanshui Lotus Blossoms & Swimming Koi Fish in Zone 2 lotus canals!
	_koi_fish.clear()
	_lotus_blooms.clear()
	if MetaManager != null and MetaManager.active_zone_id == "zone_2":
		var canal_anchors: Array[Vector2] = [
			Vector2(470.0, 416.0),
			Vector2(810.0, 416.0),
			Vector2(470.0, 864.0),
			Vector2(810.0, 864.0),
			Vector2(288.0, 520.0),
			Vector2(992.0, 520.0),
			Vector2(288.0, 760.0),
			Vector2(992.0, 760.0),
		]
		for i in range(canal_anchors.size()):
			var ca := canal_anchors[i]
			_koi_fish.append({
				"center": ca,
				"rx": 24.0 if i < 4 else 14.0,
				"ry": 12.0 if i < 4 else 22.0,
				"angle": float(i) * 1.1,
				"speed": 0.65 + float(i % 3) * 0.22,
				"col": Color(0.96, 0.34, 0.24) if i % 2 == 0 else Color(1.0, 0.80, 0.28),
			})
			_lotus_blooms.append({
				"pos": ca + Vector2(18.0 if i % 2 == 0 else -18.0, -6.0),
				"phase": float(i) * 0.9,
			})


func play_bounce(cell: Vector2i, peak_scale: float = 1.20) -> void:
	var key := MetaManager.tile_key(cell)
	if not _building_nodes.has(key):
		return
	var node: Node2D = _building_nodes[key]
	if not is_instance_valid(node):
		return
	node.scale = Vector2(peak_scale, peak_scale)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync_villagers() -> void:
	var b_count := MetaManager.get_town_building_count()
	var liveliness := MetaManager.get_town_liveliness_score()
	var desired := clampi(4 + b_count + liveliness / 5, 4, 22)

	while _villagers.size() > desired:
		var last: _TownVillager = _villagers.pop_back()
		if is_instance_valid(last):
			last.queue_free()

	var anchors := _get_villager_waypoints()
	while _villagers.size() < desired and not anchors.is_empty():
		var pick: Dictionary = anchors[_rng.randi() % anchors.size()]
		var v := _TownVillager.new()
		v.btype = str(pick["type"])
		v.cloak_color = VILLAGER_COLORS.get(v.btype, Color(0.85, 0.65, 0.38))
		v.sprite_sheet = _villager_sheet
		v.role_row = _trade_row_for_villager(v.btype)
		v.position = (pick["pos"] as Vector2) + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-8.0, 8.0))
		v.anchors_ref = anchors
		v.pick_next_target(_rng)
		_y_sort_root.add_child(v)
		_villagers.append(v)

	for v in _villagers:
		v.anchors_ref = anchors
		v.sprite_sheet = _villager_sheet
		v.role_row = _trade_row_for_villager(v.btype)


func _trade_row_for_villager(btype: String) -> int:
	match btype:
		"forge", "reef_mason":
			return 0
		"bakery", "kelp_bakery":
			return 1
		"church", "tide_shrine":
			return 2
		"tavern", "diver_tavern":
			return 3
		"apothecary", "pearl_alchemist":
			return 4
		"market", "dredger_market":
			return 5
	return 0


func _get_villager_waypoints() -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	for key in MetaManager.town_buildings.keys():
		var cell := MetaManager.parse_tile_key(str(key))
		var data := MetaManager.get_tile(cell)
		if data.is_empty():
			continue
		pts.append({
			"type": str(data.get("type", "forge")),
			"pos": Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 1.0) * TILE_SIZE + 4.0),
		})
	# Promenade waypoints along Plaza, King's Road & Market Street so town feels alive immediately
	var street_pts: Array[Vector2] = [
		Vector2(640.0, 686.0),
		Vector2(592.0, 640.0),
		Vector2(688.0, 640.0),
		Vector2(640.0, 560.0),
		Vector2(640.0, 460.0),
		Vector2(640.0, 820.0),
		Vector2(470.0, 640.0),
		Vector2(810.0, 640.0),
		Vector2(340.0, 640.0),
		Vector2(940.0, 640.0),
		Vector2(640.0, 340.0),
		Vector2(640.0, 940.0),
	]
	var trade_ids := MetaManager.get_valid_building_ids(MetaManager.active_zone_id) if MetaManager != null else MetaManager.VALID_BUILDING_IDS
	for i in range(street_pts.size()):
		pts.append({
			"type": trade_ids[i % trade_ids.size()],
			"pos": street_pts[i],
		})
	return pts


func _draw() -> void:
	# 1. Single cached texture draw call for seamless meadow, forest floor, roads, plaza, bridges & yard pads
	if _ground_tex != null:
		draw_texture(_ground_tex, GROUND_ORIGIN)
	else:
		draw_rect(Rect2(-320.0, -320.0, 1920.0, 1920.0), Color(0.34, 0.57, 0.28))

	# 2. Animated water shimmer frames on brook subtiles + Zone 2 swimming Koi & Pink Lotuses!
	if _water_frames.size() >= 3 and not _water_subtiles.is_empty():
		var wf_idx := int(floor(_anim_time * 3.0)) % _water_frames.size()
		var wf_tex: Texture2D = _water_frames[wf_idx]
		for sc in _water_subtiles:
			draw_texture(wf_tex, Vector2(float(sc.x) * SUB_TILE, float(sc.y) * SUB_TILE))

	# Swimming Koi Fish & floating pink lotus blossoms in Zone 2 canals
	for kf in _koi_fish:
		var kc := kf["center"] as Vector2
		var ang := float(kf["angle"])
		var kp := kc + Vector2(cos(ang) * float(kf["rx"]), sin(ang) * float(kf["ry"]))
		var dir := Vector2(-sin(ang) * float(kf["rx"]), cos(ang) * float(kf["ry"])).normalized()
		var kcol: Color = kf["col"]
		draw_circle(kp, 3.2, kcol)
		draw_circle(kp - dir * 3.5, 2.2, Color.WHITE)
		draw_circle(kp - dir * 6.0, 1.8, kcol)
	for lb in _lotus_blooms:
		var lp := lb["pos"] as Vector2
		var bob := sin(_anim_time * 2.2 + float(lb["phase"])) * 1.0
		draw_circle(lp + Vector2(0.0, bob), 6.5, Color(0.28, 0.62, 0.34, 0.92))
		draw_circle(lp + Vector2(0.0, bob - 1.0), 3.4, Color(1.0, 0.64, 0.78, 0.95))
		draw_circle(lp + Vector2(0.0, bob - 1.0), 1.4, Color(1.0, 0.92, 0.56, 0.98))

	# 3. Drifting translucent cloud shadows across valley
	for cs in _cloud_shadows:
		var cp := cs["pos"] as Vector2
		var rx := float(cs["rx"])
		var ry := float(cs["ry"])
		draw_set_transform(cp, 0.0, Vector2(1.0, ry / maxf(rx, 1.0)))
		draw_circle(Vector2.ZERO, rx, Color(0.05, 0.07, 0.14, 0.045))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Warm pulsing golden lantern glow pools (lamps + placed buildings)
	for lp in _lamp_positions:
		var pulse := 1.0 + 0.06 * sin(_anim_time * 2.8 + lp.x * 0.03)
		draw_circle(lp, 34.0 * pulse, Color(1.0, 0.78, 0.34, 0.08))
		draw_circle(lp, 16.0 * pulse, Color(1.0, 0.88, 0.52, 0.10))

	for key in MetaManager.town_buildings.keys():
		var cell := MetaManager.parse_tile_key(str(key))
		var data := MetaManager.get_tile(cell)
		if data.is_empty():
			continue
		var tier := clampi(int(data.get("tier", 1)), 1, MetaManager.MAX_BUILDING_TIER)
		var btype := str(data.get("type", "forge"))
		var center := Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 0.78) * TILE_SIZE)
		var glow_col: Color = VILLAGER_COLORS.get(btype, Color(1.0, 0.76, 0.34))
		var pulse := 1.0 + 0.05 * sin(_anim_time * 2.4 + float(cell.x + cell.y))
		var rad := (28.0 + float(tier) * 9.0) * pulse
		draw_circle(center, rad, Color(glow_col.r, glow_col.g, glow_col.b, 0.055))
		draw_circle(center, rad * 0.58, Color(1.0, 0.82, 0.42, 0.06))

	# 5. Physical Zone Crossing Waygate Portal Aura & Expanding Travel Ripples
	var wg_center := _portal_world_pos + Vector2(0.0, -46.0)
	if is_zone_portal_open():
		var wp := 0.85 + 0.15 * sin(_anim_time * 3.8)
		draw_circle(wg_center, 52.0 * wp, Color(0.26, 0.90, 1.0, 0.14))
		draw_arc(wg_center, 38.0, _anim_time * 1.5, _anim_time * 1.5 + PI * 1.35, 24, Color(0.45, 0.96, 1.0, 0.78), 2.4)
		draw_arc(wg_center, 31.0, -_anim_time * 1.9, -_anim_time * 1.9 + PI * 1.15, 20, Color(1.0, 0.88, 0.42, 0.72), 1.8)
	if _portal_ripple_active:
		var r1 := fmod(_portal_ripple_t * 140.0, 96.0)
		var a1 := clampf(1.0 - r1 / 96.0, 0.0, 1.0)
		draw_arc(wg_center, 18.0 + r1, 0.0, TAU, 32, Color(0.55, 0.98, 1.0, a1 * 0.85), 3.0)
		draw_arc(wg_center, 10.0 + r1 * 0.65, 0.0, TAU, 24, Color(1.0, 0.90, 0.45, a1 * 0.75), 2.0)


static func _active_zone_root() -> String:
	var zone_id := MetaManager.active_zone_id if (MetaManager != null and MetaManager.active_zone_id != "") else "zone_1"
	return SANCTUARY_TEX_ROOT + zone_id + "/"


static func _zone_building_root() -> String:
	return _active_zone_root() + "buildings/"


static func _zone_env_root() -> String:
	return _active_zone_root() + "env/"


static func load_building_tex(filename: String) -> Texture2D:
	return _load_cached_tex(_zone_building_root() + filename, _tex_cache)


static func load_env_tex(filename: String) -> Texture2D:
	return _load_cached_tex(_zone_env_root() + filename, _env_tex_cache)


static func _load_env_img(filename: String) -> Image:
	var res_path := _zone_env_root() + filename
	if _env_img_cache.has(res_path):
		return _env_img_cache[res_path] as Image

	var img: Image = null
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var raw := Image.new()
		if raw.load(abs_path) == OK:
			img = raw
	if img == null and ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			img = (loaded as Texture2D).get_image()

	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		_env_img_cache[res_path] = img
	return img


static func _load_cached_tex(res_path: String, cache: Dictionary) -> Texture2D:
	if cache.has(res_path):
		return cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				tex = ImageTexture.create_from_image(img)

	if tex != null:
		cache[res_path] = tex
	return tex


class _TownOverlayDrawer extends Node2D:
	var world: Node2D = null

	func _draw() -> void:
		if world == null:
			return
		var anim_t: float = float(world.get("_anim_time"))
		var pulse := 0.7 + 0.3 * sin(anim_t * 5.0)

		# 1. Festive Pennant Bunting across Plaza lampposts once town liveliness >= 10
		if MetaManager.get_town_liveliness_score() >= 10:
			var tops: Array = world.get("_plaza_lamp_tops")
			if tops.size() >= 4:
				_draw_bunting(tops[0] as Vector2, tops[1] as Vector2, anim_t)
				_draw_bunting(tops[2] as Vector2, tops[3] as Vector2, anim_t + 1.2)

		# 2. Rising chimney smoke & shop sparkles
		var smokes: Array = world.get("_smoke_puffs")
		for sp_v in smokes:
			var sp: Dictionary = sp_v
			var t_frac := clampf(float(sp["life"]) / maxf(float(sp["max_life"]), 0.01), 0.0, 1.0)
			var col: Color = sp["col"]
			var a := col.a * (1.0 - t_frac)
			var sz := float(sp["size"]) * (1.0 + t_frac * 0.6)
			draw_circle(sp["pos"] as Vector2, sz, Color(col.r, col.g, col.b, a))

		# 3. Fluttering butterflies & sunlit fireflies
		var bfs: Array = world.get("_butterflies")
		for b_v in bfs:
			var b: Dictionary = b_v
			var ang := anim_t * float(b["speed"]) + float(b["phase"])
			var pos := (b["anchor"] as Vector2) + Vector2(cos(ang), sin(ang * 1.7) * 0.65) * float(b["radius"])
			var flap := 1.0 + 1.4 * absf(sin(anim_t * 14.0 + float(b["phase"])))
			var bcol: Color = b["col"]
			draw_rect(Rect2(pos.x - flap, pos.y - 1.0, flap, 2.0), bcol)
			draw_rect(Rect2(pos.x + 1.0, pos.y - 1.0, flap, 2.0), bcol)
			draw_rect(Rect2(pos.x, pos.y - 1.0, 1.0, 2.0), Color("#1D1820"))

		var motes: Array = world.get("_sun_motes")
		for m_v in motes:
			var m: Dictionary = m_v
			var ph := float(m["phase"])
			var mpos := (m["pos"] as Vector2) + Vector2(sin(anim_t * 0.8 + ph) * 8.0, cos(anim_t * 1.1 + ph) * 6.0)
			var ma := 0.25 + 0.35 * (0.5 + 0.5 * sin(anim_t * 2.6 + ph))
			draw_rect(Rect2(mpos.x, mpos.y, 2.0, 2.0), Color(1.0, 0.94, 0.56, ma))

		# 4. Gliding valley birds + ground shadows
		var birds: Array = world.get("_birds")
		for br_v in birds:
			var br: Dictionary = br_v
			var bp := br["pos"] as Vector2
			var wing := 2.0 + 2.0 * sin(anim_t * 8.5 + float(br["phase"]))
			# Soft ground shadow beneath bird
			draw_circle(bp + Vector2(18.0, 42.0), 4.0, Color(0.06, 0.08, 0.06, 0.16))
			draw_line(bp + Vector2(-5.0, -wing), bp, Color(0.95, 0.94, 0.90, 0.85), 1.5)
			draw_line(bp, bp + Vector2(5.0, -wing), Color(0.95, 0.94, 0.90, 0.85), 1.5)

		# 5. Physical Zone Portal In-World Floating Signpost Plaque (always readable on the map!)
		var wg_pos: Vector2 = world.call("get_zone_portal_world_pos")
		var wg_open: bool = bool(world.call("is_zone_portal_open"))
		var is_z2 := (MetaManager != null and MetaManager.active_zone_id == "zone_2")
		var plaque_txt := "TO IRONHAVEN" if is_z2 else ("TO YUNSHUI CLOISTER" if wg_open else "SEALED GATE • F10 + 3xT3")
		var plaque_sub := "TAP ARCH TO TRAVEL" if wg_open else "TAP GATE FOR STATUS"
		var bob_p := sin(anim_t * 2.8) * 2.5
		var py := (wg_pos.y - 138.0 if is_z2 else wg_pos.y + 18.0) + bob_p
		var pw := 168.0 if wg_open else 188.0
		var pr := Rect2(wg_pos.x - pw * 0.5, py - 17.0, pw, 34.0)
		draw_rect(pr, Color(0.08, 0.07, 0.11, 0.94))
		draw_rect(pr, Color(0.36, 0.92, 0.96, 0.94) if wg_open else Color(0.86, 0.68, 0.28, 0.85), false, 2.0)
		var pfont := UITheme.get_ui_bold_font()
		draw_string(pfont, Vector2(pr.position.x, py - 2.0), plaque_txt, HORIZONTAL_ALIGNMENT_CENTER, pw, 12, Color(0.68, 0.98, 1.0) if wg_open else Color(1.0, 0.86, 0.44))
		draw_string(pfont, Vector2(pr.position.x, py + 12.0), plaque_sub, HORIZONTAL_ALIGNMENT_CENTER, pw, 10, Color(0.90, 0.88, 0.94, 0.92))

		# 5b. Selected tile clean golden corner brackets (no full-map wireframe clutter)
		var sel_c: Vector2i = world.get("selected_cell")
		if MetaManager.is_valid_tile(sel_c):
			var sr := Rect2(sel_c.x * TILE_SIZE, sel_c.y * TILE_SIZE, TILE_SIZE, TILE_SIZE).grow(-1.0)
			draw_rect(sr, Color(1.0, 0.90, 0.38, 0.10))
			_draw_corner_brackets(sr, Color(1.0, 0.88, 0.32, 0.95), 12.0, 2.5)

		# 6. Twin merge targets
		var twins_arr: Array = world.get("twin_cells")
		for tc_v in twins_arr:
			var tc: Vector2i = tc_v
			if MetaManager.is_valid_tile(tc):
				var tr := Rect2(tc.x * TILE_SIZE, tc.y * TILE_SIZE, TILE_SIZE, TILE_SIZE).grow(-2.0)
				var mcheck := MetaManager.can_merge_tiles(sel_c, tc)
				var ok := bool(mcheck.get("ok", false))
				var col := Color(1.0, 0.86, 0.26, pulse) if ok else Color(0.98, 0.44, 0.24, pulse)
				draw_rect(tr, col, false, 3.0)

		# 7. Drag-and-drop subtle nearby 3-tile grid guides + snapping ghost
		var d_active: bool = bool(world.get("drag_active"))
		var hc: Vector2i = world.get("drag_hover_cell")
		if d_active and MetaManager.is_valid_tile(hc):
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var nc := hc + Vector2i(dx, dy)
					if MetaManager.is_valid_tile(nc) and nc != hc:
						var nr := Rect2(nc.x * TILE_SIZE, nc.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
						var gcol := Color(0.96, 0.96, 0.88, 0.24) if MetaManager.is_tile_unlocked(nc) else Color(0.86, 0.36, 0.34, 0.18)
						draw_rect(nr.grow(-1.0), gcol, false, 1.0)

			var d_src: Vector2i = world.get("drag_source_cell")
			var hr := Rect2(hc.x * TILE_SIZE, hc.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
			var valid_move := MetaManager.is_tile_unlocked(hc) and MetaManager.get_tile(hc).is_empty()
			var valid_merge := bool(MetaManager.can_merge_tiles(d_src, hc).get("ok", false))
			var ghost_col := Color(0.95, 0.32, 0.28, 0.85)
			if valid_merge:
				ghost_col = Color(1.0, 0.85, 0.24, 0.95)
			elif valid_move:
				ghost_col = Color(0.38, 0.95, 0.62, 0.90)

			draw_rect(hr, Color(ghost_col.r, ghost_col.g, ghost_col.b, 0.18))
			draw_rect(hr.grow(-1.0), ghost_col, false, 2.5)
			var d_tex: Texture2D = world.get("drag_tex") as Texture2D
			if d_tex != null:
				draw_texture(d_tex, hr.position, Color(1.0, 1.0, 1.0, 0.74))

	func _draw_corner_brackets(r: Rect2, col: Color, arm: float, width: float) -> void:
		var x0 := r.position.x
		var y0 := r.position.y
		var x1 := r.end.x
		var y1 := r.end.y
		# Top-Left
		draw_line(Vector2(x0, y0), Vector2(x0 + arm, y0), col, width)
		draw_line(Vector2(x0, y0), Vector2(x0, y0 + arm), col, width)
		# Top-Right
		draw_line(Vector2(x1 - arm, y0), Vector2(x1, y0), col, width)
		draw_line(Vector2(x1, y0), Vector2(x1, y0 + arm), col, width)
		# Bottom-Left
		draw_line(Vector2(x0, y1 - arm), Vector2(x0, y1), col, width)
		draw_line(Vector2(x0, y1), Vector2(x0 + arm, y1), col, width)
		# Bottom-Right
		draw_line(Vector2(x1 - arm, y1), Vector2(x1, y1), col, width)
		draw_line(Vector2(x1, y1 - arm), Vector2(x1, y1), col, width)

	func _draw_bunting(a: Vector2, b: Vector2, anim_t: float) -> void:
		draw_line(a, b, Color(0.24, 0.18, 0.16, 0.75), 1.0)
		var count := 9
		for i in range(1, count):
			var t := float(i) / float(count)
			var sag := sin(t * PI) * 8.0 + sin(anim_t * 2.5 + float(i)) * 1.0
			var p := a.lerp(b, t) + Vector2(0.0, sag)
			var tri := PackedVector2Array([
				p + Vector2(-3.5, 0.0),
				p + Vector2(3.5, 0.0),
				p + Vector2(0.0, 6.0),
			])
			var pcol := PENNANT_COLORS[i % PENNANT_COLORS.size()]
			draw_colored_polygon(tri, pcol)


class _TownVillager extends Node2D:
	var btype: String = "bakery"
	var cloak_color: Color = Color(0.85, 0.75, 0.55)
	var sprite_sheet: Texture2D = null
	var role_row: int = 0
	var target_pos: Vector2 = Vector2.ZERO
	var wait_timer: float = 0.0
	var walk_speed: float = 26.0
	var bob_phase: float = 0.0
	var facing_right: bool = true
	var emote_kind: int = -1 # -1 = none, 0 = coin, 1 = heart, 2 = note
	var anchors_ref: Array[Dictionary] = []

	func pick_next_target(rng: RandomNumberGenerator) -> void:
		if anchors_ref.is_empty():
			target_pos = position
			return
		var pick: Dictionary = anchors_ref[rng.randi() % anchors_ref.size()]
		target_pos = (pick["pos"] as Vector2) + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-8.0, 10.0))
		walk_speed = rng.randf_range(22.0, 36.0)
		facing_right = target_pos.x >= position.x

	func step(delta: float, rng: RandomNumberGenerator) -> void:
		if wait_timer > 0.0:
			wait_timer -= delta
			if wait_timer <= 0.0:
				emote_kind = -1
			queue_redraw()
			return
		var to_target := target_pos - position
		var dist := to_target.length()
		if dist < 3.0:
			wait_timer = rng.randf_range(1.1, 2.8)
			emote_kind = rng.randi() % 3 if rng.randf() < 0.35 else -1
			pick_next_target(rng)
			bob_phase = 0.0
			queue_redraw()
			return
		position += to_target.normalized() * minf(dist, walk_speed * delta)
		bob_phase += delta * 9.5
		queue_redraw()

	func _draw() -> void:
		if sprite_sheet != null and sprite_sheet.get_width() >= 128 and sprite_sheet.get_height() >= 192:
			var frame_col := 0 if wait_timer > 0.0 else (int(floor(bob_phase)) % 4)
			var row_idx := clampi(role_row, 0, 5)
			var src := Rect2(float(frame_col * 32), float(row_idx * 32), 32.0, 32.0)
			var dst_w := 24.0
			var dst_h := 24.0
			if not facing_right:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect_region(sprite_sheet, Rect2(-dst_w * 0.5, -dst_h + 2.0, dst_w, dst_h), src)
			if not facing_right:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var hop := absf(sin(bob_phase)) * 1.5
			draw_rect(Rect2(-4.0, -1.0, 8.0, 2.0), Color(0.05, 0.06, 0.04, 0.48))
			draw_rect(Rect2(-4.0, -11.0 - hop, 8.0, 11.0), Color("#1D1820"))
			draw_rect(Rect2(-3.0, -7.0 - hop, 6.0, 5.0), cloak_color)
			draw_rect(Rect2(-3.0, -10.0 - hop, 6.0, 3.0), Color("#F0C8A0"))

		# Occasional cozy pixel emote above head while resting
		if wait_timer > 0.25 and emote_kind >= 0:
			var ey := -27.0 - sin(wait_timer * 4.0) * 1.5
			if emote_kind == 0:
				draw_rect(Rect2(-2.0, ey, 4.0, 4.0), Color("#FFD84D"))
				draw_rect(Rect2(-1.0, ey + 1.0, 2.0, 2.0), Color("#FFF8C4"))
			elif emote_kind == 1:
				draw_rect(Rect2(-2.0, ey, 2.0, 2.0), Color("#FF5E84"))
				draw_rect(Rect2(1.0, ey, 2.0, 2.0), Color("#FF5E84"))
				draw_rect(Rect2(-1.0, ey + 1.0, 3.0, 2.0), Color("#FF5E84"))
				draw_rect(Rect2(0.0, ey + 3.0, 1.0, 1.0), Color("#FF5E84"))
			else:
				draw_rect(Rect2(-1.0, ey + 2.0, 2.0, 2.0), Color("#6CE4FF"))
				draw_rect(Rect2(1.0, ey - 1.0, 1.0, 4.0), Color("#6CE4FF"))
				draw_rect(Rect2(1.0, ey - 1.0, 3.0, 1.0), Color("#6CE4FF"))
