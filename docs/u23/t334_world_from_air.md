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
(fixed: carries in the jet or its parachute are exempt). ViewCells are not on Map 0; OcclusionWalls only cull for a
player's own camera (off in flight already); JetCamera's far plane was 1600 m (now 2100). **Fix: `FlightView`**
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
country): the old `height()` let a jet fly through the drawn ridges; highest ground inside the 900 m disc ~84 m (band
B's crest, south-west). **Clouds:** `FlightClouds` — a broken deck 380-500 m (6 cards, 2 on the browser renderer),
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
- **Glow cards** for every lamp (one MultiMesh, one draw call): the lamps' pools are a few pixels from 300 m; the cards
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
  ground's sky is exactly as before; the highest ground in the disc (~84 m) is 300 m under the base.
- **Co-op partner (JetFollower)**: their camera is a ground camera and keeps the ground profile. Their far plane is
  400 m (Player), so a jet farther than that is not drawn on their screen (at 400 m it is ~20 px): left for the lead
  (raising Player.camera.far changes the ground game's cost).
- **BoundsGuard** (`bounds_guard.gd`, one line): a player carried by a JetFlight or a Parachute is exempt. Master
  blacked the pilot's screen out every 0.25 s over 23 m ("rescue" + fade); a §8-ish fix, but it is exactly a "the map
  disappears" symptom, so it is here. The lead may prefer to own it in §8.

## Files

New: `gravelight/world/flight_view.gd`, `flight_clouds.gd`, `world/landscape/far_country.gd`,
`world/shaders/cloud_layer.gdshader`, `lamp_glow_card.gdshader`, `data/gravelight/flight_view.json`,
`tools_src/flight_capture.gd/.tscn`, `flight_census.gd`, `smoke_flight_census.gd/.tscn`,
`tests/unit/test_u23_flight_profile.gd`.
Touched: `maps/map_root.gd` (one attach line), `world/jet/jet_camera.gd` (group + far, 2 lines), `world/jet/jet_hub.gd`
(terrain_height -> ground_height), `world/view_cells.gd` (`show_all`), `world/bounds_guard.gd` (exemption),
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

PERF_AND_RESULTS_PLACEHOLDER
