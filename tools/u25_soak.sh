#!/usr/bin/env sh
# UPDATE 25 (T-350, T-358): the before/after soak. The identical commands for BEFORE and AFTER:
#   tools/u25_soak.sh before   (then again with: tools/u25_soak.sh after)
# bots3 (Map 0, 3 bots alone), player3 (Map 0, 3 bots + the scripted player) and kaltenbrunn (Map 1, same), 3 runs each
# with seeds 1, 2, 3, headless at --fixed-fps 60 (as tools/ai_soak.sh), capped at round 12 or 40 game minutes. --speed is
# left at 1: the soak is already unthrottled under --fixed-fps and --speed would not change the step (docs/BOT_AI.md).
# Output: docs/u25/baseline/raw/<label>/ (the per-run CSVs, the batch .md tables and the full logs; the summary_*.csv
# files accumulate over every soak ever run in logs/ai_runs, so only this batch's rows are kept: see soak_<sc>.log).
cd "$(dirname "$0")/.."
label="${1:-before}"
feel="${2:-}"   # T-358: the feel preset of this batch (classic / heavy; empty = the shipped default): tools/u25_soak.sh after_heavy heavy
out="docs/u25/baseline/raw/$label"
mkdir -p "$out" logs/ai_runs
marker="$out/.start"
: > "$marker"
sleep 2
for sc in bots3 player3 kaltenbrunn; do
	sh tools/ai_soak.sh --scenario="$sc" --runs=3 --seed=1 --max-round=12 --max-minutes=40 ${feel:+--feel=$feel} > "$out/soak_$sc.log" 2>&1
	echo "[u25_soak] $sc done ($(date +%H:%M:%S))" >> "$out/progress.txt"
done
find logs/ai_runs -maxdepth 1 -type f \( -name '*_s[123].csv' -o -name '*_x3.md' \) -newer "$marker" -exec cp {} "$out/" \;
rm -f "$marker"
echo "[u25_soak] all done ($(date +%H:%M:%S))" >> "$out/progress.txt"
