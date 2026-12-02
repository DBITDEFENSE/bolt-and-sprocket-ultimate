extends Node
## UPDATE 27 (T-368): the demon probe. A scripted pilot (JetTestPilot, mouse-aim, the nose cannon only) hunts the
## Nachtmahre on Map 0 for a fixed time over several seeds and levels, and prints how easy they are to hit:
##   hit rate (rounds that hit a demon / rounds fired), time to kill (spawn to death, and the engagement: from the
##   first round fired at it), kills a minute, airframe points lost, the most demons alive at once.
## T-368b (the lead's brief): the pilot is fair. It flies the level's own way (JetTestPilot; Easy mode on Easy), takes
## the demon nearest its nose that is ahead of it (else the nearest, and turns for it), points at the gunsight's lead
## marker for it (JetGunnery.leads(): the marker the HUD shows a player; the demon itself outside the lead cone), and
## fires while the nose is inside fire_deg of that marker and the demon inside the cannon's reach. The "novice" lags
## 0.35 s behind (a time constant) and wanders 1.5 degrees; the "skilled" one 0.1 s and 0.5 degrees. It never asks
## more of the jet than the level allows (the instructor's own limits fly it). --weapon=irrlicht: no cannon; one
## Irrlicht on each solid lock, one missile per demon.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/demon_probe.tscn -- \
##       --seeds=3 --secs=150 --levels=easy,assisted,direct --pilots=skilled,novice --scale=8 [--weapon=irrlicht]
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
var weapon: String = "cannon"
const PILOTS: Dictionary = {
	"novice": {"lag_s": 0.35, "wander_deg": 1.5, "fire_deg": 3.0},
	"skilled": {"lag_s": 0.1, "wander_deg": 0.5, "fire_deg": 3.0},
}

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
		elif a.begins_with("--weapon="):
			weapon = a.get_slice("=", 1)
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
	var pk: Dictionary = PILOTS.get(pilot_kind, PILOTS["novice"])
	var jp: JetTestPilot = JetTestPilot.new(_f, level == "direct", level == "easy")
	jp.lead_deg = 60.0
	_place_jet(Vector3(0, 300, 200), Vector3(0, 0, -1), 85.0, 0.7)
	_f.airborne_t = 0.0
	await _frames(2)
	var cc: Dictionary = GLData.table("jet").get("cannon", {})
	var t: float = 0.0
	var dmg: float = 0.0
	var hp_prev: float = _f.health
	var spawn_t: Dictionary = {}       # demon id -> time first seen
	var eng_t: Dictionary = {}         # demon id -> time the first round went at it
	var ttk: Array = []
	var eng: Array = []
	var max_alive: int = 0
	var aim_f: Vector3 = Vector3(0, 0, -1)
	var wander: Vector3 = Vector3.ZERO
	var guns: JetGunnery = _f.guns()
	var fired0: int = guns.fired
	var hits0: int = guns.hits_demon
	var tracked: Dictionary = {}       # demon id -> Nachtmahr, to see which died
	var missiled: Dictionary = {}      # demon id -> true: an Irrlicht went at it
	var missiles_fired: int = 0
	var last_kills: int = 0
	var last_waves: int = 0
	var last_fired: int = 0
	var last_hits: int = 0
	var passes: Dictionary = {}        # demon id -> passes flown (most seen)
	var tail_s: float = 0.0            # seconds with a demon on the tail
	var cone_s: float = 0.0            # seconds with the nose inside fire_deg of a demon's lead marker
	var home_s: float = 0.0            # seconds the Easy assist was turning the jet home (the bounds)
	var form_s: float = 0.0            # seconds its target was in FORM ahead of it
	var ws: Node = JetMods.find(_f, &"JetWeapons")
	Engine.time_scale = scale
	while t < secs and _f.phase == JetFlight.Phase.AIR and is_instance_valid(_f):
		var tl: Array = JetTargets.all(get_tree()).filter(func(n: Node) -> bool: return n is Nachtmahr)
		max_alive = maxi(max_alive, tl.size())
		var on_tail: bool = false
		for n: Node in tl:
			var id: int = n.get_instance_id()
			if not spawn_t.has(id):
				spawn_t[id] = t
				tracked[id] = n
			passes[id] = maxi(int(passes.get(id, 0)), int(n.get(&"passes")) if n.get(&"passes") != null else 0)
			on_tail = on_tail or (Nachtmahr.St.has("TAIL") and (n as Nachtmahr).state == int(Nachtmahr.St.get("TAIL")))   # (dynamic: the same probe measures the T-368 code)
		if on_tail:
			tail_s += TICK
		if _f.easy != null and _f.easy.home:
			home_s += TICK
		# the demon nearest the nose that is ahead; else the nearest
		var nose: Vector3 = -_f.s.basis.z
		var best: Node3D = null
		var best_ang: float = INF
		var near: Node3D = null
		var near_d: float = INF
		for n: Node in tl:
			if not (n as Nachtmahr).is_alive():
				continue
			var dv: Vector3 = (n as Node3D).global_position - _f.s.pos
			var ang: float = rad_to_deg(nose.angle_to(dv))
			if ang < 90.0 and ang < best_ang:
				best_ang = ang
				best = n as Node3D
			if dv.length() < near_d:
				near_d = dv.length()
				near = n as Node3D
		var tgt: Node3D = best if best != null else near
		var extra: Dictionary = {}
		var aim: Vector3
		var dbg: String = ""
		if tgt != null:
			# the gunsight's lead marker for it (what the HUD shows), else the demon itself
			var want_p: Vector3 = tgt.global_position
			for l: Dictionary in guns.leads(_f.xf_now(), _f.s.velocity()):
				if l["target"] == tgt:
					want_p = l["aim"]
			var want: Vector3 = (want_p - _f.s.pos).normalized()
			aim_f = aim_f.slerp(want, 1.0 - exp(-TICK / float(pk["lag_s"]))).normalized()
			var wd: float = deg_to_rad(float(pk["wander_deg"]))
			wander += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * wd * TICK * 4.0
			wander = wander.limit_length(wd)
			aim = (aim_f + wander).normalized()
			var off: float = rad_to_deg(nose.angle_to(want))
			var dist: float = tgt.global_position.distance_to(_f.s.pos)
			if off < float(pk["fire_deg"]):
				cone_s += TICK
			if (tgt as Nachtmahr).state == 0 and best != null:
				form_s += TICK
			dbg = "off %.1f aimoff %.1f rel %.0f pos %s home %s g %.1f" % [off, rad_to_deg(nose.angle_to(aim)), ((tgt as Nachtmahr).vel - _f.s.velocity()).length(), str(Vector2i(int(_f.s.pos.x), int(_f.s.pos.z))), str(_f.easy.home if _f.easy != null else false), _f.s.g_load]
			if weapon == "irrlicht":
				if ws != null:
					ws.set(&"missiles", maxi(int(ws.get(&"missiles")), 4))
					var lk: Object = ws.get(&"lock")
					if lk != null and bool(lk.get(&"locked")) and lk.get(&"target") != null and is_instance_valid(lk.get(&"target")):
						var lid: int = (lk.get(&"target") as Node).get_instance_id()
						if not missiled.has(lid):
							missiled[lid] = true
							missiles_fired += 1
							extra["missile"] = true
							if not eng_t.has(lid):
								eng_t[lid] = t
			elif off < float(pk["fire_deg"]) and dist < float(cc.get("range_m", 600.0)) * 0.9:
				extra["fire"] = true
				if not eng_t.has(tgt.get_instance_id()):
					eng_t[tgt.get_instance_id()] = t
		else:
			aim_f = nose
			var home: Vector3 = Vector3(0, 0, 0) - _f.s.pos
			home.y = 0.0
			aim = nose if home.length() < 1100.0 else home.normalized()
		# never into the ground
		var agl: float = _f.s.pos.y - JetHub.terrain_height(get_tree(), _f.s.pos.x, _f.s.pos.z)
		var up_cap: float = 0.3 if _f.s.speed > 85.0 else (0.08 if _f.s.speed > 72.0 else -0.15)
		if agl > 600.0:
			up_cap = minf(up_cap, 0.0)
		aim = Vector3(aim.x, minf(aim.y, up_cap), aim.z).normalized()
		if agl < 200.0 and aim.y < 0.15:
			aim = Vector3(aim.x, 0.25, aim.z).normalized()
		if verbose and int(t / TICK) % 30 == 0:
			print("[probe]   t=%.0f spd %.0f agl %.0f target %s m state %s" % [t, _f.s.speed, agl, str(int(tgt.global_position.distance_to(_f.s.pos))) if tgt != null else "-", str((tgt as Nachtmahr).state) if tgt != null else "-"] + " " + dbg)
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
	var npass: int = 0
	for v: Variant in passes.values():
		npass += int(v)
	var row: Dictionary = {"level": level, "pilot": pilot_kind, "seed": seed_n, "fired": fired, "hits": hits,
		"hit_rate": float(hits) / maxf(1.0, float(fired)), "kills": kills, "ttk": ttk, "eng": eng,
		"kpm": float(kills) / (t / 60.0), "damage": dmg, "max_alive": max_alive, "claws": 0, "secs": t,
		"waves": last_waves, "ended": not flying, "passes": npass, "tail_s": tail_s, "missiles": missiles_fired, "cone_s": cone_s, "home_s": home_s, "form_s": form_s}
	_rows.append(row)
	print("[probe] %-8s %-7s seed %d: fired %4d hits %3d (%.1f%%) kills %2d (%.2f/min) ttk %s eng %s dmg %.0f maxalive %d waves %d passes %d tail %.0fs missiles %d cone %.1fs home %.0fs form-ahead %.0fs" % [
		level, pilot_kind, seed_n, fired, hits, 100.0 * row["hit_rate"], kills, row["kpm"], _fmt_mean(ttk), _fmt_mean(eng),
		dmg, max_alive, last_waves, npass, tail_s, missiles_fired, cone_s, home_s, form_s])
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
	var hmax: float = float((GLData.table("jet").get("health", {}) as Dictionary).get("max", 100.0))
	var lines: PackedStringArray = []
	lines.append("| level | pilot | weapon | runs | hit rate | time to kill (first round to death) | spawn to death | kills a run | airframe lost a run | passes a run | tail s a run |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|")
	for lv: String in levels:
		for pl: String in pilots:
			var fired: int = 0
			var hits: int = 0
			var ttk: Array = []
			var eng: Array = []
			var kills: int = 0
			var dmg: float = 0.0
			var np: int = 0
			var ts: float = 0.0
			var n: int = 0
			for r: Dictionary in _rows:
				if r["level"] == lv and r["pilot"] == pl:
					fired += int(r["fired"])
					hits += int(r["hits"])
					ttk.append_array(r["ttk"])
					eng.append_array(r["eng"])
					kills += int(r["kills"])
					dmg += float(r["damage"])
					np += int(r["passes"])
					ts += float(r["tail_s"])
					n += 1
			if n == 0:
				continue
			lines.append("| %s | %s | %s | %d | %.1f%% (%d/%d) | %s | %s | %.1f | %.0f%% | %.1f | %.0f |" % [lv, pl, weapon, n,
				100.0 * float(hits) / maxf(1.0, float(fired)), hits, fired, _fmt_mean(eng), _fmt_mean(ttk), float(kills) / float(n),
				100.0 * dmg / hmax / float(n), float(np) / float(n), ts / float(n)])
	for l: String in lines:
		print("[probe] " + l)
	if out_path != "":
		var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	print("[probe] RESULT PASS (measured, not judged)")
