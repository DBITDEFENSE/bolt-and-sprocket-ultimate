extends Node
## godot --headless --fixed-fps 60 --audio-driver Dummy res://gravelight/tools_src/smoke_front_bomber.tscn
## Rendered --fixed-fps 60 with -- --film: 120 frames at 24 fps, centred on the actual valley touchdown.
const Transport := preload("res://gravelight/world/front_bomber.gd")
var map: MapRoot
var flight: Transport.Flight
var p: Player
var failed := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_front_bomber_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_front_bomber_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["bot_ee_help"] = "full"
	GLSettings.values["homage_bosses"] = false
	Campaign.reset()
	GameState.bot_count = 1
	GameState.bot_ai_mode = "off"
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
	print("[bomber] ", "PASS " if ok else "FAIL ", what)


func wait(s: float) -> void:
	for frame in ceili(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	map.one_front = true
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	await wait(1.4)
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	flight = map.get_node_or_null("FrontBomber")
	check(flight != null and flight.terminals.size()==2 and flight.plane.props.size()==2,"Courier and both APRON terminals")
	if failed:
		get_tree().quit(1)
		return
	Economy.grant_raw(p.player_id,5000)
	var before := Economy.get_scrip(p.player_id)
	var fee := int(flight.link.cost)
	var first := flight.terminals[0]
	var second := flight.terminals[1]
	p.global_position = flight.platforms[0]
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.set_look_pitch(-.23)
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open()
	await wait(.2)
	p.use_interactable(first)
	check(flight.state == &"idle" and Economy.get_scrip(p.player_id) == before,"locked destination cannot charge")
	(map.get_node("Kaltenbrunn/Gameplay/Door_RailYard") as BuyDoor).open()
	await wait(.2)
	check(p._probe_interactable()==first,"first transport console within reach")
	check(not flight.battery.safe(p.global_position-Vector3.RIGHT*8,p.global_position+Vector3.RIGHT*8),"ground squad in gun lane holds fire")
	check(not flight.battery.safe(p.global_position-Vector3.RIGHT*8,p.global_position-Vector3.RIGHT*2),"hold fire on impacts near the squad")
	p.use_interactable(second)
	check(flight.state == &"idle","distant interaction rejected")
	var bot := map.squad.brains[0].player
	bot.global_position = flight.platforms[0]+Vector3(1,.1,1)
	bot.velocity = Vector3.ZERO
	var prior := BoundsGuard.rescues_total
	p.use_interactable(first)
	p.use_interactable(first)
	check(flight.state == &"boarding" and Economy.get_scrip(p.player_id)==before-fee,"single fare per squad")
	flight.battery.net_by_fire(p.player_id,Vector3.LEFT)
	check(flight.battery.shots==0,"safety on at apron")
	await wait(float(flight.cfg.boarding_s)+.25)
	check(flight.state == &"ride" and p.carry==flight and bot.carry==flight,"consenting player and escort aboard")
	if flight.state != &"ride":
		get_tree().quit(1)
		return
	if "--film" in OS.get_cmdline_user_args():
		await _film()
		flight.abort()
		get_tree().quit(failed)
		return
	while flight.state == &"ride" and not flight.battery.armed():
		await get_tree().physics_frame
	var info: Dictionary = GameState.flags[Transport.FLIGHT_FLAG]
	check(info.s == &"ride" and info.p.has(p.player_id) and info.p.has(bot.player_id),"replicated crew list")
	check(flight.active_flight() and flight.plane.position.y>3.0 and p.weapons.holstered,"lift off with turret active")
	await _weapons()
	await wait(float(flight.link.duration)-flight.elapsed+.15)
	check(flight.dock==1 and p.carry==null and p.global_position.distance_to(flight.platforms[1])<4,"on foot at Kaltenbrunn %s" % p.global_position)
	check(bot.carry==null and bot.global_position.distance_to(p.global_position)<6,"escort safely landed")
	_check_stand()
	check(not p.weapons.holstered and not second.can_interact(p),"weapon restored and turnaround blocks repeat fare")
	p.rotation.y = 0.0
	p.set_look_pitch(-.23)
	await wait(.15)
	check(p._probe_interactable()==second,"return terminal within reach")
	flight.elapsed = float(flight.link.cooldown)-.15
	await wait(.2)
	p.use_interactable(second)
	check(flight.state==&"boarding","return trip")
	await wait(float(flight.cfg.boarding_s)+float(flight.link.duration)+.15)
	check(flight.dock==0 and p.carry==null and p.global_position.distance_to(flight.platforms[0])<4,"touchdown at Inn")
	check(bot.carry==null and bot.global_position.distance_to(p.global_position)<6,"escort returns with player")
	_check_stand()
	flight.elapsed = float(flight.link.cooldown)-.15
	await wait(.2)
	var balance := Economy.get_scrip(p.player_id)
	p.use_interactable(first)
	await wait(float(flight.cfg.boarding_s)+float(flight.link.duration)*.32)
	check(flight.state==&"ride" and flight.battery.armed(),"interruption in flight")
	flight.abort()
	flight.abort()
	check(p.carry==null and bot.carry==null and Economy.get_scrip(p.player_id)==balance,"abort returns both riders and refunds exactly once")
	check(BoundsGuard.rescues_total==prior,"no off-map rescues")
	print("[bomber] RESULT: ","PASS" if failed==0 else "FAIL")
	get_tree().quit(failed)


func _check_stand() -> void:
	var stand := flight.terminals[flight.dock]
	var exits: Dictionary = GameState.flags[Transport.FLIGHT_FLAG].x
	for foot: Vector3 in exits.values():
		var snap := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map,foot)
		var distance := stand.global_position.distance_to(foot)
		var flat := Vector2(snap.x-foot.x,snap.z-foot.z).length()
		var floor_hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.15,foot-Vector3.UP*.20,1))
		var supported := not floor_hit.is_empty() and absf(foot.y-floor_hit.position.y-.04)<.02
		var near := flat<.35 and absf(snap.y-foot.y)<.55 and distance>1.0 and distance<3.2
		check(supported and near and foot.z>=flight.platforms[flight.dock].z,"walk-off %s / nav %s, radio %.2fm" % [foot,snap,distance])


func _weapons() -> void:
	var guns := flight.battery
	var where := flight.plane.global_position
	var point := Vector3(where.x-40,.06,66)
	var tail := Vector3(where.x+40,.06,66)
	for at: Vector3 in [point,tail]:
		map.director.spawn_burst([at],1)
	for z in map.director.active_zombies():
		z._enter(Zombie.State.CHASE)
		z.set_physics_process(false)
	await wait(.05)
	var victim: Zombie
	for z in map.director.active_zombies():
		if z.global_position.distance_to(point)<3:
			victim = z
	check(victim!=null,"ground target at runway")
	if victim == null:
		return
	var aim := flight.plane.guns[0].global_position.direction_to(victim.global_position+Vector3.UP)
	var prior := guns.shots
	guns.net_by_fire(9999,aim)
	guns.net_by_fire(p.player_id,Vector3.INF)
	guns.net_by_fire(p.player_id,-aim)
	check(guns.shots==prior,"non-rider, non-finite and reverse shots rejected")
	var hp := victim.hp
	guns.net_by_fire(p.player_id,aim)
	guns.net_by_fire(p.player_id,aim)
	check(guns.shots==prior+1 and (not victim.is_active() or victim.hp<hp),"manned gun damages real zombie and rate-limits duplicate")
	var before_input := guns.shots
	Input.action_press(&"fire")
	await wait(.55)
	Input.action_release(&"fire")
	check(guns.shots - before_input > 2,"held Fire runs the turret on actual player input")
	check(guns.bot_shots>0,"tail gunner fires at a safe target")
	for z in map.director.active_zombies():
		z.set_physics_process(true)
		z.kill_silently()


func _film() -> void:
	var cycle := DayCycle.of(map)
	if cycle != null:
		cycle.hold_hour(16.5)
	var directory := ProjectSettings.globalize_path("res://.smoke_logs/film/bomber")
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(directory) != OK:
		check(false,"cinematic needs a renderer and writable film directory")
		return
	for layer: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false):
		layer.hide()
		# Some overlays re-enable themselves in _process during a flight.
		layer.offset = Vector2(9000, 0)
	var eye := Camera3D.new()
	eye.name = "Touchdown"
	eye.fov = 40.0
	eye.cull_mask &= ~WeaponHolder.VM_LAYER
	eye.far = maxf(600,p.camera.far)
	map.add_child(eye)
	eye.add_to_group(StringName(FlightView.config().get("camera_group","flight_camera")))
	eye.make_current()
	# Find the final descent on this configuration's flight path. Skip the
	# cruise only in film mode, then let the real shuttle run at normal speed.
	var seconds := float(flight.link.duration)
	var contact := seconds*.8
	for n in range(500,1001):
		var pose := Transport.Airframe.pose(flight.plane.routes[0],n*.001,0.0)
		if pose.origin.y < .05:
			contact = n*.001*seconds
			break
	flight.elapsed = contact-2.8
	var count := 0
	for f in range(-30,300):
		await get_tree().process_frame
		var u := clampf(f/299.0,0,1)
		var center := flight.plane.global_position
		var angle := lerpf(-.85,.34,smoothstep(0,1,u))
		eye.global_position = center+Vector3(20*sin(angle),lerpf(10.0,5.4,u),20*cos(angle))
		eye.look_at(center+Vector3(-1.45,2.64,0),Vector3.UP)
		if f < 0 or f != floori(count*2.5):
			continue
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		if frame == null or frame.save_jpg(directory.path_join("%04d.jpg" % count),.96) != OK:
			check(false,"write shot %d" % count)
			return
		count += 1
	check(count==120,"saved %d frames at 24 fps to %s" % [count,directory])
