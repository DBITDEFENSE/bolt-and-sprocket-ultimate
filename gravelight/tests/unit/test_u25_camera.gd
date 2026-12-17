extends GutTest
## UPDATE 25 section 3 (T-352): the camera at 30, 60 and 144 frames a second (the landing dip's peak and settle
## time, the camera punch's peak, the aim recoil's return after a full magazine), Heavy's springy dip and its
## recoil that returns to the aim point with the player's own mouse moves kept, Reduce camera motion, the two
## frame-rate fixes (the hit roll, the FOV punch), the layer switches, and the camera numbers lifted to data at
## their old values. Render-rate independence over the 60 Hz tick is tight: the springs step on TickSpring's grid,
## the eases are exact.

const FPS: Array = [30.0, 60.0, 144.0]

var _host: Node3D
var _p: Player
var _saved: Dictionary = {}


func before_all() -> void:
	GLSettings.apply_bindings()


func before_each() -> void:
	_saved = {"bob": GLSettings.values.get("head_bob", true), "rcm": GLSettings.values.get("reduce_camera_motion", false), "shake": GLSettings.values.get("screen_shake", 1.0)}
	GameState.gravity_scale = 1.0
	_host = Node3D.new()
	add_child_autofree(_host)
	_p = Player.new()
	_p.bot_driven = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_each() -> void:
	GLSettings.values["head_bob"] = _saved["bob"]
	GLSettings.values["reduce_camera_motion"] = _saved["rcm"]
	GLSettings.values["screen_shake"] = _saved["shake"]
	GLFeel.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _zero_springs() -> void:
	for k: String in ["_land_dip", "_land_dip_v", "_land_acc", "_land_show"]:
		_p.set(k, 0.0)
	for k: String in ["_rk", "_rk_v", "_rk_show"]:
		_p.set(k, Vector2.ZERO)
	_p.set("_rk_acc", 0.0)
	_p.set("_rc_pool", Vector2.ZERO)
	_p.set("_rc_since", 99.0)
	_p.set("_punch_roll", 0.0)
	_p.set("_fov_punch", 0.0)


## The landing dip after a `fall` m/s landing drawn every 1 / fps s: [deepest m, overshoot above 0 m, settle s
## (the last time it is more than 5 % of the peak away from rest)].
func _dip(fall: float, fps: float) -> Array:
	_zero_springs()
	_p.land_dip(fall)
	var deep: float = 0.0
	var over: float = 0.0
	var settle: float = 0.0
	var t: float = 0.0
	var shows: Array = []
	for i: int in int(1.5 * fps):
		_p.call("_update_camera", 1.0 / fps)
		t += 1.0 / fps
		var s: float = float(_p.get("_land_show"))
		deep = maxf(deep, -s)
		over = maxf(over, s)
		shows.append([t, s])
	for row: Array in shows:
		if absf(float(row[1])) > deep * 0.05:
			settle = float(row[0])
	return [deep, over, settle]


func _dip_rates(preset: String) -> Dictionary:
	var out: Dictionary = {}
	for fps: float in FPS:
		out[fps] = _dip(7.0, fps)
	gut.p("[camera] %s landing dip (deep m, overshoot m, settle s) at 30 / 60 / 144: %s" % [preset, str(out)])
	var ref: Array = out[60.0]
	assert_gt(float(ref[0]), 0.01, preset + ": a 7 m/s landing dips the head")
	for fps: float in [30.0, 144.0]:
		var r: Array = out[fps]
		assert_between(float(r[0]) / float(ref[0]), 0.96, 1.0001, "%s: the dip's depth at %.0f FPS is the 60 FPS depth" % [preset, fps])
		assert_almost_eq(float(r[2]), float(ref[2]), 1.0 / 30.0 + 0.001, "%s: it settles when it does at 60 FPS (within a 30 FPS frame)" % preset)
	return out


func test_the_landing_dip_is_the_same_at_every_frame_rate_and_springy_in_heavy() -> void:
	var c: Dictionary = _dip_rates("classic")
	assert_lt(float((c[60.0] as Array)[1]), 0.0005, "Classic: critically damped (no bounce)")
	assert_true(GLFeel.apply_preset("heavy"))
	var h: Dictionary = _dip_rates("heavy")
	assert_gt(float((h[60.0] as Array)[1]), float((h[60.0] as Array)[0]) * 0.05, "Heavy: springy, it bounces back past rest")
	assert_gt(float((h[60.0] as Array)[0]), float((c[60.0] as Array)[0]), "Heavy: a bigger dip")
	# bigger with the fall speed
	var small: Array = _dip(4.0, 60.0)
	var big: Array = _dip(10.0, 60.0)
	assert_gt(float(big[0]), float(small[0]) * 1.5, "a harder landing dips further")


## The camera punch's shown peak (deg) with the camera drawn every 1 / fps s.
func _kick_peak(recover: float, fps: float) -> float:
	_zero_springs()
	_p.kick_camera(3.0, 0.0, 0.0, recover, 0.0, 0.0)
	var peak: float = 0.0
	for i: int in int(1.0 * fps):
		_p.call("_update_camera", 1.0 / fps)
		peak = maxf(peak, rad_to_deg((_p.get("_rk_show") as Vector2).x))
	return peak


func test_the_camera_punch_peaks_the_same_at_every_frame_rate() -> void:
	for recover: float in [10.0, 22.0]:
		var k60: float = _kick_peak(recover, 60.0)
		assert_gt(k60, 0.5)
		for fps: float in [30.0, 144.0]:
			assert_between(_kick_peak(recover, fps) / k60, 0.95, 1.0001, "recover %.0f: the punch at %.0f FPS is the 60 FPS punch" % [recover, fps])


## A full magazine of the class's aim recoil (shots every `gap` s), the camera drawn at `fps`, then `rest` s with
## no shot; `look` (rad, + = up) is the player's own mouse move spread over the burst. Returns the pitch and yaw
## (rad) left away from where the burst started.
func _burst(cls: String, shots: int, gap: float, fps: float, look: float = 0.0, comp: float = 0.0, rest: float = 3.0) -> Vector2:
	_zero_springs()
	_p.rotation.y = 0.0
	_p.set("_pitch", 0.0)
	var rc: Dictionary = {}
	var classes: Dictionary = (GLData.table("weapons")["recoil"] as Dictionary)["classes"]
	rc.merge(classes["default"] as Dictionary, true)
	rc.merge(classes[cls] as Dictionary, true)
	var dt: float = 1.0 / fps
	var t: float = 0.0
	var next: float = 0.0
	var fired: int = 0
	var looked: float = 0.0
	while fired < shots or t < next + rest:
		if fired < shots and t >= next:
			var i: float = float(fired)
			var v: float = float(rc["v"]) * minf(float(rc.get("v_max_mult", 1.5)), 1.0 + float(rc.get("v_growth", 0.0)) * i)
			var h: float = float(rc.get("h_swing", 0.0)) * sin(i * float(rc.get("h_freq", 0.7)))
			_p.apply_recoil_pattern(v, h, float(rc["keep"]), float(rc["recover"]), float(rc["recover_delay"]))
			if comp > 0.0:
				_p.call("_apply_look", Vector2(0.0, deg_to_rad(v) * comp))   # the player pulls that shot's climb down by hand
			fired += 1
			next += gap
		if fired < shots and look != 0.0:
			var step: float = look * dt / (gap * float(shots))
			_p.call("_apply_look", Vector2(0.0, -step))   # (rel.y < 0 = the mouse moved up)
			looked += step
		_p.call("_update_camera", dt)
		t += dt
	return Vector2(float(_p.get("_pitch")), _p.rotation.y)


func test_heavy_recoil_returns_to_the_aim_point_and_keeps_the_players_own_moves() -> void:
	# Classic keeps part of a burst in the aim by design (T-046); Heavy returns all of it
	var classic_left: Vector2 = _burst("smg", 32, 0.075, 60.0)
	assert_gt(rad_to_deg(classic_left.x), 1.0, "Classic: a magazine leaves the aim higher (keep %.2f)" % float(((GLData.table("weapons")["recoil"] as Dictionary)["classes"] as Dictionary)["smg"]["keep"]))
	assert_true(GLFeel.apply_preset("heavy"))
	for cls: String in ["smg", "lmg", "pistol", "assault"]:
		for fps: float in FPS:
			var left: Vector2 = _burst(cls, 32 if cls != "pistol" else 8, 0.075 if cls != "pistol" else 0.15, fps)
			assert_almost_eq(rad_to_deg(left.x), 0.0, 0.05, "Heavy %s at %.0f FPS: back within 0.05 deg of where the burst started (pitch)" % [cls, fps])
			assert_almost_eq(rad_to_deg(left.y), 0.0, 0.05, "Heavy %s at %.0f FPS: and sideways" % [cls, fps])
	# the player's own moves during the burst stay: looking up 2 deg is kept; pulling down the whole climb by hand
	# ends where it started (the recovery does not pull further), pulling down more keeps the extra
	var up: Vector2 = _burst("smg", 32, 0.075, 60.0, deg_to_rad(2.0))
	assert_almost_eq(rad_to_deg(up.x), 2.0, 0.1, "a 2 deg look up during the burst is kept")
	var comp: Vector2 = _burst("smg", 32, 0.075, 60.0, 0.0, 1.0)
	assert_almost_eq(rad_to_deg(comp.x), 0.0, 0.1, "every shot's climb pulled down by hand: the view ends where it started (nothing pulled further)")
	var half: Vector2 = _burst("smg", 32, 0.075, 60.0, 0.0, 0.5)
	assert_almost_eq(rad_to_deg(half.x), 0.0, 0.1, "half of it pulled down by hand: the recovery returns the other half, not more")
	var over: Vector2 = _burst("smg", 32, 0.075, 60.0, deg_to_rad(-3.0), 1.0)
	assert_almost_eq(rad_to_deg(over.x), -3.0, 0.15, "and 3 deg more pulled down on top: those 3 deg are the player's and are kept")


func test_a_sideways_correction_by_hand_is_not_returned() -> void:
	assert_true(GLFeel.apply_preset("heavy"))
	_zero_springs()
	_p.rotation.y = 0.0
	_p.apply_recoil_pattern(0.0, 2.0, 0.0, 8.0, 0.1)     # 2 deg to the right (rotate_y(-y))
	assert_almost_eq(rad_to_deg(_p.rotation.y), -2.0, 0.001)
	_p.call("_apply_look", Vector2(-deg_to_rad(2.0), 0.0))   # the player turns back 2 deg by hand
	for i: int in 180:
		_p.call("_update_camera", 1.0 / 60.0)
	assert_almost_eq(rad_to_deg(_p.rotation.y), 0.0, 0.01, "the hand's correction paid the pool: no turn past where the player put it")


func test_classic_keeps_the_old_sideways_recovery() -> void:
	assert_true(GLFeel.apply_preset("classic"))
	_zero_springs()
	_p.rotation.y = 0.0
	_p.apply_recoil_pattern(0.0, 2.0, 0.0, 8.0, 0.1)
	_p.call("_apply_look", Vector2(-deg_to_rad(2.0), 0.0))
	for i: int in 180:
		_p.call("_update_camera", 1.0 / 60.0)
	assert_almost_eq(rad_to_deg(_p.rotation.y), 2.0, 0.05, "Classic: the recovery still returns the whole drift (the game as it played before UPDATE 25)")


func test_head_bob_can_be_disabled_independently() -> void:
	GLSettings.values["reduce_camera_motion"] = false
	GLSettings.values["head_bob"] = false
	_zero_springs()
	_p._bob_k = 0.02
	_p._step_dist = 0.5
	_p._update_camera(1.0 / 60.0)
	assert_almost_eq(_p.head.position.x, 0.0, 0.0001)
	assert_almost_eq(_p.head.position.y, _p._eye, 0.0001)
	assert_eq(_p.camera_motion_scale(), 1.0)
	_p.land_dip(9.0)
	for frame: int in 6:
		_p._update_camera(1.0 / 60.0)
	assert_gt(absf(_p.head.position.y - _p._eye), 0.005)


func test_reduce_camera_motion_takes_bob_roll_and_dip_to_zero() -> void:
	assert_eq(_p.camera_motion_scale(), 1.0, "off by default")
	GLSettings.values["reduce_camera_motion"] = true
	assert_eq(_p.camera_motion_scale(), 0.0, "on: 0 (gunfeel.json camera.reduce_motion_scale)")
	_zero_springs()
	_p.set("_bob_k", 0.02)
	_p.set("_step_count", 3)
	_p.set("_step_dist", 0.5)
	_p.set("_roll", 0.0)
	_p.velocity = Vector3(4.0, 0.0, 0.0)          # a strafe
	_p.land_dip(9.0)
	_p.call("_damage_punch", 30.0)
	var eye: float = float(_p.get("_eye"))
	for i: int in 20:
		_p.call("_update_camera", 1.0 / 60.0)
		assert_almost_eq(_p.head.position.y, eye, 0.0001, "no bob, no landing dip")
		assert_almost_eq(_p.camera.rotation.z, 0.0, 0.0001, "no strafe roll, no hit roll")
		assert_almost_eq(_p.head.position.x, 0.0, 0.0001, "no sideways bob")
	GLSettings.values["reduce_camera_motion"] = false
	_p.land_dip(9.0)
	for i: int in 6:
		_p.call("_update_camera", 1.0 / 60.0)
	assert_gt(absf(_p.head.position.y - eye), 0.005, "off: the dip and the bob are back")
	assert_gt(absf(_p.camera.rotation.z), 0.001, "and the roll")


func test_the_layer_switches_mute_their_part() -> void:
	var layers: Dictionary = (GLData.table("gunfeel") as Dictionary)["layers"]
	(layers["cam_dip"] as Dictionary)["on"] = false
	(layers["cam_recoil"] as Dictionary)["on"] = false
	_zero_springs()
	_p.land_dip(9.0)
	_p.kick_camera(3.0, 0.0, 0.0, 12.0, 0.0, 0.0)
	var eye: float = float(_p.get("_eye"))
	_p.set("_bob_k", 0.0)
	for i: int in 10:
		_p.call("_update_camera", 1.0 / 60.0)
	assert_almost_eq(_p.head.position.y, eye, 0.002, "cam_dip off: no landing dip drawn")
	assert_almost_eq(_p.head.rotation.x, float(_p.get("_pitch")), 0.0001, "cam_recoil off: no punch drawn")
	(layers["cam_dip"] as Dictionary)["on"] = true
	(layers["cam_recoil"] as Dictionary)["on"] = true


func test_the_hit_roll_and_the_fov_punch_decay_the_same_at_every_frame_rate() -> void:
	# at 60 FPS decay60 is the old step: move_toward(x, 0, dt x max(floor, |x| x rate))
	var x: float = 0.3
	var old: float = move_toward(x, 0.0, (1.0 / 60.0) * maxf(0.2, absf(x) * 6.0))
	assert_almost_eq(Player.decay60(x, 6.0, 0.2, 1.0 / 60.0), old, 0.0000001, "one 60 FPS step is the old step")
	for start: float in [0.3, 12.0]:
		var rate: float = 6.0 if start < 1.0 else 14.0
		var flo: float = 0.2 if start < 1.0 else 8.0
		var at60: float = start
		for i: int in 18:
			at60 = Player.decay60(at60, rate, flo, 1.0 / 60.0)
		for fps: float in [30.0, 144.0, 240.0]:
			var v: float = start
			for i: int in int(round(0.3 * fps)):
				v = Player.decay60(v, rate, flo, 1.0 / fps)
			assert_almost_eq(v, at60, absf(start) * 0.002 + 0.0001, "after 0.3 s at %.0f FPS: what 60 FPS leaves (start %.1f)" % [fps, start])
	# through the camera: a hit's roll and a FOV punch
	var rolls: Array = []
	for fps: float in FPS:
		_zero_springs()
		_p.set("_punch_roll", 0.05)
		_p.set("_fov_punch", 6.0)
		for i: int in int(round(0.2 * fps)):
			_p.call("_update_camera", 1.0 / fps)
		rolls.append([float(_p.get("_punch_roll")), float(_p.get("_fov_punch"))])
	for i: int in [0, 2]:
		assert_almost_eq(float(rolls[i][0]), float(rolls[1][0]), 0.0005, "the hit roll after 0.2 s matches 60 FPS")
		assert_almost_eq(float(rolls[i][1]), float(rolls[1][1]), 0.02, "the FOV punch after 0.2 s matches 60 FPS")


func test_fov_default_range_and_the_sprint_kick() -> void:
	var fresh: Node = (load("res://gravelight/autoload/settings.gd") as GDScript).new()
	assert_almost_eq(float((fresh.get("values") as Dictionary)["fov"]), 80.0, 0.001, "FOV 80 by default (this PC's own setting may differ)")
	fresh.free()
	var src: String = FileAccess.get_file_as_string("res://gravelight/ui/menu_settings.gd")
	assert_true(src.contains("MenuKit.slider(65, 110"), "the menu's FOV slider runs 65..110")
	var keep: float = GLSettings.get_f("fov")
	for f: float in [65.0, 80.0, 110.0]:
		GLSettings.values["fov"] = f
		_p.set("_fov_base", 0.0)
		for i: int in 120:
			_p.call("_update_camera", 1.0 / 60.0)
		assert_almost_eq(_p.camera.fov, f * _p.weapons.fov_mult(), 0.05, "the camera takes the setting %.0f" % f)
	GLSettings.values["fov"] = keep
	assert_almost_eq(float((GLData.table("movement") as Dictionary)["sprint_fov_deg"]), 6.0, 0.0001, "the sprint kick stays +6 deg")


func test_the_camera_numbers_are_data_at_their_old_values() -> void:
	var c: Dictionary = (GLData.table("gunfeel") as Dictionary)["camera"]
	var want: Dictionary = {"mouse_rad_per_count": 0.0022, "land_dip_w": 14.0, "land_dip_damping": 1.0, "land_dip_impulse": 30.0,
		"recoil_damping": 1.0, "recoil_min_w": 3.0, "recoil_impulse": 2.72, "bob_ease": 8.0, "bob_speed_clamp": 1.3, "bob_shake_floor": 0.4,
		"mantle_dip_m": 0.08, "mantle_pitch": 0.06, "mantle_roll": 0.05, "lean_rate": 5.0, "lean_m": 0.35, "lean_roll": 0.12,
		"punch_roll_rate": 6.0, "punch_roll_floor": 0.2, "fov_punch_rate": 14.0, "fov_punch_floor": 8.0, "shake_decay": 1.8, "shake_hz": 38.0,
		"shake_amp": 0.05, "fov_ease": 12.0, "pitch_limit_deg": 88.0, "add_recoil_keep": 0.35, "damage_punch_w": 10.0}
	for k: String in want.keys():
		assert_almost_eq(float(c[k]), float(want[k]), 0.000001, "gunfeel.camera.%s at its old value" % k)
	var keeps: Dictionary = {}
	assert_true(GLFeel.apply_preset("heavy"))
	var classes: Dictionary = (GLData.table("weapons")["recoil"] as Dictionary)["classes"]
	for cls: String in classes.keys():
		if cls.begins_with("_"):
			continue
		keeps[cls] = float((classes[cls] as Dictionary).get("keep", 0.0))
		assert_eq(float((classes[cls] as Dictionary).get("keep", 0.0)), 0.0, "Heavy: recoil.classes.%s.keep 0" % cls)
	for w: String in ((GLData.table("weapons")["recoil"] as Dictionary)["weapons"] as Dictionary).keys():
		var row: Dictionary = ((GLData.table("weapons")["recoil"] as Dictionary)["weapons"] as Dictionary)[w]
		if row.has("keep"):
			assert_eq(float(row["keep"]), 0.0, "Heavy: recoil.weapons.%s.keep 0" % w)
