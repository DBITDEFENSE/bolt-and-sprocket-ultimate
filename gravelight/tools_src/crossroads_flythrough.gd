extends "res://gravelight/tools_src/bench_late_rounds.gd"
## Use -- --baseline only for the untouched starting layout. All later runs
## default to .smoke_logs, leaving the reference images and timings intact.
const VIEWS := {
	"inn":[Vector3(9,1.58,5),Vector3(16,1.55,6)],
	"front":[Vector3(-5,4,-13),Vector3(12,4.2,7)],
	"yard":[Vector3(13,1.7,31),Vector3(12,2.6,40)],
	"church":[Vector3(10,1.7,-46),Vector3(19,2.8,-50)],
	"directions":[Vector3(25.8,1.75,53.1),Vector3(22.9,2.8,49.6)],
	"gate":[Vector3(44,2.3,34),Vector3(58,2,27)],
	"gantry":[Vector3(99,2,40),Vector3(110,8,15)],
	"rocket":[Vector3(89,2.7,34),Vector3(108,6,40)],
	"supply":[Vector3(-49.5,1.58,38.75),Vector3(-53,1.5,39)],
	"hangars":[Vector3(-109,2.0,38.2),Vector3(-110,2.3,28)],
	"airfield":[Vector3(-43,2.5,39),Vector3(-92,3.5,26)],
	"fuel":[Vector3(-173,1.55,11),Vector3(-175,1,1.35)],
	"wreck":[Vector3(-294,1.55,11),Vector3(-291,1,1.35)],
	"aid":[Vector3(-409,1.55,11),Vector3(-412,1,1.35)],
	"threshold":[Vector3(-454,1.56,47),Vector3(-466,1.2,40)],
	"wire":[Vector3(-196,1.56,8),Vector3(-178,1.3,5)],
	"runway":[Vector3(-380,2,66),Vector3(-451,1.6,66)],
	"forge":[Vector3(39,-2.78,40),Vector3(42,-2.7,32)],
	"cellar":[Vector3(12,-1.6,11),Vector3(20,-1.5,6)],
	"tunnels":[Vector3(10,-8.38,21.2),Vector3(10,-8.7,14)],
	"chapel":[Vector3(17.21,-8.44,9.46),Vector3(21.4,-8.5,10.9)],
	"pump":[Vector3(2.24,-17.38,10.4),Vector3(1.86,-17.45,6.4)],
	"sidings":[Vector3(16.4,-17.4,15.5),Vector3(19.49,-18,18.8)],
	"winze":[Vector3(23.74,-17.37,12.36),Vector3(26.3,-17.64,9.5)],
	"markers":[Vector3(-34,-8.4,59),Vector3(-34,-7.75,50)],
	"well_bore":[Vector3(10,-8.42,37),Vector3(10,-8.4,22)],
	"salt_bore":[Vector3(18,-8.42,-16),Vector3(18,-8.38,-32)],
	"air_hatch":[Vector3(-65.8,1.63,43.6),Vector3(-65,0,46)],
	"headframe":[Vector3(10,-8.4,47.3),Vector3(10,-6.2,68)],
	"winder":[Vector3(5,-8.42,50.1),Vector3(3.5,-7.9,56)],
	"winch":[Vector3(18,-12.14,62),Vector3(16.5,-11.3,56.5)],
	"trestle":[Vector3(-3.8,-6.5,65.4),Vector3(12,-9.25,58)],
	"sump":[Vector3(-34,-8.42,51),Vector3(-34,-8,68)],
	"shelter":[Vector3(67,-8.42,51),Vector3(67,-8,68)],
	"cart_dock":[Vector3(-63.1,-8.52,68.6),Vector3(-65,-9,72)],
	"ore_line":[Vector3(-60,-8.42,71),Vector3(0,-8,72)],
	"undercroft":[Vector3(15,-12.1,65),Vector3(-1,-12.2,65)],
	"bottom":[Vector3(24.49,-25.4,10.76),Vector3(26,-25.5,8)],
}
const Audit := preload("res://gravelight/tools_src/smoke_world_routes.gd")
var cam: Camera3D
var fast := false
var folder := "res://.smoke_logs/tour/"
var timings := {}

func _run() -> void:
	if "--baseline" in OS.get_cmdline_user_args():
		folder = "res://docs/baseline/"
		if FileAccess.file_exists(folder+"frames.json"):
			push_error("Baseline already exists")
			get_tree().quit(1)
			return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	fast = "--quick" in OS.get_cmdline_user_args() and "--baseline" not in OS.get_cmdline_user_args()
	QuestManager.pending_seed = 2624424084
	GLSettings.values["subtitles"] = false
	seed(SEED)
	var map_path := "res://gravelight/maps/map00_crossroads/map00.tscn"
	if "--backup" in OS.get_cmdline_user_args():
		map_path = "res://.smoke_logs/dynamoOriginal.tscn"
	map = (load(map_path) as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	map.get_node("Gameplay/Door_Airfield").open(1)
	dir = map.director
	RoundManager.start_game(PLAYERS)
	RoundManager.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("[tour] warming")
	await _wait_frames(85)
	print("[tour] ready")
	map.get_node("Gameplay/InnOpening").cancel()
	map.player.set_smooth_view(false)
	map.player.set_physics_process(false)
	map.player.set_process_unhandled_input(false)
	map.player.weapons.hide()
	var day := DayCycle.of(map)
	if day != null and not day.watch.is_empty():
		var saved := RoundManager.current_round
		for wave in [1,7,12,19,30,99]:
			RoundManager.current_round = wave
			var hour := day._match_hour()
			print("[watch] ",wave," hour ",hour)
			failed = failed or (hour > 4.0 and hour < 21.0)
		RoundManager.current_round = saved
	var bed := ZoneAmbience.load_config(ZoneAmbience.config_path(map.map_id))
	failed = failed or not ZoneAmbience.validate(bed).is_empty() or not map.has_node("SignalTowers/Radio")
	for row: Dictionary in bed.zones.values():
		if not ZoneAmbience.resolvable(row.bed):
			print("[tour] missing ambience ",row.bed)
			failed = true
	cam = map.player.camera
	cam.top_level = true
	cam.fov = 78
	cam.cull_mask |= 1
	cam.make_current()
	for layer: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false):
		if not layer is LookPost:
			layer.hide()
	GameState.set_flag(&"deep_light")
	if "--audit" in OS.get_cmdline_user_args():
		var audit := Audit.new()
		audit.map = map
		add_child(audit)
		if not await audit.inspect_map(map):
			failed = true
		print("[tour] geometry complete")
		audit.queue_free()
	if "--flow" in OS.get_cmdline_user_args():
		await _flow()
	for key: String in VIEWS:
		await _visit(key,VIEWS[key][0],VIEWS[key][1],key in ["inn","airfield","tunnels","headframe"])
	_form(RoundManager.max_active(),30)
	await _visit("horde",ORIGIN+Vector3.UP*1.56,ORIGIN+Vector3(-14,1.13,0),true)
	_release_reference()
	if map.has_node("TheDeep/TwinGalleries"):
		_form(RoundManager.max_active(),30)
		for i in actors.size():
			var z := actors[i]
			z.global_position = Vector3(8.26 + (i%4)*1.16,-9.96,61.8+floori(i/4.0)*1.16)
			z.look_at(Vector3(10,-9.96,47.5))
			z.reset_physics_interpolation()
		await _visit("hub_horde",Vector3(10,-8.44,47.5),Vector3(10,-8.81,60),true)
		_release_reference()
	var file := FileAccess.open(folder+"frames.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"resolution":str(get_viewport().size),
		"preset":GLSettings.values.get("graphics_preset"),"samples":timings},"  "))
	file.close()
	print("[tour] RESULT ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)

func _visit(label: String, eye: Vector3, aim: Vector3, measure: bool) -> void:
	print("[tour] entering ",label)
	map.player.global_position = eye - Vector3.UP*1.56
	map.player.reset_physics_interpolation()
	cam.look_at_from_position(eye,aim)
	cam.reset_physics_interpolation()
	await _wait_frames(12 if fast else 45)
	if "--compare" in OS.get_cmdline_user_args() and label in ["inn","forge","tunnels","airfield"]:
		await _compare(label)
	if measure and not fast:
		var times: Array[float] = []
		var start := Time.get_ticks_usec()
		var prev := start
		for i in 120:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append(float(now-prev)/1000.0)
			prev = now
		times.sort()
		timings[label] = {"fps":snappedf(120000000.0/(prev-start),0.1),"p95_ms":snappedf(times[113],0.01),
			"max_ms":times.back(),"living":dir.living_count()}
	if label == "horde" or label == "hub_horde":
		var visible_enemies := 0
		for actor in actors:
			if actor.is_active() and cam.is_position_in_frustum(actor.global_position + Vector3.UP):
				visible_enemies += 1
		print("[tour] in frustum ",visible_enemies)
		if timings.has(label):
			timings[label]["in_frustum"] = visible_enemies
		failed = failed or visible_enemies < RoundManager.max_active()
	var ok := get_viewport().get_texture().get_image().save_jpg(folder+label+".jpg",0.91) == OK
	failed = failed or not ok
	print("[tour] ",label," ",timings.get(label,{})," saved=",ok)


func _flow() -> void:
	var p := map.player
	var rack := map.get_node("WallBuys/WallBuy_Airfield") as WallBuy
	var stand := rack.global_position - rack.global_basis.z * 1.35
	stand.y = 0.05
	p.global_position = stand
	await get_tree().physics_frame
	var nav := map.get_world_3d().navigation_map
	var foot := NavigationServer3D.map_get_closest_point(nav, stand)
	var q := PhysicsRayQueryParameters3D.create(stand + Vector3.UP * 1.52, rack.global_position, 1)
	var clear := map.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	Economy.grant_raw(p.player_id, 5000)
	var money := Economy.get_scrip(p.player_id)
	var cost := rack.price()
	rack.interact(p)
	var weapon := p.weapons.find_weapon_base(rack.weapon_id)
	# The airfield Recast surface is one 0.5 m step above the floor.
	var horizontal := Vector2(foot.x,foot.z).distance_to(Vector2(stand.x,stand.z))
	var floor_ray := PhysicsRayQueryParameters3D.create(stand + Vector3.UP, stand - Vector3.UP, 1)
	var floor_hit := map.get_world_3d().direct_space_state.intersect_ray(floor_ray)
	var ok := clear and horizontal < 0.15 and absf(foot.y-stand.y) <= 0.5 and not floor_hit.is_empty()
	ok = ok and absf(floor_hit.position.y) < 0.05 and weapon != null and Economy.get_scrip(p.player_id) == money - cost
	if ok:
		weapon.reserve -= 2
		cost += rack.ammo_price(p)
		rack.interact(p)
		ok = weapon.is_full() and Economy.get_scrip(p.player_id) == money - cost
	print("[flow] field shop ", stand, " nav ", foot, " clear ", clear, " price plus refill ",cost, " ",ok)
	failed = failed or not ok
	for pair: Array in [[Vector3(-21,0,30),Vector3(-69,0,26)], [Vector3(61,0,40),Vector3(104,0,39)], [Vector3(-21,0,30),Vector3(-452,0,66)]]:
		var route := NavigationServer3D.map_get_path(nav,pair[0],pair[1],true)
		var metres := 0.0
		for i in range(1,route.size()):
			metres += route[i].distance_to(route[i-1])
		print("[flow] ",pair[0]," to ",pair[1], " length ",snappedf(metres,0.1))
		failed = failed or route.is_empty() or route[-1].distance_to(pair[1]) > 1.5


func _compare(label: String) -> void:
	var walls := map.get_node("OcclusionWalls") as OcclusionWalls
	var previous := walls.want
	var cutoff := LightRange.map_end(map,str(GLSettings.gfx("gfx_view")))
	if not walls.built:
		walls.build()
	for trial in [0,1,2,3]:
		# ABBA order limits bias from one-time uploads and game time.
		var enable: bool = trial in [1,2]
		walls.want = enable
		LightRange.apply(map, cutoff if enable else 0.0)
		await _wait_frames(24)
		var intervals: Array[float] = []
		var begin := Time.get_ticks_usec()
		var prev := begin
		for frame in 120:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			intervals.append((now-prev)/1000.0)
			prev = now
		intervals.sort()
		var result := {"occlusion":get_viewport().use_occlusion_culling,"fps":snappedf(120000000.0/(prev-begin),0.1),
			"p95_ms":snappedf(intervals[113],0.01),"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"triangles":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
		timings[label+"_ab"+str(trial)] = result
		print("[compare] ",label," ",result)
		failed = failed or result.occlusion != enable
	walls.want = previous
	LightRange.apply(map,cutoff)
