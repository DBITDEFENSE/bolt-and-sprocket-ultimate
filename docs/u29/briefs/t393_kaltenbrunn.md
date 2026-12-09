# Brief T-393: Kaltenbrunn ("improve second map")

The second map is `map01_kaltenbrunn` (the mine; Map 0 is the Inn). The owner gave no detail. Twice before, a pass
on this map came back with "it looks incomplete" and "the new building on the second map looks bad", and both times
the cause was something no geometry check sees: a facade that was a black box before the power, a room nearly
unlit, a collider with no drawn face, a prop that read as a stray object. So this section **looks first**.

## 1. The audit (before any change)
Render the map's capture cameras under WSL (`data/gravelight/capture_cams.json`, set `u10_map01` and any later
Kaltenbrunn set; `tools/wsl_capture.sh` / `tools/wsl_godot.sh`: read them first; one render at a time, the shared
lock, 8 GB free), **before the power and after it, by day and at night** where the map has both. Add cameras until
every zone a player walks through has at least two views from the player's own eye height on the player's own way
in. Save them as `morning/screenshots/u29/kaltenbrunn/before/` in the main checkout.

Then judge every frame and write a list in your note, worst first, each with its camera: places that are black or
flat before the power; faces not drawn (holes where a collider is); a building that does not read as a building
from the approach; rooms with bare walls and floor and nothing a miner left behind; props that float, sink, clip or
read as a stray thing; textures stretched, tiled in stripes or too red (the owner has an open note that the brick
may be too red: decide from the frames, by day); the locomotive's shaded side (very dark by day in UPDATE 28's
frames); lights with no visible lamp, lamps with no light.

## 2. The fixes
Take the list from the top and fix as many as fit, **at least the worst ten**, through the generators
(`gen_map01*.gd`, `detail_map01*.gd`; never edit the `.tscn` by hand; regenerate once at the end with everything
in). Kaltenbrunn is a working mine in the winter of 1944: coal dust, lamp rooms, tally boards, tools left mid-shift,
frost at the doors. Use the kit the other passes built (`Props`, `PropsStory`, the surface sets, the lamp kit) and
`docs/ART_BIBLE.md`; our own procedural work or assets already in the repo with their licence files, nothing new
from outside without `LICENSE.txt` and `SOURCE.txt`.

Known open items on this map, to do in the same regeneration:
- the bracket lamp over the new wall gun on the Rail Yard's west wall (the launcher's Upcoming list: "needs the map
  built again");
- the riveted breast over the walk behind the Crucible: the 3.2 m Foreman would clip its lowest girder if his fight
  goes there (NEEDS_DEVIN 2026-12-03): raise or move the girder, the walk and its collision unchanged;
- anything `probe_shop_floors` or the map's smokes report on this map that is the map's fault, not the bots'.

## 3. The rule that bounds this
**This is an art and lighting pass: gameplay timings, hitboxes, the navmesh and prompts do not change.** The map's
navigation fingerprint test must pass without being re-set; no door, shop, spawn, zone, price or route moves; a new
prop that stands on a walkable floor stands where nothing walks (check with the map's path probes and
`probe_invisible_walls`) and gets no collider that changes a path. If one fix on your list needs the navmesh to
change, leave it out and write it in your note for the owner. Frame cost: count the map's draw calls and lights
before and after from one WSL frame at the busiest camera; no more than a tenth more, and no new shadowed omni
lamps (T-258: cube shadows are what cost the owner's frame rate).

## 4. Show it
The same cameras again as `morning/screenshots/u29/kaltenbrunn/after/`. Look at every after frame yourself before
you hand back: a fix you have not seen rendered is not done. Put six before/after pairs in your note by file name
(the lead puts them in the launcher's news).

## Not yours
Map 0 and every other map, `gravelight/bots/`, the jet, the airship. Do not rebuild the locomotive or the boxcar
models (T-387 did them; you may light them).

Tests `test_u29_kaltenbrunn.gd` (what a unit test can hold: the lamp exists over the wall gun, the girder clears
3.4 m, the navigation fingerprint unchanged). Run once at the end: the script check, your test, `-gselect=map01`,
`-gselect=mapdata`, `-gselect=capture_cams`, the licence gate, and the smokes `tools/run_smokes.sh <dir> map01`.

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/parkour`, branch `u29-3-kaltenbrunn`.
Note: `docs/u29/t393_kaltenbrunn.md`.
