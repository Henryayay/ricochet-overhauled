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
var has_front_shield: bool = false
var shield_arc_dot: float = 0.65
var shield_cracked_timer: float = 0.0
var _shield_hits: int = 0

var hp: float = 30.0
var max_hp: float = 30.0
var move_speed: float = 65.0
var facing_dir: Vector2 = Vector2.DOWN
var chill_timer: float = 0.0
var chill_slow_ratio: float = 0.0
var xp_value: float = 10.0
var shard_value: int = 3
var contact_damage: int = 1

var wave_number: int = 1
var collision_radius: float = 12.0
var rotate_sprite_to_facing: bool = false
var rear_crit_multiplier: float = 1.5
var knockback_resistance: float = 0.0
var guaranteed_fusion_core: bool = false
var guaranteed_grimoires: int = 0
var drop_heal_chance: float = 0.0
var death_burst_color: Color = Color(0.75, 0.45, 0.95)

var _arena_ref: Node = null
var _entities_root: Node = null
var _player_ref: Node2D = null
var _sprite: AnimatedSprite2D = null
var _overlay: EnemyOverlayDrawer = null
var _flash_material: ShaderMaterial = null

var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_flash_timer: float = 0.0
var _hit_squash: Vector2 = Vector2.ONE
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


func setup_context(arena: Node, entities_root: Node, player: Node, p_wave: int = 1) -> void:
	_arena_ref = arena
	_entities_root = entities_root
	if player is Node2D:
		_player_ref = player
	wave_number = maxi(p_wave, 1)


func make_elite() -> void:
	is_elite = true
	guaranteed_fusion_core = true
	max_hp *= 1.65
	hp = max_hp
	xp_value *= 2.2
	shard_value = int(round(shard_value * 3.0))
	scale = Vector2(1.18, 1.18)


func _ready() -> void:
	_configure_stats()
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
	if ResourceLoader.exists("res://src/resources/sprite_library.gd"):
		var lib: Script = load("res://src/resources/sprite_library.gd")
		if lib != null:
			var frames: Variant = lib.call("get_enemy_frames", enemy_id)
			if frames is SpriteFrames:
				_sprite.sprite_frames = frames
				if frames.has_animation("idle"):
					_sprite.play("idle")
	if _sprite.sprite_frames == null:
		_sprite.sprite_frames = _make_fallback_frames()
		_sprite.play("idle")

	if ResourceLoader.exists("res://src/vfx/hit_flash.gdshader"):
		var shader := load("res://src/vfx/hit_flash.gdshader")
		if shader is Shader:
			_flash_material = ShaderMaterial.new()
			_flash_material.shader = shader
			_set_flash_amount(0.0)
			_sprite.material = _flash_material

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
	if _flash_material == null:
		return
	_flash_material.set_shader_parameter("flash_amount", val)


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

	if chill_timer > 0.0:
		chill_timer = maxf(0.0, chill_timer - delta)
		if chill_timer <= 0.0:
			chill_slow_ratio = 0.0

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		_set_flash_amount(1.0 if _hit_flash_timer > 0.0 else 0.0)

	if _bumper_flash_timer > 0.0:
		_bumper_flash_timer = maxf(0.0, _bumper_flash_timer - delta)

	_hit_squash = _hit_squash.lerp(Vector2.ONE, minf(1.0, delta * 16.0))
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 520.0 * delta)

	var player := get_player()
	if _spawn_grace <= 0.0:
		_tick_ai(delta, player)
	else:
		velocity = Vector2.ZERO

	velocity += _knockback_vel
	move_and_slide()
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
	_sprite.scale = _hit_squash * spawn_scale

	if rotate_sprite_to_facing and facing_dir.length_squared() > 0.001:
		_sprite.rotation = facing_dir.angle()
	else:
		_sprite.rotation = 0.0

	if _bumper_flash_timer > 0.0:
		_sprite.modulate = Color(0.68, 1.0, 1.0, 1.0)
	elif chill_timer > 0.0:
		_sprite.modulate = Color(0.55, 0.85, 1.0, 1.0)
	elif is_elite:
		_sprite.modulate = Color(1.0, 0.94, 0.72, 1.0)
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
	if chill_timer > 0.0:
		return move_speed * (1.0 - clampf(chill_slow_ratio, 0.0, 0.75))
	return move_speed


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
	return EnemyBullet.spawn_into(root, world_pos, vel, p_kind, p_damage, self)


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
	charge_tier: int = 0
) -> Dictionary:
	if _is_dead:
		return {"blocked": false, "crit": false, "killed": false, "actual_damage": 0.0}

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
	var bypass_shield := (source_type == "shatter")

	if has_front_shield and not bypass_shield:
		var fdir := facing_dir.normalized() if facing_dir.length_squared() > 0.0001 else Vector2.DOWN
		var hit_dot := fdir.dot(-incoming_dir)

		if shield_cracked_timer <= 0.0 and hit_dot > shield_arc_dot:
			var shield_pos := global_position + fdir * (collision_radius + 2.0)
			_shield_hits += 1
			var breaks_guard := can_crack_shield or charge_tier >= 1 or _shield_hits >= 2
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
			mult = maxf(rear_crit_multiplier, 1.65) + MetaManager.get_crit_damage_bonus()

	# Meta-progression Executioner crit chance on unguarded hits
	if not is_crit and mult >= 0.65 and MetaManager.get_crit_chance() > 0.0:
		if randf() < MetaManager.get_crit_chance():
			is_crit = true
			mult *= (1.5 + MetaManager.get_crit_damage_bonus())

	var actual_damage := maxf(1.0, damage * mult)
	hp = maxf(0.0, hp - actual_damage)

	_hit_flash_timer = 0.085
	_set_flash_amount(1.0)
	_hit_squash = Vector2(1.24, 0.78)
	if is_bumper and source_type == "ram":
		trigger_bumper_flash()

	if knockback > 0.0:
		_knockback_vel += incoming_dir * knockback * (1.0 - clampf(knockback_resistance, 0.0, 0.96))

	if AudioManager != null and AudioManager.has_method("play_hit"):
		AudioManager.play_hit(is_crit)

	if VFXManager != null:
		if VFXManager.has_method("spawn_damage_number"):
			var num_text := "%d!" % int(round(actual_damage)) if is_crit else "%d" % int(round(actual_damage))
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

	if hp <= 0.0:
		var was_bank_kill := (charge_tier >= 1) or is_crit
		_die(was_bank_kill, incoming_dir)
		return {"blocked": false, "crit": is_crit, "killed": true, "actual_damage": actual_damage}

	return {"blocked": false, "crit": is_crit, "killed": false, "actual_damage": actual_damage}


func _on_damaged(_actual_damage: float, _is_crit: bool, _source_type: String) -> void:
	# Override in bosses to emit RunManager.boss_hp_changed & phase checks
	pass


func apply_chill(duration: float, slow_ratio: float) -> void:
	if _is_dead:
		return
	var was_chilled := chill_timer > 0.0
	chill_timer = maxf(chill_timer, duration)
	chill_slow_ratio = maxf(chill_slow_ratio, clampf(slow_ratio, 0.0, 0.72))
	if not was_chilled and VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position, Color(0.5, 0.9, 1.0), 5, 70.0, Vector2.ZERO, 360.0)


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
		return {"blocked": false, "crit": false, "killed": false, "actual_damage": 0.0}
	var was_chilled := chill_timer > 0.0
	var final_dmg := damage * 3.0 if was_chilled else damage
	if was_chilled:
		chill_timer = 0.0
		chill_slow_ratio = 0.0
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
	_on_before_death(was_bank_kill, kill_dir)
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
			_arena_ref.call("add_floor_scorch", global_position, 22.0 if is_boss else (14.0 if is_elite else 9.0), death_burst_color)

	if RunManager != null and RunManager.has_method("record_enemy_kill"):
		RunManager.record_enemy_kill(was_bank_kill)

	enemy_died.emit(self, global_position, was_bank_kill)
	queue_free()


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

	# Relic shards (scales with depth so deeper runs fuel faster permanent upgrades)
	if shard_value > 0:
		var depth_bonus := int(round(float(shard_value) * (1.0 + float(maxi(wave_number - 1, 0)) * 0.14)))
		var shard_drops := 10 if is_boss else (4 if is_elite else (2 if depth_bonus >= 5 else 1))
		var base_per := maxi(1, int(floor(float(depth_bonus) / float(shard_drops))))
		var rem := maxi(0, depth_bonus - base_per * shard_drops)
		for i in range(shard_drops):
			var amt := base_per + (1 if i < rem else 0)
			var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
			Pickup.spawn_into(root, global_position + offset, "shard", float(amt))

	if guaranteed_fusion_core:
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

	# Elite golden aura
	if is_elite:
		var pulse := 0.5 + 0.5 * sin(_age * 6.0)
		canvas.draw_arc(Vector2.ZERO, collision_radius + 5.0 + pulse * 2.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.25, 0.72), 1.8)

	# Front shield & rear crystal indicators
	if has_front_shield:
		var fang := facing_dir.angle()
		var half_arc := acos(clampf(shield_arc_dot, -1.0, 1.0))
		if shield_cracked_timer <= 0.0:
			var shield_r := collision_radius + 3.5
			canvas.draw_arc(Vector2.ZERO, shield_r, fang - half_arc, fang + half_arc, 18, Color(0.62, 0.84, 1.0, 0.78), 2.8)
			# Rear weak-spot cyan glow
			var back_pos := -facing_dir.normalized() * (collision_radius * 0.78)
			var glow_pulse := 0.75 + 0.25 * sin(_age * 7.0)
			canvas.draw_circle(back_pos, 4.5 * glow_pulse, Color(0.28, 0.95, 1.0, 0.48))
		else:
			# Cracked / overheat golden pulse!
			var blink := 0.55 + 0.45 * sin(_age * 16.0)
			canvas.draw_arc(Vector2.ZERO, collision_radius + 4.5, 0.0, TAU, 22, Color(1.0, 0.84, 0.25, 0.8 * blink), 2.2)

	# Chill frost ticks
	if chill_timer > 0.0:
		canvas.draw_arc(Vector2.ZERO, collision_radius + 2.5, 0.0, TAU, 16, Color(0.45, 0.92, 1.0, 0.72), 1.5)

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


func _draw_custom_overlay(_canvas: Node2D) -> void:
	# Override in subclasses for lasers, aura warnings, charge rings, etc.
	pass
