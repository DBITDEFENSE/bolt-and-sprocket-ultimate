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
