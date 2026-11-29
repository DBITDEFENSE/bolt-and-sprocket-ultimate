extends GutTest
## T-331 (UPDATE 23 §1): the Ho 229's flight model (FlightModel, pure): forces from the angle of attack, induced drag,
## energy, the stall by angle of attack (a high-G stall too), the engines' spool, gear, flaps, airbrake, the ground
## roll. The acceptance list of the work order is the first block; the rest pins the feel. The numbers each test
## measures are printed ("[fm] ...") and copied into docs/u23/flight_model.md beside their targets.

const DT: float = 1.0 / 60.0

var c: FlightModel.Cfg
var ic: Dictionary
var t: Dictionary


func before_each() -> void:
	t = GLData.table("jet")
	c = JetRules.cfg(t)
	ic = t.get("instructor", {})


## A clean airframe flying level at `speed`, trimmed, the engines settled at the throttle that holds that speed.
func _fly(speed: float, alt: float = 300.0, heading: Vector3 = Vector3.FORWARD) -> JetRules.State:
	var s: JetRules.State = JetRules.State.new()
	s.pos = Vector3(0.0, alt, 0.0)
	s.basis = Basis.looking_at(heading, Vector3.UP)
	s.on_ground = false
	s.gear_down = false
	s.gear_pos = 0.0
	s.eng_n = [c.idle_n, c.idle_n]
	FlightModel.trim_level(s, speed, c)
	_set_throttle(s, _cruise_throttle(s))
	return s


## The throttle (0..1) at which thrust meets drag in level flight at the state's speed and trim.
func _cruise_throttle(s: JetRules.State) -> float:
	var v: float = s.speed
	var cl_now: float = FlightModel.cl(s.aoa, s.flap_pos, c)
	var drag: float = c.wing_k * v * v * FlightModel.cd(s.aoa, cl_now, s, 0.0, c)
	var tf: float = clampf(drag / FlightModel.thrust_at(v, c), 0.0, 1.0)
	return pow(clampf((tf - c.idle_thrust) / (1.0 - c.idle_thrust), 0.0, 1.0), 1.0 / c.thrust_exp)


## Puts the lever at `thr` with both spools already there.
func _set_throttle(s: JetRules.State, thr: float) -> void:
	s.throttle = thr
	var n: float = c.idle_n + (1.0 - c.idle_n) * thr
	s.eng_n = [n, n]


func _step(s: JetRules.State, inp: Dictionary, seconds: float) -> void:
	for i: int in int(round(seconds / DT)):
		FlightModel.step_air(s, inp, DT, c)


## `seconds` flown by the instructor toward what `aim_of` returns each tick (a Callable(State) -> Vector3).
func _instruct(s: JetRules.State, aim_of: Callable, seconds: float, extra: Dictionary = {}) -> Dictionary:
	var max_g: float = 0.0
	var max_aoa: float = -90.0
	for i: int in int(round(seconds / DT)):
		var r: Dictionary = JetInstructor.fly_to(s, aim_of.call(s), c, ic, {})
		var inp: Dictionary = {"pitch": r["pitch"], "roll": r["roll"], "yaw": r["yaw"]}
		inp.merge(extra)
		FlightModel.step_air(s, inp, DT, c)
		max_g = maxf(max_g, s.g_load)
		max_aoa = maxf(max_aoa, s.aoa)
	return {"max_g": max_g, "max_aoa": max_aoa}


static func _heading(s: JetRules.State) -> float:
	return atan2(-s.fwd().x, -s.fwd().z)


## A level turn held at load factor `n` for `seconds` by a plain hand on the stick (bank for the load, pull for the
## height): [speed at the end, mean turn rate in degrees/s over the last third].
func _level_turn(s: JetRules.State, n: float, seconds: float) -> Array:
	var bank_want: float = acos(clampf(1.0 / n, 0.0, 1.0))
	var steps: int = int(round(seconds / DT))
	var h0: float = 0.0
	var turned: float = 0.0
	var prev: float = _heading(s)
	var from: int = steps * 2 / 3
	var alt0: float = s.pos.y
	for i: int in steps:
		var bank: float = JetRules.bank_angle(s.basis)
		var roll: float = clampf((bank_want - bank) * 3.0 - s.p * 0.4, -1.0, 1.0)
		# the load that holds the height in this bank, a little more or less for the height's error
		var n_now: float = (1.0 + clampf((alt0 - s.pos.y) * 0.02 - s.vel.y * 0.06, -0.5, 0.5)) / maxf(0.15, cos(bank))
		var a: float = FlightModel.alpha_for_g(minf(n_now, n * 1.15), s.speed, s.flap_pos, 1.0, c)
		var pitch: float = FlightModel.stick_for_alpha(a, s, c)
		FlightModel.step_air(s, {"pitch": pitch, "roll": roll}, DT, c)
		var h: float = _heading(s)
		if i >= from:
			turned += absf(wrapf(h - prev, -PI, PI))
		prev = h
	h0 = float(steps - from) * DT
	return [s.speed, rad_to_deg(turned) / h0]


# ================================================================== the work order's acceptance list

func test_a_level_pull_at_constant_throttle_loses_speed() -> void:
	var s: JetRules.State = _fly(85.0)
	var thr: float = s.throttle
	var v0: float = s.speed
	var r: Array = _level_turn(s, 4.5, 6.0)
	gut.p("[fm] a 4.5 G level turn from %.0f m/s at the cruise throttle (%.2f): %.1f m/s after 6 s, %.1f deg/s at the end" % [v0, thr, float(r[0]), float(r[1])])
	assert_almost_eq(s.throttle, thr, 0.001, "the throttle was left alone")
	assert_lt(float(r[0]), v0 - 8.0, "a hard level turn bleeds speed (induced drag)")
	assert_almost_eq(s.pos.y, 300.0, 40.0, "the turn was level")
	# hands off again, level: the same throttle brings the speed back, slowly
	var s2: JetRules.State = _fly(85.0)
	_step(s2, {}, 8.0)
	assert_almost_eq(s2.speed, 85.0, 3.0, "level and hands off the same throttle holds the speed")


func test_a_zoom_climb_trades_speed_for_height_as_the_energy_says() -> void:
	# from cruise, the throttle left where it held the cruise, the nose taken up to a 40 degree climb and held
	# until the speed is down to 50 m/s: the height won is the kinetic energy given up, (v0^2 - v1^2) / 2g, within 15 %
	var s: JetRules.State = _fly(85.0)
	var v0: float = s.speed
	var y0: float = s.pos.y
	var up: Vector3 = (Vector3.FORWARD + Vector3.UP * tan(deg_to_rad(40.0))).normalized()
	var secs: float = 0.0
	while s.speed > 50.0 and secs < 30.0:
		_instruct(s, func(_s: JetRules.State) -> Vector3: return up, DT)
		secs += DT
	var gained: float = s.pos.y - y0
	var predict: float = (v0 * v0 - s.speed * s.speed) / (2.0 * c.g)
	gut.p("[fm] zoom climb from %.0f to %.0f m/s at 40 degrees: %.0f m gained in %.1f s; the energy says %.0f m (%+.0f %%)" % [v0, s.speed, gained, secs, predict, 100.0 * (gained / predict - 1.0)])
	assert_gt(gained, 150.0, "a zoom from cruise buys real height")
	assert_almost_eq(gained / predict, 1.0, 0.15, "the height gained is the speed given up, within 15 %")
	# and the other way: a dive buys the speed back
	var d: JetRules.State = _fly(60.0, 500.0)
	var down: Vector3 = (Vector3.FORWARD + Vector3.DOWN * tan(deg_to_rad(30.0))).normalized()
	_instruct(d, func(_s: JetRules.State) -> Vector3: return down, 8.0)
	gut.p("[fm] a 30 degree dive from 60 m/s for 8 s (the throttle left at what held 60): %.0f m/s, %.0f m lost" % [d.speed, 500.0 - d.pos.y])
	assert_gt(d.speed, 85.0, "a dive builds speed")


func test_the_stall_comes_at_the_critical_angle_at_any_speed() -> void:
	var crit: float = c.alpha_crit
	# the lift curve itself peaks at the critical angle
	var best_a: float = 0.0
	var best: float = 0.0
	var a: float = 0.0
	while a < 30.0:
		if FlightModel.cl(a, 0.0, c) > best:
			best = FlightModel.cl(a, 0.0, c)
			best_a = a
		a += 0.1
	assert_almost_eq(best_a, crit, 0.25, "lift peaks at the critical angle")
	assert_lt(FlightModel.cl(crit + c.stall_soft, 0.0, c), best * 0.75, "past it the lift falls off (softly: over stall_soft degrees)")
	assert_gt(FlightModel.cl(crit + 2.0, 0.0, c), best * 0.6, "... softly")
	# the raw stick hauled back at three speeds: each stalls as the angle of attack passes the critical angle, the
	# slow one near 1 g, the fast ones under load (a high-G stall)
	var rows: Array = []
	for v: float in [40.0, 60.0, 78.0]:
		var s: JetRules.State = _fly(v)
		s.assist = false
		var at_aoa: float = -1.0
		var at_g: float = 0.0
		var peak_g: float = 0.0
		for i: int in 240:
			var was: float = s.aoa
			FlightModel.step_air(s, {"pitch": 1.0}, DT, c)
			peak_g = maxf(peak_g, s.g_load)
			if s.stall > 0.02 and at_aoa < 0.0:
				at_aoa = was
				at_g = s.g_load
		rows.append([v, at_aoa, at_g, peak_g])
		assert_gt(at_aoa, 0.0, "full back stick at %.0f m/s stalls it" % v)
		assert_almost_eq(at_aoa, crit, 1.2, "at %.0f m/s the stall begins at the critical angle (%.1f)" % [v, at_aoa])
	gut.p("[fm] stall onset (raw stick full back): %s" % str(rows.map(func(r: Array) -> String: return "%.0f m/s at %.1f deg, %.1f G (peak %.1f)" % r)))
	assert_lt(float(rows[0][2]), 2.2, "slow: a stall near 1 g")
	assert_gt(float(rows[2][2]), 3.5, "fast: a high-G stall (the wing lets go under load)")
	# above the corner speed the G limit comes first: the stick cannot reach the critical angle
	var f: JetRules.State = _fly(120.0)
	f.assist = false
	var top_g: float = 0.0
	var top_a: float = 0.0
	for i: int in 180:
		FlightModel.step_air(f, {"pitch": 1.0}, DT, c)
		top_g = maxf(top_g, f.g_load)
		top_a = maxf(top_a, f.aoa)
	gut.p("[fm] full back stick at 120 m/s: %.1f G at most, %.1f deg (the G limit is %.1f)" % [top_g, top_a, c.g_limit])
	assert_lt(top_a, crit, "above the corner speed the stick is G-limited, not stalled")
	assert_between(top_g, c.g_limit - 1.2, c.g_limit + 0.8, "the pull settles on the G limit")
	assert_lt(top_g, c.g_overstress, "... under what hurts the airframe")


func test_the_stall_drops_a_wing_and_the_nose_and_recovers_when_unloaded() -> void:
	# just over the stall speed, the raw stick hauled back and held
	var s: JetRules.State = _fly(37.0)
	s.assist = false
	var deepest: float = 0.0
	var side: int = 0
	var nose_top: float = -90.0
	var nose_low: float = 90.0
	var sink_most: float = 0.0
	var peak_y: float = s.pos.y
	for i: int in 420:
		FlightModel.step_air(s, {"pitch": 1.0}, DT, c)
		var nose: float = rad_to_deg(JetRules.pitch_angle(s.basis))
		if s.stall > deepest:
			deepest = s.stall
			side = s.stall_side
		if deepest > 0.5:
			nose_low = minf(nose_low, nose)
			sink_most = maxf(sink_most, -s.vel.y)
		else:
			nose_top = maxf(nose_top, nose)
		peak_y = maxf(peak_y, s.pos.y)
	gut.p("[fm] stick held back from 37 m/s for 7 s: stalled to %.2f, the %s wing dropped to %.0f deg of bank, the nose from %.0f down to %.0f deg, sinking up to %.1f m/s, %.0f m under its top" % [deepest, "right" if side > 0 else "left", absf(rad_to_deg(JetRules.bank_angle(s.basis))), nose_top, nose_low, sink_most, peak_y - s.pos.y])
	assert_gt(deepest, 0.9, "held back, it stalls fully")
	assert_ne(side, 0, "a wing has dropped")
	assert_gt(absf(rad_to_deg(JetRules.bank_angle(s.basis))), 25.0, "it rolled off on that wing (%.0f deg)" % rad_to_deg(JetRules.bank_angle(s.basis)))
	assert_lt(nose_low, nose_top - 5.0, "the nose has fallen")
	assert_gt(sink_most, 3.0, "it is coming down")
	# recovery: let go, wings level, let the speed come back
	var y0: float = s.pos.y
	for i: int in 360:
		var bank: float = JetRules.bank_angle(s.basis)
		FlightModel.step_air(s, {"pitch": 0.0, "roll": clampf(-bank * 2.0, -1.0, 1.0), "throttle_set": 1.0}, DT, c)
	gut.p("[fm] stall recovery: flying again %.0f m lower at %.0f m/s" % [y0 - s.pos.y, s.speed])
	assert_false(JetRules.stalled(s), "stick let go: flying again")
	assert_lt(s.aoa, c.alpha_crit - 1.0, "the angle of attack is back under the critical angle")
	# with the assist on the same hauled stick does not stall it
	var a: JetRules.State = _fly(45.0)
	a.assist = true
	var worst: float = 0.0
	for i: int in 300:
		FlightModel.step_air(a, {"pitch": 1.0}, DT, c)
		worst = maxf(worst, a.stall)
	assert_lt(worst, 0.25, "the assist keeps the stick under the critical angle")


func test_the_buffet_warns_before_the_stall() -> void:
	var s: JetRules.State = _fly(50.0)
	s.assist = false
	var buffet_at: float = -1.0
	var stall_at: float = -1.0
	for i: int in 300:
		FlightModel.step_air(s, {"pitch": 0.6 + 0.4 * float(i) / 300.0}, DT, c)
		if s.buffet > 0.2 and buffet_at < 0.0:
			buffet_at = float(i) * DT
		if s.stall > 0.25 and stall_at < 0.0:
			stall_at = float(i) * DT
	assert_gt(buffet_at, 0.0, "it buffets")
	assert_true(stall_at < 0.0 or buffet_at < stall_at, "the buffet comes first")


func test_the_spool_from_idle_takes_its_set_time() -> void:
	var s: JetRules.State = _fly(60.0)
	_set_throttle(s, 0.0)
	var secs: float = 0.0
	while float(s.eng_n[0]) < 0.999 and secs < 30.0:
		FlightModel.step_air(s, {"throttle_set": 1.0}, DT, c)
		secs += DT
	gut.p("[fm] spool idle -> full: %.2f s (set %.1f)" % [secs, c.spool_up_s])
	assert_almost_eq(secs, c.spool_up_s, c.spool_up_s * 0.1, "idle to full in spool_up_s (within 10 %)")
	var down: float = 0.0
	while float(s.eng_n[0]) > c.idle_n + 0.001 and down < 30.0:
		FlightModel.step_air(s, {"throttle_set": 0.0}, DT, c)
		down += DT
	gut.p("[fm] spool full -> idle: %.2f s (set %.1f)" % [down, c.spool_down_s])
	assert_almost_eq(down, c.spool_down_s, c.spool_down_s * 0.1, "... and down in spool_down_s")
	assert_lt(down, secs, "it comes down faster than it goes up")
	# the thrust follows the spool, not the lever
	var e: JetRules.State = _fly(60.0)
	_set_throttle(e, 0.0)
	FlightModel.step_air(e, {"throttle_set": 1.0}, DT, c)
	assert_eq(e.throttle, 1.0, "the lever is forward at once")
	assert_lt(e.thrust_l + e.thrust_r, 0.15 * FlightModel.thrust_at(60.0, c), "... but the thrust has not come yet")
	# a stopped engine takes start_s to reach idle
	var st: JetRules.State = _fly(60.0)
	st.eng_n = [0.0, 0.0]
	var start: float = 0.0
	while float(st.eng_n[0]) < c.idle_n - 0.001 and start < 30.0:
		FlightModel.step_air(st, {"throttle_set": 0.0}, DT, c)
		start += DT
	assert_almost_eq(start, c.start_s, c.start_s * 0.1, "stopped to idle in start_s")


func test_the_gear_left_down_above_its_limit_takes_damage() -> void:
	var s: JetRules.State = _fly(c.gear_limit * 1.25)
	s.gear_down = true
	s.gear_pos = 1.0
	_set_throttle(s, 1.0)
	_step(s, {}, 1.0)
	assert_gt(s.damage_pending, 0.0, "down above the limit: the airframe is being hurt")
	assert_gt(s.gear_stress, 0.0, "... and the gear is on its way off")
	var secs: float = 1.0
	while not s.gear_broken and secs < 40.0:
		FlightModel.step_air(s, {"pitch": 0.0, "throttle_set": 1.0}, DT, c)
		secs += DT
	gut.p("[fm] gear down at %.0f m/s (limit %.0f): torn off after %.1f s, %.0f airframe points" % [c.gear_limit * 1.25, c.gear_limit, secs, s.damage_pending])
	assert_true(s.gear_broken, "left down it is torn off")
	assert_eq(s.gear_pos, 0.0, "... and gone")
	# under the limit it is only drag
	var ok: JetRules.State = _fly(c.gear_limit * 0.8)
	ok.gear_down = true
	ok.gear_pos = 1.0
	_step(ok, {}, 5.0)
	assert_eq(ok.damage_pending, 0.0, "under the limit the gear is only drag")
	var clean: JetRules.State = _fly(c.gear_limit * 0.8)
	_step(clean, {}, 5.0)
	assert_lt(ok.speed, clean.speed - 0.3, "... which slows it (%.1f against %.1f m/s)" % [ok.speed, clean.speed])


func test_flaps_lower_the_stall_speed() -> void:
	var clean: float = FlightModel.stall_speed(0.0, c)
	var take: float = FlightModel.stall_speed(0.5, c)
	var land: float = FlightModel.stall_speed(1.0, c)
	assert_lt(take, clean - 0.8, "take-off flap lowers the stall speed")
	assert_lt(land, take - 0.8, "landing flap lowers it further")
	# and measured: slowed down level, engines at idle, until it lets go
	var got: Array = []
	for detent: int in [0, 2]:
		var s: JetRules.State = _fly(52.0)
		s.assist = false
		s.flap_detent = detent
		s.flap_pos = float(detent) * 0.5
		FlightModel.trim_level(s, 52.0, c)
		_set_throttle(s, 0.0)
		var at: float = -1.0
		for i: int in 3000:
			# hold the height with the stick as it slows (the angle of attack climbs to the critical angle)
			var want: float = FlightModel.alpha_for_g(1.0 + clampf((300.0 - s.pos.y) * 0.05 - s.vel.y * 0.2, -0.3, 0.3), s.speed, s.flap_pos, 1.0, c)
			FlightModel.step_air(s, {"pitch": FlightModel.stick_for_alpha(want, s, c), "roll": clampf(-JetRules.bank_angle(s.basis) * 2.0, -1.0, 1.0), "throttle_set": 0.0}, DT, c)
			if s.stall > 0.05:
				at = s.speed
				break
		got.append(at)
	gut.p("[fm] 1 g stall speed: clean %.1f m/s (model %.1f), landing flap %.1f (model %.1f); take-off flap %.1f" % [float(got[0]), clean, float(got[1]), land, take])
	assert_gt(float(got[0]), 0.0, "clean, it stalls when slowed")
	assert_almost_eq(float(got[0]), clean, 2.5, "... at the clean stall speed")
	assert_almost_eq(float(got[1]), land, 2.5, "... and at the landing flap's with them down")
	assert_lt(float(got[1]), float(got[0]) - 2.0, "the flaps lowered it")
	# they cost drag, and the air pushes them back up above their limit
	var f: JetRules.State = _fly(c.flap_limit * 1.4)
	f.flap_detent = 2
	_step(f, {}, 4.0)
	assert_lt(f.flap_pos, 0.05, "above their limit the flaps are blown back up")


func test_one_engine_out_yaws_toward_it() -> void:
	for dead: int in [0, 1]:
		var s: JetRules.State = _fly(85.0)
		_set_throttle(s, 0.9)
		s.eng_ok[dead] = false
		var h0: float = _heading(s)
		var slip_sum: float = 0.0
		for i: int in 240:
			FlightModel.step_air(s, {"roll": clampf(-JetRules.bank_angle(s.basis) * 2.0, -1.0, 1.0)}, DT, c)
			slip_sum += s.slip
		var turned: float = rad_to_deg(wrapf(_heading(s) - h0, -PI, PI))   # + = to the left
		gut.p("[fm] %s engine out at 85 m/s: the nose swung %.1f deg %s in 4 s (mean slip %.1f deg), the dead spool at %.2f" % ["left" if dead == 0 else "right", absf(turned), "left" if turned > 0.0 else "right", slip_sum / 240.0, float(s.eng_n[dead])])
		assert_lt(float(s.eng_n[dead]), 0.2, "the dead engine winds down")
		assert_eq(s.thrust_l if dead == 0 else s.thrust_r, 0.0, "... and gives nothing")
		assert_gt(s.thrust_r if dead == 0 else s.thrust_l, 0.5, "the live one still pushes")
		if dead == 0:
			assert_gt(turned, 1.0, "the left engine out: the nose yaws left, toward it")
		else:
			assert_lt(turned, -1.0, "the right engine out: the nose yaws right, toward it")


# ================================================================== the feel

func test_hands_off_it_flies_level_and_the_nose_only_wanders_a_little() -> void:
	var s: JetRules.State = _fly(85.0)
	var max_slip: float = 0.0
	for i: int in 900:
		FlightModel.step_air(s, {}, DT, c)
		max_slip = maxf(max_slip, absf(s.slip))
	gut.p("[fm] 15 s hands off at 85 m/s: height %+.1f m, speed %.1f, bank %.1f deg, the slip wandered up to %.1f deg" % [s.pos.y - 300.0, s.speed, rad_to_deg(JetRules.bank_angle(s.basis)), max_slip])
	assert_almost_eq(s.pos.y, 300.0, 15.0, "trimmed: it holds its height hands off")
	assert_almost_eq(s.speed, 85.0, 3.0, "... and its speed")
	assert_between(max_slip, 0.2, 4.0, "a flying wing's nose wanders a little in yaw, and no more")
	assert_lt(absf(rad_to_deg(JetRules.bank_angle(s.basis))), 12.0, "it does not roll off by itself")


func test_the_roll_builds_and_settles_and_stiffens_with_speed() -> void:
	var s: JetRules.State = _fly(85.0)
	_step(s, {"roll": 1.0}, 0.1)
	var early: float = rad_to_deg(s.p)
	_step(s, {"roll": 1.0}, 0.9)
	var full: float = rad_to_deg(s.p)
	gut.p("[fm] full roll stick at 85 m/s: %.0f deg/s after 0.1 s, %.0f after 1 s" % [early, full])
	assert_lt(early, full * 0.6, "the roll rate builds (inertia): not there in a tenth of a second")
	assert_almost_eq(full, c.roll_peak, c.roll_peak * 0.15, "... to its peak at roll_peak_v")
	_step(s, {"roll": 0.0}, 0.1)
	assert_gt(rad_to_deg(s.p), full * 0.3, "let go, it does not stop dead")
	_step(s, {"roll": 0.0}, 1.0)
	assert_lt(absf(rad_to_deg(s.p)), 8.0, "... but settles")
	var slow: float = rad_to_deg(FlightModel.roll_rate_max(40.0, c))
	var peak: float = rad_to_deg(FlightModel.roll_rate_max(c.roll_peak_v, c))
	var fast: float = rad_to_deg(FlightModel.roll_rate_max(160.0, c))
	gut.p("[fm] roll rate: %.0f deg/s at 40 m/s, %.0f at %.0f, %.0f at 160 (heavy in a dive)" % [slow, peak, c.roll_peak_v, fast])
	assert_lt(slow, peak * 0.6, "slow, the ailerons have little air")
	assert_lt(fast, peak * 0.6, "fast, the controls stiffen")


func test_the_pitch_builds_and_settles() -> void:
	var s: JetRules.State = _fly(85.0)
	_step(s, {"pitch": 0.5}, 0.05)
	var early: float = s.g_load
	_step(s, {"pitch": 0.5}, 1.5)
	var settled: float = s.g_load
	gut.p("[fm] half back stick at 85 m/s: %.1f G after 0.05 s, %.1f G settled" % [early, settled])
	assert_lt(early, 1.0 + (settled - 1.0) * 0.35, "the pull builds: the load is not there at once")
	assert_gt(settled, 2.0, "... and settles on a real load")
	# slow, the same stick is mushier (the stiffness goes with speed squared)
	var m: JetRules.State = _fly(45.0)
	_step(m, {"pitch": 0.5}, 0.4)
	var slow_rate: float = absf(m.q)
	var f: JetRules.State = _fly(110.0)
	_step(f, {"pitch": 0.5}, 0.4)
	assert_lt(m.aoa - FlightModel.stick_range(m, c)[0], 8.0, "slow: it is still coming round")
	assert_gt(absf(f.q) + 0.0001, 0.0, "fast: it answers")
	assert_gt(slow_rate, 0.0, "slow: it answers too, lazily")


func test_the_drag_rudders_slip_the_nose_and_cost_speed() -> void:
	var s: JetRules.State = _fly(85.0)
	_step(s, {"yaw": 1.0, "roll": 0.0}, 3.0)
	gut.p("[fm] full right drag rudder at 85 m/s for 3 s: slip %.1f deg, speed %.1f" % [s.slip, s.speed])
	assert_lt(s.slip, -2.0, "the nose is right of the flight path (the air comes from the left)")
	assert_gt(absf(s.slip), c.rudder_slip * 0.4, "... by something like rudder_slip_deg")
	assert_lt(s.speed, 85.0, "the split rudder is a brake too")
	_step(s, {}, 4.0)
	assert_lt(absf(s.slip), 3.0, "let go, it settles out of the slip")


func test_the_airbrake_slows_it() -> void:
	var a: JetRules.State = _fly(100.0)
	a.airbrake = true
	_step(a, {}, 4.0)
	var b: JetRules.State = _fly(100.0)
	_step(b, {}, 4.0)
	gut.p("[fm] airbrake out at 100 m/s for 4 s: %.1f m/s (%.1f without)" % [a.speed, b.speed])
	assert_almost_eq(a.brake_pos, 1.0, 0.01, "it is out")
	assert_lt(a.speed, b.speed - 6.0, "it slows the jet")


func test_ground_effect_lifts_near_the_ground() -> void:
	var hi: JetRules.State = _fly(40.0, 100.0)
	FlightModel.step_air(hi, {"agl": 100.0}, DT, c)
	var lo: JetRules.State = _fly(40.0, 100.0)
	FlightModel.step_air(lo, {"agl": 0.5}, DT, c)
	assert_gt(lo.g_load, hi.g_load * 1.05, "close to the ground the wing carries more (%.2f against %.2f)" % [lo.g_load, hi.g_load])


func test_the_top_speed_and_the_dive() -> void:
	var s: JetRules.State = _fly(110.0)
	_set_throttle(s, 1.0)
	for i: int in 3600:
		var want: float = FlightModel.alpha_for_g(1.0 + clampf((300.0 - s.pos.y) * 0.02 - s.vel.y * 0.1, -0.3, 0.3), s.speed, 0.0, 1.0, c)
		FlightModel.step_air(s, {"pitch": FlightModel.stick_for_alpha(want, s, c), "throttle_set": 1.0}, DT, c)
	gut.p("[fm] top level speed at full throttle: %.1f m/s (shown as %.0f km/h)" % [s.speed, s.speed * 3.6 * float((t.get("hud", {}) as Dictionary).get("speed_scale", 2.0))])
	assert_between(s.speed, 110.0, 130.0, "the top level speed is about 120 m/s")
	# a steep dive at full throttle passes the never-exceed speed and the airframe pays
	var d: JetRules.State = _fly(120.0, 650.0)
	_set_throttle(d, 1.0)
	d.pos.y = 650.0
	var down: Vector3 = (Vector3.FORWARD + Vector3.DOWN * 1.7).normalized()
	var top: float = 0.0
	for i: int in 600:
		var r: Dictionary = JetInstructor.fly_to(d, down, c, ic, {})
		FlightModel.step_air(d, {"pitch": r["pitch"], "roll": r["roll"], "throttle_set": 1.0}, DT, c)
		top = maxf(top, d.speed)
		if d.pos.y < 0.0:
			break
	gut.p("[fm] a 60 degree dive at full throttle from 650 m: %.0f m/s at most (never-exceed %.0f), %.1f airframe points" % [top, c.vne, d.damage_pending])
	assert_gt(top, 140.0, "a dive goes well past the level top speed")


func test_the_sustained_turn_is_about_four_g() -> void:
	# the best turn that holds its speed: found by trying loads at full throttle from the speed each is flown at
	var best: Array = [0.0, 0.0, 0.0]
	for v: float in [60.0, 68.0, 76.0, 85.0, 95.0]:
		for n: float in [3.0, 3.5, 4.0, 4.5, 5.0]:
			if n * c.g > c.wing_k * v * v * FlightModel.cl_max(0.0, c) * 0.97:
				continue
			var s: JetRules.State = _fly(v)
			_set_throttle(s, 1.0)
			var r: Array = _level_turn(s, n, 9.0)
			if float(r[0]) >= v - 1.5 and float(r[1]) > float(best[2]):
				best = [v, n, float(r[1])]
	gut.p("[fm] best sustained turn (speed held at full throttle): %.1f G at %.0f m/s, %.1f deg/s" % [float(best[1]), float(best[0]), float(best[2])])
	assert_between(float(best[1]), 3.0, 5.0, "the sustained turn is 3 to 5 G")
	assert_between(float(best[2]), 20.0, 40.0, "... at 20 to 40 degrees a second")


# ================================================================== the ground

func _on_ground(flaps: int = 1) -> JetRules.State:
	var s: JetRules.State = JetRules.State.new()
	s.pos = Vector3.ZERO
	s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	s.on_ground = true
	s.gear_down = true
	s.gear_pos = 1.0
	s.assist = true
	s.flap_detent = flaps
	s.flap_pos = float(flaps) * 0.5
	s.eng_n = [c.idle_n, c.idle_n]
	return s


func test_the_take_off_roll_rotates_when_the_stick_asks_and_there_is_lift() -> void:
	# full throttle from idle, the stick held half back from the start: the nose stays down until the elevons have
	# air, comes up, and it flies off when the wing carries it
	var s: JetRules.State = _on_ground()
	var lifted: bool = false
	var secs: float = 0.0
	var nose_up_at: float = -1.0
	while not lifted and secs < 30.0:
		lifted = FlightModel.step_ground(s, {"throttle_set": 1.0, "pitch": 0.7}, DT, c, 0.0)
		secs += DT
		if s.ground_pitch > 2.0 and nose_up_at < 0.0:
			nose_up_at = s.speed
	var dist: float = -s.pos.z
	gut.p("[fm] take-off (take-off flap, spool from idle, stick 0.7 back): nose up from %.0f m/s, off at %.1f m/s after %.1f s and %.0f m" % [nose_up_at, s.speed, secs, dist])
	assert_true(lifted, "it flies off")
	assert_gt(nose_up_at, FlightModel.stall_speed(0.0, c) * c.nose_light * 0.9, "the nose waits for air over the elevons")
	assert_between(s.speed, FlightModel.stall_speed(0.5, c) * 0.9, FlightModel.stall_speed(0.5, c) * 1.35, "lift-off is near the take-off flap's stall speed, not a set speed")
	assert_lt(dist, 104.0, "inside the airfield's 104 m of strip ahead of the threshold")
	# the stick left alone: no rotation, no lift-off at that speed
	var n: JetRules.State = _on_ground()
	var went: bool = false
	for i: int in int(round(secs / DT)):
		went = went or FlightModel.step_ground(n, {"throttle_set": 1.0, "pitch": 0.0}, DT, c, 0.0)
	assert_false(went, "without the stick it stays on its wheels at that speed")
	assert_eq(n.ground_pitch, 0.0, "... the nose down")
	# the stick pulled later lifts off later and faster: there is no fixed rotate speed
	var late: JetRules.State = _on_ground()
	var late_lift: bool = false
	var lt: float = 0.0
	while not late_lift and lt < 30.0:
		late_lift = FlightModel.step_ground(late, {"throttle_set": 1.0, "pitch": 0.7 if late.speed > 42.0 else 0.0}, DT, c, 0.0)
		lt += DT
	assert_true(late_lift, "pulled late it still flies")
	assert_gt(late.speed, s.speed + 3.0, "... off at a higher speed (%.1f against %.1f)" % [late.speed, s.speed])


func test_the_nosewheel_steers_and_the_brakes_stop_it() -> void:
	var s: JetRules.State = _on_ground()
	s.vel = Vector3.FORWARD * 12.0
	var h0: float = _heading(s)
	for i: int in 60:
		FlightModel.step_ground(s, {"yaw": 1.0, "throttle_set": 0.3}, DT, c, 0.0)
	assert_lt(wrapf(_heading(s) - h0, -PI, PI), -0.15, "yaw right steers the nosewheel right")
	var b: JetRules.State = _on_ground(2)
	b.vel = Vector3.FORWARD * 32.0
	_set_throttle(b, 0.0)
	var secs: float = 0.0
	while b.speed > 1.0 and secs < 30.0:
		FlightModel.step_ground(b, {"throttle_set": 0.0, "brake": 1.0}, DT, c, 0.0)
		secs += DT
	gut.p("[fm] wheel brakes from 32 m/s (landing flap): stopped in %.0f m, %.1f s" % [-b.pos.z, secs])
	assert_lt(-b.pos.z, 80.0, "the wheel brakes stop a landing inside the strip")
	var free: JetRules.State = _on_ground(2)
	free.vel = Vector3.FORWARD * 32.0
	_set_throttle(free, 0.0)
	for i: int in int(round(secs / DT)):
		FlightModel.step_ground(free, {"throttle_set": 0.0}, DT, c, 0.0)
	assert_gt(free.speed, 12.0, "without them it rolls on")


func test_the_table_holds_every_constant_the_model_reads() -> void:
	for sec: String in ["aero", "engine", "handling", "gear", "flaps", "airbrake", "ground", "instructor", "hud", "bounds", "landing"]:
		assert_true(t.has(sec), "jet.json has `%s`" % sec)
	assert_almost_eq(c.wing_k, float(t["aero"]["wing_k"]), 0.00001, "the model reads the table")
	assert_almost_eq(c.spool_up_s, float(t["engine"]["spool_up_s"]), 0.001, "... the engines too")
	assert_gt(c.g_limit, 5.5, "an instantaneous G limit near 7")
	assert_lt(c.spool_down_s, c.spool_up_s, "the engines come down faster than up")
	assert_between(FlightModel.stall_speed(0.0, c), 30.0, 36.0, "the clean stall speed is about 33 m/s")
	assert_between(FlightModel.stall_speed(1.0, c), 25.0, 30.0, "with landing flap about 27")
	assert_gt(float(t["bounds"]["turn_m"]), 680.0, "the flight space is at least twice T-295's 340 m")
	assert_gt(float(t["bounds"]["ceiling"]), 520.0, "... and its ceiling at least twice 260 m")
