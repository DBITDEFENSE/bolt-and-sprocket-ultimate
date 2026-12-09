#!/usr/bin/env sh
# T-373 (UPDATE 27b): perf_flight's render statistics under WSL + Xvfb (invisible, software rendering: draw calls,
# objects and primitives are the renderer's own counts and do not depend on the GPU; frame times here mean nothing).
#   sh tools/wsl_perf_flight.sh [preset] [extra perf_flight flags]     (preset: high by default; web = Compatibility)
# Takes the shared WSL render lock (one software render at a time across all workers). Log: .smoke_logs/t373/.
PRESET="${1:-high}"
[ $# -gt 0 ] && shift
# T-391: the render lock is one folder for every worktree, the main checkout's .smoke_logs/wsl_render.lock. The main
# checkout is where the shared .git lives (git rev-parse --git-common-dir); with no git to ask, this script's own
# checkout with /.wt/<name> or /.claude/worktrees/<name> cut off; never a home path written here (CLAUDE.md).
# WSL_LOCK_PRINT=1 prints the lock's path and stops (to check two worktrees agree).
HERE="$(cd "$(dirname "$0")/.." && pwd)"
GC="$(git -C "$HERE" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
if [ -n "$GC" ] && [ -d "$GC/.." ]; then
	LOCK_ROOT="$(cd "$GC/.." && pwd)"
else
	LOCK_ROOT="$(printf '%s' "$HERE" | sed -e 's#/\.wt/[^/]*$##' -e 's#/\.claude/worktrees/[^/]*$##')"
fi
L="$LOCK_ROOT/.smoke_logs/wsl_render.lock"
[ -d "$LOCK_ROOT" ] || L="$HERE/.smoke_logs/wsl_render.lock"
[ -n "$WSL_LOCK_PRINT" ] && { printf '%s\n' "$L"; exit 0; }
mkdir -p "$(dirname "$L")"
until mkdir "$L" 2>/dev/null; do sleep 20; done
trap 'rmdir "$L"' EXIT
mkdir -p .smoke_logs/t373
DRV=vulkan
[ "$PRESET" = "web" ] && DRV=opengl3
TAG="$(printf '%s' "$PRESET $*" | tr -c 'a-z0-9' '_' | head -c 40)"
to_wsl() { printf '%s' "$1" | sed -e 's#^/\([A-Za-z]\)/#/mnt/\1/#' -e 's#^\([A-Za-z]\):#/mnt/\1#'; }
WDIR="$(to_wsl "$(pwd)")"
MAIN="$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
BIN="$(to_wsl "$MAIN")/tools/dl_godot/Godot_v4.7.2-stable_linux.x86_64"
wsl.exe -e bash -lc "cd '$WDIR' && timeout 1500 xvfb-run -a -s '-screen 0 1920x1080x24' '$BIN' --rendering-driver $DRV --audio-driver Dummy --resolution 1280x720 --path . res://gravelight/tools_src/perf_flight.tscn -- --views --preset=$PRESET $*" > ".smoke_logs/t373/wsl_views_$TAG.log" 2>&1
grep -E "^\[view\]|RESULT|FlightView\]" ".smoke_logs/t373/wsl_views_$TAG.log"
