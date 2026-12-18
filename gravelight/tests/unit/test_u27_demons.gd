extends GutTest
## UPDATE 27 (T-368, section 8): demons you can actually hit. The hit volume, the alive cap and wave size by level, the
## breather and the wave note, the missile kill, the target info, the co-op mirror's packing, the BEHIND YOU geometry.
## T-368b (the second pass): the pass loop in front of the pilot. FORM holds a slot ahead of a jet flying straight and
## of one in a steady turn; one attacker at a time on Easy; the run comes from ahead at the level's closing speed; no
## tail on Easy, at most one on the tail for at most its time on the others; a hit flinches without changing the line;
## a whole pass is the same at 30, 60 and 144 Hz.
## A world of its own (SubViewport, own_world_3d).

const DT: float = 1.0 / 60.0
const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _round_before: int
var _phase_before: GameState.Phase
var _level_before: Variant


func before_each() -> void:
	seed(11)
	GLSettings.values["gore"] = "off"
	_level_before = GLSettings.values.get("jet_assist_level", "easy")
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.player_ids = [PID]
	var ids: Array[int] = [PID]
	Economy.reset(ids)
	_round_before = RoundManager.current_round
	RoundManager.current_round = 30
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.strip = {"center": Vector3(0, 0, -100), "dir": Vector3(0, 0, -1), "length": 600.0, "width": 40.0}
	await get_tree().physics_frame


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	GLSettings.values["jet_assist_level"] = _level_before


func _dc() -> Dictionary:
	return GLData.table("jet")["demons"]


func _fly_at(pos: Vector3, fwd: Vector3, speed: float) -> JetFlight:
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = pos
	f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	f.s.speed = speed
	f.s.throttle = 0.7
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.7
	f.s.eng_n = [n, n]
	f.aim_dir = fwd.normalized()
	f.global_transform = Transform3D(f.s.basis, f.s.pos)
	return f


## A jet that is only a point: what a Nachtmahr asks of its flight.
func _stub(pos: Vector3, vel: Vector3) -> Node3D:
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node3D\nvar pos: Vector3\nvar v: Vector3\nvar hits: int = 0\nvar list: Array = []\nvar g: float = 1.0\nfunc demon_list() -> Array:\n\treturn list\nfunc target_g() -> float:\n\treturn g\nfunc is_hunted() -> bool:\n\treturn true\nfunc target_pos() -> Vector3:\n\treturn pos\nfunc target_fwd() -> Vector3:\n\treturn v.normalized()\nfunc target_vel() -> Vector3:\n\treturn v\nfunc take_damage(_a: float, _b: Node = null) -> void:\n\thits += 1\nfunc on_demon_killed(_d: Node) -> void:\n\tpass\nfunc ground_at(_p: Vector3) -> float:\n\treturn -1000.0\n"
	gs.reload()
	var n: Node3D = gs.new() as Node3D
	n.set("pos", pos)
	n.set("v", vel)
	_host.add_child(n)
	return n


func _demon(stub: Node3D, at: Vector3, st: int = Nachtmahr.St.FORM, over: Dictionary = {}) -> Nachtmahr:
	var d: Nachtmahr = Nachtmahr.new()
	var c: Dictionary = _dc().duplicate(true)
	c.merge(over, true)
	d.setup(stub, c, 1)
	if stub.get("list") is Array:
		(stub.get("list") as Array).append(d)
	d.manual = true
	_host.add_child(d)
	d.global_position = at
	d.state = st
	d.vel = Vector3(0, 0, -78.0)
	d.look_at(at + d.vel, Vector3.UP)
	return d


func test_the_numbers_moved_as_the_order_asks() -> void:
	var dc: Dictionary = _dc()
	assert_eq(dc["hit_radius"], {"easy": 8.0, "assisted": 6.5, "direct": 4.5}, "hit volume per level (was 2.4)")
	assert_false(dc.has("evade_s") or dc.has("jink_side"), "T-368b: no jink at all (a hit flinches, flinch_s)")
	assert_gt(float(dc["flinch_s"]), 0.0)
	for lv: String in ["easy", "assisted", "direct"]:
		assert_gte(float(dc["run_cap_s"][lv]), 2.5, "%s: a straight run of at least 2.5 s may be flown" % lv)
	assert_eq(dc["closing_mps"], {"easy": 60.0, "assisted": 80.0, "direct": 110.0}, "the brief's closing speeds")
	assert_eq(dc["form_m"], {"easy": 350.0, "assisted": 320.0, "direct": 280.0}, "the brief's slot distances")
	for lv: String in ["easy", "assisted", "direct"]:
		assert_eq(int(dc["attackers"][lv]), {"easy": 1, "assisted": 2, "direct": 3}[lv], "%s: attackers at once" % lv)
	assert_almost_eq(float(dc["tail_s"]["easy"]), 0.0, 0.001, "no tail on Easy")
	assert_eq(float(dc["tail_s"]["assisted"]), 6.0)
	assert_eq(float(dc["tail_s"]["direct"]), 9.0)
	assert_almost_eq(float(dc["tell_s"]), 0.6, 0.001, "the tell")
	assert_eq(dc["gap_s"], {"easy": 18.0, "assisted": 24.0, "direct": 30.0}, "the breather per level (T-368b: the lead released the 30 s pin)")
	assert_eq(int(dc["alive_cap"]["easy"]), 3)
	assert_eq(int(dc["alive_cap"]["assisted"]), 5)
	assert_eq(int(dc["alive_cap"]["direct"]), 8)
	assert_gt(float(dc["claw_damage"]), 0.0, "still dangerous: the claws stay")
	assert_gt(float(dc["bolt_damage"]), 0.0, "and the bolts")


func test_target_info_is_the_contract() -> void:
	var s: Node3D = _stub(Vector3.ZERO, Vector3(0, 0, -80))
	var d: Nachtmahr = _demon(s, Vector3(0, 0, 300))
	assert_true(d.is_in_group(JetTargets.GROUP))
	var inf: Dictionary = JetTargets.info(d)
	assert_eq(inf["kind"], &"demon")
	assert_almost_eq(float(inf["radius"]), float(JetAssist.pick(d.flight, _dc()["hit_radius"], 0.0)), 0.001, "the level's hit radius")
	assert_eq(inf["pos"], d.global_position, "pos is its centre")
	assert_eq(inf["vel"], d.vel, "vel its true velocity")
	assert_false(bool(inf["remote"]), "a simulated demon is not a mirror")


func test_a_round_4_m_off_the_centre_hits_and_10_m_misses() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 0.0)
	f.guns().cc["spread_deg"] = 0.0
	var gun: Vector3 = f.s.pos + f.s.basis * JetGunnery.gun_centre(f.guns().cc)
	var near: Nachtmahr = f.spawn_demon(gun + Vector3(3.8, -0.5, -250.0))
	near.manual = true
	near.vel = Vector3.ZERO
	for i: int in 6:
		f.fire_cannon_once()
	for i: int in 40:
		f.guns().tick(DT)
	assert_gt(f.guns().hits_demon, 0, "a round passing 3.8 m off the centre struck it (the old 2.4 m volume missed)")
	f.queue_free()
	var f2: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 0.0)
	f2.guns().cc["spread_deg"] = 0.0
	var gun2: Vector3 = f2.s.pos + f2.s.basis * JetGunnery.gun_centre(f2.guns().cc)
	var far: Nachtmahr = f2.spawn_demon(gun2 + Vector3(10.0, -0.5, -250.0))
	far.manual = true
	far.vel = Vector3.ZERO
	for i: int in 6:
		f2.fire_cannon_once()
	for i: int in 40:
		f2.guns().tick(DT)
	assert_eq(f2.guns().hits_demon, 0, "10 m off: still a miss")
	f2.queue_free()


func test_a_missile_kills_an_ordinary_demon_outright() -> void:
	var s: Node3D = _stub(Vector3.ZERO, Vector3(0, 0, -80))
	var d: Nachtmahr = _demon(s, Vector3(0, 0, 300))
	d.hp = 9999.0
	assert_true(d.take_hit(1.0, PID, &"missile"), "one Irrlicht, whatever its health")
	assert_false(d.is_alive())


## Steps the stub (a jet flying at `v`, turning at `turn` rad/s about the vertical) and the demons for `secs` s at
## `hz`; `each` (optional) is called after every frame with the elapsed time.
func _run(stub: Node3D, demons: Array, secs: float, hz: int, turn: float = 0.0, each: Callable = Callable()) -> void:
	var dt: float = 1.0 / float(hz)
	var t: float = 0.0
	for i: int in int(round(secs * float(hz))):
		var v: Vector3 = (stub.get("v") as Vector3).rotated(Vector3.UP, turn * dt)
		stub.set("v", v)
		stub.set("pos", (stub.get("pos") as Vector3) + v * dt)
		for d: Variant in demons:
			if is_instance_valid(d):
				(d as Nachtmahr).tick(dt)
		t += dt
		if each.is_valid():
			each.call(t)


func _slot_of(stub: Node3D, d: Nachtmahr) -> Vector3:
	var h: Vector3 = d._slot_h if d._slot_h != Vector3.ZERO else Nachtmahr._flat(stub.get("v"))
	# (T-374: the slot the demon flies, its offsets shrunk toward the nose line as Nachtmahr._step does; the full slot
	# put a demon sitting in it 0.75 x its random offset away, so the test passed or failed on the RNG's draw)
	var keep: float = float(d._lv("form_center_keep", 1.0))
	var cs: float = maxf(0.01, float(d.cfg.get("form_center_s", 3.0)))
	var shrink: float = lerpf(1.0, keep, clampf(maxf(d._in_slot_t, d._t - float(d.cfg.get("form_center_after_s", 3.0))) / cs, 0.0, 1.0))
	return d._slot(stub.get("pos"), h, h.cross(Vector3.UP), shrink)


func test_form_holds_a_slot_ahead_of_a_jet_flying_straight() -> void:
	GLSettings.values["jet_assist_level"] = "easy"
	var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
	var d: Nachtmahr = _demon(s, Vector3(150, 320, 80), Nachtmahr.St.FORM, {"form_hold_s": 999.0, "form_max_s": 999.0})
	_run(s, [d], 14.0, 60)
	assert_eq(d.state, Nachtmahr.St.FORM, "still forming (no run asked)")
	var slot: Vector3 = _slot_of(s, d)
	assert_lt(d.global_position.distance_to(slot), float(_dc()["form_tol_m"]), "in its slot (%.1f m off)" % d.global_position.distance_to(slot))
	var rel: Vector3 = d.global_position - (s.get("pos") as Vector3)
	assert_almost_eq(rel.dot(Vector3(0, 0, -1)), 350.0, 40.0, "350 m out ahead on Easy (%.0f)" % rel.dot(Vector3(0, 0, -1)))
	assert_lt((d.vel - (s.get("v") as Vector3)).length(), 5.0, "matching the jet's velocity: it hangs in the windscreen")
	assert_lt(rad_to_deg(Vector3(0, 0, -1).angle_to(rel)), 25.0, "well inside the windscreen")


func test_form_holds_a_slot_ahead_of_a_jet_in_a_steady_turn() -> void:
	GLSettings.values["jet_assist_level"] = "assisted"
	var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
	var d: Nachtmahr = _demon(s, Vector3(-150, 320, 60), Nachtmahr.St.FORM, {"form_hold_s": 999.0, "form_max_s": 999.0})
	var worst: Array = [0.0]
	_run(s, [d], 20.0, 60, 0.15, func(t: float) -> void:
		if t > 12.0:
			var rel: Vector3 = d.global_position - (s.get("pos") as Vector3)
			worst[0] = maxf(worst[0], rad_to_deg(Nachtmahr._flat(s.get("v")).angle_to(rel))))
	var rel2: Vector3 = d.global_position - (s.get("pos") as Vector3)
	assert_lt(worst[0], 50.0, "in a steady 0.15 rad/s turn it stays ahead (worst %.1f degrees off the heading)" % worst[0])
	assert_almost_eq(rel2.length(), 320.0, 110.0, "about its slot's distance (%.0f m)" % rel2.length())
	assert_lt(d.global_position.distance_to(_slot_of(s, d)), float(_dc()["form_tol_m"]) * 1.5, "close to its slot")


func test_one_attacker_at_a_time_on_easy_and_every_run_from_ahead() -> void:
	GLSettings.values["jet_assist_level"] = "easy"
	seed(4)
	var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
	var ds: Array = []
	for k: int in 3:
		ds.append(_demon(s, Vector3(-200.0 + 200.0 * k, 320, 40), Nachtmahr.St.FORM, {"bolt_damage": 0.0}))
	var most: Array = [0]
	var runs: Array = [0]
	var bad: Array = [0]
	var was: Dictionary = {}
	var tails: Array = [0]
	_run(s, ds, 60.0, 60, 0.0, func(_t: float) -> void:
		var busy: int = 0
		for d: Nachtmahr in ds:
			if d.state == Nachtmahr.St.TELL or d.state == Nachtmahr.St.RUN:
				busy += 1
			if d.state == Nachtmahr.St.TAIL:
				tails[0] += 1
			if d.state == Nachtmahr.St.RUN and was.get(d, -1) != Nachtmahr.St.RUN:
				runs[0] += 1
				var rel: Vector3 = d.global_position - (s.get("pos") as Vector3)
				if (s.get("v") as Vector3).normalized().dot(rel.normalized()) < cos(deg_to_rad(float(_dc()["run_cone_deg"]["easy"]))) - 0.02:
					bad[0] += 1
			was[d] = d.state
		most[0] = maxi(most[0], busy))
	assert_eq(most[0], 1, "Easy: never more than one in a tell or a run at once")
	assert_gte(runs[0], 4, "the loop came round: %d runs in 60 s" % runs[0])
	assert_eq(bad[0], 0, "every run began ahead of the jet, inside the run cone")
	assert_eq(tails[0], 0, "no tail on Easy")


func test_the_run_closes_at_the_levels_speed_and_the_tell_comes_first() -> void:
	for lv: String in ["easy", "direct"]:
		GLSettings.values["jet_assist_level"] = lv
		seed(2)
		var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
		var d: Nachtmahr = _demon(s, Vector3(40, 310, -350), Nachtmahr.St.FORM, {"bolt_damage": 0.0})
		d.vel = Vector3(0, 0, -90)
		d._in_slot_t = 99.0
		_run(s, [d], 0.1, 60)
		assert_eq(d.state, Nachtmahr.St.TELL, "%s: the tell first" % lv)
		_run(s, [d], float(_dc()["tell_s"]) + 0.05, 60)
		assert_eq(d.state, Nachtmahr.St.RUN, "%s: then the run" % lv)
		_run(s, [d], 1.0, 60)
		var rel: Vector3 = d.global_position - (s.get("pos") as Vector3)
		var closing: float = -(d.vel - (s.get("v") as Vector3)).dot(rel.normalized())
		var want: float = float(_dc()["closing_mps"][lv])
		assert_almost_eq(closing, want, want * 0.08, "%s: closing at %.0f m/s (want %.0f)" % [lv, closing, want])
		d.free()
		s.free()


func test_no_tail_on_easy_and_one_at_most_for_its_time_on_the_others() -> void:
	for lv: String in ["assisted", "direct"]:
		GLSettings.values["jet_assist_level"] = lv
		seed(9)
		var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
		var ds: Array = []
		for k: int in 3:
			ds.append(_demon(s, Vector3(-200.0 + 200.0 * k, 320, 40), Nachtmahr.St.FORM, {"tail_chance": {"assisted": 1.0, "direct": 1.0}, "bolt_damage": 0.0}))
		var most: Array = [0]
		var longest: Array = [0.0]
		var seen: Array = [0]
		_run(s, ds, 90.0, 60, 0.0, func(_t: float) -> void:
			var n: int = 0
			for d: Nachtmahr in ds:
				if d.state == Nachtmahr.St.TAIL:
					n += 1
					seen[0] += 1
					longest[0] = maxf(longest[0], d.tail_time)
			most[0] = maxi(most[0], n))
		var lim: float = float(_dc()["tail_s"][lv])
		assert_gt(seen[0], 0, "%s: a demon does sit on the tail" % lv)
		assert_eq(most[0], 1, "%s: never more than one on the tail" % lv)
		assert_lt(longest[0], lim + 0.05, "%s: for at most %.0f s (%.2f)" % [lv, lim, longest[0]])
		for d: Nachtmahr in ds:
			d.free()
		s.free()
	# a hard break turn shakes it off
	GLSettings.values["jet_assist_level"] = "direct"
	var s2: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
	var t2: Nachtmahr = _demon(s2, Vector3(0, 303, 26), Nachtmahr.St.TAIL, {"bolt_damage": 0.0})
	t2.vel = Vector3(0, 0, -90)
	s2.set("g", 4.0)
	_run(s2, [t2], float(_dc()["tail_break_s"]) + 0.1, 60)
	assert_eq(t2.state, Nachtmahr.St.BREAK, "a %.0f G break turn for %.1f s: it overshoots" % [4.0, float(_dc()["tail_break_s"])])


func test_a_hit_flinches_it_and_keeps_its_line() -> void:
	GLSettings.values["jet_assist_level"] = "easy"
	var ends: Array = []
	for hit: bool in [false, true]:
		seed(21)
		AudioDirector._last_pick.clear()   # T-376: the screech is a real sound now; its no-repeat pick draws from the global RNG by its own history
		var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
		var d: Nachtmahr = _demon(s, Vector3(30, 310, -340), Nachtmahr.St.FORM, {"bolt_damage": 0.0})
		d.vel = Vector3(0, 0, -90)
		d._in_slot_t = 99.0
		_run(s, [d], 1.2, 60)
		assert_eq(d.state, Nachtmahr.St.RUN)
		if hit:
			assert_false(d.take_hit(10.0, PID, &"cannon"))
			assert_gt(d._flinch, 0.0, "it flinches")
			assert_eq(d.state, Nachtmahr.St.RUN, "and stays in its run")
		_run(s, [d], 1.5, 60)
		ends.append(d.global_position)
		d.free()
		s.free()
	assert_lt((ends[0] as Vector3).distance_to(ends[1]), 0.01, "hit or not, the same line (%.3f m)" % (ends[0] as Vector3).distance_to(ends[1]))


func test_alive_cap_and_wave_size_follow_the_level() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 300, 0), Vector3(0, 0, -1), 85.0)
	var cap: Dictionary = {"easy": 3, "assisted": 5, "direct": 8}
	for lv: String in cap.keys():
		GLSettings.values["jet_assist_level"] = lv
		f.assist_level = StringName(lv)
		assert_eq(f.demon_alive_cap(), cap[lv], "%s: at most %d alive" % [lv, cap[lv]])
	GLSettings.values["jet_assist_level"] = "easy"
	f.assist_level = &"easy"
	f.spawn_wave()
	assert_eq(f.demons.size(), 2, "Easy: a wave is two, though the round would send six")
	f.spawn_wave()
	assert_eq(f.demons.size(), 3, "Easy: never more than three alive")
	GLSettings.values["jet_assist_level"] = "direct"
	f.assist_level = &"direct"
	f._clear_demons()
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.free()
	f.spawn_wave()
	assert_eq(f.demons.size(), 6, "Direct: the full wave of six")
	f.queue_free()


func test_the_breather_and_the_wave_clear_note() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 300, 0), Vector3(0, 0, -1), 85.0)
	GLSettings.values["jet_assist_level"] = "easy"
	f.assist_level = &"easy"
	f.demons_enabled = true
	f.airborne_t = 30.0
	f._demon_waves(DT)   # the first wave
	assert_eq(f.waves, 1)
	assert_true(f._wave_live)
	for d: Variant in f.demons:
		(d as Nachtmahr).take_hit(99999.0, PID, &"missile")
	f._demon_waves(DT)
	assert_false(f._wave_live, "the wave is down")
	var steps: int = 0
	while f.waves < 2 and steps < 4000:
		f._demon_waves(DT)
		steps += 1
	var gap: float = float(_dc()["gap_s"]["easy"])
	assert_almost_eq(float(steps) * DT, gap, 0.5, "the next wave after the %.0f s breather (%.2f s)" % [gap, steps * DT])
	f.queue_free()


func test_a_whole_pass_is_the_same_at_30_60_and_144_hz() -> void:
	GLSettings.values["jet_assist_level"] = "assisted"
	var ends: Array = []
	var states: Array = []
	for hz: int in [30, 60, 144]:
		seed(5)
		var s: Node3D = _stub(Vector3(0, 300, 0), Vector3(0, 0, -90))
		var d: Nachtmahr = _demon(s, Vector3(60, 310, -300), Nachtmahr.St.FORM, {"bolt_damage": 0.0})
		d.vel = Vector3(0, 0, -90)
		var seq: Array = []
		var times: Array = []
		_run(s, [d], 16.0, hz, 0.0, func(t: float) -> void:
			if seq.is_empty() or seq[-1] != d.state:
				seq.append(d.state)
				times.append(snappedf(t, 0.01)))
		gut.p("%d Hz: states %s at %s" % [hz, str(seq), str(times)])
		ends.append(d.global_position)
		states.append(seq)
		d.free()
		s.free()
	assert_true((states[1] as Array).has(Nachtmahr.St.RUN) and (states[1] as Array).has(Nachtmahr.St.BREAK), "a whole pass: %s" % str(states[1]))
	assert_eq(states[0], states[1], "30 Hz flew the same states")
	assert_eq(states[2], states[1], "144 Hz flew the same states")
	assert_lt((ends[0] as Vector3).distance_to(ends[1]), 3.0, "30 Hz vs 60 Hz: %.2f m" % (ends[0] as Vector3).distance_to(ends[1]))
	assert_lt((ends[2] as Vector3).distance_to(ends[1]), 3.0, "144 Hz vs 60 Hz: %.2f m" % (ends[2] as Vector3).distance_to(ends[1]))


func test_the_mirror_packs_small_and_rebuilds_a_remote_target() -> void:
	var s: Node3D = _stub(Vector3.ZERO, Vector3(0, 0, -80))
	var d: Nachtmahr = _demon(s, Vector3(12.3456, 300.1234, -50.0))
	d.name = "Demon_2_1"
	var snap: Array = DemonMirror.pack([d])
	assert_eq(snap.size(), 1)
	assert_true(DemonMirror.valid(snap[0]), "well formed")
	assert_eq((snap[0] as Array).size(), 5, "name, position, velocity, state, health")
	assert_false(DemonMirror.valid(["x"]), "a short entry is refused")
	assert_false(DemonMirror.valid(["Demon_x", Vector3(INF, 0, 0), Vector3.ZERO, 0, 1.0]), "so is a non-finite one")
	d.free()
	var made: Array = DemonMirror.apply(_host, 2, snap, _dc(), 5.0)
	assert_eq(made.size(), 1)
	var m: Nachtmahr = made[0]
	assert_true(m.remote and m.is_in_group(JetTargets.GROUP), "a remote jet_target")
	assert_eq(String(m.name), "Demon_2_1", "the same name as its owner's")
	assert_true(bool(JetTargets.info(m)["remote"]), "its info says remote")
	assert_almost_eq(m.global_position.y, 300.12, 0.01)
	assert_false(JetTargets.hit(m, 9999.0, PID, &"cannon"), "a hit on a mirror is not applied here")
	assert_true(m.is_alive(), "it waits for its owner's word")
	DemonMirror.gone(_host, "Demon_2_1", true)
	assert_false(m.is_alive(), "the owner's word: down")
	var bad: Array = DemonMirror.apply(_host, 2, [["Evil", Vector3.ZERO, Vector3.ZERO, 0, 1.0]], _dc(), 5.0)
	assert_eq(bad.size(), 0, "only Demon_ names make a node")


func test_a_mirror_follows_its_owners_snapshots_at_any_frame_rate() -> void:
	var ends: Array = []
	for hz: int in [30, 60, 144]:
		var m: Nachtmahr = Nachtmahr.new()
		m.remote = true
		m.cfg = _dc()
		m.manual = true
		_host.add_child(m)
		m.global_position = Vector3(0, 200, 0)
		m.apply_snapshot(Vector3(0, 200, 0), Vector3(0, 0, -80), Nachtmahr.St.FORM, 1.0, Time.get_ticks_msec() / 1000.0)
		var dt: float = 1.0 / float(hz)
		for i: int in int(2.0 * hz):
			m.tick(dt)
		ends.append(m.global_position)
		m.free()
	assert_lt((ends[0] as Vector3).distance_to(ends[1]), 3.0, "30 vs 60 Hz")
	assert_lt((ends[2] as Vector3).distance_to(ends[1]), 3.0, "144 vs 60 Hz")
	assert_almost_eq((ends[1] as Vector3).z, -160.0, 12.0, "it flew on at the owner's velocity (eased)")


func test_behind_you_geometry() -> void:
	assert_true(DemonWarning.behind(Vector3(0, 0, 60), 110.0, 75.0), "dead astern, 60 m")
	assert_true(DemonWarning.behind(Vector3(30, 10, 60), 110.0, 75.0), "astern and to the side")
	assert_false(DemonWarning.behind(Vector3(0, 0, -60), 110.0, 75.0), "ahead is not behind")
	assert_false(DemonWarning.behind(Vector3(0, 0, 300), 110.0, 75.0), "too far to matter")
	assert_false(DemonWarning.behind(Vector3(90, 0, 10), 110.0, 75.0), "abeam is not on the tail")
	assert_gt(DemonWarning.bearing_of(Vector3(40, 0, 40)), 0.0, "right of the tail is positive")


func test_late_round_assist_reduces_shots_without_changing_direct() -> void:
	var stub := _stub(Vector3.UP * 200, Vector3.FORWARD * 80)
	var demon := _demon(stub, Vector3(0, 200, -100))
	for level in ["easy", "assisted", "direct"]:
		GLSettings.values["jet_assist_level"] = level
		demon.setup(stub, _dc(), 24)
		assert_eq(demon.hp, float({"easy": 152, "assisted": 318, "direct": 456}[level]))
		assert_eq(demon.jet_target_info().radius, {"easy": 8.0, "assisted": 6.5, "direct": 4.5}[level])
