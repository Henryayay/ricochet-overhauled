# Changelog

All repository structure, asset layout, dead code removal, and verification milestones appear here.

## Stage 0. Baseline and verification levers

### Added
- `tools/verify_assets.gd` and `tools/verify_assets.tscn` for headless verification of all textures and fonts across both Sanctuary zones and all combat specs.
- `tools/audit_project.py` for static verification of `res://` literals, orphan assets, `.import` alignment, orphan scripts, and protected files.

### Critic findings and root-cause fixes
- Typed GDScript array extraction in `tools/audit_project.py` stopped at `Array[String]` instead of the array literal. Updated the pattern to match after `=` and re-verified the exact 51-issue baseline.

## Stage 1. Dead asset, script, and code subtraction

### Removed
- 8 unused fonts in `assets/fonts/` (`Cinzel-Bold`, `Jacquard24-Regular`, `PixelifySans`, `PlusJakartaSans-*`, `Silkscreen-*`) plus `.import` files.
- 6 unused UI panel and button PNGs in `assets/ui/` plus `.import` files and the empty `assets/ui/` directory.
- 22 unused Zone 1 Sanctuary PNGs (`chapel`, `spire`, `vault`, `war_hall` tiers 1 through 5, `plot_empty`, `plot_locked`) plus `.import` files.
- 13 retired trait icon PNGs (`chrono_surge`, `cryo_wake`, `gravity_snare`, `kinetic_leech`, `overclock_capacitor`, `phase_graze`, `prism_storm`, `seismic_resonance`, `shatter_nova`, `shockwave_brake`, `singularity_pinball`, `split_shot`, `wall_spark`) plus `.import` files.
- Orphan scripts `src/ui/forge_overlay.gd` and `src/resources/wave_data.gd` plus `.uid` files.
- Legacy Blood Forge upgrade shims and 4x4 plot wrapper methods in `src/autoload/meta_manager.gd`, plus dead `overclock_capacitor` and `chrono_surge` checks in `src/autoload/run_manager.gd` and `src/entities/player/player.gd`.

### Critic findings and root-cause fixes
- Preserved v2 save migration in `src/autoload/meta_manager.gd` by moving `LEGACY_GRID_COLS := 4` and `LEGACY_GRID_SIZE := 16` into local migration scopes before deleting class-level 4x4 grid fields.

## Stage 2. Semantic asset hierarchy

### Changed and reorganized
- Moved `bg_*.png` into `assets/backgrounds/`.
- Moved hero sheets and portraits into `assets/heroes/sheets/` and `assets/heroes/portraits/`.
- Moved Sector 1 and Sector 2 enemy sprites into `assets/enemies/sector_1/` and `assets/enemies/sector_2/`.
- Moved projectiles, pickups, and Sector 1 and Sector 2 arena tiles into `assets/combat/projectiles/`, `assets/combat/pickups/`, `assets/combat/tiles/sector_1/`, and `assets/combat/tiles/sector_2/`.
- Moved 45 active trait icons into `assets/icons/traits/`.
- Moved Zone 1 buildings and environment props into `assets/sanctuary/zone_1/buildings/` and `assets/sanctuary/zone_1/env/`, and Zone 2 buildings into `assets/sanctuary/zone_2/buildings/`.
- Updated `src/resources/sprite_library.gd` and `src/ui/sanctuary_town_world.gd` to load from the new hierarchy.

### Critic findings and root-cause fixes
- Audited all 218 `.png.import` files prior to relocation, confirmed uniform import parameters across all textures, and regenerated 184 `.import` files via `Godot.exe --headless --import`.
- Normalized Zone 1 and Zone 2 Sanctuary folder symmetry (`zone_1/{buildings,env}` and `zone_2/{buildings,env}`) and simplified `SanctuaryTownWorld` path resolution to `_active_zone_root()`.

## Stage 3. Enemy grouping, tooling, and repository hygiene

### Changed and reorganized
- Moved Sector 1 enemy scripts and `.uid` siblings into `src/entities/enemies/sector_1/` and Sector 2 enemy scripts and `.uid` siblings into `src/entities/enemies/sector_2/`.
- Updated `src/entities/enemies/base_enemy.gd` to load `res://src/entities/enemies/sector_1/shadow_bat.gd`.
- Moved 9 Python art generators into `tools/art_generators/` and added `tools/art_generators/.gdignore`.
- Moved `art_production_kit/zone2_art_staging/raw_masters/` and `previews/` into `art_production_kit/zone_2/` and deleted the empty staging directory.
- Added `graphify-out/` and `addons/.godot_ai_update/` to `.gitignore`, untracked `.godot` and `graphify-out` from git, and updated `exclude_filter` in `export_presets.cfg`.

### Removed
- Deleted 99 byte-for-byte duplicate PNGs and 5 superseded v1 enemy drafts (`coral_urchin`, `reef_moth`, `relic_walker`, `sunken_idol`, `tide_scarab`) from `art_production_kit/zone2_art_staging/`.

### Critic findings and root-cause fixes
- Kept `load("res://src/entities/enemies/sector_1/shadow_bat.gd")` in `src/entities/enemies/base_enemy.gd` instead of `ShadowBat.new()` to avoid a circular `class_name` parse dependency with `ShadowBat extends BaseEnemy`.

## Stage 4. Documentation and final verification

### Added
- Added `README.md` with top-level folder map, asset quick-finder table, source layout, and verification commands.

### Critic findings and root-cause fixes
- Fixed non-portable `file:///tools/...` and `file:///src/...` links in `PROGRESS.md` to repository-relative paths so links resolve across local tools and git hosts.
