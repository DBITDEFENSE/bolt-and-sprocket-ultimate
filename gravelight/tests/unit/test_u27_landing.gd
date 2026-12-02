extends GutTest
## T-364 (UPDATE 27 section 4): the landing rules by level (JetLanding), the approach cone and the auto-land's maths
## (JetAutoland, flown here on the bare flight model: no scene), and the mod's take-over rules (JetLandingMod on a stub
## flight). The scene-level checks (the real strip, the hangar, the collisions) are smoke_autoland.

var c: FlightModel.Cfg
var lc: Dictionary
var al: Dictionary
var strip: Dictionary


func before_each() -> void:
	var t: Dictionary = GLData.table("jet")
	c = JetRules.cfg(t)
	lc = t.get("landing", {})
	al = GLData.table("jet_landing").get("autoland", {})
	strip = {"center": Vector3(-230.0, 0.0, 66.0), "dir": Vector3(-1.0, 0.0, 0.0), "length": 340.0, "width": 16.0}


func _state(speed: float, sink: float, bank_deg: float = 0.0, pitch_deg: float = 6.0, gear: float = 1.0) -> JetRules.State:
	var s: JetRules.State = JetRules.State.new()
	s.pos = Vector3(-100.0, 0.0, 66.0)
	var b: Basis = Basis.looking_at(Vector3(-1.0, 0.0, 0.0), Vector3.UP)
	b = b.rotated(b.x, deg_to_rad(pitch_deg))
	b = b.rotated(-b.z, deg_to_rad(bank_deg))
	s.basis = b
	s.vel = Vector3(-speed, -sink, 0.0)
	s.gear_pos = gear
	s.gear_down = gear > 0.5
	s.on_ground = false
	return s


# ------------------------------------------------------------------ the limits by level

func test_limits_by_level() -> void:
	var e: Dictionary = JetLanding.limits(&"easy", lc)
	var a: Dictionary = JetLanding.limits(&"assisted", lc)
	assert_eq(float(e["max_speed"]), 75.0, "Easy: 75 m/s")
	assert_eq(float(e["max_sink"]), 8.0, "Easy: 8 m/s of sink")
	assert_eq(float(e["max_roll_deg"]), 20.0, "Easy: 20 degrees of bank")
	assert_eq(float(a["max_speed"]), 75.0, "Assisted: the same")
	assert_gt(float(e["length_margin_m"]), float(lc["length_margin_m"]), "the overrun is longer than Direct's")
	assert_true(JetLanding.limits(&"direct", lc).is_empty(), "Direct has no row: it keeps jet.json landing (JetRules.touchdown_ok)")
	assert_eq(float(e["bump_speed"]), float(lc["bump_speed"]), "what the rest of landing says is merged in (the bump speed)")


func test_direct_keeps_todays_rule() -> void:
	var s: JetRules.State = _state(70.0, 3.0)
	assert_false(JetRules.touchdown_ok(s, true, lc), "70 m/s is a crash on Direct (the limit is 60)")
	assert_true(JetRules.touchdown_ok(_state(45.0, 2.5), true, lc), "a clean one is a landing")
	assert_false(JetRules.touchdown_ok(_state(45.0, 6.0), true, lc), "6 m/s of sink is a crash")


# ------------------------------------------------------------------ the verdict

func test_clean_touchdown_is_a_landing() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	var v: Dictionary = JetLanding.verdict(_state(45.0, 2.0), true, lim)
	assert_eq(str(v["kind"]), "land")
	assert_eq(float(v["damage"]), 0.0)


func test_a_clumsy_touchdown_inside_the_easy_limits_is_a_landing() -> void:
	# too fast for Direct (70), sinking hard (7), 15 degrees of bank: inside Easy's 75 / 8 / 20
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	var v: Dictionary = JetLanding.verdict(_state(70.0, 7.0, 15.0), true, lim)
	assert_eq(str(v["kind"]), "land", "Easy takes it")
	assert_false(JetRules.touchdown_ok(_state(70.0, 7.0, 15.0), true, lc), "Direct wrecks the same touchdown")


func test_past_a_soft_limit_is_a_bounce_that_costs_health() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	for row: Array in [[85.0, 3.0, 0.0, "too fast"], [50.0, 9.5, 0.0, "too much sink"], [50.0, 3.0, 30.0, "banked"]]:
		var v: Dictionary = JetLanding.verdict(_state(float(row[0]), float(row[1]), float(row[2])), true, lim)
		assert_eq(str(v["kind"]), "bounce", "%s bounces" % str(row[3]))
		assert_eq(str(v["why"]), str(row[3]), "and says why")
		assert_gt(float(v["damage"]), 0.0, "it costs health")
		assert_lte(float(v["damage"]), float(lim["bounce_cap"]), "never more than the cap")


func test_the_bounce_cost_is_capped() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	var v: Dictionary = JetLanding.verdict(_state(140.0, 20.0, 60.0), true, lim)
	assert_eq(str(v["kind"]), "bounce", "even that is a bounce, not a crash: the health decides")
	assert_eq(float(v["damage"]), float(lim["bounce_cap"]), "and costs the cap and no more")
	assert_lte(float(lim["bounce_cap"]), 25.0, "about 25 health")


func test_what_is_always_a_crash() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	assert_eq(str(JetLanding.verdict(_state(45.0, 2.0), false, lim)["kind"]), "crash", "off the field")
	assert_eq(str(JetLanding.verdict(_state(45.0, 2.0, 0.0, 6.0, 0.0), true, lim)["kind"]), "crash", "gear up")
	assert_eq(str(JetLanding.verdict(_state(45.0, 2.0, 170.0), true, lim)["kind"]), "crash", "upside down")


func test_the_hop_is_a_fraction_of_the_sink() -> void:
	var bc: Dictionary = GLData.table("jet_landing").get("bounce", {})
	assert_between(JetLanding.hop(10.0, bc), float(bc["hop_min"]), float(bc["hop_max"]), "inside its limits")
	assert_eq(JetLanding.hop(100.0, bc), float(bc["hop_max"]), "capped")


func test_the_easy_field_is_longer_than_the_concrete() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	# 60 m past the west end of the strip (x -400): still the field on Easy, not on Direct
	var at: Vector3 = Vector3(-400.0 - 45.0, 0.0, 66.0)
	assert_true(JetRules.on_strip(at, strip, float(lim["strip_margin_m"]), float(lim["length_margin_m"])), "the overrun counts on Easy")
	assert_false(JetRules.on_strip(at, strip, float(lc["strip_margin_m"]), float(lc["length_margin_m"])), "not on Direct (30 m)")


# ------------------------------------------------------------------ the cone and the ends

func test_the_ends_and_their_numbers() -> void:
	var es: Array = JetAutoland.ends(strip)
	assert_eq(es.size(), 2, "both ends are landable")
	assert_eq(str(es[0]["name"]), "27", "landing west is 27")
	assert_eq(str(es[1]["name"]), "09", "landing east is 09")
	assert_eq((es[0]["thr"] as Vector3).x, -60.0, "27's threshold is the east end")
	assert_eq((es[1]["thr"] as Vector3).x, -400.0, "09's is the west end")


func test_the_cone_either_way() -> void:
	var h_w: Vector3 = Vector3(-1.0, 0.0, 0.0)
	# 800 m east of the east end, on the line: 27
	var r: Dictionary = JetAutoland.cone(Vector3(740.0, 120.0, 66.0), h_w, 120.0, strip, al)
	assert_true(bool(r["ok"]), "in the cone")
	assert_eq(int(r["end"]), 0, "of end 27")
	# 800 m west of the west end: 09
	var r2: Dictionary = JetAutoland.cone(Vector3(-1200.0, 120.0, 66.0), Vector3(1.0, 0.0, 0.0), 120.0, strip, al)
	assert_true(bool(r2["ok"]), "in the cone")
	assert_eq(int(r2["end"]), 1, "of end 09")
	# 34 and 36 degrees off the line
	var d: float = 800.0
	var p34: Vector3 = Vector3(-60.0 + d * cos(deg_to_rad(34.0)), 100.0, 66.0 + d * sin(deg_to_rad(34.0)))
	var p36: Vector3 = Vector3(-60.0 + d * cos(deg_to_rad(36.0)), 100.0, 66.0 + d * sin(deg_to_rad(36.0)))
	assert_true(bool(JetAutoland.cone(p34, h_w, 100.0, strip, al)["ok"]), "34 degrees is in")
	assert_false(bool(JetAutoland.cone(p36, h_w, 100.0, strip, al)["ok"]), "36 degrees is out")
	assert_eq(str(JetAutoland.cone(p36, h_w, 100.0, strip, al)["why"]), "NOT IN THE APPROACH", "and it says so")


func test_the_cone_range_height_and_heading() -> void:
	var h_w: Vector3 = Vector3(-1.0, 0.0, 0.0)
	var far: Dictionary = JetAutoland.cone(Vector3(1500.0, 100.0, 66.0), h_w, 100.0, strip, al)
	assert_false(bool(far["ok"]), "1.5 km from the threshold is the edge: 1440 + 60")
	assert_true(bool(JetAutoland.cone(Vector3(1400.0, 100.0, 66.0), h_w, 100.0, strip, al)["ok"]), "1.4 km is in")
	assert_eq(str(far["why"]), "TOO FAR")
	var low: Dictionary = JetAutoland.cone(Vector3(500.0, 20.0, 66.0), h_w, 20.0, strip, al)
	assert_false(bool(low["ok"]), "under 30 m it will not engage")
	assert_eq(str(low["why"]), "TOO LOW")
	var away: Dictionary = JetAutoland.cone(Vector3(500.0, 100.0, 66.0), Vector3(1.0, 0.0, 0.0), 100.0, strip, al)
	assert_false(bool(away["ok"]), "flying straight away from the field")
	assert_eq(str(away["why"]), "TURN TOWARD THE FIELD")
	var beside: Dictionary = JetAutoland.cone(Vector3(-230.0, 100.0, 600.0), h_w, 100.0, strip, al)
	assert_false(bool(beside["ok"]), "abeam the strip is out of both cones")


func test_the_guide_calls() -> void:
	var e: Dictionary = JetAutoland.ends(strip)[0]
	var gd: Dictionary = GLData.table("jet_landing").get("guide", {})
	var vt: float = JetAutoland.approach_speed(c, al)
	var s: JetRules.State = _state(vt, 3.0)
	s.pos = Vector3(-60.0 + 600.0, JetAutoland.path_height(600.0, al), 66.0)
	s.vel = Vector3(-vt, 0.0, 0.0)
	assert_eq((JetAutoland.guide(s, c, strip, e, al, gd)["call"] as Array).size(), 0, "on the path at the approach speed: no callout")
	s.pos.y += 80.0
	assert_true((JetAutoland.guide(s, c, strip, e, al, gd)["call"] as Array).has("TOO HIGH"), "high")
	s.pos.y -= 160.0
	assert_true((JetAutoland.guide(s, c, strip, e, al, gd)["call"] as Array).has("TOO LOW"), "low")
	s.pos.y = JetAutoland.path_height(600.0, al)
	s.vel = Vector3(-vt * 1.4, 0.0, 0.0)
	assert_true((JetAutoland.guide(s, c, strip, e, al, gd)["call"] as Array).has("TOO FAST"), "fast")
	s.vel = Vector3(-vt * 0.8, 0.0, 0.0)
	assert_true((JetAutoland.guide(s, c, strip, e, al, gd)["call"] as Array).has("TOO SLOW"), "slow")


# ------------------------------------------------------------------ the auto-land on the bare flight model

## Flies JetAutoland on the bare model from `start` heading `head` at `speed` until it touches the flat ground at y 0.
## `hz`: the physics rate. Returns {t, along (m past the threshold at touchdown), lat, sink, speed, bank, pitch, ok (it touched down)}.
func _fly_it(end_i: int, start: Vector3, speed: float, hz: float = 60.0, heading: Vector3 = Vector3.ZERO) -> Dictionary:
	var dt: float = 1.0 / hz
	var e: Dictionary = JetAutoland.ends(strip)[end_i]
	var ic: Dictionary = GLData.table("jet").get("instructor", {})
	var s: JetRules.State = JetRules.State.new()
	s.pos = start
	var head: Vector3 = heading if heading != Vector3.ZERO else e["dir"]
	s.basis = Basis.looking_at(head, Vector3.UP)
	s.on_ground = false
	s.gear_down = false
	s.gear_pos = 0.0
	s.assist = true
	FlightModel.trim_level(s, speed, c)
	s.throttle = 0.5
	var n: float = c.idle_n + (1.0 - c.idle_n) * 0.5
	s.eng_n = [n, n]
	var st: Dictionary = {}
	var t: float = 0.0
	var worst_stall: float = 0.0
	var lat_thr: float = INF
	while t < 120.0:
		var r: Dictionary = JetAutoland.fly(s, c, strip, e, al, st, s.pos.y)
		s.gear_down = true
		s.flap_detent = int(r["flaps"])
		s.airbrake = bool(r["airbrake"])
		var stick: Dictionary = JetInstructor.fly_to(s, r["aim"], c, ic, {"agl": s.pos.y, "floor": false})
		FlightModel.step_air(s, {"pitch": stick["pitch"], "roll": stick["roll"], "yaw": stick["yaw"], "throttle_set": r["throttle"]}, dt, c)
		t += dt
		worst_stall = maxf(worst_stall, s.stall)
		if lat_thr == INF and float(JetAutoland.frame(s.pos, e)["back"]) <= 0.0:
			lat_thr = float(JetAutoland.frame(s.pos, e)["lat"])
		if s.pos.y <= 0.0:
			var fr: Dictionary = JetAutoland.frame(s.pos, e)
			return {"ok": true, "t": t, "along": -float(fr["back"]), "lat": float(fr["lat"]), "sink": -s.vel.y, "speed": Vector2(s.vel.x, s.vel.z).length(),
				"bank": rad_to_deg(JetRules.bank_angle(s.basis)), "pitch": rad_to_deg(JetRules.pitch_angle(s.basis)), "stall": worst_stall, "gear": s.gear_pos, "lat_thr": lat_thr}
	return {"ok": false, "t": t, "along": 0.0, "lat": 0.0, "sink": 0.0, "speed": s.speed, "bank": 0.0, "pitch": 0.0, "stall": worst_stall, "gear": s.gear_pos}


func test_it_lands_from_five_starts_each_way() -> void:
	var lim: Dictionary = JetLanding.limits(&"easy", lc)
	var n_ok: int = 0
	for end_i: int in 2:
		var e: Dictionary = JetAutoland.ends(strip)[end_i]
		var d: Vector3 = e["dir"]
		var back: Vector3 = -d                           # the way out from the threshold along the approach
		var right: Vector3 = d.cross(Vector3.UP)
		var thr: Vector3 = e["thr"]
		var starts: Array = [
			["far", thr + back * 1300.0 + Vector3(0, 95, 0) + right * 120.0, 70.0],
			["near", thr + back * 420.0 + Vector3(0, 40, 0) + right * 20.0, 60.0],
			["high", thr + back * 900.0 + Vector3(0, 180, 0), 75.0],
			["offset left", thr + back * 1000.0 + Vector3(0, 80, 0) - right * 300.0, 70.0],
			["offset right", thr + back * 650.0 + Vector3(0, 60, 0) + right * 230.0, 70.0],
			["across", thr + back * 460.0 + Vector3(0, 55, 0) - right * 40.0, 65.0],
			["fast", thr + back * 1100.0 + Vector3(0, 100, 0), 95.0],
		]
		for row: Array in starts:
			var r: Dictionary = _fly_it(end_i, row[1], float(row[2]))
			gut.p("[land] end %s %s: %s" % [str(e["name"]), str(row[0]), str(r)])
			assert_true(bool(r["ok"]), "%s %s: it comes down" % [str(e["name"]), str(row[0])])
			if bool(r["ok"]):
				var along: float = float(r["along"])
				# (the first third of the strip, 113 m, with 30 m of slack; a jet that starts 115 m above the path needs
				# the steep descent and floats a little: it is down inside the first two thirds)
				var lim_along: float = 340.0 * 2.0 / 3.0 if str(row[0]) == "high" else 340.0 / 3.0 + 30.0
				assert_between(along, 0.0, lim_along, "%s %s: down in the strip's first %s (%.0f m past the threshold)" % [str(e["name"]), str(row[0]), "two thirds" if str(row[0]) == "high" else "third", along])
				assert_lt(absf(float(r["lat"])), 6.0, "%s %s: near the centre line (%.1f m)" % [str(e["name"]), str(row[0]), float(r["lat"])])
				assert_lt(absf(float(r["lat_thr"])), 8.0, "%s %s: over the strip's width at the threshold (%.1f m off)" % [str(e["name"]), str(row[0]), float(r["lat_thr"])])
				assert_eq(str(JetLanding.verdict(_to_state(r, e), true, lim)["kind"]), "land", "%s %s: a clean landing by Easy's limits" % [str(e["name"]), str(row[0])])
				assert_lt(float(r["stall"]), 0.3, "%s %s: no stall" % [str(e["name"]), str(row[0])])
				n_ok += 1
	assert_eq(n_ok, 14, "fourteen of fourteen")


func _to_state(r: Dictionary, e: Dictionary) -> JetRules.State:
	var s: JetRules.State = _state(float(r["speed"]), float(r["sink"]), absf(float(r["bank"])), float(r["pitch"]), float(r["gear"]))
	return s


func test_the_auto_land_is_the_same_at_30_60_and_144_hz() -> void:
	var e: Dictionary = JetAutoland.ends(strip)[0]
	var start: Vector3 = (e["thr"] as Vector3) - (e["dir"] as Vector3) * 900.0 + Vector3(0, 110, 40)
	var res: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var r: Dictionary = _fly_it(0, start, 70.0, hz)
		gut.p("[land] %d Hz: %s" % [int(hz), str(r)])
		assert_true(bool(r["ok"]), "%d Hz: it comes down" % int(hz))
		res.append(r)
	assert_almost_eq(float(res[0]["along"]), float(res[1]["along"]), 25.0, "30 Hz touches down where 60 Hz does")
	assert_almost_eq(float(res[2]["along"]), float(res[1]["along"]), 25.0, "so does 144 Hz")
	assert_almost_eq(float(res[0]["sink"]), float(res[1]["sink"]), 1.0, "with the same sink")
	assert_almost_eq(float(res[2]["sink"]), float(res[1]["sink"]), 1.0, "at any rate")


# ------------------------------------------------------------------ the mod's take-over rules (on a stub flight)

class StubFlight extends Node:
	var s: JetRules.State = JetRules.State.new()
	var strip: Dictionary = {}
	var phase: int = JetFlight.Phase.AIR
	var agl: float = 100.0
	var aim_dir: Vector3 = Vector3.FORWARD
	var input_override: Variant = {}
	var fm: FlightModel.Cfg = null
	var warn: String = ""
	var hud: Node = null
	var pilot: Node = null
	var assist_level: StringName = &"easy"
	var _gear_manual: bool = false
	var mods: Array = []

	func set_gear(down: bool) -> bool:
		s.gear_down = down
		return true

	func set_flaps(d: int) -> void:
		s.flap_detent = d


func _stub() -> StubFlight:
	var f: StubFlight = StubFlight.new()
	add_child_autofree(f)
	f.strip = strip
	f.fm = c
	var e: Dictionary = JetAutoland.ends(strip)[0]
	f.s.pos = (e["thr"] as Vector3) - (e["dir"] as Vector3) * 800.0 + Vector3(0, 100, 0)
	f.s.basis = Basis.looking_at(e["dir"], Vector3.UP)
	f.s.vel = (e["dir"] as Vector3) * 60.0
	f.s.on_ground = false
	f.agl = 100.0
	f.aim_dir = e["dir"]
	return f


func _mod(f: StubFlight) -> JetLandingMod:
	var m: JetLandingMod = JetLandingMod.new()
	add_child_autofree(m)
	m.jet_start(f)
	return m


func test_the_key_engages_and_flies_the_stick() -> void:
	var f: StubFlight = _stub()
	var m: JetLandingMod = _mod(f)
	var inp: Dictionary = {"autoland_key": true, "pitch": 0.0, "roll": 0.0, "yaw": 0.0}
	m.jet_input(f, inp, 1.0 / 60.0)
	assert_true(m.engaged, "L engages inside the cone")
	assert_true(bool(inp["autoland"]), "and says so in the input (T-363 reads it)")
	assert_true(f.s.gear_down, "the gear is put down")
	assert_eq(f.s.flap_detent, 2, "and the landing flap")
	assert_true(inp.has("throttle_set"), "it works the throttle")
	assert_true(m.status.begins_with("AUTO-LAND"), "the HUD line says AUTO-LAND: " + m.status)
	# the held key does not toggle again; releasing and pressing again hands back
	m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_true(m.engaged, "a held key is one press")
	m.jet_input(f, {"autoland_key": false}, 1.0 / 60.0)
	m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_false(m.engaged, "the key again takes it off")


func test_it_says_why_it_will_not_engage() -> void:
	var f: StubFlight = _stub()
	var m: JetLandingMod = _mod(f)
	f.s.pos = Vector3(-230.0, 100.0, 900.0)
	m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_false(m.engaged, "abeam the strip")
	assert_true(m.status.contains("NOT IN THE APPROACH"), "it says why: " + m.status)
	var f2: StubFlight = _stub()
	f2.agl = 15.0
	f2.s.pos.y = 15.0
	var m2: JetLandingMod = _mod(f2)
	m2.jet_input(f2, {"autoland_key": true}, 1.0 / 60.0)
	assert_false(m2.engaged, "too low")
	assert_true(m2.status.contains("TOO LOW"), m2.status)
	var f3: StubFlight = _stub()
	f3.assist_level = &"direct"
	var m3: JetLandingMod = _mod(f3)
	m3.jet_input(f3, {"autoland_key": true}, 1.0 / 60.0)
	assert_false(m3.engaged, "Direct has no auto-land")
	assert_true(m3.status.contains("EASY"), m3.status)


func test_the_stick_takes_it_back_after_a_third_of_a_second() -> void:
	var f: StubFlight = _stub()
	var m: JetLandingMod = _mod(f)
	m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_true(m.engaged)
	# a flick shorter than 0.3 s is not a take-over
	f.input_override = {"pitch": 0.8}
	for i: int in 12:                       # 0.2 s
		m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_true(m.engaged, "0.2 s of stick: still flying")
	f.input_override = {}
	for i: int in 30:
		m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	f.input_override = {"roll": -0.9}
	for i: int in 24:                       # 0.4 s
		m.jet_input(f, {"autoland_key": true}, 1.0 / 60.0)
	assert_false(m.engaged, "0.4 s of stick takes it back")
	assert_eq(m.handbacks, 1)
	assert_true(m.status.contains("YOUR JET"), m.status)
	# the dead zone: a light touch does not count
	var f2: StubFlight = _stub()
	var m2: JetLandingMod = _mod(f2)
	m2.jet_input(f2, {"autoland_key": true}, 1.0 / 60.0)
	f2.input_override = {"roll": 0.2}
	for i: int in 120:
		m2.jet_input(f2, {"autoland_key": true}, 1.0 / 60.0)
	assert_true(m2.engaged, "a light touch is inside the dead zone")


func test_the_handback_time_does_not_depend_on_the_frame_rate() -> void:
	for hz: float in [30.0, 60.0, 144.0]:
		var f: StubFlight = _stub()
		var m: JetLandingMod = _mod(f)
		m.jet_input(f, {"autoland_key": true}, 1.0 / hz)
		f.input_override = {"pitch": 1.0}
		var t: float = 0.0
		while m.engaged and t < 2.0:
			m.jet_input(f, {"autoland_key": true}, 1.0 / hz)
			t += 1.0 / hz
		assert_between(t, 0.28, 0.4, "%d Hz: handed back after about 0.3 s (%.3f)" % [int(hz), t])
