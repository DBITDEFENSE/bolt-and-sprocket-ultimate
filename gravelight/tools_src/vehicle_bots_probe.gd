extends Node
## UPDATE 27b (T-377): the vehicle bot-mode probe. Bot mode (PlayerBot, F6) switched on with the player in the Ho 229 at
## the strip, or in the Sherman once it is parked on round 30, on Map 0; it measures what the agent does there over a
## fixed time and several seeds, and prints one `[vprobe]` line per run, then a table, then RESULT (always PASS: it
## measures, it does not judge; the smokes judge).
##   jet:  took off, demons killed, hit rate (rounds that hit a target / rounds fired), crashes (where, why), landed,
##         time airborne, bombs and their nearest friendly, ground kills, the most it was out of the bounds' rings
##   tank: kills by gun (75 mm / machine gun / tracks), shells and bursts near a friendly (must be 0), seconds stuck,
##         ticks out of the drive zones (must be 0), metres driven
##   --before   (on the base commit) samples what the jet / tank / body do every 2 s instead of the numbers
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/vehicle_bots_probe.tscn -- \
##       --vehicle=jet --seeds=5 --secs=240 --levels=easy,assisted,direct [--scale=4] [--before]
##   godot ... -- --vehicle=tank --seeds=5 --secs=150

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0

var vehicle: String = "jet"
var seeds: int = 5
var first_seed: int = 0               # --first=N: start at seed N (one seed alone: --first=5 --seeds=1)
var secs: float = 240.0
var levels: PackedStringArray = ["easy", "assisted", "direct"]
var scale: float = 4.0
var before: bool = false
var air: bool = false
var verbose: bool = false
var start_round: int = 6

var _map: MapRoot = null
var _p: Player = null
var _rows: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--vehicle="):
			vehicle = a.get_slice("=", 1)
		elif a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--first="):
			first_seed = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--levels="):
			levels = a.get_slice("=", 1).split(",")
		elif a.begins_with("--scale="):
			scale = float(a.get_slice("=", 1))
		elif a.begins_with("--round="):
			start_round = int(a.get_slice("=", 1))
		elif a == "--air":
			air = true
		elif a == "--before":
			before = true
		elif a == "--verbose":
			verbose = true
	ProfileSave.path = "user://_qa_vprobe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_vprobe_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	GameState.character_id = &"peg"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _until(pred: Callable, seconds: float, each: Callable = Callable()) -> bool:
	var t: float = 0.0
	while t < seconds:
		if each.is_valid():
			each.call()
		if pred.call():
			return true
		await get_tree().physics_frame
		t += TICK
	return pred.call()


func _run() -> void:
	Engine.max_physics_steps_per_frame = 64
	if vehicle == "tank":
		for sd: int in range(first_seed, first_seed + seeds):
			await _tank_run(sd + 1)
	elif vehicle == "fall":
		for lv: String in levels:
			for sd: int in range(first_seed, first_seed + seeds):
				await _fall_run(lv, sd + 1)
	else:
		for lv: String in levels:
			for sd: int in range(first_seed, first_seed + seeds):
				await _jet_run(lv, sd + 1)
	_report()
	print("[vprobe] RESULT PASS (%d runs; it measures)" % _rows.size())
	get_tree().quit(0)


func _load_map() -> bool:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()
		await _frames(3)
	Campaign.reset()
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	var ok: bool = await _until(func() -> bool: return _map.player != null and _map.player.is_inside_tree() and GameState.phase == GameState.Phase.PLAYING, 20.0)
	await _frames(30)
	_p = _map.player
	GameState.god_mode = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_p.set_process_unhandled_input(false)
	return ok and await _until(func() -> bool: return NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) > 0, 10.0)


func _pb() -> PlayerBot:
	return PlayerBot.of(get_tree())


static func friendlies(tree: SceneTree, except: Node) -> Array:
	var out: Array = []
	for g: StringName in [&"players", &"bots", &"companions", &"extra_people"]:
		for n: Node in tree.get_nodes_in_group(g):
			if n != except and n is Node3D and not out.has(n) and not (n is Player and (n as Player).spectating):
				out.append(n)   # (a spectator has no body on the field: the driver's own list leaves them out too)
	return out


static func nearest_friend(tree: SceneTree, except: Node, at: Vector3) -> float:
	var best: float = INF
	for n: Node3D in friendlies(tree, except):
		best = minf(best, n.global_position.distance_to(at))
	return best


# ================================================================== the jet

func _jet_run(level: String, seed_n: int) -> void:
	seed(seed_n * 7919 + 17)
	GLSettings.values["jet_assist_level"] = level
	if not await _load_map():
		print("[vprobe] jet: no map")
		return
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if af == null:
		print("[vprobe] jet: no airframe")
		return
	for z: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI", &"YARD"]:
		GameState.open_zone(z)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	JetHub.find(get_tree()).set_turnaround(af, 0.0)
	RoundManager.debug_set_round(start_round)
	await _frames(5)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	af.interact(_p)
	await _frames(3)
	var f: JetFlight = _p.carry as JetFlight
	if f == null:
		print("[vprobe] jet: could not board")
		return
	if air:
		# (--air: bot mode switched on in the air, 300 m up over the field, level at 85 m/s)
		f.phase = JetFlight.Phase.AIR
		f.chocked = false
		f.s.on_ground = false
		f.s.pos = Vector3(0, 300, 200)
		f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
		f.s.gear_down = false
		f.s.gear_pos = 0.0
		f.s.flap_detent = 0
		f.s.flap_pos = 0.0
		FlightModel.trim_level(f.s, 85.0, f.fm)
		f.s.throttle = 0.7
		f.s.eng_n = [0.9, 0.9]
		f.aim_dir = Vector3(0, 0, -1)
		await _frames(2)
	var pb: PlayerBot = _pb()
	var on: bool = pb.set_on(true, "probe")
	var vp_seed: Variant = pb.get(&"vehicle_seed")
	if vp_seed != null:
		pb.set(&"vehicle_seed", seed_n)
	Engine.time_scale = scale
	var t: float = 0.0
	var guns: JetGunnery = f.guns()
	var bomb_parent: Node = f.get_parent()
	var took_off: bool = false
	var bombs_seen: Dictionary = {}     # JetBomb instance id -> last position
	var bomb_near: Array = []           # nearest friendly to each burst (m)
	var max_ring: float = 0.0
	var bc: Dictionary = GLData.table("jet").get("bounds", {})
	var cc: Array = bc.get("center", [12.0, 20.0])
	var crash_at: Vector3 = Vector3.INF
	var td_at: Vector3 = Vector3.INF
	var td_info: String = ""
	var patterns_n: int = 0
	var fuel_end: float = -1.0
	var crash_why: String = ""
	var last_state: String = ""
	var sample_t: float = 0.0
	var aim0: Vector3 = f.aim_dir
	var seat0: Vector3 = _p.global_position
	var climbed_out: bool = false
	var after_t: float = 0.0
	var snap: Dictionary = {}           # the flight's numbers, kept every tick (the node goes when it ends)
	var pcount: Array = [0, 0, 0, ""]   # the pilot's held bombs / off-line runs / missiles / why it went home
	var cost: Array = [0.0, 0, 0.0]     # the pilot's tick: sum of us, ticks, max us (PlayerBot.vehicle_us)
	var end_info: Dictionary = {}
	f.ended.connect(func(was_landed: bool) -> void:
		end_info["landed"] = was_landed
		end_info["crashed"] = f.crashed
		end_info["pos"] = f.s.pos
		end_info["why"] = "%s agl %.0f spd %.0f vy %.1f hp %.0f fuel %.0f gear %s" % [last_state, f.agl, f.s.speed, f.s.vel.y, f.health, f.s.fuel, str(f.s.gear_down)])
	while t < secs:
		await get_tree().physics_frame
		t += TICK
		_tally(cost, pb)
		if is_instance_valid(f):
			snap = {"demon_kills": f.demon_kills, "crashed": f.crashed, "landed": f.landed, "airborne": f.airborne_t,
				"bombs": f.bombs_dropped, "ground_kills": f.kills, "bailed": f.bailed,
				"fired": guns.fired if is_instance_valid(guns) else 0, "hits": guns.hits_demon if is_instance_valid(guns) else 0}
		if is_instance_valid(f) and f.phase != JetFlight.Phase.DONE:
			if f.phase == JetFlight.Phase.AIR:
				took_off = true
			max_ring = maxf(max_ring, Vector2(f.s.pos.x - float(cc[0]), f.s.pos.z - float(cc[1])).length())
			var vp: Variant = pb.get(&"vehicle_pilot")
			if vp != null and is_instance_valid(vp) and (vp as Object).get(&"state_name") != null:
				last_state = str((vp as Object).get(&"state_name"))
				if vp is JetBotPilot:
					pcount = [(vp as JetBotPilot).held_for_safety, (vp as JetBotPilot).bomb_misses, (vp as JetBotPilot).missiles_fired, (vp as JetBotPilot).home_why]
					patterns_n = (vp as JetBotPilot).patterns
					# (the first wheel on the ground going home: where it touched down, how fast, how hard)
					if td_at == Vector3.INF and f.s.on_ground and last_state in ["landing", "roll-out", "home"]:
						td_at = f.s.pos
						td_info = "%.0f m/s sink %.1f" % [f.s.speed, -f.s.vel.y]
			if f.crashed and crash_at == Vector3.INF:
				fuel_end = f.s.fuel
				crash_at = f.s.pos
				crash_why = "%s agl %.0f spd %.0f hp %.0f fuel %.0f" % [last_state, f.agl, f.s.speed, f.health, f.s.fuel]
		for n: Node in _bombs(bomb_parent):
			bombs_seen[n.get_instance_id()] = [n, (n as Node3D).global_position]
		for id: int in bombs_seen.keys():
			var e: Array = bombs_seen[id]
			if not is_instance_valid(e[0]) or (e[0] as Node).is_queued_for_deletion():
				bomb_near.append(nearest_friend(get_tree(), _p, e[1]))
				bombs_seen.erase(id)
		if before:
			sample_t -= TICK
			if sample_t <= 0.0:
				sample_t = 2.0
				_jet_sample(t, f, pb, aim0, seat0)
		elif verbose:
			sample_t -= TICK
			if sample_t <= 0.0:
				sample_t = 1.0 if last_state in ["home", "landing", "roll-out"] else 4.0
				var vp: Variant = pb.get(&"vehicle_pilot")
				if is_instance_valid(f) and f.phase != JetFlight.Phase.DONE:
					var tgt: String = "-"
					var pk: String = "-"
					if vp is JetBotPilot:
						var jp: JetBotPilot = vp
						tgt = str(int((JetTargets.info(jp.target)["pos"] as Vector3).distance_to(f.s.pos))) if jp.target != null and is_instance_valid(jp.target) else "-"
						var lm: Object = JetMods.find(f, &"JetLandingMod")
						pk = "%d@%s held %d miss %d tries %d own %s auto %s round %d vy %.1f gear %s leg %d gate %d spd %.0f" % [int(jp.pack["n"]) if not jp.pack.is_empty() else 0, str(Vector3i(jp.pack["pos"])) if not jp.pack.is_empty() else "-", jp.held_for_safety, jp.bomb_misses, jp.autoland_tries, str(jp.own_approach),
							str(lm != null and bool(lm.get(&"engaged"))), jp.go_rounds, f.s.vel.y, str(f.s.gear_down), jp.leg, jp.gate_last, f.s.speed]
					print("[vprobe]   t=%4.0f %-9s %s spd %5.1f agl %4.0f pos %s fuel %3.0f hp %3.0f ammo %3d bombs %d demons %d/%d tgt %s pack %s us %.0f" % [t,
						last_state, JetFlight.Phase.keys()[f.phase], f.s.speed, f.agl, str(Vector3i(f.s.pos)), f.s.fuel, f.health, f.ammo, f.bombs,
						f.demon_kills, f.demons.size(), tgt, pk, float(pb.get(&"vehicle_us"))])
				else:
					print("[vprobe]   t=%4.0f flight over: carry %s, bot on %s, status '%s'" % [t, str(_p.carry), str(pb.is_on()), pb.status_text()])
		if bool(snap.get("crashed", false)) or bool(end_info.get("crashed", false)):
			break
		if not is_instance_valid(f) or f.phase == JetFlight.Phase.DONE:
			after_t += TICK
			climbed_out = _p.carry == null
			if after_t > 6.0:
				break
	Engine.time_scale = 1.0
	var fired: int = int(snap.get("fired", 0))
	var hits: int = int(snap.get("hits", 0))
	var crashed: bool = bool(snap.get("crashed", false)) or bool(end_info.get("crashed", false))
	if crashed and crash_at == Vector3.INF and end_info.has("pos"):
		crash_at = end_info["pos"]
		crash_why = str(end_info.get("why", ""))
	var row: Dictionary = {"vehicle": "jet", "level": level, "seed": seed_n, "on": on, "took_off": took_off,
		"demon_kills": int(snap.get("demon_kills", 0)), "fired": fired, "hits": hits,
		"hit_rate": float(hits) / maxf(1.0, float(fired)), "crashed": crashed,
		"crash": ("%s at %s" % [crash_why, str(Vector3i(crash_at))]) if crash_at != Vector3.INF else "",
		"landed": bool(snap.get("landed", false)) or bool(end_info.get("landed", false)), "airborne": float(snap.get("airborne", 0.0)),
		"bombs": int(snap.get("bombs", 0)), "ground_kills": int(snap.get("ground_kills", 0)),
		"bomb_near_min": bomb_near.min() if not bomb_near.is_empty() else INF, "max_ring": max_ring,
		"climbed_out": climbed_out, "bot_on_after": pb.is_on(), "brain_on": pb.brain != null and pb.brain.process_mode != Node.PROCESS_MODE_DISABLED,
		"secs": t, "state": last_state, "td": ("%s %s" % [str(Vector3i(td_at)), td_info]) if td_at != Vector3.INF else "-", "patterns": patterns_n, "us_avg": float(cost[0]) / maxf(1.0, float(cost[1])), "us_max": float(cost[2]), "us_n": int(cost[1]), "held": pcount[0], "miss": pcount[1], "missiles": pcount[2], "home_why": pcount[3]}
	_rows.append(row)
	print("[vprobe] jet %-8s seed %d: took off %s, demons %d, fired %d hits %d (%.1f%%), crashed %s %s, landed %s, airborne %.0f s, bombs %d (nearest friend %.0f m), ground kills %d, ring max %.0f m, out %s, bot on %s, t %.0f" % [
		level, seed_n, str(took_off), int(row["demon_kills"]), fired, hits, 100.0 * float(row["hit_rate"]), str(row["crashed"]), str(row["crash"]),
		str(row["landed"]), float(row["airborne"]), int(row["bombs"]), float(row["bomb_near_min"]), int(row["ground_kills"]), max_ring,
		str(climbed_out), str(pb.is_on()), t])
	print("[vprobe] jet %-8s seed %d: touchdown %s, patterns missed %d, fuel %.0f" % [level, seed_n, str(row["td"]), patterns_n, f.s.fuel if is_instance_valid(f) and fuel_end < 0.0 else fuel_end])
	if pb.is_on():
		pb.set_on(false, "probe")


## The pilot's own cost this tick (PlayerBot.vehicle_us, measured round its tick) into [sum, n, max].
func _tally(cost: Array, pb: PlayerBot) -> void:
	if pb == null or not pb.is_on() or pb.get(&"vehicle_pilot") == null:
		return
	var us: float = float(pb.get(&"vehicle_us"))
	cost[0] = float(cost[0]) + us
	cost[1] = int(cost[1]) + 1
	cost[2] = maxf(float(cost[2]), us)


# ================================================================== the fall (bot mode under the canopy)

## Bot mode on in the jet at 400 m with a wave round it, then the bail (JetFlight.bail, as the held key does): the
## fall runs live; bot mode defends it through the canopy's doors (JetBotPilot.Chute). Reports dives, beaten off,
## claws, latches, the knife presses, health at landing.
func _fall_run(level: String, seed_n: int) -> void:
	seed(seed_n * 6151 + 5)
	GLSettings.values["jet_assist_level"] = level
	if not await _load_map():
		print("[vprobe] fall: no map")
		return
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for z: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI", &"YARD"]:
		GameState.open_zone(z)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	JetHub.find(get_tree()).set_turnaround(af, 0.0)
	_p.hp = _p.max_hp
	await _frames(5)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	af.interact(_p)
	await _frames(3)
	var f: JetFlight = _p.carry as JetFlight
	if f == null:
		print("[vprobe] fall: could not board")
		return
	var start: Vector3 = Vector3(60.0, 0.0, 40.0)
	var gy: float = f.ground_at(start + Vector3.UP * 1000.0)
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = Vector3(start.x, gy + 400.0, start.z)
	f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	FlightModel.trim_level(f.s, 70.0, f.fm)
	f.aim_dir = Vector3(0, 0, -1)
	f.demons_enabled = true
	f.input_override = {"throttle_set": 0.6, "aim": Vector3(0, 0, -1)}
	await _frames(2)
	f.spawn_wave()
	await _frames(60)
	var hunting: int = f.demons.size()
	var pb: PlayerBot = _pb()
	pb.set(&"vehicle_seed", seed_n)
	pb.set_on(true, "probe")
	await _frames(5)
	FallDemons.seed_next = seed_n * 31 + 7   # (a seeded fall)
	f.bail()
	await _frames(3)
	var c: Parachute = _p.carry as Parachute
	if c == null:
		print("[vprobe] fall: no canopy after the bail (carry %s)" % str(_p.carry))
		pb.set_on(false, "probe")
		return
	var fd: FallDemons = c.get(&"fall") as FallDemons
	var out: Array = [{}]
	if fd != null:
		fd.finished.connect(func(st: Dictionary) -> void: out[0] = st.duplicate())
	var status: String = pb.status_text()
	var chute_pilot: Variant = pb.get(&"vehicle_pilot")
	Engine.time_scale = 2.0
	var t: float = 0.0
	var melee_seen: int = 0
	var prev_melee: bool = false
	while (out[0] as Dictionary).is_empty() and t < 150.0:
		await get_tree().physics_frame
		t += TICK
		if is_instance_valid(c):
			var m: bool = bool(c.get(&"melee_override"))
			if m and not prev_melee:
				melee_seen += 1
			prev_melee = m
			var vp: Variant = pb.get(&"vehicle_pilot")
			if vp != null:
				chute_pilot = vp
		if _p.carry == null and t > 3.0 and fd == null:
			break
	Engine.time_scale = 1.0
	await _until(func() -> bool: return _p.carry == null, 6.0)
	await _frames(30)
	var s: Dictionary = out[0]
	var hp_frac: float = float(s.get("hp_land", _p.hp)) / _p.max_hp
	var row: Dictionary = {"vehicle": "fall", "level": level, "seed": seed_n, "hunting": hunting, "dives": int(s.get("dives", 0)),
		"beaten": int(s.get("beaten", 0)), "claws": int(s.get("claws", 0)), "tears": int(s.get("tears", 0)), "latches": int(s.get("latches", 0)),
		"hp": hp_frac, "downed": bool(s.get("downed", false)), "length": float(s.get("length", t)), "melee": melee_seen,
		"status": status, "after": pb.status_text(), "faced": int((chute_pilot as Object).get(&"dives_faced")) if chute_pilot is JetBotPilot.Chute else -1,
		"bot_on": pb.is_on(), "brain_on": pb.brain != null and pb.brain.process_mode != Node.PROCESS_MODE_DISABLED}
	_rows.append(row)
	print("[vprobe] fall %-8s seed %d: status '%s', hunters %d, dives %d, beaten off %d, claws %d, tears %d, latches %d, knife presses %d, health at landing %.0f %%, downed %s, %.1f s, bot on after %s, brain awake %s, then '%s'" % [
		level, seed_n, status, hunting, row["dives"], row["beaten"], row["claws"], row["tears"], row["latches"], melee_seen, hp_frac * 100.0,
		str(row["downed"]), float(row["length"]), str(row["bot_on"]), str(row["brain_on"]), row["after"]])
	if pb.is_on():
		pb.set_on(false, "probe")


func _bombs(parent: Node) -> Array:
	var out: Array = []
	if parent == null or not is_instance_valid(parent):
		return out
	for n: Node in parent.get_children():
		if n is JetFlight.JetBomb and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _jet_sample(t: float, f: JetFlight, pb: PlayerBot, aim0: Vector3, seat0: Vector3) -> void:
	if not is_instance_valid(f):
		print("[vprobe] before t=%.0f: the flight is gone; carry %s, bot on %s" % [t, str(_p.carry), str(pb.is_on())])
		return
	var w: Node = _p.weapons
	print("[vprobe] before t=%4.0f phase %s spd %5.1f agl %5.0f thr %.2f aim moved %5.1f deg override %s | body %.1f m from the seat, carry %s, bot_driven %s, brain %s action %s, gun shots %s" % [
		t, JetFlight.Phase.keys()[f.phase], f.s.speed, f.agl, f.s.throttle, rad_to_deg(f.aim_dir.angle_to(aim0)),
		"set" if f.input_override != null else "null", _p.global_position.distance_to(f.global_transform * Vector3(0, 0, 0)),
		str(_p.carry == f), str(_p.bot_driven), "on" if pb.brain != null else "none", pb.brain.action if pb.brain != null else "-",
		str(w.get(&"shots_fired")) if w != null else "-"])


# ================================================================== the tank

func _tank_run(seed_n: int) -> void:
	seed(seed_n * 104729 + 3)
	GameState.bot_count = 1
	if not await _load_map():
		print("[vprobe] tank: no map")
		return
	_map.director.kill_all(true)
	GLConsole.run("open_doors")
	for z: String in ["YARD", "GROUNDS", "STABLE", "UPSTAIRS", "CELLAR"]:
		GameState.open_zone(StringName(z))
	_p.global_position = Vector3(14.0, 0.05, 41.0)
	var ev: ShermanEvent = _map.get_node_or_null("ShermanEvent") as ShermanEvent
	if ev == null:
		print("[vprobe] tank: no event")
		return
	ev.cfg = ev.cfg.duplicate(true)
	ev.cfg["arrival"]["assault_after_park"] = 600.0
	RoundManager.debug_set_round(30)
	await _until(func() -> bool: return ev.tank != null, 8.0)
	var tk: ShermanTank = ev.tank
	if tk == null:
		print("[vprobe] tank: no tank")
		return
	Engine.time_scale = scale
	await _until(func() -> bool: return tk.parked() and tk.route.is_empty() and tk.drivable, 60.0)
	_p.global_position = tk.global_transform * Vector3(2.4, 0.05, 0.3)
	await _frames(3)
	tk.on_use(_p)
	await _until(func() -> bool: return tk.seat == ShermanTank.Seat.SEATED, 4.0)
	var pb: PlayerBot = _pb()
	var on: bool = pb.set_on(true, "probe")
	if pb.get(&"vehicle_seed") != null:
		pb.set(&"vehicle_seed", seed_n)
	ev._sched.clear()
	ev.begin_assault()
	var t: float = 0.0
	var acfg: Dictionary = tk.acfg
	var shots0: int = tk.shots_main
	var mg0: int = tk.shots_mg
	var near_shells: int = 0
	var near_mg: int = 0
	var out_ticks: int = 0
	var stuck_s: float = 0.0
	var near_mg_gunner: int = 0
	var first_ask_t: float = -1.0
	var first_move_t: float = -1.0
	var last_yaw: float = 0.0
	var driven_m: float = 0.0
	var last_pos: Vector3 = tk.global_position
	var kills0: int = tk.kills
	var crushed0: int = tk.crushed
	var mg_hits0: int = tk.mg_hits
	var sample_t: float = 0.0
	var dead_burst: Vector3 = tk.last_burst
	var kills_shell: int = 0
	var kills_mg: int = 0
	var kills_track: int = 0
	var k_prev: int = tk.kills
	var cr_prev: int = tk.crushed
	var sh_prev: int = tk.shots_main
	var mg_prev: int = tk.shots_mg
	var left_seat_t: float = -1.0
	var cost: Array = [0.0, 0, 0.0]
	while t < secs and is_instance_valid(tk):
		await get_tree().physics_frame
		t += TICK
		if tk.is_wreck():
			break
		var xf: Transform3D = tk.global_transform
		if tk.is_driven():
			_tally(cost, pb)
			var zones: Array = []
			for pt: Vector3 in ShermanRules.footprint(xf):
				zones.append(ZoneVolume.zone_at(get_tree(), pt + Vector3.UP * 0.6))
			if not ShermanRules.may_stand(xf, zones, tk.ground):
				out_ticks += 1
			var vp: Variant = pb.get(&"vehicle_pilot")
			var wants: bool = vp != null and is_instance_valid(vp) and bool((vp as Object).get(&"wants_move"))
			# (stuck: asked to move and neither rolling nor pivoting)
			var moving: bool = absf(tk.speed) >= 0.15 or absf(wrapf(tk.rotation.y - last_yaw, -PI, PI)) >= 0.0005
			if wants and not moving:
				stuck_s += TICK
			# (the first ask, and the first move after it: the hull answers within ask_to_move s)
			if wants and first_ask_t < 0.0:
				first_ask_t = t
			if moving and first_ask_t >= 0.0 and first_move_t < 0.0:
				first_move_t = t
		last_yaw = tk.rotation.y
		driven_m += ShermanRules.flat(last_pos, xf.origin)
		last_pos = xf.origin
		# a shell: where it burst and who was near; a machine-gun round: who was near its line
		var dk: int = tk.kills - k_prev
		if tk.shots_main > sh_prev:
			if nearest_friend(get_tree(), _p, tk.last_burst) < float(acfg.get("gun_player_clear_m", 8.0)):
				near_shells += 1
			kills_shell += maxi(0, dk)
			dk = 0
		if tk.crushed > cr_prev:
			kills_track += maxi(0, dk)
			dk = 0
		if tk.shots_mg > mg_prev:
			var from: Vector3 = tk.coax()
			var to: Vector3 = from - tk.gun.global_transform.basis.z.normalized() * float(acfg.get("range", 45.0))
			for n: Node3D in friendlies(get_tree(), _p):
				if ShermanRules.lane_dist(n.global_position + Vector3.UP * 1.0, from, to) < float(acfg.get("mg_lane_m", 1.5)):
					# (the bot's rounds only: once it has climbed out the tank's own gunner (T-261) fires by its own rule)
					if tk.is_driven():
						near_mg += 1
					else:
						near_mg_gunner += 1
					break
			kills_mg += maxi(0, dk)
			dk = 0
		k_prev = tk.kills
		cr_prev = tk.crushed
		sh_prev = tk.shots_main
		mg_prev = tk.shots_mg
		if not tk.is_driven() and left_seat_t < 0.0:
			left_seat_t = t
		if verbose and tk.is_driven():
			sample_t -= TICK
			if sample_t <= 0.0:
				sample_t = 0.5
				_tank_why(t, tk, pb)
		if before:
			sample_t -= TICK
			if sample_t <= 0.0:
				sample_t = 2.0
				print("[vprobe] before t=%4.0f tank speed %.2f at %s yaw %.0f turret %.0f, shells %d mg %d kills %d (crushed %d), driver %s seat %s | bot_driven %s brain %s action %s, input_override %s" % [
					t, tk.speed, str(Vector3i(tk.global_position)), rad_to_deg(tk.rotation.y), rad_to_deg(tk.turret.rotation.y), tk.shots_main, tk.shots_mg, tk.kills, tk.crushed,
					str(tk.driver != null), ShermanTank.Seat.keys()[tk.seat], str(_p.bot_driven), "on" if pb.brain != null else "none",
					pb.brain.action if pb.brain != null else "-", str(tk.input_override)])
	Engine.time_scale = 1.0
	var row: Dictionary = {"vehicle": "tank", "seed": seed_n, "on": on, "shells": tk.shots_main - shots0, "mg": tk.shots_mg - mg0,
		"kills": tk.kills - kills0, "kills_shell": kills_shell, "kills_mg": kills_mg, "kills_track": kills_track,
		"near_shells": near_shells, "near_mg": near_mg, "near_mg_gunner": near_mg_gunner, "stuck_s": stuck_s, "out_ticks": out_ticks, "driven_m": driven_m,
		"left_seat_t": left_seat_t, "wreck": tk.is_wreck(), "secs": t, "assault": ev.outcome,
		"us_avg": float(cost[0]) / maxf(1.0, float(cost[1])), "us_max": float(cost[2]), "us_n": int(cost[1])}
	_rows.append(row)
	print("[vprobe] tank seed %d: shells %d, mg rounds %d, kills %d (75 mm %d, mg %d, tracks %d), near a friend: shells %d mg %d (the gunner's after it left: %d), stuck %.1f s, out of zones %d ticks, driven %.0f m, out of the seat at %.0f s, wreck %s, outcome '%s', t %.0f, first ask %.1f s, first move %.1f s" % [
		seed_n, int(row["shells"]), int(row["mg"]), int(row["kills"]), kills_shell, kills_mg, kills_track, near_shells, near_mg, near_mg_gunner, stuck_s, out_ticks,
		driven_m, left_seat_t, str(tk.is_wreck()), ev.outcome, t, first_ask_t, first_move_t])
	if pb.is_on():
		pb.set_on(false, "probe")
	GameState.bot_count = 0


## --verbose on a tank run: what the driver asked, what the hull did, and which of the hull's own tests says no for
## a step straight on, a step on the asked turn and a pivot in place (ShermanTank.may_be_at's three parts), plus what
## the hull query hits.
func _tank_why(t: float, tk: ShermanTank, pb: PlayerBot) -> void:
	var ov: Variant = tk.input_override
	var st: float = (ov as Vector3).x if ov is Vector3 else 0.0
	var th: float = (ov as Vector3).y if ov is Vector3 else 0.0
	var vp: Variant = pb.get(&"vehicle_pilot")
	var dstate: String = str((vp as Object).get(&"state_name")) if vp != null and is_instance_valid(vp) else "-"
	var yaw: float = tk.rotation.y
	var sgn: float = 1.0 if th >= 0.0 else -1.0
	var fwd: Vector3 = tk.global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.3 * sgn
	var turn: float = yaw - st * 0.05
	var parts: Array = []
	for pr: Array in [["on", fwd, yaw], ["pivot", tk.global_position, turn]]:
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, pr[2]), pr[1])
		parts.append("%s stand %s free %s ground %s" % [pr[0], str(tk._may_stand(xf)), str(tk._hull_free(xf)), str(tk._ground_ok(xf))])
	# what the hull query meets where it stands
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(2.62 + 0.16, 1.3, 5.9 + 0.16)
	var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	sq.shape = bx
	sq.transform = Transform3D(Basis(Vector3.UP, turn), tk.global_position) * Transform3D(Basis.IDENTITY, Vector3(0, 1.25, -0.05))
	sq.collision_mask = ShermanTank.MASK_HULL
	var ex: Array[RID] = [tk._collider.get_rid()]
	if tk.driver != null:
		ex.append(tk.driver.get_rid())
	sq.exclude = ex
	var hits: Array = []
	for h: Dictionary in tk.get_world_3d().direct_space_state.intersect_shape(sq, 4):
		var c: Object = h.get("collider")
		hits.append("%s(%s)@%s" % [(c as Node).name if c is Node else str(c), (c as Node).get_parent().name if c is Node and (c as Node).get_parent() != null else "",
			str(Vector3i((c as Node3D).global_position)) if c is Node3D else "-"])
	print("[vprobe]   tank t=%5.1f drv %-10s ov %s speed %.2f mode %s seat %s hp %.0f | %s | %s | pivot hull meets %s at %s yaw %.0f" % [t, dstate, str(ov), tk.speed,
		ShermanTank.Mode.keys()[tk.mode], ShermanTank.Seat.keys()[tk.seat], tk.hp, parts[0], parts[1], str(hits), str(Vector3i(tk.global_position)), rad_to_deg(yaw)])


func _report() -> void:
	print("[vprobe] ---- table")
	if vehicle == "fall":
		print("[vprobe] | level | seed | dives | beaten off | claws | tears | latches | knife presses | health at landing | downed | s |")
		for r: Dictionary in _rows:
			print("[vprobe] | %s | %d | %d | %d | %d | %d | %d | %d | %.0f %% | %s | %.0f |" % [r["level"], r["seed"], r["dives"], r["beaten"], r["claws"],
				r["tears"], r["latches"], r["melee"], float(r["hp"]) * 100.0, "yes" if r["downed"] else "no", r["length"]])
		return
	if vehicle == "tank":
		print("[vprobe] | seed | kills (75 mm / mg / tracks) | shells / mg rounds | near a friend | stuck s | out of zones | driven m | in the seat s | wreck | us/tick avg (max, ticks) |")
		for r: Dictionary in _rows:
			print("[vprobe] | %d | %d (%d / %d / %d) | %d / %d | %d | %.1f | %d | %.0f | %.0f | %s | %.0f (%.0f, %d) |" % [r["seed"], r["kills"], r["kills_shell"], r["kills_mg"], r["kills_track"],
				r["shells"], r["mg"], int(r["near_shells"]) + int(r["near_mg"]), r["stuck_s"], r["out_ticks"], r["driven_m"],
				float(r["left_seat_t"]) if float(r["left_seat_t"]) >= 0.0 else float(r["secs"]), "yes" if r["wreck"] else "no", r["us_avg"], r["us_max"], r["us_n"]])
		return
	print("[vprobe] | level | seed | took off | demons | hits / rounds | missiles | crashed | landed (why home) | airborne s | bombs (held, off line) | ground kills | ring max m | out, bot on | us/tick avg (max, ticks) |")
	for r: Dictionary in _rows:
		print("[vprobe] | %s | %d | %s | %d | %d / %d (%.1f%%) | %d | %s | %s (%s) | %.0f | %d (%d, %d) | %d | %.0f | %s, %s | %.0f (%.0f, %d) |" % [r["level"], r["seed"], "yes" if r["took_off"] else "no", r["demon_kills"],
			r["hits"], r["fired"], 100.0 * float(r["hit_rate"]), r["missiles"], ("yes: " + str(r["crash"])) if r["crashed"] else "no", "yes" if r["landed"] else "no", str(r["home_why"]), r["airborne"], r["bombs"], r["held"], r["miss"], r["ground_kills"], r["max_ring"],
			"yes" if r["climbed_out"] else "no", "yes" if r["bot_on_after"] else "no", r["us_avg"], r["us_max"], r["us_n"]])
