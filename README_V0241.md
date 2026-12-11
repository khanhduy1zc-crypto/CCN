# Cổ Trùng Godot v0.24.1 — QA & Terrain Foundation

Đây là **bản tiếp nối trực tiếp v0.24 RC1**, không phải game HTML hoặc dự án dựng lại.

## Những gì thực sự thay đổi

1. **Sửa pipeline NPC:** file `assets/v024_source/npc_roles_master.png` chỉ có **7 hàng pose nguồn**, khoảng cách các hàng không đều; v0.24 RC1 chia thành 8 dải bằng nhau khiến đầu, chân, thân NPC bị cắt. `tools/fix_v0241_npc.py` phục hồi đầy đủ 7 dáng và thay 56 atlas runtime trong `assets/v024/`. **Góc NE vẫn lấy tạm dáng E** vì nguồn không chứa góc NE riêng: đây là thiếu hụt art, không được nghiệm thu là đủ 8 hướng người NPC.
2. **Sửa rig phi kiếm và cánh:** `actors/mobility_visual.gd` dùng điểm neo phụ kiện theo từng hướng; `actors/player.gd` đưa sprite tư thế cưỡi xuống nhẹ để bàn chân ở đúng gần lưỡi kiếm. Giữ luật duy trì/trừ chân nguyên/collision bản v0.24.
3. **Nền địa hình giai đoạn 1:** thêm 72 tile 84×48 trong `assets/terrain_v0241/` (cỏ, rừng, đất, đá đường, núi, nước, 12 biến thể mỗi nhóm) *không vẽ viền đen từng ô*. `AreaView021` đọc legend JSON như cũ, chỉ thay texture dựa trên loại nền. `TileChunk021` tô lấp khe subpixel tại biên hình thoi. **Không đổi vị trí nhà, NPC, collision, traversal hoặc đường chuyển map**.
4. **Giữ source:** `assets/v024_source/`, atlas Phương Nguyên, quái, Cổ, HUD, Gu DB, tu luyện và các scene cũ nguyên vẹn. Cập nhật manifest SHA-256 đúng các atlas runtime mới.

## Cách mở

1. Giải nén ZIP v0.24.1 vào thư mục mới.
2. Godot 4.x → Import → chọn `project.godot`.
3. Chọn tab **2D**, nhấn F5 và thử cả 4 khu.
4. Khi ở ngoài trại, F8 (QA mode của v0.24) để xem Cổ bay; gán / dùng theo hotbar đã có.
5. Kiểm các mặt NPC S/E/N/W và góc chéo; **NE là góc chưa có pose riêng**.

Để kiểm tra project có parse/load bằng engine thực sự, dùng Godot terminal tại thư mục project:

```bash
godot --headless --path . --script res://tests/v0241_runtime.gd
```

Trên Windows có thể thay `godot` bằng đường dẫn đầy đủ tới Godot `.exe`.

## Chất lượng / phần chưa hoàn thành

- Bộ này sửa **cắt sprite NPC**, chưa vẽ thêm pose NE chuẩn và chưa có animation chân NPC vẽ riêng cho từng frame. Chuyển động NPC hiện vẫn có mức độ lặp, chưa đạt chất lượng nhân vật chính.
- Mặt nền được khử lưới ô, thêm biến thể thảo mộc/đất đá nhưng đây là **terrain pass đầu tiên**. Cần thêm bờ suối, cây bụi nhiều lớp, sương núi, độ cao đá và kiến trúc Sơn Trại để đạt mục tiêu art cuối cùng.
- Vị trí phi kiếm/cánh được hiệu chỉnh bằng mã và offset nguồn; cần **F5 trên máy có Godot** để đo chính xác camera/UI và xác nhận cảm giác cưỡi/bay. Không tuyên bố đã nghiệm thu runtime tại môi trường đóng gói.
- Không thay thế NPC bằng ảnh concept/portrait, và không thay dữ liệu game cũ.

## Các file đáng chú ý

- `actors/mobility_visual.gd`, `actors/player.gd`
- `world/area_view.gd`, `world/tile_chunk.gd`
- `assets/terrain_v0241/*.png`
- `assets/v024/npc_*_8dir.png`
- `tools/fix_v0241_npc.py`, `tools/generate_terrain_v0241.py`
- `tests/test_v0241_visual_fixes.py`, `tests/v0241_runtime.gd`
- `docs/Terrain_Before_After_v0241.png`, `docs/NPC_Repair_v0241.png`
