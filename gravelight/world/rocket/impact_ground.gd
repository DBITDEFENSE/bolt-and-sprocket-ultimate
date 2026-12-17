extends RefCounted
## A low, broken ring of frozen soil and a scorched centre. Each strip samples
## the surface under it, never the height of the roof that was just removed.
const SEGMENTS := 32
const RADII := [0.01, 1.12, 2.10, 2.68, 3.32, 4.16, 5.57, 6.72]
const HEIGHT := [0.0, 0.023, 0.12, 0.31, 0.16, 0.055, 0.02, 0.0]


static func build(root: MapRoot, site: Vector3, fresh := true) -> Node3D:
	var scar := Node3D.new()
	scar.name = "Impact"
	scar.position = Vector3(site.x, 0, site.z) if root.map_id == &"map00_crossroads" else site
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(site.x,site.z))
	var space := root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var supported := PackedByteArray()
	var start := rng.randf_range(0.0, TAU)
	for i in SEGMENTS:
		var radial := Vector3.RIGHT.rotated(Vector3.UP, start + TAU * i / SEGMENTS)
		var span := rng.randf_range(0.84, 1.11)
		var crest := rng.randf_range(0.68, 1.38)
		for j in RADII.size():
			var p: Vector3 = radial * float(RADII[j]) * span
			query.from = scar.position + p + Vector3.UP * 0.36
			query.to = scar.position + p - Vector3.UP * 0.36
			var hit := space.intersect_ray(query)
			var solid: bool = not hit.is_empty() and hit.normal.y > 0.75
			var height: float = HEIGHT[j] * crest
			if solid:
				p.y = hit.position.y - scar.position.y + height + 0.024
			points.append(p)
			supported.append(int(solid))
			colors.append(Color(float(RADII[j]) / 6.72, clampf(height*3.2,0,1), 0))
			if solid and ((j == 3 and i % 3 != 1) or (j == 5 and i % 2 == 0)):
				var length := rng.randf_range(0.24,0.82)
				var scale := Vector3(length, rng.randf_range(0.13,0.31), length * 0.67)
				Props.obox(scar, p - Vector3.UP * 0.035, scale, "rock_dark" if i%3 else "char",
					Vector3(rng.randf_range(-23,23), i * 47.0, rng.randf_range(-26,26)))
	Props.bake(scar)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := 0
	for i in SEGMENTS:
		for j in range(1, RADII.size()):
			var a := i * RADII.size() + j
			var b := ((i+1) % SEGMENTS) * RADII.size() + j
			if not (supported[a] and supported[b] and supported[a-1] and supported[b-1]):
				continue
			for index: int in [a-1,a,b,b,b-1,a-1]:
				st.set_color(colors[index])
				st.add_vertex(points[index])
			faces += 2
	if faces:
		st.generate_normals()
		var soil := MeshInstance3D.new()
		soil.name = "FrozenRim"
		soil.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://gravelight/world/rocket/scorched_earth.gdshader")
		soil.material_override = mat
		soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soil.visibility_range_end = 155.0
		scar.add_child(soil)
	root.add_child(scar)
	if fresh and root.map_id != &"map00_crossroads" and DisplayServer.get_name() != "headless":
		Props.smoke(scar, Vector3.UP * 0.2, 1.2, 3.5, 23)
		var smoke := scar.get_node("Smoke")
		root.get_tree().create_timer(23.0).timeout.connect(smoke.queue_free)
	return scar
