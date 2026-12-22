# CHRONICLES OF S

**CHRONICLES OF S** là game hành động sinh tồn góc nhìn từ trên xuống (*2D top-down survivor action roguelite*) được xây dựng bằng **Godot 4.7.2.stable** và **GDScript** (kiểu tĩnh tường minh). Người chơi đồng hành cùng **Sam** trong hành trình xuyên qua **18 màn chiến dịch** (`S1`–`S10`, `S20`–`S27`; không có `S11`–`S19`) thuộc 7 vùng bối cảnh.

---

## Cộng tác & Hướng dẫn theo vai trò (Không cần Git)

Dự án tích hợp sẵn bộ quy tắc & kỹ năng AI cục bộ (`.agents/rules/`, `.agents/skills/`) và bộ công cụ cộng tác di động (`tools/collab/`) hoạt động trực tiếp trên thư mục dự án:

- **Dành cho đồng nghiệp tham gia (Map, VFX, Quái vật, Âm thanh)**:
  👉 Xem chi tiết từng bước tại [`docs/HUONG_DAN_DONG_NGHIEP.md`](docs/HUONG_DAN_DONG_NGHIEP.md)
- **Dành cho chủ dự án (Xuất starter, Dry-Run kiểm tra patch, Gộp & Rollback)**:
  👉 Xem chi tiết từng bước tại [`docs/HUONG_DAN_CHU_DU_AN.md`](docs/HUONG_DAN_CHU_DU_AN.md)

### Tóm tắt lệnh cộng tác nhanh (`tools/collab/`)
```powershell
# 1. Thiết lập đường dẫn Godot/Python cục bộ (lưu vào .agent_out/collab/local_paths.json) + pre-warm --import
.\tools\collab\setup_env.ps1 [-GodotExe <path>] [-PythonExe <path>] [-SkipImport]

# 2. Kiểm tra toàn vẹn dự án (static / quick / full)
.\tools\collab\verify_project.ps1 [-Mode full|quick|static-only] [-GodotExe <path>] [-PythonExe <path>]

# 3. Chủ dự án xuất gói starter sạch + cập nhật baseline_manifest.json
.\tools\collab\pack_for_colleague.ps1 [-OutputZip <path>] [-SkipVerify] [-GodotExe <path>] [-PythonExe <path>]

# 4. Đồng nghiệp đóng gói thay đổi (tự lọc theo Zone A/B, chặn sửa Zone C)
.\tools\collab\pack_my_changes.ps1 [-OutputZip <path>] [-SkipVerify] [-AllowProtected] [-GodotExe <path>] [-PythonExe <path>]

# 5. Chủ dự án kiểm tra cách ly Dry-Run hoặc gộp chính thức (-Apply)
.\tools\collab\import_colleague_bundle.ps1 -PatchZip <path> [-Apply] [-Force] [-SkipVerify] [-GodotExe <path>] [-PythonExe <path>]

# 6. Hoàn tác khẩn cấp bản gộp gần nhất
python .\tools\collab\chronicles_collab.py rollback [--backup-dir <path>]
```

---

## Yêu cầu môi trường

- **Godot Engine**: `4.7.2.stable` (bản Standard GDScript; kiểm chứng với `4.7.2.stable.official.ed1daf0bf`).
- **Python 3**: Cần có Python 3 trên Windows để chạy bộ công cụ `tools/collab/` (chỉ dùng stdlib). Nếu chạy thêm script xử lý ảnh `.agents/skills/chronicles-of-s-art-pipeline/scripts/process_art_sheet.py`, cài thêm `Pillow` và `numpy`.
- **Windows Export Templates**: Cài đúng bộ template `4.7.2.stable` tại `%APPDATA%\Godot\export_templates\4.7.2.stable\` nếu cần tự đóng gói `.exe`.
- **Hệ điều hành & Shell**: Windows 10/11 (x86_64) và **PowerShell 5.1+**.

---

## Hướng dẫn nhanh (Di động theo thư mục dự án)

Mọi lệnh dưới đây chạy từ **thư mục gốc dự án** (thư mục chứa `project.godot`), thay `<GodotExe>` bằng đường dẫn tới file `Godot.exe` trên máy bạn (hoặc chạy `.\tools\collab\setup_env.ps1` một lần để tự nhận diện cho các script `.ps1`).

### 1. Import sạch (Clean Checkout)
```powershell
"<GodotExe>" --headless --path . --import --quit
```
> **Lưu ý lần đầu khi chưa có thư mục `.godot/imported/`**: Trong lần chạy `--import` đầu tiên trên một bản clean checkout, Godot 4.7.2 có thể ghi cảnh báo `initialize_theme` khi nạp theme trước bước `reimport`, sau đó tự sinh `.godot/imported/` và thoát với mã `0`. Chạy lần thứ hai (hoặc dùng `.\tools\collab\setup_env.ps1`, vốn tự động chạy 2 lượt khi cần) sẽ đạt `0` lỗi và giữ nguyên `window/stretch/aspect="keep"` trong `project.godot`.

### 2. Chạy game (Editor hoặc CLI)
- **Mở trong Editor**: Mở Godot `4.7.2.stable`, chọn *Import* → trỏ tới `project.godot` → nhấn **F5** (*Run Project*).
- **Chạy từ CLI (cửa sổ dọc chuẩn `540x960` / viewport `1080x1920`)**:
```powershell
"<GodotExe>" --path . --windowed
```
- **Chạy trực tiếp bản đóng gói Windows (nếu đã export)**:
```powershell
.\builds\windows\ChroniclesOfS.exe
```

### 3. Chạy kiểm thử tự động
- **Qua cổng kiểm định cộng tác (khuyên dùng — kiểm tra tĩnh + `--import` + `run_parse_check.gd` + GUT tuần tự)**:
```powershell
.\tools\collab\verify_project.ps1 -Mode full
```
- **Qua script E2E trực tiếp** (tự động nhận diện `GodotExe` đã cấu hình hoặc truyền `-GodotExe`):
```powershell
powershell -ExecutionPolicy Bypass -File ".\tests\run_e2e.ps1" [-SkipImport] [-Filter <substr>] [-GodotExe <path>]
```
> **Quan trọng**: Toàn bộ kiểm thử GUT dùng chung file save debug cô lập `user://chronicles_of_s_debug_save.json` và `user://chronicles_of_s_settings.json` (không đụng save thật của người chơi). Luôn chạy tuần tự từng tiến trình, **không** chạy song song nhiều lệnh GUT cùng lúc.

### 4. Chạy benchmark hiệu năng
```powershell
"<GodotExe>" --path . --windowed --verbose res://systems/debug/bench_runner.tscn -- --mode=all --duration=8.0 --warmup=30
```
Kết quả đo chi tiết được xuất ra `.agent_out/bench/bench_report.json` (`s1_normal`, `s2_normal`, `stress_500`).

### 5. Export bản Windows `.exe`
```powershell
"<GodotExe>" --headless --path . --export-release "Windows Desktop" builds/windows/ChroniclesOfS.exe
```
File xuất ra tại `builds/windows/ChroniclesOfS.exe` và `builds/windows/ChroniclesOfS.pck` (đã loại trừ `tools/*`, `tests/*`, `addons/gut/*`, `addons/agentkit/*`, `.agent_out/*`, `builds/*` theo `export_presets.cfg`).

---

## Tài liệu liên quan

- [`AGENTS.md`](AGENTS.md) — Chuẩn phong cách đồ họa **Hi-Bit 2D Arcade Cel-Shaded HD**, tỷ lệ theo Sam và hợp đồng render/kiểm chứng.
- [`docs/HUONG_DAN_DONG_NGHIEP.md`](docs/HUONG_DAN_DONG_NGHIEP.md) — Hướng dẫn từng bước cho đồng nghiệp (cài đặt, mở Antigravity, vùng được sửa, checklist 4 mảng, đóng gói patch).
- [`docs/HUONG_DAN_CHU_DU_AN.md`](docs/HUONG_DAN_CHU_DU_AN.md) — Hướng dẫn từng bước cho chủ dự án (xuất starter, Dry-Run staging, review xung đột/Vùng B, apply & rollback).
- [`docs/HANDOVER.md`](docs/HANDOVER.md) — Tài liệu bàn giao kỹ thuật & vận hành gốc.
- [`docs/CAMPAIGN_17.md`](docs/CAMPAIGN_17.md) — Thiết kế chiến dịch & khóa vũ khí cốt truyện.
- [`docs/STAGES_AND_BOSSES_VISUAL_GUIDE.md`](docs/STAGES_AND_BOSSES_VISUAL_GUIDE.md) — Hướng dẫn hình ảnh & bối cảnh các màn chơi và boss.
- [`docs/RESOURCE_GUIDE.md`](docs/RESOURCE_GUIDE.md) — Hướng dẫn chỉnh sửa 8 loại `.tres` Resource.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Kiến trúc kỹ thuật và hợp đồng các hệ thống lõi.
- [`docs/GDD.md`](docs/GDD.md) — Tài liệu thiết kế game.
- [`assets/ASSET_MANIFEST.md`](assets/ASSET_MANIFEST.md) — Danh mục chi tiết tài nguyên ảnh và âm thanh.
