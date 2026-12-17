# Crossroads | Part 1

## 1.1 Free two mine spawn pockets and verify round recovery

A stair landing and a rock surround blocked the shared spawn offset in Pump Hall and The Bottom. gen_map00_deep.gd now places the markers and dirt circles on open ground. From The Bottom the initial audit reached no destinations. It now reaches all 119.

The roster repair in 65a4f13da handles pooled bodies freed without a death event. smoke_round_recovery passed the stranded chase, out-of-bounds, last-group, debug and final-free checks. Try the console command `zombies` and let one survivor hide for 30 seconds. Recovery must leave the same living count.

## 1.2 Remove the isolated jet roof from the airfield bake

The temporary jet obstacle created a walkable roof with no physical support. gen_map00_airfield.gd filters only those raised footprint polygons. The baked map changes one polygon array. The [all-pairs run](part1_routes.json) rose from 10,948 of 11,160 to 11,067 of 11,067 across the two repairs. Removing the unsupported destination accounts for 93 fewer pairs. The audit checks path connectivity with doors open. Capsule sweep warnings are a separate diagnostic for corners and climbs.

465c05ba6 previously fixed approach links and boss clearance. smoke_field_rounds completed rounds 2 and 20 with 9 and 52 kills including extras, one completion each and Totenross killed. Test both hangar entries and hold the jet pad with a pursuing horde.

## 1.3 Verify runway supports, perimeter stops and reversing

The approach snow used to end at x = -475, exposing scenery below the horizon. d216a1f92 extended the snow and marked the west edge. smoke_runway_end returned no holes, zero boundary gaps, worst navigation offset 0.5 m, and a stop near x = -465.65 followed by a clean retreat on all five approaches. Inspect from the tarmac, then try walking backwards against the striped west barrier.

## 1.4 Verify exit clearance, climb cancellation and damage grace

The shared ladder and zipline code in bd8a6381e protects exits from overlapping attacks. Each enemy retains its attack timer. The player has 0.4 seconds between enemy hits. smoke_ladder_safety cleared two campers to 1.12 m, checked Jump, and verified immunity at 1.20 s and vulnerability at 1.30 s. In a group, try cancelling a climb and immediately climbing again.

## 1.5 Separate the air endurance test from the forced landing scenario

The old guns relied on paid crews and the open-air fight had no reliable limit. 0e9516d0e added manned stations and kept the landed gondola vulnerable. At round 14 after a flight, Hold Use takes over the hut gun. Track the lead cue, fire, then jump out. Four turrets, four engines and five gas cells lead to descent. Shoot the gondola in the air or finish it on the grass with its crew. The fallback begins descent at 240 seconds.

smoke_tv_station recorded 150 damage, one hit confirmation, correct host fire rate and restored camera. smoke_tv_landing shortened the trigger for testing, reached the ground at (-300, 2.5, 14), took 78 pistol hits and released round 14 exactly once. smoke_totenvogel --quick also passed an air kill and round release. The original endurance pilot spent about 100 of the 120 descent seconds going home for ammunition even with rockets and cannon rounds available. It circled the grounded target and failed the air-only test at 780 seconds. The pilot now finishes its attack if the last cells already have missiles inbound and it has supplies. No change to the live boss or aircraft.

The repeat passed in 544 simulated fight seconds on Easy with three sorties, two landings, nine passes and no crashes. The built-in part timers cleared one engine and one gas cell, the two assists allowed by the original check. The gondola was destroyed in flight. The jet upgrade was granted and the round ended with zero living, queued or held. Only this endurance test extends the airborne allowance to exercise the longer sequence. Normal play still starts forced descent at 240 seconds.

[Gun position and sight](flak_manual.png)

## 1.6 Verify nearby boss arrivals on both sides of the airfield gate

smoke_near_boss demonstrated clear, connected, out-of-view placements for Koloss (9.18 m in the taproom), Foreman (5.62 m) and Totenross (8.30 m). Disabling navigation rejected spawning. Try turning toward the approach and holding a ladder landing. Scripted and stationary bosses retain their authored starts. See 922371546 and enemies/near_spawn.gd.

### End-of-part checks

The second map audit with the expanded cellar reached all 11,160 pairs, and smoke_field_rounds finished both waves again. [Before airfield](../baseline/airfield.jpg) and [runway](../baseline/runway.jpg) are reference shots from the [initial four frame samples](../baseline/frames.json). The changed jet navigation is invisible. Repeat with tools_src/verify_crossroads.ps1. See [detailed player checks](../part1_playtest.md).

Repeat images from the next collision bake show [airfield](part1_airfield.jpg) and [24 active pursuers](part1_horde.jpg). This quick visual check skipped timing.
