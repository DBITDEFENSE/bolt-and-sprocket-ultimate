#!/usr/bin/env sh
# T-385: the one-off hitch finder (headless, silent, no window). A real Map 0 match from round 1, seeded, the squad
# fighting, bots and the player put down and got back up at set times; every frame over 16.7 ms printed with what
# happened in it, then the distribution and a table by event. 60 fixed frames a second: a frame's wall time is the
# CPU work of one 60 FPS frame without the renderer.
#   tools/hitch_probe.sh <tag> [extra hitch_probe flags, e.g. --secs=300 --seed=385 --ab=t385_off]
#     -> .smoke_logs/t385/<tag>.log
# On Windows the run starts at High priority (a busy machine otherwise preempts it and every preemption reads as a
# hitch); HITCH_PRIO=normal turns that off.
cd "$(dirname "$0")/.."
. tools/env.sh
TAG="${1:-run}"
shift 1 2>/dev/null || true
OUT=".smoke_logs/t385"
mkdir -p "$OUT"
LOG="$OUT/$TAG.log"
HIGH=0
case "$(uname -s 2>/dev/null)" in
	MINGW*|MSYS*|CYGWIN*) [ "${HITCH_PRIO:-high}" = high ] && HIGH=1 ;;
esac
if [ "$HIGH" = 1 ]; then
	cmd //c start "" //b //high //wait "$(cygpath -w "$GODOT")" --headless --audio-driver Dummy --fixed-fps 60 --path . \
		res://gravelight/tools_src/hitch_probe.tscn -- "$@" > "$LOG" 2>&1 < /dev/null
else
	timeout 3600 "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/hitch_probe.tscn -- "$@" > "$LOG" 2>&1 < /dev/null
fi
echo "== $TAG (exit $?) -> $LOG"
grep -E "^\[hitch\] (load|frames|noise)" "$LOG"
