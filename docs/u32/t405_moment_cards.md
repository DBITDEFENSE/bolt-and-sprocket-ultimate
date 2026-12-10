# T-405: a best moment made into a calling card or an emblem, through the Store (UPDATE 32)

The owner, right after asking for after-action films made from a match's best stills: "now have the option to turn
those into custom calling cards or emblems to sell on the store". Branch `u32-3-cards` (worktree `.wt/u22-05-outfits`),
cut from master 489d13e7. Not pushed, not merged.

## DECISIONS (T-405)

**T-405: Your Moments: the Store prints a player's own best moment as a calling card or an emblem; the picture never
leaves the PC.** *The reading of "sell on the store"*: the Store sells the **service** of making them, for Coupons.
The other reading, players selling their cards to each other, is not built: it needs the pictures on a server,
moderation, and a wallet a server owns (Coupons live in an editable local file, so a trade between players could not
be trusted: the same wall as real money in docs/STORE.md). *The shelf* is a new tab, **Your Moments** (the plain word
first, T-267; its line names the darkroom), the last tab after Weapons. It lists every saved moment that still has its
picture (`user://moments/<match>/NN_kind.jpg`, read from each match's `match.json`), newest match first, each with its
line, map, date and round; a record without a still (headless, `_qa_`) or whose file was pruned is not listed. With
none it says "Play a match: your best moments are saved here." and sells nothing; with Settings > Save my best moments
off it says so (and still lists the pictures already saved). *What is made*: a calling card in the exact shape every
card is drawn in (cards.json layout "unit", 1000 x 200, 5:1; the file is that size, the size of the stock card art) or
an emblem, square, 256 x 256 (the stock emblems' size; drawn at most 206 px on a large card and 440 px in the phone
export), both JPEG at quality 0.9, never the 1280 px still. *Crops*: three each, cheap and enough. The card's 5:1 band
spans the whole width of a 16:9 still, so left / centre / right would do nothing: the card's band moves **Higher /
Middle / Lower** (band centre at 0.30 / 0.42 / 0.62 of the height; Middle, a little above the centre, is the default),
and the emblem's square (the full height) moves **Left / Centre / Right** (centre at 0.22 / 0.50 / 0.78 of the width;
Centre is the default). The preview is the very picture that will be written (half size for a card, 200 px for an
emblem), and under it the whole still small with the crop outlined. *Prices* (store.json `moments`): a calling card
**500 Coupons**, an emblem **300**: the card costs what a camo does (500, the shelves' middle: an ink 180, a chalk mark
240, an outfit 900), the emblem less, between a chalk mark and a camo. Making the other kind or another crop of the same
moment is a new item at the full price. *The purchase* goes through the seam like every other:
`StoreBackend.make_custom(request, expected_price)` (`LocalStoreBackend` is the only implementation): the confirm box
shows the price and fixes it, a different price at the click is refused ("price", nothing taken, the confirm comes back);
the same moment + kind + crop again is "already", nothing charged (a second click never charges twice); all or
nothing in this order: the checks that take nothing (kind, already made, the cap, the price, the wallet), then the
picture is made and written (a missing or unreadable still, or a failed write, stops here with nothing taken), then
the Coupons (failing that, the file is deleted again), then the item and the profile save; one ledger line ("buy",
ref the new id); `[store]` lines for the shelf, the moment, the kind, the crop, the ask, the make and its result.
*Where it lives*: `user://custom_cards/<id>.jpg` beside the profile (not inside `moments/`, whose folders are pruned to
the newest 20), and the profile key `custom_cosmetics` = {`next`, `items`: [{`id`, `kind`, `file`, `line`, `map_id`,
`map_name`, `date` (the match's day), `made` (the purchase day), `crop`, `source` (the request key)}]}. Ids are
`custom_card_<n>` / `custom_emblem_<n>` from one counter that never goes back (a deleted number is never reused, so no
cache can show an old picture under a new item). The key is added lazily, so **no profile version step** (a profile
without it has none). A headless run or a `_qa_` / test profile uses `user://_qa_custom_cards/` and reads moments from
`user://_qa_moments/`, never the real folders. *The cap*: **24** custom items per profile (cards and emblems together,
store.json `moments.cap`); at the cap the shelf says so and points to Customize. *Delete*: in Customize > Player Card,
"Delete this one" under the picker with a confirm that says the picture is gone for good and **the Coupons are not
refunded**; a worn item comes off the card (the stock default shows), the profile is saved and the squad told at once.
*Using it*: Customize > Player Card (`menu_card_editor.gd`; the brief named `menu_cosmetics.gd`, but cards and emblems
are picked in the card editor) lists the player's own first, marked "Yours · only you see the picture", pickable like
any unlocked part; the Store's "Made" panel also has "Wear it on your card". A missing or unreadable file never breaks
anything: the card draws the stock default card, the emblem the stock default emblem. *What other players see*: never
the picture. **Two stock stand-ins** were added to cards.json, **Field Photo** (`card_field_photo`, a sepia lens with
rays) and **Field Photo** (`emblem_field_photo`, the lens in a brass ring), drawn by our own `tools/gen_card_art.py` into
the existing `assets/ours/cards/` folder (our own work; its LICENSE / SOURCE already cover every file the generator
writes; the manifest is current). They unlock by a new rule `{"custom": "<kind>"}` (owning one of that kind; both
evaluators know it), so a viewer who sees a Field Photo knows the player made one from a moment. `PlayerIdentity.
build_local()`, where every outgoing path starts, sends `CustomCards.public_id()`: a custom id becomes its stand-in
before it leaves the PC; the sanitizers are unchanged, so a custom id arriving from anyone (a modified client) falls
back to the default like any unknown id. *The local draw*: `PlayerCard` swaps a stand-in back for the local player's
equipped custom id (`CustomCards.local_view`): always for `for_pid(local pid)` and the card editor's preview; for a
card handed over as an identity alone (the scoreboard rows, the exfil end card, the main menu footer, the lobby's own
card and roster rows) when the identity's Customize-only fields (tag, friend code, title, favourite, showcase ids,
outfits, chalk, gestures, quick chat) match the local profile's (rank and the stat numbers are left out: they move
during a match before the squad's copy is sent again). *Why the line is where it is*: showing one player's own
picture on another player's screen is a decision about what strangers can put in front of each other, and it needs a
way to send and to moderate pictures; that is the owner's decision and it is not made (see "Crossing the line").
*The seam for real money* is untouched: Coupons only, `takes_real_money()` false, docs/STORE.md unchanged.

## Files

- New: `gravelight/progression/custom_cards.gd` (CustomCards: the crop, the moments on disk, the profile's items, the
  files, `public_id`, `local_view`), `gravelight/tests/unit/test_u32_cards.gd` (19 tests), this note,
  `assets/ours/cards/bg/card_field_photo.jpg`, `assets/ours/cards/emblem/emblem_field_photo.png` (+ `.import`).
- Changed: `data/gravelight/store.json` (the `moments` block, the shelf, the `_doc` sentence),
  `data/gravelight/cosmetics/cards.json` (the two stand-in rows), `gravelight/progression/store_backend.gd`
  (`custom_price`, `make_custom`: the seam's contract), `local_store_backend.gd` (`make_custom`), `card_unlocks.gd` and
  `cosmetic_unlocks.gd` (the `custom` rule), `gravelight/net/player_identity.gd` (`build_local` sends the stand-in; one
  doc line in `sanitize`), `gravelight/ui/player_card.gd` (`local_view` in `texture_px` / `for_pid`, custom pictures in
  `_background`, `_emblem_art`, `art_texture`, `item_name`; a square custom emblem gets the card's frame),
  `gravelight/ui/menu_store.gd` (the shelf, the side panel, `make_confirmed`, `equip_custom`; `_focus_later`: the focus
  after a purchase is set next frame only if the button is still on the page; `buy_confirmed` used it too, which
  removes the engine error `grab_focus: !is_inside_tree()` that test_u30_store_pay printed between two tests),
  `gravelight/ui/menu_card_editor.gd` (custom rows, Delete with its confirm, "Make one from your moments (Store)",
  `apply_draft` accepts an owned custom id, `identity_for` shows the picture).
- Not touched: every friends / lobby / menu file the other workers own (`friends_*`, `menu_lobby.gd`, `main_menu.gd`,
  `menu_kit.gd`, `menu_screen.gd`, `friend_row.gd` ...), `supabase/`, the bots, `net.gd`, `lobby_service.gd`. Those
  pages draw through `PlayerCard`, the helper that changed.

## Every place a card or emblem id leaves the PC, and how it is covered

| Path | Code | Covered by |
|---|---|---|
| Client -> host, joining | `Net._on_connected`: `_rpc_identity(build_local())` | `build_local` sends the stand-in; test: the raw blob |
| Client -> host, after an edit | `Net.send_identity` (client branch) | same |
| Host's own roster row -> every client | `Net._become_host`, `send_identity` (host): `sanitize(build_local())` | test: `sanitize(build_local())` |
| Host relays every peer | the roster broadcast of host-sanitized blobs | test: `sanitize_peer` of the blob; a forged custom id becomes the default |
| Lobby row (Supabase), host's card | `LobbyService.create`: `lobby_card(sanitize(build_local()))` | test: `lobby_card(sanitize(build_local()))` |
| Lobby row, roster | `LobbyService.roster_rows`: `lobby_card(Net.identity(pid))` | test: `lobby_card(Net.identity(local))` |
| Friends service register / heartbeat | `FriendsService._my_card()` | test: `Friends._my_card()` |
| Anything new | | test: no file in `gravelight/net/` or `autoload/net.gd` reads `profile.equipped` but `player_identity.gd` |

No path sends a file, a path or a picture (the test checks every shape above for `custom_`, `.jpg` and `user://`).

## What was run (headless only, Windows, on the final code)

| What | Result |
|---|---|
| one editor pass (`--editor --quit-after 900`) for the new class and the two art files | ok, imported |
| `check_scripts` | 1,367 scripts, 0 failed |
| `-gselect=test_u32_cards` | 19 / 19 pass, 463 asserts |
| `-gselect=test_u32` (moments + cards) | 34 / 34 pass, 572 asserts |
| `-gselect=test_u30_store` (store + store_pay) | 39 / 39 pass, 640 asserts |
| `-gselect=test_player_card` (the card editor, the renderer, every card has art) | 20 / 20 pass, 3,010 asserts |
| `-gselect=test_player_identity` | 15 / 15 pass, 107 asserts |
| `smoke_store` | PASS, 21 s, 0 script errors |
| `smoke_menus`, `smoke_menus_pad` (matched by the filter) | PASS (10 screens each), 0 script errors |
| `python -I tools/assets_manifest.py --check` | current, 117 folders |

The tests make their own stills (a generated 1280 x 720 Image in red / green / blue bands with a white left quarter,
saved as JPEG in `user://_test_u32_cards_<pid>/`), so every crop position is checked by colour; the last test compares
the owner's real `user://moments/`, `user://custom_cards/` and profile (file lists and times, read only) with how they
were before the file ran.

## Not proven

- **Nothing was seen on a screen.** No rendered run: the shelf, the crop preview and the outlined still, the made card
  on the Player Card, the framed square emblem, and the Field Photo art at small sizes were never looked at. The side
  panel holds two pictures (500 x 100 and 320 x 180) plus the words inside its scroll; it should fit the 560 px panel.
- **No real still was available headless** (T-402's capture has never run on a screen): the JPEGs a real match writes
  were never cropped; the generated test stills stand in for them.
- The local draw for cards handed over as an identity alone (scoreboard rows, exfil end card, main menu footer, the
  lobby's own card) is unit-tested with the identities those pages build, not in a live co-op match. The lobby
  browser's row of your own lobby (`lobby_card` shape, no friend code or outfits) shows the Field Photo. Edge case: on
  your own screen, another player whose Customize-only fields all equal yours (no tag, no friend code, defaults
  everywhere) and who also wears a Field Photo would be drawn with your picture; nobody else ever sees it.
- A controller walk through the shelf (focus moves onto a moment, then Make / Crop / Make it) was exercised by button
  presses in the test only.

## Crossing the line (what showing the picture to other players would take)

The owner's decision. It would need: a place to put pictures (the friends service's database has none; a storage bucket
with per-player write rules), a size and format limit and a server-side re-encode (strip metadata, fixed 1000 x 200 /
256 x 256), **moderation** (an automatic check for nudity, gore and hate symbols before anyone else sees one, a report
button on every card, a human who reviews reports, a way to remove a picture and block its maker), accountability for
abuse (today a player is a friend code and a secret, not an account), a viewer setting "show other players' pictures"
(off by default, off for the youngest players), an age-rating answer for user-made content, and lines in a privacy
policy and terms. In co-op it would also need a picture channel between peers (chunked, size-capped), or a fetch from
that store by id; the stand-in would stay the fallback for everyone who has the setting off.

## Wiki

**Your Moments (Store).** The game saves pictures of your best moments in a match. In the Store, on the Your Moments
shelf, pick one and have the darkroom print it as a calling card (500 Coupons) or an emblem (300 Coupons). Choose the
crop (higher, middle or lower for a card; left, centre or right for an emblem): the preview is exactly what you get.
Wear it in Customize > Player Card, where your own are marked "Yours". Only you see the picture: your squad, the lobby
and your friends see a Field Photo card or emblem in its place. You can keep 24; deleting one does not refund the
Coupons. Pictures live on your PC only (`custom_cards` beside your profile).

## Morning report / launcher news lines

- New in the Store: turn one of your best moments into your own calling card or emblem (500 / 300 Coupons).
- Only you see the picture; everyone else sees a Field Photo stand-in. Showing it to others is your call (the note
  lists what it would take: storage, moderation, a viewer setting).
- Not seen on screen yet: open the Store's Your Moments shelf after a real match and check the crop and the card.

## Five settings to tweak first (data/gravelight/store.json `moments`)

1. `card_price` (500) and `emblem_price` (300).
2. `cap` (24): how many a profile keeps.
3. `card_crops` (`high` 0.3, `middle` 0.42, `low` 0.62): where the card's band sits.
4. `emblem_crops` (`left` 0.22, `centre` 0.5, `right` 0.78) and `emblem_v` (0.45).
5. `emblem_size` (256) and `jpg_quality` (0.9).
