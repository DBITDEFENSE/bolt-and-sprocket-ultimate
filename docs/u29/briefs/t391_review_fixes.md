# Brief T-391: the review's fixes ("fix all")

A `/code-review` of the UPDATE 28 merge (`git diff a6d14113~1 a6d14113`) gave the findings below. **They were found
by reading; nothing was run.** For each: confirm it first (a failing unit test or a small probe that shows the
failure), then fix it at the cause, then show the test passing. If a finding is wrong, say why in your note and
change nothing. Do the four bot items (1, 2, 3, 5) first and hand them back as "Milestone 1" in your note with a
commit: the flak line (T-394) adds a shop kind on top of them and waits for it.

## Important
1. **Bots buy through a wall** (`gravelight/bots/bot_brain.gd` about line 1668). `_sees_use_point` accepts any hit
   within `sight_slack_m` (0.6 m) of the use point; a wall-buy's use point is 0.12 m off a 0.3 m wall (gen_map00
   `T`), so a ring spot behind the wall counts as in sight and `shop_stand` returns it. Accept a hit only on the
   shop's own body or area, or make the slack smaller than a wall. Then count, per map, how many shops share a wall
   with another room (the answer goes in your note) and show one such wall-buy on Map 0 with its room shut is not
   bought.
2. **The bot-mode agent ignores the shop rule** (`gravelight/bots/agent_plan.gd` about lines 440 and 455).
   `AgentPlan.errand_for` still offers a tonic machine or wall gun by `reachable(_front_of(...))`, with no stand and
   no `shop_skipped` check, so a shop the economy list just dropped is offered again at once and the agent starts and
   fails twice a second. Use `shop_stand` and `shop_skipped` there and pass `stand`. Also `finish_task`
   (`bot_brain.gd` about line 871) records a give-up for the power switch, which no list skips: its "gave up ... 60 s"
   line is untrue; make the line true or make the skip real.
3. **One slow walk bans a shop for 60 s** (`gravelight/bots/bot_tasks.gd` about line 32). `BotTasks.run` marks every
   expired errand with no hold as "timed out on the way" and `finish_task` turns that into `give_up_shop`, but the
   errand's time is 20 s plus (flat distance - 20 m) / 3.5: a machine 5 m away on the flat and 60 m by the stairs
   runs out mid-walk, and so does a bot at the 0.35 speed factor. Give up only on "no way there", "stuck" or the wrong
   floor, or time the errand by path length. A bot at the shop whose hold was just reset to 0 for a weapon swap must
   not get the label either.
4. **Remote walkers' plain snow prints are all right feet** (`gravelight/world/vfx/gore_fx.gd` about line 947).
   `RemoteBody` calls `footfall` with `left` -1 ("alternate") but the side only alternates inside `elif slot >= 0`
   (walkers with blood on their boots). Keep the last side per walker for untracked ones too, or have `RemoteBody`
   pass its own flag.

## There before the merge
5. **The squad forgets a live power-up** (`gravelight/bots/bot_squad.gd` about line 110). `powerup_collected` and
   `powerup_expired` call `remove_powerup_at(id, Vector3.INF)`, which erases the first board entry with that id,
   whichever pickup it is. Remove by the pickup's node or position.

## Small
6. **Prints from things that are not steps** (`gravelight/player/player.gd` about line 2453). `_footstep` is also
   the sound hook for going prone, landing, a mantle, a wall run, a jump and a slide; none advance `_step_count`.
   Lay prints from the stride branch (about line 1026) only, or pass a flag for real steps.
7. **Wall blood on Map 0 always takes the wood look** (`gore_fx.gd` about line 439). `_exit_spatter` asks `_ground`,
   which uses the floor table (default "wood" on `map00_crossroads`). For walls use `Effects.surface_of` (it has a
   per-map wall default) or give walls the stone look unless a surface meta says wood.
8. **Blood on a gun that is not in hand** (`gravelight/weapons/weapon_holder.gd` about line 1949). With empty hands
   `_rebuild_gun_now` returns before `blood.dress`, so GunBlood keeps the old gun's key, and blood is stored per
   weapon id, not per gun. Dress with nothing in the empty-hands branch and clear a weapon's entry when the gun is
   given up (the Crucible, a trade at a wall).
9. **Far remote bodies still lay prints** (`gravelight/player/remote_body.gd` about line 1514). `footfall` runs
   before the 20 m test the footstep sound uses two lines below: each step costs a ray or two and a slot in the
   96-print ring. Apply the same distance test first.
10. **The shop-floors smoke passes on nothing** (`gravelight/tools_src/probe_shop_floors.gd` about line 370).
    `all_used` compares counts with `_tests.size()`, so zero tests is 0 == 0 and PASS. A judged run needs at least
    one test.
11. **A stale note** in `data/gravelight/ai/economy.json`: the bench's `_t382_doc` says the two money rules are off,
    the values beside it turn them on (`_t388_doc` says why). Make the note true.
12. **A hard-coded home path** in `tools/wsl_u28_gore_shots.sh` line 11 and `tools/wsl_perf_flight.sh` (the render
    lock under `C:/Users/Devin/PROJECTS/...`), against CLAUDE.md. The lock must still be the same one folder for
    every worktree: derive the main checkout from `git rev-parse --git-common-dir` (or the script's own path with
    `/.wt/<name>` and `/.claude/worktrees/<name>` cut off) and keep the fallback.

## From the owner's game log (`.smoke_logs/u29/owner_game_2026-12-08.log` in the main checkout, lines 10 to 19)
13. **A script error at every start**: `SCRIPT ERROR: Invalid call. Nonexistent 'int' constructor.` at
    `gravelight/autoload/settings.gd:679` (`boot_line`), after `Property not found:
    'rendering/driver/threads/thread_model'`. Read the setting safely and print the line it was meant to print.

## Yours and not yours
Yours: the lines above. Not yours: maps, the jet, the airship, a new shop kind (T-394). Tests go in
`test_u29_review_fixes.gd` (one test per finding where a unit test can show it). Run once at the end:
the script check, `-gselect=test_u29_review_fixes`, `-gselect=test_bot_brain`, the gore and footprint tests T-386
added, and the smokes `smoke_bots_shop`, `smoke_bots_shop_m0`, `smoke_shop_floors`, `smoke_botmode` (the
`bench` check of `smoke_bots_shop_m0` is a known intermittent: rerun it alone once before you believe a failure).

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/day-cycle`, branch `u29-1-fixes`.
Note: `docs/u29/t391_review_fixes.md` with a table: finding, confirmed how, fix, test.
