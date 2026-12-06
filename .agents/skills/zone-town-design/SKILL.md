---
name: zone-town-design
description: >-
  End-to-end workflow for designing and implementing buildings, road networks,
  environment tilesets, and living town hubs for new zones or major areas in
  Ricochet Zero. Use when asked to create buildings, upgrade paths, town
  scenery, roads, props, or hub environments for a new zone or area.
---

# Zone Town & Building Design Workflow

Use this workflow whenever designing or expanding the building roster and town sanctuary environment for a new zone/area in **Ricochet Zero** (Godot 4.7.2, `360×640` portrait, `TEXTURE_FILTER_NEAREST`).

Also read and obey the global `2d-building-rules` skill (`32×32` px sub-tile grid, top-down 3/4 orthogonal projection, fixed top-left light source, bottom-center pivot alignment).

---

## Phase 1 — Trade Roster & Balance Design (Concept First)

1. **Design 6 Zone-Themed Daily-Life Trades (T1 -> T5)**:
   - Avoid generic war-bunkers or identical gothic castles. Choose 6 everyday trades grounded in the zone's theme (e.g., for Zone 2 *Clockwork Crypt*: Tinker, Steam Bakery, Chime Chapel, Tea House, Alchemist, Pawn Bazaar).
   - Map each trade cleanly to distinct vertical player stats (`MetaManager`) with meaningful T2–T5 milestones.
2. **Preserve Option A & Hard-Earned Economy Balance** (also follow `gameplay-balance` skill):
   - Only the **highest tier** of each trade grants combat stats (`get_building_effective_power`) using flattened `TIER_POWER = [0.0, 1.0, 2.0, 3.5, 5.5, 8.0]`.
   - Duplicate/extra buildings add visual liveliness (`get_town_liveliness_score`) and feed a **capped** Town Prosperity bonus (`MAX_TOWN_PROSPERITY_BONUS = 0.15` Loot/XP).
   - Keep T1 build costs scaled by cumulative tier-units (never reset downward on merge) and merges dual-cost (`SHD + BP` from T2→T3+).
3. **Art Direction & Approval Gate (Mandatory)**:
   - Give every trade its own unmistakable silhouette, vibrant color palette, warm dark pixel outline (`#1D1820` / `#08060A`), and an **oversized rooftop emblem** readable even at `0.75×` zoom (giant bread/croissant, foaming mug, glowing potion flask, striped awning + coin/scales, bell/stained glass, forge chimney).
   - Ensure T1 -> T5 progression visibly grows footprint, detail, height, and color richness.
   - Crop/downscale sprites cleanly to `64×64` RGBA8 PNGs, composite a `2×` grid preview showing all 6 paths × T1–T5 (`zoneN_town_64_preview.png`), inspect it visually via `read_file`, and **obtain explicit user approval** before installing sprites into `assets/` or wiring them into Godot.

---

## Phase 2 — Environment Tileset, Roads & Props (`tools/generate_*_env_sprites.py`)

Create/extend a pure-Python (`numpy` + stdlib `zlib`/`struct`) generator exporting **RGBA8 color-type 6 PNGs** into `assets/sanctuary/env/` (or `assets/sanctuary/<zone_id>/env/`).

1. **Seamless `32×32` Terrain Variants**:
   - Share **identical uniform/periodic border pixels** across all ground variants (`grass_0..5`, `forest_floor_0..2`). Put clusters, flowers, clover, and pebbles strictly inside the interior (`1..30`) and **avoid low-frequency sine waves aligned to 32px edges** so zero tiling seams or wave grids appear.
2. **Gap-Free 4-Bit Cobblestone Autotile (`128×128`, 4×4 of `32×32`, `mask = 0..15`)**:
   - Bitmask: `N=1, E=2, S=4, W=8` at cell `(mask % 4, mask // 4)`.
   - Whenever two adjacent orthogonal bits are set (`N&E`, `E&S`, `S&W`, `W&N`), **fill that corner quadrant solidly** so 2-subtile-wide avenues never show green grass pinholes inside intersections.
   - Apply `1px` curb stone along grass-facing borders and top-left rim highlights (`COBBLE_HI`).
3. **Style-Consistent Squared Courtyard Pads (`yard_pad.png`, `64×64`)**:
   - Match building foundations to the road geometry: **squared cobblestone pads** (`x=5..58`, `y=24..60`, subtle `2px` chamfered corners, identical staggered `8×6` brick cadence & mortar palette, soft base contact shadow tucked under the building footprint). **Do not use round/oval pads alongside squared roads.**
4. **Scenic Landmarks, Brook & Auto-Yielding Props**:
   - Central `128×128` plaza medallion + animated 2-frame fountain (`fountain_0..1`).
   - 3-frame organic animated water tiles (`water_0..2`, no rigid diagonal stripes) + arched N-S / E-W bridges (`64×64`).
   - Distinct Y-sorted trees (`tree_oak`, `tree_blossom`, `tree_pine`), flowering bushes, streetlamps, benches, signpost, carts, crates/barrels, mossy rocks, frontier fences, and dormant/active `96×96` **Zone Waygate Archways**.
5. **Visual Mockup Gate**:
   - Composite a `2×` `town_env_preview.png` combining terrain, crossroads, plaza, fountain, brook/bridge, trees, props, Waygate, and actual `64×64` buildings sitting on `yard_pad.png`. Inspect it with `read_file` and fix any seams, shape mismatches, or contrast flaws before touching Godot scripts.

---

## Phase 3 — Godot World & UI Integration

In `SanctuaryTownWorld` (`src/ui/sanctuary_town_world.gd`) and `SanctuaryOverlay` (`src/ui/sanctuary_overlay.gd`):

1. **Pre-Baked Cached Terrain Canvas (`_bake_ground_texture()`)**:
   - Bake base terrain (with `MARGIN_SUBTILES = 10` outer forest/valley margin so `MIN_ZOOM = 0.45` never shows empty void), brook, 4-bit autotiled road network (main avenues + ring lane + dynamic building doorway footpaths), plaza, bridges, and `yard_pad.png` into **one RGBA8 `ImageTexture`** inside `rebuild_town()` only — never in `_process()`.
   - Always call `img.decompress()` / `img.convert(Image.FORMAT_RGBA8)` before `blit_rect` / `blend_rect`.
2. **Y-Sorted Living Scenery & Auto-Yield Rule**:
   - Anchor all buildings and vertical props at bottom-center inside `_y_sort_root` (`y_sort_enabled = true`).
   - **Auto-Yield Rule**: Never spawn a decorative prop or fountain on a tile occupied by a player building; re-evaluate in `rebuild_town()` so freeing a tile restores scenic props automatically.
   - Exclude road gates when placing dynamic frontier fences.
3. **Living Atmosphere & Clean Overlays**:
   - Always spawn starter road-strolling townsfolk (`4` minimum -> `22` max) with stepping boots, trade headwear, and idle emotes.
   - Layer subtle animated water shimmers, gentle tree breeze sway, chimney smoke/sparkles, butterflies, gliding birds, sun-motes, cloud shadows, pulsing lantern pools, and festive plaza bunting at `liveliness >= 10`.
   - Use crisp golden corner brackets for selection and show local 3-tile grid guides **only while actively dragging** (never clutter the meadow with a full-map wireframe).
   - Keep `process_mode = Node.PROCESS_MODE_ALWAYS` and `TEXTURE_FILTER_NEAREST` on the `SubViewport` and world nodes so the town animates while paused.
   - Start default selection on a plaza-adjacent street tile (e.g. `(8, 9)`), not overwriting the center fountain on first build.

---

## Phase 4 — Sequential Import & Headless Verification

Always execute Godot steps **sequentially** (never concurrently):

1. **Refresh Reimported Textures** (especially after overwriting existing PNGs):
   ```powershell
   Remove-Item -Path ".godot\imported\<changed_name>*.ctex" -ErrorAction SilentlyContinue
   & "C:\Program Files\Godot\Godot.exe" --editor --headless --path "." --quit
   ```
   *(Use `--editor --headless --quit` when regenerating deleted `.ctex` files; `--headless --import --quit` alone may skip untouched `.import` metadata.)*
2. **Main Scene Boot Check**:
   ```powershell
   & "C:\Program Files\Godot\Godot.exe" --headless --path "." --quit 2>&1 | Out-String
   ```
3. **Headless Town Verification Script** (`verify_town.gd`, backing up & restoring `user://ricochet_zero_save.json`):
   - Assert every building (`64×64`) and env texture loads with zero errors.
   - Assert `_ground_tex` size (`1920×1920`), prop spawn count, starter villager count (`>= 4`), Option-A damage invariance, free `20×20` move + dual-cost merge, capped prosperity (`<= 0.15`), save migration, and fountain/prop auto-yield + restore on build/move/salvage.
   - Run with `2>&1 | Out-String` and confirm `ALL_TOWN_TESTS_PASSED` and exit code `0`.
