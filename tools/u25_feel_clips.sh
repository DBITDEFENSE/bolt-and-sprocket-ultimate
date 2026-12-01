#!/usr/bin/env sh
# UPDATE 25 (T-350): the feel clips, rendered off-screen and silent (rendered runs are approved for this update).
#   tools/u25_feel_clips.sh before          the BEFORE set: Thompson at 30 / 60 / 144 fps, four other weapons at 60 fps
#   tools/u25_feel_clips.sh after           the same set after the change (same commands, tag AFTER)
#   tools/u25_feel_clips.sh before thompson:60 m1911:60     only these weapon:fps pairs
# Output: morning/screenshots/u25/<label>/feel/<label>_<weapon>_<fps>fps.mp4 (1280x720), _sheet<N>.png (a frame every
# 0.5 s, 6x6 per sheet, the 2 s start-up skipped), .json (the clip_feel numbers) and .log. The AVI is deleted.
# U25_FEEL=<preset> (T-353): record under that feel preset (passed to clip_feel as --feel=; default: the shipped one).
# One Godot at a time (the caller's rule); needs ffmpeg on PATH. Segments and numbers: gravelight/tools_src/clip_feel.gd.
cd "$(dirname "$0")/.."
. tools/env.sh
label="${1:-before}"
shift
tag="$(echo "$label" | tr a-z A-Z)"
out="morning/screenshots/u25/$label/feel"
mkdir -p "$out"
if pwd -W >/dev/null 2>&1; then root="$(pwd -W)"; else root="$(pwd)"; fi
pairs="$*"
[ -z "$pairs" ] && pairs="thompson:30 thompson:60 thompson:144 m1_garand:60 kar98k:60 m1911:60 mg42:60"
for pair in $pairs; do
	w="${pair%%:*}"
	fps="${pair##*:}"
	name="${label}_${w}_${fps}fps"
	timeout 3000 "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 \
		--write-movie "$root/$out/$name.avi" --fixed-fps "$fps" --path . res://gravelight/tools_src/clip_feel.tscn -- \
		--offscreen --tag="$tag" ${U25_FEEL:+--feel=$U25_FEEL} --weapon="$w" --out="$root/$out/$name.json" > "$out/$name.log" 2>&1
	if [ -s "$out/$name.avi" ]; then
		ffmpeg -v error -y -ss 2 -i "$out/$name.avi" -an -vf scale=1280:720 -c:v libx264 -crf 22 -preset fast -pix_fmt yuv420p "$out/$name.mp4"
		ffmpeg -v error -y -i "$out/$name.mp4" -vf "fps=2,scale=320:180,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='%{pts\:hms}':x=6:y=h-22:fontcolor=white:fontsize=16:box=1:boxcolor=black@0.5,tile=6x6" "$out/${name}_sheet%d.png"
		rm -f "$out/$name.avi"
	fi
	echo "[u25_feel_clips] $name done $(date +%H:%M:%S)" >> "$out/progress.txt"
done
