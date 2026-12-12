# Run Plan Template (CCN Harness)

- **Intent:** `<Mục tiêu cụ thể của task>`
- **Branch:** `feat/<ten-nhanh>`

## Feedforward Check
- [ ] Đã đọc `AGENTS.md` và các file liên quan
- [ ] Không chạm vùng cấm (`legacy/`, `project.godot`)
- [ ] Đã chốt danh sách file cần sửa và tiêu chí nghiệm thu

## Plan (8-Step Loop)
1. **Context:** ...
2. **Plan:** ...
3. **Tool call:** ...
4. **Observe:** ...
5. **Validate:** `powershell -ExecutionPolicy Bypass -File tools/verify.ps1`
6. **Fix/retry:** ...
7. **Ship:** Commit, merge `master`, push GitHub, báo cáo đúng sự thật.
