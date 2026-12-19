# Chương 2 · Thiết Bì Trư Vương

Để vào trận thử, chạy `godot --script res://tools/try_boar_hunt.gd` từ thư mục dự án đã import bằng Godot 4.7.2. Bấm **Bắt đầu săn**. Nhân vật đã Khai Khiếu, có Nguyệt Quang ở ô 1 và dùng phiên riêng không lưu tiến độ.

## Vì sao chọn trận này

Ở bản 3D `ce4a10a`, cú húc bắt đầu ở tốc độ 1 m/s trong bước vật lý đầu tiên. Kiểm tra vật cản coi mọi tốc độ dưới 2,9 m/s là kẹt. Boss giậm ngay sau khi di chuyển khoảng 2 cm. Chỉ dẫn đường và phần thưởng đã có sẵn, nên ưu tiên sửa tương tác giữa né đòn và dùng Cổ.

## Đối chiếu

Dùng Main.tscn ở 60 bước vật lý mỗi giây. Đặt người chơi cách điểm sinh của boss 7 m về phía Nam, 100 HP, không khiên. Trong phép đo riêng này các quái khác đứng yên. Lượt né di chuyển sang phải từ khung 19 đến hết khung 70. Đọc HP sau 169 khung.

| Phép đo | ce4a10a | Sau sửa |
|---|---:|---:|
| Độ dịch chuyển khi kết thúc cú húc đầu tiên | 0,02 m | 8 m |
| Đứng yên | 100 HP | 77 HP |
| Né ngang | 100 HP | 100 HP |

## Tiêu chí nghiệm thu

1. Hướng húc khóa khi vệt chuyển đỏ. Né ngang tránh được húc và chạy ra khỏi vòng tránh được giậm.
2. Bắn sớm gây 21 sát thương, bắn trượt vẫn hồi chiêu. Chỉ Nguyệt Quang trúng trực tiếp lúc hiện vòng giậm mới ngắt đòn và mở 2,4 giây phản công.
3. Thua rồi tải lại vẫn săn được. Thắng nhận 8 nguyên thạch và chuyển sang Chương 3 nếu đi đúng tiến trình. Tải lại không nhân thưởng, vẫn nhặt được thêm 12 nguyên thạch.

Bài `tests/boar_hunt_runtime.gd` trong `tools/verify.ps1` chạy với các quái khác hoạt động và đường dẫn lưu riêng. Khi chạy tất cả các bài kiểm tra, dùng thư mục dữ liệu Godot tạm và xác nhận đường dẫn `user://` trước vì một số bài cũ dùng tệp lưu mặc định.
