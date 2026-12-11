# Thay đổi từ v0.21.1 FIX -> v0.21.2 RESTORE

## Sửa

1. `actors/direction_resolver.gd`: quy đổi góc vector sang 8 hướng theo thứ tự atlas; test 8 vector cơ sở.
2. `actors/player.gd`: tách `move_facing`, `aim_facing`, `facing`, thời gian khóa hướng ngắm khi thi triển Cổ. Khi chạy dùng animation `run` (ảnh placeholder = walk nhanh).
3. `actors/npc.gd`, `actors/enemy.gd`: cùng quy tắc hướng, NPC đứng yên có idle, quái nhìn mục tiêu khi chuẩn bị tấn công.
4. `modules/skill_aiming.gd`, `modules/main_controller.gd`: phóng Nguyệt Nhận theo mouse world-space khi đang ở chế độ PC; mobile vẫn dùng hướng mặt.
5. `world/moon_projectile.gd`: kiểm tra va chạm đường bay chia bước, khử xuyên tường/quái khi FPS thấp.
6. `actors/name_display.gd`: tên NPC và các tòa nhà có tương tác tự lấy từ JSON, chỉ hiện ở khoảng cách hợp lý.
7. `ui/minimap_controller.gd`: minimap sống dựa trên tiles khu vực, dấu marker người chơi, NPC quan trọng và tòa nhà.
8. `ui/touch_hud.gd`: HUD tông xanh ngọc/vàng đồng với sinh lực, chân nguyên, khung khu, thanh kỹ năng và minimap cân đối.
9. `tests/test_restore_0212.py`: thêm 7 bài kiểm tra tĩnh cho tính năng phục hồi, giữ 9 kiểm tra cũ.

## Không thay đổi

- Save `user://co_trung_v021.json`.
- Cảnh giới, chân nguyên, hệ thống Cổ, túi đồ, 4 JSON map, AI và logic nhiệm vụ đã port.
- Không thêm vùng, nhiệm vụ, kỹ năng ngoài phạm vi đã thống nhất.

## Chưa triển khai / chưa kiểm chứng

- Chưa chạy/biên dịch bằng Godot Engine trong môi trường này.
- Chưa vẽ artwork NPC 8 hướng hoàn chỉnh hoặc run animation riêng.
- Chưa có tay ngắm thứ hai cho mobile.
- Chưa có APK; chưa đo FPS hoặc xác minh khả năng chơi F5 trên máy người dùng.
