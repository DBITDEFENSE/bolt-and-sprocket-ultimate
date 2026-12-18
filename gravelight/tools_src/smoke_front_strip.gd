extends Node
## Both ways through the east rail yard, a crew arriving before purchase,
## all wingman exits and a full-length ground roll on the live joined map.
const Strip := preload("res://gravelight/world/front_strip.gd")
var map: MapRoot
var p: Player
var failed := false


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[strip] ", "PASS " if ok else "FAIL ",label)
	failed = failed or not ok


func _run() -> void:
	ProfileSave.path = "user://_qa_front_strip.json"
	GLSettings.path = "user://_qa_front_strip.cfg"
	GameState.bot_count = 0
	Campaign.reset()
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for i in 36:
		await get_tree().physics_frame
	RoundManager.stop()
	var strip := map.get_node_or_null("FrontStrip") as Strip
	if strip == null:
		print("RESULT smoke_front_strip FAIL missing strip")
		get_tree().quit(1)
		return
	p = map.player
	p.set_physics_process(false)
	var rail := map.get_node("Kaltenbrunn/Gameplay/Door_RailYard") as BuyDoor
	var pilot: Vector3 = strip.get_node("Pilot").position
	var boarding: Vector3 = strip.get_node("Boarding").position
	var runway := strip.runway
	var gate := strip.gate
	var rescue := BoundsGuard.rescues_total
	var yard := gate - Vector3.RIGHT*4.6
	_check(not rail.is_open and GameState.is_zone_open(Strip.ZONE), "independent arrivals")
	for label: String in ["Pilot","Wingman1","Wingman2","Wingman3","Boarding"]:
		var at: Vector3 = strip.get_node(label).position
		p.global_position = at
		var valid := ZoneVolume.zone_at(get_tree(),at) == Strip.ZONE and _supported(at)
		valid = valid and not p.test_move(p.global_transform,Vector3.UP*0.08)
		_check(valid and _path(at,gate+Vector3.RIGHT*2.0), label+" before unlocking the mine")
	var start := Vector3(runway.position.x+0.7,0,runway.get_center().y)
	var end := Vector3(runway.end.x-0.7,0,runway.get_center().y)
	var lights := strip.get_node("LandingStrip")
	var beacons := 0
	for kind in ["edge_white","edge_amber","approach_white","approach_amber","threshold_green","end_red"]:
		var bank := lights.get_node(kind) as MultiMeshInstance3D
		if bank and bank.is_in_group(AirfieldLights.GLOW_GROUP) and bank.material_override.emission_energy_multiplier>1.0:
			beacons += bank.multimesh.instance_count
	_check(beacons>=110,"lit approach and threshold lights (%d)"%beacons)
	var intrusion := -INF
	for side: int in [-1,0,1]:
		var lane := Vector3.BACK*side*(runway.size.y*0.5-1)
		for x in range(int(runway.position.x),int(runway.end.x)+400):
			# Terrain must stay below the wheels and below a three-degree
			# approach over the east threshold, out to the final turn.
			var clearance := maxf(0,x-runway.end.x)*tan(deg_to_rad(3.0))
			intrusion = maxf(intrusion,LandscapeTerrain.ground_height(x,end.z+lane.z)-clearance)
		_walk([start+lane,end+lane])
		p.global_position = end+lane+Vector3.UP*0.05
		_check(p.test_move(p.global_transform, Vector3.RIGHT*1.2), "end stop inside edge")
	_check(intrusion<=0.01,"terrain below approach (%.2f m)" % intrusion)
	for i in 20:
		await get_tree().physics_frame
	var lanes: Array[PackedVector3Array] = [
		PackedVector3Array([yard,gate,gate+Vector3.RIGHT*11,Vector3(261,0,pilot.z),pilot]),
		PackedVector3Array([yard,gate,gate+Vector3.RIGHT*14,Vector3(264,0,boarding.z),boarding])]
	for path in lanes:
		_walk(path)
		path.reverse()
		_walk(path)
	# The paid door remains reachable from the yard when the pilot flew
	# over it. The mission does not charge a second airport fee.
	var approach := rail.global_position+Vector3(1.5,0,0)
	_check(_path(pilot,approach) and _path(approach,boarding), "apron to closed minehead door on foot")
	var purchase_link := map.get_node("Kaltenbrunn/Navigation/Link_0_B_RAILYARD") as NavigationLink3D
	_check((purchase_link.navigation_layers & map.director.nav_mask)==0, "minehead link remains locked")
	var walk_to_door := PackedVector3Array([yard,Vector3(yard.x,0,192),Vector3(236,0,192),Vector3(236,0,175),approach])
	_walk(walk_to_door)
	_check(p.test_move(p.global_transform,Vector3.LEFT*3),"closed door blocks access from apron")
	Economy.grant_raw(p.player_id,2000)
	var before := Economy.get_scrip(p.player_id)
	p.use_interactable(rail)
	for i in 6:
		await get_tree().physics_frame
	_check(rail.is_open and GameState.is_zone_open(Strip.YARD) and before-Economy.get_scrip(p.player_id)==rail.cost, "reverse purchase from yard")
	var inside := rail.global_position-Vector3.RIGHT*2.5
	walk_to_door.append(inside)
	walk_to_door.reverse()
	_walk(walk_to_door)
	for at: Vector3 in [pilot,boarding,end]:
		_check(_path(at,inside) and _path(inside,at), "two-way route %s to %s" % [inside,at])
	var bad := []
	var total := 0
	for marker in strip.get_children():
		if marker is ZombieSpawn:
			total += 1
			if not (_supported(marker.position) and _path(marker.position,inside)):
				bad.append(marker.position)
	_check(total>=10 and bad.is_empty(),"%d surface spawns, failed %s" % [total,bad])
	_check(BoundsGuard.rescues_total == rescue,"no bounds rescues")
	print("RESULT smoke_front_strip ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func _path(a: Vector3, b: Vector3) -> bool:
	var nav := NavigationServer3D.map_get_path(map.get_world_3d().navigation_map,a,b,true,map.director.nav_mask)
	if nav.is_empty() or nav[0].distance_to(a)>0.5 or nav[-1].distance_to(b)>0.5:
		print("[strip] incomplete nav ",a," -> ",b," got ",nav)
		return false
	return true


func _supported(at: Vector3) -> bool:
	var space := map.get_world_3d().direct_space_state
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.15,at-Vector3.UP*0.15,1))
	return not floor_hit.is_empty() and absf(floor_hit.position.y)<0.02


func _walk(points: PackedVector3Array) -> void:
	var metres := 0.0
	p.global_position = Vector3(points[0].x,0.055,points[0].z)
	for i in points.size()-1:
		var steps := ceili(points[i].distance_to(points[i+1])/0.25)
		for j in steps:
			var at := points[i].lerp(points[i+1],(j+1.0)/steps)
			var delta := Vector3(at.x,0.055,at.z)-p.global_position
			var hit := p.move_and_collide(delta)
			if hit or not _supported(at):
				_check(false, "blocked at %s by %s" % [at,hit.get_collider() if hit else "missing floor"])
				return
			metres += delta.length()
	_check(true, "walked %.1f m to %s" % [metres,p.global_position])
