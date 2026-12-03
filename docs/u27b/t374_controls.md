# T-374: flight controls (the keys on the screen, the keyboard, ground avoidance)

Branch `u27b-2-controls`, base d5d97d38. Owner's words: "its not clear how to drop bombs or change view. key board
controls feel slightly off and have a setting for ground avoidence system."

## DECISIONS paragraph (for the lead to paste as T-374)

**T-374 Flight controls (UPDATE 27b section 2).** One flight module, `JetControlsMod` (jet_controls_mod.gd, the
`jet_mod` of `data/gravelight/jet_controls.json`), owns three things.

**The key strip.** `JetKeyHints` is a strip down the right edge of the jet HUD. Each row reads `[key] what`, and the key comes from the live binding (the pad's names on a pad). The rows, in order: drop bomb (count), bomb sight, change view, missile (count), weapon mode, auto-land, assist level, airbrake, hold to eject, bot mode. A row dims when it can't be used, and rows are rebuilt every 0.25 s, not every frame. Other sections add rows with `JetKeyHints.add_row(flight, id, action, label, when)` (the contract). The setting `jet_key_hints` is always / first (the first three flights) / off. The view key says "VIEW: COCKPIT" or "VIEW: CHASE" for 2 s, a bomb with none left says NO BOMBS LEFT, and the bomb row pulses once a flight the first time the dead are under the bomb sight. `howto_text` is rewritten by level, for pad and keys.

**The keyboard.** Keys ramp in and out at an exact rate per level. On Easy and Assisted a key turn steers the aim, which leads the nose at the turn rate of a fixed bank (`key_bank_deg`). On release the jet levels on the heading it reached, with a damped roll-out and no swing back to the old mouse aim. On Direct with the assist on, a bank the pilot sets is held. The setting `jet_keys_w_climbs` swaps W/S. Q/E slip the nose without rolling. Shift/C throttle and B airbrake are unchanged; they are clear of the bomb on the right mouse button.

**Ground avoidance.** `JetGcas` (jet_gcas.gd), with the setting `jet_ground_avoid` = level (auto on Easy and Assisted, warn on Direct) / auto / warn / off. It predicts the height lost rolling level and pulling out at the G the jet can pull now. It checks that against a 16-step ground profile along the path, built from one ray a tick. On auto it rolls level, pulls, adds power and hands back climbing, with the aim left on the nose (on Easy, the height where the climb levels out is held). On warn it calls PULL UP with a tone, timed for a 1 s reaction. Off does nothing and also turns off the instructor's floor. It stands aside on the ground, before the flight has measured its height, while the auto-land flies, with the gear down within 1.5 km of the strip, and over the strip itself. Level flight at 30 m and a bombing dive the pilot pulls out of never trigger it.

Outside the contract: settings.gd (three settings declared, or they are not saved), menu_settings.gd (three rows), and jet_assist.gd `easy_aim`. That last one adds the key branch, plus an early return while the auto-land flies. Without the return, Easy's height hold rewrote the aim and the auto-land handed back with "YOUR JET": a T-363 x T-364 interaction that keys-only Easy pilots hit.

## Numbers, before and after (keys only, scripted press and release, 60 Hz unless said)

| | before (d5d97d38) | after |
|---|---|---|
| Easy, D held 2 s, heading gained | 32 deg at release, ran on to 94 deg | 17.2 deg at release, 22.4 deg at wings level, 22.4-22.6 deg 3 s later |
| Easy, swing back after release | n/a (ran on) | max 0.4 deg (target < 3) |
| Easy, bank overshoot on release | n/a | 2.4-3.0 deg (target < 5); peak bank 66 deg |
| Assisted, D held 2 s | rolled through 180 deg and the turn was undone (-0.3 deg) | 23.4 deg at release, 30.5 deg at wings level, 30.4-30.5 deg 3 s later; overshoot 1.8-3.9 deg |
| 30 / 60 / 144 Hz, heading kept | | Easy 23.21 / 23.14 / 23.28 deg; Assisted 30.90 / 30.98 / 30.90 deg |
| Direct, bank set then let go | 44 deg drifted to 51-54 deg | 46-48 deg held at 47-50 deg |
| Easy, S held 2.5 s | +155 m run-on after release | climb 21.9 m/s, +32 m after release, overshoot 0.7 m, settles within 0.6 m |
| Ramps | instant | exact at 30 / 60 / 144 Hz (0.25 s in, 0.15 s out on Easy) |
| Q/E slip | Assisted: 20 deg bank, nose -0.6 deg | Assisted: nose -8.4 deg, bank 1.6 deg; Direct: nose -8.3 deg, bank 0.2 deg |
| Keys-only Easy circuit with the auto-land | did not land (L toggled off, then "YOUR JET") | 5 of 5 seeds land; ground avoidance acts 0 times |
| Ground avoidance, auto, 27 dives (3 levels x 20/45/70 deg x 400/600/850 km/h, 150-500 m) | (none) | no crash; lowest clearance 14.1 m (target > 5); from 500 m lowest 21.6 m |
| Warn lead over the last possible pull | (UPDATE 23's look-ahead) | 1.47 / 1.54 / 1.42 s (target >= 1 s) |
| 28 deg hillside in level flight | | cleared on every level |
| Inverted / knife-edge entries | | recover, lowest 29-81 m |
| Engines out (Direct) | | acts and warns, lowest 10.8 m, best climb 0.6 deg (no climb promised) |
| Level at 30 m, bombing dives pulled out, pointed landings, take-off | | 0 acts, 0 warns |

**How to read the heading row.** The brief's metric is "the heading gained is kept within 10 %, three seconds after release". The heading from the moment of release to wings level grows 5-7 deg on Easy and Assisted. That growth is physical: the jet is still banked about 70 deg while it rolls out. The tests measure the course at wings level, which then holds within 10 % (in fact within 1 %), with a swing back under 3 deg. If the owner wants "what you see at release is what you get", lower `key_bank_deg` (less bank, less run-on, a slower turn). Don't add a lead that ends the turn early: that is what made the old Easy turn hunt.

**Per-frame cost.**
- Ground avoidance: 56-126 µs a tick, one ray a tick (the profile is refreshed a step at a time, and fully near the ground).
- Key steering: a few float ops a tick.
- The strip: rebuilt every 0.25 s (2-93 µs) and drawn from cached strings.
- No allocation per tick: the module lookup walks the flight's own list, the landing mod is looked up once a flight, and the mode is cached on the setting and the level.

## Tests and smokes
- `test_u27b_controls` 8/8, `test_u27b_gcas` 13/13, `test_u27b_key_hints` 8/8.
- Kept green, one file at a time:

  | file | passing |
  |---|---|
  | test_t295_flight | 20 |
  | test_u23_flight_model | 20 |
  | test_u23_flight_profile | 12 |
  | test_u23_instructor | 7 |
  | test_u23_jet_camera | 9 |
  | test_u23_jet_damage | 11 |
  | test_u23_jet_gunnery | 7 |
  | test_u23_airfield_lights | 16 |
  | test_u23_nights | 14 |
  | test_u23_ho229_model | 17 |
  | test_u27_assist | 26 |
  | test_u27_assist_random | 1 |
  | test_u27_landing | 19 |
  | test_gfx_settings | 5 |
  | test_menu_rework | 26 |
  | test_u11_egg_guard | 1 |
  | test_license_gate | 4 |

  The scripts check: 1280 scripts, 0 failed.
- **test_t295 gear-up touchdown.** test_t295's gear-up touchdown first failed: the auto pull-up saved a gear-up touchdown that should be a crash. Ground avoidance now stands aside over the strip itself for a shallow (under 8 deg), near-level (under 30 deg bank) descent, as UPDATE 23's PULL UP did. A dive over the strip is still watched.
- Smokes, all PASS with 0 script errors:
  - smoke_jet_flight (394 s)
  - smoke_autoland (127 s)
  - smoke_jet_weapons (60 s), and smoke_jet_weapons_online (68 s, matched by the filter)

## Second round (after the merge into u27b-lead)
- **test_t295 demon test (the cause).** `test_t295_flight.test_a_demon_gets_on_the_tail_and_hits` failed on the combined branch. T-376 made the Nachtmahr's screech a real sound (it was the silent event name "screamer"). `AudioDirector` drew its variant pick, volume jitter and pitch jitter from the global RNG, so each screech shifted the seeded dogfight's random numbers. With that order the demon didn't hit in 25 s.
  - Fixed in `gravelight/autoload/audio_director.gd` (5 lines): the director now has its own `RandomNumberGenerator`, so a sound played, or not played, no longer moves the game's seeded randomness.
  - That exposed a test bug in `test_u27_demons._slot_of` (T-368b's test). It measured the full slot, while the demon flies its slot shrunk toward the nose line (`form_center_keep`). So a demon sitting in its slot read 0.75 x its random offset away, and the test passed or failed on the draw: 41.7 m against 40.
  - The helper now applies the same shrink (5 lines). The demon is 0.6-1.5 m off its slot.
- **Strip rows.** `test_u27b_key_hints` pins T-374's own rows and their order. Rows other sections add (the fall's `eject_now`) may stand among them.
- **Strip type.** It is 21 px on the 1920x1080 canvas, which is 14 px at 1280x720 and 42 px at 4K. It still clears the weapons panel with 15 rows.
- **Target rows.** Two new rows: next target (`jet_target_next`) and target nearest the reticle (`jet_target_nearest`). Both dim when no hostile target is known.
- **T-365's keys line.** The line over the weapons panel (`JetTargetHud._panel`) stands down while the strip shows (`JetKeyHints.showing`) and comes back when the strip is off.
- **`fall_cues` setting.** It is declared in settings.gd as `"level"` (not a bool, so `FallDemons.cues_on` takes `jet_bailout.json` `cues.default` for the level). A switch row on the Controls page shows the level's default until the player chooses.
- **Dives from 500 m.** The flight's `_ground_y` already takes the larger of the ray and `JetHub.terrain_height`, so on a map with open country the profile sees the ground at any height. The 400 m limit was only the test world's: the dive matrix now gives it a terrain table (a JetHub with terrain on, a flat `height_fn`) and starts dives at 150 / 325 / 500 m. `JetPerf.terrain_cap` was not needed; it could later skip probes high over the cap.
- **Tests after the merge** (one file at a time):
  - test_u27b_key_hints 9, test_u27b_gcas 13, test_u27b_controls 8
  - test_t295_flight 20, test_u27_assist 26, test_u27_landing 19
  - test_u27b_fall 20, test_u27b_vehicle_bots 14, test_u27_demons 16, test_menu_rework 26
  - smoke_jet_flight PASS (360 s), smoke_autoland PASS (126 s)
  - check_scripts: 1298 scripts, 0 failed
- **For the bot pilot.** `JetGcas.active` is a read-only property, true while it pulls up (the same as `acting`). This is what `JetBotPilot._safety` reads.

## Not done
- **No `acts == 0` check in smoke_autoland.** The keys-only circuit test (5 seeds, auto-land) and the pointed-landing test cover it instead.
- **The strip at its full height reaches into the squad feed's column.** That is the 13 own rows at 14 px. It clears a feed of three rows, but a full feed (five rows, for 6 s after a squad event) overlaps the strip's top rows.
- **The look of the strip on a real map.** It has only been seen in the two WSL frames, not in play. The frames are in the main checkout's `morning/screenshots/u27b/after/controls/`, made with `strip_ground.png` / `strip_air.png` from `gravelight/tools_src/key_strip_capture.tscn`, at 1280x720 in a flat test world. On the ground the strip shows the dim rows (bomb, bomb sight, missile, weapon mode, auto-land) and "Space climb out". In the air every row is lit, with the counts and the "VIEW: COCKPIT" toast. It sits clear of the weapons panel, the airframe readout and the reticle. At 720p the type is 12 px; it is readable but small.

## Only the owner can do
- Fly it with the keyboard and say whether the turn rate (`key_bank_deg`) and the ramps feel right. Numbers can't settle that.
- Say whether auto should be the default on Assisted, or warn as on Direct.

## Wiki
**Flying the Ho 229: the keys.** The strip on the right of the screen lists the keys that work right now, with the
counts. Dim rows are keys that don't work at the moment (on the ground, nothing left to drop).
- Right mouse: drop a bomb. M: the bomb sight. R: fire a missile (1 switches to the rockets).
- V: change the view (the screen says which). L: auto-land. K: change the assist level. B: airbrake. Hold Space: eject.
- Shift / C: throttle (or the wheel). A/D: turn. S/W: climb/dive (Settings can swap W and S).
- Q/E: slip the nose sideways to aim, without rolling.

When you let go of A/D, the jet levels out on the heading it reached. On Direct it holds the bank you set.

Settings > Controls:
- **Key hints while flying:** always, first flights, off.
- **Ground avoidance:**
  - by level: auto on Easy and Assisted, warn on Direct;
  - auto: the jet pulls itself out at the last moment ("AUTO PULL-UP");
  - warn: PULL UP and a tone, about 1.5 s before the last moment;
  - off: nothing at all.

## Morning report lines
- Flying: a key strip on the right shows bomb, view, missile, auto-land, eject and more, with live keys and counts.
- Keys: a turn with A/D is kept and levels out cleanly (no more swinging back); keys ramp in and out; W-climbs option.
- Ground avoidance setting (level / auto / warn / off): auto pulls you out, warn gives PULL UP 1.5 s early.

Five settings to tweak first:
1. `data/gravelight/jet_controls.json` `keys.key_bank_deg` (easy 65, assisted 70): how hard a key turn banks, so how fast it turns.
2. `data/gravelight/jet_controls.json` `keys.ramp_in_s` / `keys.ramp_out_s`: how soft the keys feel.
3. `data/gravelight/jet_controls.json` `gcas.margin_m` (12): how close to the ground the auto pull-up lets you get.
4. `data/gravelight/jet_controls.json` `gcas.level_modes` (auto / auto / warn): what "by level" means on each level.
5. `data/gravelight/jet_controls.json` `hints.top_frac` (0.36): where the key strip starts down the right edge.
