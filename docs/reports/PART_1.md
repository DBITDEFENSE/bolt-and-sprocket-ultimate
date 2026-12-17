# Crossroads | Part 1

## 1.1 Free two mine spawn pockets and verify round recovery

A stair landing and a rock surround blocked the shared spawn offset in Pump Hall and The Bottom. gen_map00_deep.gd now places the markers and dirt circles on open ground. From The Bottom the initial audit reached no destinations. It now reaches all 119.

The roster repair in 65a4f13da handles pooled bodies freed without a death event. smoke_round_recovery passed the stranded chase, out-of-bounds, last-group, debug and final-free checks. Try the console command `zombies` and let one survivor hide for 30 seconds. Recovery must leave the same living count.

## 1.2 Remove the isolated jet roof from the airfield bake

The temporary jet obstacle created a walkable roof with no physical support. gen_map00_airfield.gd filters only those raised footprint polygons. The baked map changes one polygon array. The [all-pairs run](part1_routes.json) rose from 10,948 of 11,160 to 11,067 of 11,067 across the two repairs. Removing the unsupported destination accounts for 93 fewer pairs. The audit checks path connectivity with doors open. Capsule sweep warnings are a separate diagnostic for corners and climbs.

465c05ba6 previously fixed approach links and boss clearance. smoke_field_rounds completed rounds 2 and 20 with 9 and 52 kills including extras, one completion each and Totenross killed. Test both hangar entries and hold the jet pad with a pursuing horde.
