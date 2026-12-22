# Chronicles of S — 7 Regions & 18 Stage Biome Specifications

Canon sequence: **`S1..S10, S20..S27`** (18 stages total; **never `S11..S19`**). Verified against `SceneRouter.MISSION_SCENES`, `CampaignCatalog.MISSION_RESOURCE_PATHS`, and `docs/STAGES_AND_BOSSES_VISUAL_GUIDE.md`.

## Region 1 — Viện Nghiên Cứu Hà Nội (`S1` – `S2`)
- **`s1` — Khởi Nguồn Sắc Màu** (`missions/s1_rd_center.tscn` / `.gd`, `157.5s`)
  - Tiles: `rd_floor_tile.png`, `rd_wall_tile.png`
  - Shader/Lighting: `world_color_amoled.gdshader` (grayscale until `Galaxy S1` / `perm_s1_super_amoled` unlock, then `ColorOverlay.visible = false`)
  - Landmarks & Mechanics: 3-frame cryo-awakening intro (`s1_awakening_1..3`), KCC NPC, `Galaxy S1` + `Crowbar` pickups, Boss `HTC One M7`.
- **`s2` — Sảnh Thoát Viện Nghiên Cứu** (`missions/s2_rd_center.tscn` / `.gd`, `112.5s`)
  - Tiles: `rd_exit_floor_tile.png`, `rd_exit_wall_tile.png`
  - Landmarks & Mechanics: Exit hall barricades/gates (`exit_gate`), Boss `Neo` (non-lethal: `HP=0` triggers canon `dlg_neo_post_battle` & opens exit gate).

## Region 2 — Bãi Biển / Đà Nẵng (`S3` – `S5`)
- **`s3` — Bãi Biển Mỹ Khê** (`missions/s3_danang_beach.tscn` / `.gd`, `142.5s`)
  - Tiles: `dn_beach_floor_tile.png`, `dn_beach_road_tile.png`, `dn_beach_sidewalk_tile.png`, `dn_beach_sea_tile.png`
  - Shader: `shaders/beach_waves.gdshader`
  - Landmarks & Mechanics: Infinite horizontal beach (`_is_infinite_horizontal() == true`), coastal road with 3/4 side-profile vehicles facing **RIGHT**, coconut palms (`250–264px`), volleyball net (soft alpha ramp), S-Beam unlock (`perm_s3_s_beam`).
- **`s4` — Bán Đảo Sơn Trà** (`missions/s4_son_tra_coast.tscn` / `.gd`, `157.5s`)
  - Tiles: `dn_coast_floor_tile.png`, `dn_coast_wall_tile.png`
  - Landmarks & Mechanics: Coastal rock embankment, seawall barriers, buoys, lighthouse landmarks, Gorilla Glass unlock (`perm_s4_gorilla_glass`).
- **`s5` — Cầu Rồng Sông Hàn** (`missions/s5_dragon_bridge.tscn` / `.gd`, `165.0s`)
  - Tiles: `dn_bridge_floor_tile.png`, `dn_bridge_wall_tile.png`, `dn_han_river_tile.png`, `dn_s5_road_tile.png`, `dn_s5_sidewalk_tile.png`, `dn_s5_median_tile.png`
  - Shader: `shaders/han_river_flow.gdshader`
  - Landmarks & Mechanics: Infinite vertical bridge (`_is_infinite_vertical() == true`), top-down vehicles facing **UP / NORTH**, tall Dragon Bridge arches (Sam walks underneath), streetlamps (`~264px`), Boss `DragonBridgeBoss` (`Thủ Lĩnh Cầu Rồng`).

## Region 3 — Miền Tây Sông Nước (`S6` – `S8`)
- **`s6` — Chợ Nổi Miền Tây** (`missions/s6_mekong_floating_market.tscn` / `.gd`, `135.0s`)
  - Tiles: `mekong_boat_deck_tile.png`, `mekong_river_tile.png`
  - Shader: `shaders/mekong_river.gdshader`
  - Landmarks & Mechanics: `OldManBoatNpc` & `MekongFruitBoat` deck escort across the river; Sam evolves to `LV2` (`lv2_s6`), unlocks 360° sweep (`perm_s6_curved_display`).
- **`s7` — Rừng Tràm Trà Sư An Giang** (`missions/s7_tra_su_forest.tscn` / `.gd`, `145.0s`)
  - Tiles: `tra_su_floor_tile.png`, `tra_su_water_tile.png`
  - Landmarks & Mechanics: Flooded melaleuca forest & ancient tree roots, reward chest (`perm_s7_dual_pixel`, `lv2_s7`).
- **`s8` — Hang Đá Cổ Thạch Động Hà Tiên** (`missions/s8_thach_dong_cave.tscn` / `.gd`, `150.0s`)
  - Tiles: `thach_dong_floor_tile.png`, `thach_dong_wall_tile.png`
  - Landmarks & Mechanics: Cavern stalagmites, `NeoAlly` companion, `perm_s8_infinity_display` (`+0.14` camera zoom-out), Boss `iPhone 8`.

## Region 4 — Chợ Điện Tử (`S9` – `S10`, `S20`)
- **`s9` — Bãi Phế Liệu Điện Tử** (`missions/s9_scrapyard.tscn` / `.gd`, `150.0s`)
  - Tiles: `scrapyard_floor_tile.png`, `scrapyard_wall_tile.png`
  - Landmarks & Mechanics: PCB scrap piles & electronic salvage barriers, `perm_s9_dual_aperture` (`lv2_s9`).
- **`s10` — Chợ Linh Kiện** (`missions/s10_component_market.tscn` / `.gd`, `155.0s`)
  - Tiles: `market_floor_tile.png`, `market_wall_tile.png`
  - Landmarks & Mechanics: Electronics market stalls, rescue `F` (`FAlly`), open store chest to complete `Sam LV2 Full` (`lv2_full`, `perm_s10_powershare`).
- **`s20` — Phòng Nghiên Cứu Bỏ Hoang** (`missions/s20_abandoned_lab.tscn` / `.gd`, `160.0s`)
  - Tiles: `abandoned_lab_floor_tile.png`, `abandoned_lab_wall_tile.png`
  - Landmarks & Mechanics: Abandoned lab pods, `S20LockedChest` (locked until S22 clue), `Neo` + `F` allies, Boss `iPhone SE 2020`, `perm_s20_120hz`.

## Region 5 — Thành Phố Về Đêm (`S21` – `S23`)
- **`s21` — Đường Hầm Tối Bitexco** (`missions/s21_bitexco_tunnel.tscn` / `.gd`, `160.0s`)
  - Tiles: `tunnel_floor_tile.png`, `tunnel_wall_tile.png`
  - Shader: `shaders/night_darkness.gdshader` (gradual tunnel exit illumination eastward)
  - Landmarks & Mechanics: Ambush gauntlet, Neo sacrifice & S-Pen relic (`perm_s21_s_pen`).
- **`s22` — Nóc Tòa Nhà Bitexco, Marina, Landmark** (`missions/s22_city_rooftops.tscn` / `.gd`, `165.0s`)
  - Tiles: `rooftop_floor_tile.png`, `rooftop_wall_tile.png`
  - Landmarks & Mechanics: 3-rooftop traversal, Mini-Boss `Xiaomi 13 Ultra`, Marina chest + `s1_return_portal` (`pending_s1_return_ceremony`, `Sam LV3`, `perm_s22_armor_combo`).
- **`s23` — Chợ Bến Thành Về Đêm** (`missions/s23_ben_thanh_night.tscn` / `.gd`, `170.0s`)
  - Tiles: `ben_thanh_floor_tile.png`, `market_wall_tile.png`
  - Shader: `shaders/night_darkness.gdshader` (cleared by Sam's Nightography aura)
  - Landmarks & Mechanics: `F` upgraded form, `perm_s23_nightography`, Boss `iPhone 15`.

## Region 6 — Hang Ổ Của iPhone (`S24` – `S26`)
- **`s24` — Thành Phố Dẫn Vào Hang Ổ** (`missions/s24_lair_approach.tscn` / `.gd`, `175.0s`)
  - Tiles: `ip_lair_floor_tile.png`, `ip_lair_wall_tile.png`
  - Landmarks & Mechanics: High-tech approach corridor, Mini-Bosses `City Warden A & B`, awakens `Galaxy AI` drone (`perm_s24_galaxy_ai_drone`).
- **`s25` — Phòng Nghiên Cứu Cũ (Hội Ngộ)** (`missions/s25_old_rd_return.tscn` / `.gd`, `175.0s`)
  - Tiles: `rd_floor_tile.png`, `rd_wall_tile.png`
  - Landmarks & Mechanics: Non-lethal Dual Boss `NeoS25Boss` + `KcdEnragedBoss` -> drop `NeoMemoryChip` -> `pacify_and_restore()` -> `perm_s25_titanium_shield`.
- **`s26` — Hang Ổ IP (Chòm Sao Orion)** (`missions/s26_ip_lair.tscn` / `.gd`, `180.0s`)
  - Tiles: `ip_lair_floor_tile.png`, `ip_lair_wall_tile.png`
  - Landmarks & Mechanics: Full squad (`Sam + F + Neo + Galaxy AI`), `Lair Wardens`, opens `orion_gate`, `perm_s26_privacy_display`.

## Region 7 — Phòng Boss Chung Kết (`S27`)
- **`s27` — LIVEEVENT UNPACKED** (`missions/s27_liveevent_unpacked.tscn` / `.gd`, `180.0s`)
  - Tiles: `unpacked_floor_tile.png`, `unpacked_wall_tile.png`
  - Landmarks & Mechanics: Keynote stage finale, 3-phase Final Boss `iPhone 18 Pro Max` (`IPhone18ProMaxBoss`), `perm_s27_liveevent_unpacked`.
