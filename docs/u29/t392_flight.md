# T-392: flying ("make flying better"), UPDATE 29

## DECISIONS paragraph (for the lead to copy)

**T-392 (UPDATE 29, flying).** Two things. (1) The owner's log of 2026-12-08 has 21 `Parameter "particles" is null`
errors; none names a script and most came on foot, but the jet had two places that free a node with live particle
emitters in the frame the render thread still draws it (the pilot's camera with its speed streaks on leaving the jet,
the flight's and the follower's model with smoke and fire at the end of a flight). Both now go through
`JetFlight.retire()`: hidden and stopped at once, freed two frames later. The backtrace the brief quoted
(`nachtmahr.gd` `_fall` via `fall_demons.gd`) belongs to a different message, a render-sync **warning** from
`blast_fx.gd:481`; `_fall` was not changed. (2) A whole fight against the airship was measured with the airship
smoke's scripted pilot at one human's scaling. On Easy, 52 % of the fight went on running dry and going home
(landing, turnaround, take-off), 24 % on the turn-round between passes, 8 % past the warning ring. Three changes, all
in data with the old value beside them: **the rearm pass** (a jet with a store under its load that flies low over the
runway for a second takes the cannon's rounds, the Irrlicht, the Hagel and the bombs aboard; no fuel and no repair,
those stay a landing's, so landing keeps its reason; every level, because rearming is not the flight model), **the
dry switch** (Easy and Assisted: the fire key on an empty weapon brings the loaded one to hand and fires it), **the
cannon's near miss** (Easy 0.5, Assisted 0.25 of the radius of a part of the airship; Direct 0; not the Nachtmahre,
whose hit radius is already the level's own). Result on Easy, six
after-fights against three before on the same seeds: 558.6 s to 433.8 s (−22.3 %; the two batches of three −24.7 %
and −20.0 %), on target 3.80 % to 5.01 % of the fight, air kills 2 of 3 to 5 of 6, jets lost 2 to 0. **The target (a
quarter shorter) was not reached.** The time for going home fell by half; the turn-round did not get smaller; what
now holds the fight is the scripted pilot's rule to land at 85 % health (the flak on Easy costs that in 95 to 185 s
of flying) and phase 2 running to the ship's own fail-safe. **Assisted could not be measured**: the ship's flak shoots
the scripted pilot's jet down on its first climb on every seed (27.6 s), before and after. Both are the ship's
numbers (T-394's); they are below. Section 3 was not done.

## 1. The errors in the owner's log (`.smoke_logs/u29/owner_game_2026-12-08.log`)

| Message | Times | Flight's? | What was done |
|---|---|---|---|
| `ERROR: Parameter "particles" is null` at `particles_set_view_axis` (particles_storage.cpp:1238) | 21 (lines 6214, 7977, 8234, 8438, 8440, 8442, 8453, 9378, 11317, 13535, 14228, 14258, 14599, 14854, 16062, 16073, 16077, 17423, 18972, 19225, 19228) | two paths are | fixed in those two paths (below); the other sources listed |
| `WARNING: Call to particles_is_inactive causing RenderingServer synchronizations` from `blast_fx.gd:481`, reached through `nachtmahr.gd:730 _fall` and through `explosion.gd` | 10 | no (the pooled blast emitters, `gravelight/world/vfx/blast_fx.gd`) | listed; this is the backtrace the brief gave for the error above |
| `SCRIPT ERROR: Invalid call. Nonexistent 'int' constructor` in `settings.gd:679 boot_line` | 1 | no | T-391's |
| `ERROR: ... p_image.is_null()` | 38 | no (the menu, known with the separate render thread) | listed |
| `ERROR: Invalid polygon data, triangulation failed` (`canvas_item_add_polygon`) | 1 (line 16067) | no: the pilot was on foot, the jet's HUD was not up | listed |
| `ERROR: BUG, indexing did not unpair geometries from light` | 2, at exit | no (engine) | listed |
| `WARNING: instance_geometry_get_shader_parameter_list ... synchronizations` from `weapon_holder.gd` `_spawn_debris:2296` / `_set_prop:2345` | about 2,288 | no | listed (the largest by count) |
| `WARNING: mesh_get_surface` / `mesh_get_blend_shape_count ... synchronizations` from `people_bodies.gd:87/92` | 8 / 4 | no | listed |

**The particles error.** The engine prints it when the render thread is asked to draw a particle node whose storage
is already gone: a `GPUParticles3D` freed in the same frame it was still visible and emitting (the game runs the
separate render thread). The log names no script. Most of the 21 came while the owner was on foot in bot mode, far
from a jet, so flight is not the main source. Flight had two paths with that shape and both are changed:

- leaving the jet: `JetFlight._release_pilot` freed the pilot's flight camera (the speed streaks are particles on it)
  at once;
- the end of a flight: `JetFlight._done` freed the flight with its model (engine smoke, damage fire), and
  `JetHub.JetFollower` (the jet other players see) freed itself the same way.

`JetFlight.retire(node, keep_under, frames = 2)`: the node is hidden and its processing stopped now, moved under a
parent that stays if its own is going, and freed two frames later. The camera and both models go through it; a flight
freed from outside (`_exit_tree`) still takes everything along at once. Tests: `test_u29_flight.gd` (hidden now and
freed two frames on; outlives a freed parent; safe off the tree and twice; a finished flight's model; a flight freed
from outside; the follower's `leave()`).

**This cannot be proven headless**: the dummy renderer has no particle storage, so the message never appears there,
with or without the fix. The owner's next game log decides.

**Other places that free emitting particles at once** (not flight's files, not changed): `sky_flight.gd:268` (the
falling aircraft's fire, `_faller`), `zombie_fire`, `fire_zombie`, `screamer`, `weapon_holder`, `burning_ground`,
`totenglocke`, `wall_buy`; the airship's own emitter pool is T-394's. `JetFlight.retire` is static and takes any node.

**The brief's attribution was wrong.** `nachtmahr.gd:730 _fall` ← `fall_demons.gd` is the backtrace under the
`particles_is_inactive` warning (a slow call, nothing null), which `blast_fx.gd:481` raises when it shows and restarts
a pooled emitter. `_fall` frees nothing early and was left alone.

## 2. A sortie against the airship

### How it was measured
`gravelight/tools_src/sortie_probe.tscn` (new): the airship smoke's own scripted pilot (`JetTestPilot`, pointing and
pressing only) flies the whole fight on Map 0 from the siren; every physics tick goes into exactly one bin, every
attack pass gets a row. One human's scaling (`--bots=0`), real time (speed 1), seeds 369, 370, 371. The fight is
counted until the ship is down or has landed (without bots nobody clears the ground wave).

    godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/sortie_probe.tscn -- --level=easy --seed=369 --out=<file>

### Easy, before and after (seconds, mean per fight)

"After" is the same code and data in two batches of three fights: A (the pilot flies to the runway the moment the
Irrlicht are gone) and B (`--stay=1`: it fights on with the Hagel while the crew's next load is not ready; that case
never came up in phases 1 to 3, so B is in effect a second sample of A).

| | Before (3) | After A (3) | After B (3) | After, all 6 |
|---|---|---|---|---|
| Whole fight | **558.6** (564.2 / 537.7 / 573.8) | 420.6 (401.0 / 362.3 / 498.5) | 446.9 (450.8 / 468.5 / 421.4) | **433.8** |
| Change | | −24.7 % | −20.0 % | **−22.3 %** |
| On target, share of the fight | **3.80 %** | 4.91 % | 5.09 % | **5.01 %** |
| Ended | landed, air, air | air, air, air | air, air, landed | 5 of 6 in the air |
| Phase 1 (flak) | 129.1 | 111.6 | 101.4 | 106.5 |
| Phase 2 (engines) | 158.1 | 206.7 | 149.8 | 178.2 |
| Phase 3 (gas cells) | 169.6 | 59.0 | 118.5 | 88.8 |
| Phase 4 (the fall) | 101.8 | 43.4 | 77.2 | 60.3 |

Where the seconds went:

| Bin | Before | After A | After B | After, all 6 |
|---|---|---|---|---|
| on target | 21.2 | 20.7 | 22.8 | 21.7 |
| lining up (the run in) | 33.8 | 41.4 | 55.0 | 48.2 |
| turn-round: setup | 82.7 | 89.1 | 105.6 | 97.4 |
| turn-round: extend | 49.5 | 44.7 | 66.5 | 55.6 |
| going home to rearm (way home, approach, landing, or the pass) | 181.5 | 122.1 | 93.0 | 107.6 |
| the crew's turnaround | 27.1 | 10.8 | 8.1 | 9.5 |
| take-off and climb-out | 103.2 | 48.2 | 41.3 | 44.7 |
| past the warning ring / the flak wall | 45.3 | 29.5 | 38.7 | 34.1 |
| ground avoidance has the stick | 4.7 | 4.5 | 7.3 | 5.9 |
| breaking off a demon | 4.0 | 9.4 | 8.5 | 9.0 |
| jet lost, the walk back | 5.4 | 0.0 | 0.0 | 0.0 |
| the vent curtain | 0.0 | 0.0 | 0.0 | 0.0 |
| waiting for a part to be exposed | 0.0 | 0.0 | 0.0 | 0.0 |

Per attack pass and per fight:

| | Before | After, all 6 |
|---|---|---|
| Passes per fight | 12.3 | 12.5 |
| Seconds per pass | 4.7 | 6.0 |
| Seconds with a part in the sight, per pass | 1.49 | 1.49 |
| Rounds fired per pass | 16.5 | 15.0 |
| Cannon hits per pass | 1.46 | 1.31 |
| Cannon hits of rounds, whole fights | 70 of 732 (9.6 %) | 156 of 1,276 (12.2 %; 7 to 58 per fight) |
| Irrlicht per pass | 1.43 | 1.41 |
| Hagel per pass | 0.00 | 1.03 |
| Damage per pass | 1,640 | 1,570 |
| Passes that fired neither Irrlicht nor Hagel | 13 of 37 | 14 of 75 |
| Turn-round, end of a pass to the next | 22.7 s | 18.4 s |
| Trips home per fight | 3.7, all landings, 57.5 s each | 4.2: 3.0 passes at 13.1 s, 1.2 landings (hurt) at 70.5 s |
| Sorties / landings per fight | 5.0 / 3.3 | 2.2 / 1.2 |
| Crashes, jets lost (all fights) | 2, 2 | 0, 0 |
| Damage by weapon per fight | cannon 1,432, Irrlicht 18,800 | cannon 1,542, Irrlicht 17,950, Hagel 130 |

### The three largest wastes

| Waste | Before | After, all 6 | |
|---|---|---|---|
| 1. Running dry and going home (way home + turnaround + every take-off after the first) | 291 s (52 %) | 141 s (33 %) | **smaller by half** |
| 2. The turn-round between passes (setup + extend) | 132 s (24 %) | 153 s (35 %) | **not smaller** (each one 22.7 s to 18.4 s, but more of the fight is now fighting) |
| 3. Past the warning ring (mostly each new sortie's climb-out to the west, into Easy's forced turn) | 45 s (8 %) | 34 s (8 %) | smaller by a quarter (fewer take-offs) |

### What was changed
- **The rearm pass** (wastes 1 and 3). `jet_weapons.gd` `_rearm_pass` / `take_load`, `jet_weapons.json rearm_pass`.
  In the air, with any store under its full load, inside the gate (within 150 m of the runway's centre line, no
  higher than 150 m over the ground) for 1 s: the cannon's rounds, the Irrlicht, the Hagel and the bombs are aboard;
  the next load is ready 30 s later. No fuel, no repair. The HUD says so: a line once when the Irrlicht run out
  ("OUT OF IRRLICHT   FLY LOW OVER THE RUNWAY TO REARM"), a pale ring over the runway with "REARM <range> m" and
  "UNDER 150 m" while too high (an arrow at the screen's edge when it is out of view), a line in the weapons panel
  ("REARM: LOW OVER THE RUNWAY" or "NEXT LOAD IN n s"), "REARMED" and the gear thunk when it comes aboard. Nothing
  flies the jet. Every level: it is rearming, not the flight model.
- **The dry switch** (passes that fire nothing). `jet_weapons.gd` `_dry_switch`, `jet_weapons.json dry_switch`. Easy
  and Assisted: the fire key with the weapon in hand empty and the other loaded brings the other to hand and fires
  it with the same press; the Irrlicht come back to hand with the next load. Before, 24 Hagel never left the rails
  in any fight; after, 12.8 a fight did.
- **The cannon's near miss** (9 of 10 rounds missed). `jet_gunnery.gd` `_gather_targets`, `jet.json cannon.near_miss`.
  Easy 0.5, Assisted 0.25: a round that passes a hostile air target within that share of its radius outside its skin
  bursts on it. Direct 0. The dead on the ground keep `hit_wide_m`. **Not the Nachtmahre**: their hit radius is
  already the level's own (`jet.json demons.hit_radius`, 6.5 m on Easy) and `test_u27_demons` holds its edge. The
  fights above were flown with the near miss on the demons too; it was taken off them after the end list showed
  that test failing, and the fights were not flown again (the ship's parts are as measured).

### What the numbers say about each
- The rearm pass did what it was for: 18 passes in six fights at 13.1 s each took the place of landings at 57.5 s
  plus 8 s of turnaround plus about 21 s of take-off.
- The dry switch put the Hagel into the fight, and the Hagel hit almost nothing: 77 fired in six fights, 780 damage
  (three hits). All were fired in the fall at the falling gondola. The scripted pilot does not lead a falling target
  and the Hagel has a 1 m fuse. The switch works; the weapon is poor against the ship. Not changed (see Not done).
- The near miss cannot be told from chance in these fights (cannon hits per fight 19 to 26 before, 7 to 58 after);
  the cannon is 7 % of the damage either way. Its unit test shows the geometry per level.
- Waiting for the crew's 30 s: twice in batch A the pilot was back over the runway before the next load was ready
  (23 s and 28 s of circling). `cooldown_s` is the number to lower if that is felt.

### Why the target was not reached
1. **The hurt landing.** The smoke's pilot goes home under 85 % health (its landing circuit does not bring a jet
   much below that in; `smoke_totenvogel.gd _need_rearm`). On Easy the flak takes 0.8 a hit and the jet is at 85 %
   after 95 to 185 s in the air (batch A, with the first sortie up at t = 21: home at t = 115, 204 and 138, and in
   371 again 42 s into the next sortie; batch B: t = 153, 117, 149).
   Before, a landing for Irrlicht came first and repaired the jet on the way (1 hurt landing in 3 fights). After, the
   pass does not repair, so the hurt landing comes instead: 7 in 6 fights, 70.5 s each plus take-off and turnaround,
   about 115 s a fight. A human does not land at 85 %.
2. **Phase 2 ran to the ship's fail-safe** in 5 of 6 after-fights (200, 200, 220, 200, 200 s; before 165, 129,
   180 s): the first hurt landing fell into it each time, and on 9 of the 16 passes at engines no Irrlicht was
   fired (the pilot fires on a solid lock on a part of the phase's kind). The pilot destroyed two pods (one in one
   fight), the ship's timer the others.
3. Three fights a side is a small sample: single fights after range from 362 s to 499 s.

### Assisted
Not measured, before or after. On all three seeds the scripted pilot's jet is shot down on its first climb, 27.6 s
after the siren, before it reaches 180 m (after the changes, seed 369: 27.6 s again). A trace of that climb: the
airship's flak hits the jet 22 times in the first 15 s, 4.0 a hit, 88 of 100 health, with the ship 470 to 1,150 m
away. The smoke's pilot is written for Easy; the probe gives it the level's pilot for Assisted, and the take-off
itself is fine (it dies in the air).

### For the lead: the ship's numbers (T-394's files, not edited)
- `bosses/totenvogel.json` flak damage per hit `{"easy": 0.8, "assisted": 4.0, "direct": 6.0}`, active turrets
  1 / 2 / 4, range 900 m. On Assisted, at one human's scaling, a jet taking off as the ship arrives loses 88 health
  in 15 s and does not get into the fight.
- On Easy the same flak is what sends the scripted pilot home: 15 health in 95 to 185 s of flying, 7 landings in 6
  fights.
- Phase 2: `failsafe_s` 180, then a pod every 20 s. With one pilot the phase ended on that timer in 5 of 6
  after-fights (before: 165, 129 and 180 s). The engines are where a pass most often ends with no Irrlicht fired
  (9 of 16 passes after).
- The fall: 120 s; the ship landed in 1 of 3 fights before and 1 of 6 after.

## Every data key changed

| File | Key | Old | New |
|---|---|---|---|
| `data/gravelight/jet_weapons.json` | `rearm_pass` (block) | did not exist: a load came only with a landing | `on` true, `side_m` 150, `max_agl_m` 150, `hold_s` 1.0, `cooldown_s` 30, `dry_s` 4.0, `mark_up_m` 30, the texts, `sound` jet_gear_thunk at −6 dB |
| `data/gravelight/jet_weapons.json` | `dry_switch.on` | did not exist: off on every level | `{"easy": true, "assisted": true, "direct": false}` |
| `data/gravelight/jet.json` | `cannon.near_miss` | did not exist: 0.0 on every level | `{"easy": 0.5, "assisted": 0.25, "direct": 0.0}` |

Each has a `_t392_doc` beside it with the old state. `rearm_pass.on: false`, `dry_switch.on` false on each level and
`near_miss` 0.0 on each level are UPDATE 28's game again. Direct's flight model, the landing files, the start files
and `jet_perf.json` were not touched.

## The jet's step time (headless, 600 ticks, Easy, `--perf`)
- Before: mean 3,381 us, p50 2,907, p95 6,819, worst 18,880.
- After: mean 2,416 us, p50 2,322, p95 3,698, worst 8,789.
- The PC was shared with other workers both times; the difference is its load, not the code.
- The new code's own cost, 20,000 calls: the rearm pass's question 0.41 us a tick in the usual case (too high),
  2.0 us on its longest path (low over the runway with a store spent). Nothing new allocates, raycasts or searches
  the tree per tick: the near miss's level is looked up every 30 ticks, the HUD's rearm label is rebuilt only when
  the range's ten metres or "too high" change.

## What ran
Once at the end, headless, one Godot at a time (logs in `.smoke_logs/u29_t392/final/`, not committed):

| What | Result |
|---|---|
| Script check | 1,330 scripts, 0 failed |
| `test_u29_flight` | 13 of 13, 118 asserts |
| `-gselect=test_u27` | first run 283 of 285: two failures, both from this work (below); after the fixes `test_u27_demons` 16 of 16 and `test_u27_weapons` 22 of 22; the other 18 scripts were not run again |
| `-gselect=test_u27b` | 93 of 93, 1,273 asserts |
| `smoke_jet_flight` | PASS (0 failed), 320 s |
| `smoke_jet_weapons` | PASS (0 failed), 53 s; again after the near-miss fix: PASS, 52 s |
| `smoke_bailout` (the fall) | PASS (0 failed), 65 s |
| `smoke_botmode_jet` | PASS (20 checks), 54 s |
| `smoke_totenvogel` | PASS (0 failed), 635 s; its own fight (its squad of bots, its pilot lands, no pass flown) 563 s, "one pilot on Easy takes 5 to 10 minutes (9.4 min)" ok |

The two failures and what was done:
- `test_u27_demons` "7 m off: still a miss": the near miss made a Nachtmahr a 9.75 m target on Easy. That was not
  meant. The near miss no longer applies to demons (`JetGunnery.NEAR_NOT_KIND`); the old test is unchanged and
  passes; `test_u29_flight` asserts it.
- `test_u27_weapons` `test_the_salvo` (33 Hagel fired, 24 expected): its jet flies 150 m up along the fixture's
  runway, inside the new gate, and was rearmed in mid-test. That is the pass working; the test now keeps the crew's
  next load far off (`w.pass_cd`) and counts one load as before. One line and a comment changed in that test.

The measurement: 3 fights before, 3 + 3 after on Easy, 3 before and 1 after on Assisted (each 27.6 s), the step time
twice. smoke_jet_flight, smoke_bailout, smoke_botmode_jet and smoke_totenvogel ran before the near miss was taken
off the demons and were not run again (the change removes a widening; the weapons smoke and the tests ran after).

## Not done
- **The target**: Easy −22.3 % (−24.7 % and −20.0 %), not −25 %. Assisted not measurable.
- **Waste 2, the turn-round, is not smaller.** It is the airframe's turn on Easy and the pilot's own geometry; the
  way to shorten it is Easy's turn help, which is the flight model next to the landing files, so it was left.
- **The Hagel against the ship**: 3 hits of 77. A wider fuse for air targets on Easy and Assisted
  (`jet_weapons.json rocket.fuse_m`, 1.0) is the next thing to try; not done, not measured.
- **Section 3** (bot mode's bombs on the spine, or the key feel): not done, neither.
- The `particles_is_inactive` warning (`blast_fx.gd:481`) and the other places that free emitting particles at once:
  listed above, not changed (not flight's files).
- Bot mode in the jet does not fly rearm passes on purpose (`gravelight/bots/` is not mine); it takes a load only if
  it happens to be low over the runway.
- The rearm pass in a network game was not run (the stores are the pilot's own machine's; no message was added).
- Nothing was rendered: the rearm ring, arrow and panel lines were never seen on a screen.

## Only checked headless
All of it. In particular: the particles fix (the error cannot appear headless), the HUD's rearm mark and lines
(drawn through code paths the tests call, never looked at), the rearm sound.

## What only the owner can do
- Play one airship fight and send the log: the count of `Parameter "particles" is null` says whether flight's two
  paths were the ones.
- Look at the rearm mark over the runway and the two panel lines, and say whether a pass should also give fuel or a
  patch (it gives neither, so that landing keeps its point), and whether Direct should have it.
- Decide the ship's flak on Assisted (above).

## The five settings to tweak first
1. `data/gravelight/jet_weapons.json` `rearm_pass.on` (true; false is the game before).
2. `data/gravelight/jet_weapons.json` `rearm_pass.cooldown_s` (30: seconds until the crew has the next load).
3. `data/gravelight/jet_weapons.json` `rearm_pass.max_agl_m` and `side_m` (150 and 150: how low and how near).
4. `data/gravelight/jet_weapons.json` `dry_switch.on` (Easy and Assisted true, Direct false).
5. `data/gravelight/jet.json` `cannon.near_miss` (Easy 0.5, Assisted 0.25, Direct 0).

## Wiki
**Rearming in the air.** When the Irrlicht are gone the jet says so and marks the runway. Fly along it low (under
150 m) for a second and the ground crew's load is aboard: cannon rounds, Irrlicht, Hagel, bombs. The crew needs
30 seconds before the next one. Fuel and repairs still need a landing.

**The dry switch (Easy and Assisted).** Press fire with an empty weapon in hand and the jet brings the loaded one to
hand and fires it. Direct keeps the switch key only.

**The cannon's near miss (Easy and Assisted).** A round that passes close beside a part of the airship bursts on it.
On Direct it has to hit.

## Morning report lines
- Flying: out of missiles, you now fly low along the runway for a second to rearm instead of landing (fuel and repairs still need a landing); on Easy and Assisted the fire key switches to the loaded weapon by itself and the cannon forgives a near miss.
- Measured with the scripted pilot on Easy: the airship fight went from 559 s to 434 s (22 % shorter, target was 25 %), on target 3.8 % to 5.0 % of the time, no jets lost. Assisted could not be measured: the ship's flak shoots the jet down on take-off.
- The "particles is null" errors: the jet's two possible sources are fixed, but most of the 21 came on foot; your next game log will show how many are left.
