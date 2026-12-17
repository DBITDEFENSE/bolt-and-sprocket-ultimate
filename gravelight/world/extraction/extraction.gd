extends Node3D
## Optional, match-ending extractions. Each offer in extractions.json names
## a transport whose present(stage, progress) renders the shared timeline.
## The host alone owns the clock, available seats and decision.
const Ballot := preload("res://gravelight/ui/extraction_ballot.gd")
var map: MapRoot
var stage := &"idle"
var elapsed := 0.0
var votes := {}
var _providers := {}
var _spent := {}
var _id := &""
var _party: Array[int] = []
var _transport: Node3D
var _ballot: Ballot
var _poll := 0.0
var _protected := false
var _previous_god := false
var _previous_block := false
var _previous_hud := true
var _previous_weapon := true


func _ready() -> void:
	map = get_parent() as MapRoot
	set_process(false)
	_providers = GLData.load_json("res://data/gravelight/extractions.json")
	if Net.is_authority():
		GLBus.round_started.connect(_round)


func _round(number: int, _special: bool) -> void:
	if stage not in [&"idle", &"done"] or map.departure != null or GameState.phase != GameState.Phase.PLAYING:
		return
	for key: String in _providers:
		var row: Dictionary = _providers[key]
		if not _spent.has(key) and int(row.round) == number and StringName(row.map) == map.map_id:
			_spent[key] = true
			_id = StringName(key)
			votes.clear()
			_party = _standing()
			_change(&"arriving")
			return


func _standing() -> Array[int]:
	var ids: Array[int] = []
	for pid: int in GameState.human_ids():
		var member: Player = map.players.get(pid)
		# A disconnected slot stays in the roster to allow a rejoin.
		if Net.is_online() and Net.peer_of(pid) == 0:
			continue
		if is_instance_valid(member) and not member.is_bot and not member.is_companion and member.is_alive() and not member.spectating:
			ids.append(pid)
	return ids


func request_vote(accept: bool) -> void:
	if stage != &"offer" or GameState.input_blocked or votes.has(Net.local_player_id()):
		return
	if Net.is_authority():
		net_by_vote(Net.local_player_id(), _id, accept)
	elif Net.session != null:
		Net.session.request_call(self, &"net_by_vote", [_id, accept])


func net_callable() -> Array:
	return ["net_by_vote"]


## NetMatch supplies pid from the sending peer. A repeat or stale vote is inert.
func net_by_vote(pid: int, id: StringName, accept: bool) -> void:
	if not Net.is_authority() or id != _id or stage != &"offer" or votes.has(pid):
		return
	if map.departure != null or GameState.phase != GameState.Phase.PLAYING or elapsed >= _seconds():
		return
	if pid not in _standing():
		return
	if not accept:
		_change(&"leaving")
		return
	votes[pid] = true
	_tally(true)


func _tally(changed := false) -> void:
	var standing := _standing()
	if _party != standing:
		changed = true
		_party = standing
		for pid: int in votes.keys():
			if pid not in _party:
				votes.erase(pid)
	if not votes.is_empty() and votes.size() == _party.size() and map.claim_departure(self):
		ProfileSave.note_exfil(map.players.values().all(func(p: Player) -> bool: return p.is_companion or p.is_alive()))
		RoundManager.stop()
		map.director.kill_all(true)
		_change(&"evacuating")
	elif changed:
		Net.mirror(self, &"_receive", _snapshot())
		_draw()


func _seconds() -> float:
	return maxf(0.01, float(_providers[_id].seconds[stage]))


func _process(delta: float) -> void:
	if GameState.phase != GameState.Phase.PLAYING or (map.departure != null and map.departure != self):
		_retire()
		return
	elapsed += delta
	_draw()
	if not Net.is_authority():
		return
	if elapsed >= _seconds():
		match stage:
			&"arriving":
				_party = _standing()
				_change(&"offer")
			&"offer":
				_change(&"leaving")
			&"leaving":
				_change(&"done")
			&"evacuating":
				GameState.stats["evacuated"] = true
				GameState.stats["extraction"] = String(_id)
				map._game_over()
	elif stage == &"offer":
		_poll -= delta
		if _poll <= 0:
			_poll = 0.2
			_tally()


func _snapshot() -> Array:
	return [_id, stage, elapsed, votes.keys(), _party]


func resync_peer(peer: int) -> void:
	if stage not in [&"idle", &"done"]:
		Net._rpc_world.rpc_id(peer, String(map.get_path_to(self)), &"_receive", _snapshot())


func _change(next: StringName) -> void:
	stage = next
	elapsed = 0.0
	Net.mirror(self, &"_receive", _snapshot())
	_enter()


func _receive(id: StringName, next: StringName, seconds: float, voters: Array, party: Array) -> void:
	if GameState.phase != GameState.Phase.PLAYING or not _providers.has(id):
		return
	var entering := next != stage or id != _id
	_id = id
	stage = next
	elapsed = seconds
	votes.clear()
	for pid: int in voters:
		votes[pid] = true
	_party.assign(party)
	if entering:
		_enter()
	else:
		_draw()


func _enter() -> void:
	if stage == &"done":
		_retire()
		return
	set_process(true)
	var row: Dictionary = _providers[_id]
	if _transport == null:
		_transport = (load(str(row.transport)) as GDScript).new()
		_transport.name = "Transport"
		add_child(_transport)
	if _ballot != null and stage != &"offer":
		_ballot.queue_free()
		_ballot = null
	match stage:
		&"arriving":
			map.hud.show_banner(str(row.arrival), 2.2)
		&"offer":
			_ballot = Ballot.new()
			_ballot.name = "Ballot"
			add_child(_ballot)
			_ballot.setup(row, request_vote)
			AudioDirector.play_2d("buy", -5.0)
		&"leaving":
			map.hud.show_banner(str(row.departure), 2.5)
		&"evacuating":
			_protect()
	_draw()


func _draw() -> void:
	var duration := _seconds()
	_transport.call(&"present", stage, clampf(elapsed / duration, 0.0, 1.0))
	if _ballot != null:
		var pid := Net.local_player_id()
		_ballot.refresh(ceili(maxf(duration - elapsed, 0.0)), votes.size(), _party.size(), pid in _party, votes.has(pid))


func _protect() -> void:
	if _protected:
		return
	_protected = true
	if not Net.is_authority():
		map.claim_departure(self)
	_previous_god = GameState.god_mode
	_previous_block = GameState.input_blocked
	_previous_hud = map.hud.visible
	_previous_weapon = map.player.weapons.visible
	GameState.god_mode = true
	GameState.input_blocked = true
	map.hud.hide()
	map.player.weapons.hide()
	ProfileSave.note_map_exfil(str(map.map_id))
	for bot in get_tree().get_nodes_in_group(&"bots"):
		var brain := bot.get_node_or_null("Brain")
		if brain != null:
			brain.set_physics_process(false)


func _retire() -> void:
	stage = &"done"
	set_process(false)
	if is_instance_valid(_ballot):
		_ballot.queue_free()
		_ballot = null
	if is_instance_valid(_transport):
		_transport.queue_free()
		_transport = null
	votes.clear()
	release_controls()


func release_controls() -> void:
	if _protected:
		_protected = false
		GameState.god_mode = _previous_god
		GameState.input_blocked = _previous_block
		if is_instance_valid(map.hud):
			map.hud.visible = _previous_hud
		if is_instance_valid(map.player) and is_instance_valid(map.player.weapons):
			map.player.weapons.visible = _previous_weapon


func _exit_tree() -> void:
	release_controls()
