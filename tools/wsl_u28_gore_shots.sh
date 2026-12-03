#!/usr/bin/env sh
# T-386 frames (gravelight/tools_src/shots_u28_gore.gd) rendered invisibly under WSL + Xvfb, Forward+ on lavapipe
# (software: a real GPU will differ), with --write-movie so game time is fixed per frame. Takes the shared WSL render
# lock (docs/u27b/WORKER_RULES.md: one render at a time across all workers).
#   tools/wsl_u28_gore_shots.sh <tag> [--only=floors,prints,snowprints,weapon]
# Frames: morning/screenshots/u28/gore/<tag>/ in this checkout (git-ignored). Env: GORE_RES (1280x720), WSL_TIMEOUT (3000 s).
cd "$(dirname "$0")/.." || exit 2
TAG="${1:-after}"; [ $# -ge 1 ] && shift
OUT="morning/screenshots/u28/gore/$TAG"
mkdir -p "$OUT"
L="C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.smoke_logs/wsl_render.lock"
[ -d "$(dirname "$L")" ] || L="$(pwd)/.smoke_logs/wsl_render.lock"
mkdir -p "$(dirname "$L")"
until mkdir "$L" 2>/dev/null; do sleep 20; done
trap 'rmdir "$L"' EXIT
to_wsl() { printf '%s' "$1" | sed -e 's#^/\([A-Za-z]\)/#/mnt/\1/#' -e 's#^\([A-Za-z]\):#/mnt/\1#' -e 's#\\#/#g'; }
WDIR="$(to_wsl "$(pwd)")"
BIN="${WSL_GODOT:-$(printf '%s' "$WDIR" | sed -e 's#/\.wt/[^/]*$##')/tools/dl_godot/Godot_v4.7.2-stable_linux.x86_64}"
RES="${GORE_RES:-1280x720}"
ARGS=""
for a in "$@"; do ARGS="$ARGS '$a'"; done
wsl.exe -e bash -lc "free -m | head -2"
CMD="cd '$WDIR' && timeout ${WSL_TIMEOUT:-3000} xvfb-run -a -s '-screen 0 ${RES}x24' '$BIN' --rendering-driver vulkan --audio-driver Dummy --resolution $RES --write-movie '$WDIR/$OUT/gore.avi' --fixed-fps 30 --path . res://gravelight/tools_src/shots_u28_gore.tscn -- --out='$WDIR/$OUT'$ARGS > '$WDIR/$OUT/run.log' 2>&1; grep -E '^\[shots_u28_gore\]|SCRIPT ERROR|SHADER ERROR|ERROR' '$WDIR/$OUT/run.log' | head -60; rm -f '$WDIR/$OUT/gore.avi'; ls '$WDIR/$OUT' | wc -l"
wsl.exe -e bash -lc "$CMD"
