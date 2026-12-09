extends GutTest
## T-397 (UPDATE 30), the menus' looking pass: the spacing and type scales exist and MenuKit's makers use them; one
## focus look; the key hints come from one place; the places kept for Friends and the Store are empty unless a frame
## asks for their labels; MenuKit.keep_centred no longer feeds on the page's own size (the lobby room with the map
## vote on overflowed the script stack every frame); every Co-op page and the lobby room build with the longest
## strings on a 16:9 and a 16:10 screen without leaving the screen, with no label wider than its box; the D-pad
## reaches every control; the room's pinned Ready / Start; the plain next step for every failure line.
##
## Sizes: the project stretches a 1920x1080 canvas (canvas_items, expand), so 1920x1080 and 1280x720 are the same
## layout in canvas units. The second size here is the other shape the game runs in: 16:10 (a 1280x800 handheld is a
## 1920x1200 canvas). The frames at both pixel sizes are made by tools_src/shots_front_door.tscn.

const LONG_NAME: String = "Maximilian Wolfeschlegel"   # 24 letters: the longest a display name can be
const LONG_MAP: String = "map04a_thalbach"             # "Fernflug — Act I: Werk Thalbach", the longest map name
const SIZES: Array = [Vector2i(1920, 1080), Vector2i(1920, 1200)]

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = {"profile": ProfileSave.profile.duplicate(true), "path": ProfileSave.path, "settings": GLSettings.values.duplicate(true),
		"settings_path": GLSettings.path, "kind": Lobbies.backend_kind, "mode": Net.mode, "transport": Net.transport, "pid": Net.local_pid,
		"roster": Net.roster.duplicate(true), "lobby": Net.lobby.duplicate(true), "fill": Net.fill_bots, "lobbies": Lobbies.lobbies.duplicate(true),
		"pad": GLSettings.using_pad}
	ProfileSave.path = "user://_test_u30_menus_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.profile["display_name"] = LONG_NAME
	ProfileSave.profile["maps_unlocked"] = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", LONG_MAP]
	GLSettings.path = "user://_test_u30_menus_settings.cfg"
	MockLobbyService.shared = MockLobbyBackend.new()
	Lobbies.use_mock(0)
	MenuMotion.force_reduced = 1
	MenuKit.show_slots = false


func after_each() -> void:
	Lobbies.stop_browsing()
	Net.mode = _saved["mode"]
	Net.transport = _saved["transport"]
	Net.local_pid = _saved["pid"]
	Net.roster = _saved["roster"]
	Net.lobby = _saved["lobby"]
	Net.fill_bots = _saved["fill"]
	Lobbies.lobbies = _saved["lobbies"]
	MockLobbyService.shared = null
	if str(_saved["kind"]) == "supabase":
		Lobbies.use_supabase()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GLSettings.path))
	ProfileSave.path = _saved["path"]
	ProfileSave.profile = _saved["profile"]
	GLSettings.values = _saved["settings"]
	GLSettings.path = _saved["settings_path"]
	GLSettings.using_pad = _saved["pad"]
	MenuMotion.force_reduced = -1
	MenuKit.show_slots = false


# ================================================================== helpers

## A screen of its own size to build a page in (each viewport has its own focus).
func _stage(px: Vector2i) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.size = px
	vp.disable_3d = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	return vp


func _lobby_on(vp: SubViewport) -> MenuLobby:
	var m: MenuLobby = MenuLobby.new()
	vp.add_child(m)
	await wait_frames(3)
	return m


func _page(m: MenuLobby, page: String) -> void:
	m.set("_page", page)
	m.set("_status", "")
	m.rebuild()
	await wait_frames(3)


## Thirty public games: a 24-letter host on the longest map, a full one, every tag.
func _rows(n: int) -> Array:
	var out: Array = []
	var maps: PackedStringArray = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", LONG_MAP]
	var tags: Array = [[], ["casual"], ["high_round"], ["egg_hunt", "casual"], ["campaign"], ["casual", "high_round", "egg_hunt", "campaign"]]
	for i: int in n:
		var players: Array = []
		for k: int in (4 if i % 5 == 4 else 1 + i % 3):
			players.append({"pid": k + 1, "name": LONG_NAME if k == 0 else "Peg", "character": "dutch", "ready": k == 0})
		out.append({"code": "AAAA%s%s" % [LobbyService.CODE_ALPHABET[i / 24], LobbyService.CODE_ALPHABET[i % 24]], "status": "open",
			"map_id": LONG_MAP if i % 2 == 0 else maps[i % maps.size()], "is_public": true, "host_name": LONG_NAME if i % 3 == 0 else "Peg %d" % i,
			"players": players, "fill_bots": i % 2 == 0, "max_players": 4, "tags": tags[i % tags.size()]})
	return out


func _peer(pid: int, nm: String, survivor: String, ready: bool) -> Dictionary:
	var ident: Dictionary = PlayerIdentity.bot_identity(pid + 3, survivor)
	ident.erase("bot")
	return {"peer": 100 + pid, "character": survivor, "ready": ready, "egg_slot": false, "name": nm, "identity": ident,
		"kits": {survivor: {"pistol": "m1911", "habits": []}}}


## The room as the page reads it, without a connection: four players with the longest names on the longest map,
## the vote on, every tag, Classic Rules. `as_host` false: the same room seen by player 2.
func _fake_room(as_host: bool = true, all_ready: bool = false) -> void:
	Net.mode = Net.Mode.HOST if as_host else Net.Mode.CLIENT
	Net.transport = Net.Transport.WEBRTC
	Net.local_pid = 1 if as_host else 2
	Net.fill_bots = false
	Net.roster = {1: _peer(1, LONG_NAME, "dutch", true), 2: _peer(2, "Wolfeschlegelsteinhausen Jr", "peg", all_ready),
		3: _peer(3, LONG_NAME, "deacon", true), 4: _peer(4, "Wren", "wren", all_ready)}
	Net.lobby = {"code": "KXMRTA", "map_id": LONG_MAP, "is_public": true, "classic": true, "vote_on": true,
		"tags": ["casual", "high_round", "egg_hunt", "campaign"], "egg_mode": EggMode.MODES[EggMode.MODES.size() - 1],
		"vote": {"maps": [LONG_MAP, "map01_kaltenbrunn", "map02_totenhafen"], "votes": {1: LONG_MAP}}}


func _labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	for n: Node in root.find_children("*", "Label", true, false):
		if (n as Label).is_visible_in_tree():
			out.append(n as Label)
	return out


## The page stays on the screen, nothing in the list is wider than the list, and no label is wider than its box.
func _assert_fits(m: MenuScreen, vp: SubViewport, what: String) -> void:
	var root: Control = m.get("_page_root") as Control
	assert_almost_eq(root.size.x, float(vp.size.x), 1.0, "%s: the page is as wide as the screen, not wider" % what)
	assert_almost_eq(root.size.y, float(vp.size.y), 1.0, "%s: the page is as tall as the screen, not taller" % what)
	var scroll: ScrollContainer = m.get("_scroll") as ScrollContainer
	assert_lte(m.content.get_combined_minimum_size().x, scroll.size.x + 1.0, "%s: the list fits its column" % what)
	for l: Label in _labels(m):
		if l.clip_text or l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue   # cut with an ellipsis, or wrapped: it takes the width it is given
		assert_lte(l.get_minimum_size().x, l.size.x + 1.0, "%s: '%s' is not wider than its box" % [what, l.text.substr(0, 40)])
	for b: Node in m.find_children("*", "Button", true, false):
		var bt: Button = b as Button
		if bt.is_visible_in_tree():
			assert_lte(bt.get_combined_minimum_size().x, bt.size.x + 1.0, "%s: the button '%s' is not wider than its box" % [what, bt.text.substr(0, 40)])


## Every control the D-pad can reach from where the page puts the focus (walking up, down, left and right).
func _reachable(from: Control) -> Dictionary:
	var seen: Dictionary = {from: true}
	var todo: Array[Control] = [from]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var n: Control = c.find_valid_focus_neighbor(side as Side)
			if n != null and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


func _assert_all_reached(m: MenuScreen, vp: SubViewport, what: String) -> void:
	var start: Control = vp.gui_get_focus_owner()
	assert_not_null(start, "%s: something has the focus when the page opens" % what)
	if start == null:
		return
	var seen: Dictionary = _reachable(start)
	for c: Control in MenuKit.focusables(m):
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		assert_true(seen.has(c), "%s: the D-pad reaches %s '%s'" % [what, c.get_class(), str(c.get("text")).substr(0, 30)])


# ================================================================== the scales and the pieces

func test_the_spacing_and_type_scales_exist() -> void:
	var space: Dictionary = MenuKit.cfg().get("space", {})
	var last: int = 0
	for k: String in MenuKit.SPACE_KEYS:
		assert_true(space.has(k), "ui.json space has the step '%s'" % k)
		assert_eq(MenuKit.gap(k), int(space.get(k, -1)), "gap('%s') is the table's value" % k)
		assert_gt(MenuKit.gap(k), last, "the steps grow (%s)" % k)
		last = MenuKit.gap(k)
	last = 0
	for k: String in MenuKit.TYPE_KEYS:
		assert_true((MenuKit.cfg().get("scale", {}) as Dictionary).has(k), "ui.json scale has the step '%s'" % k)
		assert_gt(MenuKit.size(k), last, "the type steps grow (%s)" % k)
		last = MenuKit.size(k)
	assert_gte(MenuKit.size("body"), 18, "a sentence a player must read is never under 18 px on the 1080 canvas")
	for k: String in ["page_margin", "page_pad", "panel_alpha", "shade_alpha", "plate_alpha", "focus_alpha", "primary_w", "primary_h", "tile_h",
			"row_h", "back_w", "back_h", "main_link", "main_link_first", "sub_link", "lobby_label_w", "code_w", "seats_w", "empty_slot_h", "survivor_w"]:
		assert_true((MenuKit.cfg().get("menu", {}) as Dictionary).has(k), "ui.json menu has '%s'" % k)
	assert_gt(int(MenuKit.menu("main_link_first")), int(MenuKit.menu("main_link")), "PLAY is the biggest link of the main column")


func test_the_makers_use_the_scales() -> void:
	var p: Button = MenuKit.primary("Start", Callable())
	autofree(p)
	assert_eq(p.custom_minimum_size, Vector2(float(MenuKit.menu("primary_w")), float(MenuKit.menu("primary_h"))))
	assert_eq(p.get_theme_font_size("font_size"), MenuKit.size("subheading"))
	assert_eq(str(p.get_meta("kind")), "primary")
	var normal: StyleBoxFlat = p.get_theme_stylebox("normal") as StyleBoxFlat
	assert_almost_eq(normal.bg_color.r, MenuKit.BLOOD.r, 0.01, "the one filled action is dried blood")
	var q: Button = MenuKit.quiet_button("Back", Callable())
	autofree(q)
	assert_eq(q.get_theme_font_size("font_size"), MenuKit.size("body_large"))
	assert_almost_eq((q.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a, 0.0, 0.001, "a quiet action has no box")
	var t: Button = MenuKit.tile("Host a Game", "Open a lobby.", Callable())
	autofree(t)
	assert_eq(t.custom_minimum_size.y, float(MenuKit.menu("tile_h")))
	assert_eq(t.get_theme_font_size("font_size"), MenuKit.size("heading"))
	assert_eq(t.text, "Host a Game", "the tile's name is the button's own text")
	assert_eq(t.get_child_count(), 0, "its plain line is not one of its children (it takes no input)")
	assert_eq(str(t.get_meta("line")), "Open a lobby.")
	var r: Button = MenuKit.row_button(Callable())
	autofree(r)
	assert_eq(r.custom_minimum_size.y, float(MenuKit.menu("row_h")))
	var body: HBoxContainer = MenuKit.row_body(r)
	assert_eq(body.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the row is the button: its columns take no input")
	assert_eq(body.get_theme_constant("separation"), MenuKit.gap("l"))
	var c: PanelContainer = MenuKit.chip("Ready", MenuKit.READY, true)
	autofree(c)
	assert_eq((c.get_node("Text") as Label).text, "READY")
	assert_eq((c.get_node("Text") as Label).get_theme_font_size("font_size"), MenuKit.size("caption"))
	var card: PanelContainer = MenuKit.card("l")
	autofree(card)
	assert_eq((card.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left, float(MenuKit.gap("l")))
	var h: Label = MenuKit.heading("Squad 2 / 4")
	autofree(h)
	assert_eq(h.text, "SQUAD 2 / 4")
	assert_eq(h.get_theme_font_size("font_size"), MenuKit.size("body"))
	var n: PanelContainer = MenuKit.notice("Couldn't reach the lobby service.", "error", "Check your connection.")
	autofree(n)
	assert_eq((n.find_child("What", true, false) as Label).text, "Couldn't reach the lobby service.")
	assert_eq((n.find_child("Next", true, false) as Label).text, "Check your connection.")
	assert_eq((n.find_child("Next", true, false) as Label).get_theme_font_size("font_size"), MenuKit.size("body"))
	var one: Label = MenuKit.one_line(MenuKit.text("body", LONG_NAME))
	autofree(one)
	assert_true(one.clip_text and one.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "a line that cannot grow")
	assert_lt(one.get_minimum_size().x, 40.0, "so it never pushes its row wider")


func test_one_focus_look() -> void:
	var b: Button = MenuKit.button("Go", Callable())
	add_child_autofree(b)
	var fx: Array = b.get_meta(MenuMotion.META_FX)
	assert_eq(fx.size(), 1, "the plate, and nothing else (no underline)")
	var plate: ColorRect = fx[0] as ColorRect
	assert_almost_eq(plate.color.r, MenuKit.BLOOD.r, 0.01, "the focus is dried blood")
	assert_true(plate.show_behind_parent, "behind the button, so its text stays paper on it")
	assert_eq(plate.modulate.a, 0.0, "nothing until it has the focus")
	b.grab_focus()
	await wait_frames(2)
	MenuMotion.finish(b)
	var own: Button = Button.new()
	add_child_autofree(own)
	MenuMotion.feedback(own, MenuKit.VIOLET)
	assert_eq((own.get_meta(MenuMotion.META_FX) as Array).size(), 2, "a control with an accent of its own keeps the wash and the underline")
	var focus: StyleBoxFlat = MenuKit.theme().get_stylebox("focus", "Button") as StyleBoxFlat
	assert_almost_eq(focus.border_color.r, MenuKit.BLOOD_EDGE.r, 0.01, "the theme's focus edge is the same red")
	assert_almost_eq(focus.border_color.g, MenuKit.BLOOD_EDGE.g, 0.01)
	assert_ne(MenuKit.theme().get_color("font_focus_color", "Button"), MenuKit.GOLD, "gold is for what is chosen, not for where you are")
	var chosen: Button = MenuKit.button("Dutch", Callable())
	autofree(chosen)
	MenuKit.mark_chosen(chosen)
	assert_eq(chosen.get_theme_color("font_color"), MenuKit.GOLD, "your pick is gold")


func test_the_key_hints_come_from_one_place() -> void:
	assert_eq(MenuKit.hint_text(false), "ENTER  select      ESC  back")
	assert_eq(MenuKit.hint_text(true), "A  select      B  back")
	assert_eq(MenuKit.hint_text(true, [["tab", "next tab"]]), "LB / RB  next tab")
	GLSettings.using_pad = false
	var k: MenuKit.KeyHints = MenuKit.key_hints()
	add_child_autofree(k)
	await wait_frames(2)
	assert_eq(k.text(), MenuKit.hint_text(false))
	assert_eq(k.get_child_count(), 2, "a key cap and its word per pair")
	GLSettings.using_pad = true
	await wait_frames(2)
	assert_eq(k.text(), MenuKit.hint_text(true), "it follows the device in hand")
	var s: MenuStats = MenuStats.new()
	add_child_autofree(s)
	await wait_frames(2)
	assert_not_null(s.find_child("KeyHints", true, false), "every page has the hint line")
	assert_not_null(s.footer, "and a place for pinned actions")
	assert_eq(s.footer.get_child_count(), 0, "empty unless the page fills it")


func test_the_places_kept_for_friends_and_the_store() -> void:
	for make: Callable in [MenuKit.slot_friends, MenuKit.slot_store]:
		var off: Control = make.call()
		autofree(off)
		assert_eq(off.get_child_count(), 0, "empty in the game")
		assert_eq(off.get_combined_minimum_size(), Vector2.ZERO, "and takes no room")
		assert_eq(off.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(str(MenuKit.slot_friends().name), "SlotFriends")
	assert_eq(str(MenuKit.slot_store().name), "SlotStore")
	MenuKit.show_slots = true
	var on: Control = MenuKit.slot_friends()
	autofree(on)
	assert_not_null(on.get_node_or_null("Placeholder"), "a labelled box only when a frame asks for it")
	MenuKit.show_slots = false


func test_a_row_of_buttons_is_wired_left_to_right() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	add_child_autofree(row)
	var a: Button = MenuKit.button("Refresh", Callable())
	var b: Button = MenuKit.button("Back", Callable())
	var c: Button = MenuKit.button("Gone", Callable())
	c.focus_mode = Control.FOCUS_NONE
	for x: Button in [a, c, b]:
		row.add_child(x)
	MenuKit.wire_row(row)
	assert_eq(a.get_node(a.focus_neighbor_right), b, "right of the first is the next one that takes the focus")
	assert_eq(b.get_node(b.focus_neighbor_left), a)
	assert_eq(a.get_node(a.focus_neighbor_left), a, "the ends stop")
	assert_eq(b.get_node(b.focus_neighbor_right), b)


func test_keep_centred_follows_the_screen_not_the_page() -> void:
	var vp: SubViewport = _stage(Vector2i(1920, 1080))
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp.add_child(margin)
	var wide: Control = Control.new()
	wide.custom_minimum_size = Vector2(2600, 100)   # a page wider than the screen (the room with the vote on, before)
	margin.add_child(wide)
	MenuKit.keep_centred(margin, 56.0)
	await wait_frames(3)
	assert_eq(margin.get_theme_constant("margin_left"), 56, "the margin is the base on a 16:9 screen, whatever the page's width")
	assert_eq(margin.get_theme_constant("margin_right"), 56)
	var ultra: SubViewport = _stage(Vector2i(3440, 1080))
	var m2: MarginContainer = MarginContainer.new()
	m2.set_anchors_preset(Control.PRESET_FULL_RECT)
	ultra.add_child(m2)
	MenuKit.keep_centred(m2, 56.0)
	await wait_frames(2)
	assert_eq(m2.get_theme_constant("margin_left"), 56 + int(MenuKit.frame_inset(Vector2(3440, 1080))), "still centred on an ultrawide screen")


# ================================================================== the pages

func test_every_coop_page_builds_and_fits_at_both_shapes() -> void:
	for px: Vector2i in SIZES:
		var vp: SubViewport = _stage(px)
		var m: MenuLobby = await _lobby_on(vp)
		for page: String in ["name", "home", "create", "join", "lan"]:
			await _page(m, page)
			assert_gt(m.content.get_child_count(), 0, "%s has content" % page)
			_assert_fits(m, vp, "%s at %s" % [page, px])
		for n: int in [0, 3, 30]:
			Lobbies.lobbies = _rows(n)
			await _page(m, "browse")
			Lobbies.stop_browsing()
			_assert_fits(m, vp, "find a game with %d at %s" % [n, px])
			var rows: int = 0
			for c: Node in m.content.get_children():
				if str(c.name).begins_with("Lobby_"):
					rows += 1
			assert_eq(rows, n, "one row per public game (%d)" % n)
			assert_eq(m.content.find_child("Empty", false, false) != null, n == 0, "the empty list says so, and only then")
		m.set("_status", LobbyService.friendly("network"))
		m.set("_page", "home")
		m.rebuild()
		await wait_frames(3)
		_assert_fits(m, vp, "home with an error at %s" % px)
		var notice: Control = m.content.get_node_or_null("Notice") as Control
		assert_not_null(notice, "a failure is a notice, not a line")
		if notice != null:
			assert_ne((notice.find_child("Next", true, false) as Label).text, "", "and it says what to do next")
		m.queue_free()
		await wait_frames(1)


func test_the_room_builds_and_fits_with_the_longest_strings() -> void:
	for px: Vector2i in SIZES:
		for as_host: bool in [true, false]:
			_fake_room(as_host)
			var vp: SubViewport = _stage(px)
			var m: MenuLobby = await _lobby_on(vp)
			await wait_frames(3)
			var what: String = "the room (%s) at %s" % ["host" if as_host else "guest", px]
			assert_eq(str(m.get("_page")), "room")
			_assert_fits(m, vp, what)
			for pid: int in [1, 2, 3, 4]:
				assert_not_null(m.content.get_node_or_null("Slot%d" % pid), "%s: seat %d" % [what, pid])
			assert_not_null(m.content.find_child("MapVote", true, false), "%s: the map vote" % what)
			assert_not_null(m.content.find_child("ShareCode", true, false), "%s: Copy invite" % what)
			assert_eq((m.content.find_child("Code", true, false) as Label).text, "KXMRTA", "%s: the join code" % what)
			var note: Label = m.footer.get_node_or_null("RoomNote") as Label
			assert_not_null(note, "%s: the pinned line says what is going on" % what)
			if as_host:
				var start: Button = m.footer.get_node_or_null("StartButton") as Button
				assert_not_null(start, "the host's Start is pinned under the list")
				assert_true(start.disabled, "greyed while someone is not ready")
				assert_string_contains(note.text, "Waiting for", "and the line beside it says who")
				assert_string_contains(note.text, "Wren")
				assert_not_null(m.footer.get_node_or_null("CampaignButton"))
				assert_not_null(m.content.find_child("Kick", true, false), "the host can remove a player")
				assert_true((m.content.find_child("Cheats", true, false) as CheckButton).disabled, "Cheats is greyed in a public lobby (T-357)")
			else:
				var ready: Button = m.footer.get_node_or_null("ReadyButton") as Button
				assert_not_null(ready, "a guest's Ready is pinned under the list")
				assert_eq(ready.text, "Ready")
				assert_eq(vp.gui_get_focus_owner(), ready, "and has the focus when the room opens")
				assert_null(m.footer.get_node_or_null("StartButton"), "a guest has no Start")
				assert_null(m.content.find_child("Kick", true, false))
			assert_not_null(m.footer.get_node_or_null("LeaveButton"))
			m.queue_free()
			await wait_frames(1)
			Net.mode = Net.Mode.OFFLINE


func test_start_is_lit_when_everyone_is_ready() -> void:
	_fake_room(true, true)
	var vp: SubViewport = _stage(SIZES[0])
	var m: MenuLobby = await _lobby_on(vp)
	await wait_frames(3)
	var start: Button = m.footer.get_node_or_null("StartButton") as Button
	assert_false(start.disabled)
	assert_eq(start.text, "Start", "the button's word did not change")
	assert_eq(str(start.get_meta("map_id")), LONG_MAP, "the vote's pick")
	assert_eq(vp.gui_get_focus_owner(), start, "the thing to press now has the focus")
	# a rebuild (the roster changed) keeps the focus on the pinned action
	m.rebuild()
	await wait_frames(3)
	assert_eq(vp.gui_get_focus_owner(), m.footer.get_node_or_null("StartButton"), "and keeps it through a rebuild")
	m.queue_free()
	await wait_frames(1)
	Net.mode = Net.Mode.OFFLINE


func test_the_dpad_reaches_every_control() -> void:
	var vp: SubViewport = _stage(SIZES[0])
	var m: MenuLobby = await _lobby_on(vp)
	GLSettings.using_pad = true   # the letter keys of the name, code and address pages are there
	for page: String in ["name", "home", "create", "join", "lan"]:
		await _page(m, page)
		_assert_all_reached(m, vp, page)
	Lobbies.lobbies = _rows(30)
	await _page(m, "browse")
	Lobbies.stop_browsing()
	_assert_all_reached(m, vp, "find a game with 30")
	m.queue_free()
	await wait_frames(1)
	for as_host: bool in [true, false]:
		_fake_room(as_host, true)
		var vp2: SubViewport = _stage(SIZES[0])
		var room: MenuLobby = await _lobby_on(vp2)
		await wait_frames(3)
		_assert_all_reached(room, vp2, "the room (%s)" % ("host" if as_host else "guest"))
		room.queue_free()
		await wait_frames(1)
		Net.mode = Net.Mode.OFFLINE


# ================================================================== words

func test_every_failure_line_has_a_next_step() -> void:
	var lines: PackedStringArray = [Net.HOST_LEFT, Net.LOST_HOST, "The host removed you from the lobby.", LobbyRules.kicked_message(12.0),
		"Couldn't reach the host.", "No answer from the host (timed out).", "Couldn't connect to that lobby (timed out after 15 s).",
		"Couldn't connect to 10.0.0.7:24785 (Can't connect).", "Couldn't host on port 24785 (Already in use).", "Couldn't download the map.",
		"Online play needs WebRTC, which this build doesn't have (addons/webrtc missing).", "No lobby service is configured.",
		"A join code is 6 letters.", "Something nobody wrote a line for."]
	for code: String in [MockLobbyBackend.ERR_NOT_FOUND, MockLobbyBackend.ERR_FULL, MockLobbyBackend.ERR_CLOSED, MockLobbyBackend.ERR_RATE,
			MockLobbyBackend.ERR_ONE_OPEN, "server_full", "network", "not_configured", "something_else"]:
		lines.append(LobbyService.friendly(code))
	for line: String in lines:
		var next: String = MenuLobby.next_step(line)
		assert_gt(next.length(), 20, "'%s' has a next step" % line)
		assert_true(next.ends_with("."), "a sentence: %s" % next)
		assert_false(line.contains(next), "and it adds something to the line")
	assert_string_contains(MenuLobby.next_step(LobbyService.friendly(MockLobbyBackend.ERR_NOT_FOUND)), "six letters")
	assert_string_contains(MenuLobby.next_step(LobbyService.friendly(MockLobbyBackend.ERR_FULL)), "Find a Game")
	assert_string_contains(MenuLobby.next_step(LobbyService.friendly("server_full")), "Wait a minute")
	assert_string_contains(MenuLobby.next_step(LobbyService.friendly("network")), "Local Network")
	assert_string_contains(MenuLobby.next_step(Net.HOST_LEFT), "Host a new game")
	assert_string_contains(MenuLobby.next_step(Net.LOST_HOST), "Try joining again")


func test_the_room_says_who_it_is_waiting_for() -> void:
	assert_eq(MenuLobby.waiting_text(PackedStringArray()), "")
	assert_eq(MenuLobby.waiting_text(PackedStringArray(["Peg"])), "Waiting for Peg to be ready")
	assert_eq(MenuLobby.waiting_text(PackedStringArray(["Peg", "Wren"])), "Waiting for Peg and Wren to be ready")
	assert_eq(MenuLobby.waiting_text(PackedStringArray(["Peg", "Wren", "Tomas"])), "Waiting for Peg, Wren and Tomas to be ready")


func test_a_public_game_in_one_line() -> void:
	var row: Dictionary = {"host_name": "Peg", "map_id": "map00_crossroads", "players": [{"pid": 1}], "max_players": 4, "fill_bots": true, "tags": ["casual"]}
	assert_eq(MenuLobby.lobby_row_text(row), "Peg   ·   %s   ·   1/4   ·   bots   ·   Casual" % LobbyService.map_name("map00_crossroads"))
	assert_true(MenuLobby.lobby_row_text(row, true).begins_with("Played with you before"))
	assert_eq(MenuLobby.browse_count_text(1), "1 public game, refreshed every %d s" % int(LobbyService.BROWSE_REFRESH_S))
	assert_string_contains(MenuLobby.browse_count_text(12), "12 public games")
