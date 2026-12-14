# Crossroads | The way out

[Open the gallery](index.html) for 21 in-engine views of the bunker, Inn, airfield and underground. The captures use scripted cameras, the Compatibility renderer and a mix of live events and staged game states.

## Riding Crossroads

Find the horse beside the south wall of the stable in the yard. The motorcycle stands east of the Inn's front steps. Both have gold map markers when parked.

Hold **Use** to mount. Steer with the movement controls and brake with Back. Release the throttle to turn the bike in a confined space. **Jump** dismounts. Holding Use away from a hoist also dismounts.

Stairs and ramps work under normal movement. Stop near a ladder, hatch or shaft and follow the **Hoist** prompt to take the ride with you. The transfer happens on completing the hold. The prompt shows the cost of a new shaft. An occupied landing costs nothing. Locked gates, unopened passages and the map boundary still apply. The first arrival on the choir loft can wake the Foreman. The yard zip lines remain on foot.

[See the new route signs, snow tracks and rail gallery](index.html#part4).

## Play this route

1. Start Crossroads from the project’s `Play.bat`. Follow the forest road east and open the clearing. Follow the **Launch Control** marker to the desk inside the sandbag bunker.
2. Hold Use at the desk when the site is ready. Click the Crossroads map or choose a landmark. The match continues while you choose. Escape or right-click closes the chart. A pending scheduled event takes priority.
3. Pick **Inn**, press **Launch** and confirm the collapse. Stay near the desk to watch the live inset. The squad gets a warning. If the flight is interrupted, the Inn stays intact. Other local hits leave impact scars and clear nearby surface zombies.
4. Walk through the ruins or return to the cellar. The original upstairs rooms, equipment and spawns are gone for the rest of the match. The two mystery crate spots move to ground level. The airfield gates open even if the power is off.
5. Follow the green marker to **Hangar 02**. Hold Use at the lit steps for 1.25 seconds on any round. All standing human players must board and stay nearby. Walking away cancels that player's vote. Bots need no vote. Standalone play ends with the evacuation report. Campaign carries the squad into Kaltenbrunn.

Campaign also offers Kaltenbrunn and Totenhafen as destinations on the chart. Each remembers its last impact location. The scar and marker appear when that chapter loads. Only the Inn has a full structural collapse.

## Search the rooms

| Area | Cases | Scrip per survivor |
| --- | --- | --- |
| Hangars | Crew, Dispatch | 275, 525 |
| Clearing | Watch, Archive | 250, 450 |
| Undercroft | Crypt, Stores | 350, 300 |
| Mines | Cache, Survey | 800, 375 |

Crew, Watch, Stores and Cache also refill the current weapon. Open the cache passage first. Every survivor can search each case once per match.

## Crossroads audit on 14 December 2026

The riding scene runs on the playable map. It stages each approach, sets a controlled riding speed and advances real physics. It exercises local input for the well, checks all hoist prices and uses the same host request path at other landings. It opens doors and clears seals between the negative tests and the open-route runs. The tests cover every named zone, not every combination of perks, obstacles or network timing.

| Area | Verified |
| --- | --- |
| Inn and yard | Front and rear entrances, gate closed and open, stable, hayloft, hall, attic, cellar hatch, both tower decks, stairs in both directions |
| Church | Both cemetery gates, nave, bell tower, choir ambush and return, crypt stairs and the smugglers' tunnel |
| Cellars | Old Cellar, cellar stair, lager room, dynamo, west arch and access from the ruins |
| Deep | Well, ossuary, arch, lift and winze in both directions, floor and body clearance in 26 bays, two drifts, cache, pump, rail gallery, switch house, survey office and bottom |
| Airfield and forest | Both road gates, runway, both hangars, dispatch room, watch room and Launch Control |
| After impact | One parked and one mounted vehicle above the Inn, passage through rubble, cellar access, hangar votes, results, campaign travel and persistent destination scar |

Both vehicles crossed all 22 zones, including all three mine levels. The riding run passed 262 checks with zero bounds rescues. Separate scenes checked normal foot climbs and zip lines, map loops, zombie animation, room details and loot, the Deep quest, airfield, scheduled event, selectable flight, collapse and evacuation. All seven opening paths passed at normal time. The campaign chain reached Totenhafen. The round 11 check now includes the smaller horde during a Der Koloss visit.

The full unit run passed 3,828 tests across 363 files. After adding the tire track regression, the three affected suites passed all 45 tests. The headless runs used Godot 4.7.2. The gallery adds three staged views from four inspected in-engine captures on a Linux software renderer. No Windows GPU stability test or off-machine multiplayer session was run. The two-process test passed through a mounted descent and evacuation, with an ENet warning for a 1,524-byte state packet. Headless tower zip tests logged null materials in the dummy renderer. Godot reported objects left at shutdown in some runs.

Run from the repository root with the same engine as below. Run loading screens and network checks at normal time so a background loader has time to finish.

```powershell
$engine = '.\tools\dl_godot\Godot_v4.7.2-stable_win64_console.exe'
$base = @('--headless', '--audio-driver', 'Dummy', '--path', '.')
& $engine @base --fixed-fps 60 res://gravelight/tools_src/smoke_ride_routes.tscn
& $engine @base res://gravelight/tools_src/smoke_inn_opening_paths.tscn
& $engine @base res://gravelight/tools_src/smoke_campaign.tscn
& $engine @base res://gravelight/tools_src/smoke_evac_online.tscn
```

## Checks on 13 December 2026

Godot 4.7.2 loaded 1,417 scripts without errors. The 32 focused GUT scripts passed 384 tests with 9,234 assertions. GUT reported 146 orphan nodes. The full game suite and Windows GPU stability were outside this run.

Run each scene from the project root with the same Godot version. The evacuation harness shortens the event clock. The separate scheduled event scene checks its normal behavior.

```powershell
$engine = '.\tools\dl_godot\Godot_v4.7.2-stable_win64_console.exe'
$base = @('--headless', '--audio-driver', 'Dummy', '--path', '.')
& $engine @base --script res://gravelight/tools_src/check_scripts.gd
& $engine @base res://gravelight/tools_src/smoke_crossroads_evac.tscn
& $engine @base res://gravelight/tools_src/smoke_crossroads_evac.tscn -- campaign
& $engine @base res://gravelight/tools_src/smoke_evac_online.tscn
& $engine @base res://gravelight/tools_src/smoke_u36_deep.tscn
& $engine @base res://gravelight/tools_src/smoke_airfield.tscn
& $engine @base res://gravelight/tools_src/smoke_rocket_site.tscn
& $engine @base res://gravelight/tools_src/smoke_rocket_launch.tscn
```

All seven scene runs passed. The campaign run reached Kaltenbrunn and found the impact at the chosen point. The two-process loopback run verified client selection, matching ruins, boarding and receipt of results. ENet warned about a 1,472-byte state packet exceeding its 1,392-byte limit for unreliable delivery. Godot reported six objects left at exit in the network host and script checker, and nine when stopping the capture during takeoff. The solo and campaign evacuation tests both exited cleanly. Remote connections and the previous Windows heap crash still need separate verification.
