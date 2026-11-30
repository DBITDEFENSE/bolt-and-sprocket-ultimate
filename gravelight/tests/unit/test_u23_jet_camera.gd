extends GutTest
## T-333 (UPDATE 23 §3): the jet's camera (JetCamera): it follows, its lag is frame-rate independent, the gunsight
## view (along the gun line, zoomed, the bomb point in frame in a dive), the FOV with speed, the G squeeze, and Reduce
## Motion / Camera Sway. A SubViewport of its own.

var _vp: SubViewport
var _cam: JetCamera
var _saved: Dictionary = {}


func before_each() -> void:
	for k: String in ["reduce_motion", "camera_sway", "screen_shake"]:
		_saved[k] = GLSettings.values.get(k)
	GLSettings.values["reduce_motion"] = false
	GLSettings.values["camera_sway"] = "full"
	GLSettings.values["screen_shake"] = 1.0
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(64, 36)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_cam = _new_cam()


func after_each() -> void:
	for k: String in _saved.keys():
		GLSettings.values[k] = _saved[k]


func _new_cam() -> JetCamera:
	var c: JetCamera = JetCamera.new()
	c.eye = Vector3(0.0, 2.47, -1.2)
	_vp.add_child(c)
	c.base_fov = 75.0
	return c


## Flies `cam` after a jet going along `fwd` at `speed` for `seconds` at `fps`, turning at `turn` rad/s; the jet's
## final transform.
func _fly(cam: JetCamera, seconds: float, fps: float, speed: float = 85.0, turn: float = 0.0, g: float = 1.0) -> Transform3D:
	var dt: float = 1.0 / fps
	var n: int = int(round(seconds * fps))
	var xf: Transform3D = Transform3D()
	for i: int in n:
		# the jet's path in closed form (a steady turn), so every frame rate flies the same one
		var t: float = float(i + 1) * dt
		var head: float = turn * t
		var fwd: Vector3 = Vector3(-sin(head), 0.0, -cos(head))
		var pos: Vector3 = Vector3(0, 200, 0) + (Vector3(cos(head) - 1.0, 0.0, -sin(head)) * speed / turn if absf(turn) > 0.0001 else fwd * speed * t)
		xf = Transform3D(Basis.looking_at(fwd, Vector3.UP), pos)
		cam.feel = {"g": g, "vel": fwd * speed, "agl": 200.0, "gun": xf * Vector3(0, 1.4, -300.0)}
		cam.aim = fwd
		cam.follow(xf, speed, dt)
	return xf


func test_follows_behind_and_above() -> void:
	var xf: Transform3D = _fly(_cam, 3.0, 60.0)
	var local: Vector3 = xf.affine_inverse() * _cam.global_position
	var cc: Dictionary = GLData.table("jet")["camera"]
	assert_almost_eq(local.z, float(cc["chase_back"]) + 85.0 * float(cc["speed_lag_s"]), 1.0, "behind the jet (%.1f m)" % local.z)
	assert_almost_eq(local.y, float(cc["chase_up"]), 0.8, "above it (%.1f m)" % local.y)
	assert_lt(absf(local.x), 0.3, "on its line")
	assert_lt((-_cam.global_basis.z).angle_to(-xf.basis.z), deg_to_rad(1.0), "looking along the aim")
	assert_true(_cam.is_in_group(&"flight_camera"), "group flight_camera (T-334)")
	assert_eq(_cam.cull_mask & WeaponHolder.VM_LAYER, 0, "no viewmodel")
	assert_gte(_cam.far, 6000.0, "far enough for the whole flight space")


func test_the_jet_drifts_in_the_frame_in_a_turn() -> void:
	# the camera looks along the aim; the aim leads the turn, the nose lags: the jet sits off the frame's middle
	var head: float = 0.0
	var pos: Vector3 = Vector3(0, 200, 0)
	var xf: Transform3D
	for i: int in 120:
		head += 0.5 / 60.0
		var fwd: Vector3 = Vector3(-sin(head), 0.0, -cos(head))
		pos += fwd * 85.0 / 60.0
		xf = Transform3D(Basis.looking_at(fwd, Vector3.UP), pos)
		_cam.aim = fwd.rotated(Vector3.UP, 0.25)   # the pilot's aim, out ahead of the nose in the turn
		_cam.feel = {"g": 3.0, "vel": fwd * 85.0, "agl": 200.0}
		_cam.follow(xf, 85.0, 1.0 / 60.0)
	var to_jet: Vector3 = (xf.origin - _cam.global_position).normalized()
	var ang: float = rad_to_deg((-_cam.global_basis.z).angle_to(to_jet))
	assert_gt(ang, 2.0, "the jet drifts off the middle while it comes round to the aim (%.1f deg)" % ang)


func test_lag_is_frame_rate_independent() -> void:
	var slow: JetCamera = _new_cam()
	var fast: JetCamera = _new_cam()
	var xf_s: Transform3D = _fly(slow, 2.0, 30.0, 110.0, 0.6, 4.0)
	var xf_f: Transform3D = _fly(fast, 2.0, 240.0, 110.0, 0.6, 4.0)
	assert_lt(xf_s.origin.distance_to(xf_f.origin), 0.01, "the same jet path")
	var d: float = slow.global_position.distance_to(fast.global_position)
	assert_lt(d, 0.5, "30 Hz and 240 Hz end with the camera in the same place (%.3f m apart)" % d)
	var a: float = rad_to_deg((-slow.global_basis.z).angle_to(-fast.global_basis.z))
	assert_lt(a, 0.6, "and looking the same way (%.2f deg)" % a)
	assert_almost_eq(slow.fov, fast.fov, 0.3, "with the same FOV")
	slow.queue_free()
	fast.queue_free()


func test_fov_widens_with_speed_and_squeezes_in_a_pull() -> void:
	var cc: Dictionary = GLData.table("jet")["camera"]
	assert_eq(JetCamera.speed_fov(32.0, cc), 0.0, "at the stall: the player's FOV")
	assert_gt(JetCamera.speed_fov(85.0, cc), 0.0)
	assert_gt(JetCamera.speed_fov(120.0, cc), JetCamera.speed_fov(85.0, cc), "wider at top speed")
	assert_gt(JetCamera.speed_fov(165.0, cc), JetCamera.speed_fov(120.0, cc), "widest in the dive")
	_fly(_cam, 3.0, 60.0, 165.0)
	var wide: float = _cam.fov
	assert_almost_eq(wide, 75.0 + JetCamera.speed_fov(165.0, cc), 0.6, "settles on the curve (%.1f)" % wide)
	var c2: JetCamera = _new_cam()
	_fly(c2, 3.0, 60.0, 165.0, 0.0, 7.0)
	assert_lt(c2.fov, wide - 2.0, "a 7 G pull squeezes the frame (%.1f vs %.1f)" % [c2.fov, wide])
	assert_gt(c2.squeeze_now, 0.9)
	c2.queue_free()


func test_shake_builds_with_speed_and_buffet() -> void:
	var cc: Dictionary = GLData.table("jet")["camera"]
	assert_eq(JetCamera.shake_deg(60.0, 0.0, 0.0, 300.0, cc), 0.0, "slow and clean: still")
	assert_gt(JetCamera.shake_deg(160.0, 0.0, 0.0, 300.0, cc), JetCamera.shake_deg(110.0, 0.0, 0.0, 300.0, cc), "builds with speed")
	assert_gt(JetCamera.shake_deg(60.0, 1.0, 0.0, 300.0, cc), JetCamera.shake_deg(160.0, 0.0, 0.0, 300.0, cc), "the buffet shakes harder")


func test_the_gunsight_view() -> void:
	var cc: Dictionary = GLData.table("jet")["camera"]
	_fly(_cam, 1.0, 60.0)
	_cam.gunsight = true
	var xf: Transform3D = _fly(_cam, 1.0, 60.0)
	assert_eq(_cam.gs_blend, 1.0, "held: in the gunsight")
	var off: Array = cc["gunsight_at"]
	var at: Vector3 = xf * (_cam.eye + Vector3(float(off[0]), float(off[1]), float(off[2])))
	assert_lt(_cam.global_position.distance_to(at), 0.05, "from just above the canopy bow")
	var gun: Vector3 = xf * Vector3(0, 1.4, -300.0)
	var tilt: float = rad_to_deg((-_cam.global_basis.z).angle_to(gun - at))
	assert_almost_eq(tilt, float(cc["gunsight_tilt_deg"]), 0.3, "along the gun line, tilted down a touch")
	assert_almost_eq(_cam.fov, JetCamera.zoom_fov(75.0, float(cc["gunsight_zoom"])), 1.0, "zoomed (%.1f)" % _cam.fov)
	assert_lt(_cam.fov, 50.0)
	_cam.gunsight = false
	_fly(_cam, 1.0, 60.0)
	assert_eq(_cam.gs_blend, 0.0, "let go: back to the chase")
	# the bomb sight from it: in a 30 degree dive from 150 m the point a bomb would land on is in the frame
	var fwd: Vector3 = Vector3(0, -sin(deg_to_rad(30.0)), -cos(deg_to_rad(30.0)))
	var jxf: Transform3D = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(0, 150, 0))
	var vel: Vector3 = fwd * 110.0
	var bp: Vector3 = JetRules.bomb_impact(jxf * Vector3(0, 0.6, 0.2), vel, 0.0, 9.8, 0.02)[0]
	var gxf: Transform3D = JetCamera.gunsight_xf(jxf, _cam.eye, JetGunnery.converge_point(jxf, vel, GLData.table("jet")["cannon"], 9.8), cc)
	var gs_fov: float = JetCamera.zoom_fov(75.0, float(cc["gunsight_zoom"]))
	var off_v: float = rad_to_deg((-gxf.basis.z).angle_to(bp - gxf.origin))
	assert_lt(off_v, gs_fov * 0.5, "the bomb point is %.1f deg off the gunsight's middle, inside its %.1f deg view" % [off_v, gs_fov])


func test_cockpit_head_drops_with_g_and_comes_back() -> void:
	_cam.cockpit = true
	var xf: Transform3D = _fly(_cam, 1.5, 60.0, 100.0, 0.0, 6.0)
	var head: Vector3 = xf.affine_inverse() * _cam.global_position - _cam.eye
	assert_lt(head.y, -0.05, "6 G: the head drops (%.3f m)" % head.y)
	xf = _fly(_cam, 2.0, 60.0, 100.0, 0.0, 1.0)
	head = xf.affine_inverse() * _cam.global_position - _cam.eye
	assert_lt(absf(head.y), 0.01, "1 G again: back")


func test_reduce_motion_and_camera_sway() -> void:
	var cc: Dictionary = GLData.table("jet")["camera"]
	GLSettings.values["reduce_motion"] = true
	assert_eq(JetCamera.sway_k(GLSettings.values), 0.0)
	_fly(_cam, 2.0, 60.0, 160.0, 0.0, 6.5)
	_cam.feel["buffet"] = 1.0
	_cam.follow(Transform3D(Basis.IDENTITY, Vector3(0, 200, 0)), 160.0, 1.0 / 60.0)
	assert_eq(_cam.shake_now, 0.0, "Reduce Motion: no shake")
	assert_eq(_cam.squeeze_now, 0.0, "no squeeze")
	_fly(_cam, 3.0, 60.0, 160.0)
	assert_almost_eq(_cam.fov, 75.0, 0.3, "and no speed FOV (%.1f)" % _cam.fov)
	GLSettings.values["reduce_motion"] = false
	GLSettings.values["camera_sway"] = "off"
	assert_eq(JetCamera.shake_k(GLSettings.values), 0.0, "Camera Sway off: no shake")
	GLSettings.values["camera_sway"] = "reduced"
	assert_almost_eq(JetCamera.shake_k(GLSettings.values), 0.5, 0.001, "reduced: half")
	GLSettings.values["camera_sway"] = "full"
	GLSettings.values["screen_shake"] = 0.0
	assert_eq(JetCamera.shake_k(GLSettings.values), 0.0, "Screen Shake 0: no shake")
	GLSettings.values["screen_shake"] = 1.0
	var c3: JetCamera = _new_cam()
	c3.feel = {"g": 1.0, "buffet": 1.0, "agl": 300.0}
	c3.follow(Transform3D(Basis.IDENTITY, Vector3(0, 200, 0)), 160.0, 1.0 / 60.0)
	assert_gt(c3.shake_now, 0.5, "the settings on: the buffet shakes it (%.2f deg)" % c3.shake_now)
	assert_lt(c3.shake_now, float(cc["shake_speed_deg"]) + float(cc["shake_buffet_deg"]) + 0.01, "lightly")
	c3.queue_free()


func test_no_cloud_without_the_sky() -> void:
	assert_eq(JetCamera.cloud_at(get_tree(), Vector3(0, 300, 0)), 0.0, "no cloud hook: clear air")
