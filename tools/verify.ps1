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

    Write-Host "`n=== [2/3] Python Static & Asset Tests ===" -ForegroundColor Cyan
    python -c "import importlib.util, sys; sys.exit(0 if importlib.util.find_spec('pytest') else 1)"
    if ($LASTEXITCODE -eq 0) {
        python -m pytest tests/
        if ($LASTEXITCODE -ne 0) {
            throw "pytest failed with exit code $LASTEXITCODE"
        }
    } elseif ($RequirePytest) {
        throw "pytest is not installed. Run: pip install pytest pillow"
    } else {
        Write-Host "[SKIP] pytest not installed (run 'pip install pytest pillow' to enable Python asset tests)." -ForegroundColor Yellow
    }

    Write-Host "`n=== [3/3] Godot Headless Runtime Smoke ===" -ForegroundColor Cyan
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
        "res://tests/v025_rc2_runtime.gd",
        "res://tests/runtime_smoke.gd",
        "res://tests/movement_aim_scale_runtime.gd",
        "res://tests/gu_skills_vfx_runtime.gd",
        "res://tests/story_boss_progression_runtime.gd",
        "res://tests/stage4_environment_runtime.gd",
        "res://tests/stage4_actors_runtime.gd",
        "res://tests/actors_v2_direction_runtime.gd",
        "res://tests/stage4_runtime.gd",
        "res://tests/stage4_text_only_runtime.gd",
        "res://tests/direction_facing_runtime.gd"
    )
    foreach ($script in $SmokeScripts) {
        $localPath = $script -replace "^res://", ""
        if (Test-Path $localPath) {
            Write-Host "Running $script ..."
            $proc = Start-Process -FilePath $GodotBin -ArgumentList @("--headless", "--path", ".", "--script", $script) -Wait -PassThru -NoNewWindow
            if ($proc.ExitCode -ne 0) {
                throw "Godot smoke test $script failed with exit code $($proc.ExitCode)"
            }
            Write-Host "PASS: $script" -ForegroundColor Green
        }
    }

    Write-Host "`n=== ALL VERIFICATION CHECKS PASSED ===" -ForegroundColor Green
}
finally {
    Pop-Location
}
