class_name JetAssist
extends RefCounted
## UPDATE 27 (T-360 contract; T-363 owns and grows this file): the Ho 229's three assist levels.
##   easy      the new default: point and it flies there, cannot stall, will not hit the ground, manages the throttle
##   assisted  UPDATE 23's instructor (mouse-aim) as it was, plus the soft aim pull
##   direct    mouse aim without target pull, manual keyboard and pad, optional raw mouse stick
## The level is the setting `jet_assist_level`; a flight may carry its own (JetFlight.assist_level: the cockpit key,
## the flight school, tests). Every section keeps its per-level numbers in its own table as either a plain value (the
## same on every level) or a dictionary {"easy": .., "assisted": .., "direct": ..} and reads them with pick().
##
## What each level does (numbers: data/gravelight/jet_assist.json; the note: docs/u27/t363_assist.md):
##   apply(flight, level)  sets UPDATE 23's switches (control_mode, assist, auto_gear), the flight model's Cfg (fm:
##                         jet.json with the level's `model` overrides; Easy: the 2.5 s engine start, 1.6 x the fuel,
##                         5 G, no overstress / overspeed / gear damage through FlightModel.Cfg's hurt_* switches) and
##                         the instructor's table (Easy: 4.5 G, 3.5 degrees under the stall, a 40 m floor looking 4 s
##                         ahead). Assisted and Direct get UPDATE 23's Cfg object itself and its instructor table plus
##                         floor_look_s 3, so they fly exactly as before.
##   Easy (flight.easy != null): easy_aim() turns the pilot's pointing into the aim (the take-off, hands off = wings
##                         level and the height held, the pad's one stick, the turn home past bounds.warn_m);
##                         easy_floor() the floor (the glide floor on the approach, none while the auto-land flies);
##                         JetAssistMod (jet_assist_mod.gd, this table's jet_mod) the speed band, the gear and the
##                         flaps, the take-off's throttle, the engine start's sound, the cockpit key, the calmer camera
##                         and the HUD's two reticles.
##   aim_pull()            the soft pull of the aim toward a hostile's lead point (Easy and Assisted).
##
## **For T-364's auto-land (and anything else that flies the jet on Easy):** set `inp["autoland"] = true` in your
## mod's jet_input on every tick you fly it. From the next tick the Easy assist stands down: no 40 m floor and no glide
## floor, no speed band (no throttle_set from it), no automatic gear or flaps, no hands-off height hold; the aim is
## still the pilot's until you take the stick. Your jet_input runs after the assist's (JetMods order), so in the same
## tick whatever you write into `inp` (pitch, roll, yaw, throttle_set) is what the airframe gets. JetAssist.autoland(f)
## tells whether it is standing down.

const LEVELS: Array[StringName] = [&"easy", &"assisted", &"direct"]
const DEFAULT: StringName = &"easy"
const LABELS: Dictionary = {&"easy": "EASY", &"assisted": "ASSISTED", &"direct": "DIRECT"}


## The Easy pilot's state on one flight (JetFlight.easy).
class Easy:
	var cfg: Dictionary = {}          # jet_assist.json easy
	var still_t: float = 0.0          # seconds since the pilot last moved the aim
	var holding: bool = false         # hands off: the height is held
	var hold_h: float = 0.0           # ... this height (world y)
	var takeoff: bool = true          # from the roll until climb_to_m (or the pilot points): the take-off's climb
	var rolling: bool = false         # the take-off roll's throttle is open
	var idle_t: float = 0.0           # seconds the engines have idled on the roll with no throttle key
	var set_speed: float = 80.0       # the speed band's set speed (m/s)
	var approach: bool = false        # lined up on the strip: gear and flaps down, the approach speed
	var combat_t: float = 0.0         # seconds left of "the pilot is shooting": no approach meanwhile (the lead, after T-367)
	var over_strip: bool = false
	var glide_floor: float = 0.0      # metres: the floor on the approach here
	var autoland: bool = false        # the auto-land (T-364) said it flies (last tick's inp["autoland"])
	var home: bool = false            # turning home past bounds.warn_m
	var airbrake_auto: bool = false
	var started: bool = false         # the engines have caught (the starter's sound played)

	func _init(c: Dictionary = {}) -> void:
		cfg = c
		set_speed = float(c.get("band_start", 80.0))

	func n(key: String, fallback: float) -> float:
		return float(cfg.get(key, fallback))


# ================================================================== the frozen API (T-360)

## The level the settings ask for.
static func setting() -> StringName:
	var v: StringName = StringName(str(GLSettings.values.get("jet_assist_level", String(DEFAULT))))
	return v if LEVELS.has(v) else DEFAULT


## The level of this flight (its own if it carries one, else the setting). `flight` may be null.
static func of(flight: Object) -> StringName:
	if flight != null and is_instance_valid(flight):
		var l: Variant = flight.get(&"assist_level")
		if (l is StringName or l is String) and LEVELS.has(StringName(l)):
			return StringName(l)
	return setting()


## A per-level number: `v` is a plain value or {"easy": .., "assisted": .., "direct": ..}; a level the dictionary
## lacks gives `default`.
static func pick(flight: Object, v: Variant, default: Variant = null) -> Variant:
	if v is Dictionary:
		var d: Dictionary = v
		var lv: String = String(of(flight))
		if d.has(lv):
			return d[lv]
		return default
	return default if v == null else v


## Shorthand: table[key] picked for the flight's level.
static func f(flight: Object, table: Dictionary, key: String, default: Variant = null) -> Variant:
	return pick(flight, table.get(key, null), default)


# ================================================================== the levels

static func table() -> Dictionary:
	return GLData.table("jet_assist")


## A per-level value of `v` for `level` (a plain value is every level's); `default` when the level is missing.
static func at(level: StringName, v: Variant, default: Variant = null) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).get(String(level), default)
	return default if v == null else v


## Puts `flight` on `level`: UPDATE 23's switches, the flight model's Cfg, the instructor's table, Easy's state, the
## camera's calm. Safe mid-flight (the cockpit key).
static func apply(flight: JetFlight, level: StringName) -> void:
	if not LEVELS.has(level):
		level = DEFAULT
	var t: Dictionary = GLData.table("jet")
	flight.assist_level = level
	var direct: bool = level == &"direct"
	flight.control_mode = "direct" if direct and GLSettings.values.get("jet_controls", "mouse_aim") == "direct" else "mouse_aim"
	flight.direct_manual = false
	if direct:
		flight.aim_dir = flight.s.fwd()
	flight.assist = bool(GLSettings.values.get("jet_assist", true)) if direct else true
	flight.s.assist = flight.assist
	flight.fm = cfg_for(level, t)
	flight._ic = instructor_for(level, t)
	if level == &"easy":
		flight.auto_gear = true
		if flight.easy == null:
			flight.easy = Easy.new(table().get("easy", {}))
			if not flight.s.on_ground:
				flight.easy.takeoff = false
				flight.easy.set_speed = clampf(flight.s.speed, flight.easy.n("band_min", 60.0), flight.easy.n("band_max", 105.0))
				flight.easy.started = true
	else:
		flight.easy = null
	camera_apply(flight)


## The flight model's constants on `level`: jet.json with the level's `model` overrides ("block.key"). A level with no
## overrides gets JetRules.cfg(t) itself (UPDATE 23's object: Assisted and Direct fly exactly as before).
static var _cfg_cache: Dictionary = {}


static func cfg_for(level: StringName, t: Dictionary = {}) -> FlightModel.Cfg:
	var jt: Dictionary = t if not t.is_empty() else GLData.table("jet")
	var ov: Dictionary = table().get("model", {})
	var picks: Dictionary = {}
	for k: Variant in ov.keys():
		var ks: String = str(k)
		if ks.begins_with("_") or not ks.contains("."):
			continue
		var v: Variant = at(level, ov[k], null)
		if v != null:
			picks[ks] = v
	if picks.is_empty():
		return JetRules.cfg(jt)
	var key: String = "%s|%d|%d" % [level, jt.hash(), picks.hash()]
	if not _cfg_cache.has(key):
		if _cfg_cache.size() > 16:
			_cfg_cache.clear()
		var merged: Dictionary = jt.duplicate(true)
		for ks: String in picks.keys():
			var parts: PackedStringArray = ks.split(".", true, 1)
			if not (merged.get(parts[0], null) is Dictionary):
				merged[parts[0]] = {}
			(merged[parts[0]] as Dictionary)[parts[1]] = picks[ks]
		_cfg_cache[key] = FlightModel.Cfg.from_table(merged)
	return _cfg_cache[key]


## The instructor's table on `level`: jet.json instructor with the level's overrides.
static func instructor_for(level: StringName, t: Dictionary = {}) -> Dictionary:
	var jt: Dictionary = t if not t.is_empty() else GLData.table("jet")
	var ic: Dictionary = (jt.get("instructor", {}) as Dictionary).duplicate()
	var ov: Dictionary = table().get("instructor", {})
	for k: Variant in ov.keys():
		if str(k).begins_with("_"):
			continue
		var v: Variant = at(level, ov[k], null)
		if v != null:
			ic[str(k)] = v
	return ic


## The next level round the ring (the cockpit key); the flight goes on at once, with a HUD note.
static func cycle(flight: JetFlight) -> StringName:
	var i: int = LEVELS.find(of(flight))
	var next: StringName = LEVELS[(i + 1) % LEVELS.size()]
	apply(flight, next)
	return next


## Is the Easy assist standing down because the auto-land (T-364) flies the jet?
static func autoland(flight: JetFlight) -> bool:
	return flight != null and flight.easy != null and flight.easy.autoland


## The camera's calm and level horizon for the flight's level (JetCamera.calm / level_horizon).
static func camera_apply(flight: JetFlight) -> void:
	if flight.cam == null or not is_instance_valid(flight.cam):
		return
	var cc: Dictionary = table().get("camera", {})
	flight.cam.calm = float(at(of(flight), cc.get("calm", 1.0), 1.0))
	flight.cam.level_horizon = bool(at(of(flight), cc.get("level_horizon", false), false))


# ================================================================== Easy: pointing

## The flat unit vector of a direction (FORWARD for a vertical one).
static func flat(v: Vector3) -> Vector3:
	var h: Vector3 = Vector3(v.x, 0.0, v.z)
	return h.normalized() if h.length() > 0.001 else Vector3.FORWARD


## The pad's stick through Easy's own response curve (sign kept).
static func pad_curve(mv: Vector2, ec: Dictionary) -> Vector2:
	var k: float = float(ec.get("pad_curve", 1.4))
	return Vector2(signf(mv.x) * pow(absf(mv.x), k), signf(mv.y) * pow(absf(mv.y), k))


## The take-off heading: the strip's direction (either end) nearest the nose. Read from the airframe's strip, never
## from constants (T-364 grows the runway).
static func runway_heading(flight: JetFlight) -> Vector3:
	var nose: Vector3 = flat(flight.s.fwd())
	var d: Vector3 = flight.strip.get("dir", nose)
	d = flat(d)
	return d if d.dot(nose) >= 0.0 else -d


## Easy: where the aim goes this tick. `point`: a mouse's (yaw, pitch) change in radians; `stick`: the pad's (or the
## keys') move vector (x right, y back); `given`: a world direction the caller points at (the test pilot), ZERO if none.
static func easy_aim(flight: JetFlight, point: Vector2, stick: Vector2, given: Vector3, delta: float) -> Vector3:
	var e: Easy = flight.easy
	var s: JetRules.State = flight.s
	var aim: Vector3 = flight.aim_dir
	var lim: float = deg_to_rad(float(flight._ic.get("aim_pitch_limit_deg", 55.0)))
	var dead: float = e.n("pad_dead", 0.15)
	if s.on_ground:
		# on the strip: along the runway; the nose asked up once the take-off's throttle is open
		e.takeoff = flight.phase == JetFlight.Phase.ROLL
		e.still_t = 0.0
		e.holding = false
		var head: Vector3 = runway_heading(flight)
		var pitch: float = deg_to_rad(e.n("takeoff_pitch_deg", 12.0)) if flight.phase == JetFlight.Phase.ROLL and e.rolling else 0.0
		var a: Vector2 = JetInstructor.angles_of(head)
		return JetInstructor.dir_of(a.x, pitch)
	var pad_x: bool = absf(stick.x) > dead
	var pad_y: bool = absf(stick.y) > dead
	if e.autoland and not pad_x and not pad_y and point.length() <= 0.00001 and given.length() < 0.5:
		# T-374: the auto-land flies and the pilot's hands are off: its aim is left alone (the hold's new aim each tick
		# read to JetLandingMod as the mouse moving, and it handed the jet back within 0.3 s of a real L press)
		return aim
	if given.length() > 0.5:
		var ga: Vector2 = JetInstructor.angles_of(given)
		aim = JetInstructor.dir_of(ga.x, clampf(ga.y, -lim, lim))   # (as steep as the mouse may point, no steeper)
		e.takeoff = false
		e.still_t = 0.0
		e.holding = false
	elif point.length() > 0.00001:
		var a: Vector2 = JetInstructor.angles_of(aim)
		aim = JetInstructor.dir_of(a.x + point.x, clampf(a.y + point.y, -lim, lim))
		e.takeoff = false
		e.still_t = 0.0
		e.holding = false
	elif JetControlsMod.easy_keys(flight):
		# T-374: the keyboard steers from the nose (A / D a lead round from it, W / S a set climb or dive); let go, the
		# aim's heading follows the nose until the wings are level, so a key turn is kept; the height hold as hands off
		aim = JetControlsMod.easy_key_aim(flight, aim, stick, lim, delta)
		e.takeoff = false
		var climbing: bool = absf(stick.y) > 0.0001
		e.still_t = 0.0 if climbing else e.n("hands_off_s", 1.5)
		if climbing:
			e.holding = false
		elif not e.holding:
			e.holding = true
			e.hold_h = JetControlsMod.key_hold_h(flight)   # (where this climb or dive levels out without a wobble)
	elif pad_x or pad_y:
		aim = pad_point(aim, s, stick, e.cfg, lim, delta)
		e.takeoff = false
		e.still_t = 0.0 if pad_y else e.n("hands_off_s", 1.5)   # (sideways only: the height is held as it turns)
		if pad_y:
			e.holding = false
	else:
		e.still_t += delta
	if e.takeoff:
		# the take-off's climb: on along the runway at climb_pitch_deg to climb_to_m, then hands off
		var a2: Vector2 = JetInstructor.angles_of(runway_heading(flight))
		aim = JetInstructor.dir_of(a2.x, deg_to_rad(e.n("climb_pitch_deg", 10.0)))
		if flight.agl >= e.n("climb_to_m", 60.0):
			e.takeoff = false
			e.still_t = e.n("hands_off_s", 1.5)
	if not e.takeoff and e.still_t >= e.n("hands_off_s", 1.5) and given.length() < 0.5:
		if not e.holding:
			e.holding = true
			e.hold_h = s.pos.y + s.vel.y * e.n("hold_lead_s", 1.0)
		if not (pad_x or pad_y) and flat(s.fwd()).angle_to(flat(aim)) < deg_to_rad(e.n("level_deg", 10.0)):
			aim = flat(s.fwd())   # (there: the aim's heading follows the nose, nothing sideways is asked, the wings come level)
		aim = height_hold_aim(s, aim, e.hold_h, e.cfg)
	var bc: Dictionary = GLData.table("jet").get("bounds", {})
	var turned: Vector3 = home_turn(aim, s.pos, s.vel, bc, e.cfg)
	e.home = turned != aim or JetRules.bounds_state(s.pos, bc) >= 1
	return turned


## The pad's one stick: sideways turns the aim's heading (never more than pad_lead_deg round from the nose), back /
## forward points it up / down (pad_pitch_deg at full); a centred axis leaves that part of the aim alone.
static func pad_point(aim: Vector3, s: JetRules.State, stick: Vector2, ec: Dictionary, lim: float, delta: float) -> Vector3:
	var dead: float = float(ec.get("pad_dead", 0.15))
	var a: Vector2 = JetInstructor.angles_of(aim)
	if absf(stick.x) > dead:
		var nose: float = JetInstructor.angles_of(flat(s.fwd())).x
		var lead: float = deg_to_rad(float(ec.get("pad_lead_deg", 60.0)))
		var yaw: float = a.x - stick.x * deg_to_rad(float(ec.get("pad_turn_deg_s", 90.0))) * delta
		a.x = nose + clampf(wrapf(yaw - nose, -PI, PI), -lead, lead)
	if absf(stick.y) > dead:
		a.y = clampf(stick.y * deg_to_rad(float(ec.get("pad_pitch_deg", 35.0))), -lim, lim)
	return JetInstructor.dir_of(a.x, a.y)


## Hands off: the aim on `aim`'s heading, pitched for the flight path that comes back to height `hold_h` (the path's
## angle plus the angle of attack the wing flies at: the nose sits above the path).
static func height_hold_aim(s: JetRules.State, aim: Vector3, hold_h: float, ec: Dictionary) -> Vector3:
	var v: float = maxf(20.0, s.vel.length())
	var vy: float = clampf((hold_h - s.pos.y) * float(ec.get("hold_k", 0.35)), -float(ec.get("hold_vy_max", 10.0)), float(ec.get("hold_vy_max", 10.0)))
	var gamma: float = asin(clampf(vy / v, -0.6, 0.6))
	var a: Vector2 = JetInstructor.angles_of(flat(aim))
	return JetInstructor.dir_of(a.x, gamma + deg_to_rad(clampf(s.aoa, -3.0, 13.0)) * cos(JetRules.bank_angle(s.basis)))


## The gentle turn home: once the jet will be past bounds.warn_m in home_look_s (so it turns before it crosses), the
## aim's heading is put toward the map's centre, never more than home_lead_deg round from the track (home_max_k times
## that at turn_m), so the instructor banks it round gently; within home_ok_deg of home the pilot's aim is left alone.
## Past turn_m UPDATE 23's hard turn home flies it, as on every level. The aim's pitch is kept. Stateless.
static func home_turn(aim: Vector3, pos: Vector3, vel: Vector3, bc: Dictionary, ec: Dictionary) -> Vector3:
	var c: Array = bc.get("center", [12.0, 20.0])
	var ahead: Vector3 = pos + Vector3(vel.x, 0.0, vel.z) * float(ec.get("home_look_s", 4.0))
	var to_c: Vector3 = Vector3(float(c[0]) - pos.x, 0.0, float(c[1]) - pos.z)
	var r: float = maxf(to_c.length(), Vector2(ahead.x - float(c[0]), ahead.z - float(c[1])).length())
	var warn_m: float = float(bc.get("warn_m", 800.0))
	if r <= warn_m or to_c.length() < 1.0:
		return aim
	var k: float = clampf((to_c.length() - warn_m) / maxf(1.0, float(bc.get("turn_m", 900.0)) - warn_m), 0.0, 1.0)
	var a: Vector2 = JetInstructor.angles_of(aim)
	var track: float = JetInstructor.angles_of(flat(vel) if Vector2(vel.x, vel.z).length() > 1.0 else flat(aim)).x
	var home_yaw: float = JetInstructor.angles_of(to_c.normalized()).x
	var ok: float = deg_to_rad(float(ec.get("home_ok_deg", 25.0)))
	if absf(wrapf(home_yaw - a.x, -PI, PI)) <= ok and absf(wrapf(home_yaw - track, -PI, PI)) <= ok:
		return aim
	var off: float = wrapf(home_yaw - track, -PI, PI)
	var lead: float = deg_to_rad(float(ec.get("home_lead_deg", 20.0))) * lerpf(1.0, float(ec.get("home_max_k", 2.0)), k)
	var mine: float = wrapf(a.x - track, -PI, PI)
	if signf(mine) == signf(off) and absf(mine) >= minf(absf(off), lead):
		return aim   # (the pilot already turns home at least this hard: theirs)
	return JetInstructor.dir_of(track + signf(off) * minf(absf(off), lead), a.y)


# ================================================================== Easy: the approach and the floor

## Is the jet lined up on either end of `strip`? {on, dir (the landing heading), along (m before the threshold;
## negative over the strip), over_strip, glide_floor (m)}. `was`: it was on the approach last tick (the exit limits).
static func approach_of(pos: Vector3, vel: Vector3, agl: float, aim: Vector3, strip: Dictionary, ec: Dictionary, was: bool) -> Dictionary:
	var out: Dictionary = {"on": false, "dir": Vector3.ZERO, "along": INF, "over_strip": false, "glide_floor": 0.0}
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var d0: Vector3 = flat(strip.get("dir", Vector3.FORWARD))
	var length: float = float(strip.get("length", 110.0))
	var width: float = float(strip.get("width", 14.0))
	var hv: Vector3 = Vector3(vel.x, 0.0, vel.z)
	if hv.length() < 5.0:
		return out
	var aim_up: float = rad_to_deg(asin(clampf(aim.y, -1.0, 1.0)))
	var aim_lim: float = float(ec.get("exit_aim_up_deg" if was else "approach_aim_up_deg", 3.0))
	var head_lim: float = float(ec.get("exit_heading_deg" if was else "approach_heading_deg", 35.0))
	for sgn: float in [1.0, -1.0]:
		var d: Vector3 = d0 * sgn
		if rad_to_deg(hv.angle_to(d)) > head_lim:
			continue
		var thr: Vector3 = c - d * length * 0.5
		var along: float = Vector3(thr.x - pos.x, 0.0, thr.z - pos.z).dot(d)
		if along > float(ec.get("approach_dist_m", 1500.0)) or along < -length:
			continue
		var off: float = absf(Vector3(pos.x - c.x, 0.0, pos.z - c.z).dot(d.cross(Vector3.UP)))
		if off > width * 0.5 + maxf(0.0, along) * tan(deg_to_rad(float(ec.get("approach_cone_deg", 35.0)))):
			continue
		var top: float = float(ec.get("approach_agl_m", 40.0)) + maxf(0.0, along) * float(ec.get("approach_slope", 0.12))
		if was:
			top += float(ec.get("exit_agl_m", 40.0))
		if agl > top:
			continue
		# (the aim pointed up ends it, a go-around; not in the flare: over the strip or under flare_agl_m the nose
		# comes up to land)
		if aim_up > aim_lim and not (was and (along <= 0.0 or agl < float(ec.get("flare_agl_m", 8.0)))):
			continue
		out = {"on": true, "dir": d, "along": along, "over_strip": along <= 0.0,
			"glide_floor": maxf(0.0, along) * float(ec.get("glide_floor_slope", 0.035))}
		break
	return out


## The instructor's table and floor for an Easy tick (o: JetInstructor.fly_to's options, changed in place): while
## the auto-land flies, no floor; on the approach the glide floor before the threshold and none over the strip;
## else the 40 m floor (the level's table), the gear up or down.
static func easy_floor(flight: JetFlight, o: Dictionary) -> Dictionary:
	var e: Easy = flight.easy
	if e == null:
		return flight._ic
	if e.autoland:
		o["floor"] = false
		return flight._ic
	if e.approach and flight.phase == JetFlight.Phase.AIR:
		o["floor"] = not e.over_strip
		var ic: Dictionary = flight._ic.duplicate()
		ic["floor_m"] = e.glide_floor
		return ic
	# (off the approach the floor holds whatever the gear's position: the gear is the assist's here, and one still
	# coming up after an approach was left must not take the floor away)
	o["floor"] = flight.phase == JetFlight.Phase.AIR
	return flight._ic


# ================================================================== Easy: the throttle

## The approach's speed (T-369): approach_k x the stall speed (flare_k over the last slow_dist_m; `k_in` 1 far out, 0
## at the threshold), the stall speed of the wing the jet has left: battle damage (FlightModel.lift_mult) raises it
## by 1 / sqrt(lift), or a hurt jet flown at the whole wing's speed sinks, its pilot lifts the nose and the approach
## ends in a go-around (the airship's fight showed it from about 70 % airframe).
static func approach_speed(s: JetRules.State, fm: FlightModel.Cfg, ec: Dictionary, k_in: float) -> float:
	var lift: float = FlightModel.lift_mult(s, fm) if s != null else 1.0
	return FlightModel.stall_speed(1.0, fm) / sqrt(maxf(0.2, lift)) * lerpf(float(ec.get("flare_k", 1.1)), float(ec.get("approach_k", 1.3)), clampf(k_in, 0.0, 1.0))


## The lever that holds `target` m/s: the trim lever for that speed, the climb and the load, plus the speed error.
static func throttle_for(s: JetRules.State, target: float, ec: Dictionary) -> float:
	var v: float = maxf(20.0, s.vel.length())
	return clampf(float(ec.get("ff_base", 0.22)) + float(ec.get("ff_per_mps", 0.0042)) * target + float(ec.get("ff_climb", 2.2)) * s.vel.y / v \
		+ float(ec.get("ff_g", 0.12)) * (absf(s.g_load) - 1.0) + float(ec.get("kp", 0.07)) * (target - v), 0.0, 1.0)


## The set speed after `throttle_axis` (-1..1, the throttle keys) for `delta` s: inside the band.
static func band_step(set_speed: float, throttle_axis: float, ec: Dictionary, delta: float) -> float:
	return clampf(set_speed + throttle_axis * float(ec.get("band_rate", 15.0)) * delta, float(ec.get("band_min", 60.0)), float(ec.get("band_max", 105.0)))


# ================================================================== the aim pull (Easy, Assisted)

## Every hostile air target the guns could lead: [{node, pos, vel}], read from JetTargets.all only (T-365: the demons
## are in the group too).
static func hostiles(flight: JetFlight) -> Array:
	var out: Array = []
	if not flight.is_inside_tree():
		return out
	for n: Node in JetTargets.all(flight.get_tree()):
		var inf: Dictionary = JetTargets.info(n)
		if bool(inf["hostile"]) and bool(inf["air"]):
			out.append({"node": n, "pos": inf["pos"], "vel": inf["vel"]})
	return out


## One tick of the pull: `aim` turned by the rotation that takes the gun line `gun_dir` toward `lead_dir`, a share
## 1 - exp(-rate dt) of the way (frame-rate independent), never more than `max_rad_s` x dt. Pure.
static func pull_step(aim: Vector3, gun_dir: Vector3, lead_dir: Vector3, rate: float, max_rad_s: float, dt: float) -> Vector3:
	var err: float = gun_dir.angle_to(lead_dir)
	if err < 0.00001 or rate <= 0.0:
		return aim
	var step: float = minf(err * (1.0 - exp(-rate * dt)), max_rad_s * dt)
	var axis: Vector3 = gun_dir.cross(lead_dir)
	if axis.length() < 0.000001:
		return aim
	return aim.rotated(axis.normalized(), step).normalized()


## The soft pull toward the lead point of the hostile nearest the reticle (inside window_deg of the aim or the gun
## line, within range_m): strength x gain of the error a second, at most max_deg_s. Off on Direct, with the setting
## jet_aim_pull off, or with no hostile near. Returns the target it pulled toward (null: none).
static func aim_pull(flight: JetFlight, delta: float) -> Object:
	if not bool(GLSettings.values.get("jet_aim_pull", true)) or flight.phase != JetFlight.Phase.AIR:
		return null
	var ap: Dictionary = table().get("aim_pull", {})
	var strength: float = float(pick(flight, ap.get("strength", 0.0), 0.0))
	if strength <= 0.0:
		return null
	var hs: Array = hostiles(flight)
	if hs.is_empty():
		return null
	var cc: Dictionary = flight._cc
	var g: float = flight.fm.g if flight.fm != null else 9.8
	var xf: Transform3D = flight.xf_now()
	var gun: Vector3 = xf * JetGunnery.gun_centre(cc)
	var gun_dir: Vector3 = (flight.gun_point() - gun).normalized()
	var window: float = deg_to_rad(float(ap.get("window_deg", 4.0)))
	var reach: float = float(ap.get("range_m", 800.0))
	var best: Dictionary = {}
	var best_ang: float = INF
	for h: Dictionary in hs:
		var p: Vector3 = h["pos"]
		if p.distance_to(gun) > reach or p.distance_to(gun) < 5.0:
			continue
		var lead: Vector3 = JetGunnery.lead_point(gun, flight.s.vel, p, h["vel"], cc, g)[0]
		var ld: Vector3 = (lead - gun).normalized()
		var ang: float = minf(ld.angle_to(flight.aim_dir), ld.angle_to(gun_dir))
		if ang <= window and ang < best_ang:
			best_ang = ang
			best = {"node": h["node"], "dir": ld}
	if best.is_empty():
		return null
	flight.aim_dir = pull_step(flight.aim_dir, gun_dir, best["dir"], strength * float(ap.get("gain", 4.0)), deg_to_rad(float(ap.get("max_deg_s", 6.0))), delta)
	return best["node"]


## The hostile the look-at-target key turns the view to: T-365's selected target when its weapons mod is in and has
## one, else the nearest hostile. null: nothing to look at.
static func look_target(flight: JetFlight) -> Node3D:
	var w: Object = JetMods.find(flight, &"JetWeapons")
	if w != null and w.has_method(&"selected"):
		var sel: Variant = w.call(&"selected", flight)
		if sel is Node3D and is_instance_valid(sel):
			return sel
	var best: Node3D = null
	var best_d: float = INF
	for h: Dictionary in hostiles(flight):
		var d: float = (h["pos"] as Vector3).distance_to(flight.s.pos)
		if d < best_d and h["node"] is Node3D:
			best_d = d
			best = h["node"]
	return best
