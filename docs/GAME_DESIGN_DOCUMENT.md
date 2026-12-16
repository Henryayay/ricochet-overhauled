# Ricochet Zero — Master Game Design & Technical Specification (v2.0)

> **Elevator Pitch:** *Ricochet Zero* is a portrait-oriented, anime-fantasy pixel-art **kinetic pinball action-roguelite** where **your body is the projectile, the dungeon walls are your battery, and your travel vector is your gun barrel**. Slingshot through a cute-but-deadly mossy rune pit, chain deterministic wall ricochets to supercharge your kinetic aura, then **Brake & Fire** along your exact momentum line to shatter front-shielded monsters and trigger screen-clearing **Apex Fusions** across tight **5–8 minute** runs.

| Pillar | Locked v2.0 Specification |
| :--- | :--- |
| **Title** | *Ricochet Zero* |
| **Genre** | Kinetic Pinball Action-Roguelite / Bullet-Heaven Hybrid |
| **Aesthetic & Tone** | **Anime-Like Fantasy Dungeon, Detailed Pixel Art, Oddly Cute** |
| **Engine & Viewport** | **Godot 4.7.2** (`config_version=5`), `360×640` Portrait (9:16), `canvas_items` stretch (`keep`), `Nearest` sprite filtering + crisp hi-res UI, trajectories & bloom |
| **Platforms & Input** | Mobile one-thumb Drag/Tap **PLUS** PC Mouse/Keyboard playtest controls (`LMB` Drag, Quick Tap / `RMB` / `Space` Brake & Fire, `Esc` Pause, `F1` Playtest Debug) |
| **Core Run Arc** | **10-Wave Single-Arena Sprint** (5–8 min) + optional **"Descend Deeper"** post-Boss endless Abyss mode |

---

## 1. What Changed from v1 → v2 (Design Refinement Summary)

Every open design tension from the initial v1 concept was resolved into a locked, testable v2.0 specification:

| Design Axis | v1 Initial Concept | v2.0 Locked Specification | Why This Refinement Wins |
| :--- | :--- | :--- | :--- |
| **1. Visual Identity & Rendering** | Industrial Cyber-Scrapyard aesthetic | **Anime-Like Fantasy Dungeon, Detailed Pixel Art, Oddly Cute** (`360×640` portrait, `canvas_items`, `Nearest` sprites + crisp hi-res vector trajectories, UI & bloom) | Instantly charismatic silhouettes and expressive anime eyes make cute monsters pop against desaturated dungeon masonry while hi-res aim ribbons stay razor-legible. |
| **2. Platform & Control Ergonomics** | Mobile-only touch slingshot | **Portrait 9:16 One-Thumb Mobile Drag/Tap PLUS Optional PC Mouse/Keyboard Bindings** (`RMB` / `Space` for Brake & Fire; `F1` Playtest Debug Panel) | Preserves native portrait mobile feel while making desktop iteration, precision playtesting, and rapid build tuning effortless. |
| **3. Aiming Discipline** | Soft magnetism / mid-flight aim-assist debate | **Hardcore Pure Momentum Aim** — **ZERO magnetism**, **NO mid-flight sightline**. Holding Focus Ring without dragging resumes flight cleanly without losing Charge. | Maximizes kinetic mastery and bank-shot pride: players read geometry and the 1-bounce Focus Ring preview rather than letting auto-aim solve shots for them. |
| **4. Physics & Anti-Cheese Rules** | Near-lossless infinite ricochet speed | **Deterministic Geometry + Anti-Cheese Decay**: flat cruise for `~3.0s` for reliable multi-wall banks, then gentle deceleration so ram-invulnerability (`>450 px/s`) cannot be cheesed indefinitely. High-speed rams **slice cleanly through Swarmers** without deflecting lines while bouncing firmly off Heavies/Shields/Bumpers. Focus Ring timeout auto-launches along current drag vector (`≥18px`). | Keeps bank geometry predictable during intentional multi-wall chains, eliminates infinite-invulnerability exploits, and prevents bats from ruining planned bank trajectories. |
| **5. Shield Counterplay** | Partial front damage reduction | **Strict 100% Front Block + Slow Turn Commit**: front shields (`dot > 0.35`) block 100% of normal shots & rams; slow turn speed (`~1.4 rad/s`) + `0.7s` lunge turn-lock keeps bank angles fair; rear/flank weak spots (`dot < -0.2`) deal **`1.5×`–`2.0×` crits**. | Creates an unmistakable puzzle-action rule ("bank behind the shield!") that feels 100% fair and rewarding under zero magnetism. |
| **6. Run Structure & Difficulty Curve** | Longer multi-stage grind with stat-wall spike | **Tight 10-Wave Single-Arena Sprint + Skill-Solvable Wall**: compact 5–8 min arc with a spicy Wave 4–5 skill check (solvable through clean banking & Focus weaving), guaranteed Wave 5 Fusion Core, Wave 10 Boss, and optional **"Descend Deeper"** endless Abyss mode. | Respects player time, hits power-fantasy climax by Waves 8–9, lets skilled players win on run 1, and lets broken builds keep riding into Wave 11+. |

---

## 2. Core Gameplay Loops & Control Architecture

### 2.1 Nested Gameplay Loops

```mermaid
flowchart TD
    subgraph Micro["Micro-Loop (2 to 4 Seconds)"]
        A["Hold Touch / LMB: Focus Ring (0.2x Slow-Mo)"] --> B["Pull-Back Slingshot (1-Bounce Preview)"]
        B --> C["Deterministic Flight (3.0s Flat Cruise)"]
        C --> D["Wall / Bumper Ricochets (Charge T0 to T3/T4)"]
        D --> E["Quick Tap / RMB / Space: Brake & Fire (Pure Momentum Aim)"]
        E --> A
    end

    subgraph Meso["Meso-Loop (5 to 8 Min 10-Wave Sprint)"]
        W1["Waves 1-4: Bank Mastery & Skill Check"] --> W5["Wave 5: Royal Slime Mini-Boss (Fusion Core Drop)"]
        W5 --> FUSE["Dual-Track Drafts, Lv.3 Evolutions & Apex Hybrids"]
        FUSE --> W8["Waves 6-9: Screen-Clearing Synergy Surge"]
        W8 --> W10["Wave 10: Runic Crystal Warden Boss"]
        W10 --> ENDLESS["Optional: Descend Deeper (Wave 11+ Abyss)"]
    end

    subgraph Macro["Macro-Loop (Crypt Sanctuary 4x4 Merge Grid)"]
        LOOT["Collect Relic Shards & Blueprints"] --> HUB["Crypt Sanctuary 4x4 Grid"]
        HUB --> BUILD["Relic Shards: Build Tier-1 Forge, Spire, Chapel, Hall, Vault"]
        HUB --> MERGE["Blueprints: Merge Identical Twins (T1 to T5)"]
        BUILD --> DEPLOY["Deploy Next Run"]
        MERGE --> DEPLOY
    end

    Micro --> Meso
    Meso --> Macro
```

### 2.2 Unified Input & Focus Ring State Machine

```mermaid
stateDiagram-v2
    [*] --> IdleReady : Wave Starts
    IdleReady --> FocusAiming : Touch / LMB Down (0.2x Time Scale)

    state FocusAiming {
        [*] --> HoldingStill : Drag < 18px
        HoldingStill --> SlingshotPull : Drag >= 18px (Draw 1-Bounce Preview)
        SlingshotPull --> HoldingStill : Drag Returns < 18px
    }

    FocusAiming --> BrakeAndFire : Release with Drag < 18px & Hold <= 0.18s & Speed > 40
    FocusAiming --> Launch : Release with Drag >= 18px
    FocusAiming --> Launch : Focus Ring Hits 0.0s while Drag >= 18px (Auto-Launch)
    FocusAiming --> InFlight : Hold > 0.18s & Drag < 18px (or Timeout Not Dragging) [Keep Charge!]

    InFlight --> FocusAiming : Touch / LMB Down
    InFlight --> BrakeAndFire : PC RMB or Space while Speed > 40

    Launch --> InFlight : Apply 25%-100% Launch Speed, Reset Charge = 0, Cruise = 3.0s
    BrakeAndFire --> InFlight : Fire Along velocity.normalized(), Apply brake_damping, Reset Charge = 0
    InFlight --> IdleReady : Anti-Cheese Decay Reaches Rest
```

### 2.3 Non-Negotiable Kinetic Physics Contract

> [!IMPORTANT]
> **Hardcore Pure Momentum Aim:** There is **ZERO aim magnetism** and **NO flight sightline** during travel. When you tap/press Brake & Fire, your hero discharges strictly along `last_aim_dir = velocity.normalized()`. Mastery comes from lining up your bank reflection *before* launch and timing the brake split-second as your trajectory aligns with an exposed rear weak spot.

| Physics Parameter | Locked Value | Gameplay Purpose |
| :--- | :--- | :--- |
| **Focus Ring Time Scale** | `base_time_scale = 0.2` (20% speed) | Gives crisp tactical breathing room to weave bullet curtains and plan bank angles. |
| **Focus Ring Budget** | `1.2s` real-time max (`real_delta = delta / max(Engine.time_scale, 0.001)`), recharges `0.6s/s` when released | Real-time meter prevents infinite slow-mo camping while rewarding burst precision; flashes crimson `<25%`. |
| **Drag vs. Tap Thresholds** | Drag `≥ 18px` = Slingshot Aim; Drag `< 18px` & Real Hold `≤ 0.18s` (at speed `> 40 px/s`) = Brake & Fire | Eliminates accidental misfires; holding Focus `> 0.18s` without dragging cleanly resumes flight with full Charge intact. |
| **Launch Speed Clamp** | `25%` – `100%` of hero `max_launch_speed` | Short pulls allow nimble micro-hops; full pulls enable high-velocity multi-wall chains. |
| **Deterministic Cruise & Anti-Cheese Decay** | Near-constant flat velocity for `3.0s` after launch, then gentle continuous drag decay | Guarantees rock-solid bank geometry for 2–4 wall chains while preventing infinite high-speed ram-invulnerability loops. |
| **Bounce Resolution & Anti-Stall** | `move_and_collide()` up to **2 iterations/frame** with `collision.get_remainder().bounce(normal)`; post-bounce vertical clamp `abs(dir.y) >= 0.25` | Prevents corner tunneling on chamfered walls and eliminates degenerate horizontal ping-pong stalls. |
| **High-Speed Ramming (`> 450 px/s`)** | Invulnerable to standard contact damage. **Slices cleanly through `is_swarmer` foes** (no velocity deflection); bounces firmly off Heavies, Shields & Bumpers; **`is_spiked` foes ALWAYS deal contact damage**. | Makes high-speed flight exhilarating against bat swarms while keeping shields and spiky hazards tactically sharp. |
| **Survivability & Damage Recovery** | Base **5 HP** (Bramble: **6 HP**); `1.0s` i-frames + radial bullet-clearing shockwave on hit | Prevents unfair instant chain-deaths inside dense Wave 8–10 bullet patterns. |

### 2.4 Kinetic Charge Tier Escalation

Every wall or elastic bumper bounce increments `charge_tier` up to `RunManager.get_max_charge_tier()` (default `3`, unlocked to `4` via the **Crimson Sovereign** Tier-2 Apex Hybrid). Bouncing also triggers micro hit-stop, a `50ms` `wall_squish` animation pose, wall-rim glow flash, and an ascending pentatonic chime.

| Charge Tier | Bounces Required | Damage Multiplier | Diegetic Visuals | Hit-Stop | Audio Pitch (Pentatonic) |
| :--- | :---: | :---: | :--- | :---: | :--- |
| **Tier 0 (Cold)** | `0` | `1.0×` (Ram only / baseline) | Subtle motion ribbon, 0 orbiting pips | — | Launch whoosh |
| **Tier 1 (Primed)** | `1` | `1.0×` (Signature Weapon active) | Crisp hero-colored ribbon, **1** glowing chevron pip | `12 ms` | `1.000×` (Root) |
| **Tier 2 (Charged)** | `2` | `1.45×` (Upgraded shot form) | Bright thick ribbon + spark flecks, **2** pips | `18 ms` | `1.122×` (Major 2nd) |
| **Tier 3 (MAX)** | `3` | `2.10×` (Apex weapon behavior) | Crackling high-bloom plasma trail, **3** pips | `28 ms` | `1.335×` (Perfect 4th) + harmonic chime |
| **Tier 4 (OVERDRIVE)** | `4` *(Crimson Sovereign)* | `2.85×` (Supernova burst) | Prismatic gold-lightning wake, **4** orbiting pips | `34 ms` | `1.498×` (Perfect 5th) + resonant chord |

---

## 3. World, Tone & Playable Hero Roster

### 3.1 Tone & Fantasy Setting
Beneath the lantern-lit **Cozy Guild Camp**, ancient subterranean vaults pulse with elastic rune masonry—a dungeon originally engineered by eccentric dwarven and elven artificers as a kinetic test chamber. Now overrun by plump bats, territorial slime knights, grumpy spiky shrooms, and sleepy rune totems, the guild dispatches its weirdest, scrappiest heroes to ricochet through the depths, harvest **Relic Shards**, and reclaim **Ancient Grimoires**.

The visual tone pairs **detailed anime pixel art** (1px `#0B0D14` dark ink outlines, glossy expressive anime eyes, vivid cel-shaded rim light) with **oddly cute charm**—heroes squish flat like mochi on wall impact, slimes frown fiercely beneath tiny riveted helmets, and even the towering Wave 10 Boss has glowing expressive rune eyes.

> [!NOTE]
> **Visual Assets:** Full-color anime concept illustrations for the Hero Lineup, Sector 1 Environment, Combat HUD Mockup, Cozy Guild Camp, and Runic Crystal Warden Boss live in the companion **GDD v2 Artifact Gallery**. In-game pixel-art sprite sheets live in `assets/sprites/` (generated deterministically by `tools/generate_sprites.py`).

### 3.2 Playable Hero Roster (4 Distinct Kinetic Archetypes)

> [!TIP]
> **Vertical Slice Playable Scope:** **Kip** (`assets/sprites/kip_sheet.png`) and **Bramble** (`assets/sprites/bramble_sheet.png`) are both fully playable immediately in the Phase 1 prototype to prove that changing hero physics (`brake_damping: 0.15` vs. `-0.75`) transforms the entire tactical rhythm of the game. **Vesper** and **Volt** are pre-registered in `DataRegistry` and previewed on the hero select screen for Phase 2 unlock via Ancient Grimoires.

| Hero | Archetype & Look | Base Stats & Brake Physics | Signature Weapon (T1 → T2 → T3) | Signature Passive |
| :--- | :--- | :--- | :--- | :--- |
| **Kip** *(Playable Now)*<br>*The Reckless Guild Courier* | Oversized golden rune goggles, cyan tunic, fluttering sunlit-gold scarf, glowing **Arcane Rail-Bow** | **HP:** `5`<br>**Launch:** `720 px/s`<br>**Brake Damping:** `0.15` *(crisp sniper halt)* | **Arcane Rail-Bow** (`rivet_rail_bolt.gd`):<br>• **T1:** Fast cyan starlight bolt.<br>• **T2:** Wider pierce-1 starlight lance.<br>• **T3:** Full-screen piercing starlight rail-beam that **pins non-bosses into the opposite wall** for bonus wall-slam damage! | **Express Lane:** Each Charge Tier grants bonus cruise momentum and trims Focus Ring recovery latency for rapid wall-to-wall sniping. |
| **Bramble / Torin** *(Playable Now)*<br>*Heavy Recoil-Brawler* | Compact crimson-and-brass dwarf sapper, glowing amber furnace visor, comically oversized **Cinder Blunderbuss** | **HP:** `6` • **Base DMG:** `62`<br>**Launch:** `505 px/s`<br>**Brake Damping:** **`-0.58`** *(heavy backward recoil!)* | **Cinder Blunderbuss** (`kickback_flak_pellet.gd`):<br>• **T0–T1:** `4` tight cinder pellets (`18°`, `1` wall bounce, `+18%` point-blank meat-shot & `+18%` bank bounce).<br>• **T2:** `6` pellets (`24°`) + **shield crack** + `1`-swarmer overkill punch-through.<br>• **T3:** `8` explosive slag pellets (`30°`, `20 px` slag splash + burn)! | **Forge Recoil:** If Torin's `-0.58×` backward recoil slams into a wall or bumper within the recoil window, instantly gain **+1 Charge Tier** and **+30% Focus energy** (+1 shell reload at Tavern T2+)! |
| **Vesper** *(Phase 2 Unlock)*<br>*The Smug Spell-Rogue* | Sleek violet-and-cream hooded cat/elf duelist wielding crescent moon-silver twin chakrams | **HP:** `4`<br>**Launch:** `740 px/s`<br>**Brake Damping:** `0.30` *(silky tactical drift)* | **Rebounding Moon Chakrams:**<br>Curved crescent blades that bounce off dungeon walls, gaining **`+35%` damage per wall bounce** (1 / 2 / 3 bounces at T1 / T2 / T3). | **Geometry Snob:** Focus Ring trajectory preview draws **2 wall reflections** instead of 1, unlocking surgical double-bank trick shots behind shields. |
| **Volt** *(Phase 2 Unlock)*<br>*The Overworked Rune-Mimic* | Oddly cute amber-and-teal animated rune-chest golem with tired sparkling eyes & twin lightning antennae | **HP:** `5`<br>**Launch:** `670 px/s`<br>**Brake Damping:** `0.20` *(grounded thump)* | **Wall Rune Pegs & Arc Tether:**<br>Shots plant persistent glowing **Rune Pegs** on walls (max 3). Linking 3 pegs forms a crackling **Arc Tether Triangle** that zaps enemies inside and acts as elastic bounce pegs! | **Circuit Breaker:** Bouncing directly off your own Rune Pegs grants **+1 Charge Tier** and arcs a lightning surge down every connected tether edge. |

---

## 4. Dungeon Sectors, Cute Bestiary & Boss Encounters

### 4.1 Three Replayable Dungeon Sectors

| Sector | Layout & Playable Bounds | Arena Mechanic | Strategic Identity |
| :--- | :--- | :--- | :--- |
| **Sector 1: Mossy Rune Pit** *(Playable Prototype)* | `ARENA_RECT = Rect2(16, 44, 328, 580)` with **`CHAMFER_SIZE = 34.0`** 45° beveled stone corners | Clean chamfered walls eliminate dead 90° corner traps; glowing cyan impact-rim pulses highlight wall bounces; Boss spawns temporary side bumpers. | Purest skill expression for learning deterministic bank angles, rear-shield crits, and charge timing. |
| **Sector 2: Clockwork Pinball Crypt** *(Phase 2)* | Brass-tiled portrait vault with 2–3 fixed octagonal elastic rune bumpers + periodic side wall wind vents | Fixed central bumpers multiply mid-room Tier-3 chains; rhythmic telegraphed wind jets gently curve mid-flight arcs. | High-tempo pinball chaos rewarding Bramble recoil bounces and Rime Shard area control. |
| **Sector 3: Arcane Prism Sanctum** *(Phase 2)* | Obsidian-and-amethyst sanctuary with toggling horizontal/diagonal prism beams + central gravity well | Toggling crystal beams alternate between solid reflective walls and permeable phase glass; pulsing gravity wells bend hero & projectile arcs. | Advanced geometric sandbox tailored for Vesper double-banks and Volt tether traps. |

### 4.2 Cute Fantasy Dungeon Bestiary (5 Core Archetypes)

> [!NOTE]
> **Sprite Orientation & Shield Math Contract:** All oriented entities face `+X` in local space (`rotation = facing_dir.angle()`). For shielded foes, the heavy tower shield is drawn on the `+X` (front) side while the glowing cyan/gold crystal weak-spot sits prominently on the `-X` (rear) side. Damage checks compute `hit_dot = facing_dir.normalized().dot(-hit_dir.normalized())`:
> - **`hit_dot > shield_arc_dot` (`0.35` default):** **100% FRONT BLOCK** (`"BLOCKED"` popup, metallic clink, 15ms hitstop, zero damage—unless cracked by Bramble T3!).
> - **`hit_dot < -0.2`:** **REAR/FLANK WEAK-SPOT CRIT** (`1.5×` on standard mobs, **`2.0×`** on Bosses, golden crit numbers + chime!).

| Monster | Sprite / Flags | HP Formula | Behavior & Telegraph | Kinetic Counterplay |
| :--- | :--- | :--- | :--- | :--- |
| **Plump Shadow Bat** (`shadow_bat`) | `24×24` (`is_swarmer = true`) | `20 + wave × 4` | Weaves downward in cute flapping V-formations to pressure space. | **Sliceable by High-Speed Ram (`>450 px/s`)!** Carve straight through flocks without deflecting your bank line. |
| **Shield-Slime Knight** (`shield_slime`) | `32×32` (`has_front_shield = true`, `shield_arc_dot = 0.35`) | `60 + wave × 18` | Grumpy stubby knight marching slowly toward the player (`~1.4 rad/s` slow turn speed) with a `0.7s` **turn-lock lunge**. | **100% front block.** Bank off side/back walls to hit its glowing cyan rear crystal (`1.5×` crit), or shatter its guard with Bramble T3. |
| **Sleepy Rune Totem** (`rune_totem`) | `28×28` (`is_bumper = true`, group `"bumper"`) | `140 + wave × 35` | Octagonal mossy rune pillar drifting slowly into center lanes; telegraphs `0.6s` glow before pulsing a 4-orb magenta bullet cross every `3.5s`. | **Mobile Charge Bumper!** Ricocheting off it grants **+1 Charge Tier** and opens tight mid-arena bank angles behind Shield-Slimes. |
| **Cyclops Lantern-Eye** (`lantern_eye`) | `24×24` | `45 + wave × 12` | Ornate brass dungeon lantern hugging upper corners/flanks; draws a crisp thin red telegraph laser for `1.2s` (locks aim final `0.35s`), then fires a `320 px/s` crimson needle. | Punishes passive stalling; weave sideways with Focus Ring or snipe upper corners off a 45° chamfer bounce. |
| **Spiky Puffer-Shroom** (`puffer_shroom`) | `24×24` (`is_spiked = true`) | `28 + wave × 6.5` | Volatile crimson-capped spore-mine pulsing a danger aura while drifting across lanes; explodes into 4 slow radial magenta orbs on death. | **Anti-Ram Hazard!** ALWAYS damages player on contact regardless of speed, but pops crisply when respected with aimed ranged or banked shots. |

### 4.3 Mini-Boss & Wave 10 Sector Boss (Boss Posture & Multi-Phase Duels)

> [!IMPORTANT]
> **Sekiro-Inspired Boss Posture & Perilous Glints:** Boss greatshields do not shatter from 2 casual frontal pokes (`0.25×` guarded chip). Players either **carve wall/bumper Bank Shots into the exposed `2.0×` rear crystal** or hammer the shield with **heavy charged/banked strikes** to fill the glowing **Posture Arc** and trigger a **`POSTURE BROKEN!`** stagger (`2.35s` exposure). Unblockable turn-locked lunges and sweeping beams flash a crimson-gold **Perilous Glint (`!`)** chime.

#### Floor 5 Mini-Boss: Dread Ironlord — Oathbreaker of the Iron Vault (`royal_slime`, `1050+ HP`)
An ironclad oathbreaker greatshield knight flanked by Shadow Bat escorts:
- **Chained Bull-Charge Combo & Wall-Embed Outplay:** Chains `2` rapid armored rushes (`3` in Phase 2, culminating in a delayed FromSoftware executioner windup that tracks early panic-launches before locking). Lateral wall-crashes spray perpendicular needle wakes, while **baiting his final charge into masonry embeds his shield (`1.30s` `SHIELD EMBEDDED!`)** for wide-open rear bank crits!
- **Oathbreaker Crescent Wave & Iron Anvil Slam:** Unleashes 5-needle curved sword-waves paired with 8-orb rotating keyhole gates, and plants his shield for a telegraphed `74 px` **Iron Anvil Shockwave** + alternating lance cross.
- **Phase 2 (`≤ 55% HP` — *Blood Oath Unsealed*):** Ignites a crimson-ember aura, drops `2` side Anvil Bumpers for deeper bank angles, accelerates turn/march speed, and unlocks his 3-hit delayed combo. **Drops:** `20 SHD`, `105 XP`, **1 guaranteed Fusion Core**, `1 BP`, `1 Grimoire`, and a heal pickup.

#### Floor 10 Sector 1 Boss: The Obsidian Warden — Reliquary Sovereign (`crystal_warden`, `2750+ HP`)
A three-act ancient obsidian-and-gold reliquary sovereign testing every kinetic skill in *Ricochet Zero*:
- **Act I (`100% – 62% HP` — *Reliquary Sovereign*):** Spawns side Rune Bumpers and rotates **Sweeping Twin Scissor-Lasers** (closing from `±53°` to a narrow `±7.5°` central eye with timed center check-orbs), **3-Arm Helix Curtains + Aimed Anti-Camp Needles**, and **Cathedral X-Lattices**.
- **Act II (`62% – 28% HP` — *Aegis Unbound*):** Deploys **Twin Aegis Prism Nodes** (`is_bumper = true`, `0` contact damage — safe ricochet-charging relay crystals tethered to the Warden that dampen non-crit damage to `0.45×`). Shattering both Prisms triggers an immediate **`1.85s` `AEGIS SHATTERED!` Overheat Stun**! Adds counter-rotating dual helix curtains, 3-beam lattices, and `345 px/s` **Bastion Meteor Rushes**.
- **Act III (`≤ 28% HP` — *Eclipse Core*):** Awakens violet-gold Eclipse Overdrive, re-summoning Aegis Prisms, chaining **2-Wave Cathedral Lattices** (Diagonal X-Cage → immediate Orthogonal Vault Cross), and executing **2-Dash Bastion Meteor Combos** (`380 px/s`) before overheating.
- **Victory Reward:** `55 SHD`, `220 XP`, **1 guaranteed Fusion Core**, `2 BP`, `2 Grimoires`, and seamless endless descent into Floor 11+.

### 4.4 Dynamic Floor Progression & Lean Combat Randomiser

| Floor | Roster / Generator | Design Purpose & Pacing Beat |
| :---: | :--- | :--- |
| **1** | Warm-Up (`Classic Crypt`): Shadow Bats + Shield-Slimes | Clean skill onboarding: wall-bank geometry & bat slicing without hazards or snipers. |
| **2–4** | Bag-Shuffled **Layouts** + **Budget Wave Themes** | Non-boss floors rotate carved stone bumper presets (*Twin Pillars*, *Diamond Vault*, *Ricochet Funnel*, *Cross Bastion*, *Prism Triad*) and tier-locked themes (*Swarm Tide*, *Phalanx March*, *Crossfire Gallery* [F3+], *Minefield Crypt* [F3+], *Elite Vanguard* [F4+]). Elites drop `15%` Fusion Cores (non-guaranteed). |
| **5** | **Dread Ironlord (`royal_slime`)** + Escorts (`Classic Crypt`) | Two-phase Oathbreaker skill check (`1050+ HP`, Boss Posture + Wall-Embed punish)! Guarantees **1 Fusion Core** & **1 Blueprint**. Fresh saves typically need **3–5 runs** (T2 town) to clear reliably. |
| **6–9** | Shuffled **Layouts** + Escalating Themes + **F6+ Aggression** | Enemy attack/volley cadence accelerates (up to `35%` faster by F20) and enemy projectiles speed up (up to `+25%` by F20). Rare **Special Floor Events** (`22%` chance on F3+ with `2`-floor cooldown: *Gilded Swarm*, *Blood Moon* `+50%` loot / faster foes, *Cursed Altar* pixel-art blood reliquary `-1 HP` for Fusion Core + `+20` Shards). |
| **10** | **The Obsidian Warden (`crystal_warden`)** (`Classic Crypt`) | Three-act boss test (`2750+ HP`, Scissor-Lasers, Aegis Prism bumper relays & Eclipse Core), drops `2 BP` + guaranteed Fusion Core. Designed for **~10–15 runs** (T3–T4 town) mastery. |
| **11+** | **Seamless Endless Descent** + **F12+ Dual-Affix Elites** | Continues automatically past F10 with faster cadence/bullets and Dual-Affix Elites (`50%` at F12 scaling to `100%` at F18+). |

> [!NOTE]
> **Pure Sniper Precision & Bank-Shot Crits:** Weapon AoEs are tightly scoped (`4–8 px` rail beam half-width; `4 / 6 / 8` Blunderbuss pellets in a `18°–30°` cone with `1` wall bounce and `20 px` slag radius; zero auto-homing). Direct non-flank hits deal flat `1.0×` damage (`0%` random crit), whereas **Bank Shots** (wall/bumper bounces) gain `+20%` damage and unlock **Bank-Shot Crits** (`55%` base + Blacksmith/Deadeye bonuses).

---

## 5. Roguelite Buildcraft: Dual-Track Runes, Passives, Evolutions & Apex Hybrids

### 5.1 Dual-Track Slot Economy & 2-Tier Evolution Loop
Runs split upgrades into two independent tracks in `RunManager` and `DraftOverlay`:
- **Active Runes** (`3` base slots, expanding to `4` at **Apothecary T3** and `5` at **Apothecary T5**): On-hit, bounce, echo, and void-control status/damage engines (`Lv. 1–3`). All 8 Runes are in the pool from Run 1; the 2 Rare Runes start at low `0.15` draft weight and scale up to `1.00` via **Alchemist** (`T1–T5`).
- **Tactical Passives** (`2` base slots, expanding to `3` at **Market T2** and `4` at **Market T3**): Kinetic stat, Bank-Crit, parry, sustain, ram, and economy multipliers (`Lv. 1–3`).
- **Two-Tier Evolution Forging & Codex (1 Slot Occupied per Evolution / Apex):**
  - **Tier-1 Evolutions (6):** Require **both partner Runes at Lv. 3**. Forging an Evolution in `DraftOverlay` merges them into **1 occupied Rune slot** (net freeing `1` slot instead of `2`) while retaining both component Runes' Lv. 3 effects via `_fused_trait_levels`. `EVO PAIR!` draft weighting scales with **Alchemist** (`25%` at T0 → `40%` at T2 → `65%` at T5; Rare-only partners scale by `pair_chance × rare_weight`).
  - **Tier-2 Apex Hybrids (3):** Unlocked by **Apothecary T4**. Require **two active Tier-1 Evolutions** and merge them into **1 Apex slot** while retaining both Tier-1 effects via `_fused_evolutions`.
  - **Interactive Codex & Fallback:** `DraftOverlay` includes an interactive `CODEX` drawer showing live recipe progress (`0/3`, `READY!`, `EVOLVED`, `FORGED`, or `ALCH T4` lock). If all eligible Runes and Passives are maxed or banished, **Arcane Overflow** grants `+25 Relic Shards & Full Heal`.

### 5.2 The 8 Active Runes (Lv. 1–3)

| Rune Name | Internal ID | Tag | Lv. 1 / Lv. 2 / Lv. 3 Scaling | Evolution Partners |
| :--- | :--- | :---: | :--- | :--- |
| **Crimson Fang** | `crimson_fang` | `bleed` | Hits inflict `1 / 2 / 3` Bleed stacks; moving enemies take `+50%` Bleed tick DMG; Lv. 2–3 boost hemorrhage ticks and stacking speed. | *Ember Brand* → **Hemopyre**<br>*Void Tether* → **Abyssal Maul** |
| **Ember Brand** | `ember_brand` | `burn` | Hits inflict Burn DoT (`+0% / +40% / +80%` DoT); slaying burning foes triggers a tight `26px` ignition splash (Lv. 2 `+35%` splash DMG; Lv. 3 spreads fresh Burn). | *Crimson Fang* → **Hemopyre**<br>*Rime Shard* → **Permafrost Spike** |
| **Rime Shard** | `rime_shard` | `frost` | Hits inflict Frostbite (`-25% / -35% / -45%` speed) & Brittle (`+20% / +28% / +35%` DMG taken, `3.2s`). | *Storm Conduit* → **Glacial Storm**<br>*Ember Brand* → **Permafrost Spike** |
| **Storm Conduit** | `storm_conduit` | `lightning` | Hits & wall bounces arc tight (`90 / 102 / 114 px`) chain lightning to `1 / 2 / 3` nearby foes (`0.24 + 0.08×lv` scaling). | *Rime Shard* → **Glacial Storm**<br>*Phantom Echo* → **Astral Lance** |
| **Phantom Echo** | `phantom_echo` | `echo` | Fires 1 delayed echo strike at `38% / 50% / 65%` power (Vael: beam with `+1` bounce at Lv. 2+; Torin: flak aftershock); Lv. 3 copies active Rune statuses. | *Storm Conduit* → **Astral Lance** |
| **Void Tether** | `void_tether` | `void` | Hits & bounces emit a tight `32px / 40px / 48px` Void micro-pull nudging enemies into bank lines. | *Crimson Fang* → **Abyssal Maul** |
| **Vampiric Rune** *(Rare — weighted `0.15→1.00` by Alchemist)* | `vampiric_rune` | `blood` | Bleed & Crit kills charge Blood Surge (`+1.0 / +1.4 / +1.8` charge per kill; `18` charge = `+1` HP heal). | *Executioner's Brand* → **Reaper's Oath** |
| **Executioner's Brand** *(Rare — weighted `0.15→1.00` by Alchemist)* | `executioner_brand` | `execute` | Hits stack Hunter's Mark (`+12%` DMG/stack); executes non-bosses below `15% / 20% / 24%` HP. | *Vampiric Rune* → **Reaper's Oath** |

### 5.3 The 8 Tactical Passives (Lv. 1–3)

| Passive Name | Internal ID | Category | Lv. 1 / Lv. 2 / Lv. 3 Scaling |
| :--- | :--- | :---: | :--- |
| **Ricochet Mastery** | `ricochet_mastery` | `ricochet` | `+12% / +24% / +38%` DMG per Charge Tier & `+4% / +8% / +12%` wall bounce speed retention. |
| **Deadeye Scope** | `deadeye_scope` | `crit` | `+8% / +16% / +24%` Bank-Shot Crit Chance & `+18% / +36% / +55%` Crit Damage. |
| **Parry Guard** | `parry_guard` | `defense` | Brake reflects enemy bullets within `32px / 38px / 44px` straight back along `-bullet_vel` as golden bolts (`2.5s / 2.0s / 1.5s` CD, `1` wall bounce, zero homing). |
| **Blood Chalice** | `blood_chalice` | `sustain` | Restore `+1` HP every `36 / 28 / 22` enemy kills. |
| **Iron Spurs** | `iron_spurs` | `ram` | Ramming cracks/shatters front shields (`Lv. 1` crack, `Lv. 2–3` shatter), deals `+18% / +36% / +55%` Ram DMG & inflicts `1 / 2 / 3` Bleed stacks. |
| **Glass Fang** | `glass_fang` | `risk` | `+18% / +32% / +48%` ALL Weapon & Ram DMG; `-1` Max HP (min `1` HP) on equip. |
| **Tempo Surge** | `tempo_surge` | `focus` | `+25% / +50% / +75%` Focus recharge; grazing bullets during Focus grants `+1` Charge Tier (Lv. 2–3 also restore `+18% / +30%` Focus). |
| **Executioner's Toll** | `executioner_toll` | `greed` | `+12% / +24% / +38%` DMG vs Elites & Bosses; `+10% / +20% / +32%` Relic Shards earned. |

### 5.4 The 6 Tier-1 Evolutions & 3 Tier-2 Apex Hybrids

#### Tier-1 Evolutions (Require Both Runes at Lv. 3 — Occupy 1 Rune Slot)

| Evolution Name | Internal ID | Recipe (Lv. 3 + Lv. 3) | Transformative Gameplay Effect |
| :--- | :--- | :--- | :--- |
| **Hemopyre** | `hemo_pyre` | *Crimson Fang* + *Ember Brand* | Bleeding & burning foes erupt in a tight `28px` blood-fire detonation (`0.85×` burst, `0.40×` splash, `0.95s` CD)! |
| **Glacial Storm** | `glacial_storm` | *Rime Shard* + *Storm Conduit* | Chain lightning shatters Brittle targets with cryo-arc overloads (`1.65×` arc DMG)! |
| **Astral Lance** | `astral_lance` | *Phantom Echo* + *Storm Conduit* | Echo strikes leave `1.05s` crackling lightning lines (`max 2` active) along the fired trajectory! |
| **Abyssal Maul** | `abyssal_maul` | *Void Tether* + *Crimson Fang* | Void pulls lacerate dragged enemies with Bleed & crush neighbors within `24px` (`0.35×` crush DMG)! |
| **Permafrost Spike** | `frost_shatter` | *Rime Shard* + *Ember Brand* | Thermal shock! Igniting Frostbitten foes triggers a tight `24px` Shatter spike (`1.45×` DMG + `0.5s` stun)! |
| **Reaper's Oath** | `reaper_oath` | *Vampiric Rune* + *Executioner's Brand* | Executions grant `+4` Blood Surge charge and jump `2` Mark stacks to the nearest survivor! |

#### Tier-2 Apex Hybrids (Require 2 Tier-1 Evolutions + Apothecary T4 — Occupy 1 Slot)

| Apex Hybrid Name | Internal ID | Recipe (Evo + Evo) | Transformative Gameplay Effect |
| :--- | :--- | :--- | :--- |
| **Eclipse Singularity** | `eclipse_singularity` | *Abyssal Maul* + *Hemopyre* | **APEX:** Tight `54px` Void core compresses bleeding, burning foes before a `50px` crimson implosion (`1.20×` DMG)! |
| **Tempest of Ruin** | `tempest_of_ruin` | *Glacial Storm* + *Astral Lance* | **APEX:** Wall bounces fire twin **aimed ricochet Storm Lances** (`±13°` off travel angle, 1 wall bounce, `0.85×` DMG, `1.65×` vs Chilled)! |
| **Crimson Sovereign** | `crimson_sovereign` | *Reaper's Oath* + *Hemopyre* | **APEX:** Unlocks **Charge Tier 4** (`2.85×`); Hemopyre & Executes fire **3 aimed non-homing piercing ricochet crimson daggers** (`0.55×` DMG)! |

---

## 6. Crypt Sanctuary Meta-Hub & UI Ergonomics

### 6.1 In-Combat HUD & Diegetic Focus Language
- **Diegetic World Feedback (Eyes Stay on Your Hero):**
  - **Focus Ring Arc:** Crisp circular stamina arc drawn right around the hero during slow-mo; turns urgent crimson and pulses below `25%`.
  - **Orbiting Charge Pips:** `3` (or `4`) glowing geometric chevrons orbit the hero matching current Charge Tier, paired with a scaling `Line2D` wake trail and subtle screen-edge `focus_vignette.gdshader` fading in over `80ms`.
  - **1-Bounce Vector Preview:** Drawn cleanly in crisp hi-res canvas space against chamfered walls and bumpers (2 bounces for Vesper)—vanishes the instant you launch so flight stays pure!
- **Portrait `360×640` HUD Chrome (`CombatHUD`):**
  - `y = 0..4`: Full-width glowing **4px XP Progress Ribbon**.
  - `y = 4..42`: Compact semi-transparent dungeon stone header — **Left:** animated HP heart pips (flash white & shake on damage); **Center:** `WAVE X / 10` (or `ABYSS W11`) with mini-boss crown at W5 & boss skull at W10; **Right:** Relic Shards counter, Pause (`||`), and clickable `[F1] Test` pill for desktop playtesting.
  - Contextual **Boss HP Bar** directly beneath header with Boss title and a crisp `50%` Phase 2 notch, plus a `2.5s` **Floor Modifier Toast** announcing rolled Layout, Theme, and rare Special Events on non-boss floors.
  - Unobtrusive bottom-corner Equipped Rune / Passive / Evolution badges + fade-out Wave 1 control tip.

### 6.2 Town Sanctuary 20×20 Merge Grid & Thumb-Zone Drafting
- **Dual-Track Draft Overlay (`DraftOverlay`, `PROCESS_MODE_ALWAYS`):**
  - Snappy `0.15s` pop-in presenting **3 dark-fantasy 9-slice cards** (`RUNE`, `RARE RUNE`, `PASSIVE`, `LV.3 EVO`, or `APEX HYBRID`) anchored in the middle thumb zone, plus an interactive **`CODEX`** toggle to inspect all 6 Evolutions and 3 Apex Hybrids.
  - Each card displays its pixel-art icon (`assets/sprites/icons/`), Trait Name, level pips (`Lv.1 → Lv.3`), concise scaling effect, and an Alchemist-scaled (`25%→65%`) **`EVO PAIR!`** badge whenever a Rune pairs with an equipped Rune toward a Tier-1 Evolution.
  - Bottom utility strip shows separate **Runes** (`3–5` slots, showing occupied `EVO`/`APX` pills as well as Runes) and **Passives** (`2–4` slots) rows, active Evolution/Apex counters, and **Reroll** (`1` base, up to `3`) / **Banish** (`0` base, up to `2`) buttons scaled by **Market**.
- **Town Sanctuary 20×20 Merge Progression (`MetaManager` v3 → `user://ricochet_zero_save.json` via `SanctuaryOverlay`):**
  - **20×20 Expanding Town Grid:** The central `10×10` (`100` tiles) starts unlocked; outer rings expand at Best Floor milestones (`F3`, `F6`, `F10`). Only the highest-tier structure of each trade contributes combat stats; duplicates grant capped Town Prosperity (`+15%` max Loot/XP). Salvage refunds `min(round(base_cost × 0.45 × 2^(tier-1)), base_cost × 5)`.
  - **Dual-Cost Merges & Non-Resetting T1 Costs:**
    - **Relic Shards (`~60%` tighter drop economy):** T1 structures cost `base_cost + mini(tier_units, 12) × cost_step` where `tier_units = sum(2^(tier-1))`, so merging twins **never** lowers build costs.
    - **Dual-Cost Merge Table:** `T1→T2: 45 SHD (0 BP)`, `T2→T3: 130 SHD + 2 BP`, `T3→T4: 280 SHD + 5 BP`, `T4→T5: 550 SHD + 10 BP`. Elite Blueprint drop chance is `10%` (`16%` with **Market T3**).
    - **Flattened Tier Power (`TIER_POWER`):** `T1 = 1.0`, `T2 = 2.0`, `T3 = 3.5`, `T4 = 5.5`, `T5 = 8.0`.

| Structure (`id`) | Tier Names (T1 → T5) | Base Cost (`+Step`) | Best-Tier Combat Scaling | Max-Tier Milestones |
| :--- | :--- | :---: | :--- | :--- |
| **Blacksmith** (`forge`) | Ashen Anvil → Runed Furnace → Crimson Foundry → Obsidian Crucible → Hellfire Citadel | `45` (`+14`) | `+8%` Weapon DMG, `+5%` Ram DMG, `+2%` Bank-Crit Chance (cap `+30%`), `+4%` Crit DMG per power | — |
| **Apothecary** (`apothecary`) | Potion Cart → Herb Cottage → Brewshop → Elixir House → Potion Greenhouse | `55` (`+16`) | `+5%` Status Potency per power, Rare Rune weight (`0.15 → 1.00`), Evo Pair chance (`25% → 65%`) | **T3:** 4th Rune Slot<br>**T4:** Tier-2 Apex Hybrids<br>**T5:** 5th Rune Slot |
| **Bakery** (`bakery`) | Clay Bread Oven → Village Bakery → Windmill Bakehouse → Grand Patisserie → Royal Cake House | `45` (`+14`) | Starting Max HP `= floor(sqrt(power × 1.4))`, `+2.5 px` Magnet/pwr | **T2:** `+1` Boss Meal Heal<br>**T4:** `+2` Boss Meal Heal |
| **Church** (`church`) | Garden Shrine → Village Chapel → Bell-Tower Parish → Golden Sanctuary → Grand Cathedral | `50` (`+15`) | — | **T2:** `+15%` Focus Recharge<br>**T3:** `+1` Max HP<br>**T4:** Divine Shield (1 fatal save/run) & `+28%` Focus Recharge<br>**T5:** `+1` Max HP |
| **Tavern** (`tavern`) | Campfire Camp → Mug Taproom → Beer-Garden Inn → Festival Alehouse → Grand Mead Lodge | `50` (`+15`) | `+6%` Ram DMG per power | **T1–T3:** Hero Signature Mastery (*T2:* Vael rail execute `1.45×→1.70×`, Torin Forge Recoil reloads `+1` flak shell/launch; *T3:* Vael launches start at Charge `T1`)<br>**T4:** `+0.30s` Aim Focus |
| **Market** (`market`) | Peddler's Stall → Merchant Shop → Bazaar Stalls → Covered Market → Grand Bazaar | `52` (`+16`) | `+3%` Shards & XP Earned (+ max `15%` Prosperity) | **T1:** `+1` Reroll (`1→2`)<br>**T2:** 3rd Passive Slot (`2→3`) & `+1` Banish (`0→1`)<br>**T3:** 4th Passive Slot (`3→4`), `+1` Reroll (`2→3`), `+6%` Elite BP Drop (`10%→16%`)<br>**T4:** `+1` Banish (`1→2`) |

---

## 7. Art Direction, 4-Pose Pixel Animation, VFX & Procedural Audio

### 7.1 Strict Three-Layer Color Contrast Rule
1. **Layer 1 — Arena Floor & Masonry (Desaturated Ground):** Deep dungeon slate/indigo cobblestones (`#141826`–`#222940`), muted moss seams, masonry walls (`#3C4663`) with subtle cyan rune bevels. Low luminance guarantees zero visual clutter.
2. **Layer 2 — Heroes & Friendly Projectiles (High-Value Anime Hues):** Crisp `1px` `#0B0D14` ink outlines, glossy eyes, vivid cel-shaded highlights — **Cyan/Gold** (Kip), **Crimson/Brass/Flame** (Bramble), **Violet/Cream** (Vesper), **Amber/Teal** (Volt).
3. **Layer 3 — Enemy Bullets, Lasers & Spikes (Exclusive Danger Palette):** Strictly **Hot Magenta (`#FF2E7E`)** and **Crimson (`#FF3B30`)** with pure **White (`#FFFFFF`)** cores—instantly readable in peripheral vision during `700 px/s` ricochets.

### 7.2 4-Pose Hero Pixel-Art Animation Spec
Every hero uses a clean horizontal `192×32` sprite sheet (`6` frames of `32×32`, `Nearest` texture filter, sliced via `AtlasTexture` in `SpriteLibrary`), combining pixel charm with dynamic procedural squash-and-stretch and a white `hit_flash.gdshader`:

| Animation State | Sheet Frames | FPS / Duration | Expressive Pose & Purpose |
| :--- | :---: | :---: | :--- |
| `idle_focus` | `[0, 1]` | `4 fps` loop | Bouncy anime anticipation stance with fluttering scarf / glowing furnace visor while aiming in Focus Ring. |
| `flight_dash` | `[2, 3]` | `12 fps` loop | Tucked aerodynamic rocket-dash pose oriented along `velocity.angle()`. |
| `wall_squish` | `[4]` | `50 ms` hold | Adorably flattened mochi-impact pose aligned to wall normal on every bounce! |
| `brake_fire` | `[5]` | `140 ms` snap | Dramatic anime recoil discharge pose with wide bright eyes and weapon flash. |

### 7.3 VFX Juice Matrix

| Combat Event | Real Hit-Stop | Camera Trauma / Dir | Particle & Shader Feedback | Audio Cue |
| :--- | :---: | :---: | :--- | :--- |
| **Wall Bounce (T1 / T2 / T3 / T4)** | `12 / 18 / 28 / 34 ms` | `0.10–0.28` along `-normal` | Wall-rim cyan pulse flash + `wall_squish` pose + spark burst | Pentatonic bounce (`1.0 / 1.122 / 1.335 / 1.498`) + T3+ harmonic chime |
| **Brake & Fire (T3 MAX)** | `30 ms` | `0.38` recoil kick | Directional muzzle flare + `brake_fire` pose + Shockwave Ring (if equipped) | Rail zap-boom (Kip) / Blunderbuss crunch (Bramble) |
| **Front Shield Block** | `15 ms` | `0.12` | Grey-blue metallic sparks + `"BLOCKED"` micro-popup | Crisp anvil-steel clink |
| **Rear Weak-Spot Crit (`1.5×`/`2.0×`)** | `24 ms` | `0.25` | Golden starlight burst + bold golden crit number + white HitFlash | Bright crystalline bell crit chime |
| **Bramble T3 Shield Shatter** | `40 ms` | `0.42` | Exploding brass/gold shards + `"SHATTER!"` popup + `2.5s` crack glow | Heavy glass-metal crack + roar |
| **Boss Phase 2 / Death** | `65 ms` | `0.65` radial | Multi-ring shockwave + cascading golden bursts + screen flash | Deep sub-bass explosion + victory fanfare |
| **Focus Ring Active** | — | — | `80ms` radial vignette (`focus_vignette.gdshader`) + diegetic stamina ring | SFX bus `AudioEffectLowPassFilter` tweens `20000 Hz → 900 Hz` |

### 7.4 Procedural Pentatonic Audio Spec (`AudioManager`)
All SFX are synthesized cleanly at runtime into crisp `AudioStreamWAV` buffers inside `AudioManager`—zero bloated external audio dependencies, instant deterministic latency, and pitch-mapped musical harmony:
- **Escalating Bounce Scale:** Consecutive wall bounces step up a bright major pentatonic scale (`1.000`, `1.122`, `1.335`, `1.498`) with a glassy harmonic overtone layered at Tier 3+ so players can *hear* MAX Charge without taking their eyes off the bullets.
- **Focus Ring Low-Pass Muffle:** `default_bus_layout.tres` attaches an `AudioEffectLowPassFilter` to the `SFX` bus; entering Focus Ring smoothly tweens cutoff from `20000 Hz` down to `900 Hz`, delivering an iconic "underwater bullet-time" audio signature.

---

## 8. Godot 4.7.2 Technical Architecture & Balance Math

### 8.1 Project Settings & Repository Layout
- **Godot Version:** `4.7.2` (`config_version=5`)
- **Display:** `viewport_width = 360`, `viewport_height = 640`, `stretch/mode = "canvas_items"`, `stretch/aspect = "keep"`, `textures/canvas_textures/default_texture_filter = 0` (`Nearest`)
- **Autoload Singletons:** `MetaManager`, `RunManager`, `VFXManager`, `AudioManager`
- **Input Actions:** `brake_fire` (`Right Mouse Button` + `Space`), `pause` (`Escape`), `debug_toggle` (`F1`)
- **Decoupled Time-Scale Safety:** `VFXManager` maintains an explicit `base_time_scale` (`1.0` normal, `0.2` Focus Ring). `trigger_hitstop(real_sec)` temporarily pauses time using real wall-clock ticks (`Time.get_ticks_usec()` / `ignore_time_scale`) and always restores `Engine.time_scale = base_time_scale`, guaranteeing hit-stop NEVER breaks Focus Ring slow-mo!

```text
project.godot
default_bus_layout.tres
docs/GAME_DESIGN_DOCUMENT.md
tools/generate_sprites.py
assets/sprites/                  # Crisp generated 2D pixel sheets, projectiles, tiles & 24x24 trait icons
src/
  main.gd, main.tscn             # Root orchestrator, Camera2D, FocusVignette, HUD & Overlays
  autoload/
    meta_manager.gd              # Persistent JSON v2 save (4x4 Crypt Sanctuary grid, Shards & Blueprints)
    run_manager.gd               # Run state, wave/XP/HP signals, Dual-Track Runes/Passives, Evolutions & Apex Hybrids
    vfx_manager.gd               # Decoupled hit-stop, camera trauma, particles, floating numbers
    audio_manager.gd             # Procedural WAV synthesizer + Focus Ring SFX low-pass tween
  resources/
    data_registry.gd             # Static definitions: 4 Heroes, 8 Runes, 8 Passives, 6 Evolutions, 3 Apex Hybrids, Bestiary
    sprite_library.gd            # AtlasTexture sprite sheet slicer & texture accessor
    character_data.gd, trait_data.gd, fusion_recipe.gd, enemy_data.gd, wave_data.gd, sector_data.gd
  arenas/
    sector1_dungeon.gd, .tscn    # ARENA_RECT(16,44,328,580), 45-deg chamfers, temp bumpers, wall flashes
  entities/
    player/
      player.gd, .tscn           # Slingshot/Focus/Brake physics, Pure Momentum Aim, Ramming, Signals
      focus_ring_drawer.gd       # World-space Focus Ring arc, Charge pips & 1-bounce dashed preview
      weapons/                   # rivet_rail_bolt.gd, kickback_flak_pellet.gd, spark_bolt.gd, shockwave_ring.gd
    enemies/
      base_enemy.gd              # Strict shield dot-product math, rear crits, chill, pull, shatter
      enemy_bullet.gd            # Magenta/crimson projectiles + Focus graze flag
      shadow_bat.gd, shield_slime.gd, rune_totem.gd, lantern_eye.gd, puffer_shroom.gd
      royal_slime_miniboss.gd, crystal_warden_boss.gd
    pickups/
      pickup.gd                  # xp, shard, fusion_core, heal + magnet & end-of-wave vacuum
  systems/
    wave_spawner.gd              # Curated W1-10 progression + W11+ Descend Deeper procedural endless
    trait_engine.gd              # Signal-driven execution of all 8 Runes, 8 Passives, 6 Evolutions & 3 Apex Hybrids
  ui/
    combat_hud.gd, draft_overlay.gd, sanctuary_overlay.gd, title_overlay.gd, run_summary_overlay.gd, playtest_debug_panel.gd
  vfx/
    hit_flash.gdshader, focus_vignette.gdshader, damage_number.gd
```

### 8.2 Six-Layer 2D Physics Collision Matrix

| Layer # | Name | Collides / Masks With | Purpose |
| :---: | :--- | :--- | :--- |
| **1** | `Walls` | Static boundary walls, 45° chamfers, static & temp `bumper` bodies | Deterministic hero ricochets, enemy containment, projectile wall hits |
| **2** | `Enemies` | Mask `1` (`Walls`) | Monsters stay inside arena; hero interacts via `Player` mask `1 \| 2` |
| **3** | `Player` | Mask `1 \| 2` (`Walls`, `Enemies`) | Bounce against walls/bumpers; slice swarmers or bounce off Heavies/Shields |
| **4** | `PlayerProjectiles` | Mask `1 \| 2` (`Walls`, `Enemies`) | Friendly arrows, flak pellets, sparks, shockwaves hit enemies & walls |
| **5** | `EnemyProjectiles` | Mask `1 \| 3` (`Walls`, `Player` — detected via Area2D overlap) | Hot magenta orbs & crimson needles destroy on walls, damage/graze player |
| **6** | `Pickups` | Detected by `Player` magnet/pickup overlap | XP crystals, Relic Shards, Fusion Cores, Heart-Berries (zero physics push!) |

### 8.3 Balance Math Foundations
- **Weapon Damage Formula:**
  `FinalWeaponDmg = BaseHeroWeapon × ChargeMult(tier) × (1 + MetaDamageBonus) × WeakSpotCritMult`
  - *Example (Kip, Base `28`, Tier 3 `3.0×`, Rear Crit `1.5×` on Shield-Slime):* `28 × 3.0 × 1.5 = 126 dmg` — cleanly one-shots a Wave 3 Shield-Slime (`114 HP`) on a well-banked rear rail shot!
  - *Example (Kip, Tier 3 `3.0×`, Rear Crit `2.0×` on Wave 10 Boss Overheat Stun):* `28 × 3.0 × 2.0 = 168 dmg` base, exploding to `350–500+ dmg` with Traits & Apex Fusions—yielding a dramatic, punchy **45–65 second** Boss showdown (`2600 HP`).
- **Ram Damage Formula:**
  `FinalRamDmg = BaseHeroRam × ChargeMult(tier) × (1 + MetaRamBonus)`
  - *Example (Base `26`, Tier 1 `1.0×` → Tier 2 `1.75×` = `45.5 dmg`):* Cleanly slices through Shadow Bats (`24–60 HP`) across Waves 1–9 without stopping momentum.
- **XP & Draft Economy:**
  - Wave 1–10 XP budget targets **6–8 Level-Up Drafts** plus **1–2 guaranteed Fusion Cores** (Wave 5 Mini-Boss & Wave 8 Elite), guaranteeing every run reaches at least **1 Apex Fusion** (and skillful players often reach **2 Apex Fusions**) before facing the Runic Crystal Warden.

---

## 9. Phased Development Roadmap & Playtest Evaluation Rubric

### 9.1 Phased Production Roadmap

| Phase | Milestone Scope | Definition of Done |
| :--- | :--- | :--- |
| **Phase 1 — Playable Vertical Slice *(Current Build)*** | Sector 1 Mossy Rune Pit, **Kip** & **Bramble**, locked Pure Momentum & Focus Ring physics, all 5 Monsters + Wave 5 Royal Slime + Wave 10 Crystal Warden, 8 Active Runes + 8 Tactical Passives + 6 Tier-1 Evolutions + 3 Tier-2 Apex Hybrids, **Crypt Sanctuary** 4×4 merge grid, Descend Deeper endless mode, procedural pentatonic audio, pixel sprite library, `F1` Playtest Debug Panel. | Playable start-to-finish 10-wave run in Godot 4.7.2 with zero errors, crisp pixel visuals, and verifiable fun/scalability via the Rubric below. |
| **Phase 2 — Roster, Sectors & Expansion** | Implement **Vesper** (2-bounce preview + rebounding chakrams) & **Volt** (Wall Rune Pegs + Arc Tether); add **Sector 2: Clockwork Pinball Crypt** & **Sector 3: Arcane Prism Sanctum**; expand **Crypt Sanctuary** hero & sector unlock progression. | Full 4-hero × 3-sector replayability matrix with persistent Relic Shard & Blueprint progression loop. |
| **Phase 3 — Polish, Content Packs & Release** | Hand-crafted portrait art & emote flourishes, daily seeded dungeon challenges, expansion Trait/Fusion packs, mobile haptics & safe-area polish, Android / iOS / Steam / itch.io builds. | Release-candidate performance (`60 fps` steady on mid-tier mobile) and validated retention across blind playtests. |

### 9.2 Playtest Evaluation Rubric (Testing Fun & Scalability)

Use the built-in **`F1` Playtest Debug Panel** (plus full cold runs from Wave 1) to grade the prototype against these 5 concrete pass/fail criteria before advancing to Phase 2:

| Evaluation Dimension | How to Test | Pass Criteria (Green Light) | Red Flag (Tune Immediately) |
| :--- | :--- | :--- | :--- |
| **1. Core Kinetic Feel** | Play Waves 1–3 with **Kip**, deliberately avoiding Traits at first. | Drag → 1-bounce preview → wall-squish → Brake & Fire feels snappy, rhythmic, and intrinsically satisfying within 30 seconds; pentatonic audio makes Tier 3 unmistakable without looking at pips. | Accidental fires when trying to drag; sluggish recovery; horizontal wall stalls; missed launches when Focus Ring runs out. |
| **2. Aiming & Shield Fairness** | Fight Shield-Slimes on Wave 1–4 and Royal Slime on Wave 5 under ZERO magnetism. | Front shots cleanly clang `"BLOCKED"`; slow turn + lunge turn-lock makes banking behind shields feel fair and earned; rear `1.5×` crits pop unmistakably. | Enemies snap-turn too quickly to flank; player feels cheated by unpredictable bounces or invisible shield arcs. |
| **3. Hero Differentiation** | Swap Kip ↔ Bramble (`F1` or Title) and play Waves 1–5 with each. | **Kip** feels like a surgical starlight rail-sniper; **Bramble** feels like an explosive pinball brawler chaining `-0.75` backward wall-recoil charges into shield-cracking T3 blasts. | Both heroes feel like minor stat reskins of the exact same movement rhythm. |
| **4. Roguelite Scalability & Evolutions** | Use normal play + `F1` (`Trigger Level-Up Draft`, `Spawn Fusion Core`, `Jump W8/W10`) to test at least 3 Tier-1 Evolutions (*Hemopyre*, *Glacial Storm*, *Astral Lance*) and an Apex Hybrid. | Slot-freeing Lv. 3 Evolutions and Apex Hybrids visibly transform arena geometry and deliver joyful Wave 8–9 screen-clearing bursts while still demanding dodging against Wave 10 Boss patterns. | Evolutions feel like muted numerical buffs, lag frame rate, or trivialize Wave 10 Boss mechanics in <10 seconds. |
| **5. Run Arc & Replay Pull** | Complete a full Wave 1 → 10 run without debug cheats, then test **Descend Deeper**. | Run lands cleanly in the **5–8 minute** window; Wave 4–5 creates authentic tension without feeling stat-gated; defeating the Crystal Warden sparks an immediate urge to click **Descend Deeper** or **Play Again** with the other hero. | Run drags past 12 minutes; Wave 4 feels mathematically unbeatable without meta upgrades; victory screen feels flat. |

---

## 10. Zone 2 Expansion: Sunken Temple & Yunshui Cloister

- **Sector 2 Arena (`src/arenas/sector2_sunken_temple.gd`):** Octagonal **Dragon-Spout Aqueduct** (`bg_sector2_arena.png`) with pixel-aligned **Twin Dragon Canals**, cross-sluices, and an annular Bagua basin:
  - **Canal Express Lanes (`Hydro-Skim` + `Soak`):** Surfing the painted canals (`>= 240 px/s`) trims decay, applies downstream flow assist, and awards `+1 Charge Tier` once per launch (`0.22s` surf).
  - **Dragon-Tide Surge (`12s` cycle):** Twin Dragon Heads telegraph (`2.4s`) before unleashing a `1.6s` foaming tidal wave down both canals — pushing & soaking enemies (`185` knockback) while supercharging surfing players (`+2 Charge Tiers` + `1.22x` speed + `0.35s` Tidal Grace).
  - **Central Bagua Sanctuary ("Eye of the Temple"):** Standing on the center medallion and Brake-Firing (`3.5s` cooldown) empowers the shot with `+1` bounce and forces a **Bank Shot**!
  - **Tidal Stone Pillars:** Cycle `Raised -> Sinking -> Submerged -> Rising` with radial countdown arcs; bouncing off a raised pillar triggers a `44px` **Jade Bell Ripple** that Soaks nearby foes and restores Focus.
- **Mythic Enemy & Boss Roster:** 5 original Chinese mythic units (`jade_crane` swarmer, `censer_toad` twin tide spitter, `stone_shishi` lion shielder with cyan rear talisman, `temple_bell` bullet-clearing bumper, `armored_koi` canal swimmer), F5 Mini-Boss **Xuanwu, Basalt Tortoise** (`basalt_snapper_miniboss.gd`), and F10 Sector Boss **Ao-Run, Jade Water-Dragon** (`leviathan_sluice_boss.gd` with 4 articulated segments + `2.0×` Dragon Pearl tail core).
- **Kinetic Alchemy Universal Buildcraft (14 Runes, 12 Passives, 13 Evolutions, 6 Apex Hybrids + 4 Aspects):**
  - **100% Universal Perks (Zero Zone-Locked Dead Picks):** Every Rune and Passive works cleanly across both Sector 1 and Sector 2 (`tidal_crest` forward Hydro-Surge, `sandstone_seal` universal wall/corner/pillar slam boost, `maelstrom_core` interactive Ricochet Beacons, `shatterglass_tide` universal status prism refraction, `sunken_oath` rebound Oath stacks, `abyssal_resonance` sonar ring + ping mark, `current_rider` Slipstream Stride on fast dash or water, `pillar_breaker` Cornerstone Breaker on 45-deg chamfers/pillars/bumpers, `dredgers_luck` Relic Diver on any statused foe).
  - **4 Kinetic Aspects (`crimson`, `volt`, `prism`, `abyss`):** Every Rune and Passive grants `1–3` Aspect Pips (retained after Evolutions) unlocking **Tier I (`3+ Pips`)** and **Tier II (`6+ Pips`)** cross-build Resonances (Blood Catalyst/Dominion, Kinetic Overclock/Arc Surge, Refraction Edge/Mirror Facet, Tectonic Weight/Breaker Mantle).
- **Yunshui Cloister Town & Unlock (`MetaManager` v4):** Unlocks after clearing Sector 1 Floor 10 + upgrading `3` Zone 1 trades to `T3+` (or toggling `Zone 2` in the `F1` Playtest Debug Panel). All **6 Chinese trades** (`reef_mason`, `kelp_bakery`, `tide_shrine`, `diver_tavern`, `pearl_alchemist`, `dredger_market`) stack globally with Zone 1 Ironhaven bonuses across bank-crit base, Boss Posture break, Wall Slam, Dash i-frames, Tidal Grace, Focus Graze, Hydro-Skim, Rare Draft Pity, Rare Rune Pin, and Shard→Blueprint Transmutation (`120 SHD → 1 BP`).
