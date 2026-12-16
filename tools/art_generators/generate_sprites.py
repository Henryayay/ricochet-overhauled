#!/usr/bin/env python3
"""
Ricochet Zero — Procedural 2D Pixel-Art Asset Generator
Style: Anime-like, Fantasy Dungeon, Detailed Pixel Art, Oddly Cute
Zero external dependencies (pure Python 3 stdlib: struct + zlib PNG writer/verifier).

Generates all sprite sheets, pickups, projectiles, tiles, and 24x24 trait/fusion icons
under `assets/sprites/` with #0B0D14 1px dark outlines, expressive glossy anime eyes,
rim lighting, and strict color separation.
"""

from __future__ import annotations

import math
import os
import struct
import sys
import zlib
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

RGBA = Tuple[int, int, int, int]

# ==============================================================================
# PURE-PYTHON RGBA PNG ENCODER & VERIFIER
# ==============================================================================

def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    chunk = chunk_type + data
    return struct.pack(">I", len(data)) + chunk + struct.pack(">I", zlib.crc32(chunk) & 0xFFFFFFFF)


def encode_png(width: int, height: int, pixels: bytearray) -> bytes:
    """Encode width*height*4 RGBA bytearray as a standard 8-bit RGBA PNG."""
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        start = y * stride
        raw.extend(pixels[start:start + stride])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )


def verify_png_file(path: Path) -> Tuple[int, int, int, int]:
    """Read & verify PNG header, CRC, decompress pixels, return (w, h, opaque_px, transparent_px)."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: invalid PNG signature")
    pos = 8
    w = h = 0
    idat_parts: List[bytes] = []
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        ctype = data[pos + 4:pos + 8]
        cdata = data[pos + 8:pos + 8 + length]
        crc = struct.unpack(">I", data[pos + 8 + length:pos + 12 + length])[0]
        calc_crc = zlib.crc32(ctype + cdata) & 0xFFFFFFFF
        if crc != calc_crc:
            raise ValueError(f"{path}: CRC mismatch in chunk {ctype!r}")
        if ctype == b"IHDR":
            w, h, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", cdata)
            if bit_depth != 8 or color_type != 6:
                raise ValueError(f"{path}: expected 8-bit RGBA, got depth={bit_depth} type={color_type}")
        elif ctype == b"IDAT":
            idat_parts.append(cdata)
        elif ctype == b"IEND":
            break
        pos += 12 + length
    raw = zlib.decompress(b"".join(idat_parts))
    expected_len = h * (1 + w * 4)
    if len(raw) != expected_len:
        raise ValueError(f"{path}: decompressed length {len(raw)} != {expected_len}")
    opaque = 0
    transparent = 0
    stride = 1 + w * 4
    for y in range(h):
        row_off = y * stride + 1
        for x in range(w):
            a = raw[row_off + x * 4 + 3]
            if a > 0:
                opaque += 1
            else:
                transparent += 1
    return w, h, opaque, transparent


# ==============================================================================
# COLOR & PALETTE HELPERS
# ==============================================================================

def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def lerp_col(c1: RGBA, c2: RGBA, t: float) -> RGBA:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        int(round(c1[3] + (c2[3] - c1[3]) * t)),
    )


def with_alpha(c: RGBA, a: int) -> RGBA:
    return (c[0], c[1], c[2], max(0, min(255, a)))


# Core Shared Palette — strict value & hue separation
OUTLINE     = hx("#0B0D14")
WHITE       = hx("#FFFFFF")
SOFT_WHITE  = hx("#F4F8FF")
CREAM       = hx("#FFF3DC")

# Dungeon Arena (desaturated deep slate / indigo)
DUNGEON_0   = hx("#141826")
DUNGEON_1   = hx("#1A2033")
DUNGEON_2   = hx("#222940")
DUNGEON_3   = hx("#2D3652")
WALL_BASE   = hx("#3C4663")
WALL_LIGHT  = hx("#536287")
WALL_DARK   = hx("#262E45")
MOSS_DARK   = hx("#23433D")
MOSS_MID    = hx("#35685A")
MOSS_LIGHT  = hx("#52997A")

# Hero: Kip (Vibrant Cyan + Sunlit Gold + Cute Anime)
KIP_CYAN_HI = hx("#8CF7FF")
KIP_CYAN    = hx("#22DBFF")
KIP_CYAN_SH = hx("#0C86B8")
KIP_CYAN_DK = hx("#084F78")
KIP_GOLD_HI = hx("#FFF294")
KIP_GOLD    = hx("#FFCB3B")
KIP_GOLD_SH = hx("#D6851A")
KIP_GOLD_DK = hx("#8C4B10")
KIP_HAIR_HI = hx("#4B5B94")
KIP_HAIR    = hx("#2C355E")
KIP_HAIR_DK = hx("#1B203D")
SKIN_HI     = hx("#FFE9D6")
SKIN_MID    = hx("#F7C7A8")
SKIN_SH     = hx("#D99B7C")
BLUSH       = hx("#FF8BA0")

# Hero: Bramble (Crimson + Burnished Brass + Furnace Flame)
BRAM_RED_HI = hx("#FF6B70")
BRAM_RED    = hx("#DE2F3E")
BRAM_RED_SH = hx("#9C182A")
BRAM_RED_DK = hx("#5E0E1C")
BRASS_HI    = hx("#FFE891")
BRASS_MID   = hx("#E6A93C")
BRASS_SH    = hx("#A6681B")
BRASS_DK    = hx("#63390E")
FLAME_CORE  = hx("#FFF7B2")
FLAME_MID   = hx("#FF9F29")
FLAME_HOT   = hx("#FF4D1F")
STEEL_HI    = hx("#B9C7DE")
STEEL_MID   = hx("#7B8BA6")
STEEL_SH    = hx("#4B5770")
STEEL_DK    = hx("#2C3447")

# Hero: Vesper (Violet + Moon White)
VESP_VIO_HI = hx("#CFA1FF")
VESP_VIO    = hx("#934FFF")
VESP_VIO_SH = hx("#5E27BD")
VESP_VIO_DK = hx("#361473")
VESP_CRM_HI = hx("#FFFFFF")
VESP_CRM    = hx("#F2E8FF")
VESP_CRM_SH = hx("#BFAED6")

# Hero: Volt (Amber + Arcane Teal)
VOLT_AMB_HI = hx("#FFE382")
VOLT_AMB    = hx("#F5A623")
VOLT_AMB_SH = hx("#B86814")
VOLT_AMB_DK = hx("#6E390B")
VOLT_TEL_HI = hx("#99FFF3")
VOLT_TEL    = hx("#1CE8D0")
VOLT_TEL_SH = hx("#0C9494")

# Enemy Bullets & Hazards (STRICTLY Hot Magenta & Crimson + White core)
HAZ_MAGENTA = hx("#FF2E7E")
HAZ_PINK    = hx("#FF7EB6")
HAZ_CRIMSON = hx("#FF3B30")
HAZ_DARK    = hx("#940E42")

# Enemy Specific Tones
BAT_HI      = hx("#B56BFF")
BAT_MID     = hx("#7B3BC4")
BAT_SH      = hx("#4B2082")
BAT_WING    = hx("#5D247A")
BAT_WING_IN = hx("#99388E")

SLIME_HI    = hx("#7EF2D2")
SLIME_MID   = hx("#36B8A6")
SLIME_SH    = hx("#1F7A7D")
SLIME_DK    = hx("#144D59")

ROYAL_HI    = hx("#A6A3FF")
ROYAL_MID   = hx("#635EE8")
ROYAL_SH    = hx("#3C35A6")
ROYAL_DK    = hx("#241F6B")

TOTEM_HI    = hx("#8A96B0")
TOTEM_MID   = hx("#5F6B85")
TOTEM_SH    = hx("#3F485E")
BRONZE_HI   = hx("#D9A86C")
BRONZE_MID  = hx("#A37340")
BRONZE_SH   = hx("#694624")

SHROOM_HI   = hx("#FF616E")
SHROOM_MID  = hx("#D9233E")
SHROOM_SH   = hx("#8F142B")
STEM_HI     = hx("#FFF4DE")
STEM_MID    = hx("#DFCFAF")
STEM_SH     = hx("#A89677")

WARDEN_HI   = hx("#7F8FB3")
WARDEN_MID  = hx("#546282")
WARDEN_SH   = hx("#343E57")
WARDEN_DK   = hx("#1E2538")
HEART_HI    = hx("#FFF9C4")
HEART_GOLD  = hx("#FFD54F")
HEART_AMB   = hx("#FF9800")

EMERALD_HI  = hx("#A3FFD6")
EMERALD_MID = hx("#2EE69B")
EMERALD_SH  = hx("#0F966A")

ICE_HI      = hx("#E3FBFF")
ICE_MID     = hx("#7CE8FF")
ICE_SH      = hx("#2CA8E0")
ICE_DK      = hx("#155C96")


# ==============================================================================
# PIXEL-ART CANVAS ENGINE
# ==============================================================================

class Canvas:
    def __init__(self, w: int, h: int, bg: RGBA = (0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)
        if bg != (0, 0, 0, 0):
            self.fill(bg)

    def copy(self) -> "Canvas":
        c = Canvas(self.w, self.h)
        c.buf[:] = self.buf
        return c

    def fill(self, col: RGBA) -> None:
        r, g, b, a = col
        row = bytes((r, g, b, a)) * self.w
        stride = self.w * 4
        for y in range(self.h):
            self.buf[y * stride:(y + 1) * stride] = row

    def get(self, x: int, y: int) -> RGBA:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            return (self.buf[i], self.buf[i + 1], self.buf[i + 2], self.buf[i + 3])
        return (0, 0, 0, 0)

    def px(self, x: int, y: int, col: RGBA) -> None:
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h:
            i = (iy * self.w + ix) * 4
            if col[3] == 255:
                self.buf[i] = col[0]
                self.buf[i + 1] = col[1]
                self.buf[i + 2] = col[2]
                self.buf[i + 3] = 255
            elif col[3] > 0:
                self.blend_px(ix, iy, col)

    def set_raw(self, x: int, y: int, col: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            self.buf[i] = col[0]
            self.buf[i + 1] = col[1]
            self.buf[i + 2] = col[2]
            self.buf[i + 3] = col[3]

    def blend_px(self, x: int, y: int, col: RGBA) -> None:
        ix, iy = int(round(x)), int(round(y))
        if not (0 <= ix < self.w and 0 <= iy < self.h):
            return
        sa = col[3] / 255.0
        if sa <= 0.0:
            return
        i = (iy * self.w + ix) * 4
        da = self.buf[i + 3] / 255.0
        out_a = sa + da * (1.0 - sa)
        if out_a <= 0.0:
            return
        r = (col[0] * sa + self.buf[i] * da * (1.0 - sa)) / out_a
        g = (col[1] * sa + self.buf[i + 1] * da * (1.0 - sa)) / out_a
        b = (col[2] * sa + self.buf[i + 2] * da * (1.0 - sa)) / out_a
        self.buf[i] = int(round(r))
        self.buf[i + 1] = int(round(g))
        self.buf[i + 2] = int(round(b))
        self.buf[i + 3] = int(round(out_a * 255))

    def rect(self, x0: int, y0: int, w: int, h: int, col: RGBA) -> None:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.px(x, y, col)

    def frame_rect(self, x0: int, y0: int, w: int, h: int, col: RGBA) -> None:
        for x in range(x0, x0 + w):
            self.px(x, y0, col)
            self.px(x, y0 + h - 1, col)
        for y in range(y0, y0 + h):
            self.px(x0, y, col)
            self.px(x0 + w - 1, y, col)

    def line(self, x0: float, y0: float, x1: float, y1: float, col: RGBA, thickness: int = 1) -> None:
        steps = max(1, int(math.ceil(max(abs(x1 - x0), abs(y1 - y0)) * 2)))
        for s in range(steps + 1):
            t = s / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            if thickness <= 1:
                self.px(x, y, col)
            else:
                r = (thickness - 1) / 2.0
                for dy in range(-int(math.ceil(r)), int(math.ceil(r)) + 1):
                    for dx in range(-int(math.ceil(r)), int(math.ceil(r)) + 1):
                        if dx * dx + dy * dy <= (r + 0.35) ** 2:
                            self.px(x + dx, y + dy, col)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col: RGBA) -> None:
        if rx <= 0 or ry <= 0:
            return
        x_min = max(0, int(math.floor(cx - rx - 1)))
        x_max = min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y_min = max(0, int(math.floor(cy - ry - 1)))
        y_max = min(self.h - 1, int(math.ceil(cy + ry + 1)))
        for y in range(y_min, y_max + 1):
            dy = (y + 0.5 - cy) / ry
            for x in range(x_min, x_max + 1):
                dx = (x + 0.5 - cx) / rx
                if dx * dx + dy * dy <= 1.0:
                    self.px(x, y, col)

    def shaded_ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        hi: RGBA,
        mid: RGBA,
        sh: RGBA,
        rim: Optional[RGBA] = None,
        light_dx: float = -0.35,
        light_dy: float = -0.45,
    ) -> None:
        """Draw a cel-shaded pixel-art ellipse with top-left highlight, crisp midtone, and shadow."""
        if rx <= 0 or ry <= 0:
            return
        x_min = max(0, int(math.floor(cx - rx - 1)))
        x_max = min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y_min = max(0, int(math.floor(cy - ry - 1)))
        y_max = min(self.h - 1, int(math.ceil(cy + ry + 1)))
        for y in range(y_min, y_max + 1):
            ny = (y + 0.5 - cy) / ry
            for x in range(x_min, x_max + 1):
                nx = (x + 0.5 - cx) / rx
                d2 = nx * nx + ny * ny
                if d2 <= 1.0:
                    nz = math.sqrt(max(0.0, 1.0 - d2))
                    # Directional cel-shading dot product
                    ndotl = nx * light_dx + ny * light_dy + nz * 0.72
                    if rim is not None and d2 > 0.70 and ny > 0.2:
                        col = rim
                    elif ndotl > 0.66:
                        col = hi
                    elif ndotl > 0.22:
                        col = mid
                    else:
                        col = sh
                    self.px(x, y, col)

    def circle(self, cx: float, cy: float, r: float, col: RGBA) -> None:
        self.ellipse(cx, cy, r, r, col)

    def glow(self, cx: float, cy: float, r: float, col: RGBA, max_alpha: int = 120) -> None:
        """Soft radial pixel glow (blend onto canvas)."""
        x_min = max(0, int(math.floor(cx - r)))
        x_max = min(self.w - 1, int(math.ceil(cx + r)))
        y_min = max(0, int(math.floor(cy - r)))
        y_max = min(self.h - 1, int(math.ceil(cy + r)))
        for y in range(y_min, y_max + 1):
            for x in range(x_min, x_max + 1):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) / max(r, 0.01)
                if d < 1.0:
                    a = int(round(((1.0 - d) ** 1.6) * max_alpha))
                    if a > 4:
                        self.blend_px(x, y, with_alpha(col, a))

    def poly(self, pts: Sequence[Tuple[float, float]], col: RGBA) -> None:
        """Scanline-filled polygon."""
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        y_min = max(0, int(math.floor(min(ys))))
        y_max = min(self.h - 1, int(math.ceil(max(ys))))
        n = len(pts)
        for y in range(y_min, y_max + 1):
            sy = y + 0.5
            xs: List[float] = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= sy < y2) or (y2 <= sy < y1):
                    t = (sy - y1) / (y2 - y1)
                    xs.append(x1 + t * (x2 - x1))
            xs.sort()
            for j in range(0, len(xs) - 1, 2):
                x_start = max(0, int(math.floor(xs[j])))
                x_end = min(self.w - 1, int(math.ceil(xs[j + 1] - 0.5)))
                for x in range(x_start, x_end + 1):
                    self.px(x, y, col)

    def stamp_grid(self, x0: int, y0: int, grid: Sequence[str], palette: Dict[str, RGBA]) -> None:
        for dy, row in enumerate(grid):
            for dx, ch in enumerate(row):
                if ch in palette:
                    self.px(x0 + dx, y0 + dy, palette[ch])

    def blit(self, src: "Canvas", dx: int, dy: int, flip_x: bool = False) -> None:
        for y in range(src.h):
            for x in range(src.w):
                sx = (src.w - 1 - x) if flip_x else x
                c = src.get(sx, y)
                if c[3] > 0:
                    self.px(dx + x, dy + y, c)

    def blit_behind(self, src: "Canvas", dx: int = 0, dy: int = 0) -> None:
        """Draw src pixels only where destination is transparent (or blend behind)."""
        for y in range(src.h):
            for x in range(src.w):
                sc = src.get(x, y)
                if sc[3] == 0:
                    continue
                tx, ty = dx + x, dy + y
                if 0 <= tx < self.w and 0 <= ty < self.h:
                    dc = self.get(tx, ty)
                    if dc[3] == 0:
                        self.set_raw(tx, ty, sc)
                    elif dc[3] < 255:
                        # composite dc OVER sc
                        da = dc[3] / 255.0
                        sa = sc[3] / 255.0
                        out_a = da + sa * (1.0 - da)
                        r = int(round((dc[0] * da + sc[0] * sa * (1.0 - da)) / out_a))
                        g = int(round((dc[1] * da + sc[1] * sa * (1.0 - da)) / out_a))
                        b = int(round((dc[2] * da + sc[2] * sa * (1.0 - da)) / out_a))
                        self.set_raw(tx, ty, (r, g, b, int(round(out_a * 255))))

    def apply_outline(self, outline_col: RGBA = OUTLINE, alpha_thresh: int = 180) -> None:
        """Add a crisp 1px dark 4-connected outline around opaque sprite pixels."""
        src = self.copy()
        for y in range(self.h):
            for x in range(self.w):
                if src.get(x, y)[3] >= alpha_thresh:
                    continue
                hit = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if src.get(nx, ny)[3] >= alpha_thresh:
                        hit = True
                        break
                if hit:
                    self.set_raw(x, y, outline_col)

    def scale_nearest(self, factor: int) -> "Canvas":
        out = Canvas(self.w * factor, self.h * factor)
        for y in range(self.h):
            for x in range(self.w):
                c = self.get(x, y)
                if c[3] > 0:
                    for dy in range(factor):
                        for dx in range(factor):
                            out.set_raw(x * factor + dx, y * factor + dy, c)
        return out

    def save_png(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(encode_png(self.w, self.h, self.buf))


def pack_strip(frames: Sequence[Canvas]) -> Canvas:
    assert frames, "Need at least one frame"
    fw, fh = frames[0].w, frames[0].h
    strip = Canvas(fw * len(frames), fh)
    for i, fr in enumerate(frames):
        assert fr.w == fw and fr.h == fh, f"Frame {i} size mismatch"
        strip.blit(fr, i * fw, 0)
    return strip


def draw_anime_eye(
    c: Canvas,
    x: int,
    y: int,
    iris_hi: RGBA,
    iris_dk: RGBA,
    size: str = "2x3",
    look_dx: int = 0,
) -> None:
    """Draw expressive glossy anime eye with bright catchlight pixel."""
    if size == "2x3":
        # Upper lash + dark pupil + glowing lower iris + top-left white gleam
        c.px(x, y, OUTLINE)
        c.px(x + 1, y, OUTLINE)
        c.px(x, y + 1, WHITE)
        c.px(x + 1, y + 1, iris_dk)
        c.px(x, y + 2, iris_hi)
        c.px(x + 1, y + 2, iris_hi if look_dx >= 0 else iris_dk)
    elif size == "3x3":
        c.rect(x, y, 3, 1, OUTLINE)
        c.px(x, y + 1, WHITE)
        c.px(x + 1, y + 1, iris_dk)
        c.px(x + 2, y + 1, iris_dk)
        c.px(x, y + 2, iris_hi)
        c.px(x + 1, y + 2, iris_hi)
        c.px(x + 2, y + 2, iris_dk)
    elif size == "2x2":
        c.px(x, y, WHITE)
        c.px(x + 1, y, iris_dk)
        c.px(x, y + 1, iris_hi)
        c.px(x + 1, y + 1, iris_hi)


# ==============================================================================
# 1. HERO SPRITE SHEETS (6 frames of 32x32 = 192x32)
#    [0,1]=idle_focus, [2,3]=flight_dash, [4]=wall_squish, [5]=brake_fire
# ==============================================================================

def _draw_kip_frame(frame_idx: int) -> Canvas:
    """Kip: Reckless Guild Courier — oversized golden goggles, cyan tunic, fluttering yellow scarf, arcane rail-bow."""
    c = Canvas(32, 32)
    aura = Canvas(32, 32)

    if frame_idx in (0, 1):
        bob = 0 if frame_idx == 0 else 1
        # Fluttering sunlit yellow scarf tails on left (-X)
        tail_wave = -1 if frame_idx == 0 else 1
        scarf_pts = [
            (11, 17 + bob), (5, 16 + bob + tail_wave),
            (3, 19 + bob + tail_wave), (7, 21 + bob), (12, 20 + bob)
        ]
        c.poly(scarf_pts, KIP_GOLD)
        c.line(5, 18 + bob + tail_wave, 11, 18 + bob, KIP_GOLD_HI)
        c.line(4, 20 + bob + tail_wave, 10, 20 + bob, KIP_GOLD_SH)

        # Boots (bouncing chibi stance)
        c.rect(11, 25, 4, 4, KIP_HAIR)
        c.rect(11, 28, 5, 2, KIP_GOLD_SH)
        c.rect(17, 25 - (1 if frame_idx == 1 else 0), 4, 4, KIP_HAIR)
        c.rect(17, 28 - (1 if frame_idx == 1 else 0), 5, 2, KIP_GOLD_SH)

        # Cyan courier tunic body + belt
        c.shaded_ellipse(16, 21 + bob, 5.5, 5.2, KIP_CYAN_HI, KIP_CYAN, KIP_CYAN_SH)
        c.rect(11, 22 + bob, 10, 2, KIP_GOLD_DK)
        c.rect(15, 22 + bob, 2, 2, KIP_GOLD_HI)  # belt buckle
        # Cute cape/shoulder trim
        c.rect(11, 17 + bob, 10, 3, KIP_GOLD)
        c.rect(12, 17 + bob, 8, 1, KIP_GOLD_HI)
        c.rect(11, 19 + bob, 10, 1, KIP_GOLD_SH)

        # Big cute chibi anime head
        c.shaded_ellipse(16, 12 + bob, 6.2, 5.5, SKIN_HI, SKIN_MID, SKIN_SH)
        # Cute rosy anime blush
        c.px(11, 14 + bob, BLUSH)
        c.px(20, 14 + bob, BLUSH)
        # Spiky courier dark-indigo hair & bangs
        c.shaded_ellipse(16, 8 + bob, 6.8, 4.4, KIP_HAIR_HI, KIP_HAIR, KIP_HAIR_DK)
        c.poly([(9, 9 + bob), (11, 14 + bob), (12, 9 + bob)], KIP_HAIR)
        c.poly([(23, 9 + bob), (21, 14 + bob), (20, 9 + bob)], KIP_HAIR)
        c.poly([(13, 6 + bob), (16, 3 + bob), (19, 6 + bob)], KIP_HAIR_HI)  # ahoge tuft!
        c.px(16, 2 + bob, KIP_HAIR)

        # Oversized Golden Rune Goggles perched on forehead!
        c.rect(10, 6 + bob, 12, 4, KIP_GOLD_SH)
        c.rect(10, 6 + bob, 12, 1, KIP_GOLD_HI)
        # Left & right glowing cyan goggle lenses
        c.rect(11, 7 + bob, 4, 3, KIP_CYAN_DK)
        c.rect(12, 7 + bob, 3, 2, KIP_CYAN)
        c.px(12, 7 + bob, WHITE)
        c.rect(17, 7 + bob, 4, 3, KIP_CYAN_DK)
        c.rect(18, 7 + bob, 3, 2, KIP_CYAN)
        c.px(18, 7 + bob, WHITE)
        c.rect(15, 7 + bob, 2, 2, KIP_GOLD)

        # Cute collar shadow separating chin from golden scarf
        c.line(12, 16 + bob, 19, 16 + bob, OUTLINE)
        # Glossy expressive anime eyes!
        draw_anime_eye(c, 12, 12 + bob, KIP_CYAN, KIP_HAIR_DK, "2x3")
        draw_anime_eye(c, 18, 12 + bob, KIP_CYAN, KIP_HAIR_DK, "2x3")
        # Cheerful little smile
        c.px(15, 15 + bob, KIP_GOLD_DK)
        c.px(16, 15 + bob, KIP_GOLD_DK)

        # Arcane Rail-Bow held on right (+X)
        bx = 23
        by = 19 + bob
        c.line(bx - 1, by - 5, bx + 2, by - 2, KIP_GOLD_HI, 2)
        c.line(bx + 2, by - 2, bx + 2, by + 2, KIP_GOLD, 2)
        c.line(bx + 2, by + 2, bx - 1, by + 5, KIP_GOLD_SH, 2)
        c.line(bx - 1, by - 4, bx - 1, by + 4, KIP_CYAN_HI, 1)  # glowing bowstring
        c.line(bx - 1, by, bx + 4, by, WHITE, 1)  # charged rail-bolt tip
        c.px(bx + 5, by, KIP_CYAN_HI)
        aura.glow(bx + 3, by, 4.5, KIP_CYAN, 115)

    elif frame_idx in (2, 3):
        # Aerodynamic tucked rocket-dash pose facing RIGHT (+X)!
        streak = 0 if frame_idx == 2 else 1
        # Streaming horizontal golden scarf behind (-X)
        c.poly([(13, 15), (3, 12 + streak), (2, 16 + streak), (13, 18)], KIP_GOLD)
        c.line(3, 14 + streak, 12, 16, KIP_GOLD_HI)
        c.poly([(11, 18), (4, 21 - streak), (6, 23 - streak), (13, 19)], KIP_GOLD_SH)
        aura.glow(9, 16, 7.0, KIP_CYAN, 95)

        # Tucked cyan torso angled forward
        c.shaded_ellipse(14, 18, 6.5, 4.2, KIP_CYAN_HI, KIP_CYAN, KIP_CYAN_SH)
        c.rect(8, 19, 4, 3, KIP_HAIR)  # tucked boots
        c.rect(7, 20, 2, 2, KIP_GOLD_SH)

        # Leaning forward head with goggles PULLED DOWN over eyes!
        c.shaded_ellipse(19, 13, 5.8, 5.0, SKIN_HI, SKIN_MID, SKIN_SH)
        c.shaded_ellipse(17, 10, 6.2, 4.2, KIP_HAIR_HI, KIP_HAIR, KIP_HAIR_DK)
        c.poly([(12, 9), (8, 7 + streak), (14, 7)], KIP_HAIR_HI)  # swept-back wind hair
        # Goggles over eyes in flight!
        c.rect(16, 11, 9, 4, KIP_GOLD)
        c.rect(16, 11, 9, 1, KIP_GOLD_HI)
        c.rect(17, 12, 3, 2, KIP_CYAN)
        c.px(17, 12, WHITE)
        c.rect(21, 12, 3, 2, KIP_CYAN_HI)
        c.px(21, 12, WHITE)
        # Determined grin
        c.px(21, 16, WHITE)
        c.px(22, 16, WHITE)

        # Arcane Rail-Bow tucked forward like a nosecone
        c.line(23, 13, 27, 16, KIP_GOLD_HI, 2)
        c.line(27, 16, 23, 21, KIP_GOLD_SH, 2)
        c.line(22, 16, 28, 16, WHITE, 1)
        aura.glow(26, 16, 5.0, KIP_CYAN_HI, 130)

    elif frame_idx == 4:
        # Adorably squished flat wall-impact pose!
        c.poly([(10, 19), (3, 14), (2, 17), (10, 22)], KIP_GOLD)  # scarf splays up!
        c.poly([(22, 19), (28, 15), (29, 18), (22, 22)], KIP_GOLD_SH)
        # Wide squashed cyan body
        c.shaded_ellipse(16, 23, 9.5, 4.0, KIP_CYAN_HI, KIP_CYAN, KIP_CYAN_SH)
        c.rect(7, 25, 4, 3, KIP_GOLD_SH)  # splayed tiny boots
        c.rect(21, 25, 4, 3, KIP_GOLD_SH)
        # Wide pancake chibi head
        c.shaded_ellipse(16, 16, 8.8, 4.8, SKIN_HI, SKIN_MID, SKIN_SH)
        c.shaded_ellipse(16, 12, 9.0, 3.2, KIP_HAIR_HI, KIP_HAIR, KIP_HAIR_DK)
        # Goggles bouncing slightly off top!
        c.rect(10, 8, 12, 4, KIP_GOLD)
        c.rect(11, 9, 4, 2, KIP_CYAN_HI)
        c.rect(17, 9, 4, 2, KIP_CYAN_HI)
        c.px(11, 9, WHITE)
        c.px(17, 9, WHITE)
        # Cute > < impact eyes!
        c.px(11, 15, OUTLINE); c.px(12, 16, OUTLINE); c.px(11, 17, OUTLINE)
        c.px(20, 15, OUTLINE); c.px(19, 16, OUTLINE); c.px(20, 17, OUTLINE)
        c.px(10, 17, BLUSH); c.px(21, 17, BLUSH)
        c.rect(15, 17, 2, 2, HAZ_PINK)  # tiny surprised "o" mouth!
        # Impact star sparks on top
        c.px(8, 6, KIP_GOLD_HI); c.px(24, 7, KIP_CYAN_HI)

    else:
        # frame 5: brake_fire — snappy recoil bow-blast pose with bright glowing eyes & flare!
        # Dramatic wind-whipped scarf snapping left
        c.poly([(10, 17), (2, 12), (2, 16), (6, 20), (11, 20)], KIP_GOLD)
        c.line(3, 14, 10, 18, KIP_GOLD_HI)
        # Braced wide heroic legs
        c.rect(9, 24, 4, 5, KIP_HAIR)
        c.rect(8, 27, 5, 2, KIP_GOLD)
        c.rect(16, 24, 4, 5, KIP_HAIR)
        c.rect(17, 27, 5, 2, KIP_GOLD)
        # Leaning-back cyan tunic
        c.shaded_ellipse(13, 20, 5.2, 5.0, KIP_CYAN_HI, KIP_CYAN, KIP_CYAN_SH)
        c.rect(9, 17, 9, 2, KIP_GOLD_HI)
        # Head tilted slightly back with glowing bright anime eyes
        c.shaded_ellipse(13, 12, 5.8, 5.2, SKIN_HI, SKIN_MID, SKIN_SH)
        c.shaded_ellipse(12, 8, 6.4, 4.0, KIP_HAIR_HI, KIP_HAIR, KIP_HAIR_DK)
        c.poly([(10, 6), (12, 3), (15, 6)], KIP_HAIR_HI)  # matching ahoge tuft!
        c.rect(8, 6, 10, 4, KIP_GOLD)
        c.rect(9, 7, 3, 2, KIP_CYAN_HI); c.px(9, 7, WHITE)
        c.rect(14, 7, 3, 2, KIP_CYAN_HI); c.px(14, 7, WHITE)
        # Bright glowing focus eyes
        draw_anime_eye(c, 10, 12, KIP_CYAN_HI, KIP_CYAN_DK, "2x3")
        draw_anime_eye(c, 15, 12, KIP_CYAN_HI, KIP_CYAN_DK, "2x3")
        c.line(10, 16, 16, 16, OUTLINE)
        c.px(13, 15, WHITE)  # hyped battle shout!
        # Extended Rail-Bow blasting starlight to RIGHT (+X)
        c.line(20, 12, 24, 16, KIP_GOLD_HI, 2)
        c.line(24, 16, 24, 21, KIP_GOLD, 2)
        c.line(24, 21, 20, 25, KIP_GOLD_SH, 2)
        c.line(18, 18, 29, 18, WHITE, 2)
        c.poly([(24, 13), (30, 18), (24, 23), (26, 18)], KIP_CYAN_HI)
        c.rect(25, 17, 5, 3, WHITE)
        aura.glow(26, 18, 6.5, KIP_CYAN, 150)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_bramble_frame(frame_idx: int) -> Canvas:
    """Bramble: Grumpy Tiny Breacher — crimson/brass dwarf knight, furnace visor, giant Dragon-Belch Blunderbuss."""
    c = Canvas(32, 32)
    aura = Canvas(32, 32)

    if frame_idx in (0, 1):
        bob = 0 if frame_idx == 0 else 1
        # Chunky armored boots
        c.rect(9, 25, 5, 4, STEEL_SH)
        c.rect(9, 27, 5, 2, BRASS_SH)
        c.rect(16, 25 - bob, 5, 4, STEEL_SH)
        c.rect(16, 27 - bob, 5, 2, BRASS_SH)

        # Compact stout crimson & brass dwarf cuirass
        c.shaded_ellipse(14, 21 + bob, 6.8, 5.5, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        c.rect(8, 22 + bob, 12, 2, BRASS_MID)
        c.rect(13, 21 + bob, 3, 3, BRASS_HI)  # heavy furnace buckle
        c.px(14, 22 + bob, FLAME_MID)
        # Chunky pauldrons
        c.shaded_ellipse(8, 18 + bob, 3.2, 2.8, BRASS_HI, BRASS_MID, BRASS_SH)
        c.shaded_ellipse(20, 18 + bob, 3.2, 2.8, BRASS_HI, BRASS_MID, BRASS_SH)

        # Helmet + Grumpy Glowing Furnace Visor
        c.shaded_ellipse(14, 12 + bob, 6.8, 5.8, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        # Brass helmet crown band + tiny stubby dwarf horns
        c.rect(8, 9 + bob, 12, 2, BRASS_MID)
        c.rect(9, 9 + bob, 10, 1, BRASS_HI)
        c.poly([(8, 10 + bob), (5, 7 + bob), (9, 7 + bob)], BRASS_HI)
        c.poly([(20, 10 + bob), (23, 7 + bob), (19, 7 + bob)], BRASS_HI)
        # Dark furnace slit visor with glowing grumpy angry-cute eyes!
        c.rect(9, 12 + bob, 11, 4, OUTLINE)
        c.rect(10, 13 + bob, 3, 2, FLAME_MID)
        c.px(11, 13 + bob, FLAME_CORE)
        c.rect(16, 13 + bob, 3, 2, FLAME_MID)
        c.px(17, 13 + bob, FLAME_CORE)
        # Slanted grumpy brow pixels
        c.px(12, 12 + bob, BRAM_RED); c.px(16, 12 + bob, BRAM_RED)
        # Little spiky iron-grey braided beard peeking under helmet!
        c.poly([(10, 16 + bob), (14, 20 + bob), (18, 16 + bob)], STEEL_MID)
        c.line(12, 17 + bob, 14, 19 + bob, STEEL_HI)

        # Giant Dragon-Belch Blunderbuss on right (+X)
        gy = 19 + bob
        c.rect(17, gy - 2, 8, 5, STEEL_SH)
        c.rect(17, gy - 2, 8, 2, STEEL_MID)
        # Flared brass dragon-bell muzzle!
        c.poly([(24, gy - 4), (29, gy - 5), (29, gy + 5), (24, gy + 4)], BRASS_MID)
        c.line(24, gy - 3, 28, gy - 4, BRASS_HI)
        c.rect(28, gy - 3, 2, 6, FLAME_HOT)  # glowing molten interior!
        c.rect(28, gy - 1, 2, 2, FLAME_CORE)
        aura.glow(28, gy, 4.5, FLAME_MID, 115)

    elif frame_idx in (2, 3):
        # Cannonball armored rocket-tuck facing RIGHT (+X)!
        spark = 0 if frame_idx == 2 else 1
        # Furnace exhaust flames streaming left (-X)
        c.poly([(9, 14), (2, 13 + spark), (5, 17), (2, 21 - spark), (9, 20)], FLAME_HOT)
        c.poly([(10, 15), (4, 16 + spark), (9, 19)], FLAME_CORE)
        aura.glow(6, 17, 6.5, FLAME_MID, 120)

        # Armored crimson cannonball tuck
        c.shaded_ellipse(16, 16, 7.8, 6.8, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        c.rect(11, 10, 10, 2, BRASS_HI)
        c.poly([(11, 10), (8, 7), (13, 9)], BRASS_HI)
        c.poly([(20, 10), (23, 7), (18, 9)], BRASS_HI)
        # Glowing furnace visor facing forward (+X)
        c.rect(16, 13, 7, 4, OUTLINE)
        c.rect(17, 14, 2, 2, FLAME_CORE)
        c.rect(20, 14, 2, 2, FLAME_CORE)
        # Blunderbuss braced right underneath chin
        c.rect(18, 19, 6, 4, STEEL_MID)
        c.poly([(23, 18), (28, 17), (28, 24), (23, 23)], BRASS_MID)
        c.rect(27, 19, 2, 3, FLAME_CORE)

    elif frame_idx == 4:
        # Grumpy flattened metal pancake wall squish!
        c.shaded_ellipse(16, 20, 10.5, 6.2, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        c.rect(7, 15, 18, 2, BRASS_HI)
        c.poly([(7, 15), (4, 12), (9, 14)], BRASS_HI)
        c.poly([(25, 15), (28, 12), (23, 14)], BRASS_HI)
        # Squished wide furnace visor with >< flame eyes!
        c.rect(9, 17, 14, 4, OUTLINE)
        c.px(11, 18, FLAME_CORE); c.px(12, 19, FLAME_MID); c.px(11, 20, FLAME_CORE)
        c.px(20, 18, FLAME_CORE); c.px(19, 19, FLAME_MID); c.px(20, 20, FLAME_CORE)
        # Splayed stubby steel boots
        c.rect(6, 25, 5, 3, STEEL_MID)
        c.rect(21, 25, 5, 3, STEEL_MID)
        # Sparks popping off helmet
        c.px(12, 10, FLAME_CORE); c.px(21, 9, BRASS_HI)

    else:
        # frame 5: brake_fire — MASSIVE backward recoil Dragon-Belch blast!
        # Stout armored dwarf rocked back to left (-X)
        c.rect(5, 24, 5, 5, STEEL_SH); c.rect(5, 27, 5, 2, BRASS_SH)
        c.rect(12, 24, 5, 5, STEEL_SH); c.rect(12, 27, 5, 2, BRASS_SH)
        c.shaded_ellipse(11, 20, 6.6, 5.4, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        c.rect(6, 21, 10, 2, BRASS_MID)
        c.rect(10, 20, 3, 3, BRASS_HI)
        c.shaded_ellipse(6, 18, 2.8, 2.5, BRASS_HI, BRASS_MID, BRASS_SH)
        c.shaded_ellipse(10, 12, 6.4, 5.2, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
        c.rect(5, 9, 11, 2, BRASS_HI)
        c.poly([(5, 9), (2, 6), (7, 8)], BRASS_HI)
        c.poly([(15, 9), (18, 6), (13, 8)], BRASS_HI)
        # Wide blazing visor eyes!
        c.rect(6, 12, 10, 4, OUTLINE)
        c.rect(7, 13, 3, 2, WHITE)
        c.rect(12, 13, 3, 2, WHITE)
        # Spiky dwarf beard whipping left!
        c.poly([(7, 16), (11, 20), (14, 16)], STEEL_MID)
        # Blunderbuss erupting giant cone of dragon fire to RIGHT (+X)
        c.rect(14, 17, 6, 5, STEEL_MID)
        c.poly([(19, 15), (23, 14), (23, 24), (19, 23)], BRASS_HI)
        # Huge explosive blast cone
        c.poly([(22, 16), (30, 9), (28, 17), (31, 19), (28, 21), (30, 28), (22, 22)], FLAME_HOT)
        c.poly([(22, 17), (28, 13), (27, 19), (28, 25), (22, 21)], FLAME_MID)
        c.poly([(22, 18), (27, 17), (27, 21), (22, 20)], FLAME_CORE)
        c.rect(22, 18, 4, 3, WHITE)
        aura.glow(25, 19, 7.5, FLAME_MID, 165)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_vesper_frame(frame_idx: int) -> Canvas:
    """Vesper: Smug Spell-Rogue — violet hooded cat/elf duelist, moon-cream scarf, rebounding Moon Chakram."""
    c = Canvas(32, 32)
    aura = Canvas(32, 32)

    def draw_chakram(cx: int, cy: int, r_out: float = 4.4, r_in: float = 2.1) -> None:
        for yy in range(cy - 6, cy + 7):
            for xx in range(cx - 6, cx + 7):
                d = math.hypot(xx + 0.5 - cx, yy + 0.5 - cy)
                if r_in <= d <= r_out:
                    col = WHITE if (xx <= cx and yy <= cy) else (VESP_CRM if d > r_in + 0.8 else VESP_VIO_HI)
                    c.px(xx, yy, col)
        aura.glow(cx, cy, r_out + 2.0, VESP_VIO_HI, 135)

    if frame_idx in (0, 1):
        bob = 0 if frame_idx == 0 else 1
        # Flowing moon-cream scarf
        c.poly([(11, 18 + bob), (3, 15 + bob), (4, 21 + bob), (12, 21 + bob)], VESP_CRM)
        c.line(4, 17 + bob, 11, 19 + bob, WHITE)
        # Sleek violet cloak & boots
        c.rect(12, 25, 3, 4, VESP_VIO_DK)
        c.rect(17, 25 - bob, 3, 4, VESP_VIO_DK)
        c.poly([(10, 26 + bob), (13, 17 + bob), (19, 17 + bob), (22, 26 + bob)], VESP_VIO)
        c.line(13, 18 + bob, 11, 25 + bob, VESP_VIO_HI)
        c.rect(12, 17 + bob, 8, 3, VESP_CRM)
        # Pointed cat-eared violet hood + smug anime face
        c.poly([(9, 13 + bob), (11, 4 + bob), (15, 8 + bob)], VESP_VIO_HI)
        c.poly([(23, 13 + bob), (21, 4 + bob), (17, 8 + bob)], VESP_VIO)
        c.shaded_ellipse(16, 12 + bob, 6.4, 5.4, VESP_VIO_HI, VESP_VIO, VESP_VIO_SH)
        c.shaded_ellipse(16, 13 + bob, 4.8, 3.8, SKIN_HI, SKIN_MID, SKIN_SH)
        draw_anime_eye(c, 12, 12 + bob, KIP_GOLD_HI, VESP_VIO_DK, "2x3")
        draw_anime_eye(c, 18, 12 + bob, KIP_GOLD_HI, VESP_VIO_DK, "2x3")
        c.px(16, 16 + bob, VESP_VIO_DK)  # smug little smirk
        draw_chakram(25, 18 + bob)
    elif frame_idx in (2, 3):
        # Sleek aerodynamic cat-dash pose facing RIGHT (+X)
        w = 0 if frame_idx == 2 else 1
        c.poly([(13, 15), (2, 12 + w), (3, 17 + w), (14, 18)], VESP_CRM)
        c.line(3, 14 + w, 13, 16, WHITE)
        c.shaded_ellipse(14, 18, 6.8, 4.0, VESP_VIO_HI, VESP_VIO, VESP_VIO_SH)
        c.poly([(12, 10), (14, 4), (18, 8)], VESP_VIO_HI)
        c.poly([(21, 10), (20, 4), (17, 8)], VESP_VIO)
        c.shaded_ellipse(19, 13, 5.8, 4.8, VESP_VIO_HI, VESP_VIO, VESP_VIO_SH)
        c.shaded_ellipse(20, 14, 4.2, 3.2, SKIN_HI, SKIN_MID, SKIN_SH)
        draw_anime_eye(c, 18, 13, KIP_GOLD_HI, VESP_VIO_DK, "2x2")
        draw_anime_eye(c, 22, 13, KIP_GOLD_HI, VESP_VIO_DK, "2x2")
        draw_chakram(26, 18, 3.8, 1.8)
    elif frame_idx == 4:
        # Cute squished hood pose
        c.shaded_ellipse(16, 20, 9.6, 5.2, VESP_VIO_HI, VESP_VIO, VESP_VIO_SH)
        c.poly([(9, 16), (6, 12), (12, 15)], VESP_VIO_HI)
        c.poly([(23, 16), (26, 12), (20, 15)], VESP_VIO)
        c.shaded_ellipse(16, 19, 6.4, 3.6, SKIN_HI, SKIN_MID, SKIN_SH)
        c.px(12, 18, OUTLINE); c.px(13, 19, OUTLINE); c.px(12, 20, OUTLINE)
        c.px(20, 18, OUTLINE); c.px(19, 19, OUTLINE); c.px(20, 20, OUTLINE)
        c.px(11, 20, BLUSH); c.px(21, 20, BLUSH)
    else:
        # frame 5: brake_fire — spinning Moon Chakram launch pose!
        c.poly([(10, 17), (2, 13), (3, 19), (11, 20)], VESP_CRM)
        c.rect(9, 25, 3, 4, VESP_VIO_DK); c.rect(16, 25, 3, 4, VESP_VIO_DK)
        c.poly([(8, 26), (11, 17), (17, 17), (19, 26)], VESP_VIO)
        c.poly([(8, 12), (10, 4), (14, 8)], VESP_VIO_HI)
        c.shaded_ellipse(13, 12, 6.0, 5.0, VESP_VIO_HI, VESP_VIO, VESP_VIO_SH)
        c.shaded_ellipse(14, 13, 4.4, 3.5, SKIN_HI, SKIN_MID, SKIN_SH)
        draw_anime_eye(c, 11, 12, WHITE, VESP_VIO, "2x3")
        draw_anime_eye(c, 16, 12, WHITE, VESP_VIO, "2x3")
        # Huge blazing crescent chakram thrown to +X!
        draw_chakram(26, 17, 5.0, 2.2)
        c.line(19, 17, 24, 17, VESP_CRM, 2)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_volt_frame(frame_idx: int) -> Canvas:
    """Volt: Overworked Rune-Mimic — oddly cute amber/teal animated rune-chest golem with lightning antennae."""
    c = Canvas(32, 32)
    aura = Canvas(32, 32)
    if frame_idx in (0, 1):
        bob = 0 if frame_idx == 0 else 1
        c.rect(10, 25, 4, 4, VOLT_AMB_DK)
        c.rect(18, 25 - bob, 4, 4, VOLT_AMB_DK)
        c.rect(8, 15 + bob, 16, 11, VOLT_AMB)
        c.rect(8, 15 + bob, 16, 2, VOLT_AMB_HI)
        c.rect(8, 23 + bob, 16, 3, VOLT_AMB_SH)
        c.rect(10, 15 + bob, 2, 11, BRASS_HI)
        c.rect(20, 15 + bob, 2, 11, BRASS_HI)
        # Cute brass rune keyhole clasp in center!
        c.rect(14, 18 + bob, 4, 4, BRASS_MID)
        c.rect(15, 19 + bob, 2, 2, VOLT_TEL_HI)
        # Slightly open dark mouth lid with glowing teal anime mimic eyes inside!
        c.rect(8, 11 + bob, 16, 5, VOLT_AMB_SH)
        c.rect(9, 10 + bob, 14, 3, VOLT_AMB_HI)
        c.rect(9, 13 + bob, 14, 4, OUTLINE)
        draw_anime_eye(c, 11, 14 + bob, VOLT_TEL_HI, VOLT_TEL_SH, "2x2")
        draw_anime_eye(c, 19, 14 + bob, VOLT_TEL_HI, VOLT_TEL_SH, "2x2")
        c.line(11, 10 + bob, 9, 5 + bob, BRASS_MID, 1)
        c.line(21, 10 + bob, 23, 5 + bob, BRASS_MID, 1)
        c.circle(9, 5 + bob, 1.8, VOLT_TEL_HI)
        c.circle(23, 5 + bob, 1.8, VOLT_TEL_HI)
        aura.glow(16, 6 + bob, 6.0, VOLT_TEL, 100)
    elif frame_idx in (2, 3):
        # Charging forward chest-rocket dash facing +X!
        s = 0 if frame_idx == 2 else 1
        c.line(2, 15 + s, 10, 16, VOLT_TEL_HI, 2)
        c.line(4, 21 - s, 11, 20, VOLT_TEL, 1)
        c.rect(10, 14, 16, 10, VOLT_AMB)
        c.rect(10, 14, 16, 2, VOLT_AMB_HI)
        c.rect(12, 14, 2, 10, BRASS_HI); c.rect(22, 14, 2, 10, BRASS_HI)
        c.rect(11, 11, 15, 4, OUTLINE)
        c.rect(15, 12, 3, 2, VOLT_TEL_HI); c.px(15, 12, WHITE)
        c.rect(21, 12, 3, 2, VOLT_TEL_HI); c.px(21, 12, WHITE)
        c.rect(11, 9, 14, 3, VOLT_AMB_HI)
        c.line(13, 9, 9, 5 + s, BRASS_MID, 1); c.circle(9, 5 + s, 1.8, WHITE)
        c.line(22, 9, 19, 5 - s, BRASS_MID, 1); c.circle(19, 5 - s, 1.8, VOLT_TEL_HI)
        aura.glow(14, 6, 7.0, VOLT_TEL, 130)
    elif frame_idx == 4:
        # Squished flat treasure chest!
        c.rect(5, 16, 22, 10, VOLT_AMB)
        c.rect(5, 16, 22, 3, VOLT_AMB_HI)
        c.rect(8, 16, 2, 10, BRASS_HI); c.rect(22, 16, 2, 10, BRASS_HI)
        c.rect(6, 20, 20, 2, OUTLINE)
        c.rect(10, 20, 3, 2, VOLT_TEL_HI)
        c.rect(19, 20, 3, 2, VOLT_TEL_HI)
    else:
        # frame 5: brake_fire — lid pops wide open blasting crackling teal lightning to +X!
        c.rect(8, 25, 4, 4, VOLT_AMB_DK); c.rect(16, 25, 4, 4, VOLT_AMB_DK)
        c.rect(7, 16, 15, 10, VOLT_AMB)
        c.rect(9, 16, 2, 10, BRASS_HI); c.rect(18, 16, 2, 10, BRASS_HI)
        # Hinged lid thrown open backward!
        c.poly([(7, 16), (3, 7), (10, 6), (13, 15)], VOLT_AMB_HI)
        c.rect(9, 12, 12, 5, OUTLINE)
        c.rect(11, 13, 3, 2, WHITE); c.rect(16, 13, 3, 2, WHITE)
        # Blazing teal-white arc bolt blasting +X!
        c.line(18, 15, 24, 11, VOLT_TEL_HI, 2)
        c.line(24, 11, 23, 17, WHITE, 2)
        c.line(23, 17, 30, 14, VOLT_TEL_HI, 2)
        c.line(19, 15, 29, 14, WHITE, 1)
        aura.glow(25, 14, 6.5, VOLT_TEL_HI, 155)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


# ==============================================================================
# 2. ENEMY & BOSS SPRITE SHEETS (2-frame horizontal strips)
# ==============================================================================

def _draw_shadow_bat(frame: int) -> Canvas:
    """24x24 plump oddly cute violet/magenta anime dungeon bat."""
    c = Canvas(24, 24)
    aura = Canvas(24, 24)
    bob = 0 if frame == 0 else 1

    # Scalloped flapping wings (frame 0 up, frame 1 down)
    if frame == 0:
        lw = [(8, 12), (2, 5), (2, 12), (5, 11), (7, 14)]
        rw = [(16, 12), (22, 5), (22, 12), (19, 11), (17, 14)]
    else:
        lw = [(8, 12 + bob), (2, 11 + bob), (3, 18 + bob), (6, 15 + bob), (8, 16 + bob)]
        rw = [(16, 12 + bob), (22, 11 + bob), (21, 18 + bob), (18, 15 + bob), (16, 16 + bob)]
    c.poly(lw, BAT_WING)
    c.poly(rw, BAT_WING)
    # Magenta inner wing membrane accents
    c.line(lw[0][0], lw[0][1], lw[1][0] + 1, lw[1][1] + 2, BAT_WING_IN)
    c.line(rw[0][0], rw[0][1], rw[1][0] - 1, rw[1][1] + 2, BAT_WING_IN)

    # Cute tufted bat ears
    c.poly([(8, 9 + bob), (7, 4 + bob), (11, 7 + bob)], BAT_MID)
    c.poly([(16, 9 + bob), (17, 4 + bob), (13, 7 + bob)], BAT_MID)
    c.px(8, 6 + bob, HAZ_PINK)
    c.px(15, 6 + bob, HAZ_PINK)

    # Plump round purple fuzzy body
    c.shaded_ellipse(12, 13 + bob, 5.2, 4.8, BAT_HI, BAT_MID, BAT_SH, rim=HAZ_PINK)

    # Big expressive glowing magenta-gold anime eyes!
    draw_anime_eye(c, 8, 11 + bob, HAZ_PINK, HAZ_MAGENTA, "2x3")
    draw_anime_eye(c, 14, 11 + bob, HAZ_PINK, HAZ_MAGENTA, "2x3")
    # Tiny adorable vampire fangs!
    c.px(10, 15 + bob, WHITE)
    c.px(13, 15 + bob, WHITE)
    c.px(11, 15 + bob, OUTLINE)
    c.px(12, 15 + bob, OUTLINE)
    aura.glow(12, 13 + bob, 6.0, HAZ_MAGENTA, 65)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_shield_slime(frame: int) -> Canvas:
    """
    32x32 stubby grumpy slime knight facing RIGHT (+X)!
    +X (RIGHT) = chunky riveted iron tower shield.
    -X (LEFT)  = glowing cyan heart-crystal weak-spot!
    """
    c = Canvas(32, 32)
    aura = Canvas(32, 32)
    sq = 0 if frame == 0 else 1

    # 1. LEFT (-X) REAR WEAK-SPOT: Glowing faceted Cyan Heart-Crystal protruding clearly!
    cry_pts = [(9, 11), (3, 16), (9, 21), (12, 16)]
    c.poly(cry_pts, KIP_CYAN)
    c.poly([(9, 12), (4, 16), (9, 16)], KIP_CYAN_HI)
    c.px(6, 14, WHITE)
    c.px(7, 15, WHITE)
    # Extra crystal shards around rear weak spot
    c.poly([(10, 10), (5, 11), (9, 13)], KIP_CYAN_HI)
    c.poly([(10, 22), (5, 21), (9, 19)], KIP_CYAN_SH)
    aura.glow(6, 16, 6.8 if frame == 0 else 8.2, KIP_CYAN_HI, 145 if frame == 0 else 190)

    # 2. Plump jelly slime knight body (center)
    c.shaded_ellipse(16, 17 + sq * 0.4, 7.6, 7.2 - sq * 0.5, SLIME_HI, SLIME_MID, SLIME_SH, rim=KIP_CYAN_HI)
    # Crisp dark separation seam where rear crystal embeds in slime!
    c.line(9, 12, 9, 20, SLIME_DK, 1)
    # Cute little translucent slime specular drops
    c.rect(11, 13, 2, 1, WHITE)

    # 3. Stubby steel knight helmet on top
    c.shaded_ellipse(16, 10 + sq * 0.3, 6.8, 3.8, STEEL_HI, STEEL_MID, STEEL_SH)
    c.rect(10, 11, 12, 2, STEEL_DK)
    c.poly([(14, 7), (16, 4 + sq), (18, 7)], BRAM_RED)  # cute little knight plume!
    c.px(16, 5 + sq, BRAM_RED_HI)

    # 4. Crisp high-contrast grumpy cute anime eyes looking RIGHT (+X) toward the shield!
    draw_anime_eye(c, 14, 14, KIP_GOLD_HI, OUTLINE, "2x3")
    draw_anime_eye(c, 18, 14, KIP_GOLD_HI, OUTLINE, "2x3")
    # Grumpy slanted eyebrows & rosy tiny cheek
    c.line(14, 13, 16, 14, OUTLINE)
    c.line(20, 13, 18, 14, OUTLINE)
    c.px(13, 17, BLUSH)
    c.px(17, 18, OUTLINE)  # tiny grumpy frown

    # 5. RIGHT (+X) FRONT: Chunky curved riveted iron tower shield!
    sh_pts = [
        (22, 6), (26, 7), (28, 11), (28, 21), (26, 25), (22, 26),
        (21, 21), (21, 11)
    ]
    c.poly(sh_pts, STEEL_MID)
    # Metallic front highlight strip & dark inner edge
    c.poly([(23, 7), (26, 8), (27, 12), (27, 20), (25, 24), (24, 20), (24, 11)], STEEL_HI)
    c.line(22, 7, 22, 25, STEEL_DK, 2)
    # Center iron boss & rivets
    c.circle(26, 16, 2.3, BRASS_MID)
    c.px(25, 15, BRASS_HI)
    for ry in (9, 12, 20, 23):
        c.px(24, ry, WHITE)
        c.px(25, ry, STEEL_DK)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_rune_totem(frame: int) -> Canvas:
    """28x28 octagonal mossy bronze/stone rune pillar with sleepy half-lidded cute anime eyes & glowing cyan bounce rim."""
    c = Canvas(28, 28)
    aura = Canvas(28, 28)
    cx, cy = 14, 14

    # Regular octagon vertices (radius 11)
    def oct_pts(r: float) -> List[Tuple[float, float]]:
        return [
            (cx + r * math.cos(math.radians(22.5 + i * 45)),
             cy + r * math.sin(math.radians(22.5 + i * 45)))
            for i in range(8)
        ]

    # Outer bronze & stone octagonal housing
    c.poly(oct_pts(11.3), BRONZE_SH)
    c.poly(oct_pts(10.0), TOTEM_MID)
    # Top-left stone bevel highlight
    c.line(9, 4, 19, 4, TOTEM_HI, 1)
    c.line(4, 9, 9, 4, TOTEM_HI, 1)
    c.line(4, 9, 4, 19, TOTEM_HI, 1)
    # Bottom-right bevel shadow
    c.line(9, 23, 19, 23, TOTEM_SH, 1)
    c.line(23, 9, 23, 19, TOTEM_SH, 1)

    # Inner recessed rune face
    c.poly(oct_pts(7.8), TOTEM_SH)
    c.poly(oct_pts(6.8), TOTEM_MID)

    # Glowing Cyan Bounce Runes around all 8 rim facets!
    glow_col = KIP_CYAN_HI if frame == 1 else KIP_CYAN
    for i in range(8):
        ang = math.radians(i * 45)
        rx = cx + 8.9 * math.cos(ang)
        ry = cy + 8.9 * math.sin(ang)
        c.circle(rx, ry, 1.3, glow_col)
        if frame == 1:
            c.px(rx, ry, WHITE)
    aura.glow(cx, cy, 12.5, KIP_CYAN, 75 if frame == 0 else 115)

    # Cute mossy tufts on top rim
    c.rect(8, 3, 5, 2, MOSS_MID)
    c.px(9, 3, MOSS_LIGHT); c.px(11, 4, MOSS_DARK)
    c.rect(17, 4, 3, 2, MOSS_MID)
    c.px(18, 4, MOSS_LIGHT)

    # Sleepy half-lidded cute anime eyes!
    # Left sleepy eye
    c.rect(8, 12, 4, 1, OUTLINE)  # heavy sleepy eyelid
    c.rect(9, 13, 3, 2, KIP_CYAN_DK)
    c.px(9, 13, WHITE)
    c.px(10, 14, KIP_CYAN_HI)
    # Right sleepy eye
    c.rect(16, 12, 4, 1, OUTLINE)
    c.rect(16, 13, 3, 2, KIP_CYAN_DK)
    c.px(16, 13, WHITE)
    c.px(17, 14, KIP_CYAN_HI)
    # Cute blushing cheek pixels & tiny sleepy "w" mouth
    c.px(8, 15, BLUSH); c.px(19, 15, BLUSH)
    c.px(13, 16, OUTLINE); c.px(14, 17, OUTLINE); c.px(15, 16, OUTLINE)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_lantern_eye(frame: int) -> Canvas:
    """24x24 floating ornate brass dungeon lantern housing a huge expressive glowing magenta cyclops anime eye."""
    c = Canvas(24, 24)
    aura = Canvas(24, 24)
    bob = 0 if frame == 0 else 1

    # Top hanging ring & peaked ornate brass roof
    c.frame_rect(10, 2 + bob, 4, 3, BRASS_HI)
    c.poly([(5, 7 + bob), (12, 4 + bob), (19, 7 + bob)], BRASS_MID)
    c.line(7, 6 + bob, 12, 4 + bob, BRASS_HI)
    c.rect(4, 7 + bob, 16, 2, BRASS_SH)
    c.rect(5, 7 + bob, 14, 1, BRASS_HI)

    # Glass lantern chamber glow
    c.rect(6, 9 + bob, 12, 9, HAZ_DARK)
    # HUGE expressive glowing magenta cyclops anime eye filling the lantern!
    c.shaded_ellipse(12, 13.5 + bob, 5.2, 4.3, WHITE, SOFT_WHITE, HAZ_PINK)
    # Crisp anime upper eyelash arch
    c.line(8, 10 + bob, 16, 10 + bob, OUTLINE, 1)
    # Large glossy hot-magenta iris
    pupil_dx = 0 if frame == 0 else 1
    c.shaded_ellipse(12 + pupil_dx * 0.5, 13.5 + bob, 3.4, 3.4, HAZ_MAGENTA, HAZ_MAGENTA, HAZ_DARK)
    c.circle(12 + pupil_dx * 0.5, 14.5 + bob, 1.8, HAZ_PINK)
    c.circle(12 + pupil_dx * 0.5, 13.2 + bob, 1.4, OUTLINE)
    # Double glossy anime catchlights!
    c.rect(10, 11 + bob, 2, 2, WHITE)
    c.px(14, 15 + bob, WHITE)

    # Brass cage side bars & ornate bottom finial
    c.rect(5, 9 + bob, 2, 9, BRASS_MID)
    c.px(5, 10 + bob, BRASS_HI); c.px(5, 14 + bob, BRASS_HI)
    c.rect(17, 9 + bob, 2, 9, BRASS_SH)
    c.rect(5, 18 + bob, 14, 2, BRASS_MID)
    c.rect(6, 18 + bob, 12, 1, BRASS_HI)
    c.poly([(9, 20 + bob), (12, 22 + bob), (15, 20 + bob)], BRASS_SH)
    c.px(12, 21 + bob, BRASS_HI)

    aura.glow(12, 13 + bob, 8.5, HAZ_MAGENTA, 90 if frame == 0 else 120)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_puffer_shroom(frame: int) -> Canvas:
    """24x24 angry round crimson-capped fantasy mushroom bristling with sharp white-tipped spikes and grumpy eyes."""
    c = Canvas(24, 24)
    aura = Canvas(24, 24)
    puff = 0.0 if frame == 0 else 0.7

    # Sharp white-tipped hazard spikes radiating all around!
    for i in range(8):
        ang = math.radians(i * 45 + (10 if frame == 1 else 0))
        bx = 12 + 5.5 * math.cos(ang)
        by = 12 + 5.0 * math.sin(ang)
        tx = 12 + (10.2 + puff) * math.cos(ang)
        ty = 12 + (9.8 + puff) * math.sin(ang)
        px_l = bx - 1.6 * math.sin(ang)
        py_l = by + 1.6 * math.cos(ang)
        px_r = bx + 1.6 * math.sin(ang)
        py_r = by - 1.6 * math.cos(ang)
        c.poly([(px_l, py_l), (tx, ty), (px_r, py_r)], HAZ_CRIMSON)
        c.line((bx + tx) * 0.5, (by + ty) * 0.5, tx, ty, WHITE, 1)

    # Plump cream stem bottom
    c.shaded_ellipse(12, 16, 4.6, 3.8, STEM_HI, STEM_MID, STEM_SH)

    # Round angry crimson mushroom cap
    c.shaded_ellipse(12, 10.5, 6.8 + puff * 0.5, 5.2 + puff * 0.4, SHROOM_HI, SHROOM_MID, SHROOM_SH)
    # Cute white mushroom cap spots
    c.circle(8.5, 8.5, 1.4, CREAM)
    c.circle(15.5, 8.0, 1.3, CREAM)
    c.circle(12.0, 6.8, 1.1, WHITE)

    # Grumpy knitted-brow little eyes on the cream face!
    c.rect(8, 14, 2, 2, OUTLINE)
    c.px(8, 14, WHITE)
    c.rect(14, 14, 2, 2, OUTLINE)
    c.px(14, 14, WHITE)
    # Angry V-eyebrows
    c.line(8, 13, 10, 14, SHROOM_SH)
    c.line(15, 13, 13, 14, SHROOM_SH)
    # Little grumpy pout
    c.rect(11, 17, 2, 1, OUTLINE)

    aura.glow(12, 12, 9.5, HAZ_CRIMSON, 70 if frame == 0 else 110)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_royal_slime(frame: int) -> Canvas:
    """
    44x44 giant crowned Royal Shield-Slime Mini-Boss facing RIGHT (+X)!
    +X (RIGHT) = ornate gilded gold & steel tower shield with ruby gem.
    -X (LEFT)  = HUGE glowing aqua/cyan faceted heart-crystal weak-spot!
    Top        = tiny tilted gold crown with ruby/cyan jewels!
    """
    c = Canvas(44, 44)
    aura = Canvas(44, 44)
    bob = 0 if frame == 0 else 1

    # 1. LEFT (-X) HUGE glowing aqua/cyan faceted crystal weak-spot!
    c.poly([(13, 13), (3, 22), (13, 31), (17, 22)], KIP_CYAN)
    c.poly([(13, 14), (4, 22), (13, 22)], KIP_CYAN_HI)
    c.poly([(12, 15), (7, 20), (12, 20)], WHITE)
    # Twin smaller crystal prongs above & below rear
    c.poly([(14, 11), (6, 13), (12, 17)], KIP_CYAN_HI)
    c.poly([(14, 33), (6, 31), (12, 27)], KIP_CYAN_SH)
    aura.glow(8, 22, 9.5 if frame == 0 else 11.5, KIP_CYAN_HI, 150 if frame == 0 else 190)

    # 2. Giant plump royal indigo-violet jelly body
    c.shaded_ellipse(22, 24 + bob * 0.5, 11.8, 10.8 - bob * 0.5, ROYAL_HI, ROYAL_MID, ROYAL_SH, rim=KIP_CYAN_HI)
    # Glossy slime bubbles & shine
    c.ellipse(17, 17, 2.6, 1.5, WHITE)
    c.circle(15, 20, 1.0, SOFT_WHITE)

    # 3. Tiny adorably tilted golden royal crown on top!
    crown = [
        (15, 14 + bob), (14, 7 + bob), (18, 10 + bob),
        (21, 5 + bob), (24, 10 + bob), (27, 7 + bob), (26, 14 + bob)
    ]
    c.poly(crown, KIP_GOLD)
    c.line(15, 13 + bob, 26, 13 + bob, KIP_GOLD_SH, 2)
    c.px(14, 7 + bob, KIP_GOLD_HI); c.px(21, 5 + bob, WHITE); c.px(27, 7 + bob, KIP_GOLD_HI)
    # Crown jewels
    c.rect(20, 10 + bob, 2, 2, HAZ_CRIMSON)
    c.px(17, 11 + bob, KIP_CYAN_HI)
    c.px(24, 11 + bob, KIP_CYAN_HI)

    # 4. Haughty adorable royal anime eyes looking RIGHT (+X)!
    draw_anime_eye(c, 19, 20 + bob, KIP_GOLD_HI, ROYAL_DK, "3x3")
    draw_anime_eye(c, 25, 20 + bob, KIP_GOLD_HI, ROYAL_DK, "3x3")
    # Royal confident arched brows + rosy cheeks + tiny regal moustache/smile
    c.line(19, 19 + bob, 22, 20 + bob, ROYAL_DK)
    c.line(25, 20 + bob, 28, 19 + bob, ROYAL_DK)
    c.px(18, 24 + bob, BLUSH); c.px(28, 24 + bob, BLUSH)
    c.line(22, 25 + bob, 25, 25 + bob, ROYAL_DK)

    # 5. RIGHT (+X) Ornate Gilded Gold & Steel Royal Tower Shield!
    sh_outer = [
        (30, 8), (36, 10), (39, 15), (39, 29), (36, 34), (30, 36),
        (29, 29), (29, 15)
    ]
    c.poly(sh_outer, KIP_GOLD_SH)
    sh_inner = [
        (31, 10), (35, 11), (37, 16), (37, 28), (35, 33), (31, 34),
        (30, 28), (30, 16)
    ]
    c.poly(sh_inner, STEEL_MID)
    c.poly([(32, 11), (35, 12), (36, 16), (36, 28), (34, 32), (33, 27), (33, 16)], STEEL_HI)
    # Gilded border trim & glowing ruby centerpiece!
    c.line(31, 9, 36, 11, KIP_GOLD_HI, 2)
    c.line(36, 11, 38, 16, KIP_GOLD, 2)
    c.line(38, 16, 38, 28, KIP_GOLD, 2)
    c.line(38, 28, 36, 33, KIP_GOLD_SH, 2)
    c.circle(35, 22, 3.4, KIP_GOLD_HI)
    c.circle(35, 22, 2.2, HAZ_CRIMSON)
    c.px(34, 21, WHITE)
    # Shield rivets
    for ry in (13, 17, 27, 31):
        c.px(33, ry, KIP_GOLD_HI)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_crystal_warden(frame: int) -> Canvas:
    """
    64x64 Wave 10 Boss — The Runic Crystal Warden facing RIGHT (+X)!
    - +X (RIGHT) front: Twin chunky glowing ancient stone Bastion Shields (upper-right & lower-right).
    - -X (LEFT) rear & top/bottom flanks: Radiant golden Heart-Crystal clearly exposed!
    - Center: Imposing yet oddly cute ancient anime rune golem with expressive glowing rune eyes!
    """
    c = Canvas(64, 64)
    aura = Canvas(64, 64)
    sh_shift = 0 if frame == 0 else 1

    # 1. RADIANT GOLDEN HEART-CRYSTAL exposed along -X (LEFT) rear & upper/lower flanks!
    # Main rear crystal spine
    c.poly([(24, 15), (6, 32), (24, 49), (30, 32)], HEART_AMB)
    c.poly([(24, 17), (9, 32), (24, 47), (28, 32)], HEART_GOLD)
    c.poly([(23, 20), (12, 32), (23, 32)], HEART_HI)
    c.poly([(21, 24), (15, 31), (22, 31)], WHITE)
    # Upper & lower flank crystal shards peeking out for flank bank-shots!
    c.poly([(22, 16), (16, 6), (28, 12), (29, 20)], HEART_GOLD)
    c.poly([(22, 14), (18, 8), (25, 13)], HEART_HI)
    c.poly([(22, 48), (16, 58), (28, 52), (29, 44)], HEART_AMB)
    c.poly([(22, 49), (18, 56), (25, 51)], HEART_GOLD)
    aura.glow(16, 32, 16.0 if frame == 0 else 19.0, HEART_GOLD, 140 if frame == 0 else 185)
    aura.glow(23, 12, 8.0, HEART_GOLD, 110)
    aura.glow(23, 52, 8.0, HEART_GOLD, 110)

    # 2. Ancient stone & bronze golem body / floating shoulders
    c.shaded_ellipse(32, 32, 14.5, 15.5, WARDEN_HI, WARDEN_MID, WARDEN_SH)
    # Mossy ancient stone cracks & carved bronze collar
    c.rect(24, 19, 16, 3, BRONZE_MID)
    c.rect(25, 19, 14, 1, BRONZE_HI)
    c.rect(24, 42, 16, 3, BRONZE_SH)
    c.rect(25, 42, 14, 1, BRONZE_MID)
    # Subtle moss tufts on golem crown
    c.rect(26, 17, 6, 2, MOSS_MID); c.px(28, 17, MOSS_LIGHT)
    c.rect(35, 18, 4, 2, MOSS_DARK)
    # Glowing cyan rune sigils etched on side cheeks/plates
    for ry in (22, 40):
        c.rect(26, ry, 2, 2, KIP_CYAN_HI)
        c.rect(30, ry, 2, 2, KIP_CYAN)

    # 3. Expressive oddly cute ancient rune golem face (carved stone brow & deep glowing anime eyes!)
    c.poly([(27, 25), (42, 25), (44, 33), (41, 39), (28, 39), (26, 32)], WARDEN_DK)
    c.rect(28, 26, 14, 12, OUTLINE)
    # Carved ancient stone brow ridge + bronze crown gem
    c.rect(27, 24, 16, 3, WARDEN_HI)
    c.rect(27, 26, 16, 1, BRONZE_HI)
    c.poly([(35, 20), (38, 23), (35, 26), (32, 23)], HEART_HI if frame == 1 else HEART_GOLD)
    c.px(35, 22, WHITE)
    # Large expressive glossy glowing golden-cyan anime rune eyes (4x4)!
    for ex in (29, 37):
        c.rect(ex, 28, 4, 5, KIP_CYAN_SH)
        c.rect(ex, 29, 4, 4, KIP_CYAN)
        c.rect(ex + 1, 31, 2, 2, KIP_CYAN_HI)
        c.rect(ex, 28, 2, 2, WHITE)  # big anime catchlight!
        c.px(ex + 3, 32, WHITE)
        # Slanted noble/cute stone brow corners
        c.px(ex + (3 if ex == 29 else 0), 28, WARDEN_HI)
    # Subtle glowing rune chin mark (stoic ancient golem!)
    c.poly([(35, 35), (37, 37), (35, 39), (33, 37)], KIP_CYAN if frame == 0 else HEART_HI)

    # 4. TWIN CHUNKY STONE BASTION SHIELDS on +X (RIGHT) front!
    # Upper-Right Bastion Shield
    up_sh = [
        (43, 8 - sh_shift), (53, 11 - sh_shift), (58, 18 - sh_shift),
        (58, 29), (47, 30), (44, 20 - sh_shift)
    ]
    c.poly(up_sh, WARDEN_MID)
    c.poly([(45, 10 - sh_shift), (52, 12 - sh_shift), (56, 19 - sh_shift), (56, 28), (49, 28), (46, 19 - sh_shift)], WARDEN_HI)
    # Carved bronze trim & glowing cyan rune chevron on upper shield
    c.line(44, 9 - sh_shift, 53, 11 - sh_shift, BRONZE_HI, 2)
    c.line(53, 11 - sh_shift, 57, 19 - sh_shift, BRONZE_MID, 2)
    c.line(57, 19 - sh_shift, 57, 29, BRONZE_SH, 2)
    c.line(49, 17 - sh_shift, 53, 21 - sh_shift, KIP_CYAN_HI, 2)
    c.line(53, 21 - sh_shift, 49, 25 - sh_shift, KIP_CYAN, 2)
    c.px(52, 21 - sh_shift, WHITE)

    # Lower-Right Bastion Shield
    lo_sh = [
        (47, 34), (58, 35), (58, 46 + sh_shift),
        (53, 53 + sh_shift), (43, 56 + sh_shift), (44, 44 + sh_shift)
    ]
    c.poly(lo_sh, WARDEN_MID)
    c.poly([(49, 36), (56, 36), (56, 45 + sh_shift), (52, 52 + sh_shift), (45, 54 + sh_shift), (46, 45 + sh_shift)], WARDEN_HI)
    c.line(57, 35, 57, 45 + sh_shift, BRONZE_MID, 2)
    c.line(57, 45 + sh_shift, 53, 53 + sh_shift, BRONZE_SH, 2)
    c.line(53, 53 + sh_shift, 44, 55 + sh_shift, BRONZE_SH, 2)
    c.line(49, 39 + sh_shift, 53, 43 + sh_shift, KIP_CYAN_HI, 2)
    c.line(53, 43 + sh_shift, 49, 47 + sh_shift, KIP_CYAN, 2)
    c.px(52, 43 + sh_shift, WHITE)

    # Glowing energy seam between the twin shields
    c.line(48, 32, 56, 32, KIP_CYAN_HI if frame == 1 else KIP_CYAN, 2)
    aura.glow(54, 32, 7.0, KIP_CYAN, 110)

    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


# ==============================================================================
# 3. PICKUPS
# ==============================================================================

def _draw_pickup_xp() -> Canvas:
    """12x12 glowing emerald/cyan crystal shard."""
    c = Canvas(12, 12)
    c.poly([(6, 1), (10, 5), (6, 10), (2, 5)], EMERALD_MID)
    c.poly([(6, 1), (2, 5), (6, 6)], EMERALD_HI)
    c.poly([(6, 6), (10, 5), (6, 10)], EMERALD_SH)
    c.px(5, 3, WHITE); c.px(6, 4, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_pickup_shard() -> Canvas:
    """12x12 warm golden relic gear/coin."""
    c = Canvas(12, 12)
    # Tiny gear teeth around gold coin
    for gx, gy in ((5, 1), (6, 1), (5, 10), (6, 10), (1, 5), (1, 6), (10, 5), (10, 6)):
        c.px(gx, gy, KIP_GOLD_SH)
    c.shaded_ellipse(6, 6, 3.8, 3.8, KIP_GOLD_HI, KIP_GOLD, KIP_GOLD_SH)
    # Inner arcane rune glint
    c.rect(5, 5, 2, 2, KIP_GOLD_DK)
    c.px(4, 4, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_pickup_fusion_core() -> Canvas:
    """18x18 radiant prismatic star orb."""
    c = Canvas(18, 18)
    aura = Canvas(18, 18)
    cx, cy = 9, 9
    # 4-point prismatic star rays (cyan, gold, magenta, violet)
    c.poly([(cx, 1), (cx + 2, cy - 2), (cx, cy), (cx - 2, cy - 2)], KIP_CYAN_HI)
    c.poly([(cx, 16), (cx + 2, cy + 2), (cx, cy), (cx - 2, cy + 2)], VESP_VIO_HI)
    c.poly([(1, cy), (cx - 2, cy - 2), (cx, cy), (cx - 2, cy + 2)], KIP_GOLD_HI)
    c.poly([(16, cy), (cx + 2, cy - 2), (cx, cy), (cx + 2, cy + 2)], HAZ_PINK)
    # Diagonal crystal facets
    for dx, dy, col in ((-3, -3, KIP_GOLD), (3, -3, KIP_CYAN), (-3, 3, VESP_VIO), (3, 3, HAZ_MAGENTA)):
        c.rect(cx + dx - 1, cy + dy - 1, 2, 2, col)
    # Glowing pure-white prismatic core
    c.circle(cx, cy, 3.6, KIP_GOLD_HI)
    c.circle(cx, cy, 2.4, WHITE)
    aura.glow(cx, cy, 8.2, KIP_GOLD_HI, 130)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_pickup_heal() -> Canvas:
    """14x14 cute ruby dungeon heart-berry."""
    c = Canvas(14, 14)
    # Plump ruby heart lobes
    c.shaded_ellipse(4.8, 6.5, 3.2, 3.0, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
    c.shaded_ellipse(9.2, 6.5, 3.2, 3.0, BRAM_RED_HI, BRAM_RED, BRAM_RED_SH)
    c.poly([(2, 7), (12, 7), (7, 12)], BRAM_RED)
    c.poly([(3, 7), (7, 7), (7, 11)], BRAM_RED_HI)
    c.poly([(7, 8), (11, 7), (7, 12)], BRAM_RED_SH)
    # Glossy anime highlight!
    c.rect(4, 5, 2, 2, WHITE)
    c.px(5, 7, HAZ_PINK)
    # Cute green dungeon berry leaf crown on top!
    c.poly([(6, 4), (4, 2), (7, 3)], MOSS_LIGHT)
    c.poly([(8, 4), (10, 2), (7, 3)], MOSS_MID)
    c.apply_outline(OUTLINE)
    return c


# ==============================================================================
# 4. PROJECTILES (directional ones point RIGHT +X)
# ==============================================================================

def _draw_proj_rail_bolt() -> Canvas:
    """24x10 glowing cyan-white arcane arrow/bolt pointing +X."""
    c = Canvas(24, 10)
    aura = Canvas(24, 10)
    # Golden arcane fletching tail on -X (LEFT)
    c.poly([(1, 1), (7, 4), (4, 5), (7, 6), (1, 9), (3, 5)], KIP_GOLD)
    c.line(2, 2, 6, 4, KIP_GOLD_HI)
    # Vibrant cyan plasma shaft & arrowhead pointing +X (RIGHT)
    c.poly([(5, 3), (18, 2), (22, 5), (18, 8), (5, 7)], KIP_CYAN)
    c.poly([(7, 4), (19, 3), (21, 5), (19, 7), (7, 6)], KIP_CYAN_HI)
    # Pure white hot laser core
    c.line(6, 5, 20, 5, WHITE, 1)
    c.rect(14, 4, 5, 2, WHITE)
    aura.glow(16, 5, 5.0, KIP_CYAN, 110)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_proj_flak_pellet() -> Canvas:
    """10x10 fiery orange-gold slag pellet."""
    c = Canvas(10, 10)
    c.shaded_ellipse(5, 5, 3.6, 3.6, FLAME_CORE, FLAME_MID, FLAME_HOT)
    c.rect(4, 4, 2, 2, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_proj_spark_bolt() -> Canvas:
    """14x8 electric blue-gold rune spark pointing +X."""
    c = Canvas(14, 8)
    c.poly([(1, 4), (5, 1), (4, 3), (12, 4), (4, 5), (5, 7)], KIP_GOLD_HI)
    c.poly([(3, 4), (9, 2), (12, 4), (9, 6)], KIP_CYAN_HI)
    c.line(4, 4, 11, 4, WHITE, 1)
    c.apply_outline(OUTLINE)
    return c


def _draw_proj_enemy_orb() -> Canvas:
    """12x12 STRICTLY Hot Magenta (#FF2E7E) / Crimson (#FF3B30) orb with pure white core."""
    c = Canvas(12, 12)
    aura = Canvas(12, 12)
    c.circle(6, 6, 4.4, HAZ_CRIMSON)
    c.circle(6, 6, 3.5, HAZ_MAGENTA)
    c.circle(6, 6, 2.2, HAZ_PINK)
    c.rect(5, 5, 2, 2, WHITE)  # pure white high-visibility core!
    aura.glow(6, 6, 5.8, HAZ_MAGENTA, 95)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


def _draw_proj_enemy_needle() -> Canvas:
    """18x6 STRICTLY Hot Crimson-Magenta needle with pure white core pointing +X."""
    c = Canvas(18, 6)
    c.poly([(1, 3), (5, 1), (16, 3), (5, 5)], HAZ_CRIMSON)
    c.poly([(3, 3), (6, 2), (15, 3), (6, 4)], HAZ_MAGENTA)
    c.line(4, 3, 13, 3, WHITE, 1)
    c.apply_outline(OUTLINE)
    return c


# ==============================================================================
# 5. ARENA TILES
# ==============================================================================

def _draw_tile_floor() -> Canvas:
    """32x32 subtle desaturated deep slate/indigo cobblestone dungeon floor with faint moss & runes."""
    c = Canvas(32, 32, bg=DUNGEON_1)
    # 4 offset stone flagstones (seamless wrapping!)
    stones = [
        (1, 1, 14, 14),
        (17, 1, 14, 14),
        (1, 17, 20, 14),
        (23, 17, 8, 14),
    ]
    # Mortar lines (dark slate)
    c.rect(0, 0, 32, 1, DUNGEON_0)
    c.rect(0, 16, 32, 1, DUNGEON_0)
    c.rect(0, 0, 1, 32, DUNGEON_0)
    c.rect(16, 0, 1, 16, DUNGEON_0)
    c.rect(22, 16, 1, 16, DUNGEON_0)

    for idx, (x, y, w, h) in enumerate(stones):
        base = DUNGEON_2 if (idx % 2 == 0) else DUNGEON_1
        c.rect(x, y, w, h, base)
        # Subtle top-left bevel & bottom-right recess
        c.rect(x, y, w, 1, lerp_col(base, DUNGEON_3, 0.55))
        c.rect(x, y, 1, h, lerp_col(base, DUNGEON_3, 0.35))
        c.rect(x, y + h - 1, w, 1, DUNGEON_0)
        c.rect(x + w - 1, y, 1, h, DUNGEON_0)

    # Subtle stone texture flecks & hairline cracks (low contrast so gameplay pops!)
    for sy in range(2, 31, 3):
        for sx in range(2, 31, 5):
            if (sx + sy) % 4 == 0 and c.get(sx, sy) in (DUNGEON_1, DUNGEON_2):
                c.px(sx, sy, lerp_col(c.get(sx, sy), DUNGEON_3, 0.25))
    cracks = [
        (5, 6), (6, 7), (7, 7), (8, 8),
        (24, 9), (25, 10), (25, 11),
        (11, 22), (12, 23), (13, 23),
    ]
    for cx, cy in cracks:
        c.px(cx, cy, DUNGEON_0)
    # Tiny muted mossy corner specks
    for mx, my in ((1, 15), (2, 15), (1, 14), (16, 1), (17, 1), (22, 17), (23, 17)):
        c.px(mx, my, MOSS_DARK)
    c.px(1, 15, MOSS_MID)
    c.px(22, 17, MOSS_MID)
    # Very subtle ancient floor rune etching in one flagstone
    rune_col = lerp_col(DUNGEON_2, KIP_CYAN_DK, 0.22)
    for rx, ry in ((7, 21), (8, 22), (7, 23), (6, 22), (7, 22)):
        c.px(rx, ry, rune_col)
    return c


def _draw_tile_wall() -> Canvas:
    """32x32 industrial dungeon masonry stone block (#3C4663) with crisp rune bevels."""
    c = Canvas(32, 32, bg=WALL_BASE)
    # Outer dark border & strong stone bevel
    c.frame_rect(0, 0, 32, 32, DUNGEON_0)
    c.rect(1, 1, 30, 2, WALL_LIGHT)
    c.rect(1, 1, 2, 30, WALL_LIGHT)
    c.rect(1, 29, 30, 2, WALL_DARK)
    c.rect(29, 1, 2, 30, WALL_DARK)

    # Two masonry courses with staggered vertical mortar
    c.rect(1, 15, 30, 2, WALL_DARK)
    c.rect(1, 17, 30, 1, WALL_LIGHT)
    c.rect(15, 1, 2, 14, WALL_DARK)
    c.rect(17, 3, 1, 12, WALL_LIGHT)
    c.rect(7, 17, 2, 12, WALL_DARK)
    c.rect(23, 17, 2, 12, WALL_DARK)

    # Crisp glowing cyan rune inlay channel along center trim!
    c.rect(3, 15, 26, 2, KIP_CYAN_DK)
    for rx in range(5, 27, 4):
        c.rect(rx, 15, 2, 2, KIP_CYAN)
    c.px(9, 15, KIP_CYAN_HI)
    c.px(21, 15, KIP_CYAN_HI)

    # Corner brass rivets & tiny moss detail
    for rx, ry in ((4, 4), (27, 4), (4, 27), (27, 27)):
        c.px(rx, ry, STEEL_HI)
        c.px(rx + 1, ry + 1, WALL_DARK)
    c.rect(2, 2, 3, 2, MOSS_DARK); c.px(3, 2, MOSS_MID)
    return c


def _draw_tile_bumper() -> Canvas:
    """28x28 bouncy octagonal glowing cyan rune bumper."""
    c = Canvas(28, 28)
    aura = Canvas(28, 28)
    cx, cy = 14, 14

    def oct_pts(r: float) -> List[Tuple[float, float]]:
        return [
            (cx + r * math.cos(math.radians(22.5 + i * 45)),
             cy + r * math.sin(math.radians(22.5 + i * 45)))
            for i in range(8)
        ]

    # Outer bronze/stone bumper ring
    c.poly(oct_pts(11.6), WALL_DARK)
    c.poly(oct_pts(10.5), WALL_BASE)
    c.poly(oct_pts(9.5), KIP_CYAN_DK)
    # Bright glowing cyan elastic bounce ring!
    c.poly(oct_pts(8.5), KIP_CYAN)
    c.poly(oct_pts(7.2), KIP_CYAN_HI)
    c.poly(oct_pts(5.8), DUNGEON_2)
    # Center arcane bounce star sigil
    c.poly([(cx, cy - 4), (cx + 1.5, cy - 1.5), (cx + 4, cy), (cx + 1.5, cy + 1.5),
            (cx, cy + 4), (cx - 1.5, cy + 1.5), (cx - 4, cy), (cx - 1.5, cy - 1.5)], KIP_CYAN_HI)
    c.rect(cx - 1, cy - 1, 2, 2, WHITE)
    # 4 corner bounce bolts
    for dx, dy in ((-7, -7), (7, -7), (-7, 7), (7, 7)):
        c.px(cx + dx, cy + dy, KIP_GOLD_HI)
    aura.glow(cx, cy, 13.0, KIP_CYAN, 115)
    c.apply_outline(OUTLINE)
    c.blit_behind(aura)
    return c


# ==============================================================================
# 6. 24x24 TRAIT & APEX FUSION ICONS (assets/sprites/icons/)
# ==============================================================================

def _icon_base_badge(c: Canvas, bg_top: RGBA, bg_bot: RGBA, rim_col: RGBA, golden: bool = False) -> None:
    """Optional crisp chamfered pixel-art medallion backing so icons look stunning on dark cards."""
    for y in range(2, 22):
        t = (y - 2) / 19.0
        col = lerp_col(bg_top, bg_bot, t)
        inset = 2 if y in (2, 21) else (1 if y in (3, 20) else 0)
        for x in range(2 + inset, 22 - inset):
            c.px(x, y, col)
    # Chamfered inner rim
    c.line(4, 2, 19, 2, rim_col)
    c.line(4, 21, 19, 21, lerp_col(rim_col, OUTLINE, 0.45))
    c.line(2, 4, 2, 19, rim_col)
    c.line(21, 4, 21, 19, lerp_col(rim_col, OUTLINE, 0.45))
    c.px(3, 3, rim_col); c.px(20, 3, rim_col)
    c.px(3, 20, lerp_col(rim_col, OUTLINE, 0.45)); c.px(20, 20, lerp_col(rim_col, OUTLINE, 0.45))
    if golden:
        # Extra radiant corner sparkles for Apex Fusions!
        for sx, sy in ((4, 4), (19, 4), (4, 19), (19, 19)):
            c.px(sx, sy, WHITE)


def _draw_icon_wall_spark() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, DUNGEON_3, DUNGEON_0, KIP_CYAN)
    # Stone wall on left
    c.rect(4, 4, 5, 16, WALL_BASE)
    c.rect(4, 4, 5, 2, WALL_LIGHT)
    c.rect(4, 11, 5, 1, WALL_DARK)
    # Crackling cyan-gold lightning bolt sparking perpendicular to right!
    c.line(9, 12, 13, 8, KIP_CYAN, 2)
    c.line(13, 8, 12, 13, KIP_GOLD_HI, 2)
    c.line(12, 13, 19, 10, KIP_CYAN_HI, 2)
    c.line(10, 12, 13, 9, WHITE, 1)
    c.line(13, 12, 18, 10, WHITE, 1)
    c.circle(9, 12, 2.2, KIP_GOLD_HI)
    c.px(9, 12, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_shockwave_brake() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, DUNGEON_3, DUNGEON_0, KIP_GOLD)
    # Expanding concentric blast rings!
    for ang in range(0, 360, 15):
        rad = math.radians(ang)
        c.px(12 + 7.5 * math.cos(rad), 12 + 7.5 * math.sin(rad), KIP_CYAN)
        c.px(12 + 5.0 * math.cos(rad), 12 + 5.0 * math.sin(rad), KIP_GOLD_HI)
    # Radial impact burst rays
    for ang in range(0, 360, 45):
        rad = math.radians(ang)
        c.line(12 + 3 * math.cos(rad), 12 + 3 * math.sin(rad),
               12 + 8 * math.cos(rad), 12 + 8 * math.sin(rad), WHITE, 1)
    c.circle(12, 12, 3.0, KIP_GOLD)
    c.circle(12, 12, 1.8, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_cryo_wake() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, ICE_DK, DUNGEON_0, ICE_MID)
    # Crisp pixel snowflake / frost crystal!
    c.line(12, 5, 12, 18, ICE_MID, 2)
    c.line(5, 12, 18, 12, ICE_MID, 2)
    c.line(7, 7, 16, 16, ICE_SH, 2)
    c.line(16, 7, 7, 16, ICE_SH, 2)
    c.line(12, 5, 12, 18, WHITE, 1)
    c.line(5, 12, 18, 12, WHITE, 1)
    # Snowflake tips
    for tx, ty in ((10, 6), (14, 6), (10, 17), (14, 17), (6, 10), (6, 14), (17, 10), (17, 14)):
        c.px(tx, ty, ICE_HI)
    c.circle(12, 12, 2.2, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_split_shot() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, DUNGEON_3, DUNGEON_0, KIP_CYAN_HI)
    # 3 fanning arcane bolts splitting from left-bottom to top-right, right, bottom-right
    c.line(5, 12, 17, 6, KIP_CYAN, 2)
    c.line(5, 12, 19, 12, KIP_GOLD_HI, 2)
    c.line(5, 12, 17, 18, KIP_CYAN, 2)
    c.line(6, 12, 18, 12, WHITE, 1)
    # Arrowheads
    for ax, ay in ((17, 6), (19, 12), (17, 18)):
        c.circle(ax, ay, 1.4, WHITE)
    c.circle(6, 12, 2.2, KIP_GOLD)
    c.px(6, 12, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_phase_graze() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, VESP_VIO_DK, DUNGEON_0, KIP_CYAN)
    # Ghostly cyan dash afterimages curving around a hot magenta enemy bullet!
    c.circle(7, 15, 2.8, KIP_CYAN_DK)
    c.circle(10, 11, 3.0, KIP_CYAN)
    c.circle(14, 7, 3.2, KIP_CYAN_HI)
    c.px(14, 7, WHITE)
    # Hot magenta bullet being grazed!
    c.circle(16, 15, 3.0, HAZ_MAGENTA)
    c.rect(15, 14, 2, 2, WHITE)
    # Golden graze spark right between them!
    c.px(13, 12, KIP_GOLD_HI); c.px(14, 11, WHITE); c.px(12, 13, KIP_GOLD)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_kinetic_leech() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, BRAM_RED_DK, DUNGEON_0, BRAM_RED_HI)
    # Swirling crimson-gold kinetic siphon orb with cute ruby heart core & wisps
    c.circle(12, 12, 5.2, BRAM_RED)
    c.circle(11, 11, 3.2, BRAM_RED_HI)
    c.circle(12, 12, 2.0, KIP_GOLD_HI)
    c.px(11, 11, WHITE)
    # Incoming soul-leech swirl arcs
    c.line(5, 8, 9, 6, KIP_CYAN_HI, 1)
    c.line(19, 16, 15, 18, KIP_CYAN_HI, 1)
    c.line(6, 17, 8, 14, FLAME_MID, 1)
    c.line(18, 7, 16, 10, FLAME_MID, 1)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_overclock_capacitor() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, VOLT_AMB_DK, DUNGEON_0, KIP_GOLD_HI)
    # Ornate glowing Tier-4 Overcharge Rune Battery / Lightning Bolt!
    c.poly([(13, 4), (7, 13), (12, 13), (10, 20), (17, 11), (12, 11)], KIP_GOLD)
    c.poly([(13, 5), (9, 12), (12, 12), (11, 18), (15, 12), (12, 12)], WHITE)
    # Four glowing charge chevrons on sides
    for cy in (7, 11, 15):
        c.px(5, cy, KIP_CYAN_HI)
        c.px(18, cy, KIP_CYAN_HI)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_gravity_snare() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, VESP_VIO_DK, DUNGEON_0, VESP_VIO_HI)
    # Swirling arcane vortex spiral pulling stars inward!
    for s in range(55):
        t = s / 54.0
        ang = t * math.pi * 4.2
        r = 7.5 * (1.0 - t)
        col = VESP_VIO_HI if s % 2 == 0 else KIP_CYAN_HI
        c.px(12 + r * math.cos(ang), 12 + r * math.sin(ang), col)
    c.circle(12, 12, 2.3, OUTLINE)
    c.px(12, 12, WHITE)
    c.apply_outline(OUTLINE)
    return c


# --- 5 APEX FUSION ICONS (Radiant Golden Rim!) ---

def _draw_icon_prism_storm() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, VESP_VIO_DK, DUNGEON_0, KIP_GOLD_HI, golden=True)
    # Radiant diamond prism refracting rainbow fan of beams!
    c.line(12, 12, 19, 6, KIP_CYAN_HI, 2)
    c.line(12, 12, 20, 12, KIP_GOLD_HI, 2)
    c.line(12, 12, 19, 18, HAZ_PINK, 2)
    c.line(4, 12, 10, 12, WHITE, 2)
    c.poly([(11, 6), (15, 12), (11, 18), (7, 12)], KIP_CYAN)
    c.poly([(11, 8), (13, 12), (11, 16), (9, 12)], WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_shatter_nova() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, ICE_DK, DUNGEON_0, KIP_GOLD_HI, golden=True)
    # Exploding ice nova star + golden shockwave ring!
    for ang in range(0, 360, 45):
        rad = math.radians(ang)
        c.poly([
            (12 + 2 * math.cos(rad + 0.35), 12 + 2 * math.sin(rad + 0.35)),
            (12 + 8.5 * math.cos(rad), 12 + 8.5 * math.sin(rad)),
            (12 + 2 * math.cos(rad - 0.35), 12 + 2 * math.sin(rad - 0.35)),
        ], ICE_MID if ang % 90 == 0 else KIP_GOLD_HI)
    c.circle(12, 12, 3.4, ICE_HI)
    c.circle(12, 12, 2.0, WHITE)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_chrono_surge() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, KIP_CYAN_DK, DUNGEON_0, KIP_GOLD_HI, golden=True)
    # Golden hourglass / pocket-clock engulfed in cyan time-lightning!
    c.rect(7, 5, 10, 2, KIP_GOLD_HI)
    c.rect(7, 17, 10, 2, KIP_GOLD_HI)
    c.poly([(8, 7), (16, 7), (12, 12)], KIP_CYAN_HI)
    c.poly([(12, 12), (8, 17), (16, 17)], KIP_GOLD)
    c.px(12, 11, WHITE); c.px(12, 13, WHITE)
    # Crackling time-lightning halo
    c.line(5, 9, 8, 11, WHITE, 1)
    c.line(19, 14, 16, 12, WHITE, 1)
    c.px(5, 15, KIP_CYAN_HI); c.px(18, 8, KIP_CYAN_HI)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_singularity_pinball() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, VESP_VIO_DK, DUNGEON_0, KIP_GOLD_HI, golden=True)
    # Glowing violet-gold accretion ring around pitch-dark singularity core + orbiting pinball!
    c.ellipse(12, 12, 7.5, 4.2, VESP_VIO_HI)
    c.ellipse(12, 12, 6.2, 3.0, KIP_GOLD_HI)
    c.circle(12, 12, 3.8, VESP_VIO)
    c.circle(12, 12, 2.6, OUTLINE)
    # Glowing cyan pinball orbiting fast
    c.circle(18, 9, 1.8, WHITE)
    c.px(16, 8, KIP_CYAN_HI)
    c.circle(6, 15, 1.4, KIP_GOLD_HI)
    c.apply_outline(OUTLINE)
    return c


def _draw_icon_seismic_resonance() -> Canvas:
    c = Canvas(24, 24)
    _icon_base_badge(c, WALL_DARK, DUNGEON_0, KIP_GOLD_HI, golden=True)
    # Twin glowing rune obelisks echoing synchronized golden-cyan shockwave rings!
    c.rect(5, 7, 4, 11, WALL_LIGHT)
    c.rect(6, 9, 2, 7, KIP_CYAN_HI)
    c.rect(15, 7, 4, 11, WALL_LIGHT)
    c.rect(16, 9, 2, 7, KIP_CYAN_HI)
    # Echoing resonance waves between & around them
    c.line(10, 10, 14, 10, KIP_GOLD_HI, 1)
    c.line(9, 12, 15, 12, WHITE, 2)
    c.line(10, 14, 14, 14, KIP_GOLD_HI, 1)
    c.line(7, 5, 17, 5, KIP_GOLD, 1)
    c.line(7, 19, 17, 19, KIP_GOLD, 1)
    c.apply_outline(OUTLINE)
    return c


# ==============================================================================
# ASSET MANIFEST & BUILDER
# ==============================================================================

def generate_all(output_root: Path, preview_path: Optional[Path] = None) -> List[Tuple[str, int, int, bool]]:
    """
    Generate every required PNG asset under `output_root` (`assets/sprites`).
    Returns manifest tuples: (rel_path, expected_w, expected_h, expects_alpha)
    """
    assets: List[Tuple[str, Canvas, bool]] = [
        # Heroes (6 frames x 32x32 = 192x32)
        ("kip_sheet.png", pack_strip([_draw_kip_frame(i) for i in range(6)]), True),
        ("bramble_sheet.png", pack_strip([_draw_bramble_frame(i) for i in range(6)]), True),
        ("vesper_sheet.png", pack_strip([_draw_vesper_frame(i) for i in range(6)]), True),
        ("volt_sheet.png", pack_strip([_draw_volt_frame(i) for i in range(6)]), True),

        # Enemies & Bosses (2 frames each)
        ("shadow_bat.png", pack_strip([_draw_shadow_bat(0), _draw_shadow_bat(1)]), True),
        ("shield_slime.png", pack_strip([_draw_shield_slime(0), _draw_shield_slime(1)]), True),
        ("rune_totem.png", pack_strip([_draw_rune_totem(0), _draw_rune_totem(1)]), True),
        ("lantern_eye.png", pack_strip([_draw_lantern_eye(0), _draw_lantern_eye(1)]), True),
        ("puffer_shroom.png", pack_strip([_draw_puffer_shroom(0), _draw_puffer_shroom(1)]), True),
        ("royal_slime.png", pack_strip([_draw_royal_slime(0), _draw_royal_slime(1)]), True),
        ("crystal_warden.png", pack_strip([_draw_crystal_warden(0), _draw_crystal_warden(1)]), True),

        # Pickups
        ("pickup_xp.png", _draw_pickup_xp(), True),
        ("pickup_shard.png", _draw_pickup_shard(), True),
        ("pickup_fusion_core.png", _draw_pickup_fusion_core(), True),
        ("pickup_heal.png", _draw_pickup_heal(), True),

        # Projectiles
        ("proj_rail_bolt.png", _draw_proj_rail_bolt(), True),
        ("proj_flak_pellet.png", _draw_proj_flak_pellet(), True),
        ("proj_spark_bolt.png", _draw_proj_spark_bolt(), True),
        ("proj_enemy_orb.png", _draw_proj_enemy_orb(), True),
        ("proj_enemy_needle.png", _draw_proj_enemy_needle(), True),

        # Arena Tiles
        ("tile_floor.png", _draw_tile_floor(), False),
        ("tile_wall.png", _draw_tile_wall(), False),
        ("tile_bumper.png", _draw_tile_bumper(), True),

        # 8 Trait Icons (24x24)
        ("icons/wall_spark.png", _draw_icon_wall_spark(), True),
        ("icons/shockwave_brake.png", _draw_icon_shockwave_brake(), True),
        ("icons/cryo_wake.png", _draw_icon_cryo_wake(), True),
        ("icons/split_shot.png", _draw_icon_split_shot(), True),
        ("icons/phase_graze.png", _draw_icon_phase_graze(), True),
        ("icons/kinetic_leech.png", _draw_icon_kinetic_leech(), True),
        ("icons/overclock_capacitor.png", _draw_icon_overclock_capacitor(), True),
        ("icons/gravity_snare.png", _draw_icon_gravity_snare(), True),

        # 5 Apex Fusion Icons (24x24)
        ("icons/prism_storm.png", _draw_icon_prism_storm(), True),
        ("icons/shatter_nova.png", _draw_icon_shatter_nova(), True),
        ("icons/chrono_surge.png", _draw_icon_chrono_surge(), True),
        ("icons/singularity_pinball.png", _draw_icon_singularity_pinball(), True),
        ("icons/seismic_resonance.png", _draw_icon_seismic_resonance(), True),
    ]

    manifest: List[Tuple[str, int, int, bool]] = []
    for rel, canvas, expects_alpha in assets:
        out_file = output_root / rel
        canvas.save_png(out_file)
        manifest.append((rel, canvas.w, canvas.h, expects_alpha))

    if preview_path is not None:
        _write_contact_sheet(assets, preview_path, scale=3)

    return manifest


def _write_contact_sheet(
    assets: Sequence[Tuple[str, Canvas, bool]],
    preview_path: Path,
    scale: int = 3,
) -> None:
    """Write a crisp zoomed-in contact sheet on dark dungeon slate so we can visually inspect every pixel!"""
    pad = 6
    max_row_w = 240
    rows: List[List[Canvas]] = []
    cur_row: List[Canvas] = []
    cur_w = pad
    for _, cv, _ in assets:
        if cur_row and cur_w + cv.w + pad > max_row_w:
            rows.append(cur_row)
            cur_row = [cv]
            cur_w = pad + cv.w + pad
        else:
            cur_row.append(cv)
            cur_w += cv.w + pad
    if cur_row:
        rows.append(cur_row)

    total_h = pad + sum(max(c.h for c in r) + pad for r in rows)
    sheet = Canvas(max_row_w, total_h, bg=DUNGEON_1)
    y = pad
    for r in rows:
        x = pad
        rh = max(c.h for c in r)
        for cv in r:
            # Subtle box behind each sprite
            sheet.frame_rect(x - 1, y - 1, cv.w + 2, cv.h + 2, DUNGEON_3)
            sheet.blit(cv, x, y)
            x += cv.w + pad
        y += rh + pad
    sheet.scale_nearest(scale).save_png(preview_path)


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "assets" / "sprites"
    preview_arg: Optional[Path] = None
    for i, arg in enumerate(sys.argv[1:]):
        if arg == "--preview" and i + 2 <= len(sys.argv[1:]):
            preview_arg = Path(sys.argv[i + 2])

    manifest = generate_all(out_dir, preview_path=preview_arg)

    print(f"Generated {len(manifest)} PNG sprites under {out_dir}")
    errors = 0
    for rel, exp_w, exp_h, expects_alpha in manifest:
        fpath = out_dir / rel
        if not fpath.exists():
            print(f"  [FAIL] missing: {rel}")
            errors += 1
            continue
        w, h, opaque, transp = verify_png_file(fpath)
        ok_dim = (w == exp_w and h == exp_h)
        ok_nonempty = opaque > 0
        ok_alpha = (transp > 0) if expects_alpha else (transp == 0)
        status = "OK" if (ok_dim and ok_nonempty and ok_alpha) else "FAIL"
        if status != "OK":
            errors += 1
        print(f"  [{status}] {rel:32s} {w:3d}x{h:<3d} opaque={opaque:5d} transp={transp:5d}")

    if preview_arg is not None:
        print(f"Preview contact sheet written to: {preview_arg}")

    if errors > 0:
        print(f"\nFAILED with {errors} asset verification error(s)!")
        return 1
    print("\nALL SPRITES VERIFIED CLEAN!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
