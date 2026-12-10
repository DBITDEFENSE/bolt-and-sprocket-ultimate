class_name FriendsRules
extends RefCounted
## UPDATE 30 (T-398): the friends list's rules as pure functions (numbers in data/gravelight/friends.json), so the unit
## tests check them without a network: friend codes, what the profile keeps (and what an export may carry), the
## cleaning of everything that arrives from the service before it is shown, the presence line, the order of the list
## and the plain sentence for every refusal. FriendsService holds the state; MenuFriends only shows what these return.
##
## Trust: every row that comes back from the service was written by another player's game. Names go through the name
## filter, cards through PlayerIdentity.sanitize (ids only), numbers are clamped, a map id must be one of ours.

const PATH: String = "res://data/gravelight/friends.json"
const STATUSES: PackedStringArray = ["menu", "lobby", "match"]
const OFFLINE: String = "offline"
## What the profile keeps of the list for offline display.
const CACHE_LISTS: PackedStringArray = ["friends", "incoming", "outgoing", "blocked"]

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = GLData.load_json(PATH)
	return _cfg


static func limits() -> Dictionary:
	return cfg().get("limits", {}) as Dictionary


static func limit(key: String, fallback: int = 0) -> int:
	return int(limits().get(key, fallback))


static func beat_cfg() -> Dictionary:
	return cfg().get("heartbeat", {}) as Dictionary


static func ui_cfg() -> Dictionary:
	return cfg().get("ui", {}) as Dictionary


# ================================================================== friend codes

static func alphabet() -> String:
	return str((cfg().get("code", {}) as Dictionary).get("alphabet", "BCDFGHJKMNPQRSTVWXYZ34679"))


static func code_len() -> int:
	return int((cfg().get("code", {}) as Dictionary).get("length", 9))


static func make_code(rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a: String = alphabet()
	var out: String = ""
	for i: int in code_len():
		out += a[rng.randi_range(0, a.length() - 1)]
	return out


## What a player typed, as far as it is a code: upper case, only the code's own characters, cut at its length
## ("dfg-hjk mnp" -> "DFGHJKMNP"). The field shows this while typing.
static func normalize_code(text: String) -> String:
	var a: String = alphabet()
	var out: String = ""
	for ch: String in text.to_upper():
		if a.contains(ch):
			out += ch
			if out.length() >= code_len():
				break
	return out


static func is_valid_code(code: String) -> bool:
	if code.length() != code_len():
		return false
	var a: String = alphabet()
	for ch: String in code:
		if not a.contains(ch):
			return false
	return true


## A code from anything (the identity's field, a service row): the code itself when it is exactly one, else "".
## Dashes and spaces are allowed around the groups; any other character makes it no code.
static func clean_code(v: Variant) -> String:
	if not (v is String or v is StringName):
		return ""
	var s: String = str(v).to_upper().replace("-", "").replace(" ", "")
	return s if is_valid_code(s) else ""


## "DFGHJKMNP" -> "DFG-HJK-MNP" (how a code is shown and copied).
static func format_code(code: String) -> String:
	var g: int = maxi(1, int((cfg().get("code", {}) as Dictionary).get("group", 3)))
	var parts: PackedStringArray = []
	var i: int = 0
	while i < code.length():
		parts.append(code.substr(i, g))
		i += g
	return "-".join(parts)


## A lobby's join code as it may be shown or joined ("" when it is not one).
static func clean_lobby(v: Variant) -> String:
	var s: String = str(v) if (v is String or v is StringName) else ""
	return s if MockLobbyBackend.is_valid_code(s) else ""


# ================================================================== the secret

## 32 random bytes as hex: the secret a profile proves itself with. Never shown, exported, logged or sent to a peer.
static func make_secret() -> String:
	return Crypto.new().generate_random_bytes(32).hex_encode()


## What the service stores of a secret (and how a move ticket is announced before it is used): its SHA-256.
static func hash_secret(s: String) -> String:
	return s.sha256_text()


static func is_secret(s: String) -> bool:
	return s.length() >= 32 and s.length() <= 128


# ================================================================== the profile (v5)

## The keys profile v5 adds (ProfileSave._migrate_to_5): `friends`.
##   id, code    who this profile is on the service ("" until its first online use)
##   secret      proves it (see make_secret); never leaves this PC except to the service, never in an export
##   move        only in an imported profile: the one-use ticket its export carried (FriendsService trades it for a
##               new secret, see export_view)
##   move_arm    the hash of the ticket of the last export, until the service has been told
##   move_secret only while an imported profile's ticket is being traded (T-404): the new secret, kept BEFORE the
##               call, so a claim whose answer was lost is tried again with the same one; never in an export
##   settings    online (off = no call at all), appear_offline, open_join ("Friends can join me without asking")
##   cache       the lists as last heard, for the page when the service cannot be reached
static func profile_defaults() -> Dictionary:
	return {"friends": {"id": "", "code": "", "secret": "", "move": "", "move_arm": "", "move_secret": "",
		"settings": {"online": true, "appear_offline": false, "open_join": true},
		"cache": {"friends": [], "incoming": [], "outgoing": [], "blocked": [], "at": 0}}}


## The profile's `friends` block with every key present and of the right kind (fills in place; a damaged or missing
## block becomes the default). Every reader goes through this, so it is right whatever migration ran.
static func ensure(profile: Dictionary) -> Dictionary:
	var def: Dictionary = profile_defaults()["friends"]
	if not (profile.get("friends", null) is Dictionary):
		profile["friends"] = def
		return def
	var f: Dictionary = profile["friends"]
	for k: String in ["id", "code", "secret", "move", "move_arm", "move_secret"]:
		if not (f.get(k, null) is String):
			f[k] = ""
	f["code"] = clean_code(f["code"])
	for k2: String in ["settings", "cache"]:
		if not (f.get(k2, null) is Dictionary):
			f[k2] = def[k2]
		else:
			for sk: Variant in (def[k2] as Dictionary).keys():
				var want: Variant = def[k2][sk]
				var have: Variant = (f[k2] as Dictionary).get(sk, null)
				if (want is bool and not (have is bool)) or (want is Array and not (have is Array)) or (want is int and not (have is int or have is float)):
					f[k2][sk] = want
	return f


## The profile as an export file may carry it: a deep copy WITHOUT the secret and without the cached list (other
## people's names). When this profile has a friend code, the copy carries `move`, a fresh one-use ticket, and the live
## profile notes the ticket's hash in `move_arm`: the service is told at the next heartbeat, and for move_ttl_days an
## import of that file can take the friends list over with a NEW secret (the old PC's secret stops working then).
## So an export never holds anything that opens the account by itself for longer than that, or twice.
static func export_view(profile: Dictionary) -> Dictionary:
	var live: Dictionary = ensure(profile)
	var out: Dictionary = profile.duplicate(true)
	var f: Dictionary = out["friends"]
	f["secret"] = ""
	f["move_arm"] = ""
	f["move"] = ""
	f["move_secret"] = ""
	f["cache"] = (profile_defaults()["friends"] as Dictionary)["cache"]
	if str(live["id"]) != "" and str(live["secret"]) != "":
		var ticket: String = make_secret()
		f["move"] = ticket
		live["move_arm"] = hash_secret(ticket)
	return out


## ProfileSave.import_profile: an import of this PC's own export (the same id) keeps this PC's secret, so nothing
## has to move. `incoming` is changed in place.
static func keep_own_secret(current: Dictionary, incoming: Dictionary) -> void:
	var cur: Dictionary = ensure(current)
	var inc: Dictionary = ensure(incoming)
	inc["move_secret"] = ""   # (T-404: an export never holds one; a file that does was not made by the game)
	if str(cur["id"]) != "" and str(cur["id"]) == str(inc["id"]) and str(cur["secret"]) != "" and str(inc["secret"]) == "":
		inc["secret"] = cur["secret"]
		inc["move"] = ""
		inc["move_arm"] = cur["move_arm"]


## The friend code the squad may see (PlayerIdentity "friend_code"): this profile's, once it has one and while online
## features are on; else "".
static func shared_code(profile: Dictionary) -> String:
	if not (profile.get("friends", null) is Dictionary):
		return ""
	var f: Dictionary = profile["friends"]
	var st: Variant = f.get("settings", {})
	if st is Dictionary and not bool((st as Dictionary).get("online", true)):
		return ""
	return clean_code(f.get("code", ""))


# ================================================================== cleaning what the service sends

## One person row (a friend, a request, a blocked player): {code, name, card}. {} when the code is not one.
static func clean_person(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var code: String = clean_code((raw as Dictionary).get("code", ""))
	if code == "":
		return {}
	var card: Dictionary = PlayerIdentity.sanitize((raw as Dictionary).get("card", {}))
	if card.is_empty():
		card = PlayerIdentity.default_identity()
	var nm: Variant = (raw as Dictionary).get("name", "")
	return {"code": code, "name": PlayerIdentity.clean_name(str(nm) if nm is String else ""), "card": card}


## A list of person rows: clean, each code once, at most `cap`.
static func clean_people(raw: Variant, cap: int) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	if raw is Array:
		for v: Variant in raw:
			var p: Dictionary = clean_person(v)
			if p.is_empty() or seen.has(p["code"]):
				continue
			seen[p["code"]] = true
			out.append(p)
			if out.size() >= cap:
				break
	return out


## One presence row: {code, status, map, round, players, slots, lobby}. {} when the code is not one.
static func clean_presence(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var d: Dictionary = raw
	var code: String = clean_code(d.get("code", ""))
	if code == "":
		return {}
	var st: String = str(d.get("status", "menu"))
	var map_id: String = str(d.get("map", "")) if d.get("map", "") is String else ""
	return {"code": code, "status": st if STATUSES.has(st) else "menu",
		"map": map_id if LobbyService.map_scene(map_id) != "" else "",
		"round": clampi(_int(d.get("round", 0)), 0, 9999), "players": clampi(_int(d.get("players", 0)), 0, 4),
		"slots": clampi(_int(d.get("slots", 0)), 0, 4), "lobby": clean_lobby(d.get("lobby", ""))}


## One invite: {code, name, card, lobby, map}. {} when the sender's code or the lobby's is not one.
static func clean_invite(raw: Variant) -> Dictionary:
	var p: Dictionary = clean_person(raw)
	if p.is_empty():
		return {}
	var lobby: String = clean_lobby((raw as Dictionary).get("lobby", ""))
	if lobby == "":
		return {}
	var map_id: String = str((raw as Dictionary).get("map", "")) if (raw as Dictionary).get("map", "") is String else ""
	p["lobby"] = lobby
	p["map"] = map_id if LobbyService.map_scene(map_id) != "" else ""
	return p


static func _int(v: Variant) -> int:
	return int(v) if (v is int or v is float) else 0


# ================================================================== what the page shows

## Whether a presence row can be joined with one press: in a lobby, with its code, with room.
static func joinable(p: Dictionary) -> bool:
	return str(p.get("status", "")) == "lobby" and str(p.get("lobby", "")) != "" \
		and (int(p.get("slots", 0)) <= 0 or int(p.get("players", 0)) < int(p.get("slots", 0)))


## The line under a friend's name. {} or no row = offline.
static func presence_text(p: Dictionary) -> String:
	if p.is_empty():
		return "Offline"
	var map_name: String = LobbyService.map_name(str(p.get("map", ""))) if str(p.get("map", "")) != "" else ""
	match str(p.get("status", "")):
		"lobby":
			var parts: PackedStringArray = ["In a lobby"]
			if map_name != "":
				parts.append(map_name)
			if int(p.get("slots", 0)) > 0:
				parts.append("%d of %d" % [int(p.get("players", 0)), int(p.get("slots", 0))])
			if joinable(p):
				parts.append("you can join")
			elif int(p.get("slots", 0)) > 0 and int(p.get("players", 0)) >= int(p.get("slots", 0)):
				parts.append("full")
			else:
				parts.append("ask for an invite")
			return "  ·  ".join(parts)
		"match":
			var parts2: PackedStringArray = ["In a match"]
			if map_name != "":
				parts2.append(map_name)
			if int(p.get("round", 0)) > 0:
				parts2.append("round %d" % int(p.get("round", 0)))
			return "  ·  ".join(parts2)
	return "In the menus"


## The friends in the order the page shows them: online first, then by name (any case), then by code.
## presence: code -> presence row (absent = offline).
static func sorted_friends(friends: Array, presence: Dictionary) -> Array:
	var out: Array = friends.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa: bool = presence.has(a.get("code", ""))
		var ob: bool = presence.has(b.get("code", ""))
		if oa != ob:
			return oa
		var na: String = str(a.get("name", "")).to_lower()
		var nb: String = str(b.get("name", "")).to_lower()
		if na != nb:
			return na < nb
		return str(a.get("code", "")) < str(b.get("code", "")))
	return out


## "3 friends online", "1 friend online", "No friends online".
static func online_line(n: int) -> String:
	if n <= 0:
		return "No friends online"
	return "%d friend%s online" % [n, "" if n == 1 else "s"]


## A plain sentence for a refusal (the service's short keys; FriendsService adds "network", "not_applied", "off").
static func friendly(e: String) -> String:
	match e:
		"network":
			return "Couldn't reach the friends service. Check your connection; this is the list as last known."
		"not_configured", "not_applied":
			return "The friends service isn't switched on for this build yet. Your friend code will appear here when it is."
		"off":
			return "Online features are off, so nothing is sent or fetched. Switch them on below to use friends."
		"bad_secret":
			return "This profile's friends list was moved to another PC (its export was imported there)."
		"no_player":
			return "Your friend code was not used for a long time and has expired."
		"rate_limited":
			return "Too many tries in a minute. Wait a moment and try again."
		"rate_limited_day":
			return "That's the limit of friend requests for today (%d). Try again tomorrow." % limit("requests_per_day", 40)
		"slow_down":
			return "One moment."
		"server_full":
			return "The friends service is full right now. Try again later."
		"bad_code":
			return "A friend code is %d letters and digits, like %s." % [code_len(), format_code("DFGHJKMNP")]
		"self":
			return "That's your own code."
		"no_such_code":
			return "No player has that code. Check it and try again."
		"you_blocked":
			return "You blocked that player. Unblock them first."
		"friends_full":
			return "Your friends list is full (%d)." % limit("friends_max", 100)
		"pending_full":
			return "You have %d requests waiting for an answer. Cancel one, or wait." % limit("pending_out_max", 20)
		"their_requests_full":
			return "That player has too many requests waiting. Try again later."
		"their_friends_full":
			return "That player's friends list is full."
		"no_request":
			return "That request is gone (it was cancelled, or it expired)."
		"blocks_full":
			return "Your block list is full (%d)." % limit("blocks_max", 100)
		"no_lobby":
			return "You need to be in an open lobby to invite someone."
		"not_friends":
			return "You can only invite a friend."
		"move_refused":
			return "The friends list couldn't be moved here: the export is older than %d days, was already used, or the old PC has not been online since it was made." % limit("move_ttl_days", 7)
	return "The friends service said no (%s)." % e
