# T-351: the character controller and the dolphin dive (UPDATE 25 section 2)

Branch `u25-2-controller` (from `u25-lead` 8c1d2acd). Worker note for the lead; T-352 (camera) is in
`docs/u25/t352_camera.md`.

## DECISIONS paragraph (paste)

**T-351 (UPDATE 25 §2, the controller and the dolphin dive).** Classic stays the data files and plays exactly as
before (smoke_move_feel's numbers unchanged to the tick: 7 ticks to 95 %, walk stop 11 ticks / 0.35 m, sprint stop
15 / 0.70 m, apex 0.67 m); Heavy is `feel/move.json`: walk 4.8, sprint 7.0, crouch 3.0, prone 1.2 (ADS walk 0.6 x
walk = 2.88), `accel_time` 0.10 (48 m/s2 to walk, 70 to sprint: a time-based start, because a flat 50 m/s2 would
start a sprint SLOWER than Classic's 0.12 s, the opposite of "fast start"; no flat-accel key added), `decel_time`
0.125 ("friction 8" read as today's formula, the lead's call 3), jump buffer 0.10, stamina refill delay 1.0; jump
and air control stay (calls 2, 4). The movement code now moves the body along the 60 Hz tick's own trajectory at
any physics tick (a correction of `a (H - dt) / 2` on the move, the take-off tick's gravity-free sixtieth, the stop's
geometric decay as `stop_step`), zero at 60 Hz, so the controller measures the same at 30 / 60 / 144 Hz (2 s walk /
sprint within 0.1 %, stops within 1 cm, jump apex identical, flight times within one 30 Hz tick, the dive within 3 %
because a 1/30 s tick sees a landing up to 1/30 s late). **The dive**: sprint + the prone key (P, mouse back thumb)
dives at once; sprint + a crouch TAP still slides; a crouch still held `dive.pad_hold_s` 0.18 s into that slide turns
it into the dive at the run's speed (so a tap is the whole slide as before and a pad dives with sprint + hold B: the
slide starting on the press keeps the slide's response untouched; the 0.18 s of slide before the push-off reads as
"drop and launch"). A dive takes off at max(7.6, run) capped 9.5 m/s with 3.4 m/s up (0.52 s in the air, about
4.9 m take-off to stop on the flat), steers 0.3 rad/s, blocks aim, fire, reload, melee and grenades
(`set_action_block(&"dive")`), never starts without room (the flight's capsule swept to the arc's height and 1.6 m
ahead; no room = a slide), lands on the belly into prone keeping 55 % of its speed as a belly slide, then a 0.45 s
get-up with no fire (`set_fire_block(&"getup")`, buffered; x the perk stat `dive_getup_mult`); sprint held at its end
stands you up running, else you stay prone. Resets on carry, down, respawn, mantle, rocket jump and launch plates.
**Fall damage is new and dives only** (call 5): a dive landing more than `dive.fall_free_m` 3 m below its take-off
takes `fall_damage.curve` (4.5 m 20, 6 m 40, 9 m 75, 12 m 100), never lethal from full health under 12 m; Blastproof
Bock's `fall_damage_immune` removes it; `dive_shockwave_*` stats (T-356) fire the slide's shockwave path from a high
landing; `fall_damage.all_falls` (off) applies the curve to every fall, implemented and tested. Prone is on by
default; saved settings files are migrated once (`prone_rev`, the `bot_ee_help_rev` pattern); the row (Controls >
Movement) still turns it off, and then a dive's belly landing gets up by itself. Online: PF_CROUCH + PF_SPRINT (a pair
the movement code never sets) now means "lying", split by PF_FLOOR into prone and diving; no packet change, an older
peer draws a crouch; RemoteBody tips the body forward (no new animation). Bots: the nav guard
(`BotLocomotion.dive_land_ok` + `Player.dive_landing`: every floor probe along the dive within 0.5 m of the take-off
height, the end spot on the navmesh) and a fleeing-in-the-open use behind `dive.bots`, shipped OFF (bots' chase and
flee were tuned on the run, and a 0.45 s get-up on the floor in a crowd is a down; turn on after a soak). The pad's
stick curve, rate, ADS share, dead zones and the aim-assist slowdown moved to `gunfeel.json pad` at their old values
(the slowdown stays on, call 9); `pad.aim_assist_extra` (off) + `Player.aim_assist_extra_mult()` is the empty hook.

## What was built

| Item | Where | State |
|---|---|---|
| Heavy values, a slider row for every number | `data/gravelight/feel/move.json` (32 rows) | done |
| Movement literals to data at today's values | `movement.json controller` (forward stick, floor stick, stamina refill 1.5, crouch stride 0.8, capsule rate 12, slide camera rates, knockback, safe-landing gun dip, dip threshold) | done |
| 60 Hz-consistent move at any tick | `Player._tick_corr`, `stop_step`, take-off rule in `_update_movement` | done, 0 at 60 Hz |
| The dive (all seven bullets) | `player.gd` "the dolphin dive (T-351)" section: `try_dive`, `dive_room`, `dive_takeoff`, `dive_landing`, `_start_dive`, `_dive_land`, `_finish_getup`, `_cancel_dive`; `movement.json dive` | done |
| Contract fills | `diving`, `dive_k()` (0..1 over the flat-ground flight), `getup_k()` (1 -> 0), `wallrun_side()` (-1 wall left, +1 right) | done |
| Fall damage | `movement.json fall_damage`, `fall_damage_for`, `_take_fall_damage`, `curve_at`, `_fall_damage_landing` | done |
| Zombie knock | `dive_knock_hook()` declared empty in my region, called on every belly landing | done; **lead wires** `CloseQuarters.dive_knock(self)` |
| Prone by default + migration | `settings.gd` (`prone_enabled` true, new key `prone_rev` 1, migration in `load_settings`), menu row label + help | done (one new settings key: `prone_rev`) |
| Bots | `bot_locomotion.gd` `dive_safe`, `dive_land_ok`, use in `_fill_intent` behind `dive.bots` (off); `bot_brain.gd _pose` sets the lying code point (one line) | done |
| Online | `net_match.gd local_flags` + `flags_lying/prone/diving`; `player.gd _remote_tick` eye height; `remote_body.gd` `_lie_blend`, `_lie_pose` (+3 call lines in `update_pose`) | done |
| Pad | `gunfeel.json pad`, `Player.pad_curve`, `aim_assist_extra_mult()` | done |

Files outside the contract's list for me, touched minimally: `gravelight/bots/bot_brain.gd` (one line in `_pose` so a
bot's dive and belly landing replicate), `gravelight/autoload/settings.gd` (`prone_rev`, as the contract table says).

## Measured: Classic vs Heavy at 30 / 60 / 144 Hz physics ticks

From `test_u25_controller` (bot-mode body, flat floor, own physics world; the gun in hand is the M1911, move_mult 1).

| | Classic 30 | Classic 60 | Classic 144 | Heavy 30 | Heavy 60 | Heavy 144 |
|---|---|---|---|---|---|---|
| walk speed m/s | 4.50 | 4.50 | 4.50 | 4.80 | 4.80 | 4.80 |
| sprint speed m/s | 6.80 | 6.80 | 6.80 | 7.00 | 7.00 | 7.00 |
| to 95 % walk (s) | 0.133 | 0.117 | 0.118 | 0.100 | 0.100 | 0.097 |
| 2 s walking (m) | 8.763 | 8.767 | 8.767 | 9.400 | 9.400 | 9.400 |
| 2 s sprinting (m) | 13.241 | 13.247 | 13.248 | 13.708 | 13.708 | 13.708 |
| walk stop m / s | 0.346 / 0.20 | 0.346 / 0.18 | 0.345 / 0.17 | 0.264 / 0.13 | 0.261 / 0.13 | 0.260 / 0.13 |
| sprint stop m / s | 0.700 / 0.27 | 0.698 / 0.25 | 0.697 / 0.24 | 0.501 / 0.20 | 0.498 / 0.18 | 0.498 / 0.17 |
| jump apex m | 0.666 | 0.666 | 0.666 | 0.666 | 0.666 | 0.666 |
| jump air s | 0.600 | 0.617 | 0.611 | 0.600 | 0.617 | 0.611 |
| dive flight s | 0.533 | 0.517 | 0.507 | 0.533 | 0.517 | 0.507 |
| dive take-off to stop m | 4.99 | 4.86 | 4.79 | 4.99 | 4.86 | 4.79 |

(Times are counted in whole ticks, so they step by 1/30 s at 30 Hz. Before this change a 30 Hz tick jumped 0.736 m
and a 144 Hz tick 0.625 m; the dive went 5.24 / 4.86 / 4.63 m.)

smoke_move_feel at 60 Hz, Classic (unchanged from BEFORE, `.smoke_logs/t351_before/move_feel.log`): 7 ticks to 95 %,
walk stop 11 / 0.35 m, sprint stop 15 / 0.70 m, reversal 12 ticks, apex 0.67 m / 38 ticks, sprint jump 4.42 m,
coyote 5, buffer 6, kerbs and stairs identical. Heavy: 6 ticks, walk stop 8 / 0.26 m, sprint stop 11 / 0.50 m,
reversal 10 ticks, apex 0.67 / 38, sprint jump 4.55 m; the dive 31 ticks in the air, 4.98 m to the stop, hold-crouch
dive on the 12th tick (0.18 s + the input frame).

## Decisions and reasons (beyond the paragraph)

- **The integration change is 60 Hz-neutral.** At `delta == 1/60` the correction is exactly zero and the stop uses
  the old line, so Classic and every older test are bit-for-bit the old controller in play (the game's physics tick
  is fixed at 60). The 30 / 144 Hz paths exist for the tests and `move_rates.sh`.
- **The dive needs no Prone setting.** With Prone off the dive still works and the get-up stands you up by itself
  (the same rule bots use). Reason: the setting's job is "never stay prone"; taking the dive away with it would hide
  a feature behind an unrelated switch.
- **A sprint press gets you up off your belly** (new; head room checked). Toggle-sprint players otherwise had to
  press crouch then sprint after every dive.
- **No room = a slide**, not nothing: a sprinting player pressing a movement key gets a movement.
- **Fall damage comes through `take_hit(dmg, self)`** (the source is the player): perks' `filter_hit` applies, god
  mode skips it, the owner's machine applies it online. **T-355: the body shield's interceptor must not absorb a hit
  whose source is the player itself.**
- **Skyhook Sekt's `safe_landing` does not make dives free** (only `fall_damage_immune` does; the order names
  Blastproof Bock only and "don't change any existing perk effect"). It still skips the camera dip as before.
- **The dive's thud is a placeholder** (`_footstep(-3)` on take-off, the prone footstep on landing): the real thud
  and grunt are T-354's (`gunfeel.json move_sound`).
- **The yaw half of hand-compensated recoil** (T-352 note) also changes Classic slightly: a turn against the
  pool's sideways drift now pays it back, as pulling down always paid the vertical part.

## Tests and smokes

- `test_u25_controller` 5/5, `test_u25_dive` 12/12, `test_u25_camera` 9/9 (T-352), `test_u25_contract` 13/13,
  `test_move_feel` 14/14, `test_movement_perf` 17/17 (run before the full suite).
- `smoke_move_feel` PASS (Classic then Heavy, plus the dive), `smoke_dive` PASS (flat dive with fire held: no shot;
  6 m ledge 40 damage, 2 m free, walk-off free; the knock hook ran; the pad's own joypad bindings: sprint, hold B ->
  dive on the 12th tick, tap B -> slide; the prone toggle).
- Full GUT suite (before the u25-lead merge): **3199 / 3199 passing, 0 failing, 0 risky** (928 s).
- After merging u25-lead (dc43766b): all `test_u25_*` 84/84 (incl. `test_u25_no_magic_numbers` with my files in
  its scope), `test_move_feel` 14, `test_movement_perf` 17, `test_parkour` 12, `test_feel_u02` 10; check_scripts
  1172 / 0 failed.
- Smokes (`tools/run_smokes.sh`): feel, move_feel, dive, bots, bots_shop, bots_u10, ee_bots, coop, coop_perks, map00,
  map00_alive, map00_cellar_bay, map00_loop PASS; **bots_shop_m0 FAIL "no squad bot did 'bench'"** (a bots' shopping
  decision on Map 0; no bot dives or goes prone, the diag shows them following / escorting with bench stands
  reachable): **rerun after the merge PASS** (395 s): a flake of the bots' shopping decision.

## After the u25-lead merge (the lead's message)

- `gravelight/tests/unit/data/u25_magic_scope.json`: entries for `player.gd` (every function I wrote or changed),
  `remote_body.gd`, `bot_locomotion.gd`, `net_match.gd`; stragglers moved to data (`controller.air_stride_keep`,
  `dive.takeoff_db`, `dive.takeoff_shake`; `decay60` uses `TickSpring.H`) or tagged `# literal-ok` with the reason
  (epsilons, perk-stat defaults, sound levels, the dev noclip, collision bits).
- `Player.mouse_look(rel)`: the mouse path in one public method; `_unhandled_input` and `clip_feel._mouse_rel` both
  call it.
- The dive filmed on the gym (`shots_dive --gym`): off the ledge into the 7 m pit, 7.0 m drop, 52 fall damage
  (god mode in the capture), first person and from the side, at 30 / 60 / 144 fps. Sheets sample game time.
- `.gd.uid` committed for every new script.

## Captures

`morning/screenshots/u25/after/controller/` (worktree and main checkout): `classic_60/` (the dive, the dip, a burst,
the viewmodel at FOV 65 / 80 / 110), `heavy_30/`, `heavy_60/`, `heavy_144/` (the dive first and third person, the
landing dip, a Thompson burst returning), `gym_heavy_30/`, `gym_heavy_60/`, `gym_heavy_144/` (the gym pit dive);
`sheet_*.png` are the contact sheets. Tool: `gravelight/tools_src/shots_dive.tscn` (usage in its header).

## Not done / for others

- **Lead**: wire `CloseQuarters.dive_knock(self)` into `Player.dive_knock_hook()` at merge. Settings key `prone_rev`
  was added (the contract asked me to say so).
- **T-353**: the gun has no dive or get-up pose yet (it holds the hip pose in the flight and prone, see the
  captures); read `dive_k()`, `getup_k()`, `diving`, `prone`, `wallrun_side()`.
- **T-354**: the dive thud and grunt (call it from `_start_dive` / `_dive_land`).
- **T-356**: `dive_getup_mult`, `dive_shockwave_damage / _radius / _min_fall_m` are read with defaults that change
  nothing.
- **T-357**: every new number has a slider row (`feel/move.json`, `feel/camera.json`).
- Bots diving on their own: shipped off (`dive.bots`); turn on only after a soak.
