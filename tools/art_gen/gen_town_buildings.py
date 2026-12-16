"""
Generate ALL 60 Sanctuary buildings (30 Zone 1 Ironhaven + 30 Zone 2 Yunshui Cloister)
as crisp 96x96 hand-inked top-down 3/4 pixel-art sprites using Python Pillow.
Zone 2 faithfully follows art_production_kit/zone_2/raw_masters/z2_buildings_{a,b}_raw.jpg.
Zone 1 delivers matching high-craft medieval fantasy architectural fidelity.
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path
from typing import List, Tuple

from PIL import Image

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
Z1_BLDG_DIR = ROOT / "assets" / "sanctuary" / "zone_1" / "buildings"
Z2_BLDG_DIR = ROOT / "assets" / "sanctuary" / "zone_2" / "buildings"

# Shared architectural ramps (top-left warm light, cool shadow, warm charcoal ink)
STONE_GRAY = make_ramp("#3A3D45", "#5B606B", "#858C99", "#B4BCC7", "#E4EAF0")
STONE_WARM = make_ramp("#4A4238", "#756858", "#A3947E", "#CFC1AA", "#F2E9D8")
STONE_JADE = make_ramp("#364A45", "#54736A", "#7EA396", "#B0CFC2", "#E3F2EC")
WOOD_DARK = make_ramp("#2E1C14", "#4F3122", "#784C35", "#A66E4E", "#D69D78")
WOOD_RED = make_ramp("#3D1014", "#6E1D21", "#A62E2E", "#D95048", "#FF8C7A")
PLASTER = make_ramp("#6E6A63", "#9C968B", "#CCC5B8", "#EBE5D8", "#FCF9F2")
ROOF_SLATE = make_ramp("#1D2430", "#303B4D", "#4A5A73", "#7085A3", "#A8BCD6")
ROOF_RED = make_ramp("#4A1418", "#802226", "#BD3836", "#E86054", "#FFA08C")
ROOF_JADE = make_ramp("#143B38", "#21615B", "#349186", "#60C4B4", "#A8F0E2")
ROOF_BLUE = make_ramp("#182B4A", "#274775", "#3C6BA8", "#659AD6", "#A8D2FA")
ROOF_GOLD = make_ramp("#664010", "#A66C18", "#E0A02B", "#FFD454", "#FFF6B8")
ROOF_GREEN = make_ramp("#1B3B24", "#2E633A", "#489153", "#75BF78", "#B4E8AE")
ROOF_VIOLET = make_ramp("#2B1845", "#4D2B78", "#7945B3", "#AB72E0", "#DFB8FF")
WATER_TEAL = make_ramp("#195259", "#287D85", "#43ABB0", "#7CD6D4", "#C4F7F2")
GLOW_WARM = hex_rgba("#FFCC54")
GLOW_LANTERN = hex_rgba("#FF6B2B")
GLOW_JADE = hex_rgba("#4CF8DC")


def _draw_stone_plinth(cv: PixelCanvas, cx: int, by: int, hw: int, h: int, ramp=STONE_WARM) -> None:
    """3/4 top-down beveled stone foundation platform with front steps."""
    cv.shaded_rect(cx - hw, by - h, cx + hw, by, ramp, vertical=True, dither=False, outline=INK_WARM)
    cv.line(cx - hw + 1, by - h + 1, cx + hw - 1, by - h + 1, ramp[4])
    # Center front stone steps
    sw = max(3, hw // 3)
    cv.shaded_rect(cx - sw, by - h + 1, cx + sw, by + 1, ramp, vertical=True, dither=False, outline=INK_WARM)
    for sy in range(by - h + 3, by + 1, 2):
        cv.line(cx - sw + 1, sy, cx + sw - 1, sy, ramp[0])


def _draw_pagoda_roof(
    cv: PixelCanvas,
    cx: int,
    ry: int,
    hw: int,
    h: int,
    ramp,
    trim=ROOF_GOLD,
    finial: bool = False,
) -> None:
    """Upturned curved Chinese eave roof with ribbed tiles and golden crest."""
    pts = [
        (cx - hw - 2, ry - 1),  # upturned left eave tip
        (cx - hw + 2, ry + 1),
        (cx + hw - 2, ry + 1),
        (cx + hw + 2, ry - 1),  # upturned right eave tip
        (cx + max(3, hw - 4), ry - h),
        (cx - max(3, hw - 4), ry - h),
    ]
    cv.shaded_poly(pts, ramp, dither=True, outline=INK_WARM)
    # Crisp vertical tile rib lines
    for rx in range(cx - hw + 3, cx + hw - 2, 3):
        cv.line(rx, ry - h + 1, rx, ry, ramp[0])
    # Upturned ridge trim
    cv.line(cx - max(3, hw - 4), ry - h, cx + max(3, hw - 4), ry - h, trim[3])
    cv.px(cx - hw - 2, ry - 2, trim[3])
    cv.px(cx + hw + 2, ry - 2, trim[3])
    if finial:
        cv.line(cx, ry - h - 5, cx, ry - h, trim[2], width=2)
        cv.px(cx, ry - h - 6, trim[4])


def _draw_gable_roof(
    cv: PixelCanvas,
    cx: int,
    ry: int,
    hw: int,
    h: int,
    ramp,
    trim=WOOD_DARK,
) -> None:
    """Crisp top-down 3/4 medieval pitched roof with shingle texture and eaves."""
    pts = [
        (cx - hw, ry),
        (cx + hw, ry),
        (cx + max(2, hw - 3), ry - h),
        (cx - max(2, hw - 3), ry - h),
    ]
    cv.shaded_poly(pts, ramp, dither=True, outline=INK_WARM)
    # Shingle rows
    for sy in range(ry - h + 2, ry, 2):
        cv.line(cx - hw + 2, sy, cx + hw - 2, sy, ramp[0])
    # Roof ridge beam & eaves
    cv.line(cx - max(2, hw - 3), ry - h, cx + max(2, hw - 3), ry - h, ramp[4])
    cv.line(cx - hw, ry, cx + hw, ry, trim[1])


def _draw_lantern(cv: PixelCanvas, x: int, y: int, col: RGBA = GLOW_LANTERN) -> None:
    cv.rect(x - 1, y - 1, x + 1, y + 1, col)
    cv.px(x, y, hex_rgba("#FFF6B8"))


def _draw_window(cv: PixelCanvas, x0: int, y0: int, x1: int, y1: int, glow: RGBA = GLOW_WARM) -> None:
    cv.rect(x0, y0, x1, y1, glow, outline=INK_WARM)
    if x1 - x0 >= 3:
        cv.px(x0 + 1, y0 + 1, hex_rgba("#FFFCE0"))


# ==============================================================================
# ZONE 2: YUNSHUI CLOISTER BUILDINGS (Faithful to z2_buildings_a & b raw masters)
# Drawn on 48x48 logical canvas -> 2x NEAREST = 96x96 ultra-crisp pixel art!
# ==============================================================================


def draw_z2_reef_mason(cv: PixelCanvas, tier: int) -> None:
    # Row 1 of z2_buildings_a_raw.jpg: Quarry stall -> Stone Paifang + Kiln -> Jade Paifang -> Grand 3-Bay Jade Archway -> Imperial Gold-Jade Paifang
    cx, by = 24, 43
    if tier == 1:
        # Cozy stone quarry shed + raw jade boulder + workbench
        cv.shaded_rect(cx - 10, by - 14, cx + 10, by - 1, STONE_WARM, dither=True, outline=INK_WARM)
        cv.rect(cx - 6, by - 11, cx + 8, by - 1, WOOD_DARK[0])
        # Workbench & tools
        cv.shaded_rect(cx - 4, by - 6, cx + 6, by - 3, WOOD_DARK, dither=False, outline=INK_WARM)
        # Bamboo canopy roof
        _draw_gable_roof(cv, cx + 1, by - 12, 11, 5, ROOF_GREEN, WOOD_DARK)
        # Big glowing raw jade boulder on left!
        cv.shaded_poly([(cx - 16, by), (cx - 15, by - 9), (cx - 10, by - 11), (cx - 7, by - 3), (cx - 9, by)], ROOF_JADE, dither=False, outline=INK_WARM)
        cv.px(cx - 12, by - 7, GLOW_JADE)
    else:
        # Iconic Chinese Stone/Jade Paifang Ceremonial Archway growing T2 -> T5!
        arch_w = 10 + tier * 2  # 14..20
        arch_h = 12 + tier * 3  # 18..27
        plinth_r = STONE_WARM if tier == 2 else STONE_JADE
        roof_r = STONE_WARM if tier == 2 else ROOF_JADE
        trim_r = STONE_WARM if tier == 2 else (ROOF_GOLD if tier >= 5 else STONE_JADE)

        # Pillar bases & columns (2 pillars T2, 4 pillars T3-T5!)
        pillars = [-arch_w + 3, arch_w - 3] if tier == 2 else [-arch_w + 2, -arch_w // 3, arch_w // 3, arch_w - 2]
        for px in pillars:
            cv.shaded_rect(cx + px - 2, by - arch_h + 2, cx + px + 2, by, plinth_r, vertical=False, dither=False, outline=INK_WARM)
            cv.rect(cx + px - 3, by - 2, cx + px + 3, by, plinth_r[2], outline=INK_WARM)

        # Carved lintel beams & central name plaque
        cv.shaded_rect(cx - arch_w + 1, by - arch_h + 2, cx + arch_w - 1, by - arch_h + 7, plinth_r, dither=False, outline=INK_WARM)
        cv.rect(cx - 4, by - arch_h + 3, cx + 4, by - arch_h + 6, ROOF_JADE[3] if tier >= 3 else STONE_WARM[3], outline=INK_WARM)

        # Roof tiers (1 main roof T2, 3-bay stepped jade roofs T3-T5!)
        if tier >= 3:
            _draw_pagoda_roof(cv, cx - arch_w + 5, by - arch_h + 3, 7, 4, roof_r, trim_r)
            _draw_pagoda_roof(cv, cx + arch_w - 5, by - arch_h + 3, 7, 4, roof_r, trim_r)
        _draw_pagoda_roof(cv, cx, by - arch_h - (2 if tier >= 3 else 0), 9 + tier, 5, roof_r, trim_r, finial=(tier >= 4))

        # Hanging jade lanterns on T4-T5
        if tier >= 4:
            _draw_lantern(cv, cx - arch_w + 1, by - arch_h + 9, GLOW_JADE)
            _draw_lantern(cv, cx + arch_w - 1, by - arch_h + 9, GLOW_JADE)

        # Stone kiln / glowing jade cauldron beside right pillar!
        kx = cx + arch_w - 3 if tier >= 4 else cx + arch_w + 1
        ky = by - 1
        if tier == 2:
            cv.shaded_ellip(kx, ky - 4, 4.0, 5.0, STONE_WARM, dither=False, outline=INK_WARM)
            cv.rect(kx - 1, ky - 4, kx + 1, ky - 2, GLOW_LANTERN)
        else:
            cv.shaded_ellip(kx, ky - 4, 4.2, 3.8, ROOF_JADE, dither=False, outline=INK_WARM)
            cv.ellip(kx, ky - 4, 1.8, 1.4, GLOW_JADE)


def draw_z2_kelp_bakery(cv: PixelCanvas, tier: int) -> None:
    # Row 2 of z2_buildings_a_raw.jpg: Bamboo steamer stall -> Timber bao house -> Octagonal tea house -> 2-tier crimson lantern teahouse -> 3-tier imperial jade-roof tea pavilion
    cx, by = 24, 43
    if tier == 1:
        # Bamboo Bao Steamer Stall on wooden deck
        cv.shaded_rect(cx - 14, by - 4, cx + 14, by - 1, WOOD_DARK, dither=False, outline=INK_WARM)
        for px in (-12, 12):
            cv.line(cx + px, by - 16, cx + px, by, WOOD_DARK[1], width=2)
        cv.shaded_rect(cx - 11, by - 10, cx + 4, by - 4, WOOD_DARK, dither=False, outline=INK_WARM)
        _draw_gable_roof(cv, cx - 2, by - 14, 13, 5, ROOF_GOLD, WOOD_DARK)
        # Stacked steaming bamboo bao baskets on right!
        cv.shaded_rect(cx + 6, by - 10, cx + 12, by - 4, STONE_WARM, dither=False, outline=INK_WARM)
        cv.line(cx + 6, by - 7, cx + 12, by - 7, INK_WARM)
        cv.px(cx + 8, by - 12, hex_rgba("#FFFFFF"))
        cv.px(cx + 10, by - 13, hex_rgba("#E8F5F0"))
    elif tier == 2:
        # Timber Moon-Window Bakery House with warm red lanterns
        _draw_stone_plinth(cv, cx, by, 14, 4, WOOD_DARK)
        cv.shaded_rect(cx - 11, by - 16, cx + 11, by - 4, WOOD_DARK, dither=True, outline=INK_WARM)
        # Circular moon-window with warm glow
        cv.ellip(cx - 4, by - 10, 3.5, 3.5, GLOW_WARM, outline=INK_WARM)
        cv.ellip(cx - 4, by - 10, 1.5, 1.5, hex_rgba("#FFFCE0"))
        # Steamer counter right
        cv.shaded_rect(cx + 3, by - 9, cx + 10, by - 4, STONE_WARM, dither=False, outline=INK_WARM)
        _draw_pagoda_roof(cv, cx, by - 15, 14, 7, WOOD_DARK, ROOF_GOLD)
        _draw_lantern(cv, cx - 12, by - 12)
        _draw_lantern(cv, cx + 12, by - 12)
    else:
        # Octagonal 1/2/3-tier Jiangnan Tea-House Pavilion with glowing red lanterns!
        hw = 12 + tier  # 15..17
        _draw_stone_plinth(cv, cx, by, hw, 5, WOOD_DARK)
        wall_r = WOOD_RED if tier >= 4 else WOOD_DARK
        roof_r = ROOF_JADE if tier == 5 else (ROOF_RED if tier == 4 else WOOD_DARK)
        floors = 1 if tier == 3 else (2 if tier == 4 else 3)
        cur_y = by - 5
        for fl in range(floors):
            fw = hw - 2 - fl * 3
            fh = 9 if fl == 0 else 7
            cv.shaded_rect(cx - fw, cur_y - fh, cx + fw, cur_y, wall_r, dither=True, outline=INK_WARM)
            # Arched doorway / glowing lattice windows
            if fl == 0:
                cv.ellip(cx, cur_y - 4, 3.5, 4.0, GLOW_WARM, outline=INK_WARM)
                cv.rect(cx - 3, cur_y - 4, cx + 3, cur_y, GLOW_WARM)
                # Steamer baskets on balcony
                cv.shaded_rect(cx + fw - 5, cur_y - 4, cx + fw - 1, cur_y, STONE_WARM, dither=False, outline=INK_WARM)
            else:
                _draw_window(cv, cx - fw + 3, cur_y - fh + 2, cx + fw - 3, cur_y - 2)
            # Red wooden railing
            cv.line(cx - fw - 1, cur_y - 1, cx + fw + 1, cur_y - 1, WOOD_RED[3])
            _draw_pagoda_roof(cv, cx, cur_y - fh + 1, fw + 4, 5, roof_r, ROOF_GOLD, finial=(fl == floors - 1))
            # Hanging glowing red lanterns at eaves!
            _draw_lantern(cv, cx - fw - 2, cur_y - fh + 3)
            _draw_lantern(cv, cx + fw + 2, cur_y - fh + 3)
            cur_y -= fh + 3


def draw_z2_tide_shrine(cv: PixelCanvas, tier: int) -> None:
    # Row 3 of z2_buildings_a_raw.jpg: Stone bell lantern -> Jade bell pavilion -> 3/4/5-story crimson-and-jade bell pagoda!
    cx, by = 24, 43
    if tier == 1:
        # Carved Stone Lantern Shrine with hanging brass bell
        _draw_stone_plinth(cv, cx, by, 7, 4, STONE_WARM)
        cv.shaded_rect(cx - 4, by - 15, cx + 4, by - 4, STONE_WARM, dither=False, outline=INK_WARM)
        cv.rect(cx - 3, by - 14, cx + 3, by - 8, INK_WARM)
        cv.ellip(cx, by - 11, 2.0, 2.5, ROOF_GOLD[2])
        _draw_pagoda_roof(cv, cx, by - 15, 8, 5, STONE_WARM, STONE_WARM, finial=True)
    else:
        # Towering Bell Pagoda (tier 2 = 2-tier jade bell kiosk, tier 3..5 = 3..5-story pagoda!)
        floors = tier
        base_hw = 10 + min(tier, 4) * 2
        _draw_stone_plinth(cv, cx, by, base_hw, 3, STONE_WARM)
        cur_y = by - 3
        for fl in range(floors):
            fw = max(5, base_hw - 2 - fl * 2)
            fh = 5 if floors == 5 else (6 if floors == 4 else (7 if fl == 0 else 6))
            roof_h = 3 if floors == 5 else 4
            # Red lacquered pillars + open golden bell chamber
            cv.shaded_rect(cx - fw, cur_y - fh, cx + fw, cur_y, WOOD_RED, dither=False, outline=INK_WARM)
            if fl == (1 if floors >= 3 else 0):
                # Giant golden temple bell visible inside open belfry!
                cv.rect(cx - fw + 2, cur_y - fh + 1, cx + fw - 2, cur_y - 1, INK_WARM)
                cv.shaded_ellip(cx, cur_y - fh // 2, 2.5, 2.5, ROOF_GOLD, dither=False)
                cv.px(cx, cur_y - fh // 2, hex_rgba("#FFFCE0"))
            else:
                _draw_window(cv, cx - 2, cur_y - fh + 1, cx + 2, cur_y - 1)
            roof_r = ROOF_JADE if (fl % 2 == 0 or tier in (2, 4, 5)) else ROOF_RED
            _draw_pagoda_roof(cv, cx, cur_y - fh + 1, fw + 3, roof_h, roof_r, ROOF_GOLD, finial=(fl == floors - 1))
            cur_y -= fh + (1 if floors == 5 else 2)


def draw_z2_diver_tavern(cv: PixelCanvas, tier: int) -> None:
    # Row 1 of z2_buildings_b_raw.jpg: Sampan + pier -> Awning boat -> Cabin boat -> 2-story lantern barge -> Golden Imperial Dragon Boat!
    cx, by = 24, 43
    # Water ripple reflection bed underneath boat hull
    cv.ellip(cx, by - 2, 18.0, 5.0, WATER_TEAL[2])
    cv.line(cx - 13, by - 1, cx + 12, by - 1, WATER_TEAL[4])

    hull_w = 11 + tier * 2
    hull_y = by - 4
    # Curved wooden riverboat hull
    hull_pts = [
        (cx - hull_w, hull_y - 5),
        (cx + hull_w, hull_y - 5),
        (cx + hull_w - 3, hull_y + 1),
        (cx - hull_w + 3, hull_y + 1),
    ]
    cv.shaded_poly(hull_pts, WOOD_RED if tier >= 4 else WOOD_DARK, dither=True, outline=INK_WARM)
    cv.line(cx - hull_w + 1, hull_y - 4, cx + hull_w - 1, hull_y - 4, ROOF_GOLD[3] if tier >= 4 else WOOD_DARK[4])

    # Wooden pier dock in front-right
    cv.shaded_rect(cx + 3, by - 5, cx + 16, by - 1, WOOD_DARK, dither=False, outline=INK_WARM)
    for px in (5, 10, 15):
        cv.line(cx + px, by - 5, cx + px, by + 1, WOOD_DARK[0])

    if tier == 1:
        # Lantern pole at bow
        cv.line(cx - 9, hull_y - 13, cx - 9, hull_y - 4, WOOD_DARK[2])
        _draw_lantern(cv, cx - 7, hull_y - 11)
    elif tier == 2:
        # Woven bamboo arched boat canopy + lantern & flag
        cv.shaded_ellip(cx, hull_y - 7, 7.5, 5.0, STONE_WARM, dither=True, outline=INK_WARM)
        _draw_lantern(cv, cx - 10, hull_y - 9)
    else:
        # 1 or 2-story glowing pleasure-boat cabin + roofs!
        floors = 1 if tier == 3 else 2
        cur_y = hull_y - 4
        for fl in range(floors):
            fw = max(7, hull_w - 5 - fl * 3)
            fh = 8 if fl == 0 else 6
            cv.shaded_rect(cx - fw, cur_y - fh, cx + fw, cur_y, WOOD_RED, dither=False, outline=INK_WARM)
            for wx in range(cx - fw + 2, cx + fw - 2, 4):
                _draw_window(cv, wx, cur_y - fh + 2, wx + 2, cur_y - 2)
            roof_r = ROOF_GOLD if tier >= 4 else STONE_WARM
            _draw_pagoda_roof(cv, cx, cur_y - fh + 1, fw + 3, 4, roof_r, ROOF_GOLD, finial=(fl == floors - 1 and tier >= 4))
            _draw_lantern(cv, cx - fw - 1, cur_y - fh + 3)
            _draw_lantern(cv, cx + fw + 1, cur_y - fh + 3)
            cur_y -= fh + 2

    # Iconic Golden Carved Dragon Head Prow on T5!
    if tier == 5:
        dx, dy = cx - hull_w - 1, hull_y - 9
        cv.shaded_poly(
            [(dx + 4, dy + 6), (dx - 3, dy + 2), (dx - 2, dy - 4), (dx + 3, dy - 3), (dx + 6, dy + 3)],
            ROOF_GOLD,
            dither=False,
            outline=INK_WARM,
        )
        cv.px(dx - 1, dy - 2, hex_rgba("#FF2E38"))
        cv.px(dx + 1, dy - 5, ROOF_GOLD[4])


def draw_z2_pearl_alchemist(cv: PixelCanvas, tier: int) -> None:
    # Row 2 of z2_buildings_b_raw.jpg: Herb rack + jade cauldron -> Roofed bronze furnace -> Octagonal blue-tile alchemy gazebo -> 2-tier gourd hall -> Grand triple-wing jade mist sanctuary!
    cx, by = 24, 43
    if tier == 1:
        # Timber herb drying rack + stone altar + bubbling jade cauldron
        cv.line(cx - 12, by - 16, cx - 12, by - 1, WOOD_DARK[1], width=2)
        cv.line(cx + 2, by - 16, cx + 2, by - 1, WOOD_DARK[1], width=2)
        cv.line(cx - 13, by - 15, cx + 3, by - 15, WOOD_DARK[3], width=2)
        for hx in (-9, -5, -1):
            cv.shaded_rect(cx + hx - 1, by - 14, cx + hx + 1, by - 8, ROOF_GREEN, dither=False)
        # Bubbling jade alchemy cauldron right
        cv.shaded_ellip(cx + 10, by - 5, 4.5, 4.0, ROOF_JADE, dither=False, outline=INK_WARM)
        cv.ellip(cx + 10, by - 8, 2.5, 1.5, GLOW_JADE)
    elif tier == 2:
        # Roofed timber shrine over giant glowing bronze alchemy furnace + hanging gourds
        _draw_stone_plinth(cv, cx, by, 12, 3, STONE_WARM)
        for px in (-9, 9):
            cv.line(cx + px, by - 17, cx + px, by - 3, WOOD_DARK[2], width=2)
        cv.shaded_ellip(cx, by - 7, 5.2, 4.5, ROOF_GOLD, dither=False, outline=INK_WARM)
        cv.ellip(cx, by - 11, 2.8, 1.5, GLOW_WARM)
        _draw_pagoda_roof(cv, cx, by - 16, 13, 6, WOOD_DARK, ROOF_GOLD)
        # Hanging golden elixir gourds
        cv.ellip(cx - 10, by - 11, 1.8, 2.4, ROOF_GOLD[3], outline=INK_WARM)
        cv.ellip(cx + 10, by - 11, 1.8, 2.4, ROOF_GOLD[3], outline=INK_WARM)
    else:
        # Octagonal Cobalt-Blue Tile Alchemy Pavilion + Front Bronze Cauldron (T3 -> T5 triple-wing!)
        hw = 11 + tier
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_WARM)
        # Side flanking wings on T5!
        if tier == 5:
            for s in (-1, 1):
                wx = cx + s * 15
                cv.shaded_rect(wx - 5, by - 14, wx + 5, by - 4, WOOD_RED, dither=False, outline=INK_WARM)
                _draw_pagoda_roof(cv, wx, by - 13, 7, 5, ROOF_BLUE, ROOF_GOLD, finial=True)

        floors = 1 if tier == 3 else 2
        cur_y = by - 4
        for fl in range(floors):
            fw = max(7, hw - 3 - fl * 3)
            fh = 9 if fl == 0 else 7
            cv.shaded_rect(cx - fw, cur_y - fh, cx + fw, cur_y, WOOD_RED, dither=False, outline=INK_WARM)
            if fl == 0:
                cv.rect(cx - 3, cur_y - 7, cx + 3, cur_y, GLOW_WARM, outline=INK_WARM)
            else:
                _draw_window(cv, cx - 3, cur_y - fh + 2, cx + 3, cur_y - 2)
            _draw_pagoda_roof(cv, cx, cur_y - fh + 1, fw + 4, 5, ROOF_BLUE, ROOF_GOLD, finial=(fl == floors - 1))
            cur_y -= fh + 3

        # Iconic glowing alchemy bronze cauldron in courtyard foreground!
        cv.shaded_ellip(cx, by - 3, 4.8, 4.0, ROOF_GOLD, dither=False, outline=INK_WARM)
        cv.ellip(cx, by - 6, 3.0, 1.6, GLOW_JADE if tier == 5 else GLOW_WARM)
        if tier == 5:
            cv.line(cx - 2, by - 9, cx + 2, by - 14, GLOW_JADE)


def draw_z2_dredger_market(cv: PixelCanvas, tier: int) -> None:
    # Row 3 of z2_buildings_b_raw.jpg: Canvas spice stall -> White Huizhou horse-head shop -> 2-story Huizhou courtyard emporium -> Dual-wing guildhouse -> Imperial merchant palace!
    cx, by = 24, 43
    if tier == 1:
        # Rustic canvas awning spice stall + clay jars
        for px in (-11, 11):
            cv.line(cx + px, by - 16, cx + px, by - 1, WOOD_DARK[1], width=2)
        cv.shaded_rect(cx - 10, by - 8, cx + 10, by - 1, WOOD_DARK, dither=False, outline=INK_WARM)
        cv.shaded_poly([(cx - 13, by - 12), (cx + 13, by - 12), (cx + 9, by - 19), (cx - 9, by - 19)], PLASTER, dither=True, outline=INK_WARM)
        # Spice jars & baskets
        for jx in (-7, -2, 4, 8):
            cv.shaded_ellip(cx + jx, by - 9, 2.0, 2.2, STONE_WARM, dither=False, outline=INK_WARM)
    else:
        # Iconic Huizhou White-Plaster Walls + Stepped Horse-Head Gables (Matouqiang) + Dark Slate Tile Roofs!
        hw = 11 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_GRAY)
        floors = 1 if tier == 2 else 2
        cur_y = by - 4
        for fl in range(floors):
            fw = hw - 1 - fl * 2
            fh = 10 if fl == 0 else 8
            # White Huizhou plaster facade
            cv.shaded_rect(cx - fw, cur_y - fh, cx + fw, cur_y, PLASTER, dither=False, outline=INK_WARM)
            # Stepped horse-head side gable walls rising above roofline!
            for s in (-1, 1):
                gx = cx + s * fw
                cv.shaded_rect(gx - 2, cur_y - fh - 4, gx + 2, cur_y, PLASTER, dither=False, outline=INK_WARM)
                cv.rect(gx - 2, cur_y - fh - 5, gx + 2, cur_y - fh - 4, ROOF_SLATE[1])
            # Red-trimmed wooden storefront & glowing lanterns
            if fl == 0:
                cv.shaded_rect(cx - fw + 3, cur_y - 7, cx + fw - 3, cur_y, WOOD_RED if tier >= 4 else WOOD_DARK, dither=False, outline=INK_WARM)
                cv.rect(cx - 3, cur_y - 6, cx + 3, cur_y, GLOW_WARM, outline=INK_WARM)
                # Colorful trade banners flanking shop
                cv.rect(cx - fw - 3, cur_y - 9, cx - fw - 1, cur_y - 2, ROOF_RED[2], outline=INK_WARM)
                cv.rect(cx + fw + 1, cur_y - 9, cx + fw + 3, cur_y - 2, ROOF_JADE[2], outline=INK_WARM)
            else:
                for wx in range(cx - fw + 4, cx + fw - 3, 5):
                    _draw_window(cv, wx, cur_y - fh + 2, wx + 3, cur_y - 2)
            # Crisp dark slate tile roof (gold ridge trim on T5!)
            _draw_pagoda_roof(cv, cx, cur_y - fh + 1, fw + 1, 5, ROOF_SLATE, ROOF_GOLD if tier >= 5 else ROOF_SLATE)
            if tier >= 4:
                _draw_lantern(cv, cx - fw + 3, cur_y - fh + 3)
                _draw_lantern(cv, cx + fw - 3, cur_y - fh + 3)
            cur_y -= fh + 3


# ==============================================================================
# ZONE 1: IRONHAVEN MEDIEVAL FANTASY BUILDINGS (Matching High-Craft Fidelity!)
# ==============================================================================


def draw_z1_forge(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Open stone smithy lean-to + glowing coals + iron anvil
        _draw_stone_plinth(cv, cx, by, 12, 3, STONE_GRAY)
        cv.shaded_rect(cx - 10, by - 13, cx + 10, by - 3, WOOD_DARK, dither=False, outline=INK_WARM)
        cv.rect(cx - 8, by - 11, cx + 8, by - 3, hex_rgba("#1A1620"))
        cv.ellip(cx - 3, by - 6, 3.5, 2.6, GLOW_LANTERN)
        cv.ellip(cx - 3, by - 6, 1.8, 1.4, GLOW_WARM)
        # Iron anvil right
        cv.shaded_rect(cx + 2, by - 7, cx + 7, by - 5, STONE_GRAY, dither=False, outline=INK_WARM)
        cv.rect(cx + 3, by - 5, cx + 6, by - 3, STONE_GRAY[1])
        _draw_gable_roof(cv, cx, by - 12, 12, 5, ROOF_SLATE, WOOD_DARK)
    else:
        hw = 11 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_GRAY)
        # Flanking forged stone turrets on T4-T5!
        if tier >= 4:
            for s in (-1, 1):
                tx = cx + s * (hw - 3)
                cv.shaded_rect(tx - 4, by - 23 - tier, tx + 4, by - 4, STONE_GRAY, dither=False, outline=INK_WARM)
                _draw_gable_roof(cv, tx, by - 22 - tier, 5, 4, ROOF_RED, ROOF_GOLD)
                _draw_window(cv, tx - 1, by - 18, tx + 1, by - 15, GLOW_LANTERN)
        # Main stone smithy hall + upper storey
        h1 = 10
        cv.shaded_rect(cx - hw + 3, by - 4 - h1, cx + hw - 3, by - 4, STONE_GRAY, dither=True, outline=INK_WARM)
        # Roaring furnace arch in center
        cv.ellip(cx, by - 8, 4.0 + tier * 0.3, 4.5, hex_rgba("#FF541A"), outline=INK_WARM)
        cv.ellip(cx, by - 7, 2.2, 2.5, GLOW_WARM)
        _draw_lantern(cv, cx - hw + 5, by - 9)
        _draw_lantern(cv, cx + hw - 5, by - 9)
        roof_r = ROOF_RED if tier >= 3 else ROOF_SLATE
        _draw_gable_roof(cv, cx, by - 4 - h1 + 1, hw, 5, roof_r, ROOF_GOLD if tier >= 4 else WOOD_DARK)
        # Upper furnace hall & tall smokestack on T3-T5!
        if tier >= 3:
            uw = hw - 5
            uy = by - 18
            cv.shaded_rect(cx - uw, uy - 7, cx + uw, uy, STONE_GRAY, dither=False, outline=INK_WARM)
            _draw_window(cv, cx - 3, uy - 5, cx + 3, uy - 2, GLOW_LANTERN)
            _draw_gable_roof(cv, cx, uy - 6, uw + 2, 5, ROOF_RED, ROOF_GOLD)
        # Tall glowing chimney
        ch_x = cx + hw - 6 if tier < 4 else cx
        ch_top = by - 22 - tier * 3
        cv.shaded_rect(ch_x - 3, ch_top, ch_x + 3, ch_top + 7, STONE_GRAY, dither=False, outline=INK_WARM)
        cv.rect(ch_x - 4, ch_top - 1, ch_x + 4, ch_top + 1, ROOF_GOLD[3] if tier >= 5 else STONE_GRAY[4], outline=INK_WARM)
        cv.ellip(ch_x, ch_top - 2, 2.2, 1.4, GLOW_LANTERN)


def draw_z1_bakery(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Cozy Clay Bread Oven + wooden bread shelf
        _draw_stone_plinth(cv, cx, by, 11, 3, STONE_WARM)
        cv.shaded_ellip(cx - 2, by - 9, 7.5, 6.5, ROOF_RED, dither=True, outline=INK_WARM)
        cv.ellip(cx - 2, by - 7, 3.2, 3.0, GLOW_LANTERN, outline=INK_WARM)
        cv.ellip(cx - 2, by - 6, 1.6, 1.5, GLOW_WARM)
        cv.shaded_rect(cx + 5, by - 9, cx + 11, by - 3, WOOD_DARK, dither=False, outline=INK_WARM)
        cv.shaded_ellip(cx + 8, by - 10, 2.8, 1.5, ROOF_GOLD, dither=False, outline=INK_WARM)
    else:
        hw = 10 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_WARM)
        # Ground Tudor timber-and-plaster shopfront
        cv.shaded_rect(cx - hw + 2, by - 14, cx + hw - 2, by - 4, PLASTER, dither=False, outline=INK_WARM)
        for bx in (-hw + 5, hw - 5):
            cv.line(cx + bx, by - 14, cx + bx, by - 4, WOOD_DARK[1])
        cv.shaded_rect(cx - 3, by - 10, cx + 3, by - 4, WOOD_DARK, dither=False, outline=INK_WARM)
        _draw_window(cv, cx - hw + 4, by - 11, cx - 5, by - 7)
        _draw_window(cv, cx + 5, by - 11, cx + hw - 4, by - 7)
        # Striped orange-cream bakery awning on T3-T5
        if tier >= 3:
            for i, sx in enumerate(range(cx - hw + 2, cx + hw - 2, 3)):
                cv.rect(sx, by - 14, min(sx + 2, cx + hw - 2), by - 12, ROOF_RED[2] if i % 2 == 0 else PLASTER[4])
        _draw_gable_roof(cv, cx, by - 13, hw + 2, 6, ROOF_RED, WOOD_DARK)
        # Second story / Royal Patisserie turret on T3-T5!
        if tier >= 3:
            uw = hw - 5
            uy = by - 18
            cv.shaded_rect(cx - uw, uy - 7, cx + uw, uy, PLASTER, dither=False, outline=INK_WARM)
            _draw_window(cv, cx - uw + 3, uy - 5, cx - 2, uy - 2)
            _draw_window(cv, cx + 2, uy - 5, cx + uw - 3, uy - 2)
            _draw_gable_roof(cv, cx, uy - 6, uw + 2, 5, ROOF_RED if tier < 5 else ROOF_GOLD, ROOF_GOLD)
        # Iconic golden bread/croissant crest + windmill sails on T3-T4
        crest_y = by - (28 if tier >= 3 else 20)
        cv.shaded_ellip(cx, crest_y, 4.2, 2.4, ROOF_GOLD, dither=False, outline=INK_WARM)
        if tier in (3, 4):
            wx, wy = cx + hw - 2, by - 22
            cv.line(wx - 4, wy - 4, wx + 4, wy + 4, WOOD_DARK[3], width=2)
            cv.line(wx + 4, wy - 4, wx - 4, wy + 4, WOOD_DARK[3], width=2)
            cv.px(wx, wy, ROOF_GOLD[4])


def draw_z1_church(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Garden Stone Shrine with golden sun emblem
        _draw_stone_plinth(cv, cx, by, 9, 3, STONE_WARM)
        cv.shaded_rect(cx - 7, by - 14, cx + 7, by - 3, PLASTER, dither=False, outline=INK_WARM)
        cv.ellip(cx, by - 9, 3.0, 3.0, ROOF_BLUE[3], outline=ROOF_GOLD[3])
        cv.px(cx, by - 9, GLOW_WARM)
        _draw_gable_roof(cv, cx, by - 13, 9, 5, ROOF_BLUE, ROOF_GOLD)
    else:
        hw = 9 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_WARM)
        # Flanking side belfry spires on T4-T5!
        if tier >= 4:
            for s in (-1, 1):
                tx = cx + s * (hw - 3)
                cv.shaded_rect(tx - 3, by - 22, tx + 3, by - 4, PLASTER, dither=False, outline=INK_WARM)
                cv.rect(tx - 1, by - 18, tx + 1, by - 14, ROOF_BLUE[3])
                cv.shaded_poly([(tx - 4, by - 22), (tx + 4, by - 22), (tx, by - 29)], ROOF_BLUE if tier == 4 else ROOF_GOLD, dither=False, outline=INK_WARM)
        # Main Cathedral Nave
        cv.shaded_rect(cx - hw + 3, by - 15, cx + hw - 3, by - 4, PLASTER, dither=True, outline=INK_WARM)
        cv.ellip(cx, by - 8, 3.0, 3.8, WOOD_DARK[1], outline=INK_WARM)
        cv.rect(cx - 3, by - 8, cx + 3, by - 4, WOOD_DARK[1])
        # Glowing cobalt & gold rose window
        cv.ellip(cx, by - 12, 3.0, 3.0, ROOF_BLUE[3], outline=ROOF_GOLD[3])
        cv.px(cx, by - 12, GLOW_WARM)
        _draw_gable_roof(cv, cx, by - 14, hw + 1, 5, ROOF_BLUE, ROOF_GOLD)
        # Central Bell Tower + Golden Spire (strictly bounded inside y >= 4!)
        tw = 4 + min(tier, 3)
        th = 6 + min(tier, 4) * 2
        ty = by - 18
        cv.shaded_rect(cx - tw, ty - th, cx + tw, ty, PLASTER, dither=False, outline=INK_WARM)
        cv.rect(cx - 1, ty - th + 2, cx + 1, ty - 2, GLOW_WARM)
        spire_top = max(5, ty - th - 7)
        cv.shaded_poly([(cx - tw - 1, ty - th), (cx + tw + 1, ty - th), (cx, spire_top)], ROOF_GOLD if tier >= 4 else ROOF_BLUE, dither=False, outline=INK_WARM)
        cv.line(cx, max(2, spire_top - 3), cx, spire_top, ROOF_GOLD[4])
        cv.line(cx - 2, max(3, spire_top - 2), cx + 2, max(3, spire_top - 2), ROOF_GOLD[4])


def draw_z1_tavern(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Adventurer's Campfire Tent + warm crackling fire!
        cv.shaded_poly([(cx - 12, by - 2), (cx + 4, by - 2), (cx - 4, by - 15)], ROOF_GREEN, dither=True, outline=INK_WARM)
        cv.poly([(cx - 6, by - 2), (cx - 1, by - 2), (cx - 4, by - 8)], INK_WARM)
        # Crackling campfire right
        cv.shaded_rect(cx + 5, by - 4, cx + 12, by - 2, WOOD_DARK, dither=False)
        cv.ellip(cx + 8, by - 6, 3.2, 3.6, GLOW_LANTERN)
        cv.ellip(cx + 8, by - 6, 1.6, 2.0, GLOW_WARM)
    else:
        hw = 10 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_WARM)
        # First-floor cozy timber taproom
        cv.shaded_rect(cx - hw + 2, by - 14, cx + hw - 2, by - 4, WOOD_DARK, dither=True, outline=INK_WARM)
        cv.shaded_rect(cx - 3, by - 10, cx + 3, by - 4, WOOD_RED, dither=False, outline=INK_WARM)
        _draw_window(cv, cx - hw + 4, by - 11, cx - 5, by - 7)
        _draw_window(cv, cx + 5, by - 11, cx + hw - 4, by - 7)
        _draw_lantern(cv, cx - hw + 2, by - 11)
        _draw_lantern(cv, cx + hw - 2, by - 11)
        _draw_gable_roof(cv, cx, by - 13, hw + 2, 6, ROOF_GREEN, WOOD_DARK)
        # Second-floor Tudor timber inn loft on T3-T5!
        if tier >= 3:
            uw = hw - 4
            uy = by - 18
            cv.shaded_rect(cx - uw, uy - 8, cx + uw, uy, PLASTER, dither=False, outline=INK_WARM)
            cv.line(cx - uw, uy - 4, cx + uw, uy - 4, WOOD_DARK[1])
            _draw_window(cv, cx - uw + 3, uy - 6, cx - 2, uy - 2)
            _draw_window(cv, cx + 2, uy - 6, cx + uw - 3, uy - 2)
            _draw_gable_roof(cv, cx, uy - 7, uw + 3, 6, ROOF_GREEN, ROOF_GOLD if tier >= 5 else WOOD_DARK)
        # Iconic foaming golden ale mug crest!
        my = by - (30 if tier >= 3 else 20)
        cv.shaded_rect(cx - 3, my - 3, cx + 3, my + 2, ROOF_GOLD, dither=False, outline=INK_WARM)
        cv.rect(cx - 3, my - 4, cx + 3, my - 2, hex_rgba("#FFFDF5"))


def draw_z1_apothecary(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Wooden Alchemist Potion Cart with glowing colorful flasks!
        cv.shaded_rect(cx - 11, by - 10, cx + 11, by - 4, WOOD_DARK, dither=False, outline=INK_WARM)
        cv.ellip(cx - 6, by - 3, 3.0, 3.0, WOOD_DARK[1], outline=INK_WARM)
        cv.ellip(cx + 6, by - 3, 3.0, 3.0, WOOD_DARK[1], outline=INK_WARM)
        # Glowing cyan, magenta & emerald flasks on cart
        cv.ellip(cx - 6, by - 12, 2.5, 2.8, GLOW_JADE, outline=INK_WARM)
        cv.ellip(cx, by - 13, 2.8, 3.2, hex_rgba("#D86CFF"), outline=INK_WARM)
        cv.ellip(cx + 6, by - 12, 2.5, 2.8, hex_rgba("#62FF96"), outline=INK_WARM)
    else:
        hw = 9 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_GRAY)
        # Side enchanted turrets on T4-T5!
        if tier >= 4:
            for s in (-1, 1):
                tx = cx + s * (hw - 3)
                cv.shaded_rect(tx - 3, by - 21, tx + 3, by - 4, STONE_GRAY, dither=False, outline=INK_WARM)
                cv.shaded_poly([(tx - 4, by - 21), (tx + 4, by - 21), (tx, by - 28)], ROOF_VIOLET, dither=False, outline=INK_WARM)
                _draw_lantern(cv, tx, by - 14, GLOW_JADE)
        # Main stone apothecary tower
        cv.shaded_rect(cx - hw + 3, by - 15, cx + hw - 3, by - 4, STONE_GRAY, dither=True, outline=INK_WARM)
        cv.shaded_rect(cx - 2, by - 10, cx + 2, by - 4, WOOD_DARK, dither=False, outline=INK_WARM)
        _draw_window(cv, cx - hw + 5, by - 12, cx - 4, by - 8, GLOW_JADE)
        _draw_window(cv, cx + 4, by - 12, cx + hw - 5, by - 8, hex_rgba("#D88CFF"))
        # Upper observatory chamber on T3-T5
        roof_base = by - 14
        if tier >= 3:
            uw = hw - 5
            cv.shaded_rect(cx - uw, by - 22, cx + uw, by - 14, STONE_GRAY, dither=False, outline=INK_WARM)
            _draw_window(cv, cx - 2, by - 20, cx + 2, by - 16, GLOW_JADE)
            roof_base = by - 21
        # Steep pointed wizard spire (strictly bounded inside y >= 6!)
        apex_y = max(7, roof_base - 10 - tier)
        cv.shaded_poly(
            [(cx - hw + 1, roof_base), (cx + hw - 1, roof_base), (cx, apex_y)],
            ROOF_VIOLET,
            dither=True,
            outline=INK_WARM,
        )
        # Glowing cyan alchemy crystal orb at apex
        cv.shaded_ellip(cx, max(4, apex_y - 2), 2.8, 2.8, ROOF_JADE, dither=False, outline=INK_WARM)
        cv.px(cx - 1, max(3, apex_y - 3), hex_rgba("#FFFFFF"))


def draw_z1_market(cv: PixelCanvas, tier: int) -> None:
    cx, by = 24, 43
    if tier == 1:
        # Striped Merchant Canopy Stall + Spice Crates
        for px in (-10, 10):
            cv.line(cx + px, by - 15, cx + px, by - 1, WOOD_DARK[1], width=2)
        cv.shaded_rect(cx - 10, by - 8, cx + 10, by - 2, WOOD_DARK, dither=False, outline=INK_WARM)
        for i, sx in enumerate(range(cx - 12, cx + 11, 3)):
            cv.rect(sx, by - 16, min(sx + 2, cx + 12), by - 12, ROOF_RED[2] if i % 2 == 0 else ROOF_GOLD[3])
        cv.line(cx - 12, by - 16, cx + 12, by - 16, INK_WARM)
        cv.shaded_ellip(cx, by - 19, 3.0, 3.0, ROOF_GOLD, dither=False, outline=INK_WARM)
    else:
        hw = 10 + tier * 2
        _draw_stone_plinth(cv, cx, by, hw, 4, STONE_WARM)
        # Ground arcade + bright red-gold striped market awning
        cv.shaded_rect(cx - hw + 2, by - 14, cx + hw - 2, by - 4, PLASTER, dither=False, outline=INK_WARM)
        for i, sx in enumerate(range(cx - hw + 1, cx + hw - 1, 3)):
            cv.rect(sx, by - 13, min(sx + 2, cx + hw - 1), by - 10, ROOF_RED[2] if i % 2 == 0 else ROOF_GOLD[3])
        cv.line(cx - hw + 1, by - 13, cx + hw - 1, by - 13, INK_WARM)
        cv.line(cx - hw + 1, by - 9, cx + hw - 1, by - 9, INK_WARM)
        # Goods stalls underneath
        cv.shaded_rect(cx - hw + 4, by - 8, cx - 3, by - 4, WOOD_DARK, dither=False, outline=INK_WARM)
        cv.shaded_rect(cx + 3, by - 8, cx + hw - 4, by - 4, ROOF_GOLD, dither=False, outline=INK_WARM)
        _draw_gable_roof(cv, cx, by - 13, hw + 2, 5, ROOF_GOLD if tier >= 4 else ROOF_RED, WOOD_DARK)
        # Upper Guildhouse Gallery on T3-T5!
        if tier >= 3:
            uw = hw - 4
            uy = by - 18
            cv.shaded_rect(cx - uw, uy - 8, cx + uw, uy, PLASTER, dither=False, outline=INK_WARM)
            for wx in range(cx - uw + 3, cx + uw - 2, 5):
                _draw_window(cv, wx, uy - 6, wx + 2, uy - 2)
            _draw_gable_roof(cv, cx, uy - 7, uw + 2, 5, ROOF_GOLD if tier >= 4 else ROOF_RED, ROOF_GOLD)
        # Hanging crimson trade banners + golden guild coin crest!
        cv.rect(cx - hw - 2, by - 12, cx - hw, by - 5, ROOF_RED[2], outline=INK_WARM)
        cv.rect(cx + hw, by - 12, cx + hw + 2, by - 5, ROOF_GOLD[2], outline=INK_WARM)
        cy_crest = by - (30 if tier >= 3 else 20)
        cv.shaded_ellip(cx, cy_crest, 3.5, 3.5, ROOF_GOLD, dither=False, outline=INK_WARM)
        cv.px(cx - 1, cy_crest - 1, hex_rgba("#FFFFFF"))


def generate_all_buildings() -> None:
    Z1_BLDG_DIR.mkdir(parents=True, exist_ok=True)
    Z2_BLDG_DIR.mkdir(parents=True, exist_ok=True)

    z1_map = [
        ("forge", draw_z1_forge),
        ("bakery", draw_z1_bakery),
        ("church", draw_z1_church),
        ("tavern", draw_z1_tavern),
        ("apothecary", draw_z1_apothecary),
        ("market", draw_z1_market),
    ]
    z2_map = [
        ("reef_mason", draw_z2_reef_mason),
        ("kelp_bakery", draw_z2_kelp_bakery),
        ("tide_shrine", draw_z2_tide_shrine),
        ("diver_tavern", draw_z2_diver_tavern),
        ("pearl_alchemist", draw_z2_pearl_alchemist),
        ("dredger_market", draw_z2_dredger_market),
    ]

    z1_previews: List[Tuple[str, Image.Image]] = []
    for bid, fn in z1_map:
        for tier in range(1, 6):
            cv = PixelCanvas(48, 48)
            fn(cv, tier)
            cv.outline(INK_WARM)
            cv.add_contact_shadow(24, 44, 15.0 + tier * 1.4, 3.5, 95)
            up = cv.scale_nearest(2)
            up.save(Z1_BLDG_DIR / f"{bid}_t{tier}.png")
            z1_previews.append((f"{bid} T{tier}", up))

    z2_previews: List[Tuple[str, Image.Image]] = []
    for bid, fn in z2_map:
        for tier in range(1, 6):
            cv = PixelCanvas(48, 48)
            fn(cv, tier)
            cv.outline(INK_WARM)
            cv.add_contact_shadow(24, 44, 15.0 + tier * 1.4, 3.5, 95)
            up = cv.scale_nearest(2)
            up.save(Z2_BLDG_DIR / f"{bid}_t{tier}.png")
            z2_previews.append((f"{bid} T{tier}", up))

    out_dir = Path(os.environ.get("PREVIEW_OUT_DIR", str(ROOT / "tools" / "art_gen" / "previews")))
    out_dir.mkdir(parents=True, exist_ok=True)
    make_contact_sheet(z1_previews, cols=5, pad=8, scale=1).save(out_dir / "buildings_z1_6x5.png")
    make_contact_sheet(z2_previews, cols=5, pad=8, scale=1).save(out_dir / "buildings_z2_6x5.png")
    print("Generated all 60 Zone 1 + Zone 2 buildings (96x96) and previews.")


if __name__ == "__main__":
    generate_all_buildings()
