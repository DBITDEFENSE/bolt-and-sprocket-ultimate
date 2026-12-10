extends GutTest
## T-404: the review of UPDATE 30's friends and menus (docs/u30/t398_friends.md "Review fixes (T-404)",
## docs/u30/t397_menus.md). One test or more per defect:
##   A  a move claim whose answer was lost succeeds on retry with the same secret (against 0005's rules and 0004's);
##      rate_limited / slow_down / http on a claim are "later", never a failed move; the kept secret is never exported
##   B  Join from the toast or the Friends page while in a lobby asks first; Stay (and B) keeps the lobby
##   C  no heartbeat sooner than the interval while the lobby list refreshes, none during a backoff
##   D  status_changed only on a change; the Invite list keeps the focus across a heartbeat and after Invite; a failed
##      invite leaves the button usable; closing Friends (and the Loadout) opened from the lobby gives the focus back;
##      arriving in the room under an open page leaves the focus on the page; a greyed Start passes the focus along the
##      pinned row; the Friends page does not rebuild under a code being typed
##   E  the label of a greyed switch does nothing
##   F  the main menu's player panel is placed again when it grows
##   G  an answer for a profile that was swapped meanwhile is dropped
##   H  the mock's 0005 rules (the address key, a refused register counts, the same claim again)
## Nothing here leaves the process.

const T0: float = 1_800_000_000.0
const QA_DIR: String = "user://_qa_t404_test/"

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = {"profile": ProfileSave.profile, "path": ProfileSave.path, "kind": Lobbies.backend_kind, "offset": MockLobbyService.time_offset,
		"table": MockLobbyService.shared, "state": Lobbies.state, "mode": Net.mode, "transport": Net.transport, "pid": Net.local_pid,
		"roster": Net.roster.duplicate(true), "lobby": Net.lobby.duplicate(true), "fill": Net.fill_bots, "in_match": Net.in_match,
		"settings": GLSettings.values.duplicate(true), "settings_path": GLSettings.path, "pad": GLSettings.using_pad}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(QA_DIR))
	ProfileSave.path = QA_DIR + "profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.profile["display_name"] = "Tester"
	GLSettings.path = QA_DIR + "settings.cfg"
	MockLobbyService.shared = MockLobbyBackend.new()
	MockFriendsService.reset()
	if Lobbies.backend_kind != "mock" or Lobbies.mock_port != 0:
		Lobbies.use_mock(0)
	MenuMotion.force_reduced = 1


func after_each() -> void:
	Lobbies.state = _saved["state"]
	Net.mode = _saved["mode"]
	Net.transport = _saved["transport"]
	Net.local_pid = _saved["pid"]
	Net.roster = _saved["roster"]
	Net.lobby = _saved["lobby"]
	Net.fill_bots = _saved["fill"]
	Net.in_match = _saved["in_match"]
	GameState.phase = GameState.Phase.MENU
	if Friends.backend != null and is_instance_valid(Friends.backend) and not (Friends.backend is MockFriendsService or Friends.backend is SupabaseFriendsBackend):
		Friends.backend.free()   # a scripted backend a test put into the autoload
		Friends.backend = null
	Friends.presence = {}
	Friends.invites = []
	ProfileSave.profile = _saved["profile"]
	ProfileSave.path = _saved["path"]
	MockLobbyService.time_offset = _saved["offset"]
	MockLobbyService.shared = _saved["table"]
	MockFriendsService.shared = null
	GLSettings.values = _saved["settings"]
	GLSettings.path = _saved["settings_path"]
	GLSettings.using_pad = _saved["pad"]
	MenuMotion.force_reduced = -1
	if str(_saved["kind"]) == "supabase" and Lobbies.backend_kind != "supabase":
		Lobbies.use_supabase()
	for f: String in DirAccess.get_files_at(QA_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QA_DIR + f))


# ================================================================== helpers

func _secret(n: int) -> String:
	return ("%02d" % n).repeat(32)


func _hub(player_name: String) -> FriendsService:
	var h: FriendsService = FriendsService.new()
	h.profile_override = ProfileSave.new_profile()
	h.name_override = player_name
	h.card_override = {"rank": 7}
	h.state_override = {"status": "menu"}
	add_child_autofree(h)
	return h


func _step(h: FriendsService, secs: float = 2.0) -> void:
	MockLobbyService.time_offset += secs
	h._since_call = 999.0
	h._t = 0.0
	h._process(0.0)
	await wait_frames(2)


func _started(player_name: String) -> FriendsService:
	var h: FriendsService = _hub(player_name)
	h.activate()
	await _step(h)
	await _step(h)
	assert_true(h.is_registered(), "%s registered" % player_name)
	return h


func _codes(list: Array) -> Array:
	return list.map(func(p: Dictionary) -> String: return str(p["code"]))


## A backend that answers from the in-memory mock table, except where `script` says otherwise: fn -> a list of
## answers, one per call ("drop": the table runs the call, the answer is lost as "network"; "ok": a plain yes without
## the table; any other text: that error without calling the table; "" or the list used up: `default_for[fn]` if
## set, else the table's own answer). `held`: calls kept unanswered.
class Scripted:
	extends Node
	var script_for: Dictionary = {}
	var default_for: Dictionary = {}
	var sent: Array = []        # [fn, args]
	var hold: bool = false
	var held: Array = []        # [fn, args, cb]

	func request(fn: String, args: Dictionary, cb: Callable) -> void:
		sent.append([fn, args.duplicate(true)])
		if hold:
			held.append([fn, args, cb])
			return
		var plan: Array = script_for.get(fn, [])
		var what: String = str(plan.pop_front()) if not plan.is_empty() else str(default_for.get(fn, ""))
		if what == "ok":
			(func() -> void: cb.call(true, {"state": "ok"}, "")).call_deferred()
			return
		if what != "" and what != "drop":
			(func() -> void: cb.call(false, null, what)).call_deferred()
			return
		var r: Dictionary = MockFriendsService.table().call_fn(fn, args.duplicate(true), MockLobbyService.now())
		if what == "drop":
			(func() -> void: cb.call(false, null, "network")).call_deferred()
			return
		(func() -> void: cb.call(bool(r["ok"]), r["result"], str(r["error"]))).call_deferred()

	func secrets_of(fn: String) -> Array:
		var out: Array = []
		for s: Array in sent:
			if s[0] == fn:
				out.append(str((s[1] as Dictionary).get("secret", "")))
		return out


func _scripted(h: FriendsService, plan: Dictionary = {}) -> Scripted:
	var d: Scripted = Scripted.new()
	d.script_for = plan
	if h.backend != null and is_instance_valid(h.backend):
		h.backend.free()
	h.backend = d
	h.backend_kind = Lobbies.backend_kind
	h._port = Lobbies.mock_port
	h.add_child(d)
	return d


## Two friends through the hub, and Ann's export (the ticket armed on the service).
func _two_friends_and_an_export() -> Array:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	var exported: Dictionary = FriendsRules.export_view(ann.profile_override)
	await _step(ann)   # the heartbeat, then the ticket's hash goes to the service
	await wait_frames(2)
	assert_eq(str(ann.prof()["move_arm"]), "", "the ticket is armed")
	return [ann, bo, exported]


func _pc2(exported: Dictionary) -> FriendsService:
	var pc2: FriendsService = FriendsService.new()
	pc2.profile_override = exported
	pc2.name_override = "Ann"
	pc2.state_override = {"status": "menu"}
	add_child_autofree(pc2)
	return pc2


# ================================================================== A: the move claim

func test_a_claim_whose_answer_was_lost_succeeds_on_retry() -> void:
	for old_sql: bool in [false, true]:
		MockFriendsService.reset()
		var table: MockFriendsBackend = MockFriendsService.table()
		table.claim_again_ok = not old_sql
		var got: Array = await _two_friends_and_an_export()
		var ann: FriendsService = got[0]
		var bo: FriendsService = got[1]
		var pc2: FriendsService = _pc2(got[2])
		var lossy: Scripted = _scripted(pc2, {"move_claim": ["drop"]})
		var what: String = "against %s" % ("0004 (a repeated claim is move_refused)" if old_sql else "0005")
		await _step(pc2)   # the service takes the claim; the answer is lost
		var kept: String = str(pc2.prof()["move_secret"])
		assert_true(FriendsRules.is_secret(kept), "%s: the new secret was kept before the call" % what)
		assert_eq(str((table.players[str(pc2.prof()["id"])] as Dictionary)["hash"]), FriendsRules.hash_secret(kept),
			"%s: (the service did take it)" % what)
		assert_false(pc2.is_registered(), "%s: not known here yet" % what)
		assert_false(pc2.can_start_over(), "%s: a lost answer is not a failed move" % what)
		assert_eq(pc2.status, FriendsService.Status.UNREACHABLE, "%s: try again later" % what)
		await _step(pc2)   # the retry
		await wait_frames(2)
		assert_true(pc2.is_registered(), "%s: the retry moved the list" % what)
		assert_eq(str(pc2.prof()["secret"]), kept, "%s: with the secret the service took" % what)
		assert_eq([str(pc2.prof()["move"]), str(pc2.prof()["move_secret"])], ["", ""], "%s: the ticket and the kept secret are gone" % what)
		assert_eq(lossy.secrets_of("move_claim"), [kept, kept], "%s: every try sent the same secret" % what)
		if old_sql:
			assert_eq(lossy.secrets_of("beat").slice(0, 1), [kept], "0004: a heartbeat with the kept secret told the claim had gone through")
		assert_string_contains(pc2.last_notice, "moved to this PC")
		await _step(pc2)
		assert_eq(_codes(pc2.friends), [bo.my_code()], "%s: the friends came along" % what)
		await _step(ann)
		assert_eq(ann.status, FriendsService.Status.MOVED, "%s: the old PC is told it moved" % what)


func test_rate_limited_on_a_claim_is_not_a_failed_move() -> void:
	var got: Array = await _two_friends_and_an_export()
	var pc2: FriendsService = _pc2(got[2])
	var s: Scripted = _scripted(pc2, {"move_claim": ["rate_limited", "slow_down", "http_503", "network"]})
	var kept: String = ""
	for i: int in 4:
		await _step(pc2)
		if kept == "":
			kept = str(pc2.prof()["move_secret"])
		assert_false(pc2.can_start_over(), "try %d: not a failed move" % i)
		assert_false(pc2._claim_failed)
		assert_eq(str(pc2.prof()["move_secret"]), kept, "try %d: the same kept secret" % i)
	await _step(pc2)
	assert_true(pc2.is_registered(), "then it goes through")
	assert_eq(s.secrets_of("move_claim"), [kept, kept, kept, kept, kept])
	# a real refusal is still one: a ticket that was never armed, and a heartbeat with the kept secret says no
	var thief: FriendsService = _pc2(FriendsRules.export_view(got[0].profile_override))
	thief.profile_override["friends"]["move"] = "w".repeat(64)
	await _step(thief)
	await wait_frames(2)
	assert_true(thief.can_start_over(), "a wrong ticket is a failed move")
	assert_string_contains(thief.status_line(), "couldn't be moved")


func test_the_kept_secret_is_never_exported() -> void:
	var f: Dictionary = FriendsRules.ensure(ProfileSave.profile)
	f["id"] = "0123456789abcdef0123456789abcdef"
	f["code"] = "DFGHJKMNP"
	f["move"] = "t".repeat(64)
	f["move_secret"] = _secret(9)
	var out: Dictionary = FriendsRules.export_view(ProfileSave.profile)
	assert_eq(str(out["friends"]["move_secret"]), "")
	assert_false(JSON.stringify(out).contains(_secret(9)))
	var incoming: Dictionary = {"friends": {"id": "x", "move_secret": _secret(8)}}
	FriendsRules.keep_own_secret(ProfileSave.profile, incoming)
	assert_eq(str(incoming["friends"]["move_secret"]), "", "an imported file never brings one")
	assert_eq(FriendsRules.ensure({"friends": {"move_secret": 5}})["move_secret"], "")


# ================================================================== C: the heartbeat's pace

func test_no_heartbeat_sooner_than_the_interval_while_the_lobby_list_refreshes() -> void:
	var h: FriendsService = await _started("Ann")
	h.state_override = {"status": "lobby", "map": "map00_crossroads", "players": 1, "slots": 4, "lobby": ""}
	await _step(h)   # the heartbeat that reports the lobby
	var n: int = h.calls.size()
	assert_almost_eq(h._t, 20.0, 0.5)
	for i: int in 3:   # Find a Game / the roster: Lobbies.changed every 5 s, nothing of this player changed
		MockLobbyService.time_offset += 5.0
		h._on_lobby_changed()
		h._process(5.0)
		await wait_frames(2)
	assert_eq(h.calls.size(), n, "no heartbeat after 15 s of list refreshes")
	assert_almost_eq(h._t, 5.0, 0.5, "the next one still comes at 20 s")
	# a real change of this player's own state is reported soon
	h.state_override = {"status": "lobby", "map": "map00_crossroads", "players": 2, "slots": 4, "lobby": ""}
	h._on_lobby_changed()
	h._process(0.0)
	await wait_frames(2)
	assert_eq(h.calls.size(), n + 1, "a squadmate came in: reported at once")
	# none during a backoff, whatever pokes it
	_scripted(h, {"beat": ["network"]})
	await _step(h)
	var wait: float = h._t
	assert_gt(wait, 20.0, "backing off")
	h.state_override = {"status": "menu"}
	h._on_lobby_changed()
	h.poke(true)
	assert_eq(h._t, wait, "a poke does not cut the backoff short")


# ================================================================== D: status, focus, invites

func test_status_changed_only_when_the_status_changed() -> void:
	var h: FriendsService = await _started("Ann")
	watch_signals(h)
	await _step(h)
	await _step(h)
	assert_signal_not_emitted(h, "status_changed", "a heartbeat that changed nothing says nothing")
	_scripted(h, {"beat": ["network"]})
	await _step(h)
	assert_signal_emitted(h, "status_changed", "a failure does")


func test_a_failed_invite_leaves_the_button_usable() -> void:
	var ann: FriendsService = await _started("Ann")
	var bo: FriendsService = await _started("Bo")
	ann.add(bo.my_code())
	await wait_frames(2)
	bo.add(ann.my_code())
	await wait_frames(2)
	ann.state_override = {"status": "lobby", "lobby": "KXMRTA", "invite_lobby": "KXMRTA"}   # (no such lobby on the service yet)
	ann.invite(bo.my_code())
	await wait_frames(2)
	assert_false(ann.was_invited(bo.my_code()), "refused: the button still says Invite")
	var table: MockFriendsBackend = MockFriendsService.table()
	table.lobbies.rows["KXMRTA"] = {"code": "KXMRTA", "map_id": "map00_crossroads", "is_public": false, "host_name": "Ann",
		"players": [{"pid": 1}], "fill_bots": false, "status": "open", "max_players": 4, "created_at": MockLobbyService.now(),
		"heartbeat_at": MockLobbyService.now()}
	ann.invite(bo.my_code())
	assert_false(ann.was_invited(bo.my_code()), "not before the answer")
	await wait_frames(2)
	assert_true(ann.was_invited(bo.my_code()), "sent: now it says Invited")


## The autoload as a registered player in an online lobby with three friends online (`backend_plan`: its answers).
func _in_a_lobby(backend_plan: Dictionary) -> Scripted:
	var f: Dictionary = FriendsRules.ensure(ProfileSave.profile)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var list: Array = []
	for i: int in 3:
		list.append({"code": FriendsRules.make_code(rng), "name": "Friend %d" % i, "card": {"rank": i + 1}})
	f["cache"]["friends"] = list
	f["id"] = "x"
	f["code"] = "DFGHJKMNP"
	f["secret"] = _secret(3)
	(f["settings"] as Dictionary)["online"] = true
	Friends.prof()   # (the swapped profile is read)
	Lobbies.state = LobbyService.State.IN_LOBBY
	Net.mode = Net.Mode.HOST
	Net.lobby = {"code": "KXMRTA", "map_id": "map00_crossroads"}
	Net.in_match = false
	for c: Dictionary in Friends.friends:
		Friends.presence[str(c["code"])] = {"code": c["code"], "status": "menu", "lobby": ""}
	Friends._t = 9999.0   # (the autoload's own heartbeat is not what these tests look at)
	var s: Scripted = _scripted(Friends, backend_plan)
	s.default_for = {"beat": "slow_down"}   # a heartbeat that does go out changes nothing here
	return s


func test_the_invite_list_keeps_the_focus() -> void:
	var s: Scripted = _in_a_lobby({"invite": ["no_lobby"]})
	s.hold = false
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var list: FriendsInviteList = FriendsInviteList.new()
	vp.add_child(list)
	await wait_frames(2)
	var first: String = str(Friends.online_friends()[0]["code"])
	var second: String = str(Friends.online_friends()[1]["code"])
	var btn: Button = list.get_node("InviteRow_%s/Invite" % first) as Button
	btn.grab_focus()
	# a heartbeat that changed nothing: the same button keeps the focus (it is not made again)
	Friends.friends_changed.emit()
	Friends.status_changed.emit()
	await wait_frames(2)
	assert_true(is_instance_valid(btn) and not btn.is_queued_for_deletion(), "the row was not made again")
	assert_eq(vp.gui_get_focus_owner(), btn, "the focus stayed")
	# a friend's line changed: the rows are made again and the focus goes to the same friend's button
	Friends.presence[second] = {"code": second, "status": "match", "map": "map00_crossroads", "round": 3}
	Friends.friends_changed.emit()
	await wait_frames(1)
	var again: Button = list.get_node("InviteRow_%s/Invite" % first) as Button
	assert_ne(again, btn, "made again")
	assert_eq(vp.gui_get_focus_owner(), again, "the same friend's Invite has the focus")
	# Invite, refused: nothing changes on the row, the focus stays
	var invites_before: int = Friends.calls.count("invite")
	again.pressed.emit()
	await wait_frames(3)
	assert_eq(Friends.calls.count("invite"), invites_before + 1)
	assert_false((list.get_node("InviteRow_%s/Invite" % first) as Button).disabled, "a failed invite leaves the button usable")
	assert_eq(vp.gui_get_focus_owner(), again)
	# Invite, sent: it reads Invited (greyed) and the focus moves to the nearest row, never off the list
	s.script_for = {"invite": ["ok"]}
	again.pressed.emit()
	await wait_frames(3)
	var sent: Button = list.get_node("InviteRow_%s/Invite" % first) as Button
	assert_eq(sent.text, "Invited")
	assert_true(sent.disabled)
	var now_at: Control = vp.gui_get_focus_owner()
	assert_not_null(now_at, "something in the list still has the focus")
	if now_at != null:
		assert_true(list.is_ancestor_of(now_at), "and it is in the list")
	list.queue_free()


# ================================================================== D: the lobby room and its pages

func _peer(pid: int, nm: String, survivor: String, ready: bool) -> Dictionary:
	var ident: Dictionary = PlayerIdentity.bot_identity(pid + 3, survivor)
	ident.erase("bot")
	return {"peer": 100 + pid, "character": survivor, "ready": ready, "egg_slot": false, "name": nm, "identity": ident,
		"kits": {survivor: {"pistol": "m1911", "habits": []}}}


func _fake_room(as_host: bool, all_ready: bool) -> void:
	Net.mode = Net.Mode.HOST if as_host else Net.Mode.CLIENT
	Net.transport = Net.Transport.WEBRTC
	Net.local_pid = 1 if as_host else 2
	Net.fill_bots = false
	Net.roster = {1: _peer(1, "Hosty", "dutch", true), 2: _peer(2, "Peg", "peg", all_ready)}
	Net.lobby = {"code": "KXMRTA", "map_id": "map00_crossroads", "is_public": true}


func _room(as_host: bool, all_ready: bool) -> Array:
	(FriendsRules.ensure(ProfileSave.profile)["settings"] as Dictionary)["online"] = false   # (the pages call nothing)
	_fake_room(as_host, all_ready)
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var m: MenuLobby = MenuLobby.new()
	vp.add_child(m)
	await wait_frames(4)
	return [vp, m]


func test_closing_friends_opened_from_the_lobby_gives_the_focus_back() -> void:
	var got: Array = await _room(false, false)
	var vp: SubViewport = got[0]
	var m: MenuLobby = got[1]
	assert_eq(str(m.get("_page")), "room")
	var open: Button = m.find_child("FriendsStrip", true, false).get_node("Open") as Button
	open.grab_focus()
	open.pressed.emit()
	await wait_frames(3)
	var page: MenuFriends = null
	for ch: Node in m.get_children():
		if ch is MenuFriends:
			page = ch
	assert_not_null(page, "the Friends page opened over the lobby")
	assert_true(page.is_ancestor_of(vp.gui_get_focus_owner()), "and has the focus")
	# arriving in the room again (a rebuild that would put the focus on Ready) leaves it on the page above
	m.set("_built_key", "home")
	m.rebuild()
	await wait_frames(3)
	assert_true(page.is_ancestor_of(vp.gui_get_focus_owner()), "the room does not take the focus from under the page")
	page.close()
	await wait_frames(4)
	assert_eq(vp.gui_get_focus_owner(), open, "closing it gives the focus back to the button that opened it")
	# the Loadout: its button is made again by the rebuild when the page closes; the focus finds the new one
	(m.content.get_node("Loadout") as Button).grab_focus()
	(m.content.get_node("Loadout") as Button).pressed.emit()
	await wait_frames(3)
	var muster: MenuScreen = null
	for ch2: Node in m.get_children():
		if ch2 is MenuMuster:
			muster = ch2
	assert_not_null(muster, "the Loadout opened over the lobby")
	# (the room is a fake without peers: its kit is not sent, Net.send_kits would RPC to nobody; the rebuild stays)
	for con: Dictionary in muster.closed.get_connections():
		var cb: Callable = con["callable"]
		if cb.get_method() != "_focus_after_page":
			muster.closed.disconnect(cb)
	muster.closed.connect(func() -> void: m._queue_rebuild())
	muster.close()
	await wait_frames(5)
	assert_eq(vp.gui_get_focus_owner(), m.content.get_node_or_null("Loadout"), "and back on Loadout after it closes")
	m.queue_free()
	await wait_frames(1)


func test_a_greyed_start_passes_the_focus_along_the_pinned_row() -> void:
	var got: Array = await _room(true, true)
	var vp: SubViewport = got[0]
	var m: MenuLobby = got[1]
	var start: Button = m.footer.get_node("StartButton") as Button
	assert_eq(vp.gui_get_focus_owner(), start)
	(Net.roster[2] as Dictionary)["ready"] = false
	m.rebuild()
	await wait_frames(3)
	assert_true((m.footer.get_node("StartButton") as Button).disabled)
	var f: Control = vp.gui_get_focus_owner()
	assert_not_null(f)
	if f != null:
		assert_true(m.footer.is_ancestor_of(f), "the focus stays on the pinned row (not the top of the page)")
		assert_false(f is BaseButton and (f as BaseButton).disabled, "on one that can be pressed")
	m.queue_free()
	await wait_frames(1)


func test_the_friends_page_does_not_rebuild_under_a_code_being_typed() -> void:
	var f: Dictionary = FriendsRules.ensure(ProfileSave.profile)
	(f["settings"] as Dictionary)["online"] = false
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var page: MenuFriends = MenuFriends.new()
	page.tab = "add"
	vp.add_child(page)
	await wait_frames(3)
	var field: LineEdit = page.content.find_child("CodeField", true, false) as LineEdit
	field.grab_focus()
	field.text = "DFG-H"
	field.text_changed.emit(field.text)
	Friends.friends = [{"code": "BCDFGHJKM", "name": "New", "card": {}}]   # a heartbeat brought a change
	Friends.friends_changed.emit()
	await wait_frames(3)
	assert_true(is_instance_valid(field) and not field.is_queued_for_deletion(), "the field was not made again while typing")
	assert_eq(vp.gui_get_focus_owner(), field)
	# a heartbeat that changed nothing never rebuilds the page
	var send: Button = page.content.find_child("Send", true, false) as Button
	send.grab_focus()
	await wait_frames(3)
	var field2: LineEdit = page.content.find_child("CodeField", true, false) as LineEdit
	assert_eq(field2.text, "DFG-H", "what was typed is kept when the change is shown")
	var send2: Button = page.content.find_child("Send", true, false) as Button
	Friends.status_changed.emit()
	Friends.friends_changed.emit()
	await wait_frames(3)
	assert_eq(page.content.find_child("Send", true, false), send2, "nothing changed: nothing made again")
	Friends.friends = []
	page.queue_free()
	await wait_frames(1)


# ================================================================== B: Join in a lobby asks first

func test_join_while_hosting_asks_first_and_stay_keeps_the_lobby() -> void:
	_in_a_lobby({})
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var toast: InviteToast = InviteToast.new()
	vp.add_child(toast)
	await wait_frames(1)
	var inv: Dictionary = {"code": str(Friends.friends[0]["code"]), "name": "Friend 0", "card": {}, "lobby": "QWRTYP", "map": "map00_crossroads"}
	Friends.invites = [inv]
	Friends.invite_received.emit(inv)
	assert_eq(toast.current, inv, "the toast may still show in a lobby")
	(toast.get_node("Root/Toast").find_child("Join", true, false) as Button).pressed.emit()
	await wait_frames(2)
	var ask: FriendsJoinConfirm = toast.get_node_or_null("JoinConfirm") as FriendsJoinConfirm
	assert_not_null(ask, "Join asks first")
	assert_eq(Lobbies.state, LobbyService.State.IN_LOBBY, "and has not left")
	assert_eq(Friends.invites.size(), 1, "the invite is still there")
	assert_eq((ask.find_child("Line", true, false) as Label).text, "Leave your lobby and join Friend 0?")
	assert_not_null(ask.find_child("Hosting", true, false), "a host is told the squad's lobby closes")
	var stay: Button = ask.find_child("Stay", true, false) as Button
	assert_eq(vp.gui_get_focus_owner(), stay, "Stay has the focus")
	stay.pressed.emit()
	await wait_frames(2)
	assert_false(is_instance_valid(ask), "Stay closes the question")
	assert_eq(Lobbies.state, LobbyService.State.IN_LOBBY, "and keeps the lobby")
	assert_eq(Friends.invites.size(), 1)
	# B is Stay too; Join runs the join
	var joined: Array = []
	var ask2: FriendsJoinConfirm = FriendsJoinConfirm.join_or_ask(vp, "Bo", func() -> void: joined.append(1))
	await wait_frames(1)
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	ask2._input(ev)
	await wait_frames(1)
	assert_false(is_instance_valid(ask2))
	assert_eq(joined, [], "B: nothing joined")
	var ask3: FriendsJoinConfirm = FriendsJoinConfirm.join_or_ask(vp, "Bo", func() -> void: joined.append(1))
	await wait_frames(1)
	(ask3.find_child("Join", true, false) as Button).pressed.emit()
	assert_eq(joined, [1], "Join joins")
	# a guest is not told about closing; outside a lobby nothing asks
	Net.mode = Net.Mode.CLIENT
	var ask4: FriendsJoinConfirm = FriendsJoinConfirm.join_or_ask(vp, "Bo", func() -> void: pass)
	await wait_frames(1)
	assert_null(ask4.find_child("Hosting", true, false), "a guest leaves; nothing closes for the others")
	ask4.stay_here()
	Lobbies.state = LobbyService.State.IDLE
	Net.mode = Net.Mode.OFFLINE
	assert_null(FriendsJoinConfirm.join_or_ask(vp, "Bo", func() -> void: joined.append(2)), "not in a lobby: no question")
	assert_eq(joined, [1, 2])
	await wait_frames(1)


func test_join_on_the_friends_page_in_a_lobby_asks_first() -> void:
	_in_a_lobby({})
	(Friends.prof()["settings"] as Dictionary)["online"] = false   # (so opening the page calls nothing)
	var code: String = str(Friends.friends[0]["code"])
	Friends.presence[code] = {"code": code, "status": "lobby", "lobby": "QWRTYP", "players": 1, "slots": 4}
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var page: MenuFriends = MenuFriends.new()
	vp.add_child(page)
	await wait_frames(3)
	(page.content.get_node("Friend_%s/Join" % code) as Button).pressed.emit()
	await wait_frames(1)
	assert_not_null(page.get_node_or_null("JoinConfirm"), "Join on a friend asks first")
	assert_eq(Lobbies.state, LobbyService.State.IN_LOBBY)
	page.queue_free()
	await wait_frames(1)


# ================================================================== E, F

func test_the_label_of_a_greyed_switch_does_nothing() -> void:
	var flips: Array = []
	var r: HBoxContainer = MenuKit.switch_row("Cheats", false, func(on: bool) -> void: flips.append(on))
	add_child_autofree(r)
	var sw: CheckButton = r.find_child("Switch", true, false) as CheckButton
	var label: Label = r.get_child(0) as Label
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	sw.disabled = true
	label.gui_input.emit(click)
	assert_false(sw.button_pressed, "greyed: the click on its words changes nothing")
	assert_eq(flips, [])
	sw.disabled = false
	label.gui_input.emit(click)
	assert_true(sw.button_pressed, "a live one still toggles from its words")
	assert_eq(flips, [true])


func test_the_player_panel_is_placed_again_when_it_grows() -> void:
	var mm: Control = (load("res://gravelight/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child_autofree(mm)
	await wait_frames(3)
	var strip: Control = mm.get_node("PlayerStrip") as Control
	var right: float = strip.position.x + strip.get_combined_minimum_size().x
	var wide: Control = Control.new()
	wide.custom_minimum_size = Vector2(strip.get_combined_minimum_size().x + 300.0, 10.0)
	strip.get_child(0).add_child(wide)   # what a longer friends line does
	await wait_frames(2)
	assert_almost_eq(strip.position.x + strip.get_combined_minimum_size().x, right, 1.0, "its right edge stays where it was")
	var toasts: int = 0
	for c: Node in mm.get_children():
		if c is InviteToast:
			toasts += 1
	assert_eq(toasts, 1, "(and laying out again added nothing)")


# ================================================================== G: answers for another profile

func test_an_answer_for_an_old_profile_is_dropped() -> void:
	var h: FriendsService = _hub("Ann")
	var s: Scripted = _scripted(h)
	s.hold = true
	h.activate()
	await _step(h)
	assert_eq(s.held.size(), 1, "the register is on its way")
	var old: Dictionary = h.profile_override
	h.profile_override = ProfileSave.new_profile()   # an import meanwhile
	var cb: Callable = s.held[0][2]
	cb.call(true, {"id": "abc", "code": "DFGHJKMNP"}, "")
	assert_eq([h.my_code(), str(h.prof()["id"])], ["", ""], "the old profile's code did not land in the new one")
	assert_eq(str(FriendsRules.ensure(old)["code"]), "", "(nor in the old one: it is no longer this hub's)")
	assert_false(h._busy, "and the hub is free for the new profile")
	# a heartbeat's no_player for the old profile does not wipe the new one
	var f: Dictionary = h.prof()
	f["id"] = "new-id"
	f["code"] = "BCDFGHJKM"
	f["secret"] = _secret(4)
	s.held.clear()
	await _step(h)
	assert_eq(s.held.size(), 1)
	assert_eq(str(s.held[0][0]), "beat")
	var beat_cb: Callable = s.held[0][2]
	h.profile_override = ProfileSave.new_profile()
	var f2: Dictionary = h.prof()
	f2["id"] = "other"
	f2["code"] = "CDFGHJKMN"
	f2["secret"] = _secret(5)
	beat_cb.call(false, null, "no_player")
	assert_eq([str(h.prof()["id"]), h.my_code()], ["other", "CDFGHJKMN"], "the answer of the old identity is dropped")
	assert_false(h.code_renewed)


# ================================================================== H: the mock's 0005 rules

func test_the_address_key_and_the_limits_per_address() -> void:
	assert_eq(MockFriendsBackend.ip_key("203.0.113.7"), "203.0.113.7")
	assert_eq(MockFriendsBackend.ip_key(" 203.0.113.7 "), "203.0.113.7")
	assert_eq(MockFriendsBackend.ip_key("2001:db8:aa:bb:1:2:3:4"), "2001:db8:aa:bb::/64")
	assert_eq(MockFriendsBackend.ip_key("2001:0db8:00aa:00bb:ffff::9"), "2001:db8:aa:bb::/64", "the same /64 written otherwise")
	assert_ne(MockFriendsBackend.ip_key("2001:db8:aa:bc::1"), MockFriendsBackend.ip_key("2001:db8:aa:bb::1"), "the next /64 is another")
	assert_eq(MockFriendsBackend.ip_key("::ffff:203.0.113.7"), "203.0.113.7", "IPv4 written as IPv6")
	assert_eq(MockFriendsBackend.ip_key("not an address"), "not an address")
	assert_eq(MockFriendsBackend.ip_key(""), "")
	var b: MockFriendsBackend = MockFriendsBackend.new(MockLobbyBackend.new())
	var per_hour: int = int(b.lim["registers_per_ip_hour"])
	for n: int in per_hour:
		assert_true(bool(b.register(_secret(n), "P", {}, T0, "2001:db8:aa:bb::%x" % (n + 1))["ok"]))
	assert_eq(b.register(_secret(60), "P", {}, T0, "2001:db8:aa:bb:ffff:ffff:ffff:ffff")["error"], "rate_limited",
		"every address of one /64 shares the limit")
	assert_true(bool(b.register(_secret(61), "P", {}, T0, "2001:db8:aa:bc::1")["ok"]), "the next /64 does not")


func test_a_refused_register_counts_and_server_full_is_returned() -> void:
	var b: MockFriendsBackend = MockFriendsBackend.new(MockLobbyBackend.new())
	b.lim["players_max"] = 1
	assert_true(bool(b.register(_secret(1), "P", {}, T0, "203.0.113.9")["ok"]))
	var per_hour: int = int(b.lim["registers_per_ip_hour"])
	for n: int in per_hour - 1:
		var r: Dictionary = b.register(_secret(10 + n), "P", {}, T0 + 61.0 * n, "203.0.113.9")
		assert_eq([r["error"], r["raised"]], ["server_full", false], "try %d: returned (the try counted)" % n)
	assert_eq(b.register(_secret(40), "P", {}, T0 + 400.0, "203.0.113.9")["error"], "rate_limited", "a flood of them meets the limit")
	assert_true(bool(b.register(_secret(1), "P", {}, T0 + 401.0, "203.0.113.9")["ok"]), "the same secret again still answers")


func test_the_same_claim_again_answers_and_is_not_counted() -> void:
	var b: MockFriendsBackend = MockFriendsBackend.new(MockLobbyBackend.new())
	var r: Dictionary = b.register(_secret(1), "A", {}, T0)
	var a: Dictionary = r["result"]
	b.move_arm(a["id"], _secret(1), FriendsRules.hash_secret("t".repeat(64)), T0)
	assert_true(bool(b.move_claim(a["code"], "t".repeat(64), _secret(2), T0 + 1.0, "203.0.113.5")["ok"]))
	var logged: int = b._log.size()
	var again: Dictionary = b.move_claim(a["code"], "t".repeat(64), _secret(2), T0 + 2.0, "203.0.113.5")
	assert_true(bool(again["ok"]), "the same claim twice succeeds twice")
	assert_eq(again["result"], {"id": a["id"], "code": a["code"]})
	assert_eq(b._log.size(), logged, "and the second is not a counted try")
	assert_eq(b.move_claim(a["code"], "t".repeat(64), _secret(3), T0 + 3.0, "203.0.113.5")["error"], "move_refused",
		"a different secret after it is refused")
	b.claim_again_ok = false
	assert_eq(b.move_claim(a["code"], "t".repeat(64), _secret(2), T0 + 4.0)["error"], "move_refused", "(0004 answered so)")
