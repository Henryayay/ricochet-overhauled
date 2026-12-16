#!/usr/bin/env python3
"""
Ricochet Zero — Zone 2 (Sunken Temple) Combat Sprite, Unique Bosses & Icon Generator
Generates crisp 2x pixel art into art_production_kit/zone2_art_staging/:
  - 5 Standard Enemies (6-frame horizontal strips)
  - F5 Mini-Boss: Basalt Snapper (Giant Temple Sea-Tortoise, 768x128)
  - F10 Sector Boss: Leviathan of the Sluice (Segmented Jade Sea-Serpent, 1152x192 + segments)
  - Zone 2 Arena Tiles, Tidal Pillars & Sunken Offering Shrine
  - 20 New 24x24 Trait Icons (2 Standard, 4 Rare, 4 Passives, 7 Evos, 3 Apex)
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import List, Sequence, Tuple

RGBA = Tuple[int, int, int, int]
Ramp = Sequence[RGBA]

PROJECT_ROOT = Path(__file__).resolve().parent.parent
STAGING_ROOT = PROJECT_ROOT / "art_production_kit" / "zone2_art_staging"


def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def lerp_col(a: RGBA, b: RGBA, t: float) -> RGBA:
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
        int(round(a[3] + (b[3] - a[3]) * t)),
    )


OUTLINE = hx("#08060A")
INK = hx("#141218")
WHITE = hx("#FFF8EC")

# Zone 2 Hue-Shifted 5-Tone Ramps
SANDSTONE = [hx("#242219"), hx("#3D392A"), hx("#5E563E"), hx("#8A7E59"), hx("#BAAB7A")]
MOSS = [hx("#162415"), hx("#253D21"), hx("#385E2F"), hx("#528540"), hx("#7BB55A")]
JADE = [hx("#0C2624"), hx("#154540"), hx("#226E63"), hx("#38A38F"), hx("#76DEC5")]
BRONZE = [hx("#2B1B10"), hx("#4F331C"), hx("#7D5229"), hx("#B57C3C"), hx("#E8B464")]
AQUA = [hx("#0D3445"), hx("#166478"), hx("#27A6BD"), hx("#5CE6E8"), hx("#D4FFFF")]
CRIMSON = [hx("#3D0A10"), hx("#7A141C"), hx("#BD2226"), hx("#EB3B38"), hx("#FF7A68")]
MAGENTA = [hx("#540B2D"), hx("#A61452"), hx("#EB2474"), hx("#FF5DA2"), hx("#FFC4DF")]
GOLD = [hx("#4F320D"), hx("#8A5D1A"), hx("#C7912C"), hx("#F0C256"), hx("#FFF0A6")]
VIOLET = [hx("#1A0E24"), hx("#331B47"), hx("#582E78"), hx("#8A50B5"), hx("#C68CE8")]
CORAL = [hx("#4D181E"), hx("#872B32"), hx("#C7484C"), hx("#F07570"), hx("#FFB3AA")]
SLATE = [hx("#141820"), hx("#222936"), hx("#353F52"), hx("#52607A"), hx("#7C8FAD")]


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
                self.buf[i] = col[0]
                self.buf[i + 1] = col[1]
                self.buf[i + 2] = col[2]
                self.buf[i + 3] = a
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
        x0, x1 = int(math.floor(cx - rx - 1)), int(math.ceil(cx + rx + 1))
        y0, y1 = int(math.floor(cy - ry - 1)), int(math.ceil(cy + ry + 1))
        irx, iry = 1.0 / max(rx, 0.1), 1.0 / max(ry, 0.1)
        for yy in range(y0, y1 + 1):
            dy = (yy + 0.5 - cy) * iry
            if dy * dy > 1.0:
                continue
            for xx in range(x0, x1 + 1):
                dx = (xx + 0.5 - cx) * irx
                if dx * dx + dy * dy <= 1.0:
                    self.set(xx, yy, col)

    def shaded_ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp: Ramp,
        lx: float = -0.55,
        ly: float = -0.65,
        rim_dark: bool = True,
    ) -> None:
        x0, x1 = int(math.floor(cx - rx - 1)), int(math.ceil(cx + rx + 1))
        y0, y1 = int(math.floor(cy - ry - 1)), int(math.ceil(cy + ry + 1))
        irx, iry = 1.0 / max(rx, 0.1), 1.0 / max(ry, 0.1)
        n = len(ramp)
        for yy in range(y0, y1 + 1):
            ny = (yy + 0.5 - cy) * iry
            if ny * ny > 1.0:
                continue
            for xx in range(x0, x1 + 1):
                nx = (xx + 0.5 - cx) * irx
                r2 = nx * nx + ny * ny
                if r2 > 1.0:
                    continue
                if rim_dark and r2 > 0.85:
                    self.set(xx, yy, INK)
                    continue
                nz = math.sqrt(max(0.0, 1.0 - r2))
                dot = nx * lx + ny * ly + nz * 0.62
                t = max(0.0, min(0.999, (dot + 0.35) / 1.30))
                self.set(xx, yy, ramp[int(t * n)])

    def line(self, x0: float, y0: float, x1: float, y1: float, col: RGBA, thickness: int = 1) -> None:
        dx, dy = x1 - x0, y1 - y0
        steps = max(1, int(max(abs(dx), abs(dy)) * 2))
        r = max(0.5, thickness * 0.5)
        for i in range(steps + 1):
            t = i / steps
            px, py = x0 + dx * t, y0 + dy * t
            if thickness <= 1:
                self.set(int(round(px)), int(round(py)), col)
            else:
                self.ellipse(px, py, r, r, col)

    def poly(self, pts: Sequence[Tuple[float, float]], col: RGBA) -> None:
        if len(pts) < 3:
            return
        min_y = max(0, int(math.floor(min(p[1] for p in pts))))
        max_y = min(self.h - 1, int(math.ceil(max(p[1] for p in pts))))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            yf = y + 0.5
            xs: List[float] = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= yf < y2) or (y2 <= yf < y1):
                    xs.append(x1 + (yf - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                xa = max(0, int(math.floor(xs[i])))
                xb = min(self.w - 1, int(math.ceil(xs[i + 1])))
                for x in range(xa, xb + 1):
                    self.set(x, y, col)

    def shaded_poly(
        self,
        pts: Sequence[Tuple[float, float]],
        ramp: Ramp,
        border: RGBA = INK,
        lx: float = -0.6,
        ly: float = -0.7,
    ) -> None:
        if len(pts) < 3:
            return
        min_x = min(p[0] for p in pts)
        max_x = max(p[0] for p in pts)
        min_y_f = min(p[1] for p in pts)
        max_y_f = max(p[1] for p in pts)
        cx, cy = (min_x + max_x) * 0.5, (min_y_f + max_y_f) * 0.5
        rx, ry = max(1.0, (max_x - min_x) * 0.5), max(1.0, (max_y_f - min_y_f) * 0.5)
        min_y = max(0, int(math.floor(min_y_f)))
        max_y = min(self.h - 1, int(math.ceil(max_y_f)))
        n_pts, n_col = len(pts), len(ramp)
        for y in range(min_y, max_y + 1):
            yf = y + 0.5
            xs: List[float] = []
            for i in range(n_pts):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n_pts]
                if (y1 <= yf < y2) or (y2 <= yf < y1):
                    xs.append(x1 + (yf - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                xa = max(0, int(math.floor(xs[i])))
                xb = min(self.w - 1, int(math.ceil(xs[i + 1])))
                for x in range(xa, xb + 1):
                    nx = (x + 0.5 - cx) / rx
                    ny = (y + 0.5 - cy) / ry
                    val = nx * lx + ny * ly
                    t = max(0.0, min(0.999, (val + 0.85) / 1.70))
                    self.set(x, y, ramp[int(t * n_col)])
        if border[3] > 0:
            for i in range(n_pts):
                p0, p1 = pts[i], pts[(i + 1) % n_pts]
                self.line(p0[0], p0[1], p1[0], p1[1], border, 1)

    def crystal(self, cx: float, cy: float, rx: float, ry: float, ramp: Ramp, angle_deg: float = 0.0) -> None:
        rad = math.radians(angle_deg)
        ca, sa = math.cos(rad), math.sin(rad)

        def rot(px: float, py: float) -> Tuple[float, float]:
            return (cx + px * ca - py * sa, cy + px * sa + py * ca)

        pts = [rot(-rx, 0), rot(-rx * 0.2, -ry), rot(rx, 0), rot(-rx * 0.2, ry)]
        self.poly(pts, ramp[1])
        self.poly([rot(-rx * 0.85, 0), rot(-rx * 0.2, -ry * 0.85), rot(rx * 0.75, 0), rot(0, 0)], ramp[3])
        self.poly([rot(-rx * 0.85, 0), rot(0, 0), rot(rx * 0.75, 0), rot(-rx * 0.2, ry * 0.85)], ramp[2])
        p_a, p_b = rot(-rx * 0.55, -ry * 0.15), rot(rx * 0.35, -ry * 0.15)
        self.line(p_a[0], p_a[1], p_b[0], p_b[1], WHITE, max(1, int(ry * 0.25)))
        for i in range(4):
            self.line(pts[i][0], pts[i][1], pts[(i + 1) % 4][0], pts[(i + 1) % 4][1], INK, 1)

    def outline(self, col: RGBA = OUTLINE, thickness: int = 2) -> None:
        for _ in range(thickness):
            to_paint: List[Tuple[int, int]] = []
            for y in range(self.h):
                for x in range(self.w):
                    if self.get_a(x, y) > 128:
                        continue
                    if (
                        self.get_a(x - 1, y) > 180
                        or self.get_a(x + 1, y) > 180
                        or self.get_a(x, y - 1) > 180
                        or self.get_a(x, y + 1) > 180
                    ):
                        to_paint.append((x, y))
            for x, y in to_paint:
                self.set(x, y, col)

    def blit(self, dx: int, dy: int, src: "Canvas") -> None:
        for y in range(src.h):
            ny = dy + y
            if not (0 <= ny < self.h):
                continue
            for x in range(src.w):
                nx = dx + x
                if not (0 <= nx < self.w):
                    continue
                si = (y * src.w + x) * 4
                a = src.buf[si + 3]
                if a > 0:
                    self.set(nx, ny, (src.buf[si], src.buf[si + 1], src.buf[si + 2], a))


def save_png(path: Path, canvas: Canvas) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    row_bytes = canvas.w * 4
    for y in range(canvas.h):
        raw.append(0)
        raw.extend(canvas.buf[y * row_bytes:(y + 1) * row_bytes])
    compressed = zlib.compress(bytes(raw), 9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", canvas.w, canvas.h, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b""))


# ==============================================================================
# 1. ZONE 2 STANDARD ENEMIES (6-FRAME STRIPS)
# ==============================================================================

def make_reef_moth() -> Canvas:
    """288x48 (6x 48x48): Crystalline violet temple moth swarmer with aqua antennae."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f >= 4
        bob = [0, -2, 0, 2, -2, 1][f]
        flap = [1.0, 0.55, 0.25, 0.65, 1.15, 0.45][f]
        cx, cy = 24, 25 + bob

        # Bright stained-glass violet & luminous aqua-teal wings (pops against sandstone)
        for side in (-1, 1):
            wx = cx + side * (16 * flap + 3)
            wing_top = [
                (cx + side * 3, cy - 3),
                (wx, cy - 12),
                (wx + side * 2, cy - 2),
                (cx + side * 4, cy + 4),
            ]
            c.shaded_poly(wing_top, MAGENTA if is_atk else [VIOLET[1], VIOLET[2], VIOLET[3], VIOLET[4], hx("#E3B5FF")])
            wing_bot = [
                (cx + side * 3, cy + 2),
                (cx + side * (12 * flap + 2), cy + 5),
                (cx + side * (9 * flap + 1), cy + 12),
                (cx + side * 2, cy + 7),
            ]
            c.shaded_poly(wing_bot, VIOLET)
            ex = cx + side * (10 * flap + 2)
            c.ellipse(ex, cy - 4, 3.0, 2.5, AQUA[4] if not is_atk else WHITE)

        # Feathered aqua antennae
        for side in (-1, 1):
            c.line(cx + side * 2, cy - 6, cx + side * 6, cy - 15, AQUA[3], 2)
            c.ellipse(cx + side * 6, cy - 15, 2.0, 2.0, WHITE if is_atk else AQUA[4])

        # Plump temple-moth body & fierce crimson eyes
        c.shaded_ellipse(cx, cy + 1, 5.5, 7.5, JADE)
        c.shaded_ellipse(cx, cy - 4, 4.8, 4.2, VIOLET)
        c.ellipse(cx - 2, cy - 4, 1.5, 1.5, CRIMSON[4] if not is_atk else WHITE)
        c.ellipse(cx + 2, cy - 4, 1.5, 1.5, CRIMSON[4] if not is_atk else WHITE)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


def make_tide_scarab() -> Canvas:
    """288x48 (6x 48x48): Weathered bronze-sandstone temple crab-scarab."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f >= 4
        bob = [0, -1, 0, 1, 0, -1][f]
        cx, cy = 24, 24 + bob

        # 6 armored bronze legs
        for side in (-1, 1):
            for idx, ly in enumerate((-5, 1, 7)):
                step = 2 if (f + idx) % 2 == 0 else -1
                c.line(cx + side * 8, cy + ly, cx + side * 15, cy + ly + step, BRONZE[1], 3)
                c.line(cx + side * 15, cy + ly + step, cx + side * 17, cy + ly + 4 + step, BRONZE[3], 2)

        # Front pincers (flare open during attack)
        flare = 5 if is_atk else 0
        for side in (-1, 1):
            px = cx + side * (9 + flare)
            py = cy - 11
            c.shaded_poly([
                (cx + side * 6, cy - 6),
                (px + side * 4, py - 3),
                (px + side * 1, py - 6),
                (px - side * 2, py),
            ], BRONZE)

        # Domed mossy sandstone carapace
        c.shaded_ellipse(cx, cy, 11.5, 10.5, SANDSTONE)
        c.shaded_ellipse(cx, cy - 1, 7.0, 6.5, BRONZE)
        # Carved aqua scarab glyph line
        c.line(cx, cy - 6, cx, cy + 5, AQUA[3] if not is_atk else WHITE, 2)
        c.line(cx - 4, cy, cx + 4, cy, AQUA[2], 1)
        # Moss patch on carapace edge
        c.ellipse(cx - 6, cy + 4, 3.2, 2.2, MOSS[3])

        # Glowing aqua/crimson eyes at top rim
        eye_col = CRIMSON[4] if is_atk else AQUA[3]
        c.ellipse(cx - 3.5, cy - 7, 1.8, 1.8, eye_col)
        c.ellipse(cx + 3.5, cy - 7, 1.8, 1.8, eye_col)
        if is_atk:
            c.ellipse(cx, cy - 12, 3.0, 3.0, MAGENTA[3])
            c.ellipse(cx, cy - 12, 1.5, 1.5, WHITE)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


def make_relic_walker() -> Canvas:
    """384x64 (6x 64x64): Rotates facing +X! Front sandstone shield (+X), cyan crystal (-X)."""
    sheet = Canvas(384, 64)
    for f in range(6):
        c = Canvas(64, 64)
        is_atk = f >= 4
        stride = [0, 2, 0, -2, 3, 4][f]
        lunge = 5 if is_atk else 0
        cx, cy = 30 + lunge, 32

        # Heavy stone boots / treads
        c.rect(cx - 8 + stride, cy - 15, 10, 7, SANDSTONE[1])
        c.rect(cx - 8 - stride, cy + 8, 10, 7, SANDSTONE[1])

        # Broad mossy-sandstone & jade shoulders
        c.shaded_ellipse(cx - 2, cy, 12.0, 16.0, SANDSTONE)
        c.shaded_ellipse(cx - 4, cy - 12, 6.0, 5.5, JADE)
        c.shaded_ellipse(cx - 4, cy + 12, 6.0, 5.5, JADE)
        # Moss crown on shoulder
        c.ellipse(cx - 6, cy - 11, 3.5, 2.5, MOSS[3])

        # EXPOSED REAR WEAK-SPOT (-X): Large glowing cyan temple prism crystal!
        c.crystal(cx - 14, cy, 7.5, 5.5, AQUA, angle_deg=0.0)

        # Helmet crest (sandstone & bronze temple mask)
        c.shaded_ellipse(cx + 1, cy, 7.5, 8.0, BRONZE)
        c.rect(cx + 4, cy - 4, 3, 8, CRIMSON[3] if is_atk else AQUA[3])

        # HEAVY FRONT TOWER SHIELD (+X): Curved carved sandstone & jade-bronze wall
        sh_x = cx + 11
        c.shaded_poly([
            (sh_x - 3, cy - 19),
            (sh_x + 7, cy - 15),
            (sh_x + 9, cy),
            (sh_x + 7, cy + 15),
            (sh_x - 3, cy + 19),
            (sh_x - 6, cy + 11),
            (sh_x - 6, cy - 11),
        ], SANDSTONE)
        # Bronze boss & etched shield rim (non-cyan to keep rear weak spot distinct!)
        c.line(sh_x + 5, cy - 13, sh_x + 7, cy, GOLD[3] if not is_atk else EMBER_HI(), 2)
        c.line(sh_x + 7, cy, sh_x + 5, cy + 13, GOLD[3] if not is_atk else EMBER_HI(), 2)
        c.ellipse(sh_x + 2, cy, 3.5, 4.5, BRONZE[3])

        c.outline(OUTLINE, 2)
        sheet.blit(f * 64, 0, c)
    return sheet


def EMBER_HI() -> RGBA:
    return hx("#FFA82E")


def make_sunken_idol() -> Canvas:
    """336x56 (6x 56x56): Upright octagonal mossy tiki-pillar bumper wrapped in kelp chains."""
    sheet = Canvas(336, 56)
    for f in range(6):
        c = Canvas(56, 56)
        is_atk = f >= 4
        bob = [0, -1, -2, -1, 0, -2][f]
        cx, cy = 28, 28 + bob

        # Outer pulsing tide ring during attack
        if is_atk:
            for ang in range(0, 360, 20):
                r = math.radians(ang)
                c.ellipse(cx + math.cos(r) * 21, cy + math.sin(r) * 21, 1.5, 1.5, MAGENTA[3])

        # Octagonal carved sandstone monolith body
        pts = []
        for i in range(8):
            ang = math.radians(i * 45 + 22.5)
            pts.append((cx + math.cos(ang) * 16.5, cy + math.sin(ang) * 17.5))
        c.shaded_poly(pts, SANDSTONE)

        # Inner top bevel face
        pts_in = []
        for i in range(8):
            ang = math.radians(i * 45 + 22.5)
            pts_in.append((cx + math.cos(ang) * 11.5, cy + math.sin(ang) * 12.0))
        c.shaded_poly(pts_in, JADE if is_atk else SANDSTONE)

        # Wrapped dark kelp-iron chains
        c.line(cx - 14, cy + 5, cx + 14, cy + 8, MOSS[1], 3)
        c.line(cx - 14, cy + 5, cx + 14, cy + 8, MOSS[3], 1)
        c.line(cx - 13, cy - 6, cx + 13, cy - 3, SLATE[1], 3)

        # Glowing turquoise bumper core & angry carved eyes
        c.ellipse(cx, cy + 1, 5.5, 5.5, AQUA[1])
        c.ellipse(cx, cy + 1, 3.8, 3.8, AQUA[3] if not is_atk else WHITE)
        c.ellipse(cx - 4, cy - 7, 2.0, 1.6, AQUA[4] if not is_atk else CRIMSON[4])
        c.ellipse(cx + 4, cy - 7, 2.0, 1.6, AQUA[4] if not is_atk else CRIMSON[4])

        # Moss clump at crown
        c.ellipse(cx - 6, cy - 13, 4.0, 2.5, MOSS[3])
        c.ellipse(cx + 5, cy + 12, 3.5, 2.2, MOSS[2])

        c.outline(OUTLINE, 2)
        sheet.blit(f * 56, 0, c)
    return sheet


def make_coral_urchin() -> Canvas:
    """288x48 (6x 48x48): Spiky calcified sandstone & crimson sea-mine anti-ram hazard."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f >= 4
        pulse = [0.0, 0.5, 1.0, 0.5, 1.8, 1.0][f]
        cx, cy = 24, 24

        # 8 razor-sharp calcified coral spikes (unmistakable hazard silhouette!)
        for i in range(8):
            ang = math.radians(i * 45 + (10 if is_atk else 0))
            ca, sa = math.cos(ang), math.sin(ang)
            px, py = -sa, ca
            tip_r = 18.5 + pulse
            base_r = 8.0
            spike = [
                (cx + ca * base_r + px * 3.2, cy + sa * base_r + py * 3.2),
                (cx + ca * tip_r, cy + sa * tip_r),
                (cx + ca * base_r - px * 3.2, cy + sa * base_r - py * 3.2),
            ]
            c.shaded_poly(spike, CORAL if i % 2 == 0 else SANDSTONE)
            # Red-hot razor tip
            c.ellipse(cx + ca * (tip_r - 1.5), cy + sa * (tip_r - 1.5), 1.6, 1.6, CRIMSON[4] if not is_atk else WHITE)

        # Central scarred sandstone sphere with pulsing crimson core fissure
        c.shaded_ellipse(cx, cy, 9.5, 9.5, SLATE)
        c.ellipse(cx, cy, 4.5 + pulse * 0.4, 4.5 + pulse * 0.4, CRIMSON[2])
        c.ellipse(cx, cy, 2.5, 2.5, CRIMSON[4] if not is_atk else WHITE)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


# ==============================================================================
# 2. UNIQUE NON-KNIGHT BOSSES (BASALT SNAPPER + LEVIATHAN OF THE SLUICE)
# ==============================================================================

def make_basalt_snapper() -> Canvas:
    """768x128 (6x 128x128): F5 Mini-Boss — Giant Temple Sea-Tortoise (rotates +X)."""
    sheet = Canvas(768, 128)
    for f in range(6):
        c = Canvas(128, 128)
        is_atk = f >= 4
        cx, cy = 62, 64
        spin_off = (f - 4) * 0.7

        if not is_atk:
            # Lively alternating swim stroke across frames [0..3]
            swim_a = [-6, 3, 7, -2][f]
            swim_b = [5, -3, -6, 3][f]
            jaw_bite = [0, 2, 4, 1][f]
            # Front flippers (+X)
            for side, sw in ((-1, swim_a), (1, swim_b)):
                fy = cy + side * 34
                fx = cx + 14 + sw
                c.shaded_poly([
                    (cx + 4, cy + side * 20),
                    (fx + 20, fy + side * 10),
                    (fx + 8, fy + side * 16),
                    (cx - 10, cy + side * 26),
                ], JADE)
                for cl in (-4, 2):
                    c.line(fx + 15, fy + side * (9 + cl), fx + 22, fy + side * (12 + cl), BONE_COL(), 2)
            # Rear flippers (-X)
            for side, sw in ((-1, swim_b), (1, swim_a)):
                fy = cy + side * 28
                fx = cx - 22 - sw // 2
                c.shaded_poly([
                    (cx - 14, cy + side * 18),
                    (fx - 14, fy + side * 7),
                    (fx - 4, fy + side * 12),
                    (cx - 24, cy + side * 22),
                ], JADE)

            # Snapping horned sandstone tortoise head jutting on +X
            hx_pos = cx + 38 + jaw_bite
            c.shaded_poly([
                (cx + 22, cy - 13),
                (hx_pos + 12, cy - 8),
                (hx_pos + 18, cy),
                (hx_pos + 12, cy + 8),
                (cx + 22, cy + 13),
            ], SANDSTONE)
            for side in (-1, 1):
                c.line(hx_pos + 2, cy + side * 7, hx_pos + 10, cy + side * 11, BRONZE[3], 3)
                c.ellipse(hx_pos + 5, cy + side * 5, 2.5, 2.0, CRIMSON[4])
                c.set(int(hx_pos + 6), int(cy + side * 5), WHITE)
        else:
            # ATTACK [4..5]: Limbs tucked — Spinning Billiard-Puck Tortoise Shell with clean sweep streaks!
            for side in (-1, 1):
                base_ang = (180 if side < 0 else 0) + spin_off * 45
                for off_deg, col, thick in ((0, AQUA[3], 3), (18, GOLD[3], 2)):
                    pts_arc = []
                    for d_step in range(-45, 46, 15):
                        a = math.radians(base_ang + off_deg + d_step)
                        pts_arc.append((cx + math.cos(a) * 46, cy + math.sin(a) * 46))
                    for i in range(len(pts_arc) - 1):
                        c.line(pts_arc[i][0], pts_arc[i][1], pts_arc[i + 1][0], pts_arc[i + 1][1], col, thick)

        # EXPOSED REAR WEAK-SPOT (-X): Large glowing aquamarine crystal tail core!
        c.crystal(cx - 42, cy, 12.0, 9.0, AQUA, angle_deg=0.0)

        # Massive Domed Hexagonal Mossy Sandstone Carapace
        shell_pts = [
            (cx - 34, cy - 16), (cx - 12, cy - 36), (cx + 18, cy - 34), (cx + 34, cy - 14),
            (cx + 34, cy + 14), (cx + 18, cy + 34), (cx - 12, cy + 36), (cx - 34, cy + 16),
        ]
        c.shaded_poly(shell_pts, SANDSTONE)

        # Stepped ancient hexagonal scute plates (organic temple tortoise shell, NO UI crosshair)
        inner_pts = [
            (cx - 22, cy - 10), (cx - 8, cy - 23), (cx + 12, cy - 21), (cx + 22, cy - 8),
            (cx + 22, cy + 8), (cx + 12, cy + 21), (cx - 8, cy + 23), (cx - 22, cy + 10),
        ]
        c.shaded_poly(inner_pts, JADE if is_atk else BRONZE)
        # Carved scute seams & glowing gold-aqua temple keystone crest
        for px_s, py_s in ((cx - 16, cy - 20), (cx + 12, cy - 20), (cx - 16, cy + 20), (cx + 12, cy + 20)):
            c.line(cx, cy, px_s, py_s, INK, 2)
        c.shaded_poly([(cx - 10, cy), (cx, cy - 9), (cx + 10, cy), (cx, cy + 9)], GOLD if not is_atk else AQUA)
        c.ellipse(cx, cy, 4.0, 4.0, WHITE if is_atk else AQUA[3])

        # Pixel-textured moss clusters along shell edges (shaded, zero flat ovals)
        for mx, my in ((cx - 19, cy - 25), (cx + 11, cy + 25), (cx - 25, cy + 13)):
            for dy in range(-3, 4):
                for dx in range(-5, 6):
                    if (dx / 5.0) ** 2 + (dy / 3.0) ** 2 <= 0.85 and ((mx + dx + my + dy) % 3 != 0):
                        c.set(mx + dx, my + dy, MOSS[3] if dx + dy < 0 else MOSS[1])

        c.outline(OUTLINE, 3)
        sheet.blit(f * 128, 0, c)
    return sheet


def BONE_COL() -> RGBA:
    return hx("#E0D4BC")


def make_leviathan_sluice() -> Canvas:
    """1152x192 (6x 192x192): F10 Sector Boss — Horned Jade & Sandstone Sea-Serpent Head (+X)."""
    sheet = Canvas(1152, 192)
    for f in range(6):
        c = Canvas(192, 192)
        is_atk = f >= 4
        bob = [0, -3, 0, 3, 0, -2][f]
        jaw_open = 16 if is_atk else (4 if f % 2 == 1 else 1)
        cx, cy = 88, 96 + bob

        # Sweeping translucent aqua cheek & neck fins (side-swept, unmistakable sea-serpent silhouette)
        for side in (-1, 1):
            fin_pts = [
                (cx - 10, cy + side * 24),
                (cx - 48, cy + side * 66),
                (cx - 26, cy + side * 48),
                (cx - 56, cy + side * 44),
                (cx - 32, cy + side * 22),
            ]
            c.shaded_poly(fin_pts, AQUA)
            # Dorsal coral-gold spines running down neck
            c.shaded_poly([
                (cx - 34, cy + side * 12),
                (cx - 64, cy + side * 24),
                (cx - 46, cy + side * 8),
            ], CORAL)

        # Flowing temple serpent whiskers (long golden-aqua tendrils!)
        for side in (-1, 1):
            wy = cy + side * 16
            c.line(cx + 34, wy, cx + 10, wy + side * 28, GOLD[3], 3)
            c.line(cx + 10, wy + side * 28, cx - 22, wy + side * (36 + (4 if f % 2 == 0 else -2)), AQUA[3], 2)

        # Rear armoured serpent collar & warm amber-gold joint socket (ONLY tail core is 2.0x cyan!)
        c.shaded_ellipse(cx - 28, cy, 26.0, 30.0, JADE)
        c.crystal(cx - 50, cy, 9.0, 6.5, GOLD, angle_deg=0.0)

        # Sculpted horned sandstone-and-jade wyrm skull (+X facing)
        # Upper & lower articulated jaws when attacking
        for side in (-1, 1):
            jy = cy + side * (10 + jaw_open * 0.6)
            jaw_pts = [
                (cx - 4, cy + side * 18),
                (cx + 42, jy + side * 12),
                (cx + 68, jy + side * 4),
                (cx + 48, jy - side * 4),
                (cx + 6, cy + side * 4),
            ]
            c.shaded_poly(jaw_pts, SANDSTONE)
            # Jagged ivory fangs
            for fx in (cx + 38, cx + 52):
                c.ellipse(fx, jy - side * 2, 2.5, 3.5, WHITE)

        # Main armored serpent crown & twin swept sandstone temple horns
        c.shaded_poly([
            (cx - 18, cy - 28),
            (cx + 28, cy - 22),
            (cx + 62, cy),
            (cx + 28, cy + 22),
            (cx - 18, cy + 28),
            (cx - 34, cy),
        ], JADE)
        c.shaded_poly([
            (cx - 10, cy - 16),
            (cx + 34, cy - 10),
            (cx + 52, cy),
            (cx + 34, cy + 10),
            (cx - 10, cy + 16),
        ], SANDSTONE)

        # Swept back temple horns
        for side in (-1, 1):
            horn = [
                (cx + 4, cy + side * 18),
                (cx - 34, cy + side * 46),
                (cx - 18, cy + side * 26),
            ]
            c.shaded_poly(horn, BRONZE)
            # Glowing crimson-gold abyssal serpent eyes
            c.ellipse(cx + 24, cy + side * 13, 5.5, 3.8, CRIMSON[4])
            c.ellipse(cx + 26, cy + side * 13, 2.2, 1.8, GOLD[4])

        # Blazing crimson-white hydro-laser maw when attacking!
        if is_atk:
            c.ellipse(cx + 46, cy, 12.0, 10.0, MAGENTA[3])
            c.ellipse(cx + 48, cy, 6.5, 6.0, WHITE)

        # Forehead golden temple diadem jewel
        c.crystal(cx + 12, cy, 9.0, 6.0, GOLD if not is_atk else AQUA)

        c.outline(OUTLINE, 3)
        sheet.blit(f * 192, 0, c)
    return sheet


def make_leviathan_segment() -> Canvas:
    """192x96 (2x 96x96): Armored jade-and-sandstone serpent body ring (rotates +X)."""
    sheet = Canvas(192, 96)
    for f in range(2):
        c = Canvas(96, 96)
        cx, cy = 48, 48
        # Lateral swimming finlets
        for side in (-1, 1):
            c.shaded_poly([
                (cx + 4, cy + side * 20),
                (cx - 18, cy + side * 34),
                (cx - 8, cy + side * 18),
            ], AQUA)
        # Main jade-scaled segment + carved sandstone dorsal arch
        c.shaded_ellipse(cx, cy, 24.0, 22.0, JADE)
        c.shaded_ellipse(cx + 2, cy, 14.0, 15.0, SANDSTONE)
        # Dorsal coral crest spine
        c.shaded_poly([(cx - 12, cy), (cx + 2, cy - 6), (cx + 14, cy), (cx + 2, cy + 6)], CORAL)
        c.ellipse(cx + 2, cy, 3.2, 3.2, AQUA[4] if f == 0 else WHITE)
        c.outline(OUTLINE, 2)
        sheet.blit(f * 96, 0, c)
    return sheet


def make_leviathan_tail_core() -> Canvas:
    """192x96 (2x 96x96): Serpent tail cradling giant 2.0x glowing cyan tail-jewel (-X)."""
    sheet = Canvas(192, 96)
    for f in range(2):
        c = Canvas(96, 96)
        cx, cy = 54, 48
        # Translucent aqua sweeping tail-fin fan
        for side in (-1, 1):
            c.shaded_poly([
                (cx - 8, cy + side * 8),
                (cx - 38, cy + side * 32),
                (cx - 26, cy + side * 12),
                (cx - 42, cy + side * 4),
            ], AQUA)
        # Tapered jade-sandstone tail body
        c.shaded_poly([
            (cx + 24, cy - 18),
            (cx - 14, cy - 10),
            (cx - 20, cy),
            (cx - 14, cy + 10),
            (cx + 24, cy + 18),
        ], JADE)
        c.shaded_ellipse(cx + 8, cy, 12.0, 12.0, SANDSTONE)
        # Giant 2.0x Weak-Spot Cyan Tail-Jewel!
        c.crystal(cx - 24, cy, 13.5, 9.5, AQUA)
        if f == 1:
            c.ellipse(cx - 24, cy, 4.5, 4.5, WHITE)
        c.outline(OUTLINE, 2)
        sheet.blit(f * 96, 0, c)
    return sheet


# ==============================================================================
# 3. ZONE 2 ARENA TILES, TIDAL PILLARS & SUNKEN OFFERING SHRINE
# ==============================================================================

def make_z2_arena_tiles(arena_dir: Path) -> None:
    # 32x32 muted weathered sandstone floor tile
    fl = Canvas(32, 32)
    fl.rect(0, 0, 32, 32, SANDSTONE[0])
    fl.rect(1, 1, 14, 14, SANDSTONE[1])
    fl.rect(17, 1, 14, 14, SANDSTONE[1])
    fl.rect(1, 17, 22, 14, SANDSTONE[1])
    fl.rect(25, 17, 6, 14, SANDSTONE[1])
    fl.line(2, 2, 13, 2, SANDSTONE[2])
    fl.line(18, 2, 29, 2, SANDSTONE[2])
    fl.line(2, 18, 21, 18, SANDSTONE[2])
    fl.rect(5, 7, 3, 2, MOSS[1])
    fl.rect(20, 22, 4, 2, MOSS[2])
    save_png(arena_dir / "tile_floor_z2.png", fl)

    # 32x32 mossy sandstone wall masonry
    wl = Canvas(32, 32)
    wl.rect(0, 0, 32, 32, OUTLINE)
    for bx, by, bw, bh in [(1, 1, 18, 9), (21, 1, 10, 9), (1, 12, 11, 9), (14, 12, 17, 9), (1, 23, 21, 8), (24, 23, 7, 8)]:
        wl.rect(bx, by, bw, bh, SANDSTONE[1])
        wl.rect(bx + 1, by + 1, bw - 2, bh - 2, SANDSTONE[2])
        wl.line(bx + 1, by + 1, bx + bw - 2, by + 1, SANDSTONE[3])
    wl.rect(4, 2, 6, 3, MOSS[2])
    wl.rect(18, 13, 5, 3, MOSS[3])
    save_png(arena_dir / "tile_wall_z2.png", wl)

    # 112x56 (2x 56x56) Raised Mossy Sandstone Pillar Bumper with vertical aqua glyphs
    pil = Canvas(112, 56)
    for f in range(2):
        c = Canvas(56, 56)
        # Base octagonal sandstone plinth
        c.shaded_poly([(12, 32), (44, 32), (48, 42), (42, 50), (14, 50), (8, 42)], SANDSTONE)
        # Vertical sandstone column shaft
        c.rect(14, 14, 28, 28, SANDSTONE[1])
        c.rect(16, 14, 16, 26, SANDSTONE[2])
        c.rect(16, 14, 5, 26, SANDSTONE[3])
        # Column cap
        c.shaded_poly([(13, 8), (43, 8), (46, 15), (42, 20), (14, 20), (10, 15)], SANDSTONE)
        c.shaded_ellipse(28, 13, 11.0, 4.5, BRONZE)
        # Glowing vertical aqua temple runes
        glow_col = AQUA[4] if f == 1 else AQUA[3]
        c.line(28, 21, 28, 37, AQUA[1], 4)
        c.line(28, 22, 28, 36, glow_col, 2)
        c.rect(24, 26, 8, 2, glow_col)
        c.ellipse(28, 13, 4.5, 2.2, glow_col if f == 0 else WHITE)
        # Moss clusters
        c.ellipse(17, 17, 4.5, 2.5, MOSS[3])
        c.ellipse(37, 36, 4.0, 2.5, MOSS[2])
        c.outline(OUTLINE, 2)
        pil.blit(f * 56, 0, c)
    save_png(arena_dir / "tile_pillar_z2.png", pil)

    # 56x56 Submerged Pillar Rune Pad (walkable flat sandstone pad)
    sub = Canvas(56, 56)
    sub.shaded_poly([(12, 20), (44, 20), (48, 32), (42, 42), (14, 42), (8, 32)], SANDSTONE)
    sub.ellipse(28, 31, 13.0, 8.0, JADE[1])
    sub.ellipse(28, 31, 9.0, 5.0, AQUA[1])
    sub.ellipse(28, 31, 4.5, 2.5, AQUA[3])
    sub.outline(OUTLINE, 2)
    save_png(arena_dir / "tile_pillar_submerged_z2.png", sub)

    # 68x68 Sunken Offering Shrine Altar (rare violet-aqua pearl reliquary)
    alt = Canvas(68, 68)
    alt.shaded_poly([(12, 32), (56, 32), (60, 46), (52, 58), (16, 58), (8, 46)], SANDSTONE)
    alt.shaded_poly([(16, 20), (52, 20), (54, 42), (14, 42)], SANDSTONE)
    alt.shaded_ellipse(34, 26, 13.0, 8.0, JADE)
    alt.ellipse(34, 26, 9.5, 5.5, VIOLET[2])
    alt.ellipse(34, 24, 5.5, 5.5, AQUA[3])
    alt.ellipse(33, 23, 2.5, 2.5, WHITE)
    # Flanking coral branches & candles
    alt.shaded_poly([(14, 28), (10, 14), (18, 22)], CORAL)
    alt.shaded_poly([(54, 28), (58, 14), (50, 22)], CORAL)
    alt.ellipse(20, 48, 5.0, 3.0, MOSS[3])
    alt.outline(OUTLINE, 2)
    save_png(arena_dir / "sunken_shrine_altar.png", alt)


# ==============================================================================
# 4. 20 NEW 24x24 TRAIT ICONS (2 STD, 4 RARE, 4 PASSIVES, 7 EVOS, 3 APEX)
# ==============================================================================

def _icon_badge(c: Canvas, bg_top: RGBA, bg_bot: RGBA, rim: RGBA, tier_style: str = "std") -> None:
    for y in range(2, 22):
        t = (y - 2) / 19.0
        col = lerp_col(bg_top, bg_bot, t)
        inset = 2 if y in (2, 21) else (1 if y in (3, 20) else 0)
        for x in range(2 + inset, 22 - inset):
            c.set(x, y, col)
    rim_dk = lerp_col(rim, OUTLINE, 0.45)
    c.line(4, 2, 19, 2, rim)
    c.line(4, 21, 19, 21, rim_dk)
    c.line(2, 4, 2, 19, rim)
    c.line(21, 4, 21, 19, rim_dk)
    c.set(3, 3, rim); c.set(20, 3, rim); c.set(3, 20, rim_dk); c.set(20, 20, rim_dk)
    if tier_style == "rare":
        # Gold corner brackets for Rare Runes
        for bx, by in ((3, 3), (18, 3), (3, 18), (18, 18)):
            c.rect(bx, by, 3, 3, GOLD[3])
            c.set(bx + 1, by + 1, WHITE)
    elif tier_style == "evo":
        # Unified arcane violet-and-aqua double inner rim for all Tier-1 Evolutions
        c.line(4, 3, 19, 3, VIOLET[4]); c.line(4, 20, 19, 20, VIOLET[3])
        c.line(3, 4, 3, 19, AQUA[3]); c.line(20, 4, 20, 19, AQUA[2])
    elif tier_style == "apex":
        # Unmistakable prismatic gold + white + cyan crown border for Tier-2 Apex Hybrids
        c.line(3, 2, 20, 2, GOLD[4]); c.line(3, 21, 20, 21, GOLD[3])
        c.line(2, 3, 2, 20, AQUA[4]); c.line(21, 3, 21, 20, AQUA[3])
        c.line(4, 3, 19, 3, WHITE); c.line(4, 20, 19, 20, GOLD[3])
        for cx_a, cy_a in ((3, 3), (20, 3), (3, 20), (20, 20), (11, 2), (12, 2)):
            c.set(cx_a, cy_a, WHITE)


def make_zone2_icons(icon_dir: Path) -> None:
    def save_icon(name: str, c: Canvas) -> None:
        c.outline(OUTLINE, 1)
        save_png(icon_dir / f"{name}.png", c)

    # 1. tidal_crest (Std Rune)
    c = Canvas(24, 24)
    _icon_badge(c, JADE[0], SLATE[0], AQUA[3])
    c.poly([(4, 17), (9, 9), (15, 7), (19, 10), (14, 11), (12, 17)], AQUA[2])
    c.line(7, 12, 15, 8, AQUA[4], 2)
    c.set(17, 9, WHITE); c.set(19, 12, WHITE)
    save_icon("tidal_crest", c)

    # 2. sandstone_seal (Std Rune)
    c = Canvas(24, 24)
    _icon_badge(c, SANDSTONE[0], INK, AQUA[2])
    c.shaded_poly([(7, 6), (17, 6), (19, 17), (5, 17)], SANDSTONE)
    c.line(12, 8, 12, 15, AQUA[3], 2)
    c.line(9, 11, 15, 11, AQUA[3], 1)
    save_icon("sandstone_seal", c)

    # 3. maelstrom_core (RARE)
    c = Canvas(24, 24)
    _icon_badge(c, AQUA[0], VIOLET[0], GOLD[3], "rare")
    for ang in range(0, 360, 20):
        r = math.radians(ang)
        rad = 3.0 + (ang % 180) / 36.0
        c.set(int(12 + math.cos(r) * rad), int(12 + math.sin(r) * rad), AQUA[3])
    c.ellipse(12, 12, 2.5, 2.5, WHITE)
    save_icon("maelstrom_core", c)

    # 4. shatterglass_tide (RARE)
    c = Canvas(24, 24)
    _icon_badge(c, SLATE[0], AQUA[0], GOLD[3], "rare")
    c.crystal(10, 12, 4.5, 6.5, AQUA, -20)
    c.crystal(16, 8, 3.0, 2.0, AQUA, 25)
    c.crystal(16, 16, 3.0, 2.0, AQUA, -25)
    save_icon("shatterglass_tide", c)

    # 5. sunken_oath (RARE)
    c = Canvas(24, 24)
    _icon_badge(c, JADE[0], INK, GOLD[3], "rare")
    c.line(12, 5, 12, 19, AQUA[3], 2)
    c.poly([(12, 4), (15, 8), (9, 8)], WHITE)
    c.line(8, 10, 8, 15, GOLD[3], 1)
    c.line(16, 10, 16, 15, GOLD[3], 1)
    save_icon("sunken_oath", c)

    # 6. abyssal_resonance (RARE — crisp golden-aqua bell + concentric soundwave arcs)
    c = Canvas(24, 24)
    _icon_badge(c, VIOLET[0], AQUA[0], GOLD[3], "rare")
    c.poly([(10, 6), (14, 6), (16, 13), (8, 13)], GOLD[3])
    c.rect(7, 13, 10, 2, GOLD[4]); c.ellipse(12, 16, 2.0, 2.0, AQUA[4])
    c.line(5, 9, 5, 14, AQUA[4], 1); c.line(19, 9, 19, 14, AQUA[4], 1)
    save_icon("abyssal_resonance", c)

    # 7. current_rider (Passive)
    c = Canvas(24, 24)
    _icon_badge(c, SLATE[0], JADE[0], BRONZE[4])
    c.line(5, 16, 11, 10, AQUA[3], 2); c.line(11, 10, 18, 8, WHITE, 2)
    c.line(6, 18, 17, 14, JADE[3], 1)
    save_icon("current_rider", c)

    # 8. pillar_breaker (Passive — cracked sandstone column split by gold shock strike)
    c = Canvas(24, 24)
    _icon_badge(c, SLATE[0], INK, BRONZE[4])
    c.rect(8, 5, 8, 5, SANDSTONE[3]); c.rect(8, 13, 8, 6, SANDSTONE[2])
    c.line(6, 12, 12, 10, GOLD[4], 2); c.line(12, 10, 18, 13, WHITE, 2)
    save_icon("pillar_breaker", c)

    # 9. acute_geometry (Passive)
    c = Canvas(24, 24)
    _icon_badge(c, SLATE[0], INK, BRONZE[4])
    c.line(5, 17, 17, 6, GOLD[4], 2); c.line(17, 6, 8, 8, AQUA[4], 2)
    c.set(17, 6, WHITE)
    save_icon("acute_geometry", c)

    # 10. dredgers_luck (Passive)
    c = Canvas(24, 24)
    _icon_badge(c, JADE[0], INK, BRONZE[4])
    c.crystal(12, 12, 5.0, 6.5, GOLD)
    c.set(7, 7, AQUA[4]); c.set(17, 16, AQUA[4])
    save_icon("dredgers_luck", c)

    # 11-17. 7 Tier-1 Evolutions (unified "evo" frame + crisp readable glyphs!)
    evos = [
        ("riptide_crusher", SANDSTONE[4], AQUA[4], "wave_rock"),
        ("monsoon_arc", AQUA[3], GOLD[4], "zap_wave"),
        ("crystalline_tomb", AQUA[4], SANDSTONE[4], "tomb"),
        ("abyssal_whirlpool", VIOLET[4], AQUA[4], "vortex"),
        ("prismatic_undertow", AQUA[4], MAGENTA[3], "prism"),
        ("trench_guillotine", CRIMSON[4], AQUA[4], "blade"),
        ("sirens_chalice", CRIMSON[3], AQUA[4], "chalice"),
    ]
    for eid, c1, c2, motif in evos:
        c = Canvas(24, 24)
        _icon_badge(c, VIOLET[0], SLATE[0], VIOLET[3], "evo")
        if motif == "wave_rock":
            c.rect(7, 6, 9, 9, SANDSTONE[3]); c.line(7, 10, 15, 10, INK, 1)
            c.poly([(5, 17), (10, 12), (17, 11), (19, 17)], AQUA[3]); c.line(9, 13, 17, 12, WHITE, 1)
        elif motif == "zap_wave":
            c.line(5, 15, 11, 9, c1, 2); c.line(11, 9, 13, 14, c2, 2); c.line(13, 14, 19, 7, WHITE, 2)
        elif motif == "tomb":
            c.crystal(12, 12, 6.0, 7.0, AQUA); c.rect(9, 11, 6, 4, SANDSTONE[3])
        elif motif == "vortex":
            c.ellipse(12, 12, 6.5, 6.5, VIOLET[3]); c.ellipse(12, 12, 3.8, 3.8, AQUA[3]); c.ellipse(12, 12, 1.8, 1.8, WHITE)
        elif motif == "prism":
            c.poly([(12, 5), (18, 16), (6, 16)], AQUA[3]); c.line(5, 12, 19, 10, WHITE, 1); c.line(13, 11, 19, 16, c2, 1)
        elif motif == "blade":
            c.poly([(7, 5), (17, 5), (15, 16), (9, 13)], SLATE[4]); c.line(9, 13, 15, 16, WHITE, 2)
            c.line(12, 5, 12, 18, CRIMSON[4], 1); c.set(12, 18, AQUA[4])
        elif motif == "chalice":
            c.poly([(7, 6), (17, 6), (14, 12), (10, 12)], GOLD[4]); c.line(12, 12, 12, 17, GOLD[3], 2)
            c.rect(9, 17, 6, 2, GOLD[4]); c.ellipse(12, 7, 3.5, 1.8, CRIMSON[4]); c.set(12, 6, AQUA[4])
        save_icon(eid, c)

    # 18-20. 3 Tier-2 Apex Hybrids
    for aid, col_a, col_b, style in [
        ("leviathan_maelstrom", AQUA[4], JADE[3], "serpent_ring"),
        ("sovereign_of_the_deep", CRIMSON[4], AQUA[4], "trident"),
        ("tempest_refraction", GOLD[4], AQUA[4], "star_lance"),
    ]:
        c = Canvas(24, 24)
        _icon_badge(c, CRIMSON[0], AQUA[0], GOLD[4], "apex")
        if style == "serpent_ring":
            c.ellipse(12, 12, 7.0, 7.0, col_b); c.ellipse(12, 12, 4.0, 4.0, SLATE[0])
            c.crystal(12, 7, 3.5, 2.5, AQUA); c.ellipse(12, 12, 2.0, 2.0, WHITE)
        elif style == "trident":
            c.line(12, 5, 12, 19, col_b, 2); c.line(8, 6, 8, 11, col_a, 2); c.line(16, 6, 16, 11, col_a, 2)
            c.line(8, 11, 16, 11, GOLD[4], 2); c.set(12, 5, WHITE)
        elif style == "star_lance":
            c.line(5, 18, 18, 5, col_b, 2); c.line(10, 10, 18, 14, col_a, 2); c.line(10, 10, 14, 18, GOLD[4], 1)
            c.ellipse(12, 12, 2.2, 2.2, WHITE)
        save_icon(aid, c)


def main() -> None:
    enemies = {
        "reef_moth.png": make_reef_moth(),
        "tide_scarab.png": make_tide_scarab(),
        "relic_walker.png": make_relic_walker(),
        "sunken_idol.png": make_sunken_idol(),
        "coral_urchin.png": make_coral_urchin(),
        "basalt_snapper.png": make_basalt_snapper(),
        "leviathan_sluice.png": make_leviathan_sluice(),
        "leviathan_segment.png": make_leviathan_segment(),
        "leviathan_tail_core.png": make_leviathan_tail_core(),
    }
    for name, canvas in enemies.items():
        save_png(STAGING_ROOT / "enemies" / name, canvas)
        print(f"Enemy/Boss {name:26s} ({canvas.w}x{canvas.h})")

    make_z2_arena_tiles(STAGING_ROOT / "arena")
    make_zone2_icons(STAGING_ROOT / "icons")
    print("Generated all Zone 2 combat sprites, unique bosses, arena tiles & 20 trait icons.")


if __name__ == "__main__":
    main()
