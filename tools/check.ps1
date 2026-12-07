<#
.SYNOPSIS
    Headless checks for ARC Driver Trainer: import, tests, and a 5-second boot of the main scene.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\check.ps1 -Godot "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"

.NOTES
    Use the *_console.exe build so output and exit codes reach the terminal.
    Instead of -Godot you can set the GODOT environment variable.
#>
param(
    [string]$Godot = $env:GODOT
)

if (-not $Godot -or -not (Test-Path $Godot)) {
    Write-Host "Godot console executable not found. Pass -Godot <path> or set `$env:GODOT." -ForegroundColor Red
    exit 2
}

$project = Split-Path -Parent $PSScriptRoot
$script:failed = $false

function Invoke-GodotStep {
    param([string]$Name, [string[]]$GodotArgs)
    Write-Host "== $Name" -ForegroundColor Cyan
    $output = & $Godot @GodotArgs 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    # Case-sensitive, so the summary line "0 failed" does not count as a failure.
    $errors = @($output | Where-Object { $_ -cmatch "SCRIPT ERROR|Parse Error|ERROR:|^\s*FAIL\b" })
    if ($code -ne 0 -or $errors.Count -gt 0) {
        Write-Host "-- $Name FAILED (exit code $code, $($errors.Count) error lines)" -ForegroundColor Red
        $script:failed = $true
    } else {
        Write-Host "-- $Name passed" -ForegroundColor Green
    }
}

Invoke-GodotStep "Import" @("--headless", "--path", $project, "--import")
Invoke-GodotStep "Tests" @("--headless", "--path", $project, "--fixed-fps", "120", "-s", "res://tests/run_tests.gd")
Invoke-GodotStep "Boot main scene (600 frames)" @("--headless", "--path", $project, "--fixed-fps", "120", "--quit-after", "600")

if ($script:failed) { exit 1 }
Write-Host "All checks passed." -ForegroundColor Green
exit 0
