extends "res://gravelight/tools_src/smoke_evac_online.gd"

const Claim := preload("res://gravelight/world/bell_claim.gd")

func _host_tick(delta: float) -> void:
	if _step == "lobby":
		super._host_tick(delta)
		return
	var map := get_tree().current_scene as MapRoot
	if _step == "loading" and map != null and map.session != null and map.session.begun:
		RoundManager.stop()
		GameState.god_mode = true
		GameState.set_flag(&"deep_bell_bottom")
		var remote: Player = map.players[2]
		if not Claim.claim(remote) or Claim.claim(map.player):
			_fail("host failed to award one remote owner")
		_goto("confirm")
	if _step == "confirm":
		if not _client_result.is_empty():
			_host_report()
		elif _step_t > 20:
			_fail("remote award timed out")
			_finish()

func _client_tick(_delta: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.player == null or Claim.owner() == 0:
		return
	if map.player.weapons.find_weapon_base(Claim.BELL) != null:
		if Claim.owner() != map.player.player_id or Claim.can_claim(map.players[1]):
			_fail("peer ownership mismatch")
		_client_finish()
