extends GutTest
## UPDATE 27b (T-377): bot mode in the vehicles. JetBotPilot on a hand-stepped flight in a world of its own (a
## SubViewport with own_world_3d: a 4 km flat floor, the stand-in airframe, as test_u27_assist): its first states, the
## take-off and the climb inside the bounds, a fight, a bomb run held for a friendly; its pure rules (the pack, the
## safety radii, the bounds' inner ring, going home). TankBotDriver's pure rules: the steering, where it may stand
## (the drive boxes, the kept-clear discs, clear of friendlies and a downed one's revive) and the fire rules. The
## table: both boarding switches off, the vehicle keys that hand back. Takeover frames are the smokes'
## (smoke_botmode_jet, smoke_botmode_tank: a real input event on a running map).

const DT: float = 1.0 / 60.0
const START: Vector3 = Vector3(12, 0, 700)

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}


func before_each() -> void:
	seed(377)
	_keep = {}
	for k: String in ["jet_assist_level", "jet_aim_pull", "jet_assist", "jet_controls", "jet_auto_gear"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_assist_level"] = "assisted"
	GLSettings.values["gore"] = "off"
	GameState.gravity_scale = 1.0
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
	_p.player_id = 1
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]


func _fly(level: String = "assisted") -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


func _alive(f: JetFlight) -> bool:
	return is_instance_valid(f) and f.phase != JetFlight.Phase.DONE


func _airborne(f: JetFlight, pos: Vector3, fwd: Vector3, speed: float) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = pos
	f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, speed, f.fm)
	f.s.throttle = 0.6
	var nn: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.6
	f.s.eng_n = [nn, nn]
	f.aim_dir = fwd.normalized()
	f.agl = pos.y
	if f.easy != null:
		f.easy.takeoff = false
		f.easy.started = true


## `seconds` flown by the pilot (its tick into input_override, then the flight's step), `per` steps a frame.
func _run(f: JetFlight, jp: JetBotPilot, seconds: float, watch: Callable = Callable(), per: int = 20) -> void:
	var nsteps: int = int(round(seconds / DT))
	var i: int = 0
	while i < nsteps and _alive(f):
		await get_tree().physics_frame
		for k: int in per:
			if i >= nsteps or not _alive(f):
				break
			f.input_override = jp.tick(DT)
			f.step(DT)
			i += 1
			if watch.is_valid() and _alive(f):
				watch.call(f)


func _ring(p: Vector3) -> float:
	var c: Array = (GLData.table("jet").get("bounds", {}) as Dictionary).get("center", [12.0, 20.0])
	return Vector2(p.x - float(c[0]), p.z - float(c[1])).length()


# ================================================================== the table

func test_table_defaults_and_takeover_keys() -> void:
	var t: Dictionary = GLData.load_json("res://data/gravelight/vehicle_bots.json")
	assert_false(bool(t.get("board_jet", true)), "board_jet is off by default (and not built)")
	assert_false(bool(t.get("board_tank", true)), "board_tank is off by default")
	assert_eq(str(t.get("jet_mod", "x")), "", "no flight module: PlayerBot ticks the pilot")
	assert_true(t.has("jet") and t.has("tank"), "the jet's and the tank's numbers")
	var keys: Array = (t.get("takeover", {}) as Dictionary).get("jet_actions", [])
	var inp: Dictionary = GLData.load_json("res://data/gravelight/input_defaults.json")
	for a: String in ["jet_throttle_up", "jet_throttle_down", "jet_yaw_left", "jet_yaw_right", "jet_bomb", "jet_bail", "jet_missile", "jet_autoland"]:
		assert_true(keys.has(a), "%s hands the jet back" % a)
	for a: Variant in keys:
		assert_true(inp.has(str(a)), "%s is a real action" % str(a))
	assert_false(keys.has("bot_mode"), "the toggle itself is handled apart")
	assert_false(keys.has("jet_camera"), "a view key is not taking the stick")


# ================================================================== the jet: pure rules

func test_thickest_pack() -> void:
	var pts: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(3, 0, 1), Vector3(-2, 0, 2), Vector3(1, 0, -3),
		Vector3(60, 0, 60), Vector3(62, 0, 60)])
	var pk: Dictionary = JetBotPilot.thickest(pts, 8.0, 4)
	assert_false(pk.is_empty(), "four together are a pack")
	assert_eq(int(pk["n"]), 4)
	assert_lt((pk["pos"] as Vector3).length(), 3.0, "its centre is among them")
	assert_true(JetBotPilot.thickest(pts, 8.0, 5).is_empty(), "no pack of five")
	assert_true(JetBotPilot.thickest(PackedVector3Array(), 8.0, 1).is_empty(), "none at all")


func test_safety_radius() -> void:
	var friends: PackedVector3Array = PackedVector3Array([Vector3(30, 0, 0)])
	assert_false(JetBotPilot.bomb_safe(Vector3(0, 0, 0), friends, 35.0), "a friendly 30 m off: no bomb")
	assert_true(JetBotPilot.bomb_safe(Vector3(-10, 0, 0), friends, 35.0), "40 m off: the bomb goes")
	# a strafing run north (-z) at the pack: the rounds walk along the run
	var run: Vector3 = Vector3(0, 0, -1)
	assert_false(JetBotPilot.strafe_safe(Vector3.ZERO, run, PackedVector3Array([Vector3(5, 0, 40)]), 22.0, 60.0, 30.0), "a friendly on the run short of the pack")
	assert_false(JetBotPilot.strafe_safe(Vector3.ZERO, run, PackedVector3Array([Vector3(-4, 0, -25)]), 22.0, 60.0, 30.0), "a friendly just past it")
	assert_true(JetBotPilot.strafe_safe(Vector3.ZERO, run, PackedVector3Array([Vector3(40, 0, 0)]), 22.0, 60.0, 30.0), "40 m to the side: clear")
	assert_true(JetBotPilot.strafe_safe(Vector3.ZERO, run, PackedVector3Array([Vector3(0, 0, -120)]), 22.0, 60.0, 30.0), "far past it: clear")


func test_inside_bounds() -> void:
	var bc: Dictionary = {"center": [0.0, 0.0], "warn_m": 800.0}
	var out_aim: Vector3 = Vector3(1, 0.1, 0).normalized()
	assert_eq(JetBotPilot.inside_bounds(Vector3(100, 200, 0), out_aim, bc, 220.0), out_aim, "well inside: the aim is its own")
	var t: Vector3 = JetBotPilot.inside_bounds(Vector3(650, 200, 0), out_aim, bc, 220.0)
	assert_lt(t.x, -0.9, "past the inner ring heading out: turned for the centre")
	var back: Vector3 = Vector3(-1, 0, 0.2).normalized()
	assert_eq(JetBotPilot.inside_bounds(Vector3(650, 200, 0), back, bc, 220.0), back, "already heading in: left alone")


func test_turn_limited() -> void:
	var vel: Vector3 = Vector3(0, 0, -80)
	var ahead: Vector3 = Vector3(0.3, 0.1, -1).normalized()
	assert_eq(JetBotPilot.turn_limited(ahead, vel, deg_to_rad(60.0)), ahead, "a small turn: the aim is its own")
	var behind: Vector3 = Vector3(0.1, -0.2, 1).normalized()
	var t: Vector3 = JetBotPilot.turn_limited(behind, vel, deg_to_rad(60.0))
	var ang: float = rad_to_deg(Vector3(0, 0, -1).angle_to(Vector3(t.x, 0, t.z).normalized()))
	assert_almost_eq(ang, 60.0, 0.5, "an aim behind: turned no more than 60 degrees off the heading")
	assert_gt(t.x, 0.0, "on the aim's own side")
	assert_almost_eq(t.y, behind.y, 0.001, "its pitch kept")


# ================================================================== the jet: the state machine on a flight

func test_first_states() -> void:
	var f: JetFlight = _fly()
	assert_eq(JetBotPilot.initial_state(f), JetBotPilot.St.TAKEOFF, "on the strip: the take-off")
	_airborne(f, Vector3(12, 300, 300), Vector3(0, 0, -1), 90.0)
	assert_eq(JetBotPilot.initial_state(f), JetBotPilot.St.PATROL, "high in the air: the patrol")
	# the last seconds of a landing: low, gear down, sinking, near the strip
	_airborne(f, START + Vector3(0, 20, 60), Vector3(0, 0, -1), 60.0)
	f.s.gear_down = true
	f.s.gear_pos = 1.0
	f.s.vel.y = -2.0
	f.agl = 20.0
	var jp: JetBotPilot = JetBotPilot.new(f, 3)
	assert_eq(jp.state, JetBotPilot.St.WAIT, "switched on in a landing's last seconds: it waits")
	assert_null(jp.tick(DT), "and leaves the stick to the human")
	f.input_override = null


func test_takes_off_climbs_and_keeps_inside_the_bounds() -> void:
	var f: JetFlight = _fly("assisted")
	var jp: JetBotPilot = JetBotPilot.new(f, 11)
	var warn: float = float((GLData.table("jet").get("bounds", {}) as Dictionary).get("warn_m", 800.0))
	var worst: Array = [0.0]
	var gear_ok: Array = [true]
	var steep: Array = [0.0]
	var slow: Array = [INF]
	await _run(f, jp, 50.0, func(fl: JetFlight) -> void:
		worst[0] = maxf(float(worst[0]), _ring(fl.s.pos))
		if fl.phase == JetFlight.Phase.AIR and fl.agl > 30.0:
			steep[0] = maxf(float(steep[0]), rad_to_deg(asin(clampf(fl.s.fwd().y, -1.0, 1.0))))
			slow[0] = minf(float(slow[0]), fl.s.speed))
	assert_true(_alive(f), "still flying after 50 s")
	assert_eq(f.phase, JetFlight.Phase.AIR, "it took off")
	assert_false(f.crashed, "no crash")
	assert_gt(f.agl, 100.0, "and climbed (agl %.0f)" % f.agl)
	assert_lt(float(worst[0]), warn, "never as far out as the warning ring (%.0f of %.0f m)" % [worst[0], warn])
	assert_true(jp.state == JetBotPilot.St.PATROL or jp.state == JetBotPilot.St.CLIMB, "patrolling (%s)" % jp.state_name)
	assert_lt(float(steep[0]), 40.0, "the nose never hung up past 40 degrees (%.0f)" % steep[0])
	assert_gt(float(slow[0]), 40.0, "never slower than 40 m/s in the air (%.0f)" % slow[0])
	assert_true(gear_ok[0])


func test_fights_a_target_ahead() -> void:
	var f: JetFlight = _fly("assisted")
	_airborne(f, Vector3(12, 250, 300), Vector3(0, 0, -1), 95.0)
	var tgt: Node3D = DummyTarget.new()
	_host.add_child(tgt)
	tgt.global_position = Vector3(20, 255, -100)
	var jp: JetBotPilot = JetBotPilot.new(f, 5)
	await _run(f, jp, 4.0)
	assert_eq(jp.target, tgt, "the hostile ahead is its target")
	assert_eq(jp.state, JetBotPilot.St.FIGHT, "fighting")
	assert_gt(jp.shots_ticks, 0, "the cannon on the lead marker (%d ticks)" % jp.shots_ticks)
	assert_gt(f.guns().fired, 0, "rounds fired")
	tgt.queue_free()


func test_bomb_run_and_the_safety_radius() -> void:
	var f: JetFlight = _fly("assisted")
	_airborne(f, Vector3(12, 110, 400), Vector3(0, 0, -1), 85.0)
	var jp: JetBotPilot = JetBotPilot.new(f, 9)
	jp.test_pack = {"pos": Vector3(12, 0, -150), "n": 6}
	await _run(f, jp, 14.0)
	assert_gt(f.bombs_dropped, 0, "a bomb on the pack with nobody near (%d)" % f.bombs_dropped)
	# the same run with a friendly 10 m from the pack
	var f2: JetFlight = _fly("assisted")
	if not _alive(f2):
		f2 = f
	var friend: Node3D = Node3D.new()
	friend.add_to_group(&"players")
	_host.add_child(friend)
	friend.global_position = Vector3(22, 0, -150)
	_airborne(f2, Vector3(12, 110, 400), Vector3(0, 0, -1), 85.0)
	var b0: int = f2.bombs_dropped
	var jp2: JetBotPilot = JetBotPilot.new(f2, 9)
	jp2.test_pack = {"pos": Vector3(12, 0, -150), "n": 6}
	await _run(f2, jp2, 14.0)
	assert_eq(f2.bombs_dropped - b0, 0, "no bomb with a friendly 10 m from the pack")
	assert_gt(jp2.held_for_safety, 0, "the release held for them (%d)" % jp2.held_for_safety)
	friend.queue_free()


func test_goes_home_on_fuel() -> void:
	var f: JetFlight = _fly("assisted")
	_airborne(f, Vector3(12, 250, 300), Vector3(0, 0, -1), 95.0)
	var jp: JetBotPilot = JetBotPilot.new(f, 2)
	assert_eq(jp.home_reason(), "", "full tanks: not yet")
	f.s.fuel = 10.0
	assert_eq(jp.home_reason(), "fuel")
	jp.tick(DT)
	assert_eq(jp.state, JetBotPilot.St.HOME, "home")
	f.input_override = null


# ================================================================== the tank: pure rules

func test_tank_steering() -> void:
	var k: Dictionary = GLData.table("vehicle_bots").get("tank", {})
	var r: Vector2 = TankBotDriver.steer_to(Vector3.ZERO, 0.0, Vector3(0, 0, -20), k)
	assert_almost_eq(r.x, 0.0, 0.01, "dead ahead: no steer")
	assert_gt(r.y, 0.9, "full throttle")
	var right: Vector2 = TankBotDriver.steer_to(Vector3.ZERO, 0.0, Vector3(20, 0, -1), k)
	assert_gt(right.x, 0.5, "to the right: steer right")
	assert_eq(right.y, 0.0, "a pivot first")
	# the hull turns by -steer: a step of it turns toward the point
	var turned: float = 0.0 - right.x * 0.1
	assert_lt(absf(wrapf(atan2(-20.0, 1.0) - turned, -PI, PI)), absf(wrapf(atan2(-20.0, 1.0), -PI, PI)), "and the steer turns it toward the point")


func test_tank_where_it_may_stand() -> void:
	var g: Dictionary = {"drive_boxes": [[0.0, 0.0, 24.0, 24.0]], "drive_no_go": [[12.0, 12.0, 4.0]]}
	var grid: PackedVector3Array = TankBotDriver.stand_grid_for(g, 0.0, null, 2.0)
	assert_gt(grid.size(), 0, "some ground to stand on")
	for c: Vector3 in grid:
		var ok: bool = ShermanRules.may_stand(Transform3D(Basis.IDENTITY, c), [], g) or ShermanRules.may_stand(Transform3D(Basis(Vector3.UP, PI * 0.5), c), [], g)
		assert_true(ok, "every grid point is ground the hull may stand on (%s)" % str(c))
		assert_true(ShermanRules.in_boxes(c, g["drive_boxes"]) and not ShermanRules.in_no_go(c, g["drive_no_go"]), "inside the boxes, outside the disc")
	var k: Dictionary = GLData.table("vehicle_bots").get("tank", {})
	var friends: Array = [{"pos": Vector3(10, 0, 10), "downed": false}, {"pos": Vector3(30, 0, 30), "downed": true}]
	assert_eq(TankBotDriver.stand_score(Vector3(12, 0, 10), Vector3.ZERO, Vector3.INF, friends, k), INF, "never on top of a friendly")
	assert_eq(TankBotDriver.stand_score(Vector3(25, 0, 30), Vector3.ZERO, Vector3.INF, friends, k), INF, "never in a downed one's revive")
	var near_pack: float = TankBotDriver.stand_score(Vector3(0, 0, -16), Vector3.ZERO, Vector3.ZERO, [], k)
	var on_pack: float = TankBotDriver.stand_score(Vector3(0, 0, -1), Vector3.ZERO, Vector3.ZERO, [], k)
	assert_lt(near_pack, on_pack, "it stands off the pack, not in it")


func test_tank_fire_rules() -> void:
	var a: Dictionary = GLData.load_json("res://data/gravelight/sherman.json").get("assist", {})
	var hull: Transform3D = Transform3D.IDENTITY
	var muzzle: Vector3 = Vector3(0, 2.2, -3.0)
	var target: Vector3 = Vector3(0, 0.6, -25.0)
	var dead: Array = [{"pos": Vector3(0, 0, -25), "ok": true, "fire": false, "boss": false, "on_hull": false, "hp": 1.0, "lay": true, "under": false}]
	assert_true(TankBotDriver.shell_ok(target, target, dead, [], hull, muzzle, a), "the pack alone: the shell goes")
	assert_false(TankBotDriver.shell_ok(target, target, dead, [Vector3(2, 0, -25)], hull, muzzle, a), "a friendly by the burst: held")
	assert_false(TankBotDriver.shell_ok(target, target, dead, [Vector3(0, 0, -12)], hull, muzzle, a), "a friendly across the line: held")
	assert_false(TankBotDriver.shell_ok(target, Vector3(1, 0.6, -10), dead, [Vector3(1, 0, -10)], hull, muzzle, a), "the barrel's line meets a friendly now: held")
	assert_true(TankBotDriver.mg_line_clear(Vector3(0, 2, -3), Vector3(0, 1, -40), [Vector3(10, 0, -20)], 1.5), "the machine gun's line clear")
	assert_false(TankBotDriver.mg_line_clear(Vector3(0, 2, -3), Vector3(0, 1, -40), [Vector3(0.5, 0, -20)], 1.5), "a friendly on it: no burst")


func test_board_flag() -> void:
	TankBotDriver.board_override = null
	assert_false(TankBotDriver.may_board(), "off by default")
	TankBotDriver.board_override = true
	assert_true(TankBotDriver.may_board(), "the console's board on")
	TankBotDriver.board_override = null


## A hostile air target for the fight test (JetTargets' contract).
class DummyTarget extends Node3D:
	func _ready() -> void:
		add_to_group(JetTargets.GROUP)

	func jet_target_info() -> Dictionary:
		return {"pos": global_position, "vel": Vector3.ZERO, "radius": 6.0, "kind": &"demon", "hostile": true, "lock": true, "air": true}

	func take_hit(_amount: float, _by: int, _kind: StringName = &"cannon") -> bool:
		return false

	func is_alive() -> bool:
		return true


# ------------------------------------------------------------------ the fall (T-376) and the long landing

## Bot mode's canopy defender (JetBotPilot.Chute) breaks a latch on Direct (the most presses) with the melee key
## before it bites, through the canopy's melee_override only (the gun held here: a point-blank shot breaks it too).
func test_the_chute_defender_knifes_a_latch_off() -> void:
	var phase0: GameState.Phase = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.player_ids = [1]
	var ids: Array[int] = [1]
	Economy.reset(ids)
	GLSettings.values["jet_assist_level"] = "direct"
	_p.hp = _p.max_hp
	var c: Parachute = Parachute.drop(_p, Vector3(0, 500, 0), Vector3.ZERO)
	FallDemons.seed_next = 5
	var fd: FallDemons = FallDemons.begin(c, _p, null)
	fd.manual = true
	var cfg: Dictionary = ((GLData.load_json("res://data/gravelight/vehicle_bots.json") as Dictionary)["jet"] as Dictionary).duplicate()
	cfg["chute_fire_deg"] = -1.0   # (the gun held: a shot in the face also breaks a latch, and this is about the knife)
	var bot: JetBotPilot.Chute = JetBotPilot.Chute.new(cfg, 1)
	var dt: float = 1.0 / 60.0
	# to the hunt, the defender ticking all the while
	for i: int in int(9.0 / dt):
		bot.tick(c, dt)
		fd.advance(dt)
	fd._gap_t = 999.0
	var d: Nachtmahr = null
	for v: Variant in fd.demons:
		if is_instance_valid(v) and (v as Nachtmahr).is_alive():
			d = v
			break
	if d == null:
		d = fd.spawn(30.0)
	var m: FallDemons.Dm = fd._dm[d]
	d.set_sim(fd.pilot_pos() + Vector3(10, 0, 0), Vector3.ZERO)
	d.global_position = d.sim_pos()
	m.outcome = FallDemons.Out.LATCH
	fd._go(d, m, FallDemons.Dv.DIVE)
	var latched_seen: bool = false
	var hammered_on_latch: bool = false
	for i: int in int(4.0 / dt):
		bot.tick(c, dt)
		if fd.latched != null and c.melee_override:
			hammered_on_latch = true
		latched_seen = latched_seen or fd.latched != null
		fd.advance(dt)
		if i % 240 == 0:
			await get_tree().physics_frame
	assert_gt(bot.dives_faced, 0, "it saw the dive")
	assert_true(latched_seen, "the demon latched on")
	assert_true(hammered_on_latch and bot.hammers >= int(fd.latch_need), "it hammered the knife (%d presses, %d needed)" % [bot.hammers, fd.latch_need])
	assert_eq(int(fd.stats["knifed"]), 1, "knifed off")
	assert_eq(int(fd.stats["bites"]), 0, "before the bite")
	assert_null(fd.latched)
	JetBotPilot.Chute.release(c)
	assert_false(c.melee_override or c.fire_override or c.aim_override != null, "the doors handed back")
	GameState.phase = phase0


## Its own long-landing check: the touchdown point the sink puts down the strip.
func test_touchdown_along_the_strip() -> void:
	var e: Dictionary = JetAutoland.ends(_af.strip)[0]   # threshold at START, heading -Z
	var thr: Vector3 = e["thr"]
	# 20 m up, sinking 4 m/s at 60 m/s: 5 s, 300 m on from 100 m before the threshold
	var td: float = JetBotPilot.touchdown_along(thr + Vector3(0, 20, 100), Vector3(0, -4, -60), 20.0, e)
	assert_almost_eq(td, 200.0, 0.5)
	assert_lt(td, 340.0 * 0.667, "inside the first two thirds: lands")
	var td2: float = JetBotPilot.touchdown_along(thr + Vector3(0, 30, -50), Vector3(0, -3, -60), 30.0, e)
	assert_gt(td2, 340.0 * 0.667, "the long one: goes round")
	assert_eq(JetBotPilot.touchdown_along(thr, Vector3(0, 1, -60), 10.0, e), -INF, "climbing: no touchdown")


## The tank's stuck rule (the cause of the hull that never moved: a pivot refused by a wall beside it was not counted
## as stuck, since only a refused roll was, so it pivoted into the wall for the whole fight).
func test_tank_refused_pivot_is_stuck() -> void:
	var k: Dictionary = {"still_turn_rad": 0.001}
	assert_true(TankBotDriver.still_tick(true, 0.0, 0.0, k), "a pivot asked, the hull not turning: stuck")
	assert_false(TankBotDriver.still_tick(true, 0.0, 0.01, k), "a pivot that turns: not stuck")
	assert_false(TankBotDriver.still_tick(true, 1.2, 0.0, k), "rolling: not stuck")
	assert_false(TankBotDriver.still_tick(false, 0.0, 0.0, k), "holding: not stuck")
	assert_eq(TankBotDriver.back_dir(true, true), -1.0, "astern when it may")
	assert_eq(TankBotDriver.back_dir(false, true), 1.0, "ahead when astern is shut")
	assert_eq(TankBotDriver.back_dir(false, false), -1.0, "neither: astern (and the point is dropped)")


## The landing pattern's gate and initial point (round 3: the key only lined up, on the glide path, at the speed).
func test_landing_gate_and_initial_point() -> void:
	var k: Dictionary = GLData.table("vehicle_bots").get("jet", {})
	assert_eq(JetBotPilot.gate_code(5.0, 2.0, 4.0, 3.0, k), 0, "lined up, on the path, at the speed: press")
	assert_eq(JetBotPilot.gate_code(30.0, 2.0, 4.0, 3.0, k), 1, "30 m off the line: no")
	assert_eq(JetBotPilot.gate_code(5.0, 12.0, 4.0, 3.0, k), 2, "12 degrees off the heading: no")
	assert_eq(JetBotPilot.gate_code(5.0, 2.0, 40.0, 3.0, k), 3, "40 m over the path: no")
	assert_eq(JetBotPilot.gate_code(5.0, 2.0, 4.0, 20.0, k), 4, "20 m/s fast: no")
	var jt: Dictionary = GLData.table("jet")
	var bc: Dictionary = jt.get("bounds", {})
	var rw: Dictionary = jt.get("runway", {})
	var cen: Array = rw.get("center", [-230.0, 0.0, 66.0])
	var d: Array = rw.get("dir", [-1.0, 0.0, 0.0])
	var dir: Vector3 = Vector3(float(d[0]), float(d[1]), float(d[2])).normalized()
	var thr: Vector3 = Vector3(float(cen[0]), float(cen[1]), float(cen[2])) - dir * float(rw.get("length", 340.0)) * 0.5
	var b: float = JetBotPilot.ip_back_for(thr, dir, 1.0, bc, k)
	var c: Array = bc.get("center", [12.0, 20.0])
	var ip: Vector3 = thr - dir * b
	assert_true(b >= float(k.get("ip_min_back_m", 400.0)) and b <= float(k.get("ip_back_m", 800.0)), "the initial point %.0f m out" % b)
	assert_true(Vector2(ip.x - float(c[0]), ip.z - float(c[1])).length() <= float(bc.get("turn_m", 900.0)), "inside turn_m")
	var lm: Dictionary = GLData.table("jet_landing").get("autoland", {})
	assert_true(JetAutoland.path_height(b, lm) >= float(lm.get("min_agl_m", 30.0)), "the glide path there is over the auto-land's lowest capture height")
