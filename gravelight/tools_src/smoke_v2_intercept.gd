extends Node
## UPDATE 27 section 7 (T-367): the Wiederkehr rocket on real Map 0, the schedule and the flight stepped by the game, the
## scripted test pilot (JetTestPilot) at the stick. Two launches on the table's own clock:
##   1  the first launch (round 6, three rounds after the gate): the warning comes at the round's start; the pilot
##      boards AFTER it, takes off, flies to the Stellung and shoots the rocket down with the cannon during its slow
##      climb: the pilot gets a free tonic (one), the launch is used up, no strike follows, nothing was hurt.
##   2  the next launch (round 10, four rounds on, a shorter window): nobody is flying, it climbs away and gets
##      away: a STAUB strike is announced on a zone, comes down at the next round's start as a cloud that slows the
##      player in it and never hurts, and lifts with the round.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_v2_intercept.tscn

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0
# The pilot has to take off and fly a pattern: the table waits (its count, ignition and lift-off are far off) until the
# pilot is on the approach, then the smoke pulls them in so that the rocket lifts as the pilot comes into gun range.
const WAIT: Dictionary = {"delay": 20.0, "arm_down_at": 4.0, "arm_down_seconds": 6.0, "count_at": 900.0, "ignite_at": 910.0,
	"main_at": 912.0, "liftoff_at": 913.0, "gone_after": 34.0, "rearm_delay": 1.0, "erect_seconds": 3.0}
const QUICK: Dictionary = {"delay": 1.0, "arm_down_at": 1.0, "arm_down_seconds": 2.0, "count_at": 4.0, "ignite_at": 14.0, "main_at": 15.0,
	"liftoff_at": 16.0, "gone_after": 22.0, "rearm_delay": 1.0, "erect_seconds": 3.0}

var _fails: PackedStringArray = []
var _map: Node3D
var _hub: JetHub
var _af: Ho229Airframe
var _f: JetFlight
var _rl: RocketLaunch
var _dt: float = TICK
var _forced_tonic: StringName = &""
var _p_id: int = 1


func _ready() -> void:
	ProfileSave.path = "user://_qa_v2_intercept_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	var t: float = 0.0
	while t < s:
		await get_tree().physics_frame
		t += _dt


func _until(pred: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while t < seconds:
		if pred.call():
			return true
		await get_tree().physics_frame
		t += _dt
	return pred.call()


func _check(cond: bool, what: String) -> void:
	print("[v2] %-96s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _p() -> Player:
	return (_map as MapRoot).player


func _flying() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


## Holds a round open with no zombies (the smoke's own clock decides how long it lasts); off lets it end (a hold that is
## let go of ends a round with nothing left to kill).
func _freeze(on: bool) -> void:
	(_map as MapRoot).director.set_physics_process(not on)
	RoundManager.set_hold(&"smoke_v2", on)


## Lets the held round end: the strays the director slipped in around the round's start (it runs on its own timers, and
## under load they land after the smoke's kill_all) are cleared first, or the round can never end (the cause of the
## flaky "the cloud lifts with the round": `4 alive, 0 to spawn`, nothing left to kill them with the director held).
func _release() -> void:
	(_map as MapRoot).director.kill_all(true)
	RoundManager.to_spawn = 0
	_freeze(false)


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p().global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p())
	await _frames(3)
	_f = _p().carry as JetFlight
	if _f != null:
		_f.demons_enabled = false
		_f.assist = true
		_f.s.assist = true
	return _f != null


func _run() -> void:
	# T-370: seeded. The free tonic is a random pick (PerkManager.award_rng) and the Magpie drop another: a fixed seed
	# (--seed=N, default 370) makes the same tonic come every run; --tonic=<id> forces one, to try each of them.
	var seed_n: int = 370
	var forced: StringName = &""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.get_slice("=", 1))
		elif a.begins_with("--tonic="):
			forced = StringName(a.get_slice("=", 1))
	seed(seed_n)
	JetWeapons.seed_next = seed_n   # (T-375: the cannon's scatter has its own source, JetWeapons.rng)
	PerkManager.award_rng.seed = seed_n
	PerkManager.magpie_rng.seed = seed_n
	_forced_tonic = forced
	GLBus.scrip_changed.connect(func(pid: int, total: int, delta: int) -> void:
		if pid == _p_id and delta != 0:
			print("[v2]   Scrip %+d (total %d) at round %d, phase %s" % [delta, total, RoundManager.current_round, str(_rl.phase) if _rl != null else "-"]))
	Campaign.reset()
	GameState.bot_count = 0
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "assisted"
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _p() != null and _p().is_inside_tree(), 10.0)
	await _secs(1.0)
	_p().set_process_unhandled_input(false)
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	(_map as MapRoot).director.kill_all(true)
	GLConsole.run("open_doors")
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_rl = _map.find_child("RocketLaunch", true, false) as RocketLaunch
	_check(_hub != null and _af != null and _rl != null, "Map 0 has its JetHub, the Ho 229 and the rocket site")
	if _hub == null or _af == null or _rl == null:
		_finish()
		return
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	_rl.gate_round = 3   # the gate opened in round 3: the first launch is round 6, the next round 10
	_rl.cfg = _rl.cfg.duplicate(true)
	_rl.cfg.merge(WAIT, true)
	await _frames(5)
	await _first_launch()
	if "--only-first" in OS.get_cmdline_user_args():
		_finish()
		return
	if _alive():
		await _land()
	await _second_launch()
	_finish()


# ---------------------------------------------------------------- 1: shot down

func _first_launch() -> void:
	var me: int = _p().player_id
	var scrip0: int = Economy.get_scrip(me)
	var owned0: int = PerkManager.owned(me).size()
	_p_id = me
	if _forced_tonic != &"":
		var opts: Array = PerkManager.award_perk_options(me)
		var idx: int = opts.find(_forced_tonic)
		if idx >= 0:
			var rr: RandomNumberGenerator = RandomNumberGenerator.new()
			for sd: int in range(1, 5000):
				rr.seed = sd
				if rr.randi_range(0, opts.size() - 1) == idx:
					PerkManager.award_rng.seed = sd
					break
	RoundManager.debug_set_round(6)
	await _until(func() -> bool: return RoundManager.current_round == 6 and RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	_freeze(true)
	(_map as MapRoot).director.kill_all(true)
	_check(_rl.armed and _rl.due, "round 6: the warning is out at the round's start, the launch is due")
	_check(_rl.phase == RocketLaunch.Phase.READY and _rl.pad_kills == 0, "the rocket still stands on the table")
	var window: float = V2Schedule.window_s(_rl.sched_n)
	# the pilot gets in AFTER the warning and takes off
	_check(await _board(), "the warning is out; the airframe's Use seats the pilot")
	if _f == null:
		return
	# the Scrip baseline is taken here, with the strays cleared: a zombie the director slipped in at the round's start
	# (under load, after the first kill_all) pays its 10..25 Scrip when something kills it, and that is not the award
	(_map as MapRoot).director.kill_all(true)
	await _frames(3)
	scrip0 = Economy.get_scrip(me)
	var strip: Dictionary = _af.runway()
	var east: Vector3 = JetTestPilot.flat(strip["dir"])
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	pilot.lead_deg = 22.0
	pilot.turn_side(1)
	var t0: float = _rl.t
	var t: float = 0.0
	while t < 45.0 and _alive() and _f.phase == JetFlight.Phase.ROLL:
		_f.input_override = pilot.take_off(east)
		await _frames(1)
		t += _dt
	_check(_flying(), "it takes off (%.1f s after boarding)" % t)
	if not _flying():
		return
	var site: Vector3 = _rl.global_position
	print("[v2]   the Stellung is %.0f m from the runway; the sequence is %.1f s in at take-off" % [Vector2(site.x - _f.s.pos.x, site.z - _f.s.pos.z).length(), _rl.t - t0])
	# fly out beyond the site (away from the runway), come round onto its line, then pull the table's clock in so that
	# it lifts as the pilot reaches gun range; the cannon on the rocket
	var back: Vector3 = JetTestPilot.flat(strip["center"] - site)   # from the site towards the runway
	var far_pt: Vector3 = site - back * 1100.0
	var fired_frames: int = 0
	var firing: bool = false
	var first_fire_t: float = -1.0
	var lift_seen: float = -1.0
	var state: String = "climb"   # (T-364: the strip takes off west, away from the site: climb straight out before the turn back east)
	var set_t: float = -1.0
	var lift_set: float = -1.0
	t = 0.0
	while t < 220.0 and _flying() and _rl.intercepts == 0 and _rl.phase != RocketLaunch.Phase.GONE:
		var to_site: Vector3 = site - _f.s.pos
		var near: float = Vector2(to_site.x, to_site.z).length()
		var inp: Dictionary
		if _rl._lift_t >= 0.0 and _rl.target_mode() == &"air":
			if lift_seen < 0.0:
				lift_seen = t
			var aim_at: Vector3 = _rl.rocket_center() + _rl.rocket_velocity() * clampf((_rl.rocket_center() - _f.s.pos).length() / 620.0, 0.05, 1.0)
			var to_t: Vector3 = aim_at - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var rd: float = to_t.length()
			var cone: float = maxf(deg_to_rad(1.6), atan(4.0 / maxf(1.0, rd)))
			# (the guns kick the nose up as they fire: once on, the trigger stays down through a wider cone)
			var in_sight: bool = _f.s.fwd().angle_to(to_t) < cone * (2.0 if firing else 1.0) and rd < 480.0
			firing = in_sight
			if in_sight:
				fired_frames += 1
				if first_fire_t < 0.0:
					first_fire_t = _rl._lift_t
			inp = pilot.toward(to_t, 0.25 if rd < 600.0 else 0.8, {"fire": in_sight, "airbrake_set": _f.s.speed > 52.0})
		elif state == "climb":
			inp = pilot.cruise(east, 160.0, 85.0)
			if _f.agl > 120.0:
				state = "out"
		elif state == "out":
			inp = pilot.cruise(JetTestPilot.flat(far_pt - _f.s.pos), site.y + 150.0, 85.0)
			if near > 950.0:
				state = "turn"
		else:
			var aim: Vector3 = to_site + Vector3(0, 10.0, 0)
			inp = pilot.toward(aim, 0.8)
			if set_t < 0.0 and _f.s.fwd().angle_to(to_site) < deg_to_rad(10.0) and near < 800.0 and _f.agl > 150.0:
				set_t = t
				var go_in: float = maxf((near - 500.0) / maxf(_f.s.speed, 40.0), 0.5)
				lift_set = _rl.t + go_in
				_rl.cfg["count_at"] = lift_set - 10.0
				_rl.cfg["ignite_at"] = lift_set - 1.0
				_rl.cfg["main_at"] = lift_set - 0.5
				_rl.cfg["liftoff_at"] = lift_set
				print("[v2]   on the approach %.0f m out at %.0f m/s: the table lifts off in %.1f s" % [near, _f.s.speed, go_in])
		_f.input_override = inp
		_f.health = maxf(_f.health, 60.0)
		await _frames(1)
		t += _dt
	var gn: JetGunnery = _f.guns() if is_instance_valid(_f) else null
	print("[v2]   the cannon: %d rounds hit the rocket (%d kills), the rocket has %.0f / %.0f health, damagers %s" % [gn.hits_target if gn != null else -1, gn.target_kills if gn != null else -1, _rl.target.hp, _rl.target.max_hp, str(_rl.target.damagers)])
	print("[v2]   the pattern ended after %.1f s: flying %s, phase %s, table t %.1f, lift-off set for %.1f, lift timer %.1f, intercepts %d, jet at %s (%.0f m up)" % [t, str(_flying()), str(_rl.phase), _rl.t, lift_set, _rl._lift_t, _rl.intercepts, str(_f.s.pos) if is_instance_valid(_f) else "-", _f.agl if is_instance_valid(_f) else 0.0])
	_check(lift_seen >= 0.0, "the rocket lifts off (%.0f s into the flight, climb window %.0f s)" % [lift_seen if lift_seen >= 0.0 else -1.0, window])
	_check(_rl.intercepts == 1 and _rl.shot_down, "the cannon shoots it down in the climb (first rounds at %.1f s into it, %d frames on it)" % [first_fire_t, fired_frames])
	_check(first_fire_t >= 0.0 and first_fire_t < window + 3.0, "... while it was still in its slow climb")
	_check(_rl.misses == 0 and _rl.strike_zone == &"" and not _rl.strike_active, "no strike follows")
	_check(not _rl.rocket.visible and _rl.target_mode() == &"off", "the rocket is gone from the sky and from the target list")
	print("[v2]   the award: %s" % str(_rl.last_result.get("text", "")))
	_check(PerkManager.owned(me).size() == owned0 + 1 and str(_rl.last_result.get("award", {}).get("kind", "")) == "perk", "a free tonic: one (%d owned)" % PerkManager.owned(me).size())
	_check(int(_rl.last_result.get("award", {}).get("scrip", 0)) == 0 and Economy.get_scrip(me) == scrip0, "and no Scrip for the kill (tonic %s, %+d)" % [str(_rl.last_result.get("award", {}).get("perk", "")), Economy.get_scrip(me) - scrip0])
	_check(_rl.sched_n == 1 and _rl.sched_last == 6, "the launch is used up (n %d, last round %d)" % [_rl.sched_n, _rl.sched_last])
	_check(int(GameState.flags.get(RocketLaunch.FLAG, 0)) == 1, "the flag a late joiner reads says: gone")


func _land() -> void:
	var strip: Dictionary = _af.runway()
	var west: Vector3 = -JetTestPilot.flat(strip["dir"])
	var c: Vector3 = strip["center"]
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	_f.s.pos = Vector3(c.x - west.x * 560.0, c.y + 60.0, c.z - west.z * 560.0)
	_f.s.basis = Basis.looking_at(west, Vector3.UP)
	FlightModel.trim_level(_f.s, 50.0, _f.fm)
	_f.s.throttle = 0.35
	_f.aim_dir = west
	var t: float = 0.0
	while t < 120.0 and _alive():
		_f.input_override = pilot.final(strip, west)
		await _frames(1)
		t += _dt
	print("[v2]   the pilot lands (%.0f s) or is down" % t)
	if _alive():
		_f.bail()
	await _frames(5)


# ---------------------------------------------------------------- 2: got away

func _second_launch() -> void:
	var me: int = _p().player_id
	_rl.cfg.merge(QUICK, true)
	_rl.gate_round = 3
	_freeze(false)
	# round 7..9: nothing; round 10: the second launch (4 rounds on)
	RoundManager.debug_set_round(7)
	await _until(func() -> bool: return RoundManager.current_round == 7 and RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	_freeze(true)
	_check(not _rl.due and not _rl.launch_due(9) and _rl.launch_due(10), "round 7: no launch; the next is round 10")
	await _until(func() -> bool: return _rl.phase == RocketLaunch.Phase.READY, 60.0)
	_release()
	RoundManager.debug_set_round(10)
	await _until(func() -> bool: return RoundManager.current_round == 10 and RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	_freeze(true)
	(_map as MapRoot).director.kill_all(true)
	_check(_rl.armed and _rl.due, "round 10: the second warning")
	var began: bool = await _until(func() -> bool: return _rl.phase == RocketLaunch.Phase.SEQUENCE, 5.0)
	_check(began and absf(_rl.window - V2Schedule.window_s(1)) < 0.001, "the second launch climbs in %.0f s (a second shorter)" % _rl.window)
	# keep the player clear of the blast and of the table
	_p().global_position = _rl.global_position + Vector3(-12.0, 0.05, -14.0)
	_p().velocity = Vector3.ZERO
	var gone: bool = await _until(func() -> bool: return _rl.phase == RocketLaunch.Phase.GONE, 60.0)
	_check(gone and _rl.misses == 1 and _rl.intercepts == 1, "nobody shoots it: it gets away (misses %d)" % _rl.misses)
	var zoned: bool = await _until(func() -> bool: return _rl.strike_zone != &"", 12.0)
	_check(zoned, "a STAUB strike is announced on %s" % str(_rl.strike_zone))
	_check(not _rl.strike_active, "it lies down at the next round's start, not now")
	var zone: StringName = _rl.strike_zone
	# put the player in the zone that will be struck
	var rect: Rect2 = V2Strike.zone_rect(get_tree(), zone)
	_check(rect.size != Vector2.ZERO, "the zone has a footprint (%.0f x %.0f)" % [rect.size.x, rect.size.y])
	_release()
	RoundManager.debug_set_round(11)
	await _until(func() -> bool: return RoundManager.current_round == 11 and RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	_freeze(true)
	(_map as MapRoot).director.kill_all(true)
	_check(_rl.strike_active and _rl.strike.active, "round 11: the cloud lies over %s" % str(zone))
	var inside: Vector3 = Vector3(rect.get_center().x, V2Strike.zone_floor(get_tree(), zone) + 0.3, rect.get_center().y)
	_p().global_position = inside
	_p().velocity = Vector3.ZERO
	var slowed: bool = await _until(func() -> bool: return _p().extra_move_mult() < 1.0, 8.0)
	_check(slowed, "a player in it is slowed (x%.2f)" % _p().extra_move_mult())
	GameState.god_mode = false   # (it must not hurt even when nothing protects the player)
	var hp_before: float = _p().hp
	_p().global_position = inside
	await _secs(8.0)
	_check(_p().hp >= hp_before - 0.01, "and not hurt (%.0f hp)" % _p().hp)
	_p().global_position = _af.global_position + Vector3(0, 0.6, 0)   # the airfield: another zone
	var freed: bool = await _until(func() -> bool: return is_equal_approx(_p().extra_move_mult(), 1.0), 4.0)
	_check(freed, "stepping out frees them")
	_release()   # the round is over: the manager's own signal
	var ended: bool = await _until(func() -> bool:
		if RoundManager.state == RoundManager.State.ROUND and RoundManager.alive > 0:
			(_map as MapRoot).director.kill_all(true)   # (a stray that arrived late: see _release)
		return not _rl.strike_active and _rl.strike_zone == &"", 40.0)
	_check(ended, "the cloud lifts with the round (round state %s, %d alive, %d to spawn, held %s)" % [str(RoundManager.state), RoundManager.alive, RoundManager.to_spawn, str(RoundManager.is_held())])
	await _until(func() -> bool: return not _rl.strike.active, 20.0)
	_check(not _rl.strike.active and is_equal_approx(_p().extra_move_mult(), 1.0), "and is gone")
	_check(_p().is_alive(), "the player is alive: the cloud was never a threat")
	_check(PerkManager.owned(me).size() == 1, "no second tonic")
	_freeze(false)


func _finish() -> void:
	print("[v2] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[v2]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
