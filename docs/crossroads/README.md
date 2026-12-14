# Crossroads | The way out

[Open the gallery](index.html) for 18 in-engine views of the bunker, Inn, airfield and underground. The captures use scripted cameras, the Compatibility renderer and a mix of live events and staged game states.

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
