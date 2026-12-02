class_name FlightModel
extends RefCounted
## T-331 (UPDATE 23 "WINGS", the owner: "The flight characteristics feel off. It should feel kinda like War Thunder"):
## the Ho 229's flight model. A small rigid-body model in forces and moments, pure (no scene, no physics queries):
## test_u23_flight_model drives it directly, JetFlight steps it once a physics tick through JetRules.step_air /
## step_ground. Every number is in data/gravelight/jet.json (Cfg.from_table); the equations, the constants' meanings
## and the measured numbers are in docs/u23/flight_model.md.
##
## Frame: the airframe's basis has -z the nose, +x the starboard wing, +y up through the canopy. Everything is per unit
## mass (accelerations), so there is no mass or inertia tensor: the moment equations are written in angular
## acceleration with their stiffness and damping scaled by dynamic pressure.
##
##   velocity is its own vector    the nose and the flight path differ by the angle of attack (pitch plane) and the
##                                 sideslip (yaw plane)
##   lift      wing_k V^2 CL(aoa)  CL is linear to the critical angle, then falls off softly to a flat plate's
##   drag      wing_k V^2 CD       CD = cd0 + k_induced CL^2 + gear + flaps + airbrake + drag rudders + post-stall
##   thrust    two engines, each with its own spool (slow up, faster down); thrust lapses with speed
##   pitch     the stick asks for an angle of attack (capped by the G limit); the airframe goes there like a damped
##             spring whose stiffness grows with speed^2 (mushy when slow, crisp when fast)
##   roll      the stick asks for a roll rate that peaks at roll_peak_v and stiffens above it; a first-order lag
##   yaw       weak weathercock stability (a flying wing has no fin), drag rudders, engine-out yaw, a slow wander
##   stall     past the critical angle: lift drops, drag climbs, the elevons lose their bite, a wing drops


## The model's constants (jet.json: aero, engine, handling, gear, flaps, airbrake, ground, fuel).
class Cfg:
	var g: float = 9.8
	# aero
	var wing_k: float = 0.0078          # lift acceleration per unit CL per (m/s)^2: rho S / (2 m)
	var cl_slope: float = 0.075         # CL per degree of angle of attack
	var alpha_zero: float = -1.0        # degrees: the zero-lift angle (a little camber)
	var alpha_crit: float = 15.0        # degrees: the critical angle of attack, flaps up
	var stall_soft: float = 6.0         # degrees over which the lift falls from its peak to the flat plate's
	var cl_post: float = 0.93           # the post-stall flat plate: CL = cl_post sin(2 aoa)
	var neg_scale: float = 0.75         # the critical angle upside down, as a share of alpha_crit
	var cd0: float = 0.026
	var k_induced: float = 0.14
	var cd_stall: float = 0.9           # post-stall: CD += cd_stall sin^2(aoa) x stallness
	var cy_beta: float = 0.35           # side force per radian of sideslip
	var ge_h: float = 8.0               # ground effect below this height (m)
	var ge_lift: float = 0.12           # its lift bonus on the ground
	var g_limit: float = 7.0            # the stick's pull is capped at this load factor
	var g_limit_neg: float = -3.0
	var g_overstress: float = 8.5       # past this the airframe is hurt
	var vne: float = 165.0              # never-exceed speed (m/s): past it the airframe is hurt
	var overstress_damage: float = 6.0  # airframe points per second per G over g_overstress / per 10 m/s over vne
	# T-363 (UPDATE 27) switches, true = UPDATE 23's model (aero.hurt_overstress / aero.hurt_overspeed / gear.hurt;
	# the Easy level turns them off through jet_assist.json)
	var hurt_overstress: bool = true    # past g_overstress the airframe is hurt
	var hurt_overspeed: bool = true     # past vne the airframe is hurt
	var hurt_gear: bool = true          # the gear in the wind above its limit is hurt and torn off
	var ceiling_soft: float = 600.0     # thrust fades between the soft and the hard ceiling (bounds)
	var ceiling: float = 700.0
	# engines
	var thrust_static: float = 12.0     # both engines, standing still (m/s^2)
	var thrust_lapse: float = 0.075     # lost per m/s of speed
	var thrust_min: float = 1.2
	var idle_n: float = 0.3             # idle RPM as a share of full
	var idle_thrust: float = 0.04       # thrust at idle as a share of full
	var thrust_exp: float = 1.4
	var spool_up_s: float = 6.0         # idle to full
	var spool_down_s: float = 3.0       # full to idle
	var start_s: float = 4.0            # stopped to idle
	var throttle_rate: float = 0.7      # the lever's travel per second on the keys
	var engine_yaw: float = 0.1        # yaw acceleration (rad/s^2) per m/s^2 of thrust difference
	var burn_idle: float = 0.12
	var burn_full: float = 0.62
	# handling
	var v_ref: float = 85.0
	var pitch_stiff: float = 16.0       # (rad/s)^2 at v_ref: the short period's natural frequency squared
	var pitch_damp: float = 4.8         # 1/s at v_ref
	var alpha_stick_max: float = 22.0   # degrees the raw stick can ask for (past the critical angle: it can stall)
	var alpha_stick_min: float = -8.0
	var assist_margin: float = 1.5      # with the assist on the stick stops this far under the critical angle
	var auto_trim: bool = true          # hands off = the angle of attack that carries the airframe's share of 1 g
	var trim_deg: float = 2.0           # the fixed trim when auto_trim is off
	var roll_peak: float = 150.0        # degrees/s at roll_peak_v
	var roll_peak_v: float = 85.0
	var roll_stiff_v: float = 70.0      # above roll_peak_v the rate falls as 1 / (1 + ((V - peak) / this)^2)
	var roll_tau: float = 0.22          # seconds for the roll rate to build
	var dihedral: float = 0.6           # roll acceleration (rad/s^2 per radian of sideslip) at v_ref
	var yaw_stiff: float = 4.5          # weathercock (rad/s)^2 at v_ref
	var yaw_damp: float = 1.8
	var rudder_slip: float = 6.0        # degrees of sideslip a full drag rudder holds
	var rudder_cd: float = 0.012
	var adverse_yaw: float = 0.05       # yaw acceleration against a roll, per rad/s of roll asked
	var wander: float = 1.2             # degrees the nose wanders in yaw
	var stall_roll: float = 55.0        # degrees/s^2 of wing drop in a full stall
	var stall_roll_free: float = 3.0    # how much longer the roll's lag is in a full stall (the wing drop runs on)
	var stall_pitch: float = 24.0       # degrees/s^2 of nose drop in a full stall
	var stall_authority: float = 0.35   # the elevons' bite left in a full stall
	var buffet_deg: float = 4.0         # the buffet starts this far under the critical angle
	var dmg_lift: float = 0.35          # lift lost per wing shot away
	var dmg_roll: float = 0.9           # roll acceleration (rad/s^2 at v_ref) per wing shot away
	var dmg_control: float = 0.6        # authority lost with the controls shot away
	# gear, flaps, airbrake
	var gear_time: float = 3.0
	var gear_cd: float = 0.03
	var gear_limit: float = 70.0        # m/s: down above this it is being torn off
	var gear_break_s: float = 5.0       # seconds 20 % over the limit until it goes
	var flap_time: float = 2.0
	var flap_cl_takeoff: float = 0.22
	var flap_cl_landing: float = 0.48
	var flap_cd: float = 0.045
	var flap_crit_drop: float = 1.5     # degrees the critical angle comes down at full flap
	var flap_limit: float = 78.0        # m/s: above it the air pushes them back up
	var brake_time: float = 0.6
	var brake_cd: float = 0.085
	# ground
	var roll_friction: float = 0.35
	var wheel_brake: float = 14.0
	var steer_deg: float = 28.0         # nosewheel: degrees/s at walking pace
	var steer_fade_v: float = 45.0
	var rotate_rate: float = 9.0        # degrees/s the nose comes up
	var tail_strike: float = 13.5       # degrees: the most the nose can come up on its wheels
	var nose_light: float = 0.5         # share of the clean stall speed where the elevons begin to lift the nose
	var nose_free: float = 0.8          # ... and where they hold it anywhere

	static func from_table(t: Dictionary) -> Cfg:
		var c: Cfg = Cfg.new()
		var a: Dictionary = t.get("aero", {})
		var e: Dictionary = t.get("engine", {})
		var h: Dictionary = t.get("handling", {})
		var gr: Dictionary = t.get("gear", {})
		var fl: Dictionary = t.get("flaps", {})
		var ab: Dictionary = t.get("airbrake", {})
		var gd: Dictionary = t.get("ground", {})
		var fu: Dictionary = t.get("fuel", {})
		var bd: Dictionary = t.get("bounds", {})
		c.g = float(a.get("gravity", c.g))
		c.wing_k = float(a.get("wing_k", c.wing_k))
		c.cl_slope = float(a.get("cl_slope", c.cl_slope))
		c.alpha_zero = float(a.get("alpha_zero_deg", c.alpha_zero))
		c.alpha_crit = float(a.get("alpha_crit_deg", c.alpha_crit))
		c.stall_soft = float(a.get("stall_soft_deg", c.stall_soft))
		c.cl_post = float(a.get("cl_post", c.cl_post))
		c.neg_scale = float(a.get("neg_scale", c.neg_scale))
		c.cd0 = float(a.get("cd0", c.cd0))
		c.k_induced = float(a.get("k_induced", c.k_induced))
		c.cd_stall = float(a.get("cd_stall", c.cd_stall))
		c.cy_beta = float(a.get("cy_beta", c.cy_beta))
		c.ge_h = float(a.get("ground_effect_h", c.ge_h))
		c.ge_lift = float(a.get("ground_effect_lift", c.ge_lift))
		c.g_limit = float(a.get("g_limit", c.g_limit))
		c.g_limit_neg = float(a.get("g_limit_neg", c.g_limit_neg))
		c.g_overstress = float(a.get("g_overstress", c.g_overstress))
		c.vne = float(a.get("vne", c.vne))
		c.overstress_damage = float(a.get("overstress_damage", c.overstress_damage))
		c.hurt_overstress = bool(a.get("hurt_overstress", c.hurt_overstress))
		c.hurt_overspeed = bool(a.get("hurt_overspeed", c.hurt_overspeed))
		c.hurt_gear = bool(gr.get("hurt", c.hurt_gear))
		c.ceiling_soft = float(bd.get("ceiling_soft", c.ceiling_soft))
		c.ceiling = float(bd.get("ceiling", c.ceiling))
		c.thrust_static = float(e.get("thrust_static", c.thrust_static))
		c.thrust_lapse = float(e.get("thrust_lapse", c.thrust_lapse))
		c.thrust_min = float(e.get("thrust_min", c.thrust_min))
		c.idle_n = float(e.get("idle_n", c.idle_n))
		c.idle_thrust = float(e.get("idle_thrust", c.idle_thrust))
		c.thrust_exp = float(e.get("thrust_exp", c.thrust_exp))
		c.spool_up_s = float(e.get("spool_up_s", c.spool_up_s))
		c.spool_down_s = float(e.get("spool_down_s", c.spool_down_s))
		c.start_s = float(e.get("start_s", c.start_s))
		c.throttle_rate = float(e.get("throttle_rate", c.throttle_rate))
		c.engine_yaw = float(e.get("engine_yaw", c.engine_yaw))
		c.burn_idle = float(fu.get("burn_idle", c.burn_idle))
		c.burn_full = float(fu.get("burn_full", c.burn_full))
		c.v_ref = float(h.get("v_ref", c.v_ref))
		c.pitch_stiff = float(h.get("pitch_stiff", c.pitch_stiff))
		c.pitch_damp = float(h.get("pitch_damp", c.pitch_damp))
		c.alpha_stick_max = float(h.get("alpha_stick_max_deg", c.alpha_stick_max))
		c.alpha_stick_min = float(h.get("alpha_stick_min_deg", c.alpha_stick_min))
		c.assist_margin = float(h.get("assist_margin_deg", c.assist_margin))
		c.auto_trim = bool(h.get("auto_trim", c.auto_trim))
		c.trim_deg = float(h.get("trim_deg", c.trim_deg))
		c.roll_peak = float(h.get("roll_peak_deg", c.roll_peak))
		c.roll_peak_v = float(h.get("roll_peak_v", c.roll_peak_v))
		c.roll_stiff_v = float(h.get("roll_stiff_v", c.roll_stiff_v))
		c.roll_tau = float(h.get("roll_tau", c.roll_tau))
		c.dihedral = float(h.get("dihedral", c.dihedral))
		c.yaw_stiff = float(h.get("yaw_stiff", c.yaw_stiff))
		c.yaw_damp = float(h.get("yaw_damp", c.yaw_damp))
		c.rudder_slip = float(h.get("rudder_slip_deg", c.rudder_slip))
		c.rudder_cd = float(h.get("rudder_cd", c.rudder_cd))
		c.adverse_yaw = float(h.get("adverse_yaw", c.adverse_yaw))
		c.wander = float(h.get("wander_deg", c.wander))
		c.stall_roll = float(h.get("stall_roll_deg", c.stall_roll))
		c.stall_roll_free = float(h.get("stall_roll_free", c.stall_roll_free))
		c.stall_pitch = float(h.get("stall_pitch_deg", c.stall_pitch))
		c.stall_authority = float(h.get("stall_authority", c.stall_authority))
		c.buffet_deg = float(h.get("buffet_deg", c.buffet_deg))
		c.dmg_lift = float(h.get("damage_lift", c.dmg_lift))
		c.dmg_roll = float(h.get("damage_roll", c.dmg_roll))
		c.dmg_control = float(h.get("damage_control", c.dmg_control))
		c.gear_time = float(gr.get("time_s", c.gear_time))
		c.gear_cd = float(gr.get("cd", c.gear_cd))
		c.gear_limit = float(gr.get("limit_speed", c.gear_limit))
		c.gear_break_s = float(gr.get("break_s", c.gear_break_s))
		c.flap_time = float(fl.get("time_s", c.flap_time))
		c.flap_cl_takeoff = float(fl.get("cl_takeoff", c.flap_cl_takeoff))
		c.flap_cl_landing = float(fl.get("cl_landing", c.flap_cl_landing))
		c.flap_cd = float(fl.get("cd_landing", c.flap_cd))
		c.flap_crit_drop = float(fl.get("alpha_crit_drop_deg", c.flap_crit_drop))
		c.flap_limit = float(fl.get("limit_speed", c.flap_limit))
		c.brake_time = float(ab.get("time_s", c.brake_time))
		c.brake_cd = float(ab.get("cd", c.brake_cd))
		c.roll_friction = float(gd.get("roll_friction", c.roll_friction))
		c.wheel_brake = float(gd.get("wheel_brake", c.wheel_brake))
		c.steer_deg = float(gd.get("steer_deg", c.steer_deg))
		c.steer_fade_v = float(gd.get("steer_fade_v", c.steer_fade_v))
		c.rotate_rate = float(gd.get("rotate_rate_deg", c.rotate_rate))
		c.tail_strike = float(gd.get("tail_strike_deg", c.tail_strike))
		c.nose_light = float(gd.get("nose_light", c.nose_light))
		c.nose_free = float(gd.get("nose_free", c.nose_free))
		return c


# ================================================================== the coefficients

## The lift the flaps add at position `flap` (0 up, 0.5 take-off, 1 landing).
static func flap_cl(flap: float, c: Cfg) -> float:
	if flap <= 0.5:
		return c.flap_cl_takeoff * flap / 0.5
	return lerpf(c.flap_cl_takeoff, c.flap_cl_landing, (flap - 0.5) / 0.5)


## The critical angle of attack (degrees) with the flaps at `flap`.
static func crit_alpha(flap: float, c: Cfg) -> float:
	return c.alpha_crit - c.flap_crit_drop * flap


## The most lift coefficient there is with the flaps at `flap` (at the critical angle).
static func cl_max(flap: float, c: Cfg) -> float:
	return c.cl_slope * (crit_alpha(flap, c) - c.alpha_zero) + flap_cl(flap, c)


## How far past the critical angle `alpha` (degrees) is: 0 flying, 1 fully stalled (either side up).
static func stallness(alpha: float, flap: float, c: Cfg) -> float:
	var crit: float = crit_alpha(flap, c)
	if alpha >= 0.0:
		return smoothstep(crit, crit + c.stall_soft, alpha)
	var neg: float = -c.alpha_crit * c.neg_scale
	return smoothstep(-neg, -neg + c.stall_soft, -alpha)


## The lift coefficient at `alpha` degrees: linear up to the critical angle, then a soft fall to a flat plate's.
static func cl(alpha: float, flap: float, c: Cfg) -> float:
	var dcl: float = flap_cl(flap, c)
	var lin: float = c.cl_slope * (alpha - c.alpha_zero) + dcl
	var plate: float = c.cl_post * sin(2.0 * deg_to_rad(clampf(alpha, -90.0, 90.0)))
	var crit: float = crit_alpha(flap, c)
	if alpha > crit:
		return lerpf(c.cl_slope * (crit - c.alpha_zero) + dcl, plate, smoothstep(crit, crit + c.stall_soft, alpha))
	var neg: float = -c.alpha_crit * c.neg_scale
	if alpha < neg:
		return lerpf(c.cl_slope * (neg - c.alpha_zero) + dcl, plate, smoothstep(-neg, -neg + c.stall_soft, -alpha))
	return lin


## The drag coefficient: parasitic + induced + what hangs in the wind + the post-stall plate.
static func cd(alpha: float, cl_now: float, s: JetRules.State, yaw_in: float, c: Cfg) -> float:
	var sa: float = sin(deg_to_rad(clampf(alpha, -90.0, 90.0)))
	return c.cd0 + c.k_induced * cl_now * cl_now + c.gear_cd * s.gear_pos + c.flap_cd * s.flap_pos * s.flap_pos \
		+ c.brake_cd * s.brake_pos + c.rudder_cd * absf(yaw_in) + c.cd_stall * sa * sa * stallness(alpha, s.flap_pos, c)


## The 1 g stall speed (m/s) with the flaps at `flap`.
static func stall_speed(flap: float, c: Cfg) -> float:
	return sqrt(c.g / (c.wing_k * cl_max(flap, c)))


## The angle of attack (degrees) that carries load factor `n` at `speed` (below the stall; may exceed the critical
## angle when the speed cannot carry it).
static func alpha_for_g(n: float, speed: float, flap: float, lift_mult: float, c: Cfg) -> float:
	var qk: float = maxf(0.001, c.wing_k * speed * speed * maxf(0.05, lift_mult))
	return c.alpha_zero + (n * c.g / qk - flap_cl(flap, c)) / c.cl_slope


## Both engines' thrust at full power at `speed` (m/s^2), before the ceiling.
static func thrust_at(speed: float, c: Cfg) -> float:
	return maxf(c.thrust_min, c.thrust_static - c.thrust_lapse * speed)


## The most roll rate (rad/s) the stick has at `speed`.
static func roll_rate_max(speed: float, c: Cfg) -> float:
	var over: float = maxf(0.0, speed - c.roll_peak_v) / maxf(1.0, c.roll_stiff_v)
	return deg_to_rad(c.roll_peak) * minf(1.0, speed / maxf(1.0, c.roll_peak_v)) / (1.0 + over * over)


## What the wing has left with battle damage (State.wing_loss_l / _r, 0..1 each).
static func lift_mult(s: JetRules.State, c: Cfg) -> float:
	return clampf(1.0 - c.dmg_lift * (s.wing_loss_l + s.wing_loss_r), 0.2, 1.0)


## The angles of attack (degrees) the stick's ends ask for now: [hands off (trim), full back, full forward]. Full back
## is capped by the G limit (the controls grow heavy with speed) and, with the assist on, kept under the critical angle.
static func stick_range(s: JetRules.State, c: Cfg) -> Array:
	var v: float = s.vel.length()
	var lm: float = lift_mult(s, c)
	var crit: float = crit_alpha(s.flap_pos, c)
	var up: float = minf(c.alpha_stick_max, alpha_for_g(c.g_limit, v, s.flap_pos, lm, c))
	if s.assist:
		up = minf(up, crit - c.assist_margin)
	var dn: float = maxf(c.alpha_stick_min, alpha_for_g(c.g_limit_neg, v, s.flap_pos, lm, c))
	var trim: float = c.trim_deg
	if c.auto_trim:
		trim = alpha_for_g(clampf(s.basis.y.y, 0.0, 1.0), v, s.flap_pos, lm, c)
	trim = clampf(trim + s.trim_offset, dn, minf(up, crit - 2.0))
	return [trim, maxf(up, trim), minf(dn, trim)]


## The angle of attack (degrees) the stick at `stick` (-1..1) asks for.
static func alpha_cmd(stick: float, s: JetRules.State, c: Cfg) -> float:
	var r: Array = stick_range(s, c)
	var st: float = clampf(stick, -1.0, 1.0)
	if st >= 0.0:
		return lerpf(float(r[0]), float(r[1]), st)
	return lerpf(float(r[0]), float(r[2]), -st)


## The stick (-1..1) that asks for `alpha` degrees: alpha_cmd's inverse (the instructor's way to ask for a load).
static func stick_for_alpha(alpha: float, s: JetRules.State, c: Cfg) -> float:
	var r: Array = stick_range(s, c)
	var trim: float = r[0]
	if alpha >= trim:
		return clampf((alpha - trim) / maxf(0.01, float(r[1]) - trim), 0.0, 1.0)
	return -clampf((trim - alpha) / maxf(0.01, trim - float(r[2])), 0.0, 1.0)


# ================================================================== the engines and the things that move

## Throttle, the two spools, the fuel; returns [left thrust, right thrust] in m/s^2 along the nose.
static func engines(s: JetRules.State, inp: Dictionary, dt: float, c: Cfg) -> Array:
	if inp.has("throttle_set"):
		s.throttle = clampf(float(inp["throttle_set"]), 0.0, 1.0)
	else:
		s.throttle = clampf(s.throttle + float(inp.get("throttle", 0.0)) * c.throttle_rate * dt, 0.0, 1.0)
	var v: float = s.vel.length()
	var full: float = thrust_at(v, c) * (1.0 - smoothstep(c.ceiling_soft, c.ceiling, s.pos.y))
	var out: Array = [0.0, 0.0]
	var burn_rate: float = s.fuel_leak
	for i: int in 2:
		var running: bool = s.eng_on and s.fuel > 0.0 and bool(s.eng_ok[i])
		var target: float = (c.idle_n + (1.0 - c.idle_n) * s.throttle) if running else 0.0
		var n: float = float(s.eng_n[i])
		var rate: float = (1.0 - c.idle_n) / maxf(0.1, c.spool_down_s)
		if n < target:
			rate = c.idle_n / maxf(0.1, c.start_s) if n < c.idle_n else (1.0 - c.idle_n) / maxf(0.1, c.spool_up_s)
		n = move_toward(n, target, rate * dt)
		s.eng_n[i] = n
		if running and n >= c.idle_n * 0.98:
			var frac: float = clampf((n - c.idle_n) / (1.0 - c.idle_n), 0.0, 1.0)
			out[i] = 0.5 * full * (c.idle_thrust + (1.0 - c.idle_thrust) * pow(frac, c.thrust_exp))
			burn_rate += 0.5 * lerpf(c.burn_idle, c.burn_full, frac)
		elif running:
			burn_rate += 0.5 * c.burn_idle
	s.fuel = maxf(0.0, s.fuel - burn_rate * dt)
	s.engine = s.fuel > 0.0 and (bool(s.eng_ok[0]) or bool(s.eng_ok[1]))
	s.thrust_l = float(out[0])
	s.thrust_r = float(out[1])
	return out


## Gear, flaps and airbrake travel toward where their levers are; the air's limits on them.
static func actuators(s: JetRules.State, dt: float, c: Cfg) -> void:
	var v: float = s.vel.length()
	if not s.gear_broken:
		s.gear_pos = move_toward(s.gear_pos, 1.0 if s.gear_down else 0.0, dt / maxf(0.1, c.gear_time))
	# the gear in the wind above its limit: it is being torn off (20 % over the limit lasts gear_break_s)
	if s.gear_pos > 0.05 and not s.on_ground and v > c.gear_limit and c.hurt_gear:
		s.gear_stress += dt * ((v / c.gear_limit - 1.0) / 0.2) / maxf(0.1, c.gear_break_s)
		s.damage_pending += c.overstress_damage * 0.5 * dt
		if s.gear_stress >= 1.0 and not s.gear_broken:
			s.gear_broken = true
			s.gear_pos = 0.0
			s.gear_down = false
			s.damage_pending += 15.0
	else:
		s.gear_stress = maxf(0.0, s.gear_stress - dt * 0.1)
	# the flaps: the air pushes them back up above their limit (full flap at the limit, none at 1.35 x)
	var want: float = clampf(float(s.flap_detent) * 0.5, 0.0, 1.0)
	var blown: float = clampf(1.0 - (v - c.flap_limit) / (c.flap_limit * 0.35), 0.0, 1.0)
	s.flap_pos = move_toward(s.flap_pos, minf(want, blown), dt / maxf(0.1, c.flap_time))
	s.brake_pos = move_toward(s.brake_pos, 1.0 if s.airbrake else 0.0, dt / maxf(0.05, c.brake_time))


# ================================================================== the air

## One tick of flight. `inp`: pitch -1..1 (+ back: nose up), roll -1..1 (+ right wing down), yaw -1..1 (+ nose right:
## the right drag rudder), throttle -1..1 (the lever's travel asked) or throttle_set 0..1, agl (metres over the ground
## for the ground effect; INF when not known). Moves the whole state. Ground contact is the caller's to find.
static func step_air(s: JetRules.State, inp: Dictionary, dt: float, c: Cfg) -> void:
	var n: int = 2 if dt > 1.0 / 90.0 else 1
	for i: int in n:
		_air(s, inp, dt / float(n), c)


static func _air(s: JetRules.State, inp: Dictionary, dt: float, c: Cfg) -> void:
	s.t += dt
	var thr: Array = engines(s, inp, dt, c)
	actuators(s, dt, c)
	var bs: Basis = s.basis.orthonormalized()
	var nose: Vector3 = -bs.z
	var v: float = s.vel.length()
	var pitch_in: float = clampf(float(inp.get("pitch", 0.0)), -1.0, 1.0)
	var roll_in: float = clampf(float(inp.get("roll", 0.0)), -1.0, 1.0)
	var yaw_in: float = clampf(float(inp.get("yaw", 0.0)), -1.0, 1.0)
	var ctl: float = 1.0 - c.dmg_control * clampf(s.control_loss, 0.0, 1.0)
	# ---- where the air comes from
	var alpha: float = 0.0
	var beta: float = 0.0
	var vhat: Vector3 = nose
	if v > 0.5:
		vhat = s.vel / v
		var local: Vector3 = bs.inverse() * s.vel
		alpha = rad_to_deg(atan2(-local.y, -local.z))
		beta = asin(clampf(local.x / v, -1.0, 1.0))
	var lift_dir: Vector3 = bs.x.cross(vhat)
	if lift_dir.length() < 0.01:
		lift_dir = bs.y
	lift_dir = lift_dir.normalized()
	var side_dir: Vector3 = vhat.cross(lift_dir)
	# ---- forces (accelerations)
	var qk: float = c.wing_k * v * v
	var lm: float = lift_mult(s, c)
	var agl: float = float(inp.get("agl", INF))
	var ge: float = 1.0
	if agl < c.ge_h:
		var k: float = 1.0 - clampf(agl / c.ge_h, 0.0, 1.0)
		ge = 1.0 + c.ge_lift * k * k
	var st: float = stallness(alpha, s.flap_pos, c)
	var cl_now: float = cl(alpha, s.flap_pos, c)
	var lift: float = qk * cl_now * lm * ge
	var drag: float = qk * cd(alpha, cl_now, s, yaw_in, c)
	var side: float = -qk * c.cy_beta * beta
	var thrust: float = float(thr[0]) + float(thr[1])
	var aero: Vector3 = lift_dir * lift - vhat * drag + side_dir * side + nose * thrust
	var acc: Vector3 = aero + Vector3.DOWN * c.g
	# ---- how fast the flight path itself turns, in the airframe's axes (what the dampers work against)
	var w_path: Vector3 = Vector3.ZERO
	if v > 3.0:
		w_path = bs.inverse() * (s.vel.cross(acc) / (v * v))
	# ---- moments (angular accelerations), scaled by dynamic pressure
	var qs: float = clampf((v / c.v_ref) * (v / c.v_ref), 0.03, 3.5)
	var sq: float = sqrt(qs)
	# pitch: a damped spring to the angle of attack the stick asks for; in a stall the elevons lose their bite and
	# the nose falls
	var a_cmd: float = alpha_cmd(pitch_in, s, c)
	var bite: float = ctl * lerpf(1.0, c.stall_authority, st)
	var q_dot: float = c.pitch_stiff * qs * bite * deg_to_rad(a_cmd - alpha) - c.pitch_damp * sq * (s.q - w_path.x)
	if alpha >= 0.0:
		q_dot -= deg_to_rad(c.stall_pitch) * st
	else:
		q_dot += deg_to_rad(c.stall_pitch) * st
	# roll: the rate the stick asks for, building over roll_tau; the dihedral's answer to a slip; a shot-up wing's
	# pull; the wing that drops in a stall
	var p_cmd: float = roll_in * roll_rate_max(v, c) * ctl * (1.0 - 0.5 * st)
	var p_dot: float = (p_cmd - s.p) / (maxf(0.02, c.roll_tau) * (1.0 + c.stall_roll_free * st))   # (a stalled wing damps a roll less)
	p_dot -= c.dihedral * qs * beta
	p_dot -= (s.wing_loss_l - s.wing_loss_r) * c.dmg_roll * qs
	if st > 0.02:
		if s.stall_side == 0:
			s.stall_side = 1 if (s.p * 0.5 + beta + (s.wing_loss_r - s.wing_loss_l) - 0.001) > 0.0 else -1
		p_dot += deg_to_rad(c.stall_roll) * st * float(s.stall_side)
	else:
		s.stall_side = 0
	# yaw: the weak weathercock of a wing without a fin, about a nose that wanders a little; the drag rudder holds a
	# slip; an engine out yaws toward the dead one; a roll asked drags the nose the other way
	var wander: float = deg_to_rad(c.wander) * 0.5 * (sin(0.53 * s.t) + sin(1.31 * s.t + 1.7))
	var r_dot: float = c.yaw_stiff * qs * (beta - wander + deg_to_rad(c.rudder_slip) * yaw_in * ctl) - c.yaw_damp * sq * (s.r + w_path.y)
	r_dot -= c.engine_yaw * (float(thr[1]) - float(thr[0]))
	r_dot -= c.adverse_yaw * p_cmd
	s.q += q_dot * dt
	s.p += p_dot * dt
	s.r += r_dot * dt
	bs = bs.rotated(bs.x, s.q * dt)
	bs = bs.rotated(-bs.z, s.p * dt)
	bs = bs.rotated(bs.y, -s.r * dt)
	s.basis = bs.orthonormalized()
	# ---- the path
	s.vel += acc * dt
	s.pos += s.vel * dt
	# ---- what the pilot feels and the airframe suffers
	s.aoa = alpha
	s.slip = rad_to_deg(beta)
	s.g_load = aero.dot(bs.y) / c.g
	s.stall = st
	var crit: float = crit_alpha(s.flap_pos, c)
	s.buffet = maxf(smoothstep(crit - c.buffet_deg, crit, alpha), smoothstep(c.alpha_crit * c.neg_scale - c.buffet_deg, c.alpha_crit * c.neg_scale, -alpha))
	if absf(s.g_load) > c.g_overstress and c.hurt_overstress:
		s.damage_pending += c.overstress_damage * (absf(s.g_load) - c.g_overstress) * dt
	if v > c.vne and c.hurt_overspeed:
		s.damage_pending += c.overstress_damage * (v - c.vne) / 10.0 * dt


# ================================================================== the ground

## One tick on its wheels. `inp` as step_air plus brake 0..1 (the wheel brakes). The nosewheel steers (yaw, and the
## roll keys help), the nose comes up when the stick asks and the elevons have the air to lift it (not at a set speed),
## and it flies when the wing carries its weight: true on the tick it lifts off. `ground_y`: the ground under it.
static func step_ground(s: JetRules.State, inp: Dictionary, dt: float, c: Cfg, ground_y: float) -> bool:
	s.t += dt
	var thr: Array = engines(s, inp, dt, c)
	actuators(s, dt, c)
	s.gear_pos = 1.0 if not s.gear_broken else s.gear_pos
	s.gear_down = not s.gear_broken
	var flat: Vector3 = Vector3(-s.basis.z.x, 0.0, -s.basis.z.z)
	flat = flat.normalized() if flat.length() > 0.2 else Vector3.FORWARD
	var v: float = maxf(0.0, s.vel.dot(flat))
	var pitch_in: float = clampf(float(inp.get("pitch", 0.0)), -1.0, 1.0)
	var yaw_in: float = clampf(float(inp.get("yaw", 0.0)) + float(inp.get("roll", 0.0)) * 0.5, -1.0, 1.0)
	# the nose: up toward what the stick asks once the elevons have air, down on its wheel when they have not
	var vs: float = stall_speed(0.0, c)
	var auth: float = clampf((v / vs - c.nose_light) / maxf(0.01, c.nose_free - c.nose_light), 0.0, 1.0)
	var top: float = minf(c.tail_strike, (crit_alpha(s.flap_pos, c) - c.assist_margin) if s.assist else c.alpha_stick_max)
	var want: float = maxf(0.0, pitch_in) * top * auth
	s.ground_pitch = move_toward(s.ground_pitch, want, c.rotate_rate * (0.35 + 0.65 * auth) * dt)
	var alpha: float = s.ground_pitch
	var qk: float = c.wing_k * v * v
	var cl_now: float = cl(alpha, s.flap_pos, c)
	var lift: float = qk * cl_now * lift_mult(s, c) * (1.0 + c.ge_lift)
	var drag: float = qk * cd(alpha, cl_now, s, 0.0, c)
	var weight_on_wheels: float = clampf(1.0 - lift / c.g, 0.0, 1.0)
	var a: float = float(thr[0]) + float(thr[1]) - drag
	if v > 0.05:
		a -= c.roll_friction * weight_on_wheels
		a -= c.wheel_brake * clampf(float(inp.get("brake", 0.0)), 0.0, 1.0) * weight_on_wheels
	v = maxf(0.0, v + a * dt)
	var steer: float = deg_to_rad(c.steer_deg) * yaw_in * clampf(v / 6.0, 0.0, 1.0) / (1.0 + (v / maxf(1.0, c.steer_fade_v)) * (v / maxf(1.0, c.steer_fade_v)))
	flat = flat.rotated(Vector3.UP, -steer * dt)
	s.basis = Basis.looking_at(flat, Vector3.UP)
	s.basis = s.basis.rotated(s.basis.x, deg_to_rad(s.ground_pitch))
	s.p = 0.0
	s.r = steer
	s.q = 0.0
	s.aoa = alpha
	s.slip = 0.0
	s.g_load = 1.0
	s.stall = 0.0
	s.buffet = 0.0
	s.stall_side = 0
	s.pos += flat * v * dt
	s.pos.y = ground_y
	s.vel = flat * v
	if lift > c.g and v > 5.0:
		s.on_ground = false
		s.vel = flat * v + Vector3.UP * (lift - c.g) * dt
		return true
	return false


## Sets a state flying at `speed` along its nose, trimmed (the angle of attack that carries 1 g, the nose pitched up
## by it so the path is level when the basis is): tests, the smokes' placements, a mid-air start.
static func trim_level(s: JetRules.State, speed: float, c: Cfg) -> void:
	s.on_ground = false
	var a: float = clampf(alpha_for_g(clampf(s.basis.y.y, 0.0, 1.0), speed, s.flap_pos, lift_mult(s, c), c), c.alpha_stick_min, crit_alpha(s.flap_pos, c) - 1.0)
	var path: Vector3 = -s.basis.z
	s.basis = s.basis.rotated(s.basis.x, deg_to_rad(a)).orthonormalized()
	s.vel = path * speed
	s.p = 0.0
	s.q = 0.0
	s.r = 0.0
	s.aoa = a
	s.g_load = 1.0
	s.stall = 0.0
	s.buffet = 0.0
	s.ground_pitch = 0.0
