extends Node
## Headless friends smoke (UPDATE 30, T-398): two clients against the mock friends service (the MockSignalServer's
## friends tables + relay, in this process; no internet, nothing of the live service), player A through the real
## Friends page and the `Friends` autoload, player B a second FriendsService with its own profile. Steps, each a
## "[friends] CHECK <name>: PASS" line:
##   code     opening the page gives A a friend code (shown in the header, with Copy); B gets one too
##   add      A types B's code (lower case, with dashes) on the Add tab and presses Send: "Request sent"; B sees the
##            request, A sees it under "Sent by you"
##   accept   B says yes: both lists hold the other; A's page shows B's row
##   online   B's row reads "In the menus"; the Friends tab counts 1 online; the strip says "1 friend online"
##   invite   A hosts a private lobby (the real LobbyService on the mock): B sees "In a lobby ... you can join";
##            A presses Invite on B's row: B gets the invite once, with A's lobby code and map; the code joins
##            that lobby in the table; A closes the lobby and the invite lapses
##   join     B hosts a lobby and invites A: the toast shows in A's menus; A presses Join on B's row: the page
##            closes and the LobbyService joins that code (the row lists A)
##   menu     the real main menu with the lead's wiring lines applied from outside: open_screen(MenuFriends), Join
##            on B's row: the Friends page makes way and the menu shows the lobby screen, joining
## Prints one RESULT line. Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_friends.tscn

const TIMEOUT_S: float = 150.0

var _fails: PackedStringArray = []
var _t: float = 0.0
var _checks: int = 0


func _ready() -> void:
	if get_parent() != get_tree().root or name != "FriendsSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_friends.gd") as GDScript).new() as Node
		d.name = "FriendsSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		return
	ProfileSave.path = "user://_qa_friends.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run()


func _process(delta: float) -> void:
	_t += delta
	if _t > TIMEOUT_S:
		_fail("timed out")
		_finish()


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[friends] FAIL: " + msg)


## A named check ("" = pass), printed as one CHECK line.
func _named(check_name: String, problems: PackedStringArray) -> void:
	_checks += 1
	if problems.is_empty():
		print("[friends] CHECK %s: PASS" % check_name)
	else:
		_fail("CHECK %s: FAIL (%s)" % [check_name, "; ".join(problems)])


func _wait(cond: Callable, seconds: float) -> bool:
	var left: float = seconds
	while not cond.call():
		if left <= 0.0:
			return false
		await get_tree().process_frame
		left -= get_process_delta_time()
	return true


## Waits for `cond`, asking hub `h` for a fresh list as often as the service allows (instead of its 20 s rhythm).
func _sync(h: FriendsService, cond: Callable, seconds: float = 15.0) -> bool:
	var left: float = seconds
	while not cond.call():
		if left <= 0.0:
			return false
		if not h._busy and h._since_call > 1.3:
			h._t = 0.0
		await get_tree().process_frame
		left -= get_process_delta_time()
	return true


func _frames(n: int = 3) -> void:
	for i: int in n:
		await get_tree().process_frame


func _line(page: MenuFriends, row: String) -> String:
	var l: Label = page.content.get_node_or_null(row + "/Text/Line") as Label
	return l.text if l != null else "(no row %s)" % row


func _press(root: Node, path: String) -> bool:
	var b: Button = root.get_node_or_null(path) as Button
	if b == null:
		b = root.find_child(path, true, false) as Button
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


func _run() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var port: int = rng.randi_range(30100, 30900)
	if Lobbies.use_mock(port, true) != OK:
		_fail("mock server on %d" % port)
		_finish()
		return
	var lobbies: MockLobbyBackend = Lobbies.mock_server.backend
	var table: MockFriendsBackend = Lobbies.mock_server.friends
	Lobbies.set_display_name("Hosty")
	GameState.character_id = &"dutch"
	var bad: PackedStringArray = []

	# ---- code: the page wakes the hub, the hub gets a code
	print("[friends] code")
	var toast: InviteToast = InviteToast.new()
	add_child(toast)
	var strip: FriendsStrip = FriendsStrip.new()
	add_child(strip)
	if Friends.calls.size() > 0 or table.calls.size() > 0:
		bad.append("the hub called before any online feature was used")
	var page: MenuFriends = MenuFriends.new()
	add_child(page)
	if not await _wait(func() -> bool: return Friends.is_registered() and Friends.status == FriendsService.Status.OK, 15.0):
		bad.append("A never got a friend code (status %d, error '%s')" % [Friends.status, Friends.last_error])
	await _frames()
	var shown: Label = page.header.get_node_or_null("MyCode/Code") as Label
	if shown == null or shown.text != Friends.my_code_text() or not FriendsRules.is_valid_code(Friends.my_code()):
		bad.append("the header shows '%s', the code is '%s'" % [shown.text if shown != null else "(nothing)", Friends.my_code_text()])
	if not _press(page.header, "MyCode/Copy") or Friends.last_copied != Friends.my_code_text():
		bad.append("Copy")
	var bo: FriendsService = FriendsService.new()
	bo.name = "Bo"
	bo.profile_override = ProfileSave.new_profile()
	bo.name_override = "Bo"
	bo.card_override = {"rank": 12}
	bo.state_override = {"status": "menu"}
	add_child(bo)
	bo.activate()
	if not await _wait(func() -> bool: return bo.is_registered() and bo.status == FriendsService.Status.OK, 15.0):
		bad.append("B never got a friend code")
	if bo.my_code() == Friends.my_code():
		bad.append("two players with one code")
	if JSON.stringify(table.players).contains(str(Friends.prof()["secret"])):
		bad.append("the table holds a secret")
	_named("code", bad)
	if not _fails.is_empty():
		_finish()
		return

	# ---- add: through the page's Add tab
	print("[friends] add")
	bad = []
	page._set_tab("add")
	await _frames()
	var field: LineEdit = page.content.find_child("CodeField", true, false) as LineEdit
	if field == null:
		bad.append("no code field")
	else:
		field.text = bo.my_code_text().to_lower()
		if not _press(page.content, "Send"):
			bad.append("no Send button")
	if not await _wait(func() -> bool: return Friends.last_notice.contains("Request sent to Bo"), 8.0):
		bad.append("the notice says '%s'" % Friends.last_notice)
	if not await _sync(bo, func() -> bool: return bo.incoming.size() == 1):
		bad.append("B never saw the request")
	elif str(bo.incoming[0]["code"]) != Friends.my_code() or str(bo.incoming[0]["name"]) != "Hosty":
		bad.append("B's request is from %s" % str(bo.incoming[0]))
	if not await _sync(Friends, func() -> bool: return Friends.outgoing.size() == 1):
		bad.append("A's list has no sent request")
	if not Friends.friends.is_empty() or not bo.friends.is_empty() or Friends.online_count() != 0:
		bad.append("a friendship before the yes")
	page._set_tab("requests")
	await _frames()
	if page.content.get_node_or_null("Outgoing_%s/Cancel" % bo.my_code()) == null:
		bad.append("the Requests tab does not list it under Sent by you")
	_named("add", bad)

	# ---- accept
	print("[friends] accept")
	bad = []
	bo.accept(Friends.my_code())
	if not await _wait(func() -> bool: return bo.last_notice.contains("now friends"), 8.0):
		bad.append("B's notice says '%s'" % bo.last_notice)
	if not await _sync(bo, func() -> bool: return bo.friends.size() == 1 and bo.incoming.is_empty()):
		bad.append("B's list")
	if not await _sync(Friends, func() -> bool: return Friends.friends.size() == 1 and Friends.outgoing.is_empty()):
		bad.append("A's list")
	page._set_tab("friends")
	await _frames()
	var row: String = "Friend_%s" % bo.my_code()
	if page.content.get_node_or_null(row) == null:
		bad.append("the page has no row for B")
	var cached: Array = Friends.prof()["cache"]["friends"]
	if cached.size() != 1 or str((cached[0] as Dictionary).get("name", "")) != "Bo":
		bad.append("the profile's cache")
	_named("accept", bad)

	# ---- online
	print("[friends] online")
	bad = []
	if not await _sync(Friends, func() -> bool: return Friends.online_count() == 1):
		bad.append("A does not see B online")
	await _frames()
	if _line(page, row) != "In the menus":
		bad.append("B's row reads '%s'" % _line(page, row))
	var tab: Button = page.header.get_node_or_null("Tabs/Tab_friends") as Button
	if tab == null or not tab.text.contains("(1 online)"):
		bad.append("the tab reads '%s'" % (tab.text if tab != null else "(none)"))
	if (strip.get_node("Open") as Button).text != "1 friend online" or strip.get_node("Cards").get_child_count() != 1:
		bad.append("the strip reads '%s'" % (strip.get_node("Open") as Button).text)
	if page.content.get_node_or_null(row + "/Invite") != null or page.content.get_node_or_null(row + "/Join") != null:
		bad.append("Invite or Join offered with no lobby anywhere")
	_named("online", bad)

	# ---- invite: A hosts, B is invited
	print("[friends] invite")
	bad = []
	var got: Array = []
	bo.invite_received.connect(func(inv: Dictionary) -> void: got.append(inv))
	Lobbies.create("map00_crossroads", false, "", 4, false)
	if not await _wait(func() -> bool: return Lobbies.state == LobbyService.State.IN_LOBBY and Net.is_online(), 12.0):
		bad.append("A's lobby never opened (state %d)" % Lobbies.state)
	var code: String = str(Lobbies.current.get("code", ""))
	if not await _sync(bo, func() -> bool: return FriendsRules.joinable(bo.presence_of(Friends.my_code())), 20.0):
		bad.append("B sees A as '%s'" % FriendsRules.presence_text(bo.presence_of(Friends.my_code())))
	elif str(bo.presence_of(Friends.my_code())["lobby"]) != code \
			or FriendsRules.presence_text(bo.presence_of(Friends.my_code())) != "In a lobby  ·  Crossroads Inn  ·  1 of 4  ·  you can join":
		bad.append("B sees A as '%s' (%s)" % [FriendsRules.presence_text(bo.presence_of(Friends.my_code())), str(bo.presence_of(Friends.my_code()))])
	if not await _sync(Friends, func() -> bool: return Friends.online_count() == 1):
		bad.append("B went offline for A")
	await _frames()
	if not _press(page.content, row + "/Invite"):
		bad.append("no Invite button on B's row")
	if not await _wait(func() -> bool: return Friends.last_notice.contains("Invite sent to Bo"), 8.0):
		bad.append("the notice says '%s'" % Friends.last_notice)
	if not await _sync(bo, func() -> bool: return bo.invites.size() == 1):
		bad.append("the invite never reached B")
	else:
		var inv: Dictionary = bo.invites[0]
		if str(inv["lobby"]) != code or str(inv["code"]) != Friends.my_code() or str(inv["map"]) != "map00_crossroads" or str(inv["name"]) != "Hosty":
			bad.append("the invite is %s" % str(inv))
		var j: Dictionary = lobbies.join(str(inv["lobby"]), {"name": "Bo", "character": "peg"}, Lobbies.mock_server.now())
		if not bool(j["ok"]):
			bad.append("the invite's code does not join: %s" % str(j["error"]))
	await _sync(bo, func() -> bool: return false, 2.8)   # two more heartbeats: the same invite is not announced again
	if got.size() != 1:
		bad.append("the invite was announced %d times" % got.size())
	Lobbies.leave()
	if not await _sync(bo, func() -> bool: return bo.invites.is_empty(), 20.0):
		bad.append("the invite outlived its lobby")
	_named("invite", bad)

	# ---- join: B hosts and invites, A joins from the page
	print("[friends] join")
	bad = []
	var started: Array = []
	Friends.join_started.connect(func(c: String) -> void: started.append(c))
	lobbies.create({"code": "KXMRTB", "map_id": "map01_kaltenbrunn", "is_public": false, "host_name": "Bo", "max_players": 4,
		"players": [{"name": "Bo", "character": "peg"}]}, "b".repeat(32), Lobbies.mock_server.now())
	bo.state_override = {"status": "lobby", "map": "map01_kaltenbrunn", "players": 1, "slots": 4, "lobby": "KXMRTB"}
	if not await _sync(bo, func() -> bool: return str((table.players[str(bo.prof()["id"])] as Dictionary)["status"]) == "lobby"):
		bad.append("B's heartbeat never said it is in a lobby")
	if not await _sync(Friends, func() -> bool: return FriendsRules.joinable(Friends.presence_of(bo.my_code())), 20.0):
		bad.append("A sees B as '%s'" % FriendsRules.presence_text(Friends.presence_of(bo.my_code())))
	bo.invite(Friends.my_code())
	if not await _sync(Friends, func() -> bool: return Friends.invites.size() == 1, 20.0):
		bad.append("B's invite never reached A (B: '%s')" % bo.last_notice)
	await _frames()
	var said: Label = toast.find_child("Line", true, false) as Label
	if toast.current.is_empty() or said == null or said.text != "Bo invited you to Kaltenbrunn":
		bad.append("the toast reads '%s'" % (said.text if said != null else "(no toast)"))
	if page.content.get_node_or_null("Invite_%s/Join" % bo.my_code()) == null:
		bad.append("the page does not list the invite")
	if (strip.get_node("Open") as Button).text != "1 friend online  ·  1 invite":
		bad.append("the strip reads '%s'" % (strip.get_node("Open") as Button).text)
	if _line(page, row) != "In a lobby  ·  Kaltenbrunn  ·  1 of 4  ·  you can join":
		bad.append("B's row reads '%s'" % _line(page, row))
	if not _press(page.content, row + "/Join"):
		bad.append("no Join button on B's row")
	if started != ["KXMRTB"]:
		bad.append("join_started gave %s" % str(started))
	if Lobbies.state != LobbyService.State.JOINING:
		bad.append("the lobby service is in state %d, not joining" % Lobbies.state)
	if not await _wait(func() -> bool: return ((lobbies.rows.get("KXMRTB", {}) as Dictionary).get("players", []) as Array).size() == 2, 8.0):
		bad.append("B's lobby row does not list A")
	await _frames(40)
	if is_instance_valid(page) and page.is_inside_tree() and not page.is_queued_for_deletion():
		bad.append("the Friends page stayed open over the lobby")
	Lobbies.leave()
	_named("join", bad)

	# ---- menu: the lines the main menu gets (docs/u30/t398_friends.md "Lines for the lead"), applied from outside
	print("[friends] menu")
	bad = []
	await _wait(func() -> bool: return Lobbies.state == LobbyService.State.IDLE, 5.0)
	var menu: Control = (load("res://gravelight/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	get_tree().root.add_child(menu)
	await _frames(10)
	Friends.join_started.connect(func(_c: String) -> void:
		var cur: MenuScreen = menu.get("_screen") as MenuScreen
		if cur is MenuLobby:
			return
		if cur != null and is_instance_valid(cur):
			cur.close()
		menu.call("open_screen", MenuLobby))
	var page2: MenuFriends = menu.call("open_screen", MenuFriends) as MenuFriends
	if page2 == null:
		bad.append("open_screen(MenuFriends) gave no page")
	else:
		if not await _sync(Friends, func() -> bool: return FriendsRules.joinable(Friends.presence_of(bo.my_code())), 20.0):
			bad.append("B is not joinable any more")
		await _frames()
		if not _press(page2.content, row + "/Join"):
			bad.append("no Join button on B's row in the menu's page")
		await _frames(4)
		if not (menu.get("_screen") is MenuLobby):
			bad.append("the main menu did not bring up the lobby screen")
		if Lobbies.state != LobbyService.State.JOINING:
			bad.append("the lobby service is in state %d, not joining" % Lobbies.state)
	Lobbies.leave()
	_named("menu", bad)
	menu.queue_free()
	await _frames()
	_finish()


func _finish() -> void:
	set_process(false)
	if Net.is_online():
		Net.leave("")
	print("[friends] RESULT: %s (%d checks)" % ["PASS" if _fails.is_empty() else "FAIL (%d)" % _fails.size(), _checks])
	get_tree().quit(0 if _fails.is_empty() else 1)
