# Ricochet Zero — AI Art Production Framework & Zone Creation Guide

> **Purpose:** Feed this document together with the images in `reference_sheets/` and the 1:1 sprites in `raw_assets/` (and `manifest.json`) to any AI art tool or coding/pixel-art agent to **upgrade existing sprites** and **design brand-new dungeon zones, enemies, bosses, and heroes** that drop cleanly into Godot 4.7 without breaking hitboxes, shaders, or combat readability.

---

## 1. What Is Included in This Kit (`art_production_kit/`)

| Path | Contents | Best Used For |
| :--- | :--- | :--- |
| `reference_sheets/01_characters_reference_6x.png` | All 4 heroes (6 frames each) upscaled 6× nearest-neighbor with pose labels, 1px safe-padding guides & color swatches | Feeding to vision/image-gen AIs so pixel art is crystal-clear |
| `reference_sheets/02_enemies_reference_5x.png` | All 7 enemies & bosses (2 frames each) with hitbox circles, front-shield arcs, facing rules & a **1:1 uniform scale lineup** | Teaching another AI exact silhouette hierarchy & rotation rules |
| `reference_sheets/03_arena_sector1_composite_2x.png` | Side-by-side **Bare Sector 1 Arena** (with HUD/Boss safe lanes) + **Populated Live Combat Scale Mockup** | Teaching proportion, arena geometry, and 3-layer color contrast |
| `reference_sheets/04_tiles_projectiles_palette.png` | Single + 3×3 seamless tile previews, all projectiles & pickups at 6×, and the complete **39-color Master Palette Card** | Matching palette ramps, tiling seams, and bullet contrast |
| `raw_assets/characters/*.png` | Original 1:1 pixel-art PNGs (`192×32`) | Direct drop-in reference / sprite-sheet template |
| `raw_assets/enemies/*.png` | Original 1:1 pixel-art PNGs (`48×24` to `128×64`) | Direct drop-in reference / sprite-sheet template |
| `raw_assets/arena/*.png` | Original 1:1 tiles (`tile_floor.png`, `tile_wall.png`, `tile_bumper.png`) + `sector1_arena_render_1x_360x640.png` | Seamless tiling & exact `360×640` viewport reference |
| `raw_assets/projectiles_and_pickups/*.png` | Original 1:1 combat projectiles & loot drops | Maintaining Layer 2 vs Layer 3 readability |
| `manifest.json` | Machine-readable JSON spec of every sprite dimension, animation frame, hitbox radius, arena rect & hex palette | Feeding to AI coding/pixel-art generation scripts |

---

## 2. Core Aesthetic Direction & Non-Negotiable Visual Rules

### 2.1 Visual Identity
- **Genre & Mood:** Gritty Dark-Fantasy Kinetic Pinball Roguelite (inspired by *Dead Cells* & *Enter the Gungeon*).
- **Materials & Shading:** Torchlit weathered crypt stone, heavy 4-tone riveted iron/steel, dark hooded cloaks, tarnished brass/gold trim, molten embers, and sharp arcane cyan highlights.
- **Linework:** Crisp **1px `#08060A` ink outline** on all sprites (no soft anti-aliased edges, no drop shadows baked into sprite PNGs — the engine draws ground shadows procedurally).
- **Rendering Mode:** Godot 4.7 (`GL Compatibility`, `canvas_items` stretch, `Nearest` texture filter, portrait logical viewport **`360×640`**). Every asset must be **pixel-crisp RGBA8 PNG** with clean alpha (`0` or `255`, avoid semi-transparent fuzzy borders on entities).

### 2.2 The Strict Three-Layer Color Contrast Rule (CRITICAL!)
Ricochet Zero runs at up to `545 px/s` bounce velocity with dense bullet patterns. Any new art or new zone **MUST** obey this luminance & hue separation:

1. **Layer 1 — Arena Floor & Outer Masonry (Low Value, Low Saturation):**
   - Dark, muted stone/metal/ground surfaces (luminance ~`10%–26%`, e.g., `#161418`–`#3B353D`).
   - Low internal contrast between mortar lines and stone faces so floor detail never looks like bullets or pickups.
   - *Engine note:* `sector1_dungeon.gd` multiplies `_wall_tex` by `Color(0.76, 0.72, 0.68)` and `_floor_tex` by `Color(0.84, 0.80, 0.76)`. Keep new zone floor tiles slightly muted and cohesive.
2. **Layer 2 — Playable Heroes, Friendly Projectiles & Weak Spots (High-Value Focal Hues):**
   - Crisp silhouettes with hero-specific accent hues (**Arcane Cyan** `#3898B0`/`#8BE3F2`, **Forge Ember/Gold** `#F58220`/`#F2C96B`, **Arcane Violet** `#A668C4`, **Jade XP** `#2EE69B`).
   - Heroes receive a live 1px dynamic outline from `player_charge_outline.gdshader` that shifts color by bounce charge tier:
     - **Tier 0:** Warm Ivory (`#F5EDE0`)
     - **Tier 1 (1 bounce):** Vivid Arcane Cyan (`#2EEBFF`)
     - **Tier 2 (2 bounces):** Blazing Forge Gold (`#FFCC2E`)
     - **Tier 3 (MAX):** Molten Crimson-Orange (`#FF471F` pulsing)
     - **Tier 4 / Overdrive:** Solar White-Gold (`#FFF7AD`)
3. **Layer 3 — Enemy Bullets, Lasers & Spiked Hazards (Exclusive Danger Palette):**
   - Strictly reserved for **Crimson (`#CE2B28` / `#FF3B30`)** and **Hot Magenta (`#FF2E7E`)** with **pure White (`#FFFFFF`) or Ember-White (`#FFF7E8`)** hot cores.
   - **Never** put bright glowing magenta/red dots or orbs on arena floors or passive props where players could mistake them for lethal bullets.

---

## 3. Master Dark-Fantasy Color Palette (39 Swatches)

| Material Ramp | Darkest → Lightest Hex Codes | Usage |
| :--- | :--- | :--- |
| **Ink & Core** | `#08060A` (Outline) · `#120E14` (Deep Ink) · `#FFF7E8` (Warm White) | 1px outlines, deep cavities, muzzle/core flashes |
| **Crypt Stone** | `#161418` · `#1F1C21` · `#2A262C` · `#3B353D` · `#524A52` | Floor flagstones, wall masonry, obelisk body |
| **Iron & Steel** | `#1B1D22` · `#2E3138` · `#4B505A` · `#767D8A` · `#B6BECB` | Armor, tower shields, grates, weapons, bumpers |
| **Cloak Slate** | `#15171F` · `#232734` · `#363D4F` · `#535D75` | Hooded cloaks, shadowy fabrics, dark leather |
| **Bone** | `#786E62` · `#B8AB98` · `#E6DCC8` | Skull masks, crypt reliquaries, bone crests |
| **Crimson (Danger)** | `#4A0E12` · `#8C191F` · `#CE2B28` · `#FF5D47` (+ `#FF2E7E` / `#FF3B30`) | Enemy bullets, eyes, visors, Torin's deep armor plate |
| **Ember / Fire** | `#6E240B` · `#C24914` · `#F58220` · `#FFD166` | Torches, furnace cores, flak shells, rune glyphs |
| **Gold / Brass** | `#6E4B16` · `#B8862D` · `#F2C96B` | Boss crowns, baldric straps, gilded trim, shards |
| **Arcane Cyan** | `#16485A` · `#3898B0` · `#8BE3F2` (+ `#22DBFF`) | Vael accents, rail bolts, rear weak-spot cores |
| **Shadow Violet** | `#201228` · `#3D214C` · `#68397E` · `#A668C4` | Bat wings, Vesper cloak, arcane/teleport effects |

---

## 4. Technical Sprite Specifications & Engine Gotchas

### 4.1 Playable Heroes (`192×32` horizontal strips = `6` frames of `32×32`)

| File | Display Name | Role / Archetype | Status | Weapon | Accent / Secondary |
| :--- | :--- | :--- | :---: | :--- | :--- |
| `kip_sheet.png` | **Vael** | Precision Sniper-Assassin (hooded crypt stalker) | Playable | Runed Rail-Lance | `#73D1EB` / `#EBB857` |
| `bramble_sheet.png` | **Torin** | Heavy Recoil-Brawler (ironclad great-helm breacher) | Playable | Cinder Blunderbuss | `#EB572E` / `#F5B842` |
| `vesper_sheet.png` | **Vesper** | Blood-Moon Blade (hooded obsidian chakram assassin) | Planned / WIP | Obsidian Chakrams | `#B85CE0` / `#EBE0F0` |
| `volt_sheet.png` | **Marrow** | The Iron Reliquary (bound knight-automaton) | Planned / WIP | Storm Pylons | `#EBAD38` / `#52D1C2` |

**Exact 6-Frame Strip Layout (`SpriteLibrary.get_hero_frames`):**
- **Frame 0 & 1 (`x = 0..63`):** `idle_focus` (`4 fps` loop) — Ready combat stance / subtle breathing bob (`1px` vertical shift) while aiming.
- **Frame 2 & 3 (`x = 64..127`):** `flight_dash` (`12 fps` loop) — Leaning forward (`+2px` right) with streaming cloak/ember trail during high-speed pinball launch.
- **Frame 4 (`x = 128..159`):** `wall_squish` (`1 fps`, held `~50ms`) — Compressed impact squash pose on wall bounce.
- **Frame 5 (`x = 160..191`):** `brake_fire` (`1 fps`, held `~140ms`) — Weapon recoil discharge pose with bright muzzle flash on the right (`+X`).

**CRITICAL HERO GOTCHAS:**
1. **Default Facing = RIGHT (`+X`):** The engine flips the sprite via `flip_h = velocity.x < 0.0`.
2. **Mandatory 1px Transparent Padding Inside Every `32×32` Cell:** `player_charge_outline.gdshader` samples neighboring pixels clamped per cell (`floor(UV.x * 6.0)`). If opaque pixels touch row `0`, row `31`, or the cell seam (`x % 32 == 0` or `31`), the dynamic charge outline gets clipped flat on that edge! Keep artwork inside `x: 1..30`, `y: 1..30` of each `32×32` cell.
3. **Physics Hitbox:** Circle radius **`12 px`** centered at `(16, 16)`. The engine draws a procedural elliptical shadow at `y + 12 px`.

---

### 4.2 Enemies & Bosses (Horizontal `2`-Frame Strips, `5 fps` Loop)

| File | Current In-Game Name | Role | Sheet Size | Frame Size | Collision `r` | Rotates to Facing? | Orientation & Readability Rule |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `shadow_bat.png` | Shadow Bat *(Crypt Razorwing)* | Swarmer | `48×24` | `24×24` | `10 px` | No | Upright front view; flapping wings (`F0` up, `F1` down), bone skull mask, crimson eyes |
| `shield_slime.png` | Ironclad Vanguard | Front Shield | `64×32` | `32×32` | `14 px` | **YES (`+X`)** | **Top-down facing RIGHT (`+X`)**: heavy riveted tower shield on `+X`, glowing cyan/ember weak-spot core on `-X` (back) |
| `rune_totem.png` | Cursed Obelisk *(Rune Totem)* | Live Bumper | `56×28` | `28×28` | `14 px` | No | Upright octagonal chained stone monolith; pulsing carved center rune |
| `lantern_eye.png` | Brazier Watcher *(Lantern-Eye)* | Sniper | `48×24` | `24×24` | `11 px` | No | Upright floating wrought-iron lantern cage with glowing furnace core & crimson slit eye |
| `puffer_shroom.png` | Spiked Caltrop Fiend *(Puffer-Shroom)* | Spiked Hazard | `48×24` | `24×24` | `12 px` | No | Upright/radial 8-spike charred iron naval-mine / caltrop with crimson core fissures (clearly signals "DO NOT RAM!") |
| `royal_slime.png` | **Dread Ironlord** | Wave 5 Mini-Boss | `88×44` | `44×44` | `21 px` | **YES (`+X`)** | **Top-down facing RIGHT (`+X`)**: spiked kite shield on `+X`, horned gilded helm, exposed glowing weak core on `-X` |
| `crystal_warden.png` | **The Obsidian Warden** | Wave 10 Boss | `128×64` | `64×64` | `28 px` | **YES (`+X`)** | **Top-down facing RIGHT (`+X`)**: towering obsidian carapace + gilded armor wings, front shield plates on `+X`, exposed rear arcane crystal battery on `-X` |

**CRITICAL ENEMY GOTCHAS:**
1. **Top-Down Rotation Rule for Shielded Enemies:** Any enemy with `rotate_sprite_to_facing = true` (`shield_slime`, `royal_slime`, `crystal_warden`, and any future shielded enemy) rotates freely `0°–360°` around its center in Godot (`_sprite.rotation = facing_dir.angle()`).
   - **FRONT SHIELD MUST BE ON THE RIGHT (`+X`)**
   - **REAR WEAK SPOT MUST BE ON THE LEFT (`-X`)** (players deal `1.5×`–`2.0×` bank-shot/flank crits here, and the engine overlays a pulsing cyan glow at `-facing_dir * (r * 0.78)` and a front shield arc at `r + 3.5`).
2. **Engine Overlays You Should NOT Bake Into the Sprite:**
   - Ground shadow (drawn procedurally under every enemy)
   - White hit-flash (`hit_flash.gdshader`)
   - Elite aura rings & badges (`[ARMOR]`, `[BLINK]`, `[SPLIT]`, `[RAGE]`, `[VOLLEY]`)
   - Status effects (Frost ring + ice spikes, Bleed droplets, Burn embers, Mark crosshair, Stun stars)
   - Front shield energy arc & HP bar
3. **Silhouette Clarity:** Keep each enemy silhouette unmistakably distinct at `1:1` scale (`24px`–`64px` inside a `360×640` viewport): Bat = wide wings, Caltrop = sharp 8-point spikes, Totem = solid octagon, Lantern = vertical iron cage, Vanguard = flat front shield wall.

---

### 4.3 Projectiles & Pickups (Single Static PNGs)

| File | Size | Layer / Role | Notes |
| :--- | :---: | :--- | :--- |
| `proj_rail_bolt.png` | `24×10` | Layer 2 (Friendly) | Oriented pointing RIGHT (`+X`); cyan/white piercing lance bolt |
| `proj_flak_pellet.png` | `10×10` | Layer 2 (Friendly) | Hot ember/white-core shotgun pellet |
| `proj_spark_bolt.png` | `14×8` | Layer 2 (Friendly) | Pointing RIGHT (`+X`); gold/white wall-spark dart |
| `proj_enemy_orb.png` | `12×12` | Layer 3 (Danger) | Crimson/magenta sphere with pure white center + dark outline |
| `proj_enemy_needle.png` | `18×6` | Layer 3 (Danger) | Pointing RIGHT (`+X`); sharp crimson/ember sniper dart |
| `pickup_xp.png` | `12×12` | Loot | Bright emerald/mint diamond (`#2EE69B`) |
| `pickup_shard.png` | `12×12` | Loot | Bright burnished gold shard (`#FFCB3B`) |
| `pickup_fusion_core.png` | `18×18` | Rare Loot | Ornate gold + cyan arcane core |
| `pickup_heal.png` | `14×14` | Loot | Ruby potion / crimson-pink heart gem |

---

## 5. Arena Architecture & Guide to Creating New Zones

### 5.1 Current Arena Geometry (`Sector1Dungeon`)
Every combat arena runs inside a **`360×640` portrait** logical coordinate space:
- **Playable Octagonal Arena:** `ARENA_RECT = Rect2(16, 44, 328, 560)` with **`CHAMFER_SIZE = 34.0`** (45° corner bevels eliminate dead 90° pinball corner traps!).
- **Outer Masonry Backdrop:** Oversized `Rect2(-128, -256, 616, 1152)` tiled with `tile_wall.png` so tall mobile screens (`20:9` / `21:9`) and camera shake/zoom never show black void edges.
- **HUD Safe Lanes (Do NOT place vital focal props here):**
  - **Top HUD Lane:** `y = 0 .. 44`
  - **Boss HP Bar Clearance:** `y = 44 .. 74`
  - **Bottom Margin:** `y = 608 .. 640`
- **Bumper Layout Presets** (all arenas support 6 randomized bumper layouts):
  - `classic_crypt` (open floor), `twin_pillars` (2 bumpers), `diamond_vault` (4 bumpers), `funnel_gates` (4 bumpers), `cross_bastion` (3 bumpers), `prism_triad` (3 bumpers).
- **Dynamic Procedural Layers Drawn Over the Floor:**
  1. `tile_wall.png` (`32×32` seamless outer backdrop)
  2. `tile_floor.png` (`32×32` seamless chamfered octagon floor)
  3. Subtle carved floor sigil at `(180, 324)` (radius `78px` / `54px`, low opacity `~14%–18%`)
  4. Persistent blood spatters & construct ash decals (`DecalLayer`)
  5. Beveled 3-layer perimeter rim (`8px` dark ink, `4.5px` mid-stone/iron, `1.5px` worn highlight)
  6. 4 corner chamfered light fixtures (currently iron torch sconces + warm flickering light pools)
  7. Blood Moon crimson overlay + wall impact spark pulses (`DynamicFxLayer`)
  8. Interactive floor props (`tile_bumper.png` `28×28`, Cursed Altar `~24×16`)

### 5.2 Planned Future Zones (From GDD) & How to Design Any New Zone
From `docs/GAME_DESIGN_DOCUMENT.md`:
- **Zone 1 — Mossy Rune Pit / Dark Crypt Vault *(Current)*:** Weathered charcoal flagstones, rough-hewn masonry, forged iron & ember bumpers, warm orange corner torches.
- **Zone 2 — Clockwork Pinball Crypt *(Planned)*:** Tarnished brass & dark bronze floor plates, gear-etched riveted wall masonry, glowing copper-teal elastic bumpers, side-wall steam/wind vents, warm amber-gold corner lamps.
- **Zone 3 — Arcane Prism Sanctum *(Planned)*:** Polished dark obsidian floor slabs with faint amethyst veins, runed monolith walls, crystalline prism bumpers, violet/indigo arcane braziers, central gravity-well sigil.

### 5.3 Complete "New Zone Art Pack" Deliverable Checklist
When asking another AI to create a brand-new zone (e.g., `sector_2` Clockwork Crypt, `sector_3` Prism Sanctum, or custom biomes like Sunken Ossuary / Magma Foundry / Frost Citadel), have it deliver this exact self-contained pack:

1. **Environment Tiles (Mandatory):**
   - `tile_floor_<zone>.png` — **`32×32` seamless** (low luminance `10%–24%`, low internal contrast, must wrap cleanly horizontally & vertically in a 3×3 grid!)
   - `tile_wall_<zone>.png` — **`32×32` seamless** (slightly darker/heavier texture than floor so arena boundary reads immediately)
   - `tile_bumper_<zone>.png` — **`28×28` transparent RGBA8** (circular/octagonal bumper centered at `14,14`, 1px `#08060A` outline, bright center core that pops against Layer 1 floor)
   - *(Optional upgrade)* **Corner Sconce / Hazard / Altar Props** (`16×16` to `32×32`, 2-frame animation) & **Perimeter Rim Color Spec** (3 hex colors: outer shadow, bevel body, inner highlight + corner light RGB).
2. **Zone Bestiary Roster (Recommended: 4–5 Standard Enemies + 1 Mini-Boss + 1 Sector Boss):**
   - 1× **Swarmer** (`48×24`, 2 frames of `24×24`, upright, `r=10`)
   - 1× **Front-Shield Bruiser** (`64×32`, 2 frames of `32×32`, **rotates facing `+X`**, shield right / weak core left, `r=14`)
   - 1× **Live Bumper / Tank** (`56×28`, 2 frames of `28×28`, upright, `r=14`)
   - 1× **Ranged Sniper** (`48×24`, 2 frames of `24×24`, upright, `r=11`)
   - 1× **Spiked / Anti-Ram Hazard** (`48×24`, 2 frames of `24×24`, upright, spiky silhouette, `r=12`)
   - 1× **Wave 5 Mini-Boss** (`88×44`, 2 frames of `44×44`, **rotates facing `+X`** if shielded, `r=21`)
   - 1× **Wave 10 Sector Boss** (`128×64`, 2 frames of `64×64`, **rotates facing `+X`** if shielded, `r=28`)
3. **Zone Palette & Lighting Spec:**
   - 5-tone Ground/Wall ramp (Layer 1 — muted!)
   - 4-tone Primary Zone Material ramp (e.g., Tarnished Brass, Frosted Slate, Basalt)
   - Corner light glow RGB + floor sigil tint + Blood Moon tint compatibility check
   - Verification that **Layer 3 Danger Bullets (`#FF2E7E` / `#FF3B30` with white core)** still pop at `>70%` contrast over the new floor!

---

## 6. Ready-to-Use Prompts for Feeding to Another AI

### Prompt A — Upgrading Existing Characters & Enemies (Higher-Craft Pixel Art)
> Attach `01_characters_reference_6x.png`, `02_enemies_reference_5x.png`, `04_tiles_projectiles_palette.png`, and `ART_PRODUCTION_BRIEF.md`.

```text
You are the lead pixel artist for Ricochet Zero, a gritty dark-fantasy kinetic pinball roguelite (Dead Cells / Enter the Gungeon aesthetic) running in Godot 4.7 at 360x640 portrait resolution with Nearest-neighbor pixel filtering.

I have attached the current sprite reference sheets, master 36-color palette, and technical brief. Your job is to redesign and upgrade the pixel art to studio-grade hand-crafted pixel art (richer silhouettes, crisp cluster shading, hue-shifted 4-tone ramps, expressive key poses, zero pillow shading or noisy dithering) while strictly obeying every engine constraint:

1. EXACT DIMENSIONS:
   - Heroes: 192x32 horizontal PNG (6 frames of 32x32): [0,1] idle_focus, [2,3] flight_dash, [4] wall_squish, [5] brake_fire. Default facing RIGHT (+X). MUST leave a 1px transparent margin around all 4 edges of every 32x32 cell for the dynamic charge outline shader.
   - Enemies: 2-frame horizontal PNGs matching exact native sizes (24x24, 28x28, 32x32, 44x44 mini-boss, 64x64 boss).
2. ORIENTATION LOCK:
   - Ironclad Vanguard (32x32), Dread Ironlord (44x44), and The Obsidian Warden (64x64) rotate dynamically in top-down space. Draw them facing RIGHT (+X) with their heavy shield on the RIGHT (+X) and an unmistakable glowing cyan/arcane weak-spot core on the LEFT (-X).
3. LINEWORK & CONTRAST:
   - Crisp 1px #08060A outline, no anti-aliasing, no baked ground shadows.
   - Respect the Three-Layer Contrast Rule (keep enemy danger accents distinct; never muddle silhouettes).

First, propose upgraded visual designs for [HERO / ENEMY NAME], then output both the 1:1 native transparent PNG sprite sheet and an 8x nearest-neighbor preview.
```

### Prompt B — Designing a Brand-New Dungeon Zone (Tiles, Arena Look & Bestiary)
> Attach `03_arena_sector1_composite_2x.png`, `02_enemies_reference_5x.png`, `04_tiles_projectiles_palette.png`, and `ART_PRODUCTION_BRIEF.md`.

```text
You are the Art Director & Pixel Artist for Ricochet Zero (360x640 portrait dark-fantasy pinball roguelite in Godot 4.7).

Using the attached Sector 1 Arena Composite, Bestiary Reference, Palette Sheet, and Technical Brief as our production framework, design a complete new playable zone:
- Zone Name / Theme: [e.g., "Sector 2: Clockwork Pinball Crypt" / "Sunken Bone Ossuary" / "Ashen Magma Foundry"]

Deliver the full Zone Production Pack strictly matching our engine specs:
1. ZONE PALETTE & LIGHTING SPEC:
   - Layer 1 Ground/Wall ramp (5 dark, desaturated tones so bright crimson/magenta enemy bullets with white cores remain 100% readable).
   - Perimeter rim colors (3 strokes) + 4 chamfered corner light fixture colors & floor sigil motif.
2. SEAMLESS ARENA TILES (1:1 pixel-crisp PNGs + 3x3 tiled verification):
   - tile_floor_<zone>.png (32x32 seamless)
   - tile_wall_<zone>.png (32x32 seamless)
   - tile_bumper_<zone>.png (28x28 transparent, centered r=15px bumper)
3. ARENA MOCKUP (360x640 logical, 2x crisp preview):
   - Exact chamfered octagon ARENA_RECT=(16,44,328,560), CHAMFER=34px, respecting Top HUD (y=0..44) and Boss Bar (y=44..74) safe lanes, with sample heroes/enemies at 1:1 scale to prove readability.
4. ZONE BESTIARY (2-frame horizontal sheets, crisp #08060A outlines):
   - Swarmer (48x24), Front-Shield Bruiser (64x32, rotates facing +X with +X shield & -X weak core), Live Bumper (56x28), Sniper (48x24), Spiked Hazard (48x24), Wave 5 Mini-Boss (88x44), and Wave 10 Sector Boss (128x64).
```
