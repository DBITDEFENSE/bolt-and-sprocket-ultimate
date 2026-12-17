extends RefCounted
## The shuttle uses the same cached mesh builder as the flak crews' equipment.
## Local triplanar mapping keeps the wagon's worn metal fixed to the moving shell.
const RADIUS := 0.14
const RAIL_TOP := 0.085
const AXLE := RAIL_TOP + RADIUS
const STRIPE := "enamel:#c28630@local"
const FRAME := "loco_black@local"
const SIDES := [-1.0, 1.0]

var _axles: Array[MeshInstance3D] = []
var _lenses: Array[MeshInstance3D] = []
var _levers: Array[MeshInstance3D] = []


func signals(dock: int, locked: bool) -> void:
	for i in _lenses.size():
		_lenses[i].material_override = Mats.get_mat("lamp_red_lit" if locked else ("lamp_green" if i == dock else "lamp_amber"))


func throw_lever(side: int) -> void:
	var lever := _levers[side]
	var pull := lever.create_tween().set_trans(Tween.TRANS_SINE)
	pull.tween_property(lever, "rotation:z", -0.75, 0.19)
	pull.tween_interval(0.26)
	pull.tween_property(lever, "rotation:z", 0.75, 0.25)


func roll(distance: float) -> void:
	for axle in _axles:
		axle.rotation.z = -distance / RADIUS


func track(parent: StaticBody3D) -> void:
	InteractableArt.place(parent, "shuttle_rails", _rail_heads, Vector3.ZERO, false)
	# A single instanced mesh supplies 220 sleepers and their clamp plates.
	var bed := MultiMesh.new()
	bed.transform_format = MultiMesh.TRANSFORM_3D
	bed.mesh = InteractableArt.mesh("shuttle_sleeper", _sleeper)
	bed.instance_count = 220
	for i in bed.instance_count:
		var x := -83.5 + 167.0 * (i + 0.5) / bed.instance_count
		bed.set_instance_transform(i, Transform3D(Basis(Vector3.UP, sin(i * 13.7) * 0.017), Vector3(x, 0, 0.027 * sin(i * 8.3))))
	var ties := MultiMeshInstance3D.new()
	ties.name = "Sleepers"
	ties.multimesh = bed
	ties.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ties)
	for s: float in SIDES:
		var stop := InteractableArt.place(parent, "shuttle_stop", _bumper, Vector3(s * 83.1, 0, 0))
		if s < 0:
			stop.rotation.y = PI


static func _rail_heads(g: Node3D) -> void:
	for s: float in SIDES:
		var z := s * 0.48
		Props.obox(g, Vector3(0, 0.049, z), Vector3(167, 0.042, 0.037), "iron")
		Props.obox(g, Vector3(0, 0.076, z), Vector3(167, 0.018, 0.075), "steel")
		for x in range(-78, 79, 6):
			Props.obox(g, Vector3(x, 0.054, z), Vector3(0.46, 0.026, 0.074), "rust")


static func _sleeper(g: Node3D) -> void:
	Props.obox(g, Vector3(0, 0.01, 0), Vector3(0.21, 0.04, 1.65), "beam")
	for s: float in SIDES:
		Props.obox(g, Vector3(0, 0.034, s * 0.48), Vector3(0.14, 0.016, 0.31), "iron")
		for z: float in [0.38, 0.58]:
			Props.obox(g, Vector3(0, 0.047, s * z), Vector3(0.041, 0.018, 0.039), "iron")


static func _bumper(g: Node3D) -> void:
	for s: float in SIDES:
		Props.obox(g, Vector3(0.12, 0.39, s * 0.48), Vector3(0.17, 0.77, 0.17), "beam")
		Props.strut(g, Vector3(-0.3, 0.08, s * 0.48), Vector3(0, 0.63, s * 0.48), 0.083, "iron")
	Props.obox(g, Vector3(0, 0.58, 0), Vector3(0.16, 0.36, 1.65), "beam")
	Props.obox(g, Vector3(-0.09, 0.64, 0), Vector3(0.025, 0.2, 1.63), "red_paint")
	for i in range(-3, 4):
		Props.obox(g, Vector3(-0.106, 0.64, i * 0.224), Vector3(0.009, 0.19, 0.105), "enamel_white", Vector3(24, 0, 0))
	for s: float in SIDES:
		Props.cyl(g, Vector3(-0.13, 0.45, s * 0.48), 0.105, 0.17, "iron", Vector3(0, 0, 90))


func station(post: StaticBody3D, side: int) -> void:
	InteractableArt.place(post, "shuttle_post", _post)
	var handle := InteractableArt.place(post, "shuttle_lever", _handle, Vector3(0, 1.08, -0.219))
	handle.rotation.z = 0.75
	_levers.append(handle)
	var glow := InteractableArt.ell(post, Vector3(0, 1.53, -0.19), Vector3(0.155, 0.155, 0.097), "lamp_amber")
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lenses.append(glow)
	var name := "I   FLUGFELD" if side == 0 else "II   RAKETENWERK"
	SurfaceText.make(post, name, Vector3(0, 1.892, -0.051), 52, Color("fff0c8"), 0.00215)
	SurfaceText.make(post, "RUF", Vector3(0, 0.94, -0.193), 28, Color("ffedbc"), 0.00255)


static func _post(g: Node3D) -> void:
	Props.obox(g, Vector3(0, 0.075, 0), Vector3(0.4, 0.15, 0.36), "iron")
	Props.obox(g, Vector3(0, 0.49, 0), Vector3(0.245, 0.8, 0.24), "beam")
	Props.obox(g, Vector3(0, 1.25, -0.012), Vector3(0.44, 0.81, 0.31), "iron")
	Props.obox(g, Vector3(0, 1.233, -0.17), Vector3(0.414, 0.72, 0.04), "enamel:#324540")
	for s: float in SIDES:
		Props.obox(g, Vector3(s * 0.2, 1.247, -0.18), Vector3(0.018, 0.724, 0.028), "brass")
		Props.cyl(g, Vector3(s * 0.143, 0.49, -0.06), 0.019, 0.72, "copper")
	for y: float in [0.245, 0.74, 1.65]:
		Props.obox(g, Vector3(0, y, 0), Vector3(0.35, 0.049, 0.26), "iron")
	# Detent quadrant, pivot and oil-darkened brass stops.
	for i in 13:
		var a := -0.81 + 1.62 * i / 12.0
		Props.obox(g, Vector3(0.181 * sin(a), 1.08 + 0.181 * cos(a), -0.193),
			Vector3(0.01, 0.03 if i % 3 == 0 else 0.016, 0.005), "enamel_white", Vector3(0, 0, -rad_to_deg(a)))
	Props.cyl(g, Vector3(0, 1.08, -0.19), 0.071, 0.043, "brass", Vector3(90, 0, 0))
	InteractableArt.ring(g, Vector3(0, 1.53, -0.192), 0.1, 0.026, "brass", Vector3(90, 0, 0))
	Props.obox(g, Vector3(0, 1.65, -0.06), Vector3(0.49, 0.032, 0.41), "iron", Vector3(-5, 0, 0))
	Props.obox(g, Vector3(0, 1.73, 0), Vector3(0.18, 0.24, 0.07), "iron")
	Props.obox(g, Vector3(0, 1.88, 0), Vector3(1.12, 0.345, 0.072), "brass")
	Props.obox(g, Vector3(0, 1.88, -0.038), Vector3(1.084, 0.309, 0.018), "nameplate")
	for x: float in SIDES:
		for y: float in SIDES:
			InteractableArt.dot(g, Vector3(x * 0.512, 1.88 + y * 0.132, -0.045), 0.012, "brass")


static func _handle(g: Node3D) -> void:
	Props.obox(g, Vector3(0, 0.135, 0), Vector3(0.043, 0.287, 0.026), "steel")
	Props.cyl(g, Vector3.ZERO, 0.036, 0.053, "iron", Vector3(90, 0, 0))
	InteractableArt.ell(g, Vector3(0, 0.254, -0.025), Vector3(0.096, 0.114, 0.104), "enamel:#b6381d")


func carriage(car: AnimatableBody3D) -> void:
	InteractableArt.place(car, "shuttle_tub", _tub)
	for s: float in SIDES:
		_axles.append(InteractableArt.place(car, "shuttle_axle", _axle, Vector3(s * 0.63, AXLE, 0)))
		var label := SurfaceText.make(car, "F  07", Vector3(0, 0.713, s * 0.634), 42, Color("fff0c8"), 0.00325)
		if s > 0:
			label.rotation.y = 0


static func _sheet(key: String, tint: Color) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = MaterialLibrary.texture(key, "albedo")
	m.orm_texture = MaterialLibrary.texture(key, "orm")
	m.normal_enabled = true
	m.normal_texture = MaterialLibrary.texture(key, "normal")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 1.6
	return m


static func _tub(g: Node3D) -> void:
	var skin := _sheet("wreck", Color("dbd7bd"))
	var tread := _sheet("deck_plate", Color("aab2b0"))
	Props.obox(g, Vector3(0, 0.338, 0), Vector3(1.99, 0.064, 1.23), FRAME).material_override = tread
	for s: float in SIDES:
		Props.obox(g, Vector3(0, 0.247, s * 0.3), Vector3(2.0, 0.13, 0.069), FRAME)
		Props.obox(g, Vector3(0, 0.685, s * 0.594), Vector3(1.97, 0.662, 0.049), FRAME).material_override = skin
		Props.obox(g, Vector3(0, 0.712, s * 0.624), Vector3(0.48, 0.214, 0.012), FRAME)
		Props.obox(g, Vector3(0, 0.922, s * 0.621), Vector3(1.98, 0.084, 0.012), STRIPE)
		Props.obox(g, Vector3(0, 1.02, s * 0.601), Vector3(2.012, 0.062, 0.1), FRAME)
		Props.obox(g, Vector3(0, 0.395, s * 0.609), Vector3(1.98, 0.071, 0.082), FRAME)
		for x: float in [-0.945, -0.34, 0.34, 0.945]:
			Props.obox(g, Vector3(x, 0.701, s * 0.628), Vector3(0.064, 0.59, 0.043), FRAME)
			InteractableArt.rivets(g, Vector3(x, 0.413, s * 0.649), Vector3(x, 0.985, s * 0.649), 4, 0.012)
		# Interior grab rail and folded-over trunnion brackets.
		Props.cyl(g, Vector3(0, 0.937, s * 0.49), 0.018, 1.38, "steel", Vector3(0, 0, 90))
		for x: float in [-0.63, 0.63]:
			Props.obox(g, Vector3(x, 0.934, s * 0.531), Vector3(0.047, 0.062, 0.115), FRAME)
			Props.obox(g, Vector3(x, 0.31, s * 0.604), Vector3(0.172, 0.205, 0.07), FRAME)
			Props.cyl(g, Vector3(x, AXLE, s * 0.604), 0.07, 0.091, FRAME, Vector3(90, 0, 0))
			Props.cyl(g, Vector3(x, AXLE, s * 0.65), 0.039, 0.013, "brass", Vector3(90, 0, 0))
		Props.obox(g, Vector3(s * 0.956, 0.695, 0), Vector3(0.05, 0.657, 1.164), FRAME).material_override = skin
		Props.obox(g, Vector3(s * 0.956, 1.02, 0), Vector3(0.092, 0.062, 1.134), FRAME)
		for i in range(-3, 4):
			Props.obox(g, Vector3(s * 0.985, 0.662, i * 0.145), Vector3(0.012, 0.37, 0.057), STRIPE, Vector3(27, 0, 0))
		Props.cyl(g, Vector3(s * 1.01, 0.38, 0), 0.078, 0.16, FRAME, Vector3(0, 0, 90))
		Props.cyl(g, Vector3(s * 1.088, 0.38, 0), 0.104, 0.032, "steel", Vector3(0, 0, 90))
	# A hand brake visible from inside the tub, clear of the rider's standing room.
	Props.cyl(g, Vector3(0.856, 0.764, 0), 0.043, 0.2, FRAME, Vector3(0, 0, 90))
	InteractableArt.ring(g, Vector3(0.784, 0.764, 0), 0.174, 0.022, "red_paint", Vector3(0, 0, 90))
	for i in 3:
		var a := TAU * i / 3
		Props.strut(g, Vector3(0.784,0.764,0), Vector3(0.784,0.764 + 0.16 * sin(a),0.16 * cos(a)), 0.018, "red_paint", true)


static func _axle(g: Node3D) -> void:
	Props.cyl(g, Vector3.ZERO, 0.034, 1.22, FRAME, Vector3(90, 0, 0))
	for s: float in SIDES:
		InteractableArt.tube(g, Vector3(0, 0, s * 0.48), Vector3(2 * RADIUS, 0.086, 2 * RADIUS), FRAME, Vector3(90, 0, 0))
		InteractableArt.tube(g, Vector3(0, 0, s * 0.426), Vector3(0.306, 0.021, 0.306), FRAME, Vector3(90, 0, 0))
		InteractableArt.ring(g, Vector3(0, 0, s * 0.524), RADIUS, 0.012, "steel", Vector3(90, 0, 0))
		for i in 4:
			var angle := TAU * i / 4.0
			InteractableArt.dot(g, Vector3(0.096 * cos(angle), 0.096 * sin(angle), s * 0.523), 0.012, "steel")
