#!/usr/bin/env sh
# T-385: the frame-time bench on a real graphics card. The same seeded Map 0 match as tools/hitch_probe.sh (round 1
# on, the squad fighting, bots and the player put down and got back up at set times), but in a real window, so the
# frame times include the renderer: shader and pipeline compiles, texture uploads, first draws. Off-screen
# (--position -4000,-4000) and silent (--audio-driver Dummy); the mouse is never captured. Vsync off, no FPS cap.
#
#   GPU_BENCH_OK=1 tools/gpu_bench.sh [tag] [extra hitch_probe flags]      (Windows: the owner's card)
#   tools/gpu_bench.sh --wsl [tag] [extra flags]                            (WSL + Xvfb, software GL: only checks it runs)
#
# It opens a window, so on the owner's PC it runs only with GPU_BENCH_OK=1 (the owner's leave for a rendered run).
# Defaults: --secs=300 --seed=385 --preset=high at 1920x1080 (GPU_BENCH_RES=WxH to change). Run it twice: the
# first run on a fresh build compiles the shaders the engine has not cached yet (the hitches a player meets once);
# the second shows what is left with the cache warm.
# Writes .smoke_logs/t385/gpu_<tag>.log and prints the report: the frame-time distribution (p50 .. worst, frames over
# 16.7 / 20 / 33 / 50 ms, mean FPS and the 1% low), the GPU and render-CPU ms, the frames that compiled pipelines,
# the frames by event (a bot's first shot of each weapon, a spawn, a survivor getting back up ...) and the 25 worst
# frames with what happened in each.
cd "$(dirname "$0")/.."
WSL=0
if [ "$1" = "--wsl" ]; then WSL=1; shift; fi
TAG="${1:-$(date +%Y%m%d_%H%M%S)}"
shift 1 2>/dev/null || true
RES="${GPU_BENCH_RES:-1920x1080}"
OUT=".smoke_logs/t385"
mkdir -p "$OUT"
LOG="$OUT/gpu_$TAG.log"
ARGS="--render --secs=300 --seed=385 --preset=high"
report() {
	grep -E "^\[hitch\] (map|load|frames|renderer|FPS|noise|by event|  |forced|the worst)" "$LOG" | grep -v "^\[hitch\]   prof" | head -80
}
if [ "$WSL" = 1 ]; then
	# Software rendering under Xvfb (Forward+ on lavapipe Vulkan, cheap pixels): the timings are not a card's, but the
	# pipelines the engine compiles while drawing are counted the same. One render at a time across all workers (the
	# lock); memory checked first.
	L="$(git rev-parse --path-format=absolute --git-common-dir)/../.smoke_logs/wsl_render.lock"
	until mkdir "$L" 2>/dev/null; do sleep 20; done
	trap 'rmdir "$L"' EXIT
	wsl.exe -e free -m
	to_wsl() { printf '%s' "$1" | sed -e 's#^/\([A-Za-z]\)/#/mnt/\1/#' -e 's#^\([A-Za-z]\):#/mnt/\1#' -e 's#\\#/#g'; }
	G="tools/dl_godot/Godot_v4.7.2-stable_linux.x86_64"
	if [ ! -f "$G" ]; then
		MAIN="$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
		G="$(to_wsl "$MAIN")/$G"
	fi
	WRES="${GPU_BENCH_RES:-1280x720}"
	WDIR="$(to_wsl "$(pwd)")"
	case "$G" in /*) ;; *) G="$WDIR/$G" ;; esac
	wsl.exe -e bash -lc "cd '$WDIR' && timeout ${WSL_TIMEOUT:-2400} xvfb-run -a -s '-screen 0 ${WRES}x24' '$G' --rendering-driver vulkan --audio-driver Dummy --resolution $WRES --path . res://gravelight/tools_src/hitch_probe.tscn -- --offscreen $ARGS --cheap $*" > "$LOG" 2>&1 < /dev/null
	echo "== gpu_bench (WSL, software GL: the timings are not a card's) exit $? -> $LOG"
	report
	exit 0
fi
. tools/env.sh
if [ "${GPU_BENCH_OK:-}" != "1" ]; then
	echo "gpu_bench: this opens a rendered window (off-screen, silent). On the owner's PC that needs the owner's leave:"
	echo "  GPU_BENCH_OK=1 tools/gpu_bench.sh $TAG $*"
	exit 2
fi
timeout 2400 "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution "$RES" --path . \
	res://gravelight/tools_src/hitch_probe.tscn -- --offscreen $ARGS "$@" > "$LOG" 2>&1 < /dev/null
echo "== gpu_bench exit $? -> $LOG"
report
