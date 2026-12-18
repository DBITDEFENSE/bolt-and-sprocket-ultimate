extends Node
const Road := preload("res://gravelight/world/front_road.gd")
## Actual rider inputs on the joined map. No teleports after mounting.
var map: MapRoot
var failed := false
var bike: Motorcycle
var p: Player

func _ready() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	print("[drive] ", "PASS " if ok else "FAIL ",detail)
	failed = failed or not ok

func wait_ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func run() -> void:
	GameState.bot_count = 0
	Campaign.reset()
	var reverse := "--valley" in OS.get_cmdline_user_args()
	map = (load("res://gravelight/maps/front_valley.tscn" if reverse else "res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	if not reverse:
		(map.get_node("Gameplay/Door_Front") as BuyDoor).open()
	await wait_ticks(80)
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	var road: Road = map.get_node("FrontRoad")
	bike = map.get_node("Motorcycles/KradMinehead" if reverse else "Motorcycles/KradInnStation")
	p.global_position = bike.global_position + Vector3.LEFT
	p.velocity = Vector3.ZERO
	Economy.grant_raw(1,5000)
	var start := Economy.get_scrip(1)
	await wait_ticks(5)
	bike.input_override = Vector3.ZERO
	p.use_interactable(bike.use)
	await wait_ticks(72)
	check(bike.seated() and bike.rider == p, "mounted at " + str(bike.name))
	var path: Array[Vector3] = road.centres.duplicate()
	path.push_front(Vector3(37,0,62))
	path.append(Vector3(210,0,154))
	if reverse:
		path.reverse()
	if "--film" in OS.get_cmdline_user_args():
		_film()
	for i in 2:
		if failed:
			break
		await drive(path)
		check(bike.seated() and bike.global_position.distance_to(path[-1])<1.6, "arrive at %s, still riding at %s" % [path[-1],bike.global_position])
		path.reverse()
		path.pop_front()
		path.append(Vector3(37,0,58) if not reverse else Vector3(210,0,156))
	check(GameState.is_zone_open(&"GROUNDS") and map.get_node("Gameplay/Door_Front").is_open, "route to taproom open")
	check(road.gates[0].is_open and road.gates[1].is_open and start - Economy.get_scrip(1) == road.gates[0].cost + road.gates[1].cost, "both gates charged once")
	check(bike.crashes == 0 and bike.forced_off == 0, "no forced dismount or crash")
	var base_hp := bike.max_health
	GameState.set_flag(&"krad_upgrade_armor", 1)
	for vehicle in map.get_node("Motorcycles").get_children():
		if vehicle is Motorcycle:
			check(vehicle.max_health > base_hp, "garage armor on " + str(vehicle.name))
	print("[drive] RESULT ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)

func drive(path: Array[Vector3]) -> void:
	for pt in path:
		for i in 600:
			var delta := pt - bike.global_position
			delta.y = 0
			if delta.length() < 0.85:
				break
			if i == 599 or not bike.seated():
				check(false,"stalled at %s heading to %s, zone %s, speed %s" % [bike.global_position, pt, ZoneVolume.zone_at(get_tree(),bike.global_position+Vector3.UP),bike.speed])
				for k in bike.get_slide_collision_count():
					print("[drive] contact ", bike.get_slide_collision(k).get_collider())
				return
			var angle := (-bike.global_basis.z).signed_angle_to(delta.normalized(),Vector3.UP)
			var gate := bike.routes.nearby_gate()
			var goal := minf(5.5,delta.length()*1.2+0.5) if gate==null and absf(angle)<0.38 else 0.0
			var throttle := 1.0 if bike.speed < goal-0.2 else (-1.0 if bike.speed>goal+0.45 else 0.0)
			bike.input_override = Vector3(clampf(-angle*2.5,-1,1),throttle,0)
			if gate != null and absf(bike.speed)<0.45:
				check(bike.routes.try_hoist(p) and gate.is_open, "mounted purchase "+String(gate.name))
				if failed:
					print("phase ", GameState.phase, " rider ",bike.rider)
					return
			await get_tree().physics_frame
	bike.input_override = Vector3.ZERO
	await wait_ticks(50)


func _film() -> void:
	var directory := "res://.smoke_logs/film/drive"
	DirAccess.make_dir_recursive_absolute(directory)
	while bike.global_position.x < 85:
		await get_tree().physics_frame
	for layer: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false):
		layer.hide()
		layer.offset = Vector2(9000,0)
	# Keep the real view from the saddle. A detached camera cannot see
	# the first-person survivor and would show an empty bike.
	p.set_look_pitch(-0.28)
	var count := 0
	for f in range(-10,300):
		await get_tree().process_frame
		if f != floori(count*2.5):
			continue
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		if frame.save_jpg(directory.path_join("%04d.jpg" % count),.96) != OK:
			check(false,"save frame")
			return
		count += 1
	check(count==120, "saved drive film")
