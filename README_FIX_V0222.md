# Cổ Trùng Godot v0.22.2 — FIX MARKER & MODEL PORTRAITS

## Những gì đã sửa
- `world/indicator_overlay.gd`: nhánh `if bool(marker["danger"])` phải nằm **bên trong** vòng lặp marker. Trước đây biến marker/target/color bị truy cập ngoài scope, làm Godot báo lỗi parser ở dòng 35.
- Giữ nguyên hệ thống ScoutTracker weakref/area lifecycle, không vá bằng cách tắt overlay.
- Cập nhật test bản đồ cũ để chấp nhận quái `boar` được thêm hợp lệ từ v0.22.1.
- Tích hợp 11 concept model do người dùng gửi vào `assets/approved_models/`: 11 model sheets và 11 portraits; kèm manifest JSON.
- `ui/model_portrait_catalog.gd`: central catalog ánh xạ vai trò NPC / boss vào portrait.
- `ui/touch_hud.gd`: chân dung Phương Nguyên trong HUD; chân dung NPC khi đối thoại; chân dung boss; thư viện duyệt 11 model từ Cài đặt.
- `modules/main_controller.gd`: truyền dữ liệu NPC (ID/role/name) vào hộp thoại để gắn đúng chân dung.
- Các sprite animation 8 hướng đã được giữ nguyên (chưa dùng ảnh model sheet AI làm atlas động giả).

## Cách chơi thử trên Windows
1. Giải nén `CoTrung_Godot_v022_2_FIX_MODELS_Source.zip` vào một thư mục **mới**.
2. Godot 4.x → Project Manager → Import → chọn `project.godot` trong thư mục mới.
3. Chọn tab **2D** rồi bấm F5.
4. Kiểm tra vòng trinh sát còn báo lỗi parser không, mở đối thoại với NPC bằng E để xem chân dung.
5. Bấm **O** → **Thư viện 11 model đã duyệt** để xem model sheets. HUD góc trái có chân dung Phương Nguyên, boss có chân dung trong khung HP.
6. Nếu F5 dừng, mở Debugger → Errors và gửi lỗi đầu tiên (đường dẫn file + dòng) để xác nhận lỗi thực tế.

## Trạng thái model
**Đã có trong dự án và giao diện:** toàn bộ 11 concept sheets, 11 portraits, manifest, HUD player, thoại NPC, UI boss, thư viện model.

**Chưa hoàn thành:** chuyển toàn bộ 11 bộ concept này thành model world pixel art và spritesheet animation production 8 hướng. Ảnh gốc là concept RGB, không phải atlas animation alpha chuẩn. World sprites/va chạm/các state vẫn dùng bản v0.22.1 để giữ gameplay ổn định.

## QA
- Đã chạy bộ Python pytest dự án: **37/37 pass** sau khi cập nhật test cũ cho lợn rừng.
- Đã chạy kiểm tra đơn giản dấu ngoặc, thụt lề/chuỗi từ `tools/audit_syntax.py` — không phải GDScript parser.
- Đã xác nhận 11 ảnh sheets + 11 ảnh portraits hợp lệ bằng PIL, tệp map/GDScript hiện diện.
- **Chưa chạy Godot Engine:** môi trường này không có executable Godot và không thể tải về. Không khẳng định F5 thành công, gameplay runtime hay FPS.
- Có thêm `tests/smoke_v0222.gd` để chạy trong engine khi có Godot. Nó chưa được thực thi.

## Tính năng cũ được giữ
4 khu JSON, hệ điều khiển và 8 hướng, AI dã lang/lợn rừng, Bách Thú Vương, tu luyện, Ngọc Bì, marker trinh sát, minimap, hotbar, nguyên thạch, loot và save/load.

## Những lỗi/chủ đề cần kiểm tra sau khi F5
- Compiler/runtime parser ở những script khác nếu Godot báo thêm.
- Căn chỉnh portrait và khung hội thoại trên Android màn hình nhỏ.
- World sprites nhân vật vẫn là asset kỹ thuật, chưa khớp hoàn toàn concept được duyệt.
