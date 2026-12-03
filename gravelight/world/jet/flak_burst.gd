class_name FlakBurst
extends Node3D
## UPDATE 27b (T-375): what the flak beyond the map's edge looks and sounds like on the pilot's machine. One per map
## (FlakBurst.of(map_node): a child named "JetFlakFx", made on the first flight that draws flak and kept for the
## next), built once from jet_flak.json `fx` and pooled; nothing is allocated per burst:
##   tracer(from, to, tof)  a glowing streak climbing from a battery's muzzle to the burst point over tof seconds,
##                          a muzzle flash on the far ground as it leaves, and the puff where it ends
##   puff(at)               a dark bloom with a short orange flash (a burst: the end of every tracer)
## The thump of each burst is heard from the camera after distance / sound_mps (a small ring of delayed sounds).
## JetFlakMod decides the hits; this only draws. When a pool is full the oldest item is taken.

const NAME: StringName = &"JetFlakFx"
const SOUNDS: int = 16

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var cfg: Dictionary = {}
var live_puffs: int = 0                  # (tests, the cost line)
var live_tracers: int = 0
var puffs_made: int = 0                  # bursts drawn since the pool was built (tests, smokes)
var tracers_made: int = 0

var _puff_mi: Array[MeshInstance3D] = []
var _puff_mat: Array[StandardMaterial3D] = []
var _puff_t: PackedFloat32Array = PackedFloat32Array()
var _puff_r: PackedFloat32Array = PackedFloat32Array()
var _puff_base: PackedColorArray = PackedColorArray()   # (each puff's colour: the day's dark bloom, moonlit grey at night)
var _puff_next: int = 0
var _tr_mi: Array[MeshInstance3D] = []
var _tr_from: PackedVector3Array = PackedVector3Array()
var _tr_to: PackedVector3Array = PackedVector3Array()
var _tr_t: PackedFloat32Array = PackedFloat32Array()
var _tr_dur: PackedFloat32Array = PackedFloat32Array()
var _tr_next: int = 0
var _fl_mi: Array[MeshInstance3D] = []
var _fl_t: PackedFloat32Array = PackedFloat32Array()
var _fl_next: int = 0
var _snd_key: Array[String] = []
var _snd_pos: PackedVector3Array = PackedVector3Array()
var _snd_db: PackedFloat32Array = PackedFloat32Array()
var _snd_t: PackedFloat32Array = PackedFloat32Array()
var _snd_next: int = 0
var _puff_c: Color = Color(0.08, 0.07, 0.07, 0.88)
var _puff_night_c: Color = Color(0.42, 0.42, 0.46, 0.7)
var _flash_c: Color = Color(1.0, 0.66, 0.28, 0.95)
var _life: float = 3.4
var _flash_s: float = 0.14
var _muzzle_s: float = 0.18
var _muzzle_r: float = 10.0
var _tr_len: float = 26.0


## The map's pool (made under `map` on the first call).
static func of(map: Node) -> FlakBurst:
	if map == null:
		return null
	var n: Node = map.get_node_or_null(NodePath(String(NAME)))
	if n is FlakBurst and not n.is_queued_for_deletion():
		return n as FlakBurst
	var fb: FlakBurst = FlakBurst.new()
	fb.name = NAME
	map.add_child(fb)
	return fb


static func _col(a: Variant, fallback: Color) -> Color:
	if a is Array and (a as Array).size() >= 3:
		var arr: Array = a
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]) if arr.size() > 3 else 1.0)
	return fallback


static var _tex: GradientTexture2D = null


## A soft round puff (a radial gradient, built once).
static func puff_tex() -> GradientTexture2D:
	if _tex != null:
		return _tex
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.8))
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 64
	_tex.height = 64
	return _tex


static func _glow_mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	m.disable_fog = true             # (the tracers and the flashes read through the night haze, as lamps do)
	return m


func _init() -> void:
	top_level = true


func _ready() -> void:
	cfg = (GLData.table("jet_flak").get("fx", {}) as Dictionary)
	_puff_c = _col(cfg.get("puff_color"), _puff_c)
	_puff_night_c = _col(cfg.get("puff_color_night"), _puff_night_c)
	_flash_c = _col(cfg.get("flash_color"), _flash_c)
	_life = float(cfg.get("puff_life_s", 3.4))
	_flash_s = float(cfg.get("flash_s", 0.14))
	_muzzle_s = float(cfg.get("muzzle_s", 0.18))
	_muzzle_r = float(cfg.get("muzzle_r_m", 10.0))
	_tr_len = float(cfg.get("tracer_len_m", 26.0))
	var tex: GradientTexture2D = puff_tex()
	for i: int in maxi(1, int(cfg.get("puffs", 28))):
		var mi: MeshInstance3D = _quad(1.0)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true   # (a billboard drops the node's scale without it: 1 m puffs)
		mat.albedo_texture = tex
		mat.albedo_color = _puff_c
		mi.material_override = mat
		add_child(mi)
		_puff_mi.append(mi)
		_puff_mat.append(mat)
	_puff_t.resize(_puff_mi.size())
	_puff_t.fill(-1.0)
	_puff_r.resize(_puff_mi.size())
	_puff_r.fill(8.0)
	_puff_base.resize(_puff_mi.size())
	_puff_base.fill(_puff_c)
	var tr_mat: StandardMaterial3D = _glow_mat(_col(cfg.get("tracer_color"), Color(1.0, 0.55, 0.18)))
	var w: float = float(cfg.get("tracer_w_m", 0.9))
	for i: int in maxi(1, int(cfg.get("tracers", 16))):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(w, w, 1.0)          # (stretched along its -Z to the streak's length each frame)
		mi.mesh = bm
		mi.material_override = tr_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true
		add_child(mi)
		_tr_mi.append(mi)
	_tr_from.resize(_tr_mi.size())
	_tr_to.resize(_tr_mi.size())
	_tr_t.resize(_tr_mi.size())
	_tr_t.fill(-1.0)
	_tr_dur.resize(_tr_mi.size())
	_tr_dur.fill(1.0)
	var fl_mat: StandardMaterial3D = _glow_mat(_col(cfg.get("muzzle_color"), Color(1.0, 0.75, 0.35)))
	fl_mat.albedo_texture = tex
	fl_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fl_mat.billboard_keep_scale = true
	for i: int in maxi(1, int(cfg.get("flashes", 8))):
		var mi: MeshInstance3D = _quad(1.0)
		mi.material_override = fl_mat
		add_child(mi)
		_fl_mi.append(mi)
	_fl_t.resize(_fl_mi.size())
	_fl_t.fill(-1.0)
	_snd_key.resize(SOUNDS)
	_snd_key.fill("")
	_snd_pos.resize(SOUNDS)
	_snd_db.resize(SOUNDS)
	_snd_t.resize(SOUNDS)
	_snd_t.fill(-1.0)


static func _quad(size: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	mi.top_level = true
	return mi


## A shell from `from` (the battery's muzzle) to `to` (where it bursts) over `tof` seconds: the muzzle flash, the
## streak, and the puff at the end.
func tracer(from: Vector3, to: Vector3, tof: float) -> void:
	if _tr_mi.is_empty():
		return
	var i: int = _tr_next
	_tr_next = (_tr_next + 1) % _tr_mi.size()
	if _tr_t[i] >= 0.0:
		puff(_tr_to[i])   # (the oldest streak taken over: its burst now, so no shell is lost)
	_tr_from[i] = from
	_tr_to[i] = to
	_tr_t[i] = 0.0
	_tr_dur[i] = maxf(0.05, tof)
	_tr_mi[i].visible = false
	tracers_made += 1
	muzzle(from)


## A muzzle flash on the far ground.
func muzzle(at: Vector3) -> void:
	if _fl_mi.is_empty():
		return
	var i: int = _fl_next
	_fl_next = (_fl_next + 1) % _fl_mi.size()
	_fl_t[i] = 0.0
	_fl_mi[i].global_position = at
	_fl_mi[i].scale = Vector3.ONE * _muzzle_r
	_fl_mi[i].visible = true


## A burst at `at`: the bloom and its flash, and its thump heard after the sound has come from there.
func puff(at: Vector3) -> void:
	if _puff_mi.is_empty():
		return
	var i: int = _puff_next
	_puff_next = (_puff_next + 1) % _puff_mi.size()
	var pr: Array = cfg.get("puff_r", [7.0, 11.0])
	_puff_t[i] = 0.0
	_puff_r[i] = _rng.randf_range(float(pr[0]), float(pr[1]))   # (its own source: a burst never moves the global one)
	_puff_base[i] = _puff_c.lerp(_puff_night_c, DayCycle.night_weight(get_tree(), "") if is_inside_tree() else 0.0)
	_puff_mi[i].global_position = at
	_puff_mi[i].scale = Vector3.ONE * _puff_r[i] * 1.5
	_puff_mat[i].albedo_color = _flash_c
	_puff_mi[i].visible = true
	puffs_made += 1
	_burst_sound(at)


func _burst_sound(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var sc: Dictionary = GLData.table("jet_flak").get("sound", {})
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var ear: Vector3 = cam.global_position if cam != null else at
	var d: float = ear.distance_to(at)
	if d > float(sc.get("far_m", 900.0)):
		return
	var delay: float = minf(d / maxf(1.0, float(sc.get("sound_mps", 343.0))), float(sc.get("max_delay_s", 3.0)))
	later(str(sc.get("burst", "")), at, float(sc.get("burst_db", 0.0)), delay)
	if d <= float(sc.get("near_m", 70.0)):
		later(str(sc.get("near", "")), at, float(sc.get("near_db", 0.0)), delay)


## A 3D sound at `at` in `delay` seconds (the ring of SOUNDS; a full ring drops the oldest).
func later(key: String, at: Vector3, db: float, delay: float) -> void:
	if key == "" or not AudioDirector.has_sound(key):
		return
	var i: int = _snd_next
	_snd_next = (_snd_next + 1) % SOUNDS
	_snd_key[i] = key
	_snd_pos[i] = at
	_snd_db[i] = db
	_snd_t[i] = delay


func _process(delta: float) -> void:
	tick(delta)


## Every pool one step on (the clock is the frame's; tests call it by hand).
func tick(delta: float) -> void:
	var np: int = 0
	for i: int in _puff_t.size():
		if _puff_t[i] < 0.0:
			continue
		_puff_t[i] += delta
		var tt: float = _puff_t[i]
		var mi: MeshInstance3D = _puff_mi[i]
		if tt >= _life:
			_puff_t[i] = -1.0
			mi.visible = false
			continue
		np += 1
		var r: float = _puff_r[i]
		if tt < _flash_s:
			mi.scale = Vector3.ONE * r * lerpf(1.5, 1.1, tt / _flash_s)
			_puff_mat[i].albedo_color = _flash_c
		else:
			var k: float = (tt - _flash_s) / maxf(0.01, _life - _flash_s)
			mi.scale = Vector3.ONE * r * lerpf(1.0, 2.4, sqrt(k))
			var c: Color = _puff_base[i]
			c.a = _puff_base[i].a * (1.0 - k * k)
			_puff_mat[i].albedo_color = c
	live_puffs = np
	var nt: int = 0
	for i: int in _tr_t.size():
		if _tr_t[i] < 0.0:
			continue
		_tr_t[i] += delta
		var mi: MeshInstance3D = _tr_mi[i]
		var k: float = _tr_t[i] / _tr_dur[i]
		if k >= 1.0:
			_tr_t[i] = -1.0
			mi.visible = false
			puff(_tr_to[i])
			continue
		nt += 1
		var a: Vector3 = _tr_from[i]
		var b: Vector3 = _tr_to[i]
		var dir: Vector3 = b - a
		var total: float = dir.length()
		if total < 0.5:
			continue
		dir /= total
		var head: Vector3 = a + dir * total * k
		var len: float = minf(_tr_len, total * k)
		var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
		var bs: Basis = Basis.looking_at(dir, up)
		mi.global_transform = Transform3D(bs.scaled_local(Vector3(1.0, 1.0, maxf(0.5, len))), head - dir * len * 0.5)
		mi.visible = true
	live_tracers = nt
	for i: int in _fl_t.size():
		if _fl_t[i] < 0.0:
			continue
		_fl_t[i] += delta
		if _fl_t[i] >= _muzzle_s:
			_fl_t[i] = -1.0
			_fl_mi[i].visible = false
		else:
			_fl_mi[i].scale = Vector3.ONE * _muzzle_r * (1.0 - 0.6 * _fl_t[i] / _muzzle_s)
	for i: int in SOUNDS:
		if _snd_t[i] < 0.0:
			continue
		_snd_t[i] -= delta
		if _snd_t[i] <= 0.0:
			_snd_t[i] = -1.0
			AudioDirector.play_3d(_snd_key[i], _snd_pos[i], _snd_db[i], 0.06)


## Live items in all three pools (tests: never more than the caps).
func live() -> Vector3i:
	var f: int = 0
	for t: float in _fl_t:
		if t >= 0.0:
			f += 1
	return Vector3i(live_puffs, live_tracers, f)


## The pools' sizes (the caps).
func caps() -> Vector3i:
	return Vector3i(_puff_mi.size(), _tr_mi.size(), _fl_mi.size())
