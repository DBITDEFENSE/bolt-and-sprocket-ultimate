# Soak, AFTER (T-358): rounds reached, downs per round, Scrip per round

The BEFORE set is `docs/u25/baseline/soak_before.md`. AFTER was run twice with the identical commands, once per preset
(`tools/u25_soak.sh after_heavy heavy`, `tools/u25_soak.sh after_classic classic`, and the two `u25_soak_deep.sh`),
on `u25-lead` after T-351 / T-352 / T-355 / T-356 / T-357 were merged (commit 0bfe8487), then again on the final code
(T-353 and T-354 in) for the two scenarios with a scripted player. Raw files: `docs/u25/baseline/raw/after_heavy`,
`after_heavy_deep`, `after_classic`, `after_classic_deep`, `after_final` (logs of the final-code runs) and `bisect`
(the same three seeds on three earlier branch heads). Tables: `python -I tools/u25_soak_table.py <before> <after>`.

Every run is headless at a fixed 60 Hz step, capped at round 13 or 40 game minutes; "wipe" = the squad died before the
cap. Round 10 on the Inn is the Cousins' boss round (Homage Bosses on), which is where the Inn wipes happen.

## The main batch (3 runs each, seeds 1 to 3)

| scenario | number | BEFORE | Classic, new code | Heavy, new code |
|---|---|---:|---:|---:|
| Inn, 3 bots alone | round reached | 13 / 13 / 13 | 13 / 13 / 13 | 13 / 13 / 13 |
| | downs per round | 0.05 | 0.03 | 0.00 |
| | Scrip per round | 8,258 | 8,460 | 8,367 |
| Inn, 3 bots + scripted player | round reached | 13 / 13 / 13 | 13 / 13 / 13 | 13 / 13 / 13 |
| | downs per round (everyone) | 0.21 | 0.15 | 0.26 |
| | Scrip per round (team) | 8,675 | 9,304 | 9,555 |
| | scripted player's Scrip per round | 1,562 | 1,910 | 1,884 |
| Kaltenbrunn, 3 bots + scripted player | round reached | 8 (wipe) / 13 / 13 | 11 (wipe) / 13 / 13 | 5 (wipe) / 13 / 12 (wipe) |
| | downs per round (everyone) | 0.82 | 0.94 | 0.91 |
| | Scrip per round (team) | 8,889 | 8,649 | 7,895 |

Deep runs (the Inn with the scripted player, no round cap, seeds 11 and 12): BEFORE wiped at rounds 13 and 19; Classic
wiped at 10 and stalled at 14 (below); Heavy wiped at 10 and 14.

## More runs, because three per cell cannot tell a 30 % wipe rate from none

| | runs that could wipe before round 13 | wiped before 13 |
|---|---:|---:|
| Inn + scripted player, baseline code (BEFORE, BEFORE deep, the panel-only branch) | 8 | 1 |
| Inn + scripted player, Classic, new code (6 batches) | 16 | 6 |
| Inn + scripted player, Heavy, new code (3 batches) | 7 | 1 |
| Kaltenbrunn, BEFORE | 3 | 1 |
| Kaltenbrunn, Classic, new code (seeds 1 to 6) | 6 | 2 |
| Kaltenbrunn, Heavy, new code (seeds 1 to 6) | 6 | 4 |

Together: baseline code 2 of 11 (18 %), Classic on the new code 8 of 22 (36 %), Heavy 5 of 13 (38 %). The two presets
are the same; the new code against the baseline is 13 of 35 against 2 of 11, which a chance split gives about one time
in three (Fisher's exact test), so it is not a clear change. The panel-only branch, which has no gameplay change at all,
also wiped once at round 10 in three runs: the BEFORE batch simply did not meet the Cousins on a bad day.

## What did change: the scripted player takes a larger share (both presets)

The squad's kills are a fixed pool per round; the scripted player (a real Player driven through `_apply_look` and the
input actions, `tools_src/soak_dummy.gd`) now takes more of them.

| code | runs | scripted player's Scrip by the end of round 9 | its laps of the training loop per game minute |
|---|---:|---:|---:|
| baseline (BEFORE, BEFORE deep, panel-only branch) | 8 | 13,000 (sd 1,000) | 2.99 |
| Classic, new code | 17 | 14,700 (sd 1,600), +13 % | 3.67 |
| Heavy, new code | 7 | 15,400 (sd 1,500), +18 % | 3.59 |

What was checked and ruled out:
- T-352's sideways recoil payback (a hand correction is not "returned" by the recovery) ran in Classic too. It is now
  Heavy only (`gunfeel.json camera.recoil_yaw_payback`, with a Classic test). The three Classic runs after that still
  show the larger share, so it was not the cause, or not the only one.
- Classic movement for a human is unchanged: `move_probe` under `--feel=classic` on the final code gives the same
  numbers as `move_before.json` at 60 Hz (speeds, the time and distance to full speed and to a stop, the jump, the
  slide, stamina, every ADS and sprint-out time).
- Classic gun numbers are unchanged: `feel_probe` and `ads_check` (400 of 400 rows identical).
- The bots buy the same doors in the same rounds; the frame and bot-brain timings are the same; the firing code is
  untouched by the structural gun commit.
- The bisect (same seeds on three earlier heads) puts the change after the panel-only branch and at or before the
  controller / camera branch (which also carries the structural gun commit): panel 13,400 / 14,900 / 13,800 and
  2.4 / 3.3 / 3.3 laps a minute; controller 14,900 / 15,900 / 14,300 and 3.6 / 3.7 / 3.7.
- The structural gun commit alone (0d4232b7, five runs to round 9): 13,000 / 14,400 / 14,700 / 14,400 / 12,500, mean
  13,800, between the two groups and inside the run-to-run spread of both, so it does not split the question.

The cause is **not found**. It is in `NEEDS_DEVIN.md` as an open item. What it costs: with the scripted player in the
squad the team earns about 7 to 10 % more Scrip a round on the Inn; rounds reached and downs per round are not clearly
different.

## Round stalls (already there before this update)

One Heavy run on the final code sat in round 4 for 36 game minutes (a ganger in `TO_WINDOW` pacing outside the stable,
x 8.5 to 10, z 34.5), and one Classic deep run sat in round 14 (a crawler at 19.6, 0, -0.5, outside the taproom's north
wall). The BEFORE batch has the same kind of stall on Kaltenbrunn (a foreman at 44.4, -18, 101.9 for seven minutes of
round 12, `STALL` lines in `raw/before/soak_kaltenbrunn.log`), so this is not UPDATE 25's; it is listed for its own fix.

## The default preset

**Heavy is the default** (`data/gravelight/feel/index.json`, the one word `default`). Why: it is the feel the work order
asks for and it meets the reference numbers at 30, 60 and 144 fps; the soak shows no balance difference between the two
presets (38 % against 36 % of capped runs wiped; three bots alone identical); and Classic is one setting away
(Settings > Gameplay > Feel, or the F1 panel). Nobody has played it: the choice rests on the numbers and the captures,
not on a hand on the mouse. No zombie reach or speed number was changed, because neither preset made the game clearly
easier or harder.
