class_name Pickup
extends Area2D

const ARENA_MIN := Vector2(34.0, 62.0)
const ARENA_MAX := Vector2(326.0, 606.0)

var kind: String = "xp" # "xp", "shard", "fusion_core", "heal"
var value: float = 10.0

var _pop_velocity: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _is_vacuumed: bool = false
var _homing_speed: float = 160.0
var _collected: bool = false
var _bob_phase: float = 0.0
var _sprite: Sprite2D = null
var _player_ref: Node2D = null

static var _sprite_lib_script: Script = null
static var _fallback_tex_cache: Dictionary = {}


static func spawn_into(parent: Node, world_pos: Vector2, p_kind: String, p_value: float = 10.0) -> Pickup:
	if parent == null:
		return null
	var p := Pickup.new()
	p.kind = p_kind
	p.value = p_value
	p.global_position = world_pos.clamp(ARENA_MIN, ARENA_MAX)
	parent.call_deferred("add_child", p)
	return p


func _ready() -> void:
	collision_layer = 0
	set_collision_layer_value(6, true) # Layer 6: Pickups
	collision_mask = 0
	set_collision_mask_value(3, true) # Layer 3: Player
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	add_to_group("pickups")

	_bob_phase = randf() * TAU
	var pop_angle := randf() * TAU
	var pop_speed := randf_range(75.0, 145.0)
	if kind == "fusion_core":
		pop_speed = randf_range(35.0, 65.0)
	_pop_velocity = Vector2.from_angle(pop_angle) * pop_speed

	_build_collision()
	_build_visuals()
	body_entered.connect(_on_body_entered)


func _build_collision() -> void:
	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0 if kind == "fusion_core" else 9.0
	shape_node.shape = circle
	add_child(shape_node)


func _build_visuals() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sprite_lib_script == null and ResourceLoader.exists("res://src/resources/sprite_library.gd"):
		_sprite_lib_script = load("res://src/resources/sprite_library.gd")
	if _sprite_lib_script != null:
		var tex: Variant = _sprite_lib_script.call("get_pickup_texture", kind)
		if tex is Texture2D:
			_sprite.texture = tex
	if _sprite.texture == null:
		_sprite.texture = _make_fallback_texture()
	add_child(_sprite)
	z_index = 4 if kind == "fusion_core" else 2
	queue_redraw()


func _make_fallback_texture() -> Texture2D:
	if _fallback_tex_cache.has(kind):
		return _fallback_tex_cache[kind] as Texture2D
	var sz := 16 if kind == "fusion_core" else 10
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var col := _get_accent_color()
	var center := Vector2(sz * 0.5, sz * 0.5)
	var rad := sz * 0.42
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d <= rad * 0.5:
				img.set_pixel(x, y, Color.WHITE)
			elif d <= rad:
				img.set_pixel(x, y, col)
			elif d <= rad + 1.0:
				img.set_pixel(x, y, Color(0.04, 0.05, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_fallback_tex_cache[kind] = tex
	return tex


func _get_accent_color() -> Color:
	match kind:
		"xp":
			return Color(0.28, 0.96, 0.78)
		"shard":
			return Color(1.0, 0.82, 0.28)
		"fusion_core":
			return Color(1.0, 0.92, 0.42)
		"heal":
			return Color(1.0, 0.32, 0.46)
		_:
			return Color(0.7, 0.9, 1.0)


func force_vacuum() -> void:
	_is_vacuumed = true
	_homing_speed = max(_homing_speed, 320.0)


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_age += delta

	if _player_ref == null or not is_instance_valid(_player_ref):
		var p := get_tree().get_first_node_in_group("player")
		if p is Node2D:
			_player_ref = p

	# Initial pop-out bounce settles cleanly inside the dungeon floor
	if _pop_velocity.length_squared() > 4.0:
		global_position += _pop_velocity * delta
		_pop_velocity = _pop_velocity.move_toward(Vector2.ZERO, 420.0 * delta)
		global_position = global_position.clamp(ARENA_MIN, ARENA_MAX)

	var attracted := _is_vacuumed
	if _player_ref != null and _age >= 0.14:
		var magnet_radius := 68.0
		if _player_ref.has_method("get_magnet_radius"):
			magnet_radius = float(_player_ref.call("get_magnet_radius"))
		if kind == "fusion_core":
			magnet_radius = max(magnet_radius, 88.0)

		var to_player := _player_ref.global_position - global_position
		var dist := to_player.length()
		if dist <= magnet_radius:
			attracted = true

		if attracted:
			var max_spd := 660.0 if _is_vacuumed else 520.0
			var accel := 1250.0 if _is_vacuumed else 880.0
			_homing_speed = min(_homing_speed + accel * delta, max_spd)
			if dist > 0.001:
				global_position += (to_player / dist) * _homing_speed * delta
			if dist <= 16.0:
				_collect(_player_ref)
				return

	if _sprite != null:
		var bob_amp := 3.0 if kind == "fusion_core" else 1.8
		var bob_freq := 5.5 if kind == "fusion_core" else 4.2
		_sprite.position.y = sin(_age * bob_freq + _bob_phase) * bob_amp
		if kind == "fusion_core":
			var pulse := 1.0 + 0.12 * sin(_age * 7.0)
			_sprite.scale = Vector2(pulse, pulse)

	if kind == "fusion_core":
		queue_redraw()


func _draw() -> void:
	var col := _get_accent_color()
	if kind == "fusion_core":
		var pulse := 0.5 + 0.5 * sin(_age * 6.5)
		draw_circle(Vector2.ZERO, 13.0 + pulse * 4.5, Color(col.r, col.g, col.b, 0.22))
		draw_arc(Vector2.ZERO, 11.0 + pulse * 3.0, 0.0, TAU, 24, Color(1.0, 0.96, 0.65, 0.78), 1.5)
		# Rotating star glints
		for i in range(4):
			var ang := _age * 2.2 + i * (PI * 0.5)
			var p1 := Vector2.from_angle(ang) * 9.0
			var p2 := Vector2.from_angle(ang) * (15.0 + pulse * 3.0)
			draw_line(p1, p2, Color(1.0, 0.95, 0.7, 0.85), 1.5)
	else:
		var glow_r := 7.0 if kind == "heal" else 5.5
		draw_circle(Vector2.ZERO, glow_r, Color(col.r, col.g, col.b, 0.18))


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body != null and body.is_in_group("player"):
		_collect(body)


func _collect(player: Node) -> void:
	if _collected:
		return
	_collected = true

	var col := _get_accent_color()
	match kind:
		"xp":
			if RunManager != null and RunManager.has_method("add_xp"):
				RunManager.add_xp(value)
			_play_pickup_sfx("xp")
			if VFXManager != null and VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, col, 4, 70.0, Vector2.ZERO, 360.0)
		"shard":
			var amt := int(max(1, round(value)))
			if RunManager != null and RunManager.has_method("add_run_shards"):
				RunManager.add_run_shards(amt)
			_play_pickup_sfx("shard")
			if VFXManager != null and VFXManager.has_method("spawn_burst"):
				VFXManager.spawn_burst(global_position, col, 5, 85.0, Vector2.ZERO, 360.0)
		"fusion_core":
			_play_pickup_sfx("fusion_core")
			if VFXManager != null:
				if VFXManager.has_method("spawn_shockwave_ring"):
					VFXManager.spawn_shockwave_ring(global_position, 96.0, Color(1.0, 0.92, 0.35), 0.35, 0.0, true)
				if VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(global_position, Color(1.0, 0.92, 0.4), 18, 165.0, Vector2.ZERO, 360.0)
				if VFXManager.has_method("spawn_damage_number"):
					VFXManager.spawn_damage_number(global_position + Vector2(0.0, -14.0), "FUSION CORE!", Color(1.0, 0.92, 0.35), true)
			if RunManager != null:
				if RunManager.has_method("notify_fusion_core_pickup"):
					RunManager.notify_fusion_core_pickup()
				elif RunManager.has_signal("fusion_core_picked_up"):
					RunManager.fusion_core_picked_up.emit()
		"heal":
			var heal_amt := int(max(1, round(value)))
			if player != null and player.has_method("heal"):
				player.call("heal", heal_amt)
			_play_pickup_sfx("heal")
			if VFXManager != null:
				if VFXManager.has_method("spawn_burst"):
					VFXManager.spawn_burst(global_position, col, 10, 110.0, Vector2.ZERO, 360.0)
				if VFXManager.has_method("spawn_damage_number"):
					VFXManager.spawn_damage_number(global_position + Vector2(0.0, -10.0), "+%d HP" % heal_amt, Color(0.42, 1.0, 0.56), false)

	queue_free()


func _play_pickup_sfx(p_kind: String) -> void:
	if AudioManager == null:
		return
	if AudioManager.has_method("play_pickup"):
		AudioManager.call("play_pickup", p_kind)
	elif p_kind == "xp" and AudioManager.has_method("play_pickup_xp"):
		AudioManager.call("play_pickup_xp")
	elif p_kind == "shard" and AudioManager.has_method("play_pickup_shard"):
		AudioManager.call("play_pickup_shard")
	elif p_kind == "fusion_core" and AudioManager.has_method("play_pickup_fusion_core"):
		AudioManager.call("play_pickup_fusion_core")
