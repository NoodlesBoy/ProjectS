# CHRONICLES OF S — Tài Liệu Bàn Giao Kỹ Thuật & Vận Hành

Tài liệu này cung cấp đầy đủ hướng dẫn vận hành, cấu trúc dự án, danh mục tài nguyên/placeholder, nội dung đề xuất chưa chốt, số liệu kiểm thử & hiệu năng thực tế, và **báo cáo trạng thái 5 phần** cho bản bàn giao Giai đoạn 1–2 của **CHRONICLES OF S**.

---

## 1. Hướng dẫn Import, Chạy, Kiểm thử, Benchmark & Export Windows `.exe`

### Môi trường chuẩn
- **Engine**: Godot `4.7.2.stable` (`C:\Users\Noodles\Desktop\Godot.exe`, bản `4.7.2.stable.official.ed1daf0bf`).
- **Renderer**: `gl_compatibility` (`1280x720`, `canvas_items`, `expand`, texture filter `Nearest`).
- **Export Templates**: Đã cài tại `%APPDATA%\Godot\export_templates\4.7.2.stable\`.

### 1.1. Import sạch (Clean Checkout)
```powershell
C:\Users\Noodles\Desktop\Godot.exe --headless --path "c:\Users\Noodles\Desktop\Vampire\chronicles_of_s" --import --quit
```
- **Lưu ý lần chạy đầu khi chưa có `.godot/imported/`**: Trong lượt `--import` đầu tiên trên một bản clean checkout (chưa có `.godot/`), Godot 4.7.2 khởi tạo `gui/theme/custom` (`res://ui/theme/game_theme.tres`) trước bước `reimport`, nên ghi 1 chuỗi lỗi `initialize_theme` cho `Inter-Regular.otf` vào log trước khi tự sinh toàn bộ `.godot/imported/` và thoát với mã `0`. Sau lần chạy đầu này, chạy lại `--import --quit`, `--check-only --quit`, và `res://tests/run_parse_check.gd` đều đạt `0` lỗi.

### 1.2. Chạy game trong Editor / CLI
- **Godot Editor**: Mở Godot `4.7.2.stable` → *Import* → chọn `project.godot` → nhấn **F5**.
- **CLI (cửa sổ `1280x720`)**:
```powershell
C:\Users\Noodles\Desktop\Godot.exe --path "c:\Users\Noodles\Desktop\Vampire\chronicles_of_s" --windowed --resolution 1280x720
```

### 1.3. Chạy bộ kiểm thử tự động (`tests/run_e2e.ps1`)
```powershell
powershell -ExecutionPolicy Bypass -File "c:\Users\Noodles\Desktop\Vampire\chronicles_of_s\tests\run_e2e.ps1"
```
- **Bước A (`--import`)**: Đồng bộ cache/UID.
- **Bước B (`tests/run_parse_check.gd`)**: Kiểm tra nạp & parse toàn bộ `62/62` script `.gd`.
- **Bước C (`GUT 9.7.1`)**: Chạy toàn bộ `228` ca kiểm thử thuộc Tiers 1–5 và Contracts (`res://addons/gut/gut_cmdln.gd`).
- **Cô lập dữ liệu lưu**: Toàn bộ test bật `SaveManager.use_debug_save = true` (`user://chronicles_of_s_debug_save.json`), snapshot và khôi phục `settings`, tuyệt đối **không đụng** file save thật của người chơi.

### 1.4. Chạy Benchmark hiệu năng
```powershell
C:\Users\Noodles\Desktop\Godot.exe --path "c:\Users\Noodles\Desktop\Vampire\chronicles_of_s" --windowed --resolution 1280x720 --verbose res://systems/debug/bench_runner.tscn -- --mode=all --duration=8.0 --warmup=30
```
- Cho phép chạy từng chế độ riêng qua `--mode=s1_normal`, `--mode=s2_normal`, hoặc `--mode=stress_500`.
- Kết quả JSON được ghi vào `res://.agent_out/bench/bench_report.json`.

### 1.5. Export & Kiểm chứng Windows `.exe`
```powershell
C:\Users\Noodles\Desktop\Godot.exe --headless --path "c:\Users\Noodles\Desktop\Vampire\chronicles_of_s" --export-release "Windows Desktop" builds/windows/ChroniclesOfS.exe
```
- Preset `"Windows Desktop"` trong `export_presets.cfg` dùng `exclude_filter="tests/*, addons/gut/*, addons/agentkit/*, .agent_out/*, builds/*"`.
- Chạy kiểm tra nhanh runtime của `.exe`:
```powershell
.\builds\windows\ChroniclesOfS.exe --verbose --quit
```

### 1.6. Vị trí file lưu (`user://`)
Trên Windows, thư mục `user://` trỏ tới `%APPDATA%\Godot\app_userdata\Chronicles of S\`:
- **Save tiến trình thật**: `chronicles_of_s_save.json` (`SAVE_VERSION = 1`).
- **Save debug / test**: `chronicles_of_s_debug_save.json` (tách biệt hoàn toàn khỏi save thật).
- **Cài đặt âm thanh & tiếp cận**: `chronicles_of_s_settings.json`.

---

## 2. Sơ đồ thư mục dự án & Kiến trúc sẵn sàng mở rộng Web/Mobile

```text
chronicles_of_s/
├── project.godot                  # Cấu hình Godot 4.7.2, InputMap, Autoloads, 7 lớp va chạm 2D
├── export_presets.cfg             # Preset export "Windows Desktop" (loại trừ tests/gut/agent_out/builds)
├── default_bus_layout.tres        # Audio buses: Master, Music (-4 dB), SFX (0 dB), UI (-2 dB)
├── .gitignore                     # Bỏ qua .godot/, builds/, .agent_out/, .forge/, *.exe, *.pck
├── README.md                      # Hướng dẫn nhanh tiếng Việt
├── actors/
│   ├── sam/                       # SamPlayer (CharacterBody2D, Camera2D, CrowbarWeapon)
│   ├── enemies/                   # EnemyBase (chaser, runner, heavy, ranged; hỗ trợ ObjectPool)
│   └── bosses/                    # NeoBoss (COMBAT -> PACIFIED_DIALOGUE -> FRIENDLY_IDLE) & NeoSlashWave
├── combat/
│   ├── weapons/                   # CrowbarWeapon (Xà Beng bảo trì tự động)
│   ├── projectiles/               # EnemyProjectile (hỗ trợ ObjectPool)
│   └── effects/                   # DamageNumber, HitSpark (hỗ trợ ObjectPool)
├── data/
│   ├── resources/                 # 8 Custom Resource scripts (Generation, Mission, Permanent/RunUpgrade, Weapon, Enemy, Wave, Dialogue)
│   ├── generations/               # 17 file .tres (gen_01_s1.tres .. gen_10_s10.tres, gen_11_s20.tres .. gen_17_s26.tres)
│   ├── missions/                  # s1.tres, s2.tres
│   ├── upgrades/                  # 17 perm_s*.tres + 9 run_upg_*.tres
│   ├── weapons/                   # weapon_crowbar.tres + 3 vũ khí khóa cốt truyện (S-Beam, S-Pen, Drone AI)
│   ├── enemies/                   # 4 EnemyData .tres cho chặng R&D Center
│   ├── waves/                     # s1_wave_1..3.tres & s2_wave_1..3.tres
│   └── dialogue/                  # dlg_neo_post_battle.tres (canon R2) & dlg_s1_kcc_intro.tres (proposal)
├── missions/                      # MissionControllerBase, S1RdCenterMission, S2RdCenterMission (.gd/.tscn)
├── world/                         # AmoledAntenna, S2SlimGreaves, ExitHallGate, XpGem (.gd/.tscn)
├── shaders/                       # world_color_amoled.gdshader (đơn sắc -> màu), hit_flash.gdshader
├── systems/
│   ├── save/save_manager.gd       # Autoload SaveManager (FileAccess JSON, SAVE_VERSION, corruption fallback)
│   ├── campaign/                  # Autoload CampaignProgress, SceneRouter + static CampaignCatalog
│   ├── run/                       # RunState, StatCalculator, ObjectPool, SpatialGrid
│   ├── audio/audio_manager.gd     # Autoload AudioManager (polyphony cap, XP throttle, BGM/SFX fallback)
│   └── debug/bench_runner.*       # Harness đo hiệu năng windowed (S1, S2, 500 địch)
├── ui/
│   ├── menus/                     # main_menu, mission_select, sam_profile, settings_menu (.gd/.tscn)
│   ├── hud/                       # game_hud, level_up_modal, permanent_upgrade_modal, pause_menu, result_screen
│   ├── dialogue/                  # dialogue_box (.gd/.tscn) — pause gameplay, chân dung, cho phép bỏ qua khi đã xem
│   └── theme/                     # game_theme.tres, vietnamese_font.tres
├── assets/
│   ├── ASSET_MANIFEST.md          # Nhật ký tài nguyên & QA chi tiết (36 PNG + 6 WAV)
│   ├── sprites/                   # Nhân vật, địch, đạn, ngọc XP, vật phẩm mốc, cổng Sảnh Thoát, prop R&D
│   ├── tiles/                     # Tile sàn & tường R&D + Sảnh Thoát (64x64 seamless)
│   ├── icons/                     # app_icon.png + 11 icon nâng cấp
│   ├── audio/                     # 3 BGM WAV (có RIFF smpl loop) + 3 Neo SFX WAV
│   └── fonts/                     # Inter-Regular.otf + OFL-Inter-LICENSE.txt
├── docs/                          # HANDOVER.md, CAMPAIGN_17.md, RESOURCE_GUIDE.md, ARCHITECTURE.md, GDD.md
├── tests/                         # Bộ kiểm thử E2E Tiers 1–5 + Contracts + run_e2e.ps1
└── addons/gut/                    # GUT 9.7.1 (chỉ dùng cho test, bị loại khỏi .pck khi export)
```

### Tính sẵn sàng mở rộng lên Web / Mobile
1. **Renderer `gl_compatibility`**: `project.godot` đặt cả `rendering_method` và `rendering_method.mobile` là `"gl_compatibility"` để dùng chung một pipeline đồ họa nhẹ trên Windows, WebGL2 và Android/iOS.
2. **Điều khiển qua `InputMap`**: Toàn bộ hành động (`move_up`, `move_down`, `move_left`, `move_right`, `pause_game`, `choose_1..3`, `confirm`) đi qua `InputMap` (không rải keycode cứng trong gameplay), dễ gắn thêm gamepad hoặc joystick ảo cảm ứng.
3. **Nạp dữ liệu an toàn cho `.pck` / Web**: `CampaignCatalog` dùng danh sách hằng `res://...` tường minh thay vì quét thư mục lúc chạy (`DirAccess`), không gặp lỗi mất file khi xuất ra `.pck` hoặc `.wasm`.
4. **Tối ưu hiệu năng & bộ nhớ**: `ObjectPool` tái sử dụng toàn bộ địch, ngọc XP, đạn địch, số sát thương và tia lửa; `SpatialGrid` truy vấn lân cận `O(1)` cho Xà Beng và nam châm hút XP; `AudioManager` giới hạn tối đa 8 SFX + 2 UI phát đồng thời.
5. **Tỷ lệ khung hình & Font scale**: Viewport `1280x720` chế độ `canvas_items` / `expand` kết hợp tùy chọn `font_scale` (`90%`, `100%`, `115%`) giúp mở rộng sang màn hình tỉ lệ khác hoặc thiết bị cầm tay thuận tiện.

---

## 3. Danh sách Placeholder & Nguồn gốc Tài nguyên Art / Audio

Tổng hợp trung thực từ `res://assets/ASSET_MANIFEST.md` và cấu hình dự án:

### 3.1. Tài nguyên Hình ảnh (`36` file PNG `RGBA`)
- **9 asset sinh từ Forge (`local:codex-cli` / `codex-image_gen`)**:
  - `assets/sprites/sam_master.png` (`256x256`, bản gốc Sam giữ nguyên SHA-256 `A97B8AC7...`), `assets/sprites/sam_sheet.png` (`128x64`, lưới `4x2` ô `32x32`),
  - `assets/sprites/neo_master.png` (`256x256`), `assets/sprites/neo_portrait.png` (`256x256`), `assets/sprites/neo_sheet.png` (`192x144`, lưới `4x3` ô `48x48`), `assets/sprites/neo_slash_wave.png` (`64x64`),
  - `assets/sprites/kcc_portrait.png` (`256x256`), `assets/sprites/item_greaves_s2.png` (`48x48`), `assets/sprites/exit_gate.png` (`128x64`, lưới `2x1` ô `64x64`).
- **1 asset Hybrid (Forge glyph + khung code-drawn)**:
  - `assets/icons/upg_s2_slim.png` (`32x32`).
- **26 asset Code-drawn PixelSpec (`art_source: "code"`, không qua model ảnh)**:
  - **Tile môi trường** (4): `assets/tiles/rd_floor_tile.png`, `rd_wall_tile.png`, `rd_exit_floor_tile.png`, `rd_exit_wall_tile.png` (riêng 2 tile Sảnh Thoát được vẽ code-drawn để đạt đường nối 0.0px sau khi bản sinh từ Forge bị lỗi seam khi kiểm tra `extract_terrain_tiles.py`).
  - **Địch, đạn & VFX** (6): `enemy_chaser.png`, `enemy_runner.png`, `enemy_heavy.png`, `enemy_turret.png`, `enemy_bullet.png`, `crowbar_slash.png`.
  - **Vật phẩm, ngọc & đạo cụ R&D** (5): `xp_gem_small.png`, `xp_gem_large.png`, `antenna_amoled.png`, `rd_console_prop.png`, `rd_pillar_prop.png`.
  - **Icon** (11): `app_icon.png` + 10 icon nâng cấp (`upg_damage`, `upg_speed`, `upg_arc`, `upg_multi`, `upg_cleave`, `upg_execute`, `upg_armor`, `upg_magnet`, `upg_regen`, `upg_amoled`).
- **Fallback hình học trong script**: Các actor/prop (`SamPlayer`, `EnemyBase`, `NeoBoss`, `AmoledAntenna`, `S2SlimGreaves`, `ExitHallGate`) đều có nhánh `FallbackVisual` dự phòng, nhưng ở bản chạy chuẩn các sprite PNG đều nạp thành công nên `FallbackVisual` được ẩn.

### 3.2. Tài nguyên Âm thanh & Font & Icon `.exe`
- **6 file WAV (`assets/audio/*.wav`)**: Sinh tổng hợp PCM 16-bit mono (`bgm_menu.wav`, `bgm_combat_rd.wav`, `bgm_boss_neo.wav` có chunk RIFF `smpl` loop; `neo_telegraph.wav`, `neo_dash.wav`, `neo_pacify.wav`).
- **14 SFX tổng hợp trực tiếp trong code (`AudioManager`)**: Các khóa `crowbar_swing`, `crowbar_hit` (`enemy_hit`), `electric_cleave`, `enemy_die`, `player_hurt` (`player_hit`), `enemy_shoot`, `xp_pickup`, `level_up`, `permanent_unlock` (`perm_upgrade`), `beacon_alert`, `ui_click`, `ui_hover`, `victory`, `defeat` hiện dùng bộ tổng hợp sóng PCM trong `systems/audio/audio_manager.gd` làm fallback vì chưa có file `.ogg`/`.wav` thu sẵn đặt trong `assets/audio/`.
- **Font tiếng Việt**: `assets/fonts/Inter-Regular.otf` (giấy phép OFL trong `OFL-Inter-LICENSE.txt`) kết hợp chuỗi `SystemFont` fallback (`Segoe UI`, `Noto Sans`, `DejaVu Sans`, `Arial`) trong `ui/theme/vietnamese_font.tres`.
- **Icon ứng dụng Windows `.exe`**: Trong `export_presets.cfg`, `application/icon=""` (chưa gắn file `.ico` cho binary `.exe`; biểu tượng `res://assets/icons/app_icon.png` đang gắn ở `project.godot` cho cửa sổ runtime).
- **Nghệ thuật S3–S26**: Chưa có sprite, tilemap, VFX hay âm thanh cho các vùng từ Bãi biển Đà Nẵng (S3) đến Hang ổ iPhone (S26) cũng như vũ khí *Gươm S-Beam*, *Súng S-Pen*, *Drone Galaxy AI*.

---

## 4. Danh sách Nội dung Đề xuất & Thông số Tạm chưa chốt

| Hạng mục | Vị trí file | Trạng thái hiện tại | Ghi chú |
|---|---|---|---|
| **Thoại mở đầu S1 của Kiên Cún Con** | `data/dialogue/dlg_s1_kcc_intro.tres` | `is_canon = false`, `"is_proposal": true` | Thoại ngắn giải thích ngữ cảnh thu hồi Ăng-ten Super AMOLED; cần duyệt hoặc thay bằng kịch bản chính thức |
| **Tên & chỉ số 4 loại địch R&D** | `data/enemies/*.tres` | `is_prototype_proposal = true` | `Drone Bảo Trì Lỗi`, `Mạch Xung Nhanh`, `Khung Thử Nghiệm Nặng`, `Đầu Dò Bắn Tia` là đề xuất prototype |
| **Chỉ số Sam & Xà Beng bảo trì** | `systems/run/stat_calculator.gd`, `data/weapons/weapon_crowbar.tres` | Mặc định prototype | HP `100`, Speed `185`, Pickup `72`; Xà Beng Damage `22`, CD `0.95s`, Range `78`, Arc `115°`, Knockback `210` |
| **Thời lượng & nhịp wave S1 / S2** | `data/missions/s1.tres`, `s2.tres`, `data/waves/*.tres` | Mặc định prototype | S1: `105s` (Ăng-ten ở `45s` hoặc `30` kills); S2: `75s` (Giáp chân ở `24s` hoặc `24` kills, sau đó Boss Neo) |
| **9 nâng cấp tạm trong lượt & công thức XP** | `data/upgrades/run_upg_*.tres`, `systems/run/run_state.gd` | Mặc định prototype | 9 thẻ build Xà Beng + Giáp + Hút XP + Tự sửa; công thức XP `30 + (lvl-1)*22 + int((lvl-1)^1.35 * 6)` |
| **Thông số Boss Neo** | `actors/bosses/neo_boss.gd` | Mặc định prototype | `max_hp=420`, `contact=12`, `dash=18`, `wave=15`, tốc độ `115`/`540` |
| **Giá trị chỉ số `perm_s2`..`perm_s26`** | `data/upgrades/perm_s*.tres` | Tạm đề xuất | Ví dụ `perm_s2_slim_design` dùng `move_speed_pct = 0.12`; S4–S10, S20–S26 chỉ mang giá trị tạm giữ chỗ |
| **Vật phẩm chưa chốt (S6, S20, S23)** | `data/generations/gen_06_s6.tres`, `gen_11_s20.tres`, `gen_14_s23.tres` | `suggested_item = "Chưa chốt"`, `is_item_canon = false` | Đã chốt tính năng nâng cấp, chưa chốt tên vật phẩm thu hồi |
| **Hiệu quả S22 & cơ chế S26** | `perm_s22_armor_combo.tres`, `perm_s26_privacy_display.tres` | Chưa chốt | S22 chưa chốt hiệu quả chiến đấu của combo bắn; S26 chưa chốt điều kiện, thời lượng và hồi chiêu vô hiệu sát thương |
| **Thông số 3 vũ khí mở khóa sau** | `data/weapons/weapon_s_beam.tres`, `weapon_s_pen.tres`, `weapon_galaxy_ai_drone.tres` | `is_prototype_proposal = true` | Chỉ dùng để giữ khóa dữ liệu (`perm_s3_s_beam`, `perm_s21_s_pen`, `perm_s24_galaxy_ai_drone`) |

---

## 5. Kết quả Kiểm thử & Hiệu năng Thực tế

Tất cả số liệu dưới đây được ghi nhận trực tiếp từ các lượt chạy thật trên phần cứng kiểm chứng:

### 5.1. Kiểm thử Clean Checkout, Parse Check & E2E Headless
- **Clean-checkout import (`AC-Tech-1`)**: Chạy trên bản sao sạch loại bỏ `.godot/`, `builds/`, `.agent_out/`:
  - `--import --quit` lần 1: `exit=0` (sinh `.godot/imported/`, chỉ có cảnh báo boot theme trước `reimport` lần đầu); lần 2 `--import --quit`: `exit=0`, `0` lỗi.
  - `--check-only --quit`: `exit=0`, `0` lỗi, `0` cảnh báo.
  - `res://tests/run_parse_check.gd`: `exit=0`, **`62/62` script `.gd` PASS** (`failed=0`).
- **Bộ E2E tự động (`tests/run_e2e.ps1`, GUT 9.7.1)**:
  - `[Step A] --import`: `exit=0`, `errors=0`.
  - `[Step B] parse_check`: `exit=0`, `total=62`, `failed=0`, `log_errors=0`.
  - `[Step C] GUT Tiers 1–5 + Contracts`: **`Total=228`, `PASS=228`, `FAIL=0`, `PENDING_M3=0`, `PENDING_M4=0`, `OtherSkipped=0`, `0` leak** (`E2E_STATUS: PASS`).

### 5.2. Kiểm chứng Native Windowed Gameplay & Giao diện Tiếng Việt (`AC-Play-1`, `AC-Play-2`)
- Chạy Godot `4.7.2.stable` chế độ cửa sổ thực **`1280x720`**, `gl_compatibility`, Windows WASAPI:
  - Chụp và kiểm tra trực quan **`16/16` ảnh màn hình** trong `.agent_out/screenshots/` (`01_main_menu.png` .. `16_settings_scale_115.png`): Menu chính, Chọn màn 17 thế hệ, S1 đơn sắc trước AMOLED, modal Super AMOLED (*Vĩnh viễn*), S1 có màu sau AMOLED, Thăng cấp (*Trong lượt hiện tại*), Tạm dừng (kích hoạt từ `auto_pause_on_focus_loss`), S2 + Giáp chân, Boss Neo chiến đấu, Boss Neo HP=0 hội thoại R2 nguyên văn + chân dung, Sảnh Thoát mở & Neo `FRIENDLY_IDLE`, Màn hình Kết quả mở khóa S3, Hồ sơ Sam (`sam_master.png`), và Cài đặt ở 3 cỡ chữ `0.9` / `1.0` / `1.15`.
  - **Lỗi phát hiện & đã sửa trong Phase 2.3**: Sửa `ui/hud/game_hud.gd` để `BeaconIndicator` tính `min_y` động theo `Root/TopMargin` (`>= 148.0`), loại bỏ lỗi đè chữ mục tiêu khi mũi tên chỉ hướng bắc. Kiểm tra lại đạt **`66/66` assertion** trên probe windowed (`0` stderr) và **`228/228` E2E PASS**.

### 5.3. Đo hiệu năng thực tế trên Godot Native (`bench_runner.tscn`)
- **Thiết bị & Môi trường đo**:
  - **CPU**: `13th Gen Intel(R) Core(TM) i7-13650HX` (20 luồng)
  - **GPU**: `NVIDIA GeForce RTX 4060 Laptop GPU` (OpenGL `3.3.0 NVIDIA 621.01 - Compatibility`)
  - **OS / Driver**: `Windows` (`is_headless = false`, cửa sổ `1280x720`, `gl_compatibility`, bật VSync ~60 Hz)
  - **Cấu hình**: `duration = 8.0s`, `warmup = 30 frames`, `480` frame đo mỗi kịch bản.

| Chỉ số đo (từ `.agent_out/bench/bench_report.json`) | `s1_normal` | `s2_normal` | `stress_500` (500 địch + 150 XP gem) |
|---|---|---|---|
| Số địch hoạt động (`min / mean / max`) | `6 / 22.20 / 29` | `7 / 21.03 / 28` | `408 / 498.01 / 500` |
| **FPS trung bình (VSync 60 Hz)** | **`59.95`** | **`59.95`** | **`59.94`** |
| Thời gian frame (`mean / p50 / p95 / max` ms) | `16.681 / 16.683 / 17.047 / 30.764` | `16.681 / 16.678 / 16.946 / 30.235` | `16.683 / 16.649 / 22.951 / 33.725` |
| `render_cpu_ms` (`mean / p95`) | `0.567 / 0.760` ms | `0.566 / 0.717` ms | `1.709 / 2.149` ms |
| `render_gpu_ms` (`mean / p95`) | `1.622 / 2.628` ms | `1.843 / 2.657` ms | `1.498 / 2.081` ms |
| Draw calls (`mean / max`) | `38.67 / 93` | `59.50 / 100` | `460.67 / 639` |
| `physics2d_active_max` / `node_count_max` | `30 / 426` | `29 / 413` | `501 / 3896` |
| Tái sử dụng `ObjectPool` (`enemy`) | `100.0%` (`34/34`) | `100.0%` (`34/34`) | `100.0%` (`1453/1453`, peak `500`) |
| `orphan_count_after_cleanup` / cuối phiên | `0` / `0` | `0` / `0` | `0` / `0` |

> **Ghi chú**: Vì chạy windowed có VSync ~60 Hz, `mean_fps` chạm ngưỡng tần số quét (`59.94–59.95` FPS); chi phí render thực tế thể hiện qua `render_cpu_ms_p95 <= 2.149 ms` và `render_gpu_ms_p95 <= 2.657 ms` ngay cả khi tải 500 địch hoạt động đồng thời.

### 5.4. Đóng gói & Chạy kiểm chứng Windows `.exe` (`AC-Perf-2`, đã đồng bộ lại sau sửa `game_hud.gd`)
- **Lệnh export**: `Godot.exe --headless --path ... --export-release "Windows Desktop" builds/windows/ChroniclesOfS.exe` → `exit=0`, `0` lỗi/cảnh báo.
- **Kích thước file xuất**:
  - `builds/windows/ChroniclesOfS.exe`: **`109,159,424` bytes** (`104.10 MiB`)
  - `builds/windows/ChroniclesOfS.pck`: **`1,693,220` bytes** (`1.61 MiB`)
- **Kiểm tra `.pck` trực tiếp (`GDPC` v4, Godot `4.7.2`, `354` mục đóng gói)**:
  - Loại trừ `0` mục đối với `tests/`, `addons/gut/`, `addons/agentkit/`, `.agent_out/`, `builds/`.
  - Bao gồm đầy đủ `project.binary`, `.godot/uid_cache.bin`, `.godot/global_script_class_cache.cfg`, `ui/hud/game_hud.gdc` (bản mới nhất), `s1_rd_center.tscn.remap`, `s2_rd_center.tscn.remap`, `neo_boss.tscn.remap`, dữ liệu `.tres.remap`, sprite và audio.
- **Chạy kiểm chứng thực tế**:
  - `ChroniclesOfS.exe --verbose --quit`: `exit=0`, `0` lỗi.
  - Chạy cửa sổ Windows trực tiếp: cửa sổ `'Chronicles of S'` (`hwnd=985726`) hiển thị và phản hồi bình thường, đóng sạch khi nhận `WM_CLOSE` (`exit=0`), và dữ liệu `user://` đã được khôi phục nguyên trạng.

---

## 6. Báo cáo Trạng thái Bàn giao (5 Phần Bắt buộc)

### 1) Đã triển khai & đã kiểm tra
- Dự án Godot `4.7.2` độc lập (`gl_compatibility`, `1280x720`, `.gitignore` sạch), qua clean-checkout `--import`, `--check-only`, và `62/62` script parse check.
- Nền dữ liệu `Custom Resource` (`8` lớp, ID ổn định) cho đủ **17 thế hệ** (`01. S1`–`10. S10`, `11. S20`–`17. S26`, không S11–S19) qua 6 vùng và khóa vũ khí S3/S21/S24.
- Tách bạch `CampaignProgress` vs `RunState`, `SaveManager` JSON có `SAVE_VERSION = 1`, xử lý file lỗi và tách riêng `user://chronicles_of_s_debug_save.json`; pipeline chỉ số `StatCalculator` tính lại từ gốc (`Base -> Permanent -> Run -> Temp`).
- Trọn vẹn **Giai đoạn 1 (S1)**: Đơn sắc trước Super AMOLED vẫn rõ nhận diện → thu hồi *Ăng-ten Super AMOLED* → mở khóa nâng cấp vĩnh viễn + shader chuyển màu mượt → hoàn thành S1 mở khóa S2.
- Trọn vẹn **Giai đoạn 2 (S2 + Boss Neo + Sảnh Thoát)**: Thu hồi *Giáp chân* (*Thiết kế mỏng* +12% tốc độ chạy) → chiến đấu Boss Neo có telegraph → HP=0 dừng chiến, dọn sạch đạn/bẫy/địch phụ, không giết/xóa Neo, phát **nguyên văn 3 câu thoại R2**, chuyển `FRIENDLY_IDLE`, mở `ExitHallGate` và ghi nhận hoàn thành lũy đẳng (kể cả khi bỏ qua hội thoại).
- Toàn bộ giao diện tiếng Việt đầy đủ dấu (`Inter-Regular.otf` + `SystemFont` fallback), không có nút giả: Menu chính (có xác nhận ghi đè Chơi mới), Chọn màn 17 thế hệ, Hồ sơ Sam (`sam_master.png`), HUD, Thăng cấp (*Trong lượt hiện tại*), Nâng cấp vĩnh viễn (*Vĩnh viễn*), Tạm dừng, Kết quả, Hội thoại, Cài đặt (4 audio bus `Master`/`Music`/`SFX`/`UI`, hiện số sát thương, giảm chớp sáng, giảm rung, cỡ chữ `90%`/`100%`/`115%`, tự động pause khi mất focus).
- `ObjectPool` + `SpatialGrid` chịu tải **500 địch** cùng lúc (`59.94` FPS trên RTX 4060 Laptop GPU, `0` orphan), `228/228` E2E tests PASS, và đóng gói + chạy thử thành công `ChroniclesOfS.exe` trên Windows.

### 2) Chưa kiểm tra native
- **GPU tích hợp / máy cấu hình thấp** (ví dụ Intel UHD / Vega iGPU không có GPU rời RTX 4060).
- **Trình duyệt Web (HTML5 / WebGL2)** và **Mobile (Android APK/AAB, iOS Xcode)** — mới chuẩn bị kiến trúc `gl_compatibility`, `InputMap`, `Catalog` tĩnh, chưa export hay chạy thử trên trình duyệt/điện thoại thật.
- **Các độ phân giải & tỉ lệ màn hình khác `1280x720`** (như `1920x1080`, màn hình ultrawide 21:9 hoặc tỉ lệ dọc trên mobile).
- **Chơi liên tục thời gian thực từ đầu đến cuối bằng tay người không tua timer** cho toàn bộ 105s S1 + 75s S2 (phiên kiểm thử windowed tự động đã xác thực gameplay thật nhưng có điều hướng Sam và tua `elapsed_time` để gom toàn bộ vòng chơi vào 1 phiên tự động).

### 3) Đang dùng tạm
- Lời thoại mở đầu S1 của Kiên Cún Con (`dlg_s1_kcc_intro.tres`, `is_canon = false`).
- Tên và thông số 4 loại địch R&D Center (`data/enemies/*.tres`), 9 nâng cấp trong lượt (`run_upg_*.tres`), công thức XP, thời lượng `105s`/`75s`, chỉ số nền Sam & Xà Beng bảo trì, thông số Boss Neo, và giá trị `+12%` tốc độ của *Thiết kế mỏng* (`perm_s2_slim_design.tres`).
- Các chỉ số tạm giữ chỗ trong `perm_s4`..`perm_s26` và thông số tạm của `weapon_s_beam`, `weapon_s_pen`, `weapon_galaxy_ai_drone`.
- 26/36 file ảnh code-drawn PixelSpec (bao gồm địch, ngọc XP, tile sàn/tường, icon nâng cấp) và 14 SFX tổng hợp in-memory trong `AudioManager` (chỉ có 9 sprite/portrait Forge + 1 hybrid + 6 file WAV trên đĩa).
- `export_presets.cfg` đang để trống `application/icon=""` (chưa gắn file `.ico` cho binary `.exe`).

### 4) Chưa triển khai
- Gameplay, bản đồ, wave địch, tương tác và boss cho **15 màn còn lại từ `03. S3` đến `17. S26`** qua 5 vùng bối cảnh (Bãi biển/Đà Nẵng, Miền Tây, Chợ điện tử, Thành phố về đêm, Hang ổ của iPhone).
- Hành vi chiến đấu thực tế và hiệu ứng của các vũ khí/kỹ năng mở khóa sau: **Gươm S-Beam** (S3), **Súng S-Pen** (S21), **Drone Galaxy AI** (S24), mở rộng góc nhìn camera S8, nhìn trong map tối S23, đổi thiết kế giáp & combo bắn S22, khiên S25, lớp phủ vô hiệu sát thương S26.
- Intro mở đầu toàn chiến dịch, nguyên nhân biến cố và kết thúc toàn game (*Ending*).
- Hỗ trợ cảm ứng (joystick ảo), key rebinding trên UI cho người chơi tự đổi phím, và bộ preset export Web/Android/iOS.

### 5) Cần chủ dự án quyết định
1. **Chốt vật phẩm thu hồi** cho các thế hệ đang ghi *"Chưa chốt"*: **S6** (Màn hình cong), **S20** (120Hz), và **S23** (Chiến thần bóng đêm + 200MP).
2. **Chốt cơ chế & thông số chi tiết**: hiệu quả chiến đấu của **S22** (*Thay giáp, combo bắn*); điều kiện kích hoạt, thời lượng và thời gian hồi chiêu của **S26** (*Privacy Display — vô hiệu sát thương*).
3. **Duyệt hoặc thay thế** lời thoại mở đầu S1 của Kiên Cún Con (`dlg_s1_kcc_intro.tres`), tên/nguồn gốc chính thức của các loại địch tại Viện Nghiên Cứu Hà Nội, và mức cân bằng chính thức cho S1/S2/Neo (`105s`/`75s`, `+12%` tốc độ của *Giáp chân*).
4. **Quyết định thiết kế hệ thống build cho giai đoạn S3+**: số lượng ô vũ khí/passive tối đa trong lượt (nếu có giới hạn) và độ dài chuẩn của mỗi màn cho chiến dịch thương mại.
5. **Quyết định nâng cấp tài nguyên Art/Audio**: có giữ phong cách PixelSpec hiện tại cho địch/icon hay thay thế toàn bộ bằng đợt sản xuất Forge mới cùng nhạc/SFX thu âm riêng và file `.ico` cho bản phân phối Windows.
