class_name CenserToad
extends BaseEnemy

enum ToadState { HOP, AIMING, COOLDOWN }

const AIM_DURATION := 1.05
const ORB_SPEED := 196.0

var _state: ToadState = ToadState.HOP
var _state_timer: float = 0.0
var _anchor_pos: Vector2 = Vector2(96.0, 140.0)
var _aim_dir: Vector2 = Vector2.DOWN
var _aim_locked: bool = false


func _configure_stats() -> void:
	enemy_id = "censer_toad"
	display_name = "Censer Toad"
	collision_radius = 13.0
	max_hp = 52.0 + float(wave_number) * 14.0
	move_speed = 54.0
	xp_value = 18.0
	shard_value = 5
	contact_damage = 1
	knockback_resistance = 0.30
	death_burst_color = Color(0.45, 0.88, 0.62)


func _on_spawn_ready() -> void:
	_pick_aqueduct_pad()
	_state = ToadState.HOP
	_state_timer = randf_range(0.7, 1.4)


func _pick_aqueduct_pad() -> void:
	var pads: Array[Vector2] = [
		Vector2(66.0, 140.0), Vector2(294.0, 140.0),
		Vector2(56.0, 260.0), Vector2(304.0, 260.0),
		Vector2(180.0, 108.0), Vector2(64.0, 420.0), Vector2(296.0, 420.0),
	]
	var p := get_player()
	var pick := pads[randi() % pads.size()]
	if p != null:
		var best_list: Array[Vector2] = []
		for pad in pads:
			if pad.distance_to(p.global_position) >= 120.0:
				best_list.append(pad)
		if not best_list.is_empty():
			pick = best_list[randi() % best_list.size()]
	_anchor_pos = pick + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))


func _tick_ai(delta: float, player: Node2D) -> void:
	set_attack_anim(_state == ToadState.AIMING)
	var cadence := get_depth_cadence_multiplier()
	var spd := get_effective_speed()

	match _state:
		ToadState.HOP:
			var to_pad := _anchor_pos - global_position
			velocity = to_pad.normalized() * spd if to_pad.length() > 8.0 else Vector2.ZERO
			_state_timer -= delta
			if _state_timer <= 0.0 and player != null:
				_state = ToadState.AIMING
				_state_timer = AIM_DURATION * cadence
				_aim_locked = false
				_aim_dir = (player.global_position - global_position).normalized()
				velocity = Vector2.ZERO
		ToadState.AIMING:
			velocity = Vector2.ZERO
			if player != null and not _aim_locked:
				_aim_dir = (player.global_position - global_position).normalized()
				if _state_timer <= 0.30:
					_aim_locked = true
			facing_dir = _aim_dir
			if _sprite != null:
				_sprite.flip_h = facing_dir.x < 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				_fire_twin_jade_spit()
				_state = ToadState.COOLDOWN
				_state_timer = 1.65 * cadence
		ToadState.COOLDOWN:
			velocity = velocity.move_toward(Vector2.ZERO, 120.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_pick_aqueduct_pad()
				_state = ToadState.HOP
				_state_timer = randf_range(0.9, 1.5)


func _fire_twin_jade_spit() -> void:
	var dir := _aim_dir.normalized() if _aim_dir.length_squared() > 0.001 else Vector2.DOWN
	var spd := ORB_SPEED * get_depth_bullet_speed_multiplier()
	for ang_deg in [-13.0, 13.0]:
		var d := dir.rotated(deg_to_rad(ang_deg))
		spawn_bullet(global_position + d * (collision_radius + 4.0), d * spd, "enemy_orb", 1)
	_hit_squash = Vector2(1.25, 0.78)
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		VFXManager.spawn_burst(global_position + dir * 10.0, Color(0.28, 0.96, 0.86), 8, 120.0, dir, 55.0)


func _draw_custom_overlay(canvas: Node2D) -> void:
	if _state == ToadState.AIMING:
		var prog := 1.0 - clampf(_state_timer / maxf(AIM_DURATION, 0.1), 0.0, 1.0)
		var col := Color(0.32, 0.98, 0.90, 0.55 + 0.40 * prog) if not _aim_locked else Color(1.0, 0.82, 0.30, 0.92)
		for ang_deg in [-13.0, 13.0]:
			var d := _aim_dir.rotated(deg_to_rad(ang_deg))
			canvas.draw_line(d * 10.0, d * (40.0 + 75.0 * prog), col, 1.6)
