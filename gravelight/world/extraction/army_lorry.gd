extends RefCounted
## Six-wheel cargo lorry, +Z nose. Only the wheels and tailboard move
## independently. Keep the grain on the truck as it drives through town.

static func _finish(k: ProcKit) -> ArrayMesh:
	var result := k.commit()
	var mesh := result[0] as ArrayMesh
	for i in mesh.get_surface_count():
		var material := Mats.get_mat(result[1][i])
		if material is StandardMaterial3D and material.uv1_world_triplanar:
			material = material.duplicate()
			material.uv1_world_triplanar = false
		mesh.surface_set_material(i, material)
	return mesh


static func wheel() -> ArrayMesh:
	var k := ProcKit.new()
	k.ring("rubber", Vector3.LEFT * 0.16, Vector3.RIGHT * 0.16, 0.49, 0.26, 24)
	k.cyl("olive_steel", Vector3.LEFT * 0.14, Vector3.RIGHT * 0.14, 0.27, 0.27, 24)
	for i in 24:
		var turn := Basis(Vector3.RIGHT, i * TAU / 24.0)
		k.box("rubber", turn * Vector3.UP * 0.5, Vector3(0.32, 0.04, 0.093), turn)
	for side: float in [-1.0, 1.0]:
		var n := Vector3.RIGHT * side
		k.ring("olive_steel", n * 0.13, n * 0.18, 0.268, 0.23)
		k.cyl("steel", n * 0.14, n * 0.21, 0.12, 0.09)
		for i in 8:
			var a := n * 0.14 + Vector3(0, cos(i * PI / 4), sin(i * PI / 4)) * 0.165
			k.cyl("steel", a, a + n * 0.025, 0.022, 0.022, 6)
	return _finish(k)


static func tailboard() -> ArrayMesh:
	var k := ProcKit.new()
	for i in 4:
		k.box("olive_drab", Vector3(0, 0.08 + i * 0.16, 0), Vector3(2.2, 0.153, 0.07))
	for x: float in [-0.95, -0.51, 0.51, 0.95]:
		k.box("olive_steel", Vector3(x, 0.32, -0.043), Vector3(0.08, 0.64, 0.026))
		k.bolts("steel", Vector3(x, 0.08, -0.056), Vector3(x, 0.56, -0.056), 4, Vector3.FORWARD)
		k.cyl("steel", Vector3(x - 0.09, 0, 0), Vector3(x + 0.09, 0, 0), 0.048, 0.048)
	k.star("enamel_white", Vector3(0, 0.32, -0.038), Vector3.FORWARD, Vector3.UP, 0.27)
	return _finish(k)


static func body() -> ArrayMesh:
	var k := ProcKit.new()
	for z: float in [2.3, -1.27, -2.55]:
		k.cyl("black_paint", Vector3(-1, 0.52, z), Vector3(1, 0.52, z), 0.1, 0.1)
	for side: float in [-1.0, 1.0]:
		k.box("black_paint", Vector3(side * 0.52, 0.72, 0), Vector3(0.18, 0.24, 6.65))
		k.box("steel", Vector3(side * 1.0, 0.61, 0.88), Vector3(0.34, 0.065, 1.21))
		k.bbox("olive_steel", Vector3(side * 0.92, 1.155, 2.32), Vector3(0.57, 0.1, 1.42))
		k.beam("olive_steel", Vector3(side * 0.92, 1.15, 1.63), Vector3(side * 0.92, 0.62, 1.4), 0.54, 0.07)
		k.box("rubber", Vector3(side * 0.93, 0.62, -3.18), Vector3(0.52, 0.83, 0.04))
	_front(k)
	_cab(k)
	_bed(k)
	return _finish(k)


static func _front(k: ProcKit) -> void:
	k.bbox("olive_steel", Vector3(0, 1.25, 2.46), Vector3(1.33, 0.88, 1.56), Basis.IDENTITY, 0.052)
	k.bbox("olive_drab", Vector3(0, 1.69, 2.46), Vector3(1.39, 0.1, 1.56))
	k.star("enamel_white", Vector3(0, 1.744, 2.45), Vector3.UP, Vector3.BACK, 0.5)
	k.box("black_paint", Vector3(0, 1.19, 3.247), Vector3(1.14, 0.78, 0.034))
	for i in 15:
		k.box("olive_steel", Vector3((i - 7) * 0.08, 1.19, 3.286), Vector3(0.03, 0.8, 0.047))
	k.bbox("olive_drab", Vector3(0, 0.67, 3.39), Vector3(2.38, 0.22, 0.19))
	for side: float in [-1.0, 1.0]:
		for j in 9:
			k.box("black_paint", Vector3(side * 0.666, 1.43, 1.97 + 0.07 * j), Vector3(0.016, 0.27, 0.031))
		var p := Vector3(side * 0.906, 1.37, 3.084)
		k.cyl("olive_steel", p - Vector3.BACK * 0.27, p, 0.086, 0.166)
		k.cyl("bulb_warm", p, p + Vector3.BACK * 0.025, 0.146, 0.135)
		k.ring("steel", p, p + Vector3.BACK * 0.036, 0.166, 0.142)
		for j in 3:
			k.box("olive_steel", p + Vector3(0.08 * (j - 1), 0, 0.043), Vector3(0.016, 0.305, 0.016))


static func _cab(k: ProcKit) -> void:
	k.bbox("olive_steel", Vector3(0, 1.01, 1.01), Vector3(2.01, 0.36, 1.46))
	k.bbox("olive_steel", Vector3(0, 1.81, 0.32), Vector3(2.01, 1.28, 0.1))
	k.bbox("olive_steel", Vector3(0, 1.445, 1.73), Vector3(2.01, 0.54, 0.1))
	k.bbox("olive_drab", Vector3(0, 2.515, 0.99), Vector3(2.13, 0.12, 1.62), Basis.IDENTITY, 0.048)
	k.bbox("tarp", Vector3(0, 1.365, 0.79), Vector3(1.83, 0.13, 0.57))
	for x: float in [-0.964, 0.0, 0.964]:
		k.beam("olive_steel", Vector3(x, 1.7, 1.735), Vector3(x, 2.485, 1.61), 0.075)
	for side: float in [-1.0, 1.0]:
		k.bbox("olive_drab", Vector3(side * 0.98, 1.46, 1.02), Vector3(0.09, 0.64, 1.36))
		k.star("enamel_white", Vector3(side * 1.028, 1.46, 1.02), Vector3.RIGHT * side, Vector3.UP, 0.26)
		k.box("steel", Vector3(side * 1.045, 1.655, 0.56), Vector3(0.042, 0.045, 0.175))
		k.beam("steel", Vector3(side * 1.0, 1.77, 1.63), Vector3(side * 1.27, 2.07, 1.5), 0.03)
		k.bbox("steel", Vector3(side * 1.27, 2.105, 1.5), Vector3(0.15, 0.215, 0.045))
	k.cyl("steel", Vector3(-0.47, 1.23, 1.65), Vector3(-0.47, 1.64, 1.275), 0.043, 0.043)
	k.ring("rubber", Vector3(-0.47, 1.635, 1.28), Vector3(-0.47, 1.66, 1.255), 0.235, 0.207)


static func _bed(k: ProcKit) -> void:
	k.bbox("planks", Vector3(0, 1.074, -1.58), Vector3(2.28, 0.1, 3.6))
	for side: float in [-1.0, 1.0]:
		k.box("olive_steel", Vector3(side * 1.16, 1.075, -1.58), Vector3(0.07, 0.126, 3.63))
		k.box("planks", Vector3(side * 0.86, 1.539, -1.52), Vector3(0.45, 0.076, 3.05))
		for i in 4:
			k.box("olive_drab", Vector3(side * 1.11, 1.204 + 0.16 * i, -1.58), Vector3(0.08, 0.15, 3.6))
		for z: float in [-3.29, -2.47, -1.6, -0.73, 0.14]:
			k.box("olive_steel", Vector3(side * 1.166, 1.458, z), Vector3(0.051, 0.735, 0.087))
			k.bolts("steel", Vector3(side * 1.19, 1.2, z), Vector3(side * 1.19, 1.67, z), 4, Vector3.RIGHT * side)
			k.beam("steel", Vector3(side * 1.073, 1.23, z), Vector3(side * 0.681, 1.523, z), 0.055)
		k.box("emergency_red", Vector3(side * 0.988, 0.956, -3.38), Vector3(0.193, 0.091, 0.05))
	k.cyl("steel", Vector3(0.58, 0.52, -3.1), Vector3(0.58, 0.52, -3.47), 0.062, 0.062)
	# A little slack in the canvas between each pair of bows.
	var previous := PackedVector3Array()
	for rib in 7:
		var arch := PackedVector3Array()
		var sag := 0.055 if rib % 2 else 0.0
		for i in 15:
			var a := i * PI / 14.0
			arch.append(Vector3(cos(a) * (1.156 - sag * 0.28), 1.75 + sin(a) * (1.17 - sag), 0.155 - rib * 0.436))
			if rib > 0 and i > 0:
				var n := Vector3(cos(a), sin(a), 0)
				for sign_dir: float in [-1.0, 1.0]:
					k.tri_facing("tarp", previous[i - 1], previous[i], arch[i], n * sign_dir)
					k.tri_facing("tarp", previous[i - 1], arch[i], arch[i - 1], n * sign_dir)
		if rib % 2 == 0:
			k.tube("olive_steel", arch, 0.027)
		previous = arch
