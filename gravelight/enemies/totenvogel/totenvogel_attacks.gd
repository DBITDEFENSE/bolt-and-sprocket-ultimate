class_name TotenvogelAttacks
extends Node3D
## UPDATE 27 section 9 (T-369): what the airship TOTENVOGEL does to the jets and the field, each with its tell
## (bosses/totenvogel.json "attacks"; the design's attack table):
##   flak       a turret's lamp swings onto a jet and narrows for tell_s (a rising whine on the pilot's machine), then
##              shells time-fused shells led at it; each blooms as a dark puff fuse_warn_s before it hurts. UPDATE 29
##              (T-394 round 2): no shells on a jet that is still taking off (R.taking_off): the lamp stays on it
##   broadside  (phase 2) a jet flying along the hull close in: a bell, the lamps run down that side for tell_s, then a
##              line of puffs along it
##   vent       (phase 3) the vents under the tail glow for tell_s, then a dust curtain hangs behind: a jet in it has
##              its view dimmed and its engines spooled down for spool_s (never a kill)
##   escort     (phases 1, 2) the bay doors glow red and a horn for tell_s, then Nachtmahre launch from the bays
##              (escort(): the one narrow call into the demons' own spawner; the level's alive cap holds)
##   crew_drop  (phases 1 to 3) canopies under the gondola: crew drift down onto the airfield and rise there (extra
##              spawns: the round waits for them)
##   debris     (phase 4) burning ribs break off the stern and fall: a jet that flies into one is hurt
## The HOST decides every attack (when, where the shells burst) and mirrors it; every peer shows the tells and the
## puffs; the hurt is applied on the machine that flies the hurt jet (TotenvogelJetMod.hazard), by its own level.

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")

var ship: Node3D = null                 # TotenvogelShip
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var events: Array = []                  # [time, Callable] on this machine's clock
var turret: Dictionary = {}             # host: slot -> {cool, pid, fire_at}
var cool: Dictionary = {}               # host: attack -> seconds until it may come again
var counts: Dictionary = {}             # attack -> times it came (tests, the note)
var tells: Dictionary = {}              # attack -> times its tell showed on this machine (tests)
var hurts: int = 0                      # hazards that hit a jet flown on this machine
var curtains: Array = []                # [Transform3D, until]: the vent's dust (every peer)
var debris: Array = []                  # {p0, v0, t0, hit}: falling ribs (every peer)
var crew_out: int = 0                   # host: crew sent down this visit
var held: int = 0                       # host: salvos held back because the jet was still taking off (tests, the note)
var _up_at: Dictionary = {}             # host: pid -> this clock when its jet was last on the ground (the take-off grace)
var _agl: Dictionary = {}               # host: pid -> its jet's metres over the ground this tick
var _gnd: Dictionary = {}               # host: pid -> its jet is on the ground this tick
var _c: Dictionary = {}
var _fx: Node3D = null                  # the look (TotenvogelFx when it is there: lamps, puffs, glows)


func _ready() -> void:
	_c = R.cfg()
	rng.seed = hash("totenvogel_attacks:%d" % RoundManager.current_round)
	for k: String in ["flak", "broadside", "vent", "escort", "crew_drop", "debris"]:
		var a: Dictionary = _a(k)
		cool[k] = float(a.get("first_after_s", a.get("every_s", 0.0) if k == "crew_drop" else 0.0))
		counts[k] = 0
		tells[k] = 0
	if ResourceLoader.exists("res://gravelight/enemies/totenvogel/totenvogel_fx.gd"):
		var sc: GDScript = load("res://gravelight/enemies/totenvogel/totenvogel_fx.gd") as GDScript
		if sc != null:
			_fx = sc.new()
			_fx.set(&"attacks", self)
			_fx.name = "Fx"
			add_child(_fx)


func _a(k: String) -> Dictionary:
	return (R.sec("attacks", _c).get(k, {}) as Dictionary)


func _puppet() -> bool:
	return ship == null or bool(ship.get(&"puppet"))


func _phase() -> int:
	return int(ship.get(&"phase")) if ship != null else 0


func _on(k: String) -> bool:
	if bool(ship.get(&"departing")):
		return false
	return R.in_phases(_a(k).get("phases", []), _phase())


func later(dt: float, fn: Callable) -> void:
	events.append([t + dt, fn])


# ================================================================== the clock (every peer; the decisions on the host)

func step(delta: float) -> void:
	t += delta
	for e: Array in events.duplicate():
		if t >= float(e[0]):
			events.erase(e)
			(e[1] as Callable).call()
	_step_curtains()
	_step_debris(delta)
	if _puppet() or int(ship.get(&"phase")) >= R.DOWN:
		return
	for k: String in cool.keys():
		cool[k] = maxf(0.0, float(cool[k]) - delta)
	_note_takeoffs()
	_host_flak(delta)
	_host_broadside()
	_host_vent()
	_host_escort()
	_host_crew()
	_host_debris()


## The jets in the air (host): [{pid, pos, vel}] from the JetHub (the local pilot's flight, the others' followers).
func jets() -> Array:
	var out: Array = []
	var hub: JetHub = JetHub.find(get_tree()) if is_inside_tree() else null
	if hub == null:
		return out
	for k: Variant in hub.flights.keys():
		var n: Variant = hub.flights[k]
		if not is_instance_valid(n):
			continue
		if n is JetFlight:
			var fl: JetFlight = n
			if fl.phase == JetFlight.Phase.AIR:
				out.append({"pid": int(k), "pos": fl.s.pos, "vel": fl.s.vel})
		elif n is Node3D:
			out.append({"pid": int(k), "pos": (n as Node3D).global_position, "vel": (n as Object).get(&"_vel_est") if (n as Object).get(&"_vel_est") != null else Vector3.ZERO})
	return out


## Host, every tick: where each jet is in its take-off (the local pilot's flight says its phase, its height and its
## seconds in the air itself; another machine's jet is its pilot's position over the open country, or over the
## airframe's parking spot where the map has no terrain). A jet first seen in the air took off when its flight says
## (a follower: now).
func _note_takeoffs() -> void:
	var hub: JetHub = JetHub.find(get_tree()) if is_inside_tree() else null
	if hub == null:
		return
	for k: Variant in hub.flights:
		var n: Variant = hub.flights[k]
		if not is_instance_valid(n):
			continue
		if n is JetFlight:
			var fl: JetFlight = n
			note_jet(int(k), fl.phase != JetFlight.Phase.AIR, fl.agl, fl.airborne_t)
		elif n is Node3D:
			var at: Vector3 = (n as Node3D).global_position
			var gy: float = JetHub.terrain_height(get_tree(), at.x, at.z)
			var af: Variant = (n as Object).get(&"airframe")
			if gy == -INF and af is Node3D and is_instance_valid(af):
				gy = (af as Node3D).global_position.y
			var h: float = at.y - gy if gy > -INF else INF
			note_jet(int(k), h <= float(_a("flak").get("takeoff_ground_agl_m", 4.0)), h, 0.0)


## One jet's state this tick (`air_s`: the seconds its flight has been in the air, used when it is first seen there).
func note_jet(pid: int, on_ground: bool, agl_m: float, air_s: float) -> void:
	if on_ground:
		_up_at[pid] = t
	elif not _up_at.has(pid):
		_up_at[pid] = t - air_s
	_agl[pid] = agl_m
	_gnd[pid] = on_ground


## The turrets hold their shells on this jet (R.taking_off). A jet nothing is known of is not held.
func taking_off(pid: int) -> bool:
	if not _up_at.has(pid):
		return false
	return R.taking_off(bool(_gnd.get(pid, false)), t - float(_up_at[pid]), float(_agl.get(pid, INF)), _c)


func _jet_of(pid: int) -> Dictionary:
	for j: Dictionary in jets():
		if int(j["pid"]) == pid:
			return j
	return {}


func _mirror(method: StringName, args: Array) -> void:
	if Net.replicating():
		Net.mirror(self, method, args)


# ================================================================== flak

func _host_flak(_delta: float) -> void:
	var a: Dictionary = _a("flak")
	if not _on("flak") or float(ship.get(&"t")) < float(a.get("first_after_s", 6.0)):
		return
	var js: Array = jets()
	var engaged: int = 0
	for slot: Variant in turret.keys():
		if float((turret[slot] as Dictionary).get("fire_at", -1.0)) > t:
			engaged += 1
	var active: int = int(JetAssist.pick(null, a.get("active", 2), 2))
	for p: Node in ship.get(&"parts"):
		var part: TotenvogelPart = p as TotenvogelPart
		if part == null or part.kind != &"flak" or part.dead or (ship.has_method(&"turret_quiet") and bool(ship.call(&"turret_quiet", part))):
			continue
		var st: Dictionary = turret.get(part.slot, {"cool": rng.randf_range(0.0, float(a.get("cooldown_s", 5.0))), "fire_at": -1.0, "pid": 0})
		turret[part.slot] = st
		st["cool"] = maxf(0.0, float(st["cool"]) - _delta)
		if float(st["fire_at"]) > 0.0 and t >= float(st["fire_at"]):
			if bool(_gnd.get(int(st["pid"]), false)):
				# it is back on the ground: nothing is fired and the turret is free for a jet in the air
				st["fire_at"] = -1.0
				st["held"] = false
				st["cool"] = float(a.get("cooldown_s", 5.0))
				continue
			if taking_off(int(st["pid"])):
				# the shells wait for a jet that is still taking off: the lamp stays on it (the tell again, no whine)
				st["fire_at"] = t + float(a.get("tell_s", 1.2))
				st["held"] = true
				held += 1
				net_flak_tell(part.slot, int(st["pid"]), true)
				_mirror(&"net_flak_tell", [part.slot, int(st["pid"]), true])
				continue
			if bool(st.get("held", false)):
				# ... and past the grace a whole tell of its own (the whine) comes before the first shells
				st["held"] = false
				st["fire_at"] = t + float(a.get("tell_s", 1.2))
				net_flak_tell(part.slot, int(st["pid"]))
				_mirror(&"net_flak_tell", [part.slot, int(st["pid"])])
				continue
			st["fire_at"] = -1.0
			_flak_fire(part, int(st["pid"]))
			st["cool"] = float(a.get("cooldown_s", 5.0))
			continue
		if float(st["fire_at"]) > 0.0 or float(st["cool"]) > 0.0 or engaged >= active:
			continue
		var best: Dictionary = {}
		var best_d: float = float(a.get("range_m", 900.0))
		for j: Dictionary in js:
			if bool(_gnd.get(int(j["pid"]), false)):
				continue   # (another machine's jet still on the ground: no lamp, as on the local pilot's, which is not listed there)
			var dd: float = (j["pos"] as Vector3).distance_to(part.global_position)
			if dd < best_d and _faces(part, j["pos"]):
				best_d = dd
				best = j
		if best.is_empty():
			continue
		st["pid"] = int(best["pid"])
		st["fire_at"] = t + float(a.get("tell_s", 1.2))
		engaged += 1
		net_flak_tell(part.slot, int(best["pid"]))
		_mirror(&"net_flak_tell", [part.slot, int(best["pid"])])


## A turret sees a jet on its own side of the hull (a dorsal one never shoots through the envelope).
func _faces(part: TotenvogelPart, at: Vector3) -> bool:
	var out: Vector3 = (part.global_position - (ship as Node3D).global_position)
	var axis: Vector3 = -(ship as Node3D).global_basis.z
	out -= axis * out.dot(axis)
	if absf(part.position.z) > 80.0:
		return true   # bow and stern see all round
	return out.normalized().dot((at - part.global_position).normalized()) > -0.15


## Every peer: the tell (the lamp onto the jet, narrowing; the whine for its pilot). `quiet`: the lamp only (a turret
## holding its shells on a jet that is still taking off).
func net_flak_tell(slot: int, pid: int, quiet: bool = false) -> void:
	tells["flak"] = int(tells["flak"]) + 1
	if _fx != null:
		_fx.call(&"lamp_on", slot, pid, float(_a("flak").get("tell_s", 1.2)))
	if _local_pid(pid) and not quiet:
		_sound("whine", -4.0)


func _flak_fire(part: TotenvogelPart, pid: int) -> void:
	var a: Dictionary = _a("flak")
	var j: Dictionary = _jet_of(pid)
	if j.is_empty():
		return
	counts["flak"] = int(counts["flak"]) + 1
	var spread: float = float(JetAssist.pick(null, a.get("spread_m", 12.0), 12.0))
	var lit_fn: Variant = ship.get(&"lit_fn")
	if lit_fn is Callable and (lit_fn as Callable).is_valid() and bool((lit_fn as Callable).call(part)):
		spread *= float(a.get("lit_spread_mult", 3.0))
	var pts: PackedVector3Array = PackedVector3Array()
	var dts: PackedFloat32Array = PackedFloat32Array()
	var mps: float = float(a.get("shell_mps", 420.0))
	var lead: float = float(JetAssist.pick(null, a.get("lead", 1.0), 1.0))
	for i: int in int(a.get("shells", 5)):
		var ti: float = float(i) * float(a.get("shell_gap_s", 0.16))
		var tof: float = (j["pos"] as Vector3).distance_to(part.global_position) / mps
		var at: Vector3 = (j["pos"] as Vector3) + (j["vel"] as Vector3) * (tof + ti) * lead
		at += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.2, 1.0) * spread
		pts.append(at)
		dts.append(ti + tof)
	net_puffs(pid, part.global_position, pts, dts, "flak")
	_mirror(&"net_puffs", [pid, part.global_position, pts, dts, "flak"])


## Every peer: puffs at `pts`, each bursting `dts` seconds from now (a dark bloom fuse_warn_s before it hurts); the
## pilot's own machine applies the hurt to its jet.
func net_puffs(pid: int, from: Vector3, pts: PackedVector3Array, dts: PackedFloat32Array, kind: String) -> void:
	var a: Dictionary = _a(kind)
	var warn: float = float(a.get("fuse_warn_s", 0.5))
	if kind == "flak":
		_sound("flak", -2.0, from)
	for i: int in mini(pts.size(), dts.size()):
		var at: Vector3 = pts[i]
		var dt: float = dts[i]
		later(maxf(0.0, dt - warn), func() -> void:
			if _fx != null:
				_fx.call(&"puff", at, float(a.get("radius_m", 12.0)), warn))
		later(dt, func() -> void:
			_hurt_local(pid, at, float(a.get("radius_m", 12.0)), a.get("damage", 5.0), kind))


func _local_pid(pid: int) -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		var fl: JetFlight = n as JetFlight
		if fl != null and fl.pilot != null and is_instance_valid(fl.pilot) and fl.pilot.player_id == pid and fl.pilot.is_local:
			return true
	return false


## The machine that flies jet `pid` (or any jet, pid 0): the hazard on it.
func _hurt_local(pid: int, at: Vector3, radius: float, dmg: Variant, why: String) -> bool:
	var any: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		var fl: JetFlight = n as JetFlight
		if fl == null or fl.pilot == null or not is_instance_valid(fl.pilot) or not fl.pilot.is_local:
			continue
		if pid != 0 and fl.pilot.player_id != pid:
			continue
		var amount: float = float(JetAssist.pick(fl, dmg, 5.0)) * float(ship.get(&"damage_mult"))
		var m: Object = JetMods.find(fl, &"TotenvogelJetMod")
		var hit: bool = false
		if m != null:
			hit = bool(m.call(&"hazard", at, radius, amount))
		elif fl.phase == JetFlight.Phase.AIR and fl.s.pos.distance_to(at) <= radius:
			fl.hurt(amount, "all")
			hit = true
		if hit:
			hurts += 1
			any = true
	return any


# ================================================================== broadside (phase 2)

func _host_broadside() -> void:
	var a: Dictionary = _a("broadside")
	if not _on("broadside") or float(cool["broadside"]) > 0.0:
		return
	var sh: Node3D = ship
	var half: float = R.f("ship", "length_m", 170.0) * 0.5 + float(a.get("along_margin_m", 40.0))
	for j: Dictionary in jets():
		var local: Vector3 = sh.global_transform.affine_inverse() * (j["pos"] as Vector3)
		var lat: float = Vector2(local.x, local.y).length() - R.f("ship", "radius_m", 13.5)
		if lat > float(a.get("within_m", 150.0)) or absf(local.z) > half:
			continue
		var v: Vector3 = j["vel"]
		var axis: Vector3 = -sh.global_basis.z
		var ang: float = rad_to_deg(Vector3(v.x, 0, v.z).angle_to(Vector3(axis.x, 0, axis.z)))
		if ang > float(a.get("heading_deg", 35.0)) and ang < 180.0 - float(a.get("heading_deg", 35.0)):
			continue
		cool["broadside"] = float(a.get("cooldown_s", 16.0))
		counts["broadside"] = int(counts["broadside"]) + 1
		var side: int = 1 if local.x >= 0.0 else -1
		net_broadside_tell(side, int(j["pid"]))
		_mirror(&"net_broadside_tell", [side, int(j["pid"])])
		var pid: int = int(j["pid"])
		later(float(a.get("tell_s", 1.5)), func() -> void: _broadside_fire(pid))
		return


func net_broadside_tell(side: int, pid: int) -> void:
	tells["broadside"] = int(tells["broadside"]) + 1
	if _fx != null:
		_fx.call(&"side_lamps", side, float(_a("broadside").get("tell_s", 1.5)))
	_sound("bell", 0.0, (ship as Node3D).global_position)
	if _local_pid(pid):
		_sound("whine", -2.0)


func _broadside_fire(pid: int) -> void:
	var a: Dictionary = _a("broadside")
	var j: Dictionary = _jet_of(pid)
	if j.is_empty() or _phase() != R.ENGINES:
		return
	var pts: PackedVector3Array = PackedVector3Array()
	var dts: PackedFloat32Array = PackedFloat32Array()
	var warn: float = float(a.get("fuse_warn_s", 0.5))
	for i: int in int(a.get("puffs", 12)):
		var dt: float = float(i) * float(a.get("gap_s", 0.12)) + warn
		var at: Vector3 = (j["pos"] as Vector3) + (j["vel"] as Vector3) * dt + Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		pts.append(at)
		dts.append(dt)
	net_puffs(pid, (ship as Node3D).global_position, pts, dts, "broadside")
	_mirror(&"net_puffs", [pid, (ship as Node3D).global_position, pts, dts, "broadside"])


# ================================================================== the vent's curtain (phase 3)

func _host_vent() -> void:
	var a: Dictionary = _a("vent")
	if not _on("vent") or float(cool["vent"]) > 0.0 or float(ship.get(&"phase_t")) < float(a.get("first_after_s", 12.0)):
		return
	var near: bool = false
	for j: Dictionary in jets():
		if (j["pos"] as Vector3).distance_to((ship as Node3D).global_position) < 700.0:
			near = true
	if not near:
		return
	cool["vent"] = float(a.get("cooldown_s", 30.0)) + float(a.get("tell_s", 2.0))
	counts["vent"] = int(counts["vent"]) + 1
	net_vent_tell()
	_mirror(&"net_vent_tell", [])
	later(float(a.get("tell_s", 2.0)), func() -> void:
		var xf: Transform3D = curtain_xf()
		net_vent(xf)
		_mirror(&"net_vent", [xf]))


## The curtain's box (world): behind and below the vents, length_m x width_m x height_m.
func curtain_xf() -> Transform3D:
	var a: Dictionary = _a("vent")
	var sh: Node3D = ship
	var vz: float = R.f("ship", "vent_z", 72.0)
	var vy: float = R.f("ship", "vent_y", -9.0)
	var local: Vector3 = Vector3(0.0, vy - float(a.get("below_m", 10.0)) - float(a.get("height_m", 90.0)) * 0.5,
		vz + float(a.get("behind_m", 20.0)) + float(a.get("length_m", 150.0)) * 0.5)
	var flat_b: Basis = Basis.looking_at(Vector3(-sh.global_basis.z.x, 0.0, -sh.global_basis.z.z).normalized(), Vector3.UP)
	return Transform3D(flat_b, sh.global_transform * local)


func net_vent_tell() -> void:
	tells["vent"] = int(tells["vent"]) + 1
	if _fx != null:
		_fx.call(&"vent_glow", float(_a("vent").get("tell_s", 2.0)))
	_sound("groan", -2.0, (ship as Node3D).global_position)


func net_vent(xf: Transform3D) -> void:
	var a: Dictionary = _a("vent")
	curtains.append([xf, t + float(a.get("curtain_s", 12.0))])
	if _fx != null:
		_fx.call(&"curtain", xf, Vector3(float(a.get("width_m", 80.0)), float(a.get("height_m", 90.0)), float(a.get("length_m", 150.0))), float(a.get("curtain_s", 12.0)))


func in_curtain(at: Vector3) -> bool:
	var a: Dictionary = _a("vent")
	var half: Vector3 = Vector3(float(a.get("width_m", 80.0)), float(a.get("height_m", 90.0)), float(a.get("length_m", 150.0))) * 0.5
	for c: Array in curtains:
		var l: Vector3 = (c[0] as Transform3D).affine_inverse() * at
		if absf(l.x) <= half.x and absf(l.y) <= half.y and absf(l.z) <= half.z:
			return true
	return false


func _step_curtains() -> void:
	curtains = curtains.filter(func(c: Array) -> bool: return float(c[1]) > t)
	if curtains.is_empty():
		return
	for n: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		var fl: JetFlight = n as JetFlight
		if fl == null or fl.phase != JetFlight.Phase.AIR or fl.pilot == null or not is_instance_valid(fl.pilot) or not fl.pilot.is_local:
			continue
		if in_curtain(fl.s.pos):
			var m: Object = JetMods.find(fl, &"TotenvogelJetMod")
			if m != null:
				m.call(&"in_dust", _a("vent"))


# ================================================================== the escort (phases 1, 2)

func _host_escort() -> void:
	var a: Dictionary = _a("escort")
	if not _on("escort") or float(cool["escort"]) > 0.0 or float(ship.get(&"t")) < float(a.get("first_after_s", 15.0)):
		return
	if jets().is_empty():
		return
	# (count and every_s by the pilots' level, as the flak's numbers: one Nachtmahr a minute on Easy)
	cool["escort"] = float(JetAssist.pick(null, a.get("every_s", 45.0), 45.0))
	counts["escort"] = int(counts["escort"]) + 1
	var n: int = R.roll_count(JetAssist.pick(null, a.get("count", [2, 3]), [2, 3]), rng.randf(), 2)
	net_escort_tell()
	_mirror(&"net_escort_tell", [])
	later(float(a.get("tell_s", 2.0)), func() -> void:
		var at: Vector3 = bay_point()
		net_escort(n, at)
		_mirror(&"net_escort", [n, at]))


## Where the bay doors are (world): under the hull, between bay_z.
func bay_point() -> Vector3:
	var bz: Array = R.sec("ship", _c).get("bay_z", [-14.0, 10.0])
	var local: Vector3 = Vector3(0.0, R.f("ship", "bay_y", -13.0), (float(bz[0]) + float(bz[1])) * 0.5)
	return (ship as Node3D).global_transform * local


func net_escort_tell() -> void:
	tells["escort"] = int(tells["escort"]) + 1
	if _fx != null:
		_fx.call(&"bay_glow", float(_a("escort").get("tell_s", 2.0)))
	_sound("horn", 0.0, (ship as Node3D).global_position)


## Every peer: the machine that flies a jet launches the escort into its own flight's demons.
func net_escort(n: int, at: Vector3) -> void:
	for nd: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		var fl: JetFlight = nd as JetFlight
		if fl != null and fl.phase == JetFlight.Phase.AIR and fl.pilot != null and is_instance_valid(fl.pilot) and fl.pilot.is_local:
			escort(fl, n, at, float(_a("escort").get("spread_m", 18.0)))


## The one call into the demons (T-368): `n` Nachtmahre at `near` through the flight's own spawner, never past its
## level's alive cap. Returns how many rose.
static func escort(fl: JetFlight, n: int, near: Vector3, spread: float = 18.0) -> int:
	if fl == null or not is_instance_valid(fl) or not fl.has_method(&"spawn_demon"):
		return 0
	var room: int = mini(n, fl.demon_alive_cap() - fl.demon_list().filter(func(d: Variant) -> bool: return is_instance_valid(d)).size())
	var made: int = 0
	for i: int in maxi(0, room):
		var ang: float = TAU * float(i) / float(maxi(1, room))
		var at: Vector3 = near + Vector3(cos(ang) * spread, -6.0 - float(i) * 2.0, sin(ang) * spread)
		if fl.spawn_demon(at) != null:
			made += 1
	return made


# ================================================================== the crew's drop (phases 1 to 3)

func _host_crew() -> void:
	var a: Dictionary = _a("crew_drop")
	if not _on("crew_drop") or float(cool["crew_drop"]) > 0.0:
		return
	var enc: Node = ship.get(&"encounter")
	var dir: ZombieDirector = enc.get(&"director") if enc != null else null
	if dir == null:
		return
	cool["crew_drop"] = float(a.get("every_s", 40.0))
	var n: int = mini(R.roll_count(a.get("count", [4, 6]), rng.randf(), 4), dir.free_count())
	if n <= 0:
		return
	counts["crew_drop"] = int(counts["crew_drop"]) + 1
	var spots: Array = a.get("spots", [])
	if spots.is_empty():
		return
	var from: Vector3 = (ship as Node3D).global_transform * Vector3(0.0, R.f("ship", "gondola_y", -16.5) - 4.0, R.f("ship", "gondola_z", -48.0))
	var to: PackedVector3Array = PackedVector3Array()
	var times: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		var s: Vector2 = R.v2(spots[rng.randi() % spots.size()])
		var land: Vector3 = Vector3(s.x + rng.randf_range(-6, 6), 0.0, s.y + rng.randf_range(-6, 6))
		land.y = _ground(land)
		to.append(land)
		times.append(maxf(4.0, (from.y - land.y) / float(a.get("sink_mps", 11.0))))
	net_crew(from, to, times)
	_mirror(&"net_crew", [from, to, times])
	var kit: String = str(a.get("kit", "sq:airship_crew"))
	for i: int in to.size():
		var land_at: Vector3 = to[i]
		var seed_v: int = rng.randi() % 100000
		later(float(times[i]), func() -> void:
			var d2: ZombieDirector = enc.get(&"director") if is_instance_valid(enc) else null
			if d2 == null:
				return
			var tag: String = SoldierKits.tag_of(kit.trim_prefix("sq:"), seed_v, false) if kit.begins_with("sq:") else kit
			if d2.rise_at(land_at, tag, 1.2) != null:
				crew_out += 1)


func net_crew(from: Vector3, to: PackedVector3Array, times: PackedFloat32Array) -> void:
	tells["crew_drop"] = int(tells["crew_drop"]) + 1
	if _fx != null:
		_fx.call(&"canopies", from, to, times)


func _ground(at: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, 400.0, at.z), Vector3(at.x, -100.0, at.z), 1)
	var hull: Variant = ship.get(&"hull")
	if hull is CollisionObject3D:
		q.exclude = [(hull as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0


# ================================================================== debris (phase 4)

func _host_debris() -> void:
	var a: Dictionary = _a("debris")
	if not _on("debris") or float(cool["debris"]) > 0.0:
		return
	cool["debris"] = float(a.get("every_s", 2.5))
	counts["debris"] = int(counts["debris"]) + 1
	var seed_v: int = rng.randi()
	var origin: Vector3 = (ship as Node3D).global_transform * Vector3(0.0, 4.0, R.f("ship", "length_m", 170.0) * 0.35)
	net_debris(seed_v, origin, (ship as Node3D).get(&"vel"))
	_mirror(&"net_debris", [seed_v, origin, (ship as Node3D).get(&"vel")])


## Every peer: `pieces` ribs break off at `origin` (the same seeded throw everywhere).
func net_debris(seed_v: int, origin: Vector3, ship_vel: Vector3) -> void:
	var a: Dictionary = _a("debris")
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_v
	for i: int in int(a.get("pieces", 2)):
		var v0: Vector3 = ship_vel + Vector3(r.randf_range(-1, 1), r.randf_range(0.0, 0.6), r.randf_range(-1, 1)).normalized() * float(a.get("throw_mps", 8.0))
		var p0: Vector3 = origin + Vector3(r.randf_range(-10, 10), 0.0, r.randf_range(-20, 20))
		var piece: Dictionary = {"p0": p0, "v0": v0, "t0": t, "hit": false}
		debris.append(piece)
		if _fx != null:
			_fx.call(&"debris_piece", piece)
	tells["debris"] = int(tells["debris"]) + 1


static func debris_at(piece: Dictionary, now: float, g: float) -> Vector3:
	var dt: float = now - float(piece["t0"])
	return (piece["p0"] as Vector3) + (piece["v0"] as Vector3) * dt + Vector3.DOWN * 0.5 * g * dt * dt


func _step_debris(_delta: float) -> void:
	if debris.is_empty():
		return
	var a: Dictionary = _a("debris")
	var g: float = float(a.get("gravity", 9.8))
	var life: float = float(a.get("life_s", 12.0))
	debris = debris.filter(func(p: Dictionary) -> bool: return t - float(p["t0"]) < life)
	for p: Dictionary in debris:
		if bool(p["hit"]):
			continue
		if _hurt_local(0, debris_at(p, t, g), float(a.get("radius_m", 7.0)), a.get("damage", 10.0), "debris"):
			p["hit"] = true


# ================================================================== sound

func _sound(key: String, db_add: float, at: Vector3 = Vector3.INF) -> void:
	if not is_inside_tree():
		return
	var sc: Dictionary = R.sec("sounds", _c)
	var id: String = str(sc.get(key, ""))
	if id == "" or not AudioDirector.has_sound(id):
		return
	var db: float = float(sc.get(key + "_db", 0.0)) + db_add
	if at.is_finite():
		AudioDirector.play_3d(id, at, db)
	else:
		AudioDirector.play_2d(id, db)
