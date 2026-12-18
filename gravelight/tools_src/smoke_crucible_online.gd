extends "res://gravelight/tools_src/smoke_evac_online.gd"
## Exercise the real inventory op and snapshot in both directions.
func _host_tick(delta: float) -> void:
	if _step == "lobby":
		super._host_tick(delta)
		return
	var map := get_tree().current_scene as MapRoot
	if _step == "loading" and map != null and map.session != null and map.session.begun:
		RoundManager.stop()
		GameState.god_mode = true
		var machine := get_tree().get_first_node_in_group(&"crucible") as Crucible
		if not is_instance_valid(machine):
			_fail("no Crucible")
			_finish()
			return
		var p: Player = map.players[2]
		machine._forge(2,"mp40_up",3)
		machine._offer()
		machine._take(p)
		_goto("confirm")
	if _step == "confirm":
		if not _client_result.is_empty():
			var gun: WeaponInstance = map.players[2].weapons.find_weapon(&"mp40_up")
			if gun == null or gun.tier != 3:
				_fail("host tier lost after client snapshot")
			_host_report()
		elif _step_t > 20:
			_fail("remote tier award timed out")
			_finish()

func _client_tick(_delta: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.player == null or map.player.weapons == null:
		return
	var gun := map.player.weapons.find_weapon(&"mp40_up")
	if gun == null:
		return
	if _step != "received":
		_goto("received")
	elif _step_t > 1:
		if gun.tier != 3 or gun.mag != gun.mag_size():
			_fail("local tier or ammo incorrect")
		_client_finish()
