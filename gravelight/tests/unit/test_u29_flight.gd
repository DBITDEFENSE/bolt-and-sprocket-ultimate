extends GutTest
## UPDATE 29 (T-392): the flight's nodes that draw particles leave the scene hidden and are freed two frames on
## (JetFlight.retire: the flight's model, the follower's model, the camera); the rearm pass (JetWeapons: a store
## under its load, low over the runway for hold_s, and the ground crew's load is aboard); the dry switch (the fire key
## on an empty weapon goes over to the loaded one, Easy and Assisted); the cannon's near miss (Easy and Assisted).
## A world of its own (SubViewport, own_world_3d), the jet flown by hand (JetFlight.manual), as test_u27_weapons does.

const DT: float = 1.0 / 60.0
const PID: int = 1
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"
const STRIP: Dictionary = {"center": Vector3(0, 0, -100), "dir": Vector3(0, 0, -1), "length": 600.0, "width": 40.0}

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _round_before: int
var _phase_before: GameState.Phase
var _level_before: Variant


func before_each() -> void:
	seed(29)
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
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(8000, 2, 8000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.strip = STRIP
	await get_tree().physics_frame


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	GLSettings.values["jet_assist_level"] = _level_before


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
	f.agl = pos.y
	f.global_transform = Transform3D(f.s.basis, f.s.pos)
	var w: JetWeapons = _w(f)
	if w != null:
		w.proj.manual = true
	return f


func _w(f: JetFlight) -> JetWeapons:
	return JetMods.find(f, &"JetWeapons") as JetWeapons


func _pc() -> Dictionary:
	return GLData.table("jet_weapons").get("rearm_pass", {})


func _dummy(at: Vector3, radius: float = 3.0, hostile: bool = true) -> Node3D:
	var d: Node3D = (load(DUMMY) as GDScript).new() as Node3D
	d.set("hp", 100000.0)
	d.set("radius", radius)
	d.set("hostile", hostile)
	_host.add_child(d)
	d.global_position = at
	return d


func _emitter_node() -> Node3D:
	var n: Node3D = Node3D.new()
	var p: GPUParticles3D = GPUParticles3D.new()
	p.emitting = true
	n.add_child(p)
	return n


# ------------------------------------------------------------------ the particles: hidden, then freed

func test_retire_hides_now_and_frees_two_frames_on() -> void:
	var n: Node3D = _emitter_node()
	_host.add_child(n)
	JetFlight.retire(n)
	assert_true(is_instance_valid(n) and not n.is_queued_for_deletion(), "not freed in the frame it is retired")
	assert_false(n.visible, "hidden at once (the frame being drawn leaves it out)")
	assert_eq(n.process_mode, Node.PROCESS_MODE_DISABLED, "and it runs no more")
	await get_tree().process_frame
	assert_true(is_instance_valid(n) and not n.is_queued_for_deletion(), "still there one frame on")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(n), "freed two frames on")


func test_retire_outlives_a_parent_freed_this_frame() -> void:
	var parent: Node3D = Node3D.new()
	_host.add_child(parent)
	parent.global_position = Vector3(10, 20, 30)
	var n: Node3D = _emitter_node()
	parent.add_child(n)
	n.position = Vector3(1, 2, 3)
	JetFlight.retire(n, _host)
	parent.queue_free()
	assert_eq(n.get_parent(), _host, "moved out from under the parent")
	assert_almost_eq(n.global_position, Vector3(11, 22, 33), Vector3.ONE * 0.001, "where it was")
	await get_tree().process_frame
	assert_false(is_instance_valid(parent), "the parent went this frame")
	assert_true(is_instance_valid(n) and not n.visible, "the retired node is still there, hidden")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(n), "and gone two frames on")


func test_retire_off_the_tree_and_twice() -> void:
	var n: Node3D = _emitter_node()
	JetFlight.retire(n)
	assert_true(n.is_queued_for_deletion(), "off the tree: freed at once")
	JetFlight.retire(n)
	JetFlight.retire(null)
	await get_tree().process_frame
	assert_false(is_instance_valid(n), "retiring it twice, or nothing, is harmless")


func test_a_flight_that_ends_retires_its_model() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 80.0)
	var model: Node3D = f._model
	assert_not_null(model, "the flight has a model")
	f._finish(false)
	assert_eq(f.phase, JetFlight.Phase.DONE)
	assert_false(_host.get_tree().get_nodes_in_group(&"jet_flights").has(f) and not f.is_queued_for_deletion(), "the flight is on its way out")
	assert_true(is_instance_valid(model) and not model.is_queued_for_deletion(), "its model is not freed with it in the same frame")
	assert_false(model.visible, "but hidden")
	await get_tree().process_frame
	assert_false(is_instance_valid(f), "the flight is gone")
	assert_true(is_instance_valid(model), "the model one frame longer")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(model), "then freed")


func test_a_flight_freed_from_outside_takes_its_model_along() -> void:
	var f: JetFlight = _fly_at(Vector3(0, 200, 0), Vector3(0, 0, -1), 80.0)
	var model: Node3D = f._model
	f.queue_free()
	await get_tree().process_frame
	assert_false(is_instance_valid(f))
	assert_false(is_instance_valid(model), "nothing is moved out of a flight the tree lets go of (a map change)")


func test_the_followers_model_is_retired() -> void:
	var fo: JetHub.JetFollower = JetHub.JetFollower.new()
	fo.pilot = _p
	fo.airframe = _af
	_host.add_child(fo)
	var model: Node3D = fo._model
	assert_not_null(model)
	fo.leave()
	assert_true(fo.is_queued_for_deletion())
	assert_true(is_instance_valid(model) and not model.is_queued_for_deletion() and not model.visible, "hidden, not freed in the same frame")
	assert_eq(model.get_parent(), _host)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(model), "freed two frames on")


# ------------------------------------------------------------------ the rearm pass

func test_the_gate() -> void:
	var pc: Dictionary = _pc()
	var side: float = float(pc["side_m"])
	var top: float = float(pc["max_agl_m"])
	assert_true(JetWeapons.in_gate(Vector3(0, top - 1.0, -100), top - 1.0, STRIP, pc), "over the middle, under the height")
	assert_false(JetWeapons.in_gate(Vector3(0, top + 1.0, -100), top + 1.0, STRIP, pc), "too high")
	assert_true(JetWeapons.in_gate(Vector3(side - 1.0, 50, -100), 50.0, STRIP, pc), "inside the side")
	assert_false(JetWeapons.in_gate(Vector3(side + 1.0, 50, -100), 50.0, STRIP, pc), "outside it")
	assert_true(JetWeapons.in_gate(Vector3(0, 50, -400 - side + 1.0), 50.0, STRIP, pc), "the far end is rounded")
	assert_false(JetWeapons.in_gate(Vector3(0, 50, -400 - side - 1.0), 50.0, STRIP, pc), "and past it is out")
	assert_false(JetWeapons.in_gate(Vector3(0, 50, -100), 50.0, {}, pc), "no runway, no gate")
	assert_almost_eq(JetWeapons.gate_dist(Vector3(30, 90, 250), STRIP), Vector2(30, 50).length(), 0.001, "the distance is to the centre line's nearest point")


func test_a_low_pass_over_the_runway_loads_the_jet() -> void:
	var pc: Dictionary = _pc()
	assert_true(bool(pc["on"]), "the pass is on")
	var f: JetFlight = _fly_at(Vector3(0, 60, -100), Vector3(0, 0, -1), 80.0)
	var w: JetWeapons = _w(f)
	w.missiles = 0
	w.rockets = 5
	f.ammo = 40
	f.bombs = 1
	f.s.fuel = 41.0
	f.hurt(20.0, "all")
	var hp: float = f.health
	var hold: float = float(pc["hold_s"])
	var t: float = 0.0
	while t < hold - DT * 1.5:
		w._rearm_pass(f, true, DT)
		t += DT
	assert_eq(w.missiles, 0, "not before hold_s (%.2f s in)" % t)
	w._rearm_pass(f, true, DT)
	w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, w.capacity(), "the Irrlicht are aboard")
	assert_eq(w.rockets, int(GLData.table("jet_weapons")["rocket"]["count"]), "the Hagel")
	assert_eq(f.ammo, int(GLData.table("jet")["cannon"]["ammo"]), "the cannon's rounds")
	assert_eq(f.bombs, int(GLData.table("jet")["bombs"]["count"]), "the bombs")
	assert_eq(w.passes, 1)
	assert_almost_eq(f.s.fuel, 41.0, 0.001, "no fuel: that is a landing's")
	assert_almost_eq(f.health, hp, 0.001, "no repair either")
	assert_almost_eq(w.pass_cd, float(pc["cooldown_s"]), DT * 1.5, "the crew needs cooldown_s for the next load")
	# spent again at once: nothing until the crew is ready
	w.missiles = 0
	for i: int in int((float(pc["cooldown_s"]) - 0.5) / DT):
		w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, 0, "inside the cooldown no second load")
	assert_false(w.pass_wanted(), "and the HUD does not point at the runway meanwhile")
	for i: int in int((0.5 + hold) / DT) + 3:
		w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, w.capacity(), "after it, the next")
	assert_eq(w.passes, 2)
	f.queue_free()


func test_no_load_too_high_off_the_runway_full_or_switched_off() -> void:
	var pc: Dictionary = _pc()
	var top: float = float(pc["max_agl_m"])
	var f: JetFlight = _fly_at(Vector3(0, top + 30.0, -100), Vector3(0, 0, -1), 80.0)
	var w: JetWeapons = _w(f)
	var n: int = int(float(pc["hold_s"]) / DT) + 5
	w.missiles = 0
	for i: int in n:
		w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, 0, "over the gate's height: nothing")
	assert_true(w.pass_wanted(), "the HUD points at the runway (the Irrlicht are gone, the crew is ready)")
	f.s.pos = Vector3(float(pc["side_m"]) + 40.0, 50, -100)
	f.agl = 50.0
	for i: int in n:
		w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, 0, "beside the gate: nothing")
	f.s.pos = Vector3(0, 50, -100)
	for i: int in n:
		w._rearm_pass(f, false, DT)
	assert_eq(w.missiles, 0, "not in the air (the roll, the rollout): nothing")
	w._pc = pc.duplicate()
	w._pc["on"] = false
	for i: int in n:
		w._rearm_pass(f, true, DT)
	assert_eq(w.missiles, 0, "switched off (rearm_pass.on false): nothing, as before UPDATE 29")
	assert_false(w.pass_wanted())
	w._pc = pc
	w.rearm()
	for i: int in n:
		w._rearm_pass(f, true, DT)
	assert_eq(w.passes, 0, "a full jet takes nothing (and the crew's load is not used up)")
	assert_almost_eq(w.pass_cd, 0.0, 0.001)
	f.queue_free()


func test_the_pass_through_the_flights_own_step() -> void:
	# the whole path: JetFlight.step -> JetWeapons.jet_step -> the pass, on each level (it flies nothing, so Direct too)
	for lv: StringName in [&"easy", &"assisted", &"direct"]:
		var f: JetFlight = _fly_at(Vector3(0, 70, 150), Vector3(0, 0, -1), 80.0, lv)
		var w: JetWeapons = _w(f)
		w.missiles = 1
		f.ammo = 0
		var t: float = 0.0
		while t < 4.0 and w.passes == 0 and f.phase == JetFlight.Phase.AIR:
			f.input_override = {"aim": Vector3(0, 0, -1)} if lv != &"direct" else {"pitch": 0.0, "roll": 0.0, "throttle_set": 0.7}
			f.step(DT)
			t += DT
		assert_eq(w.passes, 1, "%s: the load came aboard on the way down the runway (%.1f s, %.0f m up)" % [lv, t, f.agl])
		assert_eq(f.ammo, int(GLData.table("jet")["cannon"]["ammo"]), "%s: the cannon is full" % lv)
		f.queue_free()
		await get_tree().process_frame


# ------------------------------------------------------------------ the dry switch

func test_the_fire_key_on_an_empty_weapon_goes_over_to_the_loaded_one() -> void:
	var on: Dictionary = GLData.table("jet_weapons")["dry_switch"]["on"]
	assert_true(bool(on["easy"]) and bool(on["assisted"]) and not bool(on["direct"]), "Easy and Assisted, not Direct")
	for lv: StringName in [&"easy", &"assisted", &"direct"]:
		var f: JetFlight = _fly_at(Vector3(0, 400, 0), Vector3(0, 0, -1), 80.0, lv)
		var w: JetWeapons = _w(f)
		w.missiles = 0
		var full: int = w.rockets
		f.input_override = {"missile": true}
		for i: int in 30:
			f.step(DT)
		if bool(on[String(lv)]):
			assert_eq(w.mode, JetWeapons.Mode.ROCKET, "%s: the Irrlicht gone, the key brings the Hagel to hand" % lv)
			assert_lt(w.rockets, full, "%s: and fires it with the same press (%d left of %d)" % [lv, w.rockets, full])
			assert_eq(w.dry_switches, 1, "%s: one switch" % lv)
			# the next load brings the Irrlicht back to hand
			w.take_load(f)
			assert_eq(w.mode, JetWeapons.Mode.MISSILE, "%s: the load aboard, the Irrlicht are in hand again" % lv)
			# and the other way: the Hagel gone, the Irrlicht aboard
			f.input_override = {}
			for i: int in 60:
				f.step(DT)
			w.mode = JetWeapons.Mode.ROCKET
			w.rockets = 0
			var fired: int = w.fired_missiles
			f.input_override = {"missile": true}
			f.step(DT)
			assert_eq(w.mode, JetWeapons.Mode.MISSILE, "%s: the Hagel gone, the key brings the Irrlicht to hand" % lv)
			assert_eq(w.fired_missiles, fired + 1, "%s: and one leaves its rail" % lv)
		else:
			assert_eq(w.mode, JetWeapons.Mode.MISSILE, "%s: no switch: the weapon in hand stays" % lv)
			assert_eq(w.rockets, full, "%s: and nothing is fired" % lv)
		# both empty: nothing changes hands
		w.missiles = 0
		w.rockets = 0
		var m: int = w.mode
		f.input_override = {"missile": true}
		for i: int in 5:
			f.step(DT)
		assert_eq(w.mode, m, "%s: both empty, nothing changes hands" % lv)
		f.queue_free()
		await get_tree().process_frame


# ------------------------------------------------------------------ the cannon's near miss

## One round flown past `target` `off` m from its centre (a 20 m step straight down -z): did it burst on something?
func _round_past(g: JetGunnery, target: Node3D, off: float) -> bool:
	var c: Vector3 = target.global_position
	return g._resolve(c + Vector3(off, 0, 10), c + Vector3(off, 0, -10), [], 0.3)


func test_a_near_miss_bursts_on_a_hostile_on_easy_and_assisted() -> void:
	var nm: Dictionary = GLData.table("jet")["cannon"]["near_miss"]
	assert_gt(float(nm["easy"]), float(nm["assisted"]), "Easy's is the wider")
	assert_gt(float(nm["assisted"]), 0.0)
	assert_eq(float(nm["direct"]), 0.0, "Direct has none")
	var r: float = 4.0
	for lv: StringName in [&"easy", &"assisted", &"direct"]:
		var f: JetFlight = _fly_at(Vector3(0, 400, 0), Vector3(0, 0, -1), 80.0, lv)
		var g: JetGunnery = f.guns()
		var k: float = float(nm[String(lv)])
		var foe: Node3D = _dummy(Vector3(0, 400, -300), r)
		var friend: Node3D = _dummy(Vector3(200, 400, -300), r, false)
		g._near_t = 0
		g._gather_targets()
		assert_almost_eq(g.near_k, k, 0.0001, "%s: the level's number" % lv)
		assert_true(_round_past(g, foe, r - 0.2), "%s: inside the target's own radius is a hit as ever" % lv)
		assert_false(_round_past(g, foe, r * (1.0 + k) + 0.2), "%s: past %.2f m it is a miss" % [lv, r * (1.0 + k)])
		if k > 0.0:
			assert_true(_round_past(g, foe, r * (1.0 + k) - 0.2), "%s: %.2f m off a %.0f m target bursts on it" % [lv, r * (1.0 + k) - 0.2, r])
		assert_false(_round_past(g, friend, r + 0.2), "%s: a target that is no enemy (the school's drogue) gets no near miss" % lv)
		# (a Nachtmahr's hit radius is already the level's own: no near miss on top of it)
		var demon: Node3D = _dummy(Vector3(-200, 400, -300), r)
		demon.set("kind", JetGunnery.NEAR_NOT_KIND)
		g._gather_targets()
		assert_true(_round_past(g, demon, r - 0.2), "%s: a demon is hit inside its radius" % lv)
		assert_false(_round_past(g, demon, r + 0.2), "%s: a demon gets no near miss" % lv)
		demon.free()
		foe.free()
		friend.free()
		f.queue_free()
		await get_tree().process_frame


# ------------------------------------------------------------------ the table

func test_every_number_changed_has_its_old_value_beside_it() -> void:
	var pc: Dictionary = _pc()
	assert_true(str(pc.get("_t392_doc", "")).length() > 20, "rearm_pass says what was there before")
	for k: String in ["on", "side_m", "max_agl_m", "hold_s", "cooldown_s", "dry_text", "done_text", "mark_text", "mark_low_text", "mark_up_m"]:
		assert_true(pc.has(k), "rearm_pass.%s is in the table" % k)
	assert_true(str(GLData.table("jet_weapons")["dry_switch"].get("_t392_doc", "")).length() > 20, "dry_switch says what was there before")
	assert_true(str(GLData.table("jet")["cannon"].get("_t392_doc", "")).length() > 20, "the cannon's near_miss says what was there before")
	assert_gt(float(pc["max_agl_m"]), float(GLData.table("jet_assist")["instructor"]["floor_m"]["easy"]) + 20.0, "the gate's height is well over Easy's floor (%s m): a pilot on Easy can get under it" % str(GLData.table("jet_assist")["instructor"]["floor_m"]["easy"]))
