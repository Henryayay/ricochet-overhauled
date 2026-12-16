"""
Generate all 4 playable/roster heroes (kip/Vael, bramble/Torin, vesper/Vesper, volt/Marrow)
in crisp 2D top-down 3/4 Soul Knight chibi pixel art using Python Pillow.

Outputs:
  assets/heroes/sheets/<id>_sheet.png      (640x320: 10 frames x 5 dir rows @ 64x64)
  assets/heroes/portraits/<id>_portrait.png (640x80: 8 frames @ 80x80)
  scratch preview contact sheet for visual verification.
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path
from typing import Dict, Tuple

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixel_kit import (
    INK_DARK,
    PixelCanvas,
    RGBA,
    hex_rgba,
    make_contact_sheet,
    make_ramp,
)

ROOT = Path(__file__).resolve().parents[2]
SHEET_DIR = ROOT / "assets" / "heroes" / "sheets"
PORTRAIT_DIR = ROOT / "assets" / "heroes" / "portraits"

HERO_DIR_ROWS = ["e", "s", "n", "se", "ne"]

# Color palettes crafted for bold Soul Knight contrast & readability
PALETTES: Dict[str, Dict[str, object]] = {
    "kip": {
        "hood": make_ramp("#171B2C", "#252D46", "#374466", "#546894", "#86A0CC"),
        "cloak": make_ramp("#141928", "#202A42", "#2F3D5E", "#485E8A", "#7894C4"),
        "scarf": make_ramp("#0C4E63", "#117B96", "#1BB5CC", "#4CEBFF", "#C4FFFF"),
        "metal": make_ramp("#383E4E", "#5A6275", "#8B95AB", "#C4CEE0", "#F4F8FF"),
        "gold": make_ramp("#664112", "#A36B1C", "#DC9B2B", "#FFCB4F", "#FFF4B0"),
        "boot": make_ramp("#211618", "#3D2622", "#5C392E", "#805340", "#A8745B"),
        "skin": make_ramp("#10101A", "#161624", "#1C1C2E", "#24243A", "#2E2E4A"),  # Shadowed hood face
        "eye": hex_rgba("#4CF8FF"),
        "eye_hi": hex_rgba("#FFFFFF"),
        "glow": hex_rgba("#22DBFF"),
    },
    "bramble": {
        "helm": make_ramp("#2B2630", "#4A4352", "#756D80", "#A8A0B5", "#E4DFF0"),
        "plume": make_ramp("#5E0E18", "#9E1828", "#DE2F3E", "#FF6368", "#FFB8AE"),
        "armor": make_ramp("#4F111A", "#8A1E2B", "#C8323B", "#F05B4F", "#FFA38C"),
        "gold": make_ramp("#633B10", "#9E6318", "#D99426", "#FFC94A", "#FFF2AD"),
        "boot": make_ramp("#241918", "#422E2A", "#63463E", "#8A6558", "#B38B7B"),
        "skin": make_ramp("#8C4D36", "#B86E4E", "#DF976E", "#F5BE95", "#FFE0C2"),
        "beard": make_ramp("#6B3314", "#A6531E", "#D97C2E", "#F7AD4A", "#FFE08C"),
        "eye": hex_rgba("#FFF2A0"),
        "eye_hi": hex_rgba("#FFFFFF"),
        "glow": hex_rgba("#FF7A26"),
    },
    "vesper": {
        "hair": make_ramp("#260C30", "#4D195E", "#7D2C94", "#B54CD1", "#EB9BFF"),
        "cloak": make_ramp("#36091A", "#66122E", "#A31E46", "#D93863", "#FF7898"),
        "tunic": make_ramp("#171324", "#27203B", "#3B3159", "#594C82", "#887AB5"),
        "gold": make_ramp("#6E4414", "#AD711E", "#E6A532", "#FFD45C", "#FFF6BD"),
        "boot": make_ramp("#181120", "#2E223D", "#493761", "#6C548A", "#967BB8"),
        "skin": make_ramp("#8A7A96", "#B09FBD", "#D2C4DE", "#EAE0F2", "#FAF5FF"),
        "eye": hex_rgba("#FF3B7F"),
        "eye_hi": hex_rgba("#FFD6E8"),
        "glow": hex_rgba("#B34FFF"),
    },
    "volt": {
        "helm": make_ramp("#242E3D", "#3B4B61", "#5E7491", "#8FA8C7", "#CFE2F7"),
        "gold": make_ramp("#694110", "#A86E1A", "#E3A02B", "#FFD052", "#FFF6B8"),
        "armor": make_ramp("#1E2836", "#324359", "#4F6785", "#7B96B8", "#B4CCE8"),
        "coil": make_ramp("#0C4C52", "#148085", "#1EC2BE", "#57F5EC", "#CCFFFC"),
        "boot": make_ramp("#1E2430", "#333D4F", "#4E5D75", "#7589A6", "#A7BBD6"),
        "skin": make_ramp("#0B0C14", "#0E101A", "#121522", "#171B2B", "#1E2438"),
        "eye": hex_rgba("#38F6FF"),
        "eye_hi": hex_rgba("#E0FFFF"),
        "glow": hex_rgba("#2AF0E0"),
    },
}


def _draw_weapon(
    cv: PixelCanvas,
    hero_id: String,
    wx: int,
    wy: int,
    dkey: str,
    state: str,
    phase: int,
    pal: Dict[str, object],
    large: bool = False,
) -> None:
    """Draw iconic Soul Knight side-held weapon with charge & fire muzzle glow."""
    is_fire = state == "fire"
    is_ready = state == "ready"
    glow_col: RGBA = pal["glow"]  # type: ignore[assignment]
    gold = pal["gold"]  # type: ignore[assignment]
    metal = pal.get("metal", pal.get("helm", gold))  # type: ignore[assignment]

    # Pointing direction vector for weapon barrel/blade
    dx, dy = 1, 0
    if dkey == "s":
        dx, dy = 1, 0
    elif dkey == "n":
        dx, dy = 1, -1
    elif dkey == "se":
        dx, dy = 1, 1
    elif dkey == "ne":
        dx, dy = 1, -1

    kick = -2 if (is_fire and phase == 0) else 0
    wx += kick * dx
    if is_ready:
        wy -= 2

    if hero_id == "kip":
        # Sleek Runed Rail-Lance / Crossbow with cyan glowing rail
        length = 11 if large else 9
        # Stock & rail body
        cv.rect(wx - 2, wy - 1, wx + length - 3, wy + 1, metal[1])
        cv.line(wx - 1, wy - 1, wx + length - 2, wy - 1, metal[3])
        # Glowing energy core rail
        core_c = hex_rgba("#FFFFFF") if (is_fire or is_ready) else hex_rgba("#32F5FF")
        cv.line(wx, wy, wx + length - 1, wy, core_c)
        # Crossbow prod arms near muzzle
        mx = wx + length - 3
        cv.line(mx, wy - 3, mx + 2, wy - 1, gold[2])
        cv.line(mx, wy + 3, mx + 2, wy + 1, gold[2])
        cv.px(mx, wy - 3, gold[4])
        cv.px(mx, wy + 3, gold[4])
        if is_ready or (phase % 2 == 0):
            cv.px(wx + length, wy, hex_rgba("#B8FFFF"))

    elif hero_id == "bramble":
        # Chunky brass-bell Cinder Blunderbuss cannon
        length = 10 if large else 8
        cv.rect(wx - 3, wy, wx, wy + 2, hex_rgba("#7A4626"))
        cv.px(wx - 2, wy, hex_rgba("#A8663B"))
        cv.rect(wx, wy - 2, wx + length - 3, wy + 1, metal[1])
        cv.line(wx, wy - 2, wx + length - 3, wy - 2, metal[3])
        mx = wx + length - 2
        cv.rect(mx, wy - 3, mx + 2, wy + 2, gold[2])
        cv.line(mx, wy - 3, mx + 2, wy - 3, gold[4])
        cv.line(mx + 2, wy - 2, mx + 2, wy + 1, hex_rgba("#FF6424"))
        if is_ready or phase == 1:
            cv.px(mx + 3, wy - 1, hex_rgba("#FFA838"))

    elif hero_id == "vesper":
        # Glowing Obsidian Chakram crescent blade
        cx, cy = wx + 3, wy
        r = 3.8 if large else 3.0
        cv.ellip(cx, cy, r, r, hex_rgba("#4A1E6B"))
        cv.ellip(cx, cy, r - 0.8, r - 0.8, hex_rgba("#D166FF"))
        cv.ellip(cx, cy, r - 2.0, r - 2.0, (0, 0, 0, 0))
        cv.px(int(cx + r), cy, hex_rgba("#FFFFFF"))
        cv.px(cx, int(cy - r), hex_rgba("#FFE0FF"))

    else:
        # Marrow (volt): Golden Storm Pylon Staff with crackling cyan crystal
        sx = wx + 3
        cv.line(sx, wy - 7, sx, wy + 4, gold[1])
        cv.line(sx - 1, wy - 6, sx - 1, wy + 3, gold[3])
        cv.rect(sx - 2, wy - 8, sx + 2, wy - 7, gold[2])
        cv.px(sx - 2, wy - 9, gold[4])
        cv.px(sx + 2, wy - 9, gold[4])
        cv.rect(sx - 1, wy - 10, sx + 1, wy - 8, hex_rgba("#2AF0E0"))
        cv.px(sx, wy - 10, hex_rgba("#FFFFFF"))


def _draw_weapon_vfx_post(
    cv: PixelCanvas,
    hero_id: str,
    wx: int,
    wy: int,
    state: str,
    phase: int,
    pal: Dict[str, object],
    large: bool = False,
) -> None:
    """Crisp un-outlined pixel muzzle bursts & energy sparkles drawn AFTER silhouette ink."""
    if state not in ("fire", "ready"):
        return
    big = (state == "fire" and phase == 0)
    if hero_id == "kip":
        tx = wx + (12 if large else 10)
        r = 3 if big else 2
        cv.line(tx - r, wy, tx + r + 1, wy, hex_rgba("#4CF8FF"))
        cv.line(tx, wy - r, tx, wy + r, hex_rgba("#4CF8FF"))
        cv.rect(tx - 1, wy - 1, tx + 1, wy + 1, hex_rgba("#FFFFFF"))
        if big:
            cv.px(tx + r + 2, wy - 2, hex_rgba("#B8FFFF"))
            cv.px(tx + r + 2, wy + 2, hex_rgba("#B8FFFF"))
    elif hero_id == "bramble":
        tx = wx + (12 if large else 10)
        r = 3 if big else 2
        cv.line(tx - 1, wy - r, tx + r, wy - 1, hex_rgba("#FF6A1A"))
        cv.line(tx - 1, wy + r - 1, tx + r, wy - 1, hex_rgba("#FF6A1A"))
        cv.rect(tx - 1, wy - 2, tx + 1, wy, hex_rgba("#FFD94A"))
        cv.px(tx, wy - 1, hex_rgba("#FFFFFF"))
        if big:
            cv.px(tx + r + 1, wy - 3, hex_rgba("#FFA838"))
            cv.px(tx + r + 1, wy + 1, hex_rgba("#FF5420"))
    elif hero_id == "vesper":
        tx, ty = wx + 4, wy
        cv.line(tx - 4, ty - 2, tx + 4, ty + 2, hex_rgba("#FF5CA8"))
        cv.line(tx - 3, ty + 3, tx + 4, ty - 3, hex_rgba("#E08CFF"))
        cv.px(tx + 4, ty - 3, hex_rgba("#FFFFFF"))
        cv.px(tx - 4, ty - 2, hex_rgba("#FFFFFF"))
    else:
        sx, sy = wx + 3, wy - 9
        cv.line(sx - 4, sy - 1, sx - 2, sy - 3, hex_rgba("#62FFFF"))
        cv.line(sx + 2, sy - 3, sx + 4, sy, hex_rgba("#62FFFF"))
        cv.line(sx, sy - 4, sx + 1, sy - 2, hex_rgba("#FFFFFF"))
        cv.px(sx - 4, sy + 1, hex_rgba("#FFF280"))
        cv.px(sx + 4, sy - 2, hex_rgba("#FFF280"))


def draw_soul_knight_hero(
    hero_id: str,
    canvas_sz: int,
    dkey: str,
    state: str,
    phase: int,
    is_portrait: bool = False,
) -> PixelCanvas:
    """
    Draw a single logical pixel-art Soul Knight chibi hero frame (32x32 combat or 40x40 portrait).
    Will be upscaled 2x NEAREST into 64x64 or 80x80 sheets.
    """
    pal = PALETTES[hero_id]
    cv = PixelCanvas(canvas_sz, canvas_sz)
    cx = canvas_sz // 2
    base_y = canvas_sz - (6 if is_portrait else 4)

    # Frame motion offsets (Soul Knight lively squash, bounce, stride, flutter)
    bob = 0
    lean_x = 0
    stride = 0
    blink = False
    squish_x = 0
    squish_y = 0
    cape_wave = 0

    if state == "idle":
        bob = [0, 1, 1, 0, 0, -1][phase % 6]
        cape_wave = [0, 1, 2, 1, 0, -1][phase % 6]
        blink = (phase == 2) and is_portrait
    elif state == "ready":
        bob = -1 if phase == 0 else 0
        cape_wave = 2 if phase == 0 else 1
    elif state == "dash":
        bob = [-1, 0, -1][phase % 3]
        lean_x = 2 if dkey in ("e", "se", "ne") else 0
        stride = [-2, 0, 2][phase % 3]
        cape_wave = 2 + (phase % 2)
    elif state == "squish":
        squish_x = 2
        squish_y = 2
        bob = 2
    elif state == "fire":
        lean_x = -2 if phase == 0 else -1
        bob = 1 if phase == 0 else 0
        cape_wave = 2

    # Body anchor
    body_cx = cx + lean_x
    feet_y = base_y
    torso_y = feet_y - 6 + bob + squish_y
    head_y = torso_y - 8 + (1 if squish_y else 0)

    facing_back = dkey in ("n", "ne")
    facing_side = dkey in ("e", "se", "ne")
    eye_shift = 2 if dkey in ("e", "se") else (0 if dkey == "s" else 0)

    # 1. Back Accessories / Flowing Cape / Furnace Pack (drawn behind torso when front/side)
    if not facing_back:
        if hero_id == "kip":
            # Flowing dark-indigo + cyan-lined sniper cloak trailing behind
            cloak = pal["cloak"]  # type: ignore[index]
            scarf = pal["scarf"]  # type: ignore[index]
            tail_dir = -1 if facing_side else 0
            pts = [
                (body_cx - 6 + tail_dir * 2, torso_y - 2),
                (body_cx + 5, torso_y - 2),
                (body_cx + 6 - tail_dir * 1, feet_y - 1),
                (body_cx - 8 + tail_dir * (3 + cape_wave), feet_y - 1 - (cape_wave // 2)),
            ]
            cv.shaded_poly(pts, cloak, dither=False)
            # Trailing bright cyan scarf ribbon
            if facing_side:
                cv.line(body_cx - 5, torso_y - 2, body_cx - 9 - cape_wave, torso_y - 1 + (phase % 2), scarf[2], width=2)
                cv.px(body_cx - 9 - cape_wave, torso_y - 1, scarf[4])
        elif hero_id == "bramble":
            # Glowing ember furnace tank on back
            if facing_side:
                bx = body_cx - 7
                cv.shaded_rect(bx - 2, torso_y - 4, bx + 1, torso_y + 2, pal["gold"], dither=False)  # type: ignore[arg-type]
                # Animated fire plume out of chimney!
                fy = torso_y - 6 - (phase % 2)
                cv.ellip(bx - 1, fy, 1.8, 2.5, hex_rgba("#FF6A1A"))
                cv.px(bx - 1, fy, hex_rgba("#FFF5A6"))
        elif hero_id == "vesper":
            # High-collared flowing crimson vampire cloak
            cloak = pal["cloak"]  # type: ignore[index]
            pts = [
                (body_cx - 7, torso_y - 3),
                (body_cx + 7, torso_y - 3),
                (body_cx + 8 + (1 if not facing_side else 0), feet_y),
                (body_cx - 9 - cape_wave, feet_y),
            ]
            cv.shaded_poly(pts, cloak, dither=False)
        elif hero_id == "volt":
            # Cyan storm battery tank on back (homage to Soul Knight Engineer/Robot!)
            if facing_side:
                bx = body_cx - 7
                cv.shaded_rect(bx - 2, torso_y - 5, bx + 1, torso_y + 2, pal["coil"], dither=False)  # type: ignore[arg-type]
                cv.rect(bx - 2, torso_y - 6, bx + 1, torso_y - 5, pal["gold"][2])  # type: ignore[index]
                cv.px(bx - 1, torso_y - 3 + (phase % 2), hex_rgba("#FFFFFF"))

    # 2. Stubby Soul Knight Chibi Legs & Boots
    boot = pal["boot"]  # type: ignore[index]
    l_leg_x = body_cx - 4 + (stride if facing_side else 0)
    r_leg_x = body_cx + 2 - (stride if facing_side else 0)
    l_leg_y = feet_y - 3 - (1 if (state == "dash" and phase == 0) else 0)
    r_leg_y = feet_y - 3 - (1 if (state == "dash" and phase == 2) else 0)
    cv.shaded_rect(l_leg_x, l_leg_y, l_leg_x + 3, feet_y, boot, dither=False)
    cv.shaded_rect(r_leg_x, r_leg_y, r_leg_x + 3, feet_y, boot, dither=False)
    cv.px(l_leg_x + 1, l_leg_y, boot[3])
    cv.px(r_leg_x + 1, r_leg_y, boot[3])

    # 3. Compact Chunky Chibi Torso
    tw = 6 + squish_x
    if hero_id == "kip":
        cv.shaded_rect(body_cx - tw, torso_y - 3, body_cx + tw, torso_y + 4, pal["cloak"], dither=False)  # type: ignore[arg-type]
        # Gold belt + cyan sash buckle
        cv.line(body_cx - tw + 1, torso_y + 2, body_cx + tw - 1, torso_y + 2, pal["gold"][1])  # type: ignore[index]
        cv.rect(body_cx - 1 + eye_shift // 2, torso_y + 1, body_cx + 1 + eye_shift // 2, torso_y + 3, pal["gold"][3])  # type: ignore[index]
        # Bright teal scarf collar around neck
        cv.shaded_rect(body_cx - tw, torso_y - 4, body_cx + tw, torso_y - 1, pal["scarf"], dither=False)  # type: ignore[arg-type]
        # Metallic shoulder pauldron
        cv.shaded_ellip(body_cx - tw + 1, torso_y - 2, 2.5, 2.2, pal["metal"], dither=False)  # type: ignore[arg-type]

    elif hero_id == "bramble":
        # Crimson-and-gold dwarf knight cuirass
        cv.shaded_rect(body_cx - tw - 1, torso_y - 3, body_cx + tw + 1, torso_y + 4, pal["armor"], dither=False)  # type: ignore[arg-type]
        # Gold breastplate trim & buckle
        cv.line(body_cx - tw, torso_y - 3, body_cx + tw, torso_y - 3, pal["gold"][3])  # type: ignore[index]
        cv.line(body_cx - tw, torso_y + 2, body_cx + tw, torso_y + 2, pal["gold"][2])  # type: ignore[index]
        cv.rect(body_cx - 1 + eye_shift // 2, torso_y - 1, body_cx + 1 + eye_shift // 2, torso_y + 1, pal["gold"][4])  # type: ignore[index]
        # Heavy pauldrons
        cv.shaded_ellip(body_cx - tw - 1, torso_y - 2, 2.8, 2.4, pal["helm"], dither=False)  # type: ignore[arg-type]
        cv.shaded_ellip(body_cx + tw + 1, torso_y - 2, 2.4, 2.2, pal["helm"], dither=False)  # type: ignore[arg-type]

    elif hero_id == "vesper":
        # Sleek dark gothic vest + crimson brooch
        cv.shaded_rect(body_cx - tw, torso_y - 3, body_cx + tw, torso_y + 4, pal["tunic"], dither=False)  # type: ignore[arg-type]
        # Red scarf / high collar
        cv.shaded_rect(body_cx - tw, torso_y - 4, body_cx + tw, torso_y - 1, pal["cloak"], dither=False)  # type: ignore[arg-type]
        # Golden ruby medallion at chest
        cv.rect(body_cx - 1 + eye_shift // 2, torso_y - 1, body_cx + 1 + eye_shift // 2, torso_y + 1, pal["gold"][3])  # type: ignore[index]
        cv.px(body_cx + eye_shift // 2, torso_y, hex_rgba("#FF2E63"))

    else:  # volt / Marrow
        # Wide heavy Paladin steel-and-gold chestplate (like Soul Knight Paladin!)
        cv.shaded_rect(body_cx - tw - 1, torso_y - 3, body_cx + tw + 1, torso_y + 4, pal["armor"], dither=False)  # type: ignore[arg-type]
        cv.line(body_cx - tw, torso_y + 1, body_cx + tw, torso_y + 1, pal["gold"][2])  # type: ignore[index]
        # Glowing cyan core emblem on chest
        cv.rect(body_cx - 2 + eye_shift // 2, torso_y - 2, body_cx + 1 + eye_shift // 2, torso_y, pal["coil"][3])  # type: ignore[index]
        cv.px(body_cx - 1 + eye_shift // 2, torso_y - 1, hex_rgba("#FFFFFF"))
        # Massive layered steel pauldrons with gold rim
        cv.shaded_ellip(body_cx - tw - 1, torso_y - 1, 3.2, 2.6, pal["helm"], dither=False)  # type: ignore[arg-type]
        cv.line(body_cx - tw - 3, torso_y - 1, body_cx - tw + 1, torso_y - 1, pal["gold"][3])  # type: ignore[index]
        cv.shaded_ellip(body_cx + tw + 1, torso_y - 1, 2.8, 2.4, pal["helm"], dither=False)  # type: ignore[arg-type]

    # 4. Oversized Expressive Soul Knight Chibi Head (~52% of height!)
    hrx = 7.2 + squish_x * 0.8
    hry = 6.2 - squish_y * 0.5

    if hero_id == "kip":
        # Rounded peaked Assassin-Ranger Hood (Alchemist/Rogue Soul Knight vibe!)
        hood = pal["hood"]  # type: ignore[index]
        cv.shaded_ellip(body_cx, head_y, hrx + 0.5, hry + 0.6, hood, dither=False)
        # Pointed hood peak on top-back
        peak_x = body_cx - (3 if facing_side else 0)
        cv.shaded_poly(
            [(peak_x - 3, head_y - 4), (peak_x + 3, head_y - 5), (peak_x - 1, head_y - 8)],
            hood,
            dither=False,
        )
        # Gold hood trim
        if not facing_back:
            # Deep dark shadow face opening
            fx = body_cx + eye_shift
            cv.ellip(fx, head_y + 1, 4.6, 3.8, pal["skin"][1])  # type: ignore[index]
            cv.ellip(fx, head_y + 1, 3.8, 3.1, hex_rgba("#0B0C14"))
            # Hood rim highlight
            cv.line(fx - 3, head_y - 3, fx + 3, head_y - 3, pal["gold"][3])  # type: ignore[index]
            # Glowing bright cyan Soul Knight eyes!
            if not blink:
                ex1 = fx - 2 if not facing_side else fx - 1
                ex2 = fx + 2 if not facing_side else fx + 3
                cv.rect(ex1, head_y, ex1 + 1, head_y + 1, pal["eye"])  # type: ignore[arg-type]
                cv.rect(ex2, head_y, ex2 + 1, head_y + 1, pal["eye"])  # type: ignore[arg-type]
                cv.px(ex1, head_y, pal["eye_hi"])  # type: ignore[arg-type]
                cv.px(ex2, head_y, pal["eye_hi"])  # type: ignore[arg-type]
            else:
                cv.line(fx - 2, head_y + 1, fx - 1, head_y + 1, pal["eye"])  # type: ignore[arg-type]
                cv.line(fx + 2, head_y + 1, fx + 3, head_y + 1, pal["eye"])  # type: ignore[arg-type]

    elif hero_id == "bramble":
        # Iconic Knight-Dwarf Crested Helmet + Expressive Face & Beard
        helm = pal["helm"]  # type: ignore[index]
        plume = pal["plume"]  # type: ignore[index]
        # Bold crimson crest plume on top of helmet
        cv.shaded_poly(
            [
                (body_cx - 4, head_y - 6),
                (body_cx + 3, head_y - 6),
                (body_cx + 4, head_y - 9),
                (body_cx - 2, head_y - 10),
                (body_cx - 6 - (cape_wave // 2), head_y - 7),
            ],
            plume,
            dither=False,
        )
        # Steel helmet dome
        cv.shaded_ellip(body_cx, head_y, hrx + 0.4, hry + 0.4, helm, dither=False)
        # Golden helmet brow guard
        cv.rect(body_cx - 6, head_y - 2, body_cx + 6, head_y - 1, pal["gold"][3])  # type: ignore[index]
        if not facing_back:
            fx = body_cx + eye_shift
            # Open warm face visor cutout
            cv.shaded_rect(fx - 4, head_y - 1, fx + 4, head_y + 4, pal["skin"], dither=False)  # type: ignore[arg-type]
            # Golden visor side frames
            cv.line(fx - 5, head_y - 1, fx - 5, head_y + 4, pal["gold"][2])  # type: ignore[index]
            cv.line(fx + 5, head_y - 1, fx + 5, head_y + 4, pal["gold"][2])  # type: ignore[index]
            # Chunky auburn dwarf beard / chin guard
            cv.shaded_rect(fx - 4, head_y + 3, fx + 4, head_y + 5, pal["beard"], dither=False)  # type: ignore[arg-type]
            # Fierce dark Soul Knight eyes with warm glint
            if not blink:
                ex1 = fx - 2 if not facing_side else fx - 1
                ex2 = fx + 2 if not facing_side else fx + 3
                cv.rect(ex1, head_y, ex1 + 1, head_y + 2, INK_DARK)
                cv.rect(ex2, head_y, ex2 + 1, head_y + 2, INK_DARK)
                cv.px(ex1, head_y, hex_rgba("#FFFFFF"))
                cv.px(ex2, head_y, hex_rgba("#FFFFFF"))
            else:
                cv.line(fx - 2, head_y + 1, fx - 1, head_y + 1, INK_DARK)
                cv.line(fx + 2, head_y + 1, fx + 3, head_y + 1, INK_DARK)

    elif hero_id == "vesper":
        # Swept Soul Knight Vampire-Assassin Hair + Pale Face + Ruby Eyes
        hair = pal["hair"]  # type: ignore[index]
        # Flowing dark-violet back mane swept leftward
        cv.shaded_ellip(body_cx - (1 if facing_side else 0), head_y - 1, hrx + 0.6, hry + 0.6, hair, dither=False)
        # Sleek swept-back hair spikes trailing back-left (not symmetrical cat ears)
        cv.shaded_poly(
            [(body_cx - 4, head_y - 6), (body_cx - 10, head_y - 5), (body_cx - 7, head_y - 1), (body_cx - 3, head_y - 2)],
            hair,
            dither=False,
        )
        cv.shaded_poly(
            [(body_cx - 3, head_y - 6), (body_cx - 7, head_y - 9), (body_cx + 1, head_y - 7)],
            hair,
            dither=False,
        )
        if not facing_back:
            fx = body_cx + eye_shift
            # Expressive pale chibi face
            cv.shaded_ellip(fx, head_y + 1, 5.0, 4.3, pal["skin"], dither=False)  # type: ignore[arg-type]
            # Swept side-part bangs across brow
            cv.shaded_poly(
                [(fx - 6, head_y - 4), (fx + 5, head_y - 4), (fx + 4, head_y - 1), (fx, head_y), (fx - 5, head_y - 1)],
                hair,
                dither=False,
            )
            # Glowing ruby-magenta Soul Knight eyes
            if not blink:
                ex1 = fx - 3 if not facing_side else fx - 1
                ex2 = fx + 1 if not facing_side else fx + 3
                cv.rect(ex1, head_y + 1, ex1 + 1, head_y + 2, INK_DARK)
                cv.rect(ex2, head_y + 1, ex2 + 1, head_y + 2, INK_DARK)
                cv.px(ex1 + 1, head_y + 2, pal["eye"])  # type: ignore[arg-type]
                cv.px(ex2 + 1, head_y + 2, pal["eye"])  # type: ignore[arg-type]
                cv.px(ex1, head_y + 1, pal["eye_hi"])  # type: ignore[arg-type]
                cv.px(ex2, head_y + 1, pal["eye_hi"])  # type: ignore[arg-type]
            else:
                cv.line(fx - 3, head_y + 2, fx - 1, head_y + 2, INK_DARK)
                cv.line(fx + 1, head_y + 2, fx + 3, head_y + 2, INK_DARK)
            # Crimson jewel hair-clasp
            cv.rect(fx - 4, head_y - 3, fx - 2, head_y - 2, pal["gold"][3])  # type: ignore[index]

    else:  # volt / Marrow
        # Iconic Heavy Steel & Gold Paladin Helmet with Dark Visor & Glowing Cyan Eyes
        helm = pal["helm"]  # type: ignore[index]
        gold = pal["gold"]  # type: ignore[index]
        # Arched golden fin crest on top
        cv.shaded_poly(
            [(body_cx - 2, head_y - 6), (body_cx + 2, head_y - 6), (body_cx + 1, head_y - 10), (body_cx - 2, head_y - 9)],
            gold,
            dither=False,
        )
        # Tall rounded armored helm
        cv.shaded_ellip(body_cx, head_y, hrx + 0.5, hry + 0.8, helm, dither=False)
        # Horizontal steel plate seam + golden brow frame
        cv.line(body_cx - 6, head_y - 2, body_cx + 6, head_y - 2, gold[3])
        if not facing_back:
            fx = body_cx + eye_shift
            # T-shaped pitch-black visor recess trimmed in bright gold
            cv.rect(fx - 5, head_y - 1, fx + 5, head_y + 4, gold[2])
            cv.rect(fx - 4, head_y, fx + 4, head_y + 3, hex_rgba("#090B12"))
            if not blink:
                ex1 = fx - 3 if not facing_side else fx - 1
                ex2 = fx + 1 if not facing_side else fx + 3
                cv.rect(ex1, head_y + 1, ex1 + 1, head_y + 2, pal["eye"])  # type: ignore[arg-type]
                cv.rect(ex2, head_y + 1, ex2 + 1, head_y + 2, pal["eye"])  # type: ignore[arg-type]
                cv.px(ex1, head_y + 1, pal["eye_hi"])  # type: ignore[arg-type]
                cv.px(ex2, head_y + 1, pal["eye_hi"])  # type: ignore[arg-type]
            else:
                cv.line(fx - 3, head_y + 2, fx - 1, head_y + 2, pal["eye"])  # type: ignore[arg-type]
                cv.line(fx + 1, head_y + 2, fx + 3, head_y + 2, pal["eye"])  # type: ignore[arg-type]

    # 5. Back view overlays (when facing north/away from camera, cloak/pack sits in front of body!)
    if facing_back:
        if hero_id == "kip":
            cv.shaded_poly(
                [(body_cx - 6, torso_y - 3), (body_cx + 6, torso_y - 3), (body_cx + 7, feet_y - 1), (body_cx - 7, feet_y - 1)],
                pal["cloak"],  # type: ignore[arg-type]
                dither=False,
            )
            cv.shaded_rect(body_cx - 6, torso_y - 4, body_cx + 6, torso_y - 2, pal["scarf"], dither=False)  # type: ignore[arg-type]
        elif hero_id == "bramble":
            cv.shaded_rect(body_cx - 4, torso_y - 4, body_cx + 4, torso_y + 2, pal["gold"], dither=False)  # type: ignore[arg-type]
            cv.ellip(body_cx, torso_y - 6 - (phase % 2), 2.0, 2.5, hex_rgba("#FF6A1A"))
            cv.px(body_cx, torso_y - 6, hex_rgba("#FFF5A6"))
        elif hero_id == "vesper":
            cv.shaded_poly(
                [(body_cx - 7, torso_y - 3), (body_cx + 7, torso_y - 3), (body_cx + 8, feet_y), (body_cx - 8, feet_y)],
                pal["cloak"],  # type: ignore[arg-type]
                dither=False,
            )
        else:
            cv.shaded_rect(body_cx - 4, torso_y - 4, body_cx + 4, torso_y + 2, pal["coil"], dither=False)  # type: ignore[arg-type]
            cv.rect(body_cx - 4, torso_y - 5, body_cx + 4, torso_y - 4, pal["gold"][3])  # type: ignore[index]

    # 6. Signature Weapon held clearly at the hero's side!
    # Subtle 1px neck/head ink crease for crisp Soul Knight head/body separation
    cv.line(body_cx - 5, torso_y - 4, body_cx + 5, torso_y - 4, INK_DARK)
    w_off_x = 5 if facing_side else 6
    w_off_y = torso_y + 1
    _draw_weapon(cv, hero_id, body_cx + w_off_x, w_off_y, dkey, state, phase, pal, large=is_portrait)

    # 7. Crisp 1px Soul Knight Black-Ink Silhouette Outline!
    cv.outline(INK_DARK, diag=False)

    # 8. Post-outline crisp pixel energy starbursts, grounding shadow & subtle glow
    _draw_weapon_vfx_post(cv, hero_id, body_cx + w_off_x, w_off_y, state, phase, pal, large=is_portrait)
    cv.add_contact_shadow(body_cx, feet_y + 1, 7.5, 2.4, alpha=115)
    if state in ("fire", "ready"):
        cv.add_glow(body_cx + w_off_x + 5, w_off_y, 6.0, pal["glow"], strength=0.30)  # type: ignore[arg-type]
    if state == "dash":
        # Crisp speed lines behind dashing hero
        gc = pal["glow"]  # type: ignore[assignment]
        cv.line(body_cx - 11, torso_y - 4, body_cx - 14, torso_y - 4, (gc[0], gc[1], gc[2], 210))
        cv.line(body_cx - 10, torso_y + 1, body_cx - 15, torso_y + 1, (255, 255, 255, 200))
    if state == "squish":
        # Impact rebound spark
        cv.px(body_cx + 9, head_y - 4, hex_rgba("#FFF5A6"))
        cv.px(body_cx - 9, head_y - 2, hex_rgba("#FFFFFF"))

    return cv


def generate_all_heroes() -> None:
    SHEET_DIR.mkdir(parents=True, exist_ok=True)
    PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)

    preview_items = []

    for hero_id in ["kip", "bramble", "vesper", "volt"]:
        # A. Combat Sheet: 10 frames x 5 dir rows @ 64x64 (drawn at 32x32 logical -> 2x NEAREST)
        sheet = Image.new("RGBA", (64 * 10, 64 * 5), (0, 0, 0, 0))
        for r_idx, dkey in enumerate(HERO_DIR_ROWS):
            frame_specs = [
                ("idle", 0),
                ("idle", 1),
                ("idle", 2),
                ("idle", 3),
                ("dash", 0),
                ("dash", 1),
                ("dash", 2),
                ("squish", 0),
                ("fire", 0),
                ("fire", 1),
            ]
            for f_idx, (st, ph) in enumerate(frame_specs):
                cv = draw_soul_knight_hero(hero_id, 32, dkey, st, ph, is_portrait=False)
                up = cv.scale_nearest(2)
                sheet.alpha_composite(up, (f_idx * 64, r_idx * 64))
        sheet_path = SHEET_DIR / f"{hero_id}_sheet.png"
        sheet.save(sheet_path)

        # B. Select-Screen Portrait Sheet: 8 frames @ 80x80 (drawn at 40x40 logical -> 2x NEAREST)
        psheet = Image.new("RGBA", (80 * 8, 80), (0, 0, 0, 0))
        p_specs = [
            ("idle", 0),
            ("idle", 1),
            ("idle", 2),
            ("idle", 3),
            ("idle", 4),
            ("idle", 5),
            ("ready", 0),
            ("ready", 1),
        ]
        for f_idx, (st, ph) in enumerate(p_specs):
            cv = draw_soul_knight_hero(hero_id, 40, "e", st, ph, is_portrait=True)
            up = cv.scale_nearest(2)
            psheet.alpha_composite(up, (f_idx * 80, 0))
        p_path = PORTRAIT_DIR / f"{hero_id}_portrait.png"
        psheet.save(p_path)

        # Collect key frames for visual inspection contact sheet
        preview_items.append((f"{hero_id} portrait", psheet.crop((0, 0, 80, 80))))
        preview_items.append((f"{hero_id} ready", psheet.crop((80 * 6, 0, 80 * 7, 80))))
        preview_items.append((f"{hero_id} combat S", sheet.crop((0, 64 * 1, 64, 64 * 2))))
        preview_items.append((f"{hero_id} fire E", sheet.crop((64 * 8, 0, 64 * 9, 64))))
        print(f"Generated {hero_id}: {sheet_path.name} ({sheet.size}) + {p_path.name} ({psheet.size})")

    out_dir = Path(os.environ.get("PREVIEW_OUT_DIR", str(ROOT / "tools" / "art_gen" / "previews")))
    out_dir.mkdir(parents=True, exist_ok=True)
    contact = make_contact_sheet(preview_items, cols=4, pad=10, scale=2)
    contact_path = out_dir / "heroes_soul_knight_preview.png"
    contact.save(contact_path)
    print(f"Saved preview: {contact_path}")


if __name__ == "__main__":
    generate_all_heroes()
