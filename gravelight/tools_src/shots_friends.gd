extends Node
## UPDATE 30 (T-398) captures: the Friends page over the live main menu with 0, 3 and 40 friends, its other tabs,
## and the three controls (the strip, the invite toast, the lobby's Invite list) on a plain backdrop. Everything
## runs on the in-memory mock (MockFriendsService): nothing of the live service, a `_qa_` profile.
##   friends_0  friends_3  friends_40  requests  recent  add  controls
## Rendered runs only through WSL + Xvfb, one at a time under the render lock (docs/u30/WORKER_RULES.md):
##   sh tools/wsl_godot.sh --res=1920x1080 --path . res://gravelight/tools_src/shots_friends.tscn -- --out=<dir> [--only=friends_0,add] [--suffix=_720]
## Headless (no PNGs; builds every state and prints what it would save):
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/shots_friends.tscn

const MENU: String = "res://gravelight/ui/main_menu.tscn"
const NAMES: PackedStringArray = ["Marta", "Olek", "Suse", "Henrik", "Jo", "Wanda", "Piet", "Ilse", "Tomek", "Greta", "Anselm", "Rosa",
	"Kasimir", "Lotte", "Emil", "Hanne", "Bruno", "Dorle", "Fritz", "Agnes", "Karol", "Mina", "Otto", "Vera", "Ludek", "Tilda", "Arno",
	"Jadwiga", "Rolf", "Elsa", "Willem", "Zofia", "Kurt", "Maren", "Pavel", "Edda", "Gustav", "Lena", "Mirek", "Trude"]
const TAGS: PackedStringArray = ["", "INN", "", "KB", "", "", "NOVA", "", "OWL", ""]

var _out: String = "res://morning/screenshots/u30/friends"
var _only: PackedStringArray = []
var _suffix: String = ""
var _saved: int = 0
var _menu: Control = null
var _headless: bool = false
var _table: MockFriendsBackend = null
var _people: Array = []   # {id, secret, code, state}
var _fails: PackedStringArray = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a.begins_with("--suffix="):
			_suffix = a.substr(9)
	if not _out.begins_with("res://") and not _out.is_absolute_path():
		_out = "res://" + _out
	_headless = DisplayServer.get_name() == "headless"
	if not _headless:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_shots_friends_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shots_friends_settings.cfg"
	get_tree().create_timer(1500.0).timeout.connect(func() -> void:
		print("[shots_friends] RESULT: FAIL (timeout)")
		get_tree().quit(2))
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never hold the mouse


func _want(key: String) -> bool:
	return _only.is_empty() or _only.has(key)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Real seconds, at least `min_frames` frames (software GL draws a few frames a second).
func _settle(secs: float, min_frames: int = 4) -> void:
	var t0: int = Time.get_ticks_msec()
	var f: int = 0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0) or f < min_frames:
		await get_tree().process_frame
		f += 1


func _shot(name_: String) -> void:
	if _headless:
		print("[shots_friends] (headless) would save %s" % name_)
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(_out.path_join(name_ + _suffix + ".png"))
	img.save_png(path)
	_saved += 1
	print("[shots_friends] saved ", path)


func _now() -> float:
	return MockLobbyService.now()


func _card(i: int) -> Dictionary:
	var cards: Array = Cosmetics.rows("calling_card")
	var emblems: Array = Cosmetics.rows("emblem")
	var titles: Array = Cosmetics.rows("title")
	return PlayerIdentity.lobby_card(PlayerIdentity.sanitize({"tag": TAGS[i % TAGS.size()], "rank": 1 + (i * 7) % 50, "prestige": (i % 5) if i % 3 == 0 else 0,
		"card": {"bg": str((cards[(i * 5) % cards.size()] as Dictionary).get("id", "")),
			"emblem": str((emblems[(i * 3) % emblems.size()] as Dictionary).get("id", "")),
			"title": str((titles[(i * 2) % titles.size()] as Dictionary).get("id", ""))}}))


## A fresh service and a fresh profile that already has its friend code, `n` friends (about a third online, doing
## different things), and for `extras` two requests in, one out, one block and three recent squadmates.
func _seed(n: int, extras: bool) -> void:
	MockLobbyService.shared = MockLobbyBackend.new()
	_table = MockFriendsService.reset()
	for k: String in ["registers_per_min_all", "registers_per_ip_hour", "registers_per_ip_day", "requests_per_min", "requests_per_day"]:
		_table.lim[k] = 100000
	_people = []
	var prof: Dictionary = ProfileSave.new_profile()
	var f: Dictionary = FriendsRules.ensure(prof)
	f["secret"] = FriendsRules.make_secret()
	var me: Dictionary = _table.register(str(f["secret"]), "Dutch", {}, _now())["result"]
	f["id"] = me["id"]
	f["code"] = me["code"]
	ProfileSave.profile = prof
	Lobbies.set_display_name("Dutch")
	var lobbies: MockLobbyBackend = MockLobbyService.table()
	for i: int in n + (5 if extras else 0):
		var secret: String = "%064d" % (i + 1)
		var r: Dictionary = _table.register(secret, NAMES[i % NAMES.size()], _card(i), _now())["result"]
		var p: Dictionary = {"id": r["id"], "code": r["code"], "secret": secret, "state": {}}
		if i < n:
			_table.request(p["id"], secret, str(f["code"]), _now())
			_table.accept(str(f["id"]), str(f["secret"]), str(p["code"]), _now())
			var online: bool = i % 3 == 0 or n <= 3
			if online:
				match (i / 3) % 4 if n > 3 else i:
					0:
						var code: String = "KXMRT" + "BCDFGHJKLMNPQRSTVWXZ"[i % 20]
						lobbies.create({"code": code, "map_id": "map00_crossroads", "is_public": false, "host_name": NAMES[i % NAMES.size()],
							"max_players": 4, "players": [{"name": "a"}, {"name": "b"}]}, "%032d" % (i + 1), _now())   # (one open lobby per host token)
						p["state"] = {"status": "lobby", "map": "map00_crossroads", "players": 2, "slots": 4, "lobby": code, "next_s": 120}
					1:
						p["state"] = {"status": "match", "map": "map01_kaltenbrunn", "round": 7 + i, "players": 3, "slots": 4, "next_s": 120}
					2:
						p["state"] = {"status": "menu", "next_s": 120}
					_:
						p["state"] = {"status": "lobby", "map": "map02_totenhafen", "players": 4, "slots": 4, "next_s": 120}
		elif i < n + 2:
			_table.request(p["id"], secret, str(f["code"]), _now())                  # asks us
		elif i == n + 2:
			_table.request(str(f["id"]), str(f["secret"]), str(p["code"]), _now())  # we asked
		elif i == n + 3:
			_table.block(str(f["id"]), str(f["secret"]), str(p["code"]), true, _now())
		_people.append(p)
	if extras:
		var stranger: Dictionary = _people[n + 4]
		prof["recent_squad"] = [
			LobbyRules.mate_entry(NAMES[(n + 4) % NAMES.size()], PlayerIdentity.sanitize({"friend_code": stranger["code"], "tag": "OWL"}), "wren", "map00_crossroads", "2026-12-08"),
			LobbyRules.mate_entry(NAMES[0], PlayerIdentity.sanitize({"friend_code": (_people[0] as Dictionary)["code"]}), "peg", "map01_kaltenbrunn", "2026-12-07"),
			LobbyRules.mate_entry("Oldtimer", {}, "deacon", "map02_totenhafen", "2026-11-20")]
	Friends.prof()   # the hub notices the new profile


## The sample friends report in again (so they stay online however long a software frame takes), then our own
## heartbeat: waits until the hub has the list and `online` friends.
func _refresh(friends_n: int) -> void:
	var want_online: int = 0
	for p: Dictionary in _people:
		if not (p["state"] as Dictionary).is_empty():
			_table.beat(str(p["id"]), str(p["secret"]), p["state"], "", _now())
			want_online += 1
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000:
		if Friends.status == FriendsService.Status.OK and Friends.friends.size() == friends_n and Friends.online_count() == want_online:
			break
		if not Friends._busy and Friends._since_call > 1.3:
			Friends._t = 0.0
		await get_tree().process_frame
	if Friends.friends.size() != friends_n or Friends.online_count() != want_online:
		_fails.append("%d friends / %d online, wanted %d / %d (status %d %s)" % [Friends.friends.size(), Friends.online_count(), friends_n,
			want_online, Friends.status, Friends.last_error])
	await _settle(0.6)


func _page(tab: String) -> MenuFriends:
	var cur: MenuScreen = _menu.get("_screen") as MenuScreen
	if cur != null and is_instance_valid(cur):
		cur.close()
		await _settle(0.6)
	var page: MenuFriends = _menu.call("open_screen", MenuFriends) as MenuFriends
	if page == null:
		_fails.append("the main menu did not open the page")
		return null
	await _frames(2)
	if tab != "friends":
		page._set_tab(tab)
	return page


func _run() -> void:
	Lobbies.use_mock(0)
	_menu = (load(MENU) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_menu)
	get_tree().current_scene = _menu
	await _settle(6.0, 8)
	for n: int in [0, 3, 40]:
		var key: String = "friends_%d" % n
		if not _want(key):
			continue
		_seed(n, false)
		var page: MenuFriends = await _page("friends")
		await _refresh(n)
		await _settle(1.0)
		print("[shots_friends] %s: %d rows, status '%s'" % [key, page.content.get_child_count() - 1 if page != null else -1, Friends.status_line()])
		await _shot(key)
	if _want("requests") or _want("recent") or _want("add"):
		_seed(3, true)
		for tab: String in ["requests", "recent", "add"]:
			if not _want(tab):
				continue
			await _page(tab)
			await _refresh(3)
			await _settle(1.0)
			await _shot(tab)
	if _want("controls"):
		await _controls()
	var cur: MenuScreen = _menu.get("_screen") as MenuScreen
	if cur != null and is_instance_valid(cur):
		cur.close()
	print("[shots_friends] %d screenshots in %s" % [_saved, ProjectSettings.globalize_path(_out)])
	print("[shots_friends] RESULT: %s" % ("PASS" if _fails.is_empty() else "FAIL (%s)" % "; ".join(_fails)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit(0 if _fails.is_empty() else 1)


## The three controls as they come, on a plain panel over the menu: the strip (both layouts), the lobby's Invite
## list (with a stand-in lobby) and the toast.
func _controls() -> void:
	_seed(40, false)
	var cur: MenuScreen = _menu.get("_screen") as MenuScreen
	if cur != null and is_instance_valid(cur):
		cur.close()
		await _settle(0.6)
	Friends.activate()
	await _refresh(40)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	get_tree().root.add_child(layer)
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MenuKit.apply_theme(root)
	layer.add_child(root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.04, 0.9)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var col: VBoxContainer = VBoxContainer.new()
	col.position = Vector2(40, 30)
	col.custom_minimum_size = Vector2(1100, 0)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	col.add_child(MenuKit.label("FriendsStrip.new()", 16, MenuKit.DIM))
	col.add_child(FriendsStrip.new())
	col.add_child(MenuKit.label("FriendsStrip.new(true)", 16, MenuKit.DIM))
	var stacked: FriendsStrip = FriendsStrip.new(true)
	stacked.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(stacked)
	col.add_child(MenuKit.label("FriendsInviteList.new()  (in a lobby)", 16, MenuKit.DIM))
	var saved: Array = [Lobbies.state, Net.mode, Net.lobby, Net.in_match]
	Lobbies.state = LobbyService.State.IN_LOBBY
	Net.mode = Net.Mode.HOST
	Net.lobby = {"code": "QWRTYP", "map_id": "map00_crossroads"}
	Net.in_match = false
	var list: FriendsInviteList = FriendsInviteList.new()
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1100, 420)
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var toast: InviteToast = InviteToast.new()
	get_tree().root.add_child(toast)
	var from: Dictionary = Friends.sorted_friends()[0]
	var inv: Dictionary = {"code": from["code"], "name": from["name"], "card": from["card"], "lobby": "KXMRTB", "map": "map00_crossroads"}
	Friends.invites = [inv]
	Friends.invite_received.emit(inv)
	Friends.friends_changed.emit()
	await _settle(1.2)
	print("[shots_friends] controls: strip '%s', %d invite rows, toast %s" % [(stacked.get_node("Open") as Button).text,
		list.get_child_count(), "up" if not toast.current.is_empty() else "MISSING"])
	if toast.current.is_empty():
		_fails.append("no toast")
	await _shot("controls")
	Lobbies.state = saved[0]
	Net.mode = saved[1]
	Net.lobby = saved[2]
	Net.in_match = saved[3]
	Friends.invites = []
	toast.queue_free()
	layer.queue_free()
	await _frames(2)
