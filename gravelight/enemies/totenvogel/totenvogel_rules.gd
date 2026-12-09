class_name TotenvogelRules
extends RefCounted
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL's rules as pure functions over its table
## (data/gravelight/bosses/totenvogel.json; the design docs/u27/t369_totenvogel_design.md, the note
## docs/u27/t369_totenvogel.md). No state here: the ship (TotenvogelShip), its parts (TotenvogelPart), the encounter
## (TotenvogelEncounter) and the tests all ask these. Every function takes the table as `c` (empty = the live table)
## so the tests can feed their own numbers.
##
## Phases: 0 the arrival (fights as phase 1), 1 the escort (the flak turrets), 2 the engines, 3 the spine (the gas
## cells; the boarding window), 4 the fall (the gondola), 5 down (the air kill or the landing).

const KINDS: Array[StringName] = [&"flak", &"engine", &"gas_cell", &"gondola"]
const ARRIVAL: int = 0
const ESCORT: int = 1
const ENGINES: int = 2
const SPINE: int = 3
const FALL: int = 4
const DOWN: int = 5
const TABLE: String = "bosses/totenvogel"


static func cfg() -> Dictionary:
	return GLData.table(TABLE)


static func _c(c: Dictionary) -> Dictionary:
	return c if not c.is_empty() else cfg()


static func sec(name: String, c: Dictionary = {}) -> Dictionary:
	var v: Variant = _c(c).get(name, {})
	return v if v is Dictionary else {}


static func f(name: String, key: String, fallback: float, c: Dictionary = {}) -> float:
	return float(sec(name, c).get(key, fallback))


## UPDATE 29 (T-394 round 2): is a jet still taking off for the turrets (attacks.flak, _doc_takeoff_grace)? On the
## ground, or within takeoff_grace_s of leaving it (`since_up_s`) while below takeoff_grace_agl_m (`agl_m`).
static func taking_off(on_ground: bool, since_up_s: float, agl_m: float, c: Dictionary = {}) -> bool:
	if on_ground:
		return true
	var a: Dictionary = (sec("attacks", c).get("flak", {}) as Dictionary)
	return since_up_s < float(a.get("takeoff_grace_s", 20.0)) and agl_m < float(a.get("takeoff_grace_agl_m", 120.0))


static func v3(a: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func v2(a: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return fallback


# ================================================================== parts

static func part_cfg(kind: StringName, c: Dictionary = {}) -> Dictionary:
	var v: Variant = sec("parts", c).get(String(kind), {})
	return v if v is Dictionary else {}


static func count(kind: StringName, c: Dictionary = {}) -> int:
	return int(part_cfg(kind, c).get("count", 0))


## A part's ship-space position (index `i` of its kind).
static func part_at(kind: StringName, i: int, c: Dictionary = {}) -> Vector3:
	var at: Array = part_cfg(kind, c).get("at", [])
	return v3(at[i]) if i >= 0 and i < at.size() else Vector3.ZERO


## Health of one part for `humans` human players (bots do not fly): one human (with bots or none) gets the solo row,
## the base x hp_solo_mult (T-369's second round); more humans the base x (1 + hp_player_step a further human).
static func part_hp(kind: StringName, humans: int, c: Dictionary = {}) -> float:
	var base: float = float(part_cfg(kind, c).get("hp", 1000.0))
	if humans <= 1:
		return base * float(_c(c).get("hp_solo_mult", 1.0))
	return base * (1.0 + float(_c(c).get("hp_player_step", 0.5)) * float(humans - 1))


## The phase whose numbers apply (the arrival fights as phase 1; down keeps phase 4's).
static func fight_phase(phase: int) -> int:
	return clampi(phase, ESCORT, FALL)


## A hit's damage x this in `phase` (armour by phase).
static func armour(kind: StringName, phase: int, c: Dictionary = {}) -> float:
	var a: Array = part_cfg(kind, c).get("armour", [1.0, 1.0, 1.0, 1.0])
	var i: int = fight_phase(phase) - 1
	return float(a[i]) if i < a.size() else 1.0


## A hit of weapon kind `hit_kind` x this (a bomb on a gas cell).
static func kind_mult(kind: StringName, hit_kind: StringName, c: Dictionary = {}) -> float:
	var m: Dictionary = part_cfg(kind, c).get("kind_mult", {})
	return float(m.get(String(hit_kind), 1.0))


## Is a part of `kind` a target at all in `phase` (the gas cells are hidden under the armour until phase 3)?
static func exposed(kind: StringName, phase: int, c: Dictionary = {}) -> bool:
	return phase < DOWN and fight_phase(phase) >= int(part_cfg(kind, c).get("exposed_from", 1))


## The damage a hit of `amount` (weapon kind `hit_kind`) does to a part of `kind` in `phase`; `lit`: held in a
## searchlight's beam.
static func damage(kind: StringName, phase: int, amount: float, hit_kind: StringName, lit: bool, c: Dictionary = {}) -> float:
	if not exposed(kind, phase, c) or amount <= 0.0:
		return 0.0
	var d: float = amount * armour(kind, phase, c) * kind_mult(kind, hit_kind, c)
	if lit:
		d *= float(sec("stations", c).get("beam", {}).get("damage_mult", 1.25))
	return d


# ================================================================== phases

static func phase_cfg(phase: int, c: Dictionary = {}) -> Dictionary:
	var v: Variant = sec("phases", c).get(str(fight_phase(phase)), {})
	return v if v is Dictionary else {}


## Has `phase` been won, with `dead` = {kind: parts destroyed}?
static func phase_done(phase: int, dead: Dictionary, c: Dictionary = {}) -> bool:
	if phase <= ARRIVAL or phase >= DOWN:
		return false
	var p: Dictionary = phase_cfg(phase, c)
	return int(dead.get(StringName(str(p.get("end_kind", ""))), dead.get(str(p.get("end_kind", "")), 0))) >= int(p.get("end_dead", 1))


static func next_phase(phase: int) -> int:
	return mini(phase + 1, DOWN)


## The fail-safe: `t` seconds into the phase with `forced` parts already given out by it: is one more due?
static func failsafe_due(phase: int, t: float, forced: int, c: Dictionary = {}) -> bool:
	var p: Dictionary = phase_cfg(phase, c)
	var at: float = float(p.get("failsafe_s", 0.0))
	if at <= 0.0 or phase <= ARRIVAL or phase >= FALL:
		return false
	return t >= at + float(p.get("failsafe_every_s", 10.0)) * float(maxi(0, forced))


## No part destroyed for `since` seconds: the phase's fail-safe fires now (a match never stalls on it).
static func stall_due(since: float, c: Dictionary = {}) -> bool:
	return since >= float(_c(c).get("stall_s", 240.0))


static func failsafe_kind(phase: int, c: Dictionary = {}) -> StringName:
	return StringName(str(phase_cfg(phase, c).get("failsafe_kind", "")))


# ================================================================== the path

## Cruise speed with `dead_engines` gone, in `phase`.
static func speed(dead_engines: int, phase: int, c: Dictionary = {}) -> float:
	var p: Dictionary = sec("path", c)
	if phase == ARRIVAL:
		return float(p.get("arrive_speed", 30.0))
	if phase >= SPINE:
		return float(p.get("spine_speed", 3.0))
	var s: float = float(p.get("speed", 14.0)) * (1.0 - float(p.get("engine_loss", 0.25)) * float(clampi(dead_engines, 0, 4)))
	return maxf(float(p.get("min_speed", 3.0)), s)


## The height it flies at in `phase` (before the fall).
static func cruise_height(phase: int, c: Dictionary = {}) -> float:
	var p: Dictionary = sec("path", c)
	return float(p.get("spine_height", 220.0)) if phase >= SPINE else float(p.get("height", 320.0))


## The height `t` seconds after it began to sink from `from_h` to `to_h` at the table's sink rate.
static func sunk_height(from_h: float, to_h: float, t: float, c: Dictionary = {}) -> float:
	return move_toward(from_h, to_h, f("path", "sink_mps", 4.0, c) * maxf(0.0, t))


## The loop's axes: u along its straights (from loop_yaw_deg: 0 = north = -z), v to their right.
static func loop_axes(c: Dictionary = {}) -> Array[Vector3]:
	var yaw: float = deg_to_rad(f("path", "loop_yaw_deg", 45.0, c))
	var u: Vector3 = Vector3(sin(yaw), 0.0, -cos(yaw))
	var v: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw))
	return [u, v]


static func loop_center(c: Dictionary = {}) -> Vector3:
	var lc: Vector2 = v2(sec("path", c).get("loop_center", [0.0, 0.0]))
	return Vector3(lc.x, 0.0, lc.y)


static func loop_len(c: Dictionary = {}) -> float:
	return 4.0 * f("path", "loop_half_len", 200.0, c) + TAU * f("path", "loop_radius", 180.0, c)


## The point where the arrival joins the loop (the start of its first straight).
static func loop_start(c: Dictionary = {}) -> Vector3:
	var ax: Array[Vector3] = loop_axes(c)
	return loop_center(c) - ax[0] * f("path", "loop_half_len", 200.0, c) + ax[1] * f("path", "loop_radius", 180.0, c)


## [flat position (y 0), flat unit tangent] `s` metres round the loop from its start.
static func loop_point(s: float, c: Dictionary = {}) -> Array:
	var ax: Array[Vector3] = loop_axes(c)
	var u: Vector3 = ax[0]
	var v: Vector3 = ax[1]
	var cen: Vector3 = loop_center(c)
	var hl: float = f("path", "loop_half_len", 200.0, c)
	var r: float = f("path", "loop_radius", 180.0, c)
	var straight: float = 2.0 * hl
	var arc: float = PI * r
	var x: float = fposmod(s, loop_len(c))
	if x < straight:
		return [cen - u * hl + v * r + u * x, u]
	x -= straight
	if x < arc:
		var th: float = x / r
		var e: Vector3 = cen + u * hl
		return [e + v * r * cos(th) + u * r * sin(th), (u * cos(th) - v * sin(th)).normalized()]
	x -= arc
	if x < straight:
		return [cen + u * hl - v * r - u * x, -u]
	x -= straight
	var th2: float = x / r
	var w: Vector3 = cen - u * hl
	return [w - v * r * cos(th2) - u * r * sin(th2), (v * sin(th2) - u * cos(th2)).normalized()]


## The arrival's points (their own heights) ending at the loop's start (at the loop's height).
static func arrive_points(c: Dictionary = {}) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for a: Variant in sec("path", c).get("arrive", []):
		out.append(v3(a))
	var s: Vector3 = loop_start(c)
	out.append(Vector3(s.x, f("path", "height", 320.0, c), s.z))
	return out


static func arrive_len(c: Dictionary = {}) -> float:
	var pts: PackedVector3Array = arrive_points(c)
	var l: float = 0.0
	for i: int in range(1, pts.size()):
		l += Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	return l


## [position (the arrival's own height there, else the loop's height), flat unit tangent] `d` metres along the whole
## path (the arrival, then round the loop for ever).
static func path_point(d: float, c: Dictionary = {}) -> Array:
	var pts: PackedVector3Array = arrive_points(c)
	var left: float = maxf(0.0, d)
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
		if left <= seg and seg > 0.001:
			var k: float = left / seg
			var t: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			return [a.lerp(b, k), t]
		left -= seg
	var lp: Array = loop_point(left, c)
	var p: Vector3 = lp[0]
	return [Vector3(p.x, f("path", "height", 320.0, c), p.z), lp[1]]


## Is `d` still on the arrival?
static func arriving(d: float, c: Dictionary = {}) -> bool:
	return d < arrive_len(c)


## The crash point (flat; the ground's height is the ship's to find).
static func crash_point(c: Dictionary = {}) -> Vector3:
	var cr: Vector2 = v2(sec("fall", c).get("crash", [-300.0, -50.0]))
	return Vector3(cr.x, 0.0, cr.y)


## The fall's last heading (flat unit vector; 180 = south = +z).
static func fall_heading(c: Dictionary = {}) -> Vector3:
	var h: float = deg_to_rad(f("fall", "final_heading_deg", 180.0, c))
	return Vector3(sin(h), 0.0, -cos(h))


## [position, flat unit tangent] of the fall `k` (0..1) of the way from `p0` to `crash` (its height `land_h`): a
## curve through the lead point lead_m before the crash on the final heading, the height coming down linearly.
static func fall_point(p0: Vector3, crash: Vector3, land_h: float, k: float, c: Dictionary = {}) -> Array:
	var kk: float = clampf(k, 0.0, 1.0)
	var q: Vector3 = crash - fall_heading(c) * f("fall", "lead_m", 260.0, c)
	var a: Vector3 = Vector3(p0.x, 0.0, p0.z)
	var b: Vector3 = Vector3(crash.x, 0.0, crash.z)
	var qf: Vector3 = Vector3(q.x, 0.0, q.z)
	var flat: Vector3 = a * (1.0 - kk) * (1.0 - kk) + qf * 2.0 * (1.0 - kk) * kk + b * kk * kk
	var tan_v: Vector3 = (qf - a) * 2.0 * (1.0 - kk) + (b - qf) * 2.0 * kk
	if tan_v.length() < 0.001:
		tan_v = fall_heading(c)
	return [Vector3(flat.x, lerpf(p0.y, land_h, kk), flat.z), tan_v.normalized()]


## The farthest the loop and the arrival's last leg come from (cx, cz) (the tests: inside the warn ring).
static func loop_max_dist(center: Vector2, c: Dictionary = {}) -> float:
	var best: float = 0.0
	var n: int = 96
	var ll: float = loop_len(c)
	for i: int in n:
		var p: Vector3 = loop_point(ll * float(i) / float(n), c)[0]
		best = maxf(best, Vector2(p.x - center.x, p.z - center.y).length())
	return best


# ================================================================== the schedule

## Is the ship due on round `r` (the jet flown this match, `next_round` reached)?
static func due(r: int, flown: bool, next_round: int, c: Dictionary = {}) -> bool:
	return flown and r >= maxi(next_round, int(sec("schedule", c).get("first_round", 14)))


## The round after a visit that ended on `r` (`left`: the fail-safe sent it away; else it was brought down).
static func after_visit(r: int, left: bool, c: Dictionary = {}) -> int:
	var s: Dictionary = sec("schedule", c)
	return r + maxi(1, int(s.get("return_after", 2) if left else s.get("every_rounds", 12)))


# ================================================================== boarding

static func boarding_open(phase: int, c: Dictionary = {}) -> bool:
	return in_phases(sec("boarding", c).get("phases", [SPINE]), phase)


## Does a JSON list of phases (numbers read as floats) hold `phase`?
static func in_phases(list: Variant, phase: int) -> bool:
	if not (list is Array):
		return false
	for v: Variant in (list as Array):
		if int(v) == phase:
			return true
	return false


## Is a body at ship-space `local` inside the hatch ring (over the open spine)?
static func in_hatch_ring(local: Vector3, c: Dictionary = {}) -> bool:
	var b: Dictionary = sec("boarding", c)
	var h: Vector3 = v3(b.get("hatch", [0.0, 13.9, -12.0]))
	if Vector2(local.x - h.x, local.z - h.z).length() > float(b.get("ring_m", 10.0)):
		return false
	return local.y >= h.y - 1.0 and local.y <= h.y + float(b.get("ring_h_m", 7.0))


# ================================================================== the ground

## Crew and elites in the ground wave for `players` (all players counted).
static func ground_wave(players: int, c: Dictionary = {}) -> Vector2i:
	var g: Dictionary = sec("ground_wave", c)
	var crew: int = int(round(float(g.get("crew", 24)) * (1.0 + float(g.get("per_player", 0.35)) * float(maxi(1, players) - 1))))
	return Vector2i(crew, int(g.get("elites", 2)))


## Is `target` inside a searchlight's beam (`from`, unit `dir`)?
static func in_beam(from: Vector3, dir: Vector3, target: Vector3, half_angle_deg: float, range_m: float, target_r: float = 0.0) -> bool:
	var to: Vector3 = target - from
	var d: float = to.length()
	if d < 0.01:
		return true
	if d > range_m + target_r:
		return false
	var ang: float = dir.angle_to(to)
	return ang <= deg_to_rad(half_angle_deg) + atan(target_r / d)


## Where to aim a shell of `speed` from `from` at a target at `pos` moving at `vel` (`lead` x the lead).
static func lead_point(from: Vector3, pos: Vector3, vel: Vector3, speed_mps: float, lead: float = 1.0) -> Vector3:
	var p: Vector3 = pos
	for i: int in 4:
		var t: float = from.distance_to(p) / maxf(1.0, speed_mps)
		p = pos + vel * t * lead
	return p


## A per-level value ({easy, assisted, direct} or a plain number) for `level`.
static func by_level(v: Variant, level: StringName, fallback: float) -> float:
	if v is Dictionary:
		return float((v as Dictionary).get(String(level), (v as Dictionary).get("assisted", fallback)))
	if v is float or v is int:
		return float(v)
	return fallback


## [min, max] count rolled with `r` (0..1).
static func roll_count(range_v: Variant, r: float, fallback: int) -> int:
	if range_v is Array and (range_v as Array).size() >= 2:
		var lo: int = int(range_v[0])
		var hi: int = int(range_v[1])
		return clampi(lo + int(floor(r * float(hi - lo + 1))), lo, hi)
	return fallback


# ================================================================== rewards

## What the end pays: outcome &"air" (the gondola destroyed before it landed) or &"ground" (the ground wave beaten).
## `pids` every player, `humans` the human players among them. {outcome, tier_pids, jet_upgrade, missile_bonus,
## turnaround_mult, archive, medal, medal_pids, card, scrip: {pid: n}, source, tier_scrip}.
static func reward_plan(outcome: StringName, pids: Array, humans: Array, c: Dictionary = {}) -> Dictionary:
	var r: Dictionary = sec("rewards", c)
	var o: Dictionary = r.get(String(outcome), {})
	var up: Dictionary = r.get("jet_upgrade", {})
	var scrip: Dictionary = {}
	var per: int = int(o.get("scrip_per_player", 0))
	for pid: Variant in pids:
		if per > 0:
			scrip[int(pid)] = per
	var medal: String = str(o.get("medal", ""))
	var jet: bool = bool(o.get("jet_upgrade", false))
	return {
		"outcome": outcome,
		"tier_pids": (pids.duplicate() if bool(o.get("tier_all", false)) else []),
		"jet_upgrade": jet,
		"missile_bonus": int(up.get("missile_bonus", 2)) if jet else 0,
		"turnaround_mult": float(up.get("turnaround_mult", 0.5)) if jet else 1.0,
		"archive": str(sec("archive", c).get("id", "")) if bool(o.get("archive", false)) else "",
		"medal": medal,
		"medal_pids": (humans.duplicate() if medal != "" else []),
		"card": str(o.get("card", "")),
		"scrip": scrip,
		"source": str(r.get("source", "totenvogel")),
		"tier_scrip": int(r.get("tier_scrip", 2000)),
	}
