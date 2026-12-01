class_name ChalkMark
extends Node3D
## UPDATE 22 section 7 (T-304): a Chalk Mark on a wall: one Decal with a procedural white-on-clear texture drawn from
## the mark's `art` in data/gravelight/cosmetics/chalk.json (our own strokes: no image files). One per player at a
## time (SquadSocial replaces it), dimmer after one round and gone after `fade_rounds` rounds. Presentation only:
## no collision, no gameplay.

const TEX_PX: int = 128

static var _tex: Dictionary = {}   # chalk id -> ImageTexture

var pid: int = 0
var chalk_id: String = ""
var rounds_seen: int = 0
## Where it sits (the host shares these with a client that joined late).
var spot: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.UP
var _decal: Decal = null
var _fade_rounds: int = 2


## The decal's basis for a surface with outward `normal`: local Y is the normal (the decal projects against it), the
## image's right is along the wall and its top is up (a floor mark reads from the north).
static func basis_for(normal: Vector3) -> Basis:
	var y: Vector3 = normal.normalized()
	var ref: Vector3 = Vector3.UP if absf(y.y) < 0.9 else Vector3.FORWARD
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


## A mark's texture (cached per id); null for an id with no art.
static func texture_for(id: String) -> ImageTexture:
	if _tex.has(id):
		return _tex[id]
	var row: Dictionary = Cosmetics.row("chalk", id)
	var art: Variant = row.get("art", null)
	if not (art is Dictionary):
		return null
	var t: ImageTexture = ImageTexture.create_from_image(build_image(art as Dictionary, id))
	_tex[id] = t
	return t


## The chalk picture (pure): strokes are polylines in 0..1 (y down), `w` in 1/128ths, `dot` stamps the points only.
## A deterministic grain (from the id) breaks the line up like chalk on rough plaster.
static func build_image(art: Dictionary, seed_id: String = "") -> Image:
	var img: Image = Image.create(TEX_PX, TEX_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.93, 0.86, 0.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_id) if seed_id != "" else 1
	for s: Variant in art.get("strokes", []):
		var st: Dictionary = s as Dictionary
		var pts: Array = st.get("pts", [])
		var w: float = float(st.get("w", 4.0))
		if pts.is_empty():
			continue
		if bool(st.get("dot", false)) or pts.size() == 1:
			for p: Variant in pts:
				_stamp(img, (p as Array)[0] * float(TEX_PX), (p as Array)[1] * float(TEX_PX), w * 0.5, rng)
			continue
		for i: int in pts.size() - 1:
			var a: Vector2 = Vector2(float((pts[i] as Array)[0]), float((pts[i] as Array)[1])) * float(TEX_PX)
			var b: Vector2 = Vector2(float((pts[i + 1] as Array)[0]), float((pts[i + 1] as Array)[1])) * float(TEX_PX)
			var steps: int = maxi(1, int(a.distance_to(b) / 1.0))
			for k: int in steps + 1:
				var q: Vector2 = a.lerp(b, float(k) / float(steps))
				_stamp(img, q.x + rng.randf_range(-0.5, 0.5), q.y + rng.randf_range(-0.5, 0.5), w * 0.5, rng)
	return img


static func _stamp(img: Image, cx: float, cy: float, r: float, rng: RandomNumberGenerator) -> void:
	var x0: int = maxi(0, int(floor(cx - r - 1.0)))
	var x1: int = mini(TEX_PX - 1, int(ceil(cx + r + 1.0)))
	var y0: int = maxi(0, int(floor(cy - r - 1.0)))
	var y1: int = mini(TEX_PX - 1, int(ceil(cy + r + 1.0)))
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(Vector2(cx, cy))
			if d > r + 0.5:
				continue
			var cov: float = clampf(r + 0.5 - d, 0.0, 1.0)
			var grain: float = 0.62 + 0.38 * rng.randf()
			var a: float = cov * grain
			var old: Color = img.get_pixel(x, y)
			if a > old.a:
				img.set_pixel(x, y, Color(0.96, 0.94, 0.88, minf(a, 0.92)))


## Puts the decal on a surface at `pos` with outward `normal` (world space; the node must be in the tree).
func place(chalk: String, at: Vector3, normal: Vector3, cfg: Dictionary, owner_pid: int) -> void:
	pid = owner_pid
	chalk_id = chalk
	_fade_rounds = maxi(1, int(cfg.get("fade_rounds", 2)))
	name = "Chalk%d" % owner_pid
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.5:
		n = Vector3.UP
	spot = at
	facing = n
	global_transform = Transform3D(basis_for(n), at + n * float(cfg.get("lift_m", 0.02)))
	_decal = Decal.new()
	var sz: float = float(cfg.get("size_m", 0.9))
	_decal.size = Vector3(sz, float(cfg.get("depth_m", 0.3)), sz)
	_decal.texture_albedo = texture_for(chalk)
	_decal.cull_mask = 1   # the world only: a zombie walking past is not chalked
	_decal.upper_fade = 0.2
	_decal.lower_fade = 0.2
	add_child(_decal)


## A round began: the mark dims after the first and goes after `fade_rounds`. Returns false when it is gone.
func round_passed() -> bool:
	rounds_seen += 1
	if rounds_seen >= _fade_rounds:
		queue_free()
		return false
	if _decal != null:
		_decal.modulate = Color(1, 1, 1, 1.0 - 0.55 * float(rounds_seen) / float(_fade_rounds))
	return true


## A mark placed before this peer joined: as dim as it is for the others (`rounds` rounds seen).
func age_to(rounds: int) -> void:
	rounds_seen = clampi(rounds, 0, _fade_rounds - 1)
	if _decal != null:
		_decal.modulate = Color(1, 1, 1, strength())


## 1.0 fresh .. lower as it ages (tests).
func strength() -> float:
	return 1.0 - 0.55 * float(rounds_seen) / float(_fade_rounds)
