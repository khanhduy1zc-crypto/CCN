# CCN Agent Harness Architecture

Harness chuẩn hóa cách AI phân tích, thực thi, tự kiểm tra và bàn giao cho dự án **Cổ Trùng (CCN)** (Godot 4.7 · 3D Open-World).

---

## 1. Năm Trụ Cột (5 Core Pillars)

| Trụ cột | Thành phần trong repo | Vai trò |
| :--- | :--- | :--- |
| **1. Context & Knowledge** | `AGENTS.md`, `harness/harness_spec.json`, `data/gu_database.json`, `data/items.json`, `modules/story_quests.gd` | Cung cấp kiến thức chuẩn về kiến trúc 3D, quy ước GDScript (tab + LF + `extends`), cốt truyện và dữ liệu Cổ trùng. |
| **2. Tool & Permissions** | `harness_spec.json` (`writable_roots`, `forbidden_paths`) | Chặn AI sửa nhầm vùng cấm (`legacy/`, `project.godot`), kiểm soát nhánh Git và lệnh hệ thống được phép chạy. |
| **3. Orchestration** | Subagent roles (`coordinator`, `3d_model_sculptor`, `3d_world_architect`, `ui_cartographer`, `qa_verifier`) | Chia nhỏ tác vụ độc lập cho nhiều agent chạy song song, sau đó agent điều phối hợp nhất vào `modules/main_3d.gd`. |
| **4. Memory & State** | `harness/state/current_run.json`, `harness/state/history.jsonl` | Lưu trạng thái phiên làm việc hiện tại (`stage`, `intent`, `retry_count`, kết quả `feedforward` / `feedback`) để tiếp tục hoặc kiểm toán lại. |
| **5. Feedback & Evals** | `tools/verify.ps1`, `tools/audit_syntax.py`, `tests/test_3d_architecture.py`, `tests/test_harness.py`, `tests/*.gd` | Cổng kiểm chứng 3 tầng: Syntax Audit → Pytest Architecture → Godot Headless Runtime Smoke. |

---

## 2. Hai Lớp Điều Khiển (2 Control Layers)

1. **Feedforward Control (Điều khiển đón đầu — trước khi sửa code):**
   - Đọc `AGENTS.md` và mã nguồn liên quan trước khi viết.
   - Xác định rõ `Intent` và lập `Plan` theo từng bước.
   - Kiểm tra quyền ghi (`forbidden_paths`: không chạm `legacy/`, `project.godot`).
2. **Feedback Control (Điều khiển phản hồi — sau khi sửa code):**
   - Quan sát kết quả thực thi (`Observe`) và `git diff`.
   - Chạy `Validate` qua `tools/verify.ps1`.
   - Nếu có lỗi → quay về `Fix/retry` và đếm số lần thử lại; chỉ mở khóa `Ship` khi mọi evals đều **PASS**.

---

## 3. Vòng Lặp Làm Việc 8 Bước (8-Step Execution Loop)

```text
Intent ──▶ Context ──▶ Plan ──▶ Tool call ──▶ Observe ──▶ Validate ──▶ Ship
                                                 ▲            │
                                                 └─ Fix/retry ┘ (khi FAIL)
```

1. **Intent:** Chốt mục tiêu người dùng yêu cầu và tiêu chí hoàn thành.
2. **Context:** Nạp rule (`AGENTS.md`), file liên quan, trạng thái Git.
3. **Plan:** Chia bước công việc rõ ràng, phân vai subagent nếu cần.
4. **Tool call:** Thực thi sửa code, tạo model/map/UI, chạy lệnh.
5. **Observe:** Đọc output thực tế, log lỗi, và `git diff`.
6. **Validate:** Chạy `python harness/harness_runner.py validate` hoặc `tools/verify.ps1`.
7. **Fix/retry:** Nếu bất kỳ kiểm tra nào fail, sửa đúng nguyên nhân gốc và quay lại `Tool call` → `Observe` → `Validate`.
8. **Ship:** Chỉ khi `feedforward == PASS` và `feedback == PASS` mới commit, merge, push GitHub và báo cáo kết quả đã xác thực.

---

## 4. Cách Chạy Nhanh

```powershell
# Khởi tạo một phiên chạy mới
python harness/harness_runner.py start --intent "Mo ta nhiem vu" --plan "Buoc 1; Buoc 2"

# Chạy kiểm tra Feedforward (quyền & context)
python harness/harness_runner.py feedforward

# Chạy kiểm tra Feedback (evals 3 tầng)
python harness/harness_runner.py validate

# Xem trạng thái vòng lặp hiện tại
python harness/harness_runner.py status

# Kiểm tra điều kiện Ship
python harness/harness_runner.py ship-check
```
