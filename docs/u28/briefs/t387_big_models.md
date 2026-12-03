# Brief T-387: more detailed big models (the owner's list, item 6) — wave 2

"Kaltenbrunn's locomotive and boxcar, Groom Lake's trucks and bomber, the ships off Totenhafen. The C-47 wreck
should be readable at night; today it is as dark as the sky behind it."

Read `docs/ART_BIBLE.md`, how the Sherman was rebuilt (DECISIONS: "a rebuilt Sherman"; `docs/u18/`) and how the
Ho 229 and the airship were modelled (`docs/u23/`, `docs/u27/t369_totenvogel.md`): those are the standard. Find
each model's builder (the map generators `gen_map01.gd`, `gen_map04a.gd` and their kin, `test_c47_wreck.gd`,
`test_map01_detail.gd`). Another session has owned airfield and plane models before: check `git log` on a file
before you rebuild it and leave anything with a commit from the last three days that is not ours.

Order (do them in this order and stop cleanly where the time ends; a finished model beats four half ones):
1. **The C-47 wreck at night.** This is a lighting and material problem first: look at it at night from where the
   player meets it (a WSL frame) and make it read: its own faint moonlit rim, a paler weathered skin than the sky,
   the fire or a lamp that the scene can justify, snow on its upper surfaces. Do not change the time of day or the
   map's sky for it.
2. **Kaltenbrunn's locomotive and boxcar**: the player stands next to these. Running gear (wheels, rods, springs),
   the boiler's bands, rivets as normal detail not geometry, the cab, buffers and couplings, the boxcar's planking,
   door gear and underframe; weathering, snow, soot.
3. **Groom Lake's trucks and the bomber.**
4. **The ships off Totenhafen**: seen far off: silhouette, superstructure, masts, a few lit ports; cheap.

Rules for each: our own geometry built in code or Blender by us (or CC0 with `LICENSE.txt` + `SOURCE.txt`); no
real-world maker's names, unit markings or insignia on anything; **collision, navmesh, cover and sight lines do
not change** (keep the old collision shapes; if the new model is visibly larger or smaller than its collision
anywhere a player can touch, fit the model to the collision, not the other way); a triangle and draw-call budget
per model stated before and after, with LODs or a visibility range for what is seen far off; the map's FPS smoke
or perf tool no worse. Frames (WSL, behind the lock, looked at, every side a player can see, day and the map's own
night): before and after of each, copied to the main checkout's `morning/screenshots/u28/models/`. The owner's
November note on art passes: "looks incomplete" came from unlit and undrawn faces, so walk round each one.
Tests `test_u28_models.gd` (each model builds, its budget, its collision unchanged); the maps' art tests and
smokes stay green.
