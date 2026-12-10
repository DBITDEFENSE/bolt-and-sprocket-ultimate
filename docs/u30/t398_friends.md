# T-398: friends ("create a social aspect with friends online etc")

Branch `u30-2-friends`, base `9516c7c4` (`u30-lead`). Worktree `.wt/fps-shadows`.

**Nothing here has touched the live lobby service.** The migration is a file; it has not been applied, and no call
was made to the project. A run without a window cannot reach it at all (the client gets no URL and no key).

## DECISIONS paragraph (for the lead to copy)

**T-398 (UPDATE 30): friends, without accounts.** A profile gets a **player id** and a **friend code** from the
service on its first online use (the Friends page opened, or an online lobby joined) and proves itself with a
**secret it made itself** (32 random bytes as hex); the service keeps only the secret's SHA-256, and every function
that reads or changes anything checks it. The code is 9 characters of a 25-letter alphabet without vowels and without
0 O 1 I L 2 5 8 (so no words and no look-alikes), shown `XXX-XXX-XXX`: 3.8 million million codes, so 100,000 draws do
not collide and a guess is never right. Friendship lives on the service and needs a yes from both sides; knowing a
code shows a name and a card, never presence. One call, the heartbeat, carries what I am doing up and brings the
friends' presence, the requests and the invites down: every 20 s in the menus and a lobby, every 60 s in a match,
not at all with online features off, not at all for a profile that never used an online feature, and not from the
background after a minute. The people lists travel only when they changed (a revision hash), so a quiet heartbeat is
about 1 KB each way. Calls I made that the brief left open: (1) **How the list moves PCs.** An export never holds
the secret; it holds a one-use ticket, and the live profile tells the service the ticket's hash on its next
heartbeat. The import on the other PC trades code + ticket for a new secret of its own; the old PC is then told
"your list moved" and can start a new code. A ticket is good for 7 days and the newest export is the only one that
works. So a stolen export is a key for at most 7 days and only until the owner's own import, not for ever, which a
copied secret would be. The same PC importing its own export keeps its secret and needs no ticket. (2) **Block is
silent in both directions of time**: a blocked player's request is kept and looks pending to them, is never shown
to or counted against the blocker, and is deleted when the blocker unblocks, so nothing old surfaces. (3) **A lobby
code is handed to friends only by the service's own check** that the lobby is alive, open and has a free slot, and
the game only sends it while "Friends can join me without asking" is on; with it off a friend needs an invite.
(4) **Presence is pulled, not pushed**: the hub reads `Lobbies`, `Net`, `GameState` and `RoundManager` when it
beats and is poked on lobby join / change / leave and match start, so `net.gd` and `lobby_service.gd` are not
edited at all. (5) **Limits were sized for the free database, not for the game**: 5,000 friend codes in total and
100 blocks per player (the brief named neither), because 20,000 x 200 block rows alone would pass the free plan's
500 MB; with these caps the worst an attacker can store is about 130 MB. (6) The service notes the network address
of a new friend code and of a move for a day, for the per-address limits; nothing else about a player's connection
is kept. (7) There is no Realtime channel, no chat, no typed text: the only words that arrive are display names,
and every one goes through the name filter when it is drawn; a card is read as ids and numbers only. (8) **A try
that was counted is answered, never raised.** The API runs a call as one transaction and an exception undoes
everything the call wrote, its row in the rate log included; the first cut logged a wrong guess and then raised
`no_such_code`, so on the real service wrong guesses would have cost nothing (the lead found it reading the file;
the mock had no transactions and could not show it). Now a function raises only before its first write, and from
the log row on it returns `{"error": key}` with HTTP 200, which the client reads exactly as a raised refusal. The
mock runs each call as a transaction and takes a raised one back, and a test reads the SQL for a `raise` after a
counted try. The counted tries of one caller run one after another (an advisory lock), so a burst of calls in the
same instant cannot pass a limit together.
The SQL was never run (no Postgres here, and Docker would have opened a window): it was read twice as the attacker
and parsed with the real Postgres parser (all 82 statements, all 16 PL/pgSQL bodies), and the mock implements the
same rules line for line, with a test that compares the SQL's limits, grants, argument names and error keys to the
client.

## What a player can do now (once the lead has wired the page and the owner has applied the migration)

- Open **Friends**: their own code with Copy; tabs Friends / Requests / Recent / Add a friend.
- **Add** by typing a code (any case, dashes or not), or with one press on a **Recent** squadmate who shared a code.
- **Requests need a yes**: Accept / Decline / Block on what came in, Cancel on what was sent, Unblock on the block list.
- **See friends**: online first, then by name, each with their Player Card and a line: Offline / In the menus /
  In a lobby · map · 2 of 4 · you can join (or "full", or "ask for an invite") / In a match · map · round 12.
- **Join** a friend whose lobby has room; **Invite** a friend to the lobby you are in (they get a toast in their
  menus with Join / Dismiss; over a match nothing pops up, the invite waits on the page; it lapses with the lobby).
- **Remove** and **Block** (each asks first; the blocked player is not told).
- Switches: **Online features**, **Appear offline**, **Friends can join me without asking**.
- Without a connection: the list as last known, one plain line saying why, **Try again**.
- **Move PCs**: export, start the game online once, import on the other PC within 7 days.
- **Delete my friend code and my list from the service** (asks first).

## The attacker's table (the anon key and this repo are public)

| The attacker tries | What stops it | What is left |
|---|---|---|
| Read or write a `friend_*` table with the anon key | RLS on all five, no policy, every grant revoked from `public`, `anon`, `authenticated` | Nothing |
| Call a helper (`friends_cfg`, `friends_auth`, `friends_sweep`, ...) | Execute revoked; only the 11 client functions are granted | Nothing |
| Act as another player | Needs that player's id (a random UUID no function ever returns to anyone else) **and** the secret (256 bits; only its hash is stored, no function returns it) | Nothing practical. A modified client that picks a weak secret weakens only itself |
| Hijack a `search_path` | Every function pins `public, pg_temp` and names its tables with the schema | Nothing |
| SQL injection | No dynamic SQL anywhere; every value is a parameter; state fields are matched against a pattern or clamped | Nothing |
| Guess friend codes in bulk | 3.8e12 codes, at most 5,000 in use. The only two calls that say "no such code" (`friends_request`, `friends_block`) share 6 a minute and 40 a day per player, wrong guesses included: "no such code" is returned as an answer after the try is written, never raised, so the try is committed, and a player's tries run one at a time, so a burst cannot outrun the count; new players are limited to 6 an hour and 20 a day per address | From one address: 800 guesses a day, each right with a chance of about one in a thousand million. Useless |
| Learn something from knowing a code | A request returns the name; the pending row shows name and card (what a lobby that player hosts shows anyway). Presence, lobby codes, requests and invites come only from the heartbeat, only to the caller, only about **accepted** friends | Name and card of a code you were given |
| See who someone's friends are | No function returns another player's lists | Nothing |
| Pester someone whose code they have | A request needs the target's yes; decline removes it; **Block** ends it silently. 40 requests a day per identity | A declined requester can ask again until blocked |
| Fill someone's incoming list (50) | Needs 50 identities (20 a day per address); blocked senders do not count; requests lapse after 30 days | A victim with a full list can't be asked by others until they decline or block |
| Invite spam | Invites only between accepted friends, 10 a minute, one live invite per pair, only to a lobby that is alive; remove or block ends it | A friend can invite you 10 times a minute until removed |
| Use presence or invites to test lobby codes | A code is echoed only if that lobby is open with room; `friends_invite` says `no_lobby`, and a failed invite counts against the 10 a minute like a sent one (returned, not raised) | The same yes/no that join-by-code already gives, at 10 a minute. No new knowledge |
| Flood new friend codes | Per address 6 an hour / 20 a day (the edge network's own address header first), 30 a minute in total, 5,000 rows in total; rows with nothing attached go after 14 days | With hundreds of addresses: new players get "busy" or "full" while it lasts. Existing lists keep working. The per-address limit is only as good as the gateway's header |
| Fill the database | Every table is capped per player (100 friends, 20 + 50 pending, 100 blocks, 1 invite per pair, ~20 invite log rows), players capped at 5,000, the rate log is cut after 25 hours | Worst case about 130 MB of the free plan's 500 MB |
| Hammer the functions | A heartbeat within 1 s of the last is refused before anything is written; an unknown id costs one index lookup | Raw request floods are bounded only by Supabase's own gateway, as for the lobby functions today |
| Free text / code in what others see | The only text is the display name: control characters stripped and cut to 24 on the service, the game's word filter on display. The card is at most 600 bytes of JSON and the game reads ids and numbers out of it through `PlayerIdentity.sanitize` (unknown ids become the default) | A modified client can park 600 bytes nobody's game shows |
| Steal an export file | It holds no secret, only a one-use ticket good for 7 days and only if the owner's game armed it | Within those 7 days, before the owner's own import: the thief gets the list (names, cards, presence) and the owner sees "moved to another PC" and starts a new code. Treat an export like a key for a week |
| Take a move ticket by guessing | 256 bits; 10 tries an hour per address, 60 a minute in total, wrong tickets counted (returned, not raised); one answer for every failure | Nothing |
| Read the secret off the wire or a log | HTTPS POST body only, never a URL; no client file prints or logs anything (a test reads the sources for it) | Supabase's own request logs hold bodies only if someone with dashboard access turns that on |
| A squadmate's game sends a fake friend code | `PlayerIdentity.sanitize` keeps exactly 9 letters of the alphabet or nothing; adding it is still only a request to whoever owns that code | Nothing |

## The calls a busy evening makes

One player, three hours: 30 minutes in menus and lobbies at one heartbeat per 20 s (90) plus 150 minutes in matches
at one per 60 s (150) = **240 heartbeats**, plus a handful of actions (a request, an accept, a few invites) and, once
per profile ever, one register. **50 players: about 12,500 calls an evening**, 1.2 a second on average, at most 2.5 a
second if all fifty sit in the menus together. A quiet heartbeat is about 1 KB up and 1 KB down with headers (the
lists come down only when they changed: up to about 25 KB for a full list of 100), so the evening is about 12 MB of
traffic; thirty such evenings are under 400 MB of the free plan's 5 GB a month (as I know the plan; the dashboard's
Usage page has the real figure). In the database fifty players are a few dozen KB. For comparison, the lobby list
already costs one call per open lobby per 20 s. Any heartbeat also keeps the free project awake.

## Lines for the lead to wire

Nothing of mine is placed yet: T-397 owns the menu files. The autoload is already in `project.godot`
(`Friends="*res://gravelight/net/friends_service.gd"`, after `Lobbies`).

**`gravelight/ui/main_menu.gd`**

```gdscript
# _ready(), once:
add_child(InviteToast.new())                       # its own CanvasLayer (20); shows only in the menus
Friends.join_started.connect(_on_friend_join)      # a method, so it goes with the menu

# column_rows(), main column, e.g. after "Play":
["Friends", open_screen.bind(MenuFriends)],

# the strip, wherever the layout wants "3 friends online" and the first cards (FriendsStrip.new(true) stacks them):
var strip: FriendsStrip = FriendsStrip.new()
strip.open_requested.connect(open_screen.bind(MenuFriends))
<holder>.add_child(strip)

func _on_friend_join(_code: String) -> void:
	if _screen is MenuLobby:
		return                                     # the lobby screen is up; it follows Lobbies by itself
	if _screen != null and is_instance_valid(_screen):
		_screen.close()                            # the Friends page (or any other page) makes way
	open_screen(MenuLobby)                         # shows "joining" for the code Friends handed to Lobbies.join
```

`smoke_friends` step "menu" applies exactly these lines to the real main menu from outside and presses Join.

**`gravelight/ui/menu_lobby.gd`**

```gdscript
# _build_room(), inside `if online:`, after the "Copy invite" button (the one entry point):
var invite_list: FriendsInviteList = FriendsInviteList.new()
invite_list.open_requested.connect(func() -> void: add_child(MenuFriends.new()))
content.add_child(invite_list)

# _build_home(), optional, the strip on the Co-op page:
var strip: FriendsStrip = FriendsStrip.new()
strip.open_requested.connect(func() -> void: add_child(MenuFriends.new()))
content.add_child(strip)
```

The list shows nothing outside an open online lobby, so the `if online:` is belt and braces. Each control redraws
itself on `Friends.friends_changed`; a rebuilt lobby page just makes a new one.

**Optional, `gravelight/ui/menu_settings.gd`**: the three switches live on the Friends page's Add tab; if Settings
should have them too they are `Friends.set_online(on)`, `Friends.set_appear_offline(on)`, `Friends.set_open_join(on)`
with `Friends.online_on()` and `Friends.setting("appear_offline" | "open_join")` as their values.

**API of the hub, for anything else**: signals `friends_changed`, `invite_received(invite)`, `status_changed`,
`join_started(lobby_code)`, `notice(text, good)`; lists `friends`, `incoming`, `outgoing`, `blocked`, `presence`
(code -> row), `invites`; `sorted_friends()`, `online_friends()`, `online_count()`, `presence_of(code)`,
`relation(code)`; actions `activate()`, `add(code_text)`, `accept`, `decline`, `cancel`, `remove`, `block`,
`unblock`, `invite(code)`, `join_friend(code)`, `accept_invite(inv)`, `dismiss_invite(inv)`, `retry()`,
`start_over()`, `forget()`, `copy_code()`.

## Checks after the migration is applied (the lead or the owner; nothing here was run against the service)

`$URL` and `$ANON` are `supabase_url` and `supabase_anon_key` from `data/gravelight/online.json`. Every `curl` gets
`-H "apikey: $ANON" -H "Authorization: Bearer $ANON" -H "Content-Type: application/json"`.

1. Paste `supabase/migrations/0004_friends.sql` into the SQL editor, Run: "Success. No rows returned". **Run it a
   second time**: the same (it is written to be run twice).
2. Table Editor: `friend_players`, `friend_links`, `friend_blocks`, `friend_invites`, `friend_rate_log`, each with
   the RLS badge and **no** policy.
3. A direct read is refused: `curl -s "$URL/rest/v1/friend_players?select=*"` gives `permission denied` (42501),
   never rows and never `[]`. The same for the other four, and for a `-X POST` insert.
4. A helper is not callable: `curl -s -X POST "$URL/rest/v1/rpc/friends_cfg"`, `.../friends_sweep`,
   `.../friends_auth -d '{"p_id":"00000000-0000-0000-0000-000000000000","p_secret":"x"}'`: 404 (PGRST202) or 42501.
5. In the SQL editor, only the 11 client functions are granted:
   `select routine_name, grantee from information_schema.routine_privileges where routine_schema = 'public' and routine_name like 'friends_%' and grantee in ('anon', 'authenticated', 'PUBLIC') order by 1, 2;`
   lists `friends_register, _beat, _request, _accept, _remove, _block, _invite, _invite_clear, _move_arm, _move_claim, _forget` twice each (anon, authenticated) and nothing else. And every function pins its path:
   `select proname from pg_proc where pronamespace = 'public'::regnamespace and proname like 'friends_%' and (proconfig is null or not proconfig::text like '%search_path=public, pg_temp%');` returns no row.
6. Register twice with one secret (64 hex characters of your own, call it `$S1`):
   `curl -s -X POST "$URL/rest/v1/rpc/friends_register" -d '{"p_secret":"'$S1'","p_name":"Check A","p_card":{}}'`
   gives `{"id": ..., "code": "<9 letters>"}`; the second time the **same** id and code. A second secret `$S2` gives
   player B.
7. **Each function with a wrong secret** (A's id, B's secret) answers 400 with `"message":"bad_secret"`:
   `friends_beat` (`p_state` `{}`, `p_have` `""`), `friends_request`, `friends_accept`, `friends_remove`,
   `friends_block` (`p_on` true), `friends_invite` (`p_lobby` `"AAAAAA"`), `friends_invite_clear`, `friends_move_arm`
   (`p_token_hash` `""`), `friends_forget`. With an id nobody has: `no_player`. `friends_move_claim` with any code and
   any 64-character token answers **200** with `{"error":"move_refused"}` (a counted try, see 9); with a token of 5
   characters it answers 400 with `"message":"move_refused"` (not counted).
8. The flow: A `friends_request` with B's code gives `{"state":"pending", ...}`; B's `friends_beat` lists A under
   `people.incoming` and `presence` is `[]`; B `friends_accept`; A's next `friends_beat` (wait a second: a second
   beat within 1 s answers `slow_down`) lists B under `people.friends` and under `presence`.
9. **The limits count a failure.** (This is the check for the flaw the lead found: a refusal after the log row must
   be an answer, not an error, or the row is undone with the transaction.) As a **fresh player C** (register with a
   third secret `$S3`), so that A's request from check 8 is not in the count, and all within one minute:
   - **Wrong guesses.** Seven `friends_request` calls, each with a well-formed code that is nobody's (9 letters of
     `BCDFGHJKMNPQRSTVWXYZ34679`; take `BBBBBBBBB`, `CCCCCCCCC`, `DDDDDDDDD`, `FFFFFFFFF`, `GGGGGGGGG`, `HHHHHHHHH`,
     `JJJJJJJJJ`, and if one answers `pending` it was somebody's: `friends_remove` it and use another). The first
     six answer **HTTP 200** with `{"error":"no_such_code"}`; the seventh answers **HTTP 400** with
     `"message":"rate_limited"`. If the seventh still says `no_such_code`, the limit is not counting: stop and tell
     me. Then `select count(*) from public.friend_rate_log where kind = 'request' and player = '<C id>';` gives 6.
   - **A wrong move ticket.** Eleven `friends_move_claim` calls from one PC within the hour, each
     `{"p_code":"<C code>","p_token":"<64 characters, any>","p_secret":"<64 hex, any other>"}`: ten answer
     **200** with `{"error":"move_refused"}`, the eleventh **400** with `"message":"rate_limited"`. If all eleven
     say `move_refused`, look at `select ip, count(*) from public.friend_rate_log where kind = 'claim' group by 1;`:
     eleven rows with an empty `ip` mean the gateway's address header is not reaching the function (then only the
     60-a-minute total holds: note it); no rows at all mean the failures are not being counted (tell me).
   - **A failed invite.** Eleven `friends_invite` calls with `"p_lobby":"QQQQQQ"` (no such lobby): ten answer 200
     with `{"error":"no_lobby"}`, the eleventh 400 `rate_limited`.
   - **New codes per address.** Seven registers from one address within the hour: the seventh answers
     `rate_limited` (if all seven pass, the address header again: note it, the total-per-minute limit still
     holds). `friends_forget` each of them after.
   - **A burst.** Optional, with a shell: send twenty wrong-code requests at once
     (`for i in $(seq 20); do curl ... & done; wait`), as B, after B's minute is clear. At most six answer
     `no_such_code`; the rest `rate_limited`. More than six means the lock in `friends_lookup_limit` is not doing
     its work (tell me; the limits are then exact only for calls sent one after another).
10. Clean up: `friends_forget` for A, B and C, then `select count(*) from public.friend_players;` is back where it was.
11. Dashboard > Advisors > Security: nothing new for `friend_*` beyond the note "RLS enabled, no policy", which is
    the design.
12. In the game, windowed, two PCs or two profiles: open Friends on both (a code appears within a few seconds), add
    by code, accept, see "In the menus"; host a private lobby on one, Join from the other; invite back.

If any of 1 to 5 fails, remove it again with the block in `supabase/README.md` ("Friends") and tell me which line.

## After 0005 (T-404; the lead or the owner, only if the owner decides to apply it; nothing here was run anywhere)

`supabase/migrations/0005_friends_limits.sql` needs 0004 and changes no table and no row. It adds five indexes, four
helpers (`friends_ip_key`, `friends_lock_pair`, and new bodies of `friends_client_ip` and `friends_recent`) and new
bodies of `friends_register`, `friends_request`, `friends_accept` and `friends_move_claim`. The game works with or
without it. `$URL` and `$ANON` are `supabase_url` and `supabase_anon_key` from `data/gravelight/online.json`. Every
`curl` gets `-H "apikey: $ANON" -H "Authorization: Bearer $ANON" -H "Content-Type: application/json"`, and every
secret goes in the body, never in the address.

1. Paste the whole file into the SQL editor and Run it: "Success. No rows returned". **Run it a second time**: the
   same. Then run the 0004 check 5 again: the same 11 client functions twice each, nothing else, every path pinned.
2. **Tables and helpers still refuse.** `curl -s "$URL/rest/v1/friend_players?select=*"` gives `permission denied`
   (42501). `curl -s -X POST "$URL/rest/v1/rpc/friends_ip_key" -d '{"raw":"1.2.3.4"}'`, `.../friends_lock_pair -d
   '{"p_a":"00000000-0000-0000-0000-000000000000","p_b":null}'`, `.../friends_client_ip` and `.../friends_recent`
   answer 404 (PGRST202) or 42501, never a value.
3. **The same claim twice succeeds twice.** Register a fresh player M (`$SM`, 64 hex characters), arm a ticket with
   `friends_move_arm` (`p_token_hash` = the sha256 hex of a 64-character token `$T`, as the game's export does), then
   claim it twice with one new secret `$SN`:
   `curl -s -X POST "$URL/rest/v1/rpc/friends_move_claim" -d '{"p_code":"<M code>","p_token":"'$T'","p_secret":"'$SN'"}'`.
   Both answer `{"id": "<M id>", "code": "<M code>"}`. `select count(*) from public.friend_rate_log where kind =
   'claim' and at > now() - interval '5 minutes';` grew by 1, not 2 (the second was not counted). A third claim with another secret `$SO`
   answers 200 `{"error":"move_refused"}`. `friends_beat` with `$SM` answers `bad_secret`; with `$SN` it answers.
4. **Registers beyond the cap are counted.** `players_max` is 5000, so on the live project this can only be read,
   not reached: `select count(*) from public.friend_players;` far below 5000 means the check is skipped (say so).
   Where it can be tried (a branch or a copy of the project, never the live one): run 0005, then
   `create or replace function public.friends_cfg()` with `players_max` set to the current count, and register with
   a new secret: it answers **200** `{"error":"server_full"}` (not 400), and
   `select count(*) from public.friend_rate_log where kind = 'register' and player is null;` grew by one. Seven of
   them from one address within the hour: the seventh answers 400 `rate_limited`.
5. **Two addresses in one /64 share a limit.** In the SQL editor (the helper is not callable with the anon key):
   `select public.friends_ip_key('2001:db8:aa:bb::1'), public.friends_ip_key('2001:db8:aa:bb:ffff::9'),
   public.friends_ip_key('2001:db8:aa:bc::1'), public.friends_ip_key('::ffff:203.0.113.7'), public.friends_ip_key('203.0.113.7');`
   gives `2001:db8:aa:bb::/64` twice, `2001:db8:aa:bc::/64`, then `203.0.113.7` twice. Over the wire it needs a PC
   with two IPv6 addresses in one /64 (Windows' temporary addresses are: `ipconfig` lists them) and a path to the
   service over IPv6: `curl -6 --interface <address 1> ...` for six registers and `curl -6 --interface <address 2>`
   for the seventh, which answers `rate_limited`; then `select ip, count(*) from public.friend_rate_log where kind =
   'register' group by 1;` shows one `.../64` row. Without IPv6 on the PC this **cannot be tested from one PC**: the
   SQL line is the check, and the address header (`cf-connecting-ip`) is the gateway's, as in 0004.
6. **A burst of accepts cannot pass the cap.** In the SQL editor, give a fresh player X (register `$SX`) 99 friends
   that are not real players:
   ```sql
   with d as (
     insert into public.friend_players (code, secret_hash, name)
     select 'ZZZZZZZ' || substr('BCDFGHJKMNPQRSTVWXYZ34679', i / 25 + 1, 1) || substr('BCDFGHJKMNPQRSTVWXYZ34679', i % 25 + 1, 1),
            'check-0005-' || i, 'Check filler'
     from generate_series(1, 99) i returning id)
   insert into public.friend_links (lo, hi, requester, accepted)
   select least(d.id, '<X id>'::uuid), greatest(d.id, '<X id>'::uuid), d.id, true from d;
   ```
   Register Y and Z; both `friends_request` X's code. Then X accepts both **at once** (with a shell:
   `curl ...friends_accept -d '{..."p_code":"<Y code>"}' & curl ...friends_accept -d '{..."p_code":"<Z code>"}' & wait`):
   one answers `{"state":"friends", ...}`, the other 400 `friends_full`, and
   `select count(*) from public.friend_links where accepted and '<X id>'::uuid in (lo, hi);` is 100, never 101.
   Clean up: `delete from public.friend_players where secret_hash like 'check-0005-%';` (the links go with them),
   then `friends_forget` for X, Y, Z and M.
7. **The heartbeat has no limit per address** (it never had one; nothing to see), and 0004's checks 6 to 9 still
   pass as written (a failed register now writes a try row with an empty player: 9's count of `request` rows is
   untouched).
8. Dashboard > Advisors > Security and Performance: nothing new beyond 0004's notes; the five indexes show up under
   their names (`friend_links_pending_at_idx`, `friend_players_seen_at_idx`, `friend_invites_at_idx`,
   `friend_rate_log_kind_at_idx`, `friend_links_pending_requester_idx`).

If 1 or 2 fails, the functions can be put back by running 0004 again (it re-creates every function as it was; the
indexes 0005 added are harmless and can stay or go with `drop index if exists ...`).

## The flaw in the first cut, and what changed (after the lead's reading)

**The flaw.** A limit that is logged and then followed by `raise exception` in the same call never counts: the API
runs a call as one transaction and the exception takes the `friend_rate_log` row back. Wrong friend codes, failed
invites and wrong move tickets were therefore free. The mock kept its log whatever happened, so the tests passed.

**The rule now.** A function raises only before its first write. From its log row on, a refusal is returned:
`return jsonb_build_object('error', '<key>')`, HTTP 200, committed.

| Function | Still raised (nothing written yet) | Now returned as `{"error": key}` (the try counted) |
|---|---|---|
| `friends_lookup_limit` (helper) | `rate_limited`, `rate_limited_day`; then the lock, the count, the log row | - |
| `friends_request` | `bad_secret`, `no_player`, `bad_code`, `self`, the two limits | `no_such_code`, `you_blocked`, `friends_full` (both places), `their_friends_full`, `pending_full`, `their_requests_full` |
| `friends_block` | `bad_secret`, `no_player`, `bad_code`, `self`, the two limits | `no_such_code`, `blocks_full` |
| `friends_invite` | `bad_secret`, `no_player`, `rate_limited` | `no_lobby`, `not_friends` |
| `friends_move_claim` | `move_refused` for a secret or ticket of the wrong length, `rate_limited` (per address, in total) | `move_refused` (wrong code or ticket, lapsed ticket, secret already in use) |
| `friends_register`, `friends_beat`, `friends_accept`, `friends_remove`, `friends_invite_clear`, `friends_move_arm`, `friends_forget` | unchanged: every raise in them comes before any write | - |

**The client.** `SupabaseFriendsBackend.returned_error()` is the one place: a 200 answer that is an object with
`"error"` becomes `cb(false, null, key)`, the same as a raised one; a key this build does not know becomes
`http_200`. `FriendsService` is not changed (it only ever saw the key). No answer of a call that worked has a key
named `error`.

**The mock.** `MockFriendsBackend` runs each call in `_tx`: `_err` is a raise (the tables and the log go back to
what they were), `_refused` a returned refusal (kept). Its answers carry `"raised"` for the tests.

**What else the second reading found** (the question: is anything written before a raise that must survive it?)
- `friends_register`: `perform friends_sweep()` runs before a possible `server_full`, so that sweep is undone.
  Harmless: `server_full` is only raised when the sweep did not make room, and the sweep runs again from the next
  register, from one heartbeat in a hundred and from `pg_cron`. Its log row is written last, on success only.
- `friends_invite`: the delete of the caller's old `invite` log rows is undone when `rate_limited` is raised.
  Harmless (tidying; the next call that is not limited, or the sweep, does it again). Commented in the file.
- `friends_beat`: `slow_down` is raised before the update. `friends_accept`, `friends_move_arm`: every raise before
  any write. `friends_remove`, `friends_invite_clear`, `friends_forget`: nothing raised after `friends_auth`.
- An error that is not ours (a foreign-key failure when the other player is deleted in the same instant) also
  undoes the log row. A caller cannot bring it about, and it tells them nothing about a code.
- **A second way a limit could fail to count, not asked for but fixed: a burst.** Count, then insert, in calls
  sent at the same instant: each counts the log before any of them has committed, and all pass. It was bounded (by
  the number of calls the API runs at once, about ten over a limit), not open like the flaw, but "6 a minute" was
  not exact. Now `friends_lookup_limit` and `friends_invite` take `pg_advisory_xact_lock` on the caller, and
  `friends_register` and `friends_move_claim` one on the kind (their limits count across callers, and
  `players_max` with them), before they count. Four lines; say if you would rather not have them.
- The first cut's check 9 did use made-up codes, so it would have caught the flaw at apply time, but it did not say
  what a pass and a fail look like or name the HTTP codes. It does now, with the move ticket, the invite and a burst.

## Files

New: `supabase/migrations/0004_friends.sql`; `data/gravelight/friends.json`; `gravelight/net/friends_rules.gd`
(every pure rule: codes, the profile block, cleaning what arrives, the presence line, the sentences),
`friends_service.gd` (the autoload), `supabase_friends_backend.gd`, `mock_friends_backend.gd` (the SQL's rules in
memory), `mock_friends_service.gd`; `gravelight/ui/menu_friends.gd`, `friend_row.gd`, `friends_strip.gd`,
`invite_toast.gd`, `friends_invite_list.gd`; `gravelight/tests/unit/test_u30_friends.gd`;
`gravelight/tools_src/smoke_friends.gd/.tscn`, `shots_friends.gd/.tscn`.

Shared files touched, all additive:
- `project.godot`: the autoload line `Friends`.
- `gravelight/autoload/profile_save.gd`: `CURRENT_VERSION` 5, `_migrate_to_5` (adds the `friends` block; raises the
  version only when it is below 5, so it is right before or after T-399's step 6), `new_profile()` merges the block,
  `export_profile()` writes `FriendsRules.export_view(profile)`, `import_profile()` calls `keep_own_secret`.
  **T-399 will touch the same three places** (the constant, `migrate()`, `new_profile()`): keep both steps, the
  constant becomes 6.
- `gravelight/net/player_identity.gd`: `friend_code` in `default_identity`, `build_local`, `sanitize`.
- `gravelight/net/lobby_rules.gd`: `mate_entry` gains `"code"`.
- `gravelight/net/mock_signal_server.gd`: the `friends` table and the `"friends"` relay case (7 lines).
- Tests whose pins moved with the change: `test_profile_v4.gd` (no longer says the newest version is 4),
  `test_lobby_t303.gd` (a recent-squad entry has 7 keys).
- `net.gd`, `lobby_service.gd`, `data.gd` and every menu file of T-397: **not edited**.

## Verified

- `test_u30_friends`: 57 tests (the mock's rules, the SQL file against data and client, the sanitizer, the secret,
  profile 4 to 5, the hub with two and three clients, the page and the controls). Two of them are for the flaw
  above: `test_a_refused_try_still_counts` (the mock now runs a call as a transaction and takes a raised one back;
  with the first cut's "log, then raise" the seventh wrong guess is not limited and it fails) and
  `test_sql_never_raises_after_a_counted_try` (reads the file: nothing is raised after a function's row in the rate
  log, the lock comes before the count, and the keys the SQL returns are the keys the mock returns).
- The seven existing tests the shared edits touch (`test_profile_v4`, `test_profile`, `test_profile_backup`,
  `test_player_identity`, `test_lobby_t303`, `test_online`, `test_u28_profile_guard`), `check_scripts` (0 failed).
- `smoke_friends`: 7 checks (code, add, accept, online, invite, join, menu) through the real page, the real
  `LobbyService` and the real main menu, on the mock relay.
- The SQL: parsed with libpg_query (the Postgres parser itself; `pglast` 8.9 in a scratch folder): 82 statements,
  16 PL/pgSQL bodies, both `do` blocks. Syntax only.
- Frames under WSL (see "Frames").

## Frames

Main checkout, `morning/screenshots/u30/friends/` (untracked there; WSL + Xvfb, software GL, under the render lock;
`gravelight/tools_src/shots_friends.tscn` on the in-memory mock, a `_qa_` profile, the page opened through the real
main menu's `open_screen(MenuFriends)`):

| Frame | 1920x1080 | 1280x720 |
|---|---|---|
| The page with 0 friends | `friends_0.png` | `friends_0_720.png` |
| 3 friends (a joinable lobby, a match, the menus) | `friends_3.png` | `friends_3_720.png` |
| 40 friends, 14 online, the list scrolling | `friends_40.png` | `friends_40_720.png` |
| Requests (2 in, 1 out, 1 blocked) | `requests.png` | |
| Recent (one to add, one already a friend, one without a code) | `recent.png` | |
| Add a friend, the three switches, the plain words | `add.png` | `add_720.png` |
| The controls: both strips, the lobby's Invite list, the toast | `controls.png` | `controls_720.png` |

What I saw: everything fits at both sizes, nothing overlaps, the rows read left to right (card, what they are doing,
the buttons), the code is the brightest thing in the header. Two things the first frames showed and the code now
fixes: the three switches on the Add tab did not line up (the longest label pushed its switch right), and my sample
data gave every sample lobby one host token, so only one of them was joinable (the service allows one open lobby per
host token; the tool's mistake, not the game's). In the controls frame the strip's third card runs under the toast:
that is the test sheet's layout, not a placement. After the last frames one more thing changed: the header's empty
"Try again" row no longer keeps its 6 px gap, so the tabs sit that much higher than in `add.png` and `friends_40.png`.

## Not done

- The page and the controls are **not placed** in the main menu or the lobby room (the lines above).
- The migration is **not applied**; the game says "The friends service isn't switched on for this build yet"
  until it is, having asked once per session (Try again asks again).
- No "friend came online" notice, no favourites, no notes on friends, no chat (the last by decision).
- The invite toast does not take a controller's focus; a controller answers an invite on the Friends page (the strip
  and the tab say "1 invite").
- Settings does not show the three switches (they are on the page's Add tab; the lines above if wanted).
- Recent Squadmates from before this update carry no code and show "No friend code".
- `player_ttl_days` is the brief's 90: a player away for three months comes back to a new code and an empty list.

## Could not check

- **The SQL has never run.** Names, types and privileges are as read, not as executed; the checks above are the
  first real run. That includes the two things the fix leans on: that a returned `{"error": ...}` commits the log
  row (check 9 tells), and that `pg_advisory_xact_lock(hashtextextended(...))` serializes a caller's tries under the
  API's default isolation level, read committed (check 9's burst tells).
- **The REST backend has never spoken to a server** (by rule). Its body shaping and error mapping are tested; a real
  answer's exact shape (for instance how the gateway words an invalid UUID) is not.
- Whether the gateway passes `cf-connecting-ip` to the function (check 9 tells).
- The browser build.
- Two real PCs, a real export moved between them.

## Only the owner can do

- Apply `0004_friends.sql` (dashboard SQL editor, or the lead with the owner's word) and run the checks.
- Try it with a real friend on another PC.

## The five settings to tweak first

| What | File | Key | Now |
|---|---|---|---|
| How fresh presence is in menus and lobbies (and most of the call count) | `data/gravelight/friends.json` | `heartbeat.menu_s`, `heartbeat.lobby_s` | 20 |
| The same in a match | `data/gravelight/friends.json` | `heartbeat.match_s` | 60 |
| How many friends | `data/gravelight/friends.json` **and** the literal in `0004_friends.sql` (`friends_cfg`), then run the file again | `limits.friends_max` | 100 |
| How long an unused friend code lives | the same two places | `limits.player_ttl_days` | 90 |
| How long the invite toast stays, and how many cards the strip shows | `data/gravelight/friends.json` | `ui.toast_s`, `ui.strip_cards` | 20, 3 |

`heartbeat.*` and `ui.*` are the game's alone. Everything under `limits` is enforced by the service: the SQL's copy
is the one that counts, the JSON's copy feeds the mock and the sentences, and a test fails when the two differ.

## Wiki

**Friends.** Every player has a friend code (Friends, top of the page). Give yours to a friend or type theirs under
Add a friend; they need to say yes. After that you see each other: offline, in the menus, in a lobby (and whether
you can join), or in a match with its map and round. Join puts you in a friend's lobby with one press; Invite calls
a friend into yours. People you played with are under Recent, one press to ask. Block stops requests and invites
from someone without telling them. Appear offline hides you from your friends while you still see them. There is no
account and no password: the list belongs to your profile. To take it to another PC, export the profile, start the
game online once more, and import the file there within a week. There is no chat.

## Morning report lines

- Friends are built: a friend code, add by code or from Recent, requests that need a yes, who is online and what
  they are doing, Join and Invite, Block, Appear offline. No accounts, no chat.
- It is not switched on yet: the database file (`supabase/migrations/0004_friends.sql`) has to be run once in the
  Supabase dashboard, and the Friends page has to be placed in the menu (the lead's lines are in the note).
- A busy evening of 50 players is about 12,500 small calls, well inside the free plan.

**The lead, 2026-12-09: the migration is applied to the live project** on the owner's word; what landed is the file byte for byte and checks 2 to 11 passed (DECISIONS T-398 has the results). Check 11's wording is off: the security advisor also lists the 11 client functions as security definer callable by anon and authenticated, which is the design. Not run: check 1 (the file a second time), check 12 (in game), a successful move, a successful invite to a live lobby.

## Review fixes (T-404)

**What was wrong.** A review of the UPDATE 30 merge found eight defects in the friends client, its controls and the
SQL. (A) A move claim made a new secret on every try: if the service took a claim and its answer was lost, the next
try sent another secret, the service refused it (the ticket was spent), and the list was gone from both PCs. Any
`rate_limited` / `slow_down` / network / HTTP error on a claim was also taken as a failed move. (B) Join on an invite
toast or on the Friends page left the player's lobby without a word, closing it for the squad when they hosted.
(C) `poke()` (every `Lobbies.changed`, i.e. every lobby list refresh) cut the heartbeat interval and the backoff
short. (D) The focus jumped: `status_changed` fired on every heartbeat and the Invite list was rebuilt each time;
`_sent_invites` was set before the answer; the Friends page rebuilt under a code being typed. (G) An answer that came
back after an import was written into the new profile. (H) The SQL: IPv6 callers each had their own limit (one
machine has 2^64 addresses), refused registers were not counted and the players cap came after the sweep,
`friends_recent` was one `CASE` query no index could serve, `friends_request` / `friends_accept` checked the friends
cap without holding the other player's lock, and a repeated claim could not be told from a thief.

**What changed (client).** `FriendsService._claim` keeps the new secret in the profile (`friends.move_secret`) and
saves it **before** the call, reuses it on every try, clears it on success; `export_view`, `keep_own_secret` and
`ensure` never let it leave or enter by a file. Only `move_refused` (or an empty error) is a refusal, and even then
the client first sends one heartbeat with the kept secret: if the service answers, the first claim had gone through
(this is how a lost answer is recovered against a project with 0004 only); `bad_secret` / `no_player` there is the
real failed move. Everything else is "try again later" (the backoff). `poke()` does nothing while `_fails > 0` and,
unless forced (a match starting, the window coming back), only acts when the presence it would send differs from the
last one sent. `status_changed` fires only when what it describes changed. Every callback captures a generation
number that an import or Start over bumps; a stale answer is dropped without touching the new profile. `invite()`
marks a friend invited only on success. Join (toast, an invite row, a friend row) goes through the new
`FriendsJoinConfirm` when `Lobbies` is creating / joining / in a lobby / in a match, or `Net` is online (LAN):
"Leave your lobby and join <name>?", plus "Your squad's lobby closes." for a host; Join / Stay, Stay focused, B / Esc
is Stay and goes no further, the focus is trapped on the two buttons and goes back where it was on Stay. The toast
still shows in a lobby. `FriendsInviteList` rebuilds only when its signature changes and puts the focus back on the
same friend's button (or the nearest row's, or Open Friends). `MenuFriends` rebuilds the header and the list each on
its own signature, and never the list while the code field or its pad keys have the focus (it catches up when the
focus moves on).

**What changed (SQL, `supabase/migrations/0005_friends_limits.sql`, new; 0004 untouched).** Five indexes
`if not exists` (pending links by `at` and by requester, `friend_players.seen_at`, `friend_invites.at`,
`friend_rate_log (kind, at)`). Helpers (invoker, revoked from public / anon / authenticated, path pinned):
`friends_ip_key(raw)` (IPv4 as is, IPv4-mapped IPv6 as IPv4, other IPv6 as its /64, unparseable text cut to 64),
`friends_client_ip()` now returns that key, `friends_recent` as two plain count queries, `friends_lock_pair(a, b)`
(both players' advisory locks, the lower key first, the same key text as 0004's per-player lock). Client functions
(security definer, path pinned, revoke from public and grant execute to anon, authenticated restated):
`friends_register` (the try is logged before the players cap, the cap is `return {"error":"server_full"}`, then the
sweep; the try row gets the new id on success), `friends_request` and `friends_accept` (the pair lock before any
count), `friends_move_claim` (the same code with the same secret's hash answers `{id, code}` before the limits and
is not counted). `friends_beat` is not re-created (it had no per-address cap; 0005 adds none). The mock follows each
change line for line (`MockFriendsBackend.ip_key`, `claim_again_ok` = false emulates 0004), and the SQL text tests
read the newest definition of each function across 0004 and 0005.

**Calls I made.** (1) A limit that is already reached in `friends_register` is still **raised** and not logged, so a
flood from one address cannot fill the global per-minute count; only tries that pass the limits are logged, then
counted even when `server_full` refuses them. (2) With the cap before the sweep, a full service sweeps only from beats
(one in a hundred) and pg_cron, not from registers; 5000 is far off. (3) The 0005 helpers stay invoker functions as
in 0004. (4) Recovery against 0004 uses a heartbeat rather than a new RPC, so the client needs nothing 0004 lacks.
(5) `must_ask()` also asks during CREATING / JOINING and for a LAN lobby; Join on a LAN lobby leaves it first. (6) A
friend that cannot be joined still goes straight to `join_friend`, which says why (no question for nothing).

**What I ran** (headless only, `--audio-driver Dummy`, worktree `.wt/day-cycle`, branch `u30-fix-friends`): one
editor import pass; `check_scripts.gd`: 1364 scripts, 0 failed; GUT `-gselect=test_u30` (113 tests, includes the new
`test_u30_review_fixes`, 18 tests) after one fix to the 0005 text test (it now ignores comments); `test_u30_friends`
58/58 after it; `-gselect=test_menu` 42/42; `-gselect=test_lobby` 24/24; smokes `smoke_friends`, `smoke_lobby`,
`smoke_menus` (results in the commit's hand-back). pglast 8.9 (the real Postgres parser) parsed 0005: 26
statements, 8 plpgsql bodies; 0004 again: 82 and 16.

**Not proven.** 0005 has never run on a database (no apply, no call to the live project: the owner decides). The /64
sharing over the wire, the `server_full` count and the accept burst need the "After 0005" checks. Nothing was tried
with a real pad, in a window, or between two PCs; the focus tests use a SubViewport.
