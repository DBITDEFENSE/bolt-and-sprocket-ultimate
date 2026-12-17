# Crossroads | Part 2

## 2.1 Fit solid cover and clear the tower and bank approaches

The player could pass through stable troughs, crates and loose drums. The bank counter arrived after navigation was baked. The upper tower crate also overlapped the escape route. gen_map00.gd and gen_map00_rocket.gd now fit simple shapes to eleven props and cut the teller side of the counter out of both bakes. The crate moved clear of the zipline.

[Audit classification](../audit/CROSSROADS_COLLISION.md) and [measurements](part2_cover.json) cover 15,652 meshes. All 12 shot, player, zombie and navigation probes passed. All 2,879 sampled polygon centres had support, clear capsules and valid bounds. All 11,253 routes connected. smoke_tower_zip and the rendered tour with --audit passed. Try shooting past the mangers and climbing onto the tower. Sweep warnings at stair noses and scripted transitions are conservative. 430 visual candidates remain in the diagnostic output, including merged art, props conditionally hidden and interactions. No exhaustive guarantee for arbitrary movement or inaccessible scenery.

The final [live replay](walker_replay.json) resolved all 45 ordinary walker sweep warnings by exercising movement across each flagged section. No rescue or target attack was available. See the [final breakdown](../audit/CROSSROADS_COLLISION.md) for limits and reproduction.

## 2.2 Open a second Hangar Two exit and supply the control hut

Replaced a 1.6 m choke with two 2.6 m clear openings at x -113.6 and -106.0. One powered 1,000 purchase opens both. Updated the hangar shell and trim, lights, collision and bake. The runtime list in map00.json adds a rifle on the east approach to the hut. See [routes, prices and travel times](../audit/FLOW.md).

smoke_hangar_doors passed both player crossings and Ganger and Foreman pursuit through each opening. The --flow tour bought and refilled the FG 42 for 2,250, and --audit connected 11,253 pairs. [Hangar](hangar_pair.jpg) and [hut](hut_rack.jpg) show the changes during the forced-open sweep. The alternate surface returns depend on the Part 3 extension.

## 2.3 Give the apron and launch clearing distinct night silhouettes and sound

crossroads_markers.gd adds a cold signal mast to the existing control hut and red lifting gantry behind the launch clearing. Grouped geometry has no individual light or shadow cost. The inn retains its lit timber balconies, sweeping searchlights and chimney. ZoneAmbience reads nine local beds and intermittent wind, relay, timber and metal accents from crossroads.json, over the existing war events.

The default Vulkan tour resolved all nine beds and completed 11,253 routes. Compare [before](../baseline/airfield.jpg) and [after](radio.jpg), then [look past the tanks](gantry.jpg). Walk through both gates, listen to the crossfades, then check each landmark from the track. The silent mixer verifies playback paths only.

## 2.4 Dress three field clearings with a fuel convoy and casualty station

Crossroads now has a fuel stop, a burnt scout car behind broken timbers and an abandoned stretcher station under shielded lamps. Earlier passes dressed the roadside, the rope well and the rocket trucks. The first [view](fuel_obscured.jpg) revealed the planted forest hiding the additions. nature_rows.gd filters only the three sightlines. The [bowser](fuel.jpg), [wreck](wreck.jpg) and [aid station](aid.jpg) are visible from the northern patrol route.

The second Vulkan capture passed all 11,253 path queries, bounds and cover checks. Inspect north from x -175, -291 and -412 on the field, then check the convoy does not block edge entries.

## 2.5 Mark field limits without obstructing the runway or zombie entries

Added distance-culled timber posts, wire and snow strips along the north, south and western field limits. The openings use the actual spawn coordinates. The final approach keeps low breakaway markers. The existing layered hills, clouds and mist hide the back of the playable terrain. The Vulkan tour checked 11,253 connected routes with no bounds violations. Compare [before](fuel.jpg) and [after](field_wire.jpg). Run the edge near the medical post and inspect the west approach from a low landing.

## 2.6 Keep the winter watch dark with readable entrances and pursuit lighting

DayCycle now eases through late evening and into predawn from round 1 through 30. The map profile controls moon angle and scattering, slightly stronger outdoor fill, colour grading and cooler cellar shadows. The existing weather, light flashes and quality-controlled volumetrics remain live. Pass -- --day-cycle to restore round-based daytime. The tour tested rounds 1, 7, 12, 19, 30 and 99 and the full route sweep. Inspect [the inn](watch_inn.jpg), [cistern](watch_tunnels.jpg) and [runway horde](watch_horde.jpg) at night.

[Timed Vulkan samples](watch_frames.json) include 74.3 FPS at the inn and 132.1 FPS with 24 live pursuers. The inn 95th percentile was 21.41 ms, above the target of 16.67 ms. The initial samples were Direct3D 12 so the two sets cannot establish a speedup.

## 2.7 Check human sightlines before spending a wave spawn

zombie_director.gd now draws from the weighted pool without replacement. It checks head and torso against each living human camera and sightline, including the widened fallback pool and final scatter position. When only a watched marker is left, it tries a nearby hidden approach before spending the spawn. Added a Hangar One service pit entry.

smoke_hidden_spawns passed 28 checks including 192 hidden selections in six views, a second observer, a downed observer, exposed scatter, and 13 of 13 hidden replacements. First replacement at 1.5 seconds. Round 4 ended at zero. The rendered audit connected 94 markers to 121 samples. Both field rounds also passed. Watch a window, then turn to face the other approach. Scripted encounters keep their own entrances.

## 2.8 Point the way to local destinations and prevent wasted digs

Mounted double-sided painted directions on existing road posts. [Yard sign](directions.jpg). The existing Mole Rat Rum prompt explains digging. Nine mounds renew every third round. The draw is 40% Scrip, 25% ammunition, 25% frag, 10% power-up with an extra chance for a Webley at Tunnel Rat III. A full gun now pays coins just like a full frag pouch. Perk, refill, duplicate ammo, grenade and regrowth checks passed. Updated the Deep test to count the additional surface rifle board after all seven passed facing and access.

Moved the shared depth-tested rim and fade settings into crossroads.json. smoke_objective_parts confirmed all five parts, the main gear from either wheel, a 2.5 m prompt, the apron hint, correct pickup and next objective. Route and fly-through checks passed. Try digging with full inventory, then collect the two wheel assemblies.

## 2.9 Cull Crossroads rooms and lamps and measure repeated horde replacement

Crossroads uses the existing shadow proxy geometry at every LOD. This run built 105 occluders from 4,592 triangles. 332 local lights now fade with distance on Ultra. Artist-specified fades and moving lamps keep their settings. The player camera still sees objectives. Other cameras keep their original behavior. Changes in world/occlusion_walls.gd, light_range.gd, maps/map_root.gd and crossroads.json.

[Alternating comparison](culling.json) held the view constant, switched both features off, on, on, off, and counted 120 frames per sample. At 1280×720 on the RTX 5090 using Vulkan Ultra, mean FPS went from 99 to 124 in the inn, 277 to 282 at the airfield, 122 to 150 in Dynamo and 118 to 119 in the tunnels. The tunnel draw count fell from 4,504 to 3,610. [Final map audit](part2_after.json) passed all 11,374 connections and 2,885 polygon probes. Repeat with tools_src/verify_crossroads.ps1 -Compare -Endurance.

| View | [Original FPS](../baseline/frames.json) | [Current FPS](part2_frames.json) | Current p95 frame |
|---|---:|---:|---:|
| [Inn](../baseline/inn.jpg) → [after](part2_inn.jpg) |47.1|89.8|18.41 ms|
| [Airfield](../baseline/airfield.jpg) → [after](part2_airfield.jpg) |91.5|287.2|4.28 ms|
| [Tunnels](../baseline/tunnels.jpg) → [after](part2_tunnels.jpg) |51.6|120.2|9.59 ms|
| [Horde](../baseline/horde.jpg) → [after](part2_horde.jpg) |57.3|131.7|8.57 ms|

The original capture used Direct3D 12 with concurrent work. Renderer, cache state and load changed. Only use the alternating figures to estimate the benefit. The Windows launcher now offers a single Safe mode retry for native startup crashes. It limits Godot to two workers until exit. All 49 launcher checks passed and the two worker counts were verified. Ordinary launches inherit their original environment.

In the [controlled endurance test](late29.json), the same 24 attackers averaged 120.5, 127.5, then 79 FPS after 88 kills. After a further 40 simulated seconds the next 24 averaged 82.7 FPS. All 32 returned between groups, with zero live ragdolls. Eight detached rigs account for the extra 184 nodes. Pickups, corpses and target count do not explain the full slowdown. Replacement spikes reached 41.5 ms. Test uses real pickups with a fixed bag because Blackout can wipe the reference group. Revisit under 4.7. Test by killing several waves on the apron and returning to the same view.

## 2.10 Check captions, loading, ammunition, health and the center reticle

[HUD in play](part2_hud.png). smoke_hud_playtest passed the bottom-left HP, damage, 20% warning, recovery, round stamp spacing, bottom-right ammo on fire/reload/refill/switch, top duplicate removal and final death checks. smoke_weapon_bar passed all 17 checks, including boss and minimap spacing. smoke_subtitle_queue confirmed suppression, order, duration and reset. No HUD design changes.

[132 hip poses](part2_viewmodels.csv) included the arms on Heavy and Classic at 640×360. The highest coverage was 17.366% for the Heavy MG42. The nearest silhouette was the Heavy Mosin, 22.55 px from center. tools_src/vm_coverage.gd now fails on a mask over 25% or within 8 px of the center. See the [13 previously adjusted weapon families](../part2_playtest.md). Scopes, motion and attachments can change coverage.

### Two-player playtest

- Start a new run with subtitles. Watch the first frame, take one hit, heal, fire, reload and switch during the second line.
- Have one player turn away from a window as the other covers it. Check the final kill, the change of round, the last HP segment and the boss bar.
- Follow signs at night from the inn to the hangars, loop the new entries and check supplies along the runway. Revisit the landing gear and two dig spots. Confirm purchased gates stay open on both machines.
- Compare the inn and runway at the beginning and after several waves. Record the preset, resolution, renderer and party size.

### End-of-part checks

smoke_arrival measured a black first frame (maximum luminance 0) and a ready camera at [reveal](part2_arrival.png) on frame 27. The field rounds passed again. Ganger reached the player at 9.63 s and Totenross at 10.83 s, then both waves cleared. The final geometry audit is recorded under 2.9. Average FPS is above 60 in all four views, with intermittent slower frames.
