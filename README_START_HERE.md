# CỔ TRÙNG — Bắt đầu tại đây

> Trạng thái hiện tại: xem [`docs/STATUS.md`](docs/STATUS.md). Nội dung v0.24 bên dưới là ghi chú lịch sử của mốc art reboot, không còn là trạng thái mới nhất.

Đây là source Godot 4 tiếp tục trực tiếp từ v0.23.2. Runtime hiện dùng bộ
sprite mới tại `assets/v024/`; art v0.23 vẫn được giữ trong source để đối
chiếu nhưng không còn được renderer nhân vật sử dụng.

## Mở dự án

1. Godot Project Manager → **Import** → chọn `project.godot`.
2. Chờ Godot import toàn bộ PNG.
3. Bấm **F5** để vào game.
4. Bấm **F8** để bật phiên QA không ghi save. Ô 1: Hỏa Tiễn, ô 4: Kiếm
   Độn, ô 5: Cốt Dực.

## Các điểm cần thử đầu tiên

- Phương Nguyên có đủ tám hướng và chuyển động mới.
- Dã lang có thân thon/mõm dài; lợn rừng có thân bè/nanh và bờm rõ.
- Kiếm Độn hiển thị phi kiếm dưới chân; Cốt Dực hiển thị cánh sau lưng.
- Kiếm/cánh duy trì cho tới khi bấm tắt, cạn chân nguyên, đổi sang khu cấm
  bay hoặc bị buộc hạ xuống. Không còn bộ đếm thời gian bay cố định.
- Khi đạt độ cao bay, đòn cắn/húc mặt đất không gây sát thương. Đòn được
  khai báo `both` hoặc `air` vẫn có thể đánh trúng.

## Kiểm thử

- Trên máy có Godot:
  - `godot --headless --path . --editor --quit`
  - `godot --headless --path . --script res://tests/v024_runtime.gd`
- Báo cáo chi tiết: `docs/QA_V024.md`.

Đây là **v0.24 RC1** cho tới khi chạy F5 và hoàn tất checklist hình ảnh trên
máy có Godot. Không coi là nghiệm thu cuối nếu kiếm/cánh chưa hiện đúng trong
runtime thực tế.
