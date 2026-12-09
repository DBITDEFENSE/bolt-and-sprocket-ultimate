# T-391: the review's fixes (UPDATE 29, "fix all")

Branch `u29-1-fixes`, worktree `.wt/day-cycle`, base `253583d5` (u29-lead). The brief's thirteen numbered items:
twelve findings from a `/code-review` of the UPDATE 28 merge, found by reading, and one script error from the
owner's game log. Item 2 has two parts, so the table has fourteen rows. Each was confirmed first (a test that fails
on the base, or a probe), then fixed at its cause, then the test shown passing. All were real; none needed "no
change". Every run was headless on the owner's PC. Nothing was rendered.

## Milestone 1 (the four bot items: 1, 2, 3, 5)

Commit **`2f3386d4`**. It also holds items 10, 11 and 12. The flak line (T-394) can build on it: no later commit of
this branch changes a file under `gravelight/bots/` or `data/gravelight/ai/economy.json`.

What a new shop kind must do to follow the rule (the same three steps the economy's list takes):
- offer the shop only when `brain.shop_skipped(node)` is false and `brain.shop_stand(node)` is not `Vector3.INF`;
- pass that spot on as the errand's `"stand"`;
- make the shop's collision body the shop node or a child of it. `BotBrain.sight_hit_ok` counts a sight ray stopped
  by the shop's own body as arriving; anything else only within `shop_reach.sight_slack_m` (0.25 m) of the use box.

## DECISIONS paragraph (for the lead)

**T-391 (UPDATE 29, the review's fixes), 2026-12-08:** all twelve findings of the review of the UPDATE 28 merge and
the owner's start-up script error were confirmed and fixed; tests in `test_u29_review_fixes.gd` (15 tests; of the
12 written before any fix, 0 passed on the base). **(1) Bots bought through a wall:** `shop_stand`'s sight rule took
any ray that stopped within 0.6 m of the use box, and a wall-buy's box is 0.12 m off a 0.3 m wall, so a ring spot
behind the wall counted as in sight. Now a ray counts when nothing stops it, when the shop's own body stops it, or
when it stops within `sight_slack_m`, which went from 0.6 to 0.25 (under the 0.42 m to the wall's far face; the
nearest stop behind any wall on any map is 0.42 m). Both of the brief's options are in: on Map 0 rays from spots in
a shop's own room are stopped 0.14 to 0.20 m from the use box by bodies that are not children of the shop node, so
the own-body rule alone would have turned those down. Measured with `probe_shop_floors --walls` on seven maps: 56
of 214 shops share a wall with another room; the old slack accepted a spot behind the wall for 23 of them, the new
rule for 0; no shop lost its spot (the two shops with no spot have none with 0.6 m either). The purchase itself:
on Map 0 it did not reproduce, on the base's code or with the old slack (the two wall-buys whose room is shut at a
match's start are refused; the path budget goes to the room's own spots first). On Totenhafen with the old slack
the bot bought 2 of 4 wall-buys from behind their wall with their room shut (the trench gun and the frag, standing
1.0 m off with the wall between; the MP 40 and the StG 44 were not offered); with the new rule 0 of 4.
**(2) The bot-mode agent** (`AgentPlan.errand_for`) now uses `shop_stand` and `shop_skipped` for tonic machines and
wall guns and passes the stand, so a shop just given up is not offered again twice a second. The power switch's
"gave up ... 60 s" line: the line was made true, not the skip real (no give-up is recorded for kind "power"). A
real 60 s ban would stall T-058's power progression, because `power_plan` re-asks the way every 3 s as doors open.
**(3) One slow walk banned a shop for 60 s:** an errand that only ran out of time now fails with no reason, so it
is no give-up; give-ups remain for no spot on the floor, no way there, stuck and the wrong floor. Timing the errand
by path length was not done: with no ban a timeout only restarts the errand from where the bot stands, and a path
query per errand start is a cost. **(5) The squad forgot a live power-up:** a collected pickup takes its own board
entry (by its node; an entry with no node by the taker's position); the timed effect ending (`powerup_expired`)
takes none, it was never a pickup leaving. **(4, 6, 9) Footprints:** a walker with clean boots alternates feet
(teammates' and squad bots' snow prints were all right feet); only a stride lays a print (going prone, a landing, a
mantle, a wall run, a jump and a slide are the sound only); a remote body lays a print only within the 20 m of the
camera its step sound already needed. **(7) Wall blood on Map 0** asks `Effects.surface_of` (the map's wall
default, plaster) instead of the floor table (wood), so a plain wall takes the stone look; a wall whose meta or
name says wood keeps wood. **(8) Blood on a gun not in hand:** empty hands dress GunBlood with nothing, and at
every rebuild of the gun in hand GunBlood forgets weapons no longer held (slots, a last stand's stash, the melee
weapon), so a gun handed to the Crucible or traded at a wall takes its blood with it. **(10)** the shop-floors
smoke needs at least one walk test to pass. **(11)** the bench's `_t382_doc` now says the money rules are on.
**(12)** the WSL render lock is derived from `git rev-parse --git-common-dir` (else the script's own path with
`/.wt/<name>` or `/.claude/worktrees/<name>` cut off), no home path. **(13) The script error at every start:** with
`--render-thread` on the command line (Play.bat) Godot 4.7.2 never defines
`rendering/driver/threads/thread_model`, so `boot_line` read nothing and `int(null)` threw; it now reads the
setting only when it exists and otherwise prints "render thread set on the command line (--render-thread)" (the
engine does not hand that option to scripts, so the line cannot name the mode). One file outside the brief's list
was touched: `gravelight/world/vfx/gun_blood.gd` (+8 lines, `keep_only`). `BotBlackboard.remove_powerup_at` is now
unused and was left in.

## The table

| # | Finding | Confirmed how (on the base `253583d5`) | Fix | Test |
|---|---|---|---|---|
| 1 | Bots buy through a wall | `test_01` failed (a spot behind the wall was "in sight"). `--walls`, Map 0: 5 wall-buys had such spots accepted. Purchase: Map 0 not reproduced; Totenhafen with the old slack 2 of 4 bought through the wall | `bot_brain.gd`: `sight_hit_ok` (nothing in the way, the shop's own body, or within the slack); `economy.json shop_reach.sight_slack_m` 0.6 to 0.25 | `test_01`, `test_01b`; `--walls` on 7 maps: 0 accepted; `--wallbuy` Map 0: 0 of 2, Totenhafen: 0 of 4 |
| 2 | The bot-mode agent ignores the shop rule | `test_02` failed (a given-up shop offered again, no stand) | `agent_plan.gd errand_for`: `shop_skipped`, `shop_stand`, `"stand"` for tonics and wall guns | `test_02` |
| 2b | The power switch's give-up line is untrue | `test_02b` failed (a give-up recorded for kind "power") | `bot_brain.gd finish_task`: no give-up for "power" (the line made true) | `test_02b` |
| 3 | One slow walk bans a shop for 60 s | `test_03` failed (a timed-out errand gave the shop up) | `bot_tasks.gd run`: a timeout fails with no reason | `test_03` |
| 4 | Remote walkers' plain snow prints all right feet | `test_04` failed (six prints, one side) | `gore_fx.gd footfall`: the last side kept for untracked walkers too | `test_04` |
| 5 | The squad forgets a live power-up | `test_05` failed (the first entry of that id went, not the taken one) | `bot_squad.gd`: `_on_powerup_collected` removes by the pickup's node, else by the taker's position; `powerup_expired` no longer connected | `test_05` |
| 6 | Prints from things that are not steps | `test_06` failed (the prone sound laid a print) | `player.gd`: `_footstep(volume_db, stride)`; only the stride branch passes true | `test_06` |
| 7 | Wall blood on Map 0 takes the wood look | `test_07` failed (a plain wall got the wood look) | `gore_fx.gd`: `_wall_look` via `Effects.surface_of`, used by `_exit_spatter`'s wall branch | `test_07` |
| 8 | Blood on a gun that is not in hand | `test_08` failed (the given-up gun kept its blood) | `weapon_holder.gd`: dress with nothing in the empty-hands branch, `blood.keep_only(_blood_keys())` at each rebuild; `gun_blood.gd keep_only` | `test_08` |
| 9 | Far remote bodies still lay prints | `test_09` failed (prints 60 m from the camera) | `remote_body.gd`: the 20 m camera test first, then the print and the sound | `test_09` |
| 10 | The shop-floors smoke passes on nothing | Probe: `smoke_shop_floors.tscn -- --only=zzz_no_such_shop` printed RESULT: PASS with 0 walk tests, exit 0 | `probe_shop_floors.gd`: `judged_pass` needs `tests > 0` | `test_10`; the same probe now RESULT: FAIL, exit 1 |
| 11 | A stale note in economy.json | `test_11` failed | `bench._t382_doc` rewritten: the rules are on since T-388 | `test_11` |
| 12 | A hard-coded home path (render lock) | `test_12` failed | `tools/wsl_u28_gore_shots.sh`, `tools/wsl_perf_flight.sh`: the lock from `--git-common-dir`, else the script's path cut; `WSL_LOCK_PRINT=1` prints it | `test_12`; printed from this worktree with git and without: the main checkout's `.smoke_logs/wsl_render.lock` each time |
| 13 | A script error at every start | Probe with `--headless --render-thread separate`: `has_setting` false, "Property not found", the script error at `settings.gd:679`, an empty line | `settings.gd`: `render_thread_name(setting)`, the setting read only when it exists | `test_13`; the same probe prints the full line, no error |

## Numbers

Shops that share a wall with another room, per map (`probe_shop_floors.tscn -- --map=<key> --walls`, every door
open). "Shares a wall": at least one of the ring spots `shop_stand` tries has its sight ray stopped by a body that
is not the shop's, and the walk from that spot to the shop's front is longer than 6 m or does not exist.

| Map | Shops | Share a wall | A spot behind the wall accepted now | With the merge's 0.6 m | Nearest stop behind a wall |
|---|---|---|---|---|---|
| Map 0 (map00) | 38 | 11 | 0 | 5 | 0.43 m |
| Kaltenbrunn (map01) | 34 | 10 | 0 | 3 | 0.45 m |
| Totenhafen (map02) | 31 | 10 | 0 | 7 | 0.42 m |
| Fernflug A (map04a) | 33 | 13 | 0 | 6 | 0.45 m |
| Fernflug B (map04b) | 26 | 6 | 0 | 1 | 0.45 m |
| Fernflug C (map04c) | 28 | 2 | 0 | 0 | 1.43 m |
| Fernflug D (map04d) | 24 | 4 | 0 | 1 | 0.45 m |
| All | 214 | 56 | 0 | 23 | 0.42 m |

- Two counts differed by one between two runs of the same code (Fernflug A's 0.6 m column 5 then 6, Fernflug B's
  shared walls 7 then 6). The table is the second run. The cause was not looked into.
- Shops with no spot at all, every door open: Map 0's airfield ammo box and Fernflug A's Halle ammo box. They have
  none with the 0.6 m slack either, so the smaller slack cost no shop its spot, and no shop gets a different spot
  than with 0.6 m. (This list first named Kaltenbrunn's Crucible too. That was the survey's mistake, not the
  shop's: see "Follow-up: Kaltenbrunn's Crucible" below, which also says why the airfield box has none.)
- Wall-buys tried from behind their wall with their own room shut (`--wallbuy`, Scrip in hand, the errand run to
  its end):
  - Map 0, the base's code: 2 tried (trench gun, Thompson), 0 bought. The fixed code: 0 bought. The fixed code
    with `--slack=0.6`: 0 bought.
  - Totenhafen, the fixed code with `--slack=0.6`: 4 tried, 2 bought through the wall (the trench gun for 1,500
    Scrip and the frag for 250; the bot stood 1.0 m off on the flat, its sight ray stopped by the wall `CanE_end`
    0.45 m from the use box). The MP 40 and the StG 44 were not offered. With the table's 0.25: 4 tried, 0 bought,
    all four "not offered".
- Item 10: the judged run with no shop matching printed PASS and exit 0 on the base; FAIL and exit 1 now.
- Item 13: the boot line with Play.bat's option, after the fix: `[GLSettings] Windows 10.0.26300 | 16 threads |
  ... | render thread set on the command line (--render-thread) | ...`.

## Follow-up: Kaltenbrunn's Crucible

The lead's question after the merge: the survey says Kaltenbrunn's Crucible has no bot spot, so why, and fix it;
and the same for Map 0's airfield ammo box. Short answers: the Crucible was the survey's mistake (fixed, in the
probe); a bot uses that Crucible once the Core Vault is open, except from one corner, which needs a map change
(not made, written out below). The airfield box is the map: Map 0's second navmesh. No bot rule, shop code or data
changed.

### Why `shop_stand` gave no spot

Reach, and nothing else. The survey opened every door and called that every room open. Kaltenbrunn's Core Vault
(zone `I_CORE`) is opened by no door: `gravelight/world/pylon.gd:283` opens it when three Resonance Pylons are
attuned. With the vault shut the bots' navigation mask is 511 and the vault's region `Nav_I_CORE_9` is on layer
512, so no path enters it. `probe_shop_floors.tscn -- --map=map01 --only=Crucible` (add `--door-zones` for the
vault shut):

| Candidate, in the rule's order | Spot | Flat | Use dy | Sight | Path, vault shut | Path, vault open |
|---|---|---|---|---|---|---|
| the front | (44.2, -17.5, 124.0) | 1.00 m | 0.50 | free (not asked of the first) | no way | yes: this is the spot |
| under the use box | (45.2, -17.5, 124.0) | 0.00 m | 0.50 | free | no way | not tried |
| ring 0.9 m, first | (46.2, -17.5, 124.0) | 0.90 m | 0.50 | free | no way | not tried |

Three path checks is the budget (`shop_reach.reach_tries`), so the rest of the ring was never tried.

- T-383's housing is not the cause. Its breast starts 2.33 m over the floor and the sight ray to the use box is
  free. The crate `Prop_I_CrucibleGap` (T-239, older than T-383) lies under two ring spots the rule never gets to.
- Before T-383: the old commit was not run (a second import in a worktree, with the disk 97 % full). From the diff:
  T-383 changed neither the doors, the pylons nor the bake, and `smoke_bots_shop`'s header already said
  "Kaltenbrunn's is in the Core Vault, which only the egg opens". So before and after T-383 a squad bot can use
  this Crucible when the vault is open and not before, like a human.

### The fix

- `gravelight/tools_src/probe_shop_floors.gd`: the survey now opens every zone of the map and prints which ones no
  door had opened (`zones_to_open`, pure). `--door-zones` keeps the zones as the doors leave them; `--shut=<door
  ids>` leaves those doors and their zones shut. With `--only=<label>` each shop gets a "why" row per candidate
  (flat, use dy, sight, path; for "no way": where the navmesh path ends, a shut door on it, the map-edge collider
  that cuts it and the navmesh beyond that edge) and walk tests from 8 m off on its own floor, one for each of
  eight directions a path joins.
- `test_u29_review_fixes` test 14: the zones the survey opens, and that no door of Kaltenbrunn's scene opens
  `I_CORE` while the pylons do.
- Kaltenbrunn is the only one of the seven maps with a zone no door opens. Its row in the wall table is the same
  with the vault open (34 shops, 10 share a wall, 0 accepted, 3 with 0.6 m). It now has no shop without a spot.

### A squad bot at Kaltenbrunn's Crucible, vault open

Walks from 8 m off on the vault's floor, three runs:

| From | Run 1 (one walk only) | Run 2 | Run 3 (the final code) |
|---|---|---|---|
| south-east (47.3, 129.4) | **failed**, stuck after 9.6 s at (47.0, 125.6) | used after 9.1 s | **failed**, stuck after 9.7 s at (46.3, 125.7) |
| south, south-west, west, north, north-east | not run | used, 1.5 to 2.3 s each | used, 1.5 to 2.3 s each |

East and north-west got no walk: no point 8 m off there is joined by a path. So a bot holds at the Crucible from
five directions every time, and from the south-east one time in three.

### The south-east corner: a map change, not made

Kaltenbrunn's bake has no block under the Crucible. Map 0, Totenhafen and the Fernflug maps have a
`NavBlock_Crucible`; `gen_map01.gd` has none (T-175 added it to the Fernflug generator with the words "bots planned
through the machine"). The navmesh runs under the machine, 0.2 m from its face. From the alcove behind it the path
is (47.1, 127.8), (46.7, 125.7), (46.2, 124.7), (45.0, 124.3), (44.2, 124.0): through the machine's south end
(its body is x 45.4 to 47.0, z 123.0 to 125.0), in the 0.3 m between it and the crate. The bot wedges there.

What must change, for whoever owns Kaltenbrunn's generator (I did not edit it):

- `gravelight/tools_src/gen_map01.gd`, in `build_ammo_blocks()`, after line 1167 (the `NavBlock_ArmorersBench`
  box), add
  `box(geo, "NavBlock_Crucible", Vector3(45.4, CY, 123.0), Vector3(47.0, CY + 1.6, 125.0), "metal").add_to_group(&"bake_only", true)`
  (the Crucible stands at (46.2, CY, 124) turned 90 degrees, its body is 2.0 x 1.6 m; 1.6 m high stays under the
  bake's agent height of 1.75, so no walkable island forms on its lid; the `bake_only` group is what the perk
  spots use, `gravelight/maps/map_root.gd:83` switches its collider off, so nothing unseen stands round the machine).
- Same file, line 381, the `HIDE` list: add `"NavBlock_Crucible"` so the grey box is not drawn.
- Regenerate map01. This changes the navmesh of `Nav_I_CORE_9` and nothing else: a hole from x 44.9 to 47.5, z
  122.5 to 125.5 (agent radius 0.5). To check afterwards: the front spot (44.2, 124.0) is still on the navmesh;
  the walk behind the machine keeps about 0.6 m of navmesh between the hole and the back plate (x 47.5 to 48.1),
  which is two cells, so look whether the dead still path behind the machine or go round (T-383 built the bridge
  for that walk); then `probe_shop_floors.tscn -- --map=map01 --only=Crucible` should end "used" from the
  south-east too.

### The Crucible on the other maps

`--only=Crucible` on each, the final code. Every one has its spot (the front, first candidate).

| Map | Spot | Walk tests |
|---|---|---|
| Map 0 | (37.5, -2.7, 33.9) | 1 (from the floor above): used |
| Totenhafen | (7.0, -1.6, 42.0) | 1 (from the floor above): used |
| Fernflug A | (-56.5, 0.5, 146.0) | none ran (no test point was found), so the walk is not shown there |
| Fernflug B | (-4.1, 0.5, 34.0) | 8 of 8 used |
| Fernflug C | (-64.1, -5.5, 160.0) | 7 of 7 used |
| Fernflug D | (-6.1, 0.5, 46.0) | 7 of 7 used |

### Map 0's airfield ammo box

It is the map, and it is wider than this one box.

- With the cellar breach shut (`--map=map00 --only=AmmoBox_Airfield --shut=door_old_cellar`) the box has its spot,
  the front at (-75.0, 0.5, 12.8), and a bot used it in 7 of 7 walks.
- With every door open it has none. The path from the yard leaves the Inn's grounds through the west spawn pocket
  at (-20, 15.7), crosses the land outside the fence to the firebreak, and `BotLocomotion.cut_at_edge` stops it at
  the pocket's gate (`EdgeGates`), 55 m short. All three path checks end there.
- Why a path exists out there: when both cellars are open the breach falls in and `sealed_passage.gd` swaps the
  map's navmesh for `NavigationBreachOpen`. `gen_map00.gd` lines 197 to 201 bake the first navmesh, then free
  **every** bake-only node, then bake the second one. The second bake was meant to differ by the breach's cut
  alone. It also lacks the edge carve (`EdgeCarve`, line 1507), so the land up to 40 m beyond the fence is navmesh
  and joins the yard through the spawn pockets. The probe's grid shows it west of the fence (x -38 to -22, z 10 to
  32, all navmesh, on region `NavigationBreachOpen`). By the same lines the second bake also lacks the hayloft's
  and the attic's stair rail panels. (I first wrote "and the Ho 229's footprint" here. That was wrong: see
  "Follow-up 2".)
- So after the breach opens, any bot path whose shortest way leaves through a pocket reads "no way there". The
  dead path on the same navmesh. I did not look at what it does to them.
- What must change (not made at the time; made since, "Follow-up 2"): in `gen_map00.gd` `_process`, free only the node named
  `BreachNavCut` before `_bake_breach_open()`, and the rest of `_bake_only` after it. Then regenerate map00, which
  changes `NavigationBreachOpen` only. Check: `--only=AmmoBox_Airfield` with every door open says "path YES".
- The 136 m in the owner's log is a different thing and is the rule working as written:
  `gravelight/bots/bot_economy.gd` line 954, a bot whose gun is nearly dry (under 12 %) may take "any reachable
  box, however far", the nearest one that is not on its cooldown and has a spot. The box had a spot at that moment
  or it would not have been offered. The log shows the errand replaced by "follow" three seconds later and says
  nothing more. A cap on that distance is one line there if the owner wants one. I did not add it.
- Fernflug A's Halle ammo box was left, as told.

### What ran for the follow-up

| What | Result |
|---|---|
| Script check | 1329 scripts, 0 failed |
| `-gselect=test_u29_review_fixes` | 16 of 16 passed, 83 asserts |
| `--only=Crucible` on map01 | three runs, the table above (the last on the final code: 5 used, 1 failed) |
| `--only=Crucible` on the six other maps | the table above |
| `--only=AmmoBox_Airfield` on map00, every door open, and with `--shut=door_old_cellar` | no spot; spot and 7 of 7 used |
| `--walls` on map01 | row unchanged, no shop without a spot |
| `smoke_shop_floors` | PASS, exit 0, 397 s, 0 script errors: 40 walk tests, used 39, gave up far off 1 |

Not run again: `smoke_bots_shop`, `smoke_bots_shop_m0`, `smoke_botmode` and the other unit tests (only the probe,
one test and this note changed). `smoke_bots_shop` still checks the Crucible on Map 0 only.

## Follow-up 2: Map 0's second bake

The lead's job after follow-up 1: make `NavigationBreachOpen` (the navmesh Map 0 swaps to when both cellars are
open) the first navmesh with the breach open and nothing else, and show it. Done. It took three changes, not one,
and two of them are outside the files the job named: the bake (the job), the swap in `sealed_passage.gd`, and the
layer of Map 0's climb links in `climb_link.gd`. The second was needed for the airfield ammo box; the third
because the second brought the map's links back to life and the shop-floors smoke then failed on three walks. The
third is a commit of its own, so the lead can drop it.

### DECISIONS paragraph (for the lead)

**T-391 (follow-up 2): Map 0's second navmesh is the first with the breach open; the shut one leaves the map at
the swap; Map 0's ladders are off the bots' walk layer.** (1) `gen_map00.gd` baked `NavigationBreachOpen` after
freeing every bake-only piece, so it lacked the edge carve (4,628 m2 of navmesh beyond the fence that the first
bake does not have, joined to the grounds through the spawn pockets) and the rail panels of the hayloft's and the
attic's stairs. Now only `BREACH_ONLY` (`BreachNavCut`, the one piece that exists to shut the breach; the other
appenders are the two stairs' rail panels, the edge carve, and the airfield's roof carve and jet footprint) is
freed before the second bake, the rest after it; the generator refuses to save if the cut is not found. Only the
second mesh's two lines (vertices, polygons) were replaced in the committed `map00.tscn`, taken from a
regeneration with the fixed generator: a whole regeneration also changes two things that are not this work (the
Sten's lamp, the far approach lights' heights) and every random id. The first navmesh and the airfield's are byte
for byte what they were. (2) `gravelight/world/sealed_passage.gd`: at the swap the shut region is also taken off
the navigation map. In Godot 4.7.2 a region that is disabled but still on the map keeps taking the map's links
where its polygons coincide with the live region's, so every link on Map 0 joined nothing once the breach was
open: the three across the firebreak's mouth (the airfield stayed joined to the Inn only through the stray
navmesh) and the three climb links (the watchtower's two ladders and the cellar hatch, so the dead could not
climb the tower once both cellars were open). (3) `gravelight/world/climb_link.gd`: on a map without zone layers
(Map 0 is the only one with climb links) the links go on a climb layer instead of layer 1. The director's mask is
every layer there, so the dead keep their ladders; a bot's mask leaves climb layers out (T-153: a bot cannot
climb). On layer 1 a bot's way up from the Old Cellar ran through the hatch, where it stood; that was already so
with the breach shut, and the shop-floors smoke never saw it because it opens every door, which killed the links.

### The five answers

Measured with `gravelight/tools_src/probe_map00_bakes.gd` (new: reads a saved scene, no game running) on the
scene as committed before and after.

| | Before | After |
|---|---|---|
| `Navigation` (the first mesh) | `501c1f15...`, 1,627 polygons, 10,031.9 m2 | the same fingerprint, polygons and area |
| `NavigationAirfield` | `5e96eea6...`, 387 polygons | the same |
| `NavigationBreachOpen` | `d7f26983...`, 1,676 polygons, 14,656.5 m2 | `ca8f8f30...`, 1,632 polygons, 10,032.9 m2 |
| its navmesh beyond the grounds' edge (the first mesh has 2,171.8 m2: pockets, firebreak, launch site) | 6,799.7 m2 | 2,171.8 m2 |
| its navmesh upstairs (the first: 1,175.2 m2) | 1,186.7 m2 | 1,175.2 m2 |
| polygons only the second has / only the first has | 279 (5,852.7 m2) / 230 (1,228.2 m2), all over the map | 14 (52.2 m2) / 9 (51.3 m2), all in the cellars, centres x 22.2 to 28.4, z 16.3 to 28.9 |
| the breach, 3.4 m across: path on the first / the second mesh | 70.2 m / 3.5 m | 70.2 m / 3.5 m |
| 39 edge spawns to the taproom: found on the first / the second | 39 / 39 | 39 / 39 |
| second-mesh spawn paths that run over land the first mesh does not have | 26 of 39 | 0 of 39, every length equal to the first mesh's |
| the yard to the airfield ammo box on the second mesh | 137.9 m, over the land outside the fence | 145.2 m, the first mesh's path |

1. **The first navmesh is unchanged**: `501c1f15bd6d6d1a0c4fba6d8d78e7a78fcd2568`, the value in `test_map00_art`,
   untouched. `test_map00_art` also fingerprints the second mesh; that one value is re-set: old
   `d7f269836f0ecfd04563be4f0e75f62357ac6377`, new `ca8f8f30f7249b42bf197c845ad25c5113b2c9ef`. A regeneration
   with the unmodified generator and one with the fix differ, once the random ids are levelled, in exactly two
   lines, that mesh's vertices and polygons; the mesh spliced into the committed scene has the regenerated one's
   fingerprint. `git diff --stat` on `map00.tscn`: 2 insertions, 2 deletions.
2. **The airfield ammo box, every door open**: `probe_shop_floors -- --map=map00 --only=AmmoBox_Airfield` says
   "path YES: this is the spot" at (-75.0, 0.5, 12.8), regions live `NavigationAirfield` and
   `NavigationBreachOpen`; 7 walk tests from 8 m off (east, south, south-west, west, north-west, north,
   north-east), used 7, after 1.9 to 10.5 s. This needed the swap change below: with the bake fix alone the path
   ended on the firebreak, 42.0 m short.
3. **The breach still works**, and there is no navmesh beyond the fence that the first bake does not have: the
   table (2,171.8 m2 on both; the only differing polygons are in the cellars). Covered by `smoke_map00` (its
   breach check: "shut path 65 m (round by the taproom), opens with both cellars: true"), by `test_old_cellar`
   (the swap) and by the new `test_u29_review_fixes` tests 15 and 16 (the path through the breach on the second
   mesh, 3.5 m; the two meshes differ only round the breach; the yard still reaches the airfield after the swap).
   No smoke walks a bot or a zombie through the open breach in a running match, and I did not add one: bots and
   the dead both path on this mesh, and the path is there.
4. **The dead**: a path from every one of the 39 edge spawns (13 round the Inn, 7 at the launch site, 19 on the
   firebreak and the airfield) to the taproom is found on both meshes, before and after. Before, 26 of the 39 ran
   over land outside the fence once the breach was open. After, none does, and each is the same length as with
   the breach shut. The tool asks with every layer open, each mesh on a navigation map of its own; it does not
   use the director's mask.
5. **The stair rail panels and the Ho 229's footprint**: the second bake now keeps both stairs' rail panels (the
   generator prints what it keeps: 35 boxes and 45 carve obstacles, and 1 removed, the breach's cut). Upstairs
   the second mesh had 11.5 m2 more navmesh than the first; now it has the same. The Ho 229's footprint was never
   part of this: it shapes `NavigationAirfield`, which is baked once, before anything is freed, and is unchanged.
   Follow-up 1 said the second bake lacked it; that was a misreading of the code.

### The second change: the links after the swap (`sealed_passage.gd`)

The first run of the airfield probe after the bake fix still said "no way": the path now ended on the firebreak.
Reproduced outside the game with the real meshes and links on one navigation map:

| Swap | Scene before the fix: firebreak's end to the field | Scene after the bake fix |
|---|---|---|
| as the game did it (enable the open region, disable the shut one) | found, 10.8 m, round over the stray navmesh (the link's way is 8.0 m) | **not found** |
| the same, and the shut region off the navigation map | found, 8.0 m | found, 8.0 m |

Disabling first, or enabling a frame later, or moving the links afterwards changed nothing. So the mouth links
were already dead after the swap; the stray navmesh was the only thing joining the airfield to the Inn once both
cellars were open. `_swap_nav()` now also calls `NavigationServer3D.region_set_map(off.get_rid(), RID())`: one
line and its comment. `nav_swap_on` is used on Map 0 only. Test 16 (the real meshes, the mouth links and the
map's climb links on a navigation map of the test's own, the real `SealedPassage`) fails without the line and
passes with it: without it, after the swap, the yard's path to the airfield box ends 42.0 m short and the dead's
path up the watchtower's ladder ends 5.9 m short. So the dead could not climb the tower once both cellars were
open; now they can. That is a path query, not a zombie watched on the ladder.

### The third change: Map 0's ladders and the bots (`climb_link.gd`, its own commit)

With the links alive after the swap, `smoke_shop_floors` (every door open) failed 3 of 38 walks it had passed:
the taproom ammo box, the Kar98k and the taproom nook's tonic, each "from below", the walker stuck under the
cellar hatch at about (4.5, -3.2, 6.5). The route ran (6.6, -2.7, 5.9) to (5.4, 0.3, 5.6): the climb link
`Climb_CellarHatch`. The same walk fails with the breach shut, on the unchanged first mesh, so this was already
in the game before both cellars are open; the smoke had never seen it, because opening every door opened the
breach and the swap killed the links. Cause: Map 0 has no zone layers, and `ClimbLink.spawn_all` put the links
of such a map on layer 1, the layer bots walk. Now they go on a climb layer (`climb_bit(1)`): in the director's
mask (every layer on a map without zones), outside a bot's. Maps with zone layers are untouched. Test 17.
What it changes in play on Map 0: a bot no longer plans a way through the hatch (either way: down it was a drop)
or up the watchtower's ladders; it takes the cellar stairs. If the lead does not want this here, dropping that
commit leaves the three smoke walks failing and nothing else.

### What a regeneration would also change (not committed, the lead's call)

The committed `map00.tscn` is not what its generator makes today, apart from this fix:

- **The Sten's lamp** (T-384, the barrel vault's north wall, at (18.93, -0.95, 0.69)): the committed scene has a
  light named `BuyLight_sten`; the generator makes an unnamed light there plus a drawn lamp fixture (a node under
  `Dressing/Lighting`, one more batch mesh `Batch_1064`, and more geometry in one existing batch).
- **The far approach lights** at x -1000 and -1040: their heights differ (36.53 to 36.63 m, 38.082 to 38.086 m).
- Every random resource id and node id (23,887 changed lines in all; 695 once the ids are levelled).

Neither is from this work: a regeneration with the generator as it was shows the same.

### What ran for follow-up 2

Once on the final code, headless, after merging `u29-lead` (6b1dafdf: T-392, T-393, T-394) into this branch as
the lead asked, and a class-cache pass:

| Run | Result |
|---|---|
| Script check | 1,343 scripts, 0 failed |
| GUT `-gselect=map00` | 8 scripts, 72 of 72 tests, 1,895 asserts |
| GUT `-gselect=test_u29_review_fixes` | 19 of 19 tests, 110 asserts (15, 16, 17 are new) |
| `probe_map00_bakes` | the "after" column above; 39 of 39 spawn paths on both meshes |
| `probe_shop_floors -- --map=map00 --only=AmmoBox_Airfield` | "path YES: this is the spot"; 7 walk tests, used 7 (2.0 to 13.0 s) |
| `run_smokes map00` | `smoke_map00` PASS (134 s), `smoke_map00_alive` PASS (75 s), `smoke_map00_cellar_bay` PASS (41 s), `smoke_map00_loop` PASS (57 s); 0 script errors |
| `smoke_shop_floors` | PASS, 383 s: 39 walk tests, used 35, excused 2, gave up far off 2 (follow-up 1's run: 40, used 37, excused 1, far off 2) |
| `smoke_bots_shop_m0` | PASS, 388 s, first run |
| `smoke_ladders` (for the climb-layer change: the dead on the watchtower's ladders) | PASS, 248 s, 0 failed |
| `smoke_flak_line` (T-394's, for the navmesh) | **FAIL, 1 check: "east: two points across it on the navmesh"**; see below |
| `smoke_flak_line_bots` (T-394's) | PASS, 90 s |

Before the merge, on this branch alone: `test_old_cellar` 6 of 6, `test_ladders_data` 7 of 7. Not rerun after it.

### T-394's flak smoke fails one check on the corrected mesh (its file, not touched)

`smoke_flak_line` opens every door, so it runs on the second navmesh. For each gun it puts a zombie and the
player 9 m either side of it and needs both points within 0.5 m of the navmesh. For the east gun at (54, -22)
they are not, on the first mesh or on the corrected second: (63, -22) is 3.8 m beyond the navmesh's edge and the
fallback pair's (54, -31) is 1.8 m beyond it. On the old second mesh both were on the stray navmesh outside the
fence, which is the only reason the check passed. The gun itself stands on navmesh on both meshes; the field's
edge is 5.2 m east and 7.2 m north of it. What must change is in `gravelight/tools_src/smoke_flak_line.gd`
`_zombie_round`: a shorter reach for that gun (about 5 m east-west fits), or the pair turned to where there is
ground. I did not edit it: it is T-394's. Its worker should also know that anything they measured with every
door open before this (ways of the dead, bot routes) was measured on the stray navmesh.

### Not done, and what could not be checked

- No match was played and no window opened: nobody watched a bot or a zombie walk through the breach or to the
  airfield with both cellars open.
- The spawn paths are navmesh queries with every layer open, not the director's own with its mask.
- Two walks of `smoke_shop_floors` still give up far off and the smoke tolerates them: the delivery bay's tonic
  from above (stuck at (40.0, 0, 13.3)) and the grounds' ammo box from below (stuck at (34.0, 0, 13.2)), both
  east of the Inn. Follow-up 1's run also had two; I did not keep which. Not looked into.
- `probe_map00_bakes` first printed "no path" for every spawn on one mesh in the merged run: it had asked its
  navigation maps before the server had built them. It now waits until both answer. The numbers above are from
  the run after that.
- The ammo-box distance cap was not added, as told.

## What ran

Each once on the final code unless a line says otherwise. Nothing failed and nothing was rerun for a failure.

| What | Result |
|---|---|
| Script check | 1329 scripts, 0 failed |
| `-gselect=test_u29_review_fixes` | 15 of 15 passed, 77 asserts (on the base: 0 of the 12 tests written first) |
| `-gselect=test_bot_brain` | 33 of 33 passed, 434 asserts |
| `-gselect=test_u28_bots` | 8 of 8 passed, 46 asserts |
| `-gselect=test_u28_gore` (T-386's gore and footprint tests) | 13 of 13 passed, 124 asserts |
| `-gselect=test_gore_fx` | 12 of 12 passed, 155 asserts |
| `smoke_bots_shop` | PASS, exit 0, 386 s, 0 script errors |
| `smoke_bots_shop_m0` | PASS, exit 0, 389 s, 0 script errors (the `bench` check passed first time) |
| `smoke_shop_floors` | PASS, exit 0, 384 s: 40 walk tests, used 37, excused 1, gave up far off 2 |
| `smoke_botmode` | PASS, exit 0, 70 s, 0 script errors |

- The four smokes also passed once before, on the Milestone 1 commit `2f3386d4` (399 s, 395 s, 404 s, 71 s).
- `test_bot_brain`, `test_u28_bots`, `test_u28_gore` and `test_gore_fx` ran on commit `5919f115`. After it only
  `probe_shop_floors.gd`, the two shell scripts and this note changed.
- Probes: `--walls` on seven maps (the table above), `--wallbuy` on Map 0 and Totenhafen with the old and the new
  slack, the judged run on no shop, the boot line under `--render-thread separate`.
- Every Godot log starts with three "Unicode parsing error ... Unexpected NUL character" lines, on the base too.
  They are not from this work and were not looked into.

## Not done, and what could not be checked

- **Item 3, the second option:** timing the errand by path length was not done (see the DECISIONS paragraph).
- **Item 1 on Map 0:** a purchase through a wall could not be shown on Map 0, not even with the old slack. The
  flaw in the rule is shown by the unit test and the survey, the purchase by Totenhafen. `--slack=0.6` on the fixed
  code is not the merge's code exactly: the shop's own body also counts, which only adds spots. The base's own
  code was run on Map 0 only.
- **Item 1, the probe:** the first version of `--wallbuy` opened the doors for every wall-buy before trying any.
  On Totenhafen that opened the cannery, the bot walked round and bought four guns from the front, and the probe
  called it "4 of 4 through the wall". That was wrong and is corrected: each wall-buy is now tried before the next
  one's doors are opened, and a purchase counts only when something stands between the bot and the use box. The
  numbers in this note are from the corrected probe. Fernflug A, B and D (2, 1 and 1 wall-buys within the path
  budget under the old slack) were not tried with `--wallbuy`.
- **Item 13:** the game was not started in a window. The probe called `boot_line()` under `--headless
  --render-thread separate`; the real start prints the line only when a display exists. The line cannot say
  "separate": it says the mode was set on the command line.
- **Items 4, 6, 7, 8, 9:** unit tests only; no frame was rendered, so nobody has looked at the stone look on the
  Inn's plaster, the alternating prints or a clean gun out of the Crucible.
- **Item 12:** only the lock's path was printed (Git Bash, and once under WSL's own shell); no render was started
  with it. `tools/u25_side_by_side.sh` line 9 also has a home path as its default output folder; it is not in the
  brief and was left.
- **Item 9:** the 20 m is the literal the sound already used (`400.0`, squared, in `remote_body.gd`), not a
  setting. A run with no camera (headless) lays no remote prints.
- **Item 6:** a landing or a slide with bloody boots lays no print either now. That is what the brief asked.
- "Kaltenbrunn's Crucible has no bot spot" stood here, not looked into. It has been looked into since: the
  follow-up section above.
- The full unit suite was not run (the lead's rule).

## What only the owner can do

- Start the game with Play.bat once and look at the top of the log: the `[GLSettings] ...` line should be there
  and the "Nonexistent 'int' constructor" error gone.
- Look at blood on a plain wall of the Inn (it should read as on stone, not as on dark boards) and at a
  teammate's prints in the snow (left, right, left).

## Wiki

- Squad bots and the bot-mode agent buy a wall gun or a tonic only from a spot that sees it. They no longer buy
  through the wall from the next room.
- A bot that runs out of time on the way to a shop tries again. It gives a shop up for a minute only when there
  is no spot on its floor, no way there, or it got stuck.
- A power-up one player takes no longer makes the squad forget another power-up of the same kind lying elsewhere.
- Footprints: teammates and bots leave left and right prints in the snow. Only steps leave prints, not going
  prone, landing or sliding. Other players more than 20 m from your view leave none on your screen.
- Blood: a plain wall on Map 0 shows blood as on stone. A gun put in the Crucible or traded at a wall comes back
  clean; the gun you keep in the other slot keeps its blood.

## Morning report lines

- The review's 12 findings and the start-up script error are all fixed, each with a test (15 of 15 pass).
- Bots no longer buy guns through walls. The old rule passed a spot behind a wall for 23 shops on 7 maps, the new
  one for 0. On Totenhafen a bot bought 2 of 4 wall guns that way with the old rule, 0 of 4 now.
- The red script error at every game start is gone; the settings line prints again.
- Follow-up: "Kaltenbrunn's Crucible has no bot spot" was the survey's mistake. The Core Vault is opened by the
  pylons, not by a door, and the survey had left it shut. With the vault open a bot walks up and uses the Crucible
  from five directions every time; from the south-east corner it wedges against the machine two times in three,
  which needs a navmesh block in Kaltenbrunn's generator (written out, not made).
- Map 0: once both cellars were open, the navmesh the map swaps to had no edge carve, so bot paths could leave
  through a spawn pocket and read "no way there" (found on the airfield ammo box). Fixed: that second navmesh is
  now the first one with the breach open and nothing else. It had 4,628 m2 of walkable land beyond the fence that
  the first does not have; now none. The airfield ammo box has its bot spot with every door open.
- Map 0's scene is not quite what its generator makes today, apart from this: the Sten's lamp and the far
  approach lights differ (see "Follow-up 2"). Not touched; the lead decides.
- Map 0: once both cellars were open, every navigation link on the map was dead: the dead could not climb the
  watchtower's ladders, and the airfield hung on the Inn only by the stray navmesh. Fixed (one line in
  `sealed_passage.gd`).
- Map 0: a bot's way up from the Old Cellar ran through the cellar hatch, which it cannot climb. Its ladders are
  off the bots' walk layer now (`climb_link.gd`, a commit of its own).
- T-394's `smoke_flak_line` fails one check on the corrected navmesh (the east gun's two test points are beyond
  the fence). The smoke must change, not the gun; its worker has the details in "Follow-up 2".

## Five settings to tweak first

1. `data/gravelight/ai/economy.json` `shop_reach.sight_slack_m` (0.25): how far from a shop's use box a sight ray
   may stop. Keep it under 0.42 (a 0.3 m wall plus the 0.12 m a wall-buy stands off it).
2. `data/gravelight/ai/economy.json` `shop_reach.give_up_s` (60): how long a shop stays given up.
3. `data/gravelight/ai/economy.json` `shop_reach.reach_tries` (3): path checks per shop before "no spot".
4. `data/gravelight/bots.json` `shopping.errand_timeout_s` (20): the errand's base time; a timeout no longer bans
   the shop, it only restarts the errand.
5. `data/gravelight/vfx.json` `surfaces.wall_default` (Map 0 "plaster", Kaltenbrunn and Totenhafen "stone"): the
   wall a mark lands on when the wall says nothing itself. For the prints: `gore.snow_prints.enabled` (true) and
   `gore.budget.snow_prints` (96).
