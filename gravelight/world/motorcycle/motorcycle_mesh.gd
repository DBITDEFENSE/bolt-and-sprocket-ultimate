class_name MotorcycleMesh
extends RefCounted
## The Krad (T-410; our own work, built in code with ProcKit like the Sherman): a dispatch rider's solo motorcycle of
## the war years, in no maker's likeness and with no markings: a flat-twin engine with finned cylinders standing out
## either side, a tubular double-cradle frame (rigid at the back), a girder fork with its central spring, a teardrop
## tank with rubber knee pads, a sprung solo saddle on two coil springs, deep valanced mudguards, a headlamp with a
## blackout visor, a luggage rack with two steel panniers, two silencers low down, spoked wheels on fat snow-caked
## tyres and a side stand. Painted a dark field grey, grimed and chipped, mud up from the wheels, a little snow on
## what faces the sky.
## Model space: the front toward -Z, +X the rider's right, the ground at y 0. 2.2 m long, 0.80 m over the bars
## (0.74 over the cylinders), 1.06 m to the grips.
## Parts (each [ArrayMesh, keys], a surface per material key, `material(key)`):
##   body    the frame, the engine and gearbox, the exhausts and silencers, the tank, the saddle, the rear mudguard,
##           the rack and panniers, the footrests, the kickstarter, the tail lamp
##   front   what turns with the bars, in MODEL space at a straight-ahead steer: the girder fork and its spring, the
##           links, the handlebar with grips and levers, the headlamp (its lens is `lamp`), the front mudguard
##   wheel   a spoked wheel about its axle (X): the tyre, the rim, the spokes, the hub and its brake drum
##   stand   the side stand in its pivot's frame (the leg hangs along -Y)
## The steering axis passes through STEER_HEAD along STEER_AXIS (raked back 27 deg); steer_frame() is the frame the
## front's node turns about.

const WHEEL_R: float = 0.34
const FRONT_AXLE: Vector3 = Vector3(0, 0.34, -0.76)
const REAR_AXLE: Vector3 = Vector3(0, 0.34, 0.70)
const RAKE_DEG: float = 27.0
const STEER_HEAD: Vector3 = Vector3(0, 0.88, -0.44)
const SEAT: Vector3 = Vector3(0, 0.875, 0.2)          # the top of the saddle where the rider sits
const GRIP_L: Vector3 = Vector3(-0.33, 1.055, -0.31)  # the grips' middles (front part, model space at steer 0)
const GRIP_R: Vector3 = Vector3(0.33, 1.055, -0.31)
const LAMP_LENS: Vector3 = Vector3(0, 0.90, -0.705)   # the headlamp's lens centre (front part)
const STAND_PIVOT: Vector3 = Vector3(-0.13, 0.24, 0.12)
const TAIL_LAMP: Vector3 = Vector3(0, 0.66, 1.08)

const NIGHT_LIFT: float = 2.6
const DETAIL_RANGE: float = 30.0

const PARTS: Array[String] = ["body", "front", "wheel", "stand"]

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


## The steering axis, pointing up (and back): the front turns about it.
static func steer_axis() -> Vector3:
	var r: float = deg_to_rad(RAKE_DEG)
	return Vector3(0, cos(r), sin(r))


## The frame the front turns in: its origin on the steering head, its Y up the steering axis, its -Z forward.
static func steer_frame() -> Transform3D:
	var u: Vector3 = steer_axis()
	var z: Vector3 = Vector3.RIGHT.cross(u).normalized()
	return Transform3D(Basis(Vector3.RIGHT, u, z), STEER_HEAD)


## Materials: the field-grey paint (and a darker grey), black enamel, the engine's cast aluminium, dull bright steel,
## rubber, the saddle's leather, the headlamp's lens (lit), the blackout tail lamp's red, and snow.
static func material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material = null
	var p: Dictionary = {}
	match key:
		"ochre","oxblood":
			p = {"tint": Color("cd8b37" if key == "ochre" else "a33628"), "rough": 0.47, "metal": 0.37,
				"chips": 0.32, "chip_color": Color("373839"), "grime": 0.37, "snow": 0.13,
				"mud": 0.42, "mud_y": Vector2(0.2,0.53), "tex_scale": 2.8}
		"paint":
			p = {"tint": Color(0.21, 0.225, 0.215), "rough": 0.66, "metal": 0.18, "chips": 0.32, "chip_color": Color(0.13, 0.11, 0.1),
				"grime": 0.55, "streaks": 0.25, "snow": 0.35, "mud": 0.8, "mud_y": Vector2(0.28, 0.7), "tex_scale": 1.6}
		"paint_dark":
			p = {"tint": Color(0.15, 0.16, 0.155), "rough": 0.7, "metal": 0.2, "chips": 0.4, "chip_color": Color(0.12, 0.1, 0.09),
				"grime": 0.6, "streaks": 0.2, "snow": 0.35, "mud": 0.8, "mud_y": Vector2(0.28, 0.7), "tex_scale": 1.6}
		"black":
			p = {"tint": Color(0.05, 0.05, 0.05), "rough": 0.55, "metal": 0.3, "chips": 0.25, "chip_color": Color(0.22, 0.2, 0.18),
				"grime": 0.5, "streaks": 0.0, "snow": 0.1, "mud": 0.6, "mud_y": Vector2(0.25, 0.55), "tex_scale": 2.4}
		"alu":
			p = {"tint": Color(0.42, 0.41, 0.385), "rough": 0.5, "metal": 0.65, "chips": 0.0, "grime": 0.65, "streaks": 0.0,
				"snow": 0.1, "mud": 0.7, "mud_y": Vector2(0.2, 0.5), "bump": 0.35, "tex_scale": 2.4}
		"steel":
			p = {"tint": Color(0.36, 0.35, 0.34), "rough": 0.38, "metal": 0.8, "chips": 0.2, "chip_color": Color(0.24, 0.14, 0.08),
				"grime": 0.5, "streaks": 0.0, "snow": 0.15, "mud": 0.6, "mud_y": Vector2(0.25, 0.6), "tex_scale": 2.4}
		"rubber":
			p = {"tint": Color(0.05, 0.05, 0.05), "rough": 0.92, "metal": 0.0, "chips": 0.0, "grime": 0.25, "streaks": 0.0,
				"snow": 0.3, "mud": 0.45, "mud_y": Vector2(50.0, 51.0), "bump": 0.25, "tex_scale": 3.0}
		"leather":
			p = {"tint": Color(0.2, 0.12, 0.07), "rough": 0.75, "metal": 0.0, "chips": 0.0, "grime": 0.45, "streaks": 0.0,
				"snow": 0.3, "bump": 0.5, "tex_scale": 2.0}
		"lamp":
			var l: StandardMaterial3D = StandardMaterial3D.new()
			l.albedo_color = Color(0.92, 0.88, 0.74)
			l.roughness = 0.12
			l.emission_enabled = true
			l.emission = Color(1.0, 0.88, 0.62)
			l.emission_energy_multiplier = 0.6
			m = l
		"lamp_on":
			var lo: StandardMaterial3D = StandardMaterial3D.new()
			lo.albedo_color = Color(1.0, 0.95, 0.82)
			lo.roughness = 0.1
			lo.emission_enabled = true
			lo.emission = Color(1.0, 0.9, 0.66)
			lo.emission_energy_multiplier = 4.0
			m = lo
		"lamp_red":
			var lr: StandardMaterial3D = StandardMaterial3D.new()
			lr.albedo_color = Color(0.35, 0.03, 0.02)
			lr.roughness = 0.2
			lr.emission_enabled = true
			lr.emission = Color(0.8, 0.05, 0.02)
			lr.emission_energy_multiplier = 0.4
			m = lr
		"snow":
			var s: StandardMaterial3D = StandardMaterial3D.new()
			s.albedo_color = Color(0.86, 0.9, 0.96)
			s.roughness = 0.82
			s.vertex_color_use_as_albedo = true
			m = s
		_:
			p = {"tint": Color(0.3, 0.3, 0.3)}
	if m == null:
		p["night_lift"] = NIGHT_LIFT
		p["crosses"] = 0.0
		m = ProcKit.paint_material(p)
	_mats[key] = m
	return m


## A MeshInstance3D of part `name` with its materials.
static func instance(name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name.capitalize().replace(" ", "")
	mi.set_meta("krad_part", name)
	var mk: Array = part(name)
	mi.mesh = mk[0]
	var ks: Array = mk[1]
	for i: int in ks.size():
		mi.set_surface_override_material(i, material(str(ks[i])))
	return mi


static func part(name: String) -> Array:
	if not _cache.has(name):
		var k: ProcKit = ProcKit.new()
		match name:
			"body":
				_body(k)
			"front":
				_front(k)
			"wheel":
				_wheel(k)
			"stand":
				_stand(k)
		_cache[name] = k.commit()
	return _cache[name]


# ================================================================== helpers

## A smooth sheet both sides (a mudguard, a pannier lid): `grid` rows of points (each row the same count), its
## outside facing away from `inside(row)` (a point per row the sheet curls round), `t` thick.
static func _sheet(k: ProcKit, key: String, grid: Array, inside: Array, t: float) -> void:
	var rows: int = grid.size()
	var cols: int = (grid[0] as PackedVector3Array).size()
	var nrm: Array = []
	for r: int in rows:
		var row: PackedVector3Array = grid[r]
		var nr: PackedVector3Array = PackedVector3Array()
		for c: int in cols:
			var a: Vector3 = (grid[mini(r + 1, rows - 1)] as PackedVector3Array)[c] - (grid[maxi(r - 1, 0)] as PackedVector3Array)[c]
			var b: Vector3 = row[mini(c + 1, cols - 1)] - row[maxi(c - 1, 0)]
			var n: Vector3 = a.cross(b).normalized()
			if n.dot(row[c] - (inside[r] as Vector3)) < 0.0:
				n = -n
			nr.append(n)
		nrm.append(nr)
	for r: int in rows - 1:
		var A: PackedVector3Array = grid[r]
		var B: PackedVector3Array = grid[r + 1]
		var NA: PackedVector3Array = nrm[r]
		var NB: PackedVector3Array = nrm[r + 1]
		for c: int in cols - 1:
			k.squad(key, A[c], NA[c], A[c + 1], NA[c + 1], B[c + 1], NB[c + 1], B[c], NB[c])
			k.squad(key, A[c] - NA[c] * t, -NA[c], B[c] - NB[c] * t, -NB[c], B[c + 1] - NB[c + 1] * t, -NB[c + 1], A[c + 1] - NA[c + 1] * t, -NA[c + 1])
	# the rolled edges along the first and last column
	for c2: int in [0, cols - 1]:
		for r2: int in rows - 1:
			var p0: Vector3 = (grid[r2] as PackedVector3Array)[c2]
			var p1: Vector3 = (grid[r2 + 1] as PackedVector3Array)[c2]
			var n0: Vector3 = (nrm[r2] as PackedVector3Array)[c2]
			var n1: Vector3 = (nrm[r2 + 1] as PackedVector3Array)[c2]
			var side: Vector3 = (p0 - (grid[r2] as PackedVector3Array)[1 if c2 == 0 else cols - 2]).normalized()
			k.squad(key, p0, side, p1, side, p1 - n1 * t, side, p0 - n0 * t, side)


## A deep valanced mudguard round an axle: an arc of radius `rad` from angle a0 to a1 (degrees from straight up,
## positive toward `back`), `w` wide with skirts `skirt` deep at the sides.
static func _guard(k: ProcKit, key: String, axle: Vector3, back: float, rad: float, a0: float, a1: float, w: float, skirt: float) -> void:
	var prof: Array[Vector2] = [Vector2(-w * 0.5, -skirt), Vector2(-w * 0.5, -skirt * 0.4), Vector2(-w * 0.47, 0.0), Vector2(-w * 0.35, 0.018),
		Vector2(-w * 0.18, 0.026), Vector2(0.0, 0.028), Vector2(w * 0.18, 0.026), Vector2(w * 0.35, 0.018), Vector2(w * 0.47, 0.0),
		Vector2(w * 0.5, -skirt * 0.4), Vector2(w * 0.5, -skirt)]
	var grid: Array = []
	var ins: Array = []
	var n: int = 16
	for i: int in n + 1:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		var radial: Vector3 = Vector3(0, cos(a), sin(a) * back)
		var row: PackedVector3Array = PackedVector3Array()
		for pp: Vector2 in prof:
			row.append(axle + Vector3(pp.x, 0, 0) + radial * (rad + pp.y))
		grid.append(row)
		ins.append(axle + radial * (rad - 0.2))
	_sheet(k, key, grid, ins, 0.006)


## A coil spring from `a` to `b`: `turns` turns of wire `wire` thick round a coil `coil` across.
static func _spring(k: ProcKit, key: String, a: Vector3, b: Vector3, coil: float, wire: float, turns: float) -> void:
	var d: Vector3 = b - a
	var bs: Basis = ProcKit._look(d)
	var pts: PackedVector3Array = PackedVector3Array()
	var steps: int = int(turns * 10.0)
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var ang: float = TAU * turns * t
		pts.append(a + d * t + bs * Vector3(cos(ang), sin(ang), 0) * coil)
	k.tube(key, pts, wire, 5)


# ================================================================== the body

static func _body(k: ProcKit) -> void:
	k.shade_y = Vector2(0.0, 0.5)
	# ---- the frame: the head tube, the top tube under the tank, the double cradle round the engine, the seat tube
	# and the rigid rear stays to the back axle
	var u: Vector3 = steer_axis()
	k.cyl("paint", STEER_HEAD - u * 0.11, STEER_HEAD + u * 0.1, 0.034, 0.034, 14)
	k.cyl("steel", STEER_HEAD + u * 0.1, STEER_HEAD + u * 0.115, 0.03, 0.026, 12)   # the head's top nut
	k.tube("paint", PackedVector3Array([STEER_HEAD + u * 0.07, Vector3(0, 0.9, -0.3), Vector3(0, 0.86, 0.0), Vector3(0, 0.8, 0.17)]), 0.02, 8)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 0.085
		k.tube("paint", PackedVector3Array([STEER_HEAD - u * 0.09, Vector3(x * 0.6, 0.62, -0.47), Vector3(x, 0.3, -0.36), Vector3(x, 0.17, -0.24),
			Vector3(x, 0.15, 0.0), Vector3(x, 0.16, 0.24), Vector3(x, 0.4, 0.26), Vector3(x * 0.4, 0.78, 0.18)]), 0.018, 8)
		k.tube("paint", PackedVector3Array([Vector3(x, 0.16, 0.24), Vector3(sx * 0.105, 0.3, 0.6), REAR_AXLE + Vector3(sx * 0.105, 0.0, 0.0)]), 0.016, 8)
		k.tube("paint", PackedVector3Array([Vector3(x * 0.4, 0.76, 0.2), Vector3(sx * 0.1, 0.6, 0.45), REAR_AXLE + Vector3(sx * 0.105, 0.03, 0.0)]), 0.015, 8)
		k.bbox("paint_dark", REAR_AXLE + Vector3(sx * 0.105, 0.0, 0.0), Vector3(0.012, 0.07, 0.09), Basis.IDENTITY, 0.003)   # the dropout
	k.cyl("paint", Vector3(0, 0.8, 0.17), Vector3(0, 0.2, 0.25), 0.02, 0.02, 8)
	# ---- the flat twin: crankcase, the two finned barrels across the frame, their heads with rocker covers, the
	# gearbox behind, two carburettors, the air cleaner, the plug leads, the shaft's tube to the back wheel
	k.edge = 0.0
	k.blob("alu", Vector3(0, 0.37, -0.08), Vector3(0.12, 0.13, 0.17), Basis.IDENTITY, 0.02, 7, 12, 6, 0.3, 3.0, 0.5)
	k.bbox("alu", Vector3(0, 0.3, -0.06), Vector3(0.2, 0.06, 0.28), Basis.IDENTITY, 0.02)   # the sump
	for sx2: float in [-1.0, 1.0]:
		var bx: Vector3 = Vector3(sx2, 0, 0)
		var c0: Vector3 = Vector3(sx2 * 0.1, 0.41, -0.13)
		k.cyl("black", c0, c0 + bx * 0.2, 0.058, 0.058, 16)
		for f: int in 8:
			var fx: float = 0.035 + 0.02 * float(f)
			k.cyl("black", c0 + bx * fx, c0 + bx * (fx + 0.007), 0.088, 0.088, 16)
		var hc: Vector3 = c0 + bx * 0.235
		k.bbox("alu", hc, Vector3(0.06, 0.15, 0.17), Basis.IDENTITY, 0.018)                                    # the head
		for f2: int in 3:
			k.bbox("alu", hc + bx * (0.035 + 0.008 * float(f2)), Vector3(0.006, 0.17 - 0.02 * float(f2), 0.19 - 0.02 * float(f2)), Basis.IDENTITY, 0.002)
		k.bbox("steel", hc + bx * 0.05 + Vector3(0, 0.0, 0.0), Vector3(0.025, 0.1, 0.12), Basis.IDENTITY, 0.012)   # the rocker cover
		k.cyl("black", hc + Vector3(0, 0.08, 0.02), hc + Vector3(-sx2 * 0.06, 0.13, 0.03), 0.008, 0.008, 6)        # the plug's lead
		k.tube("black", PackedVector3Array([hc + Vector3(-sx2 * 0.06, 0.13, 0.03), Vector3(sx2 * 0.12, 0.62, -0.02), Vector3(sx2 * 0.05, 0.78, 0.02)]), 0.006, 5)
		# the carburettor behind the barrel and its pipe to the head
		var carb: Vector3 = Vector3(sx2 * 0.15, 0.47, 0.02)
		k.cyl("alu", carb + Vector3(0, -0.04, 0), carb + Vector3(0, 0.05, 0), 0.026, 0.026, 10)
		k.cyl("alu", carb, hc + Vector3(-sx2 * 0.02, 0.03, 0.05), 0.016, 0.016, 8)
		k.cyl("alu", carb, Vector3(0, 0.52, 0.12), 0.014, 0.014, 8)
		# the exhaust: out of the front of the head, down under the barrel, back along the frame to a silencer
		var ex: PackedVector3Array = PackedVector3Array([hc + Vector3(0, -0.02, -0.08), hc + Vector3(0, -0.08, -0.14), Vector3(sx2 * 0.27, 0.2, -0.2),
			Vector3(sx2 * 0.2, 0.17, -0.05), Vector3(sx2 * 0.19, 0.19, 0.22), Vector3(sx2 * 0.2, 0.24, 0.36)])
		k.tube("steel", ex, 0.021, 8)
		var s0: Vector3 = Vector3(sx2 * 0.2, 0.245, 0.34)
		var s1: Vector3 = Vector3(sx2 * 0.215, 0.3, 0.8)
		k.cyl("paint_dark", s0, s1, 0.042, 0.046, 14)
		k.cyl("paint_dark", s1, s1 + (s1 - s0).normalized() * 0.06, 0.046, 0.018, 14)
		k.cyl("steel", s1 + (s1 - s0).normalized() * 0.06, s1 + (s1 - s0).normalized() * 0.09, 0.016, 0.016, 8)
		k.beam("steel", s0.lerp(s1, 0.6) + Vector3(0, 0.03, 0), REAR_AXLE + Vector3(sx2 * 0.12, -0.03, -0.12), 0.012)   # its hanger
	k.bbox("alu", Vector3(0, 0.42, 0.13), Vector3(0.2, 0.2, 0.17), Basis.IDENTITY, 0.025)                  # the gearbox
	k.cyl("black", Vector3(0, 0.53, 0.1), Vector3(0, 0.6, 0.1), 0.06, 0.06, 14)                             # the air cleaner
	k.cyl("steel", Vector3(0, 0.6, 0.1), Vector3(0, 0.615, 0.1), 0.05, 0.02, 14)
	k.cyl("paint_dark", Vector3(0.1, 0.37, 0.22), REAR_AXLE + Vector3(0.1, 0.0, -0.08), 0.032, 0.028, 12)  # the shaft's tube
	k.blob("alu", REAR_AXLE + Vector3(0.1, 0.0, 0.0), Vector3(0.05, 0.075, 0.075), Basis.IDENTITY, 0.02, 3, 10, 5, 0.0, 2.6, 0.5)   # the bevel box
	# the kickstarter on the left, the hand shift lever on the right of the tank, the footrests
	k.cyl("steel", Vector3(-0.1, 0.44, 0.17), Vector3(-0.15, 0.44, 0.17), 0.016, 0.016, 8)
	k.beam("steel", Vector3(-0.15, 0.44, 0.17), Vector3(-0.17, 0.31, 0.33), 0.016)
	k.cyl("rubber", Vector3(-0.17, 0.31, 0.33), Vector3(-0.23, 0.31, 0.33), 0.016, 0.016, 8)
	k.beam("steel", Vector3(0.15, 0.72, -0.05), Vector3(0.18, 0.92, -0.08), 0.012)
	k.cyl("black", Vector3(0.18, 0.92, -0.08), Vector3(0.18, 0.95, -0.08), 0.018, 0.018, 8)
	for sx3: float in [-1.0, 1.0]:
		k.cyl("steel", Vector3(sx3 * 0.09, 0.27, 0.06), Vector3(sx3 * 0.2, 0.27, 0.06), 0.012, 0.012, 8)
		k.cyl("rubber", Vector3(sx3 * 0.2, 0.27, 0.06), Vector3(sx3 * 0.31, 0.27, 0.06), 0.02, 0.02, 10)
		k.cyl("steel", Vector3(sx3 * 0.31, 0.27, 0.06), Vector3(sx3 * 0.315, 0.27, 0.06), 0.022, 0.022, 10)
	# ---- the teardrop tank (lofted), its rubber knee pads, the filler cap and the instrument nacelle on top
	var tank_rows: Array = [[-0.47, 0.035, 0.03, 0.92], [-0.44, 0.085, 0.07, 0.925], [-0.38, 0.12, 0.092, 0.93], [-0.28, 0.14, 0.1, 0.928],
		[-0.16, 0.145, 0.1, 0.922], [-0.04, 0.132, 0.092, 0.912], [0.04, 0.1, 0.075, 0.9], [0.09, 0.055, 0.05, 0.89], [0.11, 0.02, 0.02, 0.885]]
	var rings: Array = []
	for tr: Array in tank_rows:
		rings.append(ProcKit.superellipse(Vector3(0, float(tr[3]), float(tr[0])), Vector3.RIGHT, Vector3.UP, float(tr[1]), float(tr[2]), 2.5, 20))
	k.loft("paint", rings)
	for sx4: float in [-1.0, 1.0]:
		k.blob("rubber", Vector3(sx4 * 0.135, 0.905, -0.12), Vector3(0.012, 0.045, 0.075), Basis(Vector3.UP, sx4 * 0.12), 0.0, 4, 10, 4, 0.0, 3.0, 0.6)
		k.beam("steel", Vector3(sx4 * 0.143, 0.885, -0.43), Vector3(sx4 * 0.148, 0.88, 0.05), 0.006)        # the tank's seam band
	k.cyl("steel", Vector3(0, 1.02, -0.3), Vector3(0, 1.04, -0.3), 0.036, 0.03, 14)                           # the filler cap
	k.blob("black", Vector3(0, 1.022, -0.14), Vector3(0.05, 0.02, 0.07), Basis.IDENTITY, 0.0, 5, 12, 4, 0.5, 2.6, 0.4)   # the nacelle
	k.cyl("lamp", Vector3(0, 1.035, -0.155), Vector3(0, 1.043, -0.155), 0.022, 0.022, 12)                   # the speedometer's glass
	# ---- the sprung solo saddle: the leather pan, its nose on the top tube, two coil springs at the back
	var seat_rows: Array = [[0.04, 0.035, 0.022, 0.86], [0.1, 0.07, 0.03, 0.87], [0.18, 0.12, 0.036, 0.875], [0.26, 0.145, 0.038, 0.872],
		[0.32, 0.13, 0.034, 0.866], [0.35, 0.08, 0.025, 0.862]]
	var srings: Array = []
	for sr: Array in seat_rows:
		srings.append(ProcKit.superellipse(Vector3(0, float(sr[3]), float(sr[0])), Vector3.RIGHT, Vector3.UP, float(sr[1]), float(sr[2]), 3.2, 18))
	k.loft("leather", srings)
	k.cyl("steel", Vector3(0, 0.83, 0.06), Vector3(0, 0.82, 0.0), 0.012, 0.012, 8)                           # the nose's pivot
	k.tube("steel", PackedVector3Array([Vector3(-0.13, 0.835, 0.3), Vector3(-0.1, 0.84, 0.12), Vector3(0, 0.84, 0.04), Vector3(0.1, 0.84, 0.12), Vector3(0.13, 0.835, 0.3)]), 0.007, 5)
	for sx5: float in [-1.0, 1.0]:
		_spring(k, "steel", Vector3(sx5 * 0.1, 0.66, 0.31), Vector3(sx5 * 0.1, 0.83, 0.3), 0.022, 0.005, 6.0)
		k.cyl("steel", Vector3(sx5 * 0.1, 0.62, 0.31), Vector3(sx5 * 0.1, 0.66, 0.31), 0.01, 0.01, 6)
	# ---- the rear mudguard, the luggage rack on it, two steel panniers, the blackout tail lamp
	_guard(k, "paint", REAR_AXLE, 1.0, 0.405, -55.0, 118.0, 0.17, 0.07)
	for sx6: float in [-1.0, 1.0]:
		k.beam("steel", REAR_AXLE + Vector3(sx6 * 0.09, 0.0, 0.0), REAR_AXLE + Vector3(sx6 * 0.09, 0.39, 0.12), 0.01)   # the guard's stays
		k.tube("steel", PackedVector3Array([Vector3(sx6 * 0.12, 0.79, 0.4), Vector3(sx6 * 0.12, 0.8, 0.92), Vector3(sx6 * 0.12, 0.72, 1.0)]), 0.011, 6)
		k.beam("steel", Vector3(sx6 * 0.12, 0.79, 0.62), REAR_AXLE + Vector3(sx6 * 0.11, 0.03, 0.0), 0.012)
		# the pannier: a steel box with a lid, its strap and buckle
		var pc: Vector3 = Vector3(sx6 * 0.245, 0.6, 0.68)
		k.bbox("paint_dark", pc, Vector3(0.13, 0.27, 0.34), Basis.IDENTITY, 0.02)
		k.bbox("paint", pc + Vector3(0, 0.145, 0), Vector3(0.145, 0.035, 0.355), Basis.IDENTITY, 0.012)
		k.bbox("leather", pc + Vector3(sx6 * 0.067, 0.03, 0.0), Vector3(0.006, 0.26, 0.035), Basis.IDENTITY, 0.002)
		k.bbox("steel", pc + Vector3(sx6 * 0.071, -0.02, 0.0), Vector3(0.006, 0.03, 0.03), Basis.IDENTITY, 0.002)
		k.beam("steel", pc + Vector3(-sx6 * 0.066, 0.08, -0.12), Vector3(sx6 * 0.12, 0.79, 0.56), 0.009)
	for cz: float in [0.5, 0.68, 0.86]:
		k.beam("steel", Vector3(-0.12, 0.795, cz), Vector3(0.12, 0.795, cz), 0.01)
	k.bbox("black", TAIL_LAMP, Vector3(0.07, 0.06, 0.05), Basis.IDENTITY, 0.01)
	k.bbox("lamp_red", TAIL_LAMP + Vector3(0, 0.0, 0.027), Vector3(0.05, 0.012, 0.006), Basis.IDENTITY, 0.002)
	k.beam("black", TAIL_LAMP + Vector3(0, -0.03, -0.02), Vector3(0, 0.6, 1.0), 0.01)
	# ---- the battery and tool box on the left under the saddle
	k.bbox("paint_dark", Vector3(-0.17, 0.66, 0.22), Vector3(0.09, 0.14, 0.17), Basis.IDENTITY, 0.012)
	k.bbox("steel", Vector3(-0.218, 0.66, 0.22), Vector3(0.006, 0.03, 0.08), Basis.IDENTITY, 0.002)
	# ---- a little snow on the panniers' lids and the rack
	for sx7: float in [-1.0, 1.0]:
		k.blob("snow", Vector3(sx7 * 0.245, 0.78, 0.7), Vector3(0.055, 0.012, 0.13), Basis.IDENTITY, 0.25, 11 + int(sx7), 10, 3, 0.6)
	k.shade_y = Vector2(-1000.0, -999.0)


# ================================================================== what turns with the bars

static func _front(k: ProcKit) -> void:
	var u: Vector3 = steer_axis()
	var f: Vector3 = Vector3.RIGHT.cross(u).normalized() * -1.0   # forward across the axis (-Z, a little up)
	# ---- the girder fork: on each side a front and a rear blade parallel to the steering axis, braced between,
	# the front blades carrying the axle; the top and bottom links to the head; the central spring in front
	var top_y: float = 1.0
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 0.09
		var fa: Vector3 = FRONT_AXLE + Vector3(x, 0, 0)
		var ft: Vector3 = fa + u * ((top_y - FRONT_AXLE.y) / u.y)
		var ra: Vector3 = fa + u * 0.1 - f * 0.065
		var rt: Vector3 = ft - f * 0.065
		k.beam("paint", fa, ft, 0.016, 0.03)
		k.beam("paint", ra, rt, 0.014, 0.022)
		for b: int in 4:
			var t0: float = 0.15 + 0.2 * float(b)
			var t1: float = t0 + 0.2
			k.beam("paint", fa.lerp(ft, t0), ra.lerp(rt, t1 - 0.05), 0.01, 0.006)
		k.bbox("paint_dark", fa, Vector3(0.02, 0.05, 0.05), Basis.IDENTITY, 0.006)                             # the axle's clamp
		k.cyl("steel", fa + Vector3(sx * 0.012, 0, 0), fa + Vector3(sx * 0.025, 0, 0), 0.016, 0.016, 6)        # the axle nut
	var ft_l: Vector3 = FRONT_AXLE + Vector3(-0.09, 0, 0) + u * ((top_y - FRONT_AXLE.y) / u.y)
	var ft_r: Vector3 = Vector3(-ft_l.x, ft_l.y, ft_l.z)
	var bot_t: float = 0.72
	var fb_l: Vector3 = (FRONT_AXLE + Vector3(-0.09, 0, 0)).lerp(ft_l, bot_t)
	var fb_r: Vector3 = Vector3(-fb_l.x, fb_l.y, fb_l.z)
	for pair: Array in [[ft_l, ft_r, STEER_HEAD + u * 0.1], [fb_l, fb_r, STEER_HEAD - u * 0.1]]:
		var la: Vector3 = pair[0]
		var lb: Vector3 = pair[1]
		var hd: Vector3 = pair[2]
		k.bbox("paint_dark", (la + lb) * 0.5 - f * 0.02, Vector3(0.21, 0.03, 0.05), Basis.IDENTITY, 0.008)
		k.beam("paint_dark", (la + lb) * 0.5 - f * 0.03, hd, 0.05, 0.026)
		k.cyl("steel", hd + Vector3(-0.045, 0, 0), hd + Vector3(0.045, 0, 0), 0.014, 0.014, 8)                   # the link's spindle
	var sp0: Vector3 = (fb_l + fb_r) * 0.5 + f * 0.035
	var sp1: Vector3 = (ft_l + ft_r) * 0.5 + f * 0.035 - u * 0.03
	_spring(k, "steel", sp0, sp1, 0.03, 0.006, 7.0)
	k.cyl("paint_dark", sp0 - u * 0.02, sp0 + u * 0.01, 0.036, 0.036, 10)
	k.cyl("paint_dark", sp1 - u * 0.01, sp1 + u * 0.02, 0.036, 0.036, 10)
	# the friction damper's star knob on top of the head
	k.cyl("black", STEER_HEAD + u * 0.12, STEER_HEAD + u * 0.16, 0.012, 0.012, 6)
	k.cyl("black", STEER_HEAD + u * 0.16, STEER_HEAD + u * 0.18, 0.03, 0.03, 6)
	# ---- the handlebar: a wide swept bar in its clamp, rubber grips, the levers, the cables
	var bar: PackedVector3Array = PackedVector3Array([GRIP_L + Vector3(-0.055, 0.004, 0.02), GRIP_L + Vector3(0.06, -0.006, -0.02),
		Vector3(-0.17, 1.03, -0.37), Vector3(-0.06, 1.015, -0.39), Vector3(0.06, 1.015, -0.39), Vector3(0.17, 1.03, -0.37),
		GRIP_R + Vector3(-0.06, -0.006, -0.02), GRIP_R + Vector3(0.055, 0.004, 0.02)])
	k.tube("steel", bar, 0.012, 8)
	k.bbox("paint_dark", Vector3(0, 1.012, -0.39), Vector3(0.08, 0.03, 0.04), Basis.IDENTITY, 0.008)
	k.beam("paint_dark", Vector3(0, 1.0, -0.39), STEER_HEAD + u * 0.13, 0.03)
	for g: Vector3 in [GRIP_L, GRIP_R]:
		var sg: float = signf(g.x)
		k.cyl("rubber", g + Vector3(-sg * 0.055, 0, 0.012), g + Vector3(sg * 0.055, 0.004, 0.02), 0.019, 0.019, 10)
		k.cyl("rubber", g + Vector3(sg * 0.055, 0.004, 0.02), g + Vector3(sg * 0.06, 0.004, 0.021), 0.021, 0.016, 10)
		var piv: Vector3 = g + Vector3(-sg * 0.075, 0.0, -0.01)
		k.cyl("black", piv + Vector3(0, -0.012, 0), piv + Vector3(0, 0.012, 0), 0.014, 0.014, 8)
		k.tube("steel", PackedVector3Array([piv, piv + Vector3(sg * 0.06, -0.005, -0.06), piv + Vector3(sg * 0.13, -0.012, -0.05)]), 0.006, 5)   # the lever
		k.tube("black", PackedVector3Array([piv + Vector3(0, 0.0, 0.0), Vector3(sg * 0.12, 0.98, -0.33), Vector3(sg * 0.06, 0.9, -0.38), Vector3(sg * 0.07, 0.62, -0.5)]), 0.004, 4)   # its cable
	# ---- the headlamp: a deep shell on brackets from the fork, its lens (lit), the bright rim, the blackout visor
	var lamp_back: Vector3 = LAMP_LENS + Vector3(0, 0, 0.13)
	k.lathe("paint", lamp_back, Vector3(0, 0, -1), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.008), Vector2(0.08, 0.03), Vector2(0.095, 0.065),
		Vector2(0.1, 0.1), Vector2(0.1, 0.122)]), 18)
	k.ring("steel", LAMP_LENS + Vector3(0, 0, 0.012), LAMP_LENS + Vector3(0, 0, -0.006), 0.106, 0.088, 20)
	k.cyl("lamp", LAMP_LENS + Vector3(0, 0, 0.01), LAMP_LENS + Vector3(0, 0, -0.002), 0.09, 0.09, 20)
	var vis: Basis = Basis(Vector3.RIGHT, deg_to_rad(-12.0))
	k.bbox("paint_dark", LAMP_LENS + Vector3(0, 0.1, -0.04), Vector3(0.2, 0.008, 0.1), vis, 0.003)              # the visor over the top
	for sx2: float in [-1.0, 1.0]:
		k.bbox("paint_dark", LAMP_LENS + Vector3(sx2 * 0.1, 0.06, -0.04), Vector3(0.006, 0.07, 0.09), vis, 0.002)
		var blade: Vector3 = (FRONT_AXLE + Vector3(sx2 * 0.09, 0, 0)).lerp(ft_l if sx2 < 0.0 else ft_r, 0.9)
		k.beam("paint_dark", LAMP_LENS + Vector3(sx2 * 0.098, 0.0, 0.07), blade, 0.012)
		k.cyl("steel", LAMP_LENS + Vector3(sx2 * 0.1, 0.0, 0.07), LAMP_LENS + Vector3(sx2 * 0.115, 0.0, 0.07), 0.014, 0.014, 6)
	k.cyl("black", LAMP_LENS + Vector3(0.0, -0.14, 0.06), LAMP_LENS + Vector3(0.0, -0.14, 0.03), 0.04, 0.045, 12)   # the horn
	k.beam("black", LAMP_LENS + Vector3(0, -0.14, 0.07), fb_l.lerp(fb_r, 0.5) + f * 0.05, 0.01)
	# ---- the front mudguard with its stays to the fork
	_guard(k, "paint", FRONT_AXLE, -1.0, 0.4, -38.0, 112.0, 0.15, 0.06)
	for sx3: float in [-1.0, 1.0]:
		k.tube("steel", PackedVector3Array([FRONT_AXLE + Vector3(sx3 * 0.09, 0.0, 0.0), FRONT_AXLE + Vector3(sx3 * 0.082, 0.3, -0.25),
			FRONT_AXLE + Vector3(sx3 * 0.082, 0.39, -0.08)]), 0.006, 5)
		k.beam("steel", FRONT_AXLE + Vector3(sx3 * 0.09, 0.02, 0.0), FRONT_AXLE + Vector3(sx3 * 0.082, 0.0, 0.4), 0.008)


# ================================================================== the wheel and the stand

static func _wheel(k: ProcKit) -> void:
	# the tyre: a fat section turned round the axle, a raised tread band of lugs, the snow and mud in it
	var prof: PackedVector2Array = PackedVector2Array()
	var rc: float = WHEEL_R - 0.056
	for i: int in 17:
		var a: float = TAU * float(i) / 16.0
		prof.append(Vector2(rc + 0.056 * cos(a), 0.06 * sin(a)))
	k.lathe("rubber", Vector3.ZERO, Vector3.RIGHT, prof, 28)
	for j: int in 28:
		var ang: float = TAU * (float(j) + 0.5) / 28.0
		var dir: Vector3 = Vector3(0, cos(ang), sin(ang))
		for sx: float in [-1.0, 1.0]:
			k.box("rubber", Vector3(sx * 0.022, 0, 0) + dir * (WHEEL_R - 0.002), Vector3(0.028, 0.01, 0.022), Basis(Vector3.RIGHT, ang + (0.25 * sx)))
	# the rim (a channel), the hub with the brake drum on its left, the spokes crossing between the flanges and the rim
	k.ring("steel", Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), rc - 0.035, rc - 0.05, 28)
	k.ring("paint_dark", Vector3(-0.033, 0, 0), Vector3(-0.026, 0, 0), rc - 0.02, rc - 0.05, 28)
	k.ring("paint_dark", Vector3(0.026, 0, 0), Vector3(0.033, 0, 0), rc - 0.02, rc - 0.05, 28)
	k.cyl("alu", Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.045, 0.045, 14)
	k.cyl("alu", Vector3(-0.075, 0, 0), Vector3(-0.045, 0, 0), 0.095, 0.095, 18)                                   # the drum
	for r2: int in 6:
		var a2: float = TAU * float(r2) / 6.0
		k.box("alu", Vector3(-0.06, cos(a2) * 0.07, sin(a2) * 0.07), Vector3(0.03, 0.012, 0.03), Basis(Vector3.RIGHT, a2))   # its ribs
	k.cyl("steel", Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.012, 0.012, 8)                                     # the spindle
	var n: int = 24
	for s: int in n:
		var side: float = -1.0 if s % 2 == 0 else 1.0
		var a3: float = TAU * float(s) / float(n)
		var a4: float = a3 + 0.28 * (1.0 if (s >> 1) % 2 == 0 else -1.0)
		var hub: Vector3 = Vector3(side * 0.04, cos(a3) * 0.04, sin(a3) * 0.04)
		var rim: Vector3 = Vector3(side * 0.006, cos(a4) * (rc - 0.05), sin(a4) * (rc - 0.05))
		k.beam("steel", hub, rim, 0.0045)


static func _stand(k: ProcKit) -> void:
	k.cyl("steel", Vector3(-0.015, 0, 0), Vector3(0.015, 0, 0), 0.016, 0.016, 8)
	k.beam("paint_dark", Vector3(0, -0.005, 0), Vector3(0, -0.24, 0.0), 0.02, 0.014)
	k.bbox("paint_dark", Vector3(0, -0.252, 0.0), Vector3(0.04, 0.012, 0.06), Basis.IDENTITY, 0.004)   # the foot
	k.cyl("steel", Vector3(0, -0.04, 0), Vector3(0, -0.04, -0.05), 0.006, 0.006, 5)                    # the tang
