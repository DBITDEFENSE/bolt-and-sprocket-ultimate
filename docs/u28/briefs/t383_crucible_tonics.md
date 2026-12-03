# Brief T-383: the Crucible and the tonic places (the owner's list, items 4, 5 and 9)

- **9. "A chest-high collider nobody can see stands in front of the Crucible on every map. It should go."** Find it
  first (the Crucible's own scene or script: a collision shape, an interact area on a solid layer, a stand-in left
  from an older model). Show it with a probe: a capsule walked at the Crucible from the front on each map stops
  short before, and reaches the machine after; bullets and thrown things pass where there is nothing to see. Do not
  remove the collision the visible machine needs.
- **5. "On Kaltenbrunn and the remaining Groom Lake maps it has a back plate and a flue. It should be built into the
  wall as it is on the Inn."** Read how the Inn does it (the alcove, the wall around it, how the flue leaves) and
  build the same for every other map that has a Crucible: list the maps, and for each the room, the wall chosen and
  why. Gameplay does not move: the use point, the prompt, the navmesh the dead and the bots walk, and the sight
  lines of windows near it stay as they are (say where you had to move anything, and by how much). WSL frames of
  each, before and after, looked at; the owner's November note on art passes applies: an unlit or undrawn face is
  what "looks incomplete" means, so look at every side a player can see.
- **4. "Today only the Inn deals its tonic machines to new places every match. The other maps should too."** Read
  the Inn's layout (`PerkLayout`, the seed, the candidate places, how the minimap, the bots, the prompts and co-op
  late joiners learn the layout). Give every other map with tonic machines a set of candidate places (more places
  than machines; each tested: reachable, on the navmesh, the use point clear, not inside a locked start room unless
  the original was, power rules kept) and the same seeded deal. Co-op: one deal for everybody. Bots find them
  (T-382 is working on bots arriving at shops: do not edit `gravelight/bots/`; tell the lead what the bots need).

Tests `test_u28_crucible.gd`, `test_u28_tonic_places.gd` (every candidate place on every map is legal; two seeds
give two layouts; a late joiner reads the host's); the maps' own smokes and `smoke_bots_shop_*` stay green.
