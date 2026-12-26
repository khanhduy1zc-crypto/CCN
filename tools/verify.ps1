param(
    [switch]$RequirePytest
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $RepoRoot

try {
    Write-Host "=== [1/3] GDScript Syntax Audit ===" -ForegroundColor Cyan
    python tools/audit_syntax.py
    if ($LASTEXITCODE -ne 0) {
        throw "GDScript syntax audit failed with exit code $LASTEXITCODE"
    }

    Write-Host "`n=== [2/3] Python 3D Architecture & Data Tests ===" -ForegroundColor Cyan
    python -c "import importlib.util, sys; sys.exit(0 if importlib.util.find_spec('pytest') else 1)"
    if ($LASTEXITCODE -eq 0) {
        python -m pytest tests/test_3d_architecture.py tests/test_harness.py
        if ($LASTEXITCODE -ne 0) {
            throw "pytest failed with exit code $LASTEXITCODE"
        }
    } elseif ($RequirePytest) {
        throw "pytest is not installed. Run: pip install pytest pillow"
    } else {
        Write-Host "[SKIP] pytest not installed (run 'pip install pytest pillow' to enable Python tests)." -ForegroundColor Yellow
    }

    Write-Host "`n=== [3/3] Godot 4.7.2 Headless 3D Runtime Smoke ===" -ForegroundColor Cyan
    $GodotBin = $env:GODOT_BIN
    if (-not $GodotBin) {
        $cmd = Get-Command godot -ErrorAction SilentlyContinue
        if ($cmd) { $GodotBin = $cmd.Source }
    }
    if (-not $GodotBin) {
        $candidate = Get-ChildItem "$env:USERPROFILE\Desktop\Godot*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($candidate) { $GodotBin = $candidate.FullName }
    }

    if (-not $GodotBin -or -not (Test-Path $GodotBin)) {
        throw "Godot binary not found. Set GODOT_BIN env var or place Godot*.exe on Desktop."
    }

    Write-Host "Using Godot: $GodotBin"
    $SmokeScripts = @(
        "res://tests/world3d_rebuild_runtime.gd",
        "res://tests/story_boss_progression_runtime.gd",
        "res://tests/chapter6_map_models_runtime.gd",
        "res://tests/aerial_combat_animation_runtime.gd",
        "res://tests/directional_motion_runtime.gd",
        "res://tests/combat_contact_runtime.gd",
        "res://tests/boar_hunt_runtime.gd",
        "res://tests/advanced_gu_runtime.gd",
        "res://tests/environment_collision_runtime.gd",
        "res://tests/flight_slope_runtime.gd",
        "res://tests/gameplay_regressions_runtime.gd",
        "res://tests/hud_interaction_runtime.gd",
        "res://tests/save_roundtrip_runtime.gd",
        "res://tests/pickup_prompt_runtime.gd",
        "res://tests/runtime_smoke.gd",
        "res://tests/gu_skills_vfx_runtime.gd",
        "res://tests/qa_playtest_runtime.gd",
        "res://tests/village_life_runtime.gd",
        "res://tests/thanh_mao_expansion_runtime.gd",
        "res://tests/loop2_qa_regressions_runtime.gd",
        "res://tests/loop2_vfx_caps_runtime.gd"
    )
    foreach ($script in $SmokeScripts) {
        $localPath = $script -replace "^res://", ""
        if (-not (Test-Path $localPath)) {
            throw "Missing required test: $localPath"
        }
        # Animation checks sample poses by frame count. Keep time independent of host load.
        Write-Host "Running $script ..."
        $proc = Start-Process -FilePath $GodotBin -ArgumentList @("--headless", "--fixed-fps", "60", "--path", ".", "--script", $script) -Wait -PassThru -NoNewWindow
        if ($proc.ExitCode -ne 0) {
            throw "Godot smoke test $script failed with exit code $($proc.ExitCode)"
        }
        Write-Host "PASS: $script" -ForegroundColor Green
    }

    Write-Host "`n=== ALL VERIFICATION CHECKS PASSED ===" -ForegroundColor Green
}
finally {
    Pop-Location
}
