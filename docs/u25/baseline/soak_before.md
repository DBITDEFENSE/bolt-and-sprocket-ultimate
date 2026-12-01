# Soak, BEFORE (T-350): rounds reached, downs per round, Scrip per round

Taken on the tree `u25-lead` (bc89ea00) plus the soak-tool columns of T-350 (no gameplay code changed), before any
UPDATE 25 movement or gun change. The identical commands are rerun as AFTER by T-358.

## The commands

```
tools/u25_soak.sh before          # the main batch, ~68 min wall on the owner's PC (Ryzen 7 7800X3D)
tools/u25_soak_deep.sh before     # the deep batch (Map 0 past round 12), see the end
python -I tools/u25_soak_table.py docs/u25/baseline/raw/before          # these tables
python -I tools/u25_soak_table.py docs/u25/baseline/raw/before docs/u25/baseline/raw/after   # the comparison, once AFTER exists
```

`tools/u25_soak.sh <label>` runs, headless and silent (`tools/ai_soak.sh` = `godot --headless --audio-driver Dummy
--fixed-fps 60 --path . res://tools_src/ai_soak.tscn -- ...`):

```
tools/ai_soak.sh --scenario=bots3       --runs=3 --seed=1 --max-round=12 --max-minutes=40   # Crossroads Inn (Map 0), 3 bots alone
tools/ai_soak.sh --scenario=player3     --runs=3 --seed=1 --max-round=12 --max-minutes=40   # Crossroads Inn (Map 0), 3 bots + the scripted player
tools/ai_soak.sh --scenario=kaltenbrunn --runs=3 --seed=1 --max-round=12 --max-minutes=40   # Kaltenbrunn (Map 1), 3 bots + the scripted player
```

Seeds 1, 2, 3 (`--seed=1 --runs=3` gives seed + run - 1). Everything else is the soak's default: Regular skill, the bots'
free spawn kit (`--player-kit=baseline`: the scripted player buys nothing), the local-AI planner off, Homage Bosses on
(the Cousins round at 10 on Map 0), the Easter-egg help at "When Asked". Raw files: `docs/u25/baseline/raw/before/`
(a CSV per run with every per-player and per-round row, the batch `.md` tables from the tool, the full logs).

Why these limits: a run ends at round 13 (`--max-round=12` ends it once the round counter passes 12) or at 40 game
minutes, whichever is first; the three batches took 22:12 to 23:21 on 2026-11-30 (21, 21 and 26 min of wall time).
`--speed` is left at 1: under `--fixed-fps 60` the soak is already unthrottled (6x real time and more) with the exact
1/60 s physics step, and `docs/BOT_AI.md` ("Real time vs accelerated") measured that `--speed=2` gains nothing (the
physics step and the wall time per game minute stay the same), so no speed-up is used and nothing about what is measured
is changed. Wall time changes with what else the PC is running; the game-time results do not (every bot and game timer
runs on the fixed step). The bots roll their own RNG, so a run is not bit-for-bit repeatable: compare averages, and
expect a wide spread on Kaltenbrunn (below).

## What the columns mean

- **round reached**: the soak's `round_reached` (the round the run ended in; 13 = the cap, so a capped run never
  "lost" and the number is a floor). `wipe` = the squad was wiped.
- **downs / round**: every player's downs (the three bots + the scripted player) divided by rounds reached. The tool's own
  `bot downs/round` column covers the bots only; both parts are in the table.
- **Scrip / round**: Scrip earned by every player (the three bots and the scripted player; positive balance changes after
  go-live, so kills, round pay, bonuses, salvage and refunds count, the starting Scrip does not) divided by rounds
  reached. It is dominated by the bots' Easter-egg shopping and round pay, so read it as a relative number.
  `P1 Scrip / round` is the scripted player alone (in bots3 the human slot is benched, so it is small).
- New in T-350: `team_scrip_earned`, `scrip_per_round`, `p1_scrip_per_round`, `all_downs`, `all_downs_per_round`
  and `team_earned_by_round` in each run's CSV and in the batch table (`tools_src/ai_soak.gd`).

## BEFORE results

| scenario | seed | ended | round reached | game min | downs (all) | **downs / round** | bot downs | scripted-player downs | team Scrip earned | **Scrip / round** | P1 Scrip / round | bot kills |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| bots3 | 1 | reached round 13 | 13 | 17.3 | 1 | 0.08 | 1 | 0 | 101867 | 7836 | 445 | 455 |
| bots3 | 2 | reached round 13 | 13 | 16.7 | 0 | 0.00 | 0 | 0 | 108363 | 8336 | 512 | 436 |
| bots3 | 3 | reached round 13 | 13 | 17.0 | 1 | 0.08 | 1 | 0 | 111843 | 8603 | 500 | 432 |
| **bots3** | mean of 3 | | 13.0 | 17.0 | 0.7 | **0.05** | 0.7 | 0.0 | 107358 | **8258** | 486 | 441 |
| player3 | 1 | reached round 13 | 13 | 16.3 | 3 | 0.23 | 1 | 2 | 107883 | 8299 | 1369 | 398 |
| player3 | 2 | reached round 13 | 13 | 17.7 | 2 | 0.15 | 0 | 2 | 108958 | 8381 | 1599 | 380 |
| player3 | 3 | reached round 13 | 13 | 16.8 | 3 | 0.23 | 1 | 2 | 121484 | 9345 | 1718 | 386 |
| **player3** | mean of 3 | | 13.0 | 16.9 | 2.7 | **0.21** | 0.7 | 2.0 | 112775 | **8675** | 1562 | 388 |
| kaltenbrunn | 1 | wipe | 8 | 14.4 | 11 | 1.38 | 5 | 6 | 62131 | 7766 | 1232 | 324 |
| kaltenbrunn | 2 | reached round 13 | 13 | 35.9 | 8 | 0.62 | 0 | 8 | 124860 | 9605 | 1343 | 576 |
| kaltenbrunn | 3 | reached round 13 | 13 | 24.7 | 6 | 0.46 | 0 | 6 | 120829 | 9294 | 1010 | 568 |
| **kaltenbrunn** | mean of 3 | | 11.3 | 25.0 | 8.3 | **0.82** | 1.7 | 6.7 | 102607 | **8888** | 1195 | 489 |

Per round, mean over the runs of the scenario (downs: every player; Scrip: team, earned in that round):

bots3 (runs reaching the round in brackets)
| round | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| runs | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 |
| downs | 0.00 | 0.33 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.33 | 0.00 | 0.00 | 0.00 |
| team Scrip | 1950 | 2805 | 5012 | 5573 | 6199 | 6675 | 9912 | 10773 | 14154 | 20772 | 5028 | 18376 | 0 |

player3 (runs reaching the round in brackets)
| round | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| runs | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 |
| downs | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.67 | 0.00 | 0.00 | 1.33 | 0.00 | 0.67 | 0.00 |
| team Scrip | 2110 | 3437 | 4494 | 6952 | 6547 | 8070 | 10694 | 10648 | 11549 | 24370 | 14042 | 9698 | 0 |

kaltenbrunn (runs reaching the round in brackets)
| round | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| runs | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | 2 | 2 | 2 | 2 |
| downs | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.67 | 1.33 | 3.00 | 1.50 | 0.50 | 1.00 | 2.00 | 0.00 |
| team Scrip | 2008 | 4054 | 4108 | 7888 | 5106 | 12479 | 14619 | 7380 | 15926 | 12434 | 12161 | 12553 | 0 |

## Reading them

- Map 0 (Crossroads Inn): bots3 and player3 reach the round cap in all 6 runs (rounds reached 13, a floor) with 0 to 3
  downs per run, so the headline there is downs per round (0.05 with the bots alone, 0.21 with the scripted player, which
  is the one that goes down: 2 times per run) and Scrip per round (about 8.3k and 8.7k). The deep batch (below) lets
  "rounds reached" move.
- Kaltenbrunn (Map 1): the discriminating one. One run was wiped at round 8, two reached the cap, with 0.46 to 1.38 downs
  per round. Three runs is a small sample on this map (the run-to-run spread is larger than most feel changes will
  make); the AFTER numbers use the same three seeds and should be read against this spread.
- A `--max-round=12` run ends at the start of round 13, so the per-round tables' last column is an unfinished round.

## BEFORE, deep batch (Map 0 past the round-12 cap)

```
tools/u25_soak_deep.sh before
#  = tools/ai_soak.sh --scenario=player3 --runs=2 --seed=11 --max-round=24 --max-minutes=45   (seeds 11 and 12; raw in docs/u25/baseline/raw/before_deep/)
python -I tools/u25_soak_table.py docs/u25/baseline/raw/before_deep
```

Both runs ended in a squad wipe (not a cap) at rounds 13 and 19 (21 and 33 game minutes, 9 and 16 minutes of wall
time), so on Map 0 this is the "rounds reached" number to compare; two runs is a thin sample (a 6-round spread between them),
so AFTER should use the same two seeds and treat a shift under about 4 rounds as noise.

| scenario | seed | ended | round reached | game min | downs (all) | **downs / round** | bot downs | scripted-player downs | team Scrip earned | **Scrip / round** | P1 Scrip / round | bot kills |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| player3 | 11 | wipe | 13 | 21.0 | 6 | 0.46 | 4 | 2 | 138776 | 10675 | 1830 | 441 |
| player3 | 12 | wipe | 19 | 32.9 | 15 | 0.79 | 3 | 12 | 256778 | 13515 | 1373 | 1049 |
| **player3** | mean of 2 | | 16.0 | 27.0 | 10.5 | **0.63** | 3.5 | 7.0 | 197777 | **12095** | 1601 | 745 |

Per round, mean over the runs of the scenario (downs: every player; Scrip: team, earned in that round):

player3 (runs reaching the round in brackets)
| round | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| runs | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1 | 1 | 1 | 1 | 1 | 1 |
| downs | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 0.50 | 0.00 | 2.50 | 2.00 | 2.00 | 2.00 | 3.00 | 0.00 | 4.00 |
| team Scrip | 2020 | 3252 | 4074 | 7304 | 7933 | 4449 | 14995 | 14187 | 16216 | 25905 | 18485 | 12650 | 2572 | 22188 | 23676 | 26342 | 27446 | 5685 | 0 |
