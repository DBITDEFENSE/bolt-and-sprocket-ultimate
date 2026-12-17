extends RefCounted
## Field repair counter, facing local +Z. Only the awning overhangs the stall.
## The garage owns the single solid footprint and its interaction area.

const FACE := Vector3(90, 0, 0)
const AXLE := Vector3(0, 0, 90)
const IVORY := Color("fff0c8")


static func build(root: Node3D) -> void:
	var g := Props.group(root, "FieldWorkshop", Vector3.ZERO)
	_shelter(g)
	_sign(g)
	_bench(g)
	_tools(g)
	Props.bake(g)
	# Reuse the Krad's actual tyre, crossed spokes, brake drum and axle.
	var spare := MotorcycleMesh.instance("wheel")
	spare.name = "SpareWheel"
	spare.rotation.y = PI * 0.5
	spare.position = Vector3(-0.91, 1.71, -0.215)
	g.add_child(spare)


static func _shelter(g: Node3D) -> void:
	for i: int in 9:
		Props.obox(g, Vector3(0, 1.15 + 0.21 * i, -0.413), Vector3(2.88, 0.206, 0.068), "planks")
	for x: float in [-1.45, 1.45]:
		Props.obox(g, Vector3(x, 1.49, -0.38), Vector3(0.16, 2.98, 0.18), "beam")
		Props.obox(g, Vector3(x, 3.01, 0.06), Vector3(0.15, 0.145, 2.19), "beam", Vector3(-7, 0, 0))
		Props.strut(g, Vector3(x, 2.12, -0.36), Vector3(x, 2.99, 0.83), 0.089, "beam")
		for y: float in [1.13, 2.16, 2.86]:
			Props.obox(g, Vector3(x, y, -0.38), Vector3(0.18, 0.10, 0.20), "iron")
			Props.cyl(g, Vector3(x, y, -0.27), 0.022, 0.025, "steel", FACE)
	# Raised seams in the pitched tin roof, white along the exposed edge.
	var roof := Props.group(g, "Awning", Vector3(0, 3.105, 0.06))
	roof.rotation_degrees.x = -7.0
	Props.obox(roof, Vector3.ZERO, Vector3(4.05, 0.055, 2.28), "machine_grey")
	Props.obox(roof, Vector3(0, 0.046, 0), Vector3(4.06, 0.052, 2.29), "snow")
	for i: int in 13:
		Props.obox(roof, Vector3((i - 6) * 0.33, 0.038, 0), Vector3(0.027, 0.085, 2.30), "tin")
	for z: float in [-1.07, 1.07]:
		Props.obox(roof, Vector3(0, -0.095, z), Vector3(4.0, 0.135, 0.105), "beam")


static func _sign(g: Node3D) -> void:
	for x: float in [-1.09, 1.09]:
		Props.cyl(g, Vector3(x, 2.99, 1.085), 0.017, 0.29, "iron")
	Props.obox(g, Vector3(0, 2.62, 1.085), Vector3(2.8, 0.57, 0.08), "iron")
	Props.obox(g, Vector3(0, 2.62, 1.13), Vector3(2.75, 0.525, 0.021), "enamel:#88271b")
	for side: float in [-1, 1]:
		Props.obox(g, Vector3(0, 2.62 + 0.227 * side, 1.143), Vector3(2.68, 0.012, 0.006), "gauge_face")
		Props.obox(g, Vector3(1.337 * side, 2.62, 1.143), Vector3(0.012, 0.46, 0.006), "gauge_face")
		for i: int in 3:
			var span := 0.28 - 0.055 * i
			Props.obox(g, Vector3((1.26 - span * 0.5) * side, 2.69 - i * 0.066, 1.146), Vector3(span, 0.024, 0.012), "yellow_paint")
		for y: float in [2.445, 2.795]:
			Props.cyl(g, Vector3(1.28 * side, y, 1.15), 0.017, 0.017, "brass", FACE)
	Props.stencil(g, Vector3(0, 2.615, 1.141), 180, "GARAGE", 96, IVORY, 0.0042)
	# Twin warm inspection lamps on iron arms, each with a pressed shade.
	for x: float in [-0.83, 0.83]:
		Props.strut(g, Vector3(x, 3.12, 1.10), Vector3(x, 3.12, 1.205), 0.032, "iron", true)
		Props.cyl(g, Vector3(x, 3.062, 1.205), 0.027, 0.116, "iron")
		Props.cone(g, Vector3(x, 2.993, 1.205), 0.09, 0.086, "machine_green")
		Props.ball(g, Vector3(x, 2.939, 1.205), Vector3(0.056, 0.068, 0.056), "bulb_warm")
		_light(g, Vector3(x, 2.919, 1.26), 1.55, 0.6)
	Props.cyl(g, Vector3(0, 2.79, 0.11), 0.014, 0.59, "rubber")
	Props.cone(g, Vector3(0, 2.47, 0.11), 0.225, 0.135, "machine_green")
	Props.cyl(g, Vector3(0, 2.396, 0.11), 0.214, 0.016, "gauge_face")
	Props.ball(g, Vector3(0, 2.363, 0.11), Vector3(0.09, 0.115, 0.09), "bulb_warm")
	_light(g, Vector3(0, 2.25, 0.19), 3.2, 1.35)


static func _light(g: Node3D, pos: Vector3, reach: float, energy: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.position = pos
	bulb.light_color = Color("ffcc8e")
	bulb.light_energy = energy
	bulb.omni_range = reach
	bulb.shadow_enabled = false
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 12.0
	bulb.distance_fade_length = 8.0
	g.add_child(bulb)


static func _bench(g: Node3D) -> void:
	Props.obox(g, Vector3(0, 0.48, -0.02), Vector3(3.02, 0.96, 0.85), "iron")
	Props.obox(g, Vector3(0, 0.995, 0), Vector3(3.10, 0.11, 0.96), "machine_grey")
	Props.obox(g, Vector3(0, 1.022, 0.471), Vector3(3.10, 0.041, 0.018), "steel")
	for x: float in [-1.02, 1.02]:
		for i: int in 4:
			var y := 0.175 + i * 0.215
			Props.obox(g, Vector3(x, y, 0.416), Vector3(0.91, 0.198, 0.04), "machine_green")
			Props.obox(g, Vector3(x, y, 0.448), Vector3(0.29, 0.062, 0.018), "iron")
			Props.cyl(g, Vector3(x, y + 0.017, 0.461), 0.014, 0.295, "steel", AXLE)
			Props.obox(g, Vector3(x + 0.315, y, 0.44), Vector3(0.125, 0.047, 0.01), "brass")
	Props.obox(g, Vector3(0, 0.50, 0.414), Vector3(1.04, 0.85, 0.046), "machine_green")
	for i: int in 6:
		Props.obox(g, Vector3(0, 0.193 + i * 0.053, 0.445), Vector3(0.76, 0.024, 0.033), "iron", Vector3(-21, 0, 0))
	Props.obox(g, Vector3(0, 0.705, 0.445), Vector3(0.76, 0.199, 0.018), "black_paint")
	Props.stencil(g, Vector3(0, 0.70, 0.455), 180, "KRAD   07", 48, IVORY, 0.0029)


static func _tools(g: Node3D) -> void:
	Props.cyl(g, Vector3(-0.91, 1.71, -0.30), 0.033, 0.25, "iron", FACE)
	# Graduated open-jaw spanners hung by their ring ends.
	Props.obox(g, Vector3(0, 1.997, -0.344), Vector3(0.96, 0.10, 0.071), "machine_green")
	for i: int in 6:
		var x := -0.38 + i * 0.152
		var length := 0.435 - i * 0.041
		var tip := 1.995 - length
		Props.cyl(g, Vector3(x, 1.995, -0.286), 0.041, 0.023, "steel", FACE)
		Props.cyl(g, Vector3(x, 1.995, -0.286), 0.019, 0.073, "iron", FACE)
		Props.obox(g, Vector3(x, 1.995 - length * 0.5, -0.286), Vector3(0.033, length, 0.019), "steel")
		Props.obox(g, Vector3(x, tip, -0.286), Vector3(0.087, 0.029, 0.025), "steel")
		for side: float in [-1, 1]:
			Props.strut(g, Vector3(x + side * 0.032, tip, -0.286), Vector3(x + side * 0.045, tip - 0.061, -0.286), 0.025, "steel")
	# Cast vise, sliding spindle, bright replaceable jaws and a tommy bar.
	Props.cyl(g, Vector3(-0.96, 1.081, 0.201), 0.15, 0.062, "iron")
	Props.obox(g, Vector3(-0.95, 1.178, 0.201), Vector3(0.36, 0.145, 0.19), "red_paint")
	for x: float in [-1.045, -0.87]:
		Props.obox(g, Vector3(x, 1.267, 0.201), Vector3(0.103, 0.117, 0.209), "red_paint")
		Props.obox(g, Vector3(x, 1.331, 0.201), Vector3(0.108, 0.037, 0.216), "steel")
	Props.cyl(g, Vector3(-0.748, 1.193, 0.201), 0.039, 0.175, "steel", AXLE)
	Props.cyl(g, Vector3(-0.69, 1.193, 0.201), 0.012, 0.256, "iron")
	for y: float in [1.065, 1.321]:
		Props.ball(g, Vector3(-0.69, y, 0.201), Vector3.ONE * 0.039, "steel")
	# Two shelves of rolled-seam oil tins, plus a pump oiler on the worktop.
	for row: int in 2:
		var y := 1.387 + 0.392 * row
		Props.obox(g, Vector3(0.947, y, -0.22), Vector3(0.823, 0.055, 0.333), "beam")
		for i: int in 4 - row:
			var x := 0.654 + i * 0.191
			var h := 0.181 + 0.035 * ((i + row) % 3)
			Props.cyl(g, Vector3(x, y + 0.028 + h * 0.5, -0.204), 0.074, h, "machine_green" if i % 2 else "red_paint")
			Props.cyl(g, Vector3(x, y + 0.028 + h, -0.204), 0.077, 0.018, "tin")
			Props.cyl(g, Vector3(x, y + 0.044 + h * 0.5, -0.204), 0.075, 0.052, "gauge_face")
	Props.cyl(g, Vector3(0.79, 1.14, 0.19), 0.086, 0.177, "red_paint")
	Props.cone(g, Vector3(0.79, 1.268, 0.19), 0.087, 0.089, "brass")
	Props.strut(g, Vector3(0.79, 1.306, 0.19), Vector3(0.578, 1.427, 0.19), 0.016, "brass", true)
	Props.obox(g, Vector3(0.165, 1.086, 0.18), Vector3(0.53, 0.071, 0.16), "iron", Vector3(0, 8, 0))
	for i: int in 8:
		Props.cyl(g, Vector3(-0.05 + i * 0.061, 1.143, 0.21 - i * 0.0085), 0.027 - i * 0.0015, 0.067, "steel")
