# UPDATE 25 audit, part B: §4 gun and arms animation in code, §5 brass and sound

Read-only audit of worktree `.wt/u23`, branch `u25-lead`, HEAD `c1896e42` (the three commits over master touch docs and
`tools/wt_import_copy.sh` only; the code is master's). Nothing was run in Godot: every statement below comes from
reading the files, and every number is the one in the file at that line. Where something is a deduction and not a
line of code it says "by reading". Short names: **WH** = `gravelight/weapons/weapon_holder.gd` (3,210 lines),
**PL** = `gravelight/player/player.gd`, **CP** = `gravelight/world/vfx/casing_pool.gd`, **WM** =
`gravelight/weapons/weapon_models.gd`, **WG** = `gravelight/weapons/weapon_glb.gd`, **TS** =
`gravelight/player/tick_spring.gd`, **FX** = `gravelight/autoload/effects.gd`, **AD** =
`gravelight/autoload/audio_director.gd`, **wj** = `data/gravelight/weapons.json`.

Verdicts use the work order's words: **keep** (leave it), **tune** (data only), **extend** (add to the existing
function), **build** (new).

## 0. The ten things the lead should know first

1. The viewmodel already has frame-rate independent springs for look sway, shot kick and inertia (TickSpring, 60 Hz
   grid, T-256). There is no `lerp(a, b, k * delta)` anywhere in WH. What is left per frame is linear
   `move_toward(x, target, delta * rate)` ramps (exact at any rate, but not springs) and two raw Euler integrators
   that are presentation only: dropped mags (WH:2205) and casings (CP:138).
2. The "separate viewmodel pass" of §3 exists in an equivalent form: the rig is scaled `(k, k, 1)` so the gun is drawn
   as if at its own FOV (`feel.viewmodel_fov` 54, wj:64; WH:2683) and shrunk to 0.25 toward the eye so walls cannot
   cut it (D-062, `VM_COMPRESS` WH:1793). Both scale about the eye, which is why ADS stays on the centre at any FOV.
3. Every one of the 31 weapons has a support-hand marker (`LeftHand` + `lh_axis` + `lh_radius`), a firing-hand grip
   (`grip_r`), `SightPoint` and `FrontSight`. The arms are already posed by an analytic two-bone IK
   (`_solve_elbow` WH:2359, `_pose_arm` WH:2384). There is no Skeleton3D and no IK node. The off-hand work is a
   driver for the left hand's target, not a new IK system.
4. `vm_target(world_pos)` (WH:248, T-230) already maps a world point to a hand position in rig space; ladders, zip
   lines, the horse and the grenade release use it. It is the tool for "reach to the chalk outline".
5. The M1911 (and every pistol, and the Ashlight) is held two-handed today: the left hand cups the firing hand
   (WM:1037, `lhand(Vector3(-0.006, -0.056, 0.05), "y", 0.03)`).
6. The §4 ADS targets make 16 guns slower to aim than today (every pistol, SMG, rifle, bolt-action and assault
   rifle) and the four LMGs faster; 11 guns are in classes the order does not name (weapon table, section 2). Each upgraded row carries its own copy of `ads_time` and `sway`, so a change is 62 rows, not 31.
7. Casings are pooled and data-mapped per weapon (CasingPool, T-095) but they are kinematic arcs over one floor
   height found at ejection, 16 per case kind, 2.4 s life, one tink sound. The Garand ping exists. The bolt-actions
   and the pump already eject on the cycle, not on the shot.
8. One spring pair (`_vk_p`, `_vk_r`) carries the shot kick, the jump dip, the landing dip and the slide, mantle
   and wall-run jolts, with the held weapon's stiffness. Per-layer switches need it split first.
9. There are three separate surface classifiers (player footsteps: constants in PL:38-43; zombie footsteps:
   `anim.json`; bullet impacts: `vfx.json`). "The same surface table as footsteps" needs one of them chosen.
10. Projectiles (Panzerschreck, Ashlight, Sankt-Elmsfeuer, the rifle grenade) spawn 0.7 m ahead of the eye with no
    wall test (WH:1041, WH:1150); by reading, that is the one way a shot can start behind a thin wall today.
    Hitscan shots start at the eye (WH:926) and cannot.

## 1. Audit table

### §4 preamble: springs at any frame rate

| Item | Exists today (file:function:line, value, data key) | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Well-damped springs, same at any frame rate; never `lerp(a,b,k*delta)` | `TS.advance` TS:26 (step `H` 1/60 TS:19, `MAX_STEPS` 8 TS:20, semi-implicit Euler on the 60 Hz grid, the shown value is the line to the next step). Used at WH:2443 (look sway), WH:2452 and WH:2458 (kick position, rotation), WH:2859 (inertia), PL:2380 (camera recoil), PL:2386 (landing dip). No `lerp*delta` in WH (grep). | Fixed-step or analytic everywhere | keep (the integrator), extend (the layers that are not springs) | The grid step is fixed, so stability needs `w * H < 2`; accuracy falls off above about w = 45 rad/s (today's stiffest is `vm_spring` 32, ppsh41). Cap the panel's stiffness sliders. Damping ratios today: sway 0.55, kick 0.42 to 0.62, inertia 0.7: under-damped on purpose ("overshoots a little", WH:2432); "well-damped" is a tune. |
| Linear ramps | `move_toward(x, t, delta * rate)`: `ads_t` WH:774, `_sprint_b` WH:2406/2408 (4.5 in, 6.5 out), `_crouch_b` WH:2415 (4.0), `_cook_b` WH:2417 (7.0), `_bob_amt` WH:2421 (5.0), `_tilt_s` WH:2497 (5.0 down, instant up), `_bolt_open` WH:2496 (4.0), `_wall_b` WH:2746 (4.0), `bloom` WH:2844, `_kick` WH:761 | Springs "everywhere" | extend (ease-in/out poses may stay ramps + smoothstep; they are exact at any rate) | These are not frame-rate bugs. All rates are literals in WH (section 6.2). |
| Raw per-frame Euler | `_tick_debris` WH:2205-2223 (gravity 9.8, dropped mags, clip, pin, spoon); `CP._process` CP:138-143 (gravity, drag `v *= 1 - 0.6*delta`, spin); `WonderLook._slosh` wonder_look.gd:249-251; `CharmSway.step` charm_sway.gd:41-54 | Same result at 30/60/144 | extend (step them on the TickSpring grid or integrate exactly) | Presentation only. The casing drag term is the visibly rate-dependent one. |

### §4 layer table

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Mouse sway and lag | `_animate` WH:2432-2448. Input: `_look_in` (per tick WH:856, or per rendered frame WH:872 via `PL.take_frame_look` PL:434). Target = `rate * 0.000045 * sway_k`, capped `limit_length(0.075)` WH:2442; spring w 13.0, z 0.55 WH:2443 (literals). Applied WH:2517-2518: position `(-sway.x*0.045, sway.y*0.04, 0)` m, rotation `(sway.y*0.8, sway.x*0.8, sway.x*0.6)` rad. Per-weapon scale `feel.sway_mult` (only the lmg class 1.2 and the flamethrower 1.2 set it). | About 2.5 cm and about 3 degrees, capped | tune + extend | Today's cap gives 3.4 mm of travel and 3.4 degrees pitch/yaw, 2.6 degrees roll: the rotation is at target, the travel is 7 times under it. Only the target is capped, the spring state overshoots it by about 12 % at z 0.55. All seven numbers are literals. `test_gun_sway_is_the_same_at_every_frame_rate` (test_movement_perf:230) pins 30/144/240 against 60 within 3 %. |
| Weapon inertia (lag on velocity change; not in the order's table, exists) | `_feel_rig` WH:2849-2867: impulse from the change of `player.velocity`, weights `(1, 0.6, 0.5)` WH:2857, gain `movement.json camera.inertia` 0.0042, `* 40.0` WH:2858, spring w 11.0 z 0.7 WH:2859, cap `camera.inertia_max` 0.03 m; applied to `_rig.position`, scaled by `hip_k` (zero when aimed) | Part of "lags behind" | keep, move literals to data | Impulse-based (proportional to dv, not dv/dt), so it sums the same at any frame rate. It is the only layer on `_rig`, every other layer is on `_vm`. |
| Strafe tilt | None on the gun. The camera rolls 1.5 degrees (`movement.json camera.strafe_roll_deg`, PL:2434), which tilts the whole view. Inertia shifts the gun sideways on a change of strafe speed only. | 6 to 8 degrees | build | Needs the player's lateral speed in camera space (`global_basis.inverse() * player.velocity`, the way WH:2856 does it), a spring, and `hip_k` so it is gone when aimed. A roll about the grip moves the sights off centre, so the ADS share must be near zero or the roll must be about the sight line (T-047, tests in section 6.5). |
| Walk bob | WH:2418-2427. Cadence from `PL.step_phase()` PL:2538 (distance based: `STRIDE` 2.1 m PL:30, `footsteps.sprint_stride_mult` 1.25, crouch 0.8 PL:889). Amount `_bob_amt = clamp(speed / 5.0, 0, 1.2)` WH:2420. Hip path: x `sin(ph) * 0.009`, y `-(1 - abs(sin ph)) * 0.011 + 0.005` WH:2426: a dip per footfall and a side sway per two steps (an arch traced back and forth, not a closed figure 8). Rotation WH:2427. Sprint: `* (1 + 0.9 * sprint_e)` on position plus extra rotation. `feel.bob_mult` exists (no row sets it). Aimed: a true figure 8 `walk8` WH:2440 (amp 0.028 * `sway` stat). | A figure-8 path that scales with speed; bigger and faster when sprinting | tune + extend | Scales with speed: yes. Bigger sprinting: yes (x1.9). Faster sprinting: yes, through the stride (about 2.1 steps/s walking, 2.6 sprinting at today's speeds). The hip path is not a figure 8. Every amplitude is a literal. The head bob in PL is a separate layer (§3). |
| Sprint pose | WH:2405-2414, WH:2466-2467. Data: `feel.sprint_pos` / `feel.sprint_rot` per class (default `[-0.03, -0.035, 0.02]` m, `[-18, 34, 16]` deg; pistol `[0, -0.05, 0.03]`, `[-38, 10, 8]`; launcher; ashlight and elmsfeuer rows). In at 4.5/s, out at the slower of 6.5/s and the weapon's sprint-out fraction (WH:2408), smoothstep. Reload on the run keeps `feel.sprint_reload_pose` 0.35 of it (T-083, WH:2413-2414). | Gun lowered and turned inward, easing in and out | keep (tune in data) | Lowered 3.5 cm and yawed 34 degrees inward for long guns. The out ramp is tied to the sprint-out so the gun is up exactly when it can fire (T-046): do not untie it. `_sprint_style` (WH:1767, WH:1906, `feel.sprint`) is read and never used. |
| Idle breathing | WH:2428-2431: position `sin(t*0.83)*0.0016`, `sin(t*1.61)*0.0022` m; rotation `sin(t*1.21)*0.004`, `sin(t*0.7)*0.005` rad; `idle_k = (1 - ads_e) * (1 - _bob_amt*0.7)` | Slow and small; stops while aiming unless the weapon is a sniper | keep + extend | Stops while aiming for every weapon. Aimed, a separate slow figure 8 runs for all guns (`idle8` WH:2439, amp 0.005 * the row's `sway`), largest on the snipers (sway 0.45, 0.6). The scoped Springfield hides the rig when aimed (`scoped()` WH:325, WH:2516) and the HUD scope picture reads no sway (`_sway_show` is used only in WH), so the sniper exception has nothing visible to drive today. Literals. |
| Jump | `on_jump` WH:2876-2880, called at PL:699, PL:715, PL:1575, PL:3021: impulse `(0, -0.03, 0.006)` m and `(-0.05, 0, -0.02)` rad, times `movement.json jump.takeoff_dip` 0.6, times `vm_spring * 2`, into the shot-kick spring | A lift when jumping | tune (sign) + extend (own spring) | Today the gun dips on take-off; the target says lift. Shares `_vk_p/_vk_r` with recoil, so its stiffness is the held weapon's `vm_spring` (9 to 32). |
| Landing | `on_landed(fall_speed)` WH:2884-2890, from `PL._on_landed` PL:869 (x0.4 on a safe landing): `k = clamp((fall - 2) / 8, 0, 1)`, impulse `(0, -0.045, 0.01)`, `(-0.09, 0, 0.03)` | A jolt when landing, bigger with fall speed | keep (tune), extend (own spring) | Scales with fall speed already. Also used as a generic jolt: slide start `on_landed(2.0)` PL:1882, mantle start `on_landed(3.5)` PL:1124, wall-run start `on_landed(1.5)` PL:1485. |
| Slide pose | No pose of its own: `_crouch_b` runs for `crouching or sliding` WH:2415, offset `(-0.012, -0.008, 0.008)` m and `(0, 0.02, 0.09)` rad WH:2468-2469, times `hip_k`; plus the 2.0 jolt at the start | Its own pose (keep if good) | extend | The slide is a crouch pose with 5 degrees of roll. The camera has its own slide tilt (PL:2444). |
| Dive pose | None (no dive yet) | Its own pose | build | Needs `player.diving` (or a `dive_k()` like `mantle_k()`) from §2's worker; put the name in the contract. |
| Mantle pose | `_feel_rig` WH:2864-2867: `PL.mantle_k()` PL:1359 drives `_rig` offset `(0.015, -0.07, 0.03)` m and rotation `(-0.35, 0, 0.25)` rad, times `hip_k`; ADS is refused while mantling (WH:772 `intent.mantle`), fire is buffered (PL:476) | Keep if good | keep | Literals. On `_rig`, so the arms follow. |
| Wall-run pose | None on the gun. The camera rolls `parkour.wallrun_roll_deg` 9 (PL:2442); the gun gets the 1.5 jolt at the start | Its own pose | build | The wall side is `PL._wr_n` (private); `PL.wallrunning` is public (PL:220). Contract: expose a signed `wallrun_side()`. |
| Ladder, zip line, horse reins (not in the order's table, exists) | `hands_mode` WH:100, `set_hands` WH:263, `hand_l` / `hand_r` WH:101-102, arms branch WH:2524-2542 (T-230); callers ladder_climb.gd:154, horse.gd:843, PL:1763, sherman_tank.gd:158 | Keep | keep | Both hands leave the gun and the gun is hidden. Any new off-hand state must yield to this mode. |
| Each layer tunable and switchable in the panel | Tunable in data today: sprint pose, reload pose, hip pose, kick (`vm_*`), `sway_mult`, `bob_mult`, `ads_sway_mult`, inertia gain and cap, take-off dip. Everything else is a literal. No per-layer switch; `steady` (WH:1766) turns all of sway, bob, breathing and kick off at once for the tools. | Per-layer value and switch | build | Section 3 gives the composition order and the one place (WH:2517-2519) where the switches belong. |

### §4 aiming

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| ADS time 0.2 s SMGs and pistols, 0.3 s rifles and MGs | `tick` WH:773-774: `ads_time = max(0.05, w.f("ads_time", 0.25) * PerkManager.stat("ads_time_mult"))`, `ads_t` ramps linearly; the pose uses `smoothstep(ads_t)` WH:2401; spread and FOV use the linear value (WH:338, WH:350). Data: `ads_time` on every base row and again on every upgraded row. Today: pistols 0.12 to 0.17, SMGs 0.17 to 0.18, rifles/bolt/assault 0.25 to 0.27, LMGs 0.38 to 0.40, snipers 0.40 and 0.55 (weapon table). Same code a second time in `bot_view_tick` WH:3154-3155. | 0.2 / 0.3 | tune, as the "Heavy" preset only | The targets slow 16 guns and speed up the 4 LMGs. T-046 chose today's numbers. Hawkeye Brandy already multiplies by 0.7 (`perks.json` hawkeye_brandy.effects.ads_time_mult), so "Hawkeye: faster ADS" exists. Classes the order does not name: shotgun, sniper, launcher, special, wonder (11 guns). Bots do not read `ads_time` (grep in `gravelight/bots`: none). |
| Cut sway and bob by about 80 % while aiming | Bob: `lerpf(1.0, 0.12, ads_e)` WH:2425 (88 % cut). Look sway: `lerpf(1.0, 0.3 * ads_sway, ads_e)` WH:2438 with the row's `sway` 0.15 to 0.6 (82 to 95 % cut). Breathing and inertia: 100 % (WH:2429, WH:2865). Kick: `feel.ads_kick` 0.5 WH:2774. Head bob: `camera.bob_ads_mult` 0.25 (PL). | About 80 % | keep (tune) | Already at or past the target; the 0.12 and 0.3 are literals. |
| Iron sights exactly at screen centre on every weapon | `_compute_ads_pose` WH:2016-2025 puts `SightPoint` on the centre ray at `eye_relief` (model meta, else `feel.eye_relief`) and turns the gun so `FrontSight` is on the same ray (T-047). Markers: WM sight helpers WM:734-825, WG:303-317 with `model_fit.json` `sight_rear` / `sight_front` (T-182). Aimed, the rig rides the shaken eye (WH:2699). | Exact, on every weapon | keep | No hand-tuned ADS offsets exist; do not add any. |
| `ads_check` at FOV 65, 80 and 110 and with the new viewmodel pass | `gravelight/tools_src/ads_check.gd`: `BASE_FOV` 80.0 is a constant (line 30); camera FOV = `BASE_FOV * fov_mult()` (line 292); markers within `--tol` 1.5 px at 1280x720 (rendered: `unproject_position`; headless: `WH.project_offset_px` WH:2065), sight geometry within `--geo-tol` 2 px (`SightPicture.measure`). All 62 ids plus every bench sights x stock build. `test_ads_alignment.test_fov_and_compression_keep_the_sight_line` already runs 65/80/110 x compress 1.0/0.25/0.1 for five guns. | Three FOVs, all weapons, the viewmodel pass | extend | Section 6.3 says exactly what to change. By construction the result is FOV-independent while the rig scales about the eye; a real second camera breaks that guarantee unless it is coaxial with the world camera. |

### §4 recoil

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Each shot kicks the gun back, up and a little sideways at random; springs pull it home | `_shot_feedback` WH:2752-2768 calls `_vm_kick(1.0)` WH:2772-2781: velocity impulse `amp = vm_spring * 1.15 * ads_k`; position `(rand(+-0.15) * vm_back, vm_back * vm_lift, vm_back)`; rotation `(vm_climb, rand(+-0.4) * vm_roll, rand(+-1.0) * vm_roll)`; spring `vm_spring` / `vm_damp` WH:2450-2462 (rotation at 0.9 x the stiffness). | As described | keep | The side jitter fractions (0.15, 0.4, 1.0), the 1.15 and the 0.9 are literals. |
| Every weapon gets its own profile in data: kick back, rise, side jitter, roll, stiffness, damping, recovery time | `feel_for` WH:2647-2666 resolves `feel.classes.default` < class < base row `feel` < upgraded row `feel` < attachment `feel`. Keys: `vm_back`, `vm_lift`, `vm_climb`, `vm_roll`, `vm_spring`, `vm_damp`, `ads_kick`. 14 rows override at least one `vm_*` key (m1_carbine, thompson, bar, ppsh41, mg42, sawed_off, fg42, bren, ptrs41, ashlight, totenglocke, elmsfeuer, lodestone, undertow); 17 run on their class values only (m1911, walther_p38, webley, luger_p08, kar98k, m1_garand, gewehr43, mp40, stg44, trench_gun, m1919, type100, mosin_nagant, sten, springfield, panzerschreck, flamethrower). | All 31 | tune (data entry for 17 rows) + extend (side jitter and recovery time as keys) | No key for side jitter or recovery time: recovery is implied by stiffness and damping. Cached in `_feel` at `_rebuild_gun` (WH:1902), see 6.1. |
| Aim recoil pattern (the aim itself moves; exists) | `_apply_recoil_pattern` WH:2817-2831 -> `PL.apply_recoil_pattern` PL:2498. Data `wj recoil.classes` (12 classes) and `recoil.weapons` (14 guns: thompson, mp40, ppsh41, type100, fg42, mosin_nagant, bren, sten, mg42, m1919, bar, m1_carbine, trench_gun, sawed_off); keys `v`, `v_growth`, `v_max_mult`, `h`, `h_swing`, `h_freq`, `keep`, `recover`, `recover_delay`, `reset`, `punch`, `crouch_mult`, `bloom*`. No weapon row has its own `recoil` block. | (§3: aim must not drift after a burst) | keep | `keep` 0.15 to 0.5 of each burst stays in the aim on purpose (T-046), which is against §3's "must not drift". That is §3's call; the "Classic" preset must keep it. `test_recoil_climb_is_deterministic_and_recovers` pins the pattern. |
| Camera recoil separate from gun recoil | Three channels: aim pattern (above); camera punch `PL.kick_camera` PL:2482, called at WH:2759 with keep 0.0 so it springs fully back (`feel.cam_pitch`, `cam_yaw`, `cam_recover`, `shake`, `fov_punch`, times `recoil.punch`); viewmodel kick. | Separate | keep | `feel.cam_keep` is in the data for every class and read nowhere (grep): dead key. |
| Wonder weapons keep their character | Their kicks call `holder._vm_kick(strength)` directly: totenglocke.gd:387 (0.6), :521 (4.5 or 2.4), :617 (1.4); lodestone.gd:363 (1.8), :412 (3.2), :460 (4.0); undertow.gd:274 (2.6); Ashlight and Elmsfeuer go through `_shot_feedback` (projectile path WH:914). | Keep | keep | If `_vm_kick` changes its signature or its meaning of `strength`, seven outside call sites change with it. Keep the function and its scale. |

### §4 wall check

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Pull the gun back and tilt it up against a wall | `_tick_wall_pull` WH:2735-2747: one ray from the eye along the view, `WALL_PULL_REACH` 0.85 m to `WALL_PULL_FULL` 0.4 m (WH:1794-1795), mask 1 (world only), ramp 4.0/s + smoothstep. Pose WH:2513-2515: position `(-0.01, -0.025, 0.06)` m, rotation `(0.22, 0.12, 0.08)` rad times `feel.wall_rot` (panzerschreck 0.3), hip only; aimed it only draws back 0.35 x along the sight line. | As described | keep (tune) | Exists and keeps the sights (test_ads_alignment:115). Literals. |
| ... or against a teammate | The ray's mask is 1: players (layer 2, `PL.LAYER_PLAYER` PL:21), doors (layer 9), barricades (layer 6) and zombies are not seen | Wall or teammate | extend | Add the player layer (exclude self, WH:2741 already does) and the door layer. One ray per frame per local player. |
| No firing through walls from a pulled-back gun | Hitscan: `_fire` WH:921-926 traces from `cam.global_position` with `MASK_SHOT` WH:13, so it starts at the eye whatever the gun does. Tracers and muzzle effects start at `_muzzle_world()` WH:2728, which is clamped out of walls by `_vm_world` WH:2712-2724. Projectiles: `p.global_position = cam.global_position + dir * 0.7` WH:1041 (rockets, Ashlight, Elmsfeuer) and WH:1150 (rifle grenade), no ray to that point; the projectile's own sweep starts there (projectile.gd:52-56). Grenade 0.6 m ahead WH:1609, gramophone 0.7 m WH:727. | No shot through a wall | extend (projectile spawn) | By reading: with the capsule radius 0.35 the eye can stand 0.35 m from a wall, so the 0.7 m spawn point is behind a wall up to 0.35 m thick. Fix at the spawn point (ray eye -> spawn, pull back as `_vm_world` does). Not reproduced in a run. |

### §4 off-hand

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Inverse kinematics on the left arm | `_solve_elbow` WH:2359-2367 (analytic two-bone, pole vector), `_pose_arm` WH:2384-2393, called for the left arm at WH:2596 with `SHOULDER_L` `(-0.27, -0.48, 0.1)` WH:1736, `UPPER_ARM` = `FOREARM` = 0.34 WH:1737-1738, pole `(side*0.8, -1, 0.3)` WH:2388 | IK | keep | It is hand-placed analytic IK on separate meshes, not a skeleton (section 4). |
| Holds the foregrip by default, per weapon grip point | WH:2581-2591: `lh = gun_xf * Transform3D(_lh_basis(), LeftHand.position)`; follows the pump (WH:2586-2588). Marker from `WM.lhand` WM:868 per gun, overridden by `model_fit.json` `left_hand` / `lh_axis` / `lh_radius` (WG:318-320). Hand mesh by radius and pose (`_hand_mesh` WH:2003, `Arms.hand`). | Per weapon grip point | keep | All 31 have one (weapon table). The orientation is one of two fixed bases (`_lh_basis` WH:2351: along the barrel or upright), there is no per-weapon rotation. |
| Lets go to do things in the world | The left hand already leaves the gun for: reloads (`lh_override` from `_animate_reload` WH:2944), the grenade cook and throw (`_throw_hand` WH:1699, T-288), melee (fixed pose WH:2594-2595), ladders / zip / reins (both hands). Nothing for interactions. | Reach, grab, gesture | build | Build an off-hand state with a priority order (section 4.4). Blend in and out on a spring; today's switches between sources are hard cuts except the throw. |
| Buy a wall weapon (reach to the chalk outline) | `WallBuy` wall_buy.gd:92 `interact`; chalk model built at wall_buy.gd:140-145 (`WM.build_chalk`), the real gun mounted at :169. Emits `GLBus.weapon_acquired(pid, id, &"wall")` :106/:115, `ammo_bought` :102/:111, `purchase_made` (economy.gd:130). | Reach to the outline | build | Target point: the interactable's `global_position` (the board); the chalk model is an unnamed child. Hold is `player.json interact_hold_seconds` 0.35 s. |
| Clear a door or debris (push) | `BuyDoor` door.gd:130 `interact` -> `open` -> `GLBus.door_opened(door_id, by_player)` door.gd:143 | Push | build | One class for doors and debris. |
| Use a perk machine (take the bottle) | `PerkMachine` perk_machine.gd:140 `interact`, `hold_changed` :120; `_drinking` beat (`drink_seconds`), the bottle drops into the hatch (:986); `GLBus.perk_bought` from perk_manager.gd:277 | Take the bottle | build | There is already a third-person drink beat; the first-person hand has to agree with it in time. |
| Hit the Crucible lever | `Crucible` crucible.gd:407 `interact` -> `_forge` -> `GLBus.crucible_started(pid, id)` :444; taking the gun back `_take` -> `weapon_upgraded` :509. The Crucible has no lever node: "lever" in crucible.gd refers to Map 0's cellar power lever (`PowerSwitch._lever` power_switch.gd:20, :52-59). | Hit the lever | build | Open question 8.5: reach to the Crucible's mouth, or is the power lever meant. While the gun is in the Crucible the holder may hold nothing (`remove_current` WH:197, empty-hands branch WH:1873-1881): the off-hand needs a pose for empty hands too. |
| Revive (reach to the teammate) | `RevivePoint` revive_point.gd:43 `hold_time` (`player.json revive_seconds` x perk x Muster), `hold_changed` :48 (tells the host who revives), `interact` :58; `GLBus.player_revived(player, by_player)` (PL:2793, net_match.gd:774) | Reach to the teammate | build | A long hold: the hand needs a held pose, not a tap. Target: `owner_player.global_position`. |
| Pick up a part | `BuildablePart` buildable_part.gd:142 -> `GLBus.item_picked_up(part_id, pid)` :146; also `QuestPickup` quest_pickup.gd:54, `QuestManager` quest_manager.gd:310 | Pick up | build | |
| Stays free with the M1911 fired one-handed | Two-handed today: WM:1037 `lhand(Vector3(-0.006, -0.056, 0.05), "y", 0.03)`; the GLB M1911 has no `left_hand` in model_fit and inherits it (WG:318-319). Same cup grip on walther_p38 (WM:1094), luger_p08 (WM:1147), webley (WM:1199), ashlight (WM:1855). | Free hand with the M1911 | build | A data flag per weapon (for example `feel.one_handed`) plus a rest pose for the free arm. The reload still needs the left hand (`"pistol"` choreography WH:2949-3006) and so does the grenade. The M1911 kit's stock option changes the hold (M1911KitModels); check it. |
| Stays free during the body shield (§6) | `carry_limited` / `carry_allows` WH:217-235 (Ballast v2: only the pistol class fires, WH:770, WH:778-783) is an existing "pistol only" switch | Free | build (§6 owns the state, §4 owns the arm) | Reuse `set_carry_limit` for "pistol only" instead of a second mechanism. |
| The interaction's timing and prompt do not change | Timing and prompt live in `PL._update_interaction` PL:2165-2205 and each Interactable's `get_prompt` / `hold_time` / `can_interact`; completion in `PL.use_interactable` PL:2210 (a client sends `Net.session.request_interact`, the host runs `interact`). State a presentational hand can read without touching any of it: `PL.interact_target` PL:93, `PL.interact_progress` PL:94 (0..1 while held), `PL.prompt_text` PL:95, `Interactable.hold_changed(player, active)` interactable.gd:80 (called from `PL._set_hold_node` PL:2218). | Presentation over the existing system | keep the system; build the reader | The GLBus signals fire where `interact()` runs, which online is the host with the buyer's puppet, and none carries a world position. Drive the hand from the local hold state (`interact_target` + `interact_progress`), which exists on the buyer's own machine, and use the bus only as a "done" cue where it is known to reach the client. Whether each signal is mirrored to clients was not traced (open question 8.6). |

### §4 wristwatch

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Period-correct watch on the left wrist, no brand | None in first person (grep `watch`: only Peg's third-person body, remote_body.gd:8, :402, and mocap notes). The left forearm is `_forearm_l` WH:1787 / WH:1832, a MeshInstance3D under `_rig` whose origin is the wrist and +Y runs up the forearm (WM:2415), posed at WH:2391. Per-survivor forearm meshes replace it (`_apply_arms` WH:1985-1999, `Arms.forearm`). | A watch | build | Attach as a child of `_forearm_l` (it then follows every pose, including ladders). Put it on `VM_LAYER` (`_set_vm_layer` WH:2327) or the muzzle flash lights it and the tank / jet cameras draw it. The forearm's roll about its own axis comes from `WM._seg_xf` WM:2078 (a cross product with FORWARD), not from the hand, so the face's direction needs its own roll solve. Cuff radii differ per survivor (procedural: glove cuff r 0.0205 to 0.025 over y 0 to 0.05, sleeve cuff torus at y 0.05). Asset: ours, generated like the arms (`tools_src/blender/arms/make_arms.py`), with SOURCE.txt + LICENSE.txt. |
| Shows the time, and the current round on a ring or sub-dial | Round: `RoundManager.current_round` (round_manager.gd:10), signal `GLBus.round_started`. Time: `DayCycle.hour` (day_cycle.gd:38) on maps with a day cycle; otherwise nothing in-world. | Time + round | build | Decide which time (the map's hour, or the system clock). Hands are two small nodes rotated per frame; no texture updates needed. |
| Visible when the off-hand comes up | n/a | Visible | build | Follows from the forearm attachment; check it against every survivor's sleeve (Peg's knitted wrist, Vendelin's brass hands). |
| A "check watch" key raises it | No action. Keys taken (input_defaults.json): W A S D Space C Shift X Q E Z G V B I R F T N H Y U J Tab Alt CapsLock Ctrl Esc backtick 1 2 3 F6, the middle mouse button; pad: every face button, both shoulders, both sticks, all four D-pad directions, Back, Start. | A key | build | Free on the keyboard: K, L, M, O, P and F1 to F5 (F1 is wanted for the panel). On the pad it has to be a chord (WORKER_RULES). It is an off-hand state like the others (lowest priority, cancelled by fire, ADS, reload, melee). |

### §5 casings

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Pooled physics casings | `CasingPool` (CP, T-095), owned by `Effects` (FX:135-138), reached through `GunFx.eject` gun_fx.gd:42 -> `Effects.casing` FX:910 -> `CP.eject` CP:92. One MultiMesh per case kind, `per_kind` 16 instances (vfx.json `casings.per_kind`), preallocated, ring index per kind (CP:102-103). Not RigidBody3D, not particles: a kinematic arc in `CP._process` CP:115-164 (gravity 9.8, drag 0.6/s, spin, one bounce off a floor height found by one ray 3.5 m down at ejection CP:176-181, then it lies flat). `test_vfx.test_pools_never_grow_after_500_shots` pins "no node added". | Pooled physics casings | extend | Pooled: yes. Physics: one horizontal plane per casing. It never hits a wall, a stair or a ledge: a casing thrown over the quay's or the wing's edge stops in the air at the height of the floor under the ejection port. The order's ledge and wing scenes will show this. Extending the arc with a short ray per airborne casing keeps the pool and the web cost; 64 RigidBody3Ds are the alternative. |
| Sized per round: 9mm, .45, .30 Carbine, .30-06, 7.92mm, 7.62 Soviet, .303, 12 gauge | Per-weapon model map: `data/gravelight/weapons/models.json` `extras.cartridges.casing_for` (24 ids) -> a node of `assets/third_party/opengameart/pichuliru-cartridges/model.glb` (CC-BY, 15 modern cartridges). In use: `45_ACP` (m1911, thompson), `9x19mm` (walther_p38, luger_p08, mp40, type100, ppsh41, sten), `7_62x54mmR` (kar98k, gewehr43, mg42, fg42, mosin_nagant), `7_62x51mm` (m1_garand, bar, m1919, springfield, bren), `7_62x39mm` (stg44, m1_carbine), `12_Gauge` (trench_gun, sawed_off), `50_BMG` (ptrs41), `44_Magnum` (webley, never thrown: `feel.casing` none). Fallback by `feel.casing` kind: pistol / rifle / shell / none (vfx.json `casings.kind_default`). `node_for` CP:73. | Eight families, every weapon mapped in data | tune + extend | The map exists and is data. The meshes are "nearest-shape stand-ins from a modern cartridge set" (models.json note): there is no 7.92x57, .30-06, .303, .30 Carbine or 7.62x25 mesh. To size per family: a family table (length, diameter, base mesh) and a per-kind scale, or eight meshes of our own. The ppsh41 throws 9x19 today; the order's "7.62 Soviet" covers two real sizes (the PPSh's pistol round and the Mosin's rifle round). Proposed families per weapon are in the weapon table. |
| Random eject speed and spin | Speed: `_eject_casing` WH:2165-2181: right 1.6 to 2.6, up 1.3 to 2.2, back -0.2 to 0.5 m/s in the gun's frame, plus the player's velocity; from the model's `port` meta (per gun, WM / model_fit) through `_vm_world` (true world position, pulled out of walls). Spin: CP:109, +-18 / +-6 / +-25 rad/s. | Random | keep (move the ranges to data) | Literals in two files. |
| They bounce and settle | One bounce if the fall speed is over 0.8 m/s (`bounce` 0.3 restitution, horizontal x0.45, spin halved), else it stops and its axis drops into the floor plane (CP:144-160) | Bounce and settle | tune / extend | One bounce, no roll. |
| Up to 64 at once (fewer on the web profile), fading after about 10 s | 16 per kind, no global cap (15 kinds allocated, 7 ever thrown: 112 slots in play); `life` 2.4 s (vfx.json), scaled to zero over the last 0.3 s (CP:163). Quality: `vfx.json quality.<level>.casings` is 0.5 on low (every other eject dropped, CP:97-100) and 1.0 on medium and high. The web profile (`GLSettings.is_compat`, `WebProfile`) does not touch casings. | 64, fewer on web, about 10 s | tune + extend | At 10 s the per-kind ring of 16 is the cap: the MG42 (20 shots/s) reuses a slot after 0.8 s, mid-air. Needs one cap across kinds (oldest first), a web value, and `per_kind` sized to it. `CP.setup` copies the numbers once (CP:31-38): not live (6.1). |
| The tink matches the surface (the same surface table as footsteps) | One key, `casing_tink` (audio.json: 3 files, -10 dB, max_voices 4, attenuation quiet), played 3D at -14 dB on the first bounce only, at most one per 0.05 s (`tink_min_gap`) (CP:167-173). The floor ray's collider is thrown away (CP:179-181 keeps y only). | Per surface | extend | Keep the collider and classify it. Three tables exist: `PL._classify_floor` PL:1840 (constants PL:38-43; snow, wood, stone, metal, hay), `anim.json footsteps.surfaces` (zombies; metal, wood, snow, water), `FX.surface_of` FX:1149 + `vfx.json surfaces` (impacts; wood, plaster, stone, snow, earth, metal, glass, hay, cloth). Only the last is data-driven and static. A 12 gauge hull needs its own sound. |
| Garand en-bloc PING on the last round | `_after_shot_anim` WH:2157-2162: when `_reload_kind == "enbloc"` and `w.mag == 0`, the `Mag` part (the clip) is copied as falling debris with velocity `(0.6, 2.4, 0.3)` and hidden, and `reload_clip_ping` plays 2D at 0 dB (audio.json: 3 files, -4 dB). The clip stays hidden until the reload ends (WH:1962, WH:2128, WH:2136). Also the Crucible Garand. | The ping | keep | Only the shooter hears it: the only other user of the key is a lamp knock (decor_target.gd:55), and casings and ping run on the local viewmodel only. The clip debris lives 2.0 s (WH:2195) on the per-frame Euler path and is a node copy, not pooled. `last_round_click` (WH:899-900) plays on the same shot. |
| Bolt-actions eject on the bolt cycle, not on the shot | `_after_shot_anim` WH:2149-2150 starts a cycle of `clamp(60 / rpm * 0.9, 0.35, 1.1)` s (kar98k 1.08 s; mosin_nagant and springfield 1.1 s); `_animate_cycle` WH:2905-2913 ejects once at 45 % of it (0.49 s after the shot, at the bolt's rearmost point; handle up 5 to 25 %, bolt back 25 to 45 %). The pump ejects at 40 % of `clamp(60 / rpm * 0.8, 0.3, 0.8)` (WH:2152, WH:2922-2924). The break-actions eject two on the reload (WH:3079-3082; the Webley none). Everything else ejects on the shot (WH:2155-2156). | On the cycle | keep | Three rough edges, by reading: the `bolt_cycle` sound is on a fixed 0.25 s timer (WH:967), not on the cycle; a swap during the cycle resets `_cycle_t` (WH:1867) and the case never leaves; after an empty pump reload `_start_cycle(0.55)` (WH:2134) racks the gun and ejects a shell although the chamber was empty. The weapon rows' `bolt_time` (kar98k 1.2, mosin_nagant 1.3, springfield 1.33) is read by no script. |

### §5 movement sound

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Footsteps that match the surface (check every surface) | `PL._footstep` PL:1800-1808: a ray 0.9 m down (world + doors), `_floor_surface` PL:1814 -> `_classify_floor` PL:1840 (a `surface` meta on the collider or its parent, AnimatableBody3D = metal, name hints in constants PL:38-43), plays `footstep_<surface>` 2D. Keys in audio.json: `footstep_snow`, `_wood`, `_stone`, `_metal`, `_hay` (5 files each, -12 dB, max_voices 3). Volume by gait from `movement.json footsteps` (walk 0, sprint +4, crouch -6, prone -9 dB). Step cadence PL:752-758. | Every surface | extend | Gaps, by reading: no key for earth, plaster, glass, cloth, water or sand, and a meta outside the five gives a silent step (the string is used as is, PL:1808; a missing key is silent). Any collider named `ground*` under open sky is "snow" on every map (PL:1829), and every other unnamed floor is "stone" outside Map 0 (PL:1861). The hints are constants, not data. Teammates' and bots' steps are played by RemoteBody, zombies' by `anim.json`. |
| Gear rattle while moving | None (no key, no call) | Rattle | build | Tie it to the step event (PL:758) as a quiet one-shot, not a loop, so it is an event under the mix rule. |
| Cloth sounds on sprint start / stop and when aiming | None. `weapon_raise` plays on a swap only (WH:889, WH:3150). | Cloth | build | Edges to hook: sprint from `intent.sprinting` WH:762-763 (or in PL), ADS from `want_ads` WH:772 (needs a previous-frame flag). `bot_view_tick` WH:3153 has its own ADS line. |
| Thud and grunt on the dive | None; the nearest are `player_hurt` and `player_breath_hurt` | Thud + grunt | build | Belongs with §2's dive landing in PL; §5 supplies the keys. Per-survivor voices exist for VO, not for efforts. |

### §5 audio budget

| Item | Exists today | Target | Verdict | Notes and risks |
|---|---|---|---|---|
| Stay in the audio budget and the loudness target from UPDATE 10 | Voices: audio.json `pool_3d` 48, `pool_2d` 24 (AD:64, AD:69); per key `max_voices` (default 6), the oldest voice of the key is stolen (`_claim` AD:266-291); with the pool full the player at the cursor is taken. Loudness (docs/AUDIO_MIX.md, T-162): every ambience bed at least 8 dB under a footstep (footsteps measure -33.0 LUFS, the loudest 400 ms of the `footstep_*` keys) and the VO (-17.3 LUFS) at least 6 dB over every bed; tool `gravelight/tools_src/amb_loudness.py [--apply]`; `test_audio_mix` pins the data. One-shots are events and outside the rule. | Stay inside | keep | The footsteps are the reference level: change their files or dB and every map's bed trim has to be re-measured. New keys must be one-shots with `max_voices` 2 to 4 and the `quiet` attenuation, as `casing_tink` is. 64 casings do not mean 64 tinks: first bounce only, one per 0.05 s, 4 voices. The local player's own sounds use the 24-voice 2D pool (fire up to 6 per key, reload cues, hit markers, footsteps). |

## 2. Weapon table

`wj` has **31** ids under `weapons` and 31 under `upgraded` (30 named `<id>_up`, plus `undertow_maelstrom`). All 31
are guns a player can hold. Not conventional guns: `panzerschreck` (class launcher, a projectile), `flamethrower`
(class special, a stream), and the five wonder weapons `ashlight`, `totenglocke`, `elmsfeuer`, `lodestone`,
`undertow` (class wonder; the last three have their own fire logic: `bell`, `gravity`, `harpoon` blocks). Melee
(`trench_knife`, `etool`, `coal_shovel`), `lethal.frag` and `tactical.gramophone` are separate tables.

Every row has the keys `ads_time`, `sway`, `feel` (test_ads_alignment:82 requires `eye_relief` and `ads_zoom` in each
row's `feel`). Targets: 0.2 s for the pistol and smg classes, 0.3 s for rifle, bolt, assault and lmg; the other
classes are not named by the order. The off-hand marker and both sight markers exist on all 31
(`test_every_gun_model_has_sight_markers`, `test_every_glb_gun_builds_with_the_contract`); the column gives the
marker's place in the gun's frame (origin at the firing grip, barrel along -Z), its axis (`z` = hand under a
handguard along the barrel, `y` = hand round an upright grip or magazine) and the gripped radius. The six procedural
guns are luger_p08, m1919, ptrs41, panzerschreck, flamethrower and undertow.

| id | name | class | mode | ads_time today -> target | sway | row feel keys | wonder | reload kind (bolt / en-bloc) | cartridge family (S5) / today: feel.casing, casing_for node | off-hand grip marker LeftHand (pos m, axis, radius; source) | sights | model |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| m1911 | M1911 | pistol | semi | 0.15 -> 0.2 (+0.05) | 0.2 | eye_relief, ads_zoom | no | pistol; - | .45 / pistol, 45_ACP | -0.006,-0.056,0.05, y, 0.03; weapon_models _w_m1911 | SightPoint+FrontSight | GLB third_party/opengameart/tt-m1911/model.glb |
| walther_p38 | Walther P38 | pistol | semi | 0.15 -> 0.2 (+0.05) | 0.2 | eye_relief, ads_zoom | no | pistol; - | 9mm / pistol, 9x19mm | -0.006,-0.056,0.049, y, 0.03; weapon_models _w_walther_p38 | SightPoint+FrontSight | GLB third_party/opengameart/tt-walther-p38/model.glb |
| webley | Webley Mk VI | pistol | semi | 0.17 -> 0.2 (+0.03) | 0.25 | eye_relief, ads_zoom, casing | no | break; - | propose .455 revolver: none on the shot (today none); optional 6 on the break-open reload / none, 44_Magnum | -0.006,-0.05,0.058, y, 0.03; weapon_models _w_webley | SightPoint+FrontSight | GLB third_party/opengameart/tt-webley-mkiv/model.glb |
| luger_p08 | Luger P08 | pistol | semi | 0.12 -> 0.2 (+0.08) | 0.15 | eye_relief, ads_zoom | no | pistol; - | 9mm / pistol, 9x19mm | -0.006,-0.052,0.049, y, 0.03; weapon_models _w_luger_p08 | SightPoint+FrontSight | procedural (weapon_models.gd _w_luger_p08) |
| kar98k | Kar98k | bolt | bolt | 0.25 -> 0.3 (+0.05) | 0.35 | eye_relief, ads_zoom | no | bolt; bolt-action | 7.92mm / rifle, 7_62x54mmR | 0,-0.01,-0.32, z, 0.026; model_fit | SightPoint+FrontSight | GLB third_party/sketchfab/kar98k-dsamuta/model.glb |
| m1_garand | M1 Garand | rifle | semi | 0.25 -> 0.3 (+0.05) | 0.3 | eye_relief, ads_zoom | no | enbloc; en-bloc | .30-06 + en-bloc clip / rifle, 7_62x51mm | 0,0.002,-0.26, z, 0.027; model_fit | SightPoint+FrontSight | GLB third_party/sketchfab/m1-garand-sky-hunter/model.glb |
| gewehr43 | Gewehr 43 | rifle | semi | 0.25 -> 0.3 (+0.05) | 0.3 | eye_relief, ads_zoom | no | mag; - | 7.92mm / rifle, 7_62x54mmR | 0,0.01,-0.25, z, 0.026; weapon_models _w_gewehr43 | SightPoint+FrontSight | GLB third_party/opengameart/tt-gewehr-43/model.glb |
| m1_carbine | M1 Carbine | rifle | semi | 0.25 -> 0.3 (+0.05) | 0.22 | cam_pitch, vm_back, vm_climb, shake, fov_punch, casing, eye_relief, ads_zoom | no | mag; - | .30 Carbine / pistol, 7_62x39mm | 0,0.0,-0.2, z, 0.024; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-m1-carbine/model.glb |
| mp40 | MP40 | smg | auto | 0.18 -> 0.2 (+0.02) | 0.25 | eye_relief, ads_zoom | no | mag; - | 9mm / pistol, 9x19mm | 0,-0.02,-0.225, y, 0.022; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-mp40/model.glb |
| thompson | Thompson M1A1 | smg | auto | 0.18 -> 0.2 (+0.02) | 0.3 | hip, hip_rot, cam_pitch, cam_yaw, cam_keep, cam_recover, vm_spring, vm_back, vm_climb, vm_roll, shake, fov_punch, fire_db, eye_relief, ads_zoom | no | mag; - | .45 / pistol, 45_ACP | 0,-0.05,-0.2, y, 0.02; model_fit | SightPoint+FrontSight | GLB third_party/sketchfab/thompson-artem-goyko/model.glb |
| stg44 | STG-44 | assault | auto | 0.25 -> 0.3 (+0.05) | 0.28 | eye_relief, ads_zoom | no | mag; - | 7.92mm short / rifle, 7_62x39mm | 0,-0.01,-0.15, z, 0.03; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-stg44/model.glb |
| trench_gun | Trench Gun | shotgun | pump | 0.25 -> class not named; keep | 0.25 | eye_relief, ads_zoom | no | shell; pump | 12 gauge / shell, 12_Gauge | 0,-0.01,-0.14, z, 0.024; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-m1897-trench-gun/model.glb |
| bar | BAR | lmg | auto | 0.40 -> 0.3 (-0.10) | 0.4 | cam_pitch, cam_yaw, vm_back, vm_climb, smoke, eye_relief, ads_zoom | no | mag; - | .30-06 / rifle, 7_62x51mm | 0,0.0,-0.09, z, 0.03; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-bar-m1918/model.glb |
| ppsh41 | PPSh-41 | smg | auto | 0.18 -> 0.2 (+0.02) | 0.35 | cam_pitch, cam_yaw, vm_spring, vm_back, eye_relief, ads_zoom | no | drum; - | 7.62 Soviet (pistol size, 7.62x25) / pistol, 9x19mm | 0,0.03,-0.2, z, 0.024; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-ppsh41/model.glb |
| mg42 | MG42 | lmg | auto | 0.40 -> 0.3 (-0.10) | 0.55 | cam_pitch, cam_yaw, cam_keep, vm_spring, vm_back, shake, eye_relief, ads_zoom | no | belt; - | 7.92mm / rifle, 7_62x54mmR | 0,0.02,-0.36, z, 0.03; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-mg42/model.glb |
| m1919 | Browning M1919 | lmg | auto | 0.40 -> 0.3 (-0.10) | 0.5 | cam_pitch, cam_yaw, eye_relief, ads_zoom | no | belt; - | .30-06 / rifle, 7_62x51mm | 0,0.035,-0.3, z, 0.026; weapon_models _w_m1919 | SightPoint+FrontSight | procedural (weapon_models.gd _w_m1919) |
| sawed_off | Double-Barrel Sawed-Off | shotgun | semi | 0.20 -> class not named; keep | 0.3 | cam_pitch, cam_yaw, vm_back, vm_climb, shake, fov_punch, smoke_k, eye_relief, ads_zoom | no | break; - | 12 gauge (2 on the break-open reload, as today) / shell, 12_Gauge | 0,0,-0.12, z, 0.026; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-double-barrel/model.glb |
| type100 | Type 100 | smg | auto | 0.18 -> 0.2 (+0.02) | 0.22 | eye_relief, ads_zoom | no | mag; - | not named: propose 9mm size (8mm Nambu) / pistol, 9x19mm | 0,0.012,-0.235, z, 0.017; model_fit | SightPoint+FrontSight | GLB ours/weapons/type100/model.glb |
| fg42 | FG 42 | assault | auto | 0.27 -> 0.3 (+0.03) | 0.3 | cam_pitch, cam_yaw, vm_back, vm_climb, eye_relief, ads_zoom | no | mag; - | 7.92mm / rifle, 7_62x54mmR | 0,0.01,-0.2, z, 0.024; weapon_models _w_fg42 | SightPoint+FrontSight | GLB third_party/opengameart/tt-fg42/model.glb |
| mosin_nagant | Mosin-Nagant M91/30 | bolt | bolt | 0.27 -> 0.3 (+0.03) | 0.38 | eye_relief, ads_zoom | no | bolt; bolt-action | 7.62 Soviet (rifle size, 7.62x54R) / rifle, 7_62x54mmR | 0,0.002,-0.36, z, 0.026; weapon_models _w_mosin_nagant | SightPoint+FrontSight | GLB third_party/opengameart/tt-mosin-nagant/model.glb |
| bren | Bren Mk II | lmg | auto | 0.38 -> 0.3 (-0.08) | 0.38 | cam_pitch, cam_yaw, vm_back, vm_climb, smoke, eye_relief, ads_zoom | no | mag; - | .303 / rifle, 7_62x51mm | 0,-0.012,-0.32, z, 0.026; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-bren/model.glb |
| sten | Sten Mk II | smg | auto | 0.17 -> 0.2 (+0.03) | 0.28 | eye_relief, ads_zoom | no | mag; - | 9mm / pistol, 9x19mm | 0,0.0,-0.32, z, 0.018; model_fit | SightPoint+FrontSight | GLB third_party/opengameart/tt-sten/model.glb |
| ptrs41 | PTRS-41 | sniper | semi | 0.55 -> class not named; keep | 0.6 | hip, cam_pitch, cam_yaw, cam_recover, vm_back, vm_climb, vm_spring, shake, fov_punch, flash_light, smoke_k, eye_relief, ads_zoom | no | mag; - | not named: propose own large case (14.5mm; today 50_BMG) / rifle, 50_BMG | 0,0.035,-0.36, z, 0.022; weapon_models _w_ptrs41 | SightPoint+FrontSight | procedural (weapon_models.gd _w_ptrs41) |
| springfield | Springfield M1903 | sniper | bolt | 0.40 -> class not named; keep | 0.45 | cam_pitch, eye_relief, ads_zoom | no | bolt; bolt-action | .30-06 / rifle, 7_62x51mm | 0,0.002,-0.31, z, 0.026; weapon_models _w_springfield | scope (HUD picture) + markers | GLB third_party/opengameart/tt-springfield-m1903/model.glb |
| panzerschreck | Panzerschreck | launcher | semi | 0.50 -> class not named; keep | 0.45 | hip, hip_rot, reload_pos, wall_rot, eye_relief, ads_zoom | no | rocket; - | none (rocket) / none, - | 0,-0.017,-0.45, y, 0.017; weapon_models _w_panzerschreck | SightPoint+FrontSight | procedural (weapon_models.gd _w_panzerschreck) |
| flamethrower | M2 Flamethrower | special | auto | 0.30 -> class not named; keep | 0.3 | hip, hip_rot, sway_mult, eye_relief, ads_zoom | no (special) | fuel; - | none (fuel) / none, - | 0,-0.027,-0.32, y, 0.017; weapon_models _w_flamethrower | SightPoint+FrontSight | procedural (weapon_models.gd _w_flamethrower) |
| ashlight | Ashlight | wonder | semi | 0.20 -> class not named; keep | 0.15 | hip, hip_rot, sprint_pos, sprint_rot, cam_pitch, vm_spring, vm_climb, eye_relief, ads_zoom | yes | capsule; - | none/energy / none, - | -0.006,-0.042,0.052, y, 0.03; model_fit | SightPoint+FrontSight | GLB ours/wonder/ashlight/model.glb |
| totenglocke | Totenglocke | wonder | crank | 0.30 -> class not named; keep | 0.2 | hip, hip_rot, reload_tilt, cam_pitch, cam_recover, shake, fov_punch, vm_back, vm_climb, vm_spring, eye_relief, ads_zoom | yes | bell; - | none/energy / none, - | 0,-0.045,-0.2, y, 0.02; model_fit | SightPoint+FrontSight | GLB ours/wonder/totenglocke/model.glb |
| elmsfeuer | Sankt-Elmsfeuer | wonder | semi | 0.25 -> class not named; keep | 0.15 | hip, hip_rot, sprint_pos, sprint_rot, cam_pitch, shake, vm_spring, vm_climb, eye_relief, ads_zoom | yes | crank; - | none/energy / none, - | 0,-0.004,-0.28, z, 0.022; model_fit | SightPoint+FrontSight | GLB ours/wonder/elmsfeuer/model.glb |
| lodestone | Lodestone | wonder | gravity | 0.30 -> class not named; keep | 0.2 | hip, hip_rot, reload_tilt, cam_pitch, cam_recover, shake, fov_punch, vm_back, vm_climb, vm_spring, eye_relief, ads_zoom | yes | lodestone; - | none/energy / none, - | 0,-0.045,-0.2, y, 0.02; model_fit | SightPoint+FrontSight | GLB ours/wonder/lodestone/model.glb |
| undertow | Undertow | wonder | harpoon | 0.32 -> class not named; keep | 0.22 | hip, hip_rot, reload_tilt, cam_pitch, cam_recover, shake, fov_punch, vm_back, vm_climb, vm_spring, eye_relief, ads_zoom | yes | undertow; - | none/energy (harpoon) / none, - | 0,-0.06,-0.42, z, 0.02; weapon_models _w_undertow | SightPoint+FrontSight | procedural (weapon_models.gd _w_undertow) |

Reading the ADS column: positive = slower than today. Sixteen guns get slower (0.03 to 0.08 s), the four LMGs get
faster (0.08 to 0.10 s). `w.f("ads_time")` reads the row the instance was made from (weapon_instance.gd:30-34,
:184), and each upgraded row repeats `ads_time` and `sway` (all 31 do, same values as their base today), so a
preset has to write 62 rows or the reader has to fall back to the base row.

Cartridge notes for the data entry: the order's list misses type100 (8 mm Nambu: use the 9mm size), ptrs41 (14.5 mm:
its own large case, today the `50_BMG` stand-in), webley (a revolver: nothing leaves on the shot; six cases could
drop on the break-open reload, where `_eject_casing` is already called twice at WH:3079-3082 and returns at once
because `feel.casing` is none) and the luger_p08 (9mm, named). "7.62 Soviet" is two sizes: the PPSh's pistol round
and the Mosin's rifle round. "7.92mm" is two sizes as the order says (the StG 44's short case). The m1_carbine's
`feel.casing` is `pistol` only as the fallback kind; its mapped node is `7_62x39mm`.

## 3. The spring / layer inventory and how the transform is composed

### 3.1 Node tree (built in `_build_viewmodel` WH:1804-1852)

```
Camera3D (PL: camera.near 0.01, PL:276)
  WeaponHolder                     (PL:280-282; never scaled; `visible` off when holstered / spectating)
    Rig        (_rig)              scale (k, k, 1) * compress, position = eye offset + inertia + mantle, rotation = mantle
      Viewmodel (_vm)              position / rotation written once per animate: every gun layer ends up here
        Gun (_gun)                 rebuilt per weapon (_rebuild_gun WH:1855)
          Model_<id> (_model)      Muzzle, LeftHand, SightPoint, FrontSight, Mag, Bolt, Slide, Pump, Cover, Barrels, ...
      HandR, HandL                 (_hand_r, _hand_l: a Node3D with one MeshInstance3D "Mesh")
      forearm x2, sleeve limb x4   (_forearm_r/_l, _arm_r[2], _arm_l[2])
      frag prop, knife             (_frag_prop, _knife)
    flash light (OmniLight3D)      lights the world, cull mask without VM_LAYER (WH:1821)
    MuzzleProxy (top_level)        hosts the flamethrower's particles at the true muzzle
```

Everything under `Rig` is on render layer 20 (`VM_LAYER` WH:1792, `_set_vm_layer` WH:2327). The arms are children of
`Rig`, not of the gun: each frame they are placed in rig space from `_vm.transform * _gun.transform *
_model.transform * <marker>` (WH:2566, WH:2582-2591), so they follow whatever `_vm` does without being parented to it.

Who calls `_animate(delta, sprinting)` WH:2396: `tick()` WH:860 on the physics tick (bots' view, tools, tests, and
humans with smooth motion off); `_process` WH:868-873 every rendered frame for the local human with smooth motion on
(`animate_per_frame` WH:864, `_per_frame()` WH:877, set by `PL.set_smooth_view` PL:369-375, default on);
`bot_view_tick` WH:3173 for a human whose body the bot brain plays (T-071). The gameplay timers stay in `tick()`.

### 3.2 Layers today

FRI = frame-rate independent. "Spring" = TickSpring on the 60 Hz grid. "Ramp" = `move_toward(x, target, delta *
rate)` followed by `smoothstep`: linear in time, the same at any rate, but no overshoot and no settle.

| Layer | Function and lines | State | Constants (literal unless a data key is named) | FRI |
|---|---|---|---|---|
| Rig scale (viewmodel FOV, anti-clip) | `_update_rig_scale` WH:2683-2699 | `_rig.scale`, `_vm_compress` WH:1796, `_eye_off` WH:1797 | `feel.viewmodel_fov` 54 (code default 56), `feel.viewmodel_compress` (unset: `VM_COMPRESS` 0.25); FOV clamp 20..150; camera FOV default 75 | yes (no time) |
| Inertia | `_feel_rig` WH:2849-2863 | `_inertia`, `_inertia_v`, `_inertia_acc`, `_vel_prev` WH:123-126 | weights (1, 0.6, 0.5); `movement.json camera.inertia` 0.0042; x40; w 11.0, z 0.7; `camera.inertia_max` 0.03 | yes: spring, impulse input |
| Mantle dip / roll | `_feel_rig` WH:2864-2867 | `PL.mantle_k()` | offset (0.015, -0.07, 0.03); rotation (-0.35, 0, 0.25) | yes (reads the player's eased value) |
| Sprint pose | WH:2405-2414, WH:2466-2467 | `_sprint_b` WH:1769, `_sprint_out_t` WH:66, `_sprint_out_total` WH:117 | in 4.5/s, out 6.5/s; `feel.sprint_pos`, `feel.sprint_rot`, `feel.sprint_reload_pose` 0.35 | yes: ramp |
| Crouch / slide pose | WH:2415-2416, WH:2468-2469 | `_crouch_b` WH:1770 | 4.0/s; (-0.012, -0.008, 0.008); (0, 0.02, 0.09) | yes: ramp |
| Grenade cook pose | WH:2417, WH:2509-2510 | `_cook_b` WH:1771 | 7.0/s; (0, -0.09, 0.03); (-0.35, 0.1, 0) | yes: ramp |
| Walk bob (hip) | WH:2419-2427 | `_bob_amt` WH:1772; phase from `PL.step_phase()` | speed ref 5.0, cap 1.2, 5.0/s; pos 0.009 / 0.011 / +0.005; rot 0.012 / 0.012 / 0.022; sprint x(1 + 0.9), sprint rot 0.03 / 0.06 / 0.05; ADS keep 0.12; `feel.bob_mult` | yes: a function of distance walked, amount on a ramp |
| Idle breathing | WH:2428-2431 | `_idle_t` WH:1773 | freqs 0.83 / 1.61 / 1.21 / 0.7 rad/s; amps 0.0016 / 0.0022 m, 0.004 / 0.005 rad; 0.7 | yes: analytic |
| Look sway | WH:2432-2448, applied WH:2517-2518 | `_look_in` WH:110, `_sway`, `_sway_v`, `_sway_acc`, `_sway_show` WH:1775-1778 | gain 0.000045, cap 0.075, w 13.0, z 0.55; pos gains 0.045 / 0.04; rot gains 0.8 / 0.8 / 0.6; ADS 0.3 x `sway`; `feel.sway_mult`; perk `sway_mult` | yes: spring; input divided by the frame's own time |
| ADS figure 8 | WH:2437-2441, applied WH:2519 | `_idle_t`, step phase | idle 0.9 / 1.8 rad/s, amp 0.005, 0.6; walk amp 0.028; x row `sway` x `feel.ads_sway_mult` x `ads_e` | yes: analytic |
| Shot kick, jump, landing, slide / mantle / wall-run jolts | springs WH:2449-2462; impulses `_vm_kick` WH:2772-2781, `on_jump` WH:2876-2880, `on_landed` WH:2884-2890 | `_vk_p`, `_vk_pv`, `_vk_r`, `_vk_rv`, `_vk_p_acc`, `_vk_p_show`, `_vk_r_acc` WH:1779-1785 | `feel.vm_spring`, `vm_damp`, `vm_back`, `vm_lift`, `vm_climb`, `vm_roll`, `ads_kick`; 1.15; rot spring x0.9; jitters 0.15 / 0.4 / 1.0; jump (0, -0.03, 0.006), (-0.05, 0, -0.02), x2, `jump.takeoff_dip` 0.6; landing (fall - 2) / 8, (0, -0.045, 0.01), (-0.09, 0, 0.03) | yes: spring, impulse input |
| Hip <-> ADS blend | WH:2401, WH:2464-2465; `ads_t` in `tick` WH:771-774 | `ads_t` WH:57, `_hip`, `_hip_rot`, `_ads`, `_ads_rot` WH:1760-1764 | row `ads_time`; perk `ads_time_mult`; default 0.25, floor 0.05; `feel.hip`, `feel.hip_rot`, `eye_relief` | yes: ramp + smoothstep |
| Swap raise | WH:2471-2475 | `_swap_t` WH:63 | `SWAP_TIME` 0.42 WH:44 (x kit draw, perk `swap_time_mult`, Muster); pose (0.02, -0.17, 0.05), (-0.85, 0.15, 0.35) | yes: timer |
| Reload tilt | WH:2485-2502 | `_tilt_s` WH:1774, `_reload_t` WH:60, `_reload_total` WH:1744 | in 0..0.14, out 0.84..1.0 of the reload; 5.0/s down; `feel.reload_pos`, `feel.reload_rot`, `feel.reload_tilt` | yes: progress of a timer |
| Reload parts and support hand | `_animate_reload` WH:2944-3117 | `_parts`, `_rest` WH:1741-1742, `_prop`, `_bolt_open` | phase fractions per reload kind, pouch (-0.05, -0.35, 0.15) WH:2947; sound cues `RELOAD_CUES` WH:23-42 | yes: a function of progress |
| Bolt / pump cycle, slide blowback | `_after_shot_anim` WH:2147-2162, `_animate_cycle` WH:2895-2939, cant WH:2503-2508 | `_cycle_t`, `_cycle_total`, `_cycle_ejected`, `_blowback_t` WH:1747-1750 | cycle `60/rpm * 0.9` clamped 0.35..1.1 (bolt), `* 0.8` clamped 0.3..0.8 (pump); blowback 0.07 s, 0.03 m; bolt travel 0.075, pump 0.09; cant (-0.05, 0.06, 0.24), (-0.008, -0.014, 0.012), ADS 0.45 | yes: timers |
| Wall pull | `_tick_wall_pull` WH:2735-2747, applied WH:2513-2515 | `_wall_b` WH:1798 | reach 0.85, full 0.4, 4.0/s; pose (-0.01, -0.025, 0.06), (0.22, 0.12, 0.08), ADS 0.35; `feel.wall_rot` | yes: ramp |
| Melee swing | WH:2544-2553 (knife path), left hand WH:2594-2595 | `_melee_t` WH:64 | `melee.<id>.swing` 0.55 (data); the path and angles are literals | yes: timer |
| Grenade throw (left arm) | `throw_pose` WH:1683-1696, `_throw_hand` WH:1699-1727 | `_cook_t`, `_throw_t`, `_rel_pos` | `PIN_S` 0.2, `DRAW_S` 0.22, `THROW_S` 0.25, poses WH:1629-1637 | yes: timers |
| Ladder / zip / reins hands | WH:2524-2542 | `hands_mode`, `hand_l`, `hand_r`, `hands_shoulder` WH:100-103 | `HANG_SHOULDER_*` WH:105-106, `HANDS_GRIP` 0.019 | set by the carrier each frame |
| Dropped mags, clip, pin, spoon | `_spawn_debris` WH:2185, `_tick_debris` WH:2205-2223 | `_debris` WH:1759 | life 2.0 s, gravity 9.8, spin +-6 | **no**: per-frame Euler (presentation) |
| Wonder parts, fluid slosh, charm | `WonderLook.tick` (WH:2484), wonder_look.gd:249-251; charm_sway.gd:41-54 | their own | their own | **no** for the slosh and the charm (per-frame Euler) |

Not present at all: strafe tilt, a jump lift, a dive pose, a wall-run pose, a slide pose distinct from the crouch.

### 3.3 Composition order in `_animate` (WH:2396-2639)

1. `_tick_debris(delta)` WH:2397.
2. `_update_rig_scale()` WH:2398: `_rig.scale`, `_rig.position = eye offset`.
3. `_feel_rig(delta)` WH:2399: `_rig.position += (inertia + mantle offset) * hip_k * compress`; `_rig.rotation =
   mantle roll * hip_k`. This is the only motion on `_rig`.
4. Blends: `ads_e`, `hip_k`, `sprint_e`, `crouch_e`, `_cook_b` WH:2401-2417.
5. Additive terms computed but not yet applied: `bob_pos`, `bob_rot`, `breathe_pos`, `breathe_rot` WH:2418-2431;
   `sway` and `s8` WH:2432-2448; `vk_p`, `vk_r` WH:2449-2462.
6. Base pose `pos`, `rot` (Vector3 metres, Vector3 Euler radians): `lerp(hip, ads, ads_e)` WH:2464-2465; `+ sprint`
   WH:2466-2467; `+ crouch` WH:2468-2469; `+ swap raise` WH:2471-2475.
7. Parts reset and the wonder weapons' part drivers WH:2476-2484.
8. Reload: `_animate_reload(p)` moves parts and returns the left hand's target; `+ reload tilt` WH:2485-2502.
9. `_animate_cycle(delta)`; `+ cycle cant` WH:2503-2508. `+ cook` WH:2509-2510. `+ wall pull` WH:2513-2515.
10. Compose WH:2517-2519:
    `_vm.position = pos + bob_pos + breathe_pos + vk_p + sway offset`;
    `_vm.rotation = rot + bob_rot + breathe_rot + vk_r + sway rotation`; then `_vm.rotation += figure 8`.
    With `steady` (tools) WH:2520-2522: `_vm.position = pos`, `_vm.rotation = rot`.
11. Arms from the finished `_vm` transform WH:2523-2600.
12. Nachtglas glow, flame, muzzle flash light WH:2601-2639.

Facts a worker adding layers needs:

- Every gun layer is a `Vector3` position plus a `Vector3` of Euler angles, summed. Rotations are added as Euler
  angles, not multiplied as rotations. It works because all but the sprint, swap and reload poses are small; a 6 to
  8 degree strafe roll summed with a 34 degree sprint yaw will not be the same motion as the roll alone.
- All `_vm` rotation is about the `_vm` origin, which is the firing-hand grip (the model's origin). A rotation there
  moves the sights off the centre ray. Aimed, only layers scaled by `hip_k` or by a small ADS factor are safe;
  `test_ads_sight_geometry.test_idle_ads_sway_keeps_the_sights_near_the_aim_point` allows 2 px of idle drift for
  every gun and `test_ads_alignment.test_idle_ads_sway_is_calm` 6 px on the Thompson.
- The switch point is step 10: one multiplier per term there gives per-layer on/off without touching the layers.
  The base-pose terms of steps 6, 8 and 9 need their own multipliers at their `+=` lines. Splitting the shared kick
  spring (kick / jump / landing) is the one structural change; `_vm_kick`, `on_jump` and `on_landed` are its only
  writers inside WH, and `feel_probe.gd:98`, `ads_check.gd:105` and `test_movement_perf` read `_vk_p` or call
  `_vm_kick`.
- New layers that act when aimed should go on `_rig` (step 3) only if they must move the arms and gun as one; a
  `_rig` move also shifts the sights, which is why `_feel_rig` scales by `hip_k`.
- World-space effects that start at the gun (casings, tracers, dropped parts, the flash light, the flame, the
  first-person muzzle flash drawn by `Effects`, FX:850-870) take their place from `_vm_true_xf()` WH:2705 and
  `_vm_world()` WH:2712, which undo the compression. Any change to how the rig is scaled or drawn (§3's viewmodel
  pass) must keep these two functions true or brass and flashes leave from the wrong place.

## 4. Arms and off-hand

### 4.1 What the arms are

- No skeleton, no bones, no skinned mesh, no IK node. Each arm is four rigid meshes placed every frame: a hand, a
  forearm cuff piece, and two sleeve tubes stretched between wrist, elbow and shoulder.
- Procedural set (the fallback): `WM.build_hand` WM:2384 with `WM.hand_mesh(left, grip_radius)` WM:2093 (a gloved
  fist closed round a cylinder of the given radius, cached per radius), `WM.build_forearm` WM:2415 (origin = wrist,
  +Y up the forearm, `FOREARM_BARE` 0.14 m WM:2410), `WM.build_limb` WM:2396 (a unit cylinder whose Y basis
  `_place_limb` WH:2370 scales to the segment length).
- Per survivor (T-089): `Arms` (arms.gd) loads `assets/ours/arms/<character>.glb` for dutch, peg, deacon, wren,
  bolt and vendelin (all six present; Dutch's is the fallback, arms.gd:16). Nodes: `HandR_fist_s/m/l`,
  `HandR_trigger_s/m/l`, `HandL_fist_s/m/l`, `HandL_open_s/m/l`, `Forearm`, `Sleeve` (the nearest of three grip
  radii 14 / 19 / 27 mm, arms.gd:17, :187). Made by `tools_src/blender/arms/make_arms.py` in exactly the procedural
  frames, so the IK is the same. Surfaces go through `assets/materials/shaders/arms.gdshader` (arms.gd:84) and
  follow the equipped outfit's colours (T-302). Settings `greybox_arms` and `plain_arms` switch them off.
  Applied once, in `_apply_arms` WH:1985 from `_build_viewmodel` WH:1849.
- Hand poses are whole meshes swapped by assignment (`_hand_mesh` WH:2003): the right hand is always `"fist"`
  (WH:1912; the `HandR_trigger_*` meshes are in the GLBs and never requested), the left is `"open"` under a
  handguard (`lh_axis` z) and `"fist"` round an upright grip (WH:1913). Fingers never move.

### 4.2 How the hands are attached today

- Right hand: `grip` = the model's `grip_r` meta (`WM.rhand` WM:861; model_fit `grip_r`, `grip_lean`,
  `grip_r_radius`), placed at `_vm.transform * _gun.transform * _model.transform * grip` WH:2566. On a bolt rifle
  it leaves the grip for the bolt handle during the cycle (WH:2558-2565). With the knife out it holds the knife
  (WH:2552).
- Left hand: `LeftHand` marker position with one of two fixed orientations (`_lh_basis` WH:2351-2355), following the
  pump (WH:2586-2588), or the reload's target (`lh_override` WH:2589-2590), or the grenade (`_throw_hand`), or a
  fixed pose during melee (WH:2595) and with empty hands (WH:2593).
- IK: `_pose_arm` WH:2384-2393: wrist = hand transform x `WM.hand_wrist` WM:2378; elbow = `_solve_elbow(shoulder,
  wrist, 0.34, 0.34, pole)` WH:2359 with fixed shoulders `SHOULDER_R` (0.24, -0.4, 0.16) and `SHOULDER_L` (-0.27,
  -0.48, 0.1) in rig space (WH:1735-1736). The solver clamps the reach to 0.05..0.679 m, but the hand is put on its
  target regardless and the sleeve tubes stretch to meet it: past 0.68 m from the shoulder the forearm lengthens.

### 4.3 What a left-arm IK to a per-weapon grip point needs

It is there. What the §4 off-hand needs on top:

1. **One owner for the left hand's target.** Today the choice is an if / elif chain at WH:2568-2596. Sources and a
   workable priority, highest first: `hands_mode` (ladder, zip, reins: both hands) > grenade cook / throw > reload
   (`lh_override`) > body shield (§6) > melee > interaction reach > watch check > one-handed rest > the weapon's
   grip. Put the result through one blend so changes of source ease instead of cutting (TickSpring takes a Vector3;
   the basis needs a quaternion slerp on a ramp).
2. **A world-point reach**: `vm_target(world_pos)` WH:248-258 returns the rig-space point that draws on that world
   point, at its real depth but no nearer than `VM_MIN_DEPTH` 0.3 m. The hand is drawn in the compressed rig, so it
   is always in front of world geometry: it can touch a board or a bottle on screen, it cannot go behind or inside
   anything, and it is lit where the eye is, not where the object is.
3. **Hand shapes**: only fist and open exist. A push wants a flat palm, taking a bottle a wide grip (the `l` fist,
   27 mm, is the nearest), a gesture its own shape. New shapes mean new meshes in `make_arms.py` for six survivors
   plus the procedural fallback in `WM.hand_mesh`.
4. **A free-arm rest pose** for the one-handed pistol and a data flag that says which guns use it.
5. **Per-interaction targets**: an Interactable has no "hand point". Either a default (the interact area's centre,
   `interact_offset`, interactable.gd:16) or an optional marker / method per class.
6. **Timing source**: `PL.interact_target` and `PL.interact_progress` (0..1 over the hold, 0.35 s by default,
   longer for a revive). The hand has the length of the hold to arrive.
7. **The body shield** holds a world object (a zombie) with a viewmodel arm; since the arm is compressed toward the
   eye, the zombie has to be posed to meet it or the arm will float in front of it. That is §6's problem, flagged
   here because the arm is §4's.

### 4.4 Where a wristwatch attaches

`_forearm_l` (WH:1787, built WH:1832): a MeshInstance3D under `Rig`, origin at the wrist, +Y up the forearm, placed
at WH:2391 for every pose including ladders. A child node at about y 0.02 to 0.05 rides the wrist. Its roll about
the forearm comes from `WM._seg_xf` WM:2078 (the forearm's X axis is `Y x FORWARD` in rig space), not from the hand,
so the face's direction is not tied to the palm: the watch needs its own roll (for example from the hand's basis).
It must be on `VM_LAYER`. Lights inside the compressed rig are too strong by 1 / compress squared (the Nachtglas
note at WH:2603-2606), which matters if the dial glows.

### 4.5 Is the M1911 one-handed today?

No. `_w_m1911` WM:1036-1037 sets the right fist on the grip and the left hand cupping it (`lh_axis` y, radius
0.03, 6 mm left of the grip centre). The downloaded M1911 has no `left_hand` in `model_fit.json` and takes the
procedural twin's (WG:318-320). The same holds for walther_p38, luger_p08, webley and ashlight.

## 5. Casings today

- **Path**: `_fire` WH:970 or `bot_shot_fx` WH:3208 -> `_after_shot_anim` WH:2147 -> `_eject_casing` WH:2165
  (self-loaders, on the shot) or `_start_cycle` -> `_animate_cycle` (bolt at 45 %, pump at 40 % of the cycle) ->
  `GunFx.get_for(self).eject(kind, from, vel, basis, current().id)` WH:2181 -> `Effects.casing` FX:910 ->
  `CP.eject` CP:92. Only a viewmodel ejects: mirror holders (teammates, bots) never animate, so other players'
  guns throw no brass.
- **Kind**: `feel.casing` (pistol / rifle / shell / none), `"none"` returns at WH:2169-2170. Model: `CP.node_for`
  CP:73 from `models.json extras.cartridges.casing_for[base id]`, else `vfx.json casings.kind_default[kind]`.
- **Pool**: one MultiMesh per case node (15), `per_kind` 16 instances each, hidden by a zero scale; a ring index per
  kind; nothing is allocated per shot (`test_pools_never_grow_after_500_shots`). Not RigidBody3D, not particles.
- **Motion**: per frame in `CP._process`: gravity 9.8, drag 0.6/s, spin from +-18 / +-6 / +-25 rad/s; floor = one
  ray 3.5 m down at ejection (mask 1); one bounce at restitution `bounce` 0.3 if falling faster than 0.8 m/s, then
  flat on the floor. No walls, no second surface.
- **Count cap and life**: 16 per kind (112 across the seven kinds weapons throw); `life` 2.4 s, shrinking to
  nothing over the last 0.3 s. `quality.low.casings` 0.5 skips every other eject; medium and high 1.0.
- **Sound**: `casing_tink` at the first bounce, 3D, -14 dB on top of the key's -10 dB, at most one per 0.05 s, 4
  voices. One sound for every case and every floor.
- **Per-weapon data**: `feel.casing` (class value, row override on webley and m1_carbine), the model's `port` meta
  (WM per gun, model_fit `port`), `casing_for` (24 ids). Eject speed, spin, bounce are global literals / vfx.json.
- **Garand ping**: exists (WH:2157-2162), key `reload_clip_ping`, with the clip thrown as a falling copy of the
  `Mag` part. Local only.
- **Bolt-action eject timing**: on the cycle, about 0.49 s after the shot (section 1). Pump: 0.4 x its cycle.
- **Other dropped parts** (not pooled): `_spawn_debris` WH:2185 duplicates the node (magazines at 24 % of a reload
  WH:2969-2972, the en-bloc clip, the grenade's pin and spoon), life 2.0 s, floor by one ray, no bounce, freed.
- **Stale comments**: gun_fx.gd:9-11 and FX:24 still ask the holder to pass the weapon id; WH:2181 does.

## 6. Facts for the contract

### 6.1 How the data is loaded and what is live

- `GLData` (gravelight/autoload/data.gd): every table in `TABLES` (data.gd:6-24; `weapons`, `movement`, `player`,
  `perks`, `vfx`, `anim`, `input_defaults` among them) is parsed once in `_ready` -> `reload()` (data.gd:29-36).
  `table(name)` returns the same Dictionary object every time (data.gd:39-41). A new `gunfeel` table must be added
  to `TABLES` or `table()` asserts.
- A `WeaponInstance` keeps a reference to its row (`w.data`, weapon_instance.gd:30-34) and `f(key)` reads it on
  every call (:184). So an in-place edit of `GLData.table("weapons")["weapons"][id][key]` is live at once for
  `ads_time` (WH:773), `sway` (WH:2437), `rpm` (WH:904), the spreads (WH:335-338) and reload times (at the next
  `start_reload`). `GLData.reload()` replaces the Dictionaries: held instances then point at the old rows.
- Read from the table every frame, so live after an in-place edit: `feel.viewmodel_fov` / `viewmodel_compress`
  (WH:2687-2689), `movement.json camera.*` (WH:2852), `sprint_out` (WH:380), melee rows (WH:1503), the frag row.
- **Cached, not live**: `_feel` (a merged copy made by `feel_for` at `_rebuild_gun` WH:1902) and what is derived
  from it there: `_hip` WH:1903, `_hip_rot` WH:1904, `_reload_tilt` WH:1905, `_ads` / `_ads_rot`
  (`_compute_ads_pose` WH:1907); `_recoil` (cached per id + kit, WH:2803-2810, `_recoil_id`); `_zoom_cache`
  (WH:353-363, never cleared); `_fire_keys` (WH:108). A live panel needs one public call on the holder that
  re-resolves these without rebuilding the model (there is none today; `_rebuild_gun()` does it but re-instantiates
  the gun and resets the reload props).
- Marker data (`left_hand`, `grip_r`, `sight_rear`, `sight_front`, `port`, `eye_relief`): `WeaponGLB` loads
  `models.json` and `model_fit.json` once (WG:53-58) and `WeaponModels` caches built models (`_templates` WM:29).
  `WeaponGLB.reload()` WG:62-69 drops both; then `_rebuild_gun()`.
- `Effects`: `vfx = GLData.table("vfx")` (FX:130); `CasingPool.setup` copies `per_kind`, `life`, `bounce`, the tink
  key and gap into fields once and sizes the MultiMeshes (CP:31-69). Life and bounce can be made live by reading
  `cfg`; the pool size needs a rebuild.
- `AudioDirector`: reads `audio.json` itself (`BANK_PATH`, `_load_bank` AD:91-95), not through GLData. Entries are
  looked up per play, the pools are sized once (AD:64, AD:69).
- Perks: `PerkManager.stat(pid, key, default)` (perk_manager.gd:186) is called at each use.

### 6.2 Hard-coded tunables

`weapon_holder.gd` (line: what):

- 14 `SHOT_RANGE` 220. 15-16 `RECOIL` per class (used only by the volley alt-fire, WH:1125). 17-18 `ADS_ZOOM` per
  class (fallback under `feel.ads_zoom`). 19-20 `SOUND` class -> fire key. 23-42 `RELOAD_CUES` (progress fractions
  and keys). 43 `FIRE_BUFFER` 0.12. 44 `SWAP_TIME` 0.42. 84 `FLAME_SPEED` 30. 104 `HANDS_GRIP` 0.019. 105-106
  `HANG_SHOULDER_R/L`. 107 `VM_MIN_DEPTH` 0.3. 116 `MOVE_FIRE_BUFFER` 0.75.
- 276 raise after hands `SWAP_TIME * 0.7`. 341 walk-spread speed cap 1.3. 343 bloom share kept aimed `1 - 0.7`.
  755 fire cooldown floor -0.05. 761 / 3132 `_kick` decay 6.0. 773 / 3154 ADS default 0.25, floor 0.05. 820, 838
  burst interval `60 / 900`. 842 dry-fire cooldown 0.25. 915 projectile fire dB -2.0. 917 auto-reload delay 0.3;
  972 0.2. 923 burst spread x0.6. 959 pellet bloom x0.35. 967, 969 bolt / pump sound delay 0.25 s, -6 dB. 1006,
  1009 low-ammo share 0.15. 1087 flame time 0.12; 1089, 1093 `1 / 20` per stream tick; 1095 flame sound gap 0.25.
  1124-1125 volley. 1132, 1136, 1152-1153 underbarrel cooldowns 0.3 / 0.9, kick 1.6, recoil 3.0. 1398 ADS clamp
  on reload 0.4.
- Melee: 1511 strike 0.13 s into the swing. 1523 lunge cone 40 degrees. 1526 `reach * 0.8`. 1527 stop 0.9 m short.
  1531 `reach + 0.4`. 1542 `+ 0.3`, height 1.6. 1544 near 0.4. (Data: `melee.<id>.damage`, `swing`, `lunge_range`,
  `lunge_distance`, `reach`, `arc_deg`, `targets`.)
- Throw: 1629-1637 `PIN_S`, `DRAW_S`, `THROW_S`, `POSE_*`, `FOLLOW_OFF`, `_rel_pos`. 1711 tremor. 1726 prop offset.
  727-728 gramophone spawn 0.7 m, +2.5 up. 1609-1610 grenade spawn 0.6 m, -0.1, +3.0 up, 0.5 x velocity.
- Arms: 1735-1736 `SHOULDER_R/L`. 1737-1738 `UPPER_ARM`, `FOREARM` 0.34. 1836, 1839 limb radii. 2355 left-hand
  basis angles. 2388 elbow pole. 2530-2533 hands-mode shoulder lift. 2550-2553 knife path. 2564 bolt-handle reach.
  2573 old throw pose. 2593, 2595 left-hand rest poses.
- Viewmodel: 1760 `_hip` default. 1763 `_ads` default. 1793 `VM_COMPRESS` 0.25. 1794-1795 `WALL_PULL_REACH` 0.85,
  `WALL_PULL_FULL` 0.4. 1800-1801 `FLASH_SCALE` per class. 1816-1819 flash light colour, range 7.0, attenuation
  1.4. 1929-1951 flame particles. 1960 glow range 0.7. 2020 eye-relief default 0.25, floor 0.05. 2684 camera FOV
  default 75. 2688 viewmodel FOV default 56. 2690 FOV clamp. 2724 wall clamp 0.04.
- Animate: 2406 sprint in 4.5. 2408 sprint out 6.5. 2415 crouch 4.0. 2417 cook 7.0. 2420 bob speed ref 5.0, cap
  1.2. 2421 bob ramp 5.0. 2425 ADS bob 0.12. 2426 bob position amplitudes, sprint 0.9. 2427 bob rotation
  amplitudes. 2429 0.7. 2430-2431 breathing. 2437 `sway` default 0.3. 2438 ADS sway 0.3. 2439 idle figure 8.
  2440 walk figure 8 0.028. 2442 sway gain 0.000045, cap 0.075. 2443 sway spring 13.0 / 0.55. 2458 rotation
  spring x0.9. 2468-2469 crouch pose. 2472-2475 swap pose. 2490 reload tilt window. 2496 bolt-open decay 4.0.
  2497 tilt ramp 5.0. 2506-2508 cycle cant. 2509-2510 cook pose. 2514-2515 wall pose. 2517-2518 sway gains. 2606
  glow energy. 2622 flame length. 2626-2627, 2632-2633 flash light.
- Feel: 2746 wall ramp 4.0. 2755, 2758-2760 defaults under data keys. 2776 kick amp 1.15. 2780-2781 kick jitters
  0.15 / 0.4 / 1.0. 2823 pattern phase. 2837 bloom hold 0.09. 2840 "still" 0.6 m/s. 2843 crouch bloom x1.4. 2857
  inertia weights. 2858 x40. 2859 inertia spring 11.0 / 0.7. 2865, 2867 mantle pose. 2879-2880 jump impulse. 2885
  landing scale. 2889-2890 landing impulse.
- Cycle and reload: 2134 pump after an empty reload 0.55 s. 2150, 2152 cycle lengths. 2154 blowback 0.07. 2160
  clip throw (0.6, 2.4, 0.3). 2162 ping dB 0. 2175 default port. 2180 eject speed ranges. 2195-2196 debris life
  2.0, spin 6. 2217 gravity 9.8. 2340-2341 flash roll / scale. 2909-2911 bolt phases, eject at 0.45. 2916 bolt
  travel 0.075. 2918 handle 25 degrees. 2920-2922 pump phases, travel 0.09, eject at 0.4. 2931-2932, 2936
  blowback travel 0.03. 2947 pouch. 2949-3117 every reload phase fraction and offset.

`arms.gd`: 15 `DIR`. 16 `FALLBACK` dutch. 17 `RADII` 0.014 / 0.019 / 0.027. 85-90 `DETAIL` (texture, repeats per
metre, albedo and normal amounts per surface kind). 158 ORM amount 0.5.

`gun_fx.gd`: nothing live. 14-20 `DUST_TINT` is kept "for readers of the old table" and unused.

`casing_pool.gd` (for §5): 13-15 defaults under the vfx.json keys. 62 custom AABB. 109 spin ranges. 137 floor
epsilon 0.004. 138 gravity 9.8. 139 drag 0.6. 146 bounce threshold -0.8. 147 horizontal keep 0.45. 148 spin x0.5.
163 fade window 0.3. 173 tink -14 dB, pitch jitter 0.12. 179 floor ray 3.5 m. 239-244 fallback case sizes.

`tick_spring.gd`: 19 `H` 1/60. 20 `MAX_STEPS` 8.

`player.gd`, where §5 lands: 30 `STRIDE` 2.1. 38-43 the footstep surface hints. 890 crouch stride 0.8.

### 6.3 What `ads_check` measures and how to extend it

Today (`gravelight/tools_src/ads_check.gd`, wrapper `tools/ads_check.sh`): a `Player` that is never added to the
tree, a `Camera3D` at `BASE_FOV` 80 (constant, line 30) with near 0.01, a `WeaponHolder` under it with `steady`
on. For each id (31 + 31, plus `WeaponKit.sight_stock_builds()`): fully aim, then

1. marker offsets from the screen centre in pixels at 1280x720, twice: the drawn pose (`sight_marks_camera(true)`
   through `unproject_position`, or `project_offset_px` headless) and the pure ADS pose
   (`sight_marks_camera(false)` WH:2053); fail over `--tol` 1.5 px;
2. the sight geometry (`SightPicture.measure(holder, fov)`, a ray per pixel through the pure ADS pose, the
   survivor's arms included); fail over `--geo-tol` 2 px;
3. optional: `--live` (drift under the game's sway and kick), a PNG per gun with a centre dot.

Exit code = failures. `--headless` (or `--no-shots`) is numbers only and needs no GPU.

To cover FOV 65, 80 and 110: make `BASE_FOV` a list (`--fovs=65,80,110`), and for each id and each FOV set
`_cam.fov = base * _holder.fov_mult()` (line 292) and re-measure; `_update_rig_scale` reads `player.camera.fov`
(WH:2684-2686), and the fake player's camera is `_cam`, so nothing else changes. `test_ads_alignment` (line 102)
shows the pattern. Expect the same numbers at every FOV while the rig scales about the eye.

For a separate viewmodel camera the measure has to follow whatever draws the gun:

- `sight_marks_camera()` returns points in the holder's space with the rig's `(k, k, 1)` scale in them, and the
  callers project with the world camera's FOV. If the gun is drawn by its own camera at the viewmodel FOV, the rig
  scale goes (k = 1) and every projection must use the viewmodel camera's FOV: `ads_check.gd` lines 292, 312, 321,
  326, 341 and `SightPicture` (`classify` line 117, `_tris` line 34 uses `rig.transform`).
- The rendered path (`_rendered_offsets`, line 301) must unproject through the viewmodel camera.
- The centre ray stays the centre ray only if the two cameras share origin and orientation, including the shake
  offsets (`_eye_off`, WH:2694-2699, T-047) and any separate viewmodel recoil.
- ADS zoom today changes the world FOV and leaves the gun's apparent size alone (k follows the camera's FOV,
  WH:2690). A second camera must reproduce that or the sight picture changes size when aiming.
- Simplest contract: the holder exposes `viewmodel_fov()` and a `sight_offsets_px(height)` of its own, and the
  tool, `SightPicture` and the two tests call those instead of doing the projection themselves.

### 6.4 Where firing is gated

- `tick()` WH:770: `fire_block = intent.fire_block or holstered or (carry_limited and not carry_allows(w))`.
- `tick()` WH:807: `can_shoot = w != null and not sprinting and _sprint_out_t <= 0 and _swap_t <= 0 and _melee_t
  <= 0 and not _cooking and not fire_block`.
- `intent.fire_block` is built by the player, PL:476: `mantling or (carry != null and not carry_fire) or (sliding
  and not slide_fire_ok())`; `intent.mantle` (PL:477) also refuses ADS (WH:772).
- A press while blocked is remembered for `MOVE_FIRE_BUFFER` 0.75 s (WH:810-811, WH:828) and fires when the block
  ends. For "you can't shoot in a dive" decide whether the press is dropped or fires on landing; if dropped, the
  dive needs its own flag next to `fire_block`.
- Not covered by `fire_block`: melee (WH:786: only `holstered` and `hands_mode`), grenades (WH:788), the tactical
  (WH:789), reloads. A dive that should block these needs more than the intent flag.
- The wonder weapons get `can_shoot` on the held input but the Totenglocke also gets the raw press (WH:813); its
  logic uses it to buffer and to cancel a reload (totenglocke.gd:326-338).
- Bots: `BotAim.fire` does its own firing and calls `bot_shot_fx` WH:3190 for the view; none of the gates above
  apply to it.
- Through walls: section 1, wall check row. Hitscan cannot; projectiles spawn 0.7 m out unchecked.

### 6.5 Tests that guard this area

| Test file (gravelight/tests/unit) | What it pins |
|---|---|
| `test_ads_alignment` (7) | Both sight markers within 1.5 px of the centre for every base and upgraded gun (pure pose and drawn pose); the same at FOV 65/80/110 x compress 1.0/0.25/0.1 for five guns; with the wall pull fully on and under camera shake; every model has both markers; every row has `feel.eye_relief` and `feel.ads_zoom`; Thompson zoom 0.9; idle ADS sway under 6 px and not frozen. Reads `_wall_b`, calls `_animate`. |
| `test_ads_sight_geometry` (5) | The real sight geometry on the aim point for every gun, Crucible look, bench build and every survivor's arms (2 px); idle aimed drift under 2 px for every gun. |
| `test_sight_clearance` (2) | No part of a model above its sight line. |
| `test_t294_hip_aim` (2) | The bore points at the hip crosshair (wonder weapons within the rifles' cant): pins `hip_rot`. |
| `test_feel_u02` (10) | Sprint-out per class (0.15 / 0.2 / 0.3 / 0.3 / 0.3 / 0.45 / 0.5); a fire tap out of a sprint is never eaten; ADS starts on the first frame out of a sprint; the slide / mantle block buffers the press; the recoil climb is the same every burst, steepens, and mostly recovers; hip bloom grows and shrinks; `last_round_click` and `footstep_hay` exist; the crouch ease is frame-rate independent. |
| `test_movement_perf` (17; the first 8 are this area) | TickSpring equals the old Euler step at 60 FPS, peaks the same at 30/60/144/240, moves every frame, survives a long frame; the camera kick and landing dip do not grow with frame rate; gun sway at 30/144/240 within 3 % of 60 (`_sway`, `_sway_v`, `_sway_acc`, `_sway_show`, `_look_in`, `_per_frame`); the frame look is taken once. |
| `test_reload_sprint` (10) | T-083: which classes reload on the run, ammo conserved, queued reloads, no fire while sprinting. |
| `test_weapon_glb` (10), `test_wonder_models` (7), `test_t248_guns` (7) | The model contract (Muzzle, SightPoint, FrontSight, LeftHand, grip and reload metas, part names); reload and draw seconds identical with GLB and greybox; every survivor has arms; side and top magazines; casings mapped for the T-248 guns; the capsule reload stays in front of the camera. |
| `test_t288_grenade_throw` (6) | The grenade leaves on the same tick, point and speed with the animation on or off; the left hand is on the spawn point at the release; an interrupted throw puts the arm back. Any off-hand owner must keep this. |
| `test_vfx` (8) | Every casing node exists in the GLB and has a pool; 500 shots add no node; `vfx_quality` scales counts; the impact surface table answers from metas and names. |
| `test_weapons` (6), `test_upgrades`, `test_weapon_kit` (16), `test_m1911_kit` (19) | Required row fields, prices, attachments' effect on feel / recoil / sights. |
| `test_owner_screenshot_fixes` (arms tests) | The arms' surfaces keep their shader detail and kinds. |
| `test_audio_mix` (3), `test_horror_layer` | The ambience trims and the bed-under-footstep rule's data. |
| `test_perks` | Perk stats, including the ones the holder reads. |

Tools: `feel_probe` (headless; cadence at 30/60/144 against rpm for every gun, camera kick peak and recovery, the
viewmodel kick peak from `_vk_p`, the early semi-auto click, no NaN), `smoke_feel` (inputs never eaten, slide fire,
mantle, prone, on the Test Range), `clip_feel` (four scripted clips), `tools/move_rates.sh`, `vm_shots`,
`hip_aim_check`, `sight_picture`. Private members the tests and tools reach into by name: `_animate`, `_vm_kick`,
`_vk_p`, `_sway*`, `_look_in`, `_wall_b`, `_swap_t`, `_fire_cd`, `_hip`, `_ads`, `_ads_rot`, `_rig`, `_gun`,
`_model`, `_vm`, `_rebuild_gun`, `_compute_ads_pose`, `_per_frame`, `steady`. Renaming any of them breaks a test
or a tool.

### 6.6 What the named decisions fixed that must not regress

- **T-046** (movement and gunplay feel): a fire or ADS press out of a sprint is never eaten (buffered to the
  class's sprint-out); the sprint pose comes down over exactly that time; `ads_time` SMG 0.18 / rifles 0.25 / LMG
  0.4 and ADS-walk 0.6 were chosen here; aim recoil is a deterministic climb with partial recovery, separate from
  the camera punch and the viewmodel kick; hip bloom; fire from half way through a slide; hay footsteps and +4 dB
  sprinting; the last-round click. Fire cadence does not depend on frame rate.
- **T-047** (ADS by sight markers): no hand-tuned ADS offsets; the pose is computed from `SightPoint` and
  `FrontSight`; the rig's FOV scale and compression are about the eye so they keep the line; aimed, the rig rides
  the shaken eye; eye relief and zoom are per weapon in data; ADS sway scales with the row's `sway`. `ads_check`
  and `test_ads_alignment` are the gate. T-182 added the geometry check on top.
- **T-083** (reload on the run): SMGs and pistols start and keep a reload while sprinting
  (`movement.json sprint_reload`), any gun with the Paratrooper Sling too; the viewmodel keeps 35 % of the sprint
  pose under the reload; the sprint-out still gates the first shot; nothing new replicates.
- **T-089** (downloaded guns and per-survivor arms): every model answers the same contract (markers, metas, part
  names) whether GLB or procedural; `model_fit.json` holds the hand fit; reload and draw timings are the data's
  with either model; the arms GLBs are built in the procedural arms' frames so the IK is unchanged; the greybox
  switches stay.
- **T-256** (frame-rate consistency): the camera's recoil and landing dip and the viewmodel's kick, sway and
  inertia step on the 60 Hz grid and give the 60 FPS result at every rate, "no tunable moved"; the look sway reads
  the frame's own turn. At 60 FPS the code is the old code step for step: a replacement integrator changes every
  tuned number unless it reproduces that.
- Adjacent, same weight: **D-062** (compression against wall clipping, and `_vm_true_xf` for world effects),
  **T-133** (the viewmodel animates per rendered frame), **T-230** (hands on ladders and zip lines), **T-288** (the
  throw changes no timing).

## 7. Collision map of `weapon_holder.gd`

Regions (lines):

| Region | Lines | Contents |
|---|---|---|
| A | 12-131 | constants, timers, state |
| B | 133-748 | setup, queries, inventory, co-op, last stand (`set_carry_limit` 217, `vm_target` 248, `set_hands` 263, `spread_deg` 329, `fov_mult` / `ads_zoom` 346-363, `sprint_out_time` 379) |
| C | 752-860 | `tick()`: timers 755-761, sprint-out 762-769, fire block 770, ADS 771-774, swap 775-784, melee 786, grenades 788-790, reload 791-797, alt 798-803, fire gate 805-843, heat 844-852, look and animate dispatch 855-860 |
| D | 863-890 | `_process`, `_per_frame`, `_select` |
| E | 895-1352 | `_fire` 895-973, fire key, projectile 1013, stream 1055, alt-fire and underbarrel 1102-1155, on-hit 1159, `_trace` 1258-1330 |
| F | 1387-1498 | reload start / tick / cancel, sound cues |
| G | 1503-1576 | melee: `_tick_melee`, `_melee_strike`, `_melee_target` |
| H | 1581-1727 | grenades and the animated throw |
| I | 1735-2080 | viewmodel state 1735-1801, `_build_viewmodel` 1804, `_rebuild_gun` 1855-1963, arms 1978-2008, ADS pose 2016-2069, knife |
| J | 2086-2393 | helpers, reload hooks, `_after_shot_anim` 2147, `_eject_casing` 2165, debris 2185-2223, reload props 2227-2323, flash 2336, IK 2351-2393 |
| K | 2396-2639 | `_animate`: layers 2401-2462, base pose 2463-2475, parts / reload / cycle / cook / wall 2476-2515, compose 2516-2522, arms 2523-2600, glow / flame / flash 2601-2639 |
| L | 2647-2890 | `feel_for`, rig scale, `_vm_true_xf`, `_vm_world`, wall pull, `_shot_feedback`, `_vm_kick`, recoil, bloom, `_feel_rig`, `on_jump`, `on_landed` |
| M | 2895-3117 | `_animate_cycle`, `_animate_reload` |
| N | 3122-3210 | bot view: `bot_view_tick`, `bot_view_release`, `bot_shot_fx` |

Who touches what:

| Section | Regions and lines | Other files |
|---|---|---|
| §4 springs and layers | K 2401-2522 (all of it), L `_feel_rig` 2849-2867, `on_jump` / `on_landed` 2876-2890, `_vm_kick` 2772-2781; state A 123-126 and I 1769-1785; the literals of 6.2 | `tick_spring.gd`; new `gunfeel.json`; `data.gd` `TABLES`; PL for the strafe / dive / wall-run inputs |
| §4 ADS | C 771-774, N 3153-3155 (the same code twice), B 346-363, I `_compute_ads_pose` 2016-2025, `_update_rig_scale` 2683-2699 (with §3) | wj rows (62), `ads_check.gd`, `sight_picture.gd`, the two ADS tests |
| §4 recoil | L `_shot_feedback` 2752-2768, `_vm_kick`, `recoil_for` 2786-2800, `_apply_recoil_pattern` 2817-2831; N `bot_shot_fx` 3196-3201 (a second copy of the shot feedback) | wj `feel` and `recoil`; `totenglocke.gd`, `lodestone.gd`, `undertow.gd` (`_vm_kick` callers); PL `kick_camera` / `apply_recoil_pattern` are §3's |
| §4 wall check | L `_tick_wall_pull` 2735-2747, K 2511-2515, I consts 1794-1795; projectile spawn points E 1041, 1150 and H 1609, B 727 | none |
| §4 off-hand and watch | K 2523-2600 (support hand 2567-2596), J `_lh_basis` / `_solve_elbow` / `_pose_arm` 2351-2393, B `vm_target` 248 and `set_hands` 263, H `_throw_hand` 1699, M `_animate_reload`'s return value, I `_build_viewmodel` 1827-1849 and `_apply_arms` 1985, `_rebuild_gun` 1908-1913 | `arms.gd`, `weapon_models.gd` hand meshes, `make_arms.py`, `model_fit.json`; reads PL 93-95; `input_defaults.json` (watch key) |
| §5 casings | J `_after_shot_anim` 2147-2162, `_eject_casing` 2165-2181, debris 2185-2223; M eject triggers 2911-2913, 2922-2924, 3079-3082; J 2131-2137 (`_on_reload_finished`, the phantom shell) | `casing_pool.gd`, `effects.gd` 907-930, `gun_fx.gd`, `vfx.json`, `models.json` `extras.cartridges`, `audio.json` |
| §5 sounds | E 960-969 (fire sound, bolt / pump timers), D 889, C 762-763 and 772 (sprint and ADS edges), J 2162 | PL `_footstep` 1800, `_floor_surface` 1814, `_classify_floor` 1840, step cadence 752-758, dive landing (§2's code); `audio.json`; `amb_loudness.py` |
| §6 knife lunge | G 1503-1569 (lunge at 1523-1527: `lunge_range` 3.5, cone 40 literal, `lunge_distance` 2.5, stops 0.9 m short), K 2544-2553 and 2594-2595 (knife and left-hand pose) | wj `melee`; PL `lunge_toward` 2567 |
| §6 shove | C: a new intent key beside melee at 786, a busy state like `is_busy` 309; `_report_fire` 710-714 if peers must see it (kinds 0 shot, 1 projectile, 2 stream, 3 melee, 4 grenade) | PL `_gather_intent` 449-480; zombie code |
| §6 body shield, one-handed pistol | C 770 and 776-784 (`carry_limited` / `carry_allows` already mean "pistol only"), B 217-235, `ads_move_mult` 372; the left arm through §4's off-hand owner | PL; zombie code; net |
| §7 perk hooks | Already wired: C 766 `sprint_out_mult`, 773 `ads_time_mult`, D 885 `swap_time_mult`, E 896 `round_saved`, 904 `fire_rate_mult`, 929 `shot_mult`, 1299 `head_damage_mult`, F 1401-1402 and 1446 (`PL.reload_mult()` PL:2548 = `reload_time_mult`), 1459, K 2437 and B 333 `sway_mult`, L 2826 `recoil_mult`, N 3154 | `perks.json`, `perk_manager.gd`. Reload speed, fire rate and ADS time need data only. |

Where two sections meet in the same lines:

1. **`tick()` 752-860**: §4 (ADS line, cloth-on-aim edge if §5 hooks there), §6 (shove intent, shield fire gate),
   §5 (sound edges). Small, separate edits, but all inside one 100-line function: the lead should place named hook
   calls there first, so each worker fills a function of its own.
2. **Arms block 2523-2600**: §4 (off-hand, watch) and §6 (shield arm, one-handed pistol, lunge pose). One owner
   (§4) with a small API (`set_offhand(source, target, pose)`), §6 calls it.
3. **`_animate` layers 2401-2522**: §4 only, but §3 changes `_update_rig_scale` / `_feel_rig` neighbours and §2
   needs dive / wall-run inputs read here. §4 should land its restructure of this block before anyone else edits K.
4. **`_after_shot_anim` / `_animate_cycle`**: §5 (eject, ping, pump fix) and §4 (blowback and cycle cant are
   layers). §5 owns the eject calls, §4 the motion.
5. **`bot_view_tick` / `bot_shot_fx` (N)** repeat the ADS ramp and the shot feedback. Whoever changes C 771-774 or
   `_shot_feedback` must change N, or fold N onto the shared functions first.
6. **Data**: §4 (feel, recoil, ads_time), §5 (casing family), §7 and the Haiku data-entry worker all edit
   `weapons.json`. One 3,105-line file with 62 rows; per-weapon profiles in a second file keyed by id, or strict
   key ownership per worker, avoids merge pain.

Suggested order: (1) lead: hook calls in `tick()`, `gunfeel.json` + accessor, a `refresh_feel()` on the holder;
(2) §4 restructures K into layer functions with switches (no behaviour change, tests green); (3) in parallel: §4
new layers and off-hand owner, §5 casings in `casing_pool.gd` (little overlap with WH), §6 against the off-hand
API; (4) §7 data.

## 8. Open questions and surprises

1. **ADS targets against "aiming feels instant".** The 0.2 / 0.3 s targets slow every pistol, SMG, rifle,
   bolt-action and assault rifle (the Luger from 0.12 to 0.2) and speed up the LMGs from 0.4 to 0.3, undoing the
   LMGs' weight. Recommend: write them into the "Heavy" preset only and let the soak decide.
2. **The viewmodel pass half exists.** Own FOV and wall clipping are solved by the rig scale and D-062. What a real
   second camera would add (and what it would break: the ADS guarantee, `_vm_true_xf`, world-space flashes and
   brass, lights) should be weighed by §3 before building it.
3. **One spring for kick, jump and landing**, with the weapon's stiffness: the same landing jolt is stiff on a
   PPSh and soft on the Undertow. Probably unintended.
4. **The jump "lift" is a dip today** (WH:2879).
5. **The Crucible has no lever.** The lever in the game is the power switch's. Which did the order mean?
6. **Are the purchase signals mirrored to clients?** `GLBus.weapon_acquired`, `door_opened`, `perk_bought`,
   `item_picked_up` are emitted where `interact()` runs (the host). Not traced further; the off-hand should not
   depend on them.
7. **Projectile spawn 0.7 m ahead without a wall test** (WH:1041, WH:1150): the real "through a wall" case.
   Reported from the code, not reproduced.
8. **Phantom shell**: the pump racks and ejects after an empty reload (WH:2133-2135 with WH:2922-2924).
9. **A swap during a bolt cycle loses the casing** (`_cycle_t = 0` at WH:1867).
10. **Casings stop at one floor height**: over a ledge they hang at the upper floor's level. §5 behaviour work
    should start here; it is the visible defect on the quay and the wing.
11. **Three surface tables** and constants for the player's footsteps; "snow" under any open sky on any map
    (PL:1829); `anim.json` names a `water` surface for zombies with no `footstep_water` key in the bank.
12. **Dead data and code**: `feel.cam_keep` (every class row; read nowhere), `feel.sprint` / `_sprint_style`
    (WH:1767, WH:1906), `_kick` (WH:69, written at 761 / 2753 / 3132 / 3195, read by nothing), the rows'
    `bolt_time`, the `RECOIL` table but for the volley, `GunFx.DUST_TINT`, the stale TODOs in gun_fx.gd and FX:24.
    The "no magic numbers" grep test will meet all of these.
13. **Melee, grenades and the tactical are not behind `fire_block`**: today you can knife or throw while mantling
    or early in a slide. A dive inherits that unless it is gated.
14. **The fire buffer survives a block**: a press during a dive fires up to 0.75 s later (WH:810-811).
15. **The stream's sound and burning-ground timers assume 20 shots a second** (`1.0 / 20.0`, WH:1089, WH:1093),
    so a fire-rate perk changes them.
16. **G is the lethal key** (`input_defaults.json`); §6 says "Throw it (G, or the shove key)". Every pad button is
    bound.
17. **Additive Euler angles** for every layer (section 3.3): fine today, worth knowing before adding an 8 degree
    roll and a dive pose.
18. **The wall-pull ray sees only the world layer**: not doors, barricades, teammates.
19. **Other players' guns throw no brass and make no ping**: only the local viewmodel does.
20. **The scoped Springfield has no visible sway at all when aimed** (the rig is hidden and the HUD scope does not
    read the sway), so "breathing stops while aiming unless the weapon is a sniper" has nothing to show yet.
21. **TickSpring's fixed 1/60 step** limits how stiff a "Heavy" spring can be before it stops behaving like its
    numbers (keep w under about 45 rad/s).
22. **The off-hand in compressed space** can touch things on screen but is never behind or inside them, and is lit
    at the eye. Good enough for a reach; it matters for the body shield.
23. **`undertow_maelstrom`** is the one upgraded id that is not `<base>_up`; `WeaponGLB` strips `_up` by name
    (WG:80, WG:86, WG:188). The Undertow is procedural, so it does not bite today.
24. **Not done here**: nothing was run. Frame-rate claims rest on the code and on the existing tests' descriptions;
    the BEFORE captures (`clip_feel`, `feel_probe`) are the lead's.
