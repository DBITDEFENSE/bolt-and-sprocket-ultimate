class_name CasingPool
extends Node3D
## Ejected brass (UPDATE 05 section 6, T-095; rebuilt in UPDATE 25, T-354). One MultiMesh per cartridge family with
## our own procedural meshes (a lathed case with a rim, a neck and a mouth; a shotgun hull of red or green card on a
## brass head; the Garand's en-bloc clip), a pool of `slots` cases of which `cap()` are in use, the oldest recycled
## first. Every number is data (data/gravelight/gunfeel.json "brass"; the family of every weapon is brass.weapons).
##
## Motion is a kinematic simulation on a fixed `step_hz` grid PER CASING (its own accumulator, so a case ejected on any
## frame follows the same path at 30, 60 or 144 fps; the drawn pose is interpolated between two steps): gravity, exact
## drag, one swept ray per step (the case's whole step is cast, so nothing tunnels through a floor or a wall), a bounce
## by the surface it hit, then rolling friction, a slow settle until its axis lies flat on the floor it landed on, and
## sleep. A lying case checks its support now and then and falls again if the floor went (a lift, a door). Rigid
## bodies were measured against this (docs/u25/t354_brass_sound.md) and not used.
##
## The landing sound is picked by the SURFACE under the case (SurfaceTable, the one table the player's footsteps
## read), only for a real bounce, within `tink.max_dist_m` of the listener and inside `tink.per_second`.
## Preallocated: nothing is created per shot. Owned by Effects; eject through Effects.casing().

## Numerical thresholds (not tunables): below EPS a vector or an angle is zero, FLAT_ARC is "its axis already lies in the floor
## plane", AXIS_PICK picks a helper axis not parallel to a normal, CULL_BOX is the pools' bounding box, DB_DECADE the dB of a decade of amplitude.
const EPS: float = 0.0001
const EPS_SQ: float = 0.0000000001
const FLAT_ARC: float = 0.9999
const AXIS_PICK: float = 0.9
const CULL_BOX: float = 4000.0
const DB_DECADE: float = 20.0
const LN10: float = 2.302585
const SUPPORT_REACH: float = 1.5
const QUAD: PackedInt32Array = [0, 1, 2, 1, 3, 2]
const QUAD_FLIP: PackedInt32Array = [0, 2, 1, 1, 2, 3]
const FREE: int = 0
const FLY: int = 1
const LAY: int = 2
const HIDDEN: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

class Case:
	var fam: int = -1
	var state: int = FREE
	var seq: int = 0
	var age: float = 0.0
	var acc: float = 0.0
	var p: Vector3 = Vector3.ZERO
	var p0: Vector3 = Vector3.ZERO
	var q: Quaternion = Quaternion.IDENTITY
	var q0: Quaternion = Quaternion.IDENTITY
	var v: Vector3 = Vector3.ZERO
	var w: Vector3 = Vector3.ZERO
	var n: Vector3 = Vector3.UP
	var contact: bool = false
	var surf: String = ""
	var bounces: int = 0
	var tinks: int = 0
	var wake_t: float = 0.0
	var remote: bool = false
	var dirty: bool = false
	# Simulation slots keep their stable indices and update order. The render index belongs
	# only to the live prefix of this family's MultiMesh.
	var draw_index: int = -1
	var last_draw: Transform3D = HIDDEN

var cfg: Dictionary = {}
var slots: int = 0
var step_dt: float = 0.0
## Casings thrown (tests / the dev overlay).
var ejected: int = 0
## Tests: record every landing sound instead of (as well as) playing it: {key, surface, at, db, family}.
var log_tinks: bool = false
var tink_log: Array = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _cases: Array[Case] = []
var _fams: Array[Dictionary] = []
var _fam_index: Dictionary = {}
var _next: int = 0
var _seq: int = 0
var _live: int = 0
var _scan_end: int = 0  # one past the highest simulation slot still in use
var _remote_live: int = 0
var _clock: float = 0.0
var _last_tink: float = -100.0
var _tink_times: PackedFloat64Array = PackedFloat64Array()
var _listener: Vector3 = Vector3.ZERO
var _has_listener: bool = false
var _space: PhysicsDirectSpaceState3D = null
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _classify_cache: Dictionary = {}
var _drag_step: float = 1.0
var _skid_step: float = 1.0
var _roll_step: Dictionary = {}
var _map_id: StringName = &""


func setup(brass_cfg: Dictionary) -> void:
	cfg = brass_cfg
	slots = int(cfg["slots"])
	rng.randomize()
	var fams: Dictionary = cfg["families"]
	for fname: String in fams.keys():
		_add_family(fname, fams[fname])
	for i: int in slots:
		_cases.append(Case.new())
	_refresh()
	if GLFeel != null and not GLFeel.changed.is_connected(_on_feel_changed):
		GLFeel.changed.connect(_on_feel_changed)


func _exit_tree() -> void:
	if GLFeel != null and GLFeel.changed.is_connected(_on_feel_changed):
		GLFeel.changed.disconnect(_on_feel_changed)


func _on_feel_changed(_path: String) -> void:
	_refresh()


## The numbers derived from the data (so a slider is live): the fixed step, exact per-step drag factors, the sizes.
func _refresh() -> void:
	step_dt = 1.0 / float(cfg["step_hz"])
	var contact: Dictionary = cfg["contact"]
	_drag_step = exp(-float(cfg["drag"]) * step_dt)
	_skid_step = exp(-float(contact["axis_skid"]) * step_dt)
	_roll_step.clear()
	for s: String in (cfg["surfaces"] as Dictionary).keys():
		_roll_step[s] = exp(-float(((cfg["surfaces"] as Dictionary)[s] as Dictionary)["roll"]) * step_dt)
	var size_k: float = float(cfg["size_k"])
	var cast_k: float = float(cfg["cast_k"])
	for f: Dictionary in _fams:
		var half: float = float(f["length_m"]) * 0.5 * size_k
		var body: float = (float(f["height_m"]) * 0.5 if f["shape"] == "clip" else float(f["body_r_m"])) * size_k
		f["half"] = half
		f["body"] = body
		f["cast"] = body + cast_k * maxf(0.0, half - body)


func family_names() -> Array:
	return _fam_index.keys()


func has_family(fname: String) -> bool:
	return _fam_index.has(fname)


func family_info(fname: String) -> Dictionary:
	return _fams[int(_fam_index[fname])] if _fam_index.has(fname) else {}


## Most casings alive at once: the quality row, the web profile's row when smaller, never more than the pool.
func cap() -> int:
	var caps: Dictionary = cfg["cap"]
	var level: String = str(GLSettings.values.get("vfx_quality", "high"))
	var c: int = int(caps.get(level, caps["high"]))
	if GLSettings.is_compat():
		c = mini(c, int(caps["web"]))
	return clampi(c, 1, slots)


## The cartridge family of a weapon ("" = nothing leaves the gun). An upgraded id goes through its base; an id the table
## does not know falls back to the holder's kind (pistol / rifle / shell; "none" = nothing).
func family_for(weapon_id: StringName, kind: String = "") -> String:
	var table: Dictionary = cfg["weapons"]
	var id: String = String(weapon_id)
	if id != "":
		var base: String = _base_id(id)
		if table.has(base):
			var f: String = str(table[base])
			return "" if f == "none" else f
	if kind == "" or kind == "none":
		return ""
	return str((cfg["kind_default"] as Dictionary).get(kind, ""))


## How many cases a break-open reload throws for this weapon (brass.reload_eject; "default" for a gun not named).
func reload_count(weapon_id: StringName) -> int:
	if family_for(weapon_id) == "":
		return 0
	var r: Dictionary = cfg["reload_eject"]
	return int(r.get(_base_id(String(weapon_id)), r["default"]))


static func _base_id(id: String) -> String:
	var weapons: Dictionary = GLData.table("weapons")
	var up: Dictionary = weapons.get("upgraded", {})
	if up.has(id):
		return str((up[id] as Dictionary).get("base", id))
	return id.trim_suffix("_up")


## A thrown case for `weapon_id`, from a gun port: the speed ranges are brass.eject (or the gun's own `ports` row) in
## the gun's frame (right / up / back unit vectors), times the family's speed, plus the shooter's velocity.
func eject_port(weapon_id: StringName, kind: String, from: Vector3, right: Vector3, up: Vector3, back: Vector3, inherit: Vector3, opts: Dictionary = {}) -> int:
	var fam: String = family_for(weapon_id, kind)
	if fam == "":
		return -1
	var e: Dictionary = cfg["eject"]
	var port: Dictionary = (cfg["ports"] as Dictionary).get(_base_id(String(weapon_id)), {})
	var f: Dictionary = _fams[int(_fam_index[fam])]
	var k: float = float(e["speed_k"]) * float(f["speed_k"])
	var vel: Vector3 = (right * _range(port.get("right", e["right"])) + up * _range(port.get("up", e["up"])) + back * _range(port.get("back", e["back"]))) * k + inherit
	var basis: Basis = Basis(right, up, back).orthonormalized() * Basis(Vector3.UP, PI * 0.5)
	return eject(fam, from, vel, basis, opts)


func _range(r: Variant) -> float:
	return rng.randf_range(float((r as Array)[0]), float((r as Array)[1]))


## Throws one case of `family` from `from` with world velocity `vel`, its axis (local Z) along `basis`. Returns the
## slot, or -1 when nothing was thrown (an unknown family, a remote shot over its budget or too far away).
## opts: remote (bool), spin (Vector3 rad/s in the case's frame, replaces the random one).
func eject(family: String, from: Vector3, vel: Vector3, basis: Basis, opts: Dictionary = {}) -> int:
	if not _fam_index.has(family):
		return -1
	var remote: bool = bool(opts.get("remote", false))
	if remote:
		if _remote_live >= int(cfg["remote_cap"]):
			return -1
		_update_listener()
		if _has_listener and _listener.distance_to(from) > float(cfg["remote_max_dist_m"]):
			return -1
	var c_cap: int = cap()
	_next = _next % c_cap
	var slot: int = _next
	_next = (slot + 1) % c_cap
	var c: Case = _cases[slot]
	if c.state != FREE:
		_free(slot)
	var fi: int = int(_fam_index[family])
	var f: Dictionary = _fams[fi]
	_seq += 1
	ejected += 1
	c.fam = fi
	c.state = FLY
	c.seq = _seq
	c.age = 0.0
	c.acc = 0.0
	c.p = from
	c.p0 = from
	c.q = basis.orthonormalized().get_rotation_quaternion()
	c.q0 = c.q
	c.v = vel
	var e: Dictionary = cfg["eject"]
	var sp: Array = e["spin"]
	var local_spin: Vector3 = opts["spin"] if opts.has("spin") else Vector3(rng.randf_range(-1.0, 1.0) * float(sp[0]), rng.randf_range(-1.0, 1.0) * float(sp[1]), rng.randf_range(-1.0, 1.0) * float(sp[2]))
	c.w = (c.q * local_spin) * float(e["spin_k"]) * float(f["spin_k"])
	c.n = Vector3.UP
	c.contact = false
	c.surf = ""
	c.bounces = 0
	c.tinks = 0
	c.wake_t = 0.0
	c.remote = remote
	c.dirty = true
	_live += 1
	_scan_end = maxi(_scan_end, slot + 1)
	if remote:
		_remote_live += 1
	var owners: Array = f["owners"]
	var mm: MultiMesh = f["mm"]
	c.draw_index = int(f["live"])
	owners[c.draw_index] = slot
	c.last_draw = HIDDEN
	mm.set_instance_transform(c.draw_index, HIDDEN)
	f["live"] = c.draw_index + 1
	mm.visible_instance_count = c.draw_index + 1
	if c.draw_index == 0:
		(f["mmi"] as MultiMeshInstance3D).show()
	return slot


func _free(slot: int) -> void:
	var c: Case = _cases[slot]
	if c.state == FREE:
		return
	var f: Dictionary = _fams[c.fam]
	# Fill a hole with the last visible pose. Use the cached interpolated transform so
	# sleeping instances never flash back to their last physics step or need GPU readback.
	var last: int = int(f["live"]) - 1
	var owners: Array = f["owners"]
	var mm: MultiMesh = f["mm"]
	if c.draw_index != last:
		var moved_slot: int = int(owners[last])
		var moved: Case = _cases[moved_slot]
		moved.draw_index = c.draw_index
		owners[c.draw_index] = moved_slot
		mm.set_instance_transform(moved.draw_index, moved.last_draw)
	owners[last] = -1
	f["live"] = last
	mm.visible_instance_count = last
	if last == 0:
		(f["mmi"] as MultiMeshInstance3D).hide()
	c.draw_index = -1
	_live -= 1
	if c.remote:
		_remote_live -= 1
	c.state = FREE
	c.fam = -1
	while _scan_end > 0 and _cases[_scan_end - 1].state == FREE:
		_scan_end -= 1


func _process(delta: float) -> void:
	advance(delta)


## Moves the pool by `delta` seconds (the frame; tests call it with 1/30, 1/60 or 1/144).
func advance(delta: float) -> void:
	_clock += delta
	if _live <= 0:
		return
	_update_listener()
	_space = get_world_3d().direct_space_state if is_inside_tree() else null
	_map_id = GameState.map_id
	var life: float = float(cfg["life_s"])
	var fade: float = float(cfg["fade_s"])
	var size_k: float = float(cfg["size_k"])
	var max_steps: int = int(cfg["max_steps"])
	for slot: int in _scan_end:
		var c: Case = _cases[slot]
		if c.state == FREE:
			continue
		c.age += delta
		if c.age >= life:
			_free(slot)
			continue
		var f: Dictionary = _fams[c.fam]
		if c.state == FLY:
			c.acc += delta
			var steps: int = 0
			while c.acc >= step_dt and c.state == FLY:
				c.acc -= step_dt
				_step(c, f)
				steps += 1
				if steps >= max_steps:
					c.acc = minf(c.acc, step_dt)
					break
			var alpha: float = clampf(c.acc / step_dt, 0.0, 1.0) if c.state == FLY else 1.0
			_draw(slot, c, f, c.p0.lerp(c.p, alpha), c.q0.slerp(c.q, alpha), size_k, life, fade)
		else:
			c.wake_t += delta
			if c.wake_t >= float(((cfg["contact"]) as Dictionary)["wake_check_s"]):
				c.wake_t = 0.0
				_check_support(c, f)
			if c.dirty or c.age > life - fade:
				c.dirty = false
				_draw(slot, c, f, c.p, c.q, size_k, life, fade)


func _draw(_slot: int, c: Case, f: Dictionary, pos: Vector3, rot: Quaternion, size_k: float, life: float, fade: float) -> void:
	var k: float = size_k
	var left: float = life - c.age
	if left < fade:
		k *= maxf(0.0, left / fade)
	c.last_draw = Transform3D(Basis(rot).scaled(Vector3.ONE * k), pos)
	(f["mm"] as MultiMesh).set_instance_transform(c.draw_index, c.last_draw)


func _update_listener() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	_has_listener = cam != null
	if _has_listener:
		_listener = cam.global_position


# ------------------------------------------------------------------------------------------ the simulation

func _cast(from: Vector3, to: Vector3) -> Dictionary:
	if _space == null:
		return {}
	_query.from = from
	_query.to = to
	_query.collision_mask = int(cfg["mask"])
	return _space.intersect_ray(_query)


func _step(c: Case, f: Dictionary) -> void:
	var contact: Dictionary = cfg["contact"]
	c.p0 = c.p
	c.q0 = c.q
	c.v.y -= float(cfg["gravity"]) * step_dt
	c.v *= _drag_step
	var cast_r: float = float(f["cast"])
	var skin: float = cast_r * float(cfg["skin_k"])
	if c.contact:
		_step_contact(c, f, contact, skin)
		return
	var dp: Vector3 = c.v * step_dt
	var dist: float = dp.length()
	if dist > EPS:
		var hit: Dictionary = _cast(c.p, c.p + dp + dp / dist * skin)
		if not hit.is_empty():
			_land(c, f, hit, contact)
			return
	c.p += dp
	_spin(c)


func _spin(c: Case) -> void:
	var wl: float = c.w.length()
	if wl > EPS:
		c.q = (Quaternion(c.w / wl, wl * step_dt) * c.q).normalized()


## A swept ray found a surface: bounce when it came in fast, else settle into contact with it.
func _land(c: Case, f: Dictionary, hit: Dictionary, contact: Dictionary) -> void:
	var nrm: Vector3 = hit["normal"]
	if nrm.dot(c.v) > 0.0:
		nrm = -nrm
	var surf: String = _surface_of(hit)
	var sm: Dictionary = (cfg["surfaces"] as Dictionary)[surf]
	var axis: Vector3 = c.q * Vector3.BACK
	var off: float = float(f["body"]) + (float(f["cast"]) - float(f["body"])) * absf(axis.dot(nrm))
	c.p = (hit["position"] as Vector3) + nrm * off
	var vn: float = c.v.dot(nrm)
	c.surf = surf
	if -vn > float(contact["rest_speed"]):
		c.v = (c.v - nrm * vn) * (1.0 - float(contact["tangent_loss"])) - nrm * vn * float(cfg["bounce"]) * float(sm["bounce"])
		c.w *= float(contact["spin_loss"])
		c.bounces += 1
		c.contact = false
		_tink(c, f, -vn, surf)
	else:
		c.v -= nrm * minf(vn, 0.0)
		c.contact = true
		c.n = nrm
	_spin(c)


## Rolling, skidding, settling and sleeping while in contact with a floor, and the sweep to the next spot.
func _step_contact(c: Case, f: Dictionary, contact: Dictionary, skin: float) -> void:
	var nrm: Vector3 = c.n
	var vn: float = c.v.dot(nrm)
	if vn < 0.0:
		c.v -= nrm * vn
	var axis: Vector3 = c.q * Vector3.BACK
	var a_t: Vector3 = axis - nrm * axis.dot(nrm)
	var tilt: float = a_t.length()
	if tilt < EPS:
		a_t = nrm.cross(Vector3.RIGHT if absf(nrm.x) < AXIS_PICK else Vector3.UP).normalized()
		tilt = 0.0
	else:
		a_t /= tilt
	# skid along the case, roll across it
	var v_ax: Vector3 = a_t * c.v.dot(a_t) * _skid_step
	var v_perp: Vector3 = c.v - a_t * c.v.dot(a_t)
	v_perp *= float(_roll_step.get(c.surf, _roll_step["stone"]))
	c.v = v_ax + v_perp
	# the roll turns the case about its own axis; the axis settles flat onto the floor (and a clip onto its side)
	var body: float = maxf(EPS, float(f["body"]))
	c.w = a_t * (nrm.cross(v_perp) / body).dot(a_t)
	var k: float = 1.0 - exp(-float(contact["settle_rate"]) * step_dt)
	if tilt < FLAT_ARC:
		var flat: Quaternion = Quaternion(axis.normalized(), a_t) * c.q
		c.q = c.q.slerp(flat, k)
	if f["shape"] == "clip":
		c.q = _roll_flat(c.q, nrm, k)
	_spin(c)
	var dp: Vector3 = c.v * step_dt
	var dist: float = dp.length()
	if dist > EPS:
		var wall: Dictionary = _cast(c.p, c.p + dp + dp / dist * skin)
		if not wall.is_empty() and (wall["normal"] as Vector3).dot(nrm) < float(contact["flat_min_y"]):
			_land(c, f, wall, contact)
			return
	c.p += dp
	var support: Dictionary = _cast(c.p + nrm * skin * 0.5, c.p - nrm * (skin * SUPPORT_REACH))
	if support.is_empty():
		c.contact = false
		return
	var sn: Vector3 = support["normal"]
	c.n = sn
	axis = c.q * Vector3.BACK
	var off: float = float(f["body"]) + (float(f["cast"]) - float(f["body"])) * absf(axis.dot(sn))
	c.p = (support["position"] as Vector3) + sn * off
	c.surf = _surface_of(support)
	if c.v.length() < float(contact["sleep_speed"]) and sn.y >= float(contact["flat_min_y"]) and absf(axis.dot(sn)) < float(contact["sleep_tilt"]):
		_sleep(c, f, support)


func _sleep(c: Case, f: Dictionary, support: Dictionary) -> void:
	var sn: Vector3 = c.n
	var axis: Vector3 = c.q * Vector3.BACK
	var a_t: Vector3 = (axis - sn * axis.dot(sn)).normalized()
	c.q = (Quaternion(axis.normalized(), a_t) * c.q).normalized()
	if f["shape"] == "clip":
		c.q = _roll_flat(c.q, sn, 1.0)
	c.p = (support["position"] as Vector3) + sn * float(f["body"])
	c.p0 = c.p
	c.q0 = c.q
	c.v = Vector3.ZERO
	c.w = Vector3.ZERO
	c.state = LAY
	c.wake_t = 0.0
	c.dirty = true


## Turns a flat clip about its long axis until its local Y points along the floor normal (or its opposite).
func _roll_flat(q: Quaternion, nrm: Vector3, k: float) -> Quaternion:
	var axis: Vector3 = (q * Vector3.BACK).normalized()
	var y: Vector3 = q * Vector3.UP
	var target: Vector3 = nrm - axis * nrm.dot(axis)
	if target.length_squared() < EPS:
		return q
	target = target.normalized()
	if y.dot(target) < 0.0:
		target = -target
	var ang: float = atan2(y.cross(target).dot(axis), y.dot(target))
	return (Quaternion(axis, ang * k) * q).normalized()


## A lying case that has lost its floor (a lift moved, a door opened) falls again.
func _check_support(c: Case, f: Dictionary) -> void:
	var probe: float = float(((cfg["contact"]) as Dictionary)["wake_probe_m"])
	var hit: Dictionary = _cast(c.p + c.n * float(f["body"]), c.p - c.n * (float(f["body"]) + probe))
	if hit.is_empty():
		c.state = FLY
		c.contact = false
		c.v = Vector3.ZERO
		c.acc = 0.0
		c.p0 = c.p
		c.q0 = c.q


func _surface_of(hit: Dictionary) -> String:
	var col: Object = hit.get("collider") as Object
	if col == null:
		return SurfaceTable.default_for_map(_map_id)
	var id: int = col.get_instance_id()
	var s: String = str(_classify_cache.get(id, ""))
	if s == "":
		s = SurfaceTable.classify(col as Node, _map_id)
		if _classify_cache.size() > int(cfg["classify_cache_max"]):
			_classify_cache.clear()
		_classify_cache[id] = s
	if s == SurfaceTable.GROUND:
		s = SurfaceTable.settle_ground(hit["position"], _space, [], _map_id)
	return s if (cfg["surfaces"] as Dictionary).has(s) else SurfaceTable.default_for_map(_map_id)


# ------------------------------------------------------------------------------------------ the landing sound

func _tink(c: Case, f: Dictionary, speed: float, surf: String) -> void:
	var t: Dictionary = cfg["tink"]
	if c.tinks >= int(t["per_casing"]) or speed < float(t["min_speed"]):
		return
	if _has_listener and _listener.distance_to(c.p) > float(t["max_dist_m"]):
		return
	if _clock - _last_tink < float(t["min_gap_s"]):
		return
	var keep: PackedFloat64Array = PackedFloat64Array()
	for tm: float in _tink_times:
		if _clock - tm < 1.0:
			keep.append(tm)
	_tink_times = keep
	if _tink_times.size() >= int(t["per_second"]):
		return
	var key: String = SurfaceTable.brass_key(str(f["kind"]), surf)
	if key == "":
		return
	_last_tink = _clock
	_tink_times.append(_clock)
	c.tinks += 1
	var vr: Array = t["vel_db"]
	var db: float = float(t["db"]) + clampf(DB_DECADE * log(speed / float(t["vel_ref"])) / LN10, float(vr[0]), float(vr[1]))
	if c.tinks > 1:
		db += float(t["second_db"])
	if log_tinks:
		tink_log.append({"t": _clock, "key": key, "surface": surf, "at": c.p, "db": db, "family": str(f["name"])})
	if not is_inside_tree() or not AudioDirector.has_sound(key):
		return
	var pl: AudioStreamPlayer3D = AudioDirector.play_3d(key, c.p, db, float(t["jitter"]))
	if pl != null:
		var tp: Array = f["tink_pitch"]
		pl.pitch_scale *= rng.randf_range(float(tp[0]), float(tp[1]))


# ------------------------------------------------------------------------------------------ queries (tests, tools)

func live_count() -> int:
	return _live


func flying_count() -> int:
	var n: int = 0
	for c: Case in _cases:
		if c.state == FLY:
			n += 1
	return n


func lying_count() -> int:
	var n: int = 0
	for c: Case in _cases:
		if c.state == LAY:
			n += 1
	return n


func kinds() -> Array:
	return _fam_index.keys()


## The state of a slot: {state: free / fly / lay, family, p, q, v, seq, age, surface, bounces}.
func case_info(slot: int) -> Dictionary:
	var c: Case = _cases[slot]
	var names: Array = ["free", "fly", "lay"]
	return {"state": names[c.state], "family": str((_fams[c.fam])["id"]) if c.fam >= 0 else "", "p": c.p, "q": c.q, "v": c.v, "seq": c.seq, "age": c.age,
		"surface": c.surf, "bounces": c.bounces, "n": c.n}


## Slots of the live cases, oldest ejected first.
func live_slots() -> Array:
	var out: Array = []
	for i: int in slots:
		if _cases[i].state != FREE:
			out.append(i)
	out.sort_custom(func(a: int, b: int) -> bool: return _cases[a].seq < _cases[b].seq)
	return out


func clear_all() -> void:
	for i: int in slots:
		_free(i)
	_next = 0
	ejected = 0
	_tink_times.clear()
	tink_log.clear()


# ------------------------------------------------------------------------------------------ meshes

func _add_family(fname: String, d: Dictionary) -> void:
	var f: Dictionary = d.duplicate(true)
	for k: String in (cfg["mesh"] as Dictionary).keys():
		if not f.has(k):
			f[k] = (cfg["mesh"] as Dictionary)[k]
	f["id"] = fname
	f["live"] = 0
	var mesh: ArrayMesh = _clip_mesh(f) if f["shape"] == "clip" else _case_mesh(f)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = slots
	mm.visible_instance_count = 0
	var owners: Array[int] = []
	owners.resize(slots)
	owners.fill(-1)
	f["owners"] = owners
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Casings_" + fname
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3.ONE * -CULL_BOX, Vector3.ONE * CULL_BOX * 2.0)
	mmi.visible = false
	add_child(mmi)
	f["mm"] = mm
	f["mmi"] = mmi
	_fam_index[fname] = _fams.size()
	_fams.append(f)


static func _material(d: Dictionary) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var a: Array = d["albedo"]
	m.albedo_color = Color(float(a[0]), float(a[1]), float(a[2]))
	m.metallic = float(d["metallic"])
	m.roughness = float(d["roughness"])
	return m


## A lathed case along +Z, centred, base at -Z: [rim, groove, body, shoulder, neck, mouth] from the family's metres.
## A hull is a card tube on a brass head (two surfaces).
static func _case_mesh(f: Dictionary) -> ArrayMesh:
	var length: float = float(f["length_m"])
	var body_r: float = float(f["body_r_m"])
	var rim_r: float = float(f["rim_r_m"])
	var neck_r: float = float(f["neck_r_m"])
	var z0: float = -length * 0.5
	var z1: float = length * 0.5
	var rim_h: float = clampf(length * float(f["rim_h_k"]), float(f["rim_h_min_m"]), float(f["rim_h_max_m"]))
	var groove_r: float = minf(body_r, rim_r) * float(f["groove_k"])
	var brass: Array = []     # polylines of (z, r): the metal
	var card: Array = []      # the hull's tube
	var is_hull: bool = str(f["kind"]) == "hull"
	var head_top: float = z0 + (float(f["base_h_m"]) if is_hull else length)
	var outer: Array = [Vector2(z0, 0.0), Vector2(z0, rim_r), Vector2(z0 + rim_h, rim_r), Vector2(z0 + rim_h, groove_r),
		Vector2(z0 + rim_h * 2.0, body_r)]
	if is_hull:
		outer.append(Vector2(head_top, body_r))
		brass.append(outer)
		var tube: Array = [Vector2(head_top, body_r), Vector2(z1 - length * float(f["crimp_k"]), neck_r), Vector2(z1, neck_r * float(f["crimp_r_k"])),
			Vector2(z1, neck_r * float(f["mouth_k"])), Vector2(z1 - length * float(f["mouth_depth_k"]), neck_r * float(f["mouth_k"])),
			Vector2(z1 - length * float(f["mouth_depth_k"]), 0.0)]
		card.append(tube)
	else:
		var shoulder_at: float = float(f["shoulder_at"])
		var body_end: float = z0 + length * shoulder_at
		if shoulder_at >= float(f["straight_at"]):
			outer.append(Vector2(z1, neck_r))
		else:
			outer.append(Vector2(body_end, body_r))
			outer.append(Vector2(minf(z1, body_end + length * float(f["shoulder_len_k"])), neck_r))
			outer.append(Vector2(z1, neck_r))
		outer.append(Vector2(z1, neck_r * float(f["mouth_k"])))
		outer.append(Vector2(z1 - length * float(f["mouth_depth_k"]), neck_r * float(f["mouth_k"])))
		outer.append(Vector2(z1 - length * float(f["mouth_depth_k"]), 0.0))
		brass.append(outer)
	var mesh: ArrayMesh = ArrayMesh.new()
	var mat: StandardMaterial3D = _material(f["material"])
	_lathe_surface(mesh, brass, mat, int(f["segments"]))
	if not card.is_empty():
		_lathe_surface(mesh, card, _material(f["hull_material"]), int(f["segments"]))
	return mesh


static func _lathe_surface(mesh: ArrayMesh, polylines: Array, mat: Material, segments: int) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for line: Variant in polylines:
		var pts: Array = line
		for s: int in pts.size() - 1:
			var a: Vector2 = pts[s]
			var b: Vector2 = pts[s + 1]
			var t: Vector2 = b - a
			if t.length_squared() < EPS_SQ:
				continue
			var nr: Vector2 = Vector2(-t.y, t.x).normalized()   # (dz-part, r-part) of the outward normal: (z, r)
			var base: int = verts.size()
			for i: int in segments + 1:
				var ang: float = TAU * float(i) / float(segments)
				var cs: float = cos(ang)
				var sn: float = sin(ang)
				verts.append(Vector3(a.y * cs, a.y * sn, a.x))
				verts.append(Vector3(b.y * cs, b.y * sn, b.x))
				var nv: Vector3 = Vector3(nr.y * cs, nr.y * sn, nr.x)
				norms.append(nv)
				norms.append(nv)
			for i: int in segments:
				var o: int = base + i * 2
				# two triangles per quad, wound so the face normal agrees with the outward one
				var p0: Vector3 = verts[o]
				var p1: Vector3 = verts[o + 1]
				var p2: Vector3 = verts[o + 2]
				var face: Vector3 = (p1 - p0).cross(p2 - p0)
				if face.dot(norms[o]) >= 0.0:
					for k: int in QUAD:
						idx.append(o + k)
				else:
					for k: int in QUAD_FLIP:
						idx.append(o + k)
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## The en-bloc clip: a steel channel (floor and two walls) with a lip at each end, along +Z, open side up (+Y).
static func _clip_mesh(f: Dictionary) -> ArrayMesh:
	var l: float = float(f["length_m"])
	var w: float = float(f["width_m"])
	var h: float = float(f["height_m"])
	var t: float = float(f["wall_m"])
	var lip: float = float(f["lip_k"])
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()
	_box(verts, norms, idx, Vector3(0.0, -h * 0.5 + t * 0.5, 0.0), Vector3(w, t, l))
	_box(verts, norms, idx, Vector3(-w * 0.5 + t * 0.5, 0.0, 0.0), Vector3(t, h, l))
	_box(verts, norms, idx, Vector3(w * 0.5 - t * 0.5, 0.0, 0.0), Vector3(t, h, l))
	_box(verts, norms, idx, Vector3(0.0, 0.0, -l * 0.5 + t * 0.5), Vector3(w, h * lip, t))
	_box(verts, norms, idx, Vector3(0.0, 0.0, l * 0.5 - t * 0.5), Vector3(w, h * lip, t))
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material(f["material"]))
	return mesh


static func _box(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array, centre: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.BACK, Vector3.LEFT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for fc: Variant in faces:
		var nrm: Vector3 = (fc as Array)[0]
		var u: Vector3 = (fc as Array)[1]
		var v: Vector3 = nrm.cross(u)
		var o: int = verts.size()
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				verts.append(centre + _scaled(nrm, h) + _scaled(u, h) * sx + _scaled(v, h) * sy)
				norms.append(nrm)
		# corners are (-,-) (-,+) (+,-) (+,+): two triangles, wound outward
		var a: Vector3 = verts[o]
		var b: Vector3 = verts[o + 1]
		var c: Vector3 = verts[o + 2]
		if (b - a).cross(c - a).dot(nrm) >= 0.0:
			for k: int in QUAD:
				idx.append(o + k)
		else:
			for k: int in QUAD_FLIP:
				idx.append(o + k)


static func _scaled(axis: Vector3, half: Vector3) -> Vector3:
	return Vector3(axis.x * half.x, axis.y * half.y, axis.z * half.z)
