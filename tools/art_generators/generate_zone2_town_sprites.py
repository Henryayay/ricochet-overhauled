#!/usr/bin/env python3
"""
Ricochet Zero — Zone 2 Town (Tidehollow Courtyard) Building Generator
Generates 30 high-craft 64x64 RGBA8 pixel-art sprites (6 daily-life trades x T1..T5)
into art_production_kit/zone2_art_staging/town_buildings/.

Art rules:
- 2D top-down 3/4 orthogonal projection, fixed top-left light source
- Bottom-center pivot (footprint sits cleanly at y=58..60 on 64x64 squared yard_pad)
- Crisp #1D1820 warm dark pixel outline
- Unmistakable oversized rooftop emblem readable at 0.75x zoom
- Clear T1 -> T5 silhouette, footprint, detail, and ornamentation growth
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import Tuple

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "art_production_kit" / "zone2_art_staging" / "town_buildings"

RGBA = Tuple[int, int, int, int]


def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


OUTLINE = hx("#1D1820")
SAND_HI = hx("#E8DAB8")
SAND_LIT = hx("#CDBB93")
SAND_MID = hx("#AD9972")
SAND_SHAD = hx("#7E6E52")
SAND_DK = hx("#544936")

MOSS_HI = hx("#82C964")
MOSS_MID = hx("#4E8A3D")
MOSS_DK = hx("#2E5727")

TEAL_HI = hx("#7BF5EB")
TEAL_MID = hx("#2EBCC2")
TEAL_DK = hx("#176E7A")

CORAL_HI = hx("#FFA194")
CORAL_MID = hx("#DF5957")
CORAL_DK = hx("#912D32")

GOLD_HI = hx("#FFF199")
GOLD_MID = hx("#F0B83C")
GOLD_DK = hx("#9E681A")

WOOD_HI = hx("#CC8E56")
WOOD_MID = hx("#996236")
WOOD_DK = hx("#5C371D")

SLATE_HI = hx("#7A88A8")
SLATE_MID = hx("#4B5570")
SLATE_DK = hx("#282E40")

VIOLET_HI = hx("#D69EFF")
VIOLET_MID = hx("#8B4EC7")
VIOLET_DK = hx("#4B2378")

CREAM = hx("#F7EED6")
WARM_WIN = hx("#FFE37D")
WARM_WIN_DK = hx("#E0932B")
AQUA_WIN = hx("#94FFF9")
WHITE = hx("#FFFBF0")


def canvas(w: int = 64, h: int = 64) -> np.ndarray:
    return np.zeros((h, w, 4), dtype=np.uint8)


def px(img: np.ndarray, x: int, y: int, col: RGBA) -> None:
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


def rect(img: np.ndarray, x: int, y: int, w: int, h: int, col: RGBA) -> None:
    for py in range(y, y + h):
        for pxx in range(x, x + w):
            px(img, pxx, py, col)


def line(img: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: RGBA) -> None:
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        px(img, x0, y0, col)
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def ellipse(img: np.ndarray, cx: float, cy: float, rx: float, ry: float, col: RGBA) -> None:
    for py in range(max(0, int(cy - ry - 1)), min(img.shape[0], int(cy + ry + 2))):
        for pxx in range(max(0, int(cx - rx - 1)), min(img.shape[1], int(cx + rx + 2))):
            nx = (pxx + 0.5 - cx) / max(rx, 0.5)
            ny = (py + 0.5 - cy) / max(ry, 0.5)
            if nx * nx + ny * ny <= 1.0:
                px(img, pxx, py, col)


def add_outline(img: np.ndarray, col: RGBA = OUTLINE) -> np.ndarray:
    h, w, _ = img.shape
    out = img.copy()
    alpha = img[:, :, 3] >= 160
    for y in range(h):
        for x in range(w):
            if img[y, x, 3] < 40:
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                        out[y, x] = col
                        break
    return out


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


def draw_stone_base(
    img: np.ndarray,
    x: int,
    y: int,
    w: int,
    h: int,
    wall_hi: RGBA,
    wall_mid: RGBA,
    wall_shad: RGBA,
    trim: RGBA,
) -> None:
    # Stone plinth & contact rim at y+h-2..y+h
    rect(img, x, y + h - 3, w, 3, SAND_DK)
    rect(img, x + 1, y + h - 3, w // 2, 2, SAND_SHAD)
    # Main facade with top-left illumination
    rect(img, x, y, w, h - 3, wall_mid)
    rect(img, x, y, w // 3, h - 3, wall_hi)
    rect(img, x + w - max(3, w // 4), y, max(3, w // 4), h - 3, wall_shad)
    # Stone horizontal mortar & trim beam
    rect(img, x, y, w, 2, trim)
    for bx in range(x + 3, x + w - 3, 6):
        px(img, bx, y + (h // 2), SAND_DK)


def draw_pitched_roof(
    img: np.ndarray,
    x: int,
    y: int,
    w: int,
    h: int,
    c_hi: RGBA,
    c_mid: RGBA,
    c_shad: RGBA,
    ridge: RGBA,
    overhang: int = 2,
) -> None:
    for row in range(h):
        t = row / max(1, h - 1)
        inset = int(round((1.0 - t) * overhang))
        rx = x + inset
        rw = w - inset * 2
        for dx in range(rw):
            px_x = rx + dx
            # Top-left light ramp + subtle shingle cadence
            shingle = ((row // 3) + (dx // 4)) % 2 == 0
            if dx < rw * 0.35:
                col = c_hi if shingle else c_mid
            elif dx < rw * 0.72:
                col = c_mid
            else:
                col = c_shad
            px(img, px_x, y + row, col)
    rect(img, x + overhang, y, w - overhang * 2, 2, ridge)
    rect(img, x, y + h - 1, w, 1, OUTLINE)


def draw_door_and_windows(
    img: np.ndarray,
    cx: int,
    base_y: int,
    w_span: int,
    win_col: RGBA,
    door_col: RGBA = WOOD_DK,
    tier: int = 1,
) -> None:
    # Arched doorway
    rect(img, cx - 3, base_y - 9, 6, 9, SAND_DK)
    rect(img, cx - 2, base_y - 8, 4, 8, door_col)
    px(img, cx - 1, base_y - 6, win_col)
    px(img, cx, base_y - 6, win_col)
    # Windows at T2+
    if tier >= 2 and w_span >= 24:
        for side in (-1, 1):
            wx = cx + side * (w_span // 3)
            rect(img, wx - 2, base_y - 9, 4, 5, SAND_DK)
            rect(img, wx - 1, base_y - 8, 2, 3, win_col)
            if tier >= 3:
                # Tiny coral/moss planter under window
                rect(img, wx - 3, base_y - 3, 6, 2, WOOD_MID)
                px(img, wx - 2, base_y - 4, MOSS_HI)
                px(img, wx, base_y - 4, CORAL_HI)
                px(img, wx + 2, base_y - 4, MOSS_MID)


def build_reef_mason(tier: int) -> np.ndarray:
    """Coral Mason: Sandstone & jade-tile workshop with bold chisel+mallet crest & T5 twin obelisks."""
    img = canvas()
    w = [24, 28, 34, 40, 44][tier - 1]
    fh = [13, 14, 15, 16, 17][tier - 1]
    rh = [11, 13, 15, 17, 19][tier - 1]
    x = 32 - w // 2
    by = 57
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 2:
        kx = x + w - 7
        rect(img, kx, ry - 7, 5, 10, SAND_SHAD)
        rect(img, kx, ry - 7, 2, 10, SAND_LIT)
        rect(img, kx - 1, ry - 8, 7, 2, TEAL_MID)
        ellipse(img, kx + 2, ry - 11, 2.5, 2.0, TEAL_HI)

    if tier >= 4:
        for side in (-1, 1):
            wx = (x - 4) if side < 0 else (x + w - 1)
            rect(img, wx, fy + 3, 5, fh - 3, SAND_SHAD if side > 0 else SAND_LIT)
            rect(img, wx, fy + 1, 5, 2, JADE_MID())
    if tier == 5:
        # T5 Landmark: Twin glowing aqua sandstone obelisks & gilded front archway
        for ox in (x - 5, x + w):
            rect(img, ox, ry - 2, 5, fh + rh, SAND_LIT if ox < 32 else SAND_SHAD)
            rect(img, ox + 1, ry - 6, 3, 4, TEAL_HI)
            px(img, ox + 2, ry - 7, WHITE)

    draw_stone_base(img, x, fy, w, fh, SAND_HI, SAND_LIT, SAND_SHAD, GOLD_MID if tier == 5 else SAND_DK)
    draw_door_and_windows(img, 32, by - 2, w, AQUA_WIN, WOOD_DK, tier)
    draw_pitched_roof(img, x - 2, ry, w + 4, rh, JADE_HI(), JADE_MID(), JADE_DK(), GOLD_HI if tier == 5 else TEAL_MID)

    # Bold oversized rooftop emblem: Crossed Golden Mason Mallet & Glowing Aqua Chisel
    ey = ry + rh // 2 - 1
    line(img, 24, ey - 3, 33, ey + 4, WOOD_HI)
    rect(img, 21, ey - 5, 7, 4, GOLD_MID); rect(img, 22, ey - 5, 3, 2, GOLD_HI)
    line(img, 27, ey + 5, 39, ey - 4, TEAL_MID)
    line(img, 29, ey + 4, 39, ey - 4, TEAL_HI)
    px(img, 40, ey - 4, WHITE)
    return add_outline(img)


def JADE_HI() -> RGBA:
    return hx("#59B8A3")


def JADE_MID() -> RGBA:
    return hx("#2B7D72")


def JADE_DK() -> RGBA:
    return hx("#174A46")


def build_kelp_bakery(tier: int) -> np.ndarray:
    """Kelp Kitchen: Warm ochre-coral bakehouse with steaming turquoise cauldron & golden shell-loaf."""
    img = canvas()
    w = [24, 28, 34, 40, 46][tier - 1]
    fh = [13, 15, 16, 17, 18][tier - 1]
    rh = [11, 13, 15, 16, 18][tier - 1]
    x = 32 - w // 2
    by = 58
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 3:
        # Twin smoke chimneys
        for cx_c in (x + 5, x + w - 9):
            rect(img, cx_c, ry - 6, 4, 8, CORAL_MID)
            rect(img, cx_c - 1, ry - 7, 6, 2, SAND_LIT)
            ellipse(img, cx_c + 1, ry - 10, 2.2, 1.8, CREAM)

    if tier >= 4:
        # Coral-and-cream side awnings
        for side in (-1, 1):
            ax = (x - 4) if side < 0 else (x + w - 1)
            rect(img, ax, fy + 4, 5, 10, CORAL_MID if side < 0 else CORAL_DK)
            px(img, ax + 1, fy + 5, CREAM); px(img, ax + 3, fy + 5, CREAM)
    if tier == 5:
        # T5 Landmark: Tall gilded belfry dormer & fluttering royal coral-gold banners
        rect(img, 26, ry - 5, 12, 6, GOLD_MID); rect(img, 28, ry - 7, 8, 3, GOLD_HI)
        for bx in (x - 5, x + w + 2):
            rect(img, bx, fy - 7, 3, 9, CORAL_HI); px(img, bx + 1, fy - 8, GOLD_HI)

    draw_stone_base(img, x, fy, w, fh, CREAM, SAND_HI, SAND_MID, WOOD_MID)
    draw_door_and_windows(img, 32, by - 2, w, WARM_WIN, WOOD_MID, tier)
    # Striped bakery awning above door at T2+
    if tier >= 2:
        for ax in range(25, 40, 2):
            rect(img, ax, fy + 4, 1, 3, CORAL_MID if (ax % 4 == 1) else CREAM)
    draw_pitched_roof(img, x - 2, ry, w + 4, rh, CORAL_HI, CORAL_MID, CORAL_DK, GOLD_MID)

    # Oversized rooftop emblem: Steaming Turquoise Cauldron + Golden Shell-Loaf!
    ey = ry + rh // 2 - 1
    ellipse(img, 29, ey + 2, 5.0, 4.0, TEAL_DK)
    ellipse(img, 29, ey, 4.5, 2.2, TEAL_HI)
    px(img, 28, ey - 4, WHITE); px(img, 30, ey - 6, CREAM)
    ellipse(img, 36, ey + 1, 5.2, 3.6, GOLD_MID)
    ellipse(img, 35, ey, 3.5, 2.0, GOLD_HI)
    return add_outline(img)


def build_tide_shrine(tier: int) -> np.ndarray:
    """Tide-Bell Shrine: Tall sandstone & teal-domed bell temple with giant hanging bronze bell."""
    img = canvas()
    w = [22, 26, 30, 36, 42][tier - 1]
    fh = [15, 16, 17, 18, 19][tier - 1]
    rh = [13, 15, 17, 19, 21][tier - 1]
    x = 32 - w // 2
    by = 58
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 4:
        # Twin flanking temple spires
        for sx in (x - 4, x + w - 2):
            rect(img, sx, fy - 4, 6, fh + 2, SAND_LIT if sx < 32 else SAND_SHAD)
            rect(img, sx + 1, fy - 9, 4, 5, TEAL_MID)
            px(img, sx + 2, fy - 11, GOLD_HI)
    if tier == 5:
        # T5 Landmark: Tall golden spire cupola crowning the roof + aqua rose window
        rect(img, 29, ry - 9, 6, 10, GOLD_MID); rect(img, 31, ry - 13, 2, 5, GOLD_HI)
        px(img, 32, ry - 14, WHITE)

    draw_stone_base(img, x, fy, w, fh, SAND_HI, SAND_LIT, SAND_SHAD, GOLD_DK)
    draw_door_and_windows(img, 32, by - 2, w, AQUA_WIN, TEAL_DK, tier)
    # Stepped spire roof
    draw_pitched_roof(img, x - 1, ry, w + 2, rh, TEAL_HI, TEAL_MID, TEAL_DK, GOLD_HI, overhang=4)

    # Oversized rooftop emblem: Hanging Golden Bronze Temple Bell + Aqua Conch glints
    ey = ry + rh // 2 - 1
    ellipse(img, 32, ey - 3, 5.0, 4.5, GOLD_MID)
    rect(img, 26, ey - 1, 12, 5, GOLD_MID)
    rect(img, 27, ey - 2, 4, 5, GOLD_HI)
    rect(img, 25, ey + 3, 14, 2, GOLD_DK)
    ellipse(img, 32, ey + 5, 2.2, 2.0, TEAL_HI)
    if tier >= 3:
        px(img, 24, ey - 2, AQUA_WIN); px(img, 40, ey - 2, AQUA_WIN)
    return add_outline(img)


def build_diver_tavern(tier: int) -> np.ndarray:
    """Diver's Lodge: Cozy driftwood & sandstone inn with giant brass diving-bell lantern."""
    img = canvas()
    w = [24, 28, 34, 40, 46][tier - 1]
    fh = [14, 15, 16, 17, 18][tier - 1]
    rh = [11, 13, 14, 16, 17][tier - 1]
    x = 32 - w // 2
    by = 58
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 3:
        # Timber side porch & barrel patio
        rect(img, x - 4, by - 8, 5, 6, WOOD_MID)
        rect(img, x + w - 1, by - 8, 5, 6, WOOD_DK)
        px(img, x - 3, by - 9, GOLD_MID); px(img, x + w + 1, by - 9, GOLD_MID)
    if tier == 5:
        # T5 Landmark: Twin brass beacon towers + festive upper ridge lanterns
        for lx in (x - 4, x + w - 1):
            rect(img, lx, ry + 1, 5, 12, WOOD_MID)
            rect(img, lx + 1, ry - 3, 3, 4, WARM_WIN); px(img, lx + 2, ry - 2, WHITE)

    draw_stone_base(img, x, fy, w, fh, WOOD_HI, WOOD_MID, WOOD_DK, SAND_LIT)
    draw_door_and_windows(img, 32, by - 2, w, WARM_WIN, WOOD_DK, tier)
    draw_pitched_roof(img, x - 2, ry, w + 4, rh, SLATE_HI, SLATE_MID, SLATE_DK, GOLD_MID)

    # Oversized rooftop emblem: Crossed Harpoons + Glowing Brass Diving-Bell Lantern
    ey = ry + rh // 2 - 1
    line(img, 23, ey + 4, 41, ey - 4, GOLD_DK)
    line(img, 23, ey - 4, 41, ey + 4, GOLD_DK)
    ellipse(img, 32, ey, 5.5, 5.5, GOLD_MID)
    ellipse(img, 31, ey - 1, 3.8, 3.8, GOLD_HI)
    ellipse(img, 32, ey, 2.2, 2.2, WARM_WIN)
    px(img, 32, ey, WHITE)
    return add_outline(img)


def build_pearl_alchemist(tier: int) -> np.ndarray:
    """Pearl Apothecary: Indigo-slate conservatory with giant glowing sea-glass flask & pearl."""
    img = canvas()
    w = [24, 28, 34, 40, 44][tier - 1]
    fh = [14, 15, 16, 17, 18][tier - 1]
    rh = [12, 13, 15, 17, 19][tier - 1]
    x = 32 - w // 2
    by = 58
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 4:
        # Sea-glass greenhouse side domes
        for sx in (x - 4, x + w - 2):
            ellipse(img, sx + 3, fy + 4, 4.5, 5.5, TEAL_MID)
            ellipse(img, sx + 2, fy + 3, 2.5, 3.0, AQUA_WIN)
    if tier == 5:
        # T5 Landmark: Tall glowing crystal conservatory dome + orbiting pearls
        ellipse(img, 32, ry - 2, 8.0, 5.0, TEAL_MID); ellipse(img, 31, ry - 3, 4.5, 3.0, AQUA_WIN)
        px(img, 20, ry + 2, WHITE); px(img, 44, ry + 2, WHITE)

    draw_stone_base(img, x, fy, w, fh, SLATE_HI, SLATE_MID, SLATE_DK, VIOLET_MID)
    draw_door_and_windows(img, 32, by - 2, w, AQUA_WIN, VIOLET_DK, tier)
    draw_pitched_roof(img, x - 2, ry, w + 4, rh, VIOLET_HI, VIOLET_MID, VIOLET_DK, TEAL_HI, overhang=3)

    # Oversized rooftop emblem: Glowing Sea-Glass Flask + Iridescent Pearl
    ey = ry + rh // 2
    ellipse(img, 32, ey + 2, 5.5, 5.0, TEAL_MID)
    ellipse(img, 31, ey + 1, 3.5, 3.2, TEAL_HI)
    rect(img, 30, ey - 6, 4, 4, SAND_HI)
    rect(img, 29, ey - 7, 6, 2, GOLD_HI)
    ellipse(img, 37, ey + 2, 3.2, 3.2, WHITE)
    px(img, 36, ey + 1, AQUA_WIN)
    return add_outline(img)


def build_dredger_market(tier: int) -> np.ndarray:
    """Dredger's Exchange: Coral-and-cream striped bazaar with golden pearl balance scales."""
    img = canvas()
    w = [24, 28, 34, 40, 44][tier - 1]
    fh = [13, 14, 15, 16, 17][tier - 1]
    rh = [10, 12, 14, 15, 17][tier - 1]
    x = 32 - w // 2
    by = 58
    fy = by - fh
    ry = fy - rh + 2

    if tier >= 3:
        # Side merchant display stalls & crates
        rect(img, x - 4, by - 9, 5, 7, WOOD_MID)
        rect(img, x + w - 1, by - 9, 5, 7, WOOD_MID)
        px(img, x - 3, by - 10, TEAL_HI); px(img, x + w + 1, by - 10, GOLD_HI)
    if tier == 5:
        # T5 Landmark: Ornate gilded grand bazaar cupola & flanking coral pennants
        ellipse(img, 32, ry - 2, 9.0, 4.5, GOLD_MID); ellipse(img, 31, ry - 3, 5.0, 2.5, GOLD_HI)
        for bx in (x - 4, x + w + 1):
            rect(img, bx, fy - 6, 3, 8, CORAL_HI); px(img, bx + 1, fy - 7, GOLD_HI)

    draw_stone_base(img, x, fy, w, fh, SAND_HI, SAND_LIT, SAND_SHAD, CORAL_MID)
    draw_door_and_windows(img, 32, by - 2, w, WARM_WIN, WOOD_MID, tier)

    # Striped bazaar roof canopy
    for row in range(rh):
        t = row / max(1, rh - 1)
        inset = int(round((1.0 - t) * 2))
        rx = x - 2 + inset
        rw = w + 4 - inset * 2
        for dx in range(rw):
            stripe = ((dx // 4) % 2 == 0)
            if stripe:
                col = CORAL_HI if dx < rw * 0.4 else (CORAL_MID if dx < rw * 0.75 else CORAL_DK)
            else:
                col = WHITE if dx < rw * 0.4 else (CREAM if dx < rw * 0.75 else SAND_MID)
            px(img, rx + dx, ry + row, col)
    rect(img, x, ry, w, 2, GOLD_HI)
    rect(img, x - 2, ry + rh - 1, w + 4, 1, OUTLINE)

    # Oversized rooftop emblem: Golden Balance Scales holding glowing Pearls
    ey = ry + rh // 2 - 1
    rect(img, 31, ey - 4, 2, 9, GOLD_HI)
    rect(img, 24, ey - 3, 16, 2, GOLD_MID)
    line(img, 25, ey - 2, 23, ey + 3, GOLD_HI)
    line(img, 25, ey - 2, 27, ey + 3, GOLD_HI)
    line(img, 39, ey - 2, 37, ey + 3, GOLD_HI)
    line(img, 39, ey - 2, 41, ey + 3, GOLD_HI)
    rect(img, 22, ey + 3, 6, 2, GOLD_DK); rect(img, 36, ey + 3, 6, 2, GOLD_DK)
    px(img, 24, ey + 2, AQUA_WIN); px(img, 38, ey + 2, WHITE)
    return add_outline(img)


BUILDERS = {
    "reef_mason": build_reef_mason,
    "kelp_bakery": build_kelp_bakery,
    "tide_shrine": build_tide_shrine,
    "diver_tavern": build_diver_tavern,
    "pearl_alchemist": build_pearl_alchemist,
    "dredger_market": build_dredger_market,
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    count = 0
    for btype, fn in BUILDERS.items():
        for tier in range(1, 6):
            img = fn(tier)
            out_path = OUT_DIR / f"{btype}_t{tier}.png"
            write_png(out_path, img)
            count += 1
    print(f"Generated {count} Tidehollow Courtyard buildings (64x64) in {OUT_DIR}")


if __name__ == "__main__":
    main()
