extends Node3D
## Controlled views of the old roadside IS-2 and the two new roaming tanks.
## No Tiger existed in the previous build. Use matching optics and lighting.
const Art := preload("res://gravelight/world/front_armour_art.gd")
const Legacy := preload("res://gravelight/world/is2_art.gd")
const DEST := "res://.smoke_logs/front_armour/"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2e3b49")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8c5d8")
	env.ambient_light_energy = 1.14
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.glow_enabled = true
	var camera := Camera3D.new()
	camera.environment = env
	camera.fov = 33
	add_child(camera)
	camera.make_current()
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60,60)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("515760")
	plane.material = floor_material
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	for side in [-1,1]:
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-39,side * 55,0)
		key.light_energy = 1.6 if side < 0 else 2.35
		key.light_color = Color("cee7ff") if side < 0 else Color("ffead3")
		key.shadow_enabled = side > 0
		add_child(key)
	for kind: String in ["before_is2", "tiger", "is2"]:
		var subject := Node3D.new()
		add_child(subject)
		if kind == "before_is2":
			subject.add_child(Legacy.new())
		else:
			var art := Art.build(subject,kind)
			art.drive(3.0,0.1)
		for view: String in ["bow", "rear"]:
			camera.position = Vector3(8.25,4.37,-8.8) if view == "bow" else Vector3(-6.4,4.07,7.94)
			camera.look_at(Vector3(0,1.15,-1.1 if view == "bow" else .70))
			for i in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.save_jpg(DEST + kind + "_" + view + ".jpg", .94) != OK:
				get_tree().quit(1)
				return
			print("[armour-gallery] ",kind," ",view)
		subject.queue_free()
		await get_tree().process_frame
	get_tree().quit()
