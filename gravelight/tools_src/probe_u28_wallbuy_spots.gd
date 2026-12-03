extends Node
## T-384 dev probe: free wall spots for a new wall-buy on a map, the generators' T-227 rule checked on the built scene
## (headless, no render). From every navmesh polygon's centre, rays at chalk height find the walls round it; a spot is
## kept when the wall stands flat and solid behind the whole board (1.3 x 0.6 m), nothing solid comes into the 1.8 x
## 1.2 m window in front of it out to 1 m (physics rays) and no small drawn mesh stands in it, and it keeps clear of
## every interactable (doors, windows, machines, buys: 2.4 m), every zombie window, perk spot and ladder, and of the
## Crucible by 8 m (its room is another worker's this update). Prints the spots per zone; `--check=x,y,z,yaw` audits
## one spot and prints PROBE_CHECK.
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_u28_wallbuy_spots.tscn -- --map=res://...tscn [--zones=A,B] [--check=x,y,z,yaw;...]

const CHALK_Y: float = 1.5
const RAY_LEN: float = 2.6
const CLEAR_INTERACT: float = 2.4
const CLEAR_CRUCIBLE: float = 8.0

var _map: Node3D = null
var _meshes: Array = []   # [AABB, name]
var _avoid: Array = []    # [pos, radius, what]


func _ready() -> void:
	ProfileSave.path = "user://_qa_u28_wallbuy_probe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arg(k: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.trim_prefix("--%s=" % k)
	return ""


func _run() -> void:
	var path: String = _arg("map")
	_map = (load(path) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(30)
	RoundManager.stop()
	_collect()
	var checks: String = _arg("check")
	if checks != "":
		for c: String in checks.split(";", false):
			var f: PackedFloat64Array = c.split_floats(",")
			var r: Dictionary = audit(Vector3(f[0], f[1], f[2]), float(f[3]))
			print("PROBE_CHECK %s yaw %.0f zone %s: %s" % [str(Vector3(f[0], f[1], f[2])), f[3], str(ZoneVolume.zone_at(get_tree(), Vector3(f[0], f[1] - CHALK_Y, f[2]))), str(r)])
		get_tree().quit(0)
		return
	var zones: PackedStringArray = _arg("zones").split(",", false)
	var found: Dictionary = {}   # zone -> Array of [pos, yaw]
	for q: Vector3 in _samples():
		var z: String = str(ZoneVolume.zone_at(get_tree(), q))
		if not zones.is_empty() and not zones.has(z):
			continue
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0
			var dir: Vector3 = Vector3(sin(a), 0, cos(a))
			var from: Vector3 = q + Vector3.UP * CHALK_Y
			var hit: Dictionary = _ray(from, from + dir * RAY_LEN)
			if hit.is_empty():
				continue
			var n: Vector3 = hit["normal"]
			if absf(n.y) > 0.15:
				continue
			n = Vector3(n.x, 0, n.z).normalized()
			var yaw: float = rad_to_deg(atan2(-n.x, -n.z))
			yaw = snappedf(yaw, 90.0) if absf(yaw - snappedf(yaw, 90.0)) < 4.0 else yaw
			var pos: Vector3 = (hit["position"] as Vector3) + n * 0.04
			var dup: bool = false
			for e: Array in found.get(z, []):
				if (e[0] as Vector3).distance_to(pos) < 1.6:
					dup = true
					break
			if dup:
				continue
			var r: Dictionary = audit(pos, yaw)
			if bool(r["ok"]):
				if not found.has(z):
					found[z] = []
				(found[z] as Array).append([pos, yaw])
	for z: String in found.keys():
		var rows: Array = found[z]
		print("PROBE_ZONE %s: %d spots" % [z, rows.size()])
		for e: Array in rows.slice(0, 14):
			print("PROBE_SPOT %s %s yaw %.0f" % [z, str((e[0] as Vector3).snapped(Vector3.ONE * 0.01)), float(e[1])])
	get_tree().quit(0)


func _collect() -> void:
	for n: Node in _map.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or _under_actor(mi):
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.x > 4.0 or ab.size.z > 4.0 or ab.size.y > 4.0:
			continue   # the batches and the shells: their boxes cover rooms (the physics rays stand in for them)
		_meshes.append([ab, str(mi.name)])
	for n: Node in get_tree().get_nodes_in_group(&"interactables"):
		if n is Node3D and _map.is_ancestor_of(n):
			_avoid.append([(n as Node3D).global_position, CLEAR_INTERACT, str(n.name)])
	for g: StringName in [&"zombie_spawns", &"perk_spots", &"ladders", &"ammo_boxes", &"workbenches"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if n is Node3D and _map.is_ancestor_of(n):
				_avoid.append([(n as Node3D).global_position, CLEAR_INTERACT, "%s:%s" % [g, n.name]])
	for n: Node in get_tree().get_nodes_in_group(&"crucible"):
		if n is Node3D:
			_avoid.append([(n as Node3D).global_position, CLEAR_CRUCIBLE, "crucible"])


func _under_actor(n: Node) -> bool:
	var p: Node = n
	while p != null and p != _map:
		if p is Player or p is Zombie or p is WallBuy or p is Interactable:
			return true
		p = p.get_parent()
	return false


func _samples() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: Node in _map.find_children("*", "NavigationRegion3D", true, false):
		var reg: NavigationRegion3D = n as NavigationRegion3D
		var nm: NavigationMesh = reg.navigation_mesh
		if nm == null:
			continue
		var v: PackedVector3Array = nm.get_vertices()
		for i: int in nm.get_polygon_count():
			var poly: PackedInt32Array = nm.get_polygon(i)
			var c: Vector3 = Vector3.ZERO
			for k: int in poly:
				c += v[k]
			out.append(reg.global_transform * (c / float(poly.size())))
	return out


func _ray(a: Vector3, b: Vector3, mask: int = 1) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, mask)
	q.collide_with_areas = false
	return _map.get_world_3d().direct_space_state.intersect_ray(q)


## The T-227 rule on the built map: {"ok", "why"}.
func audit(pos: Vector3, yaw: float) -> Dictionary:
	var basis: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var out: Vector3 = basis * Vector3(0, 0, -1)
	var side: Vector3 = basis * Vector3(1, 0, 0)
	# the wall flat and solid behind the whole board
	for sx: float in [-0.65, 0.0, 0.65]:
		for sy: float in [-0.3, 0.3]:
			var p: Vector3 = pos + side * sx + Vector3.UP * sy
			var h: Dictionary = _ray(p + out * 0.3, p - out * 0.3, 0xFFFFFFFF)
			if h.is_empty() or (h["position"] as Vector3).distance_to(p) > 0.09:
				return {"ok": false, "why": "wall not flat behind (%.2f, %.2f)" % [sx, sy]}
	# nothing solid in the window in front (rays out from the wall)
	for sx2: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		for sy2: float in [-0.6, 0.0, 0.6]:
			var p2: Vector3 = pos + side * sx2 + Vector3.UP * sy2 + out * 0.05
			var h2: Dictionary = _ray(p2, p2 + out * 0.95, 0xFFFFFFFF)
			if not h2.is_empty():
				return {"ok": false, "why": "solid in front: %s" % str((h2["collider"] as Node).name)}
	var c1: Vector3 = pos + out * 0.03 - side * 0.9 + Vector3(0, -0.6, 0)
	var c2: Vector3 = pos + out * 1.0 + side * 0.9 + Vector3(0, 0.6, 0)
	var win: AABB = AABB(c1.min(c2), (c2 - c1).abs())
	for m: Array in _meshes:
		var ab: AABB = m[0]
		if ab.intersects(win) and ab.intersection(win).get_volume() > 0.0005:
			return {"ok": false, "why": "drawn in front: %s" % str(m[1])}
	var floor_p: Vector3 = pos - Vector3.UP * CHALK_Y
	for a: Array in _avoid:
		if (a[0] as Vector3).distance_to(floor_p) < float(a[1]) and absf((a[0] as Vector3).y - floor_p.y) < 2.5:
			return {"ok": false, "why": "near %s" % str(a[2])}
	# someone can stand in front of it (the navmesh within 0.7 m of a point 0.8 m out)
	var nav: RID = _map.get_world_3d().navigation_map
	var stand: Vector3 = floor_p + out * 0.8
	var np: Vector3 = NavigationServer3D.map_get_closest_point(nav, stand)
	if np.distance_to(stand) > 0.7:
		return {"ok": false, "why": "no floor in front"}
	return {"ok": true, "why": ""}
