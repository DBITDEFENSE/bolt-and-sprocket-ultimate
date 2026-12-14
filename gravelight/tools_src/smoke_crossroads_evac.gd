extends Node
## Actual scene, compressed launch timeline, normal interaction + state transitions.
const Desk := preload("res://gravelight/world/rocket/launch_desk.gd")
const Cases := preload("res://gravelight/world/field_case.gd")
const FAST := {"arm_down_at":0.2,"arm_down_seconds":0.5,"count_at":0.3,"ignite_at":1.1,"main_at":1.4,"liftoff_at":1.6,"gone_after":1.9}
var map: MapRoot
var p: Player
var fails := 0
var desk: Desk
var campaign := OS.get_cmdline_user_args().has("campaign")


func _ready() -> void:
	ProfileSave.path = "user://_qa_evac.json"
	GLSettings.path = "user://_qa_evac.cfg"
	if campaign:
		Campaign.begin()
	else:
		Campaign.reset()
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.bot_count = 0
	run.call_deferred()


func check(ok: bool, desc: String) -> void:
	print("[evac] ",desc,"   ","PASS" if ok else "FAIL")
	if not ok:
		fails += 1


func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func reachable(a: Vector3,b: Vector3) -> bool:
	var rid := map.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(rid,a,b,true)
	return path.size()>1 and path[-1].distance_to(b)<0.72


func check_use(obj: Interactable) -> void:
	var aim := obj.area.global_position
	var d := aim-p.global_position
	p.rotation.y = atan2(-d.x,-d.z)
	p.camera.look_at(aim)
	await wait_frames(3)
	check(p._probe_interactable()==obj, "Use reaches "+str(obj.name))


func run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	await wait_frames(20)
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	desk = map.get_node("LaunchDesk")
	var plane := desk.bomber
	var rl := desk.launch
	var deep := map.get_node("TheDeep")
	p.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.input_blocked = false
	rl.cfg = rl.cfg.duplicate(true)
	rl.cfg.merge(FAST,true)
	p.global_position = plane.BOARD
	plane.interact(p)
	check(not plane.departing and not plane.can_interact(p),"no boarding before Inn destruction")
	desk.net_by_select(1,Vector2(12,8))
	check(rl.phase==RocketLaunch.Phase.READY,"no remote launch")
	map.get_node("Gameplay/Door_Rocket").open()
	p.global_position = Vector3(116.85,0,25.93)
	desk.net_by_select(1,Vector2.INF)
	desk.net_by_select(1,Vector2(-600,-60))
	desk.net_by_select(1,Vector2(-350,-44))
	check(rl.phase==RocketLaunch.Phase.READY,"map bounds and empty margin")
	for level: StringName in Desk.Chart.MAPS:
		for at: Vector2 in Desk.Chart.LANDMARKS[level].values():
			check(Desk.Chart.on_chart(MapData.for_map(level),at),"landmark on chart "+str(level)+" "+str(at))
	check(reachable(Vector3(87.7,0,32),Vector3(87.8,0,28.3)),"watch room entrance")
	check(reachable(Vector3(-106,0,27.75),Vector3(-119,0,26.7)),"dispatch room entrance")
	check(reachable(Vector3(112,0,26),p.global_position),"launch room entrance")
	check(desk.can_interact(p),"in bunker")
	await check_use(desk)
	desk.interact(p)
	await wait_frames(2)
	check(desk.chart!=null and GameState.input_blocked,"real chart opened")
	if desk.chart!=null:
		var menu := desk.chart
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = menu.md.world_to_uv(Vector3(12,0,8))*menu.sheet.size
		menu.select(Vector2(-350,-44))
		check(menu.confirm.disabled,"empty chart margin disabled")
		menu._map_input(click)
		check(menu.point.distance_to(Vector2(12,8))<0.05,"map click resolves to the Inn")
		menu._confirm()
		check(menu.armed and rl.phase==RocketLaunch.Phase.READY,"Inn needs confirmation")
		menu.close()
		await wait_frames(2)
		check(not GameState.input_blocked,"cancel restores play")
	desk.submit(Vector2(12,8))
	check(rl.destination==Vector2(12,8),"target selected")
	rl.host_rocket_destroyed(&"pad",1,{1:1.0})
	check(not rl.destination.is_finite() and desk.remaining<0 and not desk.destroyed,"interrupted launch")
	rl.net_ready()
	desk.submit(Vector2(11,41))
	desk.submit(Vector2(12,8))
	check(rl.destination==Vector2(11,41),"cannot overwrite flight")
	await wait_frames(440)
	check(not desk.destroyed and desk.scars.size()==1 and rl.misses==0,"yard impact without collapse or random cloud")
	var rail: Node3D = deep.walls.rail
	var edge := rail.to_global(Vector3(1.39,-1.08,-0.45))
	deep.blast(1,edge,"frag",1200,6.0)
	check(not rail.opened and rail.stage>0,"off-centre impact leaves fractures")
	deep.blast(1,edge,"frag",1200,6.0)
	check(rail.opened and rail.broken_edge.visible and rail.body.collision_layer==0 and deep.gen.links.rail.enabled,"breach opens navigation")
	var inside: Node = map.get_node("Case_Cache")
	p.global_position = Vector3(27.4,-10,19.5)
	check(not inside.can_interact(p),"cache gated")
	deep.walls.cache.hit("frag",1500,1)
	for spec: Array in Cases.SPOTS:
		var box: Interactable = map.get_node("Case_"+str(spec[0]))
		var floor_y := 0.0
		match spec[0]:
			"Crypt","Stores": floor_y = -3.2
			"Cache": floor_y = -10.0
			"Survey": floor_y = -19.0
		p.global_position = box.global_position+box.global_basis.z*1.18
		p.global_position.y = floor_y
		await check_use(box)
		var before := Economy.get_scrip(p.player_id)
		box.interact(p)
		box.interact(p)
		check(Economy.get_scrip(p.player_id)==before+int(spec[3]),"one claim "+str(spec[0]))
	rl.net_ready()
	p.global_position = Vector3(116.85,0,25.93)
	desk.net_by_select(1,Vector2(12,8),&"unlisted")
	check(rl.phase==RocketLaunch.Phase.READY,"unknown map rejected")
	if campaign:
		desk.interact(p)
		if desk.chart!=null:
			desk.chart.switch_map(&"map01_kaltenbrunn")
			desk.chart.select(Vector2(12,8))
			desk.chart._confirm()
		await wait_frames(450)
		check(GameState.flags.get("impact_map01_kaltenbrunn_x")==12 and not desk.destroyed,"same coordinates on another map leave the Inn intact")
		rl.net_ready()
	else:
		desk.submit(Vector2(12,8),&"map01_kaltenbrunn")
		check(rl.phase==RocketLaunch.Phase.READY,"standalone only allows local destinations")
	desk.interact(p)
	if desk.chart!=null:
		desk.chart.select(Vector2(12,8))
		desk.chart._confirm()
		desk.chart._confirm()
	check(rl.phase==RocketLaunch.Phase.SEQUENCE,"directed launch from chart")
	var up_crate := map.get_node("Gameplay/Crate_GuestBed") as MysteryCrate
	CrateManager.location_index = up_crate.spot_index
	up_crate.refresh()
	p.global_position = Vector3(14,7.1,5)
	await wait_frames(450)
	check(desk.destroyed and GameState.has_flag(&"inn_destroyed") and plane.ready_to_leave,"Inn ruined, bomber available")
	check(p.global_position.y<1 and p.global_position.y>=0,"attic survivor moved onto rubble floor")
	check(GameState.is_zone_open(&"HALLE_ZWEI") and not GameState.has_flag(&"airfield_power"),"both gates open without power")
	check(map.has_node("BurnScar") and map.get_node("Navigation/Geometry/SlabA").collision_layer==0,"intact collision removed")
	check(map.get_node("Navigation/Geometry/OCFloor").collision_layer==1,"cellar protected")
	var stairs := map.get_node("Gameplay/Door_Upstairs") as BuyDoor
	check(not stairs.visible and stairs.is_open and stairs._body.collision_layer==0,"retired upstairs door")
	var ms := MapState.current()
	check(ms.data.poi("door:Gameplay/Door_Upstairs").is_empty() and not MapData.for_map(map.map_id).poi("door:Gameplay/Door_Upstairs").is_empty(),"ruins change only this match's map")
	check(ms.data.poi("crate_spot:Gameplay/Crate_GuestBed").pos==up_crate.global_position and up_crate.global_position.y<0.1,"salvaged crate on ground map")
	p.global_position = up_crate.global_position + Vector3.BACK * 1.55
	await check_use(up_crate)
	NavigationServer3D.map_force_update(map.get_world_3d().navigation_map)
	await wait_frames(15)
	check(reachable(Vector3(12,0,8),Vector3(-106,0,26.3)),"ruins to bomber")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(12,17,8),Vector3(12,-1,8),1)
	var result := map.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not result.is_empty() and absf(result.position.y)<0.1,"open sky through former attic")
	p.global_position = plane.BOARD+Vector3.BACK*2.17
	await check_use(plane)
	GameState.god_mode = false
	plane.interact(p)
	check(plane.departing,"successful evacuation on early round")
	if campaign:
		check(not Campaign.carry.is_empty(),"campaign snapshot prepared")
		# With --fixed-fps a blank loading screen can consume thousands of
		# simulated frames while the next level is still loading on a worker.
		var timeout := Time.get_ticks_msec()+65000
		while Time.get_ticks_msec()<timeout:
			var next := get_tree().current_scene as MapRoot
			if next!=null and next.map_id==&"map01_kaltenbrunn" and next.is_node_ready():
				break
			await get_tree().process_frame
			if get_tree().current_scene!=map:
				OS.delay_msec(2)
		var arrived := get_tree().current_scene as MapRoot
		check(arrived!=null and arrived.map_id==&"map01_kaltenbrunn","bomber continues campaign")
		await wait_frames(90)
		check(arrived!=null and arrived.has_node("Impact") and Vector2(arrived.get_node("Impact").position.x,arrived.get_node("Impact").position.z)==Vector2(12,8),"impact present at selected point on arrival")
	else:
		await wait_frames(480)
		check(GameState.phase==GameState.Phase.GAME_OVER and bool(GameState.stats.get("evacuated",false)),"flight completes and results committed")
	if not campaign:
		check(plane.engines==null or not plane.engines.playing,"engines stop at report")
	check(not GameState.god_mode and not GameState.input_blocked,"cutscene controls released")
	print("RESULT smoke_crossroads_evac ","PASS" if fails==0 else "FAIL "+str(fails))
	get_tree().quit(0 if fails==0 else 1)
