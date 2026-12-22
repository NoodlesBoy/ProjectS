# Chronicles of S — Asset Manifest (Full Hi-Bit 2D Arcade HD Overhaul: S1–S27)

All assets verified on disk under `d:\Vampire\chronicles_of_s\assets\`, imported via Godot `4.7.2.stable` (`--import --quit`, `mipmaps/generate=true` on all HD textures `>= 64px`, `LINEAR_WITH_MIPMAPS` filtering), and referenced directly by non-test project files.

## Art Direction & Provenance Summary

- **Visual Style**: 100% Unified **Hi-Bit 2D Arcade Cel-Shaded** art direction inspired by *River City Girls* / *Scott Pilgrim* HD remaster / *WayForward* — crisp bold `#14192E` dark-indigo ink outlines, rich full-24-bit cel-shaded color ramps, 3/4 upright beat-'em-up character/enemy/prop perspective, 4× HD seamless stage tiles (`256×256` per 64px world cell; `512×512` 2×2 atlases), 3×–5× HD characters/props/vehicles/pickups/relics, `128×128` HD skill/weapon/medal icons, crisp `1080×1920` menu backgrounds, smooth 2-layer comic contact shadows, smooth anti-aliased ocean/river water shaders, and pre-Super AMOLED monochrome luminance separation via `shaders/world_color_amoled.gdshader`.
- **Generation Routes Used**: Built-in `image-generator` (`gemini-nano-banana-3`) and local `Codex (local CLI)` (`local:codex-cli` via `generate2dmedia/scripts/route_media.py`) style-locked to `ref_sam_lv1_master`, `ref_enemies_rd_4x2`, `ref_rd_floor_2x2`, and the official Sam LV1–LV3, F, and Neo character design sheets.
- **Typography (`assets/fonts/`)**:
  - `fonts/ChakraPetch-Bold.ttf` (78,384 B, SIL OFL 1.1) & `fonts/ChakraPetch-SemiBold.ttf` (78,604 B, SIL OFL 1.1): Primary futuristic geometric display & UI font across Main Menu, Stage Select, HUD, and modals (EN/VI).
  - `fonts/Galmuri11.ttf` (5,376,428 B, SIL OFL 1.1): Fallback & pixel Korean font for full 11,172 Korean Hangul syllable coverage (`U+AC00–U+D7A3`) and EN/VI/KO glyph coverage.
  - `fonts/PressStart2P-Regular.ttf`, `fonts/VT323-Regular.ttf`: Pixel arcade fonts powering `font_arcade.tres`, `font_pixel_vn.tres`, and the pixel white-to-gold gradient `LevelUpBanner` FX (`Level UP!` / `Lên Level!`).
- **Audio Assets (`assets/audio/*.wav`)**: 10 procedural 16-bit PCM mono `.wav` BGM tracks (`bgm_menu.wav`, `bgm_combat_rd.wav`, `bgm_boss_neo.wav`, `bgm_combat_danang.wav`, `bgm_boss_danang.wav`, `bgm_combat_mekong.wav`, `bgm_combat_market.wav`, `bgm_combat_night_city.wav`, `bgm_combat_ip_lair.wav`, `bgm_boss_finale.wav`) + 3 Neo boss SFX (`neo_dash.wav`, `neo_pacify.wav`, `neo_telegraph.wav`).
- **VFX Sheets (`assets/vfx/`)**: `vfx/weapon_vfx_atlas.png` (`256×640`) + 12 `vfx/pixelfx/pfx_*.png` sheets (`PixelFxLibrary.SPECS`).

---

## 1. UI Textures (`assets/ui/` — 26 PNGs, HD)

| File Path | Resolution | Description |
|---|---|---|
| `ui/title_logo_mmx.png` | 960×411 | Mega Man X–inspired metallic chrome & blazing crimson-gold `CHRONICLES OF S` emblem with winged tech blades (`LINEAR_WITH_MIPMAPS`) |
| `ui/main_menu_bg.png` | 1080×1920 | Full-HD cyberpunk metropolis portrait backdrop (`LINEAR_WITH_MIPMAPS`) |
| `ui/stage_select_bg.png` | 1080×1920 | Dimmed full-HD cyberpunk metropolis backdrop for Stage Select |
| `ui/stage_preview_s1.png` | 744×312 | Live HD Stage 01 (`s1` Ha Noi R&D Center) preview thumbnail |
| `ui/stage_preview_s2.png` | 744×312 | Live HD Stage 02 (`s2` R&D Exit Hall / Boss Neo) preview thumbnail |
| `ui/stage_preview_s3.png` | 744×312 | Live HD Stage 03 (`s3` My Khe Beach, Da Nang) preview thumbnail |
| `ui/stage_preview_s4.png` | 744×312 | Live HD Stage 04 (`s4` Son Tra Peninsula Coast) preview thumbnail |
| `ui/stage_preview_s5.png` | 744×312 | Live HD Stage 05 (`s5` Dragon Bridge / Han River) preview thumbnail |
| `ui/stage_preview_s6.png` | 744×312 | Live HD Stage 06 (`s6` Mekong Floating Market) preview thumbnail |
| `ui/stage_preview_s7.png` | 744×312 | Live HD Stage 07 (`s7` Trà Sư Melaleuca Forest) preview thumbnail |
| `ui/stage_preview_s8.png` | 744×312 | Live HD Stage 08 (`s8` Thạch Động Cave) preview thumbnail |
| `ui/stage_preview_s9.png` | 744×312 | Live HD Stage 09 (`s9` Scrapyard) preview thumbnail |
| `ui/stage_preview_s10.png` | 744×312 | Live HD Stage 10 (`s10` Component Market) preview thumbnail |
| `ui/stage_preview_s20.png` | 744×312 | Live HD Stage 11 (`s20` Abandoned Lab) preview thumbnail |
| `ui/stage_preview_s21.png` | 744×312 | Live HD Stage 12 (`s21` Bitexco Tunnel) preview thumbnail |
| `ui/stage_preview_s22.png` | 744×312 | Live HD Stage 13 (`s22` City Rooftops) preview thumbnail |
| `ui/stage_preview_s23.png` | 744×312 | Live HD Stage 14 (`s23` Bến Thành Night Market) preview thumbnail |
| `ui/stage_preview_s24.png` | 744×312 | Live HD Stage 15 (`s24` IP Lair Approach) preview thumbnail |
| `ui/stage_preview_s25.png` | 744×312 | Live HD Stage 16 (`s25` Old R&D Return) preview thumbnail |
| `ui/stage_preview_s26.png` | 744×312 | Live HD Stage 17 (`s26` IP Lair) preview thumbnail |
| `ui/stage_preview_s27.png` | 744×312 | Live HD Stage 18 (`s27` LIVEEVENT UNPACKED) preview thumbnail |
| `ui/quiz_cyberpunk_frame.png` | 96×96 | 4× supersampled razor-sharp chamfered cyan/indigo 9-patch UI frame (`16px` margins) |
| `ui/icon_lock_pixel.png` | 128×128 | HD cel-shaded golden sci-fi padlock emblem |
| `ui/icon_skull_pixel.png` | 128×128 | HD cel-shaded crimson cyber boss skull emblem |
| `ui/checkbox_checked.png`, `checkbox_unchecked.png` | 18×18 | 4× supersampled smooth cel-shaded `CheckBox` icons |

---

## 2. Icons (`assets/icons/` — 56 PNGs, Full HD `96×96`–`256×256`)

| File Path | Resolution | Description |
|---|---|---|
| `icons/app_icon.png` | 256×256 | HD cel-shaded hexagonal Chronicles of S crest |
| `icons/badge_medal_bronze/silver/gold.png` | 128×128 | HD cel-shaded Easy / Normal / Hard achievement medals |
| `icons/badge_trophy_diamond.png` | 128×128 | HD cel-shaded Nightmare diamond championship trophy |
| `icons/hud_gold.png`, `hud_kill.png` | 96×96 | HD cel-shaded arcade coin & robot-skull kill counter HUD icons |
| `icons/weapon_crowbar.png`, `weapon_s_beam.png`, `weapon_s_pen.png`, `weapon_galaxy_ai_drone.png` | 128×128 | HD cel-shaded primary story weapon slot icons (`Crowbar`, `S-Beam`, `S-Pen`, `Galaxy AI Drone`) |
| `icons/ult_*.png` (10 files) | 128×128 | HD cel-shaded evolved ultimate weapon icons |
| `icons/upg_*.png` (35 files) | 128×128 | HD cel-shaded combat & tech passive upgrade icons |

---

## 3. Sprites, Characters, Bosses, Pickups, Relics & Props (`assets/sprites/` — 191 PNGs, Full HD)

### 3.1 Sam Evolution, Held Weapons & Official Allies / NPCs

| File Path | Resolution | Grid / Notes | Description |
|---|---|---|---|
| `sprites/sam_sheet.png` | 3840×1440 | 8×3 (`480×480`, 5× HD) | Preserved canonical Sam LV1 + Crowbar sheet (Idle, Sprint, Overhead Slam) |
| `sprites/sam_lv1_unarmed_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV1 unarmed clean-grip sheet (used with `weapon_held_*` overlays) |
| `sprites/sam_lv2_s6_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV2 S6 gradual armor (LV1 body + LV2 white/navy/amber-gold shoulder pauldrons & chest trim) |
| `sprites/sam_lv2_s7_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV2 S7–S8 gradual armor (+ LV2 heavy knee/shin greaves & gold-accented boots) |
| `sprites/sam_lv2_s9_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV2 S9 gradual armor (+ LV2 flared white/gold hip & thigh plates) |
| `sprites/sam_lv2_full_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV2 S10–S21 complete armor (+ LV2 layered forearm gauntlets with cyan hex nodes) |
| `sprites/sam_lv3_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Sam LV3 S22–S27 complete royal-navy & gold samurai-cyberpunk armor (crimson braided obi + tassels, *sode* pauldrons, *kusazuri* tassets, diagonal back-hip cyan katana scabbard, NO helmet) |
| `sprites/weapon_held_crowbar_sheet.png`, `weapon_held_s_beam_sheet.png`, `weapon_held_s_pen_sheet.png` | 3840×1440 | 8×3 (`480×480`) | Frame-synced held-weapon overlay sheets aligned to Sam's fist grip across Idle, Run, and Attack Swing |
| `sprites/sam_master.png`, `sam_portrait.png`, `sam_lv2_portrait.png`, `sam_lv3_portrait.png` | 512×512 | 1×1 | Sam LV1 master/portrait (untouched) + LV2 & LV3 bust portraits |
| `sprites/f_sheet.png`, `f_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | Official F cyber-fairy sprite sheet & portrait (pink bob + hairclip, translucent pink butterfly mecha-wings + thrusters, flared white bell sleeves) |
| `sprites/f_upgraded_sheet.png`, `f_upgraded_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S23+ Upgraded F luminous pink-gold wings & gold armor trim sheet & portrait |
| `sprites/neo_sheet.png`, `neo_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | Official Neo cyber-ninja sprite sheet & portrait (silver-lavender hair, cyan eyes, crimson scarf, back S-Pen hilt, white/gold/cyan cyber armor, clawed boots) |
| `sprites/neo_red_eye_sheet.png`, `neo_red_eye_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S25 corrupted red-eyed Neo berserk sheet & portrait |
| `sprites/kcc_npc.png`, `kcc_portrait.png` | 480×480 / 512×512 | 1×1 | Kiên Cún Con cohesive Hi-Bit 2D Arcade world sprite & bust portrait |
| `sprites/old_man_boat_sheet.png`, `old_man_portrait.png` | 1024×256 / 512×512 | 4×1 (`256×256`) | S6 Mekong River elder boatman (`Ông Lái Đò`) paddle animation sheet & bust portrait |
| `sprites/galaxy_ai_drone_sheet.png`, `galaxy_ai_portrait.png` | 1024×256 / 512×512 | 4×1 (`256×256`) | S24+ Galaxy AI holographic companion drone sheet & avatar portrait |

### 3.2 Bosses (`S1–S27`)

| File Path | Resolution | Grid | Description |
|---|---|---|---|
| `sprites/htc_m7_sheet.png` | 768×384 | 4×2 (`192×192`) | S1 Boss HTC M7 |
| `sprites/dragon_bridge_boss_sheet.png` | 768×384 | 4×2 (`192×192`) | S5 Boss Dragon Bridge golden mecha-wyrm |
| `sprites/boss_iphone_8_sheet.png`, `boss_iphone_8_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S8 Boss `iPhone 8` |
| `sprites/boss_iphone_se_2020_sheet.png`, `boss_iphone_se_2020_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S20 Boss `iPhone SE 2020` |
| `sprites/boss_xiaomi_13_ultra_sheet.png`, `boss_xiaomi_13_ultra_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S22 Mini-Boss `Xiaomi 13 Ultra` |
| `sprites/boss_iphone_15_sheet.png`, `boss_iphone_15_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S23 Boss `iPhone 15` |
| `sprites/boss_city_warden_a_sheet.png`, `boss_city_warden_a_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S24 Mini-Boss `City Warden A` |
| `sprites/boss_city_warden_b_sheet.png`, `boss_city_warden_b_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S24 Mini-Boss `City Warden B` |
| `sprites/boss_kcd_enraged_sheet.png`, `boss_kcd_enraged_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S25 Boss `Enraged KCD` |
| `sprites/boss_iphone_18_pro_max_sheet.png`, `boss_iphone_18_pro_max_portrait.png` | 768×576 / 512×512 | 4×3 (`192×192`) | S27 Final Boss `iPhone Duo / iPhone 18 Pro Max` |

### 3.3 Regular Enemies (`43` total `1024×256` `4×1` sheets)

- **S1–S5 (`8` sheets):** `enemy_chaser.png`, `enemy_runner.png`, `enemy_heavy.png`, `enemy_turret.png`, `enemy_danang_crab.png`, `enemy_danang_golem.png`, `enemy_danang_lantern.png`, `enemy_danang_skimmer.png`.
- **S6 Mekong (`3` sheets):** `enemy_mekong_skimmer.png`, `enemy_river_snapper.png`, `enemy_market_drone.png`.
- **S7 Trà Sư (`3` sheets):** `enemy_tra_su_snake.png`, `enemy_tra_su_mosquito.png`, `enemy_tra_su_bee.png`.
- **S8 Thạch Động (`3` sheets):** `enemy_cave_bat.png`, `enemy_cavern_stalker.png`, `enemy_stalagmite_turret.png`.
- **S9 Scrapyard (`3` sheets):** `enemy_headless_scrapper.png`, `enemy_scrap_hound.png`, `enemy_arc_welder.png`.
- **S10 Component Market (`3` sheets):** `enemy_rogue_merchant.png`, `enemy_market_enforcer.png`, `enemy_coil_turret.png`.
- **S20 Abandoned Lab (`3` sheets):** `enemy_lab_phantom.png`, `enemy_cryo_husk.png`, `enemy_tesla_sentry.png`.
- **S21 Bitexco Tunnel (`3` sheets):** `enemy_tunnel_ambusher.png`, `enemy_shadow_drone.png`, `enemy_riot_mech.png`.
- **S22 City Rooftops (`3` sheets):** `enemy_rooftop_glider.png`, `enemy_cyber_ninja.png`, `enemy_sniper_drone.png`.
- **S23 Bến Thành Night (`3` sheets):** `enemy_night_stalker.png`, `enemy_neon_phantom.png`, `enemy_signal_turret.png`.
- **S24 IP Approach (`3` sheets):** `enemy_ip_sentinel.png`, `enemy_firewall_hound.png`, `enemy_orbital_turret.png`.
- **S25 Old R&D Return (`3` sheets):** `enemy_corrupted_guard.png`, `enemy_titan_drone.png`, `enemy_pulse_turret.png`.
- **S26 IP Lair (`2` new + `enemy_ip_sentinel.png`):** `enemy_titanium_golem.png`, `enemy_prism_turret.png`.

### 3.4 Pickups, Relics, Portals, Projectiles & Stage Props

- **Slash Waves & Projectiles:** `crowbar_slash.png` (`256×256`), `s_beam_slash.png` (`256×256`), `s_pen_slash.png` (`256×256`), `neo_slash_wave.png` (`256×256`), `dragon_fire_wave.png` (`256×256`), `enemy_bullet.png` (`96×96`), `xp_gem_small.png` (`96×96`), `xp_gem_large.png` (`128×128`).
- **Galaxy S Pieces (`192×192`–`256×256`):** `item_galaxy_s1.png` .. `item_galaxy_s10.png`, `item_galaxy_s20.png` .. `item_galaxy_s27.png` (18 pieces).
- **Stage Items & Evolution Relics (`192×192`–`256×256`):** `item_crowbar_pickup.png`, `item_s1_antenna.png`, `item_greaves_s2.png`, `item_s_beam_sword.png`, `item_s4_helmet.png`, `item_s5_armor.png`, `item_vr_glasses.png`, `item_s7_boots.png`, `item_s8_visor.png`, `item_s9_hip_blades.png`, `item_s10_gauntlets.png`, `item_s20_chip.png`, `item_s_pen_relic.png`, `item_s22_lv3_armor.png`, `item_s23_night_lens.png`, `item_s24_ai_drone.png`, `item_s25_titanium_shield.png`, `item_s26_privacy_cloak.png`, `item_s27_unpacked_core.png`.
- **Portals, Chests, Memory Chips & Awakening Triptych:** `exit_gate.png` (`512×256`), `elite_chest.png` (`192×192`), `s1_return_portal.png` (`256×256`), `orion_gate.png` (`320×320`), `neo_memory_chip.png` (`192×192`), `s1_awakening_1..3.png` (`540×960`).
- **S1–S5 Props & Vehicles (`24` files):** `rd_*_prop.png` (`7` files), `dn_*` (`17` files).
- **S6–S27 Biome Props & Landmarks (`24` files, 3× HD `192px–512px`):**
  - Mekong (S6): `prop_mekong_fruit_crate.png` (`192×192`), `prop_mekong_market_boat.png` (`384×256`), `prop_mekong_wooden_hull.png` (`512×256`)
  - Trà Sư (S7): `prop_tra_su_tree.png` (`324×420`), `prop_tra_su_giant_tree.png` (`512×512`), `prop_tra_su_lilypad.png` (`192×192`)
  - Thạch Động (S8): `prop_cave_stalagmite.png` (`216×324`), `prop_cave_crystal.png` (`192×256`)
  - Scrapyard (S9): `prop_scrap_pile.png` (`256×216`), `prop_crushed_car.png` (`360×216`)
  - Component Market (S10): `prop_market_stall.png` (`324×288`), `prop_parts_crate.png` (`192×192`)
  - Abandoned Lab / Old R&D (S20/S25): `prop_broken_cryo_pod.png` (`216×324`), `prop_locked_vault_chest.png` (`256×256`)
  - City / Tunnel / Rooftops / Bến Thành (S21–S23): `prop_tunnel_barrier.png` (`256×192`), `prop_rooftop_ac_unit.png` (`256×216`), `prop_rooftop_helipad_beacon.png` (`256×256`), `prop_bitexco_helipad.png` (`256×420`), `prop_ben_thanh_clocktower.png` (`384×512`), `prop_ben_thanh_stall.png` (`288×256`), `prop_signal_tower.png` (`256×448`)
  - IP Lair & Unpacked (S24–S27): `prop_ip_monolith.png` (`216×360`), `prop_orion_altar.png` (`320×320`), `prop_unpacked_pillar.png` (`216×384`)

---

## 4. Stage Tiles (`assets/tiles/` — 37 PNGs, Full HD Seamless with Mipmaps)

- **S1–S5 (`16` files):** `rd_floor_tile.png` (`512×512`), `rd_wall_tile.png` (`256×256`), `rd_exit_floor_tile.png` (`256×256`), `rd_exit_wall_tile.png` (`256×256`), `dn_beach_floor_tile.png` (`512×512`), `dn_beach_sidewalk_tile.png` (`264×208`), `dn_beach_road_tile.png` (`256×360`), `dn_beach_sea_tile.png` (`512×512`), `dn_coast_floor_tile.png` (`512×512`), `dn_coast_wall_tile.png` (`256×256`), `dn_bridge_floor_tile.png` (`512×512`), `dn_bridge_wall_tile.png` (`256×256`), `dn_han_river_tile.png` (`512×512`), `dn_s5_median_tile.png` (`416×512`), `dn_s5_road_tile.png` (`512×512`), `dn_s5_sidewalk_tile.png` (`256×512`).
- **S6 Mekong (`2` files):** `mekong_river_tile.png` (`512×512` 2×2), `mekong_boat_deck_tile.png` (`512×512` 2×2).
- **S7 Trà Sư (`2` files):** `tra_su_floor_tile.png` (`512×512` 2×2), `tra_su_water_tile.png` (`512×512` 2×2).
- **S8 Thạch Động (`2` files):** `thach_dong_floor_tile.png` (`512×512` 2×2), `thach_dong_wall_tile.png` (`256×256`).
- **S9 Scrapyard (`2` files):** `scrapyard_floor_tile.png` (`512×512` 2×2), `scrapyard_wall_tile.png` (`256×256`).
- **S10 Component Market (`2` files):** `market_floor_tile.png` (`512×512` 2×2), `market_wall_tile.png` (`256×256`).
- **S20/S25 Abandoned Lab (`2` files):** `abandoned_lab_floor_tile.png` (`512×512` 2×2), `abandoned_lab_wall_tile.png` (`256×256`).
- **S21 Bitexco Tunnel (`2` files):** `tunnel_floor_tile.png` (`512×512` 2×2), `tunnel_wall_tile.png` (`256×256`).
- **S22 City Rooftops (`2` files):** `rooftop_floor_tile.png` (`512×512` 2×2), `rooftop_wall_tile.png` (`256×256`).
- **S23 Bến Thành Night (`1` file):** `ben_thanh_floor_tile.png` (`512×512` 2×2).
- **S24/S26 IP Lair (`2` files):** `ip_lair_floor_tile.png` (`512×512` 2×2), `ip_lair_wall_tile.png` (`256×256`).
- **S27 LIVEEVENT UNPACKED (`2` files):** `unpacked_floor_tile.png` (`512×512` 2×2), `unpacked_wall_tile.png` (`256×256`).
