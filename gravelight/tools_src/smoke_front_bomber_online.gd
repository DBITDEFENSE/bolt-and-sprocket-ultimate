extends "res://gravelight/tools_src/smoke_front_online.gd"
## Two actual peers, one fare. P2 must still consent at the console and
## owns the tail gun input. Host validates it and assigns both landing spots.
## godot --headless --audio-driver Dummy res://gravelight/tools_src/smoke_front_bomber_online.tscn -- --port=29279
const Courier := preload("res://gravelight/world/front_bomber.gd")
var _credit := 0
var _rescues := 0
var _shot := false


func _stage(map: MapRoot, f: Courier.Flight) -> void:
	map.get_node("Gameplay/InnOpening").cancel()
	GameState.god_mode = true
	map.player.global_position = f.platforms[0] + Vector3(.64 if Net.is_client() else -.64,.08,0)
	map.player.velocity = Vector3.ZERO
	_rescues = BoundsGuard.rescues_total


func _host_tick(_dt: float) -> void:
	if _step == "lobby":
		if Net.roster.size() >= 2 and Net.all_ready():
			Net.start_match(FRONT)
			_goto("loading")
		return
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	var f: Courier.Flight = map.get_node("FrontBomber")
	if not _client_result.is_empty():
		if _step != "landed":
			_fail("host missed the arrival in "+_step)
		_verify(map,f)
		_host_report()
		return
	match _step:
		"loading":
			map.director.set_physics_process(false)
			RoundManager.stop()
			map.get_node("Gameplay/Door_Airfield").open()
			map.get_node("Kaltenbrunn/Gameplay/Door_RailYard").open()
			Economy.grant_raw(1,5000)
			_credit = Economy.get_scrip(2)
			_stage(map,f)
			GameState.set_flag(&"flight_qa")
			_goto("ready")
		"ready":
			var other: Player = map.players[2]
			if other.global_position.distance_to(f.platforms[0]) < 2.0:
				var before := Economy.get_scrip(1)
				map.player.use_interactable(f.terminals[0])
				if f.riders != [1] or Economy.get_scrip(1) != before-int(f.link.cost):
					_fail("fare or forced boarding")
					_finish()
					return
				_goto("boarding")
		"boarding":
			if f.state == &"ride":
				if f.riders != [1,2] or Economy.get_scrip(2) != _credit:
					_fail("missing rider or duplicate fare "+str(f.riders))
				_goto("crossing")
		"crossing":
			if f.state == &"cooldown":
				_log("host accepted %d remote shots" % f.battery.shots)
				if f.battery.shots < 1:
					_fail("remote tail gun never fired")
				_goto("landed")
	if _step_t > 48:
		_fail("host timed out in "+_step)
		_finish()


func _client_tick(_dt: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	var f: Courier.Flight = map.get_node("FrontBomber")
	match _step:
		"lobby":
			if GameState.has_flag(&"flight_qa"):
				_stage(map,f)
				_goto("boarding")
		"boarding":
			if f.state == &"boarding" and f.elapsed>.6:
				if map.player.carry != null or f.riders.has(2):
					_fail("client boarded without consenting")
				map.player.use_interactable(f.terminals[0])
				_goto("ride")
		"ride":
			if f.battery.armed() and map.player.carry==f and map.player.global_position.y>12:
				observed = true
				if not _shot:
					Input.action_press(&"fire")
					_shot = true
				elif f.elapsed>float(f.link.duration)*.42:
					Input.action_release(&"fire")
			if f.state==&"cooldown":
				Input.action_release(&"fire")
				if not observed:
					_fail("peer missed passenger flight")
				_goto("landed")
		"landed":
			if _step_t>2:
				_verify(map,f)
				_client_finish()
	if _step_t>48:
		_fail("peer timed out in "+_step)
		_client_finish()


func _verify(map: MapRoot, f: Courier.Flight) -> void:
	var exits: Dictionary = GameState.flags[Courier.FLIGHT_FLAG].x
	if f.dock!=1 or map.player.carry!=null or exits.size()!=2 or _rescues!=BoundsGuard.rescues_total:
		_fail("wrong arrival state "+str(exits))
		return
	for pid: int in [1,2]:
		var p: Player = map.players[pid]
		_log("P%d at %s, expected %s" % [pid,p.global_position,exits[pid]])
		if p.global_position.distance_to(exits[pid])>.65 or p.global_position.distance_to(f.platforms[1])>3.5:
			_fail("landing mismatch P%d" % pid)
	if exits[1].distance_to(exits[2])<.9:
		_fail("duplicate exit slot")
