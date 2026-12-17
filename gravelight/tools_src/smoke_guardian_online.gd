extends "res://gravelight/tools_src/smoke_evac_online.gd"

const Guardian := preload("res://gravelight/world/bell_guardian.gd")
var seen_warning := false
var seen_fight := false
var station: Node

func _host_tick(dt: float) -> void:
	if _step == "lobby":
		super._host_tick(dt)
		return
	var map := get_tree().current_scene as MapRoot
	if _step == "loading" and map != null and map.session != null and map.session.begun:
		GameState.god_mode = true
		RoundManager.stop()
		GameState.open_zone(&"GALLERIES")
		station = map.get_node("TheDeep").bells[0]
		map.player.global_position = station.global_position+station.global_basis.z*1.15
		map.player.velocity = Vector3.ZERO
		_goto("ready")
	elif _step == "ready" and _step_t > 0.7:
		station.interact(map.player)
		if not is_instance_valid(station.encounter):
			_fail("could not start duel")
			_finish()
			return
		_goto("fight")
	elif _step == "fight" and _step_t > 12.0:
		if is_instance_valid(station.encounter):
			var z: Zombie = station.encounter.actor
			z.take_damage(z.max_hp * 10.0,&"torso",&"thompson",1)
		_goto("confirm")
	elif _step == "confirm":
		if not _client_result.is_empty():
			_host_report()
		elif _step_t > 18:
			_fail("duel replication timeout")
			_finish()

func _client_tick(_dt: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	var info: Dictionary = GameState.flags.get(Guardian.DUEL,{})
	if not info.is_empty():
		var puppet: Zombie = map.session.zombie_by_net_id(int(info.actor))
		if not is_instance_valid(puppet) or not puppet.has_node("BellPresence"):
			return
		if info.state == &"arriving" and not puppet.visible:
			seen_warning = true
		if info.state == &"tell" and puppet.visible:
			seen_fight = true
	elif GameState.has_flag(Guardian.CLEARED[0]):
		if not seen_warning:
			_fail("missing first warning")
		if not seen_fight:
			_fail("missing actor or attack tell")
		_client_finish()
