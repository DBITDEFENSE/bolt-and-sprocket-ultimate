extends Node3D
## Render the runtime prop with a fixed cold key and warm side light. This isolated
## presentation check doesn't start a match, read input, or write user settings.
var out := "res://.smoke_logs/skyline"
var camera := Camera3D.new()


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg == "--before":
			out += "_before"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8b97b0")
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 66, 0)
	key.light_color = Color("#d6e3ff")
	key.light_energy = 1.75
	add_child(key)
	var side := OmniLight3D.new()
	side.position = Vector3(-3, 3, 2)
	side.light_color = Color("#ffc582")
	side.light_energy = 6.0
	side.omni_range = 12.0
	add_child(side)
	camera.far = 360.0
	add_child(camera)
	camera.make_current()
	var dome := NightSkyDome.add_to(self, {"moon_dir": Vector3(-0.25, 0.60, -0.76).normalized(),
		"town_strength": 0.24, "town_dir": Vector3(-0.62, 0.0, -0.78)})
	var mat := dome.material_override as ShaderMaterial
	var prop := V2Model.rocket()
	add_child(prop)
	await _shot("night", Vector3(7, 1.1, 13), Vector3(-0.55, 6, 0), 56)
	await _shot("detail", Vector3(1.5, 6, 2.45), Vector3(0, 6.38, 0), 48)
	await _shot("low", Vector3(-3.6, 1.36, 3.8), Vector3(0, 1.85, 0), 48)
	RenderingServer.global_shader_parameter_set("gl_daylight", 1.0)
	mat.set_shader_parameter("zenith", Vector3(0.28, 0.37, 0.49))
	mat.set_shader_parameter("horizon", Vector3(0.49, 0.54, 0.60))
	mat.set_shader_parameter("cloud_tint", Vector3(0.51, 0.55, 0.6))
	mat.set_shader_parameter("sun_k", 1.0)
	mat.set_shader_parameter("moon_gain", 3.4)
	mat.set_shader_parameter("moon_color", Vector3(1.0, 0.92, 0.81))
	key.light_energy = 3.2
	side.visible = false
	env.ambient_light_energy = 0.9
	await _shot("day", Vector3(-7, 1.8, 13), Vector3(0.9, 6, 0), 56)
	get_tree().quit()


func _shot(id: String, at: Vector3, focus: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.position = at
	camera.look_at(focus, Vector3.UP)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.save_png(out.path_join(id + ".png")) != OK:
		get_tree().quit(3)
	print("Skyline check ", id, " ", img.get_size())
