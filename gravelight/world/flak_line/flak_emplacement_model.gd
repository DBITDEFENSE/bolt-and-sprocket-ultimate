class_name FlakEmplacementModel
extends Node3D
## UPDATE 29 (T-394): how a flak emplacement looks (FlakEmplacement's child; flak_line.json "model"). Procedural, our
## own, in the repo's prop style (Props' shared unit meshes, the world materials): a light four-barrel gun on a cross
## mount in a ring of sandbags (one MultiMesh) with shell crates and a chalked price board in the ring's opening; a
## tarpaulin over the gun until it is bought; bought, the tarpaulin is off, two crew figures stand at it (the relief
## squads' dressed bodies on the people's rig, posed once; they turn with the mount) and a shaded work lamp burns.
## No insignia and no lettering but the board's price. Local -Z is the front (the opening).
##
## The effects are pooled here: one tracer per shell slot, a few bursts, the muzzle flash; nothing is allocated per shot.

const DETAIL_END_M: float = 170.0    # small parts (wheels, sight, pads, ropes) are not drawn beyond this
const FAR_END_M: float = 900.0       # the ring, the gun and the tarpaulin are (a jet at 300 m sees them)

var _c: Dictionary = {}
var _m: Dictionary = {}
var _g: Dictionary = {}
var _seed: int = 0
var _yaw: Node3D = null
var _pitch: Node3D = null
var _tarp: Node3D = null
var _crew: Node3D = null
var _lamp: Node3D = null
var _flash: Node3D = null
var _flash_light: OmniLight3D = null
var _flash_t: float = 0.0
var _tracers: Array[MeshInstance3D] = []
var _bursts: Array = []              # {mi, mat, t}
var _burst_next: int = 0
var _bursts_live: int = 0
var _bought: bool = false
var _paint: StandardMaterial3D = null
var _steel: StandardMaterial3D = null


func setup(c: Dictionary, seed_v: int) -> void:
	_c = c
	_m = FlakLine.sec("model", c)
	_g = FlakLine.sec("gun", c)
	_seed = seed_v


func _ready() -> void:
	_paint = _flat(_col("paint", Color(0.2, 0.22, 0.19)), 0.62, 0.35)
	_steel = _flat(_col("steel", Color(0.16, 0.17, 0.18)), 0.45, 0.7)
	_build_ring()
	_build_mount()
	_build_gun()
	_build_tarp()
	_build_lamp()
	_build_fx()
	_warm_crew()


func _col(key: String, fallback: Color) -> Color:
	var a: Variant = _m.get(key, null)
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func _flat(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _far(mi: GeometryInstance3D) -> void:
	mi.visibility_range_end = FAR_END_M


func _detail(mi: GeometryInstance3D) -> GeometryInstance3D:
	mi.visibility_range_end = DETAIL_END_M
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _painted(mi: MeshInstance3D, steel: bool = false) -> MeshInstance3D:
	mi.material_override = _steel if steel else _paint
	return mi


# ================================================================== the ring

func _build_ring() -> void:
	var r_in: float = float(_m.get("ring_r_m", 2.6))
	var bag_w: float = float(_m.get("bag_w_m", 0.45))
	var rows: int = maxi(1, int(_m.get("ring_rows", 4)))
	var gap: float = deg_to_rad(float(_m.get("gap_deg", 46.0))) * 0.5
	var r: float = r_in + bag_w * 0.5
	var bag: Vector3 = Vector3(0.64, 0.27, bag_w)
	var n: int = int(floor(TAU * r / 0.6))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _seed
	var xfs: Array[Transform3D] = []
	for row: int in rows:
		for i: int in n:
			var a: float = TAU * (float(i) + (0.5 if row % 2 == 1 else 0.0)) / float(n)
			if absf(wrapf(a, -PI, PI)) < gap + 0.06 * float(row):
				continue   # the opening at the front (wider toward the top: the bags step back)
			if row == rows - 1 and rng.randf() < 0.3:
				continue   # the top row is not complete
			var at: Vector3 = Vector3(sin(a) * r, 0.13 + float(row) * 0.23, -cos(a) * r)
			var b: Basis = Basis(Vector3.UP, -a + rng.randf_range(-0.06, 0.06)) * Basis.from_scale(bag * Vector3(rng.randf_range(0.94, 1.05), rng.randf_range(0.92, 1.06), 1.0))
			xfs.append(Transform3D(b, at))
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.unit_sphere()
	mm.instance_count = xfs.size()
	for i2: int in xfs.size():
		mm.set_instance_transform(i2, xfs[i2])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Sandbags"
	mmi.multimesh = mm
	mmi.material_override = Mats.get_mat("sandbag")
	_far(mmi)
	add_child(mmi)
	# the trodden floor inside the ring (dark in the snow: the ring reads from the air)
	_far(Props.cyl(self, Vector3(0.0, 0.012, 0.0), r_in + bag_w, 0.024, "dirt"))
	# shell crates: two inside against the bags, one lying open by them, the price board's crate in the opening
	Props.crate(self, Vector3(-1.75, 0.0, 1.25), 0.62, 28.0)
	Props.crate(self, Vector3(-1.2, 0.0, 1.85), 0.55, -12.0)
	Props.crate(self, Vector3(-1.62, 0.62, 1.42), 0.5, 40.0)
	Props.crate(self, Vector3(1.55, 0.0, -1.55), 0.5, 15.0)
	var use_m: float = float(_m.get("use_m", 3.05))
	Props.crate(self, Vector3(0.0, 0.0, -use_m + 0.1), 0.7, 6.0)
	# the price board on its crate: a plank with the price chalked on it (the prompt says what it is)
	var board: MeshInstance3D = Props.obox(self, Vector3(0.0, 0.98, -use_m + 0.1), Vector3(0.78, 0.42, 0.03), "planks", Vector3(-10.0, 0.0, 0.0))
	_detail(board)
	var l: Label3D = Interactable.add_label(self, "FLAK  %d" % FlakLine.price(_c), Vector3(0.0, 0.99, -use_m + 0.075), 30, Color(0.9, 0.9, 0.84, 0.8), SurfaceText.CHALK)
	l.rotation.x = deg_to_rad(10.0)
	l.name = "PriceChalk"


# ================================================================== the mount and the gun

func _build_mount() -> void:
	for yaw_deg: float in [45.0, -45.0]:
		_painted(Props.obox(self, Vector3(0.0, 0.13, 0.0), Vector3(3.5, 0.16, 0.26), "iron", Vector3(0.0, yaw_deg, 0.0)))
	for i: int in 4:
		var a: float = PI * 0.25 + PI * 0.5 * float(i)
		_detail(_painted(Props.cyl(self, Vector3(cos(a) * 1.72, 0.04, sin(a) * 1.72), 0.26, 0.07, "iron"), true))
		_detail(_painted(Props.cyl(self, Vector3(cos(a) * 1.72, 0.2, sin(a) * 1.72), 0.035, 0.3, "iron"), true))
	_painted(Props.cyl(self, Vector3(0.0, 0.46, 0.0), 0.34, 0.6, "iron"))
	_painted(Props.cyl(self, Vector3(0.0, 0.77, 0.0), 0.62, 0.07, "iron"), true)


func _build_gun() -> void:
	_yaw = Node3D.new()
	_yaw.name = "Traverse"
	_yaw.position = Vector3(0.0, 0.8, 0.0)
	add_child(_yaw)
	_far(_painted(Props.obox(_yaw, Vector3(0.0, 0.03, 0.2), Vector3(1.36, 0.06, 1.7), "iron")))
	for sx: float in [-1.0, 1.0]:
		_far(_painted(Props.obox(_yaw, Vector3(sx * 0.47, 0.4, 0.0), Vector3(0.07, 0.72, 0.74), "iron")))
		# a seat and its back on each side, the traverse and elevation wheels by them
		_detail(_painted(Props.obox(_yaw, Vector3(sx * 0.66, 0.34, 0.82), Vector3(0.36, 0.05, 0.34), "iron"), true))
		_detail(_painted(Props.obox(_yaw, Vector3(sx * 0.66, 0.56, 1.0), Vector3(0.34, 0.4, 0.04), "iron", Vector3(-12.0, 0.0, 0.0)), true))
		_detail(_painted(Props.cyl(_yaw, Vector3(sx * 0.6, 0.62, 0.36), 0.14, 0.03, "iron", Vector3(0.0, 0.0, 90.0)), true))
		# the shield: two plates with the barrels between them
		_far(_painted(Props.obox(_yaw, Vector3(sx * 0.62, 0.78, -0.46), Vector3(0.6, 0.78, 0.035), "iron", Vector3(-14.0, -sx * 8.0, 0.0))))
	_pitch = Node3D.new()
	_pitch.name = "Cradle"
	_pitch.position = Vector3(0.0, 0.75, 0.0)
	_yaw.add_child(_pitch)
	_far(_painted(Props.obox(_pitch, Vector3(0.0, 0.0, 0.18), Vector3(0.62, 0.38, 0.96), "iron")))
	var blen: float = float(_g.get("barrel_len_m", 2.2))
	for sx2: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(sx2 * 0.15, sy * 0.1, 0.0)
			_far(_painted(Props.cyl(_pitch, at + Vector3(0.0, 0.0, -0.3 - blen * 0.5), 0.034, blen, "iron", Vector3(90.0, 0.0, 0.0)), true))
			_detail(_painted(Props.cyl(_pitch, at + Vector3(0.0, 0.0, -0.3 - blen + 0.1), 0.055, 0.22, "iron", Vector3(90.0, 0.0, 0.0)), true))
			_detail(_painted(Props.cyl(_pitch, at + Vector3(0.0, 0.0, -0.55), 0.06, 0.5, "iron", Vector3(90.0, 0.0, 0.0))))
			# a box magazine on each barrel's outer side
			_detail(_painted(Props.obox(_pitch, Vector3(sx2 * 0.4, sy * 0.1, 0.05), Vector3(0.2, 0.09, 0.3), "iron", Vector3(0.0, 0.0, sx2 * sy * 14.0)), true))
	# the ring sight on its stalk
	_detail(_painted(Props.obox(_pitch, Vector3(0.0, 0.3, 0.3), Vector3(0.025, 0.24, 0.025), "iron"), true))
	_detail(_painted(Props.cyl(_pitch, Vector3(0.0, 0.47, 0.3), 0.09, 0.012, "iron", Vector3(90.0, 0.0, 0.0)), true))
	_yaw.visible = false


## Yaw relative to the emplacement (radians, 0 = the front) and the barrels' elevation.
func set_aim(local_yaw: float, pitch: float) -> void:
	if _yaw != null:
		_yaw.rotation.y = local_yaw
	if _pitch != null:
		_pitch.rotation.x = pitch


# ================================================================== the tarpaulin

func _build_tarp() -> void:
	_tarp = Node3D.new()
	_tarp.name = "Tarpaulin"
	add_child(_tarp)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 20
	var rings: int = 7
	var centre: Vector3 = Vector3(0.0, 0.0, -0.75)
	var half: Vector2 = Vector2(1.15, 2.15)       # half width (x), half length (z): the gun lies along the front
	var top: float = 2.05
	var skirt: float = 0.42
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _seed + 7
	var pts: Array = []
	for ri: int in rings + 1:
		var v: float = float(ri) / float(rings)
		var row: PackedVector3Array = PackedVector3Array()
		for si: int in segs:
			var u: float = TAU * float(si) / float(segs)
			var spread: float = pow(sin(v * PI * 0.5), 0.75)
			# the cloth hangs between the hard points under it (the breech, the shield's corners, the muzzles)
			var fold: float = 1.0 + 0.07 * sin(u * 5.0 + float(_seed % 7)) * v + 0.04 * sin(u * 11.0) * v
			var x: float = sin(u) * half.x * spread * fold
			var z: float = -cos(u) * half.y * spread * fold
			var ridge: float = 1.0 - 0.16 * clampf(-z / half.y, -1.0, 1.0)   # higher over the breech than the muzzles
			var y: float = skirt + (top * ridge - skirt) * pow(cos(v * PI * 0.5), 0.8) + rng.randf_range(-0.02, 0.02) * v
			row.append(centre + Vector3(x, y, z))
		pts.append(row)
	for ri2: int in rings:
		for si2: int in segs:
			var a: Vector3 = (pts[ri2] as PackedVector3Array)[si2]
			var b: Vector3 = (pts[ri2] as PackedVector3Array)[(si2 + 1) % segs]
			var c2: Vector3 = (pts[ri2 + 1] as PackedVector3Array)[si2]
			var d: Vector3 = (pts[ri2 + 1] as PackedVector3Array)[(si2 + 1) % segs]
			for p: Vector3 in [a, c2, b, b, c2, d]:
				st.set_uv(Vector2(p.x, p.z) * 0.5)
				st.add_vertex(p)
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Cloth"
	mi.mesh = st.commit()
	var mat: StandardMaterial3D = _flat(_col("tarp", Color(0.3, 0.29, 0.22)), 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	_far(mi)
	_tarp.add_child(mi)
	# four ropes to pegs by the bags
	var last: PackedVector3Array = pts[rings]
	for k: int in 4:
		var from: Vector3 = last[(k * segs / 4 + segs / 8) % segs]
		var out: Vector3 = Vector3(from.x - centre.x, 0.0, from.z - centre.z).normalized()
		_detail(Props.strut(_tarp, from, from + out * 0.7 - Vector3(0.0, skirt - 0.03, 0.0), 0.022, "linen", true))


# ================================================================== the crew and the lamp

func _crew_looks() -> Array:
	var out: Array = []
	var kit: String = str(_m.get("crew_kit", "partisan"))
	for i: int in maxi(0, int(_m.get("crew_count", 2))):
		out.append(SoldierKits.roll_look(kit, int(_m.get("crew_seed", 3940)) + (_seed % 97) * 3 + i))
	return out


## The crew's bodies are merged ahead on worker threads (the living body only), so buying one is no hitch.
func _warm_crew() -> void:
	for look: Dictionary in _crew_looks():
		ZombieBody.request_dressed(str(look.get("base", "soldier")), str(look.get("build", "medium")), bool(look.get("female", false)),
			look.get("tone", Color(0.62, 0.5, 0.44)), look.get("palette", {}), true)


func _build_crew() -> void:
	if _crew != null or _yaw == null:
		return
	_crew = Node3D.new()
	_crew.name = "Crew"
	_crew.position = Vector3(0.0, -_yaw.position.y, 0.0)   # their feet on the ground, turning with the mount
	_yaw.add_child(_crew)
	# [place, facing yaw (degrees), hands (left, right) or null, chest lean (degrees)]: the layer at the wheels behind
	# the shield, the loader beside the breech with a clip
	var posts: Array = [
		[Vector3(-0.8, 0.0, 0.78), -8.0, [Vector3(-0.2, 1.38, -0.38), Vector3(0.18, 1.42, -0.4)], 9.0],
		[Vector3(0.98, 0.0, 0.32), 78.0, [Vector3(-0.14, 1.22, -0.36), Vector3(0.14, 1.12, -0.34)], 5.0],
	]
	var looks: Array = _crew_looks()
	for i: int in mini(looks.size(), posts.size()):
		var look: Dictionary = looks[i]
		var mesh: ArrayMesh = SoldierKits.body_mesh(look, true)
		if mesh == null:
			continue
		var rig: PersonRig = PersonRig.new()
		if not rig.setup_mesh(mesh, float(look.get("height", 1.0)), "flak_crew_%d" % i):
			rig.free()
			continue
		var holder: Node3D = Node3D.new()
		holder.name = "Crew%d" % i
		holder.position = posts[i][0]
		holder.rotation.y = deg_to_rad(float(posts[i][1]))
		_crew.add_child(holder)
		holder.add_child(rig)
		SoldierKits.add_gear(SoldierKits.dress_portrait(rig.body, look), func(bone: String) -> Node3D: return rig.attachment(bone))
		rig.drive({"hips": Vector3(0.0, 0.95, 0.0), "chest": Basis(Vector3.RIGHT, -deg_to_rad(float(posts[i][3]))), "head": Basis(Vector3.RIGHT, deg_to_rad(14.0)),
			"legs": [[0.06, -0.1, 0.0], [-0.05, -0.08, 0.0]], "hands": posts[i][2], "plant": true})
		if rig.body != null:
			rig.body.visibility_range_end = DETAIL_END_M * 2.0
	# the clip in the loader's hands
	_detail(_painted(Props.obox(_crew, Vector3(0.62, 1.16, 0.3), Vector3(0.09, 0.2, 0.3), "iron"), true))


func _build_lamp() -> void:
	_lamp = Node3D.new()
	_lamp.name = "WorkLamp"
	_lamp.position = Vector3(1.95, 0.0, 1.55)
	_lamp.rotation.y = atan2(_lamp.position.x, _lamp.position.z)   # the arm reaches in toward the gun
	add_child(_lamp)
	_detail(_painted(Props.cyl(_lamp, Vector3(0.0, 1.45, 0.0), 0.03, 2.9, "iron"), true))
	_detail(_painted(Props.obox(_lamp, Vector3(0.0, 2.86, -0.3), Vector3(0.03, 0.03, 0.62), "iron"), true))
	_far(_painted(Props.cone(_lamp, Vector3(0.0, 2.8, -0.6), 0.22, 0.2, "iron")))
	var bulb: MeshInstance3D = Props.ball(_lamp, Vector3(0.0, 2.7, -0.6), Vector3(0.09, 0.09, 0.09), "iron")
	var lc: Color = _col("lamp_color", Color(1.0, 0.82, 0.55))
	var bm: StandardMaterial3D = _flat(lc, 0.4)
	bm.emission_enabled = true
	bm.emission = lc
	bm.emission_energy_multiplier = 4.0
	bulb.material_override = bm
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far(bulb)
	var sp: SpotLight3D = SpotLight3D.new()
	sp.name = "Light"
	sp.position = Vector3(0.0, 2.68, -0.6)
	sp.rotation.x = -PI * 0.5 + deg_to_rad(12.0)   # down, a little toward the gun
	sp.spot_angle = 58.0
	sp.spot_range = float(_m.get("lamp_range_m", 7.5))
	sp.spot_attenuation = 0.8
	sp.light_color = lc
	sp.light_energy = float(_m.get("lamp_energy", 2.2))
	sp.shadow_enabled = false
	sp.distance_fade_enabled = true
	sp.distance_fade_begin = 90.0
	sp.distance_fade_length = 30.0
	_lamp.add_child(sp)
	_lamp.visible = false


func set_bought(on: bool) -> void:
	_bought = on
	if _tarp != null:
		_tarp.visible = not on
	if _yaw != null:
		_yaw.visible = on
	if _lamp != null:
		_lamp.visible = on
	if on:
		_build_crew()
	var chalk: Node = get_node_or_null(^"PriceChalk")
	if chalk is Label3D:
		(chalk as Label3D).visible = not on


# ================================================================== the effects (pooled)

func _build_fx() -> void:
	var tc: Color = _col("tracer_color", Color(1.0, 0.78, 0.35))
	var tm: StandardMaterial3D = StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.albedo_color = tc
	tm.emission_enabled = true
	tm.emission = tc
	tm.emission_energy_multiplier = 3.0
	var tracer_len: float = float(_g.get("tracer_len_m", 9.0))
	for i: int in maxi(4, int(_g.get("pool", 16))):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Tracer%d" % i
		mi.mesh = Props.unit_box()
		mi.material_override = tm
		mi.scale = Vector3(0.09, 0.09, tracer_len)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_tracers.append(mi)
	for j: int in maxi(2, int(_g.get("bursts", 8))):
		var q: MeshInstance3D = MeshInstance3D.new()
		q.name = "Burst%d" % j
		q.mesh = Props.unit_quad()
		var bm: StandardMaterial3D = StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		bm.albedo_texture = TotenvogelFx._puff_tex()   # the airship's own flak puff (the burst look)
		bm.albedo_color = Color(0.1, 0.09, 0.09, 0.0)
		q.material_override = bm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.top_level = true
		q.visible = false
		add_child(q)
		_bursts.append({"mi": q, "mat": bm, "t": -1.0})
	# the muzzle flash: two crossed quads at the muzzles and a short light
	_flash = Node3D.new()
	_flash.name = "Flash"
	_flash.position = Vector3(0.0, 0.0, -0.3 - float(_g.get("barrel_len_m", 2.2)) - 0.25)
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.albedo_texture = TotenvogelFx._puff_tex()
	fm.albedo_color = Color(1.0, 0.8, 0.45, 0.9)
	for rz: float in [0.0, 90.0]:
		var fq: MeshInstance3D = MeshInstance3D.new()
		fq.mesh = Props.unit_quad()
		fq.material_override = fm
		fq.scale = Vector3(1.1, 0.55, 1.0)
		fq.rotation_degrees = Vector3(0.0, 90.0, rz)
		fq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flash.add_child(fq)
	_flash_light = OmniLight3D.new()
	_flash_light.omni_range = float(_m.get("flash_range_m", 14.0))
	_flash_light.light_energy = float(_m.get("flash_energy", 3.0))
	_flash_light.light_color = Color(1.0, 0.8, 0.5)
	_flash_light.shadow_enabled = false
	_flash.add_child(_flash_light)
	_flash.visible = false
	_pitch.add_child(_flash)


func flash(_barrel: int) -> void:
	_flash_t = float(_g.get("flash_s", 0.06))
	if _flash != null:
		_flash.visible = true
		_flash.rotation.z = float(_barrel) * 0.7


## Shell slot `i`'s tracer at `pos` flying along `vel` (`on` false: put away).
func tracer(i: int, pos: Vector3, vel: Vector3, on: bool) -> void:
	if i < 0 or i >= _tracers.size():
		return
	var mi: MeshInstance3D = _tracers[i]
	if not on or vel.length_squared() < 1.0:
		mi.visible = false
		return
	var dir: Vector3 = vel.normalized()
	var b: Basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	mi.global_transform = Transform3D(b.scaled_local(Vector3(0.09, 0.09, float(_g.get("tracer_len_m", 9.0)))), pos)
	mi.visible = true


## A shell's burst at `at` (the oldest of the pool is taken).
func burst(at: Vector3) -> void:
	if _bursts.is_empty():
		return
	var p: Dictionary = _bursts[_burst_next]
	_burst_next = (_burst_next + 1) % _bursts.size()
	if float(p["t"]) < 0.0:
		_bursts_live += 1
	p["t"] = 0.0
	var mi: MeshInstance3D = p["mi"]
	mi.global_position = at
	mi.scale = Vector3.ONE * 0.5
	mi.visible = true


func step_fx(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and _flash != null:
			_flash.visible = false
	if _bursts_live <= 0:
		return
	var life: float = maxf(0.2, float(_g.get("burst_s", 1.6)))
	var r: float = float(_g.get("burst_r_m", 4.5))
	for p: Dictionary in _bursts:
		var t: float = float(p["t"])
		if t < 0.0:
			continue
		t += delta
		var mi: MeshInstance3D = p["mi"]
		if t >= life:
			p["t"] = -1.0
			mi.visible = false
			_bursts_live -= 1
			continue
		p["t"] = t
		var k: float = t / life
		mi.scale = Vector3.ONE * r * 2.0 * (0.25 + 0.75 * (1.0 - exp(-k * 6.0)))
		var mat: StandardMaterial3D = p["mat"]
		# a short hot flash, then the dark puff thins out
		var hot: float = clampf(1.0 - t / 0.09, 0.0, 1.0)
		mat.albedo_color = Color(lerpf(0.1, 1.0, hot), lerpf(0.09, 0.75, hot), lerpf(0.09, 0.4, hot), (1.0 - k) * (0.85 if hot <= 0.0 else 1.0))
