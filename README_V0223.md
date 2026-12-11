# CỔ TRÙNG — Godot v0.22.3

## Điểm sửa chính

**Lỗi 1 — hội thoại Gia lão:** `ui/touch_hud.gd` thay các Label tự co ngang bằng nội dung `RichTextLabel` trong HBoxContainer, portrait cột rộng cố định, min-width tính từ cửa sổ, lựa chọn ở dưới, ScrollContainer ngoài hỗ trợ thoại dài. Không lược bớt lời thoại.

**Lỗi 2 — Khai Khiếu:** `modules/cultivation.gd`/`modules/main_controller.gd` bảo đảm nghi thức chỉ diễn ra một lần, cập nhật Bính đẳng 44%, Nhất chuyển sơ giai, flag nhiệm vụ và lưu dữ liệu. Sau lựa chọn mở cửa sổ Không Khiếu.

**Lỗi 3 — World sprite:** Phương Nguyên + 7 mẫu NPC đã có world sprite được tách theo ô pose nhỏ từ approved sheets, căn cùng baseline và RGBA transparent (không phải chân dung). Tất cả được nối vào `actors/directional_sprite.gd` và `actors/npc.gd`. NPC elder dùng mẫu Cổ sư, tổng 8 vai NPC. Ba mẫu quái vẫn chờ chuyển artwork.

## Mở dự án

1. Giải nén ZIP vào thư mục riêng, không ghi đè dự án cũ.
2. Import `project.godot` trong Godot 4.x (đề xuất đúng Godot 4.7.2 đang sử dụng).
3. Bấm F5. Điều khiển: WASD di chuyển; E tương tác; K mở Túi Cổ; C Không Khiếu; P lưu; 1 dùng Nguyệt Nhận khi đã Khai Khiếu.
4. Tại Sơn Trại, tìm Gia lão học đường; nhấn E → chọn “Tham gia Khai Khiếu”.
5. Kiểm tra trang phục màu xanh than, tóc đen của Phương Nguyên hiển thị **trên bản đồ**, không chỉ ở HUD.
6. Nếu còn lỗi, chụp dòng lỗi đầu tiên ở **Debugger → Errors**, gửi kèm vị trí dòng.

## Kiểm thử

- Python: `python -m pytest -q tests` → **42 passed**.
- Godot runtime/F5: **chưa được chạy bởi bên tạo bản này do thiếu engine**. Có script `tests/v0223_runtime.gd` để thử bằng Godot thật.
- Tài liệu: `docs/QA_V0223.md` và `docs/MODEL_MAPPING_V0223.md`.
- Source concept gốc vẫn nằm trong `assets/approved_models/` và nguyên bản v0.22.2 không đổi.

Đây là **bản vá cần nghiệm thu F5**, chưa công bố là v0.22.3 hoàn thiện nghệ thuật hay chạy Android không lỗi.
