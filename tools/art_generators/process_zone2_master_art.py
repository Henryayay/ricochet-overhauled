#!/usr/bin/env python3
"""
Ricochet Zero — Zone 2 High-Craft Master Art Slicer & Animator
Processes the 6 master PNGs in art_production_kit/zone2_art_staging/raw_masters/:
  1. z2_arena_raw.png -> arena/bg_sector2_arena.png (720x1280)
  2. z2_enemies_5_raw.png -> 5 animated 6-frame enemy sheets in enemies/
  3. z2_bosses_raw.png -> Xuanwu (basalt_snapper 768x128) & Ao-Run (leviathan_sluice 1152x192 + segment + tail_core)
  4. z2_buildings_a_raw.png & z2_buildings_b_raw.png -> 30 Chinese buildings (64x64) in town_buildings/

Uses exterior border BFS flood-fill alpha extraction so interior whites
(white marble, plaster walls, jade crane feathers, highlights) stay 100% intact!
"""

from __future__ import annotations

import math
import struct
import zlib
from collections import deque
from pathlib import Path
from typing import List, Tuple

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
STAGING = PROJECT_ROOT / "art_production_kit" / "zone2_art_staging"
RAW_DIR = STAGING / "raw_masters"


def read_png_rgba(path: Path) -> np.ndarray:
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", f"Not PNG: {path}"
    pos = 8
    w = h = color_type = 0
    idat = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        ctype = data[pos + 4:pos + 8]
        cdata = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, _, color_type, _, _, _ = struct.unpack(">IIBBBBB", cdata)
        elif ctype == b"IDAT":
            idat.extend(cdata)
        elif ctype == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    bpp = {2: 3, 6: 4}[color_type]
    stride = w * bpp
    recon = bytearray(h * stride)
    si = 0
    for y in range(h):
        ft = raw[si]; si += 1
        rs = y * stride
        for i in range(stride):
            xv = raw[si + i]
            av = recon[rs + i - bpp] if i >= bpp else 0
            bv = recon[rs - stride + i] if y > 0 else 0
            cv = recon[rs - stride + i - bpp] if (y > 0 and i >= bpp) else 0
            if ft == 0:
                val = xv
            elif ft == 1:
                val = (xv + av) & 0xFF
            elif ft == 2:
                val = (xv + bv) & 0xFF
            elif ft == 3:
                val = (xv + ((av + bv) >> 1)) & 0xFF
            else:
                p = av + bv - cv
                pa, pb, pc = abs(p - av), abs(p - bv), abs(p - cv)
                pr = av if (pa <= pb and pa <= pc) else (bv if pb <= pc else cv)
                val = (xv + pr) & 0xFF
            recon[rs + i] = val
        si += stride
    arr = np.frombuffer(bytes(recon), dtype=np.uint8)
    if color_type == 6:
        return arr.reshape((h, w, 4)).copy()
    rgb = arr.reshape((h, w, 3))
    out = np.full((h, w, 4), 255, dtype=np.uint8)
    out[:, :, :3] = rgb
    return out


def write_png_rgba(path: Path, img: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    h, w, _ = img.shape
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(img[y].tobytes())
    comp = zlib.compress(bytes(raw), 6)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", comp) + chunk(b"IEND", b""))


def extract_alpha_floodfill(patch: np.ndarray, white_thresh: int = 230, sat_thresh: int = 34) -> np.ndarray:
    """Removes exterior near-white background via BFS from patch perimeter, preserving interior whites."""
    h, w, _ = patch.shape
    out = patch.copy()
    rgb = out[:, :, :3].astype(np.int16)
    cmin = rgb.min(axis=2)
    cmax = rgb.max(axis=2)
    is_bg_cand = (cmin >= white_thresh) & ((cmax - cmin) <= sat_thresh)

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True; q.append((0, x))
        if is_bg_cand[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True; q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True; q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    out[visited, 3] = 0

    # 1px outer anti-white halo cleanup: soften or strip very bright low-sat pixels touching alpha==0
    alpha = out[:, :, 3] > 0
    edge_nbr = np.zeros((h, w), dtype=bool)
    edge_nbr[1:, :] |= ~alpha[:-1, :]
    edge_nbr[:-1, :] |= ~alpha[1:, :]
    edge_nbr[:, 1:] |= ~alpha[:, :-1]
    edge_nbr[:, :-1] |= ~alpha[:, 1:]
    fringe = alpha & edge_nbr & (cmin >= 188) & ((cmax - cmin) <= 36)
    out[fringe, 3] = 0

    # Remove tiny isolated 1-3px background specks
    a2 = out[:, :, 3] > 0
    nbr_cnt = np.zeros((h, w), dtype=np.int16)
    nbr_cnt[1:, :] += a2[:-1, :]
    nbr_cnt[:-1, :] += a2[1:, :]
    nbr_cnt[:, 1:] += a2[:, :-1]
    nbr_cnt[:, :-1] += a2[:, 1:]
    out[a2 & (nbr_cnt == 0), 3] = 0
    return out


def crop_tight(img: np.ndarray, pad: int = 2) -> np.ndarray:
    ys, xs = np.where(img[:, :, 3] > 20)
    if len(ys) == 0:
        return img
    y0 = max(0, int(ys.min()) - pad)
    y1 = min(img.shape[0], int(ys.max()) + 1 + pad)
    x0 = max(0, int(xs.min()) - pad)
    x1 = min(img.shape[1], int(xs.max()) + 1 + pad)
    return img[y0:y1, x0:x1].copy()


def resize_area_rgba(img: np.ndarray, dst_w: int, dst_h: int) -> np.ndarray:
    """Crisp premultiplied-alpha area/bilinear downscaler using pure numpy."""
    src_h, src_w, _ = img.shape
    if src_w == dst_w and src_h == dst_h:
        return img.copy()
    # Premultiply RGB by alpha
    f = img.astype(np.float32)
    a = f[:, :, 3:4] / 255.0
    pm = np.concatenate([f[:, :, :3] * a, f[:, :, 3:4]], axis=2)

    # Box-bin each target pixel over its source footprint for clean crisp pixel reduction
    out = np.zeros((dst_h, dst_w, 4), dtype=np.uint8)
    y_edges = np.linspace(0, src_h, dst_h + 1)
    x_edges = np.linspace(0, src_w, dst_w + 1)

    for dy in range(dst_h):
        ya = int(math.floor(y_edges[dy]))
        yb = max(ya + 1, int(math.ceil(y_edges[dy + 1])))
        yb = min(src_h, yb)
        row_band = pm[ya:yb]
        for dx in range(dst_w):
            xa = int(math.floor(x_edges[dx]))
            xb = max(xa + 1, int(math.ceil(x_edges[dx + 1])))
            xb = min(src_w, xb)
            blk = row_band[:, xa:xb]
            mean_v = blk.mean(axis=(0, 1))
            oa = mean_v[3]
            if oa >= 96.0:
                af = oa / 255.0
                out[dy, dx, :3] = np.clip(np.round(mean_v[:3] / af), 0, 255).astype(np.uint8)
                out[dy, dx, 3] = 255
    return out


def add_crisp_outline(img: np.ndarray, col: Tuple[int, int, int, int]) -> np.ndarray:
    h, w, _ = img.shape
    out = img.copy()
    a = img[:, :, 3] > 128
    # Only paint outline on interior canvas pixels (leave 1px border safely if needed)
    for y in range(h):
        for x in range(w):
            if not a[y, x]:
                if (x > 0 and a[y, x - 1]) or (x < w - 1 and a[y, x + 1]) or (y > 0 and a[y - 1, x]) or (y < h - 1 and a[y + 1, x]):
                    out[y, x] = col
    return out


def fit_in_box(sprite: np.ndarray, box_w: int, box_h: int, max_w: int, max_h: int,
               align: str = "center", bottom_y: int = 60, outline_col: Tuple[int, int, int, int] = (8, 6, 10, 255)) -> np.ndarray:
    sh, sw, _ = sprite.shape
    scale = min(max_w / max(sw, 1), max_h / max(sh, 1))
    nw = max(4, int(round(sw * scale)))
    nh = max(4, int(round(sh * scale)))
    scaled = resize_area_rgba(sprite, nw, nh)
    out = np.zeros((box_h, box_w, 4), dtype=np.uint8)
    ox = (box_w - nw) // 2
    if align == "bottom":
        oy = max(1, bottom_y - nh)
    else:
        oy = (box_h - nh) // 2
    out[oy:oy + nh, ox:ox + nw] = scaled
    return add_crisp_outline(out, outline_col)


def split_horizontal_objects(img: np.ndarray, expected_count: int, min_width: int = 28) -> List[Tuple[int, int]]:
    """Splits a white-background horizontal row into N object x-spans using vertical whitespace gaps."""
    fg = img[:, :, 3] > 20
    col_has_fg = fg.any(axis=0)
    spans: List[Tuple[int, int]] = []
    in_span = False
    start = 0
    for x, has in enumerate(col_has_fg):
        if has and not in_span:
            start = x; in_span = True
        elif not has and in_span:
            if x - start >= min_width:
                spans.append((start, x))
            in_span = False
    if in_span and len(col_has_fg) - start >= min_width:
        spans.append((start, len(col_has_fg)))
    # Merge tiny gap splits (< 8px gap) if we have more than expected_count
    while len(spans) > expected_count:
        best_i = min(range(len(spans) - 1), key=lambda i: spans[i + 1][0] - spans[i][1])
        spans[best_i] = (spans[best_i][0], spans[best_i + 1][1])
        spans.pop(best_i + 1)
    assert len(spans) == expected_count, f"Expected {expected_count} spans, got {len(spans)}: {spans}"
    return spans


def split_grid_3x5(img: np.ndarray) -> List[List[np.ndarray]]:
    """Extracts 3x5 building sprites cleanly using row bands + column spans + flood-fill alpha."""
    h, w, _ = img.shape
    # Find 3 row bands via horizontal whitespace projection on non-white pixels
    rgb = img[:, :, :3].astype(np.int16)
    is_fg = ~((rgb.min(axis=2) >= 235) & ((rgb.max(axis=2) - rgb.min(axis=2)) <= 22))
    row_fg = is_fg.any(axis=1)
    row_spans: List[Tuple[int, int]] = []
    in_r = False
    rs = 0
    for y, has in enumerate(row_fg):
        if has and not in_r:
            rs = y; in_r = True
        elif not has and in_r:
            if y - rs >= 30:
                row_spans.append((rs, y))
            in_r = False
    if in_r and h - rs >= 30:
        row_spans.append((rs, h))
    while len(row_spans) > 3:
        best_i = min(range(len(row_spans) - 1), key=lambda i: row_spans[i + 1][0] - row_spans[i][1])
        row_spans[best_i] = (row_spans[best_i][0], row_spans[best_i + 1][1])
        row_spans.pop(best_i + 1)
    if len(row_spans) != 3:
        row_spans = [(0, h // 3), (h // 3, (2 * h) // 3), ((2 * h) // 3, h)]

    grid: List[List[np.ndarray]] = []
    for y0, y1 in row_spans:
        band = img[max(0, y0 - 4):min(h, y1 + 4), :].copy()
        band_rgba = extract_alpha_floodfill(band)
        try:
            col_spans = split_horizontal_objects(band_rgba, 5, min_width=24)
        except AssertionError:
            cw = w // 5
            col_spans = [(i * cw, (i + 1) * cw) for i in range(5)]
        row_items: List[np.ndarray] = []
        for x0, x1 in col_spans:
            cell = band[:, max(0, x0 - 4):min(w, x1 + 4)].copy()
            clean = extract_alpha_floodfill(cell)
            row_items.append(crop_tight(clean, pad=1))
        grid.append(row_items)
    return grid


def shift_sprite(frame: np.ndarray, dx: int, dy: int) -> np.ndarray:
    h, w, _ = frame.shape
    out = np.zeros_like(frame)
    sx0, sx1 = max(0, -dx), min(w, w - dx)
    sy0, sy1 = max(0, -dy), min(h, h - dy)
    out[sy0 + dy:sy1 + dy, sx0 + dx:sx1 + dx] = frame[sy0:sy1, sx0:sx1]
    return out


def rotate_sprite_nn(frame: np.ndarray, deg: float) -> np.ndarray:
    h, w, _ = frame.shape
    rad = math.radians(deg)
    ca, sa = math.cos(rad), math.sin(rad)
    cx, cy = (w - 1) * 0.5, (h - 1) * 0.5
    yy, xx = np.mgrid[0:h, 0:w]
    dx = xx - cx
    dy = yy - cy
    sx = np.rint(cx + dx * ca + dy * sa).astype(np.int32)
    sy = np.rint(cy - dx * sa + dy * ca).astype(np.int32)
    valid = (sx >= 0) & (sx < w) & (sy >= 0) & (sy < h)
    out = np.zeros_like(frame)
    out[valid] = frame[sy[valid], sx[valid]]
    return out


def make_6frame_strip(base_frame: np.ndarray, fw: int, fh: int, mode: str) -> np.ndarray:
    """Synthesizes crisp 6-frame horizontal animation strip ([0..3] idle, [4..5] attack)."""
    strip = np.zeros((fh, fw * 6, 4), dtype=np.uint8)
    # Idle [0..3]: subtle bob / breathe / flutter
    idle_offsets = [(0, 0), (0, -1), (0, 0), (0, 1)]
    for i in range(4):
        ox, oy = idle_offsets[i]
        fr = shift_sprite(base_frame, ox, oy)
        if mode == "spin_tortoise" and i % 2 == 1:
            fr = shift_sprite(base_frame, 1, 0)
        strip[:, i * fw:(i + 1) * fw] = fr

    # Attack [4..5]
    for k, f_idx in enumerate((4, 5)):
        if mode == "spin_tortoise":
            fr = rotate_sprite_nn(base_frame, 28.0 if k == 0 else -32.0)
            cx, cy = fw // 2, fh // 2
            for ang_d in range(-50, 51, 8):
                for base_a, col in ((0, (92, 230, 232, 255)), (180, (240, 194, 86, 255))):
                    a = math.radians(ang_d + base_a + (25 if k == 1 else 0))
                    px = int(round(cx + math.cos(a) * (fw * 0.42)))
                    py = int(round(cy + math.sin(a) * (fh * 0.42)))
                    if 1 <= px < fw - 1 and 1 <= py < fh - 1:
                        fr[py - 1:py + 2, px - 1:px + 2] = col
        elif mode == "lunge_x":
            # Noticeable forward lunge (+5px / +7px) + glowing crimson-gold roar flash on +X!
            fr = shift_sprite(base_frame, 5 if k == 0 else 7, -1 if k == 0 else 0)
            cx_o, cy_o = int(fw * 0.84), fh // 2
            r_o = 5 if k == 0 else 7
            yy, xx = np.mgrid[0:fh, 0:fw]
            d = np.hypot(xx - cx_o, yy - cy_o)
            fr[d <= r_o] = (255, 93, 162, 255)
            fr[d <= r_o * 0.5] = (255, 248, 236, 255)
        elif mode == "dragon_maw":
            fr = shift_sprite(base_frame, 4 if k == 0 else 6, 0)
            cx_o, cy_o = int(fw * 0.80), fh // 2
            r_o = 8 if k == 0 else 11
            yy, xx = np.mgrid[0:fh, 0:fw]
            d = np.hypot(xx - cx_o, yy - cy_o)
            fr[d <= r_o] = (235, 36, 116, 255)
            fr[d <= r_o * 0.55] = (255, 248, 236, 255)
        else:
            # Lively telegraph pop + fiery crimson-magenta censer/wing flare
            fr = shift_sprite(base_frame, 2 if k == 0 else -1, -3 if k == 0 else 1)
            cx_o, cy_o = fw // 2, int(fh * 0.36)
            yy, xx = np.mgrid[0:fh, 0:fw]
            d = np.hypot(xx - cx_o, yy - cy_o)
            ring = (d >= fw * 0.36) & (d <= fw * 0.44)
            fr[ring] = (255, 65, 115, 255)
            fr[d <= (4.5 if k == 0 else 6.0)] = (255, 195, 220, 220)
        strip[:, f_idx * fw:(f_idx + 1) * fw] = fr
    return strip


def process_arena() -> None:
    raw = read_png_rgba(RAW_DIR / "z2_arena_raw.png")
    arena = resize_area_rgba(raw, 720, 1280)
    write_png_rgba(STAGING / "arena" / "bg_sector2_arena.png", arena)
    print(f"Processed arena: bg_sector2_arena.png ({arena.shape[1]}x{arena.shape[0]})")


def process_enemies() -> None:
    raw = read_png_rgba(RAW_DIR / "z2_enemies_5_raw.png")
    clean = extract_alpha_floodfill(raw)
    spans = split_horizontal_objects(clean, 5, min_width=40)
    specs = [
        ("jade_crane.png", 48, 48, "pulse"),
        ("censer_toad.png", 56, 56, "pulse"),
        ("stone_shishi.png", 64, 64, "lunge_x"),
        ("temple_bell.png", 56, 56, "pulse"),
        ("armored_koi.png", 48, 48, "pulse"),
    ]
    for (x0, x1), (fname, fw, fh, mode) in zip(spans, specs):
        piece = crop_tight(extract_alpha_floodfill(raw[:, max(0, x0 - 4):min(raw.shape[1], x1 + 4)]), pad=1)
        base = fit_in_box(piece, fw, fh, fw - 6, fh - 6, align="center", outline_col=(8, 6, 10, 255))
        strip = make_6frame_strip(base, fw, fh, mode)
        write_png_rgba(STAGING / "enemies" / fname, strip)
        print(f"Processed enemy: {fname:18s} ({strip.shape[1]}x{strip.shape[0]})")


def process_bosses() -> None:
    raw = read_png_rgba(RAW_DIR / "z2_bosses_raw.png")
    clean = extract_alpha_floodfill(raw)
    spans = split_horizontal_objects(clean, 4, min_width=40)

    # 1. Xuanwu, Basalt Temple Tortoise -> basalt_snapper.png (768x128)
    x0, x1 = spans[0]
    p_xuan = crop_tight(extract_alpha_floodfill(raw[:, max(0, x0 - 4):min(raw.shape[1], x1 + 4)]), pad=2)
    base_xuan = fit_in_box(p_xuan, 128, 128, 114, 114, align="center", outline_col=(8, 6, 10, 255))
    write_png_rgba(STAGING / "enemies" / "basalt_snapper.png", make_6frame_strip(base_xuan, 128, 128, "spin_tortoise"))
    print("Processed mini-boss: basalt_snapper.png (768x128)")

    # 2. Ao-Run Head -> leviathan_sluice.png (1152x192)
    x0, x1 = spans[1]
    p_head = crop_tight(extract_alpha_floodfill(raw[:, max(0, x0 - 4):min(raw.shape[1], x1 + 4)]), pad=2)
    base_head = fit_in_box(p_head, 192, 192, 168, 168, align="center", outline_col=(8, 6, 10, 255))
    write_png_rgba(STAGING / "enemies" / "leviathan_sluice.png", make_6frame_strip(base_head, 192, 192, "dragon_maw"))
    print("Processed boss head: leviathan_sluice.png (1152x192)")

    # 3. Ao-Run Segment -> leviathan_segment.png (192x96)
    x0, x1 = spans[2]
    p_seg = crop_tight(extract_alpha_floodfill(raw[:, max(0, x0 - 4):min(raw.shape[1], x1 + 4)]), pad=2)
    base_seg = fit_in_box(p_seg, 96, 96, 84, 84, align="center", outline_col=(8, 6, 10, 255))
    seg_strip = np.zeros((96, 192, 4), dtype=np.uint8)
    seg_strip[:, :96] = base_seg
    seg_strip[:, 96:] = shift_sprite(base_seg, 0, -1)
    write_png_rgba(STAGING / "enemies" / "leviathan_segment.png", seg_strip)
    print("Processed boss seg:  leviathan_segment.png (192x96)")

    # 4. Ao-Run Tail Core -> flip horizontally so webbed tail-fin trails outward (-X) away from body!
    x0, x1 = spans[3]
    p_tail = np.fliplr(crop_tight(extract_alpha_floodfill(raw[:, max(0, x0 - 4):min(raw.shape[1], x1 + 4)]), pad=2)).copy()
    base_tail = fit_in_box(p_tail, 96, 96, 84, 84, align="center", outline_col=(8, 6, 10, 255))
    tail_strip = np.zeros((96, 192, 4), dtype=np.uint8)
    tail_strip[:, :96] = base_tail
    tail_strip[:, 96:] = shift_sprite(base_tail, -1, 0)
    write_png_rgba(STAGING / "enemies" / "leviathan_tail_core.png", tail_strip)
    print("Processed boss tail: leviathan_tail_core.png (192x96)")


def process_buildings() -> None:
    raw_a = read_png_rgba(RAW_DIR / "z2_buildings_a_raw.png")
    raw_b = read_png_rgba(RAW_DIR / "z2_buildings_b_raw.png")
    grid_a = split_grid_3x5(raw_a)
    grid_b = split_grid_3x5(raw_b)

    mapping = [
        (grid_a[0], "reef_mason"),
        (grid_a[1], "kelp_bakery"),
        (grid_a[2], "tide_shrine"),
        (grid_b[0], "diver_tavern"),
        (grid_b[1], "pearl_alchemist"),
        (grid_b[2], "dredger_market"),
    ]
    # Clear progression sizes inside 64x64 while staying cleanly inside yard_pad
    tier_boxes = [(30, 32), (36, 38), (42, 46), (48, 52), (54, 57)]
    out_dir = STAGING / "town_buildings"
    out_dir.mkdir(parents=True, exist_ok=True)
    for row_imgs, btype in mapping:
        for t_idx, raw_bldg in enumerate(row_imgs):
            mw, mh = tier_boxes[t_idx]
            sprite = fit_in_box(
                raw_bldg, 64, 64, mw, mh,
                align="bottom", bottom_y=59, outline_col=(29, 24, 32, 255)
            )
            write_png_rgba(out_dir / f"{btype}_t{t_idx + 1}.png", sprite)
    print("Processed 30 Traditional Chinese buildings (64x64) into town_buildings/")


def main() -> None:
    process_arena()
    process_enemies()
    process_bosses()
    process_buildings()
    print("All Zone 2 master art assets sliced & processed cleanly!")


if __name__ == "__main__":
    main()
