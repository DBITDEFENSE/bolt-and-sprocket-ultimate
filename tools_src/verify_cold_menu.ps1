# Run from a locally imported checkout. Use a new Godot user directory each time.
param([string]$Engine = 'tools/dl_godot/Godot_v4.7.2-stable_win64_console.exe', [switch]$FullMap)
$target = if ($FullMap) { '--quit-after 900 res://gravelight/tools_src/smoke_playtime.tscn' } else { '--quit-after 160 res://gravelight/ui/main_menu.tscn' }
$expected = if ($FullMap) { '\[playtime\] RESULT PASS' } else { '\[menu_scene\] first frame' }
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tag = 'cold-menu-' + [Guid]::NewGuid().ToString('N')
$probe = Join-Path $root ".smoke_logs/$tag"
$links = @()
Push-Location $root
try {
    New-Item -ItemType Directory "$probe/.godot" -Force | Out-Null
    New-Item -ItemType File "$probe/.gdignore" | Out-Null
    foreach ($name in 'gravelight','core','ui','data','assets','audio','addons','tests','.godot/imported') {
        $links += New-Item -ItemType Junction -Path "$probe/$name" -Target (Resolve-Path $name).Path
    }
    Copy-Item -LiteralPath .godot/extension_list.cfg,.godot/global_script_class_cache.cfg,.godot/uid_cache.bin -Destination "$probe/.godot"
    Copy-Item -LiteralPath icon.svg,icon.svg.import,default_bus_layout.tres -Destination $probe
    $cfg = (Get-Content project.godot -Raw -Encoding UTF8).Replace('Godot/app_userdata/TERMS & CONDITIONS',"Godot/app_userdata/$tag")
    if (!$cfg.Contains("Godot/app_userdata/$tag")) { throw 'Could not isolate user directory' }
    [IO.File]::WriteAllText("$probe/project.godot",$cfg,[Text.UTF8Encoding]::new($false))
    $out = "$probe/boot.out"
    $p = Start-Process -FilePath $Engine -PassThru -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError "$probe/boot.err" -ArgumentList "--verbose --audio-driver Dummy --resolution 1280x720 --position -4000,-4000 --path .smoke_logs/$tag $target"
    $null = $p.Handle
    $p.WaitForExit()
    Write-Output "Exit $($p.ExitCode) | $probe"
    foreach ($marker in 'WorkerThreadPool: 2 threads','Startup PSO cache \(0\.0 MiB\)',$expected,'\[GLSettings\] exit') {
        if (!(Select-String -Path $out -Pattern $marker -Quiet)) { throw "Missing $marker" }
    }
    if ($p.ExitCode -ne 0 -or (Select-String -Path "$probe/boot.err" -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)) { throw 'Game boot failed' }
    if ($FullMap) { Write-Output 'Cold Crossroads PASS' } else { Write-Output 'Cold menu PASS' }
} finally {
    foreach ($link in $links) {
        if ((Get-Item -LiteralPath $link.FullName).LinkType -eq 'Junction') {
            [IO.Directory]::Delete($link.FullName)
        }
    }
    Pop-Location
}
