extends Node
## UPDATE 27 (T-365): the jet's weapons on real Map 0, the flight stepped by the game, the scripted test pilot
## (JetTestPilot) at the stick through JetFlight.input_override.
##
##   1  the Irrlicht: a Nachtmahr ahead, crossing; the pilot holds the nose on it, the lock ring closes, R fires; the
##      missile tracks it and shoots it down (the flight's kill, the pilot's).
##   2  the Hagel: key 1 puts it in hand; a salvo of six at a marked target on the ground: hits on it, blasts there.
##   3  the bomb sight: level at 60 m over a marked spot, the bomb goes when the sight's point is on it; it bursts
##      within a few metres, the reticle was hot, the stick reports HIT.
##   4  the landing, and the next flight carries four Irrlicht and 24 Hagel again.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_weapons.tscn

const TICK: float = 1.0 / 60.0
const SEED: int = 370   # (T-375: the scatter seed, --seed=N overrides)
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _strip: Dictionary = {}
var _ended: Array = []
var _f: JetFlight
var _y: float = 0.0
var _dt: float = TICK
var _killed_by: Array = []
var _booms: Array = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_jet_weapons_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[jw] %-80s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_killed(_e: Variant, _l: StringName, w: StringName, by: int) -> void:
	_killed_by.append([w, by])


func _on_boom(pos: Vector3, _r: float) -> void:
	_booms.append(pos)


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _flying() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


func _w() -> JetWeapons:
	return JetMods.find(_f, &"JetWeapons") as JetWeapons if _alive() else null


func _place_jet(pos: Vector3, fwd: Vector3, speed: float, throttle: float = 0.6) -> void:
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = pos
	_f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, speed, _f.fm)
	_f.s.throttle = throttle
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * throttle
	_f.s.eng_n = [n, n]
	_f.aim_dir = fwd.normalized()


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f != null:
		_f.ended.connect(func(l: bool) -> void: _ended.append(l))
		_f.demons_enabled = false
		_f.assist = true
		_f.s.assist = true
	return _f != null


func _marker(at: Vector3, hp: float) -> Node3D:
	var d: Node3D = (load(DUMMY) as GDScript).new() as Node3D
	d.name = "SmokeMark"
	d.set("hp", hp)
	d.set("air", false)
	d.set("lockable", false)
	d.set("radius", 3.0)
	_map.add_child(d)
	d.global_position = at
	return d


func _ground(x: float, z: float) -> float:
	return JetHub.terrain_height(get_tree(), x, z)


func _run() -> void:
	seed(370)   # T-370: seeded (the salvo check failed once in three runs on scatter)
	# T-375: the scatter has its own source now (JetWeapons.rng): seeded here from --seed=N (default SEED)
	var seed_n: int = SEED
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.get_slice("=", 1))
	JetWeapons.seed_next = seed_n
	print("[jw]   the weapons' scatter seed: %d" % seed_n)
	Campaign.reset()
	var boss_test := OS.get_cmdline_user_args().has("--airship")
	if boss_test:
		GameState.bot_count = 0
		GLSettings.values["homage_bosses"] = true
		GLSettings.values["egg_mode"] = "off"
		GLSettings.values["squad_intro"] = false
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "assisted"
	GLBus.enemy_killed.connect(_on_killed)
	GLBus.explosion.connect(_on_boom)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_check(_hub != null and _af != null, "Map 0 has its JetHub and the Ho 229")
	if _hub == null or _af == null:
		_finish()
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	_strip = _af.runway()
	_y = (_strip["center"] as Vector3).y
	_check(await _board(), "the airframe's Use seats the pilot")
	if _f == null:
		_finish()
		return
	var w: JetWeapons = _w()
	_check(w != null and w.missiles == 4 and w.rockets == 24, "the weapons module is aboard: 4 Irrlicht, 24 Hagel (%s)" % (str(w.readout()) if w != null else "none"))
	_check(w != null and _f.hud != null and is_instance_valid(w.hud_node) and bool(_f.hud.get(&"targets_drawn_elsewhere")), "the target HUD is up, JetHud leaves the marks to it")
	if w == null:
		_finish()
		return
	if boss_test:
		await _airship(w)
		_finish()
		return
	await _missile()
	if _flying():
		await _salvo()
	if _flying():
		await _bomb()
	if _alive():
		await _land_and_rearm()
	_finish()


# ---------------------------------------------------------------- 1: the Irrlicht

## -- --airship: a boarded solo pilot, a moving ship, the hut and three bought guns.
func _airship(w: JetWeapons) -> void:
	var enc := TotenvogelEncounter.dev_start(get_tree())
	await _frames(3)
	if enc == null or not is_instance_valid(enc.ship) or enc.stations.is_empty():
		_check(false, "the encounter spawns the airship and stations")
		return
	var ship := enc.ship
	var gun := enc.stations[0] as TotenvogelStation
	var line := FlakLine.find(get_tree())
	ship.d = TotenvogelRules.arrive_len() + 24.0
	ship.heading = TotenvogelRules.path_point(ship.d)[1]
	ship._place(0.0)
	await _frames(4)
	var pilot := JetTestPilot.new(_f, false)
	var dir := -ship.global_basis.x
	var aim := ship.global_position + ship.vel * 1.4
	_place_jet(aim - dir * 245.0, dir, 82.0)
	_f.input_override = pilot.toward(dir, 0.6)
	await _frames(2)
	var before := ship.hp_fraction()
	_check(not w.lock.locked and w.fire_missile(), "dumb-fire at the broadside")
	for i in 140:
		if w.proj.bursts > 0 or not _flying():
			break
		await _frames(1)
	_check(_flying() and float(ship.hits_by_kind.get(&"missile", 0)) > 0 and ship.hp_fraction() < before,
		"airship hull hit lowers the escort bar %.4f to %.4f before any gun fires" % [before, ship.hp_fraction()])
	if not _flying():
		return
	var part := ship.part_of(&"flak", 5)
	if part == null:
		_check(false, "live aim point")
		return
	# Climb clear of the GCAS pull-up from the low broadside pass before
	# turning in. A pass 36 m over the centreline holds it in the lock cone.
	_place_jet(Vector3(0, 460, 150), Vector3.FORWARD, 84.0)
	_f.input_override = {"throttle_set": 0.6}
	await _frames(90)
	if not _flying():
		_check(false, "pilot still flying after the first pass")
		return
	# Select a point whose own ship lies between it and the pilot.
	dir = ship.global_basis.z
	_place_jet(ship.global_position - dir * 475.0 + Vector3.UP * 36.0, dir, 78.0)
	w._selected = part
	w.lock.reset()
	_check(w._sight_fn().call(_f.s.pos, part.global_position), "lock ray to stern sees its own hull")
	var fired := false
	before = ship.hp_fraction()
	for i in 285:
		if not _flying() or w.proj.bursts >= 2:
			break
		if w.lock.locked and not fired and w.lock.target == part:
			fired = w.fire_missile()
		await _frames(1)
	_check(fired and w.proj.guided_hits == 1 and part.damagers.has(_p.player_id) and ship.hp_fraction() < before, "stern lock, one guided hit and pilot credit (fired %s, guided %s, damage %s)" % [fired, w.proj.guided_hits, part.damagers])
	if not _flying():
		return
	_check(line != null and FlakLine.dev_buy(get_tree()) == 3, "three crewed emplacements")
	if line == null:
		return
	_place_jet(Vector3(0, 440, 390), Vector3.FORWARD, 74.0)
	_f.input_override = pilot.toward(Vector3.FORWARD, 0.6)
	await _frames(490)
	_check(_flying() and _p.carry == _f and gun.operator_id == 0 and gun.shell_hits > 0, "pilot airborne, unmanned hut %d shots / %d hits" % [gun.shots, gun.shell_hits])
	for g in line.guns:
		_check(g.shots > 0 and g.damage_done > 0.0, "%s during flight: %d shots, %d hits, %.1f damage" % [g.spot_id, g.shots, g.shell_hits, g.damage_done])


func _missile() -> void:
	var w: JetWeapons = _w()
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	pilot.lead_deg = 60.0
	_place_jet(Vector3(0, 260, 200), Vector3(0, 0, -1), 85.0, 0.7)
	await _frames(2)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + Vector3(-30, 10, -480))
	d.manual = true
	d.vel = Vector3(40, 0, 0)
	_killed_by.clear()
	var t: float = 0.0
	var fired_at: float = -1.0
	var lock_seen: float = 0.0
	var ring_seen: bool = false
	while t < 14.0 and _flying() and is_instance_valid(d) and d.is_alive():
		var to_d: Vector3 = d.global_position - _f.s.pos
		var extra: Dictionary = {}
		if w.lock.target == d and not w.lock.locked:
			ring_seen = ring_seen or w.lock.progress > 0.2
		if w.lock.locked and fired_at < 0.0:
			lock_seen = t
			extra["missile"] = true
			fired_at = t
		_f.input_override = pilot.toward(to_d if fired_at < 0.0 else JetTestPilot.flat(_f.s.fwd()), 0.7, extra)
		await _frames(1)
		if is_instance_valid(d):
			d.global_position += d.vel * _dt
		t += _dt
	_check(ring_seen, "the lock ring closes on the demon")
	_check(fired_at >= 0.0, "it locks (after %.2f s) and fires" % lock_seen)
	_check(w.guided_launches == 1 and w.missiles == 3, "one guided Irrlicht gone, three left (%d)" % w.missiles)
	_check(not is_instance_valid(d) or not d.is_alive(), "the missile shoots the Nachtmahr down (%.1f s after launch)" % (t - fired_at))
	_check(_f.demon_kills >= 1 and is_instance_valid(d) and d.last_hit_by == _p.player_id, "the kill is the flight's and the pilot's (%d)" % _f.demon_kills)
	print("[jw]   missile: launched %d, bursts %d, guided hits %d, trail puffs %d" % [w.proj.launched, w.proj.bursts, w.proj.guided_hits, w.proj.puffs_laid])


# ---------------------------------------------------------------- 2: the Hagel

func _salvo() -> void:
	var w: JetWeapons = _w()
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	pilot.lead_deg = 60.0
	var spot: Vector3 = Vector3(28.9, 0.0, 42.1)
	spot.y = _ground(spot.x, spot.z)
	var mark: Node3D = _marker(spot + Vector3.UP, 99999.0)
	mark.set("radius", 6.0)
	_place_jet(spot + Vector3(0, 160, 520), (spot - (spot + Vector3(0, 160, 520))).normalized(), 75.0, 0.3)
	_f.input_override = {"weapon_set": 1}
	await _frames(2)
	_check(w.mode == JetWeapons.Mode.ROCKET, "key 1 puts the Hagel in hand")
	_booms.clear()
	var t: float = 0.0
	var fired: bool = false
	var press_d: float = 0.0
	var corr: Vector3 = Vector3.ZERO
	var pip_seen: bool = false
	var press_off: float = -1.0
	while t < 10.0 and _flying():
		# the rocket pip on the mark: aim where the pip says the rockets fall short (the HUD's own cue)
		var dist: float = (spot - _f.s.pos).length()
		var pip: Vector3 = w.rocket_impact
		var aim: Vector3 = spot - _f.s.pos
		if pip.is_finite():
			corr += (spot - pip) * 0.08
		aim = spot + corr - _f.s.pos
		var extra: Dictionary = {"airbrake_set": _f.s.speed > 80.0}
		var pip_off: float = Vector2(pip.x - spot.x, pip.z - spot.z).length() if pip.is_finite() else INF
		if not fired and dist < 450.0 and pip_off < 4.0:
			extra["missile"] = true
			fired = true
			press_d = dist
			press_off = pip_off
		_f.input_override = pilot.toward(aim if (not fired or w._salvo_left > 0) else JetTestPilot.flat(_f.s.fwd()) + Vector3.UP * 0.4, 0.3 if not fired else 0.8, extra)
		pip_seen = pip_seen or pip.is_finite()
		await _frames(1)
		t += _dt
		if fired and w.proj.live_kind(JetMissiles.ROCKET) == 0 and w._salvo_left == 0:
			break
	var hits: Array = mark.get("hits")
	print("[jw]   salvo: pressed at %.0f m, the pip %.1f m off; bursts at %s from the mark" % [press_d, press_off, str(_booms.map(func(b: Vector3) -> String: return "(%.1f, %.1f)" % [b.x - spot.x, b.z - spot.z]))])
	var near: int = 0
	for b: Vector3 in _booms:
		if Vector2(b.x - spot.x, b.z - spot.z).length() < 25.0:
			near += 1
	_check(pip_seen, "the rocket pip shows where the salvo falls")
	_check(fired, "a press at %.0f m with the pip on the mark" % press_d)
	_check(w.fired_rockets == 6 and w.rockets == 18, "six rockets a press, 18 left (%d)" % w.rockets)
	_check(hits.size() >= 3, "the salvo hits the marked target (%d of 6)" % hits.size())
	_check(near >= 3, "blasts at the mark through Explosion.detonate (%d)" % near)
	mark.queue_free()
	_f.input_override = {"weapon_set": 0}
	await _frames(2)


# ---------------------------------------------------------------- 3: the bomb sight

func _bomb() -> void:
	var w: JetWeapons = _w()
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	var spot: Vector3 = Vector3(28.9, 0.0, 42.1)
	spot.y = _ground(spot.x, spot.z)
	var mark: Node3D = _marker(spot + Vector3.UP * 0.8, 10.0)
	var alt: float = 60.0
	_place_jet(spot + Vector3(0, alt, 330.0), Vector3(0, 0, -1), 70.0, 0.45)
	await _frames(2)
	_booms.clear()
	var dropped: bool = false
	var hot_at_drop: bool = false
	var bp: Vector3 = Vector3.INF
	var t: float = 0.0
	while t < 14.0 and _flying():
		var inp: Dictionary = pilot.cruise(Vector3(0, 0, -1), alt, 70.0)
		var sp: Vector3 = _f.bomb_point()
		if not dropped and sp.is_finite() and Vector2(sp.x - spot.x, sp.z - spot.z).length() < 2.0:
			inp["bomb"] = true
			dropped = true
			hot_at_drop = w.sight.hot
		_f.input_override = inp
		await _frames(1)
		t += _dt
		if dropped and not _booms.is_empty():
			bp = _booms[0]
			break
	var off: float = Vector2(bp.x - spot.x, bp.z - spot.z).length() if bp.is_finite() else -1.0
	_check(dropped and hot_at_drop, "the reticle is hot over the mark and the bomb goes")
	_check(bp.is_finite() and off < 4.0, "the bomb bursts on the marked spot (%.1f m off)" % off)
	t = 0.0
	while t < 5.0 and _flying() and w.sight.sticks.is_empty():
		_f.input_override = pilot.cruise(Vector3(0, 0, -1), alt + 40.0, 70.0)
		await _frames(1)
		t += _dt
	_check(not w.sight.sticks.is_empty() and w.sight.result_good, "the stick reports a hit (%s)" % w.sight.result_text)
	if is_instance_valid(mark):
		mark.queue_free()


# ---------------------------------------------------------------- 4: land, rearm

func _land_and_rearm() -> void:
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	pilot.lead_deg = 14.0
	var c: Vector3 = _strip["center"]
	# (T-364: the long strip: land on the far end's threshold, in the direction opposite the take-off, from 420 m out)
	var take: Vector3 = JetTestPilot.flat(_strip["dir"])
	var west: Vector3 = -take
	var near: Vector3 = c + take * (float(_strip["length"]) * 0.5)
	_place_jet(Vector3(near.x + take.x * 420.0, _y + 60.0, c.z), west, 50.0, 0.35)
	_f.health = 100.0
	_ended.clear()
	var t: float = 0.0
	# (T-375: the approach starts past the flak's warn ring: a jet coming in to land draws no fire)
	var flak: Object = JetMods.find(_f, &"JetFlakMod")
	var flak0: int = int(flak.get(&"bursts")) if flak != null else 0
	var flak_n: int = 0
	var r_max: float = 0.0
	while t < 120.0 and _alive():
		_f.input_override = pilot.final(_strip, west)
		if flak != null and is_instance_valid(flak):
			flak_n = int(flak.get(&"bursts")) - flak0
			r_max = maxf(r_max, float(flak.get(&"radius")))
		await _frames(1)
		t += _dt
	_check(flak == null or flak_n == 0, "no flak on the approach (%d bursts; from %.0f m out, the warn ring at %.0f m)" % [flak_n, r_max, float(GLData.table("jet")["bounds"]["warn_m"])])
	_check(not _ended.is_empty() and bool(_ended[-1]), "it lands (%.0f s)" % t)
	if _ended.is_empty() or not bool(_ended[-1]):
		return
	_check(await _board(), "boarding again after the crew's turnaround")
	var w: JetWeapons = _w()
	_check(w != null and w.missiles == 4 and w.rockets == 24, "the next flight is rearmed: 4 Irrlicht, 24 Hagel (%s)" % (str([w.missiles, w.rockets]) if w != null else "none"))


func _finish() -> void:
	print("[jw] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[jw]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
