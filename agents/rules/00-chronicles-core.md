---
trigger: always_on
description: Chronicles of S core visual style, perspective, Sam-relative scales, engine/viewport locks, 18-stage structure, audio buses, shader/lighting invariants, and path portability rules.
---

# Chronicles of S — Core Project Invariants

## 1. Locked Visual Style & Perspective
- **Style:** **Hi-Bit 2D Arcade Cel-Shaded HD** (*River City Girls* / *WayForward* / *Scott Pilgrim* HD remaster): bold dark navy-indigo ink outlines (`#14192E` / `#080714`), clean 2–3 tone flat cel-shading, crisp specular highlights, full **24-bit RGBA** (RGB/RGBA PNGs only; never indexed palette).
- **Forbidden:** Chunky 8-bit/16-bit pixel crush, dithering, palette quantization, `NEAREST` upscaling on HD art, `floor(uv * 0.5) * 2.0` pixel-snapping shaders, or blocky bitmap fonts (`PressStart2P`, `VT323`) on HD UI/titles. Use `font_head.tres` (`ChakraPetch-Bold`) / `font_subhead.tres` (`ChakraPetch-SemiBold`) + `Galmuri11` Hangul fallback, and `«` / `»` chevrons.
- **Perspective:**
  - Characters, NPCs, enemies, bosses, props, landmarks, and S3 coastal road vehicles: **3/4 upright arcade view (~40°)** (S3 road vehicles face **RIGHT**).
  - Ground/road/water tiles and S5 vertical bridge traffic: **top-down** (S5 vertical bridge vehicles face **UP / NORTH**).
- **Mipmaps & Filtering:** Every PNG `>= 64px` MUST have RGB edge bleed into transparent neighbors, `mipmaps/generate=true` in `.png.import`, and `CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`texture_filter = 4` in `.tscn`).

## 2. Sam-Relative Scale Standards (Sam = `112px` cell / `~82px` standing)
- **Human NPCs:** `~86px` (`98.0 / h`).
- **Regular Enemies:** `1024×256` (`4×1` of `256×256`); `EnemyBase._compute_visual_cell_px(radius)` = `clampf(radius * (4.9 if radius >= 22.0 else 4.4), 76.0, 156.0)`.
- **Bosses:** `768×576` (`4×3`) or `768×384` (`4×2`) of `192×192`/frame + `512×512` portrait.
- **Obstacles & Landmarks** (via `_create_landmark_obstacle(..., visual_scale_mult)`): waist/chest cover `88–114px`, tall structures `116–150px`, bulkhead gates `156px`, breakables `68px`, palms/bridge streetlamps `250–264px`.
- **Vehicles:** S3 side-profile cars `166px`, buses `232px`, motos `92px`; S5 top-down bridge cars `132px`, buses `208px`, motos `86px`.
- **Pickups & Projectiles:** Galaxy S & major pickups `67.2px`, Elite Chest `54px`, XP gems `24px / 32px`, enemy projectiles `24px`.

## 3. Engine, Viewport, Stage & Shader/Lighting Locks
- **Engine & Viewport (`project.godot`):** Godot `4.7` + `"GL Compatibility"` (`gl_compatibility` on desktop and mobile), portrait `1080×1920`, `window/stretch/mode="canvas_items"`, `window/stretch/aspect="keep"`, `window/stretch/scale=2.0`, `application/run/max_fps=165`, `display/window/vsync/vsync_mode=0`, `physics/common/physics_jitter_fix=0.0`, `physics/common/physics_interpolation=true`.
- **Campaign Stage Structure:** Exactly **18 stages**: `S1..S10, S20..S27` (`s1..s10`, `s20..s27`). **NEVER** create or reference `S11..S19`.
- **Audio Buses (`default_bus_layout.tres`):** Exactly 4 buses: `Master`, `Music` (`-4.0 dB`), `SFX` (`0.0 dB`), `UI` (`-2.0 dB`).
- **Color, Shader & Lighting Invariants:**
  - `shaders/hit_flash.gdshader` MUST keep `vec4 base_col = COLOR;` (NEVER multiply `tex * COLOR`, which squares RGB channels in Godot 4 `canvas_item`).
  - `NeoTitanLighting.DEFAULT_AMBIENT` MUST stay `Color(1.0, 1.0, 1.0, 1.0)`.
  - `Sam.NeoPointLight.energy` MUST remain `0.0` (even with `perm_s23_nightography`).
  - Viewport defaults to LDR (`use_hdr_2d = false`); `NeonVfxLayer` gates `_env.glow_enabled` on HDR.
  - `ColorOverlay` MUST stay hidden (`visible = false`) once `perm_s1_super_amoled` is unlocked.

## 4. Path Portability
- **Zero Hardcoded Machine Paths:** NEVER write machine-specific filesystem paths (e.g., user home directories, local `Desktop\Godot.exe`, or absolute drive roots) into any code, `.tres`, `.tscn`, `.ps1`, `.py`, `.json`, or `.agents/` file. Always use `res://...` inside Godot and repo-relative paths in scripts/docs.
