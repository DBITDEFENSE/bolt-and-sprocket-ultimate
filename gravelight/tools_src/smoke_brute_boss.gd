extends Node
## T-409 smoke: DER KOLOSS on the real maps, headless. Prints one RESULT line; exit code 0 = pass.
##   The Inn (Map 0, one squad bot): the Koloss round is scheduled on 12 and reserved; round 12 begins with the horde
##   cut, the warning is heard before it comes, it tears up out of the ground a few seconds in with its health for the
##   round and the squad's scaling, the title card and the bar; it paths to the player; each move telegraphs and lands
##   (the slam knocks a player down, the charge hits and knocks down, the grab lifts and throws, a shot growth breaks
##   the grab and staggers it, a charge into a wall staggers it), the squad bot counts it a boss and shoots it, it
##   enrages at 40%, the kill pays out (Scrip, the drops, the flag), the round ends and its next visit is booked
##   `every` rounds on, past the horse's round 20.
##   Kaltenbrunn (Map 1): its round is 11; it comes up on the surface and reaches the squad.
## Gameplay is not changed here; the player is in god mode except while a hit is being measured.

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const MAP1: String = "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"
const TIMEOUT: float = 900.0

var _map: Node3D
var _fails: PackedStringArray = []
var _checks: int = 0
var _t: float = 0.0
var _drops: Array[String] = []
var _hurt: float = 0.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_brute_boss_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_brute_boss_settings.cfg"
	GLSettings.values["homage_bosses"] = true   # the horses (round 20) on, so its schedule has a taken round to step past
	GameState.character_id = &"dutch"
	Campaign.reset()
	GLBus.powerup_spawned.connect(func(id: StringName, _p: Vector3) -> void: _drops.append(String(id)))
	GLBus.player_damaged.connect(func(pid: int, amount: float) -> void:
		if pid == 1:
			_hurt += amount
			if not GameState.god_mode:
				print("[brute_boss]   player hit %.0f (hp %.0f)" % [amount, _p().hp if _p() != null else -1.0]))
	_run.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > TIMEOUT:
		_check(false, "timeout")
		_finish()


func _check(cond: bool, what: String) -> void:
	_checks += 1
	print("[brute_boss] %-96s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _finish() -> void:
	print("[brute_boss] RESULT: %s (%d checks%s)" % ["PASS" if _fails.is_empty() else "FAIL", _checks, "" if _fails.is_empty() else "; %d failed: %s" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)
	set_process(false)


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(pred: Callable, seconds: float, cull: bool = true) -> bool:
	var t: float = 0.0
	while t < seconds:
		if cull:
			_cull_horde()
		if pred.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return pred.call()


func _root() -> MapRoot:
	return _map as MapRoot


func _dir() -> ZombieDirector:
	return _root().director


func _p() -> Player:
	return _root().player


func _enc() -> KolossRound:
	return _map.get_node_or_null("KolossRound") as KolossRound


func _cull_horde() -> void:
	if _map == null or not is_instance_valid(_map) or _root().director == null:
		return
	for z: Zombie in _dir().active_zombies():
		if not (z is HomageBoss):
			z.take_damage(z.hp + 1.0, &"head", &"m1911", 0, &"world")


func _load_map(path: String, bots: int) -> void:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	RoundManager.stop()
	GameState.bot_count = bots
	GameState.god_mode = true
	_map = (load(path) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _root().player != null and _root().player.is_inside_tree(), 10.0, false)
	await _secs(1.0)
	GameState.god_mode = true
	_p().set_process_unhandled_input(false)
	_dir().kill_all(true)


func _place(at: Vector3) -> void:
	_p().global_position = at
	_p().velocity = Vector3.ZERO
	_p().set("_lunge_t", 0.0)


func _hit_on(on: bool) -> void:
	GameState.god_mode = not on
	_p().hp = 100.0
	_p().set("_status", {})
	_hurt = 0.0


## The boss stood still at its own spot facing the player `dist` m ahead (on the navmesh), its own moves held off.
func _face_player(b: Koloss, dist: float) -> bool:
	var nav: RID = _map.get_world_3d().navigation_map
	for k: int in 24:
		var dir: Vector3 = Vector3(cos(k * TAU / 24.0), 0.0, sin(k * TAU / 24.0))
		var cand: Vector3 = b.global_position + dir * dist
		var sn: Vector3 = NavigationServer3D.map_get_closest_point(nav, cand)
		if Vector2(sn.x - cand.x, sn.z - cand.z).length() > 0.4 or absf(sn.y - b.global_position.y) > 0.5:
			continue
		var stand := Vector3(sn.x, b.global_position.y + 0.05, sn.z)
		if dist > 4.0 and not _wide_clear(b, stand):
			continue
		_place(stand)
		b.rotation.y = atan2(-dir.x, -dir.z)
		b.velocity = Vector3.ZERO
		b.target = _p()
		_bot_behind(dir)
		return true
	return false


## A run as wide as its body (three rays, the middle and 0.55 m to either side): the charge reaches the player.
func _wide_clear(b: Koloss, to: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = b.get_world_3d().direct_space_state
	var d: Vector3 = to - b.global_position
	d.y = 0.0
	var side: Vector3 = d.normalized().cross(Vector3.UP) * 0.55
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		for hgt: float in [0.4, 1.2]:
			var a: Vector3 = b.global_position + off + Vector3.UP * hgt
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, a + d, Zombie.LAYER_WORLD | Zombie.LAYER_DOOR, [b.get_rid(), _p().get_rid()])
			if not space.intersect_ray(q).is_empty():
				return false
	return true


## The squad bot just behind the player on the same line: whichever of them it picks, the player is in its way.
func _bot_behind(dir: Vector3) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var bot: Player = n as Player
		if bot != null and bot.is_bot:
			bot.global_position = _p().global_position + dir * 1.0
			bot.velocity = Vector3.ZERO


## The squad bot frozen (no shots that would count as a teammate breaking a grab) while a hit on the player is measured.
func _bot_frozen(on: bool) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var bot: Player = n as Player
		if bot != null and bot.is_bot:
			bot.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _hold(b: Koloss) -> void:
	b.set("_cds", {"punch": 99.0, "slam": 99.0, "charge": 99.0, "grab": 99.0})


func _idle(b: Koloss) -> bool:
	return await _until(func() -> bool: return b.bstate == HomageBoss.B.MOVE, 8.0)


func _run() -> void:
	await _inn()
	await _kaltenbrunn()
	_finish()


# ================================================================== the Inn

func _inn() -> void:
	await _load_map(MAP0, 1)
	var enc: KolossRound = _enc()
	_check(enc != null, "map00: the Koloss round director is in the scene")
	if enc == null:
		return
	_check(enc.event_round == 12 and RoundManager.is_reserved(12), "map00: its first round is 12, reserved (event %d)" % enc.event_round)
	var home: Vector3 = _p().global_position
	RoundManager.debug_set_round(12)
	_dir().kill_all(true)
	await _until(func() -> bool: return RoundManager.current_round == 12 and RoundManager.state == RoundManager.State.ROUND, 8.0, false)
	var total_full: int = RoundManager.zombie_count(12, RoundManager.players, GLData.table("rounds"))
	_check(enc.phase == HomageEncounter.Phase.ACTIVE and enc.fights == 1, "round 12: the Koloss round begins")
	_check(RoundManager.round_total == HomageEncounter.horde_count(total_full, enc.cfg), "round 12: the horde is cut to %d of %d" % [RoundManager.round_total, total_full])
	_check(enc.koloss() == null, "it is not up at the round's start")
	await _until(func() -> bool: return enc.lines_said.has("koloss_warn"), 3.0)
	_check(enc.lines_said.has("koloss_warn") and enc.koloss() == null, "the warning comes before it does")
	var spawn_at: float = float((enc.cfg.get("arrival", {}) as Dictionary).get("spawn_at", 6.5))
	await _until(func() -> bool: return enc.koloss() != null, spawn_at + 4.0)
	var b: Koloss = enc.koloss()
	_check(b != null and enc.t >= spawn_at - 1.0, "it comes up %.1f s into the round" % enc.t)
	if b == null:
		return
	var want_hp: float = Koloss.health_for(12, RoundManager.players, enc.cfg)
	_check(absf(b.max_hp - want_hp) < 1.0, "health for round 12 and %d players' scaling: %d" % [RoundManager.players, int(b.max_hp)])
	_check(BotPerception.is_boss(b) and b in _dir().active_zombies(), "the director and the bots know it")
	print("[brute_boss] it came up at %s, %.1f m from the squad (zone %s)" % [str(b.global_position.snapped(Vector3.ONE * 0.1)), b.global_position.distance_to(_p().global_position), str(ZoneVolume.zone_at(get_tree(), b.global_position + Vector3.UP))])
	var rose: bool = await _until(func() -> bool: return b.bstate != HomageBoss.B.ARRIVE, 6.0)
	_check(rose and absf(b.get("_pivot").position.y) < 0.01, "it rises out of the ground and roars")
	await _until(func() -> bool: return bool(enc.get("_card_done")), 3.0)
	_check(bool(enc.get("_card_done")), "the title card and the bar")
	# ---- it paths to the player
	var came: bool = await _until(func() -> bool: return b.global_position.distance_to(_p().global_position) < 6.0 or b.charges > 0, 45.0)
	_check(came, "it reaches the squad (%.1f m off, %d charges)" % [b.global_position.distance_to(_p().global_position), b.charges])
	await _idle(b)
	_hold(b)
	_bot_frozen(true)
	# ---- the slam knocks a player down
	_face_player(b, 2.5)
	_hit_on(true)
	var s0: int = b.slams
	b.debug_move("slam")
	await _until(func() -> bool: return b.slams > s0, 4.0)
	await _secs(0.1)
	var slam_tele: float = float(b.moves_log[-1][1]) if not b.moves_log.is_empty() else 0.0
	_check(b.slams > s0 and slam_tele >= 0.5, "the slam telegraphs (%.2f s) and lands" % slam_tele)
	_check(_hurt > 0.0 and _p().has_status(&"knockdown"), "the slam's inner ring hurts (%.0f) and knocks down" % _hurt)
	_hit_on(false)
	await _idle(b)
	_hold(b)
	# ---- the charge hits and knocks down. After the real arrival, chase
	# and slam, use the open taxiway between the bowser and the control hut.
	# A close spawn in the furnished Taproom can have no 11 m lane at all.
	GameState.open_zone(&"GROUNDS")
	(_map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	b.global_position = Vector3(-84.0, 0.05, 39.0)
	b.velocity = Vector3.ZERO
	var placed: bool = _face_player(b, 11.0)
	_check(placed, "11 m charge lane clear to the player with a teammate behind")
	if not placed:
		_bot_frozen(false)
		return
	_hit_on(true)
	var c0: int = b.charge_hits
	var runs: int = b.charges
	b.debug_move("charge")
	# Count the local human in this run, never a bot hit or the previous
	# chase's hit ledger. The boss clears _charge_hit when its run begins.
	await _until(func() -> bool:
		var human := b.charges > runs and b._charge_hit.has(_p().player_id)
		return human or b.bstate == HomageBoss.B.RECOVER or b.bstate == HomageBoss.B.STAGGER, 6.0)
	print("[brute_boss] charge case after: hit %s, boss %s, player %s, state %d, aim %s" % [str((b.get("_charge_hit") as Dictionary).keys()), str(b.global_position.snapped(Vector3.ONE * 0.1)), str(_p().global_position.snapped(Vector3.ONE * 0.1)), b.bstate, str((b.get("_aim") as Vector3).snapped(Vector3.ONE * 0.01))])
	_check(b.charges > runs and b._charge_hit.has(_p().player_id) and b.charge_hits > c0 and _hurt > 0.0,
			"the charge runs the player down (%.0f damage, %d hits)" % [_hurt, b.charge_hits-c0])
	_check(_p().has_status(&"knockdown"), "and knocks them down")
	_hit_on(false)
	await _idle(b)
	_hold(b)
	# ---- the grab lifts and throws
	_face_player(b, 1.6)
	_hit_on(true)
	var th0: int = b.throws
	b.debug_grab(_p())
	await _until(func() -> bool: return b.throws > th0 or b.grabs_broken > 0, 4.0)
	_check(b.grabs_done >= 1 and b.throws > th0, "the grab lifts the player and throws them (%d grabs, %d throws, last end %s)" % [b.grabs_done, b.throws, b.last_grab_end])
	_check(_hurt > 0.0 and _p().has_status(&"knockdown"), "the throw hurts (%.0f) and knocks down" % _hurt)
	_hit_on(false)
	await _idle(b)
	_hold(b)
	await _secs(4.2)   # the re-grab lock
	# ---- shooting the growth breaks a grab and staggers it
	_face_player(b, 1.6)
	var g0: int = b.grabs_done
	b.debug_grab(_p())
	await _until(func() -> bool: return b.grabs_done > g0, 2.0)
	var gb0: int = b.grabs_broken
	b.take_damage(130.0, &"growth", &"m1911", 2, &"bullet")
	await _until(func() -> bool: return b.grabs_broken > gb0, 1.0)
	_check(b.grabs_done > g0 and b.grabs_broken > gb0 and b.bstate == HomageBoss.B.STAGGER and b.last_grab_end == "weak", "a teammate's shots into the growth break the grab and stagger it")
	await _idle(b)
	_hold(b)
	# ---- a charge into a wall staggers it
	await _wall_case(b)
	await _idle(b)
	# ---- the squad bot shoots it
	_bot_frozen(false)
	_hold(b)
	_face_player(b, 9.0)
	var hp0: float = b.hp
	var bot: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).is_bot:
			bot = n as Player
	if bot != null:
		if bot.downed and bot.has_method("revive"):
			bot.revive(1)
		bot.hp = 100.0
		bot.global_position = _p().global_position + Vector3(0.0, 0.05, 0.0) + _p().global_basis.x * 1.2
		print("[brute_boss] bot: alive %s, downed %s, %.1f m from it" % [str(bot.is_alive()), str(bot.downed), bot.global_position.distance_to(b.global_position)])
	await _until(func() -> bool:
		_hold(b)
		return b.hp < hp0 - 50.0, 25.0)
	_check(bot != null and b.hp < hp0 - 50.0, "the squad bot shoots it (%.0f damage in the window)" % (hp0 - b.hp))
	# ---- it enrages at 40%
	b.hp = b.max_hp * 0.35
	await _until(func() -> bool: return b.enraged, 2.0)
	_check(b.enraged and b.speed_mult() > 1.0 and enc.lines_said.has("koloss_enrage"), "it enrages under 40%% (speed x%.2f)" % b.speed_mult())
	# ---- the kill pays out
	var scrip0: int = Economy.get_scrip(1)
	_drops.clear()
	b.debug_kill(1)
	await _secs(0.5)
	_check(enc.phase == HomageEncounter.Phase.CLEARED and enc.rewards_given and enc.kills == 1, "the kill clears the encounter")
	_check(Economy.get_scrip(1) - scrip0 >= int(enc.cfg["rewards"]["scrip_per_player"]) and _drops.has("resupply") and GameState.has_flag(&"koloss_down"), "Scrip each, the drop where it fell, the flag (drops %s)" % str(_drops))
	await _secs(2.5)
	_check(b.state == Zombie.State.DEAD and is_instance_valid(b), "it lies where it fell")
	var t_end: float = 0.0
	while t_end < 30.0 and RoundManager.state != RoundManager.State.BREAK:
		RoundManager.to_spawn = 0
		_cull_horde()
		if RoundManager.alive <= 0 and RoundManager.state == RoundManager.State.ROUND:
			RoundManager.on_zombie_died()
		await get_tree().physics_frame
		t_end += get_physics_process_delta_time()
	_check(RoundManager.state == RoundManager.State.BREAK, "round 12 ends")
	await _secs(0.2)
	var horse: HorseRound = _map.get_node_or_null("HorseRound_20") as HorseRound
	var horse_holds: bool = horse != null and horse.enabled() and horse.event_round == 20
	var want_next: int = 21 if horse_holds else 20
	_check(enc.event_round == want_next and RoundManager.is_reserved(want_next), "its next visit: round %d (12 + 8%s; booked %d)" % [want_next, ", the horse holds 20" if horse_holds else "", enc.event_round])
	_place(home)


func _wall_case(b: Koloss) -> void:
	var space: PhysicsDirectSpaceState3D = b.get_world_3d().direct_space_state
	var from: Vector3 = b.global_position + Vector3.UP * 0.9
	var found: bool = false
	for k: int in 32:
		var dir: Vector3 = Vector3(cos(k * TAU / 32.0), 0.0, sin(k * TAU / 32.0))
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * 9.0, Zombie.LAYER_WORLD, [b.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			continue
		var dist: float = from.distance_to(hit["position"])
		var n: Vector3 = hit["normal"]
		if dist < 3.5 or absf(n.y) > 0.3 or n.dot(dir) > -0.7:
			continue
		# a free run of 3.5-9 m into a wall: the target stands just behind it (god mode; it is only the aim)
		_place(Vector3(hit["position"].x, b.global_position.y + 0.05, hit["position"].z) + dir * 1.2)
		b.rotation.y = atan2(-dir.x, -dir.z)
		b.target = _p()
		found = true
		break
	if not found:
		print("[brute_boss] no wall within 9 m of it: the wall case is skipped (the unit test covers the stagger)")
		return
	var w0: int = b.wall_stuns
	b.debug_move("charge")
	await _until(func() -> bool: return b.wall_stuns > w0 or b.bstate == HomageBoss.B.RECOVER, 6.0)
	_check(b.wall_stuns > w0 and b.bstate == HomageBoss.B.STAGGER and b.takedown_open(), "a charge into a wall staggers it (the takedown window, x%.1f damage)" % b.damage_taken_mult())


# ================================================================== Kaltenbrunn

func _kaltenbrunn() -> void:
	await _load_map(MAP1, 0)
	var enc: KolossRound = _enc()
	_check(enc != null and enc.event_round == 11 and RoundManager.is_reserved(11), "map01: its first round is 11, reserved")
	if enc == null:
		return
	RoundManager.debug_set_round(11)
	_dir().kill_all(true)
	await _until(func() -> bool: return RoundManager.current_round == 11 and RoundManager.state == RoundManager.State.ROUND, 8.0, false)
	await _until(func() -> bool: return enc.koloss() != null, 12.0)
	var b: Koloss = enc.koloss()
	_check(b != null, "map01 round 11: it comes")
	if b == null:
		return
	var z0: StringName = ZoneVolume.zone_at(get_tree(), b.global_position + Vector3.UP)
	print("[brute_boss] map01: up at %s in %s, %.1f m from the squad" % [str(b.global_position.snapped(Vector3.ONE * 0.1)), str(z0), b.global_position.distance_to(_p().global_position)])
	var came: bool = await _until(func() -> bool: return b.global_position.distance_to(_p().global_position) < 6.0 or b.charges > 0, 45.0)
	_check(came, "map01: it reaches the squad (%.1f m off)" % b.global_position.distance_to(_p().global_position))
	b.debug_kill(1)
	await _secs(0.5)
	_check(enc.phase == HomageEncounter.Phase.CLEARED, "map01: the kill clears it")
