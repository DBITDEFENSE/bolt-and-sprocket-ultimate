# UPDATE 29: rules for every worker

The order is `docs/work_orders/UPDATE_29.md` on branch `u29-lead` (short: read it). **Everything in
`docs/u27/WORKER_RULES.md`, `docs/u27b/WORKER_RULES.md` and `docs/u28/WORKER_RULES.md` applies; read all three.**
Where they say `u27-lead` / `u27b-lead` / `u28-lead` read `u29-lead`; notes go in `docs/u29/t39N_<slug>.md`; tests
are `test_u29_<topic>.gd`; captures go to the main checkout's `morning/screenshots/u29/`. The owner is not answering
questions: make every call yourself, write it in your note with its reason, keep going.

## The points that matter most (repeated from those files because they were broken before)
- **Your folder and branch.** Your brief names your worktree and your branch; the lead has put the branch there at
  `u29-lead`. First: `git status --porcelain` empty, `git branch --show-current` is your branch, state
  `git log --oneline -1` as your base. Then `sh tools/wt_import_copy.sh` if `.godot/imported` is missing or thin,
  then one headless editor pass (`"$GODOT" --headless --audio-driver Dummy --editor --quit-after 900 --path . < /dev/null`).
  Work only in your worktree. Never switch the branch of the main checkout
  (`C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate`) and never commit there; reading from it is fine.
- **No Godot window on Windows, ever.** `--headless --audio-driver Dummy` only, always with `< /dev/null`. To see a
  frame use WSL + Xvfb (`tools/wsl_godot.sh`, `tools/wsl_capture.sh`; read the one you use first). **One WSL render
  at a time across all workers**: take the lock `.smoke_logs/wsl_render.lock` in the main checkout as
  `docs/u27b/WORKER_RULES.md` shows, and check `wsl free -m` shows 8 GB free first.
- **Leave the jet's start alone** (T-380 is still open): no change to `gravelight/world/jet/jet_mods.gd`,
  `jet_flight.gd` `_start`, `gravelight/world/flight_view.gd`, or `data/gravelight/jet_perf.json` `small_props`.
- **Stopped work stays stopped.** Do not touch the worktrees `agent-a6b7eb604127be489`, `agent-ab8bf6f9b028a4793`,
  `agent-a94899168cb2c66f1` or their branches, and do not build what was stopped there: flight school, the
  long-landing fix or a go-around, UPDATE 23's section 8 (demons as dogfighters, the landing guide, the engine-start
  sequence).
- **If a model safeguard stops you on a piece of the work**: stub it, say so in your note, carry on with the rest.
  Do not look for a way round it.
- **Stay inside your own files.** Each brief names what it owns and what belongs to another section. Where you must
  touch a shared file, keep the change small and name it in your hand-back.
- **Testing in proportion** (the owner: "dont go too crazy with testing and burn credits"). Your own unit tests, the
  script check, the smokes of what you touched, each once on your final code; a failure is rerun alone once before
  you believe it. No full unit suite, no all-smokes pass, no hour-long soaks: the lead runs the suite once at the end.
- **Measure before and after, and say what you did not see.** A thing the owner meets in play is checked on the real
  map in the real situation, not only in a unit test. What you could only check headless, say so.
- **The disk is 97 % full** (about 69 GB free). No new worktrees, no copies of the import folder beyond your own, no
  movie files left behind; delete your scratch output when you are done.
- **Licences and text**: our own work, CC0 or CC-BY with credit only; no real-world brand names in game text. Jakub is
  a person and a hero. The Cousins are never sexualized. Never commit a key or a token.
- **Notes.** `docs/u29/t39N_<slug>.md`: the DECISIONS paragraph first (the lead copies it), then numbers, not done,
  what only the owner can do, a `## Wiki` section, a `## Morning report lines` section (three plain lines the owner
  reads on a phone) and the five settings to tweak first with file and key.
- **Commits** start with your T-number and end with
  `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>` (your own model name and version if it is another).
  Commit often. Do not push; do not merge into `u29-lead` or `master`: the lead does both.
- **Hand back short**: head commit, what changed, the numbers, what is not done, what you could not check.

## T-numbers
T-390 lead: setup · T-391 the review's fixes · T-392 flying · T-393 Kaltenbrunn · T-394 the flak line ·
T-395 finish.

## Who owns what
| Section | Owns | Must not edit |
|---|---|---|
| T-391 fixes | the lines the review names in `gravelight/bots/` (`bot_brain.gd`, `agent_plan.gd`, `bot_tasks.gd`, `bot_squad.gd`), `gore_fx.gd`, `player.gd` `_footstep`, `remote_body.gd` footfall, `weapon_holder.gd` gun blood, `probe_shop_floors.gd`, `settings.gd` `boot_line`, two tool scripts, one doc key in `economy.json` | maps, the jet, the airship |
| T-392 flying | `gravelight/world/jet/` (except the start files above and the landing scripts), `nachtmahr.gd` `_fall`, `data/gravelight/jet*.json` (not `jet_perf.json small_props`, not `jet_landing.json`) | `gravelight/enemies/totenvogel/`, `data/gravelight/bosses/totenvogel.json`, `gravelight/bots/` |
| T-393 Kaltenbrunn | `gen_map01*.gd`, `detail_map01*.gd`, `map01_kaltenbrunn` scenes and data, its capture cams | Map 0, `gravelight/bots/`, the jet |
| T-394 flak line | new files under `gravelight/world/flak_line/` and `data/gravelight/flak_line.json`, `gravelight/enemies/totenvogel/` and its json, the new shop kind in `gravelight/bots/` and `economy.json` (additive, after T-391's bot fixes are merged: the lead says when) | `gen_map00*.gd` unless the brief's rule allows it, the jet's scripts |
