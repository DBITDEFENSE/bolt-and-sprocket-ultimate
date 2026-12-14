extends Node
## Run at the Phase 0 revision. Collect actual meshes before writing the audit.
## godot --headless --audio-driver Dummy --path . res://tools/audit/actors.tscn

func _ready() -> void:
	call_deferred("_measure")


func _mesh(mesh: Mesh, mi: MeshInstance3D = null, materials: Dictionary = {}) -> Dictionary:
	var tris := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		tris += int(indices.size() if indices != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
		materials[mi.get_active_material(surface) if mi else mesh.surface_get_material(surface)] = true
	return {"tri": tris, "mat": materials.size(), "lods": mesh.get_meta("lod_counts", [])}


func _assembly(root: Node) -> Dictionary:
	var materials := {}
	var tris := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			tris += int(_mesh(mi.mesh, mi, materials).tri)
	return {"tri": tris, "mat": materials.size()}


func _measure() -> void:
	var actors := {}
	for id in PeopleBodies.ids():
		actors[id] = _mesh(PeopleBodies.mesh(id))
	for build in ZombieBody.BUILDS:
		for female in [false, true]:
			var stem := ("f_" if female else "m_") + build
			for kit in ZombieBody.KITS:
				actors[stem + "/" + kit] = _mesh(ZombieBody.build_skinned(kit, build, female))
				actors["living/" + stem + "/" + kit] = _mesh(ZombieBody.build_living(kit, build, female))
	for look in ["noriker", "dead"]:
		actors[look] = _mesh(HorseMesh.mesh(look))
		actors[look]["bones"] = HorseMesh.bones().size()
	actors["clips"] = ZombieClips.library().get_animation_list()
	actors["bones"] = ZombieRig.bone_names()
	var extra := {}
	var foreman := Foreman.new()
	add_child(foreman)
	extra["foreman"] = _assembly(foreman)
	foreman.free()
	var walker := Zombie.new()
	add_child(walker)
	for key: String in walker._kind_nodes:
		extra[key] = _assembly(walker._kind_nodes[key])
	walker.free()
	var cell := SphereMesh.new()
	cell.radius = 0.42
	cell.height = 0.84
	cell.material = Mats.get_mat("nachtglas")
	extra["cell"] = _mesh(cell)
	var gear := {}
	for kit: Variant in ZombieClips.cfg()["kits"].values():
		if kit is Dictionary:
			for piece: String in kit.get("gear", {}).keys() + kit.get("gear_one_of", {}).keys():
				var spec := ZombieBody.zombie_gear_mesh(piece)
				gear[piece] = [spec[0], _mesh(spec[1]), _mesh(ZombieBody.zombie_gear_mesh(piece, true)[1])]
	actors["extras"] = extra
	actors["gear"] = gear
	var path := "res://.smoke_logs/actors_audit.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(JSON.stringify(actors, "\t"))
	out.close()
	print("Measured ", actors.size(), " records at ", path)
	get_tree().quit()
