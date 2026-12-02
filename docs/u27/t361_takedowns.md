# T-361: takedowns, the combo chain and the cameras (UPDATE 27 section 1)

Branch `u27-1-takedowns`, cut from `u27-lead` 32d18a14, merged `u27-lead` ca0c24a8 (the key defaults, T-365's
JetTargets) on the way.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-361 (UPDATE 27 §1, takedowns, the chain, the cameras):**

*Shape and switch.* `Takedowns` (gravelight/player/takedowns.gd) holds the rules as statics, with per-player state as
a meta on the Player (the `CloseQuarters.State` pattern; player.gd gains one line, `Takedowns.tick` at the top of
`close_quarters_tick`). Every number is in `takedowns.json`, read live. The setting `takedowns` is auto (on in Story,
off under Classic Rules), on or off; online the host's applies.

*When a zombie is open.*
- Staggered, knocked down or getting up.
- Crippled (a crawler).
- Unaware: the mover is inside its 110° rear arc and it is not swinging at the mover.
- The mover's own body shield.
- The chain: for 1.2 s after any kill, the nearest legal zombie within 4 m inside a 100° cone is open by itself.
- Never while it rises, climbs, is lifted, is pushed, or is another player's.

*The keys.*
- The key is `takedown` (4). It takes the nearest open body within 2.5 m, a 40° cone and a line of sight.
- Held melee is the fallback, and the pad path: the knife press waits 0.22 s only when an open body is in reach (let go
  sooner and it swings on release). With nothing open the press passes on the same tick, so the knife's timing is
  unchanged. This is done by editing `intent.melee` in the takedown tick, not inside `WeaponHolder._tick_melee`.

*Reach and snap.* The mover is carried to 1.05 m by the knife's own exact-distance lunge (`Player.lunge_toward`,
exact at 30, 60 and 144 Hz). The view is pulled by the knife's magnet with the takedown caps: 30° yaw (90° on a
chain link) and 12° pitch over 0.12 s.

*The move.*
- The 21 moves are picked by their needs: where the mover stands (front, behind, side); a low, standing or tall body;
  the held gun's class and a round in it; a long gun; a bayonet (off until a model exists); a world spot within 1.6 m;
  the held body; a wonder weapon or a weapons.json `finisher`; the enemy kind.
- The pick: a held direction chooses the style (forward a knife, back a throw, sideways a world move, else a hands
  move). With no direction, a world move in reach wins, then the highest weight (ties go to table order). Never one of
  the last 3, unless nothing else is legal: then the least recent.
- Timing: the kill lands at 55 % with a 0.06 s hit-stop. From 66.7 % a shove, shot, reload, the knife or the takedown
  key cancels the move (the key goes into the next link). A slide or dive always ends it. Before the cancel window a
  press is dropped, not buffered, and the gun is action-blocked.
- A hit from behind lands in full and opens the cancel at once, so the mover is never locked in while hit from behind.
- While it runs: hits from inside the 140° front arc x0.2 (a `hit_interceptors` entry that re-applies the reduced
  hit), no grabs (`Takedowns.blocks_grab`: the sprinter's grab and `HomageBoss.can_grab` ask it), the mover walks at
  x0.3.

*The chain and its rewards (decided on the host).*
- The kill pays today's melee kill (`take_damage` with kind `&"melee"`).
- Each link after the first adds +20 x (n - 1), capped at +100.
- Once per chain: x3 heals 25; x5 fills the held gun's magazine from its reserve; x8 sends a 6 m shockwave that
  staggers 1.6 s with no damage (a boss gets its own force_stagger). The x8 repeats every 8 links past 8.
- The cooldown after a chain is 2.5 s + 0.5 s per link, at most 6 s.

*Who.*
- `enemy_flags` has a row for every enemies.json id: full; full and tall (Bellringer, Kielholer, the diver); the
  Glasshide special (its own 1.6 s "Crack the Glass"); immune (Backorder, shield cell, Foreman, Screamer, and the
  wing-walk climbers by their meta, each with its why).
- The respect rule (`respect.metas`): no `person` or `hard_truth_pid` body, no scripted or dormant one. Companions,
  civilians, survivors and Jakub are never Zombie instances (tested). The tag metas the body shield refuses (Kielholer,
  groom, jetpack, Bordschuetze) are enemy kinds with their own rows. Ordinary risen in any kit may be taken down: the
  lead's `respect` note, so unlike the shield, no kit is excluded.
- Bosses: never an instant kill. A boss takedown ("Bring Him Down" on both Totenross rows, "Grounded" on the
  Testpilot) is open while the boss is in `B.STAGGER` (`HomageBoss.takedown_open`). It takes exactly 12 % of full
  health (the boss's state window and Death's Door are taken back out), with a 20 s cooldown per boss. The boss only
  gets the claim and keeps its own state machine.
- Skipped bosses, each with its why: the Cousins, PAUL and the Slender (named characters on a real person's likeness);
  the Foreman, Screamer, Kielholer boss, Kranfuehrer, Bordwart and Account Manager (no stagger in their framework).

*Zombie.*
- `State.TAKEDOWN` is appended after HELD, so HELD's int is unchanged.
- `begin_takedown(by, move)` is the claim: a second mover is refused. It frees the window, push, grab and ledge, and
  a held shield must be the mover's own.
- `end_takedown(killed)` lets an unkilled body go staggered for 0.8 s. A body left over 3 s goes back by itself.
- `takedown_kill` is a melee kill. A throw move's body leaves as a ragdoll and knocks down up to 4 in its line (the
  shield throw's rule); the ledge move opens the shove ledge's rails for it.
- Cleared on death and on pool reuse.

*Online.*
- A client asks through `send_zombie_effect` (`&"takedown"` with the move's table index, or `&"takedown_cancel"`)
  and plays its own move at once. The host checks it in `Takedowns.host_request`, never trusting it: the switch, open,
  reach + 1.5 m, the cooldown (a 20 % share for lag), the claim, the boss or special move. A next link asked within
  0.3 s of the host record's impact lands that impact first.
- Every peer hears `zev fx` `takedown` / `takedown_end` / `takedown_refused`. A late joiner gets a resync fx after
  the spawn event (the spawn array is pinned by test_people_bodies). Rewards for a remote mover go as a player op
  (`&"takedown"`).
- On the host a remote mover's record is driven by the body's tick and ends at the kill. Its window gets the rest of
  the move, so it closes with the client's.

*Cinematic camera.* `TakedownCamera`, setting `takedown_camera`, first person by default. It cuts for big moves only
(the world, shield, special and boss kinds, or 0.9 s and longer), to a spot 2.6 m behind, 1.4 m beside and 1.7 m up,
ray-checked with 0.3 m to spare and with a clear sight of the body. Online it never cuts while a zombie is within 8 m
inside the 160° rear arc or another player is that near, and cuts back the moment one turns up.

*HUD.* `TakedownHud` (one line in `Hud._ready`): the x2 / x3 meter with the move's name, low-centre, held 1.4 s after
the last kill then faded; the "[4] Takedown" prompt over the body the key would take.

*Map spots.* `takedown_spots` in every map json are tables, fires, stoves and braziers listed by
`tools_src/probe_takedown_spots.gd` from the scenes' node names; no scene, navmesh or collision change. Windows
(barricades), the hazard traps (Crane Drop, live cables), walls (a ray) and the shove ledges are found at run time.

*Hooks only.* Perk stat `takedown_time_mult` scales every move; weapons.json `finisher` opens "House Special". No perk
or weapon row was changed.

## What was built, where

| File | What |
| --- | --- |
| `gravelight/player/takedowns.gd` | `Takedowns`: the frozen API (`enabled`, `legal`, `open_reason`, `target_for`, `pick_move`, `try_start`, `tick`, `state`, `damage_mult`, `blocks_grab`), the clock, the chain, the rewards, the host's checks, the stand-in look |
| `gravelight/player/takedown_camera.gd` | `TakedownCamera`: the cinematic setting's camera |
| `gravelight/ui/takedown_hud.gd` | `TakedownHud`: the combo meter and the key prompt |
| `gravelight/enemies/zombie.gd` | `State.TAKEDOWN`, `taken_by` / `taken_move` / `taken_t` / `takedown_boss_at`, `begin_takedown`, `end_takedown`, `takedown_kill`, `takedown_stagger`, the puppet side, guards (no shove, push or sprinter grab on a taken body), resets |
| `gravelight/enemies/homage/homage_boss.gd` | `takedown_open()` and the `can_grab` guard |
| `gravelight/net/net_match.gd` | three hooks: `on_zombie_effect` → `host_request`, `_send_spawn` → `resync`, `_apply_op` → `on_owner_op` |
| `gravelight/player/player.gd` | one line in `close_quarters_tick` |
| `gravelight/ui/hud.gd`, `gravelight/ui/menu_settings.gd` | the HUD line; the Takedowns and Takedown camera rows after Body shield |
| `data/gravelight/takedowns.json` | the rules' numbers, `enemy_flags`, `boss.bosses`, camera, HUD, spots, stand-in |
| `data/gravelight/map00 / 01 / 02 / 04a-d.json` | `takedown_spots` |
| `gravelight/tools_src/probe_takedown_spots.gd` | the spot lister |
| `gravelight/tools_src/smoke_takedown.gd/.tscn` | the gym smoke |
| `gravelight/tests/fixtures/u27_takedown_world.gd`, `gravelight/tests/unit/test_u27_takedown*.gd` | the tests |

## The stand-in look (until T-362)

The knife moves (and the hands, world, shield, flavour, special and boss kinds) play the knife arm's swing pose,
timed to end at the cancel point. Gun moves spend their rounds and play the gun's flash and fire sound at the
impact. The body plays the shove's recorded knockback take at 0.8x while taken, and a throw's body ragdolls. All four
`TakedownAnim` hooks are called (`begin`, `step` with k, `impact`, `finish` with `cancelled`) on the mover's machine,
and on the others through `zev fx`.

## Tests and smokes

- `test_u27_takedown` 11/11: the setting, one move end to end with a chain link, each open reason, reach, cone and
  sight, the held melee and the knife's timing, the switch, the flags, the respect list, the boss rows and a boss
  takedown, the claim, pool reuse.
- `test_u27_takedown_moves` 12/12: every move picked by its needs plays and kills, the pick rules, no repeat of the
  last 3, every cancel and none before 66.7 %, a slide or dive, a rear hit frees the mover, front x0.2 and rear in
  full, x3, x5, x8 and the +100 cap, the clock, window and cooldown at 30, 60 and 144 Hz, the snap, the wire index,
  the perk hook.
- `test_u27_takedown_net` 6/6: the state int, an accepted request killing and paying through the body's tick, the
  refusals, a cancel, the slack link, no session.
- The regression set (with the three above): `test_u25_melee`, `test_u25_shove`, `test_u25_body_shield`,
  `test_u25_contract`, `test_u11_egg_guard`, `test_people_bodies`, `test_people_extra`, `test_groom_enemies`,
  `test_boss_fx`, `test_u27_weapons_targets`. 129 tests, 129 passing after the one flaky assert was fixed.
- `check_scripts`: 1214 scripts, 0 failed.
- `smoke_takedown`: PASS. One chain of 8 links (5 different moves: Two for One, Close Range, Under the Ribs, Over You
  Go, Mercy) through the real key on the player's own tick. It runs into the gym's dummies after its own six bodies;
  the x8 shockwave fires. Nothing stuck, the cooldown follows, the protection comes off, the player walks again.
- `tools/run_smokes.sh`: smoke_shove PASS (50 s), smoke_body_shield PASS (23 s), smoke_coop_shield PASS (60 s), smoke_gym PASS
  (47 s), smoke_takedown PASS (31 s); 0 script errors in all five.

## Wiki

### Takedowns

A takedown is a short finishing move on a zombie that is open to one. It kills outright (bosses excepted) and leaves
you ready for the next.

**When a zombie is open:** it is staggered (a shove, a stagger, a knockdown), crippled and crawling, unaware with its
back to you, or held in your body shield. Right after any takedown, the nearest zombie within 4 m in front of you is
open too: that is the chain. A prompt "[4] Takedown" shows over the one the key would take.

**How:** press **4** (rebindable as "Takedown"), or hold the melee key a moment (on a pad: hold R3). A tap of melee
still swings the knife as before. You lunge in a step and the move plays (0.65–1.1 s). While it plays:
- hits from in front do a fifth of their damage;
- nothing can grab you;
- a hit from behind lands in full, but you can always break out of the move at once.

**Chains:** press 4 again in the last third of a move, or within 1.2 s after it, and you go straight into the next
zombie within 4 m. The meter shows x2, x3 ... with the move's name. Each link pays the kill plus +20 for every link
after the first (at most +100):
- x3 heals you 25;
- x5 reloads the gun in your hands at once;
- x8 sends out a shockwave that staggers everything within 6 m for 1.6 s.

When the chain ends there is a short cooldown (2.5 s, longer after a long chain, at most 6 s).

**Getting out:** from two thirds through a move you can cancel it with a shove, a shot, a reload, the knife or another
takedown. A slide or a dive always gets you out.

**Steering the move:** hold forward for a knife move, back for a throw, sideways to use the wall, table, ledge, fire
or window next to the zombie.

**Bosses:** no takedown kills a boss. The Totenross (both) and the Testpilot can take a boss takedown while they
are staggered in their weak moment: a big hit worth 12 % of their health, once every 20 s. The Cousins, PAUL and the
Slender never take one.

**Never:** companions, named characters, civilians, survivors and Jakub.

**Settings (Gameplay):** Takedowns: Auto (on in Story, off with Classic Rules), On or Off; in co-op the host's
setting decides. Takedown camera: First person, or Cinematic (a quick outside angle for the big moves only; never when
a wall is in the way, and online never when a threat is behind you).

### The moves and when each plays

| Move | Name | When |
| --- | --- | --- |
| knife_front | Under the Ribs | from the front |
| knife_back | A Quiet Word | from behind |
| knife_low | Mercy | a crawler or a body on the ground |
| knife_double | Two for One | from the front on a tall one (Bellringer, Kielholer, or one body in four) |
| gun_pistol | Close Range | a pistol with a round in it |
| gun_smg | Short Burst | an SMG with 3 rounds |
| gun_rifle | Point Blank | a rifle (bolt, semi, assault, sniper) with a round |
| gun_shotgun | Both Barrels | a shotgun with a shell: the body flies |
| gun_butt | Butt Stroke | any long gun (also an empty one) |
| gun_bayonet | Fix Bayonets | a gun with a bayonet (none exists yet) |
| hands_neck | Lights Out | from behind or the side |
| hands_hip_throw | Over You Go | from the front on a standing one: thrown, knocks down the ones behind |
| hands_knee_elbow | Knee and Elbow | from the front on a standing one |
| world_wall | Into the Wall | a wall next to it |
| world_ledge | Mind the Step | a shove ledge next to it: over it goes |
| world_table | On the House | a table, bar or desk next to it |
| world_hazard | Into the Fire | a fire, stove, brazier, the Crane Drop or live cables next to it |
| world_window | Out You Go | a window barricade next to it |
| shield_finish | Spent | the zombie in your body shield |
| flavour_wonder | House Special | a wonder weapon in your hands |
| special_glasshide | Crack the Glass | a Glasshide (its own longer move; nothing else works on it) |
| boss_takedown | (the boss's) | a staggered boss that has one |

## Not done, or for the lead

- **T-362's part (not built here):** the animations, sound, gore, the open highlight, the bots' use, the gym dummies,
  the F1 tab, the two-peer smoke. The stand-in look above holds until then. `TakedownCamera.tick` calls
  `remote_body.update_pose` for the mover's outside look; the real pose is T-362's.
- **Perk value:** no perk carries `takedown_time_mult` yet (hooks only). Adding `"takedown_time_mult": 0.85` to a
  movement perk's effects (Marathon Malt) turns on the faster flourish. Note that `PerkManager.stat` takes the last
  perk bought.
- **A remote mover's protection on the host** ends at the kill (55 % of the move): after that, front hits on a remote
  mover land in full on the host for the last ~0.35 s. Local and offline movers keep it to the end.
- **Bayonet:** the move exists; `melee.json upgrade.bayonet.enabled` stays false until a model exists (T-355's
  NEEDS_DEVIN).
- **Map spots** come from node names. A rendered look at each map's spots is worth a pass. Map 04b has none (the
  plane's wing walk).
- **The `takedown_prompt` setting** has no menu row (T-362's, with the highlight); the HUD reads it.
- **Tag `.uid` files:** the editor pass makes `jet_target_dummy.gd.uid` and `test_u27_weapons_targets.gd.uid`
  (T-365's). I left them uncommitted.
