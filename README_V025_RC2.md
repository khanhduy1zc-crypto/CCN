# CỔ TRÙNG v0.25 RC2 — Animation & Wing Repair

**Tình trạng:** Bản ứng viên (RC). Chưa xác nhận Godot F5/F6; không phải APK.

## Nguồn gốc

Tiếp tục **v0.25 RC1**, giữ nguyên map, môi trường, các nhiệm vụ và hệ thống chiến đấu/tu luyện. Các thay đổi tập trung vào `actors/` và sprite atlas mới tại `assets/rc2/`. Không thay nội dung cốt truyện.

## Những gì được sửa trong mã

1. `actors/player.gd`: tách hướng đi và hướng ngắm; chỉ sử dụng hướng ngắm khi đang thi triển kỹ năng. Đi bộ/chạy dùng ảnh chuyển động 8 hướng; đi Cốt Dực dùng `fly_idle/fly_move` chứ không dùng `walk/run`; cưỡi Kiếm Độn tiếp tục dùng `ride_idle/ride_move`. Tốc độ phát animation đi bộ/chạy phụ thuộc tốc độ nhân vật.
2. `actors/directional_sprite.gd`: đường dẫn atlas RC2 cho người chơi và NPC (`idle/walk`), tải thêm hai trạng thái bay mới; các state combat và hit/death cũ giữ nguyên.
3. `actors/npc.gd`: loại bỏ phép nội suy vector quay đầu khi đang di chuyển vì nó có thể khiến sprite hướng sai. Chu kỳ animation đi bộ chậm hơn theo tốc độ NPC.
4. `actors/direction_resolver.gd`: có thêm API xác định góc quay ổn định `resolve_stable`, dành cho phát triển tiếp. Logic `resolve` cũ giữ nguyên.
5. `actors/mobility_visual.gd`: tách cánh thành **lớp trước và lớp sau**, gắn theo hướng, hai lớp đồng bộ cùng frame; hiệu ứng xuất hiện/biến mất khi bay/hạ cánh; cache atlas thay vì dựng lại mỗi lần bật Cổ.
6. `assets/rc2/`: 29 atlas PNG RGBA. Gồm hoạt ảnh Phương Nguyên được ổn định điểm chân; fly_idle/fly_move mới; 8 vai NPC có phiên bản idle/walk, chuyển động boot trái/phải riêng; cánh được xử lý thành back/front với sáu khung hình.

## Những việc cần thử bằng Godot

1. Giải nén dự án vào thư mục **mới**; Godot 4.x → Import → chọn `project.godot`.
2. Mở `scenes/RC2AnimationReview.tscn` rồi **F6**. Đây là scene chạy bằng script thật, không phải ảnh mockup. Dùng `1` đứng, `2` đi, `3` chạy, `4` Cốt Dực, `5` Kiếm Độn. So sánh cả tám hướng.
3. Mở `scenes/Main.tscn`, nhấn **F5**. Thử đi tám hướng, tương tác với Gia lão, đi theo NPC ở Sơn Trại, bay trong Ngoại Trại, chuyển bản đồ và load/save.
4. Khi thử Cốt Dực, xác nhận **chân không phát animation chạy đất**, cánh đi theo lưng và tắt đúng; khi thử Kiếm Độn kiểm tra chân trên lưỡi kiếm ở cả tám hướng.
5. Có thể chạy native smoke (nếu đã cài Godot CLI): `godot --headless --path <thu-muc-du-an> --script res://tests/v025_rc2_runtime.gd`.

## Tài nguyên GIF

- `CoTrung_v025_RC2_PhuongNguyen_8huong.gif`
- `CoTrung_v025_RC2_CotDuc_8huong.gif`
- `CoTrung_v025_RC2_KiemDon_8huong.gif`

Các GIF này **được tạo từ atlas bằng Python**, không phải quay trong Godot. Không dùng chúng để xác nhận game runtime đã hoạt động.

## Giới hạn

- NPC nguồn chỉ có **7 dáng góc nhìn độc lập**. Dáng Đông Bắc RC2 là điều chỉnh pixel trên dáng có sẵn; cần artist vẽ mới hoàn toàn cho chuẩn nghiệm thu.
- Gait NPC được chỉnh phần boot và chân; chưa có diễn hoạt thủ công đầy đủ ở thân/tay/áo từng vai.
- Phi kiếm ở một số góc chéo vẫn cần duyệt tư thế và điểm tiếp xúc khi chạy F6.
- Chưa có Godot binary trong môi trường đóng gói nên parser, F5, FPS và clip trong engine đều **NOT TESTED**.
- Không thay model nhân vật và không đổi hình môi trường v0.25 RC1.

Chi tiết tại `docs/QA_V025_RC2.md`.
