extends RefCounted
## Harvest actual dimensions before Props.bake merges the art by material.
## One static compound per bay on world layer 1 serves movement and weapon rays.
## Navigation receives the same shapes in cell space, including existing solids.

static func collect(cell: Node3D, root: Node3D, shaft := false, direct_only := false) -> Array[AABB]:
	var body := StaticBody3D.new()
	body.name = "MineSolids"
	body.collision_layer = 1
	var obstacles: Array[AABB] = []
	var visual_only := 0
	var existing := 0
	var cells := root.find_children("*", "MeshInstance3D", not direct_only, false)
	var inverse := cell.global_transform.affine_inverse()
	for node: Node in cells:
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		var xf := inverse * part.global_transform
		var local := part.get_aabb()
		var bounds := xf * local
		if part.get_parent() is StaticBody3D:
			existing += 1
			_track(bounds, obstacles)
			continue
		# Catchment floor already has a matching trimesh. Runoff, decals,
		# lamps with their own hit targets and animated dressing stay separate.
		if not part.mesh is PrimitiveMesh or part.mesh is QuadMesh or part.mesh is PlaneMesh or part.has_meta("keep"):
			visual_only += 1
			continue
		var size := local.size * xf.basis.get_scale().abs()
		var thin := size[size.min_axis_index()]
		var longest := size[size.max_axis_index()]
		# Flush board seams, web strands, tiny fasteners, decals and other
		# trim share the backing surface. No raised lips across the walk.
		if thin < 0.045 or longest < 0.14 or (not shaft and (bounds.end.y <= 0.13 or bounds.position.y >= 3.15)):
			visual_only += 1
			continue
		var shape := CollisionShape3D.new()
		if part.mesh is CylinderMesh and absf(size.x - size.z) < 0.01:
			var cylinder := CylinderShape3D.new()
			cylinder.radius = size.x * 0.5
			cylinder.height = size.y
			shape.shape = cylinder
		elif part.mesh is SphereMesh or part.mesh is CylinderMesh:
			# Squashed hexagonal rock columns and irregular ore loads.
			var hull := ConvexPolygonShape3D.new()
			var points := PackedVector3Array()
			for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				points.append((point - local.get_center()) * xf.basis.get_scale())
			hull.points = points
			shape.shape = hull
		else:
			var box := BoxShape3D.new()
			box.size = size
			shape.shape = box
		shape.transform = Transform3D(xf.basis.orthonormalized(), xf * local.get_center())
		body.add_child(shape)
		if not shaft:
			_track(bounds, obstacles)
	cell.add_child(body)
	body.set_meta("audit", {"meshes": cells.size(), "existing": existing, "trim": visual_only, "added": body.get_child_count()})
	return obstacles


static func _track(bounds: AABB, obstacles: Array[AABB]) -> void:
	if bounds.end.y > 0.13 and bounds.position.y < 1.8:
		obstacles.append(bounds)
