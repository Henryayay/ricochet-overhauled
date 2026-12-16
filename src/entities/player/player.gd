class_name Player
extends CharacterBody2D

signal wall_bounced(hit_pos: Vector2, normal: Vector2, charge_tier: int, was_recoil: bool)
signal brake_fired(origin: Vector2, aim_dir: Vector2, charge_tier: int, hero_id: String)
signal enemy_rammed(enemy: Node, charge_tier: int, killed: bool)
signal bullet_grazed(bullet_pos: Vector2)
signal launched(dir: Vector2, speed: float)

const SPRITE_LIBRARY_PATH := "res://src/resources/sprite_library.gd"
const HIT_FLASH_SHADER_PATH := "res://src/vfx/hit_flash.gdshader"
const PLAYER_OUTLINE_SHADER_PATH := "res://src/vfx/player_charge_outline.gdshader"
const RAIL_BOLT_SCRIPT := preload("res://src/entities/player/weapons/rivet_rail_bolt.gd")
const FLAK_PELLET_SCRIPT := preload("res://src/entities/player/weapons/kickback_flak_pellet.gd")
const SPARK_BOLT_SCRIPT := preload("res://src/entities/player/weapons/spark_bolt.gd")

const PLAYER_RADIUS := 12.0
const DRAG_THRESHOLD := 14.0
const MAX_DRAG_DIST := 110.0
const TAP_MAX_REAL_TIME := 0.22
const FOCUS_TIME_SCALE := 0.22
const FOCUS_RECHARGE_RATE := 1.0
const RAM_SPEED_THRESHOLD := 210.0
const BRAKE_MIN_SPEED := 25.0
const CRUISE_DURATION := 0.48
const IFRAME_DURATION := 1.0
const BRAMBLE_RECOIL_WINDOW := 0.55
const GRAZE_RADIUS := 36.0
const VAEL_MAX_SHOTS_PER_DRAG := 1
const TORIN_MAX_SHOTS_PER_DRAG := 2
const LAUNCH_SHOT_COOLDOWN := 0.14
const HINT_MSG_COOLDOWN := 0.55
const WALL_BOUNCE_FX_COOLDOWN := 0.06

var hero_id: String = "kip"
var hero_data: CharacterData = null
var character_data: CharacterData = null
var max_launch_speed: float = 535.0
var hp: int = 5
var max_hp: int = 5
var charge_tier: int = 0
var launch_shots_left: int = 0:
	set(value):
		launch_shots_left = maxi(0, value)
		torin_shots_left = launch_shots_left
var torin_shots_left: int = 0
var has_blood_shield: bool = false
var last_aim_dir: Vector2 = Vector2.UP
var last_wall_hits: Array[Vector2] = []
var invuln_timer: float = 0.0

var is_focus_active: bool = false
var is_dragging: bool = false
var is_overdrive_active: bool = false
var focus_energy: float = 1.2
var focus_max: float = 1.2
var controls_enabled: bool = true

var preview_points: PackedVector2Array = PackedVector2Array()
var preview_enemy_hit_pos: Vector2 = Vector2.INF
var drag_power_ratio: float = 0.0
var drag_aim_dir: Vector2 = Vector2.UP
var _shot_cd: float = 0.0
var _hint_msg_cd: float = 0.0
var _war_hall_reloaded_this_launch: bool = false
var _phase_shimmer_cd: float = 0.0
var _echo_timers: Array[Dictionary] = []
var _outline_pulse_time: float = 0.0
var _wall_bounce_fx_cd: float = 0.0
var _launch_bounce_count: int = 0

var _pointer_down: bool = false
var _pointer_locked_until_release: bool = false
var _active_touch_index: int = -1
var _press_pos: Vector2 = Vector2.ZERO
var _current_pos: Vector2 = Vector2.ZERO
var _hold_real_time: float = 0.0

var _cruise_timer: float = 0.0
var _recoil_window_timer: float = 0.0
var _overdrive_timer: float = 0.0
var _pose_override: String = ""
var _pose_override_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _kip_bounce_streak: int = 0
var _temp_exceptions: Array[Dictionary] = []
var _grazed_cooldowns: Dictionary = {}
var _trail_points: PackedVector2Array = PackedVector2Array()
var _trail_gradient: Gradient = null
var _last_trail_tier: int = -1
var _extra_fatal_saves: int = 0
var _hydro_skim_boosted_this_launch: bool = false
var _skim_fx_cd: float = 0.0
var _tidal_grace_timer: float = 0.0
var _last_bounce_clock: float = -10.0
var _acute_crit_window: float = 0.0
var _current_rider_empowered: bool = false
var _pillar_empowered_bonus: float = 0.0
var _oath_stacks: int = 0
var _overblood_bonus: float = 0.0
var _reap_refunded_this_launch: bool = false
var _high_speed_timer: float = 0.0
var _canal_skim_time: float = 0.0
var _canal_charge_granted_this_launch: bool = false
var _tidal_surge_boosted_this_wave: bool = false
var _elapsed_time: float = 0.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _trail: Line2D = $ChargeTrail
@onready var _focus_drawer: FocusRingDrawer = $FocusRingDrawer
var _hit_flash_mat: ShaderMaterial = null
var _has_sprite_frames: bool = false
var _base_sprite_scale: float = 0.5
var _squash_scale: Vector2 = Vector2.ONE
var _afterimage_cd: float = 0.0
var _facing_dir_key: String = "n"
var _facing_flip_h: bool = false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	if not is_in_group("player"):
		add_to_group("player")
	z_index = 12

	var shader_path := PLAYER_OUTLINE_SHADER_PATH if ResourceLoader.exists(PLAYER_OUTLINE_SHADER_PATH) else HIT_FLASH_SHADER_PATH
	if ResourceLoader.exists(shader_path):
		var sh: Shader = load(shader_path)
		if sh != null:
			_hit_flash_mat = ShaderMaterial.new()
			_hit_flash_mat.shader = sh
			_hit_flash_mat.set_shader_parameter("flash_amount", 0.0)
			if shader_path == PLAYER_OUTLINE_SHADER_PATH:
				_hit_flash_mat.set_shader_parameter("outline_enabled", 1.0)
				_hit_flash_mat.set_shader_parameter("frame_count", 10.0)
				_hit_flash_mat.set_shader_parameter("row_count", 5.0)
				_hit_flash_mat.set_shader_parameter("outline_width", 2.0)
				_hit_flash_mat.set_shader_parameter("outline_color", Color(0.96, 0.93, 0.85, 1.0))
			if _sprite != null:
				_sprite.material = _hit_flash_mat

	if _trail != null:
		_trail.top_level = true
		_trail.z_index = 4
		_trail_gradient = Gradient.new()
		_trail_gradient.colors = PackedColorArray([Color(0.3, 0.9, 1.0, 0.0), Color(0.3, 0.9, 1.0, 0.4), Color(1.0, 1.0, 1.0, 0.6)])
		_trail_gradient.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
		_trail.gradient = _trail_gradient

	if not RunManager.run_started.is_connected(_on_run_started):
		RunManager.run_started.connect(_on_run_started)
	if RunManager.has_signal("traits_changed") and not RunManager.traits_changed.is_connected(_on_traits_changed):
		RunManager.traits_changed.connect(_on_traits_changed)

	setup_hero(MetaManager.selected_hero_id)


func _on_run_started(new_hero_id: String) -> void:
	reset_for_run(new_hero_id, global_position)


func _on_traits_changed() -> void:
	if not RunManager.is_run_active:
		return
	if RunManager.max_hp > 0 and RunManager.max_hp != max_hp:
		max_hp = RunManager.max_hp
		hp = mini(hp, max_hp)
		RunManager.current_hp = hp
		RunManager.hp_changed.emit(hp, max_hp)


func setup_hero(new_hero_id: String) -> void:
	hero_id = new_hero_id if new_hero_id != "" else "kip"
	hero_data = DataRegistry.get_hero(hero_id)
	character_data = hero_data
	max_launch_speed = hero_data.max_launch_speed
	var old_max := max_hp
	max_hp = hero_data.base_hp + MetaManager.get_max_hp_bonus()
	if hp <= 0:
		hp = max_hp
	elif max_hp > old_max:
		hp = mini(max_hp, hp + (max_hp - old_max))
	else:
		hp = mini(hp, max_hp)
	RunManager.max_hp = max_hp
	RunManager.current_hp = hp
	RunManager.hp_changed.emit(hp, max_hp)
	focus_max = hero_data.focus_duration + MetaManager.get_focus_bonus()
	focus_energy = minf(focus_energy, focus_max)
	launch_shots_left = 0
	_shot_cd = 0.0
	_hint_msg_cd = 0.0
	_war_hall_reloaded_this_launch = false
	_last_trail_tier = -1

	_has_sprite_frames = false
	if _sprite != null and ResourceLoader.exists(SPRITE_LIBRARY_PATH):
		var lib: Script = load(SPRITE_LIBRARY_PATH)
		if lib != null:
			var frames: SpriteFrames = lib.call("get_hero_frames", hero_id)
			if frames != null:
				_sprite.sprite_frames = frames
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_base_sprite_scale = float(lib.call("get_hero_base_scale", hero_id)) if lib.has_method("get_hero_base_scale") else 0.5
				_squash_scale = Vector2.ONE
				_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
				_sprite.flip_h = _facing_flip_h
				_sprite.play(_resolve_hero_anim("idle_focus"))
				_has_sprite_frames = true
				_sync_outline_frame_count(frames)
	_update_outline_shader()
	queue_redraw()


func reset_for_run(new_hero_id: String, spawn_pos: Vector2 = Vector2(180.0, 500.0)) -> void:
	setup_hero(new_hero_id)
	global_position = spawn_pos
	velocity = Vector2.ZERO
	hp = max_hp
	charge_tier = 0
	last_aim_dir = Vector2.UP
	last_wall_hits.clear()
	focus_energy = focus_max
	_cancel_pointer_and_focus()
	_cruise_timer = 0.0
	_recoil_window_timer = 0.0
	launch_shots_left = 0
	_shot_cd = 0.0
	_hint_msg_cd = 0.0
	_war_hall_reloaded_this_launch = false
	_phase_shimmer_cd = 0.0
	_wall_bounce_fx_cd = 0.0
	_launch_bounce_count = 0
	_echo_timers.clear()
	has_blood_shield = false
	if MetaManager != null and MetaManager.has_method("has_blood_shield_perk"):
		has_blood_shield = bool(MetaManager.call("has_blood_shield_perk"))
	_extra_fatal_saves = 0
	if MetaManager != null and MetaManager.has_method("get_extra_fatal_saves"):
		_extra_fatal_saves = int(MetaManager.call("get_extra_fatal_saves"))
	elif has_blood_shield:
		_extra_fatal_saves = 1
	_hydro_skim_boosted_this_launch = false
	_skim_fx_cd = 0.0
	_tidal_grace_timer = 0.0
	_last_bounce_clock = -10.0
	_acute_crit_window = 0.0
	_current_rider_empowered = false
	_pillar_empowered_bonus = 0.0
	_oath_stacks = 0
	_overblood_bonus = 0.0
	_reap_refunded_this_launch = false
	_high_speed_timer = 0.0
	_canal_skim_time = 0.0
	_canal_charge_granted_this_launch = false
	_tidal_surge_boosted_this_wave = false
	_hit_flash_timer = 0.0
	_outline_pulse_time = 0.0
	invuln_timer = 0.0
	_overdrive_timer = 0.0
	is_overdrive_active = false
	_pose_override = ""
	_pose_override_timer = 0.0
	_kip_bounce_streak = 0
	_clear_temp_exceptions()
	_grazed_cooldowns.clear()
	_trail_points.clear()
	collision_layer = 4
	if _trail != null:
		_trail.clear_points()
	RunManager.current_hp = hp
	RunManager.max_hp = max_hp
	RunManager.hp_changed.emit(hp, max_hp)
	if _hit_flash_mat != null:
		_hit_flash_mat.set_shader_parameter("flash_amount", 0.0)
	_update_outline_shader()
	_squash_scale = Vector2.ONE
	_afterimage_cd = 0.0
	_facing_dir_key = "n"
	_facing_flip_h = false
	if _sprite != null:
		_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		_sprite.rotation = 0.0
		_sprite.flip_h = false
		_sprite.modulate = Color.WHITE
		if _has_sprite_frames:
			_sprite.play(_resolve_hero_anim("idle_focus"))
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or not RunManager.is_run_active or get_tree().paused or hp <= 0:
		return

	# PC Right-Click / Spacebar quick Brake & Fire (strictly launch-gated!)
	if event.is_action_pressed("brake_fire"):
		if velocity.length() > BRAKE_MIN_SPEED and launch_shots_left > 0 and _shot_cd <= 0.0:
			_cancel_pointer_and_focus()
		_try_brake_and_fire()
		get_viewport().set_input_as_handled()
		return

	# Mobile Touch Input
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var world_pos := _screen_to_world(te.position)
		if te.pressed:
			if _active_touch_index == -1:
				_active_touch_index = te.index
				_on_pointer_down(world_pos)
		elif te.index == _active_touch_index:
			_active_touch_index = -1
			_on_pointer_up(world_pos)
		return

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _active_touch_index:
			_on_pointer_move(_screen_to_world(de.position))
		return

	# Desktop Left Mouse Drag / Tap (skip emulated touch mouse events)
	if event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		if me.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if me.button_index == MOUSE_BUTTON_LEFT and _active_touch_index == -1:
			var world_pos := _screen_to_world(me.position)
			if me.pressed:
				_on_pointer_down(world_pos)
			else:
				_on_pointer_up(world_pos)
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _pointer_down and _active_touch_index == -1:
			_on_pointer_move(_screen_to_world(mm.position))


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func _on_pointer_down(world_pos: Vector2) -> void:
	_pointer_down = true
	_pointer_locked_until_release = false
	_press_pos = world_pos
	_current_pos = world_pos
	_hold_real_time = 0.0
	is_dragging = false
	preview_points.clear()

	if focus_energy > 0.04:
		is_focus_active = true
		VFXManager.set_base_time_scale(FOCUS_TIME_SCALE)
		AudioManager.set_focus_muffle(true)


func _on_pointer_move(world_pos: Vector2) -> void:
	if not _pointer_down or _pointer_locked_until_release:
		return
	_current_pos = world_pos
	var pull := _press_pos - _current_pos
	var dist := pull.length()
	if dist >= DRAG_THRESHOLD:
		is_dragging = true
		drag_aim_dir = pull.normalized()
		var raw_t := clampf((dist - DRAG_THRESHOLD) / (MAX_DRAG_DIST - DRAG_THRESHOLD), 0.0, 1.0)
		drag_power_ratio = clampf(lerpf(0.48, 1.0, raw_t), 0.48, 1.0)
		_update_trajectory_preview()
	else:
		is_dragging = false
		preview_points.clear()


func _on_pointer_up(world_pos: Vector2) -> void:
	if not _pointer_down:
		return
	if _pointer_locked_until_release:
		_pointer_down = false
		_pointer_locked_until_release = false
		return

	_on_pointer_move(world_pos)
	var was_dragging := is_dragging
	var aim_dir := drag_aim_dir
	var power := drag_power_ratio
	var hold_t := _hold_real_time

	_cancel_pointer_and_focus()

	if was_dragging:
		_perform_launch(aim_dir, power)
	elif hold_t <= TAP_MAX_REAL_TIME:
		_try_brake_and_fire()
	# Else: held Focus Ring without dragging -> cleanly resumes flight WITHOUT burning charge_tier!


func cancel_aim_for_pause() -> void:
	_cancel_pointer_and_focus()


func grant_brief_grace(duration: float) -> void:
	invuln_timer = maxf(invuln_timer, duration)


func _cancel_pointer_and_focus() -> void:
	_pointer_down = false
	_pointer_locked_until_release = false
	_active_touch_index = -1
	is_dragging = false
	preview_points.clear()
	preview_enemy_hit_pos = Vector2.INF
	if is_focus_active:
		is_focus_active = false
		VFXManager.set_base_time_scale(1.0)
		AudioManager.set_focus_muffle(false)


func get_max_launch_shots() -> int:
	return TORIN_MAX_SHOTS_PER_DRAG if hero_id == "bramble" else VAEL_MAX_SHOTS_PER_DRAG


func _get_war_hall_mastery_tier() -> int:
	if MetaManager != null and MetaManager.has_method("get_war_hall_mastery_tier"):
		return int(MetaManager.call("get_war_hall_mastery_tier"))
	return 0


func _show_action_hint(msg: String, col: Color) -> void:
	if _hint_msg_cd > 0.0:
		return
	_hint_msg_cd = HINT_MSG_COOLDOWN
	AudioManager.play_ui_click()
	VFXManager.spawn_damage_number(
		global_position + Vector2(0.0, -20.0),
		msg,
		col,
		false
	)


func _try_brake_and_fire() -> bool:
	if velocity.length() <= BRAKE_MIN_SPEED:
		_show_action_hint("DRAG TO LAUNCH", Color(0.86, 0.90, 0.96))
		return false
	if _shot_cd > 0.0:
		return false
	if launch_shots_left <= 0:
		_show_action_hint("RELOAD: DRAG!", Color(1.0, 0.72, 0.34))
		return false
	launch_shots_left -= 1
	_shot_cd = LAUNCH_SHOT_COOLDOWN
	_perform_brake_and_fire()
	return true


func _perform_launch(dir: Vector2, power_ratio: float) -> void:
	var launch_dir := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.UP
	var clamped_power := clampf(power_ratio, 0.48, 1.0)
	var launch_speed := hero_data.max_launch_speed * clamped_power
	velocity = launch_dir * launch_speed
	last_aim_dir = launch_dir
	var war_hall_tier := _get_war_hall_mastery_tier()
	charge_tier = 1 if (hero_id == "kip" and war_hall_tier >= 3) else 0
	launch_shots_left = get_max_launch_shots()
	_shot_cd = 0.0
	_war_hall_reloaded_this_launch = false
	_cruise_timer = CRUISE_DURATION
	_recoil_window_timer = 0.0
	_kip_bounce_streak = 0
	_wall_bounce_fx_cd = 0.0
	_launch_bounce_count = 0
	_hydro_skim_boosted_this_launch = false
	_current_rider_empowered = false
	_pillar_empowered_bonus = 0.0
	_oath_stacks = 0
	_reap_refunded_this_launch = false
	_high_speed_timer = 0.0
	_canal_skim_time = 0.0
	_canal_charge_granted_this_launch = false
	_sync_shadow_phase_collision()

	AudioManager.play_launch(clamped_power)
	VFXManager.spawn_burst(global_position, hero_data.accent_color, 10, 130.0, -launch_dir, 65.0)
	_update_facing_from_dir(launch_dir)
	_squash_scale = Vector2(0.76, 1.32)
	if _sprite != null:
		_sprite.scale = _squash_scale * _base_sprite_scale
		_sprite.flip_h = _facing_flip_h
	launched.emit(launch_dir, launch_speed)


func _perform_brake_and_fire() -> void:
	# Pure momentum aim along current travel direction
	var aim_dir := velocity.normalized() if velocity.length() > 1.0 else last_aim_dir
	last_aim_dir = aim_dir
	var fired_tier := charge_tier
	charge_tier = 0
	_kip_bounce_streak = 0

	# Apply hero-specific brake physics (Vael crisp stop, Torin heavy backward recoil!)
	var pre_speed := velocity.length()
	velocity = velocity * hero_data.brake_damping
	if hero_id == "bramble":
		_recoil_window_timer = BRAMBLE_RECOIL_WINDOW
		if velocity.length() < 230.0 and pre_speed > BRAKE_MIN_SPEED:
			velocity = -aim_dir * clampf(pre_speed * 0.72, 230.0, hero_data.max_launch_speed * 0.92)
		_cruise_timer = maxf(_cruise_timer, 0.20)
	else:
		_recoil_window_timer = 0.0
		_cruise_timer = 0.0
	_sync_shadow_phase_collision()

	_update_facing_from_dir(aim_dir)
	_set_pose_override("brake_fire", 0.18)
	_squash_scale = Vector2(0.72, 1.34)
	if _sprite != null:
		_sprite.scale = _squash_scale * _base_sprite_scale
		_sprite.flip_h = _facing_flip_h

	# Zone 2 Bagua Medallion ("Eye of the Temple"): Brake-firing from inside empowers +1 bounce & Bank Shot!
	var bagua_extra_bounces := 0
	var bagua_force_bank := false
	var arena := _find_arena()
	if arena != null and arena.has_method("is_point_on_bagua_pad") and bool(arena.call("is_point_on_bagua_pad", global_position)):
		if arena.has_method("consume_bagua_resonance") and bool(arena.call("consume_bagua_resonance")):
			bagua_extra_bounces = 1
			bagua_force_bank = true
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -24.0), "BAGUA BANK SHOT!", Color(0.42, 0.98, 0.88), true)
			VFXManager.spawn_burst(global_position, Color(0.42, 0.98, 0.88), 14, 165.0, Vector2.ZERO, 360.0)

	fire_signature_weapon(global_position, aim_dir, fired_tier, 1.0, true, bagua_extra_bounces, bagua_force_bank)
	brake_fired.emit(global_position, aim_dir, fired_tier, hero_id)


func _vael_bounces_for_tier(tier: int, extra_bounces: int = 0) -> int:
	var base_bounces := 3 if tier >= 4 else (2 if tier >= 2 else 1)
	return maxi(1, base_bounces + maxi(extra_bounces, 0))


func fire_vael_echo_beam(
	origin: Vector2,
	aim_dir: Vector2,
	tier: int,
	power_scale: float = 0.72,
	extra_bounces: int = 0,
	delay: float = 0.14
) -> void:
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else last_aim_dir
	if delay <= 0.0:
		_spawn_vael_rail_beam(origin, dir, tier, power_scale, extra_bounces, true)
		return
	_echo_timers.append({
		"t": delay,
		"origin": origin,
		"dir": dir,
		"tier": tier,
		"power_scale": power_scale,
		"extra_bounces": extra_bounces,
	})


func _spawn_vael_rail_beam(
	origin: Vector2,
	dir: Vector2,
	tier: int,
	power_scale: float,
	extra_bounces: int,
	is_echo: bool,
	force_bank_shot: bool = false
) -> void:
	var base_dmg := RunManager.get_weapon_damage(hero_data.base_weapon_damage, tier) * power_scale
	var container := _get_entities_container()
	var bolt: RivetRailBolt = RAIL_BOLT_SCRIPT.new()
	container.add_child(bolt)
	var bounces := _vael_bounces_for_tier(tier, extra_bounces)
	bolt.setup(origin + dir * 10.0, dir, base_dmg, tier, bounces, force_bank_shot)
	if is_echo:
		AudioManager.play_rail_shot(maxi(tier - 1, 0))
		VFXManager.spawn_burst(origin + dir * 10.0, Color(0.45, 0.95, 1.0), 6, 130.0, dir, 35.0)
	else:
		AudioManager.play_rail_shot(tier)
		VFXManager.add_camera_shake(0.36 if tier >= 3 else 0.16, -dir)
		VFXManager.spawn_burst(origin + dir * 10.0, hero_data.accent_color, 8, 155.0, dir, 40.0)


func fire_signature_weapon(
	origin: Vector2,
	aim_dir: Vector2,
	tier: int,
	power_scale: float = 1.0,
	trigger_side_splits: bool = true,
	extra_bounces: int = 0,
	force_bank_shot: bool = false
) -> void:
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else last_aim_dir
	var eff_scale := power_scale
	if trigger_side_splits:
		if _current_rider_empowered:
			var cr_lv := RunManager.get_trait_level("current_rider")
			var cr_bonus: Array[float] = [0.0, 0.12, 0.20, 0.30]
			eff_scale *= (1.0 + cr_bonus[clampi(cr_lv, 0, 3)])
			_current_rider_empowered = false
		if _pillar_empowered_bonus > 0.0:
			eff_scale *= (1.0 + _pillar_empowered_bonus)
			_pillar_empowered_bonus = 0.0
		if _overblood_bonus > 0.0:
			eff_scale *= (1.0 + _overblood_bonus)
			_overblood_bonus = 0.0
	var base_dmg := RunManager.get_weapon_damage(hero_data.base_weapon_damage, tier) * eff_scale
	var container := _get_entities_container()

	if hero_id == "bramble":
		var pellet_count := 8 if tier >= 3 else (6 if tier == 2 else 4)
		var spread_deg := 30.0 if tier >= 3 else (24.0 if tier == 2 else 18.0)
		var per_pellet_dmg := (base_dmg * 1.42) / float(pellet_count)
		var kb := 230.0 if tier >= 2 else 125.0
		var crack := tier >= 2
		var slag := tier >= 3
		for i in range(pellet_count):
			var frac := 0.0 if pellet_count <= 1 else (float(i) / float(pellet_count - 1)) - 0.5
			var ang := frac * deg_to_rad(spread_deg) + randf_range(-0.012, 0.012)
			var p_dir := dir.rotated(ang)
			var pellet: KickbackFlakPellet = FLAK_PELLET_SCRIPT.new()
			container.add_child(pellet)
			pellet.setup(origin + p_dir * 8.0, p_dir, per_pellet_dmg, tier, kb, crack, slag, 1 + extra_bounces, force_bank_shot)
		if trigger_side_splits:
			AudioManager.play_flak_shot(tier)
			VFXManager.add_camera_shake(0.32 if tier >= 3 else 0.18, -dir)
			VFXManager.spawn_burst(origin + dir * 10.0, Color(1.0, 0.65, 0.22), 10, 165.0, dir, spread_deg)
	else:
		# Vael Precision Ricocheting Rail-Lance (ONE crisp sniper beam, NEVER a shotgun fan!)
		_spawn_vael_rail_beam(origin, dir, tier, eff_scale, extra_bounces, not trigger_side_splits, force_bank_shot)


func _physics_process(delta: float) -> void:
	var real_delta := clampf(delta / maxf(Engine.time_scale, 0.001), 0.0, 0.05)

	_update_timers(delta, real_delta)
	_update_focus_energy(real_delta)

	if not RunManager.is_run_active or hp <= 0:
		return

	# Check Sector 2 Aqueduct Water Hydro-Skim & Universal Slipstream Stride!
	var spd := velocity.length()
	var arena := _find_arena()
	var in_water := arena != null and arena.has_method("is_point_in_water") and bool(arena.call("is_point_in_water", global_position))
	var hydro_skimming := in_water and spd >= 240.0
	var cr_lv := RunManager.get_trait_level("current_rider")
	if spd >= 340.0:
		_high_speed_timer += delta
	else:
		_high_speed_timer = 0.0
	var slipstream_active := hydro_skimming or (cr_lv > 0 and _high_speed_timer >= 0.28)
	if slipstream_active:
		var meta_skim := MetaManager.get_hydro_skim_bonus() if MetaManager != null and MetaManager.has_method("get_hydro_skim_bonus") else 0.0
		var cr_spd: Array[float] = [0.0, 0.18, 0.24, 0.32]
		if not _hydro_skim_boosted_this_launch:
			_hydro_skim_boosted_this_launch = true
			var base_skim := 1.18 if hydro_skimming else 1.0
			var boost_mult := base_skim + (meta_skim if hydro_skimming else 0.0) + cr_spd[clampi(cr_lv, 0, 3)] * 0.55
			var cap_spd := hero_data.max_launch_speed * (1.20 + meta_skim * 0.5 + cr_spd[clampi(cr_lv, 0, 3)] * 0.35)
			velocity = velocity.normalized() * minf(spd * boost_mult, cap_spd)
			spd = velocity.length()
			if hydro_skimming:
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -18.0), "HYDRO-SKIM!", Color(0.32, 0.96, 0.94), false)
			elif cr_lv > 0:
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -18.0), "SLIPSTREAM!", Color(0.45, 0.92, 1.0), false)
		if hydro_skimming:
			_canal_skim_time += delta
			if not _canal_charge_granted_this_launch and _canal_skim_time >= 0.22:
				_canal_charge_granted_this_launch = true
				add_charge_tier(1)
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -24.0), "CANAL +1 CHARGE!", Color(0.36, 0.98, 0.92), true)
			if arena.has_method("get_water_flow_vector"):
				var flow: Vector2 = arena.call("get_water_flow_vector", global_position)
				if flow.length_squared() > 0.01:
					velocity += flow * (95.0 * delta)
					spd = velocity.length()
		if cr_lv > 0:
			_current_rider_empowered = true
			if cr_lv >= 3 and _skim_fx_cd <= 0.0:
				var tree := get_tree()
				if tree != null:
					for e_var in tree.get_nodes_in_group("enemies"):
						if is_instance_valid(e_var) and e_var is Node2D and (e_var as Node2D).global_position.distance_to(global_position) <= 34.0 and e_var.has_method("apply_soak"):
							e_var.call("apply_soak", 4.0)
		var grace_w := MetaManager.get_tidal_grace_window() if (hydro_skimming and MetaManager != null and MetaManager.has_method("get_tidal_grace_window")) else 0.0
		if grace_w > 0.0:
			_tidal_grace_timer = maxf(_tidal_grace_timer, grace_w)
		if _skim_fx_cd <= 0.0:
			_skim_fx_cd = 0.065
			VFXManager.spawn_burst(global_position, Color(0.32, 0.96, 0.94), 3, 75.0, -velocity.normalized(), 55.0)

	# Dragon-Tide Surge Ride (Zone 2 periodic tidal wave in canals!)
	if arena != null and arena.has_method("is_point_in_tidal_surge") and bool(arena.call("is_point_in_tidal_surge", global_position)):
		if not _tidal_surge_boosted_this_wave and spd >= 140.0:
			_tidal_surge_boosted_this_wave = true
			add_charge_tier(2)
			velocity = velocity.normalized() * (hero_data.max_launch_speed * 1.22)
			_tidal_grace_timer = maxf(_tidal_grace_timer, 0.35)
			VFXManager.spawn_damage_number(global_position + Vector2(0.0, -26.0), "TIDAL SURGE +2!", Color(0.36, 1.0, 0.96), true)
			VFXManager.spawn_burst(global_position, Color(0.45, 1.0, 0.98), 14, 175.0, Vector2.ZERO, 360.0)

	# Short launch punch, then smooth controlled friction stopping cleanly after ~1-2 bounces
	if _cruise_timer > 0.0:
		_cruise_timer = maxf(0.0, _cruise_timer - delta)
	elif spd > 0.0:
		var decay_rate := 285.0 if spd > 220.0 else 255.0
		if hydro_skimming:
			decay_rate *= 0.25
		var new_spd := maxf(0.0, spd - decay_rate * delta)
		velocity = velocity.normalized() * new_spd if new_spd > 14.0 else Vector2.ZERO

	# Move & collide with remainder bounce (up to 2 iterations/frame)
	_move_and_bounce(delta)
	_sync_shadow_phase_collision()

	if velocity.length() > 5.0:
		last_aim_dir = velocity.normalized()

	# Keep trajectory preview live if dragging while still moving in slow-mo
	if is_dragging:
		_update_trajectory_preview()

	# Check bullet grazing (Focus Ring), Shadow Phase shimmer, and Overdrive bullet-eating
	_check_nearby_enemy_bullets(real_delta)

	# Update visuals: animations, squash recovery, charge trail
	_update_visuals(delta, real_delta)


func _update_timers(delta: float, real_delta: float) -> void:
	_elapsed_time += delta
	if _skim_fx_cd > 0.0:
		_skim_fx_cd = maxf(0.0, _skim_fx_cd - delta)
	if _tidal_grace_timer > 0.0:
		_tidal_grace_timer = maxf(0.0, _tidal_grace_timer - real_delta)
	if _acute_crit_window > 0.0:
		_acute_crit_window = maxf(0.0, _acute_crit_window - delta)
	if _recoil_window_timer > 0.0:
		_recoil_window_timer = maxf(0.0, _recoil_window_timer - delta)
	if _shot_cd > 0.0:
		_shot_cd = maxf(0.0, _shot_cd - real_delta)
	if _hint_msg_cd > 0.0:
		_hint_msg_cd = maxf(0.0, _hint_msg_cd - real_delta)
	if _phase_shimmer_cd > 0.0:
		_phase_shimmer_cd = maxf(0.0, _phase_shimmer_cd - real_delta)
	if _wall_bounce_fx_cd > 0.0:
		_wall_bounce_fx_cd = maxf(0.0, _wall_bounce_fx_cd - real_delta)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - real_delta)
	if _overdrive_timer > 0.0:
		_overdrive_timer = maxf(0.0, _overdrive_timer - real_delta)
		is_overdrive_active = _overdrive_timer > 0.0
	if _pose_override_timer > 0.0:
		_pose_override_timer = maxf(0.0, _pose_override_timer - real_delta)
		if _pose_override_timer <= 0.0:
			_pose_override = ""
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - real_delta)
		if _hit_flash_mat != null:
			_hit_flash_mat.set_shader_parameter("flash_amount", clampf(_hit_flash_timer / 0.14, 0.0, 1.0))

	# Process queued sequential Vael Phantom Echo sniper beams
	if not _echo_timers.is_empty():
		for i in range(_echo_timers.size() - 1, -1, -1):
			var echo: Dictionary = _echo_timers[i]
			echo["t"] = float(echo["t"]) - delta
			if float(echo["t"]) <= 0.0:
				_echo_timers.remove_at(i)
				if RunManager.is_run_active and hp > 0:
					_spawn_vael_rail_beam(
						echo["origin"],
						echo["dir"],
						int(echo["tier"]),
						float(echo["power_scale"]),
						int(echo["extra_bounces"]),
						true
					)

	# Clean up temporary swarmer-slicing collision exceptions
	for i in range(_temp_exceptions.size() - 1, -1, -1):
		var entry: Dictionary = _temp_exceptions[i]
		entry["t"] = float(entry["t"]) - delta
		var body_ref: Variant = entry.get("body")
		var body_valid := is_instance_valid(body_ref)
		if float(entry["t"]) <= 0.0 or not body_valid:
			if body_valid and body_ref is Node:
				remove_collision_exception_with(body_ref as Node)
			_temp_exceptions.remove_at(i)

	# Decay bullet graze cooldown dictionary
	var expired_keys: Array = []
	for key in _grazed_cooldowns.keys():
		var rem: float = float(_grazed_cooldowns[key]) - real_delta
		if rem <= 0.0:
			expired_keys.append(key)
		else:
			_grazed_cooldowns[key] = rem
	for key in expired_keys:
		_grazed_cooldowns.erase(key)


func _update_focus_energy(real_delta: float) -> void:
	if _pointer_down and not _pointer_locked_until_release:
		_hold_real_time += real_delta

	if is_focus_active:
		focus_energy = maxf(0.0, focus_energy - real_delta)
		if focus_energy <= 0.0:
			var was_dragging := is_dragging
			var aim_dir := drag_aim_dir
			var power := drag_power_ratio
			is_focus_active = false
			is_dragging = false
			preview_points.clear()
			_pointer_locked_until_release = true
			VFXManager.set_base_time_scale(1.0)
			AudioManager.set_focus_muffle(false)
			if was_dragging:
				_perform_launch(aim_dir, power)
	else:
		var recharge_mult := 1.0
		if RunManager != null and RunManager.has_method("get_focus_recharge_multiplier"):
			recharge_mult = float(RunManager.call("get_focus_recharge_multiplier"))
		focus_energy = minf(focus_max, focus_energy + FOCUS_RECHARGE_RATE * recharge_mult * real_delta)


func _move_and_bounce(delta: float) -> void:
	var motion := velocity * delta
	if motion.length_squared() < 0.0001:
		return

	var remaining_motion := motion
	for _iter in range(2):
		if remaining_motion.length_squared() < 0.0001:
			break
		var collision := move_and_collide(remaining_motion)
		if collision == null:
			break

		var collider := collision.get_collider()
		var hit_pos := collision.get_position()
		var normal := collision.get_normal()
		var remainder := collision.get_remainder()

		if collider is Node and (collider as Node).is_in_group("enemies"):
			var should_continue := _handle_enemy_collision(collider as Node2D, hit_pos, normal)
			if should_continue:
				# Cleanly sliced through Swarmer! Keep remaining motion unchanged!
				remaining_motion = remainder
			else:
				remaining_motion = remainder.bounce(normal) if remainder.dot(normal) < 0.0 else remainder
		else:
			_handle_wall_collision(collider, hit_pos, normal)
			remaining_motion = remainder.bounce(normal) if remainder.dot(normal) < 0.0 else remainder


func _handle_wall_collision(collider: Object, hit_pos: Vector2, normal: Vector2) -> void:
	var prev_speed := velocity.length()
	var reflected := velocity.bounce(normal) if velocity.dot(normal) < 0.0 else velocity
	var dir := _clamp_anti_stall(reflected.normalized())
	var can_trigger_fx := (_wall_bounce_fx_cd <= 0.0)

	var retention := minf(hero_data.wall_bounce_retention, 0.90)
	if can_trigger_fx:
		_launch_bounce_count += 1

		# Kip passive: Express Lane (+5%/bounce up to +15%)
		var kip_bonus := 0.0
		if hero_id == "kip":
			_kip_bounce_streak = mini(_kip_bounce_streak + 1, 3)
			kip_bonus = float(_kip_bounce_streak) * 0.05

		var retention_passive := 0.0
		if RunManager != null and RunManager.has_method("get_bounce_retention_bonus"):
			retention_passive = float(RunManager.call("get_bounce_retention_bonus"))
		retention = clampf(hero_data.wall_bounce_retention + kip_bonus + retention_passive, 0.80, 1.04)
		if _launch_bounce_count > 5:
			retention = maxf(0.55, retention - 0.06 * float(_launch_bounce_count - 5))

	var max_allowed_speed := hero_data.max_launch_speed * 1.08
	var new_speed := clampf(prev_speed * retention, 0.0, max_allowed_speed)
	velocity = dir * new_speed if new_speed > 14.0 else Vector2.ZERO

	if not can_trigger_fx:
		return
	_wall_bounce_fx_cd = WALL_BOUNCE_FX_COOLDOWN

	var max_tier := RunManager.get_max_charge_tier()
	charge_tier = mini(charge_tier + 1, max_tier)

	# Zone 2 Sunken Oath rebound stacking + Acute Geometry + Pillar Breaker triggers
	if RunManager.get_rune_level("sunken_oath") > 0:
		_oath_stacks = mini(_oath_stacks + 1, 4)
	var ag_lv := RunManager.get_passive_level("acute_geometry")
	if ag_lv > 0:
		var win: Array[float] = [0.0, 0.45, 0.55, 0.65]
		if (_elapsed_time - _last_bounce_clock) <= win[clampi(ag_lv, 0, 3)]:
			_acute_crit_window = 1.65
			if ag_lv >= 3:
				velocity *= 1.08
	_last_bounce_clock = _elapsed_time

	var is_pillar_or_bumper := collider != null and collider is Node and ((collider as Node).is_in_group("pillar") or (collider as Node).is_in_group("bumper"))
	var is_chamfer_corner := absf(normal.x) > 0.35 and absf(normal.y) > 0.35
	if is_pillar_or_bumper or is_chamfer_corner:
		var pb_lv := RunManager.get_passive_level("pillar_breaker")
		var meta_pb := MetaManager.get_pillar_impact_bonus() if is_pillar_or_bumper and MetaManager != null and MetaManager.has_method("get_pillar_impact_bonus") else 0.0
		var pb_dmg: Array[float] = [0.0, 0.20, 0.32, 0.46]
		_pillar_empowered_bonus = maxf(_pillar_empowered_bonus, pb_dmg[clampi(pb_lv, 0, 3)] + meta_pb)
		if pb_lv > 0:
			var rad: float = [0.0, 36.0, 40.0, 44.0][clampi(pb_lv, 0, 3)]
			var col_pos := (collider as Node2D).global_position if (is_pillar_or_bumper and collider is Node2D) else hit_pos
			VFXManager.spawn_shockwave_ring(col_pos, rad, Color(0.92, 0.72, 0.34), 0.24, 0.0, false)
			VFXManager.spawn_damage_number(col_pos + Vector2(0.0, -18.0), "CORNER BREAK!" if is_chamfer_corner else "PILLAR BREAK!", Color(0.95, 0.76, 0.38), false)
			var tree := get_tree()
			if tree != null:
				var tremor_dmg := RunManager.get_ram_damage(hero_data.base_ram_damage, charge_tier) * (0.45 + 0.15 * float(pb_lv))
				for e_var in tree.get_nodes_in_group("enemies"):
					if is_instance_valid(e_var) and e_var is Node2D and (e_var as Node2D).global_position.distance_to(col_pos) <= rad:
						if e_var.has_method("take_hit"):
							e_var.call("take_hit", tremor_dmg, ((e_var as Node2D).global_position - col_pos).normalized(), "pillar_tremor", true, 90.0, charge_tier, true)
						if pb_lv >= 3 and e_var.has_method("apply_stun"):
							e_var.call("apply_stun", 0.5)
	if is_pillar_or_bumper and collider.has_method("on_player_pillar_bounce"):
		collider.call("on_player_pillar_bounce", self)

	# Record last 2 wall hit positions (used by Seismic Resonance fusion)
	last_wall_hits.append(hit_pos)
	while last_wall_hits.size() > 2:
		last_wall_hits.remove_at(0)

	# Torin passive: Forge Recoil (+ War Hall Tier 2+ Mastery 1x bonus shell reload per launch!)
	var was_recoil := false
	if hero_id == "bramble" and _recoil_window_timer > 0.0:
		was_recoil = true
		_recoil_window_timer = 0.0
		add_charge_tier(1)
		add_focus_energy(0.30)
		var got_reload := false
		if _get_war_hall_mastery_tier() >= 2 and not _war_hall_reloaded_this_launch and launch_shots_left < TORIN_MAX_SHOTS_PER_DRAG:
			_war_hall_reloaded_this_launch = true
			launch_shots_left = mini(TORIN_MAX_SHOTS_PER_DRAG, launch_shots_left + 1)
			got_reload = true
		var msg := "RECOIL +1 SHELL!" if got_reload else "RECOIL +1!"
		VFXManager.spawn_damage_number(global_position + Vector2(0, -16), msg, Color(1.0, 0.86, 0.28), true)
		VFXManager.spawn_burst(hit_pos, Color(1.0, 0.72, 0.22), 12, 160.0, normal, 130.0)
	_sync_shadow_phase_collision()

	# Audio, Hitstop, Camera Shake, Arena Wall Rim Pulse
	AudioManager.play_bounce(charge_tier)
	var hitstop := 0.012
	if charge_tier == 2:
		hitstop = 0.018
	elif charge_tier >= 3:
		hitstop = 0.028
	VFXManager.trigger_hitstop(hitstop)
	VFXManager.add_camera_shake(0.10 + float(charge_tier) * 0.07, -normal)

	var tier_col := _get_tier_color(charge_tier)
	VFXManager.spawn_burst(hit_pos, tier_col, 6 + charge_tier * 3, 125.0 + float(charge_tier) * 20.0, normal, 120.0)

	var arena := _find_arena()
	if arena != null and arena.has_method("flash_wall_impact"):
		arena.flash_wall_impact(hit_pos, normal, tier_col)
	if collider != null and collider.has_method("pulse_impact"):
		collider.pulse_impact()

	_set_pose_override("wall_squish", 0.06)
	_squash_scale = Vector2(1.38, 0.66)
	if _sprite != null:
		_sprite.scale = _squash_scale * _base_sprite_scale

	wall_bounced.emit(hit_pos, normal, charge_tier, was_recoil)


func _handle_enemy_collision(enemy: Node2D, hit_pos: Vector2, normal: Vector2) -> bool:
	var is_spiked: bool = bool(enemy.get("is_spiked"))
	var is_swarmer: bool = bool(enemy.get("is_swarmer"))
	var is_bumper: bool = bool(enemy.get("is_bumper"))
	var speed := velocity.length()
	var can_ram := speed >= RAM_SPEED_THRESHOLD or is_overdrive_active

	# Spiked enemies (Puffer-Shroom) ALWAYS damage player on contact!
	if is_spiked:
		var contact_dmg: int = int(enemy.get("contact_damage")) if enemy.get("contact_damage") != null else 1
		take_damage(contact_dmg, enemy.global_position)
		velocity = _clamp_anti_stall(velocity.bounce(normal).normalized()) * maxf(speed * 0.85, 220.0)
		return false

	if can_ram:
		var ram_dmg := RunManager.get_ram_damage(hero_data.base_ram_damage, charge_tier)
		var hit_dir := velocity.normalized() if speed > 1.0 else -normal
		var ram_kb := 225.0 if hero_id == "bramble" else 170.0
		var ram_crack := (hero_id == "bramble" and charge_tier >= 1) or charge_tier >= 2
		var result := {}
		if enemy.has_method("take_hit"):
			result = enemy.take_hit(ram_dmg, hit_dir, "ram", ram_crack, ram_kb, charge_tier, charge_tier >= 2)
		var killed: bool = bool(result.get("killed", false))
		var blocked: bool = bool(result.get("blocked", false))

		enemy_rammed.emit(enemy, charge_tier, killed)

		# Swarmers: SLICE CLEANLY THROUGH without deflecting velocity!
		if is_swarmer and not blocked:
			_add_temp_exception(enemy, 0.18)
			VFXManager.trigger_hitstop(0.016 if killed else 0.010)
			VFXManager.add_camera_shake(0.12, hit_dir)
			VFXManager.spawn_burst(hit_pos, hero_data.accent_color, 8, 145.0, hit_dir, 90.0)
			return true

		# Live Bumper enemy (Rune Totem): bounces firmly + grants Charge Tier!
		if is_bumper:
			var raw_refl := velocity.bounce(normal) if velocity.dot(normal) < 0.0 else velocity
			var reflected := _clamp_anti_stall(raw_refl.normalized())
			var bumper_spd := clampf(speed * 0.96, 0.0, hero_data.max_launch_speed * 1.10)
			velocity = reflected * bumper_spd if bumper_spd > 14.0 else Vector2.ZERO
			if _wall_bounce_fx_cd <= 0.0:
				_wall_bounce_fx_cd = WALL_BOUNCE_FX_COOLDOWN
				add_charge_tier(1)
				if enemy.has_method("trigger_bumper_flash"):
					enemy.call("trigger_bumper_flash")
				AudioManager.play_bounce(charge_tier)
				VFXManager.trigger_hitstop(0.024)
				VFXManager.add_camera_shake(0.24, -normal)
				_set_pose_override("wall_squish", 0.055)
				wall_bounced.emit(hit_pos, normal, charge_tier, false)
			return false

		# Heavies / Shield Knights / Bosses: firm controlled bounce!
		var bounce_dir := _clamp_anti_stall(velocity.bounce(normal).normalized())
		velocity = bounce_dir * clampf(speed * 0.84, 150.0, hero_data.max_launch_speed * 1.05)
		VFXManager.trigger_hitstop(0.024)
		VFXManager.add_camera_shake(0.22, -normal)
		_set_pose_override("wall_squish", 0.05)
		return false

	# Below RAM speed: Bumper still bounces safely, normal enemies hurt player!
	if is_bumper:
		var raw_low_refl := velocity.bounce(normal) if velocity.dot(normal) < 0.0 else velocity
		var bounce_dir := _clamp_anti_stall(raw_low_refl.normalized())
		velocity = bounce_dir * maxf(speed, 190.0)
		if _wall_bounce_fx_cd <= 0.0:
			_wall_bounce_fx_cd = WALL_BOUNCE_FX_COOLDOWN
			add_charge_tier(1)
			if enemy.has_method("trigger_bumper_flash"):
				enemy.call("trigger_bumper_flash")
			AudioManager.play_bounce(charge_tier)
			wall_bounced.emit(hit_pos, normal, charge_tier, false)
		return false

	var c_dmg: int = int(enemy.get("contact_damage")) if enemy.get("contact_damage") != null else 1
	take_damage(c_dmg, enemy.global_position)
	var away := (global_position - enemy.global_position).normalized()
	if away.length_squared() < 0.001:
		away = normal
	velocity = _clamp_anti_stall(away) * maxf(speed, 240.0)
	return false


func _add_temp_exception(body: Node, duration: float) -> void:
	if not is_instance_valid(body):
		return
	add_collision_exception_with(body)
	_temp_exceptions.append({"body": body, "t": duration})


func _clear_temp_exceptions() -> void:
	for entry in _temp_exceptions:
		var body_ref: Variant = entry.get("body")
		if is_instance_valid(body_ref) and body_ref is Node:
			remove_collision_exception_with(body_ref as Node)
	_temp_exceptions.clear()


func _check_nearby_enemy_bullets(_real_delta: float) -> void:
	for bullet in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(bullet) or not (bullet is Node2D):
			continue
		var bullet_2d := bullet as Node2D
		var dist: float = global_position.distance_to(bullet_2d.global_position)
		# Chrono Surge overdrive eats enemy bullets!
		if is_overdrive_active and dist <= PLAYER_RADIUS + 14.0:
			if bullet_2d.has_method("destroy_bullet"):
				bullet_2d.call("destroy_bullet", true)
			else:
				VFXManager.spawn_burst(bullet_2d.global_position, Color(1.0, 0.90, 0.35), 5, 110.0)
				bullet_2d.queue_free()
			continue
		# Vael Shadow Phase: crisp cyan shimmer as bullets pass cleanly through
		if is_shadow_phasing() and dist <= PLAYER_RADIUS + 5.0 and _phase_shimmer_cd <= 0.0:
			_phase_shimmer_cd = 0.14
			VFXManager.spawn_burst(bullet_2d.global_position, Color(0.36, 0.96, 1.0), 4, 95.0, Vector2.ZERO, 360.0)
		# Bullet graze detection during Focus Ring
		if is_focus_active and dist <= GRAZE_RADIUS:
			var bid := bullet_2d.get_instance_id()
			if not _grazed_cooldowns.has(bid):
				_grazed_cooldowns[bid] = 0.35
				if bullet_2d.get("grazed") != null:
					bullet_2d.set("grazed", true)
				bullet_grazed.emit(bullet_2d.global_position)


func _update_trajectory_preview() -> void:
	preview_points.clear()
	preview_enemy_hit_pos = Vector2.INF
	if not is_dragging:
		return

	var space := get_world_2d().direct_space_state
	if space == null:
		return

	# True 360-degree aiming with full-room sightline + full-room wall reflection
	var dir := drag_aim_dir.normalized() if drag_aim_dir.length_squared() > 0.0001 else Vector2.UP
	var start := global_position
	preview_points.append(start)

	var full_room_dist := 920.0
	var cast1 := _cast_circle_against_walls(space, start, dir, full_room_dist)
	var end1: Vector2 = cast1["pos"] if cast1["hit"] else (start + dir * full_room_dist)
	preview_points.append(end1)

	# Highlight first enemy intersected along segment 1
	var eq1 := PhysicsRayQueryParameters2D.create(start, end1, 2)
	eq1.collide_with_areas = false
	eq1.collide_with_bodies = true
	var ehit1 := space.intersect_ray(eq1)
	if not ehit1.is_empty():
		preview_enemy_hit_pos = ehit1["position"]

	if not cast1["hit"]:
		return

	var bounce_pos: Vector2 = cast1["pos"]
	var normal: Vector2 = cast1["normal"]

	# Full-room Wall Reflection!
	var reflected_dir := dir.bounce(normal).normalized()
	var seg2_start := bounce_pos + normal * 1.5
	var cast2 := _cast_circle_against_walls(space, seg2_start, reflected_dir, full_room_dist)
	var end2: Vector2 = cast2["pos"] if cast2["hit"] else (seg2_start + reflected_dir * full_room_dist)
	preview_points.append(end2)

	if preview_enemy_hit_pos == Vector2.INF:
		var eq2 := PhysicsRayQueryParameters2D.create(seg2_start, end2, 2)
		eq2.collide_with_areas = false
		eq2.collide_with_bodies = true
		var ehit2 := space.intersect_ray(eq2)
		if not ehit2.is_empty():
			preview_enemy_hit_pos = ehit2["position"]


func _cast_circle_against_walls(space: PhysicsDirectSpaceState2D, origin: Vector2, dir: Vector2, max_dist: float) -> Dictionary:
	var shape := CircleShape2D.new()
	shape.radius = PLAYER_RADIUS - 0.5
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, origin)
	params.motion = dir * max_dist
	params.collision_mask = 1
	params.collide_with_areas = false
	params.collide_with_bodies = true
	params.exclude = [get_rid()]

	var frac := space.cast_motion(params)
	if frac.size() < 2 or frac[0] >= 0.999:
		return {"hit": false}

	var safe_pos := origin + dir * (max_dist * frac[0])
	var unsafe_pos := origin + dir * (max_dist * minf(frac[1] + 0.002, 1.0))
	params.transform = Transform2D(0.0, unsafe_pos)
	params.motion = Vector2.ZERO
	var rest := space.get_rest_info(params)
	var normal: Vector2 = rest.get("normal", -dir)
	if normal.length_squared() < 0.001:
		# Fallback raycast along center to obtain exact normal
		var rq := PhysicsRayQueryParameters2D.create(origin, origin + dir * (max_dist + PLAYER_RADIUS), 1)
		var rhit := space.intersect_ray(rq)
		normal = rhit.get("normal", -dir)
	return {"hit": true, "pos": safe_pos, "normal": normal.normalized()}


func _clamp_anti_stall(dir: Vector2) -> Vector2:
	# True 360-degree aiming & bouncing — no artificial horizontal deadzone!
	if dir.length_squared() < 0.0001:
		return Vector2.UP
	return dir.normalized()


func take_damage(amount: int, source_pos: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0 or not RunManager.is_run_active or hp <= 0:
		return
	if is_invulnerable():
		return

	# Tidal Grace (Lotus Tea-House T3/T5): absorb 1 hit briefly while hydro-skimming out of channels
	if _tidal_grace_timer > 0.0:
		_tidal_grace_timer = 0.0
		invuln_timer = 0.45
		VFXManager.spawn_shockwave_ring(global_position, 44.0, Color(0.32, 0.96, 0.92), 0.22, 0.0, true)
		VFXManager.spawn_damage_number(global_position + Vector2(0.0, -16.0), "TIDAL GRACE!", Color(0.36, 0.96, 0.94), false)
		return

	# Blood Shield (Church T4) + Cloister Bell (Tide Shrine T4): stacked fatal saves!
	if hp - amount <= 0 and (_extra_fatal_saves > 0 or has_blood_shield):
		if _extra_fatal_saves > 0:
			_extra_fatal_saves -= 1
		has_blood_shield = _extra_fatal_saves > 0
		if RunManager != null and RunManager.has_method("consume_blood_shield"):
			RunManager.call("consume_blood_shield")
		hp = 1
		RunManager.current_hp = hp
		RunManager.hp_changed.emit(hp, max_hp)
		var iframe_ext := MetaManager.get_dash_iframe_bonus() if MetaManager != null and MetaManager.has_method("get_dash_iframe_bonus") else 0.0
		invuln_timer = 1.4 + iframe_ext
		_hit_flash_timer = 0.20
		if _hit_flash_mat != null:
			_hit_flash_mat.set_shader_parameter("flash_amount", 1.0)
		AudioManager.play_player_hurt()
		VFXManager.trigger_hitstop(0.085)
		var shield_kick := (global_position - source_pos).normalized() if source_pos != Vector2.ZERO else Vector2.DOWN
		VFXManager.add_camera_shake(0.68, shield_kick)
		VFXManager.spawn_burst(global_position, Color(0.95, 0.14, 0.22), 26, 210.0, Vector2.ZERO, 360.0)
		VFXManager.spawn_burst(global_position, Color(1.0, 0.72, 0.78), 10, 150.0, Vector2.ZERO, 360.0)
		VFXManager.spawn_shockwave_ring(global_position, 155.0, Color(0.96, 0.18, 0.26), 0.36, 0.0, true)
		VFXManager.spawn_damage_number(global_position + Vector2(0.0, -22.0), "DIVINE SAVE!", Color(1.0, 0.36, 0.44), true)
		return

	hp = maxi(0, hp - amount)
	RunManager.current_hp = hp
	RunManager.hp_changed.emit(hp, max_hp)

	var iframe_bonus := MetaManager.get_dash_iframe_bonus() if MetaManager != null and MetaManager.has_method("get_dash_iframe_bonus") else 0.0
	invuln_timer = IFRAME_DURATION + iframe_bonus
	_hit_flash_timer = 0.14
	if _hit_flash_mat != null:
		_hit_flash_mat.set_shader_parameter("flash_amount", 1.0)

	AudioManager.play_player_hurt()
	VFXManager.trigger_hitstop(0.055)
	var kick_dir := (global_position - source_pos).normalized() if source_pos != Vector2.ZERO else Vector2.DOWN
	VFXManager.add_camera_shake(0.55, kick_dir)
	VFXManager.spawn_burst(global_position, Color(1.0, 0.28, 0.35), 14, 165.0)
	VFXManager.spawn_damage_number(global_position + Vector2(0, -14), "-%d HP" % amount, Color(1.0, 0.32, 0.38), true)
	# Bullet-clearing radial shockwave on taking damage!
	VFXManager.spawn_shockwave_ring(global_position, 118.0, Color(1.0, 0.42, 0.48), 0.28, 0.0, true)

	if hp <= 0:
		_cancel_pointer_and_focus()
		velocity = Vector2.ZERO
		RunManager.end_run(false)


func heal(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	var prev := hp
	hp = mini(max_hp, hp + amount)
	RunManager.current_hp = hp
	RunManager.hp_changed.emit(hp, max_hp)
	if hp > prev:
		VFXManager.spawn_damage_number(global_position + Vector2(0, -14), "+%d HP" % (hp - prev), Color(0.38, 1.0, 0.58), false)
		VFXManager.spawn_burst(global_position, Color(0.38, 1.0, 0.58), 8, 95.0)


func add_charge_tier(delta_tier: int) -> void:
	charge_tier = clampi(charge_tier + delta_tier, 0, RunManager.get_max_charge_tier())
	_sync_shadow_phase_collision()


func add_focus_energy(ratio: float) -> void:
	focus_energy = clampf(focus_energy + focus_max * ratio, 0.0, focus_max)


func grant_overdrive(duration: float) -> void:
	_overdrive_timer = maxf(_overdrive_timer, duration)
	is_overdrive_active = _overdrive_timer > 0.0


func boost_speed(ratio: float) -> void:
	if velocity.length_squared() < 1.0:
		return
	var max_spd := hero_data.max_launch_speed * 1.15
	velocity = velocity.normalized() * minf(velocity.length() * (1.0 + ratio), max_spd)
	_cruise_timer = maxf(_cruise_timer, 0.25)


func grant_overblood_charge(lv: int) -> void:
	var bonuses: Array[float] = [0.0, 0.15, 0.22, 0.30]
	_overblood_bonus = maxf(_overblood_bonus, bonuses[clampi(lv, 0, 3)])
	VFXManager.spawn_damage_number(global_position + Vector2(0.0, -24.0), "OVERBLOOD +%d%%!" % int(round(_overblood_bonus * 100.0)), Color(0.98, 0.26, 0.38), true)
	VFXManager.spawn_burst(global_position, Color(0.96, 0.22, 0.34), 10, 130.0, Vector2.ZERO, 360.0)


func try_refund_launch_shot() -> bool:
	if _reap_refunded_this_launch:
		return false
	_reap_refunded_this_launch = true
	launch_shots_left = mini(get_max_launch_shots() + 1, launch_shots_left + 1)
	VFXManager.spawn_damage_number(global_position + Vector2(0.0, -22.0), "REAP +1 SHOT!", Color(1.0, 0.82, 0.28), true)
	return true


func reset_wave_mechanics() -> void:
	_tidal_surge_boosted_this_wave = false


func get_magnet_radius() -> float:
	var base_rad := hero_data.magnet_radius if hero_data != null else 68.0
	return base_rad + MetaManager.get_magnet_bonus()


func is_invulnerable() -> bool:
	return RunManager.god_mode or invuln_timer > 0.0 or is_overdrive_active


func is_shadow_phasing() -> bool:
	return hero_id == "kip" and charge_tier >= 3 and velocity.length() >= RAM_SPEED_THRESHOLD and hp > 0 and RunManager.is_run_active


func _sync_shadow_phase_collision() -> void:
	set_collision_layer_value(3, not is_shadow_phasing())


func is_ram_speed() -> bool:
	return velocity.length() >= RAM_SPEED_THRESHOLD or is_overdrive_active


func _update_facing_from_dir(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	var oct := posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	match oct:
		0:
			_facing_dir_key = "e"
			_facing_flip_h = false
		1:
			_facing_dir_key = "se"
			_facing_flip_h = false
		2:
			_facing_dir_key = "s"
			_facing_flip_h = false
		3:
			_facing_dir_key = "se"
			_facing_flip_h = true
		4:
			_facing_dir_key = "e"
			_facing_flip_h = true
		5:
			_facing_dir_key = "ne"
			_facing_flip_h = true
		6:
			_facing_dir_key = "n"
			_facing_flip_h = false
		7:
			_facing_dir_key = "ne"
			_facing_flip_h = false


func _resolve_hero_anim(base_anim: String) -> String:
	if _sprite != null and _sprite.sprite_frames != null:
		var dir_anim := base_anim + "_" + _facing_dir_key
		if _sprite.sprite_frames.has_animation(dir_anim):
			return dir_anim
	return base_anim


func _set_pose_override(anim_name: String, duration: float) -> void:
	_pose_override = anim_name
	_pose_override_timer = duration
	if _sprite != null and _has_sprite_frames:
		var resolved := _resolve_hero_anim(anim_name)
		if _sprite.sprite_frames.has_animation(resolved):
			_sprite.flip_h = _facing_flip_h
			_sprite.play(resolved)


func _sync_outline_frame_count(frames: SpriteFrames) -> void:
	if _hit_flash_mat == null or frames == null:
		return
	var fc := 10.0
	var rc := 5.0
	if frames.has_animation("idle_focus") and frames.get_frame_count("idle_focus") > 0:
		var sample_tex: Texture2D = frames.get_frame_texture("idle_focus", 0)
		if sample_tex is AtlasTexture:
			var atlas_tex := sample_tex as AtlasTexture
			if atlas_tex.atlas != null and atlas_tex.region.size.x > 0.0:
				fc = maxf(1.0, roundf(float(atlas_tex.atlas.get_width()) / atlas_tex.region.size.x))
			if atlas_tex.atlas != null and atlas_tex.region.size.y > 0.0:
				rc = maxf(1.0, roundf(float(atlas_tex.atlas.get_height()) / atlas_tex.region.size.y))
		elif sample_tex != null:
			fc = 1.0
			rc = 1.0
	_hit_flash_mat.set_shader_parameter("frame_count", fc)
	_hit_flash_mat.set_shader_parameter("row_count", rc)


func _update_outline_shader() -> void:
	if _hit_flash_mat == null:
		return
	var outline_col := Color(0.96, 0.93, 0.85, 1.0) # Tier 0: Crisp Warm Ivory
	if is_shadow_phasing():
		# Vael Shadow Phase: crisp phantom electric cyan glow
		var sp := 0.5 + 0.5 * sin(_outline_pulse_time * 18.0)
		outline_col = Color(0.24, 0.94, 1.0, 1.0).lerp(Color(0.84, 1.0, 1.0, 1.0), sp * 0.55)
	elif is_overdrive_active or charge_tier >= 4:
		# Tier 4 / Overdrive: Blinding Solar White-Gold (fast pulse)
		var fast_pulse := 0.5 + 0.5 * sin(_outline_pulse_time * 22.0)
		outline_col = Color(1.0, 0.97, 0.68, 1.0).lerp(Color(1.0, 0.82, 0.30, 1.0), (1.0 - fast_pulse) * 0.35)
		outline_col = outline_col.lerp(Color(1.0, 1.0, 0.94, 1.0), fast_pulse * 0.45)
	elif charge_tier == 3:
		# Tier 3 (MAX Charge): Intense Molten Crimson-Orange (subtle brightness pulse)
		var pulse := 0.5 + 0.5 * sin(_outline_pulse_time * 12.0)
		outline_col = Color(1.0, 0.28, 0.12, 1.0).lerp(Color(1.0, 0.62, 0.26, 1.0), pulse * 0.45)
	elif charge_tier == 2:
		# Tier 2 (2 Bounces): Blazing Forge Gold
		outline_col = Color(1.0, 0.80, 0.18, 1.0)
	elif charge_tier == 1:
		# Tier 1 (1 Bounce): Vivid Arcane Cyan
		outline_col = Color(0.18, 0.92, 1.0, 1.0)
	_hit_flash_mat.set_shader_parameter("outline_color", outline_col)
	_hit_flash_mat.set_shader_parameter("outline_enabled", 1.0)


func _update_visuals(_delta: float, real_delta: float) -> void:
	_outline_pulse_time += real_delta
	_update_outline_shader()

	if _sprite != null:
		_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(real_delta * 16.0, 0.0, 1.0))
		_sprite.scale = _squash_scale * _base_sprite_scale
		var speed := velocity.length()
		if is_dragging and drag_aim_dir.length_squared() > 0.001:
			_update_facing_from_dir(drag_aim_dir)
		elif _pose_override == "brake_fire" and last_aim_dir.length_squared() > 0.001:
			_update_facing_from_dir(last_aim_dir)
		elif speed > 18.0:
			_update_facing_from_dir(velocity)
		elif last_aim_dir.length_squared() > 0.001:
			_update_facing_from_dir(last_aim_dir)
		_sprite.flip_h = _facing_flip_h
		_sprite.rotation = 0.0
		if invuln_timer > 0.0:
			_sprite.modulate = Color(1.0, 1.0, 1.0, 0.35 if int(Time.get_ticks_msec() / 55) % 2 == 0 else 1.0)
		elif is_shadow_phasing():
			_sprite.modulate = Color(0.72, 0.96, 1.0, 0.74)
		else:
			_sprite.modulate = Color.WHITE

		if _has_sprite_frames:
			var base_desired := _pose_override if _pose_override != "" else ("flight_dash" if (speed > 42.0 and not is_focus_active) else "idle_focus")
			var desired := _resolve_hero_anim(base_desired)
			if _sprite.animation != desired and _sprite.sprite_frames.has_animation(desired):
				var keep_frame := (_pose_override == "" and _sprite.animation.begins_with(base_desired + "_"))
				var prev_f := _sprite.frame
				var prev_p := _sprite.frame_progress
				_sprite.play(desired)
				if keep_frame:
					var cnt := _sprite.sprite_frames.get_frame_count(desired)
					if cnt > 0:
						_sprite.set_frame_and_progress(prev_f % cnt, prev_p)

		# Kinetic afterimage ghosts during high-speed Tier 2+ / Overdrive ricochets!
		if _afterimage_cd > 0.0:
			_afterimage_cd = maxf(0.0, _afterimage_cd - real_delta)
		if (charge_tier >= 2 or is_overdrive_active or is_shadow_phasing()) and speed > 170.0 and not is_focus_active and _afterimage_cd <= 0.0:
			_afterimage_cd = 0.048
			_spawn_dash_afterimage()

	# Update dynamic charge trail Line2D
	if _trail != null:
		if velocity.length() > 30.0:
			_trail_points.append(global_position)
		elif _trail_points.size() > 0:
			_trail_points.remove_at(0)

		var max_pts := 8 + charge_tier * 5
		while _trail_points.size() > max_pts:
			_trail_points.remove_at(0)

		_trail.points = _trail_points
		_trail.width = 4.0 + float(charge_tier) * 2.8
		if _trail_gradient != null and _last_trail_tier != charge_tier:
			_last_trail_tier = charge_tier
			var col := _get_tier_color(charge_tier)
			_trail_gradient.colors = PackedColorArray([
				Color(col.r, col.g, col.b, 0.0),
				Color(col.r, col.g, col.b, 0.35 + float(charge_tier) * 0.16),
				Color(1.0, 1.0, 1.0, 0.55 + float(charge_tier) * 0.12),
			])

	if not _has_sprite_frames or _oath_stacks > 0 or _overblood_bonus > 0.0:
		queue_redraw()


func _draw() -> void:
	# Subtle dark elliptical ground shadow beneath the hero (rendered behind AnimatedSprite2D)
	draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 11.5, Color(0.02, 0.015, 0.025, 0.55))
	draw_set_transform(Vector2.ZERO)

	if _overblood_bonus > 0.0:
		draw_arc(Vector2.ZERO, PLAYER_RADIUS + 4.5, 0.0, TAU, 20, Color(0.98, 0.24, 0.36, 0.85), 1.6)
	if _oath_stacks > 0:
		for oi in range(_oath_stacks):
			var oang := _elapsed_time * 3.8 + float(oi) * (TAU / float(_oath_stacks))
			var opos := Vector2.from_angle(oang) * (PLAYER_RADIUS + 6.5)
			draw_circle(opos, 2.4, Color(1.0, 0.84, 0.32, 0.95))

	# Clean fallback hero glyph ONLY if SpriteLibrary sprites are not loaded yet
	if _has_sprite_frames:
		return
	var col := hero_data.accent_color if hero_data != null else Color(0.25, 0.90, 1.0)
	var sec := hero_data.secondary_color if hero_data != null else Color(1.0, 0.85, 0.28)
	draw_circle(Vector2.ZERO, PLAYER_RADIUS, Color(0.05, 0.06, 0.10))
	draw_circle(Vector2.ZERO, PLAYER_RADIUS - 1.5, col)
	draw_circle(Vector2(0, -2), 5.0, sec)
	draw_circle(Vector2(-3, -2), 1.5, Color(0.06, 0.08, 0.14))
	draw_circle(Vector2(3, -2), 1.5, Color(0.06, 0.08, 0.14))


func _spawn_dash_afterimage() -> void:
	if _sprite == null or _sprite.sprite_frames == null or not is_inside_tree():
		return
	var tex: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if tex == null:
		return
	var parent_root := _get_entities_container()
	if parent_root == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.global_position = global_position
	ghost.scale = _sprite.scale
	ghost.flip_h = _sprite.flip_h
	ghost.rotation = _sprite.rotation
	ghost.z_index = z_index - 2
	var col := _get_tier_color(charge_tier)
	ghost.modulate = Color(col.r, col.g, col.b, 0.42)
	parent_root.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.14)
	tw.parallel().tween_property(ghost, "scale", _sprite.scale * 0.86, 0.14)
	tw.tween_callback(ghost.queue_free)


func _get_tier_color(tier: int) -> Color:
	if tier <= 0:
		return hero_data.accent_color if hero_data != null else Color(0.32, 0.90, 1.0)
	if tier == 1:
		return Color(0.32, 0.94, 1.0)
	if tier == 2:
		return Color(1.0, 0.84, 0.25)
	if tier == 3:
		return Color(1.0, 0.48, 0.22)
	return Color(1.0, 0.95, 0.65)


func _find_arena() -> Node:
	var tree := get_tree()
	if tree != null:
		var grp := tree.get_first_node_in_group("arena")
		if grp != null:
			return grp
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Sector1Dungeon")


func _get_entities_container() -> Node:
	var scene := get_tree().current_scene
	if scene != null:
		var entities := scene.get_node_or_null("Entities")
		if entities != null:
			return entities
		return scene
	return get_tree().root
