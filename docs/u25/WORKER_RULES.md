# UPDATE 25 "HEAVY HANDS": rules for every worker

The work order is `docs/work_orders/UPDATE_25.md` on branch `u25-lead`. Read the whole of it once, then your own
section closely. The lead (the main session) owns section 1, the contract (`docs/u25/CONTRACT.md`) and every merge.
The owner is away: nobody answers questions. Make every call yourself, write it in your note, keep going. Do not stop
before your acceptance list is met or honestly reported as not met with the reason.

**This is an upgrade, not a rewrite.** Read `docs/u25/audit.md` rows for your section first: `keep` means leave it,
`tune` means data only, `extend` means add to the existing function, `build` means new. Do not replace a working
system to match a number in the work order. Keep the slide, the mantle and climb, the wall-run and wall-jump, the
per-class sprint-firing rules (T-083), the M1911 kit and bot movement working.

## Your worktree and branch
- Your brief names a worktree folder (an existing, reused one) and a branch. In that folder:
  `git status --porcelain` (must be empty; if not, stop and report), then
  `git fetch -q . 2>/dev/null; git switch -c <your branch> u25-lead` and `git log --oneline -1` (state this base commit
  in your report). Then `sh tools/wt_import_copy.sh` (pulls the real Git LFS files, then refreshes Godot's import data
  from the main checkout; a few minutes). **Never run a Godot import or editor pass before it**: these reused
  worktrees can hold LFS pointers, and an import over pointers flips hundreds of tracked `.import` files to
  `valid=false` (undo: `git checkout -- '*.import'`, then the script). After it, `git status --porcelain` must still be
  empty. Then one headless editor pass for the class cache:
  `. tools/env.sh; timeout 1200 "$GODOT" --headless --audio-driver Dummy --editor --quit-after 900 --path .`
- After you add a `class_name` script, run that editor pass again in your worktree or scenes fail with
  "Identifier not declared". New assets need `--import` instead of `--editor --quit-after 900` to get `.import` files.
- Never touch the main checkout (`C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate`, branch master, other sessions
  edit it live) except to copy finished captures into its git-ignored `morning/screenshots/u25/`. Never touch other
  worktrees or other updates' branches (`u22-*`, `u23-*`, `u24-*`, `claude/*`, `codex/*`). Never use `git stash`.
- Commit often on your branch (messages start with your T-number, e.g. `T-353:`; end with
  `Co-Authored-By: Claude <your model name and version> <noreply@anthropic.com>`). Do not merge to master, do not
  push. The lead merges. If the lead tells you `u25-lead` moved, `git merge u25-lead` into your branch and fix
  conflicts on your side.
- Do **not** edit `docs/DECISIONS.md`, `PROGRESS.md`, `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md`: the lead
  writes those from your note. Your note is `docs/u25/t35N_<slug>.md`: what you found, every decision with its reason,
  numbers measured, what is not done, what only the owner can do. Start it with a "DECISIONS paragraph" the lead can
  paste (one dense paragraph, the style of the T-295 paragraph in `docs/DECISIONS.md`).

## Running Godot on this PC
- `. tools/env.sh` gives `GODOT` (console binary, for headless runs) and `GODOT_W` (windowed).
- **One Godot process at a time, per worker.** Other workers and other sessions run Godot too. Always wrap runs in
  `timeout` (e.g. `timeout 900 "$GODOT" ...`). **Never kill a Godot process you did not start.**
- Headless for tests and smokes: `--headless --audio-driver Dummy`.
- **Rendered runs are approved for this update**, off-screen and silent only:
  `"$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . <scene> -- --offscreen <args>`.
  The scene must live under a `tools_src/` folder or get `-- --offscreen` (see `core/settings.gd` `is_tool_run()`), or
  it takes the owner's borderless setting and goes fullscreen on their screen. Never capture the mouse, never play
  sound. WSL/Xvfb software renders (`tools/wsl_godot.sh`) are optional; one at a time and check `free -m` first.
- **Look at your captures** (the Read tool shows PNGs; pull frames from a clip with ffmpeg). A view that is black, has
  holes, a gun poking through a wall, a hand off the grip or a sight off centre is a bug to fix before you report.
- Captures go under your worktree's `morning/screenshots/u25/<before|after>/<your slug>/` (git-ignored); copy the final
  set to `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/morning/screenshots/u25/<before|after>/<your slug>/`.

## Tests before you report
- `check_scripts` (0 failed), your own unit tests, the tests of everything you touched, and the smokes of everything
  you touched (`tools/run_smokes.sh .smoke_logs/<slug> <name_filter>`). The full GUT suite once at the end (about
  20 min; master's baseline is 1 risky, 0 failing, and `test_npc_life` "warm hands" can fail on a loaded PC and pass
  alone) with the failing/risky names in your report.
- `gravelight/tests/unit/test_u11_egg_guard.gd` (the Easter egg guard) and the licence gate must stay green.
- New tests: `gravelight/tests/unit/test_u25_<topic>.gd`; new smokes: `gravelight/tools_src/smoke_<name>.gd/.tscn`
  (one `RESULT` line, see `tools/run_smokes.sh`).
- **Frame-rate independence is a hard rule of this update.** Anything that moves over time is a spring or an
  analytic curve stepped on the 60 Hz grid (`gravelight/player/tick_spring.gd`) or integrated exactly. Never
  `lerp(a, b, k * delta)` and never a raw per-frame Euler step. Your tests step it at 30, 60 and 144 Hz and compare.
- **No magic numbers** in the scripts you touch: every tunable goes in the JSON table the contract names. A test at
  the end greps the touched files for stragglers.
- Tests that need a clean navmesh or physics world use a SubViewport with `own_world_3d`.

## Always
- Licensing: our own generated work or CC0 with `SOURCE.txt` + `LICENSE.txt` in every asset folder
  (`python -I tools/assets_manifest.py --check`). No real-world brand names in game text (the wristwatch has none).
- Jakub is a person and a hero, never a joke, never a zombie, never a body shield. The Cousins are never sexualized.
- The Easter eggs and the economy are not touched. Balance moves only through the data the lead names.
- Pad buttons are nearly all taken and guarded by tests (`test_t294_rocket_man`: D-pad left; `test_mark_orders`: D-pad
  up, middle mouse; `test_input_*`): check them before adding a default; chords (hold one button + press another) are
  fine.
- Online: the host decides gameplay results; every peer sees the presentation.
- Final report to the lead (short): branch + base + head commit, what works, what does not, tests and smokes run with
  their numbers, where the captures are, anything the lead must wire or decide.

## T-numbers (UPDATE 24 may start in another session: T-339..T-349 are left for it; UPDATE 25 uses T-350..T-359)
T-350 lead: setup, audit, BEFORE, contract · T-351 §2 controller and the dive · T-352 §3 camera and the viewmodel
pass · T-353 §4 gun and arms · T-354 §5 brass and sound · T-355 §6 lunge, shove, body shield · T-356 §7 perk hooks and
the weapon bar · T-357 §8 tuning panel, presets, the gym · T-358 §9 tests and the soak · T-359 §10 finish.
