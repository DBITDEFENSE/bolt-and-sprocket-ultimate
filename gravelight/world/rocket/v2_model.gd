class_name V2Model
extends RefCounted
## T-276: the V2 rocket and the erector trailer's arm, built in code (both move, so neither is baked into the map).
## The rocket wears the plain black-and-white test paint of the trials (quarters that swap from band to band): no
## insignia, no markings, no text, no numbers. 14 m long, 1.65 m across, four fins spanning 3.56 m. Its local origin
## is the middle of its base (the nozzle's plane), +Y up its axis. The arm's local origin is its hinge, +Y along its
## rails, the rocket's axis RocketErector.AXIS_OFF m along local +X.

const LENGTH: float = 14.0
const RADIUS: float = 0.825
const FIN_SPAN: float = 1.78
const SEGMENTS: int = 64
## The lathe profile: [height, radius] from the base to the tip.
const PROFILE: Array = [[0.0, 0.62], [0.25, 0.68], [1.0, 0.75], [2.2, 0.8], [3.4, RADIUS], [6.4, RADIUS], [9.4, RADIUS], [10.3, 0.8],
	[11.2, 0.72], [12.1, 0.58], [12.9, 0.4], [13.5, 0.22], [13.85, 0.08], [LENGTH, 0.0]]
## Paint bands (heights where the quarters swap colour).
const BANDS: Array = [0.0, 3.4, 6.4, 9.4, LENGTH + 1.0]
## The arm: rail length, the rocket's axis from the hinge (local +X), the clamp heights on the rocket.
const ARM_LENGTH: float = 13.4
const AXIS_OFF: float = 1.9
const CLAMPS: Array = [3.6, 8.2, 11.6]


## Reuse the render assets between the site, the set piece in flight and the
## monitor. Instances only own transforms. Gameplay still owns the same nodes.
const ENAMEL := preload("res://gravelight/world/rocket/enamel.gdshader")
static var _shells: Array[ArrayMesh] = []
static var _sides: ArrayMesh
static var _paints: Array[ShaderMaterial] = []


static func _paint(index: int, flat: bool) -> ShaderMaterial:
	if _paints.is_empty():
		for flat_piece: bool in [false, true]:
			for tone in [Color("#303338"), Color("#cecab8")]:
				var m := ShaderMaterial.new()
				m.shader = ENAMEL
				m.set_shader_parameter("enamel", tone)
				m.set_shader_parameter("weather", NightSkyDome.WEATHER)
				m.set_shader_parameter("flat_piece", flat_piece)
				_paints.append(m)
	return _paints[index + (2 if flat else 0)]


static func rocket() -> Node3D:
	var root := Node3D.new()
	root.name = "V2"
	if _shells.is_empty():
		_shells = [_body(0), _body(1)]
	if _sides == null:
		_sides = _trimmed_side()
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.name = "Body%d" % i
		mi.mesh = _shells[i]
		mi.material_override = _paint(i, false)
		root.add_child(mi)
	for f in 4:
		var fin := Node3D.new()
		fin.name = "Fin%d" % f
		fin.rotation.y = -TAU * float(f) / 4.0
		root.add_child(fin)
		var side := MeshInstance3D.new()
		side.name = "Enamel"
		side.mesh = _sides
		side.material_override = _paint((f + 1) % 2, true)
		fin.add_child(side)
		Props.block(fin, Vector3(FIN_SPAN - 0.05, 0.0, -0.08), Vector3(FIN_SPAN + 0.03, 0.55, 0.08), "black_paint")
	var noz := MeshInstance3D.new()
	noz.name = "Nozzle"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.48
	cm.height = 0.3
	noz.mesh = cm
	noz.material_override = Mats.get_mat("char")
	noz.position = Vector3(0, 0.12, 0)
	root.add_child(noz)
	return root


## The unwrap runs once around the circumference. The duplicated endpoints
## keep the two edges of the UV chart apart without splitting the shading.
static func _body(paint: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var edges := PackedVector2Array()
	for k in PROFILE.size():
		var lo: Array = PROFILE[maxi(0, k - 1)]
		var hi: Array = PROFILE[mini(k + 1, PROFILE.size() - 1)]
		var slope := (float(lo[1]) - float(hi[1])) / (float(hi[0]) - float(lo[0]))
		var y := float(PROFILE[k][0])
		var radius := float(PROFILE[k][1])
		for j in SEGMENTS + 1:
			var u := float(j) / SEGMENTS
			var a := TAU * u
			var dir := Vector3(cos(a), 0, sin(a))
			verts.append(dir * radius + Vector3.UP * y)
			normals.append((dir + Vector3.UP * slope).normalized())
			uv.append(Vector2(u, y))
			edges.append(Vector2.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = edges
	arrays[Mesh.ARRAY_INDEX] = _indices(paint, 1)
	var mesh := ArrayMesh.new()
	# Drop angular subdivisions at distance, preserving the paint breaks.
	var lods := {0.004: _indices(paint, 2), 0.016: _indices(paint, 4), 0.064: _indices(paint, 8)}
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	return mesh


static func _indices(paint: int, stride: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for k in PROFILE.size() - 1:
		var band := _band_of(float(PROFILE[k][0]))
		for j in range(0, SEGMENTS, stride):
			var quarter := floori(float(j) * 4.0 / SEGMENTS)
			if (quarter + band) % 2 != paint:
				continue
			var i := k * (SEGMENTS + 1) + j
			var next := i + SEGMENTS + 1
			if k < PROFILE.size() - 2:
				indices.append_array(PackedInt32Array([i, next + stride, next]))
			indices.append_array(PackedInt32Array([i, i + stride, next + stride]))
	return indices


static func _band_of(y: float) -> int:
	for i in BANDS.size() - 1:
		if y >= float(BANDS[i]) and y < float(BANDS[i + 1]):
			return i
	return 0


static func _corner(st: SurfaceTool, p: Vector3, normal: Vector3, wear: float) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(p.x, p.y))
	st.set_uv2(Vector2(0.0, wear))
	st.add_vertex(p)


## Bevel the painted silhouette within the original outline. UV2.y masks
## the exposed rim for chipped enamel. All four sides share this same mesh.
static func _trimmed_side() -> ArrayMesh:
	var pts := PackedVector2Array([Vector2(0.62, 0.0), Vector2(FIN_SPAN, 0.05), Vector2(FIN_SPAN, 0.95), Vector2(0.82, 3.3), Vector2(0.62, 1.0)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loops: Array[PackedVector3Array] = []
	for z: float in [-0.045, -0.023, 0.023, 0.045]:
		var loop := PackedVector3Array()
		for p: Vector2 in pts:
			var q := p.lerp(Vector2(1.02, 1.02), 0.031) if absf(z) > 0.03 else p
			loop.append(Vector3(q.x, q.y, z))
		loops.append(loop)
	for face in [0, 3]:
		var n := Vector3.FORWARD if face == 0 else Vector3.BACK
		for k in range(1, pts.size() - 1):
			for i: int in ([0, k, k + 1] if face == 0 else [0, k + 1, k]):
				_corner(st, loops[face][i], n, 0.0)
	for layer in 3:
		var low := loops[layer]
		var high := loops[layer + 1]
		for k in pts.size():
			var j := (k + 1) % pts.size()
			var normal := (low[j] - low[k]).cross(high[k] - low[k]).normalized()
			for p: Vector3 in [low[k], high[j], low[j], low[k], high[k], high[j]]:
				_corner(st, p, normal, 1.0)
	st.index()
	return st.commit()


## The erector arm: two lattice rails, cross members, diagonal braces, three clamp frames that reach round the rocket,
## two working platforms and a ladder up the rails. Baked to a few meshes (Props.bake).
static func erector_arm() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ErectorArm"
	var parts: Node3D = Node3D.new()
	root.add_child(parts)
	var key: String = "olive_steel"
	var zr: float = 0.95
	for sz: float in [-zr, zr]:
		Props.block(parts, Vector3(-0.22, 0.0, sz - 0.1), Vector3(0.0, ARM_LENGTH, sz + 0.1), key)
		Props.block(parts, Vector3(0.35, 0.4, sz - 0.07), Vector3(0.5, ARM_LENGTH - 0.6, sz + 0.07), key)
		var y: float = 0.6
		while y < ARM_LENGTH - 0.8:
			Props.strut(parts, Vector3(0.0, y, sz), Vector3(0.42, y + 0.9, sz), 0.06, key)
			Props.block(parts, Vector3(0.0, y - 0.04, sz - 0.04), Vector3(0.42, y + 0.04, sz + 0.04), key)
			y += 0.9
	var y2: float = 0.5
	while y2 < ARM_LENGTH:
		Props.block(parts, Vector3(-0.2, y2 - 0.05, -zr), Vector3(-0.02, y2 + 0.05, zr), key)
		y2 += 1.6
	for k: int in 7:
		var ya: float = 0.6 + k * 1.8
		Props.strut(parts, Vector3(-0.11, ya, -zr), Vector3(-0.11, ya + 1.8, zr), 0.06, key)
	# the clamps: a frame from the rails out round the rocket's axis (local +X AXIS_OFF), open on the far side
	for ch: float in CLAMPS:
		var c: Vector3 = Vector3(AXIS_OFF, ch, 0)
		for sz2: float in [-1.0, 1.0]:
			Props.strut(parts, Vector3(0.4, ch, sz2 * zr), c + Vector3(-0.35, 0, sz2 * (RADIUS + 0.12)), 0.12, key)
			Props.strut(parts, c + Vector3(-0.35, 0, sz2 * (RADIUS + 0.12)), c + Vector3(0.45, 0, sz2 * (RADIUS + 0.1)), 0.1, key)
		Props.block(parts, Vector3(0.35, ch - 0.08, -zr), Vector3(0.6, ch + 0.08, zr), key)
	# working platforms on the rails' outer side (local -X) at two heights, with a rail
	for ph: float in [5.6, 9.8]:
		Props.block(parts, Vector3(-1.1, ph, -zr - 0.1), Vector3(-0.2, ph + 0.06, zr + 0.1), "steel_grate")
		for sz3: float in [-zr - 0.1, zr + 0.1]:
			Props.block(parts, Vector3(-1.1, ph, sz3 - 0.03), Vector3(-1.05, ph + 1.0, sz3 + 0.03), key)
		Props.block(parts, Vector3(-1.12, ph + 0.95, -zr - 0.1), Vector3(-1.04, ph + 1.02, zr + 0.1), key)
	# a ladder up the rails' back
	Props.ladder(parts, Vector3(-0.3, 0.2, 0.0), -90.0, ARM_LENGTH - 1.0, key)
	# the pivot boss at the hinge
	Props.cyl(parts, Vector3(-0.1, 0.0, 0), 0.22, zr * 2.0 + 0.3, "rust", Vector3(90, 0, 0))
	# T-279: riveted gusset plates where the braces meet the rails, rust at the joints and grime down the rails
	for sz4: float in [-zr, zr]:
		var y3: float = 0.6
		while y3 < ARM_LENGTH - 0.8:
			Props.block(parts, Vector3(0.02, y3 - 0.12, sz4 - 0.105), Vector3(0.3, y3 + 0.12, sz4 - 0.095) if sz4 < 0.0 else Vector3(0.3, y3 + 0.12, sz4 + 0.105), "steel")
			Props.block(parts, Vector3(-0.23, y3 - 0.08, sz4 - 0.11), Vector3(-0.21, y3 + 0.08, sz4 + 0.11), "rust")
			y3 += 1.8
		Props.block(parts, Vector3(-0.225, 0.2, sz4 - 0.104), Vector3(-0.2, ARM_LENGTH - 0.2, sz4 + 0.104), "grime")
	Props.bake(parts)
	return root
