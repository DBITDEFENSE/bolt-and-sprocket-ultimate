class_name MenuLobby
extends MenuScreen
## The co-op lobby screens (UPDATE 09 section 2b, C3/C7, T-138). Online play goes through the `Lobbies` service
## (Supabase lobbies + WebRTC, no ports opened); the old direct-IP host / join is the "LAN (direct IP)" page.
##
## Pages (each is one `_build_*` method so the menu restyle can reuse the logic):
##   name      the display name, asked once (kept in the profile)
##   home      Quick Match, Create Lobby, Browse, Join by code, Rejoin (after a drop), LAN, change name
##   create    map, public / private, players (2-4), bots fill empty slots
##   browse    the public lobbies (refreshed every 5 s), Join on each
##   join      type a 6-letter code
##   busy      creating / searching / connecting (Cancel)
##   room      the squad (each survivor once), ready check, the host's settings and Start; the join code
##   lan       direct IP host / join (ENet), then the same room
## Controller-navigable like every MenuKit page.
## UPDATE 22 section 6 (T-303): the room shows the squad standing in 3D (SquadLineup, the page's side panel: each
## survivor in their outfit with their Loadout pistol and camo, their card above, Ready raises the pistol and ticks
## the card), the host's settings panel (map, bots, public, Classic Rules, Easter Egg Mode, a starting round where
## the map allows one, the map vote, lobby tags), the map vote, Kick, and Copy invite (the code with a short line).
## Find a Game shows each lobby's tags and marks a lobby hosted by a recent squadmate's name; Quick Match can look
## for one tag. The rows and the lineup redraw on every roster change (Loadout and identity changes included).

## UPDATE 09 section 8 (T-145), dev launcher only. `--open=online` (or `open_request = "online"`, set in-process)
## makes the main menu open this screen at once; `--auto-host` creates a public lobby as soon as the screen is up and
## `--auto-join` goes to Browse. Each fires once per process, and only when the flag is given: normal play, the smokes
## and the tests never pass them.
static var open_request: String = ""
static var _auto_done: bool = false

var _page: String = "home"
var _status: String = ""
var _code_field: LineEdit
var _name_field: LineEdit
var _ip: LineEdit
var _create_map: String = LobbyService.DEFAULT_MAP
var _create_public: bool = true
var _create_slots: int = 4
var _create_bots: bool = true
var _create_tags: Array = []
var _qm_tag: String = ""            # T-303: Quick Match looks for this tag ("" = any)
var _lineup: SquadLineup = null     # T-303: the squad in 3D (the side panel, shown on the room page)
var _dirty: bool = false


## "online" when the lobby should open at once: the in-process request or `--open=online` in `args`.
static func open_mode(args: Array = []) -> String:
	if open_request != "":
		return open_request
	return "online" if args.has("--open=online") else ""


static func consume_open_request() -> bool:
	var m: String = open_mode(Array(OS.get_cmdline_user_args()) + Array(OS.get_cmdline_args()))
	open_request = ""
	return m == "online"


## "host", "join" or "" from the launch flags (`--auto-host` / `--auto-join`).
static func auto_mode(args: Array) -> String:
	if args.has("--auto-host"):
		return "host"
	if args.has("--auto-join"):
		return "join"
	return ""


func _init() -> void:
	super._init("Co-op")   # T-144: PLAY > ONLINE, T-267: reads CO-OP (LAN stays a page inside it)
	subtitle = "Up to four players. Host a game or join one: online with a code, or on your own network."


func _ready() -> void:
	if Net.last_error != "":
		_status = Net.last_error
		Net.last_error = ""
	if Lobbies.last_reason != "" and Lobbies.last_reason != LobbyService.LEFT_BY_USER:
		_status = Lobbies.last_reason
	Net.reopen_lobby = false
	super._ready()
	for pair: Array in _links():
		(pair[0] as Signal).connect(pair[1] as Callable)
	if not _auto_done:
		var auto: String = auto_mode(Array(OS.get_cmdline_user_args()) + Array(OS.get_cmdline_args()))
		if auto != "":
			_auto_done = true
			_run_auto.call_deferred(auto)


func _run_auto(auto: String) -> void:
	if not Lobbies.has_display_name():
		Lobbies.set_display_name("Host test" if auto == "host" else "Guest test")
	if auto == "host":
		_create()
	else:
		_go("browse")


func _links() -> Array:
	return [[Net.roster_changed, _queue_rebuild], [Net.join_failed, _on_failed], [Net.disconnected, _on_disconnected],
		[Lobbies.changed, _queue_rebuild], [Lobbies.lobbies_changed, _on_list], [Lobbies.joined, _on_joined],
		[Lobbies.failed, _on_failed], [Lobbies.left, _on_left], [Net.joined, _queue_rebuild]]


func _exit_tree() -> void:
	Lobbies.stop_browsing()
	for pair: Array in _links():
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1] as Callable):
			sig.disconnect(pair[1] as Callable)


## T-303: the 3D squad lineup beside the room page (hidden on the other pages).
func build_side() -> Control:
	_lineup = SquadLineup.new()
	_lineup.visible = false
	return _lineup


func build() -> void:
	if Net.is_online() and not (Net.is_client() and Net.local_player_id() == 0):
		_page = "room"
	elif Lobbies.state in [LobbyService.State.CREATING, LobbyService.State.SEARCHING, LobbyService.State.JOINING] \
			or (Net.is_client() and Net.local_player_id() == 0):
		_page = "busy"
	elif _page == "room" or _page == "busy":
		_page = "home"
	if not Lobbies.has_display_name() and _page == "home":
		_page = "name"
	if _status != "":
		content.add_child(MenuKit.para(_status, 20, MenuKit.INK.lightened(0.35)))
	match _page:
		"name":
			_build_name()
		"create":
			_build_create()
		"browse":
			_build_browse()
		"join":
			_build_join()
		"busy":
			_build_busy()
		"room":
			_build_room()
		"lan":
			_build_lan()
		_:
			_build_home()
	if _lineup != null:
		_lineup.visible = _page == "room"
		if _page == "room":
			_lineup.sync(SquadLineup.rows_from_net(), Net.max_slots())
		else:
			_lineup.sync([], Net.max_slots())


## T-264: MenuScreen.rebuild keeps the focus's place while the lobby page is the same (the list refreshes every 5 s).
func page_key() -> String:
	return _page


func _go(page: String) -> void:
	_page = page
	_status = ""
	if page == "browse":
		Lobbies.start_browsing()
	else:
		Lobbies.stop_browsing()
	rebuild()


# ================================================================== pages

func _build_name() -> void:
	content.add_child(MenuKit.para("What should the others call you? (No account: just a name, kept on this PC.)", 20, MenuKit.PAPER))
	_name_field = _line_edit(Lobbies.display_name() if Lobbies.has_display_name() else "", "your name", 24)
	_name_field.text_submitted.connect(func(_t: String) -> void: _save_name())
	content.add_child(MenuKit.row("Display name", _name_field, 220))
	if MenuKit.wants_pad_keys():   # T-264: a controller types the name here (or OK with it empty: "Player")
		content.add_child(MenuKit.pad_keys(_name_field, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"))
	content.add_child(MenuKit.button("OK", _save_name, 26, "ui_confirm"))
	if Lobbies.has_display_name():
		content.add_child(MenuKit.button("Back", _go.bind("home"), 22, "ui_back"))


func _build_home() -> void:
	content.add_child(MenuKit.para("Play with friends anywhere, nothing to set up. Host a game and share its 6-letter code, or join a public game. "
		+ "You are \"%s\"." % Lobbies.display_name(), 18, MenuKit.DIM))
	if Lobbies.can_rejoin():
		content.add_child(MenuKit.button("Rejoin the match (%s, %d s left)" % [Lobbies.rejoin_code(), int(Lobbies.rejoin_seconds_left())],
			_rejoin, 26, "ui_confirm"))
	content.add_child(MenuKit.button("Quick Match" + ("   ·   " + LobbyRules.tag_name(_qm_tag) if _qm_tag != "" else ""), _quick, 26, "ui_confirm"))
	var tag_names: PackedStringArray = ["Any game"]
	var tag_ids: Array = [""]
	for id: String in LobbyRules.tag_ids():
		tag_ids.append(id)
		tag_names.append(LobbyRules.tag_name(id))
	content.add_child(MenuKit.row("Quick Match looks for", MenuKit.options(tag_names, maxi(0, tag_ids.find(_qm_tag)), func(i: int) -> void:
		_qm_tag = str(tag_ids[i])
		rebuild()), 220))   # T-303: lobby tags as a Quick Match filter
	content.add_child(MenuKit.button("Host a Game", _go.bind("create"), 26))
	content.add_child(MenuKit.button("Find a Game", _go.bind("browse"), 26))
	content.add_child(MenuKit.button("Join with a Code", _go.bind("join"), 26))
	content.add_child(MenuKit.button("Local Network (LAN)", _go.bind("lan"), 22))
	content.add_child(MenuKit.button("Change name", _go.bind("name"), 20))
	if Lobbies.backend_kind == "mock":
		content.add_child(MenuKit.para("(local test lobbies: the mock lobby service on port %d)" % Lobbies.mock_port, 16, MenuKit.DIM))


func _build_create() -> void:
	var names: PackedStringArray = []
	var ids: Array[String] = []
	var sel: int = 0
	for m: Array in MenuCharacter.MAPS:
		if not ProfileSave.is_map_unlocked(StringName(m[0])) or str(m[2]) == "":
			continue
		if str(m[0]) == _create_map:
			sel = ids.size()
		ids.append(str(m[0]))
		names.append(str(m[1]))
	if ids.is_empty():
		ids.append(LobbyService.DEFAULT_MAP)
		names.append(LobbyService.map_name(LobbyService.DEFAULT_MAP))
	_create_map = ids[sel]
	content.add_child(MenuKit.row("Map", MenuKit.options(names, sel, func(i: int) -> void: _create_map = ids[i]), 220))
	content.add_child(MenuKit.row("Players", MenuKit.options(PackedStringArray(["2", "3", "4"]), _create_slots - 2,
		func(i: int) -> void: _create_slots = i + 2), 220))
	content.add_child(MenuKit.check("Public (anyone can find it in Find a Game and Quick Match)", _create_public, func(on: bool) -> void: _create_public = on))
	content.add_child(MenuKit.check("Bots fill empty slots", _create_bots, func(on: bool) -> void: _create_bots = on))
	_build_tag_checks(_create_tags, func(id: String, on: bool) -> void:
		if on and not _create_tags.has(id):
			_create_tags.append(id)
		elif not on:
			_create_tags.erase(id))
	content.add_child(MenuKit.button("Host", _create, 26, "ui_confirm"))
	content.add_child(MenuKit.button("Back", _go.bind("home"), 22, "ui_back"))


func _build_browse() -> void:
	content.add_child(MenuKit.para("Public games you can join (the list refreshes every 5 s).", 18, MenuKit.DIM))
	var shown: int = 0
	for v: Variant in Lobbies.lobbies:
		var r: Dictionary = v
		if str(r.get("status", "open")) != "open":
			continue
		var n: int = (r.get("players", []) as Array).size()
		var mp: int = int(r.get("max_players", 4))
		var text: String = "%s   ·   %s   ·   %d/%d%s" % [str(r.get("host_name", "?")), LobbyService.map_name(str(r.get("map_id", ""))),
			n, mp, "   ·   bots" if bool(r.get("fill_bots", false)) else ""]
		var tags: Array = LobbyRules.row_tags(r)   # T-303
		if not tags.is_empty():
			text += "   ·   " + LobbyRules.tags_text(tags)
		var mate: bool = Lobbies.is_recent_squadmate(str(r.get("host_name", "")))
		if mate:
			text = "Played with you before   ·   " + text
		var b: Button = MenuKit.button(text, Lobbies.join.bind(str(r.get("code", ""))), 22, "ui_confirm")
		b.disabled = n >= mp
		b.name = "Lobby_" + str(r.get("code", ""))
		if mate:
			b.add_theme_color_override("font_color", MenuKit.GOLD)
			b.tooltip_text = "Hosted by someone named like a recent squadmate. Names aren't accounts: it may be someone else."
		var line: HBoxContainer = HBoxContainer.new()   # T-301: the host's Player Card beside the Join button
		line.add_theme_constant_override("separation", 14)
		var hc: PlayerCardView = PlayerCardView.new(LobbyService.host_card(r), str(r.get("host_name", "?")), PlayerCard.Size.SMALL)
		hc.name = "HostCard"
		line.add_child(hc)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
		content.add_child(line)
		shown += 1
	if shown == 0:
		content.add_child(MenuKit.para("No open games right now. Host one, or try Quick Match.", 20, MenuKit.PAPER))
	content.add_child(MenuKit.button("Refresh", Lobbies.refresh, 20))
	content.add_child(MenuKit.button("Back", _go.bind("home"), 22, "ui_back"))


func _build_join() -> void:
	content.add_child(MenuKit.para("Type the 6-letter code the host sees on their screen.", 18, MenuKit.DIM))
	_code_field = _line_edit("", "e.g. KXMRTA", 6)
	_code_field.text_submitted.connect(func(_t: String) -> void: _join_code())
	content.add_child(MenuKit.row("Join code", _code_field, 220))
	if MenuKit.wants_pad_keys():   # T-264: the code's own letters (no I / O), typed with a controller
		content.add_child(MenuKit.pad_keys(_code_field, LobbyService.CODE_ALPHABET, 12))
	content.add_child(MenuKit.button("Join", _join_code, 26, "ui_confirm"))
	content.add_child(MenuKit.button("Back", _go.bind("home"), 22, "ui_back"))


func _build_busy() -> void:
	var what: String = "Connecting..."
	match Lobbies.state:
		LobbyService.State.CREATING:
			what = "Setting up your game..."
		LobbyService.State.SEARCHING:
			what = "Looking for a game..."
	content.add_child(MenuKit.para(what, 24, MenuKit.GOLD))
	content.add_child(MenuKit.button("Cancel", _cancel, 22, "ui_back"))


## The squad, the survivor pick (each once), the ready check; the host's settings and Start. Both transports.
func _build_room() -> void:
	var host: bool = Net.is_host()
	var online: bool = Net.is_webrtc()
	var head: String = ""
	if online:
		var code: String = str(Net.lobby.get("code", Lobbies.current.get("code", "")))
		head = "Join code: %s   ·   %s   ·   %s" % [code, LobbyService.map_name(str(Net.lobby.get("map_id", LobbyService.DEFAULT_MAP))),
			"public" if bool(Net.lobby.get("is_public", true)) else "private"]
	elif host:
		head = "You're hosting (LAN)."
		var addrs: PackedStringArray = _lan_addresses()
		if not addrs.is_empty():
			head += "  Others join with: %s  (port %d)" % [", ".join(addrs), _port()]
	else:
		head = "Joined. The host picks the map."
	content.add_child(MenuKit.para(head, 22, MenuKit.GOLD))
	if online:
		var share: Button = MenuKit.button("Copy invite", _share, 20)   # T-303: the code with a short invite line
		share.name = "ShareCode"
		share.tooltip_text = LobbyRules.invite_line(str(Net.lobby.get("code", "")))
		content.add_child(share)
		var info: String = _settings_line()
		if info != "":
			content.add_child(MenuKit.para(info, 18, MenuKit.PAPER))
	_build_squad()
	if bool(Net.lobby.get("vote_on", false)):
		_build_map_vote()
	_build_survivor_pick()
	if not host:
		var me: Dictionary = Net.roster.get(Net.local_player_id(), {})
		var ready_now: bool = bool(me.get("ready", false))
		content.add_child(MenuKit.button("Not ready" if ready_now else "Ready", Lobbies.set_ready.bind(not ready_now), 26, "ui_confirm"))
	else:
		_build_host_controls(online)
	content.add_child(MenuKit.button("Leave the game" if not host else "Close the game", _leave, 22, "ui_back"))


func _build_squad() -> void:
	for pid: int in range(1, Net.max_slots() + 1):
		if not Net.roster.has(pid):
			var empty: String = "P%d  (bot)" % pid if Net.fill_bots else "P%d  open slot" % pid
			content.add_child(MenuKit.label(empty, 22, MenuKit.DIM))
			continue
		var r: Dictionary = Net.roster[pid]
		var tag: String = "P%d  %-12s %-7s %s%s" % [pid, Net.player_name(pid), Net.display_name(pid), "(host) " if pid == 1 else "",
			"READY" if bool(r.get("ready", false)) else "not ready"]
		if pid == Net.local_player_id():
			tag += "   (you)"
		var pk: Dictionary = ((r.get("kits", {}) as Dictionary).get(String(Net.character_of(pid)), {}) as Dictionary)
		if not pk.is_empty():
			tag += "   " + Muster.pistol_name(str(pk.get("pistol", "m1911")))
		# T-301: each slot row leads with the player's card (small), read through Net.identity
		var line: HBoxContainer = HBoxContainer.new()
		line.name = "Slot%d" % pid
		line.add_theme_constant_override("separation", 14)
		var card: PlayerCardView = PlayerCardView.new(Net.identity(pid), Net.label_name(pid), PlayerCard.Size.SMALL)
		card.name = "Card"
		line.add_child(card)
		var lab: Label = MenuKit.label(tag, 24, Net.player_color(pid))
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(lab)
		if Net.is_host() and pid != 1 and not bool(r.get("bot", false)) and not Net.in_match:
			lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # T-303: the host can remove a player (30 s rejoin block)
			var kick: Button = MenuKit.button("Kick", _kick.bind(pid), 18)
			kick.name = "Kick"
			kick.tooltip_text = "Remove %s from the lobby (they can't rejoin for %d s)." % [Net.player_name(pid), int(LobbyRules.cfg().get("kick_block_s", 30))]
			kick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(kick)
		content.add_child(line)


func _build_survivor_pick() -> void:
	content.add_child(MenuKit.label("Your character", 22, MenuKit.PAPER))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	var taken: Dictionary = {}
	for pid2: int in Net.player_ids():
		if pid2 != Net.local_player_id():
			taken[str((Net.roster[pid2] as Dictionary)["character"])] = true
	var mine: String = String(Net.character_of(Net.local_player_id()))
	for c: Array in MenuCharacter.CHARACTERS:
		var id: String = c[0]
		var b: Button = MenuKit.button(("> " if id == mine else "") + str(Net.DISPLAY[id]), Lobbies.set_character.bind(id), 22)
		b.disabled = taken.has(id)
		b.custom_minimum_size = Vector2(150, 44)
		row.add_child(b)
	var mk: Dictionary = Muster.loadout_for(mine, ProfileSave.profile)
	content.add_child(MenuKit.button("Loadout: " + Muster.summary(mk), _open_muster.bind(mine), 20))   # T-079


func _build_host_controls(online: bool) -> void:
	var all_ready: bool = Net.all_ready()
	if online:
		_build_host_settings()
		var start_map: String = Net.vote_result() if bool(Net.lobby.get("vote_on", false)) else str(Net.lobby.get("map_id", LobbyService.DEFAULT_MAP))
		var start: Button = MenuKit.button("Start   ·   " + LobbyService.map_name(start_map)
			+ ("   (the vote's pick)" if bool(Net.lobby.get("vote_on", false)) else "")
			+ ("" if all_ready else "   (waiting for everyone to be ready)"), Lobbies.start.bind(false), 26, "ui_confirm")
		start.disabled = not all_ready
		content.add_child(start)
	else:
		content.add_child(MenuKit.label("Map" + ("" if all_ready else "   (waiting for everyone to be ready)"), 22, MenuKit.PAPER))
	# The campaign chain for the whole squad (T-033): the host drives every exfil, every peer follows.
	var camp: Button = MenuKit.button("Campaign   ·   Crossroads Inn  >  Kaltenbrunn  >  Totenhafen", _start_campaign, 24, "ui_confirm")
	camp.disabled = not all_ready
	content.add_child(camp)
	if online:
		return
	for m: Array in MenuCharacter.MAPS:
		var id2: StringName = StringName(m[0])
		var open: bool = ProfileSave.is_map_unlocked(id2) and str(m[2]) != ""
		var b2: Button = MenuKit.button(str(m[1]) + ("" if open else "   [locked]"), _start_lan.bind(str(m[2])), 24, "ui_confirm")
		b2.disabled = not open or not all_ready
		content.add_child(b2)


## T-303: the host's settings panel (online): map, bots, public, Classic Rules, Easter Egg Mode, a starting round
## (only where the map's data lists some), the map vote, the lobby tags. Every change reaches the clients at once.
func _build_host_settings() -> void:
	content.add_child(MenuKit.label("Lobby settings", 22, MenuKit.PAPER))
	var names: PackedStringArray = []
	var ids: Array[String] = []
	var cur: String = str(Net.lobby.get("map_id", LobbyService.DEFAULT_MAP))
	var sel: int = 0
	for m: Array in MenuCharacter.MAPS:
		if not ProfileSave.is_map_unlocked(StringName(m[0])) or str(m[2]) == "":
			continue
		if str(m[0]) == cur:
			sel = ids.size()
		ids.append(str(m[0]))
		names.append(str(m[1]))
	if not ids.is_empty():
		content.add_child(MenuKit.row("Map", MenuKit.options(names, sel, func(i: int) -> void: Lobbies.set_map(ids[i])), 220))
	var rounds: Array = LobbyRules.start_rounds(cur)
	if not rounds.is_empty():   # only where the map's data allows a starting round (none does yet: hidden)
		var rn: PackedStringArray = ["Round 1"]
		var rv: Array = [0]
		for r: Variant in rounds:
			rv.append(int(r))
			rn.append("Round %d" % int(r))
		content.add_child(MenuKit.row("Starting round", MenuKit.options(rn, maxi(0, rv.find(int(Net.lobby.get("start_round", 0)))),
			func(i: int) -> void: Lobbies.set_start_round(int(rv[i]))), 220))
	content.add_child(MenuKit.check("Bots fill empty slots", Net.fill_bots, Lobbies.set_fill_bots))
	content.add_child(MenuKit.check("Public (shown in Find a Game and Quick Match)", bool(Net.lobby.get("is_public", true)), Lobbies.set_public))
	content.add_child(MenuKit.check("Classic Rules (for everyone in the match)", bool(Net.lobby.get("classic", false)), Lobbies.set_classic))
	var pub: bool = bool(Net.lobby.get("is_public", true))
	var cheats_box: CheckButton = MenuKit.check("Cheats (the tuning panel, private lobbies only; no progress)", bool(Net.lobby.get("cheats", false)) and not pub, Lobbies.set_cheats)
	cheats_box.name = "Cheats"
	cheats_box.disabled = pub   # T-357: greyed and cleared while the lobby is public
	cheats_box.tooltip_text = "Everyone in the lobby sees CHEATS, and the tuning panel (F1) works in the match. Matches with Cheats on give no progress."
	content.add_child(cheats_box)
	var fnames: PackedStringArray = []
	var flabels: PackedStringArray = []
	for fp: String in GLFeel.presets():
		if GLFeel.is_shipped(fp):
			fnames.append(fp)
			flabels.append(GLFeel.preset_label(fp))
	var fcur: int = maxi(0, fnames.find(str(Net.lobby.get("feel", GLFeel.default_preset()))))
	content.add_child(MenuKit.row("Feel preset", MenuKit.options(flabels, fcur, func(i: int) -> void: Lobbies.set_feel(fnames[i])), 220))
	var em: int = maxi(0, EggMode.MODES.find(str(Net.lobby.get("egg_mode", "off"))))
	content.add_child(MenuKit.row("Easter Egg Mode", MenuKit.options(EggMode.MODE_LABELS, em, func(i: int) -> void: Lobbies.set_egg_mode(EggMode.MODES[i])), 220))
	content.add_child(MenuKit.check("Map vote (three maps, ties go to your pick)", bool(Net.lobby.get("vote_on", false)), Lobbies.set_map_vote))
	_build_tag_checks(LobbyRules.clean_tags(Net.lobby.get("tags", [])), Lobbies.toggle_tag)


## T-303: one check per lobby tag (Casual, High Round, Egg Hunt, Campaign Run).
func _build_tag_checks(on_tags: Array, cb: Callable) -> void:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "Tags"
	row.add_theme_constant_override("h_separation", 18)
	content.add_child(MenuKit.label("Lobby tags", 20, MenuKit.DIM))
	content.add_child(row)
	for id: String in LobbyRules.tag_ids():
		var c: Control = MenuKit.check(LobbyRules.tag_name(id), on_tags.has(id), func(on: bool) -> void: cb.call(id, on))
		c.name = "Tag_" + id
		c.tooltip_text = LobbyRules.tag_hint(id)
		row.add_child(c)


## T-303: what the host set, for everyone (tags, Classic Rules, Easter Egg Mode, the vote).
func _settings_line() -> String:
	var parts: PackedStringArray = []
	var tags: Array = LobbyRules.clean_tags(Net.lobby.get("tags", []))
	if not tags.is_empty():
		parts.append("Tags: " + LobbyRules.tags_text(tags))
	if bool(Net.lobby.get("classic", false)):
		parts.append("Classic Rules")
	if bool(Net.lobby.get("cheats", false)) and not bool(Net.lobby.get("is_public", true)):
		parts.append("CHEATS (tuning panel on, no progress)")   # T-357: shown to every player
	var fp2: String = str(Net.lobby.get("feel", ""))
	if GLFeel.is_shipped(fp2) and fp2 != GLFeel.default_preset():
		parts.append("Feel: %s" % GLFeel.preset_label(fp2))
	var em: String = str(Net.lobby.get("egg_mode", "off"))
	if em != "off" and EggMode.MODES.has(em):
		parts.append("Easter Egg Mode: %s (practice, no progress)" % EggMode.MODE_LABELS[EggMode.MODES.find(em)])
	if int(Net.lobby.get("start_round", 0)) > 0:
		parts.append("Starting round %d" % int(Net.lobby.get("start_round", 0)))
	return "   ·   ".join(parts)


## T-303: the map vote: the host's pick and two more; each human taps one; ties go to the host's pick.
func _build_map_vote() -> void:
	var v: Dictionary = Net.lobby.get("vote", {}) if Net.lobby.get("vote", {}) is Dictionary else {}
	var maps: Array = v.get("maps", [])
	var votes: Dictionary = v.get("votes", {}) if v.get("votes", {}) is Dictionary else {}
	var tally: Dictionary = LobbyRules.vote_tally(maps, votes, Array(Net.human_pids()))
	var mine: String = Net.my_map_vote()
	var lead: String = Net.vote_result()
	content.add_child(MenuKit.label("Map vote   ·   leading: %s" % LobbyService.map_name(lead), 22, MenuKit.PAPER))
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "MapVote"
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for m: Variant in maps:
		var id: String = str(m)
		var n: int = int(tally.get(id, 0))
		var b: Button = MenuKit.button(("> " if mine == id else "") + "%s  (%d)" % [LobbyService.map_name(id), n], Net.map_vote.bind(id), 20)
		b.name = "Vote_" + id
		row.add_child(b)


## The direct-IP lobby (ENet): host or join by address. Port %d UDP must be reachable (LAN, or a forwarded port).
func _build_lan() -> void:
	content.add_child(MenuKit.para("Up to four players on one network. The host runs the game; everyone else joins by address "
		+ "(same PC: 127.0.0.1, LAN: the host's address shown in their lobby). Port %d (UDP)." % _port(), 18, MenuKit.DIM))
	content.add_child(MenuKit.button("Host on this network", _host_lan, 26, "ui_confirm"))
	_ip = _line_edit(str(GLSettings.values.get("last_join_ip", "127.0.0.1")), "host address, e.g. 192.168.1.20", 64)
	_ip.text_submitted.connect(func(_t: String) -> void: _join_lan())
	content.add_child(MenuKit.row("Join address", _ip, 220))
	if MenuKit.wants_pad_keys():   # T-264: an IPv4 address (and :port) typed with a controller
		content.add_child(MenuKit.pad_keys(_ip, "1234567890.:", 12))
	content.add_child(MenuKit.button("Join", _join_lan, 26, "ui_confirm"))
	content.add_child(MenuKit.button("Back", _go.bind("home"), 22, "ui_back"))


# ================================================================== actions

func _line_edit(text: String, placeholder: String, max_len: int) -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.max_length = max_len
	e.add_theme_font_override("font", MenuKit.type_font())
	e.add_theme_font_size_override("font_size", 22)
	e.custom_minimum_size = Vector2(360, 44)
	e.focus_mode = Control.FOCUS_ALL
	return e


func _save_name() -> void:
	Lobbies.set_display_name(_name_field.text if _name_field != null else "")
	_go("home")


func _quick() -> void:
	_status = ""
	Lobbies.quick_match("", _qm_tag)
	rebuild()


func _create() -> void:
	_status = ""
	Lobbies.create(_create_map, _create_public, "", _create_slots, _create_bots, {"tags": _create_tags.duplicate()})
	rebuild()


func _share() -> void:
	var line: String = Lobbies.share_code()
	if line != "":
		_status = "Copied: " + line
		rebuild()


func _kick(pid: int) -> void:
	Lobbies.kick(pid)


func _join_code() -> void:
	_status = ""
	Lobbies.join(_code_field.text if _code_field != null else "")
	rebuild()


func _rejoin() -> void:
	_status = ""
	Lobbies.rejoin()
	rebuild()


func _cancel() -> void:
	Lobbies.leave()
	_go("home")


func _leave() -> void:
	if Net.is_webrtc() or Lobbies.state != LobbyService.State.IDLE:
		Lobbies.leave()
	else:
		Net.leave("")
	_status = ""
	_page = "home"
	rebuild()


func _start_campaign() -> void:
	if Net.is_webrtc():
		Lobbies.start(true)
	else:
		Net.start_match(Campaign.scene_for(Campaign.first_map()), true)


func _start_lan(scene: String) -> void:
	Net.start_match(scene)


func _host_lan() -> void:
	_status = ""
	if Net.host_game() != OK:
		_status = Net.last_error
	rebuild()


func _join_lan() -> void:
	var text: String = _ip.text.strip_edges() if _ip != null else "127.0.0.1"
	if text == "":
		text = "127.0.0.1"
	var port: int = -1
	if text.count(":") == 1:
		port = int(text.get_slice(":", 1))
		text = text.get_slice(":", 0)
	GLSettings.values["last_join_ip"] = _ip.text.strip_edges() if _ip != null else text
	GLSettings.save_settings()
	_status = ""
	if Net.join_game(text, port) != OK:
		_status = Net.last_error
	rebuild()


func _open_muster(c: String) -> void:
	var m: MenuMuster = MenuMuster.new(c)
	add_child(m)
	m.closed.connect(func() -> void:
		Net.send_kits()   # the host (and through it everyone) sees the new kit
		_queue_rebuild())


func _port() -> int:
	return int(Net.cfg().get("port", 24785))


static func _lan_addresses() -> PackedStringArray:
	var out: PackedStringArray = []
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


# ================================================================== events

## Many signals can fire in one frame (roster + lobby + state): one rebuild at the end of it.
func _queue_rebuild(_a: Variant = null) -> void:
	if _dirty or not is_inside_tree():
		return
	_dirty = true
	(func() -> void:
		_dirty = false
		if is_inside_tree() and not (_page in ["name", "join", "lan", "create"] and not Net.is_online() and Lobbies.state == LobbyService.State.IDLE):
			rebuild()).call_deferred()


func _on_list(_list: Array) -> void:
	if _page == "browse":
		_queue_rebuild()


func _on_joined(_lobby: Dictionary) -> void:
	_status = ""
	_page = "room"
	_queue_rebuild()


func _on_failed(reason: String) -> void:
	_status = reason
	if _page == "busy" or _page == "room":
		_page = "home"
	_queue_rebuild()


func _on_left(reason: String) -> void:
	if reason != LobbyService.LEFT_BY_USER and reason != "":
		_status = reason
	_page = "home"
	_queue_rebuild()


func _on_disconnected(reason: String) -> void:
	if reason != "":
		_status = reason
	_queue_rebuild()


## Backing out of the page leaves the lobby (nothing is left listening).
func close() -> void:
	if Net.is_online() and not Net.in_match:
		if Net.is_webrtc() or Lobbies.state != LobbyService.State.IDLE:
			Lobbies.leave()
		else:
			Net.leave("")
	super.close()
