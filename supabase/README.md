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
- **Sweep**: old rows go from one heartbeat in a hundred and from every new friend code; with `pg_cron` enabled the
  file also schedules `friends_sweep()` daily.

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
