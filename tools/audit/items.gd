extends Node
## Phase 0. Run items.py to index map instances, perform this probe and format the report.
## No scene transitions, saved settings changes, or gameplay.

const DIR := "res://.smoke_logs/"
const Wristwatch := preload("res://gravelight/weapons/wristwatch.gd")


func _ready() -> void:
	ProfileSave.path = "user://_qa_item_inventory.json"
	ProfileSave.profile = ProfileSave.new_profile()
	call_deferred("_collect")


func _measure(model: Node) -> Dictionary:
	var materials := {}
	var triangles := 0
	var surfaces := 0
	var meshes := 0
	var joints := 0
	var anims := 0
	var nodes := model.find_children("*", "", true, false)
	nodes.push_front(model)
	for child: Node in nodes:
		var copies := 1
		var inst := child as MeshInstance3D
		if child is MultiMeshInstance3D and child.multimesh != null:
			copies = child.multimesh.instance_count
			inst = MeshInstance3D.new()
			inst.mesh = child.multimesh.mesh
			inst.material_override = child.material_override
			inst.material_overlay = child.material_overlay
		if child is Skeleton3D:
			joints += child.get_bone_count()
		if child is AnimationPlayer:
			anims += child.get_animation_list().size()
		if inst == null or inst.mesh == null:
			if inst and inst != child:
				inst.free()
			continue
		meshes += 1
		if inst.material_overlay:
			materials[inst.material_overlay] = true
		for surface in inst.mesh.get_surface_count():
			surfaces += 1
			var mat := inst.get_active_material(surface)
			if mat:
				materials[mat] = true
			var arrays := inst.mesh.surface_get_arrays(surface)
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var size: int = indices.size() if indices != null and indices.size() else arrays[Mesh.ARRAY_VERTEX].size()
			var type := Mesh.PRIMITIVE_TRIANGLES
			if inst.mesh is ArrayMesh:
				type = (inst.mesh as ArrayMesh).surface_get_primitive_type(surface)
			if type == Mesh.PRIMITIVE_TRIANGLE_STRIP:
				triangles += copies * maxi(0, size - 2)
			elif type == Mesh.PRIMITIVE_TRIANGLES:
				triangles += copies * int(size / 3.0)
		if inst != child:
			inst.free()
	var result := {"tri": triangles, "mat": materials.size(), "surfaces": surfaces,
		"meshes": meshes, "bones": joints, "clips": anims, "motion": model.get_meta("reload", "")}
	model.free()
	return result


func _collect() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "items_input.json"))
	var settings: Dictionary = GLSettings.values
	settings["greybox_guns"] = false
	settings["greybox_arms"] = false
	var out := {}
	for id: String in cfg["primary"]:
		out[id] = _measure(WeaponModels.build(id))
		out[id]["glb"] = WeaponGLB.glb_path(id) if WeaponGLB.wants(id) else ""
		out[cfg["primary"][id]] = _measure(WeaponModels.build(id, true))
	for id: String in cfg["extra"]:
		if id != "coal_shovel":
			out[id] = _measure(WeaponModels.build(id))
	out["coal_shovel"] = _measure(RemoteBody.build_shovel({"wood": StandardMaterial3D.new(), "metal": StandardMaterial3D.new()}))
	out["gramophone_world"] = _measure(WonderLook.gramophone_visual())
	var grenade := Grenade.new()
	add_child(grenade)
	out["frag_world"] = _measure(grenade)
	for kind: StringName in [&"rocket", &"bolt"]:
		var effect := Projectile.new()
		effect.kind = kind
		add_child(effect)
		out["projectile_" + String(kind)] = _measure(effect)
	var jet := JetMissiles.new()
	jet._build_draw()
	var instance := MeshInstance3D.new()
	instance.mesh = jet._bodies.multimesh.mesh
	out["jet_body"] = _measure(instance)
	jet.free()
	var emplacement := FlakEmplacementModel.new()
	emplacement.setup(FlakLine.cfg(), 1)
	add_child(emplacement)
	out["flak_world"] = _measure(emplacement)
	for id: String in cfg["wall"]:
		var board := WallBuy.new()
		board.weapon_id = id
		board.build_greybox()
		out["wall_" + id] = _measure(board)
	var clock := Wristwatch.new()
	clock.build(GLData.table("gunfeel").get("watch", {}))
	out["watch"] = _measure(clock)
	for id: String in cfg["arms"]:
		var arms := Node3D.new()
		for left in [false, true]:
			var hand := Arms.hand(id, left, 0.019, "open" if left else "trigger")
			for mesh: Mesh in [hand, Arms.sleeve(id), Arms.sleeve(id), Arms.forearm(id)]:
				var inst := MeshInstance3D.new()
				inst.mesh = mesh
				arms.add_child(inst)
		out["arms_" + id] = _measure(arms)
	var file := FileAccess.open(DIR + "items_result.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	print("Item audit measured %d runtime assemblies" % out.size())
	get_tree().quit()
