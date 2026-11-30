extends GutTest
## UPDATE 22 section 7 (T-304): gestures, chalk marks, quick chat, the feed, the lineup, the Scoreboard's numbers.

var _social: SquadSocial = null
var _bodies: Array[Player] = []


func before_each() -> void:
	ProfileSave.profile = ProfileSave.new_profile()
	Net.invalidate_identity()
	Cosmetics.reload()
	ChalkRules.reload()
	_social = SquadSocial.new()
	add_child_autofree(_social)
	_bodies.clear()


func after_each() -> void:
	for b: Player in _bodies:
		if is_instance_valid(b):
			b.free()
	_bodies.clear()


func _body(pid: int) -> Player:
	var p: Player = Player.new()
	p.player_id = pid
	_bodies.append(p)
	_social.test_bodies[pid] = p
	return p


# ---------------------------------------------------------------- the rules

func test_block_reasons() -> void:
	assert_eq(SquadSocial.block_reason({}), "", "standing: fine")
	assert_eq(SquadSocial.block_reason({"downed": true}), "downed")
	assert_eq(SquadSocial.block_reason({"carry": true}), "busy", "a ladder, a zip line, a horse, the jet")
	assert_eq(SquadSocial.block_reason({"mantling": true}), "busy")
	assert_eq(SquadSocial.block_reason({"spectating": true}), "out")
	assert_eq(SquadSocial.block_reason({"dead": true}), "out")


func test_state_of_reads_the_body() -> void:
	var p: Player = _body(1)
	assert_eq(SquadSocial.block_reason(SquadSocial.state_of(p)), "")
	p.downed = true
	assert_eq(SquadSocial.block_reason(SquadSocial.state_of(p)), "downed")
	p.downed = false
	p.carry = Node.new()
	assert_eq(SquadSocial.block_reason(SquadSocial.state_of(p)), "busy", "carried (climbing, zip-lining, driving)")
	p.carry.free()
	p.carry = null
	p.mantling = true
	assert_eq(SquadSocial.block_reason(SquadSocial.state_of(p)), "busy")


func test_cooldown_maths_and_data() -> void:
	assert_almost_eq(SquadSocial.cooldown_left(10.0, 11.0, 2.5), 1.5, 0.001)
	assert_eq(SquadSocial.cooldown_left(10.0, 20.0, 2.5), 0.0)
	var c: Dictionary = SquadSocial.cfg()
	for k: String in ["gesture", "chalk", "quick_chat"]:
		assert_gt(float((c[k] as Dictionary)["cooldown_s"]), 0.0, "%s has a cooldown" % k)
	assert_eq(int((c["chalk"] as Dictionary)["fade_rounds"]), 2, "fades after 2 rounds")


func test_wheel_ids_must_be_on_the_senders_own_wheel() -> void:
	var id: Dictionary = Net.identity(1)
	assert_true(SquadSocial.gesture_allowed(id, "gesture_wave"))
	assert_false(SquadSocial.gesture_allowed(id, "gesture_clap"), "known, but not on the default wheel")
	assert_false(SquadSocial.gesture_allowed(id, "gesture_dab"), "unknown")
	assert_true(SquadSocial.line_allowed(id, "qc_on_me"))
	assert_false(SquadSocial.line_allowed(id, "qc_nice_shot"), "known, not one of the 8 slots")
	assert_false(SquadSocial.line_allowed(id, "go to hell"), "free text is never a line")


func test_vo_keys() -> void:
	assert_eq(SquadSocial.vo_key("qc_on_me", "dutch"), "qc_on_me_dutch")
	var lines: Dictionary = GLData.load_json("res://data/gravelight/vo/lines.json")
	for r: Dictionary in Cosmetics.rows("quick_chat"):
		for sv: String in Cosmetics.SURVIVORS:
			var key: String = SquadSocial.vo_key(str(r["id"]), sv)
			assert_true(lines.has(key), "%s is in lines.json" % key)
			assert_eq(str((lines.get(key, {}) as Dictionary).get("text", "")), str(r["text"]), "its subtitle is the line")


func test_data_rows() -> void:
	assert_eq(Cosmetics.default_list("gesture", 4).size(), 4, "four default gestures")
	assert_eq(Cosmetics.default_list("quick_chat", 8).size(), 8, "eight default lines")
	for r: Dictionary in Cosmetics.rows("gesture"):
		var pose: String = str(r.get("pose", ""))
		assert_true(RemoteBody.GESTURE_ONE_HAND.has(pose) or RemoteBody.GESTURE_BOTH.has(pose), "%s has a pose" % r["id"])
		assert_ne(str(r.get("text", "")), "", "%s has a feed line" % r["id"])
	assert_gte(Cosmetics.rows("gesture").size(), 8, "the starting four and unlockables")
	for r2: Dictionary in Cosmetics.rows("chalk"):
		assert_true(r2.has("art"), "%s has art" % r2["id"])


# ---------------------------------------------------------------- the host judges (offline: the same code path)

func test_gesture_reaches_everyone_and_is_checked() -> void:
	_body(1)
	watch_signals(_social)
	_social.net_by_gesture(1, "gesture_wave")
	assert_signal_emitted_with_parameters(_social, "gesture_played", [1, "gesture_wave"])
	assert_eq(_social.events.size(), 1)
	_social.net_by_gesture(1, "gesture_clap")   # not on the wheel
	_social.net_by_gesture(1, 42)               # not even a string
	assert_eq(_social.events.size(), 1, "forged asks are refused")


func test_gesture_cooldown_on_the_host() -> void:
	_body(1)
	_social.net_by_gesture(1, "gesture_wave")
	_social.net_by_gesture(1, "gesture_salute")
	assert_eq(_social.events.size(), 1, "the second one inside the cooldown is dropped")


func test_gesture_refused_while_downed_or_carried() -> void:
	var p: Player = _body(1)
	p.downed = true
	_social.net_by_gesture(1, "gesture_wave")
	assert_eq(_social.events.size(), 0, "downed")
	p.downed = false
	p.carry = Node.new()
	_social.net_by_gesture(1, "gesture_wave")
	assert_eq(_social.events.size(), 0, "on a ladder / zip line / driving")
	p.carry.free()
	p.carry = null
	_social.net_by_gesture(1, "gesture_wave")
	assert_eq(_social.events.size(), 1, "and fine once free")


func test_local_request_checks_wheel_and_state() -> void:
	var r: Dictionary = _social.request_gesture("gesture_clap")
	assert_false(bool(r["ok"]), "not on your wheel")
	_body(1)
	assert_true(bool(_social.request_gesture("gesture_wave")["ok"]))
	r = _social.request_gesture("gesture_salute")
	assert_false(bool(r["ok"]))
	assert_eq(str(r["reason"]), "cooldown")


func test_quick_chat_preset_only_and_cooldown() -> void:
	_body(1)
	watch_signals(_social)
	_social.net_by_quick_chat(1, "qc_on_me")
	assert_signal_emitted_with_parameters(_social, "quick_chat_said", [1, "qc_on_me", "On me!"])
	_social.net_by_quick_chat(1, "qc_thanks")
	assert_eq(_social.events.size(), 1, "cooldown")
	_social.net_by_quick_chat(1, "hello there")
	assert_eq(_social.events.size(), 1, "no free text")
	_social._last.clear()
	_social.net_by_quick_chat(1, "qc_nice_shot")
	assert_eq(_social.events.size(), 1, "a line that isn't on the wheel is refused")


func test_a_downed_player_can_still_call_for_help() -> void:
	var p: Player = _body(1)
	p.downed = true
	_social.net_by_quick_chat(1, "qc_need_help")
	assert_eq(_social.events.size(), 1)
	p.downed = false
	p.spectating = true
	_social._last.clear()
	_social.net_by_quick_chat(1, "qc_need_help")
	assert_eq(_social.events.size(), 1, "but not while bled out and watching")


# ---------------------------------------------------------------- chalk marks

func test_chalk_one_per_player_and_fades_after_two_rounds() -> void:
	var map: Node3D = Node3D.new()
	add_child_autofree(map)
	_social.map = map
	_social._net_chalk(1, "chalk_kilroy", Vector3(1, 1, 1), Vector3.BACK)
	var first: ChalkMark = _social.chalks[1] as ChalkMark
	assert_not_null(first)
	_social._net_chalk(1, "chalk_arrow", Vector3(2, 1, 1), Vector3.BACK)
	assert_eq(_social.chalks.size(), 1, "one per player at a time")
	assert_true(first.is_queued_for_deletion(), "the old one is gone")
	_social._net_chalk(2, "chalk_kilroy", Vector3(3, 1, 1), Vector3.LEFT)
	assert_eq(_social.chalks.size(), 2)
	var m: ChalkMark = _social.chalks[1] as ChalkMark
	assert_almost_eq(m.strength(), 1.0, 0.001)
	_social._on_round_started(2, false)
	assert_lt(m.strength(), 1.0, "dimmer after a round")
	assert_true(_social.chalks.has(1))
	_social._on_round_started(3, false)
	assert_false(_social.chalks.has(1), "gone after 2 rounds")
	assert_true(m.is_queued_for_deletion())


func test_chalk_refuses_bad_wire_values() -> void:
	var map: Node3D = Node3D.new()
	add_child_autofree(map)
	_social.map = map
	_social._net_chalk(1, "chalk_not_real", Vector3.ZERO, Vector3.UP)
	_social._net_chalk(1, "chalk_kilroy", Vector3(INF, 0, 0), Vector3.UP)
	_social._net_chalk(1, "chalk_kilroy", Vector3.ZERO, Vector3(NAN, 0, 0))
	assert_eq(_social.chalks.size(), 0)
	_social.net_by_chalk(1, "not a vector", null)
	_social.net_by_chalk(1, Vector3(1, 1, 1), null)   # no body to look through
	assert_eq(_social.chalks.size(), 0)


func test_chalk_decal_geometry() -> void:
	for n: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.UP, Vector3(0.3, 0.2, 0.9).normalized()]:
		var b: Basis = ChalkMark.basis_for(n)
		assert_almost_eq(b.y.dot(n.normalized()), 1.0, 0.001, "the decal projects against the surface")
		assert_almost_eq(b.x.length(), 1.0, 0.001)
		assert_almost_eq(b.x.dot(b.y), 0.0, 0.001)
		assert_almost_eq(b.z.dot(b.x), 0.0, 0.001)
	var wall: Basis = ChalkMark.basis_for(Vector3.BACK)
	assert_lt(wall.z.y, -0.9, "the picture's top is up on a wall")


func test_every_chalk_mark_draws_and_caches() -> void:
	for r: Dictionary in Cosmetics.rows("chalk"):
		var t: ImageTexture = ChalkMark.texture_for(str(r["id"]))
		assert_not_null(t, "%s has a texture" % r["id"])
		var img: Image = t.get_image()
		var inked: int = 0
		for y: int in range(0, img.get_height(), 2):
			for x: int in range(0, img.get_width(), 2):
				if img.get_pixel(x, y).a > 0.2:
					inked += 1
		assert_gt(inked, 40, "%s has chalk on it" % r["id"])
		assert_eq(ChalkMark.texture_for(str(r["id"])), t, "cached")


# ---------------------------------------------------------------- the Scoreboard's numbers

func test_numbers_counted_from_the_relayed_events() -> void:
	GLBus.enemy_killed.emit(&"zombie", &"head", &"m1911", 2)
	GLBus.enemy_killed.emit(&"zombie", &"torso", &"m1911", 2)
	GLBus.player_downed.emit(2)
	GLBus.player_revived.emit(2, 1)
	ProfileSave.medal_awarded.emit(1, "medal_door_crew")
	var n2: Dictionary = _social.numbers(2)
	assert_eq(int(n2["kills"]), 2)
	assert_eq(int(n2["heads"]), 1)
	assert_eq(int(n2["downs"]), 1)
	assert_eq(int(_social.numbers(1)["revives"]), 1, "the reviver is credited")
	assert_eq(int(_social.numbers(1)["medals"]), 1)
	assert_eq(int(_social.numbers(9)["kills"]), 0, "a stranger is all zeros")


func test_solo_board_has_one_row_with_every_column() -> void:
	GLBus.enemy_killed.emit(&"zombie", &"head", &"m1911", 1)
	var rows: Array = CoopHud.board_rows(null, null, _social)
	assert_eq(rows.size(), 1, "plain solo: one row, you")
	var r: Dictionary = rows[0]
	for k: String in ["kills", "heads", "downs", "revives", "medals", "ping", "host", "scrip", "you"]:
		assert_true(r.has(k), k)
	assert_eq(int(r["kills"]), 1)
	assert_eq(int(r["heads"]), 1)
	assert_true(bool(r["you"]))
	assert_false(bool(r["host"]), "no host marker offline")
	assert_eq(int(r["ping"]), -1)
	assert_eq(CoopHud.ping_label(-1), "—", "no ping offline")
	assert_eq(CoopHud.ping_label(37), "37 ms")
	assert_eq(CoopHud.ping_label(-2), "host")


func test_rtt_is_shared_and_capped() -> void:
	_social.on_rtt(2, 42)
	_social.on_rtt(3, 99999)
	assert_eq(_social.ping_of(2), 42)
	assert_eq(_social.ping_of(3), 999, "capped")
	assert_eq(_social.ping_of(9), -1)
	var other: SquadSocial = SquadSocial.new()
	add_child_autofree(other)
	other.apply_rtt(_social.rtt_ms)
	assert_eq(other.ping_of(2), 42, "a client reads what the host measured")


func test_scoreboard_draws_with_the_new_columns() -> void:
	var sb: CoopHud.Scoreboard = CoopHud.Scoreboard.new()
	sb.font = MenuKit.mono_font()
	sb.stamp = MenuKit.stamp_font()
	sb.rows = CoopHud.board_rows(null, null, _social)
	add_child_autofree(sb)
	sb.size = Vector2(1920, 1080)
	sb.queue_redraw()
	await wait_physics_frames(2)
	assert_true(sb.is_inside_tree(), "drawn without an error")
	var long_name: String = CoopHud.fit_name(sb.font, "AVeryLongUsernameOf24Chars", 20, 216.0)
	assert_lt(long_name.length(), 27, "fit_name still cuts long names")


# ---------------------------------------------------------------- the feed

func test_feed_rows_cap_expire_and_toggle() -> void:
	var f: SquadFeed = _social.feed
	f.add(1, "A", "x", Color.WHITE)
	for i: int in 9:
		f.add(1, "row %d" % i, "x", Color.WHITE)
	assert_eq(f.rows.size(), int((SquadSocial.cfg()["feed"] as Dictionary)["rows"]), "the stack is capped")
	f._process(100.0)
	assert_eq(f.rows.size(), 0, "rows expire")
	GLSettings.values["squad_feed"] = false
	f.add(1, "hidden", "x", Color.WHITE)
	assert_eq(f.rows.size(), 0, "the setting off hides the events")
	f.add(1, "\"On me!\"", "x", Color.WHITE, SquadFeed.KIND_CHAT)
	assert_eq(f.rows.size(), 1, "but a line someone said to you still shows")
	GLSettings.values["squad_feed"] = true


func test_feed_listens_to_medals_revives_downs_and_doors() -> void:
	var f: SquadFeed = _social.feed
	ProfileSave.medal_awarded.emit(1, "medal_door_crew")
	GLBus.player_revived.emit(2, 1)
	GLBus.player_downed.emit(2)
	GLBus.door_opened.emit(&"door_x", 1)
	assert_eq(f.rows.size(), 4, str(f.titles()))
	assert_string_contains(f.titles()[0], "MEDAL")
	assert_string_contains(f.titles()[1], "REVIVED")
	_social._net_gesture(1, "gesture_wave")
	assert_eq(f.rows.size(), 5, "a gesture too")


# ---------------------------------------------------------------- the lineup

func test_lineup_duration_never_exceeds_the_opening() -> void:
	assert_eq(SquadLineup.duration(3.5, 3.5), 3.5)
	assert_eq(SquadLineup.duration(9.0, 3.5), 3.5, "clamped to the opening")
	assert_eq(SquadLineup.duration(3.5, 2.0), 2.0)
	var lc: Dictionary = SquadSocial.cfg()["lineup"]
	var d: float = SquadLineup.duration(float(lc["seconds"]), float(lc["opening_cap_s"]))
	assert_between(d, 3.0, 4.0, "3-4 seconds")
	assert_lte(d, RoundManager.INTRO_SECONDS, "inside the first round's own intro")
	assert_true(SquadLineup.should_show(2, true))
	assert_false(SquadLineup.should_show(1, true), "alone there is no squad")
	assert_false(SquadLineup.should_show(4, false), "the setting")


func test_lineup_never_delays_the_rounds_timers() -> void:
	RoundManager.start_game(2)
	var before: float = RoundManager.break_left
	var l: SquadLineup = SquadLineup.new()
	add_child_autofree(l)
	l._cfg = SquadSocial.cfg()["lineup"]
	l.seconds_total = 3.5
	l.entries = [{"pid": 1, "name": "A", "survivor": "DUTCH", "tex": PlayerCard.for_pid(1, PlayerCard.Size.MEDIUM), "col": Color.WHITE}]
	l._canvas = SquadLineup.Canvas.new()
	l._canvas.lineup = l
	l.add_child(l._canvas)
	l.set_process(true)
	var was_paused: bool = get_tree().paused
	var blocked: bool = GameState.input_blocked
	for i: int in 10:
		RoundManager._process(0.25)   # the round's own clock, as the engine ticks it
		l._process(0.0)               # the lineup beside it
		assert_eq(get_tree().paused, was_paused, "it never pauses the game")
		assert_eq(GameState.input_blocked, blocked, "or blocks input")
	assert_almost_eq(RoundManager.break_left, before - 2.5, 0.001, "the intro timer ran at full speed under the lineup")
	RoundManager.stop()


func test_lineup_runs_its_length_and_skips() -> void:
	var l: SquadLineup = SquadLineup.new()
	add_child_autofree(l)
	l._cfg = SquadSocial.cfg()["lineup"]
	l.seconds_total = 3.5
	l.entries = [{"pid": 1, "name": "A", "survivor": "DUTCH", "tex": PlayerCard.for_pid(1, PlayerCard.Size.MEDIUM), "col": Color.WHITE}]
	l._canvas = SquadLineup.Canvas.new()
	l._canvas.lineup = l
	l.add_child(l._canvas)
	assert_true(l.is_showing())
	assert_almost_eq(l.alpha_of(0), 0.0, 0.01, "fades in")
	l.elapsed = 1.5
	assert_almost_eq(l.alpha_of(0), 1.0, 0.01, "holds")
	l.elapsed = 3.45
	assert_lt(l.alpha_of(0), 0.2, "fades out at the end")
	l.elapsed = 1.0
	var k: InputEventKey = InputEventKey.new()
	k.pressed = true
	k.physical_keycode = KEY_W
	l._input(k)
	assert_true(l.skipped, "any key skips")
	assert_false(l.is_showing())


func test_lineup_ignores_a_key_held_from_loading() -> void:
	var l: SquadLineup = SquadLineup.new()
	add_child_autofree(l)
	l.seconds_total = 3.5
	l.elapsed = 0.1
	var k: InputEventKey = InputEventKey.new()
	k.pressed = true
	l._input(k)
	assert_false(l.skipped, "the first 0.3 s don't count")


# ---------------------------------------------------------------- the wheel

func test_wheel_slots_come_from_the_identity() -> void:
	var g: Array[StringName] = SquadWheel.slots_for("gesture", Net.identity(1))
	assert_eq(g.size(), 4)
	var q: Array[StringName] = SquadWheel.slots_for("quick_chat", Net.identity(1))
	assert_eq(q.size(), 8)
	assert_eq(SquadWheel.label_of("gesture", "gesture_wave"), "Wave")
	assert_eq(SquadWheel.slots_for("gesture", {"gestures": ["gesture_wave", "junk"]}).size(), 1, "unknown ids never reach the wheel")


func test_wheel_opens_and_sends_the_picked_slot() -> void:
	_body(1)
	var w: SquadWheel = _social.wheel
	assert_true(w.open("gesture"))
	assert_true(SquadWheel.capturing, "the camera leaves the stick to it")
	w.state.pointer = Vector2(0, -100)   # straight up: the first slot
	assert_eq(w.state.selected_command(), &"gesture_salute")
	w.confirm()
	assert_false(SquadWheel.capturing)
	assert_eq(_social.events.size(), 1)
	assert_eq(str(_social.events[0]["id"]), "gesture_salute")


func test_wheel_cancelled_from_the_middle() -> void:
	_body(1)
	var w: SquadWheel = _social.wheel
	w.open("quick_chat")
	w.confirm()
	assert_eq(_social.events.size(), 0, "nothing picked: nothing sent")


# ---------------------------------------------------------------- the editor

func test_editor_writes_only_unlocked_ids() -> void:
	var p: Dictionary = ProfileSave.new_profile()
	assert_false(MenuSquadEditor.apply_slot(p, "gesture", 0, "gesture_halt"), "locked (Prestige 1)")
	assert_false(MenuSquadEditor.apply_slot(p, "gesture", 0, "gesture_dab"), "unknown")
	assert_false(MenuSquadEditor.apply_slot(p, "gesture", 4, "gesture_wave"), "no fifth slot")
	assert_eq((p["gestures"] as Array)[0], "gesture_salute")
	(p["unlocked"] as Array).append("gesture_clap")
	assert_true(MenuSquadEditor.apply_slot(p, "gesture", 0, "gesture_clap"))
	assert_eq((p["gestures"] as Array)[0], "gesture_clap")
	assert_true(MenuSquadEditor.apply_slot(p, "gesture", 1, "gesture_clap"), "an id already on the wheel swaps")
	assert_eq((p["gestures"] as Array)[0], "gesture_thumbs_up")
	assert_false(MenuSquadEditor.apply_one(p, "chalk_crow"), "Prestige 1")
	assert_true(MenuSquadEditor.apply_one(p, "chalk_kilroy"))
	assert_false(MenuSquadEditor.apply_slot(p, "quick_chat", 0, "free text"), "no free text")


func test_editor_pages_open() -> void:
	for k: String in ["gesture", "chalk", "quick_chat"]:
		var e: MenuSquadEditor = MenuSquadEditor.new(k)
		add_child_autofree(e)
		await wait_physics_frames(2)
		assert_gt(e.content.get_child_count(), 1, "%s lists something" % k)
	var c: MenuCustomize = MenuCustomize.new()
	add_child_autofree(c)
	await wait_physics_frames(2)
	for nm: String in ["Gestures", "ChalkMarks", "QuickChat"]:
		var b: Button = c.content.find_child(nm, true, false) as Button
		assert_not_null(b, nm)
		if b != null:
			assert_false(b.disabled, "%s is live" % nm)


# ---------------------------------------------------------------- a gesture on the body

func test_remote_body_plays_a_gesture() -> void:
	var rb: RemoteBody = RemoteBody.new()
	add_child_autofree(rb)
	rb.setup(&"dutch", 2)
	assert_eq(rb.gesture_now(), &"")
	rb.play_gesture("gesture_wave")
	assert_eq(rb.gesture_now(), &"wave")
	for i: int in 30:
		rb.update_pose(0.05, 0.0, 0.0, 0)
	assert_eq(rb.gesture_now(), &"wave", "still going at 1.5 s")
	for i2: int in 40:
		rb.update_pose(0.05, 0.0, 0.0, 0)
	assert_eq(rb.gesture_now(), &"", "over after pose_s")
	rb.play_gesture("gesture_clap")
	rb.update_pose(0.1, 0.0, 0.0, 0)
	assert_eq(rb.gesture_now(), &"clap")
	rb.play_gesture("gesture_not_real")
	assert_eq(rb.gesture_now(), &"clap", "an unknown id changes nothing")


func test_gesture_hand_positions_differ_per_pose() -> void:
	var c: Transform3D = Transform3D.IDENTITY
	var seen: Dictionary = {}
	for pose: String in RemoteBody.GESTURE_ONE_HAND:
		var v: Vector3 = RemoteBody.gesture_hand(StringName(pose), c, c, 0.3, 1.0)
		assert_true(v.is_finite(), pose)
		seen[v] = true
	assert_gte(seen.size(), 6, "the poses put the hand in different places")


# ---------------------------------------------------------------- pings

func test_a_ping_marker_carries_the_pingers_card() -> void:
	var ids_before: Array = GameState.player_ids.duplicate()
	var bots_before: Array = GameState.bot_ids.duplicate()
	GameState.player_ids = [1, 2]
	GameState.bot_ids = [2]
	var wm: WorldMarks = WorldMarks.new()
	add_child_autofree(wm)
	var it: Dictionary = wm._make({"id": 1, "pos": Vector3.ZERO, "kind": "go", "owner": 2})
	var card: Sprite3D = it.get("card") as Sprite3D
	assert_not_null(card, "the pinger's mini card is on the marker")
	if card != null:
		assert_eq(card.texture, PlayerCard.for_pid(2, PlayerCard.Size.SMALL, 0.0), "the cached card texture, not a new one")
		assert_true(card.fixed_size and card.billboard != BaseMaterial3D.BILLBOARD_DISABLED, "it faces the player at a steady size")
	GameState.player_ids = [1]
	GameState.bot_ids = []
	var alone: Dictionary = wm._make({"id": 2, "pos": Vector3.ZERO, "kind": "go", "owner": 1})
	assert_false(alone.has("card"), "alone there is nobody to tell apart")
	GameState.player_ids = ids_before
	GameState.bot_ids = bots_before
