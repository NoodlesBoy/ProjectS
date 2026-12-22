# CHRONICLES OF S — Kiến Trúc Kỹ Thuật & Hợp Đồng Hệ Thống

Tài liệu này mô tả kiến trúc hiện hành của **CHRONICLES OF S** cho phạm vi bàn giao **Giai đoạn 1 (S1) + Giai đoạn 2 (S2 & Boss Neo + Sảnh Thoát)** và **nền dữ liệu 17 thế hệ** (`S1`–`S10`, `S20`–`S26`).

---

## 1. Engine & Cấu hình mục tiêu
- **Godot**: `4.7.2.stable` (GDScript, kiểu tĩnh tường minh `typed GDScript`).
- **Renderer**: `gl_compatibility` (chạy ổn định trên Windows desktop và sẵn sàng cho WebGL2 / Mobile).
- **Viewport**: `1280x720`, stretch `canvas_items` / `expand`, `default_texture_filter = 0` (`Nearest`).
- **Ngôn ngữ mặc định**: Tiếng Việt đầy đủ dấu (`Inter-Regular.otf` + `SystemFont` fallback `Segoe UI`, `Noto Sans`, `DejaVu Sans`, `Arial` trong `ui/theme/vietnamese_font.tres`; hỗ trợ `font_scale` động `0.9` / `1.0` / `1.15`).

---

## 2. Sơ đồ thư mục
```text
res://
  actors/
    sam/          # SamPlayer (CharacterBody2D, Camera2D, CrowbarWeapon)
    enemies/      # EnemyBase (chaser, runner, heavy, ranged; tích hợp ObjectPool)
    bosses/       # NeoBoss (COMBAT -> PACIFIED_DIALOGUE -> FRIENDLY_IDLE) & NeoSlashWave
  combat/
    weapons/      # CrowbarWeapon (Xà Beng bảo trì tự động)
    projectiles/  # EnemyProjectile (tích hợp ObjectPool)
    effects/      # DamageNumber, HitSpark (tích hợp ObjectPool)
  missions/       # MissionControllerBase, S1RdCenterMission, S2RdCenterMission
  world/          # AmoledAntenna, S2SlimGreaves, ExitHallGate, XpGem
  ui/
    menus/        # main_menu, mission_select (17 thế hệ), sam_profile, settings_menu
    hud/          # game_hud, level_up_modal, permanent_upgrade_modal, pause_menu, result_screen
    dialogue/     # dialogue_box (freeze gameplay, chân dung, skip giữ nguyên cập nhật trạng thái)
    theme/        # game_theme.tres, vietnamese_font.tres
  systems/
    campaign/     # CampaignProgress, SceneRouter, CampaignCatalog
    run/          # RunState, StatCalculator, ObjectPool, SpatialGrid
    save/         # SaveManager (user:// JSON + debug save tách biệt)
    audio/        # AudioManager (Master/Music/SFX/UI, polyphony cap, BGM & SFX)
    debug/        # bench_runner.gd/.tscn (S1/S2 & 500-enemy benchmark)
  data/
    resources/    # 8 Custom Resource definitions
    generations/  # 17 thế hệ: gen_01_s1.tres .. gen_17_s26.tres (không S11–S19)
    missions/     # s1.tres, s2.tres
    upgrades/     # 17 perm_s*.tres + 9 run_upg_*.tres
    weapons/      # weapon_crowbar.tres + 3 vũ khí khóa cốt truyện (S3, S21, S24)
    enemies/      # 4 EnemyData R&D Center
    waves/        # s1_wave_1..3.tres & s2_wave_1..3.tres
    dialogue/     # dlg_neo_post_battle.tres (canon R2) & dlg_s1_kcc_intro.tres (proposal)
  shaders/        # world_color_amoled.gdshader, hit_flash.gdshader
  assets/         # 36 PNG + 6 WAV + Inter-Regular.otf + ASSET_MANIFEST.md
  tests/          # Bộ kiểm thử tự động E2E (Tiers 1–5 + Contracts) & run_e2e.ps1
```

---

## 3. Hợp đồng Autoload (trong `project.godot`)
1. `SaveManager` (`res://systems/save/save_manager.gd`):
   - Đường dẫn save thật: `user://chronicles_of_s_save.json`; debug save tách biệt: `user://chronicles_of_s_debug_save.json`; cài đặt: `user://chronicles_of_s_settings.json`.
   - `SAVE_VERSION = 1`, xử lý JSON hỏng hoặc version tương lai không hợp lệ an toàn.
2. `CampaignProgress` (`res://systems/campaign/campaign_progress.gd`):
   - Chỉ lưu trạng thái chiến dịch dài hạn (`unlocked_missions`, `completed_missions`, `claimed_rewards`, `unlocked_permanent_upgrades`, `seen_dialogues`, `story_flags`, `settings`) — tách rời hoàn toàn khỏi `RunState`.
   - Chống cộng thưởng lặp theo ID ổn định (`claim_permanent_upgrade(upgrade_id, reward_event_id)`).
3. `SceneRouter` (`res://systems/campaign/scene_router.gd`):
   - Điều hướng menu (`main_menu`, `mission_select`, `sam_profile`, `settings_menu`) và các màn chơi được hỗ trợ trong bản build (`s1`, `s2`).
4. `AudioManager` (`res://systems/audio/audio_manager.gd`):
   - Điều khiển 4 audio bus (`Master`, `Music`, `SFX`, `UI`), giới hạn phát đồng thời (`8` SFX, `2` UI), throttle nhặt XP (`45 ms`), phát BGM (`menu`, `combat_rd`, `boss_neo`) và toàn bộ SFX (ưu tiên file `.ogg`/`.wav`, dự phòng tổng hợp PCM).

---

## 4. Lớp va chạm 2D (`project.godot`)
- Layer 1 (`1`): `World` (tường, chướng ngại vật)
- Layer 2 (`2`): `Player` (Sam)
- Layer 3 (`4`): `Enemy` (địch & Boss Neo khi `COMBAT`)
- Layer 4 (`8`): `PlayerAttack` (vùng quét Xà Beng)
- Layer 5 (`16`): `EnemyAttack` (đạn địch, sóng kiếm & hitbox Boss Neo)
- Layer 6 (`32`): `Pickup` (ngọc XP)
- Layer 7 (`64`): `Interactable` (Ăng-ten Super AMOLED, Giáp chân, Cổng Sảnh Thoát)

---

## 5. Pipeline tính chỉ số & Hiệu năng
- **`StatCalculator.compute(base_stats, perm_mods, run_mods, temp_mods)`**: Luôn tính lại từ gốc theo đúng thứ tự **Cơ bản → Nâng cấp vĩnh viễn → Nâng cấp trong lượt → Hiệu ứng tạm thời** để không bao giờ cộng dồn sai khi reload scene.
- **`ObjectPool` & `SpatialGrid`**: Tái sử dụng node (`EnemyBase`, `XpGem`, `EnemyProjectile`, `DamageNumber`, `HitSpark`) và truy vấn lưới không gian 2D giúp giữ `0` orphan và khung hình ổn định ngay cả ở tải 500 địch.

---

## 6. Vòng chơi Giai đoạn 1 & 2 (`S1` → `S2` → `Boss Neo` → `Sảnh Thoát`)
1. **Màn 01 (`s1_rd_center.tscn`)**:
   - Khởi đầu đơn sắc qua `world_color_amoled.gdshader` (`color_amount = 0.0`) nếu chưa mở `perm_s1_super_amoled`, vẫn giữ độ tương phản hình khối rõ cho Sam, địch, đạn, XP và vật phẩm.
   - Đẩy lùi 3 wave địch → thu hồi **Ăng-ten Super AMOLED** (mốc `45s` hoặc `30` kills) → hiện `PermanentUpgradeModal` (*Vĩnh viễn*) → chuyển màu thế giới mượt mà (`0.0 -> 1.0`) → hoàn thành màn mở khóa `s2`. Khi chơi lại, giữ nguyên màu và không cộng thưởng lặp.
2. **Màn 02 (`s2_rd_center.tscn`)**:
   - Kế thừa trạng thái màu Super AMOLED; có khu vực **Sảnh Thoát** (`rd_exit_floor_tile`, `rd_exit_wall_tile`, `ExitHallGate`) ở phía bắc bản đồ.
   - Thu hồi **Giáp chân** (`perm_s2_slim_design`, +12% tốc độ di chuyển tạm cho prototype) ở mốc `24s` hoặc `24` kills.
   - Sau pha wave (`75s`), **Boss Neo** xuất hiện cùng nhạc `boss_neo` và thanh máu boss trên HUD, sử dụng các đòn có cảnh báo rõ (lao tới & quạt 3 sóng kiếm).
   - Khi HP của Neo về `0`: Neo dừng chiến đấu và bất tử ở trạng thái `PACIFIED_DIALOGUE`, dọn sạch đạn/bẫy/địch phụ, giữ Neo trên sân, phát nguyên văn 3 câu thoại `dlg_neo_post_battle`, sau đó Neo chuyển sang `FRIENDLY_IDLE`, mở `ExitHallGate` và ghi nhận hoàn thành chặng Viện Nghiên Cứu Hà Nội một cách lũy đẳng.
