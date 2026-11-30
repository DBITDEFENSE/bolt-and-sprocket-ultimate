# T-336: the hangars and the airfield at night (UPDATE 23 section 6)

Branch `u23-6-hangars`, base `fca822fb` (master). Worker note for the lead.

## DECISIONS paragraph

**T-336, 2026-11-29: the hangars and the airfield, light at night (UPDATE 23 section 6; the owner: "The hangar graphics should be better. It's way too dark at night.").** Branch `u23-6-hangars`, note `docs/u23/t336_hangars.md`. Found (GPU captures, set `u23_hangars`, 20 views x night 00:00 / day 12:00, before on untouched master): hangar one was black inside by night *and by day* (mean luma 0.3-2.5 at night, 0.8-8 by day: its two 2.2-energy lamps at 5.8 m with falloff 1.25 put about a tenth of their energy on the floor), T-295 stood the sliding door leaves across the open front so only a 4 m slot showed from the apron (the jet would have towed through them), hangar two's lamps changed nothing (0.6 lit vs 0.2 dark), the runway was a black band with two amber lamps, the 12 edge domes unlit glass, and from the air the play space is a black disc (the night's distance fog swallows it: section 4). Built, all in `MapAirfieldGen` (`gen_map00_airfield.gd`) and a runtime `AirfieldLights` (`gravelight/world/airfield/airfield_lights.gd`, every number in `data/gravelight/airfield_lights.json`): hangar one: six enamel shade lamps on the tie beams, two work lights on tripods aimed at the jet (the key one is the airfield's **only shadowed lamp, a spot = 1 shadow view**, kept on every ShadowBudget level whenever the camera is within 40 / 50 / 60 / 80 m of it; Compatibility: 1 of WebProfile's 4 per zone), a bench lamp and a chalkboard lamp, a stove with its fire and pipe, a cold moonwash at the door, a gooseneck lamp over the door spilling onto the apron, a FogVolume for shafts + GPU dust motes on Forward+ (two additive cards instead on Compatibility), a ReflectionProbe over the jet (UPDATE_ONCE, box projection, interior, no ambient: baked once at load); dressing: two workbenches with a tool board, an engine stand with a stripped drum, a spare engine under a tarp on a trolley, parts crates, a fuel cart with its hose, a platform and a stepladder behind the trailing edge, steel drums, oil stains, the jet's tyre tracks to the door and out, three wall charts (lines and shapes only), studs, girts, a grime skirt and clerestory windows on the walls, the floor worn concrete with a packed-earth border, the four 5 m door leaves stacked two by two on twin rails past the corners (they stood across the opening); a parts chalkboard ("FEHLTEILE" and the five crate tags) whose rows are struck through and ticked from the replicated `ho229_fit_<id>` flags (every peer, late joiners through the snapshot's flag_changed); hangar two the same treatment (six shades, a work light, a lamp over its door), dark until `airfield_power`, then its lamps strike one by one with a flicker, a contactor clunk and a mains hum (`gen_audio_hangar.py`, ours); the runway: 24 edge lamps every 10 m (amber in the last 20 m at both ends), a green threshold bar at the east end, a red end bar at x -162, approach lights down a felled lane east of the strip (a centre row x -48..-24 and a cross bar at x -36; the lead's request: the jet lands heading west), a real light every few lamps (8 omnis along the strip, 2 at the approach lights), a rotating beacon on the control hut, all lit while `airfield_power` **or** `ho229_flyable` is set (rule "field"); the domes are BakedMultiMeshes (T-125: their transforms survive the headless save) in node group `airfield_glow` (for section 4's distance glow), their glow material `disable_fog`; a lantern with a small light by each part spot that goes out when the part is taken; lit clerestory panes and the hut's glazed box. Collision and navmesh: 19 hidden solids for the furniture under `NavigationAirfield` only; the map's own region and the breach region are byte-identical (hashes `fe5a69b95bf1b74c`, `a0d0d253b5a3587f`); the airfield region 257 -> 308 polygons (`2f86ec6c41a2c4f4` -> `60c731ae62d0e32e`), all the change inside the two hangars round the new furniture. The approach lane (x -44.5..-20, z 56..76) is felled in MapAirfieldGen's forest (trees become stumps) and in gen_map00's edge tree line through `MapAirfieldGen.tree_gaps()`; no colliders, no navmesh change. Night luma (GPU, High, today's night values): hangar one's interior 46-78 (wide view 52.8, the jet close 69.5, from the back 78.0, from the door 64.0; it was 0.3-2.5), hangar two lit 45.7 (0.6), the runway and the parts a few points up (the lamps are small pools: the field's general night is section 7's). The strip from the air: its edge rows, threshold and approach lights are emissive with `disable_fog`, so they read as a lit outline from short final and from 100 m over the lane where the map itself is swallowed by the night's distance fog (`approach_close`, `approach_final`); from 100 m and 290 m out the dots are sub-pixel (section 4's glow cards). Tests: `test_u23_airfield_lights` 16/16, `test_t295_airfield` 11/11, `test_capture_cams` 3/3, `smoke_airfield` 39/39 (37 + the roll-off and the lane), the four map00 smokes PASS, check_scripts 1084 / 0 failed, the full GUT once (2,818 tests: 2,812 passing, 1 risky = the known `test_neural_lines_are_loudness_normalised`, 5 failing: `test_map00_fences` (the domes were plain MultiMeshes: now BakedMultiMesh, re-run 3/3), `test_audio_bank` x2 (the new WAVs were not imported yet: imported, re-run 11/11), and two of this worktree's Git LFS pointers (`test_assets_manifest`: the third-party textures read 0 KB; `test_online` WebRTC: the DLL is a pointer), not this branch's); FPS (shared PC, RTX 5090, 3440 x 1440): High hangar one 4.1 -> 4.8-5.1 ms, apron 4.8 -> 4.3 ms; Low 2.8-3.2 -> 3.2-4.0 ms.

## What was wrong (BEFORE, `morning/screenshots/u23/before/hangars/`)

Every view was looked at. GPU, RTX 5090 Forward+, High preset, the window came out 3440 x 1440.

| view | what is wrong |
|---|---|
| h1_door (night / day) | the door leaves stand across the opening: a 4 m slot of black; by day the jet is a grey shape in the dark |
| h1_inside, h1_jet_close, h1_trusses, h1_back | black (luma 0.3-8, 91-99 % of pixels near-black) by night **and** by day; the two lamps make two faint pools; trusses invisible; the hoist chain hangs over the starboard wing |
| h1_back | the only bright thing is the 4 m slot between the leaves |
| h2_dark / h2_lit | identical (0.2 / 0.6): the generator's two lamps light nothing you can see |
| apron | dark snow, the hangars black slabs, nothing spills out of the hangar (the first camera stood under the hut's eave: moved, re-shot before) |
| runway_west / runway_mid | the concrete is near-black (`m1_floor` reads black at night), two amber lamps at the ends, the edge domes unlit, no threshold light |
| hut | the hut's window and lantern are the only lights on the field |
| parts | readable at night only by the moon on the snow; each part's own 0.45-energy glow is invisible from 5 m; hangar two's engine is in the dark; the main gear's two legs float either side of a small pallet (T-295's part look: left, the jet model is section 5's) |
| approach_100m (now from the east, x +240, 100 m up) | the map is a black stepped disc: the night's distance fog swallows the play space from that range (`approach_full_*`, the same view with the fog off, shows it all; lifting DetailRange's 232 cut-offs alone changes nothing): section 4; the airfield cannot be found at all |

## What was built (AFTER, `morning/screenshots/u23/after/hangars/`)

(see the DECISIONS paragraph; details below)

### Lights and the rule

Rule names in `airfield_lights.json` `rules`: `always` (hangar one, its practicals, the lanterns, the windows), `power` (`airfield_power`: hangar two), `field` (`airfield_power` or `ho229_flyable`: the runway, the approach lights, the beacon). Picked: the field lights come up with the field generator (the same task that powers hangar two) or once the jet can fly, so a squad that never cranks the generator still gets a lit strip for its first flight.

Light count added to Map 0: 37 lights under `AirfieldLights` (hangar one 13, hangar two 8, runway and approach 10, beacon 1, part lanterns 5); removed T-295's 6 (two per hangar, two runway-end ambers). Scene lights 161 -> 192.

### Shadows (ShadowBudget, T-258)

ShadowBudget ranks the map's shadowed omni / spot lamps by how far the camera stands outside each lamp's reach and keeps the nearest while their shadow views fit: Low 4 views within 20 m, Medium 8 / 30 m, High 14 / 40 m, Ultra 24 / 60 m; an omni costs 2 (6 cube on Ultra or Compatibility), a spot 1. The airfield has exactly one shadowed lamp, `AfH1WorkKey` (a spot, range 20 m): it keeps its shadow whenever the camera is within 40 m (Low), 50 (Medium), 60 (High), 80 (Ultra) of it, and the next shadowed lamps of the map (the yard's) are 70 m+ away beyond their own reach, so inside hangar one ShadowBudget spends **1 view on every level** for the hangar. Compatibility: ShadowBudget is off there; WebProfile keeps up to 4 shadowed lamps per zone, the hangar has 1. Tested (`test_one_shadowed_spot_within_shadow_budget`).

### For section 4 (the flight render profile)

The emissive lamp meshes the pilot must see from the air are `BakedMultiMesh` nodes under `AirfieldLights/RunwayLights` (`EdgeWhite`, `EdgeAmber`, `ThresholdGreen`, `EndRed`, `Approach`, `ApproachBar`) and the beacon's lenses (`AirfieldLights/BeaconPivot`), all in the node group **`airfield_glow`** (`AirfieldLights.GLOW_GROUP`), meta `af_glow` = their kind. They have no visibility range. Their material is one shared `StandardMaterial3D` per kind (`AirfieldLights.glow_material(kind)`), so a far glow card can copy colour and on/off from it.

### The lead's request: the approach lane

- Felled: MapAirfieldGen's forest loses every spruce and birch in `APPROACH_LANE` = x -44.5..-20, z 56..76 (they become stumps, 0.4 m; bushes and rocks stay); gen_map00's edge tree line loses its trees there through `tree_gaps()` (the same RNG draws, so the rest of both lines stays where it was). Tree counts: airfield forest 225 -> 202 spruces (birches 46, bushes 61 unchanged).
- Inside the grounds' fence (x -20..0) on the axis: nothing instanced over 2 m (the smoke reports 0); the grounds' south edge is z 64, so most of the lane's width (z 64..76) is outside the grounds anyway. Nothing inside the fence was moved.
- Approach lights: a centre row of single lamps on 0.5 m posts at x -48, -44, ..., -24 (z 66), a cross bar of seven at x -36, one light at x -46 and one at the bar; a green threshold bar 1 m beyond the east end, a red end bar at x -162.
- Colliders across the axis at x -44: the field's east edge wall is there (x -44, z 33.5..77, 6 m tall) but on layer 11 (`EDGE_LAYER = 1 << 10`) only, which the jet's ground mask (`1 | (1 << 8)`) does not see. `smoke_airfield` now casts rays along the axis from the strip's east end to the grounds' fence at 0.4 / 1.2 / 2.5 m on three lines with that mask: **clear** (a new check). Ground under the lane: a collider at y 0 all the way (the field's slab to x -43.5, then the old slab's ground body from x -44 to the fence), so the wheels roll off the concrete onto flat ground.
- The approach camera now flies in from the east (x +240, z 66, 100 m up, heading west): a black disc on master and after (the night fog, above). Added: `approach_full_*` (the same view with the capture aids `far_detail` + `fog_off`, `tools_src/capture_do.gd`: what the fog hides), `approach_close_*` (100 m up over x 0, looking west down the lane and the strip 50-160 m ahead) and `approach_final_*` (35 m up, 110 m east of the strip's end): after, the strip is a lit outline (two edge rows, the green threshold, the centre row and the cross bar) in the fog-black ground; before, nothing.

### Navmesh

The map's region (`Navigation`) and `NavigationBreachOpen` are unchanged byte for byte (`fe5a69b95bf1b74c`, `a0d0d253b5a3587f`, 1627 / 1676 polygons). `NavigationAirfield` 257 -> 308 polygons (`2f86ec6c41a2c4f4` -> `60c731ae62d0e32e`): the 19 hidden solids (benches, stoves, stands, the spare engine, the fuel cart, drums, shelves, the wing-panel rack, the platform, the stepladder, the work-light tripods) are in its bake (sliced at 1.6 m, `no_mantle`); all of them stand in the strips along the walls and behind the trailing edge, out of `H1_KEEP` (the jet, its fit spot at the nose and the tow path out of the door: x -80.9..-63.1, z 15..30, tested). The approach lights, the stumps and every lamp outside the field have no collider. Layout fingerprint (`tools/look/layout_fingerprint.py --diff`): only the new solids under `NavigationAirfield/Geometry` (22 bodies; the auto-named duplicates of sliced solids renumber), `AirfieldLights` and `Gameplay/AirfieldGenerator` (its `lamp_paths` emptied) differ.

## Numbers

### Luma (mean, Rec. 709 on the saved sRGB, 0-255; black = share of pixels under 16)

| view | before | after | change | black % before | black % after |
|---|---:|---:|---:|---:|---:|
| approach_100m_day | 144.8 | 150.6 | +5.8 | 0.0 | 0.3 |
| approach_100m_night | 40.5 | 39.3 | -1.2 | 15.1 | 15.1 |
| approach_close_day | 131.6 | 131.3 | -0.3 | 0.0 | 0.0 |
| approach_close_night | 35.7 | 35.7 | +0.0 | 26.2 | 26.2 |
| approach_final_day | 129.2 | 129.3 | +0.1 | 0.0 | 0.0 |
| approach_final_night | 27.2 | 27.1 | -0.1 | 41.3 | 41.3 |
| approach_full_day | 150.4 | 150.6 | +0.2 | 0.3 | 0.3 |
| approach_full_night | 44.6 | 46.6 | +2.0 | 4.4 | 4.2 |
| apron_day | 117.1 | 110.9 | -6.2 | 0.0 | 0.0 |
| apron_night | 19.2 | 27.2 | +8.0 | 57.1 | 50.2 |
| h1_back_day | 4.8 | 84.3 | +79.5 | 93.0 | 0.8 |
| h1_back_night | 3.0 | 78.0 | +75.0 | 94.8 | 1.0 |
| h1_board_day | 2.7 | 38.7 | +36.0 | 95.3 | 13.6 |
| h1_board_night | 2.4 | 35.9 | +33.4 | 95.6 | 16.8 |
| h1_door_day | 94.8 | 104.7 | +9.9 | 0.0 | 0.0 |
| h1_door_night | 25.6 | 64.0 | +38.4 | 58.9 | 20.5 |
| h1_inside_day | 8.1 | 67.1 | +59.0 | 91.0 | 3.4 |
| h1_inside_night | 2.3 | 52.8 | +50.5 | 95.3 | 12.3 |
| h1_jet_close_day | 2.2 | 74.3 | +72.1 | 95.3 | 0.1 |
| h1_jet_close_night | 1.2 | 69.5 | +68.4 | 97.6 | 0.1 |
| h1_trusses_day | 0.8 | 49.6 | +48.8 | 99.5 | 0.1 |
| h1_trusses_night | 0.3 | 45.8 | +45.4 | 99.7 | 0.7 |
| h2_dark_day | 0.6 | 1.0 | +0.4 | 99.4 | 98.7 |
| h2_dark_night | 0.2 | 0.2 | +0.0 | 99.6 | 99.5 |
| h2_lit_day | 1.5 | 48.3 | +46.9 | 98.8 | 13.7 |
| h2_lit_night | 0.6 | 45.7 | +45.1 | 99.4 | 10.3 |
| hut_day | 120.5 | 118.3 | -2.2 | 0.6 | 5.9 |
| hut_night | 28.2 | 34.2 | +6.0 | 46.9 | 37.9 |
| part_canopy_day | 126.5 | 127.7 | +1.2 | 0.0 | 7.7 |
| part_canopy_night | 37.2 | 44.3 | +7.1 | 38.0 | 30.5 |
| part_engine_l_day | 1.4 | 57.9 | +56.5 | 99.3 | 7.9 |
| part_engine_l_night | 0.7 | 57.1 | +56.4 | 99.6 | 0.9 |
| part_engine_r_day | 137.0 | 143.5 | +6.4 | 0.0 | 5.1 |
| part_engine_r_night | 34.9 | 39.2 | +4.3 | 36.6 | 36.6 |
| part_main_gear_day | 142.2 | 144.2 | +2.0 | 0.0 | 1.8 |
| part_main_gear_night | 36.2 | 42.4 | +6.2 | 32.8 | 24.4 |
| part_nose_gear_day | 139.2 | 148.1 | +8.9 | 0.0 | 3.2 |
| part_nose_gear_night | 34.9 | 36.7 | +1.9 | 31.7 | 31.2 |
| runway_mid_day | 112.0 | 123.9 | +11.8 | 0.0 | 2.6 |
| runway_mid_night | 18.8 | 23.4 | +4.6 | 59.7 | 51.8 |
| runway_west_dark_day | 131.6 | 139.4 | +7.7 | 0.0 | 2.8 |
| runway_west_dark_night | 30.2 | 28.9 | -1.3 | 38.3 | 38.9 |
| runway_west_day | 131.7 | 140.5 | +8.8 | 0.0 | 2.6 |
| runway_west_night | 30.4 | 32.3 | +2.0 | 38.2 | 35.4 |

Notes: the after `h1_*`, `apron` and `hut_night` views were re-shot after the last energy change (hangar one's shades 3.0 -> 3.6, its fill 5 -> 6); the rest are from the run before it (outdoors, unaffected). The day views' small new share of near-black pixels is the forest's shaded side under the noon sun, not new geometry. The `approach_*` views from far out barely change in mean luma: the lamps are a few pixels (look at the images). `approach_full_*` is a capture aid (`far_detail` + `fog_off`): what the night fog hides from the air.

### FPS (rendered, RTX 5090, 3440 x 1440 window, vsync off, no round running, 8 s per view)

| view (night) | High before | High after | Low before | Low after |
|---|---:|---:|---:|---:|
| h1_inside | 242.5 fps (4.12 ms) | 207.7 (4.82 ms) | 352.5 (2.84 ms) | 309.4 (3.23 ms) |
| h1_jet_close | 242.1 (4.13 ms) | 197.9 (5.05 ms) | 313.0 (3.20 ms) | 252.3 (3.96 ms) |
| apron | 207.6 (4.82 ms) | 230.6 (4.34 ms) | 274.2 (3.65 ms) | 303.1 (3.30 ms) |

The PC was shared with other workers' Godot runs (a dozen processes): one earlier after-run measured the apron on High at 8.3 ms and hangar one at 5.9-6.2 ms, with the beacon's beam feeding the volumetric fog at 1.4 (now 0.6); treat +-1 ms as noise. Inside hangar one the cost is about +0.7-0.9 ms on High (13 lamps, one spot shadow, the fog volume, the motes, the probe) and +0.4-0.8 ms on Low. Draw calls +80 in hangar one (359 -> 443 High), +76 on the apron. Measured with `capture.gd --fps=8` (vsync off, uncapped, no round running).

### Cost

Lights: +37 (`AirfieldLights`), -6 (T-295's hangar and runway-end lamps); one shadowed spot. Meshes: the static dressing merges into the airfield's per-material bake (1,667 -> 1,738 meshes merged; T-295 merged its own); the unmerged runtime pieces are 6 dome MultiMeshes, ~30 small glow meshes, the board, the beacon and the work-light heads. Colliders: +22 static bodies (19 solids, 3 sliced twice), all under `NavigationAirfield`. Reflection probe: one, `UPDATE_ONCE` (rendered once at load, 6 faces), box-projected, interior, no ambient. Sounds: 2 generated WAVs (5.8 s).

## Files

- generator: `gravelight/tools_src/gen_map00_airfield.gd` (only this generator; `gen_map00.gd` untouched); the regenerated `gravelight/maps/map00_crossroads/map00.tscn`
- runtime: `gravelight/world/airfield/airfield_lights.gd` (new), `data/gravelight/airfield_lights.json` (new)
- sound: `gravelight/tools_src/gen_audio_hangar.py` -> `gravelight/audio/sfx/hangar/` (LICENSE.txt, SOURCE.txt), `data/gravelight/audio.json` (+2 keys at the end)
- tools: `tools_src/capture.gd` (`--fps=S`), `tools_src/capture_do.gd` (`far_detail`), `tools/look/hangar_luma.py`, `data/gravelight/capture_cams.json` (set `u23_hangars`)
- tests: `gravelight/tests/unit/test_u23_airfield_lights.gd` (new, 16), `gravelight/tools_src/smoke_airfield.gd` (+2 checks: the roll-off, the lane; and a report of tall things just inside the fence)

## Not done / open

- The approach view the lead asked for (100 m up, 290 m east, looking west) shows a black disc on master and after: the map is swallowed by the night's **distance fog** (proved by `approach_full_*`: with the fog off the map is there; lifting DetailRange's 232 cut-offs alone changes nothing). That is section 4's (height fog / flight profile). My lamps are `disable_fog` so they cut through it, but at that range they are 1-2 px: section 4's far glow cards should read the `airfield_glow` group.
- Hangar one's wide interior views sit at 46-53 with today's night values (target 50-80): the lead re-measures after section 7.
- The runway's concrete stays dark at night by design (the lamps outline it); its material is the worn floor concrete now (`fl_floor`).
- The main gear part's two legs still float either side of a small pallet (T-295's `Ho229Part` look); left for section 5's new model.
- Compatibility (browser) was not rendered: there the FogVolume and motes are off and two additive cards stand in for the shafts (code path only); WebProfile keeps the one spot shadow.
- The flicker-up and hum were checked by unit test and by ear in no run (captures are silent).
- For the lead to wire: section 4 can take `get_tree().get_nodes_in_group(AirfieldLights.GLOW_GROUP)` for its distance glow; `AirfieldLights.glow_material(kind)` gives each kind's colour and on/off energy.
