# CỔ TRÙNG v0.21.1 — HOTFIX lỗi F5

## Đã sửa
- `modules/main_controller.gd`: gọi `hud.setup(self)` **trước** `_open_area()`, tránh gọi `show_area()` khi Label `banner` còn `null`.
- `ui/touch_hud.gd`: bổ sung kiểm tra null đối với `banner` và `toast` trước khi gán `.text`.

## Cách dùng
1. Giải nén ZIP này ra **thư mục mới**, không cần ghi đè bản cũ.
2. Mở Godot 4.x → Import → `project.godot` trong thư mục mới.
3. Chọn tab **2D** (ảnh chụp trước đó đang chọn 3D).
4. Bấm **F5** để thử chạy.
5. Nếu gặp lỗi khác, xem Debugger → Errors, gửi hình lỗi **đầu tiên** để sửa tiếp.

## Trạng thái kiểm thử
- Đã kiểm tra tĩnh thứ tự khởi tạo và xác minh bản sửa có mặt trong source.
- Đã chạy bộ kiểm thử Python của dự án.
- Chưa chạy Godot Engine trong môi trường này; chưa thể cam kết F5 sẽ chạy hết game hoặc hoàn toàn không phát sinh lỗi mới.

## Về 8 lỗi trong ảnh
Ảnh ghi 8 lỗi trong Debugger, nhưng lỗi đang hiển thị là gọi `banner.text` khi `banner` còn `null`. Những lỗi còn lại cần xem danh sách riêng nếu sau bản sửa vẫn phát sinh.
