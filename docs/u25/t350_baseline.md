# T-350 baseline (the BEFORE capture of UPDATE 25 "HEAVY HANDS")

Worker note. Branch `u25-0-baseline`, cut from `u25-lead` at bc89ea00. Nothing about how the game plays changed: the
commits only extend tools (`tools_src/ai_soak.gd`, `gravelight/tools_src/clip_feel.gd`, a new `move_probe`) and add
docs and scripts for the BEFORE/AFTER runs.

## DECISIONS paragraph

T-350 (UPDATE 25 baseline, worker, no gameplay change): the BEFORE state of movement and gun feel was captured before
anyone touches it, with tools the AFTER run repeats unchanged. (1) Soak: `tools/ai_soak.sh` already printed rounds reached
and the bots' downs; T-350 added team and per-player Scrip earned, all-player downs per round and Scrip per round to its
CSV and batch table, and `tools/u25_soak.sh <label>` runs bots3 / player3 (Crossroads Inn) and kaltenbrunn (Map 1), 3 runs
each, seeds 1-3, `--max-round=12 --max-minutes=40`, `--speed` left at 1 (under `--fixed-fps 60` it gains nothing,
docs/BOT_AI.md), 68 min wall; `tools/u25_soak_deep.sh` adds Map 0 to round 24 so "rounds reached" can move (every Map 0
run hit the round-12 cap). BEFORE: Map 0 bots alone 0.05 downs/round, with the scripted player 0.21, about 8.3-8.7k Scrip
per round; Kaltenbrunn 0.82 downs/round and one wipe at round 8 in three runs (wide spread). (2) `clip_feel` keeps its
four segments and adds turn, strafe, sprint, stop, ads, mag, reload and melee, `--only`, `--weapon`, `--out`, floor marks
every metre, per-segment numbers (path, peak speed, stop time and distance, ADS in/out time, reload, melee, shots, gun
lag) and view sweeps that go through the same steps as a mouse (`Player._unhandled_input`'s sensitivity, `_apply_look`,
`_look_delta`, `_look_frame`; the real handler needs a captured mouse and the tool never captures it) from a segment
clock with the dice re-seeded every tick and frame, so two runs at one `--fixed-fps` are identical (checked headless).
(3) `move_probe` drives the real Player through input actions at 30, 60 and 144 Hz physics (`Engine.physics_ticks_per_second`
per pass) and flags rows that differ by more than 2 %: speeds, stamina, ADS, sprint-out, slide agree; **jump height,
sprint-jump and air-strafe distance do depend on the physics rate** (apex 0.701 / 0.666 / 0.645 m at 30 / 60 / 144 Hz, hand
checked: v^2/2g + v*dt/2), and ground start/stop distances move by a few cm. The game's own physics tick is a fixed 60 Hz,
so players never see this, but the frame-rate tests UPDATE 25 section 9 asks for will. (4) feel_probe's four baseline
problems (lodestone and undertow: no camera kick, early semi-auto click dropped) predate the update and are the
reference, not a regression to chase.

## What is where

| what | where |
|---|---|
| Clips (mp4 1280x720, a contact sheet per 18 s, json numbers, log), BEFORE | `morning/screenshots/u25/before/feel/` (git-ignored; copied to the main checkout's `morning/screenshots/u25/before/feel/`) |
| The movement table | `docs/u25/baseline/move_before.md` (+ `.json`) |
| The soak, commands and tables | `docs/u25/baseline/soak_before.md`, raw CSVs in `docs/u25/baseline/raw/before/` and `raw/before_deep/` |
| feel_probe / smoke_feel / smoke_move_feel / ads_check full output | `docs/u25/baseline/feel_probe.txt`, `smoke_feel.txt`, `smoke_move_feel.txt`, `ads_check.txt` |
| Rerun for AFTER | `tools/u25_feel_clips.sh after`, `tools/u25_soak.sh after`, `tools/u25_soak_deep.sh after`, the `move_probe` command in `move_before.md`; compare with `tools/u25_soak_table.py before after` and `tools/u25_clip_motion.py <mp4>` |

Clip names: `before_<weapon>_<fps>fps.mp4` for the Thompson at 30, 60 and 144 fps and for the M1 Garand, Kar98k, M1911 and
MG42 at 60 fps; `_sheetN.png` = a frame every 0.5 s, 6x6 per sheet, the 2 s start-up cut. The segments, in order:
sprint_fire, ads_strafe, slide, mantle (Update 02) then turn, strafe, sprint, stop, ads, mag, reload, melee. Run just some
with `--only=turn,stop`, another gun with `--weapon=<id>`.

## Notes on the tools

- **`clip_feel` headless**: run with `--fixed-fps 60` before `--path` so the render frames sit on a grid; every segment prints
  a `[clip] NUM <segment> <tag> weapon=<id> {json}` line. The numbers are physics ticks (60 Hz) and do not depend on the
  render rate (30 / 60 / 144 clips agree to the tick); `vm_pos_peak_mm` / `vm_rot_peak_deg` (how far the gun leaves its start
  pose) only animate when rendered, so read them from the rendered `.json`, not from a headless run. `sway_peak_deg` (the
  look lag) and everything else are the same headless and rendered.
- **Floor marks** (the stopping distance reads against them): a white line every metre and an orange one every 5 m across the
  x = 14 and x = 22 lanes, added by the tool to the test range at run time; the map is untouched.
- **The mouse path**: the real handler is skipped because it only accepts events with a captured mouse (the tool must never
  capture the owner's mouse). If AFTER changes `_unhandled_input` / `_apply_look` / the look accumulators, update
  `_mouse_rel` in `clip_feel.gd` in step, or give Player a small public `feed_mouse(rel)` and call it from there.
- **`move_probe`** switches `Engine.physics_ticks_per_second` per pass; run it with `--fixed-fps 144`. Threshold crossings are
  interpolated; a spread under one 30 Hz tick is marked "quantised".
- The 2 s start-up of every clip shows the M1911 and the range's intro text: cut by `u25_feel_clips.sh` (`-ss 2`).
- A GPU render of the whole set takes 3 (30 fps), 5 (60 fps) and 10 (144 fps) minutes. The window is off-screen and silent.

## The clip numbers (BEFORE, 60 fps, rendered; the 30 and 144 fps Thompson clips give the same distances, speeds, stop times, ADS times, reload and melee times and shot counts; only the gun-pose peaks (within 1 %) and the measured turn rate (977 / 1023 / 1032 degrees per second, a 0.1 s window) differ in the third digit)

| weapon | sprint-out to first shot (s) | time to ADS (s) | a full magazine | reload: half mag / empty (s) | melee swing (s) | stop from sprint | stop from walk |
|---|---|---|---|---|---|---|---|
| thompson | 0.183 | 0.183 | 30 rds in 2.52 s (hip), 2.52 s (aimed) | 2.20 / 2.90 | 0.567 | 0.23 s, 0.68 m | 0.17 s, 0.33 m |
| m1_garand | 0.283 | 0.250 | 8 rds in 1.32 s (hip), 1.27 s (aimed) | 2.20 / 2.20 | 0.567 | 0.23 s, 0.65 m | 0.17 s, 0.31 m |
| kar98k | 0.283 | 0.250 | 5 rds in 4.90 s (hip), 4.88 s (aimed) | 1.78 / 2.60 | 0.567 | 0.23 s, 0.65 m | 0.17 s, 0.31 m |
| m1911 | 0.133 | 0.150 | 8 rds in 1.05 s (hip), 0.98 s (aimed) | 1.38 / 1.80 | 0.567 | 0.25 s, 0.70 m | 0.18 s, 0.35 m |
| mg42 | 0.433 | 0.400 | 125 rds in 6.23 s (hip), 6.23 s (aimed) | 5.50 / 6.50 | 0.567 | 0.22 s, 0.57 m | 0.15 s, 0.26 m |

Gun lag in the `turn` segment (a 60 degree slow sweep, 90 degree medium, 120 degree flicks at 1250 degrees per second, then up and
down 30 degrees): the viewmodel look-lag peaks at **4.67 degrees**, and the gun body leaves its rest pose by at most **5.0 mm**
and **5.0 degrees** (the same for every gun: the sway is not per weapon today). The work order's targets are ~2.5 cm and ~3
degrees of rotation. Strafing moves the gun by 11.6 mm and 1.4 degrees at most (tilt target 6-8 degrees).

## The 10 most telling numbers (all in `move_before.md` unless noted)

1. Top speeds (M1911 in hand), identical at 30 / 60 / 144 Hz: walk 4.50, sprint 6.80, ADS walk 2.70, crouch 2.40, prone crawl 1.10 m/s.
2. Start and stop are already quick: 95 % of top speed in 0.114 s (walk and sprint); a stop from a walk 0.17 s over 0.37 m, from a
   sprint 0.24 s over 0.70-0.74 m; a strafe reversal 0.185 s.
3. **Jump height depends on the physics rate**: apex 0.701 / 0.666 / 0.645 m at 30 / 60 / 144 Hz (8 % spread), hand-checked
   (v^2/2g = 0.630 m, plus v*dt/2). The standing jump is 0.6 s in the air: the "about 1 m" target is not met today.
4. **Sprint-jump distance 4.76 / 4.42 / 4.20 m** (12 % spread) and **air strafe 1.37 / 1.27 / 1.20 m** (13 %): the same
   integration effect. No other row is a real difference; the rest are within one 30 Hz tick.
5. Slide: peak 10.1 m/s, 0.93 s, 6.3 m (hand check: (10.2 - 3.2) / 7.5 = 0.933 s).
6. Stamina: 4.0 s of sprint, 1.5 s wait, 4.17 s empty to full (hand check 1.5 + 4.0 / 1.5 = 4.167 s). The work order's "1 s before it refills" is a change.
7. Sprint-out to first shot by class: pistol 0.15, SMG 0.20, rifle / bolt / assault / shotgun 0.30, sniper 0.35, LMG 0.45 s.
8. Time to ADS by class: pistol 0.15, SMG 0.18, rifle / bolt / assault / shotgun 0.25, LMG 0.40, sniper 0.40 s (work order: 0.2 SMG and pistol, 0.3 rifle and MG).
9. Gun sway today: 4.7 degrees of look lag but only 5 mm of body shift (clip `turn`), the same for every weapon.
10. The soak (soak_before.md): Map 0 bots alone 0.05 downs/round, with the scripted player 0.21, ~8.3-8.7k Scrip/round, all runs capped at
   round 13; deep Map 0: wipes at rounds 13 and 19; Kaltenbrunn 0.82 downs/round, rounds 8 / 13 / 13.

## Odd things seen in the BEFORE clips

- No jitter at 30, 60 or 144 fps: `tools/u25_clip_motion.py` finds 1.4 to 2.9 % repeated frames while moving at all three rates (a 60 Hz
  physics tick drawn at 144 fps without smoothing would repeat well over half of them), spread 0.77-0.78 at all three.
- The M1911 clip shows only the right hand and no left arm; the Garand, Kar98k and MG42 show a left forearm (green sleeve) that takes
  the gun in the reload; the Thompson hip pose shows no arms. "Full arms with a wristwatch" (section 4) is a build item: nothing like it exists.
- Hip-firing the MG42's whole 125-round belt climbs the view up to the ceiling (about 6 s): the camera recoil does not return during
  a burst, as expected of a held trigger (section 3 asks that aim must not drift AFTER a burst; check the end of the `mag` segment).
- ADS sights are centred on the screen (front sight on the vertical centre line) for all five guns; `ads_check --headless`: 400 / 400 aligned.
- The range is dark (the intro lighting of the test hall): the clips read, but the gun body is low-contrast against the floor. The
  floor marks are lit unshaded so they show.
- The first segment's start still shows the range's NPC subtitle text bottom-centre ("Hello, hello! New faces..."): the range's own HUD, not the tool.

## Tests and tools run

- `check_scripts`: 1152 scripts, 0 failed. New unit test `gravelight/tests/unit/test_u25_baseline_tools.gd`: 5 / 5 pass
  (clip_feel keeps its four segments first, has the eight new ones, every view sweep belongs to a segment; move_probe loads; ai_soak writes the Scrip columns).
- BEFORE reference outputs in `docs/u25/baseline/`: `smoke_feel` PASS (0 failed), `smoke_move_feel` PASS, `ads_check --headless --no-shots` 400 / 400 aligned,
  `feel_probe` **FAIL (4 problems) at baseline**: `lodestone` and `undertow` have no camera kick and drop an early semi-auto click. The full probe prints
  `The InputMap action "lean_right" doesn't exist` errors because the probe never applies the input bindings (the file keeps the 39 useful lines).
- Not run: the full GUT suite and the smokes (nothing but tools changed; the lead's own pass covers them).

## What did not work / limits

- `--resolution 1280x720` is ignored by the movie writer (the project's window size wins): the raw AVI is 1920x1080, scaled to 1280x720 for the mp4.
- The headless clip run cannot read the gun's pose numbers (`vm_*`), the viewmodel only animates when rendered.
- The mouse sweeps do not go through `Player._unhandled_input` itself (it demands a captured mouse); `_mouse_rel` in `clip_feel.gd` repeats its steps.
- A 3-run soak is thin on Kaltenbrunn (rounds 8 / 13 / 13, 0.46-1.38 downs per round): AFTER needs the spread read against it.
- Bots and the soak are not bit-for-bit repeatable (the bots roll their own dice); the clips and `move_probe` are.
- Other Godot processes (other workers) shared the CPU the whole time; game-time results do not depend on it.
