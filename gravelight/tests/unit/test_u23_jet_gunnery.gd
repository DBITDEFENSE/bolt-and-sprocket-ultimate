extends GutTest
## T-333 (UPDATE 23 §3): the Ho 229's cannon as projectiles (JetGunnery): the four streams meet at converge_m, the
## shell drops, a round takes its real time of flight to a wall, the lead point puts a round on a crossing target,
## kills are the pilot's, the kick never fights the instructor's aim. A world of its own (SubViewport, own_world_3d).

const DT: float = 1.0 / 60.0
const PID: int = 1

var _cc: Dictionary
var _g: float
var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _spawn: ZombieSpawn
var _round_before: int
var _phase_before: GameState.Phase


var _level_before: Variant


func before_each() -> void:
	seed(11)
	_level_before = GLSettings.values.get("jet_assist_level")
	GLSettings.values["jet_assist_level"] = "assisted"   # (UPDATE 27, T-363: these pin UPDATE 23's flight, which is the Assisted level)
	var t: Dictionary = GLData.table("jet")
	_cc = (t["cannon"] as Dictionary).duplicate(true)
	_cc["spread_deg"] = 0.0
	_g = float(t["aero"]["gravity"])
	GLSettings.values["gore"] = "off"
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.player_ids = [PID]
	var ids: Array[int] = [PID]
	Economy.reset(ids)
	_round_before = RoundManager.current_round
	RoundManager.current_round = 5
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(-2000, -2, -2000), Vector3(2000, 0, 2000))
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.strip = {"center": Vector3(0, 0, -100), "dir": Vector3(0, 0, -1), "length": 600.0, "width": 40.0}
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"ground"
	_host.add_child(_spawn)
	await get_tree().physics_frame


func after_each() -> void:
	GLSettings.values["jet_assist_level"] = _level_before
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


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


# ------------------------------------------------------------------ the ballistics

func test_the_four_streams_meet_at_convergence() -> void:
	var xf: Transform3D = Transform3D(Basis.looking_at(Vector3(0.3, 0.1, -1.0).normalized(), Vector3.UP), Vector3(10, 200, 5))
	var vel: Vector3 = (-xf.basis.z) * 90.0 + Vector3(0, -3.0, 0)
	var conv: float = float(_cc["converge_m"])
	var mv: float = JetGunnery.muzzle_speed(_cc)
	var t: float = JetGunnery.time_of_flight(conv, _cc)
	var p: Vector3 = JetGunnery.converge_point(xf, vel, _cc, _g)
	var muz: Array = _cc["muzzles"]
	assert_eq(muz.size(), 4, "four guns")
	for m: Variant in muz:
		var a: Array = m
		var from: Vector3 = xf * Vector3(float(a[0]), float(a[1]), float(a[2]))
		var v0: Vector3 = vel + JetGunnery.lay(from, p, vel, mv, _g, t) * mv
		var at: Vector3 = JetGunnery.round_at(from, v0, t, _g)
		assert_lt(at.distance_to(p), 0.25, "a stream from %s passes the meeting point (%.2f m off)" % [from, at.distance_to(p)])
	# the meeting point: converge_m out along the nose, carried by the jet, dropped by gravity
	var straight: Vector3 = xf * JetGunnery.gun_centre(_cc) + (-xf.basis.z) * conv + vel * t
	assert_almost_eq(straight.y - p.y, JetGunnery.drop(t, _g), 0.001, "dropped by g t^2 / 2")


func test_shell_drop_is_a_little() -> void:
	var conv: float = float(_cc["converge_m"])
	var t: float = JetGunnery.time_of_flight(conv, _cc)
	var dr: float = JetGunnery.drop(t, _g)
	assert_gt(dr, 0.3, "a round falls on its way (%.2f m at %.0f m)" % [dr, conv])
	assert_lt(dr, 2.5, "but only a little")
	var far: float = JetGunnery.drop(JetGunnery.time_of_flight(float(_cc["range_m"]), _cc), _g)
	assert_gt(far, dr * 3.0, "four times as much at twice the range")


func test_a_round_takes_its_time_of_flight() -> void:
	# a wall 300 m ahead of a jet standing still in the air (the round's own speed only)
	_box(Vector3(-20, 0, -312), Vector3(20, 60, -300))
	await get_tree().physics_frame
	var g: JetGunnery = JetGunnery.new(null)
	g.cc = _cc
	_host.add_child(g)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 30, 0))
	g.fire_next(xf, Vector3.ZERO)
	assert_eq(g.live(), 1, "a round in the air")
	var t: float = 0.0
	while g.live() > 0 and t < 2.0:
		g.tick(DT)
		t += DT
	assert_eq(g.hits_ground, 1, "it hit the wall")
	var flew: float = float(g.last_hits[0]["t"])
	var expect: float = 300.0 / JetGunnery.muzzle_speed(_cc)
	assert_almost_eq(flew, expect, DT * 1.01, "after %.3f s (300 m at %.0f m/s = %.3f s)" % [flew, JetGunnery.muzzle_speed(_cc), expect])
	# past range_m it is gone
	g.fire_next(Transform3D(Basis.looking_at(Vector3.UP + Vector3.FORWARD * 0.001, Vector3.BACK), Vector3(0, 30, 0)), Vector3.ZERO)
	t = 0.0
	while g.live() > 0 and t < 3.0:
		g.tick(DT)
		t += DT
	assert_almost_eq(t, g.life(), DT * 1.5, "a round lives range_m / muzzle_mps")
	g.queue_free()


func test_the_lead_point_meets_a_crossing_target() -> void:
	var gun: Vector3 = Vector3(0, 100, 0)
	var jet_vel: Vector3 = Vector3(0, 0, -85)
	var tgt: Vector3 = Vector3(-30, 105, -380)
	var tv: Vector3 = Vector3(72, 4, -10)
	var lp: Array = JetGunnery.lead_point(gun, jet_vel, tgt, tv, _cc, _g)
	var aim: Vector3 = lp[0]
	var t_meet: float = lp[1]
	assert_gt(aim.x, tgt.x + 10.0, "the lead is ahead of a target crossing to the right")
	var v0: Vector3 = jet_vel + (aim - gun).normalized() * JetGunnery.muzzle_speed(_cc)
	var best: float = INF
	var t: float = 0.0
	while t < 1.5:
		best = minf(best, JetGunnery.round_at(gun, v0, t, _g).distance_to(tgt + tv * t))
		t += 0.001
	assert_lt(best, 0.5, "a round laid on the lead meets the target (%.2f m)" % best)
	assert_almost_eq((lp[2] as Vector3).distance_to(tgt + tv * t_meet), 0.0, 0.001, "where they meet is the target flown on")
	# without the lead, the round misses by its crossing
	var v1: Vector3 = jet_vel + (tgt - gun).normalized() * JetGunnery.muzzle_speed(_cc)
	var miss: float = INF
	t = 0.0
	while t < 1.5:
		miss = minf(miss, JetGunnery.round_at(gun, v1, t, _g).distance_to(tgt + tv * t))
		t += 0.001
	assert_gt(miss, 10.0, "aimed straight at it, the round passes behind (%.1f m)" % miss)


# ------------------------------------------------------------------ the guns on a flight

func test_kills_are_the_pilots() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 30, 0), Vector3(0, 0, -1), 60.0)
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 300.0, "variant": "villager"}, _spawn, null)
	z.global_position = Vector3(0, 0, -90)
	z._enter(Zombie.State.CHASE)
	z.set_physics_process(false)
	f.test_zombies = [z]
	var aim: Vector3 = (z.global_position + Vector3.UP * 0.9) - (f.s.pos + Vector3.UP * 1.45)
	f.s.basis = Basis.looking_at(aim.normalized(), Vector3.UP)
	f.s.speed = 60.0
	f.global_transform = Transform3D(f.s.basis, f.s.pos)
	var seen: Array = []
	var cb: Callable = func(_e: StringName, _l: StringName, w: StringName, by: int) -> void: seen.append([w, by])
	GLBus.enemy_killed.connect(cb)
	for i: int in 6:
		f.fire_cannon_once()
	assert_true(z.is_active(), "rounds in the air have not arrived yet (a time of flight, not a hitscan)")
	for i: int in 20:
		f.guns().tick(DT)
	GLBus.enemy_killed.disconnect(cb)
	assert_false(z.is_active(), "the cannon killed it")
	assert_eq(f.kills, 1, "counted on the flight")
	assert_eq(seen.size(), 1)
	if seen.size() == 1:
		assert_eq(seen[0][0], &"jet_cannon")
		assert_eq(int(seen[0][1]), PID, "as the pilot's kill")
	# a demon: the pilot is paid
	var d: Nachtmahr = f.spawn_demon(f.s.pos + (-f.s.basis.z) * 60.0)   # (on the gun line, short of the ground it dips to)
	d.manual = true
	d.vel = Vector3.ZERO
	d.hp = 50.0
	var paid0: int = Economy.get_scrip(PID)
	for i: int in 8:
		f.fire_cannon_once()
	for i: int in 30:
		f.guns().tick(DT)
	assert_false(d.is_alive(), "shot down")
	assert_eq(f.demon_kills, 1)
	assert_gt(Economy.get_scrip(PID), paid0, "the pilot is paid for it")
	assert_gt(f.guns().hits_demon, 0)
	f.queue_free()


func test_the_kick_never_fights_the_aim() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 300, 0), Vector3(0, 0, -1), 85.0)
	FlightModel.trim_level(f.s, 85.0, f.fm)
	var q0: float = f.s.q
	f.fire_cannon_once()
	assert_gt(f.s.q, q0, "a round kicks the nose up")
	assert_lt(f.s.q - q0, float(_cc["kick_q"]) * 1.01, "a touch")
	# two seconds of fire in mouse-aim, the aim straight ahead: the nose stays on it
	var aim: Vector3 = Vector3(0, 0, -1)
	var worst: float = 0.0
	var ammo0: int = f.ammo
	for frame: int in 120:
		await get_tree().physics_frame
		f.input_override = {"aim": aim, "throttle_set": 0.7, "fire": true}
		f.step(DT)
		if frame > 30:
			worst = maxf(worst, rad_to_deg(f.s.fwd().angle_to(aim)))
	assert_lt(ammo0 - f.ammo, ammo0, "it fired (%d rounds)" % (ammo0 - f.ammo))
	assert_gt(ammo0 - f.ammo, 20)
	assert_lt(worst, 3.0, "the instructor holds the nose on the aim through the kick (worst %.2f deg; the trim angle of attack is in it)" % worst)
	f.queue_free()


func test_lead_marker_follows_the_setting() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 85.0)
	var d: Nachtmahr = f.spawn_demon(Vector3(40, 205, -300))
	d.manual = true
	d.vel = Vector3(-60, 0, 0)
	GLSettings.values["jet_lead_indicator"] = true
	var r: Dictionary = f.hud_readout()
	assert_true((r["lead"] as Vector3).is_finite(), "a lead marker on the demon ahead")
	assert_lt((r["lead"] as Vector3).x, d.global_position.x, "ahead of it along its flight")
	GLSettings.values["jet_lead_indicator"] = false
	assert_false((f.hud_readout()["lead"] as Vector3).is_finite(), "the setting off: none")
	GLSettings.values["jet_lead_indicator"] = true
	f.queue_free()
