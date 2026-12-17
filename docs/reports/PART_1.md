# Crossroads | Part 1

## 1.1 Free two mine spawn pockets and verify round recovery

A stair landing and a rock surround blocked the shared spawn offset in Pump Hall and The Bottom. gen_map00_deep.gd now places the markers and dirt circles on open ground. From The Bottom the initial audit reached no destinations. It now reaches all 119.

The roster repair in 65a4f13da handles pooled bodies freed without a death event. smoke_round_recovery passed the stranded chase, out-of-bounds, last-group, debug and final-free checks. Try the console command `zombies` and let one survivor hide for 30 seconds. Recovery must leave the same living count.
