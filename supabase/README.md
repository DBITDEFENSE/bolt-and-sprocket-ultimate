# Supabase: the online lobbies

The game's online lobbies (Quick Match, Create, Browse, Join by code) keep one small row per open lobby in a
Supabase table, and the two players' games find each other through Supabase Realtime broadcast messages. The game
itself is then played peer to peer (WebRTC); Supabase never sees gameplay traffic. Plain-words overview:
`docs/ONLINE.md`. Decisions: `docs/DECISIONS.md` T-138.

- Project: `fkoebguijrmlqdqrsgdy` (URL and the public anon key are in `data/gravelight/online.json`).
- Schema: `migrations/0001_lobbies.sql` (table `lobbies`, RLS, rate-limit trigger, the RPCs `lobby_update`,
  `lobby_close`, `lobby_get`, `lobby_join`, `lobby_sweep`). Safe to run more than once.
- **Never** put the service-role key (or the database password) in this repo or in the game. The game only needs the
  anon key, which is public by design.

## Apply the schema (pick one)

### A. Dashboard (no tools needed)
1. Open https://supabase.com/dashboard/project/fkoebguijrmlqdqrsgdy/sql/new
2. Paste the whole of `supabase/migrations/0001_lobbies.sql`, press **Run**. It should end with "Success. No rows
   returned".
3. Check: Table Editor shows `lobbies` with a "RLS enabled" badge, and Database > Functions lists `lobby_update`,
   `lobby_close`, `lobby_get`, `lobby_join`, `lobby_sweep`.

### B. Supabase CLI
```sh
supabase login                                   # opens the browser once
supabase link --project-ref fkoebguijrmlqdqrsgdy # asks for the database password (not stored in the repo)
supabase db push                                 # applies supabase/migrations/*.sql that are not applied yet
```

## Realtime (signaling)
Nothing to set up: the game uses public **broadcast** channels named `lobby:<CODE>` (no table, nothing stored). If
Realtime > Settings has "Allow public access" switched off, switch it back on (private channels would need user
accounts, which the game doesn't have).

## Optional
- Sweep with pg_cron: enable Database > Extensions > `pg_cron`, then run the migration again; it schedules
  `lobby_sweep()` every minute. Without it the game sweeps whenever someone creates or lists lobbies, which is enough.
- Quick health check from a terminal (anon key from `online.json`):
  ```sh
  curl -s "https://fkoebguijrmlqdqrsgdy.supabase.co/rest/v1/lobbies?select=code,map_id,players" -H "apikey: <anon key>"
  ```
  `[]` (or a list) means the table is live; a 404 / "relation does not exist" means the migration wasn't applied.

## Friends (UPDATE 30, T-398)
`migrations/0004_friends.sql` adds the friends list: five tables (`friend_players`, `friend_links`, `friend_blocks`,
`friend_invites`, `friend_rate_log`), RLS on all of them with **no** policy and no grant, and eleven functions the
game calls with the anon key (`friends_register`, `friends_beat`, `friends_request`, `friends_accept`,
`friends_remove`, `friends_block`, `friends_invite`, `friends_invite_clear`, `friends_move_arm`,
`friends_move_claim`, `friends_forget`). It needs `0001_lobbies.sql`, uses no extension, and is safe to run more
than once. Plain words: `docs/ONLINE.md` "Friends". Decisions and the attacker's table: `docs/u30/t398_friends.md`.

- **Apply**: as above (dashboard: paste the whole file, Run; or `supabase db push`). Until then the game says "The
  friends service isn't switched on for this build yet" and leaves the service alone after one try a session.
- **Check**: the list in `docs/u30/t398_friends.md` ("Checks after the migration is applied"). The short form:
  ```sh
  curl -s "https://fkoebguijrmlqdqrsgdy.supabase.co/rest/v1/friend_players?select=*" -H "apikey: <anon key>"
  ```
  must answer `permission denied`, never rows and never `[]`.
- **Limits** live in one function, `friends_cfg()`, and are mirrored in `data/gravelight/friends.json` "limits" (a
  unit test compares the two). To change one: change both, run the file again.
- **A refusal has two forms, and the difference is what makes the limits count.** The API runs each call as one
  transaction, and an exception undoes everything the call wrote, the row in `friend_rate_log` included. So a
  function raises (HTTP 400, `message` = the key) only while it has written nothing: `bad_secret`, `no_player`,
  `bad_code`, `self`, `slow_down`, and `rate_limited` / `rate_limited_day` when the limit is already reached. Once
  it has written a try to the log (`friends_request`, `friends_block`, `friends_invite`, `friends_move_claim`) it
  answers HTTP 200 with `{"error": "<key>"}` (`no_such_code`, `you_blocked`, `friends_full`, `pending_full`,
  `their_requests_full`, `their_friends_full`, `blocks_full`, `no_lobby`, `not_friends`, `move_refused`). The game
  reads both the same way. **When you edit a function: never `raise` after its try is in the log** (a unit test
  reads the file and fails if one does). The counted tries of one caller also run one after another
  (`pg_advisory_xact_lock`), so calls sent in the same instant cannot slip past a limit together.
- **0005** (`migrations/0005_friends_limits.sql`, T-404, not applied yet): a /64 address key for IPv6, a refused
  register counted, the same move claim again answered, accepts and requests locked per pair. Checks: "After 0005"
  below. The game works with or without it.
- **Sweep**: old rows go from one heartbeat in a hundred and from every new friend code; with `pg_cron` enabled the
  file also schedules `friends_sweep()` daily.

### After 0005 (T-404; the lead or the owner, only if the owner decides to apply it; nothing here was run anywhere)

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

### Remove it again
This deletes every friend code, friendship, request, block and invite. The lobbies are untouched. Paste into the
SQL editor:
```sql
do $$
begin
	if exists (select 1 from pg_extension where extname = 'pg_cron') then
		begin
			perform cron.unschedule('friends_sweep');
		exception when others then
			null;
		end;
	end if;
end $$;
drop function if exists public.friends_register(text, text, jsonb);
drop function if exists public.friends_beat(uuid, text, jsonb, text);
drop function if exists public.friends_request(uuid, text, text);
drop function if exists public.friends_accept(uuid, text, text);
drop function if exists public.friends_remove(uuid, text, text);
drop function if exists public.friends_block(uuid, text, text, boolean);
drop function if exists public.friends_invite(uuid, text, text, text);
drop function if exists public.friends_invite_clear(uuid, text, text);
drop function if exists public.friends_move_arm(uuid, text, text);
drop function if exists public.friends_move_claim(text, text, text);
drop function if exists public.friends_forget(uuid, text);
drop function if exists public.friends_sweep();
drop function if exists public.friends_lookup_limit(uuid);
drop function if exists public.friends_count(uuid);
drop function if exists public.friends_lobby_open(text, boolean);
drop function if exists public.friends_recent(uuid, text, text, integer, boolean);
drop function if exists public.friends_auth(uuid, text);
drop function if exists public.friends_client_ip();
drop function if exists public.friends_ip_key(text);        -- (0005)
drop function if exists public.friends_lock_pair(uuid, uuid); -- (0005)
drop function if exists public.friends_new_code();
drop function if exists public.friends_num(jsonb, integer, integer);
drop function if exists public.friends_code(text);
drop function if exists public.friends_name(text);
drop function if exists public.friends_hash(text);
drop function if exists public.friends_lim(text);
drop function if exists public.friends_cfg();
drop table if exists public.friend_invites, public.friend_blocks, public.friend_links, public.friend_rate_log, public.friend_players;
notify pgrst, 'reload schema';
```
The game then says the friends service isn't switched on; every player's list is gone for good (their profiles keep a
last-known copy for display, and get a new code if the file is applied again).

## Paused project (free plan)
Supabase pauses a free project after about a week without traffic. The game then says "Couldn't reach the lobby
service" (the project's address stops resolving). `.github/workflows/supabase-keepalive.yml` reads the table every
second day so it stays awake (DECISIONS T-296). If it pauses anyway: open
https://supabase.com/dashboard/project/fkoebguijrmlqdqrsgdy and press **Restore** (a few minutes), then run the
health check above.
