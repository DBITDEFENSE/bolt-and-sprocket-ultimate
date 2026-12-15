extends Node
## Match-local cuts. A strike can break a roof and the dressing baked across
## it without deleting an entire 12 m render batch or changing the saved map.
## Collision is authoritative immediately. Only CPU copies of vertex arrays
## go to the worker, and only the main thread touches scene nodes.
const LOOSE := ["Woodpile", "YardCart", "YardTrough", "RoadCart", "HayWagon",
	"HayRick", "Drums", "AfCrates", "RktCrates", "AfH1Crates", "AfH1Drums", "AfH2Drums"]
const HOLDERS := ["StaticBatches", "DressBatches", "Dressing", "HangarRefit", "BrokenRafters"]
const Chart := preload("res://gravelight/world/rocket/strike_chart.gd")
const HALF := Vector2(3.65, 3.15)
var _queue: Array[Array] = []
var _task := -1
var _work: Array[Dictionary] = []
var _targets: Array[MeshInstance3D] = []
var _edges := {}


static func break_surface(root: Node3D, at: Vector3) -> void:
	var cuts: Array[AABB] = []
	var site := Vector2(at.x, at.z)
	var aperture := Rect2(site - HALF, HALF * 2.0)
	for path in ["Navigation/Geometry", "NavigationAirfield/Geometry"]:
		var holder := root.get_node_or_null(path)
		if holder == null:
			continue
		for piece in holder.get_children():
			if not piece is StaticBody3D or piece.collision_layer == 0 or piece.is_in_group(&"inn_shell"):
				continue
			# Both cellar stairs keep their solid roofs. Their skins belong
			# to the inn shell before collapse and BurnScar afterwards.
			if piece.name in [&"HallRoof", &"OCAnnRoof"]:
				continue
			var loose := String(piece.name) in LOOSE
			# Godot auto-names the second slope of a pitched roof.
			var roof := "Roof" in String(piece.name) or (piece.has_meta(&"no_mantle") and absf((piece as Node3D).global_basis.z.y) > 0.05)
			if not loose and not roof:
				continue
			for child in piece.get_children():
				var cs := child as CollisionShape3D
				if cs == null or cs.disabled or not cs.shape is BoxShape3D:
					continue
				var size: Vector3 = cs.shape.size
				var box := cs.global_transform * AABB(-size * 0.5, size)
				if loose:
					var centre := box.get_center()
					if centre.y >= 0.0 and site.distance_squared_to(Vector2(centre.x, centre.z)) < 32.0:
						cs.disabled = true
						var bounds := box.grow(0.26)
						bounds.position.y = 0.08
						bounds.size.y = maxf(2.25, box.end.y + 0.4)
						cuts.append(bounds)
					continue
				# Classify the original roof only. A second hit may span a
				# narrow strip left by the first as well as its wider neighbour.
				if not cs.has_meta(&"roof_strip") and (box.position.y < 2.3 or size.y > 0.85 or minf(size.x, size.z) < 1.4):
					continue
				if not aperture.intersects(Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))):
					continue
				if split_roof(cs, aperture):
					# Interior items, stairs, lofts, flight and quest objects stay intact.
					var min_y := box.position.y - 0.08
					var cut := AABB(Vector3(aperture.position.x, min_y, aperture.position.y),
						Vector3(aperture.size.x, 40.0, aperture.size.y))
					if not cuts.has(cut):
						cuts.append(cut)
	_thin_dressing(root, site, root is MapRoot and root.map_id == Chart.HOME)
	if cuts.is_empty():
		return
	var damage := root.get_node_or_null("SurfaceDamage")
	if damage == null:
		damage = new()
		damage.name = "SurfaceDamage"
		root.add_child(damage)
	damage._queue.append(cuts)
	damage.set_process(true)


static func _thin_dressing(root: Node3D, site: Vector2, protect_inn: bool) -> void:
	# Foliage and loose library props are rendered in shared MultiMeshes.
	# Remove individual placements only. Never hide an entire mixed batch.
	var library := root.get_node_or_null("LibraryProps") as PropScatter
	if library != null:
		library.retire_where(func(p: Vector3) -> bool:
			# Only the collapse retires these furnishings and their blockers.
			var pos := Vector2(p.x, p.z)
			if protect_inn and Chart.INN.has_point(pos):
				return false
			return p.y >= -0.3 and p.y <= 3.0 and pos.distance_squared_to(site) <= 24.0)
	var holder := root.get_node_or_null("Landscape")
	if holder != null:
		for item: MultiMeshInstance3D in holder.find_children("*", "MultiMeshInstance3D", true, false):
			if not (item.name.begins_with("Bushes") or item.name.begins_with("Rocks")):
				continue
			var mm := item.multimesh
			if mm == null:
				continue
			var xf := item.global_transform
			for i in mm.instance_count:
				var pose := mm.get_instance_transform(i)
				var p := xf * pose.origin
				if p.y < -0.3 or p.y > 3.0 or Vector2(p.x,p.z).distance_squared_to(site) > 24.0:
					continue
				pose.origin.y = -160.0
				mm.set_instance_transform(i, pose)
	var reactive := root.get_node_or_null("Reactive")
	if reactive:
		for obj in reactive.get_children():
			if obj is ShatterSet:
				for i in obj.items.size():
					var p: Vector3 = obj.to_global(obj.items[i][0])
					var pos := Vector2(p.x, p.z)
					if protect_inn and Chart.INN.has_point(pos):
						continue
					if p.y >= 0.0 and site.distance_squared_to(pos) < 25.0:
						obj.retire_item(i)


## Cut a rectangle out of a flat or pitched roof collider. The new strips
## inherit the original rotation and never share a mutable shape with the source.
static func split_roof(cs: CollisionShape3D, aperture: Rect2) -> bool:
	var world := cs.global_transform
	if absf(world.basis.z.z) < 0.25 or absf(world.basis.x.x) < 0.25:
		return false
	var scale_xz := Vector2(world.basis.x.x, world.basis.z.z)
	var centre := Vector2(world.origin.x, world.origin.z)
	var local := Rect2((aperture.position-centre)/scale_xz, aperture.size/scale_xz).abs()
	var size: Vector3 = cs.shape.size
	var full := Rect2(-0.5 * Vector2(size.x,size.z), Vector2(size.x,size.z))
	var hole := full.intersection(local)
	if not hole.has_area():
		return false
	cs.disabled = true
	var strips := [
		Rect2(full.position, Vector2(hole.position.x-full.position.x, full.size.y)),
		Rect2(Vector2(hole.end.x,full.position.y), Vector2(full.end.x-hole.end.x, full.size.y)),
		Rect2(Vector2(hole.position.x,full.position.y), Vector2(hole.size.x, hole.position.y-full.position.y)),
		Rect2(Vector2(hole.position.x,hole.end.y), Vector2(hole.size.x, full.end.y-hole.end.y))]
	for rect: Rect2 in strips:
		if rect.size.x <= 0.01 or rect.size.y <= 0.01:
			continue
		var strip := CollisionShape3D.new()
		strip.set_meta(&"roof_strip", true)
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, size.y, rect.size.y)
		strip.shape = box
		strip.transform = cs.transform.translated_local(Vector3(rect.get_center().x, 0, rect.get_center().y))
		cs.get_parent().add_child(strip)
	return true


func _process(_delta: float) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for i in _targets.size():
			var target := _targets[i]
			if not is_instance_valid(target) or not _work[i].changed:
				continue
			var arrays: Array = _work[i].arrays
			if arrays[Mesh.ARRAY_INDEX].is_empty():
				target.hide()
				continue
			var replacement := ArrayMesh.new()
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			replacement.surface_set_material(0, target.mesh.surface_get_material(0))
			target.mesh = replacement
		if not _edges.is_empty():
			_build_edge()
			_edges.clear()
		_targets.clear()
		_work.clear()
	if _queue.is_empty():
		set_process(false)
		return
	# Queue overlapping impacts serially so each sees the last cut.
	var cuts: Array = _queue.pop_front()
	for path in HOLDERS:
		var holder := get_parent().get_node_or_null(path)
		if holder == null:
			continue
		for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			if not mi.visible or mi.is_in_group(&"inn_shell") or not mi.mesh is ArrayMesh or mi.mesh.get_surface_count() != 1:
				continue
			var relevant: Array[AABB] = []
			var bounds := mi.global_transform * mi.get_aabb()
			for cut: AABB in cuts:
				if cut.intersects(bounds):
					relevant.append(cut)
			if relevant.is_empty() or mi.mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			_targets.append(mi)
			_work.append({"arrays":mi.mesh.surface_get_arrays(0), "xf":mi.global_transform, "cuts":relevant, "changed":false})
	if not _work.is_empty():
		_task = WorkerThreadPool.add_task(cut_batches.bind(_work, _edges), false, "Crossroads roof breach")


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func cut_batches(work: Array[Dictionary], edges: Dictionary) -> void:
	for job in work:
		for bounds: AABB in job.cuts:
			if cut_triangles(job.arrays, job.xf, bounds, edges):
				job.changed = true
				if job.arrays[Mesh.ARRAY_INDEX].is_empty():
					break


static func cut_triangles(arrays: Array, xf: Transform3D, hole: AABB, edges: Dictionary = {}) -> bool:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var world := xf * vertices
	var lo := hole.position
	var hi := hole.end
	var codes := PackedByteArray()
	codes.resize(world.size())
	for i in world.size():
		var v := world[i]
		codes[i] = int(v.x < lo.x) | int(v.x > hi.x) << 1 | int(v.z < lo.z) << 2 | int(v.z > hi.z) << 3 | int(v.y < lo.y) << 4 | int(v.y > hi.y) << 5
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if faces.is_empty():
		faces = PackedInt32Array(range(vertices.size()))
	var output := PackedInt32Array()
	var planes := [Plane(Vector3.LEFT, -lo.x), Plane(Vector3.RIGHT, hi.x),
		Plane(Vector3.FORWARD, -lo.z), Plane(Vector3.BACK, hi.z),
		Plane(Vector3.DOWN, -lo.y), Plane(Vector3.UP, hi.y)]
	var start := 0
	for offset in range(0,faces.size(),3):
		var a := faces[offset]
		var b := faces[offset+1]
		var c := faces[offset+2]
		if codes[a] & codes[b] & codes[c]:
			continue
		if offset > start:
			output.append_array(faces.slice(start,offset))
		start = offset+3
		var mask := codes[a] | codes[b] | codes[c]
		if mask == 0:
			continue
		var tri := PackedVector3Array([world[a],world[b],world[c]])
		var polygon := tri
		for side in 6:
			if not (mask & (1 << side)):
				continue
			var plane: Plane = planes[side]
			var outside := Geometry3D.clip_polygon(polygon, -plane)
			if outside.size() >= 3:
				_append_polygon(arrays, output, outside, tri, a, b, c)
			polygon = Geometry3D.clip_polygon(polygon, plane)
			if polygon.size() < 3:
				break
		if hole.size.y >= 30.0 and polygon.size() >= 3:
			var normal := (tri[2]-tri[0]).cross(tri[1]-tri[0])
			if normal.length_squared() > 0.18 and normal.normalized().y > 0.45:
				_collect_edge(edges, polygon, normal.normalized(), hole)
	if start == 0:
		return false
	output.append_array(faces.slice(start))
	arrays[Mesh.ARRAY_INDEX] = output
	return true


## Sample the actual exposed top skin, including the sloping church roof.
## A steel truss below the snow cannot also leave a floating second edge.
static func _collect_edge(edges: Dictionary, poly: PackedVector3Array, up: Vector3, hole: AABB) -> void:
	var centre := hole.get_center()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i+1) % poly.size()]
		var mid := (a+b)*0.5
		var along_x := absf(absf(mid.z-centre.z)-HALF.y) < 0.002
		if not along_x and absf(absf(mid.x-centre.x)-HALF.x) > 0.002:
			continue
		var start := a.x if along_x else a.z
		var end := b.x if along_x else b.z
		if absf(start-end) < 0.01:
			continue
		var inward := Vector3(0,0,signf(centre.z-mid.z)) if along_x else Vector3(signf(centre.x-mid.x),0,0)
		var side := (0 if along_x else 2) + int(inward.x + inward.z > 0)
		var length := HALF.x if along_x else HALF.y
		var axis := centre.x if along_x else centre.z
		for tick in range(ceili(minf(start,end)*4.0), ceili(maxf(start,end)*4.0)):
			var p := a.lerp(b,(tick*0.25-start)/(end-start))
			var key := Vector2i(side,tick)
			if not edges.has(key) or p.y > edges[key][0].y:
				edges[key] = [p, up, inward, absf(tick*0.25-axis)/length]


func _build_edge() -> void:
	var root := get_parent().get_node_or_null("BrokenRafters")
	if root == null:
		root = Node3D.new()
		root.name = "BrokenRafters"
		get_parent().add_child(root)
	var rim := Node3D.new()
	root.add_child(rim)
	var rng := RandomNumberGenerator.new()
	for edge: Array in _edges.values():
		var p: Vector3 = edge[0]
		var up: Vector3 = edge[1]
		var inward: Vector3 = edge[2]
		var corner: float = edge[3]
		rng.seed = hash(p.snapped(Vector3.ONE * 0.05))
		var along := Vector3(inward.x, -inward.dot(up)/up.y, inward.z).normalized()
		var basis_ := Basis(up.cross(along),up,along)
		var reach := rng.randf_range(0.16,0.68) + pow(corner,4.0)*0.83
		var char_width := rng.randf_range(0.28,0.82)
		var blackened := Props.obox(rim,p,Vector3(0.27,0.11,reach+char_width),"char")
		blackened.basis = basis_.rotated(up,rng.randf_range(-0.09,0.09)) * blackened.basis
		blackened.position += along * (reach-char_width)*0.5
		if rng.randf() < 0.36:
			var torn := Props.obox(rim,p,Vector3(0.14,0.16,reach+0.66),"beam")
			torn.basis = basis_.rotated(basis_.x,rng.randf_range(-0.27,0.6)) * torn.basis
			torn.position += torn.basis.z.normalized() * (reach*0.5) - up * 0.12
	Props.bake(rim)
	for n in rim.get_children():
		if n is MeshInstance3D:
			n.visibility_range_end = 140.0


static func _append_polygon(arrays: Array, output: PackedInt32Array, poly: PackedVector3Array, tri: PackedVector3Array, a: int, b: int, c: int) -> void:
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	for p in poly:
		var w := Geometry3D.get_triangle_barycentric_coords(p,tri[0],tri[1],tri[2])
		for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			if arrays[channel] != null:
				arrays[channel].append(arrays[channel][a]*w.x + arrays[channel][b]*w.y + arrays[channel][c]*w.z)
		if arrays[Mesh.ARRAY_TANGENT] != null:
			for k in 4:
				arrays[Mesh.ARRAY_TANGENT].append(arrays[Mesh.ARRAY_TANGENT][a*4+k])
	for i in range(1,poly.size()-1):
		output.append(first)
		output.append(first+i)
		output.append(first+i+1)
