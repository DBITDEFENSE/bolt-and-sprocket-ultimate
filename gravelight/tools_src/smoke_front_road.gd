extends Node
## Real joined scene. Run in either direction through both paid gates.
const Road := preload("res://gravelight/world/front_road.gd")
var failed := false
var scene: MapRoot


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[road] ", "PASS " if ok else "FAIL ", label)
	failed = failed or not ok


func _run() -> void:
	ProfileSave.path = "user://_qa_front_road.json"
	GLSettings.path = "user://_qa_front_road.cfg"
	GameState.bot_count = 0
	Campaign.reset()
	scene = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	GameState.god_mode = true
	for i in 30:
		await get_tree().physics_frame
	RoundManager.stop()
	var line := scene.get_node_or_null("FrontRoad") as Road
	if line == null or line.gates.size() != 2:
		print("RESULT FAIL road not assembled")
		get_tree().quit(1)
		return
	var p := scene.player
	p.set_physics_process(false)
	var world := scene.get_world_3d()
	GameState.open_zone(&"GROUNDS")
	Economy.grant_raw(p.player_id, 5000)
	for gate in line.gates:
		var axis := gate.global_basis.z
		p.global_position = gate.global_position - axis * 1.5 + Vector3.UP * 0.05
		_check(p.test_move(p.global_transform, axis*3), "closed " + String(gate.door_id))
		var before := Economy.get_scrip(p.player_id)
		gate.interact(p)
		gate.interact(p)
		await get_tree().physics_frame
		_check(gate.is_open and before-Economy.get_scrip(p.player_id) == gate.cost and GameState.is_zone_open(gate.opens_zone), "single payment " + String(gate.door_id))
		_check(not p.test_move(p.global_transform, axis*3), "open " + String(gate.door_id))
	for i in 5:
		await get_tree().physics_frame
	var path := line.centres.duplicate()
	path.push_front(Vector3(37,0,60))
	path.append(Vector3(210,0,153))
	for i in 2:
		var nav := NavigationServer3D.map_get_path(world.navigation_map,path[0],path[-1],true,scene.director.nav_mask)
		_check(not nav.is_empty() and nav[0].distance_to(path[0])<0.6 and nav[-1].distance_to(path[-1])<0.6,
				"full navigation %s to %s, got %s" % [path[0],path[-1],nav[-1] if nav.size() else "none"])
		_walk(p, path)
		path.reverse()
	var report := line.route.validate_on(world)
	_check(report.ok, "training loop %.1f m %s" % [report.length, report.problems])
	var loop: Array[Vector3] = []
	loop.assign(line.route.samples)
	loop.append(loop.front())
	_walk(p, loop)
	var bad := []
	var n := 0
	for child in line.get_children():
		if child is ZombieSpawn:
			n += 1
			var at: Vector3 = child.global_position
			var nav := NavigationServer3D.map_get_path(world.navigation_map,at,path[-1],true,scene.director.nav_mask)
			if nav.is_empty() or nav[0].distance_to(at) > 0.35 or nav[-1].distance_to(path[-1]) > 0.6:
				bad.append(at)
	_check(n >= 10 and bad.is_empty(), "%d spawn paths; bad %s" % [n,bad])
	var buys := line.find_children("*", "WallBuy", true, false)
	_check(buys.size() == 2, "two wall buys")
	print("RESULT smoke_front_road ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func _walk(p: Player, path: Array[Vector3]) -> void:
	var space := scene.get_world_3d().direct_space_state
	var metres := 0.0
	p.global_position = path[0] + Vector3.UP * 0.05
	for i in path.size()-1:
		var steps := ceili(path[i].distance_to(path[i+1]) / 0.25)
		for j in steps:
			var at := path[i].lerp(path[i+1], (j+1.0)/steps)
			var delta := at + Vector3.UP * 0.05 - p.global_position
			var bump := p.move_and_collide(delta)
			if bump:
				_check(false, "player blocked at %s by %s" % [at,bump.get_collider()])
				return
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.15,at-Vector3.UP*0.15,1))
			if floor_hit.is_empty():
				_check(false, "unsupported at %s" % at)
				return
			metres += delta.length()
	_check(true, "walked %.1f m to %s" % [metres,p.global_position])
