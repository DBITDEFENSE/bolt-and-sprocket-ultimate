extends Node
## Real Crossroads scene. Exercise a normal and a special wave, manual impact,
## replay, roof colliders and the walkable surfaces below. Optional -- --shots.
## -- --burst alone follows a single real descent through cleanup. For repeatable
## rendered sampling, run with --fixed-fps 60 and a non-headless display driver.
const Desk := preload("res://gravelight/world/rocket/launch_desk.gd")
var map: MapRoot
var desk: Desk
var fails := 0
var shots := OS.get_cmdline_user_args().has("--shots")
var profile := OS.get_cmdline_user_args().has("--profile")
var burst := OS.get_cmdline_user_args().has("--burst")
var cam: Camera3D


func _ready() -> void:
	ProfileSave.path = "user://_qa_impact.json"
	GLSettings.path = "user://_qa_impact.cfg"
	if shots or burst:
		GLSettings.values["subtitles"] = false
	Campaign.reset()
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.bot_count = 0
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("[impact] ",label,"  ","PASS" if ok else "FAIL")
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func photo(label: String, eye: Vector3, focus: Vector3) -> void:
	if not shots:
		return
	# Lighting and the mine's visibility groups follow the local player.
	if eye.y < 0.0:
		map.player.global_position = eye - Vector3.UP * 1.55
		map.get_node("TheDeep").pulse = 0.0
	cam.global_position = eye
	cam.look_at(focus)
	cam.reset_physics_interpolation()
	for ui: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false):
		ui.hide()
	for i in 12:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://.smoke_logs/impact_" + label + ".png")
	if OS.get_cmdline_user_args().has("--news"):
		image.save_jpg("res://.smoke_logs/impact_" + label + ".jpg",0.84)


## Keep the scene's grading and blast response. Read back the rendered frames
## immediately, but defer PNG compression until after the effect has finished.
func yard_burst() -> void:
	var site := Desk.Cycle.surface(map, Vector2(16, 37.8))
	cam.global_position = Vector3(31.8, 1.72, 46.6)
	map.player.global_position = cam.global_position - Vector3.UP * 1.55
	cam.look_at(site + Vector3.UP * 5.4)
	cam.reset_physics_interpolation()
	for ui: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false):
		if not (ui is LookPost or ui is BlastScreen or ui.get_parent() is Desk.Stage):
			ui.hide()
	for i in 12:
		await RenderingServer.frame_post_draw
	if profile:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		for i in 90:
			await RenderingServer.frame_post_draw
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		BotProf.on = true
		BotProf.reset()
		var contact := -1
		desk._descend(site)
		for frame in 240:
			await RenderingServer.frame_post_draw
			var stamp := Time.get_ticks_usec()
			times.append(float(stamp-last)/1000.0)
			last = stamp
			if contact < 0 and not desk.history.is_empty():
				contact = frame
		for entry in BotProf.report():
			if "strike." in entry:
				print("[strike-perf] ",entry)
		check(contact >= 0, "contact frame found")
		if contact > 0:
			for sample in [["incoming",times.slice(0,contact)],["blast",times.slice(contact,contact+120)]]:
				var ms: Array = sample[1]
				var fps := 1000.0 * ms.size() / float(ms.reduce(func(a,b): return a+b))
				ms.sort()
				print("[strike-perf] %s fps=%.1f p95=%.2fms max=%.2fms" % [sample[0],fps,ms[floori(ms.size()*0.95)],ms.back()])
			print("[strike-perf] contact %.2fms" % times[contact])
		return
	var labels: Array[String] = ["approach", "hit", "010", "030", "070", "140", "500"]
	var targets: Array[float] = [0.0, 0.10, 0.30, 0.70, 1.40, 5.0]
	var images: Array[Image] = []
	var samples: Array[float] = []
	images.resize(labels.size())
	samples.resize(labels.size())
	var timeout := get_tree().create_timer(Desk.Cycle.DESCENT + 12.0)
	desk._descend(site)
	var incoming := desk.falling
	check(is_instance_valid(incoming) and is_equal_approx(desk.remaining, Desk.Cycle.DESCENT), "directed approach begins")
	var elapsed := -desk.remaining
	var saw_plume := false
	var plume: Desk.Plume
	var next_sample := 1
	var index := 1
	while timeout.time_left > 0.0:
		await RenderingServer.frame_post_draw
		if desk.history.is_empty():
			elapsed = -desk.remaining
			# Keep an earlier frame at low rates if a long tick skips the last 40ms.
			if desk.remaining > 0.0 and desk.remaining <= maxf(0.01, 1.05 * get_process_delta_time()):
				if images[0] == null or samples[0] < -0.04:
					images[0] = get_viewport().get_texture().get_image()
					samples[0] = elapsed
			continue
		if index == 1:
			elapsed = 0.0
			print("[impact] contact frame ", Engine.get_frames_drawn())
			plume = desk.stages[0].plume
			saw_plume = is_instance_valid(plume) and plume.visible
			check(saw_plume, "live impact spawned plume")
		else:
			elapsed += get_process_delta_time()
		if index < images.size() and elapsed >= targets[index - 1] - 0.00001:
			images[index] = get_viewport().get_texture().get_image()
			samples[index] = elapsed
			index += 1
		if not is_instance_valid(plume) or not plume.visible:
			break
		if elapsed >= next_sample:
			print("[impact] elapsed %.2f age %.2f active %s paused %s" % [elapsed, plume.age, plume.can_process(), get_tree().paused])
			next_sample += 1
	check(desk.history.size() == 1 and desk.history[0].is_equal_approx(site), "one yard impact")
	check(saw_plume and not plume.visible and not plume.is_processing() and not is_instance_valid(incoming)
		and desk.remaining < 0.0, "approach and plume cleaned up at %.3fs" % elapsed)
	check(samples[0] < 0.0 and is_zero_approx(samples[1]), "captured approach and first impact frame")
	for i in images.size():
		var path := "res://.smoke_logs/impact_burst_%s.png" % labels[i]
		check(images[i] != null and images[i].save_png(path) == OK, "%s  t=%.3fs" % [path, samples[i]])


func run() -> void:
	if DisplayServer.get_name() == "headless":
		if burst:
			check(false, "--burst requires a renderer")
			get_tree().quit(1)
			return
		shots = false
	if shots or burst:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	if burst:
		# This off-screen camera runs on its own clock. A stray Esc or
		# controller Start must not pause gameplay while its timeout runs.
		map.pause_menu.set_process_unhandled_input(false)
	GameState.god_mode = true
	await frames(20)
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	map.player.process_mode = Node.PROCESS_MODE_DISABLED
	desk = map.get_node("LaunchDesk")
	if shots or burst:
		cam = Camera3D.new()
		cam.fov = 72
		if not burst:
			cam.add_to_group(&"flight_camera")
		add_child(cam)
		cam.make_current()
		var daylight := DayCycle.of(map)
		if daylight:
			daylight.hold_hour(15.0)
		await get_tree().create_timer(2.5).timeout
		if burst:
			await yard_burst()
			print("RESULT impact_burst ", "PASS" if not fails else "FAIL", " failures=",fails)
			get_tree().quit(1 if fails else 0)
			return
		var horse := map.get_node("Horses/YardHorse") as Horse
		horse.stand_at(16.0,41.5,180.0)
		await photo("horse",Vector3(19.2,1.4,43.5),Vector3(16,1.17,41.5))
		var jet := map.get_node("Gameplay/Ho229") as Ho229Airframe
		for id: StringName in Ho229Airframe.PARTS:
			jet.install(id,true)
		await photo("wing",Vector3(-66,3.2,29),Vector3(-72,1.15,19))
		await photo("bomber",Vector3(-101,2.9,28.3),Vector3(-108,2.1,20))
		await photo("courier",Vector3(-113,2.6,28.7),Vector3(-107.2,2.65,21.7))
		var before := map.player.global_position
		await photo("tunnel",Vector3(22.5,-1.68,-7),Vector3(20.64,-1.88,-7.6))
		await photo("drift",Vector3(18.8,-8.4,-22.65),Vector3(15.28,-8.52,-22))
		await photo("gallery",Vector3(9.7,-17.5,19.5),Vector3(9.25,-17.68,21.72))
		map.player.global_position = before
	var cycle := desk.cycle
	check(is_equal_approx(Desk.Cycle.NOTICE, 5.0) and is_equal_approx(Desk.Cycle.DESCENT, 0.90), "five-second warning and 0.90s descent")
	# A world event can arrive while the client's initial resync is in flight.
	desk._burst(Vector3(-80,0,14), false, true, 2, false)
	check(desk.history.is_empty(), "out-of-order event waits for the history snapshot")
	var warning_left := Desk.Cycle.NOTICE - 1.0
	var descent_left := Desk.Cycle.DESCENT * 0.5
	desk._restore_impacts(PackedVector3Array(), Vector3(-210,0,20), warning_left)
	desk._restore_descent(Vector3(-68,9,20), descent_left)
	check(desk.marker >= 0 and cycle._marker >= 0 and desk.marker != cycle._marker, "rejoin restores both warnings")
	check(is_equal_approx(desk.remaining,descent_left) and is_equal_approx(cycle.seconds,warning_left), "rejoin keeps time remaining")
	desk._clear_marker()
	desk.remaining = -1.0
	if is_instance_valid(desk.falling):
		desk.falling.queue_free()
	cycle.finish()
	cycle._rng.seed = 881
	cycle._round(7,false)
	check(cycle.seconds < 0, "off-cycle round stays clear")
	for r in [8,16,24]:
		cycle._round(r,r==16)
		var chosen := cycle.point
		check(is_equal_approx(cycle.seconds, Desk.Cycle.NOTICE) and chosen.is_finite(), "warning on round " + str(r))
		cycle._round(r,false)
		check(cycle.point == chosen,"duplicate event ignored")
		cycle._process(Desk.Cycle.NOTICE - Desk.Cycle.DESCENT - 0.05)
		check(not cycle._descending and cycle.seconds > Desk.Cycle.DESCENT, "warning before descent")
		cycle._process(0.10)
		check(cycle._descending and is_equal_approx(cycle.seconds, Desk.Cycle.DESCENT - 0.05), "descent begins on time")
		cycle._process(Desk.Cycle.DESCENT - 0.10)
		check(is_equal_approx(cycle.seconds, 0.05) and map.player.hp > 0,"descent before damage")
		cycle._process(0.06)
		check(cycle.seconds < 0 and cycle.last_round == r,"impact consumed")
		await frames(2)
	check(desk.history.size() + int(desk.destroyed) >= 3, "each wave changed the map")
	var spots := [Vector2(14.0,29.0),Vector2(-110,20),Vector2(13,-46),Vector2(116,26)]
	for spot: Vector2 in spots:
		var at := Desk.Cycle.surface(map,spot)
		desk._impact_at(at,1,false)
		await frames(3)
		var after := Desk.Cycle.surface(map,spot)
		check(after.y < 6.0 and after.y < at.y, "roof gives way at " + str(spot) + " " + str(at.y) + " -> " + str(after.y))
	check(Desk.Cycle.surface(map,Vector2(6,29)).y > 6.5, "distant stable roof still solid")
	check(Desk.Cycle.surface(map,Vector2(-119,20)).y > 6.5, "opposite hangar edge still solid")
	desk._impact_at(Vector3(28.1,0,38),0,true)
	check(map.get_node("Navigation/Geometry/YardCart").get_child(0).disabled, "cart removed with its collision")
	desk._impact_at(Vector3(-216,0,66),0,true)
	var count := desk.history.size()
	desk._burst(desk.history[-1], false, true, count - 1, false)
	desk._restore_impacts(desk.history.duplicate(),Vector3.INF,-1.0)
	check(desk.history.size() == count and desk.scars.size() <= 8,"reliable replay does not duplicate damage")
	check(desk.scars.back().has_node("FrozenRim"),"open ground has a burned rim")
	for i in 650:
		await get_tree().process_frame
		if map.has_node("SurfaceDamage") and not map.get_node("SurfaceDamage").is_processing():
			break
	check(map.has_node("SurfaceDamage") and not map.get_node("SurfaceDamage").is_processing(), "render batches finished")
	check(map.has_node("BrokenRafters") and map.get_node("BrokenRafters").get_child_count() >= 3, "roof cuts leave exposed rafters")
	if shots:
		await get_tree().create_timer(5.0).timeout
	await photo("yard",Vector3(24,3.8,44),Vector3(28,0.3,38))
	await photo("stable",Vector3(17,16,37),Vector3(14,5,29))
	await photo("hangar",Vector3(-116,17,30),Vector3(-110,7,20))
	await photo("hangar_inside",Vector3(-116,2,24),Vector3(-110,7,20))
	await photo("church",Vector3(16,22,-34),Vector3(13,10,-46))
	desk._impact_at(Vector3(12,12,8),0,true)
	await frames(7)
	check(desk.destroyed and desk.bomber.ready_to_leave,"automatic inn strike unlocks extraction")
	if shots:
		await get_tree().create_timer(6.0).timeout
		await photo("inn", Vector3(15,1.71,-3),Vector3(12,2,9))
		await photo("inn_yard", Vector3(12,2,17.9),Vector3(11,1.55,8))
		var widow := map.get_node("Person_widow") as ExtraPerson
		var feet := widow.bodies[0].global_position
		check(absf(feet.y)<0.1 and widow.bodies[0].is_visible_in_tree(), "widow remains on the ground")
		await photo("widow", feet + Vector3(-2.9,1.62,1.8),feet + Vector3.UP)
		await photo("shelf", Vector3(4.03,1.65,9.6),Vector3(4.03,1.14,11.54))
	var ruins := map.get_node("BurnScar")
	desk._impact_at(Vector3(12,0,8),0,true)
	check(map.get_node("BurnScar") == ruins and not desk._live_collapse, "repeat hit leaves the settled ruins intact")
	print("RESULT impact_cycle ", "PASS" if not fails else "FAIL", " failures=",fails)
	get_tree().quit(1 if fails else 0)
