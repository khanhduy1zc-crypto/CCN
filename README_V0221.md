# CỔ TRÙNG — Godot 4 · v0.22.1 (patch)

**Gốc:** v0.22, không thay thế các scene/map/tu luyện/HUD/Nguyệt Nhận đã có.
**Phạm vi:** Quyển 1, tối đa Tam chuyển đỉnh phong.

## Chạy bằng Godot

1. Giải nén cả thư mục dự án; giữ `project.godot`, `actors/`, `assets/`, `modules/`, `world/`, `ui/`, `data/`, `scenes/` cùng cấp.
2. Godot 4.3 trở lên → **Import** → chọn `project.godot` → chờ nhập tất cả PNG → nhấn **F5**.
3. Trong game, gặp gia lão học đường để Khai Khiếu, vào Túi Cổ **K** và gán **Ngọc Bì** cùng **Trinh Sát** vào hotbar.
4. Sang **Ngoại Trại** hoặc **Núi Thanh Mao** để tìm lợn rừng. Khu Sơn Trại không có quái.
5. PC: **WASD** di chuyển, **Shift** chạy, **0–9** dùng Cổ, **K** túi Cổ, **R** hấp thu nguyên thạch, **C** Không Khiếu, **E** nhặt, **P** lưu. Điều khiển mobile trong cài đặt **O**.

## Chức năng mới trong mã

### Trinh Sát Cổ

- Thời gian 12 giây; hồi 16 giây; 7 chân nguyên (thông số gameplay thử nghiệm tại `data/gu_database.json`).
- `ScoutTracker0221` duy trì marker theo **đối tượng sống** (WeakRef), **ID** và **map**. Quét lại mỗi 0,15 giây.
- Mục tiêu đã chết, tài nguyên nhặt rồi, đối tượng bị xóa, ra khỏi tầm, bị chắn bởi địa hình cứng, hết thời gian, đổi khu: marker bị loại bỏ; không serialize vào save.
- Một số lợn rừng ẩn trong bụi: phát hiện **dấu vết ở chỗ kiếm ăn** trước khi tìm được **vị trí chính xác**. Không quét xuyên nhà, đá hay vách cản. Nguy hiểm có mũi tên cảnh báo và dấu trên minimap.
- Hệ thống quét *không cho biết đầy đủ chỉ số, vật phẩm, thông tin của mọi mục tiêu*.

### Ngọc Bì Cổ

- Cấp Nhất chuyển, kích hoạt **5** chân nguyên, **35 HP hộ thể**, **10 giây**, phí duy trì **0,75 chân nguyên/giây**, **12 giây hồi kể từ lúc kết thúc**.
- Hộ thể chặn sát thương trước, dư chuyển HP. Có thể bị phá, hết thời gian, tự tắt bằng nút skill lần hai, hoặc hết chân nguyên.
- Khi bật hộ thể rồi hấp thu nguyên thạch, Ngọc Bì vẫn duy trì và trừ chân nguyên đúng. Hấp thu chỉ bị gián đoạn khi sát thương xuyên tới cơ thể.
- HUD hiển thị độ bền/thời gian/hồi; mã vẽ đường viền ngọc bích áp sát nhân vật, không phải một quả cầu lớn.
- Lưu `defense_state` (HP, thời gian còn lại, cooldown) vào **save v21 cũ** theo trường tùy chọn, nên save cũ thiếu trường vẫn đọc được.

### Lợn rừng

- JSON thêm lợn rừng tại `ngoai_trai`, `nui_thanh_mao`. Không có ở sơn trại.
- AI: kiếm ăn → nghỉ → báo động → lao → hồi sức → về ổ; tầm phát hiện 215 px, lượng HP mặc định 58, va chạm lao 13 HP.
- Một cú lao chỉ gây một lần sát thương; bước lao chia đoạn để kiểm tra chướng ngại. Có báo trước bằng vệt đỏ trong khoảng 0,76 giây.
- Bộ sprite RGBA 8 hàng hướng × 4 frame, 6 trạng thái (`assets/boar_*_8dir.png`). **Đây là sprite tạm để triển khai AI, chưa phải bộ art cuối cùng đã được duyệt.** Bảng concept do người dùng cung cấp nằm tại `docs/boar_concept_reference.png`. Gói 11 model đã duyệt nằm ở `docs/concept_references/` làm tham chiếu.
- Thịt/da/nanh lợn rừng có world sprite (`assets/world_pickups/`) và chỉ được cộng vào túi đồ khi nhặt. Loot đã rơi nhưng chưa nhặt được lưu ở `pending_loot`, không biến mất khi đổi khu/lưu/tải.
- Thịt lợn rừng **chưa** nuôi được Bạch Thỉ Cổ: mới có ID/dữ liệu dự phòng, công thức chăm Cổ sẽ triển khai riêng.

## Các module mới/sửa

| Module | Mục đích |
|---|---|
| `modules/scout_tracker.gd` | Vòng đời marker quét, nguồn WeakRef, phạm vi/LOS, dấu vết |
| `modules/gu_system.gd` | Kỹ năng Ngọc Bì, drain, cooldown, tính sát thương hộ thể |
| `modules/main_controller.gd` | Lưu state, nhặt loot, spawn lợn rừng, nối HUD/minimap |
| `actors/boar.gd` | FSM lợn rừng, charge va chạm phân đoạn |
| `actors/directional_sprite.gd` | Nạp atlas lợn rừng theo 8 hướng |
| `world/indicator_overlay.gd` | Trinh sát theo marker hiện hành, hiệu ứng hộ thể |
| `ui/minimap_controller.gd` | Dấu nguy hiểm/tài nguyên đã được phát hiện |
| `ui/touch_hud.gd` | Chỉ báo Ngọc Bì và vật liệu lợn rừng |
| `modules/save_data.gd` | Dữ liệu hộ thể và vật phẩm chưa nhặt (backward-compatible) |
| `data/*.json` | Thông số chỉnh sửa và 3 loại vật liệu mới |

## Kiểm thử và giới hạn

- **Đã chạy:** `python -m pytest -q tests/test_v0221_static.py` → 8/8 nhóm **kiểm tra tĩnh/dữ liệu** đạt. Atlas, dữ liệu map, cập nhật module và cấu trúc asset được kiểm tra.
- **Chưa chạy tại đây:** Godot Editor/F5, Godot headless, tương tác thực trong game và đo FPS. Môi trường tạo dự án không có Godot Engine.
- Đã kèm `tests/v0221_runtime.gd` để chạy trên PC có Godot: `godot --headless --path . --script res://tests/v0221_runtime.gd`. **Kịch bản test này chưa được thực thi trong môi trường tạo file.**
- Cần **F5 nghiệm thu thực tế** marker khi tiêu diệt/đổi map/hết hạn, Ngọc Bì chống sói và lợn rừng, lợn rừng lao không xuyên đá, animation ở đủ hướng, rơi đồ và load save.
- Sprite lợn rừng và lớp viền ngọc là **placeholder kỹ thuật**, chưa ngang chất lượng concept tham khảo.

Xem chi tiết ở `docs/QA_V0221.md`.
