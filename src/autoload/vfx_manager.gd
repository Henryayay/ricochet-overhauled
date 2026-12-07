extends Node

const DAMAGE_NUMBER_PATH := "res://src/vfx/damage_number.gd"
const SHOCKWAVE_RING_PATH := "res://src/entities/player/weapons/shockwave_ring.gd"
const MAX_ACTIVE_DAMAGE_NUMBERS := 20
const MAX_ACTIVE_BURSTS := 22

var camera: Camera2D = null
var base_time_scale: float = 1.0
var screen_shake_enabled: bool = true

var _is_hitstop_active: bool = false
var _hitstop_end_msec: int = 0
var _trauma: float = 0.0
var _shake_kick: Vector2 = Vector2.ZERO
var _last_ticks_usec: int = 0
var _rng := RandomNumberGenerator.new()

var _damage_number_script: Script = null
var _shockwave_ring_script: Script = null
var _recent_popups: Array[Dictionary] = []
var _active_damage_numbers: Array[Node] = []
var _active_bursts: Array[Node] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_last_ticks_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_delta := clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, 0.05)
	_last_ticks_usec = now_usec

	if _is_hitstop_active:
		if Time.get_ticks_msec() >= _hitstop_end_msec:
			_is_hitstop_active = false
			Engine.time_scale = base_time_scale

	if is_instance_valid(camera):
		if _trauma > 0.0 or _shake_kick.length_squared() > 0.01:
			_trauma = maxf(0.0, _trauma - real_delta * 2.8)
			_shake_kick = _shake_kick.lerp(Vector2.ZERO, clampf(real_delta * 18.0, 0.0, 1.0))
			var mag := _trauma * _trauma * 10.0
			var jitter := Vector2(
				_rng.randf_range(-mag, mag),
				_rng.randf_range(-mag, mag)
			)
			camera.offset = jitter + _shake_kick
		else:
			camera.offset = Vector2.ZERO


func set_base_time_scale(scale: float) -> void:
	base_time_scale = clampf(scale, 0.05, 2.0)
	if not _is_hitstop_active:
		Engine.time_scale = base_time_scale


func trigger_hitstop(real_sec: float) -> void:
	if real_sec <= 0.0:
		return
	var target_end := Time.get_ticks_msec() + int(real_sec * 1000.0)
	if not _is_hitstop_active or target_end > _hitstop_end_msec:
		_hitstop_end_msec = target_end
	_is_hitstop_active = true
	Engine.time_scale = 0.02


func set_screen_shake_enabled(enabled: bool) -> void:
	screen_shake_enabled = enabled
	if not screen_shake_enabled:
		_trauma = 0.0
		_shake_kick = Vector2.ZERO
		if is_instance_valid(camera):
			camera.offset = Vector2.ZERO


func add_camera_shake(trauma: float, dir: Vector2 = Vector2.ZERO) -> void:
	if not screen_shake_enabled:
		return
	_trauma = clampf(_trauma + trauma, 0.0, 1.0)
	if dir.length_squared() > 0.001:
		_shake_kick += dir.normalized() * clampf(trauma * 8.0, 1.5, 6.0)


func _get_vfx_parent() -> Node:
	var scene := get_tree().current_scene
	if scene != null:
		var entities := scene.get_node_or_null("Entities")
		if entities != null:
			return entities
		return scene
	return get_tree().root


func spawn_damage_number(world_pos: Vector2, text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	if _damage_number_script == null and ResourceLoader.exists(DAMAGE_NUMBER_PATH):
		_damage_number_script = load(DAMAGE_NUMBER_PATH)
	if _damage_number_script == null:
		return
	var now_ms := Time.get_ticks_msec()
	var stack_count := 0
	for i in range(_recent_popups.size() - 1, -1, -1):
		var rec: Dictionary = _recent_popups[i]
		if now_ms - int(rec["t"]) > 240:
			_recent_popups.remove_at(i)
		elif (rec["pos"] as Vector2).distance_squared_to(world_pos) <= 28.0 * 28.0:
			stack_count += 1
	_recent_popups.append({"pos": world_pos, "t": now_ms})
	var y_stagger := -8.0 - float(mini(stack_count, 4)) * 13.0
	_prune_active_list(_active_damage_numbers)
	while _active_damage_numbers.size() >= MAX_ACTIVE_DAMAGE_NUMBERS:
		var oldest: Node = _active_damage_numbers.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var node: Node2D = _damage_number_script.new()
	node.global_position = world_pos + Vector2(_rng.randf_range(-5.0, 5.0), y_stagger)
	_get_vfx_parent().add_child(node)
	_active_damage_numbers.append(node)
	if node.has_method("setup"):
		node.setup(text, color, is_crit)


func spawn_burst(
	world_pos: Vector2,
	color: Color,
	count: int = 8,
	speed: float = 120.0,
	dir: Vector2 = Vector2.ZERO,
	spread_deg: float = 360.0
) -> void:
	_prune_active_list(_active_bursts)
	while _active_bursts.size() >= MAX_ACTIVE_BURSTS:
		var oldest_b: Node = _active_bursts.pop_front()
		if is_instance_valid(oldest_b):
			oldest_b.queue_free()

	var burst := _PixelBurstNode.new()
	burst.global_position = world_pos
	burst.z_index = 45
	burst.configure(color, mini(count, 16), speed, dir, spread_deg, _rng)
	_get_vfx_parent().add_child(burst)
	_active_bursts.append(burst)


func _prune_active_list(list: Array[Node]) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]) or list[i].is_queued_for_deletion():
			list.remove_at(i)


func spawn_shockwave_ring(
	world_pos: Vector2,
	max_radius: float,
	color: Color = Color(0.4, 0.92, 1.0),
	duration: float = 0.25,
	damage: float = 0.0,
	clear_bullets: bool = true
) -> Node2D:
	if _shockwave_ring_script == null and ResourceLoader.exists(SHOCKWAVE_RING_PATH):
		_shockwave_ring_script = load(SHOCKWAVE_RING_PATH)
	if _shockwave_ring_script == null:
		return null
	var ring: Node2D = _shockwave_ring_script.new()
	ring.global_position = world_pos
	_get_vfx_parent().add_child(ring)
	if ring.has_method("setup"):
		ring.setup(max_radius, color, duration, damage, clear_bullets)
	return ring


class _PixelBurstNode extends Node2D:
	var _pos: PackedVector2Array = PackedVector2Array()
	var _vel: PackedVector2Array = PackedVector2Array()
	var _size: PackedFloat32Array = PackedFloat32Array()
	var _life: PackedFloat32Array = PackedFloat32Array()
	var _spark: PackedByteArray = PackedByteArray()
	var _age: float = 0.0
	var _lifetime: float = 0.40
	var _color: Color = Color.WHITE

	func configure(color: Color, count: int, speed: float, dir: Vector2, spread_deg: float, rng: RandomNumberGenerator) -> void:
		_color = color
		var n := maxi(count, 1)
		_pos.resize(n)
		_vel.resize(n)
		_size.resize(n)
		_life.resize(n)
		_spark.resize(n)
		var base_angle := dir.angle() if dir.length_squared() > 0.001 else 0.0
		var half_spread := deg_to_rad(spread_deg * 0.5)
		var full_circle := dir.length_squared() <= 0.001 or spread_deg >= 359.0
		for i in range(n):
			var angle := rng.randf_range(0.0, TAU) if full_circle else base_angle + rng.randf_range(-half_spread, half_spread)
			var is_spark := (i % 2 == 0)
			var spd := speed * (rng.randf_range(0.75, 1.45) if is_spark else rng.randf_range(0.35, 1.05))
			_pos[i] = Vector2.ZERO
			_vel[i] = Vector2.from_angle(angle) * spd
			_size[i] = rng.randf_range(1.8, 3.2) if is_spark else rng.randf_range(2.4, 4.8)
			_life[i] = rng.randf_range(0.16, 0.38)
			_spark[i] = 1 if is_spark else 0
		_lifetime = 0.40

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _lifetime:
			queue_free()
			return
		var n := _pos.size()
		var drag_spark := maxf(0.0, 1.0 - delta * 5.2)
		var drag_chunk := maxf(0.0, 1.0 - delta * 7.2)
		for i in range(n):
			var v := _vel[i]
			_pos[i] = _pos[i] + v * delta
			_vel[i] = v * (drag_spark if _spark[i] != 0 else drag_chunk)
		queue_redraw()

	func _draw() -> void:
		# Crisp initial 50ms impact flash core
		if _age < 0.055:
			var ft := 1.0 - (_age / 0.055)
			draw_circle(Vector2.ZERO, 9.0 * ft, Color(1.0, 0.92, 0.74, 0.65 * ft))
		var n := _pos.size()
		for i in range(n):
			var life: float = _life[i]
			if _age >= life:
				continue
			var t := 1.0 - (_age / life)
			var pos: Vector2 = _pos[i]
			var vel: Vector2 = _vel[i]
			var col := _color
			col.a = clampf(t * 1.2, 0.0, 1.0)
			if _spark[i] != 0 and vel.length_squared() > 900.0:
				var tail := pos - vel.normalized() * clampf(vel.length() * 0.042, 3.0, 12.0) * t
				draw_line(tail, pos, Color(1.0, 0.94, 0.80, col.a * 0.9), 1.6)
				draw_line(tail, pos, col, 1.2)
			else:
				var sz: float = _size[i] * maxf(0.4, t)
				draw_rect(Rect2(pos - Vector2(sz * 0.5 + 0.5, sz * 0.5 + 0.5), Vector2(sz + 1.0, sz + 1.0)), Color(0.04, 0.03, 0.03, col.a * 0.7))
				draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col)
