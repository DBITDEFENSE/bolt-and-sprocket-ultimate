class_name V2Schedule
extends RefCounted
## UPDATE 27 section 7 (T-367): the pure rules of the Wiederkehr rocket's launches (data/gravelight/v2_intercept.json):
## which round launches, how long the slow climb lasts, where the rocket is t seconds after lift-off, and how much
## damage a blast does to the rocket on the table. No node, no clock: RocketLaunch feeds these its own numbers.


static func table() -> Dictionary:
	return GLData.table("v2_intercept")


static func sec(name: String) -> Dictionary:
	var v: Variant = table().get(name, {})
	return v if v is Dictionary else {}


## True when this table decides the launch rounds (false: map00.json rocket_launch.first_round / every).
static func enabled() -> bool:
	return bool(sec("schedule").get("enabled", false))


## The first launch's round: first_after_gate rounds after the round the airfield gate opened (-1: not open yet).
static func first_round(gate_round: int, sc: Dictionary = {}) -> int:
	if gate_round < 0:
		return -1
	var s: Dictionary = sc if not sc.is_empty() else sec("schedule")
	return gate_round + int(s.get("first_after_gate", 3))


## Rounds between launch n - 1 and launch n (n >= 1): gap_first, one more each time, at most gap_max.
static func gap(n: int, sc: Dictionary = {}) -> int:
	var s: Dictionary = sc if not sc.is_empty() else sec("schedule")
	return mini(int(s.get("gap_max", 8)), int(s.get("gap_first", 4)) + int(s.get("gap_step", 1)) * maxi(0, n - 1))


## The round launch n (0 = the first) is due: after the gate for the first, after the last launch's round for the
## rest. -1 when it cannot be due yet (the gate is shut).
static func due_round(n: int, last_round: int, gate_round: int, sc: Dictionary = {}) -> int:
	if gate_round < 0:
		return -1
	if n <= 0 or last_round < 0:
		return first_round(gate_round, sc)
	return last_round + gap(n, sc)


## Is a launch due in round `r`? (A launch that its round ended before began stays due: it slips to the next.)
static func is_due(r: int, n: int, last_round: int, gate_round: int, sc: Dictionary = {}) -> bool:
	var d: int = due_round(n, last_round, gate_round, sc)
	return d >= 0 and r >= d


## The slow climb's length of launch n (0 = the first), seconds: a second shorter each launch, at least the minimum.
static func window_s(n: int, fc: Dictionary = {}) -> float:
	var f: Dictionary = fc if not fc.is_empty() else sec("flight")
	return maxf(float(f.get("window_min_s", 6.0)), float(f.get("window_first_s", 12.0)) - float(f.get("window_step_s", 1.0)) * float(maxi(0, n)))


## Metres flown along the climb path `t` s after lift-off, for a climb of `window` s: eased up to the ceiling at
## t = window (ease_quad x^2 + (1 - ease_quad) x^3 of the way), then accelerating away from the speed it had.
static func climb_distance(t: float, window: float, fc: Dictionary = {}) -> float:
	var f: Dictionary = fc if not fc.is_empty() else sec("flight")
	var tt: float = maxf(t, 0.0)
	var w: float = maxf(window, 0.1)
	var ceiling: float = float(f.get("ceiling_m", 220.0))
	var q: float = float(f.get("ease_quad", 0.57))
	if tt <= w:
		var x: float = tt / w
		return ceiling * (q * x * x + (1.0 - q) * x * x * x)
	var over: float = tt - w
	var v0: float = ceiling * (2.0 * q + 3.0 * (1.0 - q)) / w
	return ceiling + v0 * over + 0.5 * float(f.get("exit_accel_mps2", 60.0)) * over * over


## Its speed along the path (m/s) at `t`.
static func climb_speed(t: float, window: float, fc: Dictionary = {}) -> float:
	var f: Dictionary = fc if not fc.is_empty() else sec("flight")
	var tt: float = maxf(t, 0.0)
	var w: float = maxf(window, 0.1)
	var ceiling: float = float(f.get("ceiling_m", 220.0))
	var q: float = float(f.get("ease_quad", 0.57))
	if tt <= w:
		var x: float = tt / w
		return ceiling * (2.0 * q * x + 3.0 * (1.0 - q) * x * x) / w
	return ceiling * (2.0 * q + 3.0 * (1.0 - q)) / w + float(f.get("exit_accel_mps2", 60.0)) * (tt - w)


## Seconds after lift-off at which the path length `s` is reached (the inverse of climb_distance; a bisection).
static func time_at(s: float, window: float, fc: Dictionary = {}) -> float:
	var lo: float = 0.0
	var hi: float = maxf(window, 1.0) * 4.0
	for i: int in 40:
		var mid: float = (lo + hi) * 0.5
		if climb_distance(mid, window, fc) < s:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## The damage of a blast of `damage` (the cfg's, edge_mult at the edge, `radius` wide) `d` m from the rocket's axis on
## the table: the same falloff as to a zombie; 0 past radius + reach.
static func blast_damage(d: float, radius: float, damage: float, edge_mult: float, reach: float) -> float:
	if d > radius + reach:
		return 0.0
	return damage * lerpf(1.0, edge_mult, clampf(d / maxf(radius, 0.01), 0.0, 1.0))


## The distance from `p` to the segment a -> b (the rocket's axis on the table).
static func dist_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Picks a zone from {id: {"w": weight}} by `roll` in [0, 1) among `ids` (those that exist and are open); "" if none.
static func pick_zone(zones: Dictionary, ids: Array, roll: float) -> String:
	var total: float = 0.0
	for id: Variant in ids:
		total += float((zones.get(String(id), {}) as Dictionary).get("w", 1.0))
	if total <= 0.0:
		return ""
	var at: float = clampf(roll, 0.0, 0.999999) * total
	for id: Variant in ids:
		at -= float((zones.get(String(id), {}) as Dictionary).get("w", 1.0))
		if at < 0.0:
			return String(id)
	return String(ids[ids.size() - 1])
