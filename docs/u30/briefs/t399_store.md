# T-399: the store's groundwork (worktree `.wt/u22-05-outfits`, branch `u30-3-store`)

The owner: **"lay ground work for a store where players can buy skins new weapons"**. Read
`docs/u30/WORKER_RULES.md`, then `docs/gravelight/MULTIPLAYER_PROGRESSION.md` (sections 2 to 4c: every cosmetic, the
one unlock evaluator, the tokens), `docs/ONLINE.md` "What your squad sees, and what's trusted",
`data/gravelight/cosmetics/*.json`, `gravelight/progression/*.gd`, `menu_customize.gd`, `menu_cosmetics.gd`,
`data/gravelight/weapons.json` and how a weapon reaches a match (wall buys, the box, `Muster`).

## What this is, and is not
**Groundwork**: everything a store needs except taking money. At the end a player can open a Store screen, see
shelves of skins and a weapons shelf, buy with a currency earned by playing, and wear or use what they bought; and
the code has one clearly marked seam where a real-money backend would attach.
**Not in this update, on purpose** (the lead's decision, DECISIONS T-396): no real money, no price in a real currency,
no "buy currency" button, no payment provider. The game has no accounts and believes the local profile, so a paid
purchase could be neither proven nor protected. **No random paid items** (no crates, no rolls): everything shows what
it is and what it costs. Write `docs/STORE.md`: how it works today, the trust model (a local profile can be edited:
fine for an earned currency, unacceptable for paid goods), and the list of what real money would need (accounts, a
server that owns entitlements and the wallet, a payment provider or a platform's store and its rules, receipts,
refunds, tax, age ratings, a privacy policy), as plain steps for the owner.

## Decisions already made (change one only with a reason in your note)
- **The currency is earned by playing** (per match by rounds survived and challenges; first survey what the profile
  already tracks and the Requisition Tokens, and do not turn tokens into it). Pick an in-world name with the plain
  word first (T-267). Earn rates and every price in `data/gravelight/store.json` with a `_doc`; a new player should
  afford a first small item after two or three matches and the dearest after some weeks: show the arithmetic.
  Existing profiles get a one-time grant by rank so veterans are not starting from nothing (in data).
- **Nothing already earnable moves behind the store.** The shelves hold **new** items made for it, our own work:
  as many as can be made well from what the cosmetics already support without new art files that need a licence
  (camos and colourways are data; cards and emblems only if they can be drawn with the tools the repo already uses).
  Aim for a first catalogue of 12 to 20 skins across at least three kinds, each visibly different in a render, plus
  two bundles. If a kind cannot be done well, leave it out and say so.
- **Weapons without pay-to-win.** A store weapon is an **entitlement that adds a weapon to the match**, for the whole
  squad, when the **host** owns it (solo: you): it joins the box's pool and / or a wall, at the normal Scrip price
  for its class, with stats inside its class's existing range. Build the pipe end to end (`store.json` item →
  profile entitlement → host's match setup → the pool; the host check sits beside `Muster.sanitize_kits`, and a
  client cannot add one). Ship a real weapon on the shelf **only if** a finished, licensed model that no pool uses
  today already exists in the repo (look; purchased packs count, the owner keeps them in); do not make or download a
  model. If there is none, the shelf shows the pipe working with a test item behind a dev flag and the page says
  "Weapons: coming soon"; say plainly in the note that no weapon ships.
- **The seam**: a `StoreBackend` interface (catalogue, wallet, `purchase(item) -> result`, `owned()`), with
  `LocalStoreBackend` (the profile) as the only implementation and the place a server one would go named in
  `docs/STORE.md`. Purchases are idempotent, a failed purchase takes nothing, a bundle with owned parts costs less by
  rule (in data), the wallet can never go negative, and every purchase is written to a small ledger in the profile.
- **One evaluator.** The unlock evaluator (T-299) learns the rule "owned in the store", so Customize shows a store
  item locked with "In the Store" and a way there, and the identity sanitizer needs no change (store skins are ids in
  the same tables). Classic Rules do not touch cosmetics.
- **Featured and rotation** in data (a featured row that changes by the calendar week from a fixed list; no server).

## What to build
`data/gravelight/store.json`; `gravelight/progression/store_catalog.gd`, `store_backend.gd`,
`local_store_backend.gd` (names yours); profile v6 (wallet, owned, ledger, the grant-done flag); the earn hook at the
end of a match beside the XP award (shown on the After-Action Report as one line; that file is yours for that one
line); `gravelight/ui/menu_store.gd` (a `MenuScreen`: Featured, shelves by kind, a preview of the item on the model or
weapon with `MenuModelView`, price, Buy with a confirm, Owned / Equip, "not enough" saying how much more) and a small
`WalletBadge` control for the lead to place in the main menu's header. Built from `MenuKit`'s existing pieces; T-397
is restyling those at the same time, so do not copy their styling into your files and do not edit them.

## Tests and proof
`test_u30_store.gd` (the catalogue validates: ids unique, every grant exists in its cosmetics table, prices positive,
no item grants something another rule already unlocks; buy, buy twice, cannot afford, bundle arithmetic; the ledger;
profile 4/5 to 6; the grant once; the evaluator; a client cannot bring a store weapon the host does not own; the earn
arithmetic). A smoke `smoke_store` through the real page: earn, open, buy, equip, see it on the model, restart, still
owned. The page rendered under WSL at 1920x1080 and 1280x720 (lock; frames to `morning/screenshots/u30/store/`),
with every new skin shown once so the lead can judge them.

## Hand back
Note `docs/u30/t399_store.md` (DECISIONS paragraph first; the catalogue as a table with prices and the earn
arithmetic; the weapon answer; the lines for the lead to wire; not done). Hand back short.
