# Hướng Dẫn Dành Cho Đồng Nghiệp — Chronicles of S

Tài liệu này hướng dẫn từng bước cho đồng nghiệp tham gia phát triển **Chronicles of S** trên máy **Windows + Godot 4.7.2 + Antigravity** (không yêu cầu cài Git). Quy trình này giúp bạn làm việc trên **4 mảng nội dung** (**Map**, **VFX**, **Quái vật**, **Âm thanh**), giữ đồng bộ tuyệt đối với phong cách đồ họa **Hi-Bit 2D Arcade Cel-Shaded HD**, tự kiểm tra lỗi trước khi gửi, và đóng gói gọn phần thay đổi gửi lại cho chủ dự án.

---

## 0. Yêu cầu môi trường trên máy Windows

Trước khi bắt đầu, hãy chuẩn bị sẵn trên máy Windows 10/11 (x86_64):

1. **Godot Engine `4.7.2.stable`** (bản Standard GDScript):
   - Đặt `Godot.exe` (hoặc `Godot_v4.7.2-stable_win64.exe`) ở bất kỳ thư mục nào trên máy bạn.
   - Không cần đặt cố định một đường dẫn chung — script thiết lập sẽ lưu đường dẫn cục bộ riêng của máy bạn.
2. **Python 3** (khuyến nghị Python 3.10+):
   - Toàn bộ các công cụ cộng tác trong `tools/collab/` chỉ dùng **thư viện chuẩn Python (stdlib)**, chạy được ngay không cần cài gói ngoài.
   - Nếu bạn trực tiếp chạy script xử lý ảnh `.agents/skills/chronicles-of-s-art-pipeline/scripts/process_art_sheet.py` (tách nền chroma-key, cắt grid spritesheet, hòa màu tile 2×2, kiểm tra mipmap), hãy cài thêm `Pillow` và `numpy`:
     ```powershell
     python -m pip install pillow numpy
     ```
3. **Antigravity**:
   - Đã đăng nhập và sẵn sàng mở thư mục dự án làm workspace.
4. **PowerShell 5.1+** (có sẵn trên Windows 10/11). *Không bắt buộc phải cài Git.*

---

## Bước 1: Giải nén gói Starter & thiết lập môi trường cục bộ

1. Nhận file nén từ chủ dự án (dạng `chronicles_of_s_starter_<YYYYMMDD>.zip`) và giải nén vào một thư mục trên máy bạn (ví dụ một đường dẫn ngắn, sạch sẽ như `...\chronicles_of_s\`).
2. Mở **PowerShell** tại thư mục gốc dự án (**thư mục chứa file `project.godot`**).
3. Chạy lệnh thiết lập:
   ```powershell
   powershell -ExecutionPolicy Bypass -File ".\tools\collab\setup_env.ps1"
   ```
   Hoặc truyền sẵn đường dẫn nếu muốn bỏ qua bước nhập tay:
   ```powershell
   .\tools\collab\setup_env.ps1 [-GodotExe <path>] [-PythonExe <path>] [-SkipImport]
   ```
   Ví dụ:
   ```powershell
   .\tools\collab\setup_env.ps1 -GodotExe "D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
   ```

**Script `setup_env.ps1` sẽ tự động làm gì?**
- Tìm `GodotExe` và `PythonExe` theo thứ tự ưu tiên: tham số CLI (`-GodotExe` / `-PythonExe`) → biến môi trường (`GODOT_EXE` / `PYTHON_EXE`) → file cấu hình cục bộ → `PATH` / thư mục cài đặt phổ biến → hoặc hỏi tương tác nếu chưa thấy.
- Lưu đường dẫn riêng của máy bạn vào **`.agent_out/collab/local_paths.json`** (file này bị `.gitignore` bỏ qua và **không bao giờ** bị đóng gói vào patch gửi đi).
- Tự động chạy pre-warm `--import` (2 lượt nếu chưa có `.godot/imported/`) và kiểm tra lại `window/stretch/aspect="keep"` trong `project.godot` còn nguyên vẹn.

> **Mẹo**: Nếu chỉ muốn cấu hình đường dẫn mà chưa muốn chờ Godot `--import` ngay, thêm cờ `-SkipImport`.

---

## Bước 2: Mở đúng thư mục gốc trong Antigravity & xác minh Rules/Skills

### Tại sao PHẢI mở trực tiếp thư mục `chronicles_of_s`?
Dự án hiện **chưa khởi tạo thư mục `.git/`**. Antigravity chỉ tự động nạp bộ quy tắc và kỹ năng cục bộ của dự án (`.agents/rules/` và `.agents/skills/`) dựa trên **thư mục gốc workspace đang mở**.
- **ĐÚNG**: Mở thẳng thư mục chứa `project.godot` (ví dụ `...\chronicles_of_s`) làm workspace root trong Antigravity.
- **SAI**: Mở thư mục cha ở ngoài (nơi chứa nhiều dự án khác) hoặc mở một thư mục con bên trong (`missions/`, `assets/`), vì khi đó Antigravity sẽ **không** tự nạp `.agents/rules/` và `.agents/skills/`.

Khi mở đúng thư mục gốc, bạn **không cần cài thêm bất kỳ global skill nào** ở máy cá nhân — toàn bộ quy tắc và quy trình chuẩn đã nằm sẵn trong dự án.

### Kiểm tra AI đã nhận đủ Rules & Skills
Trong khung chat Antigravity mới, bạn có thể hỏi nhanh AI: *"Liệt kê các rule và skill cục bộ của dự án Chronicles of S mà bạn đang áp dụng"*. AI cần nhận diện đầy đủ:
- **2 Rules tự động bật (`always_on`)** trong `.agents/rules/`:
  1. `00-chronicles-core.md` — Khóa phong cách Hi-Bit 2D Arcade Cel-Shaded HD, độ phân giải dọc `1080×1920`, `aspect="keep"`, `GL Compatibility`, 18 màn `S1..S10, S20..S27`, 4 audio bus, shader `hit_flash`, và cấm ghi đường dẫn máy cá nhân vào code/config.
  2. `10-collab-boundaries.md` — Ranh giới 3 vùng chỉnh sửa (Vùng A/B/C), quy chuẩn `.import` & tham chiếu `res://assets/...`, và quy trình kiểm tra trước khi gửi patch.
- **5 Skills chuyên biệt** trong `.agents/skills/`:
  1. `chronicles-of-s-art-pipeline` (kèm 3 ảnh chuẩn North Star trong `resources/` và `scripts/process_art_sheet.py`)
  2. `chronicles-map-design` (kèm `references/stage_biome_specs.md`)
  3. `chronicles-vfx-pipeline`
  4. `chronicles-monster-design`
  5. `chronicles-audio-pipeline`

---

## Bước 3: Ranh giới chỉnh sửa (Vùng A / Vùng B / Vùng C)

Hệ thống cộng tác (`tools/collab/collab_policy.json`) áp dụng thứ tự ưu tiên nghiêm ngặt: **`Vùng C > Vùng B > Vùng A`**. Nghĩa là nếu một file thuộc Vùng C, nó luôn bị khóa bảo vệ dù đường dẫn có khớp mẫu rộng hơn ở Vùng A hoặc B.

### Vùng A — Tự do chỉnh sửa (4 mảng công việc chính)
| Mảng | Các đường dẫn được phép tạo mới / chỉnh sửa |
|---|---|
| **Map** | `missions/s*.gd`, `missions/s*.tscn`, `data/missions/*.tres`, `data/waves/*.tres`, `assets/tiles/**`, `assets/sprites/prop_*`, `assets/sprites/dn_*`, `assets/sprites/dn_s5_*`, `assets/sprites/dn_vehicle_*`, `assets/sprites/rd_*_prop*`, `assets/sprites/exit_gate*`, `assets/sprites/orion_gate*`, `assets/sprites/s1_return_portal*`, `world/**` |
| **VFX** | `assets/vfx/**`, `combat/effects/**`, `combat/weapons/neon_vfx_layer.gd`, `combat/weapons/pixelfx_vfx_library.gd`, `systems/vfx/**`, `shaders/*.gdshader`, `shaders/*.gdshader.uid`, `assets/sprites/s_beam_slash*`, `assets/sprites/s_pen_slash*`, `assets/sprites/neo_slash_wave*`, `assets/sprites/dragon_fire_wave*` |
| **Quái vật & Boss** | `data/enemies/*.tres`, `actors/enemies/**`, `actors/bosses/**`, `assets/sprites/enemy_*`, `assets/sprites/boss_*`, `assets/sprites/*_sheet.png*` *(riêng `sam_*` và `weapon_held_*` vẫn bị Vùng C khóa bảo vệ)* |
| **Âm thanh** | `assets/audio/**`, `systems/audio/audio_manager.gd`, `systems/audio/audio_manager.gd.uid` |
| **Nhật ký tài nguyên** | `assets/ASSET_MANIFEST.md` |

### Vùng B — Có kiểm soát (`[REVIEW_REQUIRED]`)
Bạn có thể chỉnh sửa khi cần đăng ký nội dung mới, nhưng chủ dự án sẽ xem kỹ diff lúc nhập patch:
- `systems/campaign/campaign_catalog.gd` (+ `.uid`): **Chỉ** được đăng ký thêm phần tử vào `ENEMY_RESOURCE_PATHS`, `WAVE_RESOURCE_PATHS`, `MISSION_RESOURCE_PATHS`, `DIALOGUE_RESOURCE_PATHS`. **Tuyệt đối không** xóa các màn `s1..s10, s20..s27`, **không** thêm `s11..s19`, và **giữ nguyên** số lượng `18` nâng cấp vĩnh viễn + `37` nâng cấp trong lượt.
- `systems/campaign/scene_router.gd` (+ `.uid`), `missions/mission_controller_base.gd` (+ `.uid`).
- `data/dialogue/*.tres`, `data/upgrades/*.tres`, `data/weapons/*.tres`.
- `assets/icons/**`, `assets/ui/**`.

### Vùng C — Vùng CẤM SỬA (Khóa bảo vệ tuyệt đối)
Nếu sửa nhầm bất kỳ file nào dưới đây, lệnh `pack_my_changes.ps1` sẽ **chặn đóng gói** để bảo vệ dự án:
- Cấu hình & khung dự án: `project.godot`, `default_bus_layout.tres`, `export_presets.cfg`, `AGENTS.md`, `README.md`, `.agents/**`, `.gitignore`.
- Hệ thống lõi & tiến trình: `systems/save/**`, `systems/run/**`, `systems/i18n/**`, `systems/campaign/campaign_progress.gd`, `systems/debug/**`.
- Nhân vật chính **Sam** & vũ khí gốc của Sam: `actors/sam/**`, `assets/sprites/sam_*`, `assets/sprites/weapon_held_*`, `assets/sprites/s1_awakening_*`, `combat/weapons/{crowbar,s_beam,s_pen,galaxy_ai_drone}_weapon.gd*`, `combat/weapons/tech_arsenal.gd*`.
- Giao diện, kiểm thử & hạ tầng cộng tác: `ui/**`, `tests/**`, `addons/**`, `tools/collab/**`, `docs/**`.

---

## Bước 4: Quy trình thao tác & Checklist phong cách theo 4 mảng

> **Nguyên tắc vàng cho mọi asset mới**:
> 1. Phong cách bắt buộc: **Hi-Bit 2D Arcade Cel-Shaded HD** — nét viền xanh navy đậm `#14192E` / `#080714`, tô khối cel-shading 2–3 sắc độ gọn gàng, ảnh **24-bit RGBA** sắc nét. **Cấm tuyệt đối** pixel art thô 8-bit/16-bit, dithering, nén bảng màu indexed (`color_type == 3`), hoặc phóng to `NEAREST` trên art HD.
> 2. Mọi file ảnh `.png`, âm thanh `.wav`/`.ogg`, font `.ttf`/`.otf` trong `assets/` **PHẢI có file `.import` đi kèm**, và **PHẢI xuất hiện nguyên văn chuỗi `res://assets/...`** trong ít nhất một file `.gd` / `.tscn` / `.tres` / `.cfg` / `.gdshader` / `project.godot` (quy tắc của test `test_t2_f8_04`).
> 3. Mọi ảnh PNG có cạnh `>= 64px` **PHẢI** bật `mipmaps/generate=true` trong `.png.import` và dùng `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`texture_filter = 4` trong `.tscn`).

### Công cụ xử lý ảnh chuẩn `process_art_sheet.py`
Sau khi bạn (hoặc AI) chuẩn bị file PNG gốc (sinh từ công cụ tạo ảnh hoặc vẽ tay), xử lý qua script tích hợp sẵn trong dự án:
```powershell
# 1. Tách nền chroma-key (xanh lá #00FF00 hoặc tím #FF00FF), khử viền lem, bleed RGB & resize RGBA
python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py key-sprite <in.png> -o <out.png> --key green

# 2. Cắt & căn giữa lưới spritesheet (4x1, 4x2, 4x3, 8x3)
python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py slice-grid <in.png> --out <out.png> --cols 4 --rows 1 --cell-size 256x256

# 3. Chuẩn hóa tile atlas 2x2 (khử dốc sáng, đồng bộ màu 4 ô, khóa viền seamless 4px)
python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py process-tile-2x2 <in.png> -o <out.png> --tile-size 256

# 4. Kiểm tra / tự cập nhật mipmaps/generate=true cho .png.import (>= 64px)
python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py ensure-import assets --recursive --fix
```

### Checklist nhanh theo từng mảng

#### 1. Mảng Map (`chronicles-map-design`)
- **Tile sàn/tường**: Chuẩn **4× HD** (`256×256` cho mỗi ô `64px` thế giới; `512×512` cho atlas `2×2`), gắn lên `TileMapLayer` với `scale = Vector2(0.25, 0.25)` và `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`.
- **Góc nhìn**: Sàn/đường/nước vẽ **top-down** (xe cộ đi dọc Cầu Rồng S5 hướng thẳng **LÊN / BẮC**). Vật cản, đạo cụ, nhà cửa, xe cộ đi ngang (S3) vẽ **góc nhìn 3/4 (~40°)**.
- **Tỷ lệ so với Sam (`112px` cell / cao đứng `~82px`)**:
  - Vật che ngang eo/ngực (bàn console, rào chắn, thùng): `88–114px`.
  - Trụ/cột/tủ cao: `116–150px`; cổng lớn: `~156px`; vật phá hủy được: `68px`.
  - Cây cọ/cột đèn: `250–264px`.
  - Xe đi ngang (S3): xe máy `92px`, ô tô `166px`, xe buýt `232px`. Xe top-down trên cầu (S5): xe máy `86px`, ô tô `132px`, xe buýt `208px`.
- **Khởi tạo vật cản**: Dùng `_create_landmark_obstacle(..., visual_scale_mult)` trong `MissionControllerBase` để giữ hitbox chân nhỏ gọn, không làm kẹt đường thả diều của Sam.

#### 2. Mảng VFX (`chronicles-vfx-pipeline`)
- **Hỗ trợ chế độ VFX**: Tương thích `CampaignProgress.VALID_VFX_STYLES` (`"pixelfx"`, `"sprite"`, `"neon"`, `"hybrid"`, mặc định `"pixelfx"`). Pipeline chạy ở chế độ LDR (`use_hdr_2d = false`).
- **Tối ưu & tái sử dụng**: Dùng pool sẵn trong `NeonVfxLayer` (`MAX_RINGS=32`, `MAX_PUFFS=40`, `MAX_SPARKS=80`) hoặc `PixelFxBatchLayer` (`MAX_ACTIVE=96`), tránh tạo node rò rỉ bộ nhớ hoặc `PointLight2D` tràn màn hình (ưu tiên `NeoTitanLighting.attach_additive_glow`).
- **Bất biến ánh sáng & shader**:
  - `shaders/hit_flash.gdshader` **bắt buộc giữ** `vec4 base_col = COLOR;` (tuyệt đối không viết `tex * COLOR` vì sẽ làm tối bình phương màu trong Godot 4 `canvas_item`).
  - Giữ `NeoTitanLighting.DEFAULT_AMBIENT = Color(1, 1, 1, 1)` và `Sam.NeoPointLight.energy == 0.0`.
  - Mọi hiệu ứng chớp sáng / rung màn hình phải tôn trọng tùy chọn `reduce_flash` và `reduce_shake`.
  - Giới hạn chiều dài vệt chém hiển thị: S-Beam / S-Pen `<= 280px`, NeoAlly `<= 220px` (khớp với hitbox thực tế).

#### 3. Mảng Quái vật & Boss (`chronicles-monster-design`)
- **Quái thường**:
  - Sheet ngang **`1024×256` (`4×1`, mỗi frame `256×256`)**, góc 3/4 (~40°), viền `#14192E`, nền trong suốt 24-bit RGBA.
  - Tạo file `EnemyData` `.tres` trong `data/enemies/` (`role` thuộc `chaser | runner | heavy | ranged`) và đăng ký đường dẫn vào `CampaignCatalog.ENEMY_RESOURCE_PATHS` (không dùng `DirAccess` quét thư mục vì sẽ lỗi khi export `.pck`).
  - Đảm bảo tương thích `ObjectPool` (`reset_for_pool` / `deactivate`), `SpatialGrid`, và `ContactShadow`.
- **Boss & Mini-Boss**:
  - Sheet `768×384` (`4×2`) hoặc `768×576` (`4×3`) gồm các frame `192×192`, kèm chân dung `512×512`.
  - Kế thừa `CampaignBossBase`, gắn cờ `is_boss_attack` cho đòn đánh (hỗ trợ cơ chế khiên S25), dùng `CampaignScaler` (`apply_campaign_multipliers`, `apply_difficulty_multipliers`), và tuyệt đối giữ nguyên luật hòa giải không giết ở S2 (`dlg_neo_post_battle`) & S25 (`pacify_and_restore`).

#### 4. Mảng Âm thanh (`chronicles-audio-pipeline`)
- **4 Audio Bus cố định**: `Master`, `Music` (`-4.0 dB`), `SFX` (`0.0 dB`), `UI` (`-2.0 dB`) trong `default_bus_layout.tres` (không đổi tên hoặc xóa bus).
- **Định dạng & tên file**:
  - Dùng `.ogg` (Vorbis) hoặc `.wav` (16-bit PCM, 22050 Hz / 44100 Hz).
  - BGM đặt tên `res://assets/audio/bgm_<track_id>.ogg|.wav` khớp 10 khóa trong `AudioManager.BGM_TRACK_PATHS`. Nhạc `.wav` cần cấu hình `LOOP_FORWARD` hoặc RIFF `smpl` loop chunk; `.ogg` bật `loop = true`.
  - SFX đặt tên `res://assets/audio/sfx_<key>.ogg|.wav` (đặc biệt giữ đủ **14 khóa SFX bắt buộc** kiểm tra bởi `test_t1_15_02`).
  - Mỗi file âm thanh mới trong `assets/audio/` đều phải có file `.import` và có đường dẫn chuỗi `res://assets/audio/...` được nhắc tới trong `systems/audio/audio_manager.gd` (hoặc `.tscn`/`.tres`) để qua `test_t2_f8_04`.

### Kiểm tra trực quan ngay trong Godot (Visual QA cạnh Sam)
Trước khi coi một asset hình ảnh/map/VFX là hoàn tất, hãy mở cảnh thử nghiệm hoặc stage trong Godot, đặt asset mới **đứng cạnh Sam** và chụp ảnh kiểm tra các tiêu chí:
- Có đồng nhất nét viền & độ bão hòa màu với Sam (`ref_sam_lv1_master.jpg`) không?
- Có viền xanh lá / tím chroma sót lại, hay lỗ thủng nền bên trong sprite không?
- Tỷ lệ to/nhỏ so với Sam có hợp lý theo bảng chuẩn chưa?
- Hướng quay (3/4, ngang hay top-down) có đúng bối cảnh màn chưa?

---

## Bước 5: Kiểm tra toàn diện & Đóng gói gửi về cho chủ dự án

### 5.1. Chạy kiểm tra chất lượng trước khi đóng gói
Mở PowerShell tại thư mục gốc dự án và chạy:

```powershell
# Kiểm tra nhanh (< 1 giây, không mở Godot): đường dẫn cứng, khóa project.godot, PNG mipmap, .import, stage S1..S27
.\tools\collab\verify_project.ps1 -Mode static-only

# Kiểm tra nhanh kèm Godot (--import + parse check + contracts + tier1)
.\tools\collab\verify_project.ps1 -Mode quick

# Kiểm tra đầy đủ toàn bộ dự án (bắt buộc PASS trước khi gửi patch chính thức)
.\tools\collab\verify_project.ps1 -Mode full
```
Cú pháp đầy đủ của script:
`.\tools\collab\verify_project.ps1 [-Mode full|quick|static-only] [-GodotExe <path>] [-PythonExe <path>]`

### 5.2. Đóng gói các thay đổi của bạn thành file Patch
Sau khi kiểm tra đạt chuẩn, chạy:
```powershell
.\tools\collab\pack_my_changes.ps1
```
Cú pháp đầy đủ:
`.\tools\collab\pack_my_changes.ps1 [-OutputZip <path>] [-SkipVerify] [-AllowProtected] [-GodotExe <path>] [-PythonExe <path>]`

**Kết quả đầu ra:**
- Tạo file **`chronicles_of_s_patch_<YYYYMMDD_HHMMSS>.zip`** (mặc định nằm ngay ở thư mục gốc hoặc vị trí chỉ định qua `-OutputZip`).
- Bên trong file `.zip` chỉ chứa **những file bạn đã thêm/sửa** so với `tools/collab/baseline_manifest.json`, kèm theo:
  - `delta_manifest.json` (liệt kê `added`, `modified`, `deleted` cùng mã SHA-256)
  - `PATCH_SUMMARY.md` (bảng tóm tắt thay đổi theo Vùng A / Vùng B để chủ dự án duyệt nhanh)

> **Lưu ý**: Nếu bạn sửa nhầm một file thuộc **Vùng C**, `pack_my_changes.ps1` sẽ báo lỗi và từ chối đóng gói (chỉ dùng `-AllowProtected` khi chủ dự án chủ động yêu cầu chẩn đoán đặc biệt). Hãy khôi phục lại file Vùng C đó về bản sạch từ gói starter ban đầu rồi đóng gói lại.

Bạn chỉ cần gửi file `chronicles_of_s_patch_*.zip` này lại cho chủ dự án.

---

## Bước 6: Xử lý các lỗi thường gặp

1. **Godot Editor vô tình ghi đè `project.godot` (ví dụ đổi `aspect` hoặc thêm thông số editor)**
   - **Triệu chứng**: `verify_project.ps1` báo lỗi `window/stretch/aspect="keep"` hoặc `pack_my_changes.ps1` báo bạn đã chạm Vùng C (`project.godot`).
   - **Cách xử lý**: Đóng Godot Editor, mở `project.godot` kiểm tra lại hoặc chép đè lại `project.godot` gốc từ gói starter `chronicles_of_s_starter_*.zip` (chắc chắn giữ `window/stretch/aspect="keep"` và `viewport_width=1080`, `viewport_height=1920`), sau đó chạy lại `.\tools\collab\verify_project.ps1 -Mode static-only`.

2. **Thiếu `.png.import` hoặc thiếu `mipmaps/generate=true` cho ảnh `>= 64px`**
   - **Triệu chứng**: `verify_project.ps1` báo `Missing .import sidecar` hoặc `mipmaps/generate=true missing`.
   - **Cách xử lý**: Chạy Godot import hoặc chạy:
     ```powershell
     python .\.agents\skills\chronicles-of-s-art-pipeline\scripts\process_art_sheet.py ensure-import assets --recursive --fix
     ```
     Nếu file mới chưa từng được Godot mở qua, chạy `.\tools\collab\setup_env.ps1` (không dùng `-SkipImport`) để Godot tạo đầy đủ `.import` và cache `.godot/imported/`.

3. **Cảnh báo `initialize_theme` khi chạy `--import` lần đầu tiên**
   - **Triệu chứng**: Trên một bản giải nén hoàn toàn mới (chưa có thư mục `.godot/imported/`), lượt `--import` đầu tiên có thể in lỗi `initialize_theme` vì font chưa kịp biên dịch thành `.fontdata` trước bước `reimport`.
   - **Cách xử lý**: Đây là hành vi bình thường của Godot 4.7.2 ở lượt đầu. Script `setup_env.ps1` và `verify_project.ps1` đã tự động chạy **2 lượt `--import`** khi phát hiện chưa có `.godot/imported/` nên lượt thứ 2 sẽ sạch `0` lỗi.

4. **Lỗi hiển thị dấu tiếng Việt trên PowerShell hoặc Python (`UnicodeEncodeError` / chữ bị bể)**
   - **Cách xử lý**: Toàn bộ script trong `tools/collab/` đã ép UTF-8 (`PYTHONUTF8=1`, `Console.OutputEncoding = UTF8`). Nếu bạn chạy lệnh Python thủ công ngoài terminal bị lỗi dấu, hãy chạy trước:
     ```powershell
     $env:PYTHONUTF8 = "1"
     [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
     ```

5. **Chạy test GUT bị lỗi ngẫu nhiên (`SaveManager` / `settings` thất bại)**
   - **Nguyên nhân**: Bộ test GUT dùng chung file save debug `user://chronicles_of_s_debug_save.json` và `user://chronicles_of_s_settings.json`. Nếu mở 2 cửa sổ PowerShell chạy `verify_project.ps1` hoặc `run_e2e.ps1` cùng lúc, các tiến trình Godot sẽ ghi đè lẫn nhau.
   - **Cách xử lý**: **Tuyệt đối chỉ chạy 1 tiến trình kiểm thử GUT tại một thời điểm** (tuần tự, không chạy song song).

6. **Lỗi `test_t2_f8_04` báo có tài nguyên không được tham chiếu (`unreferenced asset`) hoặc `.import` mồ côi**
   - **Cách xử lý**: Đảm bảo mọi file trong `assets/` vừa có `.import` đi kèm, vừa có chuỗi đường dẫn `res://assets/...` viết nguyên văn trong file `.gd` / `.tscn` / `.tres` (tránh ghép chuỗi động kiểu `"res://assets/" + name + ".png"` mà không có dòng khai báo literal). Nếu bạn xóa 1 file PNG/WAV, nhớ xóa luôn file `.import` tương ứng của nó.
