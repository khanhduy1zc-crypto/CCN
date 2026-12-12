"""Tests for the CCN Agent Harness (5 pillars, 2 control layers, 8-step loop)."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "harness"))

import harness_runner  # noqa: E402


def test_harness_spec_has_5_pillars_2_layers_8_steps():
    spec = harness_runner.load_spec(ROOT / "harness" / "harness_spec.json")
    pillars = spec["pillars"]
    assert set(pillars.keys()) == {
        "context_and_knowledge",
        "tool_and_permissions",
        "orchestration",
        "memory_and_state",
        "feedback_and_evals",
    }
    assert set(spec["control_layers"].keys()) == {"feedforward", "feedback"}
    assert spec["loop_stages"] == [
        "intent",
        "context",
        "plan",
        "tool_call",
        "observe",
        "validate",
        "fix_retry",
        "ship",
    ]


def test_feedforward_passes_on_clean_repo(tmp_path):
    state_path = tmp_path / "current_run.json"
    history_path = tmp_path / "history.jsonl"
    ok, errors = harness_runner.run_feedforward(
        root=ROOT,
        state_path=state_path,
        history_path=history_path,
    )
    assert ok is True, f"Unexpected feedforward errors: {errors}"
    state = harness_runner.load_run_state(state_path)
    assert state["feedforward_passed"] is True
    assert state["stage"] == "plan"


def test_ship_blocked_until_both_layers_pass(tmp_path):
    state_path = tmp_path / "current_run.json"
    history_path = tmp_path / "history.jsonl"
    spec = harness_runner.load_spec(ROOT / "harness" / "harness_spec.json")

    ok, msg = harness_runner.set_stage("ship", spec=spec, state_path=state_path, history_path=history_path)
    assert ok is False
    assert "Cannot enter 'ship'" in msg

    ok_retry, _ = harness_runner.set_stage("fix_retry", spec=spec, state_path=state_path, history_path=history_path)
    assert ok_retry is True
    state = harness_runner.load_run_state(state_path)
    assert state["retry_count"] == 1

    state["feedforward_passed"] = True
    state["feedback_passed"] = True
    harness_runner.save_run_state(state, path=state_path, history_path=history_path)
    ok_ship, _ = harness_runner.set_stage("ship", spec=spec, state_path=state_path, history_path=history_path)
    assert ok_ship is True
