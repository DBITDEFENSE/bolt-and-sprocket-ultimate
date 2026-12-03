# T-382: smarter squad bots (UPDATE 28, the owner's list item 2), NOT FINISHED

Branch `u28-2-bots`, base `d61a6753` (u28-lead). "No more standing under a tonic machine that is on another floor,
and reliable use of the workbench." The run was stopped for hand-back before the AFTER measurements: the code is
committed but **not run at all** (no check_scripts, no unit test, no smoke, no after-probe, no after-soak).

## DECISIONS paragraph (draft, for the lead)

**T-382 (UPDATE 28, smarter squad bots), 2026-12-03, unfinished:** (1) Shops on another floor: the errand list checked
tonic machines, wall-buys, wall ammo, ammo boxes and the Crucible with `reachable(_front_of(node))` (the front at the
thing's origin height, snapped to the nearest navmesh), the bench / crate / bank with `stand_point` (accepts a spot up
to 3.2 m below when no slab is hit: a stairwell has none); the walk arrived at 0.9 m flat / 1.8 m from the origin; and a
failed errand (no path 4 s, the locomotion's give-up, the 20 s timeout) was forgotten, so the next think sent the bot
to the same shop again and it waited at the nearest point it could reach, under it, forever. Now every shop errand
walks to `BotBrain.shop_stand` (a spot whose use box is -0.6..2.6 m above the feet, within 2 m of the box, in sight of
it, reachable; at most 3 path queries per shop, cached 4 s), arrives only with the use box in reach of the feet, and a
failure with a reason (no spot on its floor, no way there, stuck, timed out on the way, another floor) gives the shop
up for 60 s and shows "gave up: <errand> (<why>)" in the debug label and status line (`economy.json shop_reach`). Doors,
window repairs and the power switch keep their own spots. (2) The bench: smoke_bots_shop_m0 logs show the cause is
the numbers, not the walk: the Crucible (priority 1.0) takes 5,000 / 7,500 / 10,000 first, the T-121 re-teach saving
then holds 10,000 back from the bench, and keep_scrip 1,500 sits on a reserve that already holds a taught gun's 2,500
box (4,000), so bots ended with 3,200 to 8,500 and no part affordable. Now a gun's first part skips the re-teach
saving (`BotEconomy.bench_keep`), keep_scrip is 500, and the bank keeps keep_scrip on top of the part when the part is
the next thing wanted (it swept the pocket to reserve + price, which the bench could never use).

## Numbers measured (BEFORE only)

- `smoke_bots_shop_m0` on the base: **1 PASS of 3** (402 s, 387 s, 388 s; both failures "no squad bot did 'bench'").
  Failing runs, after phase 1: Peg 8,500 in hand with a Chicago Lament II (saving 10,000 for teaching III), Deacon
  3,200 / 7,200, Wren 5,000 / 3,500 with a taught gun (reserve 4,000 + keep 1,500 = 5,500). The passing run: Wren
  and Peg fitted an extended mag before their later teachings. Logs `.smoke_logs/t382/before_m0_{1,2,3}/`.
- `probe_shop_floors` on the base (each tonic machine on every perk spot of the map; every door open; walk tests only
  from floor the navmesh joins to the shop on the bots' layers):

| map | shops | stacked over / under another floor | walk tests | used | not used |
|---|---|---|---|---|---|
| Inn (map00) | 37 | 32 | 38 | 35 | 3 failed: spot behind_stable from below and above (the walk wandered 30 m off and the locomotion gave up), spot bay from above |
| Kaltenbrunn (map01) | 33 | 23 | 7 | 7 | 0 |
| Totenhafen (map02) | 30 | 28 | 9 | 8 | 1 failed: AmmoBox_PenHallEast from below, ended 4.2 m off and 3.5 m under it |
| Fernflug A (map04a) | 32 | 14 | 1 | 0 | 1 **wrong floor**: AmmoBox_Halle, its front snapped onto the gallery 1 m above the box; the bot used it from up there |
| Fernflug B, C, D | 26 / 29 / 24 | 1 / 3 / 1 | 0 | | (the other floors are not joined to the shop's floor) |

  Logs `.smoke_logs/t382/probe_before/`. A failed walk on the base was retried at the next think with no memory:
  that is the standing-under loop.
- Base soak (`tools/ai_soak.sh --scenario=player3 --runs=6 --seed=1 --max-round=9 --ee=off`, the scripted player and
  3 squad bots, capped at round 9, game cap 150 min): run 1 stalled at round 8 (a crawler nobody could reach, the bots
  holding a "powerup" action at 0.69) until the 150-minute cap; run 2 reached round 10 in 11.5 game minutes; runs 3-6
  were still running at hand-back **and my changes were put back into the tree during run 3**, so only runs 1-2 are
  clean BEFORE data. Log `.smoke_logs/t382/soak_before.log`, CSVs in `logs/ai_runs/`. Parser:
  scratchpad `soak_parse.py` (not committed; trivial to redo: purse at round 9 from the `scrip` events, bench parts
  from `buy_other` items `<gun>_<slot>_<option>`).

## Not done

- Every AFTER number: the probe on all maps (`sh` loop over `probe_shop_floors.tscn -- --map=<key>`),
  `smoke_shop_floors` (Map 0, judged: PASS only if every walk is "used"), `smoke_bots_shop_m0` 5 of 5, the soak table
  (6 runs a side, same settings).
- check_scripts, `test_u28_bots.gd`, `test_bot_*`, `smoke_bots_*`, `smoke_botmode`: none run on the new code.
- Wiki and morning report lines.

## What I could not check

- Anything about the new code running. It may not even parse.
- My own base soak process (PID 16840, `ai_soak player3 --runs=6`) could not be stopped: the permission check refused
  `Stop-Process` on it. It ends on its own after run 6 (a stalled run takes about 40 min wall).
- The soak stall (bots standing in "powerup" with an unreachable crawler) is outside this section; flagged here only.
