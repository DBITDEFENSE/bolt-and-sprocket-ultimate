# T-355: knife lunge, shove / kick, ledges, the body shield, bots and online (UPDATE 25 section 6)

Branch `u25-6-melee`, cut from `u25-lead` 8c1d2acd, merged `u25-lead` 0d4232b7 (T-353's off-hand driver) dc43766b (T-357's gym, panel and magic-number test) and 7600bb24 (T-351 / T-352 the dive, T-356 the perk keys and the weapon bar) on the way.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-355 (UPDATE 25 §6, melee, shove, body shield):** the knife lunge kept (150 damage, one hit in round 1), its literals
moved to `melee.json knife` at today's values, and `Player.lunge_toward` now runs a whole number of physics steps with a
speed that covers the distance exactly (2.5 m at 30 / 60 / 144 Hz; 2.78 m at 30 Hz before); Heavy caps the lunge at 3.0 m
reach / 2.1 m travel (the order's ~2 m CoD lunge: the strike already reaches 2.7 m without a lunge, so the lunge is a gap
closer, not a slide), a 25° cone, a line of sight, and the view magnetism on (10° yaw / 5° pitch over 0.12 s on a
smoothstep, exact at any rate, scaled by Reduce camera motion); the soak is not affected (bots never lunge). The knife
upgrade hook is `melee.json upgrade.order` + `CloseQuarters.best_melee` (trench knife, then the E-Tool); no bayonet model
exists, `bayonet.enabled` stays false. The shove (Alt / mouse X2; pad LT held + R3, the knife yields while LT is held) is
`CloseQuarters` (pure rules) + `Player.close_quarters_tick` + `Zombie.shove`: up to 2 zombies within 2 m and a 35° half
cone pushed 1.5 m on an ease-out over 0.25 s on the shove's own clock (exact at any rate) and staggered 1.2 s with the
recorded knockback take (`mco_chase_knockback`), 15 damage of its own kind `&"shove"` (no `hit_nonlethal`, never a knife
kill, a kill pays the normal body kill), 0.9 s cooldown, 0.8 s of sprint stamina (x `shove_stamina_mult`), refused under
0.4 s, a 0.35 s action block and a 1.5° camera kick; flags per enemy and boss in `melee.json enemy_flags` (every
`enemies.json` row and boss id has one; every boss immune; Glasshide, Backorder, the diver, the Duesenlaeufer, the
Screamer resisted; crawlers resisted; bodies on their way in, held, lifted, down, dormant or scripted immune). Ledges:
a shoved, thrown or dive-knocked body that drops 2.5 m below where it was pushed within 2 s dies for the pusher (normal
kill pay, no `returned_kill`), keeps falling (T-268's ladder fall, generalised) and ragdolls at once through
`_ragdoll_slot()`; authored shove gaps (`mapNN.json shove_ledges`, a collision exception with the named rail for that body
only) on Totenhafen's quay parapet (x 13..21), pier 1's east rail and pier 2's east rail, and the Kranich's wing walk
(aft rail, x -95..-60) and wingtip (x -117); no map scene regenerated. `melee.json fling_fix` true gives every outside push
its own clock: the Lodestone's fling, the horse's trample, the Totenross's kick and the V2's throw now fly as their data
says (measured on a zombie that had chased 2 s: Lodestone 0.22 -> 5.56 m, trample and kick 0.12 -> 1.98 m, V2 0.15 ->
3.31 m; the same damage, now on landing). The body shield (setting `body_shield` auto / on / off, auto = on in Story, off
under Classic Rules; online the host's): the shove key on a staggered ordinary risen within 1.8 m grabs it (`State.HELD`
appended last), held 0.72 m ahead and 0.22 m left in the holder's yaw (pulled in at walls), facing away, the recorded
reach take; 150 health x `shield_health_mult`, swings from a 140° front arc go into it (one `hit_interceptors` hook,
authority only), a hit from behind or a boss's hit breaks the hold, it dies at 0 health (no pay); the holder moves at ADS
speed, fires pistols only (Ballast v2's carry limit, set on the holder's own machine), no aim, knife, grenade, sprint or
slide, and a mantle, slide, wall run, dive or carry drops it; the shove key or G / RB (after the grabbing press is let go)
throws it 8 m/s + 3.2 up: it bowls through the pack knocking down up to 4 (no zombie collision in its flight); 6 s
cooldown, 12 s longest hold. Respect: only the plain `Zombie` script with `enemy_id` ganger, no `person`,
`hard_truth_pid` or tag metas, not a crawler, burning, fire or scripted body, not the `villager` or `nurse` wardrobe kits;
companions, civilians, survivors and Jakub are never Zombie instances (a test keeps it so). Bots shove when cornered
(`ai/combat.json shove`, 2.5 s apart; Jakub and the companions too) and never grab; a held body is no target for bots.
Online: no new `@rpc` (`_rpc_zfx` shove / dive / grab / throw / drop validated on the host for range, state, flags, the
switch and a per-player gate; `zev fx` shove / held / released / shield_hit; snapshot state HELD + `ZF_HELD` 16 with the
hp byte carrying the shield's health; the spawn event's [10] the holder for late joiners; fire kinds 5 / 6 as poses).

## What was built, where

| Piece | File | Notes |
|---|---|---|
| Pure rules, per-player state | `gravelight/player/close_quarters.gd` (`class_name CloseQuarters`) | lunge plan, target pick (range, cone, LOS, never a held body), magnetism, best melee, flags, shove targets / direction, `do_shove`, `dive_knock`, ledge data and crossing, the holder's local effects, pad chord, presses, throw, bots. The per-player state is a `State` object kept as a meta on the Player (player.gd carries no fields for it). |
| Body shield rules | `gravelight/player/body_shield.gd` (`class_name BodyShield`) | setting (the HardTruth pattern), respect (`can_shield`), `can_grab`, `in_front`, the authority's holder record and the `intercept` hit hook. |
| Player | `player.gd`: only the bodies of `close_quarters_tick` and `lunge_toward` | The holding limits are done inside `close_quarters_tick` by holding off the sprint and slide timers and editing the tick's intent dictionary (ads, melee, tactical, lethal); mantles, wall runs, dives (`diving`) and carries drop the body instead of being blocked (their code is T-351's). |
| WeaponHolder | `_tick_melee`, `_melee_strike`, `_melee_target`, the `_trace` exclude list | literals -> `melee.json knife`; `_knife_cap` (static) for Heavy's caps; the held body's hitboxes excluded from the holder's own shots. |
| Zombie | `zombie.gd` | `State.HELD` (last); `shove`, `grab`, `release`, `knock_down`, `shield_hit`, `held_by_pid`, `holder`, `shield_frac`; the shove's push timer; the ledge rule and the fall after death; `fling_fix` in `_update_push`; puppet cases; `_cq_reset()` in `activate`, `deactivate` and `puppet_activate`. `external_push` and `lift` refuse a held body. |
| Online | `net_match.gd` | `ZF_HELD`, `_host_close_quarters` (validation), the hp byte, the spawn event's holder. `remote_body.gd fire`: kinds 5 (the knife's arm swing) and 6 (the throw's follow-through), and any unknown kind > 4 returns before the muzzle flash. |
| Bots | `bot_actions.gd` (the two cornered branches), `bot_aim.gd shove`, `bot_perception.gd targetable` (skips HELD) | |
| HUD | `gravelight/ui/shield_hud.gd` (`class_name ShieldHud`) | the shield's health arc under the crosshair, the shove cooldown ring segment; data `melee.json hud`. |
| Settings row | `menu_settings.gd`, Gameplay tab, "Rules and practice", after Hard Truth | "Body shield (grab a staggered zombie)", auto / on / off, with a help line. |
| Data | `melee.json` (refined), `feel/melee.json` (24 slider rows; Heavy = the knife's caps, cone, LOS, magnet), `ai/combat.json shove`, `map02.json` / `map04b.json shove_ledges` | |
| Tools | `tools_src/probe_shove_ledges` (headless: rails, floors, what lies below each gap, the navmesh), `tools_src/capture_melee` (rendered frame sheets) | |

## Numbers settled (Classic = Heavy unless said)

- Knife: Classic as before (3.5 m reach, 2.5 m travel, 40° half cone, no LOS, no magnet). Heavy: reach cap 3.0 m, travel
  cap 2.1 m, 25° cone, LOS, magnet 10° / 5° over 0.12 s. Damage 150, swing 0.55 s untouched.
- Shove: 2.0 m range, 35° half cone, 2 targets, 1.5 m in 0.25 s, 1.2 s stagger, 15 damage, 0.9 s cooldown, 0.8 s
  stamina (min 0.4 s left), 0.35 s action block, resisted x0.35 (measured 0.51 m), camera kick 1.5° / 0.6° yaw.
- Ledge: 2.5 m drop within 2.0 s; gaps open the rail for the pushed body only; ragdoll at once.
- Dive knock: 1.2 m radius, 0.8 m push, 0.5 s stagger, no damage, 4 targets.
- Body shield: 1.8 m grab range, 35° cone, 150 health (three Gänger hits), 140° front arc, 12 s longest hold, 6 s
  cooldown, hold offset (-0.22, 0, -0.72), throw 8 m/s + 3.2 m/s up (about 3 m), 120 land damage of the shove's kind,
  4 knockdowns within 1.3 m of its flight.
- Bots: shove within 1.8 m, 2.5 s apart, when cornered only.

## Why Heavy's lunge is 3.0 / 2.1 and not today's 3.5 / 2.5

The order's "~2 m" is the gap the lunge closes. The strike itself reaches 2.0 + 0.4 + 0.3 = 2.7 m from the body, so the
lunge only matters past that; 2.1 m of travel stopping 0.9 m short lets a 3.0 m eye-to-chest pick finish in reach, and
the 25° cone with the line of sight stops the long sideways or through-the-boards lunges Classic allows. The soak does not
see it either way (bots knife through `BotAim.melee`, which has no lunge), so this is a feel call with no balance cost;
the view magnetism makes the shorter lunge land as reliably as the longer one did. Classic keeps 3.5 / 2.5.

## What `fling_fix` changes (for the lead's log)

Measured headless in `test_u25_shove.gd` (60 Hz, flat floor, the zombie had chased for 2 s, fix off -> on):

| Fling | Data | Before (the bug) | Fixed |
|---|---|---|---|
| Lodestone fling | 12 m over 0.9 s, 3.5 m/s up, round-health damage | 0.22 m, 1 tick, damage in place | 5.56 m, a 0.37 m hop, lands at 0.42 s with the damage |
| Horse trample | 7 m/s for 0.5 s, 90 damage | 0.12 m, 1 tick | 1.98 m in 0.28 s (it lands as soon as 0.25 s have passed on the floor) |
| Totenross kick | 7 m/s for 0.5 s, 60 damage | 0.12 m | 1.98 m |
| V2 throw | 9 m/s + 3 up for 0.6 s, 60 damage | 0.15 m | 3.31 m, a 0.28 m hop |

The damage is the same in both; it lands when the body does. Note the Lodestone's fling still lands at 5.6 m, not its
data's 12 m: `FLIGHT_S` 0.9 assumes an air time the 3.5 m/s take-off cannot give at 1 g (0.39 s); that is the
Lodestone's own tuning, left alone. Pushes with neither land damage nor an upward part (turbulence, suction, the
Undertow's reel, the Duesenlaeufer's hold) behave exactly as before; a suction with an upward part (the breach panel's,
if its vector has one) now lifts once at its start instead of only when the body's state was fresh. `fling_fix: false`
restores the old behaviour for all of them (the shield's throw always runs fixed).

## The authored ledge spots

Chosen from the generators' rail lists and probed headless (`probe_shove_ledges`): every gap has the named rail
collider, a floor on the near side, and either nothing (the sea, the sky) or a floor 3.4..6 m down beyond it.

| Map | Gap | Segment (x, z) | Rail | Below |
|---|---|---|---|---|
| map02 | quay_parapet | (13, 0)..(21, 0), out -z | `Parapet_1` | nothing (the sea seaward of the parapet) |
| map02 | pier1_east | (0, 52)..(0, 70), out +x | `Rail_P1E` | basin floor at -6 |
| map02 | pier2_east | (20, 52)..(20, 70), out +x | `Rail_P2E` | basin floor at -6 |
| map04b | wing_walk_aft | (-95, 19.8)..(-60, 19.8), out -z | `WingRail_7` | nothing, or the deck at 0 (3.4 m down) |
| map04b | wingtip | (-117, 19.5)..(-117, 28.5), out -x | `WingRail_12` | nothing |

`smoke_shove` shoves a zombie out through the middle of each: all five die in 36 ticks at the 2.5 m drop, the shover is
paid the normal 50, the body keeps falling, nobody is requeued from below the map, and the parapet outside the gap still
holds a shoved body. The stage kerbs `test_map02_edges` guards are untouched (no gap on them). No map scene was
regenerated (the gaps are data plus a collision exception), so no navmesh hash changed.

## Tests and smokes

- `test_u25_melee.gd` (6): lunge exact at 30 / 60 / 144 Hz, the Player's lunge, Classic literals and Heavy's caps,
  target pick (range, cone, held body, LOS), magnetism sums at any rate and its cap, the upgrade hook.
- `test_u25_shove.gd` (10): 1.5 m at 30 / 60 / 144 Hz (+-0.04) and the stagger, every enemy and boss has a valid row,
  resisted and immune, no Scrip per hit and a normal (not melee) kill, cooldown and stamina, a pit ledge kill with its
  pay and the fall, an authored gap through a rail (and a rail without one holds), the dive knock with a hand-placed
  player, a cornered bot's shove (and no grab), `fling_fix` on the four flings (the table above).
- `test_u25_body_shield.gd` (10): the setting's three values and Classic Rules, the respect list, the never-a-Zombie
  classes (Player, Soldier, NpcLife, PersonRig, MapCompanion), grab / absorb / limits / own-shot exclusion, the break (no
  pay), behind, the throw's knockdowns, cooldown + switch + the key's grab, a downed holder and max_hold_s, pool reuse.
- `test_u25_contract.gd` still green (my 24 slider rows sit in range).
- `smoke_shove` PASS, `smoke_body_shield` PASS, `smoke_coop_shield` PASS (two peers: the client's shove moves the host's
  zombie 1.42 m and staggers it; the grab reaches the client in 0.02 s with the pistol limit; a front swing on the host
  takes the shield to 0.67 and the client sees 0.67; a resync keeps the body in the client's arm; the throw knocks down
  2 of 2 on the host and frees the client's hand; a staggered risen person (a host-only meta) is refused).
- Full GUT suite (before the T-357 / T-351 merges): 3199 tests, 3198 passing, 1 failing (`test_people_bodies`: a
  source grep for the spawn event's old last field; updated to the new holder field, 16/16). After the merges all
  `test_u25_*` (131) pass, `check_scripts` 0 failed (1189 scripts).
- Smokes PASS: shove (flat, gym incl. the dive's knock, the five authored gaps), body_shield (incl. the gym),
  coop_shield, coop, coop_perks, dive, bots, bots_shop, bots_u10, map00, map00_alive, map00_cellar_bay, map00_loop,
  map02, map02_art, map02_opening, map02_survivors, map02_world, low_g (the Lodestone), horse, horse_boss,
  rocket_launch (the V2); egg guard, test_map02_edges, test_external_push green. `smoke_bots_shop_m0` failed once with
  the known intermittent "no squad bot did 'bench'" (DECISIONS T-269 and the line after T-268).

## Captures

Off-screen frame sheets (8 frames, first person `_fp` and a second camera `_tp`) from `tools_src/capture_melee` in
`morning/screenshots/u25/after/melee/` (worktree and main checkout): `shove`, `ledge` (over the edge into the pit and
gone), `hold` (the grab, the left hand on the body's shoulder through T-353's off-hand driver, M1911 shots past it),
`throw` (the body flies 3 m and the two behind it go down). Looked at: the shove reads as a knock back with the recorded
take, the body really moves 1.5 m (the hips stay within 0.2 m of the body's origin: the recorded take has no root drift),
the held body's head is in front at chest height and the pistol fires clear of it. Not filmed on a real map (the gym is
T-357's): `smoke_shove` proves the real gaps headless.


## After the T-357 merge (the lead's six points)

1. The gym: `smoke_shove` shoves the gym's idle dummy (1.50 m) and a dummy into the 7 m pit (dead, the normal pay);
   `smoke_body_shield` grabs the dummy kept staggered and throws it into the idle dummy (knocked down);
   `capture_melee` now films all four actions in the gym. The railed quay and wing keep their authored gaps and their
   own `smoke_shove` checks.
2. `Zombie.hold_still` (stands still, physics on, takes shoves, grabs, staggers, pushes; cleared on pool reuse);
   `GymDummies._hold` uses it for the idle dummy instead of switching its physics off. `Zombie.redress(variant)`
   (activate's dressing steps) lets `GymDummies` dress the stagger dummy in `melee.json body_shield.dummy_kit` when its
   rolled kit may not be held (a villager), so the "Body shield test" always has a body to grab.
3. `u25_magic_scope.json`: close_quarters.gd, body_shield.gd, shield_hud.gd (all), and my functions in zombie.gd,
   weapon_holder.gd, player.gd, net_match.gd, bot_aim.gd; `ai/combat.json` added to `extra_data` (BotAIData reads it
   outside GLData). Sound levels, effect heights, the grab's point-blank, the throw's shake and the lunge's least
   travel moved to `melee.json`; epsilons and fire kinds are named consts; two pre-existing knife lines carry
   `# literal-ok`. `test_u25_no_magic_numbers` passes.
4. Slider rows: `feel/melee.json` (24 rows) unchanged.
5. Every new script's `.gd.uid` is committed.
6. No CSV written.


## After the T-351 / T-356 merge (the lead's four points)

1. The shield's hook absorbs only a swing whose source is a `Zombie` (a zombie's or a Zombie-class boss's, the boss
   one breaking it): never the holder's own hit (the dive's fall damage comes as `take_hit(dmg, self)`), another
   player's, or a `null` source. Tested (`test_the_holders_own_hits_pass...`).
2. `Player.dive_knock_hook()` now holds `CloseQuarters.dive_knock(self)` (one line, player.gd). `smoke_shove` dives
   along a row of gym dummies and checks they are knocked back.
3. `BodyShield.holding(p)` guards, one line each in player.gd: `try_dive` (returns false), `_update_sprint`'s
   `wants_sprint` (`and not BodyShield.holding(self)`), `_try_mantle` (returns false), `_start_slide` (returns). A wall
   run needs a sprint, so it cannot start either; `close_quarters_tick` still drops the body if a wall run or a carry
   begins anyway. The earlier sprint / slide timer hold-offs in `close_quarters_tick` are gone.
4. `ShieldHud` already draws low-centre round the crosshair (the arc under it, the cooldown segment beside it), clear
   of the top weapon bar.

## Not done / for the lead

- **Wiring (the lead's line):** in `Hud._ready`, after `add_child(root)`: `root.add_child(ShieldHud.new())`. (The dive
  knock is wired: see above.)
- Another player's view of a holder: the remote body plays the knife's swing for a shove (kind 5) and the throw's
  follow-through (kind 6); there is no remote "holding a body" arm pose (RemoteBody's poses are T-351 / T-353 code).
- The Kielholer's draft row `frees_held_player` (a shove frees a teammate it holds) was dropped: a balance change on
  Totenhafen; the lead's call. Today a shove on a Kielholer pushes and staggers it like any Gänger; its hold on a player is its controller's business and is not touched.
- Pool bodies keep the `bordschuetze` / `wing_climber` metas on the Kranich (never cleared, `_reset_presentation`): such
  a body can never be a shield for the rest of the match. Harmless; clearing them is outside §6.
- The pad chord is read from the pads directly (no InputMap chord support was added); no unit test drives a real pad.
- A true third-peer late join was not run; `smoke_coop_shield` exercises the same spawn event through `resync_peer`.
- NEEDS_DEVIN: a bayonet model (`weapons.json melee.bayonet`, a `WeaponModels` builder, `bayonet_lug` on the trench gun
  and the Type 100 rows), then `melee.json upgrade.bayonet.enabled`.
- Respect list call: `shield_kits_excluded` = `villager`, `nurse` (civilian clothes and the nurse; there is no child kit;
  named people carry `person`). Miners, lab staff, technicians, sailors and dockworkers stay possible shields (working
  kits); on Map 0 most risen are villagers, so shields are rarer there by design.
