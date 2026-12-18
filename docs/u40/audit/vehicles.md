# UPDATE 40 audit: vehicles (the jet, the Sherman, the bomber and fighters, tanks, vehicle bots)

Read-only audit of checkout `.wt/u40-00` (branch u40-00, HEAD cfb03e510, 71 commits past master 88a45bae9). Serves A7, A8 (crew roles), A5 (vehicle stats). Paths are relative to the checkout root. "Not verified" means I did not read the code that would prove it.

## 1. Files read (path, lines)

Whole:

| File | Lines | File | Lines |
|---|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | gravelight/world/jet/jet_flight.gd | 1762 |
| data/gravelight/jet.json | 453 | gravelight/world/jet/jet_hub.gd | 541 |
| data/gravelight/jet_weapons.json | 128 | gravelight/world/jet/jet_weapons.gd | 495 |
| data/gravelight/sherman.json | 205 | gravelight/world/jet/jet_damage.gd | 268 |
| data/gravelight/vehicle_bots.json | 176 | gravelight/world/jet/jet_rules.gd | 220 |
| data/gravelight/front_bomber.json | 24 | gravelight/world/jet/jet_mods.gd | 94 |
| data/gravelight/front_fighter.json | 15 | gravelight/world/jet/front_fighter.gd | 195 |
| data/gravelight/front_strip.json | 19 | gravelight/world/jet/front_wing.gd | 218 |
| data/gravelight/front_armour.json | 29 | gravelight/world/front_bomber.gd | 303 |
| data/gravelight/front_armour_art.json | 40 | gravelight/world/front_bomber_guns.gd | 200 |
| data/gravelight/army_transport.json | 8 | gravelight/bots/front_pilot.gd | 143 |
| data/gravelight/jet_perf.json, pilot.json | 25, 60 | data/gravelight/jet_landing.json (its `_doc` cut at 1800 chars) | 32 |

In part (the part read is given; the rest is not verified):

| File | Lines | Read |
|---|---|---|
| gravelight/world/jet/flight_model.gd | 566 | 1-260 (the doc, Cfg, from_table) |
| gravelight/world/jet/jet_assist.gd | 526 | 1-200 (levels, apply, cfg_for) |
| gravelight/world/jet/jet_gunnery.gd | 469 | outline, 28-60, 283-350 |
| gravelight/world/jet/jet_missiles.gd | 524 | outline, 96-110, 355-402 |
| gravelight/world/jet/jet_targets.gd, jet_bombsight.gd | 154, 521 | 1-36 + 56-112; outline + 60-72 + 386-396 |
| gravelight/world/sherman/sherman_tank.gd | 1612 | outline, 1-26, 136-166, 340-360, 591-642, 765-830, 980-1072, 1194-1250, 1438-1530 |
| gravelight/world/sherman/sherman_event.gd, sherman_mesh.gd | 934, 910 | outlines; mesh 1-30 |
| gravelight/world/front_armour.gd | 524 | 1-30 + outline |
| gravelight/world/motorcycle/krad_garage.gd, krad_fittings.gd | 187, 173 | garage logic; fittings 1-60 |
| gravelight/world/horse/horse_rules.gd, horse.gd | 267, 1317 | outline + grep of the upgrade code |
| gravelight/world/flak_line/flak_emplacement.gd | 469 | 1-30 + outline |
| gravelight/world/airfield/ho229_model.gd, ho229.gd | 1121, 399 | 1-60 + outline; 1-30 + outline |
| gravelight/enemies/totenvogel/totenvogel_jet_mod.gd | 109 | 1-60 |
| gravelight/bots/jet_bot_pilot.gd | 987 | 1-40 + outline + weapon lines |
| tools_src/blender/world/ho229.py, tools_src/blender/front_metal.py | 1647, 235 | 18-34, 727-760, anchors; 1-40 |
| gravelight/autoload/profile_save.gd | not counted | 215-217, 1525-1560 |
| jet_assist.json, jet_flak.json, jet_bailout.json, jet_controls.json, horse.json, motorcycle.json, flak_line.json | 107, 128, 152, 78, 44, 44, 113 | keys only (motorcycle `garage`, horse `upgrades`, the flak gun block in full) |

Not read (line counts only): jet_camera 399, jet_hud 357, jet_sound 181, jet_lock 111, jet_instructor 170, jet_autoland 207, jet_landing 59, jet_landing_mod 444, jet_gcas 303, jet_key_hints 256, jet_perf 202, jet_flak_mod 674, jet_bailout_mod 127, fall_demons 1070, fall_hud 129, parachute 386, demon_mirror 90, demon_warning 104, jet_stand_in 176, jet_target_hud 397, jet_assist_hud 132, jet_assist_mod 138, jet_controls_mod 427; sherman_rules 342, air_raid 447, stuka_plane 568, fire_patch 148, tank_camera 321, proc_kit 561; bots/tank_bot_driver 463; front_strip 215, front_strip_art 212, front_bomber_airframe 131 (first 22 read), front_armour_art 153; motorcycle.gd 1177; extraction/* 543; map04b_plane.json 133.

## 2. What exists today

### 2.1 The jet (Ho 229), map00_crossroads only (jet.json:3)

| Thing | Fact | Evidence |
|---|---|---|
| Entry | `JetFlight.begin(player, airframe)`; humans only (`is_bot`, `bot_driven` refused), escorts refused here | jet_flight.gd:144-165 |
| Phases | `enum Phase { ROLL, AIR, ROLLOUT, PILOTLESS, DONE }`, signal `ended(landed)` | jet_flight.gd:32-34 |
| Flight module contract | `JetMods.TABLES` = jet_assist, jet_landing, jet_controls, jet_weapons, flight_school, v2_intercept, bosses/totenvogel, jet_flak, jet_bailout, vehicle_bots, jet_perf; each table may name `jet_mod`; hooks `jet_start / jet_input / jet_step / jet_end`; `JetMods.find(flight, class)` | jet_mods.gd:25, 28-82 |
| Weapons | nose cannon (`fire`), 6 bombs (`jet_bomb`), 4 Irrlicht guided missiles and 24 Hagel rockets in salvos of 6 (`jet_missile`, `jet_weapon_mode`), lock-on, bomb sight, rearm pass over the runway | jet_flight.gd:857-876, 994-1011; jet_weapons.gd:18, 204-211, 278-311, 387-444 |
| Damage by parts | `JetDamage.PARTS` = engine_l, engine_r, wing_l, wing_r, controls, fuel, gear; shares scaled to `health.max`; writes `eng_ok`, `wing_loss_*`, `control_loss`, `fuel_leak`, `gear_broken` | jet_damage.gd:27, 43-54, 221-231 |
| Flight model | per unit mass, no mass or inertia (so no "weight" input exists) | flight_model.gd:9-11, Cfg 26-117 |
| Assist levels | easy / assisted / direct; `JetAssist.apply` sets `flight.fm = cfg_for(level, GLData.table("jet"))`; `cfg_for` merges dotted "block.key" overrides from jet_assist.json `model` | jet_assist.gd:114-138, 146-170 |
| In-match upgrade that exists | Totenvogel air kill: `missile_bonus` 2 more Irrlicht per load and `turnaround_mult` 0.5 for the match (flag `totenvogel_upgrade`), applied in a mod's `jet_start` through `JetWeapons.add_missiles` | totenvogel_jet_mod.gd:29-46; jet_weapons.gd:215-217; jet_hub.gd:22-23, 98-100 |
| Drop tanks today | not a part or a store: the Totenvogel fight gives back part of the fuel burnt (`fuel_mult`, "the fight's drop tanks") | totenvogel_jet_mod.gd:18, 30, 55-58 |
| Flares today | none on the jet. `jet_bailout.json flare` is a flare pistol under the parachute | jet_bailout.json key `flare` (keys only) |
| Per-flight counters (memory only, never saved) | `kills, demon_kills, bombs_dropped, crashed, landed, bailed, airborne_t, touchdowns, bounces`; `JetWeapons.fired_missiles, fired_rockets, guided_launches, passes`; `JetGunnery.fired, hits_*, target_kills` | jet_flight.gd:60-71; jet_weapons.gd:30-32, 42; jet_gunnery.gd:29-34 |
| Kill credit | the dead: `Zombie.take_damage(..., &"jet_cannon", pid, &"bullet")`; bombs `&"jet_bomb"`, missiles `&"jet_missile"`, rockets `&"jet_rocket"`, a crash `&"jet_crash"` through `Explosion.detonate` with the pilot's id | jet_gunnery.gd:333; jet_flight.gd:1258, 1750; jet_missiles.gd:380 |
| Scrip | 120 per demon to the pilot (host pays a client's, capped and spaced) | jet_flight.gd:1098-1107; jet_hub.gd:257-284 |

Loadout parameter table (the task's "parameter | file:key | read where"):

| Parameter | file:key (value today) | Read where |
|---|---|---|
| Cannon rounds | jet.json:159 `cannon.ammo` 360 | jet_flight.gd:226 at start; refill jet_weapons.gd:265, 300 through `flight._cc` |
| Cannon rate | jet.json:160 `cannon.rpm` 900 | jet_flight.gd:869 |
| Cannon damage, the dead | jet.json:165-166 `damage_frac` 0.55 x round health, `damage_min` 140 | jet_rules.gd:208-209 called from jet_gunnery.gd:333 with `JetGunnery.cc` (its own copy, jet_gunnery.gd:55-56) |
| Cannon damage, air targets | jet.json:167 `demon_damage` 60 | jet_gunnery.gd:345 |
| Range, spread, muzzle speed, convergence, muzzles | jet.json:161, 168, 171, 169, 187 | JetGunnery (`cc`); the bot reads range at jet_bot_pilot.gd:93, 535 |
| Bomb count | jet.json:190 `bombs.count` 6 | jet_flight.gd:227; refill jet_weapons.gd:265, 301 |
| Bomb blast | jet.json:191-194 `radius` 9, `damage_frac` 3.0, `damage_min` 1500, `edge_mult` 0.35 | jet_rules.gd:213-220 from jet_flight.gd:1003 (`flight._bc`); the sight keeps `bombs_c` (jet_bombsight.gd:59) |
| Bomb spacing, drag | jet.json:195-196 `gap_s` 0.35, `drag` 0.02 | jet_flight.gd:999, 1004 |
| Missiles | jet_weapons.json:6-19 `count` 4, `target_damage` 1200, `ground_damage_frac` 2.0, `turn_deg_s` by level, `rails` x2 | jet_weapons.gd:204-211, 387-409 (`JetWeapons.wc`, jet_weapons.gd:68); `JetMissiles.mc` (jet_missiles.gd:101-102) |
| Rockets | jet_weapons.json:24-36 `count` 24, `per_press` 6, `target_damage` 260, `rails` x4 | jet_weapons.gd:211, 413-444; `JetMissiles.rc` (jet_missiles.gd:103) |
| Rearm pass | jet_weapons.json:108-112 `on`, `side_m` 150, `max_agl_m` 150, `hold_s` 1, `cooldown_s` 30 | jet_weapons.gd:278-311 |
| Fuel | jet.json:152-156 `max` 100, `burn_idle` 0.12, `burn_full` 0.62, `low` 25, `critical` 10 | start jet_flight.gd:228; burn rates into Cfg (flight_model.gd:165-166), burnt at flight_model.gd:353-355; HUD jet_flight.gd:1614 |
| Mass | none exists | must be expressed as `engine.thrust_static` (jet.json:44), `aero.wing_k` (:24), `aero.cd0` (:31), `handling.roll_peak_deg` (:67), all in `Cfg.from_table` (flight_model.gd:119-214) |
| Airframe health | jet.json:199 `health.max` 100 | jet_flight.gd:225; jet_damage.gd:47; HUD reads the global table again at jet_flight.gd:1616 |
| Part shares | jet.json:425 `damage.parts` {18, 18, 18, 18, 10, 10, 8} | jet_damage.gd:46-53 |
| G and speed limits | jet.json:37-41 `g_limit` 7, `g_overstress` 8.5, `vne` 165 | Cfg |
| Turnaround | jet.json:235 `turnaround_s` 20 | jet_hub.gd:98-100 |

The exact plug-in point: a new flight module's `jet_start(flight)`. It runs at jet_mods.gd:49-53, after `_start` has set health, ammo, bombs and fuel (jet_flight.gd:225-228) and after every module is instanced, so `JetMods.find(flight, &"JetWeapons")` already answers.

### 2.2 The Sherman

| Thing | Fact | Evidence |
|---|---|---|
| What it is | a scripted set piece: arrives round 25, helps to 34, a dive bomber destroys it on 35 (map00; map01 has a "pithead" Sherman row in progression.json:699-701) | sherman.json:2; sherman_event.gd:316-319 |
| Seats | one: `driver`, who also lays and fires both guns. `enum Seat { NONE, IN, SEATED, OUT }` is the climb state, not seats. No commander, loader or bow gunner | sherman_tank.gd:30, 49, 1040-1066 |
| Shells | one type: 75 mm HE. Damage = round health x lerp(`gun_damage_edge_frac` 0.15, `gun_damage_frac` 0.7) within `gun_radius` 6 m (`gun_inner_m` 2), reload `gun_reload_s` 6.5 | sherman_tank.gd:794-818 (fire_main); sherman.json:80, 91-94 |
| Coax MG | `mg_rate` 9, `mg_damage_frac` 0.03 of round health, `range` 50 | sherman_tank.gd:778, 1522; sherman.json:64-68 |
| Armour | `hp_base` 8000 x (1 + 0.35 per extra player); `swipe_damage` 30; outside the assault hp stops at 1 and the driver is put out (`lockout_s` 30, `repair_s` 60) | sherman_event.gd:148-149; sherman_tank.gd:607-621, 632-634; sherman.json:5-6, 11, 133-134 |
| Driving | `drive.speed` 3.2, `reverse_speed` 1.6, `accel` 1.6, `pivot_rate_deg` 34, crush `crush_damage_frac` 1.2 | sherman.json:110-134 |
| Kill credit | every Sherman kill goes to player 0 (`&"sherman_75"` / `&"sherman_mg"`, by 0): no Scrip, and no player gets the kill. Tank-wide counters `kills, drives, driver_shells, crushed, bails` | sherman_tank.gd:63-77, 778, 818, 1522 |
| Model | built in code (ProcKit), parts hull, turret, gun, wheel, sprocket, idler, roller, link (+ `_detail`, `_far`). Applique plates and stowage are baked into the hull. No skirts, no separate armour kit, no Blender source | sherman_mesh.gd:3, 7-22 |

### 2.3 UPDATE 39's aircraft and armour

| Vehicle | What it is | Evidence |
|---|---|---|
| "Courier" bomber | a paid squad shuttle between the Inn and Kaltenbrunn on a fixed curve. Nobody flies it and it drops nothing. Four gun seats (Dorsal, Tail, Port waist, Starboard) taken by riders in boarding order; bots are invited aboard and shoot | front_bomber.gd:74, 99, 256-262; front_bomber.json:12-17 |
| Bomber guns | host-authoritative hitscan ("The client can request a direction, never an origin, target or damage"): `damage` 155 or round health x 0.38, `air_damage` 48, `range_m` 300, `interval_s` 0.125. Kills are credited to the gunner as weapon `&"m1919"` | front_bomber_guns.gd:2-3, 82-111; front_bomber.json:18-23 |
| Fighters | still the one Ho 229, now with two airfields (`front_fighter.gd`: docks, strips, park, landing confirmation) plus one Escort Ho 229 per player slot flown by squad bots on the host (`front_wing.gd`, `front_pilot.gd` extends JetBotPilot) through the same JetFlight | front_fighter.gd:17-36, 112-123; front_wing.gd:26-68, 93-113 |
| Tiger, IS-2 | hostile armour (group `hostile_armour`), never crewed. Damage table by weapon kind: bullet 0.14, launcher 1.65, explosive 0.75, sherman_75 2050, rocket 2.7, missile 3.6, bomb 1.4, cannon 0.28; 1500 Scrip | front_armour.json:11-13; front_armour.gd:5, 432-493 |
| Army transport | the end-of-round extraction lorry, staged, not crewed | extraction/army_transport.gd:1-3 |

### 2.4 Other crewable things, and two loadout precedents already in the tree

| Vehicle | Upgrade system today | Evidence |
|---|---|---|
| Horse | in-match tack bought with Scrip: `upgrades` rows {id, name, cost, desc, `mul` {"block.key": factor}, `add`}; `HorseRules.upgraded(owned)` returns the overlaid table; worn on the model (`HorseMesh.fitted_mesh`); host buys, `net_upgrades` mirrors | horse.json `upgrades`; horse_rules.gd:232; horse.gd:260-272, 301 |
| Krad | in-match garage, four tracks (ram, engine, armor, brakes) x 3 levels, stored as replicated match flags `krad_upgrade_<track>`; visible parts rebuilt by `KradFittings.fit(levels, ...)` in code | motorcycle.json `garage`; krad_garage.gd:6-7; krad_fittings.gd:8 |
| Flak emplacements | bought for 4000 Scrip, fire by themselves, a human can man one; airfield flak gun and searchlights (TotenvogelStation) | flak_emplacement.gd:1-16, 172, 459; flak_line.json |

### 2.5 Models and where they are generated

| Model | Source | Separate visible stores today |
|---|---|---|
| Ho 229 | `tools_src/blender/world/ho229.py` + `ho229_shape.py` -> `assets/ours/world/ho229/model.glb` (ho229_model.gd:3) | none. Bomb racks are part of the body (ho229.py:728-735). Anchors `Hardpoint_L / _R` exist as empties (ho229.py:1578; ho229_model.gd:32-33). The only drawn bomb is a CapsuleMesh made at the drop (jet_flight.gd:1706). Missile and rocket rail positions are data only (jet_weapons.json:19, 36) |
| Sherman | `sherman_mesh.gd` in code | none (see 2.2) |
| Tiger, IS-2 | `tools_src/blender/world/front_armour.py` through `tools_src/blender/front_metal.py` (`export_lods(directory, config, build)`, three LODs) | n/a |
| Courier | "evacuation Courier mesh" reused (front_bomber_airframe.gd:1-3); `tools_src/blender/world/evac_bomber.py` exists | guns are nodes (`plane.guns[i]`) |

### 2.6 Vehicle XP and vehicle stats

None exist. `ProfileSave._default_stats()` is {matches, kills, headshots, downs, revives, eggs, scrip, rounds, boards, doors} (profile_save.gd:215-217). No medal or challenge names a vehicle (grep of medals.json and challenges.json: no hit). The only profile write from this area is the jet how-to counter `hints_seen.jet_flights` (jet_flight.gd:1637-1647). A jet kill by the local pilot does count as a kill and pays kill XP, but is not in `weapon_kills` because that needs the id in weapons.json (profile_save.gd:1529-1553). Bomber-gun kills land in `weapon_kills.m1919` (weapons.json:1097 has m1919).

## 3. How it is wired

| Step | Who | Evidence |
|---|---|---|
| Jet start | the airframe's Use -> `JetFlight.begin` -> `JetHub.start`; a client asks the host (`net_by_start(pid, airframe_path)`), the host mirrors `net_start(pid, airframe_path)`. No other payload | jet_hub.gd:121-131, 152-169 |
| Who simulates the jet | the pilot's own machine runs JetFlight (position, fuel, ammo, damage, the demons); every other peer draws a `JetFollower` from the pilot's mirrored body with a fresh `JetFlight.make_model(airframe)` | jet_hub.gd:172-185, 491-541 |
| Host checks on a client pilot | hits on remote targets clamped to `net.max_hit` 4000 and only while flying; demon pay capped to the waves reported and spaced 0.3 s; launches are ghosts | jet_hub.gd:303-315, 257-284, 390-394; jet_weapons.json:126 |
| Jet end | the pilot's machine calls `hub.local_ended(pid, airframe, landed, xf, turnaround)`; a client's goes through `net_by_end`. `landed` is the client's word; the host checks it only when `front != null` (`front.confirmed`) | jet_flight.gd:1320-1329; jet_hub.gd:190-226 |
| Escorts | host only: `front_wing._launch` -> `hub.start_escort(bot, Escort)` -> a real JetFlight with `input_override = pilot.tick(dt)` each tick; `JetAssist.apply` is called at launch and again when it turns for home | front_wing.gd:93-113, 202-213; jet_hub.gd:136-147 |
| Sherman | `ShermanEvent._spawn_tank` on the host calls `tank.setup(cfg.tank, cfg.assist, tank_hp(players), cfg.drive, map_cfg)`; clients get `net_tank(pos, yaw, hp_max)`. The host decides who boards (`on_use` -> `net_board`), what a shell does (`net_by_fire_main`, checked against reload and range), the MG (`net_by_mg`); the driver's machine moves the hull and reports (`net_by_drive_state`, checked by `ShermanRules.plausible_move`) | sherman_event.gd:316-337; sherman_tank.gd:998-1019, 1445-1481 |
| Bomber | all on the host; state published in `GameState.flags["front_bomber"]` | front_bomber.gd:7, 115 |
| Classic Rules | `GLSettings.values["classic_rules"]`; the host's value is applied on every peer at match start. No vehicle file reads it today | net.gd:1239-1248; game_state.gd:200-201; grep of gravelight/world and gravelight/bots (only bank_account.gd, hard_truth.gd, bot_squad.gd) |
| Riding state | `Player.begin_carry(by)` / `end_carry(by)` is the one place a body enters or leaves a vehicle, but several carriers call it on the rider's own machine only (Sherman: `if p.is_local`, sherman_tank.gd:1058-1059) | player.gd:2390, 2420 |
| Test and headless seams | `JetFlight.input_override`, `test_zombies`, `manual`, `frac_override`, `assist_level`; `JetWeapons.seed_next`; `ShermanTank.input_override, aim_override, fire_wanted, mg_wanted, dismount_wanted`; `JetBotPilot.test_pack` (jet_bot_pilot.gd:37); pure classes JetRules, FlightModel, JetDamage, ShermanRules, HorseRules, MotorcycleRules | jet_flight.gd:57-58, 77, 83, 138; jet_weapons.gd:39; sherman_tank.gd:55-59 |

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A7 jet: choose guns | one fixed cannon | jet.json:158-188 | 2-3 gun options as overlays of `cannon.*`; per-flight copies for JetFlight `_cc` and `JetGunnery.cc` |
| A7 jet: rockets | fixed 24 Hagel | jet_weapons.json:22-37 | store counts per loadout; refill must use the loadout's count (`rearm`, `take_load`, `_rocket_load`) |
| A7 jet: bombs | fixed 6 | jet.json:189-197 | count and size options; visible bombs |
| A7 jet: missiles | fixed 4 Irrlicht (+2 from the airship) | jet_weapons.json:4-21 | counts per loadout, stacking rule with `missile_bonus` |
| A7 jet: drop tanks | no store | 2.1 | fuel max up, drag up, thrust per mass down, a jettison rule, a model |
| A7 jet: flares | none, and nothing guided hunts the jet | 2.1 | a new mechanic (see 7) |
| A7 jet: armour | 100 points in 7 parts | jet.json:198-201, 425 | part-share overlays through `JetDamage.configure(table)`; cost in thrust, lift, roll |
| A7 real trade-offs speed / payload / survivability | no weight concept | flight_model.gd:9-11 | a data rule that turns store weight into `thrust_static`, `wing_k`, `cd0`, `roll_peak_deg` |
| A7 Sherman: shell types | one HE shell | sherman.json:80-94 | shell rows (for example HE, canister, AP against `hostile_armour`), a switch key, HUD, host check |
| A7 Sherman: extra armour | hp formula only | sherman_event.gd:148-149 | an armour kit with a cost (speed, pivot) and a model |
| A7 Sherman: crew perk | no crew | sherman_tank.gd:49 | a passive perk row; a second seat is a separate, larger build |
| A7 bomber and anything else crewable | bomber guns fixed; horse and Krad have in-match Scrip upgrades | 2.3, 2.4 | a decision (see 7); at least XP and stats |
| A7 vehicle levels and XP from flying, fighting, bringing it home | none | 2.6 | a vehicle XP table, host-side events, level curve and caps |
| A7 bots pick sensible loadouts | bots fly escorts and man bomber guns with the stock load | front_wing.gd:93-113 | a preset per bot role at `front_wing._launch` and for bot mode |
| A7 model the visible parts (pylons, bombs, tanks, skirts) | two hardpoint anchors, baked racks, no stores, no skirts | 2.5 | store and kit models, a fittings script on the flight model, the follower and the parked airframe |
| A8 crew roles | bomber has 4 named gun seats; Sherman 1 seat; flak gun and searchlight stations exist; no role tracking or reward | front_bomber.json:12-17 | role ids, host-side "stuck to the job" timers, a capped reward |
| A5 time in each vehicle | none | 2.6 | host timers from its own registries (`JetHub.flights`, `ShermanTank.driver`, bomber `riders`, horse and Krad riders) |
| A5 kills from each vehicle | jet ids exist on the kill signal; Sherman kills go to player 0; bomber kills read as m1919 | event_bus.gd:15; 2.2; 2.3 | stats keyed by the vehicle weapon ids; a stats-only driver credit for the Sherman; a distinct id (or a vehicle tag) for bomber guns |
| A5 flights, landings, crashes | per-flight booleans in memory only; the host is told only `landed` | jet_flight.gd:63-65; jet_hub.gd:202 | a flight-end report with kind (landed, crashed, bailed, climbed out) and host sanity limits |
| Rule 3 Classic Rules off-switch | not referenced by vehicles | section 3 | the loadout resolver returns the stock load when `classic_rules` is on; XP and stats still record |
| Section 10 "a vehicle loadout applied" smoke | none | section 8 | new smoke |

## 5. Extension points

| Need | Attach here | Why it avoids a rebuild |
|---|---|---|
| Loadout data | new `data/gravelight/vehicle_loadouts.json` with rows of `mul` / `add` on dotted "block.key" paths | same shape as horse.json `upgrades` (horse_rules.gd:232) and jet_assist.json `model` (jet_assist.gd:146-170) |
| Pure resolver | a new pure class (for example `VehicleLoadout.resolve(vehicle, picks, level, classic) -> table`) | mirrors `HorseRules.upgraded`; unit-testable without a scene |
| Jet: applying it | a new flight module named by the new table's `jet_mod`, added to `JetMods.TABLES` (jet_mods.gd:25; that file is not in UPDATE 39's diff). In `jet_start`: build the merged jet table once, then set `flight._cc`, `_bc`, `_fc`, `flight.fm = JetAssist.cfg_for(level, merged)`, `flight.damage.configure(merged)` then full health, `flight.ammo`, `flight.bombs`, `flight.s.fuel`, `JetWeapons.wc` (a merged copy) then `rearm()`, `weapons.proj.mc / rc`, `weapons.sight.bombs_c`, and `flight.guns().cc` | every one of these is a public member today; no edit to jet_flight.gd, jet_hub.gd or jet_missiles.gd is needed for the numbers |
| Jet: visible stores | a fittings Node made by the same module, parented to the flight's model at `Hardpoint_L / _R` and at the rail positions; reuse on `JetHub.JetFollower._model` and on the parked airframe | the KradFittings pattern (krad_fittings.gd:8); anchors already exist |
| Jet: telling other peers | a replicated match flag per pilot (for example `veh_loadout_<pid>`) set by the host when it accepts the start | the Krad and the bomber already publish through `GameState.flags`, which rides the state snapshot; it avoids changing the `net_start` arguments |
| Sherman: applying it | overlay copies of `cfg / acfg / dcfg` passed to `ShermanTank.setup` or swapped at `_board(p)` on the host | `setup` already takes the three dictionaries (sherman_tank.gd:340-346) |
| Sherman: visible kit | a fittings script beside ShermanMesh, or Blender parts added as children of `body` / `turret` | no ShermanMesh rebuild |
| Bomber guns | a per-gunner overlay of `spec` inside `net_by_fire` (host) | the host already computes damage per shot (front_bomber_guns.gd:101-105) |
| Bot presets | `front_wing._launch` (after `hub.start_escort`, front_wing.gd:101-106) and PlayerBot's bot mode | one place per bot kind |
| Vehicle XP and stats | a new host-side recorder node listening to `GLBus.enemy_killed` (weapon ids `jet_*`, `sherman_*`), `JetFlight.ended`, `ShermanTank.bailed / wrecked`, and polling the registries in section 3 | no vehicle file needs a stats call inside it |
| Models | `tools_src/blender/front_metal.py` `export_lods` for every new store and kit | UPDATE 39's hard-surface pipeline, already used by front_armour.py |

## 6. Hazards

| # | Hazard | Evidence |
|---|---|---|
| 1 | UPDATE 39's vehicle and flight files (the list to stay out of; `git diff --stat 88a45bae9 HEAD`). Jet: `jet_flight.gd` (85), `jet_hub.gd` (45), `jet_assist_hud.gd` (29), `jet_landing_mod.gd` (18), `jet_missiles.gd` (18), `jet_instructor.gd` (9), `jet_target_hud.gd` (9), `jet_controls_mod.gd` (8), `jet_autoland.gd` (7), `jet_targets.gd` (6), new `front_fighter.gd`, `front_wing.gd`. Airfield: `ho229.gd` (14), `ho229_model.gd` (29), `evac_bomber.gd` (4). Sherman: `sherman_event.gd` (50), `sherman_tank.gd` (25), `fire_patch.gd` (81), `air_raid.gd` (2), `stuka_plane.gd` (2). New: `front_armour.gd`, `front_armour_art.gd`, `front_bomber.gd`, `front_bomber_airframe.gd`, `front_bomber_guns.gd`, `front_strip.gd`, `front_strip_art.gd`, `extraction/army_transport.gd`, `extraction/army_lorry.gd`, `extraction/extraction.gd`. Others: `flak_line/flak_emplacement.gd` (44), `motorcycle/motorcycle.gd` (4). Bots: `bots/front_pilot.gd` (new), `bots/jet_bot_pilot.gd` (2). Data: `jet.json` (4), `jet_assist.json` (31), `jet_controls.json` (6), `sherman.json` (4), `vehicle_bots.json` (11), `motorcycle.json` (2), `front_*.json`, `army_transport.json`, `perk_layout.json` (18). The other session is still working, so this list can grow |
| 2 | Needs of UPDATE 40 that would touch those files: a loadout argument on `net_start`; a flight-end kind on `net_by_end`; Sherman shell types (`fire_main`, `net_by_fire_main`), armour (`_spawn_tank`), a second seat (`_board`), driver kill credit; bomber gun overlays (`front_bomber_guns.gd`); bot presets (`front_wing.gd`); stores shown by `ho229_model.gd`. Section 5 gives a route round the first two and the last; the Sherman and bomber items cannot avoid UPDATE 39's files, which is why A7 is last |
| 3 | `JetAssist.apply` overwrites `flight.fm` from the global jet table, and it runs mid-flight: the cockpit's level key (`cycle`) and the escorts' turn for home | jet_assist.gd:117, 126, 188-192; front_wing.gd:207. A loadout's flight numbers vanish there unless the module re-applies them (or jet_assist.gd, not in UPDATE 39's diff, takes the table from the flight) |
| 4 | The Cfg objects are shared caches (`JetRules._cfg_of`, `JetAssist._cfg_cache`). Changing one in place changes every flight, the escorts included | jet_rules.gd:72, 86-93; jet_assist.gd:143, 159-170 |
| 5 | 41 direct `GLData.table("jet")` reads in 23 files. Known stale readers after an overlay: the HUD's health percentage (jet_flight.gd:1616), JetGunnery, JetMissiles, JetBombsight, JetBotPilot (jet_bot_pilot.gd:92-93), `JetWeapons._rocket_load` (jet_weapons.gd:71) | grep count; lines as given |
| 6 | Client authority: a client pilot's machine owns ammo, fuel, speed and damage taken. The host cannot check that a client flies the loadout it was granted; it can only validate the pick at the start and keep its hit caps. A bigger warhead over `net.max_hit` 4000 is silently clamped on remote targets | jet_hub.gd:303-315 |
| 7 | `landed` is the client's word when `front == null`, so "landings" and "brought it home" XP need host limits (one end per start, a minimum airborne time seen by the host) | jet_hub.gd:202-216 |
| 8 | Unresolved native crash on boarding the jet (T-380). The file says one suspect is "the new flight modules' start"; a new module's `jet_start` runs at that exact place | jet_perf.json:11; jet_mods.gd:30-32 |
| 9 | Damage is round-scaled everywhere (`damage_frac` x `RoundManager.current_health()`), so a damage multiplier never fades. Rule 1 needs hard caps in the loadout table and sidegrades, not straight upgrades | jet_rules.gd:208-220; sherman_tank.gd:794-818 |
| 10 | The Sherman's hp is the round-25 assault's boss bar. An armour kit there changes a set piece's difficulty for the whole squad | sherman_tank.gd:607-621 |
| 11 | Bomber-gun kills count as m1919 kills. With A2 weapon levels a gunner's seat would level the m1919 | front_bomber_guns.gd:103; profile_save.gd:1549; weapons.json:1097 |
| 12 | The real profile: the jet writes `hints_seen` and saves on the first flights. Headless runs are redirected to `user://_headless_profile.json`; a windowed tool or capture is not, so vehicle XP probes there need a test profile | jet_flight.gd:1637-1647; profile_save.gd:20-22, 553-560 |
| 13 | Performance: stores add meshes to the flight model, every follower and every escort (up to `max_players` escorts, front_wing.gd:59). Keep one merged mesh per store set with LODs; build nothing per tick | jet.json:445 `model.lod` |
| 14 | The web build: I found no vehicle-specific web switch and did not verify that the jet or the hub run there. Not verified |
| 15 | The egg guard and perk_layout.json: nothing in this area needs them |
| 16 | JetBotPilot never fires rockets (it sets `weapon_set` 0 once) and reads bomb and cannon numbers from the global table; a rocket-heavy bot preset would be wasted | jet_bot_pilot.gd:92-93, 541-543 |

## 7. "You decide" inputs

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | Jet loadout shape | (a) free pick per slot; (b) slots with a weight budget; (c) 4-5 fixed presets | (b): a budget makes every pick cost something, which is rule 1, and it maps onto the four Cfg numbers in 2.1 |
| 2 | How weight acts | (a) fixed for the flight; (b) lightens as stores leave | (a) first: Cfg objects are shared caches (hazard 4), and a fixed overlay is testable against today's numbers |
| 3 | Stock loadout | (a) today's exact load is level 1 and Classic's; (b) a weaker starter | (a): the stock jet then flies byte-for-byte as now, so every existing flight test stays valid |
| 4 | Flares | (a) break a demon's tail or run for a few seconds; (b) spoil the edge flak's aim; (c) leave flares out and log it | (a): the demons are the jet's main threat and have a TAIL state in data (jet.json:281-286); Nachtmahr code not read, so cost not verified |
| 5 | Whose loadout the Sherman uses | (a) the driver's, while they drive; (b) the host's; (c) the best in the squad | (a): the host already decides who is in (`on_use`), and it stays personal like a gun build |
| 6 | Sherman armour | (a) raises the assault's hp; (b) only softens the driven state (swipe damage, lockout, repair) | (b): keeps the round-25 set piece as tuned (hazard 10) |
| 7 | Sherman crew perk | (a) a passive perk row (reload, repair, turret rate); (b) a real second seat | (a) for A7; (b) only as an A8 "crew roles" build if budget allows, since it rewrites boarding and the net calls in an UPDATE 39 file |
| 8 | Bomber loadout | (a) a belt choice per gunner; (b) no loadout, XP and role stats only | (b): it is a 4-seat shuttle with no pilot and no bombs, and (a) edits front_bomber_guns.gd for little gain |
| 9 | Horse and Krad | (a) leave the in-match Scrip upgrades alone and add stats and XP; (b) add a persistent loadout | (a): they are already match economy; a free persistent start would undercut it |
| 10 | Vehicle XP sources | airborne or driving time, vehicle kills, a safe return | all three, each capped per flight and per match, counted on the host; time alone must not out-earn fighting |
| 11 | Sherman and bomber kill credit for stats | (a) stats-only credit to the driver or gunner, still no Scrip; (b) leave at player 0 | (a): A5 asks for kills from each vehicle and the Scrip rule stays untouched |
| 12 | Where the loadout is chosen | (a) the menu's Vehicles screen, saved in the profile; (b) at the hangar in the match | (a), with the hangar showing what is fitted: A9 lists Vehicles as a menu and the match economy is not touched |
| 13 | Store models | (a) Blender generators through front_metal.py for jet and Sherman; (b) code-built ProcKit parts for the Sherman | (a) for both: the order names that pipeline, and ProcKit skirts would not get the three LODs |
| 14 | Bot presets | one preset per role in data: escort (air-to-air, no bombs), bot mode (stock) | escorts fly cover and JetBotPilot uses missiles and cannon only (hazard 16) |

## 8. Tests and smokes

Existing cover (file names under gravelight/tests/unit and gravelight/tools_src; none were run):

| Area | Unit tests | Smokes |
|---|---|---|
| Flight model, jet | test_flight, test_t295_flight, test_u23_flight_model, test_u23_flight_profile, test_u23_instructor, test_u23_jet_damage, test_u23_jet_gunnery, test_u23_jet_camera, test_u23_ho229_model, test_u27_assist(_random), test_u27_landing, test_u27_weapons(_targets), test_u27_demons, test_u27b_controls, test_u27b_gcas, test_u27b_fall, test_u27b_flak, test_u27b_perf, test_u29_flight | smoke_jet_flight, smoke_jet_weapons(_online), smoke_jet_demons_online, smoke_jet_flak, smoke_bailout(_online), smoke_ho229_canopy, smoke_airfield, smoke_flight_census |
| Sherman | test_sherman, test_tank_camera | smoke_sherman, smoke_map01_sherman |
| UPDATE 39 | test_front_fighter, test_front_pilot, test_front_bomber, test_front_armour(_art) | smoke_front_fighter(_online), smoke_front_wing, smoke_front_bomber(_online), smoke_front_strip, smoke_front_armour |
| Bots | test_u27b_vehicle_bots | smoke_botmode_jet, smoke_botmode_tank |
| Others | test_motorcycle, test_horse_gait, test_u29_flak_line | smoke_motorcycle, smoke_krad_garage, smoke_horse, smoke_horse_tack, smoke_flak_line(_bots) |

New ones the order needs here:

| New | What it proves |
|---|---|
| Unit: resolver | the stock pick returns today's numbers exactly; every row stays inside its caps; Classic Rules returns stock; an unknown or locked id is dropped |
| Unit: jet apply | after `jet_start`, ammo, bombs, missiles, rockets, fuel, health and `fm` match the resolved table; `take_load` and `rearm` refill to the loadout's counts; an assist-level cycle keeps the loadout (hazard 3) |
| Unit: trade-offs | a heavy load measurably lowers top speed or climb and raises stall speed in FlightModel; armour lowers roll rate |
| Unit: Sherman | a shell row changes radius, damage and reload; the armour kit does not change the assault's hp (if 7.6 b) |
| Unit: vehicle XP and stats | flights, landings, crashes, time and kills by vehicle from scripted events; sanity limits reject an end without a start and an impossible airborne time |
| Smoke: "a vehicle loadout applied" (section 10) | headless: start a flight with a non-stock loadout through `input_override`, read the stores back, land, see XP and the stat rows |
| Two-peer smoke | a client's pick the host has not unlocked falls back to stock; the follower shows the same store set; both players' vehicle stats are recorded |
| Bot smoke | an escort launches with its preset and uses it |
| Model checks | LOD triangle budgets for each store GLB (the test_front_armour_art pattern) |

## 9. Open questions for the lead

1. Will UPDATE 39 still change `JetHub.net_start` / `net_by_end` or `ShermanTank` boarding? The flag route in section 5 assumes the argument lists stay as they are.
2. Which API does the A5 stats work expose for host-recorded per-player counters? The vehicle recorder in section 5 should call it and not write the profile itself.
3. Is a stats-only kill credit for the Sherman's driver acceptable, given its guns deliberately pay nothing (sherman.json:106)?
4. Should bomber-gun kills keep counting as m1919 kills once weapons have levels (hazard 11)?
5. The jet exists only on map00 after a five-part repair, and the Sherman only in rounds 25 to 34. Is a vehicle loadout that most matches never reach acceptable, or should the Vehicles menu say when each one appears?
6. T-380 (the boarding crash) is still marked open in jet_perf.json:11. Is it safe to add a flight module before it is closed, or should the loadout module ship behind a data switch?
7. Does the balance soak in section 10 need a vehicle arm? Squad bots never take the human's jet (`can_fly` refuses them) and only fly escorts.
