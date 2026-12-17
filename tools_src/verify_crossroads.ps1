# Run from any directory. Each scene owns its player and its save sandbox.
[CmdletBinding()]
param(
    [string]$Godot = "tools/dl_godot/Godot_v4.7.2-stable_win64_console.exe",
    [string]$Tag = "crossroads",
    [ValidateSet("vulkan","d3d12")][string]$Driver = "vulkan",
    [string[]]$Extra = @(),
    [switch]$Quick,
    [switch]$Compare,
    [switch]$Endurance,
    [switch]$Deep,
    [switch]$Feel,
    [switch]$DiagnoseLate,
    [switch]$WarmShaders
)
$ErrorActionPreference = "Stop"
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if ($Tag -notmatch '^[a-zA-Z0-9_-]+$') { throw "Choose a simple log prefix." }
    $output = New-Item -ItemType Directory -Force -Path ".smoke_logs/$Tag"
    $failed = @()
    if ($WarmShaders) {
        # Limit a cold compile on affected Windows machines. This adjustment
        # lasts only for this process and children launched by this script.
        $shellProcess = [System.Diagnostics.Process]::GetCurrentProcess()
        $previousAffinity = $shellProcess.ProcessorAffinity
        $shellProcess.ProcessorAffinity = [intptr]3
    }
    $suite = @("smoke_field_rounds") + $Extra
    if ($Deep) {
        $suite += @("smoke_u36_deep","smoke_mine_solids","smoke_rail_exits",
                    "smoke_rail_cart","smoke_haul_lift","smoke_rail_line",
                    "smoke_rail_line_no_rail","smoke_rail_line_no_rides")
    }
    if ($Feel) {
        $suite += @("smoke_feel","smoke_brass","smoke_move_feel","smoke_score_pressure","smoke_hud_playtest")
    }
    $suite += "crossroads_flythrough"
    if ($Endurance) { $suite += "bench_late_rounds" }
    if ($DiagnoseLate) { $suite += "bench_late_rounds_abba" }
    foreach ($scene in $suite) {
        if ($scene -notmatch '^[a-zA-Z0-9_]+$') { throw "Invalid scene name." }
        $tour = $scene -eq "crossroads_flythrough"
        $render = $tour -or $scene -in @("bench_late_rounds","bench_late_rounds_abba")
        $graphics = if ($render) { "--rendering-driver $Driver --resolution 1280x720 --position -4000,-4000 --disable-vsync" } else { "--headless" }
        $log = Join-Path $output.FullName $scene
        $source = $scene
        $options = ""
        if ($scene -match '^smoke_rail_line_no_(rail|rides)$') {
            $source = "smoke_rail_line"
            $options = " -- --no-$($Matches[1])"
        }
        if ($scene -eq "bench_late_rounds_abba") {
            $source = "bench_late_rounds"
            $options = " -- --late-abba"
        }
        $arguments = "$graphics --audio-driver Dummy --fixed-fps 60 --quit-after 60000 --path . res://gravelight/tools_src/$source.tscn$options"
        if ($tour) {
            $arguments += " -- --audit"
            if ($Quick -or $WarmShaders) { $arguments += " --quick" }
            if ($Compare) { $arguments += " --compare" }
        }
        $proc = Start-Process -FilePath $Godot -WindowStyle Hidden -PassThru -Wait -ArgumentList $arguments -RedirectStandardOutput "$log.out" -RedirectStandardError "$log.err"
        $marker = if ($tour) { '^\[tour\] RESULT PASS' } else { 'RESULT.*PASS' }
        $result = Select-String -Path "$log.out" -Pattern $marker
        $errors = Select-String -Path "$log.err","$log.out" -Pattern 'SCRIPT ERROR|Parse Error|RESULT.*FAIL'
        if ($proc.ExitCode -ne 0 -or !$result -or $errors) { $failed += $scene }
        else {
            if ($tour) {
                Copy-Item -LiteralPath ".smoke_logs/tour" -Destination $output.FullName -Recurse -Force
                Copy-Item -LiteralPath ".smoke_logs/world_routes.json" -Destination $output.FullName
                $audit = Get-Content -LiteralPath ".smoke_logs/world_routes.json" -Raw | ConvertFrom-Json
                if ($audit.result -ne "PASS" -or $audit.polygons.occupied -or $audit.counts.routes -ne $audit.counts.connected) {
                    $failed += "world_routes"
                }
            }
        }
        Write-Output "$scene $($proc.ExitCode) $($result.Line)"
    }
    if ($failed.Count) { throw "Failed or incomplete runs in $output ($failed)" }
} finally {
    if ($WarmShaders -and $previousAffinity) { $shellProcess.ProcessorAffinity = $previousAffinity }
    Pop-Location
}
