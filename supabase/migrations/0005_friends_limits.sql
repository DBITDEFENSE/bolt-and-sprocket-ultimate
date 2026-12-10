-- UPDATE 30, review fixes (docs/DECISIONS.md T-404, docs/u30/t398_friends.md "Review fixes (T-404)"): the friends
-- service's limits, a second time. Runs AFTER 0004_friends.sql, which stays as it was applied: nothing of 0004 is
-- edited, this file re-creates whole the functions it changes and adds two helpers and five indexes.
--
-- What changes
--   1. An address is counted by friends_ip_key(): IPv4 as it is, an IPv6 address by its /64 (the first four groups:
--      one home or one phone network gets a /64 and can rotate through all of it), an IPv4 address written as IPv6
--      as the IPv4 one, a text that is not an address as the text. friends_client_ip() now returns that key, so
--      every limit that counts by address (friends_register, friends_move_claim) and every log row written by
--      address uses it.
--   2. friends_register counts every try that gets past its limits, a refused one too: the try is logged first,
--      then 'server_full' is RETURNED ({"error": ...}, HTTP 200, which commits the log row) instead of raised, so a
--      flood of registers against a full service is limited per address and in total like any other. players_max
--      is looked at BEFORE the sweep (a full service answers at once; the sweep runs from heartbeats and pg_cron).
--      The limit itself being reached is still raised before anything is written ('rate_limited'), as everywhere
--      in 0004: counting the refused-by-the-limit tries too would let one address hold the total shut for everyone.
--   3. friends_recent: two plain queries (by address, by player) instead of a CASE in the WHERE, so each uses its
--      index ((ip, kind, at), (player, kind, at)). Indexes for the sweep's deletes and the totals.
--   4. friends_request and friends_accept take the advisory lock of BOTH players, the lower id first
--      (friends_lock_pair), before they count: friends_max and pending_in_max then hold under calls sent at the same
--      instant from two sides (two accepts that each count 99 friends no longer make 101). Every function that
--      takes two of these locks takes them in the same order, so two calls cannot deadlock.
--   5. friends_move_claim answers the same claim again with the player: when the code's stored secret hash already
--      is the hash of the secret sent (the first claim went through and its answer was lost), it is a success and
--      not a counted try. The game keeps that secret before it calls and sends it again on every retry.
--   6. Not changed on purpose: friends_beat has no per-address cap (players behind one address share it).
--
-- Safe to run twice: create or replace, create index if not exists, revokes and grants repeated. Drops nothing,
-- rewrites no row. Each function keeps the owner it has (create or replace does not change it; new ones belong to
-- whoever runs this, as 0004's did), its arguments, its return type, `security definer` where 0004 had it (the
-- functions the game calls, the sweep) and its `set search_path = public, pg_temp`. The grants and revokes 0004
-- gave each re-created function are stated again below.
--
-- The game works against a project with 0004 only and against one with this file too: everything here is optional
-- for it (it keeps the claim's secret and checks a refused claim with a heartbeat; it reads a returned
-- 'server_full' as it read a raised one).
--
-- Needs 0004_friends.sql (and through it 0001_lobbies.sql). Core functions only (inet, sha256): no extension.

-- ====================================================================================================== indexes
-- the sweep: unanswered requests by age, players by when they were last heard, invites by age
create index if not exists friend_links_pending_at_idx on public.friend_links (at) where not accepted;
create index if not exists friend_players_seen_at_idx on public.friend_players (seen_at);
create index if not exists friend_invites_at_idx on public.friend_invites (at);
-- the totals per minute (registers, claims) and a caller's requests that are still waiting (pending_out_max)
create index if not exists friend_rate_log_kind_at_idx on public.friend_rate_log (kind, at);
create index if not exists friend_links_pending_requester_idx on public.friend_links (requester) where not accepted;

-- ====================================================================================================== helpers
-- (none of these can be called with the anon key: execute is revoked below)

-- The text an address is counted by (see 1 above). Never raises: an address that does not parse is its own text.
create or replace function public.friends_ip_key(raw text)
returns text
language plpgsql
immutable
set search_path = public, pg_temp
as $$
declare
	t text := btrim(coalesce(raw, ''));
	a inet;
begin
	if t = '' then
		return '';
	end if;
	begin
		a := t::inet;
	exception when others then
		return left(t, 64);
	end;
	if family(a) = 4 then
		return host(a);
	end if;
	if a <<= '::ffff:0.0.0.0/96'::inet then
		-- an IPv4 address written as IPv6: counted as the IPv4 one
		return host('0.0.0.0'::inet + (set_masklen(a, 128) - '::ffff:0.0.0.0'::inet));
	end if;
	return network(set_masklen(a, 64))::text;
end;
$$;

-- The caller's address as the API gateway passes it ('' when there is none), as friends_ip_key() counts it: the
-- header the edge network sets itself when it is there, else what 0001's lobby_client_ip() reads.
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
	return public.friends_ip_key(left(coalesce(nullif(btrim(h ->> 'cf-connecting-ip'), ''), public.lobby_client_ip(), ''), 64));
end;
$$;

-- The rate log: how many `kind` by this player (or, with by_ip, from this address key) in the last `secs` seconds.
-- Two plain queries, so each one uses its index.
create or replace function public.friends_recent(p_player uuid, p_ip text, p_kind text, secs integer, by_ip boolean)
returns integer
language plpgsql
stable
set search_path = public, pg_temp
as $$
begin
	if by_ip then
		return (select count(*)::integer from public.friend_rate_log g
			where g.ip = p_ip and g.kind = p_kind and g.at > now() - secs * interval '1 second');
	end if;
	return (select count(*)::integer from public.friend_rate_log g
		where g.player = p_player and g.kind = p_kind and g.at > now() - secs * interval '1 second');
end;
$$;

-- The advisory locks of two players (held to the end of the transaction), always the lower id first: a call that
-- counts against both sides' caps holds both, and two such calls cannot each hold one and wait for the other. The
-- lock key is the one friends_lookup_limit and friends_invite take on the caller ('friends:' || id).
create or replace function public.friends_lock_pair(p_a uuid, p_b uuid)
returns void
language plpgsql
volatile
set search_path = public, pg_temp
as $$
begin
	if p_b is null or p_a = p_b then
		perform pg_advisory_xact_lock(hashtextextended('friends:' || p_a::text, 0));
		return;
	end if;
	perform pg_advisory_xact_lock(hashtextextended('friends:' || least(p_a, p_b)::text, 0));
	perform pg_advisory_xact_lock(hashtextextended('friends:' || greatest(p_a, p_b)::text, 0));
end;
$$;

revoke all on function public.friends_ip_key(text) from public, anon, authenticated;
revoke all on function public.friends_client_ip() from public, anon, authenticated;
revoke all on function public.friends_recent(uuid, text, text, integer, boolean) from public, anon, authenticated;
revoke all on function public.friends_lock_pair(uuid, uuid) from public, anon, authenticated;

-- ============================================================================== the functions the game calls

-- A new player. The server draws the id and the friend code; the caller's secret is stored as its hash. The same
-- secret again returns the same player (a register whose answer was lost does not make a second row) and is not
-- counted.
-- Raises, before the try is counted: 'bad_secret' (not 32..128 characters), 'rate_limited' (per address key per
-- hour and per day, and in total per minute: every counted try, refused ones too).
-- Returns {error: key}, the try counted: 'server_full' (players_max reached, or no free code after eight draws).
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
	try_id bigint;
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
	insert into public.friend_rate_log (ip, kind) values (ip, 'register') returning id into try_id;
	-- the try is in the log: from here on a refusal is RETURNED, never raised (see the head of 0004)
	if (select count(*) from public.friend_players) >= public.friends_lim('players_max') then
		return jsonb_build_object('error', 'server_full');
	end if;
	perform public.friends_sweep();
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
		return jsonb_build_object('error', 'server_full');
	end if;
	update public.friend_rate_log g set player = me.id where g.id = try_id;
	return jsonb_build_object('id', me.id, 'code', me.code);
end;
$$;

-- Ask the owner of p_code to be friends. Counts against the caller's add-by-code limits whether or not the code
-- exists. When they asked first, this is the yes. When they blocked the caller, it answers as if it had worked
-- (the row is kept, never shown to them, and does not count against their list).
-- 0005: both players' locks (lower id first) before anything is counted, so the caps hold for calls at one instant.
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
	-- (a read, nothing told: the answer comes after the limit) whose lock to take with the caller's
	select * into them from public.friend_players where code = c;
	perform public.friends_lock_pair(me.id, them.id);
	perform public.friends_lookup_limit(me.id);
	-- the try is in the log: from here on a refusal is RETURNED, never raised (see the head of 0004)
	select * into them from public.friend_players where code = c;
	if them.id is null then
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
-- 0005: both players' locks (lower id first) before the counts, so a burst of accepts cannot pass friends_max.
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
	perform public.friends_lock_pair(me.id, them.id);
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

-- An import on another PC: the friend code and the ticket from the export, plus a NEW secret. The player's secret
-- becomes the new one (the old PC's stops working) and the ticket is spent. One answer for every failure, so it
-- tells nothing about codes. Returns {id, code}.
-- 0005: the same claim again (the code's secret hash already is this secret's: the first claim went through and its
-- answer was lost) answers {id, code} too, and is not counted as a try.
-- Raises, before the try is counted: 'move_refused' (a secret or ticket of the wrong length), 'rate_limited' (per
-- address key per hour, and in total per minute).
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
	h := public.friends_hash(p_secret);
	-- the same claim again: this secret already opens this code (only its owner can know it)
	select * into me from public.friend_players t where t.code = public.friends_code(p_code) and t.secret_hash = h;
	if found then
		return jsonb_build_object('id', me.id, 'code', me.code);
	end if;
	if ip <> '' and public.friends_recent(null, ip, 'claim', 3600, true) >= public.friends_lim('claims_per_ip_hour') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	if (select count(*) from public.friend_rate_log g where g.kind = 'claim' and g.at > now() - interval '1 minute')
			>= public.friends_lim('claims_per_min_all') then
		raise exception 'rate_limited' using errcode = 'P0001';
	end if;
	insert into public.friend_rate_log (ip, kind) values (ip, 'claim');
	-- the try is in the log: from here on a refusal is RETURNED, never raised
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

revoke all on function public.friends_register(text, text, jsonb) from public;
revoke all on function public.friends_request(uuid, text, text) from public;
revoke all on function public.friends_accept(uuid, text, text) from public;
revoke all on function public.friends_move_claim(text, text, text) from public;
grant execute on function public.friends_register(text, text, jsonb) to anon, authenticated;
grant execute on function public.friends_request(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_accept(uuid, text, text) to anon, authenticated;
grant execute on function public.friends_move_claim(text, text, text) to anon, authenticated;

-- PostgREST caches the schema: reload it so the new functions are callable at once.
notify pgrst, 'reload schema';
