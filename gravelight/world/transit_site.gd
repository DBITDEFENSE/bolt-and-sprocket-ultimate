extends RefCounted
## Stable primitive collisions for the station and shaft assemblies. Only floor
## furniture is cut from the walk mesh. Overhead beams never block a route.
const DATA := "res://data/gravelight/station_square.json"
const GROUP := &"transit_footprints"

static func solid(parent: Node3D, centre: Vector3, size: Vector3, blocks_navigation: bool = true, aprons := Vector2.ZERO) -> void:
	var body := parent.get_node_or_null("Structure") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Structure"
		parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)
	if blocks_navigation:
		shape.add_to_group(GROUP)
		shape.set_meta("aprons",aprons)


static func finish(root: MapRoot) -> void:
	var obstacles := root.get_tree().get_nodes_in_group(GROUP)
	if obstacles.is_empty():
		return
	var settings := GLData.load_json(DATA)
	var margin := float(settings.nav_margin_m)
	var regions := root.get_children()
	if root.one_front:
		regions.append_array(root.valley.get_node("Navigation").get_children())
	for region in regions:
		if not region is NavigationRegion3D or region.navigation_mesh == null:
			continue
		var mesh: NavigationMesh = region.navigation_mesh
		var verts := mesh.get_vertices()
		if verts.is_empty():
			continue
		var bounds := AABB(verts[0],Vector3.ZERO)
		for v in verts:
			bounds = bounds.expand(v)
		var polys := []
		var changed := false
		for shape: CollisionShape3D in obstacles:
			if not root.is_ancestor_of(shape):
				continue
			var xf: Transform3D = region.global_transform.affine_inverse() * shape.global_transform
			var half := (shape.shape as BoxShape3D).size * 0.5
			# One continuous footprint for attached furniture. Avoid tiny
			# fragments between the counter and the edge of the baked yard.
			var pads: Vector2 = shape.get_meta("aprons")
			xf = xf.translated_local(Vector3(0,0,(pads.y-pads.x)*0.5))
			half.z += (pads.x+pads.y)*0.5
			var area := xf * AABB(-half,2.0*half)
			if not bounds.intersects(area.grow(margin)):
				continue
			if polys.is_empty():
				for i in mesh.get_polygon_count():
					polys.append(mesh.get_polygon(i))
			var footprint := PackedVector2Array()
			for sign_xz: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
				var pt := xf * Vector3(sign_xz.x*(half.x+margin),0,sign_xz.y*(half.z+margin))
				footprint.append(Vector2(pt.x,pt.z))
			var cut := FlakLine.cut_polys(verts,polys,footprint,area.position.y,settings.floor_band_m)
			if cut.cut > 0:
				verts = cut.verts
				polys = cut.polys
				changed = true
		if changed:
			# Match-local copy. Never alter the classic baked resource.
			var edited := mesh.duplicate() as NavigationMesh
			edited.clear_polygons()
			edited.set_vertices(verts)
			for poly in polys:
				edited.add_polygon(poly)
			region.navigation_mesh = edited
