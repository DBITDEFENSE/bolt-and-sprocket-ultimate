extends RefCounted
## Imported portraits use named inverse binds. Runtime ArrayMesh skinning uses
## ZombieRig order. Decode exactly once per ID and keep the imported LOD errors.
static var _parts: Dictionary = {}
static var _whole: Dictionary = {}


static func parts(id: String) -> Dictionary:
	if not _parts.has(id):
		_parts[id] = _read(id, true)
	return _parts[id]


static func _read(id: String, use_bake: bool = false) -> Dictionary:
	var path := "res://assets/ours/characters/cast/char_%s.glb" % id
	if id == "winder":
		path = "res://assets/ours/characters/winder/char_zombie_winder.glb"
	if not id.is_valid_identifier() or not ResourceLoader.exists(path):
		return {}
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var root := scene.instantiate()
	var result: Dictionary = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.mesh == null:
			continue
		if use_bake:
			# Do not download imported vertex and LOD buffers from a live
			# GPU. The deterministic companion is built in headless Godot.
			var cache_path := "res://assets/ours/characters/cast/geometry/%s.res" % id
			var mat := mi.get_active_material(0) as BaseMaterial3D
			if ResourceLoader.exists(cache_path) and mat != null:
				var cache := load(cache_path) as Resource
				result = {"arrays":cache.get_meta("vertices"), "texture":mat.albedo_texture, "lods":cache.get_meta("lods"), "source_scene":scene}
		else:
			result = _decode(mi)
		break
	root.free()
	if not result.is_empty():
		for key: String in ["normal", "orm"]:
			var sidecar := path.get_basename() + "_" + key + ".png"
			if ResourceLoader.exists(sidecar):
				result[key] = load(sidecar) as Texture2D
	return result


static func _decode(mi: MeshInstance3D) -> Dictionary:
	var lookup := PackedInt32Array()
	for i in mi.skin.get_bind_count():
		var bone := ZombieRig.bone_names().find(String(mi.skin.get_bind_name(i)))
		if bone < 0:
			return {}
		lookup.append(bone)
	var a := mi.mesh.surface_get_arrays(0)
	var mat := mi.get_active_material(0) as BaseMaterial3D
	if mat == null or mat.albedo_texture == null:
		return {}
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var count: int = a[Mesh.ARRAY_VERTEX].size()
	if bones.size() != 4 * count:
		return {}
	for i in bones.size():
		bones[i] = lookup[bones[i]]
	a[Mesh.ARRAY_BONES] = bones
	var colors := PackedColorArray()
	colors.resize(count)
	colors.fill(Color.WHITE)
	a[Mesh.ARRAY_COLOR] = colors
	var levels: Dictionary = {}
	var data := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
	for lod: Dictionary in data.get("lods", []):
		var raw: PackedByteArray = lod.index_data
		var idx := PackedInt32Array()
		if count > 65535:
			idx = raw.to_int32_array()
		else:
			idx.resize(raw.size() >> 1)
			for j in idx.size():
				idx[j] = raw.decode_u16(j * 2)
		levels[float(lod.edge_length)] = idx
	return {"arrays":a, "texture":mat.albedo_texture, "lods":levels}


static func build(id: String) -> ArrayMesh:
	if _whole.has(id):
		return _whole[id]
	var src := parts(id)
	if src.is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.arrays, [], src.lods)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = src.texture
	mat.roughness = 0.79
	if src.has("normal"):
		mat.normal_enabled = true
		mat.normal_texture = src.normal
	if src.has("orm"):
		mat.ao_enabled = true
		mat.ao_texture = src.orm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = 1.0
		mat.roughness_texture = src.orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = src.orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mesh.surface_set_material(0, mat)
	mesh.set_meta("cast_id", id)
	mesh.set_meta("lod_counts", [src.lods.size()])
	_whole[id] = mesh
	return mesh
