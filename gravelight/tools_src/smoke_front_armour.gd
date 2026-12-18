extends Node
## A real joined-map hull, physical sight lines and a live horde target.
var failed := 0
var map: MapRoot
var p: Player
var tank
var film := false
var camera: Camera3D

func _ready() -> void:
	ProfileSave.path = "user://_qa_armour.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_armour.cfg"
	GLSettings.values["homage_bosses"] = false
	Campaign.reset()
	GameState.bot_count = 0
	film = "--film" in OS.get_cmdline_user_args()
	go.call_deferred()

func check(ok: bool, msg: String) -> void:
	print("[armour] ", "PASS " if ok else "FAIL ",msg)
	if not ok:
		failed += 1

func go() -> void:
	seed(39)
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	map.director.set_physics_process(false)
	for i in 45:
		await get_tree().physics_frame
	map.get_node("Gameplay/InnOpening").cancel()
	map.get_node("Gameplay/Door_Airfield").open()
	p = map.player
	tank = map.get_node("FrontArmour")
	if film:
		var cycle := DayCycle.of(map)
		if cycle != null:
			cycle.hold_hour(16.5)
		camera = Camera3D.new()
		camera.fov = 49.0
		camera.cull_mask &= ~WeaponHolder.VM_LAYER
		map.add_child(camera)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs/film/armour"))
		for layer: Node in get_tree().root.find_children("*","CanvasLayer",true,false):
			layer.hide()
	var ex = map.get_node("Extraction")
	var transport = map.get_node("FrontBomber")
	var old := StringName(ex.stage)
	ex.stage = &"offer"
	check(tank.blocked(),"evacuation preempts heavy armour")
	ex.stage = &"done"
	check(not tank.blocked(),"withdrawn offer permits subsequent waves")
	ex.stage = old
	transport.state = &"ride"
	check(tank.blocked(),"bomber has priority")
	transport.state = &"idle"
	for kind in ["tiger","is2"]:
		await _run(kind)
	print("[armour] RESULT ", "PASS" if not failed else "FAIL")
	get_tree().quit(failed)

func _run(kind: String) -> void:
	p.global_position = Vector3(-150,0.05,66) if kind=="tiger" else Vector3(292,0.05,181)
	p.velocity = Vector3.ZERO
	for i in 3:
		await get_tree().physics_frame
	var ok: bool = tank.start(kind)
	check(ok,"eligible "+kind+" near "+str(p.global_position)+" at "+str(tank.global_position))
	if not ok:
		return
	check(not tank.start(kind) and not tank.is_alive() and tank.collision_layer==0,"warning and duplicate lock")
	tank.set_physics_process(false)
	for i in 420:
		tank._physics_process(1.0/60.0)
		if tank.state!=&"warning":
			break
	check(tank.is_alive() and tank.collision_layer==1,"solid and hostile")
	if not tank.is_alive():
		return
	# Wait for the physics broad phase to publish the newly solid hull.
	for i in 2:
		await get_tree().physics_frame
	var start: Vector3 = tank.global_position
	var front: Vector3 = tank.to_global(Vector3(0,1,-tank._shape.size.z*0.5))
	var rear: Vector3 = tank.to_global(Vector3(0,1,tank._shape.size.z*0.5))
	var trace := PhysicsRayQueryParameters3D.create(rear+tank.global_basis.z*5,front,1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(trace)
	check(hit.get("collider")==tank, "ray strikes rear plate %s"%hit.get("collider"))
	var pos := p.global_position
	p.global_position = start-tank.global_basis.z*22
	check(not tank._can_fire(p),"no shot at a player without cover")
	p.global_position = pos
	var before: float = tank.hp
	tank.ground_hit(front,100,1,0,&"m1911")
	var base: float = before-tank.hp
	before = tank.hp
	tank.ground_hit(hit.get("position",rear),100,1,0,&"m1911")
	check(base>0 and is_equal_approx(before-tank.hp,base*3),"rear triple damage")
	before = tank.hp
	Explosion.detonate(p,front,{"damage":1000,"radius":5.0,"edge_mult":0.25,"sound":"explosion_large"},1,&"panzerschreck")
	check(tank.hp<before, "launcher splash")
	before = tank.hp
	JetTargets.hit(tank,260,1,&"rocket")
	JetTargets.burst(get_tree(),start,9,400,1,&"bomb")
	check(tank.hp<before-800,"rockets and bombs")
	var at: Vector3 = start-tank.global_basis.z*18
	map.director.spawn_burst([at],1)
	await get_tree().physics_frame
	var victim: Zombie
	for z: Zombie in map.director.active_zombies():
		if z.global_position.distance_to(at)<3:
			victim = z
			z._enter(Zombie.State.CHASE)
			z.set_physics_process(false)
	check(victim!=null,"real walker within firing arc")
	var prior: int = tank.shots
	tank._focus = 2
	tank._scan = 0
	for i in 300:
		tank._physics_process(1.0/60.0)
		if tank.shell.is_finite():
			break
	check(tank.shell.is_finite() and tank._marker.visible and tank.shots==prior,"warning visible before damage")
	if film and kind=="tiger":
		camera.current = true
		camera.global_position = tank.to_global(Vector3(7,2.6,-12))
		camera.look_at(tank.global_position+Vector3.UP*1.3)
	var frame := 0
	for i in 300:
		tank._physics_process(1.0/60.0)
		if film and kind=="tiger" and i%5 in [0,2]:
			camera.global_position += tank.global_basis.x*0.035
			camera.look_at(tank.global_position+Vector3.UP*1.3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/film/armour/%04d.jpg"%frame,0.95)
			frame += 1
	check(tank.shots>prior and victim!=null and not victim.is_active(),"crossfire removes walker")
	check(start.distance_to(tank.global_position)>0.1,"hull moves under its own power")
	before = tank.hp
	tank.main_gun(tank._eye(),1)
	check(tank.hp<before,"Sherman penetration")
	var money := Economy.get_scrip(1)
	var count: int = tank.payouts
	p.weapons.current().reserve = 0
	JetTargets.hit(tank,4000,1,&"missile")
	JetTargets.hit(tank,4000,1,&"missile")
	check(not tank.is_alive() and tank.payouts==count+1 and Economy.get_scrip(1)==money+int(tank.cfg.scrip) and p.weapons.current().reserve>0,"one payout, full ammunition")
	if film and kind == "tiger":
		# Stay on the physical wreck as the impact light and fireball die out.
		for i in 120:
			await get_tree().physics_frame
			if i % 5 in [0, 2]:
				camera.global_position += tank.global_basis.x * 0.02
				camera.look_at(tank.global_position + Vector3.UP * 1.3)
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				var result := img.save_jpg("res://.smoke_logs/film/armour/%04d.jpg" % frame, 0.95)
				if result != OK:
					break
				frame += 1
		check(frame == 168, "captured hostile shot and wreck")
	tank._physics_process(float(tank.cfg.wreck_s)+1)
	check(tank.state==&"idle" and not tank._marker.visible,"clean teardown")
