# UPDATE 27b: rules for every worker

The order is `docs/work_orders/UPDATE_27B.md` on branch `u27b-lead` (read it once: it is short). **Everything in
`docs/u27/WORKER_RULES.md` applies, read it too**, with the changes below. Then read `docs/u27b/CONTRACT.md` and your
brief in `docs/u27b/briefs/`. The owner is away; nobody answers questions. Make every call yourself, write it in your
note with its reason, keep going.

## What is different from UPDATE 27

- **Branch and folder.** The lead has already put your worktree on your branch at `u27b-lead` (your brief names both).
  In that folder: `git status --porcelain` must be empty and `git branch --show-current` must be your branch (if not,
  stop and report). State `git log --oneline -1` as your base. Then `sh tools/wt_import_copy.sh`, then the one
  headless editor pass, exactly as UPDATE 27's rules say. Wherever those rules say `u27-lead`, read `u27b-lead`;
  `docs/u27/` is `docs/u27b/`; tests are `test_u27b_<topic>.gd`; captures go under `morning/screenshots/u27b/`.
- **No rendered Godot runs on Windows.** UPDATE 27's approval does not carry over. Windows runs are
  `--headless --audio-driver Dummy` only. When you must see a frame or need render statistics (draw calls,
  primitives), use WSL + Xvfb (`tools/wsl_godot.sh`, `tools/wsl_capture.sh`, `tools/wsl_perf.sh`, `tools/wsl_clip.sh`;
  read the one you use first): invisible, software GL, slow.
- **One WSL render at a time, across all workers.** Five at once have killed the WSL VM before. Take the lock first,
  inside the same script that renders:
  `L="C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.smoke_logs/wsl_render.lock"; until mkdir "$L" 2>/dev/null; do sleep 20; done; trap 'rmdir "$L"' EXIT; ...your render...`
  Check `wsl free -m` shows 8 GB free before you start. If the lock is older than 45 minutes its owner died: remove
  it and say so in your note. Keep WSL work small: a handful of frames, not a campaign.
- **Do not touch** the worktrees `agent-a6b7eb604127be489` and `agent-ab8bf6f9b028a4793` or the branches
  `u27-6-school` and `u27-10-soaks` (stopped work the owner has not decided on), and do not build flight school or
  the landing-flare fix that lived there.
- **Stay inside your own files** (the contract's table). `jet_flight.gd` is shared: change only the lines your brief
  names, keep each change small, and prefer a `JetMods` hook (`gravelight/world/jet/jet_mods.gd`) in your own mod
  script. Your data table and its `jet_mod` slot already exist (stubs made by the lead).
- **The PC is busy** (five workers, each with its own Godot). A smoke that fails under load is rerun once alone before
  you believe it. Keep runs short; do not run the full unit suite or every smoke.
- **Performance is part of every section**: nothing new may allocate per frame in flight, raycast more than it must,
  or search the scene tree per frame. Say in your note what your part costs per frame (headless, `Time.get_ticks_usec`
  round your step over 600 frames is enough).
- Note file: `docs/u27b/t37N_<slug>.md`, same shape as UPDATE 27's (the DECISIONS paragraph first, numbers, not done,
  what only the owner can do, a `## Wiki` section, a `## Morning report lines` section: three plain lines the owner
  reads on a phone, and the five settings to tweak first with their file and key).
- Commit messages start with your T-number and end with
  `Co-Authored-By: Claude <your model name and version> <noreply@anthropic.com>`.
- If a model safeguard stops you on a piece of the work: stub it, say so in your note, carry on with the rest. Do not
  look for a way round it.

## T-numbers
T-372 lead: setup · T-373 flight performance · T-374 flight controls (key hints, keyboard, ground avoidance) ·
T-375 flak at the edge · T-376 the fall (eject, parachute, demons) · T-377 bot mode in the tank and the jet ·
T-378 fixes · T-379 finish.
