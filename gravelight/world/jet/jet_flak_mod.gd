class_name JetFlakMod
extends Node
## UPDATE 27b (T-375): flak at the edge (the owner: "include ant air if the plane starts going to far"). The flight
## module of jet_flak.json (JetMods), a child of the flight on the pilot's own machine: the jet's damage is decided
## there, as the demons' claws are; every other peer sees each burst through NetMatch.local_explosion.
##
## The country beyond the map is held by batteries the pilot never sees up close (a seeded ring per map, the table's
## `batteries`). Fly toward them and they open up:
##   RANGING  past bounds.warn_m: tracer from the nearest batteries, bursts 150 m off closing to 60 m over ranging_s,
##            no damage; the HUD says FLAK: TURN BACK with the bearing home
##   AIMED    past aimed_m or after ranging_s (Assisted and Direct only): bursts bracket the jet; each rolls to hit
##            (chance(): rising with the time under aimed fire, falling when the jet heads home, jinks or flies low);
##            a hit is splinters through JetFlight.hurt(amount, part). Staying out kill_s brings the jet down.
##   RELENT   relent_s after the pilot turned for home, once it heads home (within home_deg): the batteries stop.
## Easy keeps today's turn home at bounds.turn_m and only ever draws ranging fire (the reason given for the turn);
## Assisted and Direct fly on past turn_m (the flak is the wall) and UPDATE 23's forced turn moves out to hard_m:
## jet_input writes inp["bounds_b"], which JetFlight._step_air uses in place of JetRules.bounds_state. The ceiling
## keeps its own rule. Nothing fires inside warn_m, at a parachute, at a jet on the ground or at anything else.
## No per-frame allocation: the shells are a fixed ring of packed arrays, FlakBurst pools the look.

enum Stage { NONE, RANGING, AIMED, RELENT }

const SHELLS: int = 24
const STAGE_NAMES: PackedStringArray = ["none", "ranging", "aimed", "relent"]

var flight: JetFlight = null
var cfg: Dictionary = {}
var fx: FlakBurst = null                 # made on the first burst
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var batteries: PackedVector3Array = PackedVector3Array()   # world positions of the guns (on the far ground)
var stage: int = Stage.NONE
var out_t: float = 0.0                   # seconds outside warn_m this time out, not counting time heading home
var aim_t: float = 0.0                   # seconds under aimed fire this time out
var home_t: float = 0.0                  # seconds turning for home or heading home without a break
var clock: float = 0.0                   # seconds this module has run in the air
var homing: bool = false                 # heading within home_deg of the bearing home
var turning_back: bool = false           # homing, or turning toward home faster than turn_back_dps
var quiet: String = ""                     # why the batteries are silent past warn_m: "", "inbound", "corridor", "autoland"
var opened: bool = false                   # the batteries opened on this time out (an inbound jet never opens them)
var quiet_ticks: int = 0                   # ticks past warn_m spent quiet (tests, smokes)
var radius: float = 0.0                  # metres from bounds.center this tick
# counters (tests, the smoke, the numbers table)
var bursts: int = 0
var aimed_bursts: int = 0
var hits: int = 0
var escaped: int = 0                     # rolled hits the jet jinked out of
var damage: float = 0.0
var first_burst_t: float = -1.0
var first_hit_t: float = -1.0
var last_burst_t: float = -1.0
var max_live_shells: int = 0
var warn_text: String = ""
var hold: String = ""                      # "" or the set piece the batteries hold fire for ("rocket", "airship")
var holds: int = 0                         # how many times a hold began this flight (tests, smokes)
var _hold_until: float = -1.0              # (_hold_clock) the hold lasts hold_fire.after_s past the set piece
var _hold_clock: float = 0.0
var _hold_poll: float = 0.0
var shake: float = 0.0                   # degrees, fading (decay_s)
var cost_usec: int = 0                   # jet_input + jet_step time, summed (the cost line)
var cost_ticks: int = 0

var _st: Dictionary = {}
var _rg: Dictionary = {}
var _am: Dictionary = {}
var _dm: Dictionary = {}
var _sh: Dictionary = {}
var _sk: Dictionary = {}
var _net: Dictionary = {}
var _hud: Dictionary = {}
var _center: Vector2 = Vector2(12.0, 20.0)
var _warn_m: float = 800.0
var _turn_m: float = 900.0
var _level: StringName = &""
var _aimed_ok: bool = false
var _hard_m: float = 900.0
var _kill_s: float = 0.0
var _aim_rate: float = 0.0
var _level_k: float = 0.0
var _acc: float = 1.0
var _sh_t: PackedFloat32Array = PackedFloat32Array()     # seconds left in flight (< 0: free)
var _sh_at: PackedVector3Array = PackedVector3Array()    # where it bursts
var _sh_hit: PackedByteArray = PackedByteArray()          # it rolled a hit
var _sh_next: int = 0
var _warn_key: int = -1
var _shake_t: float = 0.0
var _home_ang: float = -1.0


func _init() -> void:
	name = "JetFlakMod"
	process_priority = 50   # (after the flight's _process has placed the camera: the shake goes on top)


# ================================================================== the hooks

func jet_start(f: Node) -> void:
	flight = f as JetFlight
	cfg = GLData.table("jet_flak")
	_st = cfg.get("stages", {})
	_rg = cfg.get("ranging", {})
	_am = cfg.get("aimed", {})
	_dm = cfg.get("damage", {})
	_sh = cfg.get("shell", {})
	_sk = cfg.get("shake", {})
	_net = cfg.get("net", {})
	_hud = cfg.get("hud", {})
	var bc: Dictionary = GLData.table("jet").get("bounds", {})
	var c: Array = bc.get("center", [12.0, 20.0])
	_center = Vector2(float(c[0]), float(c[1]))
	_warn_m = float(bc.get("warn_m", 800.0))
	_turn_m = float(bc.get("turn_m", 900.0))
	_sh_t.resize(SHELLS)
	_sh_t.fill(-1.0)
	_sh_at.resize(SHELLS)
	_sh_hit.resize(SHELLS)
	rng.seed = hash("jet_flak_%s_%d" % [String(GameState.map_id), Time.get_ticks_usec()])
	var ground: Callable = Callable()
	if flight != null and flight.is_inside_tree():
		ground = func(p: Vector3) -> float: return flight.ground_at(p)
	batteries = place_batteries(batteries_for(String(GameState.map_id), _center, cfg.get("batteries", {})), ground, float(_sh.get("muzzle_up_m", 2.0)))
	_level_cfg()
	# the map's pool now (built once per map, kept for the next flight), not as the jet crosses the edge
	if flight != null and flight.is_inside_tree():
		fx = FlakBurst.of(flight.get_parent() if flight.get_parent() != null else flight)


func jet_input(_f: Node, inp: Dictionary, delta: float) -> void:
	if flight == null or flight.phase != JetFlight.Phase.AIR:
		return
	var t0: int = Time.get_ticks_usec()
	_level_cfg()
	var p: Vector3 = flight.s.pos
	radius = Vector2(p.x - _center.x, p.z - _center.y).length()
	_update_hold(delta)
	if hold != "":
		# a set piece in the air (a rocket launch, the airship): the batteries stand down and the edge is what it was
		# before the flak, the instructor's turn home at turn_m on every level and the plain boundary line
		inp["bounds_b"] = turn_state(radius, _warn_m, _turn_m)
		if flight.has_meta(&"flak_warn"):
			flight.remove_meta(&"flak_warn")
			_warn_key = -1
		cost_usec += Time.get_ticks_usec() - t0
		return
	# the forced turn home: at turn_m on Easy (as today), out at hard_m on Assisted and Direct (the flak is the wall)
	inp["bounds_b"] = turn_state(radius, _warn_m, _hard_m)
	if radius > _warn_m:
		_update_warn()
	cost_usec += Time.get_ticks_usec() - t0


## The hold for set pieces (hold_fire in the table), polled poll_s apart: a live set piece holds the batteries, and
## after_s past its end they wait before they open up again. Beginning a hold disarms every shell already in the air
## (its burst still blooms, it cannot hit).
func _update_hold(delta: float) -> void:
	var hc: Dictionary = cfg.get("hold_fire", {})
	_hold_clock += delta
	_hold_poll -= delta
	if _hold_poll <= 0.0:
		_hold_poll = float(hc.get("poll_s", 0.25))
		var why: String = set_piece_live(flight.get_tree() if flight.is_inside_tree() else null, hc)
		if why != "":
			if hold == "":
				holds += 1
				_sh_hit.fill(0)
			hold = why
			_hold_until = _hold_clock + float(hc.get("after_s", 8.0))
	if hold != "" and _hold_clock >= _hold_until:
		hold = ""


## Which set piece is live now ("" none): a rocket launch from its warning until it is gone (group rocket_launch:
## armed, or its rocket still a target), the airship while its encounter is active (group totenvogel_encounter, phase
## ACTIVE). Read by duck type, so the module needs neither class loaded.
static func set_piece_live(tree: SceneTree, hc: Dictionary) -> String:
	if tree == null:
		return ""
	if bool(hc.get("rocket", true)):
		for n: Node in tree.get_nodes_in_group(&"rocket_launch"):
			if bool(n.get(&"armed")) or (n.has_method(&"target_mode") and StringName(n.call(&"target_mode")) != &"off"):
				return "rocket"
	if bool(hc.get("airship", true)):
		for n: Node in tree.get_nodes_in_group(&"totenvogel_encounter"):
			if n.get(&"phase") != null and int(n.get(&"phase")) == int(hc.get("airship_phase", 1)):
				return "airship"
	return ""


func jet_step(_f: Node, _inp: Dictionary, delta: float) -> void:
	if flight == null:
		return
	var t0: int = Time.get_ticks_usec()
	var in_air: bool = flight.phase == JetFlight.Phase.AIR
	if in_air and hold != "":
		clock += delta
		stage = Stage.NONE   # (held: no fire, and the clocks wait: the pilot comes back to the edge as he left it)
		_acc = 1.0
	elif in_air:
		clock += delta
		_update_stage(delta)
		_fire(delta)
	else:
		stage = Stage.NONE
	_shells(delta, in_air)
	cost_usec += Time.get_ticks_usec() - t0
	cost_ticks += 1


func jet_end(_f: Node, _landed: bool) -> void:
	stage = Stage.NONE


func _process(delta: float) -> void:
	if shake <= 0.0005:
		shake = 0.0
		return
	shake *= exp(-delta / maxf(0.02, float(_sk.get("decay_s", 0.35))))
	_shake_t += delta
	if flight == null or flight.cam == null or not is_instance_valid(flight.cam):
		return
	var cam: JetCamera = flight.cam
	var k: float = JetCamera.shake_k(GLSettings.values) * clampf(cam.calm, 0.0, 1.0)
	if k <= 0.0:
		return
	var a: float = deg_to_rad(shake * k)
	var hz: float = float(_sk.get("hz", 11.0)) * TAU
	var yaw_s: float = a * (0.6 * sin(_shake_t * hz * 0.77) + 0.4 * sin(_shake_t * hz * 1.41 + 0.9))
	var pit_s: float = a * (0.6 * sin(_shake_t * hz * 0.89 + 0.3) + 0.4 * sin(_shake_t * hz * 1.67 + 1.7))
	var xf: Transform3D = cam.global_transform
	xf.basis = xf.basis * Basis(Vector3.UP, yaw_s) * Basis(Vector3.RIGHT, pit_s)
	cam.global_transform = xf


# ================================================================== the rules (pure: the tests drive them)

## The bounds state the forced turn reads: 0 inside warn_m, 1 out to hard_m (warn, fly on), 2 past it (turned home).
static func turn_state(r: float, warn_m: float, hard_m: float) -> int:
	if r > hard_m:
		return 2
	if r > warn_m:
		return 1
	return 0


## The stage for a jet `r` metres out, `out_s` seconds outside (not heading home), `home_s` seconds heading home.
static func stage_for(r: float, out_s: float, home_s: float, aimed_ok: bool, warn_m: float, aimed_m: float, ranging_s: float, relent_s: float) -> int:
	if r <= warn_m:
		return Stage.NONE
	if home_s >= relent_s:
		return Stage.RELENT
	if aimed_ok and (r > aimed_m or out_s >= ranging_s):
		return Stage.AIMED
	return Stage.RANGING


## The chance one aimed burst hits: chance[0] .. chance[1] over ramp_s of aimed fire (smoothstep) x level_k; past
## kill_s outside (kill_s > 0) every burst is meant to hit; then x home_k heading home, x jink_k over jink_g, x low_k
## under low_m. 0 when the level has no aimed fire (level_k 0).
static func chance(aim_s: float, out_s: float, level_k: float, kill_s: float, heading_home: bool, g: float, agl: float, am: Dictionary) -> float:
	if level_k <= 0.0:
		return 0.0
	var ch: Array = am.get("chance", [0.15, 0.7])
	var c: float = lerpf(float(ch[0]), float(ch[1]), smoothstep(0.0, maxf(0.01, float(am.get("ramp_s", 8.0))), aim_s)) * level_k
	if kill_s > 0.0 and out_s >= kill_s and not heading_home:
		c = 1.0   # (the kill is for staying out: a jet turning for home keeps the ramped chance, cut by home_k)
	if heading_home:
		c *= float(am.get("home_k", 0.25))
	if absf(g) > float(am.get("jink_g", 3.5)):
		c *= float(am.get("jink_k", 0.45))
	if agl < float(am.get("low_m", 60.0)):
		c *= float(am.get("low_k", 0.35))
	return clampf(c, 0.0, 1.0)


## The ranging miss distance after `out_s` seconds out: miss_m[0] closing to miss_m[1] by ranging_s.
static func ranging_miss(out_s: float, rg: Dictionary, ranging_s: float) -> float:
	var m: Array = rg.get("miss_m", [150.0, 60.0])
	return lerpf(float(m[0]), float(m[1]), clampf(out_s / maxf(0.01, ranging_s), 0.0, 1.0))


## The batteries of `map_id` on the ground plane (y = 0): `count` round the compass, seeded (the table's row for the
## map, else "default").
static func batteries_for(map_id: String, center: Vector2, bt: Dictionary) -> PackedVector3Array:
	var row: Dictionary = bt.get(map_id, bt.get("default", {}))
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = int(row.get("count", 12))
	var ring: Array = row.get("ring_m", [1200.0, 1500.0])
	var jit: float = float(row.get("jitter_deg", 10.0))
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = int(row.get("seed", 375))
	for i: int in n:
		var b: float = deg_to_rad(360.0 * float(i) / float(maxi(1, n)) + r.randf_range(-jit, jit))
		var d: float = r.randf_range(float(ring[0]), float(ring[1]))
		out.append(Vector3(center.x + sin(b) * d, 0.0, center.y - cos(b) * d))
	return out


## The batteries on the ground (`ground`: Callable(Vector3) -> float, the flight's ground_at; none: y 0), raised to
## the muzzle.
static func place_batteries(pts: PackedVector3Array, ground: Callable, up: float) -> PackedVector3Array:
	var out: PackedVector3Array = pts.duplicate()
	for i: int in out.size():
		var y: float = 0.0
		if ground.is_valid():
			y = float(ground.call(Vector3(out[i].x, 396.0, out[i].z)))
			if y < -900.0:
				y = 0.0
		out[i] = Vector3(out[i].x, y + up, out[i].z)
	return out


## The compass bearing (degrees, 0 = north = -Z, clockwise) of flat direction `d`.
static func bearing_of(d: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)


# ================================================================== the tick

func _level_cfg() -> void:
	var lv: StringName = JetAssist.of(flight)
	if lv == _level:
		return
	_level = lv
	_aimed_ok = bool(JetAssist.pick(flight, _st.get("aimed"), false))
	_hard_m = maxf(float(JetAssist.pick(flight, _st.get("hard_m"), _turn_m)), _warn_m + 1.0)
	_kill_s = float(JetAssist.pick(flight, _st.get("kill_s"), 0.0))
	_aim_rate = float(JetAssist.pick(flight, _am.get("rate_hz"), 0.0)) if _aimed_ok else 0.0
	_level_k = float(JetAssist.pick(flight, _am.get("level_k"), 1.0)) if _aimed_ok else 0.0


func _update_stage(delta: float) -> void:
	var p: Vector3 = flight.s.pos
	radius = Vector2(p.x - _center.x, p.z - _center.y).length()
	if flight.pilot == null or not is_instance_valid(flight.pilot) or flight.pilot.carry != flight:
		stage = Stage.NONE
		return
	if radius <= _warn_m:
		stage = Stage.NONE
		homing = false
		turning_back = false
		_home_ang = -1.0
		quiet = ""
		if radius < _warn_m - float(_st.get("reset_in_m", 40.0)):
			out_t = 0.0
			aim_t = 0.0
			home_t = 0.0
			opened = false
		return
	var to_c: Vector3 = Vector3(_center.x - p.x, 0.0, _center.y - p.z)
	var v: Vector3 = flight.s.velocity()
	if v.length() < 1.0:
		v = flight.s.fwd()
	# a jet coming in is left alone (jet_flak.json `inbound`): nothing fires on the strip's approach corridor or on a jet
	# the auto-land flies, and no fire opens on a jet whose track is inbound and closing (fire already open relents by
	# the rule below)
	var ib: Dictionary = cfg.get("inbound", {})
	quiet = ""
	if _autoland_on():
		quiet = "autoland"
	elif in_corridor(p, flight.agl, flight.strip, ib, GLData.table("jet_landing").get("autoland", {})):
		quiet = "corridor"
	elif not opened and coming_in(p, v, _center, float(ib.get("track_deg", 60.0)), float(ib.get("closing_mps", 5.0))):
		quiet = "inbound"
	if quiet != "":
		if quiet != "inbound":
			_sh_hit.fill(0)   # (shells already in the air at a jet on the approach go off harmless)
		stage = Stage.NONE
		quiet_ticks += 1
		_home_ang = -1.0
		return
	# the angle from the flight path (in 3D) to the way home: a half loop to reverse closes it as the nose comes up,
	# where the flat heading stays pointing out until the top
	var ang: float = v.angle_to(to_c)
	homing = ang <= deg_to_rad(float(_st.get("home_deg", 50.0)))   # (the jet's path: RELENT needs this, not the ask)
	# turning for home (the angle to home closing faster than turn_back_dps): the gunners lose the lead as for homing
	# ... or the pilot asks for home (mouse-aim's aim_dir within home_deg of it: a damaged jet that turns slowly still
	# counts as turning back; on the stick aim_dir is the nose, so this adds nothing there)
	var home_rad: float = deg_to_rad(float(_st.get("home_deg", 50.0)))
	var asks_home: bool = flight.aim_dir.length() > 0.001 and flight.aim_dir.angle_to(to_c) <= home_rad
	turning_back = homing or asks_home or (_home_ang >= 0.0 and (_home_ang - ang) / maxf(delta, 0.0001) > deg_to_rad(float(_st.get("turn_back_dps", 6.0))))
	_home_ang = ang
	# the relent clock runs from the moment the pilot starts the turn for home (and resets when the nose swings out
	# again); the batteries stop once it has run relent_s and the jet heads home
	home_t = home_t + delta if turning_back else 0.0
	if not turning_back:
		out_t += delta   # (time turning for home is not time staying out: a turn never runs out_t past kill_s)
	stage = stage_for(radius, out_t, home_t if (homing or asks_home) else 0.0, _aimed_ok, _warn_m, float(_st.get("aimed_m", _turn_m)), float(_st.get("ranging_s", 4.0)), float(_st.get("relent_s", 3.0)))
	if stage == Stage.AIMED:
		aim_t += delta
	if stage != Stage.NONE:
		opened = true


## Is the auto-land flying this jet (JetLandingMod engaged)?
func _autoland_on() -> bool:
	var lm: Object = JetMods.find(flight, &"JetLandingMod")
	return lm != null and bool(lm.get(&"engaged"))


## Is a jet at `pos` (moving `v`) coming in: its ground track within track_deg of the line home and its distance to
## `center` closing faster than closing_mps?
static func coming_in(pos: Vector3, v: Vector3, center: Vector2, track_deg: float, closing_mps: float) -> bool:
	var to_c: Vector3 = Vector3(center.x - pos.x, 0.0, center.y - pos.z)
	var hv: Vector3 = Vector3(v.x, 0.0, v.z)
	if to_c.length() < 0.001 or hv.length() < 0.5:
		return false
	return hv.angle_to(to_c) <= deg_to_rad(track_deg) and hv.dot(to_c.normalized()) > closing_mps


## Is `pos` (`agl` over the ground) in the approach corridor of one of the strip's landable ends (JetAutoland.ends):
## before the threshold out to corridor_m, within corridor_half_w_m of the extended centre line, and no higher than the
## glide path there plus corridor_above_m? `ends` "both" or "east" (the end landed on heading west, the one the
## airfield's lights and the game's landing hint call for).
static func in_corridor(pos: Vector3, agl: float, strip: Dictionary, ib: Dictionary, al: Dictionary) -> bool:
	if strip.is_empty() or not strip.has("center"):
		return false
	var es: Array = JetAutoland.ends(strip)
	var length_m: float = float(ib.get("corridor_m", 1500.0))
	var half_w: float = float(ib.get("corridor_half_w_m", 150.0))
	var above: float = float(ib.get("corridor_above_m", 150.0))
	var which: String = str(ib.get("ends", "both"))
	for e: Dictionary in es:
		if which == "east" and (e["dir"] as Vector3).x > -0.5:
			continue
		var fr: Dictionary = JetAutoland.frame(pos, e)
		var back: float = float(fr["back"])
		if back <= 0.0 or back > length_m or absf(float(fr["lat"])) > half_w:
			continue
		if agl <= JetAutoland.path_height(back, al) + above:
			return true
	return false


func _fire(delta: float) -> void:
	var rate: float = 0.0
	if stage == Stage.RANGING:
		rate = float(_rg.get("rate_hz", 1.6))
	elif stage == Stage.AIMED:
		rate = _aim_rate if _aim_rate > 0.0 else float(_rg.get("rate_hz", 1.6))
	if rate <= 0.0:
		_acc = 1.0   # (the first burst of the next time out comes at once)
		return
	_acc += delta * rate
	var n: int = 0
	while _acc >= 1.0 and n < 4:
		_acc -= 1.0
		n += 1
		shoot(stage == Stage.AIMED and _aim_rate > 0.0)
	_acc = minf(_acc, 1.0)


## One burst: from one of the nearest batteries, at the jet's position one shell flight ahead (aimed: rolled to hit,
## then hit_m or near_m off; ranging: ranging_miss off, biased ahead of the nose).
func shoot(aimed: bool) -> void:
	var jp: Vector3 = flight.s.pos
	var v: Vector3 = flight.s.velocity()
	var muzzle: Vector3 = _pick_battery(jp)
	var spd: float = maxf(50.0, float(_sh.get("speed_mps", 750.0)))
	var max_tof: float = float(_sh.get("max_tof_s", 2.5))
	var tof: float = clampf(muzzle.distance_to(jp) / spd, 0.2, max_tof)
	var pred: Vector3 = jp + v * tof
	tof = clampf(muzzle.distance_to(pred) / spd, 0.2, max_tof)
	pred = jp + v * tof
	var hit: bool = false
	var off: Vector3
	if aimed:
		var c: float = chance(aim_t, out_t, _level_k, _kill_s, turning_back, flight.s.g_load, flight.agl, _am)
		hit = rng.randf() < c
		var r: Array = _am.get("hit_m", [4.0, 12.0]) if hit else _am.get("near_m", [25.0, 60.0])
		off = _rand_dir() * rng.randf_range(float(r[0]), float(r[1]))
		if not hit and rng.randf() < float(_am.get("miss_ahead_share", 0.7)):
			# the bracket: most misses go off ahead of the nose, where the pilot sees them
			var ah: Array = _am.get("miss_ahead_m", [80.0, 300.0])
			off += (v.normalized() if v.length() > 1.0 else flight.s.fwd()) * rng.randf_range(float(ah[0]), float(ah[1]))
		aimed_bursts += 1
	else:
		var fwd: Vector3 = v.normalized() if v.length() > 1.0 else flight.s.fwd()
		off = (_rand_dir() + fwd * float(_rg.get("ahead_k", 0.7))).normalized() * ranging_miss(out_t, _rg, float(_st.get("ranging_s", 4.0)))
	var at: Vector3 = pred + off
	at.y = maxf(at.y, jp.y - flight.agl + 12.0)   # (never into the ground under the jet)
	var i: int = _sh_next
	_sh_next = (_sh_next + 1) % SHELLS
	if _sh_t[i] >= 0.0:
		_burst(i, true)   # (the ring is full: the oldest goes off now)
	_sh_t[i] = tof
	_sh_at[i] = at
	_sh_hit[i] = 1 if hit else 0
	bursts += 1
	if first_burst_t < 0.0:
		first_burst_t = clock
	last_burst_t = clock
	if fx == null or not is_instance_valid(fx):
		fx = FlakBurst.of(flight.get_parent() if flight.get_parent() != null else flight)
	if fx != null:
		fx.tracer(muzzle, at, tof)


func _shells(delta: float, in_air: bool) -> void:
	var live: int = 0
	for i: int in SHELLS:
		if _sh_t[i] < 0.0:
			continue
		_sh_t[i] -= delta
		if _sh_t[i] <= 0.0:
			_burst(i, in_air)
		else:
			live += 1
	max_live_shells = maxi(max_live_shells, live)


## Shell `i` goes off: a rolled hit takes splinters if the jet is still within reach_m (and flying, with its pilot);
## a near burst shakes the view; every other peer sees it.
func _burst(i: int, in_air: bool) -> void:
	var at: Vector3 = _sh_at[i]
	var rolled: bool = _sh_hit[i] == 1
	_sh_t[i] = -1.0
	_sh_hit[i] = 0
	var jp: Vector3 = flight.s.pos
	var d: float = jp.distance_to(at)
	var seated: bool = flight.pilot != null and is_instance_valid(flight.pilot) and flight.pilot.carry == flight
	if rolled and in_air and seated and _aimed_ok:
		if d <= float(_am.get("reach_m", 30.0)):
			_hit(at)
		else:
			escaped += 1
	var near: float = float(_sk.get("near_m", 90.0))
	if d < near and seated:
		shake = maxf(shake, float(_sk.get("deg", 0.8)) * (1.0 - d / near))
	_send_net(at)


func _hit(at: Vector3) -> void:
	var local: Vector3 = flight.xf_now().affine_inverse() * at
	var side: String = "l" if local.x < 0.0 else "r"
	var part: String
	var amount: float
	if rng.randf() < float(_dm.get("engine_chance", 0.15)):
		part = "engine_" + side
		var e: Array = _dm.get("engine", [10.0, 15.0])
		amount = rng.randf_range(float(e[0]), float(e[1]))
	else:
		var parts: Array = _dm.get("small_parts", ["wing", "wing", "controls", "fuel", "gear"])
		part = str(parts[rng.randi_range(0, parts.size() - 1)])
		if part == "wing":
			part = "wing_" + side
		var sm: Array = _dm.get("small", [3.0, 6.0])
		amount = rng.randf_range(float(sm[0]), float(sm[1]))
	hits += 1
	damage += amount
	if first_hit_t < 0.0:
		first_hit_t = clock
	shake = maxf(shake, float(_sk.get("hit_deg", 1.6)))
	if flight.pilot != null and is_instance_valid(flight.pilot) and flight.pilot.is_local:
		var sc: Dictionary = cfg.get("sound", {})
		var key: String = str(sc.get("hit", ""))
		if key != "" and AudioDirector.has_sound(key):
			AudioDirector.play_2d(key, float(sc.get("hit_db", 0.0)))
	flight.hurt(amount, part)


func _send_net(at: Vector3) -> void:
	if Net.session == null or not Net.is_online() or not Net.session.has_method(&"local_explosion"):
		return
	var sc: Dictionary = cfg.get("sound", {})
	Net.session.call(&"local_explosion", at, float(_net.get("radius", 1.0)), str(sc.get("burst", "")), float(_net.get("db", -3.0)), str(_net.get("kind", "")))


## The muzzle of one of the fire_from batteries nearest `p` (chosen at random among them).
func _pick_battery(p: Vector3) -> Vector3:
	if batteries.is_empty():
		var away: Vector2 = Vector2(p.x - _center.x, p.z - _center.y).normalized() * 1300.0
		return Vector3(_center.x + away.x, 2.0, _center.y + away.y)
	var k: int = clampi(int((cfg.get("batteries", {}) as Dictionary).get("fire_from", 3)), 1, 3)
	var b0: int = -1
	var b1: int = -1
	var b2: int = -1
	var d0: float = INF
	var d1: float = INF
	var d2: float = INF
	for i: int in batteries.size():
		var d: float = Vector2(batteries[i].x - p.x, batteries[i].z - p.z).length_squared()
		if d < d0:
			b2 = b1
			d2 = d1
			b1 = b0
			d1 = d0
			b0 = i
			d0 = d
		elif d < d1:
			b2 = b1
			d2 = d1
			b1 = i
			d1 = d
		elif d < d2:
			b2 = i
			d2 = d
	var pick: int = rng.randi_range(0, k - 1)
	var idx: int = b0
	if pick == 1 and b1 >= 0:
		idx = b1
	elif pick == 2 and b2 >= 0:
		idx = b2
	return batteries[idx]


func _rand_dir() -> Vector3:
	for n: int in 8:
		var v: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		var l: float = v.length()
		if l > 0.1 and l <= 1.0:
			return v / l
	return Vector3.UP


## The HUD line (JetFlight._warnings' boundary line reads the flight's meta "flak_warn"): recomposed only when the
## bearing home, the side or the case changes.
func _update_warn() -> void:
	var p: Vector3 = flight.s.pos
	var to_c: Vector3 = Vector3(_center.x - p.x, 0.0, _center.y - p.z)
	var fwd: Vector3 = Vector3(flight.s.fwd().x, 0.0, flight.s.fwd().z)
	var brg: int = int(round(bearing_of(to_c))) % 360
	var left: bool = fwd.cross(to_c).y > 0.0
	var case_n: int = 0 if flight.easy == null else 1
	if homing:
		case_n = 2 if flight.easy == null else 1
	var key: int = case_n * 1000 + (brg * 2 + (1 if left else 0)) * (1 if case_n == 0 else 0)
	if key == _warn_key and flight.has_meta(&"flak_warn"):
		return
	_warn_key = key
	match case_n:
		1:
			warn_text = str(_hud.get("warn_easy", "FLAK: TURNING HOME"))
		2:
			warn_text = str(_hud.get("warn_home", "FLAK: KEEP HEADING HOME"))
		_:
			warn_text = str(_hud.get("warn", "FLAK: TURN BACK, HOME %03d %s")) % [brg, str(_hud.get("left" if left else "right", "LEFT" if left else "RIGHT"))]
	flight.set_meta(&"flak_warn", warn_text)


## Clocks and counters back to a fresh flight's (smokes and tools that reuse one flight); shells in the air are dropped.
func reset() -> void:
	stage = Stage.NONE
	out_t = 0.0
	aim_t = 0.0
	home_t = 0.0
	clock = 0.0
	homing = false
	turning_back = false
	_home_ang = -1.0
	quiet = ""
	opened = false
	quiet_ticks = 0
	bursts = 0
	aimed_bursts = 0
	hits = 0
	escaped = 0
	damage = 0.0
	first_burst_t = -1.0
	first_hit_t = -1.0
	last_burst_t = -1.0
	hold = ""
	holds = 0
	_hold_until = -1.0
	_hold_poll = 0.0
	max_live_shells = 0
	shake = 0.0
	_acc = 1.0
	_sh_t.fill(-1.0)
	_sh_hit.fill(0)


## One line for the logs and the note.
func summary() -> String:
	return "stage %s r %.0f out %.1f s aimed %.1f s | bursts %d (aimed %d) hits %d escaped %d damage %.1f | first burst %.1f s first hit %.1f s | holds %d%s | quiet %d ticks%s" % [
		STAGE_NAMES[stage], radius, out_t, aim_t, bursts, aimed_bursts, hits, escaped, damage, first_burst_t, first_hit_t, holds, (" (holding: %s)" % hold) if hold != "" else "", quiet_ticks, (" (%s)" % quiet) if quiet != "" else ""]
