---
name: chronicles-audio-pipeline
description: >-
  Audio bus layout, BGM track registration/looping, SFX pooling/throttling,
  format/import sidecars, and AudioServer shutdown safety for Chronicles of S.
  Activate whenever adding, replacing, or tuning BGM tracks, SFX clips, or
  AudioManager playback logic.
---

# Chronicles of S — Audio Pipeline

Follow `.agents/rules/00-chronicles-core.md` and `.agents/rules/10-collab-boundaries.md` before modifying audio files or `systems/audio/audio_manager.gd`.

## 1. Locked 4-Bus Layout (`default_bus_layout.tres`)
`default_bus_layout.tres` is **Zone C Protected Core** and defines exactly 4 buses:
- `Master` (index 0)
- `Music` (`-4.0 dB` -> `Master`)
- `SFX` (`0.0 dB` -> `Master`)
- `UI` (`-2.0 dB` -> `Master`)

Never rename, reorder, or delete these buses (`test_t1_15_01` asserts all 4 bus indices exist).

## 2. `AudioManager` (`systems/audio/audio_manager.gd`) Contracts
- **BGM Tracks (`BGM_TRACK_PATHS` — 10 canonical keys):**
  `menu`, `combat_rd`, `boss_neo`, `combat_danang`, `boss_danang`, `combat_mekong`, `combat_market`, `combat_night_city`, `combat_ip_lair`, `boss_finale`.
  - `_resolve_bgm_stream(track_id)` checks `BGM_TRACK_PATHS[track_id]`, then auto-discovers `res://assets/audio/bgm_<track_id>.ogg` or `.wav`, and falls back to `_bgm_tracks` procedural loops.
  - `_configure_bgm_loop(stream)` sets `AudioStreamOggVorbis.loop = true` or `AudioStreamWAV.LOOP_FORWARD` across `[0, round(length * mix_rate)]` (or honors embedded RIFF `smpl` loop chunks).
- **SFX Registration & Fallback (`_load_sfx_or_fallback`):**
  - Checks candidate file paths (`res://assets/audio/sfx_<key>.ogg`, `.wav`, or `neo_*.wav`) before falling back to procedural `AudioStreamWAV` synthesis.
  - **14 Mandatory SFX Keys (`test_t1_15_02`):** `crowbar_swing`, `crowbar_hit`, `electric_cleave`, `enemy_die`, `player_hurt`, `enemy_shoot`, `xp_pickup`, `level_up`, `permanent_unlock`, `beacon_alert`, `ui_click`, `ui_hover`, `victory`, `defeat`.
  - **Additional Active Keys:** `enemy_hit`, `player_hit`, `perm_upgrade`, `neo_telegraph`, `neo_dash`, `neo_pacify`, `item_acquire_rise`, `item_evolve_pulse`, `item_acquire_fanfare`, `chest_buildup`, `chest_unlock`, `chest_reel_tick`, `chest_fanfare`, `chest_claim`, `boss_warning`, `s_pen_fire`, `drone_fire`, `parry_deflect`, `chip_restore`.
- **Polyphony & Throttling:**
  - `SFX_POOL_SIZE = 8` (round-robin voice recycling on `SFX` bus).
  - `UI_POOL_SIZE = 2` (round-robin voice recycling on `UI` bus).
  - Throttles: `XP_PICKUP_MIN_INTERVAL_MS = 45` (with pitch combo up to 10 steps within `XP_COMBO_RESET_MS = 650`), `ENEMY_DIE_MIN_INTERVAL_MS = 38`.
- **Deterministic Shutdown (`_exit_tree()`):**
  Preserve the `AudioServer.lock()` / `stop()` / `stream = null` + `AudioServer.get_time_since_last_mix()` wait loop (`OS.delay_msec(5)` up to 300ms) so headless GUT runs never leak active audio stream references on exit.

## 3. File Format, `.import` & Literal `res://assets/audio/...` Rule
- **Supported Formats:** 16-bit PCM `.wav` (22050 Hz or 44100 Hz, valid `RIFF`/`WAVE` header, non-zero byte size) or `.ogg` Vorbis (`OggS` header).
- **`.import` Sidecars:** Run Godot `--import --quit` (or `.\tools\collab\verify_project.ps1`) so every audio file under `res://assets/audio/` has a valid `.wav.import` / `.ogg.import` sidecar.
- **Literal Reference Requirement (`test_t2_f8_04`):**
  Every audio file placed under `res://assets/audio/` MUST appear as a **literal string** `"res://assets/audio/<filename>"` in `systems/audio/audio_manager.gd` (or another non-test `.gd`/`.tscn`/`.tres`). Note that `audio_manager.gd` already lists literal candidate paths in `BGM_TRACK_PATHS` and `_generate_all_clips()` — if you add a new `bgm_*.ogg` or `sfx_*.wav/.ogg` file, ensure its exact `"res://assets/audio/..."` path appears literally in `audio_manager.gd`.

## 4. Verification
Run `.\tools\collab\verify_project.ps1` and confirm `test_t1_15_01`..`04` and `test_t2_f8_04` pass with zero AudioServer errors or orphan `.import` sidecars.
