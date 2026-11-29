class_name JetStandIn
extends Node3D
## T-295: a stand-in Ho 229 airframe for the flight work until the airfield's real Ho229Airframe (its model, parts and
## repair) is merged: the same contract JetFlight reads from any airframe.
##
## The airframe contract (what JetFlight.begin asks of the node it is given; all optional but the transform):
##   global_transform            where the jet stands, its nose toward -Z: the take-off roll starts here
##   runway() -> Dictionary      {center: Vector3, dir: Vector3, length: float, width: float} (else jet.json "runway")
##   build_flight_model() -> Node3D   a fresh visual copy for the flight (else JetFlight copies this node's meshes)
##   jet_returned(xf: Transform3D)    the flight ended on the strip, the jet rolled to a stop at xf
##   jet_lost(at: Vector3)            the jet was shot down / crashed at `at` (the airfield puts a wreck back to repair)
##   parts named engine_l, engine_r, canopy, nose_gear, main_gear (JetFlight retracts the gear in the air)
## JetFlight hides the airframe while it flies and shows it again (moved to the stop) when it lands.

const SPAN: float = 16.8
var returned: int = 0
var lost: int = 0
var strip: Dictionary = {}


func _ready() -> void:
	if get_child_count() == 0:
		var m: Node3D = build_flight_model()
		m.position.y = float((GLData.table("jet").get("flight", {}) as Dictionary).get("body_clearance", 1.1))
		add_child(m)


var solid: bool = true


func runway() -> Dictionary:
	return strip


## The airframe contract's set_solid: its Use area and collider off while it is out (the stand-in only records it).
func set_solid(on: bool) -> void:
	solid = on


func jet_returned(xf: Transform3D) -> void:
	returned += 1
	global_transform = xf


func jet_lost(_at: Vector3) -> void:
	lost += 1


## A flying wing of our own: the planform's top and bottom shells (thick at the centre, thin at the tips), two
## intakes on the nose, a bubble canopy, the gear legs. Grey-green, no markings.
func build_flight_model() -> Node3D:
	return make_model()


static func make_model() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Ho229Model"
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	skin.albedo_color = Color(0.34, 0.37, 0.33)
	skin.roughness = 0.65
	skin.metallic = 0.25
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wing: MeshInstance3D = MeshInstance3D.new()
	wing.name = "Wing"
	wing.mesh = _wing_mesh()
	wing.material_override = skin
	root.add_child(wing)
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.12)
	dark.metallic = 0.6
	for s: float in [-1.0, 1.0]:
		var eng: MeshInstance3D = MeshInstance3D.new()
		eng.name = "engine_l" if s < 0.0 else "engine_r"
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.48
		cm.height = 3.2
		eng.mesh = cm
		eng.material_override = skin
		eng.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		eng.position = Vector3(0.95 * s, 0.32, -1.0)
		root.add_child(eng)
		var intake: MeshInstance3D = MeshInstance3D.new()
		var im: CylinderMesh = CylinderMesh.new()
		im.top_radius = 0.3
		im.bottom_radius = 0.3
		im.height = 0.05
		intake.mesh = im
		intake.material_override = dark
		intake.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		intake.position = Vector3(0.95 * s, 0.32, -2.62)
		root.add_child(intake)
	var canopy: MeshInstance3D = MeshInstance3D.new()
	canopy.name = "canopy"
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.55
	sm.height = 0.9
	canopy.mesh = sm
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.6, 0.65, 0.45)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	canopy.material_override = glass
	canopy.scale = Vector3(1.0, 1.0, 1.9)
	canopy.position = Vector3(0.0, 0.62, -1.3)
	root.add_child(canopy)
	var gear_mat: StandardMaterial3D = StandardMaterial3D.new()
	gear_mat.albedo_color = Color(0.1, 0.1, 0.1)
	for g: Array in [["nose_gear", Vector3(0.0, -0.55, -2.4)], ["main_gear", Vector3(0.0, -0.55, 0.9)]]:
		var leg: Node3D = Node3D.new()
		leg.name = str(g[0])
		leg.position = g[1]
		root.add_child(leg)
		for x: float in ([0.0] if g[0] == "nose_gear" else [-1.6, 1.6]):
			var w: MeshInstance3D = MeshInstance3D.new()
			var wm: CylinderMesh = CylinderMesh.new()
			wm.top_radius = 0.32
			wm.bottom_radius = 0.32
			wm.height = 0.2
			w.mesh = wm
			w.material_override = gear_mat
			w.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			w.position = Vector3(x, -0.25, 0.0)
			leg.add_child(w)
			var st: MeshInstance3D = MeshInstance3D.new()
			var stm: CylinderMesh = CylinderMesh.new()
			stm.top_radius = 0.06
			stm.bottom_radius = 0.06
			stm.height = 0.9
			st.mesh = stm
			st.material_override = gear_mat
			st.position = Vector3(x, 0.2, 0.0)
			leg.add_child(st)
	return root


## The planform (x, z), nose -Z: a swept leading edge and a saw-tooth trailing edge.
static func planform() -> PackedVector2Array:
	var h: float = SPAN * 0.5
	var right: Array = [Vector2(0.0, -3.7), Vector2(2.0, -2.3), Vector2(h, 1.3), Vector2(h - 0.5, 2.0),
		Vector2(4.6, 1.2), Vector2(1.6, 3.1), Vector2(0.0, 2.6)]
	var out: PackedVector2Array = []
	for p: Vector2 in right:
		out.append(p)
	for i: int in range(right.size() - 2, 0, -1):
		out.append(Vector2(-(right[i] as Vector2).x, (right[i] as Vector2).y))
	return out


static func _thick(x: float, top: bool) -> float:
	var k: float = clampf(1.0 - absf(x) / (SPAN * 0.5), 0.0, 1.0)
	return (0.06 + 0.5 * k * k) if top else -(0.04 + 0.32 * k * k)


static func _wing_mesh() -> ArrayMesh:
	var poly: PackedVector2Array = planform()
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for top: bool in [true, false]:
		for i: int in range(0, idx.size(), 3):
			var tri: Array = [idx[i], idx[i + 1], idx[i + 2]] if top else [idx[i], idx[i + 2], idx[i + 1]]
			for j: int in tri:
				var p: Vector2 = poly[j]
				st.add_vertex(Vector3(p.x, _thick(p.x, top), p.y))
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var at: Vector3 = Vector3(a.x, _thick(a.x, true), a.y)
		var ab: Vector3 = Vector3(a.x, _thick(a.x, false), a.y)
		var bt: Vector3 = Vector3(b.x, _thick(b.x, true), b.y)
		var bb: Vector3 = Vector3(b.x, _thick(b.x, false), b.y)
		for v: Vector3 in [at, bt, bb, at, bb, ab]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
