extends GutTest
## UPDATE 27 (T-365): the Irrlicht and its lock, the Hagel salvo, the rearm, the bomb sight. A world of its own
## (SubViewport, own_world_3d): a ground slab at y = 0, the jet flown by hand (JetFlight.manual), the projectiles
## ticked by hand (JetMissiles.manual).

const DT: float = 1.0 / 60.0
const PID: int = 1
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _round_before: int
var _phase_before: GameState.Phase
var _level_before: Variant


class Lvl extends RefCounted:
	var assist_level: StringName = &"easy"


func before_each() -> void:
	seed(27)
	GLSettings.values["gore"] = "off"
	_level_before = GLSettings.values.get("jet_assist_level", "easy")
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
	_box(Vector3(-4000, -2, -4000), Vector3(4000, 0, 4000))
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


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


func _dummy(at: Vector3, hp: float = 100.0) -> Node3D:
	var d: Node3D = (load(DUMMY) as GDScript).new() as Node3D
	d.set("hp", hp)
	_host.add_child(d)
	d.global_position = at
	return d


func _fly_at(pos: Vector3, fwd: Vector3, speed: float, level: StringName = &"easy") -> JetFlight:
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	f.assist_level = level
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
	var w: JetWeapons = _w(f)
	if w != null:
		w.proj.manual = true
	return f


func _w(f: JetFlight) -> JetWeapons:
	return JetMods.find(f, &"JetWeapons") as JetWeapons


func _clear(_a: Vector3, _b: Vector3) -> bool:
	return true


# ------------------------------------------------------------------ the lock

func _lock_time(level: StringName, mult: float = 1.0) -> float:
	var lv: Lvl = Lvl.new()
	lv.assist_level = level
	var tgt: Node3D = _dummy(Vector3(0, 100, -300))
	tgt.set("lock_mult", mult)
	var lk: JetLock = JetLock.new()
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 100, 0))
	var t: float = 0.0
	while not lk.locked and t < 10.0:
		lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, _clear)
		t += DT
	tgt.free()
	return t


func test_the_lock_takes_its_time_by_level() -> void:
	var lc: Dictionary = GLData.table("jet_weapons")["lock"]
	for lv: StringName in [&"easy", &"assisted", &"direct"]:
		var want: float = float(lc["time_s"][String(lv)])
		var t: float = _lock_time(lv)
		assert_almost_eq(t, want, DT * 1.01, "%s: locked after %.3f s (table %.2f s)" % [lv, t, want])
	assert_almost_eq(_lock_time(&"assisted", 2.0), 2.0 * float(lc["time_s"]["assisted"]), DT * 1.01, "lock_mult 2 doubles it (a target that is hard to lock)")


func test_the_lock_needs_the_cone_and_the_range() -> void:
	var lc: Dictionary = GLData.table("jet_weapons")["lock"]
	var lv: Lvl = Lvl.new()
	lv.assist_level = &"direct"
	var cone: float = float(lc["cone_deg"]["direct"])
	var reach: float = float(lc["range_m"]["direct"])
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 100, 0))
	var off: Node3D = _dummy(Vector3(0, 100, 0) + Vector3(0, 0, -300).rotated(Vector3.UP, deg_to_rad(cone + 1.0)))
	var far: Node3D = _dummy(Vector3(0, 100, -reach - 20.0))
	var lk: JetLock = JetLock.new()
	for i: int in 200:
		lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, _clear)
	assert_null(lk.target, "%.0f deg off the nose (cone %.0f) and %.0f m out (range %.0f): nothing to lock" % [cone + 1.0, cone, reach + 20.0, reach])
	# on Easy the same two: the wider cone takes the first, the longer range the second
	lv.assist_level = &"easy"
	for i: int in 200:
		lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, _clear)
	assert_true(lk.locked, "Easy's wider, longer lock takes one")
	off.free()
	far.free()


func test_the_lock_breaks() -> void:
	var lc: Dictionary = GLData.table("jet_weapons")["lock"]
	var lv: Lvl = Lvl.new()
	lv.assist_level = &"assisted"
	var cone: float = float(lc["cone_deg"]["assisted"])
	var reach: float = float(lc["range_m"]["assisted"])
	var bm: float = float(lc["break_cone_mult"])
	var origin: Vector3 = Vector3(0, 100, 0)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, origin)
	var tgt: Node3D = _dummy(origin + Vector3(0, 0, -300))
	var lk: JetLock = JetLock.new()
	var see: Array = [true]
	var sight: Callable = func(_a: Vector3, _b: Vector3) -> bool: return bool(see[0])
	var lock_on := func() -> void:
		for i: int in 120:
			lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	lock_on.call()
	assert_true(lk.locked, "locked")
	# a little past the cone, inside the break cone: held
	tgt.global_position = origin + Vector3(0, 0, -300).rotated(Vector3.UP, deg_to_rad(cone * (1.0 + bm) * 0.5))
	lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	assert_true(lk.locked, "just past the cone: held (break at x%.2f)" % bm)
	# out of the break cone
	tgt.global_position = origin + Vector3(0, 0, -300).rotated(Vector3.UP, deg_to_rad(cone * bm + 0.5))
	lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	assert_false(lk.locked, "out of the cone: broken")
	assert_null(lk.target)
	# out of range
	tgt.global_position = origin + Vector3(0, 0, -300)
	lock_on.call()
	tgt.global_position = origin + Vector3(0, 0, -reach - 5.0)
	lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	assert_false(lk.locked, "out of range: broken")
	# behind the terrain
	tgt.global_position = origin + Vector3(0, 0, -300)
	lock_on.call()
	see[0] = false
	lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	assert_false(lk.locked, "hidden: broken")
	assert_null(lk.target, "and nothing hidden is taken")
	see[0] = true
	# dead
	lock_on.call()
	assert_true(lk.locked)
	tgt.set("hp", 0.0)
	lk.step(lv, xf, JetTargets.all(get_tree()), null, DT, sight)
	assert_false(lk.locked, "dead: broken")


func test_the_lock_sees_through_the_real_world() -> void:
	# the game's sight test (JetTargets.line_clear) through the weapons module: a hill between breaks it
	var f: JetFlight = _fly_at(Vector3(0, 100, 0), Vector3(0, 0, -1), 85.0)
	var w: JetWeapons = _w(f)
	var tgt: Node3D = _dummy(Vector3(0, 100, -400))
	for i: int in 60:
		w.lock.step(f, f.xf_now(), JetTargets.all(get_tree()), null, DT, w._sight_fn())
	assert_true(w.lock.locked, "locked in the open")
	var hill: StaticBody3D = _box(Vector3(-50, 0, -210), Vector3(50, 140, -200))
	await get_tree().physics_frame
	w.lock.step(f, f.xf_now(), JetTargets.all(get_tree()), null, DT, w._sight_fn())
	assert_false(w.lock.locked, "a hill between: broken")
	hill.free()
	tgt.free()
	f.queue_free()


func test_the_selected_target_is_preferred() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 100, 0), Vector3(0, 0, -1), 85.0)
	var w: JetWeapons = _w(f)
	var a: Node3D = _dummy(Vector3(0, 100, -300))            # dead ahead
	var b: Node3D = _dummy(Vector3(30, 100, -320))           # a little off, farther
	w._targets = JetTargets.all(get_tree())
	assert_eq(w.select_nearest(), a, "nearest the nose")
	assert_eq(w.select_next(), b, "next: the one after it by distance")
	assert_eq(w.select_next(), a, "and round again")
	w.select_next()
	assert_eq(w.selected(f), b)
	for i: int in 60:
		w.lock.step(f, f.xf_now(), JetTargets.all(get_tree()), w.selected(f), DT, _clear)
	assert_eq(w.lock.target, b, "the lock takes the picked one, not the one nearer the nose")
	assert_true(w.lock.locked)
	f.queue_free()


# ------------------------------------------------------------------ the missile

func _step(f: JetFlight, inp: Dictionary, dt: float = DT) -> void:
	f.input_override = inp
	f.step(dt)
	var w: JetWeapons = _w(f)
	if w != null and is_instance_valid(w.proj):
		w.proj.tick(dt)


func test_the_missile_tracks_and_kills_a_demon() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 300, 0), Vector3(0, 0, -1), 85.0)
	var w: JetWeapons = _w(f)
	var d: Nachtmahr = f.spawn_demon(Vector3(-40, 300, -420))
	d.manual = true
	d.vel = Vector3(55, 0, 10)            # crossing left to right
	var hp0: float = d.hp
	var t: float = 0.0
	var fired: bool = false
	var fired_at: float = -1.0
	while t < 10.0 and d.is_alive():
		var aim: Vector3 = (d.global_position - f.s.pos).normalized() if not fired else f.s.fwd()
		var inp: Dictionary = {"aim": aim, "throttle_set": 0.7}
		if w.lock.locked and not fired:
			inp["missile"] = true
			fired = true
			fired_at = t
		_step(f, inp)
		d.global_position += d.vel * DT
		t += DT
	assert_true(fired, "it locked and fired (%.2f s)" % fired_at)
	assert_eq(w.missiles, 3, "one of four gone")
	assert_eq(w.guided_launches, 1, "guided")
	assert_false(d.is_alive(), "one Irrlicht shot the demon down (%.0f hp, %.1f s of flight)" % [hp0, t - fired_at])
	assert_eq(f.demon_kills, 1, "the flight's kill")
	assert_eq(w.proj.guided_hits, 1, "inside the fuse of its own target")
	f.queue_free()


func test_the_dumb_fire_flies_straight_and_bursts_on_a_ground_target() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 120, 0), Vector3(0, -0.35, -1).normalized(), 80.0)
	var w: JetWeapons = _w(f)
	var nose: Vector3 = f.s.fwd()
	# where the nose meets the ground, a ground target
	var rail: Vector3 = f.xf_now() * Vector3(-2.6, 0.9, -1.0)
	var tt: float = -rail.y / nose.y
	var aim_pt: Vector3 = rail + nose * tt
	var tgt: Node3D = _dummy(Vector3(aim_pt.x, 1.0, aim_pt.z), 99999.0)
	tgt.set("air", false)
	tgt.set("lockable", false)
	var booms: Array = []
	var cb: Callable = func(pos: Vector3, _r: float) -> void: booms.append(pos)
	GLBus.explosion.connect(cb)
	assert_false(w.lock.locked)
	assert_true(w.fire_missile(), "fired without a lock")
	assert_eq(w.guided_launches, 0, "the dumb-fire")
	var from: Vector3 = rail
	var worst_off: float = 0.0
	var t: float = 0.0
	while w.proj.live() > 0 and t < 6.0:
		w.proj.tick(DT)
		t += DT
		if w.proj.live() > 0:
			var p: Vector3 = w.proj._pos[0]
			var off: Vector3 = p - from
			worst_off = maxf(worst_off, (off - nose * off.dot(nose)).length())
	GLBus.explosion.disconnect(cb)
	var hits: Array = tgt.get("hits")
	assert_lt(worst_off, 3.0, "it flew straight along the nose (%.2f m off the line at worst)" % worst_off)
	assert_eq(hits.size(), 1, "its burst hit the ground target")
	if hits.size() == 1:
		assert_eq(hits[0][2], &"missile")
		assert_eq(int(hits[0][1]), PID)
	assert_eq(booms.size(), 1, "one blast through Explosion.detonate (the dead on the ground, the mirror)")
	if booms.size() == 1:
		assert_lt(Vector2((booms[0] as Vector3).x - aim_pt.x, (booms[0] as Vector3).z - aim_pt.z).length(), 6.0, "where the nose pointed")
	f.queue_free()


func test_the_salvo() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 150, 0), Vector3(0, 0, -1), 80.0)
	var w: JetWeapons = _w(f)
	# (T-392: this jet flies 150 m up along the fixture's runway, which is inside the rearm pass's gate: the crew's
	# next load is kept far off, the test counts one load of Hagel)
	w.pass_cd = 1.0e6
	var big: Node3D = _dummy(f.s.pos + Vector3(0, 0, -260), 99999.0)
	big.set("radius", 12.0)
	_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6, "weapon_set": 1})
	assert_eq(w.mode, JetWeapons.Mode.ROCKET, "the Hagel in hand")
	_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6, "missile": true})
	_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6, "missile": true})   # (a second press inside the ripple: nothing)
	for i: int in 30:
		_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6})
	var per: int = int(GLData.table("jet_weapons")["rocket"]["per_press"])
	var count: int = int(GLData.table("jet_weapons")["rocket"]["count"])
	assert_eq(w.fired_rockets, per, "one press: %d rockets" % per)
	assert_eq(w.rockets, count - per)
	assert_eq(w.missiles, int(GLData.table("jet_weapons")["missile"]["count"]), "no missile used")
	var t: float = 0.0
	while w.proj.live() > 0 and t < 5.0:
		_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6})
		t += DT
	var hits: Array = big.get("hits")
	assert_gt(hits.size(), per - 1, "the salvo hit the big target (%d hits)" % hits.size())
	if not hits.is_empty():
		assert_eq(hits[0][2], &"rocket")
	assert_eq(w.lock.target, null, "no lock with the Hagel in hand")
	# empty: four presses more use the rest, a fifth fires no Hagel (T-392: on Easy and Assisted the dry switch
	# takes it to the Irrlicht)
	for k: int in 5:
		_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6, "missile": true})
		for i: int in 30:
			_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6})
	assert_eq(w.rockets, 0)
	assert_eq(w.fired_rockets, count)
	f.queue_free()


func test_both_rearm_with_the_next_flight_after_a_landing() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 85.0)
	var w: JetWeapons = _w(f)
	w.fire_missile()
	w.fire_salvo()
	for i: int in 30:
		_step(f, {"aim": Vector3(0, 0, -1), "throttle_set": 0.6})
	assert_lt(w.missiles, 4)
	assert_lt(w.rockets, 24)
	# a landing: on the strip, rolling out slowly with the throttle back
	f.phase = JetFlight.Phase.ROLLOUT
	f.s.on_ground = true
	f.s.pos = Vector3(0, 0, -100)
	f.s.basis = Basis.IDENTITY
	f.s.speed = 2.0
	f.s.throttle = 0.0
	var landed: Array = []
	f.ended.connect(func(l: bool) -> void: landed.append(l))
	for i: int in 10:
		if not is_instance_valid(f) or f.phase == JetFlight.Phase.DONE:
			break
		f.input_override = {"throttle_set": 0.0}
		f.step(DT)
	assert_eq(landed, [true], "landed")
	await get_tree().process_frame
	var f2: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 85.0)
	var w2: JetWeapons = _w(f2)
	assert_eq(w2.missiles, int(GLData.table("jet_weapons")["missile"]["count"]), "four Irrlicht again")
	assert_eq(w2.rockets, int(GLData.table("jet_weapons")["rocket"]["count"]), "24 Hagel again")
	assert_eq(f2.ammo, int(GLData.table("jet")["cannon"]["ammo"]), "with the cannon's rounds (the same moment)")
	f2.queue_free()


func test_the_missiles_flight_is_frame_rate_independent() -> void:
	var results: Array = []
	for hz: int in [30, 60, 144]:
		var dt: float = 1.0 / float(hz)
		var tgt: Node3D = _dummy(Vector3(-60, 260, -500), 200.0)
		tgt.set("vel", Vector3(70, 6, 0))
		var pool: JetMissiles = JetMissiles.new()
		pool.manual = true
		_host.add_child(pool)
		pool.launch_missile(Vector3(0, 250, 0), Vector3(0, 0, -100), tgt, deg_to_rad(40.0), PID)
		var t: float = 0.0
		while pool.live() > 0 and t < 8.0:
			pool.tick(dt)
			tgt.global_position += (tgt.get("vel") as Vector3) * dt
			t += dt
		var b: Dictionary = pool.last_bursts[-1] if not pool.last_bursts.is_empty() else {}
		results.append({"hz": hz, "guided": bool(b.get("guided", false)), "t": float(b.get("t", -1.0)), "at": b.get("at", Vector3.INF), "dead": not bool(tgt.call(&"is_alive"))})
		pool.free()
		tgt.free()
	var r60: Dictionary = results[1]
	for r: Dictionary in results:
		assert_true(bool(r["guided"]) and bool(r["dead"]), "%d Hz: it reached its target and destroyed it" % int(r["hz"]))
		assert_almost_eq(float(r["t"]), float(r60["t"]), 0.08, "%d Hz: the same time to the hit (%.3f s against %.3f s at 60 Hz)" % [int(r["hz"]), float(r["t"]), float(r60["t"])])
		assert_lt((r["at"] as Vector3).distance_to(r60["at"]), 8.0, "%d Hz: the same place (%.1f m from the 60 Hz burst)" % [int(r["hz"]), (r["at"] as Vector3).distance_to(r60["at"])])


func test_the_cost_of_a_full_load_in_flight() -> void:
	# (the note's headless figure: 4 missiles and 24 rockets in the air at once, 8 targets about)
	var pool: JetMissiles = JetMissiles.new()
	pool.manual = true
	_host.add_child(pool)
	var tg: Array = []
	for k: int in 8:
		var d: Node3D = _dummy(Vector3(-200 + 50 * k, 400, -900), 5000.0)
		tg.append(d)
	for k: int in 4:
		pool.launch_missile(Vector3(k * 3.0, 300, 0), Vector3(0, 0, -100), tg[k], deg_to_rad(40.0), PID)
	for k: int in 24:
		pool.launch_rocket(Vector3(k * 0.5, 300, 0), Vector3(0, 30, -380).rotated(Vector3.UP, (k - 12) * 0.002), PID)
	var total: int = 0
	var n: int = 0
	for i: int in 30:
		pool.tick(DT)
		total += pool.tick_usec
		n += 1
	var per: float = float(total) / float(n)
	gut.p("T-365 cost: 4 missiles + 24 rockets in flight, 8 targets: %.0f us a tick headless (mean of %d)" % [per, n])
	assert_lt(per, 4000.0, "well inside a tick (%.0f us)" % per)
	pool.free()


# ------------------------------------------------------------------ the bomb sight

func test_the_bomb_sight_predicts_the_real_impact() -> void:
	var worst: float = 0.0
	var cases: int = 0
	for speed: float in [60.0, 85.0, 110.0]:
		for height: float in [60.0, 150.0, 300.0]:
			for dive_deg: float in [0.0, -10.0]:
				var fwd: Vector3 = Vector3(0, sin(deg_to_rad(dive_deg)), -cos(deg_to_rad(dive_deg)))
				var f: JetFlight = _fly_at(Vector3(0, height, 0), fwd, speed)
				var w: JetWeapons = _w(f)
				var want: Vector3 = f.bomb_point()
				assert_true(want.is_finite(), "a point")
				f.drop_bomb()
				var b: JetFlight.JetBomb = null
				for c: Node in _host.get_children():
					if c is JetFlight.JetBomb and not c.is_queued_for_deletion():
						b = c
				assert_not_null(b, "the bomb is away")
				if b == null:
					f.queue_free()
					continue
				var t: float = 0.0
				while b.burst_at == Vector3.INF and t < 30.0:
					b.step(DT)
					t += DT
				var err: float = b.burst_at.distance_to(want)
				worst = maxf(worst, err)
				cases += 1
				assert_lt(err, 3.0, "%.0f m/s, %.0f m, %.0f deg: predicted within 3 m of the burst (%.2f m)" % [speed, height, dive_deg, err])
				assert_true(w.sight.stick_open, "a stick is open")
				b.queue_free()
				f.queue_free()
				await get_tree().process_frame
	gut.p("T-365 bomb sight: %d cases, worst %.2f m" % [cases, worst])


func test_the_bomb_sight_sees_a_deck_under_the_path() -> void:
	# a collider over the ground (the airship's spine deck later): the point is on it
	var deck: StaticBody3D = _box(Vector3(-40, 38, -600), Vector3(40, 40, -60))
	await get_tree().physics_frame
	var f: JetFlight = _fly_at(Vector3(0, 160, 0), Vector3(0, 0, -1), 80.0)
	var p: Vector3 = f.bomb_point()
	assert_almost_eq(p.y, 40.0, 0.5, "on the deck (%s)" % p)
	f.queue_free()
	deck.free()


func test_the_reticle_turns_hot_and_the_stick_reports() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 100, 0), Vector3(0, 0, -1), 80.0)
	var w: JetWeapons = _w(f)
	var p: Vector3 = f.bomb_point()
	w.sight.refresh()
	assert_false(w.sight.hot, "nothing in the blast")
	var tgt: Node3D = _dummy(p + Vector3(2, 1, 0), 10.0)
	tgt.set("air", false)
	w.sight.refresh()
	assert_true(w.sight.hot, "a hostile in the blast: hot")
	f.assist_level = &"easy"
	assert_true(w.sight.drop_cue(), "Easy: DROP")
	f.assist_level = &"direct"
	assert_false(w.sight.drop_cue(), "Direct: no cue")
	f.assist_level = &"easy"
	# the stick: drop, burst, settle
	f.drop_bomb()
	var b: JetFlight.JetBomb = null
	for c: Node in _host.get_children():
		if c is JetFlight.JetBomb and not c.is_queued_for_deletion():
			b = c
	var t: float = 0.0
	while b != null and b.burst_at == Vector3.INF and t < 20.0:
		b.step(DT)
		t += DT
	for i: int in 100:
		w.sight.step(DT)
	assert_eq(w.sight.sticks.size(), 1, "the stick closed")
	assert_true(w.sight.result_good, "a hit")
	assert_eq(w.sight.result_text, "HIT: 1 KILL", w.sight.result_text)
	# a miss
	f.s.pos = Vector3(500, 100, 500)
	f._bomb_cd = 0.0
	f.drop_bomb()
	for c: Node in _host.get_children():
		if c is JetFlight.JetBomb and not c.is_queued_for_deletion() and (c as JetFlight.JetBomb).burst_at == Vector3.INF:
			b = c
	t = 0.0
	while b != null and b.burst_at == Vector3.INF and t < 20.0:
		b.step(DT)
		t += DT
	for i: int in 100:
		w.sight.step(DT)
	assert_eq(w.sight.sticks.size(), 2)
	assert_eq(w.sight.result_text, "MISS")
	f.queue_free()
