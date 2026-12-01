# UPDATE 25 audit, part A: §2 CHARACTER CONTROLLER and §3 CAMERA

Read-only audit of branch `u25-lead` (bc89ea00), 2026-11-30. Nothing was run in Godot: every "measured" number is
quoted from a note already in the repo, every "computed" number comes from a 1-D model of the code at 60 Hz that
reproduces the measured rows of `docs/u15/t236_movement.md:86-91` (7 ticks to 95 %, walk stop 11 ticks / 0.35 m,
sprint stop 15 ticks / 0.70 m, reversal 12 ticks, jump apex 0.67 m).

Short names: **P** = `gravelight/player/player.gd`, **WH** = `gravelight/weapons/weapon_holder.gd`,
**MV** = `data/gravelight/movement.json`, **PJ** = `data/gravelight/player.json`, **GLS** =
`gravelight/autoload/settings.gd`, **NM** = `gravelight/net/net_match.gd`, **Z** = `gravelight/enemies/zombie.gd`.
`P:683` = line 683 of player.gd.

---

## 1. Audit table

### §2 Character controller

| Item | Exists today (file:function:line, value, data key) | Target ("Heavy") | Verdict | Notes and risks |
|---|---|---|---|---|
| Walk speed | P:`_update_movement`:641, 4.5 m/s, PJ `walk_speed` | 4.8 | tune | Every speed is then x weapon `move_mult` (0.85..1.0, weapons.json rows) x ADS lerp x perk `move_speed_mult` (Marathon Malt 1.1 / 1.13) x status mult (P:648-649). Zombie tiers (enemies.json:3-8): run 4.8, sprint 5.6. Classic walk is under the run tier, Heavy walk equals it. `WH:340` and bot_trainer.gd:477/584/782 read `walk_speed` live. |
| Sprint speed | P:645, 6.8, PJ `sprint_speed` | 7.0 | tune | test_paul.gd:110 pins the literal 6.8 as an upper bound for PAUL (6.2): still passes. Slide burst `max(10.2, speed + 1)` (P:1876) is unaffected. |
| ADS walk | P:648 `lerpf(1, weapons.ads_move_mult(), ads_t)`; WH:`ads_move_mult`:372; 0.6 x walk = 2.7 m/s; MV `ads_move_mult` (a weapon row may override, none does) | 2.9 | keep | 0.6 x 4.8 = 2.88. No change needed once walk is 4.8. smoke_feel.gd:167 pins ADS-walk under 0.7 x walk. |
| Crouch speed | P:647, 2.4, PJ `crouch_speed` | 3.0 | tune | Crouch stride 0.8 x is hard-coded (P:890). |
| Prone speed | P:643, 1.1, MV `prone.speed` | 1.2 | tune | Lives in MV while the other speeds live in PJ. |
| Ground accel | P:673-683. `rate = max(target_speed, speed) / accel_time` while the stick is held, x `turn_boost` while the stick opposes the motion; `move_toward(wish x target, rate x dt)`. MV `accel_time` 0.12, `turn_boost` 1.6 | fast start, ~50 m/s2 | tune (or extend with a flat-accel key) | Today = 37.5 m/s2 to walk, 56.7 to sprint, 60 on a walk reversal (section 2). 50 flat is quicker to walk (0.096 s) and slower to sprint (0.14 s) than today. Reaching "50 flat" needs a new key; `accel_time` alone cannot express it for both gaits. |
| Stop | P:677-678. `rate = max(walk_speed, speed) / decel_time`; MV `decel_time` 0.17 | fast stop, friction ~8 | tune | Today is exactly "friction 5.9 /s with stop-speed = walk speed". "Friction 8" read the same way is `decel_time` 0.125. Read as a pure exponential it is SLOWER than today and fails two smokes (section 2). |
| Air control | P:686. `move_toward(wish x target, air_accel x perk air_accel_mult x parkour.air_accel_mult x dt)`, capped at `max(take-off speed, target) x air_speed_cap_mult` (P:687-689). MV `air_accel` 5.0, `air_speed_cap_mult` 1.0, `parkour.air_accel_mult` 1.3 (humans), Skyhook Sekt 2.5 | low (0.3) | keep (decide the unit first) | 0.3 x 50 = 15 m/s2 would be 3x today's 5.0, not "low". Today is already 0.13 of the ground accel (0.17 for humans). See section 2. smoke_move_feel.gd:262-263 pins "over half walk speed, never over walk speed" from a standing jump. |
| Jump height | P:693-700. `velocity.y = jump_velocity x GameState.jump_mult()`; PJ `jump_velocity` 4.2; gravity world.json `gravity.player` 14.0 (game_state.gd:`g_player`:100); MV `jump.fall_gravity_mult` 1.0 | ~1 m | tune, high risk | Today 0.63 m analytic, 0.67 m measured, 38 ticks in the air, sprint jump 4.42 m. 1 m needs 5.29 m/s (0.76 s in the air, sprint jump about 5.3 m). Breaks: smoke_move_feel.gd:236 (apex must stay 0.5..0.8 "ledges and mantles keep their reach"), test_trapped_pilot.gd:49-57 (the wreck's sills must stay over apex + 0.3: limit 0.79 m, i.e. `jump_velocity` <= 4.70). A 1 m hop also clears 0.5..0.9 m obstacles without a mantle, so it skips the mantle's navmesh / zone / barricade guard (P:`_mantle_spot_allowed`:1302). Wall-jump (x1.05), Skyhook hop (x0.6) and slide-jump (+0.6) scale off `jump_velocity`; the wall-run's fixed 0.25 m entry height is reached sooner; BoundsGuard's ceiling follows it (bounds_guard.gd:181). |
| Coyote time | P:616, 693, 746; 0.1 s; MV `jump.coyote_time` | 0.1 | keep | test_move_feel.gd:72 (0.05..0.2), smoke_move_feel.gd:313 (5..8 ticks). |
| Jump buffer | P:614, 693; 0.12 s; MV `jump.buffer_time` | 0.1 | tune (trivial) | smoke pin 5..9 ticks: 0.10 s = 6 ticks passes. |
| Stairs and kerbs | P:`_step_assist`:918, `step_up_spot`:946, `step_down_spot`:1050, `_ease_view_off`:1068, T-291 `_over_nose`:1012. MV `step` max_h 0.4, min_facing 0.5, view_rate 11, view_max 0.6, bots false | step up smoothly | keep | Pinned hard by smoke_move_feel `_kerbs` / `_stairs` and test_move_feel.gd:80-124, 281-324 on both physics engines. Faster walk raises the eye's per-tick move on steps (pins: 6 cm kerb, 12 cm stairs). |
| Stamina length | P:`_update_sprint`:844-855; 4.0 s; PJ `sprint_duration` (x Muster `sprint_duration_mult`); Marathon Malt = unlimited | ~4 s | keep | No HUD readout of stamina today (only the bots' debug line reads `_stamina`). |
| Stamina refill delay | P:850; 1.5 s; PJ `sprint_recharge_delay` | 1 s | tune | The refill rate itself is a literal: 1.5 s of stamina per second (P:855), so empty to full takes 2.67 s after the delay. No exhaustion penalty: a sprint can restart at any stamina above 0. |
| Sprint-out | WH:`tick`:765-769, 807 (`can_shoot` needs `not sprinting and _sprint_out_t <= 0`); WH:`sprint_out_time`:379; MV `sprint_out` per class 0.15 (pistol) .. 0.5 (launcher), default 0.3, three per-weapon overrides; x perk `sprint_out_mult`. A press is buffered 0.75 s (WH:116 const) | no firing while sprinting, ~0.25 s after; keep the per-class table | keep | test_feel_u02.gd:58-65 pins every class value exactly. Fire or ADS input cancels the sprint at once (P:837-841), Hold mode resumes after `sprint_resume_delay` 0.25. T-083 sprint-reload rules ride on the same tick. |
| Sprint FOV kick | P:2414, 2453; +6 deg eased at 7 /s (exact exponential); MV `sprint_fov_deg`, `sprint_fov_rate` | stays | keep | |
| Slide (must keep) | P:`_start_slide`:1864, `_end_slide`:1898, `_slide_jump`:1913, entry P:779-780; PJ `slide` block | unchanged | keep | Starts on the crouch PRESS while sprinting. This is what a pad dive bind collides with (section 3.5). |
| **Dolphin dive** | not built. No `dive` anywhere in gravelight/ | new | build | Hook points in section 3.4. |
| Dive: input | No `prone` action in `data/gravelight/input_defaults.json`. Crouch = C / pad B, sprint = Shift / pad L3. Prone today = hold crouch 0.45 s (P:789-794, MV `prone.hold`). Every one of the 14 pad buttons is bound | sprint + prone key dives, sprint + crouch still slides, keyboard and pad | build | Needs a new `prone` action, a `MoveIntent` field (`gravelight/player/move_intent.gd`), a row in `MenuSettings.ACTION_NAMES` (gravelight/ui/menu_settings.gd:11-29). Pad: a chord or a hold, see section 3.5. Binding tests: test_t294_rocket_man.gd:199-201 (nothing else on key X), :220-226 (nothing else on D-pad left), test_mark_orders.gd:343-351 (D-pad up, middle mouse), test_player_bot.gd:49-56 (F6). |
| Dive: in the air | The nearest thing is the forced-velocity channel `_lunge_t` / `_lunge_vel` (P:668-670) shared by knockback, the knife lunge, launch plates and the rocket jump. Fire block exists as the intent key `fire_block` (P:476), ADS block as `mantle` (P:477) | committed forward arc, no shooting | build | Add a `diving` branch to the horizontal chain P:651-689 (do not reuse `_lunge_t`: four features already overwrite it). Gate out: jump P:693, mantle P:624, wall-run start P:1453, wall jump P:702, Skyhook hop P:709, sprint P:845, step assist P:736, rocket jump P:2984. |
| Dive: landing | Landing hook P:739-742 -> `_on_landed`:860. Prone stance P:`_set_prone`:802, capsule 0.75 m / eye 0.6 m (MV `prone.height`, `prone.eye`), eased in `_update_stance_shape`:1955 | belly landing into prone, short get-up | build | The capsule radius is 0.35, so a 0.75 m capsule is nearly a ball: the body cannot lie along the dive. A get-up lock is new state (timer) that must be cleared in `begin_carry`:1715, `down`:2700, `respawn_at`:2825. |
| Dive: damage | **There is no player fall damage in the game.** `_on_landed` (P:860-886) only shakes, dips and trims speed. perks.json:318 `fall_damage_immune` (Blastproof Bock, whose text already says "a long fall can't hurt you") is read by nothing | fall damage rules apply, a dive off a height hurts unless a perk says otherwise | build | "Rules apply" has no rules to apply: this is a new system (data + `_on_landed` + `take_hit`, P:2670). Decide whether it covers every fall or only dives: general fall damage touches the wall-run, the 2.6 m rocket jump, the tower zip-line drop, launch plates (`air_grace_t`), the Moon's gravity, vault drops (`_tick_mantle` calls `_on_landed(3.0)`), ladder and horse dismounts. Health is the owner's online (D-065), so the owner's machine applies it. |
| Dive: zombies | API: Z:`external_push(v, seconds, by_player, weapon_id, land_damage)`:1956 and Z:`force_stagger()`:2283. Pattern to copy: the slide shockwave P:1884-1894 and PerkManager.`slide_hit`:1264 | knocks them back a little | build | `external_push` returns at once on a client's puppet (Z:1957) and is refused while a zombie is emerging, at a window or climbing (Z:1959); bosses take a third and no landing damage (Z:1961-1966). `force_stagger` does forward to the host (Z:2284-2287). A guest's dive therefore pushes nothing until a new zombie effect is added (NM:`on_zombie_effect`:481 knows ignite, ignite_sp, frost, stagger, crawl; `send_zombie_effect`:1038 carries two floats). |
| Prone by default | P:`_update_stance_input`:767 reads `GLSettings.values["prone_enabled"]`, default false (GLS:104); switch "Prone (hold Crouch)" in gravelight/ui/menu_settings.gd:216. Local player only (`is_local`), bots never | on by default, with a setting to turn it off | tune + migrate | Flipping the default does not reach an existing install: `save_settings` writes every key, so the owner's file holds an explicit false. Needs a revision key (the `bot_ee_help_rev` pattern, GLS:232-234) or a new key name. smoke_feel.gd:20, smoke_move_feel.gd:28 and move_rates.gd:38 set it false themselves. Prone is not replicated (remote players see a crouch, T-046). |
| Dive: bots | Bots move through `BotLocomotion` on the shared controller (`P:drive_bot`:554; bots.json `"locomotion": "v2"`). Slide decision: gravelight/bots/bot_locomotion.gd:1323-1328 (`_straight_ahead()`, `_chaser_behind()`, cooldown). Wall-run guard: P:`pk_illegal_landing`:1621 + `_pk_legal_pos` | only where safe, nav guards like the wall-run's | build | Bots get up from a crouch by pressing crouch (bot_locomotion.gd:1322) but nothing gets a bot out of prone. A bot landing check can copy `mantle_land_ok` (bot_locomotion.gd:1385). The legacy `BotMoveAdapter` (bot_move_adapter.gd:732, own 45 / 8 m/s2) is only used with `"locomotion": "v1"`. |

### §3 Camera

| Item | Exists today (file:function:line, value, data key) | Target ("Heavy") | Verdict | Notes and risks |
|---|---|---|---|---|
| FOV default | GLS:69 `"fov": 80.0`; mirrored from the hub's `fp_fov` 80 (core/settings.gd:13, data/settings_defaults.json:31); read every camera update P:2453 | 80 | keep | It is the VERTICAL field of view (Camera3D keep-height is never changed): 80 is 112 deg across at 16:9, 110 is 137 deg. |
| FOV range | Sliders 65..110: gravelight/ui/menu_settings.gd:123, gravelight/ui/pause_menu.gd:654, data/settings_page.json:29 | 65 to 110 | keep | No clamp where it is read (P:2453). |
| FOV pipeline | P:2452-2458: `setting x weapons.fov_mult() + sprint_fov_deg x sprint blend + carry_fov`, x slide `fov_mult` 1.09, eased with `_ease60(12)`, + `_fov_punch` | sprint kick stays | keep | Worst case camera FOV at setting 110: (110 + 6) x 1.09 = 126 deg. |
| Separate viewmodel pass | No second camera. One Camera3D (P:274-279, near 0.01, far 400). The gun and arms hang under it in `Rig` (WH:`_build_viewmodel`:1804), on render layer 20 (`VM_LAYER`, WH:1792, `_set_vm_layer`:2327). WH:`_update_rig_scale`:2683 scales the rig `(k, k, 1) x compress` every frame: `k = tan(camera fov / 2) / tan(viewmodel_fov / 2)` (weapons.json `feel.viewmodel_fov` 54) is exactly a 54 deg projection at any camera FOV, and `compress` 0.25 (`VM_COMPRESS`, WH:1793; optional data key `feel.viewmodel_compress`) pulls the whole rig to within about 0.25 m of the eye, inside the 0.35 m capsule (D-062, T-047) | own camera and FOV, never through walls, no stretch at high FOV, works on Forward+ and Compatibility, cost measured, flashes / casings / watch light and line up | keep and extend | The two goals (own FOV, no wall clipping) are already met by a transform trick that needs no shader and runs on both renderers. Pinned by test_ads_alignment.gd:102-112 (FOV 65 / 80 / 110 x compress 1 / 0.25 / 0.1) and :115-124. Known gaps to close, section 4. |
| Head bob | P:2399-2413. Phase = P:`step_phase`:2538 (`_step_count + _step_dist / stride`), the same counter that fires the footstep (P:752-758), so the bob crosses zero on every footfall. MV `camera` bob_walk 0.012 m, bob_sprint 0.032, bob_crouch 0.006, bob_side 0.45, bob_roll_deg 0.35, bob_ads_mult 0.25 | synced to footsteps, tune | keep, tune values | Literals in the path: STRIDE 2.1 m (P:30), ease rate 8 (P:2407), speed clamp 1.3 (P:2406), the 0.5 factors (P:2411, 2413). The gun's own bob is separate (WH:2418-2427, all literals: §4). |
| Landing dip | Impulse P:`_on_landed`:866-867, spring P:2386 (TickSpring, w 14, damping 1.0, both literals). MV `jump.land_head_dip` 0.012 m per m/s over 1.5 m/s, `land_head_dip_max` 0.12 | springy, bigger with fall speed | extend | Already scales with fall speed. It is critically damped (no overshoot), so not "springy". The impulse factor 30 (P:867) against w 14 makes the real peak 0.79 x the data value: the "0.12 m" cap is 9.5 cm, a standing jump dips 2.6 cm. No setting scales it. Skyhook `safe_landing` skips it. |
| Strafe roll | P:2433-2435; 1.5 deg at full walk strafe, eased at 8 /s (exact exponential); MV `camera.strafe_roll_deg`, `roll_rate` | ~1.5 deg | keep | Clamped at walk speed, so a sprint strafe rolls no further. |
| Camera recoil separate from gun recoil | Three separate channels since T-046. (1) aim pattern: WH:`_apply_recoil_pattern`:2817 -> P:`apply_recoil_pattern`:2498 moves the aim itself and pools `(1 - keep)` of it, returned by P:`_tick_recoil_recovery`:2510 (exact exponential, after `recover_delay`), less what the player already pulled down (P:400-401). (2) camera punch: WH:`_shot_feedback`:2759 -> P:`kick_camera`:2482 with keep 0, a spring on the head (`_rk`, P:2380), never on the aim. (3) gun kick: WH:`_vm_kick`:2772 | separate, smooth return to where you aimed, no drift after a burst | keep (1)-(3), tune data | Separation exists. The "no drift" part is NOT met by today's data: weapons.json `recoil.classes.*.keep` is 0.15..0.45 (mg42 0.5), so 15..50 % of a burst's climb stays in the aim by design. Heavy needs `keep` 0 (data), or the rule changed. Yaw: the pool returns it but the mouse payback only counts pitch. `add_recoil` (P:2475) keeps 35 %. `feel.cam_keep` in weapons.json is dead data (never read). |
| Reduce camera motion | Not built. `screen_shake` (GLS:105, P:`shake_setting`:2531) scales shake and FOV punch to zero but bob, bob roll, strafe roll and wall-run roll only down to 40 % (`bob_scale = lerpf(0.4, 1.0, ...)`, P:2408). `reduce_motion` (GLS:106) is menus only (its help text says so, menu_settings.gd:484). `camera_sway` (GLS:107) is the flight's roll only | a setting that scales bob, roll and dip to zero | build | New GLS key + rows in menu_settings.gd (Accessibility, line 482) and pause_menu.gd. Apply in `_update_camera` to: `bob_scale` P:2408, landing dip P:2419, slide dip / tilt P:2396 and 2444, mantle dip P:2419-2421, `_punch_roll`, `_wr_roll`. Model for its test: test_menu_rework.gd:378-382 (the `reduce_motion` key exists, is off by default, is in no graphics preset). |

---

## 2. Unit conversions

Ground model today (P:673-683), per 60 Hz tick:
- stick held: `rate = max(target_speed, speed) / accel_time`, x `turn_boost` while `velocity . wish < 0`;
- stick released: `rate = max(walk_speed, speed) / decel_time`;
- `velocity = move_toward(velocity, wish x target_speed, rate x dt)`. No friction while the stick is held.

| | Classic today | Same thing in the target's units | Heavy target | Same thing in today's units |
|---|---|---|---|---|
| Start to walk | `accel_time` 0.12 s (measured 7 ticks to 95 %) | 4.5 / 0.12 = **37.5 m/s2** | 50 m/s2 | 4.8 / 50 = **0.096 s** (6 ticks) |
| Start to sprint | 0.12 s (7 ticks) | 6.8 / 0.12 = **56.7 m/s2** | 50 m/s2 | 7.0 / 50 = **0.14 s** (8 ticks): slower than today |
| Start to crouch / ADS / prone | 0.12 s each | 20.0 / 22.5 / 9.2 m/s2 | 50 m/s2 | 0.06 / 0.058 / 0.024 s |
| Strafe reversal | 12 ticks measured | 37.5 x 1.6 = 60 m/s2 while braking | not stated | 50 x 1.6 = 80 if `turn_boost` stays; a flat 50 without it is softer than today while braking |
| Stop from walk | `decel_time` 0.17 s, 0.38 m analytic (11 ticks / 0.35 m measured) | constant 26.5 m/s2 = **friction 5.9 /s with stop-speed 4.5 m/s** | friction 8 | see below |
| Stop from sprint | 15 ticks / 0.70 m measured | exponential (5.9 /s) down to walk speed, then 26.5 m/s2 | friction 8 | see below |

"Friction ~8" has four readings (computed, stop = under 0.05 m/s, from Heavy's 4.8 and 7.0):

| Reading | Walk stop | Sprint stop | Against today |
|---|---|---|---|
| (i) 8 /s with stop-speed = walk speed: today's formula, `decel_time` = 1 / 8 = 0.125 | 8 ticks, 0.26 m | 11 ticks, 0.50 m | crisper; fits "fast stop"; a data-only change |
| (ii) 8 /s with a Quake-style stop-speed of 2.5 m/s | 12 ticks, 0.38 m | 15 ticks, 0.62 m | about equal to today; needs a new key |
| (iii) 8 /s pure exponential, no stop-speed | 32 ticks (0.53 s), 0.52 m | 35 ticks, 0.75 m | slower than today; fails smoke_move_feel.gd:170 (14 ticks) and smoke_feel.gd:125 (18 frames) |
| (iv) 8 m/s2 linear (the unit the slide's `friction` 7.5 uses) | 0.6 s, 1.44 m | 0.88 s, 3.1 m | ice |

Recommendation: reading (i). Heavy = `accel_time` 0.096 and `decel_time` 0.125 reproduces "50 m/s2 to walk, friction 8"
with no code change; only "flat 50 to sprint" needs a new key.

Air control. Today `air_accel` 5.0 is an acceleration in m/s2 toward the stick (6.5 for a human with
`parkour.air_accel_mult` 1.3, 12.5 / 16.25 with Skyhook Sekt), capped at take-off speed. A standing jump lasts 0.6 s, so
it gains 3.0 m/s (3.9 human). As a share of ground acceleration today is 5.0 / 37.5 = **0.13** (0.17 human; 0.09 against
the sprint's 56.7). "Air control 0.3" read as a share of the Heavy ground accel is 0.3 x 50 = **15 m/s2**: three times
today, walk speed reached 0.32 s into a jump. That contradicts "low". To stay as low as today in the Heavy units the
ratio is 0.10 (5.0) to 0.13 (6.5). The lead must pick the unit before a worker tunes it.

Jump. Today `jump_velocity` 4.2 with gravity 14.0: apex 4.2^2 / 28 = 0.63 m analytic, 0.67 m at the 60 Hz tick
(measured), 0.60 s in the air. For 1.0 m analytic: 5.29 m/s, 0.76 s in the air (about 1.04 m at the tick); 5.15 m/s
gives 0.99 m at the tick. Raising gravity instead changes zombies' and bots' jumps too (world.json, shared).

---

## 3. Facts for the contract

### 3.1 How data is loaded and whether it is live

- `GLData` (gravelight/autoload/data.gd) parses every table in `TABLES` once in `_ready` -> `reload()` (lines 29-36).
  `table(name)` (line 39) returns the stored Dictionary itself, not a copy.
- Player keeps two references taken once: `_cfg = GLData.table("player")`, `_mv = GLData.table("movement")` (P:252-253,
  remote / bot P:297-298). Nearly every number is read with `.get()` each tick, so **changing a value in place in
  GLData's dictionary is live on the next tick** with no further code.
- **`GLData.reload()` must not be used for presets**: it clears `_tables` and builds new dictionaries, so every cached
  reference goes stale (Player `_cfg` / `_mv`, BotBrain `_pcfg` bot_brain.gd:171, BotMoveAdapter `_pcfg` :82, NetMatch
  `_cfg`, weapon rows held by `WeaponInstance.data`). A preset has to be merged into the existing dictionaries.
- Tests swap in private copies: `_p.set("_mv", copy)` (test_move_feel.gd:26-27, test_parkour.gd:29-30). `Player._mv`
  must stay a plain settable Dictionary.
- Read once, not live:
  - Player: `max_hp` (P:259), starting `_stamina` (P:261), capsule radius 0.35 (P:265), `floor_max_angle`, camera
    near / far (P:276-277).
  - WeaponHolder: `_feel` is a merged COPY built by `feel_for` (WH:2647) at `_rebuild_gun` (WH:1902); `_hip`,
    `_hip_rot`, `_ads`, `_ads_rot`, `_reload_tilt`, `_sprint_style` (WH:1903-1907); `_recoil` cached per weapon id
    (WH:`recoil_cfg`:2803); `_zoom_cache` (WH:353-363). A live per-weapon tab must re-resolve these.
  - `GameState._g_base` is a `.duplicate()` of world.json `gravity` (game_state.gd:88-96): gravity is not live.
  - `BoundsGuard` derives its ceiling from `jump_velocity` once at map start (gravelight/world/bounds_guard.gd:180-187).
- Live already: WH reads MV each call for spread (WH:334-341), `ads_move_mult` (373), `sprint_out` (380),
  `sprint_reload` (398), `camera.inertia` (2852), `jump.takeoff_dip` (2878); `feel.viewmodel_fov` and
  `viewmodel_compress` every frame (WH:2687-2689).
- Settings read live from `GLSettings.values`: `fov` (P:2453), `prone_enabled` (P:767), `sprint_mode` (P:815, 824),
  `screen_shake` (P:2532), `lean_enabled` (P:2425), `invert_y` (P:397), sensitivities (P:348-350, 412).
  `smooth_motion` reaches the player through `apply_visuals` -> `set_smooth_view` (GLS:742-745, P:369).
- Speeds are split over two files: PJ holds walk / sprint / crouch / jump / slide / stamina, MV holds prone speed and
  everything about how speeds are reached.
- About 170 reads have the form `.get("key", literal)` and some literals no longer match the data (`air_spread_deg`
  fallback 4.0 against 2.5, `vault_depth` 0.9 against 1.2, `turn_boost` 1.0 against 1.6, `viewmodel_fov` 56 against
  54). The "no magic numbers" grep test needs a rule for these fallbacks.
- Dead data found: weapons.json `feel.*.cam_keep` (no reader), perks.json `fall_damage_immune` (no reader), PJ
  `slide_speed` / `slide_duration` (only fallbacks at P:1870 and 1876).

### 3.2 Hard-coded tunables in player.gd

Feel numbers a §2 / §3 worker will meet (line, value, what it is):

| Line | Value | What |
|---|---|---|
| 25-28 | 1.8 / 1.1 / 1.62 / 1.0 | stand and crouch capsule heights, stand and crouch eye heights |
| 30 | 2.1 | `STRIDE`, metres per footstep (bob and footstep cadence) |
| 257 | 46 deg | floor limit (T-291 depends on it) |
| 258 | 0.35 | floor snap length |
| 265 | 0.35 | capsule radius |
| 276-277 | 0.01 / 400 | camera near / far |
| 348 | 0.0022 | mouse radians per count |
| 349, 413 | 0.5 | ADS share at which ADS sensitivity applies |
| 407, 539 | 0.15 / 0.2 | look and move stick dead zones |
| 411 | `v x length(v)` | pad response curve (quadratic) |
| 412 | 2.8 | pad turn rate, rad/s |
| 414 | 0.55 | pad turn rate while aimed |
| 418 | 0.6 | pad aim-assist slowdown on an enemy (always on) |
| 420 | 480 | stick to gun-sway input |
| 618, 835, 845, 1453 | -0.3 | "forward" stick threshold (-0.2 at 1410) |
| 706, 938, 940 | -0.5 | downward stick-to-floor speed |
| 723, 1347 | 9 / 5 | slide camera blend rates |
| 855 | 1.5 | stamina refill, seconds per second |
| 867 | 1.5 / 30 | landing dip: fall-speed threshold, impulse factor |
| 869 | 0.4 | safe-landing gun dip share |
| 890 | 0.8 | crouch stride share |
| 936 | 0.2 / 1.0 | step hold cap, minimum speed |
| 1098 | +0.5 | "fast" run-up over walk speed (speed vault) |
| 1118 | 0.4 | share of a mantle spent rising |
| 1124, 1485, 1882 | 3.5 / 1.5 / 2.0 | gun dip sent on mantle, wall-run, slide |
| 1149 | 0.35, 0.7, 1.05, 1.25 | mantle probe heights |
| 1428 | 0.8, 1.5 | wall probe heights |
| 1980 | 12.0 | capsule height change, m/s |
| 2046-2049 | 0.25 / 2.5 / 0.5 | knockback seconds, lift, shake |
| 2380, 2386 | 1.0 / 14, 1.0 | recoil spring damping; landing spring frequency and damping |
| 2396 | 0.75, 0.25, 0.9 | slide dip wobble |
| 2406-2408 | 1.3 / 8 / 0.4 | bob speed clamp, bob ease rate, bob floor under the shake setting |
| 2419-2421, 2444 | 0.08 / 0.06 / 0.05 | mantle dip, pitch, roll |
| 2427-2428, 2444 | 5 / 0.35 / 0.12 | lean rate, lean offset in metres, lean roll |
| 2436 | 0.2, 6 | damage-roll decay |
| 2438, 2443 | 3 / 10 | flight roll and wall-run roll ease rates |
| 2446-2450 | 1.8 / 38 / 0.05 / 0.67 | shake decay, frequency, amplitude, noise mix |
| 2452, 2457 | 8, 14 / 12 | FOV punch decay; FOV ease |
| 2476 | 0.8, 0.2, 0.35, 10, 0.04, 0.4 | `add_recoil` split |
| 2485 | 88 deg | pitch limit |
| 2487, 2489 | 3 / 2.72 | minimum recoil spring frequency, impulse factor |
| 2523-2528 | 10, 0.6, 0.6 | damage punch |
| 2572-2573 | 0.15 | knife lunge seconds |
| 3004 | 0.22 | rocket-jump hold |

Also literal: footstep volume offsets (810, 868, 1126, 1484, 1576, 1881), the remaining mantle probe geometry
(1171-1232), parkour thresholds (1407-1467, 1537-1562), vacuum and interaction constants (2089-2147, 2274-2355),
take-hit and down tweens (2687, 2721-2722, 2806-2808).

### 3.3 Frame-rate-dependent updates

Physics runs at a fixed 60 Hz (the project sets no `physics_ticks_per_second`; `max_physics_steps_per_frame` is 4,
project.godot:56). The body is therefore identical at any render rate; only code under `_update_camera` (render rate
with smooth motion, P:`_process`:379) can differ by frame rate.

Render-rate dependent today (the only two found in player.gd):
- P:2436 `_punch_roll = move_toward(_punch_roll, 0, delta x max(0.2, abs x 6))`: an Euler step of an exponential decay.
- P:2452 `_fov_punch = move_toward(_fov_punch, 0, delta x max(8, abs x 14))`: the same.

Already frame-rate independent: TickSpring for recoil and landing dip (P:2380-2390, state on the 60 Hz grid);
`_ease60` (P:2464) for bob and FOV (P:2407, 2457); exact exponentials at P:597, 1072, 1982, 2414, 2435, 2438, 2443,
2514; linear `move_toward` steps at P:723, 1347, 1980, 2427; linear timers.

Tick-rate dependent (only visible if a test changes the physics tick, as `move_rates.gd --ticks=` does and as §9's
"controller at 30, 60 and 144 Hz" would):
- P:683 ground accel: the rate comes from the current speed while speed is over the target, so the sprint stop is an
  Euler exponential (computed 0.62 / 0.70 / 0.74 m at 30 / 60 / 144 Hz ticks).
- P:686 air accel; P:661-663 slide friction and slope.
- P:719 gravity, semi-implicit Euler: jump apex is about `v0^2 / 2g + v0 x dt / 2` (computed 0.70 / 0.665 / 0.645 m).
- Walk distance in 2 s: 8.80 / 8.77 / 8.75 m (computed).
- TickSpring itself is semi-implicit Euler at a fixed 1/60 s (`tick_spring.gd:19`), stable while frequency x H < 2.

So a 30 / 60 / 144 Hz controller test needs either a tolerance near 10 % or exact integration of the stop and the jump.

### 3.4 The player's states and where a dive hooks in

There is no state enum. The state is a set of flags and timers:
- life: `downed`, `last_stand`, `spectating`, `away`; `noclip`;
- carried: `carry != null` (ladder, zip line, horse, tank, jet): `_update_movement` is not called (P:517-520);
- scripted: `mantling` (P:601 returns into `_tick_mantle`:1327);
- stance and gait: `crouching`, `prone` (prone also sets `crouching`, P:806), `sliding`, `sprinting`, `wallrunning`;
- timers: `_lunge_t` (forced horizontal velocity), `_push_t` (outside push), `_step_hold`, `_coyote_t`, `_jump_buf`,
  `_slide_cd`, `_slide_queued`, `air_grace_t`; status effects in `_status` (move mult, no_ads).

Order inside `_update_movement` (P:581): intent 583 -> noclip 589 -> mantling 601 -> `_update_stance_input` 607 ->
jump buffer and coyote 614-616 -> mantle try 624-626 -> speed vault 628 -> `_pk_tick` 631 -> slide-jump / leave prone
/ stand 632-639 -> `_update_sprint` 640 -> target speed 641-649 -> horizontal by state 651-689 (sliding, else lunge,
else wall-run, else floor, else air) -> jump 693 -> wall jump 702 -> air hop and gravity 704-721 -> stance shape 722
-> move 732 -> step assist 737 -> landing 739-742 -> floor bookkeeping 743-751 -> footsteps 752-760.

Entry points:
- slide: `_start_slide`:1864 from `_update_stance_input`:780 (crouch pressed while sprinting, on the floor, cooldown
  over) and from `_pk_landed`:1615 (landing slide); ends in `_end_slide`:1898 or `_slide_jump`:1913;
- prone: `_set_prone`:802 from the 0.45 s crouch hold (P:789-794); left by crouch (P:773-775) or jump (P:634-637);
- mantle: `_try_mantle`:1092 from P:625 and P:628;
- wall-run: `_start_wallrun`:1473 via `_try_wallrun_start`:1451 via `_pk_tick`:1414; wall jump `_try_wall_jump`:1524.

Humans-only values are marked by code, not by data: `_pk_on()` (P:1381: local, not a squad bot, not player-bot mode,
MV `parkour.enabled`) gates the wall-run, wall jump, higher climb (P:1150, 1179), speed vault, landing slide, parkour
air control (P:686) and landing loss (P:874); `step.bots` false gates the step assist (P:921); `is_local` gates prone
(P:767). Tests force parkour on a bot-driven body with `pk_test`.

Where a dive (sprint + prone key) hooks in:
1. Input: a new `prone` action read in `_read_move_intent` (P:538-548) into new `MoveIntent` fields; bots fill them in
   bot_locomotion.gd:`_fill_intent`:1311.
2. Start: at the top of `_update_stance_input` (P:770), before the crouch branch, with the slide's own condition
   (`sprinting or (fast and sprint_held())`, on the floor, a dive cooldown): `_start_dive(wish)`. Not sprinting: the
   prone key toggles `_set_prone`.
3. Arc: a `diving` branch at the head of the chain at P:651, holding the dive direction and speed; take-off speed set
   in `_start_dive`; gravity is the existing P:719.
4. Blocks while diving: jump (P:693), mantle (P:624), speed vault (P:628), wall-run (P:1453), wall jump (P:702), air
   hop (P:709), sprint (P:845), step assist (P:736), rocket jump (P:2984-2998).
5. No shooting: add the dive and the get-up to `fire_block` and `mantle` in `_gather_intent` (P:476-477); WH already
   buffers the press (WH:810).
6. Landing: in the landing block P:739-742 or `_on_landed`:860: `_set_prone(true)`, the get-up timer, fall damage,
   the zombie knock, the thud. `_update_stance_shape`:1955 already eases to the prone capsule and eye.
7. Resets: `begin_carry`:1715, `down`:2700, `respawn_at`:2825, `_try_mantle`:1110, `try_rocket_jump`:2992.

### 3.5 Input actions and free buttons

| Action | Keyboard | Pad | Source |
|---|---|---|---|
| crouch (label "Crouch / slide") | C | B | input_defaults.json:23-26 |
| sprint (hold or toggle, `sprint_mode`) | Shift | left stick click | :27-30 |
| jump | Space | A | :19-22 |
| prone | none (hold crouch 0.45 s, behind the setting) | none | P:789-794 |

- **Free pad buttons: none.** A, B, X, Y, both shoulders, both stick clicks, Start, Back and all four D-pad
  directions are bound; both triggers and both sticks are bound. X already carries reload and use (P:461-462) and
  D-pad left carries rocket jump and minimap zoom (gated by `RocketJump.local_armed`).
- Actions with no pad default today: lean left / right, weapon 1-3, visor, bot mode, gesture wheel, quick chat, chalk
  mark, dev console, three jet actions.
- Free keyboard keys (not in input_defaults.json, and no hard-coded `KEY_` use in gravelight/, ui/ or core/ outside
  menus): K, L, M, O, P, F1-F5, F7-F12. Alt and Caps Lock are bound to jet-only actions. Ctrl is the scoreboard.
  F1 is free, as the work order hoped.
- The other game mode's table (`data/input_defaults.json`, loaded by `core/input_setup.gd`) shares one InputMap.
  Gravelight replaces the same-named actions when it activates (GLS:`apply_input_defaults`:390), but the other
  mode's own actions stay registered: `gadget` on K, `weapon_4`..`weapon_8` on 4-8, `dash` on R, `walk` on V,
  `super_sprocket` on T. No Gravelight code reads them, so a new Gravelight action must simply not reuse those names.
- The loader knows only LEFT / RIGHT / MIDDLE mouse buttons (GLS:6), so thumb buttons cannot be a default.
- Pad dive: the slide starts on the crouch press (P:779-780), so "hold B to dive, tap B to slide" would delay or
  convert the slide. Options that leave the slide untouched: a chord (for example B while jump A is held), or a dive
  out of the first frames of a slide if B is still held. This is a design call for the lead.

### 3.6 Online replication of player state

- 30 Hz unreliable: position, yaw, pitch and one flags byte (NM:`_put_state`:373-379). Client to host is 25 bytes
  (NM:405), host to clients 22 bytes a row (NM:1094), fixed layout. No protocol version check was found in
  gravelight/autoload/net.gd.
- **The flags byte is full**: PF_CROUCH 1, PF_SPRINT 2, PF_ADS 4, PF_RELOAD 8, PF_FLOOR 16, PF_DOWNED 32, PF_SPECTATE
  64, PF_COOK 128 (NM:24-33), built in NM:`local_flags`:382-400. Crouch is `crouching or sliding`; prone shows as
  crouch because `_set_prone` sets `crouching`.
- The puppet: P:`_remote_tick`:2892 sets position, yaw, pitch, head height (crouch or stand only, P:2901) and calls
  `RemoteBody.update_pose` (gravelight/player/remote_body.gd:1011), which decodes crouch, sprint, reload, cook, ADS,
  downed. It never reads PF_FLOOR and has no prone, slide or dive pose.
- Movement is the owner's: the host takes a client's position as sent. Health is the owner's (P:`take_hit`:2673-2676
  forwards). So the dive's arc and its fall damage need no host code.
- What a remote peer needs to show a dive, without changing the packet:
  1. a one-shot event on the existing fire channel: WH:`_report_fire(kind, ...)`:710 -> NM:`on_fire`:435 (relayed to
     the other peers) -> P:`remote_fire`:2912 -> `RemoteBody.fire`:806. Kinds 0-4 are taken (bullet, projectile,
     stream, melee, throw). An older peer draws an unknown kind as a muzzle flash;
  2. a pose state: the pair PF_CROUCH + PF_SPRINT never occurs today (a sprint needs `not crouching`, P:845; a slide
     clears `sprinting`, P:1867), so it is a free code point for "prone or diving", split by PF_FLOOR. No new byte;
  3. a dive pose and a prone pose in RemoteBody (new).
- Host-decided results a dive touches: the zombie knock (new zombie effect, see the audit row). Bots are simulated on
  the host and use the same `local_flags`.

---

## 4. Viewmodel pass options

Renderer: Forward+ on desktop (`renderer/rendering_method="forward_plus"`, project.godot:66), Compatibility on the web
(`renderer/rendering_method.web="gl_compatibility"`, :67; `GLSettings.is_compat()` GLS:536). The web preset has no
anti-aliasing, 85 % bilinear scale and none of SSAO / SDFGI / SSIL / SSR / volumetric fog (GLS:43-44).

What draws the viewmodel today:
- shaders: `assets/materials/shaders/weapon.gdshader` (every downloaded gun, through
  `gravelight/weapons/weapon_shader.gd`), `assets/materials/shaders/arms.gdshader` (arms, through
  `gravelight/weapons/arms.gd:84`), `assets/ours/wonder/shaders/wonder_body.gdshader`, `wonder_glass.gdshader`,
  `wonder_fluid.gdshader`, `wonder_glow.gdshader` (through `gravelight/weapons/wonder_look.gd:30`);
- plain `StandardMaterial3D` for the procedural parts: `weapon_models.gd:202` `base_mat` and :217, :2483,
  `m1911_kit_models.gd:49`, `weapon_cosmetics.gd:304, 319`, the Totenglocke and Undertow parts, the muzzle flash mesh;
- every viewmodel mesh has `cast_shadow` off (weapon_glb.gd:297, 523; weapon_models.gd:151, 487, 2390, 2405, 2453);
- the muzzle flash light is a world-space OmniLight3D placed 0.6 m ahead of the TRUE muzzle (WH:2632) with a cull
  mask that excludes layer 20 (WH:1821): it lights the world and, on purpose, not the gun;
- casings, dropped magazines, tracers, smoke and the flame stream are world objects on layer 1 spawned at the
  un-compressed position (WH:`_vm_world`:2712, `_muzzle_world`:2728, `_eject_casing`:2165-2193). A uniform scale about
  the eye keeps their pixels on the gun's;
- the one light that lives in the compressed space (the Nachtglas glow) needs range x compress and energy x
  compress^2 by hand (WH:1957-1960, 2603-2606);
- other cameras hide the viewmodel through layer 20 (`jet_camera.gd:59`, `tank_camera.gd:117`,
  `gravelight/ui/trailer_commands.gd:50-57`); smoke_sherman.gd:640 pins the mask after leaving the tank.

The engine statements in this table are from the Godot 4.x renderer as documented up to 4.4; they were not re-tested
on 4.7.2 in this audit.

| Option | Works on both renderers | What it breaks here |
|---|---|---|
| (a) SubViewport + its own Camera3D on layer 20 | yes | A second 3D pass with its own shadow atlas, MSAA / FXAA / FSR chain and environment: `GLSettings.apply_visuals` only configures the root viewport (GLS:716-730, `_apply_scale`:753). A transparent 3D viewport does not carry glow, SSAO, SSR, TAA or FSR2 cleanly, and the map's fog and the LookPost canvas grade (gravelight/world/look/look_post.gd, layer 5) would have to be re-applied after compositing or the gun is tonemapped twice. No depth is shared, so casings, smoke, tracers and the first-person flash drawn by Effects (WH:2342-2344) can never pass in front of the gun, and the flash light / Nachtglas rules must be redone. The three cameras that hide layer 20 would have to hide an overlay instead. Cost was not measured (no rendered run in this audit). |
| (b) a second camera in the same viewport | no | Godot draws one current Camera3D per viewport and has no depth clear between cameras. A mid-frame depth clear needs a CompositorEffect, which the Compatibility renderer does not run. In practice (b) collapses into (a). |
| (c) depth-range and FOV trick | yes | In a vertex shader it must be added to all six shaders above and cannot be added to the StandardMaterial3D parts without converting them, and Godot 4.3+ uses reversed depth, so the squash must be written for it. |

**Recommendation: (c), in the form the game already has.** `_update_rig_scale` is the same trick done in transform
space: `(k, k, 1)` is an exact own-FOV projection and the uniform `compress` is the depth-range squeeze. It needs no
material change, runs identically on Forward+ and Compatibility, costs nothing extra and is under test. Do not add a
second camera. Close its measured gaps instead:

1. **Lean and low stances.** Leaning moves the eye 0.35 m sideways (P:2428), to the capsule's edge, where a wall can
   be nearer than the compressed gun. Crouched and prone the eye is 0.10..0.15 m under the capsule top. The wall pull
   (WH:`_tick_wall_pull`:2735) only probes along the view. The new dive and prone-by-default make this common: capture
   it, then widen the wall pull or lower `compress` for those poses.
2. **Bodies.** Zombie arms and teammates are not held outside the capsule the way walls are.
3. **Shading at high FOV.** The silhouette is exact, but the rig is physically stretched by `k` (1.25 at FOV 65, 1.65
   at 80, 2.80 at 110, 3.85 at the 126 deg worst case), so normals and highlights are those of a gun that much wider
   than deep. If captures at 110 show it, a per-shader fix is local to the lighting normal.
4. **The gun is not lit by its own flash** (cull mask, WH:1821). If the reference look wants it, add a second light in
   rig space using the Nachtglas rule (range x compress, energy x compress^2). The wristwatch's lume follows the same
   rule.
5. **Near plane 0.01 with far 400** (P:276-277) is what lets the compressed gun sit so close. If the web build's
   depth buffer is a plain 24-bit one, that is roughly 6 cm of depth resolution at 100 m (computed, not observed).
   Look for z-fighting on the web build before lowering `compress` further.
6. "Measure the cost" then means: measure that the existing path costs nothing extra, and measure any light added.

---

## 5. Collision map (who needs which part of player.gd)

| Region of player.gd | §2 controller, dive (T-351) | §3 camera (T-352) | §4 gun springs (T-353) | §6 shove, shield, lunge (T-355) |
|---|---|---|---|---|
| state vars 78-245 | adds dive state | adds spring state | none | adds shield / shove state |
| `_ready` 248-291 (camera 274-279) | none | near / far if changed | none | none |
| `_process` 379-389, `_apply_look` 392-401, `_pad_look` 406-423 | none | owner (recoil payback 400-401) | reads `take_frame_look` 434 | lunge magnetism would turn the view here |
| `_gather_intent` 449-480 | `fire_block`, `mantle` keys for the dive | none | reads the dict in WH:`tick` | new `shove`, `check_watch` keys |
| `_read_move_intent` 538-548 + move_intent.gd | owner (prone key) | none | none | none |
| `_update_movement` 581-760 | owner | none | none | none, if the hooks below exist |
| target speed 641-649 | owner (speeds) | none | none | shield slow multiplier |
| horizontal chain 651-689 | owner (dive branch, accel) | none | none | `_lunge_t` branch 668-670 (exists) |
| `_update_stance_input` 766-799, `_set_prone` 802 | owner | none | none | none |
| `_update_sprint` 823-855 | owner (stamina data) | none | none | shove stamina cost; no sprint with a shield |
| `_on_landed` 860-886 | owner (fall damage, belly landing, 870-878) | lines 865-867 only (shake, dip impulse) | receives `weapons.on_landed` 869 | none |
| step / mantle / parkour 905-1637 | owner (gates only) | none | reads `mantle_k` 1359 | none |
| `_start_slide` .. `slide_fire_ok` 1864-1945 | owner | none | none | none |
| stance shape 1949-1998 | owner | none | none | none |
| `apply_status` .. `apply_knockback` 2002-2049 | none | none | none | a shield slow can be a status with no edit here |
| `_update_camera` 2375-2458, `_ease60` 2464 | dive camera pose: ask §3 | owner | reads camera fov and offsets | camera kick through the public calls only |
| `kick_camera` .. `_damage_punch` 2475-2528 | none | owner | caller (WH:2759, 2827) | caller |
| `step_phase` 2538-2545 | none | owner | reads (WH:2422) | none |
| `lunge_toward` 2567-2573 | none | none | none | owner |
| `take_hit` 2670-2698 | calls it for fall damage | `_damage_punch` | none | shield absorb must sit before `filter_hit` 2682 |
| `begin_carry` 1715, `down` 2700, `respawn_at` 2825 | clears dive state | none | none | clears shield state |
| `_remote_tick` 2892, NM `local_flags`, RemoteBody | dive / prone pose | none | none | shield / shove pose |

Lines several sections want at once: `_gather_intent` 463-478, the speed multipliers 648-649, `_update_sprint` 845
and the private `_stamina`, `_on_landed`, `take_hit`, the var block, the three reset functions.

What §4 reads from the player today (so the contract can freeze it): `velocity` (WH:2854), `horizontal_speed()`
(WH:341, 2420, 2840), `is_on_floor()` (WH:2419), `step_phase()` (2422), `crouching` / `sliding` / `prone` (WH:336,
2415, 2825, 2842), `mantle_k()` (2864), `take_frame_look()` (872), `camera.fov` and `h_offset` / `v_offset` (2686,
2696), `air_spread_deg()`, `carry_spread`. It gets `sprinting` through the intent (P:474). It writes through
`kick_camera`, `apply_recoil_pattern`, `add_recoil`, `lunge_toward`. The player calls into it: `on_jump` (P:699, 715,
1575, 3021), `on_landed` (P:869, 1124, 1485, 1882), `instant_sprint_out` (881), `tick` (526, 2767), `bot_view_tick`
(577), and reads `move_mult()`, `ads_move_mult()`, `ads_t`, `fov_mult()`, `fire_pending()`.

Missing for §4's new poses: there is no public reading of the wall-run side (`_wr_n`, `_wr_roll` are private), of a
dive or of the get-up. Missing for §6: no public stamina call, no speed-multiplier hook, no hit-absorb hook, and
`take_hit` ignores its `_source` argument (needed for "hit from behind breaks the shield").

---

## 6. Open questions and surprises

1. **No fall damage exists for players**, yet the work order says "fall damage rules apply" and Blastproof Bock's
   text and data already promise immunity. Scope (dives only, or every fall) is a balance call with wide reach.
2. **A 1 m jump breaks two guards**, not just two tests: the sills of Map 0's wreck are designed to sit above a jump,
   and anything 0.5..0.9 m high would be cleared without the mantle's map-escape checks.
3. **"Friction ~8" and "air control 0.3" are ambiguous**, and the literal readings give a slower stop and three times
   the air control: the opposite of "fast stop" and "low".
4. **Aim does drift after a burst today, by design** (T-046: "partly recovered"): `keep` 0.15..0.5 per class.
5. **The viewmodel already has its own FOV and wall protection.** A literal second camera would be a rewrite of a
   working, tested system.
6. **FOV numbers are vertical**: the default 80 is already 112 deg across.
7. **Prone's default cannot simply be flipped**: saved settings files pin it false.
8. **Aim-assist slowdown is already on for every pad player**, hard-coded (P:416-418). §9 asks for a hook that is off
   by default: taking that literally removes something pad players have today.
9. **The Screen Shake slider at 0 leaves 40 % of the bob and roll** (P:2408), and nothing scales the landing dip.
10. **The landing dip's data value is not its size** (real peak is 0.79 x), and its spring constants are literals.
11. **Every pad button is taken, there is no prone action, and the flags byte is full.**
12. `feel.cam_keep`, `fall_damage_immune` and PJ `slide_speed` / `slide_duration` are dead data.
13. Balance: Heavy walk (4.8) equals the zombies' run tier (4.8); today's walk is under it.
14. Tests that pin Classic numbers and need a preset rule: test_feel_u02.gd:58-65 and :109, smoke_move_feel
    (all `_check` thresholds), smoke_feel.gd:119-125, 143, 167, 270, test_trapped_pilot.gd:49-57,
    test_ads_alignment.gd:94-124, test_movement_perf.gd:151-242, test_move_feel.gd:68-77.

## Appendix: decisions that must not regress

- **T-046** (DECISIONS.md:431): movement numbers in MV; 0.12 s start and 0.17 s stop; weak, capped air control with no
  bunny-hop gain; landing shake and dip by fall height; fire or ADS cancels a sprint and the press is buffered to the
  class sprint-out, never eaten; Hold resumes after 0.25 s, Toggle needs a press; sprint turn 0.78 x and +6 deg FOV;
  ADS-walk 60 %; recoil = deterministic pattern, separate from the camera punch and the gun kick; mantle guards
  (barricades, doors, navmesh, zones); hip fire from half-way through a slide; prone behind the setting, not replicated.
- **T-083** (DECISIONS.md:508): SMGs and pistols start and keep a reload while sprinting (MV `sprint_reload`,
  WH:`sprint_reload_allowed`); other classes are interrupted unless they wear the Paratrooper Sling; the sprint-out
  still gates the first shot; the gun keeps 35 % of the sprint pose under the reload. Guard: test_reload_sprint (10).
- **T-236** (DECISIONS.md:844, docs/u15/t236_movement.md): step assist to 0.4 m with the eased eye, off for bots;
  coyote 0.1 s and jump buffer 0.12 s; `turn_boost` 1.6; eye height, bob phase and slide blend interpolated between
  ticks; walk 4.5 and sprint 6.8 were left alone "so the chase balance holds"; fall gravity ships at 1.0.
- **T-256** (DECISIONS.md:886, docs/perf/movement_perf_2026-11.md): camera recoil, landing dip, gun kick, sway,
  inertia and the pad's turn give the 60 FPS result at every frame rate (TickSpring, `_ease60`, per-frame pad look);
  no tunable moved. Guard: test_movement_perf.gd:64-242, `tools/move_rates.sh`.
- **T-292** (DECISIONS.md:982): humans-only parkour through `_pk_on`; wall-run and wall-jump rules; climb to 2.0 m;
  speed vault; landing slide; air cone 2.5 deg; the chain-landing guard that returns a landing in a shut zone, outside
  every zone or 1.8 m over the navmesh; trick-shot pay by the host. Guard: test_parkour (12).
- **T-294** (DECISIONS.md:986): perk climbs (Marathon Malt 3.0 m, Skyhook Sekt 3.5 m, `PerkManager.stat_max`), never
  over the map's edge or into a shut zone; Rocket Man on its own action sharing D-pad left with the minimap zoom.
  Guards: test_t294_climb (8), test_t294_rocket_man (10).
- Also load-bearing here: **T-133** (camera and viewmodel at the render rate, DECISIONS.md:648), **T-291** (stairs on
  Jolt, DECISIONS.md:980), **T-047 / D-062** (sights on the centre ray; rig scale and compression, DECISIONS.md:427).

Movement tests and what they pin: `test_move_feel.gd` (step assist, coyote, buffer, turn boost, fall gravity, stairs
on both engines), `test_parkour.gd`, `test_t294_climb.gd`, `test_feel_u02.gd` (sprint-out per class, ADS time, recoil
recovery, bloom, crouch ease at 30 / 144 fps), `test_reload_sprint.gd`, `test_movement_perf.gd`,
`test_ads_alignment.gd`, `test_perk_skyhook.gd` (air_accel_mult 2.5, safe landing), `test_external_push.gd` (zombie
push, fling, kill plane), `test_gravity_scale.gd`, `test_trapped_pilot.gd`, `test_horse_gait.gd:131-132` and
`test_horse_boss.gd:123, 139` (relative to the player's speeds). Smokes: `smoke_move_feel`, `smoke_feel`,
`smoke_ladders`, `smoke_tower_zip`, `smoke_t294_climb`, `smoke_rocket_man`.
