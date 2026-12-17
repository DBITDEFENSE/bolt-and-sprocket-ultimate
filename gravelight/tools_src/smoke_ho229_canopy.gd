extends Node3D
## Matched daylight photos of the actual runtime model. Use -- --before
## before an art pass and run without it to write the matching after set.
var model: Ho229Model
var cam: Camera3D
var tag := "before" if "--before" in OS.get_cmdline_user_args() else "after"
var failures := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_canopy_profile.json"
	GLSettings.path = "user://_qa_canopy_settings.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
	_setup()
	_run.call_deferred()


func _setup() -> void:
	var source := WorldArt.instance("ho229", "Ho229Model")
	source.set_script(Ho229Model)
	model = source as Ho229Model
	model.frozen = true
	model.state = &"parked"
	add_child(model)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("335786")
	sky.sky_horizon_color = Color("bacfe0")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("6f7782")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.05
	sun.light_color = Color("ffeace")
	sun.rotation_degrees = Vector3(-46, -112, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 26.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 180
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("555862")
	ground.material_override = mat
	add_child(ground)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("[canopy] %s %s" % ["PASS" if ok else "FAIL", label])


func _shot(label: String, eye: Vector3, aim: Vector3, fov: float) -> void:
	cam.fov = fov
	cam.look_at_from_position(eye, aim)
	model.advance(0.0)
	if DisplayServer.get_name() == "headless":
		return
	for i: int in 8:
		await RenderingServer.frame_post_draw
	var path := "res://.smoke_logs/ho229_%s_%s.png" % [tag, label]
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)


func _run() -> void:
	model.set_snow(0.0)
	model.set_pose({"canopy": 0.0, "gear": 1.0})
	model.settle()
	var hood := model.part("Canopy_Hood")
	var shut := hood.transform
	var screen := model.part("Windscreen") as MeshInstance3D
	var pane := model.part("HoodGlass") as MeshInstance3D
	var fixed := Transform3D.IDENTITY
	var closed := Transform3D.IDENTITY
	if tag == "after":
		_check(screen != null and pane != null, "separate windscreen and moving glass")
		if screen == null or pane == null:
			get_tree().quit(1)
			return
		fixed = screen.global_transform
		closed = pane.global_transform
		_check(screen.material_override is ShaderMaterial and pane.material_override == screen.material_override,
			"paired glazing with the same finish")
		_check(int(model.lod_triangles().lod0) <= 35000, "close model within its triangle budget")
	var at := Vector3(0, 2.34, -1.23)
	var front := Vector3(-2.95, 3.36, -3.54)
	await _shot("exterior", front, at, 24.0)
	await _shot("profile", Vector3(-3.72, 2.96, -0.88), at, 24.0)
	await _shot("wing", Vector3(-7.2, 5.35, -9.8), Vector3(0, 1.78, -0.6), 42.0)
	model.set_pose({"canopy": 1.0})
	model.advance(0.7)
	_check(model.current("canopy") > 0 and model.current("canopy") < 1, "hinge travels progressively")
	await _shot("lifting", front, at, 34.0)
	model.advance(1.0)
	_check(model.current("canopy") == 1.0 and not hood.transform.is_equal_approx(shut), "hood opens")
	if tag == "after":
		_check(screen.global_transform.is_equal_approx(fixed), "windscreen remains fixed")
		_check(not pane.global_transform.is_equal_approx(closed), "glass moves with the hood")
	await _shot("open", Vector3(-2.8, 4.65, -2.35), at, 34.0)
	model.set_state(&"flying")
	model.set_pose({"canopy": 0.0, "throttle": 0.73})
	model.set_instruments({"ias_kmh": 384.0, "alt_m": 1435.0, "rpm_l": 0.75, "rpm_r": 0.77, "fuel": 0.71})
	model.settle()
	_check(hood.transform.is_equal_approx(shut), "hood returns to sealed pose")
	var eye := model.part("Eye").global_position
	await _shot("cockpit", eye, eye + Vector3.FORWARD, 80.0)
	await _shot("controls", eye, eye + Vector3(0, -0.76, -1), 80.0)
	_check(not model.part("Pilot").visible, "pilot hidden at the eye")
	if tag == "after":
		model.cycle_hood(false)
		model.advance(1.6)
		_check(pane.global_transform.is_equal_approx(closed), "boarding reseats glass on seal")
	print("[canopy] RESULT %s" % ("PASS" if failures == 0 else "FAIL"))
	get_tree().quit(0 if failures == 0 else 1)
