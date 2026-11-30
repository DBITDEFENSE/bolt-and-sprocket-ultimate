# GRAVELIGHT multiplayer progression ("The Squad", UPDATE 22)

The design for UPDATE 22 (`docs/work_orders/UPDATE_22.md`). Decisions: `docs/DECISIONS.md` T-297 onward. Section notes:
`docs/u22/t<NNN>_<slug>.md`. This page is the contract the section workers build against: **the names, the profile v4
schema, the identity payload and who checks what.** If code and this page disagree, fix one of them in the same
commit.

Goal in one line: your progress stops being a private file. Your squad sees your card, rank, outfit and camos; in a
match you all see each other's medals; at the end everyone's XP fills on one shared screen; there is always a next
thing to grind for together. **Cosmetic power only** (nothing here makes a player stronger than the existing Loadout
already allows), **no real money, no loot boxes**, everything is earned by playing.

## 1. What exists (before UPDATE 22)

| System | Where | One line |
|---|---|---|
| Rank 1–60 | `ProfileSave.rank()`, `progression.json` `rank_curve` | XP from kills, headshots, rounds, revives, doors, eggs, intel (`xp` table) |
| Prestige (Commendations) 0–10 | `ProfileSave.do_prestige()`, `progression.json` `commendations` | at rank 60: rank back to 1, an emblem per prestige; Muster unlocks survive |
| Unlocks | `progression.json` `unlocks`, `profile.unlocked`, `profile.equipped` | calling cards, emblems, cap styles, menu themes, round-stamp inks by rank; equipped in Challenges |
| Weapon camos | `ProfileSave.camo_for`, `progression.json` `camos` | kill thresholds Olive Drab → Gold; **Nachtglas** when every base weapon is Gold |
| Challenges | `progression.json` `challenges.pool` (14), `menu_challenges.gd` | 3 active per map, match or career scope, pay XP + a card |
| Dossiers | `ProfileSave.dossier_level`, `dossiers.json`, `menu_dossiers.gd` | per-survivor XP levels that open story pages |
| Loadout (the Muster) | `muster.json`, `muster.gd`, `menu_muster.gd`; `docs/gravelight/PROGRESSION.md` | sidearm + Field Habits per survivor; sent to the host as `kits` |
| Intel Archive | `ProfileSave.intel_rows`, `menu_archive.gd` | found intel, cabinet, homages, hints |
| Bank | `bank_card.gd`, the savings bank (T-136) | Scrip savings kept in the profile, 1% a round |
| Career stats | `profile.stats`, `menu_stats.gd` | matches, kills, headshots, downs, revives, eggs, Scrip, rounds, boards, doors |
| Scoreboard | `coop_hud.gd` `Scoreboard` (T-183, T-243, T-297) | hold Ctrl / Back: name, state, Scrip, kills, tonics |
| Spectate | `NetMatch.spectate_name()`, `coop_hud.gd` | after bleeding out, watch a teammate |
| Back to lobby | `Net.return_to_lobby()` | the host takes everyone back to the lobby after a match |
| Usernames on the HUD | `Net.label_name(pid)` (T-297) | humans show their lobby name, bots and companions their survivor |

All of it lives in `user://gravelight_profile.json` (profile v3) and, in co-op, none of it but the Loadout reached the
other players.

## 2. What UPDATE 22 adds (and what it doesn't touch)

| § | Adds | Code home |
|---|---|---|
| 2 | **Player Card**: background, emblem, name, squad tag, rank badge, title, favourite survivor, 3 showcase slots; one cached renderer in 3 sizes; editor (Customize > Player Card); PNG export; bot cards (T-301, `docs/u22/t301_player_card.md`) | `gravelight/ui/player_card.gd` (`PlayerCard`), `image_text.gd`, `player_card_view.gd`, `menu_customize.gd`, `menu_card_editor.gd`, `gravelight/progression/card_unlocks.gd` (`CardUnlocks`), `data/gravelight/cosmetics/cards.json`, art `assets/ours/cards/` (`tools/gen_card_art.py`) |
| 3 | **Veteran Levels**, **Requisition Tokens**, **Squad Bonus** XP, **Medals**, **Weapon Levels** + challenge camos + class mastery, survivor mastery outfits/titles, **Map Mastery**, the **Deployment** track | `gravelight/progression/*.gd`, `medals.json`, `deployments.json`, `progression.json` |
| 4 | **Daily / Weekly / Squad Orders / Career / Sealed Orders** challenges, the Challenges screen rebuilt | `challenges.json`, `gravelight/progression/challenge_board.gd`, `menu_challenges.gd` |
| 5 | **Outfits** (28 colourways; hero kits a follow-up), teammates' camos on `RemoteBody`, **Charms**, **Kill Stamps**, the Customize pages (T-302, `docs/u22/t302_outfits.md`) | `cosmetics/outfits.json`, `charms.json`, `stamps.json`, `gravelight/progression/outfit_look.gd` (`OutfitLook`), `gravelight/weapons/weapon_cosmetics.gd` (`WeaponCosmetics`, `CharmSway`), `remote_body.gd`, `menu_customize.gd`, `menu_cosmetics.gd` |
| 6 | Lobby: 3D squad lineup, host settings (tags, vote, Classic, Egg Mode, start round), kick, **Play Again**, recent squadmates, share code | `menu_lobby.gd`, `lobby_service.gd`, `net.gd` |
| 7 | In match: intro lineup, **medals feed**, Scoreboard upgrade, spectate card, **Gestures**, **Chalk Marks**, **Quick Chat**, cards on pings | `coop_hud.gd`, `gravelight/ui/squad_feed.gd`, `gravelight/net/squad_social.gd` |
| 8 | **After-Action Report**: the shared end screen with every player's XP filling at once, squad awards, Play Again vote | `gravelight/ui/after_action.gd` |
| 9 | **Profile v4**, 3 rolling backups, export / import, the **identity** payload and its sanitizer | `profile_save.gd`, `gravelight/net/player_identity.gd` (`PlayerIdentity`) |
| 10 | (optional, flag off) unverified online high-round records | `supabase/migrations/0002_records.sql`, `records_service.gd` |

**Unchanged:** match rules, round timings, zombie health and speed, hitboxes, navmesh, prompts and their hold times,
the economy (Scrip prices and payouts), weapon stats, perk effects, the Loadout's numbers, the Easter eggs and their
guard test, Classic Rules' effect on gameplay (Classic Rules does not touch cosmetics). The only gameplay-adjacent
item is the **Requisition Token**, which unlocks an *existing* Loadout item early (no new power).

## 3. Names (T-267: the plain word first, the in-world name as a subtitle)

| Plain name (what the UI says) | In-world subtitle | Code identifier |
|---|---|---|
| Player Card | "Service Record" | `PlayerCard`, `profile.card`, identity `card` |
| Calling Card | – | `calling_card` (existing unlock kind, `equipped.calling_card`) |
| Emblem | – | `emblem` (existing, `equipped.emblem`) |
| Squad Tag | "Unit Patch" | `card.tag` |
| Title | "Line Name" | `title_*` ids, `card.title` |
| Showcase | "Mentioned in Dispatches" | `card.showcase` (3 slots) |
| Rank | – | `rank` (existing) |
| Prestige | "Commendation" | `prestige` (existing) |
| Veteran Level | "Service Stripes" | `veteran_xp`, `ProfileSave.veteran_level()` |
| Requisition Token | "Requisition Chit" | `tokens` |
| Squad Bonus | "Strength in Numbers" | `progression.json` `squad_xp` |
| Medals | "Citations" | `medals.json`, `profile.medals` |
| Weapon Level | "Range Book" | `weapon_xp` |
| Challenge Camo | – | `cosmetics/camos.json` rows `kind: "challenge"` (T-299) |
| Mastery Camo | – | `cosmetics/camos.json` rows `kind: "class_mastery"`; global **Nachtglas** (existing) |
| Survivor Mastery | "Dossier" | `dossiers` (existing) |
| Map Mastery | "Field Record" | `map_mastery`, map medals `mapmedal_*` |
| Deployment (free reward track) | "Marching Orders" | `deployments.json`, `profile.deployment` |
| Daily / Weekly Challenges | "Standing Orders" | `challenges.json` `daily` / `weekly` |
| Squad Orders | – | `challenges.json` `squad` |
| Sealed Orders (hidden challenges) | "For Your Eyes Only" | `challenges.json` `sealed` |
| Career Challenges | – | `challenges.json` `career` |
| Outfits | "Kit Issue" | `outfits.json`, `profile.outfits` |
| Camos | – | `weapon_cosmetics.<w>.camo` |
| Charms | "Keepsakes" | `charms.json`, `weapon_cosmetics.<w>.charm` |
| Kill Stamps | "Tally" | `stamps.json` (grows from `stamp_ink`: rows with `legacy_ink`), `weapon_cosmetics.<w>.stamp` |
| Chalk Marks (sprays) | – | `chalk.json`, `profile.chalk` |
| Gestures | – | `gestures.json`, `profile.gestures` |
| Quick Chat | – | `quick_chat.json`, `profile.quick_chat` |
| Medals Feed | – | `SquadFeed` |
| After-Action Report | – | `AfterAction`, `Net.send_summary`, `Net.summaries` |
| Lobby Tags | – | `lobby.tags`: `casual`, `high_round`, `egg_hunt`, `campaign` |
| Play Again | – | `Net.play_again_*` |
| Recent Squadmates | – | `profile.recent_squad` |
| Customize (main menu) | – | `menu_customize.gd` |

New camo, card, emblem, title, outfit, charm, chalk and gesture names are our own: WWII and GRAVELIGHT flavoured, no
names from any commercial game, no real-world brands.

## 4. Profile v4 (`ProfileSave.CURRENT_VERSION = 4`, `_migrate_to_4`)

Append-only: every v3 key keeps its meaning. The v4 step adds the keys below with these defaults when missing (and
never overwrites one that exists). One unlock list for everything: `profile.unlocked` holds every cosmetic id,
namespaced by prefix (`card_`, `emblem_`, `title_`, `outfit_`, `charm_`, `stamp_`, `chalk_`, `gesture_`, `qc_`,
`camo_`, `mapmedal_`). Defaults (the free items) are unlocked by rule, not stored.

| Key | Shape (default) | Section |
|---|---|---|
| `card` | `{"title": "", "tag": "", "showcase": ["", "", ""], "favorite": ""}` (background and emblem stay in `equipped`) | 2 |
| `outfits` | `{"dutch": "default", "peg": "default", "deacon": "default", "wren": "default"}` | 5 |
| `weapon_cosmetics` | `{}`: base weapon id → `{"camo": "" (best earned), "charm": "", "stamp": "" (no tally)}`; an entry with all three blank is dropped (`ProfileSave.set_weapon_cosmetic`) | 5 |
| `gestures` | `["gesture_salute", "gesture_thumbs_up", "gesture_point", "gesture_wave"]` | 7 |
| `chalk` | `"chalk_kilroy"` (the equipped mark) | 7 |
| `quick_chat` | the 8 default line ids from `quick_chat.json` | 7 |
| `medals` | `{}`: medal id → career count | 3 |
| `veteran_xp` | `0` (XP earned past rank 60 at max prestige) | 3 |
| `tokens` | `{"available": 0, "spent": []}` (Loadout item ids unlocked by a token) | 3 |
| `deployment` | `{"id": "", "xp": 0, "claimed": []}` | 3 |
| `map_mastery` | `{}`: map id → `{"exfil": false, "egg": false, "set_pieces": []}` (best round stays in `best_round`) | 3 |
| `weapon_xp` | `{}`: base weapon id → XP | 3 |
| `weapon_challenges` | `{}`: base weapon id → `{challenge id: progress}` (ids: `headshots`, `crawlers`, `upgraded`, `set_piece`) | 3 |
| `challenge_board` | `{"daily": {"key": "", "progress": {}, "done": [], "bonus": false}, "weekly": {...}, "squad": {id: progress}, "career": {id: progress}, "sealed": {id: progress}, "sealed_done": []}` (`key` = `YYYY-MM-DD` / ISO `YYYY-Www`; a changed key clears that list; `ChallengeBoard.ensure_shape` fills the keys an older v4 profile lacks) | 4 |
| `recent_squad` | `[]`: newest first, at most 20 `{"name", "tag", "card": {bg, emblem, title}, "survivor", "map", "date"}` | 6 |
| `records_opt_in` | `false` | 10 |

Section 3 (T-299) added no key: its live state stays in `cur_match` (weapon XP and challenge counters, medals,
`squad_start`, the live rank) until `finish_match` commits it to the keys above.

Rules: `_migrate_to_4` is pure (static, no autoload reads), tested with a real v3 fixture
(`gravelight/tests/fixtures/profile_v3.json`) that must come out with every v3 value intact. Saves write
`gravelight_profile.json` through a temp file and rotate `.bak1..3` (§9); a profile that fails to parse loads the
newest good backup.

Backups, export and import as shipped (T-298, `docs/u22/t298_profile_sync.md`):
- **Rotation**: every `save_profile()` copies the current main file to `.bak1` (shifting `.bak1` -> `.bak2` -> `.bak3`,
  the old `.bak3` goes) *only if the main file parses*, so a damaged file never pushes a good backup out.
- **Load**: a main file that exists but doesn't parse (empty, cut short, not a JSON object) is copied to `.corrupt` and
  the newest backup that parses loads (`.bak1`, `.bak2`, `.bak3`), else a new profile; `ProfileSave.load_note` says
  what happened (Settings > Profile shows it) and a `push_warning` logs it. A *missing* main file is a fresh profile.
- **Export** (`ProfileSave.export_profile()`): `user://exports/gravelight_profile_<date>_<time>.json` =
  `{"gravelight_profile_export": 1, "exported": "<ISO date>", "profile": {...}}`.
- **Import** (`ProfileSave.read_import(path)` then, after an in-game confirm, `import_profile(p)`): an export file or a
  plain profile file; refused at 2 MB or more, when it isn't a JSON object, its version is above `CURRENT_VERSION` or
  not a whole number, it has none of `xp` / `stats` / `rank`, or any key a fresh profile has is of the wrong JSON type
  (`ProfileSave.shape_error`). It is migrated like any load. The current profile is saved first and copied to
  `gravelight_profile.json.pre_import` (and is `.bak1` after the import). Only from the main menu (not in a match).

## 4b. Unlock rules: one evaluator for every cosmetic (T-299)

`ProfileSave.cosmetic_unlocked(kind, id)` is the only unlock check; sections 2, 4, 5 and 7 call it (the Player Card
editor, the Challenges rewards, Customize, gestures / chalk / quick chat). `kind` is a `Cosmetics` kind
(`calling_card`, `emblem`, `title`, `showcase`, `camo`, `outfit`, `charm`, `stamp`, `chalk`, `gesture`,
`quick_chat`) or `mapmedal` / `medal`. Its pure part is `CosmeticUnlocks` (`gravelight/progression/cosmetic_unlocks.gd`).

An id is unlocked when: it is `""` (an empty slot) or the slot's free default (`Cosmetics.default_of`, `"default"`
outfit); it is in `profile.unlocked` (granted: rank rewards, challenge cards, claimed Deployment tiers); the row has
`"free": true` or no `unlock` dict; or **every** key of its `unlock` dict holds (an unknown key never holds):

| Key | Holds when |
|---|---|
| `rank: N` | the rank the Loadout sees (`Muster.effective_rank`: 60 once you hold a Prestige) ≥ N |
| `prestige: N` | prestige ≥ N |
| `veteran: N` | Veteran Level ≥ N |
| `challenge: id` | the challenge is done (`challenges_done`, the board's daily/weekly done lists, or squad/career/sealed progress ≥ the row's target) |
| `sealed: id` | the Sealed Order is done (`challenge_board.sealed_done`) |
| `medal: id` (+ `count: N`) | `profile.medals[id]` ≥ 1 (or N) |
| `mastery: survivor` | that survivor's dossier at its top level |
| `dossier: N` / `{survivor, level}` | the row's survivor's (or the named one's) dossier level ≥ N (outfits, section 5) |
| `mapmedal: id` or `[ids]` | that map medal (each of them) earned |
| `deployment: id` | never by rule: claiming the tier puts the id in `profile.unlocked` |
| `free: true` | always |
| `weekly_bonus: true` | never by rule: section 4 grants the id |

A row with `"sealed": true` (a Sealed Order's reward) shows as `???` in any list while locked: `ProfileSave.cosmetic_name(kind, id)`.

Camos are per weapon: `ProfileSave.camo_unlocked_on(weapon, id)` (kill tiers by kills, a challenge camo by its
counter reaching `target`, a class mastery camo when the weapon's class is mastered, Nachtglas); for `kind == "camo"`
`cosmetic_unlocked` answers "earned on any weapon". `camo_for(weapon)` is the best along the chain: Nachtglas >
class mastery > kill tier.

## 4c. Section 3 numbers and tables (T-299)

| What | Where |
|---|---|
| Veteran Levels: `xp_per_level` (20,000), `max_level` (1000), `milestone_every` (25), `badges` (id, name, level, `art`) | `progression.json` `veteran`; rewards = `cards.json` rows with `unlock {veteran: N}` |
| Requisition Tokens per Prestige | `progression.json` `tokens.per_prestige` |
| Squad Bonus: `per_other_human_pct` 5, `cap_pct` 15, `same_squad_pct` 10 | `progression.json` `squad_xp` |
| Weapon Levels: XP per kill / headshot, the curve, `max_level`, the challenge counters, `set_piece_flags` | `progression.json` `weapon_levels` |
| Map mastery: per map `main_egg`, `round`, `exfil`, `set_pieces` [{id, name, flag or special_round}] | `progression.json` `map_mastery` |
| Medals: id, name, icon, desc, rule {type, numbers}, xp, cooldown_s; `bots_earn` | `data/gravelight/medals.json` |
| Deployments: id, name, start, end, xp_per_tier, 50 tiers {tier, reward} | `data/gravelight/deployments.json` |
| Challenge and class mastery camos with their `look` | `cosmetics/camos.json` |

`last_summary` (the After-Action Report's source) adds: `base_xp`, `squad_bonus_pct`, `squad_bonus_xp`,
`same_squad`, `squad_others`, `veteran_before`, `veteran_after`, `medals` (ids this match), `weapon_levels`
([{weapon, before, after}]), `camos` (labels), `map_medals` (ids), `cosmetics` (new ids), `tokens` ({available}),
`deployment` ({id, name, tier_before, tier_after, claimable}); `unlocks` lists all of it in words.

## 5. The identity payload (`PlayerIdentity`, `gravelight/net/player_identity.gd`)

One small dictionary per player, ids only, built from the local profile (`PlayerIdentity.build_local()`), sent to the
host, checked there (`PlayerIdentity.sanitize()`), stored as `Net.roster[pid]["identity"]` and shared with the roster.

```
{
  "v": 1,
  "tag": "DBIT",                       # 0–4 chars, A–Z 0–9 only, word-filtered; "" = none
  "rank": 37, "prestige": 2, "veteran": 0,   # clamped 1..60, 0..max_prestige, 0..1000
  "card": {"bg": "card_ledger_stamp", "emblem": "commendation_1", "title": "title_night_shift",
           "showcase": ["stat_kills", "mapmedal_map00_exfil", ""], "values": [4321, 0, 0], "favorite": "peg"},
  "outfits": {"dutch": "default", "peg": "outfit_peg_winter", "deacon": "default", "wren": "default"},
  "weapons": {"m1911": {"camo": "gold", "charm": "charm_dog_tag", "stamp": "stamp_red", "tally": 412}},
  "gestures": ["gesture_salute", "gesture_thumbs_up", "gesture_point", "gesture_wave"],
  "chalk": "chalk_kilroy",
  "quick_chat": ["qc_on_me", "qc_need_help", ...]     # at most 8, refilled from the defaults
}
```

| Field | Cap | Unknown / bad value |
|---|---|---|
| whole blob | **4096 bytes** as JSON | rejected (the old identity, or the default, stays) |
| `tag` | 4 chars, `[A-Z0-9]`, `data/gravelight/name_filter.json` | stripped to the allowed charset; a filtered word → `""` |
| `rank` / `prestige` / `veteran` | clamped | non-numbers → 1 / 0 / 0 |
| `card.*`, `outfits.*`, `gestures`, `chalk`, `quick_chat` | known ids from their data tables | → the default for that slot |
| `card.values` (T-301) | 3 ints, 0..9,999,999: the number under each `stat_*` showcase slot (from the sender's profile, `PlayerIdentity.showcase_values`) | non-numbers → 0; a slot that isn't `stat_*` → 0 |
| `weapons` | at most 48 entries, known base weapon ids, `tally` 0..999999 | unknown weapons dropped, unknown cosmetic ids → `""` |

Section 5 (T-302) on `outfits` and `weapons`:
- `outfits.<survivor>`: an `outfits.json` row of that survivor (a colourway: part key -> {color sRGB, roughness, wear},
  laid over the person's palette by `OutfitLook` / `PeopleBodies.mesh(id, risen, outfit)`); `RemoteBody` and the
  lobby lineup (`SquadLineup.dresser` = `OutfitLook.dress_rig`) dress the owner's body in it; the first-person arms
  follow the local player's own (`Arms.outfit_for`).
- `weapons.<w>`: `camo` is what teammates draw on that gun (`RemoteBody.set_weapon` passes it to `WeaponModels.build`;
  an upgraded gun shows Nachtglas whatever it says), `charm` a `charm_*` id hung on it, `stamp` the ink of the kill
  tally and `tally` the weapon's career kills (one mark per 50, groups of five, capped: stamps.json `tally`); `stamp`
  `""` = no tally. `PlayerIdentity.fit_weapons` (in `build_local`) drops entries with nothing on them and, past
  `SIZE_CAP - 256`, the least telling ones (camo-only, fewest kills first), so the host never rejects a dressed
  profile whole.
- Your own gun reads your profile (`ProfileSave.equipped_camo` / `weapon_entry`), everyone else's their identity.

The display **name** is not in the blob: it stays in the roster's `name` from the hello (`Net.clean_name`, 24 chars),
and from UPDATE 22 the host also runs it through the same word filter (`PlayerIdentity.clean_name`).

**The path** (the same as the Loadout's `kits`, T-079):
- client: `Net._on_connected()` sends `_rpc_hello`, `_rpc_kits`, then `_rpc_identity(PlayerIdentity.build_local())`;
  `Net.send_identity()` sends it again after a change in the lobby (Customize, card editor).
- host: `_rpc_identity` → `PlayerIdentity.sanitize()` → `roster[pid]["identity"]` → `_broadcast_roster()`. Allowed in
  the lobby only (like kits). The host's own identity goes in at `host_online` / `host_game` and on `send_identity()`.
- bots: `PlayerIdentity.bot_identity(pid, survivor)` from `data/gravelight/bot_cards.json`, set by the host when it
  makes a bot slot.
- rejoin: the roster entry is kept while a player is away, so the identity comes back with the pid (the client's
  `_rpc_identity` on reconnect is ignored in a match, as kits are). `_rejoin_peer` runs the name through
  `PlayerIdentity.clean_name` itself (T-298). When the grace runs out and a bot keeps the slot, the slot's identity
  becomes `bot_identity()`.
- readers: `Net.identity(pid)` returns the sanitized blob or `PlayerIdentity.default_identity()`; every UI reads
  through it, never through `ProfileSave` for anyone but the local player (this is the `RemoteBody` camo bug: it read
  the local profile's camo for everyone). It is cheap every frame (T-298): online a roster lookup; anything it must
  build (a bot card, the default, the local one offline) is cached and the cache is cleared on every `roster_changed`,
  every profile save and every `send_identity()`. The returned dictionary is shared: read it, never change it.
- transports: ENet, desktop WebRTC and the browser build all go through `multiplayer.connected_to_server` ->
  `_on_connected`, so the identity path is the same everywhere (checked end to end by `smoke_webrtc`, T-298).

**The lobby row** (T-301): every `players[]` entry of a lobby row also carries `card` =
`PlayerIdentity.lobby_card(identity)` (tag, rank, prestige, veteran, bg, emblem, title, favourite; about 200 bytes), so
the browser shows the host's Player Card before you join. Readers go through `LobbyService.host_card(row)`, which runs
it through `PlayerIdentity.sanitize`. `players` is jsonb (no migration); an old row without `card` shows the default.

**Player Card unlocks** (T-301): every calling card, emblem, title and showcase row in `cards.json` carries an `unlock`
rule (`rank`, `prestige`, `veteran`, `challenge`, `egg`, `exfil`, `best_round`, `stat`, `dossier`, `weapon_kills`,
`sealed`, `medal`, `camo`, or `free`); `CardUnlocks.unlocked(kind, id, profile)` evaluates it and
`CardUnlocks.rule_text` says it in plain words. When section 3's `ProfileSave.cosmetic_unlocked(kind, id)` exists it is
asked first; ids in `profile.unlocked` are always unlocked.

**Trust** (also in `docs/ONLINE.md`): cosmetics and rank are trusted from each peer's own profile. A tampered game
could show items it didn't earn; that's fine among friends and it can't change a match. Anything with a gameplay
effect keeps going through the host's existing checks (Loadout via `Muster.sanitize_kits`, Scrip, damage, revives).

## 6. In-match events (host detects, everyone shows, each peer credits itself)

- **Medals**: the host evaluates `medals.json` rules on its own event stream (`MedalJudge`), and calls
  `_rpc_medal(pid, medal_id)` to everyone. Every peer shows it in the feed; the peer whose `pid` it is credits the XP
  and the count to its own profile (`ProfileSave.award_medal`). Cooldowns per medal and player live on the host.
  As built (T-299): `Net.send_medal(pid, id)` (host / solo) sends `_rpc_medal` and calls `ProfileSave.receive_medal`
  locally; every peer emits `ProfileSave.medal_awarded(pid, id)` (the feed listens); only a tracked match credits
  (practice maps and Easter Egg Mode earn nothing); bots get no medals (`medals.json` `bots_earn: false`).
- **Squad Orders**: the authority counts squad progress (`ProfileSave._squad_event`, humans only) and shares the running totals as
  `sq` in the state broadcast (ids and numbers) and in the game-over RPC (`stats.squad_orders`); at the match end each peer
  credits the final totals to its own `challenge_board.squad` (`ProfileSave._credit_squad_orders`). **Sealed Orders** never put
  their name or text on screen or on the wire before they are opened (`ChallengeBoard.public_view`); cosmetic rows with `sealed: true`
  show as ??? in any list while locked.
- **Gestures, Chalk Marks, Quick Chat**: a client asks the host (`request_call`), the host checks the cooldown and
  the state (not downed, climbing or zip-lining; chalk not on an egg surface or a prompt) and relays to everyone.
  As built (T-304, `docs/u22/t304_in_match.md`): `SquadSocial` (`gravelight/net/squad_social.gd`, a node named
  `SquadSocial` under the MapRoot on every peer). Client -> host: `net_by_gesture(pid, id)`, `net_by_chalk(pid, pos,
  normal)`, `net_by_quick_chat(pid, id)` through `NetMatch.request_call` (whitelisted in `net_callable`; the host's
  first argument is who asked). The host checks the id against the sender's own `Net.identity(pid)` wheel
  (`gestures` / `quick_chat`; chalk uses the identity's `chalk`, never an id from the wire), the cooldown (squad_social.json)
  and the sender's body (not downed / bled out / spectating / `carry` / mantling; a downed player may still use quick chat).
  Chalk: the host re-casts the ray from the sender's head and uses its own hit point and normal (`host_tolerance_m`), then
  `ChalkRules.verdict` (never an egg surface: read from `data/gravelight/quests/*.json`; never within `prompt_pad_m` of an
  `Interactable`'s use box). Host -> everyone: `_net_gesture(pid, id)`, `_net_chalk(pid, id, pos, normal)`,
  `_net_quick_chat(pid, id)` through `NetMatch.world_call`. Input actions (`input_defaults.json`): `gesture_wheel` Y (hold),
  `quick_chat` U (hold), `chalk_mark` J; no default pad button (all are taken; rebindable). Settings: `squad_feed`,
  `squad_intro` (both default on). Per-player numbers (kills, heads, downs, revives, medals) are counted on every peer from the
  relayed `GLBus` events and `ProfileSave.medal_awarded`; ping is host-measured (`Net._rpc_rtt_ping` / `_rpc_rtt_pong`, the
  state broadcast key `rt` = {pid: ms}). VO keys `qc_<line>_<survivor>` (`lines.json`, category `QC`).
- **After-Action Report**: each peer sends its own `ProfileSave.last_summary` (sanitized size and numbers) to the
  host, which shares the set; the screen trusts each peer's numbers, as rank is trusted today.
  Wire: `Net._rpc_summary` (client to host) and `Net._rpc_summaries` (host to clients); `Net.summaries` is pid -> trimmed
  summary (`AfterAction.trim_summary`: ids only, clamped, capped). Data: `after_action.json`.

## 6b. The lobby: settings, vote, kick, Play Again (T-303, `docs/u22/t303_lobby.md`)

- **Lobby settings** live in `Net.lobby` (host-owned, sent with `_rpc_lobby` / `Net.share_lobby`), never in the
  identity: `tags` (ids from `data/gravelight/lobby.json`: `casual`, `high_round`, `egg_hunt`, `campaign`, at most 4),
  `classic` (bool), `egg_mode` (`EggMode.MODES`), `vote_on` (bool), `vote` (`{"maps": [3 map ids, the host's pick
  first], "votes": {pid: map id}}`), `start_round` (0, or one of `lobby.json` `start_rounds[map]`; no map lists any
  yet, so the setting is hidden). `Net.apply_lobby_rules()` puts `classic` / `egg_mode` into every peer's
  `GLSettings.values` at the match start and `restore_own_rules()` gives each player their own back in the lobby.
- **The lobby row** gets only the tags: the `tags` column (`supabase/migrations/0003_lobby_tags.sql`) when the backend
  reports it (`supports_tags()`), and always the host's entry in `players` (`players[pid 1].tags`), which every table
  version stores as sent. Readers use `LobbyRules.row_tags(row)` (the column first, then the host entry).
- **Map vote**: `Net.map_vote(map_id)` (humans only, in the lobby); `Net.vote_result()` = most votes among the humans
  present, a tie goes to the host's pick (the host's ballot, else the lobby's map). `Lobbies.start()` plays it.
- **Kick**: `Net.kick(pid)` (host, lobby only, never pid 1 or a bot): the client gets `_rpc_kicked` (signal
  `Net.kicked(seconds)`), its session token is refused by `_rpc_hello` for `kick_block_s` (30). The session token is
  one per process (`Lobbies.client_token()`), so joining again at once doesn't dodge it.
- **Play Again**: the host's game over calls `Net.play_again_open()`; each human votes `Net.play_again_vote(choice)`
  (`"again"`, `"lobby"`, `"leave"`; `Lobbies.play_again_vote` also leaves on `"leave"`); every peer gets
  `Net.play_again_changed(tally)` with `{open, again, lobby, leave, voted, humans, result, votes, mine,
  seconds_left}`. The host decides with `LobbyRules.play_again_result`: a strict majority of the humans who stay;
  everyone voted without one: the host's vote; `play_again_s` (45) without one: Back to lobby. `"again"` =
  `Net.play_again_restart()` (the last `start_match` setup, the same roster and bots, the same `Net.lobby` and code);
  `"lobby"` = `Net.return_to_lobby()`. `PlayAgainPanel` is the minimal UI (on the game-over screen online); the
  After-Action Report (§8) can host the same node.
- **Recent squadmates**: at every online game over (and when leaving mid-match) `Lobbies.record_recent_squad()` puts
  the other humans into `profile.recent_squad` (the §4 shape; `card` is `{bg, emblem, title}`), newest first, one entry
  per name + tag, 20 at most. Find a Game marks a public lobby whose `host_name` matches (best effort; the tooltip says
  names aren't accounts).

## 7. The progression map

```mermaid
flowchart LR
  subgraph Sources[XP and progress sources in a match]
    K[kills / headshots] --> MXP
    R[rounds survived] --> MXP
    RV[revives / doors] --> MXP
    E[egg steps / egg done / intel] --> MXP
    MD[medals] --> MXP
    CH[challenges done] --> MXP
    SQ[squad bonus: +5% per other human, max +15%, +10% same squad start to end] --> MXP
  end
  MXP((match XP)) --> RANK[Rank 1-60]
  MXP --> DEP[Deployment track: 50 tiers]
  MXP --> DOS[Survivor dossier XP]
  RANK -->|rank 60| PRE[Prestige 1-10: emblem + 1 Requisition Token]
  PRE -->|prestige 10, rank 60| VET[Veteran Level 1-1000: reward every 25, badge at 100/250/500/1000]
  K --> WXP[Weapon Level per weapon] --> CAMO[kill camos Olive Drab..Gold]
  K --> WCH[weapon challenges] --> CCAMO[challenge camos]
  CAMO -->|Gold on every weapon in a class| CLASS[class mastery camo] -->|every class| NACHT[Nachtglas]
  DOS --> OUT[survivor outfits + mastery title/card]
  MAP[best round / exfil / main egg / set pieces] --> MM[map medals + map card]
  CHB[daily / weekly / squad / career / sealed] --> REW[cards, emblems, titles, charms, tokens]
  DEP --> REW
  PRE --> REW
  VET --> REW
  RANK --> REW
  REW --> CARD[Player Card: what your squad sees]
  OUT --> CARD
  CAMO --> CARD
  MM --> CARD
```

Nothing pays out in a practice map (`no_progress_maps`) or in Easter Egg Mode, as today; the squad bonus counts only
humans (bots never count).

## 8. Section order and branches

Lead first: this doc, profile v4 (`_migrate_to_4` + fixture test), `PlayerIdentity` (build, default, sanitize,
bot identity) and the `_rpc_identity` / `send_identity` / `Net.identity()` path, all on master before any worker
starts (branch `u22-01-design`). Then, at most four at a time:

1. Wave A: §9 sync and trust (backups, export/import, rejoin), §3 progression, §4 challenges, §2 player card.
2. Wave B: §5 outfits / camos / charms / stamps, §6 lobby, §7 in-match, §8 After-Action Report.
3. Wave C: §10 records (flag off), §11 test and smoke upkeep, finish.

Branches `u22-<sec>-<slug>`; each section's note in `docs/u22/t<NNN>_<slug>.md`; each merged by the lead after its
tests and smokes pass.
