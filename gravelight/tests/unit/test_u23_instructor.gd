extends GutTest
## T-332 (UPDATE 23 §2): the instructor (JetInstructor), the autopilot behind mouse-aim, flown here on the bare
## flight model (FlightModel, no scene): it brings the nose to an aim and levels off, stays inside its G limit and
## under the critical angle of attack whatever it is asked, pushes for an aim a little below the nose instead of
## rolling onto its back, and will not fly into the ground below its floor.

const DT: float = 1.0 / 60.0

var c: FlightModel.Cfg
var ic: Dictionary


func before_each() -> void:
	var t: Dictionary = GLData.table("jet")
	c = JetRules.cfg(t)
	ic = t.get("instructor", {})


func _fly(speed: float, alt: float = 400.0) -> JetRules.State:
	var s: JetRules.State = JetRules.State.new()
	s.pos = Vector3(0.0, alt, 0.0)
	s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	s.on_ground = false
	s.gear_down = false
	s.gear_pos = 0.0
	s.assist = true
	FlightModel.trim_level(s, speed, c)
	s.throttle = 0.6
	var n: float = c.idle_n + (1.0 - c.idle_n) * 0.6
	s.eng_n = [n, n]
	return s


## One tick toward `aim`; `floor_on` with the height over flat ground at y 0.
func _tick(s: JetRules.State, aim: Vector3, floor_on: bool = false) -> Dictionary:
	var r: Dictionary = JetInstructor.fly_to(s, aim, c, ic, {"agl": s.pos.y, "floor": floor_on})
	FlightModel.step_air(s, {"pitch": r["pitch"], "roll": r["roll"], "yaw": r["yaw"], "throttle_set": s.throttle}, DT, c)
	return r


func test_it_brings_the_nose_to_the_aim_and_levels_off() -> void:
	var s: JetRules.State = _fly(85.0)
	var aim: Vector3 = Vector3(1.0, 0.0, 0.0)      # 90 degrees to the right, level
	var arrived: float = -1.0
	var max_bank: float = 0.0
	for i: int in 900:
		_tick(s, aim)
		max_bank = maxf(max_bank, absf(rad_to_deg(JetRules.bank_angle(s.basis))))
		if arrived < 0.0 and rad_to_deg(s.fwd().angle_to(aim)) < 3.0:
			arrived = float(i) * DT
	gut.p("[ins] 90 degrees right at 85 m/s: on the aim after %.1f s, %.0f deg of bank at most; then %.1f deg off, %.1f deg of bank, %+.0f m" % [arrived, max_bank, rad_to_deg(s.fwd().angle_to(aim)), rad_to_deg(JetRules.bank_angle(s.basis)), s.pos.y - 400.0])
	assert_between(arrived, 1.0, 9.0, "it comes round to the aim in a few seconds")
	assert_gt(max_bank, 40.0, "by banking and pulling")
	assert_lt(rad_to_deg(s.fwd().angle_to(aim)), 2.5, "it stays on the aim")
	assert_lt(absf(rad_to_deg(JetRules.bank_angle(s.basis))), 6.0, "the wings come level by themselves")
	assert_almost_eq(s.pos.y, 400.0, 60.0, "a level aim is flown level")
	assert_lt(absf(s.slip), 3.0, "no skid left over")


func test_it_points_the_nose_within_a_fraction_of_a_degree() -> void:
	# gunnery: a small offset up and to the side is closed quickly and held
	var s: JetRules.State = _fly(85.0)
	var aim: Vector3 = (Vector3.FORWARD + Vector3(0.05, 0.06, 0.0)).normalized()
	var on_at: float = -1.0
	for i: int in 360:
		_tick(s, aim)
		if on_at < 0.0 and rad_to_deg(s.fwd().angle_to(aim)) < 0.5:
			on_at = float(i) * DT
	gut.p("[ins] an aim 4.5 degrees off: within half a degree after %.1f s, %.2f deg at the end" % [on_at, rad_to_deg(s.fwd().angle_to(aim))])
	assert_between(on_at, 0.1, 4.0, "a small offset is closed in a few seconds")
	assert_lt(rad_to_deg(s.fwd().angle_to(aim)), 0.8, "and held")


func test_it_never_passes_its_g_limit_or_the_critical_angle() -> void:
	seed(2301)
	var g_max: float = float(ic.get("g_max", 6.0))
	var top_g: float = 0.0
	var top_a: float = 0.0
	var worst_stall: float = 0.0
	for v: float in [45.0, 70.0, 90.0, 115.0]:
		var s: JetRules.State = _fly(v, 2000.0)
		s.throttle = 1.0
		var aim: Vector3 = Vector3.FORWARD
		for i: int in 1800:
			if i % 90 == 0:
				# a new aim anywhere: the mouse thrown about
				aim = JetInstructor.dir_of(randf_range(-PI, PI), randf_range(-0.9, 0.9))
			_tick(s, aim)
			top_g = maxf(top_g, s.g_load)
			top_a = maxf(top_a, s.aoa)
			worst_stall = maxf(worst_stall, s.stall)
			if s.pos.y < 500.0:
				s.pos.y = 2000.0
	gut.p("[ins] the aim thrown about for 2 minutes at four speeds: %.1f G at most (limit %.1f), %.1f deg at most (critical %.1f), stall %.2f" % [top_g, g_max, top_a, c.alpha_crit, worst_stall])
	assert_lt(top_g, g_max + 0.6, "never more than its G limit")
	assert_lt(top_a, c.alpha_crit - float(ic.get("alpha_margin_deg", 2.0)) + 1.5, "never up to the critical angle")
	assert_lt(worst_stall, 0.25, "never stalled")


func test_a_little_below_the_nose_it_pushes_and_far_below_it_rolls_over() -> void:
	var s: JetRules.State = _fly(85.0, 1500.0)
	var aim: Vector3 = (Vector3.FORWARD + Vector3.DOWN * tan(deg_to_rad(8.0))).normalized()
	var max_bank: float = 0.0
	var min_g: float = 9.0
	for i: int in 180:
		_tick(s, aim)
		max_bank = maxf(max_bank, absf(rad_to_deg(JetRules.bank_angle(s.basis))))
		min_g = minf(min_g, s.g_load)
	assert_lt(max_bank, 25.0, "8 degrees below the nose: it pushes over, wings level (%.0f deg of bank)" % max_bank)
	assert_lt(min_g, 0.8, "... unloading (%.1f G)" % min_g)
	assert_gt(min_g, float(ic.get("g_min", -1.0)) - 0.4, "... never under its negative limit")
	assert_lt(rad_to_deg(s.fwd().angle_to(aim)), 3.0, "and gets there")
	# far below: over on its back and pulled through
	var d: JetRules.State = _fly(85.0, 1500.0)
	var down: Vector3 = (Vector3.FORWARD * 0.3 + Vector3.DOWN).normalized()
	var rolled: float = 0.0
	for i: int in 240:
		_tick(d, down)
		rolled = maxf(rolled, absf(rad_to_deg(JetRules.bank_angle(d.basis))))
	assert_gt(rolled, 90.0, "an aim far below: it rolls over to pull (%.0f deg)" % rolled)
	assert_lt(rad_to_deg(d.fwd().angle_to(down)), 12.0, "and comes down onto it")


func test_the_floor_will_not_fly_into_the_ground() -> void:
	var floor_m: float = float(ic.get("floor_m", 25.0))
	for v: float in [60.0, 90.0, 120.0]:
		for deg: float in [15.0, 40.0, 75.0]:
			var s: JetRules.State = _fly(v, 260.0)
			var aim: Vector3 = (Vector3.FORWARD + Vector3.DOWN * tan(deg_to_rad(deg))).normalized()
			var lowest: float = INF
			var lifted: bool = false
			for i: int in 900:
				var r: Dictionary = _tick(s, aim, true)
				lifted = lifted or bool(r["floor"])
				lowest = minf(lowest, s.pos.y)
			assert_true(lifted, "%.0f m/s, %.0f deg down: the floor lifted the aim" % [v, deg])
			assert_gt(lowest, floor_m - 12.0, "%.0f m/s, %.0f deg down: no lower than about the floor (%.0f m)" % [v, deg, lowest])
	# banked over hard and aimed down: it still has to roll level first
	var b: JetRules.State = _fly(100.0, 200.0)
	b.basis = b.basis.rotated(-b.basis.z, deg_to_rad(110.0))
	var low: float = INF
	for i: int in 600:
		_tick(b, (Vector3.RIGHT + Vector3.DOWN).normalized(), true)
		low = minf(low, b.pos.y)
	assert_gt(low, 5.0, "from 110 degrees of bank at 200 m, aimed 45 degrees down: it does not hit (%.0f m)" % low)
	# without the floor the same aim goes in
	var n: JetRules.State = _fly(90.0, 260.0)
	var aim2: Vector3 = (Vector3.FORWARD + Vector3.DOWN * tan(deg_to_rad(40.0))).normalized()
	var hit: bool = false
	for i: int in 900:
		_tick(n, aim2, false)
		if n.pos.y <= 0.0:
			hit = true
			break
	assert_true(hit, "with the floor off (the gear down, a landing) it goes where it is aimed")


func test_the_stability_assist_levels_only_a_small_bank() -> void:
	var s: JetRules.State = _fly(80.0)
	s.basis = s.basis.rotated(-s.basis.z, deg_to_rad(10.0))
	assert_lt(JetInstructor.level_assist(s, 0.0, ic), 0.0, "10 degrees right wing down, the stick let go: a little left roll")
	assert_eq(JetInstructor.level_assist(s, 0.4, ic), 0.0, "with a hand on the roll it keeps out")
	s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP).rotated(Vector3.FORWARD, deg_to_rad(45.0))
	assert_eq(JetInstructor.level_assist(s, 0.0, ic), 0.0, "a steep bank is the pilot's")
	s.on_ground = true
	assert_eq(JetInstructor.level_assist(s, 0.0, ic), 0.0, "nothing on the ground")


func test_aim_angles_round_trip() -> void:
	for yaw: float in [-2.5, -0.4, 0.0, 1.1, 3.0]:
		for pitch: float in [-1.2, -0.2, 0.0, 0.7]:
			var a: Vector2 = JetInstructor.angles_of(JetInstructor.dir_of(yaw, pitch))
			assert_almost_eq(wrapf(a.x - yaw, -PI, PI), 0.0, 0.001)
			assert_almost_eq(a.y, pitch, 0.001)
	assert_almost_eq(JetInstructor.dir_of(0.0, 0.0).z, -1.0, 0.001, "yaw 0, pitch 0 is north (-z)")
	assert_lt(JetInstructor.dir_of(0.5, 0.0).x, 0.0, "a positive yaw turns left (west)")
	assert_gt(JetInstructor.dir_of(0.0, 0.5).y, 0.0, "a positive pitch is up")
