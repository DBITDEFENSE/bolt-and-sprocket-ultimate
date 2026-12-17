# Crossroads | Part 2

## 2.1 Fit solid cover and clear the tower and bank approaches

The player could pass through stable troughs, crates and loose drums. The bank counter arrived after navigation was baked. The upper tower crate also overlapped the escape route. gen_map00.gd and gen_map00_rocket.gd now fit simple shapes to eleven props and cut the teller side of the counter out of both bakes. The crate moved clear of the zipline.

[Audit classification](../audit/CROSSROADS_COLLISION.md) and [measurements](part2_cover.json) cover 15,652 meshes. All 12 shot, player, zombie and navigation probes passed. All 2,879 sampled polygon centres had support, clear capsules and valid bounds. All 11,253 routes connected. smoke_tower_zip and the rendered tour with --audit passed. Try shooting past the mangers and climbing onto the tower. Sweep warnings at stair noses and scripted transitions are conservative. 430 visual candidates remain in the diagnostic output, including merged art, props conditionally hidden and interactions. No exhaustive guarantee for arbitrary movement or inaccessible scenery.
