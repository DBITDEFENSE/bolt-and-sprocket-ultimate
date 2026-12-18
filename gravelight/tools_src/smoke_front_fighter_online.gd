extends "res://gravelight/tools_src/smoke_front_online.gd"
## P2 boards the real aircraft, starts on the eastern final like
## smoke_autoland, receives a replay of the rejoin flight state and lands.
## Host must remain on foot. Use -- --port=29275.
var _flight: JetFlight
var _touchdown := false
var _before := Vector3.ZERO


func _host_tick(_dt: float) -> void:
	if _step == "lobby":
		if Net.roster.size() >= 2 and Net.all_ready():
			Net.start_match(FRONT)
			_goto("loading")
		return
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	var hub := JetHub.find(get_tree())
	var other: Player = map.players[2]
	if not _client_result.is_empty():
		if _step != "landed":
			_fail("host missed the landing")
		if other.global_position.distance_to(hub.front.exit_point(1)) > 3.0:
			_fail("host sees remote pilot at " + str(other.global_position))
		if map.player.carry != null or map.player.global_position.distance_to(_before) > 3.0:
			_fail("spectator was moved")
		_host_report()
		return
	match _step:
		"loading":
			map.get_node("Gameplay/InnOpening").cancel()
			map.director.set_physics_process(false)
			RoundManager.stop()
			GameState.god_mode = true
			for z: StringName in [&"GROUNDS", &"HALLE_EINS", &"HALLE_ZWEI", &"FLUGFELD", &"SCHNEISE"]:
				GameState.open_zone(z)
			for part in Ho229Airframe.PARTS:
				hub.front.jet.install(part, true)
			GameState.set_flag(&"pilot_qa")
			_before = map.player.global_position
			_goto("waiting")
		"waiting":
			if hub.is_flying(2) and other.global_position.y > 16.0:
				hub.front.resync(Net.peer_of(2))
				_goto("approach")
		"approach":
			if not hub.is_flying(2) and hub.front.dock == 1:
				if hub.front.jet.global_position.distance_to(hub.front.docks[1].origin) > 0.1 or hub.ready_in(hub.front.jet) <= 0.0:
					_fail("host airframe not parked")
				_goto("landed")
	if _step_t > 52.0:
		_fail("host timed out: " + _step)
		_finish()


func _client_tick(_dt: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	var hub := JetHub.find(get_tree())
	match _step:
		"lobby":
			if GameState.has_flag(&"pilot_qa"):
				GLSettings.values["jet_assist_level"] = "easy"
				map.get_node("Gameplay/InnOpening").cancel()
				GameState.god_mode = true
				map.player.global_position = hub.front.exit_point(0)
				map.player.velocity = Vector3.ZERO
				_goto("hangar")
		"hangar":
			if _step_t > 1.0:
				map.player.use_interactable(hub.front.jet)
				_goto("boarding")
		"boarding":
			_flight = map.player.carry as JetFlight
			if _flight != null:
				_final(hub)
				_goto("approach")
		"approach":
			if is_instance_valid(_flight):
				_touchdown = _touchdown or _flight.phase == JetFlight.Phase.ROLLOUT
			if hub.front.dock == 1 and map.player.carry == null:
				_goto("landed")
		"landed":
			if _step_t > 1.4:
				if not _touchdown or map.player.global_position.distance_to(hub.front.exit_point(1)) > 3.0:
					_fail("owner missed landing " + str(map.player.global_position))
				if hub.any_flight() or hub.ready_in(hub.front.jet) <= 0.0:
					_fail("owner didn't receive turnaround")
				_client_finish()
	if _step_t > 45.0:
		_fail("client timeout: " + _step)
		_client_finish()


func _final(hub: JetHub) -> void:
	var runway := hub.front.strip(1)
	var f := _flight
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = runway.center + Vector3(590, 52, 0)
	f.s.basis = Basis.looking_at(Vector3.LEFT, Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, 60.0, f.fm)
	f.s.throttle = 0.5
	var n := lerpf(f.fm.idle_n, 1.0, 0.5)
	f.s.eng_n = [n, n]
	f.aim_dir = Vector3.LEFT
	f.input_override = {"autoland_key":true}
