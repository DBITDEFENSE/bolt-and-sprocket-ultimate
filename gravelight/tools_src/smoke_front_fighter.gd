extends Node
## Both fields in one scene, one continuous flight each way. The test pilot
## sends aim and throttle only. No position writes after seating.
var map: MapRoot
var hub: JetHub
var jet: Ho229Airframe
var p: Player
var failures := 0
var stride := 8

func _ready() -> void:
	ProfileSave.path = "user://_qa_front_fighter_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_front_fighter_settings.cfg"
	GLSettings.values["jet_assist_level"] = "easy"
	GLSettings.values["homage_bosses"] = false
	GameState.bot_count = 0
	Campaign.reset()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[fighter] ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _run() -> void:
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for i in 30:
		await get_tree().physics_frame
	map.get_node("Gameplay/InnOpening").cancel()
	for zone: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zone)
	p = map.player
	hub = JetHub.find(get_tree())
	jet = hub.front.jet
	for part in Ho229Airframe.PARTS:
		jet.install(part, true)
	p.global_position = hub.front.exit_point(0)
	p.velocity = Vector3.ZERO
	var rescues := BoundsGuard.rescues_total
	for to: int in [1, 0]:
		if failures:
			break
		await _leg(to)
	_check(BoundsGuard.rescues_total == rescues, "no unintended rescues")
	if not failures:
		await _losses()
	print("[fighter] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)


func _board() -> JetFlight:
	hub.set_turnaround(jet, 0.0)
	p.look_at(Vector3(jet.global_position.x, p.global_position.y, jet.global_position.z))
	p.set_look_pitch(-0.12)
	for i in 6:
		await get_tree().physics_frame
	# The valley apron unloads people clear of the wing. Walk back up to
	# the nose until the ordinary use ray actually sees its cockpit.
	if p._probe_interactable() != jet:
		Input.action_press("move_forward")
		for i in 75:
			await get_tree().physics_frame
			if p._probe_interactable() == jet:
				break
		Input.action_release("move_forward")
	_check(p._probe_interactable() == jet, "cockpit reachable at %s" % p.global_position)
	p.use_interactable(jet)
	var f := p.carry as JetFlight
	_check(f != null and hub.is_flying(p.player_id), "accepted flight on available strip")
	if f != null:
		f.set_physics_process(false)
	return f


func _leg(to: int) -> void:
	var f := await _board()
	if f == null:
		return
	var dest: Dictionary = hub.front.strip(to)
	var from: Dictionary = hub.front.strip(1 - to)
	var pilot := JetTestPilot.new(f, false, true)
	var state := "takeoff"
	var heading: Vector3 = dest.dir
	var threshold: Vector3 = dest.center - heading * dest.length * 0.5
	var prev := ""
	var rollout := false
	var stop := Vector3.ZERO
	var airborne := false
	_check(JetRules.on_strip(f.s.pos, from), "wheels on departure strip")
	for i in 60 * 115:
		if state != prev or i % 600 == 0:
			print("[fighter] t=%d %s at %s, speed %.1f, guide %s" % [i / 60, state, f.s.pos, f.s.speed, f.strip.airport])
			prev = state
		if f.phase == JetFlight.Phase.ROLLOUT:
			if not rollout:
				_check(JetRules.on_strip(f.s.pos, dest), "wheels touch the intended runway at %s" % f.s.pos)
			rollout = true
			state = "rollout"
		match state:
			"takeoff":
				f.input_override = pilot.take_off(from.dir)
				if f.phase == JetFlight.Phase.AIR and f.agl > 40.0:
					airborne = true
					state = "outbound"
			"outbound":
				f.input_override = pilot.cruise(from.dir, 82.0, 60.0, {"throttle":-1.0})
				if (threshold - f.s.pos).dot(heading) > (1170.0 if to == 1 else 960.0):
					pilot.turn_side(1)
					state = "base"
			"base":
				f.input_override = pilot.base(dest, heading, 50.0, 54.0, {"throttle":-1.0})
				if pilot.off_heading(heading) < 12.0 and absf(pilot.off_line(dest, heading)) < 25.0:
					state = "final"
			"final", "rollout":
				f.input_override = pilot.final(dest, heading, 42.0)
		stop = f.s.pos
		f.step(1.0 / 60.0)
		if f.phase == JetFlight.Phase.DONE:
			break
		if i % stride == 0:
			await get_tree().physics_frame
	_check(airborne and rollout and f.landed and f.phase == JetFlight.Phase.DONE, "landing completed at %s" % stop)
	_check(hub.front.dock == to and jet.global_position.distance_to(hub.front.docks[to].origin) < 0.1, "ground crew moves wing")
	if stride > 1:
		_check(not hub.any_flight() and hub.ready_in(jet) > 0.0 and not jet.can_interact(p), "refuel respected")
	for i in 30:
		await get_tree().physics_frame
	_check(p.carry == null and p.is_on_floor() and p.global_position.distance_to(hub.front.exit_point(to)) < 3.0, "pilot safe on apron at %s" % p.global_position)


func _losses() -> void:
	var f := await _board()
	if f == null:
		return
	f.health = 0.0
	f._airframe_end()
	_check(f.crashed and p.carry == null and not hub.any_flight() and hub.front.dock == 0, "airframe loss on the ground")
	# Bring the pilot back to the parked aircraft to exercise ejection too.
	p.global_position = hub.front.exit_point(0)
	await get_tree().physics_frame
	f = await _board()
	if f == null:
		return
	var pilot := JetTestPilot.new(f, false, true)
	for i in 60 * 22:
		f.input_override = pilot.take_off(Vector3.LEFT)
		f.step(1.0 / 60.0)
		if f.phase == JetFlight.Phase.AIR and f.agl > 40:
			break
		if i % 8 == 0:
			await get_tree().physics_frame
	f.health = 0.0
	f._airframe_end()
	_check(p.carry is Parachute and not hub.any_flight(), "shot-down pilot gets a chute")
	f.set_physics_process(true)
	for i in 60 * 32:
		await get_tree().physics_frame
		if p.carry == null:
			break
	_check(p.carry == null and JetFlight.spot_legal(p,p.global_position), "chute releases on playable ground")
