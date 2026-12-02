# T-369: the airship TOTENVOGEL (UPDATE 27 section 9)

**Second round: the air kill on Easy is reached.** `smoke_totenvogel` (the full fight: the scripted Easy pilot with
guns and missiles, two bots on the ground) passes: **air kill in 434 s (7.2 min), 1 part by fail-safe, no crash**.
See "Second round" below for what changed and the time-to-kill table.

Branch `u27-9-totenvogel`, cut from `u27-7-v2` at 8100121c, `u27-lead` merged in at 526b9b29, 35762dd9 and c24e9964 (lead tip 2a8c97f7, T-368b).
Built to the lead's design `docs/u27/t369_totenvogel_design.md`.

## Second round (the lead's review of e3b06a1d)

**1. One pilot on Easy wins in the air with guns and missiles alone.** The levers in the lead's order, each logged:

| Lever | Before | Now | Why |
|---|---|---|---|
| Solo health (`hp_solo_mult`, new: one human, with or without bots) | x1.0 | **x0.6** | 0.75 first (run 8: air kill in 522 s but 3 parts by fail-safe; run 9: the gondola kept 300 hp after three Irrlicht and the ship landed). At 0.6 one Irrlicht (1200) takes a turret, an engine or an opened cell, three take the gondola (3120). Two or more humans keep the old rows (+50 % a further human). |
| What the cannon and the Irrlicht do to an opened gas cell | not lockable, x1 | **lockable, cannon x1.25, Irrlicht x1.15, hit volume 8 m** | the Irrlicht could not lock a cell, so phase 3 was the fail-safe's |
| How long the armour stays open in phase 3 | | unchanged | it is open for the whole of phase 3 already (`armour` [0, 0, 1, 1]); there is no shutter to lengthen |
| The sink in phase 4 (`fall.seconds`) | 55 s | **120 s**, and the hull lists 14 degrees as it falls | room for one rearm before the gondola lands |

Two more numbers changed on the way:
- **The bots' flak gun hits for x0.1 of a player's** (`stations.flak_gun.bot_damage_mult`). With two bots on it,
  the first run had the gun kill the whole ship in 121 s (22 076 damage); at x0.1 they add about 3000 to a fight.
- **The auto-land flies a hurt wing's stall speed** (shared `jet_autoland.gd`, one line, as Easy's approach since
  the first round): a jet at 66 % stalled on the glide path; a whole jet gets the old speed.

The scripted pilot (`smoke_totenvogel.gd`) is not cleverer than a new player. It flies no bomb runs. Its fixes are:
- **Rearm circuit:**
  - it goes home when the Irrlicht are gone (in the fall, only while there is time for the round trip), or below 85 %;
  - it flies to an entry 800 m out on the RWY 27 line, then presses the auto-land (`inp["autoland_key"]`, as
    `smoke_autoland`) once inside the cone, under 110 m and within 160 m of the centre line.
- **Weapons:**
  - it holds the trigger while a part of the phase's kind is inside 7 degrees and 160 to 520 m;
  - it ripples the Hagel inside 540 m once the Irrlicht are gone.
- **The round-end check** also puts down crew that land after the kill. Crew dropped just before the kill still
  rise for up to half a minute; in the game the players fight them.

**Time to kill (the full fight, one scripted pilot and two bots, seeded):**

| Level | Run | Phase 2 at | Phase 3 at | Phase 4 at | End | Sorties / landings / crashes | Parts by fail-safe | Outcome |
|---|---|---|---|---|---|---|---|---|
| Easy | **final** (solo 0.6, cell Irrlicht x1.15, fall 120 s, bots x0.1, home at 85 %) | 65 s | 195 s | 394 s | **434 s (7.2 min)** | 4 / 3 / 0 | **1** (a cell) | **air kill** |
| Easy | run 9 (solo 0.75) | 118 s | 318 s | 470 s | 728 s | 4 / 3 / 0 | 2 | ground (the gondola kept 300 hp) |
| Easy | run 8 (solo 0.75, home at 78 %) | 87 s | 286 s | 486 s | 522 s | 5 / 3 / 1 | 3 | air kill |
| Easy | first round | 88 s | 328 s | 628 s | 780 s (limit) | 3 / 1 / 1 | 9 | ground |
| Assisted | once, no tuning | 152 s | 371 s | 571 s | 666 s (11.1 min) | 6 / 1 / 4 | 8 (4 turrets, 3 engines, a cell) | air kill |

Damage by weapon in the final Easy run: Irrlicht 19 920, the bots' flak gun 3038, cannon 713. **Direct was not
measured.** On Assisted the same scripted pilot gets the air kill but crashes four times. Assisted's flak (4 a puff, two
turrets at once) wears it down on the way home, and the fail-safes give out 8 parts. That run is reported as the
lead asked, not tuned.

**2. The part marks at range.** The marks come from `jet_target_hud.gd` (T-365's), so it has the smallest grouping
hook: a target's info may carry `group`, `group_label` and `group_pos`. When the members of one group lie closer than
`group_px` (40) apart on screen, on average to their nearest neighbour, the HUD draws ONE mark at `group_pos`: the
name and the range ("TOTENVOGEL 820 m"), the selected part's name under it in gold, and one edge arrow off screen.
Close in, the parts are drawn one by one as before. Targets without `group` are unchanged. The airship's parts all
carry `group: "totenvogel"`.

**3. The fall looks like a kill.** `totenvogel_model.gd`:
- every destroyed part but the gondola leaves a burnt hole (a pooled decal, 16) with smoke. A turret gets smoke
  only, an engine fire and smoke, a cell a heavy fire;
- from phase 3 the hull burns where the cells are gone;
- in phase 4 there are three more heavy fires, it lists 14 degrees as it goes down, and burning ribs fall (the
  `debris` attack, pooled);
- every emitter comes from one pool of 16 (the oldest is taken when it is full), and the puffs stay under the
  `fire_puffs` cap (220).

**4. Night.** Six running lights (port red, starboard green, white at nose and tail, red fin tips; additive sprites,
no lights) so the hull can be found without the HUD; the gondola's windows and the lamps were already lit.
`totenvogel_shots -- --night` takes the lead's four shots.

**Captures (second round, rendered, off-screen, silent):** 24 day shots and 4 night shots are in the main checkout's
`morning/screenshots/u27/after/totenvogel/` (`*_day.png`, `*_night.png`). What they show:
- **The ship mark** (`tv_p1_cockpit_day`, `tv_p2_cockpit_night`): one mark, "TOTENVOGEL 364 m", with the selected
  part's name under it. At 100 m (`tv_p3_witness_day`) the parts are drawn one by one.
- **Night, findable without the HUD?**
  - Phase 3 from the field with the searchlights on it (`tv_p3_ground_night`): yes. The beams, the running lights
    and the lit nose stand out.
  - The fall from the field (`tv_p4_fall_ground_night`): yes. The lit hull, the dark holes, a smoke trail and the
    lights all show.
  - The arrival (`tv_arrival_card_night`, 985 m): no. The title card covers it, and below the card it is only a
    small dark shape.
  - Phase 2 from the cockpit (`tv_p2_cockpit_night`, 350 m): no. The ship is hidden behind the windscreen frame in
    that shot, and only the mark shows where it is.
- **The fall by day does not read as a kill yet.**
  - `tv_p4_fall_witness_day` (taken early in the fall) shows the hull still level. There are small puffs over the
    stern and a little smoke, but no fire or holes can be seen at that range.
  - `tv_airkill_late_witness_day` shows the wreck in the trees with no visible fire.
  - At night the holes and the smoke trail do show.
  - `tv_p4_cockpit_day` is not a cockpit view: the capture scene's pass for it ran after the bail-out, so it shows
    the player on the field.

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
`medals`, `cards` and `audio`. Easy's landing approach (`jet_assist_mod.gd`) now flies the stall speed of the wing a
hurt jet has left (`JetAssist.approach_speed`; a whole jet is unchanged). During the fight the crew hang drop tanks
(the jet burns 55 % of its fuel while the ship is up). The flak, the broadside and the escort are set by assist
level; Easy is gentle (0.8 a flak puff, one escort demon a minute).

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
| `gravelight/world/jet/jet_assist.gd`, `jet_assist_mod.gd` | `JetAssist.approach_speed(s, fm, ec, k_in)`: Easy's approach speed is the stall speed of the wing the jet has left (1 / sqrt(`FlightModel.lift_mult`)); one line in the mod calls it; a whole jet gets exactly the old speed (test) |
| `TotenvogelEncounter.dev_start(tree)` | the launcher's "Airship boss" (`play_u27.gd` `_call_airship`): starts the fight now on Map 0 (sets `ho229_flown`, moves the reserved round to the current one); null and harmless without a map (test) |
| `data/gravelight/audio.json` | merge with T-368b's `jet_demon_warn`: both blocks kept (c24e9964) |

## Numbers

**Part health by human players** (bots do not fly; one human, with or without bots, gets the base x0.6, the solo
row, `hp_solo_mult`, since the second round; two humans and more get the base +50 % for each human after the
first, `hp_player_step`):

| Part | Count | Needed | Base | 1 human (x0.6) | 2 | 3 | 4 | Armour by phase (1/2/3/4) |
|---|---|---|---|---|---|---|---|---|
| Flak turret | 6 | 4 (phase 1) | 1200 | 720 | 1800 | 2400 | 3000 | 1 / 1 / 1 / 1 |
| Engine pod | 4 | 4 (phase 2) | 2000 | 1200 | 3000 | 4000 | 5000 | 0.25 / 1 / 1 / 1 |
| Gas cell | 5 | 5 (phase 3; bomb x2, cannon x1.25, Irrlicht x1.15) | 1800 | 1080 | 2700 | 3600 | 4500 | hidden / hidden / 1 / 1 |
| Gondola | 1 | 1 (phase 4) | 5200 | 3120 | 7800 | 10400 | 13000 | 0.05 / 0.05 / 0.05 / 1 |
| **The whole fight** | | | 26 800 | 16 080 | 40 200 | 53 600 | 67 000 | |

Weapons for scale: cannon 60 a round (15 a second), Irrlicht 1200 (4 a load, 6 with the reward), Hagel 260 a
rocket (24 a load), the bomb max(1500, 3 x the round's zombie health) and x2 on a gas cell, the airfield flak gun
150 a shell (x0.1 when a bot mans it). A part in a searchlight's beam takes x1.25.

**The phases**

| Phase | Goal | Ends | Fail-safe | Attacks |
|---|---|---|---|---|
| 1 The Escort | the flak turrets | 4 of 6 dead | from 150 s, a turret every 3 s | flak, escort, crew drop |
| 2 The Engines | the engine pods | 4 dead (each one slows it; a dead pod silences its side's turrets 15 s) | from 180 s, a pod every 20 s | flak, broadside, escort, crew drop |
| 3 The Spine | the gas cells (the armour opens) | 5 dead | from 200 s, a cell every 25 s | flak, the STAUB vent, crew drop; the boarding ring is open |
| 4 The Fall | the gondola | gondola dead (air kill) or it lands after 120 s (the ground wave) | none (it always ends) | debris |

**Flak by level** (`attacks.flak`): damage a puff easy 0.8 / assisted 4 / direct 6; turrets firing at once 1 / 2 / 4;
scatter 22 / 13 / 7 m; lead 0.85 / 0.95 / 1.0 of the jet's travel.

The ground wave (it landed): 24 crew risen, +35 % for each further player.

**The broadside** (phase 2): 0.8 / 7 / 8 a hit. **The escort** (phases 1 and 2): Easy 1 Nachtmahr every 60 s,
Assisted 2 every 50 s, Direct 2 to 3 every 45 s (capped by the flight's own `demon_alive_cap`).
**Drop tanks** (`encounter.fuel_burn_mult` 0.55): while the ship is up the jet burns 55 % of its usual fuel.

**Time to kill (first round; the second round's table is under "Second round" above):**

| Run | Phase 2 at | Phase 3 at | Phase 4 at | End | Sorties / landings / crashes | Parts by fail-safe | Outcome |
|---|---|---|---|---|---|---|---|
| final (circuit 400/550, broadside 0.8, drop tanks) | 88 s | 328 s | 628 s | 780 s (limit) | 3 / 1 / 1 | 9 | landed at 691 s; the ground wave was still on at the limit |
| before (broadside 1.5, old circuit) | 93 s | 313 s | 613 s | 869 s | 3 / 1 / 3 | 8 | ground |

Damage by weapon in the final run: Irrlicht 7380, cannon 180. Phase 1 falls to missiles in about 90 s; phase 2 needs
the Irrlicht loads of two sorties, and phase 3 (the cells) was mostly the fail-safe. **Assisted and Direct were not
measured** (the scripted pilot flies Easy only). A human pilot who uses the Hagel and the bombs on the cells, and
keeps the jet out of the flak, should be well inside the design's 6 to 9 minutes; the scripted pilot is not.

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

1. `attacks.flak.damage` / `active` / `spread_m` / `lead` by level: how hard the flak is (Easy is 0.8 a puff, one
   turret at a time, 22 m scatter, the shells led at 0.85 of the jet's travel).
2. `parts.<kind>.hp` (flak 1200, engine 2000, gas cell 1800, gondola 5200; x0.6 for one human, +50 % a further
   human): the fight's length.
3. `phases.<n>.failsafe_s` / `failsafe_every_s` (150 / 180 / 200 s): when a stuck phase moves on by itself.
4. `fall.seconds` (120) and `hp_solo_mult` (0.6): the air-kill window and the one-pilot fight's length.
5. `encounter.turnaround_s` (8), `encounter.fuel_burn_mult` (0.55, the drop tanks) and `rewards.jet_upgrade`: the
   rearm's pace, how long a sortie lasts, and the reward. (Also `attacks.escort.count` / `every_s` by level, and
   `attacks.broadside.damage` 0.8 / 7 / 8.)

## What does not work / was not done

- **No boss takedown for the Kapitan.** He is an ordinary risen (tier `walk`) with 14 x the round's zombie health
  in the gondola set; T-362's takedown system has no boss entry for him. The lead may wire one later
  (`boarding.kapitan_*` in the table).
- **No challenge-board hook.** The medal and the calling card are wired; no daily or weekly challenge counts the
  airship.
- **Voice lines are text only** (subtitles). The 23 lines above are ready for the bake.
- **The escort** goes through the one narrow call `TotenvogelAttacks.escort(flight, n, at, spread)` into the
  flight's own demon spawner (`JetFlight.spawn_demon`, `demon_alive_cap`, `demon_list`). Re-checked after the merge
  of T-368b (2a8c97f7): the API is unchanged; the escort is born at the ship's flank and then lives T-368b's loop
  (it forms up ahead of the jet, tells, runs and breaks; no tail on Easy). The Easy demon tuning that follows on
  `u27-lead` changes numbers, not this call.
- **The model is procedural** (three LODs, vertex colours, no textures). It reads as a dark ribbed airship with
  lamps and fire; it is not a hand-made mesh.
- **Bots** take a free station (the flak gun, a searchlight) and fight the crew drop and the ground wave; they do
  not fly the jet and do not board.
- **Online**: the ship, its parts, the phases, the stations and the outcome are host-run and mirrored
  (`smoke_totenvogel_online` passes). Every peer builds the gondola set; the host decides who boards and raises its
  crew (replicated as every zombie is). The boarding was smoked only on one machine (`--quick`), not online.
- **Easy's approach and a hurt jet (shared file, changed; the lead should look).** `jet_assist_mod.gd` flew the
  approach at `FlightModel.stall_speed(1.0, f.fm)`, the undamaged airframe's: with half the wing gone the jet sank,
  its pilot raised the nose and the approach ended as a go-around. Fixed in one line: the target is now
  `JetAssist.approach_speed(s, fm, ec, k_in)`, the stall speed / sqrt(`FlightModel.lift_mult`); a whole jet gets
  exactly the old speed (unit test). The auto-land (`jet_autoland.gd`) got the same fix in the second round. A jet
  at 66 % now lands on the auto-land. A jet at about 54 % still sinks short of the threshold, so the scripted pilot
  goes home at 85 %.
- **The Easy auto-approach** tripped **0 times** outside the rearms in the last two full fights (the attack runs stay
  over the north of the field, away from the approach lanes; `approach_combat_hold_s` from 27da0b32 is in).
- **The scripted pilot meets the acceptance since the second round** on Easy: air kill in 7.2 min, 1 part by
  fail-safe, no crash, from one seeded run. A run with other seeds can still lose the air kill. That happens when
  the gondola's fall begins just after the Irrlicht are spent and the rearm does not fit into the 120 s. The fight
  never stalls: every phase moves on by its fail-safe, and the fall always ends.
- **Bomb runs are not flown by the scripted pilot.** Its line-up on the moving hull never settled, so on the spine
  it strafes the cells with the cannon and the Hagel, and drops a bomb only when the sight is hot during a pass.
  The bomb's damage rule (x2 on a cell, one bomb kills one) is unit-tested, but no smoke drops a real bomb on the
  ship, and the fight smoke drops one only when the sight happens to be hot during a pass.
- **Escort Nachtmahre** claw for 10 a hit. On Easy the escort is now one a minute. The scripted pilot breaks hard
  when one is on its tail and takes snap shots, but it cannot dogfight them.

## Tests, smokes and captures

On the branch after the last merge of `u27-lead` (c24e9964, T-368b in), headless, one Godot at a time:

- `check_scripts`: 1270 scripts, 0 failed. Asset manifest `--check`: current, 117 folders.
- GUT: the run meant for the listed tests (`test_u27_totenvogel` 25, `test_u27_weapons*`, `test_u27_demons`,
  `test_u27_perk_award`, `test_boss_fx`, `test_homage_cousins`, `test_t295_flight`, `test_t295_airfield`,
  `test_u11_egg_guard`, `test_license_gate`, `test_assets_manifest`) ran the whole suite: **3557 of 3557 passed**.
- Smokes: `smoke_jet_flight` PASS, `smoke_airfield` PASS, `smoke_cousins` (the boss smoke) PASS,
  `smoke_jet_weapons_online` PASS, `smoke_totenvogel_online` PASS, `smoke_totenvogel -- --quick --bots=2` PASS,
  `smoke_totenvogel -- --quick --ground` PASS. `smoke_jet_weapons` failed once ("the salvo hits the marked target",
  2 of 6: the Hagel's scatter) and passed on the rerun (6 bursts within 10 m).
- Second round (on b173e28b and after; one Godot at a time): `test_u27_totenvogel` 27 of 27 (the weapon-budget
  test follows the solo row: one Irrlicht takes an engine for one pilot), `test_u27_weapons` 22 of 22,
  `smoke_totenvogel` (full, Easy) **PASS** (air kill 434 s, 1 part by fail-safe, no crash), Assisted once: FAIL as
  reported above (air kill 666 s, 8 parts, 4 crashes). `smoke_totenvogel_online` PASS, `smoke_jet_weapons` PASS, `smoke_jet_flight` PASS, `smoke_autoland` PASS (the auto-land change).
- First round: `smoke_totenvogel` (the full fight, about 13 to 15 min wall): **FAIL** (4 checks: no air kill, 13 min, 9 parts by
  fail-safe, 1 crash); see the numbers and "What does not work". `--rearm` (the hurt jet's landing): passes at
  80 %, fails at 50 % (the circuit, not Easy).
- Captures (rendered, off-screen, silent, day): 24 shots in the main checkout's
  `morning/screenshots/u27/after/totenvogel/` (`tv_arrival_*`, `tv_p1..p4_*` cockpit / chase / ground / witness,
  `tv_station_*`, `tv_gondola_cabin_day`, `tv_airkill_*`). The `--night` and `--ground` captures were not run.
  The capture scene's cockpit pass no longer calls a camera that is gone (a SCRIPT ERROR in this run, fixed after).
