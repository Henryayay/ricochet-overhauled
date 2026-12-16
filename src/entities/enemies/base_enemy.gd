class_name BaseEnemy
extends CharacterBody2D

signal enemy_died(enemy: BaseEnemy, world_pos: Vector2, was_bank_kill: bool)

const ARENA_MIN := Vector2(28.0, 56.0)
const ARENA_MAX := Vector2(332.0, 612.0)
const RAM_SAFE_SPEED := 210.0

var enemy_id: String = "shadow_bat"
var display_name: String = "Monster"
var is_swarmer: bool = false
var is_spiked: bool = false
var is_bumper: bool = false
var is_boss: bool = false
var is_elite: bool = false
var elite_affix: String = ""
var elite_affixes: Array[String] = []
var has_front_shield: bool = false
var shield_arc_dot: float = 0.65
var shield_cracked_timer: float = 0.0
var _shield_hits: int = 0
var boss_posture_max: float = 5.5
var boss_posture_damage: float = 0.0
var boss_aegis_shield_mult: float = 1.0
var _perilous_flash_timer: float = 0.0
var _perilous_flash_max: float = 0.42
var _boss_guard_callout_cd: float = 0.0

var hp: float = 30.0
var max_hp: float = 30.0
var move_speed: float = 65.0
var facing_dir: Vector2 = Vector2.DOWN

# Clean on-enemy status effects (ZERO floor circles!)
var bleed_stacks: int = 0
var bleed_timer: float = 0.0
var _bleed_tick_accum: float = 0.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var _burn_tick_accum: float = 0.0
var chill_timer: float = 0.0
var chill_slow_ratio: float = 0.0
var brittle_amp: float = 0.0
var mark_stacks: int = 0
var mark_timer: float = 0.0
var stun_timer: float = 0.0
var soak_timer: float = 0.0
var calcify_timer: float = 0.0
var calcify_slow_ratio: float = 0.0
var _water_check_accum: float = 0.0
var _wall_slam_cd: float = 0.0

# Elite affix runtime state
var _armor_intact: bool = false
var _teleport_timer: float = 4.5
var _teleport_hp_threshold: float = 0.65
var _is_enraged: bool = false
var _enrage_spark_accum: float = 0.0
var _volley_timer: float = 3.4

var xp_value: float = 10.0
var shard_value: int = 3
var contact_damage: int = 1

var wave_number: int = 1
var collision_radius: float = 12.0
var rotate_sprite_to_facing: bool = false
var rear_crit_multiplier: float = 1.5
var knockback_resistance: float = 0.0
var guaranteed_fusion_core: bool = false
var fusion_core_drop_chance: float = 0.0
var guaranteed_grimoires: int = 0
var drop_heal_chance: float = 0.0
var death_burst_color: Color = Color(0.75, 0.45, 0.95)

var _arena_ref: Node = null
var _entities_root: Node = null
var _player_ref: Node2D = null
var _sprite: AnimatedSprite2D = null
var _overlay: EnemyOverlayDrawer = null

static var _sprite_lib_script: Script = null
static var _shared_flash_material: ShaderMaterial = null
static var _flash_material_checked: bool = false

var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_flash_timer: float = 0.0
var _hit_squash: Vector2 = Vector2.ONE
var _base_sprite_scale: float = 0.5
var _attack_anim_active: bool = false
var _spawn_grace: float = 0.38
var _age: float = 0.0
var _is_dead: bool = false
var _bumper_flash_timer: float = 0.0
var _force_overheat_crit: bool = false


class EnemyOverlayDrawer extends Node2D:
	var owner_enemy: BaseEnemy = null

	func _draw() -> void:
		if owner_enemy != null and is_instance_valid(owner_enemy):
			owner_enemy._draw_overlay(self)


static func get_depth_hp_scale(wave: int) -> float:
	if wave <= 1:
		return 1.0
	if wave == 2:
		return 1.12
	if wave == 3:
		return 1.28
	if wave == 4:
		return 1.50
	if wave == 5:
		return 1.75
	return 1.0 + float(wave - 1) * 0.20 + pow(float(maxi(0, wave - 3)), 1.42) * 0.09


func setup_context(arena: Node, entities_root: Node, player: Node, p_wave: int = 1) -> void:
	_arena_ref = arena
	_entities_root = entities_root
	if player is Node2D:
		_player_ref = player
	wave_number = maxi(p_wave, 1)


func get_depth_cadence_multiplier() -> float:
	var mult := maxf(0.65, 1.0 - float(maxi(wave_number - 5, 0)) * 0.024)
	if RunManager != null and RunManager.active_floor_event == "blood_moon":
		mult *= 0.85
	return maxf(0.55, mult)


func get_depth_bullet_speed_multiplier() -> float:
	return minf(1.25, 1.0 + float(maxi(wave_number - 5, 0)) * 0.017)


func has_affix(affix_name: String) -> bool:
	return elite_affix == affix_name or elite_affixes.has(affix_name)


func make_elite(affix: String = "", secondary_affix: String = "") -> void:
	is_elite = true
	elite_affixes.clear()
	if affix != "":
		elite_affixes.append(affix)
	if secondary_affix != "" and secondary_affix != affix:
		elite_affixes.append(secondary_affix)
	elite_affix = elite_affixes[0] if not elite_affixes.is_empty() else ""

	guaranteed_fusion_core = false
	fusion_core_drop_chance = 0.15
	max_hp *= 1.65
	var cadence := get_depth_cadence_multiplier()
	if has_affix("armored"):
		max_hp *= 1.35
		_armor_intact = true
	if has_affix("teleporter"):
		_teleport_timer = 4.5 * cadence
		_teleport_hp_threshold = 0.65
	if has_affix("bullet_wall"):
		_volley_timer = 3.0 * cadence
	hp = max_hp
	xp_value *= 1.75
	shard_value = maxi(1, int(round(float(shard_value) * 2.0)))
	scale = Vector2(1.18, 1.18)


func _ready() -> void:
	_configure_stats()
	var depth_scale := get_depth_hp_scale(wave_number)
	if is_boss:
		depth_scale = 1.0 + (depth_scale - 1.0) * 0.55
	max_hp *= depth_scale
	hp = max_hp
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	collision_layer = 0
	set_collision_layer_value(2, true) # Layer 2: Enemies
	collision_mask = 0
	set_collision_mask_value(1, true) # Layer 1: Walls
	add_to_group("enemies")
	if is_bumper:
		add_to_group("bumper")

	_build_collision_shape()
	_build_visuals()
	_on_spawn_ready()


func _configure_stats() -> void:
	# Override in subclasses before collision/visual creation
	pass


func _on_spawn_ready() -> void:
	# Override in subclasses for initial timers or boss signals
	pass


func _build_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			return
	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = collision_radius
	shape_node.shape = circle
	add_child(shape_node)


func _build_visuals() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "AnimatedSprite2D"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sprite_lib_script == null and ResourceLoader.exists("res://src/resources/sprite_library.gd"):
		_sprite_lib_script = load("res://src/resources/sprite_library.gd")
	if _sprite_lib_script != null:
		var frames: Variant = _sprite_lib_script.call("get_enemy_frames", enemy_id)
		if frames is SpriteFrames:
			_sprite.sprite_frames = frames
			if _sprite_lib_script.has_method("get_enemy_base_scale"):
				_base_sprite_scale = float(_sprite_lib_script.call("get_enemy_base_scale", enemy_id))
			_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
			if frames.has_animation("idle"):
				_sprite.play("idle")
	if _sprite.sprite_frames == null:
		_base_sprite_scale = 1.0
		_sprite.sprite_frames = _make_fallback_frames()
		_sprite.play("idle")

	if not _flash_material_checked:
		_flash_material_checked = true
		if ResourceLoader.exists("res://src/vfx/hit_flash.gdshader"):
			var shader := load("res://src/vfx/hit_flash.gdshader")
			if shader is Shader:
				_shared_flash_material = ShaderMaterial.new()
				_shared_flash_material.shader = shader
				_shared_flash_material.set_shader_parameter("flash_amount", 1.0)

	add_child(_sprite)

	_overlay = EnemyOverlayDrawer.new()
	_overlay.name = "OverlayDrawer"
	_overlay.owner_enemy = self
	_overlay.z_index = 2
	add_child(_overlay)
	z_index = 4 if is_boss else 3
	queue_redraw()


func _make_fallback_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if not frames.has_animation("idle"):
		frames.add_animation("idle")
	var sz := int(clampf(collision_radius * 2.2, 18.0, 64.0))
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var rad := sz * 0.44
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d <= rad:
				img.set_pixel(x, y, death_burst_color)
			elif d <= rad + 1.2:
				img.set_pixel(x, y, Color(0.05, 0.05, 0.09, 1.0))
	frames.add_frame("idle", ImageTexture.create_from_image(img))
	return frames


func _set_flash_amount(val: float) -> void:
	if _sprite == null:
		return
	if val > 0.5 and _shared_flash_material != null:
		if _sprite.material != _shared_flash_material:
			_sprite.material = _shared_flash_material
	elif _sprite.material != null:
		_sprite.material = null


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_age += delta
	var was_spawning := _spawn_grace > 0.0
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(0.0, _spawn_grace - delta)
	if was_spawning:
		queue_redraw()

	if shield_cracked_timer > 0.0:
		shield_cracked_timer = maxf(0.0, shield_cracked_timer - delta)
		if shield_cracked_timer <= 0.0:
			_force_overheat_crit = false
	elif is_boss and boss_posture_damage > 0.0:
		boss_posture_damage = maxf(0.0, boss_posture_damage - 0.42 * delta)

	if _perilous_flash_timer > 0.0:
		_perilous_flash_timer = maxf(0.0, _perilous_flash_timer - delta)
	if _boss_guard_callout_cd > 0.0:
		_boss_guard_callout_cd = maxf(0.0, _boss_guard_callout_cd - delta)

	if chill_timer > 0.0:
		chill_timer = maxf(0.0, chill_timer - delta)
		if chill_timer <= 0.0:
			chill_slow_ratio = 0.0
			brittle_amp = 0.0

	if mark_timer > 0.0:
		mark_timer = maxf(0.0, mark_timer - delta)
		if mark_timer <= 0.0:
			mark_stacks = 0

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if soak_timer > 0.0:
		soak_timer = maxf(0.0, soak_timer - delta)
	if calcify_timer > 0.0:
		calcify_timer = maxf(0.0, calcify_timer - delta)
		if calcify_timer <= 0.0:
			calcify_slow_ratio = 0.0
	if _wall_slam_cd > 0.0:
		_wall_slam_cd = maxf(0.0, _wall_slam_cd - delta)

	_water_check_accum += delta
	if _water_check_accum >= 0.22:
		_water_check_accum = 0.0
		if _arena_ref != null and _arena_ref.has_method("is_point_in_water") and bool(_arena_ref.call("is_point_in_water", global_position)):
			soak_timer = maxf(soak_timer, 0.85)

	_tick_damage_statuses(delta)
	if _is_dead:
		return

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		_set_flash_amount(1.0 if _hit_flash_timer > 0.0 else 0.0)

	if _bumper_flash_timer > 0.0:
		_bumper_flash_timer = maxf(0.0, _bumper_flash_timer - delta)

	_hit_squash = _hit_squash.lerp(Vector2.ONE, minf(1.0, delta * 16.0))
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 520.0 * delta)

	var player := get_player()
	if _spawn_grace <= 0.0 and stun_timer <= 0.0:
		_tick_ai(delta, player)
		if is_elite and elite_affix != "":
			_tick_elite_affix(delta, player)
	else:
		velocity = Vector2.ZERO

	var pre_kb := _knockback_vel.length()
	velocity += _knockback_vel
	move_and_slide()
	if pre_kb >= 145.0 and is_hit_wall() and _wall_slam_cd <= 0.0:
		_wall_slam_cd = 0.45
		_trigger_wall_slam_crush(pre_kb)
	if _arena_ref != null and _arena_ref.has_method("clamp_point_inside_arena"):
		global_position = _arena_ref.call("clamp_point_inside_arena", global_position, maxf(collision_radius - 1.5, 6.0))
	else:
		global_position = global_position.clamp(ARENA_MIN, ARENA_MAX)

	_update_visual_state()

	if _spawn_grace <= 0.0 and player != null:
		_check_player_contact(player)

	if _overlay != null:
		_overlay.queue_redraw()


func _tick_ai(_delta: float, _player: Node2D) -> void:
	# Override in subclasses
	velocity = Vector2.ZERO


func _update_visual_state() -> void:
	if _sprite == null:
		return

	var spawn_scale := 1.0
	if _spawn_grace > 0.0:
		var t := 1.0 - (_spawn_grace / 0.38)
		spawn_scale = lerpf(0.35, 1.0, clampf(t, 0.0, 1.0))
	_sprite.scale = _hit_squash * spawn_scale * _base_sprite_scale

	if rotate_sprite_to_facing and facing_dir.length_squared() > 0.001:
		_sprite.rotation = facing_dir.angle()
	else:
		_sprite.rotation = 0.0

	if _bumper_flash_timer > 0.0:
		_sprite.modulate = Color(0.68, 1.0, 1.0, 1.0)
	elif _is_enraged:
		_sprite.modulate = Color(1.0, 0.44, 0.36, 1.0)
	elif chill_timer > 0.0:
		_sprite.modulate = Color(0.62, 0.90, 1.0, 1.0)
	elif soak_timer > 0.0:
		_sprite.modulate = Color(0.56, 0.92, 0.96, 1.0)
	elif calcify_timer > 0.0:
		_sprite.modulate = Color(0.88, 0.80, 0.62, 1.0)
	elif burn_timer > 0.0:
		_sprite.modulate = Color(1.0, 0.78, 0.56, 1.0)
	elif is_elite:
		_sprite.modulate = Color(1.0, 0.94, 0.74, 1.0)
	else:
		_sprite.modulate = Color.WHITE


func _check_player_contact(player: Node2D) -> void:
	if contact_damage <= 0:
		return
	var dist := global_position.distance_to(player.global_position)
	if dist > collision_radius + 11.5:
		return

	var player_speed: float = 0.0
	if player is CharacterBody2D:
		player_speed = (player as CharacterBody2D).velocity.length()
	elif "velocity" in player:
		player_speed = Vector2(player.get("velocity")).length()

	# Spiked enemies ALWAYS hurt the player; standard enemies hurt when player is below safe ram speed
	if is_spiked or player_speed < RAM_SAFE_SPEED:
		if player.has_method("take_damage"):
			player.call("take_damage", contact_damage, global_position)


func get_player() -> Node2D:
	if _player_ref != null and is_instance_valid(_player_ref):
		return _player_ref
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree == null:
		return null
	var p := tree.get_first_node_in_group("player")
	if p is Node2D:
		_player_ref = p
	return _player_ref


func get_entities_root() -> Node:
	if _entities_root != null and is_instance_valid(_entities_root):
		return _entities_root
	return get_parent()


func get_effective_speed() -> float:
	var spd := move_speed
	if RunManager != null and RunManager.active_floor_event == "blood_moon":
		spd *= 1.18
	if _is_enraged:
		spd *= 1.45
	if chill_timer > 0.0:
		spd *= (1.0 - clampf(chill_slow_ratio, 0.0, 0.75))
	if calcify_timer > 0.0:
		spd *= (1.0 - clampf(calcify_slow_ratio, 0.0, 0.55))
	return spd


func is_bleeding() -> bool:
	return bleed_timer > 0.0 and bleed_stacks > 0


func is_burning() -> bool:
	return burn_timer > 0.0 and burn_dps > 0.0


func is_chilled() -> bool:
	return chill_timer > 0.0


func is_marked() -> bool:
	return mark_timer > 0.0 and mark_stacks > 0


func is_stunned() -> bool:
	return stun_timer > 0.0


func is_soaked() -> bool:
	return soak_timer > 0.0


func is_calcified() -> bool:
	return calcify_timer > 0.0


func count_active_statuses() -> int:
	var cnt := 0
	if bleed_timer > 0.0 and bleed_stacks > 0:
		cnt += 1
	if burn_timer > 0.0 and burn_dps > 0.0:
		cnt += 1
	if chill_timer > 0.0:
		cnt += 1
	if soak_timer > 0.0:
		cnt += 1
	if calcify_timer > 0.0:
		cnt += 1
	if mark_timer > 0.0 and mark_stacks > 0:
		cnt += 1
	return cnt


func apply_soak(duration: float = 4.5) -> void:
	if _is_dead:
		return
	soak_timer = maxf(soak_timer, duration)


func apply_calcify(duration: float = 4.0, slow_ratio: float = 0.20) -> void:
	if _is_dead:
		return
	calcify_timer = maxf(calcify_timer, duration)
	calcify_slow_ratio = maxf(calcify_slow_ratio, clampf(slow_ratio, 0.0, 0.55))


func _trigger_wall_slam_crush(kb_speed: float) -> void:
	if _is_dead:
		return
	var seal_lv := RunManager.get_rune_level("sandstone_seal") if RunManager != null and RunManager.has_method("get_rune_level") else 0
	var mason_bonus := MetaManager.get_wall_slam_bonus() if MetaManager != null and MetaManager.has_method("get_wall_slam_bonus") else 0.0
	var abyss_tier := RunManager.get_aspect_tier("abyss") if RunManager != null and RunManager.has_method("get_aspect_tier") else 0
	if seal_lv <= 0 and mason_bonus <= 0.0 and abyss_tier <= 0 and not (RunManager != null and RunManager.has_fusion("riptide_crusher")) and not (RunManager != null and RunManager.has_fusion("crystalline_tomb")):
		return
	var crush_mult: float = [0.0, 0.30, 0.48, 0.68][clampi(seal_lv, 0, 3)]
	if abyss_tier >= 1:
		crush_mult += RunManager.get_abyss_slam_bonus()
	if RunManager != null and RunManager.has_fusion("riptide_crusher") and soak_timer > 0.0:
		crush_mult += 1.4
	var base_slam := maxf(16.0, kb_speed * 0.14) * (1.0 + crush_mult + mason_bonus)
	if seal_lv >= 3 and not is_boss:
		apply_stun(0.6)
	elif abyss_tier >= 1 and not is_boss:
		apply_stun(0.35)
	take_hit(base_slam, Vector2.ZERO, "wall_slam", true, 0.0, 1, true)
	if not _is_dead and RunManager != null and RunManager.has_fusion("crystalline_tomb") and chill_timer > 0.0 and calcify_timer > 0.0:
		var tree := get_tree()
		if tree != null:
			for e_var in tree.get_nodes_in_group("enemies"):
				if is_instance_valid(e_var) and e_var != self and e_var is Node2D and (e_var as Node2D).global_position.distance_to(global_position) <= 48.0 and e_var.has_method("take_hit"):
					e_var.call("take_hit", base_slam * 0.75, ((e_var as Node2D).global_position - global_position).normalized(), "shatter", true, 80.0, 1, true)


func _tick_damage_statuses(delta: float) -> void:
	var potency := 1.0
	if RunManager != null and RunManager.has_method("get_status_potency_multiplier"):
		potency = float(RunManager.call("get_status_potency_multiplier"))

	if bleed_timer > 0.0 and bleed_stacks > 0:
		bleed_timer = maxf(0.0, bleed_timer - delta)
		_bleed_tick_accum += delta
		if _bleed_tick_accum >= 0.5:
			_bleed_tick_accum -= 0.5
			var move_mult := 1.5 if velocity.length() > 14.0 else 1.0
			var tick_dmg := float(bleed_stacks) * (3.5 + 1.0 * float(wave_number)) * move_mult * potency
			_apply_status_tick_damage(tick_dmg, Color(0.92, 0.16, 0.22), "bleed")
			if _is_dead:
				return
		if bleed_timer <= 0.0:
			bleed_stacks = 0
			_bleed_tick_accum = 0.0

	if burn_timer > 0.0 and burn_dps > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		_burn_tick_accum += delta
		if _burn_tick_accum >= 0.45:
			_burn_tick_accum -= 0.45
			var tick_dmg := burn_dps * 0.45 * potency
			_apply_status_tick_damage(tick_dmg, Color(1.0, 0.52, 0.16), "burn")
			if _is_dead:
				return
		if burn_timer <= 0.0:
			burn_dps = 0.0
			_burn_tick_accum = 0.0


func _apply_status_tick_damage(dmg: float, col: Color, source_type: String) -> void:
	if _is_dead:
		return
	var actual := maxf(1.0, dmg)
	if chill_timer > 0.0 and brittle_amp > 0.0:
		actual *= (1.0 + brittle_amp)
	if mark_stacks > 0:
		actual *= (1.0 + 0.12 * float(mark_stacks))
	if count_active_statuses() >= 2 and RunManager != null and RunManager.has_method("get_crimson_multi_status_bonus"):
		actual *= (1.0 + float(RunManager.call("get_crimson_multi_status_bonus")))
	hp = maxf(0.0, hp - actual)
	if VFXManager != null:
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(
				global_position + Vector2(randf_range(-7.0, 7.0), -collision_radius - 6.0),
				"%d" % int(round(actual)),
				col,
				false
			)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, col, 3, 68.0, Vector2.UP, 140.0)
	_on_damaged(actual, false, source_type)
	_check_enrage_and_teleport_thresholds()
	if hp <= 0.0:
		_die(false, Vector2.ZERO)


func _tick_elite_affix(delta: float, player: Node2D) -> void:
	var cadence := get_depth_cadence_multiplier()
	if has_affix("teleporter"):
		_teleport_timer -= delta
		if _teleport_timer <= 0.0:
			_teleport_timer = 4.5 * cadence
			_perform_affix_teleport(player)
	if has_affix("enraging") and _is_enraged:
		_enrage_spark_accum += delta
		if _enrage_spark_accum >= 0.28:
			_enrage_spark_accum = 0.0
			if VFXManager != null and VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, Color(1.0, 0.30, 0.14), 3, 72.0, Vector2.UP, 140.0)
	if has_affix("bullet_wall"):
		_volley_timer -= delta
		if _volley_timer <= 0.0 and player != null and is_instance_valid(player):
			_volley_timer = 3.4 * cadence
			var aim := (player.global_position - global_position).normalized()
			if aim.length_squared() < 0.001:
				aim = Vector2.DOWN
			for ang in [-0.28, 0.0, 0.28]:
				var d := aim.rotated(ang)
				spawn_bullet(global_position + d * (collision_radius + 4.0), d * 145.0, "enemy_orb", 1)
			if VFXManager != null and VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, Color(1.0, 0.24, 0.42), 7, 110.0, aim, 95.0)


func _check_enrage_and_teleport_thresholds() -> void:
	if not is_elite or _is_dead or max_hp <= 0.0:
		return
	var ratio := hp / max_hp
	if has_affix("enraging") and not _is_enraged and ratio < 0.50:
		_is_enraged = true
		if VFXManager != null:
			if VFXManager.has_method("spawn_damage_number"):
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 14.0), "ENRAGED!", Color(1.0, 0.30, 0.20), true)
			if VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, Color(1.0, 0.32, 0.14), 14, 155.0, Vector2.ZERO, 360.0)
	if has_affix("teleporter") and ratio <= _teleport_hp_threshold and hp > 0.0:
		_teleport_hp_threshold -= 0.35
		_teleport_timer = 4.5 * get_depth_cadence_multiplier()
		_perform_affix_teleport(get_player())


func _perform_affix_teleport(player: Node2D) -> void:
	if _is_dead:
		return
	var old_pos := global_position
	var player_pos := player.global_position if (player != null and is_instance_valid(player)) else Vector2(180.0, 480.0)
	var dest := old_pos
	if _arena_ref != null and _arena_ref.has_method("get_safe_spawn_point"):
		dest = _arena_ref.call("get_safe_spawn_point", 105.0, player_pos)
	else:
		dest = Vector2(randf_range(54.0, 306.0), randf_range(88.0, 540.0))
	global_position = dest
	if VFXManager != null:
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(old_pos, Color(0.74, 0.38, 1.0), 10, 140.0, Vector2.ZERO, 360.0)
			VFXManager.spawn_burst(dest, Color(0.84, 0.52, 1.0), 12, 150.0, Vector2.ZERO, 360.0)
		if VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(dest + Vector2(0.0, -collision_radius - 12.0), "BLINK!", Color(0.82, 0.54, 1.0), false)


func set_attack_anim(active: bool) -> void:
	if _attack_anim_active == active:
		return
	_attack_anim_active = active
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var target := "attack" if active else "idle"
	if _sprite.sprite_frames.has_animation(target) and _sprite.animation != target:
		_sprite.play(target)


func rotate_facing_toward(target_dir: Vector2, turn_rate_rad: float, delta: float) -> void:
	if target_dir.length_squared() < 0.0001:
		return
	var cur_ang := facing_dir.angle()
	var tgt_ang := target_dir.angle()
	var diff := wrapf(tgt_ang - cur_ang, -PI, PI)
	var step := clampf(diff, -turn_rate_rad * delta, turn_rate_rad * delta)
	facing_dir = Vector2.from_angle(cur_ang + step).normalized()


func spawn_bullet(world_pos: Vector2, vel: Vector2, p_kind: String = "enemy_orb", p_damage: int = 1) -> EnemyBullet:
	var root := get_entities_root()
	if root == null:
		return null
	var scaled_vel := vel * get_depth_bullet_speed_multiplier()
	return EnemyBullet.spawn_into(root, world_pos, scaled_vel, p_kind, p_damage, self)


func trigger_perilous_flash(duration: float = 0.42, pitch: float = 1.0) -> void:
	_perilous_flash_max = maxf(duration, 0.1)
	_perilous_flash_timer = _perilous_flash_max
	if AudioManager != null and AudioManager.has_method("play_perilous_glint"):
		AudioManager.play_perilous_glint(pitch)


func trigger_bumper_flash() -> void:
	_bumper_flash_timer = 0.16
	_hit_squash = Vector2(1.25, 0.8)


func is_hit_wall() -> bool:
	return is_on_wall() or get_slide_collision_count() > 0


func take_hit(
	damage: float,
	hit_dir: Vector2,
	source_type: String = "weapon",
	can_crack_shield: bool = false,
	knockback: float = 0.0,
	charge_tier: int = 0,
	is_bank_shot: bool = false
) -> Dictionary:
	if _is_dead:
		return {"blocked": false, "crit": false, "killed": false, "actual_damage": 0.0, "is_bank_shot": is_bank_shot}

	var incoming_dir := hit_dir
	if incoming_dir.length_squared() < 0.0001:
		var p := get_player()
		if p != null:
			incoming_dir = (global_position - p.global_position).normalized()
		else:
			incoming_dir = Vector2.DOWN
	else:
		incoming_dir = incoming_dir.normalized()

	var is_crit := false
	var mult := 1.0
	var bypass_shield := (source_type == "shatter" or source_type == "bleed" or source_type == "burn" or source_type == "burn_splash")

	# Combined Meta + Deadeye Scope crit stats from RunManager (defensive fallback to MetaManager)
	var total_crit_chance := MetaManager.get_crit_chance()
	var total_crit_dmg_bonus := MetaManager.get_crit_damage_bonus()
	if RunManager != null:
		if RunManager.has_method("get_crit_chance"):
			total_crit_chance = float(RunManager.call("get_crit_chance"))
		if RunManager.has_method("get_crit_damage_bonus"):
			total_crit_dmg_bonus = float(RunManager.call("get_crit_damage_bonus"))

	if has_front_shield and not bypass_shield:
		var fdir := facing_dir.normalized() if facing_dir.length_squared() > 0.0001 else Vector2.DOWN
		var hit_dot := fdir.dot(-incoming_dir)

		if shield_cracked_timer <= 0.0 and hit_dot > shield_arc_dot:
			var shield_pos := global_position + fdir * (collision_radius + 2.0)
			if is_boss:
				var p_gain := 0.35
				if charge_tier >= 3:
					p_gain = 3.20
				elif charge_tier == 2 or can_crack_shield:
					p_gain = 1.95
				elif charge_tier == 1:
					p_gain = 1.05
				if is_bank_shot:
					p_gain += 0.85
				var oath_lv := RunManager.get_rune_level("sunken_oath") if RunManager != null and RunManager.has_method("get_rune_level") else 0
				if oath_lv > 0:
					p_gain *= (1.0 + [0.0, 0.20, 0.32, 0.45][clampi(oath_lv, 0, 3)])
				if RunManager != null and RunManager.has_fusion("trench_guillotine"):
					p_gain *= 1.55
				if MetaManager != null and MetaManager.has_method("get_posture_break_bonus"):
					p_gain *= (1.0 + float(MetaManager.call("get_posture_break_bonus")))
				if charge_tier >= 2 and RunManager != null and RunManager.has_method("get_aspect_tier") and int(RunManager.call("get_aspect_tier", "abyss")) >= 2:
					p_gain *= 1.35
				boss_posture_damage += p_gain
				if boss_posture_damage >= boss_posture_max:
					boss_posture_damage = 0.0
					_shield_hits = 0
					shield_cracked_timer = 2.35
					stun_timer = maxf(stun_timer, 0.72)
					if AudioManager != null:
						if AudioManager.has_method("play_posture_break"):
							AudioManager.play_posture_break()
						elif AudioManager.has_method("play_hit"):
							AudioManager.play_hit(true)
					if VFXManager != null:
						if VFXManager.has_method("trigger_hitstop"):
							VFXManager.trigger_hitstop(0.052)
						if VFXManager.has_method("add_camera_shake"):
							VFXManager.add_camera_shake(0.46, incoming_dir)
						if VFXManager.has_method("spawn_shockwave_ring"):
							VFXManager.spawn_shockwave_ring(global_position, collision_radius + 52.0, Color(1.0, 0.82, 0.24), 0.32, 0.0, false)
						if VFXManager.has_method("spawn_burst"):
							VFXManager.spawn_burst(shield_pos, Color(1.0, 0.80, 0.24), 20, 195.0, fdir, 130.0)
						if VFXManager.has_method("spawn_damage_number"):
							VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 12.0), "POSTURE BROKEN!", Color(1.0, 0.88, 0.26), true)
					mult = 0.85
				else:
					if AudioManager != null and AudioManager.has_method("play_shield_block"):
						AudioManager.play_shield_block()
					if VFXManager != null:
						if VFXManager.has_method("trigger_hitstop"):
							VFXManager.trigger_hitstop(0.014)
						if VFXManager.has_method("spawn_burst"):
							var p_ratio := clampf(boss_posture_damage / maxf(boss_posture_max, 1.0), 0.0, 1.0)
							var spark_c := Color(0.82, 0.86, 0.94).lerp(Color(1.0, 0.56, 0.18), p_ratio)
							VFXManager.spawn_burst(shield_pos, spark_c, 8, 130.0, fdir, 90.0)
						if _boss_guard_callout_cd <= 0.0 and VFXManager.has_method("spawn_damage_number"):
							_boss_guard_callout_cd = 0.45
							VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 8.0), "AEGIS", Color(0.84, 0.86, 0.94), false)
					mult = 0.25
			else:
				_shield_hits += 1
				var trench_cleave := false
				var p_ref := get_player()
				if is_bank_shot and RunManager != null and RunManager.has_fusion("trench_guillotine") and p_ref != null and p_ref.get("_oath_stacks") != null and int(p_ref.get("_oath_stacks")) >= 3:
					trench_cleave = true
				var breaks_guard := can_crack_shield or charge_tier >= 1 or _shield_hits >= 2 or trench_cleave
				if breaks_guard:
					_shield_hits = 0
					shield_cracked_timer = 3.5
					if AudioManager != null:
						if AudioManager.has_method("play_shield_block"):
							AudioManager.play_shield_block()
						if AudioManager.has_method("play_hit"):
							AudioManager.play_hit(true)
					if VFXManager != null:
						if VFXManager.has_method("trigger_hitstop"):
							VFXManager.trigger_hitstop(0.036)
						if VFXManager.has_method("add_camera_shake"):
							VFXManager.add_camera_shake(0.36, incoming_dir)
						if VFXManager.has_method("spawn_burst"):
							VFXManager.spawn_burst(shield_pos, Color(1.0, 0.72, 0.24), 16, 175.0, fdir, 115.0)
						if VFXManager.has_method("spawn_damage_number"):
							VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 10.0), "GUARD BROKEN!", Color(1.0, 0.80, 0.24), true)
					# Shatter deals 65% damage right through and exposes the enemy for 3.5s
					mult = 0.65
				else:
					# Chip damage (35%) + sparks instead of frustrating 0-damage brick wall
					if AudioManager != null and AudioManager.has_method("play_shield_block"):
						AudioManager.play_shield_block()
					if VFXManager != null:
						if VFXManager.has_method("trigger_hitstop"):
							VFXManager.trigger_hitstop(0.018)
						if VFXManager.has_method("spawn_burst"):
							VFXManager.spawn_burst(shield_pos, Color(0.82, 0.86, 0.92), 9, 130.0, fdir, 90.0)
						if VFXManager.has_method("spawn_damage_number"):
							VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 8.0), "GUARDED", Color(0.76, 0.80, 0.86), false)
					mult = 0.35
		elif hit_dot < -0.15 or (_force_overheat_crit and shield_cracked_timer > 0.0):
			# Rear / flank weak-spot (or Boss Overheat stun window) crit!
			is_crit = true
			mult = maxf(rear_crit_multiplier, 1.65) + total_crit_dmg_bonus

	# Armored Elite affix: -30% incoming damage until cracked by charged hit / shield-crack / Iron Spurs!
	if is_elite and has_affix("armored") and _armor_intact:
		var has_iron_spurs := false
		if RunManager != null and RunManager.has_method("get_trait_level"):
			has_iron_spurs = int(RunManager.call("get_trait_level", "iron_spurs")) > 0
		if charge_tier >= 1 or can_crack_shield or (source_type == "ram" and has_iron_spurs):
			_armor_intact = false
			if VFXManager != null:
				if VFXManager.has_method("spawn_damage_number"):
					VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 14.0), "ARMOR CRACKED!", Color(0.86, 0.92, 1.0), true)
				if VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(global_position, Color(0.82, 0.88, 0.96), 14, 170.0, incoming_dir, 140.0)
				if VFXManager.has_method("trigger_hitstop"):
					VFXManager.trigger_hitstop(0.032)
		else:
			mult *= 0.70

	# Brittle (Frostbite) & Hunter's Mark damage amplification
	if chill_timer > 0.0 and brittle_amp > 0.0:
		mult *= (1.0 + brittle_amp)
	if mark_stacks > 0:
		mult *= (1.0 + 0.12 * float(mark_stacks))

	# Executioner's Toll (+dmg vs Elites & Bosses)
	if (is_elite or is_boss) and RunManager != null:
		if RunManager.has_method("get_boss_elite_damage_multiplier"):
			mult *= float(RunManager.call("get_boss_elite_damage_multiplier"))
		elif RunManager.has_method("get_trait_level"):
			var exec_lv := int(RunManager.call("get_trait_level", "executioner_toll"))
			if exec_lv > 0:
				mult *= (1.0 + 0.22 * float(exec_lv))

	# Soaked elemental amplification (+25% / +30% Tidal Crest Lv.3 on elemental/tide hits)
	if soak_timer > 0.0:
		var is_elem := source_type in ["tide", "lightning", "storm_lance", "shatter", "crystal_splinter", "monsoon", "whirlpool", "sonar", "pillar_tremor", "tide_trident"]
		var tidal_lv := RunManager.get_rune_level("tidal_crest") if RunManager != null and RunManager.has_method("get_rune_level") else 0
		if is_elem or (tidal_lv > 0 and source_type == "weapon"):
			mult *= (1.30 if tidal_lv >= 3 else 1.25)

	# Crimson Aspect Resonance (3+/6+ Pips): +18%/+30% on status hits & crits against foes with 2+ statuses
	if count_active_statuses() >= 2 and RunManager != null and RunManager.has_method("get_crimson_multi_status_bonus"):
		var crimson_bonus := float(RunManager.call("get_crimson_multi_status_bonus"))
		if crimson_bonus > 0.0 and (source_type != "weapon" or is_bank_shot):
			mult *= (1.0 + crimson_bonus)

	# Boss Aegis Prism ward (reduces non-weakspot direct damage while tethered relay crystals stand)
	if is_boss and boss_aegis_shield_mult < 0.99 and not is_crit:
		mult *= boss_aegis_shield_mult

	# Bank-Shot-Only Crit Rule: direct non-flank hits deal flat 1.0x; Bank Shots earn +20% (+Stonecarver Kiln) & Bank Crits!
	if is_bank_shot and mult >= 0.65:
		var bank_base := 1.20 + (MetaManager.get_bank_base_bonus() if MetaManager != null and MetaManager.has_method("get_bank_base_bonus") else 0.0)
		var p_node := get_player()
		var oath_lv := RunManager.get_rune_level("sunken_oath") if RunManager != null and RunManager.has_method("get_rune_level") else 0
		if oath_lv > 0 and p_node != null and p_node.get("_oath_stacks") != null:
			var stacks := mini(4, int(p_node.get("_oath_stacks")))
			bank_base += float(stacks) * [0.0, 0.10, 0.14, 0.18][clampi(oath_lv, 0, 3)]
		mult *= bank_base
		var acute_dmg := 0.0
		if p_node != null and p_node.get("_acute_crit_window") != null and float(p_node.get("_acute_crit_window")) > 0.0:
			var ag_lv := RunManager.get_passive_level("acute_geometry")
			acute_dmg = [0.0, 0.25, 0.40, 0.55][clampi(ag_lv, 0, 3)]
		if not is_crit:
			var bank_crit_prob := 0.55 + total_crit_chance
			var overflow_dmg := maxf(0.0, bank_crit_prob - 1.0) * 0.85
			var prism_crit_bonus := float(RunManager.call("get_prism_bank_crit_bonus")) if RunManager != null and RunManager.has_method("get_prism_bank_crit_bonus") else 0.0
			if randf() < minf(bank_crit_prob, 1.0):
				is_crit = true
				mult *= (1.65 + total_crit_dmg_bonus + acute_dmg + prism_crit_bonus + overflow_dmg)
		elif acute_dmg > 0.0:
			mult *= (1.0 + acute_dmg * 0.5)

	var actual_damage := maxf(1.0, damage * mult)
	hp = maxf(0.0, hp - actual_damage)

	_hit_flash_timer = 0.085
	_set_flash_amount(1.0)
	_hit_squash = Vector2(1.24, 0.78)
	if is_bumper and source_type == "ram":
		trigger_bumper_flash()

	if knockback > 0.0:
		var soaked_kb := 1.30 if soak_timer > 0.0 else 1.0
		_knockback_vel += incoming_dir * knockback * soaked_kb * (1.0 - clampf(knockback_resistance, 0.0, 0.96))

	if AudioManager != null and AudioManager.has_method("play_hit"):
		AudioManager.play_hit(is_crit)

	if VFXManager != null:
		if VFXManager.has_method("spawn_damage_number"):
			var num_text := "%d!" % int(round(actual_damage)) if is_crit else "%d" % int(round(actual_damage))
			if is_crit and is_bank_shot and source_type == "weapon" and actual_damage >= 24.0:
				num_text = "BANK %d!" % int(round(actual_damage))
			var num_col := Color(1.0, 0.78, 0.22) if is_crit else (Color(0.55, 0.86, 0.96) if chill_timer > 0.0 else Color(0.96, 0.92, 0.86))
			VFXManager.spawn_damage_number(global_position + Vector2(randf_range(-6.0, 6.0), -collision_radius - 4.0), num_text, num_col, is_crit)
		if VFXManager.has_method("spawn_burst"):
			var burst_col := Color(1.0, 0.72, 0.20) if is_crit else Color(0.92, 0.26, 0.22)
			VFXManager.spawn_burst(global_position, burst_col, 12 if is_crit else 7, 165.0 if is_crit else 115.0, incoming_dir, 90.0)
			if is_crit:
				VFXManager.spawn_burst(global_position, Color(1.0, 0.96, 0.84), 6, 200.0, incoming_dir, 55.0)
		if is_crit:
			if VFXManager.has_method("trigger_hitstop"):
				VFXManager.trigger_hitstop(0.032)
			if VFXManager.has_method("add_camera_shake"):
				VFXManager.add_camera_shake(0.26, incoming_dir)

	_on_damaged(actual_damage, is_crit, source_type)
	_check_enrage_and_teleport_thresholds()

	if hp <= 0.0:
		var was_bank_kill := is_bank_shot or (charge_tier >= 1) or is_crit
		_die(was_bank_kill, incoming_dir)
		return {"blocked": false, "crit": is_crit, "killed": true, "actual_damage": actual_damage, "is_bank_shot": is_bank_shot}

	return {"blocked": false, "crit": is_crit, "killed": false, "actual_damage": actual_damage, "is_bank_shot": is_bank_shot}


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	# Override in bosses to emit RunManager.boss_hp_changed & phase checks
	pass


func apply_bleed(stacks: int = 1, duration: float = 4.0) -> void:
	if _is_dead:
		return
	bleed_stacks = clampi(bleed_stacks + maxi(stacks, 1), 1, 8)
	bleed_timer = maxf(bleed_timer, duration)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(0.88, 0.14, 0.20), 4, 85.0, Vector2.UP, 160.0)


func apply_burn(dps: float, duration: float = 3.5) -> void:
	if _is_dead:
		return
	burn_dps = maxf(burn_dps, maxf(dps, 1.0))
	burn_timer = maxf(burn_timer, duration)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(1.0, 0.54, 0.16), 4, 80.0, Vector2.UP, 140.0)


func apply_chill(duration: float, slow_ratio: float, brittle_bonus: float = 0.0) -> void:
	if _is_dead:
		return
	var was_chilled := chill_timer > 0.0
	chill_timer = maxf(chill_timer, duration)
	chill_slow_ratio = maxf(chill_slow_ratio, clampf(slow_ratio, 0.0, 0.72))
	if brittle_bonus > 0.0:
		brittle_amp = maxf(brittle_amp, clampf(brittle_bonus, 0.0, 1.5))
	if not was_chilled and VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(0.5, 0.9, 1.0), 5, 70.0, Vector2.ZERO, 360.0)


func apply_mark(stacks: int = 1, duration: float = 6.0) -> void:
	if _is_dead:
		return
	mark_stacks = clampi(mark_stacks + maxi(stacks, 1), 1, 4)
	mark_timer = maxf(mark_timer, duration)


func apply_stun(duration: float) -> void:
	if _is_dead or duration <= 0.0:
		return
	var eff := duration * (0.5 if is_boss else 1.0)
	stun_timer = maxf(stun_timer, eff)


func apply_pull(center: Vector2, strength: float) -> void:
	if _is_dead:
		return
	var to_center := center - global_position
	var dist := to_center.length()
	if dist <= 4.0:
		return
	var resist := clampf(knockback_resistance * 0.72, 0.0, 0.88)
	var pull_step := minf(strength * 0.55 * (1.0 - resist), dist - 4.0)
	var next_pos := global_position + (to_center / dist) * pull_step
	if _arena_ref != null and _arena_ref.has_method("clamp_point_inside_arena"):
		global_position = _arena_ref.call("clamp_point_inside_arena", next_pos, collision_radius + 2.0)
	else:
		global_position = next_pos.clamp(ARENA_MIN, ARENA_MAX)


func apply_shatter_detonate(damage: float) -> Dictionary:
	if _is_dead:
		return {"blocked": false, "crit": false, "killed": false, "actual_damage": 0.0, "is_bank_shot": false}
	var was_chilled := chill_timer > 0.0
	var final_dmg := damage * 3.0 if was_chilled else damage
	if was_chilled:
		chill_timer = 0.0
		chill_slow_ratio = 0.0
		brittle_amp = 0.0
		if VFXManager != null:
			if VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, Color(0.55, 0.96, 1.0), 14, 175.0, Vector2.ZERO, 360.0)
			if VFXManager.has_method("spawn_damage_number"):
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -collision_radius - 14.0), "SHATTER!", Color(0.55, 0.96, 1.0), true)
	return take_hit(final_dmg, Vector2.ZERO, "shatter", was_chilled, 75.0, 1)


func _on_before_death(_was_bank_kill: bool, _kill_dir: Vector2) -> void:
	# Override in PufferShroom / Bosses for death payloads
	pass


func _die(was_bank_kill: bool, kill_dir: Vector2) -> void:
	if _is_dead:
		return
	_is_dead = true
	var was_burning := burn_timer > 0.0 and burn_dps > 0.0
	var saved_burn_dps := burn_dps
	_on_before_death(was_bank_kill, kill_dir)
	if was_burning:
		_trigger_burn_death_splash(saved_burn_dps)
	if is_elite and has_affix("splitter"):
		_spawn_splitter_minions()
	_spawn_loot()

	if AudioManager != null and AudioManager.has_method("play_enemy_die"):
		AudioManager.play_enemy_die(is_boss)

	if VFXManager != null:
		if VFXManager.has_method("spawn_burst"):
			var cnt := 40 if is_boss else (22 if is_elite else 16)
			var spd := 250.0 if is_boss else (185.0 if is_elite else 155.0)
			VFXManager.spawn_burst(global_position, death_burst_color, cnt, spd, kill_dir, 360.0)
			VFXManager.spawn_burst(global_position, Color(0.95, 0.42, 0.16), 14 if is_boss else 7, spd * 1.15, kill_dir, 140.0)
		if is_boss:
			if VFXManager.has_method("spawn_shockwave_ring"):
				VFXManager.spawn_shockwave_ring(global_position, 195.0, Color(1.0, 0.70, 0.24), 0.55, 0.0, true)
			if VFXManager.has_method("add_camera_shake"):
				VFXManager.add_camera_shake(0.75, kill_dir)
			if VFXManager.has_method("trigger_hitstop"):
				VFXManager.trigger_hitstop(0.09)
		elif is_elite:
			if VFXManager.has_method("spawn_shockwave_ring"):
				VFXManager.spawn_shockwave_ring(global_position, 96.0, Color(1.0, 0.64, 0.22), 0.32, 0.0, false)
			if VFXManager.has_method("add_camera_shake"):
				VFXManager.add_camera_shake(0.38, kill_dir)
			if VFXManager.has_method("trigger_hitstop"):
				VFXManager.trigger_hitstop(0.045)
		else:
			if VFXManager.has_method("add_camera_shake"):
				VFXManager.add_camera_shake(0.16, kill_dir)
			if VFXManager.has_method("trigger_hitstop"):
				VFXManager.trigger_hitstop(0.022)
		if _arena_ref != null and _arena_ref.has_method("add_floor_scorch"):
			_arena_ref.call(
				"add_floor_scorch",
				global_position,
				22.0 if is_boss else (14.0 if is_elite else 9.0),
				death_burst_color,
				kill_dir
			)

	if RunManager != null and RunManager.has_method("record_enemy_kill"):
		RunManager.record_enemy_kill(was_bank_kill)

	enemy_died.emit(self, global_position, was_bank_kill)
	queue_free()


func _trigger_burn_death_splash(dps: float) -> void:
	var splash_radius := 26.0
	var splash_dmg := maxf(dps * 0.85, 14.0 + float(wave_number) * 3.0)
	if VFXManager != null:
		if VFXManager.has_method("spawn_shockwave_ring"):
			VFXManager.spawn_shockwave_ring(global_position, splash_radius, Color(1.0, 0.48, 0.16), 0.22, 0.0, false)
		if VFXManager.has_method("spawn_burst"):
			VFXManager.spawn_burst(global_position, Color(1.0, 0.52, 0.16), 12, 145.0, Vector2.ZERO, 360.0)
	var tree := get_tree()
	if tree == null:
		return
	for e_var in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(e_var) or e_var == self or not (e_var is Node2D):
			continue
		var enemy_2d := e_var as Node2D
		if enemy_2d.global_position.distance_to(global_position) <= splash_radius:
			var hdir := (enemy_2d.global_position - global_position).normalized()
			if enemy_2d.has_method("take_hit"):
				enemy_2d.call("take_hit", splash_dmg, hdir, "burn_splash", false, 50.0, 0)
			if is_instance_valid(enemy_2d) and enemy_2d.has_method("apply_burn"):
				enemy_2d.call("apply_burn", maxf(dps * 0.75, 8.0), 2.5)


func _spawn_splitter_minions() -> void:
	var root := get_entities_root()
	if root == null:
		return
	var bat_script: Script = load("res://src/entities/enemies/sector_1/shadow_bat.gd")
	if bat_script == null:
		return
	for side in [-1.0, 1.0]:
		var mini_bat: Variant = bat_script.new()
		if not (mini_bat is BaseEnemy):
			continue
		var bat := mini_bat as BaseEnemy
		bat.setup_context(_arena_ref, root, _player_ref, wave_number)
		var pos := global_position + Vector2(side * 14.0, randf_range(-6.0, 6.0))
		if _arena_ref != null and _arena_ref.has_method("clamp_point_inside_arena"):
			pos = _arena_ref.call("clamp_point_inside_arena", pos, 16.0)
		bat.global_position = pos
		root.add_child(bat)
		bat.max_hp *= 0.55
		bat.hp = bat.max_hp
		bat.move_speed *= 1.18
		bat.scale = Vector2(0.85, 0.85)
		bat.xp_value = 4.0
		bat.shard_value = 1
	if VFXManager != null and VFXManager.has_method("spawn_damage_number"):
		VFXManager.spawn_damage_number(global_position + Vector2(0.0, -16.0), "SPLIT!", Color(0.68, 0.92, 0.44), false)


func _spawn_loot() -> void:
	var root := get_entities_root()
	if root == null:
		return

	# XP crystals
	var xp_orbs := 5 if is_boss else (2 if is_elite else 1)
	var per_xp := xp_value / float(xp_orbs)
	for i in range(xp_orbs):
		var offset := Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)) if xp_orbs > 1 else Vector2.ZERO
		Pickup.spawn_into(root, global_position + offset, "xp", per_xp)

	# Relic shards (~60% tighter curve; depth adds +6%/floor)
	if shard_value > 0:
		var depth_bonus := int(round(float(shard_value) * (1.0 + float(maxi(wave_number - 1, 0)) * 0.06)))
		if count_active_statuses() >= 1 and RunManager != null and RunManager.has_method("get_passive_level"):
			var dl_lv := int(RunManager.call("get_passive_level", "dredgers_luck"))
			if dl_lv > 0:
				depth_bonus = maxi(depth_bonus + 1, int(round(float(depth_bonus) * (1.0 + [0.0, 0.15, 0.25, 0.35][clampi(dl_lv, 0, 3)]))))
		var shard_drops := 8 if is_boss else (3 if is_elite else (2 if depth_bonus >= 5 else 1))
		var base_per := maxi(1, int(floor(float(depth_bonus) / float(shard_drops))))
		var rem := maxi(0, depth_bonus - base_per * shard_drops)
		for i in range(shard_drops):
			var amt := base_per + (1 if i < rem else 0)
			var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
			Pickup.spawn_into(root, global_position + offset, "shard", float(amt))

	if guaranteed_fusion_core or (fusion_core_drop_chance > 0.0 and randf() <= fusion_core_drop_chance):
		Pickup.spawn_into(root, global_position, "fusion_core", 1.0)

	if guaranteed_grimoires > 0 and RunManager != null and RunManager.has_method("add_run_grimoires"):
		RunManager.add_run_grimoires(guaranteed_grimoires)
		if VFXManager != null and VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(
				global_position + Vector2(0.0, -24.0),
				"+%d GRIMOIRE!" % guaranteed_grimoires,
				Color(0.82, 0.58, 1.0),
				true
			)

	# Boss & Elite Sanctuary Blueprint drops
	var bp_drop := 0
	if is_boss:
		bp_drop = 2 if (enemy_id == "crystal_warden" or enemy_id == "leviathan_sluice") else 1
	elif is_elite:
		var elite_bp_chance := 0.20
		if MetaManager != null and MetaManager.has_method("get_elite_blueprint_chance"):
			elite_bp_chance = float(MetaManager.call("get_elite_blueprint_chance"))
		if RunManager != null and RunManager.has_method("get_passive_level") and int(RunManager.call("get_passive_level", "dredgers_luck")) >= 3:
			elite_bp_chance += 0.12
		if elite_bp_chance > 0.0 and randf() <= elite_bp_chance:
			bp_drop = 1
		if RunManager != null and RunManager.has_method("try_grant_elite_reroll") and bool(RunManager.call("try_grant_elite_reroll")):
			if VFXManager != null and VFXManager.has_method("spawn_damage_number"):
				VFXManager.spawn_damage_number(global_position + Vector2(0.0, -42.0), "+1 REROLL!", Color(0.55, 0.92, 1.0), true)
	if bp_drop > 0 and RunManager != null and RunManager.has_method("add_run_blueprints"):
		RunManager.call("add_run_blueprints", bp_drop)
		if VFXManager != null and VFXManager.has_method("spawn_damage_number"):
			VFXManager.spawn_damage_number(
				global_position + Vector2(0.0, -34.0),
				"BLUEPRINT +%d!" % bp_drop,
				Color(1.0, 0.86, 0.30),
				true
			)

	if drop_heal_chance > 0.0 and randf() <= drop_heal_chance:
		Pickup.spawn_into(root, global_position + Vector2(12.0, -6.0), "heal", 1.0)


func _draw() -> void:
	# Subtle dark elliptical ground shadow beneath the enemy (rendered behind AnimatedSprite2D)
	var spawn_scale := 1.0
	if _spawn_grace > 0.0:
		var t := 1.0 - (_spawn_grace / 0.38)
		spawn_scale = lerpf(0.35, 1.0, clampf(t, 0.0, 1.0))
	var shadow_r := maxf(collision_radius * 0.92, 8.0) * spawn_scale
	draw_set_transform(Vector2(0.0, collision_radius * 0.88), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, shadow_r, Color(0.02, 0.015, 0.025, 0.55))
	draw_set_transform(Vector2.ZERO)


func _draw_overlay(canvas: Node2D) -> void:
	# Spawn rune ring
	if _spawn_grace > 0.0:
		var t := _spawn_grace / 0.38
		var r := lerpf(collision_radius + 2.0, collision_radius + 16.0, t)
		canvas.draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(0.68, 0.42, 1.0, 0.75 * t), 2.0)

	# Elite aura + Affix diegetic visuals & crisp micro badge
	if is_elite:
		var pulse := 0.5 + 0.5 * sin(_age * 6.0)
		var ring_col := Color(1.0, 0.85, 0.25, 0.72)
		var ring_r := collision_radius + 5.0 + pulse * 2.0
		var ring_w := 1.8
		if has_affix("armored") and _armor_intact:
			canvas.draw_arc(Vector2.ZERO, collision_radius + 4.0, 0.0, TAU, 24, Color(0.84, 0.90, 0.98, 0.88), 2.0)
			canvas.draw_arc(Vector2.ZERO, collision_radius + 7.2, 0.0, TAU, 24, Color(0.58, 0.66, 0.78, 0.72), 1.4)
		if has_affix("enraging") and _is_enraged:
			var r_pulse := 0.55 + 0.45 * sin(_age * 16.0)
			ring_col = Color(1.0, 0.24, 0.16, 0.92)
			ring_r = collision_radius + 5.5 + r_pulse * 2.5
			ring_w = 2.2
		elif has_affix("bullet_wall"):
			var tele := _volley_timer <= 0.55
			ring_col = Color(1.0, 0.22, 0.36, 0.95) if tele else Color(1.0, 0.42, 0.56, 0.75)
			ring_w = 2.2 if tele else 1.8
		elif has_affix("teleporter"):
			ring_col = Color(0.76, 0.42, 1.0, 0.80)
		elif has_affix("splitter"):
			ring_col = Color(0.56, 0.94, 0.42, 0.78)
		canvas.draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, ring_col, ring_w)
		if elite_affixes.size() >= 2:
			canvas.draw_arc(Vector2.ZERO, ring_r + 3.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.30, 0.65), 1.2)

		var badge_info := _get_elite_badge_info()
		if not badge_info.is_empty():
			var font := ThemeDB.fallback_font
			if font != null:
				var btxt: String = badge_info["text"]
				var bcol: Color = badge_info["col"]
				var fsize := 7
				var tsize := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				var bx := -tsize.x * 0.5
				var by := -collision_radius - 10.0
				canvas.draw_rect(Rect2(bx - 2.0, by - tsize.y + 1.0, tsize.x + 4.0, tsize.y + 2.0), Color(0.05, 0.04, 0.07, 0.84))
				canvas.draw_string(font, Vector2(bx, by), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, bcol)

	# Front shield & rear crystal indicators
	if has_front_shield:
		var fang := facing_dir.angle()
		var half_arc := acos(clampf(shield_arc_dot, -1.0, 1.0))
		if shield_cracked_timer <= 0.0:
			var shield_r := collision_radius + 3.5
			canvas.draw_arc(Vector2.ZERO, shield_r, fang - half_arc, fang + half_arc, 18, Color(0.62, 0.84, 1.0, 0.78), 2.8)
			if is_boss and boss_posture_damage > 0.02:
				var p_ratio := clampf(boss_posture_damage / maxf(boss_posture_max, 1.0), 0.0, 1.0)
				var p_half := half_arc * p_ratio
				var p_pulse := 0.75 + 0.25 * sin(_age * 18.0) if p_ratio >= 0.65 else 1.0
				var p_col := Color(1.0, 0.62, 0.18, 0.88).lerp(Color(1.0, 0.22, 0.18, 0.96 * p_pulse), p_ratio)
				canvas.draw_arc(Vector2.ZERO, shield_r + 2.6, fang - p_half, fang + p_half, 16, p_col, 2.6)
			# Rear weak-spot cyan glow
			var back_pos := -facing_dir.normalized() * (collision_radius * 0.78)
			var glow_pulse := 0.75 + 0.25 * sin(_age * 7.0)
			canvas.draw_circle(back_pos, 4.5 * glow_pulse, Color(0.28, 0.95, 1.0, 0.48))
		else:
			# Cracked / overheat golden pulse!
			var blink := 0.55 + 0.45 * sin(_age * 16.0)
			canvas.draw_arc(Vector2.ZERO, collision_radius + 4.5, 0.0, TAU, 22, Color(1.0, 0.84, 0.25, 0.8 * blink), 2.2)

	# Sekiro-inspired Perilous Attack Glint ("!" crimson-gold star flare above boss!)
	if _perilous_flash_timer > 0.0:
		var pt := clampf(_perilous_flash_timer / maxf(_perilous_flash_max, 0.1), 0.0, 1.0)
		var glint_c := Vector2(0.0, -collision_radius - 16.0)
		var flare_len := 11.0 + (1.0 - pt) * 7.0
		var g_col := Color(1.0, 0.20, 0.30, 0.95 * pt)
		var core_c := Color(1.0, 0.92, 0.62, 0.98 * pt)
		canvas.draw_circle(glint_c, 6.5 * pt, Color(1.0, 0.18, 0.28, 0.32 * pt))
		canvas.draw_line(glint_c + Vector2(-flare_len, 0.0), glint_c + Vector2(flare_len, 0.0), g_col, 2.2)
		canvas.draw_line(glint_c + Vector2(0.0, -flare_len * 0.75), glint_c + Vector2(0.0, flare_len * 0.75), g_col, 2.2)
		var d_pts := PackedVector2Array([
			glint_c + Vector2(0.0, -5.0),
			glint_c + Vector2(4.2, 0.0),
			glint_c + Vector2(0.0, 5.0),
			glint_c + Vector2(-4.2, 0.0),
		])
		canvas.draw_colored_polygon(d_pts, Color(0.75, 0.08, 0.16, 0.95 * pt))
		canvas.draw_rect(Rect2(glint_c.x - 1.0, glint_c.y - 3.0, 2.0, 3.5), core_c)
		canvas.draw_rect(Rect2(glint_c.x - 1.0, glint_c.y + 1.5, 2.0, 1.5), core_c)

	# Clean on-enemy Status Effect visuals (ZERO floor circles!)
	if chill_timer > 0.0:
		var frost_col := Color(0.68, 0.95, 1.0, 0.82) if brittle_amp > 0.0 else Color(0.45, 0.92, 1.0, 0.72)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 2.2, 0.0, TAU, 16, frost_col, 1.6)
		for k in range(4):
			var cdir := Vector2.from_angle(float(k) * PI * 0.5 + 0.4)
			var p1 := cdir * (collision_radius + 1.0)
			var p2 := cdir * (collision_radius + 4.5)
			canvas.draw_line(p1, p2, Color(0.84, 0.98, 1.0, 0.92), 1.3)

	if bleed_timer > 0.0 and bleed_stacks > 0:
		var pips := mini(bleed_stacks, 4)
		for k in range(pips):
			var bx := roundf(-collision_radius * 0.5 + float(k) * 4.0)
			var by := roundf(sin(_age * 7.0 + float(k) * 1.7) * 2.5 - 2.0)
			canvas.draw_rect(Rect2(bx, by, 2.0, 3.0), Color(0.88, 0.12, 0.18, 0.92))

	if burn_timer > 0.0 and burn_dps > 0.0:
		for k in range(3):
			var phase := fmod(_age * 3.8 + float(k) * 0.33, 1.0)
			var ex := roundf(sin(_age * 5.0 + float(k) * 2.3) * (collision_radius * 0.55))
			var ey := roundf(collision_radius * 0.2 - phase * (collision_radius * 1.25))
			var ecol := Color(1.0, 0.82, 0.26, 1.0 - phase) if k == 0 else Color(1.0, 0.42, 0.12, 1.0 - phase)
			canvas.draw_rect(Rect2(ex, ey, 2.0, 2.0), ecol)

	if mark_timer > 0.0 and mark_stacks > 0:
		var my := -collision_radius - (20.0 if (is_elite and elite_affix != "") else 11.0)
		var mc := Vector2(0.0, my)
		var mcol := Color(1.0, 0.86, 0.26, 0.96)
		canvas.draw_arc(mc, 4.2, 0.0, TAU, 12, mcol, 1.2)
		canvas.draw_line(mc + Vector2(-6.0, 0.0), mc + Vector2(-2.2, 0.0), mcol, 1.2)
		canvas.draw_line(mc + Vector2(2.2, 0.0), mc + Vector2(6.0, 0.0), mcol, 1.2)
		canvas.draw_line(mc + Vector2(0.0, -6.0), mc + Vector2(0.0, -2.2), mcol, 1.2)
		canvas.draw_line(mc + Vector2(0.0, 2.2), mc + Vector2(0.0, 6.0), mcol, 1.2)
		for s in range(mark_stacks):
			var sx := -float(mark_stacks - 1) * 2.0 + float(s) * 4.0
			canvas.draw_rect(Rect2(roundf(sx - 1.0), roundf(my + 5.5), 2.0, 2.0), Color(1.0, 0.94, 0.55, 0.96))

	if stun_timer > 0.0:
		for k in range(2):
			var sang := _age * 8.0 + float(k) * PI
			var spos := Vector2(cos(sang) * 7.5, -collision_radius - 5.0 + sin(sang) * 2.2)
			canvas.draw_rect(Rect2(roundf(spos.x - 1.0), roundf(spos.y - 1.0), 2.0, 2.0), Color(1.0, 0.92, 0.42, 0.96))

	# Subclass diegetic telegraphs
	_draw_custom_overlay(canvas)

	# Subtle HP bar underneath when damaged (hide for main boss since HUD displays Boss Bar)
	if not is_boss and hp < max_hp and hp > 0.0:
		var bar_w := clampf(collision_radius * 2.1, 20.0, 36.0)
		var bar_h := 3.0
		var y_off := collision_radius + 6.0
		var rect_bg := Rect2(-bar_w * 0.5 - 1.0, y_off - 1.0, bar_w + 2.0, bar_h + 2.0)
		canvas.draw_rect(rect_bg, Color(0.06, 0.07, 0.12, 0.85))
		var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var fill_col := Color(0.35, 0.92, 0.52) if ratio > 0.5 else (Color(1.0, 0.78, 0.24) if ratio > 0.25 else Color(1.0, 0.28, 0.34))
		canvas.draw_rect(Rect2(-bar_w * 0.5, y_off, bar_w * ratio, bar_h), fill_col)


func _affix_tag(aff: String) -> String:
	match aff:
		"armored":
			return "ARMOR"
		"teleporter":
			return "BLINK"
		"splitter":
			return "SPLIT"
		"enraging":
			return "RAGE"
		"bullet_wall":
			return "VOLLEY"
		_:
			return ""


func _get_elite_badge_info() -> Dictionary:
	var tags: Array[String] = []
	for aff in elite_affixes:
		var t := _affix_tag(aff)
		if t != "":
			tags.append(t)
	if tags.is_empty() and elite_affix != "":
		var t := _affix_tag(elite_affix)
		if t != "":
			tags.append(t)
	if tags.is_empty():
		return {}
	if tags.size() >= 2:
		return {"text": "[%s+%s]" % [tags[0], tags[1]], "col": Color(1.0, 0.76, 0.34)}
	match elite_affix:
		"armored":
			return {"text": "[ARMOR]", "col": Color(0.84, 0.90, 0.98)}
		"teleporter":
			return {"text": "[BLINK]", "col": Color(0.82, 0.56, 1.0)}
		"splitter":
			return {"text": "[SPLIT]", "col": Color(0.66, 0.96, 0.48)}
		"enraging":
			return {"text": "[RAGE]", "col": Color(1.0, 0.36, 0.24)}
		"bullet_wall":
			return {"text": "[VOLLEY]", "col": Color(1.0, 0.46, 0.62)}
		_:
			return {}


func _draw_custom_overlay(_canvas: Node2D) -> void:
	# Override in subclasses for lasers, aura warnings, charge rings, etc.
	pass
