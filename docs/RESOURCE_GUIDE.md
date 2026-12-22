# CHRONICLES OF S — Hướng Dẫn Chỉnh Sửa Resource (`.tres`)

Toàn bộ dữ liệu cân bằng màn chơi, đợt địch, vũ khí, nâng cấp, kẻ địch, thế hệ và hội thoại của **CHRONICLES OF S** đều sử dụng **`Custom Resource`** của Godot 4.7.2, định nghĩa script tại `res://data/resources/*.gd` và lưu thành file `.tres` trong `res://data/`.

---

## Quy tắc vàng khi chỉnh sửa Resource

1. **Giữ ổn định tuyệt đối trường `id` (`String`)**:
   - File lưu tiến trình (`SaveManager`) và toàn bộ bảng tra cứu (`CampaignCatalog`) khóa dữ liệu bằng **`id`** (ví dụ `"s1"`, `"perm_s1_super_amoled"`, `"upg_crowbar_force"`, `"weapon_crowbar"`), **KHÔNG BAO GIỜ dùng tên hiển thị (`name` / `title`) làm khóa**.
   - Nếu chỉ sửa tên hiển thị, mô tả tiếng Việt hoặc thông số cân bằng thì **giữ nguyên `id`**.
2. **Đăng ký file `.tres` mới trong `CampaignCatalog`**:
   - Để đảm bảo an toàn khi đóng gói `.pck` (tránh lỗi `DirAccess` quét thư mục trên Windows/Web/Mobile), `systems/campaign/campaign_catalog.gd` nạp Resource qua các mảng hằng đường dẫn (`GENERATION_RESOURCE_PATHS`, `MISSION_RESOURCE_PATHS`, `WAVE_RESOURCE_PATHS`, `WEAPON_RESOURCE_PATHS`, `RUN_UPGRADE_RESOURCE_PATHS`, `PERM_UPGRADE_RESOURCE_PATHS`, `ENEMY_RESOURCE_PATHS`, `DIALOGUE_RESOURCE_PATHS`).
   - Khi **sửa file `.tres` hiện có**, bạn chỉ cần lưu file — không cần sửa script.
   - Khi **tạo thêm file `.tres` mới** (ví dụ `s2_wave_4.tres`), hãy thêm đường dẫn `"res://data/waves/s2_wave_4.tres"` vào hằng tương ứng trong `systems/campaign/campaign_catalog.gd`.
3. **Cách chỉnh sửa**:
   - **Trong Godot Editor (khuyến nghị)**: Nhấp đúp file `.tres` ở khung *FileSystem* → chỉnh thông số trực tiếp trong *Inspector* → nhấn `Ctrl+S`.
   - **Trong trình soạn thảo văn bản (UTF-8)**: Mở file `.tres` và sửa các dòng thuộc tính bên dưới `[resource]`. Sau đó chạy `powershell -ExecutionPolicy Bypass -File ".\tests\run_e2e.ps1" -SkipImport` để kiểm tra parse & hợp đồng dữ liệu.

---

## 1. `WaveData` — Cấu hình đợt địch (`data/waves/*.tres`)

- **Script định nghĩa**: `res://data/resources/wave_data.gd`
- **Các trường chính**:
  - `mission_id` (`String`): ID màn chơi (`"s1"`, `"s2"`, ...).
  - `wave_index` (`int`): Thứ tự wave (`1`, `2`, `3`, ...), được sắp xếp tăng dần.
  - `start_time` / `end_time` (`float`, giây): Khoảng thời gian wave hoạt động.
  - `spawn_interval` (`float`, giây): Chu kỳ sinh địch (nhỏ hơn = sinh nhanh hơn).
  - `max_active` (`int`): Số địch tối đa tồn tại đồng thời trong wave đó.
  - `enemy_weights` (`Dictionary`): Tỉ trọng xác suất xuất hiện theo `id` của `EnemyData`.

**Ví dụ thực tế (`res://data/waves/s2_wave_2.tres`)**:
```ini
[gd_resource type="Resource" script_class="WaveData" format=3]

[ext_resource type="Script" path="res://data/resources/wave_data.gd" id="1_s2w2"]

[resource]
script = ExtResource("1_s2w2")
mission_id = "s2"
wave_index = 2
start_time = 25.0
end_time = 50.0
spawn_interval = 0.95
max_active = 28
enemy_weights = {
"enemy_chassis_heavy": 0.2,
"enemy_drone_chaser": 0.3,
"enemy_spark_runner": 0.35,
"enemy_turret_probe": 0.15
}
```
> **Mẹo cân bằng**: Nếu muốn tăng độ khó Wave 2 của S2, giảm `spawn_interval` xuống `0.8` và tăng `max_active` lên `32`.

---

## 2. `WeaponData` — Cấu hình vũ khí (`data/weapons/*.tres`)

- **Script định nghĩa**: `res://data/resources/weapon_data.gd`
- **Các trường chính**:
  - `id` (`String`): Khóa duy nhất (`"weapon_crowbar"`, `"weapon_s_beam"`, ...).
  - `name` (`String`): Tên tiếng Việt hiển thị trên UI.
  - `base_damage` (`float`), `cooldown` (`float`, giây), `range_px` (`float`), `arc_deg` (`float`, độ), `knockback` (`float`).
  - `required_permanent_upgrade_id` (`String`): Rỗng `""` nếu mở từ đầu; hoặc điền ID nâng cấp vĩnh viễn bắt buộc (ví dụ `"perm_s3_s_beam"`). **Không xóa trường này ở 3 vũ khí cốt truyện S3/S21/S24**.
  - `is_prototype_proposal` (`bool`) và `notes` (`String`).

**Ví dụ thực tế (`res://data/weapons/weapon_s_beam.tres`)**:
```ini
[gd_resource type="Resource" script_class="WeaponData" format=3]

[ext_resource type="Script" path="res://data/resources/weapon_data.gd" id="1_v0am2"]

[resource]
script = ExtResource("1_v0am2")
id = "weapon_s_beam"
name = "Gươm S-Beam"
base_damage = 36.0
cooldown = 0.8
range_px = 104.0
arc_deg = 135.0
knockback = 180.0
required_permanent_upgrade_id = "perm_s3_s_beam"
notes = "Chỉ mở từ mốc S3 (perm_s3_s_beam); thông số tạm."
```

---

## 3. `RunUpgradeData` — Nâng cấp tạm trong lượt (`data/upgrades/run_upg_*.tres`)

- **Script định nghĩa**: `res://data/resources/run_upgrade_data.gd`
- **Các trường chính**:
  - `id`, `name`, `description_template`, `icon_path`.
  - `max_level` (`int`): Số cấp tối đa trong một lượt; đạt mức này sẽ tự động bị loại khỏi danh sách chọn khi lên cấp.
  - `category`: `"weapon"`, `"offense"`, `"defense"`, `"utility"`.
  - `effects_per_level` (`Dictionary`): Cộng dồn theo cấp trong `RunState`, khớp khóa của `StatCalculator`:
    - `damage_pct`, `knockback_pct`, `cooldown_reduction_pct`, `arc_deg_flat`, `range_pct`, `extra_strikes`, `cleave_level`, `execute_haste_pct`, `max_hp_flat`, `max_hp_pct`, `armor_flat`, `instant_heal`, `move_speed_pct`, `pickup_radius_pct`, `hp_regen_flat`, `attack_speed_pct`.
  - `required_permanent_upgrade_id`, `unlocks_weapon_id`.

**Ví dụ thực tế (`res://data/upgrades/run_upg_crowbar_force.tres`)**:
```ini
[gd_resource type="Resource" script_class="RunUpgradeData" format=3]

[ext_resource type="Script" path="res://data/resources/run_upgrade_data.gd" id="1_p2yqv"]

[resource]
script = ExtResource("1_p2yqv")
id = "upg_crowbar_force"
name = "Đòn Đẩy Mạnh"
description_template = "+28% sát thương & +25% đẩy lùi Xà Beng mỗi cấp."
icon_path = "res://assets/icons/upg_damage.png"
max_level = 5
effects_per_level = {
"damage_pct": 0.28,
"knockback_pct": 0.25
}
```
> **Lưu ý**: Nhớ cập nhật `description_template` khớp với giá trị số trong `effects_per_level` để UI hiển thị chính xác cho người chơi.

---

## 4. `PermanentUpgradeData` — Nâng cấp vĩnh viễn theo thế hệ (`data/upgrades/perm_*.tres`)

- **Script định nghĩa**: `res://data/resources/permanent_upgrade_data.gd`
- **Các trường chính**:
  - `id`, `generation_id`, `name`, `item_name`, `description`, `category`.
  - `stat_modifiers` (`Dictionary`): Áp dụng cố định qua `CampaignProgress.get_permanent_stat_modifiers()` trước các nâng cấp trong lượt.
  - `is_canon` (`bool`): `true` nếu đã chốt canon hoàn toàn; `false` nếu thông số/vật phẩm đang là đề xuất tạm.
  - `notes` (`String`).

**Ví dụ thực tế (`res://data/upgrades/perm_s2_slim_design.tres`)**:
```ini
[gd_resource type="Resource" script_class="PermanentUpgradeData" format=3]

[ext_resource type="Script" path="res://data/resources/permanent_upgrade_data.gd" id="1_l6tmp"]

[resource]
script = ExtResource("1_l6tmp")
id = "perm_s2_slim_design"
generation_id = "s2"
name = "Thiết kế mỏng"
item_name = "Giáp chân"
description = "Tăng tốc độ di chuyển cơ bản vĩnh viễn."
category = "mobility"
stat_modifiers = {
"move_speed_pct": 0.12
}
is_canon = true
notes = "Liên kết tính năng-nâng cấp & vật phẩm Giáp chân đã chốt; giá trị move_speed_pct=0.12 là thông số tạm cho prototype."
```

---

## 5. `GenerationData` — Thẻ thế hệ Galaxy S (`data/generations/gen_*.tres`)

- **Script định nghĩa**: `res://data/resources/generation_data.gd`
- **Các trường chính**: `id` (`"s1"`..`"s10"`, `"s20"`..`"s26"`), `index` (`1`..`17`), `code`, `region_name`, `feature_name`, `permanent_upgrade_id`, `permanent_upgrade_name`, `permanent_upgrade_desc`, `suggested_item`, `is_playable_in_build`, `is_item_canon`, `notes`.

**Ví dụ thực tế (`res://data/generations/gen_06_s6.tres`)**:
```ini
[gd_resource type="Resource" script_class="GenerationData" format=3]

[ext_resource type="Script" path="res://data/resources/generation_data.gd" id="1_33vec"]

[resource]
script = ExtResource("1_33vec")
id = "s6"
index = 6
code = "S6"
region_name = "Miền Tây"
feature_name = "Màn hình cong"
permanent_upgrade_id = "perm_s6_curved_display"
permanent_upgrade_name = "Màn hình cong — Tăng khả năng chống chịu"
permanent_upgrade_desc = "Phân tán xung lực va chạm, tăng độ bền giáp."
suggested_item = "Chưa chốt"
is_item_canon = false
notes = "Đã chốt nâng cấp chống chịu; vật phẩm & thông số chưa chốt"
```
> Khi chủ dự án chốt vật phẩm cho S6 hoặc S20/S23, cập nhật đồng bộ `suggested_item` + `is_item_canon = true` trong `gen_*.tres` và `item_name` trong `perm_*.tres`.

---

## 6. `MissionData` — Cấu hình màn chơi (`data/missions/*.tres`)

- **Script định nghĩa**: `res://data/resources/mission_data.gd`
- **Các trường chính**: `id`, `generation_id`, `title`, `subtitle`, `region_name`, `duration_sec` (mặc định `105.0` cho S1; `75.0` ở S2), `antenna_spawn_time` (thời điểm xuất hiện vật phẩm mốc vĩnh viễn: `45.0`s ở S1, `24.0`s ở S2), `arena_half_size` (`Vector2(1024, 720)` ở S1; `Vector2(1024, 832)` ở S2).

**Ví dụ thực tế (`res://data/missions/s2.tres`)**:
```ini
[gd_resource type="Resource" script_class="MissionData" format=3]

[ext_resource type="Script" path="res://data/resources/mission_data.gd" id="1_s2m"]

[resource]
script = ExtResource("1_s2m")
id = "s2"
generation_id = "s2"
title = "Màn 02 — S2: Sảnh Thoát Viện Nghiên Cứu"
subtitle = "Thu hồi Giáp chân (Thiết kế mỏng) và đối đầu Neo tại Sảnh Thoát"
region_name = "Viện Nghiên Cứu Hà Nội"
duration_sec = 75.0
antenna_spawn_time = 24.0
arena_half_size = Vector2(1024, 832)
```

---

## 7. `EnemyData` — Cấu hình loại địch (`data/enemies/*.tres`)

- **Script định nghĩa**: `res://data/resources/enemy_data.gd`
- **Các trường chính**: `id`, `name`, `role` (`"chaser"`, `"runner"`, `"heavy"`, `"ranged"`), `max_hp`, `move_speed`, `contact_damage`, `knockback_resist` (`0.0..1.0`), `xp_value`, `sprite_path`, `radius`, `shoots_projectiles`, `fire_interval`, `preferred_range`, `is_prototype_proposal`.

**Ví dụ thực tế (`res://data/enemies/enemy_turret_probe.tres`)**:
```ini
[gd_resource type="Resource" script_class="EnemyData" format=3]

[ext_resource type="Script" path="res://data/resources/enemy_data.gd" id="1_wepvn"]

[resource]
script = ExtResource("1_wepvn")
id = "enemy_turret_probe"
name = "Đầu Dò Bắn Tia"
role = "ranged"
max_hp = 42.0
move_speed = 70.0
contact_damage = 8.0
knockback_resist = 0.15
xp_value = 18
sprite_path = "res://assets/sprites/enemy_turret.png"
shoots_projectiles = true
fire_interval = 2.7
preferred_range = 230.0
```

---

## 8. `DialogueData` — Kịch bản hội thoại (`data/dialogue/*.tres`)

- **Script định nghĩa**: `res://data/resources/dialogue_data.gd`
- **Các trường chính**:
  - `id` (`String`): ID chuỗi hội thoại (`"dlg_s1_kcc_intro"`, `"dlg_neo_post_battle"`).
  - `is_canon` (`bool`): `true` cho hội thoại canon đã chốt; `false` cho đề xuất tạm.
  - `lines` (`Array[Dictionary]`): Mỗi phần tử gồm `"speaker"`, `"text"`, `"portrait"` (`"sam"`, `"kcc"`, `"neo"`), và có thể kèm `"is_proposal": true`.

**Ví dụ thực tế (`res://data/dialogue/dlg_s1_kcc_intro.tres`)**:
```ini
[gd_resource type="Resource" script_class="DialogueData" format=3]

[ext_resource type="Script" path="res://data/resources/dialogue_data.gd" id="1_tm4af"]

[resource]
script = ExtResource("1_tm4af")
id = "dlg_s1_kcc_intro"
lines = Array[Dictionary]([{
"is_proposal": true,
"portrait": "kcc",
"speaker": "Kiên Cún Con",
"text": "Sam ơi! Hệ thống hiển thị màu ở Viện Nghiên Cứu đang bị mất tín hiệu rồi. Cầm tạm cây Xà Beng bảo trì xử lý đám máy lỗi, rồi thu hồi Ăng-ten Super AMOLED giúp mình nhé!"
}])
```
> **Cảnh báo Canon**: File `res://data/dialogue/dlg_neo_post_battle.tres` (`is_canon = true`) chứa nguyên văn 3 câu thoại Neo–Sam theo yêu cầu `R2`. Không chỉnh sửa nội dung 3 câu thoại này trừ khi có chỉ đạo trực tiếp từ chủ dự án.
