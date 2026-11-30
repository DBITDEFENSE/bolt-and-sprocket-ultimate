# T-334 — UPDATE 23 §4: the world from the air (nothing despawns), and more sky

Branch `u23-4-air` (base `fca822fb`). Worker note for the lead.

## DECISIONS paragraph (paste)

**T-334, 2026-11-29: the world from the air (the owner: "the map despawns").** Branch `u23-4-air`, notes
`docs/u23/t334_world_from_air.md`. A flight capture + census tool (`gravelight/tools_src/flight_capture.gd`, route sets
`u23_flight` / `u23_flight_bounds` in `capture_cams.json`, census `flight_census.gd`) froze a real JetFlight over Map 0
at 20 points (50/150/250 m over the grounds and the airfield, obliques, outward views, the new edge and ceiling),
chase and cockpit, noon and midnight, and counted what each system hid. Causes found, in order of weight: (1) **fog** —
the map's exponential fog (0.022 after LookGrade) plus 40 m of volumetric fog is opaque at 125 m, so from 150 m up the
whole map drew as a flat fog-coloured disc (0-5 % of the inn's light reached the jet) while the Landscape's capped far
fog kept the hills visible: the "despawn"; (2) **the near/far fog seam** — the near terrain (built-in fog) and the mid
ring (the capped far fog) met in a stepped ring at 140 m; (3) **the world ends at 346 m** — past the outer ridge band
there was nothing, so from 900 m out the map was a small island on the sky dome's lower half (the cloud band smeared
under the horizon); (4) **DetailRange** — 64 dressing batches (C-47, rocket site, cellar, exterior...) and ~100
props/doors/perk machines/wall buys with their own cut-offs gone past 80-180 m; (5) **mist cards** — 78 flat haze
sheets lying in the valleys read as a dark trench ring round the map from above; (6) **sun shadow** 70 m (High; 40 m
Low/Medium) — no shadow anywhere on the ground from altitude; (7) **lamps** fade at 36/56 m on Low/Medium; (8) **the
ridge bands' outer lip** — a low eye out past the mountains looked under band A into nothing (found by the census's
edge rays); (9) **BoundsGuard** — a pilot over the map's ceiling (23 m) was "rescued" every 0.25 s with a black flash
(found here and on `u23-lead` at the same time; the lead's T-331 fix, `play_space` on JetHub / JetFlight / Parachute,
is the one kept; `smoke_flight_census` asserts zero rescues through the whole route). ViewCells are not on Map 0;
OcclusionWalls only cull for a player's own camera (off in flight already); JetCamera's far plane was 1600 m (the lead
set 6000; the profile holds 2100 in flight, `far_m`, past the fog's 1,925 m opaque distance). **Fix: `FlightView`**
(`gravelight/world/flight_view.gd`, attached by MapRoot to every map, numbers in `data/gravelight/flight_view.json`)
enters the flight render profile while the current camera is in group `flight_camera` (JetCamera) and leaves it the
moment it is not (landing, crash, bail, the flight freed, the map left), putting every value back (`test_u23_flight_profile`
proves each exit). In flight: the JetCamera gets its own copy of the Environment (DayCycle's colours copied every frame;
the map's own Environment is never written) with depth fog 260 -> 2000 m (curve 1.7) and no volumetric fog, SDFGI or
SSIL; the Landscape's far shaders take the same curve (no seam) and the haze colour is the sky dome's own horizon
colour (aerial perspective, no edge where land meets sky); DetailRange's cut-offs are lifted whole, other plain cut-offs
are kept only for what is under 1.5 px at 720p; ViewCells show all groups (`ViewCells.show_all`); the sun's shadow is
stretched per Shadows setting (High 2 cascades 900 m, Medium 1 cascade 500 m, Low no sun shadow in flight: it cost ~450 draw calls); every lamp gets an emissive glow card
(one MultiMesh) fading in past 70 m, dim by day; mist cards hide; the sky dome's under-horizon half is the haze; the
burning town's fires sit on its roofs; the mid terrain ring takes the near ring's material (the two met in a lighter disc) and the ridge bands' dark woods thin and their snow reaches lower (their inner faces were a black ring round the map from above). **Bigger world:** `FarCountry` (`gravelight/world/landscape/far_country.gd`,
flight-only, its maths done 2 ms a frame from 3 s after load by `FarCountry.Builder`) — a polar lattice from under the outer ridge out to 3.4 km
(`LandscapeTerrain.far_height`: an upland rising off the ridges' back, low to the east, a far range round 2.35 km
tallest to the south-west, the roads running on, a frozen lake, woods as a darker tone + 1.5 km of impostor pines),
six hamlets with church towers, the burning town's roofless shells, skirts under the ridge lips. Nothing collides, no
navmesh changed (no generator touched). **The jet's ground** (`JetHub.terrain_height`) is now
`LandscapeTerrain.ground_height`, the drawn surface (terrain, ridge bands interpolated on their own lattice, far
country): the old `height()` let a jet fly through the drawn ridges; highest ground inside the 900 m disc 63 m at (-88, 340) (`LandscapeTerrain.highest_ground`, 20 m lattice: band
B's crest, south-south-west). **Clouds:** `FlightClouds` — a broken deck 380-500 m (6 cards, 2 on the browser renderer),
world-space noise drifting on the wind, lit by the day cycle's key light and ambient, faded into the flight fog,
flight-only (a ground player's sky is the dome's painted deck as before); over the deck the dome's painted cover
thins; inside a cloud the flight fog closes to 80 m in the cloud's colour; `FlightView.cloud_at(tree, pos)` is the
"jet in cloud" query for §3. `jet.json` bounds 800/900/700/600 (the lead's numbers). Verified: `smoke_flight_census`
(407 views through the whole volume: 0 groups hidden by ViewCells/DetailRange, 0 edge rays, 0 far-plane cuts, 0 mist
cards between the jet and the ground, the fog lets the map through from every view outside cloud, the jet's ground =
the drawn ground at 160 points, every value back after the landing), `test_u23_flight_profile` (11); AFTER captures
`morning/screenshots/u23/after/flight/`; draw-call table in the note. Hooks for the lead: none needed (FlightView
follows the current camera); `FlightView.cloud_at` for effects.

## What was wrong (the BEFORE set)

`morning/screenshots/u23/before/flight/` (master `fca822fb`, GPU, High, 3440x1440 window on the owner's monitor:
`--resolution` is overridden by the saved window settings; the same for AFTER). `census_h00.json/.txt` and
`census_h12.*` beside them are the per-point census.

| Point (chase) | What the picture shows |
|---|---|
| grounds050 (57 m) | the map is a black disc (night) under the jet; the C-47 fire and the searchlight shaft are all that shows; the mid hills beyond are visible, so the map looks cut out of the world |
| grounds150 / 250 | a dark stepped disc (the near ring, 140 m, fogged solid) inside the grey mid hills; at noon the disc is blue-grey against white hills: the "despawned" map; the jagged edge is the near/mid ring seam |
| field050 (41 m) | from 41 m the hangars and the strip are there but under 95 % fog, the stepped seam ring cuts across the field |
| inn_low | the inn invisible, a black slab with a sawtooth edge, the searchlight beams only |
| top_inn | a dark disc with an annex rectangle (the airfield) inside a grey disc; no building readable |
| oblique / out_* | the far ridges float in grey; looking out the land ends at 346 m and the sky dome's cloud band is smeared under the horizon |
| edge_s_in (880 m out) | the whole Landscape is a small island in the middle of a sky-coloured void |
| ceiling_in / out | the same from 690 m: the map is a speck, everything else is the dome |
| cockpit views | the same, plus the airframe: the eye (`jet.json` flight.eye 1.85 m) sits under the current model's wing, and the gear hangs down (the frozen flight never retracts it): §5's model and §3's cockpit, not touched here |

Census (chase, midnight, High): fog lets 0-4.7 % of the inn through, opaque at 125 m (exponential 0.022 + volumetric
0.03 over 40 m); 33-64 DetailRange batches cut, 94-99 props (doors, perk machines, wall buys, ammo boxes, notes) and
9-33 MapAmbience risen-column figures cut by their own ranges, 9-14 Landscape statics (inn sign, parachute) cut; sun
shadow 70 m (2 x 40 m on Low/Medium) under a camera 40-690 m up: none on the ground; 165 lamps lit on High (none faded;
Low/Medium fade them all at 36/56 m); 1 mist band in view from every point over the map; ViewCells: none on Map 0;
occlusion: off for the jet's camera.

## Decisions (with reasons)

- **Profile switch by camera group, polled each frame** (`FlightView._process`, priority 1100, after DayCycle):
  enter when the current camera is in `flight_camera`, leave when it is not or the camera was freed. No hook in
  `jet_flight.gd` is needed, so the lead's rewrite cannot break it; crash/bail/free all end in "the jet's camera is no
  longer current". `FlightView.disabled` holds the ground profile for A/Bs.
- **A camera Environment, not edits to the map's**: DayCycle, LookZones, the director's special-round fog and the
  dust storm all write the map's Environment; the flight's copy takes their colours every frame and owns only the fog,
  volumetric fog, SDFGI and SSIL. Restoring is then exact by construction and no one's tween is lost.
- **Depth fog 260 -> 2000 m, curve 1.7**: the inn reads from anywhere in the volume (from the far corner, 1,140 m,
  ~70 % comes through) and the land is pure haze by the far plane (2,100 m), so the far plane never shows.
- **Haze = the dome's horizon colour** in flight: the land fades into the sky's own horizon colour, so the far country
  meets the sky with no edge, by day and by night; the dome's under-horizon half is the same colour.
- **Cut-offs**: DetailRange's are the generators' "detail" cuts — lifted whole in flight (the acceptance asks for zero
  hidden groups). Other plain cut-offs (props, labels, notes) keep theirs only while the thing is under 1.5 px at 720p
  (`min_pixels`): nothing a player could see is missing, and the 0.1 m notes and labels stay cut. LOD chains (a
  begin distance) are untouched.
- **ViewCells**: `show_all` (the camera counts as in no cell). Not on Map 0 today; generic for any map a jet might fly.
- **Sun**: per Shadows setting (`sun` in the json): High 2 cascades to 900 m, Ultra 4 to 1,100 m, Medium 1 to 500 m,
  Low none in flight (measured: 450 draw calls and 600 k shadow triangles at the low pass over the inn, the price of
  shadows nobody reads from 50 m up on Low).
- **Glow cards** for every lamp and for T-336's emissive airfield lamps (group `airfield_glow`: runway edges, approach,
  beacon; lit as their material's emission energy, so they follow AirfieldLights' switching) (one MultiMesh, one draw
  call): the lamps' pools are a few pixels from 300 m; the cards
  make the inn, the yard, the hangars and the airfield findable at night. Depth-tested (a roof hides the lamps under
  it), dim by day (`day_gain` 0.15), follow the lamp's energy and visibility (power off, guttered: off).
- **Mist cards hidden in flight**: they are flat sheets 2-12 m over the valleys; from above they are opaque dark
  ribbons. Found by their material (Godot renames all but the first "Mist" sibling: the first version only hid one).
- **Far country flight-only**, its ~0.7 s of maths done 2 ms a frame from 3 s after the map loads
  (`FarCountry.Builder`, stepped by FlightView; data `prepare_after_s` / `prepare_budget_ms`): the ground game draws
  and costs exactly what it did and the first take-off does not stall (3 ms to make the nodes when the jet starts).
  A first version used a WorkerThreadPool task; rendered runs then died twice with exit 127 near that moment (never
  proven to be the thread: the same exit came once more later with no thread, so another session may be killing
  Godot processes), and GDScript on a worker thread reading the same static noise as the main thread was not worth
  the risk.
- **The jet's ground = the drawn ground** (`LandscapeTerrain.ground_height`): the ridge bands and the far country are
  interpolated on the same lattice their meshes are built from (unit test: mesh vertices vs function < 0.5 m; the
  smoke: physics rays on the drawn meshes vs `JetHub.terrain_height` within 1.5 m at 160 points). Before, a jet could
  pass through the drawn mountains (they stood 5-60 m over `height()`).
- **Clouds 380-500 m**: under the lead's suggestion (350-480) raised 30 m so a ceiling-of-700 flight has ~200 m of
  clear air above and the lowest jets (the airfield circuit, strafing at 50-150 m) never meet them; flight-only so the
  ground's sky is exactly as before; the highest ground in the disc (63 m) is 300 m under the base.
- **Co-op partner (JetFollower)**: their camera is a ground camera and keeps the ground profile. Their far plane is
  400 m (Player), so a jet farther than that is not drawn on their screen (at 400 m it is ~20 px): left for the lead
  (raising Player.camera.far changes the ground game's cost).
- **BoundsGuard**: fca822fb blacked the pilot's screen out every 0.25 s over 23 m ("rescue" + a 0.9-alpha fade). My
  one-line exemption was dropped at the merge for the lead's `play_space` fix (T-331); the census smoke now asserts no
  rescue through the whole route up to the 700 m ceiling. The BEFORE set was shot with the guard asleep
  (`flight_capture --guard=off` was then the default), so it shows the world, not the flicker: a real fca822fb flight
  over 23 m saw the screen nearly black most of the time (the first census trial, guard awake, logged "[bounds] P1 above at (58.5, 51.0, 20.0): back down at (-152.7, 0.5, 66.0)" on the first frozen point).

## Files

New: `gravelight/world/flight_view.gd`, `flight_clouds.gd`, `world/landscape/far_country.gd`,
`world/shaders/cloud_layer.gdshader`, `lamp_glow_card.gdshader`, `data/gravelight/flight_view.json`,
`tools_src/flight_capture.gd/.tscn`, `flight_census.gd`, `smoke_flight_census.gd/.tscn`,
`tests/unit/test_u23_flight_profile.gd`.
Touched: `maps/map_root.gd` (one attach line), `world/jet/jet_camera.gd` (group + far, 2 lines), `world/jet/jet_hub.gd`
(terrain_height -> ground_height), `world/view_cells.gd` (`show_all`), 
`world/landscape/terrain.gd` (ridge profile shared; ground_height, ridge_surface, far country functions; build_ridge
unchanged in output), `landscape/shaders/far_fog.gdshaderinc` (depth_mix / depth_fog, default 0 = as before),
`sky_dome.gdshader` (ground_haze / haze_color, default 0), `data/gravelight/jet.json` (the four bounds values only),
`data/gravelight/capture_cams.json` (sets `u23_flight`, `u23_flight_bounds`).
Not touched: `jet_flight.gd`, `jet_rules.gd`, any generator, any scene, any navmesh.

## Hooks for the lead
- None required. `FlightView.of(tree).active` tells whether the profile is on; `FlightView.cloud_at(tree, pos)` 0..1
  for §3's in-cloud effects (buffet, wet canopy, sound).
- `flight_capture.gd` and `smoke_flight_census.gd` each have one `_place_jet(pos, heading, pitch, bank, speed)` that
  writes `JetFlight.s` (State: pos, basis, speed, sink, on_ground) and `phase`; adapt both to the new State.
- If the new flight model calls `JetHub.terrain_height` it gets the drawn ground already.

## AFTER (what it looks like now)

`morning/screenshots/u23/after/flight/` (same tool, same 20 points x chase/cockpit x 00 h/12 h, High; census files beside
them). Every view over the map shows the whole map: the inn, the yard, the stable and the C-47 from 50 m with the
lamps lit and the searchlights; the hangars, the strip and the rocket site from 150-250 m; from the far corner (880 m
out, 550 m up) the map sits in its basin inside the ridge ring with the far country, hamlets and woods all round, the
cloud deck between, the land fading into the sky's horizon colour. Noon reads as a winter day, midnight as a moonlit
snowfield with the lit buildings standing out. Census, every point, both views, both hours: 0 DetailRange / ViewCells
groups hidden, 0 other cut-offs that would show (sub-pixel ones counted apart), 0 edge rays, 0 far-plane cuts, 0 mist
cards between the jet and the ground, the fog lets 76-100 % of the inn through (76 % from the far corner at 550 m),
opaque only at 1,925 m (the far plane is 2,100 m).

Known looks left (not bugs of this section, for the lead / other sections):
- The cockpit view: the eye sits under the current model's wing and the frozen jet's gear hangs down (§5's model,
  §3's cockpit).
- The ridge band A is an authored circle; from the air it is a ring of mountains round the basin (lighter now, with
  the far country behind it). Reshaping it would change the ground view; not done.
- The cloud deck is six stacked cards: from above, at a grazing angle, the cloud edges look layered/smeared. A
  raymarched deck would be better on Forward+; not done (cost, and the browser fallback).
- The impostor pines are the Landscape's camera-facing cards: from straight above they are thin.

## Performance (GPU, rendered, the owner's RTX 5090, window 3440 x 1440, Map 0, no zombies or bots, midnight, chase view)

Measured by `flight_capture.gd --perf` (2 s a view, vsync off; draw calls / primitives are the renderer's own counts).
Ground profile = the same jet camera with `FlightView.disabled` (what master drew from there: everything but the
cut-offs, all of it under fog). The PC was shared with other sessions' Godot runs, so frame times carry +-2 ms noise;
draw calls and primitives do not.

| View | Preset | Profile | Draw calls (colour / shadow) | Primitives (of them shadow) | Frame ms | GPU ms |
|---|---|---|---|---|---|---|
| inn_low (53 m, low pass over the inn) | High | flight | 3,689 (2,709 / 970) | 2.50 M (1.25 M) | 8.1 | 2.3 |
| | High | ground | 2,634 (2,609 / 15) | 1.21 M (0.04 M) | 8.6 | 2.9 |
| | Low | flight | 2,718 (2,708 / 0) | 1.25 M (0) | 11.6 | 1.1 |
| | Low | ground | 2,625 (2,609 / 6) | 1.16 M (0.01 M) | 8.6 | 1.0 |
| grounds250 (260 m, across the map) | High | flight | 3,125 (2,580 / 535) | 1.91 M (0.70 M) | 8.3 | 1.8 |
| | High | ground | 2,553 (2,527 / 16) | 1.17 M | 8.4 | 2.5 |
| | Low | flight | 2,591 (2,581 / 0) | 1.21 M | 12.0 | 0.9 |
| | Low | ground | 2,544 (2,528 / 6) | 1.12 M | 9.0 | 0.9 |
| ceiling_in (677 m, the whole map) | High | flight | 3,062 (2,575 / 477) | 1.80 M (0.62 M) | 8.9 | 1.7 |
| | High | ground | 2,550 | 1.14 M | 8.9 | 2.4 |
| | Low | flight | 2,583 | 1.17 M | 9.2 | 0.9 |
| | Low | ground | 2,543 | 1.11 M | 9.2 | 0.9 |
| edge_s_in (880 m out, looking in) | High | flight | 2,677 (2,655 / 12) | 1.20 M | 7.2 | 2.0 |
| | High | ground | 2,626 | 1.14 M | 9.0 | 2.7 |
| | Low | flight | 2,664 | 1.17 M | 11.8 | 0.9 |
| | Low | ground | 2,622 | 1.11 M | 10.2 | 0.9 |

Reading it: the colour pass costs ~100 draw calls more in flight than master drew from the same spot (the lifted
detail, the far country's 12, the clouds' 6, the glow cards' 1); on High the stretched sun shadow adds 480-970 shadow
draws over the map (still under the ground game's 4,074 at its heaviest views on High, T-266); on Low the sun's shadow
is off in flight (it was 450 draws / 600 k triangles), so Low flight is within 2-4 % of the ground profile's draw calls
and primitives. Every frame here is under 16.7 ms (60 FPS) on this PC. The GPU time falls in flight (no SDFGI, SSIL or
volumetric fog). The Low frame times in flight (9-12 ms) against ground (8.6-10 ms) are within the run-to-run noise of
the shared PC (an earlier Low flight run gave 9.4 ms at inn_low). Not measured: the minimum-spec laptop (Iris Xe /
680M) and the browser build (the Compatibility fallback: 2 cloud cards, no detail noise; the profile otherwise the
same).

## Tests and smokes

- `check_scripts`: 1,099 scripts, 0 failed (after merging `u23-lead`).
- `test_u23_flight_profile` (12): enter sets every part; landing, crash (camera freed), bail (no camera), the flight
  node freed and the map freed all restore every value; the Landscape parts (mist, far shaders, dome, fires, far
  country, clouds) restore and a second flight reuses the built far country; `FlightView.disabled`; the drawn ground
  (`ground_height` vs the ridge crests and the far mesh's own vertices, no gap out to 900 m); the highest ground under
  the cloud base; the cloud query (a broken deck, 15-75 % cloud in its middle); the sun per Shadows setting and back.
- `smoke_flight_census` PASS before and after the merge: 407 census views (5 altitudes x 8 bearings x 3 radii, in /
  out / across, chase + every 4th cockpit, and both capture routes), 0 groups hidden by ViewCells/DetailRange, 0 edge
  rays, 0 far-plane cuts, 0 mist cards between the jet and the ground, the fog lets the inn through from every view
  outside cloud, the jet's ground = the drawn ground at 160 points, cloud found in the deck and none under it, no
  BoundsGuard rescue through the route, the map's Environment never written in flight, all 255 changed values back
  after `_land_end` (the ground profile).
- Smokes after merging `u23-lead` (490563d8): `smoke_flight_census`, `smoke_airfield` PASS. `smoke_jet_flight` FAIL
  (2): "the cannon strafes a zombie on the ground (0 killed)" fails the same with the old ground (A/B with
  `JetHub.terrain_height` back on `height()`: still 0 killed), so it is the flight branch's; "direct: it stayed inside
  the bounds" fails on one run of two (888 / 945 m against the 900 m turn; with the old ground 867 / 796 m): the test
  pilot's circuit runs its downwind out over the ridge bands, which are now honest ground (up to 63 m) that it holds
  its height above, so it swings a little wider. Suggest a tighter circuit or a margin in that check (the lead's
  smoke; not edited here). Before the merge also `smoke_jet_flight`, `smoke_map00`, `smoke_map00_alive`, `smoke_map00_cellar_bay`,
  `smoke_map00_loop` PASS.
- Full GUT once at the end of the work (before the merge): 2,813 tests, 2,808 passing, 4 failing, 1 risky (the known
  `test_neural_lines_are_loudness_normalised`). Failing: `test_assets_manifest` and `test_online`
  (`test_webrtc_is_available_on_desktop_builds`) because this worktree has Git LFS pointer files for the ambientCG
  textures and the WebRTC DLL (environment, not code); `test_t295_jetpack.test_the_hop_flies_lands_and_slams` (a
  NavigationServer "query before first sync" error; passes alone, `-gselect=test_t295`: 40/40); and my own
  `test_u23_flight_profile` sun assert (it assumed High; fixed and the file passes 12/12). The Easter egg guard
  (`test_u11_egg_guard`) and the navmesh / mapdata / minimap tests passed (no generator, scene or navmesh touched: the
  pinned hashes do not move).
- Captures: BEFORE `morning/screenshots/u23/before/flight/` (fca822fb), AFTER `morning/screenshots/u23/after/flight/`
  (the merged branch), both copied to the main checkout. The draw-call table above was measured before the merge (the
  rebuilt Ho 229 adds its own triangles in every view; the profile's share is unchanged).


