extends Node
## UPDATE 30 (T-397), the menus' looking pass: one frame of every screen and state a player passes on the way into a
## co-op lobby, so the menus are judged from pictures and the same cameras are shot again after each change.
##   00_hub                                  the Terms & Conditions hub (the first screen)
##   01_main 02_play 03_extras 04_quit       the CLAUDE ZOMBIES column and its sub-columns
##   10_coop_name 11_coop_home 12_coop_home_error 14_coop_create 15/16/17_coop_browse_0/3/30 18_coop_join
##   19_coop_lan 20_coop_busy                Co-op's pages (the mock lobby service; nothing leaves the machine)
##   21_room_1 22_room_2 23_room_4 24_room_client 25_play_again
##                                           the lobby room with fake peers: alone with bots, two players, four with
##                                           a long name, the longest map name, the vote and tags; a client's view
##   30_solo 31_loadout 32_customize 33_collection 34_stats 35_challenges 36_settings
##                                           one frame each of the pages reached from the column (the shared pieces)
## A `_qa_` profile with a rank, a card, a squad tag and recent squadmates; the owner's save is never opened.
## Rendered runs only through WSL + Xvfb, one at a time under the render lock:
##   sh tools/wsl_godot.sh --res=1920x1080 --path . res://gravelight/tools_src/shots_front_door.tscn -- --out=morning/screenshots/u30/menus/before
##   sh tools/wsl_godot.sh --res=1280x720 --path . res://gravelight/tools_src/shots_front_door.tscn -- --out=... --suffix=_720
## `--only=hub,main,coop,room,pages` picks groups; `--slots` shows the labelled places kept for Friends and the Store;
## `--safe` leaves out the four-player room (23, 24): for the frames of the menus as they were before T-397, where
## that page came out wider than the screen and MenuKit.keep_centred recursed without end (a stack overflow a frame).
## Headless it builds every screen and saves nothing (a quick check that each one still builds).

const MENU: String = "res://gravelight/ui/main_menu.tscn"
const HUB: String = "res://ui/main_menu.tscn"
const MOCK_PORT: int = 47397
const LONG_NAME: String = "Maximilian Wolfeschlegel"      # 24 characters: the longest a lobby name may be
const LONG_MAP: String = "map04a_thalbach"                # "Fernflug — Act I: Werk Thalbach": the longest map name
const HOSTS: PackedStringArray = ["Peg", "Wren", "Tomas", "Ilse", "Bruno", "Marta", "Karol", "Anke", "Viktor", "Lena"]
const SURVIVORS: PackedStringArray = ["dutch", "peg", "tomas", "wren"]

var _out: String = "res://morning/screenshots/u30/menus/before"
var _only: PackedStringArray = []
var _suffix: String = ""
var _slots: bool = false
var _safe: bool = false   # no four-player room (before T-397 that page was wider than the screen and its layout looped)
var _saved: PackedStringArray = []
var _menu: Control = null
var _headless: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a.begins_with("--suffix="):
			_suffix = a.substr(9)
		elif a == "--slots":
			_slots = true
		elif a == "--safe":
			_safe = true
	if not _out.begins_with("res://") and not _out.is_absolute_path():
		_out = "res://" + _out
	_headless = DisplayServer.get_name() == "headless"
	if not _headless:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_shots_front_door_profile.json"
	ProfileSave.profile = demo_profile()
	GLSettings.path = "user://_qa_shots_front_door_settings.cfg"
	Settings.path = "user://_qa_shots_front_door_core.cfg"
	if _slots:   # (before T-397 the kit has no such switch: nothing happens)
		(load("res://gravelight/ui/menu_kit.gd") as GDScript).set("show_slots", true)
	get_tree().create_timer(1700.0).timeout.connect(func() -> void:
		print("[shots_front_door] RESULT: FAIL (timeout)")
		get_tree().quit(2))
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never hold the mouse


## A profile a few weeks into the game: a rank, maps open, best rounds, a card with a title and a squad tag, and
## people played with before (so the browser can mark a host).
static func demo_profile() -> Dictionary:
	var p: Dictionary = ProfileSave.new_profile()
	p["maps_unlocked"] = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", "map04a_thalbach"]
	p["best_round"] = {"map00_crossroads": 23, "map01_kaltenbrunn": 14, "map02_totenhafen": 6}
	p["eggs_done"] = {"map00_radio": true}
	p["xp"] = 42000
	p["rank"] = ProfileSave.rank_for_xp(42000, ProfileSave.curve())   # (the game keeps the two in step; the card reads this one)
	p["display_name"] = "Dutch"
	var bot: Dictionary = PlayerIdentity.bot_identity(1, "dutch")
	var bc: Dictionary = bot.get("card", {})
	if p.get("equipped", null) is Dictionary:
		(p["equipped"] as Dictionary)["calling_card"] = str(bc.get("bg", ""))
		(p["equipped"] as Dictionary)["emblem"] = str(bc.get("emblem", ""))
	if p.get("card", null) is Dictionary:
		(p["card"] as Dictionary)["tag"] = "INN"
		(p["card"] as Dictionary)["title"] = str(bc.get("title", ""))
	var mates: Array = []
	for i: int in 3:
		var sv: String = SURVIVORS[(i + 1) % SURVIVORS.size()]
		mates.append(LobbyRules.mate_entry(HOSTS[i], PlayerIdentity.bot_identity(i + 2, sv), sv, "map00_crossroads", "2026-12-0%d" % (i + 1)))
	p["recent_squad"] = mates
	return p


func _want(key: String) -> bool:
	return _only.is_empty() or _only.has(key)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Real seconds, at least `min_frames` frames (software GL draws a few frames a second).
func _settle(secs: float, min_frames: int = 4) -> void:
	if _headless:
		await _frames(min_frames)
		return
	var t0: int = Time.get_ticks_msec()
	var f: int = 0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0) or f < min_frames:
		await get_tree().process_frame
		f += 1


func _shot(name_: String) -> void:
	if _headless:
		print("[shots_front_door] (headless) built %s" % name_)
		_saved.append(name_)
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(_out.path_join(name_ + _suffix + ".png"))
	img.save_png(path)
	_saved.append(path)
	print("[shots_front_door] saved ", path)


func _screen() -> MenuScreen:
	return _menu.get("_screen") as MenuScreen


func _close_screen() -> void:
	var s: MenuScreen = _screen()
	if s != null and is_instance_valid(s):
		s.close()
	await _settle(0.6)


func _open_page(kind: GDScript, name_: String, secs: float = 1.4) -> MenuScreen:
	var s: MenuScreen = _menu.call("open_screen", kind) as MenuScreen
	await _settle(secs, 6)
	await _shot(name_)
	return s


func _run() -> void:
	if _want("hub"):
		await _hub()
	_menu = (load(MENU) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_menu)
	get_tree().current_scene = _menu
	await _settle(6.0, 8)
	if _want("main"):
		await _shot("01_main")
		for pair: Array in [["play", "02_play"], ["extras", "03_extras"], ["quit", "04_quit"]]:
			_menu.call("show_column", str(pair[0]), true)
			await _settle(1.0)
			await _shot(str(pair[1]))
		_menu.call("show_column", "main", false)
		await _settle(0.5)
	if _want("coop") or _want("room"):
		await _coop()
	if _want("pages"):
		var mc: MenuScreen = await _open_page(MenuCharacter, "30_solo")
		if mc != null:
			await _close_screen()
		for pair: Array in [[MenuMuster, "31_loadout"], [MenuCustomize, "32_customize"], [MenuArchive, "33_collection"],
				[MenuStats, "34_stats"], [MenuChallenges, "35_challenges"], [MenuSettings, "36_settings"]]:
			await _open_page(pair[0] as GDScript, str(pair[1]))
			await _close_screen()
	print("[shots_front_door] %d frames in %s" % [_saved.size(), ProjectSettings.globalize_path(_out)])
	print("[shots_front_door] RESULT: PASS (%d)" % _saved.size())
	for p: String in [ProfileSave.path, GLSettings.path, Settings.path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	get_tree().quit(0)


## The Terms & Conditions hub with the CLAUDE ZOMBIES door under the focus.
func _hub() -> void:
	var hub: Control = (load(HUB) as PackedScene).instantiate() as Control
	get_tree().root.add_child(hub)
	get_tree().current_scene = hub
	await _settle(1.5, 6)
	var doors: Array = hub.get("doors")
	var buttons: Array = hub.get("_buttons")
	for i: int in doors.size():
		if str((doors[i] as Dictionary).get("id", "")) == "gl" and i < buttons.size():
			(buttons[i] as Button).grab_focus()
	await _settle(1.0, 6)
	await _shot("00_hub")
	hub.queue_free()
	await _frames(3)


# ================================================================== Co-op

func _coop() -> void:
	MockLobbyService.shared = MockLobbyBackend.new()
	Lobbies.use_mock(0)
	ProfileSave.profile.erase("display_name")   # the first visit asks for a name
	var lb: MenuLobby = _menu.call("open_screen", MenuLobby) as MenuLobby
	await _settle(1.2, 6)
	if lb == null:
		print("[shots_front_door] Co-op did not open")
		return
	if _want("coop"):
		await _shot("10_coop_name")
	Lobbies.set_display_name("Dutch")
	lb.call("_go", "home")
	await _settle(1.0, 6)
	if _want("coop"):
		await _shot("11_coop_home")
		lb.set("_status", LobbyService.friendly("network"))
		lb.rebuild()
		await _settle(0.8, 6)
		await _shot("12_coop_home_error")
		lb.set("_status", "")
		lb.call("_go", "create")
		await _settle(1.0, 6)
		await _shot("14_coop_create")
		for n: int in [0, 3, 30]:
			_seed_lobbies(n)
			lb.call("_go", "browse")
			await _settle(1.4, 8)
			await _shot("%d_coop_browse_%d" % [15 if n == 0 else (16 if n == 3 else 17), n])
		_seed_lobbies(0)
		lb.call("_go", "join")
		await _settle(1.0, 6)
		await _shot("18_coop_join")
		lb.call("_go", "lan")
		await _settle(1.0, 6)
		await _shot("19_coop_lan")
		lb.call("_go", "home")
		await _frames(2)
		Lobbies.state = LobbyService.State.SEARCHING
		lb.rebuild()
		await _settle(0.8, 6)
		await _shot("20_coop_busy")
		Lobbies.state = LobbyService.State.IDLE
		lb.call("_go", "home")
		await _settle(0.4)
	if _want("room"):
		await _room(lb)
	await _close_screen()
	Lobbies.stop_browsing()


## `n` public lobbies in the mock table: hosts with cards, different maps, fills and tags; the second is hosted by a
## recent squadmate, one is full, one carries the longest name and the longest map name.
func _seed_lobbies(n: int) -> void:
	var t: MockLobbyBackend = MockLobbyBackend.new()
	MockLobbyService.shared = t
	var maps: PackedStringArray = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", LONG_MAP]
	var tags: Array = [[], ["casual"], ["high_round"], ["egg_hunt", "casual"], ["campaign"], []]
	var now: float = MockLobbyService.now()
	for i: int in n:
		var host: String = HOSTS[i % HOSTS.size()] + ("" if i < HOSTS.size() else " %d" % (i / HOSTS.size() + 1))
		var map_id: String = maps[i % maps.size()]
		if i == 2:
			host = LONG_NAME
			map_id = LONG_MAP
		var players: Array = []
		var count: int = 4 if i == 4 else 1 + i % 3
		for k: int in count:
			var sv: String = SURVIVORS[(i + k) % SURVIVORS.size()]
			var row: Dictionary = {"pid": k + 1, "name": host if k == 0 else HOSTS[(i + k + 3) % HOSTS.size()], "character": sv, "ready": k == 0}
			if k == 0:
				row["card"] = PlayerIdentity.lobby_card(PlayerIdentity.bot_identity(i + 1, sv))
			players.append(row)
		var code: String = ""
		var num: int = i * 7919 + 100003   # six letters, a different code for every row
		for c: int in 6:
			code += LobbyService.CODE_ALPHABET[num % LobbyService.CODE_ALPHABET.length()]
			num /= LobbyService.CODE_ALPHABET.length()
		var token: String = ("%032x" % (i + 1)).right(32)
		var res: Dictionary = t.create({"code": code, "map_id": map_id, "is_public": true, "host_name": host, "players": players,
			"fill_bots": i % 2 == 0, "max_players": 4, "tags": tags[i % tags.size()]}, token, now - float(i))
		if not bool(res.get("ok", false)):
			print("[shots_front_door] lobby %d not stored: %s" % [i, res.get("error", "")])


func _fake_peer(pid: int, name_: String, survivor: String, ready: bool) -> void:
	var ident: Dictionary = PlayerIdentity.bot_identity(pid + 3, survivor)
	ident.erase("bot")
	Net.roster[pid] = {"peer": 100 + pid, "character": survivor, "ready": ready, "egg_slot": false, "name": name_, "identity": ident,
		"kits": {survivor: {"pistol": "m1911", "habits": []}}}
	Net.roster_changed.emit()


func _room(lb: MenuLobby) -> void:
	# a room needs a session: the mock relay on this machine (the table and the signalling on 127.0.0.1, as smoke_lobby)
	if Lobbies.use_mock(MOCK_PORT, true) != OK:
		print("[shots_front_door] the mock relay did not start on %d" % MOCK_PORT)
		return
	GameState.character_id = &"dutch"
	var code: String = Lobbies.create("map00_crossroads", true, "Dutch", 4, true)
	var t: float = 0.0
	while t < 10.0 and not Net.is_online():
		await get_tree().process_frame
		t += get_process_delta_time()
	print("[shots_front_door] room: code %s, online %s" % [code, Net.is_online()])
	if not Net.is_online():
		return
	lb.rebuild()
	await _settle(2.0, 10)
	await _shot("21_room_1")
	Lobbies.set_fill_bots(false)
	_fake_peer(2, "Peg", "peg", false)
	await _settle(2.0, 10)
	await _shot("22_room_2")
	_fake_peer(2, "Peg", "peg", true)
	if not _safe:
		_fake_peer(3, LONG_NAME, "deacon", true)
		_fake_peer(4, "Wren", "wren", false)
		Lobbies.set_map(LONG_MAP)
		Lobbies.toggle_tag("egg_hunt", true)
		Lobbies.toggle_tag("casual", true)
		Lobbies.set_classic(true)
		Lobbies.set_map_vote(true)
		await _settle(2.5, 12)
		await _shot("23_room_4")
		# a client's view of the same room (what a friend who joined sees): this peer as player 2, for one frame
		Net.mode = Net.Mode.CLIENT
		Net.local_pid = 2
		lb.rebuild()
		await _settle(1.5, 10)
		await _shot("24_room_client")
		Net.mode = Net.Mode.HOST
		Net.local_pid = 1
		lb.rebuild()
		await _frames(3)
	# the Play Again vote (the game-over screen shows this panel online)
	Net.play_again = {"open": true, "votes": {1: "again", 2: "again", 3: "lobby"}, "result": "", "left_ms": Time.get_ticks_msec() + 31000}
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.015, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	MenuKit.apply_theme(centre)
	layer.add_child(centre)
	centre.add_child(PlayAgainPanel.new())
	await _settle(1.0, 6)
	await _shot("25_play_again")
	layer.queue_free()
	Net.play_again = {}
	for pid: int in [2, 3, 4]:
		Net.roster.erase(pid)
	Lobbies.leave()
	await _settle(0.8)
	Lobbies.use_mock(0)
