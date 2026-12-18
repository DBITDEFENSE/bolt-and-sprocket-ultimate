# UPDATE 40 audit: perks (data, tiers, the manager, trigger effects, machines)

Read-only audit of checkout `.wt/u40-00` at `cfb03e510` (branch `u40-00`). Serves A3, the A1 "start with one perk" slot, rules 1 and 3. Paths are relative to the checkout root. "nv" = not verified.

## 1. Files read (path, lines)

| File | Lines | How |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| data/gravelight/perks.json | 791 | whole |
| gravelight/autoload/perk_manager.gd | 1521 | whole (3 chunks) |
| gravelight/world/perk_machine.gd | 1161 | whole (3 chunks) |
| gravelight/ui/perk_hud.gd | 105 | whole |
| gravelight/ui/perk_cap.gd | 294 | whole |
| gravelight/player/muster.gd | 401 | whole |
| gravelight/progression/store_armory.gd | 39 | whole |
| gravelight/tests/unit/test_u25_perk_hooks.gd | 150 | whole |
| gravelight/autoload/profile_save.gd | 2317 | parts: 14-30, 60-76, 150-242, 300-312, 410-470, 1430-1446, 1516-1530, 1686-1698 |
| gravelight/net/net_match.gd | 1840 | parts: 878-888, 1012-1024, 1406-1444 |
| gravelight/maps/map_root.gd | nv | parts: 198-206, 436-450, 556-569 |
| gravelight/world/campaign.gd | nv | parts: 198-218, 438-464 |
| gravelight/ui/pause_menu.gd | nv | part: 470-612 |
| gravelight/autoload/powerup_manager.gd | nv | part: 258-292 |
| gravelight/bots/bot_squad.gd | 1594 | parts: 205-235, 262-290, 310-335, 372-380 |
| gravelight/bots/bot_economy.gd | 1038 | parts: 402-412, 462-502 |
| gravelight/world/map_companion.gd | 894 | parts: 546-566, 589-600 |
| gravelight/tools_src/egg_guard.gd | 60 | lines 1-40 |
| docs/DECISIONS.md | nv | entries T-075, T-081, T-105, T-121, T-129, T-141, T-174, T-186, T-320 |
| docs/gravelight/PERKS_LORE.md | 1244 | headings only |
| data/gravelight/perk_lore.json (414), machine_lore.json (652), muster.json, bots.json, ai/economy.json, store.json, audio.json | | keys and shapes by script, not prose |
| data/gravelight/perk_layout.json (64), front_cabinets.json (9) | | top-level keys only (UPDATE 39's, off limits) |
| Call sites of `PerkManager.*` and of every effect key | | `git grep` over all `.gd` outside tests and tools |

Not read: player.gd, weapon_holder.gd, bot_aim.gd bodies (only the cited lines), jakub_companion.gd, front_cabinet.gd, perk_layout.gd, docs/STORE.md beyond a perk grep (no hits).

## 2. What exists today

### 2.1 The fifteen tonics (data/gravelight/perks.json:6-761)

Top level: `cap` 6, `classic_cap` 4 (perks.json:3-4), `drink_seconds` 1.2, `solo_self_revives` 3 (762-763), `upgrades` block (764-790). Row keys: `name desc cost [cost_coop] needs_power [solo_no_power] effects color [neon] abbr shape sign tiers{"2","3","4": name cost desc effects}`. A tier's effects merge over the base, same key wins (`effects_for`, perk_manager.gd:619-629).

| id | Name | Cost I / II / III / IV | Base effect (keys) | II | III | IV (permanent) |
|---|---|---|---|---|---|---|
| ironhide_stout | Ironhide Stout | 2500 / 3500 / 7000 / 15000 | max_health 275, shield_health_mult 1.5 | Riveted Hoops: 330 hp, regen_delay_mult 0.6 | Sunday Best: iron skin 2 s under 30% hp, 40 s cooldown | Cast Iron: once a round a fatal hit leaves 1 hp + 3 s |
| second_wind | Second Wind Schnapps | 500 (co-op 1500) / 2500 / 5000 / 15000 | revive_speed_mult 2.3, solo_self_revives 3 | Breathe Again: 2.9, revived +30% speed 5 s | Nurse's Count: revived 3 s invuln, 4 m stagger | Second Sunrise: revive x60, 5 s, solo refill every 10 rounds |
| trigger_tonic | Trigger Tonic | 3000 / 4000 / 7500 / 13000 | reload_time_mult 0.45 | Shift Quota: 0.4, swap 0.6 | Fresh Clip: +30% damage 2 s after reload | Live Rounds: 6 shock rounds x1.6 from a mag at 34% or less |
| twin_barrel | Twin Barrel Bitters | 2000 / 3000 / 6500 / 13500 | fire_rate_mult 1.5 | Major's Moustache: 1.6, recoil 0.7 | Both Barrels: ammo_save_chance 0.25 | Brace of Barrels: every 10th bullet hits twice |
| marathon_malt | Marathon Malt | 2000 / 3000 / 6000 / 12000 | unlimited_sprint, move 1.1, climb 3.0 m, shove free, dive_getup 0.7 | Running Home: 1.13, sprint_out 0.35 | Vreni's Step: sidestep a swipe every 8 s + boost | Through the Crowd: sprint knockdown 1.4 m |
| hawkeye_brandy | Hawkeye Brandy | 1500 / 3000 / 6500 / 12000 | sway 0.45, ads 0.7, head_damage_mult 1.4 | The Owl: headshot kill refunds 1 round | Sowa's Patience: aimed shot after 1.2 s x1.75 | Long Count: headshot kill chains 0.5x within 15 m |
| packmule_porter | Packmule Porter | 4000 / 4500 / 8500 / 15000 | weapon_slots 3, grenade_bonus 1 | Ammer's Ledger: ammo half price, +2 grenades | Training Load: 20% reserve + grenade a round | Quartermaster: 30% + full mags |
| blastproof_bock | Blastproof Bock | 2000 / 3000 / 6500 / 13000 | own-blast and fall immune, slide/dive shockwave 450 / 3.3 m | Liability Waiver: blast heals 25, 675 | Demolition School: scales with round, stagger, 3.8 m | Sapper's Pride: x2, 5 m, kills crawlers |
| overclock_cordial | Overclock Cordial | 2500 / 3500 / 7000 / 14000 | reload burst (11 `overclock_*` keys) | Live Wire: 2 s cooldown, 3 arcs | Aftershock: second ring at 75% spent | Dynamo: 1.5 s, full second ring from 40% |
| skyhook_sekt | Skyhook Sekt | 2500 / 3500 / 7000 / 12500 | air control, 1 air hop, safe landing, climb 3.5 m | Thermal | Stall Turn: landing stomp 2.5 m | Kite String: 2 hops, 4 m stomp |
| magpie_mead | Magpie Mead | 3000 / 4000 / 8000 / 13000 | kill drops 12% / 18% head or melee | Scavenger: 18% / 26%, 2 mags, salvage x2 | Pawn Shop: shared, every 25th a power-up | Treasury: 25% / 35%, every 12th |
| ledger_lager | Ledger Lager | 3000 / 4000 / 7500 / 14000 | scrip_earn_mult 1.2 | Compound Interest: bank +2% | Insider Rate: 10% off, marke_tip 15 | Golden Parachute: 5% a clean round, severance |
| rocket_man | Rocket Man | 2500 / 3500 / 7000 / 13000, no power | blasts x1.3 dmg x1.25 radius, blast jump, Rocket Jump (1 charge, 8 s) | Range Safety: stagger, 6.5 s | Burn-Through: ignite, 2 charges | Brennschluss: x1.5, V2 immune, 4.5 s |
| cutthroat_kirsch | Cutthroat Kirsch | 2500 / 3500 / 7000 / 13000 | melee_damage_mult 1.5, swing 0.8, lunge | Bloodletting: heal 25, bleed | Two Throats: cleave +1, shove knockdown | Last Rites: execute under 25%, terror 4 m |
| mole_rat_rum | Mole Rat Rum | 2000 / 3000 / 6000 / 12000 | crawl x1.5 below ground, dust_guard, dig | Ear to the Ground: one_frag, crack_m 12, tremor_m 6 | Tunnel Rat: grab_break 0.5, dig_pistol | Burrow: 4 m, 20 s |

`upgrades` (perks.json:764-790): `needs_power` true, `max_tier` 4, `min_round` {2: 8, 3: 15, 4: 15}, `meta_gate` true, `mastery` {per_kill 1, per_round 20, unlock {2: 250, 3: 1200, 4: 1200}}, `marks` {II, III, IV}, `permanent_tier` 4, `discount_token_mult` 0.5. The word "upgrades" in this file already means the in-match tiers.

### 2.2 PerkManager (autoload, gravelight/autoload/perk_manager.gd)

Signals: `second_wind_retired` (45), `overclock_triggered(player, spent)` (47), `perk_tier_changed(player, perk_id, tier)` (49), `perk_proc(player, perk_id, effect)` (51), `award_given(player, source, result)` (855). GLBus: `perk_bought`, `perk_denied`, `perks_lost`, `perks_changed`, `overclock_burst`, `magpie_drop`, `self_revive` (event_bus.gd:33, 51-56, 84).

Match state, all cleared by `reset_match()` (103-129): `_owned`, `_bonus_slots`, `_bonus_perk`, `_slotless`, `_overshield`, `_base_cap`, `_tiers`, `_kept_tiers`, `_sealed`, `_until` ("pid:key" timed windows), `host_unlocks`, `peer_unlocks`, `discount_tokens` (57-90, 645).

| Group | Functions (line) |
|---|---|
| Ownership | `owned` 156, `has_perk` 160, `grant(player, perk, quiet)` 263, `grant_all` 286, `remove` 298, `grant_bonus` 356, `grant_slotless` 387, `seal` 309, `on_player_downed` 417, static `kept_on_down` 439, `try_self_revive` 328 |
| Cap and price | `base_cap` 166, static `data_cap(classic)` 173, `cap_for` 180, `add_bonus_slot` 184, `capped_count` 377, `price` 219, `needs_power` 223, `can_buy` 230, `buy_for` 247 |
| Query | `stat(player, key, default)` 190 (last owned perk with the key wins), `stat_max` 204, `effects_for(perk, tier)` 619 (cached in `_fx_cache`), `perk_data` 148, `tier_data` 614 |
| Tiers | `tier_of` 603, `tiers` 610, `max_tier` 568, `permanent_tier` 573, `is_permanent` 578, `permanent` 583, `can_upgrade` 777, `upgrade_for` 798, `set_tier` 955, `top_tier` 812, `raise_all_tiers` 823, `tier_price_for` 661 |
| Mastery (profile) | `mastery` 689, `add_mastery` 693, `mastery_needed` 685, `tier_unlocked(perk, tier, pid)` 705, `unlocked_tiers` 725, `set_peer_unlocks` 740, `meta_gate_override` 84 |
| Free awards | `award_free` 901, `award_tier` 905, `award_options` 897, `award_text` 942 |
| Trigger plumbing | `_proc` 996 (signal + first-of-match `PERK_PROC` line), `note_proc` 1003, `_open_window` 992, `_active` 988, `_boost` 1196 |
| Effect hooks | `filter_hit` 1161, `shot_mult` 1210, `shot_is_shock` 1236, `round_saved` 1246, `on_bullet_kill` 1254, `reload_finished` 1290, `overclock_reload` 493, `hop_stomp` 1019, `blast_heal` 1311, `explosive_mults` 1321, `explosive_after` 1328, `blast_jump` 1351, `slide_shock_damage` 1374, `slide_hit` 1383, `resupply` 1434, `_tick_knockdown` 1467, `_on_player_revived_tiers` 1500, Magpie 1048-1139 |

### 2.3 Trigger presentation that exists (the base for A3's "own look and sound")

| Perk | `perk_proc` effect names (line) | VFX / SFX today |
|---|---|---|
| ironhide_stout | last_stand 1184, iron_skin 1192 | none beyond the HUD cap pop |
| second_wind | refill 1461, revive 1521 | none |
| trigger_tonic | shock 1297 | none |
| twin_barrel | double 1230 | none |
| marathon_malt | dodge 1177, knockdown 1494 | none |
| hawkeye_brandy | patience 1218, refund 1263, chain 1285 | chain: `Effects.tracer` 1283 |
| packmule_porter | resupply 1445 | none |
| blastproof_bock | blast_heal 1316 | none |
| overclock_cordial | aftershock 556, arcs 1417 | `Effects.static_burst` + `perk_overclock_burst` 550-552 |
| skyhook_sekt | stomp 1043, hop (player.gd:993) | `Effects.explosion` + `perk_skyhook_stomp` 1041-1042; `perk_skyhook_hop` |
| magpie_mead | drop kind via `magpie_taken` 1138 | `perk_magpie_drop` 1132, `perk_magpie_pick` (audio.json) |
| rocket_man | blast_jump 1363, rocket_jump (player.gd:3895) | launcher sound (player.gd:3896) |
| cutthroat_kirsch | execute, knife_kill, terror (cutthroat.gd:86, 107, 138) | nv |
| ledger_lager, mole_rat_rum | no proc | cabinet tally drum only (perk_machine.gd:526-532) |

The only universal reaction is the HUD cap pop: `perk_hud.gd:49-54` scales the cap 1.6x for 0.25 s (95-99). Seven emit sites call `perk_proc.emit` directly and skip the VO line (556, 1218, 1230, 1263, 1285, 1417, 1445). `perk_proc` is not networked (no hit for `perk_proc` or `note_proc` under gravelight/net or autoload/net.gd).

### 2.4 Profile keys

| Key | Where | Note |
|---|---|---|
| `perk_mastery` {perk_id: points} | perk_manager.gd:689-698 | created lazily by `add_mastery`; NOT in `new_profile()` (profile_save.gd:160-178) nor `v4_defaults()` (183-204), so `shape_error` (457-) never type-checks it |
| `egg_rewards.map01_requiem` / `map01_perk_slot_5` | profile_save.gd:1521-1526 | +1 tonic slot on Kaltenbrunn; co-op via roster `egg_slot` (map_root.gd:443-448) |
| `stencil_hint_shown` | perk_machine.gd:756-758 | UI hint flag |
| `muster` {character: {pistol, habits}} | muster.gd:9, profile_save.gd:208-212 | the existing out-of-match kit |
| `store`, `tokens`, `weapon_xp`, `challenge_board` | profile_save.gd:178, 195-201 | earned currencies and tracks already saved |

`CURRENT_VERSION` is 6 (profile_save.gd:8); migrations step 1 to 6 (221-239).

**"Permanent" tier IV does not persist in the profile.** T-129 (DECISIONS.md:642) makes a tier IV tonic survive downs inside one match (`on_player_downed` 426 keeps `sealed + permanent`) and the campaign carry (campaign.gd:214, 453-457). `reset_match()` clears `_tiers` (116). Only mastery points persist.

### 2.5 Machine, HUD, bots, companions

- `PerkMachine` (class, extends Interactable, perk_machine.gd:1-2): `get_prompt` 78, `_upgrade_prompt` 100, `interact` 140, `_brew_tier` 190, `sell_to_companion` 167, `_tier4_flourish` 211 (sting `perk_tier4_sting`, gold light, punch; mirrored 206), `_play_jingle` 588, `_cab_dispense` 1024, `hold_changed` / `net_by_unlocks` 120-130. Group `perk_machines` (39).
- HUD: `perk_hud.gd` row of `BottleCap` for `shown_pid()` (38-41); `PerkCap.draw_cap(ci, c, r, perk, is_bonus, f, alpha, tier, dim)` (perk_cap.gd:112) is the single cap renderer: brass crimp at II, gold at III, thick gold rim at IV (136-153), gold ring + star for a bonus or sealed perk (134, 188). Also used by pause_menu.gd:505-512 and 534-542, coop_hud.gd:265-271, bot_plates.gd:155-185, perk_machine.gd:946-971.
- Pause LOADOUT tab: `perk_row`, `perk_line`, `perk_where` (pause_menu.gd:521-606) list every tonic with tier, mastery and price.
- Bots: spawn kit `[ironhide_stout, second_wind]` restored after a down, one bonus perk outside the cap (bot_squad.gd:209-231), late kit (round 25, tier 3) and round-30 kit (all tonics), all in data/gravelight/bots.json; buying order `perk_plan` and `perk_upgrades` in data/gravelight/ai/economy.json (bot_economy.gd:474-500). Bots skip the mastery lock (`can_upgrade` 791).
- Companions buy at the machine with the human's Scrip (`sell_to_companion` 167; map_companion.gd:551-565); armour tonics change their damage taken (589-593).

### 2.6 Lore data

perk_lore.json `perks` has 16 rows (the 15 tonics + `fine_print_fernet`): `name plan_name plan_id human human_story panel`. machine_lore.json `maps` has 7 maps, built from docs/gravelight/PERKS_LORE.md (per-map `perk.<id>` sections from line 197). Read by `FinePrintReader.lore` and `MachineLore.plate` (perk_machine.gd:95, 625).

## 3. How it is wired

Match start order in `MapRoot._ready`: `Muster.begin_match` (map_root.gd:179) -> players spawn (`Muster.apply_start_kit`, weapon_holder.gd:177) -> `Muster.apply_match_start` (202) -> `PerkManager.reset_match()` (204) -> `Campaign.on_players_spawned` (205) -> `GLBus.match_started` (226) -> PerkManager builds the HUD (132-138), ProfileSave applies the egg slot (1521-1526), BotSquad assigns bonus perks (bot_squad.gd:102).

Authority:

| Thing | Who decides | Evidence |
|---|---|---|
| Grant, tier, seal, award, buy | host only (`Net.is_authority()` guards) | perk_manager.gd:248, 264, 310, 799, 911, 956 |
| `_owned`, `_bonus_slots`, cap, `_tiers`, host unlocks, `_sealed`, Second Wind state | host -> clients in the state snapshot keys `pk bs cb pt sw` | net_match.gd:1017-1021, 1412-1441 |
| Mastery gate in co-op | host's profile OR the buyer's own; client sends `unlocked_tiers()` on hold | perk_machine.gd:120-130, perk_manager.gd:705-748; "trusted like a client's hits" (DECISIONS.md:998) |
| Hit filter, shot multiplier, reload hooks | the owning peer (local player), bots on the host | player.gd:3526-3533, perk_manager.gd:1158, 1421 |
| Area effects on zombies (Overclock, knockdown, revive stagger, Magpie drops, headshot chain) | host | 1087, 1258, 1469, 1511 |
| Mastery earning | local profile only, tracked matches, not god mode | 751-769 |
| Classic Rules | the host's value, pushed to every peer's `GLSettings.values` at match start and restored after | net.gd:1239-1275 |
| Kits from outside the match | each peer sends `Muster.profile_kits()`; host runs `sanitize_kits` (shape only, rank trusted) | net.gd:765-778, 1347-1352; muster.gd:302-309 |

Classic Rules inside perk code today: cap 4 (166-177), `can_upgrade` returns `&"classic"` (778-779), `raise_all_tiers` returns 0 (824), `award_tier_options` empty (880). Outside: Muster off (muster.gd:318), store weapons off (store_armory.gd:17), bot bonus, late and round-30 kits off (bot_squad.gd:285, 378). There is no shared predicate: `GameState.traits_enabled()` (game_state.gd:200), `Muster.classic_rules()` (muster.gd:333) and inline `GLSettings.values.get("classic_rules")` reads coexist.

Test and headless seams: `meta_gate_override` (84), `award_rng` (858), `magpie_rng` (1051), `overclock_clear_cooldown` (513), `clear_tier_timers` (1148), `buy_for` / `upgrade_for` by pid, pure statics (`data_cap`, `kept_on_down`, `cost_for`, `overclock_*`, `stomp_damage`, `magpie_*`, `double_hit`, `blast_jump_velocity`, `absorb`, `discounted`). Headless runs save to `user://_headless_profile.json` (profile_save.gd:22, 71-72). Dev console: `perk_mastery <id|all> <points>` (dev_console.gd:174).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A3: upgrade each perk from the menu along a short track | No. No menu screen, data or profile key for an out-of-match perk track | no `menu_perk*` under gravelight/ui; store.json item kinds are camo, outfit, stamp, chalk, bundle, weapon | a track table per tonic, a profile key, a Perks screen, a purchase path |
| A3: bought with what I earn by playing | Partly: three earned stores exist | Coupons `StoreWallet.balance/credit/debit` (store_wallet.gd:53-86), tokens `ProfileSave.spend_token` (profile_save.gd:1896), per-tonic `perk_mastery` (perk_manager.gd:689) | pick the currency and add the debit; nothing takes real money today (`StoreBackend.takes_real_money`, store_backend.gd:40) |
| A3: an upgrade adds a behaviour or visible effect | Partly: the hook surface exists for tiers | section 2.2 effect hooks; `_open_window` / `_boost` / `_proc` | a second effect layer the hooks read, kept out of `effects` |
| A3: own look and sound when it triggers | Mostly no. 7 of 15 tonics have no trigger VFX or SFX; the only shared reaction is the cap pop | section 2.3; perk_hud.gd:49-54 | a presenter listening to `perk_proc`, per-upgrade VFX + SFX rows, and a network path for procs |
| A3: in-match tiers stay the main source of power | Yes, and frozen by a test | perks.json tiers; test_u25_perk_hooks.gd:9-45, 121-141 | keep every existing effect value; menu numbers far below a tier step |
| A3: two systems easy to tell apart | At risk. "upgrades" already names the tiers; Muster habits are shown as "Starting perk" | perks.json:764; muster.gd:188, 191, 258, 272, 275 | a distinct name, mark and screen for the menu track; decide the Muster wording |
| A1: start-with-one-perk slot uses the lowest tier | Mechanism yes, feature no | `grant(pid, perk, quiet)` gives tier 1 (263-282); bots' spawn kit does exactly this (bot_squad.gd:269-273) | a loadout field, host-side sanitize, one grant after `reset_match()` |
| Rule 1: irrelevant by round 10 | Risk in the existing down rule: a granted tonic is lost on the first down, but a sealed or bonus one never is | `on_player_downed` 417-435 | grant it as an ordinary capped tonic (no seal, no bonus, no slotless); see 7.4 |
| Rule 3: Classic Rules turns Part A bonuses off | Pattern exists per system, no shared gate | section 3 | one predicate; every menu-upgrade read and the start-perk grant behind it; mastery and stats still record (mastery is not Classic-gated today: 751-769) |
| Rule 2: earned only | Yes today | store.json `currency.line`: "They cannot be bought." | nothing, if the track debits an existing earned currency |

## 5. Extension points

1. **Data.** New file `data/gravelight/perk_tracks.json` (new name, not "upgrades"): per tonic 2-3 steps, each `{id, name, desc, cost, requires, effects, fx, sfx}`. Do not put track keys into perks.json `effects` or `tiers[*].effects`: test_u25_perk_hooks.gd:132-141 fails on any new key in the merged effects of trigger_tonic, twin_barrel, hawkeye_brandy, packmule_porter, and 121-129 freezes seven tonics' values.
2. **Query.** Add a sibling of `stat()` (for example `track_stat(player, key, default)`) and call it only at the hooks that need it. Do not fold a second lookup into `stat()` itself: the movement code calls it (player.gd:888 `move_speed_mult` in the speed line, 952, 1178; per-frame rate nv) and it loops the owned list on every call.
3. **Per-player state in the match.** Follow `peer_unlocks` exactly: client sends its bought steps (`set_peer_unlocks` 740-748 clamps to known ids and `max_tier`), host stores pid -> steps, and it rides the snapshot beside `"pt"` (net_match.gd:1020) so the owning peer's local hooks and the host's area hooks agree. Clear in `reset_match()`.
4. **Trigger look and sound.** One new presenter node under PerkManager (like `_hud`, 134-136) connected to `perk_proc` (51). It maps `(perk_id, effect, has-step)` to a VFX and an `AudioDirector.play_3d` key. Existing helpers: `Effects.static_burst` (effects.gd:610), `Effects.explosion` (602), `Effects.tracer` (490). `note_proc` (1003) is the public entry for world code.
5. **Start-with-one-perk (A1).** A `perk` field on the loadout, validated like `Muster.clean` (muster.gd:198-210) and sanitized by the host like `sanitize_kits` (302-309). Grant on the host right after `PerkManager.reset_match()` (map_root.gd:204), skipped when `Campaign.arriving(map_id)` (the test at 202) and under Classic Rules. `Muster.apply_match_start` runs at 202, BEFORE the reset at 204: a grant placed inside it is wiped.
6. **Profile.** One new key added to `new_profile()` defaults plus `_migrate_to_7` (pattern: profile_save.gd:306-309, 221-239). Add `perk_mastery` to the defaults in the same step so import type-checks it.
7. **Menu.** A new `menu_perks.gd` beside menu_muster.gd / menu_store.gd, drawing tonics with `PerkCap` and reusing `PauseMenu.perk_desc` (pause_menu.gd:573) and tier text from `tier_data`. The pause LOADOUT `perk_row` (521) is the place to show a bought step in a match.
8. **HUD mark.** `PerkCap.draw_cap` already has orthogonal marks (tier band, gold ring, star). A track mark needs one new optional trailing argument: the 7 game call sites (bot_plates.gd:184, coop_hud.gd:502 and 598, gl_icons.gd:299, pause_map_view.gd:1695, perk_cap.gd:75, perk_hud.gd:105) and 9 tool call sites pass positionally, at most up to `dim`.
9. **Bots.** Bot loadouts can reuse `spawn_kit.perks` (bots.json) for the start perk; bots have no profile, so give track steps by data (a `bots.json` row), as `can_upgrade` already special-cases `GameState.is_bot` (791).

## 6. Hazards

| Hazard | Detail |
|---|---|
| UPDATE 39 files | `gravelight/world/perk_machine.gd`, `front_cabinet.gd`, `perk_layout.gd`, `data/gravelight/perk_layout.json`, `front_cabinets.json` were changed by One Front commits 16e149b3a and e1bc34da7 (perk_layout.gd again in e7ef3bb80, front_cabinet.gd in 2bab4eca5). A3 needs none of them if the trigger presentation hangs off `perk_proc` and the menu. Showing a track step on the cabinet or its prompt would mean editing perk_machine.gd: avoid or do last. `perk_manager.gd`, `perks.json`, `perk_hud.gd`, `perk_cap.gd` were NOT touched by UPDATE 39 (last commits 579b99ecf, 6352e0e0d, d56224128, 3789c8aba). |
| map_root.gd, profile_save.gd, net_match.gd | All three were edited by UPDATE 39 on 2026-12-17 (e1bc34da7, 091e93b17). The start-perk grant, the migration and the snapshot key land in them: keep each to a few lines and expect merge conflicts. |
| State of `master` | In this repository the local `master` ref is `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master", 7 commits ahead of this checkout and containing it (`git merge-base master HEAD` = HEAD). That differs from the briefing ("not merged"). `git diff HEAD master` is empty for every perk file listed in section 1. Whether that merge is final or pushed: nv. |
| Frozen perk values | test_u25_perk_hooks.gd FROZEN table (9-45) and `test_untouched_perks_gain_no_new_keys` (132-141); test_perk_tier4 prices; test_perk_caps `test_buffed_base_measures`. Any A3 number added to perks.json rows breaks them. |
| Egg guard | It hashes only `data/gravelight/quests/*.json` (egg_guard.gd:9-10, 33-40). Perk data is outside it. Quest rewards call perk code (`grant_all_perks`, `perks_max`, `tier_all`, `perk_tier_grant`: quest_manager.gd:972-983, 1012): do not change those reward semantics. |
| Real profile | Mastery writes `ProfileSave.profile` directly (693-698). Headless runs are redirected (profile_save.gd:71-72); a windowed probe is not. Track purchases must go through a pure function on a profile dictionary, like `StoreWallet`. |
| Net authority | `perk_proc` is local to the peer that ran the hook. Host-side procs for a client's player (knockdown 1494, revive 1521, refill 1461, Overclock aftershock and arcs 556, 1417, Magpie) never reach that client: its cap does not pop today. A3's "look and sound" needs a mirrored proc or it will be invisible to the buyer in co-op for those effects. Track steps claimed by a client are trust-on-claim like kits (muster.gd:301): clamp to the table and keep each step small so a forged claim buys little. |
| Classic Rules leaks that exist | `set_tier` (955) has no Classic check: the tonic bottle's tier gift (powerup_manager.gd:286-289, no "classic" in that file), `perk_tier_free_*` flags (277-279) and the campaign carry can raise tiers under Classic Rules. Not in UPDATE 40's scope, but a rule 3 test written as "no tier above I under Classic" would fail on them. nv by a run. |
| `stat()` semantics | Last owned perk with the key wins, not max and not product (190-199); `stat_max` exists for one key (204). A track step that reuses an existing key name would silently override by buy order. Use new key names. |
| Work order file | `docs/work_orders/UPDATE_40.md` and `docs/u40/` are untracked in this worktree (`git status`): the order itself is not committed yet. |
| Performance | `_tick_knockdown` already scans players x zombies at 10 Hz on the host (1467-1494); `stat()` is on the movement path. A trigger presenter must pool its effects: `shot_mult` can emit `perk_proc` on every aimed shot (1218) and every 10th bullet (1230). |
| Web build | Cap textures are SubViewport renders (perk_machine.gd:946-971); no perk code path is desktop-only that I saw. New trigger VFX should use CPUParticles3D as the cabinet steam does (974-1005). GPU particle support on the web export: nv. |
| Naming | Players already see "Starting perk" for Muster Field Habits (muster.gd:188-275) and "tonic" for machine perks in most text. A1's "starting perk" slot plus A3's "perk upgrades" makes three things called perk. |
| VO | Each new tier line needed a bake (T-129). A3 should reuse the existing `PERK_PROC` category (20 lipsync files) and add sounds only. |

## 7. "You decide" inputs

| # | Call | Options | Recommendation and reason |
|---|---|---|---|
| 7.1 | What a track step is | (a) more of a tier's number; (b) a behaviour or presentation change with a small or zero number | (b): rule 1 and the frozen-value tests both forbid (a). |
| 7.2 | Track length | 2, 3 or 4 steps per tonic (15 tonics) | 3: "short track" in the order, 45 rows, and each needs a look and a sound. |
| 7.3 | Currency | Coupons; Requisition Tokens; per-tonic mastery points as a spendable; player level gates | Mastery as the gate and Coupons as the price: mastery is already earned per tonic by playing with it (per_kill 1, per_round 20) and Coupons already have a ledger and a per-match cap (`match_cap` 300). |
| 7.4 | The start-perk tonic on a down | ordinary (lost on the first down); sealed; bonus-style (kept) | Ordinary, counts toward the cap: it then matters only until the first down or until the machines are affordable, which satisfies "irrelevant by round 10" with no new rule. |
| 7.5 | Which tonics may fill the start slot | all 15; a low-power list | A list in data, excluding second_wind in solo (it is a self-revive worth 500 Scrip and has a per-match use count), ledger_lager (compounding Scrip from round 1) and the three map-pinned tonics (rocket_man, cutthroat_kirsch, mole_rat_rum: pinned by perk_layout.json `fixed` per perks.json:599, 660, 716; the layout file itself was not read). |
| 7.6 | Does a track step work without the tier it shapes | always on while the tonic is held; only from a given tier | Always on at tier I: the start slot is tier I, and the order says upgrades "shape how a perk behaves". |
| 7.7 | How to tell the two systems apart | a new noun and mark | Call the in-match ladder "tiers" (Roman numerals, already on caps) and the menu track something else with a non-numeral mark on the cap; never reuse "upgrade" for both. |
| 7.8 | Bots and track steps | none; a fixed data set; mirror the host | A fixed small set in bots.json: bots have no profile and the balance soak compares new against max-level humans. |
| 7.9 | Muster wording | leave "Starting perk" for Field Habits; rename to "Field Habit" | Rename in the UI strings when A1 lands (muster.gd:188, 191, 258, 272, 275), since A1 adds a real starting perk. |

## 8. Tests and smokes

Covering this area now:

| File | What |
|---|---|
| gravelight/tests/unit/test_perks.gd (279 lines, 19 tests) | cap 6 / Classic 4, buying, power, Second Wind, stat aggregation, JSON validity, lore coverage, Overclock rules |
| test_perk_tiers.gd (300, 19) | tier data, gates, mastery, each tier II / III effect, campaign carry, bots |
| test_perk_tier4.gd (203, 11) | tier IV prices, gate incl. Classic, permanence, effects |
| test_perk_caps.gd (145, 5) | glyphs, cap drawing at sizes, pause list, base measures |
| test_u25_perk_hooks.gd (150, 6) | new keys per tier, frozen values, no new keys on four tonics |
| test_u27_perk_award.gd (143, 8) | free awards |
| test_perk_magpie.gd, test_perk_skyhook.gd, test_ledger_lager.gd, test_rocket_man.gd, test_cutthroat_kirsch.gd, test_mole_rat_rum.gd, test_t320_flame_coop.gd, test_egg_rewards.gd, test_bot_r30_kit.gd, test_perk_layout.gd (UPDATE 39's) | per-tonic and bot rules |
| Smokes under gravelight/tools_src | smoke_coop_perks (two processes), smoke_companion_perks, smoke_late_kit, smoke_rocket_man, smoke_bank, smoke_map01_perks, smoke_u28_tonic_places, smoke_front_perks and smoke_front_cabinets (UPDATE 39's) |

No test or smoke references `perk_proc` (zero hits under gravelight/tests and gravelight/tools_src).

New ones the order needs here:

1. Unit: track table validity (every tonic has its steps; each has name, desc, cost, an fx and an sfx key that exist; no step key collides with a perks.json effect key).
2. Unit: buying a step debits the chosen currency on a profile dictionary, refuses when short, is idempotent, survives a v6 -> v7 migration and an export / import.
3. Unit: "a perk upgrade triggering": with a step owned, the hook fires `perk_proc` with the step's effect name and the presenter is asked for its fx and sfx; without the step it does not.
4. Unit: Classic Rules on: `track_stat` returns the default for every key, the start perk is not granted, mastery and stats still record.
5. Unit: the start perk arrives at tier 1, counts toward the cap, is lost on a down, is refused when not in the allowed list or not unlocked, and is not re-granted on a campaign arrival.
6. Unit: host sanitize of a client's claimed steps and start perk (unknown ids dropped, levels clamped).
7. Smoke: extend smoke_coop_perks so a client with a step sees its own trigger and the host sees the client's.
8. Balance soak input: a max-track profile against a fresh one (section 10 of the order); the perk side needs a switch to force all steps on, in the style of `meta_gate_override`.

## 9. Open questions for the lead

1. Is UPDATE 39 merged? Local `master` (`f2ad7d82f`) says yes; the briefing says no. This decides whether perk_machine.gd is still off limits.
2. Which currency pays for a track step (7.3)? It sets which reader's module owns the debit.
3. Does A3 want a cabinet-side or prompt-side hint of a bought step? If yes it touches perk_machine.gd.
4. Should procs be mirrored to all peers (other players see your effect) or only to the owner? The first costs a new snapshot or RPC path; today nothing is sent.
5. Is fixing the existing Classic Rules tier leaks (tonic bottle, free-tier flag) in scope, or should the rule 3 tests assert only Part A bonuses?
6. Do Field Habits stay as a separate system beside the new loadout, or does A1 fold them in? The start-perk field needs a home either way.
7. Should a v7 migration also backfill `perk_mastery` into the defaults, or stay minimal?
