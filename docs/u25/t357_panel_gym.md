# T-357: the tuning panel, the preset UI, the Gun Feel Gym (UPDATE 25 section 8)

Branch `u25-8-panel`, cut from `u25-lead` at 8c1d2acd.

## DECISIONS paragraph (for the lead to paste)

T-357 (UPDATE 25 section 8): the live tuning panel is `gravelight/ui/tuning_panel.gd` (`TuningPanel`, a CanvasLayer that every
`MapRoot` attaches with one line next to `EggModeTag`, built on first open). F1 (`tuning_panel`) opens it over the running
game without pausing; hold F2 (`tuning_ab`) to play preset B, let go for A with the unsaved edits kept as a set
(`GLFeel.diff()` / `apply_set`); Esc or F1 closes. It is fully data driven: a slider page per section of `GLFeel.sections()`
for every `schema` row of the feel files (68 sliders on the move page and the weapon tab today, the other workers' rows appear
with no code change), a per-weapon tab built from the held gun's row (`ads_time`, `sway`, the `feel` and `recoil` blocks, numbers
and arrays element by element, plus what the gun resolves from its class: `WeaponHolder.feel_for` / `recoil_for`; a write goes to
the row that wins for that key, a missing block or pose array is created through `GLFeel.set_live` so reset takes it away again;
ranges from `gunfeel.json panel.ranges` by key name, else a range around the value), the layer switches (`gunfeel.json
layers.<name>.on`, with all on / all off / only this one), presets (pick, save as to `user://feel_presets/`, delete, reset to
the preset, copy as JSON into the clipboard and a text box, apply the box), A/B and the readouts (speed, stamina, the gun's
springs through the optional `weapons.feel_readout() -> Dictionary`, average and worst frame time over the last second, the
preset and "+N changed"). The panel never pauses and never takes input the game needs: opened it frees the cursor (movement keys
stay live, the Player's `fire` and `action` blocks are held under source `tuning_panel` only while the cursor is free so a click
on a slider is not a shot); "Mouse to the game" or a click in the world pins it (drawn, mouse back to the game); the cursor key F3
(a raw key, `gunfeel.json panel.cursor_key`, not an action) frees it while held; every widget is mouse-only (no keyboard focus, so
Space does not press a button) except the name box and the JSON box, which block game input while focused. The gate is
`GLFeel.panel_allowed()`: offline, a dev run (`DevLauncher.used`, the user argument `--dev`, or the environment variable `GL_DEV`;
never `OS.has_feature("editor")`) or the `tuning_panel` setting; online, only a private lobby (`is_public` false) whose host
switched `cheats` on, whatever the dev flag or the setting. A match is a practice match (`ProfileSave.practice`, no progress) when
a value was changed from the panel (`ProfileSave.mark_practice()`, also stops the credit mid-match), when it starts with a saved
preset or a hand-tuned value live (`GLFeel.deviates()`), or in a Cheats lobby; it shows a small TUNING tag. The lobby has the
settings `cheats` (a check box beside Classic Rules, cleared and greyed while Public, cleared when Public is turned on, shown to
every player as CHEATS in the lobby line) and `feel` (a shipped preset name, a Feel preset row for the host): every peer plays the
host's SHIPPED preset at match start (`Net.apply_lobby_feel`, the shipped default when the lobby has none, never a user preset or
leftover edits) and gets its own values back on leaving (`restore_own_rules`). Settings rows: Gameplay > Feel (`feel_preset`:
Default / Heavy / Classic / saved names, applied at once offline) and Developer (`tuning_panel`). The console command `tune` opens
it (the browser's F1 is help). The checker map is a new `test_gym` (`gravelight/maps/test_gym/test_gym.tscn`, made by
`gravelight/tools_src/gen_test_gym.gd` from `data/gravelight/test_gym.json`, `test_range` untouched): 70 x 40 m, 7 m roof, a
world-space grey checker shader (1 m cells, a darker line every 5 m, our own, no asset) with painted marks, a 30 m x 3 m corridor,
a 20 x 20 m open room, a ledge over a 7 m pit (no rail, a 2.4 m wide ramp out, a floor above the zombie kill plane), kerbs
0.05..0.45 m, a 12-step stair, low walls 0.9 / 1.1 / 1.5 / 2.0 m, a 12 m x 3 m wall-run wall with a clear lane, a 66 m firing
lane with targets at 10 / 25 / 50 m (staggered across the lane, they take hits through the DecorHit protocol and show them), a pad
for every footstep surface read from a list in the data (a new surface is one entry; snow's pad is outdoors), a three-row wall-buy
board for all 31 guns plus the grenade and the E-Tool on the east wall, all 13 perk machines on the north wall, and five
resettable dummy zombies (idle = frozen, walker, one kept staggered, two free) raised through the ZombieDirector and put back by a
red reset board or the console verb `gym_reset`. All 47 interactables pass the facing survey. The map id is wired into
`progression.json no_progress_maps`, `vo_rooms.json`, `map_root.gd` (no intel), `jakub_companion.gd`, `DevLauncher.GL_MAPS` and
`tools/tests/test_interactable_facing.gd`. The dev launcher has the four buttons through `play_u25.tscn`. The tools print the
active preset on their first line (`--feel=<name>` after `--`; `tools/run_smokes.sh` takes a third argument or `FEEL=`).
`test_u25_no_magic_numbers.gd` greps the touched scripts by function (scope file `gravelight/tests/unit/data/u25_magic_scope.json`,
one line per file for every worker) and compares `.get("key", fallback)` / `GLFeel.f("path", fallback)` fallbacks with the data.

## What works (numbers)

- `test_u25_tuning_panel` 24 tests, `test_u25_gym` 11, `test_u25_no_magic_numbers` 5, all green; `check_scripts` 0 failed.
- `smoke_tuning_panel` (46 checks: F1 opens, the player keeps walking at the same speed, a click is no shot, a slider moves the walk
  speed 4.50 -> 6.00 m/s live, F2 flips to Heavy 4.80 m/s and back with the 6.00 edit, a preset saved to `user://`, reset, loaded,
  deleted, F1 closes, the mouse and the gun are the game's again) and `smoke_gym` (walks the corridor, reads every pad's surface with the
  Player's own classifier, stands at every station, steps off the ledge and falls the 7 m, climbs the ramp, hits the 10 m target
  6 of 6 with a Thompson in ADS, raises five dummies, keeps the staggered one staggered (28 of 30 samples), kills one and resets it).
  Both pass on Classic and under `FEEL=heavy`.
- `smoke_launcher` (the four buttons resolve), the facing survey on `test_gym` (47 of 47 OK).
- Full GUT suite once at the end: 308 scripts, 3,213 tests, 3,213 passing, 0 failing, 0 risky (the egg guard and the licence gate
  included). Smokes: tuning_panel 32 s, gym 49 s, menus 40 s, menus_pad 49 s, launcher 33 s, lobby 81 s (14 T-303 checks), coop 110 s,
  coop_perks 77 s: all PASS, 0 script errors. `python -I tools/assets_manifest.py --check`: current (no asset added).

## Decisions and why

1. **Gate.** Offline: dev run or setting. Online: only `cheats` on and not public, for every player in that lobby, no setting needed
   (joining a lobby that shows CHEATS is the consent). A session with no lobby row (a direct LAN join) has no cheats, so no panel; a
   LAN host's room does not either (its row has no `cheats`). `Net.is_webrtc()` decides the default of a missing `is_public`.
2. **A Cheats lobby is a practice match for everyone**, panel used or not: the host cannot see a client's tuning, so no progress for any
   peer. The lobby text says so.
3. **No new input actions.** F1 / F2 exist; the cursor key is a raw key (F3) from `gunfeel.json panel`, so `input_defaults.json` is untouched.
4. **A/B works with the panel closed** (any time the gate is open): the point is to feel the difference while playing. Choosing A in
   the panel applies it; B only shows while F2 is held; the set of unsaved edits is restored on release, the label of the old preset too.
5. **Reset target** is the preset the panel last applied (or `GLFeel.current()` when that is shipped / saved). A key only the class
   holds (a weapon's `cam_pitch` from `feel.classes.default`) resets to its resolved value; the written leaf then stays in the row at
   that value (a Dictionary key cannot be un-written by a value), a full `GLFeel.reset()` removes it.
6. **Per-weapon writes** go to the row that wins: the upgraded row for a key it overrides, the base row otherwise, and
   `recoil.weapons.<id>` for a recoil key that only lives there (T-353 may move keys: the panel reads the resolved dictionaries, it
   does not name keys). A pose array that only the class holds is copied into the row whole on the first write (through `set_live`).
7. **The Developer / Feel rows** are two rows in Gameplay (`MenuSettings._feel_rows`), after Rules and AI and before the minimap rows.
8. **Practice flag mid-match**: `ProfileSave.mark_practice()` sets `practice` and clears `cur_match.active`, so the rest of the match
   credits nothing and `finish_match` takes the practice branch (as Easter Egg Mode does from the start).
9. **The panel's own numbers** (width, margins, readout rate, the ranges) are `gunfeel.json panel`; only layout px of the panel's
   widgets (font sizes, paddings) are literals, outside the no-magic-numbers scope on purpose (they are not feel tunables).
10. **Gym dummies.** Real zombies from the director's pool. `idle` is frozen (`set_physics_process(false)` once it stands), which also
    makes it unshovable: T-355 should add a hold flag on `Zombie` and `GymDummies._hold` can use it instead; `stagger` is kept
    staggered by calling `force_stagger()` each time the state falls back to CHASE (about one frame of CHASE per stagger); a reset
    returns the old zombie to the pool (`deactivate` + `on_zombie_returned`, `RoundManager.alive` corrected) and raises a new one.
11. **Targets** are decor volumes (the shot ray passes through, never shields): a hit marks the board, flashes it and counts; the three
    are staggered across the lane (z 37.5 / 36 / 34.5) so a shot at one cannot also hit another.
12. **No shadows in the gym** (twelve cube-shadowed lamps cost a frame budget on Map 0): flat even light so the checker reads.
13. **Wall-buy rows** are at y 1.5 / 2.45 / 3.4 on the wall's west face (x 56): `interactable_facing` assumes a wall buy hangs 1.5 m
    above its floor, and the first draft (inside the slab, y 1.2) was BACKWARDS / UNREACHABLE for 36 of 47 (fixed, now 47 of 47 OK).
14. **ai_soak columns** (Scrip per round, downs per round): not added, branch `u25-0-baseline` (6754ecbc) has them; this branch only prints
    the preset on the soak's first line. `ai_soak.gd`, `clip_feel.gd`, `feel_probe.gd` each got one inserted line at the top of `_ready`.

## For the lead to wire or pass on

- **`weapons.feel_readout() -> Dictionary`** is the name T-353 should give the WeaponHolder's spring-state readout (floats or short
  strings; the panel prints `key value` pairs). Until it exists the panel says "no readout yet".
- **`refresh_feel()` must be connected to `GLFeel.changed` by T-353** (the contract says so): the recoil cache `_recoil` and the zoom
  cache are per weapon id, a live recoil slider only shows after `refresh_feel` resets them.
- **The no-magic-numbers scope file** is `gravelight/tests/unit/data/u25_magic_scope.json`: every worker adds one line per touched file
  (`funcs` or `lines` or `all`); a named function that is renamed fails the test, a `const` line is exempt (`strict_const` to flag),
  a tagged line (`# literal-ok: why`) is exempt, a `.get("key", n)` fallback must equal the data (the key must be in a table or in the
  file's `extra_data` list).
- `Net._feel_saved`, `GLFeel.dev_run / panel_allowed / is_shipped / preset_value / differing / deviates` are new. `ProfileSave.mark_practice`
  is new. Nothing in `player.gd`, `weapon_holder.gd`, `zombie.gd`, `hud.gd`, `input_defaults.json` or the settings defaults was edited.
- The gym is a dev place: no main-menu entry (the launcher's four buttons only).
- `.uid` files: I committed mine; `gravelight/autoload/feel.gd.uid` and `test_u25_contract.gd.uid` are generated here and left out so
  they do not collide with the lead's.

## Not done / limits

- Online two-peer behaviour of the gate and the lobby settings is covered by unit tests (mock `Net.mode` and `Net.lobby`), not by a
  two-process smoke; `smoke_coop`, `smoke_lobby` and `test_lobby_t303` still pass.
- The spring readout is a stub until T-353 lands; the per-weapon recoil sliders only act live once `refresh_feel` is wired.
- The idle dummy cannot be shoved (see decision 10). The pit has no rail on purpose; the two real ledges (Totenhafen's quay, the
  Kranich's wing walk) still need T-355's authored `shove_ledges`: the gym passing proves nothing about them.
- Headless runs of the gym print `ERROR: Parameter "material" is null` from the dummy renderer for every ShaderMaterial (the same engine
  noise other maps give, not a script error; the smokes count only `SCRIPT ERROR`). `MapState: no map data for test_gym` is the same
  warning `test_range` gives (no minimap bake, as asked).
- No min-spec or web-build measurement of the checker shader (it is a plain world-space spatial shader with no extra pass).

## Captures

`morning/screenshots/u25/after/panel/` (every tab at 1280x720 and 1920x1080) and `.../gym/` (the tour, each station), in this worktree
and copied to the main checkout's git-ignored `morning/screenshots/u25/after/`. Made with `gravelight/tools_src/shots_u25.tscn`
(`-- --offscreen --part=panel|gym|all`), off-screen and silent.
