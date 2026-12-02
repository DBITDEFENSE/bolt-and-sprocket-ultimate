extends Node
## UPDATE 27 (T-368): the demon probe. A scripted pilot (JetTestPilot, mouse-aim, the nose cannon only) hunts the
## Nachtmahre on Map 0 for a fixed time over several seeds and levels, and prints how easy they are to hit:
##   hit rate (rounds that hit a demon / rounds fired), time to kill (spawn to death, and the engagement: from the
##   first round fired at it), kills a minute, airframe points lost, the most demons alive at once.
## The pilot is a "skilled" one (aim follows at once, fires inside 2.5 degrees of the lead) or a "novice" (aim lags
## 0.7 s behind where it should be, wanders 3 degrees, fires inside 6 degrees after a 0.3 s reaction): the owner's
## new player. The same tool gives BEFORE (the base commit) and AFTER; the lead's flight soak may reuse it.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/demon_probe.tscn -- \
##       --seeds=3 --secs=150 --levels=easy,assisted,direct --pilots=skilled,novice --scale=8
## One `[probe]` line per run, then a table, then RESULT (always PASS: it measures, it does not judge).

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0

var seeds: int = 3
var secs: float = 150.0
var levels: PackedStringArray = ["easy", "assisted", "direct"]
var pilots: PackedStringArray = ["skilled", "novice"]
var scale: float = 8.0
var out_path: String = ""
var verbose: bool = false

var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _f: JetFlight
var _rows: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--levels="):
			levels = a.get_slice("=", 1).split(",")
		elif a.begins_with("--pilots="):
			pilots = a.get_slice("=", 1).split(",")
		elif a.begins_with("--scale="):
			scale = float(a.get_slice("=", 1))
		elif a == "--verbose":
			verbose = true
		elif a.begins_with("--out="):
			out_path = a.get_slice("=", 1)
	ProfileSave.path = "user://_qa_demon_probe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	if not await _load_map():
		print("[probe] RESULT FAIL (no map, airframe or seat)")
		get_tree().quit(1)
		return
	Engine.max_physics_steps_per_frame = 64
	for lv: String in levels:
		for pl: String in pilots:
			for sd: int in seeds:
				await _one(lv, pl, sd + 1)
	_report()
	get_tree().quit(0)


## A fresh Map 0 with the pilot in the Ho 229 (also after a flight that ended: the jet is gone with it).
func _load_map() -> bool:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()
		await _frames(3)
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if _af == null:
		return false
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	return await _board()


func _board() -> bool:
	var hub: JetHub = JetHub.find(get_tree())
	hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	return _f != null


func _place_jet(pos: Vector3, fwd: Vector3, speed: float, throttle: float) -> void:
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


func _one(level: String, pilot_kind: String, seed_n: int) -> void:
	seed(seed_n * 7919 + 13)
	if not is_instance_valid(_f) or _f.phase == JetFlight.Phase.DONE:
		if not await _load_map():
			print("[probe] could not reload the map")
			return
	GLSettings.values["jet_assist_level"] = level
	_f._clear_demons()
	_f.waves = 0
	_f.demon_kills = 0
	_f._wave_t = 0.0
	_f._wave_live = false
	_f.health = float((GLData.table("jet").get("health", {}) as Dictionary).get("max", 100.0))
	_f.demons_enabled = true
	JetAssist.apply(_f, StringName(level))   # (T-363: the level the setting would have given at boarding)
	var novice: bool = pilot_kind == "novice"
	var jp: JetTestPilot = JetTestPilot.new(_f, level == "direct")
	jp.easy = level == "easy"
	jp.lead_deg = 60.0
	_place_jet(Vector3(0, 300, 200), Vector3(0, 0, -1), 85.0, 0.7)
	_f.airborne_t = 0.0
	await _frames(2)
	var cc: Dictionary = GLData.table("jet").get("cannon", {})
	var g: float = 9.8
	var t: float = 0.0
	var dmg: float = 0.0
	var hp_prev: float = _f.health
	var spawn_t: Dictionary = {}       # demon id -> time first seen
	var eng_t: Dictionary = {}         # demon id -> time the first round went at it
	var ttk: Array = []
	var eng: Array = []
	var kills_prev: int = 0
	var max_alive: int = 0
	var aim_f: Vector3 = Vector3(0, 0, -1)
	var wander: Vector3 = Vector3.ZERO
	var on_t: float = 0.0
	var fire_hold: float = 0.0
	var guns: JetGunnery = _f.guns()
	var fired0: int = guns.fired
	var hits0: int = guns.hits_demon
	var tracked: Dictionary = {}       # demon id -> Nachtmahr, to see which died
	var last_kills: int = 0
	var last_waves: int = 0
	var last_fired: int = 0
	var last_hits: int = 0
	Engine.time_scale = scale
	while t < secs and _f.phase == JetFlight.Phase.AIR and is_instance_valid(_f):
		var tl: Array = JetTargets.all(get_tree()).filter(func(n: Node) -> bool: return n is Nachtmahr)
		max_alive = maxi(max_alive, tl.size())
		for n: Node in tl:
			var id: int = n.get_instance_id()
			if not spawn_t.has(id):
				spawn_t[id] = t
				tracked[id] = n
		var best: Node3D = null
		var bd: float = INF
		var bs: float = INF
		for n: Node in tl:
			var dv: Vector3 = (n as Node3D).global_position - _f.s.pos
			var d: float = dv.length()
			var score: float = d * (1.0 + 3.0 * (-_f.s.basis.z).angle_to(dv) / PI)   # (a pilot takes what is ahead before what is behind)
			if score < bs:
				bs = score
				bd = d
				best = n as Node3D
		var extra: Dictionary = {}
		var aim: Vector3
		if best != null:
			var info: Dictionary = JetTargets.info(best)
			var gun: Vector3 = _f.xf_now() * JetGunnery.gun_centre(cc)
			var lp: Array = JetGunnery.lead_point(gun, _f.s.vel, info["pos"], info["vel"], cc, g)
			var want: Vector3 = ((lp[0] as Vector3) - _f.s.pos).normalized()
			if novice:
				# lags behind the target (a time constant), wanders a few degrees
				var k: float = 1.0 - exp(-TICK / 0.7)
				aim_f = aim_f.slerp(want, k).normalized()
				wander += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * deg_to_rad(1.2) * TICK * 6.0
				wander = wander.limit_length(deg_to_rad(3.0))
				aim = (aim_f + wander).normalized()
			else:
				aim = want
			var nose: Vector3 = -_f.s.basis.z
			var off: float = rad_to_deg(nose.angle_to(want))
			var cone: float = 8.0 if novice else 4.0
			if off < cone and bd < float(cc.get("range_m", 600.0)) * 0.9:
				on_t += TICK
			else:
				on_t = 0.0
			var react: float = 0.3 if novice else 0.0
			if on_t > react or (fire_hold > 0.0 and off < cone * 1.6):
				extra["fire"] = true
				fire_hold = 0.25
				if not eng_t.has(best.get_instance_id()):
					eng_t[best.get_instance_id()] = t
			fire_hold = maxf(0.0, fire_hold - TICK)
		else:
			aim_f = -_f.s.basis.z
			var home: Vector3 = Vector3(0, 0, 0) - _f.s.pos
			home.y = 0.0
			aim = (-_f.s.basis.z) if home.length() < 1100.0 else home.normalized()
		# never into the ground
		var agl: float = _f.s.pos.y - JetHub.terrain_height(get_tree(), _f.s.pos.x, _f.s.pos.z)
		var up_cap: float = 0.3 if _f.s.speed > 85.0 else (0.08 if _f.s.speed > 72.0 else -0.15)
		if agl > 600.0:
			up_cap = minf(up_cap, 0.0)
		aim = Vector3(aim.x, minf(aim.y, up_cap), aim.z).normalized()
		if agl < 200.0 and aim.y < 0.15:
			aim = Vector3(aim.x, 0.25, aim.z).normalized()
		if verbose and int(t / TICK) % 300 == 0:
			print("[probe]   t=%.0f spd %.0f agl %.0f nearest %.0f m %s" % [t, _f.s.speed, agl, bd if best != null else -1.0, str((best as Nachtmahr).state) if best != null else "-"])
		last_kills = _f.demon_kills
		last_waves = _f.waves
		last_fired = guns.fired - fired0
		last_hits = guns.hits_demon - hits0
		_f.ammo = 360
		_f.input_override = jp.toward(aim, 0.95 if _f.s.speed < 100.0 else 0.7, extra)
		await _frames(1)
		if not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
			break
		var hp: float = _f.health
		if hp < hp_prev:
			dmg += hp_prev - hp
		if hp < 40.0:
			_f.health = float((GLData.table("jet").get("health", {}) as Dictionary).get("max", 100.0))
			hp = _f.health
		hp_prev = hp
		# kills: demons that were tracked and are gone / falling
		for id: int in tracked.keys():
			var n: Variant = tracked[id]
			if not is_instance_valid(n) or not (n as Nachtmahr).is_alive():
				var st: float = float(spawn_t[id])
				ttk.append(t - st)
				if eng_t.has(id):
					eng.append(t - float(eng_t[id]))
				tracked.erase(id)
		t += TICK * (1.0)   # (one physics frame = one 1/60 s tick of game time)
	Engine.time_scale = 1.0
	var flying: bool = is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR
	if is_instance_valid(_f):
		_f.input_override = null
	print("[probe]   ended at t=%.1f flying %s" % [t, str(flying)])
	var fired: int = last_fired
	var hits: int = last_hits
	var kills: int = last_kills
	var row: Dictionary = {"level": level, "pilot": pilot_kind, "seed": seed_n, "fired": fired, "hits": hits,
		"hit_rate": float(hits) / maxf(1.0, float(fired)), "kills": kills, "ttk": ttk, "eng": eng,
		"kpm": float(kills) / (t / 60.0), "damage": dmg, "max_alive": max_alive, "claws": 0, "secs": t,
		"waves": last_waves, "ended": not flying}
	_rows.append(row)
	print("[probe] %-8s %-7s seed %d: fired %4d hits %3d (%.1f%%) kills %2d (%.2f/min) ttk %s eng %s dmg %.0f maxalive %d waves %d" % [
		level, pilot_kind, seed_n, fired, hits, 100.0 * row["hit_rate"], kills, row["kpm"], _fmt_mean(ttk), _fmt_mean(eng),
		dmg, max_alive, last_waves])
	if is_instance_valid(_f):
		_f._clear_demons()
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.queue_free()
	await _frames(2)


static func _mean(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var s: float = 0.0
	for v: Variant in a:
		s += float(v)
	return s / float(a.size())


static func _fmt_mean(a: Array) -> String:
	return "%.1fs(n=%d)" % [_mean(a), a.size()] if not a.is_empty() else "-"


func _report() -> void:
	var lines: PackedStringArray = []
	lines.append("| level | pilot | hit rate | time to kill (spawn to death) | engagement | kills/min | damage taken | most alive |")
	lines.append("|---|---|---|---|---|---|---|---|")
	for lv: String in levels:
		for pl: String in pilots:
			var fired: int = 0
			var hits: int = 0
			var ttk: Array = []
			var eng: Array = []
			var kpm: float = 0.0
			var dmg: float = 0.0
			var ma: int = 0
			var n: int = 0
			for r: Dictionary in _rows:
				if r["level"] == lv and r["pilot"] == pl:
					fired += int(r["fired"])
					hits += int(r["hits"])
					ttk.append_array(r["ttk"])
					eng.append_array(r["eng"])
					kpm += float(r["kpm"])
					dmg += float(r["damage"])
					ma = maxi(ma, int(r["max_alive"]))
					n += 1
			if n == 0:
				continue
			lines.append("| %s | %s | %.1f%% (%d/%d) | %s | %s | %.2f | %.0f per run | %d |" % [lv, pl, 100.0 * float(hits) / maxf(1.0, float(fired)), hits, fired,
				_fmt_mean(ttk), _fmt_mean(eng), kpm / float(n), dmg / float(n), ma])
	for l: String in lines:
		print("[probe] " + l)
	if out_path != "":
		var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	print("[probe] RESULT PASS (measured, not judged)")
