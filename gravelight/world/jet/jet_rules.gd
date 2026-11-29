class_name JetRules
extends RefCounted
## T-295: the Ho 229's flight maths, pure (no scene, no physics queries): test_t295_flight drives these directly and
## JetFlight calls them once a physics tick. Numbers: data/gravelight/jet.json ("flight", "fuel", "landing", "bounds").
##
## The model is arcade-but-weighty: the airframe flies along its nose at `speed`, which thrust (throttle, while there
## is fuel), drag (speed squared) and gravity along the nose (a dive gains, a climb bleeds) change. The stick turns the
## nose at rates scaled by `authority` (nothing at a standstill, all of it from cruise speed up); a bank turns the
## heading by itself (bank_turn); with no roll input the wings come back level (auto_level). Below stall speed in the
## air the nose drops and it sinks: the player must dive to get speed back.


## The jet's state, one value of these per flight (JetFlight owns it).
class State:
	var pos: Vector3 = Vector3.ZERO
	var basis: Basis = Basis.IDENTITY
	var speed: float = 0.0
	var sink: float = 0.0              # m/s straight down on top of the flight path (stall, low speed)
	var throttle: float = 0.0
	var fuel: float = 100.0
	var on_ground: bool = true
	var engine: bool = true            # false once the tank is dry

	func fwd() -> Vector3:
		return -basis.z

	func velocity() -> Vector3:
		return fwd() * speed + Vector3.DOWN * sink


## How much of the stick's rate the airframe has at `speed`: 0.15 at a crawl, rising to 1 at cruise.
static func authority(speed: float, f: Dictionary) -> float:
	var stall: float = float(f.get("stall_speed", 34.0))
	var cruise: float = float(f.get("cruise_speed", 70.0))
	return clampf(0.15 + 0.85 * (speed - stall * 0.6) / maxf(1.0, cruise - stall * 0.6), 0.15, 1.0)


## Fuel after `dt` at `throttle` (0..1): [fuel left, engine still running].
static func burn(fuel: float, throttle: float, dt: float, fc: Dictionary) -> Array:
	if fuel <= 0.0:
		return [0.0, false]
	var rate: float = lerpf(float(fc.get("burn_idle", 0.12)), float(fc.get("burn_full", 0.62)), clampf(throttle, 0.0, 1.0))
	var left: float = maxf(0.0, fuel - rate * dt)
	return [left, left > 0.0]


## The speed change per second along the nose.
static func accel(speed: float, throttle: float, engine: bool, fwd_y: float, f: Dictionary) -> float:
	var thrust: float = float(f.get("thrust", 15.0)) * clampf(throttle, 0.0, 1.0) if engine else 0.0
	var drag: float = float(f.get("drag", 0.00165)) * speed * speed
	return thrust - drag - float(f.get("gravity", 9.8)) * fwd_y


## Is the airframe stalled (in the air, slower than stall speed)?
static func stalled(s: State, f: Dictionary) -> bool:
	return not s.on_ground and s.speed < float(f.get("stall_speed", 34.0))


## One tick of the air: `inp` = {pitch -1..1 (+ nose up), roll -1..1 (+ right wing down), yaw -1..1 (+ right),
## throttle -1..1 (the change asked for)}. Moves the state (pos too). Ground contact is the caller's to find.
static func step_air(s: State, inp: Dictionary, dt: float, f: Dictionary, fc: Dictionary) -> void:
	s.throttle = clampf(s.throttle + float(inp.get("throttle", 0.0)) * float(f.get("throttle_rate", 0.55)) * dt, 0.0, 1.0)
	var b: Array = burn(s.fuel, s.throttle, dt, fc)
	s.fuel = float(b[0])
	s.engine = bool(b[1])
	var auth: float = authority(s.speed, f)
	var pitch_in: float = clampf(float(inp.get("pitch", 0.0)), -1.0, 1.0)
	var roll_in: float = clampf(float(inp.get("roll", 0.0)), -1.0, 1.0)
	var yaw_in: float = clampf(float(inp.get("yaw", 0.0)), -1.0, 1.0)
	var bs: Basis = s.basis.orthonormalized()
	# the stick: about the airframe's own axes
	bs = bs.rotated(bs.x, deg_to_rad(float(f.get("pitch_rate", 70.0))) * auth * pitch_in * dt)
	bs = bs.rotated(-bs.z, deg_to_rad(float(f.get("roll_rate", 150.0))) * auth * roll_in * dt)   # (+ about the nose: the right wing goes down)
	bs = bs.rotated(bs.y, -deg_to_rad(float(f.get("yaw_rate", 28.0))) * auth * yaw_in * dt)
	# a bank turns the heading (about the world's up), and with the stick centred the wings come back level
	var roll_now: float = bank_angle(bs)
	bs = bs.rotated(Vector3.UP, -sin(roll_now) * float(f.get("bank_turn", 0.95)) * auth * dt)
	if absf(roll_in) < 0.05:
		var level: float = -roll_now * minf(1.0, float(f.get("auto_level", 1.4)) * dt)
		bs = bs.rotated(-bs.z, level)
	# a stall: the nose falls toward 25 degrees down
	if stalled(s, f):
		var nose: float = asin(clampf(-bs.z.y, -1.0, 1.0))
		var want: float = deg_to_rad(-25.0)
		if nose > want:
			bs = bs.rotated(bs.x, -deg_to_rad(float(f.get("stall_pitch_rate", 32.0))) * dt)
	s.basis = bs.orthonormalized()
	var a: float = accel(s.speed, s.throttle, s.engine, s.fwd().y, f)
	s.speed = clampf(s.speed + a * dt, 0.0, float(f.get("dive_speed", 125.0)))
	# sink: below the stall it falls; just above it, a little
	var stall: float = float(f.get("stall_speed", 34.0))
	var want_sink: float = 0.0
	if s.speed < stall:
		want_sink = (stall - s.speed) * float(f.get("stall_sink", 0.55)) + 2.0
	elif s.speed < stall * 1.3:
		want_sink = (stall * 1.3 - s.speed) * float(f.get("low_speed_sink", 0.18))
	s.sink = move_toward(s.sink, want_sink, 9.8 * dt)
	s.pos += s.velocity() * dt


## One tick on the runway: the throttle and the brakes set the speed, the yaw (rudder / nosewheel) steers, the nose
## comes up only once rotate_speed is reached and the stick is pulled; true when it lifts off.
static func step_ground(s: State, inp: Dictionary, dt: float, f: Dictionary, fc: Dictionary, ground_y: float) -> bool:
	s.throttle = clampf(s.throttle + float(inp.get("throttle", 0.0)) * float(f.get("throttle_rate", 0.55)) * dt, 0.0, 1.0)
	var b: Array = burn(s.fuel, s.throttle, dt, fc)
	s.fuel = float(b[0])
	s.engine = bool(b[1])
	var a: float = accel(s.speed, s.throttle, s.engine, 0.0, f) - float(f.get("ground_friction", 0.6))
	if float(inp.get("throttle", 0.0)) < -0.5 and s.throttle <= 0.01:
		a -= float(f.get("brake", 9.0))
	s.speed = maxf(0.0, s.speed + a * dt)
	var flat: Vector3 = Vector3(-s.basis.z.x, 0.0, -s.basis.z.z).normalized()
	if flat.length() < 0.5:
		flat = Vector3.FORWARD
	var yaw_in: float = clampf(float(inp.get("yaw", 0.0)) + float(inp.get("roll", 0.0)) * 0.5, -1.0, 1.0)
	flat = flat.rotated(Vector3.UP, -deg_to_rad(float(f.get("ground_yaw_rate", 22.0))) * yaw_in * dt * clampf(s.speed / 10.0, 0.0, 1.0))
	s.basis = Basis.looking_at(flat, Vector3.UP)
	s.sink = 0.0
	s.pos += flat * s.speed * dt
	s.pos.y = ground_y
	if s.speed >= float(f.get("rotate_speed", 40.0)) and float(inp.get("pitch", 0.0)) > 0.3:
		s.on_ground = false
		s.basis = s.basis.rotated(s.basis.x, deg_to_rad(6.0))
		return true
	return false


## The bank (roll) angle of a basis in radians: + right wing down.
static func bank_angle(b: Basis) -> float:
	var fwd: Vector3 = -b.z
	var right_level: Vector3 = fwd.cross(Vector3.UP)
	if right_level.length() < 0.01:
		return 0.0
	right_level = right_level.normalized()
	var up_level: Vector3 = right_level.cross(fwd).normalized()
	return atan2(-b.x.dot(up_level), b.x.dot(right_level))


## The nose's pitch above the horizon in radians.
static func pitch_angle(b: Basis) -> float:
	return asin(clampf(-b.z.y, -1.0, 1.0))


## Is a touchdown at this state a landing (inside the strip, slow, level, gentle) or a crash?
static func touchdown_ok(s: State, on_strip: bool, lc: Dictionary) -> bool:
	if not on_strip:
		return false
	if s.speed > float(lc.get("max_speed", 52.0)):
		return false
	var vs: float = -s.velocity().y
	if vs > float(lc.get("max_sink", 7.5)):
		return false
	var p: float = rad_to_deg(pitch_angle(s.basis))
	if p > float(lc.get("max_pitch_deg", 16.0)) or p < float(lc.get("min_pitch_deg", -6.0)):
		return false
	return absf(rad_to_deg(bank_angle(s.basis))) <= float(lc.get("max_roll_deg", 15.0))


## Is the flat point `p` on the strip {center, dir, length, width}, grown by `margin_w` m each side and
## `margin_l` m at each end (the landing's allowance: the grass beside a short strip is still the field)?
static func on_strip(p: Vector3, strip: Dictionary, margin_w: float = 0.0, margin_l: float = 0.0) -> bool:
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var d: Vector3 = strip.get("dir", Vector3.FORWARD)
	d = Vector3(d.x, 0.0, d.z).normalized()
	var off: Vector3 = Vector3(p.x - c.x, 0.0, p.z - c.z)
	var along: float = off.dot(d)
	var across: float = off.dot(d.cross(Vector3.UP))
	return absf(along) <= float(strip.get("length", 240.0)) * 0.5 + margin_l and absf(across) <= float(strip.get("width", 26.0)) * 0.5 + margin_w


## The bounds: 0 inside warn_m, 1 between warn_m and turn_m (warn), 2 past turn_m (turned home).
static func bounds_state(p: Vector3, bc: Dictionary) -> int:
	var c: Array = bc.get("center", [12.0, 20.0])
	var r: float = Vector2(p.x - float(c[0]), p.z - float(c[1])).length()
	if r > float(bc.get("turn_m", 265.0)):
		return 2
	if r > float(bc.get("warn_m", 230.0)):
		return 1
	return 0


## The roll input that turns the nose toward the map centre (the auto-turn past turn_m), -1..1.
static func home_roll(s: State, bc: Dictionary) -> float:
	var c: Array = bc.get("center", [12.0, 20.0])
	var to_c: Vector3 = Vector3(float(c[0]) - s.pos.x, 0.0, float(c[1]) - s.pos.z).normalized()
	var fwd: Vector3 = Vector3(s.fwd().x, 0.0, s.fwd().z).normalized()
	var side: float = fwd.cross(to_c).y   # + = the centre is to the left
	var want_bank: float = clampf(-side * 1.6, -0.9, 0.9) * deg_to_rad(55.0)
	return clampf((want_bank - bank_angle(s.basis)) * 2.0, -1.0, 1.0)


## Where a bomb let go at `from` with velocity `v` meets the ground height `ground_y` (flat estimate, with a little
## drag), for the bomb sight: the point and the seconds it takes.
static func bomb_impact(from: Vector3, v: Vector3, ground_y: float, g: float, drag: float) -> Array:
	var p: Vector3 = from
	var vel: Vector3 = v
	var t: float = 0.0
	var dt: float = 0.05
	while p.y > ground_y and t < 30.0:
		vel += Vector3.DOWN * g * dt
		vel -= vel * drag * dt
		p += vel * dt
		t += dt
	return [p, t]


## This round's demon wave size.
static func wave_size(round_n: int, dc: Dictionary) -> int:
	return mini(int(dc.get("cap", 6)), int(dc.get("base", 2)) + int(round_n / maxi(1, int(dc.get("per_rounds", 6)))))


## The cannon's damage to the dead this round.
static func cannon_damage(round_health: float, cc: Dictionary) -> float:
	return maxf(float(cc.get("damage_min", 140.0)), float(cc.get("damage_frac", 0.55)) * round_health)


## A bomb's blast cfg this round (Explosion.detonate): no harm to the pilot (self damage 0).
static func bomb_cfg(round_health: float, bc: Dictionary) -> Dictionary:
	return {
		"damage": maxf(float(bc.get("damage_min", 1500.0)), float(bc.get("damage_frac", 3.0)) * round_health),
		"radius": float(bc.get("radius", 9.0)),
		"edge_mult": float(bc.get("edge_mult", 0.35)),
		"self_near_m": 0.0, "self_damage_near": 0.0, "self_damage_far": 0.0,
		"sound": "explosion_large", "sound_db": 6.0, "fx": "bomb",
	}
