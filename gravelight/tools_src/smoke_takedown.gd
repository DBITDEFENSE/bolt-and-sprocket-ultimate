extends Node
## T-361 (UPDATE 27 section 1) smoke: takedowns in the Gun Feel Gym as a real match. Loads the gym, raises six real
## zombies through its director in a line in front of the player, staggers the first, then presses the real
## `takedown` action on the player's own tick (Player._physics_process -> close_quarters_tick -> Takedowns.tick)
## each time the last move has ended inside the chain window. Passes when one chain links at least 4 takedowns of
## at least 4 different moves, no move runs past its length (nothing gets stuck), the chain ends into its cooldown,
## the protection comes off and the player walks again.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_takedown.tscn
## Prints "[takedown] ..." lines and "[takedown] RESULT PASS|FAIL".

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"
## The player's spot and the bodies' line (the dummy hall: open floor between the idle and the free dummy).
const STAND: Vector3 = Vector3(21.0, 0.05, 31.5)
const LINE: Array = [[21.0, 0.0, 30.0], [21.6, 0.0, 29.1], [20.4, 0.0, 28.4], [21.2, 0.0, 27.6], [20.6, 0.0, 26.8], [21.4, 0.0, 26.0]]
## The longest a move may run before the smoke calls it stuck (s): the longest move plus its hit-stop and slack.
const STUCK_S: float = 2.5
const WANT_LINKS: int = 4

var _map: Node3D
var _p: Player
var _fails: PackedStringArray = []
var _moves: Array[StringName] = []
var _best_chain: int = 0
var _ended_chain: int = 0
var _hit: Array[Zombie] = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["takedowns"] = "on"
	GLSettings.values["takedown_camera"] = "first_person"
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	GLBus.takedown_started.connect(func(_pid: int, _z: Variant, mv: StringName) -> void: _moves.append(mv))
	GLBus.takedown_impact.connect(func(_pid: int, z: Variant, _mv: StringName) -> void: _hit.append(z as Zombie))
	GLBus.takedown_chain.connect(func(_pid: int, n: int) -> void: _best_chain = maxi(_best_chain, n))
	GLBus.takedown_chain_ended.connect(func(_pid: int, n: int) -> void: _ended_chain = n)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[takedown] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _press_key() -> void:
	# a real input event (Input.action_press from here lands after the player's tick read the frame)
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"takedown"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var up: InputEventAction = InputEventAction.new()
	up.action = &"takedown"
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(1)


func _raise_line() -> Array[Zombie]:
	var d: ZombieDirector = get_tree().get_first_node_in_group(&"director") as ZombieDirector
	var out: Array[Zombie] = []
	if d == null:
		return out
	for a: Variant in LINE:
		var at: Vector3 = Vector3(float(a[0]), float(a[1]), float(a[2]))
		var before: Array[Zombie] = d.active_zombies()
		if d.spawn_burst([at], 1) < 1:
			continue
		for z: Zombie in d.active_zombies():
			if not before.has(z):
				z.global_position = at
				z.velocity = Vector3.ZERO
				z.look_at(Vector3(STAND.x, at.y, STAND.z), Vector3.UP)
				z.hold_still = true   # they stand in line (a takedown, a stagger and a kill still work on them)
				out.append(z)
				break
	return out


func _run() -> void:
	await _frames(30)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	_check(Takedowns.enabled(), "takedowns are on")
	_p.global_position = STAND
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0   # facing -Z, down the line
	_p.set("_pitch", 0.0)
	await _frames(10)
	var zs: Array[Zombie] = _raise_line()
	var waited: int = 0
	while zs.size() < LINE.size() and waited < 60:
		await _frames(10)
		waited += 1
		zs.append_array(_raise_line().slice(0, LINE.size() - zs.size()))
	_check(zs.size() >= WANT_LINKS, "raised %d zombies in a line" % zs.size())
	if zs.is_empty():
		_finish()
		return
	var rise: int = 0
	while rise < 600 and zs.any(func(z: Zombie) -> bool: return z.state == Zombie.State.EMERGE or z.state == Zombie.State.INACTIVE):
		await _frames(10)   # (their rise out of the floor)
		rise += 10
	for z: Zombie in zs:
		z.global_position = Vector3(z.global_position.x, 0.0, z.global_position.z)
		z.look_at(Vector3(STAND.x, 0.0, STAND.z), Vector3.UP)
	var first: Zombie = zs[0]
	first.force_stagger()
	await _frames(2)
	_check(Takedowns.open_reason(first, _p) == &"stagger", "the first one is open (staggered)")
	_check(Takedowns.target_for(_p) == first, "and the key would take it")
	var st: Takedowns.State = Takedowns.state(_p)
	var links: int = 0
	var stuck: bool = false
	for i: int in LINE.size() + 2:
		if i > 0 and st.window_left <= 0.0:
			break   # the chain is over
		await _press_key()
		if not st.active:
			if i == 0:
				_check(false, "the key started a move")
			break
		var t: float = 0.0
		var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
		while st.active and t < STUCK_S:
			await _frames(1)
			t += dt
		if st.active:
			stuck = true
			break
		links += 1
		print("[takedown] link %d: %s (%.2f s, x%d)" % [links, _moves[-1] if not _moves.is_empty() else &"?", t, st.chain])
		await _frames(2)
	_check(not stuck, "no move ran past %.1f s (nothing stuck)" % STUCK_S)
	var distinct: Dictionary = {}
	for m: StringName in _moves:
		distinct[m] = true
	_check(_best_chain >= WANT_LINKS, "one chain linked %d takedowns (want %d)" % [_best_chain, WANT_LINKS])
	_check(distinct.size() >= WANT_LINKS, "%d different moves: %s" % [distinct.size(), _moves])
	var kills: int = 0
	for z: Zombie in _hit:
		if z != null and (not z.is_active() or z.state == Zombie.State.DEAD):
			kills += 1
	_check(_hit.size() == _moves.size() and kills == _hit.size(), "every link killed its body (%d of %d; the chain goes on into the gym's dummies)" % [kills, _hit.size()])
	var wt: int = 0
	while st.chain > 0 and wt < 240:
		await _frames(1)
		wt += 1
	_check(st.chain == 0 and _ended_chain >= WANT_LINKS, "the chain ended when its window ran out (x%d)" % _ended_chain)
	_check(st.cooldown_left > 0.0, "into its cooldown (%.1f s)" % st.cooldown_left)
	_check(not _p.hit_interceptors.has(Takedowns.interceptor()), "the protection is off")
	_check(not Takedowns.blocks_grab(_p), "grabs work again")
	var from: Vector3 = _p.global_position
	Input.action_press(&"move_back")
	await _frames(60)
	Input.action_release(&"move_back")
	_check(Vector2(_p.global_position.x - from.x, _p.global_position.z - from.z).length() > 1.0, "the player walks again (%.1f m)" % Vector2(_p.global_position.x - from.x, _p.global_position.z - from.z).length())
	_finish()


func _finish() -> void:
	print("[takedown] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
