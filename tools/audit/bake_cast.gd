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
	var folder := ROOT + "geometry/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for id: String in names:
		var row: Dictionary = CAST._read(id)
		if row.is_empty() or row.lods.size() < 3:
			push_error("Missing LODs on " + id)
			get_tree().quit(1)
			return
		var cache := Resource.new()
		cache.set_meta("vertices", row.arrays)
		cache.set_meta("lods", row.lods)
		var err := ResourceSaver.save(cache, folder + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			get_tree().quit(1)
			return
	print("Prepared ", names.size(), " sets of skinned geometry.")
	get_tree().quit(0)
