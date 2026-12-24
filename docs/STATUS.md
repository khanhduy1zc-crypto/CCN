# Cổ Trùng (CCN) — Trạng thái dự án

Cập nhật: 2026-12-25

Đây là nguồn sự thật duy nhất về trạng thái hiện tại. README/QA theo từng phiên bản chỉ dùng để tra cứu lịch sử.

## Mốc hiện tại

- Engine: Godot 4.7, GDScript, GL Compatibility.
- Repository: `khanhduy1zc-crypto/CCN`.
- Branch stage 4: `feat/stage4-visual-map-expansion`, dựa trên `feat/movement-aim360-scale-map` tại `7688312` (stage 3) + harness kiểm chứng.
- Stage 4 tập trung vào đồ họa, bản đồ, nhân vật/mob và VFX kỹ năng; chưa merge vào branch nền tại thời điểm viết.

## Stage 4 đã tích hợp

- **Môi trường/bản đồ:** khu vực mới **Đầm Nguyệt Quang · Rừng Trúc** (`dam_nguyet_quang`, 76×62) nối cạnh Đông Ngoại Trại hai chiều; đầm nước sâu dần, cầu đá, Nguyệt Đình, đèn đá, lau sậy, nguyệt thạch, biển chỉ, rừng trúc, lều giữ đầm, NPC A Lam, tài nguyên và quái. Mặt đất/nước mọi map có thêm lá sen, vệt trăng, bóng tán cây, chi tiết đất và đá viền cầu. Minimap đánh dấu cạnh có lối sang khu vực khác.
- **Nhân vật/mob:** polish 105 atlas đang dùng (grade màu, rim-light, viền mực 1px, giữ nguyên frame/8 hướng/đường chân), bóng tiếp đất nhiều lớp, dấu hướng ngắm 360° cho nhân vật chính, pill tên NPC mờ theo khoảng cách, thanh HP mob theo tỉ lệ máu, flash khi trúng đòn, kiếm/cánh phát sáng nhịp nhẹ.
- **VFX 9 kỹ năng Cổ (pseudo-3D/volumetric):** mỗi hiệu ứng là 1 node vẽ chồng lớp chiều sâu — bóng tiếp đất + light pool ellipse phối cảnh isometric, orbiter (mảnh ngọc/cánh hoa/lông vũ/rune/ember) quay quanh trục đứng với scale/alpha/bóng thay đổi trước–sau, cột sáng gradient có vòng năng lượng leo lên, lõi volumetric có highlight/rim-light, mảnh vỡ extrude 3 mặt và debris rơi theo trọng lực kèm bóng. Silhouette riêng: trăng khuyết đặc, lửa teardrop nhiều lớp, trụ sáng + nứt đất, lăng trụ lục giác ngọc, helix hoa sen, ribbon gió xoáy, radar ellipse mặt đất, kiếm extrude, cánh lông vũ xếp lớp. Ngân sách giữ nguyên: tối đa 12 motes/FX, trần 72 FX sống, trail bị bỏ trước khi flood. Preview render thật trong Đầm Nguyệt Quang: `docs/VFX_Stage4_Preview.png` + GIF động `docs/VFX_Stage4_Preview.gif` (renderer `tools/render_vfx_preview_stage4.gd`, composer `tools/make_vfx_preview_stage4.py`).
- **QA/preview:** test tĩnh stage 4 tự khám phá map/asset/VFX, runtime mở cả 5 khu vực qua scene thật, công cụ contact sheet và checklist playtest trong `docs/QA_STAGE4.md`. Preview: `docs/Environment_dam_nguyet_quang_stage4.jpg`, `docs/Stage4_Actors_Before_After.png`, `docs/VFX_Stage4_Preview.png`, `docs/Stage4_visual_map_preview.png`.

## Bằng chứng kiểm chứng 2026-12-25

Chạy trên Linux với Godot `4.7.stable.official.5b4e0cb0f`, Python 3.12, pytest 9.2.0, lệnh `bash tools/verify.sh`:

- GDScript syntax audit: PASS, 58 file nguồn.
- Python static & asset tests: **123 passed, 2 skipped**.
- Godot import headless: PASS.
- Godot runtime smoke: PASS cả 8 script (5 script stage 1–3 + `stage4_environment_runtime`, `stage4_actors_runtime`, `stage4_runtime` mở cả 5 khu vực).
- Node actor/object mỗi khu: Cổ Nguyệt Trại 240, Đầm Nguyệt Quang 426, Dưới Chân Núi 346, Ngoại Trại 368, Núi Thanh Mao 334.

Chưa xác nhận bằng playtest hình ảnh F5 trên máy người chơi: cảm giác qua cầu đá, y-sort Nguyệt Đình/đèn đá, độ sáng tint đầm, độ đậm viền sprite, pill tên/HP bar khi đông mob, glow VFX có che telegraph không và cân bằng quái/tài nguyên khu vực mới. Headless PASS không thay thế playtest.

## Checkout text-only (branch GitHub thiếu binary stage 4)

Branch trên GitHub có thể chỉ nhận được file text (connector snapshot UTF-8, GitHub App không có quyền `workflows`), nên 158 binary stage 4 (105 atlas polish, 42 chunk đầm, 5 prop đầm, 6 preview) có thể vắng mặt. Game vẫn chạy được trong trạng thái đó, không cần workflow:

- 5 prop đầm (Nguyệt Đình, đèn đá, lau sậy, nguyệt thạch, biển chỉ) được rasterise procedural lúc runtime bởi `world/procedural_prop_fallback.gd`, cùng kích thước/anchor/silhouette với PNG gốc; PNG có mặt vẫn được ưu tiên.
- Chunk đầm vắng mặt thì terrain vẽ theo tile v0.24.1 + chi tiết môi trường procedural trong `world/tile_chunk.gd`.
- Atlas actor vắng bản polish thì dùng atlas stage 3 sẵn có trên remote.
- Preview docs vắng mặt không ảnh hưởng gameplay; test phân biệt asset bắt buộc với binary tùy chọn.
- `tests/stage4_text_only_runtime.gd` ép đường fallback và chứng minh cả 5 khu mở được.

File `.github/workflows/stage4-generate-assets.yml` trong repo local chỉ là tùy chọn sinh lại binary đầy đủ (bản đẹp nhất), không còn là điều kiện bắt buộc để branch/PR chạy được.

## Ưu tiên tiếp theo

1. Playtest theo checklist `docs/QA_STAGE4.md`, đặc biệt luồng Ngoại Trại → Đầm Nguyệt Quang và 9 kỹ năng Cổ.
2. Ghi lỗi playtest thành task nhỏ có bước tái hiện và tiêu chí nghiệm thu; lỗi lặp lại phải thành test hồi quy.
3. Polish art prop đầm nếu lệch tông painterly khi nhìn trong game thật.
4. Chỉ merge stage 4 vào branch nền sau khi người dùng duyệt PR/playtest.

## Phân công AI

- Muse làm mặc định: triển khai, kiểm chứng, tài liệu, QA và review.
- ChatGPT Astra 6.3 High chỉ xử lý bài toán suy luận cao/phức tạp.
- Codex triển khai task có đặc tả rõ hoặc review độc lập khi cần.
