# CHRONICLES OF S — Bảng Chiến Dịch 17 Thế Hệ & Nguyên Tắc Cốt Truyện

Tài liệu này tổng hợp chính xác dữ liệu từ `data/generations/gen_*.tres`, `data/upgrades/perm_*.tres`, `data/weapons/*.tres` và `data/dialogue/*.tres`, phân tách rạch ròi giữa **Canon đã chốt** và **Vật phẩm gợi ý / Thông số tạm đề xuất**.

---

## 1. Bảng đầy đủ 17 màn & 17 nâng cấp vĩnh viễn

Thứ tự chiến dịch chính thức gồm đúng **17 thế hệ** qua **6 vùng bối cảnh**: `01. S1`–`10. S10` và `11. S20`–`17. S26`. Tuyệt đối **không thêm S11–S19** và **không gộp 17 thế hệ thành 6 màn**.

| STT | Mã màn (`id`) | Thế hệ | Vùng bối cảnh | Tính năng Canon | Nâng cấp vĩnh viễn (`perm_id`) | Vật phẩm gợi ý / Trạng thái vật phẩm | Thông số tạm trong `.tres` (Đề xuất Prototype) | Phân loại Canon vs Đề xuất |
|---:|---|---|---|---|---|---|---|---|
| 01 | `s1` | S1 | Viện Nghiên Cứu Hà Nội | Super AMOLED | `perm_s1_super_amoled` — Mở màu thế giới | **Ăng-ten** *(gợi ý; đã triển khai trong S1)* | `unlock_world_color = 1.0` | **Canon đã chốt** nâng cấp & cơ chế mở màu; **vật phẩm gợi ý** (Ăng-ten) |
| 02 | `s2` | S2 | Viện Nghiên Cứu Hà Nội | Thiết kế mỏng | `perm_s2_slim_design` — Tăng tốc độ di chuyển | **Giáp chân** *(gợi ý; đã triển khai trong S2)* | `move_speed_pct = 0.12` (+12%) | **Canon đã chốt** liên kết tính năng–nâng cấp; **vật phẩm gợi ý** (Giáp chân); **thông số tạm** (`0.12`) |
| 03 | `s3` | S3 | Bãi biển / Đà Nẵng | S-Beam | `perm_s3_s_beam` — Mở khóa gươm | **Gươm S-Beam** *(gợi ý)* | `unlock_weapon_s_beam = 1.0` | **Canon đã chốt** mở khóa gươm từ S3; màn & hành vi vũ khí **chưa triển khai** |
| 04 | `s4` | S4 | Bãi biển / Đà Nẵng | Kính cường lực | `perm_s4_gorilla_glass` — Tăng khả năng chống chịu | **Mũ bảo hiểm full-face** *(gợi ý)* | `armor_flat = 1.0`, `max_hp_flat = 15.0` | **Canon đã chốt** nâng cấp chống chịu; **vật phẩm gợi ý**; **thông số tạm** |
| 05 | `s5` | S5 | Bãi biển / Đà Nẵng | Kháng nước IP67 | `perm_s5_ip67` — Tăng khả năng chống chịu | **Giáp thân** *(gợi ý)* | `armor_flat = 1.0`, `max_hp_flat = 20.0` | **Canon đã chốt** nâng cấp chống chịu; **vật phẩm gợi ý**; **thông số tạm** |
| 06 | `s6` | S6 | Miền Tây | Màn hình cong | `perm_s6_curved_display` — Tăng khả năng chống chịu | **Chưa chốt** (`is_item_canon = false`) | `armor_flat = 2.0` | **Canon đã chốt** nâng cấp chống chịu; **vật phẩm & thông số chưa chốt** |
| 07 | `s7` | S7 | Miền Tây | Dual Pixel | `perm_s7_dual_pixel` — Tăng tốc độ di chuyển | **Giáp chân** *(gợi ý)* | `move_speed_pct = 0.10` | **Canon đã chốt** tăng tốc độ di chuyển; **vật phẩm gợi ý**; **thông số tạm** |
| 08 | `s8` | S8 | Miền Tây | Màn hình vô cực | `perm_s8_infinity_display` — Mở rộng góc nhìn | **Nâng cấp mũ** *(gợi ý)* | `camera_zoom_out = 0.12` | **Canon đã chốt** mở rộng góc nhìn mà vẫn dễ đọc; **vật phẩm gợi ý**; **mức zoom tạm** |
| 09 | `s9` | S9 | Chợ điện tử | Khẩu độ kép | `perm_s9_dual_aperture` — Tăng tốc độ tấn công | **Camera** *(gợi ý)* | `attack_speed_pct = 0.10` | **Canon đã chốt** tăng tốc độ tấn công; **vật phẩm gợi ý**; **thông số tạm** |
| 10 | `s10` | S10 | Chợ điện tử | Wireless PowerShare | `perm_s10_powershare` — Hồi máu theo thời gian | **Giáp thân 2** *(gợi ý)* | `hp_regen_flat = 0.8` | **Canon đã chốt** hồi máu theo thời gian; **vật phẩm gợi ý**; **tốc độ hồi tạm** |
| 11 | `s20` | S20 | Chợ điện tử | 120Hz | `perm_s20_120hz` — Tăng tốc độ tấn công | **Chưa chốt** (`is_item_canon = false`) | `attack_speed_pct = 0.12` | **Canon đã chốt** tăng tốc độ tấn công; **vật phẩm & thông số chưa chốt** |
| 12 | `s21` | S21 | Thành phố về đêm | S-Pen | `perm_s21_s_pen` — Mở khóa súng S-Pen | **Bút S-Pen** *(gợi ý)* | `unlock_weapon_s_pen = 1.0` | **Canon đã chốt** mở khóa súng S-Pen từ S21; màn & hành vi vũ khí **chưa triển khai** |
| 13 | `s22` | S22 | Thành phố về đêm | Thay giáp, combo bắn | `perm_s22_armor_combo` — Đổi thiết kế | **Giáp 3** *(gợi ý)* | `damage_pct = 0.08` | **Canon đã chốt** đổi thiết kế; **hiệu quả chiến đấu combo bắn chưa chốt** |
| 14 | `s23` | S23 | Thành phố về đêm | Chiến thần bóng đêm + 200MP | `perm_s23_nightography` — Nhìn trong map tối và phát sáng | **Chưa chốt** (`is_item_canon = false`) | `night_vision = 1.0` | **Canon đã chốt** nhìn trong map tối & phát sáng; **vật phẩm & cơ chế ánh sáng chi tiết chưa chốt** |
| 15 | `s24` | S24 | Hang ổ của iPhone | Kỷ nguyên Galaxy AI | `perm_s24_galaxy_ai_drone` — Drone bắn hỗ trợ | **Drone** *(gợi ý)* | `unlock_weapon_drone = 1.0` | **Canon đã chốt** mở khóa Drone từ S24; màn & hành vi Drone **chưa triển khai** |
| 16 | `s25` | S25 | Hang ổ của iPhone | Khung viền Titanium | `perm_s25_titanium_shield` — Khiên nâng cấp | **Khiên kim loại** *(gợi ý)* | `armor_flat = 2.0`, `max_hp_flat = 30.0` | **Canon đã chốt** khiên nâng cấp; **vật phẩm gợi ý**; **thông số tạm** |
| 17 | `s26` | S26 | Hang ổ của iPhone | Privacy Display | `perm_s26_privacy_display` — Vô hiệu sát thương | **Lớp phủ tàng hình** *(gợi ý)* | `privacy_shield_cd = 18.0` | **Canon đã chốt** vô hiệu sát thương (không bất tử vĩnh viễn); **điều kiện, thời lượng & hồi chiêu chưa chốt** |

> Tất cả nâng cấp vĩnh viễn đều được mở theo **sự kiện thiết kế cố định**, không phụ thuộc RNG, không mất khi thất bại và chống cộng lặp theo ID (`CampaignProgress.claim_permanent_upgrade(upgrade_id, reward_event_id)`).

---

## 2. Bảng khóa vũ khí cốt truyện (`data/weapons/*.tres`)

Hệ thống khóa vũ khí được kiểm tra chặt trong `CampaignCatalog.get_unlocked_weapons()` và `RunState.is_weapon_unlocked()`.

| ID vũ khí | Tên hiển thị | File `.tres` | Điều kiện mở khóa (`required_permanent_upgrade_id`) | Trạng thái triển khai & thông số tạm |
|---|---|---|---|---|
| `weapon_crowbar` | **Xà Beng bảo trì** | `res://data/weapons/weapon_crowbar.tres` | *(Rỗng — mặc định từ đầu)* | **Đã triển khai đầy đủ** (`is_prototype_proposal = false` cho danh tính vũ khí; thông số `base_damage=22.0`, `cooldown=0.95`, `range_px=78.0`, `arc_deg=115.0`, `knockback=210.0` là mặc định prototype) |
| `weapon_s_beam` | **Gươm S-Beam** | `res://data/weapons/weapon_s_beam.tres` | `perm_s3_s_beam` *(chỉ sau mốc S3)* | **Đã khóa đúng ở tầng dữ liệu**; thông số tạm (`base_damage=36.0`, `cooldown=0.8`, `range_px=104.0`, `arc_deg=135.0`, `knockback=180.0`); **chưa có gameplay thực chiến** |
| `weapon_s_pen` | **Súng S-Pen** | `res://data/weapons/weapon_s_pen.tres` | `perm_s21_s_pen` *(chỉ sau mốc S21)* | **Đã khóa đúng ở tầng dữ liệu**; thông số tạm (`base_damage=28.0`, `cooldown=0.55`, `range_px=340.0`, `arc_deg=15.0`, `knockback=90.0`); **chưa có gameplay thực chiến** |
| `weapon_galaxy_ai_drone` | **Drone Galaxy AI** | `res://data/weapons/weapon_galaxy_ai_drone.tres` | `perm_s24_galaxy_ai_drone` *(chỉ sau mốc S24)* | **Đã khóa đúng ở tầng dữ liệu**; thông số tạm (`base_damage=18.0`, `cooldown=0.65`, `range_px=280.0`, `arc_deg=360.0`, `knockback=60.0`); **chưa có gameplay thực chiến** |

---

## 3. Nhân vật Canon & Nguyên tắc trận Boss Neo (`R2`)

### Nhân vật đã chốt (Canon)
- **Sam**: Chiến binh người máy/cyborg nữ; giáp công nghệ trắng – xanh dương – tím than ôm sát và cơ động; tóc dài chuyển động mượt khi chạy; vũ khí chính chặng Viện Nghiên Cứu là **Xà Beng bảo trì**.
- **Kiên Cún Con (KCC / KCD)**: Kỹ sư trưởng Viện Nghiên Cứu Hà Nội, đồng hành hỗ trợ kỹ thuật cả từ xa lẫn trực tiếp; hoạt bát, hài hước, thân thiện, hơi đãng trí đáng yêu; người quen của cả Sam và Neo. Không phải phản diện.
- **Neo**: Chiến binh trấn giữ **Sảnh Thoát** của Ha Noi R&D Center, boss cuối chặng R&D Center (**không phải boss cuối toàn game**); nghiêm túc, cảnh giác cao với người lạ, trọng tình anh em, tưởng Sam đột nhập trộm thiết bị nên giao chiến.

### Quy tắc bất biến khi HP của Neo về `0` (`actors/bosses/neo_boss.gd` & `missions/s2_rd_center.gd`)
1. Dừng giao chiến ngay (`State.PACIFIED_DIALOGUE`), Neo ngừng tấn công và **không tiếp tục nhận sát thương**.
2. Vô hiệu hóa toàn bộ đạn (`NeoSlashWave`, `EnemyProjectile`), bẫy và địch thường còn lại trong trận (`clear_all_combat_hazards()`, `_clear_non_boss_enemies()`).
3. **Không** phát hoạt ảnh chết và **không** xóa Neo khỏi scene (`queue_free()` không bao giờ được gọi).
4. Kích hoạt hội thoại `res://data/dialogue/dlg_neo_post_battle.tres` (`is_canon = true`), giữ **nguyên văn 3 câu thoại**:
   - **Neo**: `"Người cũng mạnh đấy ! Đúng là thời thế loạn lạc, kẻ mạnh như vậy mà phải đi ăn trộm, ăn cắp để kiếm ăn."`
   - **Sam**: `"Ta nhắc lại lần nữa, ta không phải kẻ trộm, những đồ này là ta nhặt được và Kiên Cún Con đồng ý cho ta."`
   - **Neo**: `"Ồ...Hoá ra ngươi là người quen của Kiên Cún Con, anh em 1 nhà cả. Ta nóng vội rồi, cậu đi qua đi"`
5. Sau hội thoại (kể cả khi người chơi nhấn **Bỏ qua** ở lần xem lại):
   - Neo chuyển sang trạng thái thân thiện (`State.FRIENDLY_IDLE`).
   - Mở `ExitHallGate` (*Sảnh Thoát*).
   - Ghi nhận cờ `story_flags["neo_rd_pacified"] = true` và `complete_mission("s2")` (mở khóa `s3` trong danh sách tiến độ) một cách lũy đẳng (*idempotent*, không cộng thưởng lặp).
