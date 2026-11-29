# UPDATE 23 "WINGS": rules for every worker

The work order is `docs/work_orders/UPDATE_23.md` (on branch `u23-lead`; read it at
`C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/u23/docs/work_orders/UPDATE_23.md`). Read the whole of it once, then
your own section closely. The lead (the main session) owns §1 and §2 and merges every branch. The owner is away: nobody
answers questions. Make every call yourself, write it in your note, keep going. Do not stop before your acceptance list
is met or honestly reported as not met with the reason.

## Your worktree and branch
- You start in a fresh git worktree cut from `master`. First: `git log --oneline -1` (expect `fca822fb` or a later
  master), then `git switch -c <your branch>` (the name is in your brief). State your base commit in your report.
- **Import data first** (a fresh worktree has none; ~25 tests fail and nothing renders without it):
  `sh "C:/Users/Devin/AppData/Local/Temp/claude/29337bcff9e2ff4e/9498d556-170f-4279-ad78-7d6ab3d31afd/scratchpad/wt_import_copy.sh"`
  from your worktree's root (copies `.godot/imported`, the uid cache and ~4,000 `.import` sidecars from the main
  checkout; about 1.4 GB, a few minutes). After you add a `class_name` script, run the headless editor pass
  (`"$GODOT" --headless --audio-driver Dummy --editor --quit-after 900 --path .`) in your worktree or scenes fail with
  "Identifier not declared".
- Never touch the main checkout (`C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate`, branch master, other sessions
  edit it live) except to copy finished captures into its git-ignored `morning/screenshots/u23/` (see below). Never
  touch other worktrees or UPDATE 22's branches (`claude/t297`, anything `u22-*`). Never use `git stash`.
- Commit often on your branch (messages start `T-33N:` with your T-number; end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` or your own model's name). Do not merge to master, do not
  push. The lead merges.
- Do **not** edit `docs/DECISIONS.md`, `PROGRESS.md`, `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md`: the lead
  writes those from your note. Your note is `docs/u23/t33N_<slug>.md`: what you found, every decision with its reason,
  numbers measured, what is not done. Start it with a "DECISIONS paragraph" the lead can paste (one dense paragraph, the
  style of the T-295 paragraph in `docs/DECISIONS.md`).

## Running Godot on this PC
- `. tools/env.sh` gives `GODOT` (console binary, for headless runs) and `GODOT_W`.
- **One Godot process at a time, per worker.** Other workers and other sessions run Godot too; the PC ran out of
  memory with three heavy jobs each. Always wrap runs in `timeout` (e.g. `timeout 900 "$GODOT" ...`). Never kill a
  Godot process you did not start (other sessions' tests are running).
- Headless for tests and smokes: `--headless --audio-driver Dummy`.
- **Rendered runs are approved for this update**, off-screen and silent only:
  `"$GODOT" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . <scene> -- <args>` (this is what
  `tools/capture.sh` does; the PC has an RTX 5090, Forward+). Never capture the mouse, never play sound. These GPU
  captures are the ones to judge looks and night luma by. WSL/Xvfb software renders (`tools/wsl_godot.sh`) are not
  needed; if you do use one, one at a time and check `free -m` first.
- **Look at your captures** (the Read tool shows PNGs). T-295 shipped unseen; this update exists because of that. A
  view that is black, has holes, missing faces, a stray prop or a seam is a bug to fix before you report.
- Put captures under your worktree's `morning/screenshots/u23/<before|after>/<your slug>/` (git-ignored) and copy the
  final set to `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/morning/screenshots/u23/<before|after>/<your slug>/`
  so the lead and the owner can see them. Shoot BEFORE on untouched master first, the same cameras again as AFTER.

## Tests before you report
- `check_scripts` (0 failed), your own unit tests, the tests of everything you touched, and the smokes of everything
  you touched (`tools/run_smokes.sh .smoke_logs/<slug> <name_filter>`). The full GUT suite once at the end (about
  20 min; master's baseline is 1 risky, 0 failing) with the failing/risky names in your report.
- `gravelight/tests/unit/test_u11_egg_guard.gd` (the Easter egg guard) must stay green.
- New tests live in `gravelight/tests/unit/test_u23_<topic>.gd`; new smokes in `gravelight/tools_src/smoke_<name>.gd/.tscn`.
- Tests that need a clean navmesh or physics world use a SubViewport with `own_world_3d`.

## Shared files (several workers touch these: keep your diff small and in your own corner)
- `data/gravelight/jet.json`: the lead owns `flight`, `bounds`, `landing`, `fuel`; add your own new top-level keys, do
  not reformat the file.
- `gravelight/world/jet/jet_flight.gd` and `jet_rules.gd`: the lead is rewriting them now. Workers of wave 1 (§4, §5,
  §6, §7) do not edit them; if you need a hook, write it in your note and call through a method the lead can wire.
- `data/gravelight/capture_cams.json`: append your cameras in a set of your own (`u23_<slug>`), touch nothing else.
- Map 0 is generated (`gravelight/tools_src/gen_map00*.gd` -> the map scene). If you change a generator, regenerate
  and commit the scene, and say so in your report: when two branches regenerated the lead regenerates once after
  merging. Log every navmesh hash change (DECISIONS T-295 shows how). Gameplay timings, hitboxes, navmesh and prompts
  do not change in an art pass unless your section says so.
- Data-driven: every number you would tune goes in a JSON table under `data/gravelight/`, not in code.

## Always
- Licensing: our own generated work or CC0 with `SOURCE.txt` + `LICENSE.txt` in every asset folder
  (`python -I tools/assets_manifest.py --check`). No real-world insignia or markings (only `docs/ART_FACTIONS.md`
  marks), no real-world brand or product names in game text, and never the name of the game the flight feel is
  compared to.
- Final report to the lead (short): branch + base + head commit, what works, what does not, tests and smokes run with
  their numbers, where the captures are, anything the lead must wire or decide.

## T-numbers (UPDATE 22 is running in another session from T-297; UPDATE 23 uses T-330..T-339)
T-330 lead: setup, BEFORE set · T-331 §1 flight model · T-332 §2 controls · T-333 §3 feel · T-334 §4 world from the
air · T-335 §5 the Ho 229 · T-336 §6 hangars and airfield · T-337 §7 nights · T-338 §8 dogfights, co-op, landing help.

## Numbers the lead has fixed (plan with these)
- Speeds (true, m/s): stall clean about 33, with landing flaps about 27; lift-off 34-38; cruise 85; top level 120;
  dive limit 165. The HUD shows km/h scaled x2 for feel.
- Flight space (`jet.json` `bounds`, centre (12, 20)): warn 800 m, turned home at 900 m, ceiling soft 600 m, hard
  700 m. A jet camera can therefore sit 900 m out and 700 m up and look back across the whole map, or outward at the
  far terrain.
- The pose contract between the flight and the model (the lead's `JetFlight` calls it every frame when the model has
  the method): `set_pose(p: Dictionary)` with optional keys `pitch` -1..1 (+ nose up), `roll` -1..1 (+ right wing
  down), `yaw` -1..1 (+ nose right; the drag rudder of that wing opens), `flaps` 0..1 (0 up, 0.5 take-off, 1 landing),
  `airbrake` 0..1, `gear` 0 up..1 down, `canopy` 0 shut..1 open, `spool_l` / `spool_r` 0..1, `nosewheel` -1..1,
  `speed` m/s, `on_ground` bool, `vapour` 0..1 (wingtip trails), `g` (load factor), `dmg` {`engine_l`, `engine_r`:
  0 fine / 1 smoke / 2 fire / 3 out; `wing_l`, `wing_r`: 0..1; `fuel_leak`: bool}; and
  `set_instruments(d: Dictionary)` with `ias_kmh`, `alt_m`, `slip` -1..1, `turn` -1..1, `fuel` 0..1, `rpm_l`, `rpm_r`
  0..1. Missing keys keep their last value.
- The jet's camera is the class `JetCamera` (a Camera3D) in group `flight_camera`.
