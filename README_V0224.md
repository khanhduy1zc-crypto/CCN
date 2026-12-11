# CỔ TRÙNG — Godot v0.22.4: WORLD SPRITE PRODUCTION FIX

**Gốc phát triển:** sao chép nguyên dự án `v0.22.3`; không thay gameplay thành demo mới. Ở bản này chỉ sản xuất & tích hợp **world sprite Phương Nguyên**, không tuyên bố NPC/quái đã có hình chuẩn.

## Kết quả chính

- Tạo **world sprite nguyên bản** bằng các nét pixel ở độ phân giải *logical 32×48*, xuất *64×96* bằng nearest-neighbor ×2, PNG RGBA, không thu nhỏ hay cắt từ concept.
- Atlas cho **8 hướng** (S, SE, E, NE, N, NW, W, SW); **6 khung cho mỗi hướng** của `idle` và `walk` (96 khung trọng tâm). Khung được vẽ lại theo hướng và tư thế, không dùng transform xoay/lật atlas có sẵn.
- Thêm các atlas trạng thái `run`, `punch`, `kick`, `cast`, `hit`, `death` để nhân vật không nhảy về sprite chân dung khi chiến đấu. **Đây là các trạng thái chuyển tiếp kỹ thuật, vẫn cần hoàn thiện diễn hoạt**, đặc biệt gục ngã.
- `actors/directional_sprite.gd` hiện lấy nguồn player `res://assets/production/hero_<state>_8dir.png` trước và **không fallback sang ảnh concept nếu thiếu**. `setup_npc` / `setup_wolf` / `setup_boar` vẫn giữ nguồn v0.22.3.
- Nhân vật game vẫn dùng `Player021` với hitbox, tốc độ, hướng ngắm và thao tác gameplay cũ. Camera chỉnh zoom từ 0.92 thành 1.0 để tránh scale phân số khiến pixel thay kích thước không đều. `TEXTURE_FILTER_NEAREST` giữ nguyên.
- Có scene `scenes/SpriteProductionReview.tscn` để kiểm tra 8 hướng **bằng chính `DirectionSprite021`** đang dùng trong game.

## Mở trên Windows/macOS/Linux

1. Giải nén ZIP ra thư mục mới, giữ v0.22.3 cũ để đối chiếu.
2. Godot 4.x → **Import** → chọn `project.godot`.
3. **F5** để chơi scene chính `scenes/Main.tscn`.
4. Kiểm tra riêng 8 hướng: mở `scenes/SpriteProductionReview.tscn` rồi nhấn **F6**. Nhấn **1** (idle), **2** (walk), **3** (run).
5. Trên map, nhấn WASD và từng tổ hợp WA, WD, SA, SD. Nhấn A rồi thả: nhân vật phải dừng nhìn về Tây. Sử dụng Cổ định hướng để kiểm tra giữ hướng ngắm.

## Xem sprite ngay cả khi chưa mở Godot

- `docs/Phuong_Nguyen_8_huong_0224.png`: 8 hướng với khung phóng lớn **nearest**.
- `docs/Walk_8_huong_0224.gif`: hoạt ảnh 6 khung cùng lúc cả 8 hướng.
- `docs/Walk_frames_4_huong_0224.png`: chuỗi frame walk S/E/N/W.
- `assets/production/hero_idle_8dir.png`, `hero_walk_8dir.png`: **sprite sheet thực tế đưa vào game**.

## Nguồn xây dựng asset (có thể tái tạo)

`tools/build_player_world_sprites_v0224.py` dùng Pillow **vẽ các lớp tóc, mặt, áo, tay, chân, viền pixel** tại độ phân giải gốc. Không đọc file concept đã duyệt; concept chỉ dùng để xác định kiểu tóc và bảng màu. Chạy:

```bash
python tools/build_player_world_sprites_v0224.py
python tools/make_previews_v0224.py
python -m pytest -q tests/
```

## Bảo toàn hệ thống

Bốn bản đồ JSON, Gia lão/Khai Khiếu, hội thoại, không khiếu, chân nguyên, nguyên thạch, Cổ Trinh Sát/Ngọc Bì, Nguyệt Nhận, minimap, AI sói/lợn, loot và save/load vẫn ở đúng các module gốc. **Tuy nhiên bảo toàn mã không đồng nghĩa toàn bộ runtime đã được xác nhận.**

## Giới hạn và hạng mục chưa đạt

- **Không có Godot Engine trong môi trường tạo gói**, nên **chưa chạy F5/F6 hay đo FPS**. Để nghiệm thu ingame, phải chạy dự án trong Godot thật.
- Sprite player mới đã nối vào nhân vật world thực tế, nhưng chất lượng nghệ thuật chỉ là **vòng pixel art đầu tiên**; vẫn cần duyệt mắt về tỉ lệ, chi tiết và nhịp chuyển động trong cảnh.
- Các atlas tấn công/run/hit/death **chưa đạt mức diễn hoạt nghệ thuật cuối cùng**; idle/walk 8 hướng là ưu tiên hoàn thành.
- **0/8 NPC role sprite** và **0 loại quái** được vẽ lại trong đợt này. Chúng vẫn dùng sprite của v0.22.3, không báo cáo sai là đã thay tất cả.
- Không có APK được xuất.

Xem `docs/QA_V0224.md` và `docs/MODEL_STATUS_V0224.md` để nghiệm thu và theo dõi.
