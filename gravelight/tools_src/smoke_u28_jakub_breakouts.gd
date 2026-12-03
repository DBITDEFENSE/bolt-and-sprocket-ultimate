extends Node
## T-384 (UPDATE 28, the owner's list item 8): "A relief patrol can shoot the zombie at his cage before he reaches it.
## His moment with the coal shovel should play every time." Twenty seeded breakouts on the Crossroads with a relief
## patrol standing at the cage: each time the zombie through the coal window is his (the patrol does not aim at it;
## friends' hits - a patrol's bullet, a bot's, fire and blast nobody human set - pass through it), and the shovel kill
## plays. Then the clean rule for a human who shoots it anyway: the human's kill counts, and another comes through the
## coal window for him; his kill still plays.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_u28_jakub_breakouts.tscn
## (-- --runs=N for fewer)

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const SEED0: int = 2840
## Friends' hits thrown at his zombie while it comes: [by_player, kind, weapon]. 0 = a relief soldier / the world;
## 7 = a squad bot or a companion (any id that is not a human player's).
const FRIENDLY: Array = [[0, &"bullet", &"kar98k"], [7, &"bullet", &"mp40"], [0, &"fire", &"molotov"], [0, &"explosive", &"frag"]]

var _map: Node3D = null
var _fails: PackedStringArray = []
var _clock: float = 0.0
var _runs: int = 20
## -- --natural: only the patrol's own fire, no thrown friends' hits and no human case (the measure before T-384)
var _natural: bool = false


func _ready() -> void:
	ProfileSave.path = "user://_qa_u28_jakub_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			_runs = maxi(1, int(a.trim_prefix("--runs=")))
		if a == "--natural":
			_natural = true
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta


func _check(cond: bool, what: String) -> void:
	print("[u28jakub] %-76s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _secs(s: float) -> void:
	var t0: float = _clock
	while _clock - t0 < s:
		await get_tree().physics_frame


func _until(pred: Callable, seconds: float) -> bool:
	var t0: float = _clock
	while _clock - t0 < seconds:
		if pred.call():
			return true
		await get_tree().physics_frame
	return pred.call()


static func _held(z: Zombie) -> int:
	var v: Variant = z.get("held_hits")
	return int(v) if v != null else 0


func _root() -> MapRoot:
	return _map as MapRoot


func _door(id: StringName) -> BuyDoor:
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: BuyDoor = n as BuyDoor
		if d != null and d.door_id == id:
			return d
	return null


## Back in his cage, as before round 5 (the hinge mended, the shovel on the bars).
func _recage(jc: JakubCompanion) -> void:
	jc.cage.reset()
	jc.state = JakubCompanion.State.CAGED
	jc.breakout_zombie = null
	jc.events.clear()
	jc.player.global_position = jc.cage.inside_point()
	jc.player.velocity = Vector3.ZERO
	await _secs(0.5)


## A relief patrol at the cage: fielded from the map's edge as in play, then stood a few metres from the cage front.
func _patrol_at_cage(jc: JakubCompanion, s: int) -> int:
	var rs: ReliefSquad = ReliefSquad.instance(get_tree())
	if rs == null:
		return 0
	rs.despawn_all("t384")
	await _secs(0.3)
	rs.rng.seed = s
	var n: int = rs.spawn_squad()
	var front: Vector3 = jc.cage.front_point()
	var away: Vector3 = jc.cage.global_basis.z * -1.0
	var nav: RID = _map.get_world_3d().navigation_map
	var i: int = 0
	for sol: Soldier in rs.soldiers:
		if not is_instance_valid(sol):
			continue
		var want: Vector3 = front + away * (2.5 + 0.8 * float(i / 2)) + jc.cage.global_basis.x * (1.2 if i % 2 == 0 else -1.2)
		sol.global_position = NavigationServer3D.map_get_closest_point(nav, want) + Vector3.UP * 0.1
		sol.velocity = Vector3.ZERO
		i += 1
	rs.stay_left = 9999.0
	return n


func _breakout(jc: JakubCompanion, s: int, human_kill: bool) -> Dictionary:
	seed(s)
	await _recage(jc)
	var soldiers: int = await _patrol_at_cage(jc, s)
	var rs: ReliefSquad = ReliefSquad.instance(get_tree())
	var shots0: int = int(rs.stats.get("shots", 0)) if rs != null else 0
	jc._start_breakout()
	var held: int = 0
	var hp_lost: float = 0.0
	var killed_by_human: bool = false
	var seen_in_cache: bool = false
	var t_hit: float = 0.0
	var t0: float = _clock
	while _clock - t0 < 120.0 and (jc.state == JakubCompanion.State.BREAKOUT):
		var z: Zombie = jc.breakout_zombie
		if z != null and is_instance_valid(z) and z.is_active():
			if rs != null and rs.zombie_cache.has(z):
				seen_in_cache = true
			if _clock - t_hit > 0.4 and not human_kill and not _natural:
				t_hit = _clock
				for f: Array in FRIENDLY:
					var hp0: float = z.hp
					var h0: int = _held(z)
					z.take_damage(9999.0, &"head", f[2], int(f[0]), f[1])
					if is_instance_valid(z) and _held(z) > h0:
						held += 1
					hp_lost += maxf(0.0, hp0 - z.hp)
			if human_kill and not killed_by_human and z.state == Zombie.State.CHASE:
				killed_by_human = z.take_damage(z.hp + 1.0, &"head", &"kar98k", 1, &"bullet")   # the human's shot
		await get_tree().physics_frame
	var out: bool = await _until(func() -> bool: return jc.state == JakubCompanion.State.WAITING or jc.state == JakubCompanion.State.FREED, 30.0)
	var shots: int = (int(rs.stats.get("shots", 0)) if rs != null else 0) - shots0
	return {"kill": jc.events.has("kill"), "events": jc.events.duplicate(), "soldiers": soldiers, "held": held,
		"hp_lost": hp_lost, "out": out, "seen": seen_in_cache, "shots": shots, "human_kill": killed_by_human,
		"secs": _clock - t0}


func _run() -> void:
	GameState.god_mode = true
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _root().player != null and _root().player.is_inside_tree(), 30.0)
	await _secs(1.0)
	RoundManager.stop()
	GameState.god_mode = true
	_root().player.set_process_unhandled_input(false)
	var d5: BuyDoor = _door(&"door_old_cellar")
	if d5 != null:
		d5.open(1)
	var jc: JakubCompanion = JakubCompanion.instance(get_tree())
	_check(jc != null and jc.cage != null, "Jakub is in his cage on the Crossroads")
	if jc == null or jc.cage == null:
		_finish()
		return
	# the human stands back in the Old Cellar's doorway: the patrol holds near players, the human fires nothing
	var h: Player = _root().player
	h.global_position = jc.cage.front_point() + jc.cage.global_basis.z * -6.0
	h.velocity = Vector3.ZERO
	var kills: int = 0
	var patrols: int = 0
	var held_all: int = 0
	var lost_hp: float = 0.0
	var seen: int = 0
	for i: int in _runs:
		var r: Dictionary = await _breakout(jc, SEED0 + i, false)
		if bool(r["kill"]):
			kills += 1
		if int(r["soldiers"]) > 0:
			patrols += 1
		held_all += int(r["held"])
		lost_hp += float(r["hp_lost"])
		if bool(r["seen"]):
			seen += 1
		print("[u28jakub] breakout %2d seed %d: %s, patrol %d, friends' hits passed %d, hp lost %.0f, patrol shots %d, %.1f s, events %s"
			% [i + 1, SEED0 + i, "SHOVEL KILL" if bool(r["kill"]) else "no kill", int(r["soldiers"]), int(r["held"]),
			float(r["hp_lost"]), int(r["shots"]), float(r["secs"]), str(r["events"])])
	_check(kills == _runs, "the shovel kill plays %d / %d times" % [kills, _runs])
	_check(patrols == _runs, "a patrol stood at the cage every time (%d / %d)" % [patrols, _runs])
	if _natural:
		_finish()
		return
	_check(held_all > 0 and is_zero_approx(lost_hp), "friends' hits pass through his zombie (%d passed, %.0f hp lost)" % [held_all, lost_hp])
	_check(seen == 0, "the patrol never had his zombie in its sight list (%d runs did)" % seen)
	# the clean rule: a human who shoots it anyway kills it; another comes through the coal window; his kill still plays
	var hk: Dictionary = await _breakout(jc, SEED0 + 100, true)
	print("[u28jakub] human shot: %s" % str(hk))
	var ev: PackedStringArray = hk["events"]
	_check(bool(hk["human_kill"]), "a human's shot kills his zombie (the rule: a human's hit counts)")
	_check(ev.has("lost") and ev.has("again"), "another comes through the coal window for him")
	_check(bool(hk["kill"]), "and his shovel kill still plays")
	_finish()


func _finish() -> void:
	var rs: ReliefSquad = ReliefSquad.instance(get_tree())
	if rs != null:
		rs.despawn_all("t384")
	print("RESULT %s %s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else ", ".join(_fails)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit(0 if _fails.is_empty() else 1)
