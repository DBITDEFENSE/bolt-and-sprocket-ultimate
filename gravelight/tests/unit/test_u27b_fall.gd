extends GutTest
## UPDATE 27b (T-376): the fall (FallDemons, Parachute, JetBailoutMod; data/gravelight/jet_bailout.json), in a world
## of its own (a SubViewport with own_world_3d: a 4 km flat floor) with a bot-driven pilot (the body's own tick out of
## the way; the canopy works the gun for a script). The fall is stepped by hand (FallDemons.advance), many steps a
## physics frame.

const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _level_before: Variant
var _phase_before: GameState.Phase
var _cues_before: Variant


func before_each() -> void:
	seed(11)
	_level_before = GLSettings.values.get("jet_assist_level")
	_cues_before = GLSettings.values.get("fall_cues")
	GLSettings.values["gore"] = "off"
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.player_ids = [PID]
	var ids: Array[int] = [PID]
	Economy.reset(ids)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_host.add_child(_p)
	await get_tree().physics_frame


func after_each() -> void:
	GLSettings.values["jet_assist_level"] = _level_before
	if _cues_before == null:
		GLSettings.values.erase("fall_cues")
	else:
		GLSettings.values["fall_cues"] = _cues_before
	GameState.phase = _phase_before


## A fall from `h` m on `level` (seeded), demons on or off.
func _fall(h: float, level: String, demons: bool = true, sd: int = 5) -> FallDemons:
	GLSettings.values["jet_assist_level"] = level
	_p.hp = _p.max_hp
	var c: Parachute = Parachute.drop(_p, Vector3(0, h, 0), Vector3.ZERO)
	FallDemons.seed_next = sd
	var fd: FallDemons = FallDemons.begin(c, _p, null)
	fd.manual = true
	fd.demons_on = demons
	return fd


## Steps `fd` `seconds` at `dt` (or to its end), calling `each` (if valid) once per step with the director.
func _run(fd: FallDemons, seconds: float, dt: float = 1.0 / 60.0, each: Callable = Callable()) -> void:
	var n: int = int(ceil(seconds / dt))
	var i: int = 0
	while i < n and is_instance_valid(fd) and fd.stage != FallDemons.Stage.DONE:
		await get_tree().physics_frame
		for k: int in 240:
			if i >= n or not is_instance_valid(fd) or fd.stage == FallDemons.Stage.DONE:
				break
			if each.is_valid():
				each.call(fd)
			fd.advance(dt)
			i += 1


func _demon_of(fd: FallDemons) -> Nachtmahr:
	for v: Variant in fd.demons:
		if is_instance_valid(v) and (v as Nachtmahr).is_alive():
			return v
	return null


# ------------------------------------------------------------------ the length and the sink

func test_the_length_follows_the_height() -> void:
	var lc: Dictionary = (GLData.table("jet_bailout") as Dictionary)["length"]
	for h: float in [250.0, 400.0, 600.0, 900.0, 1200.0]:
		var secs: float = h / Parachute.sink_for(h, lc)
		assert_between(secs, 44.9, 90.1, "a bail at %.0f m lasts 45 to 90 s (%.1f s)" % [h, secs])
	assert_almost_eq(Parachute.sink_for(80.0, lc), float(lc["sink_min"]), 0.001, "a low bail sinks at the floor: short and brutal")
	assert_lt(80.0 / Parachute.sink_for(80.0, lc), 20.0, "80 m is under 20 s")
	assert_gt(Parachute.sink_for(600.0, lc), Parachute.sink_for(400.0, lc), "higher sinks faster")


func test_the_sink_by_canopy_health() -> void:
	var fd: FallDemons = _fall(400.0, "assisted", false)
	var c: Parachute = fd.chute
	var whole: float = c.sink_now()
	c.tear(0.5, 3)
	var half: float = c.sink_now()
	var mult: float = float(((GLData.table("jet_bailout") as Dictionary)["canopy"] as Dictionary)["tear_sink_mult"])
	assert_almost_eq(half / whole, 1.0 + mult * 0.5, 0.001, "a half canopy sinks faster by tear_sink_mult")
	assert_eq(c.torn.size(), 1, "a panel is open")
	assert_lt(c.sink_now(5.0), half, "it still flares near the ground, less than a whole one")
	c.canopy = 1.0
	assert_almost_eq(c.sink_now(5.0), 3.0, 0.001, "a whole canopy flares to flare_sink")


func test_the_plain_canopy_is_unchanged() -> void:
	var c: Parachute = Parachute.drop(_p, Vector3(0, 60, 0), Vector3.ZERO)
	c.manual = true
	assert_true("aim_override" in c and "fire_override" in c, "the contract's doors are there")
	assert_null(c.fall, "no director without a jet's bail")
	for i: int in 300:
		c.step(1.0 / 60.0)
	assert_almost_eq(c.vel.y, -4.5, 0.01, "jet.json's sink under the plain canopy")
	assert_eq(get_tree().get_nodes_in_group(&"nachtmahr").size(), 0, "and no demons")


# ------------------------------------------------------------------ the stages

func test_the_stages_and_their_times() -> void:
	var fd: FallDemons = _fall(400.0, "easy")
	var hp0: float = _p.hp
	var r: Dictionary = {"open": -1.0, "quiet_end": -1.0, "dive": -1.0, "hurt": false}
	await _run(fd, 30.0, 1.0 / 60.0, func(f: FallDemons) -> void:
		if f.stage == FallDemons.Stage.QUIET and float(r["open"]) < 0.0:
			r["open"] = f.t
		if f.stage == FallDemons.Stage.HUNT and float(r["quiet_end"]) < 0.0:
			r["quiet_end"] = f.t
		if f.stage == FallDemons.Stage.QUIET and _p.hp < hp0:
			r["hurt"] = true
		if float(r["dive"]) < 0.0 and int(f.stats["dives"]) > 0:
			r["dive"] = f.t)
	var opened_at: float = r["open"]
	var quiet_end: float = r["quiet_end"]
	var first_dive: float = r["dive"]
	var hurt_in_quiet: bool = r["hurt"]
	assert_almost_eq(opened_at, 1.6, 0.05, "the free fall lasts free_fall_s, then the canopy opens")
	assert_almost_eq(quiet_end - opened_at, 6.0, 0.05, "the quiet lasts quiet_s at 400 m")
	assert_false(hurt_in_quiet, "nothing attacks in the quiet")
	assert_gt(first_dive, quiet_end, "the first dive after the quiet")
	assert_lt(first_dive - quiet_end, 6.0, "and soon after it")


func test_one_or_two_attack_at_once_by_level() -> void:
	for lv: String in ["easy", "assisted"]:
		var fd: FallDemons = _fall(600.0, lv, true, 21)
		var most: Array = [0]
		await _run(fd, 40.0, 1.0 / 60.0, func(f: FallDemons) -> void:
			var busy: int = 0
			for v: Variant in f.demons:
				var m: FallDemons.Dm = f._dm.get(v, null)
				if m != null and m.mode in [FallDemons.Dv.SILENCE, FallDemons.Dv.TELL, FallDemons.Dv.DIVE, FallDemons.Dv.LATCH]:
					busy += 1
			most[0] = maxi(most[0], busy))
		var want: int = 1 if lv == "easy" else 2
		assert_eq(int(most[0]), want, "%s: %d at once" % [lv, want])
		if is_instance_valid(fd):
			fd.chute.queue_free()
		await get_tree().physics_frame


# ------------------------------------------------------------------ the three outcomes and the latch

func test_outcome_rolls_follow_the_weights() -> void:
	assert_eq(FallDemons.roll_outcome([0.65, 0.3, 0.05], 0.1), FallDemons.Out.CLAWS)
	assert_eq(FallDemons.roll_outcome([0.65, 0.3, 0.05], 0.7), FallDemons.Out.CANOPY)
	assert_eq(FallDemons.roll_outcome([0.65, 0.3, 0.05], 0.97), FallDemons.Out.LATCH)
	assert_eq(FallDemons.roll_outcome([0.0, 0.0, 0.0], 0.5), FallDemons.Out.CLAWS)


## Puts the fall in its hunt with one demon diving from 10 m with outcome `out`.
func _dive_now(fd: FallDemons, out: int) -> Nachtmahr:
	await _run(fd, 9.0)
	fd._gap_t = 999.0
	var d: Nachtmahr = _demon_of(fd)
	if d == null:
		d = fd.spawn(30.0)
	var m: FallDemons.Dm = fd._dm[d]
	d.set_sim(fd.pilot_pos() + Vector3(10, 0, 0), Vector3.ZERO)
	d.global_position = d.sim_pos()
	m.outcome = out
	fd._go(d, m, FallDemons.Dv.DIVE)
	return d


func test_claws_hurt_and_throw_the_view() -> void:
	var fd: FallDemons = _fall(500.0, "assisted")
	await _dive_now(fd, FallDemons.Out.CLAWS)
	var hp0: float = _p.hp
	await _run(fd, 2.0)
	assert_eq(int(fd.stats["claws"]), 1, "the claws got through")
	assert_almost_eq(hp0 - _p.hp, 0.18 * _p.max_hp, 0.5, "claw_frac of max health")
	assert_ne(_p.carry_roll, 0.0, "the view is thrown")


func test_the_canopy_tears() -> void:
	var fd: FallDemons = _fall(500.0, "assisted")
	await _dive_now(fd, FallDemons.Out.CANOPY)
	await _run(fd, 2.0)
	assert_eq(int(fd.stats["tears"]), 1)
	assert_almost_eq(fd.chute.canopy, 0.75, 0.001, "a panel's worth gone")
	assert_eq(fd.chute.torn.size(), 1, "the tear shows above")


func test_the_latch_is_knifed_off() -> void:
	var fd: FallDemons = _fall(500.0, "easy")
	await _dive_now(fd, FallDemons.Out.LATCH)
	await _run(fd, 1.0)
	assert_not_null(fd.latched, "it is on the pilot")
	var d: Nachtmahr = fd.latched
	assert_lt(d.global_position.distance_to(fd.eye_pos()), 1.2, "face to face")
	var hp0: float = _p.hp
	for i: int in 4:
		fd.chute.melee_override = true
		await _run(fd, 0.1)
		fd.chute.melee_override = false
		await _run(fd, 0.1)
	assert_null(fd.latched, "four presses knife it off on Easy")
	assert_eq(int(fd.stats["knifed"]), 1)
	assert_eq(int(fd.stats["bites"]), 0)
	assert_lt(_p.hp, hp0, "the seconds it stayed cost health")


func test_the_latch_bites_when_left() -> void:
	var fd: FallDemons = _fall(500.0, "direct")
	await _dive_now(fd, FallDemons.Out.LATCH)
	await _run(fd, 1.0)
	assert_not_null(fd.latched)
	var hp0: float = _p.hp
	await _run(fd, 3.0)
	assert_null(fd.latched, "it lets go after latch_s")
	assert_eq(int(fd.stats["bites"]), 1, "having bitten")
	assert_gt(hp0 - _p.hp, 0.5 * _p.max_hp * 0.99, "bite_frac on Direct, plus the seconds")


# ------------------------------------------------------------------ shots, flares

func test_a_dive_is_broken_by_shots() -> void:
	var fd: FallDemons = _fall(500.0, "easy")
	var d: Nachtmahr = await _dive_now(fd, FallDemons.Out.CLAWS)
	fd._go(d, fd._dm[d], FallDemons.Dv.TELL)
	d.set_sim(fd.pilot_pos() + Vector3(0, 0, -40), Vector3.ZERO)
	d.global_position = d.sim_pos()
	assert_true(FallDemons.ray_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(1.5, 0, -40), 2.0, 160.0))
	assert_false(FallDemons.ray_hits(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0, 0, 40), 2.0, 160.0), "not behind")
	var from: Vector3 = fd.eye_pos()
	fd.shoot(from, (d.global_position - from).normalized(), 40.0)
	await _run(fd, 0.05)
	fd.shoot(from, (d.global_position - from).normalized(), 40.0)
	await _run(fd, 0.05)
	assert_eq(fd._dm[d].mode, FallDemons.Dv.AWAY, "two pistol hits break an Easy dive (break_dmg 70)")
	assert_eq(int(fd.stats["beaten"]), 1)
	assert_true(d.is_alive(), "beaten off, not dead")


func test_the_defender_fires_the_gun_in_hand() -> void:
	var fd: FallDemons = _fall(500.0, "easy")
	await _run(fd, 2.0)
	var w: WeaponInstance = _p.weapons.current()
	assert_not_null(w, "the pilot has the start loadout")
	var mag0: int = w.mag
	fd.chute.aim_override = Vector3(0, 0, -1)
	fd.chute.fire_override = true
	await _run(fd, 0.5)
	fd.chute.fire_override = false
	assert_lt(w.mag, mag0, "fire_override pulls the trigger from the harness")
	assert_gt(int(fd.stats["shots"]), 0, "and the fall saw the shots")
	assert_almost_eq(_p.rotation.y, 0.0, 0.01, "aim_override turned the view")


func test_no_gun_gives_the_flare_pistol() -> void:
	for w: Variant in _p.weapons.slots:
		(w as WeaponInstance).mag = 0
		(w as WeaponInstance).reserve = 0
	var fd: FallDemons = _fall(500.0, "easy")
	assert_true(fd.no_gun)
	assert_eq(fd.flares_left, 4)
	await _run(fd, 9.0)
	fd._gap_t = 999.0
	var d: Nachtmahr = fd.spawn(30.0)
	d.set_sim(fd.eye_pos() + Vector3(0, 0, -20), Vector3.ZERO)
	d.global_position = d.sim_pos()
	fd._go(d, fd._dm[d], FallDemons.Dv.TELL)
	fd.fire_flare(fd.eye_pos(), Vector3(0, 0.05, -1).normalized())
	await _run(fd, 1.0)
	assert_eq(fd.flares_left, 3)
	assert_false(d.is_alive() and fd._dm.has(d) and fd._dm[d].mode == FallDemons.Dv.TELL, "the flare burned it off")


# ------------------------------------------------------------------ the landing, downs, low bails

func test_landing_harm_never_kills_with_half_a_canopy() -> void:
	var cc: Dictionary = (GLData.table("jet_bailout") as Dictionary)["canopy"]
	assert_eq(FallDemons.landing_frac(3.0, 1.0, cc), 0.0, "a flared whole canopy sets down unhurt")
	assert_lt(FallDemons.landing_frac(40.0, 0.5, cc), 1.0, "half a canopy never kills from full health")
	assert_gt(FallDemons.landing_frac(12.0, 0.25, cc), FallDemons.landing_frac(8.0, 0.25, cc), "faster hurts more")


func test_out_of_health_in_the_air_is_downed_on_the_ground() -> void:
	var fd: FallDemons = _fall(120.0, "assisted", false)
	_p.hp = 10.0
	fd.hurt_pilot(50.0)
	assert_false(_p.downed, "never downed in the air")
	assert_almost_eq(_p.hp, 1.0, 0.01)
	assert_true(fd.down_pending)
	await _run(fd, 60.0)
	assert_true(_p.downed, "downed at the landing spot")
	assert_null(_p.carry)
	_p.downed = false


func test_a_low_bail_opens_late_and_lands_hard() -> void:
	var fd: FallDemons = _fall(45.0, "assisted", false)
	assert_true(fd.low_open, "under min_open_alt")
	assert_almost_eq(fd.chute.open_s, 3.2, 0.001)
	var stats: Array = [{}]
	fd.finished.connect(func(s: Dictionary) -> void: stats[0] = s)
	await _run(fd, 30.0)
	var s: Dictionary = stats[0]
	assert_false(s.is_empty(), "it landed")
	assert_lt(float(s["length"]), 10.0, "short")
	assert_gt(float(s["land_dmg"]), 0.0, "the landing hurt")
	assert_lt(float(s["land_dmg"]), _p.max_hp * 0.46, "capped with a whole canopy")


func test_regen_is_held_under_the_canopy() -> void:
	var fd: FallDemons = _fall(300.0, "assisted", false)
	fd.hurt_pilot(30.0)
	var hp1: float = _p.hp
	_p.hp += 20.0   # (what a regen tick would add)
	await _run(fd, 0.1)
	assert_almost_eq(_p.hp, hp1, 0.01, "no health comes back in the air")


# ------------------------------------------------------------------ frame-rate independence

func test_a_whole_fall_is_the_same_at_30_60_144_hz() -> void:
	var res: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var fd: FallDemons = _fall(300.0, "assisted", true, 77)
		var out: Array = [{}]
		fd.finished.connect(func(s: Dictionary) -> void: out[0] = s.duplicate())
		await _run(fd, 120.0, 1.0 / hz)
		res.append(out[0])
		_p.downed = false
		_p.hp = _p.max_hp
		for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
			n.queue_free()
		await get_tree().physics_frame
	for i: int in [1, 2]:
		assert_false((res[i] as Dictionary).is_empty(), "the fall ended")
		for k: String in ["dives", "beaten", "claws", "tears", "latches", "bites", "through"]:
			assert_eq(int(res[i][k]), int(res[0][k]), "%s the same at every rate" % k)
		assert_almost_eq(float(res[i]["hp_land"]), float(res[0]["hp_land"]), 0.01, "health at landing the same")
		assert_almost_eq(float(res[i]["length"]), float(res[0]["length"]), 0.034, "the length the same, to the step")
	assert_gt(int(res[0]["dives"]), 0, "there were dives")


func test_eject_hint_when_the_jet_is_finished() -> void:
	var ej: Dictionary = (GLData.table("jet_bailout") as Dictionary)["eject"]
	assert_gt(float(ej["warn_health"]), 0.0)
	assert_eq(str((GLData.table("jet_bailout") as Dictionary)["jet_mod"]), "res://gravelight/world/jet/jet_bailout_mod.gd", "the mod is registered")
	assert_true(ResourceLoader.exists("res://gravelight/world/jet/jet_bailout_mod.gd"))


func test_the_glow_fades_close_and_goes_out_on_a_latch() -> void:
	var c: Dictionary = {"glow_near_m": 6.0, "glow_far_m": 40.0, "glow_close": 0.2}
	assert_almost_eq(FallDemons.glow_at(1.0, 60.0, false, c), 1.0, 0.001, "full glow far out")
	assert_almost_eq(FallDemons.glow_at(1.0, 23.0, false, c), 0.5, 0.001, "half way in, half the glow")
	assert_almost_eq(FallDemons.glow_at(1.0, 2.0, false, c), 0.2, 0.001, "close: glow_close, the body shows")
	assert_eq(FallDemons.glow_at(1.0, 0.75, true, c), 0.0, "out while latched on (it would fill the screen)")
