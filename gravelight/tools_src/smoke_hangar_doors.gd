extends Node
## Run with --headless --audio-driver Dummy --fixed-fps 60.
## Buy from the new west entrance by default. Pass -- --east to reverse.

var map: MapRoot
var p: Player
var failures := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_hangar_doors.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_hangar_doors.cfg"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[hangar] ", "ok " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _place(at: Vector3) -> void:
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.rotation.y = 0
	p.set_look_pitch(-0.22)
	await _frames(8)


func _hold(n: int) -> void:
	Input.action_press(&"interact")
	await _frames(n)
	Input.action_release(&"interact")
	await _frames(5)


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	p = map.player
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	map.get_node("Gameplay/Door_Airfield").open()
	var west := map.get_node_or_null("Gameplay/Door_Hangar2West") as BuyDoor
	var east := map.get_node_or_null("Gameplay/Door_Hangar2") as BuyDoor
	if west == null or east == null:
		_check(false, "two Hangar Two entrances required")
		get_tree().quit(1)
		return
	Economy.grant(p.player_id, 5000)
	await _frames(60)
	var doors := [west, east]
	for door: BuyDoor in doors:
		var at := door.global_position
		await _place(at + Vector3.BACK * 1.8)
		_check(p._probe_interactable() == door and not door.can_interact(p), "%s locked before power" % door.name)
		_check(door.size.x >= 2.59 and _blocked(door), "%s solid across width" % door.name)
		await _hold(60)
		_check(not door.is_open, "%s resists use while unpowered" % door.name)
	await _place(MapAirfieldGen.GENERATOR + Vector3.BACK * 1.95)
	await _hold(270)
	_check(AirfieldGenerator.is_running() and west.can_interact(p) and east.can_interact(p), "crank enables both doors")
	var chosen := east if "--east" in OS.get_cmdline_user_args() else west
	await _place(chosen.global_position + Vector3.BACK * 1.8)
	var before := Economy.get_scrip(p.player_id)
	await _hold(90)
	_check(west.is_open and east.is_open and GameState.is_zone_open(&"HALLE_ZWEI"), "opening %s unlocks both" % chosen.name)
	_check(before - Economy.get_scrip(p.player_id) == 1000, "one 1000 Scrip payment")
	for door: BuyDoor in doors:
		await _walk(door, 0.72, &"move_forward")
		await _walk(door, -0.72, &"move_back")
	await _place(Vector3(-91, 0, 32))
	var d := map.director
	var walker := d.activate_reserved(RoundManager.take_extra_spawn(), Vector3(-115, 0.05, 33))
	walker._enter(Zombie.State.CHASE)
	var boss := d.summon_boss(&"foreman", Vector3(-102, 0, 34)) as Foreman
	boss.fstate = Foreman.F.STALK
	# Keep attacks, rescue warps and spawning out of the navigation check.
	walker.set_physics_process(false)
	boss.set_physics_process(false)
	for actor: Zombie in [walker, boss]:
		for door: BuyDoor in doors:
			await _pursue(actor, door)
		actor.global_position = Vector3(-115, 0.05, 35)
	print("[hangar] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)


func _blocked(door: BuyDoor) -> bool:
	var space := map.get_world_3d().direct_space_state
	for x: float in [-1.2, 0, 1.2]:
		var point := door.global_position + Vector3(x, 1.1, 0)
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.BACK, point + Vector3.FORWARD, Zombie.LAYER_DOOR)
		if space.intersect_ray(ray).is_empty():
			return false
	return true


func _walk(door: BuyDoor, offset: float, action: StringName) -> void:
	var centre := door.global_position
	var side := 1.0 if action == &"move_forward" else -1.0
	await _place(centre + Vector3(offset, 0, side * 1.9))
	Input.action_press(action)
	for i in 110:
		await get_tree().physics_frame
		if (p.global_position.z - centre.z) * side < -1.9:
			break
	Input.action_release(action)
	_check((p.global_position.z - centre.z) * side < -1.8 and absf(p.global_position.x - centre.x - offset) < 0.2
		and p.is_on_floor(), "player %s %s at %s" % [action, door.name, p.global_position])


func _pursue(body: Zombie, door: BuyDoor) -> void:
	var goal := door.global_position + Vector3.FORWARD * 3.4
	body.global_position = door.global_position + Vector3(0, 0.05, 4.5)
	body.velocity = Vector3.ZERO
	body.force_repath()
	var crossed := false
	for frame in 235:
		await get_tree().physics_frame
		if body is Foreman:
			body._check_lintel()
		body._nav_move(goal, 4.0, 1.0 / 60.0, 0.4)
		if absf(body.global_position.z - door.global_position.z) < 0.15:
			crossed = absf(body.global_position.x - goal.x) < 1.15
		if body.global_position.distance_to(goal) < 0.7:
			break
	_check(crossed and body.global_position.distance_to(goal) < 0.7,
		"%s through %s at %s" % [body.enemy_id, door.name, body.global_position])
