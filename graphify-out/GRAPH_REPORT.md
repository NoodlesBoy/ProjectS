# Graph Report - chronicles_of_s  (2026-12-10)

## Corpus Check
- Corpus is ~28,529 words - fits in a single context window. You may not need a graph.

## Summary
- 636 nodes · 1697 edges · 37 communities (22 shown, 15 thin omitted)
- Extraction: 95% EXTRACTED · 5% INFERRED · 0% AMBIGUOUS · INFERRED: 77 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Sam Player Controller
- Boss Neo & S2 Exit Hall
- Boss HTC M7 & Asset Manifest
- 17-Generation Campaign Canon
- Custom Resources & Stat Pipeline
- Weapons, Shadows & VFX
- Boss Dragon Bridge & S5
- Audio, Save & E2E Architecture
- Combat HUD & UI Verification
- Pooled Enemy System
- Campaign Settings & Menu Tests
- Scene Routing & Difficulty Config
- Campaign Progress State
- XP Gem Pickup Pool
- In-Run Modals & Localization
- Stage Select & Pixel Typography
- Enemy Projectile Pool
- Mission Controller Framework
- Generic Object Pool
- Lighting & Hit-Stop VFX
- Spatial Hash Grid
- Localization & Galmuri11 Font
- Hit Spark VFX Pool
- Actor Visuals & Shadow Setup
- Menu Initialization & BGM
- Item Acquire Showcase
- Samsung Trivia Quiz System
- 500-Enemy Stress Benchmarks
- Elite Reward Chest
- Health Pickup Entity
- Boss Warning Overlay
- Mobile Touch Joystick
- Test Input Simulator
- UI Inspector Test Helper

## God Nodes (most connected - your core abstractions)
1. `campaign_progress` - 79 edges
2. `RunState` - 78 edges
3. `CampaignCatalog` - 69 edges
4. `MissionControllerBase` - 65 edges
5. `EnemyBase` - 64 edges
6. `SamPlayer` - 59 edges
7. `scene_router` - 48 edges
8. `mission_select` - 45 edges
9. `S1RdCenterMission` - 43 edges
10. `main_menu` - 35 edges

## Surprising Connections (you probably didn't know these)
- `Gươm S-Beam (weapon_s_beam)` --conceptually_related_to--> `SBeamWeapon`  [AMBIGUOUS]
  docs/CAMPAIGN_17.md → combat/weapons/s_beam_weapon.gd
- `Characters, Bosses (Neo/HTC M7/Dragon Bridge), Enemies & Relic Sprites (65 PNGs)` --conceptually_related_to--> `DragonBridgeBoss`  [INFERRED]
  assets/ASSET_MANIFEST.md → actors/bosses/dragon_bridge_boss.gd
- `Characters, Bosses (Neo/HTC M7/Dragon Bridge), Enemies & Relic Sprites (65 PNGs)` --conceptually_related_to--> `DragonFireWave`  [INFERRED]
  assets/ASSET_MANIFEST.md → actors/bosses/dragon_fire_wave.gd
- `Characters, Bosses (Neo/HTC M7/Dragon Bridge), Enemies & Relic Sprites (65 PNGs)` --conceptually_related_to--> `NeoBoss`  [INFERRED]
  assets/ASSET_MANIFEST.md → actors/bosses/neo_boss.gd
- `Neo (Ha Noi R&D Exit Hall Guardian Boss)` --conceptually_related_to--> `NeoBoss`  [INFERRED]
  docs/GDD.md → actors/bosses/neo_boss.gd

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Core Autoload Runtime & Persistence Architecture** — docs_architecture_autoload_contracts, systems_save_save_manager, systems_campaign_campaign_progress, systems_campaign_scene_router, systems_audio_audio_manager, systems_run_run_state [EXTRACTED 1.00]
- **Boss Neo Zero-HP Pacification & Exit Hall Unlock Flow** — docs_campaign_17_neo_pacification_invariants, actors_bosses_neo_boss, missions_s2_rd_center, docs_campaign_17_dialogue_neo_post_battle, world_exit_hall_gate, systems_campaign_campaign_progress_complete_mission [EXTRACTED 1.00]
- **500-Enemy ObjectPool & SpatialGrid Performance Pipeline** — docs_architecture_pooling_spatial_grid, systems_run_object_pool, systems_run_spatial_grid, actors_enemies_enemy_base, world_xp_gem, combat_projectiles_enemy_projectile, combat_effects_damage_number, combat_effects_hit_spark [EXTRACTED 1.00]
- **Static Custom Resource Catalog & Data-Driven Balance Pipeline** — docs_resource_guide_golden_rules, systems_campaign_campaign_catalog, systems_save_save_manager, data_resources_generation_data, data_resources_mission_data, data_resources_wave_data, data_resources_enemy_data, data_resources_weapon_data, data_resources_run_upgrade_data, data_resources_permanent_upgrade_data, data_resources_dialogue_data [EXTRACTED 1.00]
- **Automated Verification, 500-Enemy Benchmark & Windows Release Gate** — docs_handover_e2e_test_pipeline, docs_handover_perf_benchmark, docs_handover_windows_export, docs_handover_save_isolation, tests_run_e2e, tests_run_parse_check, systems_debug_bench_runner, systems_save_save_manager, systems_run_object_pool, systems_run_spatial_grid [EXTRACTED 1.00]
- **Pixel-Arcade Visual, Tile Shader & VFX Asset Pipeline (S1-S5)** — assets_asset_manifest_pixel_arcade_direction, assets_asset_manifest_galmuri11_font, assets_asset_manifest_stage_tiles, assets_asset_manifest_vfx_sheets, shaders_world_color_amoled, shaders_beach_waves, shaders_han_river_flow, combat_weapons_pixelfx_vfx_library, ui_theme_ui_typography [INFERRED 0.95]

## Communities (37 total, 15 thin omitted)

### Community 0 - "Sam Player Controller"
Cohesion: 0.07
Nodes (38): SamPlayer, SBeamWeapon, DialogueData, EnemyData, GenerationData, MissionData, PermanentUpgradeData, RunUpgradeData (+30 more)

### Community 1 - "Boss Neo & S2 Exit Hall"
Cohesion: 0.05
Nodes (20): NeoBoss, NeoBoss.enter_friendly_idle(), NeoSlashWave, damage_number, HtcM7Shockwave, Technical Architecture & System Contracts (ARCHITECTURE.md), Phase 2 Gameplay Loop (Màn 02 — S2, Boss Neo & Exit Hall), Slim Design Movement Speed Milestone (S2) (+12 more)

### Community 2 - "Boss HTC M7 & Asset Manifest"
Cohesion: 0.06
Nodes (21): HtcM7Boss, Procedural 16-bit PCM Audio Assets (8 WAV Tracks), Characters, Bosses (Neo/HTC M7/Dragon Bridge), Enemies & Relic Sprites (65 PNGs), Asset Manifest — Full Pixel-Arcade Overhaul (ASSET_MANIFEST.md), Stage Tilesets S1-S5 & Water Shader Pairings (16 PNGs), Phase 1 Gameplay Loop (Màn 01 — S1 Monochrome to Color), Super AMOLED World-Color Reveal Milestone (S1), Phase 1-2 Art/Audio Provenance & FallbackVisual Safeguards (+13 more)

### Community 3 - "17-Generation Campaign Canon"
Cohesion: 0.07
Nodes (43): Canon R2 Post-Battle Dialogue (dlg_neo_post_battle.tres), 17-Generation Campaign Table & Story Rules (CAMPAIGN_17.md), 01. Galaxy S1 — Super AMOLED (perm_s1_super_amoled), 10. Galaxy S10 — Wireless PowerShare (perm_s10_powershare), 02. Galaxy S2 — Thiết kế mỏng / Slim Design (perm_s2_slim_design), 11. Galaxy S20 — 120Hz Display (perm_s20_120hz), 12. Galaxy S21 — S-Pen Gun Unlock (perm_s21_s_pen), 13. Galaxy S22 — Thay giáp & Combo bắn (perm_s22_armor_combo) (+35 more)

### Community 4 - "Custom Resources & Stat Pipeline"
Cohesion: 0.07
Nodes (27): CrowbarWeapon._ready(), SBeamWeapon._ready(), Provisional Content & Open Project-Owner Decisions, DialogueData Resource Schema & R2 Canon Guard, Custom Resource Editing Guide (RESOURCE_GUIDE.md), EnemyData Resource Schema, GenerationData Resource Schema (17 Galaxy S Generations), MissionData Resource Schema (+19 more)

### Community 5 - "Weapons, Shadows & VFX"
Cohesion: 0.07
Nodes (17): SamPlayer.setup(), Pixel-Arcade Icons, Difficulty Medals & Ultimate Weapon Icons (51 PNGs), Weapon VFX Atlas & PixelFX Sprite Sheets (13 PNGs), ContactShadow, CrowbarWeapon, NeonVfxLayer, NeonVfxLayer.get_active_vfx_style(), PixelFxLibrary (+9 more)

### Community 6 - "Boss Dragon Bridge & S5"
Cohesion: 0.07
Nodes (13): DragonBridgeBoss, DragonFireWave, MissionControllerBase.clear_all_combat_hazards(), S5DragonBridgeMission, BridgeDeckOverlay, BridgeRainOverlay, BridgeTrafficTelegraph, DragonArchOverlay (+5 more)

### Community 7 - "Audio, Save & E2E Architecture"
Cohesion: 0.09
Nodes (15): Autoload Singleton Architecture Contracts, Automated E2E Test Suite (run_e2e.ps1 & GUT 9.7.1), Save File & Settings Isolation (user:// JSON), Automated E2E Test Suite (228 Tests, Tiers 1–5), audio_manager, campaign_progress.load_from_disk(), campaign_progress.save_to_disk(), save_manager (+7 more)

### Community 8 - "Combat HUD & UI Verification"
Cohesion: 0.14
Nodes (13): UI Menus, Combat HUD & Dialogue Overlay System, Technical & Operations Handover (HANDOVER.md), Windows Desktop Release Export (ChroniclesOfS.exe), audio_manager.play_ui(), test_t1_project_catalog, test_t1_ui_audio_assets, test_t2_catalog_save_stats, test_t2_portrait_hud_spawn (+5 more)

### Community 10 - "Campaign Settings & Menu Tests"
Cohesion: 0.17
Nodes (18): audio_manager.apply_volume_settings(), CampaignCatalog.get_generations(), CampaignCatalog.get_permanent_upgrade(), campaign_progress.get_permanent_stat_modifiers(), campaign_progress.is_color_world_unlocked(), campaign_progress.unlock_all_missions(), campaign_progress.update_settings(), scene_router.go_to_main_menu() (+10 more)

### Community 11 - "Scene Routing & Difficulty Config"
Cohesion: 0.16
Nodes (12): Portrait Pixel-Arcade UI Textures (12 PNGs), campaign_progress.is_sfx_muted(), campaign_progress.new_campaign(), campaign_progress.toggle_sfx_muted(), scene_router, scene_router.get_difficulty_config(), scene_router.go_to_mission_select(), scene_router.go_to_sam_profile() (+4 more)

### Community 12 - "Campaign Progress State"
Cohesion: 0.14
Nodes (3): CampaignCatalog.clear_cache(), campaign_progress, campaign_progress.is_mission_unlocked()

### Community 14 - "In-Run Modals & Localization"
Cohesion: 0.19
Nodes (12): RunUpgradeData.get_rarity_color(), audio_manager.play_sfx(), CampaignCatalog.get_generation(), localization_manager.t(), ChestOpenModal, ChestOpenModal.open_chest(), game_hud.update_objective(), level_up_modal.answer_quiz() (+4 more)

### Community 15 - "Stage Select & Pixel Typography"
Cohesion: 0.19
Nodes (12): campaign_progress.has_permanent_upgrade(), campaign_progress.is_difficulty_cleared(), campaign_progress.is_mission_completed(), scene_router.set_selected_difficulty(), test_t1_pixel_arcade_overhaul, game_hud._ready(), mission_select, mission_select.select_difficulty() (+4 more)

### Community 16 - "Enemy Projectile Pool"
Cohesion: 0.17
Nodes (3): EnemyProjectile, bench_165fps, test_t2_combat_move_xp

### Community 17 - "Mission Controller Framework"
Cohesion: 0.17
Nodes (4): MissionControllerBase, MissionControllerBase.play_dialogue(), CampaignCatalog.get_dialogue(), CampaignCatalog.get_waves_for_mission()

### Community 19 - "Lighting & Hit-Stop VFX"
Cohesion: 0.18
Nodes (8): EnemyProjectile._ready(), MissionControllerBase._ready(), CampaignCatalog.get_mission(), NeoTitanLighting, NeoTitanLighting.attach_additive_glow(), NeoTitanLighting.get_radial_light_texture(), NeoTitanLighting.reset_hit_stop(), NeoTitanLighting.trigger_hit_stop()

### Community 21 - "Localization & Galmuri11 Font"
Cohesion: 0.22
Nodes (6): Galmuri11 Primary Pixel Font & Inter Fallback Typography, Godot 4.7.2 gl_compatibility Runtime & Clean Import, localization_manager, localization_manager.get_flag_texture(), localization_manager.get_language(), localization_manager.set_language()

### Community 23 - "Actor Visuals & Shadow Setup"
Cohesion: 0.25
Nodes (8): DragonBridgeBoss._ready(), HtcM7Boss._ready(), NeoBoss._ready(), EnemyBase.setup(), SamPlayer._ready(), ContactShadow.attach(), NeoTitanLighting.attach_point_light(), ExitHallGate._ready()

### Community 24 - "Menu Initialization & BGM"
Cohesion: 0.36
Nodes (8): audio_manager.play_bgm(), campaign_progress.apply_font_scale_to_tree(), scene_router.get_selected_difficulty(), localization_manager.apply_to_tree(), main_menu._ready(), mission_select._ready(), sam_profile._ready(), settings_menu._ready()

### Community 26 - "Samsung Trivia Quiz System"
Cohesion: 0.40
Nodes (5): QuizQuestionData, SamsungQuizCatalog, SamsungQuizCatalog.pick_question(), test_base, test_t2_samsung_quiz

### Community 27 - "500-Enemy Stress Benchmarks"
Cohesion: 0.33
Nodes (4): Native Performance Benchmark (500-Enemy Stress), Windowed Performance Benchmark Runner (1280x720), CampaignCatalog.get_enemy(), bench_runner

## Ambiguous Edges - Review These
- `SBeamWeapon` → `Gươm S-Beam (weapon_s_beam)`  [AMBIGUOUS]
  docs/CAMPAIGN_17.md · relation: conceptually_related_to

## Knowledge Gaps
- **5 isolated node(s):** `input_sim`, `ui_inspector`, `Windows Desktop Release Export`, `05. Galaxy S5 — Kháng nước IP67 (perm_s5_ip67)`, `08. Galaxy S8 — Màn hình vô cực / Infinity Display (perm_s8_infinity_display)`
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 307 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `MissionControllerBase` connect `Mission Controller Framework` to `Sam Player Controller`, `Boss Neo & S2 Exit Hall`, `Boss HTC M7 & Asset Manifest`, `Custom Resources & Stat Pipeline`, `Boss Dragon Bridge & S5`, `Combat HUD & UI Verification`, `Pooled Enemy System`, `Campaign Settings & Menu Tests`, `XP Gem Pickup Pool`, `In-Run Modals & Localization`, `Enemy Projectile Pool`, `Generic Object Pool`, `Lighting & Hit-Stop VFX`, `Spatial Hash Grid`, `Hit Spark VFX Pool`, `Actor Visuals & Shadow Setup`, `Item Acquire Showcase`, `Samsung Trivia Quiz System`, `500-Enemy Stress Benchmarks`, `Elite Reward Chest`, `Health Pickup Entity`, `Boss Warning Overlay`, `Mobile Touch Joystick`?**
  _High betweenness centrality (0.161) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `EnemyBase` (e.g. with `Characters, Bosses (Neo/HTC M7/Dragon Bridge), Enemies & Relic Sprites (65 PNGs)` and `4 Ha Noi R&D Center Prototype Enemy Archetypes`) actually correct?**
  _`EnemyBase` has 2 INFERRED edges - model-reasoned connections that need verification._
- **What connects `input_sim`, `ui_inspector`, `Windows Desktop Release Export` to the rest of the system?**
  _5 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Sam Player Controller` be split into smaller, more focused modules?**
  _Cohesion score 0.06846635367762129 - nodes in this community are weakly interconnected._
- **Why does `RunState` connect `Custom Resources & Stat Pipeline` to `Sam Player Controller`, `Boss Neo & S2 Exit Hall`, `Boss HTC M7 & Asset Manifest`, `17-Generation Campaign Canon`, `Weapons, Shadows & VFX`, `Boss Dragon Bridge & S5`, `Audio, Save & E2E Architecture`, `Combat HUD & UI Verification`, `Campaign Settings & Menu Tests`, `Scene Routing & Difficulty Config`, `Enemy Projectile Pool`, `Mission Controller Framework`, `Lighting & Hit-Stop VFX`, `Samsung Trivia Quiz System`, `Health Pickup Entity`?**
  _High betweenness centrality (0.109) - this node is a cross-community bridge._
- **Should `Boss Neo & S2 Exit Hall` be split into smaller, more focused modules?**
  _Cohesion score 0.05084745762711865 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `SBeamWeapon` and `Gươm S-Beam (weapon_s_beam)`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._