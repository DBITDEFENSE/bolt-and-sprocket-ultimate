extends RefCounted
## Local-space field equipment. The generators supply the solids before the
## navigation bake. Keep the drawbar stowed and the fuel hose on its reel.

const HAY := preload("res://gravelight/world/props_hay.gd")
const CREAM := Color("ffebbb")


static func _draw(g: Node3D, k: ProcKit, label: String) -> void:
	var parts := k.commit()
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = parts[0]
	for i: int in parts[1].size():
		var key: String = parts[1][i]
		var mat: Material
		if key in ["salvage", "fuel", "engine"]:
			var burnt := key == "salvage"
			var paint := Color("73604d") if burnt else (Color("686842") if key == "fuel" else Color("466456"))
			mat = ProcKit.paint_material({"tint":paint, "rough":0.64, "metal":0.4, "chips":0.62,
				"grime":0.58, "mud":0.55, "streaks":0.47, "snow":0.27 if key != "engine" else 0.05,
				"burnt":0.5 if burnt else 0.0, "night_lift":1.6, "crosses":0.0})
		else:
			mat = Mats.get_mat(key)
		mi.set_surface_override_material(i, mat)
	g.add_child(mi)


static func cart(parent: Node3D, at: Vector3, yaw: float, short_bed: bool = false) -> void:
	var g := Props.group(parent, "HayWagon", at, yaw)
	var half := 1.22 if short_bed else 1.4
	var k := ProcKit.new()
	for s: float in [-1, 1]:
		var z := s * (half - 0.52)
		var r := 0.405 if s < 0 else 0.495
		k.box("beam", Vector3(0, r, z), Vector3(1.78, 0.113, 0.106))
		k.box("iron", Vector3(0, 0.49, z), Vector3(1.44, 0.12, 0.09))
		for side: float in [-1, 1]:
			Props.wagon_wheel(g, Vector3(side * 0.874, r, z), r)
		k.box("beam", Vector3(s * 0.5, 0.491, 0), Vector3(0.088, 0.12, 2 * half))
		for y: float in [0.66, 0.854]:
			k.box("planks", Vector3(0, y, s * (half - 0.05)), Vector3(1.51, 0.183, 0.055))
		for x: float in [-0.57, 0.57]:
			k.box("iron", Vector3(x, 0.74, s * (half - 0.014)), Vector3(0.06, 0.42, 0.022))
			k.bolts("steel", Vector3(x, 0.61, s * half), Vector3(x, 0.89, s * half), 3, Vector3.BACK * s)
		for y: float in [0.65, 1.04]:
			k.box("beam", Vector3(s * (0.74 + (y - 0.65) * 0.34), y, 0), Vector3(0.07, 0.084, half * 2))
		for i: int in 8:
			var t := (i / 7.0 - 0.5) * (2.0 * half - 0.22)
			k.beam("planks", Vector3(0.745 * s, 0.6, t), Vector3(0.892 * s, 1.094, t), 0.051)
			k.bolt("iron", Vector3(s * 0.915, 1.04, t), Vector3.RIGHT * s)
	for i: int in 6:
		k.box("planks", Vector3((i - 2.5) * 0.248, 0.565, 0), Vector3(0.24, 0.06, half * 2))
	var span := (half - 0.094) * 2.0 / 3.0
	for i: int in 3:
		var z := (i - 1) * span
		HAY.bale(g, Vector3(0, 0.594, z), 1.4 - i, 31 + i, 1.42, 0.44, span - 0.013, 12)
		for side: float in [-1, 1]:
			k.blob("snow", Vector3(side * 0.36, 1.035, z + 0.04), Vector3(0.28, 0.047, span * 0.37),
				Basis.IDENTITY, 0.16, i * 4 + int(side), 10, 4, 0.33, 3.0, 0.46)
	for z: float in [-span, span]:
		k.tube("rope", PackedVector3Array([Vector3(-0.82, 1.03, z), Vector3(0, 1.108, z + 0.07), Vector3(0.82, 1.03, z)]), 0.019)
	k.uring("iron", Vector3(-0.11, 0.51, -half), Vector3(0.11, 0.51, -half), Vector3.FORWARD, 0.06, 0.022)
	_draw(g, k, "BedAndIronwork")


static func rick(parent: Node3D, at: Vector3) -> void:
	var g := Props.group(parent, "WinterRick", at)
	HAY.stack(g, Vector3(-1.66, 0, -1.66), Vector3(1.66, 2.17, 1.66), 5, 721)
	var k := ProcKit.new()
	for s: float in [-1, 1]:
		k.box("planks", Vector3(0, 2.44, s * 0.836), Vector3(3.39, 0.083, 1.785), Basis(Vector3.RIGHT, s * 0.295))
		k.bbox("snow", Vector3(0, 2.51, s * 0.855), Vector3(3.37, 0.094, 1.781), Basis(Vector3.RIGHT, s * 0.295), 0.04)
		for x: float in [-1.56, -0.47, 0.47, 1.56]:
			k.beam("beam", Vector3(x, 2.636, 0), Vector3(x, 2.118, 1.67 * s), 0.09)
		for x: float in [-1.59, 1.59]:
			k.box("beam", Vector3(x, 1.09, s * 1.667), Vector3(0.09, 2.18, 0.093))
	_draw(g, k, "SnowRoof")


## Compress the base and alternate half bags at the ends to avoid overhanging
## the wall. Closed seams, a folded end and individually settled caps of snow.
static func bags(parent: Node3D, a: Vector3, b: Vector3, rows: int, rise: float, depth: float, snow: bool) -> void:
	var length := a.distance_to(b)
	var count := maxi(1, roundi(length / 0.68))
	var g := Props.group(parent, "Revetment", a, rad_to_deg(atan2(a.z - b.z, b.x - a.x)))
	var k := ProcKit.new()
	for row: int in rows:
		var offset := (row % 2) * 0.5
		for i: int in count + row % 2:
			var left := length * maxf(0.0, i - offset) / count
			var right := length * minf(1.0, (i + 1.0 - offset) / count)
			var w := (right - left) * 0.514
			var d := depth * 0.47
			var seed := i + row * 37
			var c := Vector3((left + right) * 0.5, (row + 0.48) * rise, 0.015 * sin(seed * 7.0))
			var yaw := Basis(Vector3.UP, 0.042 * sin(seed * 1.7))
			k.blob("sandbag", c, Vector3(w, rise * 0.578, d), yaw, 0.047, seed, 12, 5, 0.075, 3.8, 0.73)
			for side: float in [-1, 1]:
				k.beam("rope", c + yaw * Vector3(-0.72 * w, 0.025, side * d * 0.91),
					c + yaw * Vector3(0.72 * w, -0.019, side * d * 0.91), 0.017)
			if row == rows - 1 and snow:
				k.blob("snow", c + Vector3.UP * rise * 0.545, Vector3(w * 0.81, 0.037, d * 0.75),
					yaw, 0.15, seed, 9, 4, 0.15, 2.8, 0.5)
	_draw(g, k, "PackedBags")


static func _wheels(k: ProcKit, track: float, span: float, r: float) -> void:
	for z: float in [-span, span]:
		k.cyl("iron", Vector3(-track, r, z), Vector3(track, r, z), 0.065, 0.065, 10)
		for s: float in [-1, 1]:
			var axle := Vector3.RIGHT * s
			var c := Vector3(s * track, r, z)
			k.lathe("rubber", c, axle, PackedVector2Array([
				Vector2(r * 0.55,-0.08), Vector2(r - 0.045,-0.118), Vector2(r,-0.077),
				Vector2(r,0.077), Vector2(r - 0.045,0.118), Vector2(r * 0.55,0.08)]), 24)
			k.cyl("iron", c - axle * 0.075, c + axle * 0.081, 0.58 * r, 0.58 * r, 20)
			k.ring("rust", c + axle * 0.08, c + axle * 0.104, 0.57 * r, 0.49 * r, 20)
			k.cyl("steel", c + axle * 0.078, c + axle * 0.139, 0.097, 0.068, 10)
			for i: int in 6:
				var a := TAU * i / 6.0
				k.bolt("rust", c + axle * 0.08 + Vector3(0, sin(a), cos(a)) * (r * 0.36), axle, 0.022, 0.029)
			# Folded steel mudguards with a lip shading the tyre.
			var arc := r + 0.075
			for i: int in 8:
				var a := (i - 3.5) * 0.322
				var p := c + Vector3(0, cos(a), sin(a)) * arc
				k.box("rust", p, Vector3(0.284, 0.034, arc * 0.34), Basis(Vector3.RIGHT, a))


static func scout_car(parent: Node3D, at: Vector3, yaw: float) -> void:
	var g := Props.group(parent, "BurntCar", at, yaw)
	var k := ProcKit.new()
	_wheels(k, 0.745, 1.315, 0.343)
	# Pressed-steel reconnaissance car with a broken roof bow and a missing door.
	k.bbox("iron", Vector3(0, 0.395, 0), Vector3(1.27, 0.175, 3.85))
	k.bbox("salvage", Vector3(0, 0.562, 0), Vector3(1.34, 0.223, 3.75))
	var hood: Array = []
	for r: Vector3 in [Vector3(-1.874, 0.69, 0.474), Vector3(-1.77, 0.735, 0.51),
			Vector3(-1.14, 0.79, 0.55), Vector3(-0.798, 0.809, 0.65)]:
		hood.append(ProcKit.superellipse(Vector3(0, r.y, r.x), Vector3.RIGHT, Vector3.UP, r.z, 0.208, 6, 12))
	k.loft("salvage", hood)
	k.bbox("char", Vector3(0, 0.686, -1.878), Vector3(0.803, 0.347, 0.055))
	for i: int in 13:
		k.box("rust", Vector3(0.058 * (i - 6), 0.685, -1.915), Vector3(0.025, 0.318, 0.024))
	k.bbox("salvage", Vector3(0, 0.794, 1.435), Vector3(1.31, 0.337, 0.904))
	k.blob("snow", Vector3(-0.07, 0.975, 1.445), Vector3(0.551, 0.058, 0.379))
	for s: float in [-1, 1]:
		k.bbox("iron", Vector3(0, 0.395, 1.99 * s), Vector3(1.667, 0.096, 0.116))
		k.box("iron", Vector3(s * 0.75, 0.42, 0), Vector3(0.24, 0.062, 1.65))
		k.beam("salvage", Vector3(0.625 * s, 0.91, -0.843), Vector3(0.593 * s, 1.47, -0.711), 0.049)
		k.cyl("rust", Vector3(s * 0.59, 0.835, -1.584), Vector3(s * 0.59, 0.835, -1.79), 0.089, 0.133)
		k.cyl("char", Vector3(s * 0.59, 0.835, -1.79), Vector3(s * 0.59, 0.835, -1.806), 0.114, 0.114)
		for z: float in [-0.518, 0.329]:
			k.bbox("char", Vector3(s * 0.313, 0.711, z + 0.16), Vector3(0.504, 0.112, 0.443))
			k.bbox("char", Vector3(s * 0.313, 0.891, z + 0.381), Vector3(0.51, 0.47, 0.108), Basis(Vector3.RIGHT, 0.27 * s))
		for z: float in [-0.42, 0.562]:
			if s > 0 and z < 0:
				continue
			k.bbox("salvage", Vector3(s * 0.658, 0.817, z), Vector3(0.061, 0.422, 0.95))
			for y: float in [0.7, 0.825, 0.95]:
				k.box("rust", Vector3(s * 0.692, y, z), Vector3(0.028, 0.035, 0.846))
			k.uring("steel", Vector3(s * 0.694, 0.9, z + 0.2), Vector3(s * 0.694, 0.9, z + 0.345), Vector3.RIGHT * s, 0.035)
	k.beam("rust", Vector3(-0.593, 1.47, -0.711), Vector3(0.593, 1.47, -0.711), 0.05)
	k.beam("iron", Vector3(0, 1.47, -0.711), Vector3(0, 0.95, -0.845), 0.022)
	k.beam("iron", Vector3(-0.37, 0.816, -0.85), Vector3(-0.37, 1.004, -0.547), 0.036)
	k.ring("rubber", Vector3(-0.37, 1.004, -0.547), Vector3(-0.37, 1.022, -0.522), 0.183, 0.159, 18)
	k.uring("iron", Vector3(-0.633, 0.873, 0.935), Vector3(0.633, 0.873, 0.935), Vector3(0.18, 0.86, 0.63), 0.647, 0.02)
	k.blob("snow", Vector3(-0.29, 0.79, 0.456), Vector3(0.285, 0.088, 0.212))
	_draw(g, k, "ScoutWreck")


static func bowser(parent: Node3D, at: Vector3) -> void:
	var g := Props.group(parent, "Bowser", at)
	var k := ProcKit.new()
	_wheels(k, 1.035, 2.187, 0.413)
	for x: float in [-0.633, 0.633]:
		k.bbox("iron", Vector3(x, 0.498, 0), Vector3(0.165, 0.199, 6.416))
	for z: float in [-3.123, -2.15, 0.22, 2.33, 3.126]:
		k.bbox("fuel", Vector3(0, 0.603, z), Vector3(2.099, 0.128, 0.148))
	var tank: Array = []
	for r: Vector2 in [Vector2(-2.556, 0.31), Vector2(-2.478, 0.75), Vector2(-2.316, 0.976),
			Vector2(-2.212, 1), Vector2(2.745, 1), Vector2(2.872, 0.968), Vector2(3.041, 0.757), Vector2(3.111, 0.31)]:
		tank.append(ProcKit.superellipse(Vector3(0, 1.394, r.x), Vector3.RIGHT, Vector3.UP, 1.031 * r.y, 0.742 * r.y, 2.15, 32))
	k.loft("fuel", tank)
	for z: float in [-2.173, -0.74, 1.283, 2.663]:
		var hoop := ProcKit.superellipse(Vector3(0, 1.394, z), Vector3.RIGHT, Vector3.UP, 1.04, 0.749, 2.15, 32)
		k.tube("iron", hoop, 0.039, 6, true)
	for side: float in [-1, 1]:
		k.bbox("fuel", Vector3(0.988 * side, 0.672, 0), Vector3(0.332, 0.102, 3.388))
		k.bbox("black_paint", Vector3(1.039 * side, 1.404, 0.23), Vector3(0.039, 0.43, 1.53))
		Props.stencil(g, Vector3(side * 1.06, 1.413, 0.23), -90 * side, "FLUGBENZIN", 56, CREAM, 0.0035)
		for z: float in [-2.173, -0.74, 1.283, 2.663]:
			k.box("iron", Vector3(1.067 * side, 1.394, z), Vector3(0.038, 0.195, 0.098))
			k.bolts("steel", Vector3(1.085 * side, 1.329, z), Vector3(1.085 * side, 1.459, z), 2, Vector3.RIGHT * side)
		k.beam("steel", Vector3(side * 0.283, 0.631, 3.226), Vector3(side * 0.283, 2.157, 3.226), 0.051)
		k.beam("steel", Vector3(side * 0.283, 2.157, 3.226), Vector3(side * 0.283, 2.057, 2.76), 0.051)
	for i: int in 5:
		var y := 0.806 + i * 0.275
		k.beam("iron", Vector3(-0.282, y, 3.226), Vector3(0.282, y, 3.226), 0.043)
	k.cyl("iron", Vector3(0, 2.055, 0.3), Vector3(0, 2.205, 0.3), 0.291, 0.291, 24)
	k.cyl("fuel", Vector3(0, 2.205, 0.3), Vector3(0, 2.247, 0.3), 0.339, 0.339, 24)
	k.uring("steel", Vector3(-0.09, 2.245, 0.3), Vector3(0.09, 2.245, 0.3), Vector3.UP, 0.043)
	# Cradle, hose drum and hand pump on the service end.
	k.bbox("fuel", Vector3(0, 0.689, -2.828), Vector3(1.948, 0.084, 0.812))
	for x: float in [-0.735, 0.128]:
		k.cyl("iron", Vector3(x, 1.141, -2.85), Vector3(x + 0.054, 1.141, -2.85), 0.354, 0.354, 24)
		k.beam("steel", Vector3(x, 0.718, -2.85), Vector3(x, 1.15, -2.85), 0.09)
	for i: int in 10:
		var x := -0.684 + i * 0.079
		k.cyl("rubber", Vector3(x, 1.141, -2.85), Vector3(x + 0.076, 1.141, -2.85), 0.292, 0.285, 24)
	k.bbox("engine", Vector3(0.546, 1.119, -2.846), Vector3(0.623, 0.792, 0.54))
	Props.gauge(g, Vector3(0.553, 1.278, -3.104), 0, 0.128)
	k.tube("rubber", PackedVector3Array([Vector3(-0.458, 1.11, -3.116), Vector3(-0.282, 0.779, -3.224),
		Vector3(0.194, 0.684, -3.21), Vector3(0.449, 0.891, -3.207), Vector3(0.449, 0.891, -3.082)]), 0.042)
	k.cyl("brass", Vector3(0.45, 0.891, -3.199), Vector3(0.45, 0.891, -3.086), 0.091, 0.09)
	_draw(g, k, "FuelTrailer")


## Skid mounted petrol set, controls on the south face. Keep the lamp separate
## so late joiners and the linked hangar lights can use the same power flag.
static func dynamo(parent: Node3D) -> Node3D:
	var g := Props.group(parent, "Visual", Vector3.ZERO)
	var k := ProcKit.new()
	for z: float in [-0.42, 0.42]:
		k.bbox("iron", Vector3(0, 0.066, z), Vector3(1.97, 0.13, 0.114))
		k.bbox("steel", Vector3(0, 0.132, z), Vector3(1.975, 0.021, 0.144))
		k.bolts("iron", Vector3(-0.91, 0.141, z), Vector3(0.91, 0.141, z), 10, Vector3.UP)
	for x: float in [-0.88, -0.35, 0.19, 0.81]:
		k.bbox("iron", Vector3(x, 0.165, 0), Vector3(0.113, 0.067, 0.967))
	# Block, rounded reservoir, reinforcing bands, filler cap and fuel line.
	k.bbox("engine", Vector3(-0.431, 0.56, 0), Vector3(0.937, 0.742, 0.71), Basis.IDENTITY, 0.056)
	k.bbox("fuel", Vector3(-0.426, 1.02, 0), Vector3(0.929, 0.226, 0.62), Basis.IDENTITY, 0.068)
	for x: float in [-0.773, -0.083]:
		k.uring("iron", Vector3(x, 0.878, 0.321), Vector3(x, 0.878, -0.321), Vector3.UP, 0.268, 0.021)
	k.cyl("steel", Vector3(-0.556, 1.12, 0), Vector3(-0.556, 1.175, 0), 0.081, 0.082, 12)
	k.tube("copper", PackedVector3Array([Vector3(-0.438, 0.987, 0.26), Vector3(-0.438, 0.987, 0.394),
		Vector3(-0.37, 0.899, 0.402), Vector3(-0.161, 0.9, 0.411), Vector3(-0.082, 0.751, 0.408),
		Vector3(-0.082, 0.603, 0.411), Vector3(-0.082, 0.603, 0.338)]), 0.017)
	for side: float in [-1, 1]:
		for row: int in 9:
			var y := 0.299 + row * 0.064
			k.box("iron", Vector3(-0.911, y, side * 0.149), Vector3(0.044, 0.021, 0.264))
		k.uring("steel", Vector3(side * 0.945, 0.187, -0.299), Vector3(side * 0.945, 0.187, 0.299), Vector3.UP, 0.672, 0.027)
	# Crank hub and an offset high-visibility handle clear of the gauges.
	k.cyl("iron", Vector3(-0.61, 0.506, 0.321), Vector3(-0.61, 0.506, 0.408), 0.197, 0.178, 24)
	k.ring("steel", Vector3(-0.61, 0.506, 0.4), Vector3(-0.61, 0.506, 0.423), 0.17, 0.145, 24)
	k.cyl("brass", Vector3(-0.61, 0.506, 0.406), Vector3(-0.61, 0.506, 0.456), 0.061, 0.056, 12)
	k.beam("steel", Vector3(-0.61, 0.506, 0.447), Vector3(-0.295, 0.348, 0.447), 0.044)
	k.cyl("red_paint", Vector3(-0.295, 0.348, 0.42), Vector3(-0.295, 0.348, 0.55), 0.038, 0.036, 12)
	k.bbox("black_paint", Vector3(-0.496, 0.786, 0.359), Vector3(0.601, 0.124, 0.029))
	Props.stencil(g, Vector3(-0.496, 0.786, 0.371), 180, "FELDSTROM", 27, CREAM, 0.003)
	# Finned alternator, terminal strip and twin dials.
	k.cyl("engine", Vector3(0.01, 0.535, 0), Vector3(0.89, 0.535, 0), 0.347, 0.347, 28)
	for i: int in 12:
		var x := 0.136 + i * 0.062
		k.ring("iron", Vector3(x, 0.535, 0), Vector3(x + 0.024, 0.535, 0), 0.361, 0.341, 24)
	k.bbox("engine", Vector3(0.484, 0.857, 0.136), Vector3(0.716, 0.494, 0.487), Basis.IDENTITY, 0.031)
	k.bbox("black_paint", Vector3(0.484, 0.857, 0.389), Vector3(0.659, 0.42, 0.042))
	for x: float in [0.315, 0.628]:
		Props.gauge(g, Vector3(x, 0.928, 0.406), 180, 0.094)
	for x: float in [0.27, 0.381, 0.492, 0.603, 0.714]:
		k.cyl("brass", Vector3(x, 0.728, 0.4), Vector3(x, 0.728, 0.451), 0.032, 0.033, 10)
	for x: float in [0.381, 0.603]:
		k.tube("rubber", PackedVector3Array([Vector3(x, 0.728, 0.438), Vector3(x, 0.727, 0.509),
			Vector3(x + 0.05, 0.404, 0.493), Vector3(x + 0.12, 0.309, 0.21)]), 0.018)
	k.cyl("iron", Vector3(0.383, 1.087, 0.135), Vector3(0.383, 1.161, 0.135), 0.079, 0.067)
	_draw(g, k, "PetrolDynamo")
	Props.bake(g)
	var on := Props.group(parent, "Running", Vector3(0.383, 1.17, 0.135))
	Props.cyl(on, Vector3.ZERO, 0.053, 0.061, "lamp_green")
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.11, 0.13)
	glow.light_color = Color(0.46, 1.0, 0.66)
	glow.light_energy = 0.72
	glow.omni_range = 1.44
	glow.light_volumetric_fog_energy = 0.08
	on.add_child(glow)
	return on
