# T-387: more detailed big models (UPDATE 28 item 6, wave 2)

Branch `u28-7-models`, base `u28-lead` 8e20441c. Worktree `.wt/u28-crucible`.

## DECISIONS paragraph

T-387, 2026-12-03: UPDATE 28 item 6, the big models (branch u28-7-models). Done in the brief's order, stopped
cleanly after the second of four. **GRAVELIGHT ONE at night** (the owner: "as dark as the sky behind it"): a material
fix, no geometry, no light, no change to the sky, the moon or the hour. WSL frames from the inn's door and five sides
showed why: the olive skin (#3b3e27) reads near-black under the moon, the fin and the hull's upper line vanish into the
treeline and the sky, only the snow line on the roof and the fire's glow at the wing root say "aircraft". The crashed
model's outer skin (c47_od/ng/metal/black/yellow/exhaust/char and the markings; a real model's own textures too when
the owner's download is built) now gets, from data/gravelight/c47_wreck.json `night`, through C47Art.apply_night on
its own material copies (the cutscene's intact C-47 and the cabin lining keep theirs): the paint bleached unevenly
toward a pale grey-olive (fade 0.34, by day too: weathered, paler than the sky), a faint cold rim of sky light on the
silhouette at night (rim 3.0, #8ca3db, power 2.5; x (1 - gl_daylight), the same idea as T-337's zombie rim, so it
goes with the day cycle), the sky's faint fill on the faces the moon misses (fill 2.0, night only; 0.6 did not show
in the frames), the moon on the snow lying on it (sheen 0.7), and the snow lying further down the fuselage's curve
(snow_reach 0.22). The far impostor (from 120 m) gets a matching outline and lift at night. The fire
was already lit (WreckFire / WreckFire2 / WreckGlow / CabinGlow in gen_map00): no lamp was added (no new omni light,
none with shadows: the Map 0 FPS lesson). **Kaltenbrunn's locomotive and boxcar**: rebuilt as RailStock models built
in code at load (gravelight/world/railyard/rail_stock.gd + stock_mesh.gd, data/gravelight/rail_stock.json), placed by
gen_map01 (_rail_stock) where the boxes were, inside their unchanged colliders. The locomotive is a works tank engine
(the old one's size and layout): plate frames, four coupled axles on spoked wheels with balance weights and crank pins,
coupling and connecting rods, slide bars, crosshead and a little valve gear, a pony truck, leaf springs over the
axleboxes, brake blocks and hangers, sand pipes, outside cylinders, boiler with smokebox, door, dart and hinges,
chimney, dome, sand box, bands, safety valves, whistle, handrails, riveted side tanks, the cab (spectacle plate with
glazed windows, open doorways with steps and grab rails, side windows, back plate, arched roof; inside the backhead,
firehole door, gauges, water glass, regulator, reverser, seats, coal space), buffer beams with buffers and screw
couplings, three lamps, snow on the upper faces. The boxcar: solebars, headstocks, buffers, couplings, brake gear and
hose, two bogies (frames, axleboxes, springs, disc wheels), a planked body on an outside riveted steel frame with
diagonals, sliding doors on top and bottom rails with rollers and handles (the west one open, the crate in front of it,
a dark interior with a crate behind the door), steps, hand brake wheel, end ladder, an arched roof with its snow under
the bell's 3.75 m. Rivets are normal detail (a generated rivet-row normal map on UV2 in the riveted material copies),
not geometry; weathering is a vertex tint (soot round the chimney, dust and rust low down, streaks); the library's
locomotive black (0.02-0.16) is lifted 2.4x in the vehicles' copies so a riveted tank is not a black slab, and the
buffer beams' red is darkened 0.6x (the look pass had made them read as white slabs). Every tyre now
stands on the rail head (the old wheels sank 0.2 m through the rails); the driving wheels are 1.2 m. The loco's
lettering is now a works number ("WERK KALTENBRUNN 3"): the old "52 4471" copied a real class numbering. **How the map
was changed**: the way earlier passes did (T-239, T-272): gen_map01 edited and Map 1 regenerated. The generator is
deterministic apart from Godot's random node unique_ids (a base regen on 8e20441c differs from the committed scene only
in those); the navmesh is identical (test_u28_models' fingerprint [10 regions, 1148 vertices, 1053 polygons, vertex sum]
read from the base scene and after) and the Rail Yard colliders are the same boxes. **Not done**: Groom Lake's trucks
and bomber, the ships off Totenhafen (time). **Found, not changed**: the C-47's markings atlas (T-211) carries an RAF
roundel, fin flash and "C-47 SER. KQ913 R.A.F." — real national insignia and a real maker's designation, against this
update's rule; it was a recorded T-211 decision, so it is flagged for the owner, not removed.

## What I found

- **The C-47 at night (AFTER, final).** From the inn's door the wreck now reads as a pale grey-olive aircraft with a
  lit roof line and its windows (c47_inn_door_night). On the east and north flanks, which were black, the olive
  paint, the windows and the torn holes now show, dim but not glowing (c47_east_night, c47_north_night). The cabin
  holes stay dark (the lining has no night look), which keeps the contrast. Tuning steps, all in the frames: fill 0
  (after), 0.6 (after2/after3: no visible change), 2.0 (after4: final). The west/south "after" frames are from the
  first pass (fill 0); with the final values they can only be a little lighter on the shaded faces.
- **The rail stock (AFTER).** Powered (as a player sees it after the switch), the locomotive's riveted tank panels,
  spoked wheels, rods and slide bars read clearly; the boxcar shows its planks, frame and diagonals. Unpowered at night
  both are dark masses, as the old ones were (the yard's light is the floods). By day the locomotive's west side
  stands in shade and is very dark in the Compatibility renderer even after the paint lift; the card's ambient light
  is unseen.

- **The C-47 at night (BEFORE frames).** From the inn's door the wreck is a black shape with a lit snow line; from
  the east and north (the sides the moon does not reach) the fuselage is as dark as the treeline behind it, the fin
  is lost against the sky. The fire's glow at the wing root is the only warm light and it only reaches the wing and
  the ground. By day the olive was also very dark (#3b3e27 under the grade).
- **The rail stock (BEFORE).** The locomotive was a cylinder on a slab with eight wheel discs, two posts and a cab
  box; the boxcar a red box with posts. The wheels sank 0.2 m into the rails, the loco's number copied a real
  class numbering. At night with the power off the yard is near-black (the floods need the power).
- **Insignia (not mine to remove, flagged).** The wreck's markings atlas (assets/ours/world/c47_crashed/
  model_decals.png, T-211) carries an RAF-style roundel (seen on the fin in c47_east_day), a fin flash and
  "C-47 SER. KQ913 R.A.F."; a crate by the wreck reads "U.S." (c47_south_night). Both predate this update and were
  decisions then; this update's rule says no national insignia or real makers' designations. The owner decides.

## Numbers

Triangles and draw calls per model (the models themselves; counted by test_u28_models / stats.json). The old rail
stock was primitives merged into Map 1's StaticBatches by material and 22 m cell, so it shared its draw calls with
the other dressing in those cells; its triangles are counted from gen_map01's primitives (box 12, Props cylinder 72,
ball ~132).

| model | before tris | before draws | after LOD0 tris / draws | after LOD1 (34-160 m) tris / draws |
|---|---|---|---|---|
| C-47 wreck (crashed LOD0) | 44,569 | as before | 44,569 / unchanged (same surfaces, own material copies) | LOD1 14,704, LOD2 6,752, card past 120 m: unchanged |
| Locomotive | ~2,630 (17 boxes, 30 cylinders, 2 balls) | 7 materials in shared batches | 12,290 / 12 | 5,314 / 7 |
| Boxcar | ~1,140 (23 boxes, 12 cylinders) | 6 materials in shared batches | 6,876 / 7 | 3,208 / 6 |

Budgets in the test: locomotive 22,000, boxcar 10,000, at most 13 surfaces, LOD1 under half of LOD0.

Whole-frame draw calls and frame time in the WSL software renderer (llvmpipe; the ms are not the card's, only the
before/after difference means anything):

C-47 (map00, same cameras, before -> after):

| camera | draws before | draws after | frame ms before | frame ms after |
|---|---|---|---|---|
| c47_inn_door_night | 2,456 | 2,571 / 2,418 (final) | 382 | 387 / 409 |
| c47_west_night | 506 | 501 | 204 | 211 |
| c47_south_night | 1,215 | 1,173 | 307 | 298 |
| c47_east_night | 8,077 | 8,420 / 8,358 (final) | 722 | 709 / 717 |
| c47_north_night | 6,128 | 6,433 / 6,386 (final) | 708 | 710 / 687 |
| c47_west_day | 498 | 498 | 214 | 210 |

The wreck draws the same surfaces as before (its night materials are copies, one per slot, in place of the shared
ones), so the spread is the snow and fire particles' timing between runs, not the change.

Rail yard (map01):

| camera | draws before | draws after | frame ms before | frame ms after |
|---|---|---|---|---|
| rail_tracks_n_night (both, 25 m) | 1,592 | 1,651 | 137 | 168 |
| rail_loco_west_night (loco, 6 m) | 463 | 494 | 96 | 105 |
| rail_loco_cab_night | 474 | 458 | 101 | 105 |
| rail_boxcar_nw_night | 992 | 1,022 | 111 | 133 |
| rail_east_lane_night | 822 | 804 | 109 | 114 |
| rail_between_night | 706 | 699 | 109 | 115 |
| rail_tracks_n_day | 1,605 | 1,651 | 138 | 145 |
| rail_loco_west_day | 472 | 503 | 95 | 104 |
| rail_boxcar_nw_day | 975 | 997 | 111 | 117 |
| rail_loco_west_power (base scene / after) | 507 | 501 | 119 | 112 |
| rail_loco_cab_power | 529 | 541 | 136 | 121 |
| rail_boxcar_nw_power | 1,010 | 963 | 115 | 119 |

About +30 draws and +5-10 % frame time in the software renderer where both vehicles are near (shadow passes
included); nothing where they are far (LOD1). The first camera of each run carries the warm-up (rail_tracks_n_power:
2,532 / 802 ms) and is left out.

Load cost: building both LODs when Map 1 loads, 191 ms for the locomotive (including the rivet normal map, made once)
and 75 ms for the boxcar (test_u28_models, headless, the owner's PC). Cached for the session, so a second load of
Map 1 pays nothing.

## Frames

In the worktree: `morning/screenshots/u28_models_c47/{before,after,after2}/` and
`morning/screenshots/u28_models_rail/{before,after}/`, `u28_models_rail_base/before/` (the powered views on the
old scene). Copied for the owner to `morning/screenshots/u28/models/` as `<camera>_before.png` / `<camera>_after.png`:
- **The C-47 at night**: `c47_east_night` and `c47_north_night` (the flanks the moon misses: the owner's fault),
  `c47_inn_door_night` (what a player sees first), `c47_west_night`, `c47_south_night`; by day `c47_west_day`,
  `c47_east_day` (the paler paint; the RAF-style fin marking is visible), `c47_north_day` (after only).
  The east/north/inn-door "after" frames are the final tuning (fill 2.0, worktree folder `after4`).
- **The rail stock**: `rail_loco_west_power` (riveted tank, spoked wheels, rods: the best close view),
  `rail_loco_cab_power`, `rail_boxcar_nw_power`, `rail_tracks_n_power` (powered night; "before" from the base scene),
  `rail_tracks_n_day`, `rail_loco_west_day`, `rail_boxcar_nw_day`, `rail_tracks_n_night`, `rail_between_night`,
  `rail_east_lane_night` (after only). The boxcar_nw / tracks_n_night / tracks_n_power / east_lane "after" frames
  predate the locomotive's paint lift (the boxcar is unchanged by it).

## Collision, navmesh, cover

- No collider, navmesh, cover or sight line was edited. The C-47 change is materials only (no triangle more; the
  test checks LOD0 is the build's 44,569). Map 0 was not regenerated.
- Map 1 was regenerated from gen_map01 the way T-239 and T-272 did. The only generator change: the boxcar and
  locomotive dressing primitives became two `RailStock_*` nodes (dressing, no collision). The Rail Yard's
  colliders (Boxcar, Locomotive, Prop_B_LocoBuffers; LocoCab builds nothing) are the same boxes, checked by
  test_u28_models against their old centres and sizes.
- The navmesh: test_u28_models takes a fingerprint [regions, vertices, polygons, a weighted vertex sum to 0.01 m]:
  [10, 1148, 1053, 48578621] on u28-lead's committed map01.tscn and the same after the regeneration.
- Regenerating the base generator (8e20441c) gives a scene that differs from the committed one only in Godot's
  random node unique_ids (2,486 lines, all `unique_id=`), so the regeneration brought in nothing but my change.
- The models sit inside their colliders (test_rail_stock_stays_inside_its_colliders: the loco x +-2, z -7.71..7.26
  with buffers, tyres on the 0.22 m rail heads; the van x +-1.61 including its eaves, roof and snow under 3.4 so a
  bell still stands at 3.75). The chimney (4.28) and dome stand over the 3.8 collider top as the old ones did (4.41);
  the cab roof tops at 4.72 (old 4.83).
- One data row: data/look/_materials.json lost the tex_fix row of the old boxcar's red noise texture (the texture
  left with the boxes, and test_map01_edges checks every map01 row names a texture the scene has). The new models'
  red planks get the look pass's runtime fix for code-built noise textures (T-214) instead.

## Tests and smokes

- test_u28_models (new): 5/5. test_c47_wreck 6/6, test_map01_detail 15/15, test_map01_edges 7/7 (after the row
  above), test_map01_mechanics 8/8, test_map01_ambience 11/11. check_scripts: 1,315 scripts, 0 failed.
- Smokes (headless, Windows): 16 of 16 pass: smoke_map01, _opening, _perks, _reactive, _sherman,
  _survivors, _systems, _tower, _world; smoke_map00, _alive, _cellar_bay, _loop; smoke_wreck_collapse,
  smoke_wreck_pilot. No script errors. Logs in the worktree's `.smoke_logs/t387/`.
- The full unit suite was not run (the brief).

## Not done

- **Groom Lake's trucks and bomber**, **the ships off Totenhafen**: not started (time; "a finished model beats four
  half ones").
- The wreck's insignia (above): flagged, not changed.
- The rail stock's look on the owner's card (Forward+, real shadows) is unseen.

## What I could not see or check

- Every frame is from WSL + Xvfb, Godot's Compatibility renderer on llvmpipe (software). Nothing was seen on the
  real graphics card or in Forward+: the rim and fill are emission, so they will read the same, but the shadows,
  the glow and the grade differ; the FPS numbers are software numbers.
- First draw (for the lead): the RailStock materials (eight StandardMaterial3D copies with vertex colour, two with
  the rivet detail normal map) and the wreck's night ShaderMaterial copies are new pipelines. All are on screen or
  built at map load (the wreck at Map 0's start, the rail stock when Map 1 loads), none appears first mid-match,
  except that the rail stock's LOD1 materials are the same as LOD0's (no new pipeline at 34 m). Not measured on the
  card (gpu_bench needs the owner's leave).
- The powered rail frames on the old scene come from a temporary copy of u28-lead's map01.tscn
  (`_qa_map01_base.tscn`, deleted after the run).

## For the lead

- The C-47's skin include (c47_skin.gdshaderinc) is shared with c47_decal.gdshader; the night uniforms default to 0,
  so every other user of it (the intact cutscene aircraft, the cabin) is unchanged. No FRONT_FACING, no
  cull_disabled (T-211's Vulkan trap; the test checks).
- rail_stock.json's labels replace the "52 4471" number (a real class numbering) with "WERK KALTENBRUNN 3".

## Wiki

**The crashed plane at night (T-387).** GRAVELIGHT ONE no longer disappears into the dark. Its paint is
weathered paler. On a moonlit night its outline catches a faint cold edge of sky light, the snow on it shines, and
its shaded side keeps a little light. It looks the same in the far distance. By day it is the faded olive of a
plane that has stood in the snow for weeks.

**Kaltenbrunn's train (T-387).** The locomotive and the boxcar in the Rail Yard are real models now: spoked
wheels on the rails, rods and valve gear, a riveted boiler and tanks, a cab you can look into, and a planked
boxcar with its door slid open. They stand exactly where the old ones stood and block exactly the same space.

Developers: `data/gravelight/c47_wreck.json` `night` (the wreck's night look), `data/gravelight/rail_stock.json`
(LOD distances, weathering, rivets, lettering); capture sets `u28_models_c47`, `u28_models_rail`,
`u28_models_rail_base`.

## Morning report lines

- T-387 models: the crashed C-47 reads at night now. It has paler weathered paint, a cold sky-light edge, moonlit
  snow and a little light on its dark side. Frame: c47_east_night (before/after).
- Kaltenbrunn's locomotive and boxcar are detailed models (12.3k and 6.9k triangles, far versions from 34 m).
  Same place, same collision, the navmesh is identical.
- Not done: Groom Lake's trucks and bomber, the Totenhafen ships. The wreck still carries RAF and "U.S."
  markings from T-211: your call. Seen in software rendering only.

Five settings to tweak first:
1. `data/gravelight/c47_wreck.json` `night.rim`: the brightness of the wreck's sky-light edge at night (3.0).
2. `data/gravelight/c47_wreck.json` `night.fill`: the light on its shaded side at night (2.0).
3. `data/gravelight/c47_wreck.json` `night.fade`: how bleached the paint is, day and night (0.34).
4. `data/gravelight/rail_stock.json` `lod.lod1_m`: the distance where the train swaps to its far model (34 m).
5. `data/gravelight/rail_stock.json` `paint.loco_black`: how black the engine is (2.4 = weathered black; 1 = the
   library's near-black).
