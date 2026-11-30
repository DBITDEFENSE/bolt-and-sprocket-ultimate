class_name WeaponCosmetics
extends RefCounted
## UPDATE 22 section 5 (T-302; docs/u22/t302_outfits.md): the cosmetics a gun carries besides its camo: a CHARM
## (charms.json / challenge_rewards.json, a small procedural trinket on a cord that sways as the gun moves) and the
## KILL STAMP tally (stamps.json: the weapon's career kills as groups of five ink strokes on the stock, or the grip of
## a pistol, in the equipped ink). One call dresses a built model:
##   WeaponCosmetics.dress(model, base_id, entry)   entry = {"charm": id, "stamp": id, "tally": kills} (an identity
##                                                   weapons.<w> entry, or ProfileSave.weapon_entry(w) for yourself)
## It adds a "Charm" node (a CharmSway hanging from the mount point) and a "Tally" mesh; both are found from the
## model's own vertices (no per-gun numbers to keep up: a long gun's charm hangs on its left flank ahead of the grip,
## the side the first-person camera sees; a pistol's from the butt of the grip like a lanyard), so every procedural and
## downloaded model gets them. Cosmetic only: nothing here touches the muzzle, the sights, the hands or any timing.
## The mount search is cached per model key; the charm and tally meshes are cached per id / count / ink.

const CHARM_NODE: String = "Charm"
const TALLY_NODE: String = "Tally"

static var _mounts: Dictionary = {}       # model cache key -> {"charm": Vector3, "tally": [Vector3 origin, Vector3 along, float height, float side], "pistol": bool}
static var _charm_meshes: Dictionary = {} # model key -> Node3D template
static var _tally_meshes: Dictionary = {} # "n|pistol|ink" -> ArrayMesh
static var _mats: Dictionary = {}


# ================================================================== data

static func charms_cfg() -> Dictionary:
	return _table("charms")


static func stamps_cfg() -> Dictionary:
	return _table("stamps")


static var _tables: Dictionary = {}


static func _table(name: String) -> Dictionary:
	if not _tables.has(name):
		var p: String = Cosmetics.DIR + name + ".json"
		_tables[name] = GLData.load_json(p) if FileAccess.file_exists(p) else {}
	return _tables[name]


## Drops the cached tables and meshes (tests that edit the data).
static func reload() -> void:
	_tables.clear()
	_charm_meshes.clear()
	_tally_meshes.clear()
	_mats.clear()


## The model key a charm row draws ("" when the id isn't a charm).
static func charm_model(charm_id: String) -> String:
	return str(Cosmetics.row("charm", charm_id).get("model", ""))


## The ink colour of a stamp (black for an unknown id).
static func ink_of(stamp_id: String) -> Color:
	var r: Dictionary = Cosmetics.row("stamp", stamp_id)
	var s: String = str(r.get("ink", "#1a1714"))
	return Color.html(s) if Color.html_is_valid(s) else Color(0.1, 0.09, 0.08)


## How many tally marks `kills` makes on a long gun / a pistol (stamps.json tally: the first kill is the first mark,
## one more per kills_per_mark, capped).
static func tally_marks(kills: int, pistol: bool = false) -> int:
	if kills <= 0:
		return 0
	var t: Dictionary = stamps_cfg().get("tally", {})
	var per: int = maxi(1, int(t.get("kills_per_mark", 50)))
	var cap: int = int(t.get("max_marks_pistol", 10)) if pistol else int(t.get("max_marks", 20))
	return clampi(int(ceil(float(kills) / float(per))), 1, maxi(1, cap))


## Every model key build_charm knows.
const MODELS: PackedStringArray = ["dog_tag", "bottle_cap", "rabbit_foot", "chalk_stub", "bell", "tin_key", "nail", "casing", "key",
	"rail_spike", "knot", "die", "ribbon", "compass", "ember", "bead", "spark", "needle", "shell"]


# ================================================================== dress a model

## Adds the charm and the tally to a built gun model (a copy from WeaponModels.build). `entry`: charm, stamp, tally.
## Replaces what an earlier dress put there. Returns the model.
## `sig`: the attachments' signature (WeaponKitModels.look_of: a suppressor moves no mount, a stock might), part of
## the mount cache key.
static func dress(model: Node3D, base_id: StringName, entry: Dictionary, sig: String = "") -> Node3D:
	if model == null:
		return model
	for nm: String in [CHARM_NODE, TALLY_NODE]:
		var old: Node = model.get_node_or_null(nm)
		if old != null:
			model.remove_child(old)
			old.free()
	var charm: String = str(entry.get("charm", ""))
	var stamp: String = str(entry.get("stamp", ""))
	var kills: int = int(entry.get("tally", 0))
	var want_charm: bool = charm != "" and charm_model(charm) != ""
	var want_tally: bool = stamp != "" and Cosmetics.known("stamp", stamp) and kills > 0
	if not want_charm and not want_tally:
		return model
	var mk: String = "%s|%s|%s" % [base_id, model.name, sig]
	var mount: Dictionary = mount_of(model, mk)
	if mount.is_empty():
		return model
	if want_charm:
		var sway: CharmSway = CharmSway.new()
		sway.name = CHARM_NODE
		sway.position = mount["charm"]
		sway.setup(charms_cfg())
		var c: Node3D = build_charm(charm_model(charm))
		c.position = Vector3(0, -float(charms_cfg().get("chain", 0.028)), 0)
		sway.add_child(_cord(float(charms_cfg().get("chain", 0.028))))
		sway.add_child(c)
		sway.set_meta("charm", charm)
		model.add_child(sway)
	if want_tally:
		var pistol: bool = bool(mount.get("pistol", false))
		var n: int = tally_marks(kills, pistol)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = TALLY_NODE
		mi.mesh = tally_mesh(n, pistol, mount["tally"] as Array)
		mi.material_override = _ink_mat(stamp)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("marks", n)
		mi.set_meta("stamp", stamp)
		model.add_child(mi)
	return model


## Where the charm hangs and where the tally goes on this model, from its vertices (model space). Cached per `key`.
static func mount_of(model: Node3D, key: String) -> Dictionary:
	if _mounts.has(key):
		return _mounts[key]
	var pts: PackedVector3Array = _points(model)
	var out: Dictionary = {}
	if pts.size() >= 8:
		out = compute_mount(pts, float(model.get_meta("length", 0.6)), charms_cfg().get("mount", {}))
	_mounts[key] = out
	return out


## Pure: the mounts from a gun's vertices (barrel along -Z, origin at the firing grip). A pistol (length under 0.32 m)
## hangs its charm from the butt of the grip and keeps its tally on the left grip panel; a long gun hangs its charm on
## the left flank `z_ahead` in front of the grip and keeps its tally on the left of the stock (behind the grip).
static func compute_mount(pts: PackedVector3Array, length: float, cfg: Dictionary) -> Dictionary:
	var pistol: bool = length < 0.32
	var lo: Vector3 = Vector3.INF
	var hi: Vector3 = -Vector3.INF
	for p: Vector3 in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	if pistol:
		var pc: Dictionary = cfg.get("pistol", {})
		# the grip: everything below the slide's underside near the origin
		var grip: PackedVector3Array = []
		for p2: Vector3 in pts:
			if p2.y < -0.02 and absf(p2.z) < 0.08:
				grip.append(p2)
		if grip.is_empty():
			grip = pts
		var bot: float = INF
		for g: Vector3 in grip:
			bot = minf(bot, g.y)
		var zsum: float = 0.0
		var xsum: float = 0.0
		var cnt: int = 0
		var gx_lo: float = INF
		var gy_hi: float = -INF
		for g2: Vector3 in grip:
			if g2.y < bot + 0.012:
				zsum += g2.z
				xsum += g2.x
				cnt += 1
			gx_lo = minf(gx_lo, g2.x)
			gy_hi = maxf(gy_hi, g2.y)
		var zc: float = zsum / float(maxi(1, cnt))
		var charm: Vector3 = Vector3(xsum / float(maxi(1, cnt)), bot - float(pc.get("out", 0.004)), zc)
		var mid_y: float = lerpf(bot, minf(gy_hi, -0.02), 0.5)
		# tally: a row along -Z across the left grip panel (a short pistol row)
		var tally: Array = [Vector3(gx_lo - 0.0012, mid_y, zc + 0.012), Vector3(0, 0, -1), 0.012, -1.0]
		return {"charm": charm, "tally": tally, "pistol": true}
	var lc: Dictionary = cfg.get("long", {})
	var z0: float = -float(lc.get("z_ahead", 0.07))
	var sl: Dictionary = _slice(pts, z0, 0.025)
	if sl.is_empty():
		sl = {"x_lo": lo.x, "y_lo": lo.y, "y_hi": hi.y}
	var y: float = lerpf(float(sl["y_hi"]), float(sl["y_lo"]), clampf(float(lc.get("drop", 0.55)), 0.0, 1.0))
	var charm2: Vector3 = Vector3(float(sl["x_lo"]) - float(lc.get("out", 0.004)), y, z0)
	# tally: on the stock's left side, centred 40% of the way from the grip to the butt
	var butt: float = hi.z
	var zt: float = lerpf(0.1, butt - 0.05, 0.4) if butt > 0.2 else maxf(0.04, butt * 0.5)
	var st: Dictionary = _slice(pts, zt, 0.02)
	if st.is_empty():
		st = {"x_lo": lo.x, "y_lo": lo.y, "y_hi": hi.y}
	var h: float = clampf((float(st["y_hi"]) - float(st["y_lo"])) * 0.35, 0.012, 0.028)
	var tally2: Array = [Vector3(float(st["x_lo"]) - 0.0012, lerpf(float(st["y_lo"]), float(st["y_hi"]), 0.55), zt), Vector3(0, 0, 1), h, -1.0]
	return {"charm": charm2, "tally": tally2, "pistol": false}


## The vertices with z within `half` of `z`: their least x and their y range ({} when none).
static func _slice(pts: PackedVector3Array, z: float, half: float) -> Dictionary:
	var x_lo: float = INF
	var y_lo: float = INF
	var y_hi: float = -INF
	var n: int = 0
	for p: Vector3 in pts:
		if absf(p.z - z) <= half:
			x_lo = minf(x_lo, p.x)
			y_lo = minf(y_lo, p.y)
			y_hi = maxf(y_hi, p.y)
			n += 1
	if n < 3:
		return {}
	return {"x_lo": x_lo, "y_lo": y_lo, "y_hi": y_hi}


## Every drawn vertex of a model in model space (at most ~6000, evenly sampled: enough for the bounds of a slice).
static func _points(model: Node3D) -> PackedVector3Array:
	var out: PackedVector3Array = []
	for c: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.name == TALLY_NODE:
			continue
		if c.get_parent() != null and (str(c.get_parent().name) == CHARM_NODE):
			continue
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != model:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for si: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step: int = maxi(1, v.size() / 1500)
			for i: int in range(0, v.size(), step):
				out.append(xf * v[i])
	return out


# ================================================================== the tally

## The tally mesh: `n` marks in groups of five (four upright strokes and one across), laid from `place` =
## [origin, along (unit, model space), stroke height, side (-1 = facing -X)]. Cached per count, size and place.
static func tally_mesh(n: int, pistol: bool, place: Array) -> ArrayMesh:
	var org: Vector3 = place[0]
	var along: Vector3 = place[1]
	var h: float = float(place[2])
	var key: String = "%d|%s|%s|%s|%.4f" % [n, pistol, org.snapped(Vector3.ONE * 0.0005), along, h]
	if _tally_meshes.has(key):
		return _tally_meshes[key]
	var group: int = maxi(2, int((stamps_cfg().get("tally", {}) as Dictionary).get("group", 5)))
	var w: float = h * 0.11
	var gap: float = h * 0.28
	var ggap: float = h * 0.55
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var groups: int = int(ceil(float(n) / float(group)))
	var group_len: float = float(group - 2) * gap + w
	var total: float = float(groups) * group_len + float(maxi(0, groups - 1)) * ggap
	var start: float = -total * 0.5
	var out_n: Vector3 = Vector3(-1, 0, 0)
	var left: int = n
	for g: int in groups:
		var g0: float = start + float(g) * (group_len + ggap)
		var in_group: int = mini(left, group)
		var strokes: int = mini(in_group, group - 1)
		for s: int in strokes:
			var c: Vector3 = org + along * (g0 + float(s) * gap + w * 0.5)
			_quad(st, c, along * w, Vector3.UP * h, out_n)
		if in_group == group:
			# the fifth stroke across the four
			var c2: Vector3 = org + along * (g0 + group_len * 0.5)
			var diag: Vector3 = (along * group_len * 1.15 + Vector3.UP * h * 0.75)
			var dn: Vector3 = diag.normalized()
			var perp: Vector3 = out_n.cross(dn).normalized() * w
			_quad(st, c2, perp, diag, out_n)
		left -= in_group
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	_tally_meshes[key] = m
	return m


## A flat quad centred at `c` spanning `u` x `v`, facing `nrm`, nudged off the surface.
static func _quad(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, nrm: Vector3) -> void:
	var o: Vector3 = c + nrm * 0.0004
	var a: Vector3 = o - u * 0.5 - v * 0.5
	var b: Vector3 = o + u * 0.5 - v * 0.5
	var cc: Vector3 = o + u * 0.5 + v * 0.5
	var d: Vector3 = o - u * 0.5 + v * 0.5
	# both windings: the stroke reads from either side whatever the gun's handedness
	for tri: Array in [[a, b, cc], [a, cc, d], [a, cc, b], [a, d, cc]]:
		for p: Vector3 in tri:
			st.add_vertex(p)


static func _ink_mat(stamp_id: String) -> StandardMaterial3D:
	var key: String = "ink|" + stamp_id
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = ink_of(stamp_id)
	var metal: float = float(Cosmetics.row("stamp", stamp_id).get("metal", 0.0))
	m.metallic = metal
	m.roughness = 0.35 if metal > 0.0 else 0.85
	_mats[key] = m
	return m


# ================================================================== charms (procedural, ours)

static func _mat(c: Color, rough: float = 0.7, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(s: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = s
	return b


static func _cyl(r: float, h: float, seg: int = 10, r2: float = -1.0) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sph(r: float, seg: int = 10) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(4, seg / 2)
	return s


static func _ring(r: float, t: float) -> TorusMesh:
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = r - t
	tm.outer_radius = r + t
	tm.rings = 12
	tm.ring_segments = 6
	return tm


## The cord from the mount down to the charm.
static func _cord(len: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Cord"
	_part(n, _cyl(0.0007, len, 4), Vector3(0, -len * 0.5, 0), _mat(Color(0.18, 0.16, 0.13), 0.9))
	_part(n, _ring(0.0022, 0.0006), Vector3.ZERO, _mat(Color(0.55, 0.5, 0.42), 0.35, 0.8), Vector3(0, 0, PI * 0.5))
	return n


## A charm's model (its top at the origin, hanging along -Y; a few centimetres). Unknown keys get a plain tag.
static func build_charm(model_key: String) -> Node3D:
	if not _charm_meshes.has(model_key):
		_charm_meshes[model_key] = _make_charm(model_key)
	var t: Node3D = _charm_meshes[model_key]
	var copy: Node3D = t.duplicate() as Node3D
	copy.set_meta("model", model_key)
	return copy


static func _make_charm(k: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Trinket_" + k
	var brass: Material = _mat(Color(0.72, 0.56, 0.26), 0.35, 0.85)
	var steel: Material = _mat(Color(0.6, 0.61, 0.62), 0.4, 0.85)
	var iron: Material = _mat(Color(0.28, 0.26, 0.24), 0.7, 0.6)
	match k:
		"dog_tag":
			_part(root, _ring(0.0025, 0.0006), Vector3(0, -0.002, 0), steel, Vector3(0, 0, PI * 0.5))
			_part(root, _box(Vector3(0.0009, 0.028, 0.017)), Vector3(0, -0.018, 0), steel)
			_part(root, _box(Vector3(0.0011, 0.016, 0.009)), Vector3(-0.0002, -0.019, 0), _mat(Color(0.45, 0.46, 0.47), 0.5, 0.85))
		"bottle_cap":
			_part(root, _cyl(0.013, 0.0035, 14), Vector3(0, -0.013, 0), _mat(Color(0.7, 0.12, 0.1), 0.45, 0.6), Vector3(0, 0, PI * 0.5))
			_part(root, _cyl(0.0095, 0.0042, 14), Vector3(-0.0003, -0.013, 0), _mat(Color(0.85, 0.82, 0.7), 0.4, 0.6), Vector3(0, 0, PI * 0.5))
		"rabbit_foot":
			_part(root, _cyl(0.004, 0.006, 8), Vector3(0, -0.003, 0), brass)
			_part(root, _sph(0.007), Vector3(0, -0.018, 0), _mat(Color(0.55, 0.52, 0.48), 1.0), Vector3.ZERO, Vector3(0.9, 2.2, 1.0))
		"chalk_stub":
			_part(root, _cyl(0.0045, 0.022, 8), Vector3(0, -0.013, 0), _mat(Color(0.9, 0.88, 0.82), 1.0))
			_part(root, _ring(0.0047, 0.0008), Vector3(0, -0.004, 0), _mat(Color(0.3, 0.2, 0.1), 0.9))
		"bell":
			_part(root, _cyl(0.003, 0.009, 12, 0.009), Vector3(0, -0.009, 0), brass)
			_part(root, _sph(0.0022), Vector3(0, -0.015, 0), iron)
		"tin_key":
			_part(root, _box(Vector3(0.0012, 0.022, 0.007)), Vector3(0, -0.013, 0), steel)
			_part(root, _box(Vector3(0.0012, 0.006, 0.004)), Vector3(0, -0.026, 0.004), steel, Vector3(0.6, 0, 0))
		"nail":
			_part(root, _box(Vector3(0.003, 0.022, 0.003)), Vector3(0, -0.013, 0), iron)
			_part(root, _box(Vector3(0.003, 0.012, 0.003)), Vector3(0, -0.026, 0.004), iron, Vector3(0.7, 0, 0))
		"casing":
			_part(root, _cyl(0.0048, 0.024, 12), Vector3(0, -0.015, 0), brass)
			_part(root, _cyl(0.0052, 0.002, 12), Vector3(0, -0.027, 0), brass)
		"key":
			_part(root, _ring(0.005, 0.0012), Vector3(0, -0.006, 0), brass, Vector3(0, 0, PI * 0.5))
			_part(root, _box(Vector3(0.0018, 0.02, 0.0025)), Vector3(0, -0.021, 0), brass)
			_part(root, _box(Vector3(0.0018, 0.003, 0.005)), Vector3(0, -0.029, 0.003), brass)
		"rail_spike":
			_part(root, _box(Vector3(0.006, 0.004, 0.009)), Vector3(0, -0.004, 0.002), iron)
			_part(root, _cyl(0.0028, 0.03, 4, 0.0005), Vector3(0, -0.021, 0), iron)
		"knot":
			_part(root, _sph(0.008, 12), Vector3(0, -0.012, 0), _mat(Color(0.7, 0.62, 0.45), 1.0))
			for i: int in 3:
				_part(root, _ring(0.0083, 0.0012), Vector3(0, -0.012, 0), _mat(Color(0.62, 0.54, 0.38), 1.0), Vector3(0, float(i) * PI / 3.0, PI * 0.5))
		"die":
			_part(root, _box(Vector3(0.011, 0.011, 0.011)), Vector3(0, -0.009, 0), _mat(Color(0.88, 0.85, 0.76), 0.6), Vector3(0, PI * 0.25, 0))
			_part(root, _sph(0.0013), Vector3(-0.0056, -0.009, 0), _mat(Color(0.08, 0.07, 0.06), 0.8))
		"ribbon":
			_part(root, _box(Vector3(0.0012, 0.026, 0.012)), Vector3(0, -0.015, 0), _mat(Color(0.42, 0.22, 0.6), 0.9))
			_part(root, _box(Vector3(0.0014, 0.004, 0.0125)), Vector3(0, -0.004, 0), brass)
		"compass":
			_part(root, _cyl(0.011, 0.005, 16), Vector3(0, -0.013, 0), brass, Vector3(0, 0, PI * 0.5))
			_part(root, _cyl(0.0085, 0.0055, 16), Vector3(-0.0002, -0.013, 0), _mat(Color(0.9, 0.88, 0.8), 0.3), Vector3(0, 0, PI * 0.5))
			_part(root, _box(Vector3(0.0064, 0.0125, 0.0015)), Vector3(-0.0031, -0.013, 0), _mat(Color(0.7, 0.1, 0.1), 0.5), Vector3(0, PI * 0.5, 0))
		"ember":
			_part(root, _sph(0.006), Vector3(0, -0.01, 0), _mat(Color(1.0, 0.45, 0.12), 0.5, 0.0, 2.0), Vector3.ZERO, Vector3(1.0, 1.4, 1.0))
			_part(root, _ring(0.0062, 0.001), Vector3(0, -0.01, 0), iron, Vector3(0, 0, PI * 0.5))
		"bead":
			_part(root, _sph(0.0065), Vector3(0, -0.01, 0), _mat(Color(0.5, 0.42, 0.3), 0.3, 0.7))
			_part(root, _cyl(0.0012, 0.008, 6), Vector3(0, -0.019, 0), iron)
		"spark":
			_part(root, _sph(0.005), Vector3(0, -0.01, 0), _mat(Color(0.45, 0.75, 1.0), 0.2, 0.0, 2.4))
			_part(root, _cyl(0.0068, 0.012, 8), Vector3(0, -0.01, 0), _mat(Color(0.8, 0.85, 0.9, 1.0), 0.1, 0.3))
		"needle":
			_part(root, _cyl(0.008, 0.002, 14), Vector3(0, -0.011, 0), brass, Vector3(0, 0, PI * 0.5))
			_part(root, _box(Vector3(0.0012, 0.014, 0.0015)), Vector3(-0.0012, -0.011, 0), _mat(Color(0.15, 0.2, 0.75), 0.4, 0.6), Vector3(0.5, 0, 0))
		"shell":
			_part(root, _sph(0.009, 12), Vector3(0, -0.011, 0), _mat(Color(0.86, 0.76, 0.66), 0.5), Vector3.ZERO, Vector3(0.45, 1.0, 1.1))
			for j: int in 4:
				_part(root, _box(Vector3(0.0045, 0.016, 0.0009)), Vector3(-0.002, -0.011, -0.006 + 0.004 * float(j)), _mat(Color(0.72, 0.6, 0.5), 0.5), Vector3(0, 0, 0))
		_:
			_part(root, _box(Vector3(0.001, 0.02, 0.014)), Vector3(0, -0.012, 0), steel)
	return root
