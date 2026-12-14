#!/usr/bin/env sh
# T-422 (UPDATE 36 §12): the Deep's pictures and the walk-through clip, rendered off-screen and silent on this PC
# (the owner allowed rendered runs for UPDATE 36). Pictures go to docs/u36/shots; the clip to docs/u36/shots/clip
# as JPEG frames, then launcher/media/u36_deep_walkthrough_720p.mp4 (ffmpeg; the launcher's news video, in LFS), and
# the frames are deleted.
#   tools/u36_shots.sh [rooms,walls,grab,snatch | clip] [renderer: vulkan (default) | opengl3]
cd "$(dirname "$0")/.."
. tools/env.sh
ONLY="${1:-rooms,walls,grab,snatch}"
DRV="${2:-vulkan}"
OUT="$(cd docs/u36 && pwd -W 2>/dev/null || pwd)/shots"
mkdir -p "$OUT" .smoke_logs/u36
EXTRA=""
[ "$DRV" = "opengl3" ] && EXTRA="--rendering-driver opengl3"
"$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --fixed-fps 30 $EXTRA \
	--path . res://gravelight/tools_src/shots_u36.tscn -- --out="$OUT" --only="$ONLY" > ".smoke_logs/u36/shots_$ONLY.log" 2>&1
echo "exit $?"
grep -E "^\[shots_u36\]|SCRIPT ERROR" ".smoke_logs/u36/shots_$ONLY.log" | tail -60
if [ "$ONLY" = "clip" ] && command -v ffmpeg >/dev/null 2>&1 && [ -d "$OUT/clip" ]; then
	V=launcher/media/u36_deep_walkthrough_720p.mp4
	ffmpeg -y -loglevel error -framerate 30 -i "$OUT/clip/%05d.jpg" -c:v libx264 -preset slow -crf 24 -pix_fmt yuv420p \
		-movflags +faststart -an "$V" && echo "clip: $V" && rm -rf "$OUT/clip"
fi
