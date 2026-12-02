# Brief: T-368b, the demons come to the pilot's nose (section 8, second pass; the lead's design)

T-368's first pass (merged, `docs/u27/t368_demons.md`) made the demons bigger, gave the attack a tell and a straight
run, capped the waves by level, added the glow, the trail, BEHIND YOU and the co-op mirror. Its own numbers show the
section's goal is **not met**: the scripted pilot hits 0 to 4 % of its rounds and almost never kills, and in the
close-up capture (`morning/screenshots/u27/after/t368_demons/demon_close.jpg` in the main checkout) the demon cannot be
seen at all by day: only the HUD mark shows. The reason is in that note's BEFORE paragraph: **the demons sit on the
jet's tail** (26 m behind, out-turning it), so the nose never meets one. No hit volume fixes that. The fix is where
they fly.

## The design (build this)

**1. A demon's life is a loop of passes in front of the pilot, not a tail chase.** States (replace or reshape what is
there; all numbers per level through `JetAssist.pick` on keys in `jet.json demons`, shown Easy / Assisted / Direct):

- **FORM**: the demon flies to a slot **ahead** of the jet: 350 / 320 / 280 m out along the jet's flat heading, spread
  left or right by 40 to 120 m and up or down by up to 40 m (seeded per demon), and holds it by matching the jet's
  velocity (the slot moves with the jet, so from the cockpit the demon hangs in the windscreen, drifting). It stays
  2.0 / 1.5 / 1.0 s at least and until it is its turn (one attacker at a time on Easy, two on Assisted, three on
  Direct). It may be shot here: this is the easy shot, on purpose.
- **TELL** (0.6 s, kept): the wing flare, the screech, a glow pulse.
- **RUN**: the straight attack run **toward the jet from ahead** (a head-on or a quartering pass), 2.6 s or until it
  passes the jet, closing at its own speed minus a share of the jet's so the closing speed is 60 / 80 / 110 m/s (a
  pass a person can track); its claws hit only if it passes within its reach, its bolt (if it has one) is fired once
  early in the run with the tell it already has.
- **BREAK**: it passes by, climbs or dives away to one side for 1.5 s (a clear shot at its back for a pilot who
  turns), then goes back to FORM **ahead** of wherever the jet now points (it overtakes: give it the speed for that,
  `reform_speed_mult` on its boost speed; it flies wide of the jet, not through it).
- **TAIL** (not on Easy): on Assisted and Direct one demon at a time may sit on the tail for at most 6 / 9 s, with
  the BEHIND YOU warning; a break turn of more than 3 G for 1.5 s, or the time running out, makes it overshoot into
  BREAK ahead of the jet. Never more than one on the tail.
- A demon hit in FORM or RUN flinches (0.4 s, no jink) and keeps its line: being hit does not make it harder to hit.
- When the jet lands, taxis, is on the approach inside the auto-land or the pilot bails, the demons break off (keep
  what exists for that).

**2. They must be seen.** By day and by night, at 200, 500 and 800 m, in the fog: the glow is an unshaded additive
billboard that ignores the fog (`disable_fog` on the material, or draw it so the fog cannot hide it), with a size that
never falls under about 6 px on a 720p screen (scale with distance), a warm core and a darker ring so it reads on
snow and on sky; the body itself gets a dark silhouette against the bright sky (check its material is not washed to
white by the fog at 100 to 300 m; a rim or an emissive floor is fine). The trail stays. Captures must show the demon
itself, not only the HUD mark.

**3. The scripted pilot is a tool of this section, so make it fair.** `tools_src/demon_probe.gd`: the "novice" flies
on Easy with the test pilot's Easy mode, picks the demon nearest its nose that is ahead of it, points at the
**gunsight's lead marker** for it (the same `JetGunnery.leads()` the HUD shows a player) with 0.35 s of lag and 1.5
degrees of wander, fires while inside 3 degrees, never pulls more than the level lets it; the "skilled" one has 0.1 s
and 0.5 degrees. Cannon only for the tuning; a second probe mode fires the Irrlicht on a solid lock (one missile, one
demon).

**4. The numbers to reach on Easy** (10 seeds, 120 s each, novice, cannon only): time to kill a demon under 15 s on
average, hit rate of rounds over 12 %, at least 4 kills a run, airframe lost under 30 % a run (they stay dangerous:
over 5 %). Assisted novice: under 25 s. Report the table for all three levels and both pilots, with the BEFORE row
from T-368's note beside it. If a number cannot be reached with the levers above, use these next, in this order, and
say which: the cannon's `demon_damage` against demon health per level, the FORM hold time, the closing speed.

**5. Small things.** The BEHIND YOU tone gets its own synthesized sound (`gen_audio_jet.py`, an `audio.json` key)
instead of `ui_tick`. The co-op mirror keeps working with the new states (the snapshot carries the state for the tell;
`smoke_jet_demons_online` passes). `demon_shots.gd` prints a stack trace near line 93: find it and fix it.

**Tests**: update `test_u27_demons.gd` (FORM holds a slot ahead of a jet flying straight and of one in a steady turn;
one attacker at a time on Easy; the run comes from the forward hemisphere; no tail state on Easy and at most one for
at most the time limit on the others; the flinch; the closing speed; frame-rate independence of a whole pass at 30 /
60 / 144 Hz), keep `test_t295_*` green (update a pinned number honestly), and `smoke_jet_flight`,
`smoke_jet_weapons`, `smoke_jet_weapons_online`, `smoke_jet_demons_online`.

**Captures** (rendered off-screen, look at each): a demon in FORM in the windscreen at 300 m by day and by night, the
tell, a run coming in, a break, 800 m by day; a 10 s clip of one whole pass from the cockpit on Easy if the clip tool
allows. Copy to the main checkout's `morning/screenshots/u27/after/t368_demons/` (replace the old set).
