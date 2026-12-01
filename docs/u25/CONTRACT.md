# UPDATE 25: the contract between the sections

Read `docs/u25/WORKER_RULES.md` first, then `docs/u25/audit.md` (the lead's calls and your rows), then your audit
part in `docs/u25/audit_parts/` (it has the line numbers, the collision map and the tests that guard your area).
This file says who owns what and which calls are frozen, so several workers can edit `player.gd` and
`weapon_holder.gd` at once. If you need something another section owns, call it through the API below, or write
the need in your note for the lead; do not edit the other section's lines.

## Presets: Classic is the files, Heavy is an overlay (GLFeel)

- The JSON tables under `data/gravelight/` hold **Classic** (today's values). **Never change an existing number in
  `movement.json`, `player.json`, `weapons.json` or `vfx.json` to reach a Heavy target.** Add new keys there at a
  value that keeps today's behaviour (or in `gunfeel.json` / `melee.json`), and put the Heavy value in your section's
  file under `data/gravelight/feel/` (`presets.heavy`: `"<table>.<key>...": value`).
- `GLFeel` (`gravelight/autoload/feel.gd`, autoload) lays a preset over the loaded tables **in place** (leaf writes;
  a Dictionary is never replaced). API: `f(path, default)`, `value(path)`, `has_path`, `base_value`, `set_live(path,
  v)`, `apply_preset(name)`, `apply_set(dict, label)`, `reset()`, `current()`, `presets()`, `diff()`, `to_json()`,
  `save_user_preset`, `delete_user_preset`, `set_ab` / `hold_b`, `describe(path)`, `schema_paths()`, `sections()`,
  `layer_on(name)` / `layer_k(name)`, signal `changed(path)` (`""` = many values).
- **Read tunables from the tables every use** (`_mv.get(...)`, `GLData.table("gunfeel")["sway"]["pos_m"]`; keep the
  section Dictionary, it is the same object all run) so a preset or a slider is live at once. Do not copy numbers
  into fields at `_ready`. Where a cache is needed, refresh it on `GLFeel.changed`.
- **Every tunable you add gets a slider row** in your feel file's `schema` (`label`, `min`, `max`, `step`, and a
  `section` when it is not the file's own). `test_u25_contract` checks that every path exists and sits in its range.
- **Layers**: each motion layer multiplies its output by `GLFeel.layer_k("<name>")`; names are in `gunfeel.json`
  `layers` (sway, inertia, strafe_tilt, bob, sprint_pose, breathing, jump_land, move_poses, kick, wall_pull, offhand,
  cam_bob, cam_roll, cam_dip, cam_recoil). Need another: add it there and say so in your note.
- **Tests**: the unit runner starts on Classic. A test of Heavy calls `GLFeel.apply_preset("heavy")` and
  `GLFeel.reset()` in `after_each`. Smokes and tools take `--feel=<name>`; a smoke that asserts Classic numbers
  applies `classic` itself first (the shipped default may become Heavy after the soak). Do not weaken an existing
  Classic assertion: add the Heavy one beside it.
- No magic numbers: a literal that is a tunable moves to data **at today's value** (Classic must not change by
  accident: `feel_probe`, `smoke_feel`, `smoke_move_feel` and the unit suite prove it).

## Who owns what

| Owner | Files and regions |
|---|---|
| **T-351 controller + T-352 camera** (one worker) | `gravelight/player/player.gd` (all of it except the footstep functions `_footstep` / `_floor_surface` / `_classify_floor` and the contract hook block), `move_intent.gd`, `data/gravelight/movement.json`, `player.json`, `gunfeel.json` sections `camera` and `pad`, `feel/move.json`, `feel/camera.json`; bots' dive guards in `gravelight/bots/bot_locomotion.gd`; the remote dive / prone pose in `remote_body.gd` (its own functions) and the PF_CROUCH + PF_SPRINT code point in `net_match.gd local_flags` |
| **T-353 gun and arms** | `gravelight/weapons/weapon_holder.gd` (all of it except the regions named for T-354 and T-355), `arms.gd`, `weapon_models.gd` hand meshes and the watch, `tick_spring.gd`, `gunfeel.json` sections `sway` .. `watch`, `feel/gun.json`, `feel/weapons.json`, the `feel` / `recoil` / `ads_time` keys of `weapons.json` rows, `tools_src/ads_check.gd`, `feel_probe.gd` |
| **T-354 brass and sound** | `gravelight/world/casing_pool.gd` (or wherever CasingPool lives), the casing part of `effects.gd`, `gun_fx.gd`, in `weapon_holder.gd` only `_eject_casing`, the eject lines of `_after_shot_anim` / `_animate_cycle` / `_on_reload_finished` and dropped-mag debris; in `player.gd` only the three footstep functions and the footstep constants; `audio.json`, `vfx.json casings`, `gunfeel.json` sections `brass` and `move_sound`, `feel/brass.json`; a `cartridge` key on `weapons.json` rows |
| **T-355 lunge, shove, shield** | new `gravelight/player/close_quarters.gd`, `body_shield.gd`; `gravelight/enemies/zombie.gd` and its helpers; `net_match.gd` zombie effects; `bot_actions.gd` / `bot_aim.gd`; in `weapon_holder.gd` only region G (`_tick_melee`, `_melee_strike`, `_melee_target`) and the shot-ray exclude list; in `player.gd` only the body of `close_quarters_tick` and `lunge_toward`; `melee.json`, `feel/melee.json`, map `shove_ledges` |
| **T-356 perks and weapon bar** | `data/gravelight/perks.json` (new keys only), `gravelight/ui/hud.gd` and a new `weapon_bar.gd`, `tools_src/bake_weapon_icons.gd`, `assets/ours/ui/weapon_bar/` |
| **T-357 panel, presets UI, gym** | new `gravelight/ui/tuning_panel.gd`, `gravelight/maps/test_gym/`, `tools_src/gen_test_gym.gd`, `ui/dev_launcher.gd` buttons, lobby `feel` / `cheats` in `net.gd` / `lobby_service.gd` / `menu_lobby.gd`, `GLFeel.panel_allowed()`, `gunfeel.json panel`, the `--feel=` argument of the tools |
| **Lead** | `data/gravelight/feel/index.json`, `gunfeel.json layers`, `gravelight/autoload/feel.gd`, `data.gd`, the contract hook block in `player.gd` and the stub signatures at the end of `weapon_holder.gd`, `input_defaults.json`, the defaults in `settings.gd`, `menu_settings.gd ACTION_NAMES`, `docs/DECISIONS.md`, `PROGRESS.md`, `morning/*` |

Shared files, rules: `settings.gd` defaults and `input_defaults.json` already hold every new key and action of this
update (below): **do not add more** without writing it in your note. A settings **menu row** for your own setting
is yours to add in `menu_settings.gd` (one line, in the tab named below). `perks.json`: T-356 adds the keys; readers
use `PerkManager.stat(pid, key, default)` with a default that changes nothing, so they work before T-356 lands.

## Frozen calls

### On the Player (`player.gd`, the block above `_gather_intent`; the lead wrote them, T-351 fills three)
- `set_move_mult(source, mult)` / `extra_move_mult()`: named speed multipliers (T-355: ADS speed while holding).
- `hit_interceptors: Array[Callable]` `(p, amount, source) -> bool`: true swallows the hit (T-355 shield). Called at
  the top of `take_hit` on every machine: the callable itself checks who decides.
- `set_fire_block(source, on)`: the gun may not fire; the press is buffered as in a mantle.
- `set_action_block(source, on)`: no aim, melee, grenade, tactical, reload, swap or fire; presses are dropped
  (the dive's flight, a shove's 0.35 s).
- `stamina_seconds()`, `stamina_max()`, `spend_stamina(seconds, min_left, cost_mult) -> bool`.
- `diving: bool`, `dive_k()` (0..1 through the flight), `getup_k()` (1 -> 0 through the get-up), `wallrun_side()`
  (-1 wall on the left, +1 on the right, 0): **T-351 fills these**; T-353 reads them for the gun's poses.
- `close_quarters_tick(delta, intent)`: **T-355 fills it**; it runs once a tick after the intent is read.
- Intent keys (from `_gather_intent`): `shove`, `shove_held`, `check_watch`, `action_block`; `MoveIntent.prone_pressed`
  / `prone_held` (T-351 reads the `prone` action into them; bots fill them in `_fill_intent`).
- The camera: T-352 keeps `kick_camera`, `apply_recoil_pattern`, `add_recoil`, `step_phase()` as they are called
  today, and adds `camera_motion_scale() -> float` (Reduce camera motion: 0 when on) that T-353 multiplies the
  gun's bob by when the setting asks for it.

### On the WeaponHolder (`weapon_holder.gd`, stubs at the end of the file; **T-353 fills them in its first commit**)
- `set_offhand(source, target, pose, priority)` / `clear_offhand(source)` / `offhand_busy()`: the one owner of the
  left hand. Sources and priorities: `&"shield"` 30 (T-355: pose `&"hold_body"`, the gun one-handed), `&"interact"`
  20 (T-353's own reader of `Player.interact_target`), `&"watch"` 10, the gun's foregrip when nobody asks. T-355
  calls only these; it never poses the arm.
- `refresh_feel()`: connected to `GLFeel.changed` by T-353.
- `tick()` already honours `intent.action_block`.

### Zombies (T-355 writes them; T-351 calls the dive knock through CloseQuarters)
- `CloseQuarters.dive_knock(player)` (static): the dive's landing knock. T-351 calls it guarded:
  `if ClassDB.class_exists(...)` is not possible for scripts, so call
  `if has_method(&"dive_knock_hook"): dive_knock_hook()`; T-351 declares `func dive_knock_hook() -> void: pass` on the
  Player in its own region and **T-355 does not edit it: the lead wires the one line at merge**.
- `Zombie.shove(by, dir, dist, stagger_s, damage) -> bool`, `grab(by) -> bool`, `release(how, throw_v)`,
  `knock_down(from)`, `State.HELD` appended at the end of the enum.

### Perk stats (T-356 adds the keys to perks.json; default at the call site changes nothing)
`shove_stamina_mult` (1.0; Marathon Malt 0.0), `dive_getup_mult` (1.0; Marathon 0.7 / 0.6 / 0.5 / 0.4),
`dive_shockwave_damage` (0), `dive_shockwave_radius`, `dive_shockwave_min_fall_m` (Blastproof Bock, through the
slide shockwave's path), `fall_damage_immune` (false; Blastproof, already in the data), `shield_health_mult` (1.0;
Ironhide 1.5 / 1.75 / 2.0 / 2.5). `ads_time_mult`, `reload_time_mult`, `fire_rate_mult`, `weapon_slots` exist.

## Actions and settings (already in the data; the lead added them)

| Action | Keyboard / mouse | Pad | Read by |
|---|---|---|---|
| `prone` | P, mouse back thumb (X1) | hold B: sprinting = dive after `dive.pad_hold_s`, else prone after `prone.hold` (a tap while sprinting still slides; the same hold rule works on C) | T-351 |
| `shove` | Alt, mouse forward thumb (X2) | LT held + R3 (in code; the knife yields while LT is held on a pad) | T-355 |
| `check_watch` (hold) | O | none | T-353 |
| `tuning_panel` | F1 | none | T-357 |
| `tuning_ab` (hold) | F2 | none | T-357 |

Throw the held body: the `shove` action, or `lethal` (G / RB) while a body is held.

| Setting (GLSettings.values) | Default | Menu tab | Owner |
|---|---|---|---|
| `feel_preset` | `""` (the shipped default) | Gameplay | T-357 |
| `reduce_camera_motion` | false | Accessibility | T-352 |
| `weapon_bar` | `"top"` (top / corner / off) | Gameplay (HUD rows) | T-356 |
| `body_shield` | `"auto"` (auto / on / off) | Gameplay | T-355 |
| `tuning_panel` | false | Gameplay, a "Developer" row | T-357 |
| `prone_enabled` | becomes true by default, with a one-time migration of saved files (the `bot_ee_help_rev` pattern) | Gameplay (exists) | T-351 |
| `fov` | 80, range 65..110 | exists | keep |

## Order of work and merging

Wave A (now): T-351 + T-352 (one worker), T-353, T-355, T-357. Then as slots free: T-356, T-354, and the per-weapon
profile data entry after T-353's schema commit. The lead merges each branch into `u25-lead` when its tests and
smokes pass, tells the running workers, and they `git merge u25-lead`.

T-353: your first commit is the structural one with **no behaviour change** (the stubs filled as no-ops that keep
today's left hand, `refresh_feel`, the kick spring split into kick / jump-land with today's numbers, `_animate`'s
layers behind `layer_k`), pushed to your branch and reported to the lead early, so T-355 and T-354 can merge it.

T-355: build against the frozen calls. Until T-353's first commit is in `u25-lead`, `set_offhand` is a no-op (the
shield works, the arm just stays on the gun).

## Decisions already made (do not reopen; the reasons are in docs/u25/audit.md "The lead's calls")
Jump height stays; air control stays; fall damage is for dives only; no second viewmodel camera; ADS targets are
Heavy-only; aim-assist slowdown stays on; shove pays no Scrip; only `ganger` without a person's identity is a
shield; bots never grab; a new `test_gym`, `test_range` untouched; keys as in the table.
