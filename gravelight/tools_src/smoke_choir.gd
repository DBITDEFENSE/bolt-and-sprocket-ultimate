extends Node
## Play both ends of the real ladder on the baked map, including a second visit.
var fails := 0
var map: MapRoot
var player: Player


func _ready() -> void:
	ProfileSave.path = "user://_qa_choir_%d.json" % OS.get_process_id()
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[choir] ", what, " ", "PASS" if ok else "FAIL")
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func ride(ladder: LadderClimb) -> void:
	check(ladder.can_interact(player), ladder.name + " usable")
	ladder.interact(player)
	check(player.carry == ladder, "ride started")
	for i in 330:
		await get_tree().physics_frame
		if player.carry == null:
			break
	await frames(15)
	print("[choir] landed ", player.global_position)
	check(player.carry == null and player.global_position.distance_to(ladder.to_pos) < 0.3, "stable landing")
	check(player.is_on_floor(), "standing on solid floor")


func run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	player = map.player
	await frames(20)
	RoundManager.stop()
	GameState.god_mode = true
	var up: LadderClimb = map.get_node("Ladders/ChoirFoot")
	var down: LadderClimb = map.get_node("Ladders/ChoirHead")
	var loft: Node = map.get_node("ChoirLoft")
	player.global_position = up.global_position
	player.velocity = Vector3.ZERO
	check(not up.can_interact(player), "church locked")
	GameState.open_zone(&"KIRCHE")
	await frames(10)
	check(loft.boss == null, "no attack below")
	var rid := map.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(rid, up.global_position, up.to_pos, true, 0xffffffff)
	print("[choir] path ", path)
	check(path.size() >= 2 and path[-1].distance_to(up.to_pos) < 0.6, "enemy route")
	var before := RoundManager.alive
	await ride(up)
	await frames(20)
	var first: Foreman = loft.boss
	check(is_instance_valid(first) and first.arrival_bursts == 1, "one arrival burst")
	check(RoundManager.alive == before + 1 and GameState.has_flag(&"choir_awakened"), "one live boss counted")
	if is_instance_valid(first):
		print("[choir] boss ", first.global_position)
		check(first.global_position.y > 4 and first.global_position.distance_to(player.global_position) > 1.0, "boss on deck, landing clear")
	await ride(down)
	await frames(170)
	check(is_instance_valid(first) and first.global_position.y < 1.0, "boss pursues in nave")
	await ride(up)
	check(loft.boss == first and RoundManager.alive == before + 1, "no duplicate")
	print("RESULT smoke_choir ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
