# Character and creature inventory · Phase 0

Baseline revision `e9dc80cfd`, 14 December 2026. The live actors and the separate gallery share a skeleton but use different meshes and different material, expression and damage paths. The rest of this page records that revision, even after integration.

**How to read the counts.** Paired figures give triangles at highest detail / distinct materials on the base body. Rows labeled with a kit use the post-merge mesh built by the game. Optional gear, temporary effects, additional boss costumes, decals, held items and VFX have separate costs. The numbers here describe the mesh, not the rendered frame. Paths beginning with `people/`, `zombie_base/`, `human_base/`, `cast/` or `winder/` resolve under `assets/ours/characters/`. Individual animation sets use the following conventions.

- **P** — `PersonRig` drives the shared 19-bone ZombieRig with a face driver and six expression shapes. `RemoteBody` supplies third-person movement, pitch, reload, sprint, crouch, downed, purchases, drink, repair, revive and survivor fidgets. `PatronBody` supplies social, seated, fear, fleeing and talking poses. A companion can transition between these paths. Jakub is always living.
- **S** — `SoldierBody` uses the living base on the same rig, driven by the remote puppet and faction outfit data.
- **C** — `CinemaPerson` uses the same rig and timeline-driven gestures, walking, kneeling and head movement. See `gravelight/world/cinema_sets/`.
- **Z** — `ZombieClips` and the state machine under `gravelight/enemies/zombie*.gd` drive ZombieRig. **B** adds boss-specific poses and bone attachments. A fallen named actor can use the risen version of P with Z motion where permitted by the story.
- **G** — gallery-only human clips `stand`, `walk` and `look_around`. Gallery zombies and bosses can use Z, including the installed recordings.

The shared bone order is `Root`, `Hips`, `LeftUpperLeg`, `RightUpperLeg`, `LeftLowerLeg`, `RightLowerLeg`, `LeftFoot`, `RightFoot`, `Spine`, `Chest`, `Neck`, `Head`, `Jaw`, `LeftUpperArm`, `RightUpperArm`, `LeftLowerArm`, `RightLowerArm`, `LeftHand`, `RightHand`. The baseline loaded 134 clips, including 30 recorded conversions. Z uses authored locomotion by default, with recorded locomotion available through `--recorded-zombies`. Selected actions and turns have separate recorded aliases.

## Named people and actors sharing bodies

The 25 source models use `PeopleBodies.mesh()`. Its skin and clothing surfaces have different screen-space simplifications. The last column lists the number of additional index sets for skin / clothing, reported by the runtime merge before the mesh is instanced.

| ID | Name | Role | Live model | Tris / mats | Motion | LODs |
| --- | --- | --- | --- | --- | --- | --- |
| dutch | Sgt. Walter "Dutch" Kowalczyk | squad | `people/char_person_dutch.glb` | 17,432 / 2 | P | 1/5 |
| peg | Lt. Margaret "Peg" Ashworth | squad | `people/char_person_peg.glb` | 19,331 / 2 | P | 1/5 |
| deacon | Cpl. Elijah "Deacon" Brooks | squad | `people/char_person_deacon.glb` | 18,294 / 2 | P | 1/5 |
| wren | Zofia "Wren" Nowak | squad | `people/char_person_wren.glb` | 18,538 / 2 | P | 1/5 |
| jakub | Jakub Ostrowski | jakub | `people/char_person_jakub.glb` | 18,127 / 2 | P | 1/4 |
| rother | Ewald Rother | patron | `people/char_person_rother.glb` | 18,102 / 2 | P | 1/5 |
| kubiak | Franz Kubiak | patron | `people/char_person_kubiak.glb` | 19,450 / 2 | P | 1/6 |
| pohl | Agnes Pohl | patron | `people/char_person_pohl.glb` | 18,944 / 2 | P | 1/4 |
| trudi | Trudi Hanke | patron | `people/char_person_trudi.glb` | 19,450 / 2 | P | 1/5 |
| sobotta | Willi Sobotta | patron | `people/char_person_sobotta.glb` | 19,450 / 2 | P | 1/5 |
| wiesner | Konrad Wiesner | survivor | `people/char_person_wiesner.glb` | 17,744 / 2 | P | 1/5 |
| brandt | Hedwig Brandt | survivor | `people/char_person_brandt.glb` | 19,450 / 2 | P | 1/5 |
| kroll | Ida Kroll | survivor | `people/char_person_kroll.glb` | 18,783 / 2 | P | 1/5 |
| cousin_hammer | The Hammer (Cousin 1) | cousin | `people/char_person_cousin_hammer.glb` | 19,449 / 2 | P + B | 1/5 |
| cousin_reach | The Reach (Cousin 2) | cousin | `people/char_person_cousin_reach.glb` | 19,450 / 2 | P + B | 2/5 |
| cousin_alix | Alix, the Third Hand (Cousin 3) | cousin | `people/char_person_cousin_alix.glb` | 19,447 / 2 | P + B | 2/5 |
| ammer | Fw. August "Gustl" Ammer | companion | `people/char_person_ammer.glb` | 19,450 / 2 | P | 1/4 |
| petersen | Hinnerk Petersen | companion | `people/char_person_petersen.glb` | 17,968 / 2 | P | 1/5 |
| jette | Henriette "Jette" Maurer | companion | `people/char_person_jette.glb` | 18,078 / 2 | P | 1/5 |
| teller | Erwin Lassmann | bank | `people/char_person_teller.glb` | 19,450 / 2 | P | 2/5 |
| teller_jessen | Karl Jessen | bank | `people/char_person_teller_jessen.glb` | 19,450 / 2 | P | 2/5 |
| teller_ruhland | Ilse Ruhland | bank | `people/char_person_teller_ruhland.glb` | 19,449 / 2 | P | 2/4 |
| teller_pruitt | Pvt. Eugene Pruitt | bank | `people/char_person_teller_pruitt.glb` | 19,450 / 2 | P | 2/5 |
| ogpohl | Obergefreiter Pohl | crew | `people/char_person_ogpohl.glb` | 19,448 / 2 | P | 1/5 |
| selwyn | Flt Lt Harry Selwyn | pilot | `people/char_person_selwyn.glb` | 18,302 / 2 | P | 1/5 |

Distinct NPC identities can point to the same source body. The inn's Agnes Pohl and the wireless operator Obergefreiter Pohl have different IDs. The extra named `pohl` uses the latter. Companion IDs from `companions.json` are trudi, ammer, petersen, jette.

| Source | ID | Name | Live model | Tris / mats | Motion |
| --- | --- | --- | --- | --- | --- |
| map00 | wiesner | Konrad Wiesner | `people/char_person_wiesner.glb` | 17,744 / 2 | P |
| map00 | brandt | Hedwig Brandt | `people/char_person_brandt.glb` | 19,450 / 2 | P |
| map00 | kroll | Ida Kroll | `people/char_person_kroll.glb` | 18,783 / 2 | P |
| map01 | bartsch | Paul Bartsch | `people/char_person_wiesner.glb` | 17,744 / 2 | P |
| map01 | lenz | Martha Lenz | `people/char_person_pohl.glb` | 18,944 / 2 | P |
| map01 | schramm | Hedda Schramm | `people/char_person_trudi.glb` | 19,450 / 2 | P |
| map02 | kahlke | Hinrich Kahlke | `people/char_person_ammer.glb` | 19,450 / 2 | P |
| map02 | pietsch | Jonas Pietsch | `people/char_person_ogpohl.glb` | 19,448 / 2 | P |
| extra | ruhland | Ilse Ruhland | `people/char_person_teller_ruhland.glb` | 19,449 / 2 | P |
| extra | riedl | Anselm Riedl, on the engine-room intercom | `people/char_person_wiesner.glb` | 17,744 / 2 | P |
| extra | miners | Alois Brzezina and two miners | `people/char_person_rother.glb` | 18,102 / 2 | P |
| extra | miner_b | Alois Brzezina and two miners | `people/char_person_sobotta.glb` | 19,450 / 2 | P |
| extra | miner_c | Alois Brzezina and two miners | `people/char_person_petersen.glb` | 17,968 / 2 | P |
| extra | medic | Matthias Roth, medic | `people/char_person_wiesner.glb` | 17,744 / 2 | P |
| extra | radio | Marta Seidl, switchboard operator | `people/char_person_brandt.glb` | 19,450 / 2 | P |
| extra | deserter | Gerd Lanz, a deserter | `people/char_person_kubiak.glb` | 19,450 / 2 | P |
| extra | widow | Hanne Ebert, a carter's widow | `people/char_person_pohl.glb` | 18,944 / 2 | P |
| extra | courier | Lotte Hager, a courier | `people/char_person_kroll.glb` | 18,783 / 2 | P |
| extra | pohl | Obergefreiter Pohl, the Kranich's wireless operator | `people/char_person_ogpohl.glb` | 19,448 / 2 | P |
| extra | dee | Sgt. Dee Marchetti, supply | `people/char_person_jette.glb` | 18,078 / 2 | P |
| extra | hale | Mr. Hale, the program | `people/char_person_selwyn.glb` | 18,302 / 2 | P |
| extra | siedlung_father | Erich Wendel, a fitter from Montage 1 | `people/char_person_kubiak.glb` | 19,450 / 2 | P |
| extra | railwayman | Otto Brack, the yard's signalman | `people/char_person_rother.glb` | 18,102 / 2 | P |
| extra | jessen | Zahlmeistersmaat Karl Jessen, the Marinekasse | `people/char_person_teller_jessen.glb` | 19,450 / 2 | P |
| extra | harms | Liese Harms, the night shift | `people/char_person_brandt.glb` | 19,450 / 2 | P |

## Modular bodies

Each row names one source file carrying the body, hair, face parts and several exclusive outfits. The GLB total would overcount invisible kits. The next tables use actual visible body triangles for each build. Every merged kit has two materials and 19 joints. The zombie shader applies infection, wardrobe slots and damage. The living shader uses the human skin texture set. Godot generates LOD index sets per surface at merge time. The source Body_LOD1 and Body_LOD2 are tool references at 50% and 25%, with design distances of 15 m and 35 m. The runtime picks the generated levels by screen coverage.

| Build key | Z / B source | S / C source |
| --- | --- | --- |
| m_thin | `zombie_base/char_zombie_base_m_thin.glb` | `human_base/char_human_base_m_thin.glb` |
| m_medium | `zombie_base/char_zombie_base_m_medium.glb` | `human_base/char_human_base_m_medium.glb` |
| m_heavy | `zombie_base/char_zombie_base_m_heavy.glb` | `human_base/char_human_base_m_heavy.glb` |
| f_thin | `zombie_base/char_zombie_base_f_thin.glb` | `human_base/char_human_base_f_thin.glb` |
| f_medium | `zombie_base/char_zombie_base_f_medium.glb` | `human_base/char_human_base_f_medium.glb` |
| f_heavy | `zombie_base/char_zombie_base_f_heavy.glb` | `human_base/char_human_base_f_heavy.glb` |

| Zombie kit | GLB part | Allowed rolls and triangles | Optional gear | Motion |
| --- | --- | --- | --- | --- |
| soldier | Kit_soldier | m_medium 9,430, m_heavy 9,412 | helmet, sling, armband | Z |
| villager | Kit_villager | m_thin 9,127, m_medium 9,350, m_heavy 9,352, f_thin 10,094, f_medium 10,470, f_heavy 10,491 | cap, scarf, apron | Z |
| miner | Kit_miner | m_medium 9,413, m_heavy 9,394 | lamp_cap, apron | Z |
| labstaff | Kit_labstaff | m_thin 9,231, m_medium 9,430, f_thin 9,472, f_medium 9,810 | goggles, armband | Z |
| technician | Kit_technician | m_thin 8,685, m_medium 8,824, f_thin 8,948, f_medium 9,192 | cap, armband, pack | Z |
| sailor | Kit_sailor | m_thin 9,732, m_medium 9,947 | sailor_cap, collar | Z |
| drowned | Kit_sailor | m_thin 9,732, m_medium 9,947 | sailor_cap, collar, weed | Z |
| drowned_diver | Kit_sailor | m_medium 9,947, m_heavy 9,854 | diver_helmet, weed | Z |
| dockworker | Kit_dockworker | m_medium 9,265, m_heavy 9,249, f_medium 9,633, f_heavy 9,663 | hood, oilskin | Z |
| bellringer | Kit_bellringer | m_thin 9,962 | — | Z |
| nurse | Kit_nurse | f_thin 8,312 | wimple | Z |
| soviet | Kit_soviet | m_thin 9,135, m_medium 9,374, m_heavy 9,371 | ushanka, pilotka, ssh40 | Z |
| soviet_tunic | Kit_soviet_tunic | m_thin 9,527, m_medium 9,767, f_thin 9,769, f_medium 10,095 | pilotka, ssh40 | Z |
| soviet_burial | Kit_soviet_burial | m_thin 10,231, m_medium 10,332 | — | Z |

The two drowned variants reuse the sailor geometry in the drowned palette. Each map draws ordinary Gänger outfits from `enemies.json`. The Returned can override a draw according to the map rules.

| Map | Ordinary horde kits |
| --- | --- |
| Default | soldier, miner, labstaff, villager |
| map00_crossroads | villager, soldier, miner, labstaff |
| map04d_mondlicht | technician, labstaff, soldier |
| map01_kaltenbrunn | soldier, miner, labstaff, technician |
| map02_totenhafen | sailor, dockworker, soldier |
| map04a_thalbach | technician, villager, soldier |
| map04b_kranich | soldier, technician |
| map04c_groomlake | technician, soldier, labstaff, villager |

### Relief and airship crews

The columns above map the build key to the exact source file. `SoldierKits` reuses a faction palette and additional headgear on top of this geometry. Airship crew arrive risen.

| Kit ID | Base kit | Folder | Build and triangles | Motion |
| --- | --- | --- | --- | --- |
| partisan | villager | human_base | m_thin 8,433, m_medium 8,636, f_thin 9,414, f_medium 9,756 | S |
| partisan | soldier | human_base | m_thin 8,466, m_medium 8,586, f_thin 8,735, f_medium 8,956 | S |
| soviet_scout | soldier | human_base | m_thin 8,466, m_medium 8,586, f_thin 8,735, f_medium 8,956 | S |
| volkssturm | villager | human_base | m_thin 8,433, m_medium 8,636 | S |
| commando | soldier | human_base | m_medium 8,586, m_heavy 8,570 | S |
| shore_party | sailor | human_base | m_thin 9,046, m_medium 9,233 | S |
| paratrooper | soldier | human_base | m_medium 8,586, m_heavy 8,570 | S |
| mp | soldier | human_base | m_medium 8,586, m_heavy 8,570 | S |
| airship_crew | soldier | zombie_base | m_medium 9,430, m_heavy 9,412 | Z |

### Cinema-only bodies

These are the looks defined in `cutscenes_lazarus.json`. Stage aliases and reappearances use the same body. A cinema risen soldier uses the medium male soldier in the zombie table.

| Role | Source | Kit | Tris / mats | Extras | Motion |
| --- | --- | --- | --- | --- | --- |
| serafim | `human_base/char_human_base_m_thin.glb` | villager | 8,433 / 2 | cassock, skufia, beard | C |
| volkov_1930 | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | peaked_cap | C |
| volkov_train | `human_base/char_human_base_m_thin.glb` | villager | 8,433 / 2 | — | C |
| volkov_1944 | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | peaked_cap, cape | C |
| brigade_head | `human_base/char_human_base_m_medium.glb` | villager | 8,636 / 2 | leather_cap, armband_red | C |
| brigade_a | `human_base/char_human_base_m_thin.glb` | villager | 8,433 / 2 | cap, armband_red | C |
| brigade_b | `human_base/char_human_base_m_medium.glb` | villager | 8,636 / 2 | budenovka, armband_red | C |
| brigade_c | `human_base/char_human_base_f_thin.glb` | villager | 9,414 / 2 | kerchief, armband_red | C |
| brigade_d | `human_base/char_human_base_m_medium.glb` | villager | 8,636 / 2 | cap, armband_red | C |
| villager_a | `human_base/char_human_base_m_medium.glb` | villager | 8,636 / 2 | — | C |
| villager_b | `human_base/char_human_base_f_thin.glb` | villager | 9,414 / 2 | kerchief | C |
| villager_c | `human_base/char_human_base_m_medium.glb` | villager | 8,636 / 2 | — | C |
| villager_d | `human_base/char_human_base_f_medium.glb` | villager | 9,756 / 2 | kerchief | C |
| villager_e | `human_base/char_human_base_m_thin.glb` | villager | 8,433 / 2 | — | C |
| villager_f | `human_base/char_human_base_f_thin.glb` | villager | 9,414 / 2 | kerchief | C |
| nurse | `human_base/char_human_base_f_thin.glb` | nurse | 7,636 / 2 | kerchief | C |
| ogpu_a | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | coat_long, budenovka | C |
| ogpu_b | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | coat_long, budenovka | C |
| wehrmacht_a | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | helmet | C |
| wehrmacht_b | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | helmet, cape | C |
| rkka_officer_a | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | cape, ushanka | C |
| rkka_officer_b | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | side_cap, cape | C |
| rkka_soldier_a | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | coat_long, ushanka | C |
| rkka_soldier_b | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | side_cap, coat_long | C |
| rkka_soldier_c | `human_base/char_human_base_m_thin.glb` | soldier | 8,466 / 2 | ushanka | C |
| rkka_soldier_d | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | side_cap, coat_long | C |
| reinholt | `human_base/char_human_base_f_thin.glb` | labstaff | 8,792 / 2 | white_coat | C |
| mill_worker | `human_base/char_human_base_m_medium.glb` | technician | 8,109 / 2 | mask | C |
| ramp_crew | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | helmet | C |
| copilot | `human_base/char_human_base_m_medium.glb` | soldier | 8,586 / 2 | leather_cap | C |

## Special forms, bosses and creatures

Gänger, Glasshide, burning and jump-pack overlays inherit the spawned body. Their base cost varies by map and build as shown above. The kit column records the designated kit in `enemies.json` where supplied. Explicit spawn overrides can select a different body. The shield cell hides its humanoid host. The Foreman bypasses the standard Zombie body builder entirely.

| Form | Body source | Base triangles | Mats | Motion |
| --- | --- | --- | --- | --- |
| ganger | zombie_base • map kit | see kit rolls | 2 | Z |
| glasshide | zombie_base • map kit | see kit rolls | 2 | Z |
| bellringer | zombie_base • bellringer | m_thin 9,962 | 2 | Z |
| foreman | `enemies/foreman.gd` | 10622 | 17 | node pivots, scripted walk and actions |
| screamer | zombie_base • nurse | f_thin 8,312 | 2 | B |
| bordschuetze | zombie_base • soldier | m_medium 9,430, m_heavy 9,412 | 2 | Z |
| suited | zombie_base • soldier | m_medium 9,430, m_heavy 9,412 | 2 | Z |
| shield_cell | `enemies/map04/shield_cell.gd` | 4224 | 1 | chest orb, orbit |
| burrower | zombie_base • technician | m_thin 8,685, m_medium 8,824, f_thin 8,948, f_medium 9,192 | 2 | Z |
| canary | zombie_base • labstaff | m_thin 9,231, m_medium 9,430, f_thin 9,472, f_medium 9,810 | 2 | Z |
| jumpjockey | zombie_base • soldier | m_medium 9,430, m_heavy 9,412 | 2 | Z |
| backorder | zombie_base • labstaff | m_thin 9,231, m_medium 9,430, f_thin 9,472, f_medium 9,810 | 2 | Z |
| kielholer | zombie_base • drowned | m_thin 9,732, m_medium 9,947 | 2 | Z |
| kielholer_diver | zombie_base • drowned_diver | m_medium 9,947, m_heavy 9,854 | 2 | Z |
| duesenlaeufer | zombie_base • map kit | see kit rolls | 2 | Z |
| fire_zombie | pooled Gänger + `enemies/fire_zombie.gd` | see kit rolls | 2 | Z |

The Map 03 Slender record is a placeholder referring to the same actor as Map 02. The horse boss has a rider in its second form. The following figures cover the body under each costume.

| Boss table | ID | Source | Tris / mats | Motion |
| --- | --- | --- | --- | --- |
| cousins | cousin_hammer | `people/char_person_cousin_hammer.glb` | 19,449 / 2 | P + B |
| cousins | cousin_reach | `people/char_person_cousin_reach.glb` | 19,450 / 2 | P + B |
| cousins | cousin_alix | `people/char_person_cousin_alix.glb` | 19,447 / 2 | P + B |
| koloss | der_koloss | `zombie_base/char_zombie_base_m_heavy.glb` • soldier | 9,412 / 2 | B |
| map01 | paul | `zombie_base/char_zombie_base_m_heavy.glb` • soldier | 9,412 / 2 | B |
| map02 | the_slender | `zombie_base/char_zombie_base_m_thin.glb` • dockworker | 9,128 / 2 | B |
| map02 | der_kielholer | zombie_base • drowned_diver | m_medium 9,947, m_heavy 9,854 / 2 | B |
| map03 | the_slender | `zombie_base/char_zombie_base_m_thin.glb` • dockworker | 9,128 / 2 | B |
| map04 | kranfuehrer | `zombie_base/char_zombie_base_m_medium.glb` • technician | 8,824 / 2 | B |
| map04 | bordwart | `zombie_base/char_zombie_base_m_thin.glb` • technician | 8,685 / 2 | B |
| map04 | account_manager | `zombie_base/char_zombie_base_f_thin.glb` • villager | 10,094 / 2 | B |
| map04 | testpilot | `zombie_base/char_zombie_base_m_medium.glb` • soldier | 9,430 / 2 | B |
| horse | totenross_fuhrmann | `zombie_base/char_zombie_base_m_medium.glb` • villager | 9,350 / 2 | rider on HorseRig, B on foot |

| Creature | Path | Tris / mats | Skeleton and motion |
| --- | --- | --- | --- |
| Noriker | `gravelight/world/horse/horse_mesh.gd` | 4,840 / 7 | 34 HorseRig joints, HorseGait stand, walk, trot, gallop and scripted reactions |
| Totenross | `gravelight/world/horse/horse_mesh.gd` | 6,194 / 8 | 34 HorseRig joints, HorseGait stand, walk, trot, gallop and scripted reactions |
| Nachtmahr and Snatcher | `assets/ours/world/nachtmahr/model.glb` | 11,934 / 24 | Rigid node pivots, scripted wing, dive, carry and banking motion |

### Additional meshes

| Attachment | Tris / mats | Source |
| --- | --- | --- |
| glass | 232 / 1 | `gravelight/enemies/zombie.gd` |
| glass_arm | 40 / 1 | `gravelight/enemies/zombie.gd` |
| lantern | 168 / 3 | `gravelight/enemies/zombie.gd` |
| suit | 168 / 3 | `gravelight/enemies/zombie.gd` |
| visor_crack | 24 / 1 | `gravelight/enemies/zombie.gd` |
| jetpack | 3,450 / 11 | `assets/ours/world/jetpack/model.glb` |

The suit entry includes the normally hidden visor crack. The separate back pack adds one box. Counts below come from `ZombieBody.zombie_gear_mesh` for both sexes.

| Gear | Attachment | Male tris / mats | Female tris / mats |
| --- | --- | --- | --- |
| apron | Spine | 24 / 1 | 24 / 1 |
| armband | LeftUpperArm | 50 / 2 | 50 / 2 |
| cap | Head | 72 / 1 | 72 / 1 |
| collar | Chest | 24 / 1 | 24 / 1 |
| diver_helmet | Head | 528 / 1 | 528 / 1 |
| goggles | Head | 240 / 1 | 240 / 1 |
| helmet | Head | 332 / 1 | 332 / 1 |
| hood | Head | 132 / 1 | 132 / 1 |
| lamp_cap | Head | 168 / 1 | 168 / 1 |
| oilskin | Spine | 44 / 1 | 44 / 1 |
| pack | Chest | 36 / 1 | 36 / 1 |
| pilotka | Head | 54 / 1 | 54 / 1 |
| sailor_cap | Head | 132 / 1 | 132 / 1 |
| scarf | Chest | 66 / 1 | 66 / 1 |
| sling | Chest | 36 / 1 | 36 / 1 |
| ssh40 | Head | 204 / 1 | 204 / 1 |
| ushanka | Head | 258 / 1 | 258 / 1 |
| weed | Chest | 36 / 1 | 36 / 1 |
| wimple | Head | 48 / 1 | 48 / 1 |

## Gallery upgrades audited at af5960fc6

The gallery commit added one Winder operator plus 88 fitted bodies. All 89 GLBs have one material, one skinned mesh, one embedded base-colour atlas, 19 joints, no embedded animation and no expression morphs. The Winder has no previous dedicated game spawn. The creature entries reuse the three rigs above. The gallery index below is separate from the live model assignments.

### Rebuild recipe

1. Use the project's original reference files in `tools_src/blender/characters/winder/` and `cast/refs/`. The Winder uses front, back, side and two face views. The cast uses 22 four-person A-pose and portrait sheets plus 11 rear sheets. The prompt record is in `cast/designs.json` and facial and garment landmarks in `cast/fits.json`.
2. Run the Blender 5.1 scripts `winder/build.py` and `cast/build_cast.py`. Their source mesh is a set of closed quad-ring lofts around `rig.json` with end caps and separate fingers. The cast fits row spans, garment and head profiles to the references. Cleanup recalculates normals, checks all edges are manifold, rejects tiny faces at or below 1e-10 m² and checks nonnegative normalized weights, up to four influences. The triangle ceilings are 11,000 for the Winder and 11,500 for the fitted cast.
3. Open a rear seam per strip. Place cap triangles inside the UV margins. Blend the reference projections, bake a Cycles emission pass into a padded UV atlas and remove the temporary UV channels. The Winder uses 2,048² with seven pixels of padding and the cast 1,024² with three pixels. One opaque Principled material uses the packed colour image, roughness 0.74, no separate normal or ORM maps. The `.blend` retains editing bone directions.
4. Export glTF binary in metres facing −Z with arms down. Align the export bone axes to identity rest rotations. In Godot, remap named binds to ZombieRig indices. Live action recordings come from the existing local MoCap Online Zombie Starter 2.7 conversion. `tools/blender/zombie_anim_batch.py` retargets onto these rests at 30 fps. Preserve the root track, gait speeds, contacts and event timing from `data/gravelight/zombie_mocap.json`. No animation data needs duplicating in character GLBs.
5. Godot imports the gallery files as PackedScene with unit scale, tangents, generated LODs, shadow meshes, light baking 0, named skins, animation import disabled and embedded image handling 3. These automatic screen-space LODs have no explicit far impostor at baseline. The art bible calls for 50% at 15 m and 25% at 35 m on the horde, with the first hero reduction at 20 m. Assess LODs on the final assembled mesh.

### Fitted models

| Preview ID | Source | Tris / mats | Atlas | Motion |
| --- | --- | --- | --- | --- |
| winder | `winder/char_zombie_winder.glb` | 10,672 / 1 | 2,048² | Z |
| dutch | `cast/char_dutch.glb` | 10,496 / 1 | 1,024² | G |
| peg | `cast/char_peg.glb` | 10,568 / 1 | 1,024² | G |
| deacon | `cast/char_deacon.glb` | 10,256 / 1 | 1,024² | G |
| wren | `cast/char_wren.glb` | 10,328 / 1 | 1,024² | G |
| jakub | `cast/char_jakub.glb` | 10,928 / 1 | 1,024² | G |
| rother | `cast/char_rother.glb` | 10,568 / 1 | 1,024² | G |
| kubiak | `cast/char_kubiak.glb` | 10,256 / 1 | 1,024² | G |
| pohl | `cast/char_pohl.glb` | 10,760 / 1 | 1,024² | G |
| trudi | `cast/char_trudi.glb` | 10,904 / 1 | 1,024² | G |
| sobotta | `cast/char_sobotta.glb` | 10,568 / 1 | 1,024² | G |
| wiesner | `cast/char_wiesner.glb` | 10,568 / 1 | 1,024² | G |
| brandt | `cast/char_brandt.glb` | 10,904 / 1 | 1,024² | G |
| kroll | `cast/char_kroll.glb` | 10,760 / 1 | 1,024² | G |
| ammer | `cast/char_ammer.glb` | 10,928 / 1 | 1,024² | G |
| petersen | `cast/char_petersen.glb` | 10,640 / 1 | 1,024² | G |
| jette | `cast/char_jette.glb` | 10,256 / 1 | 1,024² | G |
| teller | `cast/char_teller.glb` | 10,256 / 1 | 1,024² | G |
| teller_jessen | `cast/char_teller_jessen.glb` | 10,256 / 1 | 1,024² | G |
| teller_ruhland | `cast/char_teller_ruhland.glb` | 10,760 / 1 | 1,024² | G |
| teller_pruitt | `cast/char_teller_pruitt.glb` | 10,184 / 1 | 1,024² | G |
| ogpohl | `cast/char_ogpohl.glb` | 10,496 / 1 | 1,024² | G |
| selwyn | `cast/char_selwyn.glb` | 10,256 / 1 | 1,024² | G |
| riedl | `cast/char_riedl.glb` | 10,256 / 1 | 1,024² | G |
| medic | `cast/char_medic.glb` | 10,256 / 1 | 1,024² | G |
| miners | `cast/char_miners.glb` | 10,748 / 1 | 1,024² | G |
| miner_b | `cast/char_miner_b.glb` | 10,256 / 1 | 1,024² | G |
| miner_c | `cast/char_miner_c.glb` | 10,328 / 1 | 1,024² | G |
| radio | `cast/char_radio.glb` | 11,168 / 1 | 1,024² | G |
| deserter | `cast/char_deserter.glb` | 10,472 / 1 | 1,024² | G |
| widow | `cast/char_widow.glb` | 10,832 / 1 | 1,024² | G |
| courier | `cast/char_courier.glb` | 10,256 / 1 | 1,024² | G |
| dee | `cast/char_dee.glb` | 10,256 / 1 | 1,024² | G |
| hale | `cast/char_hale.glb` | 10,256 / 1 | 1,024² | G |
| siedlung_father | `cast/char_siedlung_father.glb` | 10,256 / 1 | 1,024² | G |
| railwayman | `cast/char_railwayman.glb` | 10,712 / 1 | 1,024² | G |
| harms | `cast/char_harms.glb` | 10,616 / 1 | 1,024² | G |
| bartsch | `cast/char_bartsch.glb` | 10,472 / 1 | 1,024² | G |
| lenz | `cast/char_lenz.glb` | 10,760 / 1 | 1,024² | G |
| schramm | `cast/char_schramm.glb` | 10,760 / 1 | 1,024² | G |
| kahlke | `cast/char_kahlke.glb` | 10,328 / 1 | 1,024² | G |
| pietsch | `cast/char_pietsch.glb` | 10,424 / 1 | 1,024² | G |
| partisan | `cast/char_partisan.glb` | 10,328 / 1 | 1,024² | G |
| soviet_scout | `cast/char_soviet_scout.glb` | 10,496 / 1 | 1,024² | G |
| volkssturm | `cast/char_volkssturm.glb` | 10,928 / 1 | 1,024² | G |
| commando | `cast/char_commando.glb` | 10,496 / 1 | 1,024² | G |
| shore_party | `cast/char_shore_party.glb` | 10,496 / 1 | 1,024² | G |
| paratrooper | `cast/char_paratrooper.glb` | 10,496 / 1 | 1,024² | G |
| mp | `cast/char_mp.glb` | 10,496 / 1 | 1,024² | G |
| soldier | `cast/char_soldier.glb` | 10,856 / 1 | 1,024² | Z |
| villager | `cast/char_villager.glb` | 10,832 / 1 | 1,024² | Z |
| miner | `cast/char_miner.glb` | 10,748 / 1 | 1,024² | Z |
| labstaff | `cast/char_labstaff.glb` | 10,616 / 1 | 1,024² | Z |
| technician | `cast/char_technician.glb` | 10,256 / 1 | 1,024² | Z |
| sailor | `cast/char_sailor.glb` | 10,568 / 1 | 1,024² | Z |
| dockworker | `cast/char_dockworker.glb` | 10,544 / 1 | 1,024² | Z |
| nurse | `cast/char_nurse.glb` | 10,760 / 1 | 1,024² | Z |
| soviet | `cast/char_soviet.glb` | 10,760 / 1 | 1,024² | Z |
| soviet_tunic | `cast/char_soviet_tunic.glb` | 10,496 / 1 | 1,024² | Z |
| soviet_burial | `cast/char_soviet_burial.glb` | 10,472 / 1 | 1,024² | Z |
| fire_zombie | `cast/char_fire_zombie.glb` | 10,256 / 1 | 1,024² | Z |
| drowned | `cast/char_drowned.glb` | 10,496 / 1 | 1,024² | Z |
| drowned_diver | `cast/char_drowned_diver.glb` | 10,832 / 1 | 1,024² | Z |
| bellringer | `cast/char_bellringer.glb` | 10,400 / 1 | 1,024² | Z |
| glasshide | `cast/char_glasshide.glb` | 10,328 / 1 | 1,024² | Z |
| airship_crew | `cast/char_airship_crew.glb` | 10,256 / 1 | 1,024² | Z |
| bordschuetze | `cast/char_bordschuetze.glb` | 10,592 / 1 | 1,024² | Z |
| jumpjockey | `cast/char_jumpjockey.glb` | 10,704 / 1 | 1,024² | Z |
| duesenlaeufer | `cast/char_duesenlaeufer.glb` | 10,944 / 1 | 1,024² | Z |
| suited | `cast/char_suited.glb` | 10,496 / 1 | 1,024² | Z |
| burrower | `cast/char_burrower.glb` | 10,496 / 1 | 1,024² | Z |
| canary | `cast/char_canary.glb` | 10,496 / 1 | 1,024² | Z |
| backorder | `cast/char_backorder.glb` | 10,688 / 1 | 1,024² | Z |
| foreman | `cast/char_foreman.glb` | 11,180 / 1 | 1,024² | Z |
| screamer | `cast/char_screamer.glb` | 10,976 / 1 | 1,024² | Z |
| der_kielholer | `cast/char_der_kielholer.glb` | 10,904 / 1 | 1,024² | Z |
| der_koloss | `cast/char_der_koloss.glb` | 10,256 / 1 | 1,024² | Z |
| cousin_hammer | `cast/char_cousin_hammer.glb` | 10,832 / 1 | 1,024² | Z |
| cousin_reach | `cast/char_cousin_reach.glb` | 10,760 / 1 | 1,024² | Z |
| cousin_alix | `cast/char_cousin_alix.glb` | 11,024 / 1 | 1,024² | Z |
| paul | `cast/char_paul.glb` | 10,256 / 1 | 1,024² | Z |
| kranfuehrer | `cast/char_kranfuehrer.glb` | 10,496 / 1 | 1,024² | Z |
| bordwart | `cast/char_bordwart.glb` | 10,592 / 1 | 1,024² | Z |
| account_manager | `cast/char_account_manager.glb` | 10,760 / 1 | 1,024² | Z |
| testpilot | `cast/char_testpilot.glb` | 10,944 / 1 | 1,024² | Z |
| the_slender | `cast/char_the_slender.glb` | 11,000 / 1 | 1,024² | Z |
| fuhrmann | `cast/char_fuhrmann.glb` | 11,000 / 1 | 1,024² | Z |
| villager_f | `cast/char_villager_f.glb` | 10,904 / 1 | 1,024² | Z |
| ganger | `cast/char_ganger.glb` | 10,256 / 1 | 1,024² | Z |

## Measured clip inventory

Project clips — broken_neck, climb_loop, climb_mantle, crawl_bite, crawl_drag, crawl_idle, crawl_scuttle, death_back, death_crawl, death_faceplant, death_gut, death_head_snap, death_headless, death_knee, death_sit, death_spin, death_tumble, drag_foot_l, drag_foot_r, drop_down, emerge_ceiling, emerge_crawler, emerge_fast, emerge_portal, emerge_roll, emerge_slow, emerge_standard, emerge_wade, fall_crawl, flinch_arm_l, flinch_arm_r, flinch_head, flinch_leg_l, flinch_leg_r, flinch_torso, getup_back, getup_front, grab, hang_arm_l, hang_arm_r, headbutt, hunch, idle, jog_a, jog_a_lean_l, jog_a_lean_r, jog_b, jog_b_lean_l, jog_b_lean_r, knockdown_back, knockdown_front, limp_l, limp_r, lunge, posture_none, run_a, run_a_lean_l, run_a_lean_r, run_b, run_b_lean_l, run_b_lean_r, run_c, run_c_lean_l, run_c_lean_r, shamble_a, shamble_a_lean_l, shamble_a_lean_r, shamble_b, shamble_b_lean_l, shamble_b_lean_r, shamble_c, shamble_c_lean_l, shamble_c_lean_r, sprint_a, sprint_a_lean_l, sprint_a_lean_r, sprint_b, sprint_b_lean_l, sprint_b_lean_r, stagger, swipe_double, swipe_l, swipe_over, swipe_r, swipe_rake_l, swipe_rake_r, tear_rip, tear_slam, tear_wrench, turn_l, turn_r, vault_a, vault_b, walk_a, walk_a_lean_l, walk_a_lean_r, walk_b, walk_b_lean_l, walk_b_lean_r, walk_c, walk_c_lean_l, walk_c_lean_r, window_swipe, window_wait

MoCap Online — mco_attack_arms, mco_attack_loop, mco_chase, mco_chase_knockback, mco_crawl, mco_death_back, mco_death_hit_back, mco_fast_attack, mco_fast_attack_idle, mco_fast_chase, mco_idle, mco_idle_2, mco_idle_to_stand, mco_on_fire, mco_reach, mco_stand_attack, mco_stand_chase, mco_stand_crawl, mco_stand_to_idle, mco_stand_walk, mco_swipe_l, mco_swipe_r, mco_turn_l_45, mco_turn_l_45_yaw, mco_turn_l_90, mco_turn_r_45, mco_turn_r_45_yaw, mco_turn_r_90, mco_walk, mco_walk_knockback

## Reproduce

At the Phase 0 revision with Git LFS assets and Godot imports present, run from the repository root.

```sh
godot --headless --audio-driver Dummy --path . res://tools/audit/actors.tscn
python -I tools/audit/actors.py
```

The scene reads live generated meshes and the animation library into `.smoke_logs/actors_audit.json`. The report generator combines those measurements with the binary glTF accessors, source assignments and import settings. Runtime base meshes and fixed attachments are measured separately to avoid counting the entire wardrobe as one draw.
