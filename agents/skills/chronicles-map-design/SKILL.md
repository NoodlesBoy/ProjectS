---
name: chronicles-map-design
description: >-
  Map, arena, tilemap, landmark obstacle, vehicle, and water/night shader design
  workflow for Chronicles of S across all 7 regions and 18 stages (S1..S10, S20..S27).
  Activate whenever building, editing, or restyling a mission scene, floor/wall
  tile atlas, landmark prop, breakable, or environmental shader.
---

# Chronicles of S — Map & Stage Design Pipeline

Follow `.agents/rules/00-chronicles-core.md`, `.agents/rules/10-collab-boundaries.md`, and `chronicles-of-s-art-pipeline` for all visual assets. Read [Stage & Biome Specs](./references/stage_biome_specs.md) for per-stage scenes, tiles, shaders, and mechanics.

## 1. Mission Architecture (`MissionControllerBase`)
Every stage scene (`missions/s*.tscn`) inherits `MissionControllerBase` (`missions/mission_controller_base.gd`):
- **Core Scene Nodes** (`_resolve_scene_nodes`): `World/FloorTileMap` (`TileMapLayer`), `World/WallTileMap` (`TileMapLayer`), `World/FloorLayer` (`Node2D`), `World/Obstacles` (`Node2D`), `World/Enemies` (`Node2D`), `World/Pickups` (`Node2D`), `World/Effects` (`Node2D`), `World/Actors` (`Node2D`), `UILayer`, `ModalLayer`.
- **Virtual Hooks to Override in Stage Scripts (`missions/s*.gd`):**
  - `_get_mission_id() -> String` (must match `s1..s10` or `s20..s27`; NEVER `s11..s19`)
  - `_get_floor_tile_path() -> String` and `_get_wall_tile_path() -> String`
  - `_build_mission_landmarks() -> void`
  - `_is_infinite_horizontal() -> bool` (e.g., S3 coastal beach) / `_is_infinite_vertical() -> bool` (e.g., S5 bridge)
  - `_apply_camera_limits() -> void`
  - `_on_mission_setup_visuals() -> void`, `_on_mission_ready() -> void`, `_on_mission_physics_process(delta)`
  - `_get_bgm_track_id() -> String`, `_get_initial_objective_text() -> String`
  - `setup_amoled_color_overlay(color_overlay_rect)` — keeps `ColorOverlay` hidden (`visible = false`) once `perm_s1_super_amoled` is unlocked.

## 2. 4× HD TileMap Construction & Seamless Rules
- **World Cell Size:** `MissionControllerBase.TILE_SIZE_PX = 64`.
- **4× HD Atlases:** Floor tiles are `512×512` (`2×2` of `256×256` plates) or `256×256` single plates (`tile_mult = 4` when `floor_tex.get_width() >= 256`).
- `_build_tiled_arena(half, floor_path, wall_path)` automatically sets:
  - `TileSet.tile_size = Vector2i(256, 256)` (`TILE_SIZE_PX * tile_mult`)
  - `floor_tile_map.scale = Vector2(0.25, 0.25)` (`1.0 / tile_mult`) and `wall_tile_map.scale = Vector2(0.25, 0.25)`
  - `texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`tile_mult > 1`)
- **Floor Plate Variants (`_pick_floor_tile_variant(x, y)`):** Uses deterministic spatial hashing with `1 plate = 1 world cell (64px)`: `~82%` clean base `(0,0)`, `~9%` `(1,0)`, `~4%` `(0,1)`, `~5%` `(1,1)` (with central spawn plaza `|x|<=2, |y|<=2` kept ~95% clean).
- **Tile Art Preparation:** Run raw `2×2` tile sheets through `process_art_sheet.py process-tile-2x2` (vertical illumination detrending + color harmonization to `(0,0)` + `4px` seamless border lock). For vertical walls/parapets (e.g., S5 Dragon Bridge), verify `TileData.transpose` is NOT rotating a vertical tile 90° sideways.

## 3. Obstacles, Landmarks & Sam-Relative Scales (`Sam = 112px cell / ~82px standing`)
Always use `_create_landmark_obstacle(center, size, tex, fallback_col, visual_scale_mult)` in `MissionControllerBase` so 3/4 visuals tower upward (`spr.position.y = -(visual_h - size.y) * 0.42`) while keeping compact grounded `StaticBody2D` footprints and open kiting lanes:
- **Waist / chest cover** (consoles, barricades, barriers, crates, beach chairs): `~88–114px` tall.
- **Tall structures** (pillars, server racks, cryo-pods, radar buoys): `~116–150px` (`1.4×–1.85×` Sam). Note: `rd_cryo_pod`, `rd_console`, and `rd_server_rack` automatically receive `NeoTitanLighting.attach_additive_glow`.
- **Bulkhead gates:** `~156px`; **Breakables** (`_spawn_breakable_prop`): `68px` (`192×192` texture).
- **Trees & streetlamps:** palms `250–264px` (`~3×` Sam); bridge streetlamps `~264px`.
- **Vehicles (Strict Perspective Lock):**
  - **S3 Side-Scrolling Road (3/4 upright, MUST face RIGHT):** cars `166px`, buses `232px`, motos `92px`.
  - **S5 Bridge Traffic (top-down, MUST face UP / NORTH):** cars `132px`, buses `208px`, motos `86px`.
- **Contact Shadows:** `_create_landmark_obstacle` attaches `ContactShadow.attach(...)`. For transparent nets/fences, keep shadows slim/low-opacity (never opaque blobs).

## 4. Water, River & Night Shaders
- **Smooth Shaders Only:** Water, rain, and headlights MUST use smooth `smoothstep`, anti-aliased `draw_line(..., true)`, or additive `GradientTexture2D` glows — never blocky pixel steps or `floor(uv)` quantization:
  - `res://shaders/beach_waves.gdshader` (S3 Mỹ Khê shoreline waves)
  - `res://shaders/han_river_flow.gdshader` (S5 Sông Hàn night river current)
  - `res://shaders/mekong_river.gdshader` (S6 Chợ Nổi Mekong river current)
  - `res://shaders/night_darkness.gdshader` (S21 tunnel & S23 Chợ Bến Thành Nightography cutout)
  - `res://shaders/world_color_amoled.gdshader` (S1 grayscale-to-AMOLED transition)

## 5. Integration & Boundary Contracts
- **Stages:** Maintain exact 18-stage sequence `S1..S10, S20..S27` (`CampaignCatalog.GENERATION_SEQUENCE`, `MISSION_RESOURCE_PATHS`, `SceneRouter.MISSION_SCENES`). Never introduce `S11..S19`.
- **Catalog Lock:** Never modify the `18` permanent upgrade count (`PERM_UPGRADE_RESOURCE_PATHS`) or `37` run upgrade count (`RUN_UPGRADE_RESOURCE_PATHS`) in `CampaignCatalog`.
- **Asset Parity (`test_t2_f8_04`):** Every new `.png` under `res://assets/` requires `mipmaps/generate=true` (for `>= 64px`), a `.png.import` sidecar, and a literal `"res://assets/..."` reference in non-test `.gd`/`.tscn`/`.tres`/`.gdshader` code.
- **Verification:** Run `.\tools\collab\verify_project.ps1` and capture live native screenshots showing new map tiles/obstacles **side-by-side with Sam**.
