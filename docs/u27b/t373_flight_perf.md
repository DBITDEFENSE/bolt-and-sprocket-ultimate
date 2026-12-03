# T-373: flight performance (UPDATE 27b section 1; the owner: "while flying theres some lag especially going fast")

Branch `u27b-1-perf`. Base: `u27b-lead` d5d97d38.

## DECISIONS paragraph (for the lead to paste)

**T-373 (UPDATE 27b section 1): the lag in flight was the bomb sight's prediction; the jet's marks are drawn from the
drawn jet; small things are cut in flight by their size on screen.** Measured first with a new headless tool
(`gravelight/tools_src/perf_flight.gd`: Map 0, a seeded 3.9 km track flown on a rail at 300, 600 and 900 km/h), then
fixed only what the numbers showed.

- **The cause: the bomb sight.** `JetBombsight.predict` ran every tick, from the moment the jet was in the air. It
  stepped the bomb's fall one physics step at a time and sampled the open country's height (GDScript noise, about 8 us
  a sample) at every step: 370 to 1,200 samples a tick, 2.6 to 14 ms in the micro-benchmark and up to 46 ms in a climb.
  It was worse when fast and high, because a faster bomb falls along a longer path (the "especially going fast" of the
  report). Now `predict` walks the same path in chunks from the step's closed form, which gives the same Euler points
  (`p_k = p0 + dt*(v0*S1 - g*dt*S2)`, with `a = 1 - drag*dt`, `S1 = a(1-a^k)/(1-a)`, `S2 = a/(1-a)*(k - S1)`). It
  samples the terrain step by step only where a chunk of the path comes under the **terrain cap**. The rays are
  unchanged (one per `chunk_s`). The point is the same (60 random cases: 0.002 m apart at worst; the 3 m test of
  T-365 still passes). The cost is now 0.1 to 0.9 ms a tick.
- **The terrain cap (`JetPerf.terrain_cap_box`).** Per 50 m cell, the highest the open country can stand: the highest
  sample of a 4x4 grid, plus the largest step between two neighbouring samples, plus 2.5 m (round 2; 6x6 and 1.5 m
  before; 12,000 random points, the closest 2.50 m over the ground). At most 3 cells are made a
  tick, then kept for the map. When a cell is not known yet the answer is INF, and the caller samples the ground as
  before. It is not used while a test swaps the terrain's function. Other sections may use it for their own ground
  queries (see Patterns).
- **What judders at speed (the drawing, not the cost).** The jet and the camera are drawn between ticks. The bomb
  sight's ring and the HUD's bomb mark, the rocket pip, and the lead marks were drawn from the tick's state, so they
  jumped back a tick's travel every tick against the drawn jet: 2 m at 125 m/s. Now they are drawn from the drawn jet
  (`JetFlight.xf_drawn()`, and `drawn_shift()` for points worked out on the tick). A falling bomb's mesh is drawn
  between its last two ticks. Measured at 144 Hz frames over a 60 Hz tick: the bomb sight's point moved by up to
  2 m a frame against the drawn jet, and now by 0.2 m (what is left is the point's own change from tick to tick).
  The bomb mesh had jumps of 2.08 m, and now moves smoothly. The gun marker, tracers and missiles were already
  interpolated. The demons (`nachtmahr.gd`, not mine) are drawn as the last step carried on at their velocity, which
  is smooth.
- **Small things in flight.** From the air, Map 0 gave the camera about 3,400 instances: about 2,500 of them are
  under 3 m, and most of those are hundreds of metres away. FlightView now gives every thing under
  `small_props.max_m` a cut-off at the distance where it is `min_px` pixels tall at 720p (2 px: a 1 m crate is drawn
  out to about 230 m). This applies whether or not the thing had a cut-off of its own. The values are applied as the
  flight camera comes on and put back exactly as it goes, like every FlightView value. What the pilot fights is never
  cut: the dead, the demons, and the jet targets (`JetPerf.fought`), plus the players and the jets. Nor is what is drawn
  at any distance on purpose: the airfield's lamps (`keep_groups`) and the burning town's fires. The cuts are written
  `per_frame` (500) a frame over the first frames of the flight camera; written in one go they made the boarding
  frame about 50 ms longer. The walk itself now costs 34 ms on the boarding frame, against 19 ms before (headless). The numbers are
  in `jet_perf.json` (`small_props`), and `on: false` turns it off. It lives in FlightView, not in a JetMods hook. A
  second writer of the same `visibility_range_end` driven from the hooks would race FlightView's exact restore on a
  bail-out: the camera changes before `jet_end`, so FlightView would see a foreign value and leave it, and then the
  walk would be drawn with the flight's ranges. JetPerf holds the rule and the switch; FlightView applies it.
- **Not a cause (measured).** Nodes built and visibility toggled along the track: 0.4 to 1.2 a second at every speed,
  with none in any worst frame. Rays a tick: 37 to 39, the same at every speed. The far country, the clouds, DetailRange,
  LightRange and ViewCells do not hitch at 250 m/s. FlightView's lifted cut-offs (T-334) cost only about 4 % of the
  air view's draw calls (WSL, below), so they stay.
- **Round 2: the jet's step from 2.2 to 1.15 ms a tick at 900 km/h.** With the bomb view closed, the bomb sight
  predicts in full 10 times a second (`jet_perf.json` `bombsight.predict_hz`). Between predictions it carries the
  point by the change of the closed-form drop from the jet then to the jet now (no rays, no terrain; the ring and the
  DROP cue follow it every tick). It predicts every tick with the bomb view open, and never with no bombs aboard. Bombs
  let go on carried ticks land 0.10 m from the mark at worst. On the carried ticks the terrain cap is warmed along the
  bomb's path. `Ho229Model.set_pose` no longer re-applies the damage patches when the damage did not change (0.29 to
  0.03 ms a frame, no look change). `bombsight.chunk_s` stays 0.25: 0.5 halved the rays but doubled a full
  prediction near the ground.
- **Gameplay is unchanged.** Same flight model, same hits, same bomb point. Walking play does not run any changed
  code: FlightView's profile is only on under the flight camera.

## Numbers

### Headless, the same seeded track (seed 373, demons on), `--jetperf=off` (the old sweep) against on

Frame times in ms. Each frame is one tick plus one process step (`--fixed-fps 60`), so a frame's wall time is the CPU
work. The PC was shared with four other workers. The run "after (alone)" is the earlier run with only this worktree
busy (`.smoke_logs/t373/after_1.log`, the same code for the prediction). The final back-to-back pair
(`final_off.log`, `final_on.log`) ran while another worker's WSL render was going.

| km/h | p50 before / after / after alone | p95 | p99 | max | frames over 16.7 ms | jet step us a tick | terrain samples a tick |
|---|---|---|---|---|---|---|---|
| 300 | 11.63 / 5.42 / 4.78 | 27.37 / 10.00 / 7.04 | 30.30 / 17.33 / 8.52 | 38.14 / 47.86 / 13.88 | 1597 / 70 / 0 | 9613 / 1814 / 1504 | 368 / 41 / 41 |
| 600 | 12.45 / 5.53 / 5.38 | 34.12 / 9.67 / 8.63 | 37.51 / 13.56 / 10.20 | 41.35 / 18.87 / 15.04 | 753 / 5 / 0 | 11133 / 2298 / 2201 | 376 / 47 / 47 |
| 900 | 12.34 / 5.39 / 5.43 | 38.54 / 8.99 / 8.87 | 45.32 / 11.04 / 10.68 | 50.16 / 14.00 / 14.31 | 545 / 0 / 0 | 11935 / 2212 / 2256 | 399 / 43 / 43 |

The 300 km/h "after" run's slow frames (47.9 ms at worst) are at 6 to 10 s, with physics at 15 to 30 ms and normal
terrain counts. That was the load from the other workers; the same frames run alone peak at 13.9 ms. Rays a tick:
37 to 39 in every run. Builds 0.4 to 1.2 a second and toggles 0.4 to 1.2 a second in every run.

The worst frames before were all on the climb leg: step 23 to 46 ms, with 650 to 1,217 terrain samples.

### Round 2 (the lead's second round, on u27b-lead with T-376 and T-377 merged): the jet's step under 1.2 ms

Before (the old sweep) / round 1 (alone, `after_1.log`) / round 2 (`r2_final.log`). All three are on the same seeded
track.

| km/h | jet step us a tick | p50 ms | p95 ms | p99 ms | max ms | frames over 16.7 ms | rays a tick | terrain samples a tick |
|---|---|---|---|---|---|---|---|---|
| 300 | 9613 / 1504 / **946** | 11.63 / 4.78 / 4.13 | 27.37 / 7.04 / 5.84 | 30.30 / 8.52 / 7.08 | 38.14 / 13.88 / 14.07 | 1597 / 0 / 0 | 37 / 37 / 17 | 368 / 41 / 19 |
| 600 | 11133 / 2201 / **1103** | 12.45 / 5.38 / 4.18 | 34.12 / 8.63 / 6.60 | 37.51 / 10.20 / 8.70 | 41.35 / 15.04 / 13.79 | 753 / 0 / 0 | 38 / 38 / 17 | 376 / 47 / 19 |
| 900 | 11935 / 2256 / **1146** | 12.34 / 5.43 / 4.23 | 38.54 / 8.87 / 6.55 | 45.32 / 10.68 / 8.75 | 50.16 / 14.31 / 11.69 | 545 / 0 / 0 | 39 / 39 / 17 | 399 / 43 / 19 |

What round 2 changed:
- **The bomb sight predicts in full only 10 times a second.** This is with the bomb view closed
  (`jet_perf.json` `bombsight.predict_hz`). With the view open it predicts every tick, and with no bombs aboard it
  does not predict at all (that was already so). Between predictions the point is carried by the jet's own change:
  the closed-form drop to the point's height (no rays, no terrain) moves from the jet then to the jet now, and the
  point moves with it (`JetBombsight.carry` / `flat_drop`). This covers position, velocity, climb and attitude. What
  it leaves out is how the ground changes under the moved point over at most 5 ticks.
  - The ring and the HUD's DROP cue follow the carried point every tick.
  - New test: bombs let go on carried ticks in a climbing turn, a diving turn and level flight land 0.10 m from
    the mark at worst (9 drops). T-365's 3 m test still passes.
- **The terrain cap is warmed on the carried ticks** along the bomb's path, which is a straight line seen from above.
  The next full prediction then finds its cells made, instead of sampling every step over ground it has not seen
  (the climb's worst frames were exactly that). Cells are now 4x4 samples (margin 2.5 m): 12,000 random points, the
  closest 2.50 m over the ground.
- **`bombsight.chunk_s` stays 0.25.** I tried 0.5: the rays halved, but a full prediction doubled (1,088 against
  548 us at 150 m), because longer chunks near the ground are walked step by step. So I put it back.
- **`Ho229Model.set_pose`** skips the damage patches and the skin's overlays when the damage dictionary did not
  change. The flight sends it every frame, and every frame walked the airframe's meshes to set their overlay. Now
  0.03 ms a frame instead of 0.29 ms. The overlay's `model_inv` still follows in `advance()`, so nothing looks
  different (`test_u23_ho229_model` 17/17, `test_u23_jet_damage` 11/11).
- **`JetFlight._read_input`:** the override path merges the Dictionary instead of looping over a fresh keys array (bot
  mode and the test pilot go through it). I left the key path alone: T-374 is editing it, and its InputMap and
  settings lookups cost a few microseconds in all.

Per call now (us; 125 m/s at 150 m / 450 m, 42 m/s at 150 m): the bomb sight's step, averaged over its 10 Hz cycle,
200 to 222 / 55 at low speed. JetFlight `_process` 93 to 106 (was 303 to 343). The model's set_pose + set_instruments
29 to 33 (was 213 to 288). `JetAssist.aim_pull` 35 to 45. `_instruct`'s ground ahead (3 `_ground_y`) 41 to 48.
`JetLandingMod` jet_step + jet_input 74 to 82.

**Bot mode's jet pilot (T-377, `JetBotPilot.tick`) costs 130 to 144 us a tick**, measured on the same jet state in
`perf_flight`'s micro table. **The fall (T-376, `fall_probe`): 68 to 163 us a physics frame on average** (6 falls: easy and direct, the defender pilot, seeds 1 to 3, 400 m; `.smoke_logs/t373/fall_probe.log`). The direct level costs about twice the easy one (more dives, more shots). The worst single frame is 2.1 to 2.6 ms; one fall's first frame took 67.8 ms, which is the scene starting up, not the fall.**

### Round 3: all five sections merged (u27b-lead 5e1181cf + the fix below)

Same track, the jet's step in us a tick. Columns: before / round 1 / round 2 / **all sections merged**
(`r3_all.log`, alone on the PC).

| km/h | jet step us a tick | p95 ms | max ms | frames over 16.7 ms | rays a tick | terrain samples a tick |
|---|---|---|---|---|---|---|
| 300 | 9613 / 1504 / 946 / **1071** | 27.37 / 7.04 / 5.84 / 5.89 | 38.14 / 13.88 / 14.07 / 12.41 | 1597 / 0 / 0 / 0 | 37 / 37 / 17 / 20 | 368 / 41 / 19 / 21 |
| 600 | 11133 / 2201 / 1103 / **1153** | 34.12 / 8.63 / 6.60 / 6.41 | 41.35 / 15.04 / 13.79 / 12.37 | 753 / 0 / 0 / 0 | 38 / 38 / 17 / 19 | 376 / 47 / 19 / 21 |
| 900 | 11935 / 2256 / 1146 / **1205** | 38.54 / 8.87 / 6.55 / 6.32 | 50.16 / 14.31 / 11.69 / 11.12 | 545 / 0 / 0 / 0 | 39 / 39 / 17 / 19 | 399 / 43 / 19 / 20 |

The merged sections add 50 to 125 us a tick. Most of it is ground avoidance's ray and profile (T-374). The step is
1.07 to 1.21 ms a tick, at the 1.2 ms target at 900 km/h.

**Each mod's cost a tick, level flight with nothing happening** (`perf_flight` micro, jet_input + jet_step, 125 m/s
at 150 m / 450 m, 42 m/s at 150 m):

| mod | us a tick |
|---|---|
| JetControlsMod (T-374: the key strip + ground avoidance) | 87 / 77 / 73 (ground avoidance is nearly all of it; the strip's step 3) |
| JetFlakMod (T-375), idle inside the ring | 9 / 9 / 5 |
| JetFlakMod under aimed fire (`smoke_jet_flak`) | mod mean 58, median 38; FlakBurst mean 44, median 11 a frame |
| JetBailoutMod (T-376), idle | 7 / 5 / 4 |
| JetBotPilot (T-377), bot mode off | 0 (it is not made). On: 125 to 132 |
| TotenvogelJetMod, idle | 4 / 4 / 3 |
| JetLandingMod | 70 / 66 / 77 |
| JetWeapons (with the bomb sight's 10 Hz cycle) | 419 / 253 / 298 |

No new section costs more than 150 us a tick in level flight. JetWeapons does (T-365's file): the bomb sight is
about half of it (217 us averaged over its cycle at 150 m: a full prediction every sixth tick plus the carry), and the
rest is the lock and the targets' scan. That is not a plain waste, so I left it.

**The cause of the extra predictions (item 1).** `JetControlsMod.under_nose` (T-374's bomb-row pulse) asked
`f.bomb_point()` every `refresh_s` (0.25 s). It runs after the jet has moved, so the sight's point was a tick old.
`bomb_point()` then made a full prediction on top of the sight's own: 2 extra in the test's 20 ticks. With the bomb
view closed, the same call put a full prediction every 15 ticks on top of the 10 Hz ones. Now `under_nose` reads
`JetWeapons.sight.impact`, the carried point, which is at most a tick (2 m) old against a 70 m radius
(`gravelight/world/jet/jet_controls_mod.gd`, `under_nose`, 4 lines). The test was right and stays as it was.

**What the pilot sees 1,600 m out (item 3).** Rendered under WSL (llvmpipe, the high preset, 1280x720, the render
lock): `perf_flight --far[=M]` puts the jet due south of the centre, holds the chase camera on the asked heading, and
saves a frame and the counts with the flight's far plane (2,100 m), then with it at M (3,200 m). The frames are in
`.smoke_logs/t373/far/` (git-ignored); the log is `wsl_views_high___far_3200.log`.

| where | draw calls / primitives, far 2,100 | far 3,200 | what the frames show |
|---|---|---|---|
| 1,600 m, 300 m up, looking home | 1270 / 889k | 1270 / 889k | the same frame: woods, the map hidden in the fog (fog end 2,000 m) |
| 1,600 m, 300 m up, looking out | 142 / 43k | 141 / 43k | the far range's foothills in the fog, no edge of the world |
| 1,600 m, 900 m up, home / out | 1267 / 142 draw calls | 1269 / 142 | the same frames |
| 2,200 m (the forced turn's swing), 300 m up, looking home | 174 / 107k | 1274 / 890k | the woods in front the same; with 3,200 a few lamp cards and a mast tip show as dots at the horizon |
| 2,200 m, 900 m up, looking home | 154 / 56k | 1277 / 891k | as above |
| 2,200 m, looking out | 142 / 43k | 142 / 43k | the same frames |

At 1,600 m nothing is cut: the far plane (2,100 m) is past the fog's end (2,000 m), and the frames are the same with
3,200 m. Looking out, the far country's edge (3,400 m from the centre) is behind the range and the fog. **So I left
`far_m` and `far_country.cards_max_r` as they are.** Only once the forced turn swings the jet past about 2,000 m does the
map itself fall past the far plane. Then a few of the airfield's lamp cards and a mast tip are cut. With the far plane
at 3,200 m they show as dots at the horizon, and the map's 1,100 draw calls (890k primitives) are drawn as well,
fully fogged. That is not worth it by day. At night those lamps are the way home: if the owner wants them, set
`flight_view.json` `far_m` to 2,600. That costs about 1,100 draw calls a frame, but only while the jet is more than
2,000 m out looking home.

### Walking play (`perf_map00`, headless: 24 zombies chasing the god-mode player in the taproom, 15 s measured)

On the final head, four runs back to back, alternating `--jetperf=off` (all of this section's switches held off,
the old bomb sight sweep) and on (`perf_map00` now takes the switch; logs `.smoke_logs/t373/map00_*.log`):

| run | avg FPS | worst frame ms | frames |
|---|---|---|---|
| off | 144.9 | 12.4 | 2174 |
| on | 144.8 | 12.4 | 2172 |
| off | 144.9 | 6.9 | 2173 |
| on | 144.9 | 6.9 | 2173 |

The average sits at the game's frame cap (about 145) in every run, so it says only that no run fell below it. The
worst frames match pair by pair. Walking play did not get slower: none of the changed code runs on foot (FlightView's
profile and the bomb sight are only on in flight). The parked jets' model gets the same `set_pose` check and only
saves work.

### Per call, the jet held at a state (us, `perf_flight` micro, 125 m/s at 150 m / 450 m, and 42 m/s at 150 m)

| part | 125 m/s, 150 m | 125 m/s, 450 m | 42 m/s, 150 m |
|---|---|---|---|
| bomb sight predict, before (old sweep) | 5850 | 14119 | 2562 |
| bomb sight predict, now | 500 (22 rays, 13 samples) | 845 (40 rays, 22 samples) | 93 |
| JetWeapons.jet_step (mostly predict's rays) | 760 | 942 | 366 |
| `_read_input` | 220 | 247 | 137 |
| `_instruct` | 145 | 113 | 56 |
| JetFlight `_process` (a frame) | 329 | 303 | 338 |
| of which Ho229Model set_pose + set_instruments | 213 | 257 | 216 |
| of which JetCamera.follow | 28 | 25 | 25 |
| JetHud `_process` | 80 | 57 | 85 |
| `hud_readout` | 76 | 75 | 91 |
| JetLandingMod.jet_step + jet_input | 65 | 70 | 68 |
| `_ground_y` (ray + terrain) | 11 | 15 | 11 |

### Render statistics under WSL (llvmpipe, Vulkan, 1280x720, the high preset; render counts do not depend on the GPU)

Draw calls / objects / primitives in the frame, then the shadow pass. "Before" is the same frame with the small cut
taken off (FlightView as it was after T-334). "Ground cut-offs" puts every cut-off back to its ground value: the
T-334 lift costs about 4 %. Log: `.smoke_logs/t373/wsl_views_high_final.log`.

| view | now | before T-373 | ground cut-offs | shadow pass now / before |
|---|---|---|---|---|
| on the ground at the strip (walking camera) | 60 / 60 / 146k | 61 / 61 / 146k (the first run) | (same) | 12 / 12 |
| 150 m, looking along | **1,869** / 2,441 / 1,046k | 2,741 / 4,018 / 1,258k | 2,623 / 3,894 / 1,221k | 516 / 601 |
| 150 m, looking down | **2,033** / 2,789 / 1,117k | 2,762 / 4,021 / 1,273k | 2,621 / 3,876 / 1,235k | 844 / 982 |
| 500 m, looking along | 217 / 225 / 142k | 221 / 236 / 145k | 221 / 236 / 145k | 403 / 588 |
| 500 m, looking down | **1,416** / 1,497 / 932k | 2,727 / 3,981 / 1,229k | 2,620 / 3,872 / 1,193k | 412 / 596 |

This run came before the keep list (airfield lamps, town fires) and the per-frame writing; those add back a few dozen
instances at most. From the air the small cut takes 27 to 48 % of the draw calls and 39 to 62 % of the objects, and up to a third of
the shadow pass. On the ground nothing changes, because FlightView is off there.

Draw census (headless, `perf_flight --views`; it counts every visible instance in the frustum and inside its range):
from the air about 3,440 instances (855 cast shadows, 180 multimeshes). By the longest side of the box: under 1 m
1,480, 1 to 3 m 1,008, 3 to 8 m 348, 8 to 20 m 375, over 20 m 235. The small ones are mostly Gameplay boxes and
cylinders (wall-buy and prop parts), ShadowProp shadow casters, CPU particle emitters, the Dressing multimeshes,
Label3Ds, lanterns, the airfield's light boxes and bits of the Landscape.

### Walking play (headless `perf_flight --walk`, 24 zombies, 1,200 frames)

The switches off: avg 6.12, p95 8.04, p99 8.80 ms. On: avg 6.46, p95 8.40, p99 9.13 ms. No walking code changed. The
difference is the load from the other workers (the two runs were a minute apart on a shared PC). The ground view under
WSL is the same before and after: 61 draw calls in the first run, 60 in the last.

## What was built, where

- `gravelight/tools_src/perf_flight.gd/.tscn`. Headless:
  `"$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/perf_flight.tscn -- [--speeds=300,600,900] [--seed=373] [--demons=on|off] [--jetperf=on|off] [--walk] [--views] [--preset=high]`.
  - It flies a rail with the real flight's step, process and HUD, timing each one.
  - Per run it reports p50, p95, p99 and max, the jet script ms, step us a tick, rays and terrain samples a tick,
    builds and toggles a second, physics ms, the 10 worst frames with what happened in them, and per-leg numbers.
  - It also prints the micro table and one RESULT line. A full run takes about 4 minutes.
  - `--walk` is the walking check.
  - `--views` gives the draw census, and under WSL the render statistics, with three states per air view: as now,
    without the small cut, and with every cut-off as on the ground.
- `tools/wsl_perf_flight.sh [preset]` runs the views under WSL + Xvfb with the render lock. Its log is
  `.smoke_logs/t373/wsl_views_<preset>.log`.
- `gravelight/world/jet/jet_perf.gd` (`JetPerf`) and `data/gravelight/jet_perf.json` hold:
  - the counters (rays and terrain samples; the flight's ground queries count there);
  - the terrain cap;
  - the small-thing rule (`small_reach`, `small_cut`, `fought`);
  - `JetPerf.disabled` (the A/B: the old sweep, no small cut).
  The `jet_mod` slot stays empty, because nothing needs a hook.
- `jet_bombsight.gd` has `predict` (chunked), `predict_stepwise` (the old sweep, kept behind the switch) and
  `impact_drawn()`. The ring is placed at the drawn point.
- `jet_flight.gd` (small changes):
  - the counters;
  - `xf_drawn()` and `drawn_shift()`;
  - `frac_override` (tests);
  - the lead readout taken from the drawn jet;
  - `JetBomb` draws its mesh between ticks.
- `jet_target_hud.gd` and `jet_hud.gd`: the bomb mark, rocket pip and leads are drawn from the drawn jet.
- `flight_view.gd`: the small cut inside `_lift_cutoffs`, written a share a frame (`_drain_small`), with `small_cuts()`
  (tools) and `enter_cut_us`. `_put` now finds a node's saved entry through an index instead of scanning the list
  (it is called about 3,000 times on Map 0).
- Tests: `test_u27b_perf.gd` (new, 9 tests) and one assert in `test_u23_flight_profile.gd`. The generators' 2 m batch is
  now "lifted past 400 m" instead of exactly 0, because it is cut at 2 px.

## Tests and runs (all green)

- Round 3, on u27b-lead 5e1181cf with the `under_nose` fix: `test_u27b_perf` 11/11, `test_u27b_key_hints` 9/9,
  `test_u27b_controls` 8/8, `check_scripts` 1,304 scripts 0 failed; `smoke_jet_weapons` + `_online` PASS,
  `smoke_jet_flak` PASS.
- Round 2, on the final head: `test_u27b_perf` 11/11 (275 asserts), `test_u27_weapons` 22/22, `test_u23_ho229_model`
  17/17, `test_u23_jet_damage` 11/11, `test_t295_flight` 20/20, `test_u27_totenvogel` 27/27, `check_scripts` 1,290
  scripts 0 failed. Smokes: `smoke_jet_weapons` PASS (it failed once on the first round-2 head: the DROP cue was only
  worked out on full predictions, so it was stale at a carried drop; fixed in caa067a2, then PASS),
  `smoke_jet_weapons_online` PASS, `smoke_autoland` PASS, `smoke_totenvogel_online` PASS, `smoke_jet_flight` PASS
  (361 s).
- Round 1: `test_u27b_perf` 9/9, 251 asserts:
  - the chunked prediction against the old sweep over 60 random states of the real terrain (0.0016 m worst; terrain
    samples 1,048 against 33,028);
  - the rocket path without drag;
  - the cap is never under the ground (3,000 points);
  - the cap is unknown past the budget and for a test's terrain;
  - the old sweep stays behind the switch;
  - the bomb sight's point at 144 Hz over 60 Hz (0.22 m against the raw 2 m sawtooth);
  - the bomb mesh between ticks;
  - the lead from the drawn jet;
  - the small cut on in flight, off on landing and with the switch off, and never on a jet target or an airfield
    lamp.
- `test_u23_flight_profile` 12/12. `test_u27_weapons` + `test_u27_weapons_targets` 22/22 (the bomb sight's 3 m test
  included). `test_u23_jet_gunnery` 7/7. `test_t295_flight` 20/20. `test_u27_totenvogel` 27/27. `check_scripts`: 1,276
  scripts, 0 failed.
- Smokes:
  - `smoke_jet_flight` PASS (344 s; run again after the last FlightView change: PASS, 361 s);
  - `smoke_jet_weapons` PASS, with `smoke_jet_weapons_online` PASS (the filter caught it);
  - `smoke_autoland` PASS;
  - `smoke_totenvogel_online` PASS.
- No per-tick allocation test. The chunked walk allocates nothing per step (scalars and Vector3s only); the old sweep
  did not allocate either. The real cost was the samples, not allocation, so nothing was pinned.

## Not done (measured, left)

- **Round 2 did the model** (the damage branch was 0.26 of its 0.29 ms; the rest is now 0.03 ms a frame).
- **`_read_input` (0.15 to 0.24 ms a tick) and `_instruct` (0.07 to 0.16 ms)** in `jet_flight.gd`: round 2 only
  replaced the override path's keys loop. The key path's InputMap and settings lookups cost a few microseconds in
  all, and T-374 is editing it, so I left it. Their real cost is JetAssist's aim pull (35 to 45 us) and
  `_instruct`'s three ground rays ahead (41 to 48 us), both gameplay.
- **The bomb view open still predicts every tick** (0.55 ms at 150 m, 0.9 ms at 450 m, at 125 m/s). It is how the
  aim stays exact while the player is aiming; the step there should be about round 1's, 1.5 to 2.2 ms a tick (not measured on its own: `perf_flight` flies with the view closed). Lowering it is the owner's
  call (`predict_hz` does not apply there).
- **The bomb sight's rays on a full prediction: 22 to 40** (one per `chunk_s` = 0.25 s of fall). Tried 0.5 in round 2:
  slower overall, put back. A per-tick ground memo for `_ground_y` / `hud_readout` / the camera's ground function was not built: it
  is 11 to 15 us a call, which is too small to matter.
- **No flight shadow distance change.** FlightView already sets the sun per Shadows setting (T-334). The census
  shows 855 shadow casters, and the WSL shadow pass for the air views is in the table. The small cut also drops small
  shadow casters past their range.
- **Demons are drawn as their last step carried on at their velocity.** This is smooth, not a sawtooth, so nothing
  was needed.

## What to try on the real GPU (in this order)

1. **Fly a fast lap at 900 km/h:** low over the village, then climb steeply. Is it smooth now? Then do the same with
   the bomb view open (it predicts every tick there). If only the bomb view stutters, that is the one place left.
2. **If anything still stutters, set the Shadows setting one step lower and fly the same lap.** In flight, the sun's
   shadow cascades follow that setting (`data/gravelight/flight_view.json`, `sun`). On a CPU-bound PC, shadow draw
   calls are the next suspect: the air view's shadow pass is 400 to 850 draw calls.
3. **Look for props popping in or out from the air** (crates, lanterns, signs). If they show, set
   `data/gravelight/jet_perf.json` `small_props.min_px` from 2.0 to 1.5. To compare with the cut off, set
   `small_props.on` to false.
4. **If the air view still feels heavy and nothing pops,** raise `small_props.max_m` from 3 to 5. That cuts more
   from the air.
5. **If the bomb ring looks late in hard turns,** raise `jet_perf.json` `bombsight.predict_hz` from 10 towards 20.
   The cost is about 0.09 ms a tick per 10 Hz.
6. **At night, out past the flak's line looking home,** the airfield's lamps drop out of sight beyond about 2 km
   (the far plane). If you want them as the way home, set `data/gravelight/flight_view.json` `far_m` from 2100 to
   2600 (about 1,100 more draw calls, only while out there looking home).

## What only the owner's GPU window can tell

- Whether the lag is gone at 900 km/h on the 5090. Headless frames now never pass 16.7 ms at 600 to 900 km/h, alone.
  What is left is render-thread cost, which headless cannot see.
- Whether the small cut shows at all: things popping in or out at about 2 px on a 1440p or 4K screen. If it shows,
  raise `min_px` towards 1.5 or lower `max_m`.
- The render thread's time for the air view's draw calls (the table above, counts only) on the real driver.
- Judder: the bomb ring and the marks should now sit still on the ground under a fast jet at 144 Hz.

## Patterns and helpers for the other sections

- **`JetPerf.terrain_cap_box(ax, az, bx, bz)` / `terrain_cap(x, z)`.** Skip the open country's height samples
  wherever your path or point is above the cap. This is for the flak's fuse heights (T-375), the fall's ground search
  (T-376) and the bots' (T-377). INF means not known: sample as before.
- **Count your ground queries.** Add `JetPerf.rays += 1` / `JetPerf.terrain += 1` next to them, and `perf_flight`
  shows them a tick.
- **Draw world marks from the drawn jet.** Use `flight.xf_drawn()`, and add `flight.drawn_shift()` (flat) to any point
  you worked out on the tick that moves with the jet. Draw a projectile between its last two tick positions
  (`JetBomb._process`), as JetGunnery and JetMissiles do.
- **A one-off sweep at flight start goes in FlightView-style enter/exit with an exact restore.** Do not write the same
  property from a JetMods hook (the bail-out race above).

## Wiki

### Flight performance

The jet's bomb sight now works out where a bomb would land about ten times more cheaply. That was most of the lag in
the air: it got worse the faster and higher you flew, because the bomb's fall is longer. The bomb ring on the
ground, the bomb and rocket marks on the HUD and the lead markers are now drawn where the jet is drawn, so they no
longer shake at speed, and a falling bomb moves smoothly. From the air, small props (crates, lanterns, signs) are
only drawn while they are big enough to see on screen; anything you shoot at is always drawn.

Settings to try first:

| what | file | key |
|---|---|---|
| how small a prop can be on screen before it is not drawn in flight (pixels at 720p) | `data/gravelight/jet_perf.json` | `small_props.min_px` (2.0) |
| what counts as a small prop (metres, the longest side) | `data/gravelight/jet_perf.json` | `small_props.max_m` (3.0) |
| the small-prop cut on or off | `data/gravelight/jet_perf.json` | `small_props.on` (true) |
| how many terrain-cap cells may be made in one tick | `data/gravelight/jet_perf.json` | `terrain_cap.cells_per_tick` (3) |
| how often the bomb sight casts a ray along the fall (seconds; T-365's table) | `data/gravelight/jet_weapons.json` | `bombsight.chunk_s` (0.25) |
| how often the bomb sight works out the point in full with the bomb view closed (per second; carried between) | `data/gravelight/jet_perf.json` | `bombsight.predict_hz` (10) |

The per-frame cost of this section's parts (headless):
- the bomb sight: 0.06 to 0.22 ms a tick averaged over its 10 Hz cycle (a full prediction 0.1 to 0.9 ms; was 2.6 to
  14 ms every tick); every tick with the bomb view open;
- a terrain-cap cell: 0.15 to 0.25 ms (16 samples), at most 3 a tick, each made once per map;
- the Ho 229 model's pose and instruments: 0.03 ms a frame (was 0.21 to 0.29 ms);
- the drawn-jet marks: under 5 us a frame;
- a bomb's mesh: about 1 us a frame;
- the small cut: FlightView's walk over the map when the flight camera comes on takes 34 ms on Map 0, against 19 ms
  before T-373 (one frame, as the camera cuts to the jet on the strip). Then about 2.5 ms a frame for the next 6
  frames while the 2,730 cuts are written (500 a frame), and nothing after that.

## Morning report lines

- Flight lag found and fixed: the bomb sight was doing up to 46 ms of maths every tick; the jet's whole step is now about 1 ms, with the same aim point.
- The bomb ring and the HUD marks no longer shake at speed, and small props are skipped from the air (anything you shoot at always shows).
- Please fly a fast lap on your PC: is it smooth now, and do you see props popping in or out from the air?
