extends Node
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL on real Map 0, fought by one scripted pilot on EASY (JetTestPilot,
## only pointing, as a player with the mouse) with the encounter, the ship and the jet stepped by the game:
##   1  the schedule: the jet has flown, round 14 starts, the ship comes (the title card, the bar with its pips, the
##      console verb answers)
##   2  the pilot boards, takes off and fights it phase by phase: the turrets (cannon, Irrlicht on a lock), the engines
##      (cannon, Irrlicht, Hagel), the gas cells (bombs on the spine, the bomb sight sees the deck; cannon when the
##      bombs are gone), the gondola in the fall (the air kill); it lands on Easy's approach and rearms when the guns
##      run dry (the fight's 8 s turnaround)
##   3  the ends: the air kill, the rewards (a perk tier, the jet upgrade: two more Irrlicht on the next sortie), the
##      round lets go
## Seeded (seed 369 for the cannon's spread and the encounter's own rng): the same run every time.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_totenvogel.tscn [-- --bots=2] [-- --quick]
## --quick: the console's phase jumps instead of the fight (a fast check of the plumbing).

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const BOUNDS_C: Vector2 = Vector2(12.0, 20.0)
const FIGHT_LIMIT_S: float = 780.0
const SETUP_M: float = 640.0       # the attack run starts this far out from the part
const FIRE_M: float = 560.0        # the cannon opens inside this
const BREAK_M: float = 200.0       # and breaks off this close to the part
const HULL_BREAK_M: float = 110.0  # or this close to the hull
const EXTEND_M: float = 400.0      # the extension: this far from the hull before the next run

var _fails: PackedStringArray = []
var _map: Node3D
var _hub: JetHub
var _af: Ho229Airframe
var _f: JetFlight
var _enc: TotenvogelEncounter
var _dt: float = 1.0 / 60.0
var _quick: bool = false
var _bots: int = 0
# the fight's record
var _phase_at: Dictionary = {}
var _sorties: int = 0
var _landings: int = 0
var _crashes: int = 0
var _fight_t: float = 0.0
var _state: String = "setup"
var _tgt: TotenvogelPart = null
var _bomb_cd: float = 0.0
var _passes: int = 0
var _approach_trips: int = 0
var _strip: Dictionary = {}
var _missile_at: Dictionary = {}   # part -> fight time the last Irrlicht went at it
var _break_up: bool = true
var _bombs_dropped: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_totenvogel_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a == "--quick":
			_quick = true
		elif a.begins_with("--bots="):
			_bots = int(a.trim_prefix("--bots="))
	seed(369)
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
	print("[tv] %-100s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _p() -> Player:
	return (_map as MapRoot).player


func _flying() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _ship() -> TotenvogelShip:
	return _enc.ship if _enc != null and is_instance_valid(_enc.ship) else null


func _w() -> JetWeapons:
	return JetMods.find(_f, &"JetWeapons") as JetWeapons if is_instance_valid(_f) else null


func _board() -> bool:
	await _until(func() -> bool: return _hub.ready_in(_af) <= 0.0, 30.0)
	await _frames(2)
	_p().global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p())
	await _frames(3)
	_f = _p().carry as JetFlight
	if _f != null:
		_f.demons_enabled = false
		_sorties += 1
	return _f != null


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = _bots
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "easy"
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
	_enc = TotenvogelEncounter.find(get_tree())
	_check(_hub != null and _af != null and _enc != null, "Map 0 has its JetHub, the Ho 229 and the airship's encounter")
	if _hub == null or _af == null or _enc == null:
		_finish()
		return
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	_strip = _af.runway()
	await _frames(5)
	await _arrival()
	if _ship() == null:
		_finish()
		return
	if _quick:
		await _quick_jumps()
	else:
		await _fight()
	await _after()
	_finish()


# ---------------------------------------------------------------- 1: the schedule and the arrival

func _arrival() -> void:
	_check(not R.due(14, false, _enc.next_round), "before the jet has flown it does not come")
	_check(_enc.next_round == 14, "its first visit is round 14 (%d)" % _enc.next_round)
	GameState.set_flag(&"ho229_flown", true)
	RoundManager.debug_set_round(13)
	await _until(func() -> bool: return RoundManager.current_round == 13 and RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	(_map as MapRoot).director.kill_all(true)
	await _until(func() -> bool: return RoundManager.state != RoundManager.State.ROUND, 40.0)
	_check(RoundManager.is_reserved(14), "the round before: round 14 is kept for it (no Foreman, no Bellringer)")
	await _until(func() -> bool: return RoundManager.current_round == 14 and RoundManager.state == RoundManager.State.ROUND, 60.0)
	RoundManager.to_spawn = 0
	(_map as MapRoot).director.kill_all(true)
	RoundManager.set_hold(&"smoke_tv", true)
	(_map as MapRoot).director.set_physics_process(false)
	var came: bool = await _until(func() -> bool: return _ship() != null, 5.0)
	_check(came and _enc.phase == HomageEncounter.Phase.ACTIVE, "round 14: it comes")
	if not came:
		return
	var s: TotenvogelShip = _ship()
	_check(s.parts.size() == 16, "16 parts: 6 turrets, 4 engines, 5 gas cells, the gondola (%d)" % s.parts.size())
	var targets: Array = JetTargets.all(get_tree())
	var flak_n: int = targets.filter(func(n: Node) -> bool: return n is TotenvogelPart and (n as TotenvogelPart).kind == &"flak").size()
	var cell_n: int = targets.filter(func(n: Node) -> bool: return n is TotenvogelPart and (n as TotenvogelPart).kind == &"gas_cell").size()
	_check(flak_n == 6 and cell_n == 0, "the turrets are jet targets, the gas cells hidden until phase 3 (%d turrets, %d cells)" % [flak_n, cell_n])
	var d: float = Vector2(s.global_position.x - BOUNDS_C.x, s.global_position.z - BOUNDS_C.y).length()
	_check(d > 750.0 and s.global_position.y > 300.0, "it comes in from beyond the north-east edge (%.0f m out, %.0f m up)" % [d, s.global_position.y])
	await _secs(5.0)
	var hud: BossHud = _enc.hud
	_check(hud != null and hud.has_bar("totenvogel"), "the title card is up and the boss bar is on")
	_check(hud != null and hud.pips_of("totenvogel").size() == 6, "the bar carries a pip per turret (%d)" % (hud.pips_of("totenvogel").size() if hud != null else -1))
	_check(hud != null and hud.sub_of("totenvogel").contains(s.phase_goal()), "the phase's goal is typed under the bar ('%s')" % (hud.sub_of("totenvogel") if hud != null else ""))
	_check(GLConsole.run("totenvogel status").begins_with("Totenvogel: phase 1"), "the console verb answers: %s" % GLConsole.run("totenvogel status"))
	s.phase_changed.connect(func(p: int) -> void: _phase_at[p] = _fight_t)


# ---------------------------------------------------------------- 1b: the plumbing (quick)

func _quick_jumps() -> void:
	var s: TotenvogelShip = _ship()
	var t0: Dictionary = {}
	for k: StringName in R.KINDS:
		t0[k] = R.part_hp(k, 1)
	# a hit through JetTargets.hit, as T-365's weapons make it
	var f0: TotenvogelPart = s.part_of(&"flak", 0)
	JetTargets.hit(f0, 600.0, _p().player_id, &"cannon")
	_check(absf(f0.hp - (t0[&"flak"] - 600.0)) < 0.1, "a hit through JetTargets.hit takes health (%.0f left)" % f0.hp)
	var e0: TotenvogelPart = s.part_of(&"engine", 0)
	JetTargets.hit(e0, 1000.0, _p().player_id, &"missile")
	_check(e0.hp > t0[&"engine"] - 1000.0 + 1.0, "an engine is armoured in phase 1 (%.0f left after 1000)" % e0.hp)
	_enc.jump_to_phase(2)
	_check(s.phase == R.ENGINES, "the console's phase 2 (phase %d)" % s.phase)
	await _secs(0.5)
	_check(_enc.hud.pips_of("totenvogel").size() == 4, "four engine pips")
	_enc.jump_to_phase(3)
	await _secs(1.0)
	_check(s.phase == R.SPINE, "phase 3: the spine")
	var cells: Array = JetTargets.all(get_tree()).filter(func(n: Node) -> bool: return n is TotenvogelPart and (n as TotenvogelPart).kind == &"gas_cell")
	_check(cells.size() == 5, "the gas cells are targets now (%d)" % cells.size())
	# a bomb on the deck: the burst finds the cell
	var c2: TotenvogelPart = s.part_of(&"gas_cell", 2)
	var hits: Vector2i = JetTargets.burst(get_tree(), c2.global_position + Vector3.UP * 2.0, 9.0, 1500.0, _p().player_id, &"bomb")
	_check(c2.dead and hits.x >= 1, "a bomb's burst on the spine destroys the cell under it (%s)" % str(hits))
	# the deck: a ray from above (the bomb's, the sight's: MASK_GROUND) stops on it
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(c2.global_position + Vector3.UP * 80.0, c2.global_position + Vector3.DOWN * 40.0, JetFlight.MASK_GROUND)
	var hit: Dictionary = s.get_world_3d().direct_space_state.intersect_ray(q)
	_check(not hit.is_empty() and hit.get("collider") == s.hull, "a ray from above stops on the spine deck (%s)" % str(hit.get("position", "-")))
	_enc.jump_to_phase(4)
	await _secs(1.0)
	_check(s.phase == R.FALL, "phase 4: the fall")
	var g: TotenvogelPart = s.part_of(&"gondola", 0)
	JetTargets.hit(g, 99999.0, _p().player_id, &"missile")
	await _secs(0.5)
	_check(s.phase == R.DOWN and s.air_kill and _enc.outcome == &"air", "the gondola destroyed in the fall: the air kill (%s)" % _enc.outcome)


# ---------------------------------------------------------------- 2: the fight

func _fight() -> void:
	_fight_t = 0.0
	var log_t: float = 0.0
	while _fight_t < FIGHT_LIMIT_S and _enc.outcome == &"":
		if not _alive():
			if _sorties > 0 and _state != "landed":
				_crashes += 1
			_state = "landed"
			if not await _sortie_start():
				break
			continue
		var w: JetWeapons = _w()
		if _need_rearm(w) and _flying():
			await _rearm()
			continue
		_f.input_override = _fight_step()
		await _frames(1)
		_fight_t += _dt
		if _fight_t - log_t >= 10.0:
			log_t = _fight_t
			var s: TotenvogelShip = _ship()
			if s != null and is_instance_valid(_f):
				print("[tv]   t=%5.0f phase %d dead %s | jet %s agl %.0f v %.0f ammo %d irr %d hagel %d bombs %d | state %s tgt %s (%.0f m) passes %d" % [_fight_t, s.phase, str(s.dead), str(_f.s.pos.round()), _f.agl, _f.s.speed, _f.ammo, w.missiles if w != null else -1, w.rockets if w != null else -1, _f.bombs, _state, _tgt.name if is_instance_valid(_tgt) else "-", _f.s.pos.distance_to(_tgt.global_position) if is_instance_valid(_tgt) else 0.0, _passes])
	var s2: TotenvogelShip = _ship()
	print("[tv]   the fight: %.0f s, %d sorties, %d landings, %d crashes, %d passes, outcome '%s'; phases at %s; damage by weapon %s; log:" % [_fight_t, _sorties, _landings, _crashes, _passes, _enc.outcome, str(_phase_at), str(s2.hits_by_kind) if s2 != null else "-"])
	if s2 != null:
		for l: String in s2.log_lines:
			print("[tv]     " + l)
	var forced: int = 0
	if s2 != null:
		for p: TotenvogelPart in s2.parts:
			if p.forced:
				forced += 1
	_check(_phase_at.has(R.ENGINES) and _phase_at.has(R.SPINE) and _phase_at.has(R.FALL), "every phase is reached (%s)" % str(_phase_at))
	_check(_enc.outcome == &"air", "the pilot brings it down in the air: the air kill (%s)" % _enc.outcome)
	_check(_fight_t >= 300.0 and _fight_t <= 600.0, "one pilot on Easy takes 5 to 10 minutes (%.1f min; the design's 6 to 9)" % (_fight_t / 60.0))
	_check(forced <= 2, "the pilot's guns did it, not the fail-safes (%d parts given out)" % forced)
	_check(_crashes == 0, "the pilot never flew into it (%d crashes)" % _crashes)


## When the pilot goes home to rearm (a player's plain sense: out of missiles and low on rounds, low on fuel, out
## of bombs on the spine; and before the last gas cell, a fresh load for the gondola's fall).
func _need_rearm(w: JetWeapons) -> bool:
	if _f.s.fuel < 28.0:
		return true
	var s: TotenvogelShip = _ship()
	if s == null or s.phase >= R.FALL:
		return false
	var miss: int = w.missiles if w != null else 0
	match s.phase:
		R.SPINE:
			var cells: int = s.alive_of(&"gas_cell").size()
			if cells <= 1 and (miss < 3 or _f.ammo < 200):
				return true
			return _f.bombs == 0 and _f.ammo < 60
		_:
			return miss == 0 and _f.ammo < 110


func _sortie_start() -> bool:
	if not await _board():
		_check(false, "the pilot boards for sortie %d" % (_sorties + 1))
		return false
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	var pilot: JetTestPilot = JetTestPilot.new(_f, false, true)
	var t: float = 0.0
	while t < 45.0 and _alive() and _f.phase == JetFlight.Phase.ROLL:
		_f.input_override = pilot.take_off(east)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	# the climb-out, straight ahead to 200 m
	t = 0.0
	while t < 30.0 and _flying() and _f.agl < 180.0:
		_f.input_override = pilot.cruise(east, 260.0, 80.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	_state = "setup"
	_tgt = null
	print("[tv]   sortie %d airborne at t=%.0f (%.0f m up)" % [_sorties, _fight_t, _f.agl if _flying() else -1.0])
	return _flying()


var _pilot: JetTestPilot = null


func _pl() -> JetTestPilot:
	if _pilot == null or _pilot.f != _f:
		_pilot = JetTestPilot.new(_f, false, true)
		_pilot.lead_deg = 40.0
	return _pilot


## The part to go for: the current phase's, the one whose run-in point is nearest and inside the bounds.
func _pick() -> TotenvogelPart:
	var s: TotenvogelShip = _ship()
	if s == null:
		return null
	var k: StringName = &"gondola" if s.phase >= R.FALL else StringName(str(R.phase_cfg(s.phase).get("end_kind", "flak")))
	var best: TotenvogelPart = null
	var best_d: float = INF
	for p: TotenvogelPart in s.parts:
		if p.kind != k or not p.is_alive():
			continue
		var su: Vector3 = _setup_point(p)
		var d: float = _f.s.pos.distance_to(su)
		var r: float = Vector2(su.x - BOUNDS_C.x, su.z - BOUNDS_C.y).length()
		if r > 700.0:
			d += 3000.0
		if d < best_d:
			best_d = d
			best = p
	return best


## The way out from a part (world): its side of the hull, flattened enough to fly (a top part from abeam and above,
## a bottom part from abeam and below).
func _attack_dir(p: TotenvogelPart) -> Vector3:
	var s: TotenvogelShip = _ship()
	var local: Vector3 = p.position
	var out_l: Vector3 = Vector3(local.x, local.y, 0.0)
	if absf(local.z) > 80.0:
		out_l = Vector3(0.0, 0.0, signf(local.z))
	var out: Vector3 = (s.global_basis * out_l).normalized() if out_l.length() > 0.01 else Vector3.UP
	var flat: Vector3 = Vector3(out.x, 0.0, out.z)
	if flat.length() < 0.35:
		var right: Vector3 = s.global_basis.x
		var side: float = 1.0 if (_f.s.pos - s.global_position).dot(right) >= 0.0 else -1.0
		flat = right * side
	flat = flat.normalized()
	var el: float = clampf(out.y, -0.4, 0.6)
	if p.kind == &"gas_cell":
		el = 0.55
	elif p.kind == &"gondola":
		el = -0.12 if s.global_position.y - (_f.s.pos.y - _f.agl) > 160.0 else 0.08
	return (flat * cos(asin(el)) + Vector3.UP * el).normalized()


func _setup_point(p: TotenvogelPart) -> Vector3:
	var at: Vector3 = p.global_position + _attack_dir(p) * SETUP_M + _ship().vel * (SETUP_M / 90.0)
	at.y = maxf(at.y, 110.0)
	return at


func _hull_dist() -> float:
	var s: TotenvogelShip = _ship()
	var local: Vector3 = s.global_transform.affine_inverse() * _f.s.pos
	var half: float = R.f("ship", "length_m", 170.0) * 0.5 - R.f("ship", "radius_m", 13.5)
	var on_axis: Vector3 = Vector3(0.0, 0.0, clampf(local.z, -half, half))
	var dz: float = (local - on_axis).length() - R.f("ship", "radius_m", 13.5)
	var gond: Vector3 = Vector3(0.0, R.f("ship", "gondola_y", -16.5), R.f("ship", "gondola_z", -48.0))
	return minf(dz, (local - gond).length() - 14.0)


func _fight_step() -> Dictionary:
	var s: TotenvogelShip = _ship()
	var pilot: JetTestPilot = _pl()
	var w: JetWeapons = _w()
	_bomb_cd = maxf(0.0, _bomb_cd - _dt)
	if s == null or s.phase >= R.DOWN:
		return pilot.cruise(JetTestPilot.flat(_f.s.fwd()), 200.0, 80.0)
	if _tgt == null or not _tgt.is_alive():
		_tgt = _pick()
		if _state == "attack":
			_state = "extend"
	if _tgt == null:
		return pilot.cruise(JetTestPilot.flat(Vector3(BOUNDS_C.x, 0, BOUNDS_C.y) - _f.s.pos), 260.0, 80.0)
	if w != null and w._selected != _tgt:
		w._selected = _tgt
	var hd: float = _hull_dist()
	var tp: Vector3 = _tgt.global_position
	var lead: Vector3 = R.lead_point(_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0), tp, s.vel, 620.0)
	var to_t: Vector3 = lead - _f.s.pos
	var dist: float = to_t.length()
	var extra: Dictionary = {}
	# spine phase with bombs left: bomb runs along the hull
	if s.phase == R.SPINE and _f.bombs > 0:
		return _bomb_step(s, pilot, w)
	match _state:
		"setup":
			var su: Vector3 = _setup_point(_tgt)
			var head: Vector3 = JetTestPilot.flat(su - _f.s.pos)
			var dsu: float = pilot.dist_to(su)
			if hd < HULL_BREAK_M + 40.0:
				_state = "extend"
			elif dsu < 160.0 or (dist < SETUP_M + 60.0 and _f.s.fwd().angle_to(to_t) < deg_to_rad(50.0)):
				_state = "attack"
			var alt_over: float = su.y - (_f.s.pos.y - _f.agl)
			return pilot.cruise(head, clampf(alt_over, 110.0, 520.0), 85.0)
		"attack":
			if dist < BREAK_M or hd < HULL_BREAK_M:
				_state = "extend"
				_passes += 1
				_break_up = _f.s.pos.y >= s.global_position.y - 4.0 or _f.agl < 150.0
			var ang: float = _f.s.fwd().angle_to(to_t)
			var r_t: float = float(R.part_cfg(_tgt.kind).get("radius", 4.0))
			var cone: float = atan((r_t + 2.5) / maxf(1.0, dist))
			extra["fire"] = dist < FIRE_M and ang < cone
			# one Irrlicht a target on a solid lock (another only if it still stands when the first should have struck)
			var last_m: float = float(_missile_at.get(_tgt, -100.0))
			if w != null and w.missiles > 0 and w.lock != null and w.lock.locked and w.lock.target == _tgt and dist > 250.0 and _fight_t - last_m > 7.0 					and (_tgt.kind != &"engine" or _tgt.hp > 1300.0 or _fight_t - last_m > 7.0):
				extra["missile"] = true
				extra["weapon_set"] = 0
				_missile_at[_tgt] = _fight_t
			elif w != null and w.missiles == 0 and w.rockets > 0 and _tgt.kind in [&"engine", &"gondola"] and dist < 450.0 and ang < cone * 0.8:
				extra["weapon_set"] = 1
				extra["missile"] = true
			elif w != null:
				extra["weapon_set"] = 0 if w.missiles > 0 else 1
			if _f.agl < 70.0:
				to_t.y = maxf(to_t.y, 0.0)
			return pilot.toward(to_t.normalized(), 0.6, extra)
		_:
			# extend: away from the hull, inside the bounds, then the next run
			var away: Vector3 = JetTestPilot.flat(_f.s.pos - s.global_position)
			var r: Vector2 = Vector2(_f.s.pos.x - BOUNDS_C.x, _f.s.pos.z - BOUNDS_C.y)
			if r.length() > 620.0:
				away = JetTestPilot.flat(Vector3(-r.x, 0.0, -r.y))
			if hd > EXTEND_M or (r.length() > 700.0 and hd > 250.0):
				_state = "setup"
				_tgt = _pick()
			# the break: up and away over the hull's top half, down and away under it (the fastest way off it)
			if hd < 160.0:
				var esc: Vector3 = (away + Vector3.UP * (0.8 if _break_up else -0.45)).normalized()
				if _f.agl < 90.0:
					esc.y = maxf(esc.y, 0.3)
				return pilot.toward(esc, 0.8)
			var want_alt: float = clampf(s.global_position.y - (_f.s.pos.y - _f.agl) + (40.0 if _break_up else -40.0), 120.0, 480.0)
			return pilot.cruise(away, want_alt, 90.0)


## Phase 3 with bombs: run along the hull's line over the spine, 60 m over the deck, drop on a cell when the sight's
## point is on it.
func _bomb_step(s: TotenvogelShip, pilot: JetTestPilot, w: JetWeapons) -> Dictionary:
	var fwd: Vector3 = JetTestPilot.flat(-s.global_basis.z)
	var deck_y: float = s.global_position.y + R.f("ship", "radius_m", 13.5)
	var want_alt: float = deck_y + 70.0 - (_f.s.pos.y - _f.agl)
	var along_dir: Vector3 = fwd if _f.s.fwd().dot(fwd) >= 0.0 else -fwd
	match _state:
		"bomb_run":
			# on the line: steer for a point on the hull's axis ahead
			var line_pt: Vector3 = s.global_position + along_dir * ((_f.s.pos - s.global_position).dot(along_dir) + 220.0)
			var extra: Dictionary = {}
			if w != null and w.sight != null and _bomb_cd <= 0.0:
				w.bomb_point()
				if w.sight.hot:
					extra["bomb"] = true
					_bomb_cd = 0.6
					_bombs_dropped += 1
					print("[tv]   bomb %d: the sight is hot (%d in its blast), %.0f m over the deck, %.0f m off the line" % [_bombs_dropped, w.sight.hot_count, _f.s.pos.y - deck_y, absf((_f.s.pos - s.global_position).dot(s.global_basis.x))])
			if (_f.s.pos - s.global_position).dot(along_dir) > 160.0:
				_state = "bomb_turn"
				_passes += 1
			return pilot.cruise(JetTestPilot.flat(line_pt - _f.s.pos), want_alt, 70.0, extra)
		"bomb_turn":
			# out to a point 700 m behind one end of the hull, on its line, and turn back along it
			var end_pt: Vector3 = s.global_position + along_dir * 650.0
			if pilot.dist_to(end_pt) < 120.0 or (_f.s.pos - s.global_position).dot(along_dir) > 600.0:
				_state = "bomb_in"
			var r: Vector2 = Vector2(_f.s.pos.x - BOUNDS_C.x, _f.s.pos.z - BOUNDS_C.y)
			if r.length() > 680.0:
				_state = "bomb_in"
			return pilot.cruise(JetTestPilot.flat(end_pt - _f.s.pos), want_alt + 20.0, 80.0)
		"bomb_in":
			# come round onto the line toward the hull
			var off: float = absf((_f.s.pos - s.global_position).dot(s.global_basis.x))
			if pilot.dist_to(s.global_position) < 330.0 and off < 40.0:
				_state = "bomb_run"
			elif pilot.dist_to(s.global_position) < 330.0:
				_state = "bomb_turn"
			pilot.turn_side(1)
			var aim_pt: Vector3 = s.global_position + (fwd if (_f.s.pos - s.global_position).dot(fwd) >= 0.0 else -fwd) * clampf(pilot.dist_to(s.global_position) - 150.0, 0.0, 400.0)
			return pilot.cruise(JetTestPilot.flat(aim_pt - _f.s.pos), want_alt, 75.0)
		_:
			_state = "bomb_turn"
			return pilot.cruise(JetTestPilot.flat(_f.s.fwd()), want_alt, 75.0)


## Out of rounds: Easy's approach onto the strip (the take-off end), the landing, the 8 s turnaround, the next sortie.
func _rearm() -> void:
	var pilot: JetTestPilot = JetTestPilot.new(_f, false, true)
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	var land: Vector3 = east
	var c: Vector3 = _strip["center"]
	var near: Vector3 = c - land * (float(_strip["length"]) * 0.5)
	var right: Vector3 = land.cross(Vector3.UP)
	var side: float = 1.0 if right.dot(_f.s.pos - c) >= 0.0 else -1.0
	var out: Vector3 = near - land * 600.0 + right * side * 160.0
	print("[tv]   rearm at t=%.0f: to the strip (ammo %d)" % [_fight_t, _f.ammo])
	var t: float = 0.0
	while t < 90.0 and _flying() and pilot.dist_to(out) > 90.0 and (_f.s.pos - out).dot(-land) < 0.0:
		_f.input_override = pilot.to_point(out, 55.0, 55.0, {"throttle": -1.0})
		await _frames(1)
		t += _dt
		_fight_t += _dt
	pilot.turn_side(-int(side))
	t = 0.0
	while t < 60.0 and _flying() and (pilot.off_heading(land) > 15.0 or absf(pilot.off_line(_strip, land)) > 30.0):
		_f.input_override = pilot.base(_strip, land, 50.0, 50.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	pilot.lead_deg = 7.0
	pilot.flare_h = 6.0
	t = 0.0
	while t < 90.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
		_f.input_override = pilot.final(_strip, land, 22.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	var landed: bool = _alive() and _f.phase == JetFlight.Phase.ROLLOUT
	t = 0.0
	while t < 30.0 and _alive():
		_f.input_override = pilot.final(_strip, land, 22.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	if landed:
		_landings += 1
		_state = "landed"
	else:
		_crashes += 1
		_state = "landed"
	print("[tv]   %s at t=%.0f; the crew's turnaround %.1f s" % ["landed" if landed else "NOT landed", _fight_t, _hub.ready_in(_af)])
	if landed:
		_check(_hub.ready_in(_af) <= R.f("encounter", "turnaround_s", 8.0) + 0.5, "the fight's turnaround is short (%.1f s)" % _hub.ready_in(_af))
	var w0: float = 0.0
	while _hub.ready_in(_af) > 0.0 and w0 < 30.0:
		await _frames(1)
		w0 += _dt
		_fight_t += _dt


# ---------------------------------------------------------------- 3: after

func _after() -> void:
	var me: int = _p().player_id
	if _enc.outcome != &"air":
		return
	_check(_enc.award_results.has(me) and not (_enc.award_results[me] as Dictionary).is_empty(), "the pilot gets a perk tier (%s)" % str(_enc.award_results.get(me, {})))
	_check(bool(GameState.flags.get(&"totenvogel_upgrade", false)), "the jet upgrade is earned")
	_check(is_equal_approx(_hub.turnaround_mult, float((R.sec("rewards").get("jet_upgrade", {}) as Dictionary).get("turnaround_mult", 0.5))), "the crew's turnaround is halved for the rest of the match (x%.2f)" % _hub.turnaround_mult)
	if is_instance_valid(_f) and _w() != null:
		_check(_w().capacity() == 6, "the flight in the air takes the two more Irrlicht (%d a load)" % _w().capacity())
	_check(_enc.next_round == 14 + int(R.sec("schedule").get("every_rounds", 12)), "the next visit is %d rounds on (round %d)" % [int(R.sec("schedule").get("every_rounds", 12)), _enc.next_round])
	# the round lets go
	RoundManager.set_hold(&"smoke_tv", false)
	(_map as MapRoot).director.set_physics_process(true)
	(_map as MapRoot).director.kill_all(true)
	RoundManager.to_spawn = 0
	var over: bool = await _until(func() -> bool: return RoundManager.state != RoundManager.State.ROUND or RoundManager.current_round > 14, 60.0)
	_check(over, "the round ends once the dead are down: the match never stalls on the ship")


func _finish() -> void:
	print("[tv] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[tv]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
