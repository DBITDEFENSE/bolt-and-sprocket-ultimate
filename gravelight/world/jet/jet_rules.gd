class_name JetRules
extends RefCounted
## T-295 / T-331: the Ho 229's rules, pure (no scene, no physics queries): the tests drive these directly and JetFlight
## calls them once a physics tick. Numbers: data/gravelight/jet.json.
##
## Since UPDATE 23 (T-331) the flying itself is FlightModel (forces and moments: angle of attack, lift and induced
## drag, two engines with spool lag, gear, flaps, airbrake, a stall by angle of attack): this class keeps the jet's
## State, the steps' entry points (step_air, step_ground), and the game's own rules round the flight (the strip, the
## touchdown, the bounds, the bomb sight, the cannon's and the bombs' damage, the demon waves' size).


## The jet's state, one value of these per flight (JetFlight owns it).
class State:
	var pos: Vector3 = Vector3.ZERO
	var basis: Basis = Basis.IDENTITY     # -z the nose, +x the starboard wing, +y up through the canopy
	var vel: Vector3 = Vector3.ZERO       # the flight path (world, m/s): not the nose
	var p: float = 0.0                    # body rates, rad/s: roll (+ right wing down),
	var q: float = 0.0                    #   pitch (+ nose up),
	var r: float = 0.0                    #   yaw (+ nose right)
	var t: float = 0.0                    # seconds flown (the nose's wander runs on it)
	var throttle: float = 0.0             # the lever, 0..1
	var eng_on: bool = true               # the engines are started
	var eng_ok: Array = [true, true]      # [left, right]: false = shot out
	var eng_n: Array = [0.0, 0.0]         # [left, right] spool, 0 stopped .. idle_n idling .. 1 full
	var thrust_l: float = 0.0             # m/s^2 each engine gives now
	var thrust_r: float = 0.0
	var fuel: float = 100.0
	var fuel_leak: float = 0.0            # units/s out of a holed tank
	var engine: bool = true               # false once the tank is dry or both engines are gone
	var gear_down: bool = true            # the lever
	var gear_pos: float = 1.0             # 0 up .. 1 down
	var gear_stress: float = 0.0          # 0..1: how near the gear is to being torn off (down above its limit)
	var gear_broken: bool = false
	var flap_detent: int = 0              # 0 up, 1 take-off, 2 landing
	var flap_pos: float = 0.0             # 0 .. 1
	var airbrake: bool = false
	var brake_pos: float = 0.0
	var on_ground: bool = true
	var ground_pitch: float = 0.0         # degrees the nose is up while on its wheels
	var assist: bool = false              # the stick stops under the critical angle (the stability assist)
	var trim_offset: float = 0.0          # degrees of pitch trim on top of the model's
	var wing_loss_l: float = 0.0          # battle damage, 0..1 each: lift lost, a pull toward that wing
	var wing_loss_r: float = 0.0
	var control_loss: float = 0.0         # 0..1: sluggish controls
	var stall_side: int = 0               # which wing dropped in this stall (-1 left, 1 right)
	var damage_pending: float = 0.0       # airframe points the model asked for (over-G, overspeed, gear): JetFlight takes them
	# what the last tick measured
	var aoa: float = 0.0                  # degrees
	var slip: float = 0.0                 # degrees (+ the air from the right)
	var g_load: float = 1.0               # load factor along the airframe's up
	var stall: float = 0.0                # 0 flying .. 1 fully stalled
	var buffet: float = 0.0               # 0..1 approaching the critical angle

	## True speed along the flight path. Setting it puts the path along the nose at that speed (a placement).
	var speed: float:
		get:
			return vel.length()
		set(v):
			vel = -basis.z * v

	func fwd() -> Vector3:
		return -basis.z

	func velocity() -> Vector3:
		return vel

	func spool(i: int) -> float:
		return float(eng_n[i])


## The model's constants out of the jet table, parsed once per table (the tests pass their own tables).
static var _cfg_of: Dictionary = {}


## T-368b: a jet.json number that may be per level ({"easy": .., "assisted": .., "direct": ..}): the smallest of its
## values (a plain number is itself; none is `default`). For code with no flight to ask (the host's rate limits, smokes).
static func shortest(v: Variant, default: float) -> float:
	if v is Dictionary:
		var best: float = INF
		for k: Variant in (v as Dictionary):
			best = minf(best, float((v as Dictionary)[k]))
		return default if best == INF else best
	return default if v == null else float(v)


static func cfg(t: Dictionary = {}) -> FlightModel.Cfg:
	var table: Dictionary = t if not t.is_empty() else GLData.table("jet")
	var key: int = table.hash()
	if not _cfg_of.has(key):
		if _cfg_of.size() > 16:
			_cfg_of.clear()
		_cfg_of[key] = FlightModel.Cfg.from_table(table)
	return _cfg_of[key]


## Fuel after `dt` at `throttle` (0..1) with both engines running: [fuel left, engine still running].
static func burn(fuel: float, throttle: float, dt: float, fc: Dictionary) -> Array:
	if fuel <= 0.0:
		return [0.0, false]
	var rate: float = lerpf(float(fc.get("burn_idle", 0.12)), float(fc.get("burn_full", 0.62)), clampf(throttle, 0.0, 1.0))
	var left: float = maxf(0.0, fuel - rate * dt)
	return [left, left > 0.0]


## Is the airframe stalled (in the air, past the critical angle of attack)? Any speed: a hard pull stalls it fast.
static func stalled(s: State, _f: Dictionary = {}) -> bool:
	return not s.on_ground and s.stall > 0.25


## One tick of the air (FlightModel.step_air): `inp` = {pitch -1..1 (+ nose up), roll -1..1 (+ right wing down),
## yaw -1..1 (+ right), throttle -1..1 (the change asked) or throttle_set 0..1, agl}. Moves the state (pos too).
## Ground contact is the caller's to find.
static func step_air(s: State, inp: Dictionary, dt: float, c: FlightModel.Cfg) -> void:
	FlightModel.step_air(s, inp, dt, c)


## One tick on the runway (FlightModel.step_ground); true when it lifts off.
static func step_ground(s: State, inp: Dictionary, dt: float, c: FlightModel.Cfg, ground_y: float) -> bool:
	return FlightModel.step_ground(s, inp, dt, c, ground_y)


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


## Is a touchdown at this state a landing (inside the strip, slow, level, gentle, on its wheels) or a crash?
## Judged on the flight path, not the nose: the ground speed, the sink rate, the nose's pitch and the bank.
static func touchdown_ok(s: State, on_strip: bool, lc: Dictionary) -> bool:
	if not on_strip:
		return false
	if s.gear_pos < 0.9:
		return false
	if Vector2(s.vel.x, s.vel.z).length() > float(lc.get("max_speed", 60.0)):
		return false
	if -s.vel.y > float(lc.get("max_sink", 5.0)):
		return false
	var p: float = rad_to_deg(pitch_angle(s.basis))
	if p > float(lc.get("max_pitch_deg", 15.0)) or p < float(lc.get("min_pitch_deg", -3.0)):
		return false
	return absf(rad_to_deg(bank_angle(s.basis))) <= float(lc.get("max_roll_deg", 10.0))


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


## The direction to fly to come back inside the bounds (the auto-turn past turn_m): level, toward the map's centre.
static func home_aim(s: State, bc: Dictionary) -> Vector3:
	var c: Array = bc.get("center", [12.0, 20.0])
	var to_c: Vector3 = Vector3(float(c[0]) - s.pos.x, 0.0, float(c[1]) - s.pos.z)
	if to_c.length() < 1.0:
		return Vector3(s.fwd().x, 0.0, s.fwd().z).normalized()
	return to_c.normalized()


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
