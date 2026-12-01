# T-352: the camera (UPDATE 25 section 3)

Branch `u25-2-controller` (one worker with T-351, `docs/u25/t351_controller.md`).

## DECISIONS paragraph (paste)

**T-352 (UPDATE 25 §3, the camera).** FOV stays 80 (vertical) by default with the 65..110 sliders (menu and pause
menu) and the +6 deg sprint kick; nothing else assumes 80 (the HUD crosshair reads the live camera FOV, 80 only as a
fallback; the tools that pin 80 are capture tools). The viewmodel pass stays the existing own-FOV rig scale (the
lead's call 6): captures at FOV 65 / 80 / 110 standing at a wall, leaning at a wall, leaning into a wall beside you,
crouched and prone at a wall and mid-dive show the gun the same size at every FOV and never through the wall; zero
extra passes and no render change, so no frame-time change to measure (the camera tick gained a handful of
Dictionary reads). Every number of `_update_camera`, `kick_camera`, `add_recoil`, `apply_recoil_pattern`,
`_damage_punch` and the mouse / pad look moved to `gunfeel.json camera` / `pad` at today's values. The two
frame-rate violations are gone: the hit roll and the FOV punch decay through `Player.decay60` (the old step exactly at
60 FPS, the same curve at any rate); everything else was already a TickSpring spring, an `_ease60` ease or an exact
exponential. Heavy (`feel/camera.json`): head bob 0.014 / 0.036 m and 0.45 deg roll (Classic 0.012 / 0.032 / 0.35);
a springy landing dip (spring w 12, damping 0.55: about 10 % overshoot; 0.010 m per m/s over 1.5 m/s, cap 0.09 m:
5.8 cm for a 7 m/s landing against Classic's 2.9 cm); strafe roll 1.5 deg kept; camera recoil returns to the aim
point (`weapons.recoil.classes.*.keep` and the five per-weapon `keep`s 0, the explosive alt-fires' `add_recoil_keep`
0): a full Thompson magazine and 2 s later the view is within 0.001 deg of where it started at 30, 60 and 144 FPS
(Classic leaves 7 deg by design). The player's own mouse moves during a burst are kept: pulling down pays the pool
(as before) and, new, a turn against the sideways drift pays the pool's yaw, so a hand correction is never "returned"
past where the player put it. Settings > Accessibility > **Reduce camera motion** (`reduce_camera_motion`) takes head
bob, every camera roll (strafe, slide, mantle, wall run, hit) and every dip (landing, slide, mantle) to
`gunfeel.json camera.reduce_motion_scale` (0); `Player.camera_motion_scale()` gives T-353 the same factor for the
gun's bob. The panel's layers `cam_bob`, `cam_roll`, `cam_dip`, `cam_recoil` mute their parts.

## Findings: the viewmodel (for T-353; I did not edit `weapon_holder.gd`)

Captures: `morning/screenshots/u25/after/controller/classic_60/vm_*` and `sheet_vm_*.png` (FOV 65 / 80 / 110).

- **Never through the wall, no stretch** in every pose captured: standing 0.36 m from a wall aimed at it, leaning
  right at it, leaning into a wall on the right, crouched, prone (eye 0.6 m) looking 8 deg up at it, mid-dive. The
  rig scale keeps the gun the same size at all three FOVs; the wall pull keeps it clear of a wall straight ahead.
- **In the dive and prone the gun holds its ordinary hip pose** (see `dive_fp` sheets): there is no dive, belly or
  get-up pose yet. Read `diving`, `dive_k()` (0..1 over the flight), `getup_k()` (1 -> 0), `prone`.
- **Near plane** stays 0.01 / far 400: no z-fighting seen on Forward+ at the walls; the compressed rig needs it.
- The gun's bob and sway do not yet take `camera_motion_scale()` (yours to multiply).
- `WeaponHolder.recoil_cfg` caches the resolved recoil per weapon id: a preset or panel change of `keep` reaches a
  gun only after a swap. `refresh_feel()` should clear `_recoil_id`.

## Measured (test_u25_camera, render rates over the 60 Hz tick)

| | 30 FPS | 60 FPS | 144 FPS |
|---|---|---|---|
| Classic landing dip, 7 m/s (deepest / overshoot / settle) | 2.92 cm / 0 / 0.40 s | 2.92 cm / 0 / 0.42 s | 2.91 cm / 0 / 0.42 s |
| Heavy landing dip, 7 m/s (at land_head_dip 0.011, before the last trim to 0.010) | 6.34 cm / 0.67 cm / 0.50 s | 6.35 cm / 0.67 cm / 0.50 s | 6.35 cm / 0.67 cm / 0.50 s |
| Heavy, Thompson magazine + 2 s (rendered, shots_dive) | +0.001 deg | +0.001 deg | +0.001 deg |
| Camera punch peak | within 5 % of 60 (the spring's own test) | ref | within 5 % |

The rendered dip sheets (`heavy_30/sheet_dip.png`, `heavy_144/sheet_dip.png`) show the same curve at both rates
(about 5 cm deep, a 0.4 cm bounce, settled by 0.45 s).

## Tests

`test_u25_camera` 9/9: dip depth and settle at 30 / 60 / 144 for Classic and Heavy, Heavy bounces and Classic does
not, a harder landing dips further; punch peaks match; Heavy's recoil returns within 0.05 deg for SMG, LMG, pistol and
assault classes at three rates, a 2 deg look up during the burst is kept, a hand-compensated burst ends where it
started (fully or half compensated), 3 deg more pulled down is kept; a sideways hand correction is not returned;
Reduce camera motion zeroes bob, roll and dip; the layer switches; `decay60` is the old step at 60 FPS and the same
curve at 30 / 144 / 240; FOV default, slider range and the camera taking 65 / 80 / 110; the camera numbers are data at
their old values; Heavy's `keep`s are 0. `test_movement_perf` (the older frame-rate guard) passes untouched.
