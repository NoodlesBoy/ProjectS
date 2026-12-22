---
name: chronicles-monster-design
description: >-
  Enemy and campaign boss creation, sprite packing, scaling, pooling, and canon
  non-lethal encounter rules for Chronicles of S. Activate whenever adding or
  modifying EnemyData resources, EnemyBase behavior, CampaignBossBase bosses,
  or enemy/boss spritesheets and portraits.
---

# Chronicles of S — Monster & Boss Design Pipeline

Follow `.agents/rules/00-chronicles-core.md`, `.agents/rules/10-collab-boundaries.md`, and `chronicles-of-s-art-pipeline` for every enemy and boss asset.

## 1. Regular Enemies (`EnemyData` + `EnemyBase`)
- **Resource Schema (`data/resources/enemy_data.gd`):**
  Create `.tres` files under `data/enemies/` with fields: `id`, `name`, `role` (`"chaser"`, `"runner"`, `"heavy"`, or `"ranged"`), `max_hp`, `move_speed`, `contact_damage`, `knockback_resist` (`0.0..1.0`), `xp_value`, `sprite_path`, `radius`, `shoots_projectiles`, `fire_interval`, `preferred_range`, `is_prototype_proposal`.
- **Catalog Registration (Export `.pck` Safe):**
  Register every new `data/enemies/*.tres` in `CampaignCatalog.ENEMY_RESOURCE_PATHS` (`systems/campaign/campaign_catalog.gd`) — NEVER scan folders with `DirAccess` at runtime. Do **not** alter `PERM_UPGRADE_RESOURCE_PATHS` (`18`) or `RUN_UPGRADE_RESOURCE_PATHS` (`37`).
- **Spritesheet Standard:**
  - `1024×256` RGBA (`4×1` horizontal strip of `256×256`/frame), bold `#14192E` ink outline, 2–3 tone flat cel-shading, **3/4 upright view (~40°)** matching `./resources/ref_enemies_rd_4x2.jpg`.
  - Process raw sheets with `process_art_sheet.py slice-grid --cols 4 --rows 1 --cell-size 256x256`.
  - Ensure `mipmaps/generate=true` in `.png.import` and a literal `"res://assets/..."` reference in `.tres`/`.gd`/`.tscn` (`test_t2_f8_04`).
- **`EnemyBase` (`actors/enemies/enemy_base.gd`) Contracts:**
  - **Auto-Scaling:** `_compute_visual_cell_px(base_radius)` computes `clampf(base_radius * (4.9 if base_radius >= 22.0 else 4.4), 76.0, 156.0)` with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`frame_w >= 192.0`) and `ContactShadow.attach`.
  - **ObjectPool Hygiene:** `activate()`, `deactivate()`, and `reset_for_pool()` MUST reset `_is_dead`, `_is_telegraphing`, `_charge_state`, `_flock_flyby`, `_is_elite`, all stat multipliers (`_hp_mult`, `_speed_mult`, `_diff_*`, `_campaign_*`, `_vulnerability_*`), `_knockback_vel`, `_contact_cd`, and `sprite.material`.
  - **SpatialGrid Broadphase:** Respect `set_enemy_grid(grid)` and `set_arena_constraints(bounds_half, obstacles, horizontal_unbounded, vertical_unbounded)`.

## 2. Bosses & Mini-Bosses (`CampaignBossBase`)
- **Base Class:** Inherit `CampaignBossBase` (`actors/bosses/campaign_boss_base.gd`) for campaign bosses (`S8–S27`) and follow its contracts for `S1–S5`.
- **Art Format:**
  - Boss sheet: `768×576` (`4×3`) or `768×384` (`4×2`) of `192×192`/frame (`_load_sheet_texture` auto-detects `4×3` and `4×2` and applies `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` + `hit_flash.gdshader`).
  - Boss dialogue/warning portrait: `512×512` RGBA (`assets/sprites/boss_<id>_portrait.png`).
- **S25 Titanium Shield `is_boss_attack` Flagging:**
  All boss contact, special, and projectile damage MUST pass `is_boss_attack = true` (`_deal_boss_damage_to_sam(amount)`, `_spawn_boss_projectile(origin, dir, dmg, spd)` which passes `true`, and `_on_hitbox_body_entered` calling `take_damage(..., true)`) so `perm_s25_titanium_shield` reduces boss hits by 50% on cooldown.
- **`CampaignScaler` Compatibility (`systems/run/campaign_scaler.gd`):**
  - Implement/preserve `apply_campaign_multipliers(boss_hp_mult, dmg_mult)` and `apply_difficulty_multipliers(boss_hp_mult, damage_mult)`.
  - `S1..S5` stay at `1.00×`; `S6..S27` scale monotonically by stage tier + permanent upgrade power score.

## 3. Canon Non-Lethal Boss Encounters (Do Not Break)
- **`S2` — `NeoBoss` (`actors/bosses/neo_boss.gd`):**
  When HP hits `0`, Neo **MUST NEVER die or be freed**. Halt combat, clear projectiles/hazards, play `"neo_pacify"`, emit `dialogue_requested("dlg_neo_post_battle")` (exact 3 canon lines), and open the Exit Gate.
- **`S25` — `NeoS25Boss` + `KcdEnragedBoss` (`actors/bosses/neo_s25_boss.gd`, `kcd_enraged_boss.gd`):**
  Both keep `_non_lethal = true`, emit `pacification_threshold_reached` at `<= 60%` HP to drop `NeoMemoryChip`, and on `pacify_and_restore()` halt combat cleanly (switching `NeoS25Boss` back to `neo_sheet.png`) — **NEVER call `queue_free()`**.

## 4. Verification
Run `.\tools\collab\verify_project.ps1` and capture live screenshots framing each new enemy/boss **next to Sam** to validate scale, `#14192E` outlines, zero chroma halos, and animation frames.
