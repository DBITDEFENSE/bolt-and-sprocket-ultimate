extends Node
## T-374 (UPDATE 27b): two frames of the jet's HUD with the key strip (JetKeyHints), on the ground and in the air, for
## the morning's look. A small world of its own (a sky, a sun, a flat field, the airfield stand-in), a real JetFlight
## for the local pilot with its HUD, frozen (JetFlight.manual) where it is shot. Rendered: run it under WSL + Xvfb only
## (never a window on the owner's screen), with the render lock (docs/u27b/WORKER_RULES.md):
##   sh tools/wsl_godot.sh --res=1280x720 --path . res://gravelight/tools_src/key_strip_capture.tscn -- --out=<dir>
## Writes <dir>/strip_ground.png and <dir>/strip_air.png.

var _out: String = "user://key_strip"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_abs(_out))
	GLSettings.apply_bindings()
	GLSettings.values["jet_key_hints"] = "always"
	GLSettings.values["jet_assist_level"] = "assisted"
	GLSettings.using_pad = false
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	var world: Node3D = Node3D.new()
	add_child(world)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = e
	world.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.36, 0.24)
	pm.material = mat
	mi.mesh = pm
	mi.position = Vector3(0, 1, 0)
	body.add_child(mi)
	world.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	var p: Player = Player.new()
	p.player_id = 1
	world.add_child(p)
	var af: JetStandIn = JetStandIn.new()
	world.add_child(af)
	af.global_position = Vector3(12, 0, 700)
	af.strip = {"center": Vector3(12, 0, 530), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await _frames(3)
	var f: JetFlight = JetFlight.spawn_local(p, af, null)
	f.manual = true
	f.demons_enabled = false
	await _frames(30)
	var h: JetKeyHints = JetKeyHints.of(f)
	if h != null:
		h.rebuild()
	await _frames(10)
	_shot("strip_ground")
	# in the air: level at 200 m, the camera toggled once (the toast says which view)
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = Vector3(12, 200, 300)
	f.s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	FlightModel.trim_level(f.s, 85.0, f.fm)
	f.aim_dir = Vector3.FORWARD
	for i: int in 30:
		f.input_override = {"aim": Vector3.FORWARD, "camera": i == 20}
		f.step(1.0 / 60.0)
		await get_tree().process_frame
	if h != null:
		h.rebuild()
	await _frames(10)
	_shot("strip_air")
	print("key_strip_capture: wrote %s/strip_ground.png and strip_air.png (strip %s)" % [_out, str(h.strip_rect(Vector2(1920, 1080))) if h != null else "none"])
	get_tree().quit(0)


func _shot(tag: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_warning("key_strip_capture: no image (headless?)")
		return
	img.save_png(_abs(_out.path_join(tag + ".png")))


func _abs(p: String) -> String:
	if p.begins_with("user://") or p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	if p.is_absolute_path():
		return p
	return ProjectSettings.globalize_path("res://").path_join(p)
