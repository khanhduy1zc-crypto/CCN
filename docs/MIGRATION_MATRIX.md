# Đối chiếu v0.20 → Godot v0.21

| Phần cũ | Trạng thái v0.21 | Mức xác nhận |
|---|---|---|
| 4 khu vực JSON / portal / vị trí spawn | 4 scene Godot gọi dữ liệu JSON gốc | Kiểm tra dữ liệu, chưa chạy native |
| Camera và isometric | Camera2D + TileChunk vẽ texture gốc | Kiểm tra mã, chưa chạy native |
| Nhân vật 8 hướng | Dùng lại atlas 8×6 frame v0.20 | PNG và cấu trúc frame kiểm tra, chưa chạy native |
| Nhà / cây / cỏ / đường / sông | Tái sử dụng v0.20; A* cấm đi qua một số tile và công trình | Dữ liệu hợp lệ, collision trong engine chưa kiểm tra |
| Cài đặt PC/Mobile | Nút cảm ứng và phím gọi cùng hàm action; lưu mode | Chưa thử điện thoại thực |
| HP / chân nguyên / nguyên thạch | Inventory + Cultivation dùng một nguồn dữ liệu | Logic GDScript, chưa chạy native |
| Hấp thu nguyên thạch | Trừ 1 viên trước, hoàn thành sau 2.8s, không đánh/đi | Code và static review, chưa chạy engine |
| Ôn dưỡng / đột phá | 4 giai đoạn mỗi chuyển, 1–3, đột phá chủ động | Code và static review, chưa chạy engine |
| Trinh sát | 18s phát hiện tài nguyên và quái tới 540px | Code và static review, chưa chạy engine |
| Ảnh Bộ | Tăng 1.75× di chuyển 2.6s, vẫn va chạm | Code và static review, chưa chạy engine |
| Túi Cổ / hotbar | 10 ô gán, cooldown, lọc `not_implemented` | Code và static review, chưa chạy engine |
| Sói / Boss | FSM, truy đuổi, thả đá, 3 đòn boss | Code + dữ liệu đúng, chưa chơi native |
| NPC hội thoại / trade / nghỉ | Một số vai trò: gia lão, tiểu nhị, chủ tiệm và tin đồn | Bản rút gọn, chưa chạy native |
| Lưu/khôi phục | JSON save `user://co_trung_v021.json`, nhớ vị trí khu / inventory / quest | Chưa test ghi/đọc thực trong Godot |
| 67 phân đoạn nhiệm vụ của HTML v0.20 | **Chưa chuyển** | Giữ nguyên bản HTML để đối chiếu |
| Nội thất quán trọ, tiệm, học đường | **Chưa chuyển** | Có tương tác NPC gần nhà, chưa chuyển vào interior |
| Luyện Cổ, minigame phức tạp | **Chưa chuyển** | Không thay bằng nút giả |
| 50 Cổ Phổ / kỹ năng riêng | **Chưa chuyển toàn bộ** | Dùng 10 Cổ mẫu trong v0.20, 6 kỹ năng native nối logic |
| Ảnh sprites NPC 8 hướng thật | **Chưa đạt** | NPC cũ 4 hướng ánh xạ 8; placeholder |
| APK native + đo FPS | **Chưa có** | Thiếu môi trường Godot/SDK |
