# CHRONICLES OF S — Tài Liệu Thiết Kế Game (Giai đoạn 1–2 & Nền 17 Thế Hệ)

## 1. Nội dung Cốt truyện ĐÃ CHỐT (Canon)
- **Sam**: Chiến binh người máy/cyborg nữ, giáp công nghệ trắng – xanh dương – tím than, ôm sát cơ động, tóc dài chuyển động mượt khi chạy. Vũ khí chính chặng Viện Nghiên Cứu Hà Nội: **Xà Beng bảo trì**.
- **Kiên Cún Con (KCC / KCD)**: Kỹ sư trưởng Viện Nghiên Cứu Hà Nội, hỗ trợ kỹ thuật cả từ xa lẫn trực tiếp; hoạt bát, hài hước, thân thiện, hơi đãng trí đáng yêu; người quen của Sam và Neo. Không phải phản diện.
- **Neo**: Chiến binh trấn giữ **Sảnh Thoát** của Viện Nghiên Cứu Hà Nội, boss cuối chặng R&D Center (**không phải boss cuối toàn game**). Khi HP về `0`, Neo không chết/không bị xóa, ngừng tấn công, dọn sạch nguồn sát thương còn lại, phát nguyên văn 3 câu thoại R2 với Sam, chuyển sang trạng thái thân thiện và mở Sảnh Thoát.
- **17 màn chiến dịch**: Đúng thứ tự `01. S1`–`10. S10`, `11. S20`–`17. S26` (không S11–S19, không gộp nhóm) qua 6 vùng bối cảnh (chi tiết tại `docs/CAMPAIGN_17.md`).
- **Mốc nâng cấp vĩnh viễn đã triển khai trong bản giao**:
  - **Màn 01 — S1**: *Super AMOLED* → mở màu thế giới (vật phẩm gợi ý: *Ăng-ten*).
  - **Màn 02 — S2**: *Thiết kế mỏng* → tăng tốc độ di chuyển (vật phẩm gợi ý: *Giáp chân*).
- **Khóa vũ khí cốt truyện**: *Gươm S-Beam* chỉ mở từ mốc S3, *Súng S-Pen* từ mốc S21, *Drone Galaxy AI* từ mốc S24.

---

## 2. Thông số TẠM phục vụ Prototype (Có thể chỉnh qua `.tres`)
- **Sam chỉ số nền**: HP `100`, Speed `185 px/s`, Armor `0`, Pickup Radius `72 px`, Attack Speed `1.0x`, Damage Multiplier `1.0x`.
- **Xà Beng bảo trì (`weapon_crowbar.tres`)**: Chu kỳ đánh `0.95s`, Sát thương `22`, Tầm đánh `78 px`, Cung đánh `115°`, Knockback `210`. Tự động đánh về hướng địch gần nhất (hoặc hướng di chuyển nếu không có địch trong tầm).
- **9 nâng cấp tạm trong lượt (`data/upgrades/run_upg_*.tres`, reset mỗi lượt)**:
  1. `upg_crowbar_force` (*Đòn Đẩy Mạnh*): +28% sát thương & +25% đẩy lùi Xà Beng (tối đa 5 cấp).
  2. `upg_crowbar_tempo` (*Nhịp Quét Nhanh*): -12% thời gian hồi Xà Beng (tối đa 5 cấp).
  3. `upg_crowbar_arc` (*Quét Rộng 360*): +35° cung đánh & +14% tầm đánh (tối đa 4 cấp).
  4. `upg_crowbar_double` (*Liên Hoàn Hai Nhịp*): +1 đòn quét bổ sung ngược hướng trong mỗi chu kỳ (tối đa 2 cấp).
  5. `upg_crowbar_cleave` (*Sốc Điện Lan*): Đòn đánh trúng ≥3 địch tạo xung điện lan gây thêm sát thương AOE (tối đa 3 cấp).
  6. `upg_crowbar_execute` (*Khai Phá Kết Liễu*): Kết liễu địch tăng +12% tốc độ đánh trong 2.5s (tối đa 3 cấp).
  7. `upg_armor_plate` (*Tấm Giáp Phụ*): +20 HP tối đa, hồi 20 HP ngay lập tức & +2 giảm sát thương (tối đa 4 cấp).
  8. `upg_magnet_coil` (*Cuộn Hút Dữ Liệu*): +40% bán kính hút XP & +10% tốc độ di chuyển (tối đa 4 cấp).
  9. `upg_emergency_repair` (*Mạch Tự Sửa*): Hồi +1.5 HP/giây trong suốt lượt chơi này (tối đa 3 cấp).
- **4 loại địch tạm tại R&D Center (`data/enemies/*.tres`, `is_prototype_proposal = true`)**:
  1. `enemy_drone_chaser` (*Drone Bảo Trì Lỗi*): HP `30`, Speed `88`, sát thương `9`.
  2. `enemy_spark_runner` (*Mạch Xung Nhanh*): HP `18`, Speed `132`, sát thương `7`.
  3. `enemy_chassis_heavy` (*Khung Thử Nghiệm Nặng*): HP `95`, Speed `56`, sát thương `15`, kháng knockback `0.65`.
  4. `enemy_turret_probe` (*Đầu Dò Bắn Tia*): HP `42`, Speed `70`, sát thương `8`, bắn đạn cảnh báo rõ (`fire_interval = 2.7s`, `preferred_range = 230 px`).
- **Nhịp màn chơi Giai đoạn 1–2**:
  - **S1 (`s1.tres`)**: ~`105s` (3 wave + sự kiện *Ăng-ten Super AMOLED* ở `45s` hoặc `30` kills).
  - **S2 (`s2.tres`)**: ~`75s` (3 wave + sự kiện *Giáp chân* ở `24s` hoặc `24` kills, `+12%` tốc độ di chuyển tạm) → đấu **Boss Neo** (`420` HP, chiêu lao tới & quạt 3 sóng kiếm có telegraph) → đối thoại R2 & đi qua **Sảnh Thoát**.

---

## 3. Nội dung ĐỀ XUẤT & Hạng mục Chưa triển khai (Cần Chủ dự án quyết định)
- Tên và nguồn gốc chính thức của các loại địch tại Viện Nghiên Cứu Hà Nội.
- Lời thoại ngắn mở đầu S1 của Kiên Cún Con (`dlg_s1_kcc_intro.tres`, `is_canon = false`).
- Vật phẩm thu hồi chính thức cho **S6**, **S20**, **S23**; hiệu quả chiến đấu chi tiết của **S22**; và điều kiện/thời lượng/hồi chiêu của **S26** (*Privacy Display*).
- Thiết kế thực chiến cho 15 màn còn lại (`S3–S26`), cơ chế vận hành của 3 vũ khí mở khóa sau (*Gươm S-Beam*, *Súng S-Pen*, *Drone Galaxy AI*), boss các vùng 2–6 và kịch bản mở/kết toàn chiến dịch.
