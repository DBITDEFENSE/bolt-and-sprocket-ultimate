class_name JetInstructor
extends RefCounted
## T-332 (UPDATE 23): the instructor: the autopilot behind mouse-aim. Given where the pilot wants the nose (a world
## direction), it works the stick the way a pilot would, inside the flight model's limits, and returns the stick
## {pitch, roll, yaw} for FlightModel.step_air. Pure (no scene): test_u23_instructor drives it, JetFlight calls it once
## a tick in mouse-aim, for the turn home past the bounds, and the smoke's test pilot flies the whole circuit with it.
##
## How it flies (a lift-vector law): the lift it wants is the turn toward the aim (a centripetal acceleration that
## grows with the angle off the nose) plus what holds the airframe up against gravity. It rolls until the airframe's
## up points along that lift, and pulls only the share of it that the airframe's up already carries: so it unloads
## while it rolls, pulls as the wings come round, and levels the wings by itself as the nose arrives. A little below
## the nose it pushes rather than rolling on its back; far below, it rolls over and pulls through. Close to the aim the
## drag rudders take out the last of the sideways error.
##
## Limits (jet.json `instructor`): never more than g_max (and never past the critical angle of attack less
## alpha_margin_deg, whichever comes first), never less than g_min; below floor_m over the ground with the gear up it
## will not fly into the ground: the aim is lifted to the steepest descent it can still pull out of, and when even
## that is spent it pulls up.


## The stick for `aim` (a world direction). `o`: agl (metres over the ground, INF unknown), floor (bool: the ground
## floor applies). Returns {pitch, roll, yaw, floor (it overrode the aim), n (the load asked), aim (the aim flown)}.
static func fly_to(s: JetRules.State, aim_in: Vector3, c: FlightModel.Cfg, ic: Dictionary, o: Dictionary = {}) -> Dictionary:
	var bs: Basis = s.basis.orthonormalized()
	var nose: Vector3 = -bs.z
	var v: float = maxf(1.0, s.vel.length())
	var aim: Vector3 = aim_in.normalized() if aim_in.length() > 0.001 else nose
	var lm: float = FlightModel.lift_mult(s, c)
	var crit: float = FlightModel.crit_alpha(s.flap_pos, c)
	var margin: float = float(ic.get("alpha_margin_deg", 2.0))
	var qk: float = c.wing_k * v * v
	var n_stall: float = qk * FlightModel.cl(crit - margin, s.flap_pos, c) * lm / c.g
	var n_cap: float = maxf(0.3, minf(float(ic.get("g_max", 6.0)), n_stall))
	var n_min: float = float(ic.get("g_min", -1.0))
	# ---- the floor: do not fly into the ground
	var floored: bool = false
	var agl: float = float(o.get("agl", INF))
	if bool(o.get("floor", false)) and is_finite(agl):
		var fl: Dictionary = floor_aim(s, aim, agl, n_cap, c, ic)
		aim = fl["aim"]
		floored = bool(fl["floored"])
	# ---- the speed: it will not hang the airframe on its nose. Under 1.3 x the stall speed the aim's climb is taken
	# away, down to a shallow descent at 1.05 x, so the speed comes back before the wing lets go
	var vs: float = FlightModel.stall_speed(s.flap_pos, c)
	var slow_k: float = clampf((v / vs - float(ic.get("slow_low", 1.05))) / maxf(0.01, float(ic.get("slow_high", 1.3)) - float(ic.get("slow_low", 1.05))), 0.0, 1.0)
	var slowed: bool = false
	if s.gear_pos >= 0.5:
		slow_k = 1.0          # (the gear down: a take-off or a landing, the pilot's to fly slow)
	if slow_k < 1.0:
		var top: float = lerpf(deg_to_rad(float(ic.get("slow_pitch_deg", -10.0))), deg_to_rad(40.0), slow_k)
		if asin(clampf(aim.y, -1.0, 1.0)) > top:
			var af: Vector3 = Vector3(aim.x, 0.0, aim.z)
			af = af.normalized() if af.length() > 0.01 else Vector3(nose.x, 0.0, nose.z).normalized()
			aim = (af * cos(top) + Vector3.UP * sin(top)).normalized()
			slowed = true
	# ---- the lift wanted: the turn toward the aim, and gravity
	var e: Vector3 = aim - nose * aim.dot(nose)
	var ang: float = nose.angle_to(aim)
	var d: Vector3 = e.normalized() if e.length() > 0.0001 else Vector3.ZERO
	var up_perp: Vector3 = Vector3.UP - nose * Vector3.UP.dot(nose)      # gravity's share across the nose
	var gain: float = float(ic.get("turn_gain", 2.2)) * clampf(v / c.v_ref, 0.45, 1.3)
	var hold: Vector3 = up_perp * c.g
	var cap: float = n_cap * c.g
	# the turn asked, in the airframe's own axes. Up and down (the pull) at full gain: a target above or below the
	# nose needs no bank. Sideways softer close in (a small offset is a gentle bank; the drag rudders take the last of
	# it). Each less what the nose is already turning at, so it arrives without swinging through.
	var th_u: float = ang * d.dot(bs.y)
	var th_s: float = ang * d.dot(bs.x)
	var soft: float = absf(th_s) / (absf(th_s) + deg_to_rad(float(ic.get("soft_deg", 6.0))))
	var damp: float = float(ic.get("turn_damp", 0.35))
	var turn: Vector3 = bs.y * (v * (gain * th_u - damp * s.q)) + bs.x * (v * (gain * th_s * soft - damp * s.r))
	var lw: Vector3 = turn + hold
	if lw.length() > cap:
		# more than the wing may carry: keep what holds it up, give the turn what is left
		var tl: float = turn.length()
		if tl > 0.001:
			var tn: Vector3 = turn / tl
			var dh: float = tn.dot(hold)
			var disc: float = dh * dh - hold.length_squared() + cap * cap
			lw = tn * clampf(-dh + sqrt(disc), 0.0, tl) + hold if disc > 0.0 else hold * (cap / maxf(0.001, hold.length()))
		else:
			lw = hold * (cap / maxf(0.001, hold.length()))
	var up_des: Vector3 = lw.normalized() if lw.length() > 0.25 * c.g else bs.y
	var n_axis: float = lw.dot(bs.y) / c.g
	var roll_err: float = atan2(up_des.dot(bs.x), up_des.dot(bs.y))
	var n_cmd: float = clampf(n_axis, 0.0, n_cap)
	# a little below the nose: push, the wings held level, instead of rolling onto its back
	if absf(roll_err) > deg_to_rad(100.0) and ang < deg_to_rad(float(ic.get("push_cone_deg", 15.0))) and n_axis >= n_min:
		var lvl: Vector3 = up_perp.normalized() if up_perp.length() > 0.05 else bs.y
		roll_err = atan2(lvl.dot(bs.x), lvl.dot(bs.y))
		n_cmd = clampf(n_axis, n_min, n_cap)
	# A reversal can pull the jet over the top even with the aim level.
	# On Easy, unload as the actual climb reaches the aim's pitch limit
	# with little speed in hand. Keep the roll and any pull towards earth.
	var guard_speed := vs * float(ic.get("climb_guard_k", 0.0))
	if v < guard_speed and bs.y.y > 0.0 and s.gear_pos < 0.5:
		var limit := deg_to_rad(float(ic.get("aim_pitch_limit_deg", 55.0)))
		var steep := smoothstep(sin(limit - deg_to_rad(float(ic["climb_blend_deg"]))), sin(limit), s.vel.y / v)
		var unload := 1.0 - smoothstep(float(ic["climb_blend_ratio"]) * guard_speed, guard_speed, v)
		n_cmd = minf(n_cmd, n_cap * (1.0 - steep * unload))
	# ---- the stick
	var a_need: float = minf(FlightModel.alpha_for_g(n_cmd, v, s.flap_pos, lm, c), crit - margin)
	if slow_k < 1.0:
		# too slow to carry it: unload (a small angle of attack lets the nose fall to the flight path and the speed build)
		a_need = minf(a_need, lerpf(float(ic.get("slow_alpha_deg", 4.0)), crit - margin, slow_k * slow_k))
	var pitch: float = FlightModel.stick_for_alpha(a_need, s, c)
	var p_max: float = maxf(0.05, FlightModel.roll_rate_max(v, c))
	var roll: float = clampf((float(ic.get("roll_gain", 4.0)) * roll_err - float(ic.get("roll_damp", 0.25)) * s.p) / p_max, -1.0, 1.0)
	# the drag rudders: against the slip (a wing without a fin skids), and, with the nose nearly on the aim, they hold
	# the little slip that puts it the last of the way sideways
	var slip: float = 0.0
	if v > 5.0:
		slip = asin(clampf((bs.inverse() * s.vel).x / v, -1.0, 1.0))
	var slip_ref: float = deg_to_rad(maxf(1.0, c.rudder_slip))
	var fine: float = (1.0 - smoothstep(deg_to_rad(3.0), deg_to_rad(8.0), absf(th_s))) * (1.0 - smoothstep(deg_to_rad(8.0), deg_to_rad(16.0), ang))
	var slip_want: float = clampf(-th_s * float(ic.get("yaw_gain", 0.8)), -slip_ref * 0.8, slip_ref * 0.8) * fine
	var yaw: float = clampf(-slip_want / slip_ref + float(ic.get("slip_gain", 1.2)) * (slip - slip_want) / slip_ref, -1.0, 1.0)
	return {"pitch": pitch, "roll": roll, "yaw": yaw, "floor": floored, "slow": slowed, "n": n_cmd, "aim": aim}


## The aim the ground allows: `aim` itself with room below; lifted to the steepest descent that can still be pulled out
## of above floor_m; a pull-up when the room is spent. {aim, floored}.
static func floor_aim(s: JetRules.State, aim: Vector3, agl: float, n_cap: float, c: FlightModel.Cfg, ic: Dictionary) -> Dictionary:
	var v: float = maxf(1.0, s.vel.length())
	var floor_m: float = float(ic.get("floor_m", 25.0))
	var room: float = agl - floor_m
	var pull: float = c.g * maxf(0.6, n_cap - 1.0) / float(ic.get("floor_caution", 1.9))     # the pull-out's acceleration, with a margin
	var sink: float = maxf(0.0, -s.vel.y)
	var gamma: float = asin(clampf(sink / v, 0.0, 1.0))
	# the height a pull-out from this descent takes: the arc, plus the time to roll the wings level and load up
	var react: float = float(ic.get("floor_react_s", 0.6)) + absf(JetRules.bank_angle(s.basis)) / maxf(0.4, FlightModel.roll_rate_max(v, c))
	# (the airframe follows a shrinking aim a few degrees behind it: floor_lag_deg is that lag, taken off what is allowed)
	var lag: float = minf(deg_to_rad(float(ic.get("floor_lag_deg", 10.0))), gamma * float(ic.get("floor_lag_share", 0.3)))
	var need: float = v * v * (1.0 - cos(minf(gamma + lag, PI * 0.5))) / pull + sink * react
	var flat: Vector3 = Vector3(s.vel.x, 0.0, s.vel.z)
	flat = flat.normalized() if flat.length() > 1.0 else Vector3(-s.basis.z.x, 0.0, -s.basis.z.z).normalized()
	if room < need:
		return {"aim": (flat + Vector3.UP * 0.3).normalized(), "floored": true}
	# the steepest descent the room allows
	var cosg: float = clampf(1.0 - (room - sink * react) * pull / (v * v), -1.0, 1.0)
	var max_down: float = sin(maxf(0.0, acos(cosg) - lag))
	if aim.y < -max_down:
		var af: Vector3 = Vector3(aim.x, 0.0, aim.z)
		af = af.normalized() if af.length() > 0.01 else flat
		return {"aim": (af * sqrt(maxf(0.0, 1.0 - max_down * max_down)) + Vector3.DOWN * max_down).normalized(), "floored": true}
	return {"aim": aim, "floored": false}


## The stability assist for a hand on the stick (keys, a pad, the mouse as the stick): with the roll let go and the
## wings within `level_deg` of level it brings them level (small banks only: it never turns the airframe by itself or
## rights a steep bank). Returns the roll to add.
static func level_assist(s: JetRules.State, roll_in: float, ic: Dictionary) -> float:
	if absf(roll_in) > 0.05 or s.on_ground:
		return 0.0
	var bank: float = JetRules.bank_angle(s.basis)
	var lim: float = deg_to_rad(float(ic.get("level_deg", 20.0)))
	if absf(bank) > lim:
		return 0.0
	return clampf(-bank * float(ic.get("level_gain", 1.6)) - s.p * 0.3, -0.5, 0.5)


## The direction for a yaw and a pitch (radians; yaw as Node3D.rotation.y: + turns left; pitch + up).
static func dir_of(yaw: float, pitch: float) -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)) * Vector3.FORWARD


## [yaw, pitch] of a direction (dir_of's inverse).
static func angles_of(d: Vector3) -> Vector2:
	var n: Vector3 = d.normalized()
	return Vector2(atan2(-n.x, -n.z), asin(clampf(n.y, -1.0, 1.0)))
