extends RefCounted
## Crossroads. The brick soffit is the underside of the existing snow slab.
## Rendering uses individual nosed stone treads. Navigation and player physics
## share a continuous ramp for each run, including the two landings at -3.2.

const FLOOR := -4.4
# Five extra 25 cm voxel rows under the old -3.7 m foundations. Round
# down by one float32 step so Recast still puts the other cellars on
# the same side of the voxel boundary at -3.20 m.
const FOUNDATION := FLOOR - 0.5500005
const DAIS := FLOOR + 0.30
const WING := 29.5
const GATE := Vector2(30.05, 32.25)
const MID := (GATE.x + GATE.y) * 0.5
const PIERS := [Vector2(38.25, 33.25), Vector2(47.75, 33.25), Vector2(38.25, 40.8), Vector2(47.75, 40.8)]


static func service_wing(m) -> void:
	var geo: Node3D = m.geo
	m.box(geo, "ServiceFloor", Vector3(WING - 0.15, FOUNDATION, 37.15), Vector3(34, FLOOR, 43.15), "cellar_floor").set_meta("surface", "stone")
	m.box(geo, "ServiceRoof", Vector3(WING - 0.15, -0.2, 37.15), Vector3(33.85, -0.04, 43.15), "brick_cellar")
	m.box(geo, "ServiceSnow", Vector3(WING - 0.15, -0.04, 37.15), Vector3(33.85, 0.0, 43.15), "snow").set_meta("surface", "snow")
	m.wall_x("ServiceEnd", 43.0, WING - 0.15, 33.85, FLOOR, -0.2, [], "cellar_stone")
	m.wall_z("ServiceSide", WING, 37.15, 42.85, FLOOR, -0.2, [], "brick_cellar")
	m.box(geo, "ServiceApron", Vector3(WING - 0.15, FLOOR, 37.0), Vector3(33.85, -3.2, 37.35), "cellar_stone")
	m.ramp_z("ServiceStairs", 29.65, 32.65, 40.35, 37.35, FLOOR, -3.2)
	m._stair_dressing.pop_back()
	m.box(geo, "ServiceChase", Vector3(32.65, FLOOR, 37.15), Vector3(33.85, -0.2, 40.22), "brick_cellar")


## Keep the infill, boarding and clue on one removable wall piece. The map's
## static batches must leave a clear opening when the passage is discovered.
static func panel(m) -> void:
	var body: Node3D = m.box(m.geo, "DynTunnelPanel", Vector3(35.55, FLOOR, 42.85), Vector3(37.55, FLOOR + 2.45, 43.15), "brick_cellar")
	var g := Props.group(body, "BoardedOpening", Vector3(0, -1.225, -0.15))
	for side: float in [-1.0, 1.0]:
		Props.obox(g, Vector3(side * 0.81, 1.21, -0.022), Vector3(0.1, 2.42, 0.047), "beam")
	for row: Vector2 in [Vector2(0.42, -4), Vector2(0.68, -5), Vector2(1.45, 3), Vector2(2.1, -2)]:
		Props.obox(g, Vector3(0, row.x, -0.065), Vector3(1.93, 0.2, 0.045), "beam", Vector3(0, 0, row.y))
		for side: float in [-1.0, 1.0]:
			var head := Vector3(side * 0.81, row.x + side * 0.81 * tan(deg_to_rad(row.y)), -0.09)
			Props.cyl(g, head, 0.019, 0.017, "iron", Vector3(90, 0, 0))
	Props.obox(g, Vector3(0, 1.45, -0.1), Vector3(1.12, 0.31, 0.032), "iron")
	Props.stencil(g, Vector3(0, 1.46, -0.117), 0, "HINTER DER WAND", 32, Color("f3dda6"), 0.00335)
	Props.bake(g)
	for mi: Node in body.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("keep", true)


static func solids(m) -> void:
	var geo: Node3D = m.geo
	m.box(geo, "DynamoLanding", Vector3(34.15, FLOOR, 34.1), Vector3(34.45, -3.2, 36.7), "cellar_stone")
	m.ramp_x("DynamoStairs", 34.1, 36.7, 37.45, 34.45, FLOOR, -3.2)
	for z: float in [33.93, 36.7]:
		# Low brick parapets separate the stair nav polys from the side aisles.
		m.box(geo, "StairCheek", Vector3(34.15, FLOOR, z), Vector3(37.45, -3.02, z + 0.17), "brick_cellar").set_meta("no_mantle", true)
	for i: int in 2:
		var y := FLOOR + 0.15 * i
		var tread: Node3D = m.box(geo, "ForgeDais", Vector3(39.3 + i * 0.38, y, 31.15), Vector3(44.7 - i * 0.38, y + 0.15, 34.92 - i * 0.38),
			"cellar_stone")
		tread.set_meta("surface", "stone")
		# Extend the foot of each riser by one tread on all three approaches.
		# A square lip stops the bot capsule even though the baked walk is clear.
		var cs := tread.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
		var half := (cs.shape as BoxShape3D).size * 0.5
		var hull := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for up in [-1,1]:
			var reach := 0.38 if up < 0 else 0.0
			for fore in [-1,1]:
				for side in [-1,1]:
					points.append(Vector3(side*(half.x+reach), up*half.y, fore*half.z+maxi(0,fore)*reach))
		hull.points = points
		cs.shape = hull
	for c: Vector2 in PIERS:
		m.box(geo, "DynamoPost", Vector3(c.x - 0.21, FLOOR, c.y - 0.21), Vector3(c.x + 0.21, -0.2, c.y + 0.21), "beam")
	# Keep the workstations against the walls. Collision boxes include the
	# front edges of the shelves and the lip of each crate.
	for row: Array in [
		["CooperRack", 35.7, 31.15, 37.45, 31.58, 2.35],
		["CooperKegs", 35.71, 31.58, 37.41, 32.45, 1.0],
		["CoalBench", 49.12, 36.06, 49.85, 38.54, 0.9],
		["ToolRack", 49.48, 36.06, 49.85, 38.54, 2.35],
		["CellarStores", 49.0, 40.85, 49.85, 42.8, 1.42],
		["DynamoKegs", 44.92, 41.95, 47.44, 42.85, 1.02],
	]:
		m.box(geo, row[0], Vector3(row[1], FLOOR, row[2]), Vector3(row[3], FLOOR + float(row[5]), row[4]), "furniture", true, false).set_meta("no_mantle", true)


static func _stairs(g: Node3D, base: Vector3, yaw: float, width: float, height: float, run: float, count: int) -> void:
	var a := Props.group(g, "StoneFlight", base, yaw)
	var half := width * 0.5
	var tread := run / count
	for i: int in count:
		var z := i * tread
		var y := -height * (i + 0.5) / count
		Props.block(a, Vector3(-half, -height - 0.02, z), Vector3(half, y, z + tread), "cellar_stone")
		Props.block(a, Vector3(-half, y - 0.047, z + tread - 0.066), Vector3(half, y + 0.005, z + tread + 0.012), "brass")
		for s: float in [-1, 1]:
			Props.obox(a, Vector3(s * (half - 0.16), y + 0.006, z + tread * 0.5), Vector3(0.16, 0.01, 0.045), "paint_cream")
	for s: float in [-1, 1]:
		var start := Vector3(s * (half - 0.084), 0.94, 0)
		var end := start + Vector3(0, -height, run)
		Props.strut(a, start, end, 0.083, "beam")
		Props.strut(a, start - Vector3.UP * 0.31, end - Vector3.UP * 0.31, 0.038, "iron", true)
		for i: int in count + 1:
			var pos := start.lerp(end, float(i) / count)
			var newel := i == 0 or i == count
			Props.strut(a, pos, pos - Vector3.UP * 1.02, 0.108 if newel else 0.039, "beam" if newel else "iron")
			if newel:
				Props.cyl(a, pos + Vector3.UP * 0.05, 0.085, 0.072, "brass")
				Props.ball(a, pos + Vector3.UP * 0.12, Vector3.ONE * 0.073, "brass")


static func inn_stairs(g: Node3D) -> void:
	_stairs(g, Vector3(26, 0, 13), 0.0, 3.7, 3.2, 6.0, 18)
	for z: float in [12.8, 15.7, 18.5]:
		var floor_y := -3.2 * clampf((z - 13) / 6.0, 0, 1)
		Props.block(g, Vector3(24.15, 2.75, z - 0.14), Vector3(27.85, 3.0, z + 0.14), "beam")
		for x: float in [24.21, 27.79]:
			Props.block(g, Vector3(x - 0.06, floor_y, z - 0.125), Vector3(x + 0.06, 2.8, z + 0.125), "beam")
			Props.strut(g, Vector3(x, 2.02, z), Vector3(lerpf(x, 26, 0.43), 2.78, z), 0.127, "beam")
			Props.obox(g, Vector3(x, floor_y + 1.08, z), Vector3(0.145, 0.122, 0.277), "iron")
	Props.lantern(g, Vector3(26.0, 1.64, 14.75), 2.95)
	Props.wall_lamp(g, Vector3(26.0, 0.65, 18.82), 0)
	Props.obox(g, Vector3(26.0, 0.01, 18.78), Vector3(2.75, 0.62, 0.1), "beam")
	Props.obox(g, Vector3(26.0, 0.01, 18.713), Vector3(2.62, 0.523, 0.052), "enamel_green")
	Props.stencil(g, Vector3(26, 0.08, 18.68), 0, "KELLER", 54, Color("ffeaca"), 0.0048)
	Props.stencil(g, Vector3(26, -0.125, 18.68), 0, "DYNAMO    /    CRUCIBLE", 29, Color("edc879"), 0.0037)
	for x: float in [24.33, 27.67]:
		Props.pipe(g, Vector3(x, 2.46, 11.15), Vector3(x, 2.46, 17.86), 0.047, "copper")
		Props.pipe(g, Vector3(x, 2.46, 17.86), Vector3(x, -0.94, 17.86), 0.047, "copper")
		Props.pipe(g, Vector3(x, -0.94, 17.86), Vector3(x, -0.94, 19.68), 0.047, "copper")


static func dress(m, g: Node3D, motor: Rect2) -> void:
	_stairs(g, Vector3(34.45, -3.2, 35.4), 90, 2.6, 1.2, 3, 7)
	_stairs(g, Vector3(MID, -3.2, 37.35), 0, 3.0, 1.2, 3, 7)
	m._cellar_sign(g, Vector3(MID, -1.01, 42.81), 0.0, "<  CRUCIBLE", "enamel_green")
	m._cellar_sign(g, Vector3(34.204, -1.24, 41.5), -90.0, "LAGER  II", "red_paint")
	for z: float in [38.03, 39.86, 42.24]:
		Props.block(g, Vector3(29.65, -0.46, z - 0.11), Vector3(33.85, -0.2, z + 0.11), "beam")
	Props.pipe(g, Vector3(29.78, -0.75, 37.2), Vector3(29.78, -0.75, 42.73), 0.057, "iron")
	Props.pipe(g, Vector3(29.78, -0.75, 42.73), Vector3(33.88, -0.75, 42.73), 0.057, "iron")
	for c: Vector2 in PIERS:
		for y: float in [FLOOR + 0.18, FLOOR + 0.42, -0.76, -0.56]:
			Props.obox(g, Vector3(c.x, y, c.y), Vector3(0.46, 0.095, 0.46), "iron")
			for side: float in [-1, 1]:
				Props.cyl(g, Vector3(c.x, y, c.y + side * 0.232), 0.029, 0.028, "brass", Vector3(90, 0, 0))
		for x: float in [-1.12, 1.12]:
			Props.strut(g, Vector3(c.x, -1.45, c.y), Vector3(c.x + x, -0.477, c.y), 0.164, "beam")
	for z: float in [33.25, 36.05, 38.9, 40.8]:
		Props.obox(g, Vector3(42, -0.345, z), Vector3(15.7, 0.29, 0.26), "beam")
	for x: float in [38.25, 47.75]:
		Props.obox(g, Vector3(x, -0.454, 37), Vector3(0.25, 0.258, 11.7), "beam")
		m._arch(g, Vector3(x, -1.47, 33.25), Vector3(x, -1.47, 40.8), 0.83, 16, 0.31, 0.235)
	# The fan of three brick bays frames the machine from the entry.
	for x: float in [36.9, 42, 47.1]:
		m._arch(g, Vector3(x - 2.43, -1.3, 31.32), Vector3(x + 2.43, -1.3, 31.32), 0.87, 13, 0.315, 0.229)
	for i: int in 2:
		var x := 39.3 + i * 0.38
		var y := FLOOR + (i + 1) * 0.15
		var z := 34.92 - i * 0.38
		Props.block(g, Vector3(x, y - 0.058, z - 0.058), Vector3(84.0 - x, y + 0.008, z + 0.01), "brass")
		for a: float in [x, 84.0 - x]:
			Props.obox(g, Vector3(a, y - 0.029, (31.155 + z) * 0.5), Vector3(0.048, 0.067, z - 31.155), "brass")
	for side: float in [-1, 1]:
		var x := 42 + 1.78 * side
		Props.pipe(g, Vector3(x, DAIS, 31.45), Vector3(x, -0.75, 31.45), 0.095, "copper")
		Props.pipe(g, Vector3(x, -0.75, 31.45), Vector3(x, -0.75, 32.12), 0.095, "copper")
		Props.gauge(g, Vector3(x, DAIS + 1.91, 31.534), 180, 0.147)
		Props.valve_wheel(g, Vector3(x, DAIS + 1.33, 31.578), 180, 0.19)
		for y: float in [DAIS + 0.3, DAIS + 2.61]:
			Props.cyl(g, Vector3(x, y, 31.45), 0.139, 0.114, "iron")
	# Feed and return lines visibly trace the high route back to the alternator.
	var c := motor.get_center()
	for i: int in 2:
		var x := c.x + 0.45 + i * 0.34
		var z := c.y + 0.15 * i
		var y := -0.81 - i * 0.19
		var pipe := "copper" if i == 0 else "iron"
		var run := [Vector3(x, FLOOR + 0.87, z), Vector3(x, y, z), Vector3(43.78 + i * 0.14, y, z), Vector3(43.78 + i * 0.14, y, 32.12), Vector3(40.22, y, 32.12)]
		for j: int in run.size() - 1:
			Props.pipe(g, run[j], run[j + 1], 0.059, pipe)
	for j: int in 4:
		var bracket := Vector3(c.x + 0.45, FLOOR + 1.26 + j * 0.48, c.y)
		Props.strut(g, bracket, bracket + Vector3(0.34, 0, 0.15), 0.038, "iron")
	for x: float in [40.22, 43.78]:
		Props.cable(g, Vector3(x, -0.85, 32.12), Vector3(42, -0.53, 34.16), 0.32, 0.029, 8)
		Props.pipe(g, Vector3(x, -0.95, 32.12), Vector3(42 + signf(x - 42) * 0.65, DAIS + 2.16, 32.12), 0.056, "copper")
	for side: float in [-1, 1]:
		for i: int in 10:
			Props._noshadow(Props.obox(g, Vector3(c.x - 1.35 + i * 0.3, FLOOR + 0.012, c.y + side * 0.79), Vector3(0.13, 0.006, 0.26), "yellow_paint", Vector3(0, side * 36, 0)))
		Props.gauge(g, Vector3(c.x + 0.7, FLOOR + 1.18, c.y + side * 0.119), 180 if side > 0 else 0, 0.126)
		Props.pipe(g, Vector3(c.x + 0.7, FLOOR + 1.18, c.y + side * 0.119), Vector3(c.x + 0.7, FLOOR + 0.86, c.y + side * 0.119), 0.044, "iron")
	Props.shelves(g, Vector3(36.575, FLOOR, 31.16), 180, 1.67, 2.12, 0.4, 4, 531)
	for i: int in 2:
		m._lib_barrel(Vector3(36.15 + i * 0.85, FLOOR, 32.01), i * 43.0, 0.399, 1.0)
	for i: int in 3:
		m._lib_barrel(Vector3(45.34 + i * 0.835, FLOOR, 42.4), 22.0 * i, 0.403, 1.02)
	Props.workbench(g, Vector3(49.48, FLOOR, 37.3), 90, 2.42, 0.7)
	Props.shelves(g, Vector3(49.84, FLOOR + 1.12, 37.3), 90, 2.32, 1.04, 0.32, 2, 533)
	for z: float in [41.35, 42.29]:
		Props.crate(g, Vector3(49.42, FLOOR, z), 0.809, 90)
		Props.crate(g, Vector3(49.43, FLOOR + 0.81, z), 0.598, 85.0)
	Props.cobweb(g, Vector3(34.15, -0.21, 31.15), 0, 1.1)
	Props.puddle(g, Vector3(39.0, FLOOR, 39.08), 1.43, 0.65, -25.0)
