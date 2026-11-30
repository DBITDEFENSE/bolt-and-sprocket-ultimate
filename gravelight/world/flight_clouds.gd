class_name FlightClouds
extends Node3D
## T-334 (UPDATE 23 §4): the broken cloud deck the Ho 229 flies over, into and through (cloud_layer.gdshader). A
## stack of big horizontal cards between the deck's base and top (data/gravelight/flight_view.json "clouds"), kept
## under the camera (the noise is in world space, so the clouds stand still while the cards follow), drifting on the
## wind. FlightView builds it at the first flight and shows it only while a flight camera looks: the ground game's
## sky is the painted deck of the sky dome, as before (a ground player's sky loses nothing to it). density(p) is the
## same cloud on the CPU: how deep in cloud a point is, 0..1 (FlightView.cloud_at, the in-cloud fog, §3's effects).

const SHADER: String = "res://gravelight/world/shaders/cloud_layer.gdshader"
const TEX_SIZE: int = 256

var cfg: Dictionary = {}
var base_m: float = 380.0
var top_m: float = 500.0
var cover: float = 0.42
var period_m: float = 2600.0
var detail_period_m: float = 560.0
var detail: float = 1.0
var wind: Vector2 = Vector2(2.4, 0.9)
var offset: Vector2 = Vector2.ZERO
var cards: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []
var _cover_img: Image
var _detail_img: Image


static func build(parent: Node, c: Dictionary, compat: bool, images: Array = []) -> FlightClouds:
	var fc: FlightClouds = FlightClouds.new()
	fc.name = "FlightClouds"
	fc.cfg = c
	fc.visible = false
	parent.add_child(fc)
	fc._build(compat, images)
	return fc


## The coverage and detail noise images (pure: a worker thread may make them; FlightView does after the map loads).
static func make_images() -> Array:
	return [_noise_image(4401, 3.0, 5), _noise_image(4402, 4.0, 3)]


func _build(compat: bool, images: Array) -> void:
	base_m = float(cfg.get("base_m", 380.0))
	top_m = float(cfg.get("top_m", 500.0))
	cover = float(cfg.get("cover", 0.42))
	period_m = float(cfg.get("period_m", 2600.0))
	detail_period_m = float(cfg.get("detail_period_m", 560.0))
	var w: Array = cfg.get("wind", [2.4, 0.9])
	wind = Vector2(float(w[0]), float(w[1]))
	detail = 0.0 if compat else 1.0
	var imgs: Array = images if images.size() == 2 else make_images()
	_cover_img = imgs[0]
	_detail_img = imgs[1]
	var cover_tex: ImageTexture = ImageTexture.create_from_image(_mipped(_cover_img))
	var detail_tex: ImageTexture = ImageTexture.create_from_image(_mipped(_detail_img))
	var n: int = int(cfg.get("layers_compat" if compat else "layers", 2 if compat else 6))
	var size: float = float(cfg.get("size_m", 6400.0))
	var sh: Shader = load(SHADER) as Shader
	var nf: Array = cfg.get("near_fade", [10.0, 60.0])
	for i: int in n:
		var t: float = (float(i) + 0.5) / float(n)
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("cover_tex", cover_tex)
		m.set_shader_parameter("detail_tex", detail_tex)
		m.set_shader_parameter("period_m", period_m)
		m.set_shader_parameter("detail_period_m", detail_period_m)
		m.set_shader_parameter("layer_t", t)
		m.set_shader_parameter("cover", cover)
		m.set_shader_parameter("detail", detail)
		# the stack as opaque as six cards of `opacity` would be, whatever the number of cards
		m.set_shader_parameter("opacity", 1.0 - pow(1.0 - float(cfg.get("opacity", 0.5)), 6.0 / float(n)))
		m.set_shader_parameter("near_fade", Vector2(float(nf[0]), float(nf[1])))
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(size, size)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "CloudCard%d" % i
		mi.mesh = pm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.position = Vector3(0.0, lerpf(base_m, top_m, t), 0.0)
		add_child(mi)
		cards.append(mi)
		mats.append(m)


## A tileable noise image (L8, TEX_SIZE square, values spread over 0..1).
static func _noise_image(seed_v: int, freq_tiles: float, octaves: int) -> Image:
	var fn: FastNoiseLite = FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.seed = seed_v
	fn.frequency = freq_tiles / float(TEX_SIZE)
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = octaves
	var img: Image = fn.get_seamless_image(TEX_SIZE, TEX_SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_L8)
	return img


static func _mipped(img: Image) -> Image:
	var m: Image = img.duplicate() as Image
	m.generate_mipmaps()
	return m


## Each frame while shown: the cards under the camera, the wind, the light and the fog.
func tick(delta: float, cam_pos: Vector3, key: Color, ambient: Color, fog: Color, fog_depth: Vector3) -> void:
	offset += wind * delta
	position = Vector3(snappedf(cam_pos.x, 1.0), 0.0, snappedf(cam_pos.z, 1.0))
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("offset", offset)
		m.set_shader_parameter("key_color", Vector3(key.r, key.g, key.b))
		m.set_shader_parameter("ambient_color", Vector3(ambient.r, ambient.g, ambient.b))
		m.set_shader_parameter("fog_color", Vector3(fog.r, fog.g, fog.b))
		m.set_shader_parameter("fog_depth", fog_depth)


## The deck's half thickness at a ground point, 0..1 (cloud_layer.gdshader's thickness(), on the CPU).
func thickness(x: float, z: float) -> float:
	var c: float = _sample(_cover_img, (x + offset.x) / period_m, (z + offset.y) / period_m)
	var d: float = _sample(_detail_img, (x + offset.x * 1.6) / detail_period_m, (z + offset.y * 1.6) / detail_period_m)
	var n: float = lerpf(c, c * 0.72 + d * 0.28, detail)
	var thr: float = 1.0 - cover
	return smoothstep(thr - 0.04, thr + 0.3, n)


## How deep in cloud the point `p` is: 0 outside the deck or in a gap, 1 well inside a cloud.
func density(p: Vector3) -> float:
	if p.y <= base_m or p.y >= top_m:
		return 0.0
	var t: float = (p.y - base_m) / (top_m - base_m)
	var reach: float = absf(t * 2.0 - 1.0)
	if t < 0.5:
		reach *= 0.75
	return smoothstep(0.0, 0.12, thickness(p.x, p.z) - reach)


## Bilinear, wrapping (the texture's sampler: linear, repeat).
static func _sample(img: Image, u: float, v: float) -> float:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var fx: float = fposmod(u, 1.0) * w - 0.5
	var fy: float = fposmod(v, 1.0) * h - 0.5
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var tx: float = fx - x0
	var ty: float = fy - y0
	var a: float = img.get_pixel(posmod(x0, w), posmod(y0, h)).r
	var b: float = img.get_pixel(posmod(x0 + 1, w), posmod(y0, h)).r
	var c: float = img.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).r
	var d: float = img.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)).r
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)
