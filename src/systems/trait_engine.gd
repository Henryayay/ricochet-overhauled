class_name TraitEngine
extends Node

## Handles all 8 Starter Traits (Lv.1-3) and 5 Apex Fusions for Ricochet Zero.
## Connects to Player signals and runs continuous _physics_process effects
## (Cryo Wake, Chrono Surge overdrive, Blink Graze scan, Singularity Pinball vortex).

const CRYO_SPEED_THRESHOLD := 190.0
const CRYO_SPAWN_INTERVAL := 0.08
const CRYO_NODE_LIFETIME := 3.5
const CRYO_NODE_RADIUS := 26.0
const CRYO_MAX_NODES := 28

const CHRONO_OVERDRIVE_DURATION := 0.5
const CHRONO_EAT_RADIUS := 54.0

const SINGULARITY_DURATION := 2.2
const SINGULARITY_RADIUS := 155.0

var player: Node2D = null
var entities_root: Node = null
var arena: Node = null

var _vfx_drawer: TraitEffectDrawer = null

# Cryo Wake state: Array of {pos: Vector2, timer: float, max_time: float, slow_ratio: float}
var _cryo_nodes: Array[Dictionary] = []
var _cryo_spawn_accum: float = 0.0

# Split shot alternating sign for odd extra projectiles
var _split_flip: float = 1.0

# Chrono Surge overdrive state
var _chrono_overdrive_timer: float = 0.0
var _prev_charge_tier: int = 0

# Singularity Pinball vortex state
var _singularity_timer: float = 0.0
var _singularity_center: Vector2 = Vector2.ZERO
var _singularity_angle: float = 0.0

# Transient decorative visual rings: Array of {pos, radius, max_radius, color, timer, duration, inward}
var _transient_rings: Array[Dictionary] = []


class TraitEffectDrawer extends Node2D:
	var engine: TraitEngine = null

	func _draw() -> void:
		if engine == null:
			return
		engine.draw_effects(self)


func setup(p_player: Node, p_entities_root: Node, p_arena: Node) -> void:
	_disconnect_player()
	player = p_player as Node2D
	entities_root = p_entities_root
	arena = p_arena

	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_free()
		_vfx_drawer = null

	_vfx_drawer = TraitEffectDrawer.new()
	_vfx_drawer.name = "TraitEffectDrawer"
	_vfx_drawer.engine = self
	_vfx_drawer.z_index = 2
	if is_instance_valid(entities_root):
		entities_root.add_child(_vfx_drawer)
	else:
		add_child(_vfx_drawer)

	_connect_player()
	reset()


func reset() -> void:
	_cryo_nodes.clear()
	_cryo_spawn_accum = 0.0
	_chrono_overdrive_timer = 0.0
	_prev_charge_tier = 0
	_singularity_timer = 0.0
	_singularity_center = Vector2.ZERO
	_transient_rings.clear()
	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _connect_player() -> void:
	if not is_instance_valid(player):
		return
	if player.has_signal("wall_bounced") and not player.is_connected("wall_bounced", _on_wall_bounced):
		player.connect("wall_bounced", _on_wall_bounced)
	if player.has_signal("brake_fired") and not player.is_connected("brake_fired", _on_brake_fired):
		player.connect("brake_fired", _on_brake_fired)
	if player.has_signal("enemy_rammed") and not player.is_connected("enemy_rammed", _on_enemy_rammed):
		player.connect("enemy_rammed", _on_enemy_rammed)
	if player.has_signal("bullet_grazed") and not player.is_connected("bullet_grazed", _on_bullet_grazed):
		player.connect("bullet_grazed", _on_bullet_grazed)
	if player.has_signal("launched") and not player.is_connected("launched", _on_launched):
		player.connect("launched", _on_launched)


func _disconnect_player() -> void:
	if not is_instance_valid(player):
		return
	if player.has_signal("wall_bounced") and player.is_connected("wall_bounced", _on_wall_bounced):
		player.disconnect("wall_bounced", _on_wall_bounced)
	if player.has_signal("brake_fired") and player.is_connected("brake_fired", _on_brake_fired):
		player.disconnect("brake_fired", _on_brake_fired)
	if player.has_signal("enemy_rammed") and player.is_connected("enemy_rammed", _on_enemy_rammed):
		player.disconnect("enemy_rammed", _on_enemy_rammed)
	if player.has_signal("bullet_grazed") and player.is_connected("bullet_grazed", _on_bullet_grazed):
		player.disconnect("bullet_grazed", _on_bullet_grazed)
	if player.has_signal("launched") and player.is_connected("launched", _on_launched):
		player.disconnect("launched", _on_launched)


func _hero_base_weapon_damage() -> float:
	var hero := DataRegistry.get_hero(RunManager.current_hero_id)
	return hero.base_weapon_damage if hero != null else 46.0


func _hero_base_ram_damage() -> float:
	var hero := DataRegistry.get_hero(RunManager.current_hero_id)
	return hero.base_ram_damage if hero != null else 30.0


func _effective_level(trait_id: String, fusion_ids: Array[String]) -> int:
	var lv: int = RunManager.get_trait_level(trait_id)
	for fid in fusion_ids:
		if RunManager.has_fusion(fid):
			lv = maxi(lv, 3)
	return lv


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	var needs_redraw: bool = false

	# 1. Cryo Wake (Frost Wake / Shatter Nova)
	var cryo_lv := _effective_level("cryo_wake", ["shatter_nova"])
	if cryo_lv > 0:
		var vel: Vector2 = player.velocity if "velocity" in player else Vector2.ZERO
		if vel.length() > CRYO_SPEED_THRESHOLD:
			_cryo_spawn_accum += delta
			if _cryo_spawn_accum >= CRYO_SPAWN_INTERVAL:
				_cryo_spawn_accum = 0.0
				var slow_ratio: float = _cryo_slow_for_level(cryo_lv)
				_cryo_nodes.append({
					"pos": player.global_position,
					"timer": CRYO_NODE_LIFETIME,
					"max_time": CRYO_NODE_LIFETIME,
					"slow_ratio": slow_ratio,
				})
				if _cryo_nodes.size() > CRYO_MAX_NODES:
					_cryo_nodes.pop_front()
				needs_redraw = true
		else:
			_cryo_spawn_accum = 0.0

	if not _cryo_nodes.is_empty():
		needs_redraw = true
		var enemies := get_tree().get_nodes_in_group("enemies")
		for i in range(_cryo_nodes.size() - 1, -1, -1):
			var node_data: Dictionary = _cryo_nodes[i]
			node_data["timer"] = float(node_data["timer"]) - delta
			if float(node_data["timer"]) <= 0.0:
				_cryo_nodes.remove_at(i)
				continue
			var npos: Vector2 = node_data["pos"]
			var slow_ratio: float = float(node_data["slow_ratio"])
			for e in enemies:
				if not is_instance_valid(e):
					continue
				if e.global_position.distance_squared_to(npos) <= (CRYO_NODE_RADIUS + 14.0) * (CRYO_NODE_RADIUS + 14.0):
					if e.has_method("apply_chill"):
						e.apply_chill(3.0, slow_ratio)

	# 2. Chrono Surge overdrive aura (triggers whenever Charge Tier crosses >= 3)
	if RunManager.has_fusion("chrono_surge"):
		var cur_tier: int = int(player.get("charge_tier")) if "charge_tier" in player else 0
		if cur_tier >= 3 and _prev_charge_tier < 3:
			_activate_chrono_overdrive()
		_prev_charge_tier = cur_tier

	if _chrono_overdrive_timer > 0.0:
		needs_redraw = true
		_chrono_overdrive_timer = maxf(0.0, _chrono_overdrive_timer - real_delta)
		# Eat enemy bullets within generous overdrive aura!
		var ppos: Vector2 = player.global_position
		for b in get_tree().get_nodes_in_group("enemy_projectiles"):
			if not is_instance_valid(b):
				continue
			if b.global_position.distance_squared_to(ppos) <= CHRONO_EAT_RADIUS * CHRONO_EAT_RADIUS:
				VFXManager.spawn_burst(b.global_position, Color(0.45, 0.95, 1.0), 6, 120.0, Vector2.RIGHT, 360.0)
				b.queue_free()

	# 5. Singularity Pinball trailing vortex
	if _singularity_timer > 0.0:
		needs_redraw = true
		_singularity_timer = maxf(0.0, _singularity_timer - delta)
		_singularity_angle += delta * 7.5
		var vel: Vector2 = player.velocity if "velocity" in player else Vector2.ZERO
		var trail_dir: Vector2 = -vel.normalized() if vel.length_squared() > 100.0 else Vector2.DOWN
		_singularity_center = player.global_position + trail_dir * 30.0
		var enemies := get_tree().get_nodes_in_group("enemies")
		for e in enemies:
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			var enemy_2d := e as Node2D
			if "is_boss" in enemy_2d and bool(enemy_2d.get("is_boss")):
				continue
			var dist: float = enemy_2d.global_position.distance_to(_singularity_center)
			if dist > 8.0 and dist <= SINGULARITY_RADIUS:
				if enemy_2d.has_method("apply_pull"):
					enemy_2d.apply_pull(_singularity_center, 310.0 * delta)
				else:
					enemy_2d.global_position = enemy_2d.global_position.move_toward(_singularity_center, 220.0 * delta)

	# 6. Transient decorative rings
	if not _transient_rings.is_empty():
		needs_redraw = true
		for i in range(_transient_rings.size() - 1, -1, -1):
			var r: Dictionary = _transient_rings[i]
			r["timer"] = float(r["timer"]) + delta
			if float(r["timer"]) >= float(r["duration"]):
				_transient_rings.remove_at(i)

	if needs_redraw and is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _on_launched(_dir: Vector2, _speed: float) -> void:
	_prev_charge_tier = 0


func _on_wall_bounced(hit_pos: Vector2, normal: Vector2, charge_tier: int, _was_recoil: bool) -> void:
	var n := normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector2.DOWN

	# Chrono Surge overdrive trigger when reaching Tier 3+
	# (Note: Overclock Capacitor bounce retention boost is applied directly inside Player._handle_wall_collision)
	if RunManager.has_fusion("chrono_surge") and charge_tier >= 3:
		_activate_chrono_overdrive()

	# APEX FUSION: Prism Storm (wall_spark + split_shot)
	if RunManager.has_fusion("prism_storm"):
		if is_instance_valid(player) and player.has_method("fire_signature_weapon"):
			var fan_angles := [-0.30, 0.0, 0.30] # -17, 0, +17 deg
			var spawn_pos := hit_pos + n * 12.0
			var eff_tier := maxi(charge_tier, 1)
			for ang in fan_angles:
				var d := n.rotated(ang)
				player.fire_signature_weapon(spawn_pos, d, eff_tier, 0.5, false)
			VFXManager.spawn_burst(spawn_pos, Color(0.55, 0.95, 1.0), 10, 170.0, n, 70.0)
	else:
		# Starter Trait: Wall Spark (Rune-Spark) or Seismic Resonance (retains Lv.3 Wall Spark)
		var spark_lv := _effective_level("wall_spark", ["seismic_resonance"])
		if spark_lv > 0:
			var count: int = clampi(spark_lv, 1, 3)
			var angles := _spread_angles(count, 0.28)
			var dmg_mult: float = 0.55 * (1.0 + 0.20 * float(count - 1))
			var dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * dmg_mult, maxi(charge_tier, 1))
			var spawn_pos := hit_pos + n * 10.0
			for ang in angles:
				_spawn_spark_bolt(spawn_pos, n.rotated(ang), dmg, null, count >= 3, Color(0.35, 0.92, 1.0))
			VFXManager.spawn_burst(spawn_pos, Color(0.4, 0.88, 1.0), 6, 130.0, n, 55.0)


func _on_brake_fired(origin: Vector2, aim_dir: Vector2, charge_tier: int, _hero_id: String) -> void:
	var dir := aim_dir.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.UP

	# 1. Split Shot (Volley Split) — also retained by Prism Storm!
	var split_lv := _effective_level("split_shot", ["prism_storm"])
	if split_lv > 0 and is_instance_valid(player) and player.has_method("fire_signature_weapon"):
		var side_angles := _split_shot_angles(split_lv)
		for ang in side_angles:
			player.fire_signature_weapon(origin, dir.rotated(ang), charge_tier, 0.8, false)

	# 2. Gravity Snare (Vortex Snare) — also retained by Singularity Pinball!
	var snare_lv := _effective_level("gravity_snare", ["singularity_pinball"])
	if snare_lv > 0:
		var pull_radius: float = [0.0, 135.0, 170.0, 205.0][clampi(snare_lv, 0, 3)]
		var pull_strength: float = [0.0, 62.0, 90.0, 120.0][clampi(snare_lv, 0, 3)]
		var focal := origin + dir * 72.0
		_apply_gravity_pull(focal, pull_radius, pull_strength)
		_add_transient_ring(focal, pull_radius * 0.7, Color(0.68, 0.42, 1.0, 0.85), 0.28, true)

	# 3. APEX FUSION: Singularity Pinball vortex detonation!
	if RunManager.has_fusion("singularity_pinball") and _singularity_timer > 0.0:
		var blast_pos := _singularity_center if _singularity_center != Vector2.ZERO else origin
		var blast_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 1.45, maxi(charge_tier, 1))
		_spawn_shockwave(blast_pos, 135.0, blast_dmg, Color(0.75, 0.35, 1.0))
		VFXManager.add_camera_shake(0.32, dir)
		VFXManager.spawn_burst(blast_pos, Color(0.82, 0.45, 1.0), 18, 220.0, Vector2.RIGHT, 360.0)
		_singularity_timer = 0.0

	# 4. Shockwave Brake (Quake Brake) — also retained by Shatter Nova & Seismic Resonance!
	var quake_lv := _effective_level("shockwave_brake", ["shatter_nova", "seismic_resonance"])
	if quake_lv > 0:
		var radius: float = [0.0, 75.0, 105.0, 135.0][clampi(quake_lv, 0, 3)]
		var dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * (0.75 + 0.25 * float(quake_lv - 1)), maxi(charge_tier, 1))
		_spawn_shockwave(origin, radius, dmg, Color(1.0, 0.78, 0.32))

		# APEX FUSION: Seismic Resonance (wall_spark + shockwave_brake)
		# Last 2 wall hit points echo the shockwave simultaneously!
		if RunManager.has_fusion("seismic_resonance") and is_instance_valid(player) and "last_wall_hits" in player:
			var hits: Array = player.last_wall_hits
			var echo_count := mini(hits.size(), 2)
			for i in range(echo_count):
				var echo_pos: Vector2 = hits[hits.size() - 1 - i]
				_spawn_shockwave(echo_pos, radius * 0.92, dmg * 0.85, Color(0.42, 0.92, 1.0))
				VFXManager.spawn_burst(echo_pos, Color(0.42, 0.92, 1.0), 10, 160.0, Vector2.RIGHT, 360.0)

	# 5. APEX FUSION: Shatter Nova (shockwave_brake + cryo_wake)
	# Braking detonates ALL active Cryo Wake trail nodes simultaneously (3x vs chilled enemies!)
	if RunManager.has_fusion("shatter_nova") and not _cryo_nodes.is_empty():
		var base_shatter_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.65, maxi(charge_tier, 1))
		var enemies := get_tree().get_nodes_in_group("enemies")
		var hit_enemies: Dictionary = {} # cap per-enemy stacking cleanly so shatter feels nuclear without glitching
		for node_data in _cryo_nodes:
			var npos: Vector2 = node_data["pos"]
			_add_transient_ring(npos, 64.0, Color(0.55, 0.95, 1.0, 0.95), 0.26, false)
			VFXManager.spawn_burst(npos, Color(0.65, 0.95, 1.0), 8, 160.0, Vector2.RIGHT, 360.0)
			for e in enemies:
				if not is_instance_valid(e):
					continue
				var eid := e.get_instance_id()
				var count_hits: int = int(hit_enemies.get(eid, 0))
				if count_hits >= 2:
					continue
				if e.global_position.distance_squared_to(npos) <= 70.0 * 70.0:
					hit_enemies[eid] = count_hits + 1
					if e.has_method("apply_shatter_detonate"):
						e.apply_shatter_detonate(base_shatter_dmg)
					elif e.has_method("take_hit"):
						var mult := 3.0 if ("chill_timer" in e and float(e.chill_timer) > 0.0) else 1.0
						var hit_dir: Vector2 = (e.global_position - npos).normalized()
						e.take_hit(base_shatter_dmg * mult, hit_dir, "weapon", false, 80.0, charge_tier)
		VFXManager.add_camera_shake(0.35, dir)
		VFXManager.trigger_hitstop(0.025)
		_cryo_nodes.clear()


func _on_enemy_rammed(enemy: Node, charge_tier: int, killed: bool) -> void:
	var leech_lv := _effective_level("kinetic_leech", ["singularity_pinball"])
	if leech_lv > 0 and is_instance_valid(player):
		var boost_pct: float = [0.0, 0.15, 0.22, 0.30][clampi(leech_lv, 0, 3)]
		if player.has_method("boost_speed"):
			player.boost_speed(boost_pct)
		elif "velocity" in player and player.velocity.length() > 20.0:
			player.velocity = player.velocity.normalized() * minf(player.velocity.length() * (1.0 + boost_pct), 840.0)
		VFXManager.spawn_burst(player.global_position, Color(0.35, 1.0, 0.65), 6, 120.0, Vector2.RIGHT, 360.0)

		if killed and is_instance_valid(enemy) and enemy is Node2D:
			var enemy_2d := enemy as Node2D
			var boom_dmg: float = RunManager.get_ram_damage(_hero_base_ram_damage(), maxi(charge_tier, 1)) * (0.75 + 0.2 * float(leech_lv))
			_spawn_shockwave(enemy_2d.global_position, 68.0 + 10.0 * float(leech_lv), boom_dmg, Color(0.4, 1.0, 0.7))

	# APEX FUSION: Singularity Pinball — ramming pulls nearby foes into a trailing vortex!
	if RunManager.has_fusion("singularity_pinball"):
		_singularity_timer = SINGULARITY_DURATION
		var vel: Vector2 = player.velocity if "velocity" in player else Vector2.DOWN
		var trail_dir := -vel.normalized() if vel.length_squared() > 100.0 else Vector2.DOWN
		_singularity_center = player.global_position + trail_dir * 30.0
		_apply_gravity_pull(_singularity_center, SINGULARITY_RADIUS, 78.0)


func _on_bullet_grazed(bullet_pos: Vector2) -> void:
	var graze_lv := _effective_level("phase_graze", ["chrono_surge"])
	if graze_lv <= 0:
		return
	_trigger_phase_graze(bullet_pos, graze_lv)


func _trigger_phase_graze(bullet_pos: Vector2, graze_lv: int) -> void:
	if not is_instance_valid(player):
		return
	var focus_refill: float = [0.0, 0.20, 0.30, 0.40][clampi(graze_lv, 0, 3)]
	if player.has_method("add_focus_energy"):
		player.add_focus_energy(focus_refill)
	if player.has_method("add_charge_tier"):
		player.add_charge_tier(1)

	AudioManager.play_graze()
	VFXManager.spawn_burst(bullet_pos, Color(0.45, 0.95, 1.0), 8, 140.0, Vector2.RIGHT, 360.0)
	VFXManager.spawn_damage_number(player.global_position + Vector2(0, -18), "GRAZE!", Color(0.45, 0.95, 1.0), false)

	# Chrono Surge: check if graze bumped us to Tier 3+ AND fire homing lightning spark!
	if RunManager.has_fusion("chrono_surge"):
		var cur_tier: int = int(player.get("charge_tier")) if "charge_tier" in player else 0
		if cur_tier >= 3:
			_activate_chrono_overdrive()
		var target: Node2D = _find_nearest_enemy(player.global_position)
		var spark_dir: Vector2 = (target.global_position - player.global_position).normalized() if is_instance_valid(target) else Vector2.UP
		var dmg: float = RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.85, maxi(cur_tier, 2))
		_spawn_spark_bolt(player.global_position, spark_dir, dmg, target, false, Color(1.0, 0.90, 0.35))


func _activate_chrono_overdrive() -> void:
	_chrono_overdrive_timer = CHRONO_OVERDRIVE_DURATION
	if is_instance_valid(player):
		if player.has_method("grant_overdrive"):
			player.grant_overdrive(CHRONO_OVERDRIVE_DURATION)
		VFXManager.spawn_burst(player.global_position, Color(0.55, 0.95, 1.0), 14, 180.0, Vector2.RIGHT, 360.0)
		_add_transient_ring(player.global_position, CHRONO_EAT_RADIUS, Color(0.45, 0.95, 1.0, 0.9), 0.32, false)


func _apply_gravity_pull(center: Vector2, radius: float, strength: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var dist: float = e.global_position.distance_to(center)
		if dist > 6.0 and dist <= radius:
			var eff_strength := strength * (0.35 if ("is_boss" in e and bool(e.is_boss)) else 1.0)
			if e.has_method("apply_pull"):
				e.apply_pull(center, eff_strength)
			else:
				e.global_position = e.global_position.move_toward(center, eff_strength * 0.4)


func _spawn_spark_bolt(
	origin: Vector2,
	dir: Vector2,
	damage: float,
	homing_target: Node = null,
	pierce_one: bool = false,
	tint: Color = Color(0.35, 0.92, 1.0)
) -> void:
	if not is_instance_valid(entities_root):
		return
	var script_res := load("res://src/entities/player/weapons/spark_bolt.gd")
	if script_res == null:
		return
	var bolt: Node2D = script_res.new() as Node2D
	if bolt == null:
		return
	bolt.global_position = origin
	entities_root.add_child(bolt)
	if bolt.has_method("setup"):
		bolt.setup(dir, damage, homing_target, 560.0, 1 if pierce_one else 0, tint)


func _spawn_shockwave(origin: Vector2, max_radius: float, damage: float, color: Color) -> void:
	AudioManager.play_shockwave()
	var ring := VFXManager.spawn_shockwave_ring(origin, max_radius, color, 0.25, damage, true)
	if ring != null:
		return

	# Safe fallback if shockwave_ring.gd is unavailable
	for b in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b) and b.global_position.distance_to(origin) <= max_radius:
			b.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(origin) <= max_radius:
			if e.has_method("take_hit"):
				var hdir: Vector2 = (e.global_position - origin).normalized()
				e.take_hit(damage, hdir, "weapon", false, 90.0, 1)


func _find_nearest_enemy(origin: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d2: float = INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var enemy_2d := e as Node2D
		var d2: float = origin.distance_squared_to(enemy_2d.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy_2d
	return best


func _cryo_slow_for_level(lv: int) -> float:
	match clampi(lv, 1, 3):
		1:
			return 0.30
		2:
			return 0.45
		_:
			return 0.60


func _spread_angles(count: int, step_rad: float) -> Array[float]:
	var out: Array[float] = []
	if count <= 1:
		out.append(0.0)
		return out
	var start := -step_rad * 0.5 * float(count - 1)
	for i in range(count):
		out.append(start + step_rad * float(i))
	return out


func _split_shot_angles(lv: int) -> Array[float]:
	var out: Array[float] = []
	match clampi(lv, 1, 3):
		1:
			out.append(0.22 * _split_flip)
			_split_flip = -_split_flip
		2:
			out.append(-0.24)
			out.append(0.24)
		_:
			out.append(-0.30)
			out.append(0.30)
			out.append(0.14 * _split_flip)
			_split_flip = -_split_flip
	return out


func _add_transient_ring(pos: Vector2, max_radius: float, color: Color, duration: float, inward: bool) -> void:
	_transient_rings.append({
		"pos": pos,
		"max_radius": max_radius,
		"color": color,
		"timer": 0.0,
		"duration": duration,
		"inward": inward,
	})


func draw_effects(canvas: Node2D) -> void:
	# 1. Cryo Wake frost pools
	for node_data in _cryo_nodes:
		var pos: Vector2 = node_data["pos"]
		var alpha: float = clampf(float(node_data["timer"]) / maxf(float(node_data["max_time"]), 0.01), 0.0, 1.0)
		var fill_col := Color(0.35, 0.82, 1.0, 0.22 * alpha)
		var rim_col := Color(0.75, 0.96, 1.0, 0.58 * alpha)
		canvas.draw_circle(pos, CRYO_NODE_RADIUS, fill_col)
		canvas.draw_arc(pos, CRYO_NODE_RADIUS, 0.0, TAU, 14, rim_col, 1.5)
		# Tiny frost crystal cross in the center
		var arm := 6.0 * (0.6 + 0.4 * alpha)
		canvas.draw_line(pos + Vector2(-arm, 0), pos + Vector2(arm, 0), rim_col, 1.2)
		canvas.draw_line(pos + Vector2(0, -arm), pos + Vector2(0, arm), rim_col, 1.2)

	# 2. Singularity Pinball vortex swirl
	if _singularity_timer > 0.0:
		var fade := clampf(_singularity_timer / 0.5, 0.0, 1.0)
		var outer_col := Color(0.68, 0.32, 1.0, 0.35 * fade)
		var core_col := Color(0.95, 0.55, 1.0, 0.72 * fade)
		canvas.draw_circle(_singularity_center, 18.0, Color(0.35, 0.12, 0.6, 0.35 * fade))
		for k in range(3):
			var a0 := _singularity_angle + float(k) * (TAU / 3.0)
			canvas.draw_arc(_singularity_center, 34.0, a0, a0 + 1.35, 12, core_col, 2.2)
			canvas.draw_arc(_singularity_center, 58.0, -a0, -a0 + 1.15, 12, outer_col, 1.6)

	# 3. Chrono Surge overdrive bullet-eating shield
	if _chrono_overdrive_timer > 0.0 and is_instance_valid(player):
		var ppos: Vector2 = player.global_position
		var ratio := clampf(_chrono_overdrive_timer / CHRONO_OVERDRIVE_DURATION, 0.0, 1.0)
		var col := Color(0.45, 0.96, 1.0, 0.75 * ratio)
		canvas.draw_circle(ppos, CHRONO_EAT_RADIUS, Color(0.35, 0.9, 1.0, 0.14 * ratio))
		canvas.draw_arc(ppos, CHRONO_EAT_RADIUS, 0.0, TAU, 24, col, 2.5)
		canvas.draw_arc(ppos, CHRONO_EAT_RADIUS - 8.0, 0.0, TAU, 20, Color(1.0, 0.92, 0.55, 0.65 * ratio), 1.5)

	# 4. Transient rings (Gravity Snare pull / Shatter Nova burst)
	for r in _transient_rings:
		var t: float = clampf(float(r["timer"]) / maxf(float(r["duration"]), 0.01), 0.0, 1.0)
		var rad: float = lerpf(float(r["max_radius"]), 8.0, t) if bool(r["inward"]) else lerpf(10.0, float(r["max_radius"]), t)
		var col: Color = r["color"]
		col.a *= (1.0 - t)
		canvas.draw_arc(r["pos"], rad, 0.0, TAU, 20, col, 2.4 * (1.0 - t * 0.5))
