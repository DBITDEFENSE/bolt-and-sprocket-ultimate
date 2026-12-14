# Claude Zombies at the Crossroads Inn

[Watch the cut](../launcher/media/crossroads_gameplay_720p.mp4) or open the Crossroads gameplay item in the updated launcher feed. The video lives in Git LFS. The final cut has 590 frames at 24 fps, 1280 by 720, with 48 kHz stereo audio.

## How the shots work

The camera travels through the aircraft bay, cellar vaults, lager store, dynamo room and freight hangar. Four encounters switch to the player's camera in the wine cellar, freight bay, yard and lager store. The capture scene hides the HUD, pauses the round director, opens the relevant rooms and keeps the player alive. It stages groups of 6, 9, 12 and 1 using the game's zombie pool. It drives player input for the two fights and cues a right rake for the last close-up. The editor mixes the score and game effects after capture.

## Rebuild

Use an imported Godot 4.7.2 project with the LFS files present. From the repository root on Linux or WSL with Xvfb, set GODOT to the engine executable path. The capture needs a rendering display. A headless run checks scene logic and skips saving images.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
export LIBGL_ALWAYS_SOFTWARE=1
export GODOT="$PWD/tools/dl_godot/Godot_v4.7.2-stable_linux.x86_64"
mkdir -p .smoke_logs/reel
xvfb-run -a -s "-screen 0 1440x900x24" "$GODOT" \
  --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3 \
  --resolution 1280x720 --path . --fixed-fps 24 res://gravelight/tools_src/shots_gravelight.tscn \
  -- --out="$PWD/.smoke_logs/reel" --scale=1.0
```

For a pickup, append `--only=lager,ambush` to replace just the vault and ambush frames. For a full recording, check for `[reel] done` and 529 JPEG frames across nine shots. The following commands need Python 3 with NumPy and SciPy, plus FFmpeg with libx264, AAC and drawtext. The edit points, title animation and audio cues are in the Python script. Review the footage after each capture because the zombie appearances and attack choices can change.

```sh
video=launcher/media/crossroads_gameplay_720p.mp4
python3 tools/trailer/gravelight_reel.py .smoke_logs/reel "$video"
ffmpeg -v error -xerror -i "$video" -f null -
ffmpeg -y -ss 14.58 -i "$video" -frames:v 1 -q:v 2 launcher/assets/news/crossroads_gameplay.jpg
node launcher/tests/check.js
```
