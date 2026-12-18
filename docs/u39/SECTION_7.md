# One Front verification

## Reproducing the checks

Use a fully imported Godot 4.7.2 project. Launch the following from its root. Keep the engine and pack work in a separate checkout from a player session.

```powershell
& $g --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://gravelight/tests/unit -ginclude_subdirs -gexit
python tools/u39_smokes.py --godot $g
python tools/test_web_reels.py $g
```

The [joined smoke runner](../../tools/u39_smokes.py) records a summary under `.smoke_logs/front`. Each online scene starts its own second process. The Windows memory check leaves room for both peers. Use `--only front_online front_train_online` for a network subset. The complete Ethan preflight is a different run pinned to 79828d553. Do not combine those totals.

## Evidence

- [Scorecard](BAR.md) uses 28 rows. Keep the Inn and Kaltenbrunn available as classic starts.
- Compared the egg fixture with origin/master at 88a45bae9. All ten existing dictionary entries are identical. The only added key is bell_ritual.json. A fixture comparison alone does not prove live quest completion.
- [Section 6](SECTION_6.md) covers both start presets and 45 cabinet assets. The web setting on a headless round-25 game with two players in each district ended the sample at 12 and 12 of 24 walkers. The real split frame sample in [section 3](SECTION_3.md) missed budget. Neither result is a browser benchmark.
- The actual Web exporter copied an unassigned OGV file into a one-scene district pack before T-483. After the fix the web test exported a 1,464-byte district pack without the marker and a 1,552-byte bootstrap pack containing the marker. Twenty child presets inherited the old filter. The main pack retains its original reels.
- On the initial rendered escort return the pilot lost its aircraft after formation, but its parachute brought it to the right airport. This is a flight failure. The successful pilot and 315 damage from paid flak are independent checks.

## Long runs

See the [run command](../WORLD_LINKS.md#regression-checks). Tables show team downs, gross incoming Scrip, tick count and wall-time percentiles in milliseconds. These are headless fixed-step processes sharing this PC with other workloads. Do not infer display FPS or compare small timing differences.

- Initial joined [normal run](soak_before.csv) ended on 10. No invulnerability. The original build predates the cross-district errand guard.
- Initial joined [protected diagnostic](soak_before_protected.csv) recorded rounds 1 through 18. On 19 the three bots had bled out. At the five-minute diagnostic the protected scripted player was surrounded at (21.1, 0, 23.9) with 26 active enemies and another 38 pending. The boss and attackers had paths to that exact location. Stopped that stalled synthetic run. This was neither a completed wave nor a drift in the alive count.
- The [repeat ordinary run](soak_after.csv) reached 31 on the same seed with three veteran bots and the realistic scripted player. Rounds 1 through 30 totalled 89 transitions to downed and 757,397 gross Scrip. The end marker for 31 is excluded. The final wave recorded three downs, 10,465 gross Scrip and a 10.40 ms median tick (16.30 ms p95). This run predates the last networking changes. One successful seed does not predict general balance.
- For a separate stress pair replace `--scenario=player3 --player-kit=realistic` with `--scenario=botmode --bots=3 --god --player-kit=bots`. The player bot buys, changes weapons and helps teammates. No skipped waves. Protection applies to the local slot. Do not count those results as ordinary survival.

## Both quest paths

The first smoke_front_quests run uncovered two forms of cross-district interference. The camera looked under the Inn for the Heart and the original collapse code tried to cast an Inn spotlight to an OmniLight3D. The joined runner now uses the valley root, translates a private copy of the yard shot and isolates its grid just for each light operation. An independent shop decision also sent valley bots to the wrong breaker.

The repeat passed 20 checks and reported nine leaked objects at exit. Both radio combinations, parts, distinct altars, real Core and translated coordinates, collapse, skip, restored grid and both completion flags were checked in one match. Travel, kill signals and the holdout timer were staged. A complete combat playthrough of both quests is still unverified. The other three bells in the Inn ritual are independent of the four valley bells in this test.

## Escort regression

The original rendered flight hit a ridge on the western final. The bot also applied a patrol low-speed correction during landing and on a second trajectory it descended into the offices. After grading the approach and tuning escort descent independently, 13 flight and valley tests passed 174 assertions. Four replayed finals crossed the office at 15.3 m or higher and stopped between x=474 and x=485. The full joined sortie at 12 FPS in ridgeWingLowC touched down, stopped at (421.52, 0, 181.93) and returned to the apron. No crash, bailout, losses, bounds rescues or stderr.

## Guard and arrival checks

The first integrated GUT run exposed a duplicate mesh segment constant in the guarded viewmodel range and a source check still looking for a call inline in MapRoot. The mesh now uses its paired casing's segment count. The test requires the common reset before valley children mount and verifies its first instruction. Repeated the numeric guard, cold map power test and protected egg fixture together. All eight passed with 386 assertions.

The first train repeat made both journeys and passed the dismount checks but printed two engine path errors when a bot evaluated the next errand from the Salt Chapel. Reproduced the same error without the train. The nearest surfaces for cylinders 1 and 3 were two disconnected quads inside the gatehouse and on a shelf. The corrected repeat passed 23 checks with empty stderr, including the two door routes. A separate Cylinder2 errand timed out despite a valid navigation path. A successful pickup by a bot has not been verified there.

## Four-agent baseline and the Deep

[The four-agent run before the correction](soak_before_agents.csv) finished six rounds. On round seven the entire squad gathered at the Bottom. After both 300 and 360 seconds the director still had 24 living enemies and 18 queued. It had already relocated 32 bodies. Paths reached the destination on paper but walkers collected near (11, 0, 40) and (0, -10, 18). The links lacked the ladder axis and drop metadata, leaving enemies trying to walk through intact landing slabs.

After the change smoke_mine_solids passed 49 checks including 9 routes, 18 capsule and floor checks, 311 navigation polygon centres, 27 adjacent bay pairs and the cart detour. smoke_front_shafts watched three live actors use the correct link, enter the scripted drop, leave it on the floor below and close within two metres. The well took 406 ticks, the lift 278 and the winze 294. No rescue or forced relocation. The synthetic survivor was stationary and protected.

## A split after the last spawn

The first version shared new spawns and vacated a district when its last survivor left. If the party split after reaching the cap, a half with one remaining player could keep the entire living wave. The host now measures each surplus once per redistribution interval. The headless frontLate check passed the round 25 starting distribution, staged 16 walkers against one pair and eight against the other, then recovered 12 and 12 with all 24 still alive. A walker one metre from a player stayed put. The fixture advances the redistribution timer directly with the squad stationary. Nine objects were still live at shutdown.

## Valley batches and cabinet shadows

The room pass gathered occluders from shadow proxies. Only the parent district had proxies. Before the fix the joined build merged 864 batches into 224 depth meshes and had 105 wall occluders. The repeated headless walk counted 1,443 batches merged to 392, with 232 wall occluders. This proves the pass runs in both districts. It does not measure GPU cost. The cabinet check exercised 50 shadow children at the distance gate and again at point of sale. All 30 sales completed and 26 machines were initially unpowered. The asset manifest matched all 117 folders.

### Real-time split sample

Run perf_marks.tscn at 1920 x 1080 without fixed FPS, with VSync off and the following flags.

```text
-- --map=front_valley --split --round=25 --preset=low --seed=39 --hour=0 --breakdown --secs=12 --bots=3
```

| Offscreen RTX 5090 | Average FPS | 1% low | Draws | GPU ms | Render CPU ms | Physics ms | Path ms | Final walkers Inn / mine |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| valleyOld | 15.2 | 12.4 | 3819 | 5.05 | 10.25 | 20.55 | 0.12 | 10 / 12 |
| valleyBatch | 19.2 | 12.8 | 1400 | 2.04 | 7.29 | 16.50 | 0.10 | 12 / 12 |

Both runs kept two players per district. These are real-time staged hordes sharing the machine with the long tests. The runs advanced 3.94 and 3.12 physics steps per frame respectively. Draw submissions and GPU time declined, but the wall times are too slow for the target and the workloads were not identical. Vulkan printed two light unpairing errors during teardown on both runs.

## Joined smoke inventory

The live39 sweep returned a passing result in all 19 original scenes. It covered three bell guardians, both armour encounters and war activity, the bomber, railway, bot, road, strip, district split, fighter, perk layout, cabinets, the four two-peer trips and the escort landing. The repeat of the train cleared the original two navigation errors. The headless fighter also logged four null material messages in the dummy renderer. All four network cases reached the destination or mirrored the correct split. A fighter packet reached 1,564 bytes and a bomber packet 1,440 on a 1,392-byte path. The host accepted 54 remote turret shots. Separate scenes cover the two joined quests, three shafts and the Play shortcuts.

### Fixed camera repeat

The 1080p Low fixture frontSplitP confirmed that the camera is on the player occlusion path. It passed the resident batch checks, shoulder-to-shoulder exclusion and the live 16/8 to 12/12 test.

| View | Median ms | p95 ms | Draw calls |
| --- | ---: | ---: | ---: |
| Minehead | 10.97 | 12.71 | 650 |
| Inn | 14.86 | 16.80 | 1320 |
| Switching yard | 17.10 | 20.45 | 1220 |
| R25 split | 22.97 | 37.71 | 661 |

The [earlier split view](SECTION_3.md) recorded 23.15 ms median, 37.82 ms p95 and 942 draws. The similar wall times show why draw calls alone cannot establish a frame rate gain. The two cameras have different occlusion policies. The live39 escort landed at (471.44, 0, 179.64) with 74 health, no bailout or lost aircraft.

## Network follow-up

The first repeat with the smaller state envelope passed the split match, fighter, passenger gunnery and underground rail between two local processes. None of the four host logs repeated the oversized packet warnings. Seven ObjectDB instances were left alive on each host exit. GUT passed 66/66 network, snapshot and lobby cases with 970 assertions. A separate late-entry test loads the map twice on the guest, with a deliberate drop between visits.

## Late-round bot investigation

The [protected four-agent repeat](soak_after_agents.csv) passed the previous round-seven blockage. By 660 seconds into round 24 all three teammates were out. The invulnerable lead was still moving with 24 active and 10 queued. Enemies could reach and attack it. The diagnostic hit its 150-game-minute limit on 24. The final sampled wave had 9 alive and 0 queued at 2,520 seconds. The last CSV row is partial. Across the run there were 46 downs and 449,776 gross Scrip. Round 24 alone took 154,465 ticks, with a median of 10.08 ms and a p95 of 16.19 ms. The runner's PASS confirms that it logged the run. Only the ordinary run completed the round-30 target. The engine reported one freed target in the melee scan and navigation polygon warnings. The regression now frees targets between perception and action and verifies that nearby counts, threat and melee exclude them. The focused bot and networking run passed 80/80 tests with 1,309 assertions.

## Earlier smoke coverage

The [209-scene preflight](REGRESSIONS.md) had 180 direct passes. All 29 exceptions returned passing results in follow-up runs, including a new full rocket intercept. The final Jakub repeat completed GIVE, NOT YET and CARRY. The full map-detail repeat passed 125 checks. The full list has not been rerun on a single final commit.

## Mid-match entry and reconnect

The host previously lost the returning guest shortly after restoring its body. Shortening ENet timeouts immediately after a blocking load was unsafe. The second visit now waits out the configurable six-second drain, then moves to another mine spawn. In seatVisitH the host saw seat 2 connect, drop and return. It received the new position (197, 0, 179.7) after the client checked round 14, the mine gate, Scrip, the drop flag and the assigned body. Seven ObjectDB instances remained at exit. Earlier native failures had no symbolized stack, so this test cannot rule out every driver or allocator issue.

## Navigation baseline

The first integrated unit run flagged the two old navigation fingerprints in test_map00_art. Comparing a643a16bc against its parent showed 5, 6 and 5 vertex moves across the well meshes. All 2,078, 1,923 and 2,083 polygon index lists are identical. No duplicate points or flipped polygon areas appeared in any of the three regions. The shop walk used all 42 targets. The updated map art and egg guard checks passed all 13 tests with 652 assertions. A separate integrated run passed all 100 tests covering locomotion, bots, the egg guard, online state and snapshots.

## Merged checkout and live pacing

The off-screen launcher path on master f2ad7d82f drew its posed menu in 5.52 seconds from menu setup. Six ObjectDB instances remained at exit. The release-seat repeat also passed after a second connection and real inbound movement. The host reported seven leaked instances.

These measurements used a single 1920 x 1080 Vulkan view from Kaltenbrunn on an RTX 5090, two players per district, the low preset, midnight, seed 39, three bots and round 25. Other headless tests were running. Different workloads prevent direct comparisons.

| Workload | Mean FPS | 1% low | Worst frame | Zombies at end, Inn / valley |
| --- | ---: | ---: | ---: | ---: |
| 12 s fixed horde with breakdown | 41.4 | 16.9 | 69.1 ms | 12 / 12 |
| 20 s live wave with the Sherman | 38.8 | 16.2 | 82.1 ms | 16 / 12 |
| Same live command after the long soak and other smokes ended | 73.0 | 26.4 | 82.1 ms | 16 / 12 |

The live run used the previous perf_marks command with --live --secs=20 and no --breakdown. Two light unpairing errors and one object leak appeared at shutdown. The repeat on 10bc845ff had just the full unit process alongside it. It exceeded 60 on average and missed the frame pacing target. Do not attribute that difference to the idle guard. In the repeat Peg reported Cylinder2 and Cylinder3 unreachable in the forced split. Check the valley gramophone quest with gates opened during a normal playthrough. Browser play, real min-spec hardware and an Internet lobby remain unmeasured.

A separate --probe --breakdown run advanced the dormant heavy before model selection. After T-513 the same input recorded 287 frames and 720 physics steps without script errors. The profile attributed 3.502 ms per physics tick to three bot brains and 1.645 ms to 32 zombie nodes. The latter also used 1.345 ms per rendered frame. The 238 flickering lights took 0.522 ms per rendered frame. These timings include profiler overhead. The two armour suites passed four tests with 104 assertions. The encounter smoke passed crossfire, movement, Sherman penetration, a single payout and teardown.

## Release test record

Godot 4.7.2 and GUT 9.6.1 on the main checkout at f2ad7d82f completed all 403 scripts, 4,038 tests and 187,433 assertions with zero failing tests in 1,005 seconds. The map fingerprint regression passed. The headless run reported 24 warnings, 834 deprecated calls, 14,751 orphans, two null material messages and renderer resource leaks at teardown. These counts came from the test process. They do not measure in-match memory growth.

The only subsequent runtime change was T-513, covered separately by the idle-state regression, armour smoke, instrumented split and live repeat. The licence manifest matched all 117 folders. The launcher suite passed 7/7 and ffmpeg decoded both full 24-second exports. The full game trailer is launcher/media/merge/T-490.mp4.
