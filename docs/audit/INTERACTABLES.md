# Phase 0 · Claude Zombies world interactions

The seven campaign scenes contain **879 interaction nodes**, including **53 wall buys** and **70 perk machines**. The index also lists **103 perk placement anchors**. Some interactions are initially hidden, disabled or mutually exclusive.

The inventory uses the map list in `tools/tests/test_interactable_facing.gd`. It excludes developer test rooms. Each map ran for two process frames with no bots or automatic rounds, a QA profile, perk seed 1944 and an exfil point outside campaign mode. The selected perk at a shuffled anchor can change in another run.

To reproduce on the imported Phase 0 checkout, create `.smoke_logs` and run these from the project root.

```text
godot --headless --audio-driver Dummy --path . res://tools/audit/world_inventory.tscn
python -I tools/audit/world_report.py
```

Triangles use the full-resolution index or vertex arrays of all mesh descendants, including hidden geometry and all MultiMesh copies. Nested interactions have separate rows. Surfaces count slots before instancing. Materials count distinct effective resources per row, including the default if used. These are assembled asset costs. They exclude labels, particles, sprites, decals, lights and collision shapes. Zero means no owned mesh, often because a parent provides the surrounding prop or vehicle. Rows can include merged geometry whose GLB path is lost at runtime. Use the script for those builders.

The measured assemblies have no AnimationPlayer clips. Motion and prompt changes are scripted. Inn survivors and the trapped pilot use the 19-bone runtime rig. Other measured interactions have no skeleton. See [actors](ACTORS.md) for their host models and [items](ITEMS.md) for held and dropped assets.

| Scene | Interactions | Wall buys | Machines | Anchors |
|---|---|---|---|---|
| Map 0 Crossroads Inn | 204 | 11 | 15 | 20 |
| Map 1 Kaltenbrunn | 151 | 10 | 11 | 14 |
| Map 2 Totenhafen | 130 | 10 | 7 | 12 |
| Fernflug Act I, Werk Thalbach (map04a) | 105 | 8 | 9 | 15 |
| Fernflug Act II, der Kranich (map04b) | 105 | 5 | 9 | 14 |
| Fernflug Act III, Groom Lake (map04c) | 106 | 5 | 10 | 15 |
| Fernflug Act IV, Mondlicht (map04d) | 78 | 4 | 9 | 13 |

## Perk cabinets

The model code identifies the source in the index below. `gravelight/world/perk_machine.gd` selects `_build_cabinet` or `_build_procedural`. Costs include the assembled machine. Power and dispensing visuals share the interaction script.

| Name | ID | Shape | Model | Triangles | Materials | Scripted detail |
|---|---|---|---|---|---|---|
| Ironhide Stout | `ironhide_stout` | barrel | M068 | 14900 | 19 | Mascot and steam |
| Second Wind Schnapps | `second_wind` | cabinet | M073 | 9504 | 26 | Turning dome bottle |
| Trigger Tonic | `trigger_tonic` | crate | M074 | 13780 | 19 | Paws and sign |
| Twin Barrel Bitters | `twin_barrel` | twin | M075 | 13832 | 20 | Alternating arms |
| Marathon Malt | `marathon_malt` | teardrop | M069 | 11232 | 18 | Treadmill and rollers |
| Hawkeye Brandy | `hawkeye_brandy` | periscope | M067 | 8668 | 20 | Tracking head |
| Packmule Porter | `packmule_porter` | wagon | M072 | 13564 | 24 | Swinging sign |
| Blastproof Bock | `blastproof_bock` | safe | M066 | 10116 | 21 | Turning wheel |
| Overclock Cordial | `overclock_cordial` | coil | M071 | 14500 | 25 | Coil arcs |
| Skyhook Sekt | `skyhook_sekt` | glider | M065 | 9084 | 16 | `_tick_glider` |
| Magpie Mead | `magpie_mead` | bandit | M065 | 7680 | 19 | `_tick_bandit` |
| Ledger Lager | `ledger_lager` | register | M065 | 11532 | 19 | `_tick_register` |
| Rocket Man | `rocket_man` | rocket | M065 | 7812 | 18 | Shared machine states |
| Cutthroat Kirsch | `cutthroat_kirsch` | reliquary | M065 | 10620 | 19 | Shared machine states |
| Mole Rat Rum | `mole_rat_rum` | pumpbox | M070 | 11156 | 17 | Shared machine states |

## Facing survey

The Fernflug tool samples the saved geometry before map setup. Each row here is a review flag. An uncertain approach or a failed reachability sample alone does not establish a placement defect.

Saved survey results by map and node name (509) — 104 LAYOUT, 392 OK, 8 UNREACHABLE, 5 UNSURE.

Crossroads runtime checks after setup (35) — 35 OK.

The table omits OK and layout-only rows. The runtime checks apply `gravelight/tools_src/interactable_facing.gd` via `check_one` to The Deep, runtime wall buys and other prompts at Y ≤ −8 m, using the live interaction volume. Append `-- --dynamic` to the Godot command to refresh only `.smoke_logs/world_supplement.json`.

| Scene | Node | Flag | Existing test note |
|---|---|---|---|
| map00 | `Gameplay/Crate_GuestBed` | UNSURE | — |
| map00 | `Gameplay/Ho229` | UNREACHABLE | — |
| map00 | `Gameplay/Perk_skyhook_sekt` | UNSURE | — |
| map01 | `Gameplay/Cylinder3` | UNREACHABLE | — |
| map01 | `Gameplay/Radio_radio_admin_fasbender` | UNREACHABLE | — |
| map01 | `Gameplay/Radio_radio_lab_intake` | UNREACHABLE | — |
| map02 | `Gameplay/Door_PenHall_E` | UNREACHABLE | — |
| map02 | `Gameplay/Door_PenHall_W` | UNREACHABLE | — |
| map04a | `Gameplay/AmmoBox_Halle` | UNSURE | See `RUNNER.KNOWN` |
| map04b | `Gameplay/AmmoBox_Galley` | UNSURE | — |
| map04c | `(map04c.json exfil)` | UNSURE | — |
| map04c | `Gameplay/Generator` | UNREACHABLE | See `RUNNER.KNOWN` |
| map04c | `Gameplay/Part_ls_part_cradle_dish_gimbal` | UNREACHABLE | See `RUNNER.KNOWN` |

## Event and profile variants

These are separate measurements of `build_greybox()` on isolated builders. They can overlap the map census. Do not add these costs to the startup counts. For favour items the script's default geometry is the lamp. Conditions, spawn transforms and random drops can vary with the session.

| Variant | Script below `gravelight/` | Where or when | Triangles | Materials | Surfaces | Bones | Clips |
|---|---|---|---|---|---|---|---|
| `boat_key` | `world/map02/boat_key.gd` | map02, Kielholer outcome | 60 | 3 | 5 | 0 | — |
| `favour_bandages` | `world/extra_person.gd` | map01 medic (bandages) at 10, 0, 34.5 | 24 | 2 | 2 | 0 | — |
| `favour_coal` | `world/extra_person.gd` | map04a siedlung_father (coal) at 31, 0, 41.5 | 24 | 2 | 2 | 0 | — |
| `favour_lamp` | `world/extra_person.gd` | map04b ruhland (bordkasse_ledger) at 6.5, 0, 66.5 / map04b riedl (riedl_log) at -7, 0, 47 / map01 miners (lamp) at 4.5, 0, 38 / map00 widow (lamp) at 30.25, 0, 39 / map04c dee (radio_valve) at -37, 0, 75 / map02 harms (lamp) at -27, 0, 7.6 | 36 | 3 | 3 | 0 | — |
| `favour_ledger` | `world/extra_person.gd` | map02 jessen (ledger) at 13, 0, 12.3 | 24 | 2 | 2 | 0 | — |
| `favour_signal` | `world/extra_person.gd` | map04a railwayman (signal) at 36.5, 0, 49 | 36 | 3 | 3 | 0 | — |
| `favour_valve` | `world/extra_person.gd` | map01 radio (valve) at -12.25, 3.8, 11 | 4236 | 2 | 2 | 0 | — |
| `pauls_last_round` | `world/pauls_last_round.gd` | map01, Paul reward | 1536 | 2 | 2 | 0 | — |
| `slender_encounter` | `enemies/homage/slender_encounter.gd` | map02 fuse boxes 16, 0, 37.5 / -12, 0, 38 / 44, 0, 38 | 12 | 1 | 1 | 0 | — |
| `squad_pouch` | `world/squad_pouch.gd` | At a fallen relief squad member | 8460 | 3 | 3 | 0 | — |
| `totenvogel_gondola` | `enemies/totenvogel/totenvogel_gondola.gd` | map00 hatch, ship local 0, 13.9, -12 | 12 | 1 | 1 | 0 | — |
| `totenvogel_light` | `enemies/totenvogel/totenvogel_station.gd` | map00 X, Z -142, 52 / -262, 50 | 1612 | 4 | 4 | 0 | — |
| `totenvogel_station` | `enemies/totenvogel/totenvogel_station.gd` | map00 X, Z -46, 46 | 1692 | 2 | 15 | 0 | — |
| `trial_offer` | `world/map04/trial_offer.gd` | Account Manager drop | 576 | 3 | 8 | 0 | — |
| `watch_room` | `world/watch_room.gd` | Watch room local (−2.4, 1, −4.1), (2.6, 1, 0), (2.4, 1, −4.1) | 12 | 1 | 1 | 0 | — |

Additional inherited and owner visuals in `gravelight/world/`

- `fallen_crate.gd` and `squad_crate.gd` use `ammo_box.gd` at drop sites. The base `assets/ours/world/ammo_crate/model.glb` assembly has 7,984 triangles and 15 materials.
- `weapon_parcel.gd` calls `WeaponModels.build(weapon_id)` at the drop site. See [world item assemblies](ITEMS.md) for each possible payload.
- `companion_talk.gd` and `sherman/sherman_tank.gd` interaction triggers use their owners. The triggers have no independent model, skeleton or clips. `map02/holdout_station.gd` supplies shared behavior for the pump and diesel entries.

## Model and script index

Model codes identify a script and the GLB resources still attached to its descendants. A single builder can produce different shapes. See the individual rows for measured costs. Method names are a source lookup for motion and state changes. Some update prompts only.

| Model | Builder | Attached GLBs | Script hooks |
|---|---|---|---|
| M001 | `gravelight/world/airfield/airfield_generator.gd` | — | No named motion hook |
| M002 | `gravelight/world/airfield/evac_bomber.gd` | — | `_process` |
| M003 | `gravelight/world/airfield/ho229.gd` | `assets/ours/world/ho229/model.glb` | `_refresh`, `flight_start_transform`, `build_flight_model` |
| M004 | `gravelight/world/airfield/ho229_part.gd` | `assets/ours/world/ho229/model.glb` | No named motion hook |
| M005 | `gravelight/world/altar_reliquary.gd` | — | `play_box` |
| M006 | `gravelight/world/ammo_box.gd` | `assets/ours/world/ammo_crate/model.glb` | No named motion hook |
| M007 | `gravelight/world/armorers_bench.gd` | `assets/ours/world/armorers_bench/model.glb` · `assets/third_party/opengameart/tt-m1911/model.glb` | No named motion hook |
| M008 | `gravelight/world/ballast_coffin.gd` | — | `_process` |
| M009 | `gravelight/world/ballast_hook.gd` | — | No named motion hook |
| M010 | `gravelight/world/bank_counter.gd` | — | No named motion hook |
| M011 | `gravelight/world/barricade.gd` | `assets/ours/world/barricade_planks/model.glb` | No named motion hook |
| M012 | `gravelight/world/buildable_part.gd` | — | No named motion hook |
| M013 | `gravelight/world/crucible.gd` | `assets/ours/world/crucible/model.glb` | `_refresh_power`, `_process`, `_quest_glow` |
| M014 | `gravelight/world/deep_bell.gd` | — | `_set_glow`, `refresh` |
| M015 | `gravelight/world/deep_device.gd` | — | No named motion hook |
| M016 | `gravelight/world/deep_passage.gd` | — | `_open`, `_tick` |
| M017 | `gravelight/world/dig_spot.gd` | — | `_process` |
| M018 | `gravelight/world/door.gd` | — | `_refresh_lock_lamp`, `open`, `_net_open`, `_open_visual` |
| M019 | `gravelight/world/door.gd` | `assets/ours/world/barricade_planks/model.glb` · `assets/ours/world/door_kit/model.glb` | See M018 |
| M020 | `gravelight/world/exfil_point.gd` | `assets/ours/world/exfil_beacon/model.glb` | `_refresh_board`, `_process`, `_open_zone_doors`, `_show_end` |
| M021 | `gravelight/world/extra_person.gd` | — | `_physics_process`, `show_item`, `hide_item` |
| M022 | `gravelight/world/field_case.gd` | — | `_open` |
| M023 | `gravelight/world/field_radio.gd` | `assets/ours/world/field_radio/model.glb` | `_process` |
| M024 | `gravelight/world/fine_print_panel.gd` | — | No named motion hook |
| M025 | `gravelight/world/flak_line/flak_emplacement.gd` | — | `_physics_process` |
| M026 | `gravelight/world/gate_door.gd` | `assets/ours/world/door_kit/model.glb` | `_open_visual` |
| M027 | `gravelight/world/horse/horse.gd` | — | `_show_tack`, `_physics_process`, `_process`, `_move`, `_tick_mount`, `_tick_ridden`, `_tick_dismount`, `_tick_home` |
| M028 | `gravelight/world/inn_opening/inn_survivor.gd` | — | `_physics_process`, `show_shot` |
| M029 | `gravelight/world/intel_pickup.gd` | — | No named motion hook |
| M030 | `gravelight/world/jakub_talk.gd` | — | `_physics_process` |
| M031 | `gravelight/world/ladder_climb.gd` | — | `_open`, `_physics_process`, `_tick_hands`, `_tick` |
| M032 | `gravelight/world/lift.gd` | — | `_physics_process` |
| M033 | `gravelight/world/lore_plaque.gd` | — | No named motion hook |
| M034 | `gravelight/world/map02/ballast_dump.gd` | — | No named motion hook |
| M035 | `gravelight/world/map02/cipher_machine.gd` | — | `_lever_anim` |
| M036 | `gravelight/world/map02/diesel_holdout.gd` | — | `_twist_tick`, `_lights` |
| M037 | `gravelight/world/map02/lf_page.gd` | — | `_open` |
| M038 | `gravelight/world/map02/lf_radio.gd` | — | No named motion hook |
| M039 | `gravelight/world/map02/pump_crank.gd` | — | `_twist_tick`, `_process` |
| M040 | `gravelight/world/map02/searchlight.gd` | — | `_process`, `_physics_process`, `_light_zombies` |
| M041 | `gravelight/world/map02/uboat_sail.gd` | — | `_physics_process`, `_flash` |
| M042 | `gravelight/world/map04/account_console.gd` | — | `_refresh` |
| M043 | `gravelight/world/map04/aux_bus.gd` | — | `_process` |
| M044 | `gravelight/world/map04/bomb_rack.gd` | — | `bot_tick` |
| M045 | `gravelight/world/map04/breach_door.gd` | `assets/ours/world/barricade_planks/model.glb` · `assets/ours/world/door_kit/model.glb` | No named motion hook |
| M046 | `gravelight/world/map04/breach_panel.gd` | — | `_process` |
| M047 | `gravelight/world/map04/cage_item.gd` | — | No named motion hook |
| M048 | `gravelight/world/map04/carry_cradle.gd` | — | No named motion hook |
| M049 | `gravelight/world/map04/carry_object.gd` | — | `_process` |
| M050 | `gravelight/world/map04/clip_point.gd` | — | No named motion hook |
| M051 | `gravelight/world/map04/heater_switch.gd` | — | No named motion hook |
| M052 | `gravelight/world/map04/jukebox.gd` | — | `_glow_mat`, `_process` |
| M053 | `gravelight/world/map04/rail_grip.gd` | — | No named motion hook |
| M054 | `gravelight/world/map04/retention_column.gd` | — | No named motion hook |
| M055 | `gravelight/world/map04/shaft_grate_lever.gd` | — | `_process` |
| M056 | `gravelight/world/map04/silo_console.gd` | — | `_refresh` |
| M057 | `gravelight/world/map04/story_radio.gd` | — | No named motion hook |
| M058 | `gravelight/world/map04/tag_slot.gd` | — | No named motion hook |
| M059 | `gravelight/world/map04/tower_ladder.gd` | — | No named motion hook |
| M060 | `gravelight/world/map04/wind_tunnel.gd` | — | `spin_up_once`, `_process`, `_physics_process` |
| M061 | `gravelight/world/map04/wing_chest.gd` | — | `_open` |
| M062 | `gravelight/world/map04/wing_hatch.gd` | — | `set_open` |
| M063 | `gravelight/world/motorcycle/motorcycle.gd` | — | `_physics_process`, `_process`, `_move`, `_tick_mount`, `_tick_ridden`, `_tick_dismount`, `pose` |
| M064 | `gravelight/world/mystery_crate.gd` | `assets/ours/world/requisition_crate/model.glb` | `_on_crate_moved`, `refresh`, `_process`, `show_beam`, `_fx_process`, `_net_open`, `_open_lid`, `_close`, `_show_model` |
| M065 | `gravelight/world/perk_machine.gd` | — | `_refresh_power`, `_process`, `_tick_coil`, `_tick_glider`, `_tick_register`, `_tick_bandit`, `_play_jingle`, `_physics_process`, `_cab_refresh`, `_cab_dispense`, `_cab_idle` |
| M066 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_blastproof_bock/model.glb` | See M065 |
| M067 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_hawkeye_brandy/model.glb` | See M065 |
| M068 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_ironhide_stout/model.glb` | See M065 |
| M069 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_marathon_malt/model.glb` | See M065 |
| M070 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_mole_rat_rum/model.glb` | See M065 |
| M071 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_overclock_cordial/model.glb` | See M065 |
| M072 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_packmule_porter/model.glb` | See M065 |
| M073 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_second_wind/model.glb` | See M065 |
| M074 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_trigger_tonic/model.glb` | See M065 |
| M075 | `gravelight/world/perk_machine.gd` | `assets/ours/world/perk_twin_barrel/model.glb` | See M065 |
| M076 | `gravelight/world/perk_spot.gd` | — | `_refresh` |
| M077 | `gravelight/world/phonograph.gd` | — | `_play_song` |
| M078 | `gravelight/world/power_switch.gd` | `assets/ours/world/power_lever/model.glb` | `_refresh_lamps`, `_light_zone`, `_light_one` |
| M079 | `gravelight/world/pylon.gd` | — | `_process`, `_open_vault` |
| M080 | `gravelight/world/quest_interact.gd` | — | No named motion hook |
| M081 | `gravelight/world/quest_note.gd` | — | No named motion hook |
| M082 | `gravelight/world/quest_pickup.gd` | — | No named motion hook |
| M083 | `gravelight/world/quest_radio.gd` | — | `_process` |
| M084 | `gravelight/world/revive_point.gd` | — | `_physics_process` |
| M085 | `gravelight/world/rocket/launch_desk.gd` | — | `_zone_opened`, `_process` |
| M086 | `gravelight/world/story_prop.gd` | — | No named motion hook |
| M087 | `gravelight/world/switchboard.gd` | — | No named motion hook |
| M088 | `gravelight/world/trap_lever.gd` | — | `_process` |
| M089 | `gravelight/world/trapped_pilot.gd` | — | `_process`, `_idle_line` |
| M090 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` | No named motion hook |
| M091 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-bar-m1918/model.glb` | See M090 |
| M092 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-bren/model.glb` | See M090 |
| M093 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-fg42/model.glb` | See M090 |
| M094 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-gewehr-43/model.glb` | See M090 |
| M095 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-m1-carbine/model.glb` | See M090 |
| M096 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-m1897-trench-gun/model.glb` | See M090 |
| M097 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-mosin-nagant/model.glb` | See M090 |
| M098 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-mp40/model.glb` | See M090 |
| M099 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-springfield-m1903/model.glb` | See M090 |
| M100 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-sten/model.glb` | See M090 |
| M101 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/opengameart/tt-stg44/model.glb` | See M090 |
| M102 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/sketchfab/kar98k-dsamuta/model.glb` | See M090 |
| M103 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/sketchfab/m1-garand-sky-hunter/model.glb` | See M090 |
| M104 | `gravelight/world/wall_buy.gd` | `assets/ours/world/wall_mount/model.glb` · `assets/third_party/sketchfab/thompson-artem-goyko/model.glb` | See M090 |
| M105 | `gravelight/world/weapon_locker.gd` | — | `_process`, `_refresh_card` |
| M106 | `gravelight/world/workbench.gd` | — | `_refresh_parts` |
| M107 | `gravelight/world/zip_line.gd` | — | `top_open`, `is_open`, `_physics_process`, `_tick` |
| M108 | `gravelight/world/zip_line_foot.gd` | — | No named motion hook |

## Placements

Paths are relative to the map root. World positions are X, Y, Z in metres rounded to the nearest millimetre. Yaw is the node's Y Euler angle in degrees. A wall buy includes the mounted display, backing and any owned chalk geometry. Use the model index above to resolve the source for every row.

### Map 0 Crossroads Inn

`gravelight/maps/map00_crossroads/map00.tscn`

#### map00 · Wall buys (11)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | 18, 8.6, 0.19 | -180 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_frag` | `frag` | 23.81, 8.6, 7.8 | 90 | M090 | 4548 | 7 | 14 | 0 |
| `Gameplay/WallBuy_gewehr43` | `gewehr43` | 11.09, -1.7, 6.6 | -90 | M094 | 13714 | 7 | 16 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | 0.19, 1.5, 3.1 | -90 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_m1_garand` | `m1_garand` | 23.81, 1.5, 4 | 90 | M103 | 42136 | 8 | 12 | 0 |
| `Gameplay/WallBuy_mp40` | `mp40` | 0.19, 5.3, 3.4 | -90 | M098 | 27356 | 7 | 16 | 0 |
| `Gameplay/WallBuy_sten` | `sten` | 18.93, -1.7, 0.19 | -180 | M100 | 21914 | 7 | 14 | 0 |
| `Gameplay/WallBuy_stg44` | `stg44` | 90.46, 1.5, 28.3 | -90 | M101 | 35994 | 7 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | 22, 1.5, 34.19 | -180 | M104 | 42336 | 18 | 32 | 0 |
| `Gameplay/WallBuy_trench_gun` | `trench_gun` | 4.66, 1.5, 29.5 | -90 | M096 | 31208 | 7 | 14 | 0 |
| `WallBuys/WallBuy_bowie` | `bowie` | 24.66, -1.7, -17 | 90 | M090 | 3868 | 11 | 18 | 0 |

#### map00 · Machines (15)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | 14.6, 0, 33.275 | 0 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_cutthroat_kirsch` | `cutthroat_kirsch` | 27.2, 0.3, -48.975 | -180 | M065 | 10620 | 19 | 19 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | 1.1, 0, 0.575 | -180 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 4.25, 0, 39.5 | -90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | 25.95, -3.2, 36.375 | 0 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_magpie_mead` | `magpie_mead` | 15, -3.2, 0.575 | -180 | M065 | 7680 | 19 | 24 | 0 |
| `Gameplay/Perk_marathon_malt` | `marathon_malt` | 23.3, -3.2, 12.5 | 90 | M069 | 11232 | 18 | 24 | 0 |
| `Gameplay/Perk_mole_rat_rum` | `mole_rat_rum` | 21.46, -10, 8.1 | 90 | M070 | 11156 | 17 | 22 | 0 |
| `Gameplay/Perk_overclock_cordial` | `overclock_cordial` | 16.55, 3.8, 2.8 | -90 | M071 | 14500 | 25 | 31 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 31.75, -3.2, 30.325 | 0 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_rocket_man` | `rocket_man` | 119.2, 0, 26.2 | 90 | M065 | 7812 | 18 | 18 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | 12.5, 3.5, 33.45 | 0 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_skyhook_sekt` | `skyhook_sekt` | 33.45, 0, 46 | 90 | M065 | 9084 | 16 | 17 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | 16, 7.1, 9.425 | 0 | M074 | 13780 | 19 | 24 | 0 |
| `Gameplay/Perk_twin_barrel` | `twin_barrel` | 42.3, -3.2, 38.45 | 0 | M075 | 13832 | 20 | 27 | 0 |

#### map00 · Perk anchors (20)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_Church` | `Church` | 27.2, 0.3, -48.7 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_attic` | `attic` | 16, 7.1, 9.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_bay` | `bay` | 41.35, -3.2, 25.95 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_behind_stable` | `behind_stable` | 26.35, 0, 31.9 | -90 | M076 | 3108 | 9 | 9 | 0 |
| `Gameplay/PerkSpot_carters_road` | `carters_road` | 15, 0, 48.9 | -180 | M076 | 3108 | 9 | 9 | 0 |
| `Gameplay/PerkSpot_dynamo` | `dynamo` | 42.3, -3.2, 38.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_guest_hall` | `guest_hall` | 20.6, 3.8, 9.03 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_guest_room` | `guest_room` | 16.85, 3.8, 2.8 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_hayloft` | `hayloft` | 12.5, 3.5, 33.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lager` | `lager` | 25.95, -3.2, 36.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_launch_bunker` | `launch_bunker` | 119.05, 0, 26.2 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_old_vault_north` | `old_vault_north` | 15, -3.2, 0.85 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_old_vault_south` | `old_vault_south` | 23.15, -3.2, 12.5 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_stable` | `stable` | 14.6, 0, 33.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_taproom_nook` | `taproom_nook` | 1.1, 0, 0.85 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_vault_east` | `vault_east` | 35.15, -3.2, 20.9 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_vault_south` | `vault_south` | 31.75, -3.2, 30.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_yard_east` | `yard_east` | 33.2, 0, 46 | 90 | M076 | 3108 | 9 | 9 | 0 |
| `Gameplay/PerkSpot_yard_west` | `yard_west` | 4.25, 0, 39.5 | -90 | M076 | 3108 | 9 | 9 | 0 |
| `TheDeep/PerkSpot_Chapel` | `chapel` | 21.16, -10, 8.1 | 90 | M076 | 2724 | 10 | 10 | 0 |

#### map00 · Other interactions (178)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | -4.5, 0, 58.25 | -180 | M010 | 0 | 0 | 0 | 0 |
| `Case_Archive` | — | 117.68, 1.05, 24.54 | 0 | M022 | 204 | 7 | 10 | 0 |
| `Case_Cache` | — | 27.42, -9.09, 20.94 | -180 | M022 | 204 | 7 | 10 | 0 |
| `Case_Crew` | — | -82.57, 0.71, 18.15 | 90 | M022 | 240 | 9 | 12 | 0 |
| `Case_Crypt` | — | 20.07, -3.2, -51.12 | 0 | M022 | 204 | 7 | 10 | 0 |
| `Case_Dispatch` | — | -119.37, 0.89, 25.3 | 0 | M022 | 204 | 7 | 10 | 0 |
| `Case_Stores` | — | 24.12, -3.2, -15.43 | -90 | M022 | 204 | 7 | 10 | 0 |
| `Case_Survey` | — | 16.14, -17.97, 7.06 | 0 | M022 | 204 | 7 | 10 | 0 |
| `Case_Watch` | — | 89.94, 1.02, 28.62 | -90 | M022 | 204 | 7 | 10 | 0 |
| `EvacBomber` | — | -106.24, 0, 23.8 | 0 | M002 | 8724 | 15 | 25 | 0 |
| `ExfilPoint` | — | 18, 0, 32 | 0 | M020 | 6640 | 8 | 8 | 0 |
| `FlakLine/Flak_airfield` | `airfield` | -50, 0, 14 | -180 | M025 | 19044 | 19 | 155 | 0 |
| `FlakLine/Flak_east` | `east` | 54, 0, -22 | -180 | M025 | 19548 | 19 | 155 | 0 |
| `FlakLine/Flak_inn` | `inn` | 3, 0, -22 | -180 | M025 | 19212 | 19 | 155 | 0 |
| `Gameplay/AirfieldGenerator` | — | -97, 0, 32 | 0 | M001 | 828 | 6 | 6 | 0 |
| `Gameplay/AmmoBox_Airfield` | — | -75, 0, 11.7 | -180 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Cellar` | — | 14.6, -3.2, 15.5 | 0 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Grounds` | — | 38.4, 0, 26 | 20 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Rocket` | — | 112.2, 0, 21.95 | -180 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Stable` | — | 4.98, 0, 32 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Taproom` | — | 4.24, 0, 6.3 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/ArmorersBench` | — | 4.66, 0, 26.5 | -90 | M007 | 13029 | 20 | 24 | 0 |
| `Gameplay/Crate_GuestBed` | — | 22, 3.8, 0.8 | -180 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Hearth` | — | 22.9, 0, 14 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_TackRoom` | — | 22.9, 0, 31.5 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Well` | — | 13.5, 0, 42 | 90 | M064 | 22984 | 39 | 69 | 0 |
| `Gameplay/Crucible` | — | 37.5, -3.2, 31.95 | -180 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | 36.88, -2.78, 32.765 | -180 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/Door_Airfield` | `door_airfield` | -20, 0, 30 | -90 | M026 | 1772 | 7 | 27 | 0 |
| `Gameplay/Door_Cellar` | `door_cellar` | 24, 0, 11.5 | 90 | M019 | 4624 | 9 | 25 | 0 |
| `Gameplay/Door_Dynamo` | `door_dynamo` | 34, -3.2, 35.4 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Front` | `door_front` | 20, 0, 0 | 0 | M026 | 528 | 3 | 6 | 0 |
| `Gameplay/Door_Gate` | `door_gate` | 18, 0, 48 | 0 | M026 | 1772 | 7 | 27 | 0 |
| `Gameplay/Door_Hangar2` | `door_hangar2` | -106, 0, 28.825 | 0 | M019 | 4624 | 9 | 25 | 0 |
| `Gameplay/Door_Kirche` | `door_kirche` | 15, 0, -41.7 | 0 | M026 | 528 | 3 | 6 | 0 |
| `Gameplay/Door_KircheTower` | `door_kirche_tower` | 4.7, 0, -49.4 | 0 | M026 | 528 | 3 | 6 | 0 |
| `Gameplay/Door_Kirchhof` | `door_kirchhof` | 15, 0, -30 | 0 | M026 | 1772 | 7 | 27 | 0 |
| `Gameplay/Door_KirchhofEast` | `door_kirchhof_east` | 40, 0, -30 | 0 | M026 | 1772 | 7 | 27 | 0 |
| `Gameplay/Door_Krypta` | `door_krypta` | 13, 0, -50.6 | 90 | M026 | 528 | 3 | 6 | 0 |
| `Gameplay/Door_Lager` | `door_lager` | 26, -3.2, 31 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_OldCellar` | `door_old_cellar` | 0, 0, 9.05 | 90 | M019 | 4624 | 9 | 25 | 0 |
| `Gameplay/Door_Rocket` | `door_rocket` | 60, 0, 40 | 90 | M026 | 1772 | 7 | 27 | 0 |
| `Gameplay/Door_Stable` | `door_stable` | 20, 0, 16 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Tunnel` | `door_tunnel` | 21.7, -3.2, 0 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Upstairs` | `door_upstairs` | 6, 0, 14.9 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Yard` | `door_yard` | 8, 0, 34 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/FieldRadio` | `map00_radio` | 3.7, 2, 4.9 | -90 | M023 | 4360 | 15 | 15 | 0 |
| `Gameplay/Ho229` | — | -72, 0, 19 | -180 | M003 | 68492 | 40 | 225 | 0 |
| `Gameplay/Ho229Part_ho_canopy` | `af_ho_canopy` | -55.5, 0, 43.2 | 0 | M004 | 3590 | 7 | 8 | 0 |
| `Gameplay/Ho229Part_ho_engine_l` | `af_ho_engine_l` | -112, 0, 19 | 0 | M004 | 5108 | 15 | 23 | 0 |
| `Gameplay/Ho229Part_ho_engine_r` | `af_ho_engine_r` | -158, 0, 55 | 90 | M004 | 5108 | 15 | 23 | 0 |
| `Gameplay/Ho229Part_ho_main_gear` | `af_ho_main_gear` | -87, 0, 42.5 | 0 | M004 | 4476 | 8 | 31 | 0 |
| `Gameplay/Ho229Part_ho_nose_gear` | `af_ho_nose_gear` | -15.2, 0, 25.3 | 0 | M004 | 2144 | 8 | 17 | 0 |
| `Gameplay/InnSurvivors/Survivor_brandt` | — | 15.35, 3.8, 3.4 | 90 | M028 | 20866 | 8 | 24 | 19 |
| `Gameplay/InnSurvivors/Survivor_kroll` | — | 12.6, 3.8, 0.75 | -180 | M028 | 20067 | 7 | 22 | 19 |
| `Gameplay/InnSurvivors/Survivor_wiesner` | — | 8.55, 3.8, 1.8 | -90 | M028 | 18932 | 8 | 23 | 19 |
| `Gameplay/Kellerschalter` | — | 40.5, -2.9, 31.35 | -180 | M078 | 8172 | 18 | 21 | 0 |
| `Gameplay/NoteA` | — | 12.5, 1.51, 0.55 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/NoteB` | — | 11, 4.31, 0.85 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/NoteC` | — | 8, 3.51, 29 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | 14.02, 0, 33.275 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | 14.6, 0, 33.275 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_cutthroat_kirsch/FinePrintPanel` | `cutthroat_kirsch` | 26.72, 0.3, -48.975 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_cutthroat_kirsch/MakersPlatePlaque` | — | 27.2, 0.3, -48.975 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | 1.58, 0, 0.575 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | 1.1, 0, 0.575 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 3.65, 0, 39.5 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 4.25, 0, 39.5 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | 25.42, -3.2, 36.375 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | 25.95, -3.2, 36.375 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_magpie_mead/FinePrintPanel` | `magpie_mead` | 15.48, -3.2, 0.575 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_magpie_mead/MakersPlatePlaque` | — | 15, -3.2, 0.575 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_marathon_malt/FinePrintPanel` | `marathon_malt` | 23.3, -3.2, 13.03 | -180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_marathon_malt/MakersPlatePlaque` | — | 23.3, -3.2, 12.5 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_mole_rat_rum/FinePrintPanel` | `mole_rat_rum` | 21.46, -10, 7.67 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_mole_rat_rum/MakersPlatePlaque` | — | 21.46, -10, 8.1 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_overclock_cordial/FinePrintPanel` | `overclock_cordial` | 16.55, 3.8, 2.37 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_overclock_cordial/MakersPlatePlaque` | — | 16.55, 3.8, 2.8 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 32.63, -3.2, 30.325 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 31.75, -3.2, 30.325 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_rocket_man/FinePrintPanel` | `rocket_man` | 119.2, 0, 25.67 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_rocket_man/MakersPlatePlaque` | — | 119.2, 0, 26.2 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | 12.93, 3.5, 33.45 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | 12.5, 3.5, 33.45 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_skyhook_sekt/FinePrintPanel` | `skyhook_sekt` | 33.45, 0, 46.43 | -180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_skyhook_sekt/MakersPlatePlaque` | — | 33.45, 0, 46 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | 16.53, 7.1, 9.425 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | 16, 7.1, 9.425 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_twin_barrel/FinePrintPanel` | `twin_barrel` | 41.67, -3.2, 38.45 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_twin_barrel/MakersPlatePlaque` | — | 42.3, -3.2, 38.45 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/TrappedPilot` | — | 43.019, 0.247, 1.073 | 28 | M089 | 19490 | 8 | 23 | 19 |
| `Gameplay/W_ATT_E` | — | 24, 7.1, 4.5 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_ATT_W` | — | 0, 7.1, 4.5 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_CEL_COAL` | — | 3.45, -1.3, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_CEL_VAULT` | — | 24, -1.3, 1.8 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_HALLE2_N` | — | -110, 0, 11 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_KIR_N` | — | 10, 0, -51.75 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_KIR_S` | — | 21.5, 0, -41.85 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_KIR_TURM` | — | 2.25, 0, -46.8 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_STB_LOFT` | — | 22, 3.5, 34 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_STB_N1` | — | 9, 0, 22 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_STB_N2` | — | 14, 0, 22 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_STB_S` | — | 12, 0, 34 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_TAP_E` | — | 24, 0, 8 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_TAP_N1` | — | 7, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_TAP_N2` | — | 17, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_TAP_W` | — | 0, 0, 6 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_UP_R1` | — | 4, 3.8, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_UP_R3` | — | 20, 3.8, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_YARD_E` | — | 34, 0, 41 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_YARD_S1` | — | 9, 0, 48 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_YARD_S2` | — | 27, 0, 48 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_YARD_W` | — | 2, 0, 41 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Horses/YardHorse/Use` | — | 24.15, 0, 37.2 | 0 | M027 | 0 | 0 | 0 | 0 |
| `Horses/YardHorse_Tack` | — | 25.77, 0, 35.95 | 0 | M027 | 276 | 6 | 8 | 0 |
| `Intel_INT_M0_01` | `INT_M0_01` | 39.583, 0, -43.873 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M0_03` | `INT_M0_03` | 3.075, -10, 19.504 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M0_07` | `INT_M0_07` | 40.282, 0, -8.726 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Jakub/Revive` | — | 1.25, -3.2, 4.9 | 90 | M084 | 0 | 0 | 0 | 0 |
| `Jakub/Talk` | — | 1.25, -3.2, 4.9 | 90 | M030 | 0 | 0 | 0 | 0 |
| `Ladders/CellarHatch_Down` | — | 5.45, 0, 5.6 | -180 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CellarHatch_Up` | — | 6.6, -3.2, 5.95 | -180 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/ChoirFoot` | — | 11.265, 0, -43.1 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/ChoirHead` | — | 9.75, 4.2, -43.1 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/TowerLadder_Foot` | — | 5.4, 0, 42.1 | 0 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/TowerLadder_Head` | — | 6.8, 12, 46.4 | -180 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/TowerLadder_Top` | — | 5.4, 6.2, 43.05 | -180 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/TowerLadder_Upper` | — | 6.875, 6.2, 44.7 | 0 | M031 | 0 | 0 | 0 | 0 |
| `LaunchDesk` | — | 116.62, 0, 27.04 | 0 | M085 | 384 | 4 | 4 | 0 |
| `Motorcycles/Krad/Use` | — | 27.5, 0, -3.6 | 25 | M063 | 0 | 0 | 0 | 0 |
| `Person_courier/Talk` | — | 21, 0, 51.5 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_deserter/Talk` | — | 7, 3.5, 24 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_widow/Talk` | — | 21, 3.8, 6.75 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_FRONT_REPORT` | `ARC_LZ_FRONT_REPORT` | 14, 0, 45.5 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP00` | `ARC_LZ_SER_DIARY_MAP00` | 31.5, -3.45, 21 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M0_09` | `INT_M0_09` | 7.95, 1.1, 6.9 | -90 | M086 | 1440 | 10 | 10 | 0 |
| `Story_INT_M0_10` | `INT_M0_10` | 19.7, 0.75, 5 | 90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M0_11` | `INT_M0_11` | 1.5, 5.22, 5.15 | -180 | M086 | 1464 | 13 | 13 | 0 |
| `Story_INT_M0_12` | `INT_M0_12` | 22.3, 4.28, 3.8 | 90 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M0_13` | `INT_M0_13` | 30, -1.65, 22.65 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M0_14` | `INT_M0_14` | 17.2, 1.75, 15.85 | 0 | M086 | 1032 | 8 | 8 | 0 |
| `Story_INT_MARKE_POSTER` | `INT_MARKE_POSTER` | 13, 1.85, 15.85 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `TheDeep/Bell_0` | — | 21.23, -10, 10.91 | -90 | M014 | 888 | 4 | 5 | 0 |
| `TheDeep/Bell_1` | — | 18, -19, 21.28 | -180 | M014 | 900 | 4 | 5 | 0 |
| `TheDeep/Bell_2` | — | 26, -27, 8 | 0 | M014 | 888 | 4 | 5 | 0 |
| `TheDeep/Dig_0` | — | 7.4, -10, 7.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_1` | — | -0.6, -10, 7.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_2` | — | 15.4, -10, 15.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_3` | — | 24, -10, 15.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_4` | — | 23.4, -10, 20.2 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_5` | — | 12.6, -19, 15.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_6` | — | 15.4, -19, 15.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_7` | — | 28.6, -19, 7.4 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Dig_8` | — | 28.6, -27, 9.2 | 0 | M017 | 312 | 2 | 11 | 0 |
| `TheDeep/Story_INT_M0_DEEP_DRAWING` | `INT_M0_DEEP_DRAWING` | 21.74, -8.7, 12.4 | 90 | M086 | 1464 | 13 | 13 | 0 |
| `TheDeep/Story_INT_M0_DEEP_LETTER` | `INT_M0_DEEP_LETTER` | 0.25, -8.97, 15.15 | -180 | M086 | 576 | 6 | 6 | 0 |
| `TheDeep/TallyAmmo` | — | 1.8, -10, 21.2 | 0 | M006 | 7984 | 15 | 15 | 0 |
| `TheDeep/arch_down` | — | 1.1, -3.2, 10 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/arch_up` | — | 1.04, -10, 10 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/charge_arch` | — | 3.16, -3.2, 11.89 | 0 | M015 | 180 | 2 | 15 | 0 |
| `TheDeep/charge_winze` | — | 20.76, -19, 11.89 | 0 | M015 | 180 | 2 | 15 | 0 |
| `TheDeep/deep_light` | — | 2, -19, 6.6 | 0 | M015 | 0 | 0 | 0 | 0 |
| `TheDeep/deep_record` | — | 29.04, -27, 11.55 | 0 | M015 | 0 | 0 | 0 | 0 |
| `TheDeep/lift_down` | — | 0, -10, 20 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/lift_up` | — | 0, -19, 20 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/ossuary_down` | — | 28, -3.2, -46.8 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/ossuary_up` | — | 27.47, -10, -46.8 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/well_down` | — | 10, 0, 40.35 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/well_up` | — | 10, -10, 42 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/winze_down` | — | 26, -19, 10 | 0 | M016 | 0 | 0 | 0 | 0 |
| `TheDeep/winze_up` | — | 26, -27, 10 | 0 | M016 | 0 | 0 | 0 | 0 |
| `WeaponLocker` | — | 24.25, 0, 22.15 | -180 | M105 | 1032 | 7 | 7 | 0 |
| `ZipLines/BankZip` | — | 2.9, 14, 47.35 | -45 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/BankZip/Foot` | — | -14.45, 0, 59.1 | 0 | M108 | 0 | 0 | 0 | 0 |
| `ZipLines/InnZip` | — | 3.25, 14, 42.45 | -135 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/InnZip/Foot` | — | 1.66, 0, 20.5 | 0 | M108 | 0 | 0 | 0 | 0 |
| `ZipLines/YardZip` | — | 7.95, 14, 42.85 | 135 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/YardZip/Foot` | — | 28.9, 0, 42.13 | 0 | M108 | 0 | 0 | 0 | 0 |

### Map 1 Kaltenbrunn

`gravelight/maps/map01_kaltenbrunn/map01.tscn`

#### map01 · Wall buys (10)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | -15.83, -10.5, 78 | -90 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_etool` | `etool` | 51, -10.5, 81.83 | 0 | M090 | 1028 | 10 | 16 | 0 |
| `Gameplay/WallBuy_frag` | `frag` | 59.83, 1.5, 42 | 90 | M090 | 4548 | 7 | 14 | 0 |
| `Gameplay/WallBuy_gewehr43` | `gewehr43` | -12, 1.5, 8.17 | -180 | M094 | 13714 | 7 | 16 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | 8, 1.5, 10.02 | -180 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_m1_carbine` | `m1_carbine` | 33, 1.5, 10.02 | -180 | M095 | 15438 | 7 | 14 | 0 |
| `Gameplay/WallBuy_mosin_nagant` | `mosin_nagant` | 40.19, 1.5, 29.07 | -90 | M097 | 11922 | 7 | 14 | 0 |
| `Gameplay/WallBuy_mp40` | `mp40` | 59.83, 1.5, 36 | 90 | M098 | 27356 | 7 | 16 | 0 |
| `Gameplay/WallBuy_stg44` | `stg44` | 56, -10.5, 81.83 | 0 | M101 | 35994 | 7 | 16 | 0 |
| `Gameplay/WallBuy_trench_gun` | `trench_gun` | -4, 1.5, 32.17 | -180 | M096 | 31208 | 7 | 14 | 0 |

#### map01 · Machines (11)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | 70, -12, 60.675 | -180 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | 68, -12, 81.475 | 0 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 40.8, 0, 16.6 | -90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | -15.2, 0, 11 | -90 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_marathon_malt` | `marathon_malt` | 20.66, 0, 54.2 | -90 | M069 | 11232 | 18 | 24 | 0 |
| `Gameplay/Perk_overclock_cordial` | `overclock_cordial` | 60.25, -12, 60.45 | -180 | M071 | 14500 | 25 | 31 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 34, -12, 60.625 | -180 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | -15.5, 0, 14 | -90 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_skyhook_sekt` | `skyhook_sekt` | 34.5, -18, 101.6 | -180 | M065 | 9084 | 16 | 17 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | 24, 0, 32.525 | -180 | M074 | 13780 | 19 | 24 | 0 |
| `Gameplay/Perk_twin_barrel` | `twin_barrel` | 2, -12, 60.5 | -180 | M075 | 13832 | 20 | 27 | 0 |

#### map01 · Perk anchors (14)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_admin_upper` | `admin_upper` | -0.83, 3.8, 29 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_chapel_ne` | `chapel_ne` | 34, -12, 60.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_chapel_nw` | `chapel_nw` | 2, -12, 60.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_gen_north` | `gen_north` | 70, -12, 60.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_gen_south` | `gen_south` | 68, -12, 81.2 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lab_hall_east` | `lab_hall_east` | 96, -12, 88.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lab_hall_west` | `lab_hall_west` | 55, -12, 88.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lab_south` | `lab_south` | 64, -12, 97.2 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lift_house` | `lift_house` | 20.81, 0, 54.2 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_mess_east` | `mess_east` | 32, 0, 32.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_mess_west` | `mess_west` | 24, 0, 32.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_pay_office` | `pay_office` | -15.2, 0, 14 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_railyard_west` | `railyard_west` | 40.8, 0, 16.6 | -90 | M076 | 3108 | 9 | 9 | 0 |
| `Gameplay/PerkSpot_stairs_foot` | `stairs_foot` | -4.82, -12, 56.5 | 90 | M076 | 2724 | 10 | 10 | 0 |

#### map01 · Other interactions (130)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | -12.9, 0, 18.25 | 90 | M010 | 0 | 0 | 0 | 0 |
| `ExfilPoint` | — | 24.4, 0, 2.4 | -180 | M020 | 6640 | 8 | 8 | 0 |
| `Gameplay/Altar` | — | 12, -12, 81.8 | 0 | M005 | 0 | 0 | 0 | 0 |
| `Gameplay/AmmoBox_Barracks` | — | -1.6, 0, 32.48 | -180 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_LabWing` | — | 83.5, -12, 95 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_RailYard` | — | 40.48, 0, 32.5 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_SaltChapel` | — | 39.43, -12, 78.5 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Yard` | — | 20, 0, 31.52 | 0 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/ArmorersBench` | — | 12.01, 0, 8.8 | -90 | M007 | 13029 | 20 | 24 | 0 |
| `Gameplay/Crate_Boxcar` | — | 54.6, 0, 24 | 90 | M064 | 22984 | 39 | 69 | 0 |
| `Gameplay/Crate_Fasbender` | — | 76, -12, 83.4 | -180 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_GenCatwalk` | — | 82.6, -12, 78 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Mess` | — | 34, 0, 41 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_SideAltar` | — | 38.2, -12, 82 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crucible` | — | 46.2, -18, 124 | 90 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | 45.385, -17.58, 123.38 | 90 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/Cylinder1` | — | 12.25, 1, 7 | 0 | M082 | 576 | 4 | 4 | 0 |
| `Gameplay/Cylinder2` | — | -15.3, -9.5, 82.7 | 0 | M082 | 576 | 4 | 4 | 0 |
| `Gameplay/Cylinder3` | — | 100.2, -11, 86.8 | 0 | M082 | 576 | 4 | 4 | 0 |
| `Gameplay/Door_Admin` | `door_a_c` | 0, 0, 25 | 90 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_Barracks_B` | `door_barracks` | 40, 0, 40 | 90 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_Barracks_C` | `door_barracks` | -8, 0, 32 | 0 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_Generator` | `door_gen` | 40, -12, 72 | 90 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_Lab` | `door_lab` | 60, -12, 82 | 0 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_Lift` | `door_lift` | 25, 0, 46 | 0 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_RailYard` | `door_a_b` | 40, 0, 25 | 90 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Door_Stairs` | `door_stairs` | -10, 0, 46 | 0 | M019 | 4768 | 9 | 25 | 0 |
| `Gameplay/Hauptschalter` | — | 46.5, -11.7, 61.2 | -180 | M078 | 8172 | 18 | 21 | 0 |
| `Gameplay/InnSurvivors/Survivor_bartsch` | — | -13.6, 3.8, 13.6 | 90 | M028 | 18932 | 8 | 23 | 19 |
| `Gameplay/InnSurvivors/Survivor_lenz` | — | -11, 3.8, 9 | 0 | M028 | 20228 | 7 | 22 | 19 |
| `Gameplay/InnSurvivors/Survivor_schramm` | — | -2.2, 3.8, 10.4 | -90 | M028 | 20854 | 7 | 23 | 19 |
| `Gameplay/Lever_Chandelier` | `chandelier` | 14.5, -12, 61.8 | -180 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_LiveWire` | `live_wire` | 73.5, -12, 76.5 | 0 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_OreCart` | `ore_cart` | 41, 0, 46.6 | 0 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lift/Cage/Control_cage` | — | 26.85, 1.2, 51 | -90 | M032 | 804 | 7 | 7 | 0 |
| `Gameplay/Lift/Control_bottom` | — | 26.6, -10.8, 54.4 | -180 | M032 | 804 | 7 | 7 | 0 |
| `Gameplay/Lift/Control_top` | — | 27.6, 1.2, 48.6 | 0 | M032 | 804 | 7 | 7 | 0 |
| `Gameplay/Part_tg_part_bell_boxcar` | `boxcar` | 55, 0, 21 | 0 | M012 | 1536 | 3 | 3 | 0 |
| `Gameplay/Part_tg_part_bell_locomotive_cab` | `locomotive_cab` | 52.5, 0, 41.2 | 0 | M012 | 1536 | 3 | 3 | 0 |
| `Gameplay/Part_tg_part_bell_signal_box` | `signal_box` | 56.8, 0, 46 | 0 | M012 | 1536 | 3 | 3 | 0 |
| `Gameplay/Part_tg_part_crank_bell_tower_base` | `bell_tower_base` | 4.5, -12, 88.6 | 0 | M012 | 768 | 4 | 4 | 0 |
| `Gameplay/Part_tg_part_crank_confessional` | `confessional` | -14, -12, 82.7 | 0 | M012 | 768 | 4 | 4 | 0 |
| `Gameplay/Part_tg_part_crank_sacristy` | `sacristy` | 36.5, -12, 88.6 | 0 | M012 | 768 | 4 | 4 | 0 |
| `Gameplay/Part_tg_part_frame_mess_stage` | `mess_stage` | 38.6, 0, 33.6 | 0 | M012 | 1800 | 4 | 4 | 0 |
| `Gameplay/Part_tg_part_frame_quartermaster_cage` | `quartermaster_cage` | -14.6, 0, 33.6 | 0 | M012 | 1800 | 4 | 4 | 0 |
| `Gameplay/Part_tg_part_frame_top_bunk` | `top_bunk` | -10.5, 1.8, 42 | 0 | M012 | 1800 | 4 | 4 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | 69.42, -12, 60.675 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | 70, -12, 60.675 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | 68.48, -12, 81.475 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | 68, -12, 81.475 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 40.8, 0, 17.2 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 40.8, 0, 16.6 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | -15.605, 0, 11 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | -15.2, 0, 11 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_marathon_malt/FinePrintPanel` | `marathon_malt` | 20.66, 0, 53.67 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_marathon_malt/MakersPlatePlaque` | — | 20.66, 0, 54.2 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_overclock_cordial/FinePrintPanel` | `overclock_cordial` | 60.25, -12, 60.12 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_overclock_cordial/MakersPlatePlaque` | — | 60.25, -12, 60.45 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 34.88, -12, 60.625 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 34, -12, 60.625 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | -15.5, 0, 13.57 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | -15.5, 0, 14 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_skyhook_sekt/FinePrintPanel` | `skyhook_sekt` | 34.5, -18, 101.22 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_skyhook_sekt/MakersPlatePlaque` | — | 34.5, -18, 101.6 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | 23.47, 0, 32.525 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | 24, 0, 32.525 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_twin_barrel/FinePrintPanel` | `twin_barrel` | 1.37, -12, 60.5 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_twin_barrel/MakersPlatePlaque` | — | 2, -12, 60.5 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Phonograph` | — | -14, 3.8, 30 | -90 | M077 | 3600 | 9 | 9 | 0 |
| `Gameplay/Pylon_A` | — | 20, 0, 21.5 | -180 | M079 | 13360 | 11 | 11 | 0 |
| `Gameplay/Pylon_F` | — | -2, -12, 84 | 90 | M079 | 13360 | 11 | 11 | 0 |
| `Gameplay/Pylon_H` | — | 60, -12, 95 | 0 | M079 | 13360 | 11 | 11 | 0 |
| `Gameplay/Radio_radio_admin_fasbender` | — | -14.2, 4.6, 10.5 | -90 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_admin_switch` | — | -1.6, 2.2, 30.2 | 0 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_chapel_confessional` | — | -14.3, -12, 85.2 | -90 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_gen_foreman_desk` | — | 82, -11.1, 61.2 | -180 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_lab_intake` | — | 71.2, -11.1, 93.7 | 0 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_mess_kitchen` | — | 37, 1, 45.1 | 0 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Radio_radio_rail_signalbox` | — | 58.6, 1, 46 | 90 | M083 | 2292 | 9 | 9 | 0 |
| `Gameplay/Switchboard` | — | -3.5, 0, 29.5 | 0 | M087 | 28680 | 9 | 9 | 0 |
| `Gameplay/Tag_KB4471` | — | 80, -10.6, 97.4 | 0 | M082 | 2076 | 1 | 1 | 0 |
| `Gameplay/W_A_E` | — | 40, 0, 7 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_N1` | — | 8, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_N2` | — | 32, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_W` | — | 0, 0, 4 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_N1` | — | 45, 0, 14 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_N2` | — | 55, 0, 14 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_S` | — | 50, 0, 48 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_BAL` | — | 0, 3.8, 14 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_N` | — | -8, 0, 8 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_UN` | — | -8, 3.8, 8 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_S1` | — | -2, 0, 46 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_S2` | — | 14, 0, 46 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_W` | — | -16, 0, 39 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E` | — | 30, 0, 51 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_N` | — | 8, -12, 60 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_S1` | — | -6, -12, 90 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_S2` | — | 32, -12, 90 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_W` | — | -16, -12, 72 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_N1` | — | 52, -12, 60 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_N2` | — | 76, -12, 60 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_H_E1` | — | 102, -12, 85 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_H_E2` | — | 102, -12, 95 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_H_N` | — | 93, -12, 82 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_H_S` | — | 56, -12, 98 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/Workbench` | — | 41.65, -12, 62 | -180 | M106 | 11952 | 15 | 29 | 0 |
| `Horses/YardHorse/Use` | — | 37.65, 0, 19 | -90 | M027 | 0 | 0 | 0 | 0 |
| `Horses/YardHorse_Tack` | — | 38.9, 0, 20.62 | -90 | M027 | 276 | 6 | 8 | 0 |
| `Intel_INT_M1_02` | `INT_M1_02` | 54.04, -12, 80.75 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M1_03` | `INT_M1_03` | 65.231, -8.2, 95.859 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M1_11` | `INT_M1_11` | -6.464, 0, 29.811 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M1_14` | `INT_M1_14` | 9.328, 3.5, 5.641 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_M1_19` | `INT_M1_19` | 0.736, 2.3, 60.725 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Ladders/HeadframeLadder_Foot` | — | 14.3, 0, 15 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/HeadframeLadder_Top` | — | 15.75, 6, 15 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Person_medic/Talk` | — | -7.75, 0, 42 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_miners/Talk` | — | -13, -12, 74 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_radio/Talk` | — | -3.5, 0, 28.3 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_LAB_REPORT_1` | `ARC_LZ_LAB_REPORT_1` | 72, -11, 83 | 90 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP01` | `ARC_LZ_SER_DIARY_MAP01` | 44, -18, 121.5 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_STAUB_MEMO_1` | `ARC_LZ_STAUB_MEMO_1` | 76, -9.5, 81.45 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_ARC_LZ_STAUB_MEMO_2` | `ARC_LZ_STAUB_MEMO_2` | -0.45, 1.5, 21.5 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_ARC_LZ_STAUB_MEMO_3` | `ARC_LZ_STAUB_MEMO_3` | 46, -10.2, 60.6 | -180 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M1_FENSKE_LEDGER` | `INT_M1_FENSKE_LEDGER` | -14.55, 0.03, 12.6 | -90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_MARKE_JAKUB` | `INT_MARKE_JAKUB` | -8, -6.5, 46.15 | -180 | M086 | 1464 | 13 | 13 | 0 |
| `WeaponLocker` | — | 12.02, 0, 4.5 | -90 | M105 | 1032 | 7 | 7 | 0 |
| `ZipLines/EastZip` | — | 25.25, 8, 18.3 | 90 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/EastZip/Foot` | — | 35.68, 0, 26.25 | 0 | M108 | 0 | 0 | 0 | 0 |
| `ZipLines/WestZip` | — | 14.75, 8, 18.3 | -90 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/WestZip/Foot` | — | 4.44, 0, 22.28 | 0 | M108 | 0 | 0 | 0 | 0 |

### Map 2 Totenhafen

`gravelight/maps/map02_totenhafen/map02.tscn`

#### map02 · Wall buys (10)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | -4.73, 1.5, 70 | -90 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_bren` | `bren` | -19.81, 1.5, 42.52 | -90 | M092 | 15474 | 7 | 16 | 0 |
| `Gameplay/WallBuy_etool` | `etool` | 61.83, 1.5, 20 | 90 | M090 | 1028 | 10 | 16 | 0 |
| `Gameplay/WallBuy_frag` | `frag` | -0.17, 1.5, 26 | 90 | M090 | 4548 | 7 | 14 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | 9.83, 1.5, 13.5 | 90 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_m1_carbine` | `m1_carbine` | 20.83, 1.5, 5 | 90 | M095 | 15438 | 7 | 14 | 0 |
| `Gameplay/WallBuy_mp40` | `mp40` | 32.17, 1.5, 20 | -90 | M098 | 27356 | 7 | 16 | 0 |
| `Gameplay/WallBuy_stg44` | `stg44` | 32.17, 1.5, 24 | -90 | M101 | 35994 | 7 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | 18.83, 1.5, 50 | 90 | M104 | 42336 | 18 | 32 | 0 |
| `Gameplay/WallBuy_trench_gun` | `trench_gun` | -0.17, 1.5, 22 | 90 | M096 | 31208 | 7 | 14 | 0 |

#### map02 · Machines (7)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | 40, 0, 0.8 | -180 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 51.4, 7, 36.3 | 90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | -19.365, 0, 74 | -90 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_marathon_malt` | `marathon_malt` | 0.71, 0, 9 | -90 | M069 | 11232 | 18 | 24 | 0 |
| `Gameplay/Perk_overclock_cordial` | `overclock_cordial` | 42.9, 7, 36.7 | -90 | M071 | 14500 | 25 | 31 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | -26, 0, 0.9 | -180 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | -7, 0, 0.585 | -180 | M074 | 13780 | 19 | 24 | 0 |

#### map02 · Perk anchors (12)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_cannery_north` | `cannery_north` | -7, 0, 0.86 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_cannery_passage` | `cannery_passage` | -5, 0, 29.3 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_crane_office` | `crane_office` | 43.6, 0, 56.1 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_infirmary` | `infirmary` | -26, 0, 0.9 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_north_apron` | `north_apron` | 18, 0, 33.72 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_pier0_wall` | `pier0_wall` | -19.14, 0, 74 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_quay_cannery_wall` | `quay_cannery_wall` | 0.86, 0, 9 | -90 | M076 | 3108 | 9 | 9 | 0 |
| `Gameplay/PerkSpot_signal_east` | `signal_east` | 51.4, 7, 36.3 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_signal_west` | `signal_west` | 42.9, 7, 36.7 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_workshop_lathe` | `workshop_lathe` | 57.5, 0, 0.86 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_workshop_north` | `workshop_north` | 40, 0, 0.8 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_workshop_west` | `workshop_west` | 32.8, 0, 8 | -90 | M076 | 2724 | 10 | 10 | 0 |

#### map02 · Other interactions (113)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | 44.9, 0, 58.85 | 0 | M010 | 0 | 0 | 0 | 0 |
| `ExfilPoint` | — | 7, 0, 35 | -180 | M020 | 6640 | 8 | 8 | 0 |
| `Gameplay/AmmoBox_Cannery` | — | -29.52, 0, 18 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_PenHallEast` | — | 51.52, 0, 77 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_PenHallWest` | — | 0, 0, 33.33 | -180 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Workshop` | — | 61.5, 0, 13 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/ArmorersBench` | — | 16.3, 0, 17.16 | -180 | M007 | 13029 | 20 | 24 | 0 |
| `Gameplay/BallastDump` | — | 14.5, 0, 1.2 | 0 | M034 | 24 | 1 | 2 | 0 |
| `Gameplay/BallastHook` | — | 40, 0, 60 | 0 | M009 | 540 | 6 | 12 | 0 |
| `Gameplay/CipherMachine` | — | 45.6, 7, 35.6 | 0 | M035 | 2352 | 4 | 7 | 0 |
| `Gameplay/CipherMachine/Wheel0` | — | 45.3, 7, 35.6 | 0 | M035 | 0 | 0 | 0 | 0 |
| `Gameplay/CipherMachine/Wheel1` | — | 45.55, 7, 35.6 | 0 | M035 | 0 | 0 | 0 | 0 |
| `Gameplay/CipherMachine/Wheel2` | — | 45.8, 7, 35.6 | 0 | M035 | 0 | 0 | 0 | 0 |
| `Gameplay/Coffin_0` | — | 36.5, 0, 40 | 0 | M008 | 156 | 5 | 13 | 0 |
| `Gameplay/Coffin_1` | — | 50, 0, 70 | 0 | M008 | 156 | 5 | 13 | 0 |
| `Gameplay/Coffin_2` | — | 56, 0, 22.5 | 0 | M008 | 156 | 5 | 13 | 0 |
| `Gameplay/Crate_Hut` | — | 16.6, 0, 11.4 | -180 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Pier0` | — | -18.5, 0, 81 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Pumps` | — | 42, -3, 79 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Teletype` | — | 49.4, 7, 34.6 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Warheads` | — | 58.6, 0, 19 | -180 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crucible` | — | 7, -2, 40 | -180 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | 6.38, -1.58, 40.815 | -180 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/CurtainLever` | — | 17, 0, 82.6 | -180 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/Diesel_inj_battery` | — | 41, -3, 76 | 0 | M036 | 36 | 2 | 3 | 0 |
| `Gameplay/Diesel_inj_injector` | — | 58, 0, 8.4 | 0 | M036 | 12 | 1 | 1 | 0 |
| `Gameplay/Diesel_inj_sequence` | — | 7, -2, 76 | -180 | M036 | 72 | 6 | 6 | 0 |
| `Gameplay/Door_Cannery` | `door_cannery` | 0, 0, 15 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Gangway` | `door_gangway` | 14, 0, 58 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_PenHall_E` | `door_penhall` | 44, 0, 31.5 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_PenHall_W` | `door_penhall` | -10, 0, 31.5 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Pumps` | `door_pumps` | 49, 0, 42 | 0 | M019 | 4816 | 9 | 25 | 0 |
| `Gameplay/Door_Signal` | `door_signal` | 42, 7, 34 | 90 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_Workshop` | `door_workshop` | 32, 0, 15 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/InnSurvivors/Survivor_kahlke` | — | 53.5, 0, 17.4 | 150 | M028 | 20638 | 8 | 23 | 19 |
| `Gameplay/InnSurvivors/Survivor_pietsch` | — | 55.8, 0, 17.3 | 126 | M028 | 20624 | 8 | 22 | 19 |
| `Gameplay/KeySlot` | — | 46.9, 7, 33.7 | -180 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/Lever_CraneDrop` | `crane_drop` | 44.6, 0, 53.4 | 90 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_Grille` | `live_wire` | 44, -3, 50.7 | -180 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_Trolley` | `ore_cart` | 48, 0, 29.6 | 0 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/LogPage_INT_M2_LOG_1` | `INT_M2_LOG_1` | 8.8, -2, 51 | 0 | M037 | 960 | 10 | 10 | 0 |
| `Gameplay/LogPage_INT_M2_LOG_2` | `INT_M2_LOG_2` | 4.8, -2, 50.6 | 0 | M037 | 960 | 10 | 10 | 0 |
| `Gameplay/LogPage_INT_M2_LOG_3` | `INT_M2_LOG_3` | 46, 0, 51.4 | 0 | M037 | 960 | 10 | 10 | 0 |
| `Gameplay/LogPage_INT_M2_LOG_4` | `INT_M2_LOG_4` | 33, -3, 52 | 0 | M037 | 960 | 10 | 10 | 0 |
| `Gameplay/Part_undertow_head_tool_wall` | `tool_wall` | 61.2, 0, 12 | 0 | M012 | 1128 | 4 | 4 | 0 |
| `Gameplay/Part_undertow_head_warhead_cage` | `warhead_cage` | 57, 0, 18.6 | 0 | M012 | 1128 | 4 | 4 | 0 |
| `Gameplay/Part_undertow_pump_pens_desk` | `pens_desk` | 50.6, -3, 61.2 | 0 | M012 | 1104 | 4 | 4 | 0 |
| `Gameplay/Part_undertow_pump_pens_pump1` | `pens_pump1` | 37, -3, 72.6 | 0 | M012 | 1104 | 4 | 4 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | 40, 0, 0.445 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | 40, 0, 0.8 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 52, 7, 36.3 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 51.4, 7, 36.3 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | -19.365, 0, 74.53 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | -19.365, 0, 74 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_marathon_malt/FinePrintPanel` | `marathon_malt` | 0.71, 0, 8.47 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_marathon_malt/MakersPlatePlaque` | — | 0.71, 0, 9 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_overclock_cordial/FinePrintPanel` | `overclock_cordial` | 42.57, 7, 36.7 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_overclock_cordial/MakersPlatePlaque` | — | 42.9, 7, 36.7 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | -26, 0, 0.57 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | -26, 0, 0.9 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | -7.53, 0, 0.585 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | -7, 0, 0.585 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/PumpCrank` | — | 51.4, 0, 43.2 | -90 | M039 | 4144 | 2 | 5 | 0 |
| `Gameplay/Pumpenschalter` | — | 50.9, -2.7, 70 | 90 | M078 | 8172 | 18 | 21 | 0 |
| `Gameplay/Radio_radio_cannery` | — | -3, 0, 9 | 90 | M038 | 48 | 4 | 4 | 0 |
| `Gameplay/Radio_radio_uboat` | — | 8.9, -2, 54.5 | -90 | M038 | 48 | 4 | 4 | 0 |
| `Gameplay/Radio_radio_workshop` | — | 56, 0, 26.6 | -180 | M038 | 48 | 4 | 4 | 0 |
| `Gameplay/Searchlight` | — | 47.2, 7, 37.3 | -180 | M040 | 1612 | 4 | 4 | 0 |
| `Gameplay/UboatSail` | — | 8.6, 1, 59.6 | -90 | M041 | 4108 | 2 | 2 | 0 |
| `Gameplay/W_A_N1` | — | 10, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_N2` | — | 24, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_S1` | — | 6, 0, 30 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_S2` | — | 26, 0, 30 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_N` | — | -22, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_W1` | — | -30, 0, 12 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_W2` | — | -30, 0, 24 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_E1` | — | 62, 0, 10 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_E2` | — | 62, 0, 22 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_N` | — | 47, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_N1` | — | -16, 0, 33 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_N2` | — | 11, 0, 33 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_N3` | — | 30, 0, 33 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_N1` | — | 45, 7, 33 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_N2` | — | 49, 7, 33 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/Workbench_Undertow` | — | 43.1, 0, 53.6 | 90 | M106 | 9036 | 19 | 30 | 0 |
| `Intel_INT_GEN_01` | `INT_GEN_01` | 8.886, 1, 41.325 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_03` | `INT_GEN_03` | 8.573, 0, 2.094 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_04` | `INT_GEN_04` | 32.921, 0, 76.187 | 0 | M029 | 24 | 2 | 2 | 0 |
| `Ladders/CatwalkE_Down` | — | 50.75, 4, 72 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CatwalkE_Up` | — | 49.415, 0, 72 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CatwalkN_Down` | — | 15, 4, 34.25 | 0 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CatwalkN_Up` | — | 15, 0, 35.585 | -180 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CatwalkW_Down` | — | -18.75, 4, 55.5 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CatwalkW_Up` | — | -17.415, 0, 55.5 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/EngineHatch_Down` | — | 7, 1, 82.1 | 0 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/EngineHatch_Up` | — | 7, -2, 82.6 | 0 | M031 | 0 | 0 | 0 | 0 |
| `Person_harms/Talk` | — | -1.9, 0, 10.4 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_jessen/Talk` | — | 47.1, 0, 59 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_LAB_INVENTORY` | `ARC_LZ_LAB_INVENTORY` | 57, 0, 19 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP02` | `ARC_LZ_SER_DIARY_MAP02` | 42, 0, 52 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M2_01` | `INT_M2_01` | -28.6, 0.55, 7.8 | -90 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M2_02` | `INT_M2_02` | 50.8, -2.2, 63 | 90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M2_03` | `INT_M2_03` | 43.97, 1.5, 54 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M2_04` | `INT_M2_04` | 47, 8.6, 33.2 | -180 | M086 | 1032 | 8 | 8 | 0 |
| `Story_INT_M2_DRAWING` | `INT_M2_DRAWING` | 18.8, 1.2, 29.97 | 0 | M086 | 1464 | 13 | 13 | 0 |
| `Story_INT_M2_HALE_TELEGRAM` | `INT_M2_HALE_TELEGRAM` | 50.65, 7.785, 34.25 | 90 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M2_PAYSLIP` | `INT_M2_PAYSLIP` | -2.8, 0.855, 9.05 | -180 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M2_RATION_BOOK` | `INT_M2_RATION_BOOK` | 46.6, 7.856, 34.4 | -180 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M2_SAILOR_LETTER` | `INT_M2_SAILOR_LETTER` | 25.5, 0.01, 1.2 | 90 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_MARKE_MEDIC` | `INT_MARKE_MEDIC` | -28.6, 0.55, 5 | -90 | M086 | 960 | 10 | 10 | 0 |
| `WeaponLocker` | — | 12, 0, 17.17 | -180 | M105 | 1032 | 7 | 7 | 0 |
| `ZipLines/SignalZip` | — | 48.6, 9, 40.8 | 0 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/SignalZip/Foot` | — | 40.629, 0, 48.956 | 0 | M108 | 0 | 0 | 0 | 0 |

### Fernflug Act I, Werk Thalbach (map04a)

`gravelight/maps/map04_fernflug/map04a.tscn`

#### map04a · Wall buys (8)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | -0.17, 1.5, 114 | 90 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_fg42` | `fg42` | 22.25, 1.5, 117.81 | 0 | M093 | 34222 | 7 | 16 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | 12.17, 1.5, 6 | -90 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_m1_carbine` | `m1_carbine` | 36, 1.5, 29.83 | 0 | M095 | 15438 | 7 | 14 | 0 |
| `Gameplay/WallBuy_m1_garand` | `m1_garand` | 26.17, 1.5, 90 | -90 | M103 | 42136 | 8 | 12 | 0 |
| `Gameplay/WallBuy_mp40` | `mp40` | 39.83, 1.5, 50 | 90 | M098 | 27356 | 7 | 16 | 0 |
| `Gameplay/WallBuy_stg44` | `stg44` | -0.17, 1.5, 80 | 90 | M101 | 35994 | 7 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | -10, 1.5, 59.83 | 0 | M104 | 42336 | 18 | 32 | 0 |

#### map04a · Machines (9)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | -20, 0, 149.25 | 0 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | 29.525, 0, 195 | 90 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 0.75, 0, 42.5 | -90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | -59.475, 0, 87.25 | -90 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_marathon_malt` | `marathon_malt` | -69.4, 0, 186.25 | -90 | M069 | 11232 | 18 | 24 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 0.7, 0, 126 | -90 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | 36, 0, 30.55 | -180 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | -10, 0, 109.425 | 0 | M074 | 13780 | 19 | 24 | 0 |
| `Gameplay/Perk_twin_barrel` | `twin_barrel` | 5.4, 0, 99.45 | 0 | M075 | 13832 | 20 | 27 | 0 |

#### map04a · Perk anchors (15)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_bahnhof_shed` | `bahnhof_shed` | 36, 0, 30.85 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_bahnhof_w` | `bahnhof_w` | 0.75, 0, 42.5 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_halle_e` | `halle_e` | 29.25, 0, 195 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_halle_w` | `halle_w` | -69.25, 0, 186.25 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_kantine` | `kantine` | -0.875, 0, 56 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_kirchplatz` | `kirchplatz` | 5.4, 0, 99.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_kirchplatz_w` | `kirchplatz_w` | 0.75, 0, 76 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_montage` | `montage` | -10, 0, 109.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_montage_w` | `montage_w` | -59.25, 0, 87.25 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_pruefstand_e` | `pruefstand_e` | -20, 0, 149.125 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_pruefstand_w` | `pruefstand_w` | -40, 0, 149.125 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_siedlung` | `siedlung` | 0.85, 0, 22 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_windkanal` | `windkanal` | 0.875, 0, 126 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_windkanal_w` | `windkanal_w` | 0.75, 0, 107.75 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_yardmaster` | `yardmaster` | 3.6, 0, 57.225 | 0 | M076 | 2724 | 10 | 10 | 0 |

#### map04a · Other interactions (88)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | 3, 0, 52.55 | 0 | M010 | 0 | 0 | 0 | 0 |
| `ExfilPoint` | — | -20, 0, 157 | 0 | M020 | 6640 | 8 | 8 | 0 |
| `Gameplay/AmmoBox_Bahnhof` | — | 0.52, 0, 34 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Halle` | — | -69.48, 0, 153 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Kantine` | — | -43.48, 0, 34 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Montage` | — | -30, 0, 60.52 | -180 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Pruefstand` | — | -59.48, 0, 134 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Siedlung` | — | 6, 0, 29.48 | 0 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/ArmorersBench` | — | 30, 0, 0.66 | -180 | M007 | 13029 | 20 | 24 | 0 |
| `Gameplay/Breach_E_apron` | `door_pruefstand` | -55, 0, 110 | 0 | M045 | 4816 | 9 | 25 | 0 |
| `Gameplay/Crate_Bunker` | — | -50, 0, 148.6 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Cellar` | — | 7, 0, 3.2 | -180 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Parish` | — | 36, 0, 98.6 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Shed` | — | 34, 0, 58.6 | 0 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crucible` | — | -58.5, 0, 146 | -90 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | -57.685, 0.42, 146.62 | -90 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/Door_Bahnhof` | `door_bahnhof` | 20, 0, 30 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Halle` | `door_halle` | -30, 0, 150 | 0 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_Kantine` | `door_kantine` | 0, 0, 45 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Kirchplatz` | `door_kirchplatz` | 20, 0, 60 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Montage` | `door_montage` | -22, 0, 60 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Pruefstand` | `door_pruefstand` | -30, 0, 110 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_ServiceGate` | `door_pruefstand` | 0, 0, 122 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Windkanal` | `door_windkanal` | 8, 0, 100 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/File1` | — | -14.4, 0.82, 105.6 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/File2` | — | 41, 0.82, 121 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/File3` | — | -57.6, 0.82, 147 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Glider1` | — | -36, 0.3, 54.3 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Glider2` | — | -42, 0.1, 96 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Glider3` | — | 33, 0.1, 119.6 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Hauptschalter` | — | -59, 0, 66 | -90 | M078 | 8172 | 18 | 21 | 0 |
| `Gameplay/JetteHatch` | — | 43.2, 0, 124 | -90 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/Lever_CoalHopper` | `coal_hopper` | 39.6, 0, 47 | 90 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_JigCrane` | `jig_crane` | -0.4, 0, 90 | 90 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_RivetLine` | `rivet_line` | -47.75, 0, 72 | -90 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/PASwitchboard` | — | -39, 0, 53.2 | 0 | M087 | 28680 | 9 | 9 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | -19.42, 0, 149.25 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | -20, 0, 149.25 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | 29.525, 0, 194.52 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | 29.525, 0, 195 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 0.75, 0, 43.1 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 0.75, 0, 42.5 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | -59.475, 0, 87.78 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | -59.475, 0, 87.25 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_marathon_malt/FinePrintPanel` | `marathon_malt` | -69.4, 0, 186.78 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_marathon_malt/MakersPlatePlaque` | — | -69.4, 0, 186.25 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 0.7, 0, 126.88 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 0.7, 0, 126 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | 35.57, 0, 30.55 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | 36, 0, 30.55 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | -9.47, 0, 109.425 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | -10, 0, 109.425 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_twin_barrel/FinePrintPanel` | `twin_barrel` | 6.03, 0, 99.45 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_twin_barrel/MakersPlatePlaque` | — | 5.4, 0, 99.45 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/RampSwitch` | — | -20, 0, 160.5 | -180 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/W_A_E` | — | 40, 0, 16 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_S1` | — | 20, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_S2` | — | 34, 0, 0 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_W` | — | 0, 0, 16 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_E` | — | 40, 0, 40 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_N` | — | 14, 0, 60 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_W` | — | 0, 0, 40 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_S` | — | -22, 0, 30 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_W` | — | -44, 0, 48 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_E1` | — | 40, 0, 70 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_E2` | — | 40, 0, 94 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E_N` | — | -44, 0, 110 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E_W` | — | -60, 0, 90 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_E` | — | 44, 0, 108 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_N` | — | 22, 0, 130 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_E` | — | 0, 0, 136 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_W` | — | -60, 0, 118 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/WindTunnel` | — | 4.6, 0, 121 | 90 | M060 | 3864 | 7 | 7 | 0 |
| `Horses/SiedlungHorse/Use` | — | 13, 0, 27.65 | -180 | M027 | 0 | 0 | 0 | 0 |
| `Horses/SiedlungHorse_Tack` | — | 11.38, 0, 28.9 | -180 | M027 | 276 | 6 | 8 | 0 |
| `Ladders/CraneLadderE_Foot` | — | 26, 0, 190 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CraneLadderE_Top` | — | 27.3, 12, 190 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CraneLadderW_Foot` | — | -66, 0, 190 | -90 | M031 | 0 | 0 | 0 | 0 |
| `Ladders/CraneLadderW_Top` | — | -67.3, 12, 190 | 90 | M031 | 0 | 0 | 0 | 0 |
| `Person_railwayman/Talk` | — | 10, 0, 41 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_siedlung_father/Talk` | — | 3.6, 0, 6.4 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_LAB_SUBJECTS` | `ARC_LZ_LAB_SUBJECTS` | 2.5, 1.5, 57.8 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP04A` | `ARC_LZ_SER_DIARY_MAP04A` | -50, 0, 70 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M4A_LOADSHEET` | `INT_M4A_LOADSHEET` | -64, 1.4, 153.55 | -180 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4A_RIVETLOG` | `INT_M4A_RIVETLOG` | -47.83, 1.5, 73.4 | -90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4A_WINDOWLETTER` | `INT_M4A_WINDOWLETTER` | 39.75, 1.6, 22 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4A_WORKSPASS` | `INT_M4A_WORKSPASS` | 4, 1.5, 9.83 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `WeaponLocker` | — | 39.84, 0, 7 | 90 | M105 | 1032 | 7 | 7 | 0 |

### Fernflug Act II, der Kranich (map04b)

`gravelight/maps/map04_fernflug/map04b.tscn`

#### map04b · Wall buys (5)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | 66, 1.5, 57.83 | 0 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | -8.83, 1.5, 6 | -90 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_mp40` | `mp40` | 8.83, 1.5, 30 | 90 | M098 | 27356 | 7 | 16 | 0 |
| `Gameplay/WallBuy_stg44` | `stg44` | 30, 1.5, 45.83 | 0 | M101 | 35994 | 7 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | -30, 1.5, 45.83 | 0 | M104 | 42336 | 18 | 32 | 0 |

#### map04b · Machines (9)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | -45.25, 0, 31.625 | -180 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | -8.525, 0, 14.5 | -90 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 56, 0, 57.125 | 0 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | -77.225, 0, 48.75 | -90 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_marathon_malt` | `marathon_malt` | 23, 0, 45.3 | 0 | M069 | 11232 | 18 | 24 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 16.75, 0, 42.425 | 0 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | 8.425, 0, 33.6 | 90 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_skyhook_sekt` | `skyhook_sekt` | 6, 0, 73.375 | 0 | M065 | 9084 | 16 | 17 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | -8.425, 0, 30 | -90 | M074 | 13780 | 19 | 24 | 0 |

#### map04b · Perk anchors (14)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_bay_fwd` | `bay_fwd` | 7, 0, 23.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_bay_port` | `bay_port` | -8.25, 0, 14.5 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_body_port` | `body_port` | -8.15, 0, 30 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_body_stbd` | `body_stbd` | 8.125, 0, 33.6 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_bordkasse` | `bordkasse` | -5, 0, 53.225 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_cockpit` | `cockpit` | 6, 0, 73.125 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_engines` | `engines` | -60, 0, 24.875 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_engines_out` | `engines_out` | -77, 0, 48.75 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_kanzel` | `kanzel` | 56, 0, 57.125 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_kanzel_in` | `kanzel_in` | 52.75, 0, 41.25 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wing_port` | `wing_port` | -23, 0, 45.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wing_port_aft` | `wing_port_aft` | -45.25, 0, 31.75 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wing_stbd` | `wing_stbd` | 23, 0, 45.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wing_stbd_fwd` | `wing_stbd_fwd` | 16.75, 0, 42.25 | 0 | M076 | 2724 | 10 | 10 | 0 |

#### map04b · Other interactions (91)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | -0, 0, 51.95 | -180 | M010 | 0 | 0 | 0 | 0 |
| `ExfilPoint` | — | 0, 0, 66 | -180 | M020 | 6640 | 8 | 8 | 0 |
| `Gameplay/AmmoBox_Bay` | — | -8.48, 0, 20 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Galley` | — | 8.48, 0, 50 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Kanzel` | — | 77.48, 0, 44 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Triebwerk` | — | -77.48, 0, 44 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AuxBus` | — | 8.7, 0, 42 | 90 | M043 | 1812 | 7 | 20 | 0 |
| `Gameplay/BordfunkReel` | — | 5.3, 0, 48 | -90 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/BreachL1` | — | -20, 0, 46 | -180 | M046 | 24 | 2 | 2 | 0 |
| `Gameplay/BreachL2` | — | -40, 0, 46 | -180 | M046 | 24 | 2 | 2 | 0 |
| `Gameplay/BreachR1` | — | 20, 0, 46 | -180 | M046 | 24 | 2 | 2 | 0 |
| `Gameplay/BreachR2` | — | 40, 0, 46 | -180 | M046 | 24 | 2 | 2 | 0 |
| `Gameplay/ClipPoint1` | — | -39.4, 3.4, 41 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint2` | — | -45, 3.4, 36.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint3` | — | -49.8, 3.4, 29 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint4` | — | -58, 3.4, 21.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint5` | — | -70, 3.4, 21.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint6` | — | -82, 3.4, 21.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint7` | — | -94, 3.4, 21.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint8` | — | -104, 3.4, 21.6 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/ClipPoint9` | — | -111, 3.4, 23.5 | 0 | M050 | 144 | 2 | 2 | 0 |
| `Gameplay/Crate_Galley` | — | -6, 0, 50 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Kanzel` | — | 76.9, 0, 33 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/CrewRoster` | — | 8.7, 0, 44.6 | 90 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/Crucible` | — | -6, 0, 34 | -90 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | -5.185, 0.42, 34.62 | -90 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/Door_CockpitL` | `door_cockpit` | -22, 0, 56 | 90 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_CockpitR` | `door_cockpit` | 22, 0, 56 | 90 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_FluegelL` | `door_fluegel_l` | -9, 0, 36 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_FluegelR` | `door_fluegel_r` | 9, 0, 36 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Kanzel` | `door_kanzel` | 52, 0, 36 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Mittelrumpf` | `door_mittelrumpf` | 0, 0, 24 | 0 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Triebwerk` | `door_triebwerk` | -52, 0, 36 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/GripBay1` | — | -8.6, 0, 3 | -90 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripBay2` | — | 8.6, 0, 3 | 90 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripBay3` | — | -8.6, 0, 8.5 | -90 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripBay4` | — | 8.6, 0, 8.5 | 90 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripStb1` | — | 26, 0, 45.7 | 0 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripStb2` | — | 34, 0, 45.7 | 0 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripStb3` | — | 24, 0, 28.3 | -180 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/GripStb4` | — | 36, 0, 28.3 | -180 | M053 | 96 | 2 | 3 | 0 |
| `Gameplay/Lever_BayDoors` | `bay_doors` | 5, 0, 23.75 | 0 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | -45.83, 0, 31.625 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | -45.25, 0, 31.625 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | -8.525, 0, 14.98 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | -8.525, 0, 14.5 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 56.6, 0, 57.125 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 56, 0, 57.125 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | -77.225, 0, 49.28 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | -77.225, 0, 48.75 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_marathon_malt/FinePrintPanel` | `marathon_malt` | 23.53, 0, 45.3 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_marathon_malt/MakersPlatePlaque` | — | 23, 0, 45.3 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 17.63, 0, 42.425 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 16.75, 0, 42.425 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | 8.425, 0, 34.03 | -180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | 8.425, 0, 33.6 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_skyhook_sekt/FinePrintPanel` | `skyhook_sekt` | 6.43, 0, 73.375 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_skyhook_sekt/MakersPlatePlaque` | — | 6, 0, 73.375 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | -8.425, 0, 30.53 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | -8.425, 0, 30 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Rack1` | — | -5.6, 0, 6 | 90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Rack2` | — | 5.6, 0, 6 | -90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Rack3` | — | -5.6, 0, 12 | 90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Rack4` | — | 5.6, 0, 12 | -90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Rack5` | — | -5.6, 0, 18 | 90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Rack6` | — | 5.6, 0, 18 | -90 | M044 | 84 | 2 | 2 | 0 |
| `Gameplay/Tag1` | — | 7, 0.72, 27 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Tag2` | — | 7, 0.72, 31.2 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/Tag3` | — | 62, 0.1, 25.6 | 0 | M081 | 192 | 3 | 3 | 0 |
| `Gameplay/W_A_L` | — | -9, 0, 12 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_R` | — | 9, 0, 12 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_L` | — | -9, 0, 48 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_R` | — | 9, 0, 48 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_CL_S` | — | -30, 0, 28 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_CR_S` | — | 30, 0, 28 | 0 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_W` | — | -78, 0, 30 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/WingChest` | — | -112, 3.4, 29.6 | 0 | M061 | 804 | 3 | 4 | 0 |
| `Gameplay/WingHatchIn` | — | -40, 3.4, 45.1 | 0 | M062 | 528 | 1 | 9 | 0 |
| `Gameplay/WingHatchOut` | — | -40, 0, 45.3 | 0 | M062 | 528 | 1 | 9 | 0 |
| `Intel_INT_GEN_01` | `INT_GEN_01` | 75.736, 0, 35.222 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_03` | `INT_GEN_03` | 58.79, 0, 34.083 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_04` | `INT_GEN_04` | 30.535, 0, 53.996 | 0 | M029 | 24 | 2 | 2 | 0 |
| `Intel_INT_M4_CREWTAGS_KRANICH` | `INT_M4_CREWTAGS_KRANICH` | -43.672, 0, 33.723 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Person_riedl/Talk` | — | 8.2, 0, 39.2 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_ruhland/Talk` | — | 2.6, 0, 52.3 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP04B` | `ARC_LZ_SER_DIARY_MAP04B` | -5.6, 0.6, 6 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M4B_AIMERCARD` | `INT_M4B_AIMERCARD` | -3.5, 1.5, 23.84 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4B_AUTOPILOT` | `INT_M4B_AUTOPILOT` | -77.84, 1.6, 48.5 | -90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4B_BORDBUCH` | `INT_M4B_BORDBUCH` | -1.8, 1.12, 70.1 | 0 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M4B_CREWPHOTO` | `INT_M4B_CREWPHOTO` | -8.84, 1.75, 43 | -90 | M086 | 1032 | 8 | 8 | 0 |
| `WeaponLocker` | — | 4.75, 0, 0.17 | -180 | M105 | 1032 | 7 | 7 | 0 |

### Fernflug Act III, Groom Lake (map04c)

`gravelight/maps/map04_fernflug/map04c.tscn`

#### map04c · Wall buys (5)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | -69.83, 1.5, 70 | -90 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_m1_carbine` | `m1_carbine` | -13.83, 1.5, -30 | -90 | M095 | 15438 | 7 | 14 | 0 |
| `Gameplay/WallBuy_m1_garand` | `m1_garand` | -59.83, 1.5, 20 | -90 | M103 | 42136 | 8 | 12 | 0 |
| `Gameplay/WallBuy_springfield` | `springfield` | 69.83, 1.5, 110 | 90 | M099 | 11202 | 8 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | 69.83, 1.5, 72 | 90 | M104 | 42336 | 18 | 32 | 0 |

#### map04c · Machines (10)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | -5.75, 0, 99.125 | 0 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | -20.6, -6, 125 | 90 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | -69.125, -6, 170 | -90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | -62, -6, 136.525 | -180 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_magpie_mead` | `magpie_mead` | 20.475, 0, 107 | -90 | M065 | 7680 | 19 | 24 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 20.7, 0, 86 | -90 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | -50.25, 0, -3.3 | -180 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_skyhook_sekt` | `skyhook_sekt` | -38.25, 0, -3.25 | -180 | M065 | 9084 | 16 | 17 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | 20.6, 0, 120 | -90 | M074 | 13780 | 19 | 24 | 0 |
| `Gameplay/Perk_twin_barrel` | `twin_barrel` | -8, 0, -35.45 | -180 | M075 | 13832 | 20 | 27 | 0 |

#### map04c · Perk anchors (15)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_finance` | `finance` | 54, 0, 99.225 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_hangar_w` | `hangar_w` | 20.875, 0, 86 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lab_east` | `lab_east` | -20.875, -6, 125 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lab_records` | `lab_records` | -62, -6, 136.75 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lakebed` | `lakebed` | -59.2, 0, 44 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lakebed_far` | `lakebed_far` | -50.25, 0, -3 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_lakebed_w` | `lakebed_w` | -38.25, 0, -3 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_motorpool` | `motorpool` | -20.875, 0, 70 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_radar` | `radar` | 20.875, 0, 120 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_radar_w` | `radar_w` | 20.75, 0, 107 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_service_lane` | `service_lane` | -5.75, 0, 99 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_silo_e` | `silo_e` | -20.85, -6, 165 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_silo_w` | `silo_w` | -69.125, -6, 170 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wreck` | `wreck` | -8, 0, -35.15 | -180 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_wreck_w` | `wreck_w` | -13.25, 0, -22.5 | -90 | M076 | 2724 | 10 | 10 | 0 |

#### map04c · Other interactions (91)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | 64, 0, 90.35 | -180 | M010 | 0 | 0 | 0 | 0 |
| `ExfilPoint` | — | -38, -6, 176 | -90 | M020 | 6640 | 8 | 8 | 0 |
| `Gameplay/AmmoBox_Hangar` | — | 69.48, 0, 88 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Motorpool` | — | -45, 0, 99.48 | 0 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Silo` | — | -69.48, -6, 185 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Wreck` | — | 13.48, 0, -30 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/CageItem_bomber_coil` | — | 51.6, 0, 92.4 | 0 | M047 | 12 | 1 | 1 | 0 |
| `Gameplay/CageItem_casing` | — | -7.5, 0, -16 | 0 | M047 | 12 | 1 | 1 | 0 |
| `Gameplay/CageItem_honey` | — | 23.2, 0.9, 69 | 0 | M047 | 12 | 1 | 1 | 0 |
| `Gameplay/Crate_Hangar` | — | 26, 0, 76 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Lab` | — | -26, -6, 114 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Wreck` | — | 6, 0, -12 | -90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crucible` | — | -66, -6, 160 | -90 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | -65.185, -5.58, 160.62 | -90 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/DeeRadio` | — | 61.6, 0, 96 | -90 | M057 | 36 | 3 | 3 | 0 |
| `Gameplay/Door_Hangar` | `door_hangar` | 45, 0, 60 | 0 | M019 | 4816 | 9 | 25 | 0 |
| `Gameplay/Door_Lab` | `door_lab` | -45, 0, 100 | 0 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Door_Lakebed` | `door_lakebed` | 0, 0, -4 | 0 | M019 | 4744 | 9 | 25 | 0 |
| `Gameplay/Door_Motorpool` | `door_motorpool` | -45, 0, 60 | 0 | M019 | 4816 | 9 | 25 | 0 |
| `Gameplay/Door_Radar` | `door_radar` | 45, 0, 100 | 0 | M019 | 4744 | 9 | 25 | 0 |
| `Gameplay/Door_Side` | `door_side` | 20, 0, 93 | 90 | M019 | 4696 | 9 | 25 | 0 |
| `Gameplay/Door_Silo` | `door_silo` | -40, -6, 150 | 0 | M019 | 4816 | 9 | 25 | 0 |
| `Gameplay/Door_Trench` | `door_lab` | 20, 0, 137 | 90 | M018 | 15144 | 9 | 9 | 0 |
| `Gameplay/Generator` | — | -64, 0, 99.3 | -180 | M078 | 8172 | 18 | 21 | 0 |
| `Gameplay/HangarCradle` | — | 36.4, 0, 96 | -90 | M048 | 24 | 2 | 2 | 0 |
| `Gameplay/ImpellerCore` | — | 20, 0.4, 16.5 | 0 | M049 | 24 | 2 | 2 | 0 |
| `Gameplay/Jukebox` | — | 20.55, 0, 76 | -90 | M052 | 924 | 9 | 11 | 0 |
| `Gameplay/Lever_FuelDump` | `fuel_dump` | -36, 0, 97 | -180 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Lever_HangarDoor` | `door_drop` | 49.4, 0, 60.45 | -180 | M088 | 5088 | 9 | 11 | 0 |
| `Gameplay/Part_ls_part_coil_bomber_bay` | `bomber_bay` | 45, 0, 70.8 | 0 | M012 | 7080 | 4 | 4 | 0 |
| `Gameplay/Part_ls_part_coil_relay_object` | `relay_object` | 60, 0, 62.8 | 0 | M012 | 7080 | 4 | 4 | 0 |
| `Gameplay/Part_ls_part_cradle_dish_gimbal` | `dish_gimbal` | 45, 1, 120 | 0 | M012 | 1164 | 1 | 1 | 0 |
| `Gameplay/Part_ls_part_cradle_shack` | `shack` | 62, 0, 127.2 | 0 | M012 | 1164 | 1 | 1 | 0 |
| `Gameplay/Part_ls_part_lens_specimen_3` | `specimen_3` | -64, -6, 146 | 0 | M012 | 984 | 4 | 4 | 0 |
| `Gameplay/Part_ls_part_lens_stone_port` | `stone_port` | -60.2, -6, 131 | 0 | M012 | 984 | 4 | 4 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | -5.17, 0, 99.125 | -90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | -5.75, 0, 99.125 | 0 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | -20.6, -6, 124.52 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | -20.6, -6, 125 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | -69.125, -6, 170.6 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | -69.125, -6, 170 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | -62.53, -6, 136.525 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | -62, -6, 136.525 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_magpie_mead/FinePrintPanel` | `magpie_mead` | 20.475, 0, 107.48 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_magpie_mead/MakersPlatePlaque` | — | 20.475, 0, 107 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 20.7, 0, 86.88 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 20.7, 0, 86 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | -50.68, 0, -3.3 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | -50.25, 0, -3.3 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_skyhook_sekt/FinePrintPanel` | `skyhook_sekt` | -38.68, 0, -3.25 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_skyhook_sekt/MakersPlatePlaque` | — | -38.25, 0, -3.25 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | 20.6, 0, 120.53 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | 20.6, 0, 120 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_twin_barrel/FinePrintPanel` | `twin_barrel` | -8.63, 0, -35.45 | 90 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_twin_barrel/MakersPlatePlaque` | — | -8, 0, -35.45 | -180 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/RadarRadio` | — | 62, 0, 127.6 | -180 | M057 | 36 | 3 | 3 | 0 |
| `Gameplay/RocketCradle` | — | -36.6, -6, 173 | 90 | M048 | 24 | 2 | 2 | 0 |
| `Gameplay/SiloConsole` | — | -58, -6, 177.6 | -180 | M056 | 60 | 5 | 5 | 0 |
| `Gameplay/TowerLadder_Foot` | — | 45, 1, 116.7 | -180 | M059 | 0 | 0 | 0 | 0 |
| `Gameplay/TowerLadder_Top` | — | 45, 16, 117.6 | -180 | M059 | 0 | 0 | 0 | 0 |
| `Gameplay/W_A_L` | — | -14, 0, -20 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_R` | — | 14, 0, -20 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_E` | — | 70, 0, 80 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_N` | — | 30, 0, 100 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_C_W` | — | 20, 0, 70 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_N` | — | -60, 0, 100 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_W` | — | -70, 0, 80 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E_E` | — | 70, 0, 120 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_1` | — | -70, -6, 120 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_F_3` | — | -70, -6, 144 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_G_N` | — | -30, -6, 196 | -180 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/Workbench` | — | -60, -6, 113.5 | -180 | M106 | 20892 | 16 | 25 | 0 |
| `Horses/LakebedHorse/Use` | — | -9, 0, -1.75 | 0 | M027 | 0 | 0 | 0 | 0 |
| `Horses/LakebedHorse_Tack` | — | -7.38, 0, -3 | 0 | M027 | 276 | 6 | 8 | 0 |
| `Intel_INT_GEN_01` | `INT_GEN_01` | -34.2, 0, 32.421 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_03` | `INT_GEN_03` | 46.828, 0, 75.997 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_04` | `INT_GEN_04` | 30.541, 0, 79.883 | 0 | M029 | 24 | 2 | 2 | 0 |
| `Person_dee/Talk` | — | 61.2, 0, 94 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Person_hale/Talk` | — | 37.4, 0, 94 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_HALE_ORDER` | `ARC_LZ_HALE_ORDER` | 26.5, 1.1, 91.5 | -180 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_LAB_CULTURE_LOG` | `ARC_LZ_LAB_CULTURE_LOG` | -62, -5.5, 128 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP04C` | `ARC_LZ_SER_DIARY_MAP04C` | 23, 1.4, 63 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M4C_FUELCARD` | `INT_M4C_FUELCARD` | -29, -4.5, 176 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4C_RANGELOG` | `INT_M4C_RANGELOG` | -40, 1.45, 68 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4C_SPECIMENTAG` | `INT_M4C_SPECIMENTAG` | -62, -4.5, 123.85 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4C_WATCHLOG` | `INT_M4C_WATCHLOG` | 65.2, 1.5, 128 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4_MANIFEST` | `INT_M4_MANIFEST` | 24, 1.45, 64 | -180 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4_PROGRAM` | `INT_M4_PROGRAM` | 28, 1.1, 91.5 | -180 | M086 | 960 | 10 | 10 | 0 |
| `WeaponLocker` | — | 13.84, 0, -14 | 90 | M105 | 1032 | 7 | 7 | 0 |
| `ZipLines/RadarZip` | — | 41.55, 18, 116.55 | -135 | M107 | 384 | 3 | 7 | 0 |
| `ZipLines/RadarZip/Foot` | — | 3.33, 0, 89.42 | 0 | M108 | 0 | 0 | 0 | 0 |

### Fernflug Act IV, Mondlicht (map04d)

`gravelight/maps/map04_fernflug/map04d.tscn`

#### map04d · Wall buys (4)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/WallBuy_bar` | `bar` | 43.83, 1.5, 42 | 90 | M091 | 22546 | 7 | 14 | 0 |
| `Gameplay/WallBuy_kar98k` | `kar98k` | -11.83, 1.5, 16 | -90 | M102 | 20706 | 11 | 18 | 0 |
| `Gameplay/WallBuy_springfield` | `springfield` | -39.6, 1.5, 80 | -90 | M099 | 11202 | 8 | 16 | 0 |
| `Gameplay/WallBuy_thompson` | `thompson` | 11.83, 1.5, 32 | 90 | M104 | 42336 | 18 | 32 | 0 |

#### map04d · Machines (9)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/Perk_blastproof_bock` | `blastproof_bock` | 12.625, 0, 44.25 | -90 | M066 | 10116 | 21 | 27 | 0 |
| `Gameplay/Perk_hawkeye_brandy` | `hawkeye_brandy` | -11.525, 0, 13.5 | -90 | M067 | 8668 | 20 | 26 | 0 |
| `Gameplay/Perk_ironhide_stout` | `ironhide_stout` | 12.75, 0, -4.25 | -90 | M068 | 14900 | 19 | 23 | 0 |
| `Gameplay/Perk_ledger_lager` | `ledger_lager` | 14.65, 0, -24 | -90 | M065 | 11532 | 19 | 22 | 0 |
| `Gameplay/Perk_magpie_mead` | `magpie_mead` | 12.6, 0, 16 | -90 | M065 | 7680 | 19 | 24 | 0 |
| `Gameplay/Perk_packmule_porter` | `packmule_porter` | 14.575, 0, -31 | -90 | M072 | 13564 | 24 | 34 | 0 |
| `Gameplay/Perk_second_wind` | `second_wind` | -11.55, 0, 48.75 | -90 | M073 | 9504 | 26 | 36 | 0 |
| `Gameplay/Perk_skyhook_sekt` | `skyhook_sekt` | 43.375, 0, 28 | 90 | M065 | 9084 | 16 | 17 | 0 |
| `Gameplay/Perk_trigger_tonic` | `trigger_tonic` | 11.4, 0, 30 | 90 | M074 | 13780 | 19 | 24 | 0 |

#### map04d · Perk anchors (13)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `Gameplay/PerkSpot_accounts` | `accounts` | 11.225, 0, 36.6 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_concourse_e` | `concourse_e` | 11.125, 0, 30 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_concourse_n` | `concourse_n` | -11.25, 0, 48.75 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_concourse_w` | `concourse_w` | -11.15, 0, 30 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_core` | `core` | 14.875, 0, -24 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_core_w` | `core_w` | 14.75, 0, -31 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_fulfil_e` | `fulfil_e` | 43.125, 0, 28 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_fulfil_w` | `fulfil_w` | 12.75, 0, 44.25 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_hall_e` | `hall_e` | 43.175, 0, -8 | 90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_hall_s` | `hall_s` | 12.75, 0, -4.25 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_hall_w` | `hall_w` | 12.875, 0, 16 | -90 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_reception` | `reception` | 8, 0, 23.15 | 0 | M076 | 2724 | 10 | 10 | 0 |
| `Gameplay/PerkSpot_reception_w` | `reception_w` | -11.25, 0, 13.5 | -90 | M076 | 2724 | 10 | 10 | 0 |

#### map04d · Other interactions (65)

| Node | Game ID | Position | Yaw | Model | Triangles | Materials | Surfaces | Bones |
|---|---|---|---|---|---|---|---|---|
| `BankBranch/Counter` | — | -10.55, 0, 35.2 | 90 | M010 | 0 | 0 | 0 | 0 |
| `Gameplay/AccountConsole` | — | 28, 0, -30 | 0 | M042 | 360 | 7 | 7 | 0 |
| `Gameplay/AmmoBox_Concourse` | — | -11.48, 0, 56 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Hall` | — | 12.52, 0, -12 | -90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Reception` | — | 11.48, 0, 4 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/AmmoBox_Store` | — | 43.48, 0, 56 | 90 | M006 | 7984 | 15 | 15 | 0 |
| `Gameplay/Column_1` | — | 18, 0.3, 4 | 0 | M054 | 312 | 6 | 26 | 0 |
| `Gameplay/Column_2` | — | 28, 0.3, 4 | 0 | M054 | 312 | 6 | 26 | 0 |
| `Gameplay/Column_3` | — | 38, 0.3, 4 | 0 | M054 | 312 | 6 | 26 | 0 |
| `Gameplay/Crate_Concourse` | — | 7, 0, 56 | -90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crate_Reception` | — | -7, 0, 18 | 90 | M064 | 21964 | 37 | 66 | 0 |
| `Gameplay/Crucible` | — | -8, 0, 46 | -90 | M013 | 13544 | 22 | 22 | 0 |
| `Gameplay/Crucible/CruciblePlate` | — | -7.185, 0.42, 46.62 | -90 | M033 | 12 | 1 | 1 | 0 |
| `Gameplay/Door_Account` | `door_account` | 28, 0, -16 | 0 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/Door_Concourse` | `door_concourse` | 0, 0, 24 | 0 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/Door_FulfillmentB` | `door_fulfillment` | 12, 0, 42 | 90 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/Door_FulfillmentY` | `door_fulfillment` | 28, 0, 60 | 0 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/Door_Hall` | `door_hall` | 28, 0, 24 | 0 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/Door_Yard` | `door_yard` | 0, 0, 60 | 0 | M018 | 14376 | 8 | 8 | 0 |
| `Gameplay/HeaterSwitch` | — | -7.5, 0, 59.55 | 0 | M051 | 60 | 5 | 5 | 0 |
| `Gameplay/Perk_blastproof_bock/FinePrintPanel` | `blastproof_bock` | 12.625, 0, 44.83 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_blastproof_bock/MakersPlatePlaque` | — | 12.625, 0, 44.25 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_hawkeye_brandy/FinePrintPanel` | `hawkeye_brandy` | -11.525, 0, 13.98 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_hawkeye_brandy/MakersPlatePlaque` | — | -11.525, 0, 13.5 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ironhide_stout/FinePrintPanel` | `ironhide_stout` | 12.75, 0, -3.65 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ironhide_stout/MakersPlatePlaque` | — | 12.75, 0, -4.25 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_ledger_lager/FinePrintPanel` | `ledger_lager` | 14.65, 0, -23.47 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_ledger_lager/MakersPlatePlaque` | — | 14.65, 0, -24 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_magpie_mead/FinePrintPanel` | `magpie_mead` | 12.6, 0, 16.48 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_magpie_mead/MakersPlatePlaque` | — | 12.6, 0, 16 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_packmule_porter/FinePrintPanel` | `packmule_porter` | 14.575, 0, -30.12 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_packmule_porter/MakersPlatePlaque` | — | 14.575, 0, -31 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_second_wind/FinePrintPanel` | `second_wind` | -11.55, 0, 49.18 | 180 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_second_wind/MakersPlatePlaque` | — | -11.55, 0, 48.75 | -90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_skyhook_sekt/FinePrintPanel` | `skyhook_sekt` | 43.375, 0, 27.57 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_skyhook_sekt/MakersPlatePlaque` | — | 43.375, 0, 28 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/Perk_trigger_tonic/FinePrintPanel` | `trigger_tonic` | 11.4, 0, 29.47 | 0 | M024 | 408 | 3 | 14 | 0 |
| `Gameplay/Perk_trigger_tonic/MakersPlatePlaque` | — | 11.4, 0, 30 | 90 | M033 | 0 | 0 | 0 | 0 |
| `Gameplay/ShaftGrateLever` | — | 15.05, 0, -20 | -90 | M055 | 36 | 3 | 3 | 0 |
| `Gameplay/SmileMarker` | — | 0, 0, 104 | -180 | M080 | 3864 | 7 | 7 | 0 |
| `Gameplay/TagSlot` | — | 26.2, 0, -29.2 | 90 | M058 | 36 | 3 | 3 | 0 |
| `Gameplay/W_A_L` | — | -12, 0, 8 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_A_R` | — | 12, 0, 8 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_L` | — | -12, 0, 40 | 90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_B_R` | — | 12, 0, 52 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_E1` | — | 44, 0, 32 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_D_E2` | — | 44, 0, 52 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E_E1` | — | 44, 0, 0 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Gameplay/W_E_E2` | — | 44, 0, 12 | -90 | M011 | 3768 | 4 | 24 | 0 |
| `Intel_INT_GEN_03` | `INT_GEN_03` | -33.432, 0, 98.285 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Intel_INT_GEN_04` | `INT_GEN_04` | -3.86, 0, 29.966 | 0 | M029 | 24 | 2 | 2 | 0 |
| `Intel_INT_M4_KUENDIGUNG` | `INT_M4_KUENDIGUNG` | 35.193, 2.2, 101.463 | 0 | M029 | 48 | 4 | 4 | 0 |
| `Person_pohl/Talk` | — | 30.4, 0, 39.9 | 0 | M021 | 0 | 0 | 0 | 0 |
| `Story_ARC_LZ_LAB_LAST_RESORT` | `ARC_LZ_LAB_LAST_RESORT` | 28, 1.1, -30 | 90 | M086 | 576 | 6 | 6 | 0 |
| `Story_ARC_LZ_SER_DIARY_MAP04D` | `ARC_LZ_SER_DIARY_MAP04D` | 28, 2.4, 34 | 0 | M086 | 576 | 6 | 6 | 0 |
| `Story_INT_M4D_DELIVERY_LOG` | `INT_M4D_DELIVERY_LOG` | -3.6, 0, 2.6 | 90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M4D_FLIGHT_CARD` | `INT_M4D_FLIGHT_CARD` | -4.4, 0, 6.2 | -90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M4D_HAAS_TAG` | `INT_M4D_HAAS_TAG` | 27, 1.25, 41.3 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4D_RELAY_CARD` | `INT_M4D_RELAY_CARD` | 36.75, 3.05, 99.36 | 0 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4_CREWTAGS` | `INT_M4_CREWTAGS` | 17, 0.95, 41.3 | 90 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4_PILCH` | `INT_M4_PILCH` | 26.4, 0.55, -39.8 | 90 | M086 | 960 | 10 | 10 | 0 |
| `Story_INT_M4_RELAY` | `INT_M4_RELAY` | 0, 1.12, 36.7 | -180 | M086 | 1080 | 9 | 9 | 0 |
| `Story_INT_M4_SMILE` | `INT_M4_SMILE` | -4, 2.05, 102.6 | -180 | M086 | 1032 | 8 | 8 | 0 |
| `Story_INT_MARKE_TERMS` | `INT_MARKE_TERMS` | 8.6, 1, 14.6 | 0 | M086 | 576 | 6 | 6 | 0 |
| `WeaponLocker` | — | 5.5, 0, 0.17 | -180 | M105 | 1032 | 7 | 7 | 0 |
