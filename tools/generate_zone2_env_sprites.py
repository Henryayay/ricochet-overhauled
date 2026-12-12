#!/usr/bin/env python3
"""
Ricochet Zero — Zone 2 Town (Tidehollow Courtyard) Environment & Prop Generator
Generates seamless 32x32 seafloor/moss tiles, 4-bit gap-free sandstone cobblestone
autotile (128x128), squared sandstone yard_pad (64x64), tide-compass plaza (128x128),
animated aqua coral fountain, 3-frame turquoise canal water, bridges, coral/ferns/ruin
columns/lamps/fences, and dormant + active sandstone Waygates into
art_production_kit/zone2_art_staging/town_env/.
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import Tuple

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "art_production_kit" / "zone2_art_staging" / "town_env"

RGBA = Tuple[int, int, int, int]


def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


OUTLINE = hx("#1D1820")
OUTLINE_SOFT = hx("#222B2B")

# Sunken courtyard turquoise-seafloor & moss lawn palette (matching user's town reference)
SEA_BASE = hx("#4B7C78")
SEA_LIT = hx("#5A8E89")
SEA_HI = hx("#6CA49C")
SEA_SHAD = hx("#3E6B68")
SEA_DEEP = hx("#315756")

# Deep outer sunken reef floor
REEF_BASE = hx("#284A4B")
REEF_SHAD = hx("#203D3F")
REEF_DEEP = hx("#172E30")
REEF_LIT = hx("#325A58")
REEF_MOSS = hx("#3F7356")

# Warm weathered sandstone cobblestone palette
SAND_HI = hx("#DED0AE")
SAND_LIT = hx("#C6B48F")
SAND_MID = hx("#A89673")
SAND_SHAD = hx("#827358")
SAND_MORTAR = hx("#524739")
CURB_STONE = hx("#6E604E")

# Coral, moss, water & gold accents
MOSS_HI = hx("#7BC25E")
MOSS_MID = hx("#4D873D")
MOSS_DK = hx("#2F5928")
CORAL_HI = hx("#FF9D8E")
CORAL_MID = hx("#DC5656")
CORAL_DK = hx("#8F2B32")
WATER_DEEP = hx("#1D5C5C")
WATER_MID = hx("#2B7D77")
WATER_LIT = hx("#3E9E93")
WATER_GLINT = hx("#75D1C1")
WATER_FOAM = hx("#C9F7EE")
GOLD_HI = hx("#FFE98A")
GOLD_MID = hx("#F0B43A")
GOLD_DK = hx("#9C661A")
WOOD_HI = hx("#B88252")
WOOD_MID = hx("#8A5B36")
WOOD_DK = hx("#54331C")
IRON_HI = hx("#7A8596")
IRON_MID = hx("#474F5E")
IRON_DK = hx("#262B36")


def new_canvas(w: int, h: int, fill: RGBA = (0, 0, 0, 0)) -> np.ndarray:
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    if fill != (0, 0, 0, 0):
        arr[:, :] = fill
    return arr


def set_px(img: np.ndarray, x: int, y: int, col: RGBA) -> None:
    h, w, _ = img.shape
    if 0 <= x < w and 0 <= y < h and col[3] > 0:
        if col[3] == 255:
            img[y, x] = col
        else:
            a = col[3] / 255.0
            da = img[y, x, 3] / 255.0
            oa = a + da * (1.0 - a)
            if oa > 0:
                for c in range(3):
                    img[y, x, c] = int(round((col[c] * a + img[y, x, c] * da * (1.0 - a)) / oa))
                img[y, x, 3] = int(round(oa * 255.0))


def blend_layer(dst: np.ndarray, src: np.ndarray, dx: int = 0, dy: int = 0) -> None:
    sh, sw, _ = src.shape
    dh, dw, _ = dst.shape
    x0, y0 = max(0, dx), max(0, dy)
    x1, y1 = min(dw, dx + sw), min(dh, dy + sh)
    if x0 >= x1 or y0 >= y1:
        return
    sp = src[y0 - dy:y1 - dy, x0 - dx:x1 - dx].astype(np.float32)
    dp = dst[y0:y1, x0:x1].astype(np.float32)
    sa, da = sp[:, :, 3:4] / 255.0, dp[:, :, 3:4] / 255.0
    oa = sa + da * (1.0 - sa)
    safe = np.where(oa > 1e-6, oa, 1.0)
    rgb = np.where(oa > 1e-6, (sp[:, :, :3] * sa + dp[:, :, :3] * da * (1.0 - sa)) / safe, 0.0)
    dst[y0:y1, x0:x1, :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    dst[y0:y1, x0:x1, 3:4] = np.clip(np.round(oa * 255.0), 0, 255).astype(np.uint8)


def fill_rect(img: np.ndarray, x: int, y: int, w: int, h: int, col: RGBA) -> None:
    for py in range(y, y + h):
        for px in range(x, x + w):
            set_px(img, px, py, col)


def fill_ellipse(img: np.ndarray, cx: float, cy: float, rx: float, ry: float, col: RGBA) -> None:
    h, w, _ = img.shape
    for py in range(max(0, int(cy - ry - 1)), min(h, int(cy + ry + 2))):
        for px in range(max(0, int(cx - rx - 1)), min(w, int(cx + rx + 2))):
            nx = (px + 0.5 - cx) / max(rx, 0.5)
            ny = (py + 0.5 - cy) / max(ry, 0.5)
            if nx * nx + ny * ny <= 1.0:
                set_px(img, px, py, col)


def add_outline(img: np.ndarray, col: RGBA = OUTLINE) -> np.ndarray:
    h, w, _ = img.shape
    out = img.copy()
    alpha = img[:, :, 3] >= 128
    for y in range(h):
        for x in range(w):
            if img[y, x, 3] < 40:
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                        out[y, x] = col
                        break
    return out


def h2d(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def write_png(path: Path, img: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    h, w, _ = img.shape
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(img[y].tobytes())
    comp = zlib.compress(bytes(raw), 9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", comp) + chunk(b"IEND", b""))


# 1. Seamless 32x32 Seafloor Terrain (identical border pixels -> zero seams!)
def make_seafloor_variants() -> None:
    for v in range(6):
        img = new_canvas(32, 32, SEA_BASE)
        for y in range(32):
            for x in range(32):
                # Border pixels x=0/31, y=0/31 share identical periodic ripple
                if x == 0 or x == 31 or y == 0 or y == 31:
                    col = SEA_LIT if ((x + y) % 7 == 0) else SEA_BASE
                    set_px(img, x, y, col)
                    continue
                r = h2d(x, y, 500 + v * 17)
                if r > 0.80:
                    set_px(img, x, y, SEA_LIT)
                elif r < 0.14:
                    set_px(img, x, y, SEA_SHAD)
        # Interior clusters strictly inside 2..29
        if v in (1, 3, 5):
            for bx, by in [(8 + v * 2, 10), (20, 22 - v)]:
                fill_ellipse(img, bx, by, 4.0, 2.5, SEA_SHAD)
                set_px(img, bx - 1, by - 1, MOSS_MID)
                set_px(img, bx, by - 2, MOSS_HI)
                if v == 5:
                    set_px(img, bx + 2, by, CORAL_HI)
        if v in (2, 4):
            set_px(img, 10, 14, SAND_LIT); set_px(img, 11, 14, SAND_SHAD)
            set_px(img, 22, 8, WATER_GLINT)
        write_png(OUT_DIR / f"grass_{v}.png", img)

    for v in range(3):
        img = new_canvas(32, 32, REEF_BASE)
        for y in range(32):
            for x in range(32):
                if x == 0 or x == 31 or y == 0 or y == 31:
                    set_px(img, x, y, REEF_SHAD if ((x * 3 + y) % 5 == 0) else REEF_BASE)
                    continue
                r = h2d(x, y, 900 + v * 31)
                if r > 0.78:
                    set_px(img, x, y, REEF_LIT)
                elif r < 0.18:
                    set_px(img, x, y, REEF_DEEP)
        for fx, fy in [(9 + v * 3, 12), (21, 20)]:
            set_px(img, fx, fy, REEF_MOSS); set_px(img, fx - 1, fy - 1, MOSS_MID); set_px(img, fx + 1, fy - 1, MOSS_HI)
        write_png(OUT_DIR / f"forest_floor_{v}.png", img)


# 2. Gap-Free 4-Bit Sandstone Cobblestone Autotile (128x128)
def make_sandstone_autotile() -> np.ndarray:
    sheet = new_canvas(128, 128)
    tones = [SAND_LIT, SAND_MID, SAND_SHAD, SAND_LIT, hx("#B6A37E")]
    pad = 4
    for mask in range(16):
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)
        tile = new_canvas(32, 32)
        rm = np.zeros((32, 32), dtype=bool)
        for y in range(32):
            for x in range(32):
                in_c = (pad <= x <= 31 - pad) and (pad <= y <= 31 - pad)
                in_n = has_n and (pad <= x <= 31 - pad) and (y < pad)
                in_s = has_s and (pad <= x <= 31 - pad) and (y > 31 - pad)
                in_w = has_w and (pad <= y <= 31 - pad) and (x < pad)
                in_e = has_e and (pad <= y <= 31 - pad) and (x > 31 - pad)
                in_nw = has_n and has_w and (x < pad) and (y < pad)
                in_ne = has_n and has_e and (x > 31 - pad) and (y < pad)
                in_sw = has_s and has_w and (x < pad) and (y > 31 - pad)
                in_se = has_s and has_e and (x > 31 - pad) and (y > 31 - pad)
                in_road = in_c or in_n or in_s or in_w or in_e or in_nw or in_ne or in_sw or in_se
                if in_road:
                    if (not has_n and not has_w) and (x - pad) + (y - pad) < 2:
                        in_road = False
                    if (not has_n and not has_e) and ((31 - pad) - x) + (y - pad) < 2:
                        in_road = False
                    if (not has_s and not has_w) and (x - pad) + ((31 - pad) - y) < 2:
                        in_road = False
                    if (not has_s and not has_e) and ((31 - pad) - x) + ((31 - pad) - y) < 2:
                        in_road = False
                rm[y, x] = in_road

        for y in range(32):
            for x in range(32):
                if rm[y, x]:
                    set_px(tile, x, y, SAND_MORTAR)
                else:
                    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = x + ox, y + oy
                        if 0 <= nx < 32 and 0 <= ny < 32 and rm[ny, nx]:
                            set_px(tile, x, y, CURB_STONE if h2d(x, y, 71) > 0.25 else SEA_DEEP)
                            break

        for ry in range(0, 32, 6):
            row_idx = ry // 6
            x_off = (row_idx % 2) * 4
            for rx in range(-x_off, 32, 8):
                hx_idx = (rx % 32) // 8
                sc = tones[int(h2d(hx_idx + 10, row_idx + 10, 333) * len(tones)) % len(tones)]
                for sy in range(ry + 1, min(32, ry + 5)):
                    for sx in range(max(0, rx + 1), min(32, rx + 7)):
                        if not rm[sy, sx]:
                            continue
                        if sy == ry + 1 or sx == rx + 1:
                            set_px(tile, sx, sy, SAND_HI if sc == SAND_LIT else SAND_LIT)
                        elif sy == ry + 4 or sx == rx + 6:
                            set_px(tile, sx, sy, SAND_SHAD)
                        else:
                            set_px(tile, sx, sy, sc)

        for y in range(1, 31):
            for x in range(1, 31):
                if rm[y, x] and (not rm[y - 1, x] or not rm[y, x - 1]):
                    set_px(tile, x, y, SAND_HI)

        blend_layer(sheet, tile, (mask % 4) * 32, (mask // 4) * 32)
    return sheet


# 3. Squared Sandstone Yard Pad (64x64) matching Road Brick Cadence (wide & shallow)
def make_yard_pad() -> np.ndarray:
    img = new_canvas(64, 64)
    tones = [SAND_LIT, SAND_MID, SAND_SHAD, SAND_LIT, hx("#B6A37E")]
    x0, x1, y0, y1 = 2, 61, 30, 62
    pm = np.zeros((64, 64), dtype=bool)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            pm[y, x] = True
    for y in range(max(0, y0 - 1), min(64, y1 + 2)):
        for x in range(max(0, x0 - 1), min(64, x1 + 2)):
            if pm[y, x]:
                set_px(img, x, y, SAND_MORTAR)
            else:
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < 64 and 0 <= ny < 64 and pm[ny, nx]:
                        set_px(img, x, y, CURB_STONE if h2d(x, y, 71) > 0.25 else SEA_DEEP)
                        break
    for ry in range(y0, y1 + 1, 6):
        row_idx = (ry - y0) // 6
        x_off = (row_idx % 2) * 4
        for rx in range(x0 - x_off, x1 + 1, 8):
            sc = tones[int(h2d(rx // 8 + 10, row_idx + 10, 444) * len(tones)) % len(tones)]
            for sy in range(ry + 1, min(y1 + 1, ry + 5)):
                for sx in range(max(x0, rx + 1), min(x1 + 1, rx + 7)):
                    if not pm[sy, sx]:
                        continue
                    if sy == ry + 1 or sx == rx + 1:
                        set_px(img, sx, sy, SAND_HI if sc == SAND_LIT else SAND_LIT)
                    elif sy == ry + 4 or sx == rx + 6:
                        set_px(img, sx, sy, SAND_SHAD)
                    else:
                        set_px(img, sx, sy, sc)
    # Soft contact shadow tucked under building footprint
    fill_ellipse(img, 32, 54, 22.0, 5.5, hx("#121A18", 85))
    return img


# 4. Central Tide-Compass Plaza (128x128) & Coral Aqua Fountain (64x64 x 2)
def make_plaza_and_fountain() -> None:
    plaza = new_canvas(128, 128)
    cx, cy = 63.5, 63.5
    for y in range(128):
        for x in range(128):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            dist, ang = math.hypot(dx, dy), math.atan2(dy, dx)
            in_card = (abs(dx) < 25.0 and dist < 63.0) or (abs(dy) < 25.0 and dist < 63.0)
            in_circ = dist <= 58.0
            if not (in_circ or in_card):
                if dist <= 60.0 or (abs(dx) < 27.0 and dist < 64.0) or (abs(dy) < 27.0 and dist < 64.0):
                    set_px(plaza, x, y, OUTLINE_SOFT if dist > 59.0 else SEA_DEEP)
                continue
            if dist > 54.5 and not in_card:
                set_px(plaza, x, y, SAND_HI if (dx + dy) < 0 else CURB_STONE)
            elif 34.0 <= dist <= 39.0:
                if abs(math.sin(ang * 4.0)) > 0.70:
                    set_px(plaza, x, y, WATER_GLINT if (dx + dy) < 0 else WATER_MID)
                else:
                    set_px(plaza, x, y, SAND_MID)
            elif dist < 24.0:
                set_px(plaza, x, y, WATER_GLINT if dist < 10.0 else (SAND_HI if (int(dist) % 3 == 0) else SAND_LIT))
            else:
                ring = int(dist / 7.0)
                seg = int(((ang + math.pi) / math.tau) * (12 + ring * 4))
                if abs(dist - ring * 7.0) < 0.85:
                    set_px(plaza, x, y, SAND_MORTAR)
                else:
                    col = [SAND_HI, SAND_LIT, SAND_MID][(ring * 7 + seg * 13) % 3]
                    set_px(plaza, x, y, col)
    write_png(OUT_DIR / "plaza_center.png", plaza)

    for frame in range(2):
        f = new_canvas(64, 64)
        fill_ellipse(f, 32, 46, 22.0, 12.0, hx("#142222", 100))
        fill_ellipse(f, 32, 42, 20.0, 11.0, SAND_SHAD)
        fill_ellipse(f, 31, 40, 19.0, 10.0, SAND_LIT)
        fill_ellipse(f, 32, 39, 15.0, 7.8, WATER_MID)
        fill_ellipse(f, 32, 39, 11.0, 5.5, WATER_GLINT if frame == 0 else WATER_LIT)
        # Coral tufts around basin rim
        for bx, by, col in [(17, 45, CORAL_MID), (46, 44, CORAL_HI), (22, 48, MOSS_HI), (42, 48, MOSS_MID)]:
            fill_ellipse(f, bx, by, 2.5, 2.0, col)
        # Central sandstone tier spout
        fill_rect(f, 28, 25, 8, 14, SAND_LIT)
        fill_rect(f, 33, 25, 3, 14, SAND_SHAD)
        fill_ellipse(f, 32, 25, 6.0, 3.0, SAND_HI)
        # Animated aqua fountain plumes
        plume_h = 8 if frame == 0 else 10
        fill_rect(f, 31, 24 - plume_h, 2, plume_h, WATER_FOAM)
        fill_ellipse(f, 26, 26 + frame, 2.2, 2.0, WATER_GLINT)
        fill_ellipse(f, 38, 27 - frame, 2.2, 2.0, WATER_GLINT)
        write_png(OUT_DIR / f"fountain_{frame}.png", add_outline(f))


# 5. Water (3 frames, serene Shan-Shui jade-turquoise ripples — zero noisy repeating blobs) & Moon-Bridges
def make_water_and_bridges() -> None:
    for f in range(3):
        w = new_canvas(32, 32, WATER_MID)
        for y in range(32):
            for x in range(32):
                sx = (x + f * 10) % 32
                w1 = math.sin(sx * (math.tau / 32.0) * 2.0 + math.sin(y * (math.tau / 32.0)) * 0.9)
                w2 = math.cos(y * (math.tau / 32.0) * 2.0 + sx * 0.2)
                v = w1 * 0.6 + w2 * 0.4
                if v > 0.72:
                    set_px(w, x, y, WATER_LIT)
                elif v < -0.58:
                    set_px(w, x, y, WATER_DEEP)
        for rx, ry in ((5, 7), (19, 16), (11, 25)):
            px_s = (rx + f * 10) % 32
            for dx in range(4):
                set_px(w, (px_s + dx) % 32, ry, WATER_GLINT if dx in (1, 2) else WATER_LIT)
            if f == 1:
                set_px(w, (px_s + 1) % 32, ry, WATER_FOAM)
        write_png(OUT_DIR / f"water_{f}.png", w)

    # NS & EW Arched White-Marble Chinese Moon-Bridges (64x64) with carved arched step shading
    MARBLE_HI = hx("#F0EAD8")
    MARBLE_MID = hx("#CFC6B0")
    MARBLE_SHAD = hx("#9C937E")
    b_ns = new_canvas(64, 64)
    fill_ellipse(b_ns, 32, 32, 24.0, 29.0, hx("#0F242C", 95))
    fill_rect(b_ns, 12, 2, 40, 60, MARBLE_MID)
    fill_rect(b_ns, 12, 2, 6, 60, MARBLE_HI); fill_rect(b_ns, 46, 2, 6, 60, MARBLE_SHAD)
    for ry in range(4, 60, 6):
        arch_lit = SAND_HI if (18 <= ry <= 42) else SAND_LIT
        fill_rect(b_ns, 18, ry, 28, 4, arch_lit if (ry // 6) % 2 == 0 else SAND_MID)
        fill_rect(b_ns, 18, ry + 4, 28, 2, SAND_MORTAR)
    for py_p in (6, 20, 36, 52):
        fill_rect(b_ns, 11, py_p, 6, 6, MARBLE_HI); fill_rect(b_ns, 47, py_p, 6, 6, MARBLE_MID)
        fill_rect(b_ns, 12, py_p + 1, 3, 3, CORAL_MID); fill_rect(b_ns, 49, py_p + 1, 3, 3, CORAL_MID)
    write_png(OUT_DIR / "bridge_ns.png", add_outline(b_ns))

    b_ew = new_canvas(64, 64)
    fill_ellipse(b_ew, 32, 32, 29.0, 24.0, hx("#0F242C", 95))
    # Sculpted curved stone moon-bridge profile (raised center arch!)
    for x in range(2, 62):
        arch_lift = int(round(math.sin(((x - 2) / 59.0) * math.pi) * 5.0))
        y_top = 14 - arch_lift
        fill_rect(b_ew, x, y_top, 1, 38, MARBLE_MID)
        fill_rect(b_ew, x, y_top, 1, 5, MARBLE_HI)
        fill_rect(b_ew, x, y_top + 33, 1, 5, MARBLE_SHAD)
        step_col = SAND_HI if ((x // 5) % 2 == 0 and 16 <= x <= 48) else (SAND_LIT if (x // 5) % 2 == 0 else SAND_MID)
        fill_rect(b_ew, x, y_top + 6, 1, 26, MARBLE_SHAD if (x % 5 == 4) else step_col)
    for px_p in (6, 20, 36, 52):
        lift = int(round(math.sin(((px_p - 2) / 59.0) * math.pi) * 5.0))
        fill_rect(b_ew, px_p, 12 - lift, 6, 6, MARBLE_HI); fill_rect(b_ew, px_p, 46 - lift, 6, 6, MARBLE_MID)
        fill_rect(b_ew, px_p + 1, 13 - lift, 3, 3, CORAL_MID); fill_rect(b_ew, px_p + 1, 47 - lift, 3, 3, CORAL_MID)
    write_png(OUT_DIR / "bridge_ew.png", add_outline(b_ew))


def draw_moss_cluster(img: np.ndarray, cx: int, cy: int, w: int, h: int, seed: int = 1) -> None:
    """Crisp pixel-dithered shaded moss tuft (no flat smooth ovals!)."""
    for dy in range(-h, h + 1):
        for dx in range(-w, w + 1):
            nx, ny = dx / max(w, 1), dy / max(h, 1)
            if nx * nx + ny * ny <= 0.85 + 0.3 * h2d(cx + dx, cy + dy, seed):
                if nx + ny < -0.25:
                    set_px(img, cx + dx, cy + dy, MOSS_HI)
                elif nx + ny < 0.35:
                    set_px(img, cx + dx, cy + dy, MOSS_MID)
                else:
                    set_px(img, cx + dx, cy + dy, MOSS_DK)


# 6. Y-Sorted Lush Chinese Shan-Shui Props & Mountain-Temple Paifang Waygates
def make_props_and_waygates() -> None:
    JADE_DARK = hx("#1D4B3D")
    JADE_MID = hx("#2E735E")
    JADE_HI = hx("#5DB892")
    PLASTER_HI = hx("#F2ECE0")
    PLASTER_SHAD = hx("#C9C0AE")
    TILE_DARK = hx("#2C3440")
    TILE_LIT = hx("#4B5769")

    # tree_oak -> Swaying Chinese Weeping Willow (64x64)
    p1 = new_canvas(64, 64)
    fill_ellipse(p1, 32, 57, 15.0, 5.0, hx("#112120", 95))
    fill_rect(p1, 29, 34, 6, 23, WOOD_MID); fill_rect(p1, 29, 34, 2, 23, WOOD_HI)
    draw_moss_cluster(p1, 32, 21, 15, 9, 10)
    # Cascading vertical willow curtains draping down!
    for wx in range(17, 48, 3):
        frond_len = 16 + int(h2d(wx, 5, 19) * 12)
        for dy in range(frond_len):
            col = MOSS_HI if (dy < 6 and wx < 32) else (MOSS_MID if dy < frond_len - 4 else MOSS_DK)
            set_px(p1, wx, 24 + dy, col)
            if dy % 3 == 0:
                set_px(p1, wx + 1, 24 + dy, MOSS_MID)
    write_png(OUT_DIR / "tree_oak.png", add_outline(p1))

    # tree_blossom -> Sculptural Peach/Plum Blossom Tree (64x64)
    p2 = new_canvas(64, 64)
    fill_ellipse(p2, 32, 57, 13.0, 4.5, hx("#112120", 95))
    fill_rect(p2, 30, 36, 5, 21, WOOD_DK); fill_rect(p2, 28, 30, 4, 9, WOOD_MID)
    for cx_c, cy_c, rad in [(32, 24, 10), (22, 28, 7), (42, 28, 7), (32, 17, 7)]:
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if dx * dx + dy * dy <= rad * rad * (0.78 + 0.35 * h2d(cx_c + dx, cy_c + dy, 77)):
                    col = CORAL_HI if (dx + dy < -2) else (CORAL_MID if (dx + dy < 3) else CORAL_DK)
                    set_px(p2, cx_c + dx, cy_c + dy, col)
    set_px(p2, 30, 21, GOLD_HI); set_px(p2, 35, 24, GOLD_HI)
    write_png(OUT_DIR / "tree_blossom.png", add_outline(p2))

    # tree_pine -> Jade Bamboo Grove Cluster (64x64)
    p3 = new_canvas(64, 64)
    fill_ellipse(p3, 32, 57, 13.0, 4.5, hx("#112120", 95))
    for bx, top_y in ((24, 14), (31, 9), (38, 17)):
        fill_rect(p3, bx, top_y, 4, 57 - top_y, MOSS_MID)
        fill_rect(p3, bx, top_y, 1, 57 - top_y, MOSS_HI)
        for jy in range(top_y + 4, 55, 7):
            fill_rect(p3, bx, jy, 4, 1, MOSS_DK)
        draw_moss_cluster(p3, bx + 2, top_y + 3, 6, 4, bx)
        draw_moss_cluster(p3, bx + 1, top_y + 11, 5, 3, bx + 9)
    write_png(OUT_DIR / "tree_pine.png", add_outline(p3))

    # Bushes -> Lotus & Reed Shore Clump / Pink Peony-Lotus Shrub (32x32)
    b1 = new_canvas(32, 32)
    fill_ellipse(b1, 16, 25, 10.0, 3.5, hx("#112120", 85))
    draw_moss_cluster(b1, 16, 19, 9, 6, 41)
    fill_rect(b1, 12, 11, 1, 6, MOSS_HI); fill_rect(b1, 19, 10, 1, 7, MOSS_HI)
    write_png(OUT_DIR / "bush_green.png", add_outline(b1))

    b2 = new_canvas(32, 32)
    fill_ellipse(b2, 16, 25, 10.0, 3.5, hx("#112120", 85))
    draw_moss_cluster(b2, 16, 20, 9, 5, 42)
    fill_rect(b2, 10, 13, 4, 4, CORAL_HI); fill_rect(b2, 19, 14, 4, 3, CORAL_MID); set_px(b2, 11, 14, GOLD_HI)
    write_png(OUT_DIR / "bush_flowers.png", add_outline(b2))

    # Carved Stone Pagoda Lantern (32x48)
    lp = new_canvas(32, 48)
    fill_ellipse(lp, 16, 44, 6.5, 2.5, hx("#112120", 95))
    fill_rect(lp, 12, 38, 8, 6, SAND_MID); fill_rect(lp, 14, 24, 4, 15, SAND_LIT)
    fill_rect(lp, 11, 15, 10, 9, SAND_LIT); fill_rect(lp, 13, 17, 6, 5, GOLD_HI)
    set_px(lp, 15, 19, WATER_FOAM)
    fill_rect(lp, 9, 12, 14, 3, JADE_MID); fill_rect(lp, 13, 9, 6, 3, JADE_HI)
    write_png(OUT_DIR / "lamp_post.png", add_outline(lp))

    # Carved Stone Garden Bench (32x32)
    bn = new_canvas(32, 32)
    fill_ellipse(bn, 16, 28, 11.0, 3.0, hx("#112120", 85))
    fill_rect(bn, 6, 17, 20, 5, PLASTER_HI); fill_rect(bn, 6, 22, 20, 3, SAND_SHAD); fill_rect(bn, 8, 24, 3, 4, SAND_MORTAR); fill_rect(bn, 21, 24, 3, 4, SAND_MORTAR)
    write_png(OUT_DIR / "bench.png", add_outline(bn))

    # Signpost (32x32)
    sg = new_canvas(32, 32)
    fill_ellipse(sg, 16, 28, 5.5, 2.5, hx("#112120", 85))
    fill_rect(sg, 15, 16, 2, 12, WOOD_DK); fill_rect(sg, 7, 10, 18, 8, WOOD_HI); fill_rect(sg, 9, 13, 14, 2, CORAL_MID)
    write_png(OUT_DIR / "signpost.png", add_outline(sg))

    # Lacquer Tea/Silk Cart (32x32)
    ct = new_canvas(32, 32)
    fill_ellipse(ct, 16, 26, 11.0, 3.0, hx("#112120", 85))
    fill_rect(ct, 6, 13, 20, 12, CORAL_MID); fill_rect(ct, 6, 13, 20, 4, GOLD_MID); fill_rect(ct, 14, 15, 4, 5, GOLD_HI)
    write_png(OUT_DIR / "cart_hay.png", add_outline(ct))

    # Porcelain Jar & Tea Crates (32x32)
    cb = new_canvas(32, 32)
    fill_ellipse(cb, 16, 26, 11.0, 3.0, hx("#112120", 85))
    fill_rect(cb, 6, 14, 10, 11, WOOD_MID); fill_rect(cb, 17, 13, 8, 12, PLASTER_HI); fill_rect(cb, 19, 10, 4, 3, WATER_MID)
    write_png(OUT_DIR / "crates_barrels.png", add_outline(cb))

    # Mossy Taihu Scholar's Rock (32x32)
    rk = new_canvas(32, 32)
    fill_ellipse(rk, 16, 23, 10.0, 5.5, SAND_SHAD); fill_ellipse(rk, 14, 17, 7.0, 6.0, PLASTER_SHAD)
    fill_ellipse(rk, 16, 18, 2.5, 2.5, SEA_DEEP)
    draw_moss_cluster(rk, 19, 15, 4, 3, 55)
    write_png(OUT_DIR / "rock_moss.png", add_outline(rk))

    # White-Plaster Jiangnan Courtyard Garden Walls with Grey Tile Coping (32x32)
    fh = new_canvas(32, 32)
    fill_rect(fh, 0, 26, 32, 3, hx("#112120", 80))
    fill_rect(fh, 0, 14, 32, 12, PLASTER_HI); fill_rect(fh, 0, 22, 32, 4, PLASTER_SHAD)
    fill_rect(fh, 0, 11, 32, 4, TILE_DARK); fill_rect(fh, 0, 11, 32, 1, TILE_LIT)
    # Circular Moon-Gate window hint at center!
    fill_ellipse(fh, 16, 20, 4.0, 4.0, SEA_DEEP)
    write_png(OUT_DIR / "fence_h.png", add_outline(fh))

    fv = new_canvas(32, 32)
    fill_ellipse(fv, 16, 29, 6.0, 2.5, hx("#112120", 80))
    fill_rect(fv, 12, 2, 8, 28, PLASTER_HI); fill_rect(fv, 11, 2, 10, 6, TILE_DARK)
    write_png(OUT_DIR / "fence_v.png", add_outline(fv))

    # Monumental Chinese Stone & Jade Paifang Waygate Archways (96x96)
    for active in (False, True):
        wg = new_canvas(96, 96)
        fill_ellipse(wg, 48, 86, 38.0, 8.0, hx("#101D1C", 110))
        fill_rect(wg, 12, 76, 72, 10, SAND_MID); fill_rect(wg, 12, 76, 72, 3, PLASTER_HI)
        # Twin vermilion & carved stone Paifang pillars
        for px_s in (18, 66):
            fill_rect(wg, px_s, 26, 12, 52, CORAL_MID if active else SAND_LIT)
            fill_rect(wg, px_s, 26, 4, 52, CORAL_HI if active else PLASTER_HI)
            fill_rect(wg, px_s - 2, 72, 16, 6, SAND_HI)
        # Upturned Chinese Jade-Tile Paifang Double Eaves!
        fill_rect(wg, 8, 22, 80, 9, JADE_DARK); fill_rect(wg, 10, 20, 76, 6, JADE_MID)
        fill_rect(wg, 4, 18, 8, 4, JADE_HI); fill_rect(wg, 84, 18, 8, 4, JADE_HI)
        fill_rect(wg, 24, 11, 48, 8, JADE_MID); fill_rect(wg, 20, 9, 6, 4, JADE_HI); fill_rect(wg, 70, 9, 6, 4, JADE_HI)
        fill_rect(wg, 36, 6, 24, 4, GOLD_MID)
        # Swirling portal & hanging vermilion lanterns
        if active:
            for r_s, col in [(17, WATER_DEEP), (13, WATER_MID), (9, WATER_GLINT), (5, WATER_FOAM)]:
                fill_ellipse(wg, 48, 52, r_s, r_s + 8, col)
            fill_rect(wg, 45, 38, 6, 38, WATER_FOAM)
            fill_rect(wg, 28, 73, 40, 4, PLASTER_HI)
            for lx in (14, 82):
                fill_rect(wg, lx - 2, 32, 4, 6, CORAL_HI); fill_rect(wg, lx - 1, 34, 2, 3, GOLD_HI)
        else:
            fill_rect(wg, 30, 31, 36, 45, IRON_DK)
            fill_rect(wg, 28, 73, 40, 4, SAND_MID)
        draw_moss_cluster(wg, 26, 18, 4, 2, 81); draw_moss_cluster(wg, 68, 18, 4, 2, 82)
        write_png(OUT_DIR / ("waygate_active.png" if active else "waygate_dormant.png"), add_outline(wg))


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    make_seafloor_variants()
    write_png(OUT_DIR / "road_cobble_sheet.png", make_sandstone_autotile())
    write_png(OUT_DIR / "yard_pad.png", make_yard_pad())
    make_plaza_and_fountain()
    make_water_and_bridges()
    make_props_and_waygates()
    print(f"Generated all Tidehollow Courtyard environment tiles & props in {OUT_DIR}")


if __name__ == "__main__":
    main()
