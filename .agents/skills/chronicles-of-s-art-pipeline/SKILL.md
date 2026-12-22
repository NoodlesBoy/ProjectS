---
name: chronicles-of-s-art-pipeline
description: >-
  End-to-end HD art preparation, chroma-keying, slicing, seamless tile packing,
  mipmap enforcement, and live Godot visual QA pipeline for Chronicles of S.
  Activate whenever adding or redesigning any sprite, character, enemy, boss,
  stage tile, prop, obstacle, vehicle, pickup, relic, UI texture, or skill icon
  so every new asset stays cohesive with the locked Hi-Bit 2D Arcade Cel-Shaded HD style.
---

# Chronicles of S — HD Art Asset Pipeline

Use this procedure whenever creating, importing, or upgrading visual assets for **Chronicles of S**. Always read `AGENTS.md` and `.agents/rules/00-chronicles-core.md` alongside this skill for the complete scale table and rendering invariants.

## Step 1: Lock References & Plan Layout
Always consult the frozen Style North Star references in `./resources/`:
- `./resources/ref_sam_lv1_master.jpg` (character/prop ink outline `#14192E`, cel-shading & vibrant color DNA)
- `./resources/ref_enemies_rd_4x2.jpg` (3/4 upright arcade perspective & sci-fi metallic finish)
- `./resources/ref_rd_floor_2x2.jpg` (4× HD seamless architectural tile finish & calm readable ground contrast)

Choose the right chroma-key background BEFORE creating or preparing a sheet:
- **Use `#FF00FF` (pure magenta)** if ANY sprite in the sheet contains green, emerald, teal foliage, or cyan-green glows (trees, palms, XP gems, skill icons) — forbid pink/magenta fills on the sprites.
- **Use `#00FF00` (pure green)** if sprites contain red/pink/warm gold with zero green fills (R&D props, medals, vehicles, golden landmarks).
- **Use full-bleed `2×2` (zero borders/gaps/labels)** for seamless architectural/terrain tiles.

## Step 2: Acquire Raw Art Sheets (External PNGs or Optional Generator)
All sheets MUST match:
- *Modern crisp Hi-Bit 2D Arcade cel-shaded art (River City Girls / WayForward / Scott Pilgrim HD remaster); bold dark-indigo `#14192E` outlines; clean 2–3 tone flat cel-shading; ZERO chunky 8-bit/16-bit pixel art, ZERO dithering, ZERO grid lines, ZERO floor drop shadows, ZERO text labels.*

### Workflow A — Direct External / Manual PNG Import (Universal First-Class Flow)
Place your raw artist-drawn, painted, or exported PNGs in a temporary working folder (outside `res://assets/`, e.g. `.agent_out/art_work/`) and pass them directly into `./scripts/process_art_sheet.py` in Step 4 before copying the packed 24-bit RGBA outputs into `res://assets/...`.

### Workflow B — Optional Host-Only Generation Routes (When Available)
If your local Antigravity host has optional image generation configured:
1. Built-in `image-generator` subagent (1 at a time to avoid `HTTP 503` capacity errors).
2. Optional `generate2dmedia/scripts/route_media.py` (`--route codex-cli`) writing `--out-dir` to a workspace-relative scratch folder on the same drive.
Always treat generated sheets identically to external PNGs and process them through Steps 3–6.

## Step 3: QA Raw Sheet Before Packing
Inspect the raw sheet (or delegate to a read-only QA subagent returning text-only findings — do NOT load bulk images into the main session):
- Verify zero chunky pixel art, correct orientation (e.g., S3 road vehicles facing RIGHT, S5 bridge vehicles strictly top-down facing UP/NORTH), zero clipping/overlap, and list any **interior enclosed chroma holes** (donuts, rails, truss X-bracing, trophy handles, padlock arches) or **grid-line overhangs** (palm fronds, bus mirrors).

## Step 4: Clean Keying, Slicing & HD Packing (`./scripts/process_art_sheet.py`)
Run the portable Python 3 CLI (`Pillow` + `numpy`, installable via `pip install pillow numpy`) at `./scripts/process_art_sheet.py`:

1. **Key Individual Sprites / Props (`key-sprite`):**
   Applies exterior border flood-fill + strict interior chroma punch (`green`: `g > 110 & (g - max(r, b)) > 36 & b < 145`; `magenta`: `r > 135 & b > 135 & min(r, b) - g > 42`), edge despill, optional `--soft-ramp` fractional alpha for fine diagonal meshes/nets, and RGB edge bleed before & after Lanczos resize (saved as full 24-bit RGBA):
   ```powershell
   python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py key-sprite raw.png -o out.png --key auto --size 256x256
   ```
2. **Gutter-Aware / Connected-Component Sheet Slicing (`slice-grid`):**
   Never blindly slice at fixed `W/cols` when overhangs cross grid lines — `--mode auto` uses empty-gutter search or 2×-downsampled connected-component centroid assignment, centers each cell cleanly, bleeds RGB edges, and packs or exports frames:
   ```powershell
   python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py slice-grid raw_sheet.png --cols 4 --rows 1 --mode auto --key green --cell-size 256x256 --out assets/sprites/enemy_new.png
   ```
3. **Seamless `2×2` Tile Processing (`process-tile-2x2`):**
   Detrends top-to-bottom illumination gradients, harmonizes variants `(1,0)`, `(0,1)`, `(1,1)` to `(0,0)`, and locks a `4px` seamless border (`256×256` per plate -> `512×512` `2×2` atlas for `4×` HD `64px` cells):
   ```powershell
   python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py process-tile-2x2 raw_tiles.png -o assets/tiles/new_floor_tile.png --tile-size 256 --border 4
   ```
   - Keep `TileMapLayer` floor plates at `1 plate = 1 world cell (64px)`.
   - For vertical walls/parapets (e.g., S5 Bridge), verify `TileData.transpose` does NOT rotate an already-vertical tile 90° sideways.
4. **Verify / Enforce Mipmaps & RGBA Mode (`ensure-import`):**
   ```powershell
   python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py ensure-import assets --recursive --fix
   ```
   Ensures every PNG `>= 64px` is non-indexed RGB/RGBA and has `mipmaps/generate=true` in its `.png.import`.

## Step 5: Godot Integration & Sam-Relative Scaling
- Set `texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`texture_filter = 4` in `.tscn`) on all HD sprites, tilemaps, pickups, and UI icons/backgrounds.
- Auto-scale world pickups/projectiles (`target_px / max_dim`) so upgrading PNG resolution never bloats in-game size.
- Scale new obstacles/vehicles relative to Sam (`112px` cell / `~82px` standing) using `_create_landmark_obstacle(..., visual_scale_mult)` and appropriate `ContactShadow` size.
- Ensure every new asset in `res://assets/` has a `.import` sidecar AND a literal `"res://assets/..."` reference in a non-test `.gd`/`.tscn`/`.tres`/`.cfg`/`.gdshader` file (`test_t2_f8_04`).
- Update `assets/ASSET_MANIFEST.md` and verify any test contracts asserting exact asset pixel dimensions (e.g., `test_t1_m1_prologue_components.gd`).

## Step 6: Import, Automated Tests & Live Visual QA Gate
1. Run the portable verification gate from the project root:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\tools\collab\verify_project.ps1
   ```
   (On fresh checkouts lacking `.godot/imported/`, `verify_project.ps1` / `chronicles_collab.py` runs double-pass `Godot --headless --path . --import --quit`, verifies `window/stretch/aspect="keep"` survives in `project.godot`, runs `res://tests/run_parse_check.gd`, and runs GUT sequentially with `concurrency: 1`.)
2. Capture live native windowed screenshots framing every new asset **side-by-side with Sam** (disable `camera.position_smoothing_enabled` and call `force_update_scroll()` when snapping camera positions in capture scripts).
3. Inspect live screenshots (or delegate to a read-only QA subagent returning text-only findings) and fix any visual, halo, orientation, or scale defect until all shots pass cleanly.
