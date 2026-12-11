# QA Cổ Trùng v0.25 RC1

## Đã kiểm tra tại môi trường đóng gói

| Trường hợp | Trạng thái | Phương pháp |
|---|---|---|
| Bốn JSON map không đổi so với v0.24.1 | PASS | So khớp raw bytes bản nguồn ZIP |
| 182 terrain chunk phủ cả bốn map | PASS | Đếm và đối chiếu kích thước PNG RGBA |
| Biên ngoài terrain chunk trong suốt | PASS | Pillow alpha tests |
| World prop map đúng file PNG | PASS | Trích các key `ENVIRONMENT_V025` và so file |
| Trọn bộ 82 phép test hồi quy cũ | PASS | `python -m pytest -q` |
| 6 test mới cho môi trường | PASS | Cùng pytest suite; tổng **88/88** |
| Nguyên dạng script tu luyện/AI/Cổ/Ngọc Bì | PASS | So khớp bytes toàn bộ script actor & module trừ phần hiển thị |

## Chưa thực hiện / chưa nghiệm thu

| Trường hợp | Trạng thái | Lý do |
|---|---|---|
| Godot F5 thành công | NOT TESTED | Không có Godot binary |
| Camera/Y-sort không che người vô lý | NOT TESTED | Cần F5 và quan sát |
| Cỏ/đá/đường/suối chuyển mượt qua nhiều chunk | NOT TESTED | Chỉ đã render static preview |
| NPC không xuyên hoặc bị kẹt công trình mới | NOT TESTED | Kiểm trực tiếp traversal trong engine |
| NPC 8 hướng NE độc lập | FAIL (art pending) | Bản v0.24 nguồn chỉ có 7 dáng NPC |
| Chân nhân vật đúng trên Kiếm Độn ở 8 hướng | NOT TESTED | Chưa có runtime video |
| Cánh Dực bám lưng / đập cánh tự nhiên | NOT TESTED | Chưa có runtime video |
| Hỏa Tiễn, Nguyệt Nhận, Ngọc Bì, Trinh Sát, tu luyện | NOT TESTED | Chưa chạy F5 hồi quy |
| Android 30-60 FPS | NOT TESTED | Chưa có điện thoại/hồ sơ profiler |

## Đề xuất nghiệm thu v0.25 stable

1. Khởi động F5 ở Godot 4.7.2 hoặc Godot 4.x đang cài và đọc Debugger Errors.
2. Đi vòng Sơn Trại qua nhà, rào, cây rồi vào quán trọ và gặp Gia lão; đảm bảo nền không vỡ ô.
3. Ra Ngoại Trại, theo bờ suối, xem bóng cây/đá/nước và animation khi camera di chuyển.
4. Bấm F8 thử Kiếm Độn/Cốt Dực qua đúng các tile thấp và không xuyên tường/biên map.
5. Đi 8 hướng, đánh gần, dùng Trinh Sát, bật Ngọc Bì, Hỏa Tiễn; save/load và đổi map.
6. Ghi rõ lỗi cụ thể + screenshot trước khi đánh dấu PASS.
