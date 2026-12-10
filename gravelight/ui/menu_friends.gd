class_name MenuFriends
extends MenuScreen
## UPDATE 30 (T-398; docs/ONLINE.md "Friends"): the Friends page. Four tabs:
##   Friends   invites waiting, then every friend (online first, then by name): their Player Card, what they are
##             doing, Join (their lobby has room and lets friends in), Invite (you are in a lobby), Remove, Block
##   Requests  who asked you (Accept / Decline / Block), who you asked (Cancel), who you blocked (Unblock)
##   Recent    the last squadmates (profile.recent_squad): one press sends a request when their game shared a code
##   Add       your own code with Copy, a field for a friend's code, the three settings, and the plain words about
##             what the list is tied to
## Above the tabs: your friend code and one line saying what is wrong when something is (no connection, online
## features off, the list moved to another PC) with Try again / Start a new friend code. The page shows the list as last known when the service
## cannot be reached. It only reads the `Friends` autoload and calls its actions; opening it wakes the hub.
##
## Built from MenuKit's pieces only. To open on a tab: set `tab` before adding the page ("friends", "requests",
## "recent", "add").

const TABS: Array = [["friends", "Friends"], ["requests", "Requests"], ["recent", "Recent"], ["add", "Add a friend"]]

var tab: String = "friends"
var _confirm: Dictionary = {}   # {"kind": "remove" | "block" | "forget", "code": ...}: the row asks "sure?"
var _typed: String = ""
var _code_field: LineEdit = null
var _tab_bar: HBoxContainer = null
var _code_line: HBoxContainer = null
var _status: Label = null
var _notice: Label = null
var _retry: Button = null
var _restart: Button = null
var _notice_text: String = ""
var _notice_good: bool = true
var _dirty: bool = false
## T-404 (review D6): what the header and the list showed at their last build (they are made again only when this
## changes, and the list never while a code is being typed: it waits until the field lets go of the focus)
var _header_shown: String = "-"
var _content_shown: String = "-"


func _init() -> void:
	super._init("Friends")
	subtitle = "Add friends by code, see who is online, join their lobby or invite them to yours."


func _ready() -> void:
	super._ready()
	Friends.friends_changed.connect(_queue_redraw_page)
	Friends.status_changed.connect(_queue_redraw_page)
	Friends.notice.connect(_on_notice)
	Friends.join_started.connect(_on_join_started)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	Friends.activate()


func _exit_tree() -> void:
	if get_viewport() != null and get_viewport().gui_focus_changed.is_connected(_on_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


## T-404: the list waited while a code was typed; the focus moved on, so what changed meanwhile is shown now.
func _on_focus_changed(_c: Control) -> void:
	if not _closing and not _typing() and _content_sig() != _content_shown:
		_queue_redraw_page()


func page_key() -> String:
	return tab


func _queue_redraw_page() -> void:
	if not _dirty:
		_dirty = true
		_redraw.call_deferred()


func _redraw() -> void:
	_dirty = false
	if not is_inside_tree() or _closing:
		return
	if _header_sig() != _header_shown:
		_refresh_header()
	if _content_sig() != _content_shown and not _typing():
		rebuild(true)


## T-404: the code field (or a controller's letter keys under it) has the focus: the list is not made again now.
func _typing() -> bool:
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f == null or not is_instance_valid(_code_field):
		return false
	var keys: Node = content.get_node_or_null("PadKeys")
	return f == _code_field or (keys != null and keys.is_ancestor_of(f))


## Everything the header shows, as one string.
func _header_sig() -> String:
	return JSON.stringify([tab, Friends.my_code_text(), Friends.status_line(), Friends.status, Friends.can_start_over(), _notice_text,
		_notice_good, Friends.online_count(), Friends.incoming.size()])


## Everything the list of the open tab can show, as one string.
func _content_sig() -> String:
	return JSON.stringify([tab, _confirm, Friends.friends, Friends.incoming, Friends.outgoing, Friends.blocked, Friends.presence,
		Friends.invites, Friends.invite_lobby(), Friends.is_registered(), Friends.online_on(), Friends.setting("appear_offline"),
		Friends.setting("open_join"), ProfileSave.profile.get("recent_squad", [])])


func _on_notice(text: String, good: bool) -> void:
	_notice_text = text
	_notice_good = good
	_queue_redraw_page()


## Join pressed: the lobby screen takes over (the main menu opens it on Friends.join_started).
func _on_join_started(_code: String) -> void:
	close()


# ================================================================== the header (stays put above the list)

func build_header() -> void:
	_code_line = HBoxContainer.new()
	_code_line.name = "MyCode"
	_code_line.add_theme_constant_override("separation", 14)
	header.add_child(_code_line)
	_status = MenuKit.para("", 18, MenuKit.GOLD)
	_status.name = "Status"
	header.add_child(_status)
	var fix: HBoxContainer = HBoxContainer.new()
	fix.name = "Fix"
	fix.add_theme_constant_override("separation", 10)
	header.add_child(fix)
	_retry = MenuKit.button("Try again", Friends.retry, 18)
	_retry.name = "Retry"
	fix.add_child(_retry)
	_restart = MenuKit.button("Start a new friend code", Friends.start_over, 18)   # (the list that moved stays where it went)
	_restart.name = "StartOver"
	fix.add_child(_restart)
	_notice = MenuKit.para("", 18, MenuKit.PAPER)
	_notice.name = "Notice"
	header.add_child(_notice)
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Tabs"
	_tab_bar.add_theme_constant_override("separation", 8)
	header.add_child(_tab_bar)
	_refresh_header()


func _refresh_header() -> void:
	_header_shown = _header_sig()
	# (a controller on Copy or a tab keeps its place: the buttons are made again under the same names)
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var was: String = ""
	if f != null and (_code_line.is_ancestor_of(f) or _tab_bar.is_ancestor_of(f)):
		was = str(header.get_path_to(f))
	for c: Node in _code_line.get_children():
		_code_line.remove_child(c)
		c.queue_free()
	var code: String = Friends.my_code_text()
	var cl: Label = MenuKit.label("Your friend code", 20, MenuKit.DIM)
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_code_line.add_child(cl)
	var cv: Label = MenuKit.label(code if code != "" else "not made yet", 30, MenuKit.GOLD if code != "" else MenuKit.DIM, code != "")
	cv.name = "Code"
	cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_code_line.add_child(cv)
	if code != "":
		var cp: Button = MenuKit.button("Copy", _copy, 18)
		cp.name = "Copy"
		cp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_code_line.add_child(cp)
	var line: String = Friends.status_line()
	_status.text = line
	_status.visible = line != ""
	_retry.visible = Friends.status == FriendsService.Status.UNREACHABLE or Friends.status == FriendsService.Status.UNAVAILABLE \
		or (Friends.can_start_over() and Friends.status != FriendsService.Status.MOVED)
	_restart.visible = Friends.can_start_over()
	(_retry.get_parent() as Control).visible = _retry.visible or _restart.visible   # (an empty row would still cost its gap)
	_notice.text = _notice_text
	_notice.visible = _notice_text != ""
	_notice.add_theme_color_override("font_color", MenuKit.PAPER if _notice_good else MenuKit.GOLD)
	for c2: Node in _tab_bar.get_children():
		_tab_bar.remove_child(c2)
		c2.queue_free()
	for t: Array in TABS:
		var id: String = t[0]
		var text: String = str(t[1])
		if id == "friends":
			text = "Friends  (%d online)" % Friends.online_count() if Friends.online_count() > 0 else "Friends"
		elif id == "requests" and not Friends.incoming.is_empty():
			text = "Requests  (%d)" % Friends.incoming.size()
		var b: Button = MenuKit.button(("> " if id == tab else "") + text, _set_tab.bind(id), 20)
		b.name = "Tab_" + id
		b.custom_minimum_size.x = 200
		if id == tab:
			b.add_theme_color_override("font_color", MenuKit.GOLD)
		_tab_bar.add_child(b)
	var again: Control = header.get_node_or_null(was) as Control if was != "" else null
	if again != null:
		MenuKit.quiet()
		again.grab_focus()


func _set_tab(id: String) -> void:
	if id == tab:
		return
	tab = id
	_confirm = {}
	_notice_text = ""
	_refresh_header()
	rebuild(false, true)


func _copy() -> void:
	Friends.copy_code()
	_on_notice("Copied %s. Send it to a friend; they type it under Add a friend." % Friends.last_copied, true)


# ================================================================== the tabs

func build() -> void:
	_content_shown = _content_sig()
	_code_field = null
	match tab:
		"requests":
			_build_requests()
		"recent":
			_build_recent()
		"add":
			_build_add()
		_:
			_build_friends()
	var spacer: Control = Control.new()
	spacer.name = "Foot"
	spacer.focus_mode = Control.FOCUS_ALL   # lets a controller scroll a long list
	content.add_child(spacer)


func _ask(kind: String, code: String) -> void:
	_confirm = {"kind": kind, "code": code}
	rebuild(true)


func _no() -> void:
	_confirm = {}
	rebuild(true)


func _yes() -> void:
	var c: Dictionary = _confirm
	_confirm = {}
	match str(c.get("kind", "")):
		"remove":
			Friends.remove(str(c["code"]))
		"block":
			Friends.block(str(c["code"]))
		"forget":
			Friends.forget()
	rebuild(true)


## The buttons of a row, or the "sure?" pair when this row is being asked about.
func _row_buttons(code: String, normal: Array, name_text: String) -> Array:
	if str(_confirm.get("code", "")) != code or code == "":
		return normal
	var what: String = "Remove %s?" % name_text if str(_confirm.get("kind", "")) == "remove" else "Block %s?" % name_text
	return [[what + "  Yes", _yes, "Yes", "ui_confirm"], ["No", _no, "No", "ui_back"]]


func _build_friends() -> void:
	if not Friends.invites.is_empty():
		content.add_child(MenuKit.section("Invites"))
		for inv: Dictionary in Friends.invites:
			var where: String = LobbyService.map_name(str(inv.get("map", ""))) if str(inv.get("map", "")) != "" else "their lobby"
			content.add_child(FriendRow.make("Invite", inv, "Invited you to %s" % where, MenuKit.GOLD,
				[["Join", _join_invite.bind(inv), "Join", "ui_confirm"], ["Dismiss", Friends.dismiss_invite.bind(inv), "Dismiss", "ui_back"]]))
	if Friends.friends.is_empty():
		content.add_child(MenuKit.para("No friends yet. Give a friend your code (above), or type theirs under Add a friend. People you played with are under Recent.", 20, MenuKit.PAPER))
		return
	var can_invite: bool = Friends.invite_lobby() != ""
	var shown: int = 0
	var cap: int = int(FriendsRules.ui_cfg().get("page_rows", 100))
	for f: Dictionary in Friends.sorted_friends():
		if shown >= cap:
			break
		shown += 1
		var code: String = f["code"]
		var p: Dictionary = Friends.presence_of(code)
		var buttons: Array = []
		if FriendsRules.joinable(p):
			buttons.append(["Join", _join_friend.bind(code), "Join", "ui_confirm"])
		if can_invite and not p.is_empty() and str(p.get("lobby", "")) != Friends.invite_lobby():
			buttons.append(["Invite", Friends.invite.bind(code), "Invite", "ui_confirm"])
		buttons.append(["Remove", _ask.bind("remove", code), "Remove", "ui_click"])
		buttons.append(["Block", _ask.bind("block", code), "Block", "ui_click"])
		content.add_child(FriendRow.make("Friend", f, FriendsRules.presence_text(p), MenuKit.PAPER if not p.is_empty() else MenuKit.DIM,
			_row_buttons(code, buttons, str(f["name"]))))


func _build_requests() -> void:
	content.add_child(MenuKit.section("Waiting for your answer"))
	if Friends.incoming.is_empty():
		content.add_child(MenuKit.help("Nobody is waiting. A request only becomes a friendship when you say yes."))
	for r: Dictionary in Friends.incoming:
		var code: String = r["code"]
		content.add_child(FriendRow.make("Incoming", r, "Wants to be your friend", MenuKit.GOLD, _row_buttons(code,
			[["Accept", Friends.accept.bind(code), "Accept", "ui_confirm"], ["Decline", Friends.decline.bind(code), "Decline", "ui_back"],
			["Block", _ask.bind("block", code), "Block", "ui_click"]], str(r["name"])), FriendsRules.format_code(code)))
	content.add_child(MenuKit.section("Sent by you"))
	if Friends.outgoing.is_empty():
		content.add_child(MenuKit.help("No requests of yours are waiting."))
	for o: Dictionary in Friends.outgoing:
		content.add_child(FriendRow.make("Outgoing", o, "Waiting for their answer", MenuKit.DIM,
			[["Cancel", Friends.cancel.bind(str(o["code"])), "Cancel", "ui_back"]], FriendsRules.format_code(str(o["code"]))))
	if not Friends.blocked.is_empty():
		content.add_child(MenuKit.section("Blocked"))
		content.add_child(MenuKit.help("Blocked players can't send you requests or invites. They are not told."))
		for b: Dictionary in Friends.blocked:
			content.add_child(FriendRow.make("Blocked", b, "Blocked", MenuKit.DIM,
				[["Unblock", Friends.unblock.bind(str(b["code"])), "Unblock", "ui_click"]], FriendsRules.format_code(str(b["code"]))))


func _build_recent() -> void:
	var list: Variant = ProfileSave.profile.get("recent_squad", [])
	var rows: Array = list if list is Array else []
	if rows.is_empty():
		content.add_child(MenuKit.para("Nobody yet. After an online match, the players you were with are listed here for one-press friend requests.", 20, MenuKit.PAPER))
		return
	var cap: int = int(FriendsRules.ui_cfg().get("recent_rows", 20))
	var n: int = 0
	for v: Variant in rows:
		if not (v is Dictionary) or n >= cap:
			continue
		n += 1
		var e: Dictionary = v
		var person: Dictionary = FriendRow.person_of_mate(e)
		var code: String = person["code"]
		var played: String = "Played %s%s" % [LobbyService.map_name(str(e.get("map", ""))) if LobbyService.map_scene(str(e.get("map", ""))) != "" else "a match",
			("  ·  " + str(e.get("date", "")).left(10)) if str(e.get("date", "")) != "" else ""]
		var line: String = played
		var buttons: Array = []
		var rel: String = Friends.relation(code) if code != "" else ""
		if code == "":
			line = "No friend code (they played before friend codes, or keep online features off)"
		elif rel == "friend":
			line = "Already your friend"
		elif rel == "outgoing":
			line = "Request sent, waiting for their answer"
		elif rel == "incoming":
			line = "Wants to be your friend"
			buttons.append(["Accept", Friends.accept.bind(code), "Accept", "ui_confirm"])
		elif rel == "blocked":
			line = "Blocked"
			buttons.append(["Unblock", Friends.unblock.bind(code), "Unblock", "ui_click"])
		elif rel == "":
			buttons.append(["Add friend", Friends.add.bind(code), "Add", "ui_confirm"])
			buttons.append(["Block", _ask.bind("block", code), "Block", "ui_click"])
		var row: HBoxContainer = FriendRow.make("Recent%d" % n, person, line, MenuKit.PAPER if code != "" else MenuKit.DIM,
			_row_buttons(code, buttons, str(person["name"])) if rel == "" else buttons, played if line != played else "")
		content.add_child(row)


func _build_add() -> void:
	content.add_child(MenuKit.section("Add by code"))
	content.add_child(MenuKit.help("Ask your friend for their code (they see it at the top of this page) and type it here. They get a request and need to say yes."))
	_code_field = LineEdit.new()
	_code_field.name = "CodeField"
	_code_field.text = _typed
	_code_field.placeholder_text = "e.g. %s" % FriendsRules.format_code("DFGHJKMNP")
	_code_field.max_length = FriendsRules.code_len() + 4
	_code_field.add_theme_font_override("font", MenuKit.type_font())
	_code_field.add_theme_font_size_override("font_size", MenuKit.px(22))
	_code_field.custom_minimum_size = Vector2(360, 44)
	_code_field.focus_mode = Control.FOCUS_ALL
	_code_field.text_changed.connect(func(t: String) -> void: _typed = t)
	_code_field.text_submitted.connect(func(_t: String) -> void: _send())
	content.add_child(MenuKit.row("Friend's code", _code_field, 220))
	if MenuKit.wants_pad_keys():   # a controller types it with the code's own characters
		var keys: Control = MenuKit.pad_keys(_code_field, FriendsRules.alphabet(), 13)
		keys.name = "PadKeys"
		content.add_child(keys)
	var send: Button = MenuKit.button("Send request", _send, 24, "ui_confirm")
	send.name = "Send"
	content.add_child(send)

	content.add_child(MenuKit.section("Settings"))
	_switch("Online", "Online features", Friends.online_on(), func(on: bool) -> void: Friends.set_online(on))
	content.add_child(MenuKit.help("Off: the game sends and fetches nothing about friends, and your squad no longer gets your friend code. Your list stays as it was."))
	_switch("AppearOffline", "Appear offline", Friends.setting("appear_offline"), func(on: bool) -> void: Friends.set_appear_offline(on))
	content.add_child(MenuKit.help("Your friends see you as offline. You still see them."))
	_switch("OpenJoin", "Friends can join me without asking", Friends.setting("open_join"), func(on: bool) -> void: Friends.set_open_join(on))
	content.add_child(MenuKit.help("On: while your lobby has room, your friends see a Join button, also for a private lobby. Off: they need your invite or the lobby's code."))

	content.add_child(MenuKit.section("Good to know"))
	content.add_child(MenuKit.help("Your friends are tied to this profile, not to an account: there is no login. To move to another PC, export the profile here (Settings > Profile > Export), start the game online once more, then import the file there within %d days. The newest export is the one that moves the list, and it works once." % FriendsRules.limit("move_ttl_days", 7)))
	content.add_child(MenuKit.help("Friends see your display name, your Player Card, and whether you are in the menus, a lobby or a match (the map, the round, how many players). Nobody else does. People you play with get your friend code so they can send a request; a request does nothing until you accept it. There is no chat."))
	if Friends.is_registered():
		if str(_confirm.get("kind", "")) == "forget":
			content.add_child(MenuKit.para("Remove your friend code, your friends list, your requests and your blocks from the service? This can't be undone.", 20, MenuKit.GOLD))
			var h: HBoxContainer = HBoxContainer.new()
			h.name = "ForgetAsk"
			var yes: Button = MenuKit.button("Yes, remove it all", _yes, 20, "ui_confirm")
			yes.name = "Yes"
			h.add_child(yes)
			var no: Button = MenuKit.button("No", _no, 20, "ui_back")
			no.name = "No"
			h.add_child(no)
			content.add_child(h)
		else:
			var forget: Button = MenuKit.button("Delete my friend code and my list from the service", _ask.bind("forget", ""), 20)
			forget.name = "Forget"
			content.add_child(forget)


## A settings switch; the three share one label width so their switches line up under each other.
func _switch(node_name: String, text: String, value: bool, cb: Callable) -> void:
	var r: HBoxContainer = MenuKit.switch_row(text, value, cb)
	r.name = node_name
	(r.get_child(0) as Control).custom_minimum_size.x = 440
	content.add_child(r)


## T-404 (review B): Join asks first while this player is in a lobby (leaving it is never silent).
func _join_invite(inv: Dictionary) -> void:
	FriendsJoinConfirm.join_or_ask(self, str(inv.get("name", "your friend")), Friends.accept_invite.bind(inv))


func _join_friend(code: String) -> void:
	if not FriendsRules.joinable(Friends.presence_of(code)):
		Friends.join_friend(code)   # (says why they can't be joined)
		return
	FriendsJoinConfirm.join_or_ask(self, Friends.name_of(code), func() -> void: Friends.join_friend(code))


func _send() -> void:
	var text: String = _code_field.text if is_instance_valid(_code_field) else _typed
	Friends.add(text)
	if FriendsRules.clean_code(text) != "":
		_typed = ""
		if is_instance_valid(_code_field):
			_code_field.text = ""
