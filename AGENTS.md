# Cổ Trùng (CCN) — Project Rules for AI Agents

## Project Overview
- **Engine:** Godot 4.7 (`GL Compatibility`), main scene `res://scenes/Main.tscn` (see `project.godot`).
- **Language:** GDScript + Python tooling (`tools/`, `tests/`).

## Directory Map
- `actors3d/`, `world3d/`, `modules/`, `scenes/`, `ui/`, `data/`: Active 3D open-world game code, scenes, UI, and data (`modules/main_3d.gd` is the main controller for `scenes/Main.tscn`).
- `actors/`, `world/`: Legacy 2D actor/world scripts retained for compatibility/reference.
- `assets/`: Sprites, portraits, icons, and media assets.
- `tests/`: GDScript headless smoke tests (`world3d_rebuild_runtime.gd`, `story_boss_progression_runtime.gd`) and Python static/architecture tests (`test_3d_architecture.py`).
- `tools/`: Syntax audit (`audit_syntax.py`), asset/preview generators, and verification gate (`verify.ps1`).
- `docs/`: QA reports (`QA_*.md`), manifests (`*.json`), and reference previews.
- `legacy/`: Reference-only archive. **Do NOT modify** files in `legacy/` unless explicitly instructed.

## Coding & Workflow Rules
1. **GDScript Formatting:** Use **tabs** for indentation and LF (`\n`) line endings (enforced by `tools/audit_syntax.py`). Every `.gd` file must start with `extends ...` on line 1.
2. **Engine Config:** Do NOT edit `project.godot` unless the task explicitly requires project settings changes.
3. **Git Safety:** Keep changes scoped to the requested task. For multi-file features or refactors, work on a feature branch (e.g., `feat/<name>` or `fix/<name>`) and review `git diff` before finishing.
4. **Art & Sprite Changes:** When modifying or generating sprites/animations, use the scripts in `tools/`, update the relevant manifest in `docs/` if applicable, and generate/inspect preview images before finishing.

## Mandatory Verification Gate
Before reporting any task as complete, run:
```powershell
powershell -ExecutionPolicy Bypass -File tools/verify.ps1
```
If any check fails, read the failure output, fix the issue, and re-run until the gate passes.

## Agent Harness (`harness/`)
- **Spec & Docs:** [harness/README.md](harness/README.md) & [harness/harness_spec.json](harness/harness_spec.json)
- **5 Pillars:** `Context & Knowledge`, `Tool & Permissions`, `Orchestration`, `Memory & State`, `Feedback & Evals`.
- **2 Control Layers:** `Feedforward` (pre-edit context & permission checks via `python harness/harness_runner.py feedforward`) and `Feedback` (post-edit evals via `tools/verify.ps1`).
- **8-Step Loop:** `Intent -> Context -> Plan -> Tool call -> Observe -> Validate -> Fix/retry -> Ship`.

