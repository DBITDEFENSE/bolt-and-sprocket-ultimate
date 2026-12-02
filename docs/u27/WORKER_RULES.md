# UPDATE 27 "FINISH HIM, THEN FLY": rules for every worker

The work order is `docs/work_orders/UPDATE_27.md` on branch `u27-lead`. Read the whole of it once, then your own
section closely, then `docs/u27/CONTRACT.md` (who owns what, the frozen calls, the lead's design numbers). The lead
(the main session) owns the design, the contract and every merge. The owner is away: nobody answers questions. Make
every call yourself, write it in your note with its reason, keep going. Do not stop before your acceptance list is
met or honestly reported as not met with the reason.

**Build on what is there.** Part A stands on UPDATE 25 (`docs/u25/`, especially `t355_melee.md`, `CONTRACT.md`;
`CloseQuarters`, `BodyShield`, `Zombie.shove / grab / release / knock_down`, `GLFeel`). Part B stands on UPDATE 23
(`docs/u23/flight_model.md`, `t333_feel.md`; `FlightModel`, `JetInstructor`, `JetFlight`, `JetTestPilot`). Do not
replace a working system; the flight model's equations and UPDATE 23's Assisted and Direct behaviour stay as they
are (tests pin them).

## Your worktree and branch
- Your brief names a worktree folder (an existing, reused one) and a branch. In that folder:
  `git status --porcelain` (must be empty; if not, stop and report), then `git switch -c <your branch> u27-lead` and
  `git log --oneline -1` (state this base commit in your report). Then `sh tools/wt_import_copy.sh` (pulls the real
  Git LFS files, then refreshes Godot's import data from the main checkout; a few minutes). **Never run a Godot
  import or editor pass before it**: a reused worktree can hold LFS pointers, and an import over pointers flips
  hundreds of tracked `.import` files to `valid=false` (undo: `git checkout -- '*.import'`, then the script). After
  it `git status --porcelain` must still be empty. Then one headless editor pass for the class cache:
  `. tools/env.sh; timeout 1200 "$GODOT" --headless --audio-driver Dummy --editor --quit-after 900 --path .`
- After you add a `class_name` script, run that editor pass again in your worktree or scenes fail with
  "Identifier not declared". New assets need `--import` instead to get their `.import` files. Commit every new
  script's `.gd.uid`.
- Never touch the main checkout (`C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate`, branch master, other sessions
  edit it live) except to copy finished captures into its git-ignored `morning/screenshots/u27/`. Never touch other
  worktrees or other updates' branches (`u22-*` .. `u26-*`, `claude/*`, `codex/*`). Never use `git stash`.
- Commit often on your branch (messages start with your T-number, e.g. `T-363:`; end with
  `Co-Authored-By: Claude <your model name and version> <noreply@anthropic.com>`). Do not merge to master, do not
  push. The lead merges. When the lead says `u27-lead` moved, `git merge u27-lead` into your branch and fix conflicts
  on your side.
- Do **not** edit `docs/DECISIONS.md`, `PROGRESS.md`, `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md`: the lead
  writes those from your note. Your note is `docs/u27/t36N_<slug>.md`: what you found, every decision with its reason,
  numbers measured (before and after where the order asks), what is not done, what only the owner can do, and the
  wiki text for your part (a `## Wiki` section the lead can lift: plain, player-facing). Start the note with a
  "DECISIONS paragraph" the lead can paste (one dense paragraph, the style of the T-355 paragraph in
  `docs/u25/t355_melee.md`).

## Running Godot on this PC
- `. tools/env.sh` gives `GODOT` (console binary, headless runs) and `GODOT_W` (windowed).
- **One Godot process at a time, per worker.** Other workers and other sessions run Godot too. Always wrap runs in
  `timeout`. **Never kill a Godot process you did not start** (stop your own by PID; `TaskStop` on a background
  `run_smokes.sh` kills only the outer shell).
- Headless for tests and smokes: `--headless --audio-driver Dummy`.
- **Rendered runs are approved for this update**, off-screen and silent only:
  `"$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . <scene> -- --offscreen <args>`.
  The scene must live under a `tools_src/` folder or get `-- --offscreen` (`core/settings.gd` `is_tool_run()`), or it
  takes the owner's borderless setting and goes fullscreen on their screen. Never capture the mouse, never play
  sound. WSL / Xvfb software renders are optional: one at a time, check `free -m` (8 GB free) first.
- **Look at your captures** (the Read tool shows PNGs; pull frames from a clip with ffmpeg). A black view, a hole, a
  hand off the body it is meant to hold, a marker off its target is a bug to fix before you report.
- Captures go under your worktree's `morning/screenshots/u27/<before|after>/<your slug>/` (git-ignored); copy the
  final set to `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/morning/screenshots/u27/<before|after>/<slug>/`.
  Shoot BEFORE on your base commit first where the order asks for before and after.

## Tests before you report (keep it proportionate: the owner does not want test marathons)
- `check_scripts` (0 failed), your own unit tests, the tests of everything you touched, and the smokes of everything
  you touched (`tools/run_smokes.sh .smoke_logs/<slug> <name_filter>`). Rerun only what failed. **Do not run the
  full GUT suite** unless your brief says so: the lead runs it on `u27-lead` after each merge wave.
- `gravelight/tests/unit/test_u11_egg_guard.gd` (the Easter egg guard) and the licence gate must stay green.
- New tests: `gravelight/tests/unit/test_u27_<topic>.gd`; new smokes: `gravelight/tools_src/smoke_<name>.gd/.tscn`
  (one `RESULT` line, see `tools/run_smokes.sh`).
- **Frame-rate independence**: anything that moves over time is an analytic curve, a spring stepped on the 60 Hz grid
  (`gravelight/player/tick_spring.gd`) or integrated exactly; never `lerp(a, b, k * delta)` in new code. Where the
  order asks, tests step it at 30, 60 and 144 Hz and compare.
- **No magic numbers** in new scripts: every tunable is in your section's JSON table (the contract names it).
- Tests that need a clean navmesh or physics world use a SubViewport with `own_world_3d`.
- The unit runner boots the Classic feel preset; smokes take `--feel=<name>` (the shipped default is Heavy).

## Always
- Licensing: our own generated work or CC0 with `SOURCE.txt` + `LICENSE.txt` in every asset folder
  (`python -I tools/assets_manifest.py --check`). Purchased packs already in the repo (the mocap pack) are in and are
  used. No real-world brand names or designations in player-facing text (the missile is "Irrlicht", the rocket salvo
  "Hagel", the rockets from the site keep the game's own name), no real insignia.
- Jakub is a person and a hero, never a joke, never a zombie, never a takedown target. Companions, named characters,
  civilians and survivors are never takedown targets. The Cousins are never sexualized.
- The Easter eggs are not touched. Economy and balance move only through the data the contract names.
- Pad buttons are nearly all taken and guarded by tests (`test_t294_rocket_man`: D-pad left; `test_mark_orders`: D-pad
  up, middle mouse; `test_t295_flight`; `test_u25_contract`): check them before adding a default; chords are fine. Do
  not put new defaults on the mouse thumb buttons (the owner's melee and crouch live there).
- Online: the host decides gameplay results; every peer sees the presentation. Prefer the existing channels
  (`_rpc_zfx`, `zev fx`, the JetHub's `net_by_*`) to a new `@rpc`.
- If a model safeguard stops you on a piece of the work, do not look for a way round it: stub that piece, say so in
  your note, carry on with the rest.
- Final report to the lead (short): branch + base + head commit, what works, what does not, tests and smokes run with
  their numbers, where the captures are, anything the lead must wire or decide.

## T-numbers (UPDATE 24 and 26 may run in other sessions: T-339..T-349 are left for 24; UPDATE 27 uses T-360..T-371)
T-360 lead: setup, contract · T-361 §1 the takedown system, the chain, cameras · T-362 §2 how takedowns look, sound
and feel; bots, online smoke, the gym, the panel tab · T-363 §3 easier flight · T-364 §4 the longer runway and
landing help · T-365 §5 missiles, lock-on, the bomb sight · T-366 §6 flight school · T-367 §7 V2 intercepts · T-368
§8 demons you can hit · T-369 §9 the airship Totenvogel · T-370 §10 soaks and performance · T-371 §11 finish.
