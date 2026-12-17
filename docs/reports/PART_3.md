# Crossroads | Part 3

## 3.1 Survey the galleries and select a two-route rebuild

[Preconstruction survey](../DEEP_SURVEY.md) and [all 26 rooms](../deep_existing.svg). The original [drifts](part2_tunnels.jpg), [pump](../baseline/pump.jpg) and [sidings](../baseline/sidings.jpg) have a flat 3.15 m profile. The existing five ladder links and 175 checks passed smoke_u36_deep. The map test in Part 2 covered the same unmodified galleries and 94 spawn markers. A separate local backup of map00.tscn, inn_deep, gen_map00_deep, deep_workshop and deep_passage is in .smoke_logs/pre_rail_7e842dfc5. The source snapshot is 7e842dfc5.

## 3.2 Connect the twin galleries, ore shuttle and four gated shafts

Opened the full south wall of Rope Well and moved its plaque to the east. Twin galleries run from x −69 to +100 m. Five north-south routes connect a 6 m main aisle to an ore line. Two inclined paths feed a shared working floor at −13.85 m. The service shaft connects to Dynamo after its regular paid gate opens. Pull the boards off from the cellar side. The three surface hatches honor their respective gates, cost 750 Scrip from above and stay open for the team. Their solid covers support non-riders. A short screen of dust masks travel through the snow slab. Existing shaft-side bot logic now considers the new routes. The map draws both aisles.

Use the terminal for a 250 Scrip ride. The 161 m trip takes nine seconds with a 20-second cooldown. Call the empty car back free. Cost, timing and independent switches for the route and cart are under rail in crossroads.json. A motorcycle fits the width but cannot descend a shaft. The existing guns, ammo, perk, power cutoffs, nine dig sites and bell quest remain available. Eight new local rises support pursuit.

**Code** includes crossroads_line, gen_map00_deep, deep_workshop, inn_deep, deep_passage, gallery_hatches, bot_crossroads, rail_cart, the late-join hook in net_match and the three smoke_rail scenes. The cart passed 17 checks, including a real interaction probe, both rides, recall and downing. The exits passed 63 checks including locked and unlocked states, player and bot climbs and discovery from Dynamo. A dummy-renderer mesh RID warning during crew preloading is separate from the assertions. Peer reconnect still warrants a two-PC check.

The first test exposed unwalkable cart parking and rays on exact floor seams. Both berths are now cut from the walk mesh, and the coplanar collision edges overlap without overlapping the visible faces. See the [bridge](blockout_headframe.jpg), [lower deck](blockout_trestle.jpg) and [west crossing](blockout_sump.jpg) before dressing.

A continuous collider now carries the Well floor across the threshold. The final unadorned [tour and map audit](blockout.json) reached all 14,688 routes. All 24 attackers made it to melee within 8.10 s, six from each direction. No fall or rescue teleport. Both ramps connected both ways. The full wave ended at zero. The structure is ready for the art pass.

## 3.3 Dress Shaft III, add a working cage and fit the ore train

The three new rooms replace a single repeated tunnel profile. The 32 × 28 m headframe has 8.4 m clearance on the main deck and 12.25 m to the winch floor. Timber trusses, a bridge, cable drums, a free working cage and two inclined exits give the upper and lower decks different silhouettes. Machines and trestle piers have matching navigation cutouts. The Sump has grated intakes and a shallow brine channel. Bunker B07 has blast portals, a control post and an observation slit. Tuned the local fog in data/look/map00_crossroads.json so a player can see the far crossing.

| Area | Structure | Dressed |
|---|---|---|
| Shaft III | [North approach](blockout_headframe.jpg) | [Headframe](hall_headframe.jpg) |
| Bridge | [Lower level](blockout_trestle.jpg) | [Cross-braces](hall_trestle.jpg) · [lift](hall_winder.jpg) · [drum](hall_winch.jpg) |
| Sump | [West](blockout_sump.jpg) | [Flooded floor](hall_sump.jpg) |
| Bunker | [East](blockout_shelter.jpg) | [B07](hall_shelter.jpg) |
| Ore line | [Track](blockout_ore_line.jpg) | [Station](hall_cart_dock.jpg) · [Rider](cart_passenger.png) |

Code in headframe.gd, haul_lift.gd, gallery_branches.gd, rail_cart_art.gd, rail_cart.gd and crossroads_line.gd. All 24 cage checks and 26 cart checks with captures passed. Check the control lights, ride both ways, call the empty cage and down a rider near each landing. Ordinary travel remains available by ramp.

All 24 runners reached attack windup in 8.48 s after dressing. [Repeated audit](hall_audit.json) passed 14,688 routes and 3,102 floor probes. The first pass found two polygons inside the buffers. Removed them from navigation. The second station capture confirmed overhead light on the lever. The first rendered startup after adding the geometry exited early. Both the two-worker recovery and subsequent normal Vulkan runs completed.

## 3.4 Widen both drifts and mark shaft and rail destinations

Widened the two drifts to 6 m structural width and a 4 m clear lane. Ends meet the room wall at 4 m and internal navigation now shares the full edge. The Bellwether and FG42 moved with the walls. The original charge seals retain their 3.04 m openings. The secret Dynamo hatch remains a short 2 m doorway in the existing paid room. All regular side routes in the new galleries are wider. See [Salt Drift](route_salt_bore.jpg), [Well Drift](route_well_bore.jpg), [enamel signs](route_markers.jpg) and [numbered airfield cover](route_air_hatch.jpg). Look for disturbed earth and boards at the eight new rises.

Changed gen_map00_deep, deep_detail, gallery_signs, inn_deep, map00.json and associated fixtures. smoke_u36_deep checked both edges at ±1.95 m, the full walking volume and both gun boards. smoke_mine_solids found 309 clear polygon centers, 27 traversable joins and a real zombie walking around the ore cart. The co-op bot test descended, climbed out and returned both teammates to the surface with zero teleports. Follow them through the widened mouths, then look for the four access codes.

The [final audit](route_audit.json) removed unsupported waypoint reports on the shared edges by extending collision skins 3 cm. All 14,688 route pairs connected. Both tunnel stock tests passed with 71 assertions.

## 3.5 Record the as-built galleries and repeat the bridge wave and F6 run

[As-built plan](../deep_built.svg). The three designs and scoring landed at e21bc75d3. 5e903f537 contains the collision blockout and the first passing 24-enemy wave. 221beb9a1 added the trestles, cage, machinery, sump and bunker after verification. 0bb6b2396 widened the original runs. The final 24-body chase reached all four approaches in 8.07 s without rescue or falls, dealt six hits and cleared the wave. The F6 bot collected all five parts, powered the field, completed the Ho 229, descended, earned five echoes, claimed Totenglocke and returned by all three shafts without teleporting.

Use tools_src/verify_crossroads.ps1 -Deep to include the older mine, both vehicles and the new entries. The runner now requires the rendered result and rejects occupied floor probes. The last geometry check is [here](route_audit.json).

## 3.6 Give the large galleries distinct acoustics and lit air

Added a private acoustic zone to crossroads_line.gd, vo_room_acoustics.gd and vo_rooms.json. The working floor and both crossings have later reflections than the old mine. Nearby unobstructed creatures reach the reflection bus up to 18 m away. Closed stone still muffles them. The game still scores these as GALLERIES. inn_deep.gd and crossroads.json control the mine ambience, [overhead shafts](air_trestle.jpg), dust, steam and [drips](air_sump.jpg). Low effects and motion preferences suppress particle and lamp motion.

The bridge and rendered 14,688-route tests passed. 24 audio tests passed 763 assertions including real cues, bus routing, distance and off switches. Muted automated runs cannot judge the final mix. Fire by the pump, then on the bridge. Listen for a longer tail and compare the footsteps of a zombie behind stone with one approaching directly.

## 3.7 Clear the mine lift approaches and benchmark the occupied hub

Cut the old lift frame from the walking polygons. Moved the climb links forward of the rungs in inn_deep and put full-height wall occluders in crossroads_line. Config under rail in crossroads.json. The walk sweeps reported no remaining regular-zombie clips against TheDeep. The [map audit](part3_after.json) reached all 14,688 pairs with no unsupported, occupied or out-of-bounds polygon centers among 3,088. Large merged meshes, conditional geometry and interactables still appear among 545 manual-review candidates. A route connection does not prove every capsule can sweep every corner. The mine smoke passed the live cart detour and all 27 bay joins.

[Final timings](part3_frames.json) at 720p Ultra, Vulkan on RTX 5090, were 84.6 FPS in the inn, 270.6 on the airfield, 116.9 in original tunnels, 100.8 for the surface horde, 261.2 in the [empty hub](part3_headframe.jpg) and 108.5 on the [bridge with 24 attackers](part3_hub_horde.jpg). The hub p95 was 10.32 ms and maximum 12.71 ms in the 120-frame sample. Both field waves passed.

### Two-player checklist

- Pay at a shaft, let the other player return and confirm the surface gate is still respected.
- Run a figure eight with a horde using the Sump and B07. Call the lift from below. Check the regular exit, the winch stairs and a down mid-ride.
- Open Dynamo normally, find its boards and retrace the service route. Check the original machine and the Bell quest.
- Ride the shuttle in both directions, check both balances and try a reconnect mid-ride. Compare the echo on the bridge with the old Well Drift.
