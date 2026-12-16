#!/usr/bin/env python3
"""
Ricochet Zero — High-Craft 2x Top-Down Retro Pixel-Art Sprite Generator (v2.1 Polished)
Aesthetic: Enter the Gungeon / Dead Cells / Hyper Light Drifter — steep 70° overhead
top-down view, crisp hue-shifted 4-tone pixel shading, hard #08060A pixel outlines,
distinct silhouettes, zero cell clipping, and menacing 1.5x-scale bosses.

Native 2x Pixel-Art Resolutions (rendered at ~0.5 world scale for razor-sharp HD pixels):
- Heroes (64x64 x 10 frames = 640x64):
    [0..3] idle_focus (7fps) | [4..6] flight_dash (16fps) | [7] wall_squish | [8..9] brake_fire (16fps)
- Standard Enemies (48x48..64x64 x 6 frames):
    [0..3] idle (8fps) | [4..5] attack / telegraph (12fps)
- Mini-Boss Dread Ironlord (128x128 x 6 frames = 768x128 -> ~66x66 world = 1.5x bigger!)
- Sector Boss The Obsidian Warden (192x192 x 6 frames = 1152x192 -> 96x96 world = 1.5x bigger!)

Zero external dependencies (pure Python 3 stdlib).
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import List, Sequence, Tuple

RGBA = Tuple[int, int, int, int]
Ramp = Sequence[RGBA]


def hx(code: str, a: int = 255) -> RGBA:
    s = code.lstrip("#")
    if len(s) == 8:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(s[6:8], 16))
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


# ==============================================================================
# HUE-SHIFTED DARK-FANTASY PIXEL RAMPS (5 TONES EACH)
# ==============================================================================
OUTLINE   = hx("#08060A")
INK_DARK  = hx("#130F17")
WHITE     = hx("#FFF8EC")

STONE     = [hx("#16131A"), hx("#221E28"), hx("#312C38"), hx("#474050"), hx("#635A6C")]
OBSIDIAN  = [hx("#0D0C14"), hx("#181724"), hx("#27263A"), hx("#3D3B54"), hx("#5E5B7A")]
IRON      = [hx("#181A22"), hx("#2A2E3A"), hx("#474E5E"), hx("#747E92"), hx("#B8C3D6")]
CLOAK     = [hx("#121520"), hx("#1E2436"), hx("#313B54"), hx("#4D5B7A"), hx("#7284A8")]
BONE      = [hx("#4A423A"), hx("#7C7062"), hx("#B5A792"), hx("#E0D4BC"), hx("#F7EFE0")]
CRIMSON   = [hx("#3D0A10"), hx("#7A141C"), hx("#BD2226"), hx("#EB3B38"), hx("#FF7A68")]
MAGENTA   = [hx("#540B2D"), hx("#A61452"), hx("#EB2474"), hx("#FF5DA2"), hx("#FFC4DF")]
EMBER     = [hx("#5C1C08"), hx("#A8390E"), hx("#E86A17"), hx("#FFA82E"), hx("#FFE27A")]
GOLD      = [hx("#4F320D"), hx("#8A5D1A"), hx("#C7912C"), hx("#F0C256"), hx("#FFF0A6")]
CYAN      = [hx("#0D3445"), hx("#18647D"), hx("#29A8C4"), hx("#6AE3F7"), hx("#D4FCFF")]
VIOLET    = [hx("#1A0E24"), hx("#331B47"), hx("#582E78"), hx("#8A50B5"), hx("#C68CE8")]
TEAL      = [hx("#0D3B38"), hx("#186E66"), hx("#2BB5A4"), hx("#6CEBD8"), hx("#D4FFF7")]


# ==============================================================================
# PIXEL CANVAS WITH TOP-LEFT DIRECTIONAL SHADING HELPERS
# ==============================================================================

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

    def erase(self, x: int, y: int) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            self.buf[i:i + 4] = b"\x00\x00\x00\x00"

    def clear_ellipse(self, cx: float, cy: float, rx: float, ry: float) -> None:
        """Truly erases pixels to alpha=0 (used for hollow chakram rings!)."""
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
                    self.erase(xx, yy)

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
        irx = 1.0 / max(rx, 0.1)
        iry = 1.0 / max(ry, 0.1)
        for yy in range(y0, y1 + 1):
            dy = (yy + 0.5 - cy) * iry
            dy2 = dy * dy
            if dy2 > 1.0:
                continue
            for xx in range(x0, x1 + 1):
                dx = (xx + 0.5 - cx) * irx
                if dx * dx + dy2 <= 1.0:
                    self.set(xx, yy, col)

    def shaded_ellipse(self, cx: float, cy: float, rx: float, ry: float, ramp: Ramp,
                       lx: float = -0.55, ly: float = -0.65, rim_dark: bool = True) -> None:
        x0, x1 = int(math.floor(cx - rx - 1)), int(math.ceil(cx + rx + 1))
        y0, y1 = int(math.floor(cy - ry - 1)), int(math.ceil(cy + ry + 1))
        irx = 1.0 / max(rx, 0.1)
        iry = 1.0 / max(ry, 0.1)
        n = len(ramp)
        for yy in range(y0, y1 + 1):
            ny = (yy + 0.5 - cy) * iry
            ny2 = ny * ny
            if ny2 > 1.0:
                continue
            for xx in range(x0, x1 + 1):
                nx = (xx + 0.5 - cx) * irx
                r2 = nx * nx + ny2
                if r2 > 1.0:
                    continue
                if rim_dark and r2 > 0.84:
                    self.set(xx, yy, INK_DARK)
                    continue
                nz = math.sqrt(max(0.0, 1.0 - r2))
                dot = nx * lx + ny * ly + nz * 0.62
                t = max(0.0, min(0.999, (dot + 0.35) / 1.30))
                self.set(xx, yy, ramp[int(t * n)])

    def line(self, x0: float, y0: float, x1: float, y1: float, col: RGBA, thickness: int = 1) -> None:
        dx = x1 - x0
        dy = y1 - y0
        steps = max(1, int(max(abs(dx), abs(dy)) * 2))
        r = max(0.5, thickness * 0.5)
        for i in range(steps + 1):
            t = i / steps
            px = x0 + dx * t
            py = y0 + dy * t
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
                x_s = max(0, int(math.floor(xs[i])))
                x_e = min(self.w - 1, int(math.ceil(xs[i + 1])))
                for x in range(x_s, x_e + 1):
                    self.set(x, y, col)

    def shaded_poly(self, pts: Sequence[Tuple[float, float]], ramp: Ramp,
                    border: RGBA = INK_DARK, lx: float = -0.6, ly: float = -0.7) -> None:
        if len(pts) < 3:
            return
        min_x = min(p[0] for p in pts)
        max_x = max(p[0] for p in pts)
        min_y_f = min(p[1] for p in pts)
        max_y_f = max(p[1] for p in pts)
        cx = (min_x + max_x) * 0.5
        cy = (min_y_f + max_y_f) * 0.5
        rx = max(1.0, (max_x - min_x) * 0.5)
        ry = max(1.0, (max_y_f - min_y_f) * 0.5)
        min_y = max(0, int(math.floor(min_y_f)))
        max_y = min(self.h - 1, int(math.ceil(max_y_f)))
        n_pts = len(pts)
        n_col = len(ramp)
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
                x_s = max(0, int(math.floor(xs[i])))
                x_e = min(self.w - 1, int(math.ceil(xs[i + 1])))
                for x in range(x_s, x_e + 1):
                    nx = (x + 0.5 - cx) / rx
                    ny = (y + 0.5 - cy) / ry
                    val = nx * lx + ny * ly
                    t = max(0.0, min(0.999, (val + 0.85) / 1.70))
                    self.set(x, y, ramp[int(t * n_col)])
        if border[3] > 0:
            for i in range(n_pts):
                p0, p1 = pts[i], pts[(i + 1) % n_pts]
                self.line(p0[0], p0[1], p1[0], p1[1], border, 1)

    def arc_band(self, cx: float, cy: float, r_in: float, r_out: float,
                 a0: float, a1: float, ramp: Ramp, border: RGBA = INK_DARK) -> None:
        x0 = max(0, int(math.floor(cx - r_out - 2)))
        x1 = min(self.w - 1, int(math.ceil(cx + r_out + 2)))
        y0 = max(0, int(math.floor(cy - r_out - 2)))
        y1 = min(self.h - 1, int(math.ceil(cy + r_out + 2)))
        n = len(ramp)
        for y in range(y0, y1 + 1):
            dy = y + 0.5 - cy
            for x in range(x0, x1 + 1):
                dx = x + 0.5 - cx
                dist = math.hypot(dx, dy)
                if dist < r_in or dist > r_out:
                    continue
                ang = math.atan2(dy, dx)
                if ang < a0 or ang > a1:
                    continue
                if border[3] > 0 and (dist < r_in + 1.4 or dist > r_out - 1.4 or ang < a0 + 0.08 or ang > a1 - 0.08):
                    self.set(x, y, border)
                    continue
                rad_t = (dist - r_in) / max(0.1, (r_out - r_in))
                ang_t = 1.0 - (ang - a0) / max(0.01, (a1 - a0))
                ridge = 1.0 - abs(rad_t - 0.68) * 1.9
                v = max(0.0, min(0.999, 0.25 + ridge * 0.45 + ang_t * 0.38))
                self.set(x, y, ramp[int(v * n)])

    def crystal(self, cx: float, cy: float, rx: float, ry: float, ramp: Ramp,
                angle_deg: float = 0.0, core_white: bool = True) -> None:
        rad = math.radians(angle_deg)
        ca, sa = math.cos(rad), math.sin(rad)

        def rot(px: float, py: float) -> Tuple[float, float]:
            return (cx + px * ca - py * sa, cy + px * sa + py * ca)

        pts = [rot(-rx, 0), rot(-rx * 0.2, -ry), rot(rx, 0), rot(-rx * 0.2, ry)]
        self.poly(pts, ramp[1])
        top_pts = [rot(-rx * 0.85, 0), rot(-rx * 0.2, -ry * 0.85), rot(rx * 0.75, 0), rot(0, 0)]
        self.poly(top_pts, ramp[3])
        bot_pts = [rot(-rx * 0.85, 0), rot(0, 0), rot(rx * 0.75, 0), rot(-rx * 0.2, ry * 0.85)]
        self.poly(bot_pts, ramp[2])
        if core_white:
            p_a = rot(-rx * 0.55, -ry * 0.15)
            p_b = rot(rx * 0.35, -ry * 0.15)
            self.line(p_a[0], p_a[1], p_b[0], p_b[1], WHITE, max(1, int(ry * 0.25)))
        for i in range(4):
            self.line(pts[i][0], pts[i][1], pts[(i + 1) % 4][0], pts[(i + 1) % 4][1], INK_DARK, 1)

    def outline(self, col: RGBA = OUTLINE, thickness: int = 2) -> None:
        for _ in range(thickness):
            to_paint: List[Tuple[int, int]] = []
            for y in range(self.h):
                for x in range(self.w):
                    if self.get_a(x, y) > 128:
                        continue
                    if (self.get_a(x - 1, y) > 180 or self.get_a(x + 1, y) > 180 or
                            self.get_a(x, y - 1) > 180 or self.get_a(x, y + 1) > 180):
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
    raw = bytearray()
    row_bytes = canvas.w * 4
    for y in range(canvas.h):
        raw.append(0)
        raw.extend(canvas.buf[y * row_bytes:(y + 1) * row_bytes])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", canvas.w, canvas.h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


# ==============================================================================
# PLAYABLE HEROES — 64x64 x 10 FRAMES x 5 DIRECTION ROWS (640x320)!
# Rows: 0=east (+X), 1=south (+Y), 2=north (-Y), 3=southeast (+45°), 4=northeast (-45°)
# (West, SW, NW mirror Rows 0, 3, 4 via flip_h -> full crisp 8-angle retro pixel art!)
# Columns: [0..3] idle_focus | [4..6] flight_dash | [7] wall_squish | [8..9] brake_fire
# Safe margin: keep opaque pixels inside [3..60, 3..60] for 2px charge outline shader!
# ==============================================================================

HERO_DIRS = [
    ("e",  0.0),                  # Row 0: East (+X) / flip_h -> West
    ("s",  math.pi * 0.5),        # Row 1: South (+Y)
    ("n", -math.pi * 0.5),        # Row 2: North (-Y)
    ("se", math.pi * 0.25),       # Row 3: South-East (+45°) / flip_h -> SW
    ("ne", -math.pi * 0.25),      # Row 4: North-East (-45°) / flip_h -> NW
]


class DirRig:
    """Transforms hero-local (fwd, right) coordinates into crisp 64x64 screen pixels
    for any of the 5 compass rows while keeping screen top-left lighting consistent."""
    def __init__(self, cx: float, cy: float, angle: float) -> None:
        self.cx = cx
        self.cy = cy
        self.fx = math.cos(angle)
        self.fy = math.sin(angle)
        # Right-hand perpendicular vector (clockwise +90 deg from forward in Y-down screen space)
        self.rx = -self.fy
        self.ry = self.fx

    def p(self, fwd: float, right: float) -> Tuple[float, float]:
        return (
            self.cx + fwd * self.fx + right * self.rx,
            self.cy + fwd * self.fy + right * self.ry,
        )

    def pts(self, pairs: Sequence[Tuple[float, float]]) -> List[Tuple[float, float]]:
        return [self.p(f, r) for (f, r) in pairs]


def _draw_vael_frame(c: Canvas, f: int, dname: str, ang: float) -> None:
    is_dash = f in (4, 5, 6)
    is_squish = f == 7
    is_fire = f in (8, 9)
    facing_up = dname in ("n", "ne")

    bob = [0.0, 0.8, 0.8, 0.0, 0.0, -0.8, 0.8, 0.0, 0.0, 0.0][f]
    fwd_shift = [0.0, 0.0, 0.6, 0.0, 1.5, 2.0, 1.5, -1.5, -2.5, -1.0][f]
    cloak_w = [0.0, 1.8, 0.8, -1.8, -2.5, 2.5, -1.8, 1.8, -1.0, 1.0][f]

    # Center shifts slightly away from facing so extended bow + muzzle stay safely inside 64x64
    cx = 32.0 - math.cos(ang) * 4.5 + math.cos(ang) * fwd_shift
    cy = 32.0 - math.sin(ang) * 4.5 + math.sin(ang) * fwd_shift + bob
    rig = DirRig(cx, cy, ang)

    def draw_weapon() -> None:
        g_fwd = 12.5 + (1.5 if is_dash else (-2.5 if f == 8 else 0.0))
        g_r = 2.0
        # Sniper arms gripping bow
        a0, a1 = rig.p(2.0, -8.5), rig.p(g_fwd - 2.0, g_r - 4.0)
        b0, b1 = rig.p(2.0, 8.5), rig.p(g_fwd - 2.0, g_r + 4.0)
        c.line(a0[0], a0[1], a1[0], a1[1], CLOAK[2], 4)
        c.line(b0[0], b0[1], b1[0], b1[1], CLOAK[2], 4)
        c.ellipse(a1[0], a1[1], 2.8, 2.8, IRON[3])
        c.ellipse(b1[0], b1[1], 2.8, 2.8, IRON[3])

        # Wide recurved steel Rail-Bow limbs protruding past shoulders!
        l0 = rig.p(g_fwd - 1.5, g_r - 15.0)
        l1 = rig.p(g_fwd + 5.5, g_r - 4.5)
        lm = rig.p(g_fwd + 7.5, g_r)
        l2 = rig.p(g_fwd + 5.5, g_r + 4.5)
        l3 = rig.p(g_fwd - 1.5, g_r + 15.0)
        c.line(l0[0], l0[1], l1[0], l1[1], IRON[3], 3)
        c.line(l1[0], l1[1], lm[0], lm[1], IRON[4], 3)
        c.line(lm[0], lm[1], l2[0], l2[1], IRON[4], 3)
        c.line(l2[0], l2[1], l3[0], l3[1], IRON[3], 3)
        # Gold limb tips + glowing cyan bowstring
        c.ellipse(l0[0], l0[1], 1.8, 1.8, GOLD[3])
        c.ellipse(l3[0], l3[1], 1.8, 1.8, GOLD[3])
        ls = rig.p(g_fwd - 5.5, g_r)
        c.line(l0[0], l0[1], ls[0], ls[1], CYAN[2], 1)
        c.line(ls[0], ls[1], l3[0], l3[1], CYAN[2], 1)
        # Central rail barrel + glowing cyan Rail-Bolt
        r_tail = rig.p(g_fwd - 6.5, g_r)
        r_tip = rig.p(g_fwd + 12.5, g_r)
        c.line(r_tail[0], r_tail[1], r_tip[0], r_tip[1], INK_DARK, 4)
        c.line(r_tail[0], r_tail[1], r_tip[0], r_tip[1], CYAN[4] if (is_fire or f in (1, 2)) else CYAN[3], 2)
        c.ellipse(r_tip[0], r_tip[1], 1.4, 1.4, WHITE)
        if f == 8:
            mf = rig.p(g_fwd + 13.5, g_r)
            c.ellipse(mf[0], mf[1], 5.5, 5.5, CYAN[2])
            c.ellipse(mf[0], mf[1], 3.2, 3.2, CYAN[4])
            c.ellipse(mf[0], mf[1], 1.8, 1.8, WHITE)
        elif f == 9:
            mf = rig.p(g_fwd + 13.5, g_r)
            c.ellipse(mf[0], mf[1], 3.0, 3.0, CYAN[3])
            c.ellipse(mf[0], mf[1], 1.2, 1.2, WHITE)

    def draw_cloak() -> None:
        if is_dash:
            c.shaded_poly(rig.pts([
                (-20.0, -7.5 + cloak_w), (-2.0, -10.5),
                (2.0, 9.0), (-18.0, 12.0 + cloak_w), (-12.0, 2.5 + cloak_w)
            ]), CLOAK)
            p0, p1 = rig.p(-18.0, -5.5 + cloak_w), rig.p(-5.0, -8.5)
            c.line(p0[0], p0[1], p1[0], p1[1], CYAN[3], 2)
        else:
            c.shaded_poly(rig.pts([
                (-19.0, -11.0 + cloak_w * 0.5), (-2.0, -11.5),
                (2.0, 10.0), (-15.0, 13.5 + cloak_w * 0.5),
                (-13.0, 3.5), (-18.0, -2.0 + cloak_w * 0.5),
            ]), CLOAK)
            c.shaded_poly(rig.pts([
                (-17.0, 5.5 + cloak_w * 0.6), (-3.0, 4.0),
                (-1.0, 9.5), (-15.0, 12.0 + cloak_w * 0.6)
            ]), CYAN)

    def draw_body_and_hood() -> None:
        # Shoulders & asymmetric left steel pauldron
        sh_w = 10.5 if not is_squish else 12.5
        c.shaded_ellipse(cx, cy, sh_w, sh_w, CLOAK)
        lp = rig.p(-1.5, -9.5)
        c.shaded_ellipse(lp[0], lp[1], 6.0, 6.0, IRON)
        c.set(int(lp[0] - 2), int(lp[1] - 2), WHITE)
        b0, b1 = rig.p(-4.5, -7.0), rig.p(3.5, 7.5)
        c.line(b0[0], b0[1], b1[0], b1[1], GOLD[3], 2)

        # Pointed hunter's hood crown seen steeply from above
        c.shaded_poly(rig.pts([
            (-13.5, -2.5), (-2.0, -9.5), (9.0, -6.5),
            (11.5, 0.0), (9.0, 6.5), (-2.0, 9.5)
        ]), CLOAK)
        hr0, hr1 = rig.p(-10.5, -2.5), rig.p(5.5, -4.5)
        c.line(hr0[0], hr0[1], hr1[0], hr1[1], CLOAK[4], 2)

        # Shadowed hood visor & piercing cyan eyes (hidden on pure North back-view!)
        if dname != "n":
            c.poly(rig.pts([
                (4.0, -5.5), (10.5, -3.8), (10.5, 3.8), (4.0, 5.5)
            ]), OUTLINE)
            eye_c = WHITE if f == 8 else CYAN[4]
            e1 = rig.p(7.5, -3.0)
            e2 = rig.p(7.5, 3.0)
            c.ellipse(e1[0], e1[1], 1.5, 1.5, eye_c)
            c.ellipse(e2[0], e2[1], 1.5, 1.5, eye_c)
        else:
            # North back-view: crisp hooded peak seam + cyan collar glint visible at back of neck
            p0, p1 = rig.p(-9.0, 0.0), rig.p(4.0, 0.0)
            c.line(p0[0], p0[1], p1[0], p1[1], CLOAK[4], 2)
            col0, col1 = rig.p(-6.0, -7.0), rig.p(-6.0, 7.0)
            c.line(col0[0], col0[1], col1[0], col1[1], CYAN[2], 2)

    if facing_up:
        draw_weapon()
        draw_cloak()
        draw_body_and_hood()
    else:
        draw_cloak()
        draw_weapon()
        draw_body_and_hood()

    c.outline(OUTLINE, 2)


def make_hero_vael() -> Canvas:
    """Vael (kip_sheet.png): 640x320 (10 poses x 5 directional rows = full 8-angle sniper)."""
    sheet = Canvas(640, 320)
    for r_idx, (dname, ang) in enumerate(HERO_DIRS):
        for f in range(10):
            c = Canvas(64, 64)
            _draw_vael_frame(c, f, dname, ang)
            sheet.blit(f * 64, r_idx * 64, c)
    return sheet


def _draw_torin_frame(c: Canvas, f: int, dname: str, ang: float) -> None:
    is_dash = f in (4, 5, 6)
    is_squish = f == 7
    is_fire = f in (8, 9)
    facing_up = dname in ("n", "ne")

    bob = [0.0, 0.8, 0.8, 0.0, 0.0, -0.8, 0.6, 0.0, 0.0, 0.0][f]
    fwd_shift = [0.0, 0.0, 0.6, 0.0, 1.5, 2.2, 1.5, -1.5, -2.5, -1.0][f]

    cx = 32.0 - math.cos(ang) * 4.0 + math.cos(ang) * fwd_shift
    cy = 32.0 - math.sin(ang) * 4.0 + math.sin(ang) * fwd_shift + bob
    rig = DirRig(cx, cy, ang)

    def draw_pack_and_jets() -> None:
        if is_dash:
            flen = [6.5, 8.5, 6.0][f - 4]
            jp = rig.p(-15.5, 0.0)
            c.ellipse(jp[0], jp[1], flen, flen * 0.85, EMBER[1])
            jp2 = rig.p(-13.5, 0.0)
            c.ellipse(jp2[0], jp2[1], flen * 0.65, flen * 0.55, EMBER[3])
            c.ellipse(jp2[0], jp2[1], 2.5, 2.5, WHITE)

        # Heavy armored furnace backpack (-fwd)
        c.shaded_poly(rig.pts([
            (-15.5, -10.5), (-5.0, -12.5), (-5.0, 12.5), (-15.5, 10.5)
        ]), IRON)
        vent_c = EMBER[4] if (f in (1, 2, 4, 5, 8)) else EMBER[2]
        for side in (-1.0, 1.0):
            vp = rig.p(-10.5, side * 5.0)
            c.ellipse(vp[0], vp[1], 3.0, 2.5, EMBER[0])
            c.ellipse(vp[0], vp[1], 1.8, 1.5, vent_c)

    def draw_blunderbuss() -> None:
        g_fwd = 10.0 + (-3.5 if f == 8 else (-1.0 if f == 9 else 0.0))
        g_r = 8.5
        gp = rig.p(g_fwd - 2.5, g_r + 1.5)
        c.shaded_ellipse(gp[0], gp[1], 5.0, 5.0, IRON)  # armored gauntlet
        # Chunky dark-iron blunderbuss barrel
        c.shaded_poly(rig.pts([
            (g_fwd - 4.0, g_r - 4.5), (g_fwd + 7.5, g_r - 4.5),
            (g_fwd + 7.5, g_r + 4.5), (g_fwd - 4.0, g_r + 4.5)
        ]), IRON)
        # Flared brass bell muzzle
        c.shaded_poly(rig.pts([
            (g_fwd + 6.5, g_r - 4.5), (g_fwd + 13.0, g_r - 7.5),
            (g_fwd + 13.0, g_r + 7.5), (g_fwd + 6.5, g_r + 4.5)
        ]), GOLD)
        m0, m1 = rig.p(g_fwd + 12.2, g_r - 4.5), rig.p(g_fwd + 12.2, g_r + 4.5)
        c.line(m0[0], m0[1], m1[0], m1[1], OUTLINE, 2)
        if f == 8:
            mf = rig.p(g_fwd + 15.0, g_r)
            c.ellipse(mf[0], mf[1], 6.5, 6.5, EMBER[2])
            c.ellipse(mf[0], mf[1], 4.0, 4.0, EMBER[4])
            c.ellipse(mf[0], mf[1], 2.2, 2.2, WHITE)
        elif f == 9:
            mf = rig.p(g_fwd + 14.5, g_r)
            c.ellipse(mf[0], mf[1], 3.8, 3.8, EMBER[1])
            c.ellipse(mf[0], mf[1], 2.0, 2.0, EMBER[3])

    def draw_body_and_helm() -> None:
        # Broad crimson-and-iron torso + massive rounded riveted pauldrons
        c.shaded_ellipse(cx, cy, 13.5 if not is_squish else 15.0, 13.5 if not is_squish else 15.0, CRIMSON)
        for side in (-1.0, 1.0):
            pp = rig.p(-1.0, side * 13.0)
            c.shaded_ellipse(pp[0], pp[1], 8.5, 8.5, IRON)
            t0, t1 = rig.p(-5.0, side * 16.0), rig.p(4.0, side * 16.0)
            c.line(t0[0], t0[1], t1[0], t1[1], GOLD[3], 2)

        # Dark-ringed Iron Great-Helm dome + crimson crest
        hp = rig.p(2.5, 0.0)
        c.ellipse(hp[0], hp[1], 11.5, 11.5, OUTLINE)
        c.shaded_ellipse(hp[0], hp[1], 10.0, 10.0, IRON)
        c.set(int(hp[0] - 4), int(hp[1] - 4), WHITE)
        # Bold crimson crest running back-to-front along top of great-helm
        c.shaded_poly(rig.pts([
            (-7.0, -2.8), (6.0, -2.0), (6.0, 2.0), (-7.0, 2.8)
        ]), CRIMSON)
        cr0, cr1 = rig.p(-5.0, 0.0), rig.p(4.0, 0.0)
        c.line(cr0[0], cr0[1], cr1[0], cr1[1], CRIMSON[4], 1)

        # Blazing furnace-orange visor slit (hidden on pure North back-view!)
        if dname != "n":
            c.poly(rig.pts([
                (7.5, -5.5), (12.0, -4.5), (12.0, 4.5), (7.5, 5.5)
            ]), OUTLINE)
            v0, v1 = rig.p(9.5, -4.0), rig.p(9.5, 4.0)
            c.line(v0[0], v0[1], v1[0], v1[1], EMBER[2], 3)
            v2, v3 = rig.p(9.8, -2.5), rig.p(9.8, 2.5)
            c.line(v2[0], v2[1], v3[0], v3[1], EMBER[4] if not is_fire else WHITE, 2)

    if facing_up:
        draw_blunderbuss()
        draw_pack_and_jets()
        draw_body_and_helm()
    else:
        draw_pack_and_jets()
        draw_blunderbuss()
        draw_body_and_helm()

    c.outline(OUTLINE, 2)


def make_hero_torin() -> Canvas:
    """Torin (bramble_sheet.png): 640x320 (10 poses x 5 directional rows = full 8-angle brawler)."""
    sheet = Canvas(640, 320)
    for r_idx, (dname, ang) in enumerate(HERO_DIRS):
        for f in range(10):
            c = Canvas(64, 64)
            _draw_torin_frame(c, f, dname, ang)
            sheet.blit(f * 64, r_idx * 64, c)
    return sheet


def _draw_vesper_frame(c: Canvas, f: int, dname: str, ang: float) -> None:
    is_dash = f in (4, 5, 6)
    is_fire = f in (8, 9)
    facing_up = dname in ("n", "ne")

    bob = [0.0, 0.8, 0.8, 0.0, 0.0, -0.8, 0.8, 0.0, 0.0, 0.0][f]
    sx = [0.0, 0.0, 0.8, 0.0, 2.5, 3.5, 2.5, -1.5, -2.0, 0.0][f]
    wave = [0.0, 1.8, 0.0, -1.8, -2.5, 2.5, -1.8, 1.8, -1.0, 1.0][f]

    cx = 32.0 - math.cos(ang) * 3.0 + math.cos(ang) * sx
    cy = 32.0 - math.sin(ang) * 3.0 + math.sin(ang) * sx + bob
    rig = DirRig(cx, cy, ang)

    def draw_cloak() -> None:
        c.shaded_poly(rig.pts([
            (-20.0, -5.5 + wave), (-2.0, -10.0),
            (2.0, 9.5), (-16.0, 8.5 + wave), (-12.0, 1.0 + wave * 0.5)
        ]), VIOLET)
        p0, p1 = rig.p(-18.0, -4.5 + wave), rig.p(-4.0, -8.5)
        c.line(p0[0], p0[1], p1[0], p1[1], IRON[4], 1)

    def draw_chakrams() -> None:
        ext = 4.5 if is_fire else (2.0 if is_dash else 0.0)
        for side in (-1.0, 1.0):
            s0 = rig.p(2.0, side * 8.0)
            hg = rig.p(6.5 + ext, side * 11.5)
            c.line(s0[0], s0[1], hg[0], hg[1], VIOLET[1], 4)
            c.ellipse(hg[0], hg[1], 2.5, 2.5, IRON[3])
            kc = rig.p(11.0 + ext, side * 13.5)
            c.ellipse(kc[0], kc[1], 7.8, 7.8, VIOLET[4] if is_fire else IRON[4])
            c.ellipse(kc[0], kc[1], 6.4, 6.4, OBSIDIAN[1])
            c.ellipse(kc[0], kc[1], 5.2, 5.2, VIOLET[2])
            c.clear_ellipse(kc[0], kc[1], 3.4, 3.4)

    def draw_body_and_cowl() -> None:
        c.shaded_ellipse(cx, cy, 10.0, 10.0, OBSIDIAN)
        c.shaded_poly(rig.pts([
            (-12.0, -2.0), (-1.0, -9.0), (10.0, -6.0),
            (12.0, 0.0), (10.0, 6.0), (-1.0, 9.0)
        ]), VIOLET)
        hr0, hr1 = rig.p(-9.0, -2.0), rig.p(6.0, -4.0)
        c.line(hr0[0], hr0[1], hr1[0], hr1[1], VIOLET[4], 2)
        if dname != "n":
            c.poly(rig.pts([
                (5.0, -5.0), (11.0, -3.0), (11.0, 3.0), (5.0, 5.0)
            ]), OUTLINE)
            ec = CRIMSON[4] if not is_fire else WHITE
            e1, e2 = rig.p(8.0, -2.5), rig.p(8.0, 2.5)
            c.ellipse(e1[0], e1[1], 1.3, 1.3, ec)
            c.ellipse(e2[0], e2[1], 1.3, 1.3, ec)

    if facing_up:
        draw_chakrams()
        draw_cloak()
        draw_body_and_cowl()
    else:
        draw_cloak()
        draw_chakrams()
        draw_body_and_cowl()

    c.outline(OUTLINE, 2)


def make_hero_vesper() -> Canvas:
    """Vesper (vesper_sheet.png): 640x320 (10 poses x 5 directional rows = full 8-angle assassin)."""
    sheet = Canvas(640, 320)
    for r_idx, (dname, ang) in enumerate(HERO_DIRS):
        for f in range(10):
            c = Canvas(64, 64)
            _draw_vesper_frame(c, f, dname, ang)
            sheet.blit(f * 64, r_idx * 64, c)
    return sheet


def _draw_volt_frame(c: Canvas, f: int, dname: str, ang: float) -> None:
    is_fire = f in (8, 9)
    facing_up = dname in ("n", "ne")

    bob = [0.0, 0.8, 0.8, 0.0, 0.0, -0.8, 0.8, 0.0, 0.0, 0.0][f]
    sx = [0.0, 0.0, 0.8, 0.0, 2.2, 3.0, 2.2, -1.5, -2.0, 0.0][f]

    cx = 32.0 - math.cos(ang) * 3.0 + math.cos(ang) * sx
    cy = 32.0 - math.sin(ang) * 3.0 + math.sin(ang) * sx + bob
    rig = DirRig(cx, cy, ang)

    def draw_casket() -> None:
        c.shaded_poly(rig.pts([
            (-15.5, -10.5), (-2.0, -13.5), (-2.0, 13.5), (-15.5, 10.5)
        ]), IRON)
        x0, x1 = rig.p(-13.5, -8.5), rig.p(-4.0, 8.5)
        x2, x3 = rig.p(-13.5, 8.5), rig.p(-4.0, -8.5)
        c.line(x0[0], x0[1], x1[0], x1[1], GOLD[3], 2)
        c.line(x2[0], x2[1], x3[0], x3[1], GOLD[3], 2)

    def draw_pylons() -> None:
        ext = 3.5 if is_fire else 0.0
        for side in (-1.0, 1.0):
            s0 = rig.p(2.0, side * 9.5)
            gp = rig.p(9.5 + ext, side * 11.5)
            c.line(s0[0], s0[1], gp[0], gp[1], IRON[2], 5)
            c.shaded_ellipse(gp[0], gp[1], 3.8, 3.8, IRON)
            p_base = rig.p(8.5 + ext, side * 11.5)
            p_tip = rig.p(19.0 + ext, side * 11.5)
            c.line(p_base[0], p_base[1], p_tip[0], p_tip[1], GOLD[2], 4)
            c.line(p_base[0], p_base[1], p_tip[0], p_tip[1], TEAL[3] if (f % 2 == 0 or is_fire) else TEAL[2], 2)
            c.ellipse(p_tip[0], p_tip[1], 3.5, 3.5, TEAL[4] if is_fire else TEAL[3])
            c.ellipse(p_tip[0], p_tip[1], 1.4, 1.4, WHITE)

    def draw_body_and_skull() -> None:
        c.shaded_ellipse(cx, cy, 12.0, 12.0, IRON)
        for side in (-1.0, 1.0):
            pp = rig.p(-1.0, side * 12.0)
            c.shaded_ellipse(pp[0], pp[1], 7.0, 7.0, IRON)
        # Horned skull-reliquary helm
        for side in (-1.0, 1.0):
            c.shaded_poly(rig.pts([
                (-1.0, side * 7.5), (7.0, side * 14.5),
                (9.0, side * 10.5), (4.0, side * 6.5)
            ]), GOLD)
        c.shaded_poly(rig.pts([
            (-8.0, -7.0), (5.5, -8.5), (12.0, -4.0),
            (12.0, 4.0), (5.5, 8.5), (-8.0, 7.0)
        ]), BONE)
        b0, b1 = rig.p(-3.5, -7.5), rig.p(-3.5, 7.5)
        c.line(b0[0], b0[1], b1[0], b1[1], IRON[2], 4)
        if dname != "n":
            for side in (-1.0, 1.0):
                ep = rig.p(8.5, side * 3.8)
                c.ellipse(ep[0], ep[1], 2.2, 2.2, OUTLINE)
                c.ellipse(ep[0], ep[1], 1.2, 1.2, GOLD[4] if not is_fire else WHITE)

    if facing_up:
        draw_pylons()
        draw_casket()
        draw_body_and_skull()
    else:
        draw_casket()
        draw_pylons()
        draw_body_and_skull()

    c.outline(OUTLINE, 2)


def make_hero_volt() -> Canvas:
    """Marrow (volt_sheet.png): 640x320 (10 poses x 5 directional rows = full 8-angle knight)."""
    sheet = Canvas(640, 320)
    for r_idx, (dname, ang) in enumerate(HERO_DIRS):
        for f in range(10):
            c = Canvas(64, 64)
            _draw_volt_frame(c, f, dname, ang)
            sheet.blit(f * 64, r_idx * 64, c)
    return sheet


# ==============================================================================
# STANDARD ENEMIES — 6 FRAMES EACH: [0..3] IDLE (8FPS) | [4..5] ATTACK (12FPS)
# ==============================================================================

def make_shadow_bat() -> Canvas:
    """Crypt Razorwing (shadow_bat.png, 48x48 x 6 = 288x48)."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f in (4, 5)
        sweep_y = [-5, 1, 7, 1, -7, 5][f]
        span_x = [19, 17, 15, 17, 18, 16][f]
        cy = 24 + ([0, 1, 1, 0, -2, 2][f])

        for side in (-1, 1):
            wx0 = 24 + side * 4
            wtip = 24 + side * span_x
            wmid = 24 + side * (span_x * 0.62)
            winn = 24 + side * (span_x * 0.34)
            c.shaded_poly([
                (wx0, cy - 4),
                (wmid, cy - 9 + sweep_y * 0.6),
                (wtip, cy - 2 + sweep_y),
                (wmid + side * 3, cy + 5 + sweep_y * 0.7),
                (wmid - side * 1, cy + 8 + sweep_y * 0.6),
                (winn, cy + 4 + sweep_y * 0.4),
                (wx0, cy + 6),
            ], VIOLET)
            c.line(wx0, cy - 3, wmid, cy - 8 + sweep_y * 0.6, BONE[2], 2)
            c.line(wmid, cy - 8 + sweep_y * 0.6, wtip, cy - 2 + sweep_y, BONE[3], 2)
            c.line(wmid, cy - 7 + sweep_y * 0.6, wmid, cy + 7 + sweep_y * 0.6, VIOLET[0], 1)

        c.shaded_ellipse(24, cy + 2, 6.2, 9.0, CLOAK)
        c.line(24, cy - 2, 24, cy + 10, BONE[1], 2)

        # Fierce angular bone skull-mask crest (dark brow/nasal split — NOT a smooth bean!)
        c.shaded_poly([
            (18, cy - 6), (24, cy - 9), (30, cy - 6),
            (29, cy + 2), (24, cy + 5), (19, cy + 2)
        ], BONE)
        c.rect(23, cy - 4, 2, 7, INK_DARK)  # dark skull nasal ridge
        c.poly([(18, cy - 6), (14, cy - 14), (21, cy - 8)], VIOLET[2])
        c.poly([(30, cy - 6), (34, cy - 14), (27, cy - 8)], VIOLET[2])
        eye_c = WHITE if f == 5 else CRIMSON[4]
        c.rect(19, cy, 3, 2, CRIMSON[2])
        c.rect(26, cy, 3, 2, CRIMSON[2])
        c.set(20, cy, eye_c)
        c.set(27, cy, eye_c)
        if is_atk:
            c.set(19, cy + 1, WHITE)
            c.set(28, cy + 1, WHITE)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


def make_shield_knight() -> Canvas:
    """Ironclad Vanguard (shield_slime.png, 64x64 x 6 = 384x64).
    TRUE 75° TOP-DOWN FACING RIGHT (+X): Pure steel/gold shield (+X), glowing cyan back core (-X)."""
    sheet = Canvas(384, 64)
    for f in range(6):
        c = Canvas(64, 64)
        is_atk = f in (4, 5)
        march = [-2, 0, 2, 0, 0, 0][f]
        sh_push = [0, 0, 0, 0, 2, 3][f]
        cx, cy = 31, 32

        # 1. Exposed rear arcane-cyan crystal weak-spot (-X = BACK!)
        pulse = [0.0, 0.8, 1.2, 0.4, 1.5, 1.8][f]
        c.shaded_ellipse(16, cy, 8.0, 9.5, IRON)
        c.ellipse(14, cy, 5.5 + pulse * 0.35, 7.0 + pulse * 0.4, CYAN[1])
        c.crystal(13, cy, 6.8 + pulse * 0.35, 5.8 + pulse * 0.35, CYAN, angle_deg=0.0, core_white=True)

        # 2. Broad hunched dark-iron torso & pumping pauldrons
        c.shaded_ellipse(cx, cy, 13.0, 16.0, IRON)
        c.shaded_ellipse(cx - 2 + march, cy - 14, 10.0, 7.5, IRON)
        c.shaded_ellipse(cx - 2 - march, cy + 14, 10.0, 7.5, IRON)
        c.line(cx - 7 + march, cy - 17, cx + 3 + march, cy - 17, GOLD[3], 2)
        c.line(cx - 7 - march, cy + 17, cx + 3 - march, cy + 17, GOLD[3], 2)
        c.rect(cx - 8, cy - 6, 8, 12, CRIMSON[1])
        c.rect(cx - 7, cy - 5, 6, 10, CRIMSON[2])

        # 3. Top-down iron helmet dome + crimson visor (+X)
        c.shaded_ellipse(cx + 2, cy, 9.5, 9.5, IRON)
        c.rect(cx - 3, cy - 5, 5, 3, IRON[4])
        c.rect(cx + 7, cy - 5, 4, 10, OUTLINE)
        c.rect(cx + 8, cy - 4, 2, 8, CRIMSON[3] if not is_atk else EMBER[4])

        # 4. Massive curved riveted iron & brass tower shield on FRONT (+X) — ZERO CYAN, ZERO DETACHED STICK!
        c.arc_band(cx - 4 + sh_push, cy, 19.5, 28.5, -1.08, 1.08, IRON, INK_DARK)
        # Clean curved attack glint INSIDE the shield bevel (stays x <= 59!)
        if is_atk:
            c.arc_band(cx - 4 + sh_push, cy, 25.0, 27.5, -0.88, 0.88, GOLD if f == 5 else IRON, (0, 0, 0, 0))
        c.shaded_ellipse(cx + 20 + sh_push, cy, 4.5, 7.5, GOLD)
        c.set(cx + 21 + sh_push, cy - 2, GOLD[4])
        for ang_d in (-48, -26, 26, 48):
            r = math.radians(ang_d)
            rx = int(round(cx - 4 + sh_push + math.cos(r) * 24.0))
            ry = int(round(cy + math.sin(r) * 24.0))
            c.rect(rx - 1, ry - 1, 2, 2, GOLD[3])
            c.set(rx - 1, ry - 1, WHITE)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 64, 0, c)
    return sheet


def make_rune_totem() -> Canvas:
    """Cursed Obelisk (rune_totem.png, 56x56 x 6 = 336x56).
    True steep-overhead 3D monolith: raised octagonal rune top cap + visible southern plinth wall face!"""
    sheet = Canvas(336, 56)
    for f in range(6):
        c = Canvas(56, 56)
        is_atk = f in (4, 5)
        cx = 28
        top_cy = 24  # Raised slightly so the 3D south (+Y) stone wall plinth shows cleanly below!

        # 1. Visible 3D southern basalt plinth wall face (gives unmistakable vertical monolith height!)
        pts_base = [(cx + math.cos(i * math.tau / 8 + math.pi / 8) * 21.5,
                     (top_cy + 8) + math.sin(i * math.tau / 8 + math.pi / 8) * 19.5) for i in range(8)]
        c.poly(pts_base, STONE[0])
        # Stepped dark masonry bevels on south face
        c.rect(11, 35, 34, 11, STONE[1])
        c.line(18, 36, 18, 46, STONE[0], 2)
        c.line(37, 36, 37, 46, STONE[0], 2)
        c.line(11, 41, 45, 41, STONE[0], 1)

        # 2. Raised beveled octagonal monolith top cap
        pts_outer = [(cx + math.cos(i * math.tau / 8 + math.pi / 8) * 21.5,
                      top_cy + math.sin(i * math.tau / 8 + math.pi / 8) * 19.0) for i in range(8)]
        pts_inner = [(cx + math.cos(i * math.tau / 8 + math.pi / 8) * 15.5,
                      top_cy + math.sin(i * math.tau / 8 + math.pi / 8) * 13.5) for i in range(8)]
        c.shaded_poly(pts_outer, STONE)
        for i in (4, 5, 6):
            p0, p1 = pts_outer[i], pts_outer[(i + 1) % 8]
            c.line(p0[0], p0[1], p1[0], p1[1], STONE[4], 2)
        c.shaded_poly(pts_inner, STONE)

        # Heavy rusted iron chain bands wrapping across top & down front wall
        for band_y in (15, 32):
            c.rect(10, band_y, 36, 4, IRON[0])
            for lx in range(12, 44, 6):
                c.rect(lx, band_y, 4, 3, IRON[2])
                c.set(lx + 1, band_y, IRON[4])

        # Glowing molten-amber top rune sigil
        glow_r = EMBER[4] if (is_atk or f in (1, 2)) else EMBER[2]
        core_c = WHITE if f == 5 else EMBER[4]
        c.ellipse(cx, top_cy, 11.0 if not is_atk else 13.0, 10.0 if not is_atk else 11.5, EMBER[0])
        c.line(cx, top_cy - 10, cx, top_cy + 10, glow_r, 3)
        c.line(cx - 10, top_cy, cx + 10, top_cy, glow_r, 3)
        c.line(cx - 6, top_cy - 6, cx + 6, top_cy + 6, EMBER[1] if not is_atk else EMBER[3], 2)
        c.line(cx + 6, top_cy - 6, cx - 6, top_cy + 6, EMBER[1] if not is_atk else EMBER[3], 2)
        c.ellipse(cx, top_cy, 3.8 if not is_atk else 5.2, 3.5 if not is_atk else 4.8, core_c)

        # Orbiting spark mote
        ang = f * 1.05
        sx = int(round(cx + math.cos(ang) * 17.0))
        sy = int(round(top_cy + math.sin(ang) * 15.0))
        c.rect(sx - 1, sy - 1, 2, 2, EMBER[4])

        c.outline(OUTLINE, 2)
        sheet.blit(f * 56, 0, c)
    return sheet


def make_lantern_eye() -> Canvas:
    """Brazier Watcher (lantern_eye.png, 48x48 x 6 = 288x48)."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f in (4, 5)
        bob = [0, 1, 2, 1, -1, -2][f]
        cx, cy = 24, 24 + bob

        # 1. Attack flame tongues flaring from sides on F4/F5 for unmistakable telegraph!
        if is_atk:
            f_ext = 19 if f == 5 else 17
            c.poly([(cx - 12, cy), (cx - f_ext, cy - 5), (cx - 10, cy - 8)], EMBER[2])
            c.poly([(cx + 12, cy), (cx + f_ext, cy - 5), (cx + 10, cy - 8)], EMBER[2])
            c.set(cx - f_ext + 2, cy - 4, EMBER[4])
            c.set(cx + f_ext - 2, cy - 4, EMBER[4])

        # 2. Glowing furnace glass interior
        c.shaded_ellipse(cx, cy + 3, 14.5, 14.5, EMBER)
        c.ellipse(cx, cy + 3, 11.5, 11.5, EMBER[3] if not is_atk else EMBER[4])
        c.ellipse(cx, cy + 3, 8.0, 8.0, EMBER[4] if not is_atk else WHITE)

        # 3. Giant sinister glowing crimson slit-eye
        pupil_dx = [0, 1, 0, -1, 0, 0][f]
        c.ellipse(cx + pupil_dx, cy + 5, 7.0, 6.2, CRIMSON[2])
        c.ellipse(cx + pupil_dx, cy + 5, 5.2, 4.5, CRIMSON[3] if not is_atk else CRIMSON[4])
        slit_w = 2 if not is_atk else 3
        c.rect(cx + pupil_dx - slit_w // 2, cy + 1, slit_w, 9, OUTLINE)
        c.set(cx + pupil_dx, cy + 4, WHITE if is_atk else CRIMSON[4])

        # 4. Crisp wrought-iron lantern bars & smooth outer iron ring (zero noisy scallops)
        c.arc_band(cx, cy + 3, 13.0, 15.5, -math.pi, math.pi, IRON, INK_DARK)
        for ang_d in (-145, -100, -45, 25, 90, 155):
            r = math.radians(ang_d)
            c.line(cx, cy - 5, cx + math.cos(r) * 14.5, cy + 3 + math.sin(r) * 14.5, IRON[1], 2)

        # 5. Ornate steep-overhead wrought-iron lantern dome cap
        cap_pts = [(cx + math.cos(i * math.tau / 8) * 12.0,
                    cy - 5 + math.sin(i * math.tau / 8) * 10.0) for i in range(8)]
        c.shaded_poly(cap_pts, IRON)
        c.shaded_ellipse(cx, cy - 6, 5.5, 4.5, IRON)
        c.ellipse(cx, cy - 7, 2.5, 2.0, GOLD[3])
        c.set(cx - 1, cy - 8, WHITE)

        if f == 5:
            c.line(cx - 9, cy + 5, cx + 9, cy + 5, CRIMSON[4], 2)
            c.line(cx, cy - 2, cx, cy + 12, WHITE, 1)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


def make_puffer_shroom() -> Canvas:
    """Spiked Caltrop Fiend (puffer_shroom.png, 48x48 x 6 = 288x48)."""
    sheet = Canvas(288, 48)
    for f in range(6):
        c = Canvas(48, 48)
        is_atk = f in (4, 5)
        cx, cy = 24, 24
        spike_ext = [18.0, 19.0, 18.5, 17.5, 19.8, 20.2][f]
        rot_off = [0.0, 0.08, 0.16, 0.08, 0.28, 0.39][f]

        for k in range(8):
            ang = k * math.pi / 4.0 + rot_off
            perp = ang + math.pi * 0.5
            tip_x = cx + math.cos(ang) * spike_ext
            tip_y = cy + math.sin(ang) * spike_ext
            b1_x = cx + math.cos(ang) * 9.0 + math.cos(perp) * 3.8
            b1_y = cy + math.sin(ang) * 9.0 + math.sin(perp) * 3.8
            b2_x = cx + math.cos(ang) * 9.0 - math.cos(perp) * 3.8
            b2_y = cy + math.sin(ang) * 9.0 - math.sin(perp) * 3.8
            c.shaded_poly([(b1_x, b1_y), (tip_x, tip_y), (b2_x, b2_y)], IRON)
            mid_x = cx + math.cos(ang) * (spike_ext * 0.70)
            mid_y = cy + math.sin(ang) * (spike_ext * 0.70)
            c.line(mid_x, mid_y, tip_x, tip_y, CRIMSON[4] if is_atk else CRIMSON[3], 2)
            c.set(int(round(tip_x)), int(round(tip_y)), WHITE if f == 5 else CRIMSON[4])

        c.shaded_ellipse(cx, cy, 12.0, 12.0, IRON)
        c.shaded_ellipse(cx, cy, 9.5, 9.5, OBSIDIAN)

        glow = CRIMSON[4] if (is_atk or f in (1, 2)) else CRIMSON[2]
        core = WHITE if f == 5 else EMBER[4]
        c.line(cx - 7, cy, cx + 7, cy, glow, 3)
        c.line(cx, cy - 7, cx, cy + 7, glow, 3)
        c.line(cx - 4, cy - 4, cx + 4, cy + 4, CRIMSON[3], 2)
        c.ellipse(cx, cy, 3.8 if not is_atk else 5.2, 3.8 if not is_atk else 5.2, core)

        c.outline(OUTLINE, 2)
        sheet.blit(f * 48, 0, c)
    return sheet


# ==============================================================================
# MINI-BOSS — DREAD IRONLORD (128x128 x 6 = 768x128 -> ~66x66 world = 1.5x!)
# ZERO CELL CLIPPING (all geometry safely within [6..121, 6..121]!)
# ==============================================================================

def make_dread_ironlord() -> Canvas:
    """Dread Ironlord Mini-Boss (royal_slime.png, 128x128 x 6 = 768x128)."""
    sheet = Canvas(768, 128)
    for f in range(6):
        c = Canvas(128, 128)
        is_atk = f in (4, 5)
        march = [-3, 0, 3, 0, 0, 0][f]
        push = [0, 0, 0, 0, 3, 5][f]
        cx, cy = 59, 64

        # 1. Massive exposed rear arcane-cyan reactor core (-X = BACK WEAK SPOT!)
        pulse = [0.0, 1.5, 2.5, 1.0, 3.5, 4.5][f]
        c.shaded_poly([
            (10, cy - 21), (32, cy - 25), (36, cy), (32, cy + 25), (10, cy + 21)
        ], IRON)
        c.ellipse(21, cy, 11.5 + pulse * 0.4, 15.0 + pulse * 0.5, CYAN[1])
        c.crystal(19, cy, 12.5 + pulse * 0.4, 10.5 + pulse * 0.4, CYAN, angle_deg=0.0, core_white=True)
        c.crystal(23, cy - 11, 7.0, 5.0, CYAN, angle_deg=-25.0, core_white=False)
        c.crystal(23, cy + 11, 7.0, 5.0, CYAN, angle_deg=25.0, core_white=False)
        c.rect(27, cy - 19, 4, 38, IRON[1])
        c.rect(28, cy - 17, 2, 34, IRON[3])

        # 2. Wicked Iron War-Flail (safely inside y <= 120 on ALL frames!)
        fl_ang = [0.10, 0.25, 0.10, -0.05, 0.42, 0.58][f]
        hx_f = cx + 10 + march
        hy_f = cy + 32
        bx_f = hx_f + math.cos(fl_ang) * 20
        by_f = hy_f + math.sin(fl_ang) * 16
        c.line(hx_f, hy_f, bx_f, by_f, IRON[2], 4)
        c.line(hx_f, hy_f, bx_f, by_f, IRON[4], 1)
        for k in range(6):
            sa = k * math.tau / 6.0 + fl_ang
            c.line(bx_f, by_f, bx_f + math.cos(sa) * 12, by_f + math.sin(sa) * 12, IRON[3], 3)
            c.set(int(bx_f + math.cos(sa) * 12), int(by_f + math.sin(sa) * 12), WHITE)
        c.shaded_ellipse(bx_f, by_f, 8.5, 8.5, IRON)

        # 3. Hulking Armored Juggernaut Torso & Sculpted Spiked Pauldrons
        c.shaded_ellipse(cx, cy, 26.5, 32.0, IRON)
        c.shaded_poly([
            (cx - 22, cy - 21), (cx + 4, cy - 23), (cx + 11, cy),
            (cx + 4, cy + 23), (cx - 22, cy + 21)
        ], CRIMSON)
        for side, m_off in ((-1, march), (1, -march)):
            px = cx - 4 + m_off
            py = cy + side * 29
            c.shaded_ellipse(px, py, 20.0, 14.5, IRON)
            # Swept, curved metallic pauldron spikes (NOT flat vertical triangles!)
            for sp_x, lean in ((-10, -3), (0, 2), (10, 5)):
                c.shaded_poly([
                    (px + sp_x - 3, py + side * 11),
                    (px + sp_x + lean, py + side * 21),
                    (px + sp_x + 4, py + side * 10),
                ], IRON)
                c.line(px + sp_x, py + side * 12, px + sp_x + lean, py + side * 20, IRON[4], 1)
            c.line(px - 14, py + side * 7, px + 14, py + side * 7, GOLD[3], 3)

        # 4. Horned Iron Executioner Great-Helm & Jagged Gold Crown
        hx_c = cx + 7
        c.shaded_ellipse(hx_c, cy, 17.5, 17.5, IRON)
        for side in (-1, 1):
            c.shaded_poly([
                (hx_c - 6, cy + side * 13),
                (hx_c + 6, cy + side * 25),
                (hx_c + 15, cy + side * 22),
                (hx_c + 8, cy + side * 11)
            ], GOLD)
        c.shaded_poly([
            (hx_c - 12, cy - 10), (hx_c - 4, cy - 13), (hx_c + 4, cy - 9),
            (hx_c + 4, cy + 9), (hx_c - 4, cy + 13), (hx_c - 12, cy + 10)
        ], GOLD)
        c.rect(hx_c - 8, cy - 7, 5, 14, GOLD[4])
        c.rect(hx_c + 9, cy - 10, 8, 20, OUTLINE)
        c.rect(hx_c + 11, cy - 8, 5, 16, EMBER[2])
        c.rect(hx_c + 12, cy - 5, 3, 10, EMBER[4] if not is_atk else WHITE)

        # 5. Colossal Spiked Iron & Gold Kite Shield on FRONT (+X) — capped safely at x <= 120!
        c.arc_band(cx - 8 + push, cy, 38.0, 53.0, -1.04, 1.04, IRON, INK_DARK)
        # Clean blazing inner attack bevel (zero choppy overlap over spikes!)
        if is_atk:
            c.arc_band(cx - 8 + push, cy, 40.5, 44.0, -0.94, 0.94, EMBER if f == 5 else GOLD, (0, 0, 0, 0))
        c.shaded_poly([
            (cx + 39 + push, cy - 15), (cx + 50 + push, cy),
            (cx + 39 + push, cy + 15), (cx + 34 + push, cy)
        ], GOLD)
        c.shaded_ellipse(cx + 40 + push, cy, 6.0, 8.5, BONE)
        c.rect(cx + 42 + push, cy - 4, 3, 3, OUTLINE)
        c.rect(cx + 42 + push, cy + 1, 3, 3, OUTLINE)
        for ang_d in (-44, -22, 22, 44):
            r = math.radians(ang_d)
            bx = cx - 8 + push + math.cos(r) * 51.0
            by = cy + math.sin(r) * 51.0
            tx = cx - 8 + push + math.cos(r) * 59.0
            ty = cy + math.sin(r) * 59.0
            c.line(bx, by, tx, ty, IRON[4], 4)
            c.set(int(tx), int(ty), WHITE)
            rx = int(cx - 8 + push + math.cos(r) * 45.0)
            ry = int(cy + math.sin(r) * 45.0)
            c.ellipse(rx, ry, 2.5, 2.5, GOLD[4] if is_atk else GOLD[3])

        c.outline(OUTLINE, 2)
        sheet.blit(f * 128, 0, c)
    return sheet


# ==============================================================================
# SECTOR BOSS — THE OBSIDIAN WARDEN (192x192 x 6 = 1152x192 -> 96x96 world = 1.5x!)
# ZERO LEFT-EDGE CLIPPING (all geometry & 3px outline safely within [8..185, 8..185]!)
# ==============================================================================

def make_obsidian_warden() -> Canvas:
    """The Obsidian Warden Boss (crystal_warden.png, 192x192 x 6 = 1152x192)."""
    sheet = Canvas(1152, 192)
    for f in range(6):
        c = Canvas(192, 192)
        is_atk = f in (4, 5)
        breathe = [0, 1.5, 2.5, 1.0, 3.0, 4.5][f]
        wing_shift = [0, 2, 3, 1, -3, -4][f]
        cx, cy = 101, 96  # Shifted right so rear crystal spire never touches x=0!

        # 1. GIANT RADIANT ARCANE-CYAN CRYSTAL BATTERY SPIRE ON REAR SPINE (-X = 2X WEAK POINT!)
        c.shaded_poly([
            (28, cy - 33), (62, cy - 41), (70, cy), (62, cy + 41), (28, cy + 33)
        ], OBSIDIAN)
        c.ellipse(38, cy, 22.0 + breathe * 0.6, 33.0 + breathe * 0.8, CYAN[1])
        c.ellipse(36, cy, 16.0 + breathe * 0.5, 25.0 + breathe * 0.6, CYAN[2])
        # Central & flanking crystals — leftmost tip >= x=11 even at F5!
        c.crystal(32, cy, 20.0 + breathe * 0.5, 15.0, CYAN, angle_deg=0.0, core_white=True)
        c.crystal(38, cy - 22, 16.0, 10.0, CYAN, angle_deg=-26.0, core_white=True)
        c.crystal(38, cy + 22, 16.0, 10.0, CYAN, angle_deg=26.0, core_white=True)
        c.crystal(49, cy - 34, 11.5, 7.0, CYAN, angle_deg=-42.0, core_white=False)
        c.crystal(49, cy + 34, 11.5, 7.0, CYAN, angle_deg=42.0, core_white=False)
        if f % 2 == 1 or is_atk:
            c.line(18, cy - 16, 28, cy - 5, WHITE, 2)
            c.line(18, cy + 16, 28, cy + 5, WHITE, 2)

        # 2. Colossal layered obsidian carapace & stepped magma fissures
        c.shaded_poly([
            (50, cy - 51), (100, cy - 64), (146, cy - 45), (158, cy),
            (146, cy + 45), (100, cy + 64), (50, cy + 51), (42, cy)
        ], OBSIDIAN)

        # Sweeping Winged Armored Shoulder Buttresses
        for side in (-1, 1):
            ws = abs(wing_shift)
            c.shaded_poly([
                (56, cy + side * 43),
                (82, cy + side * (76 + ws)),
                (130, cy + side * (72 + ws)),
                (148, cy + side * 45),
                (120, cy + side * 34),
                (72, cy + side * 32),
            ], IRON)
            c.shaded_poly([
                (66, cy + side * 45),
                (88, cy + side * (66 + ws)),
                (124, cy + side * (62 + ws)),
                (138, cy + side * 45),
            ], OBSIDIAN)
            c.line(82, cy + side * (74 + ws), 128, cy + side * (70 + ws), GOLD[3], 4)
            c.line(86, cy + side * (71 + ws), 124, cy + side * (67 + ws), GOLD[4], 1)
            # Organic stepped pixel-art magma cracks (NOT straight vector stripes!)
            mag_c = EMBER[4] if (is_atk or f in (1, 2)) else EMBER[2]
            pts_cr = [
                (74, cy + side * 50), (90, cy + side * 56),
                (104, cy + side * 51), (120, cy + side * 57)
            ]
            for i in range(len(pts_cr) - 1):
                c.line(pts_cr[i][0], pts_cr[i][1], pts_cr[i + 1][0], pts_cr[i + 1][1], EMBER[0], 5)
                c.line(pts_cr[i][0], pts_cr[i][1], pts_cr[i + 1][0], pts_cr[i + 1][1], mag_c, 2)

        # 3. Central Magma-Cracked Obsidian Core & Cathedral Iron Ribs
        c.shaded_ellipse(cx - 2, cy, 37.0, 41.0, OBSIDIAN)
        fiss_c = EMBER[4] if is_atk else EMBER[3]
        for ang_d in (-125, -65, -20, 20, 65, 125):
            r = math.radians(ang_d)
            mid_x = cx - 2 + math.cos(r + 0.14) * 16
            mid_y = cy + math.sin(r + 0.14) * 17
            end_x = cx - 2 + math.cos(r) * 32
            end_y = cy + math.sin(r) * 34
            c.line(cx - 2, cy, mid_x, mid_y, EMBER[1], 4)
            c.line(mid_x, mid_y, end_x, end_y, EMBER[1], 3)
            c.line(cx - 2, cy, mid_x, mid_y, fiss_c, 2)
            c.line(mid_x, mid_y, end_x, end_y, fiss_c, 1)
        for rx_off in (-19, -4, 11):
            c.shaded_poly([
                (cx + rx_off - 4, cy - 29), (cx + rx_off + 5, cy - 25),
                (cx + rx_off + 5, cy + 25), (cx + rx_off - 4, cy + 29)
            ], IRON)
            c.line(cx + rx_off, cy - 25, cx + rx_off, cy + 25, GOLD[2], 2)

        # 4. Stern Cathedral Iron Sentinel Crown-Helm with Blazing Crimson Visor (+X)
        hx_c = cx + 19
        c.shaded_poly([
            (hx_c - 17, cy - 21), (hx_c + 11, cy - 25), (hx_c + 23, cy - 14),
            (hx_c + 25, cy), (hx_c + 23, cy + 14), (hx_c + 11, cy + 25), (hx_c - 17, cy + 21)
        ], IRON)
        c.shaded_poly([
            (hx_c - 11, cy - 13), (hx_c + 8, cy - 9),
            (hx_c + 8, cy + 9), (hx_c - 11, cy + 13)
        ], GOLD)
        c.rect(hx_c + 11, cy - 15, 10, 30, OUTLINE)
        c.rect(hx_c + 13, cy - 12, 6, 24, CRIMSON[2])
        c.rect(hx_c + 15, cy - 8, 4, 16, EMBER[3] if not is_atk else WHITE)
        c.rect(hx_c + 16, cy - 4, 2, 8, WHITE)

        # 5. Twin Monolithic Interlocked Obsidian Bastion Shields (+X) — capped safely at x <= 183!
        sh_x = cx - 4 + (breathe * 0.6)
        for side in (-1, 1):
            c.shaded_poly([
                (sh_x + 40, cy + side * 55),
                (sh_x + 65, cy + side * 43),
                (sh_x + 79, cy + side * 6),
                (sh_x + 58, cy + side * 2),
                (sh_x + 44, cy + side * 27),
            ], OBSIDIAN)
            c.shaded_poly([
                (sh_x + 46, cy + side * 47),
                (sh_x + 63, cy + side * 37),
                (sh_x + 73, cy + side * 9),
                (sh_x + 59, cy + side * 7),
            ], IRON)
            c.line(sh_x + 64, cy + side * 42, sh_x + 77, cy + side * 7, GOLD[3], 4)
            c.line(sh_x + 62, cy + side * 40, sh_x + 74, cy + side * 8, GOLD[4], 1)
            # Stepped magma rune on each front shield (warm ember, ZERO cyan!)
            c.line(sh_x + 54, cy + side * 34, sh_x + 61, cy + side * 25, EMBER[4] if is_atk else EMBER[2], 3)
            c.line(sh_x + 61, cy + side * 25, sh_x + 66, cy + side * 17, EMBER[4] if is_atk else EMBER[2], 2)

        c.shaded_poly([
            (sh_x + 58, cy - 12), (sh_x + 82, cy),
            (sh_x + 58, cy + 12), (sh_x + 50, cy)
        ], GOLD)
        c.ellipse(sh_x + 64, cy, 4.8, 4.8, EMBER[3] if not is_atk else WHITE)
        if is_atk:
            c.line(sh_x + 75, cy - 35, sh_x + 84, cy, EMBER[4], 3)
            c.line(sh_x + 84, cy, sh_x + 75, cy + 35, EMBER[4], 3)

        c.outline(OUTLINE, 3)
        sheet.blit(f * 192, 0, c)
    return sheet


# ==============================================================================
# TILES & PROJECTILES
# ==============================================================================

def make_tile_floor() -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, STONE[0])
    c.rect(1, 1, 14, 14, STONE[1])
    c.rect(17, 1, 14, 14, STONE[1])
    c.rect(1, 17, 22, 14, STONE[1])
    c.rect(25, 17, 6, 14, STONE[1])
    c.line(2, 2, 13, 2, STONE[2])
    c.line(18, 2, 29, 2, STONE[2])
    c.line(2, 18, 21, 18, STONE[2])
    for (x, y, col) in [
        (5, 6, STONE[0]), (6, 7, STONE[0]), (7, 7, STONE[2]),
        (22, 9, STONE[2]), (24, 11, STONE[0]), (11, 24, STONE[0]),
        (12, 25, STONE[0]), (18, 22, STONE[2]), (28, 23, STONE[2]),
    ]:
        c.set(x, y, col)
    return c


def make_tile_wall() -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, OUTLINE)
    blocks = [(1, 1, 18, 9), (21, 1, 10, 9), (1, 12, 11, 9), (14, 12, 17, 9), (1, 23, 21, 8), (24, 23, 7, 8)]
    for bx, by, bw, bh in blocks:
        c.rect(bx, by, bw, bh, STONE[1])
        c.rect(bx + 1, by + 1, bw - 2, bh - 2, STONE[2])
        c.line(bx + 1, by + 1, bx + bw - 2, by + 1, STONE[3])
        c.line(bx + 1, by + bh - 1, bx + bw - 2, by + bh - 1, STONE[0])
    return c


def make_tile_bumper() -> Canvas:
    c = Canvas(28, 28)
    c.shaded_ellipse(14, 14, 11.5, 11.5, IRON)
    c.ellipse(14, 14, 6.5, 6.5, IRON[0])
    c.ellipse(14, 14, 4.5, 4.5, EMBER[2])
    c.ellipse(14, 14, 2.2, 2.2, EMBER[4])
    for ang_deg in (45, 135, 225, 315):
        r = math.radians(ang_deg)
        c.set(int(round(14 + math.cos(r) * 8.5)), int(round(14 + math.sin(r) * 8.5)), GOLD[3])
    c.outline(OUTLINE, 1)
    return c


def make_cursed_altar() -> Canvas:
    """68x68 2x top-down 70-deg Gothic Sacrificial Blood Reliquary (renders 34x34 world)."""
    c = Canvas(68, 68)
    cx = 34

    # 1. Lower octagonal weathered obsidian plinth & front chiseled steps
    c.shaded_poly([
        (14, 28), (54, 28), (61, 36), (61, 51),
        (52, 60), (16, 60), (7, 51), (7, 36),
    ], OBSIDIAN)
    # Front stone step risers & cracks
    c.rect(18, 53, 32, 6, STONE[0])
    c.rect(19, 52, 30, 4, STONE[2])
    c.line(20, 52, 48, 52, STONE[3])
    c.rect(21, 57, 26, 3, STONE[1])
    c.line(22, 57, 46, 57, STONE[3])
    for sx in (26, 34, 42):
        c.line(sx, 52, sx, 59, OBSIDIAN[0])

    # Golden corner clasps on base dais
    for (gx, gy) in ((12, 35), (55, 35), (13, 52), (54, 52)):
        c.rect(gx - 1, gy - 1, 3, 3, GOLD[2])
        c.set(gx, gy, GOLD[4])

    # 2. Raised sacrificial altar block (70-deg top face + chiseled front skirt)
    c.shaded_poly([
        (16, 36), (52, 36), (54, 48), (14, 48),
    ], STONE)
    c.rect(16, 42, 36, 7, OBSIDIAN[1])
    c.line(16, 42, 52, 42, GOLD[2])
    c.line(15, 48, 53, 48, OBSIDIAN[0])

    # Carved golden & crimson blood-pact filigree on front skirt
    for rx in (22, 28, 40, 46):
        c.line(rx, 44, rx, 47, GOLD[3])
    c.poly([(31, 41), (37, 41), (35, 50), (33, 50)], CRIMSON[2])
    c.line(34, 42, 34, 55, CRIMSON[3])
    c.set(34, 56, CRIMSON[4])
    c.line(29, 43, 29, 51, CRIMSON[1])
    c.line(39, 43, 39, 50, CRIMSON[2])

    # Top obsidian altar slab with gilded inner rune border
    c.shaded_poly([
        (17, 17), (51, 17), (54, 38), (14, 38),
    ], OBSIDIAN)
    c.line(18, 18, 50, 18, STONE[4])
    c.line(17, 20, 51, 20, GOLD[2])
    c.line(16, 36, 52, 36, GOLD[3])
    c.line(17, 20, 16, 36, GOLD[2])
    c.line(51, 20, 52, 36, GOLD[1])

    # 3. Recessed Sacrificial Blood Chalice Basin in center of slab
    c.shaded_ellipse(cx, 28, 12.5, 8.8, IRON)
    c.ellipse(cx, 28, 10.2, 7.0, OBSIDIAN[0])
    c.shaded_ellipse(cx, 28.5, 9.2, 6.0, CRIMSON, lx=-0.4, ly=-0.5, rim_dark=False)
    # Specular blood ripples & overflowing channel spout
    c.ellipse(cx - 2.5, 26.5, 3.6, 1.8, CRIMSON[4])
    c.set(cx - 3, 26, WHITE)
    c.rect(cx - 2, 34, 4, 6, CRIMSON[2])
    c.line(cx, 33, cx, 41, CRIMSON[4])

    # 4. Twin Horned Bone Skull Pillars flanking the basin
    for side in (-1, 1):
        kx = cx + side * 19
        ky = 29
        # Swept dark iron horn curving outward
        c.line(kx + side * 2, ky - 3, kx + side * 7, ky - 8, IRON[3], 3)
        c.line(kx + side * 7, ky - 8, kx + side * 9, ky - 12, BONE[3], 2)
        # Sculpted bone cranium & jaw
        c.shaded_ellipse(kx, ky, 5.2, 5.6, BONE)
        c.rect(kx - 2, ky + 3, 5, 3, BONE[2])
        for tx in (kx - 2, kx, kx + 2):
            c.set(tx, ky + 5, OUTLINE)
        # Hollow eye sockets with glowing crimson pinpoints
        c.rect(kx - 3, ky - 1, 2, 2, OUTLINE)
        c.rect(kx + 1, ky - 1, 2, 2, OUTLINE)
        c.set(kx - 2 if side < 0 else kx - 3, ky - 1, CRIMSON[4])
        c.set(kx + 2 if side > 0 else kx + 1, ky - 1, CRIMSON[4])

    # 5. Twin Melted Ritual Tallow Candles on upper rear corners
    for cx_c in (20, 48):
        # Brass candle sconce
        c.ellipse(cx_c, 18, 3.4, 2.0, GOLD[2])
        c.set(cx_c - 1, 18, GOLD[4])
        # Ivory wax pillar & drips
        c.rect(cx_c - 2, 11, 4, 7, BONE[3])
        c.line(cx_c - 1, 11, cx_c - 1, 17, BONE[4])
        c.line(cx_c + 1, 12, cx_c + 1, 17, BONE[1])
        c.set(cx_c - 2, 15, BONE[4])
        # Wick & layered ember-white flame
        c.set(cx_c, 10, OUTLINE)
        c.ellipse(cx_c, 8, 2.0, 2.8, EMBER[2])
        c.ellipse(cx_c, 8.2, 1.2, 1.8, EMBER[4])
        c.set(cx_c, 8, WHITE)

    c.outline(OUTLINE, 2)
    return c


def make_projectiles(out_dir: Path) -> None:
    c = Canvas(24, 10)
    c.poly([(2, 5), (16, 2), (22, 5), (16, 8)], CYAN[2])
    c.poly([(6, 5), (16, 3), (21, 5), (16, 7)], WHITE)
    c.outline(OUTLINE, 1)
    save_png(out_dir / "proj_rail_bolt.png", c)

    c = Canvas(10, 10)
    c.ellipse(5, 5, 3.2, 3.2, EMBER[1])
    c.ellipse(5, 5, 2.0, 2.0, EMBER[4])
    c.set(5, 4, WHITE)
    c.outline(OUTLINE, 1)
    save_png(out_dir / "proj_flak_pellet.png", c)

    c = Canvas(14, 8)
    c.poly([(1, 4), (9, 1), (13, 4), (9, 7)], GOLD[4])
    c.line(4, 4, 11, 4, WHITE, 2)
    c.outline(OUTLINE, 1)
    save_png(out_dir / "proj_spark_bolt.png", c)

    c = Canvas(12, 12)
    c.ellipse(6, 6, 4.5, 4.5, MAGENTA[2])
    c.ellipse(6, 6, 3.2, 3.2, CRIMSON[4])
    c.ellipse(5.5, 5.5, 1.6, 1.6, WHITE)
    c.outline(OUTLINE, 1)
    save_png(out_dir / "proj_enemy_orb.png", c)

    c = Canvas(18, 6)
    c.poly([(1, 3), (12, 1), (17, 3), (12, 5)], MAGENTA[2])
    c.line(5, 3, 15, 3, WHITE, 1)
    c.outline(OUTLINE, 1)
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
        "cursed_altar.png": make_cursed_altar(),
    }
    for name, canvas in assets.items():
        save_png(out / name, canvas)
        print(f"Generated {name:22s} ({canvas.w}x{canvas.h})")
    make_projectiles(out)
    print("Generated all polished v2.1 top-down dark-fantasy sprites.")


if __name__ == "__main__":
    main()
