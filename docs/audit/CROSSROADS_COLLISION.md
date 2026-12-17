# Crossroads collision review

The fully opened map with the Dynamo Room had 435 review candidates among 15,652 mesh instances in the initial scan. A candidate is a mesh whose inner box had no world solid near the navigation surface. Several props can share one mesh and one prop can use several meshes.

| Candidate group | Count | Disposition |
| --- | ---: | --- |
| Hidden or conditional | 108 | Includes unselected dressing, characters and breakaway pieces. Check in the active encounter. |
| Interactions | 101 | Cases, quest parts, dig points and working switches need usable prompts. Their visual children do not each need a blocker. |
| Merged art | 146 | Check the generator for individual footprints. A solid in the centre of a batch can block empty space between its pieces. |
| Scenery | 13 | Includes overhead lights, a suspended load and roadside dressing outside the churchyard wall or in its enemy spawn aprons. |
| Other | 67 | Includes lanterns, bars on solid doors, reactive leaves that swing clear, launch equipment on the solid table, room batches and scare effects. Inspect new large free-standing objects. |

## Cover and paths

- The Old Cellar has crates at the annex stairs, guard station and pantry. The tower has a crate on each deck. The upper one moves north along the west rail to keep the bank zip line clear.
- The stable has two mangers and two troughs. The feed trough and mangers keep space for shots under the boards.
- The loose oil drum in the east field sits beyond the three upright drums. The water barrel stands against the west wall of the launch site's guard hut.
- The bank adds its counter and safe at runtime. A temporary bake shape reserves the teller's side of the room. The locked holding cage is intentional and opens during the fully unlocked route test.

Run `gravelight/tools_src/smoke_world_routes.tscn` after regenerating the scene. Inspect `cover`, `polygon_notes`, `blocked_segments` and `collision.review` in `.smoke_logs/world_routes.json`. Each cover check tests the shot surface, player capsule, zombie capsule and distance to the walk mesh. Check `smoke_tower_zip.tscn` for actual riders and pursuing zombies.

After rebaking, all 12 cover checks passed and the number of review candidates dropped to 430. The count fell by five because merged batches do not correspond one-to-one to objects. All 93 spawns connected to 121 sampled destinations across 22 zones. The 2,879 active navigation polygon centres had floor support, stayed within bounds and cleared a standing walker.

## Remaining diagnostics

A clear navigation path does not guarantee that a moving body follows every corner. Direct sweeps can catch the nose of stairs, well rims and the C-47's detached wings. Of 63 distinct segments with walker contact, 34 cleared with a parallel shift of 40 cm or less. Verify the remaining contacts with live movement before changing ramps or enlarging collision. The walkability scan does not evaluate every quest state, every prop inside merged art, or continuous bullet coverage.

## Final Crossroads review

The [rendered Part 7 audit](../reports/part7_routes.json) inspected 18,066 meshes. Its 545 review entries comprise 157 merged batches, 131 hidden or conditional pieces, 101 interactions, 13 scenery items and 143 others. The last group includes vegetation and debris, library furniture, small fittings, Deep props, gantry pieces and large batches. Some furniture and edge trees are intentionally visual. A solid box spanning an entire batch would block the spaces between the parts. A hollow passage uses separate wall and floor solids. Review flags remain in the audit. The dummy renderer enumerates some batches differently.

The [headless movement replay](../reports/walker_replay.json) used the open map and a live walker for every one of the 45 distinct straight sweeps reporting contact. Each case tests a short approach and exit from a real computed path, up to two metres either side. The actor uses navigation, sliding, stair and corner steering at 4 m/s with a fresh path budget each physics frame. Director rescue, attacking and other walkers are disabled. All 45 reached their local destination within 0.8 m, with a maximum of 149 ticks. Foreman-only contacts on a further 209 straight segments remain diagnostic. The Foreman normally rotates on other maps and the live Hangar Two test specifically covers him on Crossroads. These trials cannot establish every crowded, closed-gate or boss route.

Run from the project root after import.

~~~powershell
& $Godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_world_routes.tscn -- --walk-clips
~~~

The optional check returns a failing exit status for any missed approach. Its standard output and .smoke_logs/world_routes.json contain the results.
