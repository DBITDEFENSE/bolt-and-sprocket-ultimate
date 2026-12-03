# UPDATE 28: rules for every worker

The order is `docs/work_orders/UPDATE_28.md` on branch `u28-lead` (short: read it). **Everything in
`docs/u27/WORKER_RULES.md` and `docs/u27b/WORKER_RULES.md` applies; read both.** Where they say `u27-lead` /
`u27b-lead` read `u28-lead`; notes go in `docs/u28/t38N_<slug>.md`; tests are `test_u28_<topic>.gd`; captures go to
the main checkout's `morning/screenshots/u28/`. The owner is not answering questions: make every call yourself, write
it in your note with its reason, keep going.

## New in this update
- **(T-389, later the same day: `ProfileSave` now keeps every headless run off the real save by itself, once your branch has the lead's commit fa80b7ec. Until then, and for any run with a window, the rule below stands.)**
- **Never write the owner's own save.** A headless run on Windows uses the owner's real user folder. Every tool,
  probe or play scene you run or write sets, first thing in `_ready`:
  `ProfileSave.path = "user://_qa_<name>_profile.json"` and `ProfileSave.profile = ProfileSave.new_profile()`
  (the smokes do). On 2026-12-03 two probes without it changed the owner's bank, challenges and unlocks.
- **Always `< /dev/null`** on a Godot started from a shell (the console wrapper waits on stdin).
- **Leave the jet's start alone** (T-380, an unexplained native crash on boarding): no change to
  `gravelight/world/jet/jet_mods.gd`, `jet_flight.gd` `_start`, `gravelight/world/flight_view.gd`, or
  `data/gravelight/jet_perf.json` `small_props`.
- **Measure before and after, and say what you did not see.** A fix for something the owner sees in play is checked
  the way the owner would meet it (the real map, the real round), not only in a unit test. If you could only check
  it headless, write that sentence in your note.
- **Hand back short**: head commit, what changed, the numbers, what is not done, what you could not check.
  Everything else goes in your note.
- Your worktree is already on your branch at `u28-lead` (your brief names both). First: `git status --porcelain`
  empty, `git branch --show-current` is your branch, state `git log --oneline -1`; then `sh tools/wt_import_copy.sh`
  if `.godot/imported` is missing or thin, then one headless editor pass
  (`"$GODOT" --headless --audio-driver Dummy --editor --quit-after 900 --path . < /dev/null`).

## T-numbers
T-381 lead: setup · T-382 squad bots · T-383 the Crucible and the tonic places · T-384 wall-buys, Jakub's breakout,
power lights · T-385 hitches · T-386 gore, second pass (wave 2) · T-387 big models (wave 2) · T-388 finish.
