extends "res://gravelight/tools_src/smoke_front_fighter.gd"
## Pilot uses the same controls as the manual crossing proof, at real physics
## cadence so every escort flies independently, including the entire return.
var lost := false

func _ready() -> void:
	ProfileSave.path = "user://_qa_wing_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_wing_settings.cfg"
	GLSettings.values["jet_assist_level"] = "easy"
	GLSettings.values["homage_bosses"] = false
	GameState.bot_count = 1
	stride = 1
	Campaign.reset()
	_run.call_deferred()

func _run() -> void:
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for i in 30:
		await get_tree().physics_frame
	map.get_node("Gameplay/InnOpening").cancel()
	for zone: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zone)
	p = map.player
	hub = JetHub.find(get_tree())
	jet = hub.front.jet
	for part in Ho229Airframe.PARTS:
		jet.install(part, true)
	p.global_position = hub.front.exit_point(0)
	p.velocity = Vector3.ZERO
	var wing = map.get_node("FrontWing")
	var rescues := BoundsGuard.rescues_total
	_check(map.players.size()==2,"two pilots")
	var gun := get_tree().get_first_node_in_group(FlakEmplacement.GROUP) as FlakEmplacement
	gun.buy(1)
	var demon := Nachtmahr.new()
	demon.setup(null,{},1)
	map.add_child(demon)
	demon.global_position = gun.muzzle()+Vector3.UP*90+Vector3.RIGHT*20
	demon.vel = Vector3.ZERO
	demon.set_physics_process(false)
	demon.set_process(false)
	for i in 50:
		await get_tree().physics_frame
	_check(gun.target==null,"no sortie, no fire")
	_watch(wing)
	if "--film" in OS.get_cmdline_user_args():
		_film(wing)
	await _leg(1)
	_check(gun.damage_done>0,"paid flak struck demon %.1f"%gun.damage_done)
	_check(wing.launches==1 and wing.commands>0,"one autonomous launch")
	_check(wing.joined==1,"in formation")
	for i in 60*145:
		await get_tree().physics_frame
		if wing.pilots.is_empty() and wing.recoveries.is_empty() and map.players[2].carry == null:
			break
	var bot: Player = map.players[2]
	if "--loss" in OS.get_cmdline_user_args():
		_check(lost and wing.losses==1 and hub.front.closest(bot.global_position)==1 and bot.carry==null and JetFlight.spot_legal(bot,bot.global_position) and not hub.any_flight(),"escort chute and playable return at %s"%bot.global_position)
	else:
		_check(wing.losses==0 and wing.returns==1 and bot.carry==null and bot.global_position.distance_to(hub.front.exit_point(1))<30, "returned at %s, losses %d"%[bot.global_position,wing.losses])
	_check(BoundsGuard.rescues_total==rescues,"no rescues")
	print("[wing] RESULT ", "PASS" if failures==0 else "FAIL")
	get_tree().quit(failures)

func _watch(wing) -> void:
	var watched := {}
	while true:
		for id: int in wing.pilots:
			var pilot = wing.pilots[id]
			if not watched.has(id):
				watched[id] = true
				pilot.f.ended.connect(_arrival.bind(pilot.f), CONNECT_ONE_SHOT)
			if "--loss" in OS.get_cmdline_user_args() and pilot.joined and pilot.f.agl > 40 and not lost:
				pilot.f.health = 0
				pilot.f._airframe_end()
				lost = map.players[id].carry is Parachute
				break
			print("[wing] ",id," state ",pilot.state," at ",pilot.f.s.pos," joined ",pilot.joined," returning ",pilot.returning)
		await get_tree().create_timer(5.0).timeout


func _arrival(landed: bool, f: JetFlight) -> void:
	print("[wing] flight ended at %s, velocity %s, fuel %.1f, hp %.1f, landed %s, crashed %s, bailed %s"
			% [f.s.pos, f.s.vel, f.s.fuel, f.health, landed, f.crashed, f.bailed])

func _film(wing) -> void:
	var cycle := DayCycle.of(map)
	if cycle != null:
		cycle.hold_hour(16.5)
	var dir := "res://.smoke_logs/film/wing"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	while wing.joined==0:
		await get_tree().physics_frame
	var camera := Camera3D.new()
	camera.fov = 57.0
	camera.cull_mask &= ~WeaponHolder.VM_LAYER
	map.add_child(camera)
	camera.add_to_group(StringName(FlightView.config().get("camera_group","flight_camera")))
	for layer: Node in get_tree().root.find_children("*","CanvasLayer",true,false):
		layer.hide()
		# Some overlays re-enable themselves in _process during a flight.
		layer.offset = Vector2(9000, 0)
	var frame := 0
	for i in 300:
		await get_tree().physics_frame
		if not wing.pilots.has(2) or not hub.is_flying(1):
			break
		var escort: JetFlight = wing.pilots[2].f
		var target: Vector3 = escort.s.pos
		var line: Vector3 = (p.global_position-target).normalized()
		var right := line.cross(Vector3.UP).normalized()
		camera.global_position = target-line*18.0+right*lerpf(15.0,-9.0,i/300.0)+Vector3.UP*3.3
		camera.look_at(target.lerp(p.global_position,0.06))
		camera.current = true
		if i%5 in [0,2]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(dir+"/%04d.jpg"%frame,0.95)
			frame += 1
	print("[wing] recorded ",frame)
	camera.queue_free()
