# T-383: the Crucible and the tonic places (UPDATE 28, items 9, 4 and 5)

The owner's list: "The invisible chest-high snag in front of the Crucible on every map goes" (9); "Random tonic places on
the other maps (today only the Inn deals them anew each match)" (4); "The Crucible walled into its room everywhere
(Kaltenbrunn, the remaining Groom Lake maps), as on the Inn" (5). Branch `u28-3-crucible`, cut from `u28-lead` at
d61a6753.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-383 (UPDATE 28, the Crucible and the tonic places):**

- **The snag.** The snag was the Crucible's own collider. T-188 fits it (`ArtCollider.fit`) round every mesh under the
  node, hidden ones included. That took in the offer holder `_float`, which is hidden at idle, and its old violet bar:
  0.7 x 0.12 m, 1.2 m up, 1.5 m out in front of the mouth. It became a hull of its own on every map, because every map
  builds the same machine. The fit now leaves out the offer holder and the use box (`crucible.gd`). Everything else of
  the machine still collides: the plinth, the drum and the buttresses.
- **The tonic places.** Every map but the Inn already dealt its machines anew each match: T-272 Kaltenbrunn, T-273
  Totenhafen and T-274 the four Fernflug acts did it after the owner wrote the list. So the work was to check every
  place on the real maps.
  - The new `smoke_u28_tonic_places` loads each map as a match does. It deals seed after seed until every place has held
    a machine. For each place it checks that the use point is on the navmesh with a path from the spawn, that a
    standing player fits there, and that the machine is the first thing in sight from it.
  - It found Groom Lake's `lab_hall` (T-274) behind the lab's south wall, facing into the sealed void under the motor
    pool, on about one seed in three. That place is gone, and the scene's machines stand on the new seed-0 deal.
  - It also found that `PerkLayout.scene_spot_rows` read the buildables' part places as tonic places (they carry a
    `spot_id` too). It now reads PerkSpot nodes only. Before, every seed `seed_where` pinned for a smoke on map00, map01
    and map04c dealt a different layout than the match did.
  - Co-op is unchanged: the host's seed travels in the snapshot ("pl") and a late joiner deals from it. The new test
    shows that a joiner who dealt from another seed ends with the host's layout.
- **The walled-in Crucible.** The work is data in `crucible_rooms.json`, plus a new "bridge" housing in
  `crucible_room.gd`, so nothing of gameplay moved: not the machine, its use box, its prompt, the navmesh, nor any
  window.
  - **Kaltenbrunn and der Kranich (map04b):** the dead's walk runs behind the machine. The housing bridges it: the
    machine's own core, then from 2.55 m up a breast on girders from the machine back into the wall. The walk stays open
    under it.
  - **Groom Lake (map04c) and Mondlicht (map04d):** the space behind the machine is an off-navmesh bay. The housing now
    fills it to the back wall and up to a drawn ceiling.
  - **Inn, Totenhafen and Werk Thalbach (map04a):** these were already built in (T-254) and are unchanged.
  - The bridge's collider is on the Crucible body's layer (1 << 8) only. Players, bots, shots and grenades meet it; the
    dead do not, so Kaltenbrunn's 3.2 m Foreman can never catch on it.

## Numbers, before and after

### The snag (`crucible_snag_probe`, every map, headless; `--old` refits the collider the pre-T-383 way)

The local frame is the machine's own: -Z is its front. The model's plinth and buttresses stand out to z -1.17 and its
mouth is at -0.81. The capsule is a player's (r 0.35, h 1.8, `Player.MASK_MOVE`), walked at the machine from 4 m out
in three lanes.

| | before | after |
|---|---|---|
| hulls in the Crucible's collider | 252 (`--old` refits after the live build, so it counts both) | 125 |
| collider's front (local z) | **-1.54** (the bar) | -1.17 (the plinth) |
| capsule stops at, lanes x -0.6 / 0 / +0.6 | -1.82 / **-1.89** / -1.82 | -1.36 / -1.36 / -1.36 (plinth + capsule radius) |
| shot hits at 1.0 / 1.2 / 1.4 m up | -1.50 / -1.54 / -1.38 (air) | -0.84 / -0.84 / -0.96 (the face) |
| grenade (r 0.06) at 1.2 m stops at | -1.60 | -0.90 |

The numbers are the same on map00, map01, map02, map04a, map04b, map04c, map04d and test_range (logs:
`.smoke_logs/t383/snag_<map>[--old].log`). One exception: on map04a the +0.6 lane stops at -1.85 both before and after.
That stop is `NavBlock_DeskG`, Werk Thalbach's desk at the machine's front right. The desk is drawn (seen in the
`map04a_front` frame), so it is not a hidden collider, and it is left alone.

### The tonic places (`smoke_u28_tonic_places`, all seven maps, one headless process)

| map | dealt machines | candidate places | fixed machines | every place legal |
|---|---|---|---|---|
| Inn (map00) | 13 | 18 | - | yes |
| Kaltenbrunn (map01) | 8 | 14 | 3 (Overclock, Ledger, Skyhook stay where they stand) | yes |
| Totenhafen (map02) | 7 | 12 | - | yes |
| Werk Thalbach (map04a) | 9 | 15 | - | yes |
| der Kranich (map04b) | 9 | 14 | - | yes |
| Groom Lake (map04c) | 10 | 16 before, **15** after | - | before: no, `lab_hall` (no path, sealed void); after: yes |
| Mondlicht (map04d) | 9 | 13 | - | yes |

`lab_hall` took a machine on seeds 384, 385, 386 and 390 of the first eight the smoke tried. In those matches one tonic
could not be bought, and a bot sent for it could never get there.

### The walled-in Crucible

| map | room | wall | housing | what moved |
|---|---|---|---|---|
| Kaltenbrunn | the Core Vault (I_CORE), the machine facing west | the vault's east wall, 2.75 m behind the machine, across the walk the dead use | **bridge**, riveted plate: a 2.4 m half-wide breast from 2.55 m up to the lintel (5.1 m), on girders, with a stack on up | The diagonal brace and the two chains off the lintel went (they hung where the breast is). The two tank pipes now rise into the breast's soffit, and two new feed pipes come out of its face to the machine. Steam moved to the feed pipes. |
| der Kranich (map04b) | the centre body, the machine turned to face the body (T-175) | the port hull, 3.0 m behind, across the walkway | **bridge**, riveted plate, 1.2 m half wide (the hull's door starts at x 1.25), up to a drawn deckhead at 3.6 m | It was a "cradle" (cargo, nothing built round it). The two back canvas straps went (the breast covers their deck rings). The front straps stay. The feed lines now come out of the breast's face. |
| Groom Lake (map04c) | the test silo's control room, the machine facing the room | the west wall, 3.9 m behind; the bay between was an invisible NavBlock | **housed**, board-marked concrete: 1.55 m half wide at the machine and 2.7 m behind the plinth (the bay's own width), to the wall and to a drawn ceiling at 4.0 m | The two pressure tanks, the bench, the rack, the crate, the ledger stack and the back-wall pipe went (they stood in the bay, now solid). The two notices moved onto the breast's shoulders. The work light moved to the left shoulder. |
| Mondlicht (map04d) | the concourse (B_CONCOURSE), Unit 001 in its lit alcove | the alcove's back wall, 3.6 m behind | **housed**, chrome: 1.42 m half wide at the machine and 1.8 m behind (the alcove's width), to the wall and to a drawn ceiling at 5.0 m | The two chrome tanks went (in the alcove, now solid). The chrome portal came 0.35 m forward (z 1.05 to 0.7) and widened 0.2 m (3.3 to 3.5 m), round the breast's face. The UNIT 001 notice moved 0.155 m forward onto the shoulder. The work light moved to the left shoulder. |

How each housing was chosen:
- **Kaltenbrunn and der Kranich:** a housing to the wall would have to stand on the walk, which means re-baking the
  navmesh and cutting the dead's route, so the walk is bridged instead.
- **Groom Lake and Mondlicht:** the bay is off the navmesh already, so filling it changes no route. It also turns an
  invisible bay block into something you can see.

Nothing of gameplay moved. The Crucible nodes did not move (the same scenes; no map was regenerated), and neither did
the use box (0, 1.0, -0.95), its size, the prompt, the bots' stand point, the navmesh or the zombie windows. The only
window near any of the four is Mondlicht's `W_B_L`, 7.2 m away, which looks onto the concourse in front, not into the
alcove. No wall moved where a wall-buy could hang. On Groom Lake and Mondlicht the new shoulders are faces a wall-buy
could hang on later; none does now.

Der Kranich's breast is in the room kit's machine-grey plate, not the hull's own material (`match_wall: false`). The
first frames in the hull's material read near black under the hull's blue light. Its work light moved out to the
breast's open side, so the side faces are lit.

## Checks

- **Unit tests (all pass):**
  - `test_u28_crucible` (4: the snag, the walk under the bridges stays clear below 2.3 m, the bays are filled to the
    wall and the ceiling);
  - `test_u28_tonic_places` (5);
  - `test_crucible_rooms` (5: every standing part off the real navmesh and out of the approach);
  - `test_t254_box_crucible` (6), `test_map04_perk_spots` (5), `test_perk_layout` (11), `test_map02_detail` (12);
  - `check_scripts`: 1308 scripts, 0 failed.
- **Smokes:**
  - `smoke_u28_tonic_places`: all seven maps PASS after the fix (56 checks before it, 1 failure: `lab_hall`).
  - The snag probe: PASS on all eight scenes, and FAIL on all of them with `--old`.
  - The touched maps' own smokes all PASS:
    - Kaltenbrunn (`smoke_map01`, `_opening`, `_perks`, `_reactive`, `_sherman`, `_survivors`, `_systems`, `_tower`,
      `_world`);
    - `smoke_map04b_world`, `smoke_map04c`, `smoke_map04c_world`, `smoke_map04d`, `smoke_map04d_world`;
    - `smoke_map04b` failed once under load (the Bordwart's cable phase did not start within its 2 s) and passed
      when rerun on its own.
  - `smoke_bots_shop`: PASS.
  - `smoke_bots_shop_m0`: FAIL twice, "no squad bot did 'bench'". This is the known intermittent (1 pass in 3 since
    November) that T-382 owns. Bots used the tonics and the Crucible in both runs.
  - The two smokes that pin a deal with `seed_where`:
    - `smoke_jakub`: PASS.
    - `smoke_marks`: FAIL, "an empty spot: collect, go" (the pause map's radial on the floor beside the player offers
      collect). It fails the same way with the old `scene_spot_rows`, so it is not this section's. On its first run it
      also had a "1,900 short" status line, a bot 100 Scrip richer than set. That did not happen on the rerun.

## What is not done

- **Kaltenbrunn's Foreman** can walk under the bridge, and his 3.2 m frame passes through its lowest girder (2.33 m)
  without catching. That is clipping, not a block. Whether his fight ever takes him behind the Crucible was not seen.
- **Groom Lake's lab has two tonic places now** (lab_east, lab_records). A third one needs a free stretch of the hall's
  wall and a re-bake of map04c, which is a generator run I left alone while other sections touch the maps.
- **The breasts' top faces.** Der Kranich's breast stops flat under the hull's curve (drawn deckhead at 3.6 m), and the
  flue goes on through the hull. The top face is above eye height and was not framed.
- `--old` in the snag probe refits after the live build, so its hull count (252) is the old and new hulls together.
  The front-z and the stops are the old fit's.

## What I could not check

- The frames are WSL software renders (llvmpipe, OpenGL3), not the owner's GPU, and the light differs.
- The bots were checked only through the smokes (`smoke_bots_shop*`). Bots find the machines through the
  "perk_machines" group wherever the deal put them, and use `BotBrain._front_of` as the use point. The tonic smoke
  checks that exact point on every place. Nothing in `gravelight/bots/` needs a change for this.
- Co-op was checked headless only: the late joiner is two PerkLayouts in one process fed the host's seed, not two
  machines on a network.

## What only the owner can do

- Look at the four rooms in play on a GPU (frames in `morning/screenshots/u28/crucible/`), above all der Kranich's
  plate breast under the hull's curve and Mondlicht's chrome alcove.

## Wiki

**The Crucible, built in.** On every map the Crucible is part of its room now, the way it always was at the Inn:
- In Kaltenbrunn's Core Vault and aboard der Kranich, the dead walk behind it, so the housing bridges their walk: a
  riveted breast on iron girders over head height, from the machine back into the wall.
- At Groom Lake and in Mondlicht's concourse it fills its bay to the wall and the ceiling, in board-marked concrete and
  in chrome.

You can walk right up to the plinth now. The invisible bar that used to stop you (and your bullets) half a metre short
is gone.

**Tonic places.** On every map the tonic machines are dealt to new places each match, from more places than there are
machines. In co-op everyone gets the host's deal, and players who join late get it too.

## Morning report lines

- The invisible chest-high snag in front of the Crucible is gone on every map. It was the hidden offer bar's collider,
  half a metre out in front of the machine. You and your shots now reach the machine itself.
- Every map but the Inn already dealt its tonic machines anew each match. A new check walked every place on every map:
  one place on Groom Lake was sealed behind a wall (about one match in three lost a tonic) and is gone. A seed bug in
  the smokes is fixed too.
- The Crucible is built into its room on Kaltenbrunn and der Kranich (a breast bridging the dead's walk) and on Groom
  Lake and Mondlicht (its bay filled to the wall and the ceiling). Nothing of gameplay moved.

**The five settings to tweak first:**

| setting | file | key |
|---|---|---|
| how low a bridge comes down over the walk | `gravelight/world/crucible_room.gd` | `BRIDGE_Y` (2.55 m; per map `surround.bridge_y`) |
| how wide a bridge is | `data/gravelight/crucible_rooms.json` | `maps.<map>.surround.bridge_w` (map01 2.4, map04b 1.2) |
| how wide a filled bay is behind the plinth | `data/gravelight/crucible_rooms.json` | `maps.<map>.surround.w_back` (map04c 2.7, map04d 1.8) |
| the height a drawn ceiling meets | `data/gravelight/crucible_rooms.json` | `maps.<map>.room.drawn_ceil` (map04b 3.6, map04c 4.0, map04d 5.0) |
| how far out of the walk a housing may stand at all | `data/gravelight/crucible_rooms.json` | `maps.<map>.surround.max_depth` (0 = bridge or plate only, 3.5 = fill the bay) |
