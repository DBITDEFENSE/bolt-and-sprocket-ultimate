# T-370: the soaks (UPDATE 27 section 10)

Branch `u27-10-soaks`, merged with `u27-lead` at 00ac9701 (merge fb7961c4) before the flight soak. Tools: `tools_src/ai_soak.gd` (`--takedowns=on|off`, kills by kind), `gravelight/tools_src/flight_soak.gd`, `gravelight/tools_src/perf_u27.gd`; `smoke_jet_weapons` and `smoke_v2_intercept` are seeded. Logs are in `.smoke_logs/t370/` (git-ignored).

## 1. Takedown balance soak (bots only, headless, seeded)

`ai_soak --scenario=bots3 --ee=off --takedowns=off|on`, Map 0 and Kaltenbrunn, 6 runs each (seeds 1..3 and 4..6 as two parallel processes), **capped at round 12** (not 25: one run to round 20 took about 35 minutes for 11 rounds, so 24 runs to 25 would be most of a day; the table says rounds reached, a wipe ends a run early). Takedowns off is BEFORE, on is AFTER (u27-lead).

| map | takedowns | runs | rounds (mean) | wipes | downs per round | Scrip per round | shot | melee | takedown | takedowns per round | longest chain | takedown share of kills |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Crossroads Inn | off | 6 | 11.5 | 2 | 0.252 | 7504 | 397 | 16 | 0 | 0 | 0 | 0 % |
| Crossroads Inn | on | 6 | 12.2 | 1 | 0.217 | 7824 | 410 | 10 | 12.3 | 1.01 | 2 | 2.9 % |
| Kaltenbrunn | off | 6 | 12.2 | 1 | 0.070 | 6952 | 453 | 5 | 0 | 0 | 0 | 0 % |
| Kaltenbrunn | on | 6 | 12.5 | 1 | 0.095 | 7611 | 480 | 6 | 11.2 | 0.92 | 2 | 2.2 % |

Kill counts are per run means. Each map has 1 or 2 runs per mode that stalled to the 150 game-minute cap at round 9 to 12 (BEFORE: Map 0 once, Kaltenbrunn once; AFTER: Kaltenbrunn twice). Stalls exist with takedowns off, so they are not the feature; with the stalls left out the picture is the same (Map 0 off 12.0 rounds, 0.280 downs, 7749 Scrip; Kaltenbrunn on 12.8 rounds, 0.103 downs, 7497 Scrip).

Against the targets: rounds within 10 %: yes (+6 %, +2 %). Scrip per round within 10 %: yes (+4 %, +9.5 %; +6.6 % without stalls). Downs per round not lower by more than 15 %: Map 0 is 14 % lower (0.252 to 0.217, from 2 versus 1 wipes in 6 runs: inside the noise of 6 seeds), Kaltenbrunn is higher. Takedown kills under a quarter: 2 to 3 %. **No tuning was needed, `takedowns.json` is unchanged.** What gates the bots (`BotActions.may_takedown`): a bot, bots on, chain under `chain_max` (2: the longest chain is 2 on every run), no boss, and at most one other zombie within 5 m. Hence about one takedown per round per team: bots take them, but rarely.

## 2. Flight soak (Easy, ten seeded sorties)

Pilot: the flight_soak copy of the T-368b novice (lag 0.35 s, wander 1.5 degrees, fires inside 3 degrees of the lead marker), flying Easy with `JetTestPilot`. Measured at `u27-lead` 00ac9701 (merged fb7961c4). Sequence: take off, hunt 90 s, two bombs on a marked target (the bomb sight's point, tolerance 15 m), a forced `v2 launch` on the table's clock with a shortened count, then land (odd sorties by pointing, even sorties with auto-land). The soak starts from runway 27, the only approach end inside the bounds.

| # | landing | took off | demons killed | demon hit rate | bombs within 15 m | rocket | landed, no wreck | airframe | end | gear above 300 km/h |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | point | yes | 1 | 5% (1/22) | 0 of 0 | never lined up (no launch) | no | 96 | crashed (-163, 33, 1150) 0 m up, 48 m/s, sink 11.5, phase AIR, t 224 s | 0 |
| 2 | auto | yes | 1 | 1% (1/71) | 0 of 0 | got away (window 12 s) | yes | 100 | landed | 0 |
| 3 | point | yes | 3 | 5% (3/61) | 0 of 0 | launched, never lifted in time | yes | 100 | landed | 0 |
| 4 | auto | yes | 5 | 4% (5/130) | 2 of 2 | got away (window 12 s) | yes | 100 | landed | 0 |
| 5 | point | yes | 2 | 1% (2/148) | 1 of 1 | launched, never lifted in time | yes | 94 | landed | 0 |
| 6 | auto | yes | 4 | 3% (4/150) | 2 of 2 | got away (window 12 s) | yes | 100 | landed | 0 |
| 7 | point | yes | 2 | 2% (2/114) | 0 of 0 | launched, never lifted in time | no | 90 | crashed (-460, 0, 69) 0 m up, 46 m/s, sink 2.6, phase AIR, t 269 s | 0 |
| 8 | auto | yes | 2 | 4% (2/46) | 0 of 0 | launched, never lifted in time | yes | 100 | landed | 0 |
| 9 | point | yes | 2 | 2% (2/90) | 1 of 1 | launched, never lifted in time | yes | 99 | landed | 0 |
| 10 | auto | yes | 2 | 2% (2/132) | 1 of 1 | launched, never lifted in time | no | 100 | crashed (-537, 2, 65) 0 m up, 41 m/s, sink 3.5, phase AIR, t 251 s | 0 |
| total | | 10 of 10 | 24 | 2.5% (24/964) | 7 of 7 | 0 of 10 shot down | 7 of 10 | 98 mean | | 0 |

Gear down above 300 km/h: 0 (counted every sortie). The three crashes were all in the AIR phase on the final: two with auto-land ("landed 7 of 10"), one pointed. Reading: the rocket was never shot down (the scripted pilot does not catch it in the 12 s climb; five times the pilot never lined up before the launch lifted); bombs were released in 5 of 10 sorties only (7 of 7 dropped bombs within 15 m), the rest never started the bomb run in time.

BEFORE (a proxy, said plainly): there is no way to bring the old runway and the old demon code back at run time. The nearest thing in the tree is Direct with `--old-demons` (hit radius 2.4, evade 1.4 s, gap 18 s, alive cap 8), 5 sorties, run at 62c5c539 before the last two merges:

| # | landing | took off | demons killed | demon hit rate | bombs within 15 m | rocket | landed, no wreck | airframe | end | gear above 300 km/h |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | point | yes | 2 | 2% (6/251) | 1 of 1 | never lined up (no launch) | no | 96 | crashed (-946, 36, 1306) 1 m up, 46 m/s, sink 22.2, phase AIR, t 258 s | 0 |
| 2 | auto | yes | 1 | 2% (3/174) | 0 of 0 | - | no | 96 | crashed (183, 23, 279) 0 m up, 39 m/s, sink 5.9, phase AIR, t 196 s | 0 |
| 3 | point | yes | 1 | 12% (3/25) | 2 of 2 | launched, never lifted in time | yes | 81 | landed | 0 |
| 4 | auto | yes | 0 | 0% (0/13) | 0 of 0 | - | no | 60 | crashed (426, 27, 763) 0 m up, 39 m/s, sink 4.2, phase AIR, t 190 s | 0 |
| 5 | point | yes | 0 | 0% (0/52) | 0 of 0 | - | no | 92 | crashed (1091, 13, 337) 0 m up, 37 m/s, sink 8.8, phase AIR, t 182 s | 0 |
| total | | 5 of 5 | 4 | 2.3% (12/515) | 3 of 3 | 0 of 5 shot down | 1 of 5 | 85 mean | | 0 |

Those five sorties are not comparable with Easy (a harder level; a pilot flying it by hand), so use them only for the demons' old hit rate (2.3 %): Easy now kills 24 demons in ten sorties at a 2.5 % hit rate with a novice, as against 0 to 2 before in T-363, T-364 and T-368's notes. An earlier Easy run (62c5c539) had 20 kills, 1.9 %, 8 of 10 landed, 0 shot-down rockets.

## 3. Performance

Headless tick cost, `--fixed-fps 60` (every frame one physics tick plus one process step, no renderer), 30 s windows, Map 0 at round 15 with 24 zombies. A headless run does not read the render settings, so low and web give the same simulation cost; both preset labels were run to show it. Budget 16.7 ms (60 FPS), min spec 20 ms.

| scene | preset | window | average ms | p95 | worst | over 16.7 ms | verdict |
|---|---|---|---|---|---|---|---|
| takedown chain (5 zombies lined up, 33 links), round-15 crowd | low | baseline | 6.52 | 8.46 | 17.5 | 1 | |
| | low | takedowns | 5.42 | 7.95 | 22.8 | 3 of 1801 | pass (average), 2 frames over 20 ms |
| | web | baseline | 6.44 | 8.53 | 18.5 | 1 | |
| | web | takedowns | 5.54 | 8.22 | 25.0 | 6 of 1801 | pass (average), 2 frames over 20 ms |
| four Irrlicht plus a Hagel salvo, trails on, jet in the air | low | baseline | 18.24 | 23.59 | 33.6 | 1184 | already over before the missiles |
| | low | missiles | 18.68 | 24.27 | 31.8 | 1343 | +0.44 ms: **fail against 16.7, 20 ms miss** |
| | web | baseline | 18.16 | 23.58 | 35.9 | 1183 | |
| | web | missiles | 19.07 | 24.63 | 43.3 | 1432 | +0.9 ms: **fail against 16.7** |
| airship (T-369) | | | | | | | not merged into this branch when measured: no number |

The takedowns cost nothing measurable (their window ran lower than the baseline: the crowd had thinned). The missile scene's baseline is the cost: about 18 ms with a jet flying over Map 0 and a round-15 crowd, which is the airframe, terrain and crowd, not the missiles (they add 0.4 to 0.9 ms). Nothing in either scene was plain waste found by reading the code (no per-frame allocation or unpooled spawn that I could point to), so nothing was changed. The takedown stager counted chain links but never saw the chain-ended signal (`chains` stays 0 in its output); links (33 per window) are the cost that matters.

Rendered runs: not done (the windowed runs need the owner's PC; headless was the approved form here).

Web build: `tools/build_web.sh` runs here (it needs about 20 minutes; the first run at a 570 s limit was cut off at the last pack). Output `build/web`: wasm 37.7 MB, main pack 520.7 MB, all 18 packs 3300.7 MB, first match on a map about 2.8 GB (menu plus 11 game packs plus the map). Not deployed. Whether it starts headless: not tested (a browser export has no headless run; it needs a browser).

## 4. `smoke_v2_intercept` (the lead's second ask)

Cause, found by running it eight at a time with eight seeds (3 of 8 failed before the fix, 0 of 8 after):
- "and no Scrip for the kill": no tonic pays Scrip on the award (`PerkManager.grant` and the medal pay none; the check was also confirmed for Second Wind, Rocket Man and Twin Barrel by forcing each). The Scrip came from a zombie the director slipped in around the round's start under load, killed after the smoke's first `kill_all`; it paid its 10..25. The baseline is now taken after boarding with the strays cleared, and the check also reads the award's own `scrip` field (0). Not a finding for the lead.
- "the cloud lifts with the round" and "and is gone": the round could not end with 2 to 4 zombies alive and the director held (the same strays), so no wait was long enough. The wait was already game time (physics frames), not wall time. Fixed: `_release()` clears the strays and zeroes `to_spawn` before each release, and the wait clears late arrivals.
- Seeded: `seed()`, `PerkManager.award_rng`, `magpie_rng` from `--seed=N` (default 370); `--tonic=<id>` forces a tonic.

## Numbers changed

None in game data. `takedowns.json` is untouched (the targets were met). Changed: tools only, and the two smokes.

## What I could not measure

- The takedown soak ran to round 12, not 25, with 6 runs a cell; a few runs stalled (see the section 1 note).
- The flight soak: the scripted pilot is a novice with a mouse-aim copy of the probe; its bombing and its rocket interception are poor (the rocket was never shot down), so those columns say the pilot, not the game. No genuine BEFORE for the old runway and old demons.
- The airship's cost; rendered frame times; whether the web build starts.
