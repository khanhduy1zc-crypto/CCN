# QA Stage 4 — Visual / Map Expansion

Cập nhật: 2026-12-25 · Base kiểm chứng: `41a0f23` (stage 3 `7688312` + harness)
· Engine: Godot 4.7, GL Compatibility

Tài liệu này là checklist nghiệm thu cho đợt mở rộng hình ảnh/bản đồ stage 4
(môi trường/bản đồ, actors, VFX do các agent khác phụ trách). Harness QA stage 4
gồm:

| Hạng mục | Đường dẫn |
|---|---|
| Test tĩnh/hồi quy (pytest) | `tests/test_stage4_visual_map.py` (13 test) |
| Test runtime headless (Godot) | `tests/stage4_runtime.gd` |
| Công cụ preview/contact sheet | `tools/preview_stage4.py` |
| Ảnh preview đã render + tự kiểm tra bằng mắt | `docs/Stage4_visual_map_preview.png` (1840×3394) |

Nguyên tắc: test **tự khám phá** map/object/VFX từ `data/maps/*.json` và code
hiện tại, không ghim danh sách file stage 3. Khu vực/asset/skill mới vẫn phải
qua được cùng các hợp đồng mà runtime đang dựa vào (mục 2). Nội dung game là
sáng tác gốc, chỉ lấy cảm hứng khái niệm tu tiên/Cổ trùng.

---

## 1. Cách chạy verify

### 1.1. Chỉ harness stage 4

```bash
# Python (cần pytest + Pillow)
python3 -m pytest tests/test_stage4_visual_map.py -q

# Godot headless — worktree/clone mới PHẢI import một lần trước,
# nếu không global class (SaveData021, AreaView021, ...) chưa có trong
# .godot/global_script_class_cache và mọi runtime script sẽ parse-error.
godot --headless --path . --import
godot --headless --path . --script res://tests/stage4_runtime.gd

# Audit cú pháp GDScript (tab/LF/extends dòng 1)
python3 tools/audit_syntax.py

# Render lại contact sheet sau khi sửa map/asset
python3 tools/preview_stage4.py            # exit 2 nếu asset tham chiếu bị thiếu
python3 tools/preview_stage4.py --allow-missing   # vẫn xuất ảnh, ô thiếu tô hồng
```

Trên máy QA Linux của đợt này, lệnh tương đương là
`/tmp/ccn-venv/bin/python -m pytest ...` và
`/tmp/godot47/Godot_v4.7-stable_linux.x86_64 --headless --path . --script res://tests/stage4_runtime.gd`.

### 1.2. Cổng verify đầy đủ của dự án

```bash
# Linux/macOS
PYTHON_BIN=/path/to/python GODOT_BIN=/path/to/godot bash tools/verify.sh
# Windows
powershell -ExecutionPolicy Bypass -File tools/verify.ps1
```

Lưu ý tích hợp: `tools/verify.sh`/`verify.ps1` hiện chạy 5 runtime script
stage 1–3 và toàn bộ pytest (đã bao gồm `test_stage4_visual_map.py`), nhưng
**chưa** chạy `tests/stage4_runtime.gd`. Người tích hợp stage 4 nên thêm
script này vào danh sách runtime của verify gate; cho tới lúc đó phải chạy
riêng như mục 1.1.

### 1.3. Kết quả trên base `41a0f23` (2026-12-25)

- `pytest tests/test_stage4_visual_map.py`: **13 passed**.
- `stage4_runtime.gd` headless: **PASS** 4 khu vực; số node actor/object mỗi
  khu: `co_nguyet_trai` 240, `duoi_chan_nui` 346, `ngoai_trai` 368,
  `nui_thanh_mao` 334 (ngân sách test: ≤1200/khu).
- `tools/audit_syntax.py`: PASS, 54 file GDScript.
- `tools/preview_stage4.py`: xuất `docs/Stage4_visual_map_preview.png`,
  không thiếu asset; đã mở xem và sửa layout (panel map 4 cột, nhãn exit).
- Cổng đầy đủ `tools/verify.sh` (Python venv + Godot 4.7 headless):
  **106 passed, 2 skipped** pytest và PASS cả 5 runtime script stage 1–3.

---

## 2. Bất biến tự động đã khóa (hồi quy stage 4)

### 2.1. Map / khu vực (`test_stage4_visual_map.py` + `stage4_runtime.gd`)

- [x] Mọi `data/maps/<id>.json`: `id` khớp tên file, có `name`/`biome`,
  `width`/`height`/`tileSize` hợp lệ, số hàng tile = `height`, mỗi hàng dài
  đúng `width`, mọi ký tự tile có trong `legend`.
- [x] Terrain kind của tile đang dùng có trong `TERRAIN_PREFIX`
  (`world/area_view.gd`) — thiếu sẽ âm thầm render thành cỏ; asset legend
  tồn tại; variant `assets/terrain_v0241/<kind>_00..11.png` đủ 12 hoặc
  không có cái nào (thiếu lẻ = map loang hai thế hệ terrain), kích thước
  variant khớp `tileSize`.
- [x] Chunk bake `assets/environment_v025/chunks/<map>/` đủ toàn bộ map
  (theo `CHUNK_SIZE`) hoặc không có — cấm bake dở dang/cũ sau khi đổi kích
  thước map. Không bake vẫn hợp lệ (fallback tile).
- [x] Spawn: có `start`; mọi spawn trong biên, đứng trên ô đi được
  (mô hình va chạm sao chép từ `is_walkable_tile`: terrain flag, footprint
  nhà, cây/vật cản), tới được từ `start` bằng BFS đường bộ.
- [x] Spawn `from_<edge>` nằm cách cạnh tương ứng 2–12 ô: đủ gần cổng nhưng
  ngoài dải kích hoạt exit (≤1 ô) để không bị bật ngược qua cổng khi hết
  cooldown chuyển cảnh; `start` không nằm trong dải exit nào.
- [x] Exit: cạnh là cardinal, `to` là map có thật, map đích có
  `from_<entry>`, và cổng **hai chiều đối xứng** (đi A→B thì B phải có cổng
  về A đúng cạnh). Đồ thị khu vực liên thông từ `co_nguyet_trai`.
- [x] Nội dung tới được: dải exit chạm được bằng đường bộ; NPC/resource có
  ô đi được trong 2 ô; nhà tiếp cận được trong `rad + 1`; quái spawn trên
  ô đi được; >40% ô map tới được từ `start`.
- [x] Object: tọa độ trong biên, `id` không trùng trong một map (kể cả
  quái), building/decoration/obstacle có `kind`, NPC có `role`+`name`,
  quái có `hp > 0` và `kind` được code actor xử lý.
- [x] Mọi map có `scenes/areas/<id>.tscn` với `initial_area_id = "<id>"`
  (thiếu là `main_controller._open_area()` không vào được khu vực).
- [x] Runtime: mở từng khu vực qua `Main.tscn` thật — `map_id` đúng, số
  chunk khớp kích thước map, player spawn đi được, số NPC actor = số spec,
  số quái = spec (+ tối đa 2 boss theo map), sprite đặt trên map đều có
  texture, texture terrain/kind lấy mẫu không null, minimap backing đúng
  kích thước map, y-sort của `ActorsAndObjects` bật, tổng node/khu ≤1200.

### 2.2. Asset được tham chiếu

- [x] Mọi đích của `ENVIRONMENT_V025` trong `world/area_view.gd` tồn tại.
- [x] Mọi `kind` nhà/cây/vật cản đặt trên map resolve được texture theo
  đúng thứ tự runtime (mapping môi trường → `assets/<kind>.png` →
  `assets/environment_v025/<kind>.png`); runtime fallback `grass_0` che
  mất asset thiếu nên test phải bắt tại đây.
- [x] Mọi tham chiếu `res://...` literal trong `actors/ world/ modules/
  ui/ scenes/` trỏ tới file có thật; icon Cổ trong `data/gu_database.json`
  tồn tại và mở được bằng Pillow.
- [x] Atlas `*_8dir.png` trong `assets/rc2` + `assets/v024`: chiều rộng là
  bội số frame, chiều cao chia đúng 8 hàng hướng (96 hoặc 128 px/hàng);
  sheet lõi hero/NPC elder/guard/wolf/boar tồn tại.
- [x] Ít nhất 9 Cổ `implemented` với `effect_key` thật và icon hợp lệ.

### 2.3. Actor / VFX tương thích + ngân sách node

- [x] Runtime: `DirectionSprite` setup hero/NPC/wolf/boar đều sinh
  animation `idle_S` + `walk_S` có frame; mọi NPC/quái đang sống trong từng
  khu vực có `idle_S`.
- [x] `world/gu_skill_fx.gd`: ≥9 kind trong `DURATIONS`, mỗi kind sống
  0.05–1.0 s; mọi kind được gameplay spawn đều có trong `DURATIONS`
  (thiếu sẽ vẽ rỗng với duration mặc định); đúng 1 `add_child` (node đơn),
  mote hạt ≤12/kind, tự `queue_free()`.
- [x] FX phụ (`attack_fx`, `footstep_dust`, `damage_feedback`) giữ hợp đồng
  node đơn (damage feedback được thêm 1 Label) và tự giải phóng.
- [x] Runtime VFX: spawn mọi kind Cổ + burst 48 `flight_trail` + 3 FX phụ;
  mỗi hiệu ứng đúng 1 node con = 0, mote ≤12, duration ≤1.0 s; sau 1.25 s
  **toàn bộ** node VFX đã tự hủy (không rò node khi spam trail/skill).
- [x] Save snapshot: `area_id` là map có thật, `area_positions` là
  Dictionary (không ghi đè save người chơi khi test).

### 2.4. Preview

- [x] `tools/preview_stage4.py` là Python hợp lệ, render từ JSON + asset
  thật: 4 panel map (tile, spawn/exit/building/NPC/enemy/resource), terrain
  đang dùng, nhà/cây/vật cản theo số lần đặt, frame atlas hero/NPC/mob,
  icon 9 Cổ. Asset thiếu hiện ô hồng + exit code 2.

---

## 3. Checklist playtest hình ảnh (F5 trên máy người chơi)

Headless PASS **không** thay thế mục này. Chạy game thật, đi hết các tuyến
dưới đây, chụp màn hình khi thấy bất thường và ghi lỗi theo mẫu mục 5.
Ưu tiên kiểm tra lại đúng chỗ stage 4 vừa sửa (môi trường/bản đồ, actors,
VFX) và các khu vực mới nếu có.

### 3.1. Khởi động & ấn tượng đầu

- [ ] F5 vào game không lỗi console, không texture hồng/trắng, không nhân
  vật tàng hình.
- [ ] Màu biome/tint từng khu vực hợp lý, hạt bụi môi trường (ambient
  motes) không che nhân vật, không nhấp nháy.
- [ ] HUD/minimap/quest tracker hiển thị đúng ngay từ khung hình đầu;
  tên khu vực đúng khi vào mỗi map.

### 3.2. Địa hình / cây / nhà (mỗi khu vực, gồm khu vực mới)

- [ ] Terrain liền mạch: không viền đen hình thoi, không ô lệch màu/variant
  lặp lộ liễu, đường mòn nối đúng cổng và công trình, bờ nước/bờ núi
  không răng cưa bất thường.
- [ ] Chunk bake (nếu có) khớp collision: chỗ nhìn như đường đi được thì
  đi được, chỗ nhìn như vách/nước thì chặn; không có đường nối chunk
  (seam) hay ô terrain của map cũ sót lại sau khi resize.
- [ ] Cây (broadleaf/cedar/pine/bamboo) đúng tỉ lệ so với nhân vật, bóng
  đổ nằm dưới gốc, sway gió nhẹ không làm cây "trôi" khỏi gốc, tán cây
  không che kín NPC/cổng/quái quan trọng.
- [ ] Nhà/công trình: mái–tường–nền không méo, biển tên + đèn lồng đúng
  vị trí, cửa/hiên hướng hợp lý, nhà không chồng lên nhau/đường/NPC.
- [ ] Vật cản thấp (low_rock/low_bush) đọc rõ là vật cản; hang/cave và
  điểm tương tác đặc biệt nổi bật vừa đủ, không bị cây che.
- [ ] Resource/pickup nhìn thấy được trên nền, icon đúng loại, nhặt xong
  biến mất và không tái xuất hiện sai sau khi rời/quay lại khu vực.

### 3.3. Nhân vật / NPC / mob

- [ ] Hero 8 hướng idle/walk/run: đúng hướng mặt, không trượt chân
  (foot-slide) rõ rệt, frame không nhảy/đảo hướng khi đổi hướng chéo,
  bóng bám chân, tỉ lệ so với cửa nhà/cây hợp lý.
- [ ] Punch/kick/cast/hit/death: pose rõ, không cắt cụt sprite, quay lại
  idle mượt; khóa cánh 360 (aim) khớp hướng chuột.
- [ ] NPC từng role (elder/guard/merchant/waiter/cultivator/student...):
  đúng skin + portrait, tên hiển thị không chồng chéo quá mức, NPC đi lại
  không xuyên nhà/cây, NPC đứng yên không rung.
- [ ] Mob wolf/boar/crazy_wolf/boss: đúng sheet + tỉ lệ (boss lớn hơn rõ),
  idle/walk/run/charge/attack/hit/death đúng hướng, HP label đọc được,
  boar ẩn/hiện (concealed) và cảnh báo charge dễ nhận biết.
- [ ] Y-sort: đi vòng quanh nhà/cây/NPC/quái — nhân vật khuất sau mái/tán
  khi ở phía bắc, hiện trước mặt tiền khi ở phía nam; không có trường hợp
  đầu nhân vật bị cắt bởi sprite lẽ ra ở sau (và ngược lại).
- [ ] Va chạm cảm quan: trượt dọc tường nhà/gốc cây mượt, không kẹt góc,
  không leo lên mái/vách núi/nước sâu; bay kiếm/cánh qua vật cản thấp
  được nhưng không qua nhà/cây cao/vách `X`/biên map.

### 3.4. Chín kỹ năng Cổ — VFX

Trang bị đủ 9 Cổ (F8 QA session nếu cần), cast từng skill ở nơi trống và
nơi đông quái/cây, kiểm tra: hiệu ứng xuất hiện đúng vị trí/hướng, không
che mất nhân vật/quái quá lâu, kết thúc sạch (không vệt/hạt sót), spam
liên tục không tụt FPS rõ rệt. Bản render 3D mượt cần nhìn thêm: orbiter
phía sau nhỏ/mờ/lạnh màu hơn phía trước, bóng của orbiter/debris bám mặt
đất, bloom/cột sáng không che telegraph và thanh HP, vệt phản chiếu dưới
lõi không rối mắt trên mặt nước, ribbon cong mượt không gãy khúc, vòng
ellipse nằm đúng phối cảnh isometric. Khi đông FX, gradient tự giảm bước
(10→7→5) — kiểm tra không khựng và không lộ băng màu cứng.

| # | Cổ | Kỳ vọng hình ảnh | Kiểm tra thêm |
|---|---|---|---|
| 1 | Nguyệt Quang (`nguyet_quang`) | muzzle trăng + đạn bay + trail + impact vỡ mảnh | Đạn trúng quái/vật cản đều có impact; aim 360 đúng hướng |
| 2 | Hỏa Tiễn (`hoa_tien`) | muzzle lửa + đạn lửa + impact bùng hạt | Không cháy lan hình ảnh sang tile kề; trúng boss vẫn rõ |
| 3 | Cường Lực (`cuong_luc`) | burst vệt vàng + aura buff quanh người | Đòn melee cường hóa có slash empowered phân biệt được |
| 4 | Ngọc Bích (`ngoc_bi`) | vòng khiên ngọc khi bật, vỡ mảnh khi tắt/hết | Bật/tắt tay + bị đánh vỡ đều có shatter; aura không che HP |
| 5 | Thảo Mộc (`thao_moc`) | hoa/lá hồi phục nở + chữ `+22 HP` | Chữ nổi đọc được, không chồng damage number |
| 6 | Ảnh Bộ (`anh_bo`) | burst tốc độ + afterimage khi chạy | Afterimage bám đúng hướng chạy, tắt buff là hết vệt |
| 7 | Trinh Sát (`trinh_sat`) | sóng pulse lan + marker quái/resource trên minimap | Marker đúng vị trí thật, hết hạn thì biến mất |
| 8 | Kiếm Độn (`kiem_don`) | launch kiếm + trail bay, hero cưỡi kiếm | Độ cao/bóng hợp lý, hạ cánh nơi an toàn, vào khu cấm bay bị kết thúc êm |
| 9 | Cốt Dực (`canh_duc`) | launch cánh + lông vũ + trail bay | Cánh hai lớp trước/sau đúng thứ tự vẽ khi đổi hướng |

- [ ] Buff aura (strength/speed/shield/absorb) phân biệt được bằng màu/
  hình, không cộng dồn thành mảng sáng che nhân vật khi bật nhiều buff.
- [ ] Damage number/heal label/footstep dust: vừa đủ, không spam node khi
  nhiều quái đánh cùng lúc; camera shake khi trúng đòn nhẹ, không gây
  chóng mặt/lệch aim.
- [ ] Hiệu năng: cast liên tục 9 skill + đông quái ở khu vực nặng nhất,
  FPS ổn định, không khựng khi VFX spawn/hủy hàng loạt.

### 3.5. Khu vực mới / chuyển khu vực

- [ ] Đi bộ qua **mọi** cổng theo cả hai chiều: tới đúng map, đúng phía
  spawn, mặt quay vào trong map, không bật ngược cổng, không spawn trong
  nhà/nước/cây, camera không giật qua biên.
- [ ] Khu vực mới (nếu stage 4 thêm): có tên hiển thị, minimap đúng hình,
  nhạc/tint/ambient hợp biome, mật độ cây/quái/resource cân bằng với khu
  kề, đường chính đọc được mà không cần minimap.
- [ ] Quái/boss/NPC/công trình của khu mới tương tác được (dialog, shop,
  inn, quest) và không phá tiến trình 5 chương/boss theo map stage 3.
- [ ] Rời khu vực rồi quay lại: quái đã hạ/resource đã nhặt giữ đúng trạng
  thái, vị trí player khôi phục hợp lý, không nhân đôi NPC/quái/pickup.

### 3.6. Va chạm / y-sort / minimap / save-load

- [ ] Va chạm: thử ép nhân vật vào mọi loại vật (nhà, cây, đá thấp, nước,
  vách núi, biên map) ở cả đi bộ, chạy, bay kiếm, bay cánh; không xuyên,
  không kẹt cứng, không rơi ra ngoài map.
- [ ] Y-sort: đứng chồng hình với nhà/cây/NPC/quái ở 4 phía; thứ tự vẽ
  luôn theo chân/vị trí nền, kể cả khi bay trên vật cản thấp.
- [ ] Minimap: hình map khớp địa hình thật, chấm player di chuyển đúng
  hướng/tỉ lệ, landmark công trình + NPC trọng điểm đúng chỗ, marker
  Trinh Sát đúng và hết hạn, chuyển khu vực thì minimap đổi ngay.
- [ ] Save/load: lưu (P) ở từng khu vực, thoát hẳn, mở lại — đúng khu vực,
  vị trí, HP, inventory/Cổ trang bị, cooldown, quest progress, quái/
  resource đã xử lý; save cũ stage 3 vẫn load được (không đổi save format
  trong stage 4 nếu chưa có kế hoạch migration).
- [ ] F8 QA mobility session không ghi đè save thật; khởi động lại trở về
  tiến trình thật.

---

## 4. Headless không thay thế được gì

- Chất lượng/cảm giác hình ảnh: tỉ lệ sprite, độ liền terrain, màu sắc,
  độ rõ VFX, y-sort theo cảm quan, foot-slide, độ mượt animation.
- Hiệu năng thật trên máy người chơi (GPU/độ phân giải/tần số quét) và
  input thật (chuột aim 360, phím, cảm ứng nếu dùng).
- Âm thanh, độ khó/cân bằng quái, nhịp cốt truyện/dialog.
- Lỗi chỉ xuất hiện khi chơi lâu: rò node theo thời gian thực, save hỏng
  sau nhiều lần chuyển map, trạng thái quest lệch sau chuỗi hành động dài.

Vì vậy tiêu chí nghiệm thu stage 4 = **verify tự động PASS + checklist mục 3
được tick trên bản chạy thật + preview contact sheet được xem lại sau thay
đổi asset/map cuối cùng**.

---

## 5. Mẫu ghi lỗi playtest

```text
Tiêu đề: [khu vực] mô tả ngắn
Mức độ: chặn chơi / hình ảnh / cảm giác / nhỏ
Bước tái hiện: 1... 2... 3...
Kỳ vọng: ...
Thực tế: ... (kèm screenshot/video + vị trí ô nếu biết)
Bản dựng/commit: ...
```

Mỗi lỗi nên thành một task/issue nhỏ có tiêu chí nghiệm thu riêng, sửa xong
chạy lại mục 1.1 + phần checklist liên quan.

---

## 6. Rủi ro / lưu ý khi tích hợp stage 4

1. **Thêm map mới** phải kèm đủ: `data/maps/<id>.json`,
   `scenes/areas/<id>.tscn` (`initial_area_id` khớp), cổng hai chiều đối
   xứng, spawn `from_<edge>` inset 2–12 ô và đi được, nội dung tới được.
   Thiếu một mục, harness stage 4 sẽ FAIL đúng chỗ đó.
2. **Đổi kích thước map** phải bake lại toàn bộ chunk của map đó hoặc xóa
   hẳn thư mục chunk; bake dở dang bị test chặn.
3. **Kind nhà/cây mới** phải có texture resolve được (mapping
   `ENVIRONMENT_V025` hoặc `assets/<kind>.png`); đừng dựa vào fallback
   `grass_0` của runtime.
4. **Terrain kind mới** phải thêm vào `TERRAIN_PREFIX` (+ màu fill) và đủ
   12 variant đúng `tileSize`, hoặc không có variant nào để dùng legend
   fallback đồng nhất.
5. **VFX kind mới** phải khai trong `DURATIONS` (≤1.0 s), node đơn, mote
   ≤12, tự hủy; spawn kind chưa khai sẽ bị test tĩnh bắt.
6. **Actor/skin mới**: atlas 8 hướng đúng lưới frame; setup sinh
   `idle_S`/`walk_S`; NPC role mới cần skin/portrait tương ứng nếu không
   sẽ rơi về villager.
7. **Ngân sách node**: hiện 240–368 node actor/object mỗi khu; trần test
   1200. Nếu stage 4 chủ đích vượt trần (rừng dày, thành phố đông), nâng
   trần kèm số đo FPS playtest, đừng nới test lặng lẽ.
8. **Verify gate**: thêm `tests/stage4_runtime.gd` vào `tools/verify.sh`
   và `tools/verify.ps1` khi tích hợp (harness QA không tự sửa gate).
9. **Preview**: chạy lại `tools/preview_stage4.py` sau thay đổi map/asset
   cuối cùng và xem ảnh trước khi commit; ảnh là contact sheet dữ liệu,
   không phải screenshot — đừng dùng để kết luận chất lượng in-game.

10. **Checkout text-only**: branch GitHub thiếu binary stage 4 vẫn phải
    chạy được. 5 prop đầm rasterise procedural
    (`world/procedural_prop_fallback.gd`), chunk thiếu thì vẽ tile fallback,
    atlas thiếu bản polish thì dùng atlas cũ. Workflow sinh asset chỉ là
    tùy chọn để có binary đầy đủ, không chặn PR. Gate gồm
    `tests/stage4_text_only_runtime.gd` ép đường fallback này.
