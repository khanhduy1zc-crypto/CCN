#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

PYTHON_BIN="${PYTHON_BIN:-python3}"

echo "=== [1/3] GDScript Syntax Audit ==="
"$PYTHON_BIN" tools/audit_syntax.py

echo
echo "=== [2/3] Python Static & Asset Tests ==="
if "$PYTHON_BIN" -c "import importlib.util, sys; sys.exit(0 if importlib.util.find_spec('pytest') else 1)"; then
    "$PYTHON_BIN" -m pytest tests/
elif [ "${REQUIRE_PYTEST:-0}" = "1" ]; then
    echo "pytest is not installed. Run: $PYTHON_BIN -m pip install pytest pillow" >&2
    exit 1
else
    echo "[SKIP] pytest not installed (run '$PYTHON_BIN -m pip install pytest pillow' to enable Python asset tests)."
fi

echo
echo "=== [3/3] Godot Headless Runtime Smoke ==="
GODOT_BIN="${GODOT_BIN:-}"
if [ -z "$GODOT_BIN" ] && command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
fi

if [ -z "$GODOT_BIN" ] || [ ! -x "$GODOT_BIN" ]; then
    echo "Godot binary not found. Set GODOT_BIN to the Godot 4.7 executable." >&2
    exit 1
fi

echo "Using Godot: $GODOT_BIN"
for script in \
    tests/v025_rc2_runtime.gd \
    tests/runtime_smoke.gd \
    tests/movement_aim_scale_runtime.gd \
    tests/gu_skills_vfx_runtime.gd \
    tests/story_boss_progression_runtime.gd \
    tests/stage4_environment_runtime.gd \
    tests/stage4_actors_runtime.gd \
    tests/actors_v2_direction_runtime.gd \
    tests/stage4_runtime.gd \
    tests/stage4_text_only_runtime.gd \
    tests/direction_facing_runtime.gd
do
    if [ -f "$script" ]; then
        echo "Running res://$script ..."
        "$GODOT_BIN" --headless --path . --script "res://$script"
        echo "PASS: res://$script"
    fi
done

echo
echo "=== ALL VERIFICATION CHECKS PASSED ==="
