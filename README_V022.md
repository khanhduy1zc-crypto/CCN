# CỔ TRÙNG — GODOT v0.22

**Lưu ý tên project:** `config/name` được cố ý giữ nguyên như v0.21.2 để không đổi đường dẫn `user://` và tránh mất save cũ. Đây vẫn là **mã v0.22**.

**Bản nâng cấp từ:** `CoTrung_Godot_v021_2_RESTORE` (Godot 4). Không thay thế gameplay bằng HTML; game chính nằm tại `scenes/Main.tscn`.

## Cách chạy
1. Giải nén ZIP vào thư mục riêng, không ghi đè thư mục dự án cũ.
2. Trong Godot 4.x chọn **Import** → mở `project.godot`.
3. Mở tab **2D**, nhấn **F5**. Nếu Godot báo lỗi, sao chép **lỗi đầu tiên** ở Debugger.
4. WASD di chuyển tám hướng, Shift chạy, J/L đấm/đá, E tương tác, K túi Cổ, C Không Khiếu, R hấp thu nguyên thạch, T ôn dưỡng, B đột phá, 0–9 dùng Cổ, O cài đặt, P lưu.
5. Khai Khiếu với gia lão trong Cổ Nguyệt Sơn Trại để nhận Nguyệt Quang Cổ mẫu. Đưa chuột tới mục tiêu rồi bấm 1 để phóng Nguyệt Nhận.
6. Trong cài đặt chọn Mobile để xem nút cảm ứng (có thể thử bằng chuột trên PC).

## Nâng cấp chính
- `actors/direction_resolver.gd`: quy đổi vector màn hình sang E/SE/S/SW/W/NW/N/NE.
- `actors/directional_sprite.gd`: atlas 8 hàng theo thứ tự S,SE,E,NE,N,NW,W,SW, không dùng hàng quay lưng thay cho W.
- `actors/player.gd`: di chuyển/aim riêng, idle khi không đi được, walk/run/cast/punch/kick/hit/death atlas mới.
- `actors/npc.gd` và `actors/enemy.gd`: hướng nhìn mượt hơn, hit feedback; sprite NPC/Wolf cập nhật.
- `world/moon_projectile.gd`, `world/damage_resolver.gd`: kiểm tra giao cắt đạn trên toàn đoạn và **ngay tại đầu phát** để nhận cả quái đứng sát.
- `world/damage_feedback.gd`: số sát thương nổi + tia trúng đòn.
- `world/pickup.gd`: vật phẩm thế giới dùng ảnh cây thuốc, khoáng, da, thịt, nanh, gỗ, Cổ liệu, chỉ hiện nhãn khi lại gần.
- `ui/touch_hud.gd`: chỉnh độ tương phản, nút kỹ năng khi cooldown, thanh boss, giữ nguyên minimap và modal.
- `tools/build_v022_art.py`: script dựng/làm lại atlas pixel art; **tài nguyên đang được trau chuốt, không phải art cuối cùng**.

## Tệp được giữ lại
Bốn JSON map, 4 scene khu vực, Gu Database, inventory, cultivation, save/load, NPC, minimap, bộ công cụ kiểm tra cũ. Save cũ dùng cùng schema (item mới mặc định 0).

## Kiểm thử và hạn chế
Xem `docs/QA_V022.md`. Đã kiểm thử dữ liệu/asset/logic toán học bằng Python. **Không có Godot Engine trong môi trường phát hành nên F5 chưa được xác nhận, không có APK.**

`docs/Preview_Assets_022.png` là ảnh xem trước sprite và loot lấy trực tiếp từ file art, không phải ảnh chụp runtime.
