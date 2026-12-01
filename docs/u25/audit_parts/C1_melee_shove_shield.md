# UPDATE 25 audit part C1: §6 MELEE, SHOVE, BODY SHIELD (plus the dive's knockback)

Read-only audit of branch `u25-lead` (bc89ea00). Paths are from the repo root; `zombie.gd` = `gravelight/enemies/zombie.gd`,
`weapon_holder.gd` = `gravelight/weapons/weapon_holder.gd`, `player.gd` = `gravelight/player/player.gd`,
`net_match.gd` = `gravelight/net/net_match.gd`. Line numbers are of this commit. "Measured" = a headless run of a
scratch script against the real `Zombie` class (6 zombies on a test floor, Jolt, 60 Hz; nothing in the repo changed);
everything else is read from the code and not run.

**Short version.** The knife lunge exists and works (keep, lift its literals into data, add view magnetism). The
knockback primitive exists (`Zombie.external_push`) and gives 1.6 m with the order's numbers, but it has no stagger, no
puppet forwarding, a state-timer bug that kills every fling's throw, and zombies have no fall rules at all. Shove, body
shield, their keys, flags, bot and online parts are all **build**. Both ledges the order names are fully railed today.

---

## 1. Audit table

| Item | Exists today (file:function:line, value, data key) | Target (§6) | Verdict | Notes and risks |
|---|---|---|---|---|
| **Knife lunge** | `weapon_holder.gd:_tick_melee:1507`. On press: `_melee_t = swing` (`weapons.json melee.trench_knife.swing` 0.55 s), `_cancel_reload()`, sound, `_report_fire(3, ...)` (:1522), target = `_melee_target(lunge_range, 40.0)` (:1523, `lunge_range` 3.5 m eye to chest), and if `d > reach * 0.8` (:1526, `reach` 2.0) then `player.lunge_toward(pos, min(lunge_distance, d - 0.9))` (:1527, `lunge_distance` 2.5 m). `player.gd:lunge_toward:2567`: `_lunge_t = 0.15`, `_lunge_vel = dir * distance / 0.15`; consumed in `_update_movement:668-670` (overrides walk accel; step assist skipped :736). Refused while `carry != null`. | lunges at a zombie within ~2 m, CoD style | **keep** (code) + **tune** (data) | Today's reach is longer than the target: acquires at 3.5 m, travels up to 2.5 m, stops 0.9 m short. Proposal: Classic = today; Heavy `lunge_range` 3.0, `lunge_distance` 2.1 (see §5). Literals to lift into data: `40.0`, `0.8`, `0.9` (weapon_holder.gd:1523-1527), `0.15` twice (player.gd:2572-2573). The lunge is not step-rate independent: it runs `ceil(0.15 / dt)` ticks at a fixed speed, so 2.5 m at 60 Hz is 2.78 m stepped at 30 Hz and 2.55 m at 144 Hz (arithmetic, not run). The game's physics tick is fixed at 60, so play is unaffected, but §9's 30/60/144 controller test will see it: clamp the last step to the distance left. No line-of-sight test in `_melee_target` (:1559): it lunges at a zombie behind a wall or outside a barricade. No unit test covers the lunge today. |
| **Magnetism cone** | Target pick only: `_melee_target(max_range, cone_deg):1559` takes the nearest zombie with `fwd.dot(to) > cos(cone_deg)`; the caller passes the literal `40.0`, which is a **half-angle** (an 80 degree cone). The body moves toward the target; the view is never turned. Strike arc is separate: `arc_deg` 70 (half 35) around the **body** forward (:1532, :1537). | a short magnetism cone | **extend** | Add a view nudge (yaw, a little pitch) toward the lunge target over the lunge, capped (data: `magnet.max_turn_deg`, `magnet.seconds`), scaled by §3's "Reduce camera motion". Make the pick cone a data key and narrow it for Heavy. Local human only (bots aim themselves, `bot_aim.gd:melee:1225` has no lunge). Touches the look path (`player.gd:_apply_look:392`), which §2/§3 also edit. |
| **Keep damage and one-hit rounds** | `_melee_strike:1530`: 0.13 s after the press (literal, :1511), every zombie within `reach + 0.4` (+0.3 slack, :1531/:1542), `abs(dy) < 1.6`, inside the arc; nearest `targets` (1) take `damage` 150 as `take_damage(dmg, &"torso", melee_id, pid, &"melee")` (:1551). Multipliers: Dutch `player.json traits.dutch_melee_mult` 1.1 (:1535), Muster Whetstone `melee_damage_mult` 1.25 (:1536). Zombie health `rounds.json health` 150 + 100/round to round 9, x1.1 after (`round_manager.gd:zombie_health:45`): the knife one-hits in **round 1 only** (150 vs 250 in round 2; 206 with both multipliers). E-Tool 1000: one-hit through round 9 (950), not round 10 (1045). Melee kill pays `economy.json kill.melee` 130. A melee hit always staggers a CHASE zombie (zombie.gd:2437) and breaks a sprinter's grab (:2398). | keep | **keep** | Do not touch `damage`, `targets`, `arc_deg`, `swing`. Lift `0.13`, `0.4`, `0.3`, `1.6` into data unchanged. Client path: the strike calls `take_damage` on puppets, which sends `NetMatch.send_hit` (zombie.gd:4515); the host's `validate_hit` (net_match.gd:460) only checks range <= `net.json hit_validate.max_range_m` 240 m for non-bullet kinds. |
| **Knife upgrade hook / bayonet** | Hook exists: `weapon_holder.gd:set_melee:506` (forwarded online, `net_match.gd INV_OPS:55`), `_rebuild_knife:2072` builds `WeaponModels.build(melee_id)`; rows `weapons.json melee.{trench_knife, etool, coal_shovel}`; the E-Tool is a wall-buy (`wall_buy.gd:38,105`, `wall_price` 3000). **No bayonet model exists.** `weapon_models.gd` has only a "bayonet lug" on the trench gun (:1468) and a "bayonet bar" on the Type 100 (:1573). Melee models: `_w_trench_knife:2003`, `_w_etool`. | leave a hook; "a bayonet model already exists" | **keep** (hook) / the bayonet is **build** if wanted | The order's premise is wrong on the model. The hook asked for is already there: a new `melee.<id>` row plus `set_melee()`. Recommend: document the hook, add a disabled `bayonet` row to data, list the missing model in NEEDS_DEVIN, build nothing. |
| **Shove: key** | No `shove` action. `data/gravelight/input_defaults.json`: every letter near WASD is taken; free letters K L M O P; `Alt`, `CapsLock`, `I` are bound only to jet actions that act only in the cockpit (the file's `_doc` already shares Shift, C, Q, E, V, Space that way). Every pad button is taken (`_doc`; guarded: `test_mark_orders.gd:343-351` D-pad up and middle mouse, `test_t294_rocket_man.gd:197-226` X and D-pad left, `test_player_bot.gd:49-56` F6, `test_mondlicht_u10.gd:60` H). `GLSettings.apply_input_defaults` (`gravelight/autoload/settings.gd:390`) knows `key`, `mouse` (LEFT/RIGHT/MIDDLE only, :6), `pad`, `pad_axis`; no chords. | a new key, free defaults on keyboard and pad | **build** | Proposal in §3.8: keyboard **Alt**, pad chord **LT held + R3**. Needs an `ACTION_NAMES` row (`gravelight/ui/menu_settings.gd:11`). |
| **Shove: effect** (1.5 m back, stagger, little damage) | Primitive: `zombie.gd:external_push(v, seconds, by_player, weapon_id, land_damage):1956` and `_update_push:1980`. **Measured:** `external_push(Vector3(6,0,0), 0.25)` on a chasing zombie moves it 1.60 m in 16 ticks, state stays CHASE (no stagger), no damage. Stagger: `force_stagger():2283` (CHASE/ATTACK only; length `enemies.json ganger.stagger_seconds` 0.35 s; forwards from a puppet via `send_zombie_effect(&"stagger")`). Zero-damage stagger idiom: `take_damage(0.0, ..., 0, &"melee")` (player.gd:2783). Knockdown: `_knockdown():2495` (private; only for `can_crawl` kinds; `anim.json knockdown` down 0.9 s + getup 1.0 s). Player-side analogues: Marathon IV sprint knockdown (`perk_manager.gd:_tick_knockdown:1348`), Blastproof slide shockwave (`player.gd:_start_slide:1884-1891`), Skyhook stomp (`perk_manager.gd:hop_stomp:900`). | knock back ~1.5 m, stagger, little damage | **build** on `external_push` (**extend** it) | `external_push` returns at once on a puppet with no forward to the host (:1957), ignores EMERGE / TO_WINDOW / WAIT_WINDOW / TEAR / CLIMB / CLIMB_LINK (:1959), and pushes Foreman/Screamer/HomageBoss at 0.33x by class test (:1961). Do **not** pass `land_damage > 0` (see the bug in §6.1). Do not use kind `&"melee"` for the shove's damage: it would pay the 130 melee kill, count for the knife challenges (`progression.json`, `challenges.json` `"melee": true`), trip boss mechanics that listen for melee (`cousin_hammer.gd:372`, `homage_boss.gd:919`), and every non-fire hit pays `economy.json hit_nonlethal` 10 (zombie.gd:2405), so a spammed shove would mint Scrip. Use a new kind `&"shove"` that pays no `hit_nonlethal`. |
| **Shove: ledges** (quay, wing walk; "die by the fall rules") | **Zombies have no fall rules.** (a) `y < -30` anywhere: `_recycle_for(&"fell")` (zombie.gd:613) = `RoundManager.requeue()`, no kill, no pay, the zombie comes back. (b) Only a fling with `land_damage > 0` that passes `Zombie.kill_plane_y` dies: `take_damage(hp + 1, ..., &"world")` plus `economy.json returned_kill` 100 (zombie.gd:1996-2003; `kill_plane_y` -15 static :183, set only by `groom_controller.gd:184` to `map04c.json groom.kill_plane_y` -25; the comment "MapRoot sets it" is wrong). (c) No landing damage by height. **Measured:** a zombie shoved off a 6 m ledge lands at the bottom at full health in CHASE; later the stuck (15 s) or no-progress (40 s) checks recycle it. Players have no fall damage either (`player.gd:_on_landed:860` deals none; `perks.json` `fall_damage_immune` is read by nothing; `BoundsGuard` rescues with "no damage, no down"). **Both named ledges are railed:** Totenhafen (`map02_totenhafen`): quay parapet 1.1 m (`gen_map02.gd:643`), landing-stage kerbs 1.0 m guarded by `test_map02_edges.gd` (written because shoved zombies fell out of the world there), every pier, apron and catwalk edge `rail()` 1.05 m (`gen_map02.gd:805-831`). Below the piers: basin floors at y -6 with colliders, tide water plane at -4.0 / -2.2 (`map02.json tide`), no kill volume. Seaward of the parapet: no colliders at all. Kranich (`map04b_kranich`): the wing walk deck at `map04b.json flight.wing_walk.deck_y` 3.4 has `WingRail_*` colliders 1.05 m on every edge (`gen_map04b.gd:300`, "the rails keep you on it"); nothing below (the diorama floor is at -186, no collider). **Measured:** a 1.0 m rail stops a 6 m/s shove at 0.8 m. | push zombies off ledges; they ragdoll and die | **build** | Three things are missing: a fall-kill rule for shoved zombies, a way over the rails, and a dead body that keeps falling. Design in §3.5. The gym's "ledge over a pit" (§8) has no rail, so the unit test and the smoke can pass there while the two real maps still need authored spots: say so in the report rather than claim the quay works. |
| **Shove: limits** (cooldown, stamina) | Stamina is private: `player.gd` `_stamina` (:111, seconds of sprint left, max `player.json sprint_duration` 4.0 x Muster `sprint_duration_mult`), drain 1 s/s (:849), `_stamina_wait` = `sprint_recharge_delay` 1.5 s (:850), refill at a literal 1.5 s/s (:855), perk stat `unlimited_sprint` (Marathon Malt, :844). No accessor (bots read `player.get("_stamina")`, `bot_trainer.gd:467`), no HUD bar. Owner-side only: the host never sees a client's stamina. | a short cooldown and a stamina cost | **build** | Add `Player.stamina()`, `stamina_max()`, `spend_stamina(seconds) -> bool` (sets `_stamina_wait`). §2 owns these lines (Heavy changes the recharge delay to 1.0): contract the accessor names. Online the host can only enforce the cooldown and the range (pattern: `net_match.gd:net_by_trick:1548`, a per-pid time gate); stamina stays the owner's, like their health (D-065). |
| **Shove: boss / special flags** | No flags. Today's rules are class tests: `external_push` (:1961), `lift` (:2029), `lodestone.gd:is_boss:49`, `undertow.gd:is_boss:35`, `bot_perception.gd:is_boss:196` (adds `ai_counters.json` `boss`), `perk_manager.gd OVERCLOCK_BOSSES:53`. `force_stagger()` is a no-op on Foreman (`foreman.gd:593`), HomageBoss (`homage_boss.gd:781`) and ShieldCell (`shield_cell.gd:169`); the Test Pilot's override turns any stagger in the air into the Lodestone "catch" (`testpilot.gd:602`). | each gets a data flag: staggered, resisted or immune | **build** | Table in §2. Never route the shove through `force_stagger()` on a boss. Tagged variants keep `enemy_id == &"ganger"` and are told apart by host-only metas (`kielholer`, `groom`, `bordschuetze`, `jetpack`; `person` and `jetpack` also reach clients), so a client cannot know a puppet's flag: the host decides. |
| **Body shield: switch** (on in Story, off in Classic Rules) | Mechanism exists: `GLSettings.values["classic_rules"]` (settings.gd:79, default false = the story rules; UI `menu_settings.gd:136`, `pause_menu.gd:664`). Online the host's value is applied on every peer at match start (`gravelight/autoload/net.gd:apply_lobby_rules:1182`, lobby key `classic`). The exact pattern to copy: `HardTruth.enabled_for(values)` (`gravelight/world/hard_truth.gd:48-54`, setting `hard_truth` auto/on/off at settings.gd:80, test `test_hard_truth.gd:81-90`). | config switch, on by default in Story, off in Classic Rules | **build** (copy the pattern) | New setting `body_shield: "auto"` + `BodyShield.enabled_for(values)`. `classic_rules` is already the host's on every peer, so `auto` needs no new replication; for `on`/`off` the host's own choice must reach clients: `GameState.flags` rides the 5 Hz state (`net_match.gd:_send_state:873`, key `f`). |
| **Body shield: grab** | Nothing (the only grabs are zombie on player: `_start_grab:1712`, Kielholer, the bosses). Closest state: `State.LIFTED` via `lift():2027` / `_update_lifted:2057`: no AI, no nav, avoidance off, window released, slow stagger clip (`_enter` :534-535), replicated by the snapshot's state byte. | grab a staggered zombie, hold it in front with the left arm | **build** | "Staggered" today lasts 0.35 s (`stagger_seconds`), too short to grab: the shove needs its own longer stagger. New `State.HELD` must be appended after `LIFTED` (zombie.gd:22) because the int goes over the wire (net_match.gd:953). |
| **Held: zombies in front hit it; own health; breaks** | A zombie's hit is `target.take_hit(damage, self)` (zombie.gd:1698; `ganger.damage` 50, `attack_range` 1.5, `attack_windup` 0.45); bosses call the same with themselves as source. `player.gd:take_hit(amount, _source):2670` ignores the source today; for a remote human it forwards `&"hit"` to the owner (:2673-2676) before any filter; perks filter at :2682. Target choice is `_nearest_player():2331` (unchanged by a shield). | absorb frontal hits until it breaks; breaks early when hit from behind | **build** | One hook at the top of `take_hit` on the authority, before the forward, covers every attacker (§3.4). Decide by data whether boss hits are absorbed (proposal: no, they pass and break it). Explosions and scripted damage pass `null` as the source and are not absorbed. |
| **Held: move at ADS speed** | `player.gd:648`: `target_speed *= weapons.move_mult() * lerpf(1.0, weapons.ads_move_mult(), weapons.ads_t) * ...`; `movement.json ads_move_mult` 0.6 (`weapon_holder.gd:ads_move_mult:372`). A carry status also exists (`enemies.json status.ballast.move_mult` 0.5 via `apply_status`). | move at ADS speed | **extend** (one factor in line 648) | Reuse the ADS key so Heavy's 2.9 m/s follows automatically. Sprint, slide, dive, mantle, wall-run must be blocked while holding: all §2 code. |
| **Held: pistol one-handed** | Exists as Ballast v2 (T-153): `weapon_holder.gd:set_carry_limit(on):217` switches to `pistol_slot():226`, `carry_allows(w):234` = pistol class only (`weapons.json` class `pistol`: m1911, walther_p38, webley, luger_p08), fire blocked otherwise (:770), swap limited (:776-784). No one-handed pose exists (the left hand is always posed on the gun; §4 builds the off-hand). | fire the M1911 or any pistol one-handed | **keep** (rule) + §4 (pose) | `set_carry_limit` is not forwarded online (no `_forward_op`, not in `INV_OPS`): the owner's machine must set it itself. The player's own shots must not hit the body in their arm: add the held zombie's `hitbox_rids()` (zombie.gd:363) to the shot's exclude list (precedent `weapon_holder.gd:1317`). With no pistol in the slots the player cannot fire at all while holding. |
| **Throw** (G or the shove key; knocks down those behind it) | G is **taken**: `input_defaults.json` `lethal` = G / RB (grenade; `player.gd:_gather_intent:469` `lethal_held`). Flight primitive exists (`external_push` with land damage, wall x1.5, kill plane). Hitting others along a throw exists for the Lodestone (`lodestone.gd` fling chain, :209-232). | throw to knock down the zombies behind it | **build** | While holding, grenades are impossible anyway (the hand is full), so G and RB can mean "throw the body" in that mode, plus the shove key: no new binding. Latch until the key is released or a grenade starts cooking the next frame. Knockdown only works on `can_crawl` kinds (zombie.gd:2426). |
| **Limits** (cooldown, no bosses or specials, breaks from behind) | None. | as written | **build** | Cooldown per player on the host. Also refuse zombies under a script: `forced_target != null` (Jakub's breakout zombie, zombie.gd:79), `prey != null` (the Inn opening's attackers, :158), dormant Hard Truth bodies (`is_dormant()`), crawlers, burning bodies, fire zombies (`FireZombie.is_fire`). |
| **Respect** (only ordinary risen; never a named character, companion, civilian, Jakub) | Enforceable from what exists. Companions (Jakub included) and survivors' living bodies are never `Zombie` instances (Jakub is a `Player` with `is_companion`, player.gd:70; living people are `NpcLife`/`PersonRig`; relief soldiers are `Soldier`). A risen named person is a pooled zombie with meta `"person"` (`people_bodies.gd:dress_risen:374`, `soldier_kits.gd:200`; sent with the spawn event, net_match.gd:973, so clients have it); a risen squad member also has `hard_truth_pid` (`hard_truth.gd:108`). Every boss is `Foreman`, `Screamer`, `ShieldCell` or a `HomageBoss` subclass. | data rule plus a test | **build** (rule + test) | Rule (pure, static): shield only if `enemy_id == &"ganger"`, the script is exactly `Zombie` (no subclass), no `person` / `hard_truth_pid` / `kielholer` / `groom` / `jetpack` meta, not a fire zombie, flag row `shield: true`. Pick candidates from `director.active_zombies()` only (as the knife does, weapon_holder.gd:1572), never from a physics overlap that could return a Player, Soldier or NPC body. Open question on civilian-dressed risen in §6.2. The Cousins are HomageBoss: immune to shove and grab. |
| **Gore setting** | `GLSettings.values["gore"]` off / low / full (settings.gd:117); gates `ZombieGore.severs_allowed()` / `blood_allowed()` (`zombie_gore.gd:29-34`); `GoreFx.enabled()` gates sprays. | applies | **keep** (gate the new effects with the same calls) | Shield hits, the break and the ledge death must use these gates; no new setting. |
| **Bots** (may shove when cornered; no shields) | Bots knife through `bot_aim.gd:melee(z):1225` (direct `take_damage`, `remote_fire(3, ...)`, no lunge, never a boss or a `never_melee` kind; rules `_try_melee_target:1133`; data `data/gravelight/ai/combat.json` `melee` {range_m 1.7, early_round_max 5, lone_radius_m 6.0}). "Cornered" exists in two places: `bot_actions.gd:_back_off:333` ends in "nowhere to step back to ... stand and shoot" (:364-368), and `_retreat:415` counts `_cornered_t` (:427-431; `combat.json retreat` `cornered_m` 1.6, `sprint_cornered_s` 0.8, `fight_back_s` 1.5). | may shove when cornered; no shields (log the call) | **build** (small) | Add `BotAim.shove(z)` beside `melee(z)`, called from those two branches, gated by a `combat.json` block. Bots run on the authority: no RPC. Bots never grab (no code path; one DECISIONS line). `BotPerception.targetable` (:200) should skip `State.HELD` so bots do not shoot a teammate's shield. Companions use the same brain: say whether Jakub may shove (proposal: yes). |
| **Online** (host decides grab, shield health, throw) | Conventions in §3.6. Free transport already there: client to host `Net._rpc_zfx(net_id, effect, a, b)` -> `net_match.gd:on_zombie_effect:481` (ignite, ignite_sp, frost, stagger, crawl; the T-320 flamethrower rides it, zombie.gd:2203-2207) and the whitelisted `net_by_*` calls (`on_quest_request:570`, `net_callable:1537`); host to all `Net._rpc_zev(id, &"fx", [...])` -> `Zombie.puppet_fx:4572`; the zombie snapshot (state byte, sub byte, flags byte with ZF bits 16-128 free, hp byte; `_send_zombies:920`); host to owner `send_player_op:585`; other players' poses via `_rpc_fire` kinds (`remote_body.gd:fire:806`: 0 bullet, 1 projectile, 2 stream, 3 melee, 4 throw). | host decides, every peer sees it | **build** (no new `@rpc` needed) | The player flags byte is full (`PF_COOK` 128 took the last bit, net_match.gd:31-33), so "holding a shield" cannot be a player flag: carry it on the zombie. `on_zombie_effect` validates nothing today (any player, any zombie, any distance): the new effects must check range, state, flags and cooldown. |
| **Test: lunge range** | None. | unit | **build** | `test_u25_melee.gd`: pick cone and range from data; lunge distance at 30/60/144 Hz steps; no lunge through a wall. |
| **Test: shove distance, ledge kill** | Template `gravelight/tests/unit/test_external_push.gd` (calls internals; no physics frames). | unit | **build** | `test_u25_shove.gd`. A real floor is needed for distance (a StaticBody under the zombies works headless; WORKER_RULES asks for a SubViewport with `own_world_3d`). |
| **Test: shield absorb, break, throw** | None. | unit | **build** | `test_u25_body_shield.gd`, including the respect table: every id in `enemies.json` and `bosses/*.json` has a flag row, and no `person` / boss / companion can be a shield. |
| **Test: cooldowns** | Pattern: `RocketJump.recharge` is pure and tested. | unit | **build** | Keep the cooldown rule a pure static. |
| **Test: Classic Rules switch** | Pattern `test_hard_truth.gd:81-90`. | unit | **build** | `BodyShield.enabled_for({...})` four cases. |
| **Test: two-peer online smoke** | `gravelight/tools_src/smoke_coop.gd` (host starts a headless client with `OS.create_process`, 127.0.0.1, each side prints RESULT) and `smoke_coop_perks.gd` (T-320: the host puts zombies 8 m in front of the client and checks what the client's weapon did to them: the closest template). | smoke | **build** | `smoke_coop_melee`: client shoves (host sees the zombie 1.5 m back and staggered), grabs (host: HELD by pid 2; client: puppet attached), a host zombie hits the shield (client hp unchanged), throw (host: knockdowns), a denied grab on a `person` zombie. |
| **Dive knocks zombies back** (§2) | No dive. Analogues: Marathon IV (`_tick_knockdown:1348`, radius 1.4, 10 Hz, per-zombie cooldown), slide shockwave, `external_push`. | a dive into zombies knocks them back a little | **build**, on the shove API | §2's worker calls one function from §6 (`CloseQuarters.dive_knock(player)`), numbers in `melee.json dive_knock`, the same enemy flags. Contract the call so the two branches do not both write it. |

---

## 2. Enemy flag table (proposal)

`staggered` = full push and stagger; `resisted` = `resisted_dist_mult` of the push, a short flinch, no grab window;
`immune` = nothing happens (a dull thud). `shield` = may be grabbed. Unknown id: `resisted`, `shield: false`.

| Id (where) | Class / how it is told apart | shove | shield | Reason |
|---|---|---|---|---|
| `ganger` (enemies.json; every kit incl. the Soviet risen kits, Fliegeralarm landers) | `Zombie`, no tag | staggered | **yes** | the ordinary risen |
| `ganger` with meta `person` (risen patron, survivor, relief soldier) | meta set on host and clients | staggered | no | a named person (Respect) |
| `ganger` with meta `hard_truth_pid` (a squad member's body) | meta, host | staggered; **immune while dormant** | no | a named character; dormant bodies take nothing (zombie.gd:2356) |
| crawler (any kind, `is_crawler`) | state | resisted (slid back, no stagger clip) | no | no legs to stand it up; the stagger clip is a standing one |
| burning body (`is_burning()`), fire zombie (`FireZombie.is_fire`) | state / child node | staggered | no | shoving a fire zombie away is its intended counter; holding one is not |
| `glasshide` | `enemy_id` | resisted | no | crystal plate, `can_crawl` false (no knockdown), shatters on death (50 dmg, 1.5 m) |
| `bellringer` | `enemy_id` | staggered | no | light (0.6x health); the shove is a fair answer to its 2 m lunge; special-round type |
| `suited` | `enemy_id` | staggered | no | visor and vacuum rules; never knocked down (`can_crawl` false) |
| `bordschuetze` | meta `bordschuetze` (host; never cleared on pool reuse, see §6.6) | staggered | no | special spawn; the wing is the showcase for shoving them off |
| `burrower` | meta `groom` = burrower | staggered | no | tagged type |
| `canary` | meta `groom` = canary | staggered | no | hood gas on a head kill |
| `jumpjockey` | meta `groom` = jumpjockey | staggered on the ground, immune in its leap (it is under `external_push`) | no | its leap owns the push state |
| `backorder` | meta `groom` = backorder | resisted | no | a construct that phases through walls |
| `kielholer` | meta `kielholer` | staggered | no | a grabber; proposal: a shove also frees the player it holds (open question §6.2) |
| `kielholer_diver` | meta `kielholer` = kielholer_diver | resisted | no | diving dress, 1.6x health |
| `duesenlaeufer` | meta `jetpack` | resisted walking; **immune from windup to recovery** | no | JetpackZombies holds it with `external_push(Vector3.ZERO, ...)` (`jetpack_zombies.gd:521,535,576`): a second push would break its state machine |
| `shield_cell` | `ShieldCell` | immune | no | a boss part, not a body |
| `screamer` | `Screamer` | resisted | no | mini-boss; a shove must not cancel the scream |
| `foreman` | `Foreman` | immune | no | boss; has its own stun rule |
| `cousin_hammer`, `cousin_reach`, `cousin_alix` (bosses/cousins.json) | `HomageBoss` subclasses | immune | no | bosses; the Cousins are never grabbed |
| `paul` (bosses/map01.json) | `Paul` | immune | no | boss |
| `the_slender` (bosses/map02.json, map03.json; `slender` in ai_counters) | `Slender` | immune | no | boss |
| `der_kielholer` (bosses/map02.json) | `Kielholer` | immune | no | boss |
| `totenross`, `totenross_fuhrmann` (bosses/horse.json) | `HorseBoss` | immune | no | boss |
| `kranfuehrer`, `bordwart`, `account_manager` (bosses/map04.json) | `HomageBoss` subclasses | immune | no | bosses |
| `testpilot` (bosses/map04.json) | `TestPilot` | immune | no | boss; any stagger in the air is the Lodestone catch |
| scripted zombie (`forced_target` or `prey` set) | fields | immune | no | Jakub's breakout zombie, the Inn opening: do not break scripts |
| a zombie in EMERGE / TO_WINDOW / WAIT_WINDOW / TEAR / CLIMB / CLIMB_LINK / LIFTED / HELD | state | immune | no | same list `external_push` refuses (zombie.gd:1959); a push would strand it |
| `nachtmahr`, `slender_decoy`, Fliegeralarm, Solar Flare | `Node3D`, not zombies | n/a | n/a | never candidates (not in `active_zombies()`) |
| `frostbiss`, `bergwacht`, `treibstoff_ganger`, `repossessor`, `underwriter` | named only in `ai_counters.json` / `perk_manager.gd`; not in the build | default (resisted) | no | future kinds |

---

## 3. Design sketch for the build items

### 3.1 Where the code lives
Follow the Rocket Man pattern (`gravelight/player/rocket_jump.gd` holds pure rules and numbers; `player.gd` holds a
small state block and one tick call at :523):
- **`gravelight/player/close_quarters.gd`** (`class_name CloseQuarters`, RefCounted): pure statics reading `melee.json`:
  `pick_target(zombies, eye, fwd, range, cone_deg, need_los)` (the body of `_melee_target`, shared by knife, shove and
  grab), `enemy_flag(z)`, `can_shove(...)`, `shove_velocity(...)`, `cooldown_ready(...)`, `dive_knock(player)`.
- **`gravelight/player/body_shield.gd`** (`class_name BodyShield`): `enabled_for(values)`, `can_shield(z)`,
  `absorbs(holder_xf, source_pos, arc_deg)`, and the authority's record `holder pid -> zombie`.
- **`player.gd`**: `close_quarters_tick(delta)` called once after `rocket_jump_tick` (:523), reading the `shove`
  action (and the pad chord); the stamina accessors; one hook in `take_hit` (:2670); one factor in the speed line
  (:648). Nothing inside `_update_movement`'s branches.
- **`weapon_holder.gd`**: the knife stays here. Swap its literals for data, call `CloseQuarters.pick_target`, add the
  held zombie's hitboxes to the shot exclude, and expose a flag the viewmodel reads ("left hand busy").
- **`zombie.gd`**: the receiving API below, placed with the other outside forces (after :2108).
A new `class_name` needs the editor pass in each worktree (WORKER_RULES).

### 3.2 Zombie-side API
- `shove(by: Player, dir: Vector3, dist: float, stagger_s: float, damage: float) -> bool`. On a puppet (not
  `Net.applying`): `Net.session.send_zombie_effect(self, &"shove", yaw, 0.0)` plus a predicted flinch, like
  `force_stagger` (:2283) and `_puppet_damage` (:4526-4531). On the authority: read the flag; immune returns false;
  `take_damage(damage, &"torso", &"shove", pid, &"shove")` first (dead: return true); then a distance-based push with
  its **own** timer (not `_state_t`), `_enter(State.STAGGER)` with `_react_len = stagger_s`, and
  `zombie_event(self, &"fx", [&"shove", dir, stagger_s])`. Remember `_shove_by` and the start height for the fall rule.
- `grab(by: Player) -> bool`: authority only. Checks `BodyShield.can_shield`, `state == STAGGER`, reach, cooldown.
  Releases the window, avoidance off, `_enter(State.HELD)`, `_held_hp = shield_hp`, collision exceptions both ways
  with the holder (precedent `add_collision_exception_with`, net_match.gd:567), event `[&"held", pid]`.
- `release(how: StringName, throw_v: Vector3 = Vector3.ZERO)`: `&"throw"` (fling with land damage and knockdowns along
  the path), `&"break"` (shield health gone: the body dies in the arm, no pay), `&"behind"` / `&"drop"` (holder hit
  from behind, downed, away, mantling: the zombie drops into STAGGER or dies, by data).
- `_update_held(delta)`: `global_position = holder.global_transform * hold_offset`, facing away from the holder, no
  `move_and_slide`, no nav. The same function runs on puppets (see 3.6).
- `knock_down(from: Vector3)`: a public wrapper round `_knockdown()` (:2495) with its gates, for the throw.
- `State.HELD` appended at the end of the enum (:22). It is absent from `_IK_STATES` / `_LOOK_STATES` (:4073-4074), so
  foot IK and head look-at switch off with no further code.

### 3.3 Holding and animating with the clips that exist
There is a stagger (`anim.json clips.react.stagger`, procedural, scaled to its seconds), knockdown and get-up front and
back, and a fall-into-crawl. There is **no held or grabbed pose**. From the MoCap Online pack (present:
`assets/zombies/anims`, 30 clips, `data/gravelight/zombie_mocap.json`) two knockback takes are converted and loaded
(GLBs present, rows in `mocap_manifest.json`; the bank loader adds every manifest clip that passes its checks to the shared library) but named by no script: `mco_chase_knockback` (4.93 s) and `mco_walk_knockback` (5.5 s). Whether they pass the loader checks at run time was not run.
- Shove stagger: play the first `stagger_s` of `mco_chase_knockback` in the React state (the state timer cuts it;
  `_tree_play("React", clip, scale)`), falling back to `stagger` when mocap is off. Check its root motion first.
- Held: LIFTED's recipe works today on host and puppets (`_enter` :534-535: the stagger clip at 0.35x, "a slow flail").
  Better: `mco_reach` (5.87 s loop, arms reaching forward, already licensed and used for the window queue) since the
  body faces away from the holder. A dedicated procedural `held` pose in `ZombieClips._oneshot_pose` is the fallback;
  reactions are still procedural clips there, so that fits the existing pipeline.
- Offset: left of centre and ahead (data `hold_offset`), pulled in when a ray from the holder to the hold point hits
  the world (the same idea as §4's wall check), so the body is never pushed into a wall and wedged on release.
- First person: the body is a world object 0.6 m from the eye. §3's viewmodel pass must not draw it; check the near
  clip at FOV 65 and 110.

### 3.4 "Hit from behind breaks it" and "zombies in front hit it instead"
One hook, on the authority, at the top of `Player.take_hit(amount, source)` before the forward at :2673:
`if not Net.applying and BodyShield.intercept(self, amount, source): return`.
- `source` is the attacker node for zombie and boss hits (zombie.gd:1698) and `null` for forwarded hits, explosions and
  scripts (those pass through).
- Front test: the flat angle between the holder's facing (`-global_basis.z`; a remote human's replicated yaw) and the
  direction to `source`, against `front_arc_deg`. Inside: `_held_hp -= amount`, a hit effect on the body, break at 0,
  the holder takes nothing. Outside: the shield breaks (`release(&"behind")`) and the hit lands as normal.
- Nothing in `_update_attack` (:1676) or `_nearest_player` (:2331) changes: zombies keep choosing and swinging as
  today, only where the damage goes changes. Zombies standing in the held body are a look problem, not a rules one.
- Teammates' bullets still hit the held body (its hitboxes stay live) and can kill it: then the shield ends.

### 3.5 The ledge kill
Zombies have no fall rules to reuse, so define one small rule for shoved (and thrown, and dive-knocked) bodies only:
1. `shove()` marks `_shove_by`, `_shove_y0`, and a short window (`ledge.window_s`).
2. While the mark is live and the body is off the floor: if it has dropped `ledge.kill_drop_m` below `_shove_y0`, or
   is under `kill_plane_y`, it dies for the shover: `take_damage(hp + 1, &"torso", &"shove", by, &"fall")`. Pay: the
   normal body kill only; proposal: no `returned_kill` 100 (that is the Lodestone's reward and would be new Scrip).
3. The corpse must keep falling. `_die` zeroes the velocity (:2548) and the death clip plays in place for
   `anim.json ragdoll.key_pose_seconds` 0.55 s before the ragdoll starts. T-268 already solved this for ladders:
   `_ladder_on_death` (:1239) sets `_ladder_fall` and `_ladder_fall_tick` (:1255) drops the dead body until the
   ragdoll takes over. Generalise that flag (a dead body with fall velocity), and start the ragdoll at once with the
   fall velocity as the launch (`ZombieRagdoll.start(skel, launch, ...)`, through `_ragdoll_slot()` so T-283's three
   a tick and `max_live` 6 hold).
4. Getting over the rails. A flat shove cannot (measured). Options, cheapest first: (a) authored ledge spots per map
   (`mapNN.json "shove_ledges"`: segments with an outward normal) where the rail is ignored for a marked body by a
   collision exception, used for one or two showcase spots (a gap in the Totenhafen pier rail, the wingtip); (b) a
   topple rule: a marked body that meets a low rail tips over it. (a) is predictable and testable; (b) touches every
   railing in the game. Either way `test_map02_edges.gd` (stage kerbs) must stay green, and a body that goes over the
   seaward parapet meets no collider at all, so the kill rule has to fire before the `y < -30` recycle (:613).
5. Do not put land damage on the shove (§6.1).

### 3.6 Host authority, the messages, what a remote peer shows
House rules (read from the code): the host runs every zombie; a client's zombie is a puppet; an action a client's own
player takes on a zombie is a method called on the puppet that forwards itself (`take_damage` -> `send_hit`,
`ignite` / `apply_frost` / `force_stagger` / `become_crawler` -> `send_zombie_effect`), guarded by `Net.applying`;
the host validates and applies; results come back as snapshot state, `zev` events, or `send_player_op` to one owner.
A bot is on the host and calls directly.

| Step | Message | Notes |
|---|---|---|
| client shoves | `_rpc_zfx(net_id, &"shove", yaw, 0)` | host recomputes the direction from its own copy of the player; checks range (`shove.range_m` + slack), state, flag, per-pid cooldown |
| host result | zombie state STAGGER in the snapshot + `_rpc_zev(id, &"fx", [&"shove", dir, stagger_s])` | puppets play the same clip and length; position arrives by the 20 Hz snapshot (100 ms behind) |
| client grabs | `_rpc_zfx(net_id, &"grab", 0, 0)` | host: `BodyShield.can_shield`, STAGGER, reach, cooldown, the switch |
| host result | state HELD (new int 14) + flag bit `ZF_HELD = 16` + `zev fx [&"held", pid]`; a refusal: `send_player_op(pid, &"deny", [])` (exists, net_match.gd:1142) | the snapshot's hp byte can carry the shield's health while HELD (one line each side, no new message) |
| while held | nothing new | every peer attaches the puppet to its own copy of the holder (`_update_held`): on the holder's machine that is their real body, so the shield does not trail the camera by the interpolation delay |
| hit on the shield | host only (3.4) | the holder's client sees the hp byte fall |
| client throws | `_rpc_zfx(net_id, &"throw", yaw, pitch)` | host checks the id is that pid's shield |
| host result | `zev fx [&"released", how, velocity]`, then the push and the knockdowns (each already sends `fx knockdown`, :2503) | |
| other players' view | `_report_fire(5, &"shove", ...)` and `(6, &"shield_throw", ...)` through `_rpc_fire` / `_rpc_fire_of` | `remote_body.gd:fire:806` has no default branch: an unknown kind falls into the muzzle-flash code, so add cases 5 and 6 that return; the held pose comes from `hold_action(&"shield")` (:909) called each frame by the held puppet |
| late join / resync | the spawn event sends `int(z.state)` (net_match.gd:304, :972) | add the holder pid for a HELD zombie or the puppet has nobody to follow |
| cleanup | host | holder downed (`player.gd:down:2700`), bled out, dropped or away (`net_match.gd:on_player_dropped:228`), round end, the zombie dies: `release(&"drop")` |

No new `@rpc` function is needed. Stamina and the weapon limit are applied on the owner's machine.

### 3.7 What must not break (T-281 / T-283 / T-265 / T-162)
- `_halt` rest skip (`_at_rest:2139`, `_rest_from` must equal the position): a shoved body moves through
  `_update_push`, not `_halt`; a held body must not call `_halt` at all; set `_rest_from = Vector3.INF` on release so
  the first tick after it slides for real and refreshes `is_on_floor()`.
- Manual skeleton (`_skel_mode_sync:787`): hitboxes are bone attachments under the body, so they move with a held
  body; only the pose is as old as the last animation step. Keep `_ragdoll == null` logic untouched.
- Death budget (`_ragdoll_slot:3552`, `RAGDOLLS_PER_TICK` 3, `ragdoll.max_live` 6): kill through `take_damage` /
  `_die` so the queue and the budget apply to a throw into a pack.
- View LOD (`_process:735`): a held body is within `VIEW_NEAR_M` 3.0 of its holder's camera, full rate there; on
  another peer it may step every 2nd or 4th frame (look only).
- Smooth motion (`_smooth_visual:636`): the pivot offset interpolates between ticks; a held body set each tick stays in
  step with the holder's own T-133 interpolation. A jump over 2 m snaps (fine for the grab).
- The director: `_update_stranded` (zombie_director.gd:166) only moves CHASE zombies; a held zombie counts as alive,
  so the round cannot end while it is held (bounded by the shield's health and `max_hold_s`).
- Recycles: a shoved body that lands off the navmesh is requeued by the stuck (15 s) or no-progress (40 s) checks
  (zombie.gd:1353-1376). Acceptable for a short shove; the fall rule must win at a ledge.
- Stale state on pool reuse: clear `_shove_by`, `_held_*`, collision exceptions in `activate` (:248) and
  `deactivate` (:333).

### 3.8 Key proposals
| Action | Keyboard | Pad | Why |
|---|---|---|---|
| `shove` (new action) | **Alt** | **LT held + R3** (chord of the `ads` and `melee` pad bindings) | Alt is under the left thumb and free on foot (`jet_free_look` uses it in the cockpit only, the file's documented sharing). No guarded binding changes: the tests check X, F6, H, D-pad up, D-pad left, middle mouse. The chord needs about 20 lines (no chord support today) and the knife must yield while LT is held on a pad. Fallbacks: **K** (free, far from WASD), a mouse thumb button (needs `XBUTTON1` in `MOUSE_BUTTONS`, settings.gd:6). |
| grab | the `shove` action, when the target is a staggered zombie that may be a shield | same | no second binding; shove, step in, press again. Not the Use key: on a pad X is reload and use (player.gd:461), and a reload in a fight would turn into a grab. |
| throw | the `shove` action, or **G / RB** (`lethal`) while holding | same | G is the grenade; it is redirected only while a body is held. |
Other sections also want keys (§2 a prone key for the dive, §4 "check watch", §8 F1): the contract should hand them out
once. Left after this proposal: K, L, M, O, P, and CapsLock / I (cockpit-only today).

---

## 4. Collision map (files §6 edits that other sections also edit)

| File : function | §6 needs | Also edited by |
|---|---|---|
| `player.gd:_physics_process:485-535` | one call after `rocket_jump_tick` (:523) | §2 (dive tick), §3 (camera) |
| `player.gd:_gather_intent:449-480` | suppress `melee` under the pad chord; redirect `lethal_held` while holding | §2 (dive / prone input), §4 (check-watch key) |
| `player.gd:_update_movement:648` (speed line), `:668-670` (lunge branch), `_update_sprint:823-855` (stamina) | ADS-speed factor while holding; exact-distance lunge; stamina accessors; no sprint / slide / dive / mantle while holding | **§2 owns all of it** (speeds, accel, stamina 1.0 s, dive). Highest conflict risk in the update. |
| `player.gd:lunge_toward:2567`, `apply_knockback:2039` | data for 0.15 s; the last-step clamp | §2 (dive arc may reuse `_lunge_*`) |
| `player.gd:take_hit:2670`, `down:2700` | the shield hook; release on down | §2 (fall damage for the dive lands here or in `_on_landed:860`), §7 (Ironhide) |
| `player.gd:_apply_look:392`, `_update_camera:2375` | lunge magnetism; a shove kick | §3 (camera recoil split, reduce motion), §9 (aim-assist hook) |
| `weapon_holder.gd:tick:752-830` | hold state blocks ADS / reload / swap; the pistol limit | §4 (ADS, wall check, recoil), §5 (casings on fire) |
| `weapon_holder.gd:_tick_melee:1507`, `_melee_strike:1530`, `_melee_target:1559` | data keys, shared target pick | §4 only if it restyles the swing |
| `weapon_holder.gd` knife pose `:2544-2555`, left-hand posing, `set_hands:263` | a shove pose, the left arm out for the shield | **§4 owns the viewmodel and the off-hand IK** ("stays free ... during the body shield"). §6 should only publish a state (`left_hand_busy`, the hold transform) and §4 poses the arm. |
| `weapon_holder.gd` shot ray excludes (near :1317) | exclude the held body | §4 (wall check: "no firing through walls from a pulled-back gun") |
| `gravelight/player/remote_body.gd:fire:806`, `hold_action:909`, `update_pose:1011` | kinds 5 / 6, a shield hold pose | §2 (a dive pose for remote players), §4 (watch) |
| `zombie.gd` (enum :22, `_enter:496`, `_physics_process:547`, `external_push:1956`, `_update_push:1980`, `take_damage:2353`, `_die:2537`, puppet block :4362+) | everything in 3.2 | §2 only through the dive-knock call; §9's soak may tune reach and speed in **data**, not here |
| `net_match.gd` (`ZF_*` :34-37, `on_zombie_effect:481`, `_send_zombies:920`, spawn args :304 / :972, `_apply_op:1125`) | 3.6 | §2 if the dive needs a remote pose flag (the PF byte is full: it will need another channel too) |
| `gravelight/autoload/data.gd TABLES:6` | add `"melee"` | §4 / §8 add `"gunfeel"` |
| `gravelight/autoload/settings.gd` defaults (:79-122), `PAD_BUTTONS` / `MOUSE_BUTTONS` (:6-13), `apply_input_defaults:390` | `body_shield` setting; chord support | §2 (prone default), §3 (FOV, reduce motion), §7 (HUD bar mode), §8 (panel setting) |
| `data/gravelight/input_defaults.json`, `gravelight/ui/menu_settings.gd ACTION_NAMES:11` and the Gameplay tab | `shove` row, the shield switch row | §2 (dive / prone), §4 (watch), §8 (F1) |
| `data/gravelight/weapons.json melee.*` | Heavy lunge numbers (if they live here) | §4 / the profile data entry (the `feel` blocks in the same file) |
| `gravelight/autoload/perk_manager.gd`, `perks.json` | stats read by §6: `unlimited_sprint`, new `shove_stamina_mult`, `shield_hp_mult` | **§7 adds them** (Marathon: shove costs none; Ironhide: tougher shield). §6 reads through `PerkManager.stat(pid, key, default)` so it works before §7 lands. |
| `gravelight/bots/bot_actions.gd:_back_off:333`, `_retreat:415`, `bot_aim.gd`, `bot_perception.gd:targetable:200`, `ai/combat.json` | the cornered shove, HELD not targetable | §2 (dive nav guards in `bot_locomotion.gd`: a different file) |
| HUD | shield health, shove cooldown | §7 (weapon bar: "melee and grenades at the end") |
| `gravelight/maps/test_range`, `gen_test_range.gd`, Play.bat buttons | a staggered dummy, a ledge with no rail, "Body shield test" | **§8 owns the gym** |

---

## 5. Data file

`data/gravelight/melee.json` does **not** exist. Per-weapon knife rows stay where they are (`weapons.json melee.<id>`).
New table `melee` (add to `GLData.TABLES`); first draft (values are starting points; `_doc` strings left out here):

```json
{
  "knife": {
    "lunge_cone_deg": 40.0,
    "lunge_min_gap_mult": 0.8,
    "lunge_stop_m": 0.9,
    "lunge_seconds": 0.15,
    "strike_delay_s": 0.13,
    "strike_reach_pad_m": 0.4,
    "strike_slack_m": 0.3,
    "strike_max_dy_m": 1.6,
    "needs_line_of_sight": true,
    "magnet": {"enabled": true, "max_turn_deg": 10.0, "max_pitch_deg": 5.0, "seconds": 0.12},
    "presets": {
      "classic": {"lunge_range": 3.5, "lunge_distance": 2.5, "lunge_cone_deg": 40.0, "magnet": false, "needs_line_of_sight": false},
      "heavy": {"lunge_range": 3.0, "lunge_distance": 2.1, "lunge_cone_deg": 25.0, "magnet": true, "needs_line_of_sight": true}
    }
  },
  "upgrade": {
    "order": ["trench_knife", "etool"],
    "bayonet": {"enabled": false, "note": "no model in the repo; add weapons.json melee.bayonet and a WeaponModels builder to switch it on"}
  },
  "shove": {
    "range_m": 2.0,
    "cone_deg": 35.0,
    "max_targets": 2,
    "push_m": 1.5,
    "push_seconds": 0.25,
    "stagger_s": 1.2,
    "damage": 15.0,
    "cooldown_s": 0.9,
    "stamina_cost_s": 0.8,
    "min_stamina_s": 0.4,
    "resisted_dist_mult": 0.35,
    "resisted_stagger_s": 0.25,
    "cancels_reload": false,
    "host_range_slack_m": 1.5,
    "camera_kick_deg": 1.5,
    "clip": "mco_chase_knockback",
    "clip_fallback": "stagger"
  },
  "ledge": {
    "window_s": 2.0,
    "kill_drop_m": 2.5,
    "pays_returned_kill": false,
    "ragdoll_at_once": true
  },
  "dive_knock": {
    "radius_m": 1.2,
    "push_m": 0.8,
    "stagger_s": 0.5,
    "damage": 0.0,
    "max_targets": 4
  },
  "body_shield": {
    "setting_default": "auto",
    "grab_range_m": 1.8,
    "grab_cone_deg": 35.0,
    "grab_seconds": 0.25,
    "shield_hp": 150.0,
    "max_hold_s": 12.0,
    "front_arc_deg": 140.0,
    "absorbs_boss_hits": false,
    "hit_from_behind": "break",
    "hold_offset": [-0.22, 0.0, -0.72],
    "hold_offset_min_z": -0.45,
    "move_mult_key": "ads_move_mult",
    "cooldown_s": 6.0,
    "refuse_burning": true,
    "refuse_crawlers": true,
    "refuse_scripted": true,
    "shield_kits_excluded": [],
    "throw": {"speed_mps": 7.0, "up_mps": 2.5, "seconds": 0.5, "land_damage": 120.0, "knock_radius_m": 1.3, "knock_max": 4},
    "on_break": "die",
    "on_drop": "stagger",
    "clip": "mco_reach",
    "clip_fallback": "stagger"
  },
  "enemy_flags": {
    "default": {"shove": "resisted", "shield": false},
    "ganger": {"shove": "staggered", "shield": true},
    "glasshide": {"shove": "resisted", "shield": false},
    "bellringer": {"shove": "staggered", "shield": false},
    "suited": {"shove": "staggered", "shield": false},
    "bordschuetze": {"shove": "staggered", "shield": false},
    "burrower": {"shove": "staggered", "shield": false},
    "canary": {"shove": "staggered", "shield": false},
    "jumpjockey": {"shove": "staggered", "shield": false},
    "backorder": {"shove": "resisted", "shield": false},
    "kielholer": {"shove": "staggered", "shield": false, "frees_held_player": true},
    "kielholer_diver": {"shove": "resisted", "shield": false},
    "duesenlaeufer": {"shove": "resisted", "shield": false},
    "shield_cell": {"shove": "immune", "shield": false},
    "screamer": {"shove": "resisted", "shield": false},
    "foreman": {"shove": "immune", "shield": false},
    "cousin_hammer": {"shove": "immune", "shield": false},
    "cousin_reach": {"shove": "immune", "shield": false},
    "cousin_alix": {"shove": "immune", "shield": false},
    "paul": {"shove": "immune", "shield": false},
    "the_slender": {"shove": "immune", "shield": false},
    "der_kielholer": {"shove": "immune", "shield": false},
    "totenross": {"shove": "immune", "shield": false},
    "totenross_fuhrmann": {"shove": "immune", "shield": false},
    "kranfuehrer": {"shove": "immune", "shield": false},
    "bordwart": {"shove": "immune", "shield": false},
    "account_manager": {"shove": "immune", "shield": false},
    "testpilot": {"shove": "immune", "shield": false}
  }
}
```
Bots: a block in the existing `data/gravelight/ai/combat.json`:
`"shove": {"enabled": true, "cornered_only": true, "range_m": 1.8, "min_gap_s": 2.5, "companions": true}`.
A test should assert that every key of `enemies.json enemies` and every `boss_id` in `bosses/*.json` has a row here.
Arithmetic behind the draft: `shield_hp` 150 = three Ganger hits (`ganger.damage` 50), two Glasshide hits (60);
`stamina_cost_s` 0.8 of 4.0 = five shoves from full; `push_m` 1.5 at `push_seconds` 0.25 = 6 m/s.

---

## 6. Open questions and surprises

### 6.1 A bug in every existing fling (measured)
`_update_push` uses the **state** timer for the push's own timing: the upward take-off applies only when
`_state_t < 0.05` (zombie.gd:1984) and a fling "lands" as soon as `is_on_floor() and _state_t > 0.25` (:2004), but
`external_push` never resets `_state_t`. Measured on a zombie that had been chasing for 2 s:
`external_push(Vector3(6, 4, 0), 0.6, 1, id, 100.0)` moved it **0.10 m**, no lift, and ended on the first tick with the
100 damage and a stagger. The same call with `_state_t = 0` moved it 2.80 m with a 0.48 m hop over 27 ticks. So the
Lodestone's fling (unless the body was just dropped from the well), the horse's trample (`horse.gd:657`), the
Totenross's kick (`horse_boss.gd:824`) and the V2's throw (`rocket_launch.gd:359`) damage in place and throw nothing.
Pushes without land damage are fine (1.60 m measured). `test_external_push.gd` does not catch it: it calls the
internals and never steps a frame with a long state time. The shove must use its own timer. Fixing the old flings
(one line: a push age) makes four existing effects stronger, which is a balance change outside §6: lead's call, and a
candidate for NEEDS_DEVIN rather than a silent fix.

### 6.2 Questions for the contract
1. **Rails.** Authored ledge spots (3.5 option a) or a topple rule? If spots: which ones on Totenhafen and the wing,
   and who edits `gen_map02.gd` / `gen_map04b.gd` (the maps are generated; an art pass may not change navmesh).
2. **Scrip.** Shove damage pays no `hit_nonlethal`; a ledge kill pays the body kill only; a broken shield pays
   nothing; a thrown body's land damage pays as a normal kill. Agree, or should a ledge kill pay `returned_kill` 100?
3. **Civilian-dressed risen.** "Never a civilian": does that cover ordinary risen in the `villager`, `nurse` or
   `labstaff` kits, or only named people (meta `person`)? The draft treats only named people as off limits and leaves
   `shield_kits_excluded` empty so it is a data change either way.
4. **Kielholer.** Should a shove free a held teammate (today: the held player's melee, 60 damage to the arm, or 150
   from teammates)? It is a balance change on Totenhafen.
5. **Boss hits on a shield.** Draft: not absorbed (the hit lands and the shield breaks).
6. **Stamina online.** Only the owner knows it; the host enforces cooldown and range. Accept?
7. **Alt as the default key** (shared with a cockpit-only action, pressed on every Alt-Tab), or K?
8. **Jakub and the map companions**: may they shove when cornered (same brain as the squad bots)?
9. **Bayonet**: nothing to build unless the lead wants a model; the hook is `set_melee`.

### 6.3 Other things worth knowing
- "The fall rules" do not exist for players either: no fall damage anywhere, and `perks.json` `fall_damage_immune`
  (Blastproof Bock) is read by no code. §2's dive ("fall damage rules apply") and §7's "takes no fall damage" start
  from nothing.
- `on_zombie_effect` (net_match.gd:481) trusts every client effect with no range or state check, and melee hits are
  range-checked only to 240 m. Not §6's to fix, but the new effects must not copy that.
- `set_carry_limit` is not forwarded online: with a remote carrier the Ballast pistol limit is set only on the host's
  mirror of their weapons (`ballast_coffin.gd:74`). The shield must set it on the owner's machine.
- Metas `bordschuetze` and `wing_climber` are never removed, so on the Kranich a reused pool body keeps the tag for
  the rest of the match (`flight_controller.gd:583` counts by it). Do not key shield rules on it without clearing it
  in `_reset_presentation` (zombie.gd:3046).
- A measured push runs one tick long: 0.25 s at 6 m/s moved 1.60 m, not 1.50 (16 moves). Make the shove
  distance-based, with an ease-out, so it reads as a shove and lands on the data value.
- The stagger most hits cause lasts 0.35 s; a knife hit always staggers a chasing zombie. If "grab a staggered zombie"
  should also work after a knife hit, the grab window needs its own data key rather than the raw state.
- The dive's knockback, Marathon IV's knockdown and Blastproof's slide shockwave are three near-identical "run into
  the dead" effects. §7 says not to change existing perk effects, so the dive should be a fourth caller of the new
  shove API, not a rewrite of the other two.
