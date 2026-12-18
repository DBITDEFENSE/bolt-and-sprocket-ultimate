extends Node
## Real map with an isolated profile. Verify actual elapsed time, solo pause, a
## campaign carry and a disk save/reload without touching the player's records.
var fails := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	ProfileSave.path = "user://_qa_playtime_%d.json" % OS.get_process_id()
	GLSettings.path = "user://_qa_playtime.cfg"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("[playtime] ",label," PASS" if ok else " FAIL")
	if not ok:
		fails += 1

func run() -> void:
	GameState.bot_count = 0
	Campaign.reset()
	var map: MapRoot = load("res://gravelight/maps/map00_crossroads/map00.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	map.get_node("Gameplay/InnOpening").cancel()
	var cover := map.get_node_or_null("ArrivalFade")
	if cover == null:
		cover = CanvasLayer.new()
		cover.name = "ArrivalFade"
		map.add_child(cover)
		for i in 5:
			await get_tree().process_frame
		cover.queue_free()
	while map.has_node("ArrivalFade"):
		await get_tree().process_frame
	check(is_zero_approx(ProfileSave.profile.playtime_seconds),"loading excluded")
	for i in 16:
		await get_tree().process_frame
	var first := float(ProfileSave.profile.playtime_seconds)
	check(first > 0.0,"clock running")
	map.pause_menu.toggle()
	await get_tree().create_timer(0.25,true,false,true).timeout
	check(get_tree().paused and ProfileSave.profile.playtime_seconds == first, "solo pause frozen")
	map.pause_menu.toggle()
	GameState.credit_elapsed(1800)
	for i in 12:
		await get_tree().process_frame
	var total := float(ProfileSave.profile.playtime_seconds)
	check(total > first and total < first+10.0, "resume without campaign carry")
	GameState.phase = GameState.Phase.MENU
	for i in 3:
		await get_tree().process_frame
	var saved := float(ProfileSave.profile.playtime_seconds)
	check(saved >= total and ProfileSave.cur_match.is_empty(), "menu flushed")
	ProfileSave.load_profile()
	check(is_equal_approx(ProfileSave.profile.playtime_seconds,saved), "saved seconds reloaded")
	await get_tree().create_timer(0.1,true,false,true).timeout
	check(is_equal_approx(ProfileSave.profile.playtime_seconds,saved), "menu frozen")
	print("[playtime] RESULT ", "PASS" if fails == 0 else "FAIL", " ", saved, " s")
	get_tree().quit(int(fails > 0))
