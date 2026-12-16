"""
Generate high-fidelity pixel-art backgrounds & combat props using Python Pillow:
  - assets/backgrounds/bg_title_screen.png (720x1280)
  - assets/backgrounds/bg_sector1_arena.png (720x1280) — matches z2_arena_raw.jpg architectural richness!
  - assets/backgrounds/bg_sector2_arena.png (720x1280) — crisp aligned master from z2_arena_raw.png
  - assets/combat/tiles/sector_1/*.png & sector_2/*.png
  - assets/combat/pickups/*.png & assets/combat/projectiles/*.png
"""
from __future__ import annotations

import math
import os
import random
import sys
from pathlib import Path
from typing import List, Tuple

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixel_kit import (
    INK_DARK,
    INK_WARM,
    PixelCanvas,
    RGBA,
    hex_rgba,
    make_contact_sheet,
    make_ramp,
)

ROOT = Path(__file__).resolve().parents[2]
BG_DIR = ROOT / "assets" / "backgrounds"
T1_DIR = ROOT / "assets" / "combat" / "tiles" / "sector_1"
T2_DIR = ROOT / "assets" / "combat" / "tiles" / "sector_2"
PK_DIR = ROOT / "assets" / "combat" / "pickups"
PJ_DIR = ROOT / "assets" / "combat" / "projectiles"


def _inside_octagon(x: float, y: float, x0: float, y0: float, x1: float, y1: float, c: float) -> bool:
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    if (x - x0) + (y - y0) < c:
        return False
    if (x1 - x) + (y - y0) < c:
        return False
    if (x - x0) + (y1 - y) < c:
        return False
    if (x1 - x) + (y1 - y) < c:
        return False
    return True


def generate_sector1_arena_bg() -> Image.Image:
    """
    360x640 logical pixel-art Ironhaven Runic Crypt Octagonal Arena -> 2x NEAREST = 720x1280!
    Mirrors the architectural depth, angled 3D masonry walls, glowing corner braziers,
    cracked varied flagstones, moss accents, and central brass emblem of z2_arena_raw.jpg!
    """
    W, H = 360, 640
    # Matches Sector1Dungeon.ARENA_RECT = (16, 44, 328, 560) & CHAMFER_SIZE = 34
    ax0, ay0, ax1, ay1, ch = 16, 44, 344, 604, 34
    ox0, oy0, ox1, oy1, och = 0, 24, 360, 624, 48

    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[:, :] = (16, 15, 22, 255)  # deep crypt surround

    rng = random.Random(7701)

    # Pre-assign varied flagstone tile brightness & crack seeds across 24x24 stone grid
    grid_w, grid_h = 24, 24
    tile_tone = {}
    for gy in range(0, H // grid_h + 2):
        for gx in range(0, W // grid_w + 2):
            tile_tone[(gx, gy)] = rng.randint(-9, 9)

    # Vectorized arena floor & angled 3/4 masonry parapet walls!
    yy, xx = np.mgrid[0:H, 0:W]

    # Floor octagon mask
    in_floor = (
        (xx >= ax0) & (xx <= ax1) & (yy >= ay0) & (yy <= ay1)
        & ((xx - ax0) + (yy - ay0) >= ch)
        & ((ax1 - xx) + (yy - ay0) >= ch)
        & ((xx - ax0) + (ay1 - yy) >= ch)
        & ((ax1 - xx) + (ay1 - yy) >= ch)
    )
    # Outer wall parapet octagon mask
    in_wall = (
        (xx >= ox0) & (xx <= ox1) & (yy >= oy0) & (yy <= oy1)
        & ((xx - ox0) + (yy - oy0) >= och)
        & ((ox1 - xx) + (yy - oy0) >= och)
        & ((xx - ox0) + (oy1 - yy) >= och)
        & ((ox1 - xx) + (oy1 - yy) >= och)
        & (~in_floor)
    )

    # 1. Paint weathered irregular medieval flagstones inside floor (varied slab sizes + warm earthy slate)
    row = yy // 28
    stagger = ((row * 17) % 3) * 12
    col = (xx + stagger) // 32
    xin = (xx + stagger) % 32
    yin = yy % 28
    # Occasional double-wide or split flagstones for natural hand-laid dungeon stone feel
    shash = (((col * 374761393) ^ (row * 668265263)) & 0xFFFF).astype(np.int32)
    merge_h = ((shash & 7) == 0) & (xin == 0)
    stone_var = ((shash % 23) - 11).astype(np.int16)
    # Subtle micro-grain stone texture
    grain = (((xx * 1973 + yy * 9277) ^ (xx * yy)) & 7).astype(np.int16) - 3

    base_r = np.clip(64 + stone_var + grain, 38, 92)
    base_g = np.clip(59 + stone_var + grain, 36, 86)
    base_b = np.clip(62 + stone_var + grain, 38, 90)

    # Subtle radial vignette darker near walls, warm center
    dist_c = np.hypot((xx - 180.0) / 165.0, (yy - 324.0) / 280.0)
    vig = np.clip(1.08 - dist_c * 0.28, 0.70, 1.08)
    base_r = (base_r * vig).astype(np.int16)
    base_g = (base_g * vig).astype(np.int16)
    base_b = (base_b * vig).astype(np.int16)

    # Stone mortar joints & top-left stone bevel highlights
    is_mortar = ((xin == 0) & (~merge_h)) | (yin == 0)
    is_hi = ((xin == 1) | (yin == 1)) & (~is_mortar)
    is_sh = ((xin == 31) | (yin == 27)) & (~is_mortar)

    fr = np.where(is_mortar, 26, np.where(is_hi, np.minimum(base_r + 14, 255), np.where(is_sh, np.maximum(base_r - 12, 0), base_r)))
    fg = np.where(is_mortar, 24, np.where(is_hi, np.minimum(base_g + 13, 255), np.where(is_sh, np.maximum(base_g - 11, 0), base_g)))
    fb = np.where(is_mortar, 28, np.where(is_hi, np.minimum(base_b + 12, 255), np.where(is_sh, np.maximum(base_b - 10, 0), base_b)))

    # Apply floor
    arr[in_floor, 0] = fr[in_floor].astype(np.uint8)
    arr[in_floor, 1] = fg[in_floor].astype(np.uint8)
    arr[in_floor, 2] = fb[in_floor].astype(np.uint8)

    # 2. Paint thick beveled 3/4 masonry parapet walls around octagon (warm sandstone-slate!)
    wrow = yy // 9
    wxin = (xx + (wrow % 2) * 7) % 14
    wyin = yy % 9
    w_mortar = (wxin == 0) | (wyin == 0)
    w_hi = ((wxin == 1) | (wyin == 1)) & (~w_mortar)
    wall_lit = np.where(yy < 92, 1.20, np.where(yy > 556, 0.76, 0.98))
    wr = np.clip((np.where(w_mortar, 26, np.where(w_hi, 114, 84)) * wall_lit), 20, 152)
    wg = np.clip((np.where(w_mortar, 24, np.where(w_hi, 102, 74)) * wall_lit), 20, 140)
    wb = np.clip((np.where(w_mortar, 28, np.where(w_hi, 98, 72)) * wall_lit), 22, 136)
    arr[in_wall, 0] = wr[in_wall].astype(np.uint8)
    arr[in_wall, 1] = wg[in_wall].astype(np.uint8)
    arr[in_wall, 2] = wb[in_wall].astype(np.uint8)

    cv = PixelCanvas(W, H)
    cv.img = Image.fromarray(arr, "RGBA")
    cv.draw = ImageDraw.Draw(cv.img)

    # 3. Recessed Forged-Brass Inner Gutter Frame tracing the octagonal floor (gives z2-style architectural framing!)
    oct_pts = [
        (ax0 + ch, ay0),
        (ax1 - ch, ay0),
        (ax1, ay0 + ch),
        (ax1, ay1 - ch),
        (ax1 - ch, ay1),
        (ax0 + ch, ay1),
        (ax0, ay1 - ch),
        (ax0, ay0 + ch),
    ]
    outer_pts = [
        (ox0 + och, oy0),
        (ox1 - och, oy0),
        (ox1, oy0 + och),
        (ox1, oy1 - och),
        (ox1 - och, oy1),
        (ox0 + och, oy1),
        (ox0, oy1 - och),
        (ox0, oy0 + och),
    ]
    inset_pts = [
        (ax0 + ch + 18, ay0 + 24),
        (ax1 - ch - 18, ay0 + 24),
        (ax1 - 24, ay0 + ch + 18),
        (ax1 - 24, ay1 - ch - 18),
        (ax1 - ch - 18, ay1 - 24),
        (ax0 + ch + 18, ay1 - 24),
        (ax0 + 24, ay1 - ch - 18),
        (ax0 + 24, ay0 + ch + 18),
    ]
    # Recessed dark runic border trench + tarnished bronze curb
    for i in range(8):
        p_a = inset_pts[i]
        p_b = inset_pts[(i + 1) % 8]
        cv.line(p_a[0], p_a[1], p_b[0], p_b[1], (28, 24, 34, 210), width=6)
        cv.line(p_a[0], p_a[1], p_b[0], p_b[1], (74, 58, 36, 170), width=2)
    # Inner wall dark rim & forged iron crenellation trim
    cv.draw.polygon(oct_pts, outline=INK_DARK)
    cv.draw.polygon(outer_pts, outline=INK_DARK)
    # Recessed inner wall bevel shadow along north & west edges for dramatic 3/4 pit depth
    cv.rect(ax0 + ch, ay0 + 1, ax1 - ch, ay0 + 10, (10, 8, 16, 145))
    cv.rect(ax0 + 1, ay0 + ch, ax0 + 8, ay1 - ch, (10, 8, 16, 105))

    # 4. Ornate Carved Brass-and-Slate Central Arcane Compass Medallion (like z2 Bagua center!)
    ccx, ccy = 180, 324
    brass_dark = hex_rgba("#5C4724")
    brass_mid = hex_rgba("#8F6E34")
    brass_hi = hex_rgba("#BA944A")
    cv.ellip(ccx, ccy, 58, 58, (46, 44, 54, 180), outline=brass_dark)
    cv.ellip(ccx, ccy, 53, 53, (52, 50, 62, 160), outline=brass_mid)
    cv.ellip(ccx, ccy, 36, 36, (44, 42, 52, 180), outline=brass_dark)
    cv.ellip(ccx, ccy, 33, 33, (50, 48, 60, 160), outline=brass_hi)
    # 8 carved runic compass spokes
    for i in range(8):
        a = i * (math.pi / 4.0)
        cv.line(ccx + math.cos(a) * 36, ccy + math.sin(a) * 36, ccx + math.cos(a) * 53, ccy + math.sin(a) * 53, brass_mid, width=2)
    # Inner octagonal grate relief
    cv.ellip(ccx, ccy, 17, 17, (36, 34, 44, 210), outline=brass_dark)
    for gx in range(ccx - 10, ccx + 11, 4):
        cv.line(gx, ccy - 10, gx, ccy + 10, (22, 20, 28, 220), width=2)

    # Subtle weathered cracks & moss tufts on random floor flagstones
    for _ in range(28):
        fx = rng.randint(ax0 + 36, ax1 - 36)
        fy = rng.randint(ay0 + 36, ay1 - 36)
        if math.hypot(fx - ccx, fy - ccy) < 62:
            continue
        if rng.random() < 0.55:
            # Fine stone crack
            cv.line(fx, fy, fx + rng.randint(-7, 7), fy + rng.randint(-5, 5), (26, 24, 32, 200))
        else:
            # Mossy mortar tuft
            cv.rect(fx, fy, fx + 2, fy + 1, hex_rgba("#38573B"))
            cv.px(fx + 1, fy, hex_rgba("#527A4E"))

    # 5. Carved Iron Wall Pillars & Twin North Gargoyle Alcoves
    pillar_ramp = make_ramp("#262834", "#424659", "#69708A", "#98A1BF", "#D2DAF0")
    for px in (122, 238):
        # North wall carved stone gargoyle/lion relief sconces
        cv.shaded_rect(px - 10, ay0 - 18, px + 10, ay0 + 2, pillar_ramp, dither=False, outline=INK_DARK)
        cv.rect(px - 6, ay0 - 14, px + 6, ay0 - 5, hex_rgba("#3A3847"), outline=INK_DARK)
        cv.px(px - 3, ay0 - 10, hex_rgba("#FF9E38"))
        cv.px(px + 3, ay0 - 10, hex_rgba("#FF9E38"))
        # South iron drainage grates matching z2_arena_raw symmetry
        cv.shaded_rect(px - 12, ay1 - 12, px + 12, ay1 - 1, pillar_ramp, dither=False, outline=INK_DARK)
        for gx in range(px - 9, px + 10, 4):
            cv.line(gx, ay1 - 10, gx, ay1 - 3, INK_DARK, width=2)

    # 6. Four Warm Roaring Amber Corner Braziers casting dramatic radial golden light!
    braziers = [
        (ax0 + 18, ay0 + 18),
        (ax1 - 18, ay0 + 18),
        (ax0 + 18, ay1 - 18),
        (ax1 - 18, ay1 - 18),
    ]
    for bx, by in braziers:
        cv.add_glow(bx, by, 72.0, hex_rgba("#FF8C2E"), 0.28)
        cv.add_glow(bx, by, 30.0, hex_rgba("#FFD25C"), 0.34)
        # Forged iron brazier bowl
        cv.shaded_ellip(bx, by, 9.0, 9.0, pillar_ramp, dither=False, outline=INK_DARK)
        cv.ellip(bx, by, 6.0, 6.0, hex_rgba("#D9381E"))
        cv.ellip(bx, by, 4.0, 4.0, hex_rgba("#FFA832"))
        cv.ellip(bx, by, 2.0, 2.0, hex_rgba("#FFF7B8"))

    # Wall edge forged rivets along left/right iron parapet
    for ry in (150, 324, 498):
        for rx in (8, 352):
            cv.shaded_rect(rx - 5, ry - 8, rx + 5, ry + 8, pillar_ramp, dither=False, outline=INK_DARK)
            cv.rect(rx - 2, ry - 2, rx + 2, ry + 2, brass_hi)

    return cv.scale_nearest(2)


def generate_sector2_arena_bg() -> Image.Image:
    """Crisp pixel-art master from art_production_kit/zone_2/raw_masters/z2_arena_raw.png -> 720x1280."""
    raw_path = ROOT / "art_production_kit" / "zone_2" / "raw_masters" / "z2_arena_raw.png"
    if raw_path.exists():
        raw = Image.open(raw_path).convert("RGBA")
        # Resize cleanly to 720x1280 (exact aspect ratio match!) with crisp Lanczos -> slight pixel snap
        out = raw.resize((720, 1280), Image.Resampling.LANCZOS)
        return out
    return generate_sector1_arena_bg()


def generate_title_bg() -> Image.Image:
    """
    360x640 logical pixel-art Grand Sanctuary Gatehouse Title Backdrop -> 2x NEAREST = 720x1280!
    Richly hand-inked stonework, misty shanshui-mountain threshold, ornate rose window,
    twin blazing braziers, glowing cyan-and-gold ricochet arcs, and ancient stepped stairs!
    """
    W, H = 360, 640
    cv = PixelCanvas(W, H)

    # 1. Atmospheric twilight sky gradient visible through central sanctuary arch
    sky_top = hex_rgba("#0D1324")
    sky_mid = hex_rgba("#1B2B45")
    sky_low = hex_rgba("#2B4A5E")
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    for y in range(H):
        t = y / float(H)
        if t < 0.55:
            u = t / 0.55
            r = int(sky_top[0] + (sky_mid[0] - sky_top[0]) * u)
            g = int(sky_top[1] + (sky_mid[1] - sky_top[1]) * u)
            b = int(sky_top[2] + (sky_mid[2] - sky_top[2]) * u)
        else:
            u = (t - 0.55) / 0.45
            r = int(sky_mid[0] + (sky_low[0] - sky_mid[0]) * u)
            g = int(sky_mid[1] + (sky_low[1] - sky_mid[1]) * u)
            b = int(sky_mid[2] + (sky_low[2] - sky_mid[2]) * u)
        arr[y, :] = (r, g, b, 255)
    cv.img = Image.fromarray(arr, "RGBA")
    cv.draw = ImageDraw.Draw(cv.img)

    # 2. Distant misty Shanshui mountain peaks glimpsed through the archway
    mtn_far = hex_rgba("#1F384A")
    mtn_near = hex_rgba("#162838")
    pts_far = [(50, 480), (110, 310), (155, 370), (210, 285), (275, 360), (320, 480)]
    pts_near = [(40, 520), (95, 380), (165, 420), (230, 355), (310, 450), (330, 520)]
    cv.poly(pts_far, mtn_far)
    cv.poly(pts_near, mtn_near)
    # Soft drifting mist veil across valley
    cv.add_glow(180, 410, 140.0, hex_rgba("#52B8B0"), 0.22)

    # 3. Ornate Stained-Glass Runic Rose Window centered behind the title logo
    rcx, rcy = 180, 218
    gold = make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0")
    cv.shaded_ellip(rcx, rcy, 92, 92, make_ramp("#181A28", "#2B3045", "#434C6B", "#6A769E", "#A4B2D9"), dither=False, outline=INK_DARK)
    cv.ellip(rcx, rcy, 80, 80, hex_rgba("#18344A"), outline=gold[2])
    # Radial stained-glass spokes & teal/gold medallions
    for i in range(12):
        a = i * (math.pi / 6.0)
        cv.line(rcx, rcy, rcx + math.cos(a) * 80, rcy + math.sin(a) * 80, gold[1], width=2)
        mx = int(round(rcx + math.cos(a + 0.26) * 62))
        my = int(round(rcy + math.sin(a + 0.26) * 62))
        cv.ellip(mx, my, 8.0, 8.0, hex_rgba("#276E7D"), outline=gold[2])
    cv.ellip(rcx, rcy, 44, 44, hex_rgba("#1B2238"), outline=gold[3])
    # Geometric inscribed diamond & triangle (Ricochet crest!)
    tri_a = [(rcx, rcy - 58), (rcx + 50, rcy + 30), (rcx - 50, rcy + 30)]
    tri_b = [(rcx, rcy + 58), (rcx + 50, rcy - 30), (rcx - 50, rcy - 30)]
    cv.draw.polygon(tri_a, outline=gold[3])
    cv.draw.polygon(tri_b, outline=hex_rgba("#38E8FF"))

    # 4. Massive Hand-Inked Gothic Stone Columns flanking Left & Right!
    stone = make_ramp("#15141F", "#252436", "#3C3A52", "#5D5A78", "#8C89AB")
    for x0, x1 in [(0, 66), (294, 360)]:
        for y in range(60, 560, 20):
            off = 14 if ((y // 20) % 2) else 0
            for x in range(x0, x1, 28):
                bx0 = max(x0, x - off)
                bx1 = min(x1, bx0 + 27)
                cv.shaded_rect(bx0, y, bx1, y + 19, stone, dither=False, outline=INK_DARK)
        # Carved gilded capital & plinth ledges
        cv.shaded_rect(x0, 96, x1, 108, gold, dither=False, outline=INK_DARK)
        cv.shaded_rect(x0, 504, x1, 514, gold, dither=False, outline=INK_DARK)

    # Grand gothic stone arch overhead connecting columns
    for r in range(118, 148, 3):
        cv.draw.arc([180 - r, 90 - r // 2, 180 + r, 90 + r], 180, 360, fill=stone[2], width=3)

    # 5. Stepped Ancient Sanctuary Stone Staircase at bottom (y = 514..640)
    for i in range(6):
        sy = 514 + i * 21
        cv.shaded_rect(0, sy, W - 1, sy + 20, stone, vertical=True, dither=True, outline=INK_DARK)
        cv.line(0, sy + 1, W - 1, sy + 1, stone[3])
        for sx in range(20 + (i % 2) * 24, W, 48):
            cv.line(sx, sy, sx, sy + 20, INK_DARK)

    # 6. Twin Roaring Wall Braziers with Warm Firelight Pools!
    for bx in (68, 292):
        by = 290
        cv.add_glow(bx, by - 10, 86.0, hex_rgba("#FF7A24"), 0.34)
        cv.add_glow(bx, by - 10, 34.0, hex_rgba("#FFE074"), 0.38)
        # Wrought-iron sconce cage
        cv.shaded_poly([(bx - 14, by), (bx + 14, by), (bx + 8, by + 18), (bx - 8, by + 18)], stone, dither=False, outline=INK_DARK)
        cv.line(bx - 16, by, bx + 16, by, gold[3], width=2)
        # Layered pixel flame
        cv.shaded_poly([(bx - 10, by), (bx + 10, by), (bx + 4, by - 22), (bx, by - 34), (bx - 5, by - 20)], make_ramp("#9E1E14", "#DE4818", "#FF8C24", "#FFDB58", "#FFFCE0"), dither=False)

    # 7. Crisp Dynamic Ricochet Laser Beams glancing across the sanctuary columns!
    p0, p1, p2, p3 = (305, 58), (58, 142), (302, 232), (58, 348)
    for a, b, col in [(p0, p1, hex_rgba("#FFE074")), (p1, p2, hex_rgba("#4CF8FF")), (p2, p3, hex_rgba("#4CF8FF"))]:
        cv.line(a[0], a[1], b[0], b[1], (col[0], col[1], col[2], 120), width=5)
        cv.line(a[0], a[1], b[0], b[1], col, width=2)
        cv.line(a[0], a[1], b[0], b[1], hex_rgba("#FFFFFF"), width=1)
    # Starburst ricochet impact sparks at wall bounce points!
    for spx, spy, scol in [(58, 142, hex_rgba("#FFE074")), (302, 232, hex_rgba("#4CF8FF"))]:
        cv.add_glow(spx, spy, 22.0, scol, 0.5)
        cv.line(spx - 16, spy, spx + 16, spy, hex_rgba("#FFFFFF"), width=1)
        cv.line(spx, spy - 16, spx, spy + 16, hex_rgba("#FFFFFF"), width=1)

    return cv.scale_nearest(2)


def generate_combat_tiles_and_fx() -> None:
    """Remake Sector 1 & 2 tiles, bumpers, pillars, altars, pickups, and projectiles in crisp Pillow art."""
    T1_DIR.mkdir(parents=True, exist_ok=True)
    T2_DIR.mkdir(parents=True, exist_ok=True)
    PK_DIR.mkdir(parents=True, exist_ok=True)
    PJ_DIR.mkdir(parents=True, exist_ok=True)

    stone = make_ramp("#222536", "#393F57", "#596385", "#8B97BD", "#C8D4F5")
    jade = make_ramp("#143B38", "#21615B", "#349186", "#60C4B4", "#A8F0E2")
    gold = make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0")
    crimson = make_ramp("#4A0D18", "#87182B", "#C72A3E", "#F55B67", "#FFA6AC")
    cyan = make_ramp("#0C506B", "#1487AD", "#29DBFF", "#87F5FF", "#FFFFFF")

    # Sector 1 bumper (28x28)
    b = PixelCanvas(14, 14)
    b.shaded_ellip(7, 7, 6.0, 6.0, stone, dither=False, outline=INK_DARK)
    b.shaded_ellip(7, 7, 3.8, 3.8, cyan, dither=False, spec=True, outline=gold[3])
    b.outline(INK_DARK)
    b.scale_nearest(2).save(T1_DIR / "tile_bumper.png")

    # Sector 1 cursed altar (68x68)
    alt = PixelCanvas(34, 34)
    alt.shaded_ellip(17, 17, 14.5, 14.5, stone, dither=True, outline=INK_DARK)
    alt.shaded_ellip(17, 17, 10.5, 10.5, crimson, dither=False, outline=gold[3])
    alt.ellip(17, 17, 5.5, 5.5, hex_rgba("#FF425B"))
    alt.ellip(17, 17, 2.5, 2.5, hex_rgba("#FFF2A6"))
    alt.outline(INK_DARK)
    alt.add_glow(17, 17, 14.0, hex_rgba("#FF3B5C"), 0.35)
    alt.scale_nearest(2).save(T1_DIR / "cursed_altar.png")

    # Sector 1 floor & wall tiles (32x32)
    fl = PixelCanvas(32, 32, hex_rgba("#383642"))
    fl.rect(0, 0, 31, 31, hex_rgba("#383642"), outline=hex_rgba("#1E1D26"))
    fl.line(1, 1, 30, 1, hex_rgba("#4D4A59"))
    fl.img.save(T1_DIR / "tile_floor.png")
    wl = PixelCanvas(32, 32, hex_rgba("#4A4857"))
    wl.shaded_rect(0, 0, 31, 31, stone, dither=False, outline=INK_DARK)
    wl.img.save(T1_DIR / "tile_wall.png")

    # Sector 2 Tidal Pillars (112x56: 2 frames of 56x56 — raised & cracked/warning!)
    p_strip = Image.new("RGBA", (112, 56), (0, 0, 0, 0))
    for f in range(2):
        cv = PixelCanvas(28, 28)
        cv.shaded_rect(5, 6, 22, 23, make_ramp("#383A32", "#5B5E50", "#878A74", "#B5B89E", "#E6E8CF"), dither=True, outline=INK_WARM)
        cv.shaded_rect(3, 4, 24, 9, jade, dither=False, outline=INK_WARM)
        cv.rect(4, 21, 23, 24, hex_rgba("#4A4B40"), outline=INK_WARM)
        # Carved glowing turquoise rune column
        rc = hex_rgba("#FFFFFF") if f == 1 else hex_rgba("#36F0E0")
        cv.line(14, 11, 14, 19, rc, width=2)
        cv.line(11, 14, 17, 14, rc)
        if f == 1:
            cv.line(7, 11, 12, 16, INK_DARK)
            cv.line(20, 12, 16, 19, INK_DARK)
        cv.outline(INK_WARM)
        cv.add_contact_shadow(14, 25, 11.0, 3.0, 105)
        p_strip.alpha_composite(cv.scale_nearest(2), (f * 56, 0))
    p_strip.save(T2_DIR / "tile_pillar_z2.png")

    # Sector 2 Submerged Pillar Ripples (56x56)
    sub = PixelCanvas(28, 28)
    sub.ellip(14, 15, 11.0, 9.0, (24, 96, 106, 150), outline=hex_rgba("#7CF5EA"))
    sub.ellip(14, 15, 7.0, 5.5, (32, 126, 134, 130), outline=hex_rgba("#B8FFF8"))
    sub.scale_nearest(2).save(T2_DIR / "tile_pillar_submerged_z2.png")

    # Sector 2 Sunken Shrine Altar (68x68)
    s_alt = PixelCanvas(34, 34)
    s_alt.shaded_ellip(17, 17, 14.5, 14.5, jade, dither=True, outline=INK_WARM)
    s_alt.shaded_ellip(17, 17, 9.5, 9.5, gold, dither=False, outline=INK_WARM)
    s_alt.ellip(17, 17, 5.0, 5.0, hex_rgba("#38F8FF"))
    s_alt.ellip(17, 17, 2.2, 2.2, hex_rgba("#FFFFFF"))
    s_alt.outline(INK_WARM)
    s_alt.add_glow(17, 17, 14.0, hex_rgba("#38F8FF"), 0.35)
    s_alt.scale_nearest(2).save(T2_DIR / "sunken_shrine_altar.png")

    # Sector 2 floor & wall tiles (32x32)
    fl2 = PixelCanvas(32, 32, hex_rgba("#4A5045"))
    fl2.rect(0, 0, 31, 31, hex_rgba("#4A5045"), outline=hex_rgba("#2B3028"))
    fl2.img.save(T2_DIR / "tile_floor_z2.png")
    wl2 = PixelCanvas(32, 32, hex_rgba("#4C544B"))
    wl2.shaded_rect(0, 0, 31, 31, jade, dither=False, outline=INK_WARM)
    wl2.img.save(T2_DIR / "tile_wall_z2.png")

    # Crisp Pickups (xp 12x12, shard 12x12, fusion_core 18x18, heal 14x14)
    xp = PixelCanvas(12, 12)
    xp.shaded_poly([(6, 1), (10, 6), (6, 10), (2, 6)], make_ramp("#0C593A", "#169660", "#32E89B", "#8CFFC8", "#FFFFFF"), dither=False)
    xp.outline(INK_DARK)
    xp.img.save(PK_DIR / "pickup_xp.png")

    sh = PixelCanvas(12, 12)
    sh.shaded_poly([(6, 1), (10, 4), (9, 10), (3, 10), (2, 4)], gold, dither=False)
    sh.outline(INK_DARK)
    sh.img.save(PK_DIR / "pickup_shard.png")

    fc = PixelCanvas(18, 18)
    fc.shaded_ellip(9, 9, 7.0, 7.0, gold, dither=False, outline=INK_DARK)
    fc.shaded_ellip(9, 9, 4.2, 4.2, cyan, dither=False, spec=True)
    fc.outline(INK_DARK)
    fc.img.save(PK_DIR / "pickup_fusion_core.png")

    hl = PixelCanvas(14, 14)
    hl.shaded_poly([(7, 12), (2, 7), (2, 4), (4, 2), (7, 4), (10, 2), (12, 4), (12, 7)], crimson, dither=False)
    hl.px(4, 4, hex_rgba("#FFFFFF"))
    hl.outline(INK_DARK)
    hl.img.save(PK_DIR / "pickup_heal.png")

    # Crisp Projectiles
    rb = PixelCanvas(24, 10)
    rb.shaded_poly([(2, 5), (7, 2), (22, 5), (7, 8)], cyan, dither=False)
    rb.line(6, 5, 20, 5, hex_rgba("#FFFFFF"), width=2)
    rb.outline(INK_DARK)
    rb.img.save(PJ_DIR / "proj_rail_bolt.png")

    fp = PixelCanvas(10, 10)
    fp.shaded_ellip(5, 5, 3.6, 3.6, make_ramp("#8A240E", "#D95218", "#FF9A29", "#FFE066", "#FFFFFF"), dither=False)
    fp.outline(INK_DARK)
    fp.img.save(PJ_DIR / "proj_flak_pellet.png")

    sb = PixelCanvas(14, 8)
    sb.shaded_poly([(1, 4), (6, 1), (12, 4), (6, 7)], cyan, dither=False)
    sb.outline(INK_DARK)
    sb.img.save(PJ_DIR / "proj_spark_bolt.png")

    eo = PixelCanvas(12, 12)
    eo.shaded_ellip(6, 6, 4.4, 4.4, make_ramp("#660C2B", "#B8184B", "#FF3878", "#FF96B8", "#FFFFFF"), dither=False, spec=True)
    eo.outline(INK_DARK)
    eo.img.save(PJ_DIR / "proj_enemy_orb.png")

    en = PixelCanvas(18, 6)
    en.shaded_poly([(1, 3), (6, 1), (16, 3), (6, 5)], crimson, dither=False)
    en.line(5, 3, 14, 3, hex_rgba("#FFFFFF"))
    en.outline(INK_DARK)
    en.img.save(PJ_DIR / "proj_enemy_needle.png")


def generate_all_arenas_and_bg() -> None:
    BG_DIR.mkdir(parents=True, exist_ok=True)
    s1 = generate_sector1_arena_bg()
    s1.save(BG_DIR / "bg_sector1_arena.png")
    print(f"Generated bg_sector1_arena.png ({s1.size})")

    s2 = generate_sector2_arena_bg()
    s2.save(BG_DIR / "bg_sector2_arena.png")
    print(f"Generated bg_sector2_arena.png ({s2.size})")

    tt = generate_title_bg()
    tt.save(BG_DIR / "bg_title_screen.png")
    print(f"Generated bg_title_screen.png ({tt.size})")

    generate_combat_tiles_and_fx()
    print("Generated all combat tiles, pillars, altars, pickups & projectiles.")

    out_dir = Path(os.environ.get("PREVIEW_OUT_DIR", str(ROOT / "tools" / "art_gen" / "previews")))
    out_dir.mkdir(parents=True, exist_ok=True)
    # Save scaled-down side-by-side preview of the 3 backdrops
    comp = Image.new("RGBA", (360 * 3 + 32, 640 + 24), (20, 18, 28, 255))
    for i, im in enumerate([tt, s1, s2]):
        comp.alpha_composite(im.resize((360, 640), Image.Resampling.NEAREST), (8 + i * 368, 12))
    comp.save(out_dir / "backdrops_preview.png")


if __name__ == "__main__":
    generate_all_arenas_and_bg()
