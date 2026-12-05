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
        W5 --> FUSE["Slot-Freeing Apex Fusion & Draft Spikes"]
        FUSE --> W8["Waves 6-9: Screen-Clearing Synergy Surge"]
        W8 --> W10["Wave 10: Runic Crystal Warden Boss"]
        W10 --> ENDLESS["Optional: Descend Deeper (Wave 11+ Abyss)"]
    end

    subgraph Macro["Macro-Loop (Cozy Guild Camp Meta)"]
        LOOT["Collect Relic Shards & Ancient Grimoires"] --> HUB["Cozy Guild Camp Upgrades"]
        HUB --> TALENT["Relic Shards: Vertical Talents (Hard Cap Lv.5)"]
        HUB --> UNLOCK["Grimoires: Heroes, Sectors, Reroll/Banish, Fusions"]
        TALENT --> DEPLOY["Deploy Next Run"]
        UNLOCK --> DEPLOY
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

Every wall or elastic bumper bounce increments `charge_tier` up to `RunManager.get_max_charge_tier()` (default `3`, unlocked to `4` via **Overcharge Rune**). Bouncing also triggers micro hit-stop, a `50ms` `wall_squish` animation pose, wall-rim glow flash, and an ascending pentatonic chime.

| Charge Tier | Bounces Required | Damage Multiplier | Diegetic Visuals | Hit-Stop | Audio Pitch (Pentatonic) |
| :--- | :---: | :---: | :--- | :---: | :--- |
| **Tier 0 (Cold)** | `0` | `1.0×` (Ram only / baseline) | Subtle motion ribbon, 0 orbiting pips | — | Launch whoosh |
| **Tier 1 (Primed)** | `1` | `1.0×` (Signature Weapon active) | Crisp hero-colored ribbon, **1** glowing chevron pip | `12 ms` | `1.000×` (Root) |
| **Tier 2 (Charged)** | `2` | `1.75×` (Upgraded shot form) | Bright thick ribbon + spark flecks, **2** pips | `18 ms` | `1.122×` (Major 2nd) |
| **Tier 3 (MAX)** | `3` | `3.0×` (Apex weapon behavior) | Crackling high-bloom plasma trail, **3** pips | `28 ms` | `1.335×` (Perfect 4th) + harmonic chime |
| **Tier 4 (OVERDRIVE)** | `4` *(Overcharge Rune)* | `4.5×` (Supernova burst) | Prismatic gold-lightning wake, **4** orbiting pips | `34 ms` | `1.498×` (Perfect 5th) + resonant chord |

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
| **Bramble** *(Playable Now)*<br>*The Grumpy Tiny Breacher* | Compact crimson-and-brass dwarf knight, glowing amber furnace visor, comically oversized **Dragon-Belch Blunderbuss** | **HP:** `6`<br>**Launch:** `650 px/s`<br>**Brake Damping:** **`-0.75`** *(explosive backward recoil!)* | **Dragon-Belch Blunderbuss** (`kickback_flak_pellet.gd`):<br>• **T1:** 5 fiery slag pellets.<br>• **T2:** 8 pellets + heavy knockback.<br>• **T3:** 12 explosive dragon-slag pellets that **CRACK enemy front shields for 2.5s** and ignite targets! | **Pinball Recoil:** If Bramble's `-0.75` backward recoil slams into a wall or bumper within `0.45s` of Brake & Fire, instantly gain **+1 Charge Tier** and **+30% Focus energy**! |
| **Vesper** *(Phase 2 Unlock)*<br>*The Smug Spell-Rogue* | Sleek violet-and-cream hooded cat/elf duelist wielding crescent moon-silver twin chakrams | **HP:** `4`<br>**Launch:** `740 px/s`<br>**Brake Damping:** `0.30` *(silky tactical drift)* | **Rebounding Moon Chakrams:**<br>Curved crescent blades that bounce off dungeon walls, gaining **`+35%` damage per wall bounce** (1 / 2 / 3 bounces at T1 / T2 / T3). | **Geometry Snob:** Focus Ring trajectory preview draws **2 wall reflections** instead of 1, unlocking surgical double-bank trick shots behind shields. |
| **Volt** *(Phase 2 Unlock)*<br>*The Overworked Rune-Mimic* | Oddly cute amber-and-teal animated rune-chest golem with tired sparkling eyes & twin lightning antennae | **HP:** `5`<br>**Launch:** `670 px/s`<br>**Brake Damping:** `0.20` *(grounded thump)* | **Wall Rune Pegs & Arc Tether:**<br>Shots plant persistent glowing **Rune Pegs** on walls (max 3). Linking 3 pegs forms a crackling **Arc Tether Triangle** that zaps enemies inside and acts as elastic bounce pegs! | **Circuit Breaker:** Bouncing directly off your own Rune Pegs grants **+1 Charge Tier** and arcs a lightning surge down every connected tether edge. |

---

## 4. Dungeon Sectors, Cute Bestiary & Boss Encounters

### 4.1 Three Replayable Dungeon Sectors

| Sector | Layout & Playable Bounds | Arena Mechanic | Strategic Identity |
| :--- | :--- | :--- | :--- |
| **Sector 1: Mossy Rune Pit** *(Playable Prototype)* | `ARENA_RECT = Rect2(16, 44, 328, 580)` with **`CHAMFER_SIZE = 34.0`** 45° beveled stone corners | Clean chamfered walls eliminate dead 90° corner traps; glowing cyan impact-rim pulses highlight wall bounces; Boss spawns temporary side bumpers. | Purest skill expression for learning deterministic bank angles, rear-shield crits, and charge timing. |
| **Sector 2: Clockwork Pinball Crypt** *(Phase 2)* | Brass-tiled portrait vault with 2–3 fixed octagonal elastic rune bumpers + periodic side wall wind vents | Fixed central bumpers multiply mid-room Tier-3 chains; rhythmic telegraphed wind jets gently curve mid-flight arcs. | High-tempo pinball chaos rewarding Bramble recoil bounces and Frost Wake area denial. |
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
| **Spiky Puffer-Shroom** (`puffer_shroom`) | `24×24` (`is_spiked = true`) | `50 + wave × 14` | Angry crimson-capped mushroom pulsing a danger aura while drifting across lanes; explodes into 4 slow radial magenta orbs on death. | **Anti-Ram Hazard!** ALWAYS damages player on contact regardless of speed. Brake & Fire from mid-range or slice its cluster with AoE Traits. |

### 4.3 Mini-Boss & Wave 10 Sector Boss

#### Wave 5 Mini-Boss: Giant Royal Shield-Slime (`royal_slime`, `44×44`, `850 HP`)
A pompous, crown-wearing mega-slime knight flanked by Shadow Bat escorts. Executes telegraphed turn-locked heavy lunges, releases 6-orb magenta rings, and periodically summons 2 Shadow Bats. **Guaranteed Drops:** **1 Fusion Core** (triggering an immediate Apex Fusion opportunity), **1 Ancient Grimoire**, and a generous Relic Shard shower.

#### Wave 10 Sector 1 Boss: The Runic Crystal Warden (`crystal_warden`, `64×64`, `2600 HP`)
An imposing yet oddly cute ancient stone-and-gold rune golem wielding **twin Bastion stone shields** across its front arc while its radiant **Heart-Crystal** pulses exposed along its left, right, and rear flanks (**`2.0×` weak-spot crit multiplier**).

- **Phase 1 (100% – 50% HP — Bastion Stance):**
  - Calls the arena (`spawn_temp_bumper`) to materialize glowing elastic **Rune Bumpers** along the left and right walls—explicitly carving natural bank-shot alleys behind its twin Bastion shields!
  - Alternates **sweeping spiral magenta bullet curtains** (tuned for Focus Ring weaves and *Blink Graze* triggers) with a **telegraphed wide center vertical laser** that pushes the player out toward the side bumpers to supercharge a Tier 3/4 counter-bank.
- **Phase 2 (50% – 0% HP — Shattered Core / Enraged):**
  - Dramatic hit-stop + golden shatter burst fractures one Bastion plate, permanently narrowing its front shield arc (`shield_arc_dot = 0.65`) while increasing rotation speed.
  - Summons waves of 3 Shadow Bats alongside crisscrossing red telegraph lasers, then launches a heavy charge slam culminating in a glowing **`2.5s` Overheat Stun Window** (`shield_cracked_timer = 2.5`) where a Tier 3/4 Brake & Fire vaporizes massive chunks of its HP bar!
- **Victory Reward:** Drops **2 Ancient Grimoires**, Relic Shard jackpot, and opens the post-Boss decision banner: **`DESCEND DEEPER (ABYSS)`** (continue into Wave 11+ endless scaling with your broken build!) or **`PLAY AGAIN` / `CHANGE HERO`**.

### 4.4 Curated 10-Wave Sprint Progression (5–8 Minutes)

| Wave | Curated Roster | Design Purpose & Pacing Beat |
| :---: | :--- | :--- |
| **1** | Shadow Bats + 2 Shield-Slimes | Teaches high-speed bat slicing & instant wall-bank rear crits within the first 15 seconds. |
| **2** | Shield-Slimes + Sleepy Rune Totem + Bats | Introduces mid-arena mobile charge bumpers and 4-way magenta orb weaving. |
| **3** | Cyclops Lantern-Eyes + Shield-Slimes + Puffer-Shroom | Introduces corner snipers (laser telegraphs) and the non-rammable spiky mushroom rule. |
| **4** | Crossfire Mix (Slimes + Lantern-Eyes + Shrooms + Totem) | **First Skill-Solvable Wall:** tight geometry pressure that rewards crisp banking, Focus dodging, and Level 2–3 Trait synergy—fair on Run 1 with zero meta upgrades. |
| **5** | **Giant Royal Shield-Slime Mini-Boss** + Bat Escorts | Mid-run climax! Guarantees a **Fusion Core** drop (+1 Grimoire) to ignite your first Apex Fusion. |
| **6–7** | Layered Shield + Sniper + Totem + Shroom Squads | Escalates geometric puzzle density; players test their freshly forged Apex Fusion against tougher mixed packs. |
| **8–9** | High-Density Power-Fantasy Swarm Surges (+ Wave 8 Elite **Fusion Core**) | **Exhilarating Payoff Window!** Dual-Fusion or high-rank Trait builds chain lightning, frost detonations, and vortex blasts across packed waves. |
| **10** | Arena Clears → **The Runic Crystal Warden Boss** | 45–65 second two-phase showcase testing wall-bumper banking, Focus dodging, and Overheat Stun burst execution. |
| **11+** | **Descend Deeper (Optional Endless Abyss)** | Procedural escalating mixed surges + periodic mini-bosses for players who want to push a godlike build to its absolute limit. |

---

## 5. Roguelite Buildcraft: 8 Behavioral Traits & 5 Slot-Freeing Apex Fusions

### 5.1 Four-Slot Trait Economy & Slot-Freeing Fusions
Players can hold up to **4 Active Traits** simultaneously (each upgrading **Lv.1 → Lv.3**). Rather than boring `+10% damage` stat sticks, every Trait mutates a core kinetic verb (*Bounce*, *Brake*, *Flight*, *Graze*, *Ram*).

When you hold two compatible Traits—and either pick up a **Fusion Core** (guaranteed at Wave 5 & Wave 8) or level up with both partners at **Lv.2+**—the Draft offers a radiant golden **APEX FUSION CARD**. Selecting it merges both Traits into a transcendent **Apex Fusion** and **frees one inventory slot**, letting your build snowball into glorious Wave 8–9 screen-clearing chaos!

### 5.2 The 8 Behavioral Traits

| Trait Name | Internal ID | Kinetic Trigger | Lv.1 / Lv.2 / Lv.3 Scaling | Fusion Partners |
| :--- | :--- | :--- | :--- | :--- |
| **Rune-Spark** | `wall_spark` | Wall Bounce | Fires `1 / 2 / 3` perpendicular `SparkBolt`s into the arena on every wall hit. | *Volley Split* → **Prism Storm**<br>*Quake Brake* → **Seismic Resonance** |
| **Quake Brake** | `shockwave_brake` | Brake & Fire | Emits an expanding `ShockwaveRing` (`75 / 105 / 135 px` radius) that damages enemies and **destroys enemy bullets**. | *Frost Wake* → **Shatter Nova**<br>*Rune-Spark* → **Seismic Resonance** |
| **Frost Wake** | `cryo_wake` | High-Speed Flight (`>400 px/s`) | Drops frosty slipstream nodes every `0.08s` that chill/slow enemies by `-30% / -45% / -60%` for `3.0s`. | *Quake Brake* → **Shatter Nova** |
| **Volley Split** | `split_shot` | Brake & Fire | Adds `+1 / +2 / +3` angled side projectiles of your Signature Weapon (`-20%` dmg/side bolt). | *Rune-Spark* → **Prism Storm** |
| **Blink Graze** | `phase_graze` | Near-Miss (`<34 px`) in Focus Ring | Refills `20% / 30% / 40%` Focus energy and grants **`+1` Charge Tier** (`0.35s` per-bullet CD). | *Overcharge Rune* → **Chrono Surge** |
| **Soul Leech** | `kinetic_leech` | Ram Hit / Kill | Ramming restores `+15% / +22% / +30%` velocity surge and detonates a kinetic mini-blast on ram kills. | *Vortex Snare* → **Singularity Pinball** |
| **Overcharge Rune** | `overclock_capacitor` | Wall Bounce / Cap | Unlocks **Tier 4 OVERDRIVE (`4.5×`)** and boosts bounce speed retention by `+6% / +10% / +14%`. | *Blink Graze* → **Chrono Surge** |
| **Vortex Snare** | `gravity_snare` | Weapon Hit / Brake Point | Gently pulls nearby enemies inward toward weapon impacts and brake anchors, clumping mobs for piercing lines. | *Soul Leech* → **Singularity Pinball** |

### 5.3 The 5 Slot-Freeing Apex Fusions

| Apex Fusion | Internal ID | Recipe (Frees 1 Slot!) | Transformative Gameplay Effect |
| :--- | :--- | :--- | :--- |
| **Prism Storm** | `prism_storm` | *Rune-Spark* + *Volley Split* | Every single wall bounce blasts a full **3-way fan of your hero's Signature Weapon** at `50%` power directly into the room! |
| **Shatter Nova** | `shatter_nova` | *Quake Brake* + *Frost Wake* | Braking simultaneously detonates **ALL active Frost Wake trail nodes** across the arena, dealing **`3×` shatter damage** to every chilled enemy! |
| **Chrono Surge** | `chrono_surge` | *Blink Graze* + *Overcharge Rune* | Reaching Tier 3+ grants `0.5s` of **invulnerable bullet-eating Overdrive**, and every Focus graze launches homing lightning sparks at the nearest enemy! |
| **Singularity Pinball** | `singularity_pinball` | *Soul Leech* + *Vortex Snare* | High-speed ramming drags nearby enemies into a swirling gravitational vortex behind you; **Brake & Fire obliterates the entire bunched cluster**! |
| **Seismic Resonance** | `seismic_resonance` | *Rune-Spark* + *Quake Brake* | Your last **2 wall-impact coordinates** (`player.last_wall_hits`) simultaneously echo your Brake & Fire shockwave, turning the perimeter into an earthquake trap! |

---

## 6. Cozy Guild Camp Meta-Hub & UI Ergonomics

### 6.1 In-Combat HUD & Diegetic Focus Language
- **Diegetic World Feedback (Eyes Stay on Your Hero):**
  - **Focus Ring Arc:** Crisp circular stamina arc drawn right around the hero during slow-mo; turns urgent crimson and pulses below `25%`.
  - **Orbiting Charge Pips:** `3` (or `4`) glowing geometric chevrons orbit the hero matching current Charge Tier, paired with a scaling `Line2D` wake trail and subtle screen-edge `focus_vignette.gdshader` fading in over `80ms`.
  - **1-Bounce Vector Preview:** Drawn cleanly in crisp hi-res canvas space against chamfered walls and bumpers (2 bounces for Vesper)—vanishes the instant you launch so flight stays pure!
- **Portrait `360×640` HUD Chrome (`CombatHUD`):**
  - `y = 0..4`: Full-width glowing **4px XP Progress Ribbon**.
  - `y = 4..42`: Compact semi-transparent dungeon stone header — **Left:** animated HP heart pips (flash white & shake on damage); **Center:** `WAVE X / 10` (or `ABYSS W11`) with mini-boss crown at W5 & boss skull at W10; **Right:** Relic Shards counter, Pause (`||`), and clickable `[F1] Test` pill for desktop playtesting.
  - Contextual **Boss HP Bar** directly beneath header with Boss title and a crisp `50%` Phase 2 notch.
  - Unobtrusive bottom-corner Equipped Trait / Fusion icon badges (`max 4 slots`) + fade-out Wave 1 control tip.

### 6.2 Cozy Guild Camp Hub & Thumb-Zone Drafting
- **Trait & Fusion Draft Overlay (`DraftOverlay`, `PROCESS_MODE_ALWAYS`):**
  - Snappy `0.15s` pop-in presenting **3 crisp Trait Cards** anchored in the **middle-lower thumb zone** for comfortable one-handed portrait tapping.
  - Each card displays its `24×24` pixel-art icon (`assets/sprites/icons/`), Trait Name, Level pips (`Lv.1 → Lv.2`), punchy 1-line kinetic effect, and a shimmering golden **`FUSION PAIR!`** badge whenever it pairs with an already-equipped Trait.
  - Bottom utility strip shows the 4 Equipped Trait slots plus **Reroll** and **Banish** buttons.
- **Cozy Guild Camp Dual-Currency Progression (`MetaManager` → `user://ricochet_zero_save.json`):**
  - **Relic Shards (Soft Currency — Vertical Power, Hard-Capped at Lv.5):**
    - *Rune Temper* (`+6%` weapon damage/level, max `+30%`)
    - *Impact Plating* (`+8%` ram damage/level, max `+40%`)
    - *Guild Vitality* (`+1` Max HP at Lv.2 & Lv.5, max `+2 HP`)
    - *Chrono Lens* (`+0.08s` Focus capacity & `+8%` recharge/level, max Lv.5)
    - *Loot Magnet* (`+14 px` pickup magnet radius/level, max `+70 px`)
  - **Ancient Grimoires (Milestone Currency — Horizontal Variety & Agency):**
    - Unlock additional playable Heroes (**Bramble** unlocked for free in prototype; **Vesper** & **Volt** unlockable in full release)
    - Unlock Draft utility (**+1 Reroll**, **+1 Banish** per run)
    - Unlock **Sector 2: Clockwork Pinball Crypt** & **Sector 3: Arcane Prism Sanctum**
    - Unlock expansion Trait & Apex Fusion packs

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
    meta_manager.gd              # Persistent JSON save (user://ricochet_zero_save.json)
    run_manager.gd               # Run state, wave/XP/HP signals, Trait & Fusion state, damage math
    vfx_manager.gd               # Decoupled hit-stop, camera trauma, particles, floating numbers
    audio_manager.gd             # Procedural WAV synthesizer + Focus Ring SFX low-pass tween
  resources/
    data_registry.gd             # Static definitions: 4 Heroes, 8 Traits, 5 Apex Fusions, Bestiary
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
    trait_engine.gd              # Signal-driven execution of all 8 Traits & 5 Apex Fusions
  ui/
    combat_hud.gd, draft_overlay.gd, title_overlay.gd, run_summary_overlay.gd, playtest_debug_panel.gd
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
| **Phase 1 — Playable Vertical Slice *(Current Build)*** | Sector 1 Mossy Rune Pit, **Kip** & **Bramble**, locked Pure Momentum & Focus Ring physics, all 5 Monsters + Wave 5 Royal Slime + Wave 10 Crystal Warden, all 8 Traits + 5 Slot-Freeing Apex Fusions, Descend Deeper endless mode, procedural pentatonic audio, pixel sprite library, `F1` Playtest Debug Panel. | Playable start-to-finish 10-wave run in Godot 4.7.2 with zero errors, crisp pixel visuals, and verifiable fun/scalability via the Rubric below. |
| **Phase 2 — Roster, Sectors & Guild Camp Hub** | Implement **Vesper** (2-bounce preview + rebounding chakrams) & **Volt** (Wall Rune Pegs + Arc Tether); add **Sector 2: Clockwork Pinball Crypt** & **Sector 3: Arcane Prism Sanctum**; build the interactive **Cozy Guild Camp** upgrade & unlock UI screen. | Full 4-hero × 3-sector replayability matrix with persistent Relic Shard & Grimoire progression loop. |
| **Phase 3 — Polish, Content Packs & Release** | Hand-crafted portrait art & emote flourishes, daily seeded dungeon challenges, expansion Trait/Fusion packs, mobile haptics & safe-area polish, Android / iOS / Steam / itch.io builds. | Release-candidate performance (`60 fps` steady on mid-tier mobile) and validated retention across blind playtests. |

### 9.2 Playtest Evaluation Rubric (Testing Fun & Scalability)

Use the built-in **`F1` Playtest Debug Panel** (plus full cold runs from Wave 1) to grade the prototype against these 5 concrete pass/fail criteria before advancing to Phase 2:

| Evaluation Dimension | How to Test | Pass Criteria (Green Light) | Red Flag (Tune Immediately) |
| :--- | :--- | :--- | :--- |
| **1. Core Kinetic Feel** | Play Waves 1–3 with **Kip**, deliberately avoiding Traits at first. | Drag → 1-bounce preview → wall-squish → Brake & Fire feels snappy, rhythmic, and intrinsically satisfying within 30 seconds; pentatonic audio makes Tier 3 unmistakable without looking at pips. | Accidental fires when trying to drag; sluggish recovery; horizontal wall stalls; missed launches when Focus Ring runs out. |
| **2. Aiming & Shield Fairness** | Fight Shield-Slimes on Wave 1–4 and Royal Slime on Wave 5 under ZERO magnetism. | Front shots cleanly clang `"BLOCKED"`; slow turn + lunge turn-lock makes banking behind shields feel fair and earned; rear `1.5×` crits pop unmistakably. | Enemies snap-turn too quickly to flank; player feels cheated by unpredictable bounces or invisible shield arcs. |
| **3. Hero Differentiation** | Swap Kip ↔ Bramble (`F1` or Title) and play Waves 1–5 with each. | **Kip** feels like a surgical starlight rail-sniper; **Bramble** feels like an explosive pinball brawler chaining `-0.75` backward wall-recoil charges into shield-cracking T3 blasts. | Both heroes feel like minor stat reskins of the exact same movement rhythm. |
| **4. Roguelite Scalability & Fusions** | Use normal play + `F1` (`Trigger Level-Up Draft`, `Spawn Fusion Core`, `Jump W8/W10`) to test at least 3 Apex Fusions (*Prism Storm*, *Shatter Nova*, *Seismic Resonance*). | Slot-freeing Fusions visibly transform arena geometry and deliver joyful Wave 8–9 screen-clearing bursts while still demanding dodging against Wave 10 Boss patterns. | Fusions feel like muted numerical buffs, lag frame rate, or trivialize Wave 10 Boss mechanics in <10 seconds. |
| **5. Run Arc & Replay Pull** | Complete a full Wave 1 → 10 run without debug cheats, then test **Descend Deeper**. | Run lands cleanly in the **5–8 minute** window; Wave 4–5 creates authentic tension without feeling stat-gated; defeating the Crystal Warden sparks an immediate urge to click **Descend Deeper** or **Play Again** with the other hero. | Run drags past 12 minutes; Wave 4 feels mathematically unbeatable without meta upgrades; victory screen feels flat. |
