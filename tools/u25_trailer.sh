#!/usr/bin/env sh
# UPDATE 25 (T-359a): the HEAVY HANDS trailer. Records the six beats in one off-screen, silent run of the Gun Feel Gym
# (gravelight/tools_src/u25_trailer.gd, heavy feel preset, the game's own sound in the movie) and cuts them with ffmpeg.
#   tools/u25_trailer.sh            record + cut          tools/u25_trailer.sh --cut     cut an existing take only
# Output (git-ignored): morning/screenshots/u25/trailer/u25_heavy_hands_trailer.mp4 (1920x1080, 60 fps, H.264 + AAC) and
# u25_heavy_hands_trailer_sheet.png (one frame a second). Takes live in .../trailer/takes/. One Godot at a time.
# The cut: a 2.5 s title card ("HEAVY HANDS" / "UPDATE 25", tools/trailer/cards.py in the game's own type), then
# sway, sprint > ADS, the Garand's last round, the shove off the ledge, the body shield, the dive; hard cuts, 3.3 to 3.5 s each.
cd "$(dirname "$0")/.."
. tools/env.sh
out=morning/screenshots/u25/trailer
mkdir -p "$out/takes"
if pwd -W >/dev/null 2>&1; then root="$(pwd -W)"; else root="$(pwd)"; fi
take="$out/takes/all"
if [ "$1" != "--cut" ]; then
	timeout 1500 "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 \
		--write-movie "$root/$take.avi" --fixed-fps 60 --path . res://gravelight/tools_src/u25_trailer.tscn -- \
		--offscreen --feel=heavy > "$take.log" 2>&1
	ffmpeg -v error -y -i "$take.avi" -c:v libx264 -crf 16 -preset fast -pix_fmt yuv420p -c:a aac -b:a 192k "$take.mp4"
fi
python -I -c "
import sys; sys.path.insert(0, 'tools/trailer')
import cards
cards.title('$out/title.png', word='HEAVY HANDS', sub='UPDATE 25', line='')"
begin() { grep "BEGIN $1 " "$take.log" | sed 's/.*frame \([0-9]*\).*/\1/'; }
# beat:seconds (the trailer's order)
fc="[0:v]format=yuv420p,setsar=1,fps=60,fade=t=in:st=0:d=0.5,fade=t=out:st=2.0:d=0.5[v0];[1:a]aformat=sample_rates=48000:channel_layouts=stereo[a0];"
i=1
list=""
for spec in sway:3.3 ads:3.4 garand:3.4 shove:3.4 shield:3.4 dive:3.4; do
	b="${spec%%:*}"; d="${spec##*:}"
	f="$(begin "$b")"
	[ -n "$f" ] || { echo "[u25_trailer] no BEGIN $b in the log"; exit 1; }
	ss="$(awk -v a="$f" 'BEGIN{printf "%.4f", a/60}')"
	fc="$fc[2:v]trim=start=$ss:duration=$d,setpts=PTS-STARTPTS,fps=60,format=yuv420p,setsar=1[v$i];[2:a]atrim=start=$ss:duration=$d,asetpts=PTS-STARTPTS,aformat=sample_rates=48000:channel_layouts=stereo,afade=t=in:st=0:d=0.02,afade=t=out:st=$(awk -v d=$d 'BEGIN{printf "%.3f", d-0.02}'):d=0.02[a$i];"
	list="$list[v$i][a$i]"
	i=$((i+1))
done
fc="$fc[v0][a0]${list}concat=n=7:v=1:a=1[v][a]"
# the filter reads [2:v]/[2:a] once per beat: split the input first
fc="$(echo "$fc" | sed 's/\[2:v\]/[sv]/g; s/\[2:a\]/[sa]/g')"
nb=6
split_v="[2:v]split=$nb"; split_a="[2:a]asplit=$nb"
n=1
while [ $n -le $nb ]; do split_v="$split_v[sv$n]"; split_a="$split_a[sa$n]"; n=$((n+1)); done
# give each beat its own split output
n=1
tmp="$fc"
while [ $n -le $nb ]; do
	tmp="$(echo "$tmp" | sed "0,/\[sv\]/s//[sv$n]/; 0,/\[sa\]/s//[sa$n]/")"
	n=$((n+1))
done
ffmpeg -v error -y -loop 1 -t 2.5 -i "$out/title.png" -f lavfi -t 2.5 -i anullsrc=r=48000:cl=stereo -i "$take.mp4" \
	-filter_complex "$split_v;$split_a;$tmp" -map "[v]" -map "[a]" -r 60 -c:v libx264 -crf 18 -preset medium -pix_fmt yuv420p -c:a aac -b:a 192k \
	"$out/u25_heavy_hands_trailer.mp4"
ffmpeg -v error -y -i "$out/u25_heavy_hands_trailer.mp4" -vf "fps=1,scale=384:216,tile=6x4" -frames:v 1 "$out/u25_heavy_hands_trailer_sheet.png"
ffprobe -v error -show_entries format=duration:stream=codec_type,codec_name,width,height,r_frame_rate -of default=nw=1 "$out/u25_heavy_hands_trailer.mp4"
