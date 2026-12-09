# T-393: Kaltenbrunn ("improve second map")

Branch `u29-3-kaltenbrunn`, base `253583d5`. Worktree `.wt/parkour`.

## DECISIONS paragraph (for the lead to copy)

**T-393 (UPDATE 29): Kaltenbrunn, a looking pass.** The map was rendered under WSL before any change: 201 cameras
(`data/gravelight/capture_cams.json`, set `u29_kaltenbrunn`: every zone at least twice from the player's way in,
at night before the power, at night after it, by day before it and by day after it), every frame judged, and a list
written worst first (below). What the frames showed was not missing geometry but **missing light after the power**:
the Core Vault's aisles, the lab's drift, the three ramps, the Generator Hall, the lift bay and the maintenance
stairs were darker after their own switch than the surface is by moonlight. The fixes are lamps with their fixtures
(15 unshadowed omni lights more, 204 to 219, 7.4 %; no new shadowed lamp, no collider, no navmesh change) and
stronger values on lamps that were already there, all through `gen_map01.gd` (`_dress_u29()` and six lines marked
`T-393`). Three calls worth keeping: (1) the pale slab over the maintenance stairs was the **landscape's snow
hillside coming up through the stair house** (the terrain's shelf ends at z 58, the stair house runs to z 60); it is
hidden by a drawn concrete block in the room's south end, not by moving the terrain's hole, because that would open
a gap along the whole south edge of the yard. (2) By day every wall a player sees walking north from the Waschkaue
is in its own shade, because the shared day cycle puts the noon sun toward -Z, which is this map's north. The map's
row in `day_cycle.json` gets `ambient_energy_day` 1.3 (default 0.9); the cause (a per-map sun bearing) is shared
code and is left for the owner. (3) The brick is **not** too red: in neutral light (`d1_B_mosin_wall`, `d1_A_gate`)
it is brown-red; it only goes orange beside the brazier and under sodium lamps. No change. The Crucible's riveted
breast now clears the 3.2 m Foreman (lowest part over the walk 3.63 m, was under 3.4; `crucible_rooms.json`
`surround.bridge_y` 3.85; walk and collision unchanged). The lamp over the Mosin-Nagant on the Rail Yard's west
wall was already in the scene since T-387's regeneration; it is seen lit before the power and has a test now.
`tools_src/capture.gd` (shared) got a `--cost` flag that prints draw calls, primitives and lights per camera.

## The audit list, worst first (camera names are in set `u29_kaltenbrunn`; mean frame brightness 0..255 in brackets, before -> after)

| # | What | Cameras | State |
|---|---|---|---|
| 1 | Core Vault after the power: the aisles behind the four pillars, the pillars' backs and the cavern walls black | `n1_I_from_sw` (17 -> 33), `n1_I_ne_corner` (21 -> 38), `n1_I_skyhook` (24 -> 35), `n1_I_from_nw` (19 -> 26) | fixed: a caged lamp on each pillar's outer face, the old pillar lamps from 7 m / 1.0 to 10 m / 1.7 |
| 2 | The lab's drift: one lamp in 27 m | `n1_R_h_corridor` (17 -> 45), `n0_R_h_corridor` (13 -> 16) | fixed: two caged lamps on alternate walls, a lantern for before the power |
| 3 | Maintenance stairs: foot and landings flat red, also after the power | `n1_M_bottom` (19 -> 40), `n1_M_landing1` (29 -> 37) | fixed: the three lamps stronger, a fourth at the foot's west wall |
| 4 | The three ramps: a black hole from the top before the power, dim after | `n1_R_f_foot` (24 -> 45), `n1_R_f_down` (27 -> 44), `n1_R_g_foot` (24 -> 40), `n1_R_h_down` (25 -> 41), `n0_R_f_down` (13 -> 18) | fixed: lamps stronger, a second lantern near each head |
| 5 | Generator Hall the dimmest lit room after its own switch | `n1_G_from_se` (28 -> 40), `n1_G_from_ne` (30 -> 44), `n1_G_south_lane` (31 -> 43), `n1_G_gap12` (33 -> 47) | fixed: its five lamps from 16 m / 2.0 to 19 m / 3.4 |
| 6 | Rail Yard before the power: locomotive and boxcar two black shapes, by day as well | `n0_B_loco_west` (30 -> 37), `d0_B_loco_west`, `n0_B_from_mess_door`, `n0_B_east_lane` | partly: two lanterns on the ballast, the day ambient. The models' dark paint is T-387's and not mine to change |
| 7 | By day before the power every wall seen walking north is black | `d0_A_gate` (79 -> 83), `d0_A_kar98k` (80 -> 85), `d0_A_headframe_s` (55 -> 60) | partly: `ambient_energy_day` 1.3. The cause is the sun's bearing (owner, below) |
| 8 | Lift bay below: a red box | `n1_E_liftbay` (33 -> 42) | fixed: its lamp from 8 m / 1.2 to 10 m / 2.2 |
| 9 | Core, the installers' bench unlit | `n1_I_installers` (27 -> 45) | fixed (the south-east pillar's new lamp) |
| 10 | Gatehouse lane: the hoist house's wall a black slab, its caged lamp over the iron door never lit | `n1_A_gatehouse_lane` (52 -> 65) | fixed after the power: the lamp glows and lights the face. Before the power the face stays dark (the yard's lamps come on with the sweep) |
| 11 | Chapel west aisle: the confessional a black box on an unlit wall | `n1_F_west_aisle` (34 -> 48), `n0_F_west_aisle` (29 -> 42) | fixed: a wall lantern |
| 12 | Stair head: a pale blank slab in the room's south end (the snow hillside inside the stair house) | `n0_M_top`, `n1_M_top`; new camera `n1_M_landing1_up` | fixed: a drawn concrete block |
| 13 | Administration upper floor: bare, a flat blotchy ceiling | `n1_C_upper_s` (113 -> 80), `n1_C_radio_room` (119 -> 98), `d0_C_upper_s` | follow-up, the ceiling fixed: boarded under the eaves slab, the beams 8 cm proud. Still bare of props |
| 14 | Chapel long walls: the wood texture smeared along the wall, the floor reads red | `n1_F_east`, `n1_F_north_w`, `n1_F_altar`, `n0_F_from_nw` | follow-up, the walls better: the chapel's own copy of the salt lays its strata 10 m long instead of 28 m. Close to a wall at a flat angle it still streaks. The floor's material is untouched; it reads less red where the two new sconce lights reach |
| 15 | Chapel pews: black slabs | `n1_F_from_lift` (51 -> 58), `n1_F_from_nw` (53 -> 65) | follow-up, fixed: scrubbed pine boards between stained oak ends. Two of the north wall's sconces got their light; light alone did not do it (below) |
| 16 | Lab before the power: dark east of the first rooms, blotchy plaster | `n0_H_hall_e`, `n0_H_coldstore`, `n0_H_specimen` | left: the emergency look is the design (D-063) |
| 17 | Generator Hall before the power: red and dark | `n0_G_from_se`, `n0_G_from_ne` | left: same design |
| 18 | Rail Yard east lane after the power: the boxcar's side black | `n1_B_east_lane` (41 -> 48) | follow-up, partly: a third gooseneck on the east wall lights the lane, the rails and the boxcar's end. The black flank beside the camera is the locomotive's tender; its black paint stays black |
| 19 | "Is the brick too red?" | `d1_B_mosin_wall`, `d1_A_gate`, `d1_A_east_lane` | decided: no (see above) |
| 20 | Camera notes, not map faults: NPC name labels show with `hud_off`; the opening miner stands in front of `*_A_kaue_inside`; the Tesla mast hides "SCHACHT II" in `*_A_headframe_s`; a post stands before `*_A_yard_from_se` | | my camera placements |

Twelve of the first twelve are fixed or partly fixed (ten fixed, two partly).

## Follow-up after the lead's review (same branch, a second commit)

**The purple timbers (`n1_R_h_corridor`, `n1_R_f_foot`).** The timber sets are material `pine`
(`gravelight/world/materials.gd`: a brown ramp, (0.20, 0.14, 0.08) to (0.46, 0.35, 0.21)); the look pass takes its
saturation to 0.395 (`data/look/_materials.json`), so it is close to grey-brown and shows the colour of whatever
light it gets. The purple is light, not the material and not the renderer:
- The Core level's ambient is violet by design (`data/look/map01_kaltenbrunn.json` zones.core `#42336b`, set by
  `depth_grade.gd` from the camera's height, under -12.6 m). Without volumetric fog (the WSL frames, and the game's
  Low preset) `depth_grade.gd` adds `core_no_fog_fill` 1.6 to its 0.62, so it stands at 2.22 against 0.43 with
  SDFGI and fog on. A frame with the fill off and one at 0.43 (the owner's level) still showed the near sets purple,
  so it is not only the software renderer.
- The vault's violet flood (30 m, unshadowed, 15 m west of the drift) reaches the same faces through the door.
- Every lamp of the drift hangs east of its first two sets. The faces a player sees walking in from the vault look
  west: they had no lamp light at all, only the violet. Farther sets, lit by a lamp from the west, already read as
  timber in the same frame. The same sets seen from above the Core level (`n1_R_h_down`, `n1_R_f_down`, camera at
  -12 m, the depths' grade) read brown.
- The LUT keeps violet at full saturation and greys the warmer rock, which widens the gap between the two.

Fix: one caged lamp over the vault door on the drift's side (`_dress_u29()`, 10 m / 1.9, with the power). In
`n1_R_h_corridor` the first sets now read as pale old pine. The grade, the LUT, the vault's flood and the material
are untouched.

Where else `pine` stands on this map: the three ramps' sets, the yard's log pile, the barracks' bunks, the mess benches, the chapel's
doorway frames, the lift bay. Above -12.6 m it reads brown in every frame. At the three ramp foots the first set
stands 1.2 m from the violet lamp that is "the heart's violet climbing the ramp" (`_dress_ramps`, on purpose) and
reads violet on the face toward it; the sets above it read warm. Left as it is: that lamp is Nachtglas light, which
ART_BIBLE section 6 allows. Before the power the drift's first sets are still lit by the violet ambient alone.

**The Core pillar's plinth (`n1_I_from_sw`).** Inside the vault, under the violet ambient and the heart's floods:
violet light on grey machine paint, which is right by the palette row "Kaltenbrunn Core, violet, full saturation".
Unchanged.

**Items 13, 14, 15, 18:** see the table. All four done or partly done:
- 15, the pews. Two sconce lights on the north wall did not change them: a 1.5 lamp 6 m off leaves about 2 % on dark
  stained wood. One frame with the Compatibility renderer's per-mesh light cap at 256 instead of 32 looked the same,
  so the cap was not the reason. The wood is: boards and front planks `pine`, ends `furniture` (were `furniture`
  and `beam`). The two lights stay (their sconces had a glow and no light).
- 14, the walls. `_chapel_salt()` gives the meshes inside the chapel that use the shared `halite` a copy with
  `uv1_scale` (0.1, 0.3, 0.1) (the shared one is (0.035, 0.3, 0.035)); same textures, same name `mats_halite` for
  the glint pass. The shared material and the salt outside the chapel are unchanged.
- 13, the ceiling. What was seen was the underside of the eaves slab (`stucco_trim`, 6.9 m), not the roof. A drawn
  lining of `floorboards` 3 cm under it.
- 18, the lane. `goose("B_RAILYARD", (59.85, 3.5, 32.0))`.

**Numbers after the follow-up.** Navigation fingerprint `[10, 1148, 1053, 48578621]`, colliders
`[495, 495, 29090944]`, 227 gameplay nodes: unchanged, not re-set. Omni lights 219 -> 223 (+4; 9.3 % over the 204
base, cap 224), no new shadowed light. Draw calls at the busiest camera were not measured comparably: a short
render reaches `n1_A_yard_from_se` while the power is still coming on (it printed 752 to 858 draws in three short
runs against 1530 in the full run). What was added is one ceiling block, three lamp fixtures and one gooseneck. Tests, once on the final code (on top of
u29-lead `ccc5864f`): script check 1340 scripts, 0 failed; `test_u29_kaltenbrunn` 8/8 (81 asserts); `-gselect=map01`
41/41; licence gate current (117 folders); the nine map01 smokes PASS.

**Regenerations in the follow-up: three, not one.** The first had the four items; the frames showed the ceiling
lining was not seen (a wrong material key, then the eaves slab below it) and the pews unchanged, and the timbers'
lamp came after its diagnosis. The scene in the commit is the third.

**Frames.** Seen on the final scene: `n1_C_upper_s`, `n1_C_radio_room`, `d0_C_upper_s`, `n1_F_from_nw`,
`n1_F_from_ne`, `n1_F_from_lift`. Seen on the second scene (the drift, the lane and the vault did not change after
it): `n1_R_h_corridor`, `n1_B_east_lane`, `n1_I_from_sw`. Seen on the first (same wall code; the pews in them are
still the dark ones): `n1_F_east`, `n1_F_north_w`, `n1_F_altar`, `n1_F_west_aisle`, `n0_F_from_nw`, `n0_F_from_lift`,
`n0_F_east`, `n0_F_north_w`. Pairs: `after_189_n1_R_h_corridor` replaced; three pairs added (`147_n1_C_upper_s`,
`165_n1_F_from_lift`, `168_n1_F_east`).

**Not seen rendered in the follow-up.** `n1_C_upper_n` and the lobby's cameras with the new ceiling;
`n1_R_f_foot` and the other ramp foots (nothing changed there); the pine pews before the power (`n0_F_*` were
rendered before the wood changed); the drift's lamp from the lab's end looking west; anything on a real card.

**For whoever renders this map under WSL.** The worktree's git-ignored `override.cfg` raises the Compatibility
renderer's light caps to 256 a frame and 32 a mesh. The first cameras of a short `--only` run after `power` are
taken while the zones are still switching on (214, then 246, then 278 lights lit): put two throwaway cameras first.

## Navmesh fix: the Crucible's corner (its own commit; a gameplay fix, not part of the art pass)

**DECISIONS sentence (for the lead to copy).** T-393, navmesh: Kaltenbrunn's bake had no block under the Crucible,
so the navmesh ran under the machine and a squad bot coming from the alcove behind it was routed through the
machine's south end, where it wedged against the installers' crates (found by T-391's shop probe, 2 runs of 3).
`gen_map01.gd` now bakes `NavBlock_Crucible` (the machine's footprint, x 45.4 to 47.0, z 123.0 to 125.0, 1.6 m high)
and `NavBlock_CrucibleRidge` on its lid, both bake-only and not drawn; this is the one deliberate navmesh change
of T-393 and the pinned figures were re-set for it.

**Why two blocks.** The block as proposed (1.6 m high) left a walkable island on its own lid, 0.75 x 1 m at
y -16.0: the vault is 12 m high, so nothing stops the bake there (the other maps' Crucible blocks were not
checked for the same island). A block
to the roof bakes an island inside itself instead (the reason for the generators' 1.6 m rule). So the block stays
1.6 m and a ridge 0.5 m wide and 1.6 m high lies along its lid: what is left either side of it, and its own top,
are narrower than an agent. No island.

**1. What changed.**
- Navigation, per region (vertices, polygons, vertex sum): the nine regions other than `Nav_I_CORE_9` are identical
  (all pinned in `test_u29_kaltenbrunn`, `NAV_REGIONS`). `Nav_I_CORE_9`: [143, 137, 11365939] -> [143, 137,
  11363864] (the same counts by chance; the corners moved).
- Fingerprint: `[10, 1148, 1053, 48578621]` -> `[10, 1148, 1053, 48576546]`. Re-set in `test_u29_kaltenbrunn`
  and in `test_u28_models` (T-387's test, which pins the same figure).
- Colliders under Geometry: `[495, 495, 29090944]` -> `[497, 497, 29277214]`: the two blocks and nothing else
  (29090944 + 93500 + 92770). Both are in the `bake_only` group, so `map_root` sets their collision layer to 0 at
  load: no collider a player, a bot or a bullet meets has changed. The 227 gameplay nodes: unchanged (same hash).
- The hole (0.25 m cells): x 44.75 to 47.75, z 122.5 to 125.5, joined at its south-west to the hole the crates
  already made. No navmesh under the machine, on the lid, or through the 0.3 m between the machine and the crates.

**2. The Crucible's front and the bot.** (44.2, 124.0) is on the navmesh (0.55 m west of the hole).
`probe_shop_floors.tscn -- --map=map01 --only=Crucible`, three runs on the final scene, each "34 shops, 23 stacked,
6 walk tests: used 6":

| From 8 m off | Before (T-391's three runs) | After, runs 1 / 2 / 3 |
|---|---|---|
| south-east | failed twice (stuck after 9.6 s and 9.7 s between the machine and the crates), used once | used after 1.7 / 1.9 / 1.9 s |
| south | used | used after 1.4 / 1.4 / 1.4 s |
| south-west | used | used after 1.6 / 1.8 / 1.8 s |
| west | used | used after 1.6 / 1.8 / 1.8 s |
| north | used | used after 1.6 / 1.8 / 1.8 s |
| north-east | used | used after 2.1 / 2.3 / 2.3 s |

East and north-west get no walk, as before (no point 8 m off there is joined by a path). From the south-east the
bot's path now runs west of the crates, (43.75, 128.75), (43.5, 125.75), then the front.

**3. The walk behind the machine.** It keeps two cells of navmesh, x 47.75 to 48.25 (0.5 m of agent centres, which
is the whole walk less the agent's radius either side). Path queries on the saved scene before and after
(`NavigationServer3D.map_get_path`, the ten regions loaded as they are):

| From | To the Crucible's front, before -> after (m) | To the four vault doors |
|---|---|---|
| ground spawn (21, 110) | 29.6 -> 29.6 | unchanged |
| ground spawn (47, 108) | 16.2 -> 16.2 | unchanged |
| ground spawn (21, 122) | 23.3 -> 23.3 | unchanged |
| the north-west door (20, 101) | 35.7 -> 37.5 | unchanged |
| the north-east door (44.5, 101) | 22.6 -> 22.6 | within 0.1 |
| the east door (49, 115) | 9.9 -> 9.9 | unchanged |
| the south door (34, 131) | 12.0 -> 12.0 | within 0.1 |
| behind the machine (47.8, 124) | 3.6 -> 5.7 | south door 15.3 -> 17.5, the others within 0.1 |
| the alcove (47.6, 126.2) | 4.2 -> 7.9 | within 0.4 |
| north of the machine (47.6, 122) | 3.9 -> 4.3 | within 0.2 |
| the installers' corner (47, 129) | 6.6 -> 8.2 | within 0.3 |

The vault has three ground spawns and no window. Every path is found before and after. From the three spawns and
three of the four doors nothing changed. Three kinds of route are longer by more than a metre:
- From the alcove, from behind the machine and from the installers' corner to the front (+1.6 to +3.7 m), and from
  behind the machine to the south door (+2.2 m): these are the routes that went under the machine. They now go
  round it: alcove (47.6, 126.2), north along the walk at x 47.8, round the north end at (45.0, 122.5), front. That
  is the fix, and it is the walk T-383 bridged, still open end to end.
- From the north-west door to the front, +1.8 m: the search now takes the south-west side of the pit instead of
  the north-east one (both were there before and are there now; the Crucible's polygons were cut differently, so
  the corridor search ranks them the other way). The spawn beside that door takes the same south-west side before
  and after.
Nothing that walked behind the machine is cut, so the block was not made smaller.

**4. Tests on the final code, once each.** `test_u29_kaltenbrunn` 9/9 (125 asserts; new
`test_the_navmesh_goes_round_the_crucible`: both blocks bake-only and undrawn, 25 points of the footprint off the
navmesh, the front, the walk behind and the alcove on it); `test_u28_models` 5/5; `-gselect=map01` 41/41;
script check 1340 scripts, 0 failed; the nine map01 smokes PASS, `smoke_map01_systems` (the Foreman's fight) among
them (map01, opening, perks, reactive, sherman, survivors, systems, tower, world).

**Regenerations for this commit: three** (the block; the block to the roof, which baked an island inside; the
block with its ridge). The art dressing is the art commit's: the generator's only other change is the two lines.

**Not checked.** The Foreman's own walk behind the machine in a fight was not watched (the smoke runs his fight; it
does not say which side of the machine he passes). The dead were checked by path query, not by a round played.

## The three known items
- **Lamp over the wall gun on the Rail Yard's west wall (Mosin-Nagant):** already in the scene (T-387's
  regeneration built it); seen lit before the power in `n0_B_mosin_wall`. Test: every wall gun has its `BuyLight`
  within 2.5 m.
- **The Crucible's breast and the Foreman:** `data/gravelight/crucible_rooms.json` map01 `surround.bridge_y` 3.85,
  the tank, feed pipes and steam raised with it. Lowest part over the walk 3.63 m (19 parts checked), test
  `test_the_crucibles_breast_clears_the_foreman` (3.4 m). Walk and collision unchanged. Seen in `n1_I_crucible_walk`.
- **Probes and smokes:** `probe_shop_floors -- --map=map01`: 34 shops, 23 stacked, 7 walk tests, used 7 (nothing
  wrong). `probe_invisible_walls` on map01: 2 lines, neither from this pass (the colliders are unchanged and the pass
  only added drawing): the locomotive's collider, whose model is built at load, and a low block in the chapel
  where the pews stand, which are seen in the frames. The nine map01
  smokes pass. Nothing found that is the map's fault.

## Numbers
- Navigation fingerprint `[10, 1148, 1053, 48578621]`: unchanged, not re-set. Colliders `[495, 495, 29090944]`:
  unchanged. Gameplay nodes (227, hash with engine-numbered names normalised): unchanged.
  (These are the art pass's figures. The navmesh fix in its own commit re-set them on purpose: see "Navmesh fix:
  the Crucible's corner".)
- Lights in the scene: omni 204 -> 219 (+15, 7.4 %), spot 6 -> 6, shadowed omni 1 -> 1, shadowed spot 2 -> 2.
- Frame cost from the WSL frames (`--cost`): busiest camera by draw calls `n1_A_yard_from_se` 1542 -> 1530;
  highest over all cameras 1542 -> 1535 (`d1_A_yard_from_se`). Most lights in view `n1_I_ledger_out` 259 -> 273
  (+5.4 %). `n1_A_gatehouse_lane` 1090 -> 1064 draws, 242 -> 257 lights in view. `n1_I_from_sw` 397 -> 436 draws
  (+9.8 %), 213 -> 226 lights. Shadowed lights in view, highest: 5 -> 5. These come from the full after render; the
  second regeneration (one lamp moved, one added, the block) was re-rendered for nine cameras only.
- Tests, once each on the final code: script check 1329 scripts, 0 failed; `test_u29_kaltenbrunn` 8/8 (73 asserts);
  `-gselect=map01` 41/41; `mapdata` 11/11; `capture_cams` 3/3; `day_cycle` 9/9; `u23_nights` 14/14; licence gate
  current (117 folders); smokes `map01`: 9 of 9 PASS (map01, opening, perks, reactive, sherman, survivors, systems,
  tower, world).

## Six before/after pairs (`docs/captures/u29_kaltenbrunn/`, `before_<name>.jpg` and `after_<name>.jpg`)
1. `189_n1_R_h_corridor` the lab's drift
2. `192_n1_I_from_sw` the Core Vault from the south-west
3. `198_n1_I_installers` the installers' bench
4. `173_n1_G_from_se` the Generator Hall
5. `160_n1_M_top` the stair head (the snow slab gone)
6. `129_n1_A_gatehouse_lane` the gatehouse lane

All 202 frames: `morning/screenshots/u29/kaltenbrunn/before/` and `after/` in the main checkout (git-ignored), with
contact sheets in `_sheets/` and the cost lines in `_render.log`.

## Not done
- Of items 13, 14, 15 and 18 (done in the follow-up, see above): the upper floor is still bare of props, the
  chapel's floor material is untouched, the locomotive's black flank stays black.
- Nothing new before the power underground beyond four lanterns and the chapel's wall lantern: the red emergency
  look is kept.
- No props were added ("what a miner left behind"): the frames said light first.

## Not seen rendered
- The busiest camera and the other 192 were not rendered again after the second regeneration; only the nine
  cameras that look at its three changes were (`n0_M_top`, `n1_M_top`, `n1_M_landing1`, `n1_M_bottom`,
  `n0_M_bottom`, `n1_M_landing1_up`, `n1_A_gatehouse_lane`, `n1_A_yard_from_nw`, `d1_A_yard_from_nw`).
- Everything was seen in the WSL Compatibility renderer (no SDFGI, no volumetric fog). On the owner's card the
  same lamps will read brighter where bounce light adds to them; nothing was seen on a real card.
- The Foreman himself under the breast: the clearance is measured, his fight there was not run.

## Only the owner can do
- **The sun's bearing on this map.** `gravelight/world/day_cycle.gd` (shared) puts the noon sun toward -Z, which
  here is north, behind the gate: a player coming out of the Waschkaue by day looks at shaded walls all the way.
  A per-map `sun_turn` key would put it in the south; that is a look decision for the whole day cycle and a
  shared-file change.
- Look at the Core Vault and the Generator Hall on the real card: if they are now too bright with bounce light,
  turn down the settings below.

## The five settings to tweak first
1. `gravelight/tools_src/gen_map01.gd` `POWER_GAIN` (2.2): every lamp that comes on with the power.
2. `gravelight/tools_src/gen_map01.gd` `LAMP_GAIN` (1.7): every always-on lamp and lantern.
3. `data/gravelight/day_cycle.json` `maps.map01_kaltenbrunn.ambient_energy_day` (1.3): how dark shaded walls are by day.
4. `gravelight/tools_src/gen_map01.gd` `_dress_u29()`: the Core pillar lamps' energy (1.7) and the drift's (1.9).
5. `data/gravelight/crucible_rooms.json` map01 `surround.bridge_y` (3.85): the height of the breast over the walk.

After 1, 2 or 4 the map is built again:
`"$GODOT" --headless --audio-driver Dummy --path . --script res://gravelight/tools_src/gen_map01.gd`.

## Shared files touched
- `tools_src/capture.gd`: the `--cost` flag (prints one `[cost]` line per camera; no change without the flag).
- `data/gravelight/day_cycle.json`: one key and a sentence in the map01 row.
- `data/gravelight/capture_cams.json`: the new set `u29_kaltenbrunn` (202 cameras), nothing else changed.

## Wiki
**Kaltenbrunn after the power.** Once the generator runs, the mine below is lit to work in: caged lamps on every
face of the Core Vault's pillars, lamps down the lab's drift and the three ramps, a brighter Generator Hall, lift
bay and maintenance stairs. Before the power the depths stay red and dark; a few more hurricane lanterns mark the
ramp heads, the drift and the rolling stock in the Rail Yard. The lamp over the hoist house's iron door comes on
with the yard.

## Morning report lines
- Kaltenbrunn: looked at 201 views of the map first, then fixed the twelve worst. Mostly it was dark after the power: the Core Vault, the lab tunnel, the ramps, the Generator Hall and the stairs are lit now.
- The white slab over the maintenance stairs was the snow hillside poking into the stair house; it is hidden. The Crucible's girders now clear the Foreman. The lamp over the Mosin was already there.
- Follow-up: the purple pit props in the lab tunnel were violet light on unlit timber (no lamp on the side you walk in from); a lamp over the vault door fixes it. The chapel's pews are pine now instead of black slabs, its walls less smeared, the Administration's upper ceiling is boarded, the Rail Yard's east lane has a third lamp.
- Separate gameplay fix: squad bots no longer wedge at Kaltenbrunn's Crucible coming from the corner behind it (the navigation mesh ran under the machine; it goes round it now).
- Paths, shops and collision did not change in the art pass (the navigation fingerprint is the same). Still to do: props for the Administration's upper floor, and the sun standing in the north by day (your call).
