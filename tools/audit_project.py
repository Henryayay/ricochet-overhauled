#!/usr/bin/env python3
"""Static integrity audit for Ricochet Zero.

Verifies:
1. All literal res:// paths in src/, tools/ (excluding art_generators/), project.godot,
   and default_bus_layout.tres resolve to existing files on disk.
2. Every asset in assets/ is referenced by SpriteLibrary, DarkFantasyTheme, or
   SanctuaryTownWorld (zone_1 / zone_2 buildings and 34 env sprites).
3. Every .png and .ttf in assets/ has a matching .import file whose source_file
   matches the asset's current res:// path.
4. Every .gd, .tscn, and .gdshader in src/ is referenced by another script, scene,
   class_name usage, or project.godot.
5. Protected file src/ui/run_summary_overlay.gd has zero uncommitted modifications.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

ENV_SPRITE_FILENAMES = [
    "grass_0.png", "grass_1.png", "grass_2.png", "grass_3.png", "grass_4.png", "grass_5.png",
    "forest_floor_0.png", "forest_floor_1.png", "forest_floor_2.png",
    "water_0.png", "water_1.png", "water_2.png",
    "fountain_0.png", "fountain_1.png",
    "road_cobble_sheet.png", "plaza_center.png", "bridge_ns.png", "bridge_ew.png", "yard_pad.png",
    "lamp_post.png", "signpost.png", "bench.png", "cart_hay.png", "crates_barrels.png",
    "bush_flowers.png", "bush_green.png", "rock_moss.png", "fence_h.png", "fence_v.png",
    "tree_blossom.png", "tree_oak.png", "tree_pine.png",
    "waygate_active.png", "waygate_dormant.png",
]


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="ignore")


def collect_scan_files() -> dict[str, str]:
    files: dict[str, str] = {}
    for base in ("src", "tools"):
        base_dir = ROOT / base
        if not base_dir.exists():
            continue
        for dp, dirnames, fns in os.walk(base_dir):
            # Exclude Python art generators from Godot res:// literal checks
            if "art_generators" in dirnames:
                dirnames.remove("art_generators")
            for fn in fns:
                if fn.endswith((".gd", ".tscn", ".tres", ".gdshader")):
                    p = Path(dp) / fn
                    rel = p.relative_to(ROOT).as_posix()
                    files[rel] = read_text(p)
    for extra in ("project.godot", "default_bus_layout.tres"):
        p = ROOT / extra
        if p.exists():
            files[extra] = read_text(p)
    return files


def check_literal_res_paths(scan_files: dict[str, str]) -> list[str]:
    errors: list[str] = []
    pat = re.compile(r'"(res://[^"]+)"')
    for rel, content in sorted(scan_files.items()):
        for m in pat.finditer(content):
            res = m.group(1)
            if (
                res.endswith("/")
                or "%" in res
                or "{" in res
                or res.startswith("res://.godot/")
                or res.startswith("res://addons/")
            ):
                continue
            target = ROOT / res.removeprefix("res://")
            if not target.exists():
                errors.append(f"Broken res:// path in {rel}: {res}")
    return errors


def resolve_referenced_assets() -> set[str]:
    referenced: set[str] = set()

    # 1. SpriteLibrary constants + dict entries + TRAIT_ICON_IDS
    sl_path = ROOT / "src/resources/sprite_library.gd"
    sl_text = read_text(sl_path)
    consts: dict[str, str] = {}
    for m in re.finditer(r'^const\s+([A-Z0-9_]+)\s*:=\s*"([^"]+)"', sl_text, re.M):
        consts[m.group(1)] = m.group(2)

    for m in re.finditer(r'"path"\s*:\s*([A-Z0-9_]+)\s*\+\s*"([^"]+)"', sl_text):
        prefix = consts.get(m.group(1), "")
        res = prefix + m.group(2)
        if res.startswith("res://"):
            referenced.add(res.removeprefix("res://"))
    for m in re.finditer(r'"path"\s*:\s*"(res://[^"]+)"', sl_text):
        referenced.add(m.group(1).removeprefix("res://"))

    if "TRAIT_ICON_IDS" in sl_text and "ICON_ROOT" in consts:
        start = sl_text.index("TRAIT_ICON_IDS")
        end = sl_text.index("]", start)
        block = sl_text[start:end]
        icon_root = consts["ICON_ROOT"].removeprefix("res://")
        for tid in re.findall(r'"([a-z0-9_]+)"', block):
            referenced.add(f"{icon_root}{tid}.png")

    # 2. DarkFantasyTheme fonts
    theme_path = ROOT / "src/ui/dark_fantasy_theme.gd"
    theme_text = read_text(theme_path)
    for m in re.finditer(r'const\s+FONT_[A-Z0-9_]+\s*:=\s*"(res://[^"]+)"', theme_text):
        referenced.add(m.group(1).removeprefix("res://"))

    # 3. SanctuaryTownWorld + MetaManager buildings & env
    mm_text = read_text(ROOT / "src/autoload/meta_manager.gd")
    tw_text = read_text(ROOT / "src/ui/sanctuary_town_world.gd")

    def extract_const_list(name: str) -> list[str]:
        m = re.search(rf'const\s+{name}\b[^=]*=\s*\[([^\]]+)\]', mm_text, re.S)
        if not m:
            return []
        return re.findall(r'"([a-z0-9_]+)"', m.group(1))

    z1_buildings = extract_const_list("VALID_BUILDING_IDS")
    z2_buildings = extract_const_list("ZONE_2_BUILDING_IDS")

    # Determine whether Sanctuary assets live under zone_1/buildings or legacy root
    if (ROOT / "assets/sanctuary/zone_1/buildings").exists():
        z1_b_root = "assets/sanctuary/zone_1/buildings/"
        z1_e_root = "assets/sanctuary/zone_1/env/"
        z2_b_root = "assets/sanctuary/zone_2/buildings/"
        z2_e_root = "assets/sanctuary/zone_2/env/"
    else:
        z1_b_root = "assets/sanctuary/"
        z1_e_root = "assets/sanctuary/env/"
        z2_b_root = "assets/sanctuary/zone_2/"
        z2_e_root = "assets/sanctuary/zone_2/env/"

    for bid in z1_buildings:
        for t in range(1, 6):
            referenced.add(f"{z1_b_root}{bid}_t{t}.png")
    for bid in z2_buildings:
        for t in range(1, 6):
            referenced.add(f"{z2_b_root}{bid}_t{t}.png")
    for env_fn in ENV_SPRITE_FILENAMES:
        referenced.add(f"{z1_e_root}{env_fn}")
        referenced.add(f"{z2_e_root}{env_fn}")

    # Confirm SanctuaryTownWorld string constants agree with non-empty root
    if "SANCTUARY_TEX_ROOT" not in tw_text:
        referenced.clear()

    return referenced


def check_assets() -> tuple[list[str], int]:
    errors: list[str] = []
    referenced = resolve_referenced_assets()
    disk_assets: set[str] = set()

    assets_dir = ROOT / "assets"
    for dp, _, fns in os.walk(assets_dir):
        for fn in sorted(fns):
            if fn.endswith((".import", ".uid")):
                continue
            p = Path(dp) / fn
            rel = p.relative_to(ROOT).as_posix()
            disk_assets.add(rel)

            if fn.endswith((".png", ".ttf")):
                imp = Path(str(p) + ".import")
                if not imp.exists():
                    errors.append(f"Missing .import file for {rel}")
                else:
                    imp_text = read_text(imp)
                    expected = f'source_file="res://{rel}"'
                    if expected not in imp_text:
                        errors.append(f"Stale source_file in {rel}.import (expected {expected})")

    for orphan in sorted(disk_assets - referenced):
        errors.append(f"Orphan asset not referenced by loaders: {orphan}")
    for missing in sorted(referenced - disk_assets):
        errors.append(f"Referenced asset missing on disk: {missing}")

    return errors, len(disk_assets)


def check_src_scripts(scan_files: dict[str, str]) -> tuple[list[str], int]:
    errors: list[str] = []
    src_dir = ROOT / "src"
    src_count = 0
    for dp, _, fns in os.walk(src_dir):
        for fn in sorted(fns):
            if fn.endswith((".import", ".uid")):
                continue
            p = Path(dp) / fn
            rel = p.relative_to(ROOT).as_posix()
            src_count += 1
            res = f"res://{rel}"
            txt = scan_files.get(rel, "")
            m = re.search(r'^class_name\s+(\w+)', txt, re.M)
            cname = m.group(1) if m else None

            res_hits = sum(
                1 for k, v in scan_files.items() if k != rel and res in v
            )
            cname_hits = (
                sum(
                    1
                    for k, v in scan_files.items()
                    if k != rel and cname and re.search(rf'\b{re.escape(cname)}\b', v)
                )
                if cname
                else 0
            )
            if res_hits == 0 and cname_hits == 0:
                errors.append(f"Orphan src file: {rel} (class_name={cname})")
    return errors, src_count


def check_protected_file() -> list[str]:
    res = subprocess.run(
        ["git", "diff", "--", "src/ui/run_summary_overlay.gd"],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    if res.returncode != 0:
        return [f"git diff failed for run_summary_overlay.gd: {res.stderr.strip()}"]
    if res.stdout.strip():
        return ["Protected file src/ui/run_summary_overlay.gd was modified!"]
    return []


def main() -> int:
    scan_files = collect_scan_files()
    path_errors = check_literal_res_paths(scan_files)
    asset_errors, asset_count = check_assets()
    src_errors, src_count = check_src_scripts(scan_files)
    prot_errors = check_protected_file()

    all_errors = path_errors + asset_errors + src_errors + prot_errors
    print(f"AUDIT SUMMARY: assets={asset_count}, src_files={src_count}, scanned_files={len(scan_files)}")
    if not all_errors:
        print("AUDIT PASSED: 0 broken res:// paths, 0 orphan assets, 0 orphan src files, 0 .import mismatches.")
        return 0

    print(f"AUDIT FAILED ({len(all_errors)} issues):")
    for err in all_errors:
        print(f"  - {err}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
