"""
Generate ALL Sector 1 (7 units) and Sector 2 (7 units + dragon segment & tail core)
enemies and bosses in high-craft hand-inked top-down 3/4 pixel art using Python Pillow.
Every enemy/boss has full 6-frame animations (4 idle + 2 attack).
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path
from typing import Callable, List, Tuple

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixel_kit import (
    INK_DARK,
    INK_WARM,
    PixelCanvas,
    hex_rgba,
    make_contact_sheet,
    make_ramp,
)

ROOT = Path(__file__).resolve().parents[2]
S1_DIR = ROOT / "assets" / "enemies" / "sector_1"
S2_DIR = ROOT / "assets" / "enemies" / "sector_2"


def _build_strip(
    frame_w: int,
    frame_h: int,
    logical_scale: int,
    n_frames: int,
    draw_fn: Callable[[PixelCanvas, int, bool], None],
) -> Image.Image:
    lw = frame_w // logical_scale
    lh = frame_h // logical_scale
    strip = Image.new("RGBA", (frame_w * n_frames, frame_h), (0, 0, 0, 0))
    for f in range(n_frames):
        cv = PixelCanvas(lw, lh)
        is_atk = f >= 4
        draw_fn(cv, f, is_atk)
        up = cv.scale_nearest(logical_scale) if logical_scale > 1 else cv.img
        strip.alpha_composite(up, (f * frame_w, 0))
    return strip


# ==============================================================================
# SECTOR 1 ENEMIES & BOSSES
# ==============================================================================


def draw_shadow_bat(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 24x24 logical -> 48x48
    fur = make_ramp("#221036", "#3E1B61", "#642D96", "#8F4EC4", "#C48CF0")
    wing = make_ramp("#180A26", "#2D1347", "#4A2070", "#70369E", "#A366D1")
    cx, cy = 12, 12 + ([0, -1, 0, 1, -2, 1][f])
    wing_y = [cy - 3, cy - 1, cy + 2, cy - 1, cy - 5, cy + 3][f]
    wing_x = [9, 10, 8, 10, 10, 9][f]

    # Articulated left & right bat wings
    for s in (-1, 1):
        pts = [
            (cx + s * 2, cy - 1),
            (cx + s * wing_x, wing_y - 2),
            (cx + s * (wing_x - 1), wing_y + 4),
            (cx + s * (wing_x - 4), wing_y + 2),
            (cx + s * 2, cy + 3),
        ]
        cv.shaded_poly(pts, wing, dither=False)
        # Wing bone rib highlight
        cv.line(cx + s * 2, cy - 1, cx + s * wing_x, wing_y - 2, fur[3])

    # Plump fuzzy chibi bat body & pointed ears
    cv.shaded_poly([(cx - 4, cy - 3), (cx - 5, cy - 7), (cx - 1, cy - 4)], fur, dither=False)
    cv.shaded_poly([(cx + 4, cy - 3), (cx + 5, cy - 7), (cx + 1, cy - 4)], fur, dither=False)
    cv.shaded_ellip(cx, cy, 4.6, 4.2, fur, dither=False)
    cv.px(cx - 4, cy - 5, hex_rgba("#FF72A8"))
    cv.px(cx + 4, cy - 5, hex_rgba("#FF72A8"))

    # Fierce magenta eyes & fangs
    eye_c = hex_rgba("#FF2E7E") if not is_atk else hex_rgba("#FFF275")
    cv.rect(cx - 3, cy - 1, cx - 2, cy, eye_c)
    cv.rect(cx + 2, cy - 1, cx + 3, cy, eye_c)
    cv.px(cx - 3, cy - 1, hex_rgba("#FFFFFF"))
    cv.px(cx + 2, cy - 1, hex_rgba("#FFFFFF"))
    # Little white fangs
    cv.px(cx - 1, cy + 2, hex_rgba("#FFFFFF"))
    cv.px(cx + 1, cy + 2, hex_rgba("#FFFFFF"))
    if is_atk:
        cv.line(cx - 2, cy + 2, cx + 2, cy + 2, hex_rgba("#FF2E7E"))
        cv.px(cx - 1, cy + 3, hex_rgba("#FFFFFF"))
        cv.px(cx + 1, cy + 3, hex_rgba("#FFFFFF"))

    cv.outline(INK_DARK)
    cv.add_contact_shadow(12, 21, 5.0, 1.6, 90)
    if is_atk:
        cv.add_glow(cx, cy, 6.0, hex_rgba("#FF2E7E"), 0.35)


def draw_shield_slime(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 32x32 logical -> 64x64
    slime = make_ramp("#0F4A47", "#187A72", "#2BB8A8", "#64E8D6", "#C8FFF6")
    iron = make_ramp("#232838", "#3D465E", "#657294", "#98A7CC", "#DAE4FA")
    gold = make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0")
    sx = [0, 1, 0, -1, -1, 1][f]
    sy = [0, 1, 0, -1, 1, -1][f]
    cx, cy = 16, 15 + sy

    # Gelatinous bouncy slime dome
    cv.shaded_ellip(cx, cy, 9.2 + sx * 0.6, 8.2 - sy * 0.5, slime, dither=True, spec=True)
    # Translucent glossy top-left highlight & inner bubble
    cv.ellip(cx - 4, cy - 4, 2.2, 1.4, slime[4])
    cv.px(cx + 4, cy - 2, slime[3])
    # Expressive Soul Knight eyes
    cv.rect(cx - 4, cy - 2, cx - 3, cy, INK_DARK)
    cv.rect(cx + 3, cy - 2, cx + 4, cy, INK_DARK)
    cv.px(cx - 4, cy - 2, hex_rgba("#FFFFFF"))
    cv.px(cx + 3, cy - 2, hex_rgba("#FFFFFF"))

    # Forged iron + cyan runic tower shield held in front (bottom arc!)
    sh_y = cy + (6 if is_atk else 4)
    cv.shaded_rect(cx - 8, sh_y - 2, cx + 8, sh_y + 4, iron, vertical=True, dither=False)
    cv.line(cx - 8, sh_y - 2, cx + 8, sh_y - 2, gold[3])
    cv.line(cx - 8, sh_y + 4, cx + 8, sh_y + 4, gold[1])
    # Glowing cyan runic emblem on shield center
    rc = hex_rgba("#FFFFFF") if (is_atk and f == 5) else hex_rgba("#38F4FF")
    cv.rect(cx - 2, sh_y, cx + 2, sh_y + 2, rc)
    cv.px(cx, sh_y - 1, rc)
    cv.px(cx, sh_y + 3, rc)
    # Corner rivets
    for rx in (cx - 6, cx + 6):
        cv.px(rx, sh_y, gold[4])
        cv.px(rx, sh_y + 2, gold[2])

    cv.outline(INK_DARK)
    cv.add_contact_shadow(16, 26, 9.5, 2.8, 115)
    if is_atk:
        cv.add_glow(cx, sh_y + 1, 7.0, hex_rgba("#22DBFF"), 0.42)


def draw_rune_totem(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 28x28 logical -> 56x56
    stone = make_ramp("#222636", "#3A4159", "#5C6787", "#8C98BA", "#C8D2EB")
    gold = make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0")
    rune = make_ramp("#0B506B", "#1285AD", "#22DBFF", "#7CF4FF", "#FFFFFF")
    bob = [0, -1, -2, -1, -2, 0][f]
    cx, cy = 14, 14 + bob

    # Orbiting mini rune shards
    ang = f * (math.pi / 3.0)
    for k in range(2):
        a = ang + k * math.pi
        ox = int(round(cx + math.cos(a) * 10.0))
        oy = int(round(cy + math.sin(a) * 4.0))
        cv.shaded_rect(ox - 1, oy - 2, ox + 1, oy + 2, stone, dither=False)
        cv.px(ox, oy, rune[3 if is_atk else 2])

    # Carved octagonal stone monolith body
    cv.shaded_poly(
        [(cx - 5, cy - 9), (cx + 5, cy - 9), (cx + 7, cy - 5), (cx + 6, cy + 7), (cx, cy + 10), (cx - 6, cy + 7), (cx - 7, cy - 5)],
        stone,
        dither=True,
    )
    # Stone cracks & gold collar bands
    cv.line(cx - 6, cy - 5, cx + 6, cy - 5, gold[2])
    cv.line(cx - 5, cy + 4, cx + 5, cy + 4, gold[2])
    cv.line(cx - 4, cy - 8, cx - 2, cy - 6, stone[0])
    cv.line(cx + 3, cy + 1, cx + 5, cy + 3, stone[0])
    # Moss tufts
    cv.px(cx - 5, cy + 5, hex_rgba("#3D8A5A"))
    cv.px(cx - 4, cy + 6, hex_rgba("#5CB874"))

    # Glowing central rune eye
    ec = rune[4] if is_atk else rune[2]
    cv.ellip(cx, cy - 1, 3.4, 3.0, hex_rgba("#0A1020"))
    cv.ellip(cx, cy - 1, 2.3 if is_atk else 1.8, 2.0, ec)
    cv.px(cx, cy - 1, hex_rgba("#FFFFFF"))
    # Carved rune glyphs below eye
    cv.line(cx - 2, cy + 6, cx + 2, cy + 6, ec)
    cv.px(cx, cy + 7, ec)

    cv.outline(INK_DARK)
    cv.add_contact_shadow(14, 25, 6.5, 2.0, 95)
    cv.add_glow(cx, cy - 1, 6.5 if is_atk else 4.5, hex_rgba("#22DBFF"), 0.45 if is_atk else 0.25)


def draw_lantern_eye(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 24x24 logical -> 48x48
    iron = make_ramp("#1B1824", "#332E42", "#524B66", "#7E7696", "#B5AED1")
    gold = make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0")
    flame = make_ramp("#8A1624", "#D92B2B", "#FF7824", "#FFD24C", "#FFF9C4")
    sway = [0, 1, 0, -1, 0, 0][f]
    cx, cy = 12 + sway, 12 + (0 if f % 2 == 0 else -1)

    # Top ring & gothic pointed lantern roof
    cv.ellip(cx, cy - 8, 2.0, 1.5, gold[2])
    cv.shaded_poly([(cx - 6, cy - 4), (cx + 6, cy - 4), (cx, cy - 8)], iron, dither=False)
    cv.line(cx - 5, cy - 4, cx + 5, cy - 4, gold[3])
    # Fiery glass chamber
    cv.shaded_rect(cx - 5, cy - 4, cx + 5, cy + 5, flame, vertical=True, dither=False)
    # Giant demonic eyeball inside the lantern!
    cv.ellip(cx, cy + 1, 3.6, 3.2, hex_rgba("#FFF5E0"))
    iris_c = hex_rgba("#FF1E4C") if is_atk else hex_rgba("#D9233E")
    cv.ellip(cx + (sway // 2), cy + 1, 2.1, 2.1, iris_c)
    cv.px(cx + (sway // 2), cy + 1, INK_DARK)
    cv.px(cx - 1, cy, hex_rgba("#FFFFFF"))
    # Wrought-iron vertical cage bars
    cv.line(cx - 5, cy - 4, cx - 5, cy + 6, iron[1])
    cv.line(cx + 5, cy - 4, cx + 5, cy + 6, iron[1])
    # Bottom base finial
    cv.shaded_rect(cx - 6, cy + 5, cx + 6, cy + 7, iron, dither=False)
    cv.px(cx, cy + 8, gold[3])

    cv.outline(INK_DARK)
    cv.add_contact_shadow(12, 21, 5.0, 1.6, 90)
    cv.add_glow(cx, cy + 1, 7.5 if is_atk else 5.0, hex_rgba("#FF6424"), 0.45 if is_atk else 0.25)


def draw_puffer_shroom(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 24x24 logical -> 48x48
    cap = make_ramp("#4F0B19", "#8E142A", "#D9233E", "#FF5768", "#FFA6AB")
    stem = make_ramp("#66564C", "#968273", "#C9B49E", "#EBD9C3", "#FFF6E8")
    puff = 2 if (is_atk and f == 5) else (1 if is_atk else [0, 1, 0, 0][f % 4])
    bob = [0, 1, 0, -1, 1, -1][f]
    cx, cy = 12, 14 + bob

    # Stubby mushroom stem & little root feet
    cv.shaded_rect(cx - 4, cy, cx + 4, cy + 6, stem, dither=False)
    cv.rect(cx - 5, cy + 5, cx - 2, cy + 7, stem[1])
    cv.rect(cx + 2, cy + 5, cx + 5, cy + 7, stem[1])
    # Grumpy Soul Knight face on stem
    cv.rect(cx - 3, cy + 2, cx - 2, cy + 3, INK_DARK)
    cv.rect(cx + 2, cy + 2, cx + 3, cy + 3, INK_DARK)
    cv.px(cx - 3, cy + 2, hex_rgba("#FFFFFF"))
    cv.px(cx + 2, cy + 2, hex_rgba("#FFFFFF"))
    cv.line(cx - 1, cy + 4, cx + 1, cy + 4, hex_rgba("#5C3535"))

    # Wide crimson spotted mushroom cap
    cv.shaded_ellip(cx, cy - 3, 8.2 + puff * 0.9, 5.4 + puff * 0.5, cap, dither=True)
    # Creamy white spots on cap
    cv.ellip(cx - 4, cy - 5, 1.7, 1.3, hex_rgba("#FFF5E6"))
    cv.ellip(cx + 3, cy - 4, 1.9, 1.4, hex_rgba("#FFF5E6"))
    cv.ellip(cx, cy - 2, 1.3, 1.1, hex_rgba("#FFE5D4"))
    cv.px(cx + 6, cy - 2, hex_rgba("#FFE5D4"))

    cv.outline(INK_DARK)
    # Toxic spore puff clouds on attack (post-outline!)
    if is_atk:
        sp = hex_rgba("#D8FF64") if f == 5 else hex_rgba("#A3F06E")
        for dx, dy in [(-9, -2), (9, -3), (-7, -7), (7, -7)]:
            cv.ellip(cx + dx, cy + dy, 1.8 if f == 5 else 1.1, 1.8 if f == 5 else 1.1, sp)
    cv.add_contact_shadow(12, 21, 6.5, 2.0, 105)


def draw_royal_slime(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 64x64 logical -> 128x128 Mini-Boss!
    slime = make_ramp("#1A1652", "#2F2B8C", "#544FD9", "#8B88FF", "#DCE0FF")
    gold = make_ramp("#693E0D", "#AD6B15", "#E8A224", "#FFD54F", "#FFF8C2")
    ruby = make_ramp("#5E0B1A", "#A81632", "#EB284B", "#FF6E88", "#FFD1DA")
    sq_x = [0, 3, 1, -2, 4, -3][f]
    sq_y = [0, -2, -1, 2, -4, 4][f]
    cx, cy = 32, 37 - (5 if (is_atk and f == 5) else 0)

    # Massive regal jelly monarch body
    cv.shaded_ellip(cx, cy, 22.0 + sq_x, 17.0 + sq_y, slime, dither=True, spec=True)
    # Translucent glossy jelly highlights & floating internal energy bubbles
    cv.ellip(cx - 10, cy - 8, 5.5, 3.0, slime[4])
    cv.ellip(cx - 13, cy - 3, 2.2, 2.0, slime[3])
    cv.ellip(cx + 10, cy + 4, 3.0, 2.4, slime[3])
    cv.ellip(cx - 8, cy + 6, 2.2, 2.0, slime[3])
    # Regal royal velvet collar trim along base
    for i in range(-16, 17, 4):
        cv.ellip(cx + i, cy + 12 + sq_y // 2, 2.2, 1.6, ruby[2])

    # Fierce royal glowing eyes & furrowed brows
    ec = hex_rgba("#FF3B6B") if is_atk else hex_rgba("#FFDF59")
    cv.shaded_ellip(cx - 7, cy - 1, 3.4, 3.4, (INK_DARK, INK_DARK), dither=False)
    cv.shaded_ellip(cx + 7, cy - 1, 3.4, 3.4, (INK_DARK, INK_DARK), dither=False)
    cv.ellip(cx - 7, cy - 1, 2.2, 2.2, ec)
    cv.ellip(cx + 7, cy - 1, 2.2, 2.2, ec)
    cv.px(cx - 8, cy - 2, hex_rgba("#FFFFFF"))
    cv.px(cx + 6, cy - 2, hex_rgba("#FFFFFF"))
    # Angry furrowed brow lines
    cv.line(cx - 11, cy - 5, cx - 4, cy - 3, INK_DARK, width=2)
    cv.line(cx + 11, cy - 5, cx + 4, cy - 3, INK_DARK, width=2)
    # Royal mustache / grin
    if is_atk:
        cv.ellip(cx, cy + 6, 6.0, 3.2, INK_DARK)
        cv.rect(cx - 4, cy + 5, cx + 4, cy + 6, hex_rgba("#FFFFFF"))

    # Jeweled Golden Crown perched on top (bounces with jump!)
    cr_y = cy - 16 - (sq_y // 2) - (2 if is_atk else 0)
    crown_pts = [
        (cx - 12, cr_y + 4),
        (cx - 14, cr_y - 7),
        (cx - 7, cr_y - 2),
        (cx, cr_y - 10),
        (cx + 7, cr_y - 2),
        (cx + 14, cr_y - 7),
        (cx + 12, cr_y + 4),
    ]
    cv.shaded_poly(crown_pts, gold, dither=False, outline=INK_DARK)
    cv.shaded_rect(cx - 12, cr_y + 2, cx + 12, cr_y + 5, gold, dither=False)
    # Ruby & sapphire crown gems
    cv.ellip(cx, cr_y + 1, 2.4, 2.4, ruby[2])
    cv.px(cx - 1, cr_y, hex_rgba("#FFFFFF"))
    cv.ellip(cx - 8, cr_y + 2, 1.6, 1.6, hex_rgba("#38F4FF"))
    cv.ellip(cx + 8, cr_y + 2, 1.6, 1.6, hex_rgba("#38F4FF"))

    cv.outline(INK_DARK)
    cv.add_contact_shadow(32, 56, 22.0, 5.5, 120)
    if is_atk:
        cv.add_glow(cx, cr_y - 2, 14.0, hex_rgba("#FFD54F"), 0.4)


def draw_crystal_warden(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 96x96 logical -> 192x192 Sector 1 Boss!
    stone = make_ramp("#1A1E2E", "#2D344D", "#4A567A", "#7787B0", "#B4C3E8")
    gold = make_ramp("#693E0D", "#AD6B15", "#E8A224", "#FFD54F", "#FFF8C2")
    crys = make_ramp("#0C4F6E", "#1586B5", "#29D6FF", "#87F5FF", "#FFFFFF")
    bob = [0, -2, -3, -1, -4, 2][f]
    cx, cy = 48, 48 + bob

    # Rotating arcane golden halo behind boss
    halo_r = 34.0
    ang0 = f * 0.25
    for i in range(8):
        a = ang0 + i * (math.pi / 4.0)
        hx = int(round(cx + math.cos(a) * halo_r))
        hy = int(round(cy + math.sin(a) * halo_r))
        cv.ellip(hx, hy, 2.6, 2.6, crys[3 if is_atk else 2])

    # Massive floating crystalline fists / gauntlets (slam forward on attack!)
    arm_y = cy + (14 if (is_atk and f == 5) else (-6 if is_atk else 4))
    arm_x = 28 if not is_atk else (24 if f == 5 else 31)
    for s in (-1, 1):
        fx = cx + s * arm_x
        fy = arm_y
        cv.shaded_poly(
            [(fx - 9, fy - 10), (fx + 9, fy - 10), (fx + 11, fy + 2), (fx + 6, fy + 11), (fx - 6, fy + 11), (fx - 11, fy + 2)],
            stone,
            dither=True,
            outline=INK_DARK,
        )
        # Faceted cyan crystals jutting from gauntlets
        cv.shaded_poly(
            [(fx + s * 4, fy - 12), (fx + s * 11, fy - 16), (fx + s * 10, fy - 4), (fx + s * 3, fy - 3)],
            crys,
            dither=False,
            outline=INK_DARK,
        )
        # Golden knuckle trim
        cv.shaded_rect(fx - 7, fy + 5, fx + 7, fy + 9, gold, dither=False)

    # Colossal octagonal obsidian-and-gold Warden Torso
    torso_pts = [
        (cx - 20, cy - 22),
        (cx + 20, cy - 22),
        (cx + 25, cy - 6),
        (cx + 19, cy + 20),
        (cx, cy + 28),
        (cx - 19, cy + 20),
        (cx - 25, cy - 6),
    ]
    cv.shaded_poly(torso_pts, stone, dither=True, outline=INK_DARK)

    # Ornate gilded pauldrons & engraved runes
    for s in (-1, 1):
        cv.shaded_poly(
            [(cx + s * 12, cy - 24), (cx + s * 28, cy - 20), (cx + s * 26, cy - 6), (cx + s * 14, cy - 10)],
            gold,
            dither=True,
            outline=INK_DARK,
        )
        # Shoulder crystal spires
        cv.shaded_poly(
            [(cx + s * 18, cy - 22), (cx + s * 24, cy - 35), (cx + s * 26, cy - 18)],
            crys,
            dither=False,
            outline=INK_DARK,
        )

    # Faceted Crystal Crown Head
    cv.shaded_poly(
        [(cx - 11, cy - 28), (cx, cy - 40), (cx + 11, cy - 28), (cx + 13, cy - 14), (cx - 13, cy - 14)],
        gold,
        dither=False,
        outline=INK_DARK,
    )
    cv.shaded_rect(cx - 9, cy - 23, cx + 9, cy - 16, (INK_DARK, INK_DARK), dither=False)
    eye_col = hex_rgba("#FFFFFF") if (is_atk and f == 5) else hex_rgba("#FFCF40")
    cv.rect(cx - 7, cy - 21, cx - 2, cy - 18, eye_col)
    cv.rect(cx + 2, cy - 21, cx + 7, cy - 18, eye_col)

    # Radiant Central Diamond Crystal Heart
    core_pts = [(cx, cy - 10), (cx + 11, cy + 3), (cx, cy + 16), (cx - 11, cy + 3)]
    cv.shaded_poly(core_pts, crys, dither=False, outline=gold[3])
    inner_pts = [(cx, cy - 5), (cx + 5, cy + 3), (cx, cy + 10), (cx - 5, cy + 3)]
    cv.poly(inner_pts, hex_rgba("#FFFFFF") if is_atk else crys[4])

    cv.outline(INK_DARK)
    cv.add_contact_shadow(48, 84, 30.0, 7.5, 115)
    cv.add_glow(cx, cy + 3, 20.0 if is_atk else 13.0, hex_rgba("#29D6FF"), 0.45 if is_atk else 0.25)


# ==============================================================================
# SECTOR 2 ENEMIES & BOSSES (Faithful to z2_enemies_5_raw.jpg & z2_bosses_raw.jpg)
# ==============================================================================


def draw_jade_crane(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 24x24 logical -> 48x48 (Origami pale-jade paper crane + vermilion silk ribbons)
    jade = make_ramp("#46756D", "#78A89E", "#B2D6CC", "#DCF2EA", "#F7FFFC")
    red = make_ramp("#66121A", "#A81E28", "#E0363C", "#FF6B66", "#FFB5AD")
    gold = make_ramp("#734E16", "#B88424", "#F0BF46", "#FFE88A", "#FFFBE0")
    bob = [0, -1, 0, 1, -1, 0][f]
    flap = [-4, -1, 3, 0, -5, 4][f]
    cx, cy = 12, 12 + bob

    # Trailing vermilion silk ribbons fluttering behind
    rib_y = [0, 1, 0, -1, -2, 2][f]
    cv.line(cx - 2, cy - 2, cx - 8, cy - 4 + rib_y, red[2], width=1)
    cv.line(cx - 8, cy - 4 + rib_y, cx - 10, cy - 6 - rib_y, red[3], width=1)
    cv.line(cx - 1, cy - 1, cx - 7, cy + 1 - rib_y, red[1], width=1)

    # Origami faceted back wing
    cv.shaded_poly(
        [(cx - 1, cy - 1), (cx + 7, cy - 7 + flap // 2), (cx + 4, cy + 1)],
        jade,
        dither=False,
        outline=jade[0],
    )
    # Tail diamond fold
    cv.shaded_poly([(cx - 2, cy + 1), (cx - 8, cy - 5), (cx - 5, cy + 3)], jade, dither=False, outline=jade[0])
    # Origami body & neck
    cv.shaded_poly([(cx - 4, cy + 2), (cx + 2, cy - 1), (cx + 4, cy + 4), (cx - 1, cy + 5)], jade, dither=False, outline=jade[0])
    # Front big sweeping folded wing
    cv.shaded_poly(
        [(cx - 1, cy + 1), (cx - 9, cy + 2 + flap), (cx + 1, cy + 6 + flap // 2)],
        jade,
        dither=False,
        outline=jade[0],
    )
    # Sharp neck, head, crimson eye & golden beak
    hx, hy = cx + (5 if is_atk else 4), cy - 3
    cv.shaded_poly([(cx + 1, cy + 1), (hx - 1, hy - 2), (hx + 2, hy + 1), (cx + 3, cy + 3)], jade, dither=False)
    cv.line(hx + 1, hy, hx + 6, hy + 2, gold[2], width=1)
    cv.px(hx + 5, hy + 2, gold[4])
    cv.px(hx, hy, hex_rgba("#FF2438"))

    cv.outline(INK_WARM)
    cv.add_contact_shadow(12, 21, 5.5, 1.6, 85)


def draw_censer_toad(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 28x28 logical -> 56x56 (Warty mossy jade toad + ornate bronze lotus incense censer)
    toad = make_ramp("#243628", "#3D5941", "#5E805E", "#8BB084", "#C2DBA8")
    belly = make_ramp("#6E6B52", "#9E9978", "#CCC7A3", "#EAE6C8", "#FCF9E8")
    bronze = make_ramp("#3B2816", "#694925", "#9C7338", "#CFA45A", "#F7DE99")
    hop = [0, 0, -1, 0, -2, 1][f]
    cx, cy = 14, 16 + hop

    # Squat muscular toad legs
    cv.shaded_ellip(cx - 7, cy + 4, 3.5, 3.0, toad, dither=False)
    cv.shaded_ellip(cx + 6, cy + 4, 3.2, 2.8, toad, dither=False)
    # Wide warty toad body
    cv.shaded_ellip(cx, cy + 1, 9.2, 6.2, toad, dither=True)
    # Pale throat pouch (inflates on attack!)
    cv.shaded_ellip(cx + 3, cy + 3, 4.8 + (1.2 if is_atk else 0.0), 3.0 + (0.8 if is_atk else 0.0), belly, dither=False)
    # Warty back bumps
    for wx, wy in [(-6, 1), (-4, 3), (-2, 0), (1, 2)]:
        cv.px(cx + wx, cy + wy, toad[3])
        cv.px(cx + wx, cy + wy + 1, toad[0])
    # Heavy-lidded golden toad eye & wide mouth
    cv.ellip(cx + 4, cy - 2, 2.2, 1.8, toad[2])
    cv.rect(cx + 4, cy - 2, cx + 5, cy - 1, hex_rgba("#FFCC44"))
    cv.px(cx + 5, cy - 2, INK_DARK)
    cv.line(cx + 1, cy + 2, cx + 8, cy + 2, toad[0])

    # Ornate Bronze Lotus Incense Censer strapped onto back!
    cn_y = cy - 7
    cv.shaded_ellip(cx - 1, cn_y + 2, 6.2, 3.8, bronze, dither=False, outline=INK_WARM)
    # Lotus petal crown around censer lid
    for px in (-5, -2, 1, 4):
        cv.shaded_poly(
            [(cx + px - 2, cn_y + 1), (cx + px, cn_y - 3), (cx + px + 2, cn_y + 1)],
            bronze,
            dither=False,
        )
    # Lid finial knob
    cv.ellip(cx - 1, cn_y - 4, 1.6, 1.6, bronze[4])
    # Glowing ember vents inside censer
    em = hex_rgba("#4CF8FF") if is_atk else hex_rgba("#FF7824")
    for vx in (-4, -1, 2):
        cv.px(cx + vx, cn_y + 1, em)
        cv.px(cx + vx, cn_y + 2, hex_rgba("#FFF5B8") if is_atk else hex_rgba("#FFBE42"))

    cv.outline(INK_WARM)
    # Rising incense smoke wisps (post-outline)
    sm_c = hex_rgba("#62FFF2", 210) if is_atk else hex_rgba("#D8F5EE", 170)
    sy_off = (f % 3)
    cv.px(cx - 2, cn_y - 6 - sy_off, sm_c)
    cv.px(cx, cn_y - 7 - sy_off, sm_c)
    if is_atk:
        cv.ellip(cx - 1, cn_y - 7, 2.2, 1.5, hex_rgba("#4CF8FF", 180))
    cv.add_contact_shadow(14, 24, 9.5, 2.6, 110)


def draw_stone_shishi(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 32x32 logical -> 64x64 (Carved sandstone guardian Shishi lion + cyan rune + jade orb)
    stone = make_ramp("#473322", "#755436", "#A87B50", "#D4A876", "#F5D9AE")
    mane = make_ramp("#362519", "#5E3F28", "#8C613D", "#BA8A5E", "#E6BC8E")
    jade = make_ramp("#124A3E", "#1F7A65", "#34B395", "#6EE3C5", "#CCFFF0")
    bob = [0, -1, 0, 1, -2, 0][f]
    lunge = 2 if (is_atk and f == 5) else 0
    cx, cy = 15 + lunge, 16 + bob

    # Curly carved stone tail
    cv.shaded_poly([(cx - 7, cy + 2), (cx - 12, cy - 3), (cx - 10, cy - 7), (cx - 6, cy - 2)], mane, dither=False)
    # Muscular lion haunch & legs
    cv.shaded_ellip(cx - 4, cy + 4, 6.2, 5.2, stone, dither=True)
    cv.shaded_rect(cx - 9, cy + 6, cx - 5, cy + 10, stone, dither=False)
    cv.shaded_rect(cx - 1, cy + 6, cx + 3, cy + 10, stone, dither=False)
    # Glowing cyan talisman seal on haunch!
    cv.rect(cx - 7, cy + 2, cx - 4, cy + 5, hex_rgba("#2EE6E6"))
    cv.px(cx - 6, cy + 3, hex_rgba("#FFFFFF"))

    # Curly guardian mane & fierce Shishi head
    cv.shaded_ellip(cx + 2, cy - 4, 7.6, 7.2, mane, dither=True)
    # Curly mane spirals
    for mx, my in [(-2, -9), (2, -10), (6, -8), (-4, -5), (-3, -1)]:
        cv.ellip(cx + mx, cy + my, 2.0, 1.8, mane[3])
    # Sculpted snout, roaring jaws, fangs & eyes
    cv.shaded_ellip(cx + 5, cy - 3, 4.8, 4.2, stone, dither=False)
    cv.rect(cx + 3, cy - 5, cx + 4, cy - 4, hex_rgba("#FFE478") if is_atk else hex_rgba("#FF9838"))
    cv.rect(cx + 7, cy - 5, cx + 8, cy - 4, hex_rgba("#FFE478") if is_atk else hex_rgba("#FF9838"))
    # Open roaring mouth
    cv.rect(cx + 4, cy - 1, cx + 9, cy + (2 if is_atk else 1), INK_DARK)
    cv.px(cx + 5, cy - 1, hex_rgba("#FFFFFF"))
    cv.px(cx + 8, cy - 1, hex_rgba("#FFFFFF"))
    # Brass neck collar & bell
    cv.line(cx - 1, cy + 2, cx + 6, cy + 2, hex_rgba("#E8AE32"), width=2)
    cv.ellip(cx + 4, cy + 4, 1.6, 1.6, hex_rgba("#FFD54F"))

    # Front paw resting on carved Jade Lattice Orb!
    ox, oy = cx + 8, cy + 8
    cv.shaded_ellip(ox, oy, 3.6, 3.6, jade, dither=False, spec=True)
    cv.px(ox - 1, oy, jade[0])
    cv.px(ox + 1, oy + 1, jade[0])
    cv.shaded_rect(cx + 4, cy + 4, cx + 9, cy + 7, stone, dither=False)

    cv.outline(INK_WARM)
    cv.add_contact_shadow(16, 27, 11.0, 3.0, 115)
    if is_atk:
        cv.add_glow(cx - 5, cy + 3, 6.0, hex_rgba("#2EE6E6"), 0.4)


def draw_temple_bell(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 28x28 logical -> 56x56 (Patinated antique bronze bell + vermilion tassels + glowing cyan runes)
    bronze = make_ramp("#262218", "#4A412C", "#786A46", "#AD9B68", "#E3D398")
    red = make_ramp("#590F16", "#991A22", "#D62D34", "#FA5E5E", "#FFA8A3")
    sway = [0, 1, 0, -1, -2, 2][f]
    cx, cy = 14 + sway, 14

    # Top suspension loop
    cv.ellip(cx, cy - 9, 2.6, 2.2, bronze[2])
    cv.ellip(cx, cy - 9, 1.1, 1.0, (0, 0, 0, 0))
    # Flaring heavy bronze temple bell body
    pts = [
        (cx - 5, cy - 7),
        (cx + 5, cy - 7),
        (cx + 8, cy + 3),
        (cx + 10, cy + 7),
        (cx, cy + 9),
        (cx - 10, cy + 7),
        (cx - 8, cy + 3),
    ]
    cv.shaded_poly(pts, bronze, dither=True)
    # Horizontal molded bell ribs
    cv.line(cx - 6, cy - 3, cx + 6, cy - 3, bronze[4])
    cv.line(cx - 8, cy + 4, cx + 8, cy + 4, bronze[4])
    cv.line(cx - 9, cy + 6, cx + 9, cy + 6, bronze[0])
    # Clapper underneath
    cv.ellip(cx - sway, cy + 9, 2.0, 1.6, bronze[1])

    # Embossed glowing cyan ancient seal-script runes!
    rc = hex_rgba("#FFFFFF") if (is_atk and f == 5) else hex_rgba("#4BF2E6")
    for rx in (-5, -2, 2, 5):
        cv.line(cx + rx, cy - 1, cx + rx, cy + 2, rc)
        cv.px(cx + rx + (1 if rx < 0 else -1), cy, rc)

    # Vermilion silk knot & twin swinging tassels
    cv.line(cx - 2, cy - 8, cx - 9, cy - 2 + sway, red[2], width=2)
    cv.line(cx + 2, cy - 8, cx + 9, cy - 2 - sway, red[2], width=2)
    cv.shaded_rect(cx - 11, cy - 1 + sway, cx - 8, cy + 3 + sway, red, dither=False)
    cv.shaded_rect(cx + 8, cy - 1 - sway, cx + 11, cy + 3 - sway, red, dither=False)

    cv.outline(INK_WARM)
    cv.add_contact_shadow(14, 25, 8.0, 2.4, 105)
    if is_atk:
        cv.add_glow(cx, cy + 1, 9.0, hex_rgba("#4BF2E6"), 0.45)


def draw_armored_koi(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 24x24 logical -> 48x48 (Iron-plated obsidian & crimson-finned ferocious armored koi)
    armor = make_ramp("#181A22", "#2F3340", "#52586B", "#858DA6", "#C8D0E6")
    fin = make_ramp("#5E1212", "#A3221C", "#E04432", "#FF7B54", "#FFC49C")
    wig = [0, 1, 0, -1, 2, -2][f]
    cx, cy = 12, 12

    # Sweeping crimson tail fin (whips side to side!)
    cv.shaded_poly(
        [(cx - 5, cy - 2), (cx - 10, cy - 7 + wig), (cx - 8, cy - 1 + wig), (cx - 11, cy + 4 + wig), (cx - 4, cy + 2)],
        fin,
        dither=False,
    )
    # Side pectoral fins
    cv.shaded_poly([(cx - 1, cy - 4), (cx - 4, cy - 9), (cx + 2, cy - 6)], fin, dither=False)
    cv.shaded_poly([(cx - 1, cy + 4), (cx - 4, cy + 9), (cx + 2, cy + 6)], fin, dither=False)

    # Curved iron-scaled koi body
    cv.shaded_ellip(cx, cy, 7.6, 4.8, armor, dither=True)
    # Overlapping scale plates + red-tipped dorsal spines
    for sx in (-4, -1, 2):
        cv.line(cx + sx, cy - 3, cx + sx - 1, cy + 3, armor[0])
        cv.px(cx + sx, cy - 4, fin[3])
    # Armored angular fish head, ruby eyes & whisker barbels
    cv.shaded_poly([(cx + 3, cy - 4), (cx + 10, cy), (cx + 3, cy + 4)], armor, dither=False)
    ec = hex_rgba("#FFF275") if is_atk else hex_rgba("#FF2438")
    cv.rect(cx + 5, cy - 2, cx + 6, cy - 1, ec)
    cv.rect(cx + 5, cy + 1, cx + 6, cy + 2, ec)
    # Flowing koi whisker barbels
    cv.line(cx + 9, cy - 1, cx + 11, cy - 4 + wig, armor[3])
    cv.line(cx + 9, cy + 1, cx + 11, cy + 4 - wig, armor[3])

    cv.outline(INK_DARK)
    cv.add_contact_shadow(12, 20, 7.0, 2.0, 95)
    if is_atk:
        cv.add_glow(cx + 6, cy, 5.5, hex_rgba("#FF3B30"), 0.4)


def draw_basalt_snapper(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 64x64 logical -> 128x128 Mini-Boss Xuanwu (Top-down stone dragon-turtle with shrine on shell!)
    shell = make_ramp("#262D24", "#414D3C", "#66755B", "#94A383", "#C7D4B4")
    skin = make_ramp("#242A24", "#3E473D", "#5E6B5B", "#889682", "#BAC7B2")
    roof = make_ramp("#2E3836", "#4B5955", "#73857E", "#A3B5AD", "#D9E8E1")
    gold = make_ramp("#664414", "#A37020", "#DBA236", "#FFD766", "#FFF7BF")
    pearl = make_ramp("#0C5B70", "#1799B5", "#36E8FF", "#9EFAFF", "#FFFFFF")
    step = [0, 1, 0, -1, 2, -1][f]
    snap = 4 if (is_atk and f == 5) else (-2 if is_atk else 0)
    cx, cy = 30, 32

    # Four sturdy clawed turtle flippers (top-down like z2_bosses_raw.jpg!)
    flipper_coords = [
        (cx - 14, cy - 14, -1, -1),
        (cx + 10, cy - 16, 1, -1),
        (cx - 14, cy + 14, -1, 1),
        (cx + 10, cy + 16, 1, 1),
    ]
    for fx, fy, sx, sy in flipper_coords:
        dy = step * sy
        cv.shaded_ellip(fx, fy + dy, 7.5, 5.2, skin, dither=True)
        # Stone claws
        for k in (-2, 0, 2):
            cv.px(fx + sx * 6 + k, fy + dy + sy * 4, gold[3])

    # Tail with glowing Aqua Spirit Pearl (left side, facing right like z2_bosses_raw.jpg!)
    tx = cx - 22
    cv.shaded_poly([(cx - 16, cy - 4), (tx - 6, cy), (cx - 16, cy + 4)], skin, dither=False)
    cv.shaded_ellip(tx, cy, 4.2, 3.8, pearl, dither=False, spec=True)

    # Dragon-tortoise head extending right (snaps forward on attack!)
    hx = cx + 22 + snap
    cv.shaded_poly(
        [(cx + 14, cy - 5), (hx + 6, cy - 3), (hx + 8, cy + 1), (hx + 4, cy + 5), (cx + 14, cy + 5)],
        skin,
        dither=True,
    )
    # Horn crests & blazing amber eye
    cv.line(hx - 4, cy - 4, hx - 7, cy - 8, skin[3], width=2)
    cv.line(hx - 4, cy + 4, hx - 7, cy + 8, skin[3], width=2)
    cv.rect(hx + 1, cy - 3, hx + 3, cy - 2, hex_rgba("#FF9E26") if not is_atk else hex_rgba("#FFFFFF"))
    cv.rect(hx + 1, cy + 2, hx + 3, cy + 3, hex_rgba("#FF9E26") if not is_atk else hex_rgba("#FFFFFF"))

    # Massive Hexagonal Carved Stone Turtle Shell
    cv.shaded_ellip(cx, cy, 19.5, 17.5, shell, dither=True)
    # Hexagonal scute plate seams
    for a_i in range(6):
        a = a_i * (math.pi / 3.0)
        x1 = int(round(cx + math.cos(a) * 18.0))
        y1 = int(round(cy + math.sin(a) * 16.0))
        cv.line(cx, cy, x1, y1, shell[0])
    cv.ellip(cx, cy, 13.5, 12.0, shell[2], outline=shell[0])

    # Miniature Jiangnan Stone Shrine Pavilion perched directly on top of the shell!
    cv.shaded_rect(cx - 8, cy - 4, cx + 8, cy + 6, roof, dither=False, outline=INK_WARM)
    # Little wooden pillars & warm lantern glow inside shrine door
    cv.rect(cx - 5, cy, cx + 5, cy + 5, hex_rgba("#4A2C1D"))
    cv.rect(cx - 2, cy + 1, cx + 2, cy + 5, hex_rgba("#FFBF47") if is_atk else hex_rgba("#C77B32"))
    # Upturned Chinese pavilion tile roof!
    cv.shaded_poly(
        [(cx - 11, cy - 1), (cx - 8, cy - 8), (cx + 8, cy - 8), (cx + 11, cy - 1)],
        roof,
        dither=False,
        outline=INK_WARM,
    )
    cv.line(cx - 7, cy - 8, cx + 7, cy - 8, gold[3], width=2)
    # Miniature stone steps leading down front of shell
    cv.shaded_rect(cx - 3, cy + 6, cx + 3, cy + 10, shell, dither=False)
    cv.line(cx - 3, cy + 8, cx + 3, cy + 8, INK_WARM)

    cv.outline(INK_WARM)
    cv.add_contact_shadow(30, 52, 22.0, 5.0, 115)
    cv.add_glow(tx, cy, 9.0 if is_atk else 6.0, hex_rgba("#36E8FF"), 0.45)


def draw_leviathan_head(cv: PixelCanvas, f: int, is_atk: bool) -> None:
    # 96x96 logical -> 192x192 Sector 2 Boss Ao-Run (Top-down Jade River Dragon Head facing right!)
    jade = make_ramp("#12453C", "#1F7363", "#36AB92", "#75DEBF", "#CCFCEB")
    gold = make_ramp("#6E4210", "#B06E1A", "#E8A62E", "#FFD966", "#FFF8C4")
    coral = make_ramp("#662018", "#A83B28", "#E36646", "#FF9E75", "#FFD9C2")
    sway = [0, 2, 0, -2, 0, 0][f]
    jaw = 3 if (is_atk and f == 5) else (1 if is_atk else 0)
    cx, cy = 46, 48

    # Neck collar base (left side connecting to body segments)
    cv.shaded_rect(cx - 32, cy - 16, cx - 24, cy + 16, gold, vertical=False, dither=False, outline=INK_WARM)
    cv.shaded_ellip(cx - 16, cy, 18.0, 17.0, jade, dither=True)

    # Flowing jade mane fins radiating outward top & bottom
    for s in (-1, 1):
        cv.shaded_poly(
            [
                (cx - 22, cy + s * 14),
                (cx - 28, cy + s * (25 + sway * s)),
                (cx - 12, cy + s * 22),
                (cx - 4, cy + s * (27 - sway * s)),
                (cx + 8, cy + s * 19),
                (cx + 14, cy + s * 12),
            ],
            jade,
            dither=True,
            outline=INK_WARM,
        )

    # Long sculpted jade dragon head & snout extending right
    head_pts = [
        (cx - 18, cy - 14),
        (cx + 10, cy - 15 - jaw),
        (cx + 30, cy - 9 - jaw),
        (cx + 36, cy - 4),
        (cx + 36, cy + 4),
        (cx + 30, cy + 9 + jaw),
        (cx + 10, cy + 15 + jaw),
        (cx - 18, cy + 14),
    ]
    cv.shaded_poly(head_pts, jade, dither=True, outline=INK_WARM)

    # Overlapping jade diamond scales along forehead & nose ridge
    for sx in range(cx - 12, cx + 26, 7):
        cv.shaded_poly([(sx, cy - 5), (sx + 4, cy), (sx, cy + 5), (sx - 4, cy)], jade, dither=False, outline=jade[0])

    # Branching Golden Dragon Antlers sweeping back-up and back-down!
    for s in (-1, 1):
        cv.line(cx - 4, cy + s * 10, cx - 22, cy + s * 22, gold[2], width=4)
        cv.line(cx - 4, cy + s * 10, cx - 22, cy + s * 22, gold[4], width=1)
        cv.line(cx - 12, cy + s * 15, cx - 18, cy + s * 29, gold[3], width=3)
        cv.line(cx - 16, cy + s * 19, cx - 30, cy + s * 25, gold[2], width=3)

    # Coral-orange dorsal spine ridge running down center of head
    for sx in range(cx - 24, cx + 4, 8):
        cv.shaded_poly([(sx, cy - 3), (sx + 7, cy), (sx, cy + 3)], coral, dither=False, outline=INK_WARM)

    # Blazing Amber-Crimson Dragon Eyes & Golden Eyebrow Ridges
    for s in (-1, 1):
        ey = cy + s * 9
        cv.shaded_poly([(cx + 6, ey - s * 2), (cx + 18, ey + s * 2), (cx + 12, ey + s * 4)], gold, dither=False)
        cv.ellip(cx + 14, ey, 3.6, 2.6, hex_rgba("#FF2E24") if is_atk else hex_rgba("#E04819"))
        cv.ellip(cx + 15, ey, 1.8, 1.6, hex_rgba("#FFF5A6"))

    # Snout nostrils & flowing golden whiskers!
    cv.px(cx + 31, cy - 4, INK_DARK)
    cv.px(cx + 31, cy + 4, INK_DARK)
    for s in (-1, 1):
        wy = cy + s * 10
        cv.line(cx + 28, wy, cx + 16, wy + s * (16 + sway), gold[3], width=2)
        cv.line(cx + 16, wy + s * (16 + sway), cx - 4, wy + s * (22 - sway), gold[2], width=1)

    cv.outline(INK_WARM)
    if is_atk:
        cv.add_glow(cx + 34, cy, 16.0, hex_rgba("#38F8FF"), 0.5)


def draw_leviathan_segment(cv: PixelCanvas, f: int, _is_atk: bool) -> None:
    # 48x48 logical -> 96x96
    jade = make_ramp("#12453C", "#1F7363", "#36AB92", "#75DEBF", "#CCFCEB")
    coral = make_ramp("#662018", "#A83B28", "#E36646", "#FF9E75", "#FFD9C2")
    gold = make_ramp("#6E4210", "#B06E1A", "#E8A62E", "#FFD966", "#FFF8C4")
    cx, cy = 24, 24
    fin_w = 2 if f == 1 else 0

    # Side aqua pectoral fins
    for s in (-1, 1):
        cv.shaded_poly(
            [(cx - 8, cy + s * 10), (cx + 2, cy + s * (20 + fin_w)), (cx + 8, cy + s * 11)],
            jade,
            dither=False,
            outline=INK_WARM,
        )
    # Cylindrical armored jade dragon body segment
    cv.shaded_rect(cx - 15, cy - 11, cx + 15, cy + 11, jade, vertical=True, dither=True)
    # Overlapping scale grid + golden rim bands
    for sx in range(cx - 12, cx + 13, 6):
        cv.line(sx, cy - 11, sx, cy + 11, jade[0])
        cv.px(sx + 2, cy - 5, gold[2])
        cv.px(sx + 2, cy + 5, gold[2])
    # Coral dorsal spine ridge down center
    cv.shaded_rect(cx - 16, cy - 2, cx + 16, cy + 2, coral, vertical=True, dither=False, outline=INK_WARM)
    cv.outline(INK_WARM)


def draw_leviathan_tail(cv: PixelCanvas, f: int, _is_atk: bool) -> None:
    # 48x48 logical -> 96x96
    jade = make_ramp("#12453C", "#1F7363", "#36AB92", "#75DEBF", "#CCFCEB")
    pearl = make_ramp("#0C5B70", "#1799B5", "#36E8FF", "#9EFAFF", "#FFFFFF")
    cx, cy = 24, 24
    flare = 2 if f == 1 else 0

    # Flaring translucent jade-aqua mermaid/dragon tail fin pointing right
    pts = [
        (cx - 14, cy),
        (cx - 4, cy - 15 - flare),
        (cx + 12, cy - 18 - flare),
        (cx + 8, cy - 7),
        (cx + 18, cy),
        (cx + 8, cy + 7),
        (cx + 12, cy + 18 + flare),
        (cx - 4, cy + 15 + flare),
    ]
    cv.shaded_poly(pts, jade, dither=True, outline=INK_WARM)
    # Fin ray lines
    for ry in (-12, -5, 0, 5, 12):
        cv.line(cx - 4, cy, cx + 12, cy + ry, jade[0])
    # Blazing luminous Spirit Pearl core!
    cv.shaded_ellip(cx - 7, cy, 7.2, 7.2, pearl, dither=False, spec=True, outline=INK_WARM)
    cv.ellip(cx - 9, cy - 2, 2.2, 2.2, hex_rgba("#FFFFFF"))
    cv.outline(INK_WARM)
    cv.add_glow(cx - 7, cy, 13.0 if f == 1 else 10.0, hex_rgba("#38F8FF"), 0.5)


def generate_all_enemies() -> None:
    S1_DIR.mkdir(parents=True, exist_ok=True)
    S2_DIR.mkdir(parents=True, exist_ok=True)

    s1_specs = [
        ("shadow_bat", 48, 48, 2, 6, draw_shadow_bat),
        ("shield_slime", 64, 64, 2, 6, draw_shield_slime),
        ("rune_totem", 56, 56, 2, 6, draw_rune_totem),
        ("lantern_eye", 48, 48, 2, 6, draw_lantern_eye),
        ("puffer_shroom", 48, 48, 2, 6, draw_puffer_shroom),
        ("royal_slime", 128, 128, 2, 6, draw_royal_slime),
        ("crystal_warden", 192, 192, 2, 6, draw_crystal_warden),
    ]
    s2_specs = [
        ("jade_crane", 48, 48, 2, 6, draw_jade_crane),
        ("censer_toad", 56, 56, 2, 6, draw_censer_toad),
        ("stone_shishi", 64, 64, 2, 6, draw_stone_shishi),
        ("temple_bell", 56, 56, 2, 6, draw_temple_bell),
        ("armored_koi", 48, 48, 2, 6, draw_armored_koi),
        ("basalt_snapper", 128, 128, 2, 6, draw_basalt_snapper),
        ("leviathan_sluice", 192, 192, 2, 6, draw_leviathan_head),
        ("leviathan_segment", 96, 96, 2, 2, draw_leviathan_segment),
        ("leviathan_tail_core", 96, 96, 2, 2, draw_leviathan_tail),
    ]

    preview_s1: List[Tuple[str, Image.Image]] = []
    for name, fw, fh, sc, nf, fn in s1_specs:
        strip = _build_strip(fw, fh, sc, nf, fn)
        strip.save(S1_DIR / f"{name}.png")
        preview_s1.append((f"{name} idle", strip.crop((0, 0, fw, fh))))
        preview_s1.append((f"{name} atk", strip.crop((fw * (nf - 1), 0, fw * nf, fh))))
        print(f"Generated S1 {name}.png ({strip.size})")

    preview_s2: List[Tuple[str, Image.Image]] = []
    for name, fw, fh, sc, nf, fn in s2_specs:
        strip = _build_strip(fw, fh, sc, nf, fn)
        strip.save(S2_DIR / f"{name}.png")
        preview_s2.append((f"{name} idle", strip.crop((0, 0, fw, fh))))
        preview_s2.append((f"{name} atk", strip.crop((fw * (nf - 1), 0, fw * nf, fh))))
        print(f"Generated S2 {name}.png ({strip.size})")

    out_dir = Path(os.environ.get("PREVIEW_OUT_DIR", str(ROOT / "tools" / "art_gen" / "previews")))
    out_dir.mkdir(parents=True, exist_ok=True)
    make_contact_sheet(preview_s1, cols=4, pad=10, scale=1).save(out_dir / "enemies_s1_preview.png")
    make_contact_sheet(preview_s2, cols=4, pad=10, scale=1).save(out_dir / "enemies_s2_preview.png")
    print("Saved enemy & boss contact sheets.")


if __name__ == "__main__":
    generate_all_enemies()
