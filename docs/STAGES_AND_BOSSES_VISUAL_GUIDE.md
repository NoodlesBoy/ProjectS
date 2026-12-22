# Chronicles of S — Hồ Sơ Hình Ảnh Chi Tiết: Form Nhân Vật, 18 Stage & Toàn Bộ Boss

> [!NOTE]
> **Thông tin chung dự án:**
> - **Thư mục nguồn:** `d:\Vampire\chronicles_of_s` (Godot `4.7.2.stable`, tỷ lệ dọc **9:16 — `1080×1920`**, `window/stretch/aspect="keep"`).
> - **Phong cách đồ họa khóa cứng:** **Hi-Bit 2D Arcade Cel-Shaded HD** (nét viền đậm `#14192E`, tô cel-shaded sắc nét, lọc `LINEAR_WITH_MIPMAPS`).
> - **Phạm vi chiến dịch:** **18 màn chơi** (`S1..S10`, `S20..S27` — không có `S11..S19`) chia làm **7 vùng bối cảnh**, **10 cụm / 12 thực thể Boss & Mini-Boss**, hỗ trợ đủ **3 ngôn ngữ** (Anh mặc định · Việt · Hàn).
> - *(Lưu ý: Các ảnh preview màn chơi ở Phần 2 có kích thước `744×312` vì đây là khung thumbnail ngang nằm ở nửa trên thẻ Chọn Màn; bản thân màn hình chơi game vẫn chạy dọc **9:16 `1080×1920`** 100%.)*

---

## Mục Lục Nhanh
1. [Phần 1 — Các Form Nhân Vật Chính & Đồng Hành (Sam, F, Neo, KCC, Galaxy AI)](#phần-1--các-form-nhân-vật-chính--đồng-hành)
2. [Phần 2 — Chi Tiết Hình Ảnh 18 Stage (`S1` → `S27`) Theo 7 Vùng](#phần-2--chi-tiết-hình-ảnh-18-stage-s1--s27)
3. [Phần 3 — Hồ Sơ Hình Ảnh & Chiêu Thức Toàn Bộ Boss / Mini-Boss](#phần-3--hồ-sơ-hình-ảnh--chiêu-thức-toàn-bộ-boss--mini-boss)
4. [Phần 4 — Tóm Tắt Cơ Chế Scale Độ Khó (`CampaignScaler`)](#phần-4--tóm-tắt-cơ-chế-scale-độ-khó-campaignscaler)

---

# Phần 1 — Các Form Nhân Vật Chính & Đồng Hành

## 1.1. Sam — Tiến Hóa Giáp `LV1` → `LV2` (S6–S10) → `LV3` (S22–S27)

![Sam Armor Progression LV1 to LV3](visual_guide_media/char_sam_armor_progression.png)

![Sam Portraits LV1 LV2 LV3](visual_guide_media/char_sam_portraits.png)

| Mốc Form (`armor_tier`) | Giai đoạn kích hoạt | Thiết kế & Bộ phận giáp thay đổi | Spritesheet nguồn (`3840×1440`, 8×3) | Portrait hội thoại |
| :--- | :---: | :--- | :--- | :--- |
| **LV1 — Cơ Bản** | `S1 – S5` | Bộ bodysuit gọn nhẹ trắng–xanh dương–tím than, tai nghe cánh xanh-trắng + nút cam, tóc đỏ nâu có ahoge. | `sam_sheet.png` *(với Xà Beng)* / `sam_lv1_unarmed_sheet.png` | `sam_portrait.png` |
| **LV2 — Bước 1 (`lv2_s6`)** | `S6` | Bắt đầu lắp giáp vai & đệm vai trắng-cam-xanh (gia cố +2 giáp, +25 HP tối đa & +12% tầm đánh). | `sam_lv2_s6_sheet.png` | `sam_lv2_portrait.png` |
| **LV2 — Bước 2 (`lv2_s7` / `lv2_s8`)** | `S7 – S8` | Bổ sung cặp giáp ống chân/đầu gối cơ động Dual Pixel (+15% tốc chạy, +4% chí mạng, +0.15s bất tử sau va chạm) & khớp gối cường lực. | `sam_lv2_s7_sheet.png` | `sam_lv2_portrait.png` |
| **LV2 — Bước 3 (`lv2_s9`)** | `S9` | Gắn thêm **Giáp Hông / Eo 2 (`Eo 2 / 2 kiếm`)** viền cam-xanh dương bảo vệ thân giữa. | `sam_lv2_s9_sheet.png` | `sam_lv2_portrait.png` |
| **LV2 — Hoàn Chỉnh (`lv2_full`)** | `S10 – S21` | Lắp nốt **Giáp Tay linh kiện** từ Chợ Linh Kiện S10 — hoàn thiện 100% form **Sam LV2** đầy đủ vai, hông, găng giáp & giáp chân. | `sam_lv2_full_sheet.png` | `sam_lv2_portrait.png` |
| **LV3 — Chiến Binh (`lv3`)** | `S22 – S27` | Thay toàn bộ sau sự kiện **Quay về S1** ở S22: giáp chiến binh cyberpunk-samurai xanh hoàng gia viền vàng kim, vạt giáp hông buộc dây đỏ, bao kiếm năng lượng và giáp chân nặng viền vàng. | `sam_lv3_sheet.png` | `sam_lv3_portrait.png` |

---

## 1.2. Sam — Hệ Thống Vũ Khí Cầm Tay (Overlay Tự Động Theo Vũ Khí Mở Khóa)

![Sam Held Weapons Showcase](visual_guide_media/char_sam_weapons.png)

| Vũ khí cầm tay | Mốc mở khóa | Lớp Sprite hiển thị | Ghi chú cơ chế |
| :--- | :---: | :--- | :--- |
| **1. Xà Beng Bảo Trì** (`crowbar`) | Mặc định từ `S1` | `sam_sheet.png` *(LV1)* hoặc `weapon_held_crowbar_sheet.png` *(khi mặc LV2/LV3)* | Vũ khí cận chiến gốc; từ S6 nâng lên góc quét **360°**. |
| **2. Gươm S-Beam** (`s_beam`) | Mở ở `S3` (`perm_s3_s_beam`) | `weapon_held_s_beam_sheet.png` chồng lên thân giáp hiện tại | Lưỡi gươm năng lượng xanh ngọc dài, chém cung rộng `135°` (360° khi có S6). |
| **3. Súng S-Pen** (`s_pen`) | Mở ở `S21` (`perm_s21_s_pen`) | `weapon_held_s_pen_sheet.png` chồng lên thân giáp hiện tại | Di vật Neo trao lại tại hầm Bitexco; bắn đạn tầm xa chính xác, mở khóa **Combo bắn** từ `S22`. |

---

## 1.3. F — Hình Thái Cơ Bản (`S10–S22`) & Hình Thái Nâng Cấp (`S23–S27`)

![F Normal and Upgraded Forms](visual_guide_media/char_f_forms.png)

- **Form 1 — F Cơ Bản (`f_portrait.png` + `f_sheet.png`, xuất hiện từ `S10` đến `S22`):**
  - Thiết kế bám sát ảnh gốc: tóc bob hồng xoăn sóng có ahoge, mắt hồng magenta, tai nghe cánh đen-trắng vòng sáng hồng, đôi cánh cơ khí bướm hồng trong suốt gắn loa/động cơ tròn ở cánh dưới, bodysuit đen-trắng-hồng với tay áo loe trắng lớn và bốt hồng-trắng có vòng phát sáng ở cổ chân.
  - **Vai trò cốt truyện:** Gặp Sam lần đầu tại **Chợ Linh Kiện (S10)**, được Sam giải cứu khỏi các con buôn nguy hiểm và đi theo Sam vì cảm giác cực kỳ quen thuộc; sát cánh qua S20, S21 (chứng kiến Neo ngã xuống) và S22 (tìm KCC trên 3 nóc tòa nhà).
- **Form 2 — F Nâng Cấp (`f_upgraded_portrait.png` + `f_upgraded_sheet.png`, từ `S23` đến `S27`):**
  - Xuất hiện từ **Chợ Bến Thành (S23)** trở đi sau khi được nâng cấp cùng bộ Giáp LV3 của Sam: hào quang cánh bướm năng lượng sáng rực hơn, hỏa lực hỗ trợ mạnh hơn giúp đánh bại **iPhone 15**, tham gia trận hội ngộ **S25**, phá cổng **Orion (S26)** và chung kết **S27**.

---

## 1.4. Neo — Hình Thái Chính Thức & Trạng Thái Mắt Đỏ Hóa Điên (`S25`)

![Neo Official and S25 Red Eye Forms](visual_guide_media/char_neo_forms.png)

- **Form 1 — Neo Chính Thức (`neo_portrait.png` + `neo_sheet.png`):**
  - Thiết kế bám sát ảnh gốc: tóc bạc ánh tím vuốt ngược, mắt xanh cyan, tai nghe liên lạc sáng xanh, khăn choàng đỏ bay dài, giáp chiến đấu trắng–bạc–xám than có lõi ngực & nút vai/cẳng tay phát sáng cyan, thắt lưng & túi đùi chiến thuật, **chuôi S-Pen đeo chéo sau lưng**, găng hở ngón và giày vuốt bọc giáp.
  - **Hành trình cốt truyện:** Boss Sảnh Thoát **S2** (hiểu lầm Sam là kẻ trộm → hòa giải khi HP=0, không chết) → đồng hành hỗ trợ ở **S8** (trầm lặng lo lời tiên tri S21) & **S20** (đã up level cực mạnh) → **S21** đẩy Sam thoát khỏi đòn chí mạng ở hầm Bitexco và trao lại **Súng S-Pen + Chip nhớ** → sau khi hồi tỉnh ở S25, tiếp tục đồng chiến cùng Sam & F ở **S26 & S27**.
- **Form 2 — Neo Mắt Đỏ (`neo_red_eye_portrait.png` + `neo_red_eye_sheet.png`, riêng màn `S25`):**
  - Xuất hiện tại **Phòng Nghiên Cứu Cũ (S25)** khi Sam trọng thương quay lại cùng AI và F: Neo xuất hiện trong trạng thái mất ký ức, đôi mắt đỏ rực như zombie, lao vào tấn công cùng KCD cuồng nộ.
  - **Cơ chế đặc biệt (Không tử vong):** Khi Sam vô tình làm rơi **Chip nhớ của Neo** giữa trận, giao chiến dừng hẳn, Neo lập tức hồi phục về mắt xanh bình thường (`neo_sheet.png`) và đoàn tụ với cả nhóm.

---

## 1.5. Đồng Hành Hỗ Trợ — Kiên Cún Con (`KCC`/`KCD`) & Trợ Lý `Galaxy AI` (`S24+`)

![Allies KCC and Galaxy AI](visual_guide_media/char_allies_kcc_ai.png)

- **Kiên Cún Con (`KCC` / `KCD` — `kcc_portrait.png` + `kcc_npc.png`):** Kỹ sư trưởng Viện Nghiên Cứu Hà Nội, hoạt bát hài hước, đồng hành hướng dẫn & nâng cấp trang bị cho Sam từ S1 đến S20; đột ngột biến mất cùng biến cố S21, rồi hóa điên vì tưởng Sam hại chết Neo ở **S25** trước khi tỉnh lại và trao mảnh ghép S25.
- **Trợ Lý & Drone Galaxy AI (`galaxy_ai_portrait.png` + `galaxy_ai_drone_sheet.png`, từ `S24+`):** Thức tỉnh ở màn **S24**, vừa đóng vai trợ lý nâng cấp độc lập (Sam không cần gọi KCC nữa), vừa là **Drone chiến đấu tự động** bay quanh Sam bắn xung plasma và đánh dấu mục tiêu (`+15%` sát thương nhận vào).

---

# Phần 2 — Chi Tiết Hình Ảnh 18 Stage (`S1` → `S27`)

---

## Vùng 1 — Viện Nghiên Cứu Hà Nội (`S1` – `S2`)

### Màn 01 — `S1`: Khởi Nguồn Sắc Màu
![Stage S1 Preview](visual_guide_media/stage_preview_s1.png)
- **Scene / Thời lượng:** `missions/s1_rd_center.tscn` · `157.5s` · `CampaignScaler: 1.00×`
- **Nâng cấp vĩnh viễn:** **Super AMOLED** (`Galaxy S1`) — Mở màu thế giới vĩnh viễn (từ đen-trắng sang đầy đủ phổ màu).
- **Form Sam:** `LV1 Cơ Bản` + **Xà Beng bảo trì**.
- **Quái xuất hiện:** `Drone Chaser`, `Spark Runner`, `Chassis Heavy`, `Turret Probe`.
- **Boss / NPC:** **Kiên Cún Con (NPC)** · **Boss HTC One M7**.
- **Note cốt truyện & cơ chế:** Mở đầu bằng chuỗi cắt cảnh 3 khung hình Sam tỉnh dậy mất trí nhớ trong buồng cryo (khung 3 Sam hơi khụy người ôm đầu); gặp KCC, nhặt Galaxy S1 kích hoạt báo động & mở màu Super AMOLED, nhặt Xà Beng bắt đầu chiến đấu và hạ Boss HTC M7.

### Màn 02 — `S2`: Sảnh Thoát Viện Nghiên Cứu
![Stage S2 Preview](visual_guide_media/stage_preview_s2.png)
- **Scene / Thời lượng:** `missions/s2_rd_center.tscn` · `112.5s` · `CampaignScaler: 1.00×`
- **Nâng cấp vĩnh viễn:** **Thiết kế mỏng** (`Giáp chân`) — Tăng vĩnh viễn tốc độ di chuyển cơ bản.
- **Form Sam:** `LV1 Cơ Bản` + **Xà Beng bảo trì**.
- **Quái xuất hiện:** `Drone Chaser`, `Spark Runner`, `Chassis Heavy`, `Turret Probe`.
- **Boss:** **Boss Neo (Sảnh Thoát)** — *không tử vong*.
- **Note cốt truyện & cơ chế:** Đánh tới Sảnh Thoát gặp Neo hiểu lầm Sam là kẻ trộm; khi HP Neo về 0 trận đấu dừng ngay, xóa mọi đạn/bẫy, chạy nguyên văn hội thoại hòa giải (người quen của KCC), Neo chuyển sang thân thiện và mở cổng rời Viện Nghiên Cứu.

---

## Vùng 2 — Bãi Biển / Đà Nẵng (`S3` – `S5`)

### Màn 03 — `S3`: Bãi Biển Mỹ Khê
![Stage S3 Preview](visual_guide_media/stage_preview_s3.png)
- **Scene / Thời lượng:** `missions/s3_danang_beach.tscn` · `142.5s` · `CampaignScaler: 1.00×`
- **Nâng cấp vĩnh viễn:** **S-Beam** (`Gươm S-Beam`) — Mở khóa vũ khí cận chiến **Gươm S-Beam**.
- **Form Sam:** `LV1` → chuyển sang cầm **Gươm S-Beam** sau khi mở khóa.
- **Quái xuất hiện:** `Danang Crab`, `Danang Skimmer`, `Danang Golem`, `Danang Lantern`.
- **Note bối cảnh & cơ chế:** Bãi biển Mỹ Khê vô tận dọc bờ biển với đại lộ ven biển (xe cộ chạy qua), vỉa hè lát gạch, hàng dừa xanh thân nâu tươi, lưới & bóng chuyền bãi biển, cùng mặt biển shader sóng mượt.

### Màn 04 — `S4`: Bán Đảo Sơn Trà
![Stage S4 Preview](visual_guide_media/stage_preview_s4.png)
- **Scene / Thời lượng:** `missions/s4_son_tra_coast.tscn` · `157.5s` · `CampaignScaler: 1.00×`
- **Nâng cấp vĩnh viễn:** **Kính cường lực** (`Mũ bảo hiểm full-face`) — Tăng vĩnh viễn giáp & HP tối đa.
- **Form Sam:** `LV1` + **Gươm S-Beam**.
- **Quái xuất hiện:** `Danang Crab`, `Danang Skimmer`, `Danang Golem`, `Danang Lantern`.
- **Note bối cảnh & cơ chế:** Đường đá ven biển & vách kè chắn sóng Bán Đảo Sơn Trà với phao nổi, mỏm đá, đèn hải đăng và tuyến phòng thủ dày đặc.

### Màn 05 — `S5`: Cầu Rồng Sông Hàn
![Stage S5 Preview](visual_guide_media/stage_preview_s5.png)
- **Scene / Thời lượng:** `missions/s5_dragon_bridge.tscn` · `165.0s` · `CampaignScaler: 1.00×`
- **Nâng cấp vĩnh viễn:** **Kháng nước IP67** (`Giáp thân`) — Gia cố vĩnh viễn khả năng chống chịu.
- **Form Sam:** `LV1` + **Gươm S-Beam**.
- **Quái xuất hiện:** `Danang Crab`, `Danang Skimmer`, `Danang Golem`, `Danang Lantern`.
- **Boss:** **Thủ Lĩnh Cầu Rồng** (`DragonBridgeBoss`).
- **Note bối cảnh & cơ chế:** Mặt cầu đêm bắc qua Sông Hàn (shader dòng chảy mượt, lan can vàng, dải phân cách thân rồng vòm cao cho phép Sam đi xuyên dưới vòm) và trận đấu trùm rồng máy phun lửa ở đầu cầu.

---

## Vùng 3 — Miền Tây Sông Nước (`S6` – `S8`)

### Màn 06 — `S6`: Chợ Nổi Miền Tây
![Stage S6 Preview](visual_guide_media/stage_preview_s6.png)
- **Scene / Thời lượng:** `missions/s6_mekong_floating_market.tscn` · `135.0s` · `CampaignScaler: ≥ 1.27×`
- **Nâng cấp vĩnh viễn:** **Màn Hình Cong — Quét Rộng 360** (`Kính VR`) — Mở rộng góc quét cận chiến lên **360°**, `+2` giáp, `+25` HP tối đa & `+12%` tầm đánh.
- **Form Sam:** Tiến hóa lên **`LV2 Bước 1` (`sam_lv2_s6_sheet.png`)** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Mekong Skimmer`, `River Snapper`, `Market Drone`.
- **NPC / Cơ chế đặc biệt:** **Ông lão lái ghe (`OldManBoatNpc`)** & **Thuyền trái cây (`MekongFruitBoat`)** — Sam bước lên ghe hộ tống ông lão vượt sông, vừa giữ vị trí trên boong vừa đánh đuổi thủy quái, hoàn thành nhận mảnh ghép S6 + giáp vai LV2.

### Màn 07 — `S7`: Rừng Tràm Trà Sư An Giang
![Stage S7 Preview](visual_guide_media/stage_preview_s7.png)
- **Scene / Thời lượng:** `missions/s7_tra_su_forest.tscn` · `145.0s`
- **Nâng cấp vĩnh viễn:** **Dual Pixel** (`Giày / AI Input Giúp`) — `+12%` tốc độ tấn công, `+15%` tốc độ di chuyển, `+4%` tỉ lệ chí mạng & `+0.15s` bất tử sau khi trúng đòn.
- **Form Sam:** Tiến hóa lên **`LV2 Bước 2` (`sam_lv2_s7_sheet.png`)** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Tra Su Snake` (rắn), `Tra Su Mosquito` (muỗi bay), `Tra Su Bee` (ong rừng).
- **Note cốt truyện & cơ chế:** Chiến đấu dưới tán rừng tràm ngập nước và gốc cây cổ thụ kỳ lạ để mở rương chứa mảnh ký ức S7 + giáp chân Dual Pixel LV2; KCC gửi lời cảnh báo về thử thách lớn phía trước.

### Màn 08 — `S8`: Hang Đá Cổ Thạch Động Hà Tiên
![Stage S8 Preview](visual_guide_media/stage_preview_s8.png)
- **Scene / Thời lượng:** `missions/s8_thach_dong_cave.tscn` · `150.0s`
- **Nâng cấp vĩnh viễn:** **Màn Hình Vô Cực** — Mở rộng vĩnh viễn góc nhìn camera chiến trường (`+0.14` zoom out) phát hiện kẻ địch ẩn nấp.
- **Form Sam:** **`LV2 Bước 2` (`sam_lv2_s7_sheet.png`)** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Cave Bat` (dơi hang), `Cavern Stalker` (quái ẩn), `Stalagmite Turret`.
- **Đồng minh / Boss:** **Neo (Đồng hành)** · **Boss iPhone 8**.
- **Note cốt truyện & cơ chế:** Quái ẩn tấn công bất ngờ buộc KCD nâng cấp mở rộng góc nhìn; Sam & Neo vượt đàn dơi hang đá ("mù nhưng không phế") rồi đối đầu **Boss iPhone 8** khiến Sam đau đầu nhận ra cảm giác quen thuộc mơ hồ.

---

## Vùng 4 — Chợ Điện Tử (`S9` – `S10`, `S20`)

### Màn 09 — `S9`: Bãi Phế Liệu Điện Tử
![Stage S9 Preview](visual_guide_media/stage_preview_s9.png)
- **Scene / Thời lượng:** `missions/s9_scrapyard.tscn` · `150.0s`
- **Nâng cấp vĩnh viễn:** **Khẩu Độ Kép** (`Eo 2 / 2 kiếm`) — `+12%` tốc độ tấn công toàn bộ vũ khí & `+1.5` giáp hông.
- **Form Sam:** Tiến hóa lên **`LV2 Bước 3` (`sam_lv2_s9_sheet.png`)** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Headless Scrapper` (quái không đầu), `Scrap Hound`, `Arc Welder`.
- **Note cốt truyện & cơ chế:** Đấu trường bãi phế liệu bo mạch & xác linh kiện điện tử; dọn sạch các đợt quái không đầu để nhận mảnh ghép S9 và lắp giáp hông LV2.

### Màn 10 — `S10`: Chợ Linh Kiện
![Stage S10 Preview](visual_guide_media/stage_preview_s10.png)
- **Scene / Thời lượng:** `missions/s10_component_market.tscn` · `155.0s`
- **Nâng cấp vĩnh viễn:** **Wireless Power Share** — Hồi máu tự động mặc định (`+1.2 HP/giây`) & `+1.5` giáp tay.
- **Form Sam:** Hoàn thiện **`LV2 Full` (`sam_lv2_full_sheet.png`)** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Rogue Merchant` (con buôn hung hãn), `Market Enforcer`, `Coil Turret`.
- **Đồng minh mới:** **F (Cơ bản)** chính thức gia nhập đội hình!
- **Note cốt truyện & cơ chế:** Sam lần đầu gặp F tại Chợ Linh Kiện, giải cứu F khỏi đám thương nhân nguy hiểm, mở rương trong cửa hàng lấy linh kiện tay hoàn tất 100% bộ Giáp LV2 và mảnh ghép S10.

### Màn 11 — `S20`: Phòng Nghiên Cứu Bỏ Hoang
![Stage S20 Preview](visual_guide_media/stage_preview_s20.png)
- **Scene / Thời lượng:** `missions/s20_abandoned_lab.tscn` · `160.0s`
- **Nâng cấp vĩnh viễn:** **120Hz** — Tăng `+15%` tốc độ tấn công cho mọi vũ khí & nhận **Chip lập trình**.
- **Form Sam:** **`LV2 Full`** + **Gươm S-Beam**.
- **Quái xuất hiện:** `Lab Phantom`, `Cryo Husk`, `Tesla Sentry`.
- **Đồng minh / Boss:** **Neo (Đã lên cấp)** + **F** · **Boss iPhone SE 2020**.
- **Note cốt truyện & cơ chế:** Xuất hiện **Rương ẩn khóa tới S22 (`S20LockedChest`)** chứa manh mối Giáp mới; bộ ba Sam–Neo–F hạ gục Boss iPhone SE 2020 nâng cấp khi ký ức của Sam bắt đầu dần quay trở lại.

---

## Vùng 5 — Thành Phố Về Đêm (`S21` – `S23`)

### Màn 12 — `S21`: Đường Hầm Tối Bitexco
![Stage S21 Preview](visual_guide_media/stage_preview_s21.png)
- **Scene / Thời lượng:** `missions/s21_bitexco_tunnel.tscn` · `160.0s`
- **Nâng cấp vĩnh viễn:** **S-Pen** (`Di vật của Neo`) — Mở khóa vũ khí tầm xa **Súng S-Pen** & `+1.5` giáp.
- **Form Sam:** **`LV2 Full`** → chuyển sang cầm **Súng S-Pen** (`weapon_held_s_pen_sheet.png`).
- **Quái xuất hiện:** `Tunnel Ambusher`, `Shadow Drone`, `Riot Mech`.
- **Note cốt truyện & cơ chế:** Điểm ngoặt cảm xúc lớn nhất chiến dịch — cuối đường hầm tối nhìn thấy tháp Bitexco, trận phục kích cực mạnh ập tới; **Neo đẩy Sam ra hứng trọn đòn chí mạng**, trao lại **Súng S-Pen & Chip nhớ** ("Hãy cầm lấy nó và đi tìm lại ký ức của cô"), KCC/KCD đột ngột biến mất. Sam cùng F nén đau thương dùng S-Pen quét sạch tàn quân.

### Màn 13 — `S22`: Nóc Tòa Nhà Bitexco, Marina, Landmark
![Stage S22 Preview](visual_guide_media/stage_preview_s22.png)
- **Scene / Thời lượng:** `missions/s22_city_rooftops.tscn` · `165.0s`
- **Nâng cấp vĩnh viễn:** **Thay giáp & Combo bắn** (`Giáp 3`) — Chuyển hoàn toàn sang **Giáp LV3** (`+3.0` giáp, `+12%` sát thương) & mở Combo bắn S-Pen.
- **Form Sam:** `LV2 Full` → thay hoàn toàn sang **`LV3 Chiến Binh` (`sam_lv3_sheet.png`)** + **Súng S-Pen**!
- **Quái xuất hiện:** `Rooftop Glider`, `Cyber Ninja`, `Sniper Drone`.
- **Mini-Boss:** **Xiaomi 13 Ultra** (C-Brand).
- **Note cốt truyện & cơ chế:** Sam & F truy tìm KCC qua nóc 3 tòa nhà biểu tượng (Bitexco, Marina, Landmark), hạ Mini-Boss **Xiaomi 13 Ultra**, mở rương tại tòa Marina lấy **Giáp 3**, rồi kích hoạt **Cổng Quay Về S1** (`pending_s1_return_ceremony`) để tự hồi máu và trang bị trọn bộ Giáp LV3 tại phòng R&D cũ.

### Màn 14 — `S23`: Chợ Bến Thành Về Đêm
![Stage S23 Preview](visual_guide_media/stage_preview_s23.png)
- **Scene / Thời lượng:** `missions/s23_ben_thanh_night.tscn` · `170.0s`
- **Nâng cấp vĩnh viễn:** **Chiến thần bóng đêm + 200MP** (`Khả năng phát sáng`) — Kích hoạt quầng sáng **Nightography** xua bóng tối chiến trường & `+5%` tỉ lệ chí mạng.
- **Form Sam:** **`LV3 Chiến Binh`** + **Súng S-Pen**.
- **Quái xuất hiện:** `Night Stalker`, `Neon Phantom`, `Signal Turret`.
- **Đồng minh / Boss:** **F (Form Nâng Cấp)** · **Boss iPhone 15**.
- **Note cốt truyện & cơ chế:** Bản đồ đêm Chợ Bến Thành kết hợp hệ thống ánh sáng Nightography; Sam full Giáp LV3 cùng F bản nâng cấp hạ gục **Boss iPhone 15** và phát hiện tháp phát tín hiệu dẫn thẳng tới Hang Ổ iPhone.

---

## Vùng 6 — Hang Ổ Của iPhone (`S24` – `S26`)

### Màn 15 — `S24`: Thành Phố Dẫn Vào Hang Ổ
![Stage S24 Preview](visual_guide_media/stage_preview_s24.png)
- **Scene / Thời lượng:** `missions/s24_lair_approach.tscn` · `175.0s`
- **Nâng cấp vĩnh viễn:** **Kỷ Nguyên Galaxy AI** (`Drone hỗ trợ`) — Mở khóa **Drone Galaxy AI** bắn plasma & đánh dấu mục tiêu (`+15%` DMG nhận vào), đồng thời không còn phụ thuộc KCC để nâng cấp.
- **Form Sam:** **`LV3 Chiến Binh`** + **Súng S-Pen** + **Drone Galaxy AI**.
- **Quái xuất hiện:** `IP Sentinel`, `Firewall Hound`, `Orbital Turret`.
- **Mini-Boss:** **2 Hộ Vệ Thành Phố (`City Warden A` & `City Warden B`)**.
- **Note cốt truyện & cơ chế:** Đột kích hành lang công nghệ cao dẫn vào hang ổ, hạ liên tiếp 2 Hộ Vệ Thành Phố để thức tỉnh trợ lý **Galaxy AI**.

### Màn 16 — `S25`: Phòng Nghiên Cứu Cũ (Hội Ngộ)
![Stage S25 Preview](visual_guide_media/stage_preview_s25.png)
- **Scene / Thời lượng:** `missions/s25_old_rd_reunion.tscn` · `175.0s`
- **Nâng cấp vĩnh viễn:** **Khung viền Titanium** (`Khiên kim loại`) — Nâng cấp khiên S6 lên Titanium (`+3.0` giáp, `+40` HP tối đa, giảm **50% sát thương đòn Boss** mỗi 5 giây).
- **Form Sam:** **`LV3 Chiến Binh`** + **Súng S-Pen** + **Drone Galaxy AI**.
- **Quái xuất hiện:** `Corrupted Guard`, `Titan Drone`, `Pulse Turret`.
- **Dual Boss (Không tử vong):** **Neo Mắt Đỏ (`NeoS25Boss`)** + **KCD Cuồng Nộ (`KcdEnragedBoss`)**.
- **Note cốt truyện & cơ chế:** Sam trọng thương cùng F & Galaxy AI quay về phòng nghiên cứu cũ ở chợ công nghệ sửa chữa thì đụng độ Neo mắt đỏ mất trí và KCD phát điên. Khi đạt ngưỡng trận đấu, Sam làm rơi **Chip nhớ của Neo** khiến giao chiến dừng lại, cả Neo lẫn KCD hồi tỉnh hoàn toàn, Sam nhớ lại toàn bộ ký ức và cả nhóm hội quân tổng tiến công.

### Màn 17 — `S26`: Hang Ổ IP (Chòm Sao Orion)
![Stage S26 Preview](visual_guide_media/stage_preview_s26.png)
- **Scene / Thời lượng:** `missions/s26_ip_lair.tscn` · `180.0s`
- **Nâng cấp vĩnh viễn:** **Privacy Display — Bộ Đệm Pha Ngắn** (`Bộ Đệm Pha Ngắn`) — Tích hợp vĩnh viễn **Bộ Đệm Pha Ngắn** (`+0.45s` bất tử sau khi trúng đòn, tránh bị sốc sát thương liên tiếp).
- **Form Sam:** **`LV3 Chiến Binh`** + **Súng S-Pen** + **Drone Galaxy AI**.
- **Quái xuất hiện:** `IP Sentinel`, `Titanium Golem`, `Prism Turret` + cặp Lair Wardens.
- **Đồng minh:** Đủ đội hình **Sam + F (Nâng cấp) + Neo (Hồi tỉnh) + Galaxy AI**.
- **Note cốt truyện & cơ chế:** Chiến trường dày đặc quái bậc cao và các hộ vệ lõi hang ổ; chiến thắng vang dội khai mở cổng ánh sáng **Chòm Sao Orion** rực sáng tiến thẳng vào Phòng Boss cuối.

---

## Vùng 7 — Phòng Boss Chung Kết (`S27`)

### Màn 18 — `S27`: LIVEEVENT UNPACKED
![Stage S27 Preview](visual_guide_media/stage_preview_s27.png)
- **Scene / Thời lượng:** `missions/s27_liveevent_unpacked.tscn` · `180.0s` · `CampaignScaler: lên tới 4.76×`
- **Nâng cấp vĩnh viễn:** **LIVEEVENT UNPACKED — Mở khóa Kỷ Nguyên Galaxy Mới** (`+20%` sát thương toàn diện & `+50` HP tối đa vĩnh viễn).
- **Form Sam:** **`LV3 Chiến Binh`** + **Súng S-Pen** + **Drone Galaxy AI** + full nâng cấp `S1–S26`.
- **Quái hộ tống:** `IP Sentinel`, `Titanium Golem`, `Prism Turret`.
- **Final Boss:** **iPhone Duo / iPhone 18 Pro Max** (3 Phase!).
- **Note cốt truyện & cơ chế:** Sân khấu sự kiện công nghệ tối thượng với đủ bộ tứ Sam–F–Neo–Galaxy AI đối đầu trùm cuối 3 giai đoạn để khép lại toàn bộ hành trình 18 thế hệ Galaxy S.

---

# Phần 3 — Hồ Sơ Hình Ảnh & Chiêu Thức Toàn Bộ Boss / Mini-Boss

## Bảng Tổng Quan Nhanh (10 Cụm / 12 Thực Thể)

| # | Màn | Tên Boss / Mini-Boss | Base HP *(trước scale)* | Loại trận đấu | Cơ chế / Ghi chú nổi bật |
| :-: | :-: | :--- | :---: | :---: | :--- |
| 01 | `S1` | **HTC One M7** | `1.040` | Tiêu diệt | Đấm cận chiến, Nhảy dậm BoomSound, Húc Bull-Rush |
| 02 | `S2` | **Neo (Sảnh Thoát)** | `2.520` | **Không tử vong** | HP=0 ngừng đánh, hội thoại hòa giải canon, mở Sảnh Thoát |
| 03 | `S5` | **Thủ Lĩnh Cầu Rồng** | `720` | Tiêu diệt | Enrage `< 50%` HP phun lửa quạt 5 luồng + nhảy nổ tro |
| 04 | `S8` | **iPhone 8** | `920` | Tiêu diệt | Sóng nút Home, bắn mảnh kính quạt, lướt húc trong hang đá |
| 05 | `S20` | **iPhone SE 2020** | `1.480` | Tiêu diệt | A13 Bionic ép xung: Lướt đôi siêu tốc & 3 tia plasma |
| 06 | `S22` | **Xiaomi 13 Ultra** | `1.650` | Mini-Boss | Đèn Flash Leica nổ tròn & tia Laser ống kính xoay vòng |
| 07 | `S23` | **iPhone 15** | `1.950` | Tiêu diệt | Dậm khung Titan, tia đôi USB-C & sóng xung Dynamic Island |
| 08 | `S24/S26` | **City Warden A & B** | `1.420 × 2` | Mini-Boss Đôi | A áp sát cận chiến + B hỏa lực tầm xa trấn cửa hang ổ |
| 09 | `S25` | **Neo Mắt Đỏ + KCD Cuồng Nộ** | `1.800` + `2.000` | **Không tử vong** | Rơi chip nhớ Neo giữa trận → hồi tỉnh cả hai & hội ngộ |
| 10 | `S27` | **iPhone Duo / iPhone 18 Pro Max** | `3.600` | **Final Boss (3 Phase)** | Laser Đảo Động → Ảo ảnh Duo → Titanium Overdrive Spiral |

---

### Boss 01 — HTC One M7 (`Màn S1`)
![Boss 01 HTC M7](visual_guide_media/boss_01_htc_m7.png)
- **File:** `actors/bosses/htc_m7_boss.gd` · `assets/sprites/htc_m7_sheet.png` (`768×384`, 4×2) · **Base HP:** `1.040`.
- **Chiêu thức:** (1) *Melee Punch* quét cung rộng cận chiến; (2) *Leap Slam + BoomSound Shockwave* nhảy dậm vòng sóng âm có vòng cảnh báo; (3) *Bull-Rush Charge* húc thẳng tốc độ cao kèm khoảng nghỉ hồi sức khi đụng tường.

### Boss 02 — Neo: Chiến Binh Trấn Giữ Sảnh Thoát (`Màn S2`)
![Boss 02 Neo S2](visual_guide_media/boss_02_neo_s2.png)
- **File:** `actors/bosses/neo_boss.gd` · `neo_portrait.png` + `neo_sheet.png` (`768×576`, 4×3) · **Base HP:** `2.520`.
- **Chiêu thức:** Lướt tốc độ cao (`540 px/s`) có vạch báo trước + phóng quạt 3 sóng kiếm bán nguyệt (`neo_slash_wave.png`).
- **Quy tắc cốt truyện đã chốt:** Khi HP chạm `0`, Neo **tuyệt đối không chết / không bị xóa**, lập tức xóa sạch đạn/bẫy, chuyển hội thoại hòa giải chuẩn nguyên văn và mở Sảnh Thoát.

### Boss 03 — Thủ Lĩnh Cầu Rồng (`Màn S5`)
![Boss 03 Dragon Bridge](visual_guide_media/boss_03_dragon_bridge.png)
- **File:** `actors/bosses/dragon_bridge_boss.gd` · `dragon_bridge_boss_sheet.png` (`768×384`, 4×2) · **Base HP:** `720`.
- **Chiêu thức:** Cào móng vuốt, nhảy dậm tạo vòng nổ tro và phun cầu lửa (`dragon_fire_wave.png`). Dưới **50% HP** kích hoạt *Enrage*: tăng tốc độ ra đòn và phun lửa quạt **5 luồng** phủ rộng mặt cầu.

### Boss 04 — iPhone 8 (`Màn S8`)
![Boss 04 iPhone 8](visual_guide_media/boss_04_iphone_8.png)
- **File:** `actors/bosses/iphone_8_boss.gd` · `boss_iphone_8_portrait.png` + `boss_iphone_8_sheet.png` (`768×576`, 4×3) · **Base HP:** `920` *(nhân `CampaignScaler`)*.
- **Chiêu thức:** *Home-Button Shockwave Slam*, bắn quạt mảnh kính *Glass-Shatter Burst* và *Dash Charge* trong không gian hang đá cổ Thạch Động Hà Tiên.

### Boss 05 — iPhone SE 2020 (`Màn S20`)
![Boss 05 iPhone SE 2020](visual_guide_media/boss_05_iphone_se_2020.png)
- **File:** `actors/bosses/iphone_se_2020_boss.gd` · `boss_iphone_se_2020_portrait.png` + `boss_iphone_se_2020_sheet.png` (`768×576`, 4×3) · **Base HP:** `1.480` *(nhân `CampaignScaler`)*.
- **Chiêu thức:** Phiên bản nâng cấp lõi A13 Bionic ép xung — tung *High-Speed Double Dash* liên tiếp, quạt 3 tia plasma và sóng xung dậm đất; là trận khiến Sam nhận ra kẻ thù quen mặt trước kia.

### Mini-Boss 06 — Xiaomi 13 Ultra (`Màn S22`)
![Mini-Boss 06 Xiaomi 13 Ultra](visual_guide_media/boss_06_xiaomi_13_ultra.png)
- **File:** `actors/bosses/xiaomi_13_ultra_boss.gd` · `boss_xiaomi_13_ultra_portrait.png` + `boss_xiaomi_13_ultra_sheet.png` (`768×576`, 4×3) · **Base HP:** `1.650` *(nhân `CampaignScaler`)*.
- **Chiêu thức:** Thiết kế cụm camera Leica tròn đặc trưng — tung đòn *Camera-Flash Radial Burst* chớp sáng tỏa tròn, *Rotating Lens Laser Sweep* quét tia laser xoay 360° và dậm mạnh trên nóc tòa nhà Marina.

### Boss 07 — iPhone 15 (`Màn S23`)
![Boss 07 iPhone 15](visual_guide_media/boss_07_iphone_15.png)
- **File:** `actors/bosses/iphone_15_boss.gd` · `boss_iphone_15_portrait.png` + `boss_iphone_15_sheet.png` (`768×576`, 4×3) · **Base HP:** `1.950` *(nhân `CampaignScaler`)*.
- **Chiêu thức:** *Titanium Slam* dậm khung Titan, bắn tia đôi *USB-C Dual Beam* và sóng xung *Dynamic Island Pulse* giữa Chợ Bến Thành về đêm; hạ gục mở đường lần theo tín hiệu tới Hang Ổ iPhone.

### Mini-Boss 08 — Hộ Vệ Thành Phố A & B (`Màn S24` & `S26`)
![Mini-Boss 08 City Wardens A and B](visual_guide_media/boss_08_city_wardens.png)
- **File:** `actors/bosses/city_warden_boss.gd` · `boss_city_warden_{a,b}_portrait.png` + `sheet.png` (`768×576`, 4×3) · **Base HP:** `1.420` mỗi con *(nhân `CampaignScaler`)*.
- **Chiêu thức:** Cặp hộ vệ trấn giữ tuyến phố vào Hang Ổ (`S24`) và xuất hiện lại với vai trò Lair Wardens (`S26`) — Warden A chuyên áp sát đột kích, Warden B bắn áp chế tầm xa.

### Dual Boss 09 — Neo Mắt Đỏ & KCD Cuồng Nộ (`Màn S25` — Không Tử Vong)
![Dual Boss 09 S25 Neo Red Eye and KCD Enraged](visual_guide_media/boss_09_s25_neo_kcd_dual.png)
- **File:** `actors/bosses/neo_s25_boss.gd` (`1.800` Base HP) & `actors/bosses/kcd_enraged_boss.gd` (`2.000` Base HP) · `neo_red_eye_*` & `boss_kcd_enraged_*`.
- **Chiêu thức:** Trận chiến đôi áp lực cao (Neo mắt đỏ lướt chém tốc độ cao phối hợp KCD cuồng nộ húc nặng & dậm địa chấn — mọi đòn đều gắn cờ `is_boss_attack` để **Khiên Titanium S25** phát huy tác dụng giảm 50% sát thương!).
- **Cơ chế đặc biệt:** **Không bao giờ tử vong** — khi kích hoạt ngưỡng rơi **Chip nhớ của Neo** (`neo_memory_chip.png`), cả 2 boss ngừng đánh ngay lập tức, Neo trở về mắt xanh bình thường, KCD tỉnh táo lại, khôi phục toàn bộ ký ức Sam và trao mảnh ghép S25.

### Final Boss 10 — iPhone Duo / iPhone 18 Pro Max (`Màn S27 — LIVEEVENT UNPACKED`)
![Final Boss 10 iPhone 18 Pro Max](visual_guide_media/boss_10_iphone_18_pro_max.png)
- **File:** `actors/bosses/iphone_18_pro_max_boss.gd` · `boss_iphone_18_pro_max_portrait.png` + `boss_iphone_18_pro_max_sheet.png` (`768×576`, 4×3) · **Base HP:** `3.600` *(nhân `CampaignScaler` tới `~4.76×` và hệ số độ khó!)*.
- **Cấu trúc 3 Phase đỉnh cao:**
  - **Phase 1 (`> 66% HP`):** *Dynamic Island Laser Sweep* quét tia năng lượng dài & *Camera Barrage* xả đạn từ cụm ống kính.
  - **Phase 2 (`≤ 66% HP`):** *Duo Split Illusions* phân tách ảo ảnh kép kết hợp *Crossfire Dash* cắt chéo đấu trường.
  - **Phase 3 (`≤ 33% HP`):** *Titanium Overdrive Spiral* bắn đạn xoắn ốc toàn sân khấu & *Rapid Slam* liên hoàn — đòi hỏi Sam tận dụng đồng bộ **Quét Rộng 360° S6**, **Dual Pixel S7**, **Khiên Titanium S25** và **Privacy Display S26** cùng đồng đội F, Neo & Galaxy AI!

---

# Phần 4 — Tóm Tắt Cơ Chế Scale Độ Khó (`CampaignScaler`)

> [!IMPORTANT]
> Để game không bị quá dễ khi Sam tích lũy nhiều nâng cấp vĩnh viễn từ `S6` đến `S27`, hệ thống `systems/run/campaign_scaler.gd` tự động cân bằng dựa trên cả **Bậc màn (`tier`)** lẫn **Tổng điểm sức mạnh nâng cấp vĩnh viễn Sam đã mở (`p`)**:

- **`S1 – S5`:** Giữ nguyên chính xác **`1.00×`** (không làm xáo trộn độ khó đã tinh chỉnh ở Giai đoạn 1–2).
- **`S6 → S27` (Cân bằng 2 chiều — Đánh sướng tay, quái nguy hiểm thật sự, không bịch bông):**
  - **Sát thương Sam & Đồng minh (`player_dmg_mult`):** Tăng mạnh `1.88×` (S6) → `6.8×` (S10) → `10.9×` (S21) → **`28.7×` (S27)** giúp con số sát thương nhảy lên **hàng trăm → hàng nghìn (`1,800–5,500+!`)** cực kỳ đã mắt kèm định dạng dấu phẩy + màu sắc/kích cỡ leo thang.
  - **HP Quái & Boss:** Quái thường tăng đồng nhịp với sát thương Sam (`~1–3` đòn hạ gục, tuyệt đối không trâu máu gây ngán); Boss tăng lên tới **`~132,600 HP`** ở S27 cho nhịp đấu ~15–25s kịch tính.
  - **Sát thương Quái & Boss (`enemy_dmg_mult`) + HP Sam (`player_hp_mult`):** Mở khóa trần sát thương quái lên tới **`7.50×`** (đồng hành cùng HP Sam tăng lên **`~750–1,100 HP`**) giúp đòn đánh quái & Boss màn cuối **thấm thật sự** (xuyên giáp gây `15%–25%` máu/đòn), đòi hỏi né đòn, hồi máu và tận dụng Khiên Titanium S25 + Bộ Đệm Pha Ngắn S26!
- **Tách biệt sạch với chế độ Độ khó (`Easy` / `Normal` / `Hard` / `Nightmare`)** và `apply_curse_multiplier()`, tự động reset sạch khi tái sử dụng quái trong Object Pool.
