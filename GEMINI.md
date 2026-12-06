# Ricochet Zero — Project Gameplay Balance & Engineering Rules

Whenever adding, extending, or tuning gameplay content in **Ricochet Zero** (heroes, weapons, runes, passives, evolutions, apex hybrids, enemies, elites, bosses, Sanctuary buildings/zones, arena layouts, wave themes, or floor events), **read and follow `.agents/skills/gameplay-balance/SKILL.md`** before designing or writing code.

## Non-Negotiable Balance Invariants

1. **Pure Sniper Precision (Zero Auto-Homing):**
   - Never add auto-aiming, auto-homing, or screen-wide auto-strike player abilities. Every projectile, reflection, evolution, and Apex Hybrid must fire along a player-aimed or geometry-reflected trajectory.
   - Keep weapon hitboxes and proc AoEs compact (`<= 54 px` max for high-tier pulls/explosions; primary beams `~4–7 px` half-width; pellets `~3.5–4.5 px`). Skills must reward aiming and ricochet angles, not screen coverage.
2. **Bank-Shot-Only Crits:**
   - Direct non-flank hits deal flat `1.0×` damage with `0%` random crit chance.
   - Big crits belong exclusively to **Bank Shots** (wall/bumper ricochets, `+20%` base & `0.55 + total_crit_chance` crit roll, overflow to Crit DMG) and **Rear/Flank weak-spot hits**. Every new weapon/projectile must accurately pass `is_bank_shot` to `BaseEnemy.take_hit()`.
3. **Hard-Earned Progression & Tighter Loadouts:**
   - Preserve the harsh roguelite pacing: fresh save stalls around F3–F4; F5 takes ~3–5 runs (T2 town); F10 takes ~10–15 runs (T3–T4 town); T5 Landmarks take 30+ runs.
   - Evolutions and Apex Hybrids occupy `1` Rune slot each (`RunManager.get_used_rune_slots()`). Never make Fusion Cores guaranteed on normal Elites (Bosses only; Elites `15%`).
   - Keep Relic Shard drops scarce, T1 building costs scaled by cumulative tier-units (never reset downward on merge), and merges dual-cost (`SHD + BP` from T2→T3+).
4. **Lean Randomiser & UI Boundaries:**
   - Do not add pre-run Omen/Chaos/Modifier selection menus unless explicitly requested. Announce floor modifiers via the non-blocking `CombatHUD` toast banner only.
   - Enemy danger scales via **faster fire cadence (`1.0 → 0.65`)**, **faster bullets (`1.0 → 1.25`)**, and **F12+ Dual-Affix Elites** — keep all enemy hits at `1 HP`.
   - Keep `src/ui/run_summary_overlay.gd` unchanged unless explicitly requested.
5. **Godot Verification Rule:**
   - Run Godot headless checks sequentially using `"C:\Program Files\Godot\Godot.exe"` with `2>&1 | Out-String` and `--quit-after <N>`.
   - Always run regression tests via a `.tscn` scene (e.g., `res://tools/verify_rebalance.tscn`), **never** `--script`, so ProjectSettings autoloads (`MetaManager`, `RunManager`, `VFXManager`) initialize in real boot order.
