# T-375: flak at the edge (UPDATE 27b)

The owner: "include ant air if the plane starts going to far". Branch `u27b-3-flak`, cut from `u27b-lead` at d5d97d38.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-375 (UPDATE 27b, flak at the edge):** flying the Ho 229 out of Map 0 now draws anti-aircraft fire. The fire comes
from a seeded ring of fictional batteries beyond the edge (`jet_flak.json batteries`: 14 on Map 0, 1150 to 1550 m from
the bounds' centre, a default row for any other map). Each burst comes from one of the three nearest batteries: a
muzzle flash on the far ground and a tracer climbing to the burst. `JetFlakMod` (the `jet_mod` of `jet_flak.json`) runs
on the pilot's own machine and decides every hit there, the way the demons' claws already are. Every other peer sees
each burst as a small air blast through `NetMatch.local_explosion`, which is an existing channel, so no new RPC was
added. The fire has three stages:
- **Ranging** starts past `bounds.warn_m` (800 m). Bursts open 150 m off the jet's path and close to 60 m over 4 s,
  biased ahead of the nose. They do no damage. The HUD's boundary line becomes "FLAK: TURN BACK, HOME 215 LEFT"
  (the compass bearing home and the way to turn).
- **Aimed** starts past `aimed_m` (1100 m) or after 4 s of ranging, on Assisted and Direct only. Bursts come 2.2 / 2.5 a
  second at the jet's position one shell flight ahead (750 m/s). Each rolls to hit. The chance rises from 0.15 to 0.8
  over 8 s of aimed fire (smoothstep), times 0.75 on Assisted.
  - The chance drops to x0.25 while the jet is turning for home, x0.45 when the pilot pulls over 3.5 G, and x0.35
    under 60 m over the ground. "Turning for home" means any of: the flight path (in 3D) within 50 degrees of home;
    its angle to home closing faster than 6 deg/s; or the pilot's mouse-aim within 50 degrees of home.
  - A rolled hit still misses if the jet is more than 30 m from the burst when it goes off, so a hard jink after the
    shot can escape it.
  - A miss goes off 25 to 60 m from the jet's path, and 70 % of misses go off a further 80 to 300 m ahead of the nose,
    so the pilot sees the bracket.
  - A hit is splinters through `JetFlight.hurt(amount, part)`: 3 to 6 points on the burst's side wing, the controls,
    the tank or the gear, or 15 % of the time 10 to 15 points on that side's engine.
  - Past `kill_s` of time staying out (13 s Direct, 18 s Assisted; the clock stops while the jet is turning for home)
    every aimed burst is meant to hit, times the jink and low factors. A jet turning for home keeps the ramped chance
    times home_k, so turning back is never fatal by rule.
- **Relent:** the batteries stop 2 s after the pilot starts the turn for home, once the jet's path or the pilot's aim
  is within 50 degrees of home. The clocks reset 40 m back inside `warn_m`.
- **Set pieces hold the batteries** (`jet_flak.json hold_fire`). A set piece is a rocket launch, from its warning
  until the rocket is gone, or the airship encounter while it is active. While one is live, and for 8 s after it
  ends, the batteries hold fire, the shells already in the air are disarmed, and the edge is what it was before the
  flak: the instructor's turn home at turn_m on every level, and the plain boundary line. A pilot attacking the
  rocket in its climb, or fighting the airship, is never flakked for it, and the edge behind the rocket site stays
  shut. (Found after the merge: `smoke_v2_intercept` lost the rocket because its setup leg, 1100 m beyond the site,
  is no longer turned home at 900 m once the turn moves out to `hard_m`. The fire itself was not the cause.)
  The shells' own random source also means a burst never moves the global one.
- **A jet coming in is left alone** (`jet_flak.json inbound`):
  - No fire opens on a jet whose ground track is within 60 degrees of the line home and whose distance to the centre
    is closing faster than 5 m/s.
  - Nothing fires on a jet in the strip's approach corridor: before either landable end's threshold
    (`JetAutoland.ends`) out to 1500 m (the auto-land's `range_m`; the bot pilot sets up at `entry_back_m` 450), within
    150 m of the extended centre line, and no higher than the glide path there plus 150 m. Below that ceiling it is a
    landing lane, not a way out at altitude.
  - Nothing fires on a jet the auto-land flies.
  - Fire that has already opened on a jet that then turns home still relents by `relent_s`. Shells in the air at a jet
    that enters the corridor or engages the auto-land go off harmless.

How the levels differ:
- **Easy** keeps today's turn home at `turn_m` (900 m) and only ever draws ranging fire, which is the reason given for
  the turn.
- **Assisted and Direct** fly on past `turn_m`: the flak is the wall. UPDATE 23's forced turn moves out to `hard_m`
  (1600 m, the foot of the far mountain range). `JetFlakMod.jet_input` writes `inp["bounds_b"]`, which
  `JetFlight._step_air` reads in place of `JetRules.bounds_state`.

What does not change:
- `JetRules.bounds_state` and `jet.json bounds` keep their meaning. Other sections, the demons and the bot pilot still
  read them.
- The ceiling keeps its own rule.
- Nothing fires inside `warn_m`, at a parachute, at a jet on the ground, or at anything else.

The look and the cost:
- `FlakBurst` draws pooled puffs (28), tracers (16) and muzzle flashes (8), built once per map at the flight's start;
  when a pool is full the oldest item is taken.
- The sound is synthesized by the project (`gen_audio_flak.py`): `jet_flak_near` is the close crack and
  `jet_flak_hit` is the splinter rattle. The far thump reuses the airship's `totenvogel_flak`. It is heard from the
  camera after distance / 343 s.
- A near burst or a hit shakes the pilot's view on top of `JetCamera` (Camera Sway x Screen Shake x the Easy calm).
- Nothing is allocated per frame. Each tick costs about 12 to 15 microseconds (median) in the module and about 11 to
  14 in the pools.

## What was built

| Piece | Where |
|---|---|
| The rules (stages, chance, batteries, turn state), the shells (a fixed ring of 24), hits, the HUD line, the view shake, the net send | `gravelight/world/jet/jet_flak_mod.gd` (`JetFlakMod`, the `jet_mod` of `jet_flak.json`) |
| The look: puffs, tracers, muzzle flashes, the delayed thump (pools, one per map, node `JetFlakFx`) | `gravelight/world/jet/flak_burst.gd` (`FlakBurst`) |
| Every number and string | `data/gravelight/jet_flak.json` (`_doc` on every block) |
| Two lines in the shared flight | `jet_flight.gd` `_step_air` (the bounds line reads `inp["bounds_b"]` when a mod gave one) and `_warnings` (the boundary line reads the flight's meta `flak_warn` when it is set) |
| Sounds | `gravelight/tools_src/gen_audio_flak.py` -> `gravelight/audio/jet_flak/` (SOURCE.txt, LICENSE.txt), `audio.json` keys `jet_flak_near`, `jet_flak_hit` |
| Unit tests | `gravelight/tests/unit/test_u27b_flak.gd` (12 tests) |
| Smoke | `gravelight/tools_src/smoke_jet_flak.gd/.tscn` (real Map 0) |
| The numbers table | `gravelight/tools_src/flak_measure.gd/.tscn` (a flat world of its own) |
| WSL captures | `gravelight/tools_src/flak_shots.gd/.tscn` |

`jet.json bounds` is unchanged, so warn_m and turn_m mean what they meant. `hard_m` lives in `jet_flak.json`.

## Decisions taken on the way

- **Where the forced turn moved (hard_m 1600 m).** I looked at where the far country and the terrain end:
  - `LandscapeTerrain` draws the far country from 334 m out to `FAR_R1` 3400 m.
  - The far mountain range peaks at `FAR_RANGE_R` 2350 m and rises from 1600 m (`FAR_RANGE_R - FAR_RANGE_W`). Its
    crest is 55 to about 300 m high, highest to the south-west.
  - The flight camera's far plane is 2100 m and the flight fog ends at 2000 m (`flight_view.json`).

  A forced turn begun at 1600 m swings about 600 m wider at cruise. The furthest a flight got in the measurements was
  2000 m (the Direct straight-out runs). That is still 1400 m inside the drawn edge, so the edge never shows.
- **aimed_m 1100 m, not turn_m, starts aimed fire by distance.** Only 100 m lie between warn_m and turn_m, which is
  0.7 s at full speed, too short for warning shots to read. A jet flying out at 105 m/s is now ranged for about 3 s.
  `ranging_s` (4 s) still starts aimed fire for a jet that loiters between 800 and 1100 m.
- **Easy never gets aimed fire** (`aimed.easy false`, `level_k.easy 0`, `rate_hz.easy 0`). Easy's assist turns the jet
  home past warn_m, so on Easy the flak is always "while the assist is flying the turn". A hit is refused
  structurally, not by tuning.
- **What "turning for home" means took four fixes.** Each came from a run that broke the order's line "turning home
  ends aimed fire within relent_s":
  1. With the first rule (heading home for 3 s), a 180-degree turn kept the jet under aimed fire for 7 s after the
     pilot turned. The relent clock now runs from the start of the turn: it runs while the angle to home closes
     faster than 6 deg/s, and it resets when the nose swings out again.
  2. A smoke run turned back at 12.7 s of staying out, crossed kill_s mid-turn, and every burst then hit until the
     jet was lost. Now the kill applies only while the jet is not turning for home, and the staying-out clock stops
     during the turn.
  3. The flight model reverses with a half loop: it pulls straight up at 5.5 G with no roll. The flat heading points
     out until the top, so a heading-based check saw no turn for 3.5 s. The angle is now taken from the 3D flight path,
     which closes as the nose comes up.
  4. In the measurement, a jet lost an engine at the turn, bled off to 25 m/s and hung in a stalled turn 56 to 90
     degrees from home for 10 s. RELENT needed the path within 50 degrees, so the batteries never stopped, and it died
     (9 hits). Now the pilot's mouse-aim at home also counts, both for the cut and for the relent. On the stick
     `aim_dir` is the nose, so this adds nothing there.

  A pilot circling outside still gets only short gaps: the aim points home for a short arc of each circle.
- **Kill.** "Staying out kill_s" is time not turning for home. A pilot who keeps pointing out loses the airframe after
  13.6 to 19.3 s of that on Direct (9 runs of 10; kill_s is 13). The forced turns at hard_m point the aim home and so
  let the batteries relent, so in wall time the loss comes 26 to 58 s after the first burst. The airframe then goes
  down through the old path: `_airframe_end` bails out above 20 m, which leads into T-376's fall.
- **Co-op.** The flight node only exists on the pilot's machine, and the jet's damage is decided there today (the
  demons' claws, the model's over-G). The flak follows that. The other peers get each burst through
  `local_explosion`: radius 1 m (under `SCORCH_MIN_RADIUS`, so nothing scorches), the burst sound, and the blast kind
  chosen by radius. They see a small air blast, not FlakBurst's dark puff, and they do not see the tracers. Doing better
  needs a node on every peer (a JetHub method), and `jet_hub.gd` is not in this section's files.
- **The view shake** is added after `JetCamera.follow` (the module's `_process` runs at priority 50, after the
  flight's). `jet_camera.gd` is not touched.
- **What the WSL frames caught, and what changed.** The first two capture passes showed the HUD line and no flak at
  all, so I diagnosed it headless (each live puff in camera space). There were three causes:
  - The puffs and muzzle flashes are billboards, and a Godot 4 billboard drops its node's scale unless
    `billboard_keep_scale` is set, so every puff was a 1 m quad. A unit test now guards this.
  - Aimed bursts went off where the jet arrived, so by the time they bloomed they were beside or behind the cockpit.
    Misses are now biased ahead of the nose (see the aimed stage above).
  - A dark puff cannot be seen on a black sky. At night the bloom blends toward `fx.puff_color_night`, a moonlit grey,
    by `DayCycle.night_weight`, read once per burst.

  The flash was also lengthened to 0.22 s. A burst ahead still passes in a second or two at cruise, so the capture
  scene waits for a frame with one in view before it shoots.
- **The rocket intercept (found by the lead after the merge into u27b-lead).** `smoke_v2_intercept` failed with flak
  on all three seeds (13 to 17 rounds instead of 32) and passed without it. Three runs on seed 370 found the cause:
  - A, as merged: all 17 bursts (1 hit, 5.9 points) came during the setup legs before lift-off, while the launch was
    armed, and the jet reached 1425 m from the centre. 9 rounds hit; FAIL.
  - B, no bursts at all but the moved forced turn kept: the jet still flew out to 1419 m and was lost; FAIL.
  - C, the bursts on but Assisted's forced turn back at 900 m: 6 ranging bursts, no damage, the jet turned at
    1081 m, 32 rounds and the kill; PASS.

  So the cause was the moved forced turn, not the fire. The intercept's own setup leg flies out to a point 1100 m
  beyond the site (about 1200 m from the centre). Before flak, the instructor turned the Assisted pilot home at
  900 m. With the turn moved out to hard_m, the setup leg ran 350 m further and broke the firing run.

  The fix is the set-piece hold above: no fire, and the old turn at turn_m, from the launch's warning until 8 s
  after the rocket is gone. It also covers the airship. Its arrival starts 933 m out, and its racetrack reaches about
  600 m from the centre, so a pilot chasing it 300 to 500 m off would otherwise cross warn_m and even aimed_m. The
  airship has flak of its own. The live check is by duck type on the groups `rocket_launch` (`armed`, or
  `target_mode()` not off) and `totenvogel_encounter` (`phase` ACTIVE), polled every 0.25 s.
- **The batteries stand on the flight's ground** (`JetFlight.ground_at`, which includes `LandscapeTerrain`'s far
  country on Map 0), raised 2 m to the muzzle.

## Numbers

### The scripted pilot (flak_measure, 10 seeds a row, each on its own bearing, 105 m/s, 280 m up)

The pilot holds the aim straight out from the centre for 60 s. The forced turn at hard_m brings it round, and it
points out again. The turn-back columns are separate runs: the same pilot turns for home at that moment and flies home
for 15 s; the column gives the damage taken from the turn on. Values are mean (min..max).

| level | first ranging burst to first hit (s) | hits / 10 s out | damage / 10 s out | airframe lost | time to lose it (s from the first burst) | turn back at the first ranging burst | at the first aimed burst | after 5 s of aimed fire |
|---|---|---|---|---|---|---|---|---|
| easy | never | 0 | 0 | 0 of 10 | - | 0 | 0 | 0 |
| assisted | 6.2 (3.6..19.1) | 6.4 (1.4..10.3) | 35.8 (7.1..63.6) | 5 of 10 | 34.4 (28.3..47.6) | 0 | 1.0 (0..5.4) | 2.0 (0..5.6) |
| direct | 4.6 (3.6..6.2) | 10.5 (3.0..13.4) | 58.0 (14.8..69.8) | 9 of 10 | 36.6 (26.0..57.9) | 0 | 2.1 (0..8.1) | 5.3 (0..19.0) |

- **Easy:** zero damage in all 40 Easy runs: 10 straight out and 30 turning back. In every one the assist turned the jet
  home and it stayed in the air. test_u27b_flak repeats this on 10 bearings, and the smoke does it on Map 0.
- "Out" in the per-10-s columns is time staying out (`out_t`, not counting time turning for home).
- **Direct straight out:** 9 of 10 airframes are lost, after 13.6 to 19.3 s of staying out (kill_s is 13). The tenth
  survived 60 s at 68 damage.
- **Assisted straight out:** 5 of 10 are lost inside 60 s. Assisted's kill_s is 18, and the forced turns at hard_m
  keep cutting the time out short. That is the softer level by design. Lower `kill_s.assisted` if it should be
  firmer.
- **Turning back** costs 0 to 8 points at the first aimed burst, and 0 to 19 after 5 s of aimed fire on Direct (0 to
  6 on Assisted). No turn-back run was lost (60 runs on Assisted and Direct).
- `flak_measure` prints every run, including each turn-back run's extra hits and its last burst. The fire stops 4
  to 6.4 s after the turn begins: 2 s of relent plus the shells already in the air.

### The smoke on Map 0 (Direct, bearing 20, 105 m/s; final run)

- First ranging burst 0.4 s after crossing warn_m; no hit while ranged.
- The rng is seeded, so every run of the smoke fires the same bursts.
- First hit at 5.4 s; 1 hit (3.3 points) by 6.1 s, when it nears hard_m and the smoke turns it back.
- It turned for home (a half loop) at 6.5 s. The turn cost 1 more hit (3.6 points). The last burst came at
  11.0 s, then nothing for the rest of the run.
- Easy, holding the stick straight out for 25 s: 12 ranging bursts, 0 hits, health 100. The assist turned it home;
  the furthest it got was 1100 m.

### What a second of aimed fire costs

From the smoke on Map 0, headless, on the busy PC (five workers), over six runs (159 to 590 ticks under aimed fire;
the final one: mod median 16, FlakBurst median 13 microseconds):
- `JetFlakMod`: median 12 to 25 microseconds a tick.
- `FlakBurst`: median 11 to 24 microseconds a frame.
- The means are 30 to 54 and 51 to 72 microseconds. They are pulled up by a few one-off spikes of 3 to 13 ms: the
  first time each sound is loaded, and the busy PC.
- A second of aimed fire is therefore about 1.4 to 3 ms of CPU at the medians, or 4.9 to 7.3 ms at the means: 0.02
  to 0.12 ms a frame.

Other limits:
- At most 4 shells are in the air at once (the ring holds 24).
- The pools are capped at 28 puffs, 16 tracers and 8 flashes.
- No raycast per frame. Per burst: three distances to pick a battery and one `ground_at` per battery once at the
  start. `GLData.table` is read only per burst, in the sound.

## Tests and smokes run

- `check_scripts`: 1279 scripts, 0 failed.
- `test_u27b_flak`: 13 of 13 (411 asserts) after the set-piece fix, covering:
  - the table is wired;
  - the stages by distance and time;
  - the chance curve;
  - seeded batteries beyond the edge;
  - nothing fires inside the ring;
  - Direct is ranged, then hit, and flies past turn_m with no forced turn until hard_m;
  - staying out brings Direct down;
  - Easy turns home and is never hit (x10);
  - turning back ends the fire;
  - the HUD line;
  - the pool caps, and the billboards keeping their scale;
  - 30 / 60 / 144 Hz: the same bursts, the same aimed bursts, the first burst within a tick, the clocks within 0.1 s;
  - set pieces hold the batteries: an armed launch holds them, puts the turn back at turn_m on Direct and shows the
    plain line; the batteries open up again after_s after it ends; the airship's active encounter holds them too.
- After the set-piece fix, on the merged branch (u27b-lead in):
  - `smoke_v2_intercept` on seeds 370, 1, 2 and 3: PASS 4 of 4. Each run: 32 rounds, 1 kill, 1 hold, 0 bursts.
  - `smoke_rocket_launch` PASS (24), `smoke_botmode_jet` PASS (18), `smoke_jet_flak` PASS, `smoke_totenvogel_online`
    PASS, `smoke_jet_weapons_online` PASS.
  - `test_u27b_flak` 13 of 13 (411 asserts). `check_scripts`: 1304 scripts, 0 failed.
  - `smoke_jet_weapons`: 3 of 7 passes with the module live, 10 of 10 with parts of it inert. The failing check is
    always the Hagel salvo ("1 or 2 of 6" against ">= 3"). The salvo's scatter is `randf()` after the smoke's
    `seed(370)`, and the bursts differ from run to run even with the module inert, so it is a draw-count lottery.
    T-370 seeded it after "one failure in three", and the seed does not fix that. A trace shows the flak fires only
    during the landing leg, after the salvo: two ranging bursts as the approach to the long strip starts 832 m out.
    The module adds no global draws before the salvo (the burst's puff size now uses its own RNG anyway). I left the
    smoke alone: it is not mine, and loosening it is the lead's call.
- At the final code (533fc5b6):
  - `test_t295_flight`: 20 of 20 (165 asserts).
  - `test_u27_assist*` (`test_u27_assist`, `test_u27_assist_random`): 26 of 26 (190 asserts).
  - `test_u23_*` (9 scripts): 113 of 113 (3356 asserts).
- `test_u11_egg_guard`: 1 of 1 (278 asserts). `test_license_gate`: 4 of 4 (394 asserts). `assets_manifest.py --check`: "manifest current: 117 folders".
- Smokes:
  - `smoke_jet_flak`: PASS (75 s, final head). It failed twice on the way: once before the kill-rule fix, and once
    on chance (0 hits in 3 s of aimed fire with a clock seed) before it was seeded and given room before hard_m.
  - `smoke_jet_flight`, `smoke_autoland`, `smoke_totenvogel_online`: PASS (326, 128 and 93 s) on 542ba23b. The changes
    since then are all inside `jet_flak_mod.gd`, `flak_burst.gd` and `jet_flak.json`: the stage rules past warn_m
    and the look. Those three smokes were not rerun.

No test pinned the forced turn at turn_m on Assisted or Direct. `test_u27_assist` and `test_u27_assist_random` bound
Easy's flights by turn_m plus a turn radius, and Easy is unchanged.

## Captures

How the frames were taken:
- `flak_shots.tscn` under WSL + Xvfb (software OpenGL, 1280x720) with the shared render lock, after `free -m`
  showed about 30 GB free.
- Real Map 0, the Ho 229 boarded the way a player does, Direct, cockpit view, flying out on bearing 35 from 1020 m.
  The frames were taken 3 to 5 s into aimed fire.
- The lock was held by another worker for a few minutes before my first pass. I waited for it and removed no lock.
- Four passes in all, one at a time under the lock.

The two frames, both looked at, are in the main checkout's git-ignored
`morning/screenshots/u27b/after/flak/`:
- `flak_day_cockpit.png` (noon): "FLAK: TURN BACK, HOME 215 LEFT" across the top of the canopy, two dark bursts to
  the upper right and right, and tracer streaks climbing from the batteries on the left. The airframe reads 85 %
  after three splinter hits.
- `flak_night_cockpit.png` (midnight): a burst's orange flash on the right, a moonlit grey puff at the top, and the
  same HUD line.

The first three passes were what showed that the flak was not visible; Decisions above has the causes and the
fixes. All six frames of each pass are kept, git-ignored, in this worktree under `.smoke_logs/flak/shots*/`.

## Round 3: the landing approach and the salvo's scatter

- **The landing approach.** The long approach in `smoke_jet_weapons` starts 832 m out. It drew two ranging bursts;
  it now draws none (the rules above). The smoke gained a check: "no flak on the approach (0 bursts; from 832 m out,
  the warn ring at 800 m)". `test_inbound_jets_are_left_alone` pins the rules:
  - the pure rules (coming in, a crossing track, one 67 degrees off, the corridor's length, width and ceiling);
  - flown: a long final from 830 m out draws 0 bursts;
  - flying out along the lane, low, past warn_m: 0 bursts, quiet "corridor";
  - the same leg beside the lane opens fire, and the turn home relents it.

  flak_measure's straight-out runs fly at 280 m, above the corridor's ceiling (about 210 to 260 m out there), so the
  numbers table stands.
- **The salvo's scatter** (with the lead's leave, in T-365's files):
  - `JetWeapons.rng` is the Hagel's and the cannon's scatter source (`JetGunnery` reads it), instead of the global
    `randf()`.
  - It is seeded at the flight's start from `JetWeapons.seed_next` when a smoke or test sets it. Otherwise it is
    seeded by one draw from the global source, which is random in the game and still repeatable for a harness that
    seeded the global source before the flight.
  - `smoke_jet_weapons` sets it from `--seed=N` (default 370, its `SEED`), and `smoke_v2_intercept` from its own
    `--seed`.
  - With the seed set, the salvo is the same every run: on 370 the bursts land at the same six points and 4 of 6
    hit, so the check passes on its merits with its threshold untouched.
  - The cannon kick (`jet_flight.gd` `kick_q`, a nose nudge per round) still uses the global source. That is
    jet_flight's, not scatter, and is left alone.
- Runs, round 3 (merged branch, flak on):
  - `smoke_jet_weapons`: **10 of 10 PASS**. Every run has the same salvo (4 of 6 hit) and "no flak on the approach
    (0 bursts; from 832 m out)".
  - `smoke_autoland` PASS, `smoke_botmode_jet` PASS (18), `smoke_jet_flak` PASS.
  - `smoke_v2_intercept` on seeds 370, 1, 2, 3: 32 rounds and 1 kill on every seed. Seed 3 failed once on "and no
    Scrip for the kill": +12 Scrip was credited at Jakub's breakout, before take-off and before any round was fired.
    The same check failed once in round 2 with the old scatter (+25 at the same moment). A rerun of seed 3 passed.
    This is a ground event during boarding, not the cannon.
  - `test_u27b_flak` 14 of 14 (426 asserts).
  - The tests that use the cannon or the Hagel: `test_u23_jet_gunnery` 7/7, `test_u27_weapons` 22/22,
    `test_u27_weapons_targets` 8/8, `test_u27_assist` 26/26, `test_u27b_vehicle_bots` 14/14, `test_t295_flight`
    20/20, `test_u27_demons` 16/16, `test_u27_landing` 19/19.
  - `test_u27b_perf` 10/11. `test_the_bomb_view_predicts_every_tick` gets 22 predictions in 20 ticks, not 20. It fails
    the same way with this round's code reverted to b3ca4771 and with the flak module inert, so it predates this round
    and is not flak (T-373's test on the merged branch).
  - `check_scripts`: 1304 scripts, 0 failed.

## Not done / limits

- The corridor is open on both ends of the strip, not only the east end the airfield's lights call for, because the
  auto-land treats both ends as landable. Below its ceiling a pilot can fly out along either lane unflakked as far as
  1500 m; past `hard_m` the forced turn still applies.
- The inbound rule only stops fire from opening. A pilot who flies out, draws fire and then turns in is handled by the
  relent rule, as before.

- **Other peers do not see the tracers or FlakBurst's own puff.** They see a small air blast (the blast pool's look)
  and hear the burst. A JetHub method that mirrors `FlakBurst.tracer` would fix this; `jet_hub.gd` is not in this
  section's files.
- **The numbers table is flown over a flat world**, not Map 0's terrain. A 60 s run on Map 0 took minutes on the busy
  PC. The Map 0 smoke covers the real map; the far range was never reached at 280 m in it.
- The flight camera's far plane (2100 m) was sized for a jet at most 900 m out. Assisted and Direct can now be 1600 to
  2000 m out, so the airfield can be past the far plane and inside the fog's end when you look back at it. The fog
  hides it, but T-373 (who owns `flight_view.json`) may want to know.
- The hold is all-or-nothing in time. While a set piece is live, the whole edge is the old instructor wall, not just
  the airspace round the set piece. With the wall back at turn_m this opens nothing.
- There is no setting to turn the flak off. The contract says "flak is a rule, its strength is data".

## What only the owner can do

- Fly out on Direct and say whether the wall feels right: about 3 s of warning shots, then about 15 s of pointing
  out to lose the jet, and turning back after the first aimed burst costs a few points.
- Look at the flak in a real window (the WSL frames are software-rendered): the bursts' size, the night puff's grey,
  and the tracers.
- If it is too harsh or too soft, change `aimed.chance`, `stages.kill_s` and `aimed.rate_hz`.

## Wiki

**Flak at the edge.** The country beyond the map belongs to the enemy, and its anti-aircraft guns watch the sky. Fly the
Ho 229 past the edge and they open up:
- First come warning shots: tracer climbing from the far hills and dark bursts well off your wing, getting closer by the
  second. The HUD says FLAK: TURN BACK, with the compass bearing home and which way to turn.
- Keep going and the guns start aiming at you. The bursts close in, and splinters chew the wings and the controls, and
  now and then an engine. Stay out long enough and they bring you down. Bail out while you still have height.
- Turn for home and they give up within a couple of seconds. Heading home, jinking hard or flying very low all make you
  harder to hit.
- On Easy the jet turns home by itself at the edge. You will see the warning shots, but they never hit you.
- On Assisted and Direct nothing stops you: the flak is the wall. Only far out, at the foot of the mountains, does the
  jet turn home on its own.

## Morning report lines

- Flying out of the map now draws flak: warning shots first, then aimed bursts that chew the jet up until you turn
  back.
- On Easy the jet still turns home by itself and the flak never hits. On Assisted and Direct the flak is the wall: hold
  your course out on Direct and you lose the jet after about 15 s of it.
- Turn for home and the guns stop within about 2 s. Other players see and hear the bursts.

**The five settings to tweak first** (all in `data/gravelight/jet_flak.json`):
1. `aimed.chance` [0.15, 0.8]: how likely an aimed burst is to hit, from the start of aimed fire to after `ramp_s`.
2. `stages.kill_s` {assisted 18, direct 13}: seconds staying out (not turning home) before every aimed burst hits.
3. `aimed.rate_hz` {assisted 2.2, direct 2.5}: aimed bursts a second.
4. `stages.aimed_m` 1100 / `stages.ranging_s` 4: how far out, or how long ranged, before the aiming starts.
5. `stages.hard_m` {easy 900, assisted 1600, direct 1600}: where the jet is turned home by force.
