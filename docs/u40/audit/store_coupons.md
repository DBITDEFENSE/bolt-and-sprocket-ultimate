# UPDATE 40 audit: the Store, Coupons, the wallet, the bank and the match economy numbers

Read-only audit of worktree `.wt/u40-00` (branch `u40-00`, HEAD `cfb03e510`). Paths are relative to the checkout root.
"Not verified" means I did not read the code that would prove it.

## 1. Files read (path, lines)

| Path | Lines | How much |
|---|---|---|
| `docs/work_orders/UPDATE_40.md` | 196 | whole |
| `gravelight/progression/store_wallet.gd` | 174 | whole |
| `gravelight/progression/store_catalog.gd` | 353 | whole |
| `gravelight/progression/store_backend.gd` | 117 | whole |
| `gravelight/progression/local_store_backend.gd` | 159 | whole |
| `gravelight/progression/store_armory.gd` | 39 | whole |
| `data/gravelight/store.json` | 108 | whole |
| `docs/STORE.md` | 176 | whole |
| `docs/u30/t399_store.md` | 336 | whole |
| `docs/u30/briefs/t399_store.md` | 68 | whole |
| `gravelight/ui/menu_store.gd` (the Store screen) | 1128 | whole |
| `gravelight/ui/wallet_badge.gd` | 55 | whole |
| `data/gravelight/bank.json` | 98 | whole |
| `data/gravelight/economy.json` | 81 | whole |
| `gravelight/world/bank_account.gd` | 240 | whole |
| `gravelight/world/bank_ledger.gd` | 25 | whole |
| `gravelight/autoload/economy.gd` | 173 | whole |
| `gravelight/autoload/crate_manager.gd` | 182 | whole |
| `gravelight/player/muster.gd` | 401 | whole |
| `data/gravelight/muster.json` | 54 | whole |
| `gravelight/autoload/profile_save.gd` | 2317 | 1-345, 455-512, 551-580, 1120-1530, 1720-1934, plus the function index |
| `gravelight/tests/unit/test_u30_store.gd` | 599 | 1-75, 78-93, 160-190, 443-469, 535-547, all test names |
| `gravelight/tests/unit/test_u30_store_pay.gd` | 371 | 1-20, all test names |
| `gravelight/tools_src/smoke_store.gd` | 216 | 1-40 |
| `gravelight/autoload/perk_manager.gd` | not counted | 772-830 and grep hits |
| `gravelight/autoload/net.gd` | not counted | 1238-1262, 1600-1625 |
| `gravelight/autoload/round_manager.gd` | not counted | 470-482, 512-522 |
| `gravelight/ui/after_action.gd` | 773 | 526-533 |
| `gravelight/ui/main_menu.gd` | 585 | grep hits (59, 268-269, 386) |
| `gravelight/progression/custom_cards.gd` | 480 | 52-66 |
| `gravelight/progression/cosmetic_unlocks.gd` | 211 | 70-96 |
| `gravelight/progression/card_unlocks.gd` | 239 | grep hits |
| `gravelight/ui/dev_console.gd` | 721 | 10-30 |
| `docs/gravelight/ECONOMY.md` | 200 | 55-64, 189-200 |
| `docs/DECISIONS.md` | not counted | T-396, T-399, T-401, T-403, T-405 (first 500 characters each) |
| `docs/NOT_DONE.md`, `morning/NEEDS_DEVIN.md` | not counted | the Store lines |
| `perks.json` 791, `weapons.json` 3545, `crate.json` 151, `progression.json` 797, `deployments.json` 446, `challenges.json` 1582, `weapons/attachments.json` 2956, `weapon_locker.json` 58 | | keys and numbers pulled by script; line numbers for these not verified |

Not read: `gravelight/world/bank_counter.gd` (50), `gravelight/ui/bank_card.gd` (147), `gravelight/autoload/scrip_bonuses.gd` (249), `data/gravelight/perk_layout.json`.

## 2. What exists today

### 2.1 Coupons: one currency, earned by playing, local to the profile

| Fact | Value | Evidence |
|---|---|---|
| Names | "Coupons" / "Coupon", in-world "Canteen Coupons"; the Store is "The Canteen" | `data/gravelight/store.json:3-13` |
| Storage | `ProfileSave.profile["store"]` = `{wallet, owned[], ledger[], grant_done, earned, spent, last_earn_day}` | `store_wallet.gd:7-17, 25-26` |
| Invariant | `wallet == earned - spent`; never below 0 | `store_wallet.gd:15, 47-49, 86-95` |
| Profile version | 6 (`CURRENT_VERSION`); `_migrate_to_6` only calls `StoreWallet.shape` | `profile_save.gd:8, 306-309` |
| Ledger | newest last, at most `ledger_max` = 100 lines: `{t, kind earn/grant/buy, ref, delta, balance}` | `store_wallet.gd:113-117`; `store.json:38` |
| Real money | none; `takes_real_money()` returns false; no buy-currency method | `store_backend.gd:10-15, 40-41`; `test_u30_store.gd:167-178` |
| Supabase | no wallet or store table (only lobbies, lobby tags, friends, friends limits) | `supabase/migrations/` listing |

**Earn sources (all of them; `store.json:14-19`):**

| Source | Key | Rate | Mechanics | Evidence |
|---|---|---|---|---|
| Rounds survived | `earn.per_round_survived` | 6 | `round_reached - round_from` (1 from the start, the resumed round on a campaign map) | `store_wallet.gd:126-128` |
| Challenges finished in the match | `earn.per_challenge` | 20 | counts every line in `cur_match["challenges"]`: map challenges, daily, weekly, career, sealed, Squad Orders and the "orders all done" period line | `profile_save.gd:1201, 1291-1293, 1319-1320, 1385, 1806` |
| First match of the calendar day | `earn.first_match_of_day` | 30 | only on a later day than `last_earn_day`, only if the match earned from rounds or challenges | `store_wallet.gd:142-150` |
| Per-match cap | `earn.match_cap` | 300 | caps the sum | `store_wallet.gd:132-133` |
| One-time gift | `grant` | `(rank-1) x 15 + prestige x 400`, cap 3,000, needs 1 match | given lazily on the first wallet read, flagged `grant_done` | `store_wallet.gd:156-174`; `local_store_backend.gd:45-50` |

Worked numbers (`docs/STORE.md:34-41`, pinned by `test_u30_store.gd:443-469`): round 11 with one challenge = 80 (110 with the day bonus); a "regular week" = 642; rounds alone reach the 300 cap at round 51.

**Not paid:** a practice match (test maps, Easter Egg Mode, a hand-tuned feel, a Cheats lobby: `profile_save.gd:1497`, untracked return at `1744-1751`), and any match after `RoundManager.debug_set_round` (`mark_unpaid`, `profile_save.gd:1455-1457`, `round_manager.gd:520`). Console `round`, `give_scrip`, `god`, `noclip`, `kill_all` mark practice (`dev_console.gd:19`).
**Paid under Classic Rules:** yes. `practice` does not read `classic_rules` (`profile_save.gd:1497`), so XP and Coupons already record in a Classic match.

**Sinks (all of them):**

| Sink | Price | Evidence |
|---|---|---|
| 6 camos | 500 each, Rose Brass 700 | `store.json:64-75` |
| 4 outfits | 900 each | `store.json:77-84` |
| 3 Kill Stamp inks | 180 each | `store.json:86-91` |
| 3 chalk marks | 240 each | `store.json:93-98` |
| 2 bundles | parts not owned less 20 % (2,880 and 1,456 from nothing) | `store.json:39, 100-103`; `store_catalog.gd:159-170` |
| Featured row | 3 items a week, 10 % off, fixed 6-week list, turns Monday local time | `store.json:41-52`; `store_catalog.gd:183-215` |
| Your Moments (a service) | calling card 500, emblem 300, at most 24 per profile | `store.json:26-37`; `custom_cards.gd:58-64` |
| Weapon shelf | empty for players; `store_weapon_test` (300) only with the developer switch | `store.json:105-106`; `store_catalog.gd:78-86` |

Everything one by one: 8,060 Coupons (`docs/u30/t399_store.md:75`). All sinks are cosmetic or a service; nothing bought today changes a match except the developer-only weapon entitlement.

### 2.2 Classes and functions

| Class | File | What it is | Key functions |
|---|---|---|---|
| `StoreWallet` | `store_wallet.gd` | pure functions on a profile dictionary; the only code that changes the wallet | `defaults`, `shape`, `balance`, `owned`, `owns`, `credit`, `debit`, `own`, `ledger`, `match_award`, `pay_match`, `grant_amount`, `grant_once` |
| `StoreCatalog` | `store_catalog.gd` | static, cached reader of `store.json` | `reload`, `cfg`, `currency`, `amount_text`, `thousands`, `dev_enabled`, `dev_arg_allowed`, `item`, `has_item`, `ids`, `shelf`, `shelves`, `item_for`, `parts_of`, `is_owned`, `base_price`, `parts_price`, `price_of`, `week_index`, `featured_ids`, `featured_discount_pct`, `crate_rows`, `validate` |
| `StoreBackend` | `store_backend.gd` | the seam; `current()` / `use(b)` | `takes_real_money`, `catalogue`, `wallet`, `owned`, `owns`, `price`, `purchase(item, expected_price=-1)`, `custom_price`, `make_custom(request, expected_price=-1)`, `ledger`, `pay_match(round, challenges, round_from=1)`, `featured`, static `result` |
| `LocalStoreBackend` | `local_store_backend.gd` | the only implementation (the profile file) | the above, plus `today`, `day_key`, `week`; test seams `now_override`, `date_override`, `save_after` (`:12-15`) |
| `StoreArmory` | `store_armory.gd` | a store weapon reaches the crate pool only from the host's profile | `host_rows`, `rows_for`, `sanitize_client_claim` (always `[]`) |
| `MenuStore` | `menu_store.gd` | the page: tabs per shelf, preview, Buy with confirm, Owned / Equip, Your Moments | `MenuStore.new("<item id>")` deep link (`:58-71`), `MenuStore.MOMENTS` |
| `WalletBadge` | `wallet_badge.gd` | "Coupons  1,240"; polls the backend every frame, rewrites on change | signal `pressed` (button form) |

The backend contract (`store_backend.gd:17-21`): `purchase` is idempotent ("already": ok, nothing charged), a failed purchase takes and grants nothing, the wallet never goes below 0, every change is a ledger line. Purchase reasons: `""`, `already`, `unknown`, `funds` (with `short`), `price` (with the new `price`), `unavailable`; `make_custom` adds `cap`, `missing`, `write`.

Unlock rule: `"unlock": {"store": "<item id>"}` is evaluated by `CosmeticUnlocks` (`cosmetic_unlocks.gd:84-86`) and `CardUnlocks` (`card_unlocks.gd:95-96`) through `StoreWallet.owns`.

### 2.3 The bank (Scrip kept between matches)

| Fact | Value | Evidence |
|---|---|---|
| Storage | `ProfileSave.profile["bank"]` = `{balance, deposited, withdrawn, interest}` (and `severance`), created lazily, not in `new_profile()` | `bank_account.gd:81-85, 237` |
| Numbers | interest 1 % a round (min 1), max balance 1,000,000, step 1,000 | `bank.json:3-6` |
| Closed when | Classic Rules ("classic") or Easter Egg Mode ("practice") | `bank_account.gd:104-109` |
| Online | open; the client's balance is in the client's own profile; the host moves only the Scrip and cannot check a withdrawal, capped at `max_balance` per request | `bank_account.gd:191-209`; `net.gd:1609-1622` |
| Bots | their own per-match accounts, cleared by `Economy.reset` | `bank_account.gd:13-25`; `economy.gd:22` |
| Not earning | `Economy.bank_move` sets `moving`, so stats, challenges and drops ignore it | `economy.gd:90-100` |
| Branches | one per map, positions in `bank.json` `branches` (map00 at `[-4.5, 0, 58.8]`) | `bank.json:20-29` |

Whether the map00 branch can be reached in round 1 without a door: not verified.

### 2.4 The match economy (Scrip): the numbers a starting kit must not upset

| What | Value | Evidence |
|---|---|---|
| Starting Scrip | 500 (+250 with the Pay Packet habit) | `economy.json:3`; `muster.json` `pay_packet` |
| Hit / kill | 10 / body 50, neck 60, head 100, melee 130 | `economy.json:4-10` |
| Board repair / revive | 10 (cap 500 a round) / 100 | `economy.json:11-13` |
| Round pay | 40 + 20 x round, max 300; clean round and headshot streak bonuses; salvage tags | `economy.json:42-75` |
| Doors by depth | 750, 1000, 1250, 1500, 2000 | `economy.json:14-20` |
| Wall buys (`wall_price`) | Kar98k 200, Mosin 300, M1 Carbine 600, M1 Garand 600, Lamplighter 700, Gewehr 43 900, Sten 900, MP 40 1000, StG 44 1200, Thompson 1200, FG 42 1500, Trench Gun 1500, BAR 1800, Bellwether 1800, Bren 1800 | `weapons.json` (script) |
| Wall ammo | half the gun's price; upgraded 4500 | `economy.json:21-22` |
| Requisition Crate | 950 (10 with clearance) | `economy.json:24-25`; `crate.json` `cost` |
| Crucible | 5000, then 7500, then 10000 | `economy.json:23, 29-32` |
| Tonics (15) | 500 (Second Wind) to 4000 (Packmule); most 2000-3000 | `perks.json` (script) |
| Tonic tiers 2 / 3 / 4 | 2500-4500 / 5000-8500 / 12000-15000; from rounds 8 / 15 / 15; gated by profile `perk_mastery` 250 / 1200 / 1200 points | `perks.json` `upgrades` (script); `perk_manager.gd:690-698, 776-793` |
| Tonic cap | 6, Classic 4 | `perks.json` `cap`, `classic_cap` |
| Ammo box | 250 / 2500 upgraded / 1000 wonder / 4000 wonder upgraded | `economy.json:33-41` |
| Trap / pylon | 1000 / 1500 | `economy.json:26-27` |
| Armorer's Bench attachments (in-match, Scrip) | 99 priced options, 500 to 3000, median 1000; slots mag, barrel, sights, grip, ammo | `weapons/attachments.json` (script); `armorers_bench.gd:201` |
| Arms locker | store 500, withdraw 0, this match only | `weapon_locker.json` |
| Measured income | Map 0 solo bot: 3,374 by round 3, 6,461 by round 5, 10,825 by round 7; Kaltenbrunn about 1,000 a round | `docs/gravelight/ECONOMY.md:62-64, 197` |

### 2.5 What a player already brings into a match (the things Rule 1 and Rule 3 already govern)

| Thing | Rule | Classic Rules | Evidence |
|---|---|---|---|
| The Loadout (`Muster`): a sidearm (4) and up to 3 Field Habits (12) per survivor, by rank / stat / challenges / dossier | host trusts the peer's rank; structural check only | off (`begin_match` returns early) | `muster.gd:301-309, 316-334` |
| Requisition Tokens: 1 per Prestige, opens one Loadout item early | `profile["tokens"]` | n/a | `profile_save.gd:673-676, 1896-1914` |
| M1911 "loadout pick": one free attachment on the starting pistol after 75 kills | `profile.equipped.m1911_pick` | not verified | `weapons/attachments.json:2390-2396` |
| Store weapon entitlement (developer only) | host's profile only | off | `store_armory.gd:16-19` |
| Bank balance (Scrip) | client-trusted online | closed | `bank_account.gd:104-109, 191-209` |
| Tonic tier unlocks (`perk_mastery`) | profile | tiers off (`can_upgrade` returns "classic") | `perk_manager.gd:776-778` |

### 2.6 Tests and smokes that exist
`test_u30_store.gd` (23 tests), `test_u30_store_pay.gd` (16 tests), `test_u32_cards.gd`, `test_bank.gd`, `test_economy.gd`, `test_scrip_bonuses.gd`, `test_ledger_lager.gd`, `test_crate.gd`, `test_muster.gd`, `test_profile.gd`, `test_profile_v4.gd`, `test_profile_backup.gd`, `test_u28_profile_guard.gd`; smokes `smoke_store`, `smoke_bank`, `smoke_muster`, `smoke_coop` (does not check Coupons, `docs/u30/t399_store.md:321`).

## 3. How it is wired

| Step | Who calls what | Authority |
|---|---|---|
| Match start | `GLBus.match_started` -> `ProfileSave._on_match_started` builds `cur_match` (`round_from: 1, round_hi: 0, unpaid: false`) and sets `practice` (`profile_save.gd:1489-1510`); `CrateManager.reset_match` clears the store rows (`crate_manager.gd:38-39`); `Muster.begin_match` fills `match_kits` (`muster.gd:316-329`) | every peer for its own profile |
| Round count on a client | `ProfileSave.match_round()` takes the larger of the host's stats round and what the client saw (`profile_save.gd:1471-1478`) | client-local |
| Match end | `GLBus.game_over` or a return to the menu -> `finish_match()` (`profile_save.gd:154-155, 1722-1729`) -> `StoreBackend.current().pay_match(r, challenges, match_round_from())` (`:1804-1806`) -> `last_summary["coupons"]` (`:1822`) -> `save_profile()` | every peer pays itself; nothing about Coupons goes over the network (`after_action.gd:530-531`) |
| After-Action line | `after_action.gd:530-532` shows "+N Coupons for the Store" in the local column only | local |
| Store page | main menu row "Store" -> `open_screen.bind(MenuStore)` (`main_menu.gd:386`); wallet in the header slot (`main_menu.gd:268-269`); Customize's "In the Store" link opens `MenuStore.new(item)` | local |
| Purchase | `MenuStore.ask_buy` fixes `confirm_price` -> `buy_confirmed` -> `backend.purchase(selected, confirm_price)` -> `StoreWallet.debit` + `own` -> `ProfileSave.save_profile()` (`menu_store.gd:564-628`; `local_store_backend.gd:80-108`) | local |
| Store weapon into a match | `CrateManager.pool()` -> `StoreArmory.host_rows` once per match (`crate_manager.gd:30-35`) | host only, off under Classic Rules |
| Classic Rules online | the host's lobby value overwrites every peer's `GLSettings.values["classic_rules"]` for the match (`net.gd:1240-1249`) | host |
| Bank | `BankLedger` pays interest at each round start (`bank_ledger.gd:16-25`); a client's deposit or withdrawal is `Net._rpc_bank_req` -> `BankAccount.host_move_for` -> `_rpc_bank_state` | Scrip on the host, balance on the client |

Test and headless seams: `ProfileSave.path` (a headless run is moved to `user://_headless_profile.json`, `profile_save.gd:22, 71-72`, and a headless save to the real path is refused, `:557-561`); `ProfileSave.clock_override`, `today_override`; `StoreBackend.use(double)`; `LocalStoreBackend.now_override`, `date_override`, `save_after`; `StoreCatalog.reload()`, `dev_override`; `Muster.reload()`.

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| Rule 2: no real money, no paid currency | yes | `store_backend.gd:40-41`; `test_u30_store.gd:167-178` | keep the test; extend it to every new item kind |
| Rule 2: no loot boxes | yes for the Store (no item may carry `odds`, `chance`, `random`, `pool`, `rolls`) | `test_u30_store.gd:176-178` | consumables sold in the Store must be named singles or fixed packs; the Requisition Crate is an in-match Scrip roll and is not touched |
| Rule 2: no timers designed to bring people back | **conflict already in the tree** | `store.json:17` (`first_match_of_day` 30), `docs/u30/t399_store.md:261` ("the reason to come back each day; 0 turns it off"); `store.json:41-54` (weekly Featured, "a little cheaper until Monday") | a decision (section 7, D4); both are data switches |
| Rule 2: unlocked with XP, challenges and the Coupons that already exist | Coupons exist; 3 earn sources; all sinks cosmetic | section 2.1 | no new currency; new sinks (perk upgrades, consumables) and, if wanted, new earn keys in `earn` |
| Rule 3: Classic Rules turns every gameplay bonus off, stats and XP still record | partly: Loadout, store weapons, bank, tonic tiers are off; XP and Coupons are paid | `muster.gd:318-319`; `store_armory.gd:17`; `bank_account.gd:105-106`; `profile_save.gd:1497` | every new Part A item must read `Muster.classic_rules()` (or the same setting) on the host; a test that a Classic match still pays XP and Coupons (none exists by name) |
| A3: perk upgrades "bought with what I earn by playing" | no menu perk upgrade exists; in-match tiers 2-4 exist, bought with Scrip, gated by `perk_mastery` | `perks.json` `upgrades`; `perk_manager.gd:776-808` | the currency decision (D1), a price table in data, an ownership key in the profile, a purchase path through the backend |
| A4: consumables "the Store with Coupons" | no consumable exists; the Store sells own-once items only (`owned` is a list of ids, a second purchase is "already") | `store_wallet.gd:99-103`; `local_store_backend.gd:85-88` | a stackable item kind with counts, a carry cap, a new backend call (the `make_custom` precedent), a shelf, catalogue checks |
| A4: earned by round milestones, challenges, boss kills, Easter egg steps | hooks exist for all four events | `ProfileSave` connects `round_started`, `quest_step_completed`, `quest_completed` (`profile_save.gd:87, 99-100`); challenge completion at `:1193-1203, 1284-1301`; boss kills: not verified | an award table in data and one award function, behind `_tracked()` and `unpaid` |
| A2: how loadout guns meet the match economy | wall buys, the crate, the Crucible and an in-match attachment bench with Scrip prices all exist | section 2.4 | the decision (D5); if a bought gun arrives with a saved build for free, the bench's 500-3000 Scrip sink for those parts is skipped |
| A1: starting kit irrelevant by round 10 | the Loadout already gives +250 Scrip, a sidearm, habits | `muster.json` | a value cap for a starting weapon in data (D6) |
| A6: progress saves locally and syncs when signed in | the wallet is local only; export / import of the whole profile exists | `profile_save.gd:374-512` | a merge rule for `store` (D7); see the save-and-sync auditor |
| Section 10: "nothing can be bought with real money" | yes | above | keep `takes_real_money()` false; no new backend |

## 5. Extension points

| Need | Attach here | Why |
|---|---|---|
| A new thing to sell | a row in `store.json` `items` with a new `kind`, a row in `shelves`; add the kind to `StoreCatalog.KINDS` (`store_catalog.gd:10`) and a branch in `validate()` (`:248-353`) | ids must start `store_` and pass `Cosmetics.is_id` (`:260`); prices whole and above 0 (`:271-274`); Featured rows may hold only skins and bundles (`:334`) |
| A stackable purchase | a new method on `StoreBackend` beside `make_custom` (`store_backend.gd:91-94`), implemented in `LocalStoreBackend` with `StoreWallet.debit` (`store_wallet.gd:86-95`) and the same `expected_price` refusal | `purchase()`'s contract is "buying what you own charges nothing" and tests pin it; do not bend it |
| Counts in the profile | a new key (not `store.owned`), added by a new `_migrate_to_7` in the append-only style of `_migrate_to_6` (`profile_save.gd:306-309`) and merged into `new_profile()` (`:178`) | `owned` is read by the unlock evaluators as own-once; `shape_error` picks new keys up from `new_profile()` by itself (`:458-478`) |
| New earn sources | new keys under `earn` read in `StoreWallet.match_award` (`store_wallet.gd:126-134`), fed from `finish_match` (`profile_save.gd:1804-1806`); the result already flows to `last_summary["coupons"]` and the After-Action line | one hook, already behind tracked and unpaid |
| The Store page for a new shelf | `MenuStore.build()` match on `shelf_kind` (`menu_store.gd:218-241`) and `refresh_side()` (`:400-433`); `MOMENTS` is the precedent for a shelf with its own side panel (`:404-410, 913-968`); also `_kind_word` (`:289-304`), `preview_plan` (`:687-708`), `_owned_rows` (`:532-547`) | no rebuild of the page |
| "Find it in the Store" from Perks or Consumables | `MenuStore.new("<store item id>")` (`menu_store.gd:58-71`), `StoreCatalog.item_for(kind, id)` (`store_catalog.gd:124-126`) | Customize already does this |
| A wallet in new screens | `WalletBadge.new()` or `WalletBadge.new(true)` (`wallet_badge.gd:7-8`) | follows the wallet by itself |
| A gameplay item that comes from the profile | the `StoreArmory.host_rows` pattern: authority only, off under Classic Rules, a client's claim worth nothing (`store_armory.gd:16-39`); the Loadout pattern: `Muster.begin_match` / `match_kits` / `sanitize_kits` (`muster.gd:302-329`) | both already tested |
| Scrip handed out by a kit | `Economy.grant_raw` (no Double Scrip, no earn multiplier; `economy.gd:83-87`), as `Muster.apply_match_start` does (`muster.gd:384-386`) | keeps "Scrip earned" stats honest |
| Perk behaviour from a menu upgrade | `PerkManager.stat(pid, key, default)` effect keys (read at `economy.gd:48, 106`; `bank_account.gd:124`) and the `perk_mastery` profile key (`perk_manager.gd:690-698`) | the in-match tiers already merge effects this way (`perks.json` `upgrades._doc`) |
| Pinning time in tests | `LocalStoreBackend.date_override`, `now_override`; `ProfileSave.clock_override` | already used by both store test files |

## 6. Hazards

| # | Hazard | Evidence | What to do |
|---|---|---|---|
| H1 | **The local `master` ref is 7 commits ahead of this worktree's HEAD and its tip is "Merge One Front and Ethan's Crossroads playtest fixes into master"** (`f2ad7d82f`, 6 minutes after HEAD). UPDATE 39 may have merged. Not fetched, completeness not verified | `git log HEAD..master` (7 commits); `git diff HEAD master` touches 16 files, none in this area | the lead re-checks section 0's branch rule before building |
| H2 | UPDATE 39 files: nothing in this area differs between HEAD and `master`. A3 prices live in `perks.json`, not `perk_layout.json` (its contents not verified). A consumable vending spot or a refit bench **on the map** would be a joined-map edit; bank branch positions in `bank.json` belong to the map generators | section 2.3; `bank.json:2` | keep U40's store work in menus and data; no new world object on the first map until UPDATE 39 lands |
| H3 | Egg guard: consumables earned from "Easter egg steps" must listen to `GLBus.quest_step_completed` (already connected, `profile_save.gd:99`) and never edit quest data; none of this area touches the bell egg | | hook the signal only |
| H4 | The real profile: the first wallet read gives the one-time gift and `WalletBadge` reads every frame in the main menu (`local_store_backend.gd:45-50`; `wallet_badge.gd:39-41`). Headless runs are safe (T-389); a **windowed** tool is not. The order's Play.bat buttons "Max-level test profile" and "New-player test profile" must set `ProfileSave.path` to their own `_qa_` file | `profile_save.gd:22, 71-72, 557-561` | never write `PATH` from a tool; `--store-dev` already refuses the real profile (`store_catalog.gd:85-86`) |
| H5 | Trust model changes. Today a file edit "gets cosmetics; no match changes" (`local_store_backend.gd:7-9`). Once Coupons buy consumables and perk upgrades, an edited wallet changes matches. The host only checks Loadout structure and trusts the peer's rank (`muster.gd:301`) | | host-side caps on what a peer may bring (pack size, known ids, cooldowns enforced on the host); state it in `docs/STORE.md` |
| H6 | The bank is a client-trusted carry-over of up to 1,000,000 Scrip per request online (`bank_account.gd:191-198`) and is open from round 1 where the branch is reachable. It dwarfs any starting kit and will swamp the "new player against max-level player" soak | | pin `profile["bank"].balance` to 0 on both soak profiles (or run the soak with the bank shut); say so in the balance table |
| H7 | Tests that pin today's numbers and will fail on honest changes: `test_the_earn_arithmetic` requires the cheapest item on **any** shelf to cost more than one match (110) and the week to equal 642 with the day bonus (`test_u30_store.gd:457-468`); `test_first_catalogue_size_and_kinds` wants exactly 2 bundles (`:91`); `smoke_store` expects 110, 80, 162 (`docs/u30/t399_store.md:157-161`) | | scope the "cheapest" check to skins before adding a cheap consumable; update the pins with the decision logged |
| H8 | The ledger keeps 100 lines (`store.json:38`). Many small consumable purchases push the earn lines out; the ledger is the only audit trail | | raise `ledger_max` or write one line per pack, in data |
| H9 | `grant_once` treats a brand-new profile's first match as "has played": a new player gets `(rank - 1) x 15` after match one (`docs/u30/t399_store.md:330-332`; `store_wallet.gd:26` has `grant_done: false`) | | matters for the new-player test profile's arithmetic; fix or note |
| H10 | Each campaign map has its own 300 cap, so a campaign run can out-earn one long match (`docs/u30/t399_store.md:333`) | | relevant once Coupons buy gameplay items |
| H11 | T-401: the owner's game died in the Store (heap corruption) "at a moment a new 3D view is built", not reproduced headless (`docs/DECISIONS.md:1377`). The Store page logs every step for that reason (`menu_store.gd:335, 353, 715, 723`) | | the gunsmith's rotating bench uses the same kind of view: keep the step log pattern, test rendered |
| H12 | Performance: `WalletBadge._process` calls `backend.wallet()` every frame, which runs `StoreWallet.shape` (a loop over 7 keys) (`wallet_badge.gd:39-41`; `local_store_backend.gd:45-58`). Small, but one per badge on screen | | fine for one or two badges; do not put one in the in-match HUD |
| H13 | Web build: no store code is platform-specific; the profile is `user://` and the day bonus and Featured read the local clock. How the web build persists `user://` was not verified | | not verified |
| H14 | Doc drift: `bank.json:2` says the bank is "off in Classic Rules and online"; the code opens it online (`bank_account.gd:102-109`). `docs/STORE.md:23` says "the round reached minus 1"; since T-403 it is minus `round_from` | | correct when the docs are next touched |
| H15 | The owner has not confirmed the Coupon numbers: "Coupon prices and pay are my guess" and "Your Moments prices are my guess" are still open (`morning/NEEDS_DEVIN.md:39, 46`) | | every new price inherits an unconfirmed base; keep all of it in `store.json` |

## 7. "You decide" inputs

| # | Call | Options | Recommendation and the one reason |
|---|---|---|---|
| D1 | A3: which currency buys menu perk upgrades | (a) Coupons; (b) that perk's existing `perk_mastery` points only; (c) mastery points open the step, Coupons pay for it; (d) a new currency | **(c).** Rule 2 names Coupons as the spend currency and forbids a new one, and the mastery gate means a player can only shape a perk they have actually used |
| D2 | A4: how the Store sells consumables | (a) named singles at a shown price with a carry cap per item; (b) fixed packs with listed contents; (c) random packs | **(a).** Nothing random may be sold (`test_u30_store.gd:176-178`), and a carry cap stops hoarding from deciding matches |
| D3 | Coupon pay once there are gameplay sinks | (a) keep 6 / 20 / 30 / 300 and price the new sinks inside it; (b) raise the rates; (c) add earn keys (boss kill, egg step, round milestone) | **(a), with common consumables near a third of a match (about 25-30) and rare ones about one match (80-110).** Changing the rates re-prices the 18 cosmetics the owner has not yet judged (H15) |
| D4 | The day's first-match bonus and the weekly Featured discount under "no timers designed to bring people back" | (a) leave both; (b) set `earn.first_match_of_day` and `featured.discount_pct` to 0, Featured stays as a showcase; (c) fold the 30 into the per-round rate | **(b).** Rule 2 overrides, the worker's own note calls the bonus "the reason to come back each day", and both are one number each in `store.json`; it changes shipped behaviour, so it belongs in the morning report |
| D5 | A2: how a saved build meets the match economy | (a) a gun bought in the match arrives with the saved build, free; (b) the build arrives for a Scrip surcharge; (c) the build is only a preset the Armorer's Bench sells at its prices | **(a) for gunsmith parts, with the bench kept as the only place to change parts mid-match for Scrip.** It is the order's stated default, and the bench (500-3000 Scrip a part) stays a live sink; the soak's Scrip-per-round column will show if it is too generous |
| D6 | A1: the cap on a starting weapon | (a) pistols only (today); (b) any gun with `wall_price` at or under a data cap; (c) a hand list | **(b) with the cap at 600** (Kar98k, Mosin, M1 Carbine, M1 Garand). Measured income is about 3,400 Scrip by round 3, so everyone can own these by round 2 or 3 anyway |
| D7 | A6: the wallet when the profile syncs | (a) local only; (b) part of the synced profile, merged by taking the larger `earned` and the larger `spent` and the union of what is owned; (c) a server-owned wallet | **(b).** `earned` and `spent` only ever grow (`store_wallet.gd:79, 93`), so the merge cannot mint Coupons, and (c) is the real-money road `docs/STORE.md` rules out for now |
| D8 | Where counts and perk-upgrade ownership live | (a) inside `profile["store"]`; (b) their own profile keys, with `StoreWallet` doing only the debit and the ledger line | **(b).** `store.owned` is an own-once list the unlock evaluators read |
| D9 | Does the bank count as a Part A bonus | (a) leave it (older feature, already off in Classic Rules); (b) cap withdrawals in early rounds | **(a), and exclude it from the soak (H6).** It is outside the order, and changing it is a balance change nobody asked for |

## 8. Tests and smokes

**Covers this area now:** section 2.6. The store's purchase contract, bundle arithmetic, the ledger, the gift once, profile 3 / 4 / 5 to 6, the earn arithmetic, client pay, resume pay, the unpaid and practice marks, the price-changed refusal, the host-only weapon rule and "no real money in the table" are all pinned.

**New ones the order needs here:**

| Test or smoke | What it proves |
|---|---|
| unit: a stackable purchase | count up by one, the carry cap refuses, not enough takes nothing, a changed price is refused, one ledger line, the wallet never below 0 |
| unit: a consumable used | the count goes down once per use, never below 0, a practice match does not spend the profile's stock (decide and pin) |
| unit: a perk upgrade bought | idempotent, gated by mastery (D1), all or nothing |
| unit: Classic Rules | with it on, no consumable, perk upgrade, starting weapon or saved build applies, and the match still pays XP and Coupons |
| unit: profile 6 to 7 | wallet, owned, ledger, `earned`, `spent`, `last_earn_day` and the bank survive; safe to run twice |
| unit: the catalogue | `validate()` accepts the new kinds; "nothing random is sold" and "no real currency" extended to them |
| unit: a client cannot bring more than the pack | the host drops unknown ids and anything over the cap (the `sanitize_kits` pattern) |
| unit: the earn arithmetic, re-scoped | the cosmetic claims still hold; new sinks have their own stated pace |
| smoke: extend `smoke_store` or add one | earn, buy a consumable, equip it, start a match, use it, back in the menu the count is one lower, restart, still right |
| two-peer smoke (section 10) | both peers' Coupons are paid (today `smoke_coop` does not check them) |
| balance soak | both profiles with a bank balance of 0; report Scrip per round beside rounds reached and downs |

## 9. Open questions for the lead

1. Has UPDATE 39 merged? The local `master` tip says so (H1). If yes, section 0 says to branch from `master`.
2. D4: may UPDATE 40 switch off the day's first-match bonus and the Featured discount, which the owner received in UPDATE 30? The daily and weekly challenge sets and the Deployment's dated track (`deployments.json` `_doc`) are the same kind of mechanic and feed Coupons at 20 a challenge; they are outside this area.
3. Do consumables earned in play and consumables bought in the Store share one inventory and one carry cap?
4. Should a practice match (Easter Egg Mode, test range) be allowed to use consumables without spending them? Part B's step-select button and the range sandbox would otherwise drain a real stock.
5. Is the bank in or out of Rule 1's "starting kit irrelevant by round 10" (D9)?
6. Should `new_profile()` set `grant_done: true` so a new player gets no rank gift (H9)?
7. The highest T-number in this tree's `docs/DECISIONS.md` is T-509; other branches were not checked.
