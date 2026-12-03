class_name StockMesh
extends RefCounted
## T-387 (UPDATE 28 item 6): a small mesh builder for the big vehicles built in code (RailStock: Kaltenbrunn's
## locomotive and boxcar). Pieces (boxes, cylinders between two points, arched shells, domes, bars, spoked wheels)
## are added in the vehicle's own frame and gathered per material key, so a whole vehicle is one MeshInstance3D with
## one surface per material (one draw call each). Every vertex carries:
##   COLOR  the weathering tint (`tint`, a Callable(Vector3) -> Color: soot, dust, streaks; multiplied into the
##          albedo by the vehicle's material copies)
##   UV2    a planar map in metres / `uv2_tile` by the face's main axis: the rivet rows the riveted materials draw as
##          normal detail (no rivet is geometry)
## The map's materials are world-triplanar (Mats), so no UV1 is needed. Faces are wound for Godot's front face
## ((c - a) x (b - a) along the normal), checked per triangle.

var parts: Dictionary = {}          # material key -> SurfaceTool
var tint: Callable = Callable()
var uv2_tile: float = 0.6
var tris: int = 0


func _st(key: String) -> SurfaceTool:
	if not parts.has(key):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[key] = st
	return parts[key]


func _uv2(p: Vector3, n: Vector3) -> Vector2:
	var a: Vector3 = n.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector2(p.z, p.y) / uv2_tile
	if a.y >= a.z:
		return Vector2(p.x, p.z) / uv2_tile
	return Vector2(p.x, p.y) / uv2_tile


func _vert(st: SurfaceTool, p: Vector3, n: Vector3, fn: Vector3) -> void:
	st.set_normal(n)
	st.set_color(tint.call(p) if tint.is_valid() else Color.WHITE)
	st.set_uv2(_uv2(p, fn))
	st.add_vertex(p)


## One triangle with per-corner normals; turned round when its winding disagrees with them.
func tri(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var fn: Vector3 = (na + nb + nc)
	if (c - a).cross(b - a).dot(fn) < 0.0:
		var t: Vector3 = b
		b = c
		c = t
		var tn: Vector3 = nb
		nb = nc
		nc = tn
	var st: SurfaceTool = _st(key)
	_vert(st, a, na, fn)
	_vert(st, b, nb, fn)
	_vert(st, c, nc, fn)
	tris += 1


## A flat quad a-b-c-d (in order round its edge) facing `n`.
func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	tri(key, a, b, c, n, n, n)
	tri(key, a, c, d, n, n, n)


## An axis-aligned box from two corners.
func blk(key: String, lo: Vector3, hi: Vector3) -> void:
	box(key, (lo + hi) * 0.5, (hi - lo).abs(), Basis.IDENTITY)


## A box of `size` at `c` turned by `b`; `skip` leaves faces out (bit 0 -X, 1 +X, 2 -Y, 3 +Y, 4 -Z, 5 +Z).
func box(key: String, c: Vector3, size: Vector3, b: Basis = Basis.IDENTITY, skip: int = 0) -> void:
	var h: Vector3 = size * 0.5
	var ax: Array = [b.x.normalized(), b.y.normalized(), b.z.normalized()]
	for i: int in 3:
		for s: int in [-1, 1]:
			if skip & (1 << (i * 2 + (0 if s < 0 else 1))):
				continue
			var n: Vector3 = (ax[i] as Vector3) * float(s)
			var u: Vector3 = ax[(i + 1) % 3] * h[(i + 1) % 3]
			var v: Vector3 = ax[(i + 2) % 3] * h[(i + 2) % 3]
			var f: Vector3 = c + n * h[i]
			quad(key, f - u - v, f + u - v, f + u + v, f - u + v, n)


## A bar of `w` x `t` cross-section from `a` to `b` (`up` sets which way the `t` side faces).
func bar(key: String, a: Vector3, b: Vector3, w: float, t: float, up: Vector3 = Vector3.UP) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.0001:
		return
	var z: Vector3 = d / l
	var x: Vector3 = up.cross(z)
	if x.length() < 0.001:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y: Vector3 = z.cross(x).normalized()
	box(key, (a + b) * 0.5, Vector3(w, t, l), Basis(x, y, z))


## An orthonormal frame whose Z runs along `d`.
static func frame_along(d: Vector3) -> Basis:
	var z: Vector3 = d.normalized()
	var ref: Vector3 = Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = ref.cross(z).normalized()
	var y: Vector3 = z.cross(x).normalized()
	return Basis(x, y, z)


## A cylinder of radius `r` from `a` to `b` with `seg` sides; caps at either end when asked. `smooth` shades the
## side round (false: faceted, for hexagon nuts and the like).
func cyl(key: String, a: Vector3, b: Vector3, r: float, seg: int = 16, cap_a: bool = true, cap_b: bool = true, smooth: bool = true) -> void:
	cone(key, a, b, r, r, seg, cap_a, cap_b, smooth)


## A cylinder whose radius goes from `ra` at `a` to `rb` at `b` (a cone frustum).
func cone(key: String, a: Vector3, b: Vector3, ra: float, rb: float, seg: int = 16, cap_a: bool = true, cap_b: bool = true, smooth: bool = true) -> void:
	var f: Basis = frame_along(b - a)
	var l: float = (b - a).length()
	var slope: float = (ra - rb) / maxf(l, 0.0001)
	for i: int in seg:
		var t0: float = TAU * float(i) / float(seg)
		var t1: float = TAU * float(i + 1) / float(seg)
		var d0: Vector3 = f.x * cos(t0) + f.y * sin(t0)
		var d1: Vector3 = f.x * cos(t1) + f.y * sin(t1)
		var n0: Vector3 = (d0 + f.z * slope).normalized()
		var n1: Vector3 = (d1 + f.z * slope).normalized()
		if not smooth:
			var nm: Vector3 = ((d0 + d1) * 0.5 + f.z * slope).normalized()
			n0 = nm
			n1 = nm
		var p0: Vector3 = a + d0 * ra
		var p1: Vector3 = a + d1 * ra
		var q0: Vector3 = b + d0 * rb
		var q1: Vector3 = b + d1 * rb
		tri(key, p0, p1, q1, n0, n1, n1)
		tri(key, p0, q1, q0, n0, n1, n0)
		if cap_a and ra > 0.0:
			tri(key, a, p1, p0, -f.z, -f.z, -f.z)
		if cap_b and rb > 0.0:
			tri(key, b, q0, q1, f.z, f.z, f.z)


## A ring (a tube's wall with its two flat faces and inner face): outer `r`, inner `ri`, from `a` to `b`.
func ring(key: String, a: Vector3, b: Vector3, r: float, ri: float, seg: int = 20) -> void:
	var f: Basis = frame_along(b - a)
	for i: int in seg:
		var t0: float = TAU * float(i) / float(seg)
		var t1: float = TAU * float(i + 1) / float(seg)
		var d0: Vector3 = f.x * cos(t0) + f.y * sin(t0)
		var d1: Vector3 = f.x * cos(t1) + f.y * sin(t1)
		# outer wall, inner wall (facing the axis), the two annuli
		tri(key, a + d0 * r, a + d1 * r, b + d1 * r, d0, d1, d1)
		tri(key, a + d0 * r, b + d1 * r, b + d0 * r, d0, d1, d0)
		tri(key, a + d0 * ri, b + d1 * ri, a + d1 * ri, -d0, -d1, -d1)
		tri(key, a + d0 * ri, b + d0 * ri, b + d1 * ri, -d0, -d0, -d1)
		quad(key, a + d0 * ri, a + d0 * r, a + d1 * r, a + d1 * ri, -f.z)
		quad(key, b + d0 * ri, b + d1 * ri, b + d1 * r, b + d0 * r, f.z)


## Part of a thick tube round the axis `a`..`b`: from angle `t0` to `t1` (radians from frame_along's Y towards its X:
## for an axis along +Z, 0 is straight up and +PI/2 is +X), radii `ri`..`ro`. Roofs, the snow on a boiler, a cab's
## arched roof. `ends` closes the two long edges and the two arched ends.
func shell(key: String, a: Vector3, b: Vector3, ri: float, ro: float, t0: float, t1: float, seg: int = 12, ends: bool = true) -> void:
	var f: Basis = frame_along(b - a)
	var pts: Array = []
	for i: int in seg + 1:
		var t: float = lerpf(t0, t1, float(i) / float(seg))
		pts.append(f.y * cos(t) + f.x * sin(t))
	for i: int in seg:
		var d0: Vector3 = pts[i]
		var d1: Vector3 = pts[i + 1]
		tri(key, a + d0 * ro, b + d1 * ro, a + d1 * ro, d0, d1, d1)
		tri(key, a + d0 * ro, b + d0 * ro, b + d1 * ro, d0, d0, d1)
		tri(key, a + d0 * ri, a + d1 * ri, b + d1 * ri, -d0, -d1, -d1)
		tri(key, a + d0 * ri, b + d1 * ri, b + d0 * ri, -d0, -d1, -d0)
		if ends:
			quad(key, a + d0 * ri, a + d0 * ro, a + d1 * ro, a + d1 * ri, -f.z)
			quad(key, b + d0 * ri, b + d1 * ri, b + d1 * ro, b + d0 * ro, f.z)
	if ends:
		for k: int in [0, seg]:
			var d: Vector3 = pts[k]
			var side: Vector3 = (f.y * -sin(t0) + f.x * cos(t0)) * -1.0 if k == 0 else (f.y * -sin(t1) + f.x * cos(t1))
			quad(key, a + d * ri, b + d * ri, b + d * ro, a + d * ro, side)


## The upper half of an ellipsoid at `c`: radius `r` across, `h` high (a steam dome's cap, a lamp's top).
func dome(key: String, c: Vector3, r: float, h: float, seg: int = 14, rings: int = 4) -> void:
	for j: int in rings:
		var p0: float = (PI * 0.5) * float(j) / float(rings)
		var p1: float = (PI * 0.5) * float(j + 1) / float(rings)
		for i: int in seg:
			var t0: float = TAU * float(i) / float(seg)
			var t1: float = TAU * float(i + 1) / float(seg)
			var v: Array = []
			var nv: Array = []
			for pp: Array in [[p0, t0], [p0, t1], [p1, t1], [p1, t0]]:
				var ph: float = pp[0]
				var th: float = pp[1]
				var u: Vector3 = Vector3(cos(th) * cos(ph), sin(ph), sin(th) * cos(ph))
				v.append(c + Vector3(u.x * r, u.y * h, u.z * r))
				nv.append(Vector3(u.x / r, u.y / h, u.z / r).normalized())
			tri(key, v[0], v[1], v[2], nv[0], nv[1], nv[2])
			if j < rings - 1:
				tri(key, v[0], v[2], v[3], nv[0], nv[2], nv[3])


## A spoked wheel on an axle along X at `c`: the tyre (`r`, `w` wide) with its flange on the inside (`inner` = the
## side towards the vehicle's middle, -1 or +1 in X), the rim, `spokes` spokes, the hub, a balance weight opposite
## the crank pin at angle `crank` (radians; < -9 for none), and the crank boss. With `spokes` 0: a plain disc wheel.
func wheel(tyre_key: String, body_key: String, c: Vector3, r: float, w: float, inner: float, spokes: int, crank: float = -10.0, seg: int = 22) -> void:
	var ax: Vector3 = Vector3.RIGHT
	var hw: Vector3 = ax * (w * 0.5)
	ring(tyre_key, c - hw, c + hw, r, r * 0.84, seg)
	# the flange, a lip on the rail side
	var fl: Vector3 = ax * inner * (w * 0.5)
	ring(tyre_key, c + fl, c + fl + ax * inner * 0.03, r * 1.07, r * 0.9, seg)
	var hub_r: float = r * 0.2
	cyl(body_key, c - hw * 1.3, c + hw * 1.3, hub_r, 10)
	if spokes <= 0:
		cyl(body_key, c - hw * 0.35, c + hw * 0.35, r * 0.85, seg, true, true)
		return
	var sw: float = r * 0.075
	for i: int in spokes:
		var t: float = TAU * float(i) / float(spokes)
		var d: Vector3 = Vector3(0, sin(t), cos(t))
		bar(body_key, c + d * hub_r * 0.9, c + d * r * 0.86, w * 0.45, sw, ax)
	if crank > -9.0:
		var dc: Vector3 = Vector3(0, sin(crank), cos(crank))
		var dperp: Vector3 = ax.cross(dc)
		# the balance weight: a thick block between the spokes opposite the pin
		box(body_key, c - dc * r * 0.58, Vector3(w * 0.55, r * 0.34, r * 0.75), Basis(ax, -dc, dperp).orthonormalized())
		cyl(body_key, c + dc * r * 0.46 - hw * 1.1, c + dc * r * 0.46 + hw * 1.1, r * 0.13, 10)


## The finished mesh: one surface per material key, in `order` first then the rest by name. `mats` maps a key to
## its material (missing keys use Mats). Returns null when nothing was added.
func commit(mats: Dictionary, order: Array = []) -> ArrayMesh:
	if parts.is_empty():
		return null
	var keys: Array = []
	for k: String in order:
		if parts.has(k):
			keys.append(k)
	var rest: Array = parts.keys()
	rest.sort()
	for k: String in rest:
		if not keys.has(k):
			keys.append(k)
	var m: ArrayMesh = ArrayMesh.new()
	for k: String in keys:
		var st: SurfaceTool = parts[k]
		st.index()
		st.commit(m)
		var si: int = m.get_surface_count() - 1
		m.surface_set_name(si, k)
		var mat: Material = mats.get(k) if mats.has(k) else Mats.get_mat(k)
		m.surface_set_material(si, mat)
	return m


## Triangles in a mesh (every surface).
static func triangles(m: Mesh) -> int:
	if m == null:
		return 0
	var n: int = 0
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var ix: Variant = a[Mesh.ARRAY_INDEX]
		n += ((ix as PackedInt32Array).size() if ix != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n
