# UPDATE 25 — "HEAVY HANDS": MOVEMENT AND FIRST-PERSON GUN FEEL REBUILT TO A REFERENCE, PLUS SHOVE, BODY SHIELD AND A LIVE TUNING PANEL

A work order for the `bolt-and-sprocket-ultimate` repo (TERMS & CONDITIONS / CLAUDE ZOMBIES, Godot 4.7.2). All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..24 still apply:
- data-driven tuning, tests, smokes, a branch per section, `master` always launches;
- the `PROGRESS.md` resume line; `docs/DECISIONS.md` for every call (continue from the highest T-number already there);
- licensed assets only (`SOURCE.txt` + `LICENSE.txt`, the licence gate);
- the Easter egg guard test stays green;
- **every player-facing merge ships its 20–30 second trailer** (the UPDATE 24 rule).

**This update stands alone.** If UPDATE 23 §8 or UPDATE 24 is unfinished, leave it for its own run and don't touch its branches.

**Runs fully unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, fix what you find, and keep going. Merge each section into `master` when its tests and smokes pass. If a step needs something only I can do, finish everything else, put the exact step in `morning/NEEDS_DEVIN.md`, and keep going with a stand-in. If a usage limit cuts the session, checkpoint `PROGRESS.md` so rerunning this prompt picks up where it stopped.

**Rendered off-screen runs are approved for this update** (feel clips and captures need them): off-screen windows on my PC, or `xvfb-run` in a cloud session. Never kill a Godot you didn't start.

## 0. DO NOT STOP
I'm away until this is finished. **Do not end your turn, summarize, or wait for me** until every section is done, merged and pushed. Your only stopping point is §10 FINISH.

## THE GOAL
Make the player feel **heavy but quick**: the gun has weight when you turn and strafe, but stopping, aiming and shooting are instant. WaW/BO1 pacing, with a modern indie-FPS feel on the hands and gun.

**The reference** (a clip I like; you can't watch it, so this is what it shows). An indie FPS prototype in a grey checker test map:
- Full first-person arms with a wristwatch. The hands hold the gun; it doesn't float.
- Heavy, physical gun handling: the gun lags behind mouse turns, tilts when strafing, bobs with each step and settles back with a spring.
- Aiming down sights snaps the sight cleanly to the middle of the screen.
- Brass casings fly out with physics, bounce, and stay on the floor for a while.
- The off-hand moves on its own: it lets go of the gun to reach, grab and gesture.
- Quick knife melee, grabbing an enemy as a body shield, then shoving or kicking them so they ragdoll off a ledge.
- Punchy recoil, blood decals, and a weapon bar across the top of the screen.

## THIS IS AN UPGRADE, NOT A REWRITE
Most of the systems already exist. **Audit first, keep what works, and close the gaps.** Don't replace a working system to match a number in this file.

**What's already there (read all of it before changing anything):**
- `gravelight/player/player.gd` (3,066 lines): walk, sprint and stamina; crouch; **slide**; prone (behind a setting); coyote time and jump buffer (T-236); step assist; mantle, climb and vault (T-292); **wall-run and wall-jump parkour** (T-292/T-294); head bob; strafe roll; FOV.
- `gravelight/weapons/weapon_holder.gd` (3,210 lines): sway, bob, ADS, recoil, melee with the trench knife, sprint-out times, casings.
- `gravelight/weapons/arms.gd`, `gun_fx.gd`, `weapon_glb.gd`, `gravelight/player/tick_spring.gd`.
- Data: `data/gravelight/movement.json`, `player.json`, `weapons.json` (31 weapons, each with a `feel` block, `ads_time` and `sway`), `perks.json`, `audio.json`, `input_defaults.json`.
- Tools: `gravelight/tools_src/ads_check`, `feel_probe`, `clip_feel`, `smoke_feel`, `smoke_move_feel`, `gen_test_range`, and the `gravelight/maps/test_range` map.
- Decisions: T-046, T-083, T-236, T-292, T-294 and everything since on movement and weapons.

**Assets:** check what's actually in the repo before assuming. If Synty POLYGON characters or a MoCap Online pack are present under `assets/` or `assets/user_supplied/`, use them through the asset pipeline. If they aren't (`docs/ZOMBIE_PROGRESS.md` says the MoCap Online pack was absent), build on the current arms and rigs, and list what's missing in `NEEDS_DEVIN.md`.

**Rules for this update:**
- **Keep everything I already asked for:** the slide, the mantle and climb, the wall-run and wall-jump, sprint-firing rules per weapon class (T-083), the M1911 kit, and bot movement.
- **Bots and remote players:** bots use the same controller values unless a value is marked humans-only (as T-292 does). Online, the host decides gameplay results (shoves, grabs, damage) and every peer sees the presentation.
- **Balance is not allowed to drift by accident.** Speed changes affect how hard zombies are. Soak before and after (§9) and log the numbers.

---

## HOW TO RUN THIS: the agent team
You (the main session, **Fable 5.2, effort High**) are the **lead**: you own the audit, the feel targets, every review and merge.

| Task | Model | Effort |
|---|---|---|
| §1 Audit and gap report | **Fable** (you) | High |
| §2 Controller and §3 camera | **Opus** | High |
| §4 Gun and arms springs, ADS, recoil, wall check, off-hand IK, wristwatch | **Opus** | High |
| §5 Brass and sound | **Sonnet** | High |
| §6 Shove, body shield, melee lunge (plus bots and online) | **Opus** | High |
| §7 Perk hooks and the weapon bar | **Sonnet** | Medium |
| §8 Tuning panel, profiles, the checker test map | **Sonnet** | High |
| Per-weapon profile data entry, test and smoke upkeep, captures, trailers | **Haiku** | Low |

Branches `u25-<sec>-<slug>`, at most ~4 workers at a time. **Review every branch yourself:** run the tests and smokes, watch the feel clips at 30, 60 and 144 fps, check the acceptance list.

---

## 1. AUDIT AND GAP REPORT (before any code)
Write `docs/u25/audit.md`: one row per item in §2–§8.
- **Columns:** what exists today (file, function, current value); the target here; and the verdict: **keep**, **tune**, **extend** or **build**.
- **Baseline:** capture a BEFORE set with `clip_feel` and `feel_probe`: turn, strafe, sprint, stop, ADS, a full magazine, a reload, a melee.

**The targets in §2–§4 are starting values for a new preset called "Heavy".** Keep today's values as a preset called "Classic", so I can switch between them in the panel (§8). After the soak (§9), make whichever plays better the default and say why.

## 2. CHARACTER CONTROLLER ("Heavy" preset; every number tunable)
| Item | Target | Today |
|---|---|---|
| Walk / sprint / ADS walk / crouch / prone | 4.8 / 7.0 / 2.9 / 3.0 / 1.2 m/s | 4.5 / 6.8 / 0.6× walk / 2.4 / 1.1 |
| Ground accel and stop | fast start, fast stop (~50 m/s², friction ~8) | accel 0.12 s, decel 0.17 s |
| Air control | low (0.3) | `air_accel` 5.0 |
| Jump | ~1 m high, coyote 0.1 s, buffer 0.1 s | exists (T-236) |
| Stairs and kerbs | step up smoothly | step assist exists |
| Stamina | ~4 s, 1 s before it refills | 4.0 s, 1.5 s |
| Sprint-out | no firing while sprinting; ~0.25 s after | per class, T-083 (keep the per-class table) |
| **Dolphin dive** | **new: sprint + prone** | not built |

**The dolphin dive** (BO1 style):
- **Input:** sprint + the prone key dives; sprint + crouch still slides. Both must work on keyboard and controller.
- **In the air:** a committed forward arc; you can't shoot.
- **Landing:** a belly landing into prone, with a short get-up.
- **Damage:** fall damage rules apply. Diving off a height hurts, as in BO1, unless a perk says otherwise (§7).
- **Zombies:** a dive into zombies knocks them back a little.
- **Prone:** prone itself becomes available by default (today it's behind a setting), with a setting to turn it off.
- **Bots:** they may dive only where it's safe. Add nav guards like the wall-run's.

## 3. CAMERA
- **FOV:** 80 by default, a setting from 65 to 110. The sprint FOV kick stays.
- **A separate viewmodel pass:** draw the gun and arms with their own camera and FOV so they never poke through walls and don't stretch at high FOV. Use a viewmodel layer with its own camera or a depth-range trick: pick what works on Forward+ **and** in the web build (Compatibility), and measure the cost. Muzzle flashes, casings and the watch must still light and line up correctly.
- **Head bob** synced to the footsteps (exists; tune it).
- **Landing dip:** springy, and bigger with fall speed.
- **Strafe roll:** ~1.5° (exists).
- **Camera recoil is separate from gun recoil,** with a smooth return to where you were aiming. Your aim must not drift after a burst.
- **Accessibility:** a "Reduce camera motion" setting scales bob, roll and dip to zero.

## 4. GUN AND ARMS ANIMATION IN CODE (the main event)
Use well-damped springs everywhere (`tick_spring.gd` or a successor), and **make them behave the same at any framerate**: fixed-step or analytically integrated, never `lerp(a, b, k * delta)`. Stack these layers, each one tunable and switchable in the panel:

| Layer | Target |
|---|---|
| Mouse sway and lag | ~2.5 cm of movement and ~3° of rotation, capped |
| Strafe tilt | 6–8° |
| Walk bob | a figure-8 path that scales with speed; bigger and faster when sprinting |
| Sprint pose | gun lowered and turned inward, easing in and out |
| Idle breathing | slow and small; stops while aiming unless the weapon is a sniper |
| Jump and landing | a lift when jumping, a jolt when landing |
| Slide, dive, mantle, wall-run | each gets its own pose; keep the existing ones if they're good |

**Aiming:**
- 0.2 s for SMGs and pistols, 0.3 s for rifles and MGs. `ads_time` per weapon already exists; check every weapon against this.
- Cut sway and bob by ~80% while aiming.
- **Iron sights line up exactly at screen centre** on every weapon. Extend `ads_check` to verify this at FOV 65, 80 and 110, and with the new viewmodel pass.

**Recoil:**
- Each shot kicks the gun back, up and a little sideways at random, and springs pull it home.
- **Every weapon gets its own recoil profile** (kick back, rise, side jitter, roll, spring stiffness and damping, recovery time), in data.
- All 31 weapons get one. The wonder weapons keep their character.

**Wall check:** pull the gun back and tilt it up when you're pressed against a wall or a teammate. No firing through walls from a pulled-back gun.

**The off-hand** (inverse kinematics on the left arm):
- **It holds the gun's foregrip by default,** using each weapon's grip point.
- **It lets go to do things in the world:** buy a wall weapon (reach to the chalk outline), clear a door or debris (push), use a perk machine (take the bottle), hit the Crucible lever, revive (reach to the teammate), pick up a part.
- **It stays free with the M1911** fired one-handed, and during the body shield (§6).
- **The interaction's timing and prompt don't change.** The hand is presentation over the existing interact system.

**The wristwatch** on the left wrist:
- period-correct, with no brand;
- it shows the time, and **the current round** on a ring or sub-dial;
- visible when the off-hand comes up;
- a "check watch" key raises it.

## 5. BRASS AND SOUND
- **Casings:** pooled physics casings, sized per round:
  - 9mm (MP40, Sten, Luger, P38);
  - .45 (Thompson, M1911);
  - .30 Carbine;
  - .30-06 (Garand, BAR, Springfield, M1919);
  - 7.92mm (Kar98k, MG42, G43, FG42, StG44 short);
  - 7.62 Soviet (PPSh, Mosin);
  - .303 (Bren);
  - 12 gauge (Trench Gun, Sawed-Off).

  Map every weapon in data.
- **Behaviour:**
  - random eject speed and spin;
  - they bounce and settle;
  - up to 64 at once (fewer on the web profile), fading after ~10 s;
  - the tink matches the surface (the same surface table as footsteps).
- **The M1 Garand** ejects its en-bloc clip with the PING on the last round.
- **The bolt-actions** eject on the bolt cycle, not on the shot.
- **Movement sound:**
  - footsteps that match the surface (exists; check every surface);
  - gear rattle while moving;
  - cloth sounds when starting or stopping a sprint and when aiming;
  - a thud and grunt on the dive.
- **Stay in the audio budget** and the loudness target from UPDATE 10.

## 6. MELEE, SHOVE, BODY SHIELD
- **Knife lunge:** the trench knife lunges at a zombie within ~2 m (CoD style), with a short magnetism cone. Keep the existing damage and one-hit rounds. Leave a hook for a knife upgrade (a bayonet model already exists in `weapon_models.gd`).
- **Shove / kick** (a new key; pick a free default on keyboard and controller):
  - **What it does:** knocks a zombie back ~1.5 m and staggers it. It does little damage.
  - **Ledges:** it can push zombies off ledges, docks and the wing (Totenhafen's quay, the Kranich's wing walk), where they ragdoll and die by the fall rules.
  - **Limits:** a short cooldown and a stamina cost so it can't be spammed.
  - **Bosses and special enemies:** each gets a data flag: staggered, resisted or immune.
- **Body shield** (a config switch, on by default in Story mode, off in Classic Rules):
  - **Grab** a staggered zombie and hold it in front of you with the left arm.
  - **While held:** zombies in front hit it instead of you until it breaks (it has its own health); you move at ADS speed; you can fire the M1911 or any pistol one-handed.
  - **Throw it** (G, or the shove key) to knock down the zombies behind it.
  - **Limits:** a cooldown, no grabbing bosses or special types, and it breaks early if you're hit from behind.
- **Respect:** only ordinary risen can be shields. Never a named character, a companion, a civilian or Jakub. The Gore setting applies.
- **Bots** may shove when cornered; they don't use shields (log the call).
- **Online:** the host decides the grab, the shield's health and the throw.
- **Tests:**
  - lunge range;
  - shove distance, and a ledge kill;
  - shield absorb, break and throw;
  - cooldowns;
  - the Classic Rules switch;
  - a two-peer online smoke.

## 7. PERK AND UI HOOKS
- **Perks can change:** sprint speed and stamina, reload speed, fire rate, ADS time, the dive, the shove, and the third weapon slot. Use the perks already in `perks.json`. Suggested, to refine:
  - **Marathon Malt:** more stamina; shove costs none; a dive ends in a faster get-up.
  - **Blastproof Bock:** a dive from height makes a shockwave (the BO1 nod) and takes no fall damage.
  - **Trigger Tonic:** reload speed (exists).
  - **Twin Barrel:** fire rate (exists).
  - **Hawkeye Brandy:** faster ADS.
  - **Packmule Porter:** the third slot (exists).
  - **Ironhide Stout:** a tougher body shield.

  Tiers I–IV scale them. **Don't change any existing perk effect**; only add.
- **A weapon bar across the top of the screen,** like the reference:
  - your weapon slots (two, or three with Packmule) as silhouettes, the active one highlighted;
  - ammo under each;
  - the Crucible tier as pips;
  - melee and grenades at the end.

  Fit it to the existing HUD style and the minimap (top-left). It gets a HUD setting: top bar, classic corner, or off.

## 8. TUNING: ONE CONFIG, A LIVE PANEL, A CHECKER MAP
- **One place for the numbers.** Movement and camera stay in `movement.json` and `player.json`; add `data/gravelight/gunfeel.json` for the spring layers. Per-weapon profiles go in each weapon's `feel` block. No magic numbers left in the scripts: add a test that greps for stragglers in the files you touched.
- **Presets:** "Heavy" (this update's targets) and "Classic" (today's values), plus my own saved ones in `user://`.
- **The tuning panel:** F1 is free today, but check `input_defaults.json`. It's available in dev builds and behind a setting in release builds, and never in online matches unless every player is in a private lobby with cheats on.
  - **Sliders:** live sliders for every value, grouped by section (move, camera, sway, bob, ADS, recoil, brass, melee).
  - **Per weapon:** a per-weapon tab for the weapon in your hands.
  - **Layer switches:** to feel each layer alone.
  - **Presets:** save, load, reset, and "copy as JSON".
  - **A/B:** hold a key to flip between two presets.
  - **Readouts:** speed, stamina, spring states, frame time.
- **The checker test map:** extend `gravelight/maps/test_range` (or add `test_gym`) in grey checker materials with distance marks:
  - a corridor;
  - an open room;
  - a ledge over a pit;
  - stairs and kerbs;
  - low walls to mantle;
  - a wall-run wall;
  - a firing lane with targets at 10, 25 and 50 m;
  - surfaces for every footstep and casing sound;
  - 5 dummy zombies that can be reset (idle, walking toward you, one staggered).

  Add a `Play.bat` button for it.

## 9. TESTS, SMOKES AND THE SOAK
- **Framerate independence:** a headless test steps every spring layer and the controller at 30, 60 and 144 Hz and asserts the same result within a small tolerance (settle time, peak offset, distance covered in 2 s, jump height, dive distance). **No jitter at any of the three.**
- **ADS alignment** for all 31 weapons at three FOVs (`ads_check`).
- **Smokes:** `smoke_move_feel` and `smoke_feel` extended, plus the dive, the shove, the body shield, the off-hand interactions, the casing pool cap, the Garand ping, the weapon bar, the panel, and a two-peer online smoke.
- **Controller:** the same feel on a pad: stick response curves, the dive and shove binds. Leave **aim-assist slowdown as a hook** (data and an empty function with a test stub), off by default.
- **The soak, before and after,** on Crossroads Inn and Kaltenbrunn with bots: rounds reached, downs per round, Scrip per round. If "Heavy" makes the game clearly easier or harder, adjust the zombies' reach and speed data, **not** the Easter eggs or the economy, and log before and after.
- **Performance:** within the frame budget on the min-spec profile and the web build (the viewmodel pass and 64 casings measured separately).
- **The full unit suite, every smoke and the egg guard test at FINISH.**

## 10. FINISH
- **Captures:** AFTER clips to match the BEFORE set, side by side in `morning/screenshots/u25/`.
- **The trailer:** 20–30 seconds (the UPDATE 24 rule): sway, sprint to ADS, the Garand ping, a shove off a ledge, a body shield, the dive.
- **`Play.bat` buttons:**
  - "Gun feel gym (checker map)"
  - "Tuning panel — Heavy vs Classic"
  - "Body shield test"
  - "Dive test"
- **The wiki** (UPDATE 24) picks up the new controls, the shove, the shield and the dive.
- **Merge to `master` and push.**
- **`morning/MORNING_REPORT.md`, short and phone-readable:**
  - what changed;
  - **the five settings to tweak first, and what each one does**;
  - which preset is the default and why;
  - the soak numbers;
  - anything not working.
- **`morning/NEEDS_DEVIN.md`:** any asset packs that were missing, and anything else that needs me.
- **Tell me the one line to paste into Claude Code on my PC to pull it.**

## DONE WHEN
- Turning and strafing feel heavy, but stopping and aiming feel instant.
- Nothing jitters at 30, 60 or 144 fps.
- Both controller and mouse feel right.
- The slide, mantle and wall-run still work, and the Easter eggs are untouched.
- I can change any number live with F1 and save it.
