class_name JetLock
extends RefCounted
## UPDATE 27 (T-365): the Irrlicht's lock-on, one per flight (JetWeapons keeps it). Numbers: jet_weapons.json `lock`,
## per assist level through JetAssist.pick.
##
## Each tick: a lockable hostile (JetTargets: hostile and lock true, alive) inside the cone round the nose and within
## range, in plain sight (JetTargets.line_clear), is the candidate: the selected target when it qualifies, else the one
## nearest the nose (the nearest few by angle are checked for sight). Held, the ring closes over time_s x the target's
## lock_mult (progress 0..1, linear in time: the same at any tick length); at 1 the lock is solid. The target being
## locked or locked keeps it while it stays inside break_cone_mult x the cone and the range, alive and in sight;
## otherwise the lock breaks (progress 0) and the next candidate starts over.

var target: Node = null
var progress: float = 0.0
var locked: bool = false
var breaks: int = 0                      # locks lost (tests)
var lc: Dictionary = {}


func _init() -> void:
	lc = GLData.table("jet_weapons").get("lock", {})


func reset() -> void:
	if target != null:
		breaks += 1
	target = null
	progress = 0.0
	locked = false


static func range_m(flight: Object, c: Dictionary) -> float:
	return float(JetAssist.f(flight, c, "range_m", 600.0))


static func cone_rad(flight: Object, c: Dictionary) -> float:
	return deg_to_rad(float(JetAssist.f(flight, c, "cone_deg", 8.0)))


static func time_s(flight: Object, c: Dictionary) -> float:
	return maxf(0.01, float(JetAssist.f(flight, c, "time_s", 1.0)))


## Does target `n` (its info `d`) sit inside `cone` rad of `fwd` from `origin`, within `reach`? (No sight test.)
static func in_cone(origin: Vector3, fwd: Vector3, d: Dictionary, cone: float, reach: float) -> bool:
	var to: Vector3 = (d["pos"] as Vector3) - origin
	var dist: float = to.length()
	if dist > reach or dist < 1.0:
		return false
	return fwd.angle_to(to) <= cone


static func lockable(d: Dictionary) -> bool:
	return bool(d["hostile"]) and bool(d["lock"])


## One tick of the lock for `flight` at `xf` (the nose is -z) among `targets` (JetTargets.all), preferring `prefer`.
## `sight`: Callable(from: Vector3, to: Vector3) -> bool (JetTargets.line_clear in the game; tests pass their own).
func step(flight: Object, xf: Transform3D, targets: Array, prefer: Node, dt: float, sight: Callable) -> void:
	var reach: float = range_m(flight, lc)
	var cone: float = cone_rad(flight, lc)
	var origin: Vector3 = xf.origin
	var fwd: Vector3 = -xf.basis.z
	# the one being locked: does it keep it?
	if target != null:
		var keep: bool = JetTargets.alive(target) and target.is_in_group(JetTargets.GROUP)
		if keep:
			var d: Dictionary = JetTargets.info(target)
			keep = lockable(d) and in_cone(origin, fwd, d, cone * float(lc.get("break_cone_mult", 1.25)), reach) \
				and sight.call(origin, d["pos"] as Vector3)
		if not keep:
			reset()
	# the candidate
	var cand: Node = target
	if prefer != null and prefer != target and JetTargets.alive(prefer):
		var dp: Dictionary = JetTargets.info(prefer)
		if lockable(dp) and in_cone(origin, fwd, dp, cone, reach) and sight.call(origin, dp["pos"] as Vector3):
			cand = prefer
	if cand == null:
		cand = _nearest(origin, fwd, targets, cone, reach, sight)
	if cand != target:
		if target != null:
			breaks += 1
		target = cand
		progress = 0.0
	if target == null:
		progress = 0.0
		locked = false
		return
	var mult: float = maxf(0.05, float(JetTargets.info(target)["lock_mult"]))
	progress = minf(1.0, progress + dt / (time_s(flight, lc) * mult))
	locked = progress >= 1.0


## The lockable target nearest the nose inside the cone and range, in sight (the nearest few by angle are checked).
func _nearest(origin: Vector3, fwd: Vector3, targets: Array, cone: float, reach: float, sight: Callable) -> Node:
	var order: Array = []
	for n: Variant in targets:
		if not JetTargets.alive(n):
			continue
		var d: Dictionary = JetTargets.info(n)
		if not lockable(d) or not in_cone(origin, fwd, d, cone, reach):
			continue
		order.append([fwd.angle_to((d["pos"] as Vector3) - origin), n, d["pos"]])
	if order.is_empty():
		return null
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for k: int in mini(order.size(), int(lc.get("candidates_checked", 3))):
		if sight.call(origin, order[k][2] as Vector3):
			return order[k][1]
	return null
