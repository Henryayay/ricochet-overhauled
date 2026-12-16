"""
Shared high-craft Python Pillow pixel-art toolkit for Ricochet Zero.
Produces crisp, hue-shifted, hand-inked pixel art with Bayer dithering,
directional 3/4 top-left lighting, selective dark outlines, and zero blurry AA.
"""
from __future__ import annotations

import math
from typing import Callable, Iterable, Sequence, Tuple
import numpy as np
from PIL import Image, ImageDraw

RGBA = Tuple[int, int, int, int]

# Warm charcoal-ink outline matching raw_masters & Soul Knight
INK_DARK: RGBA = (16, 12, 22, 255)
INK_WARM: RGBA = (32, 24, 34, 255)
INK_SOFT: RGBA = (46, 38, 48, 255)

BAYER_2X2 = np.array([[0.0, 0.5], [0.75, 0.25]], dtype=np.float32)
BAYER_4X4 = (
    np.array(
        [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5],
        ],
        dtype=np.float32,
    )
    / 16.0
)


def hex_rgba(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def lerp_col(c0: RGBA, c1: RGBA, t: float) -> RGBA:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
        int(round(c0[3] + (c1[3] - c0[3]) * t)),
    )


def make_ramp(
    shadow: str, dark: str, mid: str, light: str, hi: str
) -> Tuple[RGBA, RGBA, RGBA, RGBA, RGBA]:
    return (
        hex_rgba(shadow),
        hex_rgba(dark),
        hex_rgba(mid),
        hex_rgba(light),
        hex_rgba(hi),
    )


def pick_ramp(ramp: Sequence[RGBA], v: float, x: int, y: int, dither: bool = True) -> RGBA:
    n = len(ramp)
    if n == 1:
        return ramp[0]
    v = max(0.0, min(1.0, v))
    scaled = v * (n - 1)
    idx = int(math.floor(scaled))
    frac = scaled - idx
    if dither and idx < n - 1:
        thresh = float(BAYER_2X2[y & 1, x & 1])
        if frac > thresh * 0.85 + 0.08:
            idx += 1
    return ramp[min(idx, n - 1)]


class PixelCanvas:
    """Crisp RGBA pixel-art canvas backed by Pillow Image + numpy."""

    def __init__(self, w: int, h: int, bg: RGBA = (0, 0, 0, 0)) -> None:
        self.w = w
        self.h = h
        self.img = Image.new("RGBA", (w, h), bg)
        self.draw = ImageDraw.Draw(self.img)

    def copy(self) -> "PixelCanvas":
        c = PixelCanvas(self.w, self.h)
        c.img = self.img.copy()
        c.draw = ImageDraw.Draw(c.img)
        return c

    def px(self, x: int, y: int, col: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            if col[3] >= 255:
                self.img.putpixel((x, y), col)
            elif col[3] > 0:
                dst = self.img.getpixel((x, y))
                a = col[3] / 255.0
                da = dst[3] / 255.0
                out_a = a + da * (1.0 - a)
                if out_a > 1e-6:
                    r = int((col[0] * a + dst[0] * da * (1.0 - a)) / out_a)
                    g = int((col[1] * a + dst[1] * da * (1.0 - a)) / out_a)
                    b = int((col[2] * a + dst[2] * da * (1.0 - a)) / out_a)
                    self.img.putpixel((x, y), (r, g, b, int(out_a * 255)))

    def get_px(self, x: int, y: int) -> RGBA:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.img.getpixel((x, y))
        return (0, 0, 0, 0)

    def rect(self, x0: int, y0: int, x1: int, y1: int, col: RGBA, outline: RGBA | None = None) -> None:
        if x1 < x0 or y1 < y0:
            return
        self.draw.rectangle([x0, y0, x1, y1], fill=col, outline=outline)

    def box(self, x: int, y: int, w: int, h: int, col: RGBA, outline: RGBA | None = None) -> None:
        if w <= 0 or h <= 0:
            return
        self.rect(x, y, x + w - 1, y + h - 1, col, outline)

    def line(self, x0: int, y0: int, x1: int, y1: int, col: RGBA, width: int = 1) -> None:
        self.draw.line([(x0, y0), (x1, y1)], fill=col, width=width)

    def poly(self, pts: Sequence[Tuple[float, float]], col: RGBA, outline: RGBA | None = None) -> None:
        ipts = [(int(round(x)), int(round(y))) for x, y in pts]
        self.draw.polygon(ipts, fill=col, outline=outline)

    def ellip(self, cx: float, cy: float, rx: float, ry: float, col: RGBA, outline: RGBA | None = None) -> None:
        self.draw.ellipse(
            [int(round(cx - rx)), int(round(cy - ry)), int(round(cx + rx)), int(round(cy + ry))],
            fill=col,
            outline=outline,
        )

    def shaded_ellip(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp: Sequence[RGBA],
        light: Tuple[float, float] = (-0.55, -0.68),
        dither: bool = True,
        outline: RGBA | None = None,
        spec: bool = False,
    ) -> None:
        x0 = max(0, int(math.floor(cx - rx - 1)))
        x1 = min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y0 = max(0, int(math.floor(cy - ry - 1)))
        y1 = min(self.h - 1, int(math.ceil(cy + ry + 1)))
        lx, ly = light
        ln = math.hypot(lx, ly) or 1.0
        lx, ly = lx / ln, ly / ln
        inv_rx = 1.0 / max(rx, 0.5)
        inv_ry = 1.0 / max(ry, 0.5)

        for y in range(y0, y1 + 1):
            ny = (y + 0.5 - cy) * inv_ry
            ny2 = ny * ny
            if ny2 > 1.05:
                continue
            for x in range(x0, x1 + 1):
                nx = (x + 0.5 - cx) * inv_rx
                d2 = nx * nx + ny2
                if d2 <= 1.0:
                    nz = math.sqrt(max(0.0, 1.0 - d2))
                    ndotl = nx * lx * 0.65 + ny * ly * 0.65 + nz * 0.55
                    v = 0.5 + 0.52 * ndotl
                    if spec and v > 0.94:
                        col = ramp[-1]
                    else:
                        col = pick_ramp(ramp, v, x, y, dither=dither)
                    self.px(x, y, col)

        if outline is not None:
            # Draw subtle rim along outer ellipse pixels
            self.draw.ellipse(
                [int(round(cx - rx)), int(round(cy - ry)), int(round(cx + rx)), int(round(cy + ry))],
                outline=outline,
            )

    def shaded_rect(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        ramp: Sequence[RGBA],
        vertical: bool = True,
        dither: bool = True,
        outline: RGBA | None = None,
    ) -> None:
        if x1 < x0 or y1 < y0:
            return
        w = max(1, x1 - x0)
        h = max(1, y1 - y0)
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                if vertical:
                    t = 1.0 - (y - y0) / h
                    t -= 0.14 * ((x - x0) / w - 0.35)
                else:
                    t = 1.0 - (x - x0) / w
                    t -= 0.14 * ((y - y0) / h - 0.35)
                self.px(x, y, pick_ramp(ramp, t, x, y, dither=dither))
        if outline is not None:
            self.draw.rectangle([x0, y0, x1, y1], outline=outline)

    def shaded_poly(
        self,
        pts: Sequence[Tuple[float, float]],
        ramp: Sequence[RGBA],
        light: Tuple[float, float] = (-0.5, -0.8),
        dither: bool = True,
        outline: RGBA | None = None,
        tex_fn: Callable[[int, int, float], float] | None = None,
    ) -> None:
        if len(pts) < 3:
            return
        mask = Image.new("L", (self.w, self.h), 0)
        md = ImageDraw.Draw(mask)
        ipts = [(int(round(x)), int(round(y))) for x, y in pts]
        md.polygon(ipts, fill=255)
        xs = [p[0] for p in ipts]
        ys = [p[1] for p in ipts]
        x0, x1 = max(0, min(xs)), min(self.w - 1, max(xs))
        y0, y1 = max(0, min(ys)), min(self.h - 1, max(ys))
        cx = (x0 + x1) * 0.5
        cy = (y0 + y1) * 0.5
        rx = max(1.0, (x1 - x0) * 0.5)
        ry = max(1.0, (y1 - y0) * 0.5)
        lx, ly = light
        ln = math.hypot(lx, ly) or 1.0
        lx, ly = lx / ln, ly / ln
        m_arr = np.array(mask)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if m_arr[y, x] > 127:
                    nx = (x - cx) / rx
                    ny = (y - cy) / ry
                    v = 0.54 + 0.38 * (nx * lx + ny * ly)
                    if tex_fn is not None:
                        v = tex_fn(x, y, v)
                    self.px(x, y, pick_ramp(ramp, v, x, y, dither=dither))
        if outline is not None:
            self.draw.polygon(ipts, outline=outline)

    def paste_alpha(self, other: "PixelCanvas", dx: int = 0, dy: int = 0) -> None:
        self.img.alpha_composite(other.img, (dx, dy))

    def outline(self, col: RGBA = INK_DARK, diag: bool = False) -> None:
        """Crisp 1px silhouette ink outline around all opaque pixels."""
        arr = np.array(self.img)
        alpha = arr[:, :, 3] > 20
        padded = np.pad(alpha, 1, mode="constant", constant_values=False)
        nbr = (
            padded[:-2, 1:-1]
            | padded[2:, 1:-1]
            | padded[1:-1, :-2]
            | padded[1:-1, 2:]
        )
        if diag:
            nbr |= (
                padded[:-2, :-2]
                | padded[:-2, 2:]
                | padded[2:, :-2]
                | padded[2:, 2:]
            )
        border = nbr & (~alpha)
        arr[border] = col
        self.img = Image.fromarray(arr, "RGBA")
        self.draw = ImageDraw.Draw(self.img)

    def add_contact_shadow(self, cx: float, cy: float, rx: float, ry: float, alpha: int = 110) -> None:
        """Draw crisp pixel elliptical shadow BEHIND existing sprite pixels."""
        sh = PixelCanvas(self.w, self.h)
        sh.ellip(cx, cy, rx, ry, (10, 8, 18, alpha))
        sh.img.alpha_composite(self.img)
        self.img = sh.img
        self.draw = ImageDraw.Draw(self.img)

    def add_glow(self, cx: float, cy: float, radius: float, col: RGBA, strength: float = 0.45) -> None:
        """Soft radial pixel glow composited additively/alpha-blended."""
        arr = np.array(self.img, dtype=np.float32)
        x0 = max(0, int(cx - radius))
        x1 = min(self.w - 1, int(cx + radius))
        y0 = max(0, int(cy - radius))
        y1 = min(self.h - 1, int(cy + radius))
        if x1 < x0 or y1 < y0:
            return
        yy, xx = np.mgrid[y0 : y1 + 1, x0 : x1 + 1]
        dist = np.hypot(xx - cx, yy - cy) / max(radius, 0.5)
        fall = np.clip(1.0 - dist, 0.0, 1.0) ** 1.8 * strength
        sub = arr[y0 : y1 + 1, x0 : x1 + 1]
        for ch in range(3):
            sub[:, :, ch] = np.clip(sub[:, :, ch] + col[ch] * fall, 0, 255)
        sub[:, :, 3] = np.clip(sub[:, :, 3] + 255.0 * fall * 0.55, 0, 255)
        arr[y0 : y1 + 1, x0 : x1 + 1] = sub
        self.img = Image.fromarray(arr.astype(np.uint8), "RGBA")
        self.draw = ImageDraw.Draw(self.img)

    def scale_nearest(self, factor: int) -> Image.Image:
        return self.img.resize((self.w * factor, self.h * factor), Image.Resampling.NEAREST)

    def flip_h(self) -> "PixelCanvas":
        c = PixelCanvas(self.w, self.h)
        c.img = self.img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        c.draw = ImageDraw.Draw(c.img)
        return c


def make_contact_sheet(
    images: Sequence[Tuple[str, Image.Image]],
    cols: int = 4,
    pad: int = 12,
    scale: int = 2,
    bg: RGBA = (28, 26, 36, 255),
) -> Image.Image:
    """Pack labeled sprites into a clean visual verification sheet."""
    if not images:
        return Image.new("RGBA", (64, 64), bg)
    cw = max(im.width * scale for _, im in images)
    ch = max(im.height * scale for _, im in images) + 16
    rows = (len(images) + cols - 1) // cols
    out = Image.new("RGBA", (cols * (cw + pad) + pad, rows * (ch + pad) + pad), bg)
    d = ImageDraw.Draw(out)
    for i, (label, im) in enumerate(images):
        r, c = divmod(i, cols)
        x = pad + c * (cw + pad)
        y = pad + r * (ch + pad)
        d.rectangle([x - 1, y - 1, x + cw, y + ch - 14], fill=(42, 38, 54, 255), outline=(74, 68, 92, 255))
        up = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
        ox = x + (cw - up.width) // 2
        oy = y + (ch - 16 - up.height) // 2
        out.alpha_composite(up, (ox, oy))
        d.text((x + 2, y + ch - 13), label[:22], fill=(235, 228, 210, 255))
    return out
