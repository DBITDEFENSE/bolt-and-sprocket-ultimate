extends Node
## godot --fixed-fps 60 --path . res://gravelight/tools_src/smoke_field_art.tscn -- --capture

var map: MapRoot
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"


func _ready() -> void:
	ProfileSave.path = "user://_qa_field_art.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_field_art.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	GLSettings.values["squad_feed"] = false
	Campaign.reset()
	GameState.bot_count = 0
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[field-art] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1


func _see(label: String, at: Vector3, target: Vector3) -> void:
	var p := map.player
	p.global_position = at + Vector3.UP * 0.03
	p.rotation.y = atan2(at.x - target.x, at.z - target.z)
	# Physics is held still at each mark. Update the actual camera pivot too.
	p.head.rotation.x = asin((target - at - Vector3.UP * Player.EYE_STAND).normalized().y)
	p.set_look_pitch(p.head.rotation.x)
	p.reset_physics_interpolation()
	for i: int in (14 if capture else 2):
		await get_tree().physics_frame
	if capture:
		await RenderingServer.frame_post_draw
		var file := "res://.smoke_logs/field_%s.png" % label
		_check(get_viewport().get_texture().get_image().save_png(file) == OK, label)


func _ray(start: Vector3, end: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(start, end, 1)
	var hit := map.get_world_3d().direct_space_state.intersect_ray(q)
	return "" if hit.is_empty() else str(hit.collider.name)


func _solid(label: String, center: Vector3, axis: Vector3) -> void:
	var nm := map.get_world_3d().navigation_map
	var pos := center + Vector3.UP * 0.06
	# Tall colliders have separately named upper caps above the navigation slice.
	_check(_ray(pos - axis + 0.57 * Vector3.UP, pos + 0.57 * Vector3.UP) == label, label + " solid")
	var nearest := NavigationServer3D.map_get_closest_point(nm, pos)
	var path := NavigationServer3D.map_get_path(nm, pos - axis, pos + axis, true, map.director.nav_mask)
	var ok := path.size() > 2 and path[-1].distance_to(pos + axis) < 0.8 and nearest.distance_to(pos) > 0.65
	for i: int in range(1, path.size()):
		if _ray(path[i - 1] + 0.31 * Vector3.UP, path[i] + 0.31 * Vector3.UP) == label:
			ok = false
	_check(ok, "%s clear route around obstacle (%d points)" % [label, path.size()])


func _run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	(map.get_node("Gameplay/Door_Rocket") as BuyDoor).open(1)
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	for i: int in (90 if capture else 25):
		await get_tree().physics_frame
	map.get_node("Gameplay/InnOpening").cancel()
	var p := map.player
	p.set_process_unhandled_input(false)
	p.set_smooth_view(false)
	p.set_physics_process(false)
	p.weapons.visible = false
	map.hud.visible = false
	GameState.input_blocked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_solid("HayWagon", Vector3(-15.6, 0, 22), Vector3(3, 0, 0))
	_solid("HayRick", Vector3(22, 0, -23.5), Vector3(3.2, 0, 0))
	_solid("SandbagsW", Vector3(32.25, 0, -22), Vector3(0, 0, 2.4))
	_solid("BurntCar", Vector3(49, 0, -14.5), Vector3(0, 0, 2.6))
	_solid("AfBowser", Vector3(-90, 0, 39), Vector3(3.3, 0, 0))
	_solid("AfGenerator", Vector3(-97, 0, 32), Vector3(2.9, 0, 0))
	_check(_ray(Vector3(113, 1.75, 26), Vector3(115.5, 1.75, 26)) == "", "dugout doorway walkable")
	_check(_ray(Vector3(113, 2.23, 26), Vector3(115.5, 2.23, 26)) == "RktBunkerLintel", "dugout lintel solid")
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
		await _see("wagon", Vector3(-12.6, 0, 24.1), Vector3(-15.6, 0.6, 22))
		await _see("rick", Vector3(18, 0, -20.6), Vector3(22, 1.4, -23.5))
		await _see("bags", Vector3(30.4, 0, -18), Vector3(32.5, 0.58, -21.4))
		await _see("scout", Vector3(45.8, 0, -11.6), Vector3(48.8, 0.85, -14.5))
		await _see("crash", Vector3(37, 0, -5), Vector3(46, 1.3, 6))
		await _see("dugout", Vector3(109.5, 0, 27.4), Vector3(114.4, 1.52, 26))
		await _see("bowser", Vector3(-94, 0, 34.5), Vector3(-90, 1.06, 38.5))
	await _see("generator", Vector3(-97.6, 0, 33.89), Vector3(-97, 0.68, 32))
	var gen := map.get_node("Gameplay/AirfieldGenerator") as AirfieldGenerator
	p._update_interaction(0.016)
	_check(p.interact_target == gen and "crank" in p.prompt_text and gen.hold_time(p) == 4.0, "generator controls in reach")
	_check(gen.has_node("Visual/PetrolDynamo") and not gen.get_node("Running").visible, "unpowered generator")
	Input.action_press(&"interact")
	for i: int in 41:
		p._update_interaction(0.1)
	Input.action_release(&"interact")
	await _see("power", Vector3(-97.6, 0, 33.89), Vector3(-97, 0.68, 32))
	_check(gen.is_running() and gen.get_node("Running").visible and not gen.can_interact(p), "field power on")
	print("[field-art] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)
