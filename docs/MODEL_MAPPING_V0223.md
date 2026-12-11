# Model mapping — Cổ Trùng v0.22.3

Dự án **đã thay sprite hiển thị trên world map**, không chỉ portrait. Nguồn ảnh là **các dáng nhân vật nhỏ nằm trên sheet concept được người dùng phê duyệt**, không phải ảnh chân dung cắt vào game. Các ô/crop được xử lý alpha, đặt chung frame 64×96, chân chạm mốc pixel 92; thứ tự hàng atlas trong game là `S, SE, E, NE, N, NW, W, SW`.

| Approved model | World skin / trạng thái | Độ hoàn chỉnh |
|---|---|---|
| 01 Phương Nguyên | `world_models/hero_{idle,walk,run,punch,kick,cast,hit,death}_8dir.png` | Có world atlas theo 8 góc với dáng chính từ sheet. Các khung trung gian/động tác chi tiết còn kỹ thuật, **chưa phải animation cuối cùng vẽ riêng từng frame** |
| 02 Dân thường nam | `world_models/villager_{idle,walk,run}_8dir.png` | Có world sprite, thiếu animation combat/hit/death thật |
| 03 Dân thường nữ | `world_models/female_{idle,walk,run}_8dir.png` | Có world sprite, thiếu animation hit/death thật |
| 04 Thợ mộc | `world_models/smith_{idle,walk,run}_8dir.png` | Có world sprite, thiếu thao tác nghề/hit/death |
| 05 Tiểu nhị | `world_models/waiter_{idle,walk,run}_8dir.png` | Có world sprite; source concept thiếu một số góc riêng hoàn chỉnh, đã dùng góc gần nhất cho góc thiếu |
| 06 Chủ tiệm Cổ | `world_models/merchant_{idle,walk,run}_8dir.png` | Có world sprite, source góc và frame chưa hoàn toàn đồng đều |
| 07 Hộ vệ | `world_models/guard_{idle,walk,run}_8dir.png` | Có world sprite, cần trau chuốt đường viền và chiến đấu |
| 08 Cổ sư | `world_models/cultivator_{idle,walk,run}_8dir.png` | Có world sprite, vai `elder` sử dụng cùng ảnh được duyệt, thiếu động tác nghề |
| 09 Dã lang | **Giữ sprite world v0.22** | Concept/portrait đã nhập, **chưa thay atlas world theo concept** |
| 10 Cuồng lang | **Giữ sprite world v0.22** | Concept/portrait đã nhập, **chưa có atlas world riêng theo concept** |
| 11 Thú vương | **Giữ sprite world v0.22** | Concept/portrait đã nhập, **chưa có atlas world riêng theo concept** |

Lợn rừng (ngoài gói 11 mẫu) tiếp tục dùng spritesheet kỹ thuật của v0.22.1. Không giả định ảnh concept lớn có thể dùng làm hoạt ảnh.

**Số lượng:** 1 mẫu người chơi + 7 mẫu NPC riêng biệt = **8/11 mẫu gốc đã trở thành nguồn world sprite**. Có 8 bộ NPC theo vai trò do `elder` dùng chung bộ mẫu Cổ sư. **3/11 quái vẫn chỉ là concept/portrait mới; sprite gameplay vẫn là sprite cũ**.

## Ánh xạ thực tế trong mã

- Player: `actors/player.gd → DirectionSprite021.setup_character()` tải `res://assets/world_models/hero_*`.
- NPC: `actors/npc.gd` tra `ModelPortraitCatalog0222.npc_id(npc_info)` và chọn skin trong `res://assets/world_models/`.
- Atlas: `actors/directional_sprite.gd` tìm world sprite trước, fallback atlas cũ nếu thiếu.
- Tool dựng lại atlas: `tools/build_world_models_v0223.py`.
- Manifest: `assets/world_models/integration_manifest.json`.

## Giới hạn artwork

Approved model sheet chứa những **dáng chính** theo hướng chứ không chứa chuỗi khung animation được vẽ tay đầy đủ. Tool tạo sprite world từ các dáng có sẵn, pha các dáng walk/run được vẽ sẵn thành chuyển tiếp kỹ thuật. Các trạng thái hit/death NPC chưa có khung chuyển động riêng. Do đó chưa đạt tiêu chuẩn animation nghệ thuật cuối cùng mặc dù **sprite trên bản đồ đã đổi**.
