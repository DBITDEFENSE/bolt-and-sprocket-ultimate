extends RefCounted
## Local presentation only. All clip phases except the idle and smoke tails come from the holder.
## No input map, animation player, game clock, random stream or per-frame allocation.

const IDLE_DELAY: float = 12.0
const INSPECT_TIME: float = 1.85

var offset: Vector3 = Vector3.ZERO
var angles: Vector3 = Vector3.ZERO
var _idle_time: float = 0.0
var _heat: float = 0.0
var _quiet: float = 0.0
var _wisps: int = 0


func reset() -> void:
	offset = Vector3.ZERO
	angles = Vector3.ZERO
	_idle_time = 0.0
	_heat = 0.0
	_quiet = 0.0
	_wisps = 0


## The body rolls in, turns the piece to the light, pauses, then lets the wrist settle.
## Play once per uninterrupted idle. Any action takes ownership of the rig immediately.
func begin_frame(delta: float, idle: bool) -> void:
	offset = Vector3.ZERO
	angles = Vector3.ZERO
	_idle_time = minf(_idle_time + delta, IDLE_DELAY + INSPECT_TIME) if idle else 0.0
	if _idle_time <= IDLE_DELAY or _idle_time >= IDLE_DELAY + INSPECT_TIME:
		return
	var p: float = (_idle_time - IDLE_DELAY) / INSPECT_TIME
	var lift_weight: float = smoothstep(0.0, 0.24, p) * (1.0 - smoothstep(0.70, 1.0, p))
	var turn: float = smoothstep(0.05, 0.31, p) - smoothstep(0.42, 0.70, p)
	var roll: float = smoothstep(0.43, 0.66, p) - smoothstep(0.72, 0.98, p)
	offset = Vector3(-0.045 * lift_weight + 0.018 * roll, 0.036 * lift_weight, 0.015 * turn)
	angles = Vector3(0.08 * lift_weight, 0.34 * turn - 0.14 * roll, 0.28 * turn - 0.19 * roll)


## Two beats of wrist weight on top of the existing per-family hand and prop animation.
## Both ends rest at zero, including when a short repeating clip loops.
func reload_pose(p: float, empty: bool, repeating: bool) -> void:
	var lift: float = smoothstep(0.0, 0.17, p) - smoothstep(0.20, 0.48, p)
	var catch_weight: float = smoothstep(0.49, 0.62, p) - smoothstep(0.62, 0.75, p)
	var settle: float = smoothstep(0.72, 0.85, p) - smoothstep(0.85, 1.0, p)
	var weight: float = (1.0 if empty else 0.65) * (0.4 if repeating else 1.0)
	var shift: float = lift - catch_weight + settle * (0.65 if empty else -0.18)
	offset += Vector3(-0.006 * lift, 0.009 * shift, -0.006 * catch_weight) * weight
	angles += Vector3(0.037 * shift, 0.026 * lift, 0.047 * lift - 0.04 * catch_weight) * weight


## A shallow arc over the existing rise. The authored start, end and draw duration stay fixed.
func draw_pose(remaining: float) -> void:
	var arc: float = 4.0 * remaining * (1.0 - remaining)
	offset += Vector3(-0.012, 0.008, 0.006) * arc
	angles += Vector3(-0.025, 0.04, -0.07) * arc


## Only a cluster of flashes primes the tail. Repeated flashes defer it. A pause can never build
## up a backlog of particles. The scene's existing quality-scaled pool still owns every puff.
func note_flash() -> void:
	_heat = minf(5.0, _heat + 1.0)
	_quiet = 0.0
	if _heat >= 3.0:
		_wisps = 2


func tick_wisp(delta: float) -> float:
	if _heat == 0.0 and _wisps == 0:
		return 0.0
	_heat = maxf(0.0, _heat - delta * 2.8)
	_quiet += delta
	if _quiet > 0.6:
		_wisps = 0
	elif _wisps == 2 and _quiet >= 0.18:
		_wisps = 1
		return 0.38
	elif _wisps == 1 and _quiet >= 0.36:
		_wisps = 0
		return 0.15
	return 0.0
