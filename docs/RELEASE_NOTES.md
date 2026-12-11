# Nhật ký v0.21 — Native conversion vertical slice

- Chuyển dữ liệu 4 bản đồ JSON từ v0.20 và tạo 4 `PackedScene` khu vực thật.
- Tách hệ thống Inventory / Gu / Cultivation / Save / Controller thành các script độc lập.
- Tích hợp CharacterBody2D Phương Nguyên + SpriteFrames 8 hướng từ sprite sheet v0.20; hướng tấn công khớp hướng nhìn; normalize di chuyển chéo.
- Render tile theo chunk 12×12, sắp lớp mái nhà/cây với NPC và Player.
- Collision theo tile + công trình + cây; chuẩn bị AStarGrid2D cho NPC và quái.
- Hệ thống NPC 5 bộ trang phục tái sử dụng, có thể tương tác Gia lão, thương nhân và quán trọ.
- Bổ sung 5 icon vật liệu pixel và spritesheet sói 8 hướng (PLACEHOLDER), cùng asset cửa hang sâu.
- Tài nguyên tương tác ở rừng, loot nguyên thạch từ sói và thú vương, túi đồ cộng dồn.
- GUI kiểm thử desktop/mobile: joystick, 6 action, hotbar 0–9, tùy chọn độ điều khiển và Không Khiếu.
- Cổ trinh sát/di động/chiến đấu liên kết với GuDatabase và chân nguyên thống nhất; Cổ chưa làm có `not_implemented`.
- Tài nguyên gốc v0.20 và dự án native cũ v0.16 được giữ nguyên trong thư mục `legacy/`.
- **Chưa đạt bản release tested:** không có Godot runtime để chạy scene, không có Android APK và chưa hoàn tất game Quyển 1.
