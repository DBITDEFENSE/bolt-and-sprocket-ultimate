extends RefCounted
## Crossroads Inn. All positions are in the map generator's local space.
## Solid roof surfaces are installed after both navigation bakes. The joinery,
## soft furnishings and fixtures go through the same spatial batches as the inn.

const PITCH_RISE := 3.05
const COLD := Color(0.42, 0.66, 1.0)
const AMBER := Color(1.0, 0.54, 0.23)
const IVORY := Color(0.96, 0.83, 0.57)


static func build_roof(m) -> void:
	var e: float = m.ATT_TOP
	var slope := atan2(PITCH_RISE, 5.0)
	var span := Vector3(12.15, 0.10, Vector2(5.0, PITCH_RISE).length() * 0.5 + 0.12)
	for side: float in [-1.0, 1.0]:
		var mid := Vector3(12.0, e + PITCH_RISE * 0.5, 5.0 + side * 2.5)
		var panel: Node3D = m.box(m.geo, "AttRoofNorth" if side < 0 else "AttRoofSouth", mid - span, mid + span, "planks")
		panel.rotation.x = side * slope
	# A continuous triangular end behind the existing outside weatherboards.
	for x: float in [0.0, 24.0]:
		var end := StaticBody3D.new()
		end.name = "AttGable"
		end.position = Vector3(x, e - 0.02, 5)
		m.geo.add_child(end, true)
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for dx: float in [-0.15, 0.15]:
			points.append_array([Vector3(dx, 0, -5.15), Vector3(dx, 0, 5.15), Vector3(dx, PITCH_RISE + 0.12, 0)])
		shape.points = points
		cs.shape = shape
		end.add_child(cs)
		Props.prism(end, Vector3(0, (PITCH_RISE + 0.12) / 2, 0), Vector3(10.3, PITCH_RISE + 0.12, 0.3), "planks", Vector3(0, 90, 0))


static func trusses(g: Node3D, e: float) -> void:
	var roof := Props.group(g, "KingPostRoof", Vector3(0, e, 5))
	for x: float in [2, 6, 10, 14, 18, 22]:
		Props.obox(roof, Vector3(x, -0.29, 0), Vector3(0.22, 0.26, 9.8), "beam")
		Props.obox(roof, Vector3(x, 1.22, 0), Vector3(0.20, 3.15, 0.2), "beam")
		for side: float in [-1, 1]:
			Props.strut(roof, Vector3(x, -0.25, 4.86 * side), Vector3(x, 2.8, 0), 0.22, "beam")
			Props.strut(roof, Vector3(x, -0.18, 0), Vector3(x, 1.28, 2.4 * side), 0.14, "pine")
			if x != 18 or side > 0:  # keep the north wall interaction clear
				Props.strut(roof, Vector3(x, -0.96, 4.84 * side), Vector3(x, -0.32, 4.0 * side), 0.13, "beam")
			Props.obox(roof, Vector3(x, -0.29, 3.92 * side), Vector3(0.24, 0.29, 0.13), "iron")
		Props.obox(roof, Vector3(x, -0.21, 0), Vector3(0.25, 0.5, 0.25), "iron")
	for z: float in [-4.78, -2.45, 0.0, 2.45, 4.78]:
		Props.obox(roof, Vector3(12, 2.68 - absf(z) * 0.61, z), Vector3(23.75, 0.18, 0.18), "beam")
	# Suspension rails for the two oil lanterns, the electric pendants and the mid-loft lamp.
	Props.obox(roof, Vector3(12, 0.04, 0), Vector3(20.15, 0.12, 0.15), "beam")
	Props.obox(roof, Vector3(12, 0.04, -2.2), Vector3(4.1, 0.12, 0.14), "beam")
	for x: float in [0.151, 23.849]:
		var eye := Props.group(roof, "GableLight", Vector3(x, 1.03, 0), -90 if x < 1 else 90)
		for r: Array in [[0.92, "beam"], [0.82, "pine"], [0.735, "iron"], [0.68, "glass_pale"]]:
			Props._noshadow(Props.cyl(eye, Vector3(0, 0, -0.93 + float(r[0])), r[0], 0.065, r[1], Vector3(90, 0, 0)))
		for i: int in 4:
			Props.obox(eye, Vector3(0, 0, -0.31), Vector3(0.045, 1.4, 0.05), "beam", Vector3(0, 0, i * 45))
		Props.cyl(eye, Vector3(0, 0, -0.35), 0.13, 0.06, "gilt", Vector3(90, 0, 0))


static func dress_inn(m) -> void:
	var inn := Props.group(m.dress, "InnJoinery", Vector3.ZERO)
	_taproom(inn, m)
	_guest_floor(Props.group(inn, "GuestFloor", Vector3.UP * m.UP_Y), m)
	_loft(Props.group(inn, "WinterStores", Vector3.UP * m.ATT_Y))
	_cellar(Props.group(inn, "WineCellar", Vector3.UP * m.CELLAR_Y), m)
	_porch(inn)
	# Small trim should neither cast striped shadows nor hide the light inside a fixture.
	for part: MeshInstance3D in inn.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A wagon-wheel light suspended around the existing swinging lantern.
static func _wheel(g: Node3D, p: Vector3, radius: float, height: float) -> void:
	var hub := Props.group(g, "WheelLight", p)
	for i: int in 16:
		var spoke := Props.group(hub, "Rim", Vector3.ZERO, i * 22.5)
		var w := 2.0 * radius * tan(PI / 16) + 0.012
		Props.obox(spoke, Vector3(0, 0, radius), Vector3(w, 0.104, 0.072), "beam")
		for y: float in [-0.05, 0.05]:
			Props.obox(spoke, Vector3(0, y, radius), Vector3(w, 0.021, 0.08), "brass")
		if i % 4 == 0:
			Props.strut(spoke, Vector3(0, 0, radius), Vector3(0, height, 0.17), 0.022, "iron", true)
		elif i % 2 == 0:
			Props.cyl(spoke, Vector3(0, 0.075, radius), 0.106, 0.04, "brass")
			Props.ball(spoke, Vector3(0, 0.175, radius), Vector3(0.14, 0.205, 0.14), "glass_amber")
			Props.cone(spoke, Vector3(0, 0.28, radius), 0.115, 0.09, "verdigris")
			Props.ball(spoke, Vector3(0, 0.338, radius), Vector3.ONE * 0.048, "brass")
		else:
			Props.ball(spoke, Vector3(0, 0, radius + 0.04), Vector3.ONE * 0.045, "gilt")
	Props.cyl(hub, Vector3(0, height, 0), 0.2, 0.06, "iron")


## Woven edges and stepped diamonds, flat against the existing runner.
static func _border(g: Node3D, center: Vector3, length: float, width: float) -> void:
	var rug := Props.group(g, "WoolBorder", center)
	for s: float in [-1, 1]:
		for a: Array in [[0.06, 0.055, "cloth_navy"], [0.108, 0.015, "paper_old"], [0.225, 0.022, "cloth_cream"]]:
			Props.obox(rug, Vector3(0, 0, (width * 0.5 - a[0]) * s), Vector3(length - 0.1, 0.004, a[1]), a[2])
		Props.obox(rug, Vector3((length * 0.5 - 0.08) * s, 0, 0), Vector3(0.065, 0.004, width - 0.24), "cloth_navy")
	var count := int(length / 0.49)
	for i: int in count:
		var x := (float(i) - (count - 1) * 0.5) * 0.49
		for s: float in [-1, 1]:
			Props.obox(rug, Vector3(x, 0.001, (width * 0.5 - 0.166) * s), Vector3(0.068, 0.005, 0.068), "paper_old", Vector3(0, 45, 0))


static func _plaque(g: Node3D, pos: Vector3, yaw: float, title: String, w: float, h: float) -> void:
	var plate := Props.group(g, "EnamelPlate", pos, yaw)
	Props.obox(plate, Vector3.ZERO, Vector3(w, h, 0.06), "gilt")
	Props.obox(plate, Vector3(0, 0, -0.034), Vector3(w - 0.04, h - 0.038, 0.014), "enamel_green")
	Props.stencil(plate, Vector3(0, 0, -0.042), 0, title, 52, IVORY, h * 0.011, SurfaceText.PRINT)
	for s: float in [-1, 1]:
		Props.ball(plate, Vector3((w * 0.5 - 0.045) * s, 0, -0.045), Vector3.ONE * 0.028, "brass")


## The inn is still dressed for Christmas Eve. Short, overlapping sprigs on a
## bowed wire keep the garlands above head level even at their lowest point.
static func _swag(g: Node3D, p: Vector3, yaw: float, width: float, drop: float) -> void:
	var bough := Props.group(g, "FirSwag", p, yaw)
	var count := ceili(width / 0.14)
	for i: int in count + 1:
		var t := float(i) / count
		var at := Vector3((t - 0.5) * width, -sin(t * PI) * drop, 0)
		var a := rad_to_deg(atan2(-cos(t * PI) * drop * PI, width))
		for sign_: float in [-1, 1]:
			Props.obox(bough, at + Vector3(0, sign_ * 0.033, 0), Vector3(0.26, 0.062, 0.1), "shutter_green" if i % 3 else "cloth_green", Vector3(0, 8 * sign_, a + sign_ * 24))
		if i % 3 == 0:
			Props.ball(bough, at + Vector3(0, -0.066, -0.065), Vector3.ONE * 0.096, "ribbon_red" if i % 2 else "gilt")
	for x: float in [-width * 0.5, width * 0.5]:
		for side: float in [-1, 1]:
			Props.obox(bough, Vector3(x + side * 0.05, -0.11, -0.08), Vector3(0.061, 0.27, 0.035), "ribbon_red", Vector3(0, 0, side * 20))
			Props.ball(bough, Vector3(x + side * 0.078, 0, -0.095), Vector3(0.16, 0.1, 0.08), "ribbon_red")


static func taper(g: Node3D, foot: Vector3, h: float) -> void:
	Props.cyl(g, foot + Vector3.UP * 0.009, 0.065, 0.018, "brass")
	Props.cyl(g, foot + Vector3.UP * 0.032, 0.037, 0.038, "copper")
	Props.cyl(g, foot + Vector3.UP * (0.022 + h / 2), 0.024, h, "linen")
	Props.cyl(g, foot + Vector3.UP * (0.031 + h), 0.004, 0.02, "char")
	Props.ball(g, foot + Vector3.UP * (0.058 + h), Vector3(0.032, 0.062, 0.032), "candle")
	Props.cone(g, foot + Vector3.UP * (0.096 + h), 0.012, 0.045, "glass_amber")


static func _taproom(g: Node3D, m) -> void:
	_wheel(g, Vector3(14, 2.55, 8), 0.87, 0.59)
	_wheel(g, Vector3(17.5, 2.53, 4), 0.58, 0.93)
	_wheel(g, Vector3(19.5, 2.53, 13), 0.58, 0.93)
	# A stained oak canopy over the L, with brass edges, hanging glass and
	# a pair of pierced end brackets. Keep the gramophone and radio visible.
	var bar := Props.group(g, "BarCanopy", Vector3(m.BAR_X1, 2.67, m.BAR_Z1 + 0.65))
	for run: Array in [[Vector3(-2.2, 0, 0), 0.0, 4.78], [Vector3(0, 0, -2.55), 90.0, 5.1]]:
		var rail := Props.group(bar, "Cornice", run[0], run[1])
		var w: float = run[2]
		Props.obox(rail, Vector3.ZERO, Vector3(w, 0.29, 0.32), "wainscot")
		for s: float in [-1, 1]:
			Props.obox(rail, Vector3(0, s * 0.16, 0), Vector3(w + 0.07, 0.05, 0.39), "pine")
			Props.obox(rail, Vector3(0, s * 0.11, 0), Vector3(w, 0.016, 0.335), "brass")
			Props.cyl(rail, Vector3(s * (w * 0.5 - 0.29), 0.47, 0), 0.028, 0.59, "iron")
		for i: int in 9:
			var x := (i - 4) * (w - 0.49) / 8
			Props.obox(rail, Vector3(x, 0, 0), Vector3(0.12, 0.12, 0.347), "gilt", Vector3(0, 0, 45))
			Props.obox(rail, Vector3(x, 0, 0), Vector3(0.089, 0.089, 0.36), "glass_amber" if i % 2 else "enamel_green", Vector3(0, 0, 45))
		for dx: float in [-1.46, 0, 1.46]:
			Props.cone(rail, Vector3(dx, -0.25, 0), 0.19, 0.17, "verdigris")
			Props.ball(rail, Vector3(dx, -0.34, 0), Vector3(0.185, 0.205, 0.185), "lantern_glass")
	_swag(bar, Vector3(-2.34, 0.28, 0.23), 180, 4.12, 0.22)
	# The stone arch is built around the opening. The keystone and grate
	# stand forward of the firebox, below the interactable on the mantel.
	var fire := Props.group(g, "HearthSurround", Vector3(12, 0, 0.95))
	for s: float in [-1, 1]:
		for i: int in 4:
			Props.obox(fire, Vector3(s * 0.78, 0.125 + i * 0.25, 0.032), Vector3(0.34, 0.238, 0.16), "cellar_stone")
		Props.obox(fire, Vector3(s * 0.78, 0.99, 0.055), Vector3(0.45, 0.075, 0.21), "stone")
		Props.cyl(fire, Vector3(s * 0.43, 0.29, 0.025), 0.04, 0.38, "iron")
		Props.ball(fire, Vector3(s * 0.43, 0.49, 0.025), Vector3.ONE * 0.087, "brass")
	for i: int in range(-4, 5):
		var t := i * 0.19
		Props.obox(fire, Vector3(0.78 * sin(t), 0.56 + 0.707 * cos(t), 0.054), Vector3(0.14, 0.27 if i else 0.33, 0.18), "cellar_stone" if i else "stone", Vector3(0, 0, -rad_to_deg(t)))
	for h: float in [0.2, 0.34]:
		Props.obox(fire, Vector3(0, h, 0.025), Vector3(1.02, 0.025, 0.032), "iron")
	_swag(g, Vector3(12, 2.22, 0.72), 180, 1.58, 0.24)
	_border(g, Vector3(12, 0.029, 3.3), 4.4, 3.0)
	# Cloth on the tables at spawn. The napkins and crockery sit on its top.
	for x: float in [12.5, 16.5]:
		Props.cyl(g, Vector3(x, 0.748, 11.5), 0.604, 0.005, "cloth_green" if x < 14 else "cloth_red")
		Props.cyl(g, Vector3(x, 0.739, 11.5), 0.607, 0.016, "linen")
	# Tucked plaster bays and corbels between the beams, clear of both doors.
	for x: float in [8, 14]:
		for end: float in [0.37, 15.63]:
			for side: float in [-1, 1]:
				Props.strut(g, Vector3(x, 2.41, end), Vector3(x + side * 0.67, 3.24, end), 0.135, "beam")
			Props.obox(g, Vector3(x, 2.41, end), Vector3(0.39, 0.07, 0.29), "pine")
	_swag(g, Vector3(11, 3.01, 15.65), 0, 5.48, 0.29)
	_swag(g, Vector3(20, 2.98, 0.3), 180, 2.38, 0.21)
	# Cap the stairwell and stable doorways with the house's green enamel.
	_plaque(g, Vector3(6.26, 2.75, m.STAIR_DOOR_Z), -90, "ZIMMER", 1.28, 0.29)
	_plaque(g, Vector3(20, 2.75, 15.73), 0, "STALL", 1.1, 0.29)
	_plaque(g, Vector3(0.27, 2.79, 9.05), -90, "WEINKELLER", 1.51, 0.25)


static func _guest_floor(g: Node3D, m) -> void:
	_border(g, Vector3(12, 0.034, 6.625), 22.0, 1.85)
	for dd: Array in m.ROOM_DOORS:
		var x: float = m._room_center(dd)
		var w: float = m.ROOM_DOOR_W
		var casing := Props.group(g, "DoorCrown", Vector3(x, 0, m.HALL_Z0))
		for side: float in [-1, 1]:
			var px: float = side * (w / 2 + 0.074)
			Props.obox(casing, Vector3(px, 1.18, 0.23), Vector3(0.08, 2.2, 0.046), "pine")
			Props.obox(casing, Vector3(px, 1.18, 0.257), Vector3(0.018, 2.18, 0.012), "brass")
			Props.obox(casing, Vector3(px, 2.28, 0.255), Vector3(0.18, 0.18, 0.064), "furniture")
			Props.obox(casing, Vector3(px, 2.28, 0.291), Vector3(0.084, 0.084, 0.025), "gilt", Vector3(0, 0, 45))
		Props.obox(casing, Vector3(0, 2.404, 0.19), Vector3(w + 0.43, 0.058, 0.24), "pine")
		_plaque(casing, Vector3(0, 2.31, 0.283), 180, "No. %d" % dd[2], 0.58, 0.25)
	for sx: float in [8.6, 16.0]:
		Props.obox(g, Vector3(sx, 1.85, 5.168), Vector3(0.36, 0.64, 0.04), "furniture")
		Props.obox(g, Vector3(sx, 1.85, 5.20), Vector3(0.23, 0.42, 0.05), "gilt", Vector3(0, 0, 45))
		Props.cone(g, Vector3(sx, 2.015, 5.39), 0.176, 0.135, "enamel_green")
		Props.cyl(g, Vector3(sx, 1.713, 5.39), 0.111, 0.05, "brass")
	# Each guest room has its own colour and framed wall above the bed.
	for i: int in 3:
		var fabric: String = ["cloth_red", "cloth_green", "cloth_navy"][i]
		var x: float = [1.25, 14.6, 22.65][i]
		var z: float = [0.4, 0.4, 2.3][i]
		var w: float = [1.9, 2.0, 2.1][i]
		var bed := Props.group(g, "GuestBed", Vector3(x, 0, z))
		for s: float in [-1, 1]:
			var offset := s * (w * 0.5 - 0.11)
			Props.ball(bed, Vector3(0.425 * s, 0.524, 0.31), Vector3(0.79, 0.146, 0.44), "linen")
			Props.obox(bed, Vector3(offset, 0.477, 1.45), Vector3(0.032, 0.008, 1.46), "cloth_cream")
			Props.obox(bed, Vector3(offset - s * 0.054, 0.477, 1.45), Vector3(0.024, 0.008, 1.46), fabric)
		for d: float in [0.735, 0.81, 1.98]:
			Props.obox(bed, Vector3(0, 0.48, d), Vector3(w - 0.24, 0.009, 0.032), "paper_old")
		var panel := Props.group(g, "CarvedPanel", Vector3(x, 0, 0.165) if i < 2 else Vector3(23.835, 0, 3.62), 0 if i < 2 else -90)
		Props.obox(panel, Vector3(0, 1.88, 0.019), Vector3(1.88, 1.51, 0.05), fabric)
		for s: float in [-1, 1]:
			Props.obox(panel, Vector3(s * 0.96, 1.88, 0.055), Vector3(0.08, 1.56, 0.09), "furniture")
			Props.obox(panel, Vector3(s * 0.88, 1.88, 0.054), Vector3(0.02, 1.36, 0.013), "gilt")
			Props.obox(panel, Vector3(0, 1.88 + s * 0.74, 0.06), Vector3(2.035, 0.076, 0.1), "beam")
		Props.painting(panel, Vector3(0, 1.9, 0.061), 180, 1.22, 0.81, "landscape" if i != 1 else "hunting", i, "frame_gold")
	# Valances sit clear of the billowing curtains and all breakable boards.
	for x: float in [4.0, 20.0]:
		Props.obox(g, Vector3(x, 2.41, 0.31), Vector3(2.57, 0.16, 0.13), "cloth_red")
		for k: int in 9:
			Props.ball(g, Vector3(x + (k - 4) * 0.275, 2.33, 0.305), Vector3(0.31, 0.16, 0.099), "cloth_red")
			Props.ball(g, Vector3(x + (k - 4) * 0.275, 2.242, 0.311), Vector3(0.031, 0.056, 0.031), "gilt")
	# A wall-mounted rack of books and letters over the engineer's trunk.
	var shelf := Props.group(g, "Correspondence", Vector3(9.57, 0, 0.17))
	for y: float in [1.32, 1.7, 2.08]:
		Props.obox(shelf, Vector3(0, y, 0.115), Vector3(2.21, 0.052, 0.27), "furniture")
	for s: float in [-1, 1]:
		Props.obox(shelf, Vector3(s * 1.055, 1.71, 0.11), Vector3(0.055, 0.88, 0.238), "beam")
	for row: int in 2:
		for k: int in 18:
			if k in [6, 7, 15] or (row == 0 and k > 11):
				continue
			var h := 0.20 + ((k * 7 + row) % 5) * 0.027
			var p := Vector3(-0.96 + k * 0.112, 1.346 + row * 0.38, 0.14)
			Props.obox(shelf, p + Vector3.UP * h * 0.5, Vector3(0.094, h, 0.172), ["leather", "cloth_navy", "cloth_red", "cloth_green"][(row + k) % 4])
			Props.obox(shelf, p + Vector3(0, h - 0.047, 0.09), Vector3(0.078, 0.012, 0.01), "gilt")
	for j: int in 6:
		Props.obox(shelf, Vector3(0.737, 1.36 + 0.026 * j, 0.128), Vector3(0.35, 0.023, 0.19), "paper_old", Vector3(0, j * 2 - 6, 0))
	# Nosings on the attic flight and a lamp over its foot.
	for i: int in m.ASTAIR_STEPS:
		var y: float = (m.ATT_Y - m.UP_Y) * (i + 1) / (m.ASTAIR_STEPS + 1)
		Props.obox(g, Vector3(m.ASTAIR_X0 + m.ASTAIR_STEP * i - 0.031, y - 0.017, 8.81), Vector3(0.026, 0.035, 1.91), "brass")
	Props.wall_lamp(g, Vector3(6.62, 1.82, 9.84), 0)
	Props.wall_lamp(g, Vector3(2.05, -1.84, 15.84), 0)


static func _loft(g: Node3D) -> void:
	# A trunk piled with folded winter quilts, a shallow travelling case
	# with straps and a handle, and a cloth roll over the stored bedsteads.
	for i: int in 4:
		var quilt := Props.group(g, "Quilt", Vector3(6.13, 0.605 + i * 0.103, 0.7), i * 4 - 8)
		var cloth: String = ["cloth_red", "linen", "cloth_green", "cloth_navy"][i]
		Props.obox(quilt, Vector3.ZERO, Vector3(0.89, 0.103, 0.49), cloth)
		Props.cyl(quilt, Vector3(0, 0, 0.24), 0.052, 0.89, cloth, Vector3(0, 0, 90))
		for s: float in [-1, 1]:
			Props.obox(quilt, Vector3(s * 0.35, 0.053, 0), Vector3(0.029, 0.004, 0.49), "paper_old")
	var bag := Props.group(g, "TravelCase", Vector3(14.82, 0.663, 0.72), -6)
	Props.obox(bag, Vector3(0, 0.119, 0), Vector3(0.94, 0.236, 0.48), "leather")
	for s: float in [-1, 1]:
		Props.obox(bag, Vector3(s * 0.31, 0.12, 0), Vector3(0.052, 0.253, 0.494), "beam")
		Props.obox(bag, Vector3(s * 0.31, 0.117, 0.25), Vector3(0.085, 0.067, 0.021), "brass")
		Props.obox(bag, Vector3(s * 0.112, 0.112, 0.284), Vector3(0.021, 0.025, 0.09), "brass")
	Props.obox(bag, Vector3(0, 0.112, 0.324), Vector3(0.238, 0.035, 0.036), "leather")
	for x: float in [20.45, 22.48]:
		Props.cyl(g, Vector3(x, 1.09, 9.27), 0.19, 1.94, "rug" if x > 21 else "linen", Vector3(0, 0, 90))
		for s: float in [-1, 1]:
			Props.cyl(g, Vector3(x + s * 0.59, 1.09, 9.27), 0.198, 0.052, "rope", Vector3(0, 0, 90))
	# Timber retaining rails on the apple shelves.
	for y: float in [0.41, 0.81, 1.21]:
		Props.obox(g, Vector3(8.2, y, 0.894), Vector3(2.48, 0.067, 0.034), "pine")
		for x: float in [7.41, 8.22, 9.03]:
			Props.obox(g, Vector3(x, y, 0.612), Vector3(0.036, 0.092, 0.53), "pine")
	Props.obox(g, Vector3(12, 1.89, 0.933), Vector3(1.94, 0.12, 0.26), "beam")
	for x: float in [11.28, 12.72]:
		Props.strut(g, Vector3(x, 1.61, 0.851), Vector3(x, 1.875, 1.033), 0.085, "pine")
		Props.cyl(g, Vector3(x, 2.1, 0.93), 0.065, 0.3, "copper")
	Props.painting(g, Vector3(12, 2.37, 0.863), 180, 0.63, 0.48, "photo", 1, "frame_walnut")


static func _cellar(g: Node3D, m) -> void:
	# Wall rail with brass shoes, a tiled landing and wear strips on the dark treads.
	var rise: float = -m.CELLAR_Y
	Props.strut(g, Vector3(-2.72, 0.92, 15.5), Vector3(-2.72, rise + 0.92, 9.95), 0.062, "pine", true)
	for i: int in 5:
		var t := float(i) / 4
		Props.cyl(g, Vector3(-2.78, 0.89 + t * rise, lerpf(15.5, 9.95, t)), 0.03, 0.16, "brass", Vector3(0, 0, 90))
	var steps := ceili(rise / 0.22)
	for i: int in steps:
		var t := float(i) / steps
		Props.obox(g, Vector3(-1.5, (i + 1) * rise / steps + 0.003, 15.5 - 5.55 * t - 0.026), Vector3(2.42, 0.009, 0.04), "pine")
	Props.obox(g, Vector3(-1.5, 0.006, 16.94), Vector3(2.62, 0.012, 2.78), "m2_quarry")
	Props.wall_lamp(g, Vector3(-2.84, 3.12, 13.18), -90)
	# Cooper's fittings on the vault columns. Keep the tap and the chocks
	# on the footprint of each cask, clear of the running loop.
	for p: Vector2 in m.OC_PILLARS:
		for y: float in [0.44, 2.41]:
			Props.obox(g, Vector3(p.x, y, p.y), Vector3(0.81, 0.079, 0.81), "iron")
			Props.obox(g, Vector3(p.x, y + 0.046, p.y), Vector3(0.774, 0.019, 0.774), "copper")
		for side: float in [-1, 1]:
			Props.strut(g, Vector3(p.x + side * 0.37, 2, p.y), Vector3(p.x + side * 1.25, 2.68, p.y), 0.16, "beam")
		Props.wall_lamp(g, Vector3(p.x - 0.36, 1.79, p.y), 90)
	for s: float in [-1, 1]:
		var x := 17.45 + s * 1.5
		for z: float in [6.95, 8.0, 9.05]:
			var tap := Props.group(g, "CaskTap", Vector3(x, 0.39, z), -90 if s > 0 else 90)
			Props.cyl(tap, Vector3(0, 0, -0.012), 0.072, 0.058, "iron", Vector3(90, 0, 0))
			Props.cyl(tap, Vector3(0, 0, -0.091), 0.028, 0.146, "brass", Vector3(90, 0, 0))
			Props.cyl(tap, Vector3(0, -0.008, -0.14), 0.018, 0.16, "brass")
			Props.obox(tap, Vector3(0, 0.073, -0.14), Vector3(0.108, 0.025, 0.035), "pine")
		Props.obox(g, Vector3(x - s * 0.15, 0.065, 8), Vector3(0.19, 0.13, 3.31), "beam")
	# Mount the wine hall lamps on the actual stone piers.
	for p: Vector2 in m.OC_PIERS:
		Props.wall_lamp(g, Vector3(p.x, 1.49, p.y - 0.362), 0)
		for h: float in [0.4, 1.58]:
			Props.obox(g, Vector3(p.x, h, p.y), Vector3(0.802, 0.049, 0.802), "iron")
	for z: float in [2.8, 11.5]:
		var w := 2.6 if z < 5 else 3.8
		for side: float in [-1, 1]:
			for k: int in 6:
				Props.obox(g, Vector3(10.9, k * 0.4 + 0.195, z + side * (w / 2 + 0.121)), Vector3(0.45, 0.386, 0.24), "cellar_stone")
		Props.obox(g, Vector3(10.9, 2.64 if z > 5 else 2.5, z), Vector3(0.47, 0.18, w + 0.48), "beam")
		Props.obox(g, Vector3(10.9, 2.67 if z > 5 else 2.53, z), Vector3(0.51, 0.28, 0.28), "iron")
	# The copper line follows the ceiling across the vault, then drops beside the casks.
	for x: float in [13.8, 14.03]:
		Props.pipe(g, Vector3(x, 2.558, 0.3), Vector3(x, 2.558, 15.81), 0.045, "copper")
		for z: float in [2.7, 6.2, 10.4, 13.3]:
			Props.cyl(g, Vector3(x, 2.558, z), 0.066, 0.11, "iron", Vector3(90, 0, 0))
	Props.pipe(g, Vector3(10.6, 0.05, 17.99), Vector3(10.6, 2.74, 17.99), 0.068, "copper")
	Props.valve_wheel(g, Vector3(10.47, 1.35, 17.99), 90, 0.155)
	Props.gauge(g, Vector3(10.53, 1.91, 17.99), 90, 0.132)


static func _porch(g: Node3D) -> void:
	# Walk from the porch to the church through the break in the north fence.
	Props.obox(g, Vector3(20, 0.007, -3.04), Vector3(3.52, 0.015, 5.92), "snow_trodden")
	Props.obox(g, Vector3(20, 0.007, -13.0), Vector3(3.52, 0.015, 7.0), "snow_trodden")
	Props.obox(g, Vector3(17.5, 0.009, -17.8), Vector3(3.52, 0.015, 7.1), "snow_trodden", Vector3(0, 56, 0))
	Props.obox(g, Vector3(15, 0.006, -23.42), Vector3(2.8, 0.015, 8.7), "snow_trodden")
	for x: float in [1.7, 6.3, 17.7, 22.3]:
		var s := 1.0 if x in [1.7, 17.7] else -1.0
		Props.strut(g, Vector3(x, 2.35, -2.2), Vector3(x + 0.89 * s, 3.31, -2.2), 0.15, "beam")
		Props.strut(g, Vector3(x, 2.35, -2.2), Vector3(x, 3.4, -1.18), 0.15, "beam")
		for h: float in [0.22, 0.39, 2.36, 3.12]:
			Props.obox(g, Vector3(x, h, -2.2), Vector3(0.243, 0.088, 0.243), "iron")
	for x: float in [4, 20]:
		Props.obox(g, Vector3(x, 3.39, -2.2), Vector3(4.92, 0.22, 0.23), "beam")
	_swag(g, Vector3(20, 3.29, -2.34), 0, 4.48, 0.33)
	_plaque(g, Vector3(20, 3.49, -2.47), 0, "ZUM KREUZWEG", 3.17, 0.51)
	Props.wall_lamp(g, Vector3(18.47, 2.22, -0.276), 0)
	Props.wall_lamp(g, Vector3(21.52, 2.22, -0.276), 0)
	for x: float in [17, 23]:
		Props.obox(g, Vector3(x, 0.91, -13), Vector3(0.16, 1.82, 0.16), "beam")
		Props.cyl(g, Vector3(x, 1.82, -13), 0.161, 0.091, "iron")
		Props.cyl(g, Vector3(x, 2, -13), 0.102, 0.3, "lantern_glass")
		Props.cone(g, Vector3(x, 2.2, -13), 0.186, 0.154, "verdigris")
		Props.cone(g, Vector3(x, 2.245, -13), 0.171, 0.153, "snow")


## Keep the oil lamps on the original flicker/blackout controls. The cool
## shafts are exterior light. None of these lights allocates a shadow map.
static func light_inn(m) -> void:
	# Give the oil lamps shorter, more distinct pools and preserve the colour of the fire.
	for key: String in ["TapLamp1", "TapLamp2", "TapLamp3", "TapLamp4", "Hearthfire", "BarLamp",
			"Room1Lamp", "Room2Lamp", "Room3Lamp", "HallLamp", "AtticLamp", "AtticEastLamp", "AtticMidLamp"]:
		var lamp: OmniLight3D = m.map_root.get_node(key)
		lamp.omni_range *= 0.74
		lamp.light_indirect_energy = 1.32
		if key == "Hearthfire":
			lamp.light_color = Color(1, 0.39, 0.105)
		elif key.begins_with("Attic"):
			lamp.light_color = Color(1.0, 0.58, 0.26)
		elif key.begins_with("Tap") or key == "BarLamp":
			lamp.light_color = Color(1, 0.595, 0.295)
	# Lit steps at each change of level, light over the bar, shelves and headboards.
	for spot: Array in [
		["BarWash", "BarLamp", Vector3(6.2, 2.55, 7.46), Vector3(6.2, 0.43, 7.2), 3.65, 61.0],
		["TapStairWash", "StairLamp", Vector3(2.05, 2.03, 15.41), Vector3(2, 0.56, 13.22), 7.0, 48.0],
		["AtticStepWash", "AtticFlightLamp", Vector3(6.62, 5.7, 9.48), Vector3(7.5, 4.18, 8.6), 5.1, 52.0],
		["CellarStepWash", "OCStairLamp", Vector3(-2.44, 0.02, 13.18), Vector3(-1.44, -2.1, 13.54), 6.5, 54.0],
		["ReadingLamp", "Room2Lamp", Vector3(10.1, 6.25, 2.35), Vector3(9.6, 5.15, 0.3), 4.5, 41.0],
		["LoftBounce", "AtticMidLamp", Vector3(12.0, 9.22, 2.86), Vector3(10.0, 11.4, 5.1), 4.6, 62.0],
		["LoftStores", "AtticLamp", Vector3(5, 9, 4.85), Vector3(7.65, 7.98, 0.75), 6.7, 38],
		["PorchWash", "OutPorchLamp", Vector3(20, 4.75, -4.4), Vector3(20, 3.33, -2.25), 6.5, 49.0]]:
		var light: SpotLight3D = m._follower(SpotLight3D.new(), spot[0], spot[2], spot[1], spot[4], 0.03)
		_aim(light, spot[2], spot[3], AMBER, 6.8, spot[5])
	for p: Array in [
		[Vector3(0.58, 10.86, 5), Vector3(6.9, 7.31, 4.24)],
		[Vector3(23.42, 10.86, 5), Vector3(16.3, 7.31, 5.2)]]:
		var moon := SpotLight3D.new()
		moon.name = "LoftMoon"
		moon.light_energy = 24.0
		moon.shadow_enabled = false
		m.map_root.add_child(moon, true)
		_aim(moon, p[0], p[1], COLD, 13.5, 31)
		moon.light_volumetric_fog_energy = 1.35
	for x: float in [17, 23]:
		var name_ := "OutLaneWest" if x < 20 else "OutLaneEast"
		m._lamp(name_, Vector3(x, 2, -13), AMBER, 3.75, 6.5, false, true, 0.08)


static func _aim(light: SpotLight3D, p: Vector3, target: Vector3, tint: Color, length: float, angle: float) -> void:
	light.light_color = tint
	light.spot_range = length
	light.spot_angle = angle
	light.spot_attenuation = 1.08
	light.spot_angle_attenuation = 1.7
	light.light_volumetric_fog_energy = 0.12
	light.look_at_from_position(p, target, Vector3.UP)


static func cellar_lights(m) -> void:
	var rack: SpotLight3D = m._follower(SpotLight3D.new(), "CaskWash", Vector3.ZERO, "OCWineLamp2", 8.5, 0.035)
	_aim(rack, Vector3(6.95, -0.63, 15.72), Vector3(10.04, -2.67, 15.86), AMBER, 7, 50)
	for p: Vector2 in m.OC_PIERS:
		var light: OmniLight3D = m._follower(OmniLight3D.new(), "PierLight", Vector3(p.x, m.CELLAR_Y + 1.49, p.y - 0.78), "OCWineLamp", 1.52, 0.07)
		light.light_color = AMBER
		light.omni_range = 3.65
		light.light_volumetric_fog_energy = 0.12
	for p: Vector2 in m.OC_PILLARS:
		var s: SpotLight3D = m._follower(SpotLight3D.new(), "CooperLight", Vector3.ZERO, "OCVaultLamp", 5.2, 0.05)
		_aim(s, Vector3(p.x - 0.73, m.CELLAR_Y + 1.79, p.y), Vector3(15.86, m.CELLAR_Y + 0.38, p.y + signf(8.0 - p.y) * 2.3), AMBER, 6, 55)
