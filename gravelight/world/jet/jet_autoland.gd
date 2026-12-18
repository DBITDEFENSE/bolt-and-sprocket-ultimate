class_name JetAutoland
extends RefCounted
## UPDATE 27 section 4 (T-364): the auto-land and the glide guide's maths. Pure (no scene), like JetInstructor:
## test_u27_landing drives it, JetLandingMod calls it once a tick, the smoke's pilots never do.
##
## The strip has two ends and either is landable: ends() gives {dir (the landing direction), thr (the threshold), name
## (the runway number)} for both. `cone()` says whether a position is inside the approach cone of one of them (within
## cone_deg of the extended centre line, within range_m, high enough) or why not; `fly()` is the whole approach: it
## puts the gear and flaps down, flies a glide path of glide_deg to a speed of approach_k x the landing flap's stall
## speed over the threshold, flares at flare_agl_m, brakes on the rollout, and steers the roll along the centre line.
## It returns where the nose should point (the instructor works the stick) and the levers; the mod does the rest.
## `guide()` is the same path as a pilot's reference: how far above or below it the jet is, and the callouts.
##
## No smoothing runs on the frame time: the path and the speed are laws of the state, the stick is the instructor's.
## The numbers are data/gravelight/jet_landing.json `autoland` and `guide`.


## The strip's two landable ends: [{dir, thr, name}], the strip's own direction first.
static func ends(strip: Dictionary) -> Array:
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var d: Vector3 = flat(strip.get("dir", Vector3.FORWARD))
	var half: float = float(strip.get("length", 110.0)) * 0.5
	return [
		{"dir": d, "thr": c - d * half, "name": runway_number(d)},
		{"dir": -d, "thr": c + d * half, "name": runway_number(-d)},
	]


## The runway number of a landing direction: the compass heading in tens ("09", "27"; -z is north).
static func runway_number(dir: Vector3) -> String:
	var h: float = fposmod(rad_to_deg(atan2(dir.x, -dir.z)), 360.0)
	var n: int = int(roundf(h / 10.0)) % 36
	return "%02d" % (36 if n == 0 else n)


static func flat(v: Vector3) -> Vector3:
	var h: Vector3 = Vector3(v.x, 0.0, v.z)
	return h.normalized() if h.length() > 0.001 else Vector3.FORWARD


## Where `pos` is in the approach of end `e`: {back (metres before the threshold along the centre line, negative past
## it), lat (metres right of the line), dist (flat metres to the threshold), angle (degrees off the extended centre
## line, as seen from the threshold)}.
static func frame(pos: Vector3, e: Dictionary) -> Dictionary:
	var dir: Vector3 = e["dir"]
	var v: Vector3 = Vector3(pos.x - e["thr"].x, 0.0, pos.z - e["thr"].z)
	var back: float = -v.dot(dir)
	var lat: float = v.dot(dir.cross(Vector3.UP))
	var ang: float = rad_to_deg(atan2(absf(lat), maxf(back, 0.0001))) if back > 0.0 else 180.0
	return {"back": back, "lat": lat, "dist": v.length(), "angle": ang}


## Is `pos` (flying `heading`, `agl` over the ground) in the approach cone of either end? {ok, end (index into ends()),
## why ("" when ok: "TOO FAR", "TOO LOW", "NOT IN THE APPROACH", "PAST THE FIELD", "TURN TOWARD THE FIELD"), angle,
## dist}. Of the ends that fit, the one the jet is nearest the line of.
static func cone(pos: Vector3, heading: Vector3, agl: float, strip: Dictionary, al: Dictionary) -> Dictionary:
	var es: Array = ends(strip)
	var best: int = -1
	var best_ang: float = INF
	var why: String = "NOT IN THE APPROACH"
	var near_ang: float = INF
	var near_dist: float = INF
	var cone_deg: float = float(al.get("cone_deg", 35.0))
	var range_m: float = float(al.get("range_m", 1500.0))
	var turn_max: float = deg_to_rad(float(al.get("max_turn_deg", 120.0)))
	for i: int in es.size():
		var fr: Dictionary = frame(pos, es[i])
		near_dist = minf(near_dist, float(fr["dist"]))
		if float(fr["back"]) <= 0.0:
			continue
		var ang: float = float(fr["angle"])
		near_ang = minf(near_ang, ang)
		if ang > cone_deg:
			continue
		if float(fr["dist"]) > range_m:
			why = "TOO FAR"
			continue
		if flat(heading).angle_to(es[i]["dir"]) > turn_max:
			why = "TURN TOWARD THE FIELD"
			continue
		if ang < best_ang:
			best_ang = ang
			best = i
	if best < 0:
		if why == "NOT IN THE APPROACH" and near_ang == INF:
			why = "PAST THE FIELD" if near_dist < 600.0 else "NOT IN THE APPROACH"
		return {"ok": false, "end": -1, "why": why, "angle": near_ang, "dist": near_dist}
	if agl < float(al.get("min_agl_m", 30.0)):
		return {"ok": false, "end": best, "why": "TOO LOW", "angle": best_ang, "dist": float(frame(pos, es[best])["dist"])}
	return {"ok": true, "end": best, "why": "", "angle": best_ang, "dist": float(frame(pos, es[best])["dist"])}


## The speed the approach flies over the threshold (m/s): approach_k x the landing flap's stall speed.
static func approach_speed(fm: FlightModel.Cfg, al: Dictionary) -> float:
	return FlightModel.stall_speed(1.0, fm) * float(al.get("approach_k", 1.35))


## The glide path's height (over the strip's ground) at `back` metres before the threshold: the touchdown point is
## aim_in_m past it, the path rises glide_deg per metre back from there.
static func path_height(back: float, al: Dictionary) -> float:
	var aim_in: float = float(al.get("aim_in_m", 40.0))
	return maxf(0.0, back + aim_in) * tan(deg_to_rad(float(al.get("glide_deg", 4.0)))) + float(al.get("td_clear_m", 1.5))


## The glide guide: where the jet is against the path of end `e`. {back, lat, h_err (metres above the path, + high),
## v_err_deg (degrees above the path as seen from the jet, + high), lat_err_deg (+ right of the line), speed (m/s),
## speed_ratio (speed / the landing flap's stall speed), call (a list of "TOO HIGH" / "TOO LOW" / "TOO FAST" / "TOO SLOW"
## / "GEAR" when it applies)}. `agl` the height over the strip's ground.
static func guide(s: JetRules.State, fm: FlightModel.Cfg, strip: Dictionary, e: Dictionary, al: Dictionary, gd: Dictionary) -> Dictionary:
	var fr: Dictionary = frame(s.pos, e)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var h: float = s.pos.y - c.y
	var back: float = float(fr["back"])
	var want: float = path_height(back, al)
	var along: float = maxf(1.0, back + float(al.get("aim_in_m", 40.0)))
	var v_err: float = rad_to_deg(atan2(h, along)) - rad_to_deg(atan2(want, along))
	var ratio: float = s.speed / maxf(1.0, FlightModel.stall_speed(1.0, fm))    # (in landing-flap stall speeds: the approach flies 1.35)
	var call: Array = []
	if back > 0.0 and back < float(gd.get("guide_range_m", 1800.0)):
		if v_err > float(gd.get("high_deg", 1.0)):
			call.append("TOO HIGH")
		elif v_err < -float(gd.get("low_deg", 1.0)):
			call.append("TOO LOW")
		if ratio > float(gd.get("fast_over", 1.25)):
			call.append("TOO FAST")
		elif ratio < float(gd.get("slow_under", 1.12)):
			call.append("TOO SLOW")
	return {"back": back, "lat": float(fr["lat"]), "h_err": h - want, "v_err_deg": v_err,
		"lat_err_deg": rad_to_deg(atan2(float(fr["lat"]), maxf(1.0, back))), "speed": s.speed, "speed_ratio": ratio, "call": call}


## One tick of the approach, the flare and the rollout on end `e`. `st` is the auto-land's own memory (the flare latch;
## it is changed in place: pass {} the first time). `agl` the height over the ground under the jet. Returns {aim (the
## world direction for the instructor; ZERO on the wheels), throttle (the lever 0..1), gear (true), flaps (detent
## wanted), airbrake, yaw (the nosewheel on the roll, else 0), phase ("approach" / "flare" / "rollout")}.
static func fly(s: JetRules.State, fm: FlightModel.Cfg, strip: Dictionary, e: Dictionary, al: Dictionary, st: Dictionary, agl: float) -> Dictionary:
	var dir: Vector3 = e["dir"]
	var thr: Vector3 = e["thr"]
	var right: Vector3 = dir.cross(Vector3.UP)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var v: float = maxf(20.0, s.speed)
	var out: Dictionary = {"aim": Vector3.ZERO, "throttle": 0.0, "gear": true, "flaps": 2 if v < fm.flap_limit else 0, "airbrake": false, "yaw": 0.0, "phase": "approach"}
	if s.on_ground:
		out["phase"] = "rollout"
		var lat: float = (s.pos - thr).dot(right)
		var want: Vector3 = dir.rotated(Vector3.UP, clampf(lat * 0.012, -0.12, 0.12))
		var head: float = atan2(-s.fwd().x, -s.fwd().z)
		var a: Vector2 = JetInstructor.angles_of(want)
		out["yaw"] = clampf(-wrapf(a.x - head, -PI, PI) * 2.0, -1.0, 1.0)
		return out
	var aim_in: float = float(al.get("aim_in_m", 40.0))
	var td: Vector3 = thr + dir * aim_in
	var to_td: Vector3 = td - s.pos
	var along: float = to_td.dot(dir)                         # metres still to run to the touchdown point
	var off: float = -to_td.dot(right)                        # metres right of the centre line
	var h: float = s.pos.y - c.y
	# (T-369: the stall speed of the wing the jet has left, as Easy's approach (JetAssist.approach_speed): a hurt jet
	# flown at the whole wing's speed stalled on the glide path; a whole jet gets exactly the old speed)
	var vs: float = FlightModel.stall_speed(1.0, fm) / sqrt(maxf(0.2, FlightModel.lift_mult(s, fm)))
	var vt: float = vs * float(al.get("approach_k", 1.35))
	var slope: float = tan(deg_to_rad(float(al.get("glide_deg", 4.0))))
	var flare_h: float = float(al.get("flare_agl_m", 6.0))
	var fs: Array = al.get("flare_sink", [-2.0, -1.2, -0.7])
	# the flare latches (a bump must not take it off again)
	var sink_now: float = maxf(0.0, -s.vel.y)
	if agl < flare_h + maxf(0.0, sink_now - 2.5) * float(al.get("flare_sink_lead_s", 1.5)) or bool(st.get("flare", false)):
		st["flare"] = true
	var speed: float = vt
	var vy: float
	if bool(st.get("flare", false)):
		out["phase"] = "flare"
		speed = vs * float(al.get("flare_k", 1.12))
		vy = float(fs[0]) if agl >= flare_h * 0.5 or sink_now > 4.0 else (float(fs[1]) if agl >= flare_h * 0.25 else float(fs[2]))
	else:
		var want_h: float = path_height(along - aim_in, al)
		# The escort can join with a high sink rate over a built-up approach.
		# Damp the correction as the vertical speed catches up with the path.
		# Standard flight profiles keep their original proportional command.
		var descent := -v * slope
		vy = clampf(descent + (want_h - h) * float(al.get("height_gain", 0.8))
				+ (descent - s.vel.y) * float(al.get("sink_damping", 0.0)), -9.0, 3.0)
	out["airbrake"] = v > speed + 7.0
	# the centre line: the sideways speed that stops exactly on it (a constant braking sideways, lat_decel, and no more
	# than lat_gain a second of the error near it), as the heading it needs; in the flare, wings level
	var lim: float = deg_to_rad(float(al.get("intercept_deg", 30.0)))
	var vg: float = maxf(15.0, Vector2(s.vel.x, s.vel.z).length())
	var v_lat: float = minf(minf(sqrt(2.0 * float(al.get("lat_decel", 2.0)) * absf(off)), float(al.get("lat_gain", 0.35)) * absf(off)), vg * sin(lim))
	var theta_des: float = asin(clampf(v_lat / vg, 0.0, 0.99)) * signf(off)  # (right of the line: head left of its direction)
	# the flight path answers the nose late: what it is already doing sideways is taken off the command (a lead on the
	# heading that stops the swing through the line)
	var track: float = asin(clampf(s.vel.dot(right) / vg, -0.99, 0.99))      # (+ the path runs to the right of the line's direction)
	var theta: float = clampf(theta_des + float(al.get("lat_lead", 0.8)) * (theta_des + track), -1.3 * lim, 1.3 * lim)
	var head_v: Vector3 = dir.rotated(Vector3.UP, theta)
	if bool(st.get("flare", false)) and agl < 5.0:
		head_v = dir.rotated(Vector3.UP, clampf(dir.signed_angle_to(head_v, Vector3.UP), -0.08, 0.08))
	# how hard the nose may lead the course: harder when well off the line, gentle near it (the instructor answers a
	# small offset slowly)
	var lead: float = deg_to_rad(28.0 if absf(off) > 25.0 else 10.0)
	var now: Vector3 = flat(s.fwd())
	var ang: float = now.signed_angle_to(head_v, Vector3.UP)
	var led: Vector3 = now.rotated(Vector3.UP, clampf(ang, -lead, lead))
	var gamma: float = asin(clampf(vy / v, -0.7, 0.7))
	var a2: Vector2 = JetInstructor.angles_of(led)
	out["aim"] = JetInstructor.dir_of(a2.x, gamma + deg_to_rad(clampf(s.aoa, -3.0, 13.0)) * cos(JetRules.bank_angle(s.basis)))
	var thr_lv: float = clampf(0.22 + speed / 240.0 + (speed - v) * 0.07 + vy / v * 2.2 + (absf(s.g_load) - 1.0) * 0.12, 0.0, 1.0)
	out["throttle"] = 0.0 if (bool(st.get("flare", false)) and agl < flare_h * 0.5) else thr_lv
	return out
