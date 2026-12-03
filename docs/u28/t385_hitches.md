# T-385: hitches ("hold 60 FPS and above, always", UPDATE 28 item 1)

Branch `u28-5-hitches`. Base: `u28-lead` d61a6753.

## DECISIONS paragraph (for the lead to paste)

**T-385 (UPDATE 28 item 1): what caused the hitch when a survivor gets back up, the far country's long jobs, and a
bot's first shot visuals. All three are now paid at map load. Headless runs show no CPU hitch on a bot's first shots
or on a spawn tick.** Measured first with a new headless tool, `gravelight/tools_src/hitch_probe.gd`
(`tools/hitch_probe.sh <tag> [flags]`).
- **The setup:** a real Map 0 match. Dutch plays with three squad bots, seed 385, god mode, from round 1, for 5
  minutes. Two bots and the player are put down at set times, so the revives happen on cue.
- **The timing:** `--fixed-fps 60` makes every frame one physics tick plus one process step. A frame's wall time is
  then the CPU work of one 60 FPS frame.
- **What it logs:** every frame over 16.7 ms, with:
  - what happened in it (a bot's first shot of each weapon, the first spawn of a kind, a spawn, a down, a revive, a
    purchase, a voice line, a card composed);
  - the frame's split (before physics / physics scripts / server step / process);
  - the bot profiler's sections and each GLBus listener timed by name;
  - the files first loaded;
  - with `--scripts`, every script's `_process` time.
- **Telling noise apart:** a fixed calibration loop runs each frame and measures how busy the machine is. A frame
  slowed by another worker shows up there.
- **The render side:** `tools/gpu_bench.sh` runs the same match in a real window and counts the pipelines the renderer
  compiles while drawing. It was checked only under WSL + Xvfb (software rendering).

- **The squad feed's player cards (the "survivor getting back up" hitch, and the same on a door buy).**
  - The first feed line about a survivor (downed, revived, a door they opened) composed that survivor's small Player
    Card in the frame of the event. `PlayerCard.compose` loads and scales the art and copies the glyphs: 15 to 27 ms.
  - Every card lookup also read and parsed `cards.json` from disk, even for a card already made
    (`PlayerCard.data()`: 1.6 to 1.8 ms a call, paid on every feed line).
  - Now `cards.json` is read once (`clear_cache()` reads it again).
  - `HitchWarm.warm_cards()` composes every survivor's small card at map load: the local player and the bots
    offline, the roster online.
- **The far country's long jobs.**
  - On a map the jet flies over, FlightView prepares the far country a few ms a frame, starting 3 s after load
    (T-334).
  - Two of its jobs are one call each and longer than a frame: the ridge skirts (17.5 ms) and the clouds' noise
    images (26 ms). They made 17-21 ms and 28-33 ms frames about 5 s into every Map 0 match.
  - They are made at map load now (`FarCountry.prepare_long_jobs`, called by HitchWarm), and the Builder takes them
    from there.
  - `flight_view.gd` is not touched (T-380). The change is in `gravelight/world/landscape/far_country.gd` only.
- **A bot's first shot visuals.**
  - The software-rendered bench counted pipelines compiled while drawing in the frames just after the first bot
    shot: 3 at once, then 1 and 1.
  - `HitchWarm.warm_draws` draws the remote body's muzzle-flash mesh and both tracer looks (core and glow, normal and
    upgraded) for RenderWarm's frames. Like the rest of RenderWarm, they are sub-pixel in front of the camera.
  - The brass needs nothing: every brass family's MultiMesh is drawn all the time, with zero-sized instances.
- **Where it runs:** `HitchWarm.run(map_root, render_warm)` from `RenderWarm._ready`, in the map's first frame,
  behind the loading screen's cut.
  - It adds about 40 ms to loading for the cards (4 cards; 35-39 ms on a quiet machine) and 41-45 ms for the far
    country (Map 0 and the other jet maps only).
  - The shot visuals add no measured time.
- **`HitchWarm.on`** switches all of this on and off for a before / after from one build (`hitch_probe
  --ab=t385_off`, or the environment variable `CZ_T385_OFF=1`). Off, it also brings back the old per-call read of
  `cards.json`.

## The numbers

Headless runs, all on Windows:
- `--fixed-fps 60`, High priority, preset high, seed 385.
- A 300 s window after a 3 s settle, on Map 0 with three squad bots.
- Forced downs at 60 s and 180 s, and the player down at 120 s.
- "Before" is `--ab=t385_off` from the same build.
- The calibration loop's median was 0.033 ms in both runs (a quiet machine).

Logs: `.smoke_logs/t385/ab2_off.log` and `ab2_on.log` (all three fixes); `ab1_*` (the cards alone) agree.

| 5 minutes, seed 385 | before | after |
|---|---|---|
| frames over 16.7 ms | 9 | 7, of which 2 are the machine (below) |
| over 20 / 33.3 / 50 ms | 5 / 1 / 0 | 4 / 1 / 1 (the 76 ms frame is the machine) |
| worst frame the game caused | 42.7 ms (a bot's door buy) | 32.9 ms (the radio egg step, not fixed: below) |
| mean / p99 / p99.9 | 4.59 / 10.35 / 14.56 ms | 4.66 / 8.26 / 13.18 ms |
| revive frames (3) | 18.9 ms mean, worst 26.0 | 4.8 ms mean, worst 7.8 |
| purchase frames (2 door buys) | 27.6 ms mean, worst 42.7 | 6.5 ms mean, worst 7.5 |
| the player's down frame (120 s) | 32.2 ms (their card composed) | normal |
| the far country, ~5 s in | 19.3, 18.1, 30.4 ms | gone (one 23 ms frame left at t=2.0: below) |
| first shot (bot), per weapon | 5.9 ms mean, worst 9.6 | 5.8 ms mean, worst 6.5 |
| first spawn of the match | 13.7 ms | 12.0 ms |
| loading: the map's first frame | 6667 ms | 6673 ms (cards 38.5 ms + far country 43.6 ms inside it) |

Notes on the table:
- **The machine:** the after run's 76 ms frame at t=146.8 s, and the 22 ms frame before it, are another process on
  the PC. Every section of the bot profiler cost 10 to 30 times its usual time in those frames (loco 11 ms instead of
  0.3), and the calibration loop's worst was in those frames. Nothing in the game explains them.
- **The far country, with `--scripts` (frames named by script), `far_off` / `far_on`, 8 s:**
  - Before: 3 frames over 16.7 ms (21.2, 20.4, 32.6 ms). FlightView took 16.6, 9.6 and 27.5 ms of them.
  - After: none; worst 16.3 ms, p99.9 32.6 → 16.3 ms.
- **The short scenario** (`--secs=36 --downs=8,30 --player-down=18`, one by one with the fix in steps):
  - the player's revive frame: 25-35 ms → 6.3 ms;
  - Peg's revive: 24-30 ms → 7.0 ms;
  - a door buy: 20-27 ms → 7.2 ms.

**Render side (WSL + Xvfb, Forward+ on lavapipe, software: the timings are not a card's, only the compile counts
mean anything).** 16 s window, same seed (`gpu_wsl_off.log` / `gpu_wsl_on.log`):

| | before | after |
|---|---|---|
| pipelines compiled while drawing, in the frames after the first bot shots | 5 (3 + 1 + 1, the first frame +260 ms over its neighbours even in software) | 0 |
| pipelines compiled while drawing, whole window | 6 | 3 (one at 7.6 s before any shot, one at 14.0 s, one on the first power-up drop) |
| on the first spawn's frame | 0 | 0 |

## Which of the owner's three hitches a headless run could and could not see

- **A survivor getting back up: seen and fixed.**
  - It was the squad feed's card, CPU-side: 26-29 ms. Now 5-8 ms.
  - The same cause hit a bot's first door buy (28-43 ms) and the player's own down (32 ms).
- **A squad bot's first shots: not seen headless.**
  - The headless first shot of each weapon is a normal frame (6-10 ms).
  - The software-rendered run showed the real cause: pipelines compiled on the first draw of the shot's flash and
    tracer. It is gone in that run.
  - How long those compiles stall on the owner's card is not measured (no rendered run on the real card).
- **A spawn tick: not seen, headless or in software rendering.**
  - The first spawn is a 12-14 ms frame, and later spawns are normal (6 ms).
  - No pipeline compile fell on the first spawn's frame in two software runs. (A third run had one 70 ms later, with
    no event in that frame.)
  - If the owner still sees it on the real card, the bench will show it. Nothing was changed for it.

## The real-card bench (prepared, not run on the real card)

`GPU_BENCH_OK=1 tools/gpu_bench.sh <tag>` runs the same seeded match in a real window:
- off-screen (`--position -4000,-4000`) and silent (`--audio-driver Dummy`);
- vsync off and no FPS cap;
- 1920x1080, preset high, 300 s.

Without `GPU_BENCH_OK=1` it prints the command and stops (exit 2), so it never opens a window unasked. It writes
`.smoke_logs/t385/gpu_<tag>.log` and prints:
- the frame-time distribution (p50 to worst; frames over 16.7, 20, 33 and 50 ms);
- the mean FPS and the 1% low;
- the GPU ms and the render-CPU ms (measured render time on);
- the frames that compiled pipelines, by kind (mesh, surface, draw, specialization). The draw ones are the stalls;
- the frames by event;
- the 25 worst frames, with what happened in each.

Run it twice. The first run on a fresh build compiles the shaders the engine has not cached yet (what a player meets
once). The second run shows what is left with the cache warm.

`tools/gpu_bench.sh --wsl <tag> [flags]` runs it under WSL + Xvfb (Forward+ on lavapipe, software, cheap pixels, 1280x720)
behind the render lock, after `free -m`. Checked here three times (`gpu_wsl1`, `gpu_wsl_off`, `gpu_wsl_on`):
- it loads, plays and reports;
- a frame takes 0.6-0.7 s, so 16-30 s windows are the practical length.

No GPU number is claimed anywhere in this note.

## Also found, not fixed

- **The radio egg's last step.** In all three full runs (180 s), the frame in which a bot tunes the radio's third
  frequency is 25-33 ms.
  - The time is inside `act.ee_task`. The radio's long voice line `FAS_M0_FREQ3_01.ogg` is first loaded in that frame
    (story voices stay load-on-play by T-237's choice).
  - One run aimed at it diverged and never reached that step, so the cause is not pinned down and nothing was
    changed.
- **One 23 ms frame at t=2.0 s.** It is left after the far country fix: FlightView's next job, a forest ring at up to
  11.5 ms a call, together with `bot_ee_hub.gd` at 6 ms in the same frame.
- **The first power-up drop compiles a pipeline while drawing** (software run). It is not one of the owner's three
  and not warmed.
- **Bot sections spiking now and then:** `think.context`, `think.ee`, `act.ee_task` at 7-15 ms in one frame. These
  are T-382's files; not touched.
- **`smoke_bots_shop_m0` failed** "no squad bot did 'bench'": 1 run in the full pass, 1 run alone, and 1 run alone
  with `CZ_T385_OFF=1`. It is the known intermittent (DECISIONS T-271, NEEDS_DEVIN), which T-382 has in its brief. It
  fails the same with this section switched off.

## What is not done

- No GPU number: the owner has not given leave for a rendered run on the real card.
- The spawn tick: nothing measured to fix (see above).
- The radio egg step and the remaining t=2.0 s frame (see above).

## What only the owner can do

- Run `GPU_BENCH_OK=1 tools/gpu_bench.sh card1`, then the same again as `card2`.
- Send the report lines of both logs (`.smoke_logs/t385/gpu_card1.log`, `gpu_card2.log`). They show:
  - whether a bot's first shots and a spawn still compile pipelines on the real card;
  - how long those frames are;
  - the real FPS and 1% low of the seeded 5 minutes.

## Files

- **New:**
  - `gravelight/tools_src/hitch_probe.gd` (+ `.tscn`)
  - `tools/hitch_probe.sh`
  - `tools/gpu_bench.sh`
  - `gravelight/world/hitch_warm.gd`
  - `gravelight/tests/unit/test_u28_hitches.gd`
- **Changed:**
  - `gravelight/ui/player_card.gd` (cards.json cached)
  - `gravelight/world/render_warm.gd` (one line: calls HitchWarm)
  - `gravelight/world/landscape/far_country.gd` (the two long jobs made early; FlightView itself untouched)
- **Profiler sections only** (`BotProf.add`, one bool read when off):
  - `weapon_holder.gd` (gun.rebuild)
  - `player.gd` (revive.get_up)
  - `zombie.gd` (z.activate.variant)
  - `zombie_director.gd` (dir.spawn_one)
  - `stream_warm.gd` (warm.tick)
- **Left alone:**
  - No file under `gravelight/bots/**` changed.
  - The untracked `gravelight/tools_src/board_crash_probe.gd.uid` (from T-380) is left as it was.
- **The probe never writes the owner's save.** In `_ready`, before anything else, it sets
  `ProfileSave.path = "user://_qa_hitch_probe_profile.json"` and a fresh profile, and puts the settings at
  `user://_qa_hitch_probe_settings.cfg`. It removes the profile file at the end.
- **The render lock:** it was never stale. It was held by other workers at 09:57 and 10:08, and the bench waited each
  time.

## Tests

`test_u28_hitches` (10 tests, all pass) checks:
- cards.json is read once, and read again after clear_cache;
- with the switch off, it is read every time;
- a card already made costs a lookup only (no compose, under 1 ms);
- every survivor's card is made at load, so the feed composes none;
- the warm-up does nothing when off;
- the far country's long jobs are made at load and taken by the Builder;
- the first shot visuals are added to RenderWarm;
- the probe sets the `_qa_` profile in `_ready`;
- the bench opens no window unasked;
- the percentile helper works.

Also run:
- `test_player_card` (20 pass) and `test_t237_bot_perf` (13 pass);
- `check_scripts` (1308, 0 failed);
- smokes:
  - pass: `smoke_bots`, `smoke_bots_shop`, `smoke_bots_u10`, `smoke_map00`, `smoke_map00_alive`,
    `smoke_map00_cellar_bay`, `smoke_map00_loop`;
  - fail: `smoke_bots_shop_m0`, the known intermittent (above).
- **Re-run on the final code:** `smoke_map00_loop` and `smoke_bots_u10` (both pass). The shot-visual warm-up and
  the far country came during the first pass.

## Wiki

**Smooth frames (T-385).** The game pays its one-off costs while the map loads, not in the middle of a fight:
- the squad feed's portraits of every survivor, so a revive or a door buy no longer stutters;
- the slow parts of the far country seen from the jet;
- the first draw of a teammate's muzzle flash and tracers.

Developers:
- `tools/hitch_probe.sh <tag>` plays a seeded Map 0 match headless and lists every frame over 16.7 ms with what
  happened in it. `--scripts` names the scripts behind a slow frame.
- `GPU_BENCH_OK=1 tools/gpu_bench.sh <tag>` does the same on the real graphics card, counting the shader pipelines
  compiled while drawing. It needs the owner's leave, because it opens an off-screen window.

## Morning report lines

- T-385 hitches: the stutter when a survivor got back up was the squad feed drawing a portrait in that frame (26-29
  ms, now 5-8 ms). The same stutter came on a bot's door buy (28-43 ms, now 6-8 ms).
- The far-country stutter about 5 s into Map 0 is gone too (18-30 ms frames).
- Loading takes about 80 ms longer.
- A bot's first shots compiled shaders on the first flash and tracer. They are drawn at load now; checked in
  software rendering only.
- No stutter on a spawn was found.
- To measure it all on your card: `GPU_BENCH_OK=1 tools/gpu_bench.sh card1` (off-screen, silent, 5 minutes).
