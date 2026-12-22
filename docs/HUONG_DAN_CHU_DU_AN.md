# Hướng Dẫn Dành Cho Chủ Dự Án — Chronicles of S

Tài liệu này hướng dẫn quy trình vận hành dành cho **chủ dự án** để xuất gói mã nguồn sạch cho đồng nghiệp, kiểm tra bản vá nhận về trong **môi trường cách ly (Dry-Run)**, rà soát xung đột & thay đổi vùng kiểm soát, gộp code an toàn kèm sao lưu tự động, và **hoàn tác (rollback) trong 1 lệnh** nếu cần.

---

## Tổng quan kiến trúc cộng tác (Không phụ thuộc Git)

Dự án dùng bộ công cụ cộng tác Python 3 (chỉ dùng stdlib) + PowerShell trong `tools/collab/`:
- **`tools/collab/baseline_manifest.json`**: File chụp dấu vân tay SHA-256 và dung lượng của toàn bộ file sạch trong dự án tại thời điểm bàn giao (tự loại trừ chính nó và các thư mục tạm `.godot/`, `.agent_out/`, `builds/`, `.forge/`, `graphify-out/`).
- **`tools/collab/collab_policy.json`**: Bảng phân vùng quyền sửa theo thứ tự ưu tiên **`Zone C > Zone B > Zone A`**.
- **An toàn đường dẫn cục bộ**: Không lưu đường dẫn máy cá nhân vào repo; máy nào cũng tự lưu riêng đường dẫn `GodotExe` / `PythonExe` vào `.agent_out/collab/local_paths.json` (đã loại khỏi starter ZIP, `.gitignore`, và `export_presets.cfg`).

---

## Bước 1: Chuẩn bị & xuất gói Starter sạch cho đồng nghiệp

Trước khi gửi dự án cho đồng nghiệp (lần đầu hoặc sau mỗi cột mốc lớn), hãy chạy từ thư mục gốc dự án (`project.godot`):

```powershell
.\tools\collab\pack_for_colleague.ps1
```
Cú pháp đầy đủ:
```powershell
.\tools\collab\pack_for_colleague.ps1 [-OutputZip <path>] [-SkipVerify] [-GodotExe <path>] [-PythonExe <path>]
```

**Script sẽ tự động thực hiện:**
1. Chạy `verify` đầy đủ (trừ khi truyền `-SkipVerify`) để đảm bảo dự án sạch 100%: không rò đường dẫn máy cá nhân, giữ nguyên `project.godot`, không vỡ `res://` / `uid://`, đạt parse check và toàn bộ GUT (`>= 616/616` PASS).
2. Tính SHA-256 cho toàn bộ file hợp lệ và cập nhật **`tools/collab/baseline_manifest.json`** cả trong dự án hiện tại lẫn trong file ZIP xuất ra.
3. Đóng gói ra file **`chronicles_of_s_starter_<YYYYMMDD>.zip`** (hoặc tên chỉ định bởi `-OutputZip`), tự động loại bỏ `.godot/`, `.agent_out/`, `.forge/`, `builds/`, `graphify-out/`, `*.zip`, `*.log`, `*.exe`, `*.pck`.

Gửi file `chronicles_of_s_starter_<YYYYMMDD>.zip` này cho đồng nghiệp kèm lời nhắc đọc `docs/HUONG_DAN_DONG_NGHIEP.md`.

---

## Bước 2: Tiếp nhận bản vá & Chạy Dry-Run cách ly (An toàn tuyệt đối)

Khi nhận được file **`chronicles_of_s_patch_<YYYYMMDD_HHMMSS>.zip`** từ đồng nghiệp, **KHÔNG giải nén đè trực tiếp vào dự án chính**. Hãy chạy chế độ **Dry-Run mặc định** (không có `-Apply`):

```powershell
.\tools\collab\import_colleague_bundle.ps1 -PatchZip "<đường_dẫn_tới_file_patch.zip>"
```

**Cơ chế bảo vệ khi Dry-Run:**
1. **Kiểm tra bảo mật & toàn vẹn ZIP ngay bước đầu**:
   - Từ chối mọi entry chứa `..`, dấu `/` hoặc `\` ở đầu, ký tự ổ đĩa (`C:`), hoặc byte null (chống path traversal).
   - Đối chiếu SHA-256 của từng file thực tế trong ZIP với `delta_manifest.json`.
   - **Tự phân loại lại** Zone A / Zone B / Zone C dựa trên danh sách file thực tế trong ZIP (không tin nhãn zone ghi sẵn trong manifest của gói gửi tới).
   - Chặn ngay nếu gói sửa đổi file Vùng C. Lưu ý: `import_colleague_bundle.ps1` luôn chặn sửa Vùng C (`-Force` chỉ bỏ qua lỗi gate khi chạy `-Apply`, không mở khóa Vùng C); nếu thực sự cần ngoại lệ có chủ đích, phải gọi trực tiếp `python .\tools\collab\chronicles_collab.py import-patch --patch <zip> --allow-protected`.
2. **Dựng bản sao cách ly tại `.agent_out/collab/_staging/<patch_id>/`**:
   - Sao chép dự án chính hiện tại vào thư mục staging (loại trừ `.godot/`, `.agent_out/`, `builds/`, `graphify-out/`).
   - Áp dụng bản vá lên **bản sao staging** này (**dự án chính hoàn toàn không bị chạm tới**).
   - Kiểm tra **xung đột 3 chiều (3-way conflict)** bằng cách so sánh SHA-256 giữa 3 phiên bản: `baseline_manifest.json` ↔ dự án chính hiện tại ↔ gói patch đến.
   - Chạy toàn bộ cổng kiểm định R3 trên bản staging:
     - Kiểm tra tĩnh (zero hardcoded paths, `project.godot`, `default_bus_layout.tres`, `hit_flash.gdshader`, 18 màn `S1..S10, S20..S27`, `res://`/`uid://`, mipmap PNG `>= 64px`, `.import` parity, `.agents/`).
     - Double-pass Godot `--import --quit` trên staging sạch.
     - `res://tests/run_parse_check.gd` (`0` lỗi).
     - Toàn bộ bộ test GUT tuần tự (`>= 616/616` PASS).
3. **Xuất báo cáo chi tiết** ngay trong `.agent_out/collab/_staging/<patch_id>/`:
   - `IMPORT_REPORT.md` (dễ đọc cho người)
   - `import_report.json` (dữ liệu chi tiết cho script/AI)

Hãy mở `IMPORT_REPORT.md` kiểm tra trạng thái tổng hợp trước khi quyết định gộp.

---

## Bước 3: Rà soát xung đột 3 chiều, Vùng B `[REVIEW_REQUIRED]` & Visual QA

Trước khi chạy `-Apply`, bạn nên kiểm tra 3 điểm sau dựa trên `IMPORT_REPORT.md` và thư mục staging:

1. **Xung đột 3 chiều (3-way conflicts)**:
   - Xảy ra khi một file vừa được **bạn** sửa trên dự án chính (khác `baseline_manifest.json`), vừa được **đồng nghiệp** sửa trong patch.
   - Mở file xung đột trong `.agent_out/collab/_staging/<patch_id>/` và bản gốc trên dự án chính để quyết định giữ phần nào hoặc trộn thủ công trước khi áp dụng.
2. **Các file Vùng B gắn cờ `[REVIEW_REQUIRED]`**:
   - **`systems/campaign/campaign_catalog.gd`**: Kiểm tra phần diff xem đồng nghiệp chỉ **thêm** enemy/wave/mission/dialogue mới vào mảng hằng, không xóa `s1..s10, s20..s27`, không thêm `s11..s19`, và vẫn giữ nguyên số lượng `18` nâng cấp vĩnh viễn / `37` nâng cấp trong lượt.
   - **`systems/campaign/scene_router.gd`**, **`missions/mission_controller_base.gd`**, **`data/dialogue/*.tres`**, **`data/upgrades/*.tres`**, **`data/weapons/*.tres`**, **`assets/icons/**`**, **`assets/ui/**`**: Xem diff xem có ảnh hưởng đến hợp đồng hệ thống chung hay không.
3. **Visual QA trực tiếp cạnh Sam**:
   - Có thể chạy thử bản staging trực tiếp trong Godot (`<GodotExe> --path ".agent_out\collab\_staging\<patch_id>"`) hoặc sau khi gộp để kiểm tra trực quan:
     - Nghệ thuật mới khớp **Hi-Bit 2D Arcade Cel-Shaded HD** (`#14192E` / `#080714`, 24-bit RGBA).
     - Không có viền chroma-key xanh/tím sót lại hay lỗ rỗng bên trong sprite.
     - Tỷ lệ nhân vật/quái/vật cản/xe cộ đặt **cạnh Sam** hợp lý theo `AGENTS.md` §3.

---

## Bước 4: Áp dụng gộp chính thức (`-Apply`) & Kiểm định hậu gộp

Khi báo cáo Dry-Run đã đạt chuẩn và bạn đã duyệt xong Vùng B / xung đột, chạy lệnh gộp chính thức:

```powershell
.\tools\collab\import_colleague_bundle.ps1 -PatchZip "<đường_dẫn_tới_file_patch.zip>" -Apply
```
Cú pháp đầy đủ:
```powershell
.\tools\collab\import_colleague_bundle.ps1 -PatchZip <path> [-Apply] [-Force] [-SkipVerify] [-GodotExe <path>] [-PythonExe <path>]
```

**Chuyện gì xảy ra khi chạy `-Apply`?**
1. **Kiểm tra cổng điều kiện**: Mặc định yêu cầu bước Dry-Run trên staging đạt **PASS** (nếu cần ghi đè các cảnh báo/xung đột sau khi đã xử lý xong, mới dùng `-Force`).
2. **Tạo bản sao lưu tự động trước khi ghi đè**:
   - Toàn bộ file sắp bị ghi đè/xóa trên dự án chính **cùng với `tools/collab/baseline_manifest.json` trước khi gộp** được sao lưu nguyên vẹn vào **`.agent_out/collab/_backups/<timestamp>/`** (kèm metadata ghi nhận danh sách file đã thêm mới để rollback xóa sạch được).
3. **Gộp file vào dự án chính**.
4. **Kiểm định hậu gộp** (trừ khi dùng `-SkipVerify`):
   - Chạy Godot `--import --quit` trên dự án chính để đồng bộ `.import` / `.godot/imported/` và xác nhận `window/stretch/aspect="keep"`.
   - Chạy `res://tests/run_parse_check.gd` (`0` lỗi).
   - Chạy toàn bộ bộ test GUT tuần tự (`>= 616/616` PASS).
5. **Cập nhật mốc chuẩn mới**:
   - Chỉ **sau khi** bước `--import` hậu gộp hoàn tất, công cụ mới làm mới `tools/collab/baseline_manifest.json` để mốc SHA-256 phản ánh đúng trạng thái mới nhất (bao gồm cả `.import` mới sinh nếu có).

### Xuất build kiểm thử (tùy chọn sau khi gộp)
```powershell
"<GodotExe>" --headless --path . --export-release "Windows Desktop" builds/windows/ChroniclesOfS.exe
```
*(Lưu ý: `export_presets.cfg` đã cấu hình loại trừ `tools/*`, `tests/*`, `addons/gut/*`, `.agent_out/*`, `builds/*` khỏi file `.pck` phân phối).*

---

## Bước 5: Hoàn tác khẩn cấp (Rollback 1 lệnh) & Chu kỳ kế tiếp

### 5.1. Hoàn tác ngay lập tức nếu phát hiện vấn đề sau khi gộp
Nếu sau khi `-Apply` bạn muốn quay ngược dự án chính về đúng trạng thái trước khi gộp (kể cả `baseline_manifest.json` cũ và xóa các file mới do patch thêm vào):

```powershell
python .\tools\collab\chronicles_collab.py rollback
```
Hoặc chỉ định rõ một bản sao lưu cụ thể:
```powershell
python .\tools\collab\chronicles_collab.py rollback --backup-dir ".agent_out/collab/_backups/<timestamp>"
```
Sau khi rollback, chạy lại kiểm tra nhanh để chắc chắn dự án nguyên trạng:
```powershell
.\tools\collab\verify_project.ps1 -Mode quick
```

### 5.2. Gửi bản cập nhật Starter tiếp theo cho đồng nghiệp
Sau khi đã gộp xong đợt đóng góp (hoặc khi bạn tự hoàn thành thêm tính năng mới trên dự án chính), chạy lại Bước 1 để xuất gói starter mới có `baseline_manifest.json` đồng bộ:
```powershell
.\tools\collab\pack_for_colleague.ps1
```
Điều này giúp đồng nghiệp làm việc tiếp trên nền mới nhất và tránh tạo patch trùng lặp các thay đổi cũ.
