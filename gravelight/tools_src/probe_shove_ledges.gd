extends Node
## T-355: probes candidate shove gaps on a map headless: the named rail colliders, the floor on the near side, what
## lies below the far side (a ray down), and the navmesh near the spot. Usage:
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_shove_ledges.tscn -- --map=map02

var _map: Node3D


func _ready() -> void:
	var which: String = "map02"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			which = a.substr(6)
	var paths: Dictionary = {"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn", "map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn"}
	ProfileSave.path = "user://_qa_profile_probe.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.bot_count = 0
	_map = (load(paths[which]) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred(which)


func _run(which: String) -> void:
	for i: int in 30:
		await get_tree().physics_frame
	var rows: Array = GLData.load_json("res://data/gravelight/%s.json" % which).get("shove_ledges", [])
	var extra: Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rail="):
			extra.append(a.substr(7))
	for n: String in extra:
		var b: Node3D = _map.find_child(n, true, false) as Node3D
		print("[probe] rail %s: %s" % [n, "MISSING" if b == null else str(b.global_position) + " " + str(_box_size(b))])
	var space: PhysicsDirectSpaceState3D = _map.get_world_3d().direct_space_state
	for o: Variant in rows:
		var r: Dictionary = o
		var a2: Vector2 = Vector2(float(r["a"][0]), float(r["a"][1]))
		var b2: Vector2 = Vector2(float(r["b"][0]), float(r["b"][1]))
		var nrm: Vector2 = Vector2(float(r["normal"][0]), float(r["normal"][1])).normalized()
		var y: float = float(r["y"])
		for rn: Variant in r.get("rails", []):
			var rb: Node3D = _map.find_child(str(rn), true, false) as Node3D
			print("[probe] %s rail %s: %s" % [r["name"], rn, "MISSING" if rb == null else str(rb.global_position) + " size " + str(_box_size(rb))])
		for k: float in [0.15, 0.5, 0.85]:
			var m: Vector2 = a2.lerp(b2, k)
			var near: Vector3 = Vector3(m.x - nrm.x * 1.2, y + 2.0, m.y - nrm.y * 1.2)
			var far: Vector3 = Vector3(m.x + nrm.x * 1.6, y + 2.0, m.y + nrm.y * 1.6)
			var hn: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(near, near + Vector3.DOWN * 60.0, 1))
			var hf: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(far, far + Vector3.DOWN * 300.0, 1))
			var nav: Vector3 = NavigationServer3D.map_get_closest_point(_map.get_world_3d().navigation_map, Vector3(near.x, y, near.z))
			print("[probe] %s k=%.2f near floor %s | far below %s | nav %s (%.2f m)" % [r["name"], k,
				"none" if hn.is_empty() else "%.2f %s" % [(hn["position"] as Vector3).y, (hn["collider"] as Node).name],
				"none" if hf.is_empty() else "%.2f %s" % [(hf["position"] as Vector3).y, (hf["collider"] as Node).name],
				str(nav), nav.distance_to(Vector3(near.x, y, near.z))])
	print("RESULT probe_shove_ledges done")
	get_tree().quit(0)


func _box_size(n: Node) -> Vector3:
	for c: Node in n.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO
