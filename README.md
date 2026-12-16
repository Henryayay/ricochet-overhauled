# Ricochet Zero

Anime dark-fantasy kinetic pinball roguelite built in Godot 4.7 (`GL Compatibility`).

## Top-level folders

| Folder | Purpose |
| :--- | :--- |
| `assets/` | Runtime game assets loaded by Godot (`224` files excluding `.import`) |
| `src/` | Game scenes, GDScript gameplay code, UI, and shaders (`56` files excluding `.uid` and `.import`) |
| `tools/` | Headless verification scenes, static audit script, and `art_generators/` (`17` files excluding `.uid` and `.import`) |
| `art_production_kit/` | Reference sheets, concept art, raw source art, and Zone 2 master art (`58` files, ignored by Godot via `.gdignore`) |
| `docs/` | Game design document (`GAME_DESIGN_DOCUMENT.md`) |
| `addons/` | Installed Godot plugins (`godot_ai`) |

## Asset quick-finder (`assets/`)

All `224` runtime assets live in `assets/` under the directories below.

| Asset category | Path | Count | Primary loader |
| :--- | :--- | ---: | :--- |
| Title and arena backdrops | `assets/backgrounds/` | 3 | `SpriteLibrary.BACKDROP_SPECS` |
| Playable hero sprite sheets | `assets/heroes/sheets/` | 4 | `SpriteLibrary.HERO_SPECS` |
| Playable hero portraits | `assets/heroes/portraits/` | 4 | `SpriteLibrary.HERO_PORTRAIT_SPECS` |
| Sector 1 enemies and boss | `assets/enemies/sector_1/` | 7 | `SpriteLibrary.ENEMY_SPECS` |
| Sector 2 enemies and Leviathan parts | `assets/enemies/sector_2/` | 9 | `SpriteLibrary.ENEMY_SPECS` and `TILE_SPECS` |
| Player and enemy projectiles | `assets/combat/projectiles/` | 5 | `SpriteLibrary.PROJECTILE_SPECS` |
| Arena pickups | `assets/combat/pickups/` | 4 | `SpriteLibrary.PICKUP_SPECS` |
| Sector 1 arena tiles and altar | `assets/combat/tiles/sector_1/` | 4 | `SpriteLibrary.TILE_SPECS` |
| Sector 2 arena tiles and shrine | `assets/combat/tiles/sector_2/` | 5 | `SpriteLibrary.TILE_SPECS` |
| Rune, passive, evolution, and apex icons | `assets/icons/traits/` | 45 | `SpriteLibrary.get_trait_icon()` |
| Zone 1 Sanctuary buildings (T1 to T5) | `assets/sanctuary/zone_1/buildings/` | 30 | `SanctuaryTownWorld.load_building_tex()` |
| Zone 1 Sanctuary environment props | `assets/sanctuary/zone_1/env/` | 34 | `SanctuaryTownWorld.load_env_tex()` |
| Zone 2 Sanctuary buildings (T1 to T5) | `assets/sanctuary/zone_2/buildings/` | 30 | `SanctuaryTownWorld.load_building_tex()` |
| Zone 2 Sanctuary environment props | `assets/sanctuary/zone_2/env/` | 34 | `SanctuaryTownWorld.load_env_tex()` |
| UI fonts | `assets/fonts/` | 6 | `DarkFantasyTheme` |

## Source code layout (`src/`)

| Path | Count | Contents |
| :--- | ---: | :--- |
| `src/` | 2 | Entry scene (`main.tscn`) and controller (`main.gd`) |
| `src/arenas/` | 3 | Sector 1 crypt and Sector 2 sunken temple arenas |
| `src/autoload/` | 4 | `MetaManager`, `RunManager`, `VFXManager`, `AudioManager` |
| `src/entities/enemies/` | 2 | Shared `BaseEnemy` and `EnemyBullet` |
| `src/entities/enemies/sector_1/` | 7 | Sector 1 enemies, miniboss, and Crystal Warden boss |
| `src/entities/enemies/sector_2/` | 7 | Sector 2 enemies, miniboss, and Leviathan Sluice boss |
| `src/entities/pickups/` | 1 | `Pickup` entity |
| `src/entities/player/` | 3 | `Player` scene, controller, and `FocusRingDrawer` |
| `src/entities/player/weapons/` | 4 | Player projectiles and shockwave ring |
| `src/resources/` | 7 | `DataRegistry`, `SpriteLibrary`, and resource data classes |
| `src/systems/` | 2 | `TraitEngine` and `WaveSpawner` |
| `src/ui/` | 10 | `DarkFantasyTheme`, HUD, Hub, Sanctuary, Draft, Settings, Title, Summary, and debug panel |
| `src/vfx/` | 4 | `DamageNumber` and `.gdshader` effects |

## Verification commands

Run all Godot checks via `.tscn` scenes so autoloads initialize in boot order.

Static asset, script, and `.import` audit.

```powershell
python tools/audit_project.py
```

Asset integrity verification across `SpriteLibrary`, `DarkFantasyTheme`, and both Sanctuary zones.

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . res://tools/verify_assets.tscn --quit-after 60 2>&1 | Out-String
```

Gameplay balance and randomiser regression checks.

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . res://tools/verify_rebalance.tscn --quit-after 30 2>&1 | Out-String
```

UI layout, navigation, and HUD checks.

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . res://tools/verify_ui_redesign.tscn --quit-after 300 2>&1 | Out-String
```

Regenerate directory counts (`assets`, `src`, `tools`, `art_production_kit`) with PowerShell.

```powershell
@'
import os
for base in ("assets", "src", "tools", "art_production_kit"):
    total = sum(1 for _, _, fs in os.walk(base) for f in fs if not f.endswith((".import", ".uid")))
    print(f"{base}: {total}")
'@ | python -
```
