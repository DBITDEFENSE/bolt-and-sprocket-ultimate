extends Node
## godot --audio-driver Dummy --resolution 1280x720 --path . res://gravelight/tools_src/bench_horde.tscn
## Fixed formation on the Crossroads runway. AI movement is held so the same
## bodies stay on screen while real locomotion, skinning and map lighting run.

const ORIGIN := Vector3(-315.0, 0.0, 66.0)
const TIERS := ["shamble", "walk", "jog", "run"]
const KITS := ["villager", "soldier", "miner", "villager", "soldier", "labstaff"]
var _actors: Array[Zombie] = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_horde_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_horde_settings.cfg"
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["fov"] = 80.0
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	if DisplayServer.get_name() == "headless":
		push_error("bench_horde requires rendering")
		tree.quit(1)
		return
	Campaign.reset()
	GameState.bot_count = 0
	seed(162001)
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	tree.root.add_child(map)
	tree.current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	map.director.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player := map.player
	player.set_process_unhandled_input(false)
	player.set_smooth_view(false)
	player.set_physics_process(false)
	# The weapon pose normally initializes on the first movement tick. Keep
	# the benchmark view unobstructed while the local player is pinned.
	player.weapons.hide()
	player.camera.near = 0.5
	player.global_position = ORIGIN + Vector3.UP * 4.3
	player.rotation.y = PI * 0.5
	player.camera.look_at(ORIGIN + Vector3.LEFT * 11.0 + Vector3.UP)
	player.reset_physics_interpolation()
	for i: int in 10:
		await tree.physics_frame
	var count := RoundManager.max_active()
	var columns := ceili(count / 3.0)
	for i: int in count:
		seed(162010 + i)
		var row := floori(float(i) / columns)
		var x: float = [6.5, 11.5, 21.0][row]
		var side := (i % columns - (columns - 1) * 0.5) * (1.15 + row * 0.34)
		var point := ORIGIN + Vector3(-x, 0.04, side)
		var spec := {"enemy_id": "ganger", "tier": TIERS[i % TIERS.size()], "variant": KITS[i % KITS.size()], "health": 400.0}
		var z := map.director.activate_reserved(spec, point)
		if z == null:
			break
		z._enter(Zombie.State.CHASE)
		z.target = player
		z.set_physics_process(false)
		z.global_position = point
		z.look_at(Vector3(ORIGIN.x, point.y, ORIGIN.z))
		z.velocity = -z.global_basis.z * z.speed
		z.reset_physics_interpolation()
		_actors.append(z)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 3000000:
		await RenderingServer.frame_post_draw
	var before := _visible_count(player.camera)
	var steps := Zombie.anim_steps
	var frames := 0
	start = Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 8000000:
		await RenderingServer.frame_post_draw
		frames += 1
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var visible := mini(before, _visible_count(player.camera))
	var animated := Zombie.anim_steps - steps
	print("[bench_horde] GPU=", RenderingServer.get_video_adapter_name(), " resolution=", DisplayServer.window_get_size(),
		" preset=", GLSettings.values["graphics_preset"], " vsync=", DisplayServer.window_get_vsync_mode())
	print("[bench_horde] visible=%d/%d animation_steps=%d frames=%d seconds=%.3f FPS=%.2f" %
		[visible, count, animated, frames, seconds, frames / seconds])
	var shadows := 0
	var bands := [0, 0, 0]
	for z in _actors:
		if z._body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and z._body.layers == PersonRig.CHAR_LAYER:
			shadows += 1
		if z._mesh_tier >= 0:
			bands[z._mesh_tier] += 1
	print("[bench_horde] shadow casters=", shadows, " mesh tiers=", bands)
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
		tree.root.get_texture().get_image().save_png("res://.smoke_logs/bench_horde.png")
	# Exercise both distance transitions after the timed formation and screenshot.
	var far_ok := await _check_rear_row(35.0, 2, 0.38)
	var back_ok := await _check_rear_row(21.0, 1, 0.65)
	var passed: bool = shadows == count and bands[0] > 0 and bands[1] > 0 and visible == count and animated >= count
	tree.quit(0 if passed and far_ok and back_ok else 1)


func _check_rear_row(distance: float, tier: int, bias: float) -> bool:
	var rear := _actors.slice(-8)
	for z: Zombie in rear:
		z.global_position.x = ORIGIN.x - distance
		z.reset_physics_interpolation()
	# Let each real Zombie._process select its own tier from the camera distance.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var matched := 0
	for z: Zombie in rear:
		if z._mesh_tier == tier and is_equal_approx(z._body.lod_bias, bias):
			matched += 1
	print("[bench_horde] rear row %.0f m tier=%d bias=%.2f matched=%d/8" % [distance, tier, bias, matched])
	return matched == 8


func _visible_count(cam: Camera3D) -> int:
	if not cam.current:
		return 0
	var count := 0
	for z: Zombie in _actors:
		var chest := z.global_position + Vector3.UP * 1.25
		if not z.is_visible_in_tree() or not z.is_processing() or z._tree == null or not cam.is_position_in_frustum(chest):
			continue
		var sight := PhysicsRayQueryParameters3D.create(cam.global_position, chest, Zombie.LAYER_WORLD | Zombie.LAYER_DOOR)
		if cam.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			count += 1
	return count
