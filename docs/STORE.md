# The Store (UPDATE 30, T-399): groundwork

The owner: "lay ground work for a store where players can buy skins new weapons".

**What this is.** Everything a store needs except taking money. A player opens the Store, sees shelves of skins and a
Weapons shelf, buys with a currency **earned by playing**, and wears or uses what they bought. The code has one
marked seam where a real-money backend would attach.

**What this is not, on purpose** (DECISIONS T-396). There is no real money, no price in a real currency, no "buy
currency" button, no payment code and no payment provider. Nothing is random: every item shows what it is and what it
costs before you buy. The reason is in "The trust model" below.

## How it works today

### The currency: Coupons
- Plain name **Coupons** (in the world: "Canteen Coupons"; the Store's subtitle is "The Canteen").
- Coupons are **only ever earned by playing**. They are not Requisition Tokens and not Scrip, and neither turns into
  them.
- One finished, tracked match pays (`data/gravelight/store.json`, `earn`):

  | What | Key | Pays |
  |---|---|---|
  | each round you survive (the round reached minus 1) | `per_round_survived` | 6 |
  | each challenge finished in that match | `per_challenge` | 20 |
  | your first match of the calendar day | `first_match_of_day` | 30 |
  | the most one match can pay | `match_cap` | 300 |

  A practice map, Easter Egg Mode, a Cheats lobby or a hand-tuned feel pays nothing (the same matches that pay no XP).
- The match's Coupons are one line on the After-Action Report, under the XP line: "+110 Coupons for the Store".
- **The one-time gift** (`grant`): a profile that has already played gets `(rank - 1) x 15 + prestige x 400` Coupons,
  at most 3,000, once. A brand-new profile gets nothing (it has earned nothing yet). The gift is given the first time
  the Store reads the wallet and is flagged in the profile (`store.grant_done`), so it can never be given twice.

### The arithmetic
- A new player's match to round 11 with one challenge done: `10 x 6 + 20 = 80`, and 110 with the day's first-match
  bonus. Two such matches (190) buy the cheapest thing, a Kill Stamp ink (180). One match does not.
- A regular week (six matches to round 13 with one challenge each, on three days): `6 x 92 + 3 x 30 = 642`.
- The dearest thing, the four-outfit bundle (2,880), is about four and a half such weeks. A single outfit (900) is
  about a week and a half; a camo (500) is under a week.
- These claims are tested (`test_u30_store.gd`, `test_the_earn_arithmetic`), so a change to the numbers that breaks
  them is seen.

### The shelves (the first catalogue)
All of it is new, made for the Store, our own work, and pure data (colours and strokes: no art files).
**Nothing a player could already earn was moved behind the Store** (tested).

| Shelf | Item | Price |
|---|---|---|
| Camos (every weapon) | Sea Lane, Signal Flare, Primrose, Mint Tin, Clear Skies | 500 each |
| Camos | Rose Brass (a metal finish) | 700 |
| Outfits | Coastal Patrol (Dutch), Desert Sand (Peg), Foundry Rust (Deacon), Greenwood (Wren) | 900 each |
| Kill Stamps (ink) | Sea Glass, Rose Madder, Tin Leaf | 180 each |
| Chalk Marks | North Star, Write Home, Safe Harbour | 240 each |
| Bundles | Squad Colours (the four outfits) | 2,880 (3,600 one by one) |
| Bundles | Harbour Set (Coastal Patrol, Sea Lane, Sea Glass, Safe Harbour) | 1,456 (1,820 one by one) |
| Weapons | "Weapons: coming soon" | nothing to buy |

- **Bundles** cost the sum of the parts you do not own yet, less `bundle_discount_pct` (20). A part you already own
  comes off the price before the discount. When you own every part you own the bundle.
- **Featured**: a row of three items that changes every Monday, from a fixed list in `store.json` (`featured.weeks`,
  six weeks, then round again; no server). Featured items cost `featured.discount_pct` (10) less that week. Set it to
  0 to turn the discount off; everything is always on its own shelf at its usual price.

### What you do with what you bought
- A bought skin is unlocked like any other. The game's one unlock evaluator learned the rule "owned in the Store"
  (`"unlock": {"store": "<store item id>"}` in the cosmetics tables), so Customize, the squad's view of you and the
  checks on what you may wear all work without special cases.
- In **Customize** a skin from the Store that you do not own is locked, says "In the Store", and has a button that
  opens the Store on that item.
- On the Store page, an owned item shows **Owned** and an **Equip** button (an outfit goes on its survivor, a camo or
  ink on the weapon shown, a chalk mark becomes yours). You can change it in Customize like anything else.
- Classic Rules do not touch cosmetics.

### Weapons: the pipe is built, no weapon ships
- A store weapon is not a stronger gun for the buyer. It is an **entitlement that adds a weapon to the match for the
  whole squad when the host owns it** (solo: you). It joins the Requisition Crate's pool at the crate's usual Scrip
  price, as the weapons.json row everybody already has: no new stats.
- The pipe, end to end: a `store.json` item with a `weapon` block -> the host's profile owns it ->
  `StoreArmory.host_rows()` at match setup -> `CrateManager.pool()` (the crate's own table plus those rows).
  The crate is rolled by the host only, so a client's profile is never asked: **a client cannot bring a store weapon
  the host does not own**, and a claim sent over the network is thrown away (`StoreArmory.sanitize_client_claim`,
  beside `Muster.sanitize_kits`, which already drops anything it does not know). Classic Rules turn store weapons off.
- **No weapon ships in this update.** The rule was: only a finished, licensed model that no pool uses today. There is
  none in the repo: every converted weapon model is already a game weapon. So the shelf says "Weapons: coming soon",
  and the pipe is proven by a test item (`store_weapon_test`, the Loadout's Luger P08 into the crate) that only exists
  with the developer switch (`"dev_items": true` in store.json, or start the game with `-- --store-dev`).
- To ship a weapon later: add its model and its weapons.json row as for any weapon, then one item in store.json with
  `"kind": "weapon"` and `"weapon": {"id": ..., "crate": {"tier": ..., "weight": ...}}`. No code.

### Where things are
| What | Where |
|---|---|
| every number, every price, the shelves, Featured | `data/gravelight/store.json` (its `_doc` explains each key) |
| the skins themselves | `data/gravelight/cosmetics/camos.json`, `outfits.json`, `stamps.json`, `chalk.json` (ids with `store` in them) |
| reading and checking the catalogue, prices, bundles, Featured | `gravelight/progression/store_catalog.gd` (`StoreCatalog`) |
| the wallet, what is owned, the ledger (pure, on a profile) | `gravelight/progression/store_wallet.gd` (`StoreWallet`) |
| **the seam** | `gravelight/progression/store_backend.gd` (`StoreBackend`) |
| the only implementation: the local profile | `gravelight/progression/local_store_backend.gd` (`LocalStoreBackend`) |
| store weapons into the match | `gravelight/progression/store_armory.gd` (`StoreArmory`), `CrateManager.pool()` |
| the page, the wallet control | `gravelight/ui/menu_store.gd` (`MenuStore`), `gravelight/ui/wallet_badge.gd` (`WalletBadge`) |
| the profile | version 6, key `store`: `wallet`, `owned`, `ledger`, `grant_done`, `earned`, `spent`, `last_earn_day` |

Every change to the wallet (a match's pay, the gift, a purchase) is a line in the ledger (the newest `ledger_max`,
100). A purchase is all or nothing: a failed one changes nothing, the wallet can never go below zero, and buying
something you own costs nothing and changes nothing.

## The trust model
The game has **no accounts**. Your progress is a file on your own computer (`profile.json`), and the game believes
it. Anyone can open that file and give themselves Coupons or mark items as owned.

- **For an earned currency this is fine.** It is the same trust the game already gives ranks, camos and challenges:
  the only person a cheat fools is themselves, and nobody paid for anything. A squad sees a skin's id and draws it;
  seeing a skin somebody did not earn harms nobody.
- **For paid goods it is unacceptable.** If Coupons or items cost money, an editable file means anyone gets them for
  nothing, a paying player cannot prove what they bought (a lost file is a lost purchase), and a refund cannot take
  anything back. That is why no money is taken here.
- **Weapons** are checked where it matters: only the host's own profile decides what joins the match, so a client
  cannot add one. A host who edits their own file can add the test weapon to their own lobby; it is a normal gun at
  the normal price, so nobody gains over anybody.

## What real money would need (plain steps, for the owner)
None of this is started. Each step is a decision or a contract only the owner can make; the code side of each is
small next to it.

1. **Accounts.** A player must be a known person on a server, not a file. Either the platform's account (see step 3:
   the simplest) or your own sign-in (e-mail or a sign-in provider), with a way to recover an account.
2. **A server that owns the wallet and what is owned.** The server, not the profile file, must hold the balance and
   the entitlements and must decide every purchase. The game then asks it: "what does this player own?" The lobby
   service the game already uses for finding matches is the natural home, but it would need real tables, access
   rules and backups, and somebody to run it. The host check for store weapons would ask the server too.
3. **A payment provider or a platform's store.** Two roads:
   - **A platform's store** (the store of the PC or console platform you ship on): it takes the payment, handles
     tax and refunds in most countries, and gives the game a receipt. It takes a share of every sale and has rules
     you must follow (for example: on some platforms every paid item must be sold through the platform's own
     wallet). This is the usual road for a small team.
   - **A payment provider of your own** (card payments on your own website): you keep more of each sale but you are
     the seller: tax, refunds, fraud and chargebacks are yours. Not possible inside most platforms' rules for an
     in-game store.
4. **Receipts.** Every purchase must be checked on the server against the platform's or the provider's receipt
   before anything is granted, and granted exactly once even if the message arrives twice (the Store's purchases are
   already written to be safe to repeat).
5. **Refunds.** When a purchase is refunded or charged back, the server must take the item or the currency back,
   and the game must cope with an item that was worn and is gone.
6. **Tax.** Sales tax or VAT is owed where the buyer lives. A platform's store usually collects it for you; on your
   own you need a tax service and an accountant.
7. **Age ratings.** In-game purchases must be declared to the rating boards, and the store pages must say so.
   Random paid items (loot boxes) bring stricter rules and are banned in some countries: the Store has none and
   should stay that way.
8. **A privacy policy and terms of sale.** Accounts and purchases are personal data. You need a written privacy
   policy, terms of sale (what a purchase is, that it is a licence, how refunds work), a way for a player to ask for
   their data or have it deleted, and parental consent rules for young players where the law asks for it.
9. **Then the code**, in this order: a second `StoreBackend` (the seam: see below) that talks to the server; the
   profile's `store` key becomes a cache of what the server says; a "sign in" step; only then a way to buy the
   currency or an item with money, on a page the platform's rules allow.

### The seam
`gravelight/progression/store_backend.gd` is the only door between the game and "where the wallet lives". The page,
the wallet control, the After-Action line and the earn hook only talk to `StoreBackend.current()`:

- `catalogue()`, `price(item)`, `featured()`: what is for sale and what it costs today
- `wallet()`, `owned()`, `owns(item)`, `ledger()`: what the player has
- `purchase(item) -> {ok, reason, item, charged, balance, already, granted, short}`
- `pay_match(round_reached, challenges_done)`: the earn hook
- `takes_real_money()`: false, and tested to be false

`LocalStoreBackend` (the profile file) is the only implementation. A server-backed store is a second class that
extends `StoreBackend` and is put in place with `StoreBackend.use(...)` at start-up; nothing else in the game changes.
Two things would have to move with it: the unlock rule "owned in the Store" reads `profile.store.owned` (a server
backend would keep that list in step with the server), and `StoreArmory.host_rows()` already asks the backend.

## Changing things (no code)
- A price, an earn rate, the gift, the bundle discount, Featured's list and discount: `data/gravelight/store.json`.
- A new skin: add its row to the cosmetics table (`"unlock": {"store": "<store item id>"}`), then its item in
  store.json. `StoreCatalog.validate()` (run by the tests) refuses an item whose grant does not exist, whose price is
  not a whole number above 0, or whose cosmetic can also be earned another way.
- Never put a real currency sign or a real price in store.json: a test fails if one appears.
