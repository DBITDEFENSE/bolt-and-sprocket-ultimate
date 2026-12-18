extends Node3D
## The evacuation Courier mesh has a +Z nose. The service aircraft is
## independently instanced. It never unlocks or moves the Hangar Two exit.
const Rail := preload("res://gravelight/world/front_train.gd")
var routes: Array[Curve3D] = []
var props: Array[Node3D] = []
var guns: Array[Node3D] = []
var wheels: StaticBody3D
var motor: AudioStreamPlayer3D
var cfg: Dictionary


static func point(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


static func circuit(a: Vector3, b: Vector3, strip_a: float, strip_b: float, altitude: float) -> Curve3D:
	# Outward departure, climbing turn, crossing, opposite base leg and
	# inward landing. A half turn at the apron leaves us facing out again.
	var d := signf(a.x - b.x)
	var arc: Array = [
		a, a + Vector3(8*d,0,0), Vector3(a.x+21*d,0,strip_a-5),
		Vector3(a.x+32*d,0,strip_a), Vector3(a.x+88*d,0,strip_a),
		Vector3(a.x+147*d,15,strip_a), Vector3(a.x+211*d,34,strip_a-9),
		Vector3(a.x+241*d,48,strip_a-59), Vector3(a.x+198*d,altitude,strip_a-107),
		Vector3(a.x+60*d,altitude,strip_a-93), (a+b)*0.5 + Vector3(0,altitude,-44),
		Vector3(b.x-60*d,altitude,strip_b-83), Vector3(b.x-187*d,altitude,strip_b-111),
		Vector3(b.x-247*d,49,strip_b-62), Vector3(b.x-218*d,30,strip_b-9),
		Vector3(b.x-158*d,13,strip_b), Vector3(b.x-100*d,0,strip_b),
		Vector3(b.x-27*d,0,strip_b), Vector3(b.x+4*d,0,strip_b-4),
		Vector3(b.x+9*d,0,b.z+9), Vector3(b.x+6*d,0,b.z), b]
	var rows: Array = []
	for p: Vector3 in arc:
		rows.append([p.x,p.y,p.z])
	return Rail.curve(rows)


static func pose(path: Curve3D, progress: float, bank: float) -> Transform3D:
	var length := path.get_baked_length()
	var offset := smoothstep(0.0, 1.0, progress) * length
	var pos := path.sample_baked(offset, true)
	# Prevent spline overshoot between runway knots and the touchdown.
	pos.y = maxf(pos.y, 0.0)
	var ahead := path.sample_baked(minf(length, offset+1.0), true)
	var behind := path.sample_baked(maxf(0, offset-1.0), true)
	var forward := (ahead-behind).normalized()
	var airborne := smoothstep(0.0, 7.0, pos.y)
	forward.y *= airborne
	var basis := Basis.looking_at(forward.normalized(), Vector3.UP, true)
	var next := path.sample_baked(minf(length, offset+32.0))
	var turn := forward.cross((next-pos).normalized()).y
	return Transform3D(basis * Basis(Vector3.BACK, bank * clampf(turn*3.0, -1, 1) * airborne), pos)


func build(link: Dictionary, config: Dictionary) -> void:
	cfg = config
	for i in 2:
		routes.append(circuit(point(link.points[i]), point(link.points[1-i]), cfg.runway_z[i], cfg.runway_z[1-i], cfg.cruise_m))
	var plane := WorldArt.instance("evac_bomber", "Courier")
	if plane != null:
		add_child(plane)
		for key: String in ["PropL", "PropR"]:
			props.append(WorldArt.part(plane, key))
		WorldArt.part(plane, "Cabin").hide()
		(WorldArt.part(plane, "CloseTrim") as MeshInstance3D).visibility_range_end = 32.0
	# Collision belongs to the parked gear, never to the travelling mesh.
	wheels = StaticBody3D.new()
	wheels.name = "ParkedGear"
	wheels.collision_mask = 0
	add_child(wheels)
	for x: float in [-1.95,1.95,0.0]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.52,2.90,0.96) if x else Vector3(0.29,2.6,0.47)
		c.position = Vector3(x,box.size.y*0.5,1.78 if x else -4.955)
		c.shape = box
		wheels.add_child(c)
	for seat: Dictionary in cfg.seats:
		var gun := Props.group(self, seat.name, point(seat.eye))
		guns.append(gun)
		var hardware := Props.group(gun, "Mount", Vector3(0,-0.27,0))
		Props.obox(hardware, Vector3(0,0,-0.31), Vector3(.19,.23,.62), "olive_steel")
		Props.obox(hardware, Vector3(.153,0,-.35), Vector3(.14,.21,.27), "iron")
		Props.pipe(hardware, Vector3(0,0,-.4), Vector3(0,0,-1.44), .037, "iron")
		Props.pipe(hardware, Vector3(0,0,-1.4), Vector3(0,0,-1.51), .052, "steel")
		Props.bake(hardware)
		gun.rotation.y = PI + deg_to_rad(float(seat.yaw))
	var mount := Props.group(self, "TurretRings", Vector3.ZERO)
	for i in 2:
		var p := guns[i].position
		Props.cyl(mount, p - Vector3.UP*.66, .44,.78, "olive_steel")
		Props.cyl(mount, p - Vector3.UP*.30, .46,.07, "iron")
		Props.cyl(mount, p - Vector3.UP*.37, .45,.04, "yellow_paint")
	Props.bake(mount)
	motor = AudioDirector.make_loop_3d("c47_engines", self, -5.0)


func moving(on: bool) -> void:
	wheels.collision_layer = 0 if on else 1
	if motor != null and on != motor.playing:
		if on:
			motor.play()
		else:
			motor.stop()


func update(side: int, progress: float, running: bool, dt: float) -> void:
	transform = pose(routes[side], progress, deg_to_rad(float(cfg.bank_deg)))
	if running:
		for prop in props:
			prop.rotation.z += 26.0 * dt
		if motor != null:
			motor.pitch_scale = lerpf(.78,1.08,smoothstep(0,20,position.y))


func station(t: Interactable, destination: String) -> void:
	var g := Props.group(t, "Visual", Vector3.ZERO)
	var stand := Props.group(g, "Stand", Vector3.ZERO)
	for x: float in [-0.52,0.52]:
		Props.obox(stand, Vector3(x,0.76,0), Vector3(.09,1.52,.09), "olive_steel")
		Props.obox(stand, Vector3(x,.08,0), Vector3(.2,.16,.44), "iron")
		Props.obox(stand, Vector3(x,1.58,0), Vector3(.10,.18,.1), "glass_amber")
	Props.obox(stand, Vector3(0,1.23,0), Vector3(1.17,.56,.13), "nameplate")
	Props.obox(stand, Vector3(0,.85,0), Vector3(.78,.19,.28), "iron")
	Props.obox(stand, Vector3(0,.965,.13), Vector3(.12,.13,.10), "red_paint")
	Props.bake(stand)
	Interactable.add_label(g, "BOMBER", Vector3(0,1.34,.073), 42, Color("ffcc78"))
	Interactable.add_label(g, destination.to_upper(), Vector3(0,1.12,.074), 24, Color("fff4ce"))
	var tag := Interactable.add_label(g, "SQUAD TRANSPORT", Vector3(0,2.32,0), 38, Color("ffc568"), SurfaceText.FLOAT)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end = 45.0
