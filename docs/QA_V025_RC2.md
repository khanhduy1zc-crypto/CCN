# QA v0.25 RC2 — Animation & Wing Repair

Trạng thái nghiệm thu: **CHƯA HOÀN TẤT**. Tuyệt đối phân biệt `PASS` (đã kiểm tra), `FAIL` và `NOT TESTED`.

| Hạng mục | Kết quả | Phương pháp / Giới hạn |
|---|---|---|
| Atlas Phương Nguyên 8 hàng, 6 frame/hàng | PASS (tĩnh) | PNG RGBA, kích thước, chân walk/run có cùng baseline |
| NPC 8 hàng, gait chân trái/phải | PASS (tĩnh) | 8 vai, 6 khung; độ khác nhau vùng chân được kiểm tra |
| NPC Đông Bắc đủ art gốc độc lập | **FAIL (art)** | Ảnh nguồn chỉ có 7 góc; RC2 hiện dùng pixel chỉnh lại |
| Cốt Dực có asset tách trước/sau và 6 phase | PASS (tĩnh) | 4 trạng thái, 8 hướng, sprite đã xuất |
| Cốt Dực không kích hoạt walk/run trên mặt đất | PASS (mã) | Branch Player dùng `fly_idle/fly_move` khi bay |
| Cánh gắn đúng lưng ở cả 8 hướng trong Godot | **NOT TESTED** | Cần review F6/F5 |
| Phi kiếm chạm chân đúng 8 hướng trong Godot | **NOT TESTED** | Giữ rig cũ, chưa xác nhận bằng engine |
| Camera/Y-sort và các asset map v0.25 RC1 | PASS (tĩnh) | Đã giữ và so sánh bản đồ, script nền |
| NPC AI đi đúng hướng trong Godot | **NOT TESTED** | Đã chỉnh vector face nhưng chưa đo runtime |
| Khai Khiếu, NPC dialogue, combat, save/load | **NOT TESTED** | Source giữ nguyên, vẫn cần F5 regression |
| Godot parser F5 | **NOT TESTED** | Không có executable Godot trong môi trường này |
| FPS trên Android/PC | **NOT TESTED** | Không đo được |

## Test hiện thực

- Bộ kiểm tra Python của source: **95 bài PASS** (bản RC2 ở thời điểm đóng gói; chưa thay thế cho Godot runtime).
- Quét cú pháp GDScript ở mức hạn chế (`tools/audit_syntax.py`) không phát hiện lỗi indent/quote. Không coi đây là kiểm tra parser thực tế.
- `tests/v025_rc2_runtime.gd` được kèm theo, **chưa chạy**.
- GIF hoạt ảnh được tạo từ atlas (không phải screen capture của Godot).

## Việc cần làm để lên final

1. F6 trong Godot: quay/chạy đủ 8 hướng, quay video thực tế và chỉnh góc cánh; đo từng frame tiếp xúc kiếm.
2. Vẽ mới góc Đông Bắc cho các NPC, thay các khung walk kỹ thuật bằng hoạt ảnh tay/chân/áo tác giả hoàn chỉnh.
3. F5 kiểm thử Khai Khiếu, Cổ Trinh Sát, Ngọc Bì, Hỏa Tiễn/Nguyệt Nhận, Kiếm Độn/Cốt Dực, bản đồ, save/load.
4. Nếu Godot báo parser/runtime, sửa mọi lỗi trước khi gắn nhãn v0.25 chính thức.
