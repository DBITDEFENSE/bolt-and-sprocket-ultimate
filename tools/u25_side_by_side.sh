#!/usr/bin/env sh
# UPDATE 25 (T-359a): BEFORE | AFTER (Heavy) side-by-side clips from the feel set (tools/u25_feel_clips.sh).
#   tools/u25_side_by_side.sh [<screenshots dir>] [weapon:fps ...]
# <screenshots dir> holds before/feel/before_<weapon>_<fps>fps.mp4 and after/feel/after_<weapon>_<fps>fps.mp4 (default:
# the main checkout's morning/screenshots/u25). Output: <dir>/side_by_side/<weapon>_<fps>fps.mp4, 2560x764 (each half
# 1280x720 under a 44 px label bar: "BEFORE" left, "AFTER (Heavy)" right), the shorter clip padded with its last frame.
# Needs ffmpeg and ffprobe on PATH; the label font is the game's own Stardos Stencil (OFL, assets/third_party).
cd "$(dirname "$0")/.."
dir="${1:-C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/morning/screenshots/u25}"
[ $# -gt 0 ] && shift
pairs="$*"
[ -z "$pairs" ] && pairs="thompson:30 thompson:60 thompson:144 m1_garand:60 kar98k:60 m1911:60 mg42:60"
font="assets/third_party/google_fonts/stardos-stencil/StardosStencil-Bold.ttf"
mkdir -p "$dir/side_by_side"
for pair in $pairs; do
	w="${pair%%:*}"
	fps="${pair##*:}"
	b="$dir/before/feel/before_${w}_${fps}fps.mp4"
	a="$dir/after/feel/after_${w}_${fps}fps.mp4"
	out="$dir/side_by_side/${w}_${fps}fps.mp4"
	[ -s "$b" ] && [ -s "$a" ] || { echo "[side_by_side] missing clip for $pair"; continue; }
	db="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$b")"
	da="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$a")"
	padb="$(echo "$db $da" | awk '{d=$2-$1; print (d>0)?d:0}')"
	pada="$(echo "$db $da" | awk '{d=$1-$2; print (d>0)?d:0}')"
	lab="fontfile=$font:fontsize=30:fontcolor=0xE8E2D4:y=7:x=(w-text_w)/2"
	ffmpeg -v error -y -i "$b" -i "$a" -filter_complex "\
[0:v]tpad=stop_mode=clone:stop_duration=$padb,pad=1280:764:0:44:black,drawtext=text='BEFORE':$lab[l];\
[1:v]tpad=stop_mode=clone:stop_duration=$pada,pad=1280:764:0:44:black,drawtext=text='AFTER (Heavy)':$lab[r];\
[l][r]hstack=inputs=2:shortest=1[v]" -map "[v]" -an -c:v libx264 -crf 22 -preset fast -pix_fmt yuv420p -r 60 "$out"
	echo "[side_by_side] $out ($db s / $da s)"
done
