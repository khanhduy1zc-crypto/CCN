# Cổ Trùng Godot v0.23 — World Sprites & Traversal (bản chờ nghiệm thu Godot)

## Nguồn gốc
Phát triển **trực tiếp từ v0.22.4**. `Main.tscn`, bốn khu Thanh Mao Sơn, hệ Khai Khiếu, hội thoại, tu luyện, Ngọc Bì, Trinh Sát, Nguyệt Nhận, AI, loot, minimap, hotbar và save/load được giữ lại. Không phải dự án xây dựng lại từ đầu.

## Mở game
1. Giải nén ZIP, import `project.godot` bằng Godot **4.x** (máy người dùng trước đó sử dụng 4.7.2).
2. Mở `scenes/Main.tscn`, nhấn **F5**. Vùng khởi đầu vẫn là **Cổ Nguyệt Sơn Trại**.
3. Mở `scenes/V023ArtReview.tscn`, nhấn **F6** để xem sprite 8 hướng; dùng **Tab** chuyển nhân vật, **1–8** đổi hành động.
4. Nếu có Godot CLI, chạy bài test runtime **chưa chạy tại môi trường tác giả**: `godot --headless --path . --script res://tests/v023_runtime.gd`.
5. Chạy test mã/asset bằng `python -m pytest -q tests` (yêu cầu Pillow, pytest).

## Điều khiển giữ nguyên
PC: WASD đi, Shift chạy, E tương tác, J/L quyền cước, K túi Cổ, C Không Khiếu, T ôn dưỡng, B đột phá, R hấp thu nguyên thạch, P lưu, 0–9 dùng Cổ. Mobile dùng cần ảo, nút tương tác và hotbar cũ trong chế độ Mobile.

## Dùng 2 Cổ bay
- Phương Nguyên cần **Khai Khiếu, đạt Nhị chuyển**, đủ nguyên thạch và đến NPC **Cổ thương Giang Nha / Tiệm Cổ Trùng** để mua Cổ.
- **Kiếm Độn**: giá **18 nguyên thạch**, tiêu hao **18 chân nguyên**, đi nhanh **322 px/s**, bay tối đa **5,2s**, hồi chiêu **24s**. Gán ô **4** khi mua.
- **Cánh Dực**: giá **24 nguyên thạch**, tiêu hao **12 chân nguyên**, bay **163 px/s**, tối đa **12s**, tiêu hao duy trì **0,85 chân nguyên/s**, hồi chiêu **26s**. Gán ô **5** khi mua.
- Cổ không dùng trong Sơn Trại (vùng an toàn), nhưng có thể dùng tại Ngoại Trại, Núi Thanh Mao, Dưới Chân Núi. Không thể bật chồng cả hai, không bay khi hấp thu nguyên thạch.
- Bay vượt tile suối (`W`,`w`) và đá thấp/bụi được gắn `traversal_flag=low`. Tường nhà, cây lớn, núi `X` và biên map không thể xuyên qua. Khi hết hiệu lực trên địa hình không thể đứng, tự hạ về vị trí đất hợp lệ cuối cùng; không tạo vị trí đứng kẹt.
- Kiếm Độn, Cánh Dực và quy tắc cân bằng là **thiết kế gameplay mới theo yêu cầu**, không được tự nhận là chi tiết nguyên tác.

## Pipeline đồ họa
- Người 64×96 px/frame (vẽ ở grid 32×48, nhân nearest ×2); 8 hướng × 6 khung/hướng mỗi trạng thái. Có **Phương Nguyên**, **8 vai NPC**.
- Quái 96×72 px/frame (grid 48×36, nearest ×2); 8 hướng × 6 khung/hướng mỗi trạng thái. **Dã lang, Cuồng lang, Thú vương, Lợn rừng**.
- Riêng lợn rừng có `charge` 8 hướng; hai Cổ bay có layer summon/end/idle/move; Kiếm Độn có thêm tư thế riding của Phương Nguyên.
- 10 sprite world pickup loại vật liệu khác nhau, PNG RGBA và **không tái dùng icon inventory**.
- Lọc ảnh nearest; **không cắt concept làm sprite**. Concept vẫn dùng cho gallery/portrait.

## Trạng thái thực tế
- **Đã làm trong source**: atlas và data/mapping 8 hướng; SpriteFrames động; logic flight/traversal và giới hạn; save state, cooldown; Gu Database; thế giới cũ giữ lại.
- **Đã kiểm tra tĩnh bằng Python**: kích thước/alpha, ánh xạ atlas, trạng thái và đường dẫn, Gu config, JSON map, lưu logic nguồn, tính toàn vẹn asset.
- **Chưa kiểm chứng**: chạy F5/F6 thực tế Godot, AI/collision/tốc độ render Android, hoạt ảnh chân có trượt khi FPS biến thiên, chất lượng art cuối cùng. Không có APK.
- **Cần nâng art**: biến thể mặt/thân người vẫn dựa chung cấu trúc pixel của Phương Nguyên (thêm áo/tóc/mũ/phụ kiện mới); sói và lợn rừng đã có silhouette riêng nhưng hiện là art production draft, **chưa đạt mức chi tiết concept**. Không thể gọi hoàn thiện mỹ thuật cuối cùng khi chưa được duyệt.

Đọc `docs/QA_V023.md` và `docs/ASSET_MANIFEST_V023.json` để nghiệm thu từng phần. Mọi sửa đổi tiếp theo nên làm trên v0.23, giữ v0.22.4 làm đối chiếu.
