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
const SETUP_M: float = 540.0       # the attack run starts this far out from the part
const FIRE_M: float = 560.0        # the cannon opens inside this
const BREAK_M: float = 200.0       # and breaks off this close to the part
const HULL_BREAK_M: float = 110.0  # or this close to the hull
const EXTEND_M: float = 300.0      # the extension: this far from the hull before the next run

var _fails: PackedStringArray = []
var _map: Node3D
var _hub: JetHub
var _af: Ho229Airframe
var _f: JetFlight
var _enc: TotenvogelEncounter
var _dt: float = 1.0 / 60.0
var _quick: bool = false
var _bots: int = 0
var _rearm_hurt: float = 34.0      # --hurt=N: the rearm test's damage first
var _rearm_test: bool = false     # --rearm: only a take-off, a hurt jet and the way home (the landing's check)
var _level: String = "easy"        # --level=easy|assisted|direct: the pilot's assist level (the fight is tuned on Easy)
var _bots_set: bool = false
var _ground: bool = false          # --ground: the quick run lets it land (the ground wave) instead of the air kill
var _flak_line: int = 0           # --flak-line=N (T-394): N flak emplacements crewed before the siren; the fight's time is printed, not judged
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
var _break_t: float = 0.0          # a hard break turn's seconds left (a Nachtmahr on the tail)
var _shots_at: Dictionary = {}     # part -> Irrlicht fired at it
var _break_up: bool = true
var _bombs_dropped: int = 0
var _tells_seen: int = 0           # the flak tells counted so far (a new one: the pilot jinks)
var _jink_t: float = 0.0
var _jink_side: float = 1.0
var _end_why: PackedStringArray = []
var _last_seen: String = ""
var _steer: String = ""                 # T-394: which piece of the pilot's code gave the stick its last input
var _seen_d: PackedFloat32Array = []    # T-394: the hull's clearance, twice a second over the last seconds (newest last)
var _seen_a: PackedFloat32Array = []    # T-394: and the least clearance of the present course over the next 3 s
var _seen_t: float = -10.0
var _firing: bool = false
var _ms_before: float = 0.0
var _approach_was: bool = false


## The mean physics process time over `seconds` (Performance's monitor, ms).
func _avg_physics_ms(seconds: float) -> float:
	var sum: float = 0.0
	var n: int = 0
	var t: float = 0.0
	while t < seconds:
		await get_tree().physics_frame
		sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		n += 1
		t += _dt
	return sum / float(maxi(1, n))


func _ready() -> void:
	ProfileSave.path = "user://_qa_totenvogel_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a == "--quick":
			_quick = true
		elif a.begins_with("--hurt="):
			_rearm_hurt = float(a.trim_prefix("--hurt="))
		elif a == "--rearm":
			_rearm_test = true
		elif a == "--ground":
			_ground = true
		elif a.begins_with("--bots="):
			_bots = int(a.trim_prefix("--bots="))
			_bots_set = true
		elif a.begins_with("--level="):
			_level = a.trim_prefix("--level=")
		elif a.begins_with("--flak-line="):
			_flak_line = int(a.trim_prefix("--flak-line="))
	# (the full fight: one pilot and two bots, the lead's acceptance)
	if not _bots_set and not _quick and not _rearm_test:
		_bots = 2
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
	# a pilot still under his canopy walks back (the smoke's shortcut: the chute lands now)
	if _p().carry is Parachute:
		(_p().carry as Parachute)._land()
		await _frames(2)
	await _until(func() -> bool: return _hub.ready_in(_af) <= 0.0, 60.0)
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
	GLSettings.values["jet_assist_level"] = _level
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
	if _flak_line > 0:
		print("[tv]   the flak line: %d emplacements crewed before the siren (T-394)" % FlakLine.dev_buy(get_tree(), _flak_line))
	await _arrival()
	if _ship() == null:
		_finish()
		return
	# The endurance scenario times an unaided five-to-ten minute air kill.
	# The normal four-minute descent has its own real ammunition and crew
	# test in smoke_tv_landing. Keep this longer timing local to this run.
	if not _quick and not _rearm_test and not _ground:
		_enc.cfg = _enc.cfg.duplicate(true)
		_enc.cfg.max_airborne_s = _enc.cfg.failsafe_seconds
	if _rearm_test:
		await _rearm_only()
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
	_ms_before = await _avg_physics_ms(2.0)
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
	# the numbers for the note: the model's triangles per LOD, the physics frame with and without the ship
	if s.model != null and s.model.has_method(&"lod_triangles"):
		var tris: PackedInt32Array = s.model.call(&"lod_triangles")
		print("[tv]   model LOD triangles (envelope): %s; capped (low/handheld/web): %s" % [str(tris), str(s.model.get(&"capped"))])
		_check(tris.size() == 3 and tris[0] <= 30000 and tris[0] > tris[1] and tris[1] > tris[2] and tris[2] <= 2000, "three LODs, falling, the nearest under 30k triangles (%s)" % str(tris))
	var ms_with: float = await _avg_physics_ms(2.0)
	print("[tv]   physics frame (headless): %.2f ms before it came, %.2f ms with it up (attacks, model, stations, parts)" % [_ms_before, ms_with])


# ---------------------------------------------------------------- 1b: the plumbing (quick)

func _quick_jumps() -> void:
	var s: TotenvogelShip = _ship()
	await _quick_stations()
	var t0: Dictionary = {}
	for k: StringName in R.KINDS:
		t0[k] = R.part_hp(k, 1)
	# a hit through JetTargets.hit, as T-365's weapons make it
	var f0: TotenvogelPart = s.part_of(&"flak", 0)
	for st: Node in get_tree().get_nodes_in_group(&"totenvogel_stations"):
		(st as TotenvogelStation).release_all()   # (the bots' gun stops taking health off it for the measure)
		(st as TotenvogelStation).set_physics_process(false)
	await _frames(2)
	if f0.dead:
		f0 = s.part_of(&"flak", 5)
	var hp_f0: float = f0.hp
	JetTargets.hit(f0, 600.0, _p().player_id, &"cannon")
	_check(absf(f0.hp - (hp_f0 - 600.0)) < 0.1, "a hit through JetTargets.hit takes health (%.0f -> %.0f)" % [hp_f0, f0.hp])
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
	await _quick_boarding()
	_enc.jump_to_phase(4)
	await _secs(1.0)
	if _ground:
		await _quick_ground()
		return
	_check(s.phase == R.FALL, "phase 4: the fall")
	var g: TotenvogelPart = s.part_of(&"gondola", 0)
	JetTargets.hit(g, 99999.0, _p().player_id, &"missile")
	await _secs(0.5)
	_check(s.phase == R.DOWN and s.air_kill and _enc.outcome == &"air", "the gondola destroyed in the fall: the air kill (%s)" % _enc.outcome)


## The airfield's flak gun and searchlights: a player mans the gun (the hub lets a gunner hit targets) and leaves it;
## with --bots, squad bots take the free stations, the gun's shells reach a turret and a searchlight holds one.
func _quick_stations() -> void:
	var sts: Array = get_tree().get_nodes_in_group(&"totenvogel_stations")
	_check(sts.size() == 3, "the airfield has its flak gun and two searchlights (%d)" % sts.size())
	var gun: TotenvogelStation = null
	var light: TotenvogelStation = null
	for st: Node in sts:
		if (st as TotenvogelStation).kind == &"flak":
			gun = st as TotenvogelStation
		elif light == null:
			light = st as TotenvogelStation
	if gun == null or light == null:
		return
	var pid: int = _p().player_id
	_check(not _hub.may_hit_targets(pid), "on foot the hub does not let the player hit jet targets")
	if gun.operator_id != 0:
		gun.leave()   # (a bot already took it: the player has it now)
	gun.interact(_p())
	await _frames(2)
	_check(gun.operator_id == pid and _p().carry == gun and _hub.may_hit_targets(pid), "a player mans the flak gun: seated, and the hub lets its gunner hit (JetHub.may_hit_targets)")
	gun.interact(_p())
	await _frames(2)
	_check(gun.operator_id == 0 and _p().carry == null and not _hub.may_hit_targets(pid), "and leaves it again")
	if _bots <= 0:
		return
	var base_hits: int = gun.shell_hits
	var base_lit: float = light.lit_t
	var ok: bool = await _until(func() -> bool: return gun.operator_id != 0 and gun.shell_hits > base_hits and light.lit_t > base_lit + 0.5, 60.0)
	var op: Player = gun._player(gun.operator_id)
	_check(op != null and op.is_bot, "a squad bot takes the free flak gun (%s)" % (op.name if op != null else "nobody"))
	_check(ok, "the bots' gun reaches the turrets and a searchlight holds one (%d shells, %d hits, lit %.1f s, flak damage %.0f)" % [gun.shots, gun.shell_hits, light.lit_t, float(_ship().hits_by_kind.get(&"flak", 0.0))])
	_check(float(_ship().hits_by_kind.get(&"flak", 0.0)) > 0.0, "the gun's hits reach the ship's health through JetTargets.hit")


## The boarding path (phase 3): a body under a canopy over the hatch is taken into the gondola, the crew and the
## Kapitan rise, his death costs the ship half the gondola and opens the floor hatch, the drop brings you down.
func _quick_boarding() -> void:
	var g: TotenvogelGondola = _enc.gondola_set as TotenvogelGondola
	if g == null:
		_check(false, "the gondola's set is there")
		return
	var s: TotenvogelShip = _ship()
	var hatch: Vector3 = s.global_transform * (R.v3(R.sec("boarding").get("hatch", [0.0, 13.9, -12.0])) + Vector3.UP * 3.0)
	var scrip0: int = Economy.get_scrip(_p().player_id)
	Parachute.drop(_p(), hatch, s.vel)
	var in_ok: bool = await _until(func() -> bool: return g.inside.has(_p().player_id), 8.0)
	_check(in_ok and g.is_in_cabin(_p().global_position), "a parachute over the hatch's ring is taken aboard: in the cabin")
	_check(g.crew.size() >= 6 and g.kapitan != null and is_instance_valid(g.kapitan), "the crew (%d) and the Kapitan rise" % g.crew.size())
	if g.kapitan == null:
		return
	var gp: TotenvogelPart = s.part_of(&"gondola", 0)
	var hp0: float = gp.hp
	g.kapitan.take_damage(1.0e9, &"head", &"kar98k", _p().player_id, &"bullet")
	var open_ok: bool = await _until(func() -> bool: return g.open, 4.0)
	_check(open_ok, "the Kapitan dies: the floor hatch opens")
	_check(gp.hp < hp0 - 1.0, "his death costs the gondola (%.0f -> %.0f)" % [hp0, gp.hp])
	_check(Economy.get_scrip(_p().player_id) > scrip0, "the boarder is paid")
	g.exit_drop(_p())
	await _frames(2)
	_check(_p().carry is Parachute and not g.inside.has(_p().player_id), "the floor hatch: out under a parachute over the field")
	var down: bool = await _until(func() -> bool: return _p().carry == null and _p().global_position.y < 60.0, 45.0)
	_check(down, "and down on the field (%s)" % str(_p().global_position.round()))


## --ground: the fall not stopped: it lands, the ground wave comes and is beaten.
func _quick_ground() -> void:
	var s: TotenvogelShip = _ship()
	_enc._cmd(PackedStringArray(["land"]))
	var down: bool = await _until(func() -> bool: return s.phase == R.DOWN, 10.0)
	_check(down and not s.air_kill, "it lands: down on the ground, no air kill")
	var came: bool = await _until(func() -> bool: return _enc.crew_spawned > 0, 10.0)
	_check(came and _enc.crew_total >= 24, "the ground wave: its crew come (%d of %d)" % [_enc.crew_spawned, _enc.crew_total])
	var gondola := s.part_of(&"gondola", 0)
	_check(gondola.is_alive(), "the grounded gondola can be shot")
	gondola.on_shot(&"kar98k", false, _p().player_id)
	_check(gondola.hp < gondola.max_hp, "rifle damage reaches the grounded gondola")
	gondola.take_hit(gondola.hp, _p().player_id, &"bullet")
	var t: float = 0.0
	while t < 120.0 and _enc.outcome == &"":
		for z: Variant in _enc.crew:
			if is_instance_valid(z) and (z as Zombie).is_active():
				(z as Zombie).take_damage(1.0e9, &"torso", &"kar98k", _p().player_id, &"bullet")
		await _secs(0.5)
		t += 0.5
	_check(_enc.outcome == &"ground", "the crew beaten: the ground outcome (%s, %d killed)" % [_enc.outcome, _enc.crew_killed])
	_check(not bool(GameState.flags.get(&"totenvogel_upgrade", false)), "the ground outcome gives no jet upgrade")


# ---------------------------------------------------------------- 2: the fight

func _fight() -> void:
	_fight_t = 0.0
	var log_t: float = 0.0
	while _fight_t < FIGHT_LIMIT_S and _enc.outcome == &"":
		if not _alive():
			if _sorties > 0 and _state != "landed":
				_crashes += 1
				var why: String = "t=%.0f state %s: %s" % [_fight_t, _state, _last_seen]
				_end_why.append(why)
				print("[tv]   the flight ended: " + why)
			_state = "landed"
			if not await _sortie_start():
				break
			continue
		var w: JetWeapons = _w()
		if _need_rearm(w) and _flying():
			await _rearm()
			continue
		_f.input_override = _fight_step()
		if is_instance_valid(_f) and _f.easy != null:
			if _f.easy.approach and not _approach_was:
				_approach_trips += 1
				print("[tv]   the Easy auto-approach came on during the fight at t=%.0f (agl %.0f, %.0f m from the strip's centre, state %s)" % [_fight_t, _f.agl, Vector2(_f.s.pos.x - (_strip["center"] as Vector3).x, _f.s.pos.z - (_strip["center"] as Vector3).z).length(), _state])
			_approach_was = _f.easy.approach
		_see()
		await _frames(1)
		_fight_t += _dt
		if _fight_t - log_t >= 10.0:
			log_t = _fight_t
			var s: TotenvogelShip = _ship()
			if s != null and is_instance_valid(_f):
				var md: Object = JetMods.find(_f, &"TotenvogelJetMod")
				print("[tv]   t=%5.0f hp %.0f hazard hits %d fuel %.0f | phase %d dead %s | jet %s agl %.0f v %.0f ammo %d irr %d hagel %d bombs %d | state %s tgt %s (%.0f m) passes %d demons %d kills %d" % [_fight_t, _f.health, int(md.get(&"hits_taken")) if md != null else -1, _f.s.fuel, s.phase, str(s.dead), str(_f.s.pos.round()), _f.agl, _f.s.speed, _f.ammo, w.missiles if w != null else -1, w.rockets if w != null else -1, _f.bombs, _state, _tgt.name if is_instance_valid(_tgt) else "-", _f.s.pos.distance_to(_tgt.global_position) if is_instance_valid(_tgt) else 0.0, _passes, _f.demon_list().filter(func(d: Variant) -> bool: return is_instance_valid(d)).size(), _f.demon_kills])
	var s2: TotenvogelShip = _ship()
	print("[tv]   the Easy auto-approach tripped %d times outside a rearm" % _approach_trips)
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
	if _flak_line > 0:
		var by_line: float = 0.0
		var fl: FlakLine = FlakLine.find(get_tree())
		for g: FlakEmplacement in (fl.guns if fl != null else []):
			by_line += g.damage_done
		print("[tv]   with %d flak emplacements crewed the pilot's fight took %.0f s (%.1f min); the emplacements did %.0f of the damage; scaling: %d players for the horde, %d human(s) for the ship's health (a turret %.0f)" % [
			_flak_line, _fight_t, _fight_t / 60.0, by_line, RoundManager.players, s2.humans if s2 != null else -1, R.part_hp(&"flak", s2.humans if s2 != null else 1)])
	else:
		_check(_fight_t >= 300.0 and _fight_t <= 600.0, "one pilot on Easy takes 5 to 10 minutes (%.1f min; the design's 6 to 9)" % (_fight_t / 60.0))
	_check(forced <= 2, "the pilot's guns did it, not the fail-safes (%d parts given out)" % forced)
	_check(_crashes == 0, "the pilot never flew into it (%d crashes)" % _crashes)


## --rearm: a sortie, the jet hurt to the fight's usual 55 %, out to the north-east at 340 m, then home.
func _rearm_only() -> void:
	_enc.ship.set_physics_process(false)
	_fight_t = 0.0
	if not await _sortie_start():
		_check(false, "the rearm test takes off")
		return
	if _rearm_hurt > 0.0:
		_f.hurt(_rearm_hurt, "all")
	var dm: Object = _f.call(&"_dmg")
	print("[tv]   the rearm test's jet: %.0f %% (parts %s)" % [_f.health, str(dm.get(&"pts")) if dm != null else "-"])
	var pilot: JetTestPilot = JetTestPilot.new(_f, false, true)
	var go: Vector3 = Vector3(300.0, 340.0, -300.0)
	var t: float = 0.0
	while t < 60.0 and _flying() and pilot.dist_to(go) > 150.0:
		_f.input_override = pilot.to_point(go, 340.0, 80.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	await _rearm()
	_check(_landings == 1 and _crashes == 0, "the hurt jet (%.0f %%) lands at the end of a sortie" % (_f.health if is_instance_valid(_f) else 0.0))


## The nearest live escort Nachtmahr inside `r` m of the jet (null: none).
func _near_demon(r: float) -> Node3D:
	if not is_instance_valid(_f):
		return null
	var best: Node3D = null
	var bd: float = r
	for d: Variant in _f.demon_list():
		if not is_instance_valid(d) or not (d is Node3D):
			continue
		if d.has_method(&"is_alive") and not d.is_alive():
			continue
		var dd: float = (d as Node3D).global_position.distance_to(_f.s.pos)
		if dd < bd:
			bd = dd
			best = d
	return best


## When the pilot goes home to rearm (a player's plain sense: out of missiles and low on rounds, low on fuel, out
## of bombs on the spine; and before the last gas cell, a fresh load for the gondola's fall).
func _need_rearm(w: JetWeapons) -> bool:
	if _f.s.fuel < 32.0:
		return true
	# (hurt: a player goes home; Easy's approach flies the speed of the wing it has left since T-369, but this
	# pilot's circuit does not get a jet at 50 % down to the base turn's height: the note)
	# (T-369 second round: home at 78 %: the way home takes another 10 or so under the flak, and the auto-land brings a
	# jet at 66 % in (the --rearm check) but not one at 54 %, which sinks short of the threshold)
	var s: TotenvogelShip = _ship()
	var falling: bool = s != null and s.phase == R.FALL
	if _f.health < (45.0 if falling else 85.0):
		return true
	var miss: int = w.missiles if w != null else 0
	# (in the fall, out of Irrlicht with time for the round trip (about 100 s): home for more)
	if falling and miss == 0 and s.phase_t < R.f("fall", "seconds", 120.0) - 100.0:
		return true
	if s == null or s.phase >= R.FALL:
		return false
	var rk: int = w.rockets if w != null else 0
	# (a new player goes home for more Irrlicht as soon as they are gone, in phases 1 to 3: the fall comes while the
	# ship is up there and the jet should meet it loaded; in the fall it stays and uses what it has)
	return miss == 0 or (rk < 6 and _f.ammo < 110)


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
		if p.kind != k or not p.is_alive() or _pending(p):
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


## A part with enough Irrlicht on the way to finish it (for 6 s after the last): not worth another pass yet.
func _pending(p: TotenvogelPart) -> bool:
	var fired: float = float(_missile_at.get(p, -100.0))
	return _fight_t - fired < 6.0 and int(_shots_at.get(p, 0)) >= ceili(p.hp / 1200.0)


## The next part of the phase's kind in front of the nose (within 35 degrees, 150 to 800 m), nearest first.
func _pick_ahead() -> TotenvogelPart:
	var s: TotenvogelShip = _ship()
	var k: StringName = &"gondola" if s.phase >= R.FALL else StringName(str(R.phase_cfg(s.phase).get("end_kind", "flak")))
	var best: TotenvogelPart = null
	var best_d: float = INF
	for p: TotenvogelPart in s.parts:
		if p.kind != k or not p.is_alive() or p == _tgt or _pending(p):
			continue
		var to: Vector3 = p.global_position - _f.s.pos
		var d: float = to.length()
		if d < 150.0 or d > 800.0 or _f.s.fwd().angle_to(to) > deg_to_rad(35.0):
			continue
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
	var el: float = clampf(out.y, -0.3, 0.35)
	if p.kind == &"gas_cell":
		el = 0.45
	elif p.kind == &"gondola":
		el = -0.12 if s.global_position.y - (_f.s.pos.y - _f.agl) > 160.0 else 0.08
	return (flat * cos(asin(el)) + Vector3.UP * el).normalized()


func _setup_point(p: TotenvogelPart) -> Vector3:
	var at: Vector3 = p.global_position + _attack_dir(p) * SETUP_M + _ship().vel * (SETUP_M / 90.0)
	at.y = maxf(at.y, 110.0)
	return at


## What the end-of-flight line says (T-394): the jet's state, which code was steering, and the hull's clearance over
## the last seconds, as it was and as the present course had it 3 s ahead. A course that was read as clear until the
## end is the ship coming to the jet; one read as closing for seconds is the pilot holding it.
func _see() -> void:
	if not is_instance_valid(_f) or not _alive():
		return
	var d: float = _hull_dist() if _ship() != null else -1.0
	if _ship() != null and _fight_t - _seen_t >= 0.5:
		_seen_t = _fight_t
		_seen_d.append(d)
		_seen_a.append(float(_hull_ahead(3.0)[0]))
		if _seen_d.size() > 8:
			_seen_d.remove_at(0)
			_seen_a.remove_at(0)
	var hist: PackedStringArray = []
	for i: int in _seen_d.size():
		hist.append("%.0f/%.0f" % [_seen_d[i], _seen_a[i]])
	_last_seen = "hp %.0f, %.0f m from the hull, agl %.0f, v %.0f, bailed %s; steering: %s; the hull's clearance now/3 s ahead, every 0.5 s: %s" % [_f.health, d, _f.agl, _f.s.speed, str(_f.bailed), _steer, " ".join(hist)]


func _hull_dist() -> float:
	return _hull_dist_at(_f.s.pos)


## The hull's clearance from a world point (the envelope as a capsule, the gondola as a ball).
func _hull_dist_at(at: Vector3) -> float:
	var s: TotenvogelShip = _ship()
	var local: Vector3 = s.global_transform.affine_inverse() * at
	var half: float = R.f("ship", "length_m", 170.0) * 0.5 - R.f("ship", "radius_m", 13.5)
	var on_axis: Vector3 = Vector3(0.0, 0.0, clampf(local.z, -half, half))
	var dz: float = (local - on_axis).length() - R.f("ship", "radius_m", 13.5)
	var gond: Vector3 = Vector3(0.0, R.f("ship", "gondola_y", -16.5), R.f("ship", "gondola_z", -48.0))
	return minf(dz, (local - gond).length() - 14.0)


## A heading turned off its line while a jink is on (the flak leads the line the jet held when it fired).
func _jinked(dir: Vector3) -> Vector3:
	if _jink_t <= 0.0:
		return dir
	return dir.rotated(Vector3.UP, _jink_side * deg_to_rad(28.0) * signf(_jink_t))


## The least clearance from the hull over the next `horizon` seconds on the present course (relative to the ship),
## and the outward way at that moment (world, from the hull's axis): [clearance, outward].
func _hull_ahead(horizon: float) -> Array:
	var s: TotenvogelShip = _ship()
	var rel: Vector3 = _f.s.velocity() - s.vel
	var best: float = INF
	var best_p: Vector3 = _f.s.pos
	var t: float = 0.0
	while t <= horizon:
		var p: Vector3 = _f.s.pos + rel * t
		var d: float = _hull_dist_at(p)
		if d < best:
			best = d
			best_p = p
		t += 0.25
	var local: Vector3 = s.global_transform.affine_inverse() * best_p
	var half: float = R.f("ship", "length_m", 170.0) * 0.5
	var out: Vector3 = s.global_basis * (local - Vector3(0.0, 0.0, clampf(local.z, -half, half)))
	if out.length() < 0.5:
		out = Vector3.UP
	return [best, out.normalized()]


func _fight_step() -> Dictionary:
	var s: TotenvogelShip = _ship()
	var pilot: JetTestPilot = _pl()
	var w: JetWeapons = _w()
	_bomb_cd = maxf(0.0, _bomb_cd - _dt)
	_jink_t = maxf(0.0, _jink_t - _dt)
	if s != null and s.attacks != null:
		var tn: int = int((s.attacks.get(&"tells") as Dictionary).get("flak", 0)) + int((s.attacks.get(&"tells") as Dictionary).get("broadside", 0))
		if tn > _tells_seen:
			_tells_seen = tn
			# a lamp swings onto the jet (or the bell rings for the broadside): turn off the line it is leading
			_jink_t = 2.4
			_jink_side = -_jink_side
	if s == null or s.phase >= R.DOWN:
		_steer = "the ship is down: straight on"
		return pilot.cruise(JetTestPilot.flat(_f.s.fwd()), 200.0, 80.0)
	if _tgt == null or not _tgt.is_alive():
		_tgt = _pick()
		if _state == "attack":
			_state = "extend"
	if _tgt == null:
		_steer = "no target: to the middle of the bounds"
		return pilot.cruise(JetTestPilot.flat(Vector3(BOUNDS_C.x, 0, BOUNDS_C.y) - _f.s.pos), 260.0, 80.0)
	if w != null and w._selected != _tgt:
		w._selected = _tgt
	var hd: float = _hull_dist()
	var tp: Vector3 = _tgt.global_position
	var lead: Vector3 = R.lead_point(_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0), tp, s.vel, 620.0)
	var to_t: Vector3 = lead - _f.s.pos
	var dist: float = to_t.length()
	var extra: Dictionary = {}
	# whatever the state: a course into the hull inside 4 s is broken off now, outward from the hull and up
	var ahead: Array = _hull_ahead(3.0)
	if float(ahead[0]) < 40.0 and _f.phase == JetFlight.Phase.AIR:
		if _state == "attack":
			_passes += 1
		if not _state.begins_with("bomb"):
			_state = "extend"
		var esc: Vector3 = (Vector3(ahead[1]) + Vector3.UP * 0.5).normalized()
		if _f.agl < 90.0:
			esc.y = maxf(esc.y, 0.35)
		_steer = "the hull rule (a course into the hull inside 3 s)"
		return pilot.toward((esc + _f.s.fwd() * 0.3).normalized(), 1.0)
	# an escort Nachtmahr: on the tail (inside 70 m behind) a hard break for 2 s, the way a player shakes one off (the
	# jet out-turns it); in front and close, a burst on the way (the scripted stick cannot dogfight one: chasing them
	# cost whole sorties)
	var dm: Node3D = _near_demon(260.0)
	if dm != null:
		var rel: Vector3 = dm.global_position - _f.s.pos
		var behind: bool = rel.dot(_f.s.fwd()) < 0.0 and rel.length() < 70.0
		if behind and _break_t <= 0.0:
			_break_t = 2.0
			_jink_side = -_jink_side
		if _break_t <= 0.0 and _f.s.fwd().angle_to(rel) < deg_to_rad(30.0):
			var dv: Vector3 = dm.get(&"vel") if dm.get(&"vel") is Vector3 else Vector3.ZERO
			var to_d: Vector3 = R.lead_point(_f.s.pos, dm.global_position, dv, 620.0) - _f.s.pos
			if _f.agl < 90.0:
				to_d.y = maxf(to_d.y, 0.0)
			_steer = "a burst at an escort"
			return pilot.toward(to_d.normalized(), 0.8, {"fire": _f.s.fwd().angle_to(to_d) < deg_to_rad(7.0), "weapon_set": 0})
	_break_t = maxf(0.0, _break_t - _dt)
	if _break_t > 0.0:
		var side_v: Vector3 = _f.s.fwd().cross(Vector3.UP).normalized() * _jink_side
		var brk: Vector3 = (JetTestPilot.flat(_f.s.fwd()) * 0.3 + side_v + Vector3.UP * (0.25 if _f.agl < 200.0 else 0.0)).normalized()
		_steer = "the break from an escort on the tail"
		return pilot.toward(brk, 1.0)
	# (the spine: the scripted stick's bomb runs along the hull never settled on the moving line (they climbed to the
	# ceiling); it strafes the cells from above with the cannon and the Hagel instead, as the HUD's goal also allows,
	# and lets a bomb go whenever the sight shows the impact on the deck during a pass. _bomb_step stays for a later
	# pilot.)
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
			_steer = "setup: to the run's start"
			return _snap(pilot.cruise(_jinked(head), clampf(alt_over, 110.0, 420.0), 78.0), s, w)
		"attack":
			if dist < BREAK_M or hd < HULL_BREAK_M:
				_state = "extend"
				_passes += 1
				_break_up = _f.s.pos.y >= s.global_position.y - 4.0 or _f.agl < 150.0
			var ang: float = _f.s.fwd().angle_to(to_t)
			var r_t: float = float(R.part_cfg(_tgt.kind).get("radius", 4.0))
			var cone: float = maxf(atan((r_t + 6.0) / maxf(1.0, dist)), deg_to_rad(4.0))
			# (a new player holds the trigger while the part is near the pipper: inside 6 degrees and 480 m)
			_firing = dist < minf(FIRE_M, 480.0) and ang < maxf(cone * 1.6, deg_to_rad(6.0))
			extra["fire"] = _firing
			# an Irrlicht on a solid lock (one is a turret, two an engine, four the gondola), then straight on to the next
			# part in front of the nose; with the Irrlicht gone, a Hagel ripple from inside 450 m; the cannon throughout
			# (the lock takes the selected part when it can, else the one nearest the nose: any part of the phase's kind
			# that is locked is worth the Irrlicht)
			var lk: TotenvogelPart = w.lock.target as TotenvogelPart if w != null and w.lock != null and w.lock.locked else null
			if lk != null and lk != _tgt and lk.is_alive() and not _pending(lk) and lk.kind == _tgt.kind:
				_tgt = lk
			if w != null and w.missiles > 0 and lk != null and lk == _tgt and dist > 160.0:
				extra["missile"] = true
				extra["weapon_set"] = 0
				if _fight_t - float(_missile_at.get(_tgt, -100.0)) > 6.0:
					_shots_at[_tgt] = 0
				_missile_at[_tgt] = _fight_t
				_shots_at[_tgt] = int(_shots_at.get(_tgt, 0)) + 1
				var need: int = ceili(_tgt.hp / 1200.0)
				if int(_shots_at.get(_tgt, 0)) >= need:
					var nxt: TotenvogelPart = _pick_ahead()
					if nxt != null:
						_tgt = nxt
			elif w != null and (w.missiles == 0 or not bool(R.part_cfg(_tgt.kind).get("lock", true))) and w.rockets > 0 and dist < 540.0 and dist > 160.0 and ang < maxf(cone, deg_to_rad(8.0)) and _fight_t - float(_missile_at.get(_tgt, -100.0)) > 0.8:
				extra["weapon_set"] = 1
				extra["missile"] = true
				_missile_at[_tgt] = _fight_t
			elif w != null:
				extra["weapon_set"] = 0 if w.missiles > 0 else 1
			if s.phase == R.SPINE and _f.bombs > 0 and w != null and w.sight != null and _bomb_cd <= 0.0:
				w.bomb_point()
				if w.sight.hot:
					extra["bomb"] = true
					_bomb_cd = 0.6
					_bombs_dropped += 1
			if _f.agl < 70.0:
				to_t.y = maxf(to_t.y, 0.0)
			var aim: Vector3 = to_t.normalized()
			if dist > FIRE_M + 60.0 and _jink_t > 0.0:
				aim = _jinked(aim)
			_steer = "the attack run"
			return pilot.toward(aim, 0.6, extra)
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
				var esc: Vector3 = (away + Vector3.UP * (0.45 if _break_up else -0.35)).normalized()
				if _f.agl < 90.0:
					esc.y = maxf(esc.y, 0.3)
				_steer = "the extension's break (inside 160 m: away from the ship's middle and %s)" % ("up" if _break_up else "down")
				return pilot.toward(esc, 0.8)
			var want_alt: float = clampf(s.global_position.y - (_f.s.pos.y - _f.agl) + (40.0 if _break_up else -40.0), 120.0, 480.0)
			_steer = "the extension: away from the ship's middle"
			return _snap(pilot.cruise(_jinked(away), want_alt, 80.0), s, w)


## A new player's trigger finger off the attack run (T-369 second round): whatever part of the phase's kind crosses the
## nose (within 7 degrees, 160 to 520 m) gets the cannon, and a Hagel ripple once the Irrlicht are gone.
func _snap(inp: Dictionary, s: TotenvogelShip, w: JetWeapons) -> Dictionary:
	if s == null or w == null or s.phase >= R.DOWN:
		return inp
	var k: StringName = &"gondola" if s.phase >= R.FALL else StringName(str(R.phase_cfg(s.phase).get("end_kind", "flak")))
	for p: TotenvogelPart in s.parts:
		if p.kind != k or not p.is_alive():
			continue
		var to: Vector3 = R.lead_point(_f.s.pos, p.global_position, s.vel, 620.0) - _f.s.pos
		var d: float = to.length()
		if d < 160.0 or d > 520.0 or _f.s.fwd().angle_to(to) > deg_to_rad(7.0):
			continue
		inp["fire"] = true
		if w.missiles == 0 and w.rockets > 0 and _fight_t - float(_missile_at.get(p, -100.0)) > 0.8:
			inp["weapon_set"] = 1
			inp["missile"] = true
			_missile_at[p] = _fight_t
		break
	return inp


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
	var c: Vector3 = _strip["center"]
	# (T-369's second round: home the way a new player does on Easy: point at the field, line up roughly with the
	# strip's east end and press the auto-land (T-364's L key; inp["autoland_key"] as smoke_autoland does), which flies
	# the approach, the flare and the rollout. Landing west: the east end's approach lies over the open field east of
	# the strip, inside the flight bounds' 800 m ring)
	# (the strip's "dir" points west on Map 0: landing along it comes in over the open field east of the strip)
	var land: Vector3 = east if east.x < 0.0 else -east
	var near: Vector3 = c - land * (float(_strip["length"]) * 0.5)
	var entry: Vector3 = near - land * 800.0
	var mod: JetLandingMod = JetMods.find(_f, &"JetLandingMod") as JetLandingMod
	print("[tv]   rearm at t=%.0f: to the strip (ammo %d, hp %.0f, fuel %.0f, %.0f m up); the entry %s, landing toward %s" % [_fight_t, _f.ammo, _f.health, _f.s.fuel, _f.agl, str((entry - c).round()), str(land.round())])
	var al: Dictionary = (GLData.table("jet_landing").get("autoland", {}) as Dictionary)
	var t: float = 0.0
	var engaged: bool = false
	var reached: bool = false
	while t < 150.0 and _flying() and not engaged:
		# (out over the field beyond the near end, 550 m or more: from there it turns down the line)
		if not reached and (_f.s.pos - near).dot(-land) > 550.0 and pilot.dist_to(entry) < 400.0:
			reached = true
		elif reached and (_f.s.pos - near).dot(-land) < 250.0 and not bool(JetAutoland.cone(_f.s.pos, JetAutoland.flat(_f.s.fwd()), _f.agl, _strip, al).get("ok", false)):
			reached = false   # (past it without the auto-land: round again to the entry)
		# on the line, pointing down it, still 400 m or more out: press L (as a new player who lined up roughly)
		var cs: Dictionary = JetAutoland.cone(_f.s.pos, JetAutoland.flat(_f.s.fwd()), _f.agl, _strip, al)
		if reached and _fight_t - _al_refused_t > 4.0:
			_al_refused_t = _fight_t
			print("[tv]     lining up t=%.0f: heading off %.0f, line off %.0f, cone %s" % [_fight_t, pilot.off_heading(land), pilot.off_line(_strip, land), str(cs)])
		if reached and pilot.off_heading(land) < 50.0 and absf(pilot.off_line(_strip, land)) < 160.0 and bool(cs.get("ok", false)) and _f.agl < 110.0 and float(cs.get("dist", 0.0)) > 350.0:
			_f.input_override = {"autoland_key": true}
			await _frames(2)
			t += _dt * 2.0
			_fight_t += _dt * 2.0
			engaged = mod != null and mod.engaged
			if not engaged:
				if _fight_t - _al_refused_t > 4.0:
					_al_refused_t = _fight_t
					print("[tv]     the auto-land refused at t=%.0f: %s (cone %s)" % [_fight_t, mod.status if mod != null else "no mod", str(cs)])
				_f.input_override = {"autoland_key": false}
				await _frames(1)
				t += _dt
				_fight_t += _dt
				reached = pilot.dist_to(near) > 400.0
				if not reached:
					entry = near - land * 800.0
			continue
		_steer = "home: the base leg" if reached else "home: to the strip's entry"
		_f.input_override = pilot.base(_strip, land, 60.0, 62.0) if reached else pilot.to_point(entry, 90.0, 72.0)
		_see()
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
	print("[tv]   auto-land %s at t=%.0f (%s), %s from the strip's centre, %.0f m up" % ["engaged" if engaged else "NOT engaged", _fight_t, mod.status if mod != null else "no landing mod", str((_f.s.pos - c).round()) if _alive() else "-", _f.agl if _alive() else 0.0])
	t = 0.0
	while t < 90.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
		_f.input_override = {"autoland_key": true}
		_steer = "home: the auto-land"
		_see()
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
	var landed: bool = _alive() and _f.phase == JetFlight.Phase.ROLLOUT
	if not landed:
		var why: String = "t=%.0f on the way home: %s" % [_fight_t, _last_seen]
		_end_why.append(why)
		print("[tv]   the flight ended: " + why)
		print("[tv]   the landing failed: phase %s, %s from the strip's centre, %.0f m/s, %.0f m up, hp %.0f, last touchdown sink %.1f" % [str(_f.phase) if _alive() else "gone", str((_f.s.pos - c).round()) if _alive() else "-", _f.s.speed if _alive() else 0.0, _f.agl if _alive() else 0.0, _f.health if _alive() else 0.0, _f.last_touchdown_sink if _alive() else 0.0])
	t = 0.0
	while t < 30.0 and _alive():
		_f.input_override = {"autoland_key": true} if engaged else pilot.final(_strip, land, 22.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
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


var _trace_t: float = -10.0
var _al_refused_t: float = -10.0


## A line every 2 s of the way home (where it is, how fast, how high, its state).
func _trace(c: Vector3) -> void:
	if _fight_t - _trace_t < 2.0 or not is_instance_valid(_f):
		return
	_trace_t = _fight_t
	print("[tv]     home t=%.0f %s from the centre, agl %.0f, v %.0f, vy %.1f, phase %d, hp %.0f, gear %.1f, flap %.1f, thr %.2f%s" % [_fight_t, str((_f.s.pos - c).round()), _f.agl, _f.s.speed, _f.s.vel.y, int(_f.phase), _f.health, _f.s.gear_pos, _f.s.flap_pos, _f.s.throttle, (" approach %s" % _f.easy.approach) if _f.easy != null else ""])


# ---------------------------------------------------------------- 3: after

func _after() -> void:
	var me: int = _p().player_id
	if _enc.outcome == &"":
		return
	if _enc.outcome == &"ground":
		_check(_enc.award_results.has(me), "the ground outcome still awards the tier (%s)" % str(_enc.award_results.get(me, {})))
	else:
		_after_air(me)
	# the round lets go
	RoundManager.set_hold(&"smoke_tv", false)
	(_map as MapRoot).director.set_physics_process(true)
	(_map as MapRoot).director.kill_all(true)
	RoundManager.to_spawn = 0
	# (crew dropped just before the kill still land and rise for up to half a minute after it: they are put down too)
	var dr: ZombieDirector = (_map as MapRoot).director
	var done: Callable = func() -> bool:
		dr.kill_all(true)
		return RoundManager.state != RoundManager.State.ROUND or RoundManager.current_round > 14
	var over: bool = await _until(done, 60.0)
	_check(over, "the round ends once the dead are down: the match never stalls on the ship (alive %d, to spawn %d, held %s)" % [RoundManager.alive, RoundManager.to_spawn, str(RoundManager.is_held())])


func _after_air(me: int) -> void:
	_check(_enc.award_results.has(me) and not (_enc.award_results[me] as Dictionary).is_empty(), "the pilot gets a perk tier (%s)" % str(_enc.award_results.get(me, {})))
	_check(bool(GameState.flags.get(&"totenvogel_upgrade", false)), "the jet upgrade is earned")
	_check(is_equal_approx(_hub.turnaround_mult, float((R.sec("rewards").get("jet_upgrade", {}) as Dictionary).get("turnaround_mult", 0.5))), "the crew's turnaround is halved for the rest of the match (x%.2f)" % _hub.turnaround_mult)
	if is_instance_valid(_f) and _w() != null:
		_check(_w().capacity() == 6, "the flight in the air takes the two more Irrlicht (%d a load)" % _w().capacity())
	_check(_enc.next_round == 14 + int(R.sec("schedule").get("every_rounds", 12)), "the next visit is %d rounds on (round %d)" % [int(R.sec("schedule").get("every_rounds", 12)), _enc.next_round])


func _finish() -> void:
	print("[tv] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[tv]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
