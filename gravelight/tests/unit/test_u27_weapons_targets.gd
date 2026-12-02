extends GutTest
## UPDATE 27 (T-365, the first commit): JetTargets is the one path. The cannon hits any jet_target (not only the
## flight's demons), a burst hits every target inside its radius plus the target's, the lead marker works on any
## hostile air target, a Nachtmahr answers the contract, the line of sight sees through a target's own collider but
## not through the world. A world of its own (SubViewport, own_world_3d).

const DT: float = 1.0 / 60.0
const PID: int = 1
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _round_before: int
var _phase_before: GameState.Phase


func before_each() -> void:
	seed(7)
	GLSettings.values["gore"] = "off"
	GLSettings.values["jet_lead_indicator"] = true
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
	_box(Vector3(-3000, -2, -3000), Vector3(3000, 0, 3000))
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


func test_the_cannon_hits_any_jet_target() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 0.0)
	f.guns().cc["spread_deg"] = 0.0
	var gun: Vector3 = f.s.pos + f.s.basis * JetGunnery.gun_centre(f.guns().cc)
	var tgt: Node3D = _dummy(gun + Vector3(0, -0.5, -250.0), 150.0)
	assert_eq(JetTargets.all(get_tree()).size(), 1, "the dummy is a live jet_target")
	for i: int in 8:
		f.fire_cannon_once()
	for i: int in 40:
		f.guns().tick(DT)
	var hits: Array = tgt.get("hits")
	assert_gt(hits.size(), 0, "rounds struck the generic target (%d)" % hits.size())
	if not hits.is_empty():
		assert_eq(hits[0][2], &"cannon", "kind cannon")
		assert_eq(int(hits[0][1]), PID, "the pilot's")
		assert_almost_eq(float(hits[0][0]), float(f.guns().cc["demon_damage"]), 0.001, "the cannon's demon damage")
	assert_eq(f.guns().hits_target, hits.size(), "counted as target hits, not demon hits")
	assert_eq(f.guns().hits_demon, 0)
	assert_false(bool(tgt.call(&"is_alive")), "destroyed")
	assert_eq(f.guns().target_kills, 1)
	f.queue_free()


func test_rounds_pass_a_target_outside_its_radius() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 0.0)
	f.guns().cc["spread_deg"] = 0.0
	var gun: Vector3 = f.s.pos + f.s.basis * JetGunnery.gun_centre(f.guns().cc)
	var tgt: Node3D = _dummy(gun + Vector3(9.0, 0, -250.0))
	tgt.set("radius", 2.0)
	for i: int in 8:
		f.fire_cannon_once()
	for i: int in 40:
		f.guns().tick(DT)
	assert_eq((tgt.get("hits") as Array).size(), 0, "9 m off the line with a 2 m radius: missed")
	f.queue_free()


func test_a_demon_is_a_jet_target() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 85.0)
	var d: Nachtmahr = f.spawn_demon(Vector3(0, 200, -300))
	d.manual = true
	assert_true(d.is_in_group(JetTargets.GROUP), "in the group")
	var inf: Dictionary = JetTargets.info(d)
	assert_eq(inf["kind"], &"demon")
	assert_true(bool(inf["hostile"]) and bool(inf["lock"]) and bool(inf["air"]))
	assert_almost_eq(float(inf["radius"]), float(JetAssist.pick(f, GLData.table("jet")["demons"]["hit_radius"], 0.0)), 0.001, "the hit radius the cannon used")
	assert_eq(inf["pos"], d.global_position)
	assert_eq(inf["vel"], d.vel)
	# one missile kills an ordinary demon whatever its health; a cannon round does not
	d.hp = 5000.0
	assert_false(JetTargets.hit(d, 60.0, PID, &"cannon"), "a round: hurt, not down")
	assert_true(JetTargets.hit(d, 10.0, PID, &"missile"), "an Irrlicht: down")
	assert_eq(f.demon_kills, 1, "the flight counts it")
	f.queue_free()


func test_a_burst_hits_every_target_in_its_radius_plus_theirs() -> void:
	var a: Node3D = _dummy(Vector3(0, 100, 0))
	var b: Node3D = _dummy(Vector3(9.5, 100, 0))      # radius 3: 9.5 <= 7 + 3
	var c: Node3D = _dummy(Vector3(10.5, 100, 0))     # 10.5 > 7 + 3
	var r: Vector2i = JetTargets.burst(get_tree(), Vector3(0, 100, 0), 7.0, 120.0, PID, &"missile")
	assert_eq(r, Vector2i(2, 2), "two hit, both destroyed (%s)" % r)
	assert_eq((a.get("hits") as Array).size(), 1)
	assert_eq((b.get("hits") as Array).size(), 1)
	assert_eq((c.get("hits") as Array).size(), 0, "outside")
	assert_eq((a.get("hits") as Array)[0][2], &"missile")


func test_a_bomb_burst_hits_jet_targets() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 60, 0), Vector3(0, 0, -1), 0.0)
	var tgt: Node3D = _dummy(Vector3(0, 1.5, 0), 99999.0)
	tgt.set("air", false)
	var b: JetFlight.JetBomb = JetFlight.JetBomb.new()
	b.cfg = JetRules.bomb_cfg(1000.0, GLData.table("jet")["bombs"])
	b.by_player = PID
	b.flight = f
	_host.add_child(b)
	b.global_position = Vector3(0, 20, 0)
	var t: float = 0.0
	while is_instance_valid(b) and not b.is_queued_for_deletion() and t < 5.0:
		b.step(DT)
		t += DT
	var hits: Array = tgt.get("hits")
	assert_eq(hits.size(), 1, "the bomb's blast hit the ground target")
	if hits.size() == 1:
		assert_eq(hits[0][2], &"bomb")
		assert_eq(int(hits[0][1]), PID)
	f.queue_free()


func test_the_lead_marker_works_on_any_hostile_air_target() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 85.0)
	var tgt: Node3D = _dummy(Vector3(40, 205, -300))
	tgt.set("vel", Vector3(-60, 0, 0))
	var r: Dictionary = f.hud_readout()
	assert_true((r["lead"] as Vector3).is_finite(), "a lead marker with no demon at all")
	assert_lt((r["lead"] as Vector3).x, tgt.global_position.x, "ahead of it along its flight")
	assert_eq(r["lead_of"], tgt.global_position)
	tgt.set("air", false)
	assert_false((f.hud_readout()["lead"] as Vector3).is_finite(), "not on a ground target")
	tgt.set("air", true)
	tgt.set("hostile", false)
	assert_false((f.hud_readout()["lead"] as Vector3).is_finite(), "not on a friendly one (a school drogue)")
	tgt.set("hostile", true)
	GLSettings.values["jet_lead_indicator"] = false
	assert_false((f.hud_readout()["lead"] as Vector3).is_finite(), "the setting off: none")
	GLSettings.values["jet_lead_indicator"] = true
	var many: Array = f.guns().leads(f.xf_now(), f.s.vel)
	assert_eq(many.size(), 1)
	f.queue_free()


func test_line_of_sight() -> void:
	var from: Vector3 = Vector3(0, 50, 0)
	var to: Vector3 = Vector3(0, 50, -200)
	assert_true(JetTargets.line_clear(_host, from, to), "open sky")
	_box(Vector3(-20, 0, -110), Vector3(20, 80, -100))
	await get_tree().physics_frame
	assert_false(JetTargets.line_clear(_host, from, to), "a hill between")
	# a target with its own collider: the hit is on it, so it is seen
	var inside: Vector3 = Vector3(0, 50, -101.0)    # (the box's face is 1 m in front of it)
	assert_true(JetTargets.line_clear(_host, from, inside, 2.0), "the hit is within near_m of the target")
	assert_false(JetTargets.line_clear(_host, from, Vector3(0, 50, -108.0), 2.0), "deep behind the face: hidden")


func test_a_remote_targets_hit_is_not_applied_here() -> void:
	var tgt: Node3D = _dummy(Vector3(0, 100, 0))
	tgt.set("remote", true)
	assert_true(JetTargets.is_remote(tgt))
	assert_false(JetTargets.hit(tgt, 500.0, PID, &"missile"), "sent to its owner (no hub here: dropped), not applied")
	assert_eq((tgt.get("hits") as Array).size(), 0)
	assert_true(JetTargets.apply_hit(tgt, 500.0, PID, &"missile"), "the owner's handler applies it")
