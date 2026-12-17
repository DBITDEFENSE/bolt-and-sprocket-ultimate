# Crossroads | Part 3

## 3.1 Survey the galleries and select a two-route rebuild

[Preconstruction survey](../DEEP_SURVEY.md) and [all 26 rooms](../deep_existing.svg). The original [drifts](part2_tunnels.jpg), [pump](../baseline/pump.jpg) and [sidings](../baseline/sidings.jpg) have a flat 3.15 m profile. The existing five ladder links and 175 checks passed smoke_u36_deep. The map test in Part 2 covered the same unmodified galleries and 94 spawn markers. A separate local backup of map00.tscn, inn_deep, gen_map00_deep, deep_workshop and deep_passage is in .smoke_logs/pre_rail_7e842dfc5. The source snapshot is 7e842dfc5.

## 3.2 Connect the twin galleries, ore shuttle and four gated shafts

Opened the full south wall of Rope Well and moved its plaque to the east. Twin galleries run from x −69 to +100 m. Five north-south routes connect a 6 m main aisle to an ore line. Two inclined paths feed a shared working floor at −13.85 m. The service shaft connects to Dynamo after its regular paid gate opens. Pull the boards off from the cellar side. The three surface hatches honor their respective gates, cost 750 Scrip from above and stay open for the team. Their solid covers support non-riders. A short screen of dust masks travel through the snow slab. Existing shaft-side bot logic now considers the new routes. The map draws both aisles.

Use the terminal for a 250 Scrip ride. The 161 m trip takes nine seconds with a 20-second cooldown. Call the empty car back free. Cost, timing and independent switches for the route and cart are under rail in crossroads.json. A motorcycle fits the width but cannot descend a shaft. The existing guns, ammo, perk, power cutoffs, nine dig sites and bell quest remain available. Eight new local rises support pursuit.

**Code** includes crossroads_line, gen_map00_deep, deep_workshop, inn_deep, deep_passage, gallery_hatches, bot_crossroads, rail_cart, the late-join hook in net_match and the three smoke_rail scenes. The cart passed 17 checks, including a real interaction probe, both rides, recall and downing. The exits passed 63 checks including locked and unlocked states, player and bot climbs and discovery from Dynamo. A dummy-renderer mesh RID warning during crew preloading is separate from the assertions. Peer reconnect still warrants a two-PC check.

The first test exposed unwalkable cart parking and rays on exact floor seams. Both berths are now cut from the walk mesh, and the coplanar collision edges overlap without overlapping the visible faces. See the [bridge](blockout_headframe.jpg), [lower deck](blockout_trestle.jpg) and [west crossing](blockout_sump.jpg) before dressing.

A continuous collider now carries the Well floor across the threshold. The final unadorned [tour and map audit](blockout.json) reached all 14,688 routes. All 24 attackers made it to melee within 8.10 s, six from each direction. No fall or rescue teleport. Both ramps connected both ways. The full wave ended at zero. The structure is ready for the art pass.
