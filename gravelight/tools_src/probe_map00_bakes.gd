extends SceneTree
## T-391 follow-up 2: Map 0's two navmeshes side by side. "Navigation" is baked with the cellar breach shut;
## "NavigationBreachOpen" is the same map baked with it open, swapped in when both cellars are open (CellarBreach,
## sealed_passage.gd). The second was baked after every bake-only piece had been freed, so it also lacked the edge
## carve: the land beyond the fence was navmesh. This tool reads a saved scene and prints what the two meshes share
## and where they differ, with no game running (two navigation maps of its own, each with one of the two meshes and
## the airfield's region and the map's navigation links).
## Usage: godot --headless --path . --script res://gravelight/tools_src/probe_map00_bakes.gd [-- --scene=<res path>]
## Prints, each line starting "[bakes]":
##   - each mesh's fingerprint (test_map00_art's), polygon count and area;
##   - the polygons only one of the two has: count, area, bounds, and the area by place (beyond the grounds' edge,
##     upstairs, the cellars, the rest);
##   - a path from every edge spawn (the spawn pockets) to the taproom on both: found or not, and how many of the
##     second mesh's path points lie off the first mesh;
##   - the breach: the path between its two sides on both;
##   - the yard to the airfield ammo box on both.
## Exit 0 always: it measures, the reader judges (docs/u29/t391_review_fixes.md, "Follow-up 2").

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const EDGE_LO: Vector2 = Vector2(-20.4, -30.4)   # gen_map00 OUT_MIN / OUT_MAX, the edge wall's outer face
const EDGE_HI: Vector2 = Vector2(60.4, 64.4)
const TAPROOM: Vector3 = Vector3(12.0, 0.0, 8.0)
const BREACH_A: Vector3 = Vector3(22.4, -3.2, 19.0)    # smoke_map00's two points either side of the breach
const BREACH_B: Vector3 = Vector3(25.6, -3.2, 20.25)
const YARD: Vector3 = Vector3(13.4, 0.0, 15.1)         # where probe_shop_floors' bot stands
const AIRFIELD_BOX: Vector3 = Vector3(-75.0, 0.5, 12.8)

var _frames: int = 0
var _map: Node
var _maps: Dictionary = {}     # region name -> navigation map RID
var _spawns: Array[Vector3] = []


func _initialize() -> void:
	var path: String = MAP
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			path = a.substr(8)
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		print("[bakes] cannot load %s" % path)
		quit(1)
		return
	_map = ps.instantiate()
	print("[bakes] scene %s" % path)
	var air: NavigationRegion3D = _map.get_node_or_null("NavigationAirfield") as NavigationRegion3D
	for rn: String in ["Navigation", "NavigationBreachOpen"]:
		var r: NavigationRegion3D = _map.get_node_or_null(rn) as NavigationRegion3D
		var m: RID = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(m, r.navigation_mesh.cell_size)
		NavigationServer3D.map_set_cell_height(m, r.navigation_mesh.cell_height)
		NavigationServer3D.map_set_active(m, true)
		for reg: NavigationRegion3D in [r, air]:
			var rid: RID = NavigationServer3D.region_create()
			NavigationServer3D.region_set_map(rid, m)
			NavigationServer3D.region_set_transform(rid, _xform(reg))
			NavigationServer3D.region_set_navigation_mesh(rid, reg.navigation_mesh)
		for ln: Node in _map.find_children("*", "NavigationLink3D", true, false):
			var lk: NavigationLink3D = ln as NavigationLink3D
			var lt: Transform3D = _xform(lk)
			var lid: RID = NavigationServer3D.link_create()
			NavigationServer3D.link_set_map(lid, m)
			NavigationServer3D.link_set_bidirectional(lid, lk.bidirectional)
			NavigationServer3D.link_set_start_position(lid, lt * lk.start_position)
			NavigationServer3D.link_set_end_position(lid, lt * lk.end_position)
		_maps[rn] = m
	for n: Node in _map.find_children("Spawn_*", "Marker3D", true, false):
		if StringName(n.get("kind")) == &"edge":
			_spawns.append(_xform(n as Node3D).origin)


## The node's transform in the scene (the scene is not in the tree).
func _xform(n: Node3D) -> Transform3D:
	var t: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 4:
		return false
	# The server builds a new map over some frames (how many depends on the machine's load): wait until both
	# answer near the taproom and on the airfield, 600 frames at most. A map asked too early finds no path at all.
	var ready: bool = true
	for m0: RID in _maps.values():
		if NavigationServer3D.map_get_closest_point(m0, TAPROOM).distance_to(TAPROOM) > 2.0 \
				or NavigationServer3D.map_get_closest_point(m0, AIRFIELD_BOX).distance_to(AIRFIELD_BOX) > 2.0:
			ready = false
	if not ready and _frames < 600:
		return false
	if not ready:
		print("[bakes] the navigation maps were not built after %d frames: the paths below are not to be trusted" % _frames)
	for m: RID in _maps.values():
		NavigationServer3D.map_force_update(m)
	_meshes()
	_paths()
	_map.free()
	return true


static func fingerprint(nm: NavigationMesh) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	ctx.update(var_to_bytes(nm.get_vertices()))
	for i: int in nm.get_polygon_count():
		ctx.update(var_to_bytes(nm.get_polygon(i)))
	return ctx.finish().hex_encode()


## A mesh's polygons as {key of its rounded corners: [area, centroid]}.
static func polys(nm: NavigationMesh, t: Transform3D) -> Dictionary:
	var out: Dictionary = {}
	var vs: PackedVector3Array = nm.get_vertices()
	for i: int in nm.get_polygon_count():
		var ix: PackedInt32Array = nm.get_polygon(i)
		var pts: Array[Vector3] = []
		var keys: PackedStringArray = []
		var c: Vector3 = Vector3.ZERO
		for j: int in ix:
			var v: Vector3 = t * vs[j]
			pts.append(v)
			c += v
			keys.append("%.2f,%.2f,%.2f" % [v.x, v.y, v.z])
		keys.sort()
		var area: float = 0.0
		for k: int in range(1, pts.size() - 1):
			area += (pts[k] - pts[0]).cross(pts[k + 1] - pts[0]).length() * 0.5
		out["|".join(keys)] = [area, c / float(maxi(1, pts.size()))]
	return out


static func place(c: Vector3) -> String:
	if c.y < -1.0:
		return "the cellars"
	if c.y > 2.0:
		return "upstairs (hayloft, guest floor, attic, tower)"
	if c.x < EDGE_LO.x or c.x > EDGE_HI.x or c.z < EDGE_LO.y or c.z > EDGE_HI.y:
		return "beyond the grounds' edge"
	return "the ground floor inside the edge"


func _meshes() -> void:
	var sets: Dictionary = {}
	for rn: String in ["Navigation", "NavigationBreachOpen", "NavigationAirfield"]:
		var r: NavigationRegion3D = _map.get_node_or_null(rn) as NavigationRegion3D
		var ps: Dictionary = polys(r.navigation_mesh, _xform(r))
		sets[rn] = ps
		var area: float = 0.0
		var by: Dictionary = {}
		for k: String in ps.keys():
			area += float((ps[k] as Array)[0])
			var pl: String = place((ps[k] as Array)[1])
			by[pl] = float(by.get(pl, 0.0)) + float((ps[k] as Array)[0])
		print("[bakes] %s: fingerprint %s, %d polygons, %.1f m2 %s" % [rn, fingerprint(r.navigation_mesh), r.navigation_mesh.get_polygon_count(), area, _areas(by)])
	for pair: Array in [["NavigationBreachOpen", "Navigation"], ["Navigation", "NavigationBreachOpen"]]:
		var a: Dictionary = sets[pair[0]]
		var b: Dictionary = sets[pair[1]]
		var n: int = 0
		var area2: float = 0.0
		var lo: Vector3 = Vector3.INF
		var hi: Vector3 = -Vector3.INF
		var by2: Dictionary = {}
		for k2: String in a.keys():
			if b.has(k2):
				continue
			n += 1
			var ar: float = float((a[k2] as Array)[0])
			var c: Vector3 = (a[k2] as Array)[1]
			area2 += ar
			lo = lo.min(c)
			hi = hi.max(c)
			by2[place(c)] = float(by2.get(place(c), 0.0)) + ar
		print("[bakes] polygons %s has and %s has not: %d, %.1f m2%s %s" % [pair[0], pair[1], n, area2,
			"" if n == 0 else ", their centres from %s to %s" % [str(lo.snapped(Vector3(0.1, 0.1, 0.1))), str(hi.snapped(Vector3(0.1, 0.1, 0.1)))], _areas(by2)])


func _areas(by: Dictionary) -> String:
	var parts: PackedStringArray = []
	var ks: Array = by.keys()
	ks.sort()
	for k: Variant in ks:
		parts.append("%s %.1f" % [str(k), float(by[k])])
	return "(" + "; ".join(parts) + ")" if not parts.is_empty() else ""


static func path_len(p: PackedVector3Array) -> float:
	var d: float = 0.0
	for i: int in range(1, p.size()):
		d += p[i - 1].distance_to(p[i])
	return d


## [found, length, points of the path further than 0.3 m from `other`'s navmesh]
func _query(m: RID, from: Vector3, to: Vector3, other: RID) -> Array:
	var p: PackedVector3Array = NavigationServer3D.map_get_path(m, from, to, true)
	var goal: Vector3 = NavigationServer3D.map_get_closest_point(m, to)
	var found: bool = not p.is_empty() and p[p.size() - 1].distance_to(goal) < 0.5 and goal.distance_to(to) < 2.0
	var off: int = 0
	for q: Vector3 in p:
		if NavigationServer3D.map_get_closest_point(other, q).distance_to(q) > 0.3:
			off += 1
	return [found, path_len(p), off]


func _paths() -> void:
	var shut: RID = _maps["Navigation"]
	var open: RID = _maps["NavigationBreachOpen"]
	var found: Array[int] = [0, 0]
	var off_paths: int = 0
	var longest: float = 0.0
	var differ: PackedStringArray = []
	for s: Vector3 in _spawns:
		var a: Array = _query(shut, s, TAPROOM, open)
		var b: Array = _query(open, s, TAPROOM, shut)
		found[0] += 1 if bool(a[0]) else 0
		found[1] += 1 if bool(b[0]) else 0
		off_paths += 1 if int(b[2]) > 0 else 0
		longest = maxf(longest, absf(float(a[1]) - float(b[1])))
		if not bool(a[0]) or not bool(b[0]) or int(b[2]) > 0 or absf(float(a[1]) - float(b[1])) > 0.5:
			differ.append("%s: breach shut %s %.1f m, breach open %s %.1f m, %d points off the first mesh" % [str(s.snapped(Vector3(0.1, 0.1, 0.1))),
				"found" if bool(a[0]) else "NOT FOUND", float(a[1]), "found" if bool(b[0]) else "NOT FOUND", float(b[1]), int(b[2])])
	print("[bakes] edge spawns to the taproom %s: %d spawns; path found on the first mesh for %d, on the breach-open mesh for %d; breach-open paths with a point off the first mesh: %d; largest difference in length %.1f m" % [
		str(TAPROOM), _spawns.size(), found[0], found[1], off_paths, longest])
	for d: String in differ:
		print("[bakes]   differs: %s" % d)
	var ba: Array = _query(shut, BREACH_A, BREACH_B, open)
	var bb: Array = _query(open, BREACH_A, BREACH_B, shut)
	print("[bakes] the breach, %s to %s (%.1f m apart): breach shut %s %.1f m; breach open %s %.1f m" % [str(BREACH_A), str(BREACH_B), BREACH_A.distance_to(BREACH_B),
		"found" if bool(ba[0]) else "NOT FOUND", float(ba[1]), "found" if bool(bb[0]) else "NOT FOUND", float(bb[1])])
	var ya: Array = _query(shut, YARD, AIRFIELD_BOX, open)
	var yb: Array = _query(open, YARD, AIRFIELD_BOX, shut)
	print("[bakes] the yard %s to the airfield ammo box %s: breach shut %s %.1f m; breach open %s %.1f m, %d of its points off the first mesh" % [str(YARD), str(AIRFIELD_BOX),
		"found" if bool(ya[0]) else "NOT FOUND", float(ya[1]), "found" if bool(yb[0]) else "NOT FOUND", float(yb[1]), int(yb[2])])
