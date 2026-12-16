"""
Generate ALL 34 environment tiles/props + animated Soul-Knight-style chibi villager sheets
for BOTH Zone 1 (Ironhaven) and Zone 2 (Yunshui Cloister) using Python Pillow.
Zone 2 faithfully follows art_production_kit/zone_2/raw_masters/z2_town_shanshui_raw.jpg.
Zone 1 matches the exact same hand-inked architectural pixel-art fidelity.
"""
from __future__ import annotations

import math
import os
import random
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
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


def _make_grass_variants(zone: str) -> List[Image.Image]:
    """6 seamless 32x32 ground tiles sharing identical border pixels (zero tiling seams!)."""
    if zone == "zone_2":
        base = hex_rgba("#76AB6B")
        shade = hex_rgba("#64965C")
        hi = hex_rgba("#90C480")
        flower_cols = [hex_rgba("#FFB5C8"), hex_rgba("#FFE5EC"), hex_rgba("#FFF2A6")]
        pebble = hex_rgba("#A8A69B")
    else:
        base = hex_rgba("#5B9449")
        shade = hex_rgba("#4B7F3C")
        hi = hex_rgba("#77B05E")
        flower_cols = [hex_rgba("#FFF9E0"), hex_rgba("#FFD64F"), hex_rgba("#99DBFF")]
        pebble = hex_rgba("#8A8982")

    out: List[Image.Image] = []
    for v in range(6):
        cv = PixelCanvas(32, 32, base)
        rng = random.Random(1000 + v * 37 + (200 if zone == "zone_2" else 0))
        # Subtle interior grass blades & dappled shade strictly inside 2..29
        for _ in range(18):
            x = rng.randint(2, 29)
            y = rng.randint(2, 29)
            c = shade if rng.random() < 0.55 else hi
            cv.px(x, y, c)
            if rng.random() < 0.5:
                cv.px(x + 1, y, c)
        if v in (1, 2):
            # Neat clover/grass tufts
            for _ in range(4):
                tx = rng.randint(4, 27)
                ty = rng.randint(4, 27)
                cv.px(tx, ty, shade)
                cv.px(tx - 1, ty - 1, hi)
                cv.px(tx + 1, ty - 1, hi)
                cv.px(tx, ty - 1, shade)
        elif v in (3, 4):
            # Delicate wildflowers / fallen cherry blossom petals
            for _ in range(3):
                fx = rng.randint(5, 26)
                fy = rng.randint(5, 26)
                fc = flower_cols[(v + fx) % len(flower_cols)]
                cv.px(fx, fy + 1, shade)
                cv.px(fx, fy, fc)
                cv.px(fx + 1, fy, fc)
                if rng.random() < 0.5:
                    cv.px(fx, fy - 1, fc)
        elif v == 5:
            # Tiny garden pebbles & moss tufts
            for _ in range(3):
                px = rng.randint(5, 26)
                py = rng.randint(5, 26)
                cv.rect(px, py, px + 1, py + 1, pebble)
                cv.px(px, py, hex_rgba("#D6D4C9"))
        out.append(cv.img)
    return out


def _make_forest_variants(zone: str) -> List[Image.Image]:
    if zone == "zone_2":
        base = hex_rgba("#517E56")
        dark = hex_rgba("#3E6645")
        hi = hex_rgba("#6A996A")
    else:
        base = hex_rgba("#3F6B3A")
        dark = hex_rgba("#2F542D")
        hi = hex_rgba("#55874B")
    out: List[Image.Image] = []
    for v in range(3):
        cv = PixelCanvas(32, 32, base)
        rng = random.Random(2000 + v * 53 + (200 if zone == "zone_2" else 0))
        for _ in range(22):
            x = rng.randint(2, 29)
            y = rng.randint(2, 29)
            cv.px(x, y, dark if rng.random() < 0.6 else hi)
            if rng.random() < 0.4:
                cv.px(x + 1, y, dark)
        out.append(cv.img)
    return out


def _make_water_frames(zone: str) -> List[Image.Image]:
    """3-frame organic animated lotus pond / valley stream water (32x32)."""
    if zone == "zone_2":
        # Luminous Jiangnan jade-turquoise canal water from z2_town_shanshui_raw.jpg!
        deep = hex_rgba("#439E9B")
        mid = hex_rgba("#59B8B2")
        shim = hex_rgba("#99E6DC")
        foam = hex_rgba("#D8FAF4")
        lily = hex_rgba("#4C9956")
        lily_hi = hex_rgba("#76C472")
    else:
        deep = hex_rgba("#2D7DB3")
        mid = hex_rgba("#449BD1")
        shim = hex_rgba("#8CD4F5")
        foam = hex_rgba("#D9F4FF")
        lily = hex_rgba("#3E8A4E")
        lily_hi = hex_rgba("#67B86D")

    frames: List[Image.Image] = []
    for f in range(3):
        cv = PixelCanvas(32, 32, mid)
        # Gentle horizontal organic wave bands
        for y in range(32):
            for x in range(32):
                w = math.sin((x + f * 10.6) * 0.38 + math.sin(y * 0.45) * 1.4) + math.cos((y - f * 5.3) * 0.35)
                if w < -0.55:
                    cv.px(x, y, deep)
                elif w > 1.38:
                    cv.px(x, y, shim)
        # Crisp dancing sparkle dashes
        for sx, sy in [(6 + f * 3, 7), (19 - f * 2, 16), (10 + f * 2, 25)]:
            rx = sx % 28 + 2
            cv.line(rx, sy, rx + 3, sy, foam)
            cv.px(rx + 1, sy, hex_rgba("#FFFFFF"))
        # Subtle floating lilypad in Zone 2!
        if zone == "zone_2":
            lx = 22
            ly = 22 + (1 if f == 1 else 0)
            cv.ellip(lx, ly, 3.2, 2.5, lily, outline=deep)
            cv.px(lx - 1, ly - 1, lily_hi)
            cv.px(lx + 2, ly, mid)  # lilypad notch
        frames.append(cv.img)
    return frames


def _make_flagstone_road_sheet(zone: str) -> Image.Image:
    """
    128x128 4-bit autotiled hand-inked flagstone road sheet (4x4 of 32x32, N=1,E=2,S=4,W=8).
    Clean large carved flagstones (zero noisy tiny bricks, zero grass corner pinholes!).
    """
    if zone == "zone_2":
        # Pale warm cream-ivory Jiangnan garden flagstones matching z2_town_shanshui_raw.jpg!
        slab_a = hex_rgba("#DED7C5")
        slab_b = hex_rgba("#D2CAB6")
        slab_hi = hex_rgba("#EFEAE0")
        mortar = hex_rgba("#9E9889")
        curb = hex_rgba("#B5AE9E")
        curb_ink = hex_rgba("#4A463E")
    else:
        # Warm medieval limestone-sandstone courtyard flagstones
        slab_a = hex_rgba("#B8AF9E")
        slab_b = hex_rgba("#ABA18F")
        slab_hi = hex_rgba("#D4CCB8")
        mortar = hex_rgba("#756E61")
        curb = hex_rgba("#8F8778")
        curb_ink = hex_rgba("#3B3530")

    sheet = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for mask in range(16):
        n = bool(mask & 1)
        e = bool(mask & 2)
        s = bool(mask & 4)
        w = bool(mask & 8)

        cv = PixelCanvas(32, 32)
        # Road footprint mask (margin 3px on grass-facing sides, full 0..31 on connected sides,
        # and SOLID corner quadrants whenever adjacent orthogonal bits are set!)
        x0 = 0 if w else 3
        x1 = 31 if e else 28
        y0 = 0 if n else 3
        y1 = 31 if s else 28

        # Fill base road area + directional arms
        road_mask = np.zeros((32, 32), dtype=bool)
        road_mask[3:29, 3:29] = True
        if n:
            road_mask[0:4, 3:29] = True
        if s:
            road_mask[28:32, 3:29] = True
        if w:
            road_mask[3:29, 0:4] = True
        if e:
            road_mask[3:29, 28:32] = True
        # Solidly fill connected corner quadrants so 2-subtile avenues have ZERO grass pinholes!
        if n and w:
            road_mask[0:4, 0:4] = True
        if n and e:
            road_mask[0:4, 28:32] = True
        if s and w:
            road_mask[28:32, 0:4] = True
        if s and e:
            road_mask[28:32, 28:32] = True

        # Paint large clean staggered flagstones (16x8 slabs!)
        for y in range(32):
            row_idx = y // 8
            y_in = y % 8
            off = 8 if (row_idx % 2 == 1) else 0
            for x in range(32):
                if not road_mask[y, x]:
                    continue
                col_idx = (x + off) // 16
                x_in = (x + off) % 16
                if y_in == 0 or x_in == 0:
                    c = mortar
                elif y_in == 1 or x_in == 1:
                    c = slab_hi
                else:
                    c = slab_a if ((row_idx + col_idx) % 2 == 0) else slab_b
                cv.px(x, y, c)

        # Crisp 1px curb stone + dark ink edge ONLY along grass-facing borders
        padded = np.pad(road_mask, 1, mode="constant", constant_values=True)
        # Actually treat tile edges as connected if bit set, else grass
        for y in range(32):
            for x in range(32):
                if not road_mask[y, x]:
                    continue
                adj_grass = False
                for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < 32 and 0 <= ny < 32:
                        if not road_mask[ny, nx]:
                            adj_grass = True
                if adj_grass:
                    cv.px(x, y, curb_ink)
                else:
                    # Second ring inside curb gets lighter rim highlight
                    near_edge = False
                    for dx, dy in [(-2, 0), (2, 0), (0, -2), (0, 2)]:
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < 32 and 0 <= ny < 32 and not road_mask[ny, nx]:
                            near_edge = True
                    if near_edge:
                        cv.px(x, y, curb)

        sheet.alpha_composite(cv.img, ((mask % 4) * 32, (mask // 4) * 32))
    return sheet


def _make_yard_pad(zone: str) -> Image.Image:
    """64x64 squared chamfered flagstone courtyard foundation pad matching the road."""
    cv = PixelCanvas(64, 64)
    if zone == "zone_2":
        slab_a = hex_rgba("#DDD5C3")
        slab_b = hex_rgba("#D1C9B4")
        slab_hi = hex_rgba("#EFEAE0")
        mortar = hex_rgba("#9C9688")
        curb_ink = hex_rgba("#4A463E")
    else:
        slab_a = hex_rgba("#B6AD9C")
        slab_b = hex_rgba("#A89E8D")
        slab_hi = hex_rgba("#D1C9B5")
        mortar = hex_rgba("#736C5F")
        curb_ink = hex_rgba("#3B3530")

    x0, y0, x1, y1 = 5, 22, 58, 60
    for y in range(y0, y1 + 1):
        row = y // 8
        yin = y % 8
        off = 8 if row % 2 else 0
        for x in range(x0, x1 + 1):
            # Subtle 2px chamfered corners
            if (x - x0) + (y - y0) < 2 or (x1 - x) + (y - y0) < 2 or (x - x0) + (y1 - y) < 2 or (x1 - x) + (y1 - y) < 2:
                continue
            on_edge = (
                x == x0 or x == x1 or y == y0 or y == y1
                or (x - x0) + (y - y0) == 2 or (x1 - x) + (y - y0) == 2
                or (x - x0) + (y1 - y) == 2 or (x1 - x) + (y1 - y) == 2
            )
            if on_edge:
                cv.px(x, y, curb_ink)
            elif yin == 0 or ((x + off) % 16) == 0:
                cv.px(x, y, mortar)
            elif yin == 1:
                cv.px(x, y, slab_hi)
            else:
                cv.px(x, y, slab_a if ((row + (x + off) // 16) % 2 == 0) else slab_b)
    # Soft contact shadow under building footprint
    cv.ellip(32, 46, 22, 10, (20, 18, 24, 52))
    return cv.img


def _make_plaza(zone: str) -> Image.Image:
    """128x128 ornate stone central courtyard plaza (Sun-Compass Z1 / Bagua Jade Terrace Z2)."""
    cv = PixelCanvas(128, 128)
    cx, cy = 64, 64
    if zone == "zone_2":
        stone = make_ramp("#7A766B", "#A6A092", "#D4CEBC", "#E8E3D5", "#FAF6EC")
        inlay = make_ramp("#2A6B66", "#3E948B", "#5AC4B8", "#9AE6DC", "#E0FCF8")
        trim = hex_rgba("#524E45")
    else:
        stone = make_ramp("#5E584D", "#857D6E", "#B3AA98", "#D4CCB8", "#EFEAE0")
        inlay = make_ramp("#82591C", "#B8822A", "#E6B245", "#FFE078", "#FFF7C4")
        trim = hex_rgba("#3D3730")

    # Outer octagonal stone terrace + radial flagstone joints
    cv.shaded_ellip(cx, cy, 60, 60, stone, dither=False, outline=trim)
    cv.ellip(cx, cy, 56, 56, stone[2], outline=stone[0])
    # Radial carved flagstone seams
    for i in range(16):
        a = i * (math.pi / 8.0)
        cv.line(cx + math.cos(a) * 20, cy + math.sin(a) * 20, cx + math.cos(a) * 56, cy + math.sin(a) * 56, stone[0])
    # Concentric ornamental rings
    cv.ellip(cx, cy, 42, 42, stone[3], outline=stone[0])
    cv.ellip(cx, cy, 38, 38, inlay[2], outline=trim)
    cv.ellip(cx, cy, 32, 32, stone[2], outline=trim)
    # Cardinal compass / Bagua medallions
    for i in range(8):
        a = i * (math.pi / 4.0)
        mx = int(round(cx + math.cos(a) * 35))
        my = int(round(cy + math.sin(a) * 35))
        cv.rect(mx - 2, my - 2, mx + 2, my + 2, inlay[3], outline=trim)
    cv.ellip(cx, cy, 18, 18, stone[3], outline=stone[0])
    return cv.img


def _make_fountain(zone: str) -> List[Image.Image]:
    """2-frame animated 64x64 central fountain (Z1 Marble Sun Fountain / Z2 Jade Lotus Pavilion Basin)."""
    stone = make_ramp("#66625A", "#8F8A7E", "#BEB8AA", "#E0DBD0", "#FAF7F0")
    water = make_ramp("#1E6E78", "#349CA6", "#58CCC8", "#9EF0EB", "#EAFFFD") if zone == "zone_2" else make_ramp("#1B588C", "#2E83C4", "#54B2ED", "#9EE0FF", "#E8F9FF")
    gold = make_ramp("#734814", "#B37522", "#E6AB38", "#FFDA66", "#FFF7C2")
    roof_j = make_ramp("#17423E", "#256B64", "#3B9E92", "#6BD1C2", "#B5F5EA")
    out: List[Image.Image] = []
    for f in range(2):
        cv = PixelCanvas(32, 32)
        cx, cy = 16, 20
        # Carved octagonal stone basin
        cv.shaded_ellip(cx, cy + 2, 13.5, 8.0, stone, dither=False, outline=INK_WARM)
        cv.shaded_ellip(cx, cy, 11.2, 6.2, water, dither=False, outline=stone[0])
        # Animated shimmering water rings
        cv.ellip(cx, cy, 7.5 + f * 1.4, 3.8 + f * 0.7, water[2], outline=water[4])
        if zone == "zone_2":
            # Ornate Jade Lotus Spirit Spire + pink lotus petals floating!
            cv.shaded_rect(cx - 3, cy - 10, cx + 3, cy + 1, stone, dither=False, outline=INK_WARM)
            cv.shaded_ellip(cx, cy - 8, 5.5, 3.2, roof_j, dither=False, outline=INK_WARM)
            cv.ellip(cx - 7, cy + 1, 2.2, 1.4, hex_rgba("#FF9BB5"))
            cv.ellip(cx + 7, cy + 1, 2.2, 1.4, hex_rgba("#FF9BB5"))
            # Twin sparkling aqua water jets!
            jh = 3 if f == 0 else 5
            cv.line(cx, cy - 11, cx, cy - 11 - jh, water[4])
            cv.px(cx - 2, cy - 11 - jh + 1, hex_rgba("#FFFFFF"))
            cv.px(cx + 2, cy - 11 - jh + 1, hex_rgba("#FFFFFF"))
        else:
            # Medieval two-tier marble fountain with golden finial
            cv.shaded_rect(cx - 3, cy - 9, cx + 3, cy + 1, stone, dither=False, outline=INK_WARM)
            cv.shaded_ellip(cx, cy - 7, 6.0, 3.0, stone, dither=False, outline=INK_WARM)
            cv.ellip(cx, cy - 7, 4.4, 2.0, water[3])
            cv.px(cx, cy - 11, gold[3])
            # Sparkling cascading water arcs
            jh = 3 if f == 0 else 4
            cv.line(cx, cy - 11, cx - 3, cy - 9 - jh, water[4])
            cv.line(cx, cy - 11, cx + 3, cy - 9 - jh, water[4])
            cv.px(cx, cy - 12 - jh, hex_rgba("#FFFFFF"))
        cv.outline(INK_WARM)
        out.append(cv.scale_nearest(2))
    return out


def _make_bridges(zone: str) -> Tuple[Image.Image, Image.Image]:
    """64x64 Arched Stone Bridges (NS & EW) with carved stone railings matching z2_town_shanshui_raw.jpg!"""
    stone = make_ramp("#69655C", "#948F84", "#C7C2B4", "#E6E1D5", "#FAF7F0") if zone == "zone_2" else make_ramp("#524B42", "#7D7366", "#ABA08F", "#D1C8B6", "#EDE7DA")
    rail = stone[3]
    rail_hi = stone[4]

    # NS Bridge (vertical crossing over horizontal canal)
    ns = PixelCanvas(64, 64)
    ns.shaded_rect(6, 2, 57, 61, stone, vertical=True, dither=False, outline=INK_WARM)
    # Stepped arch treads across bridge deck
    for y in range(6, 58, 5):
        ns.line(12, y, 51, y, stone[0])
        ns.line(12, y + 1, 51, y + 1, stone[4])
    # Sculpted stone balustrade railings left & right with carved posts!
    for rx in (6, 52):
        ns.shaded_rect(rx, 2, rx + 5, 61, stone, vertical=False, dither=False, outline=INK_WARM)
        for py in (4, 20, 38, 54):
            ns.rect(rx - 1, py, rx + 6, py + 5, rail, outline=INK_WARM)
            ns.px(rx + 1, py + 1, rail_hi)

    # EW Bridge (horizontal crossing over vertical canal)
    ew = PixelCanvas(64, 64)
    ew.shaded_rect(2, 6, 61, 57, stone, vertical=False, dither=False, outline=INK_WARM)
    for x in range(6, 58, 5):
        ew.line(x, 12, x, 51, stone[0])
        ew.line(x + 1, 12, x + 1, 51, stone[4])
    for ry in (6, 52):
        ew.shaded_rect(2, ry, 61, ry + 5, stone, vertical=True, dither=False, outline=INK_WARM)
        for px in (4, 20, 38, 54):
            ew.rect(px, ry - 1, px + 5, ry + 6, rail, outline=INK_WARM)
            ew.px(px + 1, ry + 1, rail_hi)
    return ns.img, ew.img


def _make_trees(zone: str) -> Dict[str, Image.Image]:
    """Lush hand-inked 64x72 Y-sorted trees (Weeping Willow, Cherry Blossom, Shanshui Pine / Oak)."""
    trunk = make_ramp("#2B1A12", "#4A2E1E", "#6E4630", "#966448", "#BF8C6E")
    res: Dict[str, Image.Image] = {}

    # 1. tree_oak (Zone 1 Lush Oak / Zone 2 Graceful Weeping Willow like z2_town_shanshui_raw.jpg!)
    cv = PixelCanvas(32, 36)
    if zone == "zone_2":
        willow = make_ramp("#264D2E", "#3B7542", "#58A358", "#82CC74", "#BBE8A2")
        # Curved willow trunk
        cv.shaded_poly([(13, 33), (18, 33), (17, 18), (14, 18)], trunk, dither=False)
        # Crown dome
        cv.shaded_ellip(16, 13, 11.0, 7.5, willow, dither=True)
        # Hanging graceful willow curtain fronds!
        for fx in range(7, 26, 3):
            hlen = 10 + ((fx * 7) % 5)
            cv.line(fx, 15, fx, 15 + hlen, willow[2], width=2)
            cv.line(fx, 15, fx, 13 + hlen, willow[3], width=1)
    else:
        oak = make_ramp("#1F4726", "#316B36", "#4A9648", "#73BD62", "#ADE08E")
        cv.shaded_rect(13, 21, 18, 33, trunk, vertical=False, dither=False)
        for ox, oy, rx, ry in [(11, 15, 7, 6), (21, 15, 7, 6), (16, 10, 8.5, 7)]:
            cv.shaded_ellip(ox, oy, rx, ry, oak, dither=True)
    cv.outline(INK_WARM)
    cv.add_contact_shadow(16, 34, 9.0, 2.5, 95)
    res["tree_oak.png"] = cv.scale_nearest(2)

    # 2. tree_blossom (Pink Cherry Blossom Sakura Tree — iconic in both zones!)
    cv = PixelCanvas(32, 36)
    sakura = make_ramp("#7A2B4B", "#B54872", "#E87BA3", "#FFB0CC", "#FFE3EE")
    cv.shaded_poly([(13, 33), (18, 33), (17, 20), (14, 20)], trunk, dither=False)
    for ox, oy, rx, ry in [(10, 16, 7.2, 5.8), (22, 16, 7.2, 5.8), (16, 10, 8.8, 6.8)]:
        cv.shaded_ellip(ox, oy, rx, ry, sakura, dither=True)
    cv.outline(INK_WARM)
    cv.add_contact_shadow(16, 34, 9.0, 2.5, 95)
    res["tree_blossom.png"] = cv.scale_nearest(2)

    # 3. tree_pine (Zone 1 Alpine Pine / Zone 2 Sculpted Shanshui Mountain Pine & Bamboo!)
    cv = PixelCanvas(32, 36)
    pine = make_ramp("#15362B", "#225742", "#347D5B", "#55A879", "#8AD1A0")
    if zone == "zone_2":
        # Graceful crooked Shanshui bonsai-pine boughs!
        cv.shaded_poly([(14, 33), (18, 33), (15, 22), (18, 13), (14, 13), (12, 22)], trunk, dither=False)
        for ox, oy, rx, ry in [(10, 19, 7.5, 3.8), (22, 15, 7.5, 3.8), (15, 9, 8.5, 4.2)]:
            cv.shaded_ellip(ox, oy, rx, ry, pine, dither=True)
    else:
        cv.shaded_rect(14, 24, 17, 33, trunk, vertical=False, dither=False)
        for ty, hw in [(25, 11), (19, 9), (13, 7)]:
            cv.shaded_poly([(16 - hw, ty), (16 + hw, ty), (16, ty - 9)], pine, dither=True)
    cv.outline(INK_WARM)
    cv.add_contact_shadow(16, 34, 8.5, 2.4, 95)
    res["tree_pine.png"] = cv.scale_nearest(2)
    return res


def _make_props(zone: str) -> Dict[str, Image.Image]:
    """All small town props: lanterns, signpost, bench, cart, crates, bushes, rocks, fences."""
    wood = make_ramp("#2E1C14", "#4F3122", "#784C35", "#A66E4E", "#D69D78")
    stone = make_ramp("#52545C", "#787B85", "#A6A9B3", "#CFD2DB", "#F2F4F7")
    bush_r = make_ramp("#1F4A2B", "#31733F", "#4BA155", "#76CC74", "#B2EB9F")
    red = make_ramp("#5E1218", "#9E1E24", "#DB3232", "#FF6859", "#FFB09E")
    res: Dict[str, Image.Image] = {}

    # lamp_post (24x44)
    cv = PixelCanvas(12, 22)
    if zone == "zone_2":
        # Carved Jiangnan stone garden lantern with warm red-gold glow!
        cv.shaded_rect(4, 10, 7, 20, stone, dither=False)
        cv.rect(3, 18, 8, 20, stone[2])
        cv.rect(3, 5, 8, 10, hex_rgba("#FF782B"), outline=INK_WARM)
        cv.rect(4, 6, 7, 9, hex_rgba("#FFE580"))
        cv.shaded_poly([(1, 6), (10, 6), (6, 2)], make_ramp("#143B38", "#21615B", "#349186", "#60C4B4", "#A8F0E2"), dither=False)
    else:
        cv.rect(5, 6, 6, 20, hex_rgba("#383A47"))
        cv.rect(4, 18, 7, 20, hex_rgba("#525669"))
        cv.line(6, 6, 9, 6, hex_rgba("#525669"))
        cv.rect(7, 7, 10, 11, hex_rgba("#FFB840"), outline=INK_WARM)
        cv.px(8, 8, hex_rgba("#FFFCE0"))
    cv.outline(INK_WARM)
    res["lamp_post.png"] = cv.scale_nearest(2)

    # signpost (32x36)
    cv = PixelCanvas(16, 18)
    cv.shaded_rect(7, 4, 8, 16, wood, dither=False)
    cv.shaded_poly([(3, 5), (13, 5), (14, 7), (13, 9), (3, 9)], wood, dither=False, outline=INK_WARM)
    if zone == "zone_2":
        cv.line(5, 7, 11, 7, red[3])
    cv.outline(INK_WARM)
    res["signpost.png"] = cv.scale_nearest(2)

    # bench (36x24)
    cv = PixelCanvas(18, 12)
    cv.shaded_rect(2, 4, 15, 6, wood if zone == "zone_1" else stone, dither=False, outline=INK_WARM)
    cv.shaded_rect(2, 7, 15, 9, wood if zone == "zone_1" else stone, dither=False, outline=INK_WARM)
    cv.rect(3, 9, 4, 11, wood[1])
    cv.rect(13, 9, 14, 11, wood[1])
    cv.outline(INK_WARM)
    res["bench.png"] = cv.scale_nearest(2)

    # cart_hay (44x32)
    cv = PixelCanvas(22, 16)
    if zone == "zone_2":
        # Wooden canal sampan / tea-merchant handcart
        cv.shaded_poly([(3, 7), (19, 7), (17, 13), (5, 13)], wood, dither=False, outline=INK_WARM)
        cv.shaded_ellip(9, 7, 3.0, 2.5, red, dither=False)
        cv.shaded_ellip(14, 7, 2.8, 2.5, make_ramp("#143B38", "#21615B", "#349186", "#60C4B4", "#A8F0E2"), dither=False)
    else:
        cv.shaded_rect(4, 7, 18, 12, wood, dither=False, outline=INK_WARM)
        cv.shaded_ellip(11, 6, 6.5, 3.5, make_ramp("#7A581B", "#B5872B", "#E6BC47", "#FFE680", "#FFF9C4"), dither=True)
    cv.ellip(7, 13, 2.2, 2.2, wood[1], outline=INK_WARM)
    cv.ellip(15, 13, 2.2, 2.2, wood[1], outline=INK_WARM)
    cv.outline(INK_WARM)
    res["cart_hay.png"] = cv.scale_nearest(2)

    # crates_barrels (32x32)
    cv = PixelCanvas(16, 16)
    cv.shaded_rect(2, 7, 9, 14, wood, dither=False, outline=INK_WARM)
    cv.line(2, 7, 9, 14, wood[0])
    cv.shaded_ellip(11, 10, 3.2, 4.0, red if zone == "zone_2" else wood, dither=False, outline=INK_WARM)
    cv.outline(INK_WARM)
    res["crates_barrels.png"] = cv.scale_nearest(2)

    # bush_green & bush_flowers (32x32)
    for bname, flowers in [("bush_green.png", False), ("bush_flowers.png", True)]:
        cv = PixelCanvas(16, 16)
        cv.shaded_ellip(6, 10, 4.5, 3.8, bush_r, dither=True)
        cv.shaded_ellip(11, 10, 4.2, 3.6, bush_r, dither=True)
        cv.shaded_ellip(8, 8, 4.8, 3.8, bush_r, dither=True)
        if flowers:
            fc = hex_rgba("#FF8CB2") if zone == "zone_2" else hex_rgba("#FFE05C")
            for fx, fy in [(5, 8), (9, 7), (12, 9), (7, 11)]:
                cv.px(fx, fy, fc)
                cv.px(fx + 1, fy, hex_rgba("#FFFFFF"))
        cv.outline(INK_WARM)
        res[bname] = cv.scale_nearest(2)

    # rock_moss (32x32) — sculpted scholar stone in Z2, mossy boulder in Z1
    cv = PixelCanvas(16, 16)
    cv.shaded_poly([(2, 13), (4, 6), (9, 4), (13, 7), (14, 13)], stone, dither=True)
    cv.ellip(6, 7, 2.8, 1.8, bush_r[2])
    cv.outline(INK_WARM)
    res["rock_moss.png"] = cv.scale_nearest(2)

    # fence_h (32x20) & fence_v (16x32) — White Huizhou courtyard wall in Z2, warm timber fence in Z1!
    fh = PixelCanvas(16, 10)
    if zone == "zone_2":
        fh.shaded_rect(0, 3, 15, 8, make_ramp("#78746B", "#A6A195", "#D9D4C7", "#EFECE3", "#FFFFFF"), dither=False, outline=INK_WARM)
        fh.rect(0, 1, 15, 3, hex_rgba("#384452"), outline=INK_WARM)
    else:
        fh.shaded_rect(0, 4, 15, 6, wood, dither=False, outline=INK_WARM)
        fh.shaded_rect(2, 2, 4, 9, wood, dither=False, outline=INK_WARM)
        fh.shaded_rect(11, 2, 13, 9, wood, dither=False, outline=INK_WARM)
    res["fence_h.png"] = fh.scale_nearest(2)

    fv = PixelCanvas(8, 16)
    if zone == "zone_2":
        fv.shaded_rect(2, 0, 6, 15, make_ramp("#78746B", "#A6A195", "#D9D4C7", "#EFECE3", "#FFFFFF"), dither=False, outline=INK_WARM)
        fv.rect(1, 0, 6, 2, hex_rgba("#384452"))
    else:
        fv.shaded_rect(3, 0, 5, 15, wood, dither=False, outline=INK_WARM)
        fv.rect(2, 3, 6, 5, wood[3])
        fv.rect(2, 10, 6, 12, wood[3])
    res["fence_v.png"] = fv.scale_nearest(2)
    return res


def _make_waygates(zone: str) -> Dict[str, Image.Image]:
    """
    128x128 Grand Physical Zone Crossing Waygate Archway (Dormant & Active)
    Drawn at 64x64 logical -> 2x NEAREST = 128x128!
    In Zone 1: Grand Shanshui Mountain-Pass Bridge Arch leading to Yunshui Cloister.
    In Zone 2: Grand Ironhaven Stone Gatehouse Arch returning to Ironhaven.
    """
    stone = make_ramp("#4F4E4A", "#7A776F", "#ADA89B", "#D9D4C7", "#F7F4EC")
    jade_roof = make_ramp("#143B38", "#21615B", "#349186", "#60C4B4", "#A8F0E2")
    slate_roof = make_ramp("#1F2636", "#354159", "#526385", "#7B90B8", "#B5C8EB")
    gold = make_ramp("#6E4412", "#AD701C", "#E6A632", "#FFD65E", "#FFF8C2")
    portal = make_ramp("#0C5B70", "#1799B5", "#36E8FF", "#9EFAFF", "#FFFFFF")
    roof_r = jade_roof if zone == "zone_1" else slate_roof

    out: Dict[str, Image.Image] = {}
    for active in (False, True):
        cv = PixelCanvas(64, 64)
        cx, by = 32, 58

        # Broad carved stone bridge-stair base
        cv.shaded_rect(cx - 24, by - 7, cx + 24, by + 2, stone, vertical=True, dither=False, outline=INK_WARM)
        for sy in range(by - 5, by + 1, 3):
            cv.line(cx - 12, sy, cx + 12, sy, stone[0])

        # Portal archway opening (dark sealed stone when dormant, swirling luminous portal when active!)
        if active:
            cv.shaded_ellip(cx, by - 22, 13.0, 16.0, portal, dither=True)
            cv.ellip(cx, by - 22, 8.5, 11.5, hex_rgba("#9EFAFF"))
            cv.ellip(cx, by - 23, 4.5, 6.5, hex_rgba("#FFFFFF"))
        else:
            cv.rect(cx - 12, by - 36, cx + 12, by - 7, hex_rgba("#22202A"))
            # Heavy locked iron/stone gate bars
            for bx in range(cx - 8, cx + 9, 4):
                cv.line(bx, by - 35, bx, by - 7, stone[1], width=2)
            # Golden lock sigil in center
            cv.shaded_ellip(cx, by - 21, 4.5, 4.5, gold, dither=False, outline=INK_WARM)

        # Towering sculpted stone pillars flanking the archway
        for s in (-1, 1):
            px = cx + s * 16
            cv.shaded_rect(px - 5, by - 40, px + 5, by - 4, stone, vertical=False, dither=True, outline=INK_WARM)
            cv.rect(px - 6, by - 8, px + 6, by - 4, stone[3], outline=INK_WARM)
            cv.rect(px - 6, by - 40, px + 6, by - 36, gold[2] if active else stone[2], outline=INK_WARM)
            # Twin hanging glowing lanterns
            ly = by - 29
            lx = px + s * 6
            lcol = hex_rgba("#FF702B") if active else hex_rgba("#6E655A")
            cv.rect(lx - 2, ly - 2, lx + 2, ly + 3, lcol, outline=INK_WARM)
            if active:
                cv.px(lx, ly, hex_rgba("#FFF7B8"))

        # Grand lintel beam & carved destination plaque
        cv.shaded_rect(cx - 22, by - 44, cx + 22, by - 35, stone, vertical=True, dither=False, outline=INK_WARM)
        cv.rect(cx - 9, by - 42, cx + 9, by - 37, jade_roof[2] if active else stone[1], outline=gold[3] if active else INK_WARM)

        # Majestic upturned triple-tier ceremonial roof crown!
        pts_low = [(cx - 28, by - 41), (cx + 28, by - 41), (cx + 21, by - 49), (cx - 21, by - 49)]
        cv.shaded_poly(pts_low, roof_r, dither=True, outline=INK_WARM)
        pts_hi = [(cx - 18, by - 48), (cx + 18, by - 48), (cx + 12, by - 56), (cx - 12, by - 56)]
        cv.shaded_poly(pts_hi, roof_r, dither=True, outline=INK_WARM)
        cv.line(cx - 12, by - 56, cx + 12, by - 56, gold[3], width=2)
        cv.ellip(cx, by - 58, 2.5, 2.5, gold[4], outline=INK_WARM)

        cv.outline(INK_WARM)
        if active:
            cv.add_glow(cx, by - 22, 22.0, hex_rgba("#36E8FF"), 0.42)
        out["waygate_active.png" if active else "waygate_dormant.png"] = cv.scale_nearest(2)
    return out


def _make_villager_sheet(zone: str) -> Image.Image:
    """
    Animated Soul-Knight-style chibi town villagers!
    4 walk/idle frames (cols) x 6 trade roles (rows) @ 32x32 = 128x192 PNG.
    """
    if zone == "zone_2":
        # Hanfu scholars, tea chefs, monks, boatmen, Daoist alchemists, silk merchants
        trades = [
            ("#638C7C", "#C8E0D4", "#383430"),  # jade mason
            ("#D95E38", "#FFF0D6", "#2B2220"),  # tea baker
            ("#328E88", "#FFD966", "#262426"),  # bell monk
            ("#3A78B8", "#F5D9A6", "#8C5830"),  # boatman straw hat
            ("#6B4AA8", "#57E8D8", "#2B2438"),  # daoist alchemist
            ("#C7343C", "#FFD65C", "#241E24"),  # silk merchant
        ]
    else:
        trades = [
            ("#A63826", "#5E5A66", "#42201C"),  # blacksmith
            ("#E07E34", "#FFFDF4", "#FFFFFF"),  # baker chef hat
            ("#366EC4", "#FFE066", "#366EC4"),  # cleric hood
            ("#2E8048", "#E6B84C", "#265E36"),  # tavern forester
            ("#7B42B8", "#48F0E0", "#6932A6"),  # alchemist wizard hat
            ("#D69E2E", "#F7E29C", "#D6A83E"),  # merchant straw hat
        ]

    sheet = Image.new("RGBA", (32 * 4, 32 * 6), (0, 0, 0, 0))
    skin = hex_rgba("#F2CCA8")
    hair_dark = hex_rgba("#2A2024")
    for r, (robe_hex, trim_hex, hat_hex) in enumerate(trades):
        robe = hex_rgba(robe_hex)
        trim = hex_rgba(trim_hex)
        hat = hex_rgba(hat_hex)
        for f in range(4):
            cv = PixelCanvas(16, 16)
            bob = [0, -1, 0, -1][f]
            step = [-1, 0, 1, 0][f]
            cx = 8
            # Little stepping boots
            cv.rect(cx - 3 + step, 13, cx - 1 + step, 14, hex_rgba("#3D251C"))
            cv.rect(cx + 1 - step, 13, cx + 3 - step, 14, hex_rgba("#3D251C"))
            # Chunky Soul Knight chibi tunic/hanfu
            cv.rect(cx - 3, 8 + bob, cx + 3, 12 + bob, robe)
            cv.rect(cx - 1, 9 + bob, cx + 1, 12 + bob, trim)
            # Big cute chibi head + crisp pixel eyes
            cv.rect(cx - 3, 3 + bob, cx + 3, 7 + bob, skin)
            cv.px(cx - 2, 5 + bob, INK_DARK)
            cv.px(cx + 2, 5 + bob, INK_DARK)
            # Trade headwear / hair bun
            cv.rect(cx - 4, 2 + bob, cx + 4, 3 + bob, hat)
            cv.rect(cx - 2, 1 + bob, cx + 2, 2 + bob, hat if r != 0 else hair_dark)
            cv.outline(INK_DARK)
            cv.add_contact_shadow(8, 14, 4.2, 1.4, 90)
            sheet.alpha_composite(cv.scale_nearest(2), (f * 32, r * 32))
    return sheet


def generate_all_town_envs() -> None:
    out_dir = Path(os.environ.get("PREVIEW_OUT_DIR", str(ROOT / "tools" / "art_gen" / "previews")))
    out_dir.mkdir(parents=True, exist_ok=True)

    for zone in ("zone_1", "zone_2"):
        edir = ROOT / "assets" / "sanctuary" / zone / "env"
        edir.mkdir(parents=True, exist_ok=True)

        for i, im in enumerate(_make_grass_variants(zone)):
            im.save(edir / f"grass_{i}.png")
        for i, im in enumerate(_make_forest_variants(zone)):
            im.save(edir / f"forest_floor_{i}.png")
        for i, im in enumerate(_make_water_frames(zone)):
            im.save(edir / f"water_{i}.png")
        for i, im in enumerate(_make_fountain(zone)):
            im.save(edir / f"fountain_{i}.png")

        _make_flagstone_road_sheet(zone).save(edir / "road_cobble_sheet.png")
        _make_yard_pad(zone).save(edir / "yard_pad.png")
        _make_plaza(zone).save(edir / "plaza_center.png")
        b_ns, b_ew = _make_bridges(zone)
        b_ns.save(edir / "bridge_ns.png")
        b_ew.save(edir / "bridge_ew.png")

        for fname, im in _make_trees(zone).items():
            im.save(edir / fname)
        for fname, im in _make_props(zone).items():
            im.save(edir / fname)
        for fname, im in _make_waygates(zone).items():
            im.save(edir / fname)
        _make_villager_sheet(zone).save(edir / "villagers.png")

        # Save contact sheet preview of key env assets
        items = [
            ("grass_3", Image.open(edir / "grass_3.png")),
            ("water_0", Image.open(edir / "water_0.png")),
            ("fountain_0", Image.open(edir / "fountain_0.png")),
            ("bridge_ns", Image.open(edir / "bridge_ns.png")),
            ("tree_oak", Image.open(edir / "tree_oak.png")),
            ("tree_blossom", Image.open(edir / "tree_blossom.png")),
            ("tree_pine", Image.open(edir / "tree_pine.png")),
            ("waygate_act", Image.open(edir / "waygate_active.png")),
        ]
        make_contact_sheet(items, cols=4, pad=8, scale=1).save(out_dir / f"env_{zone}_preview.png")
        print(f"Generated {zone} env tileset, props, waygates & villagers.")


if __name__ == "__main__":
    generate_all_town_envs()
