# One Front | Build plan

Planning baseline 79828d553, the nine tested playtest changes. Release remains gated by the full unit and smoke runs. This document describes proposed work. Measurements of the existing levels are distinguished from targets.

## Survey and placement

World axes are metres. North is negative Z. Keep the Inn at the origin so its runway and rocket trajectories stay valid. Move Kaltenbrunn 190 m east and 150 m south without rotation. The story distance of 9 km is compressed. The existing carters' road actually passes through (210,150), exactly where the Minehead north gate lands. The rail yard's flat approach becomes the branch terminus at (238,163). Continue the scenic line north from there, then turn northwest parallel to the road. The track must cross the road at grade, with a warning bell and room to dodge.

- The Inn's baked navigation including spawn pockets spans X -472.8 to 132.75 and Z -57.25 to 83.70, about 606 x 141 m. The Deep extends down to -27. The map image covers X -485 to 145 and Z -70.081 to 96.082.
- Kaltenbrunn zone geometry spans local X -16 to 102 and Z 0 to 139, 118 x 139 m. Joined X 174 to 292 and Z 150 to 289. The core is at -18. The padded map covers X 162 to 304 and Z 138 to 301.
- Combined padded rectangle before the landing strip is X -485 to 304, Z -70.081 to 301. Extend east for the 340 x 16 m strip at X 270 to 610, Z 173 to 189. Runway centres are 679.8 m apart. Keep free space north of the valley for the aircraft circuits. Cull scenery at the seam while preserving actors and quest logic.

## Top-down route sketch

```
 N ^     Kirchhof -- Kirche -- tower
                 |   crypt -- tunnel -- Old Cellar
 runway -- Hangars -- Yard -- Inn -- Dynamo -- rocket
    :                |     |                     :
    :              Stable / gate (18,48)         :
    :                 |                          :
    :              road -- debris (50,70)         :
    :                  \  switching post         :
    :                   \ [coal wagons] = rail spur
    :                    \    loop    \         :
    :                     bridge -- gate (210,150)
    :                                |       Yard rail #2
    :     admin -- barracks ---- Minehead -- rail yard -- apron
    :                        lift / stairs             :
    +========= voluntary bomber / fighter =============+
                              |
 Below   ossuary / well -- Galleries           |
                Root -- Tally -- rope           |
                   lift     shuttle -- transfer bay
                   Pump -- Rail    \\         |
                    Survey   powered mine train
                      |             \\       |
                   Bottom          Chapel -- generator -- lab
                                      \\     |         //
                                      three blast doors
                                            core
```

[Survey data](SURVEY.json) records every local and joined coordinate, including door prerequisites, strike hatches, ladders, paid shortcuts, vehicles and route bends. The door and connector register below fixes the exact position of every existing door and travel link, including upper levels that overlap in plan view. Retain the Deep's ossuary, well rope, Tally cage, survey descent and local shuttle. Use the surveyed east bay beside the shuttle buffer to keep its live boarding line clear.

## Crossings and combat

| Route | Proposed unlock and fare | Path and operation |
|---|---|---|
| On foot | Existing 750 gate, 1,000 for the freight barricade, 1,250 for the Minehead gate. Purchases open both directions for the squad. | Follow (18,48), (37,63), (50,70), (120,98), (210,150). 237.46 m from the former exfil including the gate bends. Allow 52.77 seconds at 4.5 m/s or 34.92 seconds sprinting at 6.8 m/s. Cut back through the switch hut, skirt either side of the coal wagons, or take the raised rail bed. |
| Mine train | Live power, F_CHAPEL open, 500 per car, 30 s cooldown | East bay (100,-10,66) to west Chapel (174,-12,227), 204.24 m. 22 s in two coupled cars. Offer boarding to each person. Bots board with their leader. Two attack windows, safe dismount at either end. |
| Bomber | Open apron at both ends, 1,000 per trip, 75 s cooldown | Inn runway to an east-west strip beyond the valley yard. 32 s, seats and two player turrets. Only consenting riders, free return on interrupted travel. |
| Fighter | Unlocked aircraft, no route fee | Manual landing at either strip. Assign a fighter per following bot, one runway queue, stagger the pattern, use the existing injury and bailout rules. |

The switch hut sells an MP40 and the bridge has rifle ammunition. Use broken freight cars, warm signal lamps, an oil tank and an elevated lookout for recognisable cover. A 6 m training lane around the sidings and two 4 m flanks keep both chokes fair. Open the solid southern barrier and northern gate in the joined variant only. Test movement in both directions, including a split with the last player down.

## System decisions

- Store independent map transforms, endpoints, prices, travel, requirements and cooldowns in world_links.json. One host-owned round, player ledger, inventory, damage path and shared power grid. Either existing switch can energise it. The local Deep pump puzzle still gates its own rewards. No duplicate round managers or auto-started scenes.
- Namespace persistent doors, zones, spawn points, pickups and encounter IDs by district. Preserve both original egg state machines including Requiem. The Drowned Bell has three staged altars. The four wrong-note triggers belong to Requiem and stay unchanged. Add coverage for the Inn ritual without changing the existing ten quest digests.
- Replace the round-10 map swap only in One Front. Queue the old departure story as a short first-crossing radio scene without taking control from a split squad. Keep the Minehead campaign exit and round-30 convoy mutually exclusive using the shared departure lock. One copy of the shared round bosses. Keep the Cousins at 10, Paul at 15 and the horse events at 20 and 25.
- Allocate living and queued enemies by the largest remainders of standing squad occupancy across the Inn, connector and valley. Rotate ties. Trickle surplus walkers out of empty districts via hidden spawns. Keep active bosses, downed rescue points and riders resident. No duplication on rejoin.
- Use the same link graph for AI, doors and minimap. Add the local floor layers to one world transform, separate map tiles by district and overlay ride progress. Bots queue, buy, wait, board and regroup. Host snapshots include route unlocks, car progress, occupants, cooldowns, encounter IDs and claim identity. Remote inputs are intents only.
- Host keeps compact state and collision for occupied districts, warms the next cell at a gate and only streams cosmetic batches, audio and active navigation around local views. Cache both endpoints while boarding. Defer teardown until no riders, recent hits or standing players depend on a cell. Prioritise local enemies and live turrets over aircraft silhouettes or scenery.
- At 1080p target Low 60 FPS (16.67 ms) and browser 30 FPS (33.33 ms) with 24 living, two players each side at round 25. Per visible zone ceiling 2,500 calls, six local shadow lights, 400k desktop and 200k web triangles. Keep the playtest shadow limit at four during crowds. Existing measurements already exceed the draw budget. Measure CPU, GPU, tails and draw counts separately on a split and at the connector. No passing score based on simulated time.
- Retain both classics and keep the current default until the joined map exceeds 77/84 against THE_BAR with new measurements. Rerun all smokes, guards, a real split peer pair, four crossings, round 30 before/after bot logs by round and captures of every set piece. Re-test on physical minimum-spec hardware before making a minimum-spec claim.

## Guardians and war

- **Cantor, Chapel**. A rope-buried lay ringer inhales before the lights bow. Sidestep paired aisle pulses and hit the throat knot on the intake. The loops unravel into the last breath. Drops ammo. Easiest, 120 s squad target.
- **Rail Warden, Sidings**. A leaning bell hanger winds a shoulder ratchet before a charging cable sweep. Bait a miss and hit the jammed pawl. The drum unwinds on death. Drops a demolition charge. 165 s squad target.
- **Last Toll, Bottom**. A casting master buried in a broken clay mould knocks from below. Move through a retreating dry sector and fire through the open mantle at the clapper. The shell collapses. Squad resupply and the existing separate gun claim. Hardest, 210 s target.
- Put the sound ahead of the silhouette. Stage each guardian at health thresholds, with violet weak points and safe lanes readable by bots. Scale for active humans and bots, limit continuous armour time, and keep the existing abandonment and reclaim rules. No new spoken dialogue unless it can be baked and lip-synced.
- Use locally licensed concept-to-mesh generation, a Blender cleanup pass, MZ bind with four weights and the existing authorised mocap library. Keep original models private. If weights or licensing are unavailable, clearly mark interim performers and keep the new attacks and tells. Hard-surface builds use scripted meshes with audited source and license records.
- One Sherman arrives at 25, struck by a dive bomber at 35. Army exfil stays at 30. Enemy Tiger or IS-2 can roll from round 16, 14% chance per eligible round, equally weighted, one active with a four-round lockout. Exclude boss rounds, active guardian fights, flight and extraction. Give engine, comms and shake warning, telegraph splash, avoid downed players and spawn lanes. Rear armour takes triple. Pay 1,500 Scrip and a squad ammunition refill.
- Fighters engage air targets first, then isolated ground groups. Abort firing on any friendly inside the predicted blast radius plus clearance. Use the Sherman friendly-fire check, a safe go-around and a ground regroup point on failure. Escalating war ambience follows the combat smoke limit and never hides shot warnings.
- Exactly one of each of the 15 configured perks on each side, shared effect identity. Fixed joined placements in perk_layout.json. Distinct silhouette, label, dead state and purchase travel for every cabinet. Run the facing audit on all 30.
- Release together with a 26-second real-footage cut, gallery and test routes in Play.bat, maintenance guide, wiki and morning notes. Only the Inn and Kaltenbrunn are joined.

## Door and travel register

Coordinates below are joined X,Y,Z in metres, including the valley offset. Zero-price doors retain their scripted requirements. Source positions come from the two baked mapdata files, map00.json and map01.json.

### map00_crossroads

| Door | Position | Scrip |
|---|---|---:|
| Door_Airfield | -20, 0, 30 | 1500 |
| Door_Cellar | 24, 0, 11.5 | 1500 |
| Door_Dynamo | 34, -3.2, 35.4 | 1000 |
| Door_DynamoService | 31.15, -3.2, 37 | 1000 |
| Door_Front | 20, 0, 0 | 1250 |
| Door_Gate | 18, 0, 48 | 750 |
| Door_Hangar2 | -106, 0, 28.83 | 1000 |
| Door_Hangar2West | -113.6, 0, 28.83 | 1000 |
| Door_Kirche | 15, 0, -41.7 | 1000 |
| Door_KircheTower | 4.7, 0, -49.4 | 1000 |
| Door_Kirchhof | 15, 0, -30 | 1250 |
| Door_KirchhofEast | 40, 0, -30 | 1250 |
| Door_Krypta | 13, 0, -50.6 | 1250 |
| Door_Lager | 26, -3.2, 31 | 750 |
| Door_OldCellar | 0, 0, 9.05 | 1250 |
| Door_Rocket | 60, 0, 40 | 1500 |
| Door_Stable | 20, 0, 16 | 1000 |
| Door_Tunnel | 21.7, -3.2, 0 | 1500 |
| Door_Upstairs | 6, 0, 14.9 | 750 |
| Door_Yard | 8, 0, 34 | 1250 |

| Travel | From | To |
|---|---|---|
| stairs | 1.9, -0.16, 11.39 | 1.9, 3.8, 11.39 |
| stairs | 9.25, 3.62, 8.8 | 9.25, 7.1, 8.8 |
| stairs | 26, -3.38, 15.95 | 26, 0, 15.95 |
| stairs | -1.5, -3.37, 12.68 | -1.5, 0, 12.68 |
| stairs | 15.95, -3.38, -50.6 | 15.95, 0, -50.6 |
| ladder | 11.27, 0, -43.1 | 9.75, 4.2, -43.1 |
| ladder | 6.6, -3.2, 5.95 | 5.45, 0, 5.6 |
| ChoirFoot | 11.265, 0, -43.1 | 9.75, 4.2, -43.1 |
| ChoirHead | 9.75, 4.2, -43.1 | 11.265, 0, -43.1 |
| TowerLadder_Foot | 5.4, 0, 42.1 | 5.4, 6.2, 43.05 |
| TowerLadder_Top | 5.4, 6.2, 43.05 | 5.4, 0, 41.9 |
| TowerLadder_Upper | 6.875, 6.2, 44.7 | 6.8, 12, 46.4 |
| TowerLadder_Head | 6.8, 12, 46.4 | 6.875, 6.2, 44.7 |
| CellarHatch_Up | 6.6, -3.2, 5.95 | 5.45, 0, 5.6 |
| CellarHatch_Down | 5.45, 0, 5.6 | 6.6, -3.2, 6.1 |
| YardZip | 7.95, 14, 42.85 | 28.9, 0, 42.13 |
| InnZip | 3.25, 14, 42.45 | 1.66, 0, 20.5 |
| BankZip | 2.9, 14, 47.35 | -14.45, 0, 59.1 |
| Climb_Choir | 11.265, 0, -43.1 | 9.75, 4.2, -43.1 |
| Climb_Tower | 5.4, 0, 42.1 | 5.4, 6.2, 43.35 |
| Climb_TowerUpper | 6.875, 6.2, 44.75 | 6.6, 12, 46.5 |
| Climb_CellarHatch | 6.6, -3.2, 5.95 | 5.45, 0, 5.6 |

### map01_kaltenbrunn

| Door | Position | Scrip |
|---|---|---:|
| BlastDoor_F | 210, -12, 240 | 0 |
| BlastDoor_G | 234.5, -12, 232 | 0 |
| BlastDoor_H | 264, -12, 248 | 0 |
| Door_Admin | 190, 0, 175 | 1000 |
| Door_Barracks_B | 230, 0, 190 | 1250 |
| Door_Barracks_C | 182, 0, 182 | 1250 |
| Door_Generator | 230, -12, 222 | 1500 |
| Door_Lab | 250, -12, 232 | 2000 |
| Door_Lift | 215, 0, 196 | 1250 |
| Door_RailYard | 230, 0, 175 | 750 |
| Door_Stairs | 180, 0, 196 | 1500 |

| Travel | From | To |
|---|---|---|
| stairs | 176.3, -0.18, 174.45 | 176.3, 3.8, 174.45 |
| stairs | 210, -18.18, 245.45 | 210, -12, 245.45 |
| stairs | 234.5, -18.19, 241.47 | 234.5, -12, 241.47 |
| stairs | 264, -18.18, 254.96 | 264, -12, 254.96 |
| lift | 215, -12, 201 | 215, 0, 201 |
| HeadframeLadder_Foot | 204.3, 0, 165 | 205.95, 6, 165 |
| HeadframeLadder_Top | 205.75, 6, 165 | 204.1, 0, 165 |
| EastZip | 215.25, 8, 168.3 | 225.68, 0, 176.25 |
| WestZip | 204.75, 8, 168.3 | 194.44, 0, 172.28 |
| Climb_Headframe | 204.3, 0, 165 | 205.95, 6, 165 |
