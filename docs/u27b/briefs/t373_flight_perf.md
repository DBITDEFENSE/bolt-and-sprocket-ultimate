# Brief: T-373, flight performance (the owner: "while flying theres some lag especially going fast")

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.claude/worktrees/agent-ac18e0b15067d5ed8`, branch
`u27b-1-perf`. Read `docs/u27b/WORKER_RULES.md` and `docs/u27b/CONTRACT.md` first. Your note is
`docs/u27b/t373_flight_perf.md`.

The owner's PC is fast (an RTX 5090) and CPU-bound on Map 0 (DECISIONS and `docs/` on "omni shadows", T-2xx perf
notes; `gravelight/tools_src/perf_map00.gd`, `perf_u27.gd`, `tools/tick_perf.sh`, `tools/perf_census.sh`,
`tools/wsl_perf.sh`). "Lag, worse when fast" on such a machine is one of four things. **Find which by measuring;
do not guess, and do not fix what you have not measured.**

1. **Hitches from the world changing under a fast camera.** `DetailRange`, `LightRange`, `ViewCells`,
   `ShadowBudget`, `FlightView` / `FarCountry`, `FlightClouds`, the landscape: anything that shows, hides, builds or
   frees nodes as the camera moves does more of it per second at 250 m/s. Count the toggles and builds per second
   along a flight and line them up with the frame-time spikes.
2. **Stutter that is not cost at all**: the jet steps on the 60 Hz physics tick and is drawn between ticks
   (`JetFlight._xf_draw`). Anything drawn from the un-interpolated state while the camera is interpolated (or the
   reverse) judders, and the judder grows with speed: the model, the camera, the HUD's world markers (gunsight, lead
   markers, target boxes, the bomb sight), tracers, missiles, demons, the far country's snap grid, the clouds.
   Check each one against the jet's drawn transform at 144 Hz frame times with a 60 Hz tick (step `_process` by
   hand with `Engine.physics_ticks_per_second` 60 and frame deltas of 1/144; the position error of each against the
   interpolated jet must be smooth, no sawtooth).
3. **Per-frame script cost in flight**: `JetFlight._process` and `step`, the HUDs (`jet_hud`, `jet_target_hud`,
   `jet_assist_hud`, `jet_bombsight`, `demon_warning`), `JetTargets`, ground queries (`_ground_y`,
   `ground_ahead_clearance`, `agl`, the demons', the bomb sight's: how many rays a tick?), group and tree searches
   per frame, allocations per frame (Dictionaries made every tick: `_read_input`, `hud_readout`, `instruments`).
4. **Draw cost from the air**: far more of the map is in view. Under WSL (render statistics do not depend on the
   GPU): draw calls, primitives and objects in the frame on the ground at the strip, and in the air at 150 m and
   500 m over the map's middle, looking along and looking down; shadow casters and shadow distance in flight;
   lights. Small props nobody can see from 300 m should not be drawn from 300 m.

## What to build

- `gravelight/tools_src/perf_flight.gd/.tscn` (headless): Map 0, the jet put in the air (see `play_u27.gd`
  `_airborne`), a fixed seeded track round the map (a circuit low over the village, a climb, a fast run corner to
  corner) flown at 300, 600 and 900 km/h by a scripted aim; per run: frame time p50 / p95 / p99 / max, script ms in
  the jet's own code, physics ms, the count of visibility toggles and node builds, rays per tick, and the 10 worst
  frames with what happened in them. `--before` style switches are fine. The same scene under WSL adds the render
  statistics. One RESULT line; keep it runnable in under 5 minutes headless.
- The fixes the numbers call for. Likely shapes (use only what the numbers support): spread toggles over frames with
  a per-frame budget and hysteresis; flight-time visibility ranges for small detail (a `jet_perf.json` table: range
  by size class while a local pilot is airborne, restored on landing; fade, not pop, where the engine allows);
  cache the ground height under the jet per tick and share it; draw every world-anchored HUD mark from the drawn
  transform; stop per-frame allocations and tree searches; a shadow distance for flight.
- `JetPerf` (`gravelight/world/jet/jet_perf.gd`) as the one place the flight-time switches live (on when the local
  player's flight is airborne, off when it ends), driven from the mod hooks.

## Limits
- Gameplay does not change: the flight model, hits, what the pilot can see that matters (targets, the strip, the
  dead on the ground the cannon and bombs are for, the airship, flak, demons) stay visible at the distances they
  are fought at. No change to walking play's look or cost (measure `perf_map00` before and after: equal or better).
- The min-spec and web profiles (`web_profile.gd`, the graphics presets) must not get slower.
- Other sections are adding things to the sky at the same time (flak bursts, the fall, key hints): leave their files
  alone; give them a pool or a helper if you find a pattern they should use, and say so in your note.

## Report
A before / after table on the same seeded track (headless numbers, and the WSL render statistics), the causes found
in order of size with their evidence, what you changed, what you measured but left, and what only a real GPU window
can tell (the lead will ask the owner). Tests: `test_u27b_perf.gd` (the interpolation checks; the flight-time
ranges switch on and off; no per-tick allocations in the paths you fixed if you can pin it), `smoke_jet_flight`,
`smoke_jet_weapons`, `smoke_autoland`, `smoke_totenvogel_online`, `test_t295_flight`, `test_u23_*`, `test_u27_*` of
what you touched.
