# T-363: Easier to control (UPDATE 27 section 3)

**DECISIONS paragraph (for the lead to paste into docs/DECISIONS.md):**

> **T-363 (UPDATE 27 §3, easier to control).** The Ho 229 has three assist levels, set by `jet_assist_level`
> (default **Easy**; an old settings file without `jet_assist_rev` gets Easy once, the `prone_rev` pattern) and
> switched in flight with K (`jet_assist_cycle`, a HUD note). `JetAssist.apply` puts a flight on a level: UPDATE 23's
> switches (`control_mode`, `assist`), the flight model's Cfg (Easy's `model` overrides in `jet_assist.json`; Assisted
> and Direct fly `JetRules.cfg` itself, so UPDATE 23's tests pass unchanged on them), the instructor's table and
> Easy's state. **Easy:** the mouse (or the pad's left stick, or the keys) points and the instructor flies there; hands
> off, the wings come level (once the nose is within 3 degrees of the aim, the aim follows the nose) and the height is
> held; 5 G, a 3.5-degree alpha margin and the slow protection mean no stall or spin; a 40 m floor looks 4 s ahead and
> holds off the approach **whatever the gear** (a deviation: the gear is the assist's on Easy, and the random stick
> found a crash when a gear still coming up after a left approach dropped the floor); on the approach a glide floor
> (3.5 % down to the threshold), none over the strip, none while the auto-land flies (`inp["autoland"]`, T-364); a
> gentle turn home (9 degrees of lead past the track, up to 22.5 at `turn_m`) that starts when the jet will be past
> `warn_m` in 5 s and never softens a harder turn of the pilot's; past `turn_m` UPDATE 23's hard turn as on every
> level; the throttle holds a set speed in a 60..105 m/s band the throttle keys move, eased to 1.1 x the landing
> stall over the last 200 m to the threshold and closed in the flare; gear and flaps automatic; take-off on throttle
> up held or after 2 s at idle; engines idle in 1.2 s, full 1.3 s later; no overstress, overspeed or gear damage (new
> `Cfg` switches `hurt_overstress`, `hurt_overspeed`, `hurt_gear`, default true); fuel burns 1/1.6. **Assisted** is
> UPDATE 23's instructor plus the aim pull; **Direct** is UPDATE 23's direct mode. **Aim help:** a soft pull of the
> aim toward a hostile's lead point (0.35 Easy, 0.2 Assisted, 0 Direct, x4 a second, at most 6 deg/s, only within 4
> degrees), read from `JetTargets.all` only; a settings row turns it off. Easy and Assisted draw two distinct markers
> (the aim: a winged white ring; the gun: an open gold cross whose gap holds T-365's lead ring). The camera on Easy keeps a third of the shake and the G
> squeeze and a level horizon in the chase view; H held turns the view (not the aim) to T-365's selected target or the
> nearest hostile. The whole pad layout is in `input_defaults.json` (Milestone 1).

**Milestone 1: the pad layout, commit 045224e1** (`data/gravelight/input_defaults.json`, branch `u27-3-assist`).

## What was built

| Piece | Where |
|---|---|
| Levels, Easy pointing / floor / band / approach, aim pull, look target (frozen API `LEVELS`, `setting`, `of`, `pick`, `f` kept) | `gravelight/world/jet/jet_assist.gd` |
| The assist's flight module (K cycle, take-off latch, band, gear, flaps, flare, airbrake, look-target key, `inp["autoland"]`) | `gravelight/world/jet/jet_assist_mod.gd` (`JetAssistMod`, the `jet_mod` of `jet_assist.json`) |
| The two reticles, notes ("TURNING HOME", "ASSIST: EASY"), Easy's readout (SET n km/h, APPROACH, AUTO-LAND) | `gravelight/world/jet/jet_assist_hud.gd` (`JetAssistHud`; `JetHud.reticles_external`) |
| Every number | `data/gravelight/jet_assist.json` (per-level triples; `_doc` on every block) |
| Cfg switches (default = today) | `flight_model.gd`: `hurt_overstress`, `hurt_overspeed`, `hurt_gear` |
| Hooks in the flight | `jet_flight.gd`: `easy`, `_easy_input`, `floor_look_s`, the level applied in `_start`, Easy's warnings |
| Camera | `jet_camera.gd`: `calm`, `level_horizon`, `look_target` |
| Settings | `settings.gd` (`jet_assist_rev`, `jet_aim_pull`, the migration); `menu_settings.gd` Controls > "Flying (the Ho 229)": Assist level, Aim help |
| Test pilot Easy mode | `tools_src/jet_test_pilot.gd` (`easy`: only the aim; throttle up held on the ground, down on the rollout) |
| Smoke | `smoke_jet_flight.gd` `--level=easy|assisted|direct`, a MEASURE line per circuit |
| Captures | `jet_feel_shots.gd --level=` |

### The `inp["autoland"]` contract for T-364
T-364's auto-land sets `inp["autoland"] = true` in its own `jet_input` every tick it flies. `JetAssistMod.jet_step`
copies it to `flight.easy.autoland`; from the next tick Easy stands down: no band, no automatic gear / flaps / airbrake,
no floor (`JetAssist.easy_floor`), and the HUD reads AUTO-LAND. `JetAssist.autoland(flight)` answers whether it does.
The auto-land's own `jet_input` must come after the assist's in the mod order (it does: assist, landing, weapons).

### Decisions taken on the way
- **Easy's floor holds off the approach whatever the gear** (brief: "off once the gear is down"). On Easy the gear is
  only down on the approach, and a gear still coming up after an approach was left took the floor away: the seeded
  random stick flew into the ground that way. Over the strip and with the auto-land it is off, as briefed.
- **On the approach a glide floor** (3.5 % of the distance to the threshold) instead of none.
- **The approach** is entered lined up within 15 degrees of either end's centre line, 1200 m out, heading within 35
  degrees, under 40 m + 12 % of the distance, the aim not climbing past 3 degrees; it ends past 55 degrees, 40 m higher,
  or with the aim 8 degrees up, except in the flare (over the strip or under 8 m: the nose comes up to land).
- **The turn home** begins where the jet will be past `warn_m` in 5 s (with only 100 m between `warn_m` and `turn_m`
  a turn from the line itself cannot stay inside); it is gentle (about 1.6 G) and never softens a pilot's harder turn
  home; past `turn_m` UPDATE 23's hard turn flies it on every level. The furthest a circuit or the random stick got:
  see the table.
- **The pad**: no button was free, so buttons are shared where the old job is automatic or ignored on Easy (see the
  wiki); D-pad up / left / down keep the ping, the rocket jump and the squad orders. No pad default for the weapon
  mode, the bomb view, the assist cycle, the engine, the gunsight view (bind in Settings > Controls).
- **The test pilot's Easy mode** holds throttle up for the take-off and down on the rollout (the brakes); in the smoke's
  Easy circuit it also holds throttle down on the downwind leg (a player slows for a circuit; Easy keeps 80 m/s
  otherwise and the base turn swings out past the bounds), aims at the very start of the 116 m strip and flares at 6 m.
- **UPDATE 23's tests** that build a flight (`test_t295_flight`, `test_u23_jet_gunnery`, `test_u23_jet_damage`) pin
  the level to Assisted in their setup; their assertions are unchanged.

## Measurements (smoke_jet_flight on Map 0, the whole circuit)

| | Easy | Assisted | Direct |
|---|---|---|---|
| max G | 4.40 | 5.41 | 5.39 |
| max AoA (critical 15.0) | 11.6 deg | 12.5 deg | 12.5 deg |
| lowest height (climb-out to final) | 45 m | 29 m | 31 m |
| furthest from the centre (warn 800, turn 900) | 700 m | 865 m | 861 m |
| take-off roll (116 m strip) | 53 m | 52 m | 65 m |
| fuel per circuit (of 100) | 16.4 | 29.3 | 29.2 |
| touchdown | 5.0 m/s sink, 34 m/s, 60 m rollout | 3.1 m/s, 36 m/s, 66 m | 3.1 m/s, 36 m/s, 69 m |

Assisted and Direct are UPDATE 23's numbers (the same Cfg, the same instructor). Easy's circuit is the same pattern
flown by the test pilot's Easy mode, so it is not the same flight: Easy keeps 4.5 G and its floor, its fuel burns at
1/1.6 and the circuit is shorter (the slower downwind and the tighter base). Easy's touchdown is firm (5 m/s, the
airframe took 12 %): on the 116 m strip the pilot that only points has to aim at the very start; the auto-land
(T-364) and the 340 m runway are what make Easy's landings soft.

The seeded random stick on Easy (`test_u27_assist_random`, 5 seeds x 5 simulated minutes): no crash, no stall (0.00),
4.5..4.8 G, 11.8..12.0 degrees of AoA (critical 15), furthest 1046..1182 m (limit: `turn_m` + the hard turn's radius
at 120 m/s = 1235 m), lowest 18 m off the approach.

## Captures
Rendered off-screen on Map 0 (`jet_feel_shots --level=easy --views=chase,cockpit --sits=cruise,turn,fire --no-night`),
copied to the main checkout's `morning/screenshots/u27/after/t363_assist/`. In the turn the white winged ring (the aim)
and the open gold cross (the guns) stand apart and read as two things; in level flight they sit on each other (a cross
in a ring). The chase view keeps the horizon level while the jet banks (Easy). T-365's amber bomb point sits below.

## Tests and smokes
Headless, after merging u27-lead 120abfdd: `check_scripts` 1233 scripts, 0 failed. GUT: test_u27_assist 24/24,
test_u27_assist_random 1/1, test_u23_flight_model 20/20, test_u23_instructor 7/7, test_t295_flight 20/20,
test_t294_rocket_man 10/10, test_mark_orders 29/29, test_u25_contract 13/13, test_u11_egg_guard 1/1,
test_u23_jet_gunnery 7/7, test_u23_jet_damage 11/11, test_u23_jet_camera 9/9, test_u27_weapons* 22/22.
Smokes: smoke_jet_flight (all parts: Assisted circuit, Direct circuit, weapons on Assisted, Easy circuit) PASS;
`--level=easy` PASS; smoke_jet_weapons PASS, smoke_airfield PASS, smoke_flight_census PASS.

## Wiki

### Flying the Ho 229: the controls

| | Keyboard and mouse | Controller |
|---|---|---|
| Point / fly | mouse (Easy, Assisted); W/S/A/D the stick on Direct, point on Easy | left stick (Easy: points; Assisted / Direct: the stick) |
| Look round | Alt held + mouse | right stick |
| Throttle up / down (Easy: the speed band) | Shift / C | A / B |
| Take-off (Easy) | hold Shift, or wait 2 s | hold A, or wait 2 s |
| Wheel brakes / airbrake | C held on the ground / B held | B held (the lever closed first) |
| Cannon | left mouse | right trigger |
| Bomb | right mouse | left trigger |
| Missile / rockets | R | Y |
| Next target / nearest target | Tab / T | X / RB |
| Look at the target (view only) | H held | LB held |
| Gear (Assisted, Direct) | G | D-pad right |
| Flaps (Assisted, Direct) | Z | X |
| Drag rudders (Assisted, Direct) | Q / E | LB / RB |
| Auto-land (T-364) | L | D-pad right |
| Assist level | K | (bind one) |
| Weapon mode / bomb view | 1 / M | (bind one) |
| Cockpit / chase view | V | R3 |
| Bail out | Space | L3 held |

### The three levels
- **Easy** (the default): point where you want to go and it flies there; let go and it levels its wings and holds its
  height. It cannot stall, spin or hit the ground (a 40 m floor), it turns home gently near the edge of the map, it
  starts its engines in about a second and takes off when you hold throttle up (or by itself after two seconds), the
  throttle keys set a speed (the HUD's SET, about 430 to 760 km/h on its dial), the gear and flaps work themselves, lined up with the
  runway it lowers them and slows for the landing, nothing breaks from hard flying, and the fuel lasts 1.6 times as
  long. The aim help nudges your aim toward a target near the reticle. A calmer camera.
- **Assisted**: UPDATE 23's mouse-aim instructor: point and it flies there, but the throttle, the gear, the flaps and
  the landing are yours, and the airframe can be overstressed. A lighter aim help.
- **Direct**: the stick is yours (W/S pitch, A/D roll, Q/E rudders, or the pad's left stick); no aim help.
