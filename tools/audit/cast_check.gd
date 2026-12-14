extends Node
## Godot --offscreen --audio-driver Dummy --path . res://tools/audit/cast_check.tscn
## Uses the live RemoteBody, PatronBody, Zombie and HomageBoss constructors.
## The private viewport keeps HUDs, window scaling and desktop size out of captures.

const OUT := "res://.smoke_logs/cast_check"
const DT := 1.0 / 60.0
var view: SubViewport
var cam: Camera3D
var stage: Node3D
var spawn: ZombieSpawn
var errors: PackedStringArray = []
var checks: Array = []
var files: PackedStringArray = []


func _ready() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	seed(12347)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendering driver for cast_check, with --offscreen and --audio-driver Dummy.")
		get_tree().quit(2)
		return
	view = SubViewport.new()
	view.size = Vector2i(1920, 900)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	cam = Camera3D.new()
	view.add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.085, 0.093, 0.104)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.81, 0.84, 0.90)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	_light(Vector3(-29, 28, 0), Color(1, 0.89, 0.78), 1.65, true)
	_light(Vector3(-16, 200, 0), Color(0.61, 0.76, 1), 1.1, false)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(22, 22)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.17, 0.18, 0.2)
	mat.roughness = 1.0
	floor_mesh.material_override = mat
	floor_mesh.position.y = -0.02
	view.add_child(floor_mesh)
	spawn = ZombieSpawn.new()
	spawn.kind = &"edge"
	view.add_child(spawn)

	_reset()
	var dutch: RemoteBody = _player("dutch", -2)
	var survivor: PatronBody = _patron("bartsch", -1)
	_walker("villager", "walk", 0, "bartsch")
	_walker("soldier", "run", 1)
	_boss("alix", 2)
	_advance(16)
	await _shot("mix_a")
	dutch.play_action(&"drink")
	_advance(13)
	await _shot("mix_b")
	_advance(13)
	await _shot("mix_c")
	_frame(-0.54, 1.67, 0.89)
	await _shot("survivor_and_risen")
	if survivor.person != null:
		survivor.person.face.force_blink(3)
		survivor.person.face.step(DT)
		await _shot("blink")

	_reset()
	for i: int in 5:
		var actor: RemoteBody = _player(["dutch", "peg", "deacon", "wren", "jakub"][i], i - 2)
		if i == 0 and actor.person != null:
			actor.person.set_outfit("outfit_dutch_winter")
		if i == 3:
			actor.play_action(&"crate")
	_advance(23)
	await _shot("squad")

	_reset()
	_walker("soldier", "shamble", -2)
	_walker("villager", "walk", -1)
	_walker("miner", "jog", 0)
	_walker("soldier", "run", 1, "", "glasshide")
	_walker("soldier", "walk", 2, "", "ganger", true)
	for i: int in 3:
		_advance(11)
		await _shot("gaits_%d" % i)
	_reset()
	_boss("hammer", -1)
	_boss("reach", 0)
	_boss("alix", 1)
	_advance(23)
	_frame(0, 1.1, 2.5)
	await _shot("cousins")
	_frame(0, 1.66, 0.85)
	await _shot("reach_detail")

	var report := FileAccess.open(OUT + "/check.json", FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"actors": checks, "screens": files, "issues": errors}, "  "))
		report.close()
	print("Cast check wrote ", files.size(), " PNGs to ", OUT, ". Issues ", errors)
	_reset()
	get_tree().quit(0 if errors.is_empty() else 1)


func _light(angle: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angle
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = shadows
	view.add_child(sun)


func _frame(x: float, y: float, scale: float) -> void:
	cam.size = scale
	cam.position = Vector3(x, y + 0.18, 6)
	cam.look_at(Vector3(x, y, 0))


func _reset() -> void:
	if stage != null:
		for n: Node in stage.get_children():
			if n is HomageBoss:
				(n as HomageBoss).cleanup()
			elif n is Zombie:
				(n as Zombie).deactivate()
		stage.free()
	stage = Node3D.new()
	view.add_child(stage)
	_frame(0, 1.05, 2.58)


func _place(actor: Node3D, label: String, slot: int, mesh: MeshInstance3D) -> void:
	print("Checking ", label)
	actor.position = Vector3(float(slot) * 1.075, 0, 0)
	actor.rotation.y = PI
	actor.set_process(false)
	actor.set_physics_process(false)
	var title := Label3D.new()
	title.text = label
	title.font_size = 32
	title.pixel_size = 0.0024
	title.position = actor.position + Vector3(0, 2.18, 0)
	title.outline_size = 4
	stage.add_child(title)
	if mesh == null or mesh.mesh == null:
		errors.append(label + " missing mesh")
		return
	var id := str(mesh.mesh.get_meta("cast_id", ""))
	if id.is_empty():
		errors.append(label + " missing cast portrait")
	var lods: Array = mesh.mesh.get_meta("lod_counts", [])
	if lods.is_empty() or int(lods.min()) < 3:
		errors.append(label + " missing LODs")
	for i: int in mesh.mesh.get_surface_count():
		if mesh.get_active_material(i) == null:
			errors.append(label + " missing material")
	checks.append({"label": label, "cast": id, "head": mesh.mesh.get_meta("cast_head", id), "lods": lods, "morphs": mesh.mesh.get_blend_shape_count()})


func _player(id: String, slot: int) -> RemoteBody:
	print("Loading player ", id)
	var actor := RemoteBody.new()
	stage.add_child(actor)
	actor.setup(StringName(id), 42 + slot)
	actor._tag.hide()
	_place(actor, id.capitalize(), slot, actor.person.body if actor.person != null else null)
	return actor


func _patron(id: String, slot: int) -> PatronBody:
	var actor := PatronBody.new()
	stage.add_child(actor)
	actor.setup({"id": id, "person": id, "pose": "stand"})
	_place(actor, id.capitalize(), slot, actor.person.body if actor.person != null else null)
	return actor


func _walker(kit: String, tier: String, slot: int, risen: String = "", kind: String = "ganger", crawl: bool = false) -> void:
	var actor := Zombie.new()
	stage.add_child(actor)
	actor.activate({"enemy_id": kind, "tier": tier, "variant": kit, "health": 400.0, "crawler": crawl}, spawn, null)
	if risen != "":
		PeopleBodies.dress_risen(actor, risen)
	var title: String = "Risen " + risen.capitalize() if risen != "" else (kit + " / " + ("crawl" if crawl else tier))
	_place(actor, title, slot, actor._body)
	actor.velocity = Vector3.BACK * actor.speed


func _boss(key: String, slot: int) -> void:
	var actor: HomageBoss = CousinHammer.new() if key == "hammer" else (CousinReach.new() if key == "reach" else CousinAlix.new())
	stage.add_child(actor)
	actor.spawn_homage(Vector3.ZERO, 1000.0)
	_place(actor, key.capitalize(), slot, actor._body)
	if actor is CousinAlix:
		(actor as CousinAlix)._set_third_rest(true)
	for marker: Node in actor.find_children("EyeGlow", "", true, false):
		if marker is BossFx.EyeGlow:
			for bead: MeshInstance3D in (marker as BossFx.EyeGlow)._beads:
				var at := ZombieRig.rest_global("Head").origin + bead.position
				if absf(at.y - 1.7213) > 0.01:
					errors.append(key + " glow outside the eye sockets")


func _advance(ticks: int) -> void:
	for i: int in ticks:
		for n: Node in stage.get_children():
			if n is Zombie:
				(n as Zombie)._animate(DT)
			elif n is RemoteBody:
				(n as RemoteBody).update_pose(DT, 0.0, 0.0, NetMatch.PF_FLOOR)
			elif n is PatronBody:
				(n as PatronBody)._process(DT)


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("Rendering ", key)
	var image: Image = view.get_texture().get_image()
	var file: String = OUT.path_join(key + ".png")
	if image == null or image.is_empty() or image.save_png(file) != OK:
		errors.append("Failed capture " + file)
	else:
		print("shot ", file)
		files.append(file)
