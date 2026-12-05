class_name DarkFantasyTheme
extends RefCounted

## Centralized dark-fantasy pixel-art theme, font loader, and 9-slice StyleBox builder
## for Ricochet Zero (360x640 crisp pixel UI).
## Supports both class_name DarkFantasyTheme and preload("res://src/ui/dark_fantasy_theme.gd").

const FONT_DISPLAY_PATH := "res://assets/fonts/Jacquard24-Regular.ttf"
const FONT_PIXEL_BOLD_PATH := "res://assets/fonts/Silkscreen-Bold.ttf"
const FONT_PIXEL_REG_PATH := "res://assets/fonts/Silkscreen-Regular.ttf"
const FONT_BODY_PATH := "res://assets/fonts/PixelifySans.ttf"

const UI_TEX_ROOT := "res://assets/ui/"
const OUTLINE_DARK := Color("#08060A")

static var _font_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func get_display_font() -> Font:
	return _load_font(FONT_DISPLAY_PATH, true)


static func get_pixel_bold_font() -> Font:
	return _load_font(FONT_PIXEL_BOLD_PATH, true)


static func get_pixel_font() -> Font:
	return _load_font(FONT_PIXEL_REG_PATH, true)


static func get_body_font() -> Font:
	return _load_font(FONT_BODY_PATH, false)


## Returns a crisp 9-slice StyleBoxTexture using assets/ui/panel_<kind>.png
## ("stone", "gold", or "crimson") with 7px corner margins and TILE_FIT stretch.
static func make_panel_box(
	kind: String = "stone",
	pad_h: int = 10,
	pad_v: int = 8,
	modulate: Color = Color.WHITE
) -> StyleBox:
	var key := kind.to_lower()
	if key != "stone" and key != "gold" and key != "crimson":
		key = "stone"

	var tex := _load_ui_texture("%spanel_%s.png" % [UI_TEX_ROOT, key])
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 7.0
		sb.texture_margin_right = 7.0
		sb.texture_margin_top = 7.0
		sb.texture_margin_bottom = 7.0
		sb.content_margin_left = float(pad_h)
		sb.content_margin_right = float(pad_h)
		sb.content_margin_top = float(pad_v)
		sb.content_margin_bottom = float(pad_v)
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.modulate_color = modulate
		return sb

	# Safe StyleBoxFlat fallback
	var fb := StyleBoxFlat.new()
	match key:
		"gold":
			fb.bg_color = Color("#181416")
			fb.border_color = Color("#B8842B")
		"crimson":
			fb.bg_color = Color("#1A1114")
			fb.border_color = Color("#9E1E22")
		_:
			fb.bg_color = Color("#16141A")
			fb.border_color = Color("#474B56")
	fb.border_width_left = 2
	fb.border_width_right = 2
	fb.border_width_top = 2
	fb.border_width_bottom = 3
	fb.content_margin_left = float(pad_h)
	fb.content_margin_right = float(pad_h)
	fb.content_margin_top = float(pad_v)
	fb.content_margin_bottom = float(pad_v)
	return fb


## Returns a crisp 9-slice StyleBoxTexture using assets/ui/btn_<kind>.png
## ("iron", "ember", or "gold") with 6px corner margins and TILE_FIT stretch.
static func make_button_box(
	kind: String = "iron",
	pad_h: int = 8,
	pad_v: int = 5,
	modulate: Color = Color.WHITE
) -> StyleBox:
	var key := kind.to_lower()
	if key != "iron" and key != "ember" and key != "gold":
		key = "iron"

	var tex := _load_ui_texture("%sbtn_%s.png" % [UI_TEX_ROOT, key])
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 6.0
		sb.texture_margin_right = 6.0
		sb.texture_margin_top = 6.0
		sb.texture_margin_bottom = 6.0
		sb.content_margin_left = float(pad_h)
		sb.content_margin_right = float(pad_h)
		sb.content_margin_top = float(pad_v)
		sb.content_margin_bottom = float(pad_v)
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.modulate_color = modulate
		return sb

	# Safe StyleBoxFlat fallback
	var fb := StyleBoxFlat.new()
	match key:
		"ember":
			fb.bg_color = Color("#A83816") * modulate
			fb.border_color = Color("#F59A3D") * modulate
		"gold":
			fb.bg_color = Color("#B57C1E") * modulate
			fb.border_color = Color("#FFE082") * modulate
		_:
			fb.bg_color = Color("#262830") * modulate
			fb.border_color = Color("#5A6070") * modulate
	fb.border_width_left = 2
	fb.border_width_right = 2
	fb.border_width_top = 2
	fb.border_width_bottom = 3
	fb.content_margin_left = float(pad_h)
	fb.content_margin_right = float(pad_h)
	fb.content_margin_top = float(pad_v)
	fb.content_margin_bottom = float(pad_v)
	return fb


static func apply_panel_style(
	panel: Control,
	kind: String = "stone",
	pad_h: int = 10,
	pad_v: int = 8,
	modulate: Color = Color.WHITE
) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", make_panel_box(kind, pad_h, pad_v, modulate))


## Applies a 9-slice panel texture ("stone", "gold", "crimson") to a clickable card Button.
static func apply_panel_button_style(
	btn: Button,
	kind: String = "stone",
	normal_mod: Color = Color.WHITE,
	hover_mod: Color = Color(1.15, 1.12, 1.09, 1.0),
	pad_h: int = 0,
	pad_v: int = 0
) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	var sb_norm := make_panel_box(kind, pad_h, pad_v, normal_mod)
	var sb_hover := make_panel_box(kind, pad_h, pad_v, hover_mod)
	var sb_press := make_panel_box(kind, pad_h, pad_v, Color(normal_mod.r * 0.88, normal_mod.g * 0.88, normal_mod.b * 0.88, normal_mod.a))
	var sb_dis := make_panel_box(kind, pad_h, pad_v, Color(0.55, 0.52, 0.56, 0.82))
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func apply_button_style(
	btn: Button,
	kind: String = "iron",
	text_color: Color = Color(0.95, 0.91, 0.84),
	font_size: int = 11
) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE

	var pad_h := 4 if font_size <= 9 else 8
	var pad_v := 2 if font_size <= 9 else 5

	var sb_norm := make_button_box(kind, pad_h, pad_v, Color.WHITE)
	var sb_hover := make_button_box(kind, pad_h, pad_v, Color(1.16, 1.13, 1.08, 1.0))
	var sb_press := make_button_box(kind, pad_h, pad_v, Color(0.80, 0.77, 0.74, 1.0))
	sb_press.content_margin_top = float(pad_v + 1)
	sb_press.content_margin_bottom = float(maxi(1, pad_v - 1))
	var sb_dis := make_button_box("iron", pad_h, pad_v, Color(0.52, 0.50, 0.54, 0.85))

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_font_override("font", get_pixel_bold_font())
	btn.add_theme_font_size_override("font_size", font_size)

	var is_dark_text := text_color.get_luminance() < 0.25
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color if is_dark_text else Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", text_color if is_dark_text else text_color.darkened(0.08))
	btn.add_theme_color_override("font_disabled_color", Color(0.48, 0.45, 0.46))

	if is_dark_text:
		btn.add_theme_constant_override("outline_size", 0)
	else:
		btn.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		btn.add_theme_constant_override("outline_size", 3 if font_size >= 10 else 2)


static func apply_display_label(lbl: Label, size: int, color: Color) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_override("font", get_display_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 24))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.02, 0.04, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func apply_pixel_label(lbl: Label, size: int, color: Color, bold: bool = false) -> void:
	if lbl == null:
		return
	var safe_size := maxi(size, 8)
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_override("font", get_pixel_bold_font() if bold else get_pixel_font())
	lbl.add_theme_font_size_override("font_size", safe_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 3 if bold else 2)


static func apply_body_label(lbl: Label, size: int, color: Color) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", get_body_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 11))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 0)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.02, 0.04, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


# ==============================================================================
# INTERNAL LOADERS (dual-path: imported ResourceLoader + raw disk fallback)
# ==============================================================================

static func _load_font(res_path: String, crisp_pixel: bool) -> Font:
	if _font_cache.has(res_path):
		return _font_cache[res_path] as Font

	var font_res: Font = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is FontFile:
			font_res = (loaded as FontFile).duplicate() as Font
		elif loaded is Font:
			font_res = loaded as Font

	if font_res == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(abs_path) == OK:
				font_res = ff

	if font_res is FontFile:
		var ff_cfg := font_res as FontFile
		ff_cfg.generate_mipmaps = false
		if crisp_pixel:
			ff_cfg.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff_cfg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			ff_cfg.hinting = TextServer.HINTING_NONE
		else:
			ff_cfg.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff_cfg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			ff_cfg.hinting = TextServer.HINTING_NORMAL

	if font_res == null:
		font_res = ThemeDB.fallback_font

	_font_cache[res_path] = font_res
	return font_res


static func _load_ui_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				tex = ImageTexture.create_from_image(img)

	if tex != null:
		_tex_cache[res_path] = tex
	return tex
