class_name FallDefender
extends RefCounted
## UPDATE 27b (T-376): the scripted defender of a falling pilot, for the smoke and the probe (and a model for bot mode,
## T-377). It plays fair, through the canopy's doors only (Parachute.aim_override / fire_override / melee_override):
## it reacts to a demon's tell `react_s` after it began (0.35 s), looks at it with `wander_deg` of wander (2 degrees,
## re-rolled every half second), fires while the view is within fire_deg of it, hammers the melee key five times a
## second (after the same reaction) when one has latched on, and otherwise looks round slowly.

var react_s: float = 0.35
var wander_deg: float = 2.0
var fire_deg: float = 3.0
var hammer_hz: float = 5.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seen: Dictionary = {}       # demon -> fall time its commit was first seen
var _wander: Vector3 = Vector3.ZERO
var _wander_t: float = 0.0
var _latch_t: float = 0.0
var _hammer_t: float = 0.0
var _fire_toggle: bool = false


func _init(seed_v: int = 1) -> void:
	rng.seed = seed_v


## One frame: sets the canopy's overrides for the fall `fd`.
func tick(fd: FallDemons, dt: float) -> void:
	if fd == null or not is_instance_valid(fd) or fd.chute == null or not is_instance_valid(fd.chute):
		return
	var c: Parachute = fd.chute
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = 0.5
		var a: float = rng.randf() * TAU
		_wander = Vector3(cos(a), sin(a), 0.0) * tan(deg_to_rad(wander_deg)) * rng.randf()
	# the latch: hammer the knife
	if fd.latched != null and is_instance_valid(fd.latched):
		_latch_t += dt
		c.fire_override = false
		if _latch_t >= react_s:
			_hammer_t += dt
			c.melee_override = fmod(_hammer_t * hammer_hz, 1.0) < 0.5
		return
	_latch_t = 0.0
	_hammer_t = 0.0
	c.melee_override = false
	# the committed demon whose tell it has reacted to, nearest first
	var best: Nachtmahr = null
	var bd: float = INF
	for v: Variant in fd.demons:
		if not is_instance_valid(v) or not (v as Nachtmahr).is_alive():
			continue
		var m: Variant = fd._dm.get(v, null)
		if m == null:
			continue
		var mode: int = (m as FallDemons.Dm).mode
		if mode in [FallDemons.Dv.TELL, FallDemons.Dv.DIVE]:
			if not _seen.has(v):
				_seen[v] = fd.t
			if fd.t - float(_seen[v]) >= react_s:
				var d: float = (v as Nachtmahr).global_position.distance_to(fd.eye_pos())
				if d < bd:
					bd = d
					best = v
		else:
			_seen.erase(v)
	if best == null:
		c.fire_override = false
		c.aim_override = null
		return
	var to: Vector3 = (best.global_position - fd.eye_pos()).normalized()
	var basis: Basis = Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.98 else Vector3.FORWARD)
	c.aim_override = (to + basis * _wander).normalized()
	var ang: float = rad_to_deg(fd.eye_fwd().angle_to(to))
	_fire_toggle = not _fire_toggle
	c.fire_override = ang <= fire_deg and (_fire_toggle or not fd.no_gun)
