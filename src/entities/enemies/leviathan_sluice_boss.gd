class_name LeviathanSluiceBoss
extends BaseEnemy

## F10 Sector 2 Boss: Ao-Run, Jade Water-Dragon
## Multi-segment articulated eastern sea dragon with 4 trailing armored body coils
## and a glowing cyan Dragon Pearl weak-spot tail core!

enum DragonState {
	SLITHER,
	SPIRAL_TORRENT,
	BEAM_TELEGRAPH,
	BEAM_SWEEP,
	COIL_DIVE,
	PEARL_RECHARGE,
}

const SEGMENT_SPACING := 24.0
const NUM_SEGMENTS := 4
const SLITHER_SPEED := 72.0
const DIVE_SPEED := 190.0

var _phase: int = 1
var _state: DragonState = DragonState.SLITHER
var _state_timer: float = 1.4
var _state_duration: float = 1.4
var _pattern_idx: int = 0
var _spiral_angle: float = 0.0
var _shot_accum: float = 0.0
var _beam_angles: Array[float] = [-0.55, 0.55]
var _beam_hit_cd: float = 0.0
var _pillar_refresh_timer: float = 12.0

var _path_history: Array[Vector2] = []
var _body_segments: Array[_DragonSegment] = []
var _tail_core: _DragonTailCore = null
var _summoned_cranes: Array[BaseEnemy] = []


func _configure_stats() -> void:
	enemy_id = "leviathan_sluice"
	display_name = "AO-RUN, JADE WATER-DRAGON"
	is_boss = true
	has_front_shield = true
	shield_arc_dot = 0.55
	boss_posture_max = 6.8
	rotate_sprite_to_facing = true
	collision_radius = 36.0
	var endless_extra := float(maxi(0, wave_number - 10)) * 460.0
	max_hp = 3350.0 + endless_extra
	move_speed = SLITHER_SPEED
	xp_value = 260.0
	shard_value = 68
	contact_damage = 1
	knockback_resistance = 0.94
	rear_crit_multiplier = 2.05
	guaranteed_fusion_core = true
	guaranteed_grimoires = 2
	drop_heal_chance = 1.0
	death_burst_color = Color(0.24, 0.94, 0.88)


func _on_spawn_ready() -> void:
	facing_dir = Vector2.DOWN
	_phase = 1
	_enter_state(DragonState.SLITHER, 1.6)
	_emit_boss_hp(true)
	_spawn_dragon_segments()
	if AudioManager != null and AudioManager.has_method("play_boss_roar"):
		AudioManager.play_boss_roar(0.84)
	if RunManager != null and RunManager.has_signal("boss_banner_requested"):
		RunManager.boss_banner_requested.emit("AO-RUN, JADE WATER-DRAGON", "Celestial Sovereign of the Sunken Temple", Color(0.28, 0.98, 0.92))
	if VFXManager != null:
		VFXManager.spawn_shockwave_ring(global_position, 150.0, Color(0.26, 0.96, 0.92), 0.45, 0.0, false)


func _enter_state(st: DragonState, dur: float) -> void:
	_state = st
	_state_duration = maxf(dur, 0.05)
	_state_timer = _state_duration


func _emit_boss_hp(active: bool) -> void:
	if RunManager != null and RunManager.has_signal("boss_hp_changed"):
		RunManager.boss_hp_changed.emit(display_name, hp, max_hp, active)


func _spawn_dragon_segments() -> void:
	var root := get_entities_root()
	if root == null:
		return
	for i in range(60):
		_path_history.append(global_position + Vector2(0.0, -float(i) * 4.0))

	for i in range(NUM_SEGMENTS):
		var seg := _DragonSegment.new()
		seg.head_boss = self
		seg.segment_index = i
		seg.setup_context(_arena_ref, root, get_player(), wave_number)
		seg.global_position = global_position + Vector2(0.0, -float(i + 1) * SEGMENT_SPACING)
		root.add_child(seg)
		_body_segments.append(seg)

	_tail_core = _DragonTailCore.new()
	_tail_core.head_boss = self
	_tail_core.setup_context(_arena_ref, root, get_player(), wave_number)
	_tail_core.global_position = global_position + Vector2(0.0, -float(NUM_SEGMENTS + 1) * SEGMENT_SPACING)
	root.add_child(_tail_core)


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	_emit_boss_hp(true)
	if _phase == 1 and hp <= max_hp * 0.58 and hp > 0.0:
		_phase = 2
		display_name = "AO-RUN • ABYSSAL TYPHOON"
		move_speed = 92.0
		boss_posture_damage = 0.0
		_emit_boss_hp(true)
		_summon_cranes(3)
		if AudioManager != null and AudioManager.has_method("play_boss_roar"):
			AudioManager.play_boss_roar(0.72)
		if VFXManager != null:
			VFXManager.spawn_shockwave_ring(global_position, 175.0, Color(0.28, 1.0, 0.92), 0.45, 0.0, true)


func _tick_ai(delta: float, player: Node2D) -> void:
	_state_timer -= delta
	if _beam_hit_cd > 0.0:
		_beam_hit_cd = maxf(0.0, _beam_hit_cd - delta)
	_pillar_refresh_timer -= delta
	if _pillar_refresh_timer <= 0.0:
		_pillar_refresh_timer = 12.5
		if _arena_ref != null and _arena_ref.has_method("spawn_temp_bumper"):
			_arena_ref.call("spawn_temp_bumper", Vector2(72.0, 290.0), 11.0)
			_arena_ref.call("spawn_temp_bumper", Vector2(288.0, 290.0), 11.0)

	var cadence := get_depth_cadence_multiplier()
	var bspd := 136.0 * get_depth_bullet_speed_multiplier()
	set_attack_anim(_state == DragonState.BEAM_SWEEP or _state == DragonState.COIL_DIVE)

	match _state:
		DragonState.SLITHER:
			var target := Vector2(180.0 + sin(_age * 1.4) * 95.0, 170.0 + cos(_age * 0.9) * 55.0)
			var to_t := target - global_position
			if to_t.length_squared() > 4.0:
				rotate_facing_toward(to_t.normalized(), 2.4, delta)
			velocity = facing_dir * get_effective_speed()
			if _state_timer <= 0.0:
				_pattern_idx = (_pattern_idx + 1) % 3
				if _pattern_idx == 0:
					_shot_accum = 0.0
					_enter_state(DragonState.SPIRAL_TORRENT, 2.3 * cadence)
				elif _pattern_idx == 1:
					_enter_state(DragonState.BEAM_TELEGRAPH, 1.05 * cadence)
				else:
					_enter_state(DragonState.COIL_DIVE, 2.6)

		DragonState.SPIRAL_TORRENT:
			velocity = facing_dir * (get_effective_speed() * 0.65)
			_spiral_angle += 2.6 * delta
			_shot_accum += delta
			if _shot_accum >= 0.24 * cadence:
				_shot_accum = 0.0
				var arms := 5 if _phase == 2 else 4
				for i in range(arms):
					var d := Vector2.from_angle(_spiral_angle + float(i) * (TAU / float(arms)))
					spawn_bullet(global_position + d * (collision_radius + 4.0), d * bspd, "enemy_orb", 1)
			if _state_timer <= 0.0:
				_enter_state(DragonState.SLITHER, 1.3)

		DragonState.BEAM_TELEGRAPH:
			velocity = (Vector2(180.0, 138.0) - global_position) * 2.5
			facing_dir = facing_dir.lerp(Vector2.DOWN, minf(1.0, delta * 5.0)).normalized()
			if _state_timer <= 0.0:
				_beam_angles = [-0.62, 0.62]
				_enter_state(DragonState.BEAM_SWEEP, 1.45)

		DragonState.BEAM_SWEEP:
			velocity = Vector2.ZERO
			var t := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
			var ang := lerpf(0.75, 0.14, t)
			_beam_angles = [-ang, ang]
			if player != null and _beam_hit_cd <= 0.0:
				for side_ang in _beam_angles:
					var bdir := Vector2.DOWN.rotated(side_ang)
					var p0 := global_position + bdir * 20.0
					var p1 := global_position + bdir * 540.0
					var closest := Geometry2D.get_closest_point_to_segment(player.global_position, p0, p1)
					if closest.distance_to(player.global_position) <= 12.0:
						_beam_hit_cd = 0.7
						if player.has_method("take_damage"):
							player.call("take_damage", 1, closest)
						break
			if _state_timer <= 0.0:
				_enter_state(DragonState.PEARL_RECHARGE, 1.35)

		DragonState.COIL_DIVE:
			var dive_target := Vector2(180.0 + sin(_age * 2.8) * 112.0, 290.0 + cos(_age * 1.9) * 165.0)
			var to_d := dive_target - global_position
			if to_d.length_squared() > 4.0:
				rotate_facing_toward(to_d.normalized(), 3.6, delta)
			velocity = facing_dir * DIVE_SPEED
			_shot_accum += delta
			if _shot_accum >= 0.34 * cadence:
				_shot_accum = 0.0
				var side := Vector2(-facing_dir.y, facing_dir.x)
				for s in [-1.0, 1.0]:
					spawn_bullet(global_position + side * s * 22.0, side * s * (bspd * 0.92), "enemy_orb", 1)
			if _state_timer <= 0.0:
				shield_cracked_timer = 1.45
				_force_overheat_crit = true
				_enter_state(DragonState.PEARL_RECHARGE, 1.45)

		DragonState.PEARL_RECHARGE:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)
			if _state_timer <= 0.0:
				_force_overheat_crit = false
				_enter_state(DragonState.SLITHER, 1.45)

	_update_dragon_trail()


func _update_dragon_trail() -> void:
	if _path_history.is_empty() or _path_history[0].distance_to(global_position) >= 4.0:
		_path_history.insert(0, global_position)
		while _path_history.size() > 120:
			_path_history.pop_back()

	for i in range(_body_segments.size()):
		var seg := _body_segments[i]
		if is_instance_valid(seg) and not seg._is_dead:
			var idx := mini((i + 1) * 6, _path_history.size() - 1)
			var target_pos := _path_history[idx]
			var prev_pos := _path_history[maxi(0, idx - 1)]
			seg.global_position = target_pos
			if prev_pos.distance_squared_to(target_pos) > 0.25:
				seg.facing_dir = (prev_pos - target_pos).normalized()

	if is_instance_valid(_tail_core) and not _tail_core._is_dead:
		var tidx := mini((NUM_SEGMENTS + 1) * 6, _path_history.size() - 1)
		var tpos := _path_history[tidx]
		var tprev := _path_history[maxi(0, tidx - 1)]
		_tail_core.global_position = tpos
		if tprev.distance_squared_to(tpos) > 0.25:
			_tail_core.facing_dir = (tprev - tpos).normalized()


func forward_segment_damage(dmg: float, is_crit: bool, source_type: String) -> void:
	if _is_dead:
		return
	hp = maxf(0.0, hp - dmg)
	_on_damaged(dmg, is_crit, source_type)
	if hp <= 0.0:
		_die(is_crit, facing_dir)


func _summon_cranes(count: int) -> void:
	var root := get_entities_root()
	if root == null:
		return
	for i in range(_summoned_cranes.size() - 1, -1, -1):
		if not is_instance_valid(_summoned_cranes[i]) or _summoned_cranes[i]._is_dead:
			_summoned_cranes.remove_at(i)
	for i in range(count):
		if _summoned_cranes.size() >= 4:
			break
		var crane := JadeCrane.new()
		crane.setup_context(_arena_ref, root, get_player(), wave_number)
		crane.global_position = Vector2(64.0 if i % 2 == 0 else 296.0, 140.0)
		root.add_child(crane)
		_summoned_cranes.append(crane)


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	_emit_boss_hp(false)
	if _arena_ref != null and _arena_ref.has_method("clear_temp_bumpers"):
		_arena_ref.call("clear_temp_bumpers")
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b):
			b.queue_free()
	for seg in _body_segments:
		if is_instance_valid(seg):
			seg.queue_free()
	_body_segments.clear()
	if is_instance_valid(_tail_core):
		_tail_core.queue_free()
	_tail_core = null
	for c in _summoned_cranes:
		if is_instance_valid(c) and not c._is_dead:
			c.queue_free()
	_summoned_cranes.clear()


func _draw_custom_overlay(canvas: Node2D) -> void:
	if _state == DragonState.BEAM_TELEGRAPH:
		var prog := 1.0 - clampf(_state_timer / maxf(_state_duration, 0.1), 0.0, 1.0)
		for side_ang in _beam_angles:
			var d := Vector2.DOWN.rotated(side_ang)
			canvas.draw_line(d * 20.0, d * 540.0, Color(0.28, 0.96, 0.90, 0.35 + 0.55 * prog), 2.4)
	elif _state == DragonState.BEAM_SWEEP:
		for side_ang in _beam_angles:
			var d := Vector2.DOWN.rotated(side_ang)
			canvas.draw_line(d * 20.0, d * 540.0, Color(0.20, 0.96, 0.88, 0.85), 14.0)
			canvas.draw_line(d * 20.0, d * 540.0, Color(0.90, 1.0, 1.0, 0.96), 5.5)
	elif _state == DragonState.PEARL_RECHARGE:
		canvas.draw_arc(Vector2.ZERO, collision_radius + 10.0, 0.0, TAU, 28, Color(0.32, 0.98, 0.94, 0.90), 2.8)


class _DragonSegment extends BaseEnemy:
	var head_boss: LeviathanSluiceBoss = null
	var segment_index: int = 0
	var _seg_sprite: Sprite2D = null

	func _configure_stats() -> void:
		enemy_id = "jade_crane" # placeholder id before visual swap
		display_name = "Dragon Coil"
		is_bumper = true
		rotate_sprite_to_facing = true
		collision_radius = 17.0
		max_hp = 99999.0
		xp_value = 0.0
		shard_value = 0
		contact_damage = 1
		knockback_resistance = 1.0

	func _on_spawn_ready() -> void:
		if _sprite != null:
			_sprite.visible = false
		_seg_sprite = Sprite2D.new()
		_seg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_seg_sprite.scale = Vector2(0.45, 0.45)
		var lib: Script = load("res://src/resources/sprite_library.gd")
		if lib != null:
			_seg_sprite.texture = lib.call("get_tile_frame", "leviathan_segment", 0)
		add_child(_seg_sprite)

	func _tick_ai(_delta: float, _player: Node2D) -> void:
		velocity = Vector2.ZERO
		if _seg_sprite != null:
			_seg_sprite.rotation = facing_dir.angle()

	func take_hit(damage: float, hit_dir: Vector2, source_type: String = "weapon", can_crack_shield: bool = false, knockback: float = 0.0, charge_tier: int = 0, is_bank_shot: bool = false) -> Dictionary:
		if is_instance_valid(head_boss) and not head_boss._is_dead:
			var pass_dmg := damage * (0.75 if is_bank_shot else 0.50)
			head_boss.forward_segment_damage(pass_dmg, is_bank_shot, source_type)
			if VFXManager != null:
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -14.0), "%d" % int(round(pass_dmg)), Color(0.45, 0.96, 0.92), is_bank_shot)
			_hit_squash = Vector2(1.2, 0.82)
		return {"blocked": false, "crit": false, "killed": false, "actual_damage": damage * 0.5}


class _DragonTailCore extends BaseEnemy:
	var head_boss: LeviathanSluiceBoss = null
	var _tail_sprite: Sprite2D = null

	func _configure_stats() -> void:
		enemy_id = "jade_crane"
		display_name = "Dragon Pearl Tail"
		rotate_sprite_to_facing = true
		collision_radius = 16.0
		max_hp = 99999.0
		xp_value = 0.0
		shard_value = 0
		contact_damage = 0
		knockback_resistance = 1.0

	func _on_spawn_ready() -> void:
		if _sprite != null:
			_sprite.visible = false
		_tail_sprite = Sprite2D.new()
		_tail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tail_sprite.scale = Vector2(0.48, 0.48)
		var lib: Script = load("res://src/resources/sprite_library.gd")
		if lib != null:
			_tail_sprite.texture = lib.call("get_tile_frame", "leviathan_tail_core", 0)
		add_child(_tail_sprite)

	func _tick_ai(_delta: float, _player: Node2D) -> void:
		velocity = Vector2.ZERO
		if _tail_sprite != null:
			_tail_sprite.rotation = facing_dir.angle()

	func take_hit(damage: float, hit_dir: Vector2, source_type: String = "weapon", can_crack_shield: bool = false, knockback: float = 0.0, charge_tier: int = 0, is_bank_shot: bool = false) -> Dictionary:
		if is_instance_valid(head_boss) and not head_boss._is_dead:
			var mult := 2.0 * (1.25 if is_bank_shot else 1.0)
			var pass_dmg := damage * mult
			head_boss.forward_segment_damage(pass_dmg, true, source_type)
			if VFXManager != null:
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -16.0), "PEARL %d!" % int(round(pass_dmg)), Color(0.28, 1.0, 0.96), true)
				VFXManager.spawn_burst(global_position, Color(0.28, 1.0, 0.96), 10, 150.0, Vector2.ZERO, 360.0)
			_hit_squash = Vector2(1.28, 0.78)
		return {"blocked": false, "crit": true, "killed": false, "actual_damage": damage * 2.0}
