# Stage 4 — Môi trường: Đầm Nguyệt Quang

Khu vực mới **Đầm Nguyệt Quang · Rừng Trúc** (`dam_nguyet_quang`, 76×62 ô),
nối ở cạnh **Đông của Ngoại Trại** (đường đá sẵn có ở hàng y≈33–35 chạm biên
đông): đi hết cạnh đông Ngoại Trại để vào đầm, đi hết cạnh tây của đầm để quay
lại (spawn `from_east` [79, 34] ở Ngoại Trại, `from_west` [5, 31] ở đầm).
Nội dung/asset gốc, chỉ lấy cảm hứng khái niệm.

## Bố cục

- **Đầm trung tâm** (~490 ô nước, tô sâu dần theo khoảng cách tới bờ khi bake)
  với đảo giữa đầm: **Nguyệt Đình** (tương tác `shrine`), NPC giữ đầm A Lam
  (`herbalist`, mua linh thảo/Thảo Mộc Cổ), dấu Cổ liệu hiếm, đèn đá, cụm
  nguyệt thạch.
- **Cầu đá** 3 ô ngang đầm, đèn đá hai bên mặt nước; mép cầu có đá viền sáng
  và vệt phản chiếu (vẽ trong `world/tile_chunk.gd`). Nước chặn đi bộ, Cổ di
  chuyển (wings/sword) bay qua được như các map ngoài trại khác.
- **Rừng trúc phía bắc** + hồ nhỏ, khoảng trống giữa rừng có nguyệt thạch và
  dấu Cổ liệu; **lều giữ đầm** ở bờ tây bắc (tương tác `watch`), biển chỉ và
  tuần đầm ở lối vào.
- **Bờ nam** nhiều linh thảo, lau sậy ven bờ, lá sen/hoa sen và vệt trăng trên
  mặt nước (chi tiết runtime trong `tile_chunk.gd`).
- **Sườn đá phía đông**: bệ đá trăng (`shrine`), mạch nguyên thạch, nguyệt
  thạch, chướng ngại thấp (đá/bụi — bay qua hoặc đi vòng), sói/lợn rừng và một
  cuồng lang tinh anh.
- Viền bản đồ là vách đá `X` (chặn cả bay) trừ khe lối vào phía tây.
- Minimap vẽ thêm vòng trắng ở cạnh có lối sang khu vực khác (mọi map);
  công trình/NPC trọng điểm vẫn là chấm vàng/lam như cũ.
- Không khí riêng: tint xanh trăng + hạt bụi lam nhạt (`main_controller.gd`);
  prop đá (đèn đá, nguyệt thạch, biển chỉ) không đung đưa theo gió như cây.

## Asset & tool

- `tools/build_environment_stage4.py` sinh xác định (seed cố định): JSON map,
  exit/spawn nối ở Ngoại Trại, scene khu vực, 5 prop gốc vẽ bằng Pillow
  (`nguyet_dinh`, `den_da`, `lau_say`, `nguyet_thach`, `bien_chi` trong
  `assets/environment_v025/`), 42 chunk terrain bake (blend bờ, nước sâu dần,
  sườn đá sáng dần), preview và mục manifest. Tool tự kiểm chứng BFS: lối vào
  tới được đảo, bệ đá, sườn đông, mọi tài nguyên; ~78% ô đi bộ tới được.
- Preview toàn cảnh + dải prop: `docs/Environment_dam_nguyet_quang_stage4.jpg`
  (chấm ngọc = spawn, lam = NPC, vàng = tài nguyên, đỏ = quái).
- Manifest: `assets/environment_v025/MANIFEST.json` mục `stage4`.

## Kiểm chứng

- `tests/test_stage4_environment.py`: kết nối hai chiều, cầu đá/đảo/sườn tới
  được, mật độ nội dung, prop/chunk/manifest/preview.
- `tests/stage4_environment_runtime.gd`: mở Ngoại Trại → Đầm Nguyệt Quang bằng
  Godot headless, va chạm nước, pathfinding qua cầu, minimap, NPC/quái/pickup.
- Các test cũ chốt cứng "4 map" đã cập nhật tối thiểu thành 5 map.
- Chưa playtest hình ảnh F5: cần kiểm tra cảm giác đi qua cầu, y-sort đình/
  đèn đá và độ sáng tint đầm trên máy người chơi.
