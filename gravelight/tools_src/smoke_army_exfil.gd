extends Node
## Run the live event alongside the round scheduler. Each vote gets a fresh match.
var fails := 0
var map: MapRoot
var ex: Node
var capture := false

func _ready() -> void:
	ProfileSave.path = "user://_qa_army.json"
	GLSettings.path = "user://_qa_army.cfg"
	ProfileSave.profile = ProfileSave.new_profile()
	capture = DisplayServer.get_name() != "headless"
	run.call_deferred()

func check(ok: bool, text: String) -> void:
	print("[army] ", text, " ", "PASS" if ok else "FAIL")
	if not ok:
		fails += 1

func wait_until(test: Callable, seconds: float) -> bool:
	for tick in ceili(seconds * Engine.physics_ticks_per_second):
		if test.call():
			return true
		await get_tree().physics_frame
	return test.call()

func has_title() -> bool:
	for node: Node in map.find_children("*", "Label", true, false):
		if (node as Label).text == "SQUAD EVACUATED" and (node as Label).is_visible_in_tree():
			return true
	return false

func shot(tag: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/army_"+tag+".jpg",0.92)

func run() -> void:
	GameState.bot_count = 0
	for mode: String in (["accept"] if capture else ["decline","timeout","accept"]):
		Campaign.reset()
		map = load("res://gravelight/maps/map00_crossroads/map00.tscn").instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		GameState.god_mode = true
		for i in 20:
			await get_tree().physics_frame
		map.get_node("Gameplay/InnOpening").cancel()
		ex = map.get_node("Extraction")
		check(ex != null and ex.stage == &"idle", mode+" not offered at start")
		if ex == null:
			break
		RoundManager.debug_set_round(30)
		var came := await wait_until(func() -> bool: return ex.stage == &"arriving", 10.0)
		check(came and RoundManager.current_round == 30 and ex.has_node("Transport"),mode+" arrives in town")
		ex.net_by_vote(1, &"army", true)
		check(ex.votes.is_empty(), "no early votes")
		var ready := await wait_until(func() -> bool: return ex.stage == &"offer", 8.0)
		check(ready,mode+" ballot")
		if not ready:
			break
		ex.net_by_vote(999, &"army", true)
		ex.net_by_vote(1, &"stale", true)
		check(ex.votes.is_empty(),"unknown player and stale offer rejected")
		await shot("offer")
		if mode == "timeout":
			ex.elapsed = 44.9
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_5 if mode == "accept" else KEY_6
			key.physical_keycode = key.keycode
			key.pressed = true
			Input.parse_input_event(key)
			await get_tree().process_frame
			key = key.duplicate()
			key.pressed = false
			Input.parse_input_event(key)
		if mode == "accept":
			check(await wait_until(func() -> bool: return ex.stage == &"evacuating", 2), "keyboard accepts")
			await wait_until(func() -> bool: return ex.elapsed > 2.0, 3)
			await shot("convoy")
			check(await wait_until(func() -> bool: return GameState.phase == GameState.Phase.GAME_OVER, 9), "accepted match ends")
			check(GameState.stats.get("evacuated",false) and await wait_until(has_title,4), "Squad Evacuated on screen")
			await shot("results")
		else:
			check(await wait_until(func() -> bool: return ex.stage == &"leaving", 2),mode+" army departs")
			check(await wait_until(func() -> bool: return ex.stage == &"done", 7),mode+" convoy exits")
			check(GameState.phase == GameState.Phase.PLAYING and RoundManager.state != RoundManager.State.IDLE and not GameState.stats.get("evacuated",false),mode+" fighting continues")
			ex.request_vote(true)
			check(ex.stage == &"done","cannot accept a departed convoy")
		if mode != "accept":
			get_tree().current_scene = self
			map.queue_free()
			for i in 6:
				await get_tree().physics_frame
	print("[army] RESULT ", "PASS" if fails==0 else "FAIL", " (",fails,")")
	get_tree().quit(int(fails > 0))
