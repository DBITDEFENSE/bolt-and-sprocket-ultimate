# T-394: the flak line (UPDATE 29, section 4)

Branch `u29-4-flak`, base `253583d5` (u29-lead), with `u29-lead` at `c4fc5ef5` merged in (T-391's bot fixes). The
owner's words: "add anti aircraft guns to buy that will shoot down blimp in first map. bots can buy these". The blimp
is the airship boss TOTENVOGEL on Map 0. Every Godot run was headless on the owner's PC; the frames came from WSL +
Xvfb under the shared render lock.

**Milestone 1** is commit `d9af2732` ("T-394: Milestone 1"): everything except the bots' buying. The bots' buying
was built after the lead's word that T-391 was merged, on top of the merge `2364b53c`.

## DECISIONS paragraph (for the lead)

**T-394 (UPDATE 29, the flak line), 2026-12-09:**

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
  136 m from the taxiway, 165 m from the free flak gun at (-46, 46), 203 m from the nearest bot route. No sky ray is
  blocked; the ship is 142 to 1,148 m away along its path. Rejected: beside hangar 2 and between the hangars (the
  hangars hide the eastern sky), the north-east corner and the north edge nearer the hangars (four to ten times the
  traffic).
- **The Inn, (3, -22)**: the north lawn of the grounds, 22 m from the taproom's north wall, under the ship's way in.
  39 m on foot from the players' spawn, 15 m off the grounds' bot route, 12.7 m from the nearest zombie spawn, 4.7 m
  clear of the fence. The quietest spot of the grounds, the south-west corner, was rejected: the bank's zip line
  lands there.
- **East, (54, -22)**: the north corner of the east field, 51 m east of the Inn's. 54 m on foot from the players'
  spawn, 18 m off the nearest bot route, 14 m from the nearest zombie spawn and squad entry point, 2.7 m clear of the
  fence; the quietest spot the scan found on the east side (12 of 2,960 sampled ways of the dead cross it). No sky ray
  blocked, the ship 209 to 929 m away. **It was moved here in the second half.** In Milestone 1 it stood in the
  field's south corner at (54, 55). The only way there from the Inn crosses a 0.48 m dip at the yard's east gate
  (x 24 to 26, z -1) and a 0.24 m slab beside the C-47 wreck (x 34.5, z 13) that Map 0's baked navmesh treats as
  level ground; the squad bots hung on both, and `smoke_flak_line_bots` gave "stuck on the way" twice in two tries.
  That is Map 0's own geometry, not the emplacement, and not mine to rebuild; the north corner has a clean walk (a
  bot crews it 14 s after setting out from the taproom). **For the lead:** those two steps will catch any bot errand
  that crosses them, not only this one.

(3) **The navmesh round an emplacement.** Map 0 was not regenerated and its navmesh was not rebaked. The emplacement
is a round solid (the ring 3.05 m, the gun 1.1 m) on the world layer, a child of the shop node itself (T-391's sight
rule counts a ray stopped by it as arriving). **Bodies did catch on it**: the baked navmesh runs straight through
the ring, and a probe (`probe_flak_walk`) showed a zombie whose path crossed within a metre of the middle hanging
for 9 s and more until the game's stuck handler recycled it. The collider's shape cannot cure that, and an avoidance
obstacle does not either (the dead avoid neighbours within 3 m and only lose the inward part of their step). The
cure is the lightest one that works: **at map load each emplacement's footprint (an octagon of 3.45 m, the ring plus
a body's radius) is cut out of a copy of the region's navmesh** (`FlakLine.cut_navmesh`: 10 polygons, 7 to 18 ms
once, at load; new corners only on the hole's outline and where it crosses an edge, the same point for both
neighbours, so every shared edge stays whole; pinned by a unit test). The scene file and the baked resource are
untouched (`test_map00_art`'s fingerprint reads the scene, not the running map). A regeneration of Map 0 with the
emplacements as obstacles would make the cut unnecessary; that is the lead's call and nothing here needs it.

(4) **Buying.** `FlakEmplacement` is an `Interactable` in the game's own pattern: a hold of 1 s at the price board in
the ring's opening, `try_purchase` (so `Economy.spend` on the host, the buy and deny sounds, the insider rate), the
prompt "Hold [F] to crew the flak emplacement [4000]" with "Its crew fires on the airship by itself, every time it
comes" under it. A client's hold reaches the host through `Player.use_interactable` like every purchase. A bought
emplacement is a `GameState` flag (`flak_line_<id>`): flags travel in the state snapshot, so clients and late joiners
see which are bought with no new net message; the moment of buying is also mirrored (`net_bought`) so the Tower's
line plays at once. No edit to `net_match.gd`.

(5) **Firing.** In a visit each bought gun takes a live part of the current phase's kind (turrets, engines, gas
cells, the gondola: `phases.end_kind`) inside 1,000 m and between 4 and 84 degrees over the horizon; a part in a
searchlight's beam first, else the nearest. The barrels turn at 28 degrees a second and fire only inside 2.5 degrees
of the led aim: salvos of four shells 0.12 s apart, then 2.6 s. A shell flies at 620 m/s to the led point with a
seeded scatter of up to 6 m and bursts at its fuse; a burst within 7 m of its own part's hit volume does 10.5
(before armour). A shell only ever hurts the part it was fired at, so no other kind is touched. Every peer runs the
same aim and draws its own tracers, bursts and flash from pools (nothing is allocated per shot); only the host's
shells hurt (a client's would be forwarded twice by `JetTargets.hit`). The sound is the ship's own `totenvogel_flak`.
With no ship the barrels rest at 68 degrees. The Nachtmahr demons are left alone: they are the jet's targets with
their own remote hit path and aim rule, so it was not free (`targets.demons` is false in the table).

(6) **Tuning.** One gun's nominal rate is 14.2 a second. At one human's scaling with no pilot and nobody on the free
gun: **three guns bring it down in the air in 408 s** (the brief's
window: 360 to 480 s), with no part given out by a fail-safe; **two guns do not quite**: every pair lets it land
after 613 to 621 s with the gondola at 6 to 11 % ("It will be close" is the Tower's word for it); **one gun does
not**: it lands after 743 to 774 s with the gondola at 50 to 56 %. With no gun it lands at 819 s by its
fail-safes. At two and three humans' scaling three guns alone do not bring it down (the ship's health is 2.5 and
3.3 times one human's): it lands at 723 s with the gondola at 45 % (two humans) and
at 749 s with 58 % (three). That is left as it is: with more humans there are more hands for the jet, the free
gun and the lights.

(7) **The scaling line.** `[totenvogel] begins on round 14 (visit 2, 3 players' scaling, horde 55)` for one human
and two bots: the 3 is `RoundManager.players`, printed by `HomageEncounter.begin`. It scales the horde, and the
ground wave takes the same count (`R.ground_wave(RoundManager.players)`, "all players counted" in the table). The
ship's health does not use it: `TotenvogelEncounter._begin` takes `human_counts().y`, which leaves bots and
companions out. **No bug: nothing changed.** Health before = after for one human and two bots: turret 720, engine
1,200, gas cell 1,080, gondola 3,120. A test pins the two lines of code and the four numbers; the airship's own
smoke run with one pilot and two bots prints "3 players for the horde, 1 human(s) for the ship's health (a turret
720)".

(8) **Telling the player.** The Tower says once a match that an emplacement is crewed; 16 s into a visit (after its
arrival line and the squad's) it counts the guns: none, one ("It will not bring her down alone"), two ("It will be
close"), three. With none bought the players also get a banner hint, once a match. The lines are text in the table,
spoken through `TotenvogelEncounter.say` (an override that falls back to the flak line's lines; no voice bake). Each
emplacement is a mark on the minimap (kind `buy`, "Flak gun, north lawn"; "Crewed flak, north lawn" once bought:
both under the 24 letters the world label keeps), added at runtime the way the extra people's marks are.

(9) **The bots.** A new shop kind `flak` beside the others (`gravelight/bots/bot_flak.gd`, `BotFlak`; numbers in
`flak_line.json` `bots`, the priority in `data/gravelight/ai/economy.json` `priorities.flak` 0.97):
- **The rule.** A bot buys an unbought emplacement when the airship is here or due (the jet has flown and the round
  is within `due_rounds` 2 of its next visit), it holds the price on top of `reserve` 500, no other bot is on the way
  to that one (the squad's claim), and it has bought fewer than `per_bot` 1 this match; with the ship in the sky
  `per_bot` does not count. Within `due_range_m` 90 of the bot when due, `here_range_m` 160 with the ship in the sky.
- **The walk** is T-382's and T-391's shop rule with no exception: the emplacement is offered only when
  `brain.shop_skipped` is false and `brain.shop_stand` gives a spot, that spot is the errand's `"stand"`,
  `BotTasks._shop` walks it and holds Use, and a give-up carries its reason through `BotBrain.finish_task`. The
  ring's solid is a child of the shop node.
- **In the sky** the errand's value is 2.0 (every other shop ends at 1) and `BotBrain._think` puts it before
  everything but a revive and a retreat, unless the pressure round the bot is 0.85 or more; a gun waiting in the
  Crucible and a paid errand keep their place.
- **It keeps the money.** A bot that can pay for an emplacement in its reach holds that Scrip back from every other
  shop (`BotFlak.holds_back`, added to the errand list's reserve). Without it two bots with 6,000 each bought a BAR
  and a magazine on the way and could no longer pay (the smoke's first run). Once the emplacements in reach are
  crewed it shops as before.
- **The bot-mode agent** gets the same errand from the same list; `AgentPlan.filter` lets it through beside the
  plan's own step, as it does a free wonder.
- **Marks.** BUY THIS on an unbought emplacement is a purchase order (`MarkTargets` knows the emplacement,
  `BotMarkTask` knows it is done when someone crews it); Jakub refuses as he refuses every purchase.
- **The airship's stations take the bots first.** The free flak gun and the two searchlights each seat the nearest
  squad bot 5 s into a visit, from anywhere on the map, and hold its body at the seat
  (`TotenvogelStation._seat_bot`). That is the stations' own rule and I did not touch it. So with three bots and
  nobody human on a station, all three are seated for the whole visit and none can walk to an emplacement: **the two
  rounds before the visit are the bots' real time to buy**. A seated bot is offered no emplacement and drops the
  errand it had (and its claim), so the bot no seat holds takes it. If the lead wants bots to buy in the sky too,
  the cure is one condition in `_seat_bot` (skip a bot whose errand is `flak`); I left it for the lead because the
  brief keeps those rules out of this section.

(10) **Shared files touched, all small:**
- `gravelight/maps/map_root.gd`: one line, `FlakLine.attach(self)` after the airship's.
- `gravelight/enemies/totenvogel/totenvogel_encounter.gd`: 3 lines in `_build_visit` and the `say` override
  (9 lines).
- `gravelight/tools_src/play_u27.gd`: the mode `airship_flak` (a row, a branch in `_apply`, one new function). No
  jet line changed.
- `ui/dev_launcher.gd`: the mode in `U27_MODES` and the button row "Airship — the flak line bought".
- `gravelight/tools_src/smoke_totenvogel.gd`: the argument `--flak-line=N` (it crews N emplacements before the
  siren and prints the fight's time instead of judging it). Without the argument the smoke is unchanged.
- `gravelight/bots/bot_economy.gd` (9 lines in `candidates`), `bot_brain.gd` (the claim list and 8 lines in
  `_think`), `agent_plan.gd` (one condition in `filter`), `bot_metrics.gd` (the purchase's category),
  `bot_mark_task.gd` (two lines), `gravelight/ui/mark_targets.gd` (four lines).
- `data/gravelight/ai/economy.json`: `priorities.flak` and its doc line.

## The numbers

**The times** (`smoke_flak_line`: the airship and the emplacements at the table's spots stepped at 60 Hz, seeded;
one human's scaling, no pilot, nobody on the free gun or the lights. That is the game itself then: an unmanned
station does nothing. On Map 0 the same three guns had done 2,048 damage after 60 s against 2,037 in the
simulation.) Times are from the visit's start; the siren is 0.5 s in.

| Guns crewed | Humans | Outcome | Time | Phases 2 / 3 / 4 at | Gondola left |
|---|---|---|---|---|---|
| none | 1 | lands (fail-safes) | 819 s | 159 / 399 / 699 s | 100 % |
| **all three** | 1 | **down in the air** | **408 s** | 87 / 203 / 334 s | 0 |
| Inn + east | 1 | lands | 613 s | 126 / 300 / 493 s | 11 % |
| airfield + east | 1 | lands | 620 s | 132 / 306 / 500 s | 7 % |
| airfield + Inn | 1 | lands | 621 s | 134 / 306 / 501 s | 6 % |
| airfield | 1 | lands | 743 s | 153 / 373 / 623 s | 50 % |
| Inn | 1 | lands | 774 s | 159 / 379 / 654 s | 55 % |
| east | 1 | lands | 774 s | 159 / 379 / 654 s | 56 % |
| all three | 2 | lands | 723 s | 153 / 353 / 603 s | 45 % |
| all three | 3 | lands | 749 s | 159 / 379 / 629 s | 58 % |

Three guns, one human: 16,559 damage from 1,636 shells, 1,577 of them bursting on a part. (With the east gun in the
field's south corner, Milestone 1's spot, the three-gun time was 407 s and the pairs 616 to 622 s: the move changed
nothing that matters.)

- **Three guns and the scripted Easy pilot** (`smoke_totenvogel -- --flak-line=3`, one pilot and two bots as the
  airship's own acceptance run): RESULT PASS; the fight took **219 s**, an air kill, phases at 36, 112 and 176 s,
  no part given out by a fail-safe; the emplacements did 9,809 of the damage; the smoke's own line: "3 players for
  the horde, 1 human(s) for the ship's health (a turret 720)". The pilot alone took 434 s in UPDATE 27's note.

**The dead and the ring** (`smoke_flak_line`, Map 0): a zombie raised 9 m on one side of each emplacement with the
player 9 m on the other, with the navmesh cut: it came round and reached the player in 16 s at the airfield (longest stall 2.2 s), 16 s
at the Inn (2.2 s) and 25 s at the east one (2.8 s; it takes the longer side there, the fence is 2.7 m from the
ring). The stall counts the rise from the ground. Before the cut
the same run stalled 13.8 s at the airfield and 11.6 s at the Inn and failed the smoke. `probe_flak_walk` at the
Inn, a zombie sent across the ring at 0, 0.5 and 1.5 m off its middle: before the cut 33.2 s with a 9.3 s stall,
recycled as stuck, 18.4 s; after it 17.5 s, 16.7 s and 16.3 s (open ground 14.3 s), none recycled.

**Buying on Map 0** (`smoke_flak_line`, through the real held Use and `Player._probe_interactable`): found from its
stand; 4,000 charged once (4,500 to 500); the flag set; the Tower's line once; 500 Scrip refused with nothing taken;
two crew, the gun and the lamp shown, the tarpaulin gone.

**The bots** (`smoke_flak_line_bots`: Map 0, a god-mode human who buys nothing, three bots with 6,000 Scrip each,
every door open, a held break):
- **The airship due** (round 12, its next visit round 14; the squad at the taproom, 38 m from the Inn's
  emplacement, 55 m from the east one, 224 m from the airfield's): Wren crewed the Inn's 10 s after the start
  (feet on the ground, 4.5 m from the middle, 1.6 m from the board, 4,000 paid), Peg the east one after 14 s (4.7 m,
  1.7 m, 4,000). **Two of three crewed in 14 s.** No bot bought two, none stood still on the way (the smoke's limit:
  12 s within 0.8 m), none gave an emplacement up. The third bot, Deacon, kept its 6,000 until both in reach were
  crewed and then bought a BAR (1,800). **Nobody went for the airfield's**: it is 224 m away and `due_range_m` is
  90, so from the Inn the bots crew two, and the third is the players' or a mark's.
- **The airship in the sky** (called by the smoke; the human sits at the free flak gun so one bot stays free; the
  squad put 80 m from the airfield's emplacement with 6,000 each again): the two searchlights seated Peg and Wren,
  and Deacon crewed the airfield's 27 s after the call (4.3 m from the middle, 1.4 m from the board, 4,000). A
  seated bot held an errand to an emplacement in 1 poll of the run (the moment before it drops it).
- RESULT PASS, 0 failed, on the third run. The first two failed and are why two things changed: run 1, two bots
  spent their Scrip on a BAR and its magazine on the way (hence `holds_back`), and all three bots were seated in
  the sky (hence the human on a station in part 2 and the finding in DECISIONS 9); runs 1 and 2, the bot sent to the
  east emplacement's first spot gave up "stuck on the way" at (34.0, 13.1) by the wreck (hence the move).

## The frames

`morning/screenshots/u29/flak_line/` in the main checkout (git-ignored), 1280x720, WSL + Xvfb, the Inn's
emplacement, two renders of eight to nine minutes each under the shared lock. The first render's camera spots were
poor in three frames (a fence rail across the firing frame; the air frames drawn with the ground's culling because
the tool's camera was not a flight camera); the tool was fixed and all ten frames are from the second render.
- `1_unbought_day.png`: the tarpaulin dome inside the sandbag ring, a crate at the opening. Seen against the light
  from 9 m: the near side is close to black. The shape reads; the board's price does not.
- `2_bought_day.png`: the same view bought: the barrels up at their rest angle, a crewman at the gun, the work lamp
  on its post, the tarpaulin gone. Also against the light, so it is a silhouette more than a model.
- `3_bought_day_side.png`, `3b_bought_day_other_side.png`: the two that show it. The ring's courses of bags, the dirt
  floor, the gun on its mount with the barrels up, the crew at it (one in the first, both in the second), the lamp,
  the crates. It reads as a crewed flak position at a glance. The crew are the game's own partisan kit
  (`SoldierKits`), one with that kit's red and white armband.
- `4_bought_night.png`: the lamp's pool on the snow and the ring's near bags in it. The gun and its barrels are
  dark against the dark trees: at night from 9 m you see a lit ring, not a gun.
- `5_firing_night.png`: the airship called: the muzzle flash at the barrels and one tracer going up, the lamp lit.
  The two world labels in it ("Crewed flak, north lawn", "$ Flak gun, east field · 56 m") are the map marks, whole.
- `6_air_day_unbought.png`, `6_air_day.png`, `7_air_night.png`: from 300 m up and 360 m away the frame holds the
  whole valley, drawn the way the map is drawn for the jet. The emplacement cannot be picked out in them, bought or
  not, day or night; at night its lamp is lost among the Inn's lights.
- `6b_air_day_zoom.png` (the same spot through a 22 degree lens): a dark disc with its ring of bags in the middle
  of the frame, north of the Inn's roofs, and the east one under its tarpaulin lower right. Findable when you know
  where to look. **It is not a landmark from the air**, and nothing was done to make it one.
What the frames cannot show: the tracers and bursts in motion, and how the barrels look while they turn. Two things
the stills do show and I left: the two front views are backlit (the camera's side, not the model's), and at night
the gun itself is dark.

## Not done

- **The command wheel has no "crew the flak" order.** The wheel's orders are a fixed set with their own lines and
  radial entries; a new one is not small. A mark does the job (BUY THIS on the emplacement).
- **Bots do not buy while a station seats them** (DECISIONS 9): with three bots and no human on a station, nobody
  buys in the sky. Not changed, because the stations' rules are out of this section.
- **A bot does not save up** for an emplacement over rounds. It buys when it already holds 4,500 and then keeps
  that money; a bot with less shops as before.
- **Nachtmahr demons** are not fired on (not free, see DECISIONS 5).
- **The minimap's baked POI list** (`data/maps/map00_crossroads/mapdata.json`) has no rows for the emplacements. A
  baked row needs a rule in `core/map/map_scan.gd`, a new POI type with its icon and a minimap bake (a rendered
  run). The runtime marks show them on the map without any of that.
- **The first-time hint is once a match**, not once per profile: the game's per-profile hints
  (`data/gravelight/hints.json`) file an Archive card each and are pinned by `test_first_hints`; this one is a plain
  banner from the flak line's own table.
- **No wiki data file exists in this tree** for wall-buys or anything else, so there was nothing to add a row to;
  the text for the launcher's wiki is the section below.
- **Three guns at two and three humans do not bring it down alone.** Not a target in the brief; said here so nobody
  is surprised.
- The crew are two standing figures posed once. They do not animate.
- **Map 0's two steps on the way to the east field's south corner** (DECISIONS 2) are as they were.

## Checked headless only

- A client's own view: through the flags and `net_bought` in the unit test. No two-process online run buys an
  emplacement (`smoke_totenvogel_online` runs the visit with the flak line on the map, nothing bought).
- A mark order on an emplacement: the classification, the route and the refusals in the unit test; no run sends a
  bot by a mark.
- The bot-mode agent: it takes the errand from the same list as the squad bots and `AgentPlan.filter` passes the
  kind (one condition, read, not tested); `smoke_botmode` shows the agent is not broken; no run has it buy an
  emplacement.
- What the unit test pins of the bots' part: the rule's pure halves (`due`, `wants`, the value and the range), the
  purchase's metrics category, the mark's classification, route and refusals, and the shop rule's needs (the solid
  is the shop's child, the first stand lies outside the navmesh hole and within reach of the board). The saving
  (`holds_back`), the errand itself (`candidate`) and the in-the-sky override (`urgent`) need a live brain and are
  exercised by `smoke_flak_line_bots` only.
- Sound: no headless run plays it.
- The look in motion: stills only.

## What only the owner can do

- **Look at it in a window.** The launcher button "Airship — the flak line bought" (the Update 27 column) puts you by
  the Inn's emplacement with all three crewed and the airship called. Things only eyes can judge: whether the
  tracers and bursts read against the night sky at game speed, whether the gun's sound three times over is too
  much, whether 4,000 feels right.
- **Decide the co-op tuning**: whether three guns should also be enough at two and three humans (they are not), or
  whether the price should scale.
- **Decide whether a bot should leave a searchlight to crew an emplacement** when the airship is already here.
- **Hear it.** The fire sound is the ship's own flak sample at -3 dB per shell.

## Wiki

**Flak emplacements (Map 0, the Crossroads).** Three flak emplacements can be crewed for 4,000 Scrip each: on the
airfield's north edge, on the Inn's north lawn, and in the north corner of the east field. Hold Use at the price
board in the gap of the sandbag ring. No power is needed and they can be bought from the first round. A crewed
emplacement stays for the whole match and fires by itself on the airship Totenvogel every time it comes: first its
flak turrets, then its engines, then the gas cells, then the gondola. Parts held in a searchlight's beam are taken
first and take more damage. One gun hurts the airship but will not bring it down. Two make it close. With all three crewed and one player, the airship comes down in the air in under seven minutes with no help from the jet. With
more players it has more health and the guns need help. The squad's bots crew them too, with their own Scrip, in the
two rounds before the airship is due; a Buy mark on an emplacement sends one. The emplacements do not fire on demons
or on the dead. They are marked on the map. An emplacement cannot be sold back.

## Morning report lines

- Map 0 has three flak emplacements to buy (4,000 Scrip each: the airfield's north edge, the Inn's north lawn, the
  east field's north corner). A bought one has its own crew and fires on the airship by itself, every visit, for the
  rest of the match.
- All three crewed bring the airship down in the air with no pilot in 408 s for one player (two let it land with
  the gondola at 6 to 11 %, one does not come close); with the jet as well the fight is 219 s instead of 434 s.
- The squad's bots buy them with their own Scrip in the two rounds before the airship is due (two crewed within 14 s
  in the test); once it is in the sky its own gun and searchlights seat the bots, so they buy then only if a seat is
  taken by a human.

## The five settings to tweak first

All in `data/gravelight/flak_line.json`:
1. `price` (4000): the Scrip for one emplacement.
2. `gun.damage` (10.5): a shell's damage. It moves every time in the table at once; 3 guns x 14.2 a second now.
3. `gun.salvo_gap_s` (2.6): the pause between salvos; the other way to change the rate, and how busy it looks.
4. `bots.due_rounds` (2) and `bots.reserve` (500): how early the bots buy and what they keep.
5. `emplacements[].pos` and `front_deg`: where each one stands and which way its opening faces (run
   `probe_flak_spots -- --table` and `smoke_flak_line_bots` after moving one).

## Cost per frame

Headless, `Time.get_ticks_usec`, on Map 0 (`smoke_flak_line`): a gun's tick is 2.6 us with no ship and 47 us while it
tracks and fires with tracers, bursts and the flash on; three firing guns 0.14 ms a frame. An unbought emplacement does not tick at all
(its physics process is off until it is bought). Nothing is allocated per shot: shells are slots in packed arrays,
one tracer mesh per slot, eight burst quads per gun. The gun looks for a ship through the `totenvogel` group once a
second and picks its target twice a second (16 parts). The navmesh cut costs 7 to 18 ms once at map load and
nothing after. The sandbag ring is one MultiMesh; the small parts are not drawn past 170 m, the ring, the gun and
the tarpaulin to 900 m. The bought work lamp is one shadowless spot light that fades out between 90 and 120 m. The
bots' rule adds nothing per frame: it is asked in the errand list (once a second per bot at most) and, with the ship
in the sky, three cheap questions per think before that list.

## What ran

Each once on the final code, headless on the PC (the Milestone 1 runs are in that commit's message):
- script check: 1,339 scripts, 0 failed.
- `test_u29_flak_line`: 14/14 passed (run again after the last change, a doc string in the table: 14/14).
- `test_u27_totenvogel` 27/27, `test_bot_brain` 33/33, `test_mark_orders` 29/29, `test_bot_metrics` 13/13.
- `smoke_flak_line` (the ten simulations and the Map 0 part): RESULT PASS, 0 failed, 205 s.
- `smoke_flak_line_bots`: RESULT PASS, 0 failed, 91 s (its third run on the way; the two before failed, see The
  numbers).
- `smoke_totenvogel -- --flak-line=3`: RESULT PASS, 289 s.
- `smoke_totenvogel` (no argument, the airship's own acceptance run): RESULT PASS, 596 s.
- `smoke_totenvogel_online`: PASS, 83 s.
- `smoke_map00` PASS (135 s), `smoke_map00_alive` PASS (75 s), `smoke_map00_cellar_bay` PASS (43 s),
  `smoke_map00_loop` PASS (60 s).
- `smoke_bots_shop_m0`: PASS, 389 s. `smoke_botmode`: PASS, 65 s. `smoke_launcher`: PASS, 24 s.
- `play_u27.tscn -- --mode=airship_flak --probe`: exit 0, no script error, the banner "The flak line is crewed: 3
  emplacements fire on the airship by themselves."
- `probe_flak_spots -- --table` at the final spots (the numbers in DECISIONS 2).
- The frames: one WSL render of ten frames, exit 0, under the shared lock (taken 00:00:41, released 00:10:13).
No full suite was run. Nothing failed on the final code.

Left untracked on purpose: `gravelight/tests/unit/test_u29_review_fixes.gd.uid`. It belongs to T-391's test (my
editor pass wrote it after the merge); committing it here could collide with T-391's own.
