"""Executable CLI for the CCN Agent Harness (5 Pillars, 2 Control Layers, 8-Step Loop)."""
from __future__ import annotations

import argparse
import datetime as dt
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "harness" / "harness_spec.json"
STATE_DIR = ROOT / "harness" / "state"
CURRENT_RUN_PATH = STATE_DIR / "current_run.json"
HISTORY_LOG_PATH = STATE_DIR / "history.jsonl"


def load_spec(spec_path: Path = SPEC_PATH) -> dict[str, Any]:
    return json.loads(spec_path.read_text(encoding="utf-8"))


def _now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat()


def _ensure_state_dir() -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)


def load_run_state(path: Path = CURRENT_RUN_PATH) -> dict[str, Any]:
    if not path.is_file():
        return {
            "run_id": "",
            "intent": "",
            "plan": [],
            "stage": "intent",
            "retry_count": 0,
            "feedforward_passed": False,
            "feedback_passed": False,
            "observations": [],
            "updated_at": _now_iso(),
        }
    return json.loads(path.read_text(encoding="utf-8"))


def save_run_state(state: dict[str, Any], path: Path = CURRENT_RUN_PATH, history_path: Path = HISTORY_LOG_PATH) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    state["updated_at"] = _now_iso()
    path.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    with history_path.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps({"ts": state["updated_at"], "stage": state["stage"], "retry_count": state["retry_count"], "feedforward_passed": state["feedforward_passed"], "feedback_passed": state["feedback_passed"]}, ensure_ascii=False) + "\n")


def _changed_files(root: Path = ROOT) -> list[str]:
    proc = subprocess.run(
        ["git", "status", "--porcelain"],
        cwd=str(root),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        return []
    files: list[str] = []
    for line in proc.stdout.splitlines():
        if len(line) >= 4:
            entry = line[3:].strip().strip('"')
            if " -> " in entry:
                entry = entry.split(" -> ", 1)[1].strip()
            files.append(entry.replace("\\", "/"))
    return files


def run_feedforward(root: Path = ROOT, spec: dict[str, Any] | None = None, state_path: Path = CURRENT_RUN_PATH, history_path: Path = HISTORY_LOG_PATH) -> tuple[bool, list[str]]:
    spec = spec or load_spec(root / "harness" / "harness_spec.json")
    pillars = spec["pillars"]
    errors: list[str] = []

    for doc in pillars["context_and_knowledge"]["canonical_docs"]:
        if not (root / doc).is_file():
            errors.append(f"Missing canonical context doc: {doc}")
    for data_file in pillars["context_and_knowledge"]["data_sources"]:
        if not (root / data_file).is_file():
            errors.append(f"Missing data source: {data_file}")

    forbidden = [p.rstrip("/") for p in pillars["tool_and_permissions"]["forbidden_paths"]]
    for changed in _changed_files(root):
        for forb in forbidden:
            if changed == forb or changed.startswith(forb + "/"):
                errors.append(f"Permission violation: modified forbidden path '{changed}'")

    state = load_run_state(state_path)
    state["feedforward_passed"] = len(errors) == 0
    if state["feedforward_passed"] and state["stage"] in ("intent", "context"):
        state["stage"] = "plan"
    state["observations"].append({
        "layer": "feedforward",
        "passed": state["feedforward_passed"],
        "errors": errors,
        "ts": _now_iso(),
    })
    save_run_state(state, state_path, history_path)
    return state["feedforward_passed"], errors


def set_stage(new_stage: str, spec: dict[str, Any] | None = None, state_path: Path = CURRENT_RUN_PATH, history_path: Path = HISTORY_LOG_PATH) -> tuple[bool, str]:
    spec = spec or load_spec()
    valid_stages = spec["loop_stages"]
    if new_stage not in valid_stages:
        return False, f"Invalid stage '{new_stage}'. Allowed: {valid_stages}"
    state = load_run_state(state_path)
    if new_stage == "ship" and not (state.get("feedforward_passed") and state.get("feedback_passed")):
        return False, "Cannot enter 'ship' stage until both feedforward and feedback evals pass."
    if new_stage == "fix_retry":
        state["retry_count"] = int(state.get("retry_count", 0)) + 1
    state["stage"] = new_stage
    save_run_state(state, state_path, history_path)
    return True, f"Stage set to '{new_stage}'"


def run_feedback_validate(quick: bool = False, root: Path = ROOT, state_path: Path = CURRENT_RUN_PATH, history_path: Path = HISTORY_LOG_PATH) -> tuple[bool, list[dict[str, Any]]]:
    results: list[dict[str, Any]] = []
    if quick:
        commands = [
            ("syntax_audit", [sys.executable, "tools/audit_syntax.py"]),
            ("architecture_pytest", [sys.executable, "-m", "pytest", "tests/test_3d_architecture.py", "tests/test_harness.py"]),
        ]
    else:
        commands = [
            ("full_verify_gate", ["powershell", "-ExecutionPolicy", "Bypass", "-File", "tools/verify.ps1"]),
        ]

    all_passed = True
    for name, cmd in commands:
        proc = subprocess.run(cmd, cwd=str(root), capture_output=True, text=True, check=False)
        ok = proc.returncode == 0
        if not ok:
            all_passed = False
        results.append({
            "eval": name,
            "returncode": proc.returncode,
            "passed": ok,
            "tail": "\n".join((proc.stdout + "\n" + proc.stderr).strip().splitlines()[-12:]),
        })

    state = load_run_state(state_path)
    state["feedback_passed"] = all_passed
    if all_passed:
        state["stage"] = "validate"
    else:
        state["stage"] = "fix_retry"
        state["retry_count"] = int(state.get("retry_count", 0)) + 1
    state["observations"].append({
        "layer": "feedback",
        "passed": all_passed,
        "results": results,
        "ts": _now_iso(),
    })
    save_run_state(state, state_path, history_path)
    return all_passed, results


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="CCN Agent Harness Runner")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_start = sub.add_parser("start", help="Initialize a new 8-step harness run")
    p_start.add_argument("--intent", required=True, help="Task intent summary")
    p_start.add_argument("--plan", default="", help="Semicolon-separated plan steps")

    sub.add_parser("feedforward", help="Run Feedforward control checks (context & permissions)")

    p_stage = sub.add_parser("stage", help="Transition to a loop stage")
    p_stage.add_argument("--set", required=True, dest="stage_name")

    p_val = sub.add_parser("validate", help="Run Feedback control evals")
    p_val.add_argument("--quick", action="store_true", help="Run syntax + pytest only (skip Godot headless)")

    sub.add_parser("ship-check", help="Verify both feedforward & feedback passed before shipping")
    sub.add_parser("status", help="Print current run state")

    args = parser.parse_args(argv)
    _ensure_state_dir()

    if args.cmd == "start":
        plan_items = [s.strip() for s in args.plan.split(";") if s.strip()]
        state = {
            "run_id": dt.datetime.now(dt.timezone.utc).strftime("run-%Y%m%d-%H%M%S"),
            "intent": args.intent,
            "plan": plan_items,
            "stage": "context",
            "retry_count": 0,
            "feedforward_passed": False,
            "feedback_passed": False,
            "observations": [],
            "updated_at": _now_iso(),
        }
        save_run_state(state)
        print(json.dumps(state, indent=2, ensure_ascii=False))
        return 0

    if args.cmd == "feedforward":
        ok, errors = run_feedforward()
        print("FEEDFORWARD:", "PASS" if ok else "FAIL")
        for err in errors:
            print(" -", err)
        return 0 if ok else 1

    if args.cmd == "stage":
        ok, msg = set_stage(args.stage_name)
        print(msg)
        return 0 if ok else 1

    if args.cmd == "validate":
        ok, results = run_feedback_validate(quick=args.quick)
        for item in results:
            print(f"EVAL {item['eval']}: {'PASS' if item['passed'] else 'FAIL'} (rc={item['returncode']})")
        return 0 if ok else 1

    if args.cmd == "ship-check":
        state = load_run_state()
        ready = bool(state.get("feedforward_passed")) and bool(state.get("feedback_passed"))
        print("SHIP_READY:", ready)
        return 0 if ready else 1

    if args.cmd == "status":
        print(json.dumps(load_run_state(), indent=2, ensure_ascii=False))
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
