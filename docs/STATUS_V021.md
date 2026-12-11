# Cổ Trùng v0.21 — Tình trạng bàn giao trung thực

## Đã lập trình trong GDScript (chưa chứng nhận chạy native)
- Dự án Godot 4.3+ với `scenes/Main.tscn` và module Player/World/NPC/Enemy/Inventory/Gu/Cultivation/Save/UI.
- Giữ lại đầy đủ bốn JSON từ v0.20; map chunk isometric vẽ từ tile thật, sắp lớp nhà/cây/nhân vật theo tọa độ Y.
- Điều khiển tám hướng từ bộ sprite 8 hướng v0.20; joystick và nút cảm ứng; PC WASD/J/L/E/R/T/K/C/0–9/P/O.
- Va chạm dựa theo tile không thể đi, nhà và cây; đường A* dành cho NPC và AI địch.
- AI dã lang Nhất chuyển 20 HP, phát hiện 200px, cắn 5; Bách Thú Vương Nhị chuyển 200 HP, ba đòn, mạnh hơn khi HP dưới 30%.
- Bốn bản đồ với cửa ở rìa, nhớ vị trí, overlay tên khu vực, autosave; safe-zone không có quái.
- Nhặt tài nguyên theo ID, sói rơi nguyên thạch, inventory cộng dồn và được lưu.
- Không Khiếu tư chất Bính 44%, chân nguyên chung, hấp thu 1 nguyên thạch / 2.8 giây / tối đa +14, ôn dưỡng và đột phá tách biệt, giới hạn Tam chuyển đỉnh phong.
- GuDatabase từ mười Cổ mẫu của v0.20: đã nối mã chiêu Nguyệt Quang, Trinh Sát, Ảnh Bộ, Ngọc Bì, Cường Lực, Thảo Mộc. Các Cổ còn lại đánh dấu `not_implemented`.
- NPC role dialogue, interaction elder awakening, shop transactions, inn rest; mobile Gu inventory chọn rồi chạm slot, PC bấm phím 0–9, lưu loadout.
- NPC định kỳ chọn đích và A*; sói FSM tuần tra / đuổi / báo đòn / đánh / về vị trí.

## Kiểm tra đã thực hiện
- `pytest tests/test_project.py` kiểm tra cấu trúc, PNG decode, tham chiếu tệp, map, dữ liệu Cổ và scene.
- `python tools/audit_syntax.py` chỉ rà whitespace/ngoặc kép cơ bản; không có giá trị thay thế Godot parser.

## CHƯA KIỂM THỬ GODOT
- Môi trường tạo bản bàn giao không có Godot Engine/Android export templates, không thể mở/biên dịch và kiểm thử scene hoặc tạo APK thật.
- Không chứng nhận NPC pathfinding, collision, UI touch hay save hoạt động trong Godot đến khi chạy editor/runtime.
- Chưa đo FPS/hiệu năng Android hoặc thử trên điện thoại thật.

## PLACEHOLDER & chưa hoàn thiện
- Wolf 8 hướng và icon vật liệu mới là pixel art tạo bằng mã; CHƯA là thiết kế nghệ thuật cuối cùng.
- Sprites NPC cũ chỉ có 4 hướng, tám hướng hiện là ánh xạ tạm chứ chưa có tám góc vẽ riêng.
- Player có sprite idle/walk/punch/kick/cast tám hướng; còn thiếu sheet run/hit/death độc lập.
- Wolf nhiều trạng thái hiện dùng chung một sheet và đổi tốc độ: chưa có từng bộ cels chuyên dụng cho hit/death/attack.
- V0.20 HTML **giữ nguyên** ở `legacy/CoTrung_v020_reference.html`; dự án Godot v0.16 cũ ở `legacy/CoTrung_Godot_v016_reference.zip`. Các sự kiện/truyện chi tiết, nội thất và minigame của những bản trước chưa được chuyển native hết.
- Không có APK. Không ghi nhận bất kỳ bài test Godot thực tế nào trong bản giao này.

## Bước QA ưu tiên tiếp theo
1. Mở Godot 4.3+ trên PC, import project và ghi lại parser errors (nếu có), sửa cho tới khi scene chạy.
2. Test Sơn Trại: chuyển động 8 hướng, collision vật thể, hội thoại gia lão, khởi tạo Không Khiếu, cứu/lưu.
3. Test Ngoại Trại: chiến đấu dã lang + loot, trinh sát, ôn dưỡng và hấp thu.
4. Test Android: cảm ứng nhiều ngón, màn hình ngang, layout/scale và FPS.
5. Phát triển lại asset riêng theo chuẩn pixel 8 hướng cùng các animation chưa xong.
