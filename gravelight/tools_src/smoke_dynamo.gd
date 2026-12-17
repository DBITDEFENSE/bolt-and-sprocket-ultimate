extends Node
## godot --audio-driver Dummy --fixed-fps 60 --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/smoke_dynamo.tscn -- --capture
## For comparison run the same script on the previous scene with --capture --before.

var map: MapRoot
var p: Player
var cru: Crucible
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
var before := "--before" in OS.get_cmdline_user_args()
var stamp := "before" if before else "after"


func _ready() -> void:
	for i: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(i, true)
	ProfileSave.path = "user://_qa_dynamo.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_dynamo.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	GLSettings.values["squad_feed"] = false
	GLSettings.values["fov"] = 74.0
	PerkLayout.forced_seed = 251
	Campaign.reset()
	GameState.bot_count = 0
	seed(251)
	_run.call_deferred()


func _check(pass_: bool, message: String) -> void:
	print("[dynamo] ", "PASS " if pass_ else "FAIL ", message)
	if not pass_:
		failures += 1


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _view(at: Vector3, target: Vector3) -> void:
	p.global_position = at + Vector3.UP * 0.02
	p.rotation.y = atan2(at.x - target.x, at.z - target.z)
	p.head.rotation.x = asin((target - p.global_position - Vector3.UP * Player.EYE_STAND).normalized().y)
	p.set_look_pitch(p.head.rotation.x)
	p.reset_physics_interpolation()
	await _frames(24 if capture else 4)


func _shot(label: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var path := "res://.smoke_logs/dynamo_%s_%s.png" % [stamp, label]
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)


func _sample(name_: String) -> void:
	if not capture:
		return
	await _frames(80)
	const FRAMES := 300
	var times := PackedInt64Array()
	var draws := 0.0
	var primitives := 0.0
	var start := Time.get_ticks_usec()
	var previous := start
	for i: int in FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(now - previous)
		previous = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	times.sort()
	print("[dynamo] %s %s n=%d fps=%.2f p50_ms=%.3f p95_ms=%.3f p99_ms=%.3f draws=%d primitives=%d" %
		[stamp, name_, FRAMES, FRAMES * 1e6 / (previous - start), times[149] / 1000.0, times[284] / 1000.0,
		times[296] / 1000.0, roundi(draws / FRAMES), roundi(primitives / FRAMES)])


## Exercise the actual zombie's agent, step-up and collision movement. Suppress
## recovery and combat so a teleport or a melee lunge can't mask a bad stair.
func _route(label: String, start: Vector3, end: Vector3) -> void:
	var walker := map.director.activate_reserved(RoundManager.take_extra_spawn(), start + Vector3.UP * 0.04)
	_check(walker != null, label + " spawned")
	if walker == null:
		return
	walker._enter(Zombie.State.CHASE)
	walker.set_physics_process(false)
	walker.force_repath()
	for i: int in 420:
		await get_tree().physics_frame
		walker._nav_move(end, 4.0, 1.0 / 60.0, 0.4)
		if walker.global_position.distance_to(end) < 0.8:
			break
	_check(walker.global_position.distance_to(end) < 0.8, "%s stopped at %s" % [label, walker.global_position])
	walker.deactivate()
	map.director.on_zombie_returned(walker)


func _cellar() -> void:
	var panel := map.get_node_or_null("Navigation/Geometry/DynTunnelPanel") as StaticBody3D
	_check(panel != null and panel.collision_layer == 1 and panel.find_children("*", "MeshInstance3D", true, false).size() >= 2, "boarding and infill stay together")
	var space := map.get_world_3d().direct_space_state
	for xz: Vector2 in [Vector2(35.7, 39.5), Vector2(41, 37.45), Vector2(48.5, 35.2), Vector2(31.15, 41.4)]:
		var at := Vector3(xz.x, -2, xz.y)
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 4, 1))
		var roof_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 4, 1))
		var yard_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.3, at, 1))
		_check(not floor_hit.is_empty() and absf(floor_hit.position.y + 4.4) < 0.01 and not roof_hit.is_empty()
			and absf(roof_hit.position.y + 0.2) < 0.01 and not yard_hit.is_empty() and absf(yard_hit.position.y) < 0.01,
			"%s floor, soffit, ground" % xz)
	await _view(Vector3(31.15, -3.2, 36.0), Vector3(31.5, -3.15, 42.4))
	await _shot("service")
	await _view(Vector3(40.75, -4.4, 35.85), Vector3(46.0, -3, 37.9))
	await _shot("generator")
	await _view(Vector3(43.55, -4.4, 38.8), Vector3(36.3, -3.1, 42.1))
	await _shot("passage")
	await _view(Vector3(40, -4.4, 37.3), Vector3(42, -3.1, 32))
	await _route("inn to cellar", Vector3(26, 0, 11.6), Vector3(26, -3.2, 21))
	await _route("west stair onto dais", Vector3(32.7, -3.2, 35.4), Vector3(42, -4.1, 33.62))
	await _route("south stair into hall", Vector3(31.15, -3.2, 35.9), Vector3(36.6, -4.4, 41.45))
	await _route("round the alternator", Vector3(43.5, -4.4, 37.9), Vector3(48.2, -4.4, 37.9))
	await _route("south stair up", Vector3(36.6, -4.4, 41.45), Vector3(31.15, -3.2, 35.5))
	await _route("west stair up", Vector3(40, -4.4, 35.4), Vector3(32.65, -3.2, 35.4))


func _run() -> void:
	# gen_map00 can save a candidate bake in GL_GEN_OUT. Test its real
	# collision and doors without replacing a map under another playtest.
	var scene := OS.get_environment("GL_GEN_OUT")
	if scene.is_empty():
		scene = "res://gravelight/maps/map00_crossroads/map00.tscn"
	if before and OS.has_environment("GL_DYNAMO_OLD_ROOM"):
		CrucibleRoom._cfg = GLData.load_json(OS.get_environment("GL_DYNAMO_OLD_ROOM"))
	map = (load(scene) as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		print("[dynamo] ", RenderingServer.get_video_adapter_name(), " ", get_viewport().get_visible_rect().size,
			" ", GLSettings.values.get("graphics_preset"))
	await _frames(90)
	map.get_node("Gameplay/InnOpening").cancel()
	map.hud.hide()
	p = map.player
	p.set_smooth_view(false)
	p.set_process_unhandled_input(false)
	p.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.weapons.hide()
	GameState.input_blocked = false
	Economy.grant_raw(1, 30000)
	for id: String in ["Cellar", "Lager", "Dynamo" if before else "DynamoService"]:
		var door := map.get_node("Gameplay/Door_" + id) as BuyDoor
		var balance := Economy.get_scrip(1)
		door.interact(p)
		_check(door.is_open and balance - Economy.get_scrip(1) == door.cost, id + " paid once")
	if not before:
		var west := map.get_node("Gameplay/Door_Dynamo") as BuyDoor
		var paid := Economy.get_scrip(1)
		west.interact(p)
		_check(west.is_open and paid == Economy.get_scrip(1), "service access unlocks west door without a second charge")
	cru = map.get_node("Gameplay/Crucible") as Crucible
	var c := cru.global_position
	var y := -3.2 if before else -4.4
	var wide := Vector3(35.7, y, 37.8) if before else Vector3(36.2, y, 41.8)
	var aim := Vector3(c.x + 0.8, c.y + 1.35, c.z + 0.95)
	await _view(Vector3(25.95, 0, 11.1), Vector3(26, -1.2, 18.8))
	await _shot("stairs")
	await _view(Vector3(33.0, -3.2, 35.38), Vector3(39, -2.0, 35.0))
	await _shot("entry")
	await _view(wide, aim)
	await _shot("dark")
	_check(not cru.is_powered() and not cru.can_interact(p), "forge waits for power")
	var sw := map.get_node("Gameplay/Kellerschalter") as PowerSwitch
	await _view(sw.global_position + Vector3(0, -0.3, 1.68), sw.global_position + Vector3.UP)
	p._update_interaction(0.016)
	_check(p.interact_target == sw, "lever in reach")
	p.use_interactable(sw)
	await _frames(395)
	_check(cru.is_powered(), "lever energizes forge")
	# The real power surge spawns enemies after six seconds. Remove this variable
	# from the comparison so both scenes measure a warmed empty room.
	for z: Zombie in map.director.active_zombies():
		z.deactivate()
		map.director.on_zombie_returned(z)
	await _view(wide, aim)
	await _shot("room")
	await _sample("wide")
	await _view(Vector3(c.x - 0.25, y, c.z + 3.17), c + Vector3.UP * 1.3)
	await _shot("machine")
	await _sample("machine")
	await _view(wide, aim)
	await _sample("wide_repeat")
	await _view(c + Vector3(0, 0, 1.9), c + Vector3.UP * 1.2)
	p._update_interaction(0.016)
	_check(p.interact_target == cru and cru.can_interact(p), "upgrade prompt")
	var gun := p.weapons.current()
	if gun != null and cru.can_interact(p):
		var result := gun.upgrade_id()
		var scrip := Economy.get_scrip(1)
		p.use_interactable(cru)
		_check(cru.phase == Crucible.Phase.FORGING and scrip - Economy.get_scrip(1) == 5000, "5000 paid")
		await _frames(310)
		_check(cru.phase == Crucible.Phase.OFFERED and cru.forge_seconds == 5 and cru.offer_seconds == 15, "5s forge, 15s offer")
		await _shot("offer")
		p.use_interactable(cru)
		_check(cru.phase == Crucible.Phase.IDLE and p.weapons.find_weapon(result) != null, "upgraded weapon returned")
	else:
		_check(false, "no gun to upgrade or machine inaccessible")
	if not before:
		await _cellar()
	print("[dynamo] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)
