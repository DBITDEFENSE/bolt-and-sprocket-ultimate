# T-394: the flak line (UPDATE 29, section 4)

Branch `u29-4-flak`, base `253583d5` (u29-lead). The owner's words: "add anti aircraft guns to buy that will shoot
down blimp in first map. bots can buy these". The blimp is the airship boss TOTENVOGEL on Map 0. Every Godot run was
headless on the owner's PC; the frames came from WSL + Xvfb under the shared render lock.

**Milestone 1** (the commit titled "T-394: Milestone 1") is everything except the bots' buying: the table, the three
emplacements spawned on Map 0, buying by a player, the gun's firing, the look, the co-op state, the Tower's lines,
the minimap marks, the dev launcher button, the unit test and `smoke_flak_line`. **The bots' buying is not built
yet**: it waits for T-391's bot fixes to be merged into `u29-lead` (the lead's order of work). Nothing under
`gravelight/bots/` and nothing in `data/gravelight/ai/economy.json` is touched in Milestone 1.

## DECISIONS paragraph (for the lead)

**T-394 (UPDATE 29, the flak line), 2026-12-08:**

(1) **What it is.** Three flak emplacements on Map 0, 4,000 Scrip each, no power needed, buyable from the start of
the match, never sold twice, never refunded. A bought emplacement has two crew, stays for the match and fires by
itself on the airship every time it comes. Its shells hurt the ship through `JetTargets.hit` with kind `flak`, on the
host only: the same path as the airfield's free flak gun, so the armour by phase, the searchlights' bonus and the
co-op rules are the ship's own. Everything tunable is in `data/gravelight/flak_line.json`.

(2) **Where they stand, and why** (chosen with `probe_flak_spots`, a headless probe that scans the airfield and the
grounds on a 3 m grid: flat ground, a clear footprint, a stand on the navmesh, sky rays to 85 points of the ship's
arrival, loop and fall, the distance to every authored bot route, zombie spawn, squad entry point, the runway, the
taxiway and the set pieces, and how many navmesh paths between the zombies' spawns and the map's anchors cross the
spot):
- **Airfield, (-211, 14)**: the north edge of the field, 150 m west of the hangars. 44 m from the runway's edge,
  136 m from the taxiway, 165 m from the free flak gun at (-46, 46), 203 m from the nearest bot route. 2.3 % of the
  sampled paths cross it (78 of about 3,300). No sky ray is blocked; the ship is 143 to 1,149 m away along its path.
  Rejected: beside hangar 2 and between the hangars (the hangars hide the eastern sky), the north-east corner and the
  north edge nearer the hangars (four to ten times the traffic).
- **The Inn, (3, -22)**: the north lawn of the grounds, 22 m from the taproom's north wall, under the ship's way in.
  15 m off the grounds' bot route, 12.7 m from the nearest zombie spawn, 4.6 m clear of the fence. The quietest spot
  of the grounds, the south-west corner, was rejected: the bank's zip line lands there.
- **East, (54, 55)**: the south corner of the east field by the mouth of the forest track to the rocket site. 12 m
  off the Sherman's road and the wreck loop route, outside the squads' entry edge. It lies inside the Sherman's east
  driving box; the box is 22 m wide and 14 m of it stay free beside the emplacement.
Map 0 was not regenerated and its navmesh was not rebaked. The emplacement is a round solid (the ring 3.05 m, the
gun 1.1 m) on the world layer, a child of the shop node itself (T-391's sight rule counts a ray stopped by it as
arriving). **Bodies did catch on it**: the baked navmesh runs straight through the ring, and a probe
(`probe_flak_walk`) showed a zombie whose path crossed within a metre of the middle hanging for 9 s and more until
the game's stuck handler recycled it. The collider's shape cannot cure that, and an avoidance obstacle does not
either (the dead avoid neighbours within 3 m and only lose the inward part of their step). The cure is the lightest
one that works: **at map load each emplacement's footprint (an octagon of 3.45 m, the ring plus a body's radius) is
cut out of a copy of the region's navmesh** (`FlakLine.cut_navmesh`: 16 polygons, 14 ms once, at load; new corners
only on the hole's outline and where it crosses an edge, the same point for both neighbours, so every shared edge
stays whole; pinned by a unit test). The scene file and the baked resource are untouched (`test_map00_art`'s
fingerprint reads the scene, not the running map). After it a zombie sent straight at the middle goes round in
17.5 s against 14.3 s over open ground. A regeneration of Map 0 with the emplacements as obstacles would make the
cut unnecessary; that is the lead's call and nothing here needs it.

(3) **Buying.** `FlakEmplacement` is an `Interactable` in the game's own pattern: a hold of 1 s at the price board in
the ring's opening, `try_purchase` (so `Economy.spend` on the host, the buy and deny sounds, the insider rate), the
prompt "Hold [F] to crew the flak emplacement [4000]" with "Its crew fires on the airship by itself, every time it
comes" under it. A client's hold reaches the host through `Player.use_interactable` like every purchase. A bought
emplacement is a `GameState` flag (`flak_line_<id>`): flags travel in the state snapshot, so clients and late joiners
see which are bought with no new net message; the moment of buying is also mirrored (`net_bought`) so the Tower's
line plays at once. No edit to `net_match.gd`.

(4) **Firing.** In a visit each bought gun takes a live part of the current phase's kind (turrets, engines, gas
cells, the gondola: `phases.end_kind`) inside 1,000 m and between 4 and 84 degrees over the horizon; a part in a
searchlight's beam first, else the nearest. The barrels turn at 28 degrees a second and fire only inside 2.5 degrees
of the led aim: salvos of four shells 0.12 s apart, then 2.6 s. A shell flies at 620 m/s to the led point with a
seeded scatter of up to 6 m and bursts at its fuse; a burst within 7 m of its own part's hit volume does 10.5
(before armour). A shell only ever hurts the part it was fired at, so no other kind is touched. Every peer runs the
same aim and draws its own tracers, bursts and flash from pools (nothing is allocated per shot); only the host's
shells hurt (a client's would be forwarded twice by `JetTargets.hit`). The sound is the ship's own `totenvogel_flak`.
With no ship the barrels rest at 68 degrees. The Nachtmahr demons are left alone: they are the jet's targets with
their own remote hit path and aim rule, so it was not free (`targets.demons` is false in the table).

(5) **Tuning.** One gun's nominal rate is 14.2 a second. The targets were met at one human's scaling with no pilot
and nobody on the free gun: three guns bring it down in the air at 407 s, every pair reaches the fall and lands it
with 6 to 11 % of the gondola left, no single gun stops it. At two and three humans' scaling three guns alone do
not bring it down (the ship's health is 2.5 and 3.3 times one human's): it lands at 723 s and 749 s. That is left as
it is: with more humans there are more hands for the jet, the free gun and the lights.

(6) **The scaling line.** `[totenvogel] begins on round 14 (visit 2, 3 players' scaling, horde 55)` for one human
and two bots: the 3 is `RoundManager.players`, printed by `HomageEncounter.begin`. It scales the horde, and the
ground wave takes the same count (`R.ground_wave(RoundManager.players)`, "all players counted" in the table). The
ship's health does not use it: `TotenvogelEncounter._begin` takes `human_counts().y`, which leaves bots and
companions out. **No bug: nothing changed.** Health before = after for one human and two bots: turret 720, engine
1,200, gas cell 1,080, gondola 3,120. A test pins the two lines of code and the four numbers.

(7) **Telling the player.** The Tower says once a match that an emplacement is crewed; 16 s into a visit (after its
arrival line and the squad's) it counts the guns: none, one ("It will not bring her down alone"), two ("It will be
close"), three. With none bought the players also get a banner hint, once a match. The lines are text in the table,
spoken through `TotenvogelEncounter.say` (an override that falls back to the flak line's lines; no voice bake). Each
emplacement is a mark on the minimap (kind `buy`, the label with the price; "crewed" once bought), added at runtime
the way the extra people's marks are.

(8) **Shared files touched, all small:**
- `gravelight/maps/map_root.gd`: one line, `FlakLine.attach(self)` after the airship's.
- `gravelight/enemies/totenvogel/totenvogel_encounter.gd` (mine by the contract): 3 lines in `_build_visit` and the
  `say` override (9 lines).
- `gravelight/tools_src/play_u27.gd`: the mode `airship_flak` (a row, a branch in `_apply`, one new function). No
  jet line changed.
- `ui/dev_launcher.gd`: the mode in `U27_MODES` and the button row "Airship — the flak line bought".
- `gravelight/tools_src/smoke_totenvogel.gd`: the argument `--flak-line=N` (it crews N emplacements before the
  siren and prints the fight's time instead of judging it). Without the argument the smoke is unchanged.

## The numbers

**The times** (`smoke_flak_line`: the airship and the emplacements at the table's spots stepped at 60 Hz, seeded;
one human's scaling, no pilot, nobody on the free gun or the lights. That is the game itself then: an unmanned
station does nothing. On Map 0 the same three guns had done 2,132 damage after 60 s against 2,111 in the
simulation.) Times are from the visit's start; the siren is 0.5 s in.

| Bought before the siren | Humans | Outcome | Time | Phases 2 / 3 / 4 at | Parts given out by a fail-safe |
|---|---|---|---|---|---|
| none | 1 | lands | 819 s | 159 / 399 / 699 | 13 |
| all three | 1 | **down in the air** | **407 s** | 87 / 203 / 333 | 0 |
| inn + east | 1 | lands, the gondola at 11 % | 616 s | 128 / 302 / 496 | 0 |
| airfield + east | 1 | lands, the gondola at 7 % | 622 s | 134 / 309 / 502 | 0 |
| airfield + inn | 1 | lands, the gondola at 6 % | 621 s | 134 / 306 / 501 | 0 |
| airfield only | 1 | lands, the gondola at 50 % | 743 s | 153 / 373 / 623 | 8 |
| inn only | 1 | lands, the gondola at 55 % | 774 s | 159 / 379 / 654 | 11 |
| east only | 1 | lands, the gondola at 56 % | 749 s | 159 / 379 / 629 | 10 |
| all three | 2 | lands, the gondola at 44 % | 723 s | 153 / 353 / 603 | 7 |
| all three | 3 | lands, the gondola at 58 % | 749 s | 159 / 379 / 629 | 10 |

- Three guns: 1,632 shells, 1,579 burst on their part (97 %), 16,580 damage.
- Two guns: the brief asked for "reaches the fall, outcome close". No pair brings it down in the air; each leaves
  the gondola at 6 to 11 %. One more salvo or one pass of the jet's cannon finishes it.
- **Three guns and the scripted Easy pilot** (`smoke_totenvogel -- --flak-line=3`, one pilot and two bots as the
  airship's own acceptance run): **222 s (3.7 min), down in the air**: phases 2 / 3 / 4 at 36 / 116 / 177 s, 4 passes, 1 landing, 0 crashes; the emplacements did 9,870 of the damage, the missiles 10,740, the cannon 225. The pilot alone took 434 s in UPDATE 27's note.

**The dead and the ring** (`smoke_flak_line`, Map 0): a zombie raised 9 m on one side of each emplacement with the
player 9 m on the other, with the navmesh cut: airfield 15 s for 18 m (longest stall 1.5 s), inn 17 s (3.3 s),
east 22 s (2.7 s); the stall counts the rise from the ground. Before the cut the same run stalled 13.8 s at the
airfield and 11.6 s at the inn and failed the smoke. `probe_flak_walk` at the inn, a zombie sent across the ring at
0, 0.5 and 1.5 m off its middle: before the cut 33.2 s with a 9.3 s stall, recycled as stuck, 18.4 s; after it
17.5 s, 16.7 s and 16.3 s (open ground 14.3 s), none recycled.

**Buying on Map 0** (`smoke_flak_line`, through the real held Use and `Player._probe_interactable`): found from its
stand; 4,000 charged once (4,500 to 500); the flag set; the Tower's line once; 500 Scrip refused with nothing taken;
two crew, the gun and the lamp shown, the tarpaulin gone.

## Not done

- **The bots' buying** (the squad bots' rule, the bot-mode agent, the command wheel and marks, the bots' part of the
  unit test, `smoke_flak_line_bots`): waits for T-391's merge, by the lead's order. The table already holds the
  rule's defaults (`bots`: `due_rounds` 2, `per_bot` 1, `reserve` 500); no code reads them yet.
- **Nachtmahr demons** are not fired on (not free, see DECISIONS 4).
- **The minimap's baked POI list** (`data/maps/map00_crossroads/mapdata.json`) has no rows for the emplacements. A
  baked row needs a rule in `core/map/map_scan.gd`, a new POI type with its icon and a minimap bake (a rendered
  run). The runtime marks show them on the map without any of that.
- **The first-time hint is once a match**, not once per profile: the game's per-profile hints
  (`data/gravelight/hints.json`) file an Archive card each and are pinned by `test_first_hints`; this one is a plain
  banner from the flak line's own table.
- **No wiki data file exists in this tree** for wall-buys or anything else, so there was nothing to add a row to;
  the text for the launcher's wiki is the section below.
- **Three guns at two and three humans do not bring it down alone** (723 s and 749 s, it lands). Not a target in the
  brief; said here so nobody is surprised.
- The crew are two standing figures posed once (a layer at the wheels, a loader with a clip). They do not animate.
- A client's own view was checked through the flags and `net_bought` in the unit test; no two-process online run
  buys an emplacement (`smoke_totenvogel_online` runs the visit with the flak line on the map, nothing bought).

## What only the owner can do

- **Look at it in a window.** The launcher button "Airship — the flak line bought" (the Update 27 column) puts you by
  the Inn's emplacement with all three crewed and the airship called. Things only eyes can judge: whether the
  tracers and bursts read against the night sky at game speed, whether the gun's sound three times over is too
  much, whether 4,000 feels right.
- **Decide the co-op tuning**: whether three guns should also be enough at two and three humans (they are not), or
  whether the price should scale.
- **Hear it.** No headless run plays sound; the fire sound is the ship's own flak sample at -3 dB per shell.

## Wiki

**Flak emplacements (Map 0, the Crossroads).** Three flak emplacements can be crewed for 4,000 Scrip each: on the
airfield's north edge, on the Inn's north lawn, and in the east field by the forest track. Hold Use at the price
board in the gap of the sandbag ring. No power is needed and they can be bought from the first round. A crewed
emplacement stays for the whole match and fires by itself on the airship Totenvogel every time it comes: first its
flak turrets, then its engines, then the gas cells, then the gondola. Parts held in a searchlight's beam are taken
first and take more damage. One gun hurts the airship but will not bring it down. Two make it close. With all three
crewed before the siren the airship comes down in the air in about seven minutes without anyone flying (one
player's game); with more players it has more health and the guns need help. The emplacements do not fire on
demons or on the dead. They are marked on the map. An emplacement cannot be sold back.

## Morning report lines

- Map 0 has three flak emplacements to buy (4,000 Scrip each: the airfield's north edge, the Inn's north lawn, the
  east field). A bought one has its own crew and fires on the airship by itself, every visit, for the rest of the match.
- With all three bought before the siren the airship comes down in the air in 407 s with nobody flying; two guns
  leave the gondola at about 10 %; one gun does not stop it.
- The squad bots do not buy them yet: that part waits for the bot fixes of this update's first section.

## The five settings to tweak first

All in `data/gravelight/flak_line.json`:
1. `price` (4000): the Scrip for one emplacement.
2. `gun.damage` (10.5): a shell's damage. It moves every time in the table at once; 3 guns x 14.2 a second now.
3. `gun.salvo_gap_s` (2.6): the pause between salvos; the other way to change the rate, and how busy it looks.
4. `gun.range_m` (1000) with `gun.min_elev_deg` (4): how much of the ship's loop each gun reaches.
5. `emplacements[].pos` and `front_deg`: where each one stands and which way its opening faces (run
   `probe_flak_spots -- --table` after moving one).

## Cost per frame

Headless, `Time.get_ticks_usec`, on Map 0 (`smoke_flak_line`): one emplacement's tick is 2.5 us with no ship
and 53 us while it tracks and fires with tracers, bursts and the flash on; three guns 0.16 ms a frame.
An unbought emplacement does not tick at all (its physics process is off until it is bought). Nothing is
allocated per shot: shells are slots in packed arrays, one tracer mesh per slot, eight burst quads per gun. The gun
looks for a ship through the `totenvogel` group once a second and picks its target twice a second (16 parts). The
navmesh cut costs 14 ms once at map load and nothing after. The sandbag ring is one MultiMesh; the small parts are not drawn past 170 m, the ring, the gun and the tarpaulin to
900 m. The bought work lamp is one shadowless spot light that fades out between 90 and 120 m.

## The frames

A first render under WSL + Xvfb (the shared lock, 8 minutes) showed the model as built: unbought, a tarpaulin dome
inside the sandbag ring with the ammunition crates at the opening; bought, the twin barrels up at their rest angle on
the pedestal, a crewman at the gun, the work lamp on its post, the tarpaulin gone; at night the lamp's pool on the
snow. Three of its seven frames were poor through the camera, not the model (two against the sun, a fence rail
across the firing frame, and the air frames drawn with the ground's culling because the tool's camera was not a
flight camera). The tool's camera spots are fixed and the frames are taken again in the second half of this
section; their paths and what they show are filled in then.

## What ran

Milestone 1 (each on the code of that commit, headless on the PC unless said):
- `test_u29_flak_line`: 12 of 12 passed (the table, the spots, buying, the pick, the fuse, firing by phase and kind,
  the turn rate, a client's view, one gun against three, the scaling numbers, the navmesh cut).
- The script check: 1,336 scripts, 0 failed.
- `smoke_flak_line`: the times above (the full run, before the navmesh cut: the times passed, the zombie check
  failed 2); its Map 0 part again with the cut: RESULT PASS (0 failed).
- `probe_flak_walk`: the walk times above, before and after the cut.
- `smoke_totenvogel -- --flak-line=3`: RESULT PASS (0 failed), the fight 222 s.
