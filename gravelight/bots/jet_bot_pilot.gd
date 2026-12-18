class_name JetBotPilot
extends RefCounted
## UPDATE 27b (T-377, the owner: "make bot mode work in tank and plane"): bot mode (PlayerBot, F6) flying the Ho 229.
## PlayerBot ticks it before the flight's own physics frame and puts what tick() returns into JetFlight.input_override,
## the door the tests and the scripted pilots use; it adds no other way into the flight. It flies by pointing: `aim` (a
## world direction) goes through the flight's instructor, which flies it on every assist level (Easy's own pointing, the
## Assisted and Direct instructor), inside the level's G and angle-of-attack limits and above its floor. Numbers:
## data/gravelight/vehicle_bots.json "jet" (its _doc has the rules in full).
##
## The states (state_name, for the HUD tag and the tests):
##   WAIT      switched on in the last seconds of a landing: the stick stays the human's (tick() returns null) until the
##             roll-out; never undoes the gear or flaps the level's assist owns
##   TAKEOFF   on the strip: full throttle, the nose asked up; CLIMB to the patrol height
##   FIGHT     the hostile air target nearest the nose (JetTargets: the demons, the airship's exposed parts): the
##             gunsight's lead marker, the cannon inside fire_deg, one Irrlicht on a solid lock
##   BOMB / STRAFE  the thickest pack of the dead, never within the safety radius of a friendly
##   PATROL    a circle round the bounds' centre
##   HOME / LAND / ROLLOUT  fuel, health, ammunition or nothing left to do: to the approach, the auto-land (or the same
##             approach flown here where the level has no auto-land), the roll-out
## Every tick, before any of that: the ground (its own floor; with T-374's JetGcas it only ever climbs with it), the
## bounds (well inside JetRules' warning ring: T-375 owns past it) and the ceiling.

enum St { WAIT, TAKEOFF, CLIMB, PATROL, FIGHT, BOMB, STRAFE, HOME, LAND, ROLLOUT, DONE }
const GATE_WHY: PackedStringArray = ["met", "off the line", "off the heading", "off the glide path", "off the speed"]
const NAMES: PackedStringArray = ["wait", "take-off", "climb", "patrol", "fight", "bomb run", "strafing", "home", "landing", "roll-out", "done"]

var f: JetFlight = null
var cfg: Dictionary = {}
var state: int = St.TAKEOFF
var state_name: String:
	get:
		return NAMES[state]
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## What it did (tests, the probe, the note).
var target: Node = null                 # the air target it is fighting
var pack: Dictionary = {}               # {pos, n}: the thickest pack of the dead it knows of ({} = none)
var test_pack: Variant = null           # tests: a fixed pack ({pos, n}) instead of the director's dead
var home_why: String = ""
var shots_ticks: int = 0                # ticks it held the trigger
var bombs_released: int = 0
var missiles_fired: int = 0
var held_for_safety: int = 0            # bomb releases and strafing bursts it held because a friendly was near
var go_rounds: int = 0                 # landings it gave up because the touchdown would be past the strip's last third
var bomb_misses: int = 0               # bomb runs that reached the pack off its line (round again, no bomb)
var floor_ticks: int = 0                # ticks its own floor lifted the aim
var bounds_ticks: int = 0               # ticks the bounds' inner ring turned it
var gcas_seen: bool = false             # T-374's ground avoidance was there (and was obeyed)
var autoland_tries: int = 0
var own_approach: bool = false          # flying JetAutoland's approach itself (Direct, or the key refused)

var _bc: Dictionary = {}
var _al: Dictionary = {}
var _bombs_cfg: Dictionary = {}
var _cannon: Dictionary = {}
var _dir: ZombieDirector = null
var _tree: SceneTree = null
var _aim_f: Vector3 = Vector3.ZERO      # the lagged aim
var _wander: Vector3 = Vector3.ZERO
var _scan_t: float = 0.0
var _pack_t: float = 0.0
var _friends: PackedVector3Array = PackedVector3Array()
var _missiled: Dictionary = {}          # target instance id -> true
var _idle_t: float = 0.0
var _takeoff_head: Vector3 = Vector3.ZERO
var _ext: bool = false                  # BOMB / STRAFE: extending away before the next pass
var _run_t: float = 0.0
var _land_st: Dictionary = {}           # JetAutoland.fly's memory (own approach)
var _end: int = -1
var _entry: Vector3 = Vector3.ZERO       # HOME: the approach entry on the chosen end's extended line
var _at_entry: bool = false             # HOME: reached the entry, turned for the threshold
var _retry_t: float = 0.0
var _home_t: float = 0.0
var leg: int = 0                        # HOME's pattern: 0 to the downwind, 1 the downwind, 2 the turn and the final
var patterns: int = 0                   # gates missed (each flies the pattern again)
var gate_last: int = -1                 # the last gate_code on the final (0 met)
var _side: float = 1.0
var _ip_back: float = 0.0
var _thr: Vector3 = Vector3.ZERO
var _rdir: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
var _strip_y: float = 0.0
var _weapon_set: bool = false

static var _gcas_script: Variant = null  # JetControlsMod's script once looked up (false: not in this build)


func _init(flight: JetFlight, seed_n: int = 0) -> void:
	f = flight
	cfg = GLData.table("vehicle_bots").get("jet", {})
	var jt: Dictionary = GLData.table("jet")
	_bc = jt.get("bounds", {})
	_bombs_cfg = jt.get("bombs", {})
	_cannon = jt.get("cannon", {})
	_al = GLData.table("jet_landing").get("autoland", {})
	if seed_n != 0:
		rng.seed = seed_n
	else:
		rng.randomize()
	if f != null and is_instance_valid(f) and f.is_inside_tree():
		_tree = f.get_tree()
		_dir = _tree.get_first_node_in_group(&"director") as ZombieDirector
	state = initial_state(f)
	_aim_f = f.aim_dir if f != null else Vector3.FORWARD


## Pure: the state a pilot switched on now starts in. In the air low with the gear down near the field (a landing's
## last seconds) it waits for the roll-out; the auto-land already flying it: landing (hands off); on the wheels
## after a touchdown: the roll-out; else the take-off or the climb.
static func initial_state(fl: JetFlight) -> int:
	if fl == null or not is_instance_valid(fl):
		return St.DONE
	var c: Dictionary = GLData.table("vehicle_bots").get("jet", {})
	match fl.phase:
		JetFlight.Phase.ROLL:
			return St.TAKEOFF
		JetFlight.Phase.ROLLOUT:
			return St.ROLLOUT
		JetFlight.Phase.AIR:
			var lm: Object = JetMods.find(fl, &"JetLandingMod")
			if lm != null and bool(lm.get(&"engaged")):
				return St.LAND
			var c0: Vector3 = fl.strip.get("center", fl.s.pos)
			if fl.s.gear_down and fl.agl < float(c.get("wait_agl_m", 40.0)) and fl.s.vel.y <= 0.5 \
					and Vector2(fl.s.pos.x - c0.x, fl.s.pos.z - c0.z).length() < float(c.get("wait_near_m", 700.0)):
				return St.WAIT
			return St.CLIMB if fl.agl < float(c.get("patrol_agl_m", 220.0)) * 0.5 else St.PATROL
	return St.DONE


func n(key: String, def: float) -> float:
	return float(cfg.get(key, def))


# ================================================================== the tick

## One tick: the input for JetFlight.input_override, or null to leave the stick to the human (WAIT, DONE).
func tick(delta: float) -> Variant:
	if f == null or not is_instance_valid(f) or f.phase == JetFlight.Phase.DONE or f.phase == JetFlight.Phase.PILOTLESS:
		state = St.DONE
		return null
	_scan_t -= delta
	_pack_t -= delta
	_retry_t = maxf(0.0, _retry_t - delta)
	if _scan_t <= 0.0:
		_scan_t = n("scan_s", 0.25)
		_scan_air()
	if _pack_t <= 0.0:
		_pack_t = n("pack_scan_s", 1.0)
		_scan_ground()
	match f.phase:
		JetFlight.Phase.ROLL:
			if state != St.WAIT:
				state = St.TAKEOFF
			return null if state == St.WAIT else _takeoff()
		JetFlight.Phase.ROLLOUT:
			state = St.ROLLOUT
			return _rollout()
	# in the air
	if state == St.WAIT:
		if f.agl < n("wait_agl_m", 40.0) * 2.0 and f.s.vel.y < 3.0:
			return null
		state = St.CLIMB   # (the landing was given up: climbing away, the pilot takes it from here)
	if state == St.TAKEOFF:
		state = St.CLIMB
	if state != St.HOME and state != St.LAND:
		var why: String = home_reason()
		if why != "":
			home_why = why
			state = St.HOME
			_home_t = 0.0
	if state == St.LAND or state == St.HOME:
		_home_t += delta
		return _home(delta)
	# the work: a fight first, then the ground, else the patrol
	var ov: Dictionary
	if state == St.CLIMB:
		ov = _climb()
		if f.agl >= n("patrol_agl_m", 220.0) * 0.8:
			state = St.PATROL
	elif target != null and JetTargets.alive(target):
		state = St.FIGHT
		_idle_t = 0.0
		ov = _fight(delta)
	elif not pack.is_empty() and (f.bombs > 0 or f.ammo >= int(n("strafe_min_ammo", 80))):
		state = St.BOMB if f.bombs > 0 else St.STRAFE
		_idle_t = 0.0
		ov = _bomb(delta) if f.bombs > 0 else _strafe(delta)
	else:
		state = St.PATROL
		_idle_t += delta
		_ext = false
		ov = _patrol()
	_safety(ov)
	if f.easy == null and not f.auto_gear and f.s.gear_down and f.agl > 25.0 and f.s.vel.y > 1.0:
		ov["gear_set"] = false   # (Direct: no assist works the gear; the pilot raises it after the climb-out)
	return ov


## Why it should go home now ("" = not yet): fuel, the airframe, nothing left to shoot with, or nothing to do.
func home_reason() -> String:
	if f.s.fuel < n("home_fuel", 40.0):
		return "fuel"
	if f.health < n("home_health", 40.0):
		return "airframe"
	var ws: Object = JetMods.find(f, &"JetWeapons")
	var missiles: int = int(ws.get(&"missiles")) if ws != null else 0
	if f.ammo < int(n("home_ammo", 40)) and f.bombs <= 0 and missiles <= 0:
		return "ammunition"
	if f.airborne_t > n("min_air_s", 60.0) and _idle_t > n("idle_home_s", 75.0):
		return "work done"
	return ""


# ================================================================== the ground under it, the bounds, the ceiling

## The rules every aim obeys, in this order: the ground, the bounds' inner ring, the ceiling. Never pushes the nose
## down for the ground; with T-374's JetGcas pulling up it only climbs with it.
func _safety(ov: Dictionary) -> void:
	if not ov.has("aim"):
		return
	var aim: Vector3 = (ov["aim"] as Vector3).normalized()
	var low: float = low_ahead()
	var g: Object = gcas_of(f)
	var gcas_on: bool = false
	if g != null:
		gcas_seen = true
		for k: StringName in [&"active", &"engaged", &"pulling"]:
			if g.get(k) != null and bool(g.get(k)):
				gcas_on = true
	var climb: float = n("floor_climb", 0.3)
	if low < n("floor_agl_m", 70.0) or gcas_on:
		if aim.y < climb:
			floor_ticks += 1
			aim = Vector3(aim.x, climb, aim.z).normalized()
	if state != St.LAND:
		# (judged where it will be bounds_look_s on: a turn at speed takes room; going home, where it is now and only
		# home_margin_m inside turn_m: the pattern's initial point lies out past the warning ring)
		var home: bool = state == St.HOME
		var ahead: Vector3 = f.s.pos if home else f.s.pos + Vector3(f.s.vel.x, 0.0, f.s.vel.z) * n("bounds_look_s", 6.0)
		var margin: float = n("home_margin_m", 40.0) - (float(_bc.get("turn_m", 900.0)) - float(_bc.get("warn_m", 800.0))) if home else n("inner_margin_m", 220.0)
		var turned: Vector3 = inside_bounds(ahead, aim, _bc, margin, f.s.vel)
		if turned != aim:
			bounds_ticks += 1
			aim = turned
	if f.agl > n("ceiling_agl_m", 400.0) and aim.y > 0.0:
		aim = Vector3(aim.x, minf(aim.y, -0.05), aim.z).normalized()
	if f.s.speed < n("min_speed_mps", 62.0) and aim.y > 0.0 and low >= n("floor_agl_m", 70.0):
		aim = Vector3(aim.x, minf(aim.y, -0.03), aim.z).normalized()   # (slow: unload, get the speed back before any climb)
	ov["aim"] = turn_limited(aim, f.s.vel, deg_to_rad(n("turn_max_deg", 60.0)))


## Pure: an aim no more than `lim` (radians) off the flat heading of `vel`, its pitch kept. The instructor flies an
## aim behind the wing by pulling straight through (a loop, the speed gone at the top); a limited one it banks for.
static func turn_limited(aim: Vector3, vel: Vector3, lim: float) -> Vector3:
	var vh: Vector3 = Vector3(vel.x, 0.0, vel.z)
	var ah: Vector3 = Vector3(aim.x, 0.0, aim.z)
	if vh.length() < 5.0 or ah.length() < 0.01:
		return aim
	vh = vh.normalized()
	var ang: float = vh.signed_angle_to(ah.normalized(), Vector3.UP)
	if absf(ang) <= lim:
		return aim
	var h: Vector3 = vh.rotated(Vector3.UP, signf(ang) * lim)
	var p: float = asin(clampf(aim.normalized().y, -1.0, 1.0))
	return (h * cos(p) + Vector3.UP * sin(p)).normalized()


## The least height over the ground here and 1..floor_look_s seconds on along the path (the heightfield, where there
## is one; else the flight's own agl).
func low_ahead() -> float:
	var low: float = f.agl
	if _tree == null:
		return low
	var here: float = JetHub.terrain_height(_tree, f.s.pos.x, f.s.pos.z)
	if not is_finite(here):
		return low
	for k: int in maxi(1, int(n("floor_look_s", 3))):
		var at: Vector3 = f.s.pos + Vector3(f.s.vel.x, 0.0, f.s.vel.z) * float(k + 1)
		var h: float = JetHub.terrain_height(_tree, at.x, at.z)
		if is_finite(h):
			low = minf(low, f.s.pos.y - h)
	return low


## Pure: the aim kept inside the bounds' warning ring less `margin`: outside that inner ring, an aim that does not
## already head back is turned for the centre (level heading, the aim's own climb kept).
static func inside_bounds(pos: Vector3, aim: Vector3, bc: Dictionary, margin: float, vel: Vector3 = Vector3.ZERO) -> Vector3:
	var c: Array = bc.get("center", [12.0, 20.0])
	var to_c: Vector3 = Vector3(float(c[0]) - pos.x, 0.0, float(c[1]) - pos.z)
	var r: float = to_c.length()
	var inner: float = float(bc.get("warn_m", 800.0)) - margin
	if r <= inner or r < 1.0:
		return aim
	var flat: Vector3 = Vector3(aim.x, 0.0, aim.z)
	var fv: Vector3 = Vector3(vel.x, 0.0, vel.z)
	var going_in: bool = fv.length() < 1.0 or fv.normalized().dot(to_c / r) > 0.3
	if going_in and flat.length() > 0.01 and flat.normalized().dot(to_c / r) > 0.5:
		return aim   # (already heading back in, and so is the jet)
	var h: Vector3 = to_c / r
	return Vector3(h.x, aim.y, h.z).normalized()


## T-374's JetGcas for this flight (null when that section is not in this build, or it has none).
static func gcas_of(fl: JetFlight) -> Object:
	if _gcas_script == null:
		_gcas_script = false   # (looked up once: the class list is not read per tick)
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if str(c.get("class", "")) == "JetControlsMod":
				var sc: Variant = load(str(c.get("path", "")))
				if sc is Script:
					for m: Dictionary in (sc as Script).get_script_method_list():
						if str(m.get("name", "")) == "gcas_of":
							_gcas_script = sc
				break
	if not (_gcas_script is Script):
		return null
	var v: Variant = (_gcas_script as Script).call(&"gcas_of", fl)   # (a static func, called on its script)
	return v as Object if v is Object else null


# ================================================================== what it sees

func _scan_air() -> void:
	if _tree == null:
		return
	var nose: Vector3 = f.s.fwd()
	var best: Node = null
	var best_ang: float = INF
	var near: Node = null
	var near_d: float = INF
	var reach: float = n("engage_m", 900.0)
	for t: Variant in JetTargets.all_with(_tree, f.demons):
		var d: Dictionary = JetTargets.info(t)
		if not bool(d["hostile"]) or not bool(d["air"]):
			continue
		var dv: Vector3 = (d["pos"] as Vector3) - f.s.pos
		var dist: float = dv.length()
		if dist > reach:
			continue
		var ang: float = nose.angle_to(dv)
		if ang < PI * 0.5 and ang < best_ang:
			best_ang = ang
			best = t
		if dist < near_d:
			near_d = dist
			near = t
	var pick: Node = best if best != null else near
	if pick != target:
		_aim_f = f.aim_dir
	target = pick


## The friendlies' places and the thickest pack of the dead (every pack_scan_s).
func _scan_ground() -> void:
	_friends = friend_points(_tree, f.pilot)
	pack = {}
	if test_pack is Dictionary:
		pack = test_pack
		return
	if _dir == null or not is_instance_valid(_dir):
		return
	var pts: PackedVector3Array = PackedVector3Array()
	for z: Zombie in _dir.active_zombies():
		if z.is_active() and z.state != Zombie.State.EMERGE and z.state != Zombie.State.DEAD:
			pts.append(z.global_position)
	pack = thickest(pts, n("pack_r_m", 12.0), int(n("pack_min", 4)))


## Every friendly body's place: players (the pilot left out), bots, companions (Jakub among them), survivors.
static func friend_points(tree: SceneTree, except: Node) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if tree == null:
		return out
	var seen: Dictionary = {}
	for g: StringName in [&"players", &"bots", &"companions", &"jakub_companion", &"extra_people"]:
		for nd: Node in tree.get_nodes_in_group(g):
			if nd == except or not (nd is Node3D) or seen.has(nd.get_instance_id()):
				continue
			if nd is Player and (nd as Player).spectating:
				continue
			seen[nd.get_instance_id()] = true
			out.append((nd as Node3D).global_position)
	return out


## Pure: the thickest pack among `pts`: the point with the most others within `r`, their mean as the centre.
## {pos, n} or {} when no pack reaches `min_n`.
static func thickest(pts: PackedVector3Array, r: float, min_n: int) -> Dictionary:
	var best_n: int = 0
	var best_c: Vector3 = Vector3.ZERO
	var r2: float = r * r
	for i: int in pts.size():
		var c: Vector3 = Vector3.ZERO
		var k: int = 0
		for j: int in pts.size():
			var d: Vector3 = pts[j] - pts[i]
			if d.x * d.x + d.z * d.z <= r2:
				c += pts[j]
				k += 1
		if k > best_n:
			best_n = k
			best_c = c / float(k)
	if best_n < min_n:
		return {}
	return {"pos": best_c, "n": best_n}


## Pure: may a bomb burst at `at`? No friendly within `safety`.
static func bomb_safe(at: Vector3, friends: PackedVector3Array, safety: float) -> bool:
	for p: Vector3 in friends:
		if p.distance_to(at) < safety:
			return false
	return true


## Pure: may the cannon rake the ground at `at`, the run coming along `dir` (flat)? No friendly within `safety` of the
## strip of ground from `back` metres short of it to `past` metres beyond (the rounds walk along the run).
static func strafe_safe(at: Vector3, dir: Vector3, friends: PackedVector3Array, safety: float, back: float, past: float) -> bool:
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	var a: Vector3 = at - d * back
	var b: Vector3 = at + d * past
	for p: Vector3 in friends:
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(p.x, at.y, p.z), a, b)
		if Vector2(q.x - p.x, q.z - p.z).length() < safety:
			return false
	return true


# ================================================================== flying

## The lever that holds `speed` on a path climbing `vy` m/s (JetTestPilot's law); none on Easy (its assist works it).
func _lever(speed: float, vy: float) -> float:
	var v: float = maxf(20.0, f.s.speed)
	return clampf(0.22 + speed / 240.0 + (speed - v) * 0.07 + vy / v * 2.2 + (absf(f.s.g_load) - 1.0) * 0.12, 0.0, 1.0)


## The aim for a path on heading `head` climbing at `vy` m/s (the path's angle plus the wing's angle of attack).
func _path_aim(head: Vector3, vy: float) -> Vector3:
	var v: float = maxf(20.0, f.s.speed)
	var gamma: float = asin(clampf(vy / v, -0.7, 0.7))
	var h: Vector3 = Vector3(head.x, 0.0, head.z)
	h = h.normalized() if h.length() > 0.01 else Vector3(f.s.fwd().x, 0.0, f.s.fwd().z).normalized()
	var a: Vector2 = JetInstructor.angles_of(h)
	# the nose for that path: the path angle plus the angle of attack that carries it at this speed (from the flight
	# model, not the measured alpha: that would feed back, the nose up raising the alpha raising the aim, into a loop),
	# plus a bounded correction on the path actually flown
	var gamma_now: float = asin(clampf(f.s.vel.y / v, -1.0, 1.0))
	var alpha: float = FlightModel.alpha_for_g(cos(gamma), v, f.s.flap_pos, FlightModel.lift_mult(f.s, f.fm), f.fm)
	alpha = clampf(alpha, -3.0, FlightModel.crit_alpha(f.s.flap_pos, f.fm) - 2.0)
	var step: float = deg_to_rad(n("path_step_deg", 6.0))
	var lim: float = deg_to_rad(n("pitch_max_deg", 25.0))
	var pitch: float = clampf(gamma + deg_to_rad(alpha) + clampf((gamma - gamma_now) * n("path_gain", 0.5), -step, step), -lim, lim)
	return JetInstructor.dir_of(a.x, pitch)


## The input dictionary for `aim` with the lever for `speed` (the lever left out on Easy).
func _with(aim: Vector3, speed: float, vy: float = 0.0) -> Dictionary:
	var d: Dictionary = {"aim": aim}
	if f.easy == null:
		d["throttle_set"] = _lever(speed, vy)
	return d


## Holds `alt` over the ground on heading `head` at `speed`.
func _cruise(head: Vector3, alt: float, speed: float) -> Dictionary:
	var vy: float = clampf((alt - f.agl) * 0.25, -n("descent_mps", 18.0), 14.0)
	return _with(_path_aim(head, vy), speed, vy)


## The pilot's hand on the aim: an exact first-order lag (lag_s) and a bounded wander (wander_deg).
func _hand(want: Vector3, delta: float) -> Vector3:
	if _aim_f.length() < 0.5:
		_aim_f = want
	var lag: float = maxf(0.001, n("lag_s", 0.2))
	_aim_f = _aim_f.slerp(want, 1.0 - exp(-delta / lag)).normalized()
	var wd: float = deg_to_rad(n("wander_deg", 1.0))
	_wander += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * wd * delta * 4.0
	_wander = _wander.limit_length(wd)
	return (_aim_f + _wander).normalized()


func _takeoff() -> Dictionary:
	if _takeoff_head == Vector3.ZERO or f.s.speed < 1.0:
		_takeoff_head = Vector3(f.s.fwd().x, 0.0, f.s.fwd().z).normalized()
	var a: Vector2 = JetInstructor.angles_of(_takeoff_head)
	var aim: Vector3 = JetInstructor.dir_of(a.x, deg_to_rad(n("takeoff_pitch_deg", 12.0)))
	if f.easy != null:
		return {"aim": aim, "throttle": 1.0}   # (Easy: the throttle key held, as a new player does; its assist does the rest)
	return {"aim": aim, "throttle_set": 1.0}


func _climb() -> Dictionary:
	var head: Vector3 = _takeoff_head if _takeoff_head != Vector3.ZERO else f.s.fwd()
	var vy: float = n("climb_vy", 9.0)
	return _with(_path_aim(head, vy), n("cruise_mps", 95.0) * 0.9, vy)


func _patrol() -> Dictionary:
	# a circle round the bounds' centre, the way the jet already turns
	var c: Array = _bc.get("center", [12.0, 20.0])
	var cen: Vector3 = Vector3(float(c[0]), 0.0, float(c[1]))
	var rel: Vector3 = Vector3(f.s.pos.x, 0.0, f.s.pos.z) - cen
	var r: float = n("patrol_r_m", 420.0)
	if rel.length() < 1.0:
		rel = Vector3(r, 0.0, 0.0)
	var side: float = signf(rel.cross(Vector3(f.s.vel.x, 0.0, f.s.vel.z)).y)
	if side == 0.0:
		side = 1.0
	var tangent: Vector3 = Vector3.UP.cross(rel.normalized()) * -side
	var radial: Vector3 = -rel.normalized() * clampf((rel.length() - r) / r, -0.6, 0.6)
	return _cruise((tangent + radial).normalized(), n("patrol_agl_m", 220.0), n("cruise_mps", 95.0))


func _fight(delta: float) -> Dictionary:
	var d: Dictionary = JetTargets.info(target)
	var want_p: Vector3 = d["pos"]
	for l: Dictionary in f.guns().leads(f.xf_now(), f.s.velocity()):
		if l["target"] == target:
			want_p = l["aim"]
	var want: Vector3 = (want_p - f.s.pos).normalized()
	var up_lim: float = deg_to_rad(n("pitch_max_deg", 25.0))
	if asin(clampf(want.y, -1.0, 1.0)) > up_lim:
		# (a target high above: climb no steeper than pitch_max_deg toward it, never hang the jet on its nose)
		var wf: Vector3 = Vector3(want.x, 0.0, want.z)
		wf = wf.normalized() if wf.length() > 0.01 else Vector3(f.s.fwd().x, 0.0, f.s.fwd().z).normalized()
		want = (wf * cos(up_lim) + Vector3.UP * sin(up_lim)).normalized()
	var aim: Vector3 = _hand(want, delta)
	var ov: Dictionary = _with(aim, n("fight_mps", 100.0), 0.0)
	if f.s.speed < n("min_speed_mps", 62.0) + n("fight_energy_mps", 8.0) or (f.agl > n("ceiling_agl_m", 400.0) and want.y > 0.0):
		# out of energy or over the ceiling with the target above: no chase up; turn toward it level and get the speed back
		ov = _cruise(Vector3(want.x, 0.0, want.z), minf(f.agl, n("patrol_agl_m", 220.0)), n("fight_mps", 100.0))
	var off: float = rad_to_deg(f.s.fwd().angle_to(want))
	var dist: float = (d["pos"] as Vector3).distance_to(f.s.pos)
	if f.ammo > 0 and off < n("fire_deg", 3.0) and dist < float(_cannon.get("range_m", 600.0)) * n("fire_range_frac", 0.9):
		ov["fire"] = true
		shots_ticks += 1
	# one Irrlicht on a solid lock, one per target
	var ws: Object = JetMods.find(f, &"JetWeapons")
	if ws != null and bool(cfg.get("missile", true)):
		if not _weapon_set:
			ov["weapon_set"] = 0
			_weapon_set = true
		var lk: Object = ws.get(&"lock")
		if lk != null and bool(lk.get(&"locked")) and lk.get(&"target") != null and is_instance_valid(lk.get(&"target")) \
				and int(ws.get(&"missiles")) > 0:
			var lid: int = (lk.get(&"target") as Node).get_instance_id()
			if not _missiled.has(lid):
				_missiled[lid] = true
				ov["missile"] = true
				missiles_fired += 1
	return ov


func _bomb(delta: float) -> Dictionary:
	var at: Vector3 = pack["pos"]
	var flat_d: float = Vector2(at.x - f.s.pos.x, at.z - f.s.pos.z).length()
	var to: Vector3 = Vector3(at.x - f.s.pos.x, 0.0, at.z - f.s.pos.z)
	var ahead: bool = to.normalized().dot(Vector3(f.s.fwd().x, 0.0, f.s.fwd().z).normalized()) > 0.0
	if _ext:
		# extending away after a pass (or from too close), then round again
		if flat_d > n("bomb_run_m", 900.0) * 0.5:
			_ext = false
		return _cruise(f.s.fwd(), n("bomb_agl_m", 110.0), n("bomb_mps", 85.0))
	if not ahead and flat_d < 250.0:
		_ext = true
		return _cruise(f.s.fwd(), n("bomb_agl_m", 110.0), n("bomb_mps", 85.0))
	var high: float = f.agl - n("bomb_agl_m", 110.0)
	if high > 40.0 and flat_d < high * 6.0 + 250.0:
		# too high to come down on it in the room left: a wide circle round the pack while it comes down
		var rel: Vector3 = Vector3(f.s.pos.x - at.x, 0.0, f.s.pos.z - at.z)
		var tan: Vector3 = Vector3.UP.cross(rel.normalized())
		var out: Vector3 = rel.normalized() * clampf((650.0 - flat_d) / 650.0, -0.5, 0.8)
		return _cruise((tan + out).normalized(), n("bomb_agl_m", 110.0), n("bomb_mps", 85.0))
	var ov: Dictionary = _cruise(_hand(to.normalized(), delta), n("bomb_agl_m", 110.0), n("bomb_mps", 85.0))
	if flat_d < n("bomb_run_m", 900.0) * 0.5:
		var from: Vector3 = f.xf_now() * JetFlight.BOMB_DROP_POINT
		var hit: Array = JetRules.bomb_impact(from, f.s.velocity(), at.y, JetFlight.JetBomb.G, float(_bombs_cfg.get("drag", 0.02)))
		var imp: Vector3 = hit[0]
		var trk: Vector3 = Vector3(f.s.vel.x, 0.0, f.s.vel.z).normalized()
		var rel: Vector3 = Vector3(imp.x - at.x, 0.0, imp.z - at.z)
		# the moment the impact point reaches the pack (no more than bomb_release_m short of it): on line within
		# bomb_cross_m it goes, else round again
		if rel.dot(trk) > -n("bomb_release_m", 8.0):
			_friends = friend_points(_tree,f.pilot)
			if absf(rel.dot(trk.cross(Vector3.UP))) > n("bomb_cross_m", 6.0):
				bomb_misses += 1
			elif bomb_safe(imp, _friends, n("safety_m", 35.0)) and bomb_safe(at, _friends, n("safety_m", 35.0)):
				ov["bomb"] = true
				bombs_released += 1
			else:
				held_for_safety += 1
			_ext = true
	return ov


func _strafe(delta: float) -> Dictionary:
	var at: Vector3 = pack["pos"]
	var to3: Vector3 = at - f.s.pos
	var flat_d: float = Vector2(to3.x, to3.z).length()
	var to: Vector3 = Vector3(to3.x, 0.0, to3.z)
	if _ext:
		if flat_d > 650.0 and f.agl > n("strafe_start_agl_m", 170.0) - 30.0:
			_ext = false
			_run_t = 0.0
		var away: Vector3 = f.s.fwd() if flat_d > 200.0 else -to.normalized()
		return _cruise(away, n("strafe_start_agl_m", 170.0), n("cruise_mps", 95.0))
	var dep: float = rad_to_deg(atan2(-to3.y, flat_d))   # degrees below the horizon
	if dep < n("strafe_dive_deg", 22.0) - 4.0 or (_run_t <= 0.0 and flat_d > n("strafe_range_m", 520.0) * 1.8):
		# the approach: level at the start height, toward the pack until it sits low enough for the dive
		_run_t = 0.0
		return _cruise(_hand(to.normalized(), delta), n("strafe_start_agl_m", 170.0), n("cruise_mps", 95.0))
	# the dive
	_run_t += delta
	if f.agl < n("strafe_pull_agl_m", 75.0) or _run_t > n("strafe_run_s", 9.0) or dep > n("strafe_dive_deg", 22.0) + 15.0:
		_ext = true
		return _cruise(f.s.fwd(), n("strafe_start_agl_m", 170.0), n("cruise_mps", 95.0))
	var want: Vector3 = to3.normalized()
	var ov: Dictionary = _with(_hand(want, delta), n("cruise_mps", 95.0), -10.0)
	var off: float = rad_to_deg(f.s.fwd().angle_to(want))
	if off < n("fire_deg", 3.0) * 1.5 and to3.length() < n("strafe_range_m", 520.0) and f.ammo > 0:
		_friends = friend_points(_tree,f.pilot)
		if strafe_safe(at, to, _friends, n("strafe_safety_m", 22.0), n("lane_back_m", 60.0), n("lane_past_m", 30.0)):
			ov["fire"] = true
			shots_ticks += 1
		else:
			held_for_safety += 1
	return ov


# ================================================================== home

## Pure: how far down the strip from end `e`'s threshold (metres along its direction) a jet at `pos` with `vel`,
## `agl` over the ground, touches down if it keeps its sink (INF-free: -INF when it is not sinking).
static func touchdown_along(pos: Vector3, vel: Vector3, agl: float, e: Dictionary) -> float:
	if vel.y > -0.5:
		return -INF
	var t: float = maxf(0.0, agl) / -vel.y
	var at: Vector3 = pos + Vector3(vel.x, 0.0, vel.z) * t
	var thr: Vector3 = e["thr"]
	return Vector3(at.x - thr.x, 0.0, at.z - thr.z).dot(e["dir"])


## The approach entry for end `i`: entry_back_m out along its extended line, pulled in to stay inside the bounds.
func _entry_for(i: int) -> Vector3:
	var ends: Array = JetAutoland.ends(f.strip)
	var e: Dictionary = ends[clampi(i, 0, ends.size() - 1)]
	var c: Array = _bc.get("center", [12.0, 20.0])
	var inner: float = float(_bc.get("warn_m", 800.0)) - n("inner_margin_m", 220.0) * 0.5
	var back: float = n("entry_back_m", 450.0)
	var p: Vector3 = (e["thr"] as Vector3) - (e["dir"] as Vector3) * back
	while back > 200.0 and Vector2(p.x - float(c[0]), p.z - float(c[1])).length() > inner:
		back -= 25.0
		p = (e["thr"] as Vector3) - (e["dir"] as Vector3) * back
	return p


func _home(delta: float) -> Dictionary:
	var lm: Object = JetMods.find(f, &"JetLandingMod")
	if state == St.LAND:
		var auto_flies: bool = not own_approach and lm != null and bool(lm.get(&"engaged"))
		if (auto_flies or own_approach) and not f.s.on_ground:
			var le: Dictionary = JetAutoland.ends(f.strip)[clampi(_end, 0, 1)]
			var td: float = touchdown_along(f.s.pos, f.s.vel, f.agl, le)
			var back: float = -Vector3(f.s.pos.x - le["thr"].x, 0.0, f.s.pos.z - le["thr"].z).dot(le["dir"])
			var length: float = float(f.strip.get("length", 110.0))
			if f.agl > n("go_round_min_agl_m", 2.0) and f.agl < n("go_round_agl_m", 90.0) and back < n("go_round_back_m", 250.0) 					and td > length * n("go_round_frac", 0.667) and f.s.fuel > n("go_round_min_fuel", 20.0) 					and go_rounds < int(n("go_round_max", 1.0)):
				# its own check: this touchdown will be past the last third of the strip (the auto-land's long landing,
				# T-364's to fix): the key again hands the jet back; round again, to the other end
				go_rounds += 1
				print("[botmode] the jet goes round: touchdown %.0f m down a %.0f m strip (agl %.0f, %.0f m/s)" % [td, length, f.agl, f.s.speed])
				state = St.HOME
				_end = 1 - clampi(_end, 0, 1)
				_entry = _entry_for(_end)
				_at_entry = false
				leg = 0
				_retry_t = n("go_round_lock_s", 20.0)
				own_approach = false
				_land_st = {}
				if auto_flies:
					return {"autoland_key": true}
				return _cruise(f.s.fwd(), n("patrol_agl_m", 220.0), n("cruise_mps", 95.0))
		if auto_flies:
			return {}   # (the auto-land flies it: no stick, no aim from here, so it never reads as the pilot taking it back)
		if own_approach:
			return _own_land()
		state = St.HOME   # (it let go: back to the approach)
	# T-377 round 3: a pattern before the key. The initial point (IP) lies on the chosen end's extended centre line,
	# _ip_back out, at the glide path's height there; it is reached by a downwind leg on _side of the line
	# (pattern_off_m out, flown away from the landing direction) and a wide turn onto the line (a carrot carrot_m ahead
	# on the line). The key (Easy, Assisted), or JetAutoland.fly flown here (Direct), only once the gate passes
	# (gate_code: the line, the runway heading, the glide path's height, the approach speed), between the IP and
	# gate_min_back_m; a missed gate flies the pattern again from the downwind.
	if _end < 0:
		_pattern_setup()
	var rel: Vector3 = Vector3(f.s.pos.x - _thr.x, 0.0, f.s.pos.z - _thr.z)
	var back: float = -rel.dot(_rdir)
	var lat: float = rel.dot(_right)
	var h: float = f.s.pos.y - _strip_y                     # over the strip, as the glide path is
	var ground_h: float = h - f.agl                          # the ground under it, over the strip
	var vt: float = JetAutoland.approach_speed(f.fm, _al)
	var off: float = n("pattern_off_m", 450.0)
	var ext: float = n("pattern_ext_m", 150.0)
	var p: Vector3 = _thr
	var want_h: float = JetAutoland.path_height(_ip_back + ext, _al) + n("pattern_above_m", 10.0)
	var speed: float = n("pattern_mps", 50.0)
	if leg == 0:
		# to the downwind's start, abeam the threshold
		p = _thr + _right * (_side * off)
		if Vector2(p.x - f.s.pos.x, p.z - f.s.pos.z).length() < n("pattern_near_m", 250.0) or (back > 0.0 and lat * _side > off - n("downwind_join_m", 100.0)):
			leg = 1
	if leg == 1:
		# the downwind, away from the landing direction, to the turn
		p = _thr - _rdir * (_ip_back + ext) + _right * (_side * off)
		if back >= _ip_back + ext - n("turn_lead_m", 0.0):
			leg = 2
	var vy: float = 0.0
	var slow: bool = false
	if leg == 2:
		# the turn and the final: steered for a point carrot_m ahead on the line, down the glide path, approach speed
		p = _thr - _rdir * maxf(0.0, back - n("carrot_m", 450.0))
		# (never under final_min_agl_m over the ground under it: the auto-land's cone takes no jet under its min_agl_m)
		want_h = maxf(JetAutoland.path_height(maxf(0.0, back), _al), ground_h + n("final_min_agl_m", 33.0))
		# the approach speed, gear and flap once on the line's side of the turn (lined within final_slow_deg, inside
		# final_slow_lat_m): through the turn the pattern's speed (slowed in the turn, the jet sank into the rising ground)
		slow = absf(lat) < n("final_slow_lat_m", 80.0) and rad_to_deg(JetAutoland.flat(f.s.fwd()).angle_to(_rdir)) < n("final_slow_deg", 30.0)
		speed = vt if slow else n("pattern_mps", 50.0)
		vy = clampf(-maxf(20.0, f.s.speed) * tan(deg_to_rad(float(_al.get("glide_deg", 4.0)))) + (want_h - h) * n("final_h_gain", 0.5), -n("pattern_sink_mps", 9.0), n("pattern_climb_mps", 6.0))
		if back <= _ip_back + n("gate_early_m", 50.0):
			var head_deg: float = rad_to_deg(JetAutoland.flat(f.s.fwd()).angle_to(_rdir))
			gate_last = gate_code(lat, head_deg, h - want_h, f.s.speed - vt, cfg)
			if gate_last == 0:
				var auto_ok: bool = lm != null and (GLData.table("jet_landing").get("autoland_levels", ["easy", "assisted"]) as Array).has(String(JetAssist.of(f)))
				if auto_ok and autoland_tries < int(n("key_tries", 6.0)):
					if _retry_t <= 0.0:
						# the auto-land key, pressed for one tick (its rising edge counts); the next tick says if it took
						autoland_tries += 1
						_retry_t = n("key_retry_s", 1.5)
						var d: Dictionary = _with(_path_aim(_rdir, vy), speed, vy)
						d["autoland_key"] = true
						state = St.LAND
						return d
				else:
					own_approach = true
					state = St.LAND
					_land_st = {}
					return _own_land()
			elif back < n("gate_min_back_m", 350.0):
				# past the last place to press, the gate not met: the pattern again from the downwind
				patterns += 1
				print("[botmode] the jet misses the gate (%s; line %.0f m, heading %.0f deg, %.0f m off the path, %.0f m/s against %.0f): the pattern again" % [
					GATE_WHY[gate_last], lat, head_deg, h - want_h, f.s.speed, vt])
				leg = 0
				if patterns >= int(n("pattern_max", 4.0)):
					own_approach = true   # (it never met the gate: the auto-land's own approach flown here)
					state = St.LAND
					_land_st = {}
					return _own_land()
	else:
		# (the pattern's own floor: pattern_min_agl_m over the ground under it)
		want_h = maxf(want_h, ground_h + n("pattern_min_agl_m", 40.0))
		vy = clampf((want_h - h) * n("pattern_vy_gain", 0.3), -n("pattern_sink_mps", 9.0), n("pattern_climb_mps", 6.0))
	var head: Vector3 = Vector3(p.x - f.s.pos.x, 0.0, p.z - f.s.pos.z)
	var ov: Dictionary = _with(_path_aim(head, vy), speed, vy)
	if slow and f.easy == null:
		ov["gear_set"] = true                       # (the approach's gear and landing flap, as the auto-land sets them)
		if f.s.speed < f.fm.flap_limit:
			ov["flaps_set"] = 2
	_safety(ov)
	return ov


## Pure: the gate before the key: 0 when within gate_lat_m of the line, gate_head_deg of the runway heading,
## gate_h_m of the glide path's height and gate_speed_mps of the approach speed; else the first that fails
## (1 the line, 2 the heading, 3 the height, 4 the speed: GATE_WHY).
static func gate_code(lat: float, head_deg: float, h_err: float, v_err: float, k: Dictionary) -> int:
	if absf(lat) > float(k.get("gate_lat_m", 15.0)):
		return 1
	if absf(head_deg) > float(k.get("gate_head_deg", 5.0)):
		return 2
	if absf(h_err) > float(k.get("gate_h_m", 15.0)):
		return 3
	if absf(v_err) > float(k.get("gate_speed_mps", 8.0)):
		return 4
	return 0


## Pure: the IP's distance out for end (`thr`, `dir`) with the downwind on `side`: ip_back_m, less in 25 m steps
## (to ip_min_back_m) until the IP, the downwind's start (abeam the threshold), its end and the turn's bulge (turn_r_m,
## the radius the jet turns at measured on Assisted) lie inside the bounds' turn_m less home_margin_m.
static func ip_back_for(thr: Vector3, dir: Vector3, side: float, bc: Dictionary, k: Dictionary) -> float:
	var c: Array = bc.get("center", [12.0, 20.0])
	var lim: float = float(bc.get("turn_m", 900.0)) - float(k.get("home_margin_m", 40.0))
	var right: Vector3 = dir.cross(Vector3.UP) * side
	var off: float = float(k.get("pattern_off_m", 450.0))
	var ext: float = float(k.get("pattern_ext_m", 150.0))
	var b: float = float(k.get("ip_back_m", 800.0))
	while b > float(k.get("ip_min_back_m", 400.0)):
		var ok: bool = true
		var r: float = float(k.get("turn_r_m", 400.0))
		for q: Vector3 in [thr - dir * b, thr - dir * (b + ext) + right * off, thr + right * off, thr - dir * (b + ext + r) + right * (off - r)]:
			if Vector2(q.x - float(c[0]), q.z - float(c[1])).length() > lim:
				ok = false
		if ok:
			break
		b -= 25.0
	return b


## Once per approach: the end and the downwind's side that leave the IP furthest out (the glide path highest over the
## rising ground east of the strip), the downwind nearer the bounds' centre on a tie.
func _pattern_setup() -> void:
	var ends: Array = JetAutoland.ends(f.strip)
	var c: Array = _bc.get("center", [12.0, 20.0])
	var best: float = -INF
	for i: int in ends.size():
		var e: Dictionary = ends[i]
		var d: Vector3 = e["dir"]
		var thr: Vector3 = e["thr"]
		for sd: float in [1.0, -1.0]:
			var b: float = ip_back_for(thr, d, sd, _bc, cfg)
			var q: Vector3 = thr + d.cross(Vector3.UP) * (sd * n("pattern_off_m", 450.0))
			var score: float = b - 0.01 * Vector2(q.x - float(c[0]), q.z - float(c[1])).length()
			if score > best:
				best = score
				_end = i
				_side = sd
				_ip_back = b
				_thr = thr
				_rdir = d
	_right = _rdir.cross(Vector3.UP)
	_strip_y = (f.strip.get("center", Vector3.ZERO) as Vector3).y
	leg = 0
	print("[botmode] the jet's pattern: end %d, the initial point %.0f m out at %.0f m, the downwind on the %s" % [_end, _ip_back,
		JetAutoland.path_height(_ip_back, _al), "right" if _side > 0.0 else "left"])


## JetAutoland's approach flown here (Direct, or wherever the key would not take): the aim and the levers it asks.
func _own_land() -> Dictionary:
	var ends: Array = JetAutoland.ends(f.strip)
	var e: Dictionary = ends[clampi(_end, 0, ends.size() - 1)]
	var r: Dictionary = JetAutoland.fly(f.s, f.fm, f.strip, e, _al, _land_st, f.agl)
	var d: Dictionary = {"throttle_set": float(r["throttle"])}
	if f.easy == null:
		d["gear_set"] = true
		d["flaps_set"] = int(r["flaps"])
		d["airbrake_set"] = bool(r["airbrake"])
	if f.s.on_ground:
		d["pitch"] = 0.0
		d["yaw"] = float(r["yaw"])
	else:
		d["aim"] = r["aim"]
	return d


func _rollout() -> Dictionary:
	var lm: Object = JetMods.find(f, &"JetLandingMod")
	if lm != null and bool(lm.get(&"engaged")) and not own_approach:
		return {}
	if own_approach and _end >= 0:
		return _own_land()
	var fwd: Vector3 = Vector3(f.s.fwd().x, 0.0, f.s.fwd().z).normalized()
	if f.easy != null:
		return {"aim": fwd, "throttle": -1.0}   # (Easy: the throttle-down key held on the roll is the brakes)
	return {"aim": fwd, "throttle_set": 0.0}


# ================================================================== under the canopy

## T-376's defended fall: when the parachute has aim_override (and fire_override), look at the nearest hostile within
## chute_range_m and fire while it sits inside chute_fire_deg of the view. Returns true when it set anything.
static func defend_chute(chute: Node, pilot: Player, c: Dictionary) -> bool:
	if chute == null or not is_instance_valid(chute) or not ("aim_override" in chute):
		return false
	var from: Vector3 = (pilot.camera.global_position if pilot != null and pilot.camera != null else (chute as Node3D).global_position)
	var best: Vector3 = Vector3.INF
	var best_d: float = float(c.get("chute_range_m", 160.0))
	for t: Variant in JetTargets.all(chute.get_tree()):
		var d: Dictionary = JetTargets.info(t)
		if not bool(d["hostile"]):
			continue
		var dist: float = (d["pos"] as Vector3).distance_to(from)
		if dist < best_d:
			best_d = dist
			best = d["pos"]
	if best == Vector3.INF:
		chute.set(&"aim_override", null)
		if "fire_override" in chute:
			chute.set(&"fire_override", false)
		return true
	var dir: Vector3 = (best - from).normalized()
	chute.set(&"aim_override", dir)
	if "fire_override" in chute:
		var look: Vector3 = -pilot.camera.global_basis.z if pilot != null and pilot.camera != null else dir
		chute.set(&"fire_override", rad_to_deg(look.angle_to(dir)) < float(c.get("chute_fire_deg", 6.0)))
	return true


## T-376's fall with its director (Parachute.fall is a FallDemons): the defender bot mode plays under the canopy, the
## same fair rules as T-376's scripted FallDefender (gravelight/tools_src is not shipped, so it is not reused): it
## reacts to a demon's tell or dive chute_react_s after it began, looks at the nearest such demon with
## chute_wander_deg of wander, fires while the view is within chute_fire_deg of it, and with one latched on hammers
## the melee key (melee_override) chute_hammer_hz times a second after the same reaction. Only through the canopy's
## doors (aim_override / fire_override / melee_override).
class Chute extends RefCounted:
	var c: Dictionary = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var dives_faced: int = 0
	var hammers: int = 0
	var _seen: Dictionary = {}       # demon -> fall time its tell or dive was first seen
	var _wander: Vector3 = Vector3.ZERO
	var _wander_t: float = 0.0
	var _latch_t: float = 0.0
	var _hammer_t: float = 0.0
	var _melee_prev: bool = false
	var _fire_toggle: bool = false

	func _init(cfg: Dictionary, seed_n: int = 0) -> void:
		c = cfg
		rng.seed = hash(seed_n * 7349 + 11)

	func n(key: String, def: float) -> float:
		return float(c.get(key, def))

	func tick(chute: Parachute, delta: float) -> void:
		var fd: FallDemons = chute.fall as FallDemons if chute != null and is_instance_valid(chute) else null
		if fd == null or not is_instance_valid(fd):
			return
		var react: float = n("chute_react_s", 0.35)
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = 0.5
			var a: float = rng.randf() * TAU
			_wander = Vector3(cos(a), sin(a), 0.0) * tan(deg_to_rad(n("chute_wander_deg", 2.0))) * rng.randf()
		# one latched on: the knife, hammered
		if fd.latched != null and is_instance_valid(fd.latched):
			_latch_t += delta
			chute.fire_override = false
			if _latch_t >= react:
				_hammer_t += delta
				var press: bool = fmod(_hammer_t * n("chute_hammer_hz", 5.0), 1.0) < 0.5
				if press and not _melee_prev:
					hammers += 1
				chute.melee_override = press
				_melee_prev = press
			return
		_latch_t = 0.0
		_hammer_t = 0.0
		chute.melee_override = false
		_melee_prev = false
		var best: Node3D = null
		var bd: float = INF
		for v: Variant in fd.demons:
			if not is_instance_valid(v) or not (v as Node).has_method(&"is_alive") or not bool(v.call(&"is_alive")):
				continue
			var m: Variant = fd._dm.get(v, null)
			if m == null:
				continue
			var mode: int = int((m as FallDemons.Dm).mode)
			if mode == FallDemons.Dv.TELL or mode == FallDemons.Dv.DIVE:
				if not _seen.has(v):
					_seen[v] = fd.t
					dives_faced += 1
				if fd.t - float(_seen[v]) >= react:
					var d: float = (v as Node3D).global_position.distance_to(fd.eye_pos())
					if d < bd:
						bd = d
						best = v
			else:
				_seen.erase(v)
		if best == null:
			chute.fire_override = false
			chute.aim_override = null
			return
		var to: Vector3 = (best.global_position - fd.eye_pos()).normalized()
		var b: Basis = Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.98 else Vector3.FORWARD)
		chute.aim_override = (to + b * _wander).normalized()
		_fire_toggle = not _fire_toggle
		chute.fire_override = rad_to_deg(fd.eye_fwd().angle_to(to)) <= n("chute_fire_deg", 3.0) and (_fire_toggle or not fd.no_gun)

	## Hands the canopy's doors back.
	static func release(chute: Node) -> void:
		if chute == null or not is_instance_valid(chute):
			return
		for k: StringName in [&"aim_override", &"fire_override", &"melee_override"]:
			if k in chute:
				chute.set(k, null if k == &"aim_override" else false)
