# Brief: T-375, flak at the edge (the owner: "include ant air if the plane starts going to far")

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/u27b-flak`, branch `u27b-3-flak`. Read
`docs/u27b/WORKER_RULES.md` and `docs/u27b/CONTRACT.md` first, then `docs/u27/t363_assist.md` (Easy turns home by
itself) and `docs/u27/t369_totenvogel.md` (the airship's own flak guns: reuse their burst look and sound where they
fit). Your note is `docs/u27b/t375_flak.md`.

## Today
`jet.json` `bounds`: past `warn_m` (800 m from the centre) the HUD says BOUNDARY; past `turn_m` (900 m) the
instructor takes the jet and turns it home on every level (`JetFlight._step_air`, `JetRules.bounds_state`,
`home_aim`). Nothing in the world explains it.

## The design (build this)
The country beyond the map is held by batteries the pilot never sees up close. Fly toward them and they open up.

- **Ranging fire** (past `warn_m`): tracer rising from the ground beyond the edge ahead of the jet, bursts 60 to
  150 m off (dark puffs with a flash, a thump that arrives late by distance, a light shake), no damage. The HUD
  says FLAK: TURN BACK with the bearing home. It gets closer by the second.
- **Aimed fire** (past `turn_m`, or `ranging_s` seconds of ranging): bursts bracket the jet; each has a chance to
  hit that grows with time outside and falls when the jet is heading home, jinking hard, or very low. A hit takes a
  part of the airframe through `flight.hurt(amount, part)` (splinters: mostly small, now and then an engine).
  Staying out for `kill_s` (about 15 s on Direct) brings the jet down, which leads into the fall (T-376) if the
  pilot ejects. Turning for home ends aimed fire within `relent_s`.
- **By level** (through `JetAssist.pick` on keys in `jet_flak.json`): **Easy** keeps today's turn home; the flak is
  the reason given for it: ranging fire only, never a hit while the assist is flying the turn. **Assisted and
  Direct**: no forced turn at `turn_m`; the flak is the wall. The forced turn moves out to `hard_m` (pick it from
  where the far country and the terrain actually end; say what you found) so nobody flies off the world.
- The ceiling keeps its own rule (do not add flak to it).
- The batteries are a ring of fixed fictional positions beyond the edge (seeded per map, in the table): the tracer
  comes from the nearest two or three, so the pilot can read where it comes from. No models needed: muzzle flashes
  on the far ground and the tracer are enough; at night they should read from the cockpit.
- Demons, the airship and the rocket site are unaffected. Flak never fires at a jet inside `warn_m`, at a parachute,
  or at anything on the ground.
- **Co-op**: the pilot's own machine or the host decides hits as the jet's damage already is decided (read how
  `JetDamage` and the hub's `net_by_*` do it and follow it); everyone sees and hears the bursts.
- **Cost**: pooled bursts and tracers, a cap on live ones, nothing allocated per frame; say what a second of aimed
  fire costs.
- Sound: synthesized, our own (`tools/gen_audio_jet.py` and `audio.json`, as UPDATE 27's sections did).

## Numbers to report
A scripted pilot flying straight out on each level: the time from the first ranging burst to the first hit, hits
and damage per 10 s outside, time to lose the airframe, and what turning back at each stage costs (10 seeds a row).
On Easy: zero damage in 10 runs that follow the turn home.

## Tests and smokes
`test_u27b_flak.gd` (the stages by distance and time; no hit inside the ring or on Easy's turn; the chance curve;
the pool's cap; frame-rate independence at 30 / 60 / 144 Hz), a smoke `smoke_jet_flak` (one RESULT line: flies
out, is ranged, is hit, turns back, fire stops; the Easy case). Keep `test_t295_flight`, `test_u23_*`,
`test_u27_assist*`, `smoke_jet_flight`, `smoke_autoland`, `smoke_totenvogel_online` green (a test that pins the
forced turn at `turn_m` on Assisted or Direct changes honestly: say which). Two WSL frames, day and night, of aimed
fire from the cockpit, looked at; copy to the main checkout's `morning/screenshots/u27b/after/flak/`.
