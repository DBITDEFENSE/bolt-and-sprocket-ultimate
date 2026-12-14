extends Node
## Runtime inventory for tools/audit/world_report.py. Only run in a separate QA process.

const FACING := preload("res://gravelight/tools_src/interactable_facing.gd")
const RUNNER := preload("res://tools/tests/test_interactable_facing.gd")
const OUT := "res://.smoke_logs/world_inventory.json"
var _sizes := {}


func _ready() -> void:
	ProfileSave.path = "user://_qa_world_inventory.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.bot_count = 0
	_run.call_deferred()


func _triangles(mesh: Mesh, surface: int) -> int:
	var key := "%s/%s" % [mesh.get_instance_id(), surface]
	if not _sizes.has(key):
		var arrays := mesh.surface_get_arrays(surface)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		if arrays[Mesh.ARRAY_INDEX] != null and arrays[Mesh.ARRAY_INDEX].size():
			count = arrays[Mesh.ARRAY_INDEX].size()
		var kind := Mesh.PRIMITIVE_TRIANGLES
		if mesh is ArrayMesh:
			kind = mesh.surface_get_primitive_type(surface)
		_sizes[key] = int(count / 3.0) if kind == Mesh.PRIMITIVE_TRIANGLES else (
			maxi(0, count - 2) if kind == Mesh.PRIMITIVE_TRIANGLE_STRIP else 0)
	return _sizes[key]


func _measure(node: Node, report: Dictionary, mats: Dictionary, files: Dictionary) -> void:
	if node.scene_file_path.ends_with(".glb"):
		files[node.scene_file_path] = true
	var mesh: Mesh
	var copies := 1
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
		copies = node.multimesh.instance_count
	elif node is Skeleton3D:
		report.bones += node.get_bone_count()
	elif node is AnimationPlayer:
		report.clips.append_array(Array(node.get_animation_list()))
	if mesh:
		if ".glb::" in mesh.resource_path:
			files[mesh.resource_path.get_slice("::", 0)] = true
		for i in mesh.get_surface_count():
			report.tris += copies * _triangles(mesh, i)
			report.surfaces += 1
			var mat: Material = node.material_override
			if node is MeshInstance3D:
				mat = node.get_active_material(i)
			elif mat == null:
				mat = mesh.surface_get_material(i)
			mats[mat] = true
	for child: Node in node.get_children():
		if not child is Interactable:
			_measure(child, report, mats, files)


func _entry(map: MapRoot, n: Node3D) -> Dictionary:
	var path := str(map.get_path_to(n))
	var s: Script = n.get_script()
	var src := s.resource_path
	if src.is_empty():
		if n is Horse.HorseTack:
			src = "res://gravelight/world/horse/horse.gd"
		var parent := n.get_parent()
		while src.is_empty() and parent != null and parent != map:
			var p: Script = parent.get_script()
			if p and not p.resource_path.is_empty():
				src = p.resource_path
				break
			parent = parent.get_parent()
	var wt := n.global_transform
	var entry := {"path": path, "pos": [wt.origin.x, wt.origin.y, wt.origin.z],
		"yaw": rad_to_deg(wt.basis.get_euler().y), "script": src, "id": "",
		"tris": 0, "surfaces": 0, "bones": 0, "clips": []}
	for prop: String in ["perk_id","weapon_id","spot_id","intel_id","quest_id","part_id","door_id","trap_id"]:
		if prop in n and not str(n.get(prop)).is_empty():
			entry.id = str(n.get(prop))
			break
	var mats := {}
	var files := {}
	_measure(n, entry, mats, files)
	entry.materials = mats.size()
	entry.files = files.keys()
	return entry


func _run() -> void:
	var dynamic_only := "--dynamic" in OS.get_cmdline_user_args()
	var all := {}
	for k: String in RUNNER.MAPS:
		if not k.begins_with("map"):
			continue
		print("[world] measuring ", k)
		var scene := load(RUNNER.MAPS[k]) as PackedScene
		var map := scene.instantiate() as MapRoot
		var results := {"scene": RUNNER.MAPS[k], "title": RUNNER.TITLES[k], "items": [], "facing": {}}
		for row: Dictionary in FACING.survey(map,k):
			var label := str(row.name)
			results.facing[label] = [row.verdict, row.suggested_yaw, row.reachable,
					RUNNER.KNOWN.get(k + "/" + label, ""), row.path]
		PerkLayout.forced_seed = 1944
		map.auto_rounds = false
		get_tree().root.add_child(map)
		if not Campaign.active:
			ExfilPoint.spawn(map)
		await get_tree().process_frame
		await get_tree().process_frame
		if k == "map00":
			_supplement(map)
			if dynamic_only:
				map.queue_free()
				await get_tree().process_frame
				get_tree().quit()
				return
		for node: Node in map.find_children("*", "Node3D", true, false):
			if (node is Interactable or node is PerkSpot) and not node.is_queued_for_deletion():
				results.items.append(_entry(map, node))
		all[k] = results
		print("[world] ", k, " instances ", results.items.size())
		var out := FileAccess.open(OUT, FileAccess.WRITE)
		out.store_string(JSON.stringify(all))
		out.close()
		map.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		_sizes.clear()
	get_tree().quit()


## Apply the same Fernflug tests to the mine once its runtime nav geometry exists.
func _supplement(map: MapRoot) -> void:
	var geo := FACING.index_geometry(map)
	var rows := {}
	for n: Node in map.find_children("*", "Node3D", true, false):
		if not n is Interactable:
			continue
		var path := str(map.get_path_to(n))
		if not path.begins_with("TheDeep/") and not path.begins_with("WallBuys/") and n.global_position.y > -8.0:
			continue
		var rule := FACING.rule_for(n)
		rule.isize = n.interact_size
		rule.ioff = n.interact_offset
		var row := FACING.check_one(geo, {"name": str(n.name), "path": path, "xf": n.global_transform, "rule": rule})
		rows[path] = [row.verdict, row.suggested_yaw, row.reachable, row.kind]
	var pickup := {
		"pauls_last_round": PaulsLastRound.new(), "squad_pouch": SquadPouch.new(),
		"watch_room": WatchRoom.WatchRoomBook.new(), "boat_key": BoatKey.new(),
		"trial_offer": TrialOffer.new(), "slender_encounter": SlenderEncounter.SlenderFuseBox.new(),
		"totenvogel_gondola": TotenvogelGondola.GondolaHatch.new(),
		"totenvogel_station": TotenvogelStation.new(), "totenvogel_light": TotenvogelStation.new(),
	}
	pickup.totenvogel_light.kind = &"searchlight"
	var person := ExtraPerson.new()
	for kind: String in ["bandages", "valve", "coal", "signal", "ledger", "lamp"]:
		var item := ExtraPerson.FavourItem.new()
		item.person = person
		pickup["favour_" + kind] = item
	var models := {}
	for key: String in pickup:
		var node: Interactable = pickup[key]
		person.cfg = {"favour": {"item": key.trim_prefix("favour_")}}
		node.build_greybox()
		var entry := {"tris": 0, "surfaces": 0, "bones": 0, "clips": []}
		var mats := {}
		_measure(node, entry, mats, {})
		entry.materials = mats.size()
		models[key] = entry
		node.free()
	person.free()
	var file := FileAccess.open("res://.smoke_logs/world_supplement.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"facing": rows, "models": models}))
	file.close()
	print("[world] runtime mine and wall-buy checks ", rows.size(), ", triggered models ", models.size())
