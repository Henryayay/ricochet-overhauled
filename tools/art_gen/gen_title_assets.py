"""Generate crisp pixel-art assets for the Ricochet Zero 1:1 Title Screen.

Outputs (into assets/ui/):
  - title_logo.png       (600x248, 4x nearest-neighbor from 150x62 pixel grid)
  - title_pedestal.png   (520x216, 4x nearest-neighbor from 130x54 pixel grid)
  - title_slime.png      (192x48, 4 frames of 48x48 from 24x24 grid @ 2x)
  - title_btn_red.png    (48x48, 9-slice 3D pixel button for START GAME)
  - title_btn_indigo.png (48x48, 9-slice 3D pixel button for SETTINGS)
  - title_btn_slate.png  (48x48, 9-slice 3D pixel button for RESET SAVE)
"""

from pathlib import Path
import math
from PIL import Image


OUT_DIR = Path(__file__).resolve().parents[2] / "assets" / "ui"


# Custom 9-row chunky arcade bitmap glyphs (matching reference letter silhouettes)
GLYPHS = {
    "R": [
        "1111110",
        "1100011",
        "1100011",
        "1111110",
        "1111100",
        "1100110",
        "1100011",
        "1100011",
        "1100011",
    ],
    "I": [
        "111111",
        "001100",
        "001100",
        "001100",
        "001100",
        "001100",
        "001100",
        "001100",
        "111111",
    ],
    "C": [
        "0111110",
        "1111111",
        "1100000",
        "1100000",
        "1100000",
        "1100000",
        "1100000",
        "1111111",
        "0111110",
    ],
    "O": [
        "0111110",
        "1111111",
        "1100011",
        "1100011",
        "1100011",
        "1100011",
        "1100011",
        "1111111",
        "0111110",
    ],
    "H": [
        "1100011",
        "1100011",
        "1100011",
        "1100011",
        "1111111",
        "1100011",
        "1100011",
        "1100011",
        "1100011",
    ],
    "E": [
        "1111111",
        "1111111",
        "1100000",
        "1100000",
        "1111110",
        "1100000",
        "1100000",
        "1111111",
        "1111111",
    ],
    "T": [
        "1111111",
        "1111111",
        "0011000",
        "0011000",
        "0011000",
        "0011000",
        "0011000",
        "0011000",
        "0011000",
    ],
    "Z": [
        "1111111",
        "1111111",
        "0000110",
        "0001100",
        "0011000",
        "0110000",
        "1100000",
        "1111111",
        "1111111",
    ],
}


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def render_word(
    word: str,
    spacing: int,
    scale_x: int,
    scale_y: int,
    face_palette: list[tuple[int, int, int, int]],
    extrude_top: tuple[int, int, int, int],
    extrude_bot: tuple[int, int, int, int],
    outline_col: tuple[int, int, int, int],
) -> Image.Image:
    # Build raw bitmap mask first
    glyphs = [GLYPHS[ch] for ch in word]
    raw_w = sum(len(g[0]) for g in glyphs) + spacing * (len(glyphs) - 1)
    raw_h = len(glyphs[0])

    # Expand to 2x glyph resolution for crisp diagonal stair-stepped 3D extrusion
    w = raw_w * scale_x + 10
    h = raw_h * scale_y + 10
    mask = [[False] * w for _ in range(h)]

    cx = 4
    cy = 2
    for gi, g in enumerate(glyphs):
        gw = len(g[0])
        for ry, row in enumerate(g):
            for rx, ch in enumerate(row):
                if ch == "1":
                    for sy in range(scale_y):
                        for sx in range(scale_x):
                            mask[cy + ry * scale_y + sy][cx + rx * scale_x + sx] = True
        cx += gw * scale_x + spacing * scale_x

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    # 1. 3D Extrusion layer (depth 4 down, 1 left/down-step)
    ext_depth = 4
    ext_mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                for d in range(1, ext_depth + 1):
                    nx = x
                    ny = y + d
                    if 0 <= nx < w and 0 <= ny < h and not mask[ny][nx]:
                        ext_mask[ny][nx] = True

    # 2. Dark 1px outline around union(mask, ext_mask)
    union = [[mask[y][x] or ext_mask[y][x] for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if union[y][x]:
                continue
            near = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and union[ny][nx]:
                        near = True
                        break
                if near:
                    break
            if near:
                px[x, y] = outline_col

    # 3. Paint 3D extrusion
    for y in range(h):
        for x in range(w):
            if ext_mask[y][x]:
                is_lower = (y + 1 < h and not union[y + 1][x]) or (y - 2 >= 0 and ext_mask[y - 2][x])
                px[x, y] = extrude_bot if is_lower else extrude_top

    # 4. Paint vertical-gradient letter face + crisp top specular bevel
    top_y = cy
    bot_y = cy + raw_h * scale_y - 1
    span = max(1, bot_y - top_y)
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                t = max(0.0, min(1.0, (y - top_y) / span))
                idx = min(len(face_palette) - 1, int(t * len(face_palette)))
                col = face_palette[idx]
                # Top bevel highlight if pixel directly above is empty
                if y > 0 and not mask[y - 1][x]:
                    col = face_palette[0]
                px[x, y] = col

    return img


def make_title_logo() -> None:
    gold_pal = [
        hex_rgba("#FFF678"),
        hex_rgba("#FFDC38"),
        hex_rgba("#FFC122"),
        hex_rgba("#FF9B1A"),
        hex_rgba("#F27816"),
    ]
    red_pal = [
        hex_rgba("#FF8B2E"),
        hex_rgba("#FF621E"),
        hex_rgba("#ED3E14"),
        hex_rgba("#D12512"),
        hex_rgba("#AE1612"),
    ]

    top_word = render_word(
        "RICOCHET",
        spacing=1,
        scale_x=2,
        scale_y=2,
        face_palette=gold_pal,
        extrude_top=hex_rgba("#C84E12"),
        extrude_bot=hex_rgba("#8A260C"),
        outline_col=hex_rgba("#2D0C08"),
    )
    bot_word = render_word(
        "ZERO",
        spacing=1,
        scale_x=2,
        scale_y=2,
        face_palette=red_pal,
        extrude_top=hex_rgba("#921810"),
        extrude_bot=hex_rgba("#5C0A0C"),
        outline_col=hex_rgba("#220608"),
    )

    grid_w = max(top_word.width, bot_word.width) + 6
    grid_h = top_word.height + bot_word.height + 2
    canvas = Image.new("RGBA", (grid_w, grid_h), (0, 0, 0, 0))
    canvas.paste(top_word, ((grid_w - top_word.width) // 2, 1), top_word)
    canvas.paste(bot_word, ((grid_w - bot_word.width) // 2, top_word.height - 1), bot_word)

    final_img = canvas.resize((grid_w * 4, grid_h * 4), Image.Resampling.NEAREST)
    final_img.save(OUT_DIR / "title_logo.png")


def make_pedestal() -> None:
    gw, gh = 130, 54
    img = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    px = img.load()

    cx = gw * 0.5
    cy_top = 21.0
    rx = 59.0
    ry = 17.5
    depth = 10

    c_outline = hex_rgba("#26150A")
    c_top_rim = hex_rgba("#F2C464")
    c_top_face = hex_rgba("#D69B42")
    c_top_dark = hex_rgba("#B67B2C")
    c_rune_groove = hex_rgba("#8C5618")
    c_rune_lip = hex_rgba("#F7D47A")
    c_side_lit = hex_rgba("#AC7228")
    c_side_mid = hex_rgba("#8C561A")
    c_side_dark = hex_rgba("#64390F")
    c_seam = hex_rgba("#4A280A")

    # Helper: normalized ellipse radius
    def ell_r(x: float, y: float, cy: float, erx: float, ery: float) -> float:
        return math.hypot((x - cx) / erx, (y - cy) / ery)

    # 1. Draw lower 3D cylindrical stone cliff
    for y in range(gh):
        for x in range(gw):
            # Check vertical extrusion from top ellipse down by depth
            on_slab = False
            slab_dy = 0
            for d in range(depth, 0, -1):
                if ell_r(x + 0.5, y + 0.5 - d, cy_top, rx, ry) <= 1.0:
                    on_slab = True
                    slab_dy = d
                    break
            if on_slab and ell_r(x + 0.5, y + 0.5, cy_top, rx, ry) > 1.0:
                ang = math.atan2((y - depth - cy_top) / ry, (x - cx) / rx)
                # 14 radial carved block seams along the outer rim
                seg_val = abs(math.sin(ang * 7.0))
                if seg_val < 0.08:
                    px[x, y] = c_seam
                else:
                    # Left-lit, right-shaded stone face
                    nx = (x - cx) / rx
                    base = c_side_lit if nx < -0.15 else (c_side_mid if nx < 0.35 else c_side_dark)
                    if slab_dy >= depth - 1:
                        base = c_side_dark
                    elif slab_dy <= 2:
                        base = c_top_dark
                    px[x, y] = base

    # 2. Draw top face + 12 outer rim stone blocks + carved star/circle rune!
    for y in range(gh):
        for x in range(gw):
            r = ell_r(x + 0.5, y + 0.5, cy_top, rx, ry)
            if r <= 1.0:
                ang = math.atan2((y + 0.5 - cy_top) / ry, (x + 0.5 - cx) / rx)
                if r >= 0.80:
                    # Outer carved border ring with radial block seams
                    if abs(math.sin(ang * 7.0)) < 0.09:
                        px[x, y] = c_seam
                    elif r >= 0.94:
                        px[x, y] = c_top_rim
                    else:
                        px[x, y] = c_top_face if math.sin(ang) < 0.3 else c_top_dark
                elif r >= 0.75:
                    # Recessed circular groove around inner tablet
                    px[x, y] = c_rune_groove
                else:
                    px[x, y] = c_top_face
                    # Subtle inner circle bevel highlight
                    if r <= 0.73 and r >= 0.69:
                        px[x, y] = c_rune_lip

    # 3. Etch crisp pentagram / star + inner triangle lines on the top surface
    star_pts = []
    for k in range(5):
        a = -math.pi * 0.5 + k * (2.0 * math.pi / 5.0)
        star_pts.append((cx + math.cos(a) * rx * 0.68, cy_top + math.sin(a) * ry * 0.68))

    def draw_etch_line(p0: tuple[float, float], p1: tuple[float, float]) -> None:
        steps = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1])) * 2) + 1
        for s in range(steps + 1):
            t = s / max(1, steps)
            lx = int(round(p0[0] + (p1[0] - p0[0]) * t))
            ly = int(round(p0[1] + (p1[1] - p0[1]) * t))
            if 0 <= lx < gw and 0 <= ly < gh and ell_r(lx + 0.5, ly + 0.5, cy_top, rx * 0.74, ry * 0.74) <= 1.0:
                px[lx, ly] = c_rune_groove
                if ly + 1 < gh and ell_r(lx + 0.5, ly + 1.5, cy_top, rx * 0.74, ry * 0.74) <= 1.0:
                    px[lx, ly + 1] = c_rune_lip

    for k in range(5):
        draw_etch_line(star_pts[k], star_pts[(k + 2) % 5])
    # Horizontal cross-bar
    draw_etch_line((cx - rx * 0.62, cy_top + 2.0), (cx + rx * 0.62, cy_top + 2.0))

    # 4. Crisp 1px outer ink outline around entire pedestal
    snap = img.copy().load()
    for y in range(gh):
        for x in range(gw):
            if snap[x, y][3] > 0:
                continue
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < gw and 0 <= ny < gh and snap[nx, ny][3] > 0:
                        px[x, y] = c_outline
                        break
                else:
                    continue
                break

    final_img = img.resize((gw * 4, gh * 4), Image.Resampling.NEAREST)
    final_img.save(OUT_DIR / "title_pedestal.png")


def make_slime() -> None:
    # 4-frame 24x24 pixel grid scaled 2x -> 192x48 horizontal strip
    fw, fh = 24, 24
    strip = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))

    c_out = hex_rgba("#123640")
    c_body = hex_rgba("#4AE0D0")
    c_light = hex_rgba("#90FFF4")
    c_shade = hex_rgba("#24A8A4")
    c_spec = hex_rgba("#FFFFFF")
    c_eye = hex_rgba("#162834")

    squishes = [
        (0.0, 0.0),
        (0.6, -0.7),
        (1.0, -1.2),
        (0.5, -0.6),
    ]

    for f_idx, (dx_s, dy_s) in enumerate(squishes):
        frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        px = frame.load()
        cx = 12.0
        cy = 15.0 + dy_s * 0.5
        rx = 8.2 + dx_s
        ry = 6.2 - dy_s * 0.8

        for y in range(fh):
            for x in range(fw):
                if y > 20:
                    continue
                nx = (x + 0.5 - cx) / rx
                # Slightly flatter bottom
                ny_raw = (y + 0.5 - cy) / ry
                if ny_raw > 0:
                    ny_raw *= 1.15
                d = math.hypot(nx, ny_raw)
                if d <= 1.0:
                    if d >= 0.84:
                        px[x, y] = c_light if ny_raw < 0.2 else c_shade
                    elif ny_raw > 0.35:
                        px[x, y] = c_shade
                    elif ny_raw < -0.35:
                        px[x, y] = c_light
                    else:
                        px[x, y] = c_body

        # Specular shine + cute eyes
        for sx, sy in [(8, 12), (9, 12), (8, 13)]:
            px[sx, sy] = c_spec
        for ex in (10, 14):
            ey = int(round(14 + dy_s * 0.3))
            px[ex, ey] = c_eye
            px[ex, ey + 1] = c_eye

        # 1px dark teal outline
        snap = frame.copy().load()
        for y in range(fh):
            for x in range(fw):
                if snap[x, y][3] > 0:
                    continue
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < fw and 0 <= ny < fh and snap[nx, ny][3] > 0:
                            px[x, y] = c_out
                            break
                    else:
                        continue
                    break

        strip.paste(frame, (f_idx * fw, 0))

    final_strip = strip.resize((fw * 4 * 2, fh * 2), Image.Resampling.NEAREST)
    final_strip.save(OUT_DIR / "title_slime.png")


def make_pixel_button(
    filename: str,
    face_hex: str,
    top_hex: str,
    bot_hex: str,
    outline_hex: str,
    notch: int = 2,
    lip_h: int = 3,
    alpha: int = 255,
) -> None:
    # Draw on 24x24 pixel grid and scale 2x nearest-neighbor -> 48x48 crisp pixel-beveled 9-slice
    sz = 24
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    px = img.load()

    c_face = hex_rgba(face_hex, alpha)
    c_top = hex_rgba(top_hex, alpha)
    c_bot = hex_rgba(bot_hex, alpha)
    c_out = hex_rgba(outline_hex, min(255, alpha + 30))

    for y in range(sz):
        for x in range(sz):
            dl, dr = x, sz - 1 - x
            dt, db = y, sz - 1 - y
            if (dl + dt) < notch or (dr + dt) < notch or (dl + db) < notch or (dr + db) < notch:
                continue
            on_edge = (
                dl == 0 or dr == 0 or dt == 0 or db == 0
                or (dl + dt) == notch or (dr + dt) == notch
                or (dl + db) == notch or (dr + db) == notch
            )
            if on_edge:
                px[x, y] = c_out
            elif db <= lip_h or (dl + db) <= notch + lip_h or (dr + db) <= notch + lip_h:
                px[x, y] = c_bot
            elif dt <= 2 or (dl + dt) <= notch + 2 or (dr + dt) <= notch + 2:
                px[x, y] = c_top
            else:
                px[x, y] = c_face

    final_img = img.resize((48, 48), Image.Resampling.NEAREST)
    final_img.save(OUT_DIR / filename)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    make_title_logo()
    make_pedestal()
    make_slime()
    make_pixel_button("title_btn_red.png", "#DE2838", "#FF727C", "#88121E", "#24080C", notch=2, lip_h=3, alpha=255)
    make_pixel_button("title_btn_indigo.png", "#4A5082", "#7278B0", "#2A2E52", "#181A30", notch=2, lip_h=3, alpha=245)
    make_pixel_button("title_btn_slate.png", "#3A4254", "#5B667E", "#222734", "#151922", notch=2, lip_h=2, alpha=225)
    print("Generated all title screen pixel-art assets in", OUT_DIR)


if __name__ == "__main__":
    main()
