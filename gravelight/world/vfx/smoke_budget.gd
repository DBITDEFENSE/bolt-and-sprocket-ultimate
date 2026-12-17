extends RefCounted
## One limit for ambient plumes, fire, explosions and muzzle wisps. New
## bursts displace the oldest emitter. Resume displaced continuous sources
## when there is room, but never replay a burst or a stopped fire.
var limit := 10
var active: Array[Node3D] = []
var waiting: Array[Node3D] = []
var _life: Array[float] = []
const CLEAR_M := 16.0


func _remove(i: int, displaced := false) -> void:
	var p := active[i]
	if is_instance_valid(p):
		if displaced and _life[i] < 0.0 and p.emitting:
			waiting.append(p)
		p.emitting = false
		p.hide()
	active.remove_at(i)
	_life.remove_at(i)


func _displace_oldest() -> void:
	# Engine damage is a gameplay cue. Displace ordinary plumes first,
	# retaining the same hard limit even if every slot is a damage cue.
	for i in active.size():
		if not is_instance_valid(active[i]) or not active[i].has_meta(&"damage_smoke"):
			_remove(i, true)
			return
	_remove(0, true)


func start(p: Node3D, restart := false) -> void:
	# Fade individual billboards by depth, not the emitter's centre. Even a
	# huge plume cannot put a solid sheet between the player and a close target.
	if p is GPUParticles3D and p.draw_pass_1 is QuadMesh:
		var mat := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		if mat != null and mat.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
			mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			mat.distance_fade_min_distance = CLEAR_M
			mat.distance_fade_max_distance = 30.0
	var i := active.find(p)
	if i >= 0:
		active.remove_at(i)
		_life.remove_at(i)
	waiting.erase(p)
	while active.size() >= limit:
		_displace_oldest()
	active.append(p)
	# Keep a one-shot slot until its last particle fades, even after emission
	# ends. This also works for headless tests, which have no GPU callbacks.
	_life.append(float(p.lifetime) / maxf(0.01, float(p.speed_scale)) if p.one_shot else -1.0)
	p.show()
	if restart:
		p.restart()
	p.emitting = true


func stop(p: Node3D) -> void:
	waiting.erase(p)
	var i := active.find(p)
	if i >= 0:
		_remove(i)
	else:
		p.emitting = false


func tick(dt: float, cap: int) -> void:
	limit = maxi(1, cap)
	for i in range(active.size() - 1, -1, -1):
		var p := active[i]
		if not is_instance_valid(p) or not p.is_inside_tree() or not p.visible:
			_remove(i)
		elif _life[i] >= 0.0:
			_life[i] -= dt
			if _life[i] <= 0.0:
				_remove(i)
		elif not p.emitting:
			_remove(i)
	while active.size() > limit:
		_displace_oldest()
	for i in range(waiting.size() - 1, -1, -1):
		var p := waiting[i]
		if not is_instance_valid(p) or not p.is_inside_tree():
			waiting.remove_at(i)
		elif active.size() < limit:
			start(p)
