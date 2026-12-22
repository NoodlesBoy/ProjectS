---
description: Chronicles of S — Locked Hi-Bit 2D Arcade Cel-Shaded HD Art Style Bible, Scale Ratios, and Rendering Invariants
---

# Chronicles of S — Visual Style & Asset Guardrails

Every new or modified visual asset (character, NPC, enemy, boss, tile, prop, obstacle, vehicle, pickup, relic, icon, UI texture, shader, or VFX) in this repository MUST strictly match the locked **Hi-Bit 2D Arcade Cel-Shaded HD** style of Sam LV1 and S1–S2 R&D robots.

## 1. Non-Negotiable Visual Style
- **Art Style:** Modern crisp **Hi-Bit 2D Arcade cel-shaded** illustration (*River City Girls* / *WayForward* / *Scott Pilgrim* HD remaster) — bold dark navy-indigo ink outlines (`#14192E` / `#080714`), smooth 2–3 tone flat cel-shading, crisp specular highlights, and full **24-bit RGBA** color.
- **Strictly Forbidden:** Chunky low-res 8-bit/16-bit pixel art, indexed palette quantization/crush, dithering, `NEAREST` upscaling of HD art, `floor(uv * 0.5) * 2.0` pixel-snapping shaders, or blocky bitmap fonts (`PressStart2P`, `VT323`) on HD UI/titles.
- **Perspective:**
  - Characters, NPCs, enemies, bosses, props, landmarks, and side-scrolling road vehicles (S3): consistent **3/4 upright beat-'em-up view (~40°)**.
  - Ground/road/water tiles and S5 vertical bridge traffic: **top-down** (vertical S5 vehicles face straight **UP / NORTH**).
- **UI Typography:** Use `font_head.tres` (`ChakraPetch-Bold`) & `font_subhead.tres` (`ChakraPetch-SemiBold`) with `Galmuri11` Hangul fallback. Use native `«` / `»` chevrons instead of fallback `◄` / `►`.
- **Canonical Style North Star References:** Stored permanently in `.agents/skills/chronicles-of-s-art-pipeline/resources/` (`ref_sam_lv1_master.jpg`, `ref_enemies_rd_4x2.jpg`, `ref_rd_floor_2x2.jpg`). Always activate the `chronicles-of-s-art-pipeline` skill before generating or integrating any new visual asset.

## 2. Resolution, Filtering & Color Fidelity Invariants
- **Viewport Lock:** Portrait `1080×1920` (`window/stretch/mode="canvas_items"`, `window/stretch/aspect="keep"`, `window/stretch/scale=2.0`). Always verify `window/stretch/aspect="keep"` survives `Godot --headless --import --quit`.
- **Minimum Asset Resolutions:**
  - Hero & Major NPCs (`Sam`, `KCC`): `480×480`/frame (`512×512` portraits).
  - Regular Enemies: `1024×256` (`4×1` of `256×256`/frame).
  - Bosses: `768×384` (`4×2`) or `768×576` (`4×3`) of `192×192`/frame (`512×512` portrait).
  - Stage Tiles: **4× HD** (`256×256` per `64px` world cell; `512×512` for 2×2 atlases) scaled via `TileMapLayer.scale = Vector2(1.0 / tile_mult, 1.0 / tile_mult)`.
  - Props / Obstacles / Vehicles: **3× HD** (`144px–540px`; breakables `192×192`; gates `512×256`).
  - Pickups / Relics / Chest / XP Gems / Projectiles: `96×96`–`256×256` with script auto-scaling (`target_px / max_dim`).
  - UI & Icons: Skill/weapon/ult/medal/lock/skull icons `128×128`; HUD icons `96×96`; stage previews `744×312` (live HD Godot captures); menu BGs `1080×1920`; country flags 3× supersampled (`108×72` -> `72×48`).
- **Mipmaps & Filtering:** Every PNG `>= 64px` MUST be saved with RGB edge bleeding into transparent pixels, have `mipmaps/generate=true` in its `.png.import`, and render with `CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`texture_filter = 4` in `.tscn`).
- **True-Color Preservation:**
  - `shaders/hit_flash.gdshader` MUST keep `vec4 base_col = COLOR;` (NEVER multiply `tex * COLOR`, which squares RGB in Godot 4 `canvas_item`!).
  - Keep `NeoTitanLighting.DEFAULT_AMBIENT = Color(1, 1, 1, 1)` and Sam's `NeoPointLight.energy = 0.0`.
  - Hide `ColorOverlay` (`visible = false`) once `perm_s1_super_amoled` is unlocked so gameplay displays untouched native colors.
  - Water, rain, and vehicle headlights MUST use smooth `smoothstep`, anti-aliased `draw_line(..., true)`, or `CanvasItemMaterial.BLEND_MODE_ADD` radial `GradientTexture2D` glows — never blocky pixel steps or muddy alpha trapezoids.

## 3. Sam-Relative Scale Standards (Sam = `112px` cell / `~82px` standing)
- **Human NPCs:** `~86px` (`98.0 / h`).
- **Regular Enemies:** `clampf(collision_radius * 4.4, 76.0, 148.0)` (`* 4.9` for Heavy/Golem `radius >= 22.0` -> `~110px`).
- **Obstacles & Landmarks:** Use `_create_landmark_obstacle(..., visual_scale_mult)` so 3/4 visuals tower convincingly while keeping compact grounded collision footprints & open kiting lanes:
  - Waist/chest cover (consoles, barricades, barriers, crates, chairs): `~88–114px` tall.
  - Tall structures (pillars, servers, cryo-pods, radar buoys): `~116–150px` (`1.4×–1.85×` Sam); bulkhead gates `~156px`; breakables `68px`.
  - Trees & streetlamps: palms `250–264px` (`~3×` Sam); bridge streetlamps `~264px` (`~2×+` Sam).
  - Vehicles: side-profile cars `166px`, buses `232px`, motos `92px`; top-down bridge cars `132px`, buses `208px`, motos `86px`.
  - Pickups: Galaxy S & major pickups `67.2px`, Elite Chest `54px`, XP gems `24px / 32px`, enemy projectiles `24px`.
- **Contact Shadows:** Smooth 2-layer comic oval `ContactShadow` (use slim low-opacity bar/post shadows under transparent nets/fences — never opaque blobs).

## 4. Mandatory Verification Before Finishing Any Asset Task
1. Run `Godot --headless --path . --import --quit` and confirm `window/stretch/aspect="keep"` in `project.godot`.
2. Run `res://tests/run_parse_check.gd` and affected GUT suites (`concurrency: 1` to avoid save collisions).
3. Capture live native Godot screenshot(s) showing the new asset **next to Sam** and verify via a read-only QA subagent (text-only report) for style cohesion, zero chroma halos/unfilled interior holes, correct orientation, and Sam-relative scale.

## 5. Collaboration & Domain Skills
- **Always-On Workspace Rules:** `.agents/rules/00-chronicles-core.md` (art/engine locks) and `.agents/rules/10-collab-boundaries.md` (Zone A/B/C boundaries & `.import`/reference gates).
- **Domain Skills (`.agents/skills/`):**
  - `chronicles-of-s-art-pipeline` (`.agents/skills/chronicles-of-s-art-pipeline/SKILL.md`) — HD sprite/tile keying, slicing, mipmaps & visual QA
  - `chronicles-map-design` (`.agents/skills/chronicles-map-design/SKILL.md`) — 18 stages (`S1..S10, S20..S27`), `MissionControllerBase`, tiles & landmarks
  - `chronicles-vfx-pipeline` (`.agents/skills/chronicles-vfx-pipeline/SKILL.md`) — `PixelFxLibrary`, `NeonVfxLayer`, `NeoTitanLighting`, `hit_flash.gdshader`
  - `chronicles-monster-design` (`.agents/skills/chronicles-monster-design/SKILL.md`) — `EnemyData`, `EnemyBase`, `CampaignBossBase`, `CampaignScaler`
  - `chronicles-audio-pipeline` (`.agents/skills/chronicles-audio-pipeline/SKILL.md`) — 4-bus layout, `AudioManager` BGM/SFX, loop & `.import` contracts
- **Portable Collaboration Tooling (`tools/collab/`):** `setup_env.ps1`, `verify_project.ps1`, `pack_for_colleague.ps1`, `pack_my_changes.ps1`, `import_colleague_bundle.ps1`, `chronicles_collab.py`, `collab_policy.json`.
- **Vietnamese Guides:** `docs/HUONG_DAN_DONG_NGHIEP.md` (colleague guide) and `docs/HUONG_DAN_CHU_DU_AN.md` (project owner guide).
- **Portability Rule:** Never commit machine-specific paths (e.g., user home directories, local desktop tool paths, or drive-letter project roots) into repo files.
