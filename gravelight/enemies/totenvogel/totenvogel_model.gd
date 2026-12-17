class_name TotenvogelModel
extends Node3D
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL's look, built in code (our own work, no downloaded model; no
## real insignia: a black doped envelope with pale ribs showing through, a walkway along the spine, armour plates over
## the five gas cells, a gondola under the bow third with lit windows, four engine pods on outriggers, six turrets,
## cruciform fins carrying the game's own plain mark: a dark red disc with a pale bar). Numbers: totenvogel.json
## "model" (colours, LOD distances, resolution, the fire pool's size).
##
## Three LODs of the envelope (lod_m: within the first, to the second, beyond; low / handheld / web never draw the
## nearest: capped_lod). One opaque vertex-coloured material for all of it, one unshaded glow material (lamps, the
## windows, the cells' glow, the propeller discs' sheen). The parts' own meshes (turrets, pods, plates, cells, the
## gondola) are children of their TotenvogelPart nodes, so a destroyed part blackens or falls where it is.
## The look per phase: turrets shot away blacken and droop; a dead engine burns and trails smoke and its propeller
## stops; phase 3 lifts the armour plates off the spine and the cells glow through; phase 4 sets the stern burning;
## a landed wreck burns where it lies, an air kill breaks up and falls. Fire and smoke come from a fixed pool of
## GPU emitters built once (fire_puffs particles in all); the soft shadow blob under the hull is one unshaded quad
## laid on the ground below it every frame.
## T-369's second round (the lead: "the fall must look like a kill"): every destroyed part leaves a burnt hole (a dark
## disc with a glowing rim, from a pool of 16 built once) and smoke from it; a dead gas cell burns with heavy smoke; in
## phase 4 the stern and the midships burn with heavy smoke trailing behind (the emitters work in world space), the
## ship lists (TotenvogelShip: fall.list_deg) and sheds burning ribs (the debris attack). The emitters are 16 in a fixed
## pool, fire_puffs particles in all (unchanged); when every one is in use the one lit longest ago moves to the new fire.

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const EMITTERS: int = 16
const HOLES: int = 16

var ship: Node3D = null                  # TotenvogelShip
var lod_meshes: Array[MeshInstance3D] = []
var capped: bool = false
var shadow: MeshInstance3D = null
var _c: Dictionary = {}
var _m: Dictionary = {}
var _mat: StandardMaterial3D = null
var _glow: StandardMaterial3D = null
var _dead_mat: StandardMaterial3D = null
var _cell_mat: StandardMaterial3D = null
var _props: Dictionary = {}              # engine slot -> [propeller node, spin rad/s]
var _plates: Array[Node3D] = []
var _plate_lift: float = 0.0
var _plates_open: bool = false
var _emit: Array = []                    # {node: GPUParticles3D, used: bool, fire: bool, at: float}
var _heavy_proc: ParticleProcessMaterial = null
var _holes: Array[MeshInstance3D] = []
var holes_shown: int = 0
var _fire_proc: ParticleProcessMaterial = null
var _smoke_proc: ParticleProcessMaterial = null
var _fire_draw: QuadMesh = null
var _smoke_draw: QuadMesh = null
var _breakup_t: float = -1.0
var _t: float = 0.0
var drone: AudioStreamPlayer3D = null    # the engines' loop (totenvogel_drone), quieter per engine lost


func _ready() -> void:
	_c = R.cfg()
	_m = R.sec("model", _c)
	capped = str(GLSettings.gfx("gfx_lod")) == "low" or OS.has_feature("web")
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.82
	_mat.metallic = 0.05
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = _col("lamp_color", Color(1.0, 0.85, 0.55))
	_dead_mat = StandardMaterial3D.new()
	_dead_mat.albedo_color = Color(0.04, 0.035, 0.03)
	_dead_mat.roughness = 1.0
	_cell_mat = StandardMaterial3D.new()
	_cell_mat.albedo_color = _col("cell_glow", Color(0.95, 0.6, 0.25)) * 0.6
	_cell_mat.emission_enabled = true
	_cell_mat.emission = _col("cell_glow", Color(0.95, 0.6, 0.25))
	_cell_mat.emission_energy_multiplier = 1.6
	_build_envelope()
	_build_parts()
	_build_fins()
	_build_lamps()
	_build_pool()
	_build_holes()
	_build_shadow()
	var snd: Dictionary = R.sec("sounds", _c)
	var key: String = str(snd.get("drone", "totenvogel_drone"))
	if AudioDirector.has_sound(key):
		drone = AudioDirector.make_loop_3d(key, self, float(snd.get("drone_db", 6.0)))
		if drone != null:
			drone.unit_size = 60.0
			drone.max_distance = 2200.0
			drone.play()


func _col(key: String, fallback: Color) -> Color:
	var a: Variant = _m.get(key, null)
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return fallback


func _len() -> float:
	return R.f("ship", "length_m", 170.0, _c)


func _rad() -> float:
	return R.f("ship", "radius_m", 13.5, _c)


## The envelope's radius at z (ship space, -z the bow): a blunt bow, a long parallel middle, a tapered tail.
func radius_at(z: float) -> float:
	var half: float = _len() * 0.5
	var u: float = clampf(z / half, -1.0, 1.0)
	if u < 0.0:
		return _rad() * pow(maxf(0.0, 1.0 - pow(-u, 3.2)), 0.5)
	return _rad() * pow(maxf(0.0, 1.0 - pow(u, 2.2)), 0.62)


# ================================================================== the envelope (three LODs)

func _build_envelope() -> void:
	var segs: Array = _m.get("hull_segments", [44, 20, 10])
	var rings: Array = _m.get("hull_rings", [72, 30, 12])
	var ribs: Array = _m.get("ribs", [36, 12, 0])
	var lod_m: Array = _m.get("lod_m", [400.0, 900.0])
	for lod: int in 3:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_revolve(st, int(segs[lod]), int(rings[lod]), int(ribs[lod]))
		if lod < 2:
			_walkway(st)
		st.generate_normals()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Hull_LOD%d" % lod
		mi.mesh = st.commit()
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		lod_meshes.append(mi)
	set_lod_ranges(float(lod_m[0]), float(lod_m[1]))


## The bands: LOD0 within near_m, LOD1 to far_m, LOD2 beyond (capped: LOD1 from the start).
func set_lod_ranges(near_m: float, far_m: float) -> void:
	for i: int in lod_meshes.size():
		var mi: MeshInstance3D = lod_meshes[i]
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		match i:
			0:
				mi.visible = not capped
				mi.visibility_range_begin = 0.0
				mi.visibility_range_end = near_m
			1:
				mi.visibility_range_begin = 0.0 if capped else near_m
				mi.visibility_range_end = far_m
			_:
				mi.visibility_range_begin = far_m
				mi.visibility_range_end = 0.0


## The envelope as a body of revolution: dark doped fabric with pale ribs (rings) and girders (lines) showing through
## (vertex colours: the rib colour blended in by rib_alpha).
func _revolve(st: SurfaceTool, segs: int, rings: int, ribs: int) -> void:
	var half: float = _len() * 0.5
	var hull: Color = _col("hull_color", Color(0.05, 0.05, 0.06))
	var rib: Color = hull.lerp(_col("rib_color", Color(0.62, 0.58, 0.5)), float(_m.get("rib_alpha", 0.5)))
	var girder: Color = hull.lerp(rib, 0.55)
	var zs: PackedFloat32Array = PackedFloat32Array()
	for i: int in rings + 1:
		var u: float = float(i) / float(rings)
		# more rings at the ends, where the profile bends
		var w: float = -cos(u * PI)
		zs.append(w * half)
	for i: int in rings:
		var z0: float = zs[i]
		var z1: float = zs[i + 1]
		var r0: float = radius_at(z0)
		var r1: float = radius_at(z1)
		for j: int in segs:
			var a0: float = TAU * float(j) / float(segs)
			var a1: float = TAU * float(j + 1) / float(segs)
			var on_rib: bool = ribs > 0 and _near_rib(z0, z1, ribs, half)
			var on_girder: bool = ribs > 0 and j % maxi(1, segs / 8) == 0
			var c: Color = rib if on_rib else (girder if on_girder else hull.lerp(rib, 0.06 * sin(a0 * 3.0 + z0 * 0.07)))
			var p00: Vector3 = Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p01: Vector3 = Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p10: Vector3 = Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var p11: Vector3 = Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			_quad(st, p00, p10, p11, p01, c)


func _near_rib(z0: float, z1: float, ribs: int, half: float) -> bool:
	var step: float = (half * 2.0) / float(ribs + 1)
	var k: float = floor((z0 + half) / step)
	var rz: float = -half + (k + 1.0) * step
	return rz >= z0 and rz < z1 + 0.6


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(c)
	st.set_color(col)
	st.add_vertex(d)


## A box (xf: its centre and axes) into the surface.
func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for i: int in 8:
		p.append(xf * Vector3(h.x * (1.0 if i & 1 else -1.0), h.y * (1.0 if i & 2 else -1.0), h.z * (1.0 if i & 4 else -1.0)))
	_quad(st, p[0], p[2], p[3], p[1], col)   # -z
	_quad(st, p[4], p[5], p[7], p[6], col)   # +z
	_quad(st, p[0], p[1], p[5], p[4], col)   # -y
	_quad(st, p[2], p[6], p[7], p[3], col)   # +y
	_quad(st, p[0], p[4], p[6], p[2], col)   # -x
	_quad(st, p[1], p[3], p[7], p[5], col)   # +x


## The walkway along the spine (the deck the bombs and the parachutes land on): pale boards and a rail.
func _walkway(st: SurfaceTool) -> void:
	var w: float = R.f("ship", "deck_w_m", 6.0, _c)
	var l: float = R.f("ship", "deck_len_m", 120.0, _c)
	var y: float = _rad() + 0.12
	var boards: Color = _col("rib_color", Color(0.62, 0.58, 0.5)) * 0.55
	_box(st, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(w * 0.7, 0.25, l), Color(boards, 1.0))
	for sx: float in [-1.0, 1.0]:
		_box(st, Transform3D(Basis.IDENTITY, Vector3(sx * w * 0.38, y + 0.6, 0)), Vector3(0.12, 0.12, l), _col("metal_color", Color(0.22, 0.22, 0.23)))


# ================================================================== the parts' meshes

func _build_parts() -> void:
	var metal: Color = _col("metal_color", Color(0.22, 0.22, 0.23))
	var hull: Color = _col("hull_color", Color(0.05, 0.05, 0.06))
	for pn: Variant in ship.get(&"parts"):
		var p: Node3D = pn as Node3D
		var kind: StringName = StringName(str(p.get(&"kind")))
		var v: Node3D = Node3D.new()
		v.name = "Look"
		p.add_child(v)
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			&"flak":
				_turret(st, p, metal)
			&"engine":
				_engine(st, p, v, metal)
			&"gas_cell":
				_plate(p, hull)
			&"gondola":
				_gondola(st, v, metal, hull)
		st.generate_normals()
		var arr: ArrayMesh = st.commit()
		if arr.get_surface_count() > 0:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "Mesh"
			mi.mesh = arr
			mi.material_override = _mat
			mi.visibility_range_end = 1600.0
			v.add_child(mi)
		if kind == &"gas_cell":
			var cell: MeshInstance3D = MeshInstance3D.new()
			cell.name = "Cell"
			var sm: SphereMesh = SphereMesh.new()
			sm.radius = 5.0
			sm.height = 4.0
			sm.radial_segments = 16
			sm.rings = 6
			sm.is_hemisphere = true
			cell.mesh = sm
			cell.material_override = _cell_mat
			cell.position = Vector3(0.0, -1.6, 0.0)
			cell.visible = false
			v.add_child(cell)
		p.set(&"visual", v)


## A turret: a squat drum on a ring, twin barrels, a lamp (the flak's tell starts there).
func _turret(st: SurfaceTool, p: Node3D, metal: Color) -> void:
	var up: Vector3 = Vector3(p.position.x, p.position.y, 0.0).normalized() if absf(p.position.z) < 80.0 else Vector3(0.0, 0.0, signf(p.position.z))
	var b: Basis = _basis_up(up)
	_cyl(st, Transform3D(b, Vector3.ZERO), 2.4, 2.0, 1.6, 14, metal)
	_cyl(st, Transform3D(b, b.y * 1.2), 1.6, 1.2, 1.0, 12, metal.darkened(0.2))
	for sx: float in [-0.5, 0.5]:
		var fwd: Vector3 = b.z if absf(p.position.z) < 80.0 else Vector3(0.0, 1.0, 0.0)
		var bx: Basis = _basis_up(-fwd)
		_cyl(st, Transform3D(bx, b.y * 1.3 + b.x * sx - fwd * 2.6), 0.18, 0.22, 4.4, 8, metal.darkened(0.35))


func _engine(st: SurfaceTool, p: Node3D, v: Node3D, metal: Color) -> void:
	var side: float = signf(p.position.x)
	# the outrigger back to the hull
	var to_hull: float = absf(p.position.x) - _rad() * 0.85
	_box(st, Transform3D(Basis.IDENTITY, Vector3(-side * to_hull * 0.5, 1.2, 0.0)), Vector3(to_hull, 0.5, 2.2), metal)
	_box(st, Transform3D(Basis(Vector3.FORWARD, side * 0.5), Vector3(-side * to_hull * 0.5, 3.2, 0.0)), Vector3(0.35, 4.6, 0.35), metal)
	# the nacelle along the hull
	var b: Basis = _basis_up(Vector3(0, 0, -1))
	_cyl(st, Transform3D(b, Vector3(0, 0, -2.0)), 2.0, 2.4, 9.0, 14, metal.darkened(0.1))
	_cyl(st, Transform3D(b, Vector3(0, 0, -6.8)), 1.2, 2.0, 1.4, 14, metal.darkened(0.3))
	# the propeller at the stern end (pushers): a hub and four blades, spun by step()
	var prop: Node3D = Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(0, 0, 3.0)
	v.add_child(prop)
	var pst: SurfaceTool = SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 4:
		var bb: Basis = Basis(Vector3.BACK, TAU * float(k) / 4.0)
		_box(pst, Transform3D(bb, bb * Vector3(0, 2.6, 0)), Vector3(0.5, 5.0, 0.12), Color(0.1, 0.09, 0.08))
	_box(pst, Transform3D.IDENTITY, Vector3(0.9, 0.9, 0.9), metal)
	pst.generate_normals()
	var pm: MeshInstance3D = MeshInstance3D.new()
	pm.mesh = pst.commit()
	pm.material_override = _mat
	pm.visibility_range_end = 1200.0
	prop.add_child(pm)
	_props[int(p.get(&"slot"))] = [prop, 9.0]


## An armour plate over a gas cell (lifted off in phase 3).
func _plate(p: Node3D, hull: Color) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), Vector3(9.0, 0.5, 16.0), hull.lerp(_col("metal_color", Color(0.22, 0.22, 0.23)), 0.6))
	for k: int in 3:
		_box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, -5.0 + 5.0 * float(k))), Vector3(9.2, 0.15, 0.5), _col("rib_color", Color(0.6, 0.55, 0.5)) * 0.5)
	st.generate_normals()
	var plate: MeshInstance3D = MeshInstance3D.new()
	plate.name = "Plate"
	plate.mesh = st.commit()
	plate.material_override = _mat
	plate.visibility_range_end = 1600.0
	add_child(plate)
	plate.position = p.position + Vector3(0, 0.5, 0)
	_plates.append(plate)


func _gondola(st: SurfaceTool, v: Node3D, metal: Color, hull: Color) -> void:
	var gl: float = R.f("ship", "gondola_len_m", 26.0, _c)
	var gw: float = R.f("ship", "gondola_w_m", 6.0, _c)
	var gh: float = R.f("ship", "gondola_h_m", 5.0, _c)
	_box(st, Transform3D.IDENTITY, Vector3(gw, gh, gl), hull.lerp(metal, 0.5))
	_box(st, Transform3D(Basis.IDENTITY, Vector3(0, gh * 0.5 + 0.3, 0)), Vector3(gw * 0.7, 0.6, gl * 0.9), metal)
	# the bow's rounded nose and the struts up to the envelope
	_cyl(st, Transform3D(_basis_up(Vector3(0, 0, -1)), Vector3(0, 0, -gl * 0.5 - 0.8)), gw * 0.25, gw * 0.5, 1.6, 10, hull.lerp(metal, 0.5))
	for sz: float in [-0.35, 0.35]:
		for sx: float in [-1.0, 1.0]:
			_box(st, Transform3D(Basis.IDENTITY, Vector3(sx * gw * 0.35, gh * 0.5 + 1.6, sz * gl)), Vector3(0.25, 3.0, 0.25), metal)
	# the lit windows (a band each side and the bow)
	var win: MeshInstance3D = MeshInstance3D.new()
	var wst: SurfaceTool = SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		for k: int in 7:
			_box(wst, Transform3D(Basis.IDENTITY, Vector3(sx * (gw * 0.5 + 0.02), gh * 0.12, -gl * 0.4 + float(k) * gl * 0.13)), Vector3(0.05, 1.0, 1.8), Color.WHITE)
	_box(wst, Transform3D(Basis.IDENTITY, Vector3(0, gh * 0.12, -gl * 0.5 - 0.05)), Vector3(gw * 0.7, 1.0, 0.05), Color.WHITE)
	win.mesh = wst.commit()
	win.material_override = _glow
	win.name = "Windows"
	win.visibility_range_end = 1600.0
	v.add_child(win)


func _basis_up(up: Vector3) -> Basis:
	var u: Vector3 = up.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(u.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = ref.cross(u).normalized()
	var z: Vector3 = x.cross(u).normalized()
	return Basis(x, u, z)


## A cylinder along the basis' y (r0 at the bottom, r1 at the top), centred at xf.origin.
func _cyl(st: SurfaceTool, xf: Transform3D, r0: float, r1: float, h: float, seg: int, col: Color) -> void:
	for j: int in seg:
		var a0: float = TAU * float(j) / float(seg)
		var a1: float = TAU * float(j + 1) / float(seg)
		var b0: Vector3 = xf * Vector3(cos(a0) * r0, -h * 0.5, sin(a0) * r0)
		var b1: Vector3 = xf * Vector3(cos(a1) * r0, -h * 0.5, sin(a1) * r0)
		var t0: Vector3 = xf * Vector3(cos(a0) * r1, h * 0.5, sin(a0) * r1)
		var t1: Vector3 = xf * Vector3(cos(a1) * r1, h * 0.5, sin(a1) * r1)
		_quad(st, b0, t0, t1, b1, col)
		var ct: Vector3 = xf * Vector3(0, h * 0.5, 0)
		st.set_color(col)
		st.add_vertex(ct)
		st.set_color(col)
		st.add_vertex(t1)
		st.set_color(col)
		st.add_vertex(t0)


# ================================================================== the fins, the lamps

## Four fins at the tail, each with the game's own mark (a dark red disc, a pale bar: no real insignia).
func _build_fins() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = _len() * 0.5
	var hull: Color = _col("hull_color", Color(0.05, 0.05, 0.06))
	var mark: Color = _col("mark_color", Color(0.62, 0.09, 0.08))
	var pale: Color = _col("rib_color", Color(0.62, 0.58, 0.5))
	for k: int in 4:
		var ang: float = PI * 0.5 * float(k) + PI * 0.25 * 0.0
		var dir: Vector3 = Vector3(cos(ang), sin(ang), 0.0)
		var z: float = half * 0.72
		var r: float = radius_at(z)
		var b: Basis = Basis(Vector3.BACK, ang - PI * 0.5)
		# the fin: a tapered slab out from the hull
		var c: Vector3 = dir * (r + 6.0) + Vector3(0, 0, z + 4.0)
		_box(st, Transform3D(b, c), Vector3(0.6, 12.0, 22.0), hull.lerp(pale, 0.08))
		# the mark on both faces
		for sx: float in [-1.0, 1.0]:
			var nrm: Vector3 = b.x * sx
			_disc(st, c + nrm * 0.32 + Vector3(0, 0, 2.0), nrm, b.y, 3.2, mark)
			_box(st, Transform3D(b, c + nrm * 0.36 + Vector3(0, 0, 2.0)), Vector3(0.04, 4.4, 0.9), pale)
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Fins"
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.visibility_range_end = 1600.0
	add_child(mi)


func _disc(st: SurfaceTool, c: Vector3, nrm: Vector3, up: Vector3, r: float, col: Color) -> void:
	var right: Vector3 = up.cross(nrm).normalized()
	for j: int in 16:
		var a0: float = TAU * float(j) / 16.0
		var a1: float = TAU * float(j + 1) / 16.0
		st.set_color(col)
		st.add_vertex(c)
		st.set_color(col)
		st.add_vertex(c + (right * cos(a1) + up * sin(a1)) * r)
		st.set_color(col)
		st.add_vertex(c + (right * cos(a0) + up * sin(a0)) * r)


func _build_lamps() -> void:
	var n: int = int(_m.get("lamps", 18))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = _len() * 0.5
	for i: int in n:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var z: float = lerpf(-half * 0.8, half * 0.7, float(i / 2) / float(maxi(1, n / 2 - 1)))
		var r: float = radius_at(z)
		_box(st, Transform3D(Basis.IDENTITY, Vector3(side * r * 0.96, -r * 0.3, z)), Vector3(0.9, 0.9, 0.9), Color.WHITE)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Lamps"
	mi.mesh = st.commit()
	mi.material_override = _glow
	mi.visibility_range_end = 1800.0
	add_child(mi)
	_build_running_lights()


## T-369 second round (the lead: "findable at night without the HUD"): running lights a pilot sees from kilometres
## off: red to port, green to starboard, white at the nose and the tail, red on the fin tips; soft sprites in an HDR
## colour (the glow picks them up at night; by day they are small warm dots). model.running_light_m: their size.
var running_lights: Array[MeshInstance3D] = []


func _build_running_lights() -> void:
	var size: float = float(_m.get("running_light_m", 9.0))
	var half: float = _len() * 0.5
	var rad: float = _rad()
	var spots: Array = [
		[Vector3(-rad * 1.02, 0.0, -half * 0.15), Color(3.2, 0.25, 0.15)],
		[Vector3(rad * 1.02, 0.0, -half * 0.15), Color(0.25, 3.0, 0.5)],
		[Vector3(0.0, 0.0, -half * 1.0), Color(2.6, 2.4, 2.0)],
		[Vector3(0.0, 0.0, half * 1.0), Color(2.6, 2.4, 2.0)],
		[Vector3(0.0, rad * 1.5, half * 0.9), Color(3.2, 0.25, 0.15)],
		[Vector3(0.0, -rad * 1.5, half * 0.9), Color(3.2, 0.25, 0.15)],
	]
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(size, size)
	for i: int in spots.size():
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = TotenvogelFx._puff_tex()
		m.albedo_color = spots[i][1]
		m.no_depth_test = false
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "RunningLight%d" % i
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = spots[i][0]
		add_child(mi)
		running_lights.append(mi)


# ================================================================== fire and smoke (a fixed pool)

func _build_pool() -> void:
	var total: int = int(_m.get("fire_puffs", 220))
	var per: int = maxi(8, total / EMITTERS)
	var gc: Color = _col("glow_color", Color(1.0, 0.45, 0.15))
	_fire_proc = ParticleProcessMaterial.new()
	_fire_proc.direction = Vector3(0, 1, 0)
	_fire_proc.spread = 25.0
	_fire_proc.initial_velocity_min = 3.0
	_fire_proc.initial_velocity_max = 7.0
	_fire_proc.gravity = Vector3(0, 2.0, 0)
	_fire_proc.scale_min = 2.0
	_fire_proc.scale_max = 4.5
	_fire_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_fire_proc.emission_sphere_radius = 2.0
	var fg: Gradient = Gradient.new()
	fg.set_color(0, Color(gc.r, gc.g * 1.3, gc.b, 1.0))
	fg.set_color(1, Color(0.15, 0.12, 0.1, 0.0))
	var fgt: GradientTexture1D = GradientTexture1D.new()
	fgt.gradient = fg
	_fire_proc.color_ramp = fgt
	_smoke_proc = _fire_proc.duplicate() as ParticleProcessMaterial
	_smoke_proc.initial_velocity_min = 2.0
	_smoke_proc.initial_velocity_max = 4.0
	_smoke_proc.scale_min = 4.0
	_smoke_proc.scale_max = 9.0
	var sg: Gradient = Gradient.new()
	sg.set_color(0, Color(0.12, 0.11, 0.1, 0.34))
	sg.set_color(1, Color(0.2, 0.19, 0.18, 0.0))
	var sgt: GradientTexture1D = GradientTexture1D.new()
	sgt.gradient = sg
	_smoke_proc.color_ramp = sgt
	# heavy smoke (a dead cell, the fall): big, dark, long-lived, so it trails behind the moving hull as a column
	_heavy_proc = _smoke_proc.duplicate() as ParticleProcessMaterial
	_heavy_proc.scale_min = 10.0
	_heavy_proc.scale_max = 22.0
	_heavy_proc.initial_velocity_min = 1.0
	_heavy_proc.initial_velocity_max = 3.0
	_heavy_proc.emission_sphere_radius = 4.0
	var hg: Gradient = Gradient.new()
	hg.set_color(0, Color(0.05, 0.045, 0.04, 0.42))
	hg.set_color(1, Color(0.16, 0.15, 0.14, 0.0))
	var hgt: GradientTexture1D = GradientTexture1D.new()
	hgt.gradient = hg
	_heavy_proc.color_ramp = hgt
	_fire_proc.scale_min = 3.0
	_fire_proc.scale_max = 7.0
	_fire_draw = _draw_quad(true)
	_smoke_draw = _draw_quad(false)
	for i: int in EMITTERS:
		var e: GPUParticles3D = GPUParticles3D.new()
		e.name = "Fire%d" % i
		e.amount = per
		e.lifetime = 2.2 if i % 2 == 0 else 6.0
		e.process_material = _fire_proc if i % 2 == 0 else _smoke_proc
		e.draw_pass_1 = _fire_draw if i % 2 == 0 else _smoke_draw
		e.local_coords = false
		e.emitting = false
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 160, 120))
		e.top_level = false
		add_child(e)
		_emit.append({"node": e, "used": false, "fire": i % 2 == 0, "at": 0.0})


func _draw_quad(fire: bool) -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1, 1)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = TotenvogelFx._puff_tex()
	if fire:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	return q


## A fire and its smoke from the pool at ship-space `at` (heavy: the dark column; smoke_only: no flames). When every
## emitter of a kind is lit, the one lit longest ago moves here. False only without a pool.
func burn(at: Vector3, heavy: bool = false, smoke_only: bool = false) -> bool:
	var got: int = 0
	for want_fire: bool in ([false] if smoke_only else [true, false]):
		var e: Dictionary = _take(want_fire)
		if e.is_empty():
			continue
		var n: GPUParticles3D = e["node"]
		n.position = at + (Vector3(0, 2.0, 0) if not want_fire else Vector3.ZERO)
		if not want_fire:
			n.process_material = _heavy_proc if heavy else _smoke_proc
			n.lifetime = 3.4 if heavy else 2.6
			n.amount_ratio = 0.5
			Effects.smoke_budget.start(n)
		else:
			n.emitting = true
		e["used"] = true
		e["at"] = _t
		got += 1
	return got > 0


func _take(fire: bool) -> Dictionary:
	var oldest: Dictionary = {}
	for e: Dictionary in _emit:
		if bool(e["fire"]) != fire:
			continue
		if not bool(e["used"]):
			return e
		if oldest.is_empty() or float(e["at"]) < float(oldest["at"]):
			oldest = e
	return oldest


# ================================================================== burnt holes (a fixed pool)

func _build_holes() -> void:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 0.66, 0.8, 1.0])
	var gc: Color = _col("glow_color", Color(1.0, 0.45, 0.15))
	g.colors = PackedColorArray([Color(0.01, 0.01, 0.01, 1.0), Color(0.03, 0.025, 0.02, 1.0), Color(gc.r, gc.g, gc.b, 1.0), Color(gc.r * 0.5, gc.g * 0.3, 0.02, 0.8), Color(0.0, 0.0, 0.0, 0.0)])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = tex
	var q: PlaneMesh = PlaneMesh.new()
	q.size = Vector2(1, 1)
	for i: int in HOLES:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Hole%d" % i
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_holes.append(mi)


## A burnt hole where a part was: on the hull's skin under it (outward from the axis), the part's size and more.
func hole(part: Node3D) -> void:
	if holes_shown >= _holes.size():
		return
	var kind: StringName = StringName(str(part.get(&"kind")))
	var at: Vector3 = part.position
	var out: Vector3 = Vector3(at.x, at.y, 0.0)
	if out.length() < 0.5 or absf(at.z) > _len() * 0.47:
		out = Vector3(0.0, 0.0, signf(at.z)) if absf(at.z) > _len() * 0.47 else Vector3.UP
	out = out.normalized()
	var r: float = radius_at(at.z) if out.z == 0.0 else 0.5
	var skin: Vector3 = Vector3(0.0, 0.0, at.z) + out * (r + 0.25) if out.z == 0.0 else at + out * 0.6
	if kind == &"engine":
		skin = at + Vector3(0.0, 0.0, -2.0)   # (the pod's own place: it hangs off the hull on its outrigger)
	var size: float = float(R.part_cfg(kind, _c).get("radius", 4.0)) * (2.4 if kind == &"gas_cell" else 1.8)
	var mi: MeshInstance3D = _holes[holes_shown]
	mi.transform = Transform3D(_basis_up(out).scaled(Vector3(size, 1.0, size if kind != &"gas_cell" else size * 1.8)), skin)
	mi.visible = true
	holes_shown += 1


func fires_burning() -> int:
	var n: int = 0
	for e: Dictionary in _emit:
		if bool(e["used"]):
			n += 1
	return n


# ================================================================== the shadow blob

func _build_shadow() -> void:
	shadow = MeshInstance3D.new()
	shadow.name = "ShadowBlob"
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(_rad() * 3.0, _len() * 1.05)
	q.orientation = PlaneMesh.FACE_Y
	shadow.mesh = q
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, float(_m.get("shadow_alpha", 0.5)))
	m.albedo_texture = TotenvogelFx._puff_tex()
	m.render_priority = -1
	shadow.material_override = m
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.top_level = true
	add_child(shadow)


func _place_shadow() -> void:
	if shadow == null or not is_inside_tree():
		return
	var at: Vector3 = global_position
	var gy: float = JetHub.terrain_height(get_tree(), at.x, at.z)
	if gy <= -INF:
		gy = 0.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y - _rad() - 20.0, at.z), Vector3(at.x, -100.0, at.z), 1)
	var hull: Variant = ship.get(&"hull")
	if hull is CollisionObject3D:
		q.exclude = [(hull as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		gy = maxf(gy, (hit["position"] as Vector3).y)
	var fwd: Vector3 = -global_basis.z
	var flat: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized() if Vector2(fwd.x, fwd.z).length() > 0.01 else Vector3.FORWARD
	shadow.global_transform = Transform3D(Basis.looking_at(flat, Vector3.UP), Vector3(at.x, gy + 0.35, at.z))
	# higher up: softer and fainter
	var h: float = maxf(0.0, at.y - gy)
	(shadow.material_override as StandardMaterial3D).albedo_color.a = float(_m.get("shadow_alpha", 0.5)) * clampf(1.2 - h / 600.0, 0.25, 1.0)
	shadow.visible = int(ship.get(&"phase")) < R.DOWN or not bool(ship.get(&"air_kill"))


# ================================================================== the ship's calls

func step(delta: float) -> void:
	_t += delta
	for slot: Variant in _props.keys():
		var pr: Array = _props[slot]
		var n: Node3D = pr[0]
		if is_instance_valid(n):
			n.rotate_object_local(Vector3.BACK, float(pr[1]) * delta)
	if _plates_open and _plate_lift < 1.0:
		_plate_lift = minf(1.0, _plate_lift + delta / 3.0)
		for i: int in _plates.size():
			var pl: Node3D = _plates[i]
			pl.position.y = R.part_at(&"gas_cell", i, _c).y + 0.5 + _plate_lift * 4.0
			pl.position.x = R.part_at(&"gas_cell", i, _c).x + _plate_lift * (10.0 if i % 2 == 0 else -10.0)
			pl.rotation.z = _plate_lift * (0.9 if i % 2 == 0 else -0.9)
			pl.visible = _plate_lift < 0.98
	if _breakup_t >= 0.0:
		_breakup_t += delta
		for i: int in lod_meshes.size():
			lod_meshes[i].transparency = clampf((_breakup_t - 18.0) / 10.0, 0.0, 1.0)
	_place_shadow()


func on_phase(p: int) -> void:
	if p >= R.SPINE and not _plates_open:
		_plates_open = true
		for pn: Variant in ship.get(&"parts"):
			var part: Node3D = pn as Node3D
			if StringName(str(part.get(&"kind"))) == &"gas_cell" and not bool(part.get(&"dead")):
				var v: Node3D = part.get(&"visual")
				if v != null and v.get_node_or_null("Cell") != null:
					(v.get_node("Cell") as Node3D).visible = true
	if p == R.FALL:
		burn(Vector3(0.0, 4.0, _len() * 0.38), true)
		burn(Vector3(_rad() * 0.6, 2.0, _len() * 0.05), true)
		burn(Vector3(-_rad() * 0.5, -2.0, -_len() * 0.18), true)


func on_part_dead(part: Node3D) -> void:
	var kind: StringName = StringName(str(part.get(&"kind")))
	var v: Node3D = part.get(&"visual")
	if kind != &"gondola":
		hole(part)
	match kind:
		&"flak":
			burn(part.position, false, true)
			if v != null:
				var mi: MeshInstance3D = v.get_node_or_null("Mesh") as MeshInstance3D
				if mi != null:
					mi.material_override = _dead_mat
				v.rotation = Vector3(0.35, 0.0, 0.2)
		&"engine":
			if drone != null:
				drone.volume_db -= 3.0
				drone.pitch_scale = maxf(0.7, drone.pitch_scale - 0.06)
			var slot: int = int(part.get(&"slot"))
			if _props.has(slot):
				(_props[slot] as Array)[1] = 0.0
			if v != null:
				var mi2: MeshInstance3D = v.get_node_or_null("Mesh") as MeshInstance3D
				if mi2 != null:
					mi2.material_override = _dead_mat
			burn(part.position)
		&"gas_cell":
			if v != null and v.get_node_or_null("Cell") != null:
				(v.get_node("Cell") as Node3D).visible = false
			burn(part.position + Vector3(0, 1.0, 0), true)
		&"gondola":
			if v != null and v.get_node_or_null("Windows") != null:
				(v.get_node("Windows") as Node3D).visible = false


func on_down(air: bool) -> void:
	if drone != null:
		drone.stop()
	for pr: Variant in _props.values():
		(pr as Array)[1] = 0.0
	if air:
		_breakup_t = 0.0
		burn(Vector3(0, 0, -_len() * 0.2))
		burn(Vector3(0, 2, _len() * 0.1))
	else:
		burn(Vector3(0, -_rad() * 0.5, 0))


## LOD0's triangles (the note's numbers).
func lod_triangles() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for mi: MeshInstance3D in lod_meshes:
		var n: int = 0
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				n += ((idx as PackedInt32Array).size() if idx != null and (idx as PackedInt32Array).size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		out.append(n)
	return out
