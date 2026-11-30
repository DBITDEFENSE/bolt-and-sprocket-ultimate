-- UPDATE 22 section 6 (docs/DECISIONS.md T-303, docs/u22/t303_lobby.md): lobby tags.
--
-- Adds `tags` to public.lobbies: a JSON array of at most 4 of 'casual', 'high_round', 'egg_hunt', 'campaign' (the
-- ids in data/gravelight/lobby.json; the game shows them as Casual / High Round / Egg Hunt / Campaign Run in Find a
-- Game and filters Quick Match on one). The host sets them when it creates the lobby and changes them through
-- lobby_update, exactly like map_id or is_public.
--
-- The game works without this migration: it asks once whether the column exists (a one-row select of `tags`) and,
-- until it does, leaves `tags` out of its insert and its Browse select and carries the tags inside the host's entry
-- in `players` (jsonb, already stored as sent). After this migration it fills the column too.
--
-- Run it after 0001_lobbies.sql (0002 is the optional records table). Idempotent: safe to run again
-- (add column if not exists, the constraint added only when missing, create or replace for the functions, grants
-- repeated).

alter table public.lobbies add column if not exists tags jsonb not null default '[]'::jsonb;

do $$
begin
	if not exists (select 1 from pg_constraint where conname = 'lobbies_tags_values') then
		alter table public.lobbies add constraint lobbies_tags_values check (
			jsonb_typeof(tags) = 'array'
			and jsonb_array_length(tags) <= 4
			and tags <@ '["casual", "high_round", "egg_hunt", "campaign"]'::jsonb);
	end if;
end $$;

-- anon may read the tags (the Browse list) and set them on insert; never the token (column grants as in 0001).
grant select (tags) on public.lobbies to anon, authenticated;
grant insert (tags) on public.lobbies to anon, authenticated;

-- The lobby as the client sees it, now with the tags (never the token).
create or replace function public.lobby_public_json(l public.lobbies)
returns jsonb
language sql
stable
set search_path = public
as $$
	select jsonb_build_object(
		'code', l.code, 'map_id', l.map_id, 'is_public', l.is_public, 'host_name', l.host_name,
		'players', l.players, 'fill_bots', l.fill_bots, 'status', l.status, 'max_players', l.max_players,
		'created_at', l.created_at, 'heartbeat_at', l.heartbeat_at, 'tags', l.tags);
$$;
revoke all on function public.lobby_public_json(public.lobbies) from public, anon, authenticated;

-- The host changes its lobby: 0001's patch keys plus `tags` (a bad tags value keeps the old one instead of failing
-- the whole heartbeat).
create or replace function public.lobby_update(code text, host_token text, patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
	l public.lobbies;
	p jsonb := coalesce(patch, '{}'::jsonb);
begin
	if jsonb_typeof(p) <> 'object' then
		raise exception 'bad_patch' using errcode = 'P0001';
	end if;
	update public.lobbies as t set
		map_id = case when p ? 'map_id' then left(p ->> 'map_id', 40) else t.map_id end,
		is_public = case when p ? 'is_public' then (p ->> 'is_public')::boolean else t.is_public end,
		host_name = case when p ? 'host_name' then left(p ->> 'host_name', 24) else t.host_name end,
		players = case when p ? 'players' and jsonb_typeof(p -> 'players') = 'array'
			and jsonb_array_length(p -> 'players') <= t.max_players then p -> 'players' else t.players end,
		fill_bots = case when p ? 'fill_bots' then (p ->> 'fill_bots')::boolean else t.fill_bots end,
		status = case when p ->> 'status' in ('open', 'starting', 'playing', 'closed') then p ->> 'status' else t.status end,
		tags = case when p ? 'tags' and jsonb_typeof(p -> 'tags') = 'array' and jsonb_array_length(p -> 'tags') <= 4
			and (p -> 'tags') <@ '["casual", "high_round", "egg_hunt", "campaign"]'::jsonb then p -> 'tags' else t.tags end,
		heartbeat_at = now()
	where t.code = lobby_update.code and t.host_token = lobby_update.host_token
	returning * into l;
	if not found then
		raise exception 'lobby_not_found' using errcode = 'P0001';
	end if;
	return public.lobby_public_json(l);
end;
$$;
revoke all on function public.lobby_update(text, text, jsonb) from public;
grant execute on function public.lobby_update(text, text, jsonb) to anon, authenticated;

-- PostgREST caches the schema: reload it so the new column is visible to the API at once.
notify pgrst, 'reload schema';
