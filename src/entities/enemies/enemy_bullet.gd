class_name EnemyBullet
extends Area2D

const COLOR_MAGENTA := Color(1.0, 0.18, 0.49) # #FF2E7E
const COLOR_CRIMSON := Color(1.0, 0.23, 0.19) # #FF3B30

var velocity: Vector2 = Vector2.ZERO
var damage: int = 1
var kind: String = "enemy_orb" # "enemy_orb" or "enemy_needle"
var radius: float = 5.0
var lifetime: float = 8.0
var grazed: bool = false
var graze_cooldown: float = 0.0
var source_enemy: Node = null

var _age: float = 0.0
var _destroyed: bool = false
var _sprite: Sprite2D = null
var _trail: PackedVector2Array = PackedVector2Array()

static var _sprite_lib_script: Script = null
static var _fallback_tex_cache: Dictionary = {}


static func spawn_into(
	parent: Node,
	world_pos: Vector2,
	vel: Vector2,
	p_kind: String = "enemy_orb",
	p_damage: int = 1,
	p_source: Node = null
) -> EnemyBullet:
	if parent == null:
		return null
	var b := EnemyBullet.new()
	b.global_position = world_pos
	b.velocity = vel
	b.kind = p_kind
	b.damage = p_damage
	b.source_enemy = p_source
	b.radius = 4.0 if p_kind == "enemy_needle" else 5.0
	parent.add_child(b)
	return b


func _ready() -> void:
	collision_layer = 0
	set_collision_layer_value(5, true) # Layer 5: EnemyProjectiles
	collision_mask = 0
	set_collision_mask_value(1, true) # Layer 1: Walls
	set_collision_mask_value(3, true) # Layer 3: Player
	monitoring = true
	monitorable = true
	add_to_group("enemy_projectiles")

	_build_collision()
	_build_visuals()
	body_entered.connect(_on_body_entered)
	z_index = 6


func _build_collision() -> void:
	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape_node.shape = circle
	add_child(shape_node)


func _build_visuals() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sprite_lib_script == null and ResourceLoader.exists("res://src/resources/sprite_library.gd"):
		_sprite_lib_script = load("res://src/resources/sprite_library.gd")
	if _sprite_lib_script != null:
		var tex: Variant = _sprite_lib_script.call("get_projectile_texture", kind)
		if tex is Texture2D:
			_sprite.texture = tex
	if _sprite.texture == null:
		_sprite.texture = _make_fallback_texture()
	if velocity.length_squared() > 0.001:
		_sprite.rotation = velocity.angle()
	add_child(_sprite)


func _make_fallback_texture() -> Texture2D:
	if _fallback_tex_cache.has(kind):
		return _fallback_tex_cache[kind] as Texture2D
	var tex: Texture2D
	if kind == "enemy_needle":
		var img := Image.create(16, 6, false, Image.FORMAT_RGBA8)
		for y in range(6):
			for x in range(16):
				var dy := absf(y - 2.5)
				if dy <= 1.0 and x >= 3 and x <= 13:
					img.set_pixel(x, y, Color.WHITE)
				elif dy <= 2.2 and x >= 1 and x <= 15:
					img.set_pixel(x, y, COLOR_CRIMSON)
		tex = ImageTexture.create_from_image(img)
	else:
		var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		var c := Vector2(6.0, 6.0)
		for y in range(12):
			for x in range(12):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				if d <= 2.3:
					img.set_pixel(x, y, Color.WHITE)
				elif d <= 4.8:
					img.set_pixel(x, y, COLOR_MAGENTA)
				elif d <= 5.8:
					img.set_pixel(x, y, Color(0.05, 0.05, 0.09, 1.0))
		tex = ImageTexture.create_from_image(img)
	_fallback_tex_cache[kind] = tex
	return tex


func _physics_process(delta: float) -> void:
	if _destroyed:
		return

	_age += delta
	lifetime -= delta
	if graze_cooldown > 0.0:
		graze_cooldown = max(0.0, graze_cooldown - delta)

	if kind == "enemy_needle":
		_trail.append(global_position)
		if _trail.size() > 5:
			_trail.remove_at(0)

	global_position += velocity * delta

	if _sprite != null:
		if kind == "enemy_needle" and velocity.length_squared() > 0.001:
			_sprite.rotation = velocity.angle()
		else:
			_sprite.rotation += 4.5 * delta
			var s := 1.0 + 0.10 * sin(_age * 14.0)
			_sprite.scale = Vector2(s, s)

	if lifetime <= 0.0 or global_position.x < -36.0 or global_position.x > 396.0 or global_position.y < -36.0 or global_position.y > 676.0:
		queue_free()
		return

	if kind == "enemy_needle":
		queue_redraw()


func _draw() -> void:
	var glow_col := COLOR_CRIMSON if kind == "enemy_needle" else COLOR_MAGENTA
	if kind == "enemy_needle" and _trail.size() >= 2:
		for i in range(_trail.size() - 1):
			var t := float(i + 1) / float(_trail.size())
			var p1 := to_local(_trail[i])
			var p2 := to_local(_trail[i + 1])
			draw_line(p1, p2, Color(glow_col.r, glow_col.g, glow_col.b, 0.45 * t), 2.5 * t)

	var pulse := 1.0 + 0.14 * sin(_age * 14.0)
	draw_circle(Vector2.ZERO, (radius + 3.2) * pulse, Color(glow_col.r, glow_col.g, glow_col.b, 0.28))
	draw_circle(Vector2.ZERO, radius * 0.48, Color(1.0, 1.0, 1.0, 0.92))


func _on_body_entered(body: Node) -> void:
	if _destroyed or body == null:
		return

	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.call("take_damage", damage, global_position)
		destroy_bullet(false)
		return

	if body.is_in_group("walls") or body.is_in_group("bumper"):
		destroy_bullet(false)


func destroy_bullet(by_player_effect: bool = false) -> void:
	if _destroyed:
		return
	_destroyed = true
	if VFXManager != null and VFXManager.has_method("spawn_burst"):
		var col := Color(0.55, 0.95, 1.0) if by_player_effect else (COLOR_CRIMSON if kind == "enemy_needle" else COLOR_MAGENTA)
		var cnt := 6 if by_player_effect else 4
		VFXManager.spawn_burst(global_position, col, cnt, 80.0, -velocity.normalized() if velocity.length_squared() > 1.0 else Vector2.ZERO, 160.0)
	queue_free()
