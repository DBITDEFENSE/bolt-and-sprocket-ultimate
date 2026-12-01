# Movement, BEFORE (T-350): the "Today" column of the UPDATE 25 audit

Measured by `gravelight/tools_src/move_probe.gd`: the real local Player on a flat floor, driven through its input
actions, with `Engine.physics_ticks_per_second` set to 30, 60 and 144 for the three columns (so every
`_physics_process` of the Player and the WeaponHolder runs with that delta). Commit: branch `u25-0-baseline`, tree
`u25-lead` + tools only, nothing about how the game plays changed. Re-run for AFTER with the identical command:

```
. tools/env.sh
"$GODOT" --headless --audio-driver Dummy --fixed-fps 144 --path . res://gravelight/tools_src/move_probe.tscn --   --out="$(pwd -W)/docs/u25/after/move_after_raw.md" --json="$(pwd -W)/docs/u25/after/move_after.json"
```
(about 25 s; `--hz=30,60,144` picks the rates; `--fixed-fps 144` keeps every pass at one physics tick per frame at most.)

How to read it. Threshold crossings (95 % of top speed, 0.05 m/s at the end of a stop, ADS 10 %..90 %) are linearly
interpolated between ticks; distances are interpolated too. A row is flagged when its three values differ by more than
2 % of the largest; the note "quantised" marks a spread under one 30 Hz tick (or the distance one 30 Hz tick of that
speed covers): that is the sampling, not a different controller. The reference gun for the locomotion rows is the
start loadout's M1911 (`move_mult` 1.00); the per-class rows give each class's own gun.

## What is real (the controller itself changes with the tick rate)

- **Jump height depends on the physics rate**: apex 0.701 / 0.666 / 0.645 m at 30 / 60 / 144 Hz (-8 % from 30 to 144).
  Hand check: gravity 14 m/s^2 and `jump_velocity` 4.2 give v^2/2g = 0.630 m exact; the engine's integration adds
  v*dt/2 on top (4.2 x 1/120 = 0.035 -> 0.665 at 60 Hz, 4.2 x 1/288 = 0.0146 -> 0.645 at 144 Hz; measured 0.666 and 0.645).
  The same effect makes the **sprint jump 4.76 / 4.42 / 4.20 m** and the **air strafe 1.37 / 1.27 / 1.20 m**. At the
  game's fixed 60 Hz physics tick this does not vary with the render frame rate; it only shows if the physics rate changes
  (a project setting, or the frame-rate tests UPDATE 25 section 9 asks for). It is what "integrate exactly" has to fix.
- Ground accel / stop distances differ by a few cm (0.26..0.36 m to reach walk speed, 0.31..0.37 m to stop): the same
  half-tick integration offset (position moves by the already-updated velocity), within one 30 Hz tick of travel.
- Everything that is a timer on the game clock (stamina, ADS time, sprint-out, the slide's duration) agrees within a tick.

## Hand cross-checks against `data/gravelight/*.json` (values printed in the table header)

| row | from the data | measured (144 / 60 Hz) |
|---|---|---|
| walk: time to 95 % of top speed | 0.95 x `accel_time` 0.12 = 0.114 s | 0.114 / 0.114 s |
| stop from walk: time to 0.05 m/s | (4.5 - 0.05) / (4.5 / `decel_time` 0.17) = 0.168 s | 0.170 / 0.174 s (a tick of input latency) |
| slide: duration | (slide speed 10.2 - `min_speed` 3.2) / `friction` 7.5 = 0.933 s | 0.938 / 0.933 s |
| stamina: empty to full | `sprint_recharge_delay` 1.5 + `sprint_duration` 4.0 / 1.5 per s = 4.167 s | 4.166 / 4.166 s (wait 1.500 s, drain 4.000 s) |
| ADS walk top speed | walk 4.5 x `ads_move_mult` 0.6 = 2.70 m/s | 2.700 m/s |
| time to ADS, SMG / rifle / LMG | `ads_time` 0.18 / 0.25 / 0.40 | 0.180 / 0.250 / 0.400 s |

## The table

Reference gun for the locomotion rows: m1911 (move_mult 1.00). Physics tick rate set per column (Engine.physics_ticks_per_second).
Data (player.json / movement.json): walk 4.50, sprint 6.80, crouch 2.40, prone 1.10 m/s; ADS x0.60; accel_time 0.12 s, decel_time 0.17 s; jump_velocity 4.20 m/s, gravity 14.0 m/s^2; stamina 4.0 s, recharge delay 1.5 s, refill 1.5/s; slide speed 10.2, friction 7.5, min 3.2.

| number | unit | 30 Hz | 60 Hz | 144 Hz | spread % | differs > 2 % | note |
|---|---|---:|---:|---:|---:|---|---|
| walk top speed | m/s | 4.500 | 4.500 | 4.500 | 0.0 | no |  |
| walk: time to 95 % of top speed | s | 0.123 | 0.114 | 0.114 | 7.6 | **YES** | quantised (within one 30 Hz tick) |
| walk: distance to 95 % of top speed | m | 0.355 | 0.280 | 0.259 | 27.1 | **YES** | quantised (within one 30 Hz tick) |
| stop from walk: time to 0.05 m/s | s | 0.181 | 0.174 | 0.170 | 6.3 | **YES** | quantised (within one 30 Hz tick) |
| stop from walk: distance | m | 0.309 | 0.346 | 0.367 | 15.9 | **YES** | quantised (within one 30 Hz tick) |
| sprint top speed | m/s | 6.800 | 6.800 | 6.800 | 0.0 | no |  |
| sprint: time to 95 % of top speed | s | 0.123 | 0.114 | 0.114 | 7.6 | **YES** | quantised (within one 30 Hz tick) |
| sprint: distance to 95 % of top speed | m | 0.536 | 0.423 | 0.391 | 27.1 | **YES** | quantised (within one 30 Hz tick) |
| stop from sprint: time to 0.05 m/s | s | 0.231 | 0.241 | 0.238 | 3.8 | **YES** | quantised (within one 30 Hz tick) |
| stop from sprint: distance | m | 0.621 | 0.698 | 0.742 | 16.4 | **YES** | quantised (within one 30 Hz tick) |
| strafe reversal: time to 95 % the other way | s | 0.185 | 0.185 | 0.188 | 1.7 | no |  |
| ADS walk top speed | m/s | 2.700 | 2.700 | 2.700 | 0.0 | no |  |
| crouch walk top speed | m/s | 2.400 | 2.400 | 2.400 | 0.0 | no |  |
| prone crawl top speed | m/s | 1.100 | 1.100 | 1.100 | 0.0 | no |  |
| slide peak speed | m/s | 9.950 | 10.075 | 10.148 | 2.0 | no |  |
| slide: duration | s | 0.933 | 0.933 | 0.938 | 0.4 | no |  |
| slide: distance | m | 6.363 | 6.308 | 6.289 | 1.2 | no |  |
| jump apex height (standing) | m | 0.701 | 0.666 | 0.645 | 7.9 | **YES** |  |
| jump air time (standing) | s | 0.633 | 0.617 | 0.613 | 3.1 | **YES** | quantised (within one 30 Hz tick) |
| sprint jump distance | m | 4.760 | 4.420 | 4.203 | 11.7 | **YES** |  |
| air strafe: sideways metres in one jump (D from take-off) | m | 1.372 | 1.269 | 1.200 | 12.6 | **YES** |  |
| stamina: sprint time from full to empty | s | 4.000 | 4.000 | 4.000 | 0.0 | no |  |
| stamina: wait from empty before it refills | s | 1.467 | 1.500 | 1.500 | 2.2 | **YES** | quantised (within one 30 Hz tick) |
| stamina: empty to full (wait included) | s | 4.133 | 4.166 | 4.166 | 0.8 | no |  |
| sprint-out to first shot: pistol (m1911) | s | 0.133 | 0.150 | 0.146 | 11.1 | **YES** | quantised (within one 30 Hz tick) |
| time to ADS: pistol (m1911) | s | 0.152 | 0.150 | 0.150 | 1.4 | no |  |
| sprint-out to first shot: smg (thompson) | s | 0.200 | 0.200 | 0.194 | 2.8 | **YES** | quantised (within one 30 Hz tick) |
| time to ADS: smg (thompson) | s | 0.180 | 0.180 | 0.180 | 0.0 | no |  |
| sprint-out to first shot: rifle (m1_garand) | s | 0.300 | 0.300 | 0.299 | 0.5 | no |  |
| time to ADS: rifle (m1_garand) | s | 0.250 | 0.250 | 0.250 | 0.0 | no |  |
| sprint-out to first shot: bolt (kar98k) | s | 0.300 | 0.300 | 0.299 | 0.5 | no |  |
| time to ADS: bolt (kar98k) | s | 0.250 | 0.250 | 0.250 | 0.0 | no |  |
| sprint-out to first shot: assault (stg44) | s | 0.300 | 0.300 | 0.299 | 0.5 | no |  |
| time to ADS: assault (stg44) | s | 0.250 | 0.250 | 0.250 | 0.0 | no |  |
| sprint-out to first shot: shotgun (trench_gun) | s | 0.300 | 0.300 | 0.299 | 0.5 | no |  |
| time to ADS: shotgun (trench_gun) | s | 0.250 | 0.250 | 0.250 | 0.0 | no |  |
| sprint-out to first shot: lmg (mg42) | s | 0.433 | 0.450 | 0.444 | 3.7 | **YES** | quantised (within one 30 Hz tick) |
| time to ADS: lmg (mg42) | s | 0.400 | 0.400 | 0.400 | 0.0 | no |  |
| sprint-out to first shot: sniper (springfield) | s | 0.333 | 0.350 | 0.347 | 4.8 | **YES** | quantised (within one 30 Hz tick) |
| time to ADS: sniper (springfield) | s | 0.400 | 0.400 | 0.400 | 0.0 | no |  |

17 of 40 rows differ by more than 2 % across the three rates (14 of those within one 30 Hz tick, which is the sampling).

## Findings the audit should use

- Top speeds today (M1911 in hand): walk 4.50, sprint 6.80, ADS walk 2.70, crouch 2.40, prone crawl 1.10 m/s, slide peak ~10.1 m/s over 6.3 m in 0.93 s.
- Start and stop are already quick: 95 % of top speed in 0.114 s (walk and sprint), a stop from a walk in 0.17 s over 0.37 m, from a sprint in 0.24 s over 0.70-0.74 m.
- A strafe reversal takes 0.185 s (`turn_boost` 1.6).
- Stamina: 4.0 s of sprint, then 1.5 s before it refills, 4.17 s from empty to full.
- Sprint-out to the first shot by class: pistol 0.15, SMG 0.20, rifle / bolt / assault / shotgun 0.30, sniper 0.35, LMG 0.45 s (per-class table in `movement.json`, T-083).
- Time to ADS by class: pistol 0.15, SMG 0.18, rifle / bolt / assault / shotgun 0.25, LMG 0.40, sniper 0.40 s. Against the work order's 0.2 s (SMG, pistol) and 0.3 s (rifle, MG) targets: pistol and SMG are faster, rifles faster, LMGs and the sniper slower.
- Standing jump: apex 0.645 m at 144 Hz (0.666 at the game's 60 Hz), 0.61 s in the air. The work order's "about 1 m" target is not met today.
