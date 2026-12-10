class_name MockFriendsBackend
extends RefCounted
## The friends tables in memory, with the same rules as `supabase/migrations/0004_friends.sql` and the functions
## `0005_friends_limits.sql` re-creates (UPDATE 30, T-398; T-404 for 0005):
## the tests and the smoke run the whole friends flow against this instead of Supabase. Pure logic; the clock is
## passed in (`now`, unix seconds), so the unit tests can step time. Keep the two in step: a rule changed here is
## changed in the SQL (the limits come from data/gravelight/friends.json "limits" on both sides, and
## test_u30_friends compares the SQL's copy with the file).
##
## What the SQL does, mirrored: a player row per profile (id, friend code, the HASH of its secret, name, card, what it
## is doing, last heard); every function checks id + secret first (ERR_NO_PLAYER / ERR_BAD_SECRET); a friendship is one
## row per pair and needs both sides; presence, requests and invites come back from `beat` only, and only for accepted
## friends; a block is silent (the blocked player's request stays "pending" on their side and is never shown); caps and
## per-minute / per-day limits refuse with a short key; `sweep` removes what has lapsed.
##
## Refusals come in two kinds, as in the SQL, and each call is a transaction (_tx): `_err` is a RAISED one (the call
## is taken back whole), `_refused` a RETURNED one (what the call wrote stays: the try it logged counts). Both reach
## the game as the same (ok = false, error = key); "raised" in the answer says which it was (tests).
##
## 0005 (T-404), mirrored: an address is counted by `ip_key` (an IPv6 address by its /64); `register` counts every try
## that gets past its limits, a refused one too (server_full is returned, players_max is looked at before the sweep);
## `move_claim` answers the same claim again (this secret already opens this code) with the player, uncounted.
## The caps under calls at the same instant (the pair's locks) and the indexes have nothing to mirror here: one call
## runs at a time.

const ERR_BAD_SECRET: String = "bad_secret"
const ERR_NO_PLAYER: String = "no_player"
const ERR_SLOW: String = "slow_down"
const ERR_RATE: String = "rate_limited"
const ERR_RATE_DAY: String = "rate_limited_day"
const ERR_SERVER_FULL: String = "server_full"
const ERR_BAD_CODE: String = "bad_code"
const ERR_SELF: String = "self"
const ERR_NO_CODE: String = "no_such_code"
const ERR_YOU_BLOCKED: String = "you_blocked"
const ERR_FRIENDS_FULL: String = "friends_full"
const ERR_PENDING_FULL: String = "pending_full"
const ERR_THEIR_REQUESTS_FULL: String = "their_requests_full"
const ERR_THEIR_FRIENDS_FULL: String = "their_friends_full"
const ERR_NO_REQUEST: String = "no_request"
const ERR_BLOCKS_FULL: String = "blocks_full"
const ERR_NO_LOBBY: String = "no_lobby"
const ERR_NOT_FRIENDS: String = "not_friends"
const ERR_MOVE_REFUSED: String = "move_refused"
## Every key a refusal can carry (SupabaseFriendsBackend maps a PostgREST error message, or the "error" of a 200
## answer, onto one of these).
const ERRORS: PackedStringArray = [ERR_BAD_SECRET, ERR_NO_PLAYER, ERR_SLOW, ERR_RATE_DAY, ERR_RATE, ERR_SERVER_FULL, ERR_BAD_CODE,
	ERR_SELF, ERR_NO_CODE, ERR_YOU_BLOCKED, ERR_FRIENDS_FULL, ERR_PENDING_FULL, ERR_THEIR_REQUESTS_FULL,
	ERR_THEIR_FRIENDS_FULL, ERR_NO_REQUEST, ERR_BLOCKS_FULL, ERR_NO_LOBBY, ERR_NOT_FRIENDS, ERR_MOVE_REFUSED]
## The functions a client may call (the SQL grants exactly these to the anon key; `sweep` is the service's own).
const FUNCTIONS: PackedStringArray = ["register", "beat", "request", "accept", "remove", "block", "invite", "invite_clear",
	"move_arm", "move_claim", "forget"]
const DAY_S: float = 86400.0

var players: Dictionary = {}    # id -> row
var by_code: Dictionary = {}    # code -> id
var links: Dictionary = {}      # "lo|hi" -> {lo, hi, requester, accepted, at}
var blocks: Dictionary = {}     # "blocker|blocked" -> at
var invites: Dictionary = {}    # "from|to" -> {from, to, lobby, at}
var _log: Array = []            # [player id, ip, kind, at]
## The lobbies table the invites and "you can join" are checked against (the SQL joins public.lobbies).
var lobbies: MockLobbyBackend = null
## The limits (friends.json "limits"); a test may change one.
var lim: Dictionary = {}
## Tests: false answers a repeated move claim as 0004 did (move_refused): the client has to work against both.
var claim_again_ok: bool = true
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Every call that arrived, by function name (tests: "online off makes no call").
var calls: Array[String] = []


func _init(lobby_table: MockLobbyBackend = null) -> void:
	lobbies = lobby_table
	lim = FriendsRules.limits().duplicate(true)
	rng.randomize()


func _l(key: String) -> int:
	return int(lim.get(key, 0))


## Dispatch by name (the mock relay and the in-memory client both use it). Returns {ok, error, result}.
## `args` are the function's arguments by the SQL's names without the p_ prefix; "_ip" stands in for the address
## the API gateway passes.
func call_fn(fn: String, args: Dictionary, now: float) -> Dictionary:
	calls.append(fn)
	var ip: String = str(args.get("_ip", ""))
	var id: String = str(args.get("id", ""))
	var secret: String = str(args.get("secret", ""))
	var code: String = str(args.get("code", ""))
	match fn:
		"register":
			return register(secret, str(args.get("name", "")), args.get("card", {}), now, ip)
		"beat":
			return beat(id, secret, args.get("state", {}), str(args.get("have", "")), now)
		"request":
			return request(id, secret, code, now)
		"accept":
			return accept(id, secret, code, now)
		"remove":
			return remove(id, secret, code)
		"block":
			return block(id, secret, code, bool(args.get("on", true)), now)
		"invite":
			return invite(id, secret, code, str(args.get("lobby", "")), now)
		"invite_clear":
			return invite_clear(id, secret, code)
		"move_arm":
			return move_arm(id, secret, str(args.get("token_hash", "")), now)
		"move_claim":
			return move_claim(code, str(args.get("token", "")), secret, now, ip)
		"forget":
			return forget(id, secret)
	return _err("unknown_fn")


# ================================================================== helpers

func _ok(result: Variant) -> Dictionary:
	return {"ok": true, "error": "", "result": result, "raised": false}


## A refusal the SQL RAISES (`raise exception '<key>'`): the whole call is taken back (see _tx). Only for what comes
## before the call's first write: the secret, a code's format, your own code, a limit that is already reached.
func _err(e: String) -> Dictionary:
	return {"ok": false, "error": e, "result": null, "raised": true}


## A refusal the SQL RETURNS (`return jsonb_build_object('error', '<key>')`, HTTP 200): what the call wrote stays.
## Every refusal after a try was written to the rate log is one of these, or the try would not count.
func _refused(e: String) -> Dictionary:
	return {"ok": false, "error": e, "result": null, "raised": false}


## One call is one transaction, as the API runs it: a RAISED refusal takes back everything the call wrote, its row in
## the rate log included; a RETURNED refusal and every answer that worked are kept. (The first cut of the SQL logged
## a try and then raised 'no_such_code': on the real service the log row went with the exception and wrong guesses
## cost nothing. This mock had no transactions, so its tests could not see it. Now they do.)
func _tx(body: Callable) -> Dictionary:
	var before: Array = [players.duplicate(true), by_code.duplicate(true), links.duplicate(true), blocks.duplicate(true),
		invites.duplicate(true), _log.duplicate(true)]
	var r: Dictionary = body.call()
	if bool(r.get("raised", false)):
		players = before[0]
		by_code = before[1]
		links = before[2]
		blocks = before[3]
		invites = before[4]
		_log = before[5]
	return r


func _auth(id: String, secret: String) -> Dictionary:
	if not FriendsRules.is_secret(secret):
		return {"_error": ERR_BAD_SECRET}
	if not players.has(id):
		return {"_error": ERR_NO_PLAYER}
	var me: Dictionary = players[id]
	if str(me["hash"]) != FriendsRules.hash_secret(secret):
		return {"_error": ERR_BAD_SECRET}
	return me


static func _key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


func _link(a: String, b: String) -> Dictionary:
	return links.get(_key(a, b), {})


static func _other(l: Dictionary, me: String) -> String:
	return str(l["hi"]) if str(l["lo"]) == me else str(l["lo"])


func _count(player: String, ip: String, kind: String, now: float, window_s: float, by_ip: bool = false) -> int:
	var n: int = 0
	for e: Array in _log:
		if str(e[2]) == kind and now - float(e[3]) < window_s and ((by_ip and str(e[1]) == ip) or (not by_ip and str(e[0]) == player)):
			n += 1
	return n


func _note(player: String, ip: String, kind: String, now: float) -> void:
	_log.append([player, ip, kind, now])


## 0005's friends_ip_key: the text an address is counted by. IPv4 as it is, an IPv6 address by its first four groups
## (one home or one phone network is a /64, and it has 2^64 addresses to rotate through), an IPv4 address written as
## IPv6 (::ffff:a.b.c.d) as the IPv4 one, anything that is not an address as the text itself (cut at 64). The SQL's
## text of a /64 is Postgres' (`2001:db8:1:2::/64`); this one writes the same four groups the same way unless they
## end in zeros Postgres would fold: the key only has to be the same for one /64 and different between two.
static func ip_key(raw: String) -> String:
	var t: String = raw.strip_edges()
	if t == "":
		return ""
	if t.contains("/"):
		t = t.get_slice("/", 0)
	if not t.contains(":"):
		return t if t.is_valid_ip_address() else raw.strip_edges().left(64)
	if not t.is_valid_ip_address():
		return raw.strip_edges().left(64)
	var tail4: String = ""
	if t.contains("."):   # the last 32 bits written as IPv4
		tail4 = t.get_slice(":", t.get_slice_count(":") - 1)
		t = t.left(t.length() - tail4.length()) + "0:0"
	var head: PackedStringArray = t.get_slice("::", 0).split(":", false) if t.contains("::") else t.split(":", false)
	var tail: PackedStringArray = t.get_slice("::", 1).split(":", false) if t.contains("::") else PackedStringArray()
	var groups: PackedStringArray = head.duplicate()
	for i: int in 8 - head.size() - tail.size():
		groups.append("0")
	groups.append_array(tail)
	if groups.size() != 8:
		return raw.strip_edges().left(64)
	var nums: Array[int] = []
	for g: String in groups:
		nums.append(g.hex_to_int())
	if tail4 != "" and nums[0] == 0 and nums[1] == 0 and nums[2] == 0 and nums[3] == 0 and nums[4] == 0 and nums[5] == 0xffff:
		return tail4
	return "%x:%x:%x:%x::/64" % [nums[0], nums[1], nums[2], nums[3]]


func _friends_of(id: String) -> Array:
	var out: Array = []
	for l: Dictionary in links.values():
		if bool(l["accepted"]) and (str(l["lo"]) == id or str(l["hi"]) == id):
			out.append(_other(l, id))
	return out


func _pending_out(id: String) -> int:
	var n: int = 0
	for l: Dictionary in links.values():
		if not bool(l["accepted"]) and str(l["requester"]) == id:
			n += 1
	return n


## Requests waiting for `id` that it can see (a blocked player's request is stored but never shown or counted).
func _pending_in(id: String) -> Array:
	var out: Array = []
	for l: Dictionary in links.values():
		if not bool(l["accepted"]) and str(l["requester"]) != id and (str(l["lo"]) == id or str(l["hi"]) == id) \
				and not blocks.has("%s|%s" % [id, str(l["requester"])]):
			out.append(str(l["requester"]))
	return out


static func clean_name(v: Variant, max_len: int) -> String:
	var s: String = ""
	for ch: String in (str(v) if v is String else ""):
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			s += ch
	s = s.strip_edges().left(max_len)
	return s if s != "" else "Player"


func _clean_card(v: Variant, keep: Dictionary) -> Dictionary:
	if v is Dictionary and JSON.stringify(v).to_utf8_buffer().size() <= _l("card_max_bytes"):
		return (v as Dictionary).duplicate(true)
	return keep


static func _num(v: Variant, lo: int, hi: int) -> int:
	return clampi(int(v), lo, hi) if (v is int or v is float) else lo


## The SQL's test for "an open lobby that is still alive" (`room`: and has room).
func _lobby_open(code: String, now: float, room: bool) -> bool:
	if lobbies == null or code == "":
		return false
	var r: Dictionary = lobbies.rows.get(code, {})
	if r.is_empty() or now - float(r.get("heartbeat_at", 0.0)) > lobbies.expire_s:
		return false
	var st: String = str(r.get("status", ""))
	if room:
		return st == "open" and (r.get("players", []) as Array).size() < int(r.get("max_players", 4))
	return st == "open" or st == "starting"


func _online(p: Dictionary, now: float) -> bool:
	return not bool(p["hidden"]) and now - float(p["seen_at"]) <= float(p["expect_s"]) * _l("offline_factor") + _l("offline_grace_s")


func _person(id: String) -> Dictionary:
	var p: Dictionary = players[id]
	return {"code": p["code"], "name": p["name"], "card": (p["card"] as Dictionary).duplicate(true)}


static func _by_code_order(a: Dictionary, b: Dictionary) -> bool:
	return str(a["code"]) < str(b["code"])


# ================================================================== the functions

## A new player: the service draws the id and the friend code; only the secret's hash is kept. The same secret
## again returns the same player (a register whose answer was lost does not make a second one).
func register(secret: String, name: String, card: Variant, now: float, ip: String = "") -> Dictionary:
	return _tx(_do_register.bind(secret, name, card, now, ip_key(ip)))


func _do_register(secret: String, name: String, card: Variant, now: float, ip: String) -> Dictionary:
	if not FriendsRules.is_secret(secret):
		return _err(ERR_BAD_SECRET)
	var h: String = FriendsRules.hash_secret(secret)
	for p: Dictionary in players.values():
		if str(p["hash"]) == h:
			return _ok({"id": p["id"], "code": p["code"]})
	if ip != "" and (_count("", ip, "register", now, 3600.0, true) >= _l("registers_per_ip_hour")
			or _count("", ip, "register", now, DAY_S, true) >= _l("registers_per_ip_day")):
		return _err(ERR_RATE)
	var all_min: int = 0
	for e: Array in _log:
		if str(e[2]) == "register" and now - float(e[3]) < 60.0:
			all_min += 1
	if all_min >= _l("registers_per_min_all"):
		return _err(ERR_RATE)
	_note("", ip, "register", now)
	# the try is in the log (0005: a refused register counts too): from here on a refusal is returned, never raised
	var try_row: Array = _log[_log.size() - 1]
	if players.size() >= _l("players_max"):
		return _refused(ERR_SERVER_FULL)
	var code: String = FriendsRules.make_code(rng)
	while by_code.has(code):
		code = FriendsRules.make_code(rng)
	var id: String = "%08x%08x%08x%08x" % [rng.randi(), rng.randi(), rng.randi(), rng.randi()]
	while players.has(id):
		id = "%08x%08x%08x%08x" % [rng.randi(), rng.randi(), rng.randi(), rng.randi()]
	players[id] = {"id": id, "code": code, "hash": h, "name": clean_name(name, _l("name_max")), "card": _clean_card(card, {}),
		"status": "menu", "map": "", "round": 0, "players": 0, "slots": 0, "lobby": "", "hidden": false, "expect_s": 20,
		"move_hash": "", "move_until": 0.0, "created_at": now, "seen_at": now - 3600.0}
	by_code[code] = id
	try_row[0] = id
	return _ok({"id": id, "code": code})


## The heartbeat: stores what the caller is doing and returns, in one answer, the people lists (only when their
## hash differs from `have`), the presence of the caller's online friends, and the live invites.
func beat(id: String, secret: String, state: Variant, have: String, now: float) -> Dictionary:
	return _tx(_do_beat.bind(id, secret, state, have, now))


func _do_beat(id: String, secret: String, state: Variant, have: String, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	if now - float(me["seen_at"]) < float(_l("beat_gap_s")):
		return _err(ERR_SLOW)
	var s: Dictionary = state if state is Dictionary else {}
	if s.has("name"):
		me["name"] = clean_name(s["name"], _l("name_max"))
	if s.has("card"):
		me["card"] = _clean_card(s["card"], me["card"])
	var st: String = str(s.get("status", "menu"))
	me["status"] = st if FriendsRules.STATUSES.has(st) else "menu"
	var map_id: String = str(s.get("map", "")) if s.get("map", "") is String else ""
	me["map"] = map_id if _is_map_id(map_id) else ""
	me["round"] = _num(s.get("round", 0), 0, 9999)
	me["players"] = _num(s.get("players", 0), 0, 4)
	me["slots"] = _num(s.get("slots", 0), 0, 4)
	me["lobby"] = FriendsRules.clean_lobby(s.get("lobby", ""))
	me["hidden"] = s.get("hidden", false) is bool and bool(s.get("hidden", false))
	me["expect_s"] = _num(s.get("next_s", 20), 10, 120)
	me["seen_at"] = now
	# the people lists
	var friends: Array = []
	for f: String in _friends_of(id):
		friends.append(_person(f))
	friends.sort_custom(_by_code_order)
	var incoming: Array = []
	for r: String in _pending_in(id):
		if now - float(_link(id, r)["at"]) < _l("request_ttl_days") * DAY_S:
			incoming.append(_person(r))
	incoming.sort_custom(_by_code_order)
	var outgoing: Array = []
	for l: Dictionary in links.values():
		if not bool(l["accepted"]) and str(l["requester"]) == id:
			outgoing.append(_person(_other(l, id)))
	outgoing.sort_custom(_by_code_order)
	var blocked: Array = []
	for k: String in blocks.keys():
		if k.begins_with(id + "|"):
			var b: Dictionary = _person(k.get_slice("|", 1))
			b.erase("card")
			blocked.append(b)
	blocked.sort_custom(_by_code_order)
	var people: Dictionary = {"friends": friends, "incoming": incoming, "outgoing": outgoing, "blocked": blocked}
	var rev: String = JSON.stringify(people).md5_text()
	# presence: accepted friends that are online and not hidden; a lobby's code only while it can be joined
	var presence: Array = []
	for f2: String in _friends_of(id):
		var p: Dictionary = players[f2]
		if _online(p, now):
			presence.append({"code": p["code"], "status": p["status"], "map": p["map"], "round": p["round"], "players": p["players"],
				"slots": p["slots"], "lobby": str(p["lobby"]) if _lobby_open(str(p["lobby"]), now, true) else ""})
	presence.sort_custom(_by_code_order)
	# invites: mine, still alive (their lobby open, not older than the ttl, still friends)
	var live: Array = []
	for k2: String in invites.keys():
		var iv: Dictionary = invites[k2]
		if str(iv["to"]) != id:
			continue
		if now - float(iv["at"]) > float(_l("invite_ttl_s")) or not _lobby_open(str(iv["lobby"]), now, false) \
				or not bool(_link(id, str(iv["from"])).get("accepted", false)):
			invites.erase(k2)
			continue
		var row: Dictionary = _person(str(iv["from"]))
		row["lobby"] = iv["lobby"]
		row["map"] = str((lobbies.rows[iv["lobby"]] as Dictionary).get("map_id", ""))
		row["at"] = iv["at"]
		live.append(row)
	live.sort_custom(_by_code_order)
	return _ok({"rev": rev, "people": people if have != rev else null, "presence": presence, "invites": live, "now": now,
		"code": me["code"]})


static func _is_map_id(s: String) -> bool:
	if s.length() > 40:
		return false
	for ch: String in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


## Ask the owner of `code` to be friends. A wrong code counts against the caller's limits like a right one (its
## refusal is returned, not raised, so the try stays in the log). When they asked first, this accepts. When they
## blocked the caller, it answers as if it had worked.
func request(id: String, secret: String, code: String, now: float) -> Dictionary:
	return _tx(_do_request.bind(id, secret, code, now))


func _do_request(id: String, secret: String, code: String, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	var c: String = FriendsRules.clean_code(code)
	if c == "":
		return _err(ERR_BAD_CODE)
	if c == str(me["code"]):
		return _err(ERR_SELF)
	if _count(id, "", "request", now, 60.0) >= _l("requests_per_min"):
		return _err(ERR_RATE)
	if _count(id, "", "request", now, DAY_S) >= _l("requests_per_day"):
		return _err(ERR_RATE_DAY)
	_note(id, "", "request", now)
	# the try is in the log: from here on a refusal is returned, never raised
	if not by_code.has(c):
		return _refused(ERR_NO_CODE)
	var them: String = by_code[c]
	if blocks.has("%s|%s" % [id, them]):
		return _refused(ERR_YOU_BLOCKED)
	var l: Dictionary = _link(id, them)
	if not l.is_empty():
		if bool(l["accepted"]):
			return _ok({"state": "friends", "code": c, "name": players[them]["name"]})
		if str(l["requester"]) == id:
			return _ok({"state": "pending", "code": c, "name": players[them]["name"]})
		return _accept(id, them, now, true)   # they asked first: this is the yes
	if _friends_of(id).size() >= _l("friends_max"):
		return _refused(ERR_FRIENDS_FULL)
	if _pending_out(id) >= _l("pending_out_max"):
		return _refused(ERR_PENDING_FULL)
	var hidden: bool = blocks.has("%s|%s" % [them, id])
	if not hidden and _pending_in(them).size() >= _l("pending_in_max"):
		return _refused(ERR_THEIR_REQUESTS_FULL)
	links[_key(id, them)] = {"lo": mini_s(id, them), "hi": maxi_s(id, them), "requester": id, "accepted": false, "at": now}
	return _ok({"state": "pending", "code": c, "name": players[them]["name"]})


static func mini_s(a: String, b: String) -> String:
	return a if a < b else b


static func maxi_s(a: String, b: String) -> String:
	return b if a < b else a


## `counted`: the call already wrote a try to the rate log (a request that turned out to be the yes), so a refusal
## is returned; from `accept` nothing was written and it is raised.
func _accept(id: String, them: String, now: float, counted: bool) -> Dictionary:
	if blocks.has("%s|%s" % [id, them]):
		return _refused(ERR_NO_REQUEST) if counted else _err(ERR_NO_REQUEST)
	if _friends_of(id).size() >= _l("friends_max"):
		return _refused(ERR_FRIENDS_FULL) if counted else _err(ERR_FRIENDS_FULL)
	if _friends_of(them).size() >= _l("friends_max"):
		return _refused(ERR_THEIR_FRIENDS_FULL) if counted else _err(ERR_THEIR_FRIENDS_FULL)
	var l: Dictionary = links[_key(id, them)]
	l["accepted"] = true
	l["at"] = now
	return _ok({"state": "friends", "code": players[them]["code"], "name": players[them]["name"]})


## Say yes to the request of the owner of `code`.
func accept(id: String, secret: String, code: String, now: float) -> Dictionary:
	return _tx(_do_accept.bind(id, secret, code, now))


func _do_accept(id: String, secret: String, code: String, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	var them: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	var l: Dictionary = _link(id, them) if them != "" else {}
	if l.is_empty() or bool(l["accepted"]) or str(l["requester"]) != them:
		return _err(ERR_NO_REQUEST)
	return _accept(id, them, now, false)


## Decline a request, cancel one of your own, or remove a friend: whatever there is between the two goes (and any
## invite). Never fails for a code that is nobody's: it answers the same, so it tells nothing.
func remove(id: String, secret: String, code: String) -> Dictionary:
	return _tx(_do_remove.bind(id, secret, code))


func _do_remove(id: String, secret: String, code: String) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	var them: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	if them != "":
		links.erase(_key(id, them))
		invites.erase("%s|%s" % [id, them])
		invites.erase("%s|%s" % [them, id])
	return _ok({"state": "none"})


## Block (on) or unblock the owner of `code`. Blocking ends a friendship and removes the caller's own request; the
## other side is not told: a request of theirs stays "pending" for them and is never shown here. Unblocking removes
## such a hidden request, so nothing old surfaces. Looking a code up counts against the add-by-code limits.
func block(id: String, secret: String, code: String, on: bool, now: float) -> Dictionary:
	return _tx(_do_block.bind(id, secret, code, on, now))


func _do_block(id: String, secret: String, code: String, on: bool, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	var c: String = FriendsRules.clean_code(code)
	if c == "":
		return _err(ERR_BAD_CODE)
	if c == str(me["code"]):
		return _err(ERR_SELF)
	if _count(id, "", "request", now, 60.0) >= _l("requests_per_min"):
		return _err(ERR_RATE)
	if _count(id, "", "request", now, DAY_S) >= _l("requests_per_day"):
		return _err(ERR_RATE_DAY)
	_note(id, "", "request", now)
	# the try is in the log: from here on a refusal is returned, never raised
	if not by_code.has(c):
		return _refused(ERR_NO_CODE)
	var them: String = by_code[c]
	var bk: String = "%s|%s" % [id, them]
	var l: Dictionary = _link(id, them)
	if on:
		if not blocks.has(bk):
			var mine: int = 0
			for k: String in blocks.keys():
				if k.begins_with(id + "|"):
					mine += 1
			if mine >= _l("blocks_max"):
				return _refused(ERR_BLOCKS_FULL)
			blocks[bk] = now
		if not l.is_empty() and (bool(l["accepted"]) or str(l["requester"]) == id):
			links.erase(_key(id, them))
		invites.erase("%s|%s" % [id, them])
		invites.erase("%s|%s" % [them, id])
		return _ok({"state": "blocked"})
	blocks.erase(bk)
	if not l.is_empty() and not bool(l["accepted"]) and str(l["requester"]) == them:
		links.erase(_key(id, them))
	return _ok({"state": "none"})


## Invite a friend to an open lobby. One live invite per pair (a new one replaces the old).
func invite(id: String, secret: String, code: String, lobby: String, now: float) -> Dictionary:
	return _tx(_do_invite.bind(id, secret, code, lobby, now))


func _do_invite(id: String, secret: String, code: String, lobby: String, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	if _count(id, "", "invite", now, 60.0) >= _l("invites_per_min"):
		return _err(ERR_RATE)
	_note(id, "", "invite", now)
	# the try is in the log: from here on a refusal is returned, never raised (a failed invite costs what a sent one does)
	var lb: String = FriendsRules.clean_lobby(lobby.to_upper())
	if not _lobby_open(lb, now, false):
		return _refused(ERR_NO_LOBBY)
	var them: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	if them == "" or not bool(_link(id, them).get("accepted", false)):
		return _refused(ERR_NOT_FRIENDS)
	invites["%s|%s" % [id, them]] = {"from": id, "to": them, "lobby": lb, "at": now}
	return _ok({"state": "invited"})


## Dismiss an invite from the owner of `code`, or take back one sent to them.
func invite_clear(id: String, secret: String, code: String) -> Dictionary:
	return _tx(_do_invite_clear.bind(id, secret, code))


func _do_invite_clear(id: String, secret: String, code: String) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	var them: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	if them != "":
		invites.erase("%s|%s" % [id, them])
		invites.erase("%s|%s" % [them, id])
	return _ok({"state": "none"})


## An export was made: the hash of its one-use ticket ("" takes it back). Good for move_ttl_days.
func move_arm(id: String, secret: String, token_hash: String, now: float) -> Dictionary:
	return _tx(_do_move_arm.bind(id, secret, token_hash, now))


func _do_move_arm(id: String, secret: String, token_hash: String, now: float) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	if token_hash != "" and not _is_hex64(token_hash):
		return _err(ERR_MOVE_REFUSED)
	me["move_hash"] = token_hash
	me["move_until"] = now + _l("move_ttl_days") * DAY_S if token_hash != "" else 0.0
	return _ok({"state": "armed" if token_hash != "" else "none"})


## 64 lower-case hex characters (a SHA-256 as text), the SQL's '^[0-9a-f]{64}$'.
static func _is_hex64(s: String) -> bool:
	if s.length() != 64:
		return false
	for ch: String in s:
		if not ((ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "f")):
			return false
	return true


## An import on another PC: the export's ticket plus a NEW secret. The player's secret becomes the new one (the old
## PC's stops working) and the ticket is spent.
func move_claim(code: String, token: String, new_secret: String, now: float, ip: String = "") -> Dictionary:
	return _tx(_do_move_claim.bind(code, token, new_secret, now, ip_key(ip)))


func _do_move_claim(code: String, token: String, new_secret: String, now: float, ip: String) -> Dictionary:
	if not FriendsRules.is_secret(new_secret) or not FriendsRules.is_secret(token):
		return _err(ERR_MOVE_REFUSED)
	var h: String = FriendsRules.hash_secret(new_secret)
	# 0005: the same claim again (the first one's answer was lost): this secret already opens this code. Not a try.
	var again: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	if claim_again_ok and again != "" and str((players[again] as Dictionary)["hash"]) == h:
		return _ok({"id": again, "code": players[again]["code"]})
	if ip != "" and _count("", ip, "claim", now, 3600.0, true) >= _l("claims_per_ip_hour"):
		return _err(ERR_RATE)
	var all_min: int = 0
	for e: Array in _log:
		if str(e[2]) == "claim" and now - float(e[3]) < 60.0:
			all_min += 1
	if all_min >= _l("claims_per_min_all"):
		return _err(ERR_RATE)
	_note("", ip, "claim", now)
	# the try is in the log: from here on a refusal is returned, never raised
	var id: String = str(by_code.get(FriendsRules.clean_code(code), ""))
	if id == "":
		return _refused(ERR_MOVE_REFUSED)
	var p: Dictionary = players[id]
	if str(p["move_hash"]) == "" or str(p["move_hash"]) != FriendsRules.hash_secret(token) or now > float(p["move_until"]):
		return _refused(ERR_MOVE_REFUSED)
	for q: Dictionary in players.values():
		if str(q["hash"]) == h:
			return _refused(ERR_MOVE_REFUSED)
	p["hash"] = h
	p["move_hash"] = ""
	p["move_until"] = 0.0
	return _ok({"id": id, "code": p["code"]})


## Remove the caller and everything attached to it.
func forget(id: String, secret: String) -> Dictionary:
	return _tx(_do_forget.bind(id, secret))


func _do_forget(id: String, secret: String) -> Dictionary:
	var me: Dictionary = _auth(id, secret)
	if me.has("_error"):
		return _err(str(me["_error"]))
	_drop(id)
	return _ok({"state": "gone"})


func _drop(id: String) -> void:
	by_code.erase(str((players[id] as Dictionary)["code"]))
	players.erase(id)
	for store: Dictionary in [links, blocks, invites]:
		for k: String in store.keys():
			if k.get_slice("|", 0) == id or k.get_slice("|", 1) == id:
				store.erase(k)


## What has lapsed goes: players not heard from for player_ttl_days (idle_ttl_days when nothing is attached to
## them), requests nobody answered for request_ttl_days, old invites, the rate log past a day. Returns the players removed.
func sweep(now: float) -> int:
	var n: int = 0
	for id: String in players.keys():
		var p: Dictionary = players[id]
		var age: float = now - float(p["seen_at"])
		var attached: bool = false
		for store: Dictionary in [links, blocks]:
			for k: String in store.keys():
				if k.get_slice("|", 0) == id or k.get_slice("|", 1) == id:
					attached = true
		if age > _l("player_ttl_days") * DAY_S or (not attached and age > _l("idle_ttl_days") * DAY_S):
			_drop(id)
			n += 1
	for k2: String in links.keys():
		var l: Dictionary = links[k2]
		if not bool(l["accepted"]) and now - float(l["at"]) > _l("request_ttl_days") * DAY_S:
			links.erase(k2)
	for k3: String in invites.keys():
		if now - float((invites[k3] as Dictionary)["at"]) > float(_l("invite_ttl_s")):
			invites.erase(k3)
	_log = _log.filter(func(e: Array) -> bool: return now - float(e[3]) < DAY_S + 3600.0)
	return n
