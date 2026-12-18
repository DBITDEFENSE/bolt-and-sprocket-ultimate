# Gap: how a consumable (A4) and a chosen piece of equipment (A1) run inside a match

Read at HEAD `769181ead` of `.wt/u40-00` (the critic's note was written at `cfb03e510`; line numbers below are at `769181ead`).
Nothing was run: no Godot, no tests. "Not verified" marks what I did not open.
The working name for the items is "Sundries" (canon_tone.md:188, :194); code names in this note that do not exist yet are marked NEW.

## 1. Files read (path, lines)

| Path | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/_critic.md | 586 | whole |
| docs/u40/audit/canon_tone.md | 309 | 130-309 |
| data/gravelight/input_defaults.json | 212 | whole |
| core/input_setup.gd | 52 | whole |
| gravelight/autoload/settings.gd | 961 | 1-130, 200-530 |
| gravelight/weapons/weapon_holder.gd | 4310 | 40-190, 440-870, greps |
| gravelight/weapons/grenade.gd / gramophone.gd / explosion.gd | 39 / 101 / 70 | whole |
| gravelight/autoload/powerup_manager.gd | 443 | whole |
| data/gravelight/powerups.json | 28 | whole |
| gravelight/ui/powerup_hud.gd / gravelight/world/powerup_pickup.gd | 70 / 161 | whole |
| gravelight/net/net_match.gd | 1840 | 36-105, 215-375, 456-515, 630-805, 880-1050, 1195-1480, 1745-1840 |
| gravelight/autoload/net.gd | 1632 | 724-793, 926-1020, 1236-1285, 1340-1632 |
| gravelight/net/squad_social.gd | 539 | 1-130, 236-500, function list |
| gravelight/net/chalk_rules.gd | 148 | grep only |
| gravelight/net/coop_state.gd / snapshot_budget.gd | 145 / 101 | whole |
| gravelight/player/player.gd | 3938 | 530-700, 2656-2721, 3560-3780, greps |
| gravelight/player/muster.gd | 401 | 120-401 |
| data/gravelight/muster.json / player.json | 54 / 60 | whole |
| gravelight/player/close_quarters.gd | 688 | 480-502, :217-218 |
| gravelight/bots/bot_command_wheel.gd | 181 | whole |
| gravelight/ui/squad_wheel.gd / mark_ping.gd | 204 / 233 | 1-13 / 1-110 |
| gravelight/ui/weapon_bar.gd | 294 | whole |
| gravelight/ui/hud.gd | 1060 | 220-260, 520-560, greps |
| gravelight/ui/extraction_ballot.gd | 67 | 44-66 |
| gravelight/autoload/quest_manager.gd | 1247 | 1-75, 300-910, 940-1120 |
| gravelight/autoload/campaign.gd | 519 | 190-265, 376-435 |
| gravelight/autoload/profile_save.gd | 2317 | 1440-1514, greps |
| gravelight/world/egg_mode.gd | 114 | whole |
| gravelight/autoload/perk_manager.gd / economy.gd / event_bus.gd | 1521 / 173 / 147 | :160-216 / :81-93 / signal list |
| gravelight/maps/map_root.gd | 668 | grep of the start sequence |
| gravelight/bots/bot_aim.gd / bot_squad.gd | 1435 / 1594 | :645-667, :1333-1420 / :245-275 |
| gravelight/enemies/zombie.gd | 6290 | :3286-3298, :3382-3401, :3551, :3996 only |
| data/gravelight/weapons.json | 3545 | lethal :59-75, tactical :2033-2046, key lists |
| tests: test_mark_orders 400, test_u27_assist 617, test_u25_controller 301 | | grep hits only |

Not opened: zombie_director.gd beyond three functions, foreman.gd / homage_boss.gd beyond the lines cited, rocket_jump.gd (one signature), the test bodies, the quest JSON files (walked by a script for step types only).

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 Input

| Fact | Evidence |
|---|---|
| Bindings come from `data/gravelight/input_defaults.json` (top-level action keys with `key` / `mouse` / `pad` / `pad_axis`), applied by `GLSettings.apply_input_defaults`, keys starting with `_` skipped | gravelight/autoload/settings.gd:448-477, :450-451 |
| `core/input_setup.gd` reads another format (`Data.table("input_defaults")["actions"]`, `kb`/`pad`/`axis`/`mouse`): the old shared-repo path, not this file | core/input_setup.gd:1-52 |
| A rebindable action needs a row in `MenuSettings.ACTION_NAMES` | gravelight/ui/menu_settings.gd:11 |
| Prompt text for an action: `GLSettings.binding_label(action, pad)`; `using_pad` | settings.gd:335-361, :321-325 |
| `lethal` = G / RB; `tactical` = Q / LB; `alt_fire` = B / D-pad right; `ping` = mouse middle / D-pad up; `bot_command` = T / D-pad down; `minimap_zoom` = N / D-pad left; `rocket_jump` = X / D-pad left; `takedown` = key "4", no pad | input_defaults.json:104-111, :155-170, :31-34, :202 |
| The file says every controller button is taken | input_defaults.json:2 (`_doc`), :203 (`_t363_doc`) |
| `gesture_wheel` (Y), `quick_chat` (U), `chalk_mark` (J) have no pad default | input_defaults.json:177-185 |
| No mouse-button defaults: the owner has melee and crouch on the thumb buttons | input_defaults.json:186 (`_u25_doc`) |
| Keys read in code, outside the table: `KEY_5`/`KEY_6` (and keypad 5/6) vote yes/no; View (BACK) held + D-pad up/down on a pad, only while a vote is open | gravelight/ui/extraction_ballot.gd:52-63 |
| Pad chord precedent: `CloseQuarters.pad_chord(intent)` reads the pads directly, numbers in `melee.json` `pad_chord {enabled, trigger_threshold 0.5}`, and rewrites the intent (`melee` false, `shove` true) | gravelight/player/close_quarters.gd:484-501; data/gravelight/melee.json:290-293 |
| Hold-wheel precedent: `BotCommandWheel` (opens only when the squad has bots), `SquadWheel`; `MarkPing.can_ping` refuses while either wheel captures | gravelight/bots/bot_command_wheel.gd:43-63, :100-107; gravelight/ui/squad_wheel.gd:1-13; gravelight/ui/mark_ping.gd:57-66 |

Free on foot, derived from the table (my count, not a test): no letter is unbound; I, K, L, M are bound to jet-only actions; digits 7, 8, 9, 0 and F3, F4, F5 are unbound; 5 and 6 are taken by the ballot in code. No pad button is free.

### 2.2 Lethal and tactical on the holder (the "equipment" of A1 today)

| Fact | Evidence |
|---|---|
| `var grenades: int = 2`, `tactical_id: StringName`, `tactical_count` | gravelight/weapons/weapon_holder.gd:60-62 |
| `weapons.json` has exactly one lethal row (`frag`) and one tactical row (`gramophone`) | data/gravelight/weapons.json:59-75, :2033-2046 (key lists read by script) |
| The lethal is the literal key `"frag"` in code, four places | weapon_holder.gd:332, :357, :792, :1715 |
| `_throw_tactical()` always makes `Gramophone.new()`, whatever `tactical_id` says | weapon_holder.gd:765-787 (:770) |
| A lure is found only by casting each `lures` node `as Gramophone` | gravelight/enemies/zombie.gd:3291-3296 |
| The bot throw makes a `Gramophone` too | gravelight/bots/bot_aim.gd:650-667 |
| The host spawns the real gramophone for a client: checks the id and a 6 m reach, not the sender's count | gravelight/net/net_match.gd:671-700 |
| `to_net()` carries `g`, `t`, `tc`; `on_inventory` applies and rebroadcasts a client's inventory with no cap on `g` / `tc` | weapon_holder.gd:683-687; net_match.gd:476-481 |
| `_set_start_loadout()` clears the tactical and calls `Muster.apply_start_kit(self, pid)` for a human (`_muster_pid()` is 0 for bots and companions) | weapon_holder.gd:166-184 |
| `reset_loadout()` (every respawn) runs `_set_start_loadout()` again: Muster's start grenades and tactical come back on each respawn | weapon_holder.gd:671-679; player.gd:3689-3709 |
| `+per_round` frags and tactical each round after the first | weapon_holder.gd:790-795 |
| Intent keys: `"lethal_held"`, `"tactical"`; last stand zeroes `melee, lethal_held, tactical, swap, alt_fire`; a body shield zeroes `tactical` | gravelight/player/player.gd:674-675, :3620-3621, :639 |
| The weapon tick is skipped in a carrier that sets `carry_no_weapons` (the jet) | player.gd:741-744 |

### 2.3 Muster (the kit a match starts with)

| Fact | Evidence |
|---|---|
| `Muster.clean(kit, slots)` returns only `{"pistol", "habits"}`: any other key is dropped | gravelight/player/muster.gd:198-210 |
| `sanitize_kits` on the host ("the host trusts the peer's rank") | muster.gd:302-309 |
| `begin_match(online)` empties `match_kits` and returns at once under Classic Rules | muster.gd:316-329 (:318-319), :333-334 |
| `apply_start_kit(holder, pid)`: `start_grenades`, `start_tactical` (sets `tactical_id`, count at least 1) | muster.gd:390-401 |
| Habit rows today: `boot_grenade` (`start_grenades` 1, rank 5), `spare_record` (`start_tactical` "gramophone", rank 12 or 3 challenges) | data/gravelight/muster.json (54 lines) |
| Kits reach the host by `_rpc_kits`: host only, lobby only (`not in_match`) | gravelight/autoload/net.gd:1356-1363; sent at :776, :782-788 |
| Match start order: `Muster.begin_match` -> HUD -> `Muster.apply_match_start(players, not Campaign.arriving(map_id))` -> `PerkManager.reset_match()` -> `Campaign.on_players_spawned` -> `SquadSocial.attach(self)` -> `GLBus.match_started` | gravelight/maps/map_root.gd:179, :194, :202, :204, :205, :221, :226 |

### 2.4 Effect primitives that exist

| Primitive | Signature / behaviour | Evidence |
|---|---|---|
| Power-up effects | `PowerupManager.apply(id, by_player)`: resupply, deaths_door, double_scrip, blackout (`dir.kill_all(true)` + 400 Scrip each), fortify, clearance, tonic_bottle; no authority check of its own | gravelight/autoload/powerup_manager.gd:375-406 |
| Timed effects | `_timers[id] = 30.0`, ticked on every peer, ended on the authority; in the snapshot as `"pu"` | powerup_manager.gd:415-423, :438; net_match.gd:1023, :1466 |
| Timed-effect HUD | one stencil label per active timer, warn blink under 5 s | gravelight/ui/powerup_hud.gd:1-70 |
| Zombie stun / freeze | `stun(seconds)`, `apply_freeze(seconds)`; both pass `_can_interrupt()`, which refuses `CloseQuarters.is_boss(self)` | zombie.gd:3382-3401 |
| Boss test | `is_boss(z)` = Foreman or Screamer or HomageBoss or ShieldCell | close_quarters.gd:217-218 |
| Lure | group `lures`, Gramophone only (2.2) | gramophone.gd:61-62, :100; zombie.gd:3291-3296 |
| Blast | `Explosion.detonate(ctx, pos, cfg, by_player, weapon_id)`: every active zombie incl. bosses; rings `QuestBell.splash` on `map01_kaltenbrunn`; `inn_deep.blast` on `map00_crossroads` below y -1.4 | gravelight/weapons/explosion.gd:1-70 |
| Player status | `apply_status(effect, seconds)`: refreshes, never stacks; rows in `enemies.json` `status` with `move_mult`, `no_ads`, `fx`; forwarded to the owner as op `status` | player.gd:2658-2670, :2677-2691; net_match.gd:1318-1359 |
| Named player mults / blocks | `set_move_mult(source, mult)`, `set_fire_block`, `set_action_block` | player.gd:538-563 |
| Perk stat read | `PerkManager.stat(pid, key, default)` reads owned perks only; the one timed layer is `move_speed_mult` with `_active(player, "boost")` | gravelight/autoload/perk_manager.gd:190-199 |
| Muster stat read | `Muster.value(pid, key, default)`, `Muster.mult(pid, key)`; e.g. `regen_delay_mult`, `sprint_duration_mult`, revive time | muster.gd:353-366; player.gd:2719, :292; gravelight/world/revive_point.gd:45 |
| Scrip that is moved, not earned | `Economy.grant_raw(player, amount)`: authority only, no Double Scrip | gravelight/autoload/economy.gd:81-87 |
| Windows | `fortify()` on a `barricades` node, mirrored | gravelight/world/barricade.gd:172-174 |
| Receipt on the HUD | `GLBus.bonus_awarded(player, kind, amount, label)` -> `Hud._on_bonus_awarded` | event_bus.gd:41; gravelight/ui/hud.gd:300, :725 |
| Banner | `Hud.show_banner(text, hold)` | hud.gd:606 |
| Signals a rule can listen to | `enemy_killed`, `enemy_killed_at`, `ammo_bought`, `crate_result`, `trap_activated`, `special_round_warning`, `player_downed`, `player_revived`, `round_started` | gravelight/autoload/event_bus.gd:7-9, :15-16, :31-32, :47, :58, :76 |
| World props for everyone | `NetMatch.spawn_dynamic`, `world_call` | net_match.gd:758-776 |

No public heal on `Player` (regen writes `hp` directly, player.gd:2719-2720) and `_stamina` is private (player.gd:292, :1190): both need a small setter. A timed see-through outline for teammates, a per-window spawn bias and a bleed-out pause other than "someone is reviving" (coop_state.gd:87-93) were not found: not verified to be absent, I did not read every file.

### 2.5 Host-judged request pattern (the model for "use")

| Fact | Evidence |
|---|---|
| Client -> host: `NetMatch.request_call(node, method, args)`; the node lists allowed methods in `net_callable()`; a `net_by_*` method gets the sender's pid prepended by the host | net_match.gd:703-713, :1214-1215 |
| `SquadSocial`: one node per match under the MapRoot on every peer; `request_*` (local checks) -> `_send` -> `net_by_*` (host checks identity, `block_reason(state_of(...))`, `_cooled`) -> `_relay` -> `_net_*` on every peer | gravelight/net/squad_social.gd:54-60, :101-127, :308-342, :391-401, :412-422, :471-493 |
| `_accepts(pid, kind)` refuses a bot pid and an unknown pid | squad_social.gd:471-476 |
| Its state rides the snapshot: `net_state()` / `apply_net()`, key `"ss"` | squad_social.gd:238-276; net_match.gd:1009-1011, :1030, :1474 |
| Capped numeric request precedent: `net_by_trick` (`TRICK_MAX 400`, `TRICK_GAP_S 0.25`), `net_by_bell_dome` (distance and every number clamped) | net_match.gd:1760-1840 |
| Host -> one owner: `notify_player(pid, op, args)` -> `_apply_op` (ops: hit, status, knock, down, inv, deny, revived, bleed, respawn, banner, intel, sfx2d, takedown ...) | net_match.gd:1318-1367 |
| Host -> everyone, bus signals: the `RELAY` list | net_match.gd:44-53 |

### 2.6 Practice, Classic Rules, carry, life cycle

| Fact | Evidence |
|---|---|
| `ProfileSave.practice` = no-progress map, or `EggMode.on()`, or `GLFeel.deviates()`, or an online lobby with cheats | gravelight/autoload/profile_save.gd:37, :1497; data/gravelight/progression.json:21-24 (`test_range`, `test_gym`) |
| Egg Mode: no profile progress, the match's own rewards still pay | gravelight/world/egg_mode.gd:15-16 |
| A headless run never writes the real profile | profile_save.gd:22, :553-560 |
| Classic Rules and Egg Mode of an online match come from the host's lobby on every peer | net.gd:1251-1260 |
| Campaign carry per player: `{pid, character, bot, inv, scrip, perks, bonus_slots, bonus_perk, perk_tiers, perk_sealed}`; `inv` keeps `g`/`t`/`tc` | gravelight/autoload/campaign.gd:197-225, :397-432 |
| Drop: the pid is held for `rejoin_grace_s` (60); a bot plays the slot with `{"kit": false}`; return -> `resync_peer` sends `{xf, inv, hp, downed, spec}` | net.gd:729-743, :1000-1019; net_match.gd:233-278, :301-368 |
| A late entrant can take a front-reserve bot's pid; kits cannot be sent in a match | net.gd:943-961, :1356-1363 |
| Down / bleed-out / respawn: `CoopState` on the host; `bleed_out` -> `clear_for_spectate`; `respawn_at` -> `reset_loadout` | gravelight/net/coop_state.gd:1-145; player.gd:3676-3709 |

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

| Flow | Path | Authority |
|---|---|---|
| A throw today | `_gather_intent` (player.gd:654-689) -> `close_quarters_tick` (:742) -> `weapons.tick` (:744) -> `_tick_grenade` / `_throw_tactical` (weapon_holder.gd:844-846) | The owner decides and spends; the host spawns the real gramophone from `_rpc_fx` and trusts the count |
| Inventory | owner `to_net()` -> `_check_inventory` (structural at once, ammo every 0.5 s) -> host `on_inventory` -> everyone | Owner-trusted |
| A host gift to an owner | `_forward_op` -> `player._forward(&"inv", ...)` -> `Net._rpc_op` -> `INV_OPS` whitelist | Host -> owner (weapon_holder.gd:597-602; net_match.gd:56-58) |
| A power-up | pickup `Area3D` monitors on the host only (powerup_pickup.gd:43) -> `PowerupManager.apply` -> `GLBus.powerup_collected` relayed | Host |
| A social ask | 2.5 | Host judges, every peer shows |
| Quest progress | every entry point in `QuestManager` is authority-gated; kills, flags, zones, items, buildables and holdout time feed it | Host (quest_manager.gd:326-721) |

What a world event can do to a quest step (the reach a consumable must not have):

| Reach | Evidence |
|---|---|
| `kill_condition` matches the enemy id only: no `by_player`, no weapon check; it completes, or fails the step with `conditions_unmet` by zone or flag | quest_manager.gd:539-576 |
| `kill_count` needs `by_player > 0`, optional weapon list, centre/radius, zone, flag | same |
| A `GameState` flag completes a waiting `flag` step (`on_flag`); power-ups set `deaths_door`, `clearance` | quest_manager.gd:615-652; powerup_manager.gd:375-406 |
| A holdout checks time and presence only | quest_manager.gd:685-721 |
| A blast rings `QuestBell.splash` (map01) and `inn_deep.blast` (map00) | explosion.gd |
| Blackout calls `kill_all(true)` -> `kill_silently()`; only `HomageBoss` overrides it (25% of max HP); a Foreman or Screamer dies outright and emits `enemy_killed_at` | powerup_manager.gd:390; gravelight/enemies/homage/homage_boss.gd:801-803; zombie.gd:3996-3999; gravelight/enemies/foreman.gd:681-682 |

Step types in the ten quest files, by a script walk of every dict with both `id` and `type` (approximate): flag 25, interact 11, collect 9, sequence 5, kill_condition 4, build 3, kill_count 2, cutscene 2, holdout 1, chase 1. The four `kill_condition` steps: `map01_requiem.json` `s4_key`; `map04_kuendigung.json` `s5_kranfuehrer`, `s7_bordwart`, `s13_testpilot`. Their enemy keys: not verified.

Seams for tests: `SquadSocial.test_bodies` (squad_social.gd:42), pure static rule functions (`block_reason`, `cooldown_left`), `PowerupManager` pure helpers (powerup_manager.gd:89-101), `WeaponBar.build_model(p)` (weapon_bar.gd:96-127), `Muster.clean` / `sanitize_kits` (static).

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause (order line) | Exists? | Evidence | What must be added |
|---|---|---|---|
| :59 a starting consumable slot | No | `Muster.clean` keeps only pistol and habits (muster.gd:198-210) | Kit keys for the pack, cleaned and clamped on the host; a store for the pack in the match |
| :60 a piece of equipment | Partly: one lethal, one tactical, both hard-typed | weapon_holder.gd:332, :770; zombie.gd:3293 | Either "equipment" = which of the existing two you start with (today's two habits), or new rows plus un-typing `_throw_tactical`, `_host_gramophone`, `bot_aim.throw_gramophone`, `_active_lure`, and the `"frag"` literals |
| :85 equip before, trigger during | No trigger | no action in input_defaults.json | One action, one intent key, one host-judged use, one pad chord |
| :87 about 20, three kinds | No | canon_tone.md:200-243 lists 30 concepts, "none checked against code" | A data table and a closed list of effect verbs (section 5) |
| :89 limited pack, cooldowns, no chaining | No | closest: `rj_charges` + `RocketJump.hud_text(charges, max, cd_left, pad)` (gravelight/player/rocket_jump.gd:82; hud.gd:546-548) | Host-side count and cooldown per pid |
| :90 none skips a step or trivialises a boss | No guard; Blackout already kills a Foreman | section 3 | A verb whitelist, a boss skip, two tests (section 8) |
| Rule 3: Classic Rules turns it off | Kits are already empty under Classic | muster.gd:318-319 | Nothing, if the pack is read from `Muster.match_kits`; the HUD cell hides when the pack is empty |
| :169 "a consumable used" smoke | No | tests_tooling_perf.md:157 names `smoke_u40_consumable` | Section 8 |
| :182 trailer shot | No | | A visible use: HUD cell, a banner or VO line, one world effect |
| :62 bots get loadouts | Bots get no Muster kit | weapon_holder.gd:181-184 | First build: bots carry no pack (bots.md:200); the host entry point takes a pid so a brain can call it later |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

| Need | Attach here | Why |
|---|---|---|
| The action | A row in input_defaults.json plus a row in `MenuSettings.ACTION_NAMES` (menu_settings.gd:11) | Rebinding, prompts and overrides then work unchanged |
| The press | A new key in `_gather_intent()` beside `"tactical"` (player.gd:675); add it to the zero lists at :3620-3621 and :639 | The down, body-shield and `action_block` (:684) gates come for free; a new key is NOT zeroed unless added |
| The pad chord | A static reader in the style of `CloseQuarters.pad_chord(intent)` with its numbers in data; it must clear the second button's own intent key | InputMap has no chords (close_quarters.gd:483); the ballot's View + D-pad up/down (extraction_ballot.gd:60-63) leaves View + D-pad right unused |
| The match object | One node per match under the MapRoot, made beside `SquadSocial.attach(self)` (map_root.gd:221), same name on every peer, with `net_callable()` and a `net_by_use(pid, id)` (NEW names) | Copies a tested pattern: host judges the sender, state, cooldown; a forged id is refused |
| Pack and cooldown store | On that node, keyed by pid: remaining count per item and one cooldown end time; filled on the host from `Muster.kit_of(pid)` after `Muster.begin_match` (map_root.gd:179) | Survives a down, a respawn (`reset_loadout` does not touch it), a drop and a rejoin, because the pid is held (net.gd:736-739) |
| Replication | `net_state()` / `apply_net()` on the node and one new key in `_send_state` (net_match.gd:1015-1031), read in `on_state` (:1391-1479) | A rejoined or spectating peer sees the truth on the next snapshot; `"ss"` is the precedent |
| Kit keys | `Muster.clean` (muster.gd:198-210) and `sanitize_kits` (:302-309): keep known ids only, clamp the pack size and per-item count to data | Otherwise the key is silently dropped |
| Effects | A closed `match` over verb names in one script; each verb calls only primitives of 2.4 | Makes the guard test a data walk |
| Timed squad effects | A timer dict in the node's `net_state()`, drawn by a second list in `powerup_hud.gd` or its own label column | Reuses the "NAME  secs" readout players know |
| Stat layers | For a timed bonus on a number: a third multiplier beside `PerkManager.stat` and `Muster.mult` at the read site (e.g. revive_point.gd:45, player.gd:2719) | `PerkManager.stat` has no buff layer (perk_manager.gd:190-199) |
| The HUD slot | A cell in `WeaponBar.build_model` after the tactical cell (weapon_bar.gd:120-127); `_draw` already draws any non-gun kind as a small icon with `ammo` text, `grey`, and a text fallback when the icon is missing (:238-264, :286-293) | No draw code; count in `ammo`, grey while cooling |
| Corner HUD mode | Beside `_nade_label` / `_rocket_label` (hud.gd:226-245, :540-548) | Same "count, cooldown, key hint" form as the rocket jump |
| One signal | A new `GLBus` signal for "used" (NEW), added to `RELAY` (net_match.gd:44-53) | Stats (stats_after_action.md:205), VO, challenges and the trailer all hang on it |
| Owner's stock | Host accepts -> `notify_player(pid, op, args)` with a new op in `_apply_op` (net_match.gd:1318-1367) -> the owner notes the use in `ProfileSave.cur_match` (profile_save.gd:1498-1510) and the stock is debited at the match commit | The profile is owner-side; the commit already skips practice |
| Campaign carry | A key in `Campaign.serialize_player` (campaign.gd:197-216), restored on the authority in `on_players_spawned` (:397-423) | Otherwise the pack refills on every map |
| Bots later | The brain calls the same host function directly (bots run on the authority, as `throw_gramophone` does, bot_aim.gd:650-667) | No second code path |

Candidate effects against what exists (ids from canon_tone.md:200-243; "new" = no primitive found):

| Id | Built from | New code | Reach to a quest step or a boss |
|---|---|---|---|
| T1 window jam | `barricade.fortify()` (barricade.gd:172) | a timed un-jam; whether `fortify` emits `board_repaired`: not verified | none seen |
| T2 lamp toward a special | `active_zombies()` + `is_boss` | local HUD arrow | none (read only) |
| T3 no sway | sway code not read | not verified | none |
| T4 ammo refund | `ammo_bought`, `enemy_killed` weapon id, `grant_raw` | a small rule | kills are the player's own: no new reach |
| T5 window avoided | no per-window bias found | new; also rename: `blackout` is a power-up id (powerups.json) | changes spawn flow: check holdouts |
| T6 trap reset | `trap_activated` (event_bus.gd:76); trap cooldown field not verified | not verified | traps kill: same as today |
| T7 special warning | `special_round_warning(kind)` (event_bus.gd:9) | early call: not verified | none |
| T8 longer revive reach | revive time at revive_point.gd:45; reach not verified | not verified | none |
| T9 knife reach | melee.json; not read | not verified | melee kills with the same weapon id: none new |
| T10 stamina refill | `_stamina` private (player.gd:292) | a setter | none |
| S1 outlines + bleed pause | none found | new; `CoopState.tick` has one pause reason (coop_state.gd:87-93) | touches the co-op life cycle |
| S2 pull the dead to the ringer | a `Gramophone` in group `lures` | a no-blast flag (gramophone.gd:80-88 always detonates) | a lure makes a holdout easier; bosses' lure behaviour not verified |
| S3 paired reload | reload stat key not verified | not verified | none |
| S4 shared hat | `enemy_killed` + `grant_raw` | a small rule | Scrip only |
| S5 weak points | none found | new | must skip `is_boss` |
| S6 lantern revive | third multiplier at revive_point.gd:45; `spawn_dynamic` | props | none |
| S7 wave countdown | snapshot `"r"` has `to_spawn`, `alive` (net_match.gd:1016-1017) | a HUD line | none |
| S8 rise after 20 s | `respawn_dead`, `_on_round_started_host` (net_match.gd:931-948) | changes when the dead return | highest risk: changes the lose condition |
| S9 soup heal | no public heal; a remote body's hp is the owner's | a setter + an `_apply_op` op | none |
| S10 flare light | a light | no shadows (see 6) | none |
| Y1 doormat | `stun()` through `_can_interrupt` | an area on the host | bosses already refuse |
| Y2 polite grenade | `_tick_grenade` (weapon_holder.gd:1714+), grenade.gd | a flag on the next frag | a frag blast, as today |
| Y3 hats | zombie_body cosmetics | new; per-zombie mesh | hit boxes must not change; cost on the web build |
| Y4 crate refund | `crate_result` (event_bus.gd:58) + `grant_raw` | a small rule | none |
| Y5 spoon | `enemy_killed` weapon id | Scrip rule; keep the weapon id unchanged | a changed id would break `kill_count` weapon lists |
| Y6 loan | `grant_raw` +500; the earn path (`Economy.award`) not read | a debt hook: not verified | none |
| Y7 thrown pierogi | `stun()` in a radius; a thrown body like grenade.gd | no blast | bosses refuse |
| Y8 sugar lump | horse code not read | not verified | horse bosses exist (test_horse_boss.gd): must never target one |
| Y9 whistle | `stun(1.0)`; a gesture relay (`_net_gesture`, squad_social.gd:503) | small | bosses refuse |
| Y10 postcard | none in the match | after-action only | none |

Cheapest twenty to build from what exists: T1, T2, T4, T7, T10, S2 (no blast), S4, S6, S7, S9, Y1, Y2, Y4, Y5, Y7, Y9, Y10, plus three of T3/T6/T8/T9/S3 once their read sites are confirmed. S1, S5, S8, T5, Y3, Y8 need new systems.

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

1. **Owner-trusted inventory.** A count kept on `WeaponHolder` is whatever the client says (net_match.gd:476-481) and the host never checks the tactical count before spawning (:686-700). A pack kept there could be chained by a modified client; this is the main reason to keep it on the host.
2. **Respawn refills the holder.** `reset_loadout` re-applies the Muster kit (weapon_holder.gd:671-679). A pack on the holder would refill on every death.
3. **Blackout is the anti-model.** `PowerupManager.apply(&"blackout")` deletes a Foreman or a Screamer and can complete or fail a `kill_condition` step (section 3). No effect may call `apply`, `kill_all`, `kill_silently`, `QuestManager.*`, `give_item`, `summon_boss`, `spawn`/`force_drop` of a power-up, or `GameState.set_flag` (gravelight/autoload/game_state.gd:233) with a flag a quest file names.
4. **`is_boss` is a class list** of four (close_quarters.gd:217-218). Whether horse bosses, the U33 bosses and the Kielholer are covered by it or by the `bosses` group (quest_manager.gd:781-790): not verified. The boss skip should test both.
5. **Blasts ring egg parts** on map00 and map01 (explosion.gd). No consumable should make its own blast; Y2 only changes how an existing frag is thrown.
6. **The egg guard.** Rewards for egg steps (order :88) must be paid from outside the quest files (challenges_medals_cards.md:268); the "used" hook must not be a quest action. `ChalkRules.egg_data()` (gravelight/net/chalk_rules.gd:21-41) already derives every egg group, class and property from the quest data: a placed item (T1, T5, S6, Y1) can reuse `ChalkRules.verdict` to refuse an egg surface without a second list.
7. **UPDATE 39 files.** A sound-based item near the bell egg (S2; canon_tone.md:189, :220) must not call `QuestBell` or share its group. Nothing in this area needs perk_layout.json, the joined map or flight code. In the jet the weapon tick is skipped (player.gd:743): the use must be refused while `carry != null` or a jet-only key that shares the binding would fire both.
8. **Pinned bindings.** `test_mark_orders.gd:342-351` (nothing else on D-pad up or mouse middle), `test_t294_rocket_man.gd:220-228` (only two actions on D-pad left), `test_u27_assist.gd:555-569` (jet actions off D-pad up/left), `test_t350_review_fixes.gd:140-143` (the `_doc` sentence appears once). A pad chord read in code adds no InputMap binding, so none of these change; a new pad button would.
9. **Polling ignores "handled".** `_gather_intent` polls `Input` (player.gd:674-675); the ballot's `set_input_as_handled` (extraction_ballot.gd:66) does not stop a polled action. Do not put the default on 5 or 6.
10. **Last stand.** A new intent key is live while downed unless added to the zero list (player.gd:3620-3621). The host must also refuse a downed, dead or spectating sender (`SquadSocial.block_reason`, squad_social.gd:101-110).
11. **Late entrant and dropped player.** A front-reserve entrant has no kit (net.gd:949-958, :1356-1363): it gets no pack. A dropped player's bot must not spend the pack (`_make_bot ... {"kit": false}`, net_match.gd:263-278).
12. **The real profile.** Stock is a new profile key (owned by the profile/store notes). Debit only at the match commit, never in a probe; headless runs are already redirected (profile_save.gd:553-560). `practice` is also true when `GLFeel.deviates()` (:1497): see 7.6.
13. **Snapshot size.** `pack_world` compresses from 640 bytes and has a 1180-byte payload line for the joined world (gravelight/net/snapshot_budget.gd). Send the pack key only when non-empty: `{pid: [counts, cooldown_left]}`.
14. **Performance and the web build.** One pass over `active_zombies()` per use is fine; no per-frame scans for timed effects. S10 and S6 lights must not cast shadows (omni shadows were the Map 0 frame cost). Y3 adds a mesh per zombie.
15. **`PowerupManager._timers` is shared state** read by the HUD and the snapshot (net_match.gd:1023). Do not add consumable timers to it: `_end_effect` and `is_timed` assume power-up ids.
16. **Gameplay timings.** A chord on LB + RB would need a delay on the tactical press (it throws on `just_pressed`, player.gd:675): that changes an existing input's timing. Avoid.

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 7.1 | Where the pack lives | (a) a second tactical-style slot on `WeaponHolder`; (b) a host-side store on a per-match node | **(b)**: the holder is owner-trusted and refills on respawn (hazards 1, 2) |
| 7.2 | Keyboard default | (a) digit 7; (b) a jet-only letter (I/K/L/M) shared with an on-foot gate; (c) no default | **(a)**: it collides with nothing and no binding test needs a new exception; it is rebindable |
| 7.3 | Pad | (a) View held + D-pad right, read in code; (b) a third hold wheel; (c) no pad default, like the gesture wheel | **(a)**: the ballot already teaches "View + D-pad", and only `alt_fire` has to yield while View is held |
| 7.4 | Choosing among items in the pack | (a) tap uses the first ready item in pack order; (b) hold opens a small wheel; (c) one item type per match | **(a)** for the first build: one press, no new UI; the pack order is set in the loadout screen |
| 7.5 | Cooldown shape | (a) one shared cooldown per player after any use; (b) per item; (c) shared plus a per-round cap | **(a)**: it is the direct reading of "so nobody can chain them" and is one number to replicate |
| 7.6 | Practice and Egg Mode | (a) the pack works and stock is not debited; (b) the pack is off; (c) debited as normal | **(a)**: practice already writes nothing to the profile, and the effects cannot touch a step by rule. Flag: a changed feel preset also means practice |
| 7.7 | Bleed-out and respawn | (a) the pack stays as it was; (b) refills; (c) lost | **(a)**: a death should not be a refill, and losing it punishes twice |
| 7.8 | Campaign carry | (a) the pack carries, no refill on arrival; (b) a fresh pack per map | **(a)**: otherwise an exfil is a refill; matches `apply_match_start`'s "never on a campaign arrival" (map_root.gd:202) |
| 7.9 | Equipment (:60) | (a) the slot chooses between the existing frag and gramophone starts (the two habits become the slot); (b) add new lethal/tactical rows | **(a)** now: (b) means un-typing four call sites and the `"frag"` literals for little first-build gain |
| 7.10 | Who may be affected by a squad-wide item | (a) everyone alive incl. bots; (b) humans only | **(a)**: bots are squadmates in every other system; they just do not trigger items yet |
| 7.11 | Does the host verify a peer owns its stock | (a) trust, clamp to pack size and known ids; (b) a server check | **(a)**: the same trust the host gives rank today (muster.gd:302-309); the clamp bounds the damage |
| 7.12 | Used while downed | (a) refused; (b) allowed for squad items | **(a)**: it matches the gesture rule and keeps the last stand simple |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

Covering the neighbours today (test counts by `grep -c '^func test_'`, bodies not read): test_muster.gd 18, test_squad_social.gd 34, test_coop.gd 23, test_powerups.gd 7, test_egg_mode.gd 11, test_chalk_rules.gd 8, test_mark_orders.gd 29, test_u27_assist.gd 25, test_u25_controller.gd 5; also test_u25_weapon_bar.gd, test_campaign.gd, test_online.gd, test_powerup_bag.gd, test_milestones.gd. Smokes present: smoke_muster, smoke_weapon_bar, smoke_coop (+ perks, shield, takedown), smoke_egg_mode, smoke_milestone_r5, smoke_store, smoke_squads, smoke_webrtc. None touches a consumable.

New, for this area:

| Test | Asserts |
|---|---|
| Data walk | every item's verb is in the closed list; no verb or argument names a banned call or a quest flag; names unique; about 20 rows in three kinds |
| Host judge (pure, with `test_bodies`-style seam) | refused: unknown id, count 0, cooling, downed, dead, spectating, carried, bot pid over the client path, Classic Rules; accepted once then cooling |
| Quest guard | with every quest loaded and each step open in turn, using every item leaves `hash([QuestManager._state, QuestManager.checkpoints])` unchanged (the expression at net_match.gd:1033) |
| Boss guard | a Foreman, a Screamer and a HomageBoss keep their HP and state after every item |
| Kit | `Muster.clean` keeps the pack keys; `sanitize_kits` drops unknown ids and clamps size; Classic gives an empty pack |
| Life cycle | a respawn does not refill; a campaign round trip keeps the remaining count; a rejoin reads the count from the snapshot |
| Practice | a practice match leaves the profile stock unchanged |
| Bindings | the action exists and is in `ACTION_NAMES`; its key is on no other action; the existing pins (hazard 8) still pass |
| HUD model | `build_model` adds the cell only with a non-empty pack; `grey` while cooling |
| `smoke_u40_consumable` (:169) | offline on map00: a kit with a pack -> use -> the effect is observable -> count down -> a second press inside the cooldown is refused -> one RESULT line |
| Two-peer | a client's use is judged on the host and the client's HUD count follows the snapshot (extend the smoke_coop family or the order's two-peer progress smoke) |

## 9. Open questions for the lead

1. Is "a piece of equipment" (:60) meant to be new items, or the choice of what the lethal/tactical slots start with? 7.9 assumes the second.
2. Pack size and where it grows: fixed, or by level like the habit slots (muster.json `slots`: rank 1/10/25 -> 1/2/3)?
3. May a practice match caused only by a changed feel preset (profile_save.gd:1497) use the pack for free (7.6)?
4. Is a default on digit 7 acceptable to the owner, given the thumb-button setup noted in input_defaults.json:186?
5. Should Blackout's kill of a Foreman or Screamer (an existing behaviour, not UPDATE 40's) be logged as a pre-existing finding, or left alone? It is outside this order but it is the exact failure :90 forbids.
6. S8 (the dead return mid-round) changes the lose condition: in or out of the first twenty?
7. Which note owns the profile key for stock and its migration: profile_save.md or store_coupons.md? This note assumes "not mine".
