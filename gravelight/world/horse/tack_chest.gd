extends RefCounted
## A farrier's chest at the end of the hitching rail. Local +Z faces the yard.
const FACE := Vector3(90, 0, 0)
const AXLE := Vector3(0, 0, 90)
const CREAM := Color("fff0c8")


static func build(root: Node3D) -> Array[MeshInstance3D]:
	var g := Props.group(root, "Saddler", Vector3.ZERO)
	# Strapped chest with a shallow drawer and a rolled saddle rug.
	Props.obox(g, Vector3(0, 0.285, 0), Vector3(0.74, 0.57, 0.49), "planks")
	Props.obox(g, Vector3(0, 0.588, 0), Vector3(0.78, 0.05, 0.51), "furniture")
	for x: float in [-0.275, 0.275]:
		Props.obox(g, Vector3(x, 0.289, 0), Vector3(0.049, 0.578, 0.505), "iron")
		for y: float in [0.07, 0.48]:
			Props.cyl(g, Vector3(x, y, 0.258), 0.011, 0.016, "brass", FACE)
	for y: float in [0.105, 0.316]:
		Props.obox(g, Vector3(0, y, 0.247), Vector3(0.475, 0.167, 0.02), "furniture")
		Props.cyl(g, Vector3(0, y, 0.285), 0.013, 0.18, "brass", AXLE)
		for sx: float in [-0.078, 0.078]:
			Props.cyl(g, Vector3(sx, y, 0.266), 0.013, 0.047, "brass", FACE)
	Props.cyl(g, Vector3(-0.134, 0.69, 0.05), 0.08, 0.42, "cloth_green", AXLE)
	for x: float in [-0.28, 0.012]:
		Props.cyl(g, Vector3(x, 0.69, 0.05), 0.084, 0.034, "leather", AXLE)
		Props.obox(g, Vector3(x, 0.724, 0.13), Vector3(0.04, 0.024, 0.012), "brass")
	# Open nail tin and a cross-peen hammer.
	Props.cyl(g, Vector3(0.258, 0.687, -0.066), 0.065, 0.15, "tin")
	for i: int in 5:
		Props.cyl(g, Vector3(0.221 + i * 0.018, 0.766, -0.061), 0.005, 0.073, "iron", Vector3(0, 0, 16 - i * 8))
	Props.obox(g, Vector3(0.207, 0.638, 0.149), Vector3(0.263, 0.031, 0.036), "furniture")
	Props.obox(g, Vector3(0.30, 0.649, 0.149), Vector3(0.066, 0.071, 0.17), "steel")
	# Two-sided sign and a rack of three actual horseshoes.
	Props.obox(g, Vector3(0, 1.07, -0.209), Vector3(0.75, 1.01, 0.054), "planks")
	for x: float in [-0.348, 0.348]:
		Props.obox(g, Vector3(x, 1.075, -0.20), Vector3(0.048, 1.025, 0.106), "beam")
	for x: float in [-0.212, 0.0, 0.212]:
		Props.cyl(g, Vector3(x, 1.095, -0.156), 0.014, 0.085, "brass", FACE)
		var shoe := MeshInstance3D.new()
		shoe.mesh = HorseMesh.tack_mesh("shoes")
		shoe.rotation.x = -PI * 0.5
		shoe.position = Vector3(x, 1.038, -0.14)
		shoe.visibility_range_end = 22
		g.add_child(shoe)
	Props.obox(g, Vector3(0, 1.39, -0.201), Vector3(0.91, 0.323, 0.132), "enamel:#772316")
	for side: float in [-1.0, 1.0]:
		var face := -0.201 + side * 0.067
		for y: float in [1.252, 1.526]:
			Props.obox(g, Vector3(0, y, face), Vector3(0.877, 0.01, 0.006), "brass")
		var yaw := 180.0 if side > 0 else 0.0
		Props.stencil(g, Vector3(0, 1.422, face), yaw, "TACK", 72, CREAM, 0.0025)
		Props.stencil(g, Vector3(0, 1.295, face), yaw, "HORSE UPGRADES", 32, CREAM, 0.002)
	# Twin work bulbs share one short-range fill light.
	Props.obox(g, Vector3(0, 1.577, -0.128), Vector3(0.86, 0.045, 0.301), "iron")
	for x: float in [-0.362, 0.362]:
		Props.cyl(g, Vector3(x, 1.541, -0.051), 0.039, 0.056, "brass")
		Props.ball(g, Vector3(x, 1.501, -0.051), Vector3.ONE * 0.048, "bulb_warm")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.40, 0.18)
	lamp.light_color = Color("ffd5a1")
	lamp.light_energy = 0.68
	lamp.omni_range = 2.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 10.0
	lamp.distance_fade_length = 6.0
	lamp.shadow_enabled = false
	g.add_child(lamp)
	Props.bake(g)
	var badges: Array[MeshInstance3D] = []
	for x: float in [-0.212, 0.0, 0.212]:
		var pip := Props.cyl(root, Vector3(x, 0.868, -0.169), 0.025, 0.037, "iron", FACE)
		pip.visibility_range_end = 18
		badges.append(pip)
	return badges
