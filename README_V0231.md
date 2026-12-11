# CỔ TRÙNG — v0.23.1 CREATURE IDENTITY & MOBILITY FIX

Bản cập nhật trực tiếp trên source **v0.23**, **không dựng lại dự án**. Đây là mã nguồn Godot 4, **không phải APK**. Giữ nguyên `user://co_trung_v021.json`; nếu đang chơi, nên sao lưu file lưu của Godot trước khi thử.

## Chạy game

1. Giải nén toàn bộ ZIP vào một thư mục mới.
2. Godot 4.x → Import → chọn `project.godot` → mở `scenes/Main.tscn` → **F5**.
3. Để xem atlas người/sói/lợn rừng riêng: mở `scenes/V0231CreatureReview.tscn` → **F6**; phím `1` đứng, `2` đi, `3` chạy, `4` đánh, `5` trúng đòn, `6` gục. Hàng được sắp xếp S / SE / E / NE / N / NW / W / SW. Đây là một **scene kiểm tra asset**, không thay thế game chính.

## Kiểm thử hai Cổ bay và Hỏa Tiễn ngay (không cần cày tu vi)

- Trong game, nhấn **F8**, hoặc mở **O → QA thử Kiếm Độn/Cánh Dực/Hỏa Tiễn**. Chức năng chỉ phục vụ nghiệm thu.
- Nhân vật chuyển tới **Ngoại Trại**, tạm đạt Nhị chuyển, được cấp ba Cổ và nguyên thạch để thử.
- Hotbar QA: **1 = Hỏa Tiễn**, **2 = Nguyệt Quang**, **4 = Kiếm Độn**, **5 = Cánh Dực**.
- Đưa chuột về hướng sói rồi nhấn **1**: bắn projectile lửa, tiêu hao 9 chân nguyên, cooldown 3 giây, gây 17 sát thương nếu trúng.
- Nhấn **4**: Kiếm Độn, chạy/bay nhanh trong 5,2 giây, tiêu hao 18 chân nguyên, hồi chiêu 24 giây.
- Nhấn **5** khi đã kết thúc Kiếm Độn: Cánh Dực, bay linh hoạt 12 giây, tiêu hao 12 chân nguyên khi bắt đầu và 0,85/giây khi duy trì, hồi chiêu 26 giây.
- Hãy thử băng qua suối và chướng ngại thấp; **nhà, núi kín và mép bản đồ phải chặn cả hai**.
- **QA KHÔNG GHI SAVE**; tắt game rồi F5 lại để trả về dữ liệu lưu thật. Trên mobile có nút QA trong `O → Cài đặt`.

## Mở khóa thông thường (không QA)

- Khai Khiếu tại **Gia lão học đường** (Nhất chuyển, Bính đẳng 44%).
- Đến thương nhân **Cổ thương Giang Nha** tại Sơn Trại: **Hỏa Tiễn** giá 8 nguyên thạch sau Khai Khiếu, gán mặc định phím **6**.
- Đạt **Nhị chuyển**, mua **Kiếm Độn** 18 nguyên thạch và **Cánh Dực** 24 nguyên thạch tại cùng thương nhân, gán mặc định **4 và 5**.
- Muốn đổi hotbar, nhấn **K**, chọn Cổ sở hữu rồi bấm ô 0–9.
- Hai Cổ di chuyển **không được kích hoạt trong Sơn Trại an toàn**; ra Ngoại Trại, Núi Thanh Mao hoặc Dưới Chân Núi.
- Kiếm Độn và Cánh Dực là cơ chế thiết kế cho gameplay trong dự án, chưa được tuyên bố là công năng nguyên tác.

## Những file chính đã đổi

- `assets/production/hero_*_8dir.png` — sprite Phương Nguyên được vẽ lại **pixel native 64×96**; 8 hướng, 6 khung/hướng, idle/walk/run/punch/kick/cast/hit/death và riding.
- `assets/production/{wolf,wolf_crazy,wolf_king,boar}_*_8dir.png` — thú vẽ mới **frame 128×96**, silhouette phân biệt; lợn rừng có charge.
- `actors/directional_sprite.gd` — region 128×96 cho họ thú mới, neo chân -42, lọc nearest.
- `world/fire_projectile.gd` — projectile Hỏa Tiễn vẽ riêng, dùng va chạm quét đoạn và kiểm tra cự ly gần của lớp projectile đã có.
- `data/gu_database.json`, `assets/gu_hoa_tien.png` — dữ liệu/icon Cổ Hỏa Tiễn.
- `modules/main_controller.gd`, `ui/touch_hud.gd` — mở khóa thương nhân, hotbar, QA sandbox và bắn định hướng.
- `scenes/V0231CreatureReview.tscn` — scene xem animation 8 hướng.
- `tools/build_v0231_sprites.py` — bộ dựng pixel art native có thể tái tạo atlas (không dùng ảnh concept).

## Chất lượng và giới hạn

- Vẫn là **vòng sản xuất art thứ hai**, chưa được duyệt là pixel art cuối cùng ngang concept. Ảnh này được vẽ mới theo khung pixel bằng code, không dùng ảnh concept thu nhỏ. Hình dạng sói/lợn rừng đã khác nhau nhưng chi tiết lông và nhịp chân vẫn phải duyệt trực tiếp trong Godot.
- Các sprite NPC hiện giữ atlas v0.23, không thay đổi.
- Kiếm Độn/Cánh Dực dùng lớp chuyển động v0.23; phiên bản này ưu tiên **sửa đường mở khóa và thử được** chứ chưa bổ sung địa hình nhiều tầng.
- Hỏa Tiễn có đạn, hướng ngắm, collision, sát thương và hình lửa riêng, nhưng **chưa có hiệu ứng đốt theo thời gian**.
- Không có Godot Engine trong môi trường xây dựng, **chưa chạy F5/F6, chưa có kết quả đo FPS, chưa có APK**.

## QA

- Python: `python -m pytest tests -q` — kiểm tra sprite, alpha, 8 hướng, dữ liệu Cổ và các module cũ.
- Godot có engine: `godot --headless --path . --script res://tests/v0231_runtime.gd`. Đây là bài test bàn giao, **chưa chạy được tại môi trường tạo file**.
- Bài kiểm tra cuối cùng cần thực hiện trong F5: sói/lợn rừng di chuyển đủ hướng, hoạt ảnh tấn công/trúng đòn; Cổ bay qua suối nhưng không qua nhà/núi; Hỏa Tiễn định hướng chuột và trừ HP; save/load; các hệ thống cũ.

Xem `docs/QA_V0231.md` để phân biệt các kết quả kiểm tra đã chạy và những mục chưa xác nhận trong runtime.
