# Brief: T-370, section 10 "Tests, smokes and the soaks" (Sonnet, effort medium)

Read `docs/u27/WORKER_RULES.md` and `docs/u27/CONTRACT.md` first (binding), then `docs/work_orders/UPDATE_27.md`
(all once; section 10, and section 2's "Balance" line), then the notes of what you measure: `t361_takedowns.md`,
`t362_takedown_look.md` (bots take takedowns, chains of at most 2), `t363_assist.md`, `t364_runway.md`,
`t365_weapons.md`, `t367_v2.md`, `t368_demons.md` and its second pass. Your note is `docs/u27/t370_soaks.md`.

You build measuring tools and run them. **You do not retune a section's feel**: you may change numbers in
`takedowns.json` under `chain` and `reward` (the chain's Scrip bonus, its window and the cooldown) to bring the
takedown curve back, as section 2 orders; anything else you report to the lead with the numbers.

**Read the tools you stand on:** `tools/ai_soak.sh` and what it runs, `tools/bot_perf.sh`, `tools/tick_perf.sh`,
`tools/perf_census.sh`, `gravelight/tools_src/perf_map00.gd`, the bench scenes (`bench_*.gd`), `tools/build_web.sh`,
`gravelight/tools_src/jet_test_pilot.gd` (Easy mode, the circuits), `smoke_jet_flight.gd`, `smoke_autoland.gd`,
`smoke_v2_intercept.gd`, `demon_probe.gd`, how a setting forces the min-spec profile (the graphics presets in
`GLSettings`; DECISIONS on the min-spec / web profile).

## 1. The takedown balance soak (section 2)

Bots only, headless, seeded, the same seeds before and after: **Crossroads Inn (Map 0) and Kaltenbrunn**, four
bots, at least 6 seeds a map, each run to the squad's wipe or round 25. Columns: rounds reached, downs per round,
Scrip per round (earned), kills per round by kind (shot / melee / takedown), takedowns per round, the longest chain.
- **BEFORE** = takedowns off. Find or add one switch for it (a rule or a dev flag that makes `Takedowns.try_start`
  refuse for everyone; data or a command-line flag of the soak, not a new menu row) and say where it is.
- **AFTER** = today's `u27-lead`.
- The goal: the AFTER curve stays close to BEFORE: rounds reached within 10 %, Scrip per round within 10 %, downs
  per round not lower by more than 15 % (takedowns must not make the squad safer than shooting does), takedown
  kills under about a quarter of all kills. If it is outside, tune `chain` / `reward` / the cooldown, rerun the
  seeds that moved, and log each step's numbers. If the bots simply never take takedowns, say so with the number
  and what gates them, and stop there.

## 2. The flight soak (section 10)

A scripted **Easy** pilot (the "novice" from T-368b's probe if it is merged: lag and wander on its aim) flies **ten
sorties**, seeded, headless, each: take off, kill demons for 90 s, drop two bombs on a marked ground target, shoot
at a rocket launch (force one with the console's `v2 launch`), land (five sorties by pointing, five with the
auto-land). Columns per sortie and totals: took off, demons killed, demon hit rate, bombs within 15 m, rocket shot
down, landed without a wreck, airframe at the end, crashed (where and why).
- **AFTER** = today's `u27-lead` on Easy.
- **BEFORE** = the same script on the level that is UPDATE 23's flying: Direct with the demons' old numbers is the
  nearest thing in today's tree; better, run it on the commit before UPDATE 27 (`git worktree` is not yours to add:
  ask nothing, use `git show <commit>:path` only for data, and take BEFORE from the numbers already measured in
  `docs/u27/t363_assist.md`, `t364_runway.md` and `t368_demons.md` if a run on the old tree is not possible; say
  which you did).
- Watch for this while you are there: on Easy the landing approach used to switch on when the jet flew low toward
  the strip while shooting; the lead added a hold (`approach_combat_hold_s`). Count every time the gear came down
  above 300 km/h in the soak.
- Make `smoke_jet_weapons`' "the salvo hits the marked target" check seeded (it failed once in three runs on
  scatter); T-365's file, a one-line seed is fine.

## 3. Performance (section 10)

On the **min-spec profile** and on the **web** export's settings: the cost of (a) a chain of takedowns with their
effects in a round-15 crowd, (b) four missiles and a salvo in the air with their trails, (c) the airship fight
(when T-369 is merged; if it is not, measure what is there and leave the row marked "not merged"). Headless tick
cost for all three; one rendered off-screen run each for frame time if the tools allow (rendered runs are approved;
one at a time; never kill a Godot you did not start). Build the web export once with `tools/build_web.sh` if it
runs here and report its size and whether it starts headless; do not deploy. Report a table: the scene, the
profile, average and worst frame or tick, what the budget is, pass or not. Fix only a plain waste you find (a pool
not used, a per-frame allocation); report the rest.

## 4. The checks

`test_u11_egg_guard` green. Do **not** run the full unit suite or every smoke: the lead does that at the finish.

**Finish** with `docs/u27/t370_soaks.md` (the DECISIONS paragraph first; the three tables; the before / after lines
for the morning report in plain words; every number you changed and why), committed on your branch, and a short
final report.
