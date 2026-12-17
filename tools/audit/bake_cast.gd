extends Node
## Run with --headless after reimporting any cast GLB. Keep CPU index and bind
## streams for runtime mesh assembly off the rendering device readback path.
const CAST := preload("res://gravelight/world/people/cast_mesh.gd")
const ROOT := "res://assets/ours/characters/cast/"


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_tree().quit(2)
		return
	var names := PackedStringArray(["winder"])
	for path: String in DirAccess.get_files_at(ROOT):
		if path.ends_with(".glb"):
			names.append(path.trim_prefix("char_").trim_suffix(".glb"))
	names.sort()
	var check_only := false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--check":
			check_only = true
		elif arg.begins_with("--only="):
			var id := arg.trim_prefix("--only=")
			if not names.has(id):
				push_error("No imported cast model named " + id)
				get_tree().quit(1)
				return
			names = PackedStringArray([id])
		else:
			push_error("Expected --check or --only=<cast_id>")
			get_tree().quit(2)
			return
	# Validate the entire request before replacing any live cache.
	var decoded := {}
	for id: String in names:
		var path := ROOT + "char_%s.glb" % id if id != "winder" else "res://assets/ours/characters/winder/char_zombie_winder.glb"
		var scene := load(path) as PackedScene
		var problem := _validate(scene) if scene != null else "not imported"
		if problem.is_empty():
			var data := CAST._read(id)
			if data.is_empty() or data.lods.size() < 3:
				problem = "enable mesh LOD generation and supply an albedo atlas with four weights per vertex"
			else:
				decoded[id] = data
		if not problem.is_empty():
			push_error(id + " cannot use the live rig: " + problem)
			get_tree().quit(1)
			return
	if check_only:
		print("CAST CHECK PASS ", decoded.size(), " skinned meshes")
		get_tree().quit(0)
		return
	var folder := ROOT + "geometry/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for id: String in names:
		var row: Dictionary = decoded[id]
		var cache := Resource.new()
		cache.set_meta("vertices", row.arrays)
		cache.set_meta("lods", row.lods)
		var err := ResourceSaver.save(cache, folder + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			get_tree().quit(1)
			return
	print("Prepared ", names.size(), " sets of skinned geometry.")
	get_tree().quit(0)


func _validate(scene: PackedScene) -> String:
	var root := scene.instantiate()
	var skins := root.find_children("*", "MeshInstance3D", true, false)
	var rigs := root.find_children("*", "Skeleton3D", true, false)
	var reason := "expected one skinned mesh and one skeleton"
	if skins.size() == 1 and rigs.size() == 1:
		reason = _check_skin(skins[0], rigs[0])
	root.free()
	return reason


func _check_skin(model: MeshInstance3D, rig: Skeleton3D) -> String:
	if model.mesh == null or model.mesh.get_surface_count() != 1 or model.skin == null:
		return "expected a single skinned atlas surface"
	for bone: String in ZombieRig.bone_names():
		var i := rig.find_bone(bone)
		if i == -1:
			return "missing bone " + bone
		var parent := rig.get_bone_parent(i)
		if (String(rig.get_bone_name(parent)) if parent >= 0 else "") != ZombieRig.parent_of(bone):
			return "wrong parent for " + bone
		var rest := rig.get_bone_global_rest(i)
		var expected := ZombieRig.rest_global(bone)
		if not rest.basis.is_equal_approx(expected.basis) or rest.origin.distance_to(expected.origin) > 0.001:
			return "retarget rest pose at " + bone
	var a := model.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_TEX_UV] == null or a[Mesh.ARRAY_NORMAL] == null or a[Mesh.ARRAY_INDEX] == null:
		return "UV0, normals and indexed triangles are required"
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var face_count := 0
	for u: Vector2 in uv:
		if (u.x < 0.64 and u.y < 0.319) or (u.x > 0.883 and u.y > 0.635 and u.y < 0.815):
			face_count += 1
	if face_count == 0 or face_count == uv.size():
		return "head and kit regions must both be present in the cast atlas"
	return ""
