extends GutTest
## UPDATE 30 (T-398): friends. Friend codes; the service's rules on the mock (the same rules as
## supabase/migrations/0004_friends.sql): requests need a yes, decline / cancel / remove, the silent block, presence
## only between friends, invites that lapse with their lobby, every limit and the sentence it gives, the sweep, the
## move ticket; the SQL file against the data and the client (limits, grants, argument names, error keys); what the
## game shows of what arrives (the sanitizer); the secret (never in the identity, an export or a log); profile v4 to
## v5; and the hub (FriendsService) with two and three clients: dormant until used, online off = no call, presence
## follows lobby and match, appear offline, the cache when the service is away, a moved list. Nothing here leaves
## the process.

const T0: float = 1_800_000_000.0
const SQL: String = "res://supabase/migrations/0004_friends.sql"
## T-404: the follow-up (0004 stays as applied); the checks below read the NEWEST definition of each function.
const SQL5: String = "res://supabase/migrations/0005_friends_limits.sql"
const SQL_FILES: PackedStringArray = [SQL, SQL5]
const V3: String = "res://gravelight/tests/fixtures/profile_v3.json"
const QA_DIR: String = "user://_qa_friends_test/"
const CLIENT_FILES: PackedStringArray = ["res://gravelight/net/friends_service.gd", "res://gravelight/net/friends_rules.gd",
	"res://gravelight/net/supabase_friends_backend.gd", "res://gravelight/net/mock_friends_service.gd",
	"res://gravelight/net/mock_friends_backend.gd", "res://gravelight/ui/menu_friends.gd", "res://gravelight/ui/friends_strip.gd",
	"res://gravelight/ui/invite_toast.gd", "res://gravelight/ui/friends_invite_list.gd", "res://gravelight/ui/friend_row.gd"]

var _saved_profile: Dictionary = {}
var _saved_path: String = ""
var _saved_kind: String = ""
var _saved_offset: float = 0.0
var _saved_lobby_table: MockLobbyBackend = null


func before_each() -> void:
	_saved_profile = ProfileSave.profile
	_saved_path = ProfileSave.path
	_saved_kind = Lobbies.backend_kind
	_saved_offset = MockLobbyService.time_offset
	_saved_lobby_table = MockLobbyService.shared
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(QA_DIR))
	ProfileSave.path = QA_DIR + "profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	MockLobbyService.shared = MockLobbyBackend.new()
	MockFriendsService.reset()
	if Lobbies.backend_kind != "mock" or Lobbies.mock_port != 0:
		Lobbies.use_mock(0)


func after_each() -> void:
	ProfileSave.profile = _saved_profile
	ProfileSave.path = _saved_path
	MockLobbyService.time_offset = _saved_offset
	MockLobbyService.shared = _saved_lobby_table
	MockFriendsService.shared = null
	GameState.phase = GameState.Phase.MENU
	if _saved_kind == "supabase" and Lobbies.backend_kind != "supabase":
		Lobbies.use_supabase()
	for f: String in DirAccess.get_files_at(QA_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QA_DIR + f))


# ---------------------------------------------------------------- helpers

func _backend() -> MockFriendsBackend:
	var b: MockFriendsBackend = MockFriendsBackend.new(MockLobbyBackend.new())
	b.rng.seed = 30
	return b


func _secret(n: int) -> String:
	return ("%02d" % n).repeat(32)


## Registers player n: {id, code, secret}.
func _reg(b: MockFriendsBackend, n: int, now: float = T0, ip: String = "") -> Dictionary:
	var r: Dictionary = b.register(_secret(n), "Player%d" % n, {"rank": n}, now, ip)
	assert_true(bool(r["ok"]), "register %d: %s" % [n, r["error"]])
	return {"id": r["result"]["id"], "code": r["result"]["code"], "secret": _secret(n)}


func _beat(b: MockFriendsBackend, p: Dictionary, now: float, state: Dictionary = {}, have: String = "") -> Dictionary:
	var r: Dictionary = b.beat(p["id"], p["secret"], state, have, now)
	assert_true(bool(r["ok"]), "beat: %s" % r["error"])
	return r["result"] if r["result"] is Dictionary else {}


func _codes(list: Variant) -> Array:
	var out: Array = []
	if list is Array:
		for v: Variant in list:
			out.append(str((v as Dictionary)["code"]))
	return out


func _befriend(b: MockFriendsBackend, a: Dictionary, c: Dictionary, now: float) -> void:
	assert_true(bool(b.request(a["id"], a["secret"], c["code"], now)["ok"]))
	assert_true(bool(b.accept(c["id"], c["secret"], a["code"], now)["ok"]))


func _open_lobby(b: MockFriendsBackend, code: String, now: float, players: int = 1, max_players: int = 4) -> void:
	var list: Array = []
	for i: int in players:
		list.append({"name": "P%d" % i, "character": "dutch", "ready": true, "pid": i + 1})
	b.lobbies.rows[code] = {"code": code, "map_id": "map00_crossroads", "is_public": false, "host_name": "Hosty", "players": list,
		"fill_bots": false, "status": "open", "max_players": max_players, "created_at": now, "heartbeat_at": now}


# ---------------------------------------------------------------- friend codes

func test_codes_use_the_alphabet_and_length() -> void:
	var a: String = FriendsRules.alphabet()
	assert_eq(a.length(), 25)
	for bad: String in ["A", "E", "I", "O", "U", "L", "0", "1", "2", "5", "8"]:
		assert_false(a.contains(bad), "no %s in the alphabet (a vowel or a look-alike)" % bad)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 300:
		var c: String = FriendsRules.make_code(rng)
		assert_eq(c.length(), 9)
		assert_true(FriendsRules.is_valid_code(c), c)
	assert_eq(FriendsRules.format_code("DFGHJKMNP"), "DFG-HJK-MNP")


func test_codes_no_collisions_in_100000() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var seen: Dictionary = {}
	for i: int in 100000:
		seen[FriendsRules.make_code(rng)] = true
	assert_eq(seen.size(), 100000, "25^9 = 3.8e12 codes: 100,000 draws do not collide")


func test_register_never_hands_out_a_code_twice() -> void:
	var b: MockFriendsBackend = _backend()
	b.lim["registers_per_min_all"] = 100000
	var seen: Dictionary = {}
	for n: int in 400:
		var r: Dictionary = b.register("%064d" % n, "P", {}, T0)
		seen[r["result"]["code"]] = true
	assert_eq(seen.size(), 400)
	assert_eq(b.by_code.size(), 400)


func test_typed_codes_are_normalized() -> void:
	assert_eq(FriendsRules.normalize_code("dfg-hjk mnp"), "DFGHJKMNP")
	assert_eq(FriendsRules.normalize_code("dfg-hjk-mnp-xyz"), "DFGHJKMNP", "cut at the code's length")
	assert_eq(FriendsRules.clean_code("dfg-hjk-mnp"), "DFGHJKMNP")
	assert_eq(FriendsRules.clean_code("DFGHJKMN"), "", "too short is no code")
	assert_eq(FriendsRules.clean_code("DFGHJKMNPQ"), "", "too long is no code")
	assert_eq(FriendsRules.clean_code("DFGHJKMNA"), "", "a letter outside the alphabet is no code")
	assert_eq(FriendsRules.clean_code(12345), "")
	assert_eq(FriendsRules.clean_code(null), "")


# ---------------------------------------------------------------- the service's rules (the mock = the SQL)

func test_register_keeps_only_the_hash_and_is_idempotent() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	assert_true(FriendsRules.is_valid_code(a["code"]))
	assert_false(JSON.stringify(b.players).contains(a["secret"]), "the table never holds the secret")
	assert_eq(str(b.players[a["id"]]["hash"]), FriendsRules.hash_secret(a["secret"]))
	var again: Dictionary = b.register(a["secret"], "Other", {}, T0 + 5.0)
	assert_eq(again["result"], {"id": a["id"], "code": a["code"]}, "the same secret is the same player")
	assert_eq(b.players.size(), 1)
	assert_eq(b.register("short", "x", {}, T0)["error"], "bad_secret")


func test_every_function_checks_the_secret() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	for fn: String in MockFriendsBackend.FUNCTIONS:
		if fn == "register" or fn == "move_claim":
			continue
		var args: Dictionary = {"id": a["id"], "secret": _secret(9), "code": c["code"], "state": {}, "have": "", "on": true,
			"lobby": "KXMRTA", "token_hash": ""}
		assert_eq(b.call_fn(fn, args, T0)["error"], "bad_secret", "%s with a wrong secret" % fn)
		args["secret"] = c["secret"]
		assert_eq(b.call_fn(fn, args, T0)["error"], "bad_secret", "%s with another player's secret" % fn)
		args["id"] = "00000000000000000000000000000000"
		assert_eq(b.call_fn(fn, args, T0)["error"], "no_player", "%s for an id nobody has" % fn)
	assert_eq(b.links.size() + b.blocks.size() + b.invites.size(), 0, "nothing was written")
	assert_true(b.players.has(a["id"]), "forget with a wrong secret removed nobody")


func test_a_request_needs_a_yes() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	var r: Dictionary = b.request(a["id"], a["secret"], c["code"], T0)
	assert_eq(str(r["result"]["state"]), "pending")
	assert_eq(str(r["result"]["name"]), "Player2")
	var va: Dictionary = _beat(b, a, T0 + 2.0)
	var vc: Dictionary = _beat(b, c, T0 + 2.0)
	assert_eq(_codes(va["people"]["outgoing"]), [c["code"]])
	assert_eq(_codes(va["people"]["friends"]), [], "no friendship before the yes")
	assert_eq(_codes(vc["people"]["incoming"]), [a["code"]])
	assert_eq(va["presence"], [], "a pending request shows no presence")
	assert_eq(vc["presence"], [])
	assert_eq(b.accept(a["id"], a["secret"], c["code"], T0 + 3.0)["error"], "no_request", "the asker cannot accept for the other")
	assert_eq(str(b.accept(c["id"], c["secret"], a["code"], T0 + 3.0)["result"]["state"]), "friends")
	va = _beat(b, a, T0 + 5.0)
	vc = _beat(b, c, T0 + 5.0)
	assert_eq(_codes(va["people"]["friends"]), [c["code"]])
	assert_eq(_codes(vc["people"]["friends"]), [a["code"]])
	assert_eq(_codes(va["people"]["outgoing"]), [])
	assert_eq(_codes(vc["presence"]), [a["code"]], "friends see each other online")


func test_asking_each_other_is_a_yes() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	b.request(a["id"], a["secret"], c["code"], T0)
	assert_eq(str(b.request(c["id"], c["secret"], a["code"], T0)["result"]["state"]), "friends")
	assert_eq(str(b.request(a["id"], a["secret"], c["code"], T0)["result"]["state"]), "friends", "asking a friend again changes nothing")
	assert_eq(b.links.size(), 1)


func test_decline_cancel_and_remove() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	b.request(a["id"], a["secret"], c["code"], T0)
	b.remove(c["id"], c["secret"], a["code"])   # decline
	assert_eq(b.links.size(), 0)
	b.request(a["id"], a["secret"], c["code"], T0)
	b.remove(a["id"], a["secret"], c["code"])   # cancel
	assert_eq(b.links.size(), 0)
	_befriend(b, a, c, T0)
	b.remove(c["id"], c["secret"], a["code"])   # remove a friend
	assert_eq(_codes(_beat(b, a, T0 + 2.0)["people"]["friends"]), [])
	assert_eq(str(b.remove(a["id"], a["secret"], "DFGHJKMNP")["result"]["state"]), "none", "a code nobody has answers the same")


func test_three_players_only_friends_see_each_other() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	var d: Dictionary = _reg(b, 3)
	_befriend(b, a, c, T0)
	b.request(d["id"], d["secret"], a["code"], T0)
	b.remove(a["id"], a["secret"], d["code"])        # A declines D
	_befriend(b, d, c, T0)                             # C and D are friends
	var st: Dictionary = {"status": "match", "map": "map00_crossroads", "round": 7, "players": 1}
	_beat(b, a, T0 + 2.0, st)
	var vc: Dictionary = _beat(b, c, T0 + 2.0)
	var vd: Dictionary = _beat(b, d, T0 + 2.0)
	assert_eq(_codes(vc["people"]["friends"]).size(), 2)
	assert_true(_codes(vc["presence"]).has(a["code"]), "C sees A")
	assert_false(_codes(vd["presence"]).has(a["code"]), "D knows A's code and sees nothing of A")
	assert_false(JSON.stringify(vd).contains(a["code"]), "nothing about A reaches D at all")
	assert_true(_codes(vd["presence"]).has(c["code"]))


func test_a_block_is_silent() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	assert_eq(str(b.block(a["id"], a["secret"], c["code"], true, T0)["result"]["state"]), "blocked")
	var va: Dictionary = _beat(b, a, T0 + 2.0)
	assert_eq(_codes(va["people"]["friends"]), [], "blocking ends the friendship")
	assert_eq(_codes(va["people"]["blocked"]), [c["code"]])
	# the blocked player asks again: for them it looks like any request; the blocker never sees it
	var r: Dictionary = b.request(c["id"], c["secret"], a["code"], T0 + 3.0)
	assert_true(bool(r["ok"]))
	assert_eq(str(r["result"]["state"]), "pending", "they are not told")
	assert_eq(_codes(_beat(b, c, T0 + 5.0)["people"]["outgoing"]), [a["code"]], "it stays pending on their side")
	va = _beat(b, a, T0 + 5.0)
	assert_eq(_codes(va["people"]["incoming"]), [], "never shown to the blocker")
	assert_eq(b.accept(a["id"], a["secret"], c["code"], T0 + 6.0)["error"], "no_request")
	assert_eq(b.request(a["id"], a["secret"], c["code"], T0 + 6.0)["error"], "you_blocked")
	_open_lobby(b, "KXMRTA", T0 + 6.0)
	assert_eq(b.invite(c["id"], c["secret"], a["code"], "KXMRTA", T0 + 6.0)["error"], "not_friends", "no invites from a blocked player")
	# unblocking removes the hidden request, so nothing old surfaces
	b.block(a["id"], a["secret"], c["code"], false, T0 + 7.0)
	assert_eq(b.links.size(), 0)
	assert_eq(_codes(_beat(b, a, T0 + 9.0)["people"]["incoming"]), [])


func test_presence_follows_what_the_player_does() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	_open_lobby(b, "KXMRTA", T0, 2, 4)
	_beat(b, c, T0 + 2.0, {"status": "lobby", "map": "map00_crossroads", "players": 2, "slots": 4, "lobby": "KXMRTA", "next_s": 20})
	var p: Dictionary = (_beat(b, a, T0 + 2.0)["presence"] as Array)[0]
	assert_eq([p["status"], p["map"], p["players"], p["slots"], p["lobby"]], ["lobby", "map00_crossroads", 2, 4, "KXMRTA"])
	# the lobby fills up: the code is no longer handed out
	_open_lobby(b, "KXMRTA", T0 + 3.0, 4, 4)
	p = (_beat(b, a, T0 + 4.0)["presence"] as Array)[0]
	assert_eq(str(p["lobby"]), "", "a full lobby is not joinable")
	# the match starts
	(b.lobbies.rows["KXMRTA"] as Dictionary)["status"] = "playing"
	_beat(b, c, T0 + 6.0, {"status": "match", "map": "map00_crossroads", "round": 12, "players": 4, "slots": 4, "next_s": 60})
	p = (_beat(b, a, T0 + 6.0)["presence"] as Array)[0]
	assert_eq([p["status"], p["round"], p["lobby"]], ["match", 12, ""])
	# in a match the heartbeat is slow: still online after 100 s, offline after 60 * 2 + 15
	assert_eq((_beat(b, a, T0 + 106.0)["presence"] as Array).size(), 1)
	assert_eq((_beat(b, a, T0 + 6.0 + 136.0)["presence"] as Array).size(), 0, "not heard from: offline")
	# back in the menus the heartbeat is fast, so going away shows sooner
	_beat(b, c, T0 + 200.0, {"status": "menu", "next_s": 20})
	assert_eq((_beat(b, a, T0 + 240.0)["presence"] as Array).size(), 1)
	assert_eq((_beat(b, a, T0 + 260.0)["presence"] as Array).size(), 0)


func test_a_lobby_code_never_goes_out_without_a_live_open_lobby() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	_beat(b, c, T0 + 2.0, {"status": "lobby", "lobby": "ZZZZZZ", "players": 1, "slots": 4})
	assert_eq(str(((_beat(b, a, T0 + 2.0)["presence"] as Array)[0] as Dictionary)["lobby"]), "", "no such lobby")
	_open_lobby(b, "ZZZZZZ", T0 - 500.0)
	assert_eq(str(((_beat(b, a, T0 + 4.0)["presence"] as Array)[0] as Dictionary)["lobby"]), "", "an expired lobby")


func test_appear_offline_hides_presence_only() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	_beat(b, c, T0 + 2.0, {"status": "match", "hidden": true})
	var va: Dictionary = _beat(b, a, T0 + 2.0)
	assert_eq(va["presence"], [], "a hidden friend looks offline")
	assert_eq(_codes(va["people"]["friends"]), [c["code"]], "and stays on the list")
	assert_eq(_codes(_beat(b, c, T0 + 4.0, {"hidden": true})["presence"]), [a["code"]], "the hidden player still sees friends")
	_beat(b, c, T0 + 6.0, {"hidden": "true"})
	assert_eq((_beat(b, a, T0 + 6.0)["presence"] as Array).size(), 1, "only a real true hides")


func test_people_come_back_only_when_they_changed() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	var first: Dictionary = _beat(b, a, T0 + 2.0)
	assert_true(first["people"] is Dictionary)
	var second: Dictionary = _beat(b, a, T0 + 4.0, {}, str(first["rev"]))
	assert_eq(second["people"], null, "nothing changed: the heavy lists stay home")
	assert_eq(str(second["rev"]), str(first["rev"]))
	_beat(b, c, T0 + 6.0, {"name": "Renamed"})
	var third: Dictionary = _beat(b, a, T0 + 6.0, {}, str(first["rev"]))
	assert_eq(str(third["people"]["friends"][0]["name"]), "Renamed")


func test_an_invite_lapses_with_its_lobby() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	assert_eq(b.invite(a["id"], a["secret"], c["code"], "KXMRTA", T0)["error"], "no_lobby", "no such lobby")
	_open_lobby(b, "KXMRTA", T0)
	assert_eq(str(b.invite(a["id"], a["secret"], c["code"], "kxmrta", T0)["result"]["state"]), "invited")
	var inv: Array = _beat(b, c, T0 + 2.0)["invites"]
	assert_eq(inv.size(), 1)
	assert_eq([inv[0]["code"], inv[0]["lobby"], inv[0]["map"]], [a["code"], "KXMRTA", "map00_crossroads"])
	(b.lobbies.rows["KXMRTA"] as Dictionary)["heartbeat_at"] = T0 + 4.0
	assert_eq((_beat(b, c, T0 + 4.0)["invites"] as Array).size(), 1, "still there while the lobby is")
	b.lobbies.rows.erase("KXMRTA")   # the host closed it
	assert_eq((_beat(b, c, T0 + 6.0)["invites"] as Array).size(), 0, "gone with the lobby")
	assert_eq(b.invites.size(), 0)
	# a started match ends it too, and so does the time limit
	_open_lobby(b, "QWRTYP", T0 + 8.0)
	b.invite(a["id"], a["secret"], c["code"], "QWRTYP", T0 + 8.0)
	(b.lobbies.rows["QWRTYP"] as Dictionary)["status"] = "playing"
	assert_eq((_beat(b, c, T0 + 10.0)["invites"] as Array).size(), 0)
	_open_lobby(b, "QWRTYP", T0 + 700.0)
	b.invite(a["id"], a["secret"], c["code"], "QWRTYP", T0 + 12.0)
	(b.lobbies.rows["QWRTYP"] as Dictionary)["heartbeat_at"] = T0 + 700.0
	assert_eq((_beat(b, c, T0 + 700.0)["invites"] as Array).size(), 0, "older than invite_ttl_s")


func test_an_invite_needs_a_friend_and_can_be_dismissed() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	var d: Dictionary = _reg(b, 3)
	_open_lobby(b, "KXMRTA", T0)
	assert_eq(b.invite(a["id"], a["secret"], d["code"], "KXMRTA", T0)["error"], "not_friends")
	assert_eq(b.invite(a["id"], a["secret"], "DFGHJKMNP", "KXMRTA", T0)["error"], "not_friends", "the same answer for nobody's code")
	_befriend(b, a, c, T0)
	b.invite(a["id"], a["secret"], c["code"], "KXMRTA", T0)
	b.invite_clear(c["id"], c["secret"], a["code"])
	assert_eq((_beat(b, c, T0 + 2.0)["invites"] as Array).size(), 0)


func test_limits_refuse_and_say_why() -> void:
	var b: MockFriendsBackend = _backend()
	b.lim["registers_per_min_all"] = 1000
	var a: Dictionary = _reg(b, 1)
	# add-by-code tries: per minute, wrong codes included (this is what stops guessing codes)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in int(b.lim["requests_per_min"]):
		assert_eq(b.request(a["id"], a["secret"], FriendsRules.make_code(rng), T0)["error"], "no_such_code")
	assert_eq(b.request(a["id"], a["secret"], FriendsRules.make_code(rng), T0)["error"], "rate_limited")
	assert_eq(b.block(a["id"], a["secret"], FriendsRules.make_code(rng), true, T0)["error"], "rate_limited", "a block looks codes up too")
	# per day
	var t: float = T0
	var tries: int = int(b.lim["requests_per_min"])
	while tries < int(b.lim["requests_per_day"]):
		t += 61.0
		for i2: int in int(b.lim["requests_per_min"]):
			if tries < int(b.lim["requests_per_day"]):
				b.request(a["id"], a["secret"], FriendsRules.make_code(rng), t)
				tries += 1
	assert_eq(b.request(a["id"], a["secret"], FriendsRules.make_code(rng), t + 61.0)["error"], "rate_limited_day")
	assert_eq(b.request(a["id"], a["secret"], FriendsRules.make_code(rng), t + 86500.0)["error"], "no_such_code", "a day later it works again")
	# caps
	b.lim["requests_per_min"] = 100000
	b.lim["requests_per_day"] = 100000
	b.lim["pending_out_max"] = 2
	b.lim["pending_in_max"] = 2
	b.lim["friends_max"] = 2
	b.lim["blocks_max"] = 1
	var others: Array = []
	for n: int in range(2, 8):
		others.append(_reg(b, n))
	b.request(a["id"], a["secret"], others[0]["code"], T0)
	b.request(a["id"], a["secret"], others[1]["code"], T0)
	assert_eq(b.request(a["id"], a["secret"], others[2]["code"], T0)["error"], "pending_full")
	b.request(others[0]["id"], others[0]["secret"], others[5]["code"], T0)
	b.request(others[1]["id"], others[1]["secret"], others[5]["code"], T0)
	assert_eq(b.request(others[2]["id"], others[2]["secret"], others[5]["code"], T0)["error"], "their_requests_full")
	b.accept(others[0]["id"], others[0]["secret"], a["code"], T0)
	b.accept(others[1]["id"], others[1]["secret"], a["code"], T0)
	assert_eq(b.request(a["id"], a["secret"], others[2]["code"], T0)["error"], "friends_full")
	b.request(others[3]["id"], others[3]["secret"], a["code"], T0)
	assert_eq(b.accept(a["id"], a["secret"], others[3]["code"], T0)["error"], "friends_full")
	b.request(others[4]["id"], others[4]["secret"], others[0]["code"], T0)
	b.lim["friends_max"] = 1
	assert_eq(b.accept(others[0]["id"], others[0]["secret"], others[4]["code"], T0)["error"], "friends_full")
	b.block(a["id"], a["secret"], others[2]["code"], true, T0)
	assert_eq(b.block(a["id"], a["secret"], others[3]["code"], true, T0)["error"], "blocks_full")
	# invites per minute
	b.lim["friends_max"] = 5
	_open_lobby(b, "KXMRTA", T0)
	for i3: int in int(b.lim["invites_per_min"]):
		assert_true(bool(b.invite(a["id"], a["secret"], others[0]["code"], "KXMRTA", T0)["ok"]))
	assert_eq(b.invite(a["id"], a["secret"], others[0]["code"], "KXMRTA", T0)["error"], "rate_limited")
	assert_eq(b.invites.size(), 1, "one live invite per pair, however often it is sent")
	# the heartbeat's own gap
	_beat(b, a, T0 + 10.0)
	assert_eq(b.beat(a["id"], a["secret"], {}, "", T0 + 10.5)["error"], "slow_down")
	# every refusal has its own plain sentence
	for e: String in MockFriendsBackend.ERRORS:
		assert_false(FriendsRules.friendly(e).contains("said no"), "a sentence for %s" % e)
		assert_false(FriendsRules.friendly(e).contains(e + ")"), "no raw key shown for %s" % e)
	assert_string_contains(FriendsRules.friendly("rate_limited_day"), "40")
	assert_string_contains(FriendsRules.friendly("friends_full"), "100")


## The flaw of the first cut (found by the lead reading the SQL): the API runs a call as one transaction, so a try
## that is written to the rate log and then answered with an exception is taken back with it and never counts. The
## mock now takes a raised call back too (`_tx`), so every loop below fails if a refusal after the log is raised.
func test_a_refused_try_still_counts() -> void:
	var b: MockFriendsBackend = _backend()
	b.lim["registers_per_min_all"] = 1000
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	# the mock's transaction itself: a raise takes the log row back, a returned refusal keeps it
	var log_before: int = b._log.size()
	b._tx(func() -> Dictionary:
		b._note(a["id"], "", "request", T0 - 500.0)
		return b._err("no_such_code"))
	assert_eq(b._log.size(), log_before, "logged, then raised: the try is gone (what the first SQL did)")
	b._tx(func() -> Dictionary:
		b._note(a["id"], "", "request", T0 - 500.0)
		return b._refused("no_such_code"))
	assert_eq(b._log.size(), log_before + 1, "logged, then returned: the try is kept")
	# add by code: a well-formed code that is nobody's, as often as the limit allows, then the limit answers
	for i: int in int(b.lim["requests_per_min"]):
		var r: Dictionary = b.request(a["id"], a["secret"], FriendsRules.make_code(rng), T0)
		assert_eq([r["error"], r["raised"]], ["no_such_code", false], "wrong guess %d is answered, not raised" % i)
	var seventh: Dictionary = b.request(a["id"], a["secret"], FriendsRules.make_code(rng), T0)
	assert_eq([seventh["error"], seventh["raised"]], ["rate_limited", true], "the next wrong guess meets the limit")
	assert_eq(b.request(a["id"], a["secret"], c["code"], T0)["error"], "rate_limited", "and so does a right one")
	# a block looks a code up too, and the other counted refusals cost a try as well
	var d: Dictionary = _reg(b, 3)
	b.lim["blocks_max"] = 0
	b.lim["pending_out_max"] = 0
	var kinds: Array = [b.block(d["id"], d["secret"], FriendsRules.make_code(rng), true, T0),
		b.block(d["id"], d["secret"], c["code"], true, T0),
		b.request(d["id"], d["secret"], c["code"], T0)]
	assert_eq(kinds.map(func(k: Dictionary) -> String: return str(k["error"])), ["no_such_code", "blocks_full", "pending_full"])
	assert_eq(kinds.map(func(k: Dictionary) -> bool: return bool(k["raised"])), [false, false, false])
	for i2: int in int(b.lim["requests_per_min"]) - 3:
		b.block(d["id"], d["secret"], FriendsRules.make_code(rng), false, T0)
	assert_eq(b.block(d["id"], d["secret"], FriendsRules.make_code(rng), true, T0)["error"], "rate_limited")
	assert_eq(b.blocks.size() + b.links.size(), 0, "none of it wrote anything but the log")
	# what is refused before the log costs nothing and writes nothing
	var e: Dictionary = _reg(b, 4)
	for i3: int in 20:
		assert_eq(b.request(e["id"], e["secret"], "not a code", T0)["raised"], true)
		assert_eq(b.request(e["id"], e["secret"], e["code"], T0)["error"], "self")
	assert_eq(b.request(e["id"], e["secret"], FriendsRules.make_code(rng), T0)["error"], "no_such_code", "bad_code and self were not counted")
	# invites: a failed one (no such lobby, not a friend) costs what a sent one does
	var per_min: int = int(b.lim["invites_per_min"])
	_open_lobby(b, "KXMRTA", T0)
	for i4: int in per_min:
		var iv: Dictionary = b.invite(e["id"], e["secret"], c["code"], "QQQQQQ" if i4 % 2 == 0 else "KXMRTA", T0)
		assert_eq([iv["error"], iv["raised"]], ["no_lobby" if i4 % 2 == 0 else "not_friends", false])
	assert_eq(b.invite(e["id"], e["secret"], c["code"], "QQQQQQ", T0)["error"], "rate_limited", "no free yes/no on lobby codes")
	assert_eq(b.invites.size(), 0)
	# the move ticket: wrong tickets from one address, then the limit; another address is not held up
	b.move_arm(a["id"], a["secret"], FriendsRules.hash_secret("t".repeat(64)), T0)
	for i5: int in int(b.lim["claims_per_ip_hour"]):
		var mc: Dictionary = b.move_claim(a["code"], "w".repeat(64), _secret(70 + i5), T0, "203.0.113.7")
		assert_eq([mc["error"], mc["raised"]], ["move_refused", false])
	assert_eq(b.move_claim(a["code"], "t".repeat(64), _secret(90), T0, "203.0.113.7")["error"], "rate_limited", "even with the right ticket now")
	assert_eq(b.move_claim(a["code"], "short", _secret(90), T0, "203.0.113.8")["raised"], true, "a ticket of the wrong length: raised, not counted")
	assert_true(bool(b.move_claim(a["code"], "t".repeat(64), _secret(90), T0, "203.0.113.8")["ok"]), "the owner on another address still moves")
	# and in total per minute, whatever the address (the gateway may pass none)
	var f: MockFriendsBackend = _backend()
	for i6: int in int(f.lim["claims_per_min_all"]):
		f.move_claim("DFGHJKMNP", "w".repeat(64), _secret(1), T0)
	assert_eq(f.move_claim("DFGHJKMNP", "w".repeat(64), _secret(1), T0)["error"], "rate_limited")
	assert_eq(f.move_claim("DFGHJKMNP", "w".repeat(64), _secret(1), T0 + 61.0)["error"], "move_refused", "a minute later")


func test_new_codes_are_limited_per_address_and_in_total() -> void:
	var b: MockFriendsBackend = _backend()
	for n: int in int(b.lim["registers_per_ip_hour"]):
		assert_true(bool(b.register(_secret(n), "P", {}, T0, "203.0.113.7")["ok"]))
	assert_eq(b.register(_secret(50), "P", {}, T0, "203.0.113.7")["error"], "rate_limited")
	assert_true(bool(b.register(_secret(51), "P", {}, T0, "203.0.113.8")["ok"]), "another address is not held up")
	assert_true(bool(b.register(_secret(50), "P", {}, T0 + 3700.0, "203.0.113.7")["ok"]), "an hour later")
	var c: MockFriendsBackend = _backend()
	for n2: int in int(c.lim["registers_per_min_all"]):
		c.register(_secret(n2), "P", {}, T0)
	assert_eq(c.register(_secret(99), "P", {}, T0)["error"], "rate_limited", "the total per minute holds without an address")
	var d: MockFriendsBackend = _backend()
	d.lim["players_max"] = 3
	for n3: int in 3:
		d.register(_secret(n3), "P", {}, T0 + 61.0 * n3)
	assert_eq(d.register(_secret(9), "P", {}, T0 + 400.0)["error"], "server_full")
	assert_false(FriendsRules.friendly("server_full").contains("said no"))


func test_what_a_row_may_hold() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var long_name: String = "N".repeat(80)
	_beat(b, a, T0 + 2.0, {"name": long_name + "\n\t", "card": {"big": "x".repeat(5000)}, "status": "dancing", "map": "../../etc",
		"round": 1e12, "players": -3, "slots": "four", "lobby": "not a code", "next_s": 99999})
	var row: Dictionary = b.players[a["id"]]
	assert_eq(str(row["name"]).length(), 24)
	assert_eq(row["card"], {"rank": 1}, "a card over 600 bytes is not stored")
	assert_eq([row["status"], row["map"], row["round"], row["players"], row["slots"], row["lobby"], row["expect_s"]],
		["menu", "", 9999, 0, 0, "", 120])
	_beat(b, a, T0 + 4.0, {"name": "   "})
	assert_eq(str(row["name"]), "Player", "an empty name is never stored")


func test_the_sweep_removes_what_lapsed() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	var loner: Dictionary = _reg(b, 3)
	var d: Dictionary = _reg(b, 4)
	_befriend(b, a, c, T0)
	b.request(d["id"], d["secret"], a["code"], T0)
	for p: Dictionary in [a, c, loner, d]:
		_beat(b, p, T0 + 2.0)
	assert_eq(b.sweep(T0 + 10.0 * 86400.0), 0, "ten days: everyone stays")
	assert_eq(b.sweep(T0 + 15.0 * 86400.0), 1, "a player with nothing attached goes after idle_ttl_days")
	assert_false(b.players.has(loner["id"]))
	b.sweep(T0 + 31.0 * 86400.0)
	assert_eq(b.links.size(), 1, "the unanswered request went after request_ttl_days")
	_beat(b, a, T0 + 80.0 * 86400.0)
	b.sweep(T0 + 91.0 * 86400.0)
	assert_true(b.players.has(a["id"]), "heard from 11 days ago")
	assert_false(b.players.has(c["id"]), "not heard from for player_ttl_days")
	assert_eq(b.links.size(), 0, "its friendships go with it")
	assert_eq(b.beat(c["id"], c["secret"], {}, "", T0 + 92.0 * 86400.0)["error"], "no_player")


func test_forget_removes_everything_attached() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	b.block(c["id"], c["secret"], _reg(b, 3)["code"], true, T0)
	assert_eq(str(b.forget(c["id"], c["secret"])["result"]["state"]), "gone")
	assert_eq([b.links.size(), b.blocks.size(), b.by_code.has(c["code"])], [0, 0, false])
	assert_eq(_codes(_beat(b, a, T0 + 2.0)["people"]["friends"]), [])


func test_the_move_ticket_works_once_and_rotates_the_secret() -> void:
	var b: MockFriendsBackend = _backend()
	var a: Dictionary = _reg(b, 1)
	var c: Dictionary = _reg(b, 2)
	_befriend(b, a, c, T0)
	var ticket: String = "t".repeat(64)
	var fresh: String = _secret(77)
	assert_eq(b.move_claim(a["code"], ticket, fresh, T0)["error"], "move_refused", "not armed")
	assert_eq(b.move_arm(a["id"], a["secret"], "not a hash", T0)["error"], "move_refused")
	assert_true(bool(b.move_arm(a["id"], a["secret"], FriendsRules.hash_secret(ticket), T0)["ok"]))
	assert_false(JSON.stringify(b.players).contains(ticket), "only the ticket's hash is kept")
	assert_eq(b.move_claim(a["code"], "w".repeat(64), fresh, T0)["error"], "move_refused", "a wrong ticket")
	assert_eq(b.move_claim(c["code"], ticket, fresh, T0)["error"], "move_refused", "another player's code")
	assert_eq(b.move_claim(a["code"], ticket, fresh, T0 + 8.0 * 86400.0)["error"], "move_refused", "older than move_ttl_days")
	var r: Dictionary = b.move_claim(a["code"], ticket, fresh, T0 + 100.0)
	assert_eq(r["result"], {"id": a["id"], "code": a["code"]}, "the same player, on the new PC")
	assert_eq(b.beat(a["id"], a["secret"], {}, "", T0 + 102.0)["error"], "bad_secret", "the old PC's secret stopped working")
	assert_eq(_codes(b.beat(a["id"], fresh, {}, "", T0 + 102.0)["result"]["people"]["friends"]), [c["code"]], "the list came along")
	assert_eq(b.move_claim(a["code"], ticket, _secret(78), T0 + 103.0)["error"], "move_refused", "a ticket works once")


# ---------------------------------------------------------------- the SQL file against the data and the client

func _sql() -> String:
	var s: String = FileAccess.get_file_as_string(SQL)
	assert_gt(s.length(), 1000, "the migration is there")
	return s


func test_sql_limits_match_the_data() -> void:
	var s: String = _sql()
	var from: int = s.find("select '{", s.find("friends-cfg-begin"))
	var to: int = s.find("}'::jsonb", from)
	assert_true(from > 0 and to > from, "friends_cfg() holds one JSON literal")
	var parsed: Variant = JSON.parse_string(s.substr(from + 8, to - from - 7))
	assert_true(parsed is Dictionary, "the SQL's limits parse as JSON")
	var sql_lim: Dictionary = parsed
	var data: Dictionary = FriendsRules.limits()
	assert_eq(sql_lim.size(), data.size(), "the same keys")
	for k: String in data.keys():
		assert_true(sql_lim.has(k), "the SQL has %s" % k)
		assert_eq(int(sql_lim.get(k, -1)), int(data[k]), "limit %s: friends.json = 0004_friends.sql" % k)
	assert_eq(MockFriendsBackend.new().lim, data, "and the mock starts from the same numbers")
	assert_string_contains(s, "'^[%s]{%d}$'" % [FriendsRules.alphabet(), FriendsRules.code_len()], true)
	assert_string_contains(s, "alphabet constant text := '%s'" % FriendsRules.alphabet())


func test_sql_grants_only_the_client_functions() -> void:
	var rx: RegEx = RegEx.new()
	rx.compile("create or replace function public\\.(\\w+)\\(([^)]*)\\)")
	var granted: Dictionary = {}
	for fn: String in SupabaseFriendsBackend.RPC.keys():
		granted[str((SupabaseFriendsBackend.RPC[fn] as Array)[0])] = fn
	var seen: Dictionary = {}
	# T-404: the newest definition of each function counts (0005 re-creates some and states their grants again)
	var newest: Dictionary = {}   # name -> [the file's text, the match]
	for path: String in SQL_FILES:
		var text: String = FileAccess.get_file_as_string(path)
		assert_gt(text.length(), 1000, "%s is there" % path)
		for m0: RegExMatch in rx.search_all(text):
			newest[m0.get_string(1)] = [text, m0]
	for name0: String in newest.keys():
		var s: String = newest[name0][0]
		var m: RegExMatch = newest[name0][1]
		var name: String = m.get_string(1)
		seen[name] = true
		var types: PackedStringArray = []
		var arg_names: PackedStringArray = []
		for part: String in m.get_string(2).split(",", false):
			var bits: PackedStringArray = part.strip_edges().split(" ", false)
			arg_names.append(bits[0])
			types.append(bits[1])
		var sig: String = "public.%s(%s)" % [name, ", ".join(types)]
		if granted.has(name):
			assert_string_contains(s, "grant execute on function %s to anon, authenticated;" % sig)
			assert_string_contains(s, "revoke all on function %s from public;" % sig)
			var want: PackedStringArray = []
			for k: String in (SupabaseFriendsBackend.RPC[granted[name]] as Array)[1]:
				want.append("p_" + k)
			assert_eq(arg_names, want, "%s takes what the client sends" % name)
		else:
			assert_string_contains(s, "revoke all on function %s from public, anon, authenticated;" % sig)
			assert_false(s.contains("grant execute on function public.%s(" % name), "%s is not callable with the anon key" % name)
	for sql_name: String in granted.keys():
		assert_true(seen.has(sql_name), "the SQL defines %s" % sql_name)
	assert_eq(SupabaseFriendsBackend.RPC.keys().size(), MockFriendsBackend.FUNCTIONS.size())
	for fn2: String in MockFriendsBackend.FUNCTIONS:
		assert_true(SupabaseFriendsBackend.RPC.has(fn2), "the REST backend knows %s" % fn2)


func test_sql_has_rls_everywhere_and_no_way_round_it() -> void:
	var s: String = _sql()
	for t: String in ["friend_players", "friend_links", "friend_blocks", "friend_invites", "friend_rate_log"]:
		assert_string_contains(s, "create table if not exists public.%s" % t)
	assert_eq(s.count("enable row level security"), 5)
	assert_false(s.contains("create policy"), "no policy: the anon key reads and writes nothing directly")
	assert_false(s.contains("grant select") or s.contains("grant insert") or s.contains("grant update") or s.contains("grant delete")
		or s.contains("grant all"), "no table grant")
	assert_string_contains(s, "revoke all on public.friend_players, public.friend_links, public.friend_blocks, public.friend_invites, public.friend_rate_log")
	assert_false(s.to_lower().contains("service_role"), "no service-role anything")
	assert_false(s.to_lower().contains("realtime"), "no Realtime channel")
	assert_eq(s.count("security definer"), SupabaseFriendsBackend.RPC.size() + 1, "the client functions and the sweep, nothing else")
	assert_eq(s.count("set search_path = public, pg_temp"), s.count("create or replace function"), "every function pins its search path")
	assert_false(s.contains("secret_hash'") or s.contains("'secret'"), "no function builds a reply with the secret or its hash")


## Every function of the SQL, by name: its body (from `create or replace function` to the closing `$$;`). T-404: the
## NEWEST definition across the migrations (0005 re-creates some of 0004's whole), unless `path` names one file.
func _sql_functions(path: String = "") -> Dictionary:
	var rx: RegEx = RegEx.new()
	rx.compile("create or replace function public\\.(\\w+)\\(")
	var out: Dictionary = {}
	for file: String in (SQL_FILES if path == "" else PackedStringArray([path])):
		var s: String = FileAccess.get_file_as_string(file)
		assert_gt(s.length(), 1000, "%s is there" % file)
		for m: RegExMatch in rx.search_all(s):
			var to: int = s.find("\n$$;", m.get_start())
			assert_gt(to, m.get_start(), "%s has an end" % m.get_string(1))
			out[m.get_string(1)] = s.substr(m.get_start(), to - m.get_start())
	return out


## Read from the file, because no unit test can run Postgres: inside a function nothing is raised once a try has been
## written to the rate log (an exception would take the row back and the limit would never count), and the counting
## itself cannot be raced.
func test_sql_never_raises_after_a_counted_try() -> void:
	var fns: Dictionary = _sql_functions()
	assert_eq(_sql_functions(SQL).size(), 25)
	assert_eq(fns.size(), 27, "0005 adds friends_ip_key and friends_lock_pair")
	var counted: Array = []
	for fn_name: String in fns.keys():
		var body: String = fns[fn_name]
		var at: int = -1
		for mark: String in ["insert into public.friend_rate_log", "perform public.friends_lookup_limit("]:
			var i: int = body.find(mark)
			if i >= 0 and (at < 0 or i < at):
				at = i
		if at < 0:
			continue
		counted.append(fn_name)
		assert_false(body.substr(at).contains("raise "), "%s raises nothing after its try is in the log" % fn_name)
		# the count and the log row cannot be raced: one caller's tries run one after another
		var lock: int = fns["friends_lookup_limit"].find("pg_advisory_xact_lock") if body.contains("friends_lookup_limit(me.id)") \
			else body.find("pg_advisory_xact_lock")
		assert_gt(lock, 0, "%s takes the lock" % fn_name)
		if not body.contains("friends_lookup_limit(me.id)"):
			assert_lt(lock, body.find("friend_rate_log"), "%s takes it before it reads the log" % fn_name)
	counted.sort()
	assert_eq(counted, ["friends_block", "friends_invite", "friends_lookup_limit", "friends_move_claim", "friends_register",
		"friends_request"], "the functions that count a try")
	# what they refuse after the log is returned as data, and it is exactly what the mock returns
	var rx: RegEx = RegEx.new()
	rx.compile("return jsonb_build_object\\('error', '([a-z_]+)'\\)")
	var returned: Dictionary = {}
	for fn_name2: String in fns.keys():
		for m: RegExMatch in rx.search_all(fns[fn_name2]):
			returned[m.get_string(1)] = true
			assert_true(counted.has(fn_name2), "%s returns a refusal only because it counted a try" % fn_name2)
	var keys: Array = returned.keys()
	keys.sort()
	assert_eq(keys, ["blocks_full", "friends_full", "move_refused", "no_lobby", "no_such_code", "not_friends", "pending_full",
		"server_full", "their_friends_full", "their_requests_full", "you_blocked"], "(0005: a register's server_full is a counted try)")
	var mock_src: String = FileAccess.get_file_as_string("res://gravelight/net/mock_friends_backend.gd")
	var rx2: RegEx = RegEx.new()
	rx2.compile("_refused\\(ERR_([A-Z_]+)\\)")
	var consts: Dictionary = (load("res://gravelight/net/mock_friends_backend.gd") as Script).get_script_constant_map()
	var mock_returned: Dictionary = {}
	for m2: RegExMatch in rx2.search_all(mock_src):
		mock_returned[str(consts["ERR_" + m2.get_string(1)])] = true
	mock_returned.erase("no_request")   # _accept's block check, which a request never reaches (it answers you_blocked first)
	var mock_keys: Array = mock_returned.keys()
	mock_keys.sort()
	assert_eq(mock_keys, keys, "the mock returns what the SQL returns")


func test_sql_refusals_are_keys_the_game_can_say() -> void:
	var s: String = _sql() + FileAccess.get_file_as_string(SQL5)
	var rx: RegEx = RegEx.new()
	rx.compile("(?:raise exception|jsonb_build_object\\('error',) '([a-z_]+)'")
	var keys: Dictionary = {}
	for m: RegExMatch in rx.search_all(s):
		keys[m.get_string(1)] = true
	assert_gt(keys.size(), 12)
	for k: String in keys.keys():
		assert_true(MockFriendsBackend.ERRORS.has(k), "the client knows '%s'" % k)
	for e: String in MockFriendsBackend.ERRORS:
		assert_true(keys.has(e), "the SQL raises '%s' (the mock does)" % e)
	assert_eq(SupabaseFriendsBackend.error_key(400, "{\"code\":\"P0001\",\"message\":\"rate_limited_day\"}"), "rate_limited_day")
	assert_eq(SupabaseFriendsBackend.error_key(400, "{\"code\":\"P0001\",\"message\":\"rate_limited\"}"), "rate_limited")
	assert_eq(SupabaseFriendsBackend.error_key(404, "{\"code\":\"PGRST202\",\"message\":\"Could not find the function\"}"), "not_applied")
	assert_eq(SupabaseFriendsBackend.error_key(404, ""), "not_applied")
	assert_eq(SupabaseFriendsBackend.error_key(500, "oops"), "http_500")
	# a refusal the SQL returned (200, {"error": key}) is read exactly as a raised one
	assert_eq(SupabaseFriendsBackend.returned_error({"error": "no_such_code"}), "no_such_code")
	assert_eq(SupabaseFriendsBackend.returned_error(JSON.parse_string("{\"error\":\"move_refused\"}")), "move_refused")
	assert_eq(SupabaseFriendsBackend.returned_error({"state": "pending", "code": "DFGHJKMNP", "name": "error"}), "", "an answer that worked")
	assert_eq(SupabaseFriendsBackend.returned_error({"rev": "x", "people": null, "presence": [], "invites": []}), "")
	assert_eq(SupabaseFriendsBackend.returned_error(null), "")
	assert_eq(SupabaseFriendsBackend.returned_error([{"error": "no_such_code"}]), "")
	assert_eq(SupabaseFriendsBackend.returned_error({"error": "something_new"}), "http_200", "an unknown key still refuses")
	assert_eq(SupabaseFriendsBackend.returned_error({"error": 5}), "http_200")
	var src: String = FileAccess.get_file_as_string("res://gravelight/net/supabase_friends_backend.gd")
	assert_eq(src.count("cb.call(true,"), 1, "one place answers ok")
	assert_lt(src.find("returned_error(answer)"), src.find("cb.call(true,"), "and it looks for a returned refusal first")


## T-404 (review H): the follow-up migration, read from the file (no unit test can run Postgres; it was parsed with the
## real parser, see docs/u30/t398_friends.md). Safe to run twice, keeps every row, and does what the review asked.
func test_sql_0005_is_safe_and_does_what_was_asked() -> void:
	var s: String = FileAccess.get_file_as_string(SQL5)
	assert_gt(s.length(), 1000, "0005 is there")
	var code_only: PackedStringArray = []   # (the counts below read the statements, not the comments about them)
	for line: String in s.split("\n"):
		var at: int = line.find("--")
		code_only.append(line if at < 0 else line.substr(0, at))
	s = "\n".join(code_only)
	var low: String = s.to_lower()
	# outside the function bodies: nothing that drops or rewrites data, every index "if not exists"
	var outside: String = ""
	var parts: PackedStringArray = s.split("$$")
	for i: int in parts.size():
		if i % 2 == 0:
			outside += parts[i]
	var out_low: String = outside.to_lower()
	for bad: String in ["drop ", "truncate", "delete from", "update public.", "alter table", "insert into", "create policy", "grant select",
			"grant insert", "grant update", "grant delete", "grant all", "service_role"]:
		assert_false(out_low.contains(bad), "0005 has no '%s' outside a function" % bad)
	assert_eq(out_low.count("create index "), out_low.count("create index if not exists "), "every index can be made twice")
	assert_eq(s.count("create or replace function"), s.count("set search_path = public, pg_temp"), "every function pins its path")
	assert_false(s.contains("create function "), "only create or replace")
	var fns: Dictionary = _sql_functions(SQL5)
	assert_eq(fns.keys().size(), 8)
	for client: String in ["friends_register", "friends_request", "friends_accept", "friends_move_claim"]:
		assert_true(fns.has(client), "0005 re-creates %s" % client)
		assert_string_contains(fns[client], "security definer", true)
	for helper: String in ["friends_ip_key", "friends_client_ip", "friends_recent", "friends_lock_pair"]:
		assert_false(str(fns[helper]).contains("security definer"), "%s stays a plain helper, as in 0004" % helper)
	assert_false(fns.has("friends_beat"), "no per-address cap on heartbeats (players behind one address share it)")
	# (1) the address key: IPv6 by its /64, through inet, the text itself when it does not parse; used by every count
	var key: String = fns["friends_ip_key"]
	for want: String in ["::inet", "family(a) = 4", "set_masklen(a, 64)", "exception when others", "return left(t, 64)"]:
		assert_string_contains(key, want)
	assert_string_contains(fns["friends_client_ip"], "public.friends_ip_key(")
	for counted: String in ["friends_register", "friends_move_claim"]:
		assert_string_contains(fns[counted], "ip text := public.friends_client_ip();", true)
	# (2) register: the try is logged before players_max, players_max before the sweep, server_full returned
	var reg: String = fns["friends_register"]
	var logged: int = reg.find("insert into public.friend_rate_log")
	var full: int = reg.find("friends_lim('players_max')")
	var swept: int = reg.find("perform public.friends_sweep()")
	assert_true(logged > 0 and logged < full and full < swept, "log the try, then players_max, then the sweep")
	assert_false(reg.contains("raise exception 'server_full'"), "server_full is returned (the try stays counted)")
	assert_eq(reg.count("return jsonb_build_object('error', 'server_full')"), 2)
	assert_string_contains(reg, "set player = me.id")
	# (3) friends_recent: two plain queries, no CASE in the WHERE
	var rec: String = fns["friends_recent"]
	assert_false(rec.to_lower().contains("case"), "no CASE")
	assert_string_contains(rec, "where g.ip = p_ip and g.kind = p_kind")
	assert_string_contains(rec, "where g.player = p_player and g.kind = p_kind")
	for idx: String in ["friend_links (at) where not accepted", "friend_players (seen_at)", "friend_invites (at)", "friend_rate_log (kind, at)"]:
		assert_string_contains(s, idx)
	# (4) both players' locks, lower id first, before the counts
	var pair: String = fns["friends_lock_pair"]
	assert_lt(pair.find("least(p_a, p_b)"), pair.find("greatest(p_a, p_b)"), "the lower id first")
	assert_string_contains(pair, "'friends:' ||")   # the same key as the caller's own lock
	assert_string_contains(FileAccess.get_file_as_string(SQL), "hashtextextended('friends:' || p_player::text, 0)")
	for both: String in ["friends_request", "friends_accept"]:
		var body: String = fns[both]
		var lock: int = body.find("perform public.friends_lock_pair(me.id, them.id)")
		assert_gt(lock, 0, "%s takes both locks" % both)
		assert_lt(lock, body.find("public.friends_count("), "%s locks before it counts" % both)
	assert_lt(fns["friends_request"].find("friends_lock_pair"), fns["friends_request"].find("friends_lookup_limit"), "the pair before the caller's own")
	# (5) the same claim again: looked at before the limits, a success, not counted
	var claim: String = fns["friends_move_claim"]
	var again: int = claim.find("t.secret_hash = h")
	assert_gt(again, 0)
	assert_lt(again, claim.find("insert into public.friend_rate_log"), "before the try is counted")
	assert_lt(again, claim.find("raise exception 'rate_limited'"), "and before the limits")
	assert_lt(claim.find("pg_advisory_xact_lock"), again)


func test_the_rest_backend_sends_the_secret_in_the_body_only() -> void:
	var body: Dictionary = SupabaseFriendsBackend.body_for("request", {"id": "i", "secret": "s", "code": "c", "junk": 1})
	assert_eq(body, {"p_id": "i", "p_secret": "s", "p_code": "c"})
	var src: String = FileAccess.get_file_as_string("res://gravelight/net/supabase_friends_backend.gd")
	assert_string_contains(src, "HTTPClient.METHOD_POST")
	assert_false(src.contains("METHOD_GET"), "no GET: nothing of a call is ever in a URL")
	var unconfigured: SupabaseFriendsBackend = SupabaseFriendsBackend.new("", "")
	add_child_autofree(unconfigured)
	var got: Array = []
	unconfigured.request("beat", {}, func(ok: bool, _r: Variant, e: String) -> void: got.append([ok, e]))
	assert_eq(got, [[false, "not_configured"]])
	assert_eq(unconfigured.sent.size(), 0)


# ---------------------------------------------------------------- what the game shows of what arrives

func _filtered_word() -> String:
	var t: Dictionary = GLData.load_json(PlayerIdentity.NAME_FILTER)
	return str((t.get("words", []) as Array)[0])


func test_names_and_cards_from_the_service_are_cleaned() -> void:
	var p: Dictionary = FriendsRules.clean_person({"code": "dfg-hjk-mnp", "name": "x" + _filtered_word() + "x",
		"card": {"tag": "ab!c", "rank": 9999, "card": {"bg": "no_such_card", "emblem": 12, "title": "<b>hi</b>"}}})
	assert_eq(str(p["code"]), "DFGHJKMNP")
	assert_eq(str(p["name"]), "Player", "the name filter runs on display")
	assert_eq(int(p["card"]["rank"]), PlayerIdentity._max_rank(), "numbers are clamped")
	assert_eq(str(p["card"]["card"]["bg"]), Cosmetics.default_of("calling_card"), "unknown ids become the default")
	assert_eq(str(p["card"]["card"]["title"]), "")
	assert_eq(str(p["card"]["tag"]), "ABC")
	assert_eq(str(FriendsRules.clean_person({"code": "DFGHJKMNP", "name": "N".repeat(90) + "\u0007"})["name"]).length(), 24)
	assert_eq(str(FriendsRules.clean_person({"code": "DFGHJKMNP", "name": 12})["name"]), "Player")
	assert_eq(FriendsRules.clean_person({"code": "nope", "name": "x"}), {}, "a row without a real code is dropped")
	assert_eq(FriendsRules.clean_person("junk"), {})
	assert_eq(FriendsRules.clean_person({"code": "DFGHJKMNP", "card": {"x": "y".repeat(6000)}})["card"], PlayerIdentity.default_identity(),
		"an oversized card becomes the default")
	var list: Array = FriendsRules.clean_people([{"code": "DFGHJKMNP"}, {"code": "DFGHJKMNP"}, 5, {"code": "BCDFGHJKM"}, {"code": "CDFGHJKMN"}], 2)
	assert_eq(_codes(list), ["DFGHJKMNP", "BCDFGHJKM"], "each code once, capped")


func test_presence_and_invites_from_the_service_are_cleaned() -> void:
	var p: Dictionary = FriendsRules.clean_presence({"code": "DFGHJKMNP", "status": "<script>", "map": "map99_nowhere", "round": 1e9,
		"players": 77, "slots": -2, "lobby": "kxmrta"})
	assert_eq(p, {"code": "DFGHJKMNP", "status": "menu", "map": "", "round": 9999, "players": 4, "slots": 0, "lobby": ""})
	assert_eq(FriendsRules.clean_presence({"code": "x"}), {})
	var inv: Dictionary = FriendsRules.clean_invite({"code": "DFGHJKMNP", "name": "Ann", "lobby": "KXMRTA", "map": "map00_crossroads"})
	assert_eq([inv["lobby"], inv["map"], inv["name"]], ["KXMRTA", "map00_crossroads", "Ann"])
	assert_eq(FriendsRules.clean_invite({"code": "DFGHJKMNP", "lobby": "KXM"}), {}, "an invite without a real lobby code is dropped")


func test_presence_lines_and_the_order_of_the_list() -> void:
	assert_eq(FriendsRules.presence_text({}), "Offline")
	assert_eq(FriendsRules.presence_text({"status": "menu"}), "In the menus")
	assert_eq(FriendsRules.presence_text({"status": "lobby", "map": "map00_crossroads", "players": 2, "slots": 4, "lobby": "KXMRTA"}),
		"In a lobby  ·  Crossroads Inn  ·  2 of 4  ·  you can join")
	assert_eq(FriendsRules.presence_text({"status": "lobby", "map": "map00_crossroads", "players": 4, "slots": 4, "lobby": ""}),
		"In a lobby  ·  Crossroads Inn  ·  4 of 4  ·  full")
	assert_eq(FriendsRules.presence_text({"status": "lobby", "map": "", "players": 1, "slots": 4, "lobby": ""}),
		"In a lobby  ·  1 of 4  ·  ask for an invite")
	assert_eq(FriendsRules.presence_text({"status": "match", "map": "map01_kaltenbrunn", "round": 12}), "In a match  ·  Kaltenbrunn  ·  round 12")
	assert_true(FriendsRules.joinable({"status": "lobby", "lobby": "KXMRTA", "players": 3, "slots": 4}))
	assert_false(FriendsRules.joinable({"status": "lobby", "lobby": "KXMRTA", "players": 4, "slots": 4}))
	assert_false(FriendsRules.joinable({"status": "match", "lobby": "KXMRTA"}))
	var people: Array = [{"code": "C", "name": "zed"}, {"code": "A", "name": "Bob"}, {"code": "B", "name": "amy"}, {"code": "D", "name": "Yan"}]
	var order: Array = FriendsRules.sorted_friends(people, {"D": {}, "A": {}})
	assert_eq(_codes(order), ["A", "D", "B", "C"], "online first, then by name whatever the case")
	assert_eq(FriendsRules.online_line(0), "No friends online")
	assert_eq(FriendsRules.online_line(1), "1 friend online")
	assert_eq(FriendsRules.online_line(3), "3 friends online")


func test_the_identity_carries_the_code_and_nothing_else() -> void:
	var prof: Dictionary = ProfileSave.new_profile()
	assert_eq(str(PlayerIdentity.build_local(prof)["friend_code"]), "", "no code before the first online use")
	var f: Dictionary = FriendsRules.ensure(prof)
	f["id"] = "0123456789abcdef0123456789abcdef"
	f["code"] = "DFGHJKMNP"
	f["secret"] = _secret(42)
	f["move"] = "m".repeat(64)
	f["move_arm"] = "h".repeat(64)
	var id: Dictionary = PlayerIdentity.sanitize(PlayerIdentity.build_local(prof))
	assert_eq(str(id["friend_code"]), "DFGHJKMNP")
	var text: String = JSON.stringify(PlayerIdentity.build_local(prof)) + JSON.stringify(id) + JSON.stringify(PlayerIdentity.lobby_card(id))
	for secret_thing: String in [f["secret"], f["id"], f["move"], f["move_arm"]]:
		assert_false(text.contains(secret_thing), "the identity never carries %s..." % secret_thing.left(6))
	assert_false(JSON.stringify(PlayerIdentity.lobby_card(id)).contains("DFGHJKMNP"), "a public lobby row does not show the host's friend code")
	(f["settings"] as Dictionary)["online"] = false
	assert_eq(str(PlayerIdentity.build_local(prof)["friend_code"]), "", "online features off: the squad gets no code")
	# what a peer sends goes through the sanitizer like every other field
	assert_eq(str(PlayerIdentity.sanitize({"friend_code": "dfg-hjk-mnp"})["friend_code"]), "DFGHJKMNP")
	for junk: Variant in ["DFGHJKMNPQRST", "DROP TABLE", "DFGHJKMNA", 123456789, ["DFGHJKMNP"], null, "<b>DFGHJKM"]:
		assert_eq(str(PlayerIdentity.sanitize({"friend_code": junk})["friend_code"]), "", "junk is no code: %s" % str(junk))
	assert_eq(str(PlayerIdentity.default_identity()["friend_code"]), "")


func test_recent_squadmates_keep_the_code() -> void:
	var id: Dictionary = PlayerIdentity.sanitize({"friend_code": "DFGHJKMNP", "tag": "ABCD"})
	var e: Dictionary = LobbyRules.mate_entry("Clienta", id, "wren", "map00_crossroads", "2026-12-09")
	assert_eq(str(e["code"]), "DFGHJKMNP")
	assert_eq(str(LobbyRules.mate_entry("Old", {}, "peg", "map00", "d")["code"]), "", "an older game shared none")
	var person: Dictionary = FriendRow.person_of_mate(e)
	assert_eq([person["code"], person["name"]], ["DFGHJKMNP", "Clienta"])
	assert_eq(str(FriendRow.person_of_mate({"name": _filtered_word(), "code": "x", "card": 5})["name"]), "Player")


# ---------------------------------------------------------------- the secret, exports, logs

func test_no_log_line_can_hold_the_secret() -> void:
	for path: String in CLIENT_FILES:
		var src: String = FileAccess.get_file_as_string(path)
		assert_gt(src.length(), 100, path)
		for call: String in ["print(", "prints(", "printerr(", "print_debug(", "print_rich(", "push_error(", "push_warning("]:
			assert_false(src.contains(call), "%s has no %s: nothing of a call is ever logged" % [path.get_file(), call])


func test_an_export_never_holds_the_secret() -> void:
	var f: Dictionary = FriendsRules.ensure(ProfileSave.profile)
	f["id"] = "0123456789abcdef0123456789abcdef"
	f["code"] = "DFGHJKMNP"
	f["secret"] = _secret(42)
	f["cache"]["friends"] = [{"code": "BCDFGHJKM", "name": "Somebody Else", "card": {}}]
	var out: String = ProfileSave.export_profile(QA_DIR + "exports/")
	assert_ne(out, "")
	var text: String = FileAccess.get_file_as_string(out)
	assert_false(text.contains(_secret(42)), "the export file does not hold the secret")
	assert_false(text.contains("Somebody Else"), "nor other people's names")
	var got: Dictionary = ProfileSave.read_import(out)
	assert_true(bool(got["ok"]), str(got.get("error", "")))
	var gf: Dictionary = got["profile"]["friends"]
	assert_eq([gf["id"], gf["code"], gf["secret"]], [f["id"], "DFGHJKMNP", ""])
	assert_true(FriendsRules.is_secret(str(gf["move"])), "it carries a one-use ticket instead")
	assert_eq(str(f["move_arm"]), FriendsRules.hash_secret(str(gf["move"])), "the live profile notes the ticket's hash for the service")
	assert_eq(str(f["secret"]), _secret(42), "the live profile keeps its secret")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProfileSave.path))
	assert_eq(str(saved["friends"]["move_arm"]), str(f["move_arm"]), "and it is saved, so the next session still tells the service")
	# this PC's own export coming back keeps this PC's secret (nothing has to move)
	var incoming: Dictionary = (got["profile"] as Dictionary).duplicate(true)
	FriendsRules.keep_own_secret(ProfileSave.profile, incoming)
	assert_eq([incoming["friends"]["secret"], incoming["friends"]["move"]], [_secret(42), ""])
	# an unregistered profile's export carries no ticket
	ProfileSave.profile = ProfileSave.new_profile()
	var plain: Dictionary = FriendsRules.export_view(ProfileSave.profile)
	assert_eq([plain["friends"]["move"], plain["friends"]["secret"]], ["", ""])
	for file: String in DirAccess.get_files_at(QA_DIR + "exports/"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QA_DIR + "exports/" + file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(QA_DIR + "exports/"))


# ---------------------------------------------------------------- profile v4 -> v5

func _v4() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(V3))
	assert_true(d is Dictionary)
	var p: Dictionary = ProfileSave._migrate_to_4(ProfileSave._migrate_to_3(d as Dictionary))
	assert_eq(int(p["version"]), 4)
	return p


func test_v4_migrates_to_v5_with_nothing_lost() -> void:
	var before: Dictionary = _v4()
	var after: Dictionary = ProfileSave.migrate(_v4())
	assert_true(ProfileSave.CURRENT_VERSION >= 5)
	assert_true(int(after["version"]) >= 5)
	for k: Variant in before.keys():
		if str(k) != "version":
			assert_eq(JSON.stringify(after[k]), JSON.stringify(before[k]), "%s unchanged" % k)
	assert_eq(after["friends"], FriendsRules.profile_defaults()["friends"], "v5 adds the friends block with its defaults")
	assert_eq(after["friends"]["settings"], {"online": true, "appear_offline": false, "open_join": true})
	assert_eq(ProfileSave.shape_error(after), "")


func test_v5_step_is_append_only_and_safe_in_any_order() -> void:
	var p: Dictionary = _v4()
	p["friends"] = {"id": "abc", "code": "DFGHJKMNP", "secret": _secret(1), "settings": {"online": false}}
	var once: Dictionary = ProfileSave._migrate_to_5(p)
	assert_eq([once["friends"]["id"], once["friends"]["secret"]], ["abc", _secret(1)], "what is there is kept")
	assert_eq(once["friends"]["settings"], {"online": false, "appear_offline": false, "open_join": true}, "missing settings are filled in")
	assert_true(once["friends"].has("cache") and once["friends"].has("move"))
	assert_eq(int(once["version"]), 5)
	var twice: Dictionary = ProfileSave._migrate_to_5(once.duplicate(true))
	assert_eq(JSON.stringify(twice), JSON.stringify(once), "idempotent")
	# after another section's later step (the store takes v6): the version is left alone, the key is still added
	var later: Dictionary = _v4()
	later["version"] = 6
	later["some_store_key"] = {"coins": 5}
	var out: Dictionary = ProfileSave._migrate_to_5(later)
	assert_eq(int(out["version"]), 6)
	assert_eq(out["some_store_key"], {"coins": 5})
	assert_true(out.has("friends"))
	# a damaged block is repaired, never a crash
	assert_eq(FriendsRules.ensure({"friends": "junk"}), FriendsRules.profile_defaults()["friends"])
	assert_eq(str(FriendsRules.ensure({"friends": {"code": "nope", "cache": 5}})["code"]), "")


func test_new_profiles_and_older_files_both_work() -> void:
	var p: Dictionary = ProfileSave.new_profile()
	assert_eq(int(p["version"]), ProfileSave.CURRENT_VERSION)
	assert_eq(p["friends"], FriendsRules.profile_defaults()["friends"])
	# a v4 file from before this update still imports (back-compat)
	var file: String = QA_DIR + "old_v4.json"
	var fa: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	fa.store_string(JSON.stringify(_v4()))
	fa.close()
	var got: Dictionary = ProfileSave.read_import(file)
	assert_true(bool(got["ok"]), str(got.get("error", "")))
	assert_true((got["profile"] as Dictionary).has("friends"))
	# a wrong kind of friends block is refused with a sentence, not a crash
	var bad: Dictionary = _v4()
	bad["version"] = 5
	bad["friends"] = [1, 2]
	assert_string_contains(ProfileSave.shape_error(bad), "friends")


# ---------------------------------------------------------------- the hub (FriendsService) with its own clients

func _hub(player_name: String) -> FriendsService:
	var h: FriendsService = FriendsService.new()
	h.profile_override = ProfileSave.new_profile()
	h.name_override = player_name
	h.card_override = {"rank": 7}
	h.state_override = {"status": "menu"}
	add_child_autofree(h)
	return h


## One forced tick of a hub (the next thing it wants to do), with the service's clock moved on.
func _step(h: FriendsService, secs: float = 2.0) -> void:
	MockLobbyService.time_offset += secs
	h._since_call = 999.0
	h._t = 0.0
	h._process(0.0)
	await wait_frames(2)


func _started(player_name: String) -> FriendsService:
	var h: FriendsService = _hub(player_name)
	h.activate()
	await _step(h)   # register
	await _step(h)   # the first heartbeat
	assert_true(h.is_registered(), "%s registered" % player_name)
	assert_eq(h.status, FriendsService.Status.OK)
	return h


func _act(h: FriendsService) -> void:
	await wait_frames(2)


func test_hub_sleeps_until_an_online_feature_is_used() -> void:
	var h: FriendsService = _hub("Ann")
	for i: int in 5:
		await _step(h, 30.0)
	assert_eq(h.calls, [] as Array[String], "a profile that never used an online feature never calls")
	assert_eq(MockFriendsService.table().calls, [] as Array[String])
	assert_eq(h.my_code(), "")
	h.activate()
	await _step(h)
	await _step(h)
	# (the first heartbeat follows the register by itself after 0.05 s, so on a slow frame a second one is already there)
	assert_eq(h.calls.slice(0, 2), ["register", "beat"] as Array[String])
	assert_eq([h.calls.count("register"), h.calls.count("beat")], [1, h.calls.size() - 1], "one register, then heartbeats only")
	assert_true(FriendsRules.is_valid_code(h.my_code()))
	assert_true(FriendsRules.is_secret(str(h.prof()["secret"])))
	# a later session of the same profile keeps the list current without being asked
	var again: FriendsService = FriendsService.new()
	again.profile_override = h.profile_override
	again.state_override = {"status": "menu"}
	add_child_autofree(again)
	await _step(again)
	assert_eq(again.calls, ["beat"] as Array[String])


func test_online_off_makes_no_call() -> void:
	var h: FriendsService = await _started("Ann")
	var n: int = h.calls.size()
	var served: int = MockFriendsService.table().calls.size()
	h.set_online(false)
	assert_eq(h.status, FriendsService.Status.OFF)
	for i: int in 4:
		await _step(h, 30.0)
	h.activate()
	h.retry()
	h.add("DFGHJKMNP")
	h.accept("DFGHJKMNP")
	h.block("DFGHJKMNP")
	h.invite("DFGHJKMNP")
	h.dismiss_invite({"code": "DFGHJKMNP", "lobby": "KXMRTA"})
	h.set_appear_offline(true)
	await _step(h, 30.0)
	assert_eq(h.calls.size(), n, "nothing was handed to the backend")
	assert_eq(MockFriendsService.table().calls.size(), served, "and nothing arrived")
	assert_string_contains(h.status_line(), "Online features are off")
	assert_string_contains(h.last_notice, "Online features are off")
	assert_eq(FriendsRules.shared_code(h.profile_override), "", "the squad gets no code either")
	h.set_online(true)
	await _step(h)
	assert_eq(h.calls.size(), n + 1, "back on: the heartbeat runs again")


func test_a_headless_run_never_talks_to_the_live_service() -> void:
	var h: FriendsService = _hub("Ann")
	var kind: String = Lobbies.backend_kind
	Lobbies.backend_kind = "supabase"   # what the real game has
	h.activate()
	await _step(h)
	Lobbies.backend_kind = kind
	assert_true(h.backend is SupabaseFriendsBackend)
	assert_false((h.backend as SupabaseFriendsBackend).is_configured(), "no URL and no key in a run without a window")
	assert_eq((h.backend as SupabaseFriendsBackend).sent.size(), 0, "no request left the process")
	assert_eq(h.status, FriendsService.Status.UNAVAILABLE)


func test_two_players_become_friends_through_the_hub() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	watch_signals(bo)
	ann.add(FriendsRules.format_code(bo.my_code()).to_lower())
	await wait_frames(2)
	assert_string_contains(ann.last_notice, "Request sent to Bo")
	await _step(ann)
	await _step(bo)
	assert_eq(_codes(ann.outgoing), [bo.my_code()])
	assert_eq(_codes(bo.incoming), [ann.my_code()])
	assert_eq(str(bo.incoming[0]["name"]), "Ann")
	assert_eq(bo.relation(ann.my_code()), "incoming")
	assert_signal_emitted(bo, "friends_changed")
	bo.accept(ann.my_code())
	await wait_frames(2)
	await _step(ann)
	await _step(bo)
	assert_eq(_codes(ann.friends), [bo.my_code()])
	assert_eq(_codes(bo.friends), [ann.my_code()])
	assert_eq(ann.online_count(), 1)
	assert_eq(FriendsRules.presence_text(ann.presence_of(bo.my_code())), "In the menus")
	assert_eq(ann.relation(bo.my_code()), "friend")
	assert_eq(ann.relation(ann.my_code()), "self")
	# the list is cached in the profile for the next session
	assert_eq(_codes(ann.prof()["cache"]["friends"]), [bo.my_code()])
	# remove
	ann.remove(bo.my_code())
	await wait_frames(2)
	await _step(bo)
	assert_eq(_codes(bo.friends), [])


func test_three_players_decline_and_block_through_the_hub() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	var cy: FriendsService = await _started("Cy")
	cy.add(ann.my_code())
	cy.add(bo.my_code())
	await wait_frames(2)
	await _step(ann)
	await _step(bo)
	ann.decline(cy.my_code())
	bo.block(cy.my_code())
	await wait_frames(2)
	assert_string_contains(bo.last_notice, "They are not told")
	await _step(ann)
	await _step(bo)
	await _step(cy)
	assert_eq(_codes(ann.incoming), [])
	assert_eq(_codes(bo.incoming), [])
	assert_eq(_codes(bo.blocked), [cy.my_code()])
	assert_eq(_codes(cy.outgoing), [bo.my_code()], "the declined request is gone; the blocked one still looks pending to its sender")
	cy.add(bo.my_code())
	await wait_frames(2)
	assert_string_contains(cy.last_notice, "Request sent", "the blocked player is not told")
	await _step(bo)
	await _step(cy)
	assert_eq(_codes(bo.incoming), [], "and the blocker never sees it")
	assert_eq(_codes(cy.outgoing), [bo.my_code()])
	assert_eq(cy.online_count(), 0)


func test_presence_follows_lobby_and_match_through_the_hub() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	var table: MockFriendsBackend = MockFriendsService.table()
	_open_lobby(table, "KXMRTA", MockLobbyService.now(), 2, 4)
	bo.state_override = {"status": "lobby", "map": "map00_crossroads", "players": 2, "slots": 4, "lobby": "KXMRTA"}
	assert_eq(bo.interval(), 20.0)
	await _step(bo)
	await _step(ann)
	var p: Dictionary = ann.presence_of(bo.my_code())
	assert_eq(FriendsRules.presence_text(p), "In a lobby  ·  Crossroads Inn  ·  2 of 4  ·  you can join")
	assert_true(FriendsRules.joinable(p))
	bo.state_override = {"status": "match", "map": "map00_crossroads", "round": 7, "players": 2, "slots": 4}
	assert_eq(bo.interval(), 60.0, "slower in a match")
	await _step(bo)
	await _step(ann)
	assert_eq(FriendsRules.presence_text(ann.presence_of(bo.my_code())), "In a match  ·  Crossroads Inn  ·  round 7")
	assert_false(ann.join_friend(bo.my_code()), "a friend in a match cannot be joined")
	# appear offline
	bo.set_appear_offline(true)
	await _step(bo)
	await _step(ann)
	assert_eq(ann.online_count(), 0)
	assert_eq(FriendsRules.presence_text(ann.presence_of(bo.my_code())), "Offline")
	assert_eq(bo.online_count(), 1, "the hidden player still sees friends")
	assert_eq(_codes(ann.friends), [bo.my_code()], "and stays on the list")


func test_the_real_game_reports_its_own_state() -> void:
	# the autoload reads Lobbies / Net / GameState (the hooks: lobby create / join / leave, match start, the round)
	assert_eq(str(Friends.my_state()["status"]), "menu")
	GameState.phase = GameState.Phase.PLAYING
	var was_map: StringName = GameState.map_id
	var was_round: int = RoundManager.current_round
	GameState.map_id = &"map01_kaltenbrunn"
	RoundManager.current_round = 9
	var st: Dictionary = Friends.my_state()
	assert_eq([st["status"], st["map"], st["round"], st["players"], st["lobby"]], ["match", "map01_kaltenbrunn", 9, 1, ""])
	assert_eq(Friends.interval(), 60.0)
	GameState.phase = GameState.Phase.MENU
	GameState.map_id = was_map
	RoundManager.current_round = was_round
	# an online lobby: the code goes out only while "Friends can join me without asking" is on
	var saved: Array = [Lobbies.state, Net.mode, Net.lobby, Net.roster, Net.slots, Net.in_match]
	Lobbies.state = LobbyService.State.IN_LOBBY
	Net.mode = Net.Mode.HOST
	Net.lobby = {"code": "KXMRTA", "map_id": "map02_totenhafen"}
	Net.roster = {1: {"name": "Hosty", "character": "dutch"}, 2: {"name": "Bo", "character": "peg"}}
	Net.slots = 3
	Net.in_match = false
	st = Friends.my_state()
	assert_eq([st["status"], st["map"], st["players"], st["slots"], st["lobby"]], ["lobby", "map02_totenhafen", 2, 3, "KXMRTA"])
	assert_eq(Friends.invite_lobby(), "KXMRTA")
	(Friends.prof()["settings"] as Dictionary)["open_join"] = false
	assert_eq(str(Friends.my_state()["lobby"]), "", "off: friends need an invite")
	assert_eq(Friends.invite_lobby(), "KXMRTA", "inviting still works")
	Net.in_match = true
	assert_eq(Friends.invite_lobby(), "")
	Lobbies.state = saved[0]
	Net.mode = saved[1]
	Net.lobby = saved[2]
	Net.roster = saved[3]
	Net.slots = saved[4]
	Net.in_match = saved[5]
	assert_eq(str(Friends.my_state()["status"]), "menu")


func test_an_invite_arrives_once_and_lapses_with_the_lobby() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	await _step(ann)
	await _step(bo)
	var got: Array = []
	bo.invite_received.connect(func(inv: Dictionary) -> void: got.append(inv))
	ann.invite(bo.my_code())
	await wait_frames(2)
	assert_string_contains(ann.last_notice, "open lobby", "nothing to invite to yet")
	var table: MockFriendsBackend = MockFriendsService.table()
	_open_lobby(table, "KXMRTA", MockLobbyService.now())
	ann.state_override = {"status": "lobby", "map": "map00_crossroads", "players": 1, "slots": 4, "lobby": "KXMRTA"}
	ann.invite(bo.my_code())
	await wait_frames(2)
	assert_string_contains(ann.last_notice, "Invite sent to Bo")
	assert_true(ann.was_invited(bo.my_code()))
	await _step(bo)
	assert_eq(got.size(), 1)
	assert_eq([got[0]["name"], got[0]["lobby"], got[0]["map"]], ["Ann", "KXMRTA", "map00_crossroads"])
	assert_eq(bo.invites.size(), 1)
	(table.lobbies.rows["KXMRTA"] as Dictionary)["heartbeat_at"] = MockLobbyService.now() + 2.0
	await _step(bo)
	assert_eq(got.size(), 1, "the same invite is announced once")
	assert_eq(bo.invites.size(), 1, "and waits in the list")
	table.lobbies.rows.erase("KXMRTA")
	await _step(bo)
	assert_eq(bo.invites.size(), 0, "gone with the lobby")
	# a dismissed invite goes at once and stays gone
	_open_lobby(table, "QWRTYP", MockLobbyService.now())
	ann.state_override["lobby"] = "QWRTYP"
	ann.invite(bo.my_code())
	await wait_frames(2)
	await _step(bo)
	assert_eq(bo.invites.size(), 1)
	bo.dismiss_invite(bo.invites[0])
	assert_eq(bo.invites.size(), 0)
	await wait_frames(2)
	assert_eq(table.invites.size(), 0, "the service was told")


## A backend that answers every call with one error (the service away, or not set up yet).
class DeadBackend:
	extends Node
	var error: String = "network"
	var seen: Array = []

	func request(fn: String, _args: Dictionary, cb: Callable) -> void:
		seen.append(fn)
		cb.call(false, null, error)


func _dead(h: FriendsService, error: String) -> DeadBackend:
	var d: DeadBackend = DeadBackend.new()
	d.error = error
	if h.backend != null:
		h.backend.free()
	h.backend = d
	h.backend_kind = Lobbies.backend_kind
	h._port = Lobbies.mock_port
	h.add_child(d)
	return d


func test_the_list_stays_as_last_known_when_the_service_is_away() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	await _step(ann)
	assert_eq(_codes(ann.friends), [bo.my_code()])
	# the next session: no connection
	var later: FriendsService = FriendsService.new()
	later.profile_override = ann.profile_override
	later.state_override = {"status": "menu"}
	add_child_autofree(later)
	assert_eq(_codes(later.friends), [bo.my_code()], "shown from the cache before any call")
	assert_eq(str(later.friends[0]["name"]), "Bo")
	var dead: DeadBackend = _dead(later, "network")
	await _step(later)
	assert_eq(later.status, FriendsService.Status.UNREACHABLE)
	assert_string_contains(later.status_line(), "Couldn't reach the friends service")
	assert_eq(_codes(later.friends), [bo.my_code()], "the list as last known")
	assert_eq(later.online_count(), 0)
	assert_gt(later._t, 30.0, "it waits longer before the next try")
	var t1: float = later._t
	later._t = 0.0
	later._process(0.0)
	assert_gt(later._t, t1, "and longer again")
	assert_true(later._t <= 300.0, "never longer than backoff_max_s")
	assert_eq(dead.seen.size(), 2)
	later.retry()
	assert_eq(later._t, 0.0, "Retry tries at once")


func test_a_service_without_the_migration_is_asked_once() -> void:
	var h: FriendsService = _hub("Ann")
	var dead: DeadBackend = _dead(h, "not_applied")
	h.activate()
	for i: int in 6:
		await _step(h, 30.0)
	assert_eq(dead.seen, ["register"], "one call, then quiet until Retry")
	assert_eq(h.status, FriendsService.Status.UNAVAILABLE)
	assert_string_contains(h.status_line(), "isn't switched on")
	assert_false(h.wants_calls())


func test_a_swept_profile_gets_a_new_code_and_a_moved_one_stops() -> void:
	var ann: FriendsService = await _started("Ann")
	var old_code: String = ann.my_code()
	var table: MockFriendsBackend = MockFriendsService.table()
	table.sweep(MockLobbyService.now() + 100.0 * 86400.0)
	assert_eq(table.players.size(), 0)
	await _step(ann)   # the heartbeat hears no_player; the hub registers again by itself
	await _step(ann)
	await _step(ann)
	assert_true(ann.is_registered())
	assert_ne(ann.my_code(), old_code)
	assert_string_contains(ann.status_line(), "expired")
	# another PC took the list over: this one stops calling and says so
	var bo: FriendsService = await _started("Bo")
	(table.players[str(bo.prof()["id"])] as Dictionary)["hash"] = FriendsRules.hash_secret(_secret(5))
	await _step(bo)
	assert_eq(bo.status, FriendsService.Status.MOVED)
	var n: int = bo.calls.size()
	for i: int in 3:
		await _step(bo, 30.0)
	assert_eq(bo.calls.size(), n, "no more calls")
	assert_string_contains(bo.status_line(), "moved to another PC")
	assert_true(bo.can_start_over())
	bo.start_over()
	await _step(bo)
	await _step(bo)
	assert_true(bo.is_registered(), "a new friend code on request")


func test_an_export_moves_the_list_to_another_pc() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	var exported: Dictionary = FriendsRules.export_view(ann.profile_override)
	assert_false(JSON.stringify(exported).contains(str(ann.prof()["secret"])))
	await _step(ann)   # the heartbeat, then the ticket's hash goes to the service
	await wait_frames(2)
	assert_true(ann.calls.has("move_arm"))
	assert_eq(str(ann.prof()["move_arm"]), "", "told once")
	# the other PC imports the file
	var pc2: FriendsService = FriendsService.new()
	pc2.profile_override = exported
	pc2.name_override = "Ann"
	pc2.state_override = {"status": "menu"}
	add_child_autofree(pc2)
	assert_false(pc2.is_registered())
	await _step(pc2)   # the claim (no activate needed: the imported profile has a ticket)
	assert_true(pc2.calls.has("move_claim"))
	assert_true(pc2.is_registered())
	assert_eq(pc2.my_code(), ann.my_code(), "the same friend code")
	assert_ne(str(pc2.prof()["secret"]), str(ann.prof()["secret"]), "a new secret of its own")
	assert_eq(str(pc2.prof()["move"]), "", "the ticket is spent")
	await _step(pc2)
	assert_eq(_codes(pc2.friends), [bo.my_code()], "the friends came along")
	await _step(ann)
	assert_eq(ann.status, FriendsService.Status.MOVED, "the old PC is told it moved")
	# the same file a second time (a thief, later): refused, and it says why
	var thief: FriendsService = FriendsService.new()
	thief.profile_override = FriendsRules.export_view(ann.profile_override)
	thief.profile_override["friends"]["move"] = exported["friends"]["move"] if exported["friends"]["move"] != "" else "x".repeat(64)
	thief.profile_override["friends"]["id"] = "whatever"
	thief.profile_override["friends"]["code"] = ann.my_code()
	thief.profile_override["friends"]["secret"] = ""
	thief.state_override = {"status": "menu"}
	add_child_autofree(thief)
	await _step(thief)
	assert_false(thief.is_registered())
	assert_string_contains(thief.status_line(), "couldn't be moved")
	var n: int = thief.calls.size()
	await _step(thief, 30.0)
	assert_eq(thief.calls.size(), n, "it does not keep trying")


func test_no_heartbeat_from_the_background() -> void:
	var h: FriendsService = await _started("Ann")
	var n: int = h.calls.size()
	h.set_background(true, 30.0)
	await _step(h)
	assert_eq(h.calls.size(), n + 1, "half a minute in the background: still beating")
	h.set_background(true, 61.0)
	assert_true(h.background_stopped())
	for i: int in 3:
		await _step(h, 30.0)
	assert_eq(h.calls.size(), n + 1, "longer than a minute: nothing")
	h.set_background(false)
	assert_false(h.background_stopped())
	await _step(h)
	assert_eq(h.calls.size(), n + 2, "back in front: it carries on")
	assert_eq(float(FriendsRules.beat_cfg()["menu_s"]), 20.0)
	assert_eq(float(FriendsRules.beat_cfg()["match_s"]), 60.0)
	assert_eq(float(FriendsRules.beat_cfg()["background_stop_s"]), 60.0)


func test_the_card_goes_up_once_not_every_heartbeat() -> void:
	var h: FriendsService = await _started("Ann")
	var table: MockFriendsBackend = MockFriendsService.table()
	var row: Dictionary = table.players[str(h.prof()["id"])]
	assert_eq(str(row["name"]), "Ann")
	row["name"] = "ServerSide"
	await _step(h)
	assert_eq(str(row["name"]), "ServerSide", "an unchanged name and card are not sent again")
	h.name_override = "Annie"
	await _step(h)
	assert_eq(str(row["name"]), "Annie", "a changed one is")
	assert_false(JSON.stringify(row["card"]).contains("friend_code"), "the stored card is the small lobby card")
	assert_lt(JSON.stringify(row["card"]).length(), 600)


# ---------------------------------------------------------------- the page and the controls

func _seed_cache(n: int) -> void:
	var f: Dictionary = FriendsRules.ensure(ProfileSave.profile)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var list: Array = []
	for i: int in n:
		list.append({"code": FriendsRules.make_code(rng), "name": "Friend %02d" % i, "card": {"rank": 1 + i}})
	f["cache"]["friends"] = list
	f["cache"]["incoming"] = [{"code": FriendsRules.make_code(rng), "name": "Asker", "card": {}}]
	f["cache"]["outgoing"] = [{"code": FriendsRules.make_code(rng), "name": "Asked", "card": {}}]
	f["cache"]["blocked"] = [{"code": FriendsRules.make_code(rng), "name": "Pest"}]
	(f["settings"] as Dictionary)["online"] = false   # the page then shows the cache and calls nothing


func test_the_page_builds_every_tab_from_the_cache() -> void:
	_seed_cache(40)
	ProfileSave.profile["recent_squad"] = [
		LobbyRules.mate_entry("Mate", PlayerIdentity.sanitize({"friend_code": "DFGHJKMNP"}), "wren", "map00_crossroads", "2026-12-09"),
		LobbyRules.mate_entry("Oldtimer", {}, "peg", "map01_kaltenbrunn", "2026-11-01")]
	var served: int = MockFriendsService.table().calls.size()
	var page: MenuFriends = MenuFriends.new()
	add_child_autofree(page)
	await wait_frames(3)
	assert_eq(Friends.friends.size(), 40, "the hub read the swapped profile's cache")
	assert_eq(page.content.get_child_count(), 41, "40 rows and the foot")
	assert_not_null(page.content.get_node_or_null("Friend_%s/Remove" % str(Friends.sorted_friends()[0]["code"])))
	assert_string_contains((page.header.get_node("Status") as Label).text, "Online features are off")
	for t: Array in MenuFriends.TABS:
		page._set_tab(str(t[0]))
		await wait_frames(1)
		assert_gt(page.content.get_child_count(), 1, "tab %s has content" % t[0])
	page._set_tab("requests")
	await wait_frames(1)
	assert_not_null(page.content.find_child("Accept", true, false))
	assert_not_null(page.content.find_child("Cancel", true, false))
	assert_not_null(page.content.find_child("Unblock", true, false))
	page._set_tab("recent")
	await wait_frames(1)
	assert_not_null(page.content.get_node_or_null("Recent1_DFGHJKMNP/Add"), "a squadmate with a code: one press")
	assert_null(page.content.get_node_or_null("Recent2_/Add"), "one without: no button")
	page._set_tab("add")
	await wait_frames(1)
	assert_not_null(page.content.find_child("CodeField", true, false))
	for sw: String in ["Online", "AppearOffline", "OpenJoin"]:
		assert_not_null(page.content.get_node_or_null(sw), "the %s switch" % sw)
	assert_eq(MockFriendsService.table().calls.size(), served, "online off: opening the page called nothing")
	# remove asks first
	page._set_tab("friends")
	await wait_frames(1)
	var code: String = str(Friends.sorted_friends()[0]["code"])
	(page.content.get_node("Friend_%s/Remove" % code) as Button).pressed.emit()
	await wait_frames(1)
	assert_not_null(page.content.get_node_or_null("Friend_%s/Yes" % code), "Remove asks first")
	(page.content.get_node("Friend_%s/No" % code) as Button).pressed.emit()
	await wait_frames(1)
	assert_not_null(page.content.get_node_or_null("Friend_%s/Remove" % code))


func test_the_strip_and_the_toast() -> void:
	assert_eq(FriendsStrip.label_for(false, 0, 0, 0), "Friends")
	assert_eq(FriendsStrip.label_for(true, 3, 0, 0), "3 friends online")
	assert_eq(FriendsStrip.label_for(true, 0, 2, 1), "No friends online  ·  2 requests  ·  1 invite")
	_seed_cache(5)
	var strip: FriendsStrip = FriendsStrip.new()
	add_child_autofree(strip)
	await wait_frames(2)
	var opened: Array = []
	strip.open_requested.connect(func() -> void: opened.append(1))
	(strip.get_node("Open") as Button).pressed.emit()
	assert_eq(opened.size(), 1, "pressing it asks for the page")
	assert_eq((strip.get_node("Open") as Button).text, "Friends", "online off: just the word")
	# with friends online it says how many and shows the first few cards
	(Friends.prof()["settings"] as Dictionary)["online"] = true
	Friends.prof()["id"] = "x"
	Friends.prof()["secret"] = _secret(3)
	for i: int in 4:
		Friends.presence[str(Friends.friends[i]["code"])] = {"code": Friends.friends[i]["code"], "status": "menu"}
	strip.refresh()
	assert_eq((strip.get_node("Open") as Button).text, "4 friends online  ·  1 request")
	assert_eq(strip.get_node("Cards").get_child_count(), int(FriendsRules.ui_cfg()["strip_cards"]))
	# the toast: in the menus only
	var toast: InviteToast = InviteToast.new()
	add_child_autofree(toast)
	await wait_frames(1)
	var inv: Dictionary = {"code": str(Friends.friends[0]["code"]), "name": "Friend 00", "card": Friends.friends[0]["card"], "lobby": "KXMRTA",
		"map": "map00_crossroads"}
	GameState.phase = GameState.Phase.PLAYING
	Friends.invites = [inv]
	Friends.invite_received.emit(inv)
	assert_eq(toast.current, {}, "nothing pops up over a match in play")
	assert_null(toast.get_node_or_null("Root"))
	assert_eq(Friends.invites.size(), 1, "it waits in the list")
	GameState.phase = GameState.Phase.MENU
	Friends.invite_received.emit(inv)
	assert_eq(toast.current, inv)
	assert_string_contains((toast.get_node("Root/Toast").find_child("Line", true, false) as Label).text, "Friend 00 invited you to Crossroads Inn")
	(Friends.prof()["settings"] as Dictionary)["online"] = false   # (so Dismiss calls nothing here)
	(toast.get_node("Root/Toast").find_child("Dismiss", true, false) as Button).pressed.emit()
	assert_eq(toast.current, {})
	assert_eq(Friends.invites.size(), 0, "Dismiss takes it off the list")
	Friends.presence = {}


func test_the_lobby_invite_list() -> void:
	_seed_cache(3)
	var saved: Array = [Lobbies.state, Net.mode, Net.lobby, Net.in_match]
	var list: FriendsInviteList = FriendsInviteList.new()
	add_child_autofree(list)
	await wait_frames(1)
	assert_eq(list.get_child_count(), 0, "outside a lobby it shows nothing")
	Lobbies.state = LobbyService.State.IN_LOBBY
	Net.mode = Net.Mode.HOST
	Net.lobby = {"code": "KXMRTA", "map_id": "map00_crossroads"}
	Net.in_match = false
	(Friends.prof()["settings"] as Dictionary)["online"] = true
	Friends.prof()["id"] = "x"
	Friends.prof()["secret"] = _secret(3)
	var here: String = str(Friends.friends[0]["code"])
	var away: String = str(Friends.friends[1]["code"])
	Friends.presence = {here: {"code": here, "status": "lobby", "lobby": "KXMRTA"}, away: {"code": away, "status": "menu", "lobby": ""}}
	list.refresh()
	assert_null(list.get_node_or_null("InviteRow_%s" % here), "a friend already in this lobby is not offered")
	assert_not_null(list.get_node_or_null("InviteRow_%s/Invite" % away))
	assert_null(list.get_node_or_null("InviteRow_%s" % str(Friends.friends[2]["code"])), "an offline friend is not offered")
	assert_not_null(list.get_node_or_null("OpenFriends"))
	Friends.presence = {}
	(Friends.prof()["settings"] as Dictionary)["online"] = false
	Lobbies.state = saved[0]
	Net.mode = saved[1]
	Net.lobby = saved[2]
	Net.in_match = saved[3]
