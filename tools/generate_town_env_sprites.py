#!/usr/bin/env python3
"""
Ricochet Zero — Storybook Town Environment & Prop Pixel-Art Generator
Generates 32x32-grid top-down 3/4 pixel-art tiles, autotile cobblestones,
plaza, brook/bridges, trees, lamps, props, and Waygate portal sprites into
assets/sanctuary/env/, plus a 2x visual preview mockup.

Pure Python + numpy + stdlib zlib/struct (always exports RGBA8 color-type 6 PNGs).
Art rules:
- Top-down 3/4 orthogonal projection, 32x32 px sub-tile grid
- Fixed top-left light source
- Bottom-center pivot alignment for vertical props
- Warm dark outlines (#1D1820 / #241C24)
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ENV_DIR = PROJECT_ROOT / "assets" / "sanctuary" / "env"
SANCTUARY_DIR = PROJECT_ROOT / "assets" / "sanctuary"
PREVIEW_PATH = Path(
    r"C:\Users\Henryayay\.gemini\antigravity\brain\43167ba8-8cb2-4712-ae12-6ac6471a0ba4\town_env_preview.png"
)

RGBA = Tuple[int, int, int, int]


def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


OUTLINE = hx("#1D1820")
OUTLINE_SOFT = hx("#28212C")
SHADOW_GROUND = hx("#141914", 95)

# Warm sunlit storybook meadow palette
GRASS_BASE = hx("#569247")
GRASS_LIT = hx("#66A451")
GRASS_HI = hx("#7CBF5D")
GRASS_SHAD = hx("#477D3C")
GRASS_DEEP = hx("#396832")

# Deep wildwood forest floor palette
FOREST_BASE = hx("#2D5434")
FOREST_SHAD = hx("#24452C")
FOREST_DEEP = hx("#1A3522")
FOREST_LIT = hx("#39643C")
FOREST_FERN = hx("#4B7C47")

# Warm cream-sandstone & slate cobblestone palette
COBBLE_HI = hx("#E2D6BC")
COBBLE_LIT = hx("#C9B89B")
COBBLE_MID = hx("#AD9C80")
COBBLE_SHAD = hx("#877863")
COBBLE_MORTAR = hx("#564B40")
CURB_STONE = hx("#736557")

# Timber & wrought iron
WOOD_HI = hx("#C98A52")
WOOD_MID = hx("#9C6337")
WOOD_SHAD = hx("#6D4023")
WOOD_DARK = hx("#482816")
IRON_HI = hx("#7E8799")
IRON_MID = hx("#4B5160")
IRON_DK = hx("#292C36")

# Water palette
WATER_DEEP = hx("#1F638D")
WATER_MID = hx("#2F8AB8")
WATER_LIT = hx("#44A8D2")
WATER_GLINT = hx("#7AD4F5")
WATER_FOAM = hx("#C9F1FF")

# Gold / Lantern
GOLD_HI = hx("#FFE98A")
GOLD_MID = hx("#F4B83A")
GOLD_DK = hx("#A86E1A")


def new_canvas(w: int, h: int, fill: RGBA = (0, 0, 0, 0)) -> np.ndarray:
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    if fill != (0, 0, 0, 0):
        arr[:, :] = fill
    return arr


def set_px(img: np.ndarray, x: int, y: int, col: RGBA) -> None:
    h, w, _ = img.shape
    if 0 <= x < w and 0 <= y < h:
        if col[3] == 255:
            img[y, x] = col
        elif col[3] > 0:
            a = col[3] / 255.0
            da = img[y, x, 3] / 255.0
            out_a = a + da * (1.0 - a)
            if out_a > 0:
                for c in range(3):
                    img[y, x, c] = int(
                        round((col[c] * a + img[y, x, c] * da * (1.0 - a)) / out_a)
                    )
                img[y, x, 3] = int(round(out_a * 255.0))


def blend_layer(dst: np.ndarray, src: np.ndarray, dx: int = 0, dy: int = 0) -> None:
    sh, sw, _ = src.shape
    dh, dw, _ = dst.shape
    x0 = max(0, dx)
    y0 = max(0, dy)
    x1 = min(dw, dx + sw)
    y1 = min(dh, dy + sh)
    if x0 >= x1 or y0 >= y1:
        return
    sx0, sy0 = x0 - dx, y0 - dy
    sx1, sy1 = x1 - dx, y1 - dy
    s_patch = src[sy0:sy1, sx0:sx1].astype(np.float32)
    d_patch = dst[y0:y1, x0:x1].astype(np.float32)
    sa = s_patch[:, :, 3:4] / 255.0
    da = d_patch[:, :, 3:4] / 255.0
    out_a = sa + da * (1.0 - sa)
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    out_rgb = (s_patch[:, :, :3] * sa + d_patch[:, :, :3] * da * (1.0 - sa)) / safe_a
    out_rgb = np.where(out_a > 1e-6, out_rgb, 0.0)
    dst[y0:y1, x0:x1, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    dst[y0:y1, x0:x1, 3:4] = np.clip(np.round(out_a * 255.0), 0, 255).astype(np.uint8)


def fill_rect(img: np.ndarray, x: int, y: int, w: int, h: int, col: RGBA) -> None:
    for py in range(y, y + h):
        for px in range(x, x + w):
            set_px(img, px, py, col)


def fill_ellipse(
    img: np.ndarray, cx: float, cy: float, rx: float, ry: float, col: RGBA
) -> None:
    h, w, _ = img.shape
    x0 = max(0, int(math.floor(cx - rx - 1)))
    x1 = min(w - 1, int(math.ceil(cx + rx + 1)))
    y0 = max(0, int(math.floor(cy - ry - 1)))
    y1 = min(h - 1, int(math.ceil(cy + ry + 1)))
    for py in range(y0, y1 + 1):
        for px in range(x0, x1 + 1):
            nx = (px + 0.5 - cx) / max(rx, 0.5)
            ny = (py + 0.5 - cy) / max(ry, 0.5)
            if nx * nx + ny * ny <= 1.0:
                set_px(img, px, py, col)


def draw_line(img: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: RGBA) -> None:
    dx = abs(x1 - x0)
    dy = -abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx + dy
    while True:
        set_px(img, x0, y0, col)
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def add_outline(
    img: np.ndarray, col: RGBA = OUTLINE, threshold: int = 128, corners: bool = False
) -> np.ndarray:
    h, w, _ = img.shape
    out = img.copy()
    alpha = img[:, :, 3] >= threshold
    dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    if corners:
        dirs += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
    for y in range(h):
        for x in range(w):
            if img[y, x, 3] < 40:
                has_nbr = False
                for ox, oy in dirs:
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                        has_nbr = True
                        break
                if has_nbr:
                    out[y, x] = col
    return out


def shade_top_left_cluster(
    img: np.ndarray,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    c_hi: RGBA,
    c_lit: RGBA,
    c_mid: RGBA,
    c_shad: RGBA,
    seed: int = 0,
) -> None:
    h, w, _ = img.shape
    x0 = max(0, int(math.floor(cx - rx - 1)))
    x1 = min(w - 1, int(math.ceil(cx + rx + 1)))
    y0 = max(0, int(math.floor(cy - ry - 1)))
    y1 = min(h - 1, int(math.ceil(cy + ry + 1)))
    for py in range(y0, y1 + 1):
        for px in range(x0, x1 + 1):
            nx = (px + 0.5 - cx) / max(rx, 0.5)
            ny = (py + 0.5 - cy) / max(ry, 0.5)
            d = nx * nx + ny * ny
            if d <= 1.0:
                hsh = ((px * 374761393 + py * 668265263 + seed * 1442695041) & 0xFFFF) / 65535.0
                # Light vector from top-left (-0.7, -0.7)
                light = (-nx * 0.65 - ny * 0.65) + (1.0 - d) * 0.25 + (hsh - 0.5) * 0.25
                if light > 0.52:
                    col = c_hi
                elif light > 0.14:
                    col = c_lit
                elif light > -0.26:
                    col = c_mid
                else:
                    col = c_shad
                set_px(img, px, py, col)


def write_png_rgba8(path: Path, img: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    h, w, c = img.shape
    assert c == 4
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(img[y].tobytes())
    compressed = zlib.compress(bytes(raw), 9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    path.write_bytes(png_bytes)


def read_png_rgba8(path: Path) -> np.ndarray:
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    pos = 8
    w = h = bit_depth = color_type = 0
    idat = bytearray()
    plte = b""
    trns = b""
    while pos < len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        ctype = data[pos + 4 : pos + 8]
        cdata = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", cdata)
        elif ctype == b"PLTE":
            plte = cdata
        elif ctype == b"tRNS":
            trns = cdata
        elif ctype == b"IDAT":
            idat.extend(cdata)
        elif ctype == b"IEND":
            break

    raw = zlib.decompress(bytes(idat))
    bpp_map = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}
    bpp = bpp_map[color_type]
    stride = w * bpp
    recon = bytearray(h * stride)
    src_i = 0
    for y in range(h):
        ftype = raw[src_i]
        src_i += 1
        row_start = y * stride
        for i in range(stride):
            x_val = raw[src_i + i]
            a_val = recon[row_start + i - bpp] if i >= bpp else 0
            b_val = recon[row_start - stride + i] if y > 0 else 0
            c_val = recon[row_start - stride + i - bpp] if (y > 0 and i >= bpp) else 0
            if ftype == 0:
                val = x_val
            elif ftype == 1:
                val = (x_val + a_val) & 0xFF
            elif ftype == 2:
                val = (x_val + b_val) & 0xFF
            elif ftype == 3:
                val = (x_val + ((a_val + b_val) >> 1)) & 0xFF
            elif ftype == 4:
                p = a_val + b_val - c_val
                pa, pb, pc = abs(p - a_val), abs(p - b_val), abs(p - c_val)
                pr = a_val if (pa <= pb and pa <= pc) else (b_val if pb <= pc else c_val)
                val = (x_val + pr) & 0xFF
            else:
                val = x_val
            recon[row_start + i] = val
        src_i += stride

    arr = np.frombuffer(bytes(recon), dtype=np.uint8)
    if color_type == 6:
        return arr.reshape((h, w, 4)).copy()
    elif color_type == 2:
        rgb = arr.reshape((h, w, 3))
        out = np.full((h, w, 4), 255, dtype=np.uint8)
        out[:, :, :3] = rgb
        return out
    elif color_type == 3:
        idx = arr.reshape((h, w))
        out = np.zeros((h, w, 4), dtype=np.uint8)
        for y in range(h):
            for x in range(w):
                pi = int(idx[y, x])
                r = plte[pi * 3]
                g = plte[pi * 3 + 1]
                b = plte[pi * 3 + 2]
                a = trns[pi] if pi < len(trns) else 255
                out[y, x] = (r, g, b, a)
        return out
    raise ValueError(f"Unsupported PNG color_type {color_type}")


def h2d(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


# ---------------------------------------------------------------------------
# 1. Meadow Grass (32x32 x 6) & Wildwood Forest Floor (32x32 x 3)
# ---------------------------------------------------------------------------
def draw_tuft(img: np.ndarray, x: int, y: int, dark: RGBA, lit: RGBA) -> None:
    set_px(img, x, y, dark)
    set_px(img, x - 1, y - 1, lit)
    set_px(img, x + 1, y - 1, dark)
    set_px(img, x, y - 2, lit)


def draw_flower(img: np.ndarray, x: int, y: int, petal: RGBA, center: RGBA) -> None:
    set_px(img, x, y + 1, GRASS_DEEP)
    set_px(img, x - 1, y, petal)
    set_px(img, x + 1, y, petal)
    set_px(img, x, y - 1, petal)
    set_px(img, x, y + 1, petal)
    set_px(img, x, y, center)


def make_grass_tiles() -> List[np.ndarray]:
    tiles: List[np.ndarray] = []
    # Uniform seamless meadow border so 32x32 variants blend with zero grid periodicity
    base = new_canvas(32, 32, GRASS_BASE)

    for variant in range(6):
        img = base.copy()
        # Subtle interior dappled pixel texture (kept inside [1..30] for seamless borders)
        for y in range(1, 31):
            for x in range(1, 31):
                n = h2d(x, y, variant + 11)
                if n > 0.84:
                    set_px(img, x, y, GRASS_LIT)
                elif n < 0.14:
                    set_px(img, x, y, GRASS_SHAD)

        # Organic sunlit grass patches & tufts per variant (varies position per variant)
        if variant == 0:
            for cx, cy in [(8, 9), (22, 21)]:
                fill_ellipse(img, cx, cy, 5.0, 3.5, GRASS_LIT)
        elif variant == 1:
            for cx, cy in [(14, 16), (24, 9)]:
                fill_ellipse(img, cx, cy, 4.5, 3.0, GRASS_LIT)
        elif variant == 4:
            fill_ellipse(img, 12, 18, 5.0, 3.5, GRASS_SHAD)
            fill_ellipse(img, 21, 10, 4.0, 3.0, GRASS_LIT)

        tuft_spots = [
            (6, 8), (15, 6), (24, 10), (9, 17), (21, 19),
            (7, 25), (17, 26), (25, 23), (26, 14), (13, 12),
        ]
        for tx, ty in tuft_spots:
            if h2d(tx, ty, variant + 30) > 0.42:
                draw_tuft(img, tx, ty, GRASS_SHAD, GRASS_HI)

        if variant == 1:
            # Sunlit clover patches
            for cx, cy in [(9, 11), (22, 15)]:
                for ox, oy in [(-1, 0), (1, 0), (0, -1)]:
                    set_px(img, cx + ox, cy + oy, GRASS_HI)
                set_px(img, cx, cy, GRASS_LIT)
                set_px(img, cx, cy + 1, GRASS_DEEP)
        elif variant == 2:
            # Gentle white & yellow daisies
            draw_flower(img, 9, 10, hx("#FFFDF2"), GOLD_MID)
            draw_flower(img, 22, 22, hx("#FFE96B"), hx("#D48528"))
        elif variant == 3:
            # Sparse sky-blue & rose wildflowers
            draw_flower(img, 10, 14, hx("#78D2FF"), hx("#FFF9C4"))
            draw_flower(img, 21, 9, hx("#FF82A9"), hx("#FFF3A1"))
        elif variant == 4:
            # Warm mossy pebbles
            for px, py in [(11, 11), (20, 21)]:
                fill_rect(img, px - 1, py, 3, 2, COBBLE_SHAD)
                set_px(img, px - 1, py, COBBLE_LIT)
                set_px(img, px, py + 1, GRASS_DEEP)
        elif variant == 5:
            # Sunlit soft clover variation
            for cx, cy in [(14, 9), (10, 23), (23, 20)]:
                draw_tuft(img, cx, cy, GRASS_DEEP, GRASS_HI)

        tiles.append(img)
    return tiles


def make_forest_floor_tiles() -> List[np.ndarray]:
    tiles: List[np.ndarray] = []
    base = new_canvas(32, 32, FOREST_BASE)
    for v in range(3):
        img = base.copy()
        for y in range(1, 31):
            for x in range(1, 31):
                n = h2d(x, y, v + 200)
                if n > 0.82:
                    set_px(img, x, y, FOREST_LIT)
                elif n < 0.16:
                    set_px(img, x, y, FOREST_SHAD)
                elif n < 0.06:
                    set_px(img, x, y, FOREST_DEEP)
        # Subtle ferns
        for fx, fy in [(8, 10), (21, 16), (13, 25)]:
            if h2d(fx, fy, v + 220) > 0.35:
                set_px(img, fx, fy, FOREST_DEEP)
                set_px(img, fx - 1, fy - 1, FOREST_FERN)
                set_px(img, fx + 1, fy - 1, FOREST_FERN)
                set_px(img, fx - 2, fy - 2, FOREST_LIT)
                set_px(img, fx + 2, fy - 2, FOREST_LIT)
        # Fallen autumn/amber leaves on variant 1 & 2
        if v >= 1:
            for lx, ly in [(16, 8), (7, 20), (24, 24)]:
                set_px(img, lx, ly, hx("#B66E36"))
                set_px(img, lx + 1, ly, hx("#D88E46"))
        tiles.append(img)
    return tiles


# ---------------------------------------------------------------------------
# 2. Cobblestone 4-Bit Autotile Sheet (128x128: 4x4 of 32x32, mask=0..15)
#    bit0 = N(1), bit1 = E(2), bit2 = S(4), bit3 = W(8)
# ---------------------------------------------------------------------------
def make_road_cobble_sheet() -> np.ndarray:
    sheet = new_canvas(128, 128)
    stone_tones = [COBBLE_LIT, COBBLE_MID, COBBLE_SHAD, COBBLE_LIT, hx("#B8A58B")]

    for mask in range(16):
        tile = new_canvas(32, 32)
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)

        # Flush road silhouette on 32x32 with zero gaps at corners when 2+ adjacent sides connect!
        road_mask = np.zeros((32, 32), dtype=bool)
        pad = 4
        for y in range(32):
            for x in range(32):
                in_core = (pad <= x <= 31 - pad) and (pad <= y <= 31 - pad)
                in_n = has_n and (pad <= x <= 31 - pad) and (y < pad)
                in_s = has_s and (pad <= x <= 31 - pad) and (y > 31 - pad)
                in_w = has_w and (pad <= y <= 31 - pad) and (x < pad)
                in_e = has_e and (pad <= y <= 31 - pad) and (x > 31 - pad)
                # Fill orthogonal corner quadrants whenever both meeting arms exist
                in_ne = has_n and has_e and (x > 31 - pad) and (y < pad)
                in_nw = has_n and has_w and (x < pad) and (y < pad)
                in_se = has_s and has_e and (x > 31 - pad) and (y > 31 - pad)
                in_sw = has_s and has_w and (x < pad) and (y > 31 - pad)
                in_road = in_core or in_n or in_s or in_w or in_e or in_ne or in_nw or in_se or in_sw

                # Round outer exposed corners gently (only when neither adjacent arm exists)
                if in_core:
                    if (not has_n and not has_w) and (x - pad) + (y - pad) < 2:
                        in_road = False
                    if (not has_n and not has_e) and ((31 - pad) - x) + (y - pad) < 2:
                        in_road = False
                    if (not has_s and not has_w) and (x - pad) + ((31 - pad) - y) < 2:
                        in_road = False
                    if (not has_s and not has_e) and ((31 - pad) - x) + ((31 - pad) - y) < 2:
                        in_road = False

                road_mask[y, x] = in_road

        # Fill mortar base & stone curb border ONLY along grass-facing borders (stay inside 32x32 edge on connected sides)
        for y in range(32):
            for x in range(32):
                if road_mask[y, x]:
                    set_px(tile, x, y, COBBLE_MORTAR)
                else:
                    nbr = False
                    for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                        nx, ny = x + ox, y + oy
                        if 0 <= nx < 32 and 0 <= ny < 32 and road_mask[ny, nx]:
                            nbr = True
                            break
                    if nbr:
                        set_px(tile, x, y, CURB_STONE if h2d(x, y, 71) > 0.25 else GRASS_DEEP)

        # Organic varied cobblestone bricks (staggered 8x5/6 stones, aligned at 32px edges)
        row_h = 6
        for ry in range(0, 32, row_h):
            row_idx = ry // row_h
            x_off = (row_idx % 2) * 4
            for rx in range(-x_off, 32, 8):
                # Periodic horizontal hash so stones along x=0/31 tile cleanly
                hx_idx = (rx % 32) // 8
                stone_col = stone_tones[int(h2d(hx_idx + 10, row_idx + 10, 333) * len(stone_tones)) % len(stone_tones)]
                sw = 7
                sh = 5
                for sy in range(ry + 1, min(32, ry + sh)):
                    for sx in range(max(0, rx + 1), min(32, rx + sw)):
                        if not road_mask[sy, sx]:
                            continue
                        is_top_or_left = (sy == ry + 1) or (sx == rx + 1)
                        is_bot_or_right = (sy == ry + sh - 1) or (sx == rx + sw - 1)
                        if is_top_or_left and h2d(sx, sy, 41) > 0.25:
                            set_px(tile, sx, sy, COBBLE_HI if stone_col == COBBLE_LIT else COBBLE_LIT)
                        elif is_bot_or_right:
                            set_px(tile, sx, sy, COBBLE_SHAD)
                        else:
                            set_px(tile, sx, sy, stone_col)

        # Top/left rim highlight strictly along road edges adjacent to grass
        for y in range(1, 31):
            for x in range(1, 31):
                if road_mask[y, x] and (not road_mask[y - 1, x] or not road_mask[y, x - 1]):
                    set_px(tile, x, y, COBBLE_HI)

        cx_cell = (mask % 4) * 32
        cy_cell = (mask // 4) * 32
        blend_layer(sheet, tile, cx_cell, cy_cell)

    return sheet


# ---------------------------------------------------------------------------
# 3. Central Town Square Sun-Compass Plaza (128x128)
# ---------------------------------------------------------------------------
def make_plaza_center() -> np.ndarray:
    img = new_canvas(128, 128)
    cx, cy = 63.5, 63.5
    for y in range(128):
        for x in range(128):
            dx = x + 0.5 - cx
            dy = y + 0.5 - cy
            dist = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            # Connect cleanly onto 4 cardinal avenues (width 48px around center)
            in_cardinal = (abs(dx) < 25.0 and dist < 63.0) or (abs(dy) < 25.0 and dist < 63.0)
            in_circle = dist <= 58.0
            if not (in_circle or in_cardinal):
                if dist <= 60.0 or (abs(dx) < 27.0 and dist < 64.0) or (abs(dy) < 27.0 and dist < 64.0):
                    set_px(img, x, y, OUTLINE_SOFT if dist > 59.0 else GRASS_DEEP)
                continue

            # Outer carved stone curb ring
            if dist > 54.5 and not in_cardinal:
                col = COBBLE_HI if (dx + dy) < 0 else CURB_STONE
                set_px(img, x, y, col)
            elif 53.0 < dist <= 54.5 and not in_cardinal:
                set_px(img, x, y, COBBLE_MORTAR)
            # Decorative golden-ochre compass ring
            elif 34.0 <= dist <= 38.5:
                if abs(math.sin(ang * 4.0)) > 0.72:
                    set_px(img, x, y, GOLD_MID if (dx + dy) < 0 else GOLD_DK)
                else:
                    set_px(img, x, y, hx("#B69C78"))
            # Inner sun-compass medallion
            elif dist < 24.0:
                ray = math.cos(ang * 8.0)
                if dist < 8.0:
                    set_px(img, x, y, GOLD_HI if (dx + dy) < 0 else GOLD_MID)
                elif ray > 0.35 and dist < 21.0:
                    set_px(img, x, y, GOLD_MID if (dx + dy) < 0 else GOLD_DK)
                else:
                    set_px(img, x, y, COBBLE_LIT if ((int(dist) + int((ang + math.pi) * 4)) % 2 == 0) else COBBLE_MID)
            else:
                # Radial stone bricks
                ring = int(dist / 7.0)
                seg = int(((ang + math.pi) / math.tau) * (12 + ring * 4))
                brick_border = (abs(dist - ring * 7.0) < 0.85) or (
                    abs(((ang + math.pi) / math.tau) * (12 + ring * 4) - seg) < 0.08
                )
                if brick_border:
                    set_px(img, x, y, COBBLE_MORTAR)
                else:
                    t = ((ring * 7 + seg * 13) % 3)
                    col = [COBBLE_HI, COBBLE_LIT, COBBLE_MID][t]
                    if dx + dy > 32:
                        col = COBBLE_MID if col == COBBLE_HI else COBBLE_SHAD
                    set_px(img, x, y, col)
    return img


# ---------------------------------------------------------------------------
# 4. Building Yard Apron (64x64) — Squared Courtyard Matched to Cobble Roads
# ---------------------------------------------------------------------------
def make_yard_pad() -> np.ndarray:
    img = new_canvas(64, 64)
    stone_tones = [COBBLE_LIT, COBBLE_MID, COBBLE_SHAD, COBBLE_LIT, hx("#B8A58B")]
    x0, x1 = 5, 58
    y0, y1 = 24, 60

    pad_mask = np.zeros((64, 64), dtype=bool)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            # Subtle 2px pixel-chamfered corners matching road outer corners
            if (x - x0) + (y - y0) < 2:
                continue
            if (x1 - x) + (y - y0) < 2:
                continue
            if (x - x0) + (y1 - y) < 2:
                continue
            if (x1 - x) + (y1 - y) < 2:
                continue
            pad_mask[y, x] = True

    # Mortar fill & 1px stone curb border
    for y in range(y0 - 1, y1 + 2):
        for x in range(x0 - 1, x1 + 2):
            if pad_mask[y, x]:
                set_px(img, x, y, COBBLE_MORTAR)
            else:
                nbr = False
                for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < 64 and 0 <= ny < 64 and pad_mask[ny, nx]:
                        nbr = True
                        break
                if nbr:
                    set_px(img, x, y, CURB_STONE if h2d(x, y, 71) > 0.25 else GRASS_DEEP)

    # Staggered 8x6 cobblestone bricks matching road_cobble_sheet.png
    row_h = 6
    for ry in range(y0, y1 + 1, row_h):
        row_idx = (ry - y0) // row_h
        x_off = (row_idx % 2) * 4
        for rx in range(x0 - x_off, x1 + 1, 8):
            hx_idx = (rx - x0) // 8
            stone_col = stone_tones[
                int(h2d(hx_idx + 10, row_idx + 10, 333) * len(stone_tones)) % len(stone_tones)
            ]
            sw = 7
            sh = 5
            for sy in range(ry + 1, min(y1 + 1, ry + sh)):
                for sx in range(max(x0, rx + 1), min(x1 + 1, rx + sw)):
                    if not pad_mask[sy, sx]:
                        continue
                    is_top_or_left = (sy == ry + 1) or (sx == rx + 1)
                    is_bot_or_right = (sy == ry + sh - 1) or (sx == rx + sw - 1)
                    if is_top_or_left and h2d(sx, sy, 41) > 0.25:
                        set_px(img, sx, sy, COBBLE_HI if stone_col == COBBLE_LIT else COBBLE_LIT)
                    elif is_bot_or_right:
                        set_px(img, sx, sy, COBBLE_SHAD)
                    else:
                        set_px(img, sx, sy, stone_col)

    # Top-left rim highlight along exposed pad edges
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if pad_mask[y, x] and (not pad_mask[y - 1, x] or not pad_mask[y, x - 1]):
                set_px(img, x, y, COBBLE_HI)

    # Soft base contact shadow directly beneath building footprint
    for y in range(47, 58):
        for x in range(11, 53):
            if (x in (11, 52)) and (y in (47, 57)):
                continue
            set_px(img, x, y, hx("#1E1820", 85))
    return img


# ---------------------------------------------------------------------------
# 5. Scenic Valley Brook Water (32x32 x 3) & Arched Bridges (64x64 x 2)
# ---------------------------------------------------------------------------
def make_water_frames() -> List[np.ndarray]:
    frames: List[np.ndarray] = []
    for f in range(3):
        img = new_canvas(32, 32, WATER_MID)
        phase = (f / 3.0) * math.tau
        for y in range(32):
            for x in range(32):
                w1 = math.sin((x / 32.0) * math.tau + phase + math.sin((y / 32.0) * math.tau) * 0.9)
                w2 = math.sin((y / 32.0) * math.tau * 2.0 - phase) * 0.45
                val = w1 + w2
                if val > 1.05:
                    set_px(img, x, y, WATER_LIT)
                elif val < -0.75:
                    set_px(img, x, y, WATER_DEEP)
        # Organic horizontal shimmer ripples (periodic across 32px)
        ripples = [((4 + f * 5) % 30, 6), ((16 + f * 4) % 28, 14), ((9 + f * 6) % 28, 22), ((21 + f * 3) % 28, 28)]
        for idx, (rx, ry) in enumerate(ripples):
            length = 5 if idx % 2 == 0 else 4
            for ox in range(length):
                px = (rx + ox) % 32
                set_px(img, px, ry, WATER_FOAM if ox in (1, 2) else WATER_GLINT)
        frames.append(img)
    return frames


def make_bridge_ns() -> np.ndarray:
    img = new_canvas(64, 64)
    # Stone bridge spanning N-S over E-W brook (bridge deck x=10..53, y=2..61)
    # Stone shadow on water
    fill_rect(img, 10, 56, 44, 6, hx("#142C3D", 130))
    # Deck cobbles
    for y in range(4, 60):
        arch_lift = int(round(math.sin(((y - 4) / 56.0) * math.pi) * 3.0))
        for x in range(12, 52):
            # Wooden planks on center + cobble sides
            if 17 <= x <= 46:
                plank_row = (y + arch_lift) % 5
                if plank_row == 0:
                    set_px(img, x, y, WOOD_DARK)
                elif x < 24:
                    set_px(img, x, y, WOOD_HI)
                else:
                    set_px(img, x, y, WOOD_MID if plank_row != 4 else WOOD_SHAD)
            else:
                set_px(img, x, y, COBBLE_LIT if x < 17 else COBBLE_SHAD)

    # Left and right stone railings + corner bollards
    for rx, is_left in [(10, True), (50, False)]:
        fill_rect(img, rx, 3, 4, 58, COBBLE_LIT if is_left else COBBLE_SHAD)
        fill_rect(img, rx + 1, 3, 2, 58, WOOD_HI if is_left else WOOD_MID)
        for py in [3, 20, 38, 55]:
            fill_rect(img, rx - 1, py, 6, 6, COBBLE_HI if is_left else COBBLE_MID)
            fill_rect(img, rx, py + 1, 4, 4, COBBLE_LIT if is_left else COBBLE_SHAD)
    return add_outline(img, OUTLINE)


def make_bridge_ew() -> np.ndarray:
    img = new_canvas(64, 64)
    # Stone/wood bridge spanning E-W over N-S brook (x=2..61, y=12..51)
    fill_rect(img, 4, 50, 56, 6, hx("#142C3D", 130))
    for x in range(4, 60):
        arch_lift = int(round(math.sin(((x - 4) / 56.0) * math.pi) * 3.0))
        for y in range(14, 50):
            if 18 <= y <= 45:
                plank_col = x % 5
                if plank_col == 0:
                    set_px(img, x, y - arch_lift, WOOD_DARK)
                elif y < 25:
                    set_px(img, x, y - arch_lift, WOOD_HI)
                else:
                    set_px(img, x, y - arch_lift, WOOD_MID)
            else:
                set_px(img, x, y - arch_lift, COBBLE_LIT if y < 18 else COBBLE_SHAD)

    # Top and bottom railings
    for ry, is_top in [(11, True), (46, False)]:
        fill_rect(img, 3, ry, 58, 4, COBBLE_HI if is_top else COBBLE_SHAD)
        fill_rect(img, 3, ry + 1, 58, 2, WOOD_HI if is_top else WOOD_MID)
        for px in [3, 20, 38, 55]:
            fill_rect(img, px, ry - 1, 6, 6, COBBLE_HI if is_top else COBBLE_MID)
            fill_rect(img, px + 1, ry + 1, 4, 4, COBBLE_LIT if is_top else COBBLE_SHAD)
    return add_outline(img, OUTLINE)


# ---------------------------------------------------------------------------
# 6. Lush Y-Sorted Pixel Props (bottom-center pivot aligned!)
# ---------------------------------------------------------------------------
def make_tree_oak(blossom: bool = False) -> np.ndarray:
    img = new_canvas(48, 64)
    # Ground shadow at bottom center (24, 60)
    fill_ellipse(img, 24.0, 59.5, 13.0, 4.0, SHADOW_GROUND)
    # Sturdy trunk + roots
    fill_rect(img, 20, 36, 8, 23, WOOD_MID)
    fill_rect(img, 20, 36, 3, 23, WOOD_HI)
    fill_rect(img, 25, 36, 3, 23, WOOD_SHAD)
    fill_rect(img, 18, 56, 12, 3, WOOD_SHAD)
    fill_rect(img, 18, 56, 4, 2, WOOD_MID)

    if blossom:
        c_hi = hx("#FFF0F5")
        c_lit = hx("#FFB7D5")
        c_mid = hx("#E87DA8")
        c_shad = hx("#A84B78")
    else:
        c_hi = hx("#9CE068")
        c_lit = hx("#69BD4A")
        c_mid = hx("#3E923E")
        c_shad = hx("#235D31")

    # Multi-lobed top-left shaded canopy
    clusters = [
        (16, 29, 11, 10, 1),
        (31, 30, 11, 10, 2),
        (24, 33, 13, 9, 3),
        (17, 19, 10, 9, 4),
        (29, 20, 10, 9, 5),
        (23, 14, 11, 9, 6),
    ]
    for cx, cy, rx, ry, s in clusters:
        shade_top_left_cluster(img, cx, cy, rx, ry, c_hi, c_lit, c_mid, c_shad, seed=s)

    if blossom:
        # Fallen pink petals around base shadow
        for px, py in [(15, 58), (29, 60), (20, 61), (32, 57)]:
            set_px(img, px, py, c_lit)
    return add_outline(img, OUTLINE)


def make_tree_pine() -> np.ndarray:
    img = new_canvas(44, 64)
    fill_ellipse(img, 22.0, 59.5, 11.0, 3.5, SHADOW_GROUND)
    fill_rect(img, 19, 48, 6, 11, WOOD_SHAD)
    fill_rect(img, 19, 48, 2, 11, WOOD_MID)

    c_hi = hx("#75BD60")
    c_lit = hx("#47934B")
    c_mid = hx("#2C693D")
    c_shad = hx("#1A432D")

    tiers = [
        (22, 43, 16, 10),
        (22, 32, 13, 9),
        (22, 22, 10, 8),
        (22, 13, 6, 7),
    ]
    for ty_idx, (cx, cy, half_w, h) in enumerate(tiers):
        for dy in range(-h, h // 2 + 1):
            frac = (dy + h) / max(1.0, h * 1.35)
            span = int(round(frac * half_w))
            for dx in range(-span, span + 1):
                px, py = cx + dx, cy + dy
                # Scalloped bottom edge
                if dy > 1 and ((dx + ty_idx) % 4 == 0):
                    continue
                if dx < -span * 0.25 or dy < -h * 0.45:
                    col = c_hi if dx < -span * 0.45 else c_lit
                elif dx > span * 0.35:
                    col = c_shad
                else:
                    col = c_mid
                set_px(img, px, py, col)
    return add_outline(img, OUTLINE)


def make_bush(flowers: bool) -> np.ndarray:
    img = new_canvas(32, 32)
    fill_ellipse(img, 16.0, 27.5, 10.0, 3.0, SHADOW_GROUND)
    c_hi = hx("#9CE068")
    c_lit = hx("#69BD4A")
    c_mid = hx("#3E923E")
    c_shad = hx("#235D31")
    for cx, cy, rx, ry, s in [(12, 20, 7, 6, 1), (20, 21, 7, 6, 2), (16, 16, 8, 6, 3)]:
        shade_top_left_cluster(img, cx, cy, rx, ry, c_hi, c_lit, c_mid, c_shad, seed=s)
    if flowers:
        for fx, fy, pc in [
            (11, 15, hx("#FF6B97")),
            (18, 14, hx("#FFE866")),
            (21, 20, hx("#78D4FF")),
            (13, 21, hx("#FFFDF2")),
        ]:
            set_px(img, fx, fy, pc)
            set_px(img, fx + 1, fy, pc)
            set_px(img, fx, fy + 1, GOLD_MID)
    return add_outline(img, OUTLINE)


def make_lamp_post() -> np.ndarray:
    img = new_canvas(24, 44)
    fill_ellipse(img, 12.0, 41.0, 5.5, 2.2, SHADOW_GROUND)
    # Stone plinth
    fill_rect(img, 9, 36, 6, 5, COBBLE_MID)
    fill_rect(img, 9, 36, 2, 5, COBBLE_HI)
    # Iron pole
    fill_rect(img, 11, 14, 2, 22, IRON_MID)
    fill_rect(img, 11, 14, 1, 22, IRON_HI)
    # Curved arm & lantern housing
    fill_rect(img, 11, 11, 6, 2, IRON_MID)
    fill_rect(img, 14, 13, 5, 7, GOLD_MID)
    fill_rect(img, 15, 14, 3, 5, GOLD_HI)
    fill_rect(img, 15, 15, 2, 3, hx("#FFFBE0"))
    # Lantern cap
    fill_rect(img, 13, 11, 7, 2, IRON_DK)
    fill_rect(img, 15, 9, 3, 2, IRON_HI)
    return add_outline(img, OUTLINE)


def make_fountain_frames() -> List[np.ndarray]:
    frames: List[np.ndarray] = []
    for f in range(2):
        img = new_canvas(48, 48)
        fill_ellipse(img, 24.0, 40.5, 20.0, 6.5, SHADOW_GROUND)
        # Outer stone basin wall (top-down 3/4 oval)
        fill_ellipse(img, 24.0, 32.5, 19.0, 10.5, COBBLE_SHAD)
        fill_ellipse(img, 24.0, 30.0, 19.0, 10.0, COBBLE_MID)
        # Lit top-left rim
        for y in range(18, 42):
            for x in range(4, 44):
                nx = (x + 0.5 - 24.0) / 19.0
                ny = (y + 0.5 - 30.0) / 10.0
                d = nx * nx + ny * ny
                if 0.72 <= d <= 1.0:
                    if nx + ny < 0:
                        set_px(img, x, y, COBBLE_HI)
                    else:
                        set_px(img, x, y, COBBLE_LIT if ny < 0.2 else COBBLE_SHAD)
        # Turquoise water pool inside basin
        fill_ellipse(img, 24.0, 29.5, 15.0, 7.2, WATER_MID)
        fill_ellipse(img, 22.0, 28.5, 10.5, 4.5, WATER_LIT)
        # Animated concentric splash rings
        ring_r = 6.0 if f == 0 else 9.0
        for a_i in range(24):
            ang = (a_i / 24.0) * math.tau
            rx = int(round(24.0 + math.cos(ang) * ring_r))
            ry = int(round(29.5 + math.sin(ang) * (ring_r * 0.48)))
            set_px(img, rx, ry, WATER_GLINT if a_i % 2 == 0 else WATER_FOAM)

        # Central carved stone pedestal & top bowl
        fill_rect(img, 21, 17, 6, 13, COBBLE_MID)
        fill_rect(img, 21, 17, 2, 13, COBBLE_HI)
        fill_ellipse(img, 24.0, 18.0, 7.5, 3.5, COBBLE_LIT)
        fill_ellipse(img, 24.0, 17.5, 5.5, 2.2, WATER_LIT)
        # Golden finial spout
        fill_rect(img, 23, 12, 2, 5, GOLD_MID)
        set_px(img, 23, 12, GOLD_HI)

        # Water plume & falling arcs (animated between f=0 and f=1)
        plume_h = 8 if f == 0 else 7
        for py in range(11 - plume_h, 13):
            set_px(img, 23, py, WATER_FOAM if py < 9 else WATER_GLINT)
            set_px(img, 24, py, WATER_GLINT)
        set_px(img, 22, 11 - plume_h + f, WATER_FOAM)
        set_px(img, 25, 11 - plume_h + (1 - f), WATER_FOAM)

        for side in (-1, 1):
            for step in range(1, 7):
                ax = 24 + side * (step + (f if step > 3 else 0))
                ay = int(round(14 + step * step * 0.36 + (1 - f) * 0.5))
                set_px(img, ax, ay, WATER_FOAM if step % 2 == f else WATER_GLINT)
                # Splash droplet in basin
                if step == 6:
                    set_px(img, ax + side, 28 + f, WATER_FOAM)

        frames.append(add_outline(img, OUTLINE))
    return frames


def make_signpost() -> np.ndarray:
    img = new_canvas(24, 32)
    fill_ellipse(img, 12.0, 29.0, 5.0, 2.0, SHADOW_GROUND)
    fill_rect(img, 11, 11, 2, 18, WOOD_SHAD)
    fill_rect(img, 11, 11, 1, 18, WOOD_MID)
    # Upper board pointing left
    fill_rect(img, 4, 12, 13, 4, WOOD_HI)
    fill_rect(img, 4, 15, 13, 1, WOOD_SHAD)
    set_px(img, 3, 13, WOOD_HI)
    set_px(img, 3, 14, WOOD_MID)
    # Lower board pointing right
    fill_rect(img, 8, 18, 12, 4, WOOD_MID)
    fill_rect(img, 8, 18, 12, 1, WOOD_HI)
    set_px(img, 20, 19, WOOD_HI)
    set_px(img, 20, 20, WOOD_MID)
    # Mossy base
    fill_rect(img, 9, 27, 6, 2, GRASS_LIT)
    return add_outline(img, OUTLINE)


def make_bench() -> np.ndarray:
    img = new_canvas(32, 24)
    fill_ellipse(img, 16.0, 20.5, 12.0, 3.0, SHADOW_GROUND)
    # Backrest planks
    fill_rect(img, 5, 7, 22, 3, WOOD_HI)
    fill_rect(img, 5, 11, 22, 2, WOOD_MID)
    # Seat planks
    fill_rect(img, 4, 14, 24, 3, WOOD_HI)
    fill_rect(img, 4, 16, 24, 1, WOOD_SHAD)
    # Iron legs/arms
    for lx in (6, 24):
        fill_rect(img, lx, 6, 2, 14, IRON_DK)
        set_px(img, lx, 6, IRON_HI)
    return add_outline(img, OUTLINE)


def make_crates_barrels() -> np.ndarray:
    img = new_canvas(32, 28)
    fill_ellipse(img, 16.0, 24.5, 12.0, 3.2, SHADOW_GROUND)
    # Wooden crate on right
    fill_rect(img, 15, 11, 12, 12, WOOD_MID)
    fill_rect(img, 15, 11, 12, 3, WOOD_HI)
    fill_rect(img, 15, 11, 2, 12, WOOD_HI)
    fill_rect(img, 25, 11, 2, 12, WOOD_SHAD)
    draw_line(img, 16, 14, 25, 22, WOOD_DARK)
    # Oak barrel on left
    fill_rect(img, 5, 12, 10, 12, WOOD_MID)
    fill_rect(img, 6, 10, 8, 3, WOOD_HI)
    fill_rect(img, 5, 14, 10, 2, IRON_MID)
    fill_rect(img, 5, 20, 10, 2, IRON_DK)
    fill_rect(img, 6, 12, 2, 11, WOOD_HI)
    # Small grain sack in front
    fill_ellipse(img, 14.0, 21.5, 4.0, 3.5, hx("#D7B98E"))
    fill_rect(img, 13, 18, 2, 2, hx("#B08D5E"))
    return add_outline(img, OUTLINE)


def make_cart_hay() -> np.ndarray:
    img = new_canvas(44, 32)
    fill_ellipse(img, 22.0, 28.5, 17.0, 3.5, SHADOW_GROUND)
    # Handles on left
    fill_rect(img, 4, 19, 8, 2, WOOD_SHAD)
    fill_rect(img, 4, 18, 8, 1, WOOD_HI)
    # Produce & bright flowers piled in wagon bed
    fill_ellipse(img, 24.0, 13.0, 11.0, 5.5, hx("#E2B652"))
    fill_ellipse(img, 22.0, 11.5, 8.0, 4.0, hx("#F7D469"))
    for fx, fy, c in [
        (18, 10, hx("#FF6A8A")),
        (24, 9, hx("#6AC4FF")),
        (29, 12, hx("#FFFDF2")),
        (21, 13, hx("#FF9436")),
    ]:
        set_px(img, fx, fy, c)
        set_px(img, fx + 1, fy, c)
    # Wooden wagon bed
    fill_rect(img, 11, 14, 26, 9, WOOD_MID)
    fill_rect(img, 11, 14, 26, 2, WOOD_HI)
    fill_rect(img, 11, 21, 26, 2, WOOD_DARK)
    # Spoked wheels
    for wx in (16, 32):
        fill_ellipse(img, wx, 24.0, 4.5, 4.5, WOOD_DARK)
        fill_ellipse(img, wx, 24.0, 3.2, 3.2, WOOD_MID)
        set_px(img, wx, 24, IRON_HI)
    return add_outline(img, OUTLINE)


def make_fence_h() -> np.ndarray:
    img = new_canvas(32, 24)
    fill_ellipse(img, 16.0, 20.5, 14.0, 2.2, SHADOW_GROUND)
    # Horizontal rails
    fill_rect(img, 0, 10, 32, 3, WOOD_HI)
    fill_rect(img, 0, 12, 32, 1, WOOD_SHAD)
    fill_rect(img, 0, 15, 32, 2, WOOD_MID)
    # Vertical posts
    for px in (2, 14, 26):
        fill_rect(img, px, 6, 4, 14, WOOD_MID)
        fill_rect(img, px, 6, 2, 14, WOOD_HI)
        fill_rect(img, px, 6, 4, 2, COBBLE_HI if px == 14 else WOOD_HI)
    return add_outline(img, OUTLINE)


def make_fence_v() -> np.ndarray:
    img = new_canvas(16, 32)
    fill_ellipse(img, 8.0, 29.0, 4.0, 2.2, SHADOW_GROUND)
    fill_rect(img, 6, 2, 4, 28, WOOD_MID)
    fill_rect(img, 6, 2, 2, 28, WOOD_HI)
    for py in (2, 14, 25):
        fill_rect(img, 5, py, 6, 5, WOOD_SHAD)
        fill_rect(img, 5, py, 3, 4, WOOD_HI)
    return add_outline(img, OUTLINE)


def make_rock_moss() -> np.ndarray:
    img = new_canvas(32, 24)
    fill_ellipse(img, 16.0, 20.0, 12.0, 3.2, SHADOW_GROUND)
    shade_top_left_cluster(img, 15.0, 14.0, 10.0, 6.5, COBBLE_HI, COBBLE_LIT, COBBLE_MID, COBBLE_SHAD, seed=9)
    shade_top_left_cluster(img, 21.0, 16.0, 6.0, 4.5, COBBLE_LIT, COBBLE_MID, COBBLE_SHAD, CURB_STONE, seed=10)
    # Moss cap on top-left
    shade_top_left_cluster(img, 12.0, 11.0, 5.0, 2.8, GRASS_HI, GRASS_LIT, GRASS_BASE, GRASS_SHAD, seed=11)
    draw_flower(img, 23, 19, hx("#FFE866"), hx("#D48528"))
    return add_outline(img, OUTLINE)


def make_waygate(active: bool) -> np.ndarray:
    img = new_canvas(96, 96)
    fill_ellipse(img, 48.0, 88.0, 36.0, 7.5, SHADOW_GROUND)
    # Stone dais steps
    fill_rect(img, 14, 78, 68, 10, COBBLE_MID)
    fill_rect(img, 14, 78, 68, 3, COBBLE_HI)
    fill_rect(img, 20, 73, 56, 6, COBBLE_LIT)

    # Outer pillar bases + archway arch
    for cx, cy, rx, ry in [(48, 44, 30, 32)]:
        for y in range(10, 78):
            for x in range(16, 80):
                dx = (x - cx) / rx
                dy = (y - cy) / ry
                d = math.hypot(dx, dy)
                if (0.58 <= d <= 1.0 and y <= 46) or (y > 46 and (18 <= x <= 30 or 66 <= x <= 78)):
                    lit = (x < 48 and y < 44) or (x <= 23) or (x <= 70 and y > 46)
                    col = COBBLE_HI if (lit and (x + y) % 5 != 0) else (COBBLE_LIT if lit else COBBLE_SHAD)
                    if (y % 9 == 0) or ((x + (y // 9) * 4) % 10 == 0):
                        col = COBBLE_MORTAR
                    set_px(img, x, y, col)

    # Keystone crest at top
    fill_rect(img, 42, 10, 12, 13, COBBLE_HI)
    fill_rect(img, 44, 12, 8, 9, GOLD_MID if active else COBBLE_MID)

    # Moss vines draped on top of arch
    for mx, my, r in [(27, 21, 5), (34, 15, 4), (62, 18, 5), (22, 58, 4), (72, 62, 4)]:
        shade_top_left_cluster(img, mx, my, r, r - 1, GRASS_HI, GRASS_LIT, GRASS_BASE, GRASS_SHAD, seed=mx)

    # Portal interior
    for y in range(28, 74):
        for x in range(30, 66):
            nx = (x - 48.0) / 17.5
            ny = (y - 48.0) / 24.5
            d = math.hypot(nx, ny) if y < 48 else max(abs(nx), (y - 73) / 100.0)
            if y >= 48 or d <= 1.0:
                if active:
                    swirl = math.sin(d * 9.0 + math.atan2(ny, nx) * 3.0)
                    if d < 0.28:
                        set_px(img, x, y, hx("#FFFDF2"))
                    elif swirl > 0.3:
                        set_px(img, x, y, WATER_FOAM if d < 0.6 else WATER_GLINT)
                    elif swirl > -0.3:
                        set_px(img, x, y, WATER_LIT)
                    else:
                        set_px(img, x, y, WATER_MID)
                else:
                    set_px(img, x, y, hx("#181C26") if (x + y) % 3 else hx("#222836"))

    # Flanking brazier pillars
    for bx in (12, 84):
        fill_rect(img, bx - 5, 58, 10, 22, COBBLE_MID)
        fill_rect(img, bx - 5, 58, 3, 22, COBBLE_HI)
        fill_rect(img, bx - 6, 54, 12, 5, IRON_MID)
        if active:
            fill_ellipse(img, bx, 50, 4.5, 5.5, hx("#FF8826"))
            fill_ellipse(img, bx, 51, 2.5, 3.5, GOLD_HI)
            set_px(img, bx, 44, GOLD_HI)
        else:
            fill_ellipse(img, bx, 53, 4.0, 2.0, IRON_DK)

    # Rune pips along pillars
    rune_col = WATER_FOAM if active else hx("#395E70")
    for ry in (36, 48, 60):
        fill_rect(img, 22, ry, 3, 4, rune_col)
        fill_rect(img, 71, ry, 3, 4, rune_col)

    return add_outline(img, OUTLINE)


# ---------------------------------------------------------------------------
# Preview Composite (2x mockup showing 10x8 sample + buildings!)
# ---------------------------------------------------------------------------
def build_preview(assets: Dict[str, np.ndarray], grass_tiles: List[np.ndarray], water_frames: List[np.ndarray]) -> None:
    cols_sub, rows_sub = 20, 16  # 10x8 full tiles = 640x512 native
    canvas = new_canvas(cols_sub * 32, rows_sub * 32)

    # Base meadow
    for sy in range(rows_sub):
        for sx in range(cols_sub):
            gi = int(h2d(sx, sy, 17) * len(grass_tiles)) % len(grass_tiles)
            blend_layer(canvas, grass_tiles[gi], sx * 32, sy * 32)

    # Brook along sy=13..14
    for sx in range(cols_sub):
        for sy in [13, 14]:
            blend_layer(canvas, water_frames[0], sx * 32, sy * 32)

    # Road network (crossroads around sx=9..10, sy=7..8 + connector spurs)
    road_set = set()
    for sy in range(rows_sub):
        road_set.add((9, sy))
        road_set.add((10, sy))
    for sx in range(cols_sub):
        road_set.add((sx, 7))
        road_set.add((sx, 8))
    for rx, ry in [(4, 6), (5, 6), (5, 7), (14, 6), (14, 7), (4, 9), (5, 9), (14, 9), (15, 9)]:
        road_set.add((rx, ry))

    sheet = assets["road_cobble_sheet.png"]
    for sx, sy in sorted(road_set):
        mask = 0
        if (sx, sy - 1) in road_set or sy == 0:
            mask |= 1
        if (sx + 1, sy) in road_set or sx == cols_sub - 1:
            mask |= 2
        if (sx, sy + 1) in road_set or sy == rows_sub - 1:
            mask |= 4
        if (sx - 1, sy) in road_set or sx == 0:
            mask |= 8
        cx = (mask % 4) * 32
        cy = (mask // 4) * 32
        tile = sheet[cy : cy + 32, cx : cx + 32]
        blend_layer(canvas, tile, sx * 32, sy * 32)

    # Central plaza & NS bridge
    blend_layer(canvas, assets["plaza_center.png"], 8 * 32, 6 * 32)
    blend_layer(canvas, assets["bridge_ns.png"], 9 * 32, 13 * 32)

    # Place buildings on yard pads
    placed_slots = [
        ("bakery_t3.png", 2, 1),
        ("church_t3.png", 6, 1),
        ("apothecary_t3.png", 1, 4),
        ("tavern_t3.png", 7, 1),
        ("market_t3.png", 7, 4),
        ("forge_t3.png", 2, 4),
    ]
    y_items: List[Tuple[float, np.ndarray, int, int]] = []
    for fname, tx, ty in placed_slots:
        blend_layer(canvas, assets["yard_pad.png"], tx * 64, ty * 64)
        p = SANCTUARY_DIR / fname
        if p.exists():
            bspr = read_png_rgba8(p)
            y_items.append(((ty + 1) * 64.0, bspr, tx * 64, ty * 64))

    # Fountain at center (5*64, 4*64)
    fnt = assets["fountain_0.png"]
    y_items.append((4 * 64.0 + 18.0, fnt, 5 * 64 - 24, 4 * 64 - 38))

    # Waygate at top road
    wg = assets["waygate_active.png"]
    y_items.append((86.0, wg, 5 * 64 - 48, -10))

    # Trees, lamps, props
    decor = [
        ("tree_blossom.png", 44, 62),
        ("tree_oak.png", 580, 72),
        ("tree_pine.png", 595, 190),
        ("tree_oak.png", 42, 412),
        ("tree_blossom.png", 560, 410),
        ("lamp_post.png", 274, 212),
        ("lamp_post.png", 366, 212),
        ("lamp_post.png", 274, 304),
        ("lamp_post.png", 366, 304),
        ("signpost.png", 272, 240),
        ("bench.png", 242, 250),
        ("cart_hay.png", 412, 246),
        ("crates_barrels.png", 198, 192),
        ("bush_flowers.png", 252, 214),
        ("bush_flowers.png", 388, 214),
        ("rock_moss.png", 120, 404),
    ]
    for fname, bx, by in decor:
        spr = assets[fname]
        sh, sw, _ = spr.shape
        y_items.append((float(by), spr, int(bx - sw // 2), int(by - sh)))

    for _, spr, x, y in sorted(y_items, key=lambda it: it[0]):
        blend_layer(canvas, spr, x, y)

    # Upscale 2x nearest-neighbor for crisp presentation
    up = np.repeat(np.repeat(canvas, 2, axis=0), 2, axis=1)
    write_png_rgba8(PREVIEW_PATH, up)


def main() -> None:
    ENV_DIR.mkdir(parents=True, exist_ok=True)
    assets: Dict[str, np.ndarray] = {}

    grass_tiles = make_grass_tiles()
    for i, t in enumerate(grass_tiles):
        name = f"grass_{i}.png"
        assets[name] = t
        write_png_rgba8(ENV_DIR / name, t)

    forest_tiles = make_forest_floor_tiles()
    for i, t in enumerate(forest_tiles):
        name = f"forest_floor_{i}.png"
        assets[name] = t
        write_png_rgba8(ENV_DIR / name, t)

    assets["road_cobble_sheet.png"] = make_road_cobble_sheet()
    assets["plaza_center.png"] = make_plaza_center()
    assets["yard_pad.png"] = make_yard_pad()

    water_frames = make_water_frames()
    for i, wf in enumerate(water_frames):
        assets[f"water_{i}.png"] = wf

    assets["bridge_ns.png"] = make_bridge_ns()
    assets["bridge_ew.png"] = make_bridge_ew()
    assets["tree_oak.png"] = make_tree_oak(blossom=False)
    assets["tree_blossom.png"] = make_tree_oak(blossom=True)
    assets["tree_pine.png"] = make_tree_pine()
    assets["bush_flowers.png"] = make_bush(flowers=True)
    assets["bush_green.png"] = make_bush(flowers=False)
    assets["lamp_post.png"] = make_lamp_post()

    fnt_frames = make_fountain_frames()
    for i, ff in enumerate(fnt_frames):
        assets[f"fountain_{i}.png"] = ff

    assets["signpost.png"] = make_signpost()
    assets["bench.png"] = make_bench()
    assets["crates_barrels.png"] = make_crates_barrels()
    assets["cart_hay.png"] = make_cart_hay()
    assets["fence_h.png"] = make_fence_h()
    assets["fence_v.png"] = make_fence_v()
    assets["rock_moss.png"] = make_rock_moss()
    assets["waygate_dormant.png"] = make_waygate(active=False)
    assets["waygate_active.png"] = make_waygate(active=True)

    for name, arr in assets.items():
        write_png_rgba8(ENV_DIR / name, arr)

    build_preview(assets, grass_tiles, water_frames)
    print(f"Generated {len(assets)} env sprites in {ENV_DIR}")
    print(f"Saved 2x preview to {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
