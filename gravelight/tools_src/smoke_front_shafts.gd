extends Node
## Exercise the actual NavigationAgent3D link callbacks while survivors are
## below the floor. Path queries alone cannot prove that an enemy can descend.
var map: MapRoot
var bad := false

func _ready() -> void:
	ProfileSave.path = "user://_qa_drop_front.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_drop_front.cfg"
	GameState.bot_count = 0
	Campaign.reset()
	run.call_deferred()

func run() -> void:
	seed(39)
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for key in [&"STABLE",&"YARD",&"GROUNDS",&"GALLERIES",&"WORKINGS",&"BOTTOM"]:
		GameState.open_zone(key)
	for key in [&"deep_well",&"deep_lift",&"deep_winze"]:
		GameState.set_flag(key)
	map.get_node("Gameplay/InnOpening").cancel()
	for i in 90:
		await get_tree().physics_frame
	var prior := map.director.stranded_relocations
	await drop("well", Vector3(11.1,0.08,39.1), Vector3(10,-9.93,37))
	await drop("lift", Vector3(0.6,-9.93,17.8), Vector3(2,-18.93,17.6))
	await drop("winze", Vector3(23.8,-18.93,9.4), Vector3(25.2,-26.93,9.7))
	if map.director.stranded_relocations != prior:
		print("[drop] unexpected recovery")
		bad = true
	print("RESULT front_shafts ", "FAIL" if bad else "PASS")
	get_tree().quit(1 if bad else 0)

func drop(id: String, at: Vector3, target: Vector3) -> void:
	var route: NavigationLink3D = map.get_node("TheDeep").climbs[id]
	map.player.global_position = target
	map.player.velocity = Vector3.ZERO
	for i in 15:
		await get_tree().physics_frame
	var d := map.director
	var z := d._activate_at(d._spec_for(&"ganger",RoundManager.take_extra_spawn()),at)
	var falling := false
	var landed := false
	var reached := false
	var age := 0
	for i in 60*22:
		await get_tree().physics_frame
		age = i
		if z.state == Zombie.State.CLIMB_LINK and z._ladder == route and z._ladder_drop:
			falling = true
		if falling and z.state != Zombie.State.CLIMB_LINK and absf(z.global_position.y-target.y) < 0.8:
			landed = true
		if landed and z.global_position.distance_to(map.player.global_position) < 2.0:
			reached = true
			break
	print("[drop] ",id," linked ",route.enabled," drop ",falling," land ",landed," reached ",reached," after ",age," at ",z.global_position," target ",map.player.global_position)
	if not reached:
		bad = true
	z.kill_silently()
