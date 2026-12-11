# CỔ TRÙNG 0.21 — DỰ ÁN GODOT 4.3+

> **Trạng thái:** Dự án mã nguồn native GDScript chuyển từ v0.20. Đã kiểm thử dữ liệu/cấu trúc bằng Python; **chưa chạy bằng Godot Engine** do máy tạo dự án không có Godot. Đây **không phải APK** hay một bản game được chứng nhận chạy không lỗi.

## 1) Mở trên PC
1. Cài Godot 4.3+ bản Standard từ website chính thức.
2. Giải nén ZIP v0.21 ra một thư mục có đủ `project.godot`, `scenes/`, `assets/`, `modules/`.
3. Mở Godot Project Manager → **Import** → chọn `project.godot`.
4. Để editor quét và import PNG/GDScript xong, nhấn **F6** ở `scenes/Main.tscn` hoặc **F5** chạy main scene.
5. Nếu Godot báo parser/runtime error, ghi lại dòng lỗi cùng tên file: hiện chưa có engine trong môi trường tạo nên các lỗi này chưa thể được loại trừ hoàn toàn.

## 2) Mở trên Android (không có PC)
1. Giải nén ZIP bằng ứng dụng Files/ZArchiver.
2. Mở **Godot Editor 4.x for Android** và **Import** file `project.godot`, để editor import asset lần đầu.
3. Mở `scenes/Main.tscn`, nhấn nút Play của editor để thử. Xoay ngang điện thoại, chọn **Mobile** ở Cài đặt nếu chế độ Auto không phát hiện đúng.
4. Android Editor là công cụ phát triển, không phải APK độc lập. Bản native chưa có APK để cài như game bình thường.

## 3) Bố cục dự án
- `scenes/Main.tscn`: Scene chơi chính, camera và canvas UI.
- `scenes/areas/*.tscn`: 4 scene khu vực thật (Sơn Trại, Ngoại Trại, Núi Thanh Mao, Dưới Chân Núi).
- `data/maps/*.json`: Tile, nhà cửa, NPC, loot, spawn và cửa chuyển khu giữ nguyên v0.20.
- `assets/*.png`: Tile, nhà, nhân vật 8 hướng từ v0.20; sói 8 hướng và icon vật liệu là placeholder mới.
- `actors/player.gd`: Di chuyển 8 hướng, animation và va chạm theo tile.
- `actors/npc.gd`: NPC vai trò, A* và hoạt ảnh.
- `actors/enemy.gd`: FSM dã lang và boss, nhận damage, rơi đồ.
- `actors/directional_sprite.gd`: Tách sprite atlas thành frame theo trạng thái + hướng.
- `world/area_view.gd`: Nạp JSON, chuyển ô tile isometric sang world, pathfinding, cấm đi.
- `world/tile_chunk.gd`: Render tile theo chunk để tối ưu culling.
- `world/pickup.gd`, `world/moon_projectile.gd`, `world/attack_fx.gd`: Loot, Nguyệt Nhận, quyền phong.
- `modules/inventory.gd`: Số lượng vật liệu và Cổ, hotbar 0–9.
- `modules/cultivation.gd`: Bính đẳng 44%, chân nguyên, hấp thu đá, ôn dưỡng, đột phá.
- `modules/gu_system.gd`: Gu Database, hồi chiêu, buff, trinh sát và di chuyển.
- `modules/save_data.gd`: Lưu JSON tại `user://co_trung_v021.json`.
- `modules/main_controller.gd`: Kết nối scene/actor/AI/điều khiển và sự kiện.
- `ui/touch_hud.gd`, `ui/joystick.gd`, `ui/aperture.gd`: UI game, nút cảm ứng và Không Khiếu.
- `legacy/`: bản HTML v0.20 nguyên gốc, ZIP Godot v0.16 để đối chiếu — **không nằm trên tuyến runtime native**.

## 4) Điều khiển dự kiến
| PC | Hành động |
|---|---|
| W/A/S/D hoặc phím mũi tên | Đi 8 hướng |
| Shift | Chạy |
| J / L | Đấm / đá |
| E | Nói chuyện, nhặt, tương tác |
| 0–9 | Dùng Cổ trên hotbar |
| K | Túi Cổ; chọn Cổ và chạm ô để gán |
| C | Không Khiếu |
| T (giữ) | Ôn dưỡng vách Không Khiếu |
| B | Thử đột phá |
| R | Hấp thu 1 nguyên thạch |
| P | Lưu |
| O | Đổi PC/Mobile |

Trên Mobile: cần ảo bên trái, Đấm/Đá/Nói/Hút/Cổ/Tu bên phải, hotbar ở cạnh dưới. Trong bảng Không Khiếu có nút Hấp thu, Ôn dưỡng và Đột phá.

## 5) Vòng gameplay thử nghiệm
1. Bắt đầu ở **Cổ Nguyệt Sơn Trại** chưa Khai Khiếu, 7 nguyên thạch.
2. Tới học đường và nói chuyện với **Gia lão**; chạm **Tham gia Khai Khiếu** → tư chất Bính 44%. Bản kiểm thử trao một vài Cổ mẫu để xác minh kỹ năng (chưa bám đúng tiến trình sở hữu Cổ của truyện).
3. Kéo/vuốt không bắt buộc: mở **K** chọn Cổ → bấm một slot 0–9. Sử dụng Cổ bằng phím hoặc chạm hotbar.
4. Qua mép Đông tới **Ngoại Trại**, đánh sói/nhặt nguyên thạch và linh thảo, dùng Trinh Sát để tìm tài nguyên/địch ngoài tầm thấy.
5. **R** hấp thu đá → đứng yên 2,8 giây, mất 1 đá, chân nguyên hồi tối đa 14. Nếu bị đánh không có Ngọc Bì, bị gián đoạn.
6. Mở **C**, ôn dưỡng tốn chân nguyên, đủ 100% rồi chủ động bấm Đột phá. Tu vi tối đa Tam chuyển đỉnh phong.
7. Sau khi lên Nhị chuyển, nhận **Ảnh Bộ** mẫu: tăng tốc trong 2,6 giây, không vượt xuyên vật cản.
8. Đi qua các mép bản đồ để chuyển khu. Tự lưu khi đổi khu, chơi lại trong cùng môi trường qua `user://`.

## 6) Lưu ý về chất lượng
- **Không có tuyên bố Godot đã chạy, Android đã đạt 30–60 FPS, hoặc game đã được biên dịch thành APK.**
- Một số mô tả/tên Cổ, luyện Cổ, nội thất, quest và 67 nhiệm vụ HTML chưa được chuyển native; xem `docs/STATUS_V021.md` và `docs/MIGRATION_MATRIX.md`.
- Bộ Cổ mẫu v0.20 hiện có 10 mục, trong v0.21 chỉ 6 công năng đã nối logic native. Các mục khác mang `not_implemented` và không thể gán.
- Tài nguyên mới và các tỷ lệ hấp thu/ôn dưỡng là điều chỉnh gameplay, không xem là nguyên tác.
- Khi có máy với Godot, chạy kiểm thử native trước khi tiếp tục tạo thêm nội dung, đặc biệt là thao tác chạm trên Android.

## 7) Chạy các bài kiểm tra tĩnh
```sh
python -m pip install pillow pytest
cd CoTrung_Godot_v021
python -m pytest tests/test_project.py -q
python tools/audit_syntax.py
```
Bài kiểm tra tĩnh **không thay thế** thao tác Import / Play trong Godot.
