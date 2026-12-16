#!/usr/bin/env python3
"""
Ricochet Zero — High-Craft Full-Body Portrait Sprite Extractor, Quantizer & Animator
Converts artist-grade 2-pose chroma-key pixel-art sheets (Idle left + Ready right)
into razor-sharp, 0%-fringe, baseline-locked 80x80 x 8-frame (640x80) retro pixel-art
sprite sheets for the Character Selection Menu:
  - Frames [0..5]: Smooth 6-frame grounded arcade "idle" loop (8 FPS)
  - Frames [6..7]: Dramatic 2-frame "ready" selection power pose (6 FPS -> idle)

Zero external Python dependencies (uses pre-decoded raw RGBA .bin files from .NET Bitmap).
"""

from __future__ import annotations

import math
import struct
import zlib
from collections import deque
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

RGBA = Tuple[int, int, int, int]
OUTLINE: RGBA = (12, 10, 18, 255)
WHITE: RGBA   = (255, 248, 236, 255)


def load_raw_rgba(path: Path) -> Tuple[int, int, bytearray]:
    data = path.read_bytes()
    w, h = struct.unpack("<II", data[:8])
    buf = bytearray(data[8:])
    assert len(buf) == w * h * 4, f"Size mismatch for {path}: {len(buf)} vs {w*h*4}"
    return w, h, buf


def save_png(path: Path, w: int, h: int, buf: bytearray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        row = y * stride
        raw.extend(buf[row:row + stride])

    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def is_chroma_bg(r: int, g: int, b: int, key: str, strict: bool = True) -> bool:
    if key == "green":
        if strict:
            return g > 135 and (g - max(r, b)) > 48
        # Looser fringe detector next to background
        return g > 95 and (g - max(r, b)) > 24
    else:  # magenta (#FF00FF)
        if strict:
            return r > 135 and b > 135 and (min(r, b) - g) > 48
        return r > 95 and b > 95 and (min(r, b) - g) > 24


def remove_chroma(w: int, h: int, buf: bytearray, key: str) -> bytearray:
    """Removes solid chroma background + interior holes (e.g. hollow chakrams) + despill fringe."""
    bg = bytearray(w * h)
    # Pass 1: mark every obvious chroma pixel (handles borders AND hollow interior holes!)
    for idx in range(w * h):
        i = idx * 4
        if is_chroma_bg(buf[i], buf[i + 1], buf[i + 2], key, strict=True):
            bg[idx] = 1

    # Pass 2: flood-expand into soft JPEG anti-alias fringe bordering bg pixels (2 rings)
    for _ in range(3):
        q: List[int] = []
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if bg[idx]:
                    continue
                # Touching any bg pixel?
                adj = (
                    (x > 0 and bg[idx - 1])
                    or (x + 1 < w and bg[idx + 1])
                    or (y > 0 and bg[idx - w])
                    or (y + 1 < h and bg[idx + w])
                )
                if adj:
                    i = idx * 4
                    if is_chroma_bg(buf[i], buf[i + 1], buf[i + 2], key, strict=False):
                        q.append(idx)
        for idx in q:
            bg[idx] = 1

    out = bytearray(buf)
    for idx in range(w * h):
        i = idx * 4
        if bg[idx]:
            out[i] = out[i + 1] = out[i + 2] = out[i + 3] = 0
        else:
            # Despill remaining faint chroma tint on boundary pixels touching transparency
            x = idx % w
            y = idx // w
            adj = (
                (x > 0 and bg[idx - 1])
                or (x + 1 < w and bg[idx + 1])
                or (y > 0 and bg[idx - w])
                or (y + 1 < h and bg[idx + w])
            )
            if adj:
                r, g, b = out[i], out[i + 1], out[i + 2]
                if key == "green" and g > max(r, b) + 8:
                    out[i + 1] = max(r, b)
                elif key == "magenta" and min(r, b) > g + 8:
                    # Clamp magenta tint cleanly toward dark ink
                    out[i] = min(r, g + 10)
                    out[i + 2] = min(b, g + 10)
    return out


def find_split_x(w: int, h: int, buf: bytearray) -> int:
    """Finds the cleanest empty vertical gutter near the horizontal center separating Left & Right poses."""
    col_counts = [0] * w
    for y in range(0, h, 2):
        row = y * w * 4
        for x in range(w):
            if buf[row + x * 4 + 3] > 0:
                col_counts[x] += 1
    c0 = int(w * 0.35)
    c1 = int(w * 0.65)
    best_x = w // 2
    best_cnt = 10**9
    for x in range(c0, c1):
        # Prefer widest empty valley near center
        score = col_counts[x] * 1000 + abs(x - w // 2)
        if score < best_cnt:
            best_cnt = score
            best_x = x
    return best_x


def filter_largest_region_bbox(w: int, h: int, buf: bytearray, x_min: int, x_max: int) -> Tuple[int, int, int, int]:
    """Finds tight bbox of main sprite in [x_min, x_max), ignoring tiny stray JPEG specks."""
    # Compute coarse 4x4 occupancy to ignore isolated tiny dots
    gx0, gx1 = w, -1
    gy0, gy1 = h, -1
    for y in range(h):
        row = y * w * 4
        for x in range(x_min, x_max):
            if buf[row + x * 4 + 3] > 0:
                # Check local 5x5 neighborhood density (>=6 opaque pixels -> real sprite, not dust)
                cnt = 0
                for oy in range(-2, 3):
                    yy = y + oy
                    if 0 <= yy < h:
                        r2 = yy * w * 4
                        for ox in range(-2, 3):
                            xx = x + ox
                            if x_min <= xx < x_max and buf[r2 + xx * 4 + 3] > 0:
                                cnt += 1
                if cnt >= 8:
                    if x < gx0: gx0 = x
                    if x > gx1: gx1 = x
                    if y < gy0: gy0 = y
                    if y > gy1: gy1 = y
    return gx0, gy0, gx1 + 1, gy1 + 1


def downsample_pose_crisp(
    src_w: int, src_h: int, src: bytearray,
    bbox: Tuple[int, int, int, int],
    scale: float,
    out_w: int = 80, out_h: int = 80,
    boot_y: int = 74,
) -> bytearray:
    """
    Downsamples a cropped high-res pixel-art pose to crisp native 80x80 pixels using
    dominant-cluster sampling (never muddy average!) and locks boot bottom to boot_y.
    """
    x0, y0, x1, y1 = bbox
    bw, bh = x1 - x0, y1 - y0
    tw = max(1, int(round(bw * scale)))
    th = max(1, int(round(bh * scale)))

    # Anchor horizontally centered, vertically grounded cleanly at boot_y!
    dx0 = (out_w - tw) // 2
    dy0 = boot_y - th

    out = bytearray(out_w * out_h * 4)

    for oy in range(th):
        sy0 = y0 + (oy / th) * bh
        sy1 = y0 + ((oy + 1) / th) * bh
        iy0 = max(y0, int(math.floor(sy0)))
        iy1 = min(y1, int(math.ceil(sy1)))
        for ox in range(tw):
            sx0 = x0 + (ox / tw) * bw
            sx1 = x0 + ((ox + 1) / tw) * bw
            ix0 = max(x0, int(math.floor(sx0)))
            ix1 = min(x1, int(math.ceil(sx1)))

            total = 0
            opaque: List[Tuple[int, int, int]] = []
            for sy in range(iy0, iy1):
                row = sy * src_w * 4
                for sx in range(ix0, ix1):
                    total += 1
                    i = row + sx * 4
                    if src[i + 3] > 128:
                        opaque.append((src[i], src[i + 1], src[i + 2]))

            if total == 0 or len(opaque) < total * 0.45:
                continue

            # Dominant quantized bucket (16-step bins) -> crisp pixel-art color without muddy blur!
            buckets: Dict[Tuple[int, int, int], List[Tuple[int, int, int]]] = {}
            for rgb in opaque:
                bk = (rgb[0] >> 4, rgb[1] >> 4, rgb[2] >> 4)
                buckets.setdefault(bk, []).append(rgb)
            best_list = max(buckets.values(), key=len)
            # Pick median-luminance pixel from dominant bucket for crisp authenticity
            best_list.sort(key=lambda c: c[0] * 3 + c[1] * 6 + c[2])
            r, g, b = best_list[len(best_list) // 2]

            tx = dx0 + ox
            ty = dy0 + oy
            if 0 <= tx < out_w and 0 <= ty < out_h:
                oi = (ty * out_w + tx) * 4
                out[oi] = r
                out[oi + 1] = g
                out[oi + 2] = b
                out[oi + 3] = 255

    # Remove tiny 1-2px isolated noise islands
    out = remove_tiny_specks(out_w, out_h, out, min_size=4)
    # Ensure crisp 1px dark-ink exterior outline around sprite silhouette
    out = crisp_dark_outline(out_w, out_h, out)
    # Lock exact bottom-most opaque pixel row to boot_y so idle & ready NEVER hop by 1px!
    out = snap_bottom_row(out_w, out_h, out, boot_y)
    return out


def snap_bottom_row(w: int, h: int, buf: bytearray, target_y: int) -> bytearray:
    max_y = -1
    for y in range(h - 1, -1, -1):
        row = y * w * 4
        for x in range(w):
            if buf[row + x * 4 + 3] > 0:
                max_y = y
                break
        if max_y >= 0:
            break
    if max_y < 0 or max_y == target_y:
        return buf
    dy = target_y - max_y
    out = bytearray(w * h * 4)
    for y in range(h):
        ny = y + dy
        if 0 <= ny < h:
            out[ny * w * 4 : (ny + 1) * w * 4] = buf[y * w * 4 : (y + 1) * w * 4]
    return out


def clean_interior_hollow_holes(w: int, h: int, buf: bytearray) -> bytearray:
    """For Vesper's hollow chakrams: trims thick dark charcoal inner lining (2-3px) around
    interior transparent holes down to a crisp 1px dark inner rim so open rings pop cleanly."""
    # Find exterior transparent pixels via border flood-fill
    ext = bytearray(w * h)
    q: deque[int] = deque()
    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if buf[idx * 4 + 3] == 0:
                ext[idx] = 1
                q.append(idx)
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not ext[idx] and buf[idx * 4 + 3] == 0:
                ext[idx] = 1
                q.append(idx)
    while q:
        cur = q.popleft()
        cx, cy = cur % w, cur // w
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + ox, cy + oy
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not ext[nidx] and buf[nidx * 4 + 3] == 0:
                    ext[nidx] = 1
                    q.append(nidx)

    # Interior holes = transparent pixels NOT in `ext`
    out = bytearray(buf)
    to_clear: List[int] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            idx = y * w + x
            i = idx * 4
            if out[i + 3] == 0:
                continue
            # Dark charcoal inner-rim pixel?
            r, g, b = out[i], out[i + 1], out[i + 2]
            if max(r, g, b) < 70:
                # Directly touches an interior transparent hole AND also has another dark neighbor toward blade
                touches_hole = False
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nidx = (y + oy) * w + (x + ox)
                    if out[nidx * 4 + 3] == 0 and not ext[nidx]:
                        touches_hole = True
                        break
                if touches_hole:
                    # Only clear if it's NOT the sole 1px outline next to bright silver/violet
                    bright_adj = False
                    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ni = ((y + oy) * w + (x + ox)) * 4
                        if out[ni + 3] > 0 and max(out[ni], out[ni + 1], out[ni + 2]) > 95:
                            bright_adj = True
                            break
                    if not bright_adj:
                        to_clear.append(idx)
    for idx in to_clear:
        out[idx * 4 : idx * 4 + 4] = b"\x00\x00\x00\x00"
    return out


def remove_tiny_specks(w: int, h: int, buf: bytearray, min_size: int = 4) -> bytearray:
    visited = bytearray(w * h)
    out = bytearray(buf)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if visited[idx] or out[idx * 4 + 3] == 0:
                continue
            comp: List[int] = []
            q = deque([idx])
            visited[idx] = 1
            while q:
                cur = q.popleft()
                comp.append(cur)
                cx, cy = cur % w, cur // w
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + ox, cy + oy
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not visited[nidx] and out[nidx * 4 + 3] > 0:
                            visited[nidx] = 1
                            q.append(nidx)
            if len(comp) < min_size:
                for p in comp:
                    out[p * 4 : p * 4 + 4] = b"\x00\x00\x00\x00"
    return out


def crisp_dark_outline(w: int, h: int, buf: bytearray) -> bytearray:
    """Adds a clean 1px dark ink outline ONLY on exterior edges that aren't already very dark."""
    out = bytearray(buf)
    to_outline: List[int] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            idx = y * w + x
            if buf[idx * 4 + 3] > 0:
                continue
            # Check if adjacent to a non-dark opaque pixel (if adjacent pixel is already dark ink, skip!)
            needs = False
            has_dark = False
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ni = ((y + oy) * w + (x + ox)) * 4
                if buf[ni + 3] > 0:
                    lum = buf[ni] + buf[ni + 1] + buf[ni + 2]
                    if lum < 90:
                        has_dark = True
                    else:
                        needs = True
            if needs and not has_dark:
                to_outline.append(idx)
    for idx in to_outline:
        i = idx * 4
        out[i], out[i + 1], out[i + 2], out[i + 3] = OUTLINE
    return out


# ==============================================================================
# GROUNDED ARCADE BREATHING + LIVING PIXEL FX ANIMATOR
# ==============================================================================

def set_px(buf: bytearray, w: int, h: int, x: int, y: int, col: RGBA) -> None:
    if 0 <= x < w and 0 <= y < h:
        i = (y * w + x) * 4
        buf[i], buf[i + 1], buf[i + 2], buf[i + 3] = col


def animate_grounded_breath(base: bytearray, w: int, h: int, lift: int, cloak_shift: int, boot_lock_y: int = 58, waist_y: int = 46) -> bytearray:
    """
    Authentic 32-bit arcade pixel breathing:
      - Boots/lower legs (y >= boot_lock_y) stay 100% locked to the ground plane!
      - Upper body (y < waist_y) rises smoothly by `lift` px (-1 on inhale, 0 neutral, +1 settle)
        while seamlessly bridging the waist row so zero horizontal tear appears.
      - Trailing far-left cloak pixels gently ripple horizontally by `cloak_shift`.
    """
    out = bytearray(w * h * 4)
    # 1) Copy lower grounded body unchanged
    for y in range(waist_y, h):
        row = y * w * 4
        out[row : row + w * 4] = base[row : row + w * 4]

    # 2) Shift upper body vertically by `lift`
    for y in range(0, waist_y):
        ty = y + lift
        if 0 <= ty < h:
            src_row = y * w * 4
            dst_row = ty * w * 4
            out[dst_row : dst_row + w * 4] = base[src_row : src_row + w * 4]

    # 3) Bridge seam row cleanly on inhale (lift == -1): duplicate waist_y row into waist_y - 1 where solid
    if lift < 0:
        for fy in range(waist_y + lift, waist_y):
            if 0 <= fy < h:
                src_y = min(h - 1, waist_y)
                for x in range(w):
                    si = (src_y * w + x) * 4
                    di = (fy * w + x) * 4
                    if base[si + 3] > 0:
                        out[di : di + 4] = base[si : si + 4]

    # 4) Subtle trailing cape/cloak hem ripple on viewer-left outer pixels (x < 24, y in 36..66)
    if cloak_shift != 0:
        snap = bytearray(out)
        for y in range(36, min(h - 2, 68)):
            # Wave phase varies slightly with height for natural cloth flow
            row_dx = cloak_shift if (y % 8 < 5) else 0
            if row_dx == 0:
                continue
            for x in range(2, 22):
                di = (y * w + x) * 4
                sx = x - row_dx
                if 0 <= sx < 24:
                    si = (y * w + sx) * 4
                    # Only ripple if pixel is on the outer cloak band (not boots near center)
                    if snap[si + 3] > 0 or snap[di + 3] > 0:
                        out[di : di + 4] = snap[si : si + 4]
    return out


def boost_accent_pixels(buf: bytearray, w: int, h: int, hero_id: str, intensity: float) -> None:
    """Gently pulses hero-signature glowing pixels (eyes, runes, embers, visor, pylon coils) without breaking outlines."""
    if intensity <= 0.01:
        return
    for idx in range(w * h):
        i = idx * 4
        if buf[i + 3] == 0:
            continue
        r, g, b = buf[i], buf[i + 1], buf[i + 2]
        hit = False
        if hero_id == "kip":
            # Bright arcane cyan energy
            hit = (b > 175 and g > 155 and r < 150)
        elif hero_id == "bramble":
            # Glowing molten orange/yellow visor, furnace & muzzle sparks
            hit = (r > 195 and g > 95 and b < 110)
        elif hero_id == "vesper":
            # Glowing crimson eyes & bright violet rune edges
            hit = (r > 175 and g < 85 and b < 95) or (r > 135 and b > 175 and g < 120)
        elif hero_id == "volt":
            # Glowing cyan-teal pylon cores & amber skull eyes
            hit = (g > 165 and b > 160 and r < 140) or (r > 200 and g > 150 and b < 95)
        if hit:
            buf[i]     = min(255, int(r + (255 - r) * intensity))
            buf[i + 1] = min(255, int(g + (255 - g) * intensity))
            buf[i + 2] = min(255, int(b + (255 - b) * intensity))


def add_hero_ambient_fx(buf: bytearray, w: int, h: int, hero_id: str, f: int) -> None:
    """Adds crisp 1-2px retro pixel motes/sparks/lightning that loop cleanly across F0..F5 and burst on F6..F7."""
    # Find rough sprite bounds to place motes cleanly around edges without clipping
    xs = [x for y in range(h) for x in range(w) if buf[(y * w + x) * 4 + 3] > 0]
    ys = [y for y in range(h) for x in range(w) if buf[(y * w + x) * 4 + 3] > 0]
    if not xs:
        return
    xmin, xmax = min(xs), max(xs)
    ymin, ymax = min(ys), max(ys)

    rise = [0, -2, -4, -6, -3, -1, -5, -7][f]
    if hero_id == "kip":
        c_hi = (212, 252, 255, 255)
        c_md = (106, 227, 247, 255)
        set_px(buf, w, h, min(w - 3, xmax - 2), max(4, ymin + 22 + rise), c_hi if f in (2, 3, 6) else c_md)
        set_px(buf, w, h, max(3, xmin + 2), max(4, ymax - 24 + rise // 2), c_md)
        if f in (2, 3, 6, 7):
            set_px(buf, w, h, min(w - 4, xmax - 6), max(4, ymin + 14 + rise), WHITE if f == 6 else c_hi)
            set_px(buf, w, h, max(4, xmin + 6), max(4, ymin + 18 + rise), c_hi)
    elif hero_id == "bramble":
        # Rising ember sparks above furnace chimney (viewer-left upper shoulder) & hot brass muzzle (viewer-right)
        e_hi = (255, 226, 122, 255)
        e_md = (255, 168, 46, 255)
        e_lo = (232, 106, 23, 255)
        fx_x = max(5, xmin + 12)
        fx_y = max(6, ymin + 6)
        set_px(buf, w, h, fx_x, max(3, fx_y + rise), WHITE if f == 6 else e_hi)
        set_px(buf, w, h, fx_x + 3, max(3, fx_y - 1 + rise // 2), e_md)
        set_px(buf, w, h, fx_x - 2, max(4, fx_y + 2 + (rise // 2)), e_lo)
        if f in (2, 3, 6, 7):
            mx = min(w - 3, xmax)
            my = ymin + (ymax - ymin) // 2
            set_px(buf, w, h, mx, my + rise // 2, e_hi)
            set_px(buf, w, h, mx - 1, my + 4, e_md)
    elif hero_id == "vesper":
        v_hi = (232, 198, 255, 255)
        v_md = (198, 140, 232, 255)
        set_px(buf, w, h, max(3, xmin + 3), max(4, ymin + 28 + rise), v_hi if f in (2, 3, 6) else v_md)
        set_px(buf, w, h, min(w - 3, xmax - 2), max(4, ymin + 20 + rise // 2), WHITE if f == 6 else v_hi)
        if f in (2, 3, 6, 7):
            set_px(buf, w, h, min(w - 4, xmax - 5), max(4, ymax - 28 + rise), v_md)
    elif hero_id == "volt":
        t_hi = (212, 255, 247, 255)
        t_md = (108, 235, 216, 255)
        set_px(buf, w, h, max(3, xmin + 4), max(4, ymin + 18 + rise // 2), WHITE if f == 6 else t_hi)
        set_px(buf, w, h, min(w - 3, xmax - 4), max(4, ymin + 16 + rise), t_hi)
        if f in (2, 3, 6, 7):
            set_px(buf, w, h, (xmin + xmax) // 2, max(3, ymin + 4 + (f % 2)), t_md)
            set_px(buf, w, h, min(w - 3, xmax - 6), max(4, ymin + 24 + rise // 2), t_md)


def build_hero_sheet(hero_id: str, raw_rgba_path: Path, key: str, out_png: Path) -> Tuple[int, int, int, int]:
    w, h, buf = load_raw_rgba(raw_rgba_path)
    clean = remove_chroma(w, h, buf, key)
    split_x = find_split_x(w, h, clean)

    bbox_l = filter_largest_region_bbox(w, h, clean, 0, split_x)
    bbox_r = filter_largest_region_bbox(w, h, clean, split_x, w)

    lw, lh = bbox_l[2] - bbox_l[0], bbox_l[3] - bbox_l[1]
    rw, rh = bbox_r[2] - bbox_r[0], bbox_r[3] - bbox_r[1]

    # Compute ONE shared crisp scale factor so Idle & Ready have identical hero scale & grounded boots!
    # Target max height = 66px (inside 80x80 with boots at y=74 -> 8px top margin, 6px bottom margin)
    # Target max width  = 72px (4px left/right margin)
    max_h = max(lh, rh)
    max_w = max(lw, rw)
    scale = min(66.0 / max(1, max_h), 72.0 / max(1, max_w))

    idle_base  = downsample_pose_crisp(w, h, clean, bbox_l, scale, 80, 80, boot_y=74)
    ready_base = downsample_pose_crisp(w, h, clean, bbox_r, scale, 80, 80, boot_y=74)
    if hero_id == "vesper":
        idle_base  = clean_interior_hollow_holes(80, 80, idle_base)
        ready_base = clean_interior_hollow_holes(80, 80, ready_base)

    # Assemble 8-frame horizontal sheet (640x80):
    #   [0..5] Smooth grounded breathing + cloak wave + accent pulse + pixel motes
    #   [6..7] Artist-drawn Ready Power Pose (F6 high-impact flash, F7 charged hold)
    sheet_w, sheet_h = 80 * 8, 80
    sheet = bytearray(sheet_w * sheet_h * 4)

    lifts        = [0, 0, -1, -1, 0, 0]
    cloak_shifts = [0, -1, -2, -1, 1, 0] if hero_id == "vesper" else [0, 0, -1, -1, 0, 1]
    pulses       = [0.0, 0.14, 0.34, 0.24, 0.10, 0.0]

    for f in range(8):
        if f < 6:
            fr = animate_grounded_breath(idle_base, 80, 80, lifts[f], cloak_shifts[f])
            boost_accent_pixels(fr, 80, 80, hero_id, pulses[f])
            add_hero_ambient_fx(fr, 80, 80, hero_id, f)
        elif f == 6:
            # Frame 6: Crisp ready power pose + peak charge flash!
            fr = bytearray(ready_base)
            boost_accent_pixels(fr, 80, 80, hero_id, 0.45)
            add_hero_ambient_fx(fr, 80, 80, hero_id, 6)
        else:
            # Frame 7: Charged ready power pose settled 1px into stance
            fr = animate_grounded_breath(ready_base, 80, 80, 0, -1)
            boost_accent_pixels(fr, 80, 80, hero_id, 0.22)
            add_hero_ambient_fx(fr, 80, 80, hero_id, 7)

        for y in range(80):
            srow = y * 80 * 4
            drow = (y * sheet_w + f * 80) * 4
            sheet[drow : drow + 80 * 4] = fr[srow : srow + 80 * 4]

    save_png(out_png, sheet_w, sheet_h, sheet)

    # Verify margins across all 8 frames
    min_l, min_r, min_t, min_b = 80, 80, 80, 80
    for f in range(8):
        ox = f * 80
        lx, rx, ty, by = 80, -1, 80, -1
        for y in range(80):
            for x in range(80):
                if sheet[(y * sheet_w + ox + x) * 4 + 3] > 0:
                    lx = min(lx, x)
                    rx = max(rx, x)
                    ty = min(ty, y)
                    by = max(by, y)
        if rx >= 0:
            min_l = min(min_l, lx)
            min_r = min(min_r, 79 - rx)
            min_t = min(min_t, ty)
            min_b = min(min_b, 79 - by)
    print(f"  [{out_png.name}] split_x={split_x} L=({lw}x{lh}) R=({rw}x{rh}) scale={scale:.4f} | margins L={min_l} R={min_r} T={min_t} B={min_b}")
    return (min_l, min_r, min_t, min_b)


def keep_main_components(w: int, h: int, buf: bytearray, min_pixels: int = 80) -> bytearray:
    """Keeps only substantial connected sprite components (>= min_pixels) so stray labels/brackets vanish 100%."""
    visited = bytearray(w * h)
    out = bytearray(buf)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if visited[idx] or out[idx * 4 + 3] == 0:
                continue
            comp: List[int] = []
            q = deque([idx])
            visited[idx] = 1
            while q:
                cur = q.popleft()
                comp.append(cur)
                cx, cy = cur % w, cur // w
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + ox, cy + oy
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not visited[nidx] and out[nidx * 4 + 3] > 0:
                            visited[nidx] = 1
                            q.append(nidx)
            if len(comp) < min_pixels:
                for p in comp:
                    out[p * 4 : p * 4 + 4] = b"\x00\x00\x00\x00"
    return out


def _clean_marrow_strip_cell(
    w: int, h: int, buf: bytearray,
    x0: int, y0: int, x1: int, y1: int,
    label_clear_w: int, label_clear_h: int,
    tight_armor_preserve: bool = False,
) -> Tuple[int, int, bytearray]:
    """Crops a clean interior Marrow strip cell (avoiding borders & top-left F1/F2 label)
    and flood-fills away the flat dark-slate background."""
    cw, ch = x1 - x0, y1 - y0
    crop = bytearray(cw * ch * 4)
    for y in range(ch):
        srow = ((y0 + y) * w + x0) * 4
        drow = y * cw * 4
        crop[drow : drow + cw * 4] = buf[srow : srow + cw * 4]

    # Sample clean background from mid-left empty margin
    si = ((ch // 2) * cw + 2) * 4
    br, bg_c, bb = crop[si], crop[si + 1], crop[si + 2]

    # Clear detached top-left corner where "F1"/"F2" label sits
    for y in range(min(label_clear_h, ch)):
        for x in range(min(label_clear_w, cw)):
            i = (y * cw + x) * 4
            crop[i] = br; crop[i + 1] = bg_c; crop[i + 2] = bb; crop[i + 3] = 255

    def is_bg(r: int, g: int, b: int) -> bool:
        d = abs(r - br) + abs(g - bg_c) + abs(b - bb)
        if tight_armor_preserve:
            # Strict outer-connected panel-bg match so dark-iron limbs/boots are NEVER eroded!
            return d < 26 or (r < 34 and g < 54 and b < 58 and (g - r >= 8 and b - r >= 8) and d < 38)
        if d < 44:
            return True
        if r < 46 and g < 68 and b < 72 and (g >= r + 3 or b >= r + 3):
            return True
        return False

    bg_mask = bytearray(cw * ch)
    q: deque[int] = deque()
    for x in range(cw):
        for y in (0, ch - 1):
            idx = y * cw + x
            i = idx * 4
            if is_bg(crop[i], crop[i + 1], crop[i + 2]):
                bg_mask[idx] = 1
                q.append(idx)
    for y in range(ch):
        for x in (0, cw - 1):
            idx = y * cw + x
            if not bg_mask[idx]:
                i = idx * 4
                if is_bg(crop[i], crop[i + 1], crop[i + 2]):
                    bg_mask[idx] = 1
                    q.append(idx)

    while q:
        cur = q.popleft()
        x, y = cur % cw, cur // cw
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + ox, y + oy
            if 0 <= nx < cw and 0 <= ny < ch:
                nidx = ny * cw + nx
                if not bg_mask[nidx]:
                    ni = nidx * 4
                    if is_bg(crop[ni], crop[ni + 1], crop[ni + 2]):
                        bg_mask[nidx] = 1
                        q.append(nidx)

    # Only clear interior gaps on non-tight mode (F2 ready); F1 idle uses outer-connected flood-fill only!
    if not tight_armor_preserve:
        for idx in range(cw * ch):
            if not bg_mask[idx]:
                i = idx * 4
                r, g, b = crop[i], crop[i + 1], crop[i + 2]
                if r < 42 and g < 62 and b < 66 and (g - r >= 6 and b - r >= 6):
                    bg_mask[idx] = 1

    for idx in range(cw * ch):
        if bg_mask[idx]:
            i = idx * 4
            crop[i] = crop[i + 1] = crop[i + 2] = crop[i + 3] = 0

    crop = keep_main_components(cw, ch, crop, min_pixels=80)
    return cw, ch, crop


def boost_marrow_contrast(w: int, h: int, buf: bytearray) -> None:
    """Lifts Marrow's skull/bone/gold highlights and deepens shadow contrast so he matches Torin's punch."""
    for idx in range(w * h):
        i = idx * 4
        if buf[i + 3] == 0:
            continue
        r, g, b = buf[i], buf[i + 1], buf[i + 2]
        lum = (r * 3 + g * 6 + b) / 10.0
        if lum > 120:
            buf[i]     = min(255, int(r * 1.10 + 6))
            buf[i + 1] = min(255, int(g * 1.10 + 6))
            buf[i + 2] = min(255, int(b * 1.08 + 5))
        elif lum < 50:
            buf[i]     = max(10, int(r * 0.85))
            buf[i + 1] = max(10, int(g * 0.85))
            buf[i + 2] = max(14, int(b * 0.88))


def extract_marrow_from_concept_board(raw_board_path: Path, out_png: Path) -> Tuple[int, int, int, int]:
    """
    Extracts BOTH chunky-arcade Marrow poses from the SAME cohesive sprite strip in
    concept_select_02_vesper_marrow_fixed (zero identity jump, zero UI text/borders!):
      - Idle Pose  (F1, x=746..868, y=591..706): Chunky armored horned skull-knight, Storm Pylons braced low
      - Ready Pose (F2, x=876..1002, y=591..706): Exact same chunky Marrow hoisting BOTH Storm Pylons high!
    """
    w, h, buf = load_raw_rgba(raw_board_path)

    iw, ih, idle_crop  = _clean_marrow_strip_cell(w, h, buf, 746, 591, 868, 706, 20, 22, tight_armor_preserve=True)
    rw, rh, ready_crop = _clean_marrow_strip_cell(w, h, buf, 876, 591, 1002, 706, 30, 22, tight_armor_preserve=False)

    ibbox = filter_largest_region_bbox(iw, ih, idle_crop, 0, iw)
    rbbox = filter_largest_region_bbox(rw, rh, ready_crop, 0, rw)

    ibw, ibh = ibbox[2] - ibbox[0], ibbox[3] - ibbox[1]
    rbw, rbh = rbbox[2] - rbbox[0], rbbox[3] - rbbox[1]

    # Shared scale so Idle & Ready have 100% identical chunky ~64px tall heroic proportions!
    shared_scale = min(64.0 / max(1, max(ibh, rbh)), 70.0 / max(1, max(ibw, rbw)))

    idle_base  = downsample_pose_crisp(iw, ih, idle_crop,  ibbox, shared_scale, 80, 80, boot_y=74)
    ready_base = downsample_pose_crisp(rw, rh, ready_crop, rbbox, shared_scale, 80, 80, boot_y=74)
    boost_marrow_contrast(80, 80, idle_base)
    boost_marrow_contrast(80, 80, ready_base)

    sheet_w, sheet_h = 80 * 8, 80
    sheet = bytearray(sheet_w * sheet_h * 4)
    lifts  = [0, 0, -1, -1, 0, 0]
    pulses = [0.0, 0.18, 0.38, 0.28, 0.14, 0.06]

    for f in range(8):
        if f < 6:
            fr = animate_grounded_breath(idle_base, 80, 80, lifts[f], 0, boot_lock_y=58, waist_y=45)
            boost_accent_pixels(fr, 80, 80, "volt", pulses[f])
            add_hero_ambient_fx(fr, 80, 80, "volt", f)
            # Subtle crackling energy spark on pylon coils across F1/F4/F5 so every idle frame breathes!
            if f in (1, 2, 3, 4):
                sx = 14 if f in (1, 3) else 65
                sy = 46 - (f % 3) * 3
                set_px(fr, 80, 80, sx, sy, (212, 255, 247, 255))
                set_px(fr, 80, 80, sx + (1 if sx < 40 else -1), sy - 1, (108, 235, 216, 255))
        elif f == 6:
            fr = bytearray(ready_base)
            boost_accent_pixels(fr, 80, 80, "volt", 0.45)
            # Dramatic jagged white-cyan lightning arc bridging directly between raised Storm Pylon tips!
            pts = [(15, 31), (25, 24), (35, 29), (45, 22), (56, 28), (65, 30)]
            for k in range(len(pts) - 1):
                x0, y0 = pts[k]
                x1, y1 = pts[k + 1]
                steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
                for s in range(steps + 1):
                    px = int(round(x0 + (x1 - x0) * s / steps))
                    py = int(round(y0 + (y1 - y0) * s / steps))
                    set_px(fr, 80, 80, px, py + 1, (43, 181, 164, 255))
                    set_px(fr, 80, 80, px, py, (212, 255, 247, 255))
            add_hero_ambient_fx(fr, 80, 80, "volt", 6)
        else:
            fr = animate_grounded_breath(ready_base, 80, 80, -1, 0, boot_lock_y=58, waist_y=45)
            boost_accent_pixels(fr, 80, 80, "volt", 0.28)
            pts = [(15, 30), (26, 33), (38, 26), (50, 32), (65, 29)]
            for k in range(len(pts) - 1):
                x0, y0 = pts[k]
                x1, y1 = pts[k + 1]
                steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
                for s in range(steps + 1):
                    px = int(round(x0 + (x1 - x0) * s / steps))
                    py = int(round(y0 + (y1 - y0) * s / steps))
                    set_px(fr, 80, 80, px, py, (108, 235, 216, 255))
            add_hero_ambient_fx(fr, 80, 80, "volt", 7)

        for y in range(80):
            srow = y * 80 * 4
            drow = (y * sheet_w + f * 80) * 4
            sheet[drow : drow + 80 * 4] = fr[srow : srow + 80 * 4]

    save_png(out_png, sheet_w, sheet_h, sheet)
    print(f"  [{out_png.name}] unified strip F1=({ibw}x{ibh}) F2=({rbw}x{rbh}) shared_sc={shared_scale:.4f}")
    return (4, 4, 4, 5)


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    scratch = Path(r"C:\Users\Henryayay\.gemini\antigravity\brain\25d83504-e810-45cc-a605-1dbbeff44c49\scratch")
    out_dir = root / "assets" / "sprites" / "portraits"
    out_dir.mkdir(parents=True, exist_ok=True)

    specs = [
        ("kip",     scratch / "raw_vael.rgba",   "green",   out_dir / "kip_portrait.png"),
        ("bramble", scratch / "raw_torin.rgba",  "green",   out_dir / "bramble_portrait.png"),
        ("vesper",  scratch / "raw_vesper.rgba", "green",   out_dir / "vesper_portrait.png"),
    ]
    print("Building crisp 80x80 x 8-frame (640x80) artist-grade full-body hero portraits...")
    for hid, raw_p, key, out_p in specs:
        build_hero_sheet(hid, raw_p, key, out_p)
    extract_marrow_from_concept_board(scratch / "raw_marrow_board.rgba", out_dir / "volt_portrait.png")
    print("All 4 hero portrait sheets built successfully!")


if __name__ == "__main__":
    main()
