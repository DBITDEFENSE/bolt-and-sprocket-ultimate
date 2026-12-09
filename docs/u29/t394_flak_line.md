# T-394: the flak line (UPDATE 29, section 4)

Branch `u29-4-flak`, base `253583d5` (u29-lead), with `u29-lead` at `c4fc5ef5` merged in (T-391's bot fixes). The
owner's words: "add anti aircraft guns to buy that will shoot down blimp in first map. bots can buy these". The blimp
is the airship boss TOTENVOGEL on Map 0. Every Godot run was headless on the owner's PC; the frames came from WSL +
Xvfb under the shared render lock.

**Milestone 1** is commit `d9af2732` ("T-394: Milestone 1"): everything except the bots' buying. The bots' buying
was built after the lead's word that T-391 was merged, on top of the merge `2364b53c`.

**Round 2** came after the lead merged the branch (`692508c1`): five calls of the lead's, built and measured here.
They are the next section. Where a call changed something said further down, that place is rewritten and says so.

## Round 2: the lead's five calls

All five are the lead's decisions as lead (the owner was away). Commits: the work in progress `a1863de6` and
`b65877d1`, `u29-lead` merged in twice (`6b1dafdf` at `4cbf02d8`; `de8c3bb7`, Map 0's second navmesh rebaked, at
`b06b593d`), then the commit that carries this note. **Every number of the bots and of the walks below is from the
merged code, on the rebaked map**; what the rebake changed is the section after the five points.

**1. Three guns bring it down at any human count** (the owner asked for guns "that will shoot down blimp").
`gun.damage_follows_ship_hp` (true) in `flak_line.json`: a shell's damage is multiplied by the ship's own health
scale for the visit's human count relative to the one-human row (`FlakLine.damage_scale`: `TotenvogelRules.part_hp`
at that count over the same at one human: 1, 2.50, 3.33). The gun reads it when it looks for the ship, once a
second. `gun.damage` 10.5 stays the one-human number. Measured (`smoke_flak_line`: the simulation, no pilot, no
station manned):

| Guns crewed | 1 human | 2 humans | 3 humans |
|---|---|---|---|
| **all three** | **down in the air, 408 s** | **down in the air, 408 s** | **down in the air, 408 s** |
| two (airfield + east, the pair that comes closest) | lands, 614 s, gondola at 10 % | lands, 614 s, 10 % | lands, 614 s, 10 % |
| one (the airfield's, the single that comes closest) | lands, 771 s, 54 % | lands, 771 s, 54 % | lands, 771 s, 54 % |

The three-gun rows: phases 2 / 3 / 4 at 86 / 203 / 334 s, no part given out by a fail-safe, 16,538 / 41,344 /
55,125 damage. The columns agree to the second because the ship's health and the shell's damage scale by the same
factor and the simulation is seeded. With the key false the old picture is back (three guns leave the gondola at
45 % and 58 % at two and three humans).

**2. A bot buys before a station takes it.** One condition in `TotenvogelStation._seat_bot`:
`if BotFlak.keeps_from_seat(p): continue`. The question (`bot_flak.gd`) is true when the bot's errand is a flak
emplacement; and true when an emplacement is still unbought, the bot holds the price on top of its reserve, and its
own errand list's best purchase is a flak emplacement. That list already carries the reach, the stand, the 60 s
skip after a give-up and the squad's claim, so "nobody else on the way to that one" is the same claim the errand
itself needs. In every other case the bot is seated as before: all bought, cannot pay, cannot get there, gave it
up. Nothing else in the stations changed. The errand list is cached for a second per bot, so the question is a
dictionary read per free station per tick.

**3. The reach in the sky, the airfield's emplacement by the hangar, the three-bot run.**
- **The reach.** `bots.here_range_m` 160 to 600: the whole map. I kept the existing key instead of adding
  `sky_reach_m`: it already was the in-the-sky reach. `due_range_m` stays 90.
- **A spot near the jet's hangar passes, and the airfield's emplacement moved there: (-50, 14)**, the pocket between
  hangar 1's east wall and the field's edge fence, 23 m from the jet at (-72, 19) and 16 m north of the way from
  the field's gate to the hangar. `probe_flak_spots` on a 6 m grid within 62 m of the jet: 16 spots pass every rule.
  The others fail on an airfield set piece within 9 m (26 spots), the taxiway (19), the runway (12), a zombie spawn
  within 12 m (12), uneven ground (4), a solid in the footprint (2), no stand on the navmesh (1), or lie off the
  map, on or in a hangar, or out of reach on foot. Of the 16 this pocket has the least traffic of the dead (102 to
  125 sampled ways, 211 at the old spot in the same run) and a whole sky (0 of 85 rays blocked, the ship 213 to
  1,025 m away). At the spot: 110 m on foot from the players' spawn, 14.4 m from the nearest zombie spawn, 45 m from
  the runway, 23 m from the taxiway, 32 m from the free flak gun, 2.7 m clear of the nearest wall. A zombie sent
  across it comes round in 14 s side to side and 16 s front to back (longest stall 2.2 s), as at the other two.
  The table above is with the emplacement there. (The scan was run before the rebake, with every door open, so
  its counts of the dead's ways included the stray navmesh; the three final spots were measured again after it:
  see the section after the five points.)
- **The run** (`smoke_flak_line_bots_sky`: three bots with 6,000 Scrip each, the human buys nothing and mans
  nothing, nothing bought, then the siren; every door bought, so the map is on its breach-open navmesh): **all
  three emplacements crewed 4 s, 14 s and 16 s after the call** (Wren the Inn's, Deacon the east one, Peg the
  airfield's; each from the ground at its board, 4,000 paid, none stood still, none gave up). The stations then
  seated the three at 6 s, 18 s and 16 s: each after its own purchase, none before. **The ship's outcome in that
  run: down in the air 322 s after the siren** (phases 2 / 3 / 4 at 82 / 177 / 283 s), the three emplacements
  with a bot on the free flak gun and one on each searchlight. RESULT PASS, 349 s. (Before the rebake, with the
  first navmesh forced on: 4 s, 11 s and 16 s, down in the air at 321 s.)
- **The same from the taproom, the map's spawn: two of three**, and the reason is the map's, below
  (`smoke_flak_line_bots -- --from-spawn`, the airship due, on the rebaked map). The Inn's was crewed after 9 s,
  the east one after 14 s; the bot sent to the airfield's stood still on the well's ramp at (3.9, -3.9), gave the
  errand up ("stuck on the way", the shop rule's 60 s skip) and kept its 6,000. So the smoke's two squad scenes
  start on the lawn north of the Inn (0, -12), 13 m from the Inn's emplacement, 52 m from the airfield's, 59 m from
  the east one; `-- --from-spawn` starts in the taproom.

**What the walk to the airfield ran into (Map 0's own; nothing of it is changed here, the map was not
regenerated):**
- **The breach-open navmesh ran through the west fence; fixed by the rebake (T-391's follow-up 2, merged).** With
  both cellars open the map swaps `Navigation` for `NavigationBreachOpen`. On the old second mesh the shortest way
  from the grounds to the airfield crossed the fence line at (-20, 15.6) and ran through the trees and the
  firebreak's edge wall at (-33.7, 26.1) and (-43.3, 33.5); `BotLocomotion.cut_at_edge` rightly cut that path at
  the fence, so a bot had "no way there" to anything on the airfield once the breach was open (the first sky run:
  the bot gave up at (10.7, -2.6) after 4 s and was seated). Round 2's first runs therefore put the first mesh back
  on. On the rebaked map that is gone: the smoke walks on the mesh the map chooses and all three are crewed.
- **The well's ramp north of the Inn** (`WellStepsN`, x 2.0 to 4.9, z -4.65 to -2.15, down to 1.3 m, no kerb on
  its long sides). The baked navmesh joins the ramp to the ground beside it, and the shortest way from the yard's
  east gate west to the airfield's gate has a corner on it at (3, -4). A bot on that errand dropped 0.4 m onto the
  ramp at (2.4, -3.8), could not step up its side and gave up. The same kind of spot as the yard's east gate and
  the slab by the wreck (owner's section).

**4. The bot-mode agent.** The unit test `test_the_agents_plan_lets_the_flak_errand_through`: the errand is
offered when the airship is due and the agent is rich, with the stand; it passes `AgentPlan.filter`; it is not
offered one Scrip short, nor when the ship is neither here nor due, nor after a give-up (and is again once the skip
has run out), nor with no stand, nor when another bot holds the claim. And one run (`smoke_flak_line_bots_agent`:
bot mode on, no squad bots, the agent's own 6,000, the airship due, from the taproom): **the agent crewed the
Inn's 9 s after the start**, from the ground at its board, 4,000 paid, and then bought an M1 Garand and a perk
with the rest. RESULT PASS, 52 s.
The first run of that scene left the local AI setting on. Bot mode's planner then did what the game does: it
started `ollama serve` on the PC and loaded its small model, and the smoke's console process did not end until I
stopped that server (one process, started by my run 30 s into it; nothing else was touched). The smoke now turns
the setting off, as `smoke_botmode` does; the run above is the one after that.

**5. The ship's flak and a jet that is taking off.** `bosses/totenvogel.json` `attacks.flak`: `takeoff_grace_s`
20, `takeoff_grace_agl_m` 120 and `_doc_takeoff_grace`. The rule (`TotenvogelRules.taking_off`): a jet on the
ground, or within the time of leaving it while below the height, is still taking off. Every level. In
`TotenvogelAttacks`:
- the host notes each jet's state every tick. The local pilot's flight gives its phase, `agl` and `airborne_t`,
  three public members `JetFlight` already has: **no new getter on the jet, no jet file touched.** Another
  machine's jet is only its pilot's position on the host, so its height is taken over the open country
  (`JetHub.terrain_height`) or over its parked airframe, and within `takeoff_ground_agl_m` (4) it counts as on the
  ground;
- a turret whose tell runs out on a jet in the grace holds its shells and keeps the lamp on it (the tell again
  every 1.2 s, without the whine); past the grace it gives one whole tell with the whine and then fires, so the
  first shells come 1.2 to 2.4 s after the grace ends. A holding turret stays one of the level's active turrets;
- a jet on the ground gets no lamp (the local pilot's never did; another machine's now does not either), and a
  turret whose jet lands before its tell runs out lets it go.
Nothing else in the flak's numbers changed; the unit test pins damage, range, `first_after_s`, the cooldown and the
active count as they were.

`sortie_probe` (T-392's tool), one human's scaling, no bots, `--speed=4`; "before" is the same code with
`takeoff_grace_s` 0.

| Assisted, seed | Before | After: the first climb | After: the fight | Phases 2 / 3 / 4 at | Sorties | Jets lost | Landings | Passes | On target | Parts by fail-safe |
|---|---|---|---|---|---|---|---|---|---|---|
| 369 | shot down climbing, 27.6 s | 180 m up at 27 s, 88 of 100 health | air kill, 683 s after the siren | 152 / 391 / 641 s | 8 | 7 | 0 | 3 | 1.3 % | 11 of 16 |
| 370 | shot down climbing, 27.6 s | 180 m up at 27 s, 88 health | air kill, 689 s | 152 / 371 / 596 s | 7 | 6 | 0 | 5 | 1.7 % | 9 of 16 |
| 371 | shot down climbing, 27.6 s | 180 m up at 27 s, 88 health | air kill, 667 s | 149 / 368 / 616 s | 7 | 5 | 1 | 7 | 2.2 % | 9 of 16 |

- **The jet survives the first climb on all three seeds.** It takes 3 hits (12 health) between 120 m and 180 m,
  after the grace has ended.
- **The fight after it is ugly, and it is the flak.** The first sortie ends 25 s after the climb-out on every
  seed, shot down with six turrets alive and two firing at once. Sorties two to five last 23 to 73 s each. Over
  the three fights the pilot is without the jet it lost for 24 to 33 % of the time, is taking off for 27 to 32 % and on the way
  home for 18 to 24 %; on target 1.3 to 2.2 % (Easy: 3.4 to 4.1 %). Phase 1 ends on its own 150 s timer each time
  and 9 to 11 of the 16 parts are given out by fail-safes: the ship comes down mostly by itself. The pilot's own
  damage: 6,885 to 9,845 (Easy on seed 369: 18,525).
- **So: Assisted's 4.0 a hit is still too much for this pilot after the grace.** Numbers given, nothing changed,
  as the lead ordered. What limits the reading: the scripted pilot is written for Easy and never evades (T-392), so
  a person will do better than this, and no run says by how much.
- **Easy, seed 369:** before, an air kill 457 s after the siren (phases at 84 / 282 / 361 s); after, 384 s (85 /
  303 / 330 s). The take-off is the same to the tick (180 m up 21 s in, 100 health at 21 s and 31 s in both). From
  the first held salvo on the turrets' timing differs and with it the seeded fight, and it ends as another fight of
  the same kind: no jet lost and one landing in both, 10 passes against 11, both inside the 362 to 499 s T-392
  measured for single Easy fights. One seed cannot show "no change beyond the first seconds"; it shows the same
  take-off and a fight inside the usual spread.

**The navmesh cut and Map 0's two meshes.** The cut is applied to every navmesh region of the map, not only the
first: `FlakLine.cut_navmesh` walks every `NavigationRegion3D` child of the map root. On the rebaked map:
`Navigation` 4 polygons cut, `NavigationBreachOpen` 4, `NavigationAirfield` 2 (the same counts as before the
rebake), no polygon left over a ring in any of the three, 7.9 ms. `smoke_flak_line` checks that per region and
that both main meshes are in the count. Nothing had to be fixed in the cut.

## After the rebake: the lead's follow-up (a), (b), (c)

`u29-lead` at `de8c3bb7` is merged in (`b06b593d`): `NavigationBreachOpen` has no navmesh beyond the fence any
more, a shut passage's region leaves the navigation map, the climb links are off the bots' walk layer.

**(a) The failing check, "east: two points across it on the navmesh", and what it meant.** The check sends a
zombie across an emplacement, the player on the far side, to show that the dead come round the ring and do not
hang on it. It put both ends 9 m from the centre. For the east emplacement (54, -22), in the north-east corner of
its field, 9 m east and 9 m north are beyond the fence: the walk had been running on the stray navmesh out there.
So had the airfield's: 9 m towards the field's edge fence was stray navmesh too, and the "35 s for 18 m" this note
gave for it was a zombie coming from beyond that fence.
- What the check does now: across each emplacement **both ways** (side to side and front to back), each end 9 m
  from the centre or on the navmesh's edge where the ground ends sooner; an end nearer than 4.5 m (a metre outside
  the navmesh hole) or more than 1.5 m off the line is no crossing, and an emplacement needs at least one. The
  reach was not shortened for one gun: the ends are where the ground is.
- Measured on the rebaked map, breach-open mesh:

| Emplacement | Way | Ends from the centre | Time | Longest stall |
|---|---|---|---|---|
| airfield | side to side | 9.0 m and 5.4 m (the edge fence) | 14 s for 14 m | 2.2 s |
| airfield | front to back | 9.0 m and 8.3 m | 16 s for 17 m | 2.2 s |
| Inn | side to side | 9.0 m and 9.0 m | 16 s for 18 m | 2.4 s |
| Inn | front to back | 8.3 m and 9.0 m | 15 s for 17 m | 2.4 s |
| east | side to side | 9.0 m and 5.3 m (the east fence) | 14 s for 14 m | 2.5 s |
| east | front to back | 9.0 m and 7.3 m (the north fence) | 17 s for 16 m | 3.4 s |

  The stall counts the rise from the ground; the limit is 5 s. All twelve checks pass.
- **Can the dead pass the east emplacement on both sides? Yes.** The navmesh hole has a 3.45 m radius; the navmesh
  runs on to 5.3 m east and 7.3 m north of the centre, so there is 1.85 m of walkable ground between the ring and
  the navmesh's edge on the fence side and 3.85 m on the north (the navmesh's edge is already a body's radius
  inside the fence, which stands 2.7 m from the ring). Both crossings come round without a hang. **The spot does
  not need to move.** If more room on the fence side is ever wanted, two metres west (52, -22) would give it; that
  needs `probe_flak_spots -- --table` and both smokes again, and I did not do it because nothing measured asks for
  it.

**(b) What was measured with every door open, measured again on the merged code.**
- `probe_flak_spots -- --table`, the three spots: **no spot and no stand point changed.** Stand 0.75 m off the
  navmesh's edge at the airfield's and 0.85 m at the other two, as before; the walk from the players' spawn 110 m,
  39 m and 54 m, as before; flat ground, clear footprint, sky (0 of 85 rays blocked), the distances to the routes,
  spawns, runway, taxiway and walls: all the same. One number changed: the count of the dead's sampled ways that
  cross each spot, because the ways no longer run over the stray navmesh: 2,941 ways in all (3,045 before); 856
  cross the airfield's pocket (1,119 before), 0 the Inn's (6), 12 the east one (20). The airfield's pocket is on the
  dead's way between the field and the grounds; they come round it (the table above).
- `probe_flak_walk`, the three emplacements, offsets 0 and 0.8 m (the probe now pulls an end that lies up to 5 m
  beyond the navmesh onto its edge and says so; before, it skipped such a walk, and before the rebake it never had
  to): the Inn's 15.0 to 16.6 s, longest stall 2.6 s (its two front-to-back ends are 0.8 and 1.3 m beyond the
  navmesh at the north fence); the east one 13.2 to 15.5 s, longest stall 2.5 s (ends pulled 3.8 m east and 1.8 m
  north, the lead's two numbers); the airfield's 13.0 to 16.9 s, longest stall
  3.0 s (ends pulled 3.6 m at the edge fence and 0.7 m). No walk was recycled as stuck. On open ground beside the
  east one the same walk takes 16.6 s.
- **The bots' walks.** From the lawn, on the breach-open mesh the map chooses: all three crewed when the airship
  is due (4 s, 12 s, 16 s) and when it is in the sky (4 s, 14 s, 16 s), nobody stuck, nobody gave up. That is the
  change: before the rebake no bot had a way to the airfield on that mesh. From the taproom: two of three, the
  third on the well's ramp, on either mesh: the rebake does not touch the ramp. The bot-mode agent, from the
  taproom: the Inn's after 9 s.

**(c) On the merged code, each once:** `smoke_flak_line` RESULT PASS (251 s); `smoke_flak_line_bots` RESULT PASS
(59 s), its sky scene RESULT PASS (349 s), its agent scene RESULT PASS (52 s); **`smoke_totenvogel`: RESULT FAIL,
1 check of its own, "the pilot never flew into it (1 crashes)"** (596 s). That is the next section.

## `smoke_totenvogel` fails with the take-off grace on (not fixed)

The airship's own acceptance smoke (no argument: one pilot on Easy, the smoke's own scripted pilot, seed 369) was
run three times on round 2's code:

| Code | Grace | Result | The fight | The crash |
|---|---|---|---|---|
| before the rebake merge | on (20 s) | **FAIL, 1 check** | air kill, 529 s, 5 sorties, 3 landings, 7 passes | sortie 2, 17 s after its climb-out, state "extend" after its first pass: 0 m from the hull, 99 health |
| merged | on (20 s) | **FAIL, 1 check** | air kill, 527 s, 5 sorties, 3 landings, 8 passes | sortie 2, turning for home with 87 health, 5 s after "rearm: to the strip", its target on the ship 660 m away 7 s before |
| merged | **off** (`takeoff_grace_s` 0, the key put back after) | PASS, 0 failed | air kill, 496 s, 4 sorties, 3 landings, 7 passes | none |

Every other check of the smoke passes in all three (the air kill, the time, the landings but one). With the three
emplacements crewed (`-- --flak-line=3`, grace on, before the merge) it passes: 205 s, 2 sorties, no crash. T-392's
note has it passing on its code, which has no grace (563 s). In round 1 it passed here (596 s).

What I can say, and what I cannot:
- Both failures are the smoke's own pilot flying the jet into the ship's hull: once in its extension after a pass,
  once in its turn for home. The jet was not shot down (99 and 87 health a moment before) and no shell is involved
  at that moment. The grace's code does not move the ship or the jet.
- The grace changes which shells are fired in the first seconds, so the seeded fight takes another course from the
  first held salvo on (the same was seen with `sortie_probe` on Easy: 384 s against 457 s). The three fights above
  are three different fights. On Easy the jet also comes out of each take-off with a few more health (98 against
  95 a minute in), so it flies more passes before it goes home hurt.
- **I cannot say from three runs whether the grace makes this pilot fly into the hull more often, or whether the
  seeded fight was a lucky course and any change to the flak's timing lays the pilot's weakness open.** Two fails
  with it and one pass without is what there is.
- Not fixed, on purpose. The pilot is the smoke's (`smoke_totenvogel.gd`, T-369 and T-392's ground), the rule is
  the lead's order, and changing the seed or the check until it is green would say nothing. For the lead to
  decide: keep the grace and have the smoke's pilot keep clear of the hull in its extension and its turn for home
  (the flying side), or take the grace back.


## The smoke's pilot and the hull: the lead's follow-up (the smoke still fails; stopped as ordered)

The lead's call: the grace stays, the smoke's pilot learns to keep clear of the hull. `u29-lead` `a8cba1a4` merged
in first. Only `gravelight/tools_src/smoke_totenvogel.gd` changed (`sortie_probe.gd` extends it, so its pilot has
the same change). The check "the pilot never flew into it", the seed, the grace, the ship's rules and the jet's
files are untouched.

**Which code was steering in the two crashes of round 2.**
- The one on the way home (merged code, t=287): `_rearm`'s first loop, `pilot.to_point(entry, 90, 72)`, straight
  at the strip's entry. That loop had no hull rule at all. The log had "rearm at t=282", three "home" lines and
  the jet gone at t=287 with 87 health.
- The one in the extension (t=162): the line said state "extend", 0 m from the hull. In that state the fight's
  steering already asked the hull rule first ("whatever the state"), so that crash happened with the rule in
  force. Which piece had the stick in the last second the old line did not say, and I had deleted those two logs
  with my scratch before this order came: my doing. The second plain run below is the same event with the full
  line.

**What changed in the smoke.**
- The end-of-flight line now names the piece of code that was steering and gives the hull's clearance over the
  last 4 s, as it was and as the course had it 3 s ahead; a flight that ends on the way home gets the line too.
  The fight's summary gives the least clearance of the whole fight and how long the hull rule had the stick.
- The hull rule is one function (`_hull_way_out`), asked in the fight's steering (now with no target too) and
  on the way home until the auto-land has the jet. When the course comes inside 40 m within 3 s, eight ways
  across the course are tried and the one that keeps the most clearance is flown (over the hull other things
  equal, never down below 150 m, no change of mind without a reason), and the extension that follows goes on the
  same way, over or under. Before, the way out was "outward from the hull at the course's closest point, and up".

**The runs** (merged code, grace on, no argument unless said; each once):

| Run | Result | The fight | What ended a flight |
|---|---|---|---|
| instruments only, no steering change | FAIL, 2 other checks | landed, 765 s (12.8 min), 6 sorties, 5 landings, **no crash**, 5 passes | nothing: the pilot was home rearming for most of the fall, came back for 31 s of it and the gondola lived |
| plain run 1, with the change | **FAIL, 1 check** (1 crash) | air kill, 555 s, 5 sorties, 3 landings, 8 passes; least clearance from the hull 40 m | **the auto-land**, not the hull (below) |
| plain run 2, with the change | **FAIL, 1 check** (1 crash) | air kill, 518 s, 5 sorties, 3 landings, 8 passes | **the hull, with the hull rule steering** (below) |
| `-- --flak-line=3`, with the change | **FAIL, 1 check** (1 crash); it passed before the change | air kill, 211 s, 2 sorties, 1 landing, 3 passes; least clearance from the hull 52 m | **the auto-land** again (below) |
| `smoke_totenvogel_online`, with the change | PASS, 93 s | | |

Plain run 1, the end-of-flight line: "t=501 on the way home: hp 100, 330 m from the hull, agl 0, v 38, bailed
false; steering: home: the auto-land; the hull's clearance now/3 s ahead, every 0.5 s: 220/220 237/237 254/254
269/269 284/284 298/298 313/313 327/327". On that way home the hull rule took the stick once and the jet passed
40 m over the ship (the kind of course the t=287 crash was on). It then reached the strip's entry after 12 s
instead of the usual 40, turned short, and the pilot pressed the auto-land 393 m from the threshold at 108 m up and
80 m/s (the other landings: 640 to 710 m out, 80 to 87 m up; the pilot's own limits are 350 m and 110 m, and the
auto-land's cone said yes). The auto-land was still 41 m up over the strip's middle and came down some 230 m
beyond it, still sinking 7 m/s; the jet was lost at the touchdown. That is the auto-land taking an approach it cannot fly (its glide is 4
degrees; this needed 15), the long landing that is already an open item; it is the jet's, not the hull's.

The three-gun run, the end-of-flight line: "t=201 on the way home: hp 99, 555 m from the hull, agl 0, v 40, bailed
false; steering: home: the auto-land; ... 449/449 ... 548/548". The same landing: the way home began 270 m up
and already east of the strip, the pilot pressed the auto-land 404 m out at 106 m up and 79 m/s, the jet was 43 m
up over the strip's middle and was lost at the touchdown beyond it.

Plain run 2, the end-of-flight line: "t=184 state extend: hp 100, 1 m from the hull, agl 308, v 83, bailed false;
steering: the hull rule (a course into the hull inside 3 s); the hull's clearance now/3 s ahead, every 0.5 s:
322/86 282/48 242/15 202/5 161/-1 120/-4 78/-3 37/-1". Sortie 2, 19 s after its climb-out, no pass flown yet,
target Engine_2, the ship 620 m away 9 s before: the pilot went from "setup" straight into an attack run from
where the take-off left it, climbing at the hull from below (209 m to 308 m up), closing at 80 m/s the whole
way. The rule took the stick 242 m out, 3 s before the hull, and held it to the end; the course never came off
the hull. **So the cause is not a path without the rule: with 3 s of warning the Easy jet does not get off a
head-on course at the hull's side, whichever way it is told to turn.** The t=162 crash of round 2 has the same
marks (sortie 2, 17 s after the climb-out, Engine_2, climbing from 198 m to 298 m, state "extend").

**Where this stands, and what I did not do.** Two plain runs, two fails, so I stopped as ordered and did not
change the pilot again. **The change is not a fix and may not be an improvement:** all three runs with it lost a
jet, two of them to the auto-land from a short, high line-up, which none of the six runs before it showed (the
pilot's limits for pressing it are unchanged; whether the new way out leaves the jet high and near the field more
often, or it is chance, three runs do not say). The work is therefore two commits: the instruments alone (no
steering change; exactly what the first run in the table ran) and the rule's change on top, to take or leave. What the two lines say would be needed is not a rule on another path: (1) the pilot must
not start an attack run head-on from the take-off's end when the ship is that close (it skips its own setup
point there), or must read its course further ahead than 3 s; (2) the pilot's limits for pressing the auto-land
are wider than what the auto-land can fly. Neither is proven by a run. Also seen: **the smoke is not the same
fight every time** (the same game code, two runs: 3 and 2 flak hits a minute in, different sorties from there),
in spite of its seed; five plain runs with the grace on gave four kinds of failure (the hull from the take-off
twice, once before this change and once after; the hull on the way home once, before it; the auto-land once; a
fight that ran out of time once) and no pass; the one run with the grace off passed. Whether the grace is why sortie 2 so often goes straight at the hull
(without it that climb-out is under fire and the pilot weaves off its line at every lamp) I could not show.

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
- **Airfield, (-50, 14)** (round 2, the lead's call; the probe's numbers are in round 2, point 3): the pocket
  between hangar 1's east wall and the field's edge fence, 23 m from the jet. In round 1 it stood at (-211, 14), the
  north edge of the field 150 m west of the hangars: open sky and the least traffic, but a long detour for a pilot
  and out of the bots' reach from the Inn.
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
after 613 to 616 s with the gondola at 10 to 11 % ("It will be close" is the Tower's word for it); **one gun does
not**: it lands after 771 to 774 s with the gondola at 54 to 56 %. With no gun it lands at 819 s by its
fail-safes. **At two and three humans (round 2):** the shells' damage follows the ship's health scale, so three
guns bring it down in 408 s at any count, two still let it land and one does not come close (round 2, point 1).
In round 1 the damage did not scale and three guns left the gondola at 45 % and 58 %.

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
  `per_bot` does not count. Within `due_range_m` 90 of the bot when due; with the ship in the sky `here_range_m`
  600, the whole map (round 2).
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
- **The airship's stations and the bots (round 2).** The free flak gun and the two searchlights each seat the
  nearest squad bot 5 s into a visit, from anywhere on the map, and hold its body at the seat
  (`TotenvogelStation._seat_bot`). In round 1 that took all three bots before any could buy. Now a station passes
  over a bot that is on a flak errand or could start one (`BotFlak.keeps_from_seat`, round 2, point 2): the bots
  crew the emplacements first and are seated after. A seated bot is offered no emplacement.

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
- Round 2: `gravelight/enemies/totenvogel/totenvogel_station.gd` (the one condition in `_seat_bot` and its doc
  line); `totenvogel_attacks.gd`, `totenvogel_rules.gd` and `data/gravelight/bosses/totenvogel.json` (the take-off
  grace). No jet file.

## The numbers

**The times** (`smoke_flak_line`: the airship and the emplacements at the table's spots stepped at 60 Hz, seeded;
one human's scaling, no pilot, nobody on the free gun or the lights. That is the game itself then: an unmanned
station does nothing. On Map 0 the same three guns had done 2,163 damage after 60 s against 2,174 in the
simulation.) Times are from the visit's start; the siren is 0.5 s in.

| Guns crewed | Humans | Outcome | Time | Phases 2 / 3 / 4 at | Gondola left |
|---|---|---|---|---|---|
| none | 1 | lands (fail-safes) | 819 s | 159 / 399 / 699 s | 100 % |
| **all three** | 1 | **down in the air** | **408 s** | 86 / 203 / 334 s | 0 |
| Inn + east | 1 | lands | 613 s | 126 / 300 / 493 s | 11 % |
| airfield + east | 1 | lands | 614 s | 129 / 302 / 494 s | 10 % |
| airfield + Inn | 1 | lands | 616 s | 127 / 303 / 496 s | 11 % |
| airfield | 1 | lands | 771 s | 156 / 376 / 651 s | 54 % |
| Inn | 1 | lands | 774 s | 159 / 379 / 654 s | 55 % |
| east | 1 | lands | 774 s | 159 / 379 / 654 s | 56 % |
| **all three** | 2 | **down in the air** | **408 s** | 86 / 203 / 334 s | 0 |
| airfield + east | 2 | lands | 614 s | 129 / 302 / 494 s | 10 % |
| airfield | 2 | lands | 771 s | 156 / 376 / 651 s | 54 % |
| **all three** | 3 | **down in the air** | **408 s** | 86 / 203 / 334 s | 0 |
| airfield + east | 3 | lands | 614 s | 129 / 302 / 494 s | 10 % |
| airfield | 3 | lands | 771 s | 156 / 376 / 651 s | 54 % |

This is round 2's table: the airfield's emplacement at (-50, 14) and the shells' damage following the ship's health
scale (x2.50 at two humans, x3.33 at three). Three guns, one human: 16,538 damage from 1,640 shells, 1,575 of them
bursting on a part; 41,344 and 55,125 at two and three humans. One gun leaves 10 or 11 parts to the fail-safes.
(Round 1, the airfield's at (-211, 14), no scaling: three guns 408 s at one human, the pairs 613 to 621 s, the
singles 743 to 774 s; at two and three humans three guns let it land at 723 s and 749 s with 45 % and 58 % left.)

- **Three guns and the scripted Easy pilot** (`smoke_totenvogel -- --flak-line=3`, one pilot and two bots as the
  airship's own acceptance run): RESULT PASS; the fight took **219 s**, an air kill, phases at 36, 112 and 176 s,
  no part given out by a fail-safe; the emplacements did 9,809 of the damage; the smoke's own line: "3 players for
  the horde, 1 human(s) for the ship's health (a turret 720)". The pilot alone took 434 s in UPDATE 27's note.
  (Round 1's run. Round 2's, with the airfield's emplacement moved and the take-off grace: an air kill 205 s
  after the siren, phases 2 / 3 / 4 at 36 / 115 / 175 s, 2 sorties, 1 landing, no crash; the emplacements did
  11,444 of the damage, the pilot 14,115.)

**The dead and the ring** (`smoke_flak_line`, Map 0): a zombie raised 9 m on one side of each emplacement with the
player on the other, with the navmesh cut: it comes round and reaches the player in 14 to 17 s at each of the
three, both ways across (the table in "After the rebake", (a)); longest stall 2.2 to 3.4 s. The stall counts the rise from the ground. Before the cut
the same run stalled 13.8 s at the airfield's first spot and 11.6 s at the Inn and failed the smoke. `probe_flak_walk` at the
Inn, a zombie sent across the ring at 0, 0.5 and 1.5 m off its middle: before the cut 33.2 s with a 9.3 s stall,
recycled as stuck, 18.4 s; after it 17.5 s, 16.7 s and 16.3 s (open ground 14.3 s), none recycled.

**Buying on Map 0** (`smoke_flak_line`, through the real held Use and `Player._probe_interactable`): found from its
stand; 4,000 charged once (4,500 to 500); the flag set; the Tower's line once; 500 Scrip refused with nothing taken;
two crew, the gun and the lamp shown, the tarpaulin gone.

**The bots** (`smoke_flak_line_bots` and its two other scenes: Map 0, a god-mode human who buys nothing, 6,000
Scrip each, every door open, a held break; the merged code's runs, the squad on the lawn north of the Inn (round 2,
point 3, for why), on the breach-open navmesh the map chooses):
- **The airship due** (`smoke_flak_line_bots`: round 12, its next visit round 14; 13 m from the Inn's emplacement,
  52 m from the airfield's, 59 m from the east one): Wren crewed the Inn's 4 s after the start, Deacon the east one
  after 12 s, Peg the airfield's after 16 s, each from the ground at its board (4.2 to 4.8 m from the middle, 1.3 to
  1.7 m from the board, 4,000 paid). **All three crewed in 16 s.** No bot bought two, none stood still on the way
  (the smoke's limit: 12 s within 0.8 m), none gave an emplacement up. RESULT PASS. In round 1, from the taproom
  and with the airfield's at its first spot 224 m away, two were crewed in 14 s and nobody went for the third.
- **The airship in the sky** (`smoke_flak_line_bots_sky`): round 2, point 3.
- **The bot-mode agent** (`smoke_flak_line_bots_agent`): round 2, point 4.
- Round 1's failures are why two things exist: two bots spent their Scrip on a BAR and its magazine on the way
  (hence `holds_back`), and the bot sent to the east emplacement's first spot gave up "stuck on the way" at
  (34.0, 13.1) by the wreck (hence that move).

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
**The airfield's emplacement at its new spot** (round 2; `morning/screenshots/u29/flak_line/airfield/`, five
frames, one WSL render of six and a half minutes under the shared lock, on the merged code):
- `8_bought_day_place.png`, from over hangar 1's roof: the hangar's corner and its open door leaf in front, the
  ring of bags with its lamp post just behind that corner at the tree line, the field's gate and the track to the
  right. It shows where it stands: a few steps from the hangar's door, against the trees.
- `3_bought_day_side.png`: the one that shows the model there: the ring, a crewman at the gun, the twin barrels up,
  the lamp lit, the crates, tall firs and a birch close behind it.
- `1_unbought_day.png`, `2_bought_day.png`: the tarpaulin dome and the bought gun from 9 m, against the light like
  the Inn's: silhouettes in front of the firs.
- `8b_bought_day_place_other.png` is no use: the tool's second camera spot is inside a fir and the frame is
  branches. Left as it is; the other four show the place.
The firs stand close behind it. The probe's sky rays (0 of 85 blocked) and the three-gun runs say they do not hide
the ship from it; no frame shows it firing there.

What the frames cannot show: the tracers and bursts in motion, and how the barrels look while they turn. Two things
the stills do show and I left: the two front views are backlit (the camera's side, not the model's), and at night
the gun itself is dark.

## Not done

- **The command wheel has no "crew the flak" order.** The wheel's orders are a fixed set with their own lines and
  radial entries; a new one is not small. A mark does the job (BUY THIS on the emplacement).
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
- **`smoke_totenvogel` fails with the take-off grace on** (one check: its own pilot loses a jet once in the
  fight, to the hull or to the auto-land) and passed with it off. Not fixed, also not by the pilot's change of the
  follow-up: see the two sections on it.
- **Assisted's flak after the take-off grace** is as it was (4.0 a hit, two turrets at once): the scripted pilot
  loses five to seven jets a fight (round 2, point 5). Numbers given to the lead, nothing changed.
- **From the taproom the bots crew two of three**, not three: the walk west ends on the well's ramp (round 2,
  point 3).
- Not wanted in round 2 and not done: demons as targets, a command-wheel order, minimap bake rows, crew animation.
- The crew are two standing figures posed once. They do not animate.
- **Map 0's steps and the well's ramp** (DECISIONS 2; round 2, point 3) are as they were: the map was not
  regenerated here. (The breach-open navmesh was rebaked by another worker and is merged in.)

## Checked headless only

- A client's own view: through the flags and `net_bought` in the unit test. No two-process online run buys an
  emplacement (`smoke_totenvogel_online` runs the visit with the flak line on the map, nothing bought).
- A mark order on an emplacement: the classification, the route and the refusals in the unit test; no run sends a
  bot by a mark.
- The bot-mode agent: the unit test and one run in which it buys the Inn's (round 2, point 4).
- The take-off grace for another machine's jet (the host reading a client pilot's position): the unit test with a
  stand-in follower only; `smoke_totenvogel_online` has no client pilot taking off. The local pilot's is measured
  by `sortie_probe`.
- The seat rule with a human on a station, and with fewer than three bots: not run (the one sky run has three bots
  and no human on a station).
- What the unit test pins of the bots' part: the rule's pure halves (`due`, `wants`, the value and the range), the
  purchase's metrics category, the mark's classification, route and refusals, and the shop rule's needs (the solid
  is the shop's child, the first stand lies outside the navmesh hole and within reach of the board), and since
  round 2 the errand's offer (`offer`) with a stand-in brain. The saving (`holds_back`), the in-the-sky override
  (`urgent`) and the stations' question (`keeps_from_seat`: only its "not a squad bot" case and the one line in
  `_seat_bot` are pinned) need a live squad and are exercised by the bots' smoke only.
- Sound: no headless run plays it.
- The look in motion: stills only.

## What only the owner can do

- **Look at it in a window.** The launcher button "Airship — the flak line bought" (the Update 27 column) puts you by
  the Inn's emplacement with all three crewed and the airship called. Things only eyes can judge: whether the
  tracers and bursts read against the night sky at game speed, whether the gun's sound three times over is too
  much, whether 4,000 feels right.
- **As found, Map 0's ground where the baked navmesh says "level" and a bot's body says no** (the lead is putting
  these on the launcher's Upcoming list):
  - the 0.48 m dip at the yard's east gate (x 24 to 26, z -1) and the 0.24 m slab by the C-47 wreck (x 34.5,
    z 13): a bot gave an errand up there twice;
  - the well's ramp north of the Inn (x 2.0 to 4.9, z -4.65 to -2.15, down to 1.3 m, open on its long sides): the
    way from the yard's east gate west to the airfield has a corner on it, and a bot on an errand stood still on it
    at (2.4, -3.8);
- **Decide Assisted's flak** (round 2, point 5): 4.0 a hit with two turrets at once shoots the scripted pilot down
  25 s after its first climb on every seed.
- **Whether the price should scale** with the human count now that the damage does: it does not.
- **A probe with bot mode on must turn the local AI setting off.** With `bot_local_ai` on, bot mode starts
  `ollama serve` on the PC and loads its model, as the game is meant to; a headless probe that leaves the setting
  on does the same and its console does not end (what I ran into in round 2). `GLSettings.values["bot_local_ai"] =
  false` first, as `smoke_botmode` and now `smoke_flak_line_bots` do.
- **Hear it.** The fire sound is the ship's own flak sample at -3 dB per shell.

## Wiki

**Flak emplacements (Map 0, the Crossroads).** Three flak emplacements can be crewed for 4,000 Scrip each: on the
airfield beside hangar 1 (between the hangar and the field's fence, on the way from the gate to the jet), on the
Inn's north lawn, and in the north corner of the east field. Hold Use at the price
board in the gap of the sandbag ring. No power is needed and they can be bought from the first round. A crewed
emplacement stays for the whole match and fires by itself on the airship Totenvogel every time it comes: first its
flak turrets, then its engines, then the gas cells, then the gondola. Parts held in a searchlight's beam are taken
first and take more damage. One gun hurts the airship but will not bring it down. Two make it close. With all three crewed the airship comes
down in the air in under seven minutes with no help from the jet, with one, two or three players (the shells hit
harder the more players the airship's health counts). The squad's bots crew them too, with their own Scrip: in the
two rounds before the airship is due, and when it is in the sky before they go to its searchlights and the flak
gun; a Buy mark on an emplacement sends one. In bot mode your own character buys one the same way. The airship's
turrets do not fire on a jet that is still taking off: on the ground, or in its first 20 seconds in the air while
it is below 120 m. The emplacements do not fire on demons
or on the dead. They are marked on the map. An emplacement cannot be sold back.

## Morning report lines

- Map 0 has three flak emplacements to buy (4,000 Scrip each: beside hangar 1 on the airfield, the Inn's north
  lawn, the east field's north corner). A bought one has its own crew and fires on the airship by itself, every
  visit, for the rest of the match.
- All three crewed bring the airship down in the air with no pilot in 408 s, with one, two or three players (two
  let it land with the gondola at about 10 %, one does not come close).
- The squad's bots buy them with their own Scrip: all three within 16 s in the tests, both when the airship is due
  and when it is already in the sky; the airship's own gun and searchlights take a bot only after that. The bot-mode
  agent buys one too.
- The airship's turrets now hold their fire on a jet that is taking off (on the ground, or 20 s and 120 m). On
  Assisted the scripted pilot now gets into the fight instead of dying on the climb, and is then shot down five to
  seven times in it: the Assisted flak itself is left for the owner to decide.
- Red, not fixed: the airship's own test (`smoke_totenvogel`) fails one check with that rule on: its scripted
  pilot flies into the hull once in the fight (two runs of two); with the rule off it passes. The lead decides.
- Found, not fixed (the map's): a bot on its way west from the taproom stands still on the well's ramp north of
  the Inn and gives its errand up; from there two emplacements of three get a crew. (Found and since fixed by the
  rebake: with the cellar breach open the bots' navmesh ran through the west fence.)

## The five settings to tweak first

All in `data/gravelight/flak_line.json`:
1. `price` (4000): the Scrip for one emplacement.
2. `gun.damage` (10.5): a shell's damage at one human. It moves every time in the table at once; 3 guns x 14.2 a
   second now. `gun.damage_follows_ship_hp` (true) scales it with the ship's health at two and three humans.
3. `gun.salvo_gap_s` (2.6): the pause between salvos; the other way to change the rate, and how busy it looks.
4. `bots.due_rounds` (2) and `bots.reserve` (500): how early the bots buy and what they keep; `bots.here_range_m`
   (600) how far they go for one with the ship in the sky.
5. `emplacements[].pos` and `front_deg`: where each one stands and which way its opening faces (run
   `probe_flak_spots -- --table` and `smoke_flak_line_bots` after moving one).
And in `data/gravelight/bosses/totenvogel.json`, `attacks.flak`: `takeoff_grace_s` (20) and `takeoff_grace_agl_m`
(120), the ship's turrets' hold on a jet taking off.

## Cost per frame

Headless, `Time.get_ticks_usec`, on Map 0 (`smoke_flak_line`): a gun's tick is 2.5 us with no ship and 42 us
while it tracks and fires with tracers, bursts and the flash on; three firing guns 0.13 ms a frame. An unbought emplacement does not tick at all
(its physics process is off until it is bought). Nothing is allocated per shot: shells are slots in packed arrays,
one tracer mesh per slot, eight burst quads per gun. The gun looks for a ship through the `totenvogel` group once a
second and picks its target twice a second (16 parts). The navmesh cut costs 7 to 18 ms once at map load and
nothing after. The sandbag ring is one MultiMesh; the small parts are not drawn past 170 m, the ring, the gun and
the tarpaulin to 900 m. The bought work lamp is one shadowless spot light that fades out between 90 and 120 m. The
bots' rule adds nothing per frame: it is asked in the errand list (once a second per bot at most) and, with the ship
in the sky, three cheap questions per think before that list. Round 2: the stations' question is a read of that
cached list per candidate bot per free station per tick; the damage scale is read once a second with the ship;
the take-off grace is one pass over the jets in the air per tick on the host (at most four), three dictionary
writes each, and nothing is allocated.

## What ran

**Round 2**, headless on the PC. On the merged code (`u29-lead` `de8c3bb7` in, the rebaked map), each once:
- script check: 1,343 scripts, 0 failed.
- `test_u29_flak_line`: 21/21 passed (14 in round 1; seven new: the damage scale, the agent's plan, the reach in
  the sky, the station's question, the take-off rule, the turrets' hold, the host's reading of another machine's
  jet).
- `smoke_flak_line` (fourteen simulations and the Map 0 part): RESULT PASS, 0 failed, 251 s.
- `smoke_flak_line_bots` (the airship due): RESULT PASS, 0 failed, 59 s. `smoke_flak_line_bots_sky`: RESULT PASS,
  0 failed, 349 s. `smoke_flak_line_bots_agent`: RESULT PASS, 0 failed, 52 s (no local AI started).
- **`smoke_totenvogel` (no argument): RESULT FAIL, 1 check** ("the pilot never flew into it (1 crashes)"), 596 s.
  Then once more with `takeoff_grace_s` 0 to see whether the grace is in it: RESULT PASS, 567 s. See the section
  on it.
- `probe_flak_spots -- --table`; `probe_flak_walk` for each of the three emplacements (88 to 101 s each).
- `smoke_flak_line_bots -- --from-spawn` (the taproom start, to see the walk on the rebaked map): RESULT FAIL, 1
  check, "no bot gave an emplacement up": the well's ramp. That start is not the smoke's default because of it.

Before that merge, on the same game code (the merge brought the map, `sealed_passage.gd`, `climb_link.gd` and
docs), each once and not run again after it:
- `test_u27_totenvogel`: 27/27 (the ship's own, because its attacks changed).
- `smoke_totenvogel -- --flak-line=3`: RESULT PASS, 0 failed, 272 s.
- `smoke_totenvogel_online`: RESULT PASS, 80 s.
- `smoke_totenvogel` (no argument): RESULT FAIL, the same one check, 604 s.
- `sortie_probe`, `--speed=4`: Assisted on seeds 369, 370 and 371 and Easy on 369, each with the grace off and on
  (eight runs; the numbers are in round 2, point 5). The probe's own RESULT is the airship smoke's judgement of an
  Easy fight and says FAIL on every Assisted run; it is a measurement here, not a check.
- `probe_flak_spots`: the hangar scan.
- The frames: one WSL render of the airfield's emplacement, five frames, 6.5 min, under the shared lock (waited
  some 16 minutes for it behind other workers), on the merged code. Four of the five are usable (the frames
  section).

After the last runs only comments changed (the measured distances in `smoke_flak_line.gd`'s comment) and this note.

Runs on the way that failed, and what each one was:
- the sky scene's first run: a station seated the bot sent to the airfield's emplacement after 4 s. The bot had
  "no way there": the old breach-open navmesh (round 2, point 3);
- its second run, on the first navmesh: that bot stood still on the well's ramp and gave up; two of three crewed;
- its third run, from the lawn: all three crewed, but the smoke stopped at 240 s instead of waiting for the ship
  (it counted the third purchase a moment too early); fixed;
- the agent scene's first run passed but left the PC's local AI server running (round 2, point 4).
No full suite was run. Not run again in round 2: `smoke_map00` and its three siblings, `smoke_bots_shop_m0`,
`smoke_botmode`, `smoke_launcher`, `test_bot_brain`, `test_mark_orders`, `test_bot_metrics`, the launcher mode's
probe (all passed in round 1; round 2 changed one emplacement's spot, one line of the stations and the ship's
flak, none of which they look at).

**Round 1** (on that round's code): script check 1,339 / 0; `test_u29_flak_line` 14/14; `test_u27_totenvogel`
27/27, `test_bot_brain` 33/33, `test_mark_orders` 29/29, `test_bot_metrics` 13/13; `smoke_flak_line` PASS (205 s);
`smoke_flak_line_bots` PASS on its third run (91 s); `smoke_totenvogel -- --flak-line=3` PASS (289 s);
`smoke_totenvogel` PASS (596 s); `smoke_totenvogel_online` PASS (83 s); `smoke_map00` PASS (135 s),
`smoke_map00_alive` PASS (75 s), `smoke_map00_cellar_bay` PASS (43 s), `smoke_map00_loop` PASS (60 s);
`smoke_bots_shop_m0` PASS (389 s); `smoke_botmode` PASS (65 s); `smoke_launcher` PASS (24 s);
`play_u27.tscn -- --mode=airship_flak --probe` exit 0; one WSL render of ten frames under the shared lock.

**The lead, 2026-12-09:** only the instruments (16ad5799) are merged into `u29-lead`; the pilot's rule change (4ead3f2f) stays on `u29-4-flak`, unmerged. UPDATE 29 goes to master with `smoke_totenvogel` red on that one check, said so in the morning report and DECISIONS T-395; the check is not weakened and the grace stays.
