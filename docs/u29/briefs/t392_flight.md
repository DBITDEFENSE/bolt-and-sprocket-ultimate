# Brief T-392: flying ("make flying better")

The owner gave no detail. What we know comes from their own game of 2026-12-08, 19:09: the log is
`.smoke_logs/u29/owner_game_2026-12-08.log` in the main checkout (19,240 lines; grep `[jet]`, `[FlightView]`,
`[totenvogel]`, `[botmode]`, `ERROR`, `SCRIPT ERROR`). In it:

- the Ho 229 was boarded five times and the game never closed on boarding (T-380: small props were off);
- the airship's second visit (round 14) took **718 s** to bring down in the air; on its third (round 26) the pilot
  boarded twice during the fight, the ship **landed** at t = 819 s and the game was closed a moment later;
- `ERROR: Parameter "particles" is null` many times, from `gravelight/enemies/nachtmahr.gd:730` `_fall`, called by
  `gravelight/world/jet/fall_demons.gd` (the fall after an eject);
- other engine errors whose source the log may or may not name (`mesh_get_surface` / `mesh_get_blend_shape_count`
  near line 8878 of the filtered log, `canvas_item_add_polygon` near 15868).

So "better" is read as two things, in this order.

## 1. Nothing flight raises an error in the owner's log
Read the log, list every error and script error that comes from the jet, the fall, the demons or the flight view,
find each cause and fix it at the cause (a freed particle node used after the pool took it back is the likely one in
`_fall`). Where the log does not name a script, find it by running the same situation headless (the fall: the dev
launcher's "Eject — the fall" path; the airship: `smoke_totenvogel`) and reading the output. A test for each one you
can reach. Errors that are not flight's (the menu's `p_image.is_null()` texture lines, known with the separate
render thread) are listed in your note, not chased.

## 2. A sortie against the airship that wastes less of the pilot's time
Measure first, with the scripted pilots (`JetTestPilot`, the airship smokes' pilot) on Easy and on Assisted, one
human's scaling, three seeds each, the whole fight from the siren:

- seconds per phase and for the whole fight;
- per attack pass: seconds with a part in the sight, rounds fired, hits, damage; seconds from the end of one pass to
  the start of the next (the turn-round);
- seconds lost to each of: flying out to the flak wall and back, ground avoidance pulling the nose off, running dry
  (cannon, missiles, bombs, fuel) and going home to rearm, the jet lost and the walk back to a new one, the vent
  curtain, waiting for a part to be exposed.

Put the table in your note. Then take the **three largest wastes** and make each smaller with changes to the jet's
own handling, aids, weapons, HUD or rearming (`gravelight/world/jet/`, `data/gravelight/jet*.json`), and show the
same table after. Rules for these changes:

- **Not the ship.** `gravelight/enemies/totenvogel/` and `bosses/totenvogel.json` belong to T-394 (it also gets
  flak guns on the ground that shorten the fight). If your measurement says the ship itself is the problem (hp,
  armour, a phase that only waits), write the numbers in your note for the lead; do not edit it.
- **Every number in data**, with the old value in a `_t392_doc` beside it so the owner can put it back.
- **Direct mode's flight model keeps its numbers**: a pilot who chose Direct chose the raw aircraft. Help goes into
  Easy and Assisted, into things every level shares that are not the flight model (the sight, the marks, rearming,
  the HUD), or behind a setting.
- **Nothing that plays the fight for the pilot**: the pilot still aims and fires.
- Bot mode in the jet (`vehicle_bots.json`) must fly no worse: `smoke_jet_botmode` or its nearest stays green.
- Target: on Easy and on Assisted the scripted pilot's whole fight is at least a quarter shorter than before with
  the same seeds, and the pilot is on target for a larger share of it. If you cannot reach that honestly, hand back
  the table and what you tried.

## 3. If time is left
One of the two open small things, your choice, said in your note: bot mode drops bombs on the spine in phase 3
(`vehicle_bots.json`, `docs/u27b/t377_vehicle_bots.md`), or the key feel the owner was asked about and never
answered (`jet_controls.json keys`), measured, not guessed.

## Not yours
- The jet's start (T-380 open): `jet_mods.gd`, `jet_flight.gd` `_start`, `flight_view.gd`,
  `jet_perf.json small_props`. Leave `small_props.on` false.
- **Landing, in any form**: `jet_autoland.gd`, `jet_landing.gd`, `jet_landing_mod.gd`, `jet_landing.json`, a
  go-around, the long landing, the landing guide. Flight school. UPDATE 23's section 8. These were stopped and the
  owner has not decided on them (`docs/u29/WORKER_RULES.md`).
- The airship, the bots' ground brain (`gravelight/bots/`), the maps.

Performance is part of it: nothing new may allocate, raycast or search the tree per frame in flight; give the jet's
step time before and after (headless, 600 frames).

Tests `test_u29_flight.gd`. Run once at the end: the script check, your tests, `-gselect=test_u27`,
`-gselect=test_u27b`, and the smokes `smoke_jet_flight`, `smoke_jet_weapons`, `smoke_totenvogel`, the fall's smoke,
the jet's bot-mode smoke.

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/fps-shadows`, branch `u29-2-flight`.
Note: `docs/u29/t392_flight.md`.
