class_name RailStock
extends Node3D
## T-387 (UPDATE 28 item 6, the owner: "Kaltenbrunn's locomotive and boxcar ... the player stands next to these"):
## the Rail Yard's tank locomotive (track 2) and goods van (track 3), built in code at load in the vehicle's own frame
## (gen_map01 places this node at the vehicle's middle, on the rail head plane y = 0, its front -Z). Drawing only: the
## colliders stay gen_map01's (Locomotive x 50.5..54.5 / z 26..40 / to 3.8 m, LocoCab to 4.8 m, Prop_B_LocoBuffers;
## Boxcar x 55.5..58.5 / z 18..30 / to 3.4 m) and the model is fitted inside them (buffers and the open door's leaf
## stand out as far as the old boxes' did).
##
## The locomotive: plate frames, four coupled axles (spoked wheels, balance weights, crank pins, coupling and
## connecting rods, slide bars, crosshead), a pony truck, leaf springs over the axleboxes, brake blocks and hangers,
## sand pipes, outside cylinders; a boiler with its smokebox, door, chimney, dome, sand box, bands and handrails, side
## tanks, the cab (spectacle plate, doorways, windows, arched roof, the backhead, gauges and seats inside), buffer
## beams with buffers and screw couplings, lamps; snow on its upper faces. The van: underframe (solebars, headstocks,
## buffers, couplings, brake gear), two bogies (frames, springs, axleboxes, wheels), planked body on an outside steel
## frame with diagonals, sliding doors on their rails (the west one open), arched roof with snow, steps, hand brake.
## Rivets and plank seams are normal detail (StockMesh UV2 + the riveted materials), not geometry; weathering is a
## vertex tint (soot, dust, streaks) from data/gravelight/rail_stock.json `weather`.
## Two LODs: the full model to lod1_m, a plain one (no spokes, rods, rivets or small fittings) to far_m.

const CONFIG: String = "res://data/gravelight/rail_stock.json"
const KINDS: Array = ["locomotive", "boxcar"]

@export var kind: String = "locomotive"

var lod0: MeshInstance3D
var lod1: MeshInstance3D

static var _cfg: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _rivet_tex: Texture2D = null


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = GLData.load_json(CONFIG)
	return _cfg


func _ready() -> void:
	if get_child_count() > 0 and lod0 != null:
		return
	build()


## Builds both LODs and the lettering (once).
func build() -> void:
	var lod: Dictionary = config().get("lod", {})
	var l1: float = float(lod.get("lod1_m", 34.0))
	var far: float = float(lod.get("far_m", 160.0))
	var mg: float = float(lod.get("margin_m", 3.0))
	lod0 = MeshInstance3D.new()
	lod0.name = "%s_LOD0" % kind
	lod0.mesh = mesh_for(kind, true)
	lod0.visibility_range_end = l1
	lod0.visibility_range_end_margin = mg
	add_child(lod0)
	lod1 = MeshInstance3D.new()
	lod1.name = "%s_LOD1" % kind
	lod1.mesh = mesh_for(kind, false)
	lod1.visibility_range_begin = l1
	lod1.visibility_range_begin_margin = mg
	lod1.visibility_range_end = far
	lod1.visibility_range_end_margin = mg
	add_child(lod1)
	for mi: MeshInstance3D in [lod0, lod1]:
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var lab: Dictionary = (config().get("labels", {}) as Dictionary).get(kind, {})
	if not lab.is_empty():
		var l: Label3D = Label3D.new()
		l.name = "Lettering"
		l.text = str(lab.get("text", ""))
		l.font_size = int(lab.get("size", 34))
		l.pixel_size = 0.004
		l.modulate = Color(0.85, 0.82, 0.72, 0.75)
		l.outline_size = 0
		var p: Array = lab.get("pos", [0, 2, 0])
		l.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		l.rotation.y = deg_to_rad(float(lab.get("yaw", 0.0)))
		l.visibility_range_end = l1
		SurfaceText.apply(l)
		add_child(l)


static var _mesh_cache: Dictionary = {}


## The vehicle's mesh at full detail or the far one, built once per run (a second match on the map reuses it).
static func mesh_for(k: String, detail: bool) -> ArrayMesh:
	var key: String = "%s|%s" % [k, detail]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make_mesh(k, detail)
	return _mesh_cache[key]


## Builds the vehicle's mesh at full detail or the far one (uncached: the tests' fresh copy).
static func make_mesh(k: String, detail: bool) -> ArrayMesh:
	var b: StockMesh = StockMesh.new()
	b.uv2_tile = float((config().get("rivets", {}) as Dictionary).get("tile_m", 0.6))
	b.tint = _tint_fn(k)
	if k == "boxcar":
		_boxcar(b, detail)
	else:
		_locomotive(b, detail)
	return b.commit(_materials(detail), ["loco_riv", "loco", "van_wood", "van_frame", "steel", "red", "rust", "snow"])


# ================================================================== materials

## Material key -> material: copies of the map's own (Mats) with the vertex tint multiplied in; the riveted ones
## carry the rivet normal detail on UV2 at full detail.
static func _materials(detail: bool) -> Dictionary:
	var key: String = "d" if detail else "f"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: Dictionary = {
		"loco_riv": _copy("loco_black", detail),
		"loco": _copy("loco_black", false),
		"van_wood": _copy("wood_red", false),
		"van_frame": _copy("loco_black", detail),
		"steel": _copy("steel", false),
		"red": _copy("red_paint", false),
		"rust": _copy("rust", false),
		"snow": Mats.get_mat("snow"),
		"iron": Mats.get_mat("iron"),
		"glass": Mats.get_mat("window_dark"),
		"lamp": Mats.get_mat("bulb_off"),
		"gauge": Mats.get_mat("gauge_face"),
		"brass": Mats.get_mat("copper"),
	}
	_mat_cache[key] = m
	return m


static func _copy(src: String, riveted: bool) -> Material:
	var base: Material = Mats.get_mat(src)
	if not base is BaseMaterial3D:
		return base
	var m: BaseMaterial3D = (base as BaseMaterial3D).duplicate() as BaseMaterial3D
	m.vertex_color_use_as_albedo = true
	# the paint's lift (rail_stock.json paint): the library's black is near 0.02-0.16, a slab with no detail in shade
	var lift: float = float((config().get("paint", {}) as Dictionary).get(src, 1.0))
	if lift != 1.0:
		m.albedo_color = Color(m.albedo_color.r * lift, m.albedo_color.g * lift, m.albedo_color.b * lift, m.albedo_color.a)
	if riveted:
		var t: Texture2D = rivet_normal()
		if t != null:
			m.detail_enabled = true
			m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.detail_albedo = _white()
			m.detail_normal = t
	m.resource_name = "rail_%s%s" % [src, "_riv" if riveted else ""]
	return m


static var _white_tex: Texture2D = null


static func _white() -> Texture2D:
	if _white_tex == null:
		var img: Image = Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


## The rivet tile's normal map: one seam along the tile's lower and left edges with a row of round heads beside each
## (data `rivets`), from a height field, built once.
static func rivet_normal() -> Texture2D:
	if _rivet_tex != null:
		return _rivet_tex
	var rv: Dictionary = config().get("rivets", {})
	var px: int = int(rv.get("px", 256))
	var tile: float = float(rv.get("tile_m", 0.6))
	var step: float = float(rv.get("spacing_m", 0.075))
	var rad: float = float(rv.get("radius_m", 0.011))
	var depth: float = float(rv.get("depth", 0.9))
	var seam: float = float(rv.get("seam_depth", 0.35))
	var hgt: PackedFloat32Array = []
	hgt.resize(px * px)
	var mpp: float = tile / float(px)
	var off: float = rad * 2.2
	for y: int in px:
		for x: int in px:
			var u: float = (float(x) + 0.5) * mpp
			var v: float = (float(y) + 0.5) * mpp
			var h: float = 0.0
			# the seams: a shallow groove along each tile edge
			var de: float = minf(minf(u, tile - u), minf(v, tile - v))
			h -= seam * clampf(1.0 - de / (mpp * 2.0), 0.0, 1.0)
			# the rivet rows, just inside the lower and left seams
			for row: Vector2 in [Vector2(fposmod(u, step) - step * 0.5, v - off), Vector2(u - off, fposmod(v, step) - step * 0.5)]:
				var d: float = row.length()
				if d < rad:
					h = maxf(h, depth * sqrt(1.0 - (d / rad) * (d / rad)))
			hgt[y * px + x] = h
	var img: Image = Image.create(px, px, true, Image.FORMAT_RGB8)
	var k: float = 0.5 / mpp * rad
	for y2: int in px:
		for x2: int in px:
			var hl: float = hgt[y2 * px + (x2 - 1 + px) % px]
			var hr: float = hgt[y2 * px + (x2 + 1) % px]
			var hu: float = hgt[((y2 - 1 + px) % px) * px + x2]
			var hd: float = hgt[((y2 + 1) % px) * px + x2]
			var n: Vector3 = Vector3((hl - hr) * k, (hu - hd) * k, 1.0).normalized()
			img.set_pixel(x2, y2, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	_rivet_tex = ImageTexture.create_from_image(img)
	return _rivet_tex


## The vertex tint: soot round the chimney (the locomotive), dust and rust low down, faint streaks, a little noise.
static func _tint_fn(k: String) -> Callable:
	var w: Dictionary = config().get("weather", {})
	var soot: Color = Color(str(w.get("soot", "#3a3633")))
	var dust: Color = Color(str(w.get("dust", "#9a8a74")))
	var streak: Color = Color(str(w.get("streak", "#8a7a6a")))
	var sa: Array = w.get("soot_from", [0.0, 4.2, -5.75])
	var s_at: Vector3 = Vector3(float(sa[0]), float(sa[1]), float(sa[2]))
	var s_r: float = float(w.get("soot_r", 3.4))
	var d_y: float = float(w.get("dust_below_y", 1.1))
	var d_f: float = float(w.get("dust_fade_m", 0.9))
	var st_a: float = float(w.get("streak_amount", 0.22))
	var st_b: float = float(w.get("streak_band_m", 0.21))
	var var_a: float = float(w.get("variation", 0.12))
	var loco: bool = k == "locomotive"
	return func(p: Vector3) -> Color:
		var c: Color = Color.WHITE
		var n: float = _hash(floorf(p.x * 2.3), floorf(p.y * 2.3), floorf(p.z * 2.3))
		c = c * (1.0 - var_a * 0.5 + var_a * n)
		var dz: float = clampf((d_y - p.y) / d_f, 0.0, 1.0)
		c = c.lerp(dust, dz * 0.65)
		var band: float = _hash(floorf(p.z / st_b), 7.0, floorf(p.x / st_b))
		c = c.lerp(streak, st_a * band * clampf((p.y - 1.2) / 2.0, 0.0, 1.0))
		if loco:
			var sd: float = clampf(1.0 - p.distance_to(s_at) / s_r, 0.0, 1.0)
			c = c.lerp(soot, sd * 0.8)
		c.a = 1.0
		return c


static func _hash(a: float, b: float, c: float) -> float:
	var h: float = sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return h - floorf(h)


# ================================================================== the locomotive
# Frame: x across (+X east), y up from the rail head, z along the track (-Z the front, the smokebox end). The
# collider is x -2..2, z -7..7, y 0..3.8 (the cab z 3..7 to 4.8); the buffer collider reaches z -7.7.

const FP_Y: float = 1.45       # the footplate's underside
const FP_T: float = 0.07
const BOILER_Y: float = 2.5
const BOILER_R: float = 1.05
const RAIL_TOP: float = 0.22   # the rail head (gen_map01's rails): every tyre stands on it
const WHEEL_R: float = 0.6
const WHEEL_Y: float = RAIL_TOP + WHEEL_R
const PONY_R: float = 0.36
const WHEEL_X: float = 1.35
const AXLES: Array = [-3.8, -1.6, 0.6, 2.8]
const CRANK: float = -0.9      # the right side's crank angle (radians); the left leads it by a quarter turn
const CAB_Z0: float = 3.0
const CAB_Z1: float = 6.8
const CAB_TOP: float = 4.45


static func _locomotive(b: StockMesh, detail: bool) -> void:
	var seg: int = 18 if detail else 10
	var top: float = FP_Y + FP_T
	# ---- frames, footplate, valances
	for s: float in [-1.0, 1.0]:
		b.blk("loco", Vector3(s * 0.68 - 0.04, 0.38, -6.95), Vector3(s * 0.68 + 0.04, FP_Y, CAB_Z1))
	b.blk("loco_riv", Vector3(-1.8, FP_Y, -6.95), Vector3(1.8, top, CAB_Z1 + 0.15))
	for s2: float in [-1.0, 1.0]:
		b.blk("red", Vector3(s2 * 1.8 - 0.02, FP_Y - 0.16, -6.95), Vector3(s2 * 1.8 + 0.02, FP_Y, CAB_Z1 + 0.15))
	# frame stretchers seen between the wheels
	if detail:
		for z: float in [-4.9, -2.7, -0.5, 1.7]:
			b.blk("loco", Vector3(-0.64, 0.7, z - 0.06), Vector3(0.64, 1.25, z + 0.06))
	# ---- buffer beams, pilot, buffers, couplings
	b.blk("red", Vector3(-1.9, 0.85, -7.25), Vector3(1.9, FP_Y + 0.02, -6.95))
	b.blk("loco", Vector3(-1.8, 0.22, -7.5), Vector3(1.8, 0.85, -7.25))
	b.blk("red", Vector3(-1.9, 0.85, CAB_Z1), Vector3(1.9, FP_Y, CAB_Z1 + 0.2))
	for zs: Array in [[-7.25, -1.0], [CAB_Z1 + 0.2, 1.0]]:
		var z0: float = zs[0]
		var dirz: float = zs[1]
		var reach: float = 0.42 if dirz < 0.0 else 0.25
		for bx: float in [-1.1, 1.1]:
			b.cyl("loco", Vector3(bx, 1.1, z0), Vector3(bx, 1.1, z0 + dirz * reach * 0.55), 0.17, seg)
			b.cyl("steel", Vector3(bx, 1.1, z0 + dirz * reach * 0.5), Vector3(bx, 1.1, z0 + dirz * (reach - 0.05)), 0.08, 10)
			b.cyl("steel", Vector3(bx, 1.1, z0 + dirz * (reach - 0.05)), Vector3(bx, 1.1, z0 + dirz * reach), 0.22, seg)
		# hook and screw coupling (the rear one short: the collider ends 0.25 m behind the beam)
		var cf: float = 1.0 if dirz < 0.0 else 0.62
		b.box("steel", Vector3(0, 1.05, z0 + dirz * 0.14 * cf), Vector3(0.09, 0.14, 0.28 * cf))
		if detail:
			b.bar("iron", Vector3(-0.07, 1.0, z0 + dirz * 0.2 * cf), Vector3(-0.07, 0.62, z0 + dirz * 0.3 * cf), 0.03, 0.03)
			b.bar("iron", Vector3(0.07, 1.0, z0 + dirz * 0.2 * cf), Vector3(0.07, 0.62, z0 + dirz * 0.3 * cf), 0.03, 0.03)
			b.cyl("steel", Vector3(-0.1, 0.8, z0 + dirz * 0.26 * cf), Vector3(0.1, 0.8, z0 + dirz * 0.26 * cf), 0.035, 8)
	# lamps: two on the front beam, one on the smokebox top
	for lp: Vector3 in [Vector3(-0.55, FP_Y + 0.17, -7.08), Vector3(0.55, FP_Y + 0.17, -7.08), Vector3(0.0, 3.25, -6.72)]:
		b.box("loco", lp, Vector3(0.22, 0.26, 0.2))
		b.cyl("lamp", lp + Vector3(0, 0, -0.1), lp + Vector3(0, 0, -0.13), 0.08, 10)
		if detail:
			b.dome("loco", lp + Vector3(0, 0.13, 0), 0.12, 0.07, 8, 2)
	# ---- cylinders, slide bars, crossheads, rods
	for s3: float in [-1.0, 1.0]:
		var x: float = s3 * 1.45
		b.cyl("loco_riv", Vector3(x, 1.12, -6.35), Vector3(x, 1.12, -5.0), 0.34, seg)
		b.cyl("steel", Vector3(x, 1.12, -6.4), Vector3(x, 1.12, -6.35), 0.3, seg)
		b.cyl("steel", Vector3(x, 1.12, -4.95), Vector3(x, 1.12, -5.0), 0.3, seg)
		var crank: float = CRANK if s3 > 0.0 else CRANK + PI * 0.5
		var dc: Vector3 = Vector3(0, sin(crank), cos(crank))
		var pin_r: float = 0.27
		var rod_x: float = x + s3 * 0.1
		# coupling rod over the four crank pins
		var p0: Vector3 = Vector3(rod_x, WHEEL_Y, AXLES[0]) + dc * pin_r
		var p3: Vector3 = Vector3(rod_x, WHEEL_Y, AXLES[3]) + dc * pin_r
		var cross_z: float = -4.55 + dc.z * pin_r
		if detail:
			b.bar("steel", Vector3(x, 1.27, -4.95), Vector3(x, 1.27, -3.95), 0.06, 0.05)
			b.bar("steel", Vector3(x, 0.97, -4.95), Vector3(x, 0.97, -3.95), 0.06, 0.05)
			b.box("steel", Vector3(x, 1.12, cross_z), Vector3(0.12, 0.26, 0.26))
			b.bar("steel", Vector3(x, 1.12, -5.0), Vector3(x, 1.12, cross_z), 0.05, 0.05)
			b.bar("steel", p0 + Vector3(s3 * 0.02, 0, 0), p3 + Vector3(s3 * 0.02, 0, 0), 0.05, 0.11)
			var p1: Vector3 = Vector3(rod_x + s3 * 0.07, WHEEL_Y, AXLES[1]) + dc * pin_r
			b.bar("steel", Vector3(rod_x + s3 * 0.07, 1.12, cross_z), p1, 0.05, 0.13)
			# the valve gear: an expansion link on its bracket and the radius rod forward to the valve spindle
			b.box("loco", Vector3(x - s3 * 0.02, 1.32, -2.75), Vector3(0.06, 0.42, 0.12))
			b.bar("steel", Vector3(x, 1.33, -2.75), Vector3(x, 1.38, -4.9), 0.04, 0.05)
			b.bar("steel", Vector3(x + s3 * 0.05, 1.18, -2.75), p1 + Vector3(s3 * 0.05, 0, 0) - dc * pin_r * 0.6, 0.035, 0.05)
		else:
			b.bar("steel", p0, p3, 0.05, 0.11)
		# drain cocks and the cylinder's lower face show it was worked hard: rust
		if detail:
			b.box("rust", Vector3(x, 0.75, -5.7), Vector3(0.08, 0.06, 0.7))
	# ---- wheels, axles, axleboxes, springs, brakes, sand pipes
	for s4: float in [-1.0, 1.0]:
		var crank2: float = CRANK if s4 > 0.0 else CRANK + PI * 0.5
		for az: float in AXLES:
			var c: Vector3 = Vector3(s4 * WHEEL_X, WHEEL_Y, az)
			b.wheel("steel", "loco", c, WHEEL_R, 0.14, -s4, 14 if detail else 0, crank2, 24 if detail else 12)
			if detail:
				b.blk("loco", Vector3(s4 * 0.72 - 0.08, WHEEL_Y - 0.2, az - 0.2), Vector3(s4 * 0.72 + 0.08, 1.0, az + 0.2))
				# leaf spring over the axlebox (four leaves) and its hangers
				for leaf: int in 4:
					var hl: float = 0.55 - float(leaf) * 0.11
					var ly: float = 1.02 + float(leaf) * 0.03
					b.blk("rust", Vector3(s4 * 0.72 - 0.06, ly, az - hl), Vector3(s4 * 0.72 + 0.06, ly + 0.025, az + hl))
				b.bar("loco", Vector3(s4 * 0.72, 1.0, az), Vector3(s4 * 0.72, 1.02, az), 0.1, 0.08)
				# brake block ahead of the tyre and its hanger
				b.box("rust", Vector3(s4 * WHEEL_X, WHEEL_Y + 0.05, az - WHEEL_R - 0.06), Vector3(0.11, 0.38, 0.08))
				b.bar("loco", Vector3(s4 * WHEEL_X, WHEEL_Y + 0.22, az - WHEEL_R - 0.06), Vector3(s4 * 0.75, FP_Y - 0.02, az - WHEEL_R - 0.08), 0.04, 0.04)
			b.cyl("steel", Vector3(-WHEEL_X, WHEEL_Y, az), Vector3(WHEEL_X, WHEEL_Y, az), 0.09, 8, false, false)
		# the pony truck's wheel
		b.wheel("steel", "loco", Vector3(s4 * 1.25, RAIL_TOP + PONY_R, -5.75), PONY_R, 0.12, -s4, 0, -10.0, 16 if detail else 10)
		if detail:
			for spz: float in [AXLES[0] - WHEEL_R - 0.2, AXLES[2] - WHEEL_R - 0.2]:
				b.cyl("loco", Vector3(s4 * 1.62, FP_Y, spz), Vector3(s4 * 1.42, RAIL_TOP + 0.06, spz + 0.12), 0.025, 6)
			# cab steps under the doorway
			for sy: float in [0.55, 1.0]:
				b.blk("loco", Vector3(s4 * 1.82 - 0.12, sy - 0.03, CAB_Z0 + 0.15), Vector3(s4 * 1.82 + 0.12, sy, CAB_Z0 + 0.75))
			b.bar("loco", Vector3(s4 * 1.86, 0.5, CAB_Z0 + 0.17), Vector3(s4 * 1.86, FP_Y, CAB_Z0 + 0.17), 0.04, 0.04)
			b.bar("loco", Vector3(s4 * 1.86, 0.5, CAB_Z0 + 0.73), Vector3(s4 * 1.86, FP_Y, CAB_Z0 + 0.73), 0.04, 0.04)
	b.cyl("steel", Vector3(-1.25, RAIL_TOP + PONY_R, -5.75), Vector3(1.25, RAIL_TOP + PONY_R, -5.75), 0.07, 8, false, false)
	# ---- boiler, smokebox, chimney, domes, bands, handrails
	b.cyl("loco", Vector3(0, BOILER_Y, -5.0), Vector3(0, BOILER_Y, CAB_Z0 + 0.05), BOILER_R, seg + 6, false, false)
	b.cyl("loco", Vector3(0, BOILER_Y, -6.5), Vector3(0, BOILER_Y, -4.95), BOILER_R + 0.06, seg + 6, true, true)
	b.ring("steel", Vector3(0, BOILER_Y, -6.56), Vector3(0, BOILER_Y, -6.5), BOILER_R + 0.02, 0.86, seg + 6)
	b.cyl("loco", Vector3(0, BOILER_Y, -6.6), Vector3(0, BOILER_Y, -6.5), 0.86, seg + 6, true, false)
	b.blk("loco", Vector3(-0.62, FP_Y, -6.4), Vector3(0.62, BOILER_Y - 0.6, -5.1))
	if detail:
		# the smokebox door's dart, its hinge straps, the handrail across it
		b.cyl("steel", Vector3(0, BOILER_Y, -6.6), Vector3(0, BOILER_Y, -6.72), 0.09, 10)
		b.bar("steel", Vector3(-0.18, BOILER_Y, -6.73), Vector3(0.18, BOILER_Y, -6.73), 0.05, 0.05)
		for hy: float in [-0.45, 0.45]:
			b.bar("steel", Vector3(-0.8, BOILER_Y + hy, -6.62), Vector3(0.35, BOILER_Y + hy, -6.62), 0.03, 0.06)
		b.cyl("steel", Vector3(-0.7, BOILER_Y + 0.62, -6.66), Vector3(0.7, BOILER_Y + 0.62, -6.66), 0.022, 6)
	b.cone("loco", Vector3(0, BOILER_Y + 0.95, -5.75), Vector3(0, 4.15, -5.75), 0.3, 0.26, seg, false, false)
	b.ring("loco", Vector3(0, 4.15, -5.75), Vector3(0, 4.28, -5.75), 0.34, 0.2, seg)
	b.cyl("loco", Vector3(0, 3.9, -5.75), Vector3(0, 3.92, -5.75), 0.21, seg, false, true)
	b.cyl("loco", Vector3(0, BOILER_Y + 0.9, -1.6), Vector3(0, 3.85, -1.6), 0.42, seg, false, false)
	b.dome("loco", Vector3(0, 3.85, -1.6), 0.42, 0.26, seg, 4 if detail else 2)
	b.cyl("loco", Vector3(0, BOILER_Y + 0.9, 0.7), Vector3(0, 3.66, 0.7), 0.33, seg, false, false)
	b.dome("loco", Vector3(0, 3.66, 0.7), 0.33, 0.2, seg, 4 if detail else 2)
	for bz: float in [-4.1, -2.4, -0.6, 1.5, 2.85]:
		b.cyl("steel", Vector3(0, BOILER_Y, bz - 0.03), Vector3(0, BOILER_Y, bz + 0.03), BOILER_R + 0.02, seg + 6, true, true)
	if detail:
		# safety valves and the whistle ahead of the cab, the clack valves, the handrails on their stanchions
		for vx: float in [-0.12, 0.12]:
			b.cyl("brass", Vector3(vx, BOILER_Y + 0.95, 2.4), Vector3(vx, 3.72, 2.4), 0.06, 8)
		b.cyl("brass", Vector3(0.35, BOILER_Y + 0.9, 2.65), Vector3(0.35, 3.82, 2.65), 0.03, 6)
		b.cyl("brass", Vector3(0.35, 3.82, 2.65), Vector3(0.35, 4.02, 2.65), 0.07, 8)
		for s5: float in [-1.0, 1.0]:
			b.cyl("brass", Vector3(s5 * 0.95, BOILER_Y + 0.35, -3.3), Vector3(s5 * 1.08, BOILER_Y + 0.35, -3.3), 0.07, 8)
			var rail_y: float = BOILER_Y + 0.62
			var rail_x: float = s5 * 0.98
			b.cyl("steel", Vector3(rail_x, rail_y, -6.2), Vector3(rail_x, rail_y, CAB_Z0 - 0.05), 0.022, 6)
			for kz: float in [-6.0, -4.4, -2.8, -1.0, 0.9, 2.6]:
				b.cyl("steel", Vector3(rail_x, rail_y, kz), Vector3(s5 * 0.82, rail_y - 0.04, kz), 0.014, 5)
	# ---- side tanks (riveted), their fillers
	for s6: float in [-1.0, 1.0]:
		b.blk("loco_riv", Vector3(s6 * 1.05, top, -3.95), Vector3(s6 * 1.8, 2.85, 2.6))
		b.blk("loco", Vector3(s6 * 1.04, 2.85, -3.97), Vector3(s6 * 1.81, 2.89, 2.62))
		if detail:
			b.cyl("loco", Vector3(s6 * 1.42, 2.89, -2.9), Vector3(s6 * 1.42, 2.99, -2.9), 0.2, 12)
			# rust weeping from the tank's lower seam
			b.blk("rust", Vector3(s6 * 1.802 - 0.004, top, -3.9), Vector3(s6 * 1.802 + 0.004, top + 0.06, 2.55))
	# ---- the cab: spectacle plate, sides with doorways and windows, back, arched roof
	var cz0: float = CAB_Z0
	var cz1: float = CAB_Z1
	# spectacle plate with two windows over the boiler
	b.blk("loco_riv", Vector3(-1.8, top, cz0), Vector3(-0.95, CAB_TOP, cz0 + 0.06))
	b.blk("loco_riv", Vector3(0.95, top, cz0), Vector3(1.8, CAB_TOP, cz0 + 0.06))
	b.blk("loco_riv", Vector3(-0.95, top, cz0), Vector3(0.95, 3.35, cz0 + 0.06))
	b.blk("loco_riv", Vector3(-0.95, 3.95, cz0), Vector3(0.95, CAB_TOP, cz0 + 0.06))
	b.blk("loco_riv", Vector3(-0.3, 3.35, cz0), Vector3(0.3, 3.95, cz0 + 0.06))
	for wx: float in [-0.625, 0.625]:
		b.blk("glass", Vector3(wx - 0.32, 3.35, cz0 + 0.02), Vector3(wx + 0.32, 3.95, cz0 + 0.03))
	for s7: float in [-1.0, 1.0]:
		var xo: float = s7 * 1.8
		var xi: float = s7 * 1.74
		var lo_x: float = minf(xo, xi)
		var hi_x: float = maxf(xo, xi)
		# below the waist: the doorway z cz0+0.1 .. cz0+0.85 is open to the cab floor
		b.blk("loco_riv", Vector3(lo_x, top, cz0 + 0.85), Vector3(hi_x, 2.95, cz1))
		b.blk("loco_riv", Vector3(lo_x, top, cz0), Vector3(hi_x, 2.95, cz0 + 0.1))
		# above it: the side window opening z cz0+1.2 .. cz0+2.6, y 3.1 .. 3.95
		b.blk("loco_riv", Vector3(lo_x, 2.95, cz0), Vector3(hi_x, 3.1, cz1))
		b.blk("loco_riv", Vector3(lo_x, 3.95, cz0), Vector3(hi_x, CAB_TOP, cz1))
		b.blk("loco_riv", Vector3(lo_x, 3.1, cz0), Vector3(hi_x, 3.95, cz0 + 1.2))
		b.blk("loco_riv", Vector3(lo_x, 3.1, cz0 + 2.6), Vector3(hi_x, 3.95, cz1))
		# the window's frame, a beading round the doorway, the hand rails beside it
		b.blk("loco", Vector3(xo - s7 * 0.0 - 0.015, 3.07, cz0 + 1.17), Vector3(xo + 0.015, 3.13, cz0 + 2.63))
		b.blk("loco", Vector3(xo - 0.015, 2.92, cz0 + 0.07), Vector3(xo + 0.015, 2.98, cz0 + 0.88))
		if detail:
			for hz: float in [cz0 + 0.05, cz0 + 0.9]:
				b.cyl("steel", Vector3(xo + s7 * 0.06, top + 0.1, hz), Vector3(xo + s7 * 0.06, 2.85, hz), 0.022, 6)
	# back plate with two windows (the bunker end)
	b.blk("loco_riv", Vector3(-1.8, top, cz1 - 0.06), Vector3(1.8, 3.25, cz1))
	b.blk("loco_riv", Vector3(-1.8, 3.25, cz1 - 0.06), Vector3(-1.2, CAB_TOP, cz1))
	b.blk("loco_riv", Vector3(1.2, 3.25, cz1 - 0.06), Vector3(1.8, CAB_TOP, cz1))
	b.blk("loco_riv", Vector3(-0.25, 3.25, cz1 - 0.06), Vector3(0.25, CAB_TOP, cz1))
	b.blk("loco_riv", Vector3(-1.8, 3.85, cz1 - 0.06), Vector3(1.8, CAB_TOP, cz1))
	for wx2: float in [-0.725, 0.725]:
		b.blk("glass", Vector3(wx2 - 0.47, 3.25, cz1 - 0.04), Vector3(wx2 + 0.47, 3.85, cz1 - 0.03))
	# arched roof (rise 0.25 over 3.9 m) with its gutter strips, snow on it
	var rr: float = 7.73
	var rc: Vector3 = Vector3(0, 4.72 - rr, 0)
	var ra: float = asin(1.95 / rr)
	b.shell("loco", rc + Vector3(0, 0, cz0 - 0.2), rc + Vector3(0, 0, cz1 + 0.15), rr - 0.05, rr, -ra, ra, 10 if detail else 4)
	var ra2: float = asin(1.82 / rr)
	b.shell("snow", rc + Vector3(0, 0, cz0 - 0.15), rc + Vector3(0, 0, cz1 + 0.1), rr, rr + 0.06, -ra2, ra2, 10 if detail else 4)
	# ---- inside the cab: the backhead, firehole door, gauges, levers, seats, the floor
	if detail:
		b.blk("loco", Vector3(-1.74, top, cz0 + 0.06), Vector3(1.74, top + 0.02, cz1 - 0.06))
		b.blk("loco", Vector3(-0.85, top, cz0 + 0.06), Vector3(0.85, 3.3, cz0 + 0.35))
		b.blk("loco", Vector3(-0.3, top + 0.55, cz0 + 0.35), Vector3(0.3, top + 1.0, cz0 + 0.42))
		b.box("rust", Vector3(0, top + 0.78, cz0 + 0.43), Vector3(0.32, 0.26, 0.02))
		for gx: float in [-0.4, 0.4]:
			b.cyl("brass", Vector3(gx, 3.05, cz0 + 0.35), Vector3(gx, 3.05, cz0 + 0.42), 0.11, 12)
			b.cyl("gauge", Vector3(gx, 3.05, cz0 + 0.42), Vector3(gx, 3.05, cz0 + 0.43), 0.09, 12)
		b.cyl("glass", Vector3(0.65, 2.3, cz0 + 0.4), Vector3(0.65, 2.9, cz0 + 0.4), 0.03, 6)
		b.bar("steel", Vector3(0.1, 2.75, cz0 + 0.4), Vector3(0.65, 2.95, cz0 + 0.75), 0.05, 0.04)
		b.bar("steel", Vector3(-1.2, top, cz0 + 0.9), Vector3(-1.1, top + 1.1, cz0 + 0.7), 0.06, 0.06)
		b.cyl("steel", Vector3(-1.1, top + 1.12, cz0 + 0.62), Vector3(-1.1, top + 1.12, cz0 + 0.78), 0.18, 12)
		for s8: float in [-1.0, 1.0]:
			b.blk("van_wood", Vector3(s8 * 1.7 - 0.25, 2.4, cz0 + 1.2), Vector3(s8 * 1.7 + 0.05, 2.46, cz0 + 1.75))
			b.bar("loco", Vector3(s8 * 1.6, top, cz0 + 1.47), Vector3(s8 * 1.6, 2.4, cz0 + 1.47), 0.05, 0.05)
		# the coal space against the back plate, a shovel's worth left in it
		b.blk("loco", Vector3(-1.74, top, cz1 - 0.9), Vector3(1.74, top + 0.7, cz1 - 0.84))
	# ---- snow on the upper faces
	b.shell("snow", Vector3(0, BOILER_Y, -4.95), Vector3(0, BOILER_Y, CAB_Z0 - 0.02), BOILER_R + 0.035, BOILER_R + 0.09, -0.6, 0.6, 8 if detail else 3)
	b.shell("snow", Vector3(0, BOILER_Y, -6.45), Vector3(0, BOILER_Y, -5.05), BOILER_R + 0.08, BOILER_R + 0.13, -0.5, 0.5, 6 if detail else 3)
	for s9: float in [-1.0, 1.0]:
		b.blk("snow", Vector3(s9 * 1.08, 2.89, -3.9), Vector3(s9 * 1.76, 2.95, 2.55))
		b.blk("snow", Vector3(s9 * 1.15, top, -6.9), Vector3(s9 * 1.75, top + 0.05, -4.1))
	b.blk("snow", Vector3(-1.85, FP_Y + 0.02, -7.24), Vector3(1.85, FP_Y + 0.07, -7.0))


# ================================================================== the boxcar
# Frame: x across, y up, z along (-Z north). Collider x -1.5..1.5, z -6..6, y 0..3.4; the old buffers reached z
# +-6.5 and the open door's leaf x -1.7. A bell pickup may stand on the roof at y 3.75.

const VAN_FLOOR: float = 1.08
const VAN_EAVES: float = 3.12
const VAN_HX: float = 1.44     # the planking's outer face; the frame, door leaves and rails stand 0.03..0.11 out of it
const VAN_HZ: float = 6.0
const DOOR_Z0: float = -1.6
const DOOR_Z1: float = 0.6
const DOOR_TOP: float = 3.0
const VAN_WR: float = 0.38
const VAN_WY: float = RAIL_TOP + VAN_WR


static func _boxcar(b: StockMesh, detail: bool) -> void:
	var seg: int = 16 if detail else 8
	# ---- underframe: solebars, headstocks, floor, buffers, couplings
	for s: float in [-1.0, 1.0]:
		b.blk("van_frame", Vector3(s * 1.38 - 0.05, 0.82, -VAN_HZ), Vector3(s * 1.38 + 0.05, VAN_FLOOR, VAN_HZ))
		b.blk("van_frame", Vector3(s * 1.36 - 0.05, 0.82, -VAN_HZ), Vector3(s * 1.36 + 0.05, 0.86, VAN_HZ))
	b.blk("van_wood", Vector3(-VAN_HX + 0.04, VAN_FLOOR - 0.06, -VAN_HZ), Vector3(VAN_HX - 0.04, VAN_FLOOR, VAN_HZ))
	for e: float in [-1.0, 1.0]:
		var ez: float = e * VAN_HZ
		b.blk("van_frame", Vector3(-1.48, 0.8, ez - 0.08), Vector3(1.48, VAN_FLOOR + 0.04, ez + 0.08))
		for bx: float in [-0.8, 0.8]:
			b.cyl("van_frame", Vector3(bx, 1.05, ez + e * 0.08), Vector3(bx, 1.05, ez + e * 0.3), 0.16, seg)
			b.cyl("steel", Vector3(bx, 1.05, ez + e * 0.28), Vector3(bx, 1.05, ez + e * 0.44), 0.07, 8)
			b.cyl("steel", Vector3(bx, 1.05, ez + e * 0.44), Vector3(bx, 1.05, ez + e * 0.5), 0.2, seg)
		b.box("steel", Vector3(0, 1.0, ez + e * 0.2), Vector3(0.09, 0.13, 0.25))
		if detail:
			b.bar("iron", Vector3(-0.07, 0.96, ez + e * 0.3), Vector3(-0.07, 0.6, ez + e * 0.36), 0.03, 0.03)
			b.bar("iron", Vector3(0.07, 0.96, ez + e * 0.3), Vector3(0.07, 0.6, ez + e * 0.36), 0.03, 0.03)
			# the brake pipe's hose hanging from the headstock
			b.cyl("loco", Vector3(0.45, 0.95, ez + e * 0.1), Vector3(0.5, 0.62, ez + e * 0.3), 0.035, 6)
	# brake cylinder, reservoir and the rods under the floor
	if detail:
		b.cyl("van_frame", Vector3(-0.2, 0.75, -1.2), Vector3(-0.2, 0.75, -0.4), 0.17, seg)
		b.cyl("van_frame", Vector3(0.45, 0.78, 0.4), Vector3(0.45, 0.78, 1.6), 0.2, seg)
		b.bar("rust", Vector3(-0.2, 0.75, -1.2), Vector3(-0.2, 0.7, -3.0), 0.04, 0.04)
		b.bar("rust", Vector3(-0.2, 0.75, -0.4), Vector3(-0.2, 0.7, 3.0), 0.04, 0.04)
		for cz: float in [-3.2, 3.2]:
			b.bar("van_frame", Vector3(-1.3, 0.95, cz), Vector3(1.3, 0.95, cz), 0.1, 0.12)
	# ---- bogies
	for bz: float in [-3.8, 3.8]:
		b.blk("van_frame", Vector3(-1.1, 0.72, bz - 0.25), Vector3(1.1, 0.86, bz + 0.25))   # bolster
		for s2: float in [-1.0, 1.0]:
			var fx: float = s2 * 0.9
			# the side frame: top chord, the arched lower chords, the axleboxes and the spring nest
			b.bar("van_frame", Vector3(fx, 0.78, bz - 1.1), Vector3(fx, 0.78, bz + 1.1), 0.08, 0.08)
			b.bar("van_frame", Vector3(fx, VAN_WY, bz - 0.8), Vector3(fx, VAN_WY - 0.15, bz), 0.08, 0.07)
			b.bar("van_frame", Vector3(fx, VAN_WY - 0.15, bz), Vector3(fx, VAN_WY, bz + 0.8), 0.08, 0.07)
			for wz: float in [bz - 0.8, bz + 0.8]:
				b.blk("van_frame", Vector3(fx - 0.07, VAN_WY - 0.13, wz - 0.13), Vector3(fx + 0.07, 0.78, wz + 0.13))
				b.wheel("steel", "van_frame", Vector3(s2 * 0.72, VAN_WY, wz), VAN_WR, 0.12, -s2, 0, -10.0, 20 if detail else 10)
				if detail:
					b.box("rust", Vector3(s2 * 0.72, VAN_WY + 0.02, wz + (0.45 if wz < bz else -0.45)), Vector3(0.1, 0.28, 0.07))
			if detail:
				for k: int in 2:
					b.cyl("rust", Vector3(fx, VAN_WY - 0.12, bz - 0.12 + float(k) * 0.24), Vector3(fx, 0.75, bz - 0.12 + float(k) * 0.24), 0.07, 8)
		for wz2: float in [bz - 0.8, bz + 0.8]:
			b.cyl("steel", Vector3(-0.9, VAN_WY, wz2), Vector3(0.9, VAN_WY, wz2), 0.07, 8, false, false)
	# ---- body: planked walls (the door opening cut in the west wall), ends, the outside steel frame
	var y0: float = VAN_FLOOR
	var y1: float = VAN_EAVES
	var t: float = 0.06
	# west wall (x -1.5): the doorway z DOOR_Z0..DOOR_Z1, y0..DOOR_TOP open
	b.blk("van_wood", Vector3(-VAN_HX, y0, -VAN_HZ), Vector3(-VAN_HX + t, y1, DOOR_Z0))
	b.blk("van_wood", Vector3(-VAN_HX, y0, DOOR_Z1), Vector3(-VAN_HX + t, y1, VAN_HZ))
	b.blk("van_wood", Vector3(-VAN_HX, DOOR_TOP, DOOR_Z0), Vector3(-VAN_HX + t, y1, DOOR_Z1))
	# east wall, whole (its door is shut over it)
	b.blk("van_wood", Vector3(VAN_HX - t, y0, -VAN_HZ), Vector3(VAN_HX, y1, VAN_HZ))
	for e2: float in [-1.0, 1.0]:
		b.blk("van_wood", Vector3(-VAN_HX + t, y0, e2 * VAN_HZ - (t if e2 > 0.0 else 0.0)), Vector3(VAN_HX - t, y1, e2 * VAN_HZ + (0.0 if e2 > 0.0 else t)))
	# the inside, seen through the open door: darker boards, a crate, the far door's back
	b.blk("loco", Vector3(-VAN_HX + t, y1 - 0.04, -VAN_HZ + t), Vector3(VAN_HX - t, y1, VAN_HZ - t))
	if detail:
		b.blk("van_wood", Vector3(0.3, y0, -0.9), Vector3(1.3, y0 + 0.7, 0.1))
		b.blk("van_wood", Vector3(0.5, y0 + 0.7, -0.7), Vector3(1.2, y0 + 1.2, 0.0))
	# outside framing on both sides: corner posts, stanchions, diagonals, the waist and top rails (riveted)
	for s3: float in [-1.0, 1.0]:
		var xo: float = s3 * (VAN_HX + 0.025)
		var posts: Array = [-5.97, -4.5, -3.0, DOOR_Z0 - 0.05, DOOR_Z1 + 0.05, 2.1, 3.6, 5.0, 5.97] if s3 < 0.0 else [-5.97, -4.5, -3.0, -1.65, 0.65, 2.1, 3.6, 5.0, 5.97]
		for pz: float in (posts if detail else [posts[0], posts[posts.size() - 1]]):
			b.blk("van_frame", Vector3(xo - 0.03, y0 - 0.02, pz - 0.05), Vector3(xo + 0.03, y1, pz + 0.05))
		b.blk("van_frame", Vector3(xo - 0.03, y1 - 0.08, -VAN_HZ), Vector3(xo + 0.03, y1, VAN_HZ))
		b.blk("van_frame", Vector3(xo - 0.03, y0 - 0.02, -VAN_HZ), Vector3(xo + 0.03, y0 + 0.1, VAN_HZ))
		if detail:
			for pair: Array in [[-5.97, -4.5], [-4.5, -3.0], [2.1, 3.6], [3.6, 5.0], [5.0, 5.97]]:
				var za: float = pair[0]
				var zb: float = pair[1]
				var up: bool = (za < 0.0)
				b.bar("van_frame", Vector3(xo, y0 + 0.1, za if up else zb), Vector3(xo, y1 - 0.08, zb if up else za), 0.05, 0.06, Vector3(s3, 0, 0))
	for e3: float in [-1.0, 1.0]:
		var zo: float = e3 * (VAN_HZ + 0.025)
		for px: float in [-1.41, -0.5, 0.5, 1.41]:
			b.blk("van_frame", Vector3(px - 0.05, y0 - 0.02, zo - 0.03), Vector3(px + 0.05, y1, zo + 0.03))
		b.blk("van_frame", Vector3(-VAN_HX - 0.05, y1 - 0.08, zo - 0.03), Vector3(VAN_HX + 0.05, y1, zo + 0.03))
		if detail:
			b.bar("van_frame", Vector3(-1.36, y0 + 0.1, zo), Vector3(-0.55, y1 - 0.1, zo), 0.05, 0.06, Vector3(0, 0, e3))
			b.bar("van_frame", Vector3(1.36, y0 + 0.1, zo), Vector3(0.55, y1 - 0.1, zo), 0.05, 0.06, Vector3(0, 0, e3))
	# ---- the doors: the west one slid open along its rail (z DOOR_Z1..+2.2), the east one shut
	var dw: float = DOOR_Z1 - DOOR_Z0
	b.blk("van_wood", Vector3(-1.55, y0 - 0.05, DOOR_Z1), Vector3(-1.49, DOOR_TOP + 0.08, DOOR_Z1 + dw))
	b.blk("van_wood", Vector3(1.49, y0 - 0.05, DOOR_Z0), Vector3(1.55, DOOR_TOP + 0.08, DOOR_Z1))
	for dd: Array in [[-1.0, DOOR_Z1, DOOR_Z1 + dw], [1.0, DOOR_Z0, DOOR_Z1]]:
		var sx: float = dd[0]
		var dz0: float = dd[1]
		var dz1: float = dd[2]
		var dx: float = sx * 1.565
		if not detail:
			continue
		b.blk("van_frame", Vector3(dx - 0.025, y0 - 0.05, dz0), Vector3(dx + 0.025, DOOR_TOP + 0.08, dz0 + 0.07))
		b.blk("van_frame", Vector3(dx - 0.025, y0 - 0.05, dz1 - 0.07), Vector3(dx + 0.025, DOOR_TOP + 0.08, dz1))
		b.blk("van_frame", Vector3(dx - 0.025, y0 + 0.9, dz0), Vector3(dx + 0.025, y0 + 0.97, dz1))
		if detail:
			b.bar("van_frame", Vector3(dx, y0 + 0.97, dz0 + 0.07), Vector3(dx, DOOR_TOP, dz1 - 0.07), 0.05, 0.05, Vector3(sx, 0, 0))
			b.cyl("steel", Vector3(dx + sx * 0.024, y0 + 0.8, dz1 - 0.2), Vector3(dx + sx * 0.024, y0 + 1.4, dz1 - 0.2), 0.02, 6)
			for rz: float in [dz0 + 0.3, dz1 - 0.3]:
				b.cyl("steel", Vector3(dx - sx * 0.02, DOOR_TOP + 0.14, rz), Vector3(dx + sx * 0.04, DOOR_TOP + 0.14, rz), 0.06, 10)
	for s4: float in [-1.0, 1.0]:
		var rx: float = s4 * 1.53
		b.blk("iron", Vector3(rx - 0.06, DOOR_TOP + 0.12, DOOR_Z0 - 0.6), Vector3(rx + 0.06, DOOR_TOP + 0.18, DOOR_Z1 + dw + 0.6))
		b.blk("iron", Vector3(rx - 0.04, y0 - 0.12, DOOR_Z0 - 0.3), Vector3(rx + 0.04, y0 - 0.06, DOOR_Z1 + dw + 0.3))
		if detail:
			for kz: float in [DOOR_Z0 - 0.5, DOOR_Z1 + dw + 0.5]:
				b.blk("iron", Vector3(rx - 0.03, DOOR_TOP, kz - 0.04), Vector3(rx + 0.03, DOOR_TOP + 0.18, kz + 0.04))
			# the step under the doorway
			b.blk("van_frame", Vector3(s4 * 1.47 - 0.09, 0.55, DOOR_Z0 + 0.4), Vector3(s4 * 1.47 + 0.09, 0.58, DOOR_Z1 - 0.4))
			b.bar("van_frame", Vector3(s4 * 1.5, 0.56, DOOR_Z0 + 0.42), Vector3(s4 * 1.4, 0.86, DOOR_Z0 + 0.42), 0.03, 0.03)
			b.bar("van_frame", Vector3(s4 * 1.5, 0.56, DOOR_Z1 - 0.42), Vector3(s4 * 1.4, 0.86, DOOR_Z1 - 0.42), 0.03, 0.03)
	# ---- the hand brake at the south end: its column and wheel; the end ladder at the north end
	if detail:
		var hz: float = VAN_HZ + 0.12
		b.cyl("van_frame", Vector3(1.1, 0.9, hz), Vector3(1.1, 2.3, hz), 0.035, 6)
		b.ring("van_frame", Vector3(1.1, 2.3, hz - 0.02), Vector3(1.1, 2.3, hz + 0.02), 0.22, 0.19, 14)
		for k2: int in 3:
			var ta: float = TAU * float(k2) / 3.0
			b.bar("van_frame", Vector3(1.1, 2.3, hz), Vector3(1.1 + cos(ta) * 0.2, 2.3 + sin(ta) * 0.2, hz), 0.025, 0.025, Vector3(0, 0, 1))
		for ry: float in [1.5, 1.85, 2.2, 2.55, 2.9]:
			b.cyl("steel", Vector3(-1.2, ry, -VAN_HZ - 0.1), Vector3(-0.75, ry, -VAN_HZ - 0.1), 0.018, 5)
		b.bar("van_frame", Vector3(-1.22, 1.2, -VAN_HZ - 0.08), Vector3(-1.22, 3.05, -VAN_HZ - 0.08), 0.04, 0.04)
		b.bar("van_frame", Vector3(-0.73, 1.2, -VAN_HZ - 0.08), Vector3(-0.73, 3.05, -VAN_HZ - 0.08), 0.04, 0.04)
	# ---- the arched roof (rise 0.18 over 3.2 m), its ends, the snow on it (top 3.37: the bell's perch is 3.75)
	var rr: float = 7.2
	var rc: Vector3 = Vector3(0, 3.3 - rr, 0)
	var ra: float = asin(1.6 / rr)
	b.shell("loco", rc + Vector3(0, 0, -VAN_HZ - 0.1), rc + Vector3(0, 0, VAN_HZ + 0.1), rr - 0.04, rr, -ra, ra, 10 if detail else 4)
	var ra2: float = asin(1.5 / rr)
	b.shell("snow", rc + Vector3(0, 0, -VAN_HZ), rc + Vector3(0, 0, VAN_HZ), rr, rr + 0.065, -ra2, ra2, 10 if detail else 4)
	# the gap between the walls' tops and the arched roof, closed at the ends
	for e4: float in [-1.0, 1.0]:
		b.blk("van_wood", Vector3(-VAN_HX, y1, e4 * VAN_HZ - 0.03), Vector3(VAN_HX, 3.22, e4 * VAN_HZ + 0.03))
	if detail:
		# a roof vent
		b.box("loco", Vector3(0, 3.32, 2.5), Vector3(0.35, 0.12, 0.35))
