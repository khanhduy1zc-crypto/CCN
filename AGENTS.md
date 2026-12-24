# Cổ Trùng (CCN) — Project Rules for AI Agents

## Project Overview
- **Engine:** Godot 4.7 (`GL Compatibility`), main scene `res://scenes/Main.tscn` (see `project.godot`).
- **Language:** GDScript + Python tooling (`tools/`, `tests/`).

## Directory Map
- `actors/`, `modules/`, `scenes/`, `ui/`, `world/`, `data/`: Active game code, scenes, UI, and data.
- `assets/`: Sprites, animations, textures, and media assets.
- `tests/`: GDScript headless smoke tests (`*_runtime.gd`, `runtime_smoke.gd`) and Python asset/static tests (`test_*.py`).
- `tools/`: Syntax audit (`audit_syntax.py`), asset/preview generators, and verification gate (`verify.ps1`).
- `docs/`: QA reports (`QA_*.md`), manifests (`*.json`), and reference previews.
- `legacy/`: Reference-only archive. **Do NOT modify** files in `legacy/` unless explicitly instructed.

## Coding & Workflow Rules
1. **GDScript Formatting:** Use **tabs** for indentation and LF (`\n`) line endings (enforced by `tools/audit_syntax.py`). Every `.gd` file must start with `extends ...` on line 1.
2. **Engine Config:** Do NOT edit `project.godot` unless the task explicitly requires project settings changes.
3. **Git Safety:** Keep changes scoped to the requested task. For multi-file features or refactors, work on a feature branch (e.g., `feat/<name>` or `fix/<name>`) and review `git diff` before finishing.
4. **Art & Sprite Changes:** When modifying or generating sprites/animations, use the scripts in `tools/`, update the relevant manifest in `docs/` if applicable, and generate/inspect preview images before finishing.

## Mandatory Verification Gate
Before reporting any task as complete, run the gate for your platform:

Windows:
```powershell
powershell -ExecutionPolicy Bypass -File tools/verify.ps1
```

Linux/macOS (set `GODOT_BIN` to the Godot 4.7 executable):
```bash
GODOT_BIN=/path/to/godot bash tools/verify.sh
```

If any check fails, read the failure output, fix the issue, and re-run until the gate passes. Read `docs/STATUS.md` first for the current project state; versioned README/QA files are historical records.
