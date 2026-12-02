extends GutTest
## T-333 (UPDATE 23 §3): the Ho 229's airframe damage by parts (JetDamage, jet_damage.gd): each part's states and
## what they write onto the flight model's State, the sum is JetFlight.health, the turnaround / a repair clears them,
## which part a hit takes, a fire's rules; and JetSound hears an engine that is out.

const DT: float = 1.0 / 60.0

var _t: Dictionary


var _level_before: Variant


func before_each() -> void:
	_t = GLData.table("jet")
	_level_before = GLSettings.values.get("jet_assist_level")
	GLSettings.values["jet_assist_level"] = "assisted"   # (UPDATE 27, T-363: these pin UPDATE 23's flight, which is the Assisted level)


func after_each() -> void:
	GLSettings.values["jet_assist_level"] = _level_before


func _fresh() -> Array:
	var d: JetDamage = JetDamage.new(_t)
	var s: JetRules.State = JetRules.State.new()
	d.apply(s)
	return [d, s]


func test_parts_add_up_to_the_airframe() -> void:
	var d: JetDamage = JetDamage.new(_t)
	assert_almost_eq(d.total(), float(_t["health"]["max"]), 0.01, "the parts add up to health.max")
	for p: String in JetDamage.PARTS:
		assert_gt(float(d.max_pts[p]), 0.0, "%s has points" % p)
		assert_eq(d.frac(p), 1.0)
	assert_true(_t.has("damage") and (_t["damage"] as Dictionary).has("parts"), "jet.json damage.parts")


func test_engine_smoke_fire_out() -> void:
	var r: Array = _fresh()
	var d: JetDamage = r[0]
	var s: JetRules.State = r[1]
	var m: float = float(d.max_pts["engine_r"])
	assert_eq(d.engine_level(1), 0, "fine")
	d.hit(m * 0.4, "engine_r")
	d.apply(s)
	assert_eq(d.engine_level(1), 1, "under engine_smoke: smoke")
	assert_true(bool(s.eng_ok[1]), "a smoking engine still runs")
	d.hit(m * 0.35, "engine_r")
	d.apply(s)
	assert_eq(d.engine_level(1), 2, "under engine_fire: on fire")
	assert_true(bool(d.burning[1]))
	assert_true(bool(s.eng_ok[1]), "a burning engine still runs (until it burns out)")
	d.hit(m, "engine_r")
	d.apply(s)
	assert_eq(d.engine_level(1), 3, "no points: out")
	assert_false(bool(s.eng_ok[1]), "out: State.eng_ok false (the model winds it down and yaws toward it)")
	assert_true(bool(s.eng_ok[0]), "the other engine runs")
	assert_eq(d.model_state()["engine_r"], 3, "the model draws it out")
	assert_eq(d.model_state()["engine_l"], 0)


func test_a_fire_burns_out_with_fuel_and_goes_out_shut_down() -> void:
	var r: Array = _fresh()
	var d: JetDamage = r[0]
	var s: JetRules.State = r[1]
	d.set_frac("engine_l", 0.25)
	d.burning[0] = true
	var wing0: float = d.frac("wing_l")
	var hp0: float = d.total()
	var t: float = 0.0
	while d.engine_level(0) != 3 and t < 30.0:
		d.tick(DT, true)
		t += DT
	assert_eq(d.engine_level(0), 3, "with fuel reaching it the fire eats the engine: out (%.1f s)" % t)
	assert_false(bool(d.burning[0]), "and the fire with it")
	assert_lt(d.total(), hp0, "a fire keeps hurting the airframe")
	assert_lt(d.frac("wing_l"), wing0, "and scorches the wing beside it")
	d.apply(s)
	assert_false(bool(s.eng_ok[0]))
	# shut down: it goes out after fire_out_s and the engine keeps what it had
	var r2: Array = _fresh()
	var d2: JetDamage = r2[0]
	d2.set_frac("engine_r", 0.25)
	d2.burning[1] = true
	var left: float = float(d2.pts["engine_r"])
	var out_s: float = float(_t["damage"].get("fire_out_s", 4.0))
	t = 0.0
	while bool(d2.burning[1]) and t < out_s + 2.0:
		d2.tick(DT, false)
		t += DT
	assert_false(bool(d2.burning[1]), "the engines shut down: the fire goes out")
	assert_almost_eq(t, out_s, 0.1, "after fire_out_s")
	assert_eq(float(d2.pts["engine_r"]), left, "the engine kept its points")
	assert_eq(d2.engine_level(1), 1, "smoking, not burning")
	d2.hit(1.0, "engine_r")
	assert_eq(d2.engine_level(1), 2, "a hit into the damaged engine sets it alight again")


func test_wings_controls_tank_gear() -> void:
	var r: Array = _fresh()
	var d: JetDamage = r[0]
	var s: JetRules.State = r[1]
	d.set_frac("wing_l", 0.25)
	d.set_frac("controls", 0.5)
	d.set_frac("fuel", 0.6)
	d.apply(s)
	var dc: Dictionary = _t["damage"]
	assert_almost_eq(s.wing_loss_l, 0.75 * float(dc["wing_loss_max"]), 0.001, "a torn wing: lift lost in proportion")
	assert_eq(s.wing_loss_r, 0.0, "the other wing is whole")
	assert_almost_eq(s.control_loss, 0.5 * float(dc["control_loss_max"]), 0.001, "the controls: sluggish")
	assert_almost_eq(s.fuel_leak, 0.4 * float(dc["leak_max"]), 0.001, "a holed tank leaks")
	assert_true(bool(d.model_state()["fuel_leak"]), "the model draws the leak")
	assert_almost_eq(float(d.model_state()["wing_l"]), 0.75, 0.001, "and the torn wing")
	# a first hit on the tank already leaks
	var r2: Array = _fresh()
	var d2: JetDamage = r2[0]
	var s2: JetRules.State = r2[1]
	d2.hit(1.0, "fuel")
	d2.apply(s2)
	assert_gt(s2.fuel_leak, 0.0, "one hit on the tank: a leak")
	# the gear: torn off at 0 in the air (as FlightModel does it), not on the ground
	s.on_ground = false
	s.gear_down = true
	s.gear_pos = 1.0
	d.set_frac("gear", 0.0)
	d.apply(s)
	assert_true(s.gear_broken, "no gear points in the air: the gear is torn off")
	assert_eq(s.gear_pos, 0.0)


func test_the_model_feels_it() -> void:
	# a torn left wing rolls the airframe left; one engine out yaws it toward that engine (FlightModel obeys the State)
	var c: FlightModel.Cfg = JetRules.cfg(_t)
	var r: Array = _fresh()
	var d: JetDamage = r[0]
	var s: JetRules.State = r[1]
	s.on_ground = false
	s.pos = Vector3(0, 300, 0)
	s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	FlightModel.trim_level(s, 85.0, c)
	s.throttle = 0.7
	s.eng_n = [0.79, 0.79]
	s.gear_down = false
	s.gear_pos = 0.0
	d.set_frac("wing_l", 0.0)
	d.apply(s)
	for i: int in 60:
		FlightModel.step_air(s, {"pitch": 0.0, "roll": 0.0, "yaw": 0.0}, DT, c)
	assert_lt(JetRules.bank_angle(s.basis), -0.02, "the wing gone: it rolls toward it")


func test_sum_is_health_and_the_old_end() -> void:
	var d: JetDamage = JetDamage.new(_t)
	d.hit(10.0, "engine_l")
	d.hit(7.0, "wing_r")
	d.hit(5.0, "all")
	assert_almost_eq(d.total(), float(_t["health"]["max"]) - 22.0, 0.01, "every point taken comes off the sum")
	# past a part's last point it spills onto the others, so the sum still reaches 0
	var d2: JetDamage = JetDamage.new(_t)
	d2.hit(500.0, "gear")
	assert_almost_eq(d2.total(), 0.0, 0.01, "a hit bigger than the airframe takes everything")
	var d3: JetDamage = JetDamage.new(_t)
	d3.hit(30.0, "controls")
	assert_eq(d3.frac("controls"), 0.0, "the controls are gone")
	assert_almost_eq(d3.total(), float(_t["health"]["max"]) - 30.0, 0.01, "and the rest spilled onto the parts standing")


func test_set_total_and_repair() -> void:
	var d: JetDamage = JetDamage.new(_t)
	var s: JetRules.State = JetRules.State.new()
	d.set_frac("engine_l", 0.0)
	d.set_frac("wing_r", 0.2)
	d.apply(s)
	assert_false(bool(s.eng_ok[0]))
	d.set_total(40.0)
	assert_almost_eq(d.total(), 40.0, 0.01, "health = 40 brings the parts to 40")
	d.set_total(100.0)
	d.apply(s)
	assert_almost_eq(d.total(), 100.0, 0.01, "health = full is a repair")
	assert_true(bool(s.eng_ok[0]) and bool(s.eng_ok[1]), "the engines back")
	assert_eq(s.wing_loss_r, 0.0)
	assert_eq(d.engine_level(0), 0)


func test_which_part_a_hit_takes() -> void:
	var d: JetDamage = JetDamage.new(_t)
	# a claw from behind on the right: mostly the right engine
	var eng: int = 0
	for i: int in 100:
		if d.part_for(Vector3(3.0, 1.0, 12.0), &"claw", float(i) / 100.0) == "engine_r":
			eng += 1
	assert_almost_eq(eng, int(round(float(_t["damage"]["claw_engine"]) * 100.0)), 1, "a claw from behind favours the engine on its side")
	assert_eq(d.part_for(Vector3(-3.0, 1.0, 12.0), &"claw", 0.99), "wing_l", "else that side's wing")
	assert_eq(d.part_for(Vector3(-2.0, 1.0, -15.0), &"claw", 0.1), "wing_l", "from ahead: the wing")
	assert_eq(d.part_for(Vector3(-2.0, 1.0, -15.0), &"claw", 0.95), "controls", "or the controls")
	assert_eq(d.part_for(Vector3(6.0, 1.4, 1.0), &"bolt", 0.3), "wing_r", "a bolt out on the wing: that wing")
	assert_eq(d.part_for(Vector3(-1.2, 1.4, 2.5), &"bolt", 0.3), "engine_l", "aft in the centre section: that engine")
	assert_true(d.part_for(Vector3(0.3, 1.4, -2.0), &"bolt", 0.3) in ["controls", "fuel"], "forward: the controls or the tank")


func test_the_models_own_damage_goes_where_it_came_from() -> void:
	var c: FlightModel.Cfg = JetRules.cfg(_t)
	var d: JetDamage = JetDamage.new(_t)
	var s: JetRules.State = JetRules.State.new()
	s.on_ground = false
	s.gear_pos = 0.0
	s.vel = Vector3(0, 0, -90)
	s.g_load = c.g_overstress + 1.0
	assert_eq(d.part_for_model(s, c), "wings", "over-G: the wings")
	s.g_load = 1.0
	s.vel = Vector3(0, 0, -(c.vne + 10.0))
	assert_eq(d.part_for_model(s, c), "controls", "overspeed: the controls")
	s.vel = Vector3(0, 0, -(c.gear_limit + 10.0))
	s.gear_pos = 1.0
	assert_eq(d.part_for_model(s, c), "gear", "the gear in the wind: the gear")
	s.on_ground = true
	assert_eq(d.part_for_model(s, c), "gear", "a hard landing: the gear")
	d.hit_model(10.0, "wings")
	assert_almost_eq(d.frac("wing_l"), d.frac("wing_r"), 0.001, "over-G hurts both wings alike")
	assert_lt(d.frac("wing_l"), 1.0)


func test_a_flight_routes_its_damage_through_the_parts() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var host: Node3D = Node3D.new()
	vp.add_child(host)
	var p: Player = Player.new()
	p.player_id = 1
	p.bot_driven = true
	host.add_child(p)
	var af: JetStandIn = JetStandIn.new()
	host.add_child(af)
	await get_tree().physics_frame
	var f: JetFlight = JetFlight.spawn_local(p, af, null)
	f.manual = true
	f.demons_enabled = false
	assert_almost_eq(f.health, float(_t["health"]["max"]), 0.01, "a fresh flight starts whole")
	assert_true(bool(f.s.eng_ok[0]) and bool(f.s.eng_ok[1]))
	f.phase = JetFlight.Phase.AIR
	f.s.on_ground = false
	f.s.pos = Vector3(0, 200, 0)
	# a claw from right behind the right engine
	f.s.basis = Basis.IDENTITY
	var d: Nachtmahr = f.spawn_demon(f.s.pos + Vector3(2.0, 1.0, 10.0))
	d.manual = true
	d.global_position = f.s.pos + Vector3(2.0, 1.0, 10.0)
	var hp0: float = f.health
	seed(3)
	f.take_damage(8.0, d)
	assert_almost_eq(f.health, hp0 - 8.0, 0.01, "health is the parts' sum")
	var hit_part: String = ""
	for part: String in JetDamage.PARTS:
		if f.damage.frac(part) < 1.0:
			hit_part = part
	assert_true(hit_part in ["engine_r", "wing_r"], "a claw from behind right took the right engine or wing (%s)" % hit_part)
	f.health = 100.0
	assert_almost_eq(f.health, 100.0, 0.01, "setting health = full repairs")
	f.repair_all()
	for part2: String in JetDamage.PARTS:
		assert_eq(f.damage.frac(part2), 1.0)
	assert_eq(f.damage_state()["engine_l"], 0)
	d.queue_free()
	f.queue_free()


func test_an_engine_out_is_heard() -> void:
	var snd: JetSound = JetSound.new(false)
	var both: Dictionary = snd.levels({"spool_l": 0.8, "spool_r": 0.8, "speed": 85.0, "idle": 0.3})
	var one: Dictionary = snd.levels({"spool_l": 0.8, "spool_r": 0.0, "speed": 85.0, "idle": 0.3})
	assert_gt(float(both["whine_r"][0]), -40.0, "a running engine whines")
	assert_eq(float(one["whine_r"][0]), JetSound.SILENT, "an engine out is silent on its side")
	assert_eq(float(one["whine_l"][0]), float(both["whine_l"][0]), "the other one is heard as before")
	assert_gt(float(both["whine_l"][1]), float(snd.levels({"spool_l": 0.35, "spool_r": 0.35, "speed": 85.0, "idle": 0.3})["whine_l"][1]), "the whine's pitch follows the spool")
	var fire: Dictionary = snd.levels({"spool_l": 0.8, "spool_r": 0.8, "fire_r": true, "speed": 85.0})
	assert_gt(float(fire["fire_r"][0]), JetSound.SILENT, "a burning engine crackles")
	snd.free()
