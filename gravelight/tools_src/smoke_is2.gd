extends Node
## Run the real map with a stationary player and zombie. Step the patrol
## clock directly so each warning can be examined before damage is applied.
const Patrol := preload("res://gravelight/world/is2_pass.gd")
const Water := preload("res://gravelight/world/cistern.gd")
var fails := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_is2.json"
	GLSettings.path = "user://_qa_is2.cfg"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("[is2] ",what," ", "PASS" if ok else "FAIL")


func run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	GameState.god_mode = false
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	for i in 20:
		await get_tree().physics_frame
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	map.director.kill_all(true)
	var p := map.player
	p.set_physics_process(false)
	p.global_position = Vector3(12,.05,-5.4)
	GameState.open_zone(&"GROUNDS")
	var space := map.get_world_3d().direct_space_state
	for x: float in [6.7,7.7,7.9,10,12.96,13.45]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,-9,18),Vector3(x,-11,18),1))
		check(not hit.is_empty() and is_equal_approx(hit.position.y,-10.0-clampf((Water.HALF.x-absf(x-Water.CENTRE.x))/Water.RAMP,0,1)*Water.DROP) and Water.wet(hit.position)==(hit.position.y < -10.014),"floor and water at x "+str(x))
	var boards: Array[MeshInstance3D] = []
	for n in map.get_node("StaticBatches").get_children():
		if n is MeshInstance3D and n.mesh:
			var b: AABB = n.global_transform*n.get_aabb()
			if b.size.x<.16 and b.size.z>3.5 and absf(b.get_center().z+7.75)<.7 and (absf(b.get_center().x+19.2)<.5 or absf(b.get_center().x-59)<.5):
				boards.append(n)
	check(boards.size()>=4,"both barriers have visible boards")
	var patrol: Patrol = map.get_node("IS2Pass")
	check(patrol.arrival >= 10 and patrol.arrival <= 20,"roll in range")
	patrol._round(patrol.arrival-1,false)
	check(patrol.body==null,"no early spawn")
	patrol._round(patrol.arrival,true)
	check(patrol.body!=null,"spawns even on special round")
	patrol.set_physics_process(false)
	patrol._physics_process(12.1)
	check(map.get_node("Navigation/Geometry/BarrierW").collision_layer==0,"west barrier cleared")
	check(patrol.mark.distance_to(p.global_position)<.3,"player marked on road")
	var before := p.hp
	patrol._physics_process(.9)
	check(p.hp==before and patrol.mark.is_finite(),"warning precedes hit")
	p.global_position += Vector3.RIGHT*5
	patrol._physics_process(.7)
	check(p.hp==before and not patrol.mark.is_finite(),"dodged by moving")
	map.director.debug_spawn(1)
	for i in 3:
		await get_tree().physics_frame
	var z := map.director.active_zombies().back() as Zombie
	if z != null:
		z.set_physics_process(false)
		z.global_position = Vector3(12,0,-9.8)
		var old := z.hp
		patrol._physics_process(2.6)
		check(patrol.mark.distance_to(z.global_position)<.3,"alternates to zombie")
		patrol._physics_process(1.6)
		check(z.hp < old or not z.is_active(),"damages zombie")
	else:
		check(false,"zombie spawned")
	patrol._physics_process(2.6)
	patrol._physics_process(1.6)
	check(p.hp < before and p.hp>0,"damages player who stays")
	check(not patrol._exposed(Vector3(10,0,18),Water.CENTRE),"underground protected")
	check(not patrol._exposed(Vector3(-60.7,0,19),Vector3(-59.2,0,19)),"solid hangar wall blocks splash")
	patrol._physics_process((Patrol.TO.x-Patrol.FROM.x)/Patrol.SPEED-patrol.elapsed+.1)
	patrol._round(patrol.arrival,false)
	check(map.get_node("Navigation/Geometry/BarrierE").collision_layer==0,"east barrier cleared")
	for board: MeshInstance3D in boards:
		var after: AABB = board.global_transform*board.get_aabb()
		check(after.end.y<.21,"road boards flattened "+str(board.name))
	check(patrol.body==null and not patrol.is_physics_processing(),"leaves once without repeating")
	var hangars := map.get_node("HangarRefit")
	check(not hangars.guides.visible,"boarding path dark before impact")
	GameState.set_flag(&"inn_destroyed")
	check(hangars.guides.visible,"boarding path lit after impact")
	print("RESULT smoke_is2 ", "PASS" if fails==0 else "FAIL")
	get_tree().quit(0 if fails==0 else 1)
