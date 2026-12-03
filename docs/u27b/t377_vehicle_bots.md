# T-377: bot mode in the tank and the jet (UPDATE 27b; the owner: "make bot mode work in tank and plane")

**DECISIONS paragraph (for the lead to paste into docs/DECISIONS.md):**

> **T-377 (UPDATE 27b, bot mode in the vehicles).** Bot mode (F6, `PlayerBot`) now plays the human's seat in the
> Ho 229 and the Sherman as it does on foot: the HUD tag says "flying the Ho 229: <state>" / "driving the Sherman:
> <state>", and any real input hands back on the next physics frame (`PlayerBot` runs at physics priority -20,
> before both vehicles, and clears every override in the same frame it switches off). In a vehicle the takeover list
> is the on-foot one plus the vehicle's own keys (`vehicle_bots.json` `takeover.jet_actions`; a mouse-wheel notch,
> the jet's throttle, too); the mouse keeps the on-foot threshold (in the jet the mouse is the aim). It goes in only
> through `JetFlight.input_override` and `ShermanTank.input_override` (plus the tank's `aim_override`,
> `fire_wanted`, `mg_wanted`, `dismount_wanted`). While a vehicle carries the player the on-foot brain is paused
> (`process_mode` disabled; in the jet the body's look IS the mouse-aim, so a brain turning the body flew the jet).
> **The jet** (`JetBotPilot`, `gravelight/bots/jet_bot_pilot.gd`, ticked by PlayerBot: no flight module, `jet_mod`
> stays empty) is a state machine flown by pointing on every assist level: take-off, climb, then each tick a fight
> (the demons and the airship's parts, through `JetTargets`; the lead marker from `JetGunnery.leads()`, the cannon
> inside `fire_deg`, one Irrlicht per target on a solid lock), else a bomb or strafing pass on the thickest pack of
> the dead (never within `safety_m` / `strafe_safety_m` of a player, a bot, a companion, Jakub or a survivor), else
> a patrol circle; over all of it the rules in this order: its own ground floor (or T-374's `gcas_of` when that is
> there), the bounds' warning ring less `inner_margin_m` (judged `bounds_look_s` ahead), a ceiling, an energy rule,
> and no aim more than `turn_max_deg` off its heading. A path angle is flown as the angle plus the flight model's
> alpha for it (`FlightModel.alpha_for_g`), not the measured alpha: that fed back into a loop. It goes home on fuel,
> airframe, ammunition or nothing left to do, presses the auto-land key once it is inside the auto-land's own cone
> (Easy, Assisted) or flies `JetAutoland.fly` itself (Direct), sends `{}` while the auto-land flies, and after the
> roll-out the flight ends and bot mode carries on on foot. Switched on in a landing's last seconds (low, gear down,
> near the field) it waits for the roll-out. Its aim lags 0.2 s and wanders 1 degree (between demon_probe's skilled
> and novice). Under a parachute it acts only if `"aim_override" in chute` (T-376). **The tank** (`TankBotDriver`,
> `gravelight/bots/tank_bot_driver.gd`) keeps the gunner's own rules for both guns (`ShermanRules.pick_shell` /
> `pick_mg` / `shell_allowed` on the target's burst and on the point the barrel's line meets now; the machine gun
> only with no friendly near its line to full range, positions brought up to date every tick), drives to the best
> grid point of the map's drive boxes `standoff_m` from the thickest pack that it can reach in a straight line (the
> hull's own `may_be_at`), never within `friend_clear_m` of a friendly, `revive_clear_m` of a downed one or
> `door_clear_m` of a door, stops for a friendly ahead, backs off and drops a point it is stuck on, and climbs out as
> a player would under `bail_hp_frac` with the dead on the hull. Kills count as the player's, as when the player
> fires (the tank's own `_driver_fire` / machine-gun path). **Boarding:** `board_tank` (default false; the console's
> `botmode board on|off` switches it for the session) lets bot mode on foot walk to a ready Sherman within
> `board_m` and climb in through the hull's Use (the seat check, `sherman_tank.gd` `can_use`, lets a bot-driven body
> in only then); `board_jet` is **not built** (`JetFlight.can_fly` refuses a bot-driven body and the jet's boarding
> runs through the hangar and the ground crew's turnaround: not cheap or safe enough for this run). Squad bots stay
> on foot. Every number is in `data/gravelight/vehicle_bots.json`.

## BEFORE (base d5d97d38, measured headless with `gravelight/tools_src/vehicle_bots_probe.tscn --before`)

| Where | What F6 did |
|---|---|
| Ho 229 on the strip (Assisted, 40 s) | Nothing flew: the override stayed null, the throttle at 0, the jet sat on the strip. The on-foot brain thought it was on foot (idle, then "fight" at 26 s) and turned the body's look; the jet's mouse-aim reads the body's look, so the aim swung 83..100 degrees (on the ground the aim steers the nosewheel). No weapon fired. |
| Ho 229 switched on in the air (300 m, 85 m/s) | The brain's look yanked the aim 40..173 degrees: up to 588 m and 51 m/s (near the stall), then a dive to 82 m AGL at 112 m/s; out to 1,078 m from the centre, past `turn_m`, where the bounds' auto-turn took it home. Never fired. |
| Sherman, round 30 assault (40 s) | The hull never moved (the input read is skipped for a `bot_driven` driver). The turret swung with the brain's look (it believed it was in "lead_train"). No shell, no machine gun; the gunner stood down because a driver was in. Wrecked at about 27 s. |
| Boarding | `can_use` refused any `bot_driven` body at the hull; the jet's `can_fly` refuses one too. |

## What was built

| Piece | Where |
|---|---|
| The jet pilot (state machine, safety rules, home and the auto-land, the parachute hook) | `gravelight/bots/jet_bot_pilot.gd` (`JetBotPilot`) |
| The tank driver (the picture, the fire rules, where to stand, steering, bail) | `gravelight/bots/tank_bot_driver.gd` (`TankBotDriver`) |
| Bot mode in the vehicles: the pilot ticked, the brain paused and woken, the vehicle keys and the wheel hand back, release on every switch-off, the HUD tag, `board_tank` walk, `botmode board on|off` | `gravelight/bots/player_bot.gd` |
| The seat check lets a bot-driven body in only with `board_tank` | `gravelight/world/sherman/sherman_tank.gd` `can_use` (one line) |
| Every number | `data/gravelight/vehicle_bots.json` (`_doc` on every block) |
| Measurement | `gravelight/tools_src/vehicle_bots_probe.tscn` (`--vehicle=jet|tank --seeds --secs --levels --scale --before --air --verbose`) |
| Tests | `gravelight/tests/unit/test_u27b_vehicle_bots.gd`, `smoke_botmode_jet`, `smoke_botmode_tank` |

Not touched: `jet_mods.gd`, `data.gd`, the jet's files (the four other workers'), `sherman_event.gd` (the gunner
already stands down for a driver; nothing to tell it).

## Numbers

Headless, `vehicle_bots_probe.tscn`, Map 0, god mode, no squad bots for the jet (one for the tank), every jet part
installed, the turnaround at 0, round 6, `Engine.time_scale` 4 for the jet and 2 for the tank. A run ends 6 s after
the flight is over (landed and out, or crashed) or at 240 s.

**Jet, Easy, 5 seeds x 240 s** (final code, commit 83a3cb3c):

| level | seed | took off | demons | hits / rounds | missiles | crashed | landed (why home) | airborne s | bombs (held, off line) | ring max m | climbed out, bot on | us/tick avg (max, ticks) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| easy | 1 | yes | 6 | 8 / 70 (11.4%) | 4 | no | yes (fuel) | 227 | 0 (0, 0) | 638 | yes, yes | 198 (8088, 14400) |
| easy | 2 | yes | 6 | 9 / 48 (18.8%) | 4 | no | no, on approach at 240 s (fuel) | 235 | 0 (0, 1) | 763 | no, yes | 213 (10482, 14400) |
| easy | 3 | yes | 9 | 12 / 52 (23.1%) | 4 | no | no, on approach at 240 s (fuel) | 235 | 0 (0, 1) | 638 | no, yes | 216 (11145, 14400) |
| easy | 4 | yes | 5 | 7 / 52 (13.5%) | 4 | no | no, on approach at 240 s (fuel) | 235 | 0 (0, 2) | 638 | no, yes | 220 (9182, 14400) |
| easy | 5 | yes | 5 | 6 / 55 (10.9%) | 4 | **yes**: on the landing, gear down, 40 m/s, sink 3.9 m/s, at (-693, 8, 62) (the far west end of the strip: an overrun off the field) | no (fuel) | 223 | 0 (0, 2) | 706 | no, yes | 191 (7643, 13723) |

Easy: 5/5 took off, 31 demons in 5 runs, 15.5 % of rounds hit, 1 crash (an overrun at the end of a landing), every
run inside the warning ring (max 763 of 800 m). Fuel sends it home at about 200 s, so most runs were still on the
approach at the 240 s cut-off; one landed and climbed out with bot mode carrying on on foot.

**Jet, Assisted and Direct, 5 seeds each: still running when this note was committed** (the matrix runs one
process at a time behind the Easy one; logs in the worker's scratchpad, `num_jet_assisted.log`,
`num_jet_direct.log`). Single Assisted runs during the tuning (seed 1, 240 s, earlier code of the same day):
took off, fought, went home on fuel, engaged the auto-land inside its cone, landed (123 s airborne), climbed out,
ring max 492 m, no crash. The lead can rerun the full table with
`godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/vehicle_bots_probe.tscn -- --vehicle=jet --seeds=5 --secs=240 --levels=assisted,direct`.

**Tank** (the round-30 assault, bot mode driving; the 5-seed table was queued behind the jet runs and is not in
this note). Single tuning runs on this branch: seed 1, 90 s at x2: 25 kills (75 mm 11, machine gun 9, tracks 5),
11 shells and 94 rounds, 0 shells near a friendly, **1 machine-gun round near the squad bot** (fixed after: the
line is now checked against where the friendlies stand that tick, lane +1 m), 0 ticks out of the zones; a rerun
after the fix: 5 kills, 0 near a friendly, 0 out of the zones, wrecked at 27 s (the round-30 assault wrecks a
parked Sherman at about the same time with nobody driving: the BEFORE). smoke_botmode_tank on the final code: 3
shells, 46 rounds, 6 kills, 0 near a friendly, 0 ticks out of the zones. "Stuck" in those early runs counted
pivots; the probe now counts only asked-to-move-and-neither-rolling-nor-pivoting.

**Takeover** (smoke_botmode_jet, smoke_botmode_tank: a real input event on a running map, delivered at once as a
key is at the frame's input flush, then physics frames counted): **1 frame** in the jet (the throttle-down key: bot
mode off and the override null on that frame, the human's key moved the lever 1.00 -> 0.75), **1 frame** for a
mouse-wheel notch in the jet, **1 frame** in the tank (a move key: every override cleared, the human's key drove the
hull 0.03 -> 0.24 m/s).

**Per-frame cost** (`PlayerBot.vehicle_us`, `Time.get_ticks_usec` round the pilot's tick, averaged over every tick
of the runs above, headless, on the owner's PC with four other workers running): jet **about 200 us a tick on average** (191..220 across the five Easy runs, 14,400 ticks each), with single spikes of 8..11 ms (the first tick builds the pilot and looks up T-374's class in the global class list once; the 4 Hz target look). The tank driver was not tallied separately (its per-tick work is the friendlies written in place and one line check; its picture and replan run at 3 Hz and 1 Hz). What it does per
frame: the jet pilot builds its override Dictionary (the door's own type: one small Dictionary a tick, as every test
pilot does), in a fight reads `JetGunnery.leads()`, and the ground floor reads `JetHub.terrain_height` (no ray) for
three points ahead; the target look (`JetTargets.all_with`) runs every `scan_s` (0.25 s) and the dead's look every
`pack_scan_s` (1 s). The tank driver writes the friendlies' positions in place each tick and checks the machine
gun's line against them; the picture of the dead (the gunner's rays) every `scan_s` (0.3 s); the replan (grid
scores, a sort, `may_be_at` shape queries along at most `line_tries` lines) every `replan_s` (1 s). Under a
parachute (`defend_chute`, only once T-376 merges) `JetTargets.all` runs every tick.

## Tests and smokes run (headless, on this branch)

| Run | Result |
|---|---|
| `test_u27b_vehicle_bots` (new: 14 tests: the table, the pack, the safety radii, the bounds' inner ring, the turn limit, the first states and WAIT, take-off + climb + bounds + no hang-up / no stall on a hand-stepped flight, a fight with the cannon, a bomb run held for a friendly 10 m from the pack, home on fuel, the tank's steering, where it may stand, the fire rules, the board flag) | 14/14, 223 asserts |
| `smoke_botmode_jet` (new) | PASS, 18 checks |
| `smoke_botmode_tank` (new) | PASS, 21 checks |
| `test_player_bot` | 21/21, 158 asserts |
| `test_sherman` | 17/17, 274 asserts |
| `test_tank_camera` | 6/6, 83 asserts |
| `test_u11_egg_guard` | 1/1, 278 asserts |
| `test_license_gate` | 4/4, 394 asserts |
| `smoke_botmode` | PASS |
| `smoke_sherman` | PASS, 87 checks |
| `smoke_jet_flight` | PASS |
| `smoke_autoland` | PASS |
| `check_scripts` | 1,279 scripts, 0 failed |

The full GUT suite and the other smokes were not run (the worker rules).

## Not done / not right yet

- **board_jet is not built** (see the DECISIONS paragraph): the key is read and ignored.
- **No bombs fell in the Easy runs.** The bomb runs reached the pack off its line (1..2 a run) and went round again
  until the fight or the fuel took over; the release rule (impact within 6 m of the line, 8 m short) passes on the
  flat test world, not yet on Map 0's packs. With squad bots the packs are mostly round the squad, where the safety
  radius would hold the bomb anyway.
- **Hit rate is modest** (11..23 % on Easy): a "decent, not an ace" pilot with 0.2 s lag and 1 degree of wander.
- **The landing:** it goes home at 32 % fuel, which is late for a long approach; one Easy run overran the far end of
  the strip on the landing. `jet.home_fuel` 40 would give more room (not changed: no time to measure it).
- **The tank has no path planner**: it drives only to points it can reach in a straight line (checked with the
  hull's own `may_be_at`), so in the tight yard it often holds and fights from where it is.
- **The tank's 5-seed table and the Assisted / Direct jet tables** were still running at hand-back (above).
- **T-374's `gcas_of` and T-376's `aim_override`** are not on this branch: both paths compile and are behind their
  checks, never run live.
- The jet pilot allocates its override Dictionary each tick (the door's own type) and reads `leads()` in a fight;
  `defend_chute` walks `JetTargets.all` every tick under a canopy.
- No WSL render was made (optional).

## What only the owner can do
- Watch it fly and drive (a rendered run): is the pilot believable, too good, too timid? The two numbers that set
  that are `jet.lag_s` and `jet.wander_deg`.
- Decide whether bot mode should climb into the Sherman by itself by default (`board_tank`, off).

## What the lead must wire or decide
- After T-374 merges: `JetBotPilot._safety` treats the object `JetControlsMod.gcas_of(flight)` returns as pulling up
  when any of its properties `active`, `engaged` or `pulling` is true (the brief did not name it). Check the name
  T-374 used and add it to that one list if it differs. The pilot only ever adds climb while it pulls.
- After T-376 merges: `defend_chute` runs only when `"aim_override" in chute`; it was compile-checked only (no
  parachute on this branch has the property). One look at T-376's smoke with bot mode on is enough.
- The bounds: the pilot reads `jet.json` `bounds` (`center`, `warn_m`) itself and stays `inner_margin_m` inside the
  warning ring; it never calls into T-375's edge code.
- Nothing in `jet_mods.gd` or `data.gd`; `vehicle_bots.json` `jet_mod` stays "".

## Wiki

**Bot mode in the vehicles.** Press F6 while you sit in the Ho 229 or the Sherman and the agent flies or drives for
you; the tag at the top says what it is doing ("flying the Ho 229: patrol", "driving the Sherman: holding"). Any
key, the mouse, the wheel or a button gives you the controls back at once. In the jet it takes off, keeps off the
ground and inside the edge, fights the demons and the airship, bombs or strafes the dead where nobody of yours
stands near, and goes home and lands when fuel, ammunition or the airframe run low; once down and out it carries on
on foot. Switched on in the last seconds of your own landing, it waits until you have rolled out. In the tank it
moves to where the dead are thickest, keeps clear of your people, doors and anyone being revived, and fires both
guns by the gunner's rules: never at, near or across a friend. With `botmode board on` in the dev console it also
climbs into a waiting Sherman by itself.

## Morning report lines
- Bot mode (F6) now flies the jet and drives the tank: take-off to landing in the jet, the guns and the hull in the
  tank; any key gives the controls back on the next frame.
- The jet bot took off in 5 of 5 Easy runs, shot down 5..9 demons each, stayed inside the edge, and crashed once (an overrun on landing).
- The tank bot fires both guns by the gunner's rules (0 shells near a friend) and never left the drive zones; it fights from where it can reach, it has no route planner.

Five settings to tweak first (all `data/gravelight/vehicle_bots.json`):
1. `jet.lag_s` / `jet.wander_deg`: how good a pilot it is (0.2 s / 1 degree; lower is sharper).
2. `jet.home_fuel`: when it turns for home (32 % fuel).
3. `jet.safety_m`: how far a bomb must burst from any friend (35 m).
4. `tank.standoff_m`: how far from the pack the tank stands (16 m).
5. `board_tank`: whether bot mode climbs into the Sherman by itself (false; `botmode board on` for a session).
