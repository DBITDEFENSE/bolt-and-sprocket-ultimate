# T-365: missiles, lock-on, target marks and the bomb sight (UPDATE 27 section 5)

Branch `u27-5-missiles`. Base: `u27-lead` 2edea2f4 (milestone 1), `u27-lead` ca0c24a8 merged in at 67d97d1f.

## DECISIONS paragraph (for the lead to paste)

**T-365 (UPDATE 27 section 5): the jet's Irrlicht, Hagel, target marks and bomb sight are one JetMods module.**
`jet_weapons.json` names `jet_mod` = `JetWeapons` (gravelight/world/jet/jet_weapons.gd). Each flight gets its own copy
through the four JetMods hooks, and `JetMods.find(flight, &"JetWeapons")` reaches it.

- **What the module holds.** The load (4 Irrlicht, 24 Hagel), the lock (`JetLock`), the projectile pool
  (`JetMissiles`), the bomb sight (`JetBombsight`) and the local pilot's target HUD (`JetTargetHud`, a Control added
  under the flight's JetHud).
- **Reload on landing.** It is the next flight's `jet_start`, the same moment as the cannon's rounds and the bombs.
  There is no new state to save or mirror.
- **Every number is in `jet_weapons.json`.** Per-level values go through `JetAssist.f/pick`, and a target's
  `lock_mult` stretches the lock time.
- **Frame-rate independence.** The missile is stepped per physics tick: speed by move_toward, the turn limited to
  turn·dt, and a closest-approach fuse on the segment. Measured at 30/60/144 Hz: the same hit within 0.08 s and 8 m.
- **The bomb sight uses the bomb's own physics.** It runs the bomb's own Euler step (`JetFlight.JetBomb.G`, jet.json
  `bombs.drag`) at the physics tick, over the real colliders and the open country. It lands within 0.19 m of the
  real burst in 18 cases (3 speeds × 3 heights × level and a 10° dive).
- **Co-op.**
  - The shooter's machine flies its missiles for real. Its blasts are mirrored by `Explosion.detonate`, the bombs'
    rule: self-damage 0, no friendly fire between machines.
  - Every other machine flies a harmless ghost (JetHub `net_by_launch` / `net_launch`, ended by `net_by_burst` /
    `net_burst`).
  - A hit on a host-owned target goes to the host (`net_by_target_hit`), which applies it and announces the kill
    (`net_target_killed`).
- **The look is our own.** The trails are one pooled MultiMesh aged in a shader (no per-frame upload), and the sounds
  are our own synthesis (gen_audio_jet.py, `GEN_JET_ONLY=weapons`).

## What works

- **Irrlicht** (key R, `jet_missile`).
  - Lock: hold a lockable hostile inside the cone and range for the level (Easy 12°/700 m/0.6 s, Assisted
    8°/600 m/1.0 s, Direct 5°/500 m/1.6 s, × the target's `lock_mult`).
  - The ring closes from 72 to 24 px with a rising beep (`jet_lock_tone`, pitch 0.85 → 1.5). When locked it turns
    solid red with LOCK and a steady tone (`jet_lock_solid`).
  - The lock breaks when the target leaves 1.25 × the cone, leaves the range, dies, or goes behind the world or the
    open country (`JetTargets.line_clear`).
  - R with a lock: a guided missile (pure pursuit of the intercept, a turn rate for the level, a proximity fuse of
    max(6 m, the target's radius)). One missile kills an ordinary Nachtmahr.
  - R without a lock: a dumb-fire straight along the nose. It bursts on the world, the ground or any target, through
    `Explosion.detonate` (the dead on the ground die too).
  - A missile that runs out of life (6 s) bursts by itself.
- **Hagel** (key 1, `jet_weapon_mode`, toggles; the HUD shows which is in hand).
  - 24 rockets, 6 a press, 0.06 s apart from the four rails, 1.2° of spread, gravity, a 4 m burst each.
  - No lock. A **rocket pip** (my addition) marks where a rocket fired now would strike. Without it a dive attack
    fell 20–50 m short (in a 17° dive the drop goes 3.4× along the ground). With it, 4 of 6 rockets hit a 6 m target
    from 420 m in the smoke.
- **Targets.**
  - A diamond with the distance on every hostile `jet_target` within 2600 m: red in the air, amber on the ground.
  - An arrow at the screen's edge for those out of view, gold brackets on the picked one, and a pale ring on
    friendly targets.
  - Tab (`jet_target_next`) cycles the hostiles nearest first. T (`jet_target_nearest`) takes the one nearest the nose.
  - The lock prefers the picked target when it qualifies.
  - A lead marker on every hostile air target in the cannon's lead range (`JetGunnery.leads`); the setting
    `jet_lead_indicator` turns it off.
- **Bomb sight.**
  - The impact point is worked out each tick. A ring of the blast's size lies on the ground (gold, red when a hostile
    is inside), with a square on the HUD and DROP on Easy (`bombsight.drop_cue`).
  - `jet_bomb_view` (M) gives a look-down camera under the jet, drawn with the flight render profile (group
    `flight_camera`).
  - After a stick (bombs no more than 1.6 s apart): "BOMBS: HIT: N KILLS" / "HIT" / "MISS" for 3.5 s, kept in
    `sight.sticks`.
  - It sees decks and roofs, any collider on the jet's ground mask (the airship's spine deck later).
- **Weapons panel** (right cluster, over the airframe line):
  - IRRLICHT with one pip per missile, and HAGEL with the count;
  - the lock state (LOCK / LOCKING / NO LOCK: FIRES STRAIGHT);
  - a key line built from the bindings (`JetFlight.key`, pad aware).
- **Sounds.** `jet_lock_tone` (loop), `jet_lock_solid` (loop), `jet_missile_launch`, `jet_rocket_salvo`,
  `jet_missile_burst_1..2`, all in audio.json.
- **Co-op.** Launches, bursts and trails go through JetHub, and the host decides hits on host-owned targets. A
  host-owned target's copy on a client is a node of the same name and path with `"remote": true` in its info.

## Numbers

- **Cost.** Headless: 4 missiles + 24 rockets in flight with 8 targets about cost **110 µs a tick** (mean of 30). The
  pool and trails are preallocated: 64 projectiles, 1536 puffs.
- **Bomb sight.** Worst error 0.19 m over 18 cases; the smoke on Map 0 burst 1.5 m from the mark.
- **Lock times** match the table within one tick at every level; lock_mult 2 doubles it.
- **Missile vs a crossing demon** (unit test, 55 m/s across): locked and killed with one shot. On Map 0 (smoke, 40 m/s
  across): locked in 1.0 s, killed 2.2 s after launch.
- **Online.** The client's kill of the host's demon came back to the client 2.5 s after launch, through the host.

## Tests and runs (all green)

- check_scripts: 1220 scripts, 0 failed.
- `test_u27_weapons` 14/14 and `test_u27_weapons_targets` 8/8:
  - the lock: by level, lock_mult, the cone, the range, the break cone, line of sight (scripted and a real hill),
    death, and the picked target preferred;
  - the missile tracks and kills a demon; dumb-fire on a ground target; the salvo; rearm after a landing;
    30/60/144 Hz;
  - the cost; the bomb sight within 3 m (18 cases); a deck under the path; the hot reticle, DROP by level, and the
    stick's HIT / MISS.
- Other tests: `test_u23_*` 113/113, `test_t295_*` 42/42, `test_u11_egg_guard` 1/1.
- Smokes:
  - `smoke_jet_weapons` PASS: lock and kill a Nachtmahr, a salvo on a marked ground target, a bomb on a marked spot,
    land, then the next flight is rearmed.
  - `smoke_jet_weapons_online` PASS: a client's Irrlicht kills a host-owned demon; the host sees the ghost and the
    kill.
  - `smoke_jet_flight` PASS, `smoke_coop` PASS.
- **Captures** (off-screen, rendered, Map 0 at noon), in the main checkout's
  `morning/screenshots/u27/after/t365_weapons/`:
  - `t365_lock_closing`, `t365_lock_solid`;
  - `t365_missile_trail`, `t365_missile_trail_side` (a witness camera beside the path), `t365_missile_burst_trail`;
  - `t365_hagel_salvo`, `t365_hagel_salvo_side`;
  - `t365_bomb_reticle_cool`, `t365_bomb_reticle_hot` (DROP), `t365_bomb_view`, `t365_bomb_result` ("BOMBS: HIT:
    1 KILL").
  - Tool: `gravelight/tools_src/jet_weapons_shots.tscn -- --out=<dir>`. Note that `--position` with the windowed exe
    died silently once (exit 127, no log), so I used the console exe.

## Shared files touched (small)

- **jet_flight.gd**, only in `drop_bomb`, `bomb_point` and the JetBomb inner class:
  - `const BOMB_DROP_POINT` (the old literal, used by both);
  - `JetBomb.G` (the old 9.8);
  - `JetBomb.weapons` calling `on_bomb_burst`;
  - `drop_bomb` calls `on_bomb_dropped`;
  - `bomb_point()` asks the module first (`sight.is_current()`, else a fresh prediction).
  - No number changed. `_weapons` and `fire_cannon_once` were not touched.
- **jet_hud.gd**: one flag, `targets_drawn_elsewhere`. When set (the module sets it for the local pilot), `_centre`
  returns before the bomb box, the demon brackets and the lead diamond; the target HUD draws them. `_on_draw` is
  unchanged.
- **jet_hub.gd**:
  - `send_launch` / `net_by_launch` / `net_launch`, `send_burst` / `net_by_burst` / `net_burst`, and the lazy ghost
    pool `ghosts()`, both added to `net_callable`;
  - `may_hit_targets(pid)` (see below).
- **jet_targets.gd**: the helpers take a freed node safely (Variant arguments).
- **jet_camera.gd**: **not touched.** The bomb view is its own Camera3D in JetBombsight (it makes itself current and
  gives the view back to `flight.cam`).
- **jet.json**: untouched (no keys needed).
- **gen_audio_jet.py**: `gen_weapons()`, plus `GEN_JET_ONLY=weapons` to make and merge only these five keys.

## What the lead must wire / know

- **T-369 flak gun:** `JetHub.net_by_target_hit` now asks `may_hit_targets(pid)` (jet_hub.gd, right above
  `net_target_hit`). Today it is `is_flying(pid)`; add the flak-gun / searchlight condition there.
- **T-369 upgrade:** `JetWeapons.add_missiles(n)` raises the load (`missile_bonus`); `capacity()` = 4 + the bonus,
  and the HUD pips follow.
- **Keys:** `jet_weapon_mode` is 1 and `jet_target_nearest` is T (the lead's 2edea2f4); the HUD's key line reads the
  bindings, so it follows any rebinding. T-363 owns the pad defaults.
- **Settings menu:** the switch is still labelled "Lead marker on demons", but it now covers every hostile air
  target. A one-word change in menu_settings.gd, left to the lead (a shared file).
- **T-368 (demons):** `Nachtmahr.take_hit` with kind `missile` kills outright (three lines). Keep or tune it.
- **Remote targets for later sections:** give the client's copy the same name and path under the map and
  `"remote": true`. `jet_target_killed()` on the copy is called on the host's kill.
- **New `.uid` files:** the editor pass made them for the new classes. `jet_weapons_shots.gd` and the smoke scripts
  get theirs on the lead's next import.

## What does not work / not done

- The Hagel salvo has no lock and no guidance, by design. The pip is the aid.
- The bomb ring on the ground is small at long range (the blast's true size); the HUD square carries it there.
- Pre-existing: an engine message at quit in the smokes (`Player.end_carry` from `JetFlight._exit_tree`, "not inside
  tree") and an MTU warning in the online smoke. Neither is from this section.
- No model safeguard stopped any piece.

## Wiki

**Irrlicht and Hagel: the Ho 229's rockets**

The Ho 229 carries four **Irrlicht** guided rockets and twenty-four **Hagel** unguided rockets besides its cannon and
bombs. Both are rearmed when the ground crew turns the jet round after a landing.

- **Locking on.** With the Irrlicht in hand, keep a demon near the nose. A ring closes round it with a rising beep;
  when it turns solid red and reads LOCK, press **R**. The Irrlicht follows the demon and bursts beside it: one is
  enough for an ordinary Nachtmahr. The lock is lost if the target slips far off the nose, flies out of range, dies or
  goes behind a hill. Easy locks fastest and widest, Direct slowest and narrowest.
- **Firing straight.** Without a lock, R fires the Irrlicht straight ahead. It bursts on whatever it meets, the ground
  and the dead on it included.
- **The Hagel.** Press **1** to switch to the Hagel. Each press of R sends six rockets in a quick ripple. They fall a
  little as they fly: put the round **rocket pip** on the target before you fire.
- **Targets.** Every enemy in the sky or on the ground gets a diamond and its distance; an arrow at the edge of the
  screen points to those out of view. **Tab** cycles them nearest first, **T** picks the one nearest your nose, and
  the lock prefers the one you picked. The small gold circle ahead of a flying enemy is where your cannon rounds meet
  it (Settings can hide it).
- **Bombing.** A ring on the ground shows where a bomb dropped now will land. It turns red when an enemy is inside the
  blast, and on Easy a DROP cue tells you when. **M** gives a look straight down at the point. After each stick the
  HUD tells you whether you hit and how many fell.
- **Together.** In co-op everyone sees your rockets and their trails. The host decides what they hit, and you never
  hurt your partners.
