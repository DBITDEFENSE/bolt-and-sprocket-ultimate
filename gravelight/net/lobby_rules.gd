class_name LobbyRules
extends RefCounted
## UPDATE 22 section 6 (T-303): the lobby's rules as pure functions (data in data/gravelight/lobby.json), so the unit
## tests and the smokes check them without a network: lobby tags, the map vote (ties go to the host's pick), the Play
## Again vote (a majority of the humans decides), the kick block, the recent-squadmates list and the invite line.
## Net and LobbyService hold the state and call these; MenuLobby and the game-over panel only show what they return.

const CHOICES: PackedStringArray = ["again", "lobby", "leave"]
const CHOICE_LABELS: Dictionary = {"again": "Play again", "lobby": "Back to lobby", "leave": "Leave"}


static func cfg() -> Dictionary:
	return GLData.table("lobby")


# ================================================================== tags

static func tag_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for t: Variant in cfg().get("tags", []):
		if t is Dictionary:
			out.append(str((t as Dictionary).get("id", "")))
	return out


static func tag_name(id: String) -> String:
	for t: Variant in cfg().get("tags", []):
		if t is Dictionary and str((t as Dictionary).get("id", "")) == id:
			return str((t as Dictionary).get("name", id))
	return id


static func tag_hint(id: String) -> String:
	for t: Variant in cfg().get("tags", []):
		if t is Dictionary and str((t as Dictionary).get("id", "")) == id:
			return str((t as Dictionary).get("hint", ""))
	return ""


## Known tag ids only, each once, in the data's order, at most tags_max. Anything else ([], junk) -> [].
static func clean_tags(v: Variant) -> Array:
	var want: Dictionary = {}
	if v is Array:
		for x: Variant in v:
			want[str(x)] = true
	var out: Array = []
	var cap: int = int(cfg().get("tags_max", 4))
	for id: String in tag_ids():
		if want.has(id) and out.size() < cap:
			out.append(id)
	return out


## A lobby row's tags: the `tags` column when the table has it (0003_lobby_tags.sql), else the host's player entry
## (pid 1) in the `players` jsonb, which every table version stores as sent.
static func row_tags(row: Dictionary) -> Array:
	if row.get("tags", null) is Array and not (row["tags"] as Array).is_empty():
		return clean_tags(row["tags"])
	for p: Variant in row.get("players", []):
		if p is Dictionary and int((p as Dictionary).get("pid", 0)) == 1:
			return clean_tags((p as Dictionary).get("tags", []))
	return []


static func row_has_tag(row: Dictionary, tag: String) -> bool:
	return tag == "" or row_tags(row).has(tag)


static func tags_text(tags: Array) -> String:
	var names: PackedStringArray = []
	for t: Variant in clean_tags(tags):
		names.append(tag_name(str(t)))
	return "  ·  ".join(names)


# ================================================================== the map vote

## The vote's maps: the host's pick first, then n-1 others from `pool` (map ids the host can play), drawn with `seed`
## so every peer that recomputes it gets the same list. Fewer when the pool is small.
static func vote_choices(host_map: String, pool: Array, n: int, seed_value: int) -> Array:
	var out: Array = [host_map]
	var rest: Array = []
	for m: Variant in pool:
		if str(m) != host_map and not rest.has(str(m)):
			rest.append(str(m))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	while out.size() < n and not rest.is_empty():
		out.append(rest.pop_at(rng.randi_range(0, rest.size() - 1)))
	return out


## Votes per listed map, counting only `voters` (the humans still in the lobby). votes: pid -> map id.
static func vote_tally(maps: Array, votes: Dictionary, voters: Array) -> Dictionary:
	var out: Dictionary = {}
	for m: Variant in maps:
		out[str(m)] = 0
	for pid: Variant in votes.keys():
		var m2: String = str(votes[pid])
		if voters.has(int(pid)) and out.has(m2):
			out[m2] = int(out[m2]) + 1
	return out


## The winning map: the most votes; a tie (or no votes) goes to the host's pick (the host's own vote, else the
## lobby's map); a tie the host's pick isn't in goes to the first tied map in the vote's order.
static func vote_winner(maps: Array, votes: Dictionary, voters: Array, host_pick: String) -> String:
	if maps.is_empty():
		return host_pick
	var tally: Dictionary = vote_tally(maps, votes, voters)
	var best: int = -1
	for m: Variant in maps:
		best = maxi(best, int(tally[str(m)]))
	var tied: Array = []
	for m2: Variant in maps:
		if int(tally[str(m2)]) == best:
			tied.append(str(m2))
	if tied.size() == 1:
		return str(tied[0])
	if tied.has(host_pick):
		return host_pick
	return str(tied[0])


# ================================================================== Play Again

## {again, lobby, leave, voted, humans}: the votes of the humans in `humans` (pids). votes: pid -> choice.
static func play_again_tally(votes: Dictionary, humans: Array) -> Dictionary:
	var t: Dictionary = {"again": 0, "lobby": 0, "leave": 0, "voted": 0, "humans": humans.size()}
	for pid: Variant in votes.keys():
		var c: String = str(votes[pid])
		if humans.has(int(pid)) and CHOICES.has(c):
			t[c] = int(t[c]) + 1
			t["voted"] = int(t["voted"]) + 1
	return t


## What the squad does: "again" (the same setup, same squad, same code), "lobby" (Back to lobby) or "" (still open).
## A majority of the humans who stay decides at once; when everyone has voted without one, the host's vote breaks
## the tie (Back to lobby if the host is leaving); when the time is up without a majority, Back to lobby.
static func play_again_result(votes: Dictionary, humans: Array, host_vote: String, timed_out: bool = false) -> String:
	var t: Dictionary = play_again_tally(votes, humans)
	var staying: int = int(t["humans"]) - int(t["leave"])
	if staying <= 0:
		return "lobby"
	if int(t["again"]) * 2 > staying:
		return "again"
	if int(t["lobby"]) * 2 > staying:
		return "lobby"
	if int(t["voted"]) >= int(t["humans"]):
		if int(t["again"]) != int(t["lobby"]):
			return "again" if int(t["again"]) > int(t["lobby"]) else "lobby"
		return host_vote if host_vote == "again" else "lobby"
	if timed_out:
		return "lobby"
	return ""


# ================================================================== kick

## Seconds a kicked token is still blocked (0 = free). blocks: token -> unblock time (msec, the host's clock).
static func block_left_s(blocks: Dictionary, token: String, now_ms: int) -> float:
	if token == "" or not blocks.has(token):
		return 0.0
	return maxf(0.0, float(int(blocks[token]) - now_ms) / 1000.0)


static func kicked_message(seconds_left: float) -> String:
	return "The host removed you from that lobby. You can join it again in %d s." % maxi(1, ceili(seconds_left))


# ================================================================== recent squadmates

## One recent-squad entry from what a teammate showed us (their roster name and sanitized identity).
static func mate_entry(name: String, identity: Dictionary, survivor: String, map_id: String, date: String) -> Dictionary:
	var card: Dictionary = identity.get("card", {}) if identity.get("card", {}) is Dictionary else {}
	return {"name": str(name).left(24), "tag": str(identity.get("tag", "")).left(4),
		"code": FriendsRules.clean_code(identity.get("friend_code", "")),   # UPDATE 30 (T-398): Recent Squadmates > Add friend
		"card": {"bg": str(card.get("bg", "")), "emblem": str(card.get("emblem", "")), "title": str(card.get("title", ""))},
		"survivor": survivor, "map": map_id, "date": date}


## The list with `entries` put in front (newest first): an older entry for the same name + tag goes, and the list
## keeps at most `max_n`. Pure: returns a new array.
static func record_recent(list: Array, entries: Array, max_n: int) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for e: Variant in entries + list:
		if not (e is Dictionary):
			continue
		var d: Dictionary = e
		var key: String = "%s|%s" % [str(d.get("name", "")).to_lower(), str(d.get("tag", ""))]
		if str(d.get("name", "")) == "" or seen.has(key):
			continue
		seen[key] = true
		out.append(d.duplicate(true))
		if out.size() >= max_n:
			break
	return out


## True when `host_name` is a recent squadmate's name (any case). Best effort: names are not accounts.
static func is_recent_name(list: Array, host_name: String) -> bool:
	var n: String = host_name.strip_edges().to_lower()
	if n == "":
		return false
	for e: Variant in list:
		if e is Dictionary and str((e as Dictionary).get("name", "")).strip_edges().to_lower() == n:
			return true
	return false


# ================================================================== the rest

## The line the Share code button copies.
static func invite_line(code: String) -> String:
	var f: String = str(cfg().get("invite_line", "Join my squad: code %s"))
	return f % code if f.contains("%s") else "%s %s" % [f, code]


## The starting rounds a host may pick on `map_id` ([] = the setting is hidden).
static func start_rounds(map_id: String) -> Array:
	var d: Dictionary = cfg().get("start_rounds", {}) if cfg().get("start_rounds", {}) is Dictionary else {}
	var v: Variant = d.get(map_id, [])
	return (v as Array).duplicate() if v is Array else []
