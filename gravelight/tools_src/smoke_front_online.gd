extends "res://gravelight/tools_src/smoke_evac_online.gd"
## Actual host + client, distinct positions. Pause automatic spawns and request
## eight walkers through the normal spawn path for a deterministic split.
const Region := preload("res://gravelight/world/front_stream.gd")
const FRONT := "res://gravelight/maps/front_inn.tscn"
var observed := false
var attempts := 0

func _host_tick(_dt: float) -> void:
	var map := get_tree().current_scene as MapRoot
	match _step:
		"lobby":
			if Net.roster.size() >= 2 and Net.all_ready():
				Net.start_match(FRONT)
				_goto("loading")
		"loading":
			if map != null and map.session != null and map.session.begun:
				map.get_node("Gameplay/InnOpening").cancel()
				GameState.god_mode = true
				map.director.set_physics_process(false)
				RoundManager.stop()
				GameState.open_zone(&"GROUNDS")
				GameState.open_zone(&"SWITCH")
				GameState.open_zone(&"MINE_GATE")
				GameState.set_flag(&"front_qa",true)
				_goto("crossing")
		"crossing":
			var other: Player = map.players[2]
			if Region.district(other.global_position,map.links) == Region.MINE and _step_t > 1:
				_log("remote in valley, host in inn")
				RoundManager.debug_set_round(25)
				RoundManager.advance_round()
				RoundManager.to_spawn = 8
				_goto("allocation")
			elif _step_t > 30:
				_fail("host missed split "+str(other.global_position))
				_finish()
		"allocation":
			attempts += 1
			if map.director.living_count() < 8 and attempts < 60:
				map.director._spawn_one()
				return
			var counts := _counts(map)
			_log("host round %d living per district %s" % [RoundManager.current_round,str(counts)])
			if counts != [4,4,0]:
				_fail("uneven distribution")
			GameState.set_flag(&"front_spawned",true)
			_goto("mirror")
		"mirror":
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 24:
				_fail("split snapshot timed out")
				_finish()

func _counts(map: MapRoot) -> Array:
	var out := [0,0,0]
	for walker: Zombie in map.director.active_zombies():
		out[Region.district(walker.global_position,map.links)] += 1
	return out

func _client_tick(_dt: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	if not observed and GameState.has_flag(&"front_qa"):
		map.get_node("Gameplay/InnOpening").cancel()
		var site: Array = map.links.valley_spawns[1]
		map.player.global_position = map.valley.to_global(ClimbLink._v3(site))
		map.player.velocity = Vector3.ZERO
		observed = true
		_goto("mirror")
	elif observed and GameState.has_flag(&"front_spawned"):
		var counts := _counts(map)
		if counts != [4,4,0] and _step_t < 15:
			return
		if counts != [4,4,0] or not GameState.is_zone_open(&"MINE_GATE") or RoundManager.current_round != 25:
			_fail("peer missed horde, round or gates "+str(counts))
		if Region.district(map.player.global_position,map.links) != Region.MINE:
			_fail("peer pulled back to inn")
		_client_finish()
