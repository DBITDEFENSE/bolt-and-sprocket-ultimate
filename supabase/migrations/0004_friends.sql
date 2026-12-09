-- UPDATE 30 (docs/DECISIONS.md T-398, docs/u30/t398_friends.md, docs/ONLINE.md "Friends"): the friends list.
--
-- What lives here
--   friend_players   one row per profile that used an online feature: an id (never shown to anyone else), a friend
--                    code (what others type), the SHA-256 of its secret, its display name and small card, what it is
--                    doing (menu / lobby / match, map, round, players), when it was last heard.
--   friend_links     one row per pair: a request (accepted = false) or a friendship (accepted = true).
--   friend_blocks    who blocked whom.
--   friend_invites   one live invite per pair, to a lobby of public.lobbies.
--   friend_rate_log  the log behind the per-minute / per-day limits.
--
-- Security model (the client only ever has the public anon key; the repo, and so this file, is public)
--   * RLS is on for all five tables, there is NO policy and NO grant: the anon key can neither read nor write a row
--     directly. Everything goes through the SECURITY DEFINER functions at the end of this file.
--   * There are no accounts. A profile proves itself with its id + a 256-bit secret it made itself; the table keeps
--     only the secret's hash, no function ever returns it, and every function that reads or changes anything checks
--     it first ('no_player' / 'bad_secret').
--   * Another player is only ever named by friend code. A code is 9 characters of a 25-letter alphabet drawn by the
--     server (3.8e12 codes). Asking whether a code exists (friends_request, friends_block) is limited per player per
--     minute and per day, and new players are limited per address, so codes cannot be guessed in bulk.
--   * A try that was counted is never answered with an exception. The API runs each call as ONE transaction and an
--     exception takes back everything the call wrote, its row in friend_rate_log included: a limit that is logged
--     and then followed by `raise` never counts. So every function raises only BEFORE its first write (bad secret,
--     bad code format, your own code, the limit itself being reached), and from the log row on it RETURNS a refusal
--     as data: {"error": "<key>"} with HTTP 200, which commits. The client reads both the same way. (A unit test
--     reads this file and fails when a `raise` follows a counted try.)
--   * The limits are exact: a caller's counted tries run one after another (pg_advisory_xact_lock on the caller, or
--     on the kind for a register and a move), so calls sent in the same instant cannot each count the log before
--     any of them has written to it.
--   * Presence, requests and invites are returned only by friends_beat, to the caller, about its accepted friends.
--     Knowing a code shows nothing but that player's name and card after a request (what any lobby they host shows).
--   * Free text: the display name only (24 characters, control characters stripped here; the game runs its word
--     filter on it when it shows it). The card is JSON of at most 600 bytes; the game reads only known ids from it.
--   * friends_cfg() holds every limit. It mirrors data/gravelight/friends.json "limits" (a unit test compares them).
--
-- Needs 0001_lobbies.sql (public.lobbies, public.lobby_client_ip()). Uses only core functions (gen_random_uuid,
-- sha256): no extension. Idempotent: safe to run again (create ... if not exists, create or replace, grants
-- repeated). To remove it again: supabase/README.md "Friends".

-- ====================================================================================================== tables
create table if not exists public.friend_players (
	id          uuid        primary key default gen_random_uuid(),
	code        text        not null,
	secret_hash text        not null,
	name        text        not null default 'Player',
	card        jsonb       not null default '{}'::jsonb,
	status      text        not null default 'menu',
	map         text        not null default '',
	round       integer     not null default 0,
	players     integer     not null default 0,
	slots       integer     not null default 0,
	lobby       text        not null default '',
	hidden      boolean     not null default false,
	expect_s    integer     not null default 20,
	move_hash   text,
	move_until  timestamptz,
	created_at  timestamptz not null default now(),
	seen_at     timestamptz not null default now()
);

do $$
begin
	if not exists (select 1 from pg_constraint where conname = 'friend_players_code_format') then
		alter table public.friend_players add constraint friend_players_code_format
			check (code ~ '^[BCDFGHJKMNPQRSTVWXYZ34679]{9}$');
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_code_unique') then
		alter table public.friend_players add constraint friend_players_code_unique unique (code);
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_secret_unique') then
		alter table public.friend_players add constraint friend_players_secret_unique unique (secret_hash);
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_secret_format') then
		alter table public.friend_players add constraint friend_players_secret_format check (secret_hash ~ '^[0-9a-f]{64}$');
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_name_len') then
		alter table public.friend_players add constraint friend_players_name_len check (char_length(name) between 1 and 24);
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_card_small') then
		alter table public.friend_players add constraint friend_players_card_small
			check (jsonb_typeof(card) = 'object' and octet_length(card::text) <= 700);
	end if;
	if not exists (select 1 from pg_constraint where conname = 'friend_players_state_values') then
		alter table public.friend_players add constraint friend_players_state_values check (
			status in ('menu', 'lobby', 'match') and map ~ '^[a-z0-9_]{0,40}$' and round between 0 and 9999
			and players between 0 and 4 and slots between 0 and 4 and lobby ~ '^([A-Z]{6})?$' and expect_s between 10 and 120);
	end if;
end $$;

create table if not exists public.friend_links (
	lo        uuid        not null references public.friend_players (id) on delete cascade,
	hi        uuid        not null references public.friend_players (id) on delete cascade,
	requester uuid        not null,
	accepted  boolean     not null default false,
	at        timestamptz not null default now(),
	primary key (lo, hi),
	check (lo < hi),
	check (requester = lo or requester = hi)
);
create index if not exists friend_links_hi_idx on public.friend_links (hi);

create table if not exists public.friend_blocks (
	blocker uuid        not null references public.friend_players (id) on delete cascade,
	blocked uuid        not null references public.friend_players (id) on delete cascade,
	at      timestamptz not null default now(),
	primary key (blocker, blocked)
);
create index if not exists friend_blocks_blocked_idx on public.friend_blocks (blocked);

create table if not exists public.friend_invites (
	from_id uuid        not null references public.friend_players (id) on delete cascade,
	to_id   uuid        not null references public.friend_players (id) on delete cascade,
	lobby   text        not null check (lobby ~ '^[A-Z]{6}$'),
	at      timestamptz not null default now(),
	primary key (from_id, to_id)
);
create index if not exists friend_invites_to_idx on public.friend_invites (to_id);

create table if not exists public.friend_rate_log (
	id     bigserial   primary key,
	player uuid,
	ip     text        not null default '',
	kind   text        not null,
	at     timestamptz not null default now()
);
create index if not exists friend_rate_log_player_idx on public.friend_rate_log (player, kind, at);
create index if not exists friend_rate_log_ip_idx on public.friend_rate_log (ip, kind, at);
create index if not exists friend_rate_log_at_idx on public.friend_rate_log (at);

-- ------------------------------------------------------------------------------------------ privileges + RLS
-- RLS on, nothing granted, no policy: with the anon key every direct read or write of these tables is refused.
alter table public.friend_players  enable row level security;
alter table public.friend_links    enable row level security;
alter table public.friend_blocks   enable row level security;
alter table public.friend_invites  enable row level security;
alter table public.friend_rate_log enable row level security;
revoke all on public.friend_players, public.friend_links, public.friend_blocks, public.friend_invites, public.friend_rate_log
	from public, anon, authenticated;
revoke all on sequence public.friend_rate_log_id_seq from public, anon, authenticated;

-- ====================================================================================================== helpers
-- (none of these can be called with the anon key: execute is revoked below)

-- Every limit. KEEP IN STEP with data/gravelight/friends.json "limits" (test_u30_friends compares the two).
-- (stable, not immutable: a limit changed by running this file again is never left folded into a cached plan)
-- friends-cfg-begin
create or replace function public.friends_cfg()
returns jsonb
language sql
stable
set search_path = public, pg_temp
as $$
	select '{
		"friends_max": 100, "pending_out_max": 20, "pending_in_max": 50, "blocks_max": 100,
		"requests_per_min": 6, "requests_per_day": 40, "invites_per_min": 10,
		"registers_per_ip_hour": 6, "registers_per_ip_day": 20, "registers_per_min_all": 30, "players_max": 5000,
		"claims_per_ip_hour": 10, "claims_per_min_all": 60,
		"beat_gap_s": 1, "offline_factor": 2, "offline_grace_s": 15,
		"request_ttl_days": 30, "invite_ttl_s": 600, "player_ttl_days": 90, "idle_ttl_days": 14, "move_ttl_days": 7,
		"card_max_bytes": 600, "name_max": 24
	}'::jsonb;
$$;
-- friends-cfg-end

create or replace function public.friends_lim(key text)
returns integer
language sql
stable
set search_path = public, pg_temp
as $$
	select (public.friends_cfg() ->> key)::integer;
$$;

-- What is stored of a secret (and of a move ticket): its SHA-256 as hex.
create or replace function public.friends_hash(secret text)
returns text
language sql
immutable
set search_path = public, pg_temp
as $$
	select encode(sha256(convert_to(secret, 'UTF8')), 'hex');
$$;

-- A display name as stored: no control characters, trimmed, at most name_max, never empty.
create or replace function public.friends_name(raw text)
returns text
language sql
stable
set search_path = public, pg_temp
as $$
	select coalesce(nullif(left(btrim(regexp_replace(coalesce(raw, ''), '[[:cntrl:]]', '', 'g')), public.friends_lim('name_max')), ''), 'Player');
$$;

-- What a player typed, as a code: upper case, without dashes and spaces; null when it is not a code.
create or replace function public.friends_code(raw text)
returns text
language sql
immutable
set search_path = public, pg_temp
as $$
	select case when c ~ '^[BCDFGHJKMNPQRSTVWXYZ34679]{9}$' then c else null end
	from (select upper(replace(replace(coalesce(raw, ''), '-', ''), ' ', '')) as c) t;
$$;

-- A whole number out of a JSON value, clamped (anything that is not a number gives lo).
create or replace function public.friends_num(v jsonb, lo integer, hi integer)
returns integer
language sql
immutable
set search_path = public, pg_temp
as $$
	select case when jsonb_typeof(v) = 'number' then least(greatest(trunc((v #>> '{}')::numeric), lo), hi)::integer else lo end;
$$;

-- A new friend code: 9 characters of the alphabet from the server's strong random source (the bytes of random
-- UUIDs, without the two bytes that carry the UUID's version and variant; a byte of 250 or more is thrown away so
-- every letter is equally likely).
create or replace function public.friends_new_code()
returns text
language plpgsql
volatile
set search_path = public, pg_temp
as $$
declare
	alphabet constant text := 'BCDFGHJKMNPQRSTVWXYZ34679';
	result text := '';
	b bytea;
	v integer;
begin
	while char_length(result) < 9 loop
		b := uuid_send(gen_random_uuid());
		for i in 0..15 loop
			continue when i = 6 or i = 8;
			v := get_byte(b, i);
			if v < 250 and char_length(result) < 9 then
				result := result || substr(alphabet, (v % 25) + 1, 1);
			end if;
		end loop;
	end loop;
	return result;
end;
$$;

-- The caller's address as the API gateway passes it ('' when there is none): the header the edge network sets itself
-- when it is there, else what 0001's lobby_client_ip() reads. Best effort: the per-address limits lean on it, the
-- totals (registers_per_min_all, claims_per_min_all, players_max) do not.
create or replace function public.friends_client_ip()
returns text
language plpgsql
stable
set search_path = public, pg_temp
as $$
declare
	h json;
begin
	begin
		h := current_setting('request.headers', true)::json;
	exception when others then
		return '';
	end;
	if h is null then
		return '';
	end if;
	return left(coalesce(nullif(btrim(h ->> 'cf-connecting-ip'), ''), public.lobby_client_ip(), ''), 64);
end;
$$;

-- Who is calling: the row for id + secret, or 'no_player' / 'bad_secret'.
create or replace function public.friends_auth(p_id uuid, p_secret text)
returns public.friend_players
language plpgsql
stable
set search_path = public, pg_temp
as $$
declare
	me public.friend_players;
begin
	if p_id is null or p_secret is null or char_length(p_secret) not between 32 and 128 then
		raise exception 'bad_secret' using errcode = 'P0001';
	end if;
	select * into me from public.friend_players where id = p_id;
	if not found then
		raise exception 'no_player' using errcode = 'P0001';
	end if;
	if me.secret_hash <> public.friends_hash(p_secret) then
		raise exception 'bad_secret' using errcode = 'P0001';
	end if;
	return me;
end;
$$;

-- The rate log: how many `kind` by this player (or, with by_ip, from this address) in the last `secs` seconds.
create or replace function public.friends_recent(p_player uuid, p_ip text, p_kind text, secs integer, by_ip boolean)
returns integer
language sql
stable
set search_path = public, pg_temp
as $$
	select count(*)::integer from public.friend_rate_log g
	where g.kind = p_kind and g.at > now() - make_interval(secs => secs)
		and case when by_ip then g.ip = p_ip else g.player = p_player end;
$$;

-- Is `code` a lobby that is alive (and, with need_room, open with a free slot)?
create or replace function public.friends_lobby_open(p_lobby text, need_room boolean)
returns boolean
language sql
stable
set search_path = public, pg_temp
as $$
	select exists (select 1 from public.lobbies l
		where l.code = p_lobby and l.heartbeat_at >= now() - interval '120 seconds'
			and case when need_room then l.status = 'open' and jsonb_array_length(l.players) < l.max_players
				else l.status in ('open', 'starting') end);
$$;

-- The add-by-code limits (a request, a block): per minute and per day, counted whether or not the code exists.
-- Raises when a limit is reached (nothing is written then); otherwise writes the try to the log. AFTER this call the
-- caller must not raise any more: an exception would take the log row back, and the try would not have counted.
create or replace function public.friends_lookup_limit(p_player uuid)
returns void
language plpgsql
volatile
set search_path = public, pg_temp
as $$
begin
	-- one counted try of a player at a time (held to the end of the transaction)
	perform pg_advisory_xact_lock(hashtextextended('friends:' || p_player::text, 0));
	if public.friends_recent(p_player, '', 'request', 60, false) >= public.friends_lim('requests_per_min') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	if public.friends_recent(p_player, '', 'request', 86400, false) >= public.friends_lim('requests_per_day') then
		raise exception 'rate_limited_day' using errcode = 'P0001';
	end if;
	insert into public.friend_rate_log (player, kind) values (p_player, 'request');
end;
$$;

-- Friends of a player (accepted links), as a count.
create or replace function public.friends_count(p_player uuid)
returns integer
language sql
stable
set search_path = public, pg_temp
as $$
	select count(*)::integer from public.friend_links l where l.accepted and (l.lo = p_player or l.hi = p_player);
$$;

-- What has lapsed goes: players not heard from for player_ttl_days (idle_ttl_days when nothing is attached to
-- them; their links, blocks and invites go with them), requests nobody answered, old invites, the rate log past a
-- day. Runs from one heartbeat in a hundred, from every register, and daily with pg_cron where it is enabled.
create or replace function public.friends_sweep()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	n integer;
begin
	delete from public.friend_players p
	where p.seen_at < now() - make_interval(days => public.friends_lim('player_ttl_days'))
		or (p.seen_at < now() - make_interval(days => public.friends_lim('idle_ttl_days'))
			and not exists (select 1 from public.friend_links l where l.lo = p.id or l.hi = p.id)
			and not exists (select 1 from public.friend_blocks b where b.blocker = p.id or b.blocked = p.id));
	get diagnostics n = row_count;
	delete from public.friend_links where not accepted and at < now() - make_interval(days => public.friends_lim('request_ttl_days'));
	delete from public.friend_invites where at < now() - make_interval(secs => public.friends_lim('invite_ttl_s'));
	delete from public.friend_rate_log where at < now() - interval '25 hours';
	return n;
end;
$$;

revoke all on function public.friends_cfg() from public, anon, authenticated;
revoke all on function public.friends_lim(text) from public, anon, authenticated;
revoke all on function public.friends_hash(text) from public, anon, authenticated;
revoke all on function public.friends_name(text) from public, anon, authenticated;
revoke all on function public.friends_code(text) from public, anon, authenticated;
revoke all on function public.friends_num(jsonb, integer, integer) from public, anon, authenticated;
revoke all on function public.friends_new_code() from public, anon, authenticated;
revoke all on function public.friends_client_ip() from public, anon, authenticated;
revoke all on function public.friends_auth(uuid, text) from public, anon, authenticated;
revoke all on function public.friends_recent(uuid, text, text, integer, boolean) from public, anon, authenticated;
revoke all on function public.friends_lobby_open(text, boolean) from public, anon, authenticated;
revoke all on function public.friends_lookup_limit(uuid) from public, anon, authenticated;
revoke all on function public.friends_count(uuid) from public, anon, authenticated;
revoke all on function public.friends_sweep() from public, anon, authenticated;

-- ============================================================================== the functions the game calls
-- All SECURITY DEFINER, all with a fixed search_path, all taking the secret in the POST body (never in a URL).
-- A refusal is a short key: raised (HTTP 400, message = the key) while the call has written nothing, returned as
-- {"error": key} (HTTP 200) once it has counted a try. No answer of a call that worked has a key named "error".

-- A new player. The server draws the id and the friend code; the caller's secret is stored as its hash. The same
-- secret again returns the same player (a register whose answer was lost does not make a second row).
-- Refuses: 'bad_secret' (not 32..128 characters), 'rate_limited' (per address per hour and per day, and in total
-- per minute), 'server_full'. Only a register that made a player is counted, and its log row is the last thing
-- written: nothing here has to survive an exception (the sweep a 'server_full' takes back runs again next time).
create or replace function public.friends_register(p_secret text, p_name text, p_card jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	ip text := public.friends_client_ip();
	h text;
	me public.friend_players;
	c jsonb := '{}'::jsonb;
begin
	if p_secret is null or char_length(p_secret) not between 32 and 128 then
		raise exception 'bad_secret' using errcode = 'P0001';
	end if;
	h := public.friends_hash(p_secret);
	-- one register at a time: the limits below and players_max count rows that a register in the same instant
	-- would not have written yet
	perform pg_advisory_xact_lock(hashtextextended('friends:register', 0));
	select * into me from public.friend_players where secret_hash = h;
	if found then
		return jsonb_build_object('id', me.id, 'code', me.code);
	end if;
	if ip <> '' and (public.friends_recent(null, ip, 'register', 3600, true) >= public.friends_lim('registers_per_ip_hour')
			or public.friends_recent(null, ip, 'register', 86400, true) >= public.friends_lim('registers_per_ip_day')) then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	if (select count(*) from public.friend_rate_log g where g.kind = 'register' and g.at > now() - interval '1 minute')
			>= public.friends_lim('registers_per_min_all') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	perform public.friends_sweep();
	if (select count(*) from public.friend_players) >= public.friends_lim('players_max') then
		raise exception 'server_full' using errcode = 'P0001';
	end if;
	if jsonb_typeof(p_card) = 'object' and octet_length(p_card::text) <= public.friends_lim('card_max_bytes') then
		c := p_card;
	end if;
	for attempt in 1..8 loop
		insert into public.friend_players (code, secret_hash, name, card, seen_at)
			values (public.friends_new_code(), h, public.friends_name(p_name), c, now() - interval '1 hour')
			on conflict (code) do nothing
			returning * into me;
		exit when found;
	end loop;
	if me.id is null then
		raise exception 'server_full' using errcode = 'P0001';
	end if;
	insert into public.friend_rate_log (player, ip, kind) values (me.id, ip, 'register');
	return jsonb_build_object('id', me.id, 'code', me.code);
end;
$$;

-- The heartbeat: stores what the caller is doing (p_state: name, card, status, map, round, players, slots, lobby,
-- hidden, next_s) and returns in one answer
--   rev       a hash of the people lists
--   people    {friends, incoming, outgoing, blocked}: [{code, name, card}] (blocked without the card); null when
--             p_have equals rev (nothing changed since the caller last got them)
--   presence  [{code, status, map, round, players, slots, lobby}] for the caller's ACCEPTED friends that are online
--             and not hidden; lobby is the join code only while that lobby is open with a free slot
--   invites   [{code, name, card, lobby, map, at}]: invites to the caller whose lobby is still alive
-- Refuses: 'no_player', 'bad_secret', 'slow_down' (a second call within beat_gap_s).
create or replace function public.friends_beat(p_id uuid, p_secret text, p_state jsonb, p_have text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	s jsonb := case when jsonb_typeof(p_state) = 'object' then p_state else '{}'::jsonb end;
	people jsonb;
	presence jsonb;
	invites jsonb;
	rev text;
begin
	if me.seen_at > now() - make_interval(secs => public.friends_lim('beat_gap_s')) then
		raise exception 'slow_down' using errcode = 'P0001';
	end if;
	update public.friend_players t set
		name = case when s ? 'name' then public.friends_name(s ->> 'name') else t.name end,
		card = case when jsonb_typeof(s -> 'card') = 'object' and octet_length((s -> 'card')::text) <= public.friends_lim('card_max_bytes')
			then s -> 'card' else t.card end,
		status = case when s ->> 'status' in ('menu', 'lobby', 'match') then s ->> 'status' else 'menu' end,
		map = case when jsonb_typeof(s -> 'map') = 'string' and (s ->> 'map') ~ '^[a-z0-9_]{0,40}$' then s ->> 'map' else '' end,
		round = public.friends_num(s -> 'round', 0, 9999),
		players = public.friends_num(s -> 'players', 0, 4),
		slots = public.friends_num(s -> 'slots', 0, 4),
		lobby = case when jsonb_typeof(s -> 'lobby') = 'string' and (s ->> 'lobby') ~ '^[A-Z]{6}$' then s ->> 'lobby' else '' end,
		hidden = coalesce(s -> 'hidden' = 'true'::jsonb, false),
		expect_s = case when jsonb_typeof(s -> 'next_s') = 'number' then public.friends_num(s -> 'next_s', 10, 120) else 20 end,
		seen_at = now()
	where t.id = me.id;

	select jsonb_build_object(
		'friends', coalesce((select jsonb_agg(jsonb_build_object('code', p.code, 'name', p.name, 'card', p.card) order by p.code)
			from public.friend_links l join public.friend_players p on p.id = case when l.lo = me.id then l.hi else l.lo end
			where l.accepted and (l.lo = me.id or l.hi = me.id)), '[]'::jsonb),
		'incoming', coalesce((select jsonb_agg(jsonb_build_object('code', p.code, 'name', p.name, 'card', p.card) order by p.code)
			from public.friend_links l join public.friend_players p on p.id = l.requester
			where not l.accepted and l.requester <> me.id and (l.lo = me.id or l.hi = me.id)
				and l.at > now() - make_interval(days => public.friends_lim('request_ttl_days'))
				and not exists (select 1 from public.friend_blocks b where b.blocker = me.id and b.blocked = l.requester)), '[]'::jsonb),
		'outgoing', coalesce((select jsonb_agg(jsonb_build_object('code', p.code, 'name', p.name, 'card', p.card) order by p.code)
			from public.friend_links l join public.friend_players p on p.id = case when l.lo = me.id then l.hi else l.lo end
			where not l.accepted and l.requester = me.id), '[]'::jsonb),
		'blocked', coalesce((select jsonb_agg(jsonb_build_object('code', p.code, 'name', p.name) order by p.code)
			from public.friend_blocks b join public.friend_players p on p.id = b.blocked
			where b.blocker = me.id), '[]'::jsonb))
	into people;
	rev := md5(people::text);

	select coalesce(jsonb_agg(jsonb_build_object('code', p.code, 'status', p.status, 'map', p.map, 'round', p.round,
			'players', p.players, 'slots', p.slots,
			'lobby', case when p.lobby <> '' and public.friends_lobby_open(p.lobby, true) then p.lobby else '' end) order by p.code), '[]'::jsonb)
	into presence
	from public.friend_links l join public.friend_players p on p.id = case when l.lo = me.id then l.hi else l.lo end
	where l.accepted and (l.lo = me.id or l.hi = me.id) and not p.hidden
		and p.seen_at > now() - make_interval(secs => p.expect_s * public.friends_lim('offline_factor') + public.friends_lim('offline_grace_s'));

	-- the caller's invites: the lapsed ones go (too old, their lobby gone or playing, no longer friends)
	delete from public.friend_invites i
	where i.to_id = me.id and (i.at < now() - make_interval(secs => public.friends_lim('invite_ttl_s'))
		or not public.friends_lobby_open(i.lobby, false)
		or not exists (select 1 from public.friend_links l where l.accepted
			and l.lo = least(i.from_id, i.to_id) and l.hi = greatest(i.from_id, i.to_id)));
	select coalesce(jsonb_agg(jsonb_build_object('code', p.code, 'name', p.name, 'card', p.card, 'lobby', i.lobby,
			'map', lb.map_id, 'at', extract(epoch from i.at)) order by p.code), '[]'::jsonb)
	into invites
	from public.friend_invites i join public.friend_players p on p.id = i.from_id join public.lobbies lb on lb.code = i.lobby
	where i.to_id = me.id;

	if random() < 0.01 then
		perform public.friends_sweep();
	end if;
	return jsonb_build_object('rev', rev, 'people', case when p_have is not distinct from rev then null else people end,
		'presence', presence, 'invites', invites, 'now', extract(epoch from now()), 'code', me.code);
end;
$$;

-- Ask the owner of p_code to be friends. Counts against the caller's add-by-code limits whether or not the code
-- exists. When they asked first, this is the yes. When they blocked the caller, it answers as if it had worked
-- (the row is kept, never shown to them, and does not count against their list).
-- Returns {state: 'pending' | 'friends', code, name}.
-- Raises, before the try is counted: 'bad_code', 'self', 'rate_limited', 'rate_limited_day'.
-- Returns {error: key}, the try counted: 'no_such_code', 'you_blocked', 'friends_full', 'pending_full',
-- 'their_requests_full', 'their_friends_full'.
create or replace function public.friends_request(p_id uuid, p_secret text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	c text := public.friends_code(p_code);
	them public.friend_players;
	l public.friend_links;
begin
	if c is null then
		raise exception 'bad_code' using errcode = 'P0001';
	end if;
	if c = me.code then
		raise exception 'self' using errcode = 'P0001';
	end if;
	perform public.friends_lookup_limit(me.id);
	-- the try is in the log: from here on a refusal is RETURNED, never raised (see the head of this file)
	select * into them from public.friend_players where code = c;
	if not found then
		return jsonb_build_object('error', 'no_such_code');
	end if;
	if exists (select 1 from public.friend_blocks b where b.blocker = me.id and b.blocked = them.id) then
		return jsonb_build_object('error', 'you_blocked');
	end if;
	select * into l from public.friend_links t where t.lo = least(me.id, them.id) and t.hi = greatest(me.id, them.id) for update;
	if found then
		if l.accepted then
			return jsonb_build_object('state', 'friends', 'code', them.code, 'name', them.name);
		end if;
		if l.requester = me.id then
			return jsonb_build_object('state', 'pending', 'code', them.code, 'name', them.name);
		end if;
		-- they asked first: this is the yes
		if public.friends_count(me.id) >= public.friends_lim('friends_max') then
			return jsonb_build_object('error', 'friends_full');
		end if;
		if public.friends_count(them.id) >= public.friends_lim('friends_max') then
			return jsonb_build_object('error', 'their_friends_full');
		end if;
		update public.friend_links t set accepted = true, at = now() where t.lo = l.lo and t.hi = l.hi;
		return jsonb_build_object('state', 'friends', 'code', them.code, 'name', them.name);
	end if;
	if public.friends_count(me.id) >= public.friends_lim('friends_max') then
		return jsonb_build_object('error', 'friends_full');
	end if;
	if (select count(*) from public.friend_links t where not t.accepted and t.requester = me.id) >= public.friends_lim('pending_out_max') then
		return jsonb_build_object('error', 'pending_full');
	end if;
	if not exists (select 1 from public.friend_blocks b where b.blocker = them.id and b.blocked = me.id)
			and (select count(*) from public.friend_links t
				where not t.accepted and t.requester <> them.id and (t.lo = them.id or t.hi = them.id)
					and not exists (select 1 from public.friend_blocks b where b.blocker = them.id and b.blocked = t.requester))
				>= public.friends_lim('pending_in_max') then
		return jsonb_build_object('error', 'their_requests_full');
	end if;
	insert into public.friend_links (lo, hi, requester) values (least(me.id, them.id), greatest(me.id, them.id), me.id)
		on conflict (lo, hi) do nothing;
	return jsonb_build_object('state', 'pending', 'code', them.code, 'name', them.name);
end;
$$;

-- Say yes to the request of the owner of p_code. Returns {state: 'friends', code, name}.
-- Refuses: 'no_request' (none from them, also when the caller blocked them), 'friends_full', 'their_friends_full'.
-- (All raised: nothing is written or counted before them. It tells nothing about codes: 'no_request' is the answer
-- for a code that is nobody's too.)
create or replace function public.friends_accept(p_id uuid, p_secret text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	them public.friend_players;
	l public.friend_links;
begin
	select * into them from public.friend_players where code = public.friends_code(p_code);
	if not found then
		raise exception 'no_request' using errcode = 'P0001';
	end if;
	select * into l from public.friend_links t
		where t.lo = least(me.id, them.id) and t.hi = greatest(me.id, them.id) and not t.accepted and t.requester = them.id
		for update;
	if not found or exists (select 1 from public.friend_blocks b where b.blocker = me.id and b.blocked = them.id) then
		raise exception 'no_request' using errcode = 'P0001';
	end if;
	if public.friends_count(me.id) >= public.friends_lim('friends_max') then
		raise exception 'friends_full' using errcode = 'P0001';
	end if;
	if public.friends_count(them.id) >= public.friends_lim('friends_max') then
		raise exception 'their_friends_full' using errcode = 'P0001';
	end if;
	update public.friend_links t set accepted = true, at = now() where t.lo = l.lo and t.hi = l.hi;
	return jsonb_build_object('state', 'friends', 'code', them.code, 'name', them.name);
end;
$$;

-- Decline a request, cancel one of your own, or remove a friend: whatever there is between the two goes, and any
-- invite. Answers the same for a code that is nobody's, so it tells nothing. Returns {state: 'none'}.
create or replace function public.friends_remove(p_id uuid, p_secret text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	other uuid;
begin
	select id into other from public.friend_players where code = public.friends_code(p_code);
	if found then
		delete from public.friend_links t where t.lo = least(me.id, other) and t.hi = greatest(me.id, other);
		delete from public.friend_invites i where (i.from_id = me.id and i.to_id = other) or (i.from_id = other and i.to_id = me.id);
	end if;
	return jsonb_build_object('state', 'none');
end;
$$;

-- Block (p_on true) or unblock the owner of p_code. Blocking ends a friendship and removes the caller's own
-- request and any invite; the other side is not told: a request of theirs stays pending on their side and is never
-- shown to the caller. Unblocking removes such a hidden request, so nothing old surfaces. Looking a code up counts
-- against the add-by-code limits. Returns {state: 'blocked' | 'none'}.
-- Raises, before the try is counted: 'bad_code', 'self', 'rate_limited', 'rate_limited_day'.
-- Returns {error: key}, the try counted: 'no_such_code', 'blocks_full'.
create or replace function public.friends_block(p_id uuid, p_secret text, p_code text, p_on boolean)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	c text := public.friends_code(p_code);
	other uuid;
begin
	if c is null then
		raise exception 'bad_code' using errcode = 'P0001';
	end if;
	if c = me.code then
		raise exception 'self' using errcode = 'P0001';
	end if;
	perform public.friends_lookup_limit(me.id);
	-- the try is in the log: from here on a refusal is RETURNED, never raised
	select id into other from public.friend_players where code = c;
	if not found then
		return jsonb_build_object('error', 'no_such_code');
	end if;
	if coalesce(p_on, true) then
		if not exists (select 1 from public.friend_blocks b where b.blocker = me.id and b.blocked = other) then
			if (select count(*) from public.friend_blocks b where b.blocker = me.id) >= public.friends_lim('blocks_max') then
				return jsonb_build_object('error', 'blocks_full');
			end if;
			insert into public.friend_blocks (blocker, blocked) values (me.id, other) on conflict do nothing;
		end if;
		delete from public.friend_links t
			where t.lo = least(me.id, other) and t.hi = greatest(me.id, other) and (t.accepted or t.requester = me.id);
		delete from public.friend_invites i where (i.from_id = me.id and i.to_id = other) or (i.from_id = other and i.to_id = me.id);
		return jsonb_build_object('state', 'blocked');
	end if;
	delete from public.friend_blocks b where b.blocker = me.id and b.blocked = other;
	delete from public.friend_links t
		where t.lo = least(me.id, other) and t.hi = greatest(me.id, other) and not t.accepted and t.requester = other;
	return jsonb_build_object('state', 'none');
end;
$$;

-- Invite a friend to an open lobby. One live invite per pair (a new one replaces the old). The same answer for a
-- code that is nobody's and for a player who is not a friend. Returns {state: 'invited'}.
-- Raises, before the try is counted: 'rate_limited'.
-- Returns {error: key}, the try counted (a failed invite is a yes/no on a lobby code, so it costs what a sent one
-- does): 'no_lobby' (no such open lobby), 'not_friends'.
create or replace function public.friends_invite(p_id uuid, p_secret text, p_code text, p_lobby text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	lb text := upper(coalesce(p_lobby, ''));
	other uuid;
begin
	-- one counted try of a player at a time
	perform pg_advisory_xact_lock(hashtextextended('friends:' || me.id::text, 0));
	-- (tidying only: when the raise below takes this delete back, the next call or the sweep does it again)
	delete from public.friend_rate_log g where g.player = me.id and g.kind = 'invite' and g.at < now() - interval '2 minutes';
	if public.friends_recent(me.id, '', 'invite', 60, false) >= public.friends_lim('invites_per_min') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	insert into public.friend_rate_log (player, kind) values (me.id, 'invite');
	-- the try is in the log: from here on a refusal is RETURNED, never raised
	if lb !~ '^[A-Z]{6}$' or not public.friends_lobby_open(lb, false) then
		return jsonb_build_object('error', 'no_lobby');
	end if;
	select id into other from public.friend_players where code = public.friends_code(p_code);
	if not found or not exists (select 1 from public.friend_links t
			where t.accepted and t.lo = least(me.id, other) and t.hi = greatest(me.id, other)) then
		return jsonb_build_object('error', 'not_friends');
	end if;
	insert into public.friend_invites (from_id, to_id, lobby) values (me.id, other, lb)
		on conflict (from_id, to_id) do update set lobby = excluded.lobby, at = now();
	return jsonb_build_object('state', 'invited');
end;
$$;

-- Dismiss an invite from the owner of p_code, or take back one sent to them. Returns {state: 'none'}.
create or replace function public.friends_invite_clear(p_id uuid, p_secret text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	other uuid;
begin
	select id into other from public.friend_players where code = public.friends_code(p_code);
	if found then
		delete from public.friend_invites i where (i.from_id = me.id and i.to_id = other) or (i.from_id = other and i.to_id = me.id);
	end if;
	return jsonb_build_object('state', 'none');
end;
$$;

-- The caller made an export of its profile: p_token_hash is the SHA-256 (64 hex characters) of the one-use ticket
-- that export carries; '' takes it back. Good for move_ttl_days. Returns {state: 'armed' | 'none'}.
-- Refuses: 'move_refused' (not a hash).
create or replace function public.friends_move_arm(p_id uuid, p_secret text, p_token_hash text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
	h text := coalesce(p_token_hash, '');
begin
	if h <> '' and h !~ '^[0-9a-f]{64}$' then
		raise exception 'move_refused' using errcode = 'P0001';
	end if;
	update public.friend_players t set
		move_hash = nullif(h, ''),
		move_until = case when h = '' then null else now() + make_interval(days => public.friends_lim('move_ttl_days')) end
	where t.id = me.id;
	return jsonb_build_object('state', case when h = '' then 'none' else 'armed' end);
end;
$$;

-- An import on another PC: the friend code and the ticket from the export, plus a NEW secret. The player's secret
-- becomes the new one (the old PC's stops working) and the ticket is spent. One answer for every failure, so it
-- tells nothing about codes. Returns {id, code}.
-- Raises, before the try is counted: 'move_refused' (a secret or ticket of the wrong length), 'rate_limited' (per
-- address per hour, and in total per minute).
-- Returns {error: 'move_refused'}, the try counted: a wrong code or ticket, a lapsed ticket, a secret already in use.
create or replace function public.friends_move_claim(p_code text, p_token text, p_secret text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	ip text := public.friends_client_ip();
	me public.friend_players;
	h text;
begin
	if p_secret is null or char_length(p_secret) not between 32 and 128
			or p_token is null or char_length(p_token) not between 32 and 128 then
		raise exception 'move_refused' using errcode = 'P0001';
	end if;
	-- one claim at a time (the total per minute counts every address)
	perform pg_advisory_xact_lock(hashtextextended('friends:claim', 0));
	if ip <> '' and public.friends_recent(null, ip, 'claim', 3600, true) >= public.friends_lim('claims_per_ip_hour') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	if (select count(*) from public.friend_rate_log g where g.kind = 'claim' and g.at > now() - interval '1 minute')
			>= public.friends_lim('claims_per_min_all') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	insert into public.friend_rate_log (ip, kind) values (ip, 'claim');
	-- the try is in the log: from here on a refusal is RETURNED, never raised
	h := public.friends_hash(p_secret);
	select * into me from public.friend_players t
		where t.code = public.friends_code(p_code) and t.move_hash = public.friends_hash(p_token) and t.move_until > now()
		for update;
	if not found or exists (select 1 from public.friend_players q where q.secret_hash = h) then
		return jsonb_build_object('error', 'move_refused');
	end if;
	update public.friend_players t set secret_hash = h, move_hash = null, move_until = null where t.id = me.id;
	return jsonb_build_object('id', me.id, 'code', me.code);
end;
$$;

-- Remove the caller and everything attached to it (its friendships, requests, blocks, invites).
-- Returns {state: 'gone'}.
create or replace function public.friends_forget(p_id uuid, p_secret text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
	me public.friend_players := public.friends_auth(p_id, p_secret);
begin
	delete from public.friend_players t where t.id = me.id;
	return jsonb_build_object('state', 'gone');
end;
$$;

revoke all on function public.friends_register(text, text, jsonb) from public;
revoke all on function public.friends_beat(uuid, text, jsonb, text) from public;
revoke all on function public.friends_request(uuid, text, text) from public;
revoke all on function public.friends_accept(uuid, text, text) from public;
revoke all on function public.friends_remove(uuid, text, text) from public;
revoke all on function public.friends_block(uuid, text, text, boolean) from public;
revoke all on function public.friends_invite(uuid, text, text, text) from public;
revoke all on function public.friends_invite_clear(uuid, text, text) from public;
revoke all on function public.friends_move_arm(uuid, text, text) from public;
revoke all on function public.friends_move_claim(text, text, text) from public;
revoke all on function public.friends_forget(uuid, text) from public;
grant execute on function public.friends_register(text, text, jsonb) to anon, authenticated;
grant execute on function public.friends_beat(uuid, text, jsonb, text) to anon, authenticated;
grant execute on function public.friends_request(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_accept(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_remove(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_block(uuid, text, text, boolean) to anon, authenticated;
grant execute on function public.friends_invite(uuid, text, text, text) to anon, authenticated;
grant execute on function public.friends_invite_clear(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_move_arm(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_move_claim(text, text, text) to anon, authenticated;
grant execute on function public.friends_forget(uuid, text) to anon, authenticated;

-- Optional: sweep once a day with pg_cron when the extension is enabled (Database > Extensions > pg_cron).
do $$
begin
	if exists (select 1 from pg_extension where extname = 'pg_cron') then
		begin
			perform cron.unschedule('friends_sweep');
		exception when others then
			null;
		end;
		perform cron.schedule('friends_sweep', '17 4 * * *', 'select public.friends_sweep();');
	end if;
end $$;

-- PostgREST caches the schema: reload it so the new functions are callable at once.
notify pgrst, 'reload schema';
