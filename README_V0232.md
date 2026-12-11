# CỔ TRÙNG v0.23.2 — RUNTIME FIX & SPRITE DETAIL PASS

**Gói source Godot 4; được phát triển trực tiếp từ v0.23.1.** Không phải APK. Không chép đè thư mục v0.23.1; giải nén ra thư mục mới.

## MỞ GAME

1. Godot Project Manager → Import → chọn `project.godot` trong thư mục này.
2. Godot 4.x: chờ import ảnh xong, chuyển sang tab **2D** và bấm **F5**.
3. Để kiểm tra riêng atlas, mở `scenes/V0231CreatureReview.tscn` và bấm **F6**.
4. Trong game, bấm **F8** để vào chế độ QA không ghi save: `1` Hỏa Tiễn, `4` Kiếm Độn, `5` Cốt Dực. WASD di chuyển, chuột để ngắm Hỏa Tiễn.
5. Bấm lại **4 hoặc 5** khi đang dùng Cổ tương ứng để chủ động hạ xuống. Nếu chân nguyên về 0, tự hạ xuống điểm đất an toàn.
6. Kiểm thử đòn đánh trên không: đợi nhân vật bay lên đủ cao trước khi tới gần sói/lợn rừng. Đòn cận chiến mặt đất bị chặn; đòn đánh được cả mặt đất và trên không vẫn gây sát thương.

## LỆNH TEST TRÊN PC CÓ GODOT

Trong thư mục dự án, lệnh tham khảo:

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/v0232_runtime.gd
```

Tùy phiên bản Godot của máy, chương trình có tên `godot4` hoặc sử dụng đường dẫn tới Godot executable.

Bài test runtime chỉ đọc dữ liệu & tạo đối tượng test; không ghi file save. Sau khi import, **chạy F5 và thử thủ công** các luồng hội thoại, combat, bay, di chuyển, chuyển map, lưu/tải để nghiệm thu.

## THAY ĐỔI

- **P0:** `world/fire_projectile.gd` được viết lại vì file cũ bị thụt lề hỏng; giữ đạn lửa có kiểm tra va chạm quét đoạn cự ly sát từ lớp MoonProjectile.
- **Cơ chế bay:** Cổ Kiếm Độn (18 chân nguyên khởi động, 2,6/giây, tối đa 7 giây, 322 px/s). Cốt Dực (12 khởi động, 1,35/giây, tối đa 18 giây, 185 px/s). Đây là thông số cân bằng gameplay.
- **Bật/tắt:** Dùng lại cùng slot đang bay để tắt. Hai loại không thể dùng đồng thời. Hết chân nguyên, chuyển sang vùng không cho bay hoặc hết thời gian thì hạ cánh an toàn.
- **Độ cao:** Trong ~0,16 giây đầu khi vừa cất cánh vẫn có thể chịu đòn mặt đất; khi đủ độ cao, đòn cắn/húc không trúng. Đòn có `attack_reach = both` vẫn trúng.
- **Art:** 94 atlas nhân vật/NPC/thú được làm một lượt thêm nét pixel và sắc độ nhỏ ở *độ phân giải native*, không resize concept art. Bản gốc từng atlas lưu trong `assets/production_v0231_backup/` để rollback. **Chưa phải bộ nhân vật rework hình khối cấp production**, chỉ là texture/detail pass có kiểm soát.
- **Hồi quy:** Giữ bản đồ, khai khiếu, tu luyện, minimap, hotbar, vật phẩm, trinh sát, Ngọc Bì, AI và save schema. Không thay đổi tên ID lưu của `canh_duc` dù hiển thị tên Cốt Dực để tránh làm hỏng save cũ.

## TRẠNG THÁI NGHIỆM THU

- **Đã thử trong môi trường hiện tại:** 70/70 bài kiểm tra Python; quét đường dẫn preload và class_name; kiểm PNG RGBA, đủ 8 hướng, asset hiện diện; ZIP toàn vẹn.
- **Chưa thực hiện:** chạy `godot --editor` hoặc F5 thực tế; kiểm FPS/Android; kiểm va chạm thật và quá trình bay bằng máy Godot.
- **Chưa đạt:** sprite Phương Nguyên/sói/lợn rừng vẫn dựa trên silhouette v0.23.1, tuy được bổ sung texture pixel. Cần pixel artist dựng lại model và kiểm duyệt 8 hướng; NPC cũng mới trau chuốt bề mặt.

## KHẮC PHỤC LỖI

Nếu bấm F5 còn lỗi: mở Debugger → Errors, lấy lỗi đầu tiên (đường dẫn `res://...:dòng`) kèm ảnh hoặc log. Để kiểm tra preload đầu tiên, xem `world/fire_projectile.gd` và `modules/main_controller.gd`.

Chi tiết xem `docs/QA_V0232.md`.
