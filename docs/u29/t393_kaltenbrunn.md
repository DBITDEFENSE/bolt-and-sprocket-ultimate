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
| 13 | Administration upper floor: bare, a flat blotchy ceiling | `n1_C_upper_s`, `n1_C_upper_n`, `n1_C_radio_room` | not done |
| 14 | Chapel long walls: the wood texture smeared along the wall, the floor reads red | `n1_F_east`, `n1_F_north_w`, `n0_F_from_nw` | not done |
| 15 | Chapel pews: black slabs | `n1_F_from_lift` | not done |
| 16 | Lab before the power: dark east of the first rooms, blotchy plaster | `n0_H_hall_e`, `n0_H_coldstore`, `n0_H_specimen` | left: the emergency look is the design (D-063) |
| 17 | Generator Hall before the power: red and dark | `n0_G_from_se`, `n0_G_from_ne` | left: same design |
| 18 | Rail Yard east lane after the power: the boxcar's side black | `n1_B_east_lane` (41) | not done |
| 19 | "Is the brick too red?" | `d1_B_mosin_wall`, `d1_A_gate`, `d1_A_east_lane` | decided: no (see above) |
| 20 | Camera notes, not map faults: NPC name labels show with `hud_off`; the opening miner stands in front of `*_A_kaue_inside`; the Tesla mast hides "SCHACHT II" in `*_A_headframe_s`; a post stands before `*_A_yard_from_se` | | my camera placements |

Twelve of the first twelve are fixed or partly fixed (ten fixed, two partly).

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
- Items 13, 14, 15 and 18 of the list (the Administration's upper floor, the chapel's wall texture and pews, the
  boxcar's side after the power).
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
- Paths, shops and collision did not change (the navigation fingerprint is the same). Still to do: the Administration's bare upper floor, the chapel's smeared wall texture, and the sun standing in the north by day (your call).
