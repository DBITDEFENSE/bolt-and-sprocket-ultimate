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
> and novice). Under T-376's canopy (`Parachute.fall` is a `FallDemons`) `JetBotPilot.Chute` defends the fall by
> T-376's own fair rules (the scripted `FallDefender` is in `tools_src`, not shipped, so it is ported, not reused): it
> reacts 0.35 s after a demon's tell or dive began, looks at the nearest such demon with 2 degrees of wander, fires
> within 3 degrees, and with one latched on hammers the melee key 5 times a second (`melee_override`); without a
> fall director it falls back to `defend_chute` (the nearest hostile). Landing: when its own check (the sink kept to
> the ground) puts the touchdown past the last third of the strip, inside 250 m of the threshold and under 90 m, it
> can press the auto-land key again (which hands the jet back), turn for the other end and not press for 20 s; once
> a flight, not under 20 % fuel; **off** (`go_round_max` 0: measured worse, see Numbers). Going home the bounds hold
> it 40 m inside the warning ring. **The tank** (`TankBotDriver`,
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
| Measurement | `gravelight/tools_src/vehicle_bots_probe.tscn` (`--vehicle=jet|tank|fall --seeds --first --secs --levels --scale --before --air --verbose`) |
| Tests | `gravelight/tests/unit/test_u27b_vehicle_bots.gd`, `smoke_botmode_jet`, `smoke_botmode_tank` |

Not touched: `jet_mods.gd`, `data.gd`, the jet's files (the four other workers'), `sherman_event.gd` (the gunner
already stands down for a driver; nothing to tell it).

## Numbers

Headless, `vehicle_bots_probe.tscn`, Map 0, god mode, no squad bots for the jet (one for the tank), every jet part
installed, the turnaround at 0, round 6, `Engine.time_scale` 4 for the jet and 2 for the tank. A run ends 6 s after
the flight is over (landed and out, or crashed) or at 240 s.

**Jet, Easy, 5 seeds x 300 s, final settings (home at 40 % fuel, the go-round off):**

| level | seed | took off | demons | hits / rounds | missiles | crashed | landed (why home) | airborne s | bombs (held, off line) | ring max m | climbed out, bot on | us/tick avg (max, ticks) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| easy | 1 | yes | 3 | 3 / 20 (15.0%) | 4 | **yes**: on the auto-land's approach, gear down, 46 m/s, sink 8.9, at (-306, 57, 130): 64 m north of the strip's centre line, on the high ground beside it | no (fuel) | 215 | 0 (0, 1) | 892 | no, yes | 208 (6651, 13211) |
| easy | 2 | yes | 6 | 4 / 31 (12.9%) | 4 | **yes**: the same, 42 m/s, sink 6.3, at (-148, 11, 108): 42 m north of the centre line, beside the strip | no (fuel) | 216 | 0 (0, 1) | 638 | no, yes | 192 (1777, 13312) |
| easy | 3 | yes | 6 | 8 / 57 (14.0%) | 4 | no | **yes** (fuel) | 204 | 0 (0, 0) | 638 | yes, yes | 181 (602, 13099) |
| easy | 4 | yes | 6 | 11 / 52 (21.2%) | 4 | no | **yes** (fuel) | 207 | 0 (0, 1) | 638 | yes, yes | 175 (527, 13283) |
| easy | 5 | yes | 5 | 6 / 45 (13.3%) | 4 | no | **yes** (fuel) | 205 | 0 (0, 1) | 638 | yes, yes | 173 (541, 13223) |

**Home at 32 % against 40 % (the lead's item 4; same code, Easy, seeds 1..5, 300 s):**

| home_fuel | landed | crashed on the landing | still flying at 300 s |
|---|---|---|---|
| 32 % | 1 (seed 1) | 3: seed 2 short of the east end (317, 13, 67), 30 m/s; seed 3 short of it (143, 0, 62), 39 m/s; seed 5 beside the strip (-118, 5, 11), 55 m south of the line, 42 m/s | 1 (seed 4) |
| **40 %** | **3** (seeds 3, 4, 5) | 2: seeds 1 and 2, beside the strip on its north side (above) | 0 |

40 % lands more often: **`jet.home_fuel` is now 40.** Every crash in both sets was on a landing (gear down, 30..46 m/s, at or near the field): short of the east end, beside the
strip, or (seed 5 of the first table) past the west end. Only seed 5 was traced second by second (the auto-land
flew it, below); the others were not. Ring max: 638 m in 7 of 10 runs, 765..966 m in
three (on the long way round to the approach; the warning ring is 800 m, T-375's edge took over there).

The first Easy table (5 x 240 s, commit 83a3cb3c, home at 32 %): demons 6, 6, 9, 5, 5; hits 8/70, 9/48, 12/52,
7/52, 6/55; seed 1 landed, seeds 2..4 still on the approach at 240 s, seed 5 crashed past the west end (below).

**Jet, Assisted, 5 seeds x 300 s, final settings** (the per-run lines; this process was stopped during its Direct
half, so the cost columns were not printed):

| level | seed | took off | demons | hits / rounds | crashed | landed | airborne s | ring max m |
|---|---|---|---|---|---|---|---|---|
| assisted | 1 | yes | 3 | 0 / 15 | no | **yes** | 111 | 492 |
| assisted | 2 | yes | 1 | 0 / 10 | **yes**: gear down, 42 m/s, sink 6.2, at (-146, 8, 93): 27 m north of the centre line, beside the strip | no | 117 | 492 |
| assisted | 3 | yes | 1 | 3 / 11 | **yes**: gear down, 32 m/s, sink 3.3, at (173, 3, 66): on the centre line 233 m short of the east end | no | 123 | 713 |
| assisted | 4 | yes | 1 | 2 / 10 | **yes**: gear down, 41 m/s, sink 6.5, at (-145, 9, 102): 36 m north of the centre line, beside the strip | no | 130 | 495 |
| assisted | 5 | yes | 1 | 3 / 3 | **yes**: gear up, 45 m/s, sink 5.6, at (-710, 8, 67): on the centre line 310 m past the west end, health 68 | no | 108 | 723 |

Assisted lands 1 in 5 here (earlier same-day runs at 32 % fuel: seed 1 landed twice, seed 2 crashed past the west
end at (-764, 10, 66)). Assisted burns its fuel faster and the bot fights less (1..3 demons) before it turns home
at 40 %. The crashes are the same family as Easy's: beside the strip on its north side, short of the east end,
past the west end. **One fix was tried and dropped:** pressing the key only within 30 m of the centre line
(`press_lat_m`). Of the first two Assisted seeds, one then landed short on the line (77 m before the east end), the
other never got lined up and ran out of fuel. It was taken back out.

**Jet, Direct, 5 seeds x 300 s, final settings** (Direct has no auto-land key: the bot flies `JetAutoland.fly`
itself, the same approach; Direct's touchdown limits are `jet.json` `landing`: sink at most 5 m/s, no bounce):

| level | seed | took off | demons | hits / rounds | missiles | crashed | landed | airborne s | ring max m | us/tick avg (max, ticks) |
|---|---|---|---|---|---|---|---|---|---|---|
| direct | 1 | yes | 1 | 4 / 16 (25.0%) | 0 | **yes**: gear down, 41 m/s, sink 6.9, at (-118, 3, 11): 55 m south of the centre line, beside the strip | no | 106 | 492 | 179 (722, 7124) |
| direct | 2 | yes | 0 | 3 / 10 (30.0%) | 0 | **yes**: gear down, 40 m/s, sink 6.5, at (-400, 0, 69): at the west end, on the line, sinking past Direct's 5 m/s | no | 123 | 492 | 181 (620, 8137) |
| direct | 3 | yes | 1 | 4 / 31 (12.9%) | 1 | **yes**: gear down, 34 m/s, sink 2.0, at (128, 3, 136): 70 m north of the line, 188 m short of the east end | no | 120 | 728 | 159 (581, 7923) |
| direct | 4 | yes | 1 | 2 / 24 (8.3%) | 1 | **yes**: gear down, 40 m/s, sink 4.1, at (-189, 13, 128): 62 m north of the line, beside the strip | no | 104 | 492 | 187 (611, 6971) |
| direct | 5 | yes | 1 | 5 / 22 (22.7%) | 1 | no | **yes**, climbed out, bot mode on foot | 115 | 651 | 167 (569, 8192) |

Direct lands 1 in 5, with the same three kinds of crash as the auto-land on Easy and Assisted, which says the
approach geometry (`JetAutoland.fly`, flown by the auto-land and by the bot alike, from where the bot hands over)
is the weak point rather than the key: the bot hands over inside the auto-land's cone but up to 90 m off the line
and 40..110 m above the path (two traces), and the approach does not get it across and down in the room left. Shared with the
lead: the approach code is T-364's (frozen), so the bot's side of it, where and how it hands over, is what is
left to tune here (`entry_back_m`, `entry_agl_m`, `path_high_m`), and two tries this round did not improve it.

**Under the canopy, live** (T-376 merged in; `vehicle_bots_probe.tscn --vehicle=fall`: Map 0, the jet at 400 m
level with a wave of Nachtmahre round it, bot mode switched on in the cockpit, then the bail (`JetFlight.bail`, as
the held key); the fall runs live at x2 and bot mode defends it through the canopy's doors only):

| level | seed | status tag | dives | beaten off | claws | tears | latches | health at landing | downed | s |
|---|---|---|---|---|---|---|---|---|---|---|
| easy | 1 | "defending the fall" | 6 | 5 | 1 | 0 | 0 | 100 % | no | 53 |
| assisted | 1 | "defending the fall" | 8 | 7 | 1 | 0 | 0 | 100 % | no | 53 |

No demon latched on in either live fall (the gun beat the dives off first), so the knife was proven in the unit
test instead: `test_the_chute_defender_knifes_a_latch_off` forces a latch on Direct (8 presses needed) with the gun
held and the defender hammered it off before the bite (knifed 1, bites 0, the doors handed back after). On the way
it found that a shot into a latched demon's face breaks the latch as well (T-376's rule), so with the gun free
the defender usually never needs the knife. (`defend_chute`, the hook written before T-376 merged, never pressed melee
and did not know the tell; it stays only as the fallback for a canopy with no fall director, and was not run live.)

**The Easy crash on seed 5, found:** the bot pressed the auto-land **inside** its cone (one press, tries 1, 440 m
out at 145 m over the ground and 80 m/s, inside the 1,500 m / 35 degree cone and under `path_high_m`), and the
auto-land flew the rest. It crossed the threshold about 80 m high and was still 15 m up 20 m before the far (west)
end, then touched down past it into the overrun: the **known long landing** (the auto-land flying, T-364's code,
frozen; not touched). The approach from the east crosses ground about 20 m higher than the strip. The go-round was
built as asked (its own check, the sink kept to the ground, puts the touchdown past the last third of the strip:
the key again, which hands the jet back, and round to the other end) and measured on Easy, 300 s runs:

| version | runs | what happened |
|---|---|---|
| no limits | seed 5 | 3 go-rounds (touchdown predicted 228, 598, 238 m down the 340 m strip); every auto-land approach after it was long again, from either end; out of fuel, crashed (gear up, 0 fuel) |
| fuel floor 12 % | seed 5 | 1 go-round; the flight home after it strayed to 1,048 m from the centre (the bounds were off going home), out of fuel, crashed |
| once a flight, above 20 % fuel, bounds 40 m inside the warning ring going home | seeds 1, 2 | 1 go-round each; both crashed on the second approach, off the field (gear down, 40..44 m/s, 8..10 % fuel, at (-299, 28, -123) and (-317, 36, -67): beside the strip, on the higher ground north of it), 843..862 m out at the widest |

So the go-round only trades a long landing for a second long or worse one: the auto-land's approach is the cause
and it is frozen. **It ships off** (`jet.go_round_max` 0; the check, the limits and the numbers stay in
`vehicle_bots.json`, one number to switch it on once the auto-land lands short). The go-round runs:
`r4_goround_on_fuel32.log` and the seed-5 traces in the worker's scratchpad.

**Tank, 5 seeds x 150 s** (the round-30 assault, one squad bot, bot mode driving; final code):

| seed | kills (75 mm / mg / tracks) | shells / mg rounds | near a friend | stuck s | out of zones | driven m | in the seat s | wreck | us/tick avg (max, ticks) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 3 (1 / 2 / 0) | 4 / 42 | 0 | 25.8 | 0 | 0 | 28 | yes | 66 (3591, 1687) |
| 2 | 7 (4 / 3 / 0) | 5 / 45 | 0 | 27.2 | 0 | 0 | 33 | yes | 58 (4005, 2008) |
| 3 | 4 (2 / 2 / 0) | 4 / 41 | 0 | 17.0 | 0 | 0 | 29 | yes | 76 (5231, 1733) |
| 4 | 10 (7 / 3 / 0) | 4 / 68 | 0 | 22.2 | 0 | 0 | 25 | yes | 70 (5228, 1520) |
| 5 | 75 (34 / 19 / 22) | 22 / 279 | **1 machine-gun round** | 3.2 | 0 | 63 | 83 (climbed out, no wreck) | no | 51 (3229, 4979) |

Plainly: **in 4 of 5 runs the hull never moved.** The driver asked to move for 17..27 s ("stuck": asked, neither
rolling nor pivoting), the assault closed round the hull, and it was wrecked at 25..33 s, about when the BEFORE's
parked, undriven Sherman was. The guns worked in all five (0 shells near a friend). In seed 5 it drove 63 m,
crushed 22, killed 75 and climbed out under `bail_hp_frac`; **one machine-gun round in that run passed within the
lane of a friendly** (the squad bot; the rule checks the line against where the friendlies stand that tick, and one
got through). The tuning runs before the hand-over did move (5 kills by the tracks in one); why the hull now
refuses to move in most runs (the dead pressing on it, so the hull's own `may_be_at` says no, is the likely
reason) was not run down. `smoke_botmode_tank` on the final head: failed once (the bot climbed out early, so the
later checks failed with it; "0.0 m driven" in the fight), passed on the rerun alone (21 checks, again 0.0 m driven
in the fight; the human's key moved the hull).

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
parachute `JetBotPilot.Chute` walks the fall's own demon list (2..4 entries) every tick, no allocation (its
`_seen` dictionary gains one key per demon that dives); `defend_chute` (no fall director) walks `JetTargets.all`.

## Round 3 (the lead's last round: the landing setup and the tank's hull)

### B. The tank's hull: the cause, instrumented

Seed 1, traced every half second (`vehicle_bots_probe.tscn -- --vehicle=tank --seeds=1 --first=1 --secs=40
--verbose`; the trace prints the driver's `input_override`, `ShermanTank.speed`, the mode, the seat, and for a step
straight on and a pivot in place each of `may_be_at`'s three parts, `_may_stand`, `_hull_free` and `_ground_ok`, plus
what the hull query meets):

- The tank was `PARKED` with the seat `SEATED` the whole time: `_driver_step` and `_drive_local` ran, nothing in
  `sherman_tank.gd` or `sherman_event.gd` ignored the driver (no event driving, no assault state in the way).
- From 3 s on the driver asked `input_override (1, 0, 0)`: a pivot in place (the point lay behind the hull, outside
  `drive_cone_deg`, so the throttle was 0). The pivot's `_hull_free` said no for 25 s: the hull's box met a
  `StaticBody3D` of the map's `Geometry` at (22, 0, 49), a wall beside the tank. Not the dead: zombies are not in
  `MASK_HULL`. A step straight on was refused by `_may_stand` (the drive zone ends ahead of the bow).
- A player's tank does the same against that wall: `_step_drive` refuses the pivot and `refusals` counts, which is
  correct. The bug was the bot's: its stuck rule only counted a refused *roll* (`throttle > 0.01 and speed < 0.15`),
  so a refused pivot never counted as stuck. It never backed off, never dropped the point, and pivoted into the wall
  until the hull was wrecked. In `smoke_sherman` the `input_override` drives with throttle, which is why the smoke
  passed.

The fix (all in `gravelight/bots/tank_bot_driver.gd`, no line of the Sherman's own files changed):
`TankBotDriver.still_tick` counts asking to move (a roll **or** a pivot) with the hull neither rolling (0.15 m/s) nor
turning (`still_turn_rad` a tick) as stuck; after `stuck_s` (now 1.0 s) the point is dropped for `blacklist_s`, and
`back_dir` backs it off astern if the hull may be `back_probe_m` behind, else ahead, as a player would. The probe
also counted a friendly near the machine gun's line after the bot had climbed out (the tank's own gunner, T-261,
fires then) and counted spectators (no body on the field) as friendlies; it now counts only the bot's own rounds,
the gunner's apart.

**Tank, 5 seeds x 150 s, final code** (round 30 assault, one squad bot):

| seed | kills (75 mm / mg / tracks) | bot's mg rounds near a friend | stuck s (share of the seat time) | driven m | first ask -> first move | in the seat s | wrecked at |
|---|---|---|---|---|---|---|---|
| 1 | 38 (6 / 4 / 28) | 0 | 3.9 (10 %) | 40 | 11 s -> 11 s | 39 | 40 s |
| 2 | 27 (5 / 4 / 18) | 0 | 1.1 (3 %) | 23 | 13 s -> 13 s | 36 | 39 s |
| 3 | 17 (2 / 1 / 14) | 0 | 4.4 (16 %) | 8 | 7 s -> 7 s | 28 | 31 s |
| 4 | 32 (8 / 4 / 20) | 0 | 2.2 (6 %) | 28 | 13 s -> 13 s | 39 | 42 s |
| 5 | 33 (9 / 4 / 20) | 0 | 1.1 (3 %) | 32 | 12 s -> 12 s | 37 | 39 s |

The hull moves in 5 of 5 within a second of the first ask (the probe samples once a second), stuck under 20 % in all
five, 0 bot machine-gun rounds through a friendly's lane in all five, and every tank lasts 31..42 s against the
undriven one's ~27 s. It still is wrecked in all five (round 30 is the assault; the bot climbs out under
`bail_hp_frac`). Per tick 56..71 us on average (max 5.6 ms on a replan tick); nothing new allocates per tick (the
trace is the probe's, behind `--verbose`). Runs are not repeatable seed for seed (the earlier run of the same code
with `stuck_s` 2.0 drove 6..51 m, stuck 2..11.5 s).

### A. The landing pattern

What was built (`JetBotPilot._home`, `gate_code`, `ip_back_for`, `_pattern_setup`; every number in
`vehicle_bots.json` `jet`):

- The initial point (IP) on the chosen end's extended centre line, as far out as `ip_back_m` allows with the IP,
  the downwind and the turn's bulge inside `turn_m - home_margin_m`. On Map 0 that is end 0 (landing west), the IP
  425 m out at the glide path's 33 m, the downwind on the south side (toward the bounds' centre, away from the high
  ground north).
- Downwind at `pattern_off_m` 700 m (twice the turn radius measured on Assisted, about 350 m at 35..55 m/s), a
  180-degree turn at its end, then a carrot `carrot_m` ahead on the line. The approach speed with gear and landing
  flap only once lined up (`final_slow_lat_m`, `final_slow_deg`); Easy's assist sets its own.
- The key (Easy, Assisted), or `JetAutoland.fly` flown by the pilot (Direct), only when `gate_code` is 0: within 15 m
  of the line, 5 degrees of the runway heading, 15 m of the glide path's height, 8 m/s of the approach speed, from
  the IP to `gate_min_back_m` 250 m out. A miss prints the reason and flies the pattern again from the downwind; after
  `pattern_max` (4) misses it flies `JetAutoland.fly` itself.
- `home_fuel` 65: the pattern burned about 0.75..0.9 % of the fuel a second, so one pattern costs about 50 %.

**Why the targets were not met (what the traces show).** The bounds and the jet's turn decide it. The IP the lead
asked for (the auto-land's approach starts its gear at 900 m and flaps at 700 m) does not fit: the east edge of
`turn_m` is about 930 m out on the centre line, and the jet turns at about 350 m radius, so the turn onto the line
ends no further out than about 450 m (the first cut, the IP 675 m out, turned 400 m past `turn_m` and fell into the
rising ground east). From 450 m the line, the heading and the height do not settle before 250 m: the Easy gate
misses were 19..32 m off the line, 9..16 degrees off the heading, 36..51 m over the path (Easy's own 40 m floor) and
67..76 m/s (Easy's speed band; its assist does not slow until its own approach mode). No gate passed in any run.

| Level | Landed | Touchdown (x, y, z; the strip runs x -60 to -400) | Crashes | Gate passes / patterns missed |
|---|---|---|---|---|
| Easy (5 seeds, 300 s) | **5 of 5** | (-344, 0, 67), (-340, 0, 67), (-323, 0, 68), (-340, 0, 66), (-367, 0, 67); 38..41 m/s, no sink | 0 | 0 / 4 each: every landing is `JetAutoland.fly` flown by the pilot after the fourth miss, long (263..307 m past the threshold, inside the strip) |
| Assisted (5 seeds, 300 s) | **0 of 5** | - | 4: (-118, 7, 13) beside the strip south of the threshold, out of fuel after 2 missed patterns; (621, 11, -224) in the pattern's turn; (340, 26, 92) and (316, 13, 76) short of the threshold on the final, slow (34..42 m/s) and sinking into the rising ground; seed 5 ended under the canopy (the pilot bailed, 851 m out) | 0 / 0..2 |
| Direct (5 seeds, 300 s) | **0 of 5** | - | 2: (-609, 47, -565) and (587, 22, -627), gear up, out in the pattern's turn near `turn_m`; seeds 1, 3, 4 ended under the canopy after 81..84 s airborne, 1,085..1,165 m out (past `turn_m`; why the pilot bailed was not traced) | 0 / 0..1 |

These three rows are the final settings (`r3 j3.log`). A later try with the gear and flap up and 60 m/s for the pattern
on Assisted and Direct crashed both Assisted seeds it finished ((-60, 2, 27) and (-401, 17, -42)) and was dropped, not
shipped. The second cut (IP 675 m, downwind 450 m out) is only one traced Assisted seed: it turned 400 m past
`turn_m` and crashed out of fuel at (691, 13, 252).

Against round 2 (Easy 3 of 5, Assisted 1 of 5, Direct 1 of 5): Easy is better (5 of 5, no crash beside the strip),
but not by the gate the lead asked for; Assisted and Direct are worse (0 of 5 each). The pattern does not fit Map 0's
bounds at the turn this pilot flies: either the bounds grow east (`turn_m`, not mine), the pilot learns a tighter turn
(the bank the Assisted instructor gives at 35..55 m/s, about 25..35 degrees, is the limit), or the round-2 press
logic comes back for Assisted and Direct (one revert of `_home`; the round-2 table is above).

## Tests and smokes run (headless, on this branch)

| Run | Result |
|---|---|
| `test_u27b_vehicle_bots` (new: 14 tests: the table, the pack, the safety radii, the bounds' inner ring, the turn limit, the first states and WAIT, take-off + climb + bounds + no hang-up / no stall on a hand-stepped flight, a fight with the cannon, a bomb run held for a friendly 10 m from the pack, home on fuel, the tank's steering, where it may stand, the fire rules, the board flag; this round: the canopy defender knifes a latch off on Direct, the touchdown check) | 16/16, 234 asserts (final head) |
| `test_u27b_vehicle_bots` round 3 | 18/18, 249 asserts (final head; new: `test_tank_refused_pivot_is_stuck`, `test_landing_gate_and_initial_point`) |
| `smoke_botmode_jet` (new) | PASS, 18 checks (final head, round 3) |
| `smoke_botmode_tank` (new) | PASS, 21 checks (final head, round 3, first run) |
| `test_player_bot` | 21/21, 158 asserts (final head, round 3) |
| `test_sherman` | 17/17, 274 asserts |
| `test_tank_camera` | 6/6, 83 asserts |
| `test_u11_egg_guard` | 1/1, 278 asserts |
| `test_license_gate` | 4/4, 394 asserts |
| `smoke_botmode` | PASS |
| `smoke_sherman` | PASS, 87 checks |
| `smoke_jet_flight` | PASS |
| `smoke_autoland` | PASS |
| `check_scripts` | 1,304 scripts, 0 failed (final head, round 3) |

The full GUT suite and the other smokes were not run (the worker rules).

## Not done / not right yet

- **board_jet is not built** (see the DECISIONS paragraph): the key is read and ignored.
- **No bombs fell in the Easy runs.** The bomb runs reached the pack off its line (1..2 a run) and went round again
  until the fight or the fuel took over; the release rule (impact within 6 m of the line, 8 m short) passes on the
  flat test world, not yet on Map 0's packs. With squad bots the packs are mostly round the squad, where the safety
  radius would hold the bomb anyway.
- **Hit rate is modest** (11..23 % on Easy): a "decent, not an ace" pilot with 0.2 s lag and 1 degree of wander.
- **The landing is the weak part.** On Easy it lands 3 times in 5 (home at 40 %); the other approaches end short of
  the strip, beside it or past it, most likely the auto-land's approach (T-364's, frozen), traced for one of them. The go-round the lead
  asked for is built and measured worse (it only buys a second bad approach): off by default (`go_round_max` 0).
- **The tank has no path planner**: it drives only to points it can reach in a straight line (checked with the
  hull's own `may_be_at`), so in the tight yard it often holds and fights from where it is.
- **The tank hull did not move in 4 of 5 runs** (above), and one machine-gun round passed a friendly's lane in the
  fifth. Not run down.
- **Landings: Easy 3 of 5, Assisted 1 of 5, Direct 1 of 5** (above). Every crash is on the approach the auto-land
  flies or the bot flies with the same code, from where the bot hands over.
- **T-374's `gcas_of`** is not on this branch: that path compiles and is behind its check, never run live. (T-376
  is merged in and run live, above.)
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
- Bot mode (F6) flies the jet and drives the tank; any key gives the controls back on the next frame.
- Tank: the hull now moves in 5 of 5 round-30 runs (it used to pivot into a wall for the whole fight: a refused
  turn was not counted as stuck), stuck 3..16 % of the time, lasts 31..42 s against ~27 s undriven, 0 machine-gun
  rounds near a friend.
- Jet landings with the new pattern: Easy 5 of 5 (long, all on the strip), Assisted 0 of 5, Direct 0 of 5. The
  pattern does not fit Map 0's bounds at the turn the bot flies; Assisted and Direct were better before (1 of 5).
- Under the parachute it beats off most dives (5 of 6 Easy, 7 of 8 Assisted, unhurt).

Five settings to tweak first (all `data/gravelight/vehicle_bots.json`):
1. `jet.lag_s` / `jet.wander_deg`: how good a pilot it is (0.2 s / 1 degree; lower is sharper).
2. `jet.home_fuel`: when it turns for home (65 % fuel with the pattern: one pattern costs about 50 %).
3. `jet.safety_m`: how far a bomb must burst from any friend (35 m).
4. `tank.standoff_m`: how far from the pack the tank stands (16 m).
5. `board_tank`: whether bot mode climbs into the Sherman by itself (false; `botmode board on` for a session).
