---
name: chronicles-vfx-pipeline
description: >-
  VFX, lighting, shader, and slash-effect pipeline for Chronicles of S. Activate
  whenever adding or modifying weapon slashes, PixelFX spritesheets, NeonVfxLayer
  glows, NeoTitanLighting, hit-flash/outline/water shaders, or VFX performance pools.
---

# Chronicles of S — VFX, Lighting & Shader Pipeline

Follow `.agents/rules/00-chronicles-core.md`, `.agents/rules/10-collab-boundaries.md`, and `chronicles-of-s-art-pipeline` when creating or tuning VFX assets.

## 1. VFX Styles & LDR Invariant
- **`CampaignProgress.VALID_VFX_STYLES`:** `["hybrid", "neon", "sprite", "pixelfx"]` (default `"pixelfx"`).
- **LDR Viewport Default:** Project viewports default to `use_hdr_2d = false` under `GL Compatibility`. Never force `use_hdr_2d = true` globally; `NeonVfxLayer` automatically gates `WorldEnvironment` glow on `vp.use_hdr_2d`.

## 2. `NeonVfxLayer` (`combat/weapons/neon_vfx_layer.gd`)
- Additive pooled canvas (`CanvasItemMaterial.BLEND_MODE_ADD`, `z_index = 8`) with bounded pools:
  - `MAX_RINGS = 32`, `MAX_PUFFS = 40`, `MAX_SPARKS = 80` (oldest popped on overflow — keep pools bounded).
- **APIs:** `draw_neon_orb(canvas, pos, radius, halo_col, core_col)`, `spawn_shockwave(pos, max_radius, col, duration)`, `spawn_explosion(pos, radius, outer_col, core_col)`, `spawn_sparks(pos, count, col, dir_hint)`.
- **HDR Gating:** `_apply_vfx_style_to_env()` sets `_env.glow_enabled = (_active_vfx_style == "neon" or _active_vfx_style == "hybrid") and use_hdr`.

## 3. `PixelFxLibrary` & `PixelFxBatchLayer` (`combat/weapons/pixelfx_vfx_library.gd`)
- **`SPECS` Registry (12 effects):** `sword_slash`, `double_slash`, `spin_slash`, `energy_core`, `emp_blast`, `plasma_explosion`, `laser_bolt`, `hit_spark`, `small_explosion`, `energy_disc`, `teleporter_pad`, `lightning_strike` backed by `res://assets/vfx/pixelfx/pfx_*.png` (plus `res://assets/vfx/weapon_vfx_atlas.png` `256×640`).
- **Batched Rendering:** `PixelFxBatchLayer` (`MAX_ACTIVE = 96`) draws all active one-shots in a single additive pass with batched radial glow halos (`NeoTitanLighting.get_radial_light_texture()`).
- **APIs:** `PixelFxLibrary.spawn_oneshot(parent, effect_id, pos, target_px, rot, flip_y, duration_override, tint)`, `PixelFxLibrary.draw_frame(...)`, `PixelFxLibrary.prewarm_common()`.
- **Mipmaps:** Keep `mipmaps/generate=true` in `.png.import` for all VFX sheets `>= 64px` (including `assets/vfx/pixelfx/pfx_*.png` and `weapon_vfx_atlas.png`).

## 4. `NeoTitanLighting` (`systems/vfx/neo_titan_lighting.gd`)
- **`DEFAULT_AMBIENT` Lock:** `DEFAULT_AMBIENT: Color = Color(1.0, 1.0, 1.0, 1.0)` — never darken default ambient globally.
- **Zero-Multipass Glow Preferred:** Use `NeoTitanLighting.attach_additive_glow(target, col, radius_px, alpha, node_name)` (additive `Sprite2D` halo) instead of per-entity `PointLight2D` to avoid GL Compatibility multi-pass bottlenecks.
- **`Sam.NeoPointLight` Invariant:** `Sam`'s `NeoPointLight.energy` MUST stay `0.0` even when `perm_s23_nightography` is active (`test_r1_r4_contracts.gd`).
- **Hit-Stop Accessibility:** `NeoTitanLighting.trigger_hit_stop(tree, duration_sec, time_scale_val)` obeys `CampaignProgress.settings["reduce_flash"]` and `["reduce_shake"]` and enforces `HITSTOP_COOLDOWN_MSEC = 200`. Always call `NeoTitanLighting.reset_hit_stop()` on scene exit.

## 5. Shader & Slash Visual Contracts
- **`shaders/hit_flash.gdshader` Invariant:** MUST keep `vec4 base_col = COLOR;`. NEVER multiply `texture(TEXTURE, UV) * COLOR` (Godot 4 `canvas_item` already pre-multiplies `COLOR = texture * modulate`, so multiplying again squares RGB and crushes midtones).
- **No Pixel-Snapping Shaders:** Never use `floor(uv * 0.5) * 2.0` or quantized steps on HD sprites, water, rain, or headlights. Use smooth `smoothstep`, anti-aliased `draw_line(..., true)`, or radial `GradientTexture2D`.
- **Slash Visual Caps (`test_r1_r4_contracts.gd`):**
  - `SBeamWeapon` & `SPenWeapon` slash visuals MUST remain capped at `<= 280px` even at `2.5×` `range_multiplier`, while preserving full gameplay hitbox reach.
  - `NeoAlly` slash visuals MUST remain capped at `<= 220px` while preserving gameplay reach.
- **Asset Parity (`test_t2_f8_04`):** Any new VFX PNG under `res://assets/vfx/` or `res://assets/sprites/` requires a `.import` sidecar (`mipmaps/generate=true` if `>= 64px`) and a literal `"res://assets/..."` reference in non-test `.gd`/`.tscn`/`.tres`/`.gdshader` code.
- **Verification:** Run `.\tools\collab\verify_project.ps1` and verify live screenshots (especially `hit_flash`, slash proportions, and `reduce_flash` toggle).
