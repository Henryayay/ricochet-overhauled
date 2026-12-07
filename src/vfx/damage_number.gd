class_name DamageNumber
extends Node2D

const UITheme := preload("res://src/ui/dark_fantasy_theme.gd")

var _text: String = ""
var _color: Color = Color.WHITE
var _is_crit: bool = false
var _age: float = 0.0
var _lifetime: float = 0.62
var _velocity: Vector2 = Vector2(0.0, -48.0)
var _last_ticks_usec: int = 0
var _font_size: int = 9
var _draw_pos: Vector2 = Vector2.ZERO


func setup(text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	_text = text
	_color = color
	_is_crit = is_crit
	_lifetime = 0.78 if is_crit else 0.58
	_velocity = Vector2(randf_range(-16.0, 16.0), -64.0 if is_crit else -46.0)
	_font_size = 12 if is_crit else 9
	z_index = 60
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE
	modulate = Color.WHITE
	var font := UITheme.get_pixel_bold_font()
	if font != null:
		var text_size := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_CENTER, -1, _font_size)
		_draw_pos = Vector2(-text_size.x * 0.5, text_size.y * 0.25)
	_last_ticks_usec = Time.get_ticks_usec()
	queue_redraw()


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	if _last_ticks_usec == 0:
		_last_ticks_usec = now_usec
	var real_delta := clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, 0.05)
	_last_ticks_usec = now_usec

	_age += real_delta
	if _age >= _lifetime:
		queue_free()
		return
	position += _velocity * real_delta
	_velocity.y = lerpf(_velocity.y, 12.0, clampf(real_delta * 4.5, 0.0, 1.0))

	# Animate pop & fade via Node2D transform/modulate instead of rasterizing new font sizes each frame!
	var t := clampf(_age / _lifetime, 0.0, 1.0)
	var pop := 1.0 + sin(minf(t * 5.0, 1.0) * PI) * (0.32 if _is_crit else 0.16)
	scale = Vector2(pop, pop)
	modulate.a = clampf((1.0 - t) * 2.2, 0.0, 1.0)


func _draw() -> void:
	var font := UITheme.get_pixel_bold_font()
	if font == null:
		return
	var outline_col := Color(0.03, 0.02, 0.04, 1.0)
	draw_string_outline(font, _draw_pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, 3, outline_col)
	draw_string(font, _draw_pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, _color)
