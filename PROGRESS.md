# Refactoring progress

This document tracks every milestone, critic finding, and root-cause fix across the repository cleanup and asset reorganization.

## Stage 0. Baseline and verification levers

Goal. Pin current gameplay, UI, and asset loading behavior before any deletion or file move.

### Deliverables
- Added [tools/verify_assets.gd](tools/verify_assets.gd) and [tools/verify_assets.tscn](tools/verify_assets.tscn) to validate every `SpriteLibrary`, `DarkFantasyTheme`, and `SanctuaryTownWorld` asset on disk and through `ResourceLoader`.
- Added [tools/audit_project.py](tools/audit_project.py) to check literal `res://` paths, orphan assets, `.import` `source_file` matches, orphan `src/` files, and protection of `src/ui/run_summary_overlay.gd`.

### Baseline measurements
- `tools/verify_rebalance.tscn` passed 1,750 checks.
- `tools/verify_ui_redesign.tscn` passed 49 checks.
- `tools/verify_assets.tscn` passed 672 checks.
- `tools/audit_project.py` scanned 273 files in `assets/` and 58 files in `src/`.
- Baseline audit reported 51 issues, consisting of 49 orphan assets and 2 orphan scripts (`src/resources/wave_data.gd`, `src/ui/forge_overlay.gd`).

### Critic findings and root-cause fixes
- Finding. `audit_project.py` initially misparsed `const VALID_BUILDING_IDS: Array[String] = [...]` because `[^\[]*` stopped at `[String]` in the type hint. This caused 60 valid Sanctuary building PNGs to appear as false-positive orphans.
- Root-cause fix. Replaced the regex with `const\s+{name}\b[^=]*=\s*\[([^\]]+)\]` so typed GDScript arrays parse after the equals sign. Re-running `audit_project.py` narrowed the issue count from 111 to the true 51 dead items.

## Stage 1. Dead asset, script, and code subtraction

Goal. Remove verified unused assets, orphan scripts, and dead compatibility code before reorganizing directories.

### Deliverables
- Deleted 49 unused assets and their 49 sibling `.import` files (98 files removed). This covered 8 unused fonts, 6 unused `assets/ui/` textures (and the empty `assets/ui/` folder), 20 legacy Zone 1 building textures (`chapel`, `spire`, `vault`, `war_hall`), 2 legacy plot textures (`plot_empty`, `plot_locked`), and 13 retired trait icons.
- Deleted 2 orphan `src/` scripts and their 2 `.uid` files (`src/ui/forge_overlay.gd`, `src/resources/wave_data.gd`).
- Removed dead Blood Forge upgrade shims and 4x4 plot wrapper methods from [src/autoload/meta_manager.gd](src/autoload/meta_manager.gd) while preserving v2 save migration.
- Removed dead `overclock_capacitor` and `chrono_surge` checks from [src/autoload/run_manager.gd](src/autoload/run_manager.gd) and [src/entities/player/player.gd](src/entities/player/player.gd).

### Stage 1 measurements
- `assets/` decreased from 273 to 224 files.
- `src/` decreased from 58 to 56 files.
- `tools/audit_project.py` passed with 0 issues.
- `tools/verify_rebalance.tscn` passed 1,750 checks.
- `tools/verify_ui_redesign.tscn` passed 49 checks.
- `tools/verify_assets.tscn` passed 672 checks.

### Critic findings and root-cause fixes
- Finding 1. `MetaManager.load_data()` still migrates `save_version == 2` saves using the legacy 4x4 grid math, so deleting `GRID_COLS` and `GRID_SIZE` globally would break v2 migration.
- Root-cause fix. Scoped `LEGACY_GRID_COLS := 4` inside `_legacy_idx_to_tile()` and `LEGACY_GRID_SIZE := 16` inside the `loaded_version == 2` block instead of keeping class-level constants.
- Finding 2. Deleting the empty `assets/ui/` directory in the same Python process immediately after unlinking its files hit a transient Windows file-sync lock (`WinError 5`).
- Root-cause fix. Removed the empty directory with `Remove-Item -Force -Recurse` after file unlinking completed.

## Stage 2. Semantic asset hierarchy

Goal. Organize all 224 active assets by game domain so artists and engineers can find any sprite, icon, tile, font, or Sanctuary asset by path.

### Deliverables
- Reorganized 184 assets into semantic directories under `assets/` (`backgrounds/`, `heroes/sheets/`, `heroes/portraits/`, `enemies/sector_1/`, `enemies/sector_2/`, `combat/projectiles/`, `combat/pickups/`, `combat/tiles/sector_1/`, `combat/tiles/sector_2/`, `icons/traits/`, `sanctuary/zone_1/buildings/`, `sanctuary/zone_1/env/`, `sanctuary/zone_2/buildings/`), keeping `assets/fonts/` (6 TTFs) and `assets/sanctuary/zone_2/env/` (34 PNGs) in place.
- Removed stale `.png.import` files from legacy folders and empty directories `assets/sprites/` and `assets/sanctuary/env/`, then regenerated all 184 `.import` files with `Godot.exe --headless --path . --import`.
- Updated [src/resources/sprite_library.gd](src/resources/sprite_library.gd) to use domain root constants (`HERO_SHEET_ROOT`, `HERO_PORTRAIT_ROOT`, `ENEMY_S1_ROOT`, `ENEMY_S2_ROOT`, `PICKUP_ROOT`, `PROJECTILE_ROOT`, `TILE_S1_ROOT`, `TILE_S2_ROOT`, `BACKDROP_ROOT`, `ICON_ROOT`).
- Unified [src/ui/sanctuary_town_world.gd](src/ui/sanctuary_town_world.gd) around `_active_zone_root()` so Zone 1 and Zone 2 resolve `buildings/` and `env/` symmetrically.

### Stage 2 measurements
- `Godot.exe --headless --path . --import` reimported all 184 moved PNGs cleanly.
- `tools/audit_project.py` passed (`assets=224`, `src_files=56`, 0 issues).
- `tools/verify_assets.tscn` passed 672 checks.
- `tools/verify_rebalance.tscn` passed 1,750 checks.
- `tools/verify_ui_redesign.tscn` passed 49 checks.

### Critic findings and root-cause fixes
- Finding 1. Moving `.png` files without checking `.import` `[params]` risks losing per-texture compression or mipmap overrides.
- Root-cause fix. Audited all 218 `.png.import` files beforehand and verified 1 distinct `[params]` group (`compress/mode=0`, `mipmaps/generate=false`, `process/fix_alpha_border=true`), confirming clean regeneration via `--import`.
- Finding 2. Zone 1 Sanctuary textures previously sat at `assets/sanctuary/` while Zone 2 sat at `assets/sanctuary/zone_2/`, forcing conditional branches in `SanctuaryTownWorld`.
- Root-cause fix. Placed Zone 1 under `assets/sanctuary/zone_1/{buildings,env}/` to match Zone 2 and replaced conditional branches with `_active_zone_root()`.

## Stage 3. Enemy grouping, tooling, and repository hygiene

Goal. Group enemy scripts by sector, isolate Python art generators, deduplicate art staging files, and stop tracking local cache churn in git.

### Deliverables
- Moved 7 Sector 1 enemy scripts (with `.uid` siblings) into `src/entities/enemies/sector_1/` and 7 Sector 2 enemy scripts (with `.uid` siblings) into `src/entities/enemies/sector_2/`, keeping shared `base_enemy.gd` and `enemy_bullet.gd` in `src/entities/enemies/`.
- Updated [src/entities/enemies/base_enemy.gd](src/entities/enemies/base_enemy.gd) to load `res://src/entities/enemies/sector_1/shadow_bat.gd`.
- Moved 9 Python art generator scripts into `tools/art_generators/` with a `.gdignore` marker.
- Deleted 99 byte-for-byte duplicate PNGs and 5 superseded v1 enemy drafts (`coral_urchin`, `reef_moth`, `relic_walker`, `sunken_idol`, `tide_scarab`) from `art_production_kit/zone2_art_staging/`, moved `raw_masters/` and `previews/` to `art_production_kit/zone_2/`, and removed the empty staging folder.
- Added `graphify-out/` and `addons/.godot_ai_update/` to [.gitignore](.gitignore), ran `git rm -r --cached` on `.godot` and `graphify-out`, and added `art_production_kit/*`, `README.md`, `PROGRESS.md`, and `CHANGELOG.md` to `exclude_filter` in [export_presets.cfg](export_presets.cfg).

### Stage 3 measurements
- `Godot.exe --headless --path . --import` registered all 14 moved enemy classes and `BaseEnemy` with zero errors.
- `art_production_kit/` dropped from 162 files to 58 files.
- `tools/audit_project.py` passed (`assets=224`, `src_files=56`, 0 issues).
- `tools/verify_assets.tscn` passed 672 checks.
- `tools/verify_rebalance.tscn` passed 1,750 checks.
- `tools/verify_ui_redesign.tscn` passed 49 checks.

### Critic findings and root-cause fixes
- Finding. Replacing `load("res://src/entities/enemies/sector_1/shadow_bat.gd")` in `base_enemy.gd` with `ShadowBat.new()` would create a circular `class_name` parse dependency because `ShadowBat` extends `BaseEnemy`.
- Root-cause fix. Kept dynamic `load()` on the updated `sector_1/shadow_bat.gd` path so `BaseEnemy` compiles without a cycle.

## Stage 4. Documentation and final verification

Goal. Provide an asset and code quick-finder document, finalize progress and changelog records, and pass all automated checks plus a live main-scene boot.

### Deliverables
- Wrote [README.md](README.md) with folder map, asset quick-finder table, source layout, and exact verification commands.
- Finalized [PROGRESS.md](PROGRESS.md) and [CHANGELOG.md](CHANGELOG.md).

### Before and after metrics
- `assets/` files (excluding `.import`). 273 before, 224 after (49 dead assets removed, 184 reorganized).
- `src/` files (excluding `.uid` and `.import`). 58 before, 56 after (2 orphan scripts removed, 14 enemy scripts grouped by sector).
- `tools/` files (excluding `.uid` and `.import`). 13 before, 17 after (added 4 verification files; isolated 9 Python art scripts and `.gdignore` in `tools/art_generators/`).
- `art_production_kit/` files. 162 before, 58 after (99 exact duplicates and 5 superseded v1 enemy drafts removed).
- Git-tracked cache noise. Removed 371 `.godot/` files and 21 `graphify-out/` files from the git index.

### Critic findings and root-cause fixes
- Finding. Stage 0 through Stage 2 entries in `PROGRESS.md` used non-portable `file:///tools/...` and `file:///src/...` links that break on relative repository views.
- Root-cause fix. Converted all in-repo links inside `PROGRESS.md` to repository-relative paths (`tools/...`, `src/...`).

### Final verification suite
- `python tools/audit_project.py` passed with 0 issues (`assets=224`, `src_files=56`).
- `tools/verify_assets.tscn` passed 672 checks.
- `tools/verify_rebalance.tscn` passed 1,750 checks.
- `tools/verify_ui_redesign.tscn` passed 49 checks.
- `src/main.tscn` headless smoke boot exited with code 0 and zero `ERROR` or `SCRIPT ERROR` lines.
- `git diff -- src/ui/run_summary_overlay.gd` returned empty output.
