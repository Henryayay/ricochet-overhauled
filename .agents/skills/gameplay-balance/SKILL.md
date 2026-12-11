---
name: gameplay-balance
description: >-
  Gameplay balance philosophy, numerical budgets, scaling curves, randomiser
  conventions, and verification checklist for Ricochet Zero. Use whenever
  designing, adding, or tuning heroes, weapons, runes, passives, evolutions,
  apex hybrids, enemies, elites, bosses, Sanctuary buildings/zones, arena
  layouts, wave themes, or floor events.
---

# Ricochet Zero — Gameplay Balance & New Content Guide

Apply these budgets and invariants to every new gameplay feature so runs remain challenging, skill-expressive, and replayable rather than degenerating into late-game god-mode.

---

## 1. Core Pacing Targets (*Hard-Earned Mastery*)

| Milestone | Target Runs | Expected Town State |
| :--- | :--- | :--- |
| First wall (F3–F4) | Run 1 (fresh save) | Empty / 1× T1 building (`~50–75 SHD` per run) |
| Floor 5 Mini-Boss clear | ~3–5 runs | Several T2 buildings |
| Floor 10 Sector Boss clear | ~10–15 runs | T3–T4 town, 4th Rune slot unlocked |
| T5 Landmarks & deep Endless (F15+) | 30+ runs | T4–T5 town, Apex Hybrids & 5th Rune slot |

---

## 2. Heroes & Weapons (*Pure Sniper Precision*)

When adding a new Hero or Weapon:

1. **Hitboxes & Spread:**
   - Rail/beam weapons: `beam_half_width` around `4.0 + charge_tier * 1.0` px; enemy collision tolerance `~enemy_rad * 0.55`.
   - Multi-pellet/shotgun weapons: keep pellets tight (`4 / 6 / 8` across `18° / 24° / 30°`, radius `3.5–4.5 px`) and give pellets `1` wall/bumper bounce so bank angles stay rewarding.
   - Never add screen-covering bursts, wide cones (`> 35°`), or auto-aiming shots.
2. **Bank-Shot Crit Contract:**
   - Every projectile or melee/beam hit MUST pass `is_bank_shot: bool` into `BaseEnemy.take_hit(..., is_bank_shot)`.
   - Direct non-flank hits (`is_bank_shot = false`) roll **`0%` random crit** (`1.0×` flat).
   - Wall/bumper-reflected hits (`is_bank_shot = true`, or Ram at `charge_tier >= 2`) gain `+20%` base damage and roll `0.55 + total_crit_chance` for amber `BANK <DMG>!` crits (chance above `1.0` overflows into Crit DMG).
   - Bounce damage bonus target: `+18%` per bounce (not `+30%+`).
3. **Charge Scaling:**
   - Reuse `RunManager` Charge Tier multipliers (`1.0 / 1.45 / 2.10 / 2.85`) rather than stacking unbounded quadratic hero multipliers.

---

## 3. Runes, Passives, Evolutions & Apex Hybrids

When adding new traits or fusions in `DataRegistry` / `TraitEngine` / `RunManager`:

1. **Zero Auto-Homing / Zero Screen-Wide Auto-Strikes:**
   - Procs must shoot along the player's aim vector, velocity/impact vector, or reflected geometry (`-bullet_vel`, `±0.22 rad` spread lances, `±0.26 rad` piercing wall-bouncing daggers). Never query "nearest enemy" to auto-snap damage across the arena.
2. **Tight AoE & Proc Budgets:**
   - Standard Rune AoE radii: `28–48 px` max (reference: Void `32/40/48 px`, Hemopyre `28 px`, Parry `32/38/44 px`, Burn death splash `26 px`, Flak slag `20 px`).
   - Chain/lightning jump range: `<= 78 + 12 * lv` px (`90/102/114 px`); pierce/lance target cap `<= 2`.
   - Tier-1/Tier-2 Evolution AoEs: `<= 54 px` pull / `<= 50 px` burst.
   - Metered procs (e.g., Blood Surge): require meaningful buildup (`cost >= 18.0`, not rapid free triggers).
   - Echo/clone abilities: cap at `1` echo beam/copy.
3. **Passive Scaling Ceiling (Lv.1 / Lv.2 / Lv.3):**
   - Keep Lv.3 passive multipliers modest (`~1.32×–1.55×` max; reference: Glass Fang `1.18/1.32/1.48`, Deadeye/Iron Spurs `+18%/+36%/+55%`, Ricochet `+12%/+24%/+38%`, Toll Shard `+10%/+20%/+32%`).
4. **Slot & Draft Economy:**
   - Tier-1 Evolutions and Tier-2 Apex Hybrids occupy `1` Rune slot each (`equipped_runes.size() + evolved_runes.size() + apex_hybrids.size()`).
   - Draft `EVO PAIR!` front-loading scales with Alchemist (`25%` at T0 → `40%` at T2 → `65%` cap at T5; never guaranteed `100%`), while Rare Runes (`0.15 → 1.00` weight) remain draftable from Run 1 at low odds across all levels.
   - Keep XP pacing aligned with `45 + (lv - 1) * 32 + pow(max(lv - 2, 0), 1.35) * 14`.
   - Sync every new/changed stat in `src/resources/data_registry.gd` tooltips and `docs/GAME_DESIGN_DOCUMENT.md`.

---

## 4. Enemies, Elites & Bosses

When adding new Enemies, Affixes, or Bosses (inheriting `BaseEnemy`):

1. **Damage & Depth Lethality:**
   - All enemy attacks deal **`1 HP`** damage — scale danger via speed and pattern pressure, never multi-HP one-shots.
   - Multiply fire/attack cooldowns by `get_depth_cadence_multiplier()` (`1.0` on F1–F5, scaling down to `0.65` at high floors, `×0.85` during Blood Moon).
   - Spawn all enemy projectiles through `BaseEnemy.spawn_bullet()` so `get_depth_bullet_speed_multiplier()` (`1.0 → 1.25` from F6+) applies automatically.
2. **Elites & Affixes:**
   - Support multi-affix checks via `has_affix(id)` rather than `elite_affix == id` so F12+ **Dual-Affix Elites** (`50% → 100%` chance) compose cleanly with `[TAG1+TAG2]` badges.
   - Non-boss Elites have `fusion_core_drop_chance = 0.15` (never `guaranteed_fusion_core = true`). Guaranteed Fusion Cores are reserved for Mini-Bosses / Bosses (and high-risk events like Cursed Altar).
   - Elite Blueprint drop chance stays `10%` base (`16%` with Market T3).
3. **Loot Budget (Shard & XP Baseline):**
   - Swarmers: `1 SHD`, `~7–8 XP`
   - Ranged / Hazard units: `2 SHD`, `~14–15 XP`
   - Heavy / Tank / Support units: `3 SHD`, `~17–20 XP`
   - Mini-Boss (F5): `~20 SHD`, `~105 XP`, guaranteed Fusion Core
   - Sector Boss (F10): `~55 SHD`, `~220 XP`, guaranteed Fusion Core
   - Depth Shard scaling: `+6%` per floor; wave-clear Shard bonus: `3 + current_wave`.

---

## 5. Sanctuary Trades, Zones & Meta Economy

When adding new Trades, Buildings, or Zone progression in `MetaManager` / `SanctuaryOverlay`:

1. **Flattened Power Curve:**
   - Reuse `TIER_POWER = [0.0, 1.0, 2.0, 3.5, 5.5, 8.0]` and Option-A (only best tier per trade grants combat stats; extras feed Town Prosperity capped at `MAX_TOWN_PROSPERITY_BONUS = 0.15`).
2. **Non-Resetting Costs & Dual-Cost Merges:**
   - T1 base costs `45–55 SHD` with `+14–16` step scaling off cumulative tier-units ($\sum 2^{\text{tier}-1}$) via `get_building_tier_units()` so merging twins never lowers T1 prices.
   - Enforce dual-cost merges: `T1→T2: 45 SHD`, `T2→T3: 130 SHD + 2 BP`, `T3→T4: 280 SHD + 5 BP`, `T4→T5: 550 SHD + 10 BP`.
3. **Deep Milestone Gates:**
   - Gate high-impact meta unlocks at **T3–T5** (e.g., 4th Rune Slot at T3, Apex Hybrids & Divine Blood Shield at T4, 5th Rune Slot at T5; Rare Runes remain draftable from T0 at low `0.15` weight scaled by Alchemist) — never hand out endgame power at T1–T2.

---

## 6. Lean Combat Randomiser (Layouts, Themes & Events)

When adding Arena Layouts, Wave Themes, or Special Floor Events:

1. **No Extra Pre-Run Menus:** Keep runs snappy — roll modifiers automatically per floor and broadcast via `RunManager.floor_modifiers_changed` to the non-blocking `CombatHUD` toast banner (auto-hidden when Boss HP bar is active).
2. **Bag-Shuffled Non-Repeating Pools:**
   - Add new layouts to `LAYOUT_POOL` and `apply_arena_layout()`. Keep F1 warm-up and Boss floors (F5, F10, multiples of 5) on `classic_crypt`.
   - Record every obstacle center synchronously in `_layout_bumper_positions` so `get_safe_spawn_point()` guarantees enemy/prop clearance immediately on the same frame. Clear all floor props in `clear_floor_props()` on floor descend / run reset.
   - Add new wave themes to `THEME_POOL` with explicit floor-tier gating (don't leak late-game enemies onto F1–F2).
3. **Rare Special Events:**
   - Add new events to `EVENT_POOL` under the existing `SPECIAL_EVENT_CHANCE = 0.22` and `SPECIAL_EVENT_COOLDOWN = 2` (F3+ non-boss floors only, never consecutive).
   - Events must create a meaningful risk/reward decision (e.g., fleeing bonus enemies, heightened lethality for `+50%` loot, or trading `1 HP` when `hp > 1` for guaranteed loot) — never free no-risk loot showers.

---

## 7. Mandatory Verification Workflow

Always run these checks **sequentially** after adding or tuning gameplay content, and extend `tools/verify_rebalance.gd` with assertions for any new formulas, pools, or caps:

1. **Project Boot & GDScript Parse Check:**
   ```powershell
   & "C:\Program Files\Godot\Godot.exe" --headless --path "." --quit 2>&1 | Out-String
   ```
   Confirm exit code `0` and zero parse/runtime errors.
2. **Headless Regression Suite (`.tscn`, NEVER `--script`):**
   ```powershell
   & "C:\Program Files\Godot\Godot.exe" --headless --path "." --quit-after 10 res://tools/verify_rebalance.tscn 2>&1 | Out-String
   ```
   *(Running via `.tscn` initializes ProjectSettings autoloads in real order; `--script` fails on autoload globals. Always pass `--quit-after` so errors cannot hang headless Godot, and always back up & restore `user://ricochet_zero_save.json` in any test touching `MetaManager`.)*
3. **Docs Sync:** Update `docs/GAME_DESIGN_DOCUMENT.md` if any numbers, unlocks, or pools changed.
