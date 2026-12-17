class_name MotorcycleRules
extends RefCounted
## The Krad's rules as pure functions (T-410, the owner: "add a motor cycle to the map and game";
## data/gravelight/motorcycle.json, tested by test_motorcycle.gd): how the speed answers the throttle, the brake and
## the boost, how fast it may turn at a speed (a wheel's turn, not an animal's: it cannot turn standing still), how
## far it leans into a turn, when the rider's hands are on the bars and how much the speed opens the weapon's cone,
## what riding into a zombie does to it, where it may stand, who may get on, where a rider may get off, and when a
## machine left alone is put back on its stand.

const PATH: String = "res://data/gravelight/motorcycle.json"
const G: float = 9.81

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = GLData.load_json(PATH)
	return _table


static func block(key: String) -> Dictionary:
	return table().get(key, {})


## The speed (m/s, signed: negative is rolling back) after `dt`. throttle > 0 opens it up toward top_speed
## (boost_speed with sprint held), throttle < 0 brakes and, once it has nearly stopped, rolls it back at back_speed;
## nothing held lets the engine and the snow slow it (coast). The pull fades as the speed nears the top.
static func speed_step(speed: float, throttle: float, boost: bool, dt: float, r: Dictionary) -> float:
	var top: float = float(r.get("boost_speed", 19.0)) if boost else float(r.get("top_speed", 14.5))
	if throttle > 0.1:
		if speed < -0.05:
			return move_toward(speed, 0.0, float(r.get("brake", 16.0)) * throttle * dt)   # (forward while rolling back: it brakes first)
		if speed > top:
			return move_toward(speed, top, float(r.get("coast", 2.6)) * dt)              # (the boost let go: it eases down)
		var acc: float = float(r.get("boost_accel", 9.0)) if boost else float(r.get("accel", 6.5))
		var fade: float = clampf(1.15 - speed / maxf(top, 0.1), float(r.get("accel_floor", 0.25)), 1.0)
		return minf(top, speed + acc * fade * throttle * dt)
	if throttle < -0.1:
		if speed > float(r.get("reverse_below", 0.4)):
			return move_toward(speed, 0.0, float(r.get("brake", 16.0)) * -throttle * dt)
		return move_toward(speed, -float(r.get("back_speed", 2.6)), float(r.get("back_accel", 2.5)) * dt)
	return move_toward(speed, 0.0, float(r.get("coast", 2.6)) * dt)


## Radians per second it turns at `speed` with the bars hard over: a front wheel's turn (speed over the tightest
## radius, so nothing at a stand), capped by the rate the rider can lean it through at that speed (turn_rate at
## turn_marks m/s, in between a blend).
static func turn_rate(speed: float, r: Dictionary) -> float:
	var s: float = absf(speed)
	var by_radius: float = s / maxf(0.5, float(r.get("min_radius", 2.6)))
	var rates: Array = r.get("turn_rate", [2.4, 2.1, 1.55, 1.0])
	var marks: Array = r.get("turn_marks", [0.0, 5.0, 10.0, 19.0])
	var cap: float = float(rates[rates.size() - 1])
	for i: int in marks.size() - 1:
		if s <= float(marks[i + 1]):
			cap = lerpf(float(rates[i]), float(rates[i + 1]), (s - float(marks[i])) / maxf(float(marks[i + 1]) - float(marks[i]), 0.01))
			break
	return minf(by_radius, cap)


## The fastest it holds with the bars turned this hard (-1..1): a hard turn at full speed takes some off.
static func turn_speed_cap(steer: float, r: Dictionary) -> float:
	var k: float = clampf(absf(steer), 0.0, 1.0)
	return lerpf(float(r.get("boost_speed", 19.0)), float(r.get("turn_top_speed", 12.0)), k * k)


## The bars' turn (-1..1) after `dt`, going toward the rider's `steer` with a short lag.
static func steer_step(cur: float, steer: float, dt: float, r: Dictionary) -> float:
	return lerpf(cur, clampf(steer, -1.0, 1.0), 1.0 - exp(-dt / maxf(0.01, float(r.get("steer_lag_s", 0.12)))))


## How far the machine leans into a turn (radians, right turn positive): the balance of the turn's pull against
## gravity, atan(v * yaw rate / g), never past max_lean_deg.
static func lean_for(speed: float, yaw_rate: float, r: Dictionary) -> float:
	var lim: float = deg_to_rad(float(r.get("max_lean_deg", 38.0)))
	return clampf(atan(absf(speed) * yaw_rate / G), -lim, lim)


## The front wheel's visible steer angle (radians) for the bars at `steer`: a full lock at walking pace, a few
## degrees at speed (the rider leans it round instead).
static func fork_angle(steer: float, speed: float, r: Dictionary) -> float:
	var lock: float = lerpf(float(r.get("fork_lock_deg", 28.0)), float(r.get("fork_fast_deg", 5.0)), clampf(absf(speed) / 12.0, 0.0, 1.0))
	return deg_to_rad(lock) * clampf(steer, -1.0, 1.0)


## Radians a wheel of `radius` turns in `dt` at `speed`.
static func wheel_turn(speed: float, radius: float, dt: float) -> float:
	return speed / maxf(0.05, radius) * dt


# ================================================================== the rider's gun

## True when the rider's hands rest on the bars (the gun away): at bars_speed or faster, unless the weapon is
## wanted now (fire, aim, a reload, a swap) or was within the last bars_after_s. Slower, the gun is up.
static func on_bars(speed: float, weapon_busy: bool, since_weapon_s: float, f: Dictionary) -> bool:
	if absf(speed) < float(f.get("bars_speed", 6.0)):
		return false
	return not weapon_busy and since_weapon_s >= float(f.get("bars_after_s", 1.4))


## Degrees the speed adds to the weapon's cone (Player.carry_spread): none up to calm_speed, rising to spread_deg
## at boost speed; aimed down the sights, spread_ads_mult of it.
static func fire_spread(speed: float, ads_t: float, f: Dictionary, r: Dictionary) -> float:
	var calm: float = float(f.get("calm_speed", 4.0))
	var k: float = clampf((absf(speed) - calm) / maxf(0.1, float(r.get("boost_speed", 19.0)) - calm), 0.0, 1.0)
	return float(f.get("spread_deg", 3.0)) * k * lerpf(1.0, clampf(float(f.get("spread_ads_mult", 0.5)), 0.0, 1.0), clampf(ads_t, 0.0, 1.0))


## How much the road's shake reaches the view (0..1 of shake_deg): grows with the speed, halved with the sights up.
static func shake(speed: float, ads_t: float, f: Dictionary, r: Dictionary) -> float:
	var k: float = clampf(absf(speed) / maxf(0.1, float(r.get("boost_speed", 19.0))), 0.0, 1.0)
	return k * lerpf(1.0, clampf(float(f.get("rock_ads_mult", 0.5)), 0.0, 1.0), clampf(ads_t, 0.0, 1.0))


# ================================================================== the dead, the ground, the riders

## What riding into a zombie does: {} when too slow or still cooling down, else {damage, push, push_s, slow}. The
## damage grows with the speed past speed_min (damage at speed_min, damage_fast at boost speed).
static func trample(speed: float, cooldown_left: float, t: Dictionary, r: Dictionary = {}) -> Dictionary:
	var s: float = absf(speed)
	var lo: float = float(t.get("speed_min", 0.8))
	if s < lo or cooldown_left > 0.0:
		return {}
	# Raising engine top speed must not make impacts weaker at the same speed.
	var k := clampf((s - lo) / maxf(0.1, float(r.get("ram_top", r.get("boost_speed", 19.0))) - lo), 0.0, 1.0)
	var damage := lerpf(float(t.get("damage", 12)), float(t.get("damage_fast", 450)), k * k)
	return {"damage": damage * float(r.get("ram_mult", 1.0)),
		"lethal": s >= float(t.get("kill_speed", 12.0)) - float(r.get("ram_reduction", 0.0)), "push": lerpf(2.5, float(t.get("push", 8.5)), k),
		"push_s": float(t.get("push_s", 0.5)), "slow": float(t.get("slow", 0.09))}


static func crash_damage(impact: float, cfg: Dictionary) -> float:
	if not is_finite(impact) or impact < float(cfg.get("crash_speed", 2.5)):
		return 0.0
	return impact * float(cfg.get("damage_per_mps", 2.15))


## True when it may stand at a spot in `zone` (one of its zones, open) at height `y` (near its stand's height).
static func may_stand(zone: StringName, zone_open: bool, y: float, home_y: float, zones: Array, b: Dictionary) -> bool:
	if zone == &"" or not zone_open:
		return false
	var ok: bool = false
	for z: Variant in zones:
		if StringName(str(z)) == zone:
			ok = true
	return ok and y <= home_y + float(b.get("y_up", 0.9)) and y >= home_y - float(b.get("y_down", 0.6))


## Who may get on: a live human on their feet, not carried by anything, and nobody in the saddle. Bots never.
static func may_mount(has_rider: bool, alive: bool, downed: bool, is_bot: bool, carried: bool) -> bool:
	return not has_rider and alive and not downed and not is_bot and not carried


## Where a rider may get off, in the machine's frame, best first: the left (the side stand's side), the right,
## then behind and further out. The machine picks the first that is free.
static func dismount_offsets() -> Array[Vector3]:
	return [Vector3(-0.95, 0, 0.1), Vector3(0.95, 0, 0.1), Vector3(-1.0, 0, 0.9), Vector3(1.0, 0, 0.9),
		Vector3(0, 0, 1.75), Vector3(-1.5, 0, 0.0), Vector3(1.5, 0, 0.0), Vector3(-1.0, 0, -0.9), Vector3(1.0, 0, -0.9)]


## True when a machine left alone is put back on its own stand: nobody on it for idle_s, away from it by more than
## away_m, and no living player within clear_m (nobody sees it go).
static func return_due(idle: float, dist_home: float, has_rider: bool, nearest_player_m: float, h: Dictionary) -> bool:
	return not has_rider and idle >= float(h.get("idle_s", 45.0)) and dist_home > float(h.get("away_m", 1.5)) \
		and nearest_player_m > float(h.get("clear_m", 14.0))


## A puppet's heading (a peer that only sees the rider move): toward where the rider is going, when moving.
static func puppet_yaw(yaw: float, vel: Vector3, dt: float) -> float:
	var flat: Vector2 = Vector2(vel.x, vel.z)
	if flat.length() < 0.8:
		return yaw
	return lerp_angle(yaw, atan2(-vel.x, -vel.z), 1.0 - exp(-dt * 8.0))


## The engine's pitch for a speed and throttle: idle_pitch at a stand, rising to top_pitch at boost speed, a little
## more while the throttle is open.
static func engine_pitch(speed: float, throttle: float, s: Dictionary, r: Dictionary) -> float:
	var k: float = clampf(absf(speed) / maxf(0.1, float(r.get("boost_speed", 19.0))), 0.0, 1.0)
	return lerpf(float(s.get("idle_pitch", 0.85)), float(s.get("top_pitch", 2.0)), sqrt(k)) + float(s.get("throttle_pitch", 0.12)) * clampf(throttle, 0.0, 1.0)


## Rebuild from the unmodified table on every purchase or joined game snapshot.
static func tuned_ride(levels: Dictionary) -> Dictionary:
	var r := block("ride").duplicate()
	var shop := block("garage")
	var engine := int(levels.get("engine", 0))
	var ram := int(levels.get("ram", 0))
	r["ram_top"] = r["boost_speed"]
	r["ram_mult"] = 1.0 + ram * float(shop.ram.damage)
	r["ram_reduction"] = ram * float(shop.ram.kill_speed_reduction)
	for key in ["top_speed", "boost_speed"]:
		r[key] *= 1.0 + engine * float(shop.engine.top)
	for key in ["accel", "boost_accel"]:
		r[key] *= 1.0 + engine * float(shop.engine.accel)
	r["brake"] *= 1.0 + int(levels.get("brakes", 0)) * float(shop.brakes.brake)
	return r
