# Cổ Trùng v0.25 RC1 — Environment Art Candidate

**Bản nâng cấp trực tiếp từ v0.24.1**, chưa nghiệm thu Godot F5.

## Nội dung có trong bản này

- Hai ảnh môi trường do người dùng cung cấp được lưu trong `assets/environment_v025/references/`.
- 19 sprite/biến thể cảnh quan trong `assets/environment_v025/`, gồm cây lá rộng, thông, trúc, đá, gốc đổ, nhà dân, công trình gia tộc, quán trọ hai tầng, cửa hàng; đây là **environment art source conversion (art ứng viên)**, không phải sprite nhân vật hoặc model pixel-art vẽ tay cuối cùng.
- Bốn bản đồ giữ nguyên **JSON, vật cản, enemy spawn, NPC và địa điểm nhiệm vụ**. Phần hiển thị nền được bake thành **182 texture chunk**, render ở mức pixel nội tại bằng 1/2 kích thước thế giới và phóng nguyên số ×2 bằng nearest-neighbor. Cỏ/đất/đá/nước ghép mượt hơn, giảm hình thoi/chessboard.
- `world/area_view.gd`: chọn texture môi trường theo loại nhà/cây và cung cấp đường dẫn/rectangle cho terrain chunk.
- `world/tile_chunk.gd`: ưu tiên chunk được bake; quay lại nền v0.24.1 nếu asset bị thiếu.
- `modules/main_controller.gd`: đặt Y-sort dựa trên chân công trình/nhân vật, điều chỉnh tỷ lệ các công trình và cây mới.
- Toàn bộ source v0.24.1, atlas người/quái, kỹ năng bay, tu luyện, chiến đấu, Trinh Sát, Ngọc Bì, Hỏa Tiễn, hội thoại, minimap và save/load được giữ lại; **chưa có kết quả F5 hồi quy thực tế**.

## Cách chạy trên Godot

1. Giải nén ZIP vào thư mục riêng.
2. Godot 4.x → Import → `project.godot` → mở scene `Main.tscn`.
3. Bấm **F5**. Nên đi từ **Cổ Nguyệt Sơn Trại** sang **Ngoại Trại** để xem cỏ/đất/đá/nước và cây trúc.
4. Kiểm `Debugger > Errors` nếu có lỗi đỏ; kiểm tra NPC Gia lão bằng E, rồi F8 nếu muốn thử Cổ di động QA.
5. Có thể chạy smoke test trong **Godot đã cài**:

```bash
godot --headless --path . --script res://tests/v025_environment_smoke.gd
```

### Các bản xem trước

`docs/Environment_Compare_025_RC1.jpg` và `docs/Environment_<map>_RC1.jpg` được ghép bằng **Python dựa trên tile và sprite nguồn**, chưa phải screenshot Godot F5. Ảnh này để so sánh quy mô và phong cách, không dùng làm bằng chứng runtime.

## Tiêu chuẩn đã đạt khi kiểm tra source

- Map/collision/tương tác cũ không thay đổi: các tệp JSON được so khớp byte-for-byte với v0.24.1.
- 182 baked chunk PNG RGBA tồn tại, đúng kích thước, có alpha trong suốt bên ngoài hình thoi.
- Sprite môi trường có nền alpha, được map vào công trình/cây thật qua dữ liệu `kind`.
- Lọc ảnh nearest được bật cho world sprite; sửa hiển thị không tự sửa traversal hay navmesh.
- 88/88 bài pytest đạt trên máy đóng gói (82 kế thừa, 6 mới). Đây là **static/unit checks**, không phải kiểm thử gameplay.

## Những việc chưa đạt / cần nghiệm thu

1. **Chưa có Godot runtime** trong môi trường đóng gói: F5, FPS, Android, layering thực tế, collision sát mép nhà, save/load sau tích hợp đều **NOT TESTED**.
2. Asset user cung cấp là concept môi trường độ chi tiết cao. Chúng được xuất PNG RGBA gần kích thước sử dụng trong game và render nearest; vẫn phải duyệt pixel density với Phương Nguyên trước khi gọi là art cuối cùng.
3. Nước đã có kết cấu và vùng chuyển tiếp, nhưng **chưa có animation dòng chảy, vách nước hay suối nhiều cao độ**.
4. Kiến trúc đã có nhiều kích thước và tông màu, nhưng một số biến thể dùng cùng hình gốc; **chưa là bộ nhà handmade đầy đủ**.
5. Không tạo đường mòn mới, thêm cây có collision hay đổi vị trí NPC vì cần giữ đường đi, AI, tiến độ Quyển 1.
6. NPC thiếu một góc NE thật ở nguồn v0.24.1; nhịp bước chân và điểm neo kiếm/cánh vẫn chờ kiểm chứng trực tiếp.

**Quyết định phát hành:** v0.25 **RC1 (ứng viên)**, không đóng dấu stable cho tới khi chạy Godot F5 + checklist hình ảnh/điều hướng/AI/Cổ bay.
