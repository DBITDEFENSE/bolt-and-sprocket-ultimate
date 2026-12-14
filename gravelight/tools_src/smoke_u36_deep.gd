extends Node
## Stage the squad at each landing. Exercise the actual Use, purchases, carries and pathfinding.
const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"
var fails := 0
var map: MapRoot
var deep: Node

func _ready() -> void:
	ProfileSave.path = "user://_qa_u36.json"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()

func check(ok: bool,desc: String) -> void:
	if not ok:
		fails += 1
	print("[deep] ",desc," ", "PASS" if ok else "FAIL")

func run() -> void:
	Campaign.reset()
	GameState.bot_count = 1
	map = (load(MAP) as PackedScene).instantiate()
	get_tree().root.add_child(map)
	NavigationServer3D.map_force_update(map.get_world_3d().navigation_map)
	for i in 15:
		await get_tree().physics_frame
	GameState.god_mode = true
	RoundManager.stop()
	deep = map.get_node("TheDeep")
	Economy.grant_raw(1,18000)
	GameState.open_zone(&"KRYPTA")
	check(not deep.permitted("ossuary"),"the tunnel cannot authorize the new exit")
	deep.gate.open()
	check(deep.permitted("ossuary"),"gate open")
	var rid := map.get_world_3d().navigation_map
	var route := NavigationServer3D.map_get_path(rid,Vector3(10,-10,42),Vector3(26,-10,-46),true)
	check(route.size()>1 and route[-1].distance_to(Vector3(26,-10,-46))<1,"well to ossuary")
	map.player.weapons.grenades = 0
	for key in ["arch","winze"]:
		var wall: Node = deep.walls[key]
		map.player.global_position = wall.crate.global_position
		var before := Economy.get_scrip(1)
		wall.crate.interact(map.player)
		check(Economy.get_scrip(1)<before and wall.opened and deep.available(key),"charge "+key)
	check(map.player.weapons.grenades==0,"both seals without frags")
	for path in ["well","ossuary"]:
		await ride(path+"_down")
		await ride("lift_down")
		await ride("winze_down")
		await ride("winze_up")
		await ride("lift_up")
		await ride(path+"_up")
	print("RESULT smoke_u36_deep ", "PASS" if fails==0 else "FAIL %s" % fails)
	get_tree().quit(0 if fails==0 else 1)

func ride(key: String) -> void:
	var passage: LadderClimb = deep.paths[key]
	for p: Player in map.players.values():
		p.global_position = passage.global_position+Vector3.RIGHT*0.33*p.player_id
		p.velocity = Vector3.ZERO
	passage.interact(map.player)
	check(map.player.carry == passage,key+" entered")
	for i in 540:
		await get_tree().physics_frame
		if i>12 and map.player.carry == null and map.players[2].carry == null:
			break
	for p: Player in map.players.values():
		check(absf(p.global_position.y-passage.to_pos.y)<0.6,key+" player "+str(p.player_id))
