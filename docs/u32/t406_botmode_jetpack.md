# T-406: in bot mode, a stuck agent uses the jetpack

The owner: "while in bot mode, if the bot ever gets stuck have it use jetpack perk if it needs too".
Branch `u32-2-botjet`. Code: `gravelight/bots/bot_rocket_jump.gd` (new, `BotRocketJump`), hooks in
`bot_locomotion.gd`, `agent_plan.gd`, `player_bot.gd`, two one-line hooks in `gravelight/player/player.gd`.
Numbers: `data/gravelight/ai/player_bot.json` `rocket_unstick`. Tests: `gravelight/tests/unit/test_t406_botmode_rocket.gd`,
probe `gravelight/tools_src/smoke_botmode_rocket.tscn`.

## Decision (DECISIONS style)

**T-406, 2026-12-09: the bot-mode agent's way out when stuck is Rocket Man's rocket jump.** (1) **What the
jetpack is.** No player item in GRAVELIGHT is called a jetpack. The only jetpacks are the Duesenlaeufer
zombies' (T-295, an enemy). The one perk that flies a player is **Rocket Man** (`perks.json rocket_man`, T-276 and
T-294): 2,500 Scrip, needs no power. Its machine is pinned to **Map 0 only**, in the V2 site's firing-control dugout
(`perk_layout.json fixed: rocket_man -> launch_bunker`). It is on no other map. Its active part is the **Rocket Jump**:
the `rocket_jump` action (X, D-pad left) throws the holder up at 8.5 m/s (about 2.6 m) and 6.5 m/s along the stick,
on the ground or once per airtime in the air (7 m/s up). Each use spends a charge, which comes back after the tier's
cooldown: 1 charge and 8 s; II 6.5 s; III 2 charges and 6 s; IV 4.5 s. That is what the owner calls the "jetpack perk".
Skyhook Sekt (an extra air hop at 0.6 x a jump) was weighed and turned down: a hop is not a jetpack, and it cannot
lift a body over a 2 m wall. (2) **What "stuck" means in the brain.** That is `BotLocomotion`'s stuck ladder
(`locomotion.json stuck`). Pressed against something: a re-plan at 1.5 s, a nudge (a short walk to a random navmesh
point 1.5 to 3 m off) at 2.4 s. No progress toward the goal: a re-plan at 2 s, the nudge at 4 s. From the first nudge
on, the time spent without leaving the stuck spot (escape_m 4) is counted: after 6 s the brain is told it gave up
and picks another goal. A teleport comes only where no human sees it. Other steps: the drop off furniture and the
hop back onto the navmesh. **The rocket jump is the next rung**: once the ladder has nudged and the body is still in
the stuck spot `after_nudge_s` (2 s) later, about 4.4 s after it first pressed. That comes after the ladder's own
re-plan and nudge, and before the brain gives up. (3) **How it is used**: as a player uses it. The locomotion turns
the stick toward the aim (the path point 3 m on, or the nearest navmesh point with no path) and calls
`Player.try_rocket_jump()` that frame, through the Player's own rules: charges, cooldown, a blast at the feet,
`_mantle_air` for a ledge caught in flight. The agent steers the flight for at most `max_burn_s`. A second charge
goes near the top when a wall still holds it (tier III). It re-plans where it lands. (4) **Never when it would do
harm.** It does not fire with less than 2 m clear over the head (one ray up from the head), toward a spot outside
BoundsGuard's bounds or into a shut zone, or while downed, carried (a vehicle, a ladder, a zip line, the horse),
mantling, wall-running, diving, in a cutscene (`GameState` flag) or a takedown (`Takedowns.State.active`).
(5) **The landing guard.** The human's chain-move rule does not run for a bot-driven body (parkour is off in bot
mode), so the agent applies the same rule itself (`landing_illegal`). A landing in a shut zone, or outside every zone
after taking off in one, goes back to the take-off at once. A landing more than `parkour.nav_guard_dy` (1.8 m) over
the navmesh is usually the top of what held it (the probe's first runs landed on the 2 m wall's top every time). It
gets `roof_walk_s` (1 s) to walk off toward the aim, and goes back if it is still up there or lands that high again.
That is the agent's own call: a human's roof landing goes back at once. (6) **"If it needs to": buying it.** The
agent's perk order (`personality_player_agent.json`) lists Rocket Man 12th of 12 with a cap of 6, so it never bought
it. Now an agent that has been stuck `buy_after_stuck` (2) times in the match puts Rocket Man next in its plan
(`AgentPlan.current_for`). One stuck episode = a ladder still in the stuck spot `after_nudge_s` after its nudge,
counted once. The other conditions: the machine stands on this map (Map 0 only), the plan's current step is not
`firm` (Ironhide is firm), the perk cap leaves room for every perk the plan still has to buy, the round is at least
`perk_min_round`, the Scrip covers 2,500 + the 300 reserve (+ `buy_extra_keep`, 0), and the machine (or the closed door on the way to it) can be walked to from where it stands. A step it cannot reach would hold the plan's own step back, so it is not planned then. The reason travels on the
errand's label, "drink Rocket Man (2500 Scrip) (stuck 2 times this match: its rocket jump gets it out)", which the
planner's `[planner]` line prints. No match buys it at the start: no stuck episodes, no purchase. (7) **Squad bots:
off, and not behind a switch.** The hook does not serve them for free: `Player.try_rocket_jump` refuses any body
that is not a parkour human or (now) the bot-driven agent, and a squad bot's charges never tick. A data switch for
them would be a switch that does nothing, so there is none. `BotLocomotion.rocket` is null for every squad bot.
(8) **The Player hooks**, both one line in `player.gd` and neither changing a human's rocket jump: in
`try_rocket_jump`, `not _pk_on()` became `not (_pk_on() or bot_driven)`, and the hint counter (`RocketJump.count_use`)
skips the agent's presses, so the owner's "ready" reminders are still his. The charges while bot-driven are ticked
by `BotRocketJump.tick_charges`, with the same `RocketJump.numbers` / `recharge` rules as `Player.rocket_jump_tick`.
The Player's own frame returns before that tick while bot-driven, so bot mode used to freeze the charges.
(9) **Logs**, in the owner's game log: `[botmode] stuck N s at (x, y, z): jetpack (Rocket Man's rocket jump, up and
toward the path 3 m on; charge 1 of 1)`; `... : no jetpack (no headroom: 1.1 m over the head | Rocket Man is
recharging | ...)` once per episode for an agent holding the perk; `[botmode] stuck 2 times this match: Rocket Man goes
next in the plan (...)`; `[botmode] bought Rocket Man for its rocket jump (stuck 2 times this match) ...`; and the
flight's end (`came free: landed ...`, `up on top of it ...`, `landed where it may not stand ...: back where it took off`).
`botmode status` in the console adds the counts.

## The numbers (`player_bot.json rocket_unstick`)

| key | value | what |
|---|---|---|
| enabled | true | the whole rung |
| after_nudge_s | 2.0 | seconds after the ladder's first nudge, still in the stuck spot, before the jetpack (the ladder gives up at 6) |
| min_headroom_m | 2.0 | the least clear height over the head (one ray) |
| aim_ahead_m | 3.0 | the aim: this far along the path |
| max_burn_s | 2.0 | the longest it steers a flight (the burn's longest time) |
| free_m / free_gain_m | 2.0 / 1.0 | it came free: landed this far from the take-off, or this much nearer its aim |
| roof_walk_s | 1.0 | time to walk off the top of what held it |
| retry_gap_s | 0.6 | after a landing (or a refused press), the next press no sooner |
| air_second, air_press_vy, air_blocked_m | true, 0.5, 0.8 | the second charge in the air: near the top (vy under 0.5) and still within 0.8 m of the take-off |
| buy, buy_after_stuck, buy_extra_keep | true, 2, 0 | the purchase rule |

## What ran

All headless (`--headless --audio-driver Dummy`), in the worktree, on the final code unless noted.

- Script check (`check_scripts.gd`): 1,366 scripts, 0 failed.
- `-gselect=test_t406`: 11 of 11 tests, 59 asserts. They cover: stuck long enough + the perk + headroom -> use; no
  headroom, downed, a vehicle, climbing, a cutscene, a takedown, not playing -> no; no perk, no charge, just landed,
  airborne, no aim, off the map, a shut zone -> no; not stuck -> never (before `after_nudge_s` -> not yet); stuck twice
  + can afford -> planned, and every way it is not (once, never, short of the reserve, owned, no machine, a firm step,
  a planned perk's slot, round 1, the switch); the aim along a bent path; the landing guard. Body tests: the ray finds a
  2.6 m ceiling; the agent ticks the charges and a bot-driven body (pk_test off) presses the jump, is thrown up, spends
  the charge, leaves the hint counter alone, and the charge comes back after the cooldown.
- `-gselect=test_bot` (20 scripts, 272 tests), `test_player_bot` (21), `test_t294_rocket_man` (10): all pass (run
  before the last two small edits: the cheap-first check and the reach condition on the plan step).
- The probe `smoke_botmode_rocket` on Map 0 (a ring 1.6 m inside radius, 2.0 m high, 16 boxes, on the airfield at
  (-454.8, 0.5, 17.0); the goal 7 m east): **PASS twice** on the final code (and on the run before the reach
  condition). Without Rocket Man: no rocket jump, still in the ring after 10 s, 3 to 4 nudges (the old ladder), one
  stuck episode, then a second. From the ring, Rocket Man's machine (119.2, 0.0, 26.2, zone STELLUNG) is not in reach,
  so the plan's own step stands. From 3 m in front of the machine, the step is
  `{perk: rocket_man, why: "stuck 2 times this match: its rocket jump gets it out"}` and the errand's label is
  "drink Rocket Man (2500 Scrip) (stuck 2 times this match: its rocket jump gets it out)". With Rocket Man: `stuck 4 s
  at (-453.6, 0.0, 17.0): jetpack (...)`, the flight goes up the wall to 2.65 m and onto its top, it walks off, and
  "came free: landed 3.7 m from the take-off (2.3 m on toward its way out)". **Out of the ring at 6.4 s** after the
  wedge (the limit was 12 s), then on to its goal (0.7 m off), on its feet. The first versions failed on that wall
  top: the throw from right against the wall is all vertical, and the old guard sent the landing back. That is why
  `roof_walk_s` exists.
- `smoke_botmode` (the existing one): **PASS four times**, twice on the final code (kept moving 170 / 161 m, not stuck
  0.0 s) and twice on the code just before. No jetpack line in it: the agent never got stuck there.
- `smoke_jetpack_zombie` was not run: it is the Duesenlaeufer (an enemy), and its code is untouched. The player's
  rocket jump has no smoke of its own; its unit test (`test_t294_rocket_man`) passed.

## Found in the brain's existing stuck handling (not changed here)

- **The agent's own camera counts as a human who sees it.** `BotLocomotion._unseen` skips bots but not the bot-driven
  player, and a spot within 2 m of a human's eye is "seen". So the ladder's teleport never fires for the agent in its
  first 16 s after the nudge. After that it may only land on a spot the agent's own view cannot see, and only after 36 s
  can it land anywhere. Before this rung, a really wedged agent stood there for 16 to 36 s in front of the owner (with
  the brain told it gave up at 6 s, so it tries other goals meanwhile). Left as it is: it is the right rule for squad
  bots, and the rocket jump now comes long before it.
- **Bot mode froze Rocket Man's charges.** `Player._physics_process` returns before `rocket_jump_tick` while
  `bot_driven`, so a charge spent before F6 did not come back while the agent played. Now the agent ticks them.
- **The agent could not rocket-jump at all.** `try_rocket_jump` asked `_pk_on()`, which is false in bot mode.
- **The agent never bought Rocket Man**: last of 12 in its perk order, with a cap of 6.
- **Nothing in the ladder reached the game log** (only `BotMetrics`), so the owner's logs cannot say where the agent
  got stuck. The new lines do, for the jetpack episodes.

## Not proven

- Nothing was seen on a screen. All runs were headless.
- **Where on the real maps the agent gets stuck is not known.** The owner's game logs
  (`AppData/Local/ClaudeZombies/game/logs/`, four files from 12-02 to 12-09, bot mode switched on in four sessions)
  hold no stuck lines: the old ladder logged nothing to the game log (only `BotMetrics`). The new lines will name the
  places.
- The probe's wedge is a ring of colliders on open ground. In it the agent's own locomotion (ladder and rung) walks to
  a fixed goal with its brain asleep, the way PlayerBot's board_tank walk drives it. The brain choosing its own goals
  inside a real wedge was not run.
- Rocket Man stands only on Map 0. On the other maps the agent can never own it, so the rung and the purchase do nothing
  there and the old ladder stands alone.
- The purchase is planned only while the machine (or the closed door on the way to it, AgentPlan.errand_for's rule) can
  be walked to from where the agent stands (`BotBrain.shop_stand` / `door_toward`, asked every 2 s). From the probe's
  spot on the airfield it could not be, from the V2 dugout it could. Whether an agent stuck somewhere on Map 0 then
  really walks to the dugout and drinks it in a real match was not run: the economy's walk there is the existing one.
- Only tier I was flown (1 charge). The tier III second charge in the air, the shut-zone put-back and the
  bounds/headroom refusals in the world are covered by the unit tests' pure rules (headroom also in a body test), not
  by a flight.
- The agent's take-off blast is the perk's own: it hurts the dead at its feet and makes them reel, as a player's does.
- If `movement.json parkour.enabled` is ever set to false, humans lose the rocket jump but the agent keeps it (the hook
  lets bot-driven bodies through without asking parkour).
