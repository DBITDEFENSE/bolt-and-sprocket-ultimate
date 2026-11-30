# The Ho 229's flight model (UPDATE 23, T-331 / T-332)

The owner: "The flight characteristics feel off. It should feel kinda like War Thunder." T-295 flew a rate model: the
stick turned the nose at fixed degrees a second, a bank turned the heading by itself, the wings levelled themselves, a
stall was "slower than 28 m/s". This replaces it with a small rigid-body model in forces and moments.

- Code: `gravelight/world/jet/flight_model.gd` (`FlightModel`, pure: no scene, no physics queries),
  `jet_instructor.gd` (`JetInstructor`, the mouse-aim autopilot, pure), `jet_rules.gd` (`JetRules.State`, the game's
  rules round the flight), `jet_flight.gd` (`JetFlight`: input, phases, the ground under the path, weapons).
- Numbers: `data/gravelight/jet.json` (`aero`, `engine`, `handling`, `gear`, `flaps`, `airbrake`, `ground`,
  `instructor`, `landing`, `bounds`, `hud`). Nothing is tuned in code.
- Tests: `test_u23_flight_model` (20), `test_u23_instructor` (7), `test_t295_flight` (20, updated),
  `smoke_jet_flight` (a whole circuit in mouse-aim and again by a scripted stick, then weapons and a landing).
- The test pilot: `gravelight/tools_src/jet_test_pilot.gd` (`JetTestPilot`) flies a `JetFlight` through
  `input_override` the way a player does: in mouse-aim it only moves the aim and the throttle lever.
- The recorder: `gravelight/tools_src/flight_log.gd` (`FlightLog`; `smoke_jet_flight -- --flight-log=<csv>`). The
  BEFORE log of T-295's model and the AFTER logs are in `morning/screenshots/u23/before|after/`.

## Frame and units

The airframe's basis has **-z the nose, +x the starboard wing, +y up** through the canopy. Everything is **per unit
mass**: forces are accelerations (m/s^2), so there is no mass and no inertia tensor; the moment equations are written
straight in angular acceleration, with stiffness and damping that scale with dynamic pressure. Angles in the tables
are degrees; the code converts. `V` is the true speed along the flight path.

State (`JetRules.State`): position, basis, **velocity as its own vector** (the nose and the flight path differ by the
angle of attack and the sideslip), body rates `p` (roll, + right wing down), `q` (pitch, + nose up), `r` (yaw, + nose
right), the throttle lever, each engine's spool `eng_n`, fuel, gear / flap / airbrake positions, and what the last
tick measured (`aoa`, `slip`, `g_load`, `stall`, `buffet`).

## The equations

**Where the air comes from.** With `local = basis^-1 * vel`: angle of attack `aoa = atan2(-local.y, -local.z)`,
sideslip `beta = asin(local.x / V)` (+ = the air from the right, the nose left of the path).

**Lift.** `L = wing_k * V^2 * CL(aoa) * lift_mult * ground_effect`, along `basis.x cross v_hat` (across the wing and
the flight path).
`CL = cl_slope * (aoa - alpha_zero) + flap lift` up to the critical angle `alpha_crit` (less `alpha_crit_drop` at
full flap); past it the lift falls over `stall_soft` degrees from its peak to a flat plate's `cl_post * sin(2 aoa)`.
Inverted, the critical angle is `neg_scale * alpha_crit`.

**Drag.** `D = wing_k * V^2 * CD`, against the flight path, with
`CD = cd0 + k_induced * CL^2 + gear + flaps + airbrake + drag rudders + cd_stall * sin^2(aoa) * stallness`.
The induced term is why a hard turn bleeds speed: it goes with lift squared.

**Side force.** `Y = -wing_k * V^2 * cy_beta * beta`: a slip is pushed back.

**Thrust.** Two engines, each `0.5 * max(thrust_min, thrust_static - thrust_lapse * V) * f(spool)` along the nose,
fading to nothing between the soft and the hard ceiling. `f` is `idle_thrust` at idle rising to 1 at full spool
(`thrust_exp`). The spool `eng_n` runs 0 (stopped), `idle_n` (idling), 1 (full) and chases what the lever asks:
`start_s` from stopped to idle, `spool_up_s` from idle to full, `spool_down_s` back down. **The thrust follows the
spool, not the lever.** Fuel burns by each running engine's spool (`fuel.burn_idle` .. `burn_full`), plus a leak.

**Gravity.** `g` down. The sum moves the velocity; the velocity moves the position.

**Pitch.** The stick asks for an angle of attack; the airframe goes there like a damped spring:
`q_dot = pitch_stiff * qs * bite * (aoa_cmd - aoa) - pitch_damp * sqrt(qs) * (q - q_path)`, with
`qs = (V / v_ref)^2` (mushy when slow, crisp when fast) and `q_path` the rate the flight path itself is turning.
- Hands off, `aoa_cmd` is the angle that carries the airframe's share of 1 g at this speed (`auto_trim`): it holds its
  path, and in a bank the nose falls gently unless you pull.
- Full back stick asks for `alpha_stick_max`, **capped by the G limit**: `aoa for g_limit at this speed`. Above the
  corner speed the stick is G-limited (the controls grow heavy); below it the raw stick can pass the critical angle
  and stall the wing under load.
- With the stability assist the stick stops `assist_margin_deg` under the critical angle.
- In a stall the elevons lose their bite (`stall_authority`) and the nose is pushed down (`stall_pitch_deg`).

**Roll.** The stick asks for a roll rate: `p_cmd = stick * roll_peak * min(V / roll_peak_v, 1) / (1 + ((V -
roll_peak_v) / roll_stiff_v)^2)`, reached through a first-order lag `roll_tau` (the roll builds and settles). The rate
rises with speed to its peak at `roll_peak_v` and **stiffens above it** (heavy in a dive). On top: the dihedral's
answer to a slip, a shot-up wing's pull (`damage_roll`), and in a stall the wing that drops (`stall_roll_deg`, on the
side the airframe was already going), with the roll's lag stretched (`stall_roll_free`) so the drop runs on.

**Yaw.** A flying wing has no fin: `r_dot = yaw_stiff * qs * (beta - wander + rudder_slip * yaw_stick) - yaw_damp *
sqrt(qs) * (r - r_path) - engine_yaw * (thrust_right - thrust_left) - adverse_yaw * p_cmd`.
- `wander` is a slow sum of two sines, `wander_deg` wide: the nose hunts a little and settles.
- The **drag rudders**: yaw input opens the split spoilers on one wing, which holds a sideslip of `rudder_slip_deg`
  and costs `rudder_cd` of drag. They aim the nose; they do not turn the aeroplane.
- One engine out yaws the nose toward the dead engine.

**The stall** is by angle of attack at any speed: `stallness = smoothstep(alpha_crit, alpha_crit + stall_soft, aoa)`.
The buffet starts `buffet_deg` under the critical angle. Recovery is to unload the stick and let the speed come back.

**The ground.** On its wheels the velocity runs along the heading: thrust less drag, rolling friction and wheel
brakes (both by the weight still on the wheels). The nosewheel steers and fades with speed. **Rotation is by lift,
not by a set speed:** the elevons can raise the nose from `nose_light` of the clean stall speed and hold it anywhere
from `nose_free`; the nose comes up at `rotate_rate_deg` toward what the stick asks (to `tail_strike_deg` at most); it
flies when the wing, at that angle and in the ground effect, carries its weight. The ground effect adds
`ground_effect_lift` of lift on the ground, fading to nothing at `ground_effect_h`: a flare floats.

**What hurts the airframe** (reported as `damage_pending`, taken by `JetFlight.hurt`): more than `g_overstress` G;
faster than `vne`; the gear in the wind above `gear.limit_speed` (it is torn off after `gear.break_s` at 20 % over); a
touchdown harder than `landing.hard_sink`. The flaps are not hurt: the air pushes them back up above their limit.

## Scale: why these speeds

The real Ho 229 would have done about 270 m/s. Map 0's authored play space is about 300 m across and the strip is
110 m long, so real speeds would cross the whole world in a second and need a kilometre of runway. The choices:

- **Speeds about 45 % of real**: clean stall 32 m/s, cruise 85, top level speed 120, never-exceed 165. A 4 G turn at
  cruise is about 230 m across: it fits over the grounds, and the map stays in sight through it.
- **The HUD shows km/h x 2** (`hud.speed_scale`): the top speed reads 862 km/h, the landing about 250. The numbers
  read like a jet's while the true speeds suit the space. Altitude is true metres.
- **The flight space is 2.6 times T-295's**: warned at 800 m from the centre, turned home at 900, ceiling 700 (soft
  from 600). A zoom from the top speed is worth about 600 m, so the ceiling has to be at least that for the energy
  game to exist. Crossing the disc at cruise takes about 20 s (it took 5).
- **The strip decides the thrust.** 104 m of concrete ahead of the threshold, and 16 m spruces not far past its end.
  A real jet's thrust (about 0.25 g) would need 250 m. So the thrust is high standing still and **lapses with speed**
  (`thrust_static` 12 m/s^2 falling by `thrust_lapse` 0.075 per m/s: 9.6 at lift-off, 5.6 at cruise, 3.0 at the top
  speed). The take-off roll is about 50 m with the stick held back; at speed the throttle buys energy back slowly, which
  is what the energy game needs. This is the one place the model is bent to fit the map; it is one line of data.
- **The wheel brakes** (`ground.wheel_brake` 14 m/s^2) are stronger than tyres on snow for the same reason: a landing
  at 34 m/s has to stop inside the strip. T-295's rollout braked at 14 as well.
- With the stability assist the crew holds the jet on its brakes at the threshold until the spools reach
  `ground.chocks_n`, so the roll starts with the thrust there (else the 6 s spool-up would use up the strip).

## Every constant

`aero`

| key | value | meaning |
|---|---|---|
| `gravity` | 9.8 | m/s^2 |
| `wing_k` | 0.0078 | lift acceleration per unit CL per (m/s)^2: rho S / 2m. Sets the stall speed |
| `cl_slope` | 0.075 | CL per degree of angle of attack |
| `alpha_zero_deg` | -1.0 | the zero-lift angle (a little camber) |
| `alpha_crit_deg` | 15.0 | the critical angle of attack, flaps up |
| `stall_soft_deg` | 6.0 | degrees over which lift falls from its peak to the flat plate's |
| `cl_post` | 0.93 | the post-stall flat plate, CL = cl_post sin(2 aoa) |
| `neg_scale` | 0.75 | the critical angle inverted, as a share of alpha_crit |
| `cd0` | 0.026 | parasitic drag. With the thrust it sets the top speed |
| `k_induced` | 0.14 | induced drag per CL^2: how much a turn bleeds |
| `cd_stall` | 0.9 | post-stall drag, x sin^2(aoa) |
| `cy_beta` | 0.35 | side force per radian of sideslip |
| `ground_effect_h` / `_lift` | 8.0 / 0.12 | below this height the wing carries up to this much more |
| `g_limit` / `g_limit_neg` | 7.0 / -3.0 | the stick's pull is capped at this load |
| `g_overstress` | 8.5 | past this the airframe is hurt |
| `vne` | 165 | never-exceed speed, m/s |
| `overstress_damage` | 6.0 | airframe points a second per G over, or per 10 m/s over |

`engine`

| key | value | meaning |
|---|---|---|
| `thrust_static` | 12.0 | both engines standing still, m/s^2 |
| `thrust_lapse` | 0.075 | lost per m/s |
| `thrust_min` | 1.2 | never less than this at full spool |
| `idle_n` / `idle_thrust` | 0.3 / 0.04 | idle spool, and its thrust as a share of full |
| `thrust_exp` | 1.4 | thrust against spool: slow to come in |
| `spool_up_s` / `spool_down_s` / `start_s` | 6.0 / 3.0 / 4.0 | idle to full, full to idle, stopped to idle |
| `throttle_rate` | 0.7 | the lever's travel per second on the keys |
| `engine_yaw` | 0.1 | yaw acceleration per m/s^2 of thrust difference |
| `start_running` | false | true: a flight begins at idle (tests) |

`handling`

| key | value | meaning |
|---|---|---|
| `v_ref` | 85 | the speed the stiffnesses are quoted at |
| `pitch_stiff` / `pitch_damp` | 16 / 4.8 | short period: 4 rad/s natural frequency, damping 0.6, at v_ref |
| `alpha_stick_max_deg` / `_min_deg` | 22 / -8 | what the raw stick can ask for (past the critical angle) |
| `assist_margin_deg` | 1.5 | with the assist the stick stops this far under the critical angle |
| `auto_trim` / `trim_deg` | true / 2.0 | hands off = the 1 g angle of attack; else a fixed trim |
| `roll_peak_deg` / `roll_peak_v` / `roll_stiff_v` | 150 / 85 / 70 | roll rate, where it peaks, how fast it stiffens above |
| `roll_tau` | 0.22 | seconds for the roll rate to build |
| `dihedral` | 0.6 | roll acceleration per radian of slip |
| `yaw_stiff` / `yaw_damp` | 4.5 / 1.8 | the weak weathercock and its damping |
| `rudder_slip_deg` / `rudder_cd` | 6.0 / 0.012 | the slip a full drag rudder holds, and its drag |
| `adverse_yaw` | 0.05 | yaw against a roll |
| `wander_deg` | 1.2 | how far the nose hunts in yaw |
| `stall_roll_deg` / `stall_roll_free` | 55 / 3.0 | the wing drop, and how much longer the roll's lag is stalled |
| `stall_pitch_deg` / `stall_authority` | 24 / 0.35 | the nose drop, and the elevons' bite left |
| `buffet_deg` | 4.0 | the buffet starts this far under the critical angle |
| `damage_lift` / `damage_roll` / `damage_control` | 0.35 / 0.9 / 0.6 | per wing shot away; the controls shot away |

`gear`, `flaps`, `airbrake`, `ground`

| key | value | meaning |
|---|---|---|
| `gear.time_s` / `cd` | 3.0 / 0.03 | travel time and drag down |
| `gear.limit_speed` / `break_s` | 70 / 5.0 | m/s; seconds at 20 % over until it is torn off |
| `gear.auto_retract_alt` | 12 | the assist raises it above this height, climbing |
| `flaps.time_s` | 2.0 | full travel |
| `flaps.cl_takeoff` / `cl_landing` / `cd_landing` | 0.22 / 0.48 / 0.045 | lift and drag added |
| `flaps.alpha_crit_drop_deg` | 1.5 | the critical angle comes down at full flap |
| `flaps.limit_speed` | 78 | above it the air pushes them up (gone by 1.35 x) |
| `airbrake.time_s` / `cd` | 0.6 / 0.085 | |
| `ground.roll_friction` / `wheel_brake` | 0.35 / 14.0 | m/s^2 with the weight on the wheels |
| `ground.steer_deg` / `steer_fade_v` | 28 / 45 | nosewheel, degrees a second, fading with speed |
| `ground.rotate_rate_deg` / `tail_strike_deg` | 9 / 13.5 | how fast and how far the nose comes up |
| `ground.nose_light` / `nose_free` | 0.5 / 0.8 | shares of the clean stall speed (see the ground, above) |
| `ground.chocks_n` | 0.9 | the spool at which the crew lets it go (the assist) |

## The instructor (mouse-aim)

Mouse-aim is the default on mouse and keys. The mouse moves an **aim direction**; the camera looks along it (the aim
circle is the middle of the screen), a second marker shows where the nose (the gun line) points, and `JetInstructor`
works the stick. Direct mode (Settings) makes the mouse the stick; a pad flies by the left stick.

The law is a **lift-vector law**. The lift wanted is the turn toward the aim plus what holds the airframe up:
- the angle off the aim, split into the airframe's own up and right;
- up/down at full gain (`turn_gain`, a target above or below the nose needs no bank); sideways softened close in
  (`soft_deg`: a small offset is a gentle bank), each less what the nose is already turning at (`turn_damp`);
- plus gravity's share across the nose.
It rolls until the airframe's up points along that lift (`roll_gain`, `roll_damp`) and pulls only the share its up
already carries: so it unloads while it rolls, pulls as the wings come round, and levels by itself as the nose
arrives. An aim less than `push_cone_deg` below the nose is pushed to, wings level; further below it rolls over and
pulls through. The drag rudders damp the slip (`slip_gain`) and, with the nose nearly on, hold the small slip that
puts it the last of the way sideways (`yaw_gain`).

Limits: never more than `g_max` (6) or less than `g_min` (-1); never nearer the critical angle than
`alpha_margin_deg` (2); and with the gear up it will not go below `floor_m` (25 m) over the ground: the aim is lifted
to the steepest descent that can still be pulled out of (the arc at the G it has, with `floor_caution` in hand, plus
`floor_react_s` and the time to roll the wings level), over the lowest of the ground here and one, two and three
seconds ahead; when that room is spent it pulls up. Gear down, the floor is off: that is a landing.

Also the instructor's: the turn home past the bounds, the nose down at the ceiling. The stability assist for a hand
on the stick (`level_deg`, `level_gain`) levels a bank under 20 degrees when the roll is let go, and nothing else.

## Targets and what the test pilot measured

| what | target | measured |
|---|---|---|
| critical angle of attack | 15 deg at any speed | stall onset at 15.3 to 15.5 deg at 40, 60 and 78 m/s (1.5, 3.2 and 5.2 G) |
| 1 g stall speed, clean | about 33 m/s | 31.5 m/s (model 32.4) |
| stall speed, landing flap | about 27 m/s | 27.7 m/s (model 28.3); take-off flap 30.4 |
| instantaneous G | 7 | 6.8 G full back stick at 120 m/s (G-limited, 11 deg) |
| corner speed | about 86 m/s | 7 G is reached where the 15 deg wing carries it: 86 m/s |
| best sustained turn | 4 to 5 G | 4.0 G at 68 m/s, 27.8 deg/s |
| a hard turn bleeds speed | yes | a 4.5 G level turn from 85 m/s at the cruise throttle: 62 m/s after 6 s |
| zoom climb from cruise | (v0^2 - v1^2) / 2g within 15 % | 85 to 50 m/s at 40 deg: 222 m against 241 (-8 %) |
| a dive builds speed | yes | 30 deg from 60 m/s: 89 m/s after 8 s, 248 m lost |
| top level speed | about 120 m/s | 119.7 m/s (shown 862 km/h) |
| max dive speed | never-exceed 165 | a 60 deg dive at full throttle from 650 m reaches 151 m/s before the ground |
| spool idle to full / full to idle | 6.0 / 3.0 s | 6.00 / 3.00 s |
| roll rate | 150 deg/s at 85 m/s, less either side | 148 deg/s after 1 s (56 after 0.1 s); 71 at 40 m/s, 70 at 160 |
| take-off roll | inside 104 m | 52 m in mouse-aim on the real strip (stick back, chocks); 80 m from an idle spool at 0.7 stick |
| lift-off speed | near the take-off flap's stall | 31 to 34 m/s |
| landing speed with flaps | about 35 m/s on final | touchdown at 33 to 36 m/s, 1.4 to 2.7 m/s sink |
| landing roll | inside the strip | 55 to 71 m with the wheel brakes |
| gear down too fast | hurt, then torn off | at 88 m/s (limit 70): torn off after 3.5 s, 25 airframe points |
| airbrake | slows it | 100 m/s to 82.6 in 4 s |
| instructor's limits | 6 G, 13 deg | circuit: 5.5 G, 12.6 deg at most; never stalled; lowest 48 m |

The circuit (`smoke_jet_flight`): take-off, a 180 onto west climbing to 150 m (round in 8 s), a dive from 160 m and
the pull-out (lowest about 48 m), a second 180 (7 s), a guided base turn onto the runway's line from 560 m out, the
final from the east, touchdown, rollout: about 150 s, 28 % of the fuel, inside 870 m of the centre.

## If it feels off (the owner's four words)

| it feels | turn | in `jet.json` |
|---|---|---|
| too floaty | more damping, less roll | `handling.pitch_damp` up (4.8 -> 6), `roll_peak_deg` down, `instructor.turn_gain` down |
| too heavy | crisper, more roll | `handling.pitch_stiff` up (16 -> 22), `roll_peak_deg` up (150 -> 180), `roll_tau` down |
| too fast | less thrust at speed | `engine.thrust_lapse` up (the top speed is where thrust meets `aero.cd0` drag); the HUD's number alone: `hud.speed_scale` |
| too slow | the other way | `engine.thrust_lapse` down, or `aero.cd0` down |
| turns bleed too much / too little | | `aero.k_induced` (0.14) |
| stalls too easily in mouse-aim | | `instructor.alpha_margin_deg` up; `aero.alpha_crit_deg` up |
| the take-off is too easy / too tight | | `engine.thrust_static`, `ground.chocks_n` |
| can't stop on the strip | | `ground.wheel_brake`, `airbrake.cd` |
