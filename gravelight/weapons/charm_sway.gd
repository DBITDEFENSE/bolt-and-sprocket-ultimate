class_name CharmSway
extends Node3D
## UPDATE 22 section 5 (T-302): the pivot a gun charm hangs from (WeaponCosmetics.dress). A damped pendulum in world
## space: the charm hangs toward gravity whatever way the gun is turned, and swings when the gun accelerates (a turn,
## a step, the recoil, a reload) and settles back. Only the child basis changes, in the parent's space, so the
## viewmodel's FOV scale and anti-clipping compression keep working. Numbers: charms.json "sway" (stiffness, damping,
## accel: how much the gun's acceleration pushes it, max: the largest swing in radians). Purely visual.

var stiffness: float = 38.0
var damping: float = 4.5
var accel_k: float = 0.15
var max_swing: float = 0.9
## The hang direction in world space (unit; straight down at rest) and its rate of change.
var hang: Vector3 = Vector3.DOWN
var _vel: Vector3 = Vector3.ZERO
var _last_pos: Vector3 = Vector3.INF
var _last_v: Vector3 = Vector3.ZERO


func setup(cfg: Dictionary) -> void:
	var s: Dictionary = cfg.get("sway", {}) if cfg.get("sway", {}) is Dictionary else {}
	stiffness = float(s.get("stiffness", stiffness))
	damping = float(s.get("damping", damping))
	accel_k = float(s.get("accel", accel_k))
	max_swing = float(s.get("max", max_swing))


func _ready() -> void:
	_last_pos = Vector3.INF


func _process(delta: float) -> void:
	if delta <= 0.0 or not is_visible_in_tree():
		_last_pos = Vector3.INF
		return
	step(delta, global_position)
	_apply()


## One step of the pendulum given the pivot's world position (pure enough to test: no tree reads).
func step(delta: float, pos: Vector3) -> void:
	var v: Vector3 = Vector3.ZERO
	var a: Vector3 = Vector3.ZERO
	if _last_pos.is_finite():
		v = (pos - _last_pos) / delta
		a = (v - _last_v) / delta
	_last_pos = pos
	_last_v = v
	# where it would hang: gravity, pushed back against the pivot's acceleration (capped so a teleport doesn't spin it)
	var want: Vector3 = (Vector3.DOWN * 9.8 - a.limit_length(60.0) * accel_k).normalized()
	want = _limit(want, max_swing)
	var force: Vector3 = (want - hang) * stiffness - _vel * damping
	_vel += force * delta
	hang = (hang + _vel * delta).normalized()
	hang = _limit(hang, max_swing)


## A direction kept within `ang` radians of straight down.
static func _limit(d: Vector3, ang: float) -> Vector3:
	var a: float = d.angle_to(Vector3.DOWN)
	if a <= ang or a < 0.0001:
		return d
	var axis: Vector3 = Vector3.DOWN.cross(d)
	if axis.length() < 0.0001:
		return Vector3.DOWN
	return Vector3.DOWN.rotated(axis.normalized(), ang)


## The swing from straight down in radians (tests, debugging).
func swing() -> float:
	return hang.angle_to(Vector3.DOWN)


func _apply() -> void:
	var parent: Node3D = get_parent() as Node3D
	if parent == null:
		return
	var pb: Basis = parent.global_basis
	var local_down: Vector3 = (pb.inverse() * hang)
	if local_down.length() < 0.0001:
		return
	local_down = local_down.normalized()
	# turn local -Y onto the hang direction (the shortest arc), keep this node's own scale at 1 in the parent space
	var from: Vector3 = Vector3.DOWN
	var axis: Vector3 = from.cross(local_down)
	if axis.length() < 0.00001:
		basis = Basis.IDENTITY if from.dot(local_down) > 0.0 else Basis(Vector3.RIGHT, PI)
		return
	basis = Basis(axis.normalized(), from.angle_to(local_down))
