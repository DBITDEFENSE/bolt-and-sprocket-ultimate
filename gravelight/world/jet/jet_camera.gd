class_name JetCamera
extends Camera3D
## T-295, rebuilt in T-333 (UPDATE 23 §3): the pilot's camera while the Ho 229 flies (the pilot's machine only;
## JetFlight makes it current, feeds it every rendered frame and frees it). Numbers: data/gravelight/jet.json "camera".
##   chase     behind and above the jet, looking along the pilot's aim (mouse-aim: the aim circle sits in the middle and
##             the jet drifts in the frame as it comes round to it; direct: along the nose). Springs on the view's
##             direction (rot_rate), on the offset from the jet (pos_rate) and on the up (the jet's bank, a share), all
##             1 - exp(-rate dt) so a 30 Hz and a 240 Hz frame rate end in the same place; a small lag of the position
##             along the flight path sells the speed (speed_lag_s). Free look orbits the view round the jet.
##   cockpit   at the model's Eye anchor (jet.json flight.eye). The head lags and drops a little with G and with the
##             push of the throttle / the airbrake, and comes back (head_*); free look turns the head. No viewmodel.
##   gunsight  held (jet_gunsight): from just above the nose ahead of the windscreen (gunsight_at, off the eye) along the gun line to the
##             guns' meeting point, zoomed (gunsight_zoom) and tilted down a little (gunsight_tilt_deg) so the bomb
##             sight's point stays in the frame in a dive; blended in and out over a few frames.
## On top of every view: the FOV widens with speed (fov_curve, tuned to the U23 speeds: stall 32, cruise 85, top 120,
## dive 165 m/s) and near the deck (ground_rush_*); a light shake builds with speed past cruise, with the buffet and
## in a cloud; hard pulls squeeze the frame (the FOV narrows, the chase closes and drops: squeeze_*); wind streaks
## stream past at high speed, in hard pulls and near the ground; a cloud (FlightSky.cloud_at / a node in group
## flight_clouds) veils the view. The shake, the squeeze, the head's G and the streaks scale with the Camera Sway
## setting (full / reduced / off) and the shake also with Screen Shake; Reduce Motion turns all of them and the speed
## FOV off. The chase never goes under the ground (one ray a frame). Motion blur: none (Godot 4.7 has no built-in
## one; a compositor effect would be Forward+ only): the FOV, the shake and the streaks carry the speed on every
## renderer, the web build's Compatibility one included.
## The viewmodel's render layer is left out (WeaponHolder.VM_LAYER), as TankCamera does. Group flight_camera (T-334:
## MapRoot's flight render profile finds it); far >= 6000 (the bounds' far corner at the ceiling).

const CHASE_BACK: float = 15.0
const CHASE_UP: float = 4.2
const LOOK_AHEAD: float = 30.0
const MASK_GROUND: int = 1 | (1 << 8)

var cockpit: bool = false
var gunsight: bool = false           # held: the gunsight view (JetFlight sets it every frame)
var eye: Vector3 = Vector3(0.0, 1.55, -1.25)
var base_fov: float = 75.0
var aim: Vector3 = Vector3.ZERO      # T-332 mouse-aim: the camera looks along the pilot's aim (ZERO: along the nose)
var look: Vector2 = Vector2.ZERO     # T-332 free look: (yaw, pitch) off that, radians
## What the flight tells the camera every frame (JetFlight._process): g, buffet, stall, agl (m), vel (world m/s),
## gun (the guns' meeting point, world), in_cloud 0..1.
var feel: Dictionary = {}
var cfg: Dictionary = {}
var ground_fn: Callable = Callable()  # (Vector3) -> ground height under it; the flight's
var shake_now: float = 0.0           # degrees of shake this frame (tests, the capture log)
var squeeze_now: float = 0.0
var gs_blend: float = 0.0            # 0 the chase / cockpit .. 1 the gunsight
## UPDATE 27 (T-363, the assist levels; JetAssist.camera_apply / JetAssistMod set these): calm = the share of the shake
## and the G squeeze kept (Easy about a third), level_horizon = the chase view's up stays the world's (Easy),
## look_target = a world point the view turns to while jet_look_target is held (INF: none; the aim does not move).
var calm: float = 1.0
var level_horizon: bool = false
var look_target: Vector3 = Vector3.INF
var _off: Vector3 = Vector3.INF      # the chase's offset from the jet (sprung)
var _up: Vector3 = Vector3.UP
var _dir: Vector3 = Vector3.ZERO
var _fov: float = -1.0
var _head: Vector3 = Vector3.ZERO
var _prev_speed: float = -1.0
var _accel: float = 0.0
var _t: float = 0.0
var _streaks: GPUParticles3D = null
var _veil: MeshInstance3D = null


func _init() -> void:
	cull_mask = cull_mask & ~WeaponHolder.VM_LAYER
	near = 0.05
	far = 6000.0
	add_to_group(&"flight_camera")   # (T-334: MapRoot's flight render profile looks for this group)
	cfg = GLData.table("jet").get("camera", {})


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_build_streaks()
		_build_veil()


func begin(from: Camera3D) -> void:
	if from != null:
		global_transform = from.global_transform
		base_fov = from.fov
	fov = base_fov
	make_current()


func toggle() -> void:
	cockpit = not cockpit
	snap()


## Drops every spring's memory: the next follow() puts the camera straight where it belongs (a view change, a
## placement by a test or a capture).
func snap() -> void:
	_off = Vector3.INF
	_dir = Vector3.ZERO
	_fov = -1.0
	_head = Vector3.ZERO
	_prev_speed = -1.0
	gs_blend = 1.0 if gunsight else 0.0


func c(key: String, fallback: float) -> float:
	return float(cfg.get(key, fallback))


# ================================================================== the math (pure; test_u23_jet_camera)

## A spring's share of the way to its target this frame: frame-rate independent.
static func spring_k(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(0.0, rate) * maxf(0.0, delta))


## Degrees the FOV widens at `speed` m/s (camera.fov_curve: [[m/s, degrees], ...], linear between, flat outside).
static func speed_fov(speed: float, cc: Dictionary) -> float:
	var curve: Array = cc.get("fov_curve", [[32.0, 0.0], [85.0, 5.0], [120.0, 9.0], [165.0, 15.0]])
	if curve.is_empty():
		return 0.0
	if speed <= float((curve[0] as Array)[0]):
		return float((curve[0] as Array)[1])
	for i: int in range(1, curve.size()):
		var a: Array = curve[i - 1]
		var b: Array = curve[i]
		if speed <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (speed - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])))
	return float((curve[curve.size() - 1] as Array)[1])


## The Camera Sway share (full 1, reduced 0.5, off 0), 0 under Reduce Motion: what scales the shake, the squeeze, the
## head's G and the streaks.
static func sway_k(values: Dictionary) -> float:
	if bool(values.get("reduce_motion", false)):
		return 0.0
	match str(values.get("camera_sway", "full")):
		"off":
			return 0.0
		"reduced":
			return 0.5
	return 1.0


## The shake's share: sway_k x Screen Shake.
static func shake_k(values: Dictionary) -> float:
	return sway_k(values) * clampf(float(values.get("screen_shake", 1.0)), 0.0, 1.5)


## Degrees of shake for this state before the settings' share: speed past shake_from_mps, the buffet, a cloud, the deck.
static func shake_deg(speed: float, buffet: float, in_cloud: float, agl: float, cc: Dictionary) -> float:
	var from_v: float = float(cc.get("shake_from_mps", 85.0))
	var full_v: float = float(cc.get("shake_full_mps", 165.0))
	var sv: float = clampf((speed - from_v) / maxf(1.0, full_v - from_v), 0.0, 1.0)
	var low: float = clampf(1.0 - agl / maxf(1.0, float(cc.get("ground_rush_agl", 35.0))), 0.0, 1.0) * clampf(speed / 80.0, 0.0, 1.0)
	return float(cc.get("shake_speed_deg", 0.35)) * sv + float(cc.get("shake_buffet_deg", 0.9)) * clampf(buffet, 0.0, 1.0) \
		+ float(cc.get("shake_cloud_deg", 0.3)) * clampf(in_cloud, 0.0, 1.0) + float(cc.get("shake_low_deg", 0.12)) * low


## The squeeze's share 0..1 by the load factor (squeeze_from_g .. squeeze_full_g).
static func squeeze_of(g: float, cc: Dictionary) -> float:
	return clampf((absf(g) - float(cc.get("squeeze_from_g", 2.5))) / maxf(0.1, float(cc.get("squeeze_full_g", 7.0)) - float(cc.get("squeeze_from_g", 2.5))), 0.0, 1.0)


## A zoomed view's FOV for a base FOV and a zoom factor.
static func zoom_fov(base: float, zoom: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) / maxf(1.0, zoom)))


## The gunsight view's transform for the jet at `xf`, the guns meeting at `gun` (world): from the eye plus
## gunsight_at, along the gun line, tilted down by gunsight_tilt_deg, rolled with the airframe.
static func gunsight_xf(xf: Transform3D, eye_at: Vector3, gun: Vector3, cc: Dictionary) -> Transform3D:
	var off: Array = cc.get("gunsight_at", [0.0, -0.15, -1.5])
	var at: Vector3 = xf * (eye_at + Vector3(float(off[0]), float(off[1]), float(off[2])))
	var dir: Vector3 = (gun - at).normalized() if gun.is_finite() and gun.distance_to(at) > 1.0 else -xf.basis.z
	var up: Vector3 = xf.basis.y
	if absf(dir.dot(up)) > 0.98:
		up = Vector3.UP
	var b: Basis = Basis.looking_at(dir, up)
	b = b.rotated(b.x, -deg_to_rad(float(cc.get("gunsight_tilt_deg", 4.0))))
	return Transform3D(b.orthonormalized(), at)


# ================================================================== the frame

## Follows the jet's (interpolated) transform `xf` at `speed` m/s (JetFlight._process, every rendered frame).
func follow(xf: Transform3D, speed: float, delta: float) -> void:
	_t += delta
	var vals: Dictionary = GLSettings.values if GLSettings != null else {}
	var mk: float = sway_k(vals)
	var reduce: bool = bool(vals.get("reduce_motion", false))
	var g: float = float(feel.get("g", 1.0))
	var buffet: float = maxf(float(feel.get("buffet", 0.0)), float(feel.get("stall", 0.0)) * 0.6)
	var agl: float = float(feel.get("agl", 1000.0))
	var vel: Vector3 = feel.get("vel", -xf.basis.z * speed)
	var cloud: float = float(feel.get("in_cloud", 0.0))
	if _prev_speed < 0.0:
		_prev_speed = speed
	_accel = lerpf(_accel, (speed - _prev_speed) / maxf(delta, 0.0001), spring_k(8.0, delta))
	_prev_speed = speed
	squeeze_now = squeeze_of(g, cfg) * mk * clampf(calm, 0.0, 1.0)
	# the base view: the chase or the cockpit
	var view: Transform3D = _cockpit_xf(xf, g, mk, delta) if cockpit else _chase_xf(xf, vel, delta)
	# the gunsight, blended in and out
	gs_blend = move_toward(gs_blend, 1.0 if gunsight else 0.0, delta * c("gunsight_rate", 7.0))
	var gk: float = smoothstep(0.0, 1.0, gs_blend)
	if gk > 0.0:
		var gs: Transform3D = gunsight_xf(xf, eye, feel.get("gun", Vector3.INF), cfg)
		view = Transform3D(view.basis.orthonormalized().slerp(gs.basis, gk).orthonormalized(), view.origin.lerp(gs.origin, gk))
	# the shake (degrees, small rotations off two sums of sines)
	shake_now = shake_deg(speed, buffet, cloud, agl, cfg) * shake_k(vals) * (1.0 - 0.5 * gk) * clampf(calm, 0.0, 1.0)
	if shake_now > 0.0001:
		var hz: float = c("shake_hz", 9.0)
		var a: float = deg_to_rad(shake_now)
		var yaw_s: float = a * (0.6 * sin(_t * hz * TAU * 0.71) + 0.4 * sin(_t * hz * TAU * 1.37 + 1.3))
		var pit_s: float = a * (0.6 * sin(_t * hz * TAU * 0.93 + 0.4) + 0.4 * sin(_t * hz * TAU * 1.61 + 2.1))
		view.basis = view.basis * Basis(Vector3.UP, yaw_s) * Basis(Vector3.RIGHT, pit_s)
	# never under the ground (the chase in a pull-up near the deck; the gunsight on the take-off roll)
	if not cockpit and ground_fn.is_valid():
		var gy: float = float(ground_fn.call(view.origin))
		if view.origin.y < gy + c("ground_clear_m", 1.2):
			view.origin.y = gy + c("ground_clear_m", 1.2)
	global_transform = view
	# the FOV: the player's, wider with speed and near the deck, narrower in a hard pull, zoomed in the gunsight
	var want: float = base_fov
	if not reduce:
		var rush: float = clampf(1.0 - agl / maxf(1.0, c("ground_rush_agl", 35.0)), 0.0, 1.0) * clampf((speed - 40.0) / 40.0, 0.0, 1.0)
		want += speed_fov(speed, cfg) + c("ground_rush_fov", 4.0) * rush
	want -= c("squeeze_fov", 5.0) * squeeze_now
	want = lerpf(want, zoom_fov(base_fov, c("gunsight_zoom", 1.8)), gk)
	if _fov < 0.0:
		_fov = want
	_fov = lerpf(_fov, want, spring_k(c("fov_rate", 4.0), delta))
	fov = clampf(_fov, 20.0, 130.0)
	_feel_fx(xf, speed, vel, g, agl, cloud, mk, delta)


func _chase_xf(xf: Transform3D, vel: Vector3, delta: float) -> Transform3D:
	var fwd: Vector3 = -xf.basis.z
	var aimed: bool = aim.length() > 0.5
	var want_dir: Vector3 = aim.normalized() if aimed else fwd
	if look_target.is_finite() and look_target.distance_to(xf.origin) > 1.0:
		want_dir = (look_target - xf.origin).normalized()   # (T-363: look at the target; the aim stays where it is)
	if look != Vector2.ZERO:
		var a: Vector2 = JetInstructor.angles_of(want_dir)
		want_dir = JetInstructor.dir_of(a.x + look.x, clampf(a.y + look.y, -1.45, 1.45))
	if _dir == Vector3.ZERO:
		_dir = want_dir
	var rk: float = spring_k(c("rot_rate", 9.0), delta)
	_dir = _dir.slerp(want_dir, rk).normalized() if _dir.angle_to(want_dir) > 0.0005 else want_dir
	var flat_up: Vector3 = Vector3.UP.lerp(xf.basis.y, c("up_follow", 0.15) if aimed else c("up_follow_direct", 0.35)).normalized()
	if level_horizon:
		flat_up = Vector3.UP   # (T-363 Easy: the horizon stays level in the chase view)
	var back: float = c("chase_back", CHASE_BACK) * (1.0 - c("squeeze_back", 0.18) * squeeze_now)
	var up_m: float = c("chase_up", CHASE_UP) - c("squeeze_down", 0.6) * squeeze_now
	var want_off: Vector3 = -_dir * back + flat_up * up_m
	if not _off.is_finite():
		_off = want_off
	_off = _off.lerp(want_off, spring_k(c("pos_rate", 7.0), delta))
	_up = _up.lerp(flat_up, rk).normalized()
	var pos: Vector3 = xf.origin + _off - vel * c("speed_lag_s", 0.025)
	var up: Vector3 = _up if absf(_dir.dot(_up)) < 0.995 else Vector3.BACK
	return Transform3D(Basis.looking_at(_dir, up), pos)


func _cockpit_xf(xf: Transform3D, g: float, mk: float, delta: float) -> Transform3D:
	var drop: float = clampf((g - 1.0) * c("head_drop_per_g", 0.025), -c("head_drop_max", 0.14) * 0.5, c("head_drop_max", 0.14))
	var push: float = clampf(_accel * c("head_accel_k", 0.006), -c("head_accel_max", 0.08), c("head_accel_max", 0.08))
	var want: Vector3 = Vector3(0.0, -drop, push) * mk
	_head = _head.lerp(want, spring_k(c("head_rate", 6.0), delta))
	var cb: Basis = xf.basis
	if look_target.is_finite() and look_target.distance_to(xf * eye) > 1.0:
		var ld: Vector3 = (look_target - xf * eye).normalized()
		cb = Basis.looking_at(ld, xf.basis.y if absf(ld.dot(xf.basis.y)) < 0.98 else Vector3.UP)   # (T-363: the head turns to the target)
	elif look != Vector2.ZERO:
		cb = cb * Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
	return Transform3D(cb, xf * eye + xf.basis * _head)


# ================================================================== streaks, the cloud veil

func _build_streaks() -> void:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "Streaks"
	p.local_coords = false
	p.amount = int(c("streak_count", 80.0))
	p.lifetime = c("streak_life_s", 0.7)
	p.preprocess = 0.0
	p.emitting = false
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3(-80, -60, -120), Vector3(160, 120, 240))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(c("streak_box_w", 22.0), c("streak_box_h", 12.0), c("streak_box_d", 30.0))
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 2.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3.ZERO
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.25, Color(1, 1, 1, 1.0))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(c("streak_w", 0.035), c("streak_len", 3.2))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.9, 0.93, 1.0, c("streak_alpha", 0.22))
	m.disable_receive_shadows = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.draw_pass_1 = q
	p.top_level = true
	add_child(p)
	_streaks = p


func _build_veil() -> void:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(4.0, 4.0)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.disable_fog = true
	m.albedo_color = Color(0.82, 0.84, 0.88, 0.0)
	m.render_priority = 10
	q.material = m
	_veil = MeshInstance3D.new()
	_veil.name = "CloudVeil"
	_veil.mesh = q
	_veil.position = Vector3(0, 0, -0.3)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.visible = false
	add_child(_veil)


## How much wind to show: past streaks_from_mps, in a pull past streaks_g, near the deck.
static func streak_share(speed: float, g: float, agl: float, cc: Dictionary) -> float:
	var sv: float = clampf((speed - float(cc.get("streaks_from_mps", 95.0))) / maxf(1.0, float(cc.get("streaks_full_mps", 160.0)) - float(cc.get("streaks_from_mps", 95.0))), 0.0, 1.0)
	var gv: float = clampf((absf(g) - float(cc.get("streaks_g", 4.0))) / 2.5, 0.0, 1.0) * clampf(speed / 80.0, 0.0, 1.0)
	var lv: float = clampf(1.0 - agl / maxf(1.0, float(cc.get("ground_rush_agl", 35.0))), 0.0, 1.0) * clampf((speed - 40.0) / 50.0, 0.0, 1.0)
	return maxf(sv, maxf(gv, lv))


func _feel_fx(xf: Transform3D, speed: float, vel: Vector3, g: float, agl: float, cloud: float, mk: float, _delta: float) -> void:
	if _streaks != null:
		var share: float = streak_share(speed, g, agl, cfg) * mk
		if GLSettings != null and str(GLSettings.values.get("vfx_quality", "high")) == "low":
			share *= 0.5
		var on: bool = share > 0.02 and speed > 20.0
		if _streaks.emitting != on:
			_streaks.emitting = on
		if on:
			_streaks.amount_ratio = clampf(share, 0.05, 1.0)
			var vd: Vector3 = vel.normalized() if vel.length() > 1.0 else -xf.basis.z
			var centre: Vector3 = global_position + vd * c("streak_ahead_m", 45.0)
			if agl < c("ground_rush_agl", 35.0):
				centre += Vector3.DOWN * minf(agl * 0.5, 8.0)
			var up: Vector3 = Vector3.UP if absf(vd.y) < 0.98 else Vector3.RIGHT
			_streaks.global_transform = Transform3D(Basis.looking_at(vd, up), centre)
	if _veil != null:
		var a: float = clampf(cloud, 0.0, 1.0) * c("cloud_veil", 0.55)
		_veil.visible = a > 0.01
		if _veil.visible:
			((_veil.mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a = a


# ================================================================== the clouds (§4's hook)

static var _cloud_checked: bool = false
static var _cloud_script: Script = null


## How deep in a cloud `pos` is, 0..1: §4's FlightSky.cloud_at(pos) (static) when the class has it, else a node in group
## flight_clouds with cloud_at(pos), else 0 (no clouds yet).
static func cloud_at(tree: SceneTree, pos: Vector3) -> float:
	if tree != null and FlightView.of(tree) != null:
		return clampf(FlightView.cloud_at(tree, pos), 0.0, 1.0)   # (T-334's cloud deck, wired by the lead)
	if not _cloud_checked:
		_cloud_checked = true
		for cl: Dictionary in ProjectSettings.get_global_class_list():
			if str(cl.get("class", "")) == "FlightSky":
				var sc: Script = load(str(cl.get("path", ""))) as Script
				if sc != null:
					for m: Dictionary in sc.get_script_method_list():
						if str(m.get("name", "")) == "cloud_at":
							_cloud_script = sc
	if _cloud_script != null:
		return clampf(float(_cloud_script.call(&"cloud_at", pos)), 0.0, 1.0)
	if tree != null:
		var n: Node = tree.get_first_node_in_group(&"flight_clouds")
		if n != null and n.has_method(&"cloud_at"):
			return clampf(float(n.call(&"cloud_at", pos)), 0.0, 1.0)
	return 0.0
