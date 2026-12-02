# UPDATE 27: the contract between the sections

Read `docs/u27/WORKER_RULES.md` first. This file says who owns what, which calls are frozen and which numbers the
lead has set as first targets, so several workers can work on the takedowns and on the jet at once. If you need
something another section owns, call it through the API below or write the need in your note for the lead; do not
edit another section's lines. A target marked *(lead)* is the lead's design call: tune it in data if play shows it
wrong, say so in your note, but do not drop the feature behind it.

## One table per section (already registered in `GLData.TABLES`, stubs committed)

| Table (`data/gravelight/`) | Owner | Holds |
|---|---|---|
| `takedowns.json` | T-361 | rules, the move table (the lead's design, filled in), chain, rewards, enemy and boss flags, bots |
| `takedown_fx.json` | T-362 | poses, the cinematic camera's shots, sounds, gore, rumble, barks, highlight, prompt, meter look |
| `feel/takedowns.json` | T-362 | the F1 panel's slider rows for both takedown tables (the pattern of `feel/melee.json`) |
| `jet_assist.json` | T-363 | the three assist levels |
| `jet_landing.json` | T-364 | auto-land, glide guide, touchdown limits by level, bounce, overrun, home marker |
| `jet_weapons.json` | T-365 | missile, rocket salvo, lock-on, target marks, bomb sight |
| `flight_school.json` | T-366 | the lessons |
| `v2_intercept.json` | T-367 | launches, the interception perk, the miss |
| `bosses/totenvogel.json` | T-369 | the airship |
| `jet.json` | existing blocks stay with their meaning | T-368 owns `demons`; T-364 owns `landing` and `runway`; T-365 may add keys to `cannon` / `bombs`; nobody changes another block's existing number |

Per-level numbers (easy / assisted / direct) live in the owning section's table as
`{"easy": .., "assisted": .., "direct": ..}` and are read with `JetAssist.pick(flight, value, default)` or
`JetAssist.f(flight, table, key, default)`. Read tunables from the tables at use, not copied at `_ready`.

## Actions and settings (already in the data; the lead added them)

| Action | Default | Read by |
|---|---|---|
| `takedown` | key 4; the fallback is the melee key held `reach.hold_melee_s` on an open zombie; pad: the melee button (R3) held (a chord is fine if you find a better one) | T-361 |
| `jet_missile` | R | T-365 |
| `jet_weapon_mode` | 1 (missile / rocket salvo; X is the rocket jump's alone, a test guards it) | T-365 |
| `jet_target_next` | Tab | T-365 |
| `jet_target_nearest` | T (middle mouse is the ping's alone, a test guards it) | T-365 |
| `jet_look_target` (hold) | H | T-363 (the camera), reads T-365's selected target, else the nearest hostile |
| `jet_bomb_view` | M | T-365 |
| `jet_autoland` | L | T-364 |
| `jet_assist_cycle` | K | T-363 |

**Pad defaults for every jet action, old and new, are T-363's** ("review every axis and curve; Easy must be flyable
with one stick"): T-363 proposes the whole pad layout in its first day and commits it to `input_defaults.json`; the
other sections read actions by name only. On Easy the gear, flaps and throttle are automatic, so their buttons are
free for the missile, the target key and the auto-land on that level if a per-level layout is the cleanest answer.

| Setting (`GLSettings.values`) | Default | Menu | Owner |
|---|---|---|---|
| `takedowns` | `"auto"` (auto = on in Story, off under Classic Rules / on / off; online the host's) | Gameplay, next to Body shield | T-361 |
| `takedown_camera` | `"first_person"` (first_person / cinematic) | Gameplay | T-361 |
| `takedown_prompt` | true (the highlight and the prompt) | Gameplay (HUD rows) or Accessibility | T-362 |
| `jet_assist_level` | `"easy"` (easy / assisted / direct) | Controls, "Flying (the Ho 229)" | T-363 |

T-363: `jet_controls` and `jet_assist` (UPDATE 23) stay as the underlying switches; `jet_assist_level` drives them
(easy and assisted = mouse_aim + assist; direct = direct). A settings file saved before this update gets Easy once
(the `prone_rev` pattern), since Easy is the new default.

## Part A: frozen calls

### Events (`EventBus`, added)
`takedown_started(pid, zombie, move_id)`, `takedown_impact(pid, zombie, move_id)`, `takedown_ended(pid, move_id,
cancelled)`, `takedown_chain(pid, count)`, `takedown_chain_ended(pid, count)`, `takedown_reward(pid, kind)`.
T-361 emits them on every machine that shows the move; T-362 listens (sound, gore, rumble, barks, highlight).

### `Takedowns` (`gravelight/player/takedowns.gd`, `class_name Takedowns`; T-361 writes it; pure rules + per-player state kept as a meta on the Player, the `CloseQuarters.State` pattern: `player.gd` gets no new fields)
- `Takedowns.enabled() -> bool` (the setting, Classic Rules, the host's: copy `BodyShield.enabled`).
- `Takedowns.legal(z) -> bool` (may this body ever be taken down: flags, respect); `Takedowns.open_reason(z, p) ->
  StringName` (`&"stagger"`, `&"crippled"`, `&"unaware"`, `&"held"`, `&"chain"`, `&""` = not open);
  `Takedowns.target_for(p) -> Zombie` (what the key would take now, or null).
- `Takedowns.pick_move(p, z, dir: Vector2) -> StringName`; `Takedowns.try_start(p, dir := Vector2.ZERO) -> bool`
  (the key, the held melee and the bots all go through this); `Takedowns.tick(p, delta, intent)` called once a tick
  from `Player.close_quarters_tick` (one line, T-361's).
- `Takedowns.state(p)`: `active`, `move_id`, `k` (0..1), `seconds`, `target`, `chain` (links so far), `window_left`,
  `cooldown_left`, `can_cancel`.
- `Takedowns.damage_mult(p, source) -> float` through `Player.hit_interceptors` or a multiplier hook beside it (the
  front-arc reduction); grabs ask `Takedowns.blocks_grab(p) -> bool`.
- Zombie: `State.TAKEDOWN` appended after `HELD`; `Zombie.begin_takedown(by, move_id) -> bool` (claims the body: a
  second player's request is refused), `Zombie.end_takedown(killed)`, `taken_by_pid`.
- Online: the client asks through the existing `_rpc_zfx` path; the host checks open / reach / flags / the claim,
  kills at the impact, pays, and tells everyone (`zev fx`); late joiners get the state in the snapshot like `ZF_HELD`.

### `TakedownAnim` (`gravelight/player/takedown_anim.gd`; a no-op stub is committed; **T-362 fills it, T-361 only calls it**)
`begin(mover, body, move_id, move)`, `step(mover, body, move_id, k, delta)`, `impact(mover, body, move_id)`,
`finish(mover, body, move_id, cancelled)`. Until T-362 lands T-361 shows a plain stand-in (the knife arm's swing, the
body's stagger take, the kill's ragdoll) from its own side so every move already plays and kills in tests.
The off-hand goes through `WeaponHolder.set_offhand(&"takedown", target, pose, 40)` / `clear_offhand` (UPDATE 25).

### Who owns what (Part A)

| Owner | Files |
|---|---|
| **T-361** system | `takedowns.gd`, `takedowns.json`, `gravelight/player/takedown_camera.gd` (the cinematic camera: when it may cut out, where it stands, never online when a threat is behind the mover), `gravelight/ui/takedown_hud.gd` (the combo meter and the key prompt, working), `zombie.gd` takedown state, `net_match.gd` takedown validation and events, the one-line hooks in `player.gd` (`close_quarters_tick`) and `weapon_holder.gd` (the held-melee deferral in `_tick_melee`), `mapNN.json takedown_spots` for every map (wall by ray; ledges reuse `shove_ledges`; tables, bars, fires, the Crane Drop zone, live cables, window barricades tagged from the generators' data; **no navmesh or collision change, no map scene regenerated**), boss takedown hooks in the boss scripts, `perks.json` new keys only, the settings rows, `test_u27_takedown*.gd`, `smoke_takedown` |
| **T-362** look, sound, feel | `takedown_anim.gd`, `takedown_fx.json`, `feel/takedowns.json`, the highlight on an open body, sounds (`audio.json` new keys, generated), gore through `ZombieGore` / `GoreFx` and the Gore setting, rumble, squad barks (`vo/lines.json` new lines per character), the RemoteBody poses for a remote mover, bots (`bot_actions.gd`, data `takedowns.json bots`), the two-peer smoke, the gym's takedown dummies (`gen_test_gym.gd`, `GymDummies`), the F1 panel's Takedowns tab, the 30 / 60 / 144 Hz tests, `capture_takedowns` |

### The lead's design numbers (Part A; all in `takedowns.json`)
- Open: staggered or knocked down; crippled (crawler, a leg gone); unaware (the mover inside the body's rear 110
  degree arc and not being attacked by it); held as a body shield; or the chain window.
- Reach 2.5 m, 40 degree half cone, line of sight; the mover is carried to 1.05 m and the view pulled on with the
  knife's magnetism.
- Each move 0.6 to 1.1 s (the special ones longer), impact at 55 %, cancellable from 66.7 % into a shove, slide,
  dive, shot, reload or the next takedown. Hit-stop 0.06 s on the impact frame (presentation only). Slow motion only
  on a chain's last link and never in a co-op match.
- While it runs: front hits x0.2 inside a 140 degree arc, no grabs; hits from behind in full.
- Chain: 1.2 s window, 4 m, no repeat of the last three moves, cooldown 2.5 s + 0.5 s per link (6 s at most).
- Pay: the kill as a melee kill today; +20 per link after the first (at most +100); x3 heals 25; x5 reloads the held
  gun at once; x8 a 6 m shockwave that staggers 1.6 s and does no damage.
- 21 moves in the table (4 knife, 6 gun, 3 hands, 5 world, the shield finish, the wonder-weapon flavour, the
  Glasshide special) + the boss takedown (12 % of a boss's health, 20 s cooldown, only while it is staggered in a
  weak phase; a boss that does not suit one is skipped with the reason in the data row).
- `gun_bayonet` stays in the table and illegal until a bayonet exists (UPDATE 25's hook, `melee.json bayonet`).

## Part B: frozen calls

### `JetMods` (`gravelight/world/jet/jet_mods.gd`, the lead's; wired into `JetFlight`)
Each section's table may name `jet_mod` (a res:// script path). A flight makes one instance per table as it starts
and calls the hooks the instance has: `jet_start(flight)`, `jet_input(flight, inp, delta)` (after the pilot's input
was read, before the airframe steps: change `inp` in place), `jet_step(flight, inp, delta)` (after the airframe moved
and the cannon and bombs ran), `jet_end(flight, landed)`. A Node mod becomes the flight's child. Order: assist,
landing, weapons, school, V2, airship. `JetMods.find(flight, &"ClassName")` gives another section's mod (null when it
is not merged yet: guard for it). **Put your code in your own scripts and reach `JetFlight` through a mod**; edit
`jet_flight.gd` only in the functions the table below gives you.
Your HUD pieces are your own Control / CanvasLayer nodes (added from `jet_start` when `flight.hud != null`, i.e. for
the local pilot), drawn with `JetHud`'s colours and `JetHud.sz()`; do not grow `JetHud._on_draw`.

### `JetAssist` (`jet_assist.gd`, stub committed; T-363 owns it)
`JetAssist.LEVELS`, `setting()`, `of(flight)` (the flight's own `assist_level`, else the setting), `pick(flight, v,
default)`, `f(flight, table, key, default)`. T-363 adds what the levels do; the names above do not change.

### `JetTargets` (`jet_targets.gd`, stub committed; T-365 owns it)
Everything the jet's weapons can hit and its HUD can mark is a node in group `jet_target` answering
`jet_target_info() -> {pos, vel, radius, kind, hostile, lock, lock_mult, air, label}`, `take_hit(amount, by_player,
kind := &"cannon") -> bool` (true = destroyed; kinds `cannon`, `missile`, `rocket`, `bomb`, `flak`, `explosive`) and
`is_alive()`. `JetTargets.all(tree)`, `info(node)`, `hit(node, amount, by, kind)`.
- T-368 puts the demons in the group; T-367 the rocket in flight; T-369 the airship's parts; T-366 its drogues
  (`hostile: false`).
- **T-365's first commit** makes `JetGunnery` hit every `jet_target` (not only `flight.demon_list()`), and makes the
  lead marker and the HUD diamonds work from the group; it tells the lead when that commit is on its branch so the
  others can merge it. T-365 also keeps a selected target: `JetWeapons.selected(flight) -> Node` (its mod's method).

### Who owns what (Part B)

| Owner | Files and regions |
|---|---|
| **T-363** easier flight | `jet_assist.gd`, `jet_assist.json`, `jet_instructor.gd`, `jet_camera.gd`, in `jet_flight.gd`: `_start`'s settings lines, `_read_input`, `_instruct`, `_step_roll` (take-off help), `_warnings`; `flight_model.gd` only through new `Cfg` switches that default to today's behaviour; the two aim reticles (where the jet is going, where the guns will hit) and the soft aim pull; the engine start; the whole pad layout; the jet's rows in `menu_settings.gd`; `jet_test_pilot.gd`; `smoke_jet_flight` on all three levels; the random-stick test |
| **T-364** runway and landing | `tools_src/gen_map00_airfield.gd`, `airfield_lights.gd`, `ho229.gd` (`runway()`, the start transform), the regenerated map00 scene, navmesh, minimap and far LODs, `jet_landing.json`, new `jet_autoland.gd` (pure, the `JetInstructor` pattern) and its mod (auto-land, the glide ladder, the callouts, the home marker on the HUD and minimap), `JetRules.touchdown_ok` / `on_strip`, in `jet_flight.gd`: the touchdown code in `_step_air`, `_step_rollout`, `_ground_obstacle`, `_land_end`; `jet.json landing` and `runway` |
| **T-365** weapons | `jet_targets.gd`, `jet_weapons.json`, new `jet_missiles.gd`, `jet_lock.gd`, `jet_bombsight.gd`, `jet_target_hud.gd` (diamonds with distance on every hostile, the off-screen arrows, the lock ring, the lead marker on every hostile air target in range), `jet_gunnery.gd`, in `jet_flight.gd`: `_weapons`, `drop_bomb`, `bomb_point`, `fire_cannon_once`; `JetHub` messages for missiles and rockets; reload on landing; kill credit and friendly fire through the existing explosion path |
| **T-366** school | `flight_school.json`, new `gravelight/world/jet/school/*`, the chalkboard's Use, the menu entry, `_howto` / `howto_text` in `jet_flight.gd` (replaced by the offer), the pause screen's cheat card, the first-carry hints, its VO lines |
| **T-367** V2 | `v2_intercept.json`, `gravelight/world/rocket/*`, new scripts there, the perk award (a new function beside `PerkManager`'s grants: host only, the cap and tier rules), the medal and the Archive entry |
| **T-368** demons | `nachtmahr.gd`, `jet.json demons`, in `jet_flight.gd`: `_demon_waves`, `spawn_wave`, `spawn_demon`, `demon_list`, `on_demon_killed`, `_clear_demons`; the demons' glow and trail; the "behind you" warning; co-op mirroring of the demons through `JetHub` (every player sees the same demons in the same places) |
| **T-369** airship | `bosses/totenvogel.json`, new `gravelight/enemies/totenvogel/*`, the boss framework's hooks, the airfield flak gun and searchlights |
| **Lead** | `jet_mods.gd`, `data.gd`, `settings.gd` defaults, `input_defaults.json` key defaults (pad: T-363), `menu_settings.gd ACTION_NAMES`, `event_bus.gd` takedown signals, `docs/DECISIONS.md`, `PROGRESS.md`, `morning/*`, the dev launcher's buttons |

### The lead's flight-feel targets (Part B)

**Easy** *(lead)*: the default. The pilot points (mouse-aim, or one pad stick: left stick = where to go) and the jet
goes there.
- Hands off (no aim change for about 1.5 s, or the stick centred): wings level, holds its height.
- Cannot stall or spin (never nearer the critical angle than Assisted's margin; the aim's climb is cut before the
  speed runs out). Load at most 5 G.
- Will not fly into the ground: floor 40 m over the ground with the gear up, looking 4 s ahead; no floor once the
  gear is down or the auto-land flies. Will not leave the map: a gentle turn home that starts at `bounds.warn_m`, and
  the HUD says so.
- Throttle managed to a speed band (about 60 to 105 m/s; throttle up / down move the band, they are not the lever).
- Gear and flaps by themselves (up after take-off, down on the approach).
- Take-off: hold throttle up (or just wait 2 s): it runs, rotates and climbs away by itself.
- Engine start: one key, or by itself as the pilot sits; at idle within about 1.2 s (a short sound), full spool in
  about 2.5 s.
- No overstress, overspeed or gear damage; fuel lasts about 1.6 times as long.
- Camera: shake and squeeze about a third of Assisted's, the horizon level in the chase view, `jet_look_target`.
- Fewer demons at once (T-368), a wide fast lock (T-365), the auto-land (T-364), generous touchdown limits (T-364).
- A scripted random stick on Easy never crashes in 5 minutes.

**Assisted**: UPDATE 23's instructor mode as it flies today, plus the soft aim pull (weaker than Easy's), the glide
guide and auto gear and flaps on the approach (T-364), the wider touchdown limits. **Direct**: as today.
`smoke_jet_flight` passes on all three; UPDATE 23's unit tests pass unchanged on Assisted and Direct.

**Aim help** *(lead)*: the aim marker (where the jet is going) and the gun marker (where the rounds will meet) are
clearly different shapes; within about 4 degrees of a hostile's lead point the aim is pulled toward it (strength
about 0.35 Easy, 0.2 Assisted, 0 Direct; never more than about 6 degrees a second; off with the setting
`jet_lead_indicator`'s neighbour row).

**Runway** *(lead)*: 110 x 10 m today (`gen_map00_airfield.gd RUNWAY`). Target at least 340 x 16 m, grown west (the
grounds lie east), with 60 m of grass overrun at each end that drags and never wrecks under `landing.bump_speed`,
thresholds, numbers and lights for both directions, the approach lane of lights visible from the bounds' edge.
Hangars, apron, gate, the part spots and the zombies' spawn points keep their places.

**Landing help** *(lead)*: auto-land (Easy) engages inside a 35 degree half cone of the extended centre line of
either direction, within 1500 m, above 30 m; flies a 4 degree path to about 38 m/s over the threshold, flares at
6 m, touches down in the first third; any stick or mouse input past a dead zone for 0.3 s, or the key again, gives
the jet back. Touchdown limits on Easy and Assisted: 75 m/s, 8 m/s sink, 20 degrees of roll; a harder arrival
bounces and costs health (at most about 25 a bounce) and only wrecks the jet when its health is gone, it is
inverted, or it hits something solid above `bump_speed`. Auto-land smoke: 5 of 5 from five positions.

**Weapons** *(lead)*: the missile is the **Irrlicht** (4 carried; lock range 700 / 600 / 500 m, lock cone 12 / 8 / 5
degrees half-angle, lock time 0.6 / 1.0 / 1.6 s for easy / assisted / direct; 190 m/s; turns 55 / 40 / 28 degrees a
second; 6 s of life; a 6 m fuse; one kills an ordinary demon; fired without a lock it flies straight and bursts
7 m wide on what it hits). The salvo is the **Hagel** (24 carried, 6 a press, 300 m/s, 1.2 degrees of spread, a 4 m
burst each). Both rearm on landing. The bomb sight's predicted point is within 3 m of the real impact at three
speeds and heights (`JetRules.bomb_impact` already computes it).

**Demons** *(lead)*: hit radius 2.4 to about 4.5 m, the jink halved, a straight attack run of at least 2.5 s with a
0.6 s tell before each turn, a glow and trail that read at 800 m day and night, at most 3 alive on Easy, a 30 s
breather between waves with a "wave clear" note (T-368b, the lead's call: the breather and the hit radius are per
level, breather Easy 18 / Assisted 24 / Direct 30 s, hit radius 6.5 / 5.5 / 4.5 m). Target: a scripted Easy pilot downs a demon in under 15 s on
average; before and after hit rate and time to kill go in the note.

**V2** *(lead)*: first launch 3 rounds after the airfield gate is bought, then every 4 rounds and one more each time
(at most 8); the slow climb lasts about 12 s the first time and a second less each launch (at least 6); it takes
about 3 s of cannon on target, 2 missiles or 12 rockets; a missile's lock on it takes twice as long. The reward goes
through the perk cap and tier rules on the host. A miss is a STAUB strike on one zone for the next round (a cloud
that hides and slows, never an instant kill, never the last hit on a player).
