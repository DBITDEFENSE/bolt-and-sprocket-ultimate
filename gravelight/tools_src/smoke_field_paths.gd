extends Node
## Check entry links and navigation coverage separately from round recovery.
## Step the actors' real navigation and collision directly, without combat,
## boss charges or relocation masking a blocked doorway.

var failures := 0


func check(ok: bool, what: String) -> void:
	print("[field path] ", "ok " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func _ready() -> void:
	ProfileSave.path = "user://_qa_field_paths.json"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()


func run() -> void:
	Campaign.reset()
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	get_tree().root.add_child(map)
	GameState.god_mode = true
	var d := map.director
	var p := map.player
	p.global_position = Vector3(-130, 0.05, 40)
	GameState.open_zone(&"GROUNDS")
	map.get_node("Gameplay/Door_Airfield").open()
	map.get_node("Gameplay/Door_Hangar2").open()
	for i: int in 90:
		await get_tree().physics_frame
	check(ZoneVolume.zone_at(get_tree(), Vector3(-106, 0, 28.85)) == &"HALLE_ZWEI", "hangar threshold")
	var missed := 0
	var n := 0
	var nav := map.get_world_3d().navigation_map
	for x: int in range(-462, -44, 8):
		for z: int in range(7, 77, 6):
			var at := Vector3(x, 0, z)
			if not d.spawn_spot_ok(at):
				continue
			n += 1
			var path := NavigationServer3D.map_get_path(nav, Vector3(-16, 0, 30), at, true, d.nav_mask)
			if path.is_empty() or path[-1].distance_to(at) > 1.5:
				print("miss ", at)
				missed += 1
	check(n > 500 and missed == 0, "%d open destinations, %d unreachable" % [n, missed])
	var f := d.summon_boss(&"foreman", Vector3(-106, 0, 34)) as Foreman
	f.set_physics_process(false)
	f.fstate = Foreman.F.STALK
	var walker := d.activate_reserved(RoundManager.take_extra_spawn(), Vector3(-15, 0.05, 30))
	walker._enter(Zombie.State.CHASE)
	walker.set_physics_process(false)
	for leg: Array in [[walker, Vector3(-15, 0, 30), Vector3(-55, 0, 30)], [f, Vector3(-14, 0, 30), Vector3(-52, 0, 30)], [f, Vector3(-97, 0, 36), Vector3(-106, 0, 23)], [f, Vector3(-65, 0, 35), Vector3(-67, 0, 25)]]:
		var body: Zombie = leg[0]
		var goal: Vector3 = leg[2]
		body.global_position = leg[1] + Vector3.UP * 0.05
		body.velocity = Vector3.ZERO
		body.force_repath()
		for frame: int in 950:
			await get_tree().physics_frame
			if body is Foreman:
				body._check_lintel()
			body._nav_move(goal, 4.0, 1.0 / 60.0, 0.4)
			if body.global_position.distance_to(goal) < 1.0:
				break
		check(body.global_position.distance_to(goal) < 1.0, "%s to %s stopped at %s" % [body.enemy_id, goal, body.global_position])
	print("[field path] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)
