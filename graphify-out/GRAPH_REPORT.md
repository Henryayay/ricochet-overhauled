# Graph Report - Overhauled Ricochet  (2026-12-12)

## Corpus Check
- Corpus is ~47,188 words - fits in a single context window. You may not need a graph.

## Summary
- 1370 nodes · 3877 edges · 71 communities (55 shown, 16 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 10 edges (avg confidence: 0.88)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- VFX Manager & Combat Loop
- Dark Fantasy Sprite Generator
- Player Pinball & Brake-Fire
- Arena Layout & Art Production
- Base Enemy & Bank-Shot Crits
- Procedural Synth Audio Manager
- Sprite Library & Enemy Bullets
- Meta Sanctuary Power & Stats
- Town Environment Sprite Generator
- Run Economy & Slot Budgets
- Hero Portrait Sheet Builder
- Sanctuary Town World & Scenery
- Sanctuary Building & Merge UI
- Wave Spawner & Floor Events
- GitHub Pages Deploy Workflow
- Trait & Rune Icon Generator
- Game Data Registry & Resources
- Sprite Canvas & Glow Primitives
- Crystal Warden Floor 10 Boss
- Dark Fantasy UI Theme & Fonts
- Combat HUD & Floor Modifiers
- Main Game Loop & Scene Flow
- Royal Slime Floor 5 Miniboss
- Dual-Track Evolutions & Apex Hybrids
- Audio & Screen Shake Settings
- Trait Draft & Fusion Overlay
- Standard Enemy AI & Movement
- Run Initialization & Rebalance Tests
- Settings Modal & Volume Controls
- Fusion Recipes & Unlock Queries
- Sanctuary Tile Grid & Placement
- Hero & Enemy Sprite Painters
- Meta Save & Currency Mutations
- Run Summary & Loot Overlay
- Blacksmith Forge Upgrade UI
- Title Screen & Save Reset
- Sanctuary Progression & Zone Portal
- Trait Weights & Draft Offers
- Manifest Color Palette Tokens
- Player Focus Ring & Aim Reticle
- Rune & Passive Slot Management
- PNG Encoder & Contact Sheets
- Art Manifest Root Config
- Arena Manifest Geometry & Zones
- Rune Totem Enemy Behavior
- Pure Sniper Precision Rules
- Three-Layer Contrast Spec
- Puffer-Shroom Enemy Behavior
- Manifest Outer Backdrop Rect
- Manifest Playable Arena Rect
- Manifest HUD Safe Lanes
- Manifest Ink & Outline Colors
- Boss Glints & Endless Abyss
- Sanctuary Buildings & Merge Grid
- Balance Pacing & Engineering Rules
- Godot AI MCP Bridge Docs
- Rune Totem Sprite Helper
- Bumper Tile Sprite Helper
- Bramble Hero Sprite Helper
- Crystal Warden Sprite Helper
- Lantern-Eye Sprite Helper
- Relic Shard Pickup Helper
- XP Crystal Pickup Helper
- Flak Pellet Sprite Helper
- Rail Bolt Sprite Helper
- Puffer-Shroom Sprite Helper
- Sector 2 Clockwork Crypt
- Sector 3 Arcane Prism Sanctum
- Six-Layer Physics Collision Matrix

## God Nodes (most connected - your core abstractions)
1. `MetaManager (meta_manager.gd)` - 179 edges
2. `RunManager (run_manager.gd)` - 169 edges
3. `AudioManager (audio_manager.gd)` - 121 edges
4. `VFXManager (vfx_manager.gd)` - 94 edges
5. `BaseEnemy (base_enemy.gd)` - 84 edges
6. `Player (player.gd)` - 73 edges
7. `Canvas` - 62 edges
8. `TraitEngine (trait_engine.gd)` - 60 edges
9. `DataRegistry (data_registry.gd)` - 59 edges
10. `_run_all()` - 55 edges

## Surprising Connections (you probably didn't know these)
- `Pure Sniper Precision (Zero Auto-Homing)` --semantically_similar_to--> `Hardcore Pure Momentum Aim`  [INFERRED] [semantically similar]
  GEMINI.md → docs/GAME_DESIGN_DOCUMENT.md
- `Environment Tileset, Roads & Props Generator` --semantically_similar_to--> `New Zone Art Pack Deliverable Checklist`  [INFERRED] [semantically similar]
  .agents/skills/zone-town-design/SKILL.md → art_production_kit/ART_PRODUCTION_BRIEF.md
- `Zone Trade Roster & Economy Balance (Option A)` --references--> `MetaManager (meta_manager.gd)`  [EXTRACTED]
  .agents/skills/zone-town-design/SKILL.md → src/autoload/meta_manager.gd
- `Lean Combat Randomiser Rules` --references--> `RunManager (run_manager.gd)`  [EXTRACTED]
  .agents/skills/gameplay-balance/SKILL.md → src/autoload/run_manager.gd
- `Pure Sniper Precision Budget` --rationale_for--> `RunManager (run_manager.gd)`  [EXTRACTED]
  .agents/skills/gameplay-balance/SKILL.md → src/autoload/run_manager.gd

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Kinetic Combat Micro-Loop** — docs_game_design_document_focus_ring, docs_game_design_document_pure_momentum_aim, docs_game_design_document_kinetic_charge_tier, docs_game_design_document_brake_and_fire, docs_game_design_document_bank_shot_crit [EXTRACTED 1.00]
- **Two-Tier Rune Evolution Pipeline** — docs_game_design_document_dual_track_slot_economy, docs_game_design_document_structure_apothecary, docs_game_design_document_hemopyre, docs_game_design_document_eclipse_singularity, docs_game_design_document_crimson_sovereign [EXTRACTED 1.00]
- **Bank-Shot Precision Balance Governance** — gemini_pure_sniper_precision, gemini_bank_shot_only_crits, _agents_skills_gameplay_balance_skill_pure_sniper_precision, _agents_skills_gameplay_balance_skill_bank_shot_crit_contract, docs_game_design_document_bank_shot_crit [INFERRED 0.95]
- **Combat Sprite & Color Contrast Production System** — art_production_kit_art_production_brief_three_layer_color_contrast_rule, art_production_kit_art_production_brief_master_dark_fantasy_palette, art_production_kit_art_production_brief_playable_hero_sprite_spec, art_production_kit_art_production_brief_enemy_boss_sprite_spec [EXTRACTED 1.00]
- **Sanctuary Hub Rendering & Scenery Architecture** — _agents_skills_zone_town_design_skill_pre_baked_terrain_canvas, _agents_skills_zone_town_design_skill_auto_yield_scenery_rule, _agents_skills_zone_town_design_skill_living_town_atmosphere, src_ui_sanctuary_town_world [EXTRACTED 1.00]

## Communities (71 total, 16 thin omitted)

### Community 0 - "VFX Manager & Combat Loop"
Cohesion: 0.06
Nodes (86): Bramble / Torin (Heavy Recoil-Brawler), Kip (The Reckless Guild Courier), Tavern (tavern), play_pickup(), get_weapon_damage(), VFXManager (vfx_manager.gd), _get_vfx_parent(), _prune_active_list() (+78 more)

### Community 1 - "Dark Fantasy Sprite Generator"
Cohesion: 0.05
Nodes (25): Canvas, DirRig, _draw_torin_frame(), _draw_vael_frame(), _draw_vesper_frame(), _draw_volt_frame(), hx(), main() (+17 more)

### Community 2 - "Player Pinball & Brake-Fire"
Cohesion: 0.07
Nodes (59): Brake & Fire, play_bounce(), set_focus_muffle(), signal hp_changed, start_endless_mode(), set_base_time_scale(), Player (player.gd), _add_temp_exception() (+51 more)

### Community 3 - "Arena Layout & Art Production"
Cohesion: 0.05
Nodes (46): Environment Tileset, Roads & Props Generator, Gap-Free 4-Bit Cobblestone Autotile (128x128), Sequential Texture Reimport & Headless Town Verification, Squared Courtyard Pads (yard_pad.png), Zone Trade Roster & Economy Balance (Option A), Zone Town & Building Design Workflow, Arena Architecture & Geometry (360x640), AI Art Production Framework & Zone Creation Guide (+38 more)

### Community 4 - "Base Enemy & Bank-Shot Crits"
Cohesion: 0.07
Nodes (37): Bank-Shot Crits, play_enemy_die(), record_enemy_kill(), BaseEnemy (base_enemy.gd), _affix_tag(), _apply_status_tick_damage(), _build_collision_shape(), _build_visuals() (+29 more)

### Community 5 - "Procedural Synth Audio Manager"
Cohesion: 0.09
Nodes (48): Procedural Pentatonic Audio & Focus Low-Pass, AudioManager (audio_manager.gd), _make_wav(), _play_stream(), _ready(), _setup_bus(), _setup_pool(), _synth_arpeggio() (+40 more)

### Community 6 - "Sprite Library & Enemy Bullets"
Cohesion: 0.09
Nodes (44): 4-Pose Hero Pixel-Art Animation Spec, EnemyBullet (enemy_bullet.gd), _build_collision(), _build_visuals(), _make_fallback_texture(), _on_body_entered(), _ready(), destroy_bullet() (+36 more)

### Community 7 - "Meta Sanctuary Power & Stats"
Cohesion: 0.10
Nodes (41): MetaManager (meta_manager.gd), _legacy_idx_to_tile(), _ready(), get_boss_heal_bonus(), get_building_effective_power(), get_building_max_tier(), get_building_tier_units(), get_building_total_power() (+33 more)

### Community 8 - "Town Environment Sprite Generator"
Cohesion: 0.25
Nodes (37): add_outline(), blend_layer(), build_preview(), draw_flower(), draw_line(), draw_tuft(), fill_ellipse(), fill_rect() (+29 more)

### Community 9 - "Run Economy & Slot Budgets"
Cohesion: 0.10
Nodes (38): play_level_up(), RunManager (run_manager.gd), _sync_legacy_collections(), add_run_blueprints(), add_run_grimoires(), add_run_shards(), add_xp(), execute_fusion() (+30 more)

### Community 10 - "Hero Portrait Sheet Builder"
Cohesion: 0.09
Nodes (21): add_hero_ambient_fx(), animate_grounded_breath(), boost_accent_pixels(), boost_marrow_contrast(), build_hero_sheet(), clean_interior_hollow_holes(), _clean_marrow_strip_cell(), crisp_dark_outline() (+13 more)

### Community 11 - "Sanctuary Town World & Scenery"
Cohesion: 0.11
Nodes (32): Living Town Atmosphere & Strolling Townsfolk, _normalize_building_id(), is_valid_tile(), load_data(), parse_tile_key(), SanctuaryTownWorld (sanctuary_town_world.gd), _bake_ground_texture(), _build_road_network() (+24 more)

### Community 12 - "Sanctuary Building & Merge UI"
Cohesion: 0.16
Nodes (35): play_ui_click(), find_nearest_empty_tile(), get_build_cost(), get_building_def(), get_building_defs(), get_building_tier_name(), SanctuaryOverlay (sanctuary_overlay.gd), _attempt_merge() (+27 more)

### Community 13 - "Wave Spawner & Floor Events"
Cohesion: 0.11
Nodes (29): Plump Shadow Bat, signal wave_cleared, setup_context(), ShadowBat (shadow_bat.gd), WaveSpawner (wave_spawner.gd), _apply_floor_event(), _build_themed_wave_plan(), _build_wave_plan() (+21 more)

### Community 14 - "GitHub Pages Deploy Workflow"
Cohesion: 0.06
Nodes (34): runs-on, steps, concurrency, cancel-in-progress, group, environment, needs, runs-on (+26 more)

### Community 15 - "Trait & Rune Icon Generator"
Cohesion: 0.12
Nodes (24): _draw_icon_chrono_surge(), _draw_icon_cryo_wake(), _draw_icon_gravity_snare(), _draw_icon_kinetic_leech(), _draw_icon_overclock_capacitor(), _draw_icon_phase_graze(), _draw_icon_prism_storm(), _draw_icon_seismic_resonance() (+16 more)

### Community 16 - "Game Data Registry & Resources"
Cohesion: 0.14
Nodes (28): Vesper (Phase 2 Unlock), Volt (Phase 2 Unlock), CharacterData (character_data.gd), DataRegistry (data_registry.gd), _ensure_initialized(), _init_enemies(), _init_fusions(), _init_heroes() (+20 more)

### Community 17 - "Sprite Canvas & Glow Primitives"
Cohesion: 0.15
Nodes (3): Canvas, hx(), with_alpha()

### Community 18 - "Crystal Warden Floor 10 Boss"
Cohesion: 0.19
Nodes (26): play_boss_roar(), signal boss_banner_requested, add_camera_shake(), get_entities_root(), CrystalWardenBoss (crystal_warden_boss.gd), _build_crisscross_lasers(), _choose_next_pattern(), _clear_enemy_bullets() (+18 more)

### Community 19 - "Dark Fantasy UI Theme & Fonts"
Cohesion: 0.12
Nodes (19): DarkFantasyTheme (dark_fantasy_theme.gd), _load_hd_font(), apply_arcade_logo_label(), apply_arcade_sub_label(), apply_body_label(), apply_display_label(), apply_pixel_label(), apply_ui_label() (+11 more)

### Community 20 - "Combat HUD & Floor Modifiers"
Cohesion: 0.11
Nodes (19): Dynamic Floor Progression & Lean Combat Randomiser, _on_player_brake_fired(), CombatHUD (combat_hud.gd), _build_pause_modal(), _build_ui(), _layout_for_viewport(), _on_hp_changed(), _on_traits_changed() (+11 more)

### Community 21 - "Main Game Loop & Scene Flow"
Cohesion: 0.18
Nodes (22): _clear_arena_entities(), _descend_deeper(), _on_boss_hp_changed_cam(), _on_draft_closed(), _on_run_ended(), _on_viewport_size_changed(), _open_hub(), _return_to_title() (+14 more)

### Community 22 - "Royal Slime Floor 5 Miniboss"
Cohesion: 0.17
Nodes (21): play_perilous_glint(), play_shockwave(), signal boss_hp_changed, get_depth_bullet_speed_multiplier(), spawn_bullet(), trigger_perilous_flash(), RoyalSlimeMiniboss (royal_slime_miniboss.gd), _count_living_bats() (+13 more)

### Community 23 - "Dual-Track Evolutions & Apex Hybrids"
Cohesion: 0.10
Nodes (22): Abyssal Maul (Tier-1 Evolution), Astral Lance (Tier-1 Evolution), Crimson Fang, Crimson Sovereign (Tier-2 Apex Hybrid), Dual-Track Slot Economy & 2-Tier Evolution Loop, Eclipse Singularity (Tier-2 Apex Hybrid), Ember Brand, Executioner's Brand (Rare) (+14 more)

### Community 24 - "Audio & Screen Shake Settings"
Cohesion: 0.13
Nodes (20): get_sfx_volume(), set_sfx_volume(), apply_settings(), save_settings(), set_screen_shake_enabled(), set_sfx_volume(), signal settings_changed, signal run_ended (+12 more)

### Community 25 - "Trait Draft & Fusion Overlay"
Cohesion: 0.19
Nodes (21): get_used_passive_slots(), use_reroll(), DraftOverlay (draft_overlay.gd), _build_fusion_card(), _build_overflow_card(), _build_ui(), _close_current_draft(), _enqueue_draft() (+13 more)

### Community 26 - "Standard Enemy AI & Movement"
Cohesion: 0.12
Nodes (19): Cyclops Lantern-Eye, Shield-Slime Knight, get_effective_speed(), get_player(), is_hit_wall(), rotate_facing_toward(), set_attack_anim(), LanternEye (lantern_eye.gd) (+11 more)

### Community 27 - "Run Initialization & Rebalance Tests"
Cohesion: 0.26
Nodes (17): _init(), _init_empty_town(), are_rare_runes_unlocked(), has_blood_shield_perk(), _calc_xp_needed(), signal run_started, start_run(), get_hero() (+9 more)

### Community 28 - "Settings Modal & Volume Controls"
Cohesion: 0.18
Nodes (19): _open_settings(), _request_reset_save(), SettingsOverlay (settings_overlay.gd), _build_confirm_card(), _build_settings_card(), _build_ui(), _layout_for_viewport(), _make_slider_knob_tex() (+11 more)

### Community 29 - "Fusion Recipes & Unlock Queries"
Cohesion: 0.25
Nodes (16): are_apex_hybrids_unlocked(), get_available_apex_hybrids(), get_available_evolutions(), get_available_fusions(), has_evolution(), get_display_name(), get_fusions_involving(), get_tier1_evolutions() (+8 more)

### Community 30 - "Sanctuary Tile Grid & Placement"
Cohesion: 0.28
Nodes (16): play_shield_block(), can_build_at_tile(), can_merge_tiles(), find_matching_twin_tiles(), get_merge_costs(), get_salvage_refund_tile(), get_tile(), get_tile_unlock_depth() (+8 more)

### Community 31 - "Hero & Enemy Sprite Painters"
Cohesion: 0.13
Nodes (7): draw_anime_eye(), _draw_kip_frame(), _draw_royal_slime(), _draw_shadow_bat(), _draw_shield_slime(), _draw_vesper_frame(), _draw_volt_frame()

### Community 32 - "Meta Save & Currency Mutations"
Cohesion: 0.32
Nodes (14): add_blueprints(), add_grimoires(), add_relic_shards(), build_at_tile(), merge_tiles(), move_tile(), record_run_result(), reset_all_progress() (+6 more)

### Community 33 - "Run Summary & Loot Overlay"
Cohesion: 0.29
Nodes (14): _on_sanctuary_updated(), _ready(), RunSummaryOverlay (run_summary_overlay.gd), _add_loot_item(), _add_metric_tile(), _build_ui(), _populate_stats(), _ready() (+6 more)

### Community 34 - "Blacksmith Forge Upgrade UI"
Cohesion: 0.30
Nodes (12): buy_upgrade(), get_upgrade_cost(), get_upgrade_level(), ForgeOverlay (forge_overlay.gd), _build_ui(), _build_upgrade_row(), _ready(), _rebuild_list() (+4 more)

### Community 35 - "Title Screen & Save Reset"
Cohesion: 0.27
Nodes (11): has_any_progress(), _on_reset_save_confirmed(), TitleOverlay (title_overlay.gd), _build_ui(), _layout_for_viewport(), _ready(), refresh_meta_display(), show_title() (+3 more)

### Community 36 - "Sanctuary Progression & Zone Portal"
Cohesion: 0.24
Nodes (11): can_afford_any_action(), get_completed_t5_count(), get_empty_unlocked_plot_count(), get_empty_unlocked_tile_count(), get_unlocked_plot_count(), get_unlocked_tile_count(), is_zone_complete(), _on_portal_pressed() (+3 more)

### Community 37 - "Trait Weights & Draft Offers"
Cohesion: 0.29
Nodes (9): banish_trait(), get_partner(), TraitData (trait_data.gd), is_passive(), _build_trait_card(), _build_weighted_rune_order(), _generate_offers(), _get_rune_draft_weight() (+1 more)

### Community 38 - "Manifest Color Palette Tokens"
Cohesion: 0.20
Nodes (10): palette_hex, bone, cloak_slate, crimson_danger, cyan, ember, gold, iron_steel (+2 more)

### Community 39 - "Player Focus Ring & Aim Reticle"
Cohesion: 0.33
Nodes (8): Focus Ring, FocusRingDrawer (focus_ring_drawer.gd), _draw(), _draw_dashed_line(), _draw_diamond(), _draw_torin_shells(), _draw_vael_bolt_pip(), _tier_color()

### Community 40 - "Rune & Passive Slot Management"
Cohesion: 0.27
Nodes (10): add_or_upgrade_passive(), add_or_upgrade_rune(), add_or_upgrade_trait(), get_free_passive_slots(), get_free_rune_slots(), get_free_slots(), get_max_rune_slots(), get_used_rune_slots() (+2 more)

### Community 41 - "PNG Encoder & Contact Sheets"
Cohesion: 0.20
Nodes (5): encode_png(), main(), _png_chunk(), verify_png_file(), _write_contact_sheet()

### Community 42 - "Art Manifest Root Config"
Cohesion: 0.22
Nodes (8): characters, enemies, engine, project, viewport, logical_height, logical_width, orientation

### Community 43 - "Arena Manifest Geometry & Zones"
Cohesion: 0.25
Nodes (8): arena, chamfer_size_px, display_name, layout_presets, planned_future_zones, sector_id, tiles, wall_thickness_px

### Community 44 - "Rune Totem Enemy Behavior"
Cohesion: 0.36
Nodes (6): Sleepy Rune Totem, RuneTotem (rune_totem.gd), _fire_bullet_cross(), _on_spawn_ready(), _pick_next_waypoint(), _tick_ai()

### Community 45 - "Pure Sniper Precision Rules"
Cohesion: 0.29
Nodes (4): Mandatory Verification Workflow, Ricochet Zero GDD v2.0, Godot Verification Rule, WaveData (wave_data.gd)

### Community 46 - "Three-Layer Contrast Spec"
Cohesion: 0.29
Nodes (7): art_direction, outline_color, style, three_layer_contrast_rule, layer_1_ground, layer_2_heroes_and_friendly, layer_3_enemy_danger

### Community 47 - "Puffer-Shroom Enemy Behavior"
Cohesion: 0.33
Nodes (4): Spiky Puffer-Shroom, PufferShroom (puffer_shroom.gd), _configure_stats(), _on_before_death()

### Community 48 - "Manifest Outer Backdrop Rect"
Cohesion: 0.40
Nodes (5): outer_backdrop_rect, height, width, x, y

### Community 49 - "Manifest Playable Arena Rect"
Cohesion: 0.40
Nodes (5): playable_rect, height, width, x, y

### Community 50 - "Manifest HUD Safe Lanes"
Cohesion: 0.50
Nodes (4): safe_lanes, boss_bar_y, bottom_margin_y, top_hud_y

### Community 51 - "Manifest Ink & Outline Colors"
Cohesion: 0.50
Nodes (4): INK_DARK, OUTLINE, WHITE, ink

### Community 52 - "Boss Glints & Endless Abyss"
Cohesion: 0.50
Nodes (3): Descend Deeper Endless Abyss (F11+), Dread Ironlord (Floor 5 Mini-Boss), The Obsidian Warden (Floor 10 Boss)

### Community 53 - "Sanctuary Buildings & Merge Grid"
Cohesion: 0.50
Nodes (4): Bakery (bakery), Blacksmith (forge), Church (church), Town Sanctuary 20x20 Merge Grid

### Community 55 - "Godot AI MCP Bridge Docs"
Cohesion: 1.00
Nodes (3): Godot AI, Godot AI MCP WebSocket Bridge, Godot AI Requirements & Quick Start

## Knowledge Gaps
- **31 isolated node(s):** `WaveData (wave_data.gd)`, `Focus Ring`, `Brake & Fire`, `Bank-Shot Crits`, `Kip (The Reckless Guild Courier)` (+26 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 278 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `MetaManager (meta_manager.gd)` connect `Meta Sanctuary Power & Stats` to `VFX Manager & Combat Loop`, `Player Pinball & Brake-Fire`, `Arena Layout & Art Production`, `Base Enemy & Bank-Shot Crits`, `Sprite Library & Enemy Bullets`, `Run Economy & Slot Budgets`, `Sanctuary Town World & Scenery`, `Sanctuary Building & Merge UI`, `Wave Spawner & Floor Events`, `Audio & Screen Shake Settings`, `Run Initialization & Rebalance Tests`, `Settings Modal & Volume Controls`, `Fusion Recipes & Unlock Queries`, `Sanctuary Tile Grid & Placement`, `Meta Save & Currency Mutations`, `Run Summary & Loot Overlay`, `Blacksmith Forge Upgrade UI`, `Title Screen & Save Reset`, `Sanctuary Progression & Zone Portal`, `Trait Weights & Draft Offers`, `Rune & Passive Slot Management`, `Pure Sniper Precision Rules`, `Sanctuary Buildings & Merge Grid`?**
  _High betweenness centrality (0.165) - this node is a cross-community bridge._
- **What connects `WaveData (wave_data.gd)`, `Focus Ring`, `Brake & Fire` to the rest of the system?**
  _31 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `VFX Manager & Combat Loop` be split into smaller, more focused modules?**
  _Cohesion score 0.05986842105263158 - nodes in this community are weakly interconnected._
- **Why does `RunManager (run_manager.gd)` connect `Run Economy & Slot Budgets` to `VFX Manager & Combat Loop`, `Player Pinball & Brake-Fire`, `Arena Layout & Art Production`, `Base Enemy & Bank-Shot Crits`, `Procedural Synth Audio Manager`, `Meta Sanctuary Power & Stats`, `Wave Spawner & Floor Events`, `Crystal Warden Floor 10 Boss`, `Combat HUD & Floor Modifiers`, `Main Game Loop & Scene Flow`, `Royal Slime Floor 5 Miniboss`, `Dual-Track Evolutions & Apex Hybrids`, `Audio & Screen Shake Settings`, `Trait Draft & Fusion Overlay`, `Standard Enemy AI & Movement`, `Run Initialization & Rebalance Tests`, `Fusion Recipes & Unlock Queries`, `Meta Save & Currency Mutations`, `Run Summary & Loot Overlay`, `Trait Weights & Draft Offers`, `Player Focus Ring & Aim Reticle`, `Rune & Passive Slot Management`, `Pure Sniper Precision Rules`?**
  _High betweenness centrality (0.151) - this node is a cross-community bridge._
- **Should `Dark Fantasy Sprite Generator` be split into smaller, more focused modules?**
  _Cohesion score 0.05263157894736842 - nodes in this community are weakly interconnected._
- **Why does `_run_all()` connect `Audio & Screen Shake Settings` to `VFX Manager & Combat Loop`, `Arena Layout & Art Production`, `Procedural Synth Audio Manager`, `Sprite Library & Enemy Bullets`, `Meta Sanctuary Power & Stats`, `Run Economy & Slot Budgets`, `Sanctuary Town World & Scenery`, `Sanctuary Building & Merge UI`, `Wave Spawner & Floor Events`, `Game Data Registry & Resources`, `Combat HUD & Floor Modifiers`, `Main Game Loop & Scene Flow`, `Royal Slime Floor 5 Miniboss`, `Trait Draft & Fusion Overlay`, `Settings Modal & Volume Controls`, `Meta Save & Currency Mutations`, `Run Summary & Loot Overlay`, `Title Screen & Save Reset`, `Rune & Passive Slot Management`?**
  _High betweenness centrality (0.078) - this node is a cross-community bridge._
- **Should `Player Pinball & Brake-Fire` be split into smaller, more focused modules?**
  _Cohesion score 0.07211538461538461 - nodes in this community are weakly interconnected._