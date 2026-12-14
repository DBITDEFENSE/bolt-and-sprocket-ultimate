@echo off
setlocal
cd /d "%~dp0"
set "ENGINE=tools\dl_godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%ENGINE%" (
    echo Open tools/winder_gallery.tscn in Godot 4.7.2 and press F6.
    pause
    exit /b 1
)
start "" "%ENGINE%" --path . --audio-driver Dummy --windowed --resolution 1280x720 res://tools/winder_gallery.tscn -- --actor=dutch %*
