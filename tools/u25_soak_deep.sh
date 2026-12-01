#!/usr/bin/env sh
# UPDATE 25 (T-350, T-358): the DEEP soak, run after tools/u25_soak.sh. The main batch stops at round 12 (so a batch
# fits in about an hour), which every Map 0 run reaches; this one lets Map 0 run on to round 24 or 45 game minutes so
# "rounds reached" can differ between BEFORE and AFTER. Same seeds for both:
#   tools/u25_soak_deep.sh before    (then again with: tools/u25_soak_deep.sh after)
# Output: docs/u25/baseline/raw/<label>_deep/.
cd "$(dirname "$0")/.."
label="${1:-before}"
feel="${2:-}"   # T-358: the feel preset of this batch (classic / heavy; empty = the shipped default): tools/u25_soak.sh after_heavy heavy
out="docs/u25/baseline/raw/${label}_deep"
mkdir -p "$out" logs/ai_runs
marker="$out/.start"
: > "$marker"
sleep 2
sh tools/ai_soak.sh --scenario=player3 --runs=2 --seed=11 --max-round=24 --max-minutes=45 ${feel:+--feel=$feel} > "$out/soak_player3.log" 2>&1
echo "[u25_soak_deep] player3 done ($(date +%H:%M:%S))" >> "$out/progress.txt"
find logs/ai_runs -maxdepth 1 -type f \( -name '*_s1[12].csv' -o -name '*_x2.md' \) -newer "$marker" -exec cp {} "$out/" \;
rm -f "$marker"
echo "[u25_soak_deep] all done ($(date +%H:%M:%S))" >> "$out/progress.txt"
