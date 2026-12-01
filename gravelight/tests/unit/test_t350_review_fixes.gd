extends GutTest
## T-350 review: the defects a code review of UPDATE 22's in-match squad work (T-304) found.

var _social: SquadSocial = null


func before_each() -> void:
	ProfileSave.profile = ProfileSave.new_profile()
	Net.invalidate_identity()
	Cosmetics.reload()
	ChalkRules.reload()
	_social = SquadSocial.new()
	add_child_autofree(_social)


func after_each() -> void:
	for a: StringName in [&"gesture_wheel", &"quick_chat"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	SquadWheel.capturing = false
	BotCommandWheel.capturing = false


# ---------------------------------------------------------------- 1: the bleed-out bar in a solo match

func test_solo_hud_hides_the_bleed_out_bar() -> void:
	assert_null(Net.session, "a plain solo match has no session")
	var hud: CoopHud = CoopHud.new()
	add_child_autofree(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: ProgressBar = hud.get("_bar") as ProgressBar
	assert_not_null(bar)
	assert_false(bar.visible, "no empty bar in the lower middle of a solo HUD")


# ---------------------------------------------------------------- 2: a wheel whose key came up while paused

func test_wheel_closes_when_its_key_is_no_longer_held() -> void:
	if not InputMap.has_action(&"gesture_wheel"):
		InputMap.add_action(&"gesture_wheel")
	var w: SquadWheel = _social.wheel
	assert_true(w.open("gesture"))
	assert_true(w.key_up(), "opened with the key not held (the release came while paused): cancel it")
	Input.action_press(&"gesture_wheel")
	assert_false(w.key_up(), "the key is held: stays open")
	Input.action_release(&"gesture_wheel")
	assert_true(w.key_up())
	w.close()
	assert_false(w.key_up(), "a closed wheel never reports a missed release")
	assert_false(SquadWheel.capturing)


func test_command_wheel_closes_when_its_key_is_no_longer_held() -> void:
	if not InputMap.has_action(&"bot_command"):
		InputMap.add_action(&"bot_command")
	var w: BotCommandWheel = BotCommandWheel.new()
	add_child_autofree(w)
	w.setup(null)
	assert_false(w.key_up(), "closed")
	w.open()
	assert_true(w.key_up(), "open with the key up: cancel")
	Input.action_press(&"bot_command")
	assert_false(w.key_up())
	Input.action_release(&"bot_command")
	w.close()
	assert_false(BotCommandWheel.capturing)


# ---------------------------------------------------------------- 3: a rejoining client gets the numbers and the marks

func test_state_broadcast_carries_the_numbers_and_the_chalk_marks() -> void:
	var map: Node3D = Node3D.new()
	add_child_autofree(map)
	_social.map = map
	_social.stats = {1: {"kills": 12, "heads": 5, "downs": 2, "revives": 1, "medals": 3}, 2: {"kills": 4, "heads": 0, "downs": 0, "revives": 2, "medals": 0}}
	_social._net_chalk(2, "chalk_kilroy", Vector3(1, 1, 1), Vector3.BACK)
	(_social.chalks[2] as ChalkMark).round_passed()
	var wire: Dictionary = bytes_to_var(var_to_bytes(_social.net_state()))   # as the RPC carries it
	var joiner: SquadSocial = SquadSocial.new()
	add_child_autofree(joiner)
	var map2: Node3D = Node3D.new()
	add_child_autofree(map2)
	joiner.map = map2
	var changed: Array = [0]
	joiner.stats_changed.connect(func() -> void: changed[0] = int(changed[0]) + 1)
	joiner.apply_net(wire)
	assert_eq(int(joiner.numbers(1)["kills"]), 12)
	assert_eq(int(joiner.numbers(1)["medals"]), 3)
	assert_eq(int(joiner.numbers(2)["revives"]), 2)
	assert_eq(changed[0], 1)
	var m: ChalkMark = joiner.chalks.get(2) as ChalkMark
	assert_not_null(m, "the chalk mark that was on the wall before the client joined")
	assert_eq(m.chalk_id, "chalk_kilroy")
	assert_lt(m.strength(), 1.0, "as dim as the others see it")
	assert_true(m.spot.is_equal_approx(Vector3(1, 1, 1)))
	joiner.apply_net(wire)   # the next broadcast: nothing new, nothing doubled
	assert_eq(changed[0], 1, "an identical state is not a change")
	assert_eq(joiner.chalks.size(), 1)
	joiner.apply_net("junk")
	joiner.apply_net({"s": 5, "c": [[1], "x", [3, "chalk_not_real", Vector3.ZERO, Vector3.UP, 0]]})
	assert_eq(joiner.chalks.size(), 1, "malformed or unknown entries are ignored")


# ---------------------------------------------------------------- 4: the right stick picks a gesture, bot mode stays on

func test_bot_mode_ignores_input_while_a_squad_wheel_is_open() -> void:
	assert_false(PlayerBot.input_is_not_play())
	SquadWheel.capturing = true
	assert_true(PlayerBot.input_is_not_play(), "picking a gesture with the stick is not taking over")
	SquadWheel.capturing = false
	BotCommandWheel.capturing = true
	assert_true(PlayerBot.input_is_not_play())


# ---------------------------------------------------------------- 5, 6, 8, 9: the data

func test_quick_chat_is_not_sticky_in_the_voice_queue() -> void:
	var ns: Array = GLVO.rules.get("player_nonsticky", [])
	assert_true(ns.has("QC"), "a quick-chat call expires from the queue like any line")
	assert_eq(int((GLVO.rules.get("player_category_priority", {}) as Dictionary).get("QC", 1)), 2, "still above chatter")
	assert_false(ns.has("DOWN") or ns.has("REVIVE"), "downs and revives still wait their turn")


func test_a_queued_quick_chat_line_is_not_sticky_but_a_down_is() -> void:
	GLVO.always_pass_chance = true
	GLVO.reset_match()
	GameState.character_id = &"peg"
	assert_true(GLVO.say_as(1, "DOWN", 1.0))
	assert_true(GLVO.play_local(&"qc_on_me_peg", 1), "a call waits behind a down")
	var q: Array = GLVO._queue[&"player"]
	assert_gt(q.size(), 0)
	assert_false(bool((q[0] as Dictionary).get("sticky", true)), "the quick-chat line expires after queue_expiry")
	assert_lt(float((q[0] as Dictionary)["expires"]), INF)
	GLVO.reset_match()
	GLVO.always_pass_chance = false
	GameState.character_id = &"dutch"


func test_input_defaults_doc_has_no_repeated_sentence() -> void:
	var d: Dictionary = GLData.load_json("res://data/gravelight/input_defaults.json")
	var doc: String = str(d.get("_doc", ""))
	assert_eq(doc.count("jet_airbrake (B / Y, held"), 1, "the T-332 sentence appears once")


func test_squad_social_keys_are_all_read() -> void:
	var c: Dictionary = SquadSocial.cfg()
	assert_false((c["gesture"] as Dictionary).has("pose_blend_s"), "never read: removed")
	assert_false((c["chalk"] as Dictionary).has("min_floor_ny"), "never read: removed")
	assert_true((c["feed"] as Dictionary).has("card_gap_px"), "read by SquadFeed's canvas")
