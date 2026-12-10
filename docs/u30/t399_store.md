# T-399: the Store's groundwork (UPDATE 30, "lay ground work for a store where players can buy skins new weapons")

Branch `u30-3-store` (worktree `.wt/u22-05-outfits`), cut from `u30-lead` 9516c7c4. Not pushed, not merged.
The long form for the owner is `docs/STORE.md` (how it works, the trust model, what real money would need).

## DECISIONS paragraph (for the lead)

**T-399 (UPDATE 30): the Store's groundwork: Coupons earned by playing, sixteen new skins and two bundles, one seam
for a backend, no money and no weapon yet.** The owner asked to "lay ground work for a store where players can buy
skins new weapons". Built: everything a store needs except taking money (T-396 already ruled real money out: the
game has no accounts and believes the local profile, so a paid purchase could be neither proven nor protected).
*The currency* is **Coupons** ("Canteen Coupons"; the Store's subtitle is "The Canteen"): the plain word first
(T-267), a wartime ration word with no brand in it, and not the Requisition Tokens or Scrip (neither converts).
A tracked match pays 6 per round survived, 20 per challenge finished in it and 30 on the day's first match, at most
300 (`data/gravelight/store.json`); practice matches pay nothing, exactly where XP is refused. A match to round 11
with one challenge is 80 (110 with the day bonus), so two matches buy the cheapest item (a Kill Stamp ink, 180) and
the dearest (the four-outfit bundle, 2,880) is about four and a half regular weeks (642 a week). A profile that has
played gets a one-time gift of (rank - 1) x 15 + prestige x 400, capped at 3,000, given the first time the Store
reads the wallet and flagged so it cannot repeat; it is given lazily, not in the migration, so the migration stays a
pure "add one key" step. *The catalogue* is new work made for the Store and pure data: six camos, four outfit
colourways (one per survivor), three Kill Stamp inks, three chalk marks, two bundles. Charms were left out (a charm
is a procedural model in code, not a data row) and so were calling cards and emblems (they need drawn art files).
Nothing a player could already earn moved behind the Store, and a test holds that line. *One evaluator*: the T-299
evaluator learned `"unlock": {"store": "<item id>"}`, so Customize, the identity sanitizer and the equip setters
needed no special case; Customize shows a store item locked with "In the Store" and a button that opens the Store on
it. *Bundles* cost the parts not yet owned less 20 %; *Featured* is three items a week from a fixed six-week list at
10 % off, turned by the calendar (no server). *The seam* is `StoreBackend` (catalogue, wallet, owned, price,
`purchase(item) -> result`, `pay_match`), with `LocalStoreBackend` (the profile) the only implementation; purchases
are idempotent, all-or-nothing, never take the wallet below zero and are written to a ledger of the newest 100 lines.
*Weapons*: a store weapon is an entitlement that adds a weapon to the Requisition Crate for the whole squad when the
**host** owns it, at the crate's price and with the stats its weapons.json row already has; the crate is rolled on
the host from the host's own profile, so a client cannot add one, and Classic Rules turn it off. **No weapon ships**:
every finished weapon model in the repo is already a game weapon, and the rule was not to make or download one. The
pipe is proven by a test item behind a developer switch (the Loadout's Luger P08 into the crate), and the shelf says
"Weapons: coming soon". The pool only, not a wall buy: a wall needs a place on a map, which is a map edit. *Profile
v6* adds the one key `store` and is right from v4 or v5 (it touches nothing of the friends step). `docs/STORE.md`
lists, as plain steps for the owner, what real money would need: accounts, a server that owns the wallet and the
entitlements, a platform's store or a payment provider and its rules, receipts, refunds, tax, age ratings, a privacy
policy and terms of sale.

## What a player can do now
- Finish a match and see "+N Coupons for the Store" on the After-Action Report under the XP line.
- Open the Store (once the lead wires the link): tabs Featured, Camos, Outfits, Kill Stamps, Chalk Marks, Bundles,
  Weapons; the picked item is shown on the model it is for (a camo or ink on a gun you can change, an outfit on its
  survivor, a chalk mark on a wall), with its price.
- Buy with a confirm ("Buy Sea Lane for 500 Coupons? You will have 740 left."), or be told "Not enough: you have 190
  and need 620 Coupons more (about 8 matches to round 11)".
- Equip from the page (Owned / Equip), or in Customize like anything else; the squad sees it.
- In Customize, see a store item locked with "In the Store" and press "See it in the Store".

## The catalogue

| Item (store id) | Kind | Price | What it is |
|---|---|---|---|
| Sea Lane (`store_camo_sea_lane`) | camo, every weapon | 500 | deep navy paint |
| Signal Flare (`store_camo_signal_flare`) | camo | 500 | rescue orange |
| Primrose (`store_camo_primrose`) | camo | 500 | pale yellow |
| Rose Brass (`store_camo_rose_brass`) | camo, metal finish | 700 | polished rose-pink brass |
| Mint Tin (`store_camo_mint_tin`) | camo | 500 | pale green enamel |
| Clear Skies (`store_camo_clear_skies`) | camo | 500 | sky blue |
| Coastal Patrol (`store_outfit_dutch_coastal`) | outfit, Dutch | 900 | navy, dark helmet |
| Desert Sand (`store_outfit_peg_desert`) | outfit, Peg | 900 | sand drill |
| Foundry Rust (`store_outfit_deacon_foundry_rust`) | outfit, Deacon | 900 | rust orange coveralls, black cap |
| Greenwood (`store_outfit_wren_greenwood`) | outfit, Wren | 900 | forest green, mustard scarf |
| Sea Glass (`store_stamp_sea_glass`) | Kill Stamp ink | 180 | teal |
| Rose Madder (`store_stamp_rose_madder`) | Kill Stamp ink | 180 | pink |
| Tin Leaf (`store_stamp_tin_leaf`) | Kill Stamp ink, metal | 180 | silver |
| North Star (`store_chalk_star`) | chalk mark | 240 | a star with rays |
| Write Home (`store_chalk_heart`) | chalk mark | 240 | a heart |
| Safe Harbour (`store_chalk_anchor`) | chalk mark | 240 | an anchor |
| Squad Colours (`store_bundle_squad_colours`) | bundle | 2,880 | the four outfits (3,600 one by one) |
| Harbour Set (`store_bundle_harbour`) | bundle | 1,456 | Coastal Patrol + Sea Lane + Sea Glass + Safe Harbour (1,820 one by one) |
| Test entry: Luger P08 (`store_weapon_test`) | weapon, **developer switch only** | 300 | proves the weapon pipe; players never see it |

Sixteen skins in four kinds, two bundles. Everything one by one: 8,060 Coupons.

### The earn arithmetic (`store.json` `earn`, `grant`)
- One tracked match = `6 x (round reached - 1) + 20 x challenges finished in it + 30 if it is the day's first`,
  at most 300.
- New player, round 11, one challenge: `60 + 20 = 80`; first of the day: 110. Two matches: 190 >= 180 (an ink). One
  match (110) is not enough for anything: the first item comes after the second match.
- Regular week (six matches to round 13 with a challenge each, on three days): `6 x 92 + 3 x 30 = 642`.
  A chalk mark: under half a week. A camo: under a week. An outfit: a week and a half. The dearest (Squad Colours,
  2,880): four and a half weeks. Everything one by one (8,060): about twelve and a half weeks.
- The gift to a profile that has played at least one match: `(rank - 1) x 15 + prestige x 400`, at most 3,000.
  Rank 30: 435 (a camo short by a little, or two inks). Rank 60: 885 (an outfit short by a little). Rank 20 at
  Prestige 2: 1,085. The cap is reached between Prestige 6 and 8, depending on rank.

## The weapon answer
**No weapon ships; the pipe does.** I looked for a finished, licensed weapon model that no pool uses: there is none.
Every converted weapon GLB in the repo is either a game weapon's own model or the fallback model of one, and the
pack's other guns were never converted (they are not files in the repo). Making or downloading one was ruled out.
So:
- the Weapons shelf says "Weapons: coming soon" and explains in three sentences how store weapons will work;
- the pipe is built and tested with `store_weapon_test` (the Loadout's Luger P08, a pistol the crate does not hold,
  into the crate at tier C, weight 3), which exists only with `"dev_items": true` in store.json or `-- --store-dev`
  on the command line;
- store.json item -> host's profile (`store.owned`) -> `StoreArmory.host_rows()` -> `CrateManager.pool()` -> the
  roll. The roll already runs on the host only, so nothing on the network changed (`gravelight/net/` is untouched).
- What is not built: a **wall buy** for a store weapon (it needs a spot on a map: a map edit), and the clients'
  crate "cycling" pictures do not include the store weapon while the lid is open (they read their own pool, which
  rightly has no store row); the weapon they are handed is right. Worth fixing when a real weapon ships: the host
  would send its extra rows with the match setup.

## The lines for the lead to wire (I did not edit `main_menu.gd`)
In `gravelight/ui/main_menu.gd`:

1. `LINK_HINTS`, one line:
   ```gdscript
   	"Store": "The Canteen: spend the Coupons you earn by playing on new camos, outfits, kill stamps and chalk marks. Nothing costs money.",
   ```
2. `column_rows()`, the main column (the last `return`), after Customize:
   ```gdscript
   		["Customize", open_screen.bind(MenuCustomize)], ["Store", open_screen.bind(MenuStore)], ["Collection", open_screen.bind(MenuArchive)], ...
   ```
3. The wallet, in `_build_footer()` after `head.add_child(col)` (beside the rank bar; a label, so the column's
   up / down wrap is not disturbed):
   ```gdscript
   	head.add_child(WalletBadge.new())   # T-399: "Coupons  1,240", follows the wallet by itself
   ```
   If you would rather have it as a button in a header: `var w := WalletBadge.new(true)`,
   `w.pressed.connect(func() -> void: open_screen(MenuStore))`.

`MenuStore.new()` opens on Featured; `MenuStore.new("<store item id>")` opens on that item (Customize uses it).
The page already carries its own `WalletBadge` at the right of its tabs.

### Files outside my own that I touched (small, marked `T-399`)
| File | What |
|---|---|
| `gravelight/autoload/profile_save.gd` | `CURRENT_VERSION` 6, `_migrate_to_6` (adds `store` only), `new_profile()` merges the store defaults, the "store" kind in `camo_unlocked_on`, store camos left out of a match's "new camo" lines, the earn hook in `finish_match()` and `last_summary["coupons"]` |
| `gravelight/progression/cosmetic_unlocks.gd` | the rule `store` (and its `RULE_KEYS` entry) |
| `gravelight/progression/card_unlocks.gd` | `store` in `RULE_KEYS`, `_one` and `describe` ("In the Store") |
| `gravelight/ui/after_action.gd` | the one line under the XP line |
| `gravelight/ui/menu_cosmetics.gd` | "In the Store" as a store camo's rule text, the "See it in the Store" button on a locked store item, `open_store()` (T-397 owns this file "only for the look": three small additions, no styling) |
| `gravelight/autoload/crate_manager.gd` | `pool()` (crate.json's pool plus the host's store rows, worked out once per match); `roll` and `_tier_of` read it |
| `gravelight/world/mystery_crate.gd` | two loops read `CrateManager.pool()` instead of the table |
| `gravelight/tests/unit/test_profile_v4.gd` | two asserts that pinned the version to 4 now follow `CURRENT_VERSION` |
| `data/gravelight/cosmetics/camos.json`, `outfits.json`, `stamps.json`, `chalk.json` | the sixteen new rows |

**Merge note on the profile version.** T-398 (friends) takes v5 on its own branch. Both branches change
`CURRENT_VERSION`, `new_profile()`, `migrate()` and the two asserts in `test_profile_v4.gd`: keep both steps, in
order (`< 5` then `< 6`), and `CURRENT_VERSION = 6`. `_migrate_to_6` only adds `store` (and only repairs one that is
there), so it is right from v4 or v5 and safe to run twice (tested with a made-up v5 profile). A profile written by
this branch alone is v6 without the friends keys; that only ever happened to `_qa_` and test profiles here. If the
friends step is `if version < 5`, such a profile would skip it, so the friends keys should also be filled by their
defaults on load (as `new_profile()` merging does), or the lead bumps nothing and simply merges friends first.

## Numbers
| What ran (all headless on Windows, or WSL + Xvfb under the render lock) | Result |
|---|---|
| `test_u30_store.gd` (22 tests) | 22 pass, 501 asserts |
| the whole unit suite, once (by accident: `-gtest=` adds to the config's folders, it does not replace them) | 3,786 of 3,787 pass; the one failure is `weapon_holder.gd` in the literal-number scan (lines 2686 to 2698), a file this branch does not touch |
| `check_scripts` | 1,347 scripts, 0 failed |
| `smoke_store` (the real page: earn, open, not enough, buy, equip, the model, Customize's link, restart) | PASS, 47 checks, 17 s |
| the page under WSL at 1920x1080 and 1280x720, every skin once | 40 frames, looked at; see below |

What the smoke shows in numbers: match one pays 110 (round 11, one challenge, the day's first), match two 80, wallet
190; the featured ink costs 162 that week, wallet 28; eighteen more matches to round 13 pay 92 each, wallet 1,684; a
camo (500) and an outfit (900) leave 284; with Dutch's outfit owned the four-outfit bundle is 2,160 instead of 2,880;
after reading the profile back from disk the wallet is 284, the three items are owned and worn, and the ledger's 23
lines add up to the wallet.

**Frames** (main checkout): `morning/screenshots/u30/store/`
- `12_every_skin.png`: all sixteen skins on one sheet with names and prices. `skin_<store id>.png`: each alone.
- `01_featured` to `07_weapons`: the shelves. `08_not_enough`, `09_confirm`, `10_owned`, `11_equipped`: buying.
  Each also as `_720`. `00_over_menu.png`: the page opened by the real main menu's `open_screen`, over its scene.

What looking at the frames changed: the item panel pushed the whole page taller than the screen (wrapping labels
outside a scroll; `MenuScreen` warns of this), so the item's words and buttons now scroll inside the panel and the
price and Buy sit above a bundle's parts; Desert Sand rendered as bright yellow and was toned down to a khaki sand;
Mint Tin and Clear Skies were shown on guns with little or no wood (the MP 40 showed nothing, the BAR only its
handguard: camos only tint a gun's wood, as every camo in the game does) and were too pale, so they are now shown on
the M1 Carbine and the Springfield with deeper colours.

## Not done, and what could not be checked
- **No store weapon ships** (see "The weapon answer"). No wall buy for store weapons. Clients' crate cycling
  pictures do not show a store weapon.
- **Charms, calling cards and emblems** are not on the shelves: a charm is a procedural model in code and cards and
  emblems need drawn art; neither could be done well as data.
- **The main menu link and the wallet in the main menu** are not wired (the menus worker owns `main_menu.gd`): the
  three lines are above. Until then the Store opens only from Customize's "See it in the Store" button.
- **Kill Stamp inks are hard to judge in the Store's preview**: the tally marks are small on the gun (the frames
  show the three colours, but small). A closer camera for inks would be a `MenuModelView` change (not my file).
- **Camos only tint wood**, so on a gun with no wood furniture (the MP 40, most of the BAR) a store camo shows
  little or nothing. That is how every camo in the game behaves; the Store lets you pick the gun it is shown on.
- **Not checked**: the page with a controller in hand (focus order was only exercised by the smoke's button
  presses); the After-Action line in a rendered frame (the summary value and the line's code path are tested, the
  report itself was not rendered); a real online match with the dev weapon (the host rule is unit-tested with the
  peer set to client and to host, not over a live connection); the page after T-397's restyle of `MenuKit` (it uses
  only MenuKit's pieces, so it should follow).
- **The owner's save**: never read or written. Every run used test, `_qa_` or the headless profile path.
- A profile's one-time gift is given in memory on the first read and reaches the disk with the next save (any
  purchase, match end or settings save). Quitting before that gives the same gift again next time, once: no double.

## Follow-up after the merge (the lead's three points)

**1. Heather is gone; Primrose replaces it.** Heather was a purple (hue 291) and violet is the Nachtglas's colour
alone (docs/ART_BIBLE.md section 6). The camo is now **Primrose** (`store_camo_primrose` / `camo_store_primrose`,
tint `[0.93, 0.84, 0.36]`: a pale painted yellow, "the pale yellow of the first flowers after the thaw"), still 500,
still shown on the Kar98k, in the same place in the Featured rotation. It is not the earned Gold again: Gold is
plated metal and darker; Primrose is flat paint and paler (the tone frame shows both).

**The other fifteen against the art bible.** Section 6 keeps two hues for the world: violet (the grade keeps a
saturated hue of 268 +- 20, +- 36 on Mondlicht) for Nachtglas and red (0 +- 12, once +- 18) for blood, and says of a
new asset in those hues: "don't make it". Found, and changed:
- **Deacon's outfit was blood red over the whole body** (cloth hue 2, saturation 0.88). The outfits the game already
  has use red only on a beret, a cap or an armband. It is now **Foundry Rust** (`store_outfit_deacon_foundry_rust` /
  `outfit_deacon_foundry_rust`, cloth `[0.5, 0.3, 0.19]`, hue 22: rust orange, the bible's own "rust" family), same
  price, same places in the rotation and the bundle (whose line now says "navy, sand, rust and green"). To have
  Engine Red back, the old cloth colours were `[0.56, 0.09, 0.07]` and `[0.44, 0.07, 0.06]`.
- **Rose Brass sat inside the red band** (hue 351) and read nearly red on the gun. Its tint moved to a rose pink,
  `[0.92, 0.5, 0.65]` (hue 338); the name and the price stay.
- Left as they are: Rose Madder ink (hue 339, pink, 3 degrees outside the wider red band, and only ever a few tally
  marks); Sea Lane, Clear Skies and Coastal Patrol (blue, hue 210 to 224, clear of violet); Signal Flare (hue 24,
  the bible's fire orange, not red); Mint Tin, Sea Glass, Greenwood (green), Desert Sand, Tin Leaf (no hue) and the
  three chalk marks (chalk white).
- A new test holds the line: `test_no_store_colour_is_nachtglas_violet_or_blood_red` (no store tint, ink or outfit
  part with saturation of 0.3 or more inside hue 232 to 304 or within 18 of red).
- Not mine and not changed, for the lead to know: cosmetics the game already ships sit in those bands too (the
  earned `stamp_violet` ink, hue 271; the earned `stamp_red`; the SMG and shotgun class mastery camos, hue 12 and 0;
  violet accents on the two Prestige outfits).
- Section 7's "albedo saturation under 0.30" is a rule for world materials; the store skins break it on purpose,
  as Gold and the class mastery camos already do. That is point 2.

**2. Tone against the camos the game already has**: `morning/screenshots/u30/store/13_tone_existing_vs_store.png`
(main checkout): the M1 Garand six times from the same camera, top row earned (Olive Drab, Gold, the SMG class
mastery camo), bottom row the Store's (Signal Flare, Clear Skies, Primrose). What it shows: the Store's flat tints
are **louder than the kill camos' baseline** (Olive Drab) and **about as loud as the loudest the game already has**
(Gold, the red mastery camo), not louder than those. What is new is the hue, not the strength: the game had no
bright blue and no mint green gun before. They were not muted. **For the owner**: if a bright blue or mint rifle is
more than this game should show, the six tints are one line each in `data/gravelight/cosmetics/camos.json`
(`camo_store_*`, `look.tint`); halving the distance to grey there is the whole change.

**3. On the joined profile** (`git merge u30-lead`, friends v5 then the Store v6): one headless editor pass for the
new classes, then `test_u30_store` 23 of 23 (558 asserts), the script check 1,361 / 0, `smoke_store` PASS (47
checks), and the pages, the sixteen skins and the sheet rendered again at both sizes (the stale
`skin_store_camo_heather.png` and `skin_store_outfit_deacon_engine_red.png` were removed from the folder).

## What only the owner can do
- Decide whether the game should ever take money. `docs/STORE.md` "What real money would need" is the list, in
  order; every step before the code is a contract or a legal text.
- Say whether the prices and the pace feel right after playing a few matches (they are five numbers: see below).
- Pick the first real store weapon, if one is wanted: it needs a model (bought or made) before it needs code.

## Wiki
**The Store (The Canteen).** You earn Coupons by playing: 6 for every round you survive, 20 for every challenge you
finish, and 30 more on your first match of the day. Spend them in the Store on new camos (one purchase covers every
weapon), an outfit for each survivor, Kill Stamp inks and chalk marks. Bundles cost less than their parts, and parts
you already own come off the price. Three items are Featured each week at a little less. Coupons cannot be bought,
nothing in the Store costs money, and nothing is random: you always see what you are getting and what it costs. What
you buy is yours to equip from the Store or from Customize. Store weapons are coming later: a weapon you own will
join the Requisition Crate for your whole squad when you host, so nobody buys an advantage.

## Morning report lines
- The Store's groundwork is in: you earn Coupons by playing and spend them on 16 new skins and 2 bundles. No money.
- No store weapon ships (no spare finished model in the repo); the way one reaches a match is built and tested.
- `docs/STORE.md` lists what taking real money would need, step by step, for you to decide.

## Five settings to tweak first (all in `data/gravelight/store.json`)
1. `earn.per_round_survived` (6): the main dial for how fast Coupons come.
2. `earn.first_match_of_day` (30): the reason to come back each day; 0 turns it off.
3. `earn.match_cap` (300): the most one match pays.
4. `items[].price` (180 to 900): each item's price; the bundles follow from `bundle_discount_pct` (20).
5. `grant.per_rank` (15) and `grant.cap` (3,000): the one-time gift to profiles that already played.
(Also: `featured.discount_pct` (10; 0 = no discount), `featured.weeks` for the rotation.)

## Review fixes (T-403)

Branch `u30-fix-store` (worktree `.wt/u22-05-outfits`), cut from master f69fe7b6. Not pushed, not merged.

**T-403: the review of the Store's merge: how a match pays Coupons, and four small Store defects.** All seven were
as the review described. *Co-op clients earned no Coupons for rounds* (and kept a best round of 0): `finish_match`
read `GameState.stats` round, which only the authority writes. It now asks `ProfileSave.match_round()`: the stats
value on the authority (host, solo); on a client the larger of the stats value and the rounds it saw this match (the
highest `round_started` it heard, which NetMatch relays, and the mirrored `RoundManager.current_round`). The mirror is
read only after this match saw a round start, because at a match start it still holds the last match's round. That
one value now feeds everything in `finish_match` (best round, the lifetime rounds stat, the Coupons); nothing else
there or in its callees read the stats round. *A campaign or act map paid the maps before it again*: the match now
keeps `round_from` in `cur_match` (1 at the start; `RoundManager.resume_at` sets it to the resumed round through
`ProfileSave.note_round_resume`; on a client, where `resume_at` never runs, the round before the first round it saw
start) and pays `reached - round_from` (`match_award` / `pay_match` / `StoreBackend.pay_match` took an optional
`round_from`, default 1, so a plain match pays exactly what it did). I chose `round_from = left_on` (not
`left_on + 1`): map A pays up to the round it left on minus one, map B pays from that round, so two maps to round 21
pay 20 rounds, what one match to round 21 pays; a `begin_at` start (the launcher's "start at round N") is paid one
round more than it played, 6 Coupons. A map left during its arrival grace pays nothing (it used to pay the map before
again). *The rejoin*: a client that drops goes to the menu, where its match is finished and paid; the rejoin starts a
new match whose count starts at the first round it sees start, so no round is paid twice (and a rejoin left before a
new round started pays nothing). *Debug round jumps*: `RoundManager.debug_set_round` is called by the console's
`round`, the Sherman's console command (`sherman 30|40`), the dev launcher's round skip and about seventy tools and
smokes, which check XP, map unlocks and intel afterwards; calling `mark_practice` there would have broken those
smokes. So `debug_set_round` marks the match **unpaid** (`ProfileSave.mark_unpaid`: no Coupons, nothing else
changes), and the console's own commands that inflate a match's pay (`round`, `give_scrip`, `god`, `noclip`,
`kill_all`, which clears a round at once) mark it practice in `GLConsole.run`, as the tuning panel does; a client
that sends one to the host marks its own match too. *The day's bonus* goes only to a later day than the last one
that had it (ISO dates compared as strings) and only to a match that earned something from rounds or challenges.
*The price at the confirm*: `StoreBackend.purchase(item, expected_price = -1)`; the page fixes the price when the
confirm opens and passes it; a different price is refused with reason `"price"` and the new price, nothing taken; the
page says "The price of X changed: it is N now. Nothing was taken." and shows the confirm again at the new price (or
"Not enough" if the wallet no longer covers it). *Customize* keeps its unsaved edits after the Store: on close it
takes over only the choices the profile changed while the Store was open (`MenuCosmetics.merge_profile_changes`); a
purchase changes no choice, so only what the Store equipped moves. *`-- --store-dev`* now also needs a debug build
**and** a profile other than the player's own (`StoreCatalog.dev_arg_allowed`): `OS.is_debug_build()` alone does
not separate them, because Play.bat and the launcher start the same stock editor binary
(`Godot_v4.7.2-stable_win64.exe --path .`), a debug build. Headless runs use `_headless_profile` (T-389) and tools set
a `_qa_` profile, so they keep the switch; a player's game never has it. `"dev_items"` in store.json is false and
stays the data switch (the tests use `dev_override`). Nothing reads or writes the owner's real save.

Files: `profile_save.gd` (the match-pay part: `match_round`, `match_round_from`, `note_round_resume`, `mark_unpaid`,
`round_from` / `round_hi` / `unpaid` in `cur_match`, the first lines of `_on_round_started`), `round_manager.gd` (one
line each in `resume_at` and `debug_set_round`), `store_wallet.gd`, `store_backend.gd`, `local_store_backend.gd`,
`store_catalog.gd`, `menu_store.gd`, `menu_cosmetics.gd`, `dev_console.gd`, `store.json` (the `_doc` line on earn);
new test `gravelight/tests/unit/test_u30_store_pay.gd` (16 tests).

| What ran (headless, Windows) | Result |
|---|---|
| `check_scripts` | 1,364 scripts, 0 failed |
| `-gselect=test_u30_store` (the old 23 + the new 16) | 39 of 39 pass, 640 asserts |
| the new behaviour tests against the unfixed code (stash) | every one fails except "a plain match pays what it did" (as meant); the four that call new functions do not load there |
| `-gselect=test_profile` | 26 of 26 pass, 225 asserts |
| `smoke_store` | PASS, 22 s |
| `smoke_coop` (host + client process, the round reaches the client) | PASS, 115 s (it does not check Coupons) |

**Not proven**: a live co-op match between two PCs (the client path is unit-tested with `Net.mode` set to client and
the relayed `round_started`, and smoke_coop runs the client's handler without checking the pay), a real drop and
rejoin, and a live campaign run across two maps (`resume_at` is called directly in the tests).

**Found and left (for the lead)**:
- The lifetime `stats.rounds` adds the carried rounds again on every campaign map (the same double count as the
  Coupons had); best round, XP (paid per round started), medals and challenges do not double count. Left as asked.
- The one-time gift by rank (`grant_once`) is worked out the first time the Store reads the wallet, which for a
  brand-new profile is its first match's pay, after that match's XP: a new player gets (rank - 1) x 15 as if they had
  played before the Store. Small; `new_profile()` could set `grant_done: true`.
- Each campaign map has its own 300 cap, so a long campaign run can pay more than one long match. A design call.
- `ui/dev_launcher.gd`'s god mode does not mark practice (not my file; its round skip is unpaid now). Online, a
  console command one player sends changes the match for everyone, but only that player and the host are marked.
- `after_action.gd:370` and `game_over.gd:78` show the round from the stats they are handed; not checked on a client.
