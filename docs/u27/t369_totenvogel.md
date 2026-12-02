# T-369: the airship TOTENVOGEL (UPDATE 27 section 9)

MILESTONES_PLACEHOLDER

Branch `u27-9-totenvogel`, cut from `u27-7-v2` at 8100121c, `u27-lead` merged in at 526b9b29 (lead tip 5e1e84a1 then).
Built to the lead's design `docs/u27/t369_totenvogel_design.md`.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-369 (UPDATE 27 section 9): the airship TOTENVOGEL.** A special round on Map 0, built to
`docs/u27/t369_totenvogel_design.md`. It comes once the Ho 229 has flown in a match: first on round 14, then every
12 rounds (the round is reserved, so no Bellringer or Foreman lands on it). It is fought from the jet, with players
and bots helping from the airfield's flak gun and two searchlights. Every number and every player-facing string is
in `data/gravelight/bosses/totenvogel.json`.

**The fight.** The ship is a moving host-run node with 16 parts. Each part is a `jet_target`, so the jet's cannon,
Irrlicht, Hagel and bombs work on it unchanged, and a client's hits reach the host through `JetHub`. It has four
phases, each ended by its parts and backed by a fail-safe, so a match never stalls:
1. the flak turrets;
2. the engine pods (each one slows the ship, and a dead pod silences its side's turrets for 15 s);
3. the gas cells, under armour that opens in this phase;
4. the fall: destroy the gondola before it lands for the air kill. If it lands, the ground wave comes.

**Attacks.** Six attacks, each with a tell; the flak's lamp also narrows onto the jet. The escort goes through the
one narrow call into T-368's demon spawner. The jet is never killed by a hazard it was not warned of, and the
STAUB vent dims the view and spools the engines down but never kills.

**Boarding.** It is optional, in phase 3: parachute into the ring on the spine, fight the crew and the Kapitan
(an ordinary risen with 14 x the round's zombie health; no boss takedown), and drop out through the floor hatch.

**Rewards.**
- Air kill: a perk tier for every player through T-367's award, a jet upgrade for the rest of the match, the
  airship's log in the Archive, the medal *Vogelfänger* and the calling card *Totenvogel*.
- Ground win: the tier and the log.

**Edits to shared files.** `JetHub.may_hit_targets` is widened to "flying or on the airfield flak gun". `JetHub`
also gets the fight's 8 s turnaround and the upgrade's multiplier. `BossHud` gets part pips and a goal line.
`map_root.gd` gets one attach line. `profile_save.gd` gets the Archive row, and there are table rows in `squads`,
`medals`, `cards` and `audio`.

**The look and sound.** The model is procedural (three LODs). All sounds are our own synthesis
(`gen_audio_totenvogel.py`). There is no real insignia: the fins carry the game's own mark. The dev launcher's
entry point is `TotenvogelEncounter.dev_start(tree)`.

## What was built

| File | What |
|---|---|
| `data/gravelight/bosses/totenvogel.json` | every number and every player-facing string: schedule, parts, phases, path, fall, attacks, stations, boarding, ground wave, rewards, archive, lines, HUD, model, sounds, net |
| `gravelight/enemies/totenvogel/totenvogel_rules.gd` (`TotenvogelRules`) | the pure rules (no state): health by players, armour, damage, phase ends, fail-safes, speed by engines, the path and the fall, the beam, the lead, the boarding ring, the ground wave's size, the reward plan |
| `totenvogel_ship.gd` (`TotenvogelShip`) | the moving ship: hull collider (capsule, a spine deck plate, the gondola box), its 16 parts, the clock (path, sink, fall, departure), the phases, the host's hits and kills, the snapshots, the air kill |
| `totenvogel_part.gd` (`TotenvogelPart`) | a part as a `jet_target` (`remote: true` on a client's copy; its hits go through the hub) |
| `totenvogel_encounter.gd` (`TotenvogelEncounter`, a `HomageEncounter`) | when it comes, the console verb `totenvogel [start / phase n / land / leave / status]`, `--totenvogel[=phase]`, the siren, the title card, the bar with part pips and the goal line, squad lines, the ground wave, the rewards, the stations and the gondola set, the turnaround |
| `totenvogel_attacks.gd` + `totenvogel_fx.gd` | the six attacks with their tells (flak, broadside, STAUB vent, escort, crew drop, debris) and their pooled look |
| `totenvogel_jet_mod.gd` | the pilot's side: the hazard damage, the vent's dust (dim and spool-down, never a kill), the jet upgrade |
| `totenvogel_station.gd` | the airfield's flak gun and two searchlights (players and bots) |
| `totenvogel_gondola.gd` | the boarding: the hatch ring, the cabin set, the crew and the Kapitan, the floor hatch, thrown clear |
| `totenvogel_model.gd` | the procedural look: three LODs, ribs in vertex colour, fins with the game's own mark, turrets, pods with propellers, armour plates, the gondola's lit windows, lamps, a pooled fire and smoke, the shadow blob, the damage per phase, the drone loop |
| `gravelight/tools_src/gen_audio_totenvogel.py`, `gravelight/audio/totenvogel/` | the generated sounds (ours, LICENSE + SOURCE) |
| `smoke_totenvogel.*`, `smoke_totenvogel_online.*`, `totenvogel_shots.*` | the smokes and the capture scene |
| `gravelight/tests/unit/test_u27_totenvogel.gd` | the unit tests |

## Shared files I touched (for the lead's merge)

| File | Change |
|---|---|
| `gravelight/world/jet/jet_hub.gd` | **`may_hit_targets(pid)` widened**: true while the player flies **or mans the airfield flak gun** (`set_gunner(pid, station)`, `is_gunner(pid)`), so a client's flak-gun shell reaches the host through `net_by_target_hit` (test `test_hub_lets_a_flak_gunner_hit_targets`); the encounter's turnaround (`turnaround_s_override`, `turnaround_mult`, `turnaround_seconds()`; `_host_end` now asks `turnaround_seconds()`) |
| `gravelight/ui/boss_hud.gd` | `add_pips` / `pips_of` (a row of part pips under a bar: 0 dead, 1 target, 2 armoured), `set_sub` / `sub_of` (the goal line under a bar) |
| `gravelight/maps/map_root.gd` | one line: `TotenvogelEncounter.attach(self)` (only on the map named in the table, Map 0) |
| `gravelight/autoload/profile_save.gd` | the Archive row of the airship's log (`_add_v2_rows` now reads both tables) |
| `data/gravelight/squads.json` | the `airship_crew` kit (flight crew: leather coats, caps, no insignia) |
| `data/gravelight/medals.json`, `cosmetics/cards.json`, `audio.json` | `medal_vogelfaenger`, `card_totenvogel` (unlocked by the medal), the six `totenvogel_*` sound keys as one block at the end |
| `tools/gen_card_art.py` | an `airship` icon for the card's art |

## Numbers

**Part health by human players** (bots do not fly, so one human with bots gets the base; +50 % for each further
human, `hp_player_step`):

| Part | Count | Needed | 1 human | 2 | 3 | 4 | Armour by phase (1/2/3/4) |
|---|---|---|---|---|---|---|---|
| Flak turret | 6 | 4 (phase 1) | 1200 | 1800 | 2400 | 3000 | 1 / 1 / 1 / 1 |
| Engine pod | 4 | 4 (phase 2) | 2000 | 3000 | 4000 | 5000 | 0.25 / 1 / 1 / 1 |
| Gas cell | 5 | 5 (phase 3, bombs x2) | 1800 | 2700 | 3600 | 4500 | hidden / hidden / 1 / 1 |
| Gondola | 1 | 1 (phase 4) | 5200 | 7800 | 10400 | 13000 | 0.05 / 0.05 / 0.05 / 1 |
| **The whole fight** | | | 26 800 | 40 200 | 53 600 | 67 000 | |

Weapons for scale: cannon 60 a round (15 a second), Irrlicht 1200 (4 a load, 6 with the reward), Hagel 260 a
rocket (24 a load), the bomb max(1500, 3 x the round's zombie health) and x2 on a gas cell, the airfield flak gun
150 a shell. A part in a searchlight's beam takes x1.25.

**The phases**

| Phase | Goal | Ends | Fail-safe | Attacks |
|---|---|---|---|---|
| 1 The Escort | the flak turrets | 4 of 6 dead | from 150 s, a turret every 3 s | flak, escort, crew drop |
| 2 The Engines | the engine pods | 4 dead (each one slows it; a dead pod silences its side's turrets 15 s) | from 180 s, a pod every 20 s | flak, broadside, escort, crew drop |
| 3 The Spine | the gas cells (the armour opens) | 5 dead | from 200 s, a cell every 25 s | flak, the STAUB vent, crew drop; the boarding ring is open |
| 4 The Fall | the gondola | gondola dead (air kill) or it lands after 55 s (the ground wave) | none (it always ends) | debris |

**Flak by level** (`attacks.flak`): damage a puff easy 1.5 / assisted 4 / direct 6; turrets firing at once 1 / 2 / 4;
scatter 22 / 13 / 7 m; lead 0.85 / 0.95 / 1.0 of the jet's travel.

The ground wave (it landed): 24 crew risen, +35 % for each further player.

FIGHT_TABLE

## Wiki

**TOTENVOGEL** (the airship). A black airship that carried STAUB toward the front on 20 December and never landed;
its crew are still at their stations. It comes to the airfield of the Crossroads Inn once the Ho 229 has flown in
a match, first on round 14 and every 12 rounds after.

- **The fight.** Four phases, each with its goal under the boss bar and a pip per part:
  1. *The Escort*: destroy the flak turrets (4 of 6). Demons launch from its bays.
  2. *The Engines*: destroy the four engine pods (missiles and rockets work best; each one slows it, and the
     turrets on that side lose power for 15 s).
  3. *The Spine*: the armour on its back opens and five gas cells glow. Bomb them from above (the bomb sight
     shows the impact point on the deck) or strafe the spine end to end.
  4. *The Fall*: it burns and comes down on the grass north of the runway. Destroy the gondola before it lands
     and it breaks up in the air. If it lands, its crew come out on foot: hold the airfield.
- **Its attacks** (each has a tell): flak (a turret's lamp swings onto your jet and narrows, a rising whine; turn
  off your line), the broadside (a bell, lamps run down one side: do not fly alongside it), the STAUB vent (a pale
  glow under the tail, then a dust curtain that dims the view and spools your engines down), the escort (the bay
  doors glow red, a horn), the crew drop (canopies under the gondola: crew risen land round the airfield) and
  falling debris in the fall.
- **On the ground.** A flak gun by the control hut and two searchlights: Use to take one, Use or jump to leave.
  A part held in a beam takes more damage and a turret in a beam shoots wide. Squad bots take a free station.
- **Boarding** (optional, phase 3): come down by parachute inside the marked ring on its back and you are inside
  the gondola with its crew and the Kapitan. Kill him: the ship loses half its gondola, you get Scrip and a free
  perk tier, and the floor hatch opens (Use it to drop out under a parachute). You are thrown clear when the fall
  starts.
- **Rewards.** Brought down in the air: a perk tier for every player, a jet upgrade for the rest of the match
  (6 Irrlicht a load, the ground crew twice as fast), the airship's log in the Archive, the medal *Vogelfänger* and
  the calling card *Totenvogel*. Beaten on the ground: the perk tier and the log.
- **The ground crew** turn the jet round in 8 s during the fight and hang drop tanks on it (it burns about half the
  fuel while the airship is up). Losing the jet does not end the fight: the crew have another one ready within
  seconds.
- If nobody brings it down it turns away after a long while and comes back two rounds later.

## The voice lines for the bake

All are in `data/gravelight/bosses/totenvogel.json` "lines"; none has audio yet (subtitles until the bake; a code
without its own audio falls back to the subtitle, as every new line does).

| Id | Speaker | Line |
|---|---|---|
| `OPR_TV_ARRIVE` | TOWER | Airship, north-east, high and slow. It is the one from the twentieth. All guns to the field. |
| `OPR_TV_PHASE2` | TOWER | Its flak is down. Go for the engines: missiles and rockets. |
| `OPR_TV_PHASE3` | TOWER | The armour on its back is opening. Bomb the spine, or strafe it end to end. |
| `OPR_TV_PHASE4` | TOWER | It's coming down on the field. Finish the gondola before it lands! |
| `OPR_TV_AIRKILL` | TOWER | It broke up in the air. Good shooting. The crew will refit your jet. |
| `OPR_TV_GROUND` | TOWER | It's down on the field and the crew are getting out. Hold the airfield! |
| `OPR_TV_GROUND_CLEAR` | TOWER | The last of its crew are down. It's over. |
| `OPR_TV_LEFT` | TOWER | It's turning away north. It will be back. |
| `OPR_TV_BOARD` | TOWER | Someone's on its back. Get to the gondola, find the Kapitan. |
| `OPR_TV_KAPITAN` | TOWER | The Kapitan is dead. Jump through the floor hatch, now. |
| `OPR_TV_FLAKGUN` | TOWER | The flak gun by the hut is manned. Searchlights up, hold it in the beams. |
| `DUT_TV_ARRIVE` | DUTCH | That's not a cloud. That's a ship the size of a church. |
| `PEG_TV_ARRIVE` | PEG | Four engines and not one of them sounds right. |
| `DEA_TV_ARRIVE` | DEACON | Lord. It's been up there since the twentieth. |
| `WRN_TV_ARRIVE` | WREN | Flak on its back and its belly. Mind the lamps. |
| `BLT_TV_ARRIVE` | BOLT | Big target. Even I can't miss that. |
| `VEN_TV_ARRIVE` | VENDELIN | The Totenvogel. My father said it would come back. |
| `DUT_TV_DOWN` | DUTCH | Down she goes. Drinks are on the pilot. |
| `PEG_TV_DOWN` | PEG | Hear that? Nothing. Lovely. |
| `DEA_TV_DOWN` | DEACON | Rest now. All of you. |
| `WRN_TV_DOWN` | WREN | Got it. Watch for the pieces. |
| `BLT_TV_DOWN` | BOLT | Told you. Big target. |
| `VEN_TV_DOWN` | VENDELIN | It finally landed. |

## The five settings to tweak first

1. `attacks.flak.damage` / `active` / `spread_m` / `lead` by level: how hard the flak is (Easy is 1.5 a puff, one
   turret at a time, 22 m scatter, the shells led at 0.85 of the jet's travel).
2. `parts.<kind>.hp` (flak 1200, engine 2000, gas cell 1800, gondola 5200 for one human; +50 % a further human):
   the fight's length.
3. `phases.<n>.failsafe_s` / `failsafe_every_s` (150 / 180 / 200 s): when a stuck phase moves on by itself.
4. `fall.seconds` (55): the air-kill window.
5. `encounter.turnaround_s` (8) and `rewards.jet_upgrade`: the rearm's pace and the reward.

## What does not work / was not done

- **No boss takedown for the Kapitan.** He is an ordinary risen (tier `walk`) with 14 x the round's zombie health
  in the gondola set; T-362's takedown system has no boss entry for him. The lead may wire one later
  (`boarding.kapitan_*` in the table).
- **No challenge-board hook.** The medal and the calling card are wired; no daily or weekly challenge counts the
  airship.
- **Voice lines are text only** (subtitles). The 23 lines above are ready for the bake.
- **The escort** goes through the one narrow call `TotenvogelAttacks.escort(flight, n, at, spread)` into the
  flight's own demon spawner (T-368's). T-368b is not merged into `u27-lead` yet; when it is, re-check that call
  against its final API (one place: `totenvogel_attacks.gd`, `escort()`).
- **The model is procedural** (three LODs, vertex colours, no textures). It reads as a dark ribbed airship with
  lamps and fire; it is not a hand-made mesh.
- **Bots** take a free station (the flak gun, a searchlight) and fight the crew drop and the ground wave; they do
  not fly the jet and do not board.
- **Online**: the ship, its parts, the phases, the stations and the outcome are host-run and mirrored
  (`smoke_totenvogel_online` passes). Every peer builds the gondola set; the host decides who boards and raises its
  crew (replicated as every zombie is). The boarding was smoked only on one machine (`--quick`), not online.
- **For the lead (Easy, not my file): a hurt jet cannot land on Easy's approach.** `jet_assist_mod.gd` sets the
  approach speed from `FlightModel.stall_speed(1.0, f.fm)`, the undamaged airframe's. With about half the wing
  points gone (`wing_loss_*` near 0.45, a jet at about 55 %), that speed is too slow: the jet sinks, the pilot
  raises the nose, and the raised nose ends the approach as a go-around. The rearm test passes at 80 % and fails
  at 55 %. The scripted pilot goes home below 66 %. Suggested fix: scale the approach speed by the wing loss.
- **The Easy auto-approach**: during the fight proper (outside the rearms), the smoke counts how often it comes on
  (`approach_combat_hold_s` from 27da0b32 is in). See the numbers below.
- **Bomb runs are not flown by the scripted pilot.** Its line-up on the moving hull never settled, so on the spine
  it strafes the cells with the cannon and the Hagel, and drops a bomb only when the sight is hot during a pass.
  The bomb's damage rule (x2 on a cell, one bomb kills one) is unit-tested, but no smoke drops a real bomb on the
  ship, and the fight smoke drops one only when the sight happens to be hot during a pass.
- **Escort Nachtmahre** claw for 10 a hit. On Easy the escort is now one a minute. The scripted pilot breaks hard
  when one is on its tail and takes snap shots, but it cannot dogfight them.

## Tests, smokes and captures

TESTS_PLACEHOLDER
