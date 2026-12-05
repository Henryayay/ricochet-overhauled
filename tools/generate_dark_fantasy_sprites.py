#!/usr/bin/env python3
"""
Ricochet Zero — Gritty Dark-Fantasy Pixel-Art Generator
Aesthetic: Dead Cells / Enter the Gungeon — torchlit weathered stone, sharp hooded hunters,
ironclad crypt monsters, heavy 4-tone steel/crimson/ember shading, crisp #08060A outlines.
Zero external dependencies (pure Python 3 stdlib).
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import List, Tuple

RGBA = Tuple[int, int, int, int]

def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)

OUTLINE   = hx("#08060A")
INK_DARK  = hx("#120E14")
STONE_0   = hx("#161418")
STONE_1   = hx("#1F1C21")
STONE_2   = hx("#2A262C")
STONE_3   = hx("#3B353D")
STONE_HI  = hx("#524A52")
IRON_0    = hx("#1B1D22")
IRON_1    = hx("#2E3138")
IRON_2    = hx("#4B505A")
IRON_3    = hx("#767D8A")
STEEL_HI  = hx("#B6BECB")
BONE_DK   = hx("#786E62")
BONE_MID  = hx("#B8AB98")
BONE_HI   = hx("#E6DCC8")
CRIM_0    = hx("#4A0E12")
CRIM_1    = hx("#8C191F")
CRIM_2    = hx("#CE2B28")
CRIM_HI   = hx("#FF5D47")
EMBER_0   = hx("#6E240B")
EMBER_1   = hx("#C24914")
EMBER_2   = hx("#F58220")
EMBER_HI  = hx("#FFD166")
GOLD_DK   = hx("#6E4B16")
GOLD_MID  = hx("#B8862D")
GOLD_HI   = hx("#F2C96B")
CYAN_DK   = hx("#16485A")
CYAN_MID  = hx("#3898B0")
CYAN_HI   = hx("#8BE3F2")
CLOAK_0   = hx("#15171F")
CLOAK_1   = hx("#232734")
CLOAK_2   = hx("#363D4F")
CLOAK_HI  = hx("#535D75")
VIO_0     = hx("#201228")
VIO_1     = hx("#3D214C")
VIO_2     = hx("#68397E")
VIO_HI    = hx("#A668C4")
WHITE     = hx("#FFF7E8")


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)

    def set(self, x: int, y: int, col: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            a = col[3]
            if a == 0:
                return
            i = (y * self.w + x) * 4
            if a == 255 or self.buf[i + 3] == 0:
                self.buf[i:i + 4] = bytes(col)
            else:
                fa = a / 255.0
                inv = 1.0 - fa
                self.buf[i] = int(col[0] * fa + self.buf[i] * inv)
                self.buf[i + 1] = int(col[1] * fa + self.buf[i + 1] * inv)
                self.buf[i + 2] = int(col[2] * fa + self.buf[i + 2] * inv)
                self.buf[i + 3] = min(255, int(a + self.buf[i + 3] * inv))

    def get_a(self, x: int, y: int) -> int:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.buf[(y * self.w + x) * 4 + 3]
        return 0

    def rect(self, x: int, y: int, w: int, h: int, col: RGBA) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, col)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col: RGBA) -> None:
        x0, x1 = int(cx - rx - 1), int(cx + rx + 2)
        y0, y1 = int(cy - ry - 1), int(cy + ry + 2)
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                dx = (xx + 0.5 - cx) / max(rx, 0.1)
                dy = (yy + 0.5 - cy) / max(ry, 0.1)
                if dx * dx + dy * dy <= 1.0:
                    self.set(xx, yy, col)

    def line(self, x0: int, y0: int, x1: int, y1: int, col: RGBA, thick: int = 1) -> None:
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for s in range(steps + 1):
            t = s / steps
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            if thick <= 1:
                self.set(x, y, col)
            else:
                r = thick // 2
                self.rect(x - r, y - r, thick, thick, col)

    def poly(self, pts: List[Tuple[float, float]], col: RGBA) -> None:
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        y0, y1 = max(0, int(min(ys))), min(self.h - 1, int(max(ys)) + 1)
        n = len(pts)
        for y in range(y0, y1 + 1):
            fy = y + 0.5
            xs: List[float] = []
            for i in range(n):
                x1p, y1p = pts[i]
                x2p, y2p = pts[(i + 1) % n]
                if (y1p <= fy < y2p) or (y2p <= fy < y1p):
                    xs.append(x1p + (fy - y1p) * (x2p - x1p) / (y2p - y1p))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(max(0, int(xs[i])), min(self.w, int(xs[i + 1]) + 1)):
                    self.set(x, y, col)

    def outline(self, col: RGBA = OUTLINE) -> None:
        marks: List[Tuple[int, int]] = []
        for y in range(self.h):
            for x in range(self.w):
                if self.get_a(x, y) == 0:
                    if (
                        self.get_a(x - 1, y) > 120
                        or self.get_a(x + 1, y) > 120
                        or self.get_a(x, y - 1) > 120
                        or self.get_a(x, y + 1) > 120
                    ):
                        marks.append((x, y))
        for x, y in marks:
            self.set(x, y, col)

    def blit(self, dst_x: int, dst_y: int, src: "Canvas") -> None:
        for y in range(src.h):
            for x in range(src.w):
                i = (y * src.w + x) * 4
                a = src.buf[i + 3]
                if a > 0:
                    self.set(dst_x + x, dst_y + y, (src.buf[i], src.buf[i + 1], src.buf[i + 2], a))


def save_png(path: Path, canvas: Canvas) -> None:
    raw = bytearray()
    stride = canvas.w * 4
    for y in range(canvas.h):
        raw.append(0)
        start = y * stride
        raw.extend(canvas.buf[start:start + stride])
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)
    ihdr = struct.pack(">IIBBBBB", canvas.w, canvas.h, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


# ==============================================================================
# HEROES (6 frames x 32x32 = 192x32)
# [0,1] idle_focus | [2,3] flight_dash | [4] wall_squish | [5] brake_fire
# ==============================================================================

def make_hero_vael() -> Canvas:
    """Vael (kip_sheet.png): Hooded dark-fantasy crypt stalker w/ iron rail-bow."""
    sheet = Canvas(192, 32)
    for f in range(6):
        c = Canvas(32, 32)
        bob = 1 if f == 1 else (2 if f == 4 else 0)
        lean = 2 if f in (2, 3) else 0
        squish = (f == 4)

        # Flowing tattered dark cloak / scarf
        if f in (2, 3):
            tail_y = 14 if f == 2 else 17
            c.poly([(5, tail_y), (14, 12), (16, 22), (4, tail_y + 6)], CLOAK_0)
            c.poly([(6, tail_y + 1), (14, 13), (14, 19), (6, tail_y + 4)], CLOAK_1)
            c.line(4, tail_y + 1, 13, 14, CYAN_DK, 2)
            c.line(5, tail_y + 1, 12, 14, CYAN_MID, 1)
        else:
            c.poly([(8, 25), (11, 13 + bob), (21, 13 + bob), (24, 26)], CLOAK_0)
            c.poly([(10, 24), (12, 14 + bob), (20, 14 + bob), (22, 24)], CLOAK_1)
            c.line(12, 15 + bob, 11, 24, CLOAK_2, 1)

        # Boots
        c.rect(12, 24, 3, 4, IRON_0)
        c.rect(17, 24, 3, 4, IRON_0)
        c.set(13, 25, IRON_2)
        c.set(18, 25, IRON_2)

        # Armored leather torso & steel pauldron
        c.rect(11 + lean, 14 + bob, 10, 9 if not squish else 7, CLOAK_1)
        c.rect(12 + lean, 15 + bob, 8, 6, IRON_1)
        c.line(12 + lean, 16 + bob, 19 + lean, 19 + bob, GOLD_MID, 1)  # baldric strap
        c.rect(10 + lean, 13 + bob, 4, 4, IRON_2)  # shoulder plate
        c.set(11 + lean, 13 + bob, STEEL_HI)

        # Steel-cyan weathered scarf collar
        c.rect(11 + lean, 12 + bob, 10, 3, CYAN_DK)
        c.rect(12 + lean, 12 + bob, 8, 2, CYAN_MID)

        # Deep pointed hunter's hood (shadowed face, NO cute anime eyes)
        hx0 = 10 + lean
        hy0 = 4 + bob + (2 if squish else 0)
        c.poly([(hx0 + 6, hy0 - 1), (hx0 + 12, hy0 + 4), (hx0 + 11, hy0 + 10), (hx0 + 1, hy0 + 10), (hx0, hy0 + 4)], CLOAK_0)
        c.poly([(hx0 + 6, hy0), (hx0 + 11, hy0 + 4), (hx0 + 10, hy0 + 9), (hx0 + 2, hy0 + 9), (hx0 + 1, hy0 + 4)], CLOAK_2)
        c.line(hx0 + 5, hy0 + 1, hx0 + 2, hy0 + 5, CLOAK_HI, 1)
        # Shadowed hood cavity
        c.rect(hx0 + 3, hy0 + 4, 6, 5, OUTLINE)
        # Cold sharp glowing hunter visor eyes (tiny 2px slits)
        c.rect(hx0 + 4, hy0 + 6, 2, 1, CYAN_HI)
        c.rect(hx0 + 8, hy0 + 6, 2, 1, CYAN_HI)

        # Runed Iron Rail-Bow held right
        bx = 21 + lean
        by = 16 + bob
        c.line(bx, by - 5, bx + 4, by, IRON_2, 2)
        c.line(bx + 4, by, bx, by + 5, IRON_2, 2)
        c.set(bx + 4, by, STEEL_HI)
        c.line(bx - 1, by, bx + 5, by, GOLD_HI if f == 5 else IRON_3, 1)
        if f == 5:
            # Piercing muzzle flash
            c.ellipse(bx + 7, by, 3.2, 2.2, CYAN_MID)
            c.ellipse(bx + 7, by, 1.8, 1.2, WHITE)

        c.outline(OUTLINE)
        sheet.blit(f * 32, 0, c)
    return sheet


def make_hero_torin() -> Canvas:
    """Torin (bramble_sheet.png): Heavy ironclad breacher with furnace blunderbuss."""
    sheet = Canvas(192, 32)
    for f in range(6):
        c = Canvas(32, 32)
        bob = 1 if f == 1 else (2 if f == 4 else 0)
        lean = 2 if f in (2, 3) else 0

        # Furnace jet ember trail on dash
        if f in (2, 3):
            c.ellipse(7, 17 + bob, 4.5 if f == 2 else 3.2, 3.0, EMBER_1)
            c.ellipse(8, 17 + bob, 2.5, 1.8, EMBER_HI)

        # Heavy armored greaves
        c.rect(10, 23, 4, 5, IRON_0)
        c.rect(17, 23, 4, 5, IRON_0)
        c.rect(11, 24, 2, 3, IRON_2)
        c.rect(18, 24, 2, 3, IRON_2)

        # Broad crimson-plated torso & heavy iron pauldrons
        c.rect(9 + lean, 13 + bob, 14, 11, IRON_1)
        c.rect(11 + lean, 14 + bob, 10, 9, CRIM_1)
        c.rect(12 + lean, 15 + bob, 8, 5, CRIM_2)
        c.rect(14 + lean, 16 + bob, 4, 3, GOLD_MID)  # furnace grate emblem
        c.set(15 + lean, 17 + bob, EMBER_HI)
        # Pauldrons
        c.ellipse(10 + lean, 14 + bob, 3.5, 3.0, IRON_2)
        c.ellipse(21 + lean, 14 + bob, 3.5, 3.0, IRON_2)
        c.set(9 + lean, 13 + bob, STEEL_HI)

        # Iron Great-Helm with narrow burning ember visor slit
        hy = 5 + bob + (2 if f == 4 else 0)
        c.rect(11 + lean, hy, 10, 9, IRON_1)
        c.rect(12 + lean, hy + 1, 8, 7, IRON_2)
        c.rect(13 + lean, hy + 1, 5, 2, IRON_3)
        c.rect(12 + lean, hy + 4, 8, 2, OUTLINE)  # visor slit
        c.rect(13 + lean, hy + 4, 6, 1, EMBER_2)  # ember eyes
        c.rect(15 + lean, hy + 4, 2, 1, EMBER_HI)
        # Short crimson crest
        c.poly([(14 + lean, hy), (18 + lean, hy), (19 + lean, hy - 3), (13 + lean, hy - 2)], CRIM_2)

        # Heavy Blunderbuss cannon
        gx = 20 + lean
        gy = 17 + bob
        c.rect(gx - 2, gy - 2, 8, 4, IRON_0)
        c.rect(gx - 1, gy - 1, 7, 2, IRON_2)
        c.rect(gx + 5, gy - 3, 2, 6, GOLD_MID)
        if f == 5:
            c.ellipse(gx + 8, gy, 3.5, 4.0, EMBER_2)
            c.ellipse(gx + 8, gy, 2.0, 2.2, WHITE)

        c.outline(OUTLINE)
        sheet.blit(f * 32, 0, c)
    return sheet


def make_hero_vesper() -> Canvas:
    sheet = Canvas(192, 32)
    for f in range(6):
        c = Canvas(32, 32)
        bob = 1 if f == 1 else 0
        c.poly([(9, 26), (12, 13 + bob), (20, 13 + bob), (23, 26)], VIO_0)
        c.rect(12, 14 + bob, 8, 9, VIO_1)
        c.ellipse(16, 9 + bob, 5.0, 5.0, VIO_1)
        c.rect(13, 8 + bob, 6, 3, OUTLINE)
        c.rect(14, 9 + bob, 1, 1, CRIM_HI)
        c.rect(17, 9 + bob, 1, 1, CRIM_HI)
        c.ellipse(23, 17 + bob, 3.5, 3.5, IRON_3)
        c.ellipse(23, 17 + bob, 1.5, 1.5, OUTLINE)
        c.outline(OUTLINE)
        sheet.blit(f * 32, 0, c)
    return sheet


def make_hero_volt() -> Canvas:
    sheet = Canvas(192, 32)
    for f in range(6):
        c = Canvas(32, 32)
        bob = 1 if f == 1 else 0
        c.rect(9, 10 + bob, 14, 15, IRON_1)
        c.rect(10, 11 + bob, 12, 13, IRON_2)
        c.rect(11, 14 + bob, 10, 3, OUTLINE)
        c.rect(12, 15 + bob, 8, 1, GOLD_HI)
        c.rect(9, 10 + bob, 14, 2, GOLD_MID)
        c.rect(9, 23 + bob, 14, 2, GOLD_MID)
        c.outline(OUTLINE)
        sheet.blit(f * 32, 0, c)
    return sheet


# ==============================================================================
# ENEMIES (2 frames horizontal)
# ==============================================================================

def make_shadow_bat() -> Canvas:
    """Crypt Razorwing (24x24 x 2 = 48x24) — jagged wing wraith with bone crest."""
    sheet = Canvas(48, 24)
    for f in range(2):
        c = Canvas(24, 24)
        wy = -3 if f == 0 else 3
        # Jagged tattered bat wings
        c.poly([(11, 11), (3, 7 + wy), (1, 14 + wy), (6, 13 + wy), (9, 15)], VIO_0)
        c.poly([(11, 11), (4, 8 + wy), (3, 12 + wy), (8, 13)], VIO_1)
        c.poly([(13, 11), (21, 7 + wy), (23, 14 + wy), (18, 13 + wy), (15, 15)], VIO_0)
        c.poly([(13, 11), (20, 8 + wy), (21, 12 + wy), (16, 13)], VIO_1)
        # Lean dark body & skull mask
        c.ellipse(12, 12, 4.0, 4.5, CLOAK_0)
        c.ellipse(12, 10, 3.2, 2.8, BONE_MID)
        c.rect(10, 9, 4, 2, BONE_HI)
        # Piercing crimson eyes
        c.set(10, 11, CRIM_HI)
        c.set(13, 11, CRIM_HI)
        c.outline(OUTLINE)
        sheet.blit(f * 24, 0, c)
    return sheet


def make_shield_knight() -> Canvas:
    """Ironclad Vanguard (shield_slime.png, 32x32 x 2 = 64x32).
    Oriented facing RIGHT (+X) because rotate_sprite_to_facing=true!
    Heavy riveted shield on RIGHT (+X), glowing weak-spot core on LEFT (-X)."""
    sheet = Canvas(64, 32)
    for f in range(2):
        c = Canvas(32, 32)
        step = 1 if f == 1 else 0
        # Rear exposed glowing weak-spot core (LEFT side = back!)
        c.ellipse(7, 16, 4.0, 4.5, EMBER_0)
        c.ellipse(7, 16, 2.8, 3.2, CYAN_MID if f == 0 else CYAN_HI)
        c.set(6, 15, WHITE)

        # Dark armored torso & jagged pauldrons
        c.ellipse(15, 16, 7.5, 8.5, IRON_0)
        c.ellipse(15, 16, 6.0, 7.0, IRON_1)
        c.rect(11, 9 + step, 7, 4, IRON_2)
        c.rect(11, 19 - step, 7, 4, IRON_2)
        c.rect(12, 12, 6, 8, CRIM_1)
        c.rect(13, 13, 4, 6, IRON_2)
        # Crimson visor glow facing right
        c.rect(17, 14, 2, 4, OUTLINE)
        c.rect(18, 15, 1, 2, CRIM_HI)

        # Heavy riveted iron tower shield on FRONT (+X, right side)
        c.rect(21, 7, 5, 18, IRON_1)
        c.rect(22, 8, 4, 16, IRON_3)
        c.rect(24, 9, 2, 14, STEEL_HI)
        c.rect(22, 14, 4, 4, GOLD_MID)  # boss stud
        c.set(24, 15, GOLD_HI)
        c.set(22, 9, OUTLINE)
        c.set(22, 22, OUTLINE)

        c.outline(OUTLINE)
        sheet.blit(f * 32, 0, c)
    return sheet


def make_rune_totem() -> Canvas:
    """Cursed Obelisk (rune_totem.png, 28x28 x 2 = 56x28)."""
    sheet = Canvas(56, 28)
    for f in range(2):
        c = Canvas(28, 28)
        glow = EMBER_HI if f == 1 else EMBER_2
        # Heavy octagonal carved stone monolith
        c.poly([(8, 3), (20, 3), (24, 8), (24, 20), (20, 25), (8, 25), (4, 20), (4, 8)], STONE_1)
        c.poly([(9, 5), (19, 5), (22, 9), (22, 19), (19, 23), (9, 23), (6, 19), (6, 9)], STONE_2)
        c.rect(9, 6, 10, 3, STONE_HI)
        # Iron chain bands
        c.rect(5, 10, 18, 2, IRON_0)
        c.rect(5, 16, 18, 2, IRON_0)
        # Glowing carved center rune
        c.line(14, 8, 14, 20, glow, 2)
        c.line(10, 14, 18, 14, glow, 2)
        c.set(14, 14, WHITE)
        c.outline(OUTLINE)
        sheet.blit(f * 28, 0, c)
    return sheet


def make_lantern_eye() -> Canvas:
    """Brazier Watcher (lantern_eye.png, 24x24 x 2 = 48x24)."""
    sheet = Canvas(48, 24)
    for f in range(2):
        c = Canvas(24, 24)
        bob = 1 if f == 1 else 0
        # Wrought-iron lantern cage top & bottom
        c.poly([(8, 4 + bob), (16, 4 + bob), (19, 7 + bob), (5, 7 + bob)], IRON_2)
        c.rect(11, 2 + bob, 2, 3, IRON_3)
        c.rect(7, 17 + bob, 10, 3, IRON_1)
        # Glowing furnace glass core with sinister crimson slit eye
        c.rect(7, 7 + bob, 10, 10, EMBER_0)
        c.rect(8, 8 + bob, 8, 8, EMBER_1)
        c.ellipse(12, 12 + bob, 3.2, 3.2, EMBER_HI)
        c.rect(11, 10 + bob, 2, 5, CRIM_0)
        c.rect(11, 11 + bob, 2, 3, CRIM_HI)
        # Iron bars
        c.line(7, 7 + bob, 7, 17 + bob, IRON_2, 1)
        c.line(16, 7 + bob, 16, 17 + bob, IRON_2, 1)
        c.outline(OUTLINE)
        sheet.blit(f * 24, 0, c)
    return sheet


def make_puffer_shroom() -> Canvas:
    """Spiked Caltrop Fiend (puffer_shroom.png, 24x24 x 2 = 48x24)."""
    sheet = Canvas(48, 24)
    for f in range(2):
        c = Canvas(24, 24)
        pulse = 1 if f == 1 else 0
        # 8 jagged iron spikes radiating out
        for k in range(8):
            ang = k * math.pi / 4.0
            x1 = int(round(12 + math.cos(ang) * (9 + pulse)))
            y1 = int(round(12 + math.sin(ang) * (9 + pulse)))
            c.line(12, 12, x1, y1, IRON_3, 2)
            c.set(x1, y1, CRIM_HI)
        # Cracked charred iron mine core
        c.ellipse(12, 12, 6.2, 6.2, IRON_0)
        c.ellipse(12, 12, 4.8, 4.8, IRON_1)
        # Glowing crimson fissure
        c.line(9, 12, 15, 12, CRIM_2, 2)
        c.line(12, 9, 12, 15, CRIM_2, 1)
        c.set(12, 12, EMBER_HI)
        c.outline(OUTLINE)
        sheet.blit(f * 24, 0, c)
    return sheet


def make_dread_ironlord() -> Canvas:
    """Dread Ironlord Mini-Boss (royal_slime.png, 44x44 x 2 = 88x44).
    Facing RIGHT (+X): massive spiked iron shield in front, furnace core in back."""
    sheet = Canvas(88, 44)
    for f in range(2):
        c = Canvas(44, 44)
        shift = 1 if f == 1 else 0
        # Exposed rear molten core (LEFT side = weak spot)
        c.ellipse(8, 22, 5.5, 6.5, EMBER_0)
        c.ellipse(8, 22, 3.8, 4.5, CYAN_MID if f == 0 else CYAN_HI)
        c.ellipse(7, 21, 1.8, 2.0, WHITE)

        # Massive armored juggernaut body
        c.ellipse(21, 22, 12.0, 14.0, IRON_0)
        c.ellipse(21, 22, 10.0, 12.0, IRON_1)
        c.rect(14, 10 + shift, 13, 6, IRON_2)
        c.rect(14, 28 - shift, 13, 6, IRON_2)
        c.rect(15, 16, 11, 12, CRIM_1)
        c.rect(17, 18, 7, 8, IRON_2)
        # Crown horns & glowing helm visor
        c.poly([(18, 12), (24, 9), (26, 14)], GOLD_MID)
        c.poly([(18, 32), (24, 35), (26, 30)], GOLD_MID)
        c.rect(24, 18, 3, 8, OUTLINE)
        c.rect(25, 19, 2, 6, EMBER_HI)

        # Heavy spiked kite shield on FRONT (+X)
        c.poly([(30, 8), (37, 11), (39, 22), (37, 33), (30, 36)], IRON_1)
        c.poly([(31, 10), (36, 12), (38, 22), (36, 32), (31, 34)], IRON_3)
        c.line(35, 12, 37, 22, STEEL_HI, 2)
        c.line(37, 22, 35, 32, STEEL_HI, 2)
        c.ellipse(34, 22, 3.5, 4.5, GOLD_MID)
        c.set(35, 22, GOLD_HI)

        c.outline(OUTLINE)
        sheet.blit(f * 44, 0, c)
    return sheet


def make_obsidian_warden() -> Canvas:
    """The Obsidian Warden Boss (crystal_warden.png, 64x64 x 2 = 128x64).
    Facing RIGHT (+X): towering obsidian-iron golem with gilded mantle & burning core."""
    sheet = Canvas(128, 64)
    for f in range(2):
        c = Canvas(64, 64)
        pulse = 1 if f == 1 else 0
        # Exposed rear arcane crystal battery (LEFT = weak spot)
        c.poly([(6, 24), (15, 18), (18, 32), (15, 46), (6, 40)], CYAN_DK)
        c.poly([(8, 26), (14, 21), (16, 32), (14, 43), (8, 38)], CYAN_MID if f == 0 else CYAN_HI)
        c.ellipse(11, 32, 2.5, 4.5, WHITE)

        # Towering jagged obsidian carapace
        c.poly([(16, 12), (38, 8), (52, 20), (54, 32), (52, 44), (38, 56), (16, 52), (12, 32)], STONE_0)
        c.poly([(18, 15), (36, 12), (48, 22), (50, 32), (48, 42), (36, 52), (18, 49), (15, 32)], IRON_1)

        # Gilded iron armor wings (top/bottom)
        c.poly([(22, 10), (42, 6), (48, 16), (26, 20)], IRON_2)
        c.poly([(22, 54), (42, 58), (48, 48), (26, 44)], IRON_2)
        c.line(25, 12, 42, 9, GOLD_MID, 2)
        c.line(25, 52, 42, 55, GOLD_MID, 2)

        # Central furnace core & stern visor
        c.ellipse(32, 32, 10.0, 12.0, IRON_0)
        c.ellipse(32, 32, 7.5, 9.0, CRIM_1)
        c.ellipse(33, 32, 5.0 + pulse, 6.0 + pulse, EMBER_2)
        c.ellipse(34, 32, 2.5, 3.5, EMBER_HI)

        # Massive front obsidian shield plates (+X)
        c.poly([(46, 14), (56, 20), (58, 32), (56, 44), (46, 50), (43, 32)], IRON_2)
        c.poly([(48, 18), (54, 22), (56, 32), (54, 42), (48, 46)], IRON_3)
        c.line(53, 21, 55, 32, STEEL_HI, 2)
        c.line(55, 32, 53, 43, STEEL_HI, 2)
        c.rect(48, 29, 6, 6, GOLD_MID)
        c.rect(50, 31, 2, 2, EMBER_HI)

        c.outline(OUTLINE)
        sheet.blit(f * 64, 0, c)
    return sheet


# ==============================================================================
# TILES & PROJECTILES
# ==============================================================================

def make_tile_floor() -> Canvas:
    """Weathered dark crypt flagstones (32x32, seamless)."""
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, STONE_0)
    # Two staggered flagstone slabs
    c.rect(1, 1, 14, 14, STONE_1)
    c.rect(17, 1, 14, 14, STONE_1)
    c.rect(1, 17, 22, 14, STONE_1)
    c.rect(25, 17, 6, 14, STONE_1)
    # Subtle beveled stone tops
    c.line(2, 2, 13, 2, STONE_2)
    c.line(18, 2, 29, 2, STONE_2)
    c.line(2, 18, 21, 18, STONE_2)
    # Subtle grit & micro-cracks
    for (x, y, col) in [
        (5, 6, STONE_0), (6, 7, STONE_0), (7, 7, STONE_2),
        (22, 9, STONE_2), (24, 11, STONE_0), (11, 24, STONE_0),
        (12, 25, STONE_0), (18, 22, STONE_2), (28, 23, STONE_2),
    ]:
        c.set(x, y, col)
    return c


def make_tile_wall() -> Canvas:
    """Heavy dark rough-hewn crypt masonry (32x32, seamless)."""
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, OUTLINE)
    blocks = [(1, 1, 18, 9), (21, 1, 10, 9), (1, 12, 11, 9), (14, 12, 17, 9), (1, 23, 21, 8), (24, 23, 7, 8)]
    for bx, by, bw, bh in blocks:
        c.rect(bx, by, bw, bh, STONE_1)
        c.rect(bx + 1, by + 1, bw - 2, bh - 2, STONE_2)
        c.line(bx + 1, by + 1, bx + bw - 2, by + 1, STONE_3)
        c.line(bx + 1, by + bh - 1, bx + bw - 2, by + bh - 1, STONE_0)
    return c


def make_tile_bumper() -> Canvas:
    """Forged iron & ember-rune bumper pillar (28x28)."""
    c = Canvas(28, 28)
    c.ellipse(14, 14, 11.5, 11.5, IRON_0)
    c.ellipse(14, 14, 9.5, 9.5, IRON_2)
    c.ellipse(14, 14, 6.5, 6.5, IRON_1)
    c.ellipse(14, 14, 4.0, 4.0, EMBER_2)
    c.ellipse(14, 14, 2.0, 2.0, EMBER_HI)
    for ang_deg in (45, 135, 225, 315):
        r = math.radians(ang_deg)
        c.set(int(round(14 + math.cos(r) * 8)), int(round(14 + math.sin(r) * 8)), STEEL_HI)
    c.outline(OUTLINE)
    return c


def make_projectiles(out_dir: Path) -> None:
    # Rail Bolt (24x10)
    c = Canvas(24, 10)
    c.poly([(2, 5), (16, 2), (22, 5), (16, 8)], CYAN_MID)
    c.poly([(6, 5), (16, 3), (21, 5), (16, 7)], WHITE)
    c.outline(OUTLINE)
    save_png(out_dir / "proj_rail_bolt.png", c)

    # Flak Pellet (10x10)
    c = Canvas(10, 10)
    c.ellipse(5, 5, 3.2, 3.2, EMBER_1)
    c.ellipse(5, 5, 2.0, 2.0, EMBER_HI)
    c.set(5, 4, WHITE)
    c.outline(OUTLINE)
    save_png(out_dir / "proj_flak_pellet.png", c)

    # Spark Bolt (14x8)
    c = Canvas(14, 8)
    c.poly([(1, 4), (9, 1), (13, 4), (9, 7)], GOLD_HI)
    c.line(4, 4, 11, 4, WHITE, 2)
    c.outline(OUTLINE)
    save_png(out_dir / "proj_spark_bolt.png", c)

    # Enemy Orb (12x12) — menacing blood-crimson bullet with bright center
    c = Canvas(12, 12)
    c.ellipse(6, 6, 4.2, 4.2, CRIM_1)
    c.ellipse(6, 6, 3.0, 3.0, CRIM_HI)
    c.ellipse(5.5, 5.5, 1.5, 1.5, WHITE)
    c.outline(OUTLINE)
    save_png(out_dir / "proj_enemy_orb.png", c)

    # Enemy Needle (18x6)
    c = Canvas(18, 6)
    c.poly([(1, 3), (12, 1), (17, 3), (12, 5)], CRIM_2)
    c.line(5, 3, 15, 3, EMBER_HI, 1)
    c.outline(OUTLINE)
    save_png(out_dir / "proj_enemy_needle.png", c)


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    out = root / "assets" / "sprites"
    assets = {
        "kip_sheet.png": make_hero_vael(),
        "bramble_sheet.png": make_hero_torin(),
        "vesper_sheet.png": make_hero_vesper(),
        "volt_sheet.png": make_hero_volt(),
        "shadow_bat.png": make_shadow_bat(),
        "shield_slime.png": make_shield_knight(),
        "rune_totem.png": make_rune_totem(),
        "lantern_eye.png": make_lantern_eye(),
        "puffer_shroom.png": make_puffer_shroom(),
        "royal_slime.png": make_dread_ironlord(),
        "crystal_warden.png": make_obsidian_warden(),
        "tile_floor.png": make_tile_floor(),
        "tile_wall.png": make_tile_wall(),
        "tile_bumper.png": make_tile_bumper(),
    }
    for name, canvas in assets.items():
        save_png(out / name, canvas)
        print(f"Generated {name} ({canvas.w}x{canvas.h})")
    make_projectiles(out)
    print("Generated all dark-fantasy projectiles.")


if __name__ == "__main__":
    main()
