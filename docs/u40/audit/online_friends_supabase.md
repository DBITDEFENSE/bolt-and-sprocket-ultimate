# UPDATE 40 audit: friends, lobbies, identity, presence and the Supabase side

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, HEAD `cfb03e510`). Nothing was run: no Godot, no tests, no
network. git was used read-only (log, show, diff, grep, branch list, one status). Every line number is in this checkout. "Not verified" means I did not read or could not prove it.

## 1. Files read (path, lines)

| Read whole | Lines | Read whole | Lines |
|---|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | supabase/README.md | 194 |
| gravelight/net/friends_rules.gd | 389 | supabase/migrations/0001_lobbies.sql | 324 |
| gravelight/net/friends_service.gd | 969 | supabase/migrations/0003_lobby_tags.sql | 84 |
| gravelight/net/supabase_friends_backend.gd | 117 | supabase/migrations/0004_friends.sql | 894 |
| gravelight/net/mock_friends_backend.gd | 724 | supabase/migrations/0005_friends_limits.sql | 385 |
| gravelight/net/mock_friends_service.gd | 75 | docs/ONLINE.md | 305 |
| gravelight/net/lobby_rules.gd | 225 | docs/u30/t398_friends.md | 521 |
| gravelight/net/lobby_service.gd | 884 | .github/workflows/supabase-keepalive.yml | 42 |
| gravelight/net/supabase_lobby_backend.gd | 142 | data/gravelight/friends.json | 16 |
| gravelight/net/signaling.gd | 106 | data/gravelight/lobby.json | 29 |
| gravelight/net/supabase_signaling.gd | 154 | data/gravelight/online.json | 14 |
| gravelight/net/player_identity.gd | 399 | data/gravelight/net.json | 24 |
| gravelight/net/squad_social.gd | 539 | data/gravelight/squad_social.json | 44 |
| gravelight/ui/menu_friends.gd | 439 | | |

Read in part: `gravelight/autoload/profile_save.gd` (2317; lines 1-345, 370-590, 1434-1523, 1722-1833, plus the function
list), `gravelight/autoload/net.gd` (1622; 776-830, 1008-1062, 1236-1262, 1326-1345, plus the function list),
`gravelight/tests/unit/test_u30_friends.gd` (1674; 10-24, 606-735, 1171-1183, all test names),
`gravelight/tests/unit/test_online.gd` (395; 278-300), `gravelight/progression/store_backend.gd` (header),
`docs/gravelight/MULTIPLAYER_PROGRESSION.md` (40-50, 115-123), `morning/NEEDS_DEVIN.md` (30-64, 120-128),
`PROGRESS.md` (1-30), `gravelight/ui/menu_character.gd` (21-33). Header and function list only:
`mock_lobby_backend.gd` (235), `mock_lobby_service.gd` (80), `mock_signal_server.gd` (105), `ui/friend_row.gd` (52),
`friends_strip.gd` (69), `invite_toast.gd` (147), `friends_invite_list.gd` (137), `friends_join_confirm.gd` (134),
`tools_src/smoke_friends.gd` (336), `smoke_webrtc.gd` (1180), `test_u30_review_fixes.gd` (728, test names).
Not read: `mock_signaling.gd`, `rtc_transport.gd`, `net_match.gd`, `coop_state.gd`, `menu_lobby.gd` (grep hits only).

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 Identity: there are no accounts

| Thing | What it is | Evidence |
|---|---|---|
| Player id | uuid drawn by the service, never shown to another player | 0004_friends.sql:42; friends_service.gd:428 |
| Friend code | 9 chars of `BCDFGHJKMNPQRSTVWXYZ34679`, shown `XXX-XXX-XXX`, drawn by the service | friends.json:3; 0004:65, 218-242; friends_rules.gd:96-103 |
| Secret (the device secret) | 32 random bytes as hex, made by the client, kept in the profile; the service stores only its SHA-256 | friends_rules.gd:115-121; 0004:44, 175-182 |
| How a request is authorised | every client function takes `p_id` + `p_secret`; `friends_auth` raises `no_player` / `bad_secret` | 0004:269-290; friends_service.gd:224-227 |
| When a profile registers | lazily: the Friends page opened or an online lobby joined | friends_service.gd:92, 234-240, 352-360, 411-438; menu_friends.gd:50 |
| Moving PCs | an export holds no secret, only a one-use ticket good 7 days; the import trades code + ticket for a new secret; the old PC then gets `bad_secret` and goes to `Status.MOVED` | friends_rules.gd:175-200; friends_service.gd:376-377, 448-512; 0004:776-839 |
| One writer | by that design exactly one device holds a working secret at a time | friends_service.gd:376-377; 0004:836 |
| Display name | profile key `display_name`, typed free text, 24 chars; word filter on display (20 `words`, 25 `exact`) | lobby_service.gd:249-262; menu_lobby.gd:296; player_identity.gd:343-350; cosmetics/name_filter.json |
| Lobby tokens | `host_token` 16 random bytes hex per lobby, memory only; one client session token per process; profile key `online_session` `{code, token, dropped_at}` for the 60 s rejoin | lobby_service.gd:180-181, 289, 677-680, 871-884 |

Profile block `friends` (added by profile v5, `ProfileSave._migrate_to_5`, profile_save.gd:294-298), defaults at
friends_rules.gd:140-143: `{"id": "", "code": "", "secret": "", "move": "", "move_arm": "", "move_secret": "",
"settings": {"online": true, "appear_offline": false, "open_join": true}, "cache": {"friends": [], "incoming": [],
"outgoing": [], "blocked": [], "at": 0}}`. Every reader goes through `FriendsRules.ensure(profile)` (148-167).
`FriendsRules.export_view` (175-188) strips `secret`, `move_secret` and the cache from an export.

`PlayerIdentity` (the blob a peer shows the squad; cosmetic only, player_identity.gd:12-13): `default_identity()` keys
`v, tag, friend_code, rank, prestige, veteran, card{bg, emblem, title, showcase[3], values[3], favorite}, outfits,
weapons{id: {camo, charm, stamp, tally}}, gestures, chalk, quick_chat` (39-49). Caps: `SIZE_CAP` 4096 bytes, `WEAPONS_MAX`
48, `TAG_MAX` 4 (16-21). `sanitize()` (208-260) clamps rank to `progression.json rank_curve.max_rank` (217, 320-321).
`lobby_card()` (148-152) is the small card a lobby row and the friends service carry: tag, rank, prestige, veteran,
bg, emblem, title, favorite. It has no friend code and no showcase values.

### 2.2 The `Friends` autoload (`FriendsService`, project.godot:45)

| Kind | Names | Evidence |
|---|---|---|
| Signals | `friends_changed`, `invite_received(invite)`, `status_changed`, `join_started(lobby_code)`, `notice(text, good)` | friends_service.gd:23-31 |
| Status enum | `OFF, IDLE, STARTING, OK, UNREACHABLE, UNAVAILABLE, MOVED` | :33 |
| State | `friends, incoming, outgoing, blocked` (arrays of `{code, name, card}`), `presence` (code -> row), `invites`, `calls`, `last_error` | :36-51 |
| Reads | `sorted_friends()`, `online_friends()`, `online_count()`, `presence_of(code)`, `relation(code)`, `name_of(code)`, `my_code()`, `status_line()`, `invite_lobby()`, `was_invited(code)`, `is_registered()`, `online_on()`, `setting(key)` | :146-164, 682-751, 840 |
| Actions | `activate()`, `retry()`, `poke()`, `add(code_text)`, `accept`, `decline`, `cancel`, `remove`, `block`, `unblock`, `invite(code)`, `dismiss_invite(inv)`, `accept_invite(inv)`, `join_friend(code)`, `join_lobby(code)`, `copy_code()`, `set_online(on)`, `set_appear_offline(on)`, `set_open_join(on)`, `start_over()`, `forget()` | :234-266, 782-969 |
| Second-client seams | `profile_override`, `name_override`, `card_override`, `state_override`, `allow_live_headless` | :55-62 |

Backend contract `request(fn, args, cb(ok, result, error))`; `SupabaseFriendsBackend.RPC` maps 11 names to SQL
functions (supabase_friends_backend.gd:21-33): `register, beat, request, accept, remove, block, invite, invite_clear,
move_arm, move_claim, forget`. A refusal arrives raised (HTTP 400) or returned (`{"error": key}` with 200); both become
`cb(false, null, key)` (:97-117). `MockFriendsBackend` mirrors the SQL in memory with a transaction per call (`_tx`,
mock_friends_backend.gd:139-150).

### 2.3 The Supabase side

| Migration | Tables | Client RPCs (anon may execute) | RLS | Live? |
|---|---|---|---|---|
| 0001_lobbies | `lobbies`, `lobby_insert_log` | `lobby_update`, `lobby_close`, `lobby_get`, `lobby_join`, `lobby_sweep` (0001:155-156, 233-234, 248-249, 270-271, 310-311) | `lobbies`: on, select policy public and not closed, insert policy, column grants without `host_token` (0001:81-97); `lobby_insert_log`: on, no policy (77-78) | yes: in use and kept awake daily (supabase-keepalive.yml:6-8; DECISIONS.md:990) |
| 0002 | does not exist; planned "optional records table" never built (0003:12; MULTIPLAYER_PROGRESSION.md:47; PROGRESS.md:99 "section 10 records skipped at the owner's word") | | | |
| 0003_lobby_tags | `lobbies.tags` jsonb | `lobby_update` re-created | column grants | not verified: still an unchecked "optional" item (NEEDS_DEVIN.md:125); the client probes for the column at run time (supabase_lobby_backend.gd:40-49) |
| 0004_friends | `friend_players, friend_links, friend_blocks, friend_invites, friend_rate_log` | 11 `friends_*` (0004:868-878) | on for all five, no policy, every grant revoked (132-139) | applied 2026-12-09 (t398_friends.md:455) |
| 0005_friends_limits | none; 5 indexes, `friends_ip_key`, `friends_lock_pair`, new bodies of `friends_client_ip, friends_recent, friends_register, friends_request, friends_accept, friends_move_claim` | same 11 | unchanged | NOT applied (NEEDS_DEVIN.md:37; README.md:71) |

`friend_players` columns (0004:41-59): `id, code, secret_hash, name, card jsonb, status, map, round, players, slots,
lobby, hidden, expect_s, move_hash, move_until, created_at, seen_at`. Constraint (83-87): status in menu/lobby/match,
map `^[a-z0-9_]{0,40}$`, round 0-9999, players and slots 0-4, lobby `^([A-Z]{6})?$`, expect_s 10-120.
Limits, one copy in `friends_cfg()` (0004:147-162) and one in friends.json:6-14, compared by a unit test: friends_max
100, pending_out_max 20, pending_in_max 50, blocks_max 100, requests_per_min 6, requests_per_day 40, invites_per_min 10,
registers_per_ip_hour 6, registers_per_ip_day 20, registers_per_min_all 30, players_max 5000, claims_per_ip_hour 10,
claims_per_min_all 60, beat_gap_s 1, offline_factor 2, offline_grace_s 15, request_ttl_days 30, invite_ttl_s 600,
player_ttl_days 90, idle_ttl_days 14, move_ttl_days 7, card_max_bytes 600, name_max 24.
Rule the SQL follows everywhere: raise only before the first write; once a try is in `friend_rate_log`, return
`{"error": key}` (0004:21-26). Signaling: Realtime broadcast on `realtime:lobby:<code>`, nothing stored
(supabase_signaling.gd:44, 60-69).

### 2.4 Keys in the client

- `data/gravelight/online.json:3-5`: `supabase_url`, `supabase_anon_key` (a JWT; decoded locally its claims are
  `iss supabase, role anon`), `supabase_publishable_key` (`sb_publishable_...`). No code reads the publishable key:
  every reader takes `supabase_anon_key` (lobby_service.gd:110, 113; friends_service.gd:206; net.gd:397-399;
  supabase-keepalive.yml:31-32; tools_src/online_live_check.gd:66-67).
- Whole-tree grep for `service_role`, `service-role`, `sb_secret`: only prose and test assertions (docs/ONLINE.md:141,
  supabase/README.md:11, test_online.gd:296-299, test_u30_friends.gd:690, 816). No key.
- Whole-tree grep for JWT-shaped strings (`eyJ....`): one hit, online.json:4.
- The secret travels only in a POST body (supabase_friends_backend.gd:17, 88-89).

### 2.5 Presence, invite, join, block, appear offline, recent, and what is absent

| Feature | State | Evidence |
|---|---|---|
| Presence fields | `{code, status menu/lobby/match, map, round, players, slots, lobby}`; the line "In a match · Kaltenbrunn · round 12" | friends_rules.gd:248-260, 290-315; friends_service.gd:524-543 |
| Heartbeat | 20 s menus and lobby, 60 s match; none while online is off, unregistered and idle, or 60 s in the background | friends.json:4-5; friends_service.gd:286-305, 327-334 |
| Who sees presence | accepted friends only, not hidden, within `expect_s * 2 + 15` s | 0004:511-517 |
| Invite | friend to an open lobby, 10 a minute, one live invite per pair, lapses with the lobby or after 600 s | friends_service.gd:824-836; 0004:720-752, 520-529 |
| Join | a friend whose lobby is open with room and who left `open_join` on | friends_service.gd:534-535, 868-882; 0004:513; friends_rules.gd:284-286 |
| Block | ends the friendship, silent, stops requests and invites; nothing outside the friends service reads the block list (grep `Friends.blocked|relation|block` outside menu_friends.gd: no hit) | 0004:673-713; friends_service.gd:814-820 |
| Appear offline | `hidden` in the heartbeat; you still see friends | friends_service.gd:542, 913-916; 0004:488, 516 |
| Recent players | profile key `recent_squad`, newest first, cap 20, entry `{name, tag, code, card{bg, emblem, title}, survivor, map, date}`, written at every online game over and on leaving mid-match; Friends > Recent tab with Add friend / Block | lobby_rules.gd:175-199; lobby_service.gd:100, 703-719, 743; lobby.json:13; menu_friends.gd:321-358 |
| Staying together | Play Again vote keeps squad and lobby code; Back to lobby returns everyone | lobby_rules.gd:138-156; lobby_service.gd:695-698; net.gd:564, 1150-1228; ONLINE.md:47-50 |
| Mute | absent (grep). There is no voice and no typed chat to mute (ONLINE.md:89); quick chat, gestures and chalk are preset ids relayed by the host | squad_social.gd:412-468, 503-539 |
| Party as its own object | absent (grep `party`) | |
| Leaderboards | absent. `records_opt_in: false` sits unused in the profile | profile_save.gd:203; test_profile_v4.gd:43 |
| Compare stats with a friend | absent: a friend row is `{code, name, card}` only | 0004:494-496; friends_rules.gd:218-228 |
| Cloud save | absent. Local save is atomic with 3 rolling backups, export and import | profile_save.gd:11-15, 374-511, 557-577 |
| Steam | absent. Only Steam Deck detection exists (autoload/settings.gd:608-704) | |

UI in place: `MenuFriends` (tabs `friends, requests, recent, add`, menu_friends.gd:17), `FriendRow`, `FriendsStrip`,
`InviteToast`, `FriendsInviteList`, `FriendsJoinConfirm`; wired at main_menu.gd:181-183, 272-273, 385, 579 and
menu_lobby.gd:141-142, 582-583.

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

- **Friends: client to Supabase only, never peer to peer.** `_process` (friends_service.gd:337-349) ticks `_tick`:
  `_claim` when an imported ticket waits, `_register` when unregistered, else `_beat` (352-360). `_beat` sends
  `my_state()` and the name and card only when their hash changed (555-560); `_apply` cleans everything through
  `FriendsRules.clean_*` and emits `friends_changed` and `invite_received` (582-633). The lists are the service's; the
  profile holds a display cache (176-189). Failures: `not_applied` / `not_configured` stop all calls until `retry()`,
  `bad_secret` is MOVED, `no_player` wipes id, code and secret and registers again, anything else backs off up to 300 s
  (363-397).
- **Pokes, not pushes:** `Lobbies.joined / changed / left` and `GLBus.match_started` (92-95). `net.gd` and
  `lobby_service.gd` were not edited for friends (t398_friends.md:353).
- **Invite to join:** `Friends.invite` needs `invite_lobby()` (in a lobby, online, not in a match: 746-751) ->
  `friends_invite` -> the friend's next heartbeat -> `InviteToast` (menus only) or the Friends page ->
  `accept_invite` -> `Lobbies.join(code)` -> `join_started` -> the main menu opens `MenuLobby` (860-882;
  main_menu.gd:579).
- **Lobby authority:** the host owns the row through its `host_token` (`lobby_update`, 0001:203-232) and heartbeats
  every 20 s (lobby_service.gd:509-522). Lobby settings ride in `Net.lobby` from the host (`Net.share_lobby`,
  net.gd:1013-1021): `tags, classic, egg_mode, vote_on, start_round, cheats, feel` (lobby_service.gd:296-327). Classic
  Rules is already a host lobby setting applied on every peer at match start (net.gd:1241-1250).
- **Identity authority:** a client sends its blob, the host runs `PlayerIdentity.sanitize_peer` and shares it; lobby
  only, never in a match (net.gd:783-791, 1332-1343). Cosmetics and rank are believed from each peer's profile
  (ONLINE.md:165-168). Anything with a gameplay effect goes through the host-checked kits path, not the identity
  (net.gd:776-778; ONLINE.md:170-173).
- **Stats authority today:** every peer credits its own profile from events the host relays
  (profile_save.gd:85-117, 1729-1765); a co-op client derives the round from the host's state (`match_round()`,
  1471-1478). No server ever sees a stat.
- **Test and headless seams:** `Lobbies.use_mock(port, serve)` and the flags `--mock-online`, `--mock-online=<port>`,
  `--mock-online-serve=<port>` (lobby_service.gd:79-92, 120-134). `Friends` follows `Lobbies.backend_kind`
  (friends_service.gd:194-210) and, in a run without a window, builds its Supabase backend with no URL and no key
  (203-204). `MockSignalServer` relays the op `"friends"` (mock_signal_server.gd:13-14, 101-103). The mock clock is
  `MockLobbyService.now()` (mock_lobby_service.gd:12, 31). A headless run saves to `user://_headless_profile.json`
  (profile_save.gd:19-22, 71-72, 558-561).
- **Gap in that guard, by reading (not run):** `LobbyService._ready` has no headless check. Without a mock flag it
  builds the live backend (lobby_service.gd:89-92, 109-110), and `SupabaseLobbyBackend._ready` sends one GET for the
  `tags` column (supabase_lobby_backend.gd:35-49).

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A6 friends list with online status, map and round | Yes | friends_rules.gd:290-315; friends_service.gd:524-543; 0004:511-517 | Nothing for the list. Optional: survivor or level in presence (four places, see 5) |
| A6 invite | Yes, to a lobby, friends only | friends_service.gd:824-836; 0004:720-752 | Nothing. An invite during a match is refused by design (friends_service.gd:749; 0004:314) |
| A6 join | Yes, open lobby with room | friends_service.gd:868-882; 0004:513 | Join-in-progress for friends is not offered: `my_state()` sends no lobby code in a match (536-541). Building it touches UPDATE 39 code (see 6) |
| A6 recent players | Yes, local | lobby_service.gd:703-719; menu_friends.gd:321-358 | Key entries by friend code when there is one (today name + tag, lobby_rules.gd:192); maybe round reached and times played |
| A6 parties that stay together | Partly | lobby_rules.gd:138-156; ONLINE.md:47-50 | A way to form the group before a lobby exists, and a plain label for it. No host migration exists (ONLINE.md:219) |
| A6 compare stats with a friend | No | 0004:494-496 | A per-player public summary on the service, readable by accepted friends only; a compare page |
| A6 display name only, no real names | Partly | 0004:15, 32-33; menu_lobby.gd:296 | Nothing stops a typed real name. Callsign picker or a plain notice (see 7) |
| A6 no email, no location | Yes | 0004:41-59 (no such column); address noted one day for register and move only (0004:119-125, 369, 447, 827) | Keep. Say in the privacy text that peers in a match learn each other's address (ONLINE.md:148-149) |
| A6 block | Yes, requests and invites | 0004:673-713 | Decide whether a block also keeps that player out of my lobby and mutes them in a match |
| A6 mute | No | grep; squad_social.gd:503-539 | A local mute list applied where quick chat, gestures and chalk are shown |
| A6 appear offline | Yes | friends_service.gd:913-916; 0004:516 | Nothing |
| A6 migrations and RLS for all of it | Yes for lobbies and friends | 0001:77-97; 0004:132-139 | New migration file(s) for summaries, leaderboards, cloud save, fallen tags, in the same no-policy, functions-only model |
| A6 never a secret key in the client | Yes | online.json:4 (role anon); test_online.gd:281-299; grep in 2.4 | Keep the test; the new SQL and client files need the same checks |
| A6 seam for Steam friends and stats | No; the pattern exists | store_backend.gd:26-35; friends_service.gd:194-210 | Provider interfaces for identity, friends and stats, no SDK |
| A6 local save plus cloud sync when signed in | Local yes, cloud no | profile_save.gd:557-577 | A cloud save table and functions, an outbox, and an honest meaning of "signed in" (see 7) |
| A6 version the save, migrate old saves | Yes, v1 to v6 chain | profile_save.gd:8, 221-240, 294-309 | `_migrate_to_7`, append-only like 4, 5 and 6 |
| A5 leaderboards per map, friends and global, solo and squad | No | profile `best_round` is one number per map, no solo or squad split (profile_save.gd:1740-1742) | Score table, read functions, the solo or squad split in local stats, the opt-in |
| A5 stats recorded by host or server, sanity limits | Partly | each peer credits itself (profile_save.gd:1729-1765); the host validates hits (net.json:15-20) | Server-side clamps in every write function; a host receipt for squad scores (see 7) |
| A8 fallen tags | No | | Per-map tag (position, round, name) in the public summary; one fetch at match start; cleaned like any service row |
| A8 rivalries | No | | Reads the same friends' summaries; no extra server work |
| 10 RLS on every new table | Pattern and test exist | test_u30_friends.gd:681-694 | The same text test over the new file(s) |
| 10 one player cannot write another's stats | Pattern exists | 0004:269-290 | Every write function authenticates and writes only the caller's own row; a mock test and a live check list |
| 10 friends invite and join smoke | Yes | smoke_friends.gd:11-17 | Extend it; do not rebuild |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

1. **SQL:** a new file `supabase/migrations/0006_*.sql` (0004 and 0005 stay byte for byte). Reuse `friends_auth(p_id,
   p_secret)` (0004:269-290) inside new SECURITY DEFINER functions; tables with `player uuid references
   friend_players(id) on delete cascade`, RLS on, no policy, grants revoked (copy 0004:132-139). Give the new client
   functions their own prefix (`stats_`, `lb_`, `save_`), because the applied-service check lists `friends_%` and
   expects exactly 11 (t398_friends.md:173-175).
2. **Limits:** do not add keys to `friends_cfg()` or to friends.json `limits`: a test demands the two have the same
   keys (test_u30_friends.gd:629-633) and 0004 is applied. Add a second config function and a second data file
   (for example `data/gravelight/online_stats.json`) with the same compare test.
3. **Client backend:** do not add entries to `SupabaseFriendsBackend.RPC`; three pins break (test_u30_friends.gd:676,
   692, 718-719). Write a sibling backend with the same `request(fn, args, cb)` contract and the same `returned_error`
   handling (supabase_friends_backend.gd:60-117), a sibling mock sharing `MockFriendsBackend.players` for the auth
   check (mock_friends_backend.gd:153-161), and a new relay op beside `"friends"` (mock_signal_server.gd:101-103).
4. **Client service:** a new node that asks `Friends` for the credentials and state rather than keeping its own:
   `Friends.is_registered()`, `Friends.online_on()`, `Friends._auth()` (friends_service.gd:150-155, 224-227), the
   backend switch and the headless guard of `_sync_backend` (194-210), and the generation guard for answers that
   arrive after a profile swap (`_gen`, `_stale`, 83, 276-278).
5. **Presence fields** change in four places that must stay in step: `my_state()` (friends_service.gd:524-543),
   `friends_beat` plus the table constraint (0004:83-87, 478-491, 511-513), `FriendsRules.clean_presence` (248-260),
   `MockFriendsBackend._do_beat` (343-414).
6. **Recent players:** `LobbyRules.mate_entry` / `record_recent` (lobby_rules.gd:175-199),
   `LobbyService.record_recent_squad` (lobby_service.gd:703-719), `MenuFriends._build_recent` (menu_friends.gd:321-358),
   cap in lobby.json:13.
7. **Mute:** the three presentation calls `SquadSocial._net_gesture`, `_net_chalk`, `_net_quick_chat`
   (squad_social.gd:503-539); the list belongs under the profile's `friends` block via `FriendsRules.profile_defaults`
   and `ensure` (140-167).
8. **Party:** the private lobby is the party: `LobbyService.create(map, false, ...)` (lobby_service.gd:271-292),
   `FriendsInviteList`, the Play Again vote. No new server object is needed.
9. **Profile:** `_migrate_to_7` after profile_save.gd:237-238, the `new_profile()` merge chain (178), `shape_error`
   type-checks every top-level key on import (458-480), `FriendsRules.export_view` decides what an export may carry
   (175-188). The leaderboard opt-in key already exists: `records_opt_in` (203).
10. **Identity:** any new field goes through `sanitize()` with a clamp (player_identity.gd:208-260) and must fit
    `SIZE_CAP` 4096; the service card must fit `card_max_bytes` 600 (friends.json:13).
11. **Steam seam:** copy `StoreBackend.current()` / `use()` (store_backend.gd:26-35): one interface, one local
    implementation today, a platform one later.
12. **UI:** `MenuFriends.TABS` (menu_friends.gd:17), `FriendRow.make(prefix, person, line, color, buttons)`
    (friend_row.gd:9), the main menu rows (main_menu.gd:385).

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

1. **The branch base may be stale.** In this repository `master` and `origin/master` are `f2ad7d82f` "Merge One Front
   and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44 -05:00). HEAD `cfb03e510` is an ancestor of it
   and 7 commits behind. In my area the difference is `gravelight/autoload/net.gd` (+12 -1, the ENet drain timer in
   `_front_transport`) and `docs/ONLINE.md` (+2). master's DECISIONS reaches T-512; this checkout stops at T-509.
   Whether the other session is still working is not verified. Section 0 of the order says to branch from master
   once UPDATE 39 has merged.
2. **UPDATE 39 code inside my files.** Join-in-progress for One Front lives in `LobbyService.offers_reserve` /
   `_try_reserve` (lobby_service.gd:422-440), `roster_rows` (533-535) and `Net.front_open_slot` (net.gd:973). "Join a
   friend who is in a match" would have to change these and the SQL test for an open lobby. Leave it out of UPDATE 40.
3. **Egg guard:** nothing in this area writes quest data. A fallen tag placed in the world must stay off egg surfaces
   and prompts; the chalk rule already has that check (`ChalkRules.verdict`, squad_social.gd:359, 461).
4. **The real profile and the live service.** New services must copy the friends guard (friends_service.gd:203-204),
   not the lobby pattern (see 3, last bullet). The secret is plain text in the profile, its `.bak1..3` and
   `.pre_import` (profile_save.gd:11, 501, 567). The "no log line can hold the secret" test reads a fixed file list
   (`CLIENT_FILES`, test_u30_friends.gd:18): new files that touch `_auth()` must be added to an equal test.
5. **Nobody changes the live project without the owner's word** (docs/u30/WORKER_RULES.md:25-27). 0005 is still
   waiting for that word. A new migration must work whether or not 0005 was applied: either leave alone the four
   functions 0005 re-creates, or carry 0005's bodies. The service's migration history holds one entry only
   (NEEDS_DEVIN.md:49), so a CLI push would try the hand-pasted files again.
6. **The sweep deletes cloud data.** `friends_sweep` removes a player unseen for 90 days, or 14 days when no link and
   no block is attached (0004:361-365), and every foreign key cascades (0004:91-92, 103-104, 111-112). A solo player
   with a cloud save and no friends would lose it after two weeks away. The client then gets `no_player`, wipes id,
   code and secret and registers as someone new (friends_service.gd:378-390). The sweep has to count a save or a
   score as "attached", or the TTL has to grow. `friends_forget` also deletes everything (0004:843-855).
7. **Free plan.** The project pauses when idle (README.md:189-194; supabase-keepalive.yml:6-8; NEEDS_DEVIN.md:61).
   The friends design budgets about 130 MB of 500 MB in the worst case (t398_friends.md:32-34, 83) and caps players at
   5000. A cloud save per player multiplies by that cap; the import limit of 2 MB (profile_save.gd:15) is far too
   large a size to allow. Real profile size is not verified (the v3 fixture is 7 KB).
8. **Net authority.** Stats are credited by each client and cosmetics are believed, so any online board is
   self-reported unless the host attests it. Raising the level cap changes the identity clamp on every peer
   (player_identity.gd:217, 320-321). Loadouts with a gameplay effect must use the host-checked kits path, never the
   identity; the identity is also refused during a match (net.gd:1334).
9. **Pins that fail if existing files are edited:** function counts 25 and 27 (test_u30_friends.gd:718-719), the
   SECURITY DEFINER count in 0004 (692), equal limit keys (629), RPC list equals mock list (676),
   `SQL_FILES` is a fixed list of 0004 and 0005 (15), a recent-squad entry has 7 keys (t398_friends.md:351-352, not
   re-verified), `online.json` required keys (test_online.gd:283-285).
10. **Web build.** Friends was never checked in the browser (t398_friends.md:416). The move ticket depends on an
    export file on disk; how export and import behave in a browser is not verified. The Realtime address carries the
    anon key in its query string (supabase_signaling.gd:34-37), which is fine for a public key only.
11. **Performance.** Keep stats out of the heartbeat: a full people list is already about 25 KB (t398_friends.md:97).
    Fetch summaries on page open and tags once at match start. `MenuFriends._content_sig` stringifies every list per
    redraw (menu_friends.gd:100-103); longer rows make that heavier.
12. **Privacy surfaces.** Public lobby rows are readable by anyone with the anon key, with the host's name and every
    player's name and card (0001:84-92; lobby_service.gd:278-281, 527-537). A global leaderboard is a second such
    place. A friend code must never appear in a world-readable row; `lobby_card` carries none
    (player_identity.gd:148-152). The squad does get the code (player_identity.gd:60).
13. **Counted tries.** A new write function with a rate limit must not raise after logging the try, or the limit
    never counts (0004:21-26; test at test_u30_friends.gd:716-735).
14. **Key format.** All code uses the legacy anon JWT; the publishable key is stored and unread (online.json:5).
    Whether the project will keep accepting the JWT is not verified.

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

| # | Call | Options | Recommendation and the one reason |
|---|---|---|---|
| 1 | What "signed in" means | (a) this profile is registered (id + secret) and online features are on; (b) Supabase anonymous auth with JWTs and policies; (c) email or provider accounts | (a). It is what exists, holds no personal data, and the order forbids email; (b) rewrites the working friends auth and needs a dashboard switch |
| 2 | What the cloud holds | whole profile; or a progression subset with a byte cap | The subset with a hard cap (about 32 KB compressed) enforced in SQL: 5000 players times a whole profile does not fit the free database |
| 3 | Sync conflicts | last writer wins; or revision counter plus per-key merge (max for counters, union for unlocks) | Revision plus merge, local file always kept: "playing offline never loses progress" cannot hold under last writer wins |
| 4 | Getting the save onto a new PC | the existing export ticket only; or also a short typed transfer code issued by the service | Ticket only in this update, transfer code noted as a follow-up: no new attack surface while 0005 is not even applied |
| 5 | Leaderboard trust | self-reported with clamps; host-registered match plus each player's own submit; host submits for all | Host registers the match (start time, roster), each player submits only their own row, the service checks roster, elapsed time per round and agreement with the host: it is the only option that meets both "recorded by the host" and "cannot write another player's stats" |
| 6 | Who appears on the global board | everyone registered; or opt-in | Opt-in through the existing `records_opt_in` (default false); friends boards on for registered players: younger players should not be listed to strangers by default |
| 7 | What a board row shows | name and card; or also the code | Name and card only, name filtered on display: a code in a public row lets anyone send requests |
| 8 | Parties | the private lobby is the party; or a party table on the service | The lobby: it already survives matches with the same code, and a server party would need a push channel the friends design avoided on purpose |
| 9 | Mute | local list; or stored on the service | Local, keyed by friend code with a per-match fallback by slot; a blocked player is muted too: the things to mute are shown locally and need no server |
| 10 | Does a block keep a player out of my lobby | no (today); host refuses a joiner whose shared code is on the host's block list | Host refuses, best effort: the code is self-declared, so say "best effort" in the text |
| 11 | Display names | free text plus filter (today); callsign picker; both | Both, picker first and free text kept: a picker cannot leak a real name, and existing names keep working |
| 12 | Fallen tags: whose and what reward | host's friends only; or each player's own friends shown locally | Each player's own friends, a local pickup paying a small capped XP or Coupon reward and no gameplay item: no forged tag can affect another player's match, and Classic Rules has nothing to switch off |
| 13 | Where friend stats travel | inside the heartbeat; or a separate call | A separate call on page open and at match start, cached outside the exported part of the profile: the heartbeat runs every 20 s for every player |
| 14 | 0005 | fold its bodies into the new file; or keep the new file independent | Independent, and ask the owner to apply 0005 then the new one: 0005 has its own reviewed check list |
| 15 | Sweep and cloud saves | keep 14 and 90 days; treat a save as attached; no expiry for saves | Treat a save or score as attached (90-day rule) and tell the player in plain words: silent loss after 14 days breaks the sync promise |
| 16 | Steam seam | three small interfaces (identity, friends, stats) with a local implementation each; or one big platform class | Three interfaces after the `StoreBackend` pattern: each can be swapped and tested alone |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

| Now | Covers |
|---|---|
| `test_u30_friends.gd` (58 tests) | the mock's rules; SQL text against data and client (limits :620, grants :638, RLS :681, counted tries :716, refusal keys :766, 0005 :799); secret in body only :872; cleaning :893-922; identity carries the code only :943; export never holds the secret :987; v4 to v5 :1030-1066; the hub with 2 and 3 clients; headless never live :1171; page, strip, toast, invite list |
| `test_u30_review_fixes.gd` (18) | lost claim answer, pokes, focus, join asks first, stale answers, address key, server_full counted |
| `test_online.gd` (33) | lobby rules, `online.json` holds only public keys (:281-299) |
| `test_lobby_t303.gd` (24), `test_player_identity.gd` (15), `test_u28_profile_guard.gd` (2), `test_profile_v4.gd` | lobby settings, vote, kick, recent squad; sanitizer; headless profile guard; v3 to v4 |
| `smoke_friends` (7 checks: code, add, accept, online, invite, join, menu) | two clients through the real page on the mock relay |
| `smoke_lobby`, `smoke_webrtc`, `smoke_menus` | lobby state machine; two headless instances over WebRTC with drop and rejoin; menus |
| `tools_src/online_live_check.gd` | the only tool that calls the live service (lobbies); not part of the suite |

New ones this area needs for the order's section 10:
1. A unit file for the new migration(s): every new table has RLS and no policy, no table grant, only the listed client
   functions granted, every function pins `search_path`, no raise after a counted try, config equals the data file.
2. Mock tests: A cannot write or read B's save; A cannot write B's score or summary; a non-friend cannot read a
   summary or a tag; blocked and hidden players are left out; impossible numbers are clamped or refused.
3. Cloud save: written and read back on the mock; offline play then reconnect loses nothing; a newer cloud revision
   and a newer local file merge; service away (`network`, `not_applied`) leaves the local save untouched.
4. Profile: v6 to v7 with a real v6 fixture, append-only, safe to run twice (pattern test_u30_friends.gd:1030-1066);
   export never holds the secret after the new keys; shape check passes.
5. Leaderboards: solo and squad boards per map on the mock; friends board lists accepted friends only; opt-in off
   means absent from the global board.
6. Mute and recent: a muted player's quick chat, gesture and chalk are not shown locally and are still relayed to
   others; recent entries merge by code.
7. Smokes: extend `smoke_friends` (compare page opens, a muted row, party invite from the lobby room); extend the
   two-peer `smoke_webrtc` so both players' results are recorded and each submits only its own.
8. A headless test that the new service sends nothing live (pattern test_u30_friends.gd:1171-1181), and the
   no-secret-in-logs test over the new client files.
9. A written after-apply check list for the owner (pattern t398_friends.md:160-220): direct table read refused,
   helper not callable, wrong secret refused on every function, cross-player write refused.

## 9. Open questions for the lead

1. master already holds the One Front merge (`f2ad7d82f`) and this checkout is 7 commits behind it. Rebase the
   UPDATE 40 branches onto master before building, and continue T-numbers from T-512 or higher?
2. Is the Supabase work to be written and mocked only, with apply steps left in `morning/NEEDS_DEVIN.md` (0005 first,
   then the new file)? I assume yes; the order's section 12 reads that way.
3. Cloud sync without accounts cannot recover a profile whose file and export are both lost. Is that acceptable to
   state in the report, or should the short transfer code (call 4) be in this update?
4. May the sweep rule change (call 15)? It needs `friends_sweep` re-created in the new migration, a function 0004
   defines and 0005 does not touch.
5. Is the 5000-player cap, which becomes the cap on cloud saves and leaderboard entrants, still right?
6. Should the global leaderboard ship at all in this update, given it is the one feature that shows names to
   strangers, or friends boards first with global behind the opt-in?
7. Does the stats reader's schema give solo and squad best rounds and best-run death positions per map? The boards
   and fallen tags need both from the local save.
8. Should the headless gap in `LobbyService` (one live GET at boot without a mock flag) be fixed in this update?
   It is in a file UPDATE 39 also edits.
