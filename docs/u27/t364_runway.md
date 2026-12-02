# T-364: the long runway, the landing help (UPDATE 27 section 4)

**Milestone 1: the new strip, its lights and its tests are in: `d85825ec` (the strip, map00, the lights), `4c74cddb` / `b9c7b032` (the landing help), merged with `u27-lead` 120abfdd at `a78ddc56`; the T-363 merge (`u27-lead` 7c0b2ca4) is at `de290598`, with the Easy follow-ups after it (`943724c5` the minimap, `7b4a891e` this note). Part 2 (landing help) is in the same branch.**

Branch `u27-4-runway`, cut from `u27-lead` 32d18a14, merged `u27-lead` ca0c24a8 (T-365 milestone 1), 120abfdd (T-365, T-361) and 7c0b2ca4 (T-363) on the way. Worker: Claude Sonnet 5.5.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-364 (UPDATE 27 §4, the long runway and landing help):** the Map 0 strip is 340 x 16 m of concrete (x -400..-60, z 58..74;
was 110 x 10, x -160..-50; 3.1 times as long) grown west, with the take-off start moved to its east end (-66, 0, 66),
heading west (`TAKEOFF_YAW` 90; the old start was the west end heading east), so the climb-out runs over the new open
country and the approach from the east is the old one. The hangars, apron, taxiway (-76..-68, z 29..61), gate, hut, the
Ho 229's part spots and the generator did not move; the bomb crater moved from (-128, 55) to (-128, 47) (the old spot is on the
new concrete), and the trees, fence posts, edge walls and lamps beyond the old end were re-seated by the
generator (FIELD x -466..-44, ANNEX x -475..-45, the edge walls and the ground spawns of the west half follow;
`EDGE_SPAWNS` gains west rows at x -470.5 and ten pockets along the north and south walls, `GROUND_SPAWNS` gains
(-240, 35) and (-340, 40); every spawn still reaches the gate and the hangars: smoke_airfield and the map00 smokes).
The valley is only ~285 m across, so the terrain is cut, not the strip: `LandscapeTerrain.strip_cap` is a trench along
the strip (flat at the airfield's height between z -5 and 85, rising 1.5 m a metre to the sides and 0.04 m a metre past
x -475, joining the old country by a ramp from x -170; it clamps the near grid, the ridge bands, the far country, the
wood mask and the ridge trees; Map 0 only, `use_profile` switches it off), all of it computed at run time: nothing else
baked changed, the main and breach navmeshes are byte-identical, and the airfield region re-bakes with the new ANNEX.
Both ends are landable: green threshold bars, the numbers `27` (east end, heading 270) and `09` (west end), centre-line
dashes, edge stripes, red end bars and edge lights (five omni pairs along the strip, so the strip reads at night), and
an approach-light lane per end (880 m of row lights from each threshold, a bar every third light, the posts rising
3.5 cm a metre to 16 m so the lane stands above the trench at 800 m: visible from the edge of the flight bounds
day and night; `FlightView` now gives every lamp of a MultiMesh its own glow card, it gave the whole row one). The
jet's runway dictionary comes from `Ho229` (`runway_width_m`, `runway_end`), `jet.json runway` is the fallback with
the same numbers. **Landing help.** `jet_landing.json` (`jet_mod` = `JetLandingMod`, in `JetMods.TABLES` after the
assist) holds the limits by level: Easy and Assisted take a touchdown at 75 m/s, 8 m/s of sink and 20 degrees of
bank (pitch -8..22 degrees), the field's grass counts 24 m to the sides and 60 m past each end, and a touchdown past a
soft limit is a **bounce** (`JetLanding.verdict`): the airframe hops back up (0.3 of the sink, 1.5..4.5 m/s, 10 percent
of the speed lost) and loses 8 health plus 4 for each unit past the limits (sink m/s, speed per 10 m/s, bank and pitch
per 5 degrees), at most 25 a bounce; it is lost only when its health is gone, it is inverted, its gear is up, it is
off the field, or it hits something solid on the roll above `landing.bump_speed` (12 m/s). **Direct keeps UPDATE
23's rule** (`JetRules.touchdown_ok`, unchanged; `JetFlight._touchdown_verdict` picks by level, no row = Direct).
The auto-land (`JetAutoland`, pure, and the mod; key `jet_autoland` = L, or `inp["autoland_key"]` from a test) engages
inside a 35 degree half cone of the extended centre line of either end, within 1500 m, above 30 m, heading within 120
degrees of the landing direction, on Easy and Assisted (`autoland_levels`); it sets `inp["autoland"] = true` for
T-363's code. It lowers the gear and the landing flap, flies a 4 degree path to 1.35 times the landing-flap stall
speed (~36 m/s) over the threshold aiming 30 m in, steers the line with the sideways speed that stops exactly on it
(`lat_decel` 2 m/s2, `lat_gain` 0.35 a second, 30 degree intercept, a lead on the actual flight path), flares from 6 m
(earlier when sinking hard) with the sink falling to 0.7 m/s, closes the throttle and steers the roll along the centre
line (the flight's own wheel brakes stop it). The pilot takes it back with the stick keys (past 0.35) or the mouse
(past 25 degrees a second) for 0.3 s, or the key again; the HUD line says AUTO-LAND, RWY, the distance and, when it
refuses, why (NOT IN THE APPROACH, TOO FAR, TOO LOW, TURN TOWARD THE FIELD, AUTO-LAND IS FOR EASY). Nothing in it runs
on the frame time (laws of the state, the instructor's stick): test_u27_landing flies it at 30, 60 and 144 Hz. The glide
guide (Easy and Assisted, in the cone): nine boxes down the 4 degree path (the nearest turns amber when off it), the
callouts TOO HIGH / LOW / FAST / SLOW (1 degree of path error; 1.7 and 1.15 times the landing-flap stall speed), the
gear and the flaps put down for the pilot inside 900 m (Easy and Assisted, unless the pilot has used the lever), and
on every level a GEAR warning when low (under 120 m), slow (under 48 m/s) and not climbing with the gear up. Finding the
field: a HUD marker (a diamond over the strip, or an arrow at the screen edge pointing home) with the distance, and a
"Runway 27 / 09" mark on the pilot's minimap (a map marker for the flight's length). **Easy (T-363 is in).** The mod sets `inp["autoland"] = true` on every tick it flies and never writes it false (only its own flag from the last tick is erased), so `JetAssistMod` copies it to `flight.easy.autoland` and Easy stands down (no floor, no band, no automatic levers) exactly as the header of `jet_assist.gd` says; smoke_autoland flies the five starts on Easy, 5 of 5. One owner for each behaviour: on Easy the approach's speed, gear, flaps, the flare lever and the glide floor are `JetAssistMod`'s and `JetAssist.easy_floor`'s; my mod's own gear/flap helper now runs on Assisted only (the auto-land sets its own while it flies; the GEAR warning and the glide guide are on every level). Easy's manual landing: `jet_landing.json` limits for Easy and Assisted now carry `hard_sink` (5.5 / 4.0 m/s; the old 2.8 m/s of Direct costs 12 percent at 5 m/s of sink), so the pointing pilot lands without a scratch: the Easy circuit of smoke_jet_flight now checks it (touchdown 5.0 m/s, 34 m/s, airframe 100). `JetTestPilot` was not changed
(its `final()` and `base()` take the strip from the dictionary and work on the long strip as they are); the smokes'
circuits (`smoke_jet_flight`, `smoke_jet_weapons`) were rewritten to the strip's own directions (see below).

## Wiki

**How to land.** Fly the pattern toward the strip: gear down (G) and landing flap (F) before the threshold, hold about
36 m/s over the threshold (the HUD speed is scaled; the callouts tell you), come down the 4 degree line of lights, and
raise the nose a little at 6 m, throttle to idle: the wheel brakes come on when the throttle is back. On Easy you can
touch down at up to 75 m/s and 8 m/s of sink; a hard one bounces and costs health (at most 25), a very hard one only
costs more: the jet is lost when its health is gone, upside down, off the airfield or into something solid. Direct is
as before (60 m/s, 5 m/s of sink, 10 degrees of bank).

**The auto-land.** Press L (Easy or Assisted) when you are lined up with either end of the strip, within 1500 m and
above 30 m: the HUD says AUTO-LAND and the runway number. The jet lowers the gear and flaps, flies the glide path,
flares and rolls out, and brakes; take the stick, or the mouse, for a third of a second, or press L again, to take it
back. If it will not engage the HUD says why. It lands in the first third of the strip: ~35 m/s, 1 to 3 m/s of sink.

**The glide guide.** In the approach cone, nine gold boxes show the path to the touchdown point: fly through them.
TOO HIGH / TOO LOW / TOO FAST / TOO SLOW tell you what is off. The HOME diamond (or the arrow at the screen edge)
points at the field with the distance; the minimap marks the runway.

## The strip, old and new

| | old | new |
|---|---|---|
| concrete | 110 x 10 m (x -160..-50, z 61..71) | 340 x 16 m (x -400..-60, z 58..74) |
| flight strip (jet dictionary) | center (-105, 0, 66), 116 x 14 | center (-230, 0, 66), 340 x 16 |
| take-off start | (-154, 0, 66) heading east | (-66, 0, 66) heading west |
| field (grass overrun) | 12 m sides, 30 m ends | Direct the same; Easy 24 m sides, 60 m ends |
| approach lights | one lane (east) 7 rows | east: 9 rows + 880 m of lane; west: 8 close rows + 880 m of lane |
| flight bounds | 800 / 900 m round (12, 20) | unchanged (the west lane reaches the edge at x -880) |
| minimap | world rect 330 x 145 m, 4.85 px/m | world rect 630 x 145 m from x -485 (bake_config `max_px` 2400 for map00, 3.8 px/m) |

Take-off on the new strip (test pilot, 60 Hz): mouse-aim 52 m of roll, lift-off at 31 m/s, 12 s with the engine start;
direct 65 m. The roll-out after a normal landing (33 m/s touchdown): ~40 m to a stop on the concrete.

## Auto-land results (smoke_autoland, real Map 0, 60 Hz; the five starts, 5 of 5)

| start | from the threshold | height | side | speed | lands | touchdown | on the line | sink | m/s |
|---|---|---|---|---|---|---|---|---|---|
| far | 780 m east (27) | 85 m | 60 m right | 70 | yes | 25 m | -0.9 m | 2.2 | 36 |
| near | 420 m east (27) | 40 m | 12 m right | 60 | yes | 71 m | -2.0 m | 2.3 | 36 |
| high | 700 m east (27) | 115 m | 0 | 75 | yes | 93 m | 0.2 m | 1.8 | 39 |
| offset | 650 m east (27) | 60 m | 230 m right | 70 | yes | 16 m | -5.2 m | 1.1 | 29 |
| other direction | 460 m west (09) | 55 m | 40 m left | 65 | yes | 45 m | 2.6 m | 1.6 | 37 |

(The strip's bounds: from the east the start is limited by the flight bounds at about 880 m from the threshold; the
unit test flies 14 starts, both ends, from up to 1300 m, to within 6 m of the line and the first third.)
A scripted clumsy touchdown (70 m/s, 6.4 m/s of sink, 15 degrees of bank) is a landing on Easy (health 100 to 91) and
wrecks the jet on Direct. A touchdown at 78 m/s and 11 m/s of sink on Easy bounces (cost 9 health, hop 2.6 m/s). A
touchdown 15 m past the concrete on the grass is a landing that stops in 2 s.

## How far out a straight-in approach can start (T-363's bounds note)

The bounds are 800 m (warn) and 900 m (turn) round (12, 20); on the strip's line (z 66) the warn ring is at x -787 and
+811, the turn ring at x -887 and +911. **27 (the east end, threshold x -60, heading 270): 870 m to the warn ring,
970 m to the turn ring** (the old strip's approach was the same). **09 (the west end, threshold x -400, heading 090):
390 m to the warn ring, 490 m to the turn ring**: the pilot has to come round inside the bounds, a straight-in
approach starts at most ~400 m out (a 4 degree path is 28 m up there); the approach-light lane runs 880 m past it
(to x -1280) for show, outside the turn ring. Easy's own approach (`approach_dist_m` 1200, the 15 degree cone) joins at
any of these distances; the auto-land engages within 1500 m and the HUD marker points home. If the lead wants 09 longer
the bounds' centre can move west (jet.json `bounds`): not done, it moves every other section's ring.
The Easy circuit of smoke_jet_flight therefore lands on 27 from the village side (the long leg runs on past the field, a
longer leg 600 m, 160 m to the south, then the base turn onto the line, 450 m out); the mouse-aim and Direct circuits land on 09.

## What changed in other people's files (small)

* `jet_flight.gd` (my regions): `_step_air`'s touchdown now asks `_touchdown_verdict`, `_bounce`, `bounces` and
  `last_bounce`; nothing else.
* `smoke_jet_flight.gd` (mine): the circuit follows the strip's own directions (take-off heading, landing direction) and
  the base turn is derived from the strip and the bounds; the dive's pull-out starts at 85 m, not 75 (the dive now runs
  east over the village, whose ground is 12 m up; the check, "lowest above 25 m", is unchanged).
* `smoke_jet_weapons.gd` (T-365's; its `the salvo hits the marked target` check is a random scatter and failed once with 2 of 6, passed 3 and 5 of 6 on reruns, nothing to do with the strip): the last landing is placed on the long strip's far threshold, 420 m out, heading
  east (it was 560 m east of the old centre, heading east: away from the strip).
* `jet_test_pilot.gd`: not changed. (Easy's circuit in smoke_jet_flight: it lands on 27, the base-turn exit is tighter (15 degrees, 30 m off) because Easy's approach flag over the strip is only the strip's half width wide (8 m); Direct holds 75 m on the long leg, it sagged to 18 m over the hill south of the trench.)
* `test_u23_airfield_lights.gd` (approach lights for both ends), `test_u23_flight_profile.gd` (the ground height
  follows the drawn surface and the trench cap): pinned numbers updated, no check weakened.
* `FlightView._build_glow`: one glow card per MultiMesh lamp.

## For the lead

* T-363 is merged into this branch: `jet_landing.json autoland_levels` (easy, assisted) matches its key table; `inp["autoland"]` is the contract, as above.
* The strip's west end is at x -400 and the red end bar at -403; the lane runs 880 m further west (x -1280), outside the
  flight bounds (800 / 900 m round (12, 20)); the pilot sees it from the edge of the bounds (x about -880).
* A 70 m/s touchdown on Easy hops back into the air (the wing lifts the jet off at ~40 m/s with the landing flap down:
  `FlightModel.step_ground`), as it does on Direct above its own speed: the limits are about what the jet survives,
  not about where it stops.

## After the merge

* **The dark ground in the high ground shots is the free camera, not the strip.** The 100 m and 35 m shots of `u23_hangars` (mode `maps`) show the near terrain as a dark navy disc (r 140 m, the near surface of `LandscapeTerrain.build_grid`) with the white mid surface beyond; the BEFORE shots from the same cameras on the old strip have the identical disc (`u27_before/approach_100m_day.png`), so my trench, FIELD and ANNEX did not make it. Players do not see it: the cockpit shots with a flight active (`FlightView`'s ground) are snow all the way, the real-game camera from the tower's top shows snow grey-white ground and trees (`morning/screenshots/u27/after/runway/player_view/00_tower_top_west.png`), and `approach_*_cockpit_*` repeat the three high ground cameras with a flight active (white). I did not find the cause of the navy near surface in the free camera (it is the same with the low preset, so not shadows); the cameras were an airborne free camera that nobody has in play. The five dark AFTER ground shots moved to `after/runway/ground_free_camera_dark/`, the cockpit-state ones are in `player_view/`. A new set `u27_ground_check` in `capture_cams.json` loads the game as a player (the jetpack cameras did not move the player off the tower, so no jetpack shot; the tower's platform is the highest place on foot, the jetpack's 25 m was not checked).
* `test_minimap` does not exist (that is why it printed no result): the minimap's tests are `test_mapdata` 11, `test_map_orientation` 5, `test_map_state` 13, `test_t295_airfield` 11, `test_ui_theme` 8, `test_mark_orders` 29, all passing on the re-baked map00.
