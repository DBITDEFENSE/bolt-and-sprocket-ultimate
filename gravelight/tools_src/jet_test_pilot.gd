class_name JetTestPilot
extends RefCounted
## T-332 (UPDATE 23): the scripted test pilot. It flies a JetFlight the way a player does, through
## JetFlight.input_override: in **mouse-aim** it only ever says where it wants the nose (`aim`) and where the throttle
## lever is, and the flight's own instructor works the stick; in **direct** mode it works the stick itself (the same
## law, computed here and fed in as pitch / roll / yaw, the stability assist's limits off the table) so the direct
## input path flies the same circuit. Used by smoke_jet_flight (the circuit, the landing), the capture tools and
## anything else that needs the jet flown rather than placed.
##
## Every call returns the input for one tick; the caller sets `flight.input_override = pilot.cruise(...)` and awaits a
## physics frame.
## UPDATE 27 (T-363): **Easy** mode (`easy = true`, for a flight on the Easy assist level) only points and works the
## throttle keys the way a new player would: throttle up held on the ground for the take-off, throttle down held on the
## rollout (the brakes), in the air only the aim; the levers it would set (throttle_set, gear_set, flaps_set,
## airbrake_set) are left out, the Easy assist works them.

var f: JetFlight = null
var direct: bool = false
var easy: bool = false
var ic: Dictionary = {}
var lead_deg: float = 14.0        # how far off the nose it puts the aim in a turn (more = a harder turn)
var flare_h: float = 11.0         # the flare starts this high over the strip
var _flare: bool = false
var _turn_side: int = 0            # the way a turn through more than 150 degrees goes (1 left, -1 right; 0 = not set)


func _init(flight: JetFlight, direct_mode: bool = false, easy_mode: bool = false) -> void:
	f = flight
	direct = direct_mode
	easy = easy_mode and not direct_mode
	ic = GLData.table("jet").get("instructor", {})


## The input that flies toward `aim` with the lever at `throttle` (0..1).
func toward(aim: Vector3, throttle: float, extra: Dictionary = {}) -> Dictionary:
	if easy:
		var e: Dictionary = {"aim": aim}
		if f.s.on_ground:
			e["throttle"] = 1.0 if throttle >= 0.5 else -1.0
		for k: Variant in extra.keys():
			if not str(k).ends_with("_set"):
				e[k] = extra[k]
		return e
	var d: Dictionary = {"throttle_set": clampf(throttle, 0.0, 1.0)}
	if direct:
		if f.s.on_ground:
			var a: Vector2 = JetInstructor.angles_of(aim)
			var head: float = atan2(-f.s.fwd().x, -f.s.fwd().z)
			d["pitch"] = clampf(a.y / deg_to_rad(10.0), 0.0, 1.0)
			d["yaw"] = clampf(-wrapf(a.x - head, -PI, PI) * 2.0, -1.0, 1.0)
		else:
			var r: Dictionary = JetInstructor.fly_to(f.s, aim, f.fm, ic, {"agl": f.agl, "floor": false})
			d["pitch"] = r["pitch"]
			d["roll"] = r["roll"]
			d["yaw"] = r["yaw"]
	else:
		d["aim"] = aim
	d.merge(extra, true)
	return d


## The flat unit vector of a heading given as a direction.
static func flat(v: Vector3) -> Vector3:
	var h: Vector3 = Vector3(v.x, 0.0, v.z)
	return h.normalized() if h.length() > 0.001 else Vector3.FORWARD


## Sets the way the next about-turn goes (1 left, -1 right).
func turn_side(side: int) -> void:
	_turn_side = side


## The heading to put the aim on this tick to come round to `head`: no more than lead_deg off the nose (a pilot leads
## a turn with the mouse; the aim straight behind would be a maximum-rate turn).
func lead(head: Vector3) -> Vector3:
	var now: Vector3 = flat(f.s.fwd())
	var want: Vector3 = flat(head)
	var ang: float = now.signed_angle_to(want, Vector3.UP)
	# an about-turn: keep turning the way it began, or the way turn_side() set (the sign of a 180 degree error flips
	# tick to tick, and the short way round is not always the way the pattern goes)
	if _turn_side != 0 and absf(ang) > deg_to_rad(70.0):
		if signf(ang) != float(_turn_side):
			ang = (TAU - absf(ang)) * float(_turn_side)
	elif absf(ang) > deg_to_rad(150.0):
		_turn_side = 1 if ang >= 0.0 else -1
	elif absf(ang) < deg_to_rad(70.0):
		_turn_side = 0
	var lim: float = deg_to_rad(lead_deg)
	return now.rotated(Vector3.UP, clampf(ang, -lim, lim))


## The aim for a flight path that climbs at `vy` m/s on heading `head`: the path's angle plus the angle of attack the
## wing is flying at (the nose sits above the path).
func path_aim(head: Vector3, vy: float) -> Vector3:
	var v: float = maxf(20.0, f.s.speed)
	var gamma: float = asin(clampf(vy / v, -0.7, 0.7))
	var a: Vector2 = JetInstructor.angles_of(lead(head))
	return JetInstructor.dir_of(a.x, gamma + deg_to_rad(clampf(f.s.aoa, -3.0, 13.0)) * cos(JetRules.bank_angle(f.s.basis)))


## The lever that holds `speed` on a path at `vy` m/s.
func lever(speed: float, vy: float) -> float:
	var v: float = maxf(20.0, f.s.speed)
	return clampf(0.22 + speed / 240.0 + (speed - v) * 0.07 + vy / v * 2.2 + (absf(f.s.g_load) - 1.0) * 0.12, 0.0, 1.0)


## Holds `alt` metres over the ground on heading `head` at `speed`.
func cruise(head: Vector3, alt: float, speed: float, extra: Dictionary = {}) -> Dictionary:
	var vy: float = clampf((alt - f.agl) * 0.25, -12.0, 14.0)
	return toward(path_aim(head, vy), lever(speed, vy), extra)


## Flies toward the point (x, z) of `at`, holding `alt` metres over the ground at `speed`.
func to_point(at: Vector3, alt: float, speed: float, extra: Dictionary = {}) -> Dictionary:
	return cruise(flat(at - f.s.pos), alt, speed, extra)


## The flat distance to the point (x, z) of `at`.
func dist_to(at: Vector3) -> float:
	return Vector2(at.x - f.s.pos.x, at.z - f.s.pos.z).length()


## Flies a path at `vy` m/s (a dive, a climb) on heading `head`, the lever at `throttle`.
func path(head: Vector3, vy: float, throttle: float, extra: Dictionary = {}) -> Dictionary:
	return toward(path_aim(head, vy), throttle, extra)


## The take-off: full throttle, the nose asked up (the chocks hold it until the engines are there).
func take_off(head: Vector3) -> Dictionary:
	var a: Vector2 = JetInstructor.angles_of(flat(head))
	return toward(JetInstructor.dir_of(a.x, deg_to_rad(12.0)), 1.0)


## How far the heading is from `head`, in degrees.
func off_heading(head: Vector3) -> float:
	return rad_to_deg(absf(flat(f.s.fwd()).signed_angle_to(flat(head), Vector3.UP)))


## The base leg: comes round onto the runway's line for a landing in the direction `land_dir`, holding `alt` metres
## over the ground at `speed`: the same line guidance as final() (a point on the line some way ahead), no descent yet.
func base(strip: Dictionary, land_dir: Vector3, alt: float, speed: float, extra: Dictionary = {}) -> Dictionary:
	var dir: Vector3 = flat(land_dir)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var td: Vector3 = c - dir * float(strip.get("length", 110.0)) * 0.5
	var to_td: Vector3 = td - f.s.pos
	var along: float = to_td.dot(dir)
	var off: float = -to_td.dot(dir.cross(Vector3.UP))
	var ahead: float = clampf(absf(off) * 1.3, 150.0, 400.0)
	var head: Vector3 = flat(td - dir * (along - ahead) - f.s.pos)
	var keep: float = lead_deg
	lead_deg = 32.0
	var d: Dictionary = cruise(head, alt, speed, extra)
	lead_deg = keep
	return d


## Metres off the runway's line for a landing in the direction `land_dir` (+ right of it).
func off_line(strip: Dictionary, land_dir: Vector3) -> float:
	var dir: Vector3 = flat(land_dir)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	return -(c - f.s.pos).dot(dir.cross(Vector3.UP))


## The final approach and the landing on `strip` in the direction `land_dir` (a flat unit vector): the gear and the
## landing flap down, the glide slope down to a point `aim_in` m inside the strip's near end, the centre line held,
## the speed a quarter over the landing flap's stall, the flare a few metres up, the throttle closed. Call every tick
## from a few hundred metres out and roughly lined up; it also brakes on the rollout.
func final(strip: Dictionary, land_dir: Vector3, aim_in: float = 22.0, slope: float = 0.11) -> Dictionary:
	var dir: Vector3 = flat(land_dir)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var near: Vector3 = c - dir * float(strip.get("length", 110.0)) * 0.5
	var td: Vector3 = near + dir * aim_in
	var right: Vector3 = dir.cross(Vector3.UP)
	var to_td: Vector3 = td - f.s.pos
	var along: float = to_td.dot(dir)                     # metres still to run to the touchdown point
	var off: float = -to_td.dot(right)                    # metres right of the centre line
	var h: float = f.s.pos.y - c.y
	var v: float = maxf(20.0, f.s.speed)
	var vs: float = FlightModel.stall_speed(1.0, f.fm)
	var extra: Dictionary = {"gear_set": true}
	if v < f.fm.flap_limit:
		extra["flaps_set"] = 2
	if f.s.on_ground:
		return toward(dir, 0.0, extra)
	extra["airbrake_set"] = v > vs * 1.27 + 7.0           # too fast for the slope: the airbrake
	# the glide slope: the height the path should have here, and the sink that keeps or regains it
	var want_h: float = maxf(0.0, along) * slope + 2.0
	var vy: float = clampf(-v * slope + (want_h - h) * 0.8, -7.0, 3.0)
	var speed: float = vs * 1.27
	if h < flare_h or _flare:
		_flare = true
		vy = -0.8 if h < 2.0 else (-1.4 if h < 5.0 else -2.4)   # the flare: settle on
		speed = vs * 1.12
	# the centre line: steer for a point on it some way ahead (far ahead when well off it, so the intercept is no more
	# than about 40 degrees and it settles onto the line instead of weaving through it); in the flare, wings level
	var ahead: float = clampf(absf(off) * 1.3, 110.0, 400.0)
	var on_line: Vector3 = td - dir * (along - ahead)
	var head: Vector3 = flat(on_line - f.s.pos)
	if absf(dir.signed_angle_to(head, Vector3.UP)) > 0.75:
		head = dir.rotated(Vector3.UP, 0.75 * signf(dir.signed_angle_to(head, Vector3.UP)))
	if _flare and h < 5.0:
		head = dir.rotated(Vector3.UP, clampf(dir.signed_angle_to(head, Vector3.UP), -0.05, 0.05))
	var keep: float = lead_deg
	lead_deg = 28.0 if absf(off) > 25.0 else 10.0       # (slow, the instructor answers a small offset gently)
	var thr: float = 0.0 if (_flare and h < 3.0) else lever(speed, vy)
	var d: Dictionary = toward(path_aim(head, vy), thr, extra)
	lead_deg = keep
	return d
