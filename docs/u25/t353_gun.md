# T-353: section 4, gun and arms animation in code (UPDATE 25 "HEAVY HANDS")

Branch `u25-4-gun`, cut from `u25-lead` 8c1d2acd. Worker: Claude Opus 5.5.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-353 (U25 §4, gun and arms).** An upgrade of `weapon_holder.gd`, not a rewrite. Classic is the data files: every
literal of the gun's layers moved into `gunfeel.json` (sections sway, tilt, bob, sprint_pose, breathing, jump_land,
poses, ads, recoil, wall, offhand, watch) at its old value, and every new term is 0 or off there, so Classic plays as
before (ads_check 400/400 identical rows, feel_probe Classic numbers identical within the random side kick's
run-to-run jitter, smoke_feel PASS). Heavy is `feel/gun.json` (layers, 140 slider rows) and `feel/weapons.json`
(ADS times, recoil profiles, M1911 one-handed). The shared kick spring was split: the shot kick keeps `_vk_*` and
`_vm_kick(strength)` (the wonder weapons call it), and the jump / landing jolts get `_jl_*`. In Classic the new spring
runs at the weapon's own stiffness, so the summed result is the old one. Each layer is multiplied by
`GLFeel.layer_k` where the pose is composed. New layers are composed as basis products about a pivot: at the hip the
pivot is the grip, and as you aim it slides onto the sight line. A roll about the sight line leaves the sights on
the centre ray, so the strafe tilt can stay 20 % while aiming without moving the sight picture. Old layers stay
summed Euler angles (Classic unchanged).

Heavy values: sway 2.5 cm / 3.0 deg capped. Strafe tilt 7 deg. Bob is a true figure 8 whose low point lands on each
footfall, bigger when sprinting. The jump lifts the gun 1.1 cm; a 7 m/s landing jolts it down 2.3 cm. ADS times are
0.2 / 0.3 s on 40 rows (the lead's call 8).

Recoil profile, eight `feel` keys: vm_back, vm_lift, vm_climb, vm_side (new), vm_roll, vm_spring, vm_damp,
vm_recover (new). A recovery time sets the stiffness: settle_k / (damp x recover), clamped 4..45 to stay accurate on
TickSpring's 60 Hz grid.

The off-hand has one owner (`set_offhand` / `clear_offhand` / `offhand_busy` / `offhand_top`, priority; ties go to
the first asker). Its reaches are presentation over the interact system: they read `Player.interact_target` /
`interact_progress` locally and never touch the hold. Kinds come from the interactable's class through a data
map: buy, door push, perk bottle, power lever, Crucible slot (the Crucible has no lever, call 10), revive, part.

The wristwatch is our own procedural 1940s field watch with no brand. It sits on the left forearm and is rolled to
the back of the hand. It shows the map's DayCycle hour or the match clock, and the round in a window at six.
Raised with check_watch (O).

Wall check: Heavy's pull-back also sees teammates, barricades and doors (never zombies). In both presets,
projectiles, the rifle grenade, the frag and the lure spawn short of any wall between the eye and their spawn point.

## Commits
- a5120e80 structural, no behaviour change (merged by the lead as 0d4232b7).
- ca95a1b4 the Heavy layers, off-hand, watch, wall check, Heavy ADS times, ads_check over FOVs and presets.
- 292b35a3 recoil profile schema (the pattern: six guns).
- 82a3998f feel_probe [layers], smoke_feel Heavy checks, smoke_offhand.
- 2714e46b merge of u25-4b-recoil-data (the data-entry worker); 250ddc74 its review (own profiles for the StG 44 / FG 42,
  the pistols, the Carbine, the PTRS, the Springfield, the sawed-off; `docs/u25/t353_recoil_table.md`).
- 6e5e0b04 off-hand fixes found in the renders (reach depth, the watch pose).

## Heavy numbers per layer (feel_probe [layers], Classic -> Heavy)
| Layer | Classic | Heavy |
|---|---|---|
| Mouse sway at the cap | 3.4 mm / 3.44 deg (only the target capped) | 25.0 mm / 3.01 deg, the drawn lag capped (out_cap 1), spring w 9 z 0.7 |
| Strafe tilt at a walk-speed strafe | none | 7.0 deg (spring w 9 z 0.75), 6 mm sideways lag; aimed 20 % about the sight line |
| Walk bob | the arch (a dip per footfall) | a figure 8 (13 x 8 mm), low point on each footfall, x1.4 more sprinting; x camera_motion_scale() |
| Sprint pose | the weapon's | + 1.2 cm lower, (-4, 6, 4) deg more turn-in, ease in 4.0 /s |
| Breathing | idle; aimed figure 8 on every gun | slower (0.55 / 1.1 rad/s); aimed only on snipers |
| Jump | -7.2 mm dip | +11.2 mm lift (own spring w 14 z 0.45) |
| Landing at 7 m/s | -11.2 mm | -23.3 mm jolt |
| Slide / dive / get-up / wall run | crouch pose for the slide; none | each its own pose (gunfeel.json poses), composed as rotations |
| Kick (peak / settle), pattern guns | Thompson 7.4 mm 0.12 s, Garand 21.1 / 0.30, Kar98k 26.9 / 0.38, M1911 12.0 / 0.22, MG42 10.1 / 0.22, Trench 33.6 / 0.50 | 10.3 / 0.07, 34.1 / 0.30, 45.5 / 0.40, 23.6 / 0.22, 10.5 / 0.15, 49.0 / 0.38 |
| ADS time | pistols 0.12..0.17, SMGs 0.17..0.18, rifles 0.25..0.27, LMGs 0.38..0.40 | 0.2 / 0.3 (40 rows); shotguns, snipers, launcher, flamethrower, wonder weapons keep theirs |
| Wall pull | world only | + teammates, barricades, doors; tilt up 0.30 rad |

## Decisions (with the reason)
1. **The off-hand's reaches and the watch play in both presets.** They are a new feature, not a feel number; the order
   asks for them without a preset. The layer switch `offhand` turns them off. Classic's numbers do not change.
2. **Euler sums kept for the Classic layers; new layers compose as basis products** about a pivot that slides from the
   grip (hip) to the sight line (aimed). Replacing the Euler sum would have changed Classic's pose.
3. **The strafe tilt keeps 20 % aimed** as a roll about the sight line: the sights stay exactly centred (tested on every
   gun under Heavy while strafing: under 2 px), and the gun still reads heavy when you strafe aimed.
4. **ADS sway cut stays at today's share** (0.3 x the row's sway, 82..95 %): with 2.5 cm of travel the aimed lag during a
   turn is a few px, gone when you stop; the order's "about 80 %" is met.
5. **The figure 8's phase** (135 deg on the step phase) puts the low point of each loop on a footfall, so the gun and the
   head bob land together.
6. **Recovery time replaces stiffness** when a row sets vm_recover: settle_k 3 / (damp x recover), clamped to 45 1/s (the
   60 Hz grid's accuracy). vm_back is not the peak (0.25..0.5 of it, stiffer = smaller): the Heavy backs are set by the
   measured peak (at least Classic's, home no later), recorded in the recoil table.
7. **Interaction kinds by class** (`gunfeel.json offhand.kinds`, a subclass maps through its base; a map's own
   interactable may name its kind with the `offhand_kind` meta). Unknown interactables leave the hand on the gun.
8. **The reach stops on the eye's ray at the gun hands' depth** (0.62 rig m) and within 0.85 m of the shoulder: on screen the
   hand covers the thing; nearer, it came at the eye (seen in the first render, fixed).
9. **Watch time**: the map's DayCycle hour where there is one, else the match clock from 21:00. The round in a window at six.
   Watch put down by aim, fire, reload, melee, grenade, sprint.
10. **One-handed**: a row's `feel.one_handed` (Classic false on the M1911, Heavy true); a shoulder stock makes it two-handed;
    a pistol is one-handed while a priority >= 30 request (the shield) holds the left hand. The reload and the grenade still
    take the hand.
11. **Projectile spawn clamp in both presets** (a bug fix, not feel): spawn_gap 5 cm short of a world / door / barricade
    surface between the eye and the spawn point.
12. **The teammate / door / barricade wall pull is Heavy only** (`wall.mask_layers`), so Classic's gun behaves as before.

13. **Heavy hip poses** (the lead's review of the BEFORE sheets: no arms at the hip): the class / row `hip` writes in
    feel/weapons.json bring the gun up and in (default 0.098 / -0.092 / -0.30, pistol 0.062 / -0.058 / -0.25, lmg, the
    Thompson, the PTRS, the flamethrower, the wonder rows) so both hands and some forearm are in frame; the ADS pose is the
    sight markers' and does not move (ads_check --u25). Checked on a still per class (`sheet_hip_<preset>.png`).
14. **A viewmodel-only fill light** (a DirectionalLight3D under the holder, cull mask = the viewmodel layer, no shadow):
    Heavy 0.35, Classic 0 (off). The arms were black on the dim range in both presets; the fill lights only the hands and
    the gun, so it is not a map fix, and the gym's brighter light is unaffected.
15. **MG42 Heavy vm_climb 1.6** (from 2.6): the gun's kick no longer adds to the camera's climb impression on a belt;
    the camera's climb itself is T-352's.
16. **feel_probe's lodestone / undertow failures were the probe's** (their own fire logic kept the cooldown of the last
    measurement, so the next press landed in it): the probe now gives each measurement fresh logic and sets their own
    cooldown for the early-click check. That check then showed a **real defect**: an early click (inside the 0.12 s buffer
    every gun has since T-046) was dropped by both. Fixed with the same buffer in `undertow.gd` / `lodestone.gd` tick
    (nothing else of their character changed). feel_probe: 0 problems.
17. **feel_readout()** for the panel: ads_t, sway mm, tilt deg, bob, sprint, kick mm, jump/land mm, kick stiffness,
    inertia mm, wall, the off-hand's owner, one-handed. refresh_feel() already clears the zoom and recoil caches.

18. **Dive, get-up, prone** (T-351's real inputs since its merge): Heavy dive pose (gun lowered 4 cm, pulled in, rolled 20
    deg through the flight), get-up (-3.5 cm, small turn while 1 -> 0), prone (lower and canted 8 deg); checked in
    `shots_dive` frames (`sheet_dive_heavy.png`): the first get-up value dropped the gun out of frame, softened.
19. **clip_feel BEFORE / AFTER** (the lead's harness, `U25_FEEL=heavy tools/u25_feel_clips.sh after_heavy`), Thompson
    60 fps: turn vm travel 5.0 -> 27.3 mm, turn rotation 4.96 -> 3.70 deg (capped), strafe rotation 1.41 -> 8.05 deg (the
    tilt), shots and first-shot times identical in every segment (stopping and shooting stay instant), ADS 0.183 -> 0.200
    s. Heavy at 30 / 60 / 144 fps: turn sway 4.16 / 4.17 / 4.17 deg, travel 27.3 mm at all three, strafe rotation 8.05 at
    all three, magazine rotation 34.13 / 34.14 / 34.14 deg: frame-rate independent.

## Tests and proof
- New: `test_u25_gun_layers` (12), `test_u25_offhand` (12), `test_u25_wall_check` (4), `test_u25_recoil` (6, 24 guns after
  the data entry). Smokes: `smoke_offhand` (new), `smoke_feel` (Heavy block added; Classic applied first).
- Tools: `feel_probe` prints `[layers]` per preset (`--feel=`); `ads_check --u25` (FOV 65 / 80 / 110 x Classic / Heavy);
  `gun_clips` (new; `--set=feel|reach|all|<segment>`, `--stills=<dir>`).
- Captures (worktree and main checkout): `morning/screenshots/u25/after/gun/`: `all_<preset>_60.mp4` (every
  gun_clips segment on the old range), `feel_<preset>_<30|60|144>.mp4` (sway, tilt, four magazines), `gym_<preset>_60.mp4`
  and `gym_stills_<preset>/` (the same on T-357's checker gym), `stills_<preset>/`, `hip_<preset>/` (a still per class),
  `dive_heavy/` (shots_dive), sheets `sheet_hip_<preset>.png`, `sheet_reach_heavy.png`, `sheet_dive_heavy.png`;
  `morning/screenshots/u25/after_heavy/feel/` (clip_feel, the BEFORE set's 7 clips under Heavy) and
  `morning/screenshots/u25/after_classic/feel/` (Thompson 30 / 60 under Classic: the rest of the Classic set was cut for time;
  Classic's numbers are proven unchanged by ads_check and feel_probe instead).

## Final run on the head after merging u25-lead (T-351, T-352, T-354, T-355, T-356, T-357 in)
- check_scripts: 1204 scripts, 0 failed. feel_probe: PASS, 0 problems (the 4 old lodestone / undertow failures fixed).
- Smokes, all PASS, 0 script errors: feel, move_feel, offhand, brass, shove, body_shield, dive, weapon_bar, tuning_panel,
  gym, coop (+ coop_perks, coop_shield), map00 (+ alive, cellar_bay, loop), undertow, interact.
- Full GUT: 3366 tests, 3366 passing, 0 failing, 0 risky. `ads_check --u25`: 2400 / 2400 aligned (400 builds: 62 weapon rows +
  the sight / stock builds, x FOV 65 / 80 / 110 x Classic / Heavy), 0 failed.
- Environment note: this reused worktree's editor passes rewrote 20 texture `.import` uids; reverting them left the
  imported glb caches pointing at the new uids ("invalid UID" unexpected errors in 14 map / prop tests). Restoring those
  glbs' `.godot/imported` files and `uid_cache.bin` from the main checkout fixed it (the 13 scripts rerun green). Not a code
  issue; the main checkout is unaffected.

## What I looked at in the renders, and what is not fixed
- Fixed: the reaching hand came at the eye and filled the screen (reach depth); the watch was below the frame and its face
  turned away (pose).
- Seen, not mine / not changed: the Kar98k's firing hand on the bolt reads large (both presets, T-288-era code); aimed
  against a wall the rear sight fills the view (the aimed pull-back draws the gun along the sight line, both presets,
  as before); the arms read very dark on the Test Range's lighting.
- The hand shapes are the two meshes that exist (open, fist at three radii): a flat push palm and a bottle grip are the
  nearest of those. New hand meshes (make_arms.py, six survivors) are listed for the owner.
- The off-hand smoke uses stand-in interactables naming each kind and the real Player hold; the class map is checked
  against the real classes. A smoke on Map 0's real wall buys, perks and doors was not done.

## For the lead
- T-355: `set_offhand(&"shield", <rig Transform3D or world Vector3>, &"hold_body", 30)` / `clear_offhand(&"shield")`.
  A Transform3D target is used as is (rig space); a Vector3 goes through `reach_point`. While it holds, `one_handed()`
  is true for pistols.
- T-352: the gun's bob multiplies by `camera_motion_scale()` when the Player has it.
- T-351: the dive / get-up / wall-run poses read `diving`, `getup_k()`, `wallrun_side()`; tested with a Player subclass.
- `offhand_busy()` is also true while the Heavy M1911's free arm is out (the `one_handed` request): the left hand is off
  the gun.
