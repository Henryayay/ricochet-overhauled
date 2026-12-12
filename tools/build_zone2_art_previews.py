#!/usr/bin/env python3
"""
Ricochet Zero — Zone 2 Visual Preview & Mockup Compositor (Chinese Shan-Shui Overhaul)
Reads staged Zone 2 art in art_production_kit/zone2_art_staging/ and writes
4 high-clarity preview PNGs into:
  - art_production_kit/zone2_art_staging/previews/
  - C:/Users/Henryayay/.gemini/antigravity/brain/b6b00d67-a0a6-45c2-9dbd-ff7b0a182fa8/zone2_art_previews/
"""

from __future__ import annotations

import shutil
import struct
import zlib
from pathlib import Path
from typing import Dict, Tuple

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
STAGING = PROJECT_ROOT / "art_production_kit" / "zone2_art_staging"
PREV_DIR = STAGING / "previews"
ART_PREV_DIR = Path(
    r"C:\Users\Henryayay\.gemini\antigravity\brain\b6b00d67-a0a6-45c2-9dbd-ff7b0a182fa8\zone2_art_previews"
)

RGBA = Tuple[int, int, int, int]

FONT_3X5: Dict[str, Tuple[str, ...]] = {
    "A": (".#.", "#.#", "###", "#.#", "#.#"),
    "B": ("##.", "#.#", "##.", "#.#", "##."),
    "C": (".##", "#..", "#..", "#..", ".##"),
    "D": ("##.", "#.#", "#.#", "#.#", "##."),
    "E": ("###", "#..", "##.", "#..", "###"),
    "F": ("###", "#..", "##.", "#..", "#.."),
    "G": (".##", "#..", "#.#", "#.#", ".##"),
    "H": ("#.#", "#.#", "###", "#.#", "#.#"),
    "I": ("###", ".#.", ".#.", ".#.", "###"),
    "J": ("..#", "..#", "..#", "#.#", ".#."),
    "K": ("#.#", "#.#", "##.", "#.#", "#.#"),
    "L": ("#..", "#..", "#..", "#..", "###"),
    "M": ("#.#", "###", "###", "#.#", "#.#"),
    "N": ("#.#", "###", "###", "###", "#.#"),
    "O": (".#.", "#.#", "#.#", "#.#", ".#."),
    "P": ("##.", "#.#", "##.", "#..", "#.."),
    "Q": (".#.", "#.#", "#.#", ".##", "..#"),
    "R": ("##.", "#.#", "##.", "#.#", "#.#"),
    "S": (".##", "#..", ".#.", "..#", "##."),
    "T": ("###", ".#.", ".#.", ".#.", ".#."),
    "U": ("#.#", "#.#", "#.#", "#.#", "###"),
    "V": ("#.#", "#.#", "#.#", ".#.", ".#."),
    "W": ("#.#", "#.#", "###", "###", "#.#"),
    "X": ("#.#", "#.#", ".#.", "#.#", "#.#"),
    "Y": ("#.#", "#.#", ".#.", ".#.", ".#."),
    "Z": ("###", "..#", ".#.", "#..", "###"),
    "0": ("###", "#.#", "#.#", "#.#", "###"),
    "1": (".#.", "##.", ".#.", ".#.", "###"),
    "2": ("###", "..#", "###", "#..", "###"),
    "3": ("###", "..#", ".##", "..#", "###"),
    "4": ("#.#", "#.#", "###", "..#", "..#"),
    "5": ("###", "#..", "###", "..#", "###"),
    "6": ("###", "#..", "###", "#.#", "###"),
    "7": ("###", "..#", "..#", ".#.", ".#."),
    "8": ("###", "#.#", "###", "#.#", "###"),
    "9": ("###", "#.#", "###", "..#", "###"),
    "-": ("...", "...", "###", "...", "..."),
    ":": ("...", ".#.", "...", ".#.", "..."),
    "+": ("...", ".#.", "###", ".#.", "..."),
    "/": ("..#", "..#", ".#.", "#..", "#.."),
    "(": (".#.", "#..", "#..", "#..", ".#."),
    ")": (".#.", "..#", "..#", "..#", ".#."),
    "*": ("#.#", ".#.", "###", ".#.", "#.#"),
    ".": ("...", "...", "...", "...", ".#."),
    " ": ("...", "...", "...", "...", "..."),
}


def read_png(path: Path) -> np.ndarray:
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


def write_png(path: Path, img: np.ndarray) -> None:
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


def upscale(img: np.ndarray, factor: int) -> np.ndarray:
    return np.repeat(np.repeat(img, factor, axis=0), factor, axis=1)


def downsample_box(img: np.ndarray, dst_w: int, dst_h: int) -> np.ndarray:
    sh, sw, _ = img.shape
    ys = np.linspace(0, sh, dst_h, endpoint=False).astype(np.int32)
    xs = np.linspace(0, sw, dst_w, endpoint=False).astype(np.int32)
    return img[ys][:, xs].copy()


def crop_frame(sheet: np.ndarray, idx: int, fw: int, fh: int, row: int = 0) -> np.ndarray:
    return sheet[row * fh:(row + 1) * fh, idx * fw:(idx + 1) * fw].copy()


def blend(dst: np.ndarray, src: np.ndarray, dx: int, dy: int) -> None:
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


def draw_text(img: np.ndarray, x: int, y: int, text: str, col: RGBA = (242, 201, 107, 255), scale: int = 2) -> None:
    cx = x
    for ch in text.upper():
        glyph = FONT_3X5.get(ch, FONT_3X5[" "])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "#":
                    img[y + ry * scale:y + (ry + 1) * scale, cx + rx * scale:cx + (rx + 1) * scale] = col
        cx += 4 * scale


def draw_thick_line(img: np.ndarray, x0: float, y0: float, x1: float, y1: float, col: RGBA, r: float) -> None:
    dh, dw, _ = img.shape
    xa = max(0, int(min(x0, x1) - r - 2))
    xb = min(dw - 1, int(max(x0, x1) + r + 2))
    ya = max(0, int(min(y0, y1) - r - 2))
    yb = min(dh - 1, int(max(y0, y1) + r + 2))
    yy, xx = np.mgrid[ya:yb + 1, xa:xb + 1]
    vx, vy = x1 - x0, y1 - y0
    l2 = max(vx * vx + vy * vy, 1e-6)
    t = np.clip(((xx - x0) * vx + (yy - y0) * vy) / l2, 0.0, 1.0)
    d = np.hypot(xx - (x0 + t * vx), yy - (y0 + t * vy))
    m = d <= r
    patch = img[ya:yb + 1, xa:xb + 1]
    a = col[3] / 255.0
    for ch in range(3):
        patch[m, ch] = np.clip(np.round(patch[m, ch] * (1.0 - a) + col[ch] * a), 0, 255).astype(np.uint8)
    patch[m, 3] = 255


def build_preview_01() -> None:
    """Side-by-side bare Dragon-Spout Sunken Temple Arena vs populated live combat mockup."""
    bg = read_png(STAGING / "arena" / "bg_sector2_arena.png")
    canvas = np.full((1340, 1480, 4), (16, 18, 22, 255), dtype=np.uint8)
    draw_text(canvas, 20, 14, "DRAGON-SPOUT SUNKEN TEMPLE (720X1280)", (140, 225, 240, 255), 3)
    draw_text(canvas, 756, 14, "LIVE HYDRO-SKIM COMBAT & AO-RUN MOCKUP", (242, 201, 107, 255), 3)
    blend(canvas, bg, 16, 44)

    pop = bg.copy()
    # Raised & Submerged Jade Temple Pillars flanking the central Bagua pool
    pil_raised = upscale(crop_frame(read_png(STAGING / "arena" / "tile_pillar_z2.png"), 1, 56, 56), 2)
    pil_sub = upscale(read_png(STAGING / "arena" / "tile_pillar_submerged_z2.png"), 2)
    blend(pop, pil_raised, 166, 370)
    blend(pop, pil_raised, 442, 370)
    blend(pop, pil_sub, 166, 770)
    blend(pop, pil_sub, 442, 770)

    # Ao-Run Jade Water-Dragon (+X head on right, segments + cyan Dragon Pearl tail trailing -X on left)
    seg = crop_frame(read_png(STAGING / "enemies" / "leviathan_segment.png"), 0, 96, 96)
    tail = crop_frame(read_png(STAGING / "enemies" / "leviathan_tail_core.png"), 0, 96, 96)
    head = crop_frame(read_png(STAGING / "enemies" / "leviathan_sluice.png"), 4, 192, 192)
    blend(pop, tail, 130, 215)
    for sx, sy in [(185, 230), (240, 242), (295, 228), (345, 205)]:
        blend(pop, seg, sx, sy)
    blend(pop, head, 390, 135)

    # Xuanwu Tortoise Mini-Boss & 5 Brand-New Chinese Mythic Enemies
    xuanwu = crop_frame(read_png(STAGING / "enemies" / "basalt_snapper.png"), 0, 128, 128)
    shishi = crop_frame(read_png(STAGING / "enemies" / "stone_shishi.png"), 0, 64, 64)
    toad = crop_frame(read_png(STAGING / "enemies" / "censer_toad.png"), 4, 56, 56)
    crane = crop_frame(read_png(STAGING / "enemies" / "jade_crane.png"), 0, 48, 48)
    bell = crop_frame(read_png(STAGING / "enemies" / "temple_bell.png"), 0, 56, 56)
    koi = crop_frame(read_png(STAGING / "enemies" / "armored_koi.png"), 0, 48, 48)
    blend(pop, xuanwu, 130, 520)
    blend(pop, shishi, 470, 560)
    blend(pop, toad, 285, 700)
    blend(pop, crane, 365, 475)
    blend(pop, bell, 330, 585)
    blend(pop, koi, 55, 650)  # swimming inside left sunken aqueduct!

    # Vael at bottom launch spot -> Hydro-Skim bank-shot off left wall into Ao-Run's cyan Dragon Pearl!
    vael = crop_frame(read_png(PROJECT_ROOT / "assets" / "sprites" / "kip_sheet.png"), 8, 64, 64, row=2)
    blend(pop, vael, 328, 1020)
    pts = [(360, 1030), (96, 800), (46, 650), (112, 430), (154, 260)]
    for i in range(len(pts) - 1):
        draw_thick_line(pop, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], (40, 225, 255, 195), 5.0)
        draw_thick_line(pop, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], (255, 252, 240, 240), 2.0)

    # Layer-3 Enemy Bullets (crimson/magenta-white) proving instant contrast over sandstone & canals!
    orb = upscale(read_png(PROJECT_ROOT / "assets" / "sprites" / "proj_enemy_orb.png"), 2)
    needle = upscale(read_png(PROJECT_ROOT / "assets" / "sprites" / "proj_enemy_needle.png"), 2)
    for bx, by in [(295, 390), (340, 425), (385, 400), (305, 780), (360, 805), (420, 775)]:
        blend(pop, orb, bx, by)
    for nx, ny in [(260, 885), (445, 885)]:
        blend(pop, needle, nx, ny)

    blend(canvas, pop, 744, 44)
    write_png(PREV_DIR / "preview_01_z2_arena_backdrop.png", canvas)


def build_preview_02() -> None:
    """5 new Chinese mythic enemies, Xuanwu & Ao-Run bosses, props, and 20 trait icons."""
    canvas = np.full((1080, 1440, 4), (18, 20, 28, 255), dtype=np.uint8)
    draw_text(canvas, 28, 20, "ZONE 2 MYTHIC BESTIARY - BOSSES - PROPS - 20 TRAIT ICONS", (242, 201, 107, 255), 3)

    std = [
        ("JADE PAPER-CRANE", "jade_crane.png", 48, 48),
        ("BRONZE CENSER-TOAD", "censer_toad.png", 56, 56),
        ("GATE SHISHI (+X)", "stone_shishi.png", 64, 64),
        ("TEMPLE BELL", "temple_bell.png", 56, 56),
        ("IRON PIKE-KOI", "armored_koi.png", 48, 48),
    ]
    for idx, (label, fname, fw, fh) in enumerate(std):
        bx = 28 + idx * 280
        by = 66
        canvas[by:by + 168, bx:bx + 264] = (28, 32, 42, 255)
        draw_text(canvas, bx + 12, by + 10, label, (140, 230, 240, 255), 2)
        sh = read_png(STAGING / "enemies" / fname)
        f0 = upscale(crop_frame(sh, 0, fw, fh), 2)
        f4 = upscale(crop_frame(sh, 4, fw, fh), 2)
        blend(canvas, f0, bx + 16, by + 36)
        blend(canvas, f4, bx + 136, by + 36)

    # Row 2: Xuanwu Mini-Boss & Ao-Run Sector Boss
    canvas[254:546, 28:532] = (28, 32, 42, 255)
    draw_text(canvas, 42, 266, "F5 MINI-BOSS: XUANWU PAGODA TORTOISE", (242, 201, 107, 255), 2)
    snap = read_png(STAGING / "enemies" / "basalt_snapper.png")
    blend(canvas, crop_frame(snap, 0, 128, 128), 75, 340)
    blend(canvas, crop_frame(snap, 4, 128, 128), 315, 340)
    draw_text(canvas, 42, 514, "IDLE + SPINNING PAGODA PUCK (CYAN TAIL PEARL -X)", (120, 235, 225, 255), 2)

    canvas[254:546, 550:1150] = (28, 32, 42, 255)
    draw_text(canvas, 566, 266, "F10 BOSS: AO-RUN JADE WATER-DRAGON", (242, 201, 107, 255), 2)
    lev = read_png(STAGING / "enemies" / "leviathan_sluice.png")
    seg = crop_frame(read_png(STAGING / "enemies" / "leviathan_segment.png"), 0, 96, 96)
    tail = crop_frame(read_png(STAGING / "enemies" / "leviathan_tail_core.png"), 0, 96, 96)
    blend(canvas, crop_frame(lev, 0, 192, 192), 560, 310)
    blend(canvas, crop_frame(lev, 4, 192, 192), 750, 310)
    blend(canvas, seg, 945, 360)
    blend(canvas, tail, 1040, 360)
    draw_text(canvas, 566, 514, "COILING SERPENT HEAD + SEGMENT + 2.0X DRAGON PEARL TAIL", (120, 235, 225, 255), 2)

    # Row 2 Right: Pillars & Shrine
    canvas[254:546, 1168:1412] = (28, 32, 42, 255)
    draw_text(canvas, 1178, 264, "RAISED / SUB / SHRINE", (140, 230, 240, 255), 2)
    pil = read_png(STAGING / "arena" / "tile_pillar_z2.png")
    sub = read_png(STAGING / "arena" / "tile_pillar_submerged_z2.png")
    alt = read_png(STAGING / "arena" / "sunken_shrine_altar.png")
    blend(canvas, upscale(crop_frame(pil, 1, 56, 56), 2), 1180, 294)
    blend(canvas, upscale(sub, 2), 1296, 294)
    blend(canvas, upscale(alt, 2), 1222, 405)

    # Row 3: 20 New 24x24 Trait Icons (3x)
    canvas[566:1052, 28:1412] = (24, 26, 36, 255)
    draw_text(canvas, 44, 580, "20 NEW TRAIT ICONS (2 STD + 4 RARE + 4 PASSIVE + 7 EVO + 3 APEX) AT 3X", (242, 201, 107, 255), 2)
    icons = [
        ("TIDAL CREST", "tidal_crest"), ("SAND SEAL", "sandstone_seal"),
        ("MAELSTROM*", "maelstrom_core"), ("SHATTER*", "shatterglass_tide"),
        ("OATH*", "sunken_oath"), ("RESONANCE*", "abyssal_resonance"),
        ("CUR RIDER", "current_rider"), ("PILLAR BRK", "pillar_breaker"),
        ("ACUTE GEO", "acute_geometry"), ("DREDGE LCK", "dredgers_luck"),
        ("RIPTIDE EVO", "riptide_crusher"), ("MONSOON EVO", "monsoon_arc"),
        ("TOMB EVO", "crystalline_tomb"), ("WHIRL EVO", "abyssal_whirlpool"),
        ("PRISM EVO", "prismatic_undertow"), ("TRENCH EVO", "trench_guillotine"),
        ("SIREN EVO", "sirens_chalice"), ("LEVI APEX", "leviathan_maelstrom"),
        ("DEEP APEX", "sovereign_of_the_deep"), ("TEMPEST APX", "tempest_refraction"),
    ]
    for idx, (lbl, iid) in enumerate(icons):
        col = idx % 7
        row = idx // 7
        ix = 52 + col * 194
        iy = 620 + row * 140
        ic = upscale(read_png(STAGING / "icons" / f"{iid}.png"), 3)
        blend(canvas, ic, ix + 30, iy)
        draw_text(canvas, ix, iy + 84, lbl, (220, 232, 240, 255), 2)

    write_png(PREV_DIR / "preview_02_z2_bestiary_bosses_icons.png", canvas)


def build_preview_03() -> None:
    """2x grid of 6 Distinct Traditional Chinese Temple Trades x T1..T5 (30 buildings)."""
    trades = [
        ("reef_mason", "PAIFANG MASON"),
        ("kelp_bakery", "LOTUS TEAHOUSE"),
        ("tide_shrine", "BELL PAGODA"),
        ("diver_tavern", "RIVER-BARGE INN"),
        ("pearl_alchemist", "BAGUA ALCHEMY"),
        ("dredger_market", "JIANGNAN BAZAAR"),
    ]
    pad = upscale(read_png(STAGING / "town_env" / "yard_pad.png"), 2)
    grass = upscale(read_png(STAGING / "town_env" / "grass_0.png"), 2)
    canvas = np.full((920, 960, 4), (24, 34, 36, 255), dtype=np.uint8)
    draw_text(canvas, 24, 16, "YUNSHUI CLOISTER - 6 CHINESE TRADES X T1 TO T5 (2X)", (242, 201, 107, 255), 3)
    for t in range(1, 6):
        draw_text(canvas, 255 + (t - 1) * 140, 52, f"T{t}", (140, 235, 235, 255), 3)

    for r_idx, (tid, title) in enumerate(trades):
        ry = 86 + r_idx * 136
        draw_text(canvas, 20, ry + 56, title, (240, 230, 205, 255), 2)
        for t in range(1, 6):
            cx = 210 + (t - 1) * 140
            for gy in (0, 64):
                for gx in (0, 64):
                    blend(canvas, grass, cx + gx, ry + gy)
            blend(canvas, pad, cx, ry)
            b = upscale(read_png(STAGING / "town_buildings" / f"{tid}_t{t}.png"), 2)
            blend(canvas, b, cx, ry)

    write_png(PREV_DIR / "preview_03_z2_town_buildings_6x5.png", canvas)


def build_preview_04() -> None:
    """Combined Yunshui Cloister Shan-Shui Vision + Live Winding-Water & Moon-Bridge Game-Tile Mockup."""
    # Left panel: Master Shan-Shui vision downscaled cleanly to 720x405
    vision = downsample_box(read_png(STAGING / "raw_masters" / "z2_town_shanshui_raw.png"), 720, 405)

    # Right/Lower Live Game-Tile Winding River & Lotus Pond Assembly (18x14 subtiles -> 576x448 -> 2x = 1152x896)
    sub_w, sub_h = 18, 14
    world = np.zeros((sub_h * 32, sub_w * 32, 4), dtype=np.uint8)
    grass_vars = [read_png(STAGING / "town_env" / f"grass_{i}.png") for i in range(6)]
    reef_vars = [read_png(STAGING / "town_env" / f"forest_floor_{i}.png") for i in range(3)]
    road_sheet = read_png(STAGING / "town_env" / "road_cobble_sheet.png")
    water_vars = [read_png(STAGING / "town_env" / f"water_{i}.png") for i in range(3)]

    for sy in range(sub_h):
        for sx in range(sub_w):
            is_outer = (sx == 0 or sx == sub_w - 1 or sy == 0 or sy == sub_h - 1)
            tile = reef_vars[(sx * 5 + sy * 3) % 3] if is_outer else grass_vars[(sx * 7 + sy * 11) % 6]
            blend(world, tile, sx * 32, sy * 32)

    # Winding S-curving jade rivers + central lotus pond!
    water_cells = set()
    # West stream winding down & across sy=9..10
    for sx in range(1, 5):
        water_cells.add((sx, 4))
    for sy in range(4, 11):
        water_cells.add((4, sy)); water_cells.add((5, sy))
    for sx in range(5, 14):
        water_cells.add((sx, 9)); water_cells.add((sx, 10))
    # East branch flowing down from north-east bamboo grove into central pond
    for sy in range(2, 10):
        water_cells.add((13, sy)); water_cells.add((14, sy))
    for sx in range(14, 17):
        water_cells.add((sx, 5))

    for (sx, sy) in sorted(water_cells):
        wt = water_vars[(sx * 3 + sy * 5) % 3]
        blend(world, wt, sx * 32, sy * 32)
        # Clean sandstone bank curb edges against turf
        if (sx, sy - 1) not in water_cells:
            world[sy * 32:sy * 32 + 2, sx * 32:(sx + 1) * 32] = (110, 96, 78, 255)
        if (sx, sy + 1) not in water_cells:
            world[(sy + 1) * 32 - 2:(sy + 1) * 32, sx * 32:(sx + 1) * 32] = (198, 180, 143, 255)

    # Organic winding footpaths (non-symmetric, connecting islands cleanly across all 3 bridges!)
    road_set = {
        (8, 2), (9, 2), (8, 3), (9, 3), (8, 4), (9, 4), (8, 5), (9, 5),
        (7, 5), (10, 5), (11, 5), (12, 5), (15, 4), (15, 5), (15, 6),
        (7, 6), (8, 6), (9, 6), (10, 6),
        (7, 7), (8, 7), (9, 7), (10, 7),
        (8, 8), (9, 8), (2, 6), (3, 6), (6, 6),
        (8, 11), (9, 11), (10, 11), (11, 11), (12, 11), (13, 11), (6, 11), (7, 11),
    } - water_cells
    for (sx, sy) in road_set:
        mask = 0
        if (sx, sy - 1) in road_set or (sy == 11 and sx in (8, 9)): mask |= 1
        if (sx + 1, sy) in road_set or (sx == 3 and sy == 6) or (sx == 12 and sy == 5): mask |= 2
        if (sx, sy + 1) in road_set or (sy == 8 and sx in (8, 9)): mask |= 4
        if (sx - 1, sy) in road_set or (sx == 6 and sy == 6) or (sx == 15 and sy == 5): mask |= 8
        cell = crop_frame(road_sheet, mask % 4, 32, 32, row=mask // 4)
        blend(world, cell, sx * 32, sy * 32)

    # Central plaza & lotus fountain + 3 arched white-marble Chinese Moon-Bridges!
    blend(world, read_png(STAGING / "town_env" / "plaza_center.png"), 7 * 32, 5 * 32)
    blend(world, read_png(STAGING / "town_env" / "fountain_0.png"), 8 * 32, 6 * 32)
    blend(world, read_png(STAGING / "town_env" / "bridge_ew.png"), 4 * 32, 5 * 32 + 16)
    blend(world, read_png(STAGING / "town_env" / "bridge_ew.png"), 13 * 32, 4 * 32 + 16)
    blend(world, read_png(STAGING / "town_env" / "bridge_ns.png"), 8 * 32, 9 * 32)

    # North Paifang Mountain-Temple Waygate
    blend(world, read_png(STAGING / "town_env" / "waygate_active.png"), 7 * 32 + 16, 8)

    # Place all 6 distinct Traditional Chinese buildings on squared pads (clear of central plaza!)
    pad = read_png(STAGING / "town_env" / "yard_pad.png")
    placements = [
        (1 * 32 + 16, 1 * 32 + 16, "reef_mason_t5.png"),
        (10 * 32 + 16, 2 * 32, "tide_shrine_t5.png"),
        (15 * 32, 2 * 32, "pearl_alchemist_t5.png"),
        (1 * 32 + 16, 6 * 32 + 16, "diver_tavern_t5.png"),
        (11 * 32 + 8, 6 * 32 + 24, "kelp_bakery_t5.png"),
        (14 * 32 + 16, 10 * 32 + 16, "dredger_market_t5.png"),
    ]
    for bx, by, bname in placements:
        blend(world, pad, bx, by)
        blend(world, read_png(STAGING / "town_buildings" / bname), bx, by)

    # Lush Chinese vegetation: Weeping Willows, Bamboo Groves, Peach Blossoms, Taihu Rocks, Pagoda Lanterns & Moon-Gate Walls
    for fx in (1, 2, 3, 4, 5, 11, 12, 13, 14, 15):
        blend(world, read_png(STAGING / "town_env" / "fence_h.png"), fx * 32, 1 * 32)
    for tx, ty, prop in [
        (0, 1, "tree_pine.png"), (16, 1, "tree_pine.png"), (16, 6, "tree_pine.png"),
        (2, 4, "tree_oak.png"), (6, 8, "tree_oak.png"), (12, 8, "tree_oak.png"),
        (6, 2, "tree_blossom.png"), (15, 7, "tree_blossom.png"), (2, 11, "tree_blossom.png"),
        (6, 4, "rock_moss.png"), (11, 4, "rock_moss.png"), (7, 8, "lamp_post.png"), (10, 8, "lamp_post.png"),
        (3, 9, "bush_flowers.png"), (6, 11, "bush_green.png"), (12, 11, "bush_flowers.png"),
    ]:
        blend(world, read_png(STAGING / "town_env" / prop), tx * 32, ty * 32)

    tile_mockup = upscale(world, 2)  # 1152 x 896
    # Composite final wide comparison sheet: Left = Shan-Shui Vision (720x405 + notes), Right = Live Tile Mockup (1152x896)
    out = np.full((960, 1920, 4), (16, 20, 24, 255), dtype=np.uint8)
    draw_text(out, 24, 16, "YUNSHUI CLOISTER - SHAN-SHUI SANCTUARY VISION", (242, 201, 107, 255), 3)
    draw_text(out, 756, 16, "LIVE 2X WINDING RIVER & MOON-BRIDGE GAME-TILE ASSEMBLY", (140, 235, 235, 255), 3)
    blend(out, vision, 20, 56)
    draw_text(out, 24, 488, "FEATURES IN GAME TILESET:", (242, 201, 107, 255), 3)
    for idx, line_txt in enumerate([
        "- S-CURVING JADE CANALS + LOTUS + KOI",
        "- 3 WHITE-STONE CHINESE MOON-BRIDGES",
        "- WEEPING WILLOWS + BAMBOO + PEACH TREES",
        "- TAIHU ROCKS + STONE PAGODA LANTERNS",
        "- WHITE-PLASTER MOON-GATE GARDEN WALLS",
        "- 6 DISTINCT CHINESE BUILDINGS (T1-T5)",
        "- GRAND PAIFANG MOUNTAIN WAYGATE",
    ]):
        draw_text(out, 24, 534 + idx * 38, line_txt, (215, 230, 235, 255), 2)
    blend(out, tile_mockup, 756, 52)
    write_png(PREV_DIR / "preview_04_z2_town_env_mockup.png", out)


def main() -> None:
    PREV_DIR.mkdir(parents=True, exist_ok=True)
    ART_PREV_DIR.mkdir(parents=True, exist_ok=True)
    build_preview_01()
    build_preview_02()
    build_preview_03()
    build_preview_04()
    for p in PREV_DIR.glob("*.png"):
        shutil.copy2(p, ART_PREV_DIR / p.name)
        print(f"Copied {p.name} ({p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
