class_name TraitEngine
extends Node

## Ball x Pit Dual-Track Synergy Engine for Overhauled Ricochet.
## Powers all 8 Active Runes, 8 Tactical Passives, 6 Tier-1 Evolutions,
## and 3 Tier-2 Apex Hybrids with clean on-enemy statuses and crisp VFX.
## ZERO floor-circle spam. ZERO free bullet-wiping AoE. ZERO shotgun-fanning Vael.

const SPARK_BOLT_SCRIPT_PATH := "res://src/entities/player/weapons/spark_bolt.gd"

const RIME_SLOW: Array[float] = [0.0, 0.25, 0.35, 0.45]
const RIME_BRITTLE: Array[float] = [0.0, 0.20, 0.28, 0.35]
const VOID_RADIUS: Array[float] = [0.0, 32.0, 40.0, 48.0]
const VOID_STRENGTH: Array[float] = [0.0, 28.0, 38.0, 48.0]
const EXEC_THRESHOLD: Array[float] = [0.0, 0.15, 0.20, 0.24]
const PARRY_RADIUS: Array[float] = [0.0, 32.0, 38.0, 44.0]
const PARRY_COOLDOWN: Array[float] = [0.0, 2.5, 2.0, 1.5]

const BLOOD_SURGE_COST := 18.0
const GRAZE_CHARGE_CD := 0.35
const LIGHTNING_HIT_CD := 0.30
const VOID_TETHER_CD := 0.16
const HEMOPYRE_ENEMY_CD := 0.95
const FROST_SHATTER_ENEMY_CD := 1.50
const CRUSH_ENEMY_CD := 0.55
const RUPTURE_ENEMY_CD := 0.45
const CRYO_CRACK_ENEMY_CD := 0.50
const PRISM_REFRACT_ENEMY_CD := 0.40
const MAX_TRANSIENT_RINGS := 18
const MAX_CINDER_COALS := 3
const MAX_MAELSTROM_BEACONS := 2
const ARC_WIRE_TICK := 0.35

const ASTRAL_LINE_DURATION := 1.05
const ASTRAL_LINE_TICK := 0.35
const ASTRAL_LINE_MAX_ACTIVE := 2

const ECLIPSE_DURATION := 1.60
const ECLIPSE_PULL_RADIUS := 54.0
const ECLIPSE_TICK_INTERVAL := 0.45
const ECLIPSE_IMPLODE_RADIUS := 50.0

var player: Node2D = null
var entities_root: Node = null
var arena: Node = null

var _vfx_drawer: TraitEffectDrawer = null
var _spark_bolt_script: Script = null

# Sustain & cooldown state
var _parry_cd: float = 0.0
var _graze_charge_cd: float = 0.0
var _vamp_blood_charge: float = 0.0
var _chalice_kills: int = 0
var _counted_kill_ids: Dictionary = {}

# Per-enemy / per-trigger rate-limiters
var _lightning_cd: Dictionary = {}
var _void_tether_cd: Dictionary = {}
var _hemopyre_cd: Dictionary = {}
var _frost_shatter_cd: Dictionary = {}
var _crush_cd: Dictionary = {}
var _rupture_cd: Dictionary = {}
var _cryo_crack_cd: Dictionary = {}
var _prism_refract_cd: Dictionary = {}
var _reaper_bolt_hits: Dictionary = {}
var _wall_bounce_sonar_count: int = 0
var _launch_bounce_count: int = 0
var _last_wall_bounce_pos: Vector2 = Vector2.INF
var _cinder_superheat_timer: float = 0.0
var _echo_wake_pos: Vector2 = Vector2.INF
var _echo_wake_timer: float = 0.0

# Delayed Torin Phantom Echo flak aftershocks
var _pending_aftershocks: Array[Dictionary] = []

# Crisp transient visuals & active field effects (ZERO floor-circle spam!)
# _lightning_arcs: Array of {points: PackedVector2Array, color: Color, timer: float, duration: float, width: float}
var _lightning_arcs: Array[Dictionary] = []
# _astral_lines: Array of {points: PackedVector2Array, timer: float, max_time: float, tick_accum: float, damage: float, tier: int}
var _astral_lines: Array[Dictionary] = []
# _arc_wires: Array of {a: Vector2, b: Vector2, timer: float, max_time: float, tick_accum: float, lv: int, tier: int}
var _arc_wires: Array[Dictionary] = []
# _cinder_coals: Array of {pos: Vector2, timer: float, max_time: float, lv: int, dps: float}
var _cinder_coals: Array[Dictionary] = []
# _maelstrom_beacons: Array of {pos: Vector2, dir: Vector2, timer: float, max_time: float, lv: int, tier: int, arm_grace: float}
var _maelstrom_beacons: Array[Dictionary] = []
# _transient_rings: Array of {pos: Vector2, max_radius: float, color: Color, timer: float, duration: float, inward: bool}
var _transient_rings: Array[Dictionary] = []
# _eclipse_core: empty when inactive; single crisp dark-gold core when active
var _eclipse_core: Dictionary = {}


class TraitEffectDrawer extends Node2D:
	var engine: TraitEngine = null

	func _draw() -> void:
		if engine != null and is_instance_valid(engine):
			engine.draw_effects(self)


func _ready() -> void:
	if not is_in_group("trait_engine"):
		add_to_group("trait_engine")
	if ResourceLoader.exists(SPARK_BOLT_SCRIPT_PATH):
		_spark_bolt_script = load(SPARK_BOLT_SCRIPT_PATH)


func setup(p_player: Node, p_entities_root: Node, p_arena: Node) -> void:
	_disconnect_player()
	player = p_player as Node2D if is_instance_valid(p_player) and p_player is Node2D else null
	entities_root = p_entities_root if is_instance_valid(p_entities_root) else null
	arena = p_arena if is_instance_valid(p_arena) else null

	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_free()
		_vfx_drawer = null

	_vfx_drawer = TraitEffectDrawer.new()
	_vfx_drawer.name = "TraitEffectDrawer"
	_vfx_drawer.engine = self
	_vfx_drawer.z_index = 14
	if is_instance_valid(entities_root):
		entities_root.add_child(_vfx_drawer)
	else:
		add_child(_vfx_drawer)

	_connect_player()
	reset()


func reset() -> void:
	_parry_cd = 0.0
	_graze_charge_cd = 0.0
	_vamp_blood_charge = 0.0
	_chalice_kills = 0
	_counted_kill_ids.clear()

	_lightning_cd.clear()
	_void_tether_cd.clear()
	_hemopyre_cd.clear()
	_frost_shatter_cd.clear()
	_crush_cd.clear()
	_rupture_cd.clear()
	_cryo_crack_cd.clear()
	_prism_refract_cd.clear()
	_reaper_bolt_hits.clear()
	_wall_bounce_sonar_count = 0
	_launch_bounce_count = 0
	_last_wall_bounce_pos = Vector2.INF
	_cinder_superheat_timer = 0.0
	_echo_wake_pos = Vector2.INF
	_echo_wake_timer = 0.0

	_pending_aftershocks.clear()
	_lightning_arcs.clear()
	_astral_lines.clear()
	_arc_wires.clear()
	_cinder_coals.clear()
	_maelstrom_beacons.clear()
	_transient_rings.clear()
	_eclipse_core.clear()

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


# ------------------------------------------------------------------------------
# Stat & Trait Query Helpers
# ------------------------------------------------------------------------------

func _rune_level(rune_id: String) -> int:
	if RunManager == null:
		return 0
	return clampi(RunManager.get_rune_level(rune_id), 0, 3)


func _passive_level(passive_id: String) -> int:
	if RunManager == null:
		return 0
	return clampi(RunManager.get_passive_level(passive_id), 0, 3)


func _has_fusion(fusion_id: String) -> bool:
	return RunManager != null and RunManager.has_fusion(fusion_id)


func _status_potency() -> float:
	if RunManager != null and RunManager.has_method("get_status_potency_multiplier"):
		return float(RunManager.get_status_potency_multiplier())
	return 1.0


func _hero_base_weapon_damage() -> float:
	var hero := DataRegistry.get_hero(RunManager.current_hero_id)
	return hero.base_weapon_damage if hero != null else 50.0


func _is_enemy_alive(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var) or not (enemy_var is Node2D):
		return false
	if "_is_dead" in enemy_var and bool(enemy_var.get("_is_dead")):
		return false
	return true


func _is_enemy_boss(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	return "is_boss" in enemy_var and bool(enemy_var.get("is_boss"))


func _is_enemy_bleeding(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_bleeding"):
		return bool(enemy_var.call("is_bleeding"))
	return "bleed_stacks" in enemy_var and int(enemy_var.get("bleed_stacks")) > 0 and float(enemy_var.get("bleed_timer")) > 0.0


func _is_enemy_burning(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_burning"):
		return bool(enemy_var.call("is_burning"))
	return "burn_timer" in enemy_var and float(enemy_var.get("burn_timer")) > 0.0


func _is_enemy_chilled(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_chilled"):
		return bool(enemy_var.call("is_chilled"))
	return "chill_timer" in enemy_var and float(enemy_var.get("chill_timer")) > 0.0


func _is_enemy_marked(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_marked"):
		return bool(enemy_var.call("is_marked"))
	return "mark_stacks" in enemy_var and int(enemy_var.get("mark_stacks")) > 0


func _is_enemy_soaked(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_soaked"):
		return bool(enemy_var.call("is_soaked"))
	return "soak_timer" in enemy_var and float(enemy_var.get("soak_timer")) > 0.0


func _is_enemy_calcified(enemy_var: Variant) -> bool:
	if not is_instance_valid(enemy_var):
		return false
	if enemy_var.has_method("is_calcified"):
		return bool(enemy_var.call("is_calcified"))
	return "calcify_timer" in enemy_var and float(enemy_var.get("calcify_timer")) > 0.0


# ------------------------------------------------------------------------------
# Continuous Tick: Cooldowns, Delayed Echoes, Astral Lines, Eclipse Core, VFX
# ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var real_delta := clampf(delta / maxf(Engine.time_scale, 0.001), 0.0, 0.05)
	var needs_redraw := false

	if _parry_cd > 0.0:
		_parry_cd = maxf(0.0, _parry_cd - delta)
	if _graze_charge_cd > 0.0:
		_graze_charge_cd = maxf(0.0, _graze_charge_cd - real_delta)

	_decay_cooldown_dict(_lightning_cd, delta)
	_decay_cooldown_dict(_void_tether_cd, delta)
	_decay_cooldown_dict(_hemopyre_cd, delta)
	_decay_cooldown_dict(_frost_shatter_cd, delta)
	_decay_cooldown_dict(_crush_cd, delta)
	_decay_cooldown_dict(_rupture_cd, delta)
	_decay_cooldown_dict(_cryo_crack_cd, delta)
	_decay_cooldown_dict(_prism_refract_cd, delta)
	if _cinder_superheat_timer > 0.0:
		_cinder_superheat_timer = maxf(0.0, _cinder_superheat_timer - delta)
	if _echo_wake_timer > 0.0:
		_echo_wake_timer = maxf(0.0, _echo_wake_timer - delta)

	# 1. Delayed Torin Phantom Echo flak aftershocks
	if not _pending_aftershocks.is_empty():
		for i in range(_pending_aftershocks.size() - 1, -1, -1):
			var entry: Dictionary = _pending_aftershocks[i]
			entry["timer"] = float(entry["timer"]) - delta
			if float(entry["timer"]) <= 0.0:
				_pending_aftershocks.remove_at(i)
				if RunManager.is_run_active and is_instance_valid(player) and player.has_method("fire_signature_weapon"):
					var origin: Vector2 = entry["origin"]
					var dir: Vector2 = entry["dir"]
					var tier: int = int(entry["tier"])
					var pscale: float = float(entry["power_scale"])
					player.call("fire_signature_weapon", origin, dir, tier, pscale, false)
					AudioManager.play_flak_shot(maxi(tier - 1, 0))
					VFXManager.spawn_burst(origin + dir * 10.0, Color(0.84, 0.56, 1.0), 8, 150.0, dir, 48.0)

	# 2. Astral Lance crackling rail lines (Tier-1 Evolution: phantom_echo + storm_conduit)
	if not _astral_lines.is_empty():
		needs_redraw = true
		for i in range(_astral_lines.size() - 1, -1, -1):
			var line: Dictionary = _astral_lines[i]
			line["timer"] = float(line["timer"]) - delta
			if float(line["timer"]) <= 0.0:
				_astral_lines.remove_at(i)
				continue
			line["tick_accum"] = float(line["tick_accum"]) + delta
			if float(line["tick_accum"]) >= ASTRAL_LINE_TICK:
				line["tick_accum"] = float(line["tick_accum"]) - ASTRAL_LINE_TICK
				_tick_astral_line_zap(line)

	# 3. Eclipse Singularity core (Tier-2 Apex Hybrid: abyssal_maul + hemo_pyre)
	if not _eclipse_core.is_empty():
		needs_redraw = true
		_tick_eclipse_core(delta)

	# 4. Crisp jagged Chain Lightning & Storm Lance arcs
	if not _lightning_arcs.is_empty():
		needs_redraw = true
		for i in range(_lightning_arcs.size() - 1, -1, -1):
			var arc: Dictionary = _lightning_arcs[i]
			arc["timer"] = float(arc["timer"]) + delta
			if float(arc["timer"]) >= float(arc["duration"]):
				_lightning_arcs.remove_at(i)

	# 5. Subtle transient rings (Void Tether pull, Parry flash, Hemopyre/Permafrost burst)
	if not _transient_rings.is_empty():
		needs_redraw = true
		for i in range(_transient_rings.size() - 1, -1, -1):
			var ring: Dictionary = _transient_rings[i]
			ring["timer"] = float(ring["timer"]) + delta
			if float(ring["timer"]) >= float(ring["duration"]):
				_transient_rings.remove_at(i)

	# 6. Storm Conduit Arc Wires
	if not _arc_wires.is_empty():
		needs_redraw = true
		for i in range(_arc_wires.size() - 1, -1, -1):
			var wire: Dictionary = _arc_wires[i]
			wire["timer"] = float(wire["timer"]) - delta
			if float(wire["timer"]) <= 0.0:
				_arc_wires.remove_at(i)
				continue
			wire["tick_accum"] = float(wire["tick_accum"]) + delta
			if float(wire["tick_accum"]) >= ARC_WIRE_TICK:
				wire["tick_accum"] = float(wire["tick_accum"]) - ARC_WIRE_TICK
				_tick_arc_wire(wire)

	# 7. Ember Brand Cinder Coals (dashing through consumes -> superheats Burn + 32px spread)
	if not _cinder_coals.is_empty():
		needs_redraw = true
		var ppos := player.global_position
		for i in range(_cinder_coals.size() - 1, -1, -1):
			var coal: Dictionary = _cinder_coals[i]
			coal["timer"] = float(coal["timer"]) - delta
			if float(coal["timer"]) <= 0.0:
				_cinder_coals.remove_at(i)
				continue
			if ppos.distance_to(coal["pos"]) <= 20.0:
				_consume_cinder_coal(i)

	# 8. Maelstrom Core Ricochet Beacons (dashing through detonates after brief arm grace)
	if not _maelstrom_beacons.is_empty():
		needs_redraw = true
		var ppos := player.global_position
		for i in range(_maelstrom_beacons.size() - 1, -1, -1):
			var beacon: Dictionary = _maelstrom_beacons[i]
			beacon["timer"] = float(beacon["timer"]) - delta
			beacon["arm_grace"] = maxf(0.0, float(beacon["arm_grace"]) - delta)
			if float(beacon["timer"]) <= 0.0:
				_maelstrom_beacons.remove_at(i)
				continue
			if float(beacon["arm_grace"]) <= 0.0 and ppos.distance_to(beacon["pos"]) <= 24.0:
				_detonate_maelstrom_beacon(i)

	if needs_redraw and is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _decay_cooldown_dict(dict: Dictionary, dt: float) -> void:
	if dict.is_empty():
		return
	var expired: Array = []
	for key in dict.keys():
		var rem: float = float(dict[key]) - dt
		if rem <= 0.0:
			expired.append(key)
		else:
			dict[key] = rem
	for key in expired:
		dict.erase(key)


# ------------------------------------------------------------------------------
# Weapon Hit Hook (called by RivetRailBolt & KickbackFlakPellet via group)
# ------------------------------------------------------------------------------

func on_weapon_hit_enemy(enemy_var: Variant, hit_dir: Vector2, charge_tier: int, result: Dictionary) -> void:
	if not RunManager.is_run_active:
		return
	if not is_instance_valid(enemy_var) or not (enemy_var is Node2D):
		return
	var enemy := enemy_var as Node2D
	var hit_pos := enemy.global_position
	var dir := hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector2.UP

	var was_killed: bool = bool(result.get("killed", false))
	var was_crit: bool = bool(result.get("crit", false))
	var is_bank_hit: bool = bool(result.get("is_bank_shot", false))
	var was_bleeding := _is_enemy_bleeding(enemy)
	var was_burning := _is_enemy_burning(enemy)
	var was_chilled := _is_enemy_chilled(enemy)

	var storm_lv := _rune_level("storm_conduit")
	var void_lv := _rune_level("void_tether")

	# Consume nearby Cinder Coals or detonate Maelstrom Beacons near impact
	_try_trigger_field_nodes_near(hit_pos, 26.0)

	if was_killed:
		_handle_enemy_killed(enemy, was_bleeding, was_crit, is_bank_hit, was_burning)
		if storm_lv > 0:
			_try_chain_lightning_from_hit(enemy, hit_pos, storm_lv, charge_tier)
		if void_lv > 0:
			_try_void_tether(hit_pos, void_lv, charge_tier)
		return

	if not _is_enemy_alive(enemy):
		return

	_apply_on_hit_runes_and_evolutions(enemy, dir, charge_tier, was_chilled, was_burning, is_bank_hit, was_crit)

	if storm_lv > 0:
		_try_chain_lightning_from_hit(enemy, hit_pos, storm_lv, charge_tier)
	if void_lv > 0:
		_try_void_tether(hit_pos, void_lv, charge_tier)


func _apply_on_hit_runes_and_evolutions(
	enemy: Node2D,
	dir: Vector2,
	charge_tier: int,
	was_chilled: bool,
	was_burning: bool,
	is_bank_hit: bool = false,
	was_crit: bool = false
) -> void:
	var potency := _status_potency()
	var crimson_lv := _rune_level("crimson_fang")
	var ember_lv := _rune_level("ember_brand")
	var rime_lv := _rune_level("rime_shard")
	var exec_lv := _rune_level("executioner_brand")

	# 1. Crimson Fang: Bleed 1 / 2 / 3 stacks + Rupture on charged/heavy knock hits
	if crimson_lv > 0 and enemy.has_method("apply_bleed"):
		var had_bleed := _is_enemy_bleeding(enemy)
		enemy.call("apply_bleed", crimson_lv, 4.0)
		if had_bleed and (charge_tier >= 2 or is_bank_hit):
			_try_crimson_rupture(enemy, dir, charge_tier, crimson_lv)

	# 2. Ember Brand: Burn DoT dps = (7 + 4*lv) * potency (+Cinder Coal superheat!)
	if ember_lv > 0 and enemy.has_method("apply_burn"):
		var dps := (7.0 + 4.0 * float(ember_lv)) * potency
		if _cinder_superheat_timer > 0.0:
			dps *= (1.0 + [0.0, 0.25, 0.35, 0.45][clampi(ember_lv, 1, 3)])
		enemy.call("apply_burn", dps, 3.5)

	# 3. Rime Shard: Clean on-enemy Frostbite + Brittle + Cryo-Crack ice shard on Bank/T2+ hit
	if rime_lv > 0 and enemy.has_method("apply_chill"):
		enemy.call("apply_chill", 3.2, RIME_SLOW[rime_lv], RIME_BRITTLE[rime_lv] * potency)
		if (is_bank_hit or charge_tier >= 2) and was_chilled:
			_try_cryo_crack(enemy, dir, charge_tier, rime_lv)

	# 4. Executioner's Brand: Hunter's Mark stack
	if exec_lv > 0 and enemy.has_method("apply_mark"):
		enemy.call("apply_mark", 1, 6.0)

	# 4b. Tidal Crest (Universal): Soak + 36px forward Hydro-Surge shoving foes toward walls
	var tidal_lv := _rune_level("tidal_crest")
	if tidal_lv > 0 and _is_enemy_alive(enemy):
		if enemy.has_method("apply_soak"):
			enemy.call("apply_soak", 4.5)
		_trigger_tidal_splash(enemy, dir, charge_tier, tidal_lv)

	# 4c. Sandstone Seal (Universal): Calcify + knockback slam nudge
	var seal_lv := _rune_level("sandstone_seal")
	if seal_lv > 0 and _is_enemy_alive(enemy):
		var calc_slow: float = [0.0, 0.20, 0.28, 0.35][clampi(seal_lv, 1, 3)]
		if enemy.has_method("apply_calcify"):
			enemy.call("apply_calcify", 4.0, calc_slow)
		if enemy.has_method("apply_pull") and not _is_enemy_boss(enemy):
			enemy.call("apply_pull", enemy.global_position + dir * 28.0, 48.0 + 16.0 * float(seal_lv))

	# 4d. Maelstrom Core (Rare, Universal): Bank hits plant 3.2s Beacons (max 2) that detonate on hit/dash
	var mael_lv := _rune_level("maelstrom_core")
	if mael_lv > 0 and _is_enemy_alive(enemy) and (is_bank_hit or charge_tier >= 1):
		_plant_maelstrom_beacon(enemy.global_position, dir, charge_tier, mael_lv)

	# 4e. Shatterglass Tide (Rare, Universal): Any status-afflicted foe refracts 2-3 aimed Prism Splinters
	var glass_lv := _rune_level("shatterglass_tide")
	var has_any_status := _is_enemy_soaked(enemy) or _is_enemy_chilled(enemy) or _is_enemy_bleeding(enemy) or _is_enemy_burning(enemy) or _is_enemy_calcified(enemy)
	if glass_lv > 0 and _is_enemy_alive(enemy) and has_any_status:
		var gid := enemy.get_instance_id()
		if not _frost_shatter_cd.has(gid):
			_frost_shatter_cd[gid] = 0.45
			var extra_b := RunManager.get_prism_extra_bounces() if RunManager != null and RunManager.has_method("get_prism_extra_bounces") else 0
			var s_count: int = 2 if glass_lv == 1 else 3
			var s_angles: Array = [-0.22, 0.22] if s_count == 2 else [-0.24, 0.0, 0.24]
			var s_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * [0.0, 0.32, 0.38, 0.45][glass_lv], maxi(charge_tier, 1))
			for ang in s_angles:
				var sdir := (-dir).rotated(float(ang)).normalized()
				_spawn_spark_bolt(enemy.global_position + sdir * 8.0, sdir, s_dmg, null, glass_lv >= 3, Color(0.60, 0.94, 1.0), false, 1 + extra_b)

	# 4f. Prism Aspect T2 (6+ Pips): Bank Crits refract twin ±22 deg aimed prism rays (0.4s CD)
	if _is_enemy_alive(enemy) and was_crit and is_bank_hit and RunManager != null and RunManager.get_aspect_tier("prism") >= 2:
		var pid := enemy.get_instance_id()
		if not _prism_refract_cd.has(pid):
			_prism_refract_cd[pid] = PRISM_REFRACT_ENEMY_CD
			var extra_pb := RunManager.get_prism_extra_bounces()
			var pdmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.38, maxi(charge_tier, 1))
			for ang in [-0.384, 0.384]:
				var pdir := dir.rotated(float(ang)).normalized()
				_spawn_spark_bolt(enemy.global_position + pdir * 8.0, pdir, pdmg, null, false, Color(0.78, 0.66, 1.0), false, 1 + extra_pb)

	# 4g. Apex Hybrid: Tempest Refraction (+25 / -25 deg aimed crystal rays off Chilled/Calcified targets)
	if _is_enemy_alive(enemy) and _has_fusion("tempest_refraction") and (_is_enemy_chilled(enemy) or _is_enemy_calcified(enemy)):
		var rid := enemy.get_instance_id()
		if not _crush_cd.has(rid):
			_crush_cd[rid] = 0.45
			var extra_tb := RunManager.get_prism_extra_bounces() if RunManager != null and RunManager.has_method("get_prism_extra_bounces") else 0
			var r_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.58, maxi(charge_tier, 2))
			for ang in [-0.436, 0.436]:
				var rdir := dir.rotated(float(ang)).normalized()
				_spawn_spark_bolt(enemy.global_position + rdir * 8.0, rdir, r_dmg, null, true, Color(0.68, 0.98, 1.0), false, 1 + extra_tb)

	# 5. Tier-1 Evolution: Frost Shatter (rime_shard + ember_brand) -> Permafrost Fracture
	if _is_enemy_alive(enemy) and _has_fusion("frost_shatter"):
		var thermal_pair := (was_chilled and ember_lv > 0) or (was_burning and rime_lv > 0) or (_is_enemy_chilled(enemy) and _is_enemy_burning(enemy))
		if thermal_pair:
			_try_frost_shatter(enemy, dir, charge_tier)

	# 6. Tier-1 Evolution: Hemopyre (crimson_fang + ember_brand) -> Cauterize Hemorrhage
	if _is_enemy_alive(enemy) and _has_fusion("hemo_pyre"):
		if _is_enemy_bleeding(enemy) and _is_enemy_burning(enemy):
			_try_hemopyre(enemy, dir, charge_tier)

	# 7. Executioner's Brand: Instant Execute below 15% / 20% / 24% HP (non-bosses)
	if _is_enemy_alive(enemy) and exec_lv > 0:
		_try_execute_enemy(enemy, dir, charge_tier, exec_lv)


# ------------------------------------------------------------------------------
# Player Signal Handlers
# ------------------------------------------------------------------------------

func _on_launched(_dir: Vector2, _speed: float) -> void:
	_launch_bounce_count = 0
	_last_wall_bounce_pos = Vector2.INF


func _on_wall_bounced(hit_pos: Vector2, normal: Vector2, charge_tier: int, _was_recoil: bool) -> void:
	if not RunManager.is_run_active:
		return
	var n := normal.normalized() if normal.length_squared() > 0.001 else Vector2.DOWN
	_launch_bounce_count += 1

	# Storm Conduit: Tight Chain Lightning discharge + 2-wall Arc Wire stitching!
	var storm_lv := _rune_level("storm_conduit")
	if storm_lv > 0:
		_fire_chain_lightning(hit_pos, null, storm_lv, charge_tier, 78.0 + float(storm_lv) * 12.0)
		if _last_wall_bounce_pos != Vector2.INF and _last_wall_bounce_pos.distance_to(hit_pos) >= 48.0:
			_spawn_arc_wire(_last_wall_bounce_pos, hit_pos, storm_lv, charge_tier)
		_last_wall_bounce_pos = hit_pos

	# Volt Aspect Resonance (3+ Pips: +12% speed & +0.15s Focus every 2nd bounce; 6+ Pips: aimed static lance!)
	var volt_tier := RunManager.get_aspect_tier("volt") if RunManager != null and RunManager.has_method("get_aspect_tier") else 0
	if volt_tier >= 1 and (_launch_bounce_count % 2 == 0) and is_instance_valid(player):
		if player.has_method("boost_speed"):
			player.call("boost_speed", 0.12)
		if player.has_method("add_focus_energy"):
			player.call("add_focus_energy", 0.15)
		if volt_tier >= 2:
			var lance_dir := n
			if "velocity" in player:
				var pv := player.get("velocity") as Vector2
				if pv.length_squared() > 1.0:
					lance_dir = pv.normalized()
			var ldmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.35, maxi(charge_tier, 1))
			_spawn_spark_bolt(hit_pos + lance_dir * 6.0, lance_dir, ldmg, null, false, Color(0.32, 0.94, 1.0), false, 1, true)
			VFXManager.spawn_burst(hit_pos, Color(0.32, 0.94, 1.0), 6, 130.0, lance_dir, 50.0)

	# Void Tether: Tight inward micro-pull pulling foes cleanly into bank lines
	var void_lv := _rune_level("void_tether")
	if void_lv > 0:
		var pull_center := _clamp_to_arena(hit_pos + n * 24.0, 22.0)
		_try_void_tether(pull_center, void_lv, charge_tier)

	# Tier-2 Apex Hybrid: Tempest of Ruin -> Twin aimed ricochet Storm Lances along reflected bank angle!
	if _has_fusion("tempest_of_ruin"):
		var refl_dir: Vector2 = n
		if is_instance_valid(player) and "velocity" in player:
			var pvel := player.get("velocity") as Vector2
			if pvel.length_squared() > 1.0:
				refl_dir = pvel.normalized()
		_fire_tempest_storm_lances(hit_pos, refl_dir, charge_tier)

	# Active Rune (Rare): Abyssal Resonance -> every 3rd (Lv1) or 2nd (Lv2+) bounce emits 46-52px sonar ring
	var res_lv := _rune_level("abyssal_resonance")
	if res_lv > 0:
		_wall_bounce_sonar_count += 1
		var req := 3 if res_lv == 1 else 2
		if _wall_bounce_sonar_count % req == 0:
			_trigger_abyssal_sonar(hit_pos, charge_tier, res_lv)


func _on_brake_fired(origin: Vector2, aim_dir: Vector2, charge_tier: int, hero_id: String) -> void:
	if not RunManager.is_run_active:
		return
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP

	# 1. Tactical Passive: Parry Guard (STRICT bullet-in-window check, NEVER free AoE!)
	var parry_lv := _passive_level("parry_guard")
	if parry_lv > 0 and _parry_cd <= 0.0:
		_try_skill_parry(parry_lv, charge_tier)

	# 2. Active Rune: Phantom Echo (Vael 1 echo beam +1 bounce Lv.2+; Torin delayed flak aftershock)
	# Firing through a recent echo wake boosts echo power +20%!
	var echo_lv := _rune_level("phantom_echo")
	if echo_lv > 0 and is_instance_valid(player):
		var prism_extra := RunManager.get_prism_extra_bounces() if RunManager != null and RunManager.has_method("get_prism_extra_bounces") else 0
		var wake_mult := 1.20 if (_echo_wake_timer > 0.0 and _echo_wake_pos != Vector2.INF and origin.distance_to(_echo_wake_pos) <= 58.0) else 1.0
		_echo_wake_pos = origin
		_echo_wake_timer = 1.6
		var is_vael := (hero_id == "kip")
		if is_vael and player.has_method("fire_vael_echo_beam"):
			var power_scale: float = [0.0, 0.38, 0.50, 0.65][clampi(echo_lv, 1, 3)] * wake_mult
			var extra_bounces: int = (1 if echo_lv >= 2 else 0) + prism_extra
			player.call("fire_vael_echo_beam", origin, dir, charge_tier, power_scale, extra_bounces, 0.14)
		else:
			var flak_scale: float = [0.0, 0.35, 0.48, 0.60][clampi(echo_lv, 1, 3)] * wake_mult
			_pending_aftershocks.append({
				"timer": 0.16,
				"origin": origin,
				"dir": dir,
				"tier": charge_tier,
				"power_scale": flak_scale,
			})
		if wake_mult > 1.01:
			VFXManager.spawn_damage_number(origin + Vector2(0.0, -22.0), "ECHO +20%!", Color(0.80, 0.66, 1.0), false)

		# Tier-1 Evolution: Astral Lance -> crackling 1.4s Astral Rail Line across the path!
		if _has_fusion("astral_lance"):
			_spawn_astral_rail_line(origin, dir, charge_tier, is_vael)

	# 2b. Universal Tidal Crest Hydro-Surge on Brake-Fire (aimed forward 36px pulse)
	var tidal_lv := _rune_level("tidal_crest")
	if tidal_lv > 0:
		_trigger_tidal_splash_at(origin + dir * 24.0, dir, charge_tier, tidal_lv, null)

	# Zone 2 Tier-1 Evolution: Prismatic Undertow -> 3 aimed crystal rebound bolts along shot vector
	if _has_fusion("prismatic_undertow"):
		var pdmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.42, maxi(charge_tier, 1))
		for ang in [-0.22, 0.0, 0.22]:
			var pdir := dir.rotated(float(ang)).normalized()
			_spawn_spark_bolt(origin + pdir * 10.0, pdir, pdmg, null, false, Color(0.72, 0.88, 1.0), false, 1)

	# Zone 2 Tier-2 Apex Hybrid: Sovereign of the Deep -> twin piercing Jade Trident rays at Charge T3+
	if _has_fusion("sovereign_of_the_deep") and charge_tier >= 3:
		var tdmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.72, charge_tier)
		for ang in [-0.14, 0.14]:
			var tdir := dir.rotated(float(ang)).normalized()
			_spawn_spark_bolt(origin + tdir * 12.0, tdir, tdmg, null, true, Color(0.96, 0.86, 0.36), false, 2)
		_add_blood_surge_charge(1.5)

	# 3. Tier-2 Apex Hybrid: Eclipse Singularity -> single crisp 1.8s dark-gold Eclipse Core!
	if _has_fusion("eclipse_singularity"):
		_summon_eclipse_core(origin, dir, charge_tier)


func _on_enemy_rammed(enemy_var: Variant, charge_tier: int, killed: bool) -> void:
	if not RunManager.is_run_active:
		return
	if not is_instance_valid(enemy_var) or not (enemy_var is Node2D):
		return
	var enemy := enemy_var as Node2D
	var was_bleeding := _is_enemy_bleeding(enemy)
	var was_burning := _is_enemy_burning(enemy)
	var was_chilled := _is_enemy_chilled(enemy)

	if killed:
		_handle_enemy_killed(enemy, was_bleeding, false, charge_tier >= 2, was_burning)
		return

	if not _is_enemy_alive(enemy):
		return

	var hit_dir := Vector2.UP
	if is_instance_valid(player):
		var d := enemy.global_position - player.global_position
		if d.length_squared() > 0.001:
			hit_dir = d.normalized()

	# Tactical Passive: Iron Spurs OR Abyss Aspect T2 -> crack front shield on Charge T2+ ram
	var spurs_lv := _passive_level("iron_spurs")
	var abyss_t2 := (charge_tier >= 2 and RunManager != null and RunManager.get_aspect_tier("abyss") >= 2)
	if spurs_lv > 0 or abyss_t2:
		if spurs_lv > 0 and enemy.has_method("apply_bleed"):
			enemy.call("apply_bleed", spurs_lv, 4.0)
		if "has_front_shield" in enemy and bool(enemy.get("has_front_shield")):
			var cur_crack := float(enemy.get("shield_cracked_timer")) if "shield_cracked_timer" in enemy else 0.0
			var was_cracked := cur_crack > 0.0
			enemy.set("shield_cracked_timer", maxf(cur_crack, 2.5))
			if not was_cracked:
				VFXManager.spawn_damage_number(enemy.global_position + Vector2(0.0, -18.0), "SPUR CRACK!" if spurs_lv > 0 else "ABYSS CRACK!", Color(1.0, 0.72, 0.28), true)
				VFXManager.spawn_burst(enemy.global_position, Color(1.0, 0.72, 0.28), 10, 145.0, hit_dir, 120.0)

	# Crimson Fang Rupture on heavy ram into bleeding foe
	var crimson_lv := _rune_level("crimson_fang")
	if crimson_lv > 0 and was_bleeding and _is_enemy_alive(enemy):
		_try_crimson_rupture(enemy, hit_dir, charge_tier, crimson_lv)

	# Ram hits also trigger active on-hit runes & combos
	_apply_on_hit_runes_and_evolutions(enemy, hit_dir, charge_tier, was_chilled, was_burning, charge_tier >= 2, false)


func _on_bullet_grazed(bullet_pos: Vector2) -> void:
	if not RunManager.is_run_active or not is_instance_valid(player):
		return
	var tempo_lv := _passive_level("tempo_surge")
	if tempo_lv <= 0:
		return

	# Restore 0.25 + 0.10*lv Focus energy (+ Zone 2 Belltower Shrine graze bonus)
	var focus_refill := 0.25 + 0.10 * float(tempo_lv)
	if MetaManager != null and MetaManager.has_method("get_focus_graze_bonus"):
		focus_refill += float(MetaManager.call("get_focus_graze_bonus"))
	if player.has_method("add_focus_energy"):
		player.call("add_focus_energy", focus_refill)

	AudioManager.play_graze()
	VFXManager.spawn_burst(bullet_pos, Color(0.45, 0.94, 1.0), 7, 130.0, Vector2.ZERO, 360.0)

	# Grant +1 Charge Tier with 0.35s cooldown so one bullet cluster never instant-maxes
	if _graze_charge_cd <= 0.0:
		_graze_charge_cd = GRAZE_CHARGE_CD
		if player.has_method("add_charge_tier"):
			player.call("add_charge_tier", 1)
		VFXManager.spawn_damage_number(player.global_position + Vector2(0.0, -18.0), "TEMPO +1!", Color(0.45, 0.94, 1.0), false)


# ------------------------------------------------------------------------------
# Sustain & Kill Tracking (Vampiric Rune & Blood Chalice)
# ------------------------------------------------------------------------------

func _handle_enemy_killed(
	enemy_var: Variant,
	was_bleeding: bool,
	was_crit: bool,
	was_bank: bool = false,
	was_burning: bool = false
) -> void:
	if not is_instance_valid(enemy_var) or not (enemy_var is Object):
		return
	var eid: int = (enemy_var as Object).get_instance_id()
	if _counted_kill_ids.has(eid):
		return
	_counted_kill_ids[eid] = true
	if _counted_kill_ids.size() > 600:
		_counted_kill_ids.clear()
		_counted_kill_ids[eid] = true

	var enemy_2d := enemy_var as Node2D if enemy_var is Node2D else null
	var ember_lv := _rune_level("ember_brand")
	if ember_lv > 0 and enemy_2d != null and (was_burning or _is_enemy_burning(enemy_2d)):
		_spawn_cinder_coal(enemy_2d.global_position, ember_lv)

	var crimson_t2 := RunManager != null and RunManager.get_aspect_tier("crimson") >= 2

	# 1. Blood Chalice: +1 HP every 36 / 28 / 22 kills (at full HP grants Overblood next-shot DMG!)
	var chalice_lv := _passive_level("blood_chalice")
	var chalice_threshold := RunManager.get_blood_chalice_kill_threshold() if RunManager != null else 0
	if chalice_threshold > 0:
		_chalice_kills += 2 if (crimson_t2 and was_bank) else 1
		if _chalice_kills >= chalice_threshold:
			_chalice_kills -= chalice_threshold
			if is_instance_valid(player):
				var cur_hp := int(player.get("hp")) if "hp" in player else RunManager.current_hp
				var mx_hp := int(player.get("max_hp")) if "max_hp" in player else RunManager.max_hp
				if cur_hp >= mx_hp and player.has_method("grant_overblood_charge"):
					player.call("grant_overblood_charge", chalice_lv)
				elif player.has_method("heal"):
					player.call("heal", 1)
					AudioManager.play_pickup("heal")
					VFXManager.spawn_damage_number(player.global_position + Vector2(0.0, -24.0), "CHALICE +1 HP", Color(0.96, 0.30, 0.42), true)
					VFXManager.spawn_burst(player.global_position, Color(0.96, 0.28, 0.40), 12, 135.0, Vector2.ZERO, 360.0)
					_add_transient_ring(player.global_position, 42.0, Color(0.96, 0.28, 0.40, 0.85), 0.26, false)

	# 2. Vampiric Rune: Bleed or Bank-Crit kills build Blood Surge -> 18.0 heals +1 HP & 44px Crimson Pulse
	var vamp_lv := _rune_level("vampiric_rune")
	if vamp_lv > 0 and (was_bleeding or (was_crit and was_bank) or (crimson_t2 and was_bank)):
		var gain := 1.0 + 0.4 * float(vamp_lv - 1)
		if crimson_t2 and was_bank:
			gain += 1.0
		_add_blood_surge_charge(gain)


func _add_blood_surge_charge(amount: float) -> void:
	if amount <= 0.0:
		return
	var vamp_lv := _rune_level("vampiric_rune")
	if vamp_lv <= 0 and not _has_fusion("reaper_oath") and not _has_fusion("sirens_chalice") and not _has_fusion("sovereign_of_the_deep"):
		return
	_vamp_blood_charge += amount
	while _vamp_blood_charge >= BLOOD_SURGE_COST:
		_vamp_blood_charge -= BLOOD_SURGE_COST
		if is_instance_valid(player):
			if player.has_method("heal"):
				player.call("heal", 1)
			if vamp_lv > 0 and player.has_method("add_charge_tier"):
				player.call("add_charge_tier", 1)
			AudioManager.play_pickup("heal")
			VFXManager.spawn_damage_number(player.global_position + Vector2(0.0, -26.0), "BLOOD SURGE +1!", Color(0.98, 0.18, 0.32), true)
			VFXManager.spawn_burst(player.global_position, Color(0.96, 0.14, 0.28), 16, 155.0, Vector2.ZERO, 360.0)
			_add_transient_ring(player.global_position, 44.0, Color(0.96, 0.16, 0.30, 0.92), 0.28, false)


# ------------------------------------------------------------------------------
# Active Rune & Evolution Mechanics
# ------------------------------------------------------------------------------

func _try_chain_lightning_from_hit(source_enemy: Node2D, hit_pos: Vector2, storm_lv: int, charge_tier: int) -> void:
	var eid := source_enemy.get_instance_id()
	if _lightning_cd.has(eid):
		return
	_lightning_cd[eid] = LIGHTNING_HIT_CD
	_fire_chain_lightning(hit_pos, source_enemy, storm_lv, charge_tier, 78.0 + float(storm_lv) * 12.0)


func _fire_chain_lightning(
	start_pos: Vector2,
	exclude_enemy: Node2D,
	storm_lv: int,
	charge_tier: int,
	jump_range: float
) -> void:
	var jumps := clampi(storm_lv, 1, 3)
	var visited: Dictionary = {}
	if is_instance_valid(exclude_enemy):
		visited[exclude_enemy.get_instance_id()] = true

	var base_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * (0.24 + 0.08 * float(storm_lv)), maxi(charge_tier, 1))
	var has_glacial := _has_fusion("glacial_storm")
	var has_monsoon := _has_fusion("monsoon_arc")
	var cur_pos := start_pos
	var range_sq := jump_range * jump_range

	for _jump_idx in range(jumps):
		var target := _find_nearest_enemy_excluding(cur_pos, visited, range_sq)
		if not _is_enemy_alive(target):
			break
		visited[target.get_instance_id()] = true
		var target_pos := target.global_position
		var was_bleeding := _is_enemy_bleeding(target)
		var was_chilled := _is_enemy_chilled(target)
		var was_soaked := _is_enemy_soaked(target)

		var arc_dmg := base_dmg
		var arc_color := Color(0.45, 0.94, 1.0)
		var is_glacial_crit := has_glacial and was_chilled
		var is_monsoon_crit := has_monsoon and was_soaked
		if is_glacial_crit:
			arc_dmg *= 1.65
			arc_color = Color(0.75, 0.98, 1.0)
		if is_monsoon_crit:
			arc_dmg *= 1.65
			arc_color = Color(0.24, 0.98, 0.92)

		var hdir := (target_pos - cur_pos).normalized()
		if hdir.length_squared() < 0.001:
			hdir = Vector2.UP
		var res := {}
		if target.has_method("take_hit"):
			res = target.call("take_hit", arc_dmg, hdir, "lightning", storm_lv >= 3 or is_glacial_crit or is_monsoon_crit, 45.0, charge_tier)

		_add_lightning_arc(cur_pos, target_pos, arc_color, 0.18, 2.6 if (is_glacial_crit or is_monsoon_crit) else 2.0)

		if is_monsoon_crit:
			VFXManager.spawn_burst(target_pos, Color(0.24, 0.98, 0.92), 10, 165.0, Vector2.ZERO, 360.0)
			VFXManager.spawn_damage_number(target_pos + Vector2(0.0, -20.0), "MONSOON ARC!", Color(0.28, 1.0, 0.94), true)
		elif is_glacial_crit:
			VFXManager.spawn_burst(target_pos, Color(0.55, 0.96, 1.0), 10, 165.0, Vector2.ZERO, 360.0)
			VFXManager.spawn_burst(target_pos, Color(1.0, 0.90, 0.36), 6, 145.0, Vector2.ZERO, 360.0)
			VFXManager.spawn_damage_number(target_pos + Vector2(0.0, -20.0), "GLACIAL ARC!", Color(0.65, 0.98, 1.0), true)
		else:
			VFXManager.spawn_burst(target_pos, Color(0.52, 0.94, 1.0), 5, 115.0, hdir, 110.0)

		if bool(res.get("killed", false)):
			_handle_enemy_killed(target, was_bleeding, bool(res.get("crit", false)) or is_glacial_crit)

		cur_pos = target_pos


func _try_void_tether(center: Vector2, void_lv: int, charge_tier: int) -> void:
	# Spatial bucket key prevents 12 simultaneous flak pellets from stacking 12 pulls on one pixel
	var cell_key := "%d_%d" % [int(center.x / 24.0), int(center.y / 24.0)]
	if _void_tether_cd.has(cell_key):
		return
	_void_tether_cd[cell_key] = VOID_TETHER_CD
	_apply_void_tether(center, void_lv, charge_tier)


func _apply_void_tether(center: Vector2, void_lv: int, charge_tier: int) -> void:
	var radius := VOID_RADIUS[clampi(void_lv, 1, 3)]
	var strength := VOID_STRENGTH[clampi(void_lv, 1, 3)]
	var has_maul := _has_fusion("abyssal_maul")

	var tree := get_tree()
	if tree == null:
		return

	var pulled: Array[Node2D] = []
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var) or _is_enemy_boss(e_var):
			continue
		var enemy := e_var as Node2D
		var dist := enemy.global_position.distance_to(center)
		if dist > 6.0 and dist <= radius:
			if enemy.has_method("apply_pull"):
				enemy.call("apply_pull", center, strength)
			else:
				enemy.global_position = enemy.global_position.move_toward(center, strength * 0.45)
			pulled.append(enemy)
			if has_maul and enemy.has_method("apply_bleed"):
				enemy.call("apply_bleed", 2, 4.0)

	_add_transient_ring(center, radius * 0.85, Color(0.66, 0.36, 0.98, 0.78), 0.22, true)

	# Void Tether Billiard Clack + Tier-1 Evolution: Abyssal Maul Collision Crush (within 26px)!
	if pulled.size() >= 2 or (has_maul and pulled.size() >= 1):
		var clack_ratio: float = [0.0, 0.25, 0.35, 0.45][clampi(void_lv, 1, 3)]
		if has_maul:
			clack_ratio += 0.20
		if RunManager != null and RunManager.get_aspect_tier("abyss") >= 1:
			clack_ratio *= 1.35
		var crush_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * clack_ratio, maxi(charge_tier, 1))
		var all_enemies := tree.get_nodes_in_group("enemies")
		for e_var in pulled:
			if not _is_enemy_alive(e_var):
				continue
			var enemy := e_var as Node2D
			var eid := enemy.get_instance_id()
			if _crush_cd.has(eid):
				continue
			for other_var in all_enemies:
				if other_var == enemy or not _is_enemy_alive(other_var):
					continue
				var other := other_var as Node2D
				if enemy.global_position.distance_squared_to(other.global_position) <= 26.0 * 26.0:
					_crush_cd[eid] = CRUSH_ENEMY_CD
					var slam_dir := (enemy.global_position - other.global_position).normalized()
					if slam_dir.length_squared() < 0.001:
						slam_dir = Vector2.UP
					var was_bleeding := _is_enemy_bleeding(enemy)
					var res := {}
					if enemy.has_method("take_hit"):
						res = enemy.call("take_hit", crush_dmg, slam_dir, "crush", false, 35.0, charge_tier)
					VFXManager.spawn_burst(enemy.global_position, Color(0.84, 0.24, 0.72) if has_maul else Color(0.72, 0.50, 1.0), 7, 130.0, Vector2.ZERO, 360.0)
					VFXManager.spawn_damage_number(enemy.global_position + Vector2(0.0, -18.0), "CRUSH!" if has_maul else "CLACK!", Color(0.88, 0.32, 0.76) if has_maul else Color(0.76, 0.58, 1.0), true)
					if bool(res.get("killed", false)):
						_handle_enemy_killed(enemy, was_bleeding, bool(res.get("crit", false)))
					break


func _try_hemopyre(enemy: Node2D, hit_dir: Vector2, charge_tier: int) -> void:
	var eid := enemy.get_instance_id()
	if _hemopyre_cd.has(eid):
		return
	_hemopyre_cd[eid] = HEMOPYRE_ENEMY_CD

	var pos := enemy.global_position
	var burst_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.85, maxi(charge_tier, 1))
	var splash_dmg := burst_dmg * 0.40
	var was_bleeding := _is_enemy_bleeding(enemy)

	var main_res := {}
	if enemy.has_method("take_hit"):
		main_res = enemy.call("take_hit", burst_dmg, hit_dir, "explosion", true, 65.0, charge_tier)
	if bool(main_res.get("killed", false)):
		_handle_enemy_killed(enemy, was_bleeding, bool(main_res.get("crit", false)))

	# Tight 28px blood-ember splash
	var tree := get_tree()
	if tree != null:
		for other_var in tree.get_nodes_in_group("enemies"):
			if other_var == enemy or not _is_enemy_alive(other_var):
				continue
			var other := other_var as Node2D
			if other.global_position.distance_squared_to(pos) <= 28.0 * 28.0:
				var o_bleed := _is_enemy_bleeding(other)
				var sdir := (other.global_position - pos).normalized()
				var sres := {}
				if other.has_method("take_hit"):
					sres = other.call("take_hit", splash_dmg, sdir, "explosion", false, 45.0, charge_tier)
				if bool(sres.get("killed", false)):
					_handle_enemy_killed(other, o_bleed, bool(sres.get("crit", false)))

	_add_transient_ring(pos, 28.0, Color(1.0, 0.30, 0.16, 0.92), 0.22, false)
	VFXManager.spawn_burst(pos, Color(1.0, 0.32, 0.16), 10, 150.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_damage_number(pos + Vector2(0.0, -22.0), "HEMOPYRE!", Color(1.0, 0.38, 0.20), true)
	VFXManager.add_camera_shake(0.18, hit_dir)

	# Tier-2 Apex Hybrid: Crimson Sovereign launches 3 aimed non-homing piercing crimson daggers!
	if _has_fusion("crimson_sovereign"):
		_launch_soul_reaper_bolts(pos, hit_dir, charge_tier)


func _try_frost_shatter(enemy: Node2D, hit_dir: Vector2, charge_tier: int) -> void:
	var eid := enemy.get_instance_id()
	if _frost_shatter_cd.has(eid):
		return
	_frost_shatter_cd[eid] = FROST_SHATTER_ENEMY_CD

	var pos := enemy.global_position
	var was_bleeding := _is_enemy_bleeding(enemy)
	var is_boss := _is_enemy_boss(enemy)
	var shatter_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 1.45, maxi(charge_tier, 1))

	var res := {}
	if enemy.has_method("take_hit"):
		res = enemy.call("take_hit", shatter_dmg, hit_dir, "shatter", true, 70.0, charge_tier)

	if _is_enemy_alive(enemy) and not is_boss and enemy.has_method("apply_stun"):
		enemy.call("apply_stun", 0.5)

	_add_transient_ring(pos, 24.0, Color(0.62, 0.94, 1.0, 0.92), 0.20, false)
	VFXManager.spawn_burst(pos, Color(0.55, 0.94, 1.0), 12, 170.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_burst(pos, Color(1.0, 0.56, 0.22), 6, 130.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_damage_number(pos + Vector2(0.0, -22.0), "PERMAFROST!", Color(0.64, 0.96, 1.0), true)
	VFXManager.trigger_hitstop(0.022)

	if bool(res.get("killed", false)):
		_handle_enemy_killed(enemy, was_bleeding, true)
		if is_instance_valid(player) and player.has_method("try_refund_launch_shot"):
			player.call("try_refund_launch_shot")


func _try_execute_enemy(enemy: Node2D, hit_dir: Vector2, charge_tier: int, exec_lv: int) -> void:
	if _is_enemy_boss(enemy):
		return
	var max_hp_val: float = float(enemy.get("max_hp")) if "max_hp" in enemy else 0.0
	var hp_val: float = float(enemy.get("hp")) if "hp" in enemy else 0.0
	if max_hp_val <= 0.0 or hp_val <= 0.0:
		return
	var threshold := EXEC_THRESHOLD[clampi(exec_lv, 1, 3)]
	if (hp_val / max_hp_val) > threshold:
		return

	var pos := enemy.global_position
	var was_bleeding := _is_enemy_bleeding(enemy)
	var res := {}
	if enemy.has_method("take_hit"):
		res = enemy.call("take_hit", 9999.0, hit_dir, "execute", true, 0.0, charge_tier)

	VFXManager.spawn_damage_number(pos + Vector2(0.0, -24.0), "EXECUTE!", Color(0.98, 0.16, 0.28), true)
	VFXManager.spawn_burst(pos, Color(0.98, 0.16, 0.28), 14, 185.0, Vector2.ZERO, 360.0)
	VFXManager.trigger_hitstop(0.028)

	if bool(res.get("killed", false)):
		_handle_enemy_killed(enemy, was_bleeding, true)
		if is_instance_valid(player) and player.has_method("try_refund_launch_shot"):
			player.call("try_refund_launch_shot")

	# Tier-1 Evolution: Reaper's Oath -> +4.0 Blood Surge charge & jump 2 Mark stacks to nearest survivor!
	if _has_fusion("reaper_oath"):
		_add_blood_surge_charge(4.0)
		var exclude := {}
		exclude[enemy.get_instance_id()] = true
		var next_target := _find_nearest_enemy_excluding(pos, exclude, 280.0 * 280.0)
		if _is_enemy_alive(next_target):
			if next_target.has_method("apply_mark"):
				next_target.call("apply_mark", 2, 6.0)
			_add_lightning_arc(pos, next_target.global_position, Color(0.98, 0.20, 0.36), 0.22, 2.2)
			VFXManager.spawn_burst(next_target.global_position, Color(0.98, 0.20, 0.36), 8, 125.0, Vector2.ZERO, 360.0)

	# Tier-2 Apex Hybrid: Crimson Sovereign -> launch 3 aimed piercing ricochet crimson daggers!
	if _has_fusion("crimson_sovereign"):
		_launch_soul_reaper_bolts(pos, hit_dir, charge_tier)


# ------------------------------------------------------------------------------
# Tactical Passive: Skill-Timed Parry Guard
# ------------------------------------------------------------------------------

func _try_skill_parry(parry_lv: int, charge_tier: int) -> void:
	if not is_instance_valid(player):
		return
	var tree := get_tree()
	if tree == null:
		return

	var ppos := player.global_position
	var radius := PARRY_RADIUS[clampi(parry_lv, 1, 3)]
	var rad_sq := radius * radius

	var parried_bullets: Array[Node2D] = []
	for b_var in tree.get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(b_var) or not (b_var is Node2D):
			continue
		var b2d := b_var as Node2D
		if b2d.global_position.distance_squared_to(ppos) <= rad_sq:
			parried_bullets.append(b2d)

	# STRICT SKILL PARRY: NEVER trigger when no bullets are in the parry window!
	if parried_bullets.is_empty():
		return

	_parry_cd = PARRY_COOLDOWN[clampi(parry_lv, 1, 3)]

	var counter_dmg := RunManager.get_weapon_damage(
		_hero_base_weapon_damage() * (0.80 + 0.30 * float(parry_lv - 1)),
		maxi(charge_tier, 1)
	)
	var bolts_to_fire := mini(parried_bullets.size(), 5)
	var fired := 0

	for b2d in parried_bullets:
		if not is_instance_valid(b2d):
			continue
		var bpos := b2d.global_position
		if b2d.has_method("destroy_bullet"):
			b2d.call("destroy_bullet", true)
		else:
			b2d.queue_free()
		VFXManager.spawn_burst(bpos, Color(1.0, 0.88, 0.36), 6, 130.0, Vector2.ZERO, 360.0)
		if fired < bolts_to_fire:
			fired += 1
			var b_vel: Vector2 = b2d.get("velocity") if "velocity" in b2d else (bpos - ppos)
			var bdir := -b_vel.normalized() if b_vel.length_squared() > 0.001 else (bpos - ppos).normalized()
			if bdir.length_squared() < 0.001:
				bdir = Vector2.UP
			_spawn_spark_bolt(bpos, bdir, counter_dmg, null, false, Color(1.0, 0.88, 0.34), false, 1)

	if player.has_method("add_charge_tier"):
		player.call("add_charge_tier", 1)
	AudioManager.play_shield_block()
	VFXManager.trigger_hitstop(0.026)
	VFXManager.add_camera_shake(0.24, Vector2.UP)
	VFXManager.spawn_damage_number(ppos + Vector2(0.0, -24.0), "PARRY!", Color(1.0, 0.90, 0.36), true)
	_add_transient_ring(ppos, radius + 8.0, Color(1.0, 0.90, 0.38, 0.95), 0.24, false)


# ------------------------------------------------------------------------------
# Astral Lance (Tier-1 Evolution: phantom_echo + storm_conduit)
# ------------------------------------------------------------------------------

func _spawn_astral_rail_line(origin: Vector2, dir: Vector2, charge_tier: int, with_bounce: bool) -> void:
	if not is_instance_valid(player):
		return
	var space := player.get_world_2d().direct_space_state
	var pts := PackedVector2Array()
	pts.append(origin)

	var cur_pos := origin
	var cur_dir := dir.normalized()
	var max_dist := 860.0 if with_bounce else 230.0
	var seg_count := 2 if with_bounce else 1

	for _s in range(seg_count):
		var seg_end := cur_pos + cur_dir * max_dist
		var hit_wall := false
		var wall_normal := -cur_dir
		if space != null:
			var query := PhysicsRayQueryParameters2D.create(cur_pos, seg_end, 1)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				seg_end = hit["position"]
				wall_normal = (hit["normal"] as Vector2).normalized()
				hit_wall = true
		pts.append(seg_end)
		if not hit_wall or not with_bounce:
			break
		cur_dir = cur_dir.bounce(wall_normal).normalized()
		cur_pos = seg_end + wall_normal * 2.0

	var dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.28, maxi(charge_tier, 1))
	_astral_lines.append({
		"points": pts,
		"timer": ASTRAL_LINE_DURATION,
		"max_time": ASTRAL_LINE_DURATION,
		"tick_accum": ASTRAL_LINE_TICK * 0.65, # crisp fast initial zap
		"damage": dmg,
		"tier": charge_tier,
	})
	while _astral_lines.size() > ASTRAL_LINE_MAX_ACTIVE:
		_astral_lines.pop_front()
	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _tick_astral_line_zap(line: Dictionary) -> void:
	var pts: PackedVector2Array = line["points"]
	if pts.size() < 2:
		return
	var tree := get_tree()
	if tree == null:
		return

	var zap_dmg := float(line["damage"])
	var tier := int(line["tier"])
	var has_glacial := _has_fusion("glacial_storm")
	var zapped_ids: Dictionary = {}

	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		var eid := enemy.get_instance_id()
		if zapped_ids.has(eid):
			continue
		var epos := enemy.global_position
		var erad: float = float(enemy.get("collision_radius")) if enemy.get("collision_radius") != null else 12.0
		var hit_radius := erad + 6.0

		for seg_i in range(pts.size() - 1):
			var a := pts[seg_i]
			var b := pts[seg_i + 1]
			var closest := Geometry2D.get_closest_point_to_segment(epos, a, b)
			if epos.distance_squared_to(closest) <= hit_radius * hit_radius:
				zapped_ids[eid] = true
				var was_bleeding := _is_enemy_bleeding(enemy)
				var is_glacial_crit := has_glacial and _is_enemy_chilled(enemy)
				var dmg := zap_dmg * (1.75 if is_glacial_crit else 1.0)
				var hdir := (epos - closest).normalized()
				if hdir.length_squared() < 0.001:
					hdir = Vector2.UP
				var res := {}
				if enemy.has_method("take_hit"):
					res = enemy.call("take_hit", dmg, hdir, "lightning", is_glacial_crit, 25.0, tier)
				_add_lightning_arc(closest, epos, Color(0.68, 0.78, 1.0), 0.14, 1.8)
				VFXManager.spawn_burst(epos, Color(0.68, 0.78, 1.0), 4, 95.0, hdir, 120.0)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(enemy, was_bleeding, bool(res.get("crit", false)) or is_glacial_crit)
				break


# ------------------------------------------------------------------------------
# Tier-2 Apex Hybrids (Eclipse Singularity, Tempest of Ruin, Crimson Sovereign)
# ------------------------------------------------------------------------------

func _summon_eclipse_core(origin: Vector2, dir: Vector2, charge_tier: int) -> void:
	var core_pos := _clamp_to_arena(origin + dir * 85.0, 26.0)
	_eclipse_core = {
		"pos": core_pos,
		"timer": ECLIPSE_DURATION,
		"max_time": ECLIPSE_DURATION,
		"tick_accum": 0.0,
		"angle": 0.0,
		"tier": maxi(charge_tier, 1),
	}
	_add_transient_ring(core_pos, 52.0, Color(1.0, 0.72, 0.24, 0.85), 0.25, true)
	VFXManager.spawn_burst(core_pos, Color(1.0, 0.74, 0.24), 10, 130.0, Vector2.ZERO, 360.0)
	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _tick_eclipse_core(delta: float) -> void:
	var pos: Vector2 = _eclipse_core["pos"]
	_eclipse_core["timer"] = float(_eclipse_core["timer"]) - delta
	_eclipse_core["angle"] = float(_eclipse_core["angle"]) + delta * 5.2
	_eclipse_core["tick_accum"] = float(_eclipse_core["tick_accum"]) + delta

	var tree := get_tree()
	if tree != null:
		var enemies := tree.get_nodes_in_group("enemies")
		for e_var in enemies:
			if not _is_enemy_alive(e_var) or _is_enemy_boss(e_var):
				continue
			var enemy := e_var as Node2D
			var dist := enemy.global_position.distance_to(pos)
			if dist > 8.0 and dist <= ECLIPSE_PULL_RADIUS:
				if enemy.has_method("apply_pull"):
					enemy.call("apply_pull", pos, 155.0 * delta)
				else:
					enemy.global_position = enemy.global_position.move_toward(pos, 100.0 * delta)

		if float(_eclipse_core["tick_accum"]) >= ECLIPSE_TICK_INTERVAL:
			_eclipse_core["tick_accum"] = float(_eclipse_core["tick_accum"]) - ECLIPSE_TICK_INTERVAL
			var potency := _status_potency()
			var burn_dps := (7.0 + 4.0 * 3.0) * potency
			for e_var in enemies:
				if not _is_enemy_alive(e_var):
					continue
				var enemy := e_var as Node2D
				if enemy.global_position.distance_squared_to(pos) <= 50.0 * 50.0:
					if enemy.has_method("apply_bleed"):
						enemy.call("apply_bleed", 1, 4.0)
					if enemy.has_method("apply_burn"):
						enemy.call("apply_burn", burn_dps, 3.5)

	if float(_eclipse_core["timer"]) <= 0.0:
		var tier: int = int(_eclipse_core["tier"])
		_eclipse_core.clear()
		_implode_eclipse_core(pos, tier)


func _implode_eclipse_core(pos: Vector2, tier: int) -> void:
	var implode_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 1.20, maxi(tier, 2))
	var tree := get_tree()
	if tree != null:
		for e_var in tree.get_nodes_in_group("enemies"):
			if not _is_enemy_alive(e_var):
				continue
			var enemy := e_var as Node2D
			if enemy.global_position.distance_squared_to(pos) <= ECLIPSE_IMPLODE_RADIUS * ECLIPSE_IMPLODE_RADIUS:
				var was_bleeding := _is_enemy_bleeding(enemy)
				var hdir := (enemy.global_position - pos).normalized()
				if hdir.length_squared() < 0.001:
					hdir = Vector2.UP
				var res := {}
				if enemy.has_method("take_hit"):
					res = enemy.call("take_hit", implode_dmg, hdir, "explosion", true, 120.0, tier)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(enemy, was_bleeding, bool(res.get("crit", false)))

	AudioManager.play_shockwave()
	VFXManager.add_camera_shake(0.36, Vector2.UP)
	VFXManager.trigger_hitstop(0.028)
	VFXManager.spawn_burst(pos, Color(1.0, 0.76, 0.24), 18, 210.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_burst(pos, Color(0.95, 0.22, 0.34), 12, 165.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_damage_number(pos + Vector2(0.0, -20.0), "ECLIPSE!", Color(1.0, 0.80, 0.28), true)
	_add_transient_ring(pos, ECLIPSE_IMPLODE_RADIUS, Color(1.0, 0.76, 0.24, 0.95), 0.28, false)
	_add_transient_ring(pos, 64.0, Color(0.92, 0.22, 0.36, 0.85), 0.20, true)


func _trigger_tidal_splash(center_enemy: Node2D, dir: Vector2, charge_tier: int, tidal_lv: int) -> void:
	var cid := center_enemy.get_instance_id()
	var key := "tidal_%d" % cid
	if _crush_cd.has(key):
		return
	_crush_cd[key] = 0.28
	_trigger_tidal_splash_at(center_enemy.global_position, dir, charge_tier, tidal_lv, center_enemy)


func _trigger_tidal_splash_at(pos: Vector2, dir: Vector2, charge_tier: int, tidal_lv: int, exclude_enemy: Node2D = null) -> void:
	var splash_rad := 36.0
	var dmg_ratio: float = [0.0, 0.25, 0.35, 0.45][clampi(tidal_lv, 1, 3)]
	var splash_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * dmg_ratio, maxi(charge_tier, 1))
	var kb: float = 135.0 if tidal_lv >= 3 else (100.0 if tidal_lv == 2 else 70.0)
	_add_transient_ring(pos, splash_rad, Color(0.24, 0.88, 0.98, 0.86), 0.20, false)
	VFXManager.spawn_burst(pos, Color(0.32, 0.92, 1.0), 6, 125.0, dir, 140.0)
	var tree := get_tree()
	if tree == null:
		return
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var) or e_var == exclude_enemy:
			continue
		var other := e_var as Node2D
		if other.global_position.distance_to(pos) <= splash_rad:
			if other.has_method("apply_soak"):
				other.call("apply_soak", 4.0)
			var hdir := (other.global_position - pos).normalized()
			if hdir.length_squared() < 0.001:
				hdir = dir
			if other.has_method("take_hit"):
				var res: Dictionary = other.call("take_hit", splash_dmg, hdir, "tide", false, kb, charge_tier, charge_tier >= 2)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(other, _is_enemy_bleeding(other), bool(res.get("crit", false)), charge_tier >= 2, _is_enemy_burning(other))


func _try_crimson_rupture(enemy: Node2D, dir: Vector2, charge_tier: int, crimson_lv: int) -> void:
	var eid := enemy.get_instance_id()
	if _rupture_cd.has(eid):
		return
	var stacks := int(enemy.get("bleed_stacks")) if "bleed_stacks" in enemy else 0
	if stacks <= 0:
		return
	_rupture_cd[eid] = RUPTURE_ENEMY_CD
	var per_stack: float = [0.0, 0.12, 0.18, 0.24][clampi(crimson_lv, 1, 3)]
	var rupt_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * per_stack * float(mini(stacks, 6)), maxi(charge_tier, 1))
	var res := {}
	if enemy.has_method("take_hit"):
		res = enemy.call("take_hit", rupt_dmg, dir, "bleed", false, 45.0, charge_tier, charge_tier >= 2)
	VFXManager.spawn_burst(enemy.global_position, Color(0.95, 0.16, 0.28), 9, 155.0, dir, 120.0)
	VFXManager.spawn_damage_number(enemy.global_position + Vector2(0.0, -20.0), "RUPTURE!", Color(0.98, 0.24, 0.34), true)
	if bool(res.get("killed", false)):
		_handle_enemy_killed(enemy, true, bool(res.get("crit", false)), charge_tier >= 2, _is_enemy_burning(enemy))


func _try_cryo_crack(enemy: Node2D, dir: Vector2, charge_tier: int, rime_lv: int) -> void:
	var eid := enemy.get_instance_id()
	if _cryo_crack_cd.has(eid):
		return
	_cryo_crack_cd[eid] = CRYO_CRACK_ENEMY_CD
	if is_instance_valid(player) and player.has_method("add_focus_energy"):
		player.call("add_focus_energy", 0.10)
	var extra_b := RunManager.get_prism_extra_bounces() if RunManager != null and RunManager.has_method("get_prism_extra_bounces") else 0
	var dmg_ratio: float = [0.0, 0.32, 0.42, 0.52][clampi(rime_lv, 1, 3)]
	var shard_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * dmg_ratio, maxi(charge_tier, 1))
	var sdir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.UP
	_spawn_spark_bolt(enemy.global_position + sdir * 8.0, sdir, shard_dmg, null, rime_lv >= 3, Color(0.50, 0.94, 1.0), false, 1 + extra_b)
	VFXManager.spawn_burst(enemy.global_position, Color(0.55, 0.95, 1.0), 6, 120.0, sdir, 50.0)


func _spawn_cinder_coal(pos: Vector2, ember_lv: int) -> void:
	var cpos := _clamp_to_arena(pos, 18.0)
	var dps := (7.0 + 4.0 * float(ember_lv)) * _status_potency()
	_cinder_coals.append({
		"pos": cpos,
		"timer": 2.5,
		"max_time": 2.5,
		"lv": ember_lv,
		"dps": dps,
	})
	while _cinder_coals.size() > MAX_CINDER_COALS:
		_cinder_coals.pop_front()


func _consume_cinder_coal(idx: int) -> void:
	if idx < 0 or idx >= _cinder_coals.size():
		return
	var coal: Dictionary = _cinder_coals[idx]
	_cinder_coals.remove_at(idx)
	var pos: Vector2 = coal["pos"]
	var lv: int = int(coal["lv"])
	var dps: float = float(coal["dps"]) * (1.0 + [0.0, 0.25, 0.35, 0.45][clampi(lv, 1, 3)])
	_cinder_superheat_timer = 1.8
	_add_transient_ring(pos, 32.0, Color(1.0, 0.48, 0.16, 0.9), 0.22, false)
	VFXManager.spawn_burst(pos, Color(1.0, 0.56, 0.18), 8, 130.0, Vector2.ZERO, 360.0)
	VFXManager.spawn_damage_number(pos + Vector2(0.0, -16.0), "SUPERHEAT!", Color(1.0, 0.58, 0.20), false)
	var tree := get_tree()
	if tree != null:
		for e_var in tree.get_nodes_in_group("enemies"):
			if not _is_enemy_alive(e_var):
				continue
			var enemy := e_var as Node2D
			if enemy.global_position.distance_to(pos) <= 32.0 and enemy.has_method("apply_burn"):
				enemy.call("apply_burn", dps, 3.5)


func _plant_maelstrom_beacon(pos: Vector2, dir: Vector2, charge_tier: int, mael_lv: int) -> void:
	var bpos := _clamp_to_arena(pos, 20.0)
	for existing in _maelstrom_beacons:
		if (existing["pos"] as Vector2).distance_to(bpos) <= 44.0:
			return
	_maelstrom_beacons.append({
		"pos": bpos,
		"dir": dir,
		"timer": 3.2,
		"max_time": 3.2,
		"lv": mael_lv,
		"tier": maxi(charge_tier, 1),
		"arm_grace": 0.22,
	})
	while _maelstrom_beacons.size() > MAX_MAELSTROM_BEACONS:
		_maelstrom_beacons.pop_front()
	VFXManager.spawn_burst(bpos, Color(0.24, 0.92, 0.88), 6, 95.0, Vector2.ZERO, 360.0)


func _detonate_maelstrom_beacon(idx: int) -> void:
	if idx < 0 or idx >= _maelstrom_beacons.size():
		return
	var beacon: Dictionary = _maelstrom_beacons[idx]
	_maelstrom_beacons.remove_at(idx)
	_trigger_maelstrom_whirlpool(beacon["pos"], beacon["dir"], int(beacon["tier"]), int(beacon["lv"]))


func _try_trigger_field_nodes_near(pos: Vector2, radius: float) -> void:
	for i in range(_cinder_coals.size() - 1, -1, -1):
		if (pos.distance_to(_cinder_coals[i]["pos"]) <= radius):
			_consume_cinder_coal(i)
	for i in range(_maelstrom_beacons.size() - 1, -1, -1):
		if float(_maelstrom_beacons[i]["arm_grace"]) <= 0.0 and (pos.distance_to(_maelstrom_beacons[i]["pos"]) <= radius):
			_detonate_maelstrom_beacon(i)


func _spawn_arc_wire(a: Vector2, b: Vector2, storm_lv: int, charge_tier: int) -> void:
	_arc_wires.append({
		"a": a,
		"b": b,
		"timer": 1.8,
		"max_time": 1.8,
		"tick_accum": 0.20,
		"lv": storm_lv,
		"tier": maxi(charge_tier, 1),
	})
	while _arc_wires.size() > 1:
		_arc_wires.pop_front()


func _tick_arc_wire(wire: Dictionary) -> void:
	var a: Vector2 = wire["a"]
	var b: Vector2 = wire["b"]
	var lv: int = int(wire["lv"])
	var tier: int = int(wire["tier"])
	var ratio: float = [0.0, 0.30, 0.40, 0.52][clampi(lv, 1, 3)]
	var dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * ratio, tier)
	var tree := get_tree()
	if tree == null:
		return
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		var erad := float(enemy.get("collision_radius")) if enemy.get("collision_radius") != null else 12.0
		var closest := Geometry2D.get_closest_point_to_segment(enemy.global_position, a, b)
		if enemy.global_position.distance_to(closest) <= erad + 8.0 and enemy.has_method("take_hit"):
			var hdir := (enemy.global_position - closest).normalized()
			if hdir.length_squared() < 0.001:
				hdir = Vector2.UP
			var res: Dictionary = enemy.call("take_hit", dmg, hdir, "lightning", false, 35.0, tier, true)
			_add_lightning_arc(closest, enemy.global_position, Color(0.42, 0.90, 1.0), 0.14, 1.8)
			if bool(res.get("killed", false)):
				_handle_enemy_killed(enemy, _is_enemy_bleeding(enemy), bool(res.get("crit", false)), true, _is_enemy_burning(enemy))


func _trigger_maelstrom_whirlpool(center: Vector2, shot_dir: Vector2, charge_tier: int, mael_lv: int) -> void:
	var key := "mael_%d_%d" % [int(center.x / 28.0), int(center.y / 28.0)]
	if _void_tether_cd.has(key):
		return
	_void_tether_cd[key] = 0.22
	var has_abys_pool := _has_fusion("abyssal_whirlpool")
	var rad: float = 54.0 if has_abys_pool else [0.0, 42.0, 46.0, 50.0][clampi(mael_lv, 1, 3)]
	var pull_force: float = 48.0 if has_abys_pool else 32.0 + 8.0 * float(mael_lv)
	_add_transient_ring(center, rad, Color(0.22, 0.90, 0.88, 0.88), 0.26, true)
	var tree := get_tree()
	if tree == null:
		return
	var tick_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * [0.0, 0.38, 0.48, 0.60][clampi(mael_lv, 1, 3)], maxi(charge_tier, 1))
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		if enemy.global_position.distance_to(center) <= rad:
			if not _is_enemy_boss(enemy) and enemy.has_method("apply_pull"):
				enemy.call("apply_pull", center, pull_force)
			if enemy.has_method("take_hit"):
				var res: Dictionary = enemy.call("take_hit", tick_dmg, (center - enemy.global_position).normalized(), "whirlpool", false, 28.0, charge_tier, true)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(enemy, _is_enemy_bleeding(enemy), bool(res.get("crit", false)), true, _is_enemy_burning(enemy))

	# Leviathan Maelstrom Apex: fire aimed Monsoon lance along shot_dir through Soaked targets
	if _has_fusion("leviathan_maelstrom"):
		var seg_end := center + shot_dir * 260.0
		_add_lightning_arc(center, seg_end, Color(0.24, 0.96, 0.92), 0.22, 2.8)
		var lance_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.78, maxi(charge_tier, 2))
		for e_var in tree.get_nodes_in_group("enemies"):
			if not _is_enemy_alive(e_var):
				continue
			var enemy := e_var as Node2D
			var closest := Geometry2D.get_closest_point_to_segment(enemy.global_position, center, seg_end)
			if closest.distance_to(enemy.global_position) <= 14.0 and enemy.has_method("take_hit"):
				var res: Dictionary = enemy.call("take_hit", lance_dmg, shot_dir, "monsoon", true, 55.0, charge_tier, true)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(enemy, _is_enemy_bleeding(enemy), bool(res.get("crit", false)))


func _trigger_abyssal_sonar(center: Vector2, charge_tier: int, res_lv: int) -> void:
	var rad: float = [0.0, 46.0, 48.0, 52.0][clampi(res_lv, 1, 3)]
	var dmg_mult: float = [0.0, 0.30, 0.38, 0.48][clampi(res_lv, 1, 3)]
	var sonar_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * dmg_mult, maxi(charge_tier, 1))
	_add_transient_ring(center, rad, Color(0.38, 0.72, 1.0, 0.92), 0.25, false)
	var tree := get_tree()
	if tree == null:
		return
	for b in tree.get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(b) and b is Node2D and (b as Node2D).global_position.distance_to(center) <= rad:
			if b.has_method("destroy_bullet"):
				b.call("destroy_bullet", true)
			else:
				b.queue_free()
	var has_chalice := _has_fusion("sirens_chalice")
	var pinged_mark := false
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		if enemy.global_position.distance_to(center) <= rad:
			var soaked := _is_enemy_soaked(enemy)
			var bleeding := _is_enemy_bleeding(enemy)
			var d := sonar_dmg * (1.6 if soaked else 1.0)
			if res_lv >= 2 and not pinged_mark and enemy.has_method("apply_mark"):
				pinged_mark = true
				enemy.call("apply_mark", 1, 5.0)
			if enemy.has_method("take_hit"):
				var res: Dictionary = enemy.call("take_hit", d, (enemy.global_position - center).normalized(), "sonar", false, 60.0, charge_tier, true)
				if bool(res.get("killed", false)):
					_handle_enemy_killed(enemy, bleeding, bool(res.get("crit", false)), true, _is_enemy_burning(enemy))
			if has_chalice and (soaked or bleeding):
				_add_blood_surge_charge(1.8)


func _fire_tempest_storm_lances(origin: Vector2, reflected_dir: Vector2, charge_tier: int) -> void:
	if not is_instance_valid(player):
		return
	var space := player.get_world_2d().direct_space_state
	var tree := get_tree()
	var base_dir := reflected_dir.normalized() if reflected_dir.length_squared() > 0.001 else Vector2.UP
	var base_dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.85, maxi(charge_tier, 2))
	var potency := _status_potency()

	for angle_off in [-0.22, 0.22]:
		var cur_pos := origin + base_dir * 4.0
		var cur_dir := base_dir.rotated(angle_off).normalized()
		var hit_ids: Dictionary = {}

		for seg_idx in range(2):
			var seg_end := cur_pos + cur_dir * 780.0
			var hit_wall := false
			var wall_normal := -cur_dir
			if space != null:
				var query := PhysicsRayQueryParameters2D.create(cur_pos, seg_end, 1)
				query.collide_with_areas = false
				query.collide_with_bodies = true
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					seg_end = hit["position"]
					wall_normal = (hit["normal"] as Vector2).normalized()
					hit_wall = true

			_add_lightning_arc(cur_pos, seg_end, Color(0.55, 0.96, 1.0), 0.22, 2.8)

			if tree != null:
				for e_var in tree.get_nodes_in_group("enemies"):
					if not _is_enemy_alive(e_var):
						continue
					var target := e_var as Node2D
					var eid := target.get_instance_id()
					if hit_ids.has(eid):
						continue
					var tpos := target.global_position
					var erad: float = float(target.get("collision_radius")) if target.get("collision_radius") != null else 12.0
					var closest := Geometry2D.get_closest_point_to_segment(tpos, cur_pos, seg_end)
					if tpos.distance_to(closest) <= 5.5 + erad * 0.50:
						hit_ids[eid] = true
						var was_bleeding := _is_enemy_bleeding(target)
						var was_chilled := _is_enemy_chilled(target)
						var dmg := base_dmg * (1.65 if was_chilled else 1.0)
						var res := {}
						if target.has_method("take_hit"):
							res = target.call("take_hit", dmg, cur_dir, "lightning", was_chilled, 60.0, charge_tier, true)
						if _is_enemy_alive(target) and target.has_method("apply_chill"):
							target.call("apply_chill", 3.2, RIME_SLOW[3], RIME_BRITTLE[3] * potency)
						VFXManager.spawn_burst(tpos, Color(0.55, 0.96, 1.0), 9, 155.0, cur_dir, 90.0)
						if was_chilled:
							VFXManager.spawn_damage_number(tpos + Vector2(0.0, -20.0), "STORM LANCE!", Color(0.62, 0.98, 1.0), true)
						if bool(res.get("killed", false)):
							_handle_enemy_killed(target, was_bleeding, true)

			if not hit_wall:
				break
			cur_dir = cur_dir.bounce(wall_normal).normalized()
			cur_pos = seg_end + wall_normal * 2.0


func _launch_soul_reaper_bolts(origin: Vector2, aim_dir: Vector2, charge_tier: int) -> void:
	var dmg := RunManager.get_weapon_damage(_hero_base_weapon_damage() * 0.55, maxi(charge_tier, 1))
	var base_dir := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.UP
	for ang in [-0.26, 0.0, 0.26]:
		var dir := base_dir.rotated(ang).normalized()
		_spawn_spark_bolt(origin + dir * 6.0, dir, dmg, null, true, Color(0.96, 0.14, 0.28), true, 1)


func _on_soul_reaper_bolt_hit(body_var: Variant, bolt_id: int) -> void:
	if not RunManager.is_run_active:
		return
	if not is_instance_valid(body_var) or not (body_var is Node2D):
		return
	var body := body_var as Node2D
	if not body.is_in_group("enemies"):
		return
	var key := "%d_%d" % [bolt_id, body.get_instance_id()]
	if _reaper_bolt_hits.has(key):
		return
	_reaper_bolt_hits[key] = true
	if _reaper_bolt_hits.size() > 300:
		_reaper_bolt_hits.clear()

	if _is_enemy_alive(body):
		if body.has_method("apply_mark"):
			body.call("apply_mark", 1, 6.0)
		_add_blood_surge_charge(1.2)
		VFXManager.spawn_burst(body.global_position, Color(0.98, 0.16, 0.30), 6, 120.0, Vector2.ZERO, 360.0)
	else:
		_handle_enemy_killed(body, _is_enemy_bleeding(body), true)
		_add_blood_surge_charge(2.0)


# ------------------------------------------------------------------------------
# Projectile & Target Query Helpers
# ------------------------------------------------------------------------------

func _spawn_spark_bolt(
	origin: Vector2,
	dir: Vector2,
	damage: float,
	homing_target: Node = null,
	pierce_one: bool = false,
	tint: Color = Color(0.35, 0.92, 1.0),
	is_soul_reaper: bool = false,
	wall_bounces: int = 0,
	force_bank_shot: bool = false
) -> void:
	if not is_instance_valid(entities_root):
		return
	if _spark_bolt_script == null and ResourceLoader.exists(SPARK_BOLT_SCRIPT_PATH):
		_spark_bolt_script = load(SPARK_BOLT_SCRIPT_PATH)
	if _spark_bolt_script == null:
		return
	var bolt_var: Variant = _spark_bolt_script.new()
	if not is_instance_valid(bolt_var) or not (bolt_var is Node2D):
		return
	var bolt := bolt_var as Node2D
	bolt.global_position = origin
	entities_root.add_child(bolt)
	if bolt.has_method("setup"):
		bolt.call("setup", dir, damage, homing_target, 560.0, 1 if pierce_one else 0, tint, wall_bounces, force_bank_shot)
	if is_soul_reaper and bolt.has_signal("body_entered"):
		bolt.connect("body_entered", _on_soul_reaper_bolt_hit.bind(bolt.get_instance_id()))


func _find_nearest_enemy_excluding(origin: Vector2, exclude_ids: Dictionary, max_dist_sq: float) -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	var best: Node2D = null
	var best_d2 := max_dist_sq
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		if exclude_ids.has(enemy.get_instance_id()):
			continue
		var d2 := origin.distance_squared_to(enemy.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy
	return best


func _find_priority_storm_targets(origin: Vector2, count: int, max_dist_sq: float) -> Array[Node2D]:
	var tree := get_tree()
	var result: Array[Node2D] = []
	if tree == null:
		return result

	var candidates: Array[Dictionary] = []
	for e_var in tree.get_nodes_in_group("enemies"):
		if not _is_enemy_alive(e_var):
			continue
		var enemy := e_var as Node2D
		var d2 := origin.distance_squared_to(enemy.global_position)
		if d2 > max_dist_sq:
			continue
		var priority := 0
		if _is_enemy_chilled(enemy) or _is_enemy_marked(enemy):
			priority = 1
		candidates.append({"enemy": enemy, "prio": priority, "d2": d2})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["prio"]) != int(b["prio"]):
			return int(a["prio"]) > int(b["prio"])
		return float(a["d2"]) < float(b["d2"])
	)

	for i in range(mini(count, candidates.size())):
		var e_ref: Variant = candidates[i].get("enemy")
		if _is_enemy_alive(e_ref):
			result.append(e_ref as Node2D)
	return result


func _clamp_to_arena(pos: Vector2, margin: float) -> Vector2:
	if is_instance_valid(arena) and arena.has_method("clamp_point_inside_arena"):
		return arena.call("clamp_point_inside_arena", pos, margin)
	return pos.clamp(Vector2(28.0 + margin, 56.0 + margin), Vector2(332.0 - margin, 612.0 - margin))


# ------------------------------------------------------------------------------
# Crisp Procedural VFX Helpers & TraitEffectDrawer Rendering
# ------------------------------------------------------------------------------

func _add_lightning_arc(from_pos: Vector2, to_pos: Vector2, color: Color, duration: float = 0.18, width: float = 2.0) -> void:
	_lightning_arcs.append({
		"points": _build_jagged_lightning(from_pos, to_pos),
		"color": color,
		"timer": 0.0,
		"duration": duration,
		"width": width,
	})
	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func _build_jagged_lightning(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(a)
	var seg := b - a
	var seg_len := seg.length()
	if seg_len > 14.0:
		var steps := clampi(int(seg_len / 20.0), 3, 9)
		var perp := Vector2(-seg.y, seg.x) / seg_len
		var amp := clampf(seg_len * 0.09, 4.5, 13.0)
		for i in range(1, steps):
			var frac := float(i) / float(steps)
			var jitter := randf_range(-amp, amp)
			pts.append(a.lerp(b, frac) + perp * jitter)
	pts.append(b)
	return pts


func _add_transient_ring(pos: Vector2, max_radius: float, color: Color, duration: float, inward: bool) -> void:
	_transient_rings.append({
		"pos": pos,
		"max_radius": max_radius,
		"color": color,
		"timer": 0.0,
		"duration": duration,
		"inward": inward,
	})
	while _transient_rings.size() > MAX_TRANSIENT_RINGS:
		_transient_rings.pop_front()
	if is_instance_valid(_vfx_drawer):
		_vfx_drawer.queue_redraw()


func draw_effects(canvas: Node2D) -> void:
	_draw_arc_wires(canvas)
	_draw_cinder_coals(canvas)
	_draw_maelstrom_beacons(canvas)
	_draw_astral_lines(canvas)
	_draw_eclipse_core(canvas)
	_draw_lightning_arcs(canvas)
	_draw_transient_rings(canvas)


func _draw_arc_wires(canvas: Node2D) -> void:
	for wire in _arc_wires:
		var a: Vector2 = wire["a"]
		var b: Vector2 = wire["b"]
		var fade := clampf(float(wire["timer"]) / maxf(float(wire["max_time"]), 0.01), 0.0, 1.0)
		var jagged := _build_jagged_lightning(a, b)
		canvas.draw_line(a, b, Color(0.28, 0.84, 1.0, 0.25 * fade), 5.0)
		canvas.draw_polyline(jagged, Color(0.45, 0.94, 1.0, 0.85 * fade), 2.0)
		canvas.draw_circle(a, 4.0, Color(0.55, 0.98, 1.0, 0.9 * fade))
		canvas.draw_circle(b, 4.0, Color(0.55, 0.98, 1.0, 0.9 * fade))


func _draw_cinder_coals(canvas: Node2D) -> void:
	for coal in _cinder_coals:
		var pos: Vector2 = coal["pos"]
		var fade := clampf(float(coal["timer"]) / maxf(float(coal["max_time"]), 0.01), 0.0, 1.0)
		var pulse := 0.85 + 0.15 * sin(float(coal["timer"]) * 12.0)
		canvas.draw_circle(pos, 8.5 * pulse, Color(1.0, 0.40, 0.10, 0.35 * fade))
		canvas.draw_rect(Rect2(pos.x - 3.5, pos.y - 3.5, 7.0, 7.0), Color(1.0, 0.56, 0.16, 0.92 * fade))
		canvas.draw_rect(Rect2(pos.x - 1.5, pos.y - 1.5, 3.0, 3.0), Color(1.0, 0.92, 0.52, fade))


func _draw_maelstrom_beacons(canvas: Node2D) -> void:
	for beacon in _maelstrom_beacons:
		var pos: Vector2 = beacon["pos"]
		var fade := clampf(float(beacon["timer"]) / maxf(float(beacon["max_time"]), 0.01), 0.0, 1.0)
		var ang := float(beacon["timer"]) * 4.5
		var r := 9.0
		var pts := PackedVector2Array([
			pos + Vector2.from_angle(ang) * r,
			pos + Vector2.from_angle(ang + PI * 0.5) * r,
			pos + Vector2.from_angle(ang + PI) * r,
			pos + Vector2.from_angle(ang + PI * 1.5) * r,
		])
		canvas.draw_arc(pos, 13.0, 0.0, TAU, 16, Color(0.24, 0.92, 0.88, 0.55 * fade), 1.4)
		canvas.draw_colored_polygon(pts, Color(0.22, 0.88, 0.92, 0.88 * fade))
		canvas.draw_circle(pos, 2.5, Color(1.0, 0.92, 0.52, fade))


func _draw_lightning_arcs(canvas: Node2D) -> void:
	for arc in _lightning_arcs:
		var pts: PackedVector2Array = arc["points"]
		if pts.size() < 2:
			continue
		var t := clampf(float(arc["timer"]) / maxf(float(arc["duration"]), 0.01), 0.0, 1.0)
		var alpha := clampf(1.0 - t * t, 0.0, 1.0)
		var base_col: Color = arc["color"]
		var w := float(arc["width"])

		var glow_col := Color(base_col.r, base_col.g, base_col.b, 0.42 * alpha)
		var mid_col := Color(lerpf(base_col.r, 1.0, 0.35), lerpf(base_col.g, 0.94, 0.35), lerpf(base_col.b, 0.55, 0.25), 0.92 * alpha)
		var core_col := Color(1.0, 0.96, 0.78, alpha)

		canvas.draw_polyline(pts, glow_col, w * 2.5 * alpha)
		canvas.draw_polyline(pts, mid_col, maxf(1.2, w * alpha))
		canvas.draw_polyline(pts, core_col, maxf(0.9, w * 0.48 * alpha))


func _draw_astral_lines(canvas: Node2D) -> void:
	for line in _astral_lines:
		var pts: PackedVector2Array = line["points"]
		if pts.size() < 2:
			continue
		var fade := clampf(float(line["timer"]) / maxf(float(line["max_time"]), 0.01), 0.0, 1.0)
		var alpha := clampf(fade * 1.4, 0.0, 1.0)
		var outer_col := Color(0.54, 0.62, 1.0, 0.30 * alpha)
		var mid_col := Color(0.68, 0.88, 1.0, 0.76 * alpha)
		var core_col := Color(1.0, 0.96, 0.82, 0.88 * alpha)

		canvas.draw_polyline(pts, outer_col, 6.5 * alpha)
		canvas.draw_polyline(pts, mid_col, 2.4 * alpha)

		# Subtle animated electric crackle filament along the astral path
		for seg_i in range(pts.size() - 1):
			var crackle := _build_jagged_lightning(pts[seg_i], pts[seg_i + 1])
			canvas.draw_polyline(crackle, core_col, 1.15 * alpha)


func _draw_eclipse_core(canvas: Node2D) -> void:
	if _eclipse_core.is_empty():
		return
	var pos: Vector2 = _eclipse_core["pos"]
	var timer: float = float(_eclipse_core["timer"])
	var max_t: float = maxf(float(_eclipse_core["max_time"]), 0.01)
	var progress := clampf(1.0 - (timer / max_t), 0.0, 1.0)
	var ang: float = float(_eclipse_core["angle"])
	var pulse := 1.0 + 0.12 * sin(ang * 2.4)

	var outer_r := lerpf(34.0, 22.0, progress) * pulse
	canvas.draw_circle(pos, outer_r, Color(0.18, 0.04, 0.10, 0.34))
	canvas.draw_circle(pos, 11.5 * pulse, Color(0.05, 0.02, 0.06, 0.92))
	canvas.draw_arc(pos, 12.5 * pulse, 0.0, TAU, 20, Color(1.0, 0.78, 0.24, 0.95), 2.2)

	for k in range(2):
		var a0 := ang + float(k) * PI
		canvas.draw_arc(pos, outer_r, a0, a0 + 1.55, 14, Color(1.0, 0.72, 0.22, 0.85), 2.0)
		canvas.draw_arc(pos, outer_r + 12.0, -a0, -a0 + 1.25, 14, Color(0.95, 0.22, 0.34, 0.62), 1.6)


func _draw_transient_rings(canvas: Node2D) -> void:
	for ring in _transient_rings:
		var t := clampf(float(ring["timer"]) / maxf(float(ring["duration"]), 0.01), 0.0, 1.0)
		var rad := lerpf(float(ring["max_radius"]), 8.0, t) if bool(ring["inward"]) else lerpf(10.0, float(ring["max_radius"]), t)
		var col: Color = ring["color"]
		col.a *= (1.0 - t)
		canvas.draw_arc(ring["pos"], rad, 0.0, TAU, 22, col, maxf(1.0, 2.3 * (1.0 - t * 0.45)))
