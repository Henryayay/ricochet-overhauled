class_name DarkFantasyTheme
extends RefCounted

## Gothic-Crypt Pixel-Arcade Design System for Ricochet Zero (360x640 logical portrait -> HD).
## Bridges crisp modern layout ergonomics with Ricochet Zero's pixel-art crypt soul:
## - Bold pixelated arcade titles & headers (Press Start 2P + Pixelify Sans Bold/SemiBold)
## - Chiseled angular body/stat typography (Chakra Petch) — zero generic web-app fonts
## - Notched/beveled 45-degree chamfered surfaces + thin forged pixel-art 9-slice frames
## - Crisp procedural pixel icons for Relic Shards & Blueprints + pedestal glow tiles

# ==============================================================================
# 1. FONT ASSETS (Bundled OFL Pixel-Arcade + Angular Game Fonts)
# ==============================================================================
const FONT_ARCADE_LOGO_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"
const FONT_DISPLAY_PATH := "res://assets/fonts/PixelifySans-Bold.ttf"
const FONT_ARCADE_SUB_PATH := "res://assets/fonts/PixelifySans-SemiBold.ttf"
const FONT_UI_BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"
const FONT_UI_SEMI_PATH := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const FONT_UI_REG_PATH := "res://assets/fonts/ChakraPetch-Medium.ttf"

# ==============================================================================
# 2. GOTHIC-CRYPT DESIGN TOKENS
# ==============================================================================
const BG_DEEP := Color(0.048, 0.042, 0.068, 1.0)           # Deep crypt slate
const BG_BACKDROP := Color(0.028, 0.024, 0.044, 0.94)      # Modal backdrop dim
const SURFACE_GLASS := Color(0.095, 0.088, 0.130, 0.92)    # Floating forged glass
const SURFACE_CARD := Color(0.125, 0.116, 0.168, 0.96)     # Carved slate card
const SURFACE_ELEVATED := Color(0.145, 0.134, 0.194, 0.99) # Modals / popovers
const SURFACE_SUBTLE := Color(0.082, 0.076, 0.114, 0.94)   # Inset carved trough
const SURFACE_BAR := Color(0.072, 0.066, 0.102, 0.97)      # Top/Bottom forged bar
const SURFACE_DRAWER := Color(0.102, 0.094, 0.140, 0.98)   # Sanctuary drawer stone

const BORDER_SUBTLE := Color(0.42, 0.39, 0.52, 0.36)       # Forged iron hairline
const BORDER_MEDIUM := Color(0.58, 0.54, 0.68, 0.48)       # Highlighted iron rim
const BORDER_GOLD_SOFT := Color(0.86, 0.68, 0.28, 0.62)    # Tarnished gold bevel

const GOLD := Color(0.87, 0.67, 0.27, 1.0)                 # Tarnished gold
const GOLD_BRIGHT := Color(1.0, 0.87, 0.46, 1.0)           # Burnished gold
const GOLD_DIM := Color(0.56, 0.42, 0.16, 1.0)
const EMBER := Color(0.91, 0.34, 0.15, 1.0)                # Furnace ember
const EMBER_BRIGHT := Color(1.0, 0.52, 0.24, 1.0)
const CRIMSON := Color(0.88, 0.24, 0.32, 1.0)              # Bloodstone crimson
const CYAN := Color(0.32, 0.85, 0.96, 1.0)                 # Runic cyan
const VIOLET := Color(0.68, 0.48, 1.0, 1.0)                # Arcane violet
const EMERALD := Color(0.30, 0.88, 0.60, 1.0)              # Jade emerald

const TEXT_PRIMARY := Color(0.96, 0.94, 0.89, 1.0)         # Warm parchment white
const TEXT_SECONDARY := Color(0.76, 0.73, 0.82, 1.0)       # Cool stone silver
const TEXT_MUTED := Color(0.54, 0.51, 0.61, 1.0)           # Ash grey
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.50)
const OUTLINE_DARK := Color(0.04, 0.03, 0.06, 0.96)

static var _font_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}
static var _frame_cache: Dictionary = {}
static var _pedestal_cache: Dictionary = {}


# ==============================================================================
# 3. FONT GETTERS (Bold Pixelated Arcade + Angular Chakra Petch)
# ==============================================================================

static func get_arcade_logo_font() -> Font:
	return _load_hd_font(FONT_ARCADE_LOGO_PATH, 0)


static func get_display_font() -> Font:
	return _load_hd_font(FONT_DISPLAY_PATH, 1)


static func get_arcade_sub_font() -> Font:
	return _load_hd_font(FONT_ARCADE_SUB_PATH, 1)


static func get_ui_bold_font() -> Font:
	return _load_hd_font(FONT_UI_BOLD_PATH, 2)


static func get_ui_semibold_font() -> Font:
	return _load_hd_font(FONT_UI_SEMI_PATH, 2)


static func get_body_font() -> Font:
	return _load_hd_font(FONT_UI_REG_PATH, 2)


static func get_pixel_bold_font() -> Font:
	return get_display_font()


static func get_pixel_font() -> Font:
	return get_arcade_sub_font()


static func _load_hd_font(res_path: String, extra_space: int = 1) -> Font:
	var cache_key := "%s|%d" % [res_path, extra_space]
	if _font_cache.has(cache_key):
		return _font_cache[cache_key] as Font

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
		ff_cfg.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		ff_cfg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		ff_cfg.hinting = TextServer.HINTING_NORMAL
		ff_cfg.oversampling = 2.0

	if font_res == null:
		font_res = ThemeDB.fallback_font

	if extra_space > 0 and font_res != null:
		var fv := FontVariation.new()
		fv.base_font = font_res
		fv.spacing_space = extra_space
		_font_cache[cache_key] = fv
		return fv

	_font_cache[cache_key] = font_res
	return font_res


# ==============================================================================
# 4. PROCEDURAL PIXEL-ART 9-SLICE FORGED FRAMES (Notched Corners + Rivets)
# ==============================================================================

static func _get_forged_frame_tex(kind: String) -> ImageTexture:
	var key := kind.to_lower()
	if _frame_cache.has(key):
		return _frame_cache[key] as ImageTexture

	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var col_ink := Color("#08060D")
	var col_rim_top := Color("#7E7494")
	var col_rim_bot := Color("#353045")
	var col_rivet := Color("#E2D09B")
	var col_fill := Color("#171522")
	var col_fill_alt := Color("#1C1929")
	var col_inner := Color("#0D0B14")

	match key:
		"gold", "drawer":
			col_rim_top = Color("#ECC25E")
			col_rim_bot = Color("#7A581B")
			col_rivet = Color("#FFF4C2")
			col_fill = Color("#181520") if key == "drawer" else Color("#1F1815")
			col_fill_alt = Color("#1D1927") if key == "drawer" else Color("#241C18")
			col_inner = Color("#0D0B12")
		"crimson":
			col_rim_top = Color("#EC4E63")
			col_rim_bot = Color("#781D2B")
			col_rivet = Color("#FFC6CD")
			col_fill = Color("#1E1117")
			col_fill_alt = Color("#24141C")
			col_inner = Color("#10080C")
		"ember":
			col_rim_top = Color("#FF8A48")
			col_rim_bot = Color("#872B12")
			col_rivet = Color("#FFE2A8")
			col_fill = Color("#B83A18")
			col_fill_alt = Color("#C2411D")
			col_inner = Color("#73220E")
		"gold_btn":
			col_rim_top = Color("#FFE694")
			col_rim_bot = Color("#734F12")
			col_rivet = Color("#FFF9DB")
			col_fill = Color("#9A6E1C")
			col_fill_alt = Color("#A67721")
			col_inner = Color("#5E4110")
		"iron_btn":
			col_rim_top = Color("#6D6882")
			col_rim_bot = Color("#292636")
			col_rivet = Color("#ACA6C2")
			col_fill = Color("#221F30")
			col_fill_alt = Color("#272437")
			col_inner = Color("#14121D")

	var is_drawer := (key == "drawer")
	var notch := 4 # Crisp 4px gothic diagonal cut-corner bevel
	for y in range(sz):
		for x in range(sz):
			var dist_l := x
			var dist_r := sz - 1 - x
			var dist_t := y
			var dist_b := sz - 1 - y
			var c_tl := dist_l + dist_t
			var c_tr := dist_r + dist_t
			var c_bl := dist_l + dist_b
			var c_br := dist_r + dist_b

			# Cut-corner transparent outer notch (skip bottom for bottom-docked drawer)
			if c_tl < notch or c_tr < notch:
				continue
			if not is_drawer and (c_bl < notch or c_br < notch):
				continue

			# Outer 1px obsidian ink border
			var on_outer := (dist_l == 0 or dist_r == 0 or dist_t == 0 or (not is_drawer and dist_b == 0))
			var on_notch_ink := (c_tl == notch or c_tr == notch or (not is_drawer and (c_bl == notch or c_br == notch)))
			if on_outer or on_notch_ink:
				img.set_pixel(x, y, col_ink)
				continue

			# Forged metallic/gold 2px beveled rim
			var on_rim := (dist_l <= 2 or dist_r <= 2 or dist_t <= 2 or (not is_drawer and dist_b <= 2))
			var on_notch_rim := (c_tl <= notch + 2 or c_tr <= notch + 2 or (not is_drawer and (c_bl <= notch + 2 or c_br <= notch + 2)))
			if on_rim or on_notch_rim:
				var top_lit := (dist_t <= 2 or dist_l <= 2 or c_tl <= notch + 2)
				img.set_pixel(x, y, col_rim_top if top_lit else col_rim_bot)
				continue

			# Inner recessed dark groove
			var on_inner := (dist_l == 3 or dist_r == 3 or dist_t == 3 or (not is_drawer and dist_b == 3))
			var on_notch_in := (c_tl == notch + 3 or c_tr == notch + 3 or (not is_drawer and (c_bl == notch + 3 or c_br == notch + 3)))
			if on_inner or on_notch_in:
				img.set_pixel(x, y, col_inner)
				continue

			# Clean rich dark-stone interior (no stretched 9-slice checker stripes!)
			img.set_pixel(x, y, col_fill)

	# Crisp 2x2 tarnished rivets inset cleanly inside the notched corners
	for pt in [Vector2i(5, 5), Vector2i(sz - 7, 5)]:
		img.set_pixel(pt.x, pt.y, col_rivet)
		img.set_pixel(pt.x + 1, pt.y, col_rivet.darkened(0.15))
		img.set_pixel(pt.x, pt.y + 1, col_rivet.darkened(0.15))
		img.set_pixel(pt.x + 1, pt.y + 1, col_rim_bot)
	if not is_drawer:
		for pt in [Vector2i(5, sz - 7), Vector2i(sz - 7, sz - 7)]:
			img.set_pixel(pt.x, pt.y, col_rivet.darkened(0.18))
			img.set_pixel(pt.x + 1, pt.y, col_rim_bot)
			img.set_pixel(pt.x, pt.y + 1, col_rim_bot)
			img.set_pixel(pt.x + 1, pt.y + 1, col_inner)

	var tex := ImageTexture.create_from_image(img)
	_frame_cache[key] = tex
	return tex


static func make_forged_frame_box(
	kind: String = "gold",
	pad_h: int = 12,
	pad_v: int = 10,
	modulate: Color = Color.WHITE
) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _get_forged_frame_tex(kind)
	sb.texture_margin_left = 9.0
	sb.texture_margin_right = 9.0
	sb.texture_margin_top = 9.0
	sb.texture_margin_bottom = 2.0 if kind.to_lower() == "drawer" else 9.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	# AXIS_STRETCH_MODE_STRETCH eliminates UV wrap corner specks on 9-slice edges
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.modulate_color = modulate
	return sb


# ==============================================================================
# 5. CHISELED BEVELED SURFACE & BUTTON STYLEBOX BUILDERS
# ==============================================================================

static func make_surface_box(
	variant: String = "card",
	radius: int = 6,
	pad_h: int = 12,
	pad_v: int = 10,
	accent: Color = Color.TRANSPARENT
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)

	# Key gothic-arcade upgrade: corner_detail = 1 creates crisp 45° chiseled bevels instead of soft web pills!
	var r := clampi(radius, 0, 8)
	sb.corner_detail = 1
	sb.corner_radius_top_left = r
	sb.corner_radius_top_right = r
	sb.corner_radius_bottom_left = r
	sb.corner_radius_bottom_right = r

	match variant.to_lower():
		"glass":
			sb.bg_color = SURFACE_GLASS
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = BORDER_MEDIUM if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.54)
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
			sb.shadow_size = 4
			sb.shadow_offset = Vector2(0, 2)
		"elevated":
			sb.bg_color = SURFACE_ELEVATED
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = BORDER_GOLD_SOFT if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.65)
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
			sb.shadow_size = 8
			sb.shadow_offset = Vector2(0, 3)
		"pill":
			sb.bg_color = Color(0.112, 0.104, 0.155, 0.94)
			sb.corner_radius_top_left = 5
			sb.corner_radius_top_right = 5
			sb.corner_radius_bottom_left = 5
			sb.corner_radius_bottom_right = 5
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = BORDER_MEDIUM if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.60)
		"subtle":
			sb.bg_color = SURFACE_SUBTLE
			sb.set_border_width_all(1)
			sb.border_color = Color(0.36, 0.33, 0.46, 0.42) if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.46)
		"bar_top":
			sb.bg_color = SURFACE_BAR
			sb.set_corner_radius_all(0)
			sb.border_width_bottom = 2
			sb.border_color = Color(0.46, 0.38, 0.22, 0.55)
		"bar_bottom":
			sb.bg_color = SURFACE_BAR
			sb.set_corner_radius_all(0)
			sb.border_width_top = 2
			sb.border_color = Color(0.46, 0.38, 0.22, 0.55)
		"drawer":
			sb.bg_color = SURFACE_DRAWER
			sb.corner_radius_top_left = 8
			sb.corner_radius_top_right = 8
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_top = 2
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 0
			sb.border_color = BORDER_GOLD_SOFT if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.68)
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
			sb.shadow_size = 10
			sb.shadow_offset = Vector2(0, -3)
		"gold":
			sb.bg_color = Color(0.155, 0.128, 0.088, 0.97)
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.85)
		"crimson":
			sb.bg_color = Color(0.165, 0.078, 0.102, 0.97)
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.85)
		"ember":
			sb.bg_color = Color(0.175, 0.095, 0.070, 0.97)
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(EMBER.r, EMBER.g, EMBER.b, 0.85)
		"accent_left":
			var a := accent if accent.a > 0.01 else GOLD
			sb.bg_color = SURFACE_CARD
			sb.border_width_left = 3
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 2
			sb.border_color = Color(a.r, a.g, a.b, 0.64)
		_:
			sb.bg_color = SURFACE_CARD
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = BORDER_SUBTLE if accent.a < 0.01 else Color(accent.r, accent.g, accent.b, 0.52)

	return sb


static func make_panel_box(
	kind: String = "stone",
	pad_h: int = 10,
	pad_v: int = 8,
	modulate: Color = Color.WHITE
) -> StyleBox:
	var k := kind.to_lower()
	if k == "forged_gold" or k == "forged_crimson" or k == "forged_drawer" or k == "forged_stone":
		var fk := k.replace("forged_", "")
		return make_forged_frame_box(fk, pad_h, pad_v, modulate)
	var variant := "card"
	match k:
		"gold":
			variant = "gold"
		"crimson":
			variant = "crimson"
		"ember":
			variant = "ember"
		"glass":
			variant = "glass"
		"elevated":
			variant = "elevated"
		"drawer":
			variant = "drawer"
		"subtle":
			variant = "subtle"
		"pill":
			variant = "pill"
	var sb := make_surface_box(variant, 6, pad_h, pad_v)
	if modulate != Color.WHITE:
		sb.bg_color = Color(
			clampf(sb.bg_color.r * modulate.r, 0.0, 1.0),
			clampf(sb.bg_color.g * modulate.g, 0.0, 1.0),
			clampf(sb.bg_color.b * modulate.b, 0.0, 1.0),
			clampf(sb.bg_color.a * modulate.a, 0.0, 1.0)
		)
	return sb


static func make_button_box(
	kind: String = "iron",
	pad_h: int = 12,
	pad_v: int = 6,
	state: String = "normal",
	radius: int = 5
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	var r := clampi(radius, 0, 6)
	sb.corner_detail = 1
	sb.set_corner_radius_all(r)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)

	var key := kind.to_lower()
	match key:
		"ember", "primary":
			sb.bg_color = Color(0.75, 0.24, 0.11, 1.0)
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(1.0, 0.64, 0.30, 0.96)
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(0, 2)
		"gold":
			sb.bg_color = Color(0.58, 0.41, 0.12, 0.98)
			sb.set_border_width_all(1)
			sb.border_width_top = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(1.0, 0.88, 0.48, 0.96)
			# Crisp contained shadow — never bleeds or clips over tight inner frames
			sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
			sb.shadow_size = 2
			sb.shadow_offset = Vector2(0, 1)
		"danger":
			sb.bg_color = Color(0.30, 0.09, 0.13, 0.95)
			sb.set_border_width_all(1)
			sb.border_width_bottom = 2
			sb.border_color = Color(0.92, 0.30, 0.38, 0.72)
		"ghost":
			sb.bg_color = Color(1.0, 1.0, 1.0, 0.04)
			sb.set_border_width_all(1)
			sb.border_color = Color(0.58, 0.54, 0.68, 0.30)
		_:
			# "iron" / "secondary"
			sb.bg_color = Color(0.155, 0.146, 0.210, 0.96)
			sb.set_border_width_all(1)
			sb.border_width_top = 1
			sb.border_width_bottom = 2
			sb.border_color = Color(0.52, 0.49, 0.64, 0.62)

	match state:
		"hover":
			sb.bg_color = sb.bg_color.lightened(0.10)
			sb.border_color = sb.border_color.lightened(0.18)
			sb.border_color.a = minf(sb.border_color.a + 0.18, 1.0)
		"pressed":
			sb.bg_color = sb.bg_color.darkened(0.12)
			sb.content_margin_top = float(pad_v + 1)
			sb.content_margin_bottom = float(maxi(1, pad_v - 1))
			sb.shadow_size = 0
		"disabled":
			sb.bg_color = Color(0.11, 0.105, 0.145, 0.72)
			sb.border_color = Color(0.36, 0.34, 0.44, 0.32)
			sb.shadow_size = 0

	return sb


static func apply_forged_panel(
	panel: Control,
	kind: String = "gold",
	pad_h: int = 14,
	pad_v: int = 12,
	modulate: Color = Color.WHITE
) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", make_forged_frame_box(kind, pad_h, pad_v, modulate))


static func apply_panel_style(
	panel: Control,
	kind: String = "card",
	pad_h: int = 12,
	pad_v: int = 10,
	modulate: Color = Color.WHITE
) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel", make_panel_box(kind, pad_h, pad_v, modulate))


static func apply_surface_style(
	panel: Control,
	variant: String = "card",
	radius: int = 6,
	pad_h: int = 12,
	pad_v: int = 10,
	accent: Color = Color.TRANSPARENT
) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_theme_stylebox_override("panel", make_surface_box(variant, radius, pad_h, pad_v, accent))


static func apply_card_button_style(
	btn: Button,
	variant: String = "card",
	accent: Color = Color.TRANSPARENT,
	radius: int = 6,
	attach_spring: bool = true
) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var sb_norm := make_surface_box(variant, radius, 0, 0, accent)
	var sb_hover := make_surface_box(variant, radius, 0, 0, accent)
	sb_hover.bg_color = sb_hover.bg_color.lightened(0.07)
	sb_hover.border_color = sb_hover.border_color.lightened(0.22)
	sb_hover.border_color.a = minf(sb_hover.border_color.a + 0.25, 1.0)

	var sb_press := make_surface_box(variant, radius, 0, 0, accent)
	sb_press.bg_color = sb_press.bg_color.darkened(0.06)
	sb_press.shadow_size = 0

	var sb_dis := make_surface_box("subtle", radius, 0, 0)
	sb_dis.bg_color.a = 0.65

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if attach_spring:
		attach_spring_button(btn, 1.015, 0.975)


static func apply_panel_button_style(
	btn: Button,
	kind: String = "card",
	_normal_mod: Color = Color.WHITE,
	_hover_mod: Color = Color.WHITE,
	_pad_h: int = 0,
	_pad_v: int = 0
) -> void:
	apply_card_button_style(btn, kind, Color.TRANSPARENT, 6, true)


static func apply_button_style(
	btn: Button,
	kind: String = "iron",
	text_color: Color = TEXT_PRIMARY,
	font_size: int = 12,
	radius: int = 5,
	attach_spring: bool = true
) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var safe_size := maxi(font_size, 10)
	var pad_h := 6 if safe_size <= 10 else 10
	var pad_v := 3 if safe_size <= 10 else 5

	btn.add_theme_stylebox_override("normal", make_button_box(kind, pad_h, pad_v, "normal", radius))
	btn.add_theme_stylebox_override("hover", make_button_box(kind, pad_h, pad_v, "hover", radius))
	btn.add_theme_stylebox_override("pressed", make_button_box(kind, pad_h, pad_v, "pressed", radius))
	btn.add_theme_stylebox_override("disabled", make_button_box(kind, pad_h, pad_v, "disabled", radius))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Bold Pixelify Sans on primary/gold arcade CTAs, crisp Chakra Petch Bold on compact buttons
	var is_arcade_cta := (kind.to_lower() == "ember" or kind.to_lower() == "primary" or kind.to_lower() == "gold") and safe_size >= 11
	btn.add_theme_font_override("font", get_display_font() if is_arcade_cta else get_ui_bold_font())
	btn.add_theme_font_size_override("font_size", safe_size + (2 if is_arcade_cta else 0))

	var is_dark_text := text_color.get_luminance() < 0.25
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color if is_dark_text else Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", text_color if is_dark_text else text_color.darkened(0.06))
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	if is_arcade_cta and not is_dark_text:
		btn.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		btn.add_theme_constant_override("outline_size", 3)
	else:
		btn.add_theme_constant_override("outline_size", 0)

	if attach_spring:
		attach_spring_button(btn, 1.025, 0.96)


# ==============================================================================
# 6. TYPOGRAPHY HELPERS (Bold Pixel-Arcade Titles + Chiseled Body)
# ==============================================================================

static func apply_arcade_logo_label(lbl: Label, size: int = 26, color: Color = GOLD_BRIGHT) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.add_theme_font_override("font", get_arcade_logo_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 14))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.02, 0.06, 0.95))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 4)


static func apply_display_label(lbl: Label, size: int = 24, color: Color = GOLD_BRIGHT) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.add_theme_font_override("font", get_display_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 15))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.015, 0.04, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func apply_arcade_sub_label(lbl: Label, size: int = 13, color: Color = GOLD_BRIGHT) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.add_theme_font_override("font", get_arcade_sub_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 11))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.015, 0.04, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


static func apply_ui_label(lbl: Label, size: int = 11, color: Color = TEXT_PRIMARY, bold: bool = false) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.add_theme_font_override("font", get_ui_bold_font() if bold else get_ui_semibold_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 9))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 0)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.015, 0.04, 0.56))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


static func apply_pixel_label(lbl: Label, size: int, color: Color, bold: bool = false) -> void:
	var bumped := maxi(size + 2, 11)
	if bold:
		apply_arcade_sub_label(lbl, bumped, color)
	else:
		apply_ui_label(lbl, bumped, color, false)


static func apply_body_label(lbl: Label, size: int = 11, color: Color = TEXT_SECONDARY) -> void:
	if lbl == null:
		return
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.add_theme_font_override("font", get_body_font())
	lbl.add_theme_font_size_override("font_size", maxi(size, 10))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 0)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.015, 0.04, 0.48))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


# ==============================================================================
# 7. CRISP PIXEL CURRENCY ICONS & PEDESTAL BACKLIGHTS
# ==============================================================================

static func get_currency_tex(kind: String) -> ImageTexture:
	var key := kind.to_lower()
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture

	var rows: Array[String]
	var pal: Dictionary
	if key == "bp":
		# 12x12 crisp cyan arcane blueprint scroll/crystal
		rows = [
			"....oooo....",
			"...oCccCo...",
			"..oCHWWcCo..",
			"..oCWCCcCo..",
			".oCCHCCccCo.",
			".oCCWWWWcCo.",
			".oCCHCCccCo.",
			".oCCCccDcco.",
			"..oCCccDco..",
			"..oCccDDco..",
			"...oDDDDoo..",
			"....oooo....",
		]
		pal = {
			"o": Color("#080710"),
			"W": Color("#F0FDFF"),
			"H": Color("#A8F4FF"),
			"C": Color("#46D8F7"),
			"c": Color("#2399C9"),
			"D": Color("#145C85"),
		}
	else:
		# 12x12 crisp faceted gold Relic Shard crystal
		rows = [
			".....oo.....",
			"....oHHo....",
			"...oHWWGo...",
			"..oHWWGGGo..",
			"..oHWGGgGo..",
			".oHWWGGggGo.",
			".oHWGGGggDo.",
			"..oHGGggDo..",
			"..oGGggDDo..",
			"...oGgDDo...",
			"....oDDo....",
			".....oo.....",
		]
		pal = {
			"o": Color("#0A070E"),
			"W": Color("#FFFCE0"),
			"H": Color("#FFF0A6"),
			"G": Color("#F7C244"),
			"g": Color("#CF8422"),
			"D": Color("#8A4A12"),
		}

	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(12):
		var r_str := rows[y]
		for x in range(12):
			var ch := r_str.substr(x, 1)
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


static func make_currency_icon(kind: String = "shard", size_px: int = 13) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_currency_tex(kind)
	tr.custom_minimum_size = Vector2(size_px, size_px)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func get_pedestal_glow_tex(accent: Color) -> ImageTexture:
	var key := accent.to_html(false)
	if _pedestal_cache.has(key):
		return _pedestal_cache[key] as ImageTexture

	var sz := 36
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(sz - 1) * 0.5, float(sz - 1) * 0.52)
	var warm_stone := Color(0.56, 0.52, 0.48)
	var tint := warm_stone.lerp(accent.lightened(0.35), 0.38)
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - c.x) / (float(sz) * 0.48)
			var dy := (float(y) - c.y) / (float(sz) * 0.46)
			var dist := sqrt(dx * dx + dy * dy)
			if dist < 1.0:
				var falloff := pow(1.0 - dist, 1.55)
				img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, clampf(falloff * 0.46, 0.0, 0.46)))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_pedestal_cache[key] = tex
	return tex


# ==============================================================================
# 8. REUSABLE COMPACT UI COMPONENTS
# ==============================================================================

static func make_chip(
	text: String,
	accent: Color = GOLD,
	filled: bool = false,
	font_size: int = 9
) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.corner_detail = 1
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	if filled:
		sb.bg_color = accent
		sb.set_border_width_all(1)
		sb.border_color = accent.lightened(0.22)
	else:
		sb.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
		sb.set_border_width_all(1)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.56)
	p.add_theme_stylebox_override("panel", sb)

	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fg := Color(0.07, 0.05, 0.03) if (filled and accent.get_luminance() > 0.52) else (Color.WHITE if filled else accent.lightened(0.28))
	apply_ui_label(l, font_size, fg, true)
	if filled and accent.get_luminance() > 0.52:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	p.add_child(l)
	return p


static func make_circle_dot(
	diameter: int = 7,
	color: Color = GOLD_BRIGHT,
	outline: Color = Color(0.05, 0.04, 0.08, 0.92)
) -> Panel:
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(diameter, diameter)
	dot.size = Vector2(diameter, diameter)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.bg_color = color
	sb.set_corner_radius_all(999)
	if outline.a > 0.01:
		sb.set_border_width_all(1)
		sb.border_color = outline
	dot.add_theme_stylebox_override("panel", sb)
	return dot


static func style_scroll_container(scroll: ScrollContainer) -> void:
	if scroll == null:
		return
	var vbar := scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size = Vector2(5, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	track.corner_detail = 1
	track.set_corner_radius_all(2)
	track.content_margin_left = 1
	track.content_margin_right = 1

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.52)
	grabber.corner_detail = 1
	grabber.set_corner_radius_all(2)

	var grabber_hi := StyleBoxFlat.new()
	grabber_hi.bg_color = Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.85)
	grabber_hi.corner_detail = 1
	grabber_hi.set_corner_radius_all(2)

	vbar.add_theme_stylebox_override("scroll", track)
	vbar.add_theme_stylebox_override("grabber", grabber)
	vbar.add_theme_stylebox_override("grabber_highlight", grabber_hi)
	vbar.add_theme_stylebox_override("grabber_pressed", grabber_hi)


static func make_icon_badge(
	icon_id: String,
	level: int,
	badge_kind: String,
	size_px: int = 24
) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(size_px, size_px)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.corner_detail = 1
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	match badge_kind:
		"apex":
			sb.bg_color = Color(0.24, 0.09, 0.16, 0.96)
			sb.border_color = Color(1.0, 0.40, 0.60, 0.96)
		"evolution":
			sb.bg_color = Color(0.20, 0.14, 0.07, 0.96)
			sb.border_color = Color(1.0, 0.84, 0.30, 0.96)
		"passive":
			sb.bg_color = Color(0.12, 0.09, 0.18, 0.94)
			sb.border_color = Color(0.72, 0.52, 1.0, 0.88)
		_:
			sb.bg_color = Color(0.08, 0.11, 0.16, 0.94)
			sb.border_color = Color(0.34, 0.86, 1.0, 0.88)
	panel.add_theme_stylebox_override("panel", sb)

	var has_pips := (badge_kind == "rune" or badge_kind == "passive") and level > 0
	var tex := SpriteLibrary.get_trait_icon(icon_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		var pad_h := 5 if size_px >= 34 else 4
		var pad_top := 4 if size_px >= 34 else 3
		var pad_bot := (pad_top + 5) if has_pips else pad_top
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = float(pad_h)
		tr.offset_right = -float(pad_h)
		tr.offset_top = float(pad_top)
		tr.offset_bottom = -float(pad_bot)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tr)
	else:
		var lbl := Label.new()
		lbl.text = icon_id.substr(0, 2).to_upper()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		apply_ui_label(lbl, 9, TEXT_PRIMARY, true)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)

	if has_pips:
		var pip_col := CYAN if badge_kind == "rune" else VIOLET
		var count := clampi(level, 1, 3)
		var pip_w := 4 if size_px >= 32 else 3
		var gap := 2
		var total_w := count * pip_w + (count - 1) * gap
		var start_x := int(roundf((float(size_px) - float(total_w)) * 0.5))
		var pip_y := size_px - 5
		for i in range(count):
			var pip := ColorRect.new()
			pip.position = Vector2(start_x + i * (pip_w + gap), pip_y)
			pip.size = Vector2(pip_w, 2)
			pip.color = pip_col
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(pip)

	return panel


# ==============================================================================
# 9. SNAPPY KINETIC MOTION HELPERS (Pause-Safe)
# ==============================================================================

static func attach_spring_button(
	btn: BaseButton,
	hover_scale: float = 1.025,
	press_scale: float = 0.96
) -> void:
	if btn == null or btn.has_meta("_spring_attached"):
		return
	btn.set_meta("_spring_attached", true)
	btn.set_meta("_spring_hover", false)

	var sync_pivot := func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5

	btn.resized.connect(sync_pivot)
	btn.call_deferred("set", "pivot_offset", btn.size * 0.5)

	var run_scale := func(target: Vector2, dur: float, trans: Tween.TransitionType) -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		if btn.has_meta("_spring_tw"):
			var old_tw: Variant = btn.get_meta("_spring_tw")
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
		var tw := btn.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", target, dur).set_trans(trans).set_ease(Tween.EASE_OUT)
		btn.set_meta("_spring_tw", tw)

	btn.mouse_entered.connect(func() -> void:
		btn.set_meta("_spring_hover", true)
		if not btn.disabled:
			run_scale.call(Vector2(hover_scale, hover_scale), 0.09, Tween.TRANS_BACK)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.set_meta("_spring_hover", false)
		run_scale.call(Vector2.ONE, 0.10, Tween.TRANS_QUAD)
	)
	btn.button_down.connect(func() -> void:
		if not btn.disabled:
			run_scale.call(Vector2(press_scale, press_scale), 0.06, Tween.TRANS_QUAD)
	)
	btn.button_up.connect(func() -> void:
		var is_hov: bool = bool(btn.get_meta("_spring_hover", false)) and not btn.disabled
		var target := Vector2(hover_scale, hover_scale) if is_hov else Vector2.ONE
		run_scale.call(target, 0.11, Tween.TRANS_BACK)
	)


static func animate_modal_in(card: Control, backdrop: CanvasItem = null, duration: float = 0.16) -> void:
	if card == null or not card.is_inside_tree():
		return
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.93, 0.93)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, duration * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if backdrop != null:
		backdrop.modulate.a = 0.0
		tw.tween_property(backdrop, "modulate:a", 1.0, duration * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func animate_modal_out(
	card: Control,
	backdrop: CanvasItem = null,
	on_done: Callable = Callable(),
	duration: float = 0.11
) -> void:
	if card == null or not card.is_inside_tree():
		if on_done.is_valid():
			on_done.call()
		return
	card.pivot_offset = card.size * 0.5
	var tw := card.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(card, "scale", Vector2(0.95, 0.95), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(card, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if backdrop != null:
		tw.tween_property(backdrop, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if on_done.is_valid():
		tw.chain().tween_callback(on_done)


static func animate_stagger_children(
	container: Control,
	step_delay: float = 0.045,
	y_offset: float = 10.0,
	duration: float = 0.16
) -> void:
	if container == null or not container.is_inside_tree():
		return
	var idx := 0
	for child in container.get_children():
		if not (child is Control) or not (child as Control).visible:
			continue
		var c := child as Control
		c.modulate.a = 0.0
		c.scale = Vector2(0.96, 0.96)
		c.pivot_offset = c.size * 0.5
		var tw := c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(float(idx) * step_delay)
		tw.set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		idx += 1
	var _unused := y_offset


## Returns Vector2(top_inset, bottom_inset) in logical viewport pixels for notched/tall mobile displays.
static func get_safe_insets(vp: Viewport) -> Vector2:
	if vp == null:
		return Vector2.ZERO
	var vp_h := vp.get_visible_rect().size.y
	if vp_h <= 1.0:
		return Vector2.ZERO
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("window.__ricochetSafeArea ? window.__ricochetSafeArea() : '0,0,0'")
		if raw is String:
			var parts := (raw as String).split(",")
			if parts.size() >= 3:
				var sat := float(parts[0])
				var sab := float(parts[1])
				var inner_h := float(parts[2])
				if inner_h > 1.0:
					var scale_y := vp_h / inner_h
					return Vector2(clampf(sat * scale_y, 0.0, 72.0), clampf(sab * scale_y, 0.0, 48.0))
		return Vector2.ZERO
	if OS.has_feature("ios") or OS.has_feature("android"):
		var win_sz := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if win_sz.y > 0 and safe.size.y > 0:
			var scale_y := vp_h / float(win_sz.y)
			var top_px := maxf(0.0, float(safe.position.y)) * scale_y
			var bot_px := maxf(0.0, float(win_sz.y - (safe.position.y + safe.size.y))) * scale_y
			return Vector2(clampf(top_px, 0.0, 72.0), clampf(bot_px, 0.0, 48.0))
	return Vector2.ZERO
