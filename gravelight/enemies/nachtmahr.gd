class_name Nachtmahr
extends Node3D
## T-295: the flying demon that hunts the Ho 229 (the owner: "THEY WILL ALSO BE ATTACKED BY FLYING DEMONS AND THEY WILL
## GET INTO DOG FIGHTS"). Spawned in waves by JetFlight while its pilot is airborne, simulated on the pilot's machine
## (the cannon that kills it and the airframe it claws are both there). Numbers: data/gravelight/jet.json "demons".
## Model: assets/ours/world/nachtmahr (tools_src/blender/world/nachtmahr.py): Body, WingL, WingR, Eyes; the wings flap.
##
## UPDATE 27 (T-368b, the lead's brief docs/u27/briefs/t368b_demons_in_front.md): a demon's life is a loop of passes
## in front of the pilot, not a tail chase (T-295's PURSUE / ATTACK / JOUST / EVADE sat on the jet's tail, where the
## nose never meets it). Every number is jet.json "demons", per level ({"easy", "assisted", "direct"}) through
## JetAssist.pick where the brief says so:
##   FORM     flies to its slot ahead of the jet (form_m out along the jet's flat heading, form_side_* to its side,
##            up to form_up_m up or down, seeded per demon) and holds it by matching the slot's velocity, so it hangs
##            in the windscreen; the easy shot, on purpose. It overtakes wide of the jet on its own side
##            (boost_speed x reform_speed_mult, reform_wide_m clear). After form_hold_s in the slot, when it is its
##            turn (`attackers` at a time), the TELL; after form_max_s ahead of the jet it goes from wherever it is.
##   TELL     tell_s: it holds, wings flared, a screech, a glow pulse.
##   RUN      the attack run at the jet from ahead: its velocity is the jet's (as it was when the run began) plus
##            closing_mps toward the jet (a pass a person can track, straight unless the jet turns, then it follows
##            at turn_rate x run_turn_mult), aimed run_aim_off_m (x 0..2, seeded) off the jet; one bolt inside
##            run_bolt_m; its claws only if it passes within claw_m. Until it passes, or run_cap_s.
##   BREAK    break_s peeling off to one side, climbing or diving, its back to the pilot; then FORM again, ahead of
##            wherever the jet now points.
##   TAIL     (not on Easy: tail_s 0) after a break one demon at a time (tail_chance) sits tail_m behind for up to
##            tail_s, closing in as the time runs, spitting bolts (BEHIND YOU); a break turn over tail_break_g for
##            tail_break_s, or the time running out (a claw), and it overshoots into BREAK ahead of the jet.
##   FALLING  shot down: tumbles and burns down to the ground, where it bursts.
## A hit flinches it (flinch_s: the wings jolt) and changes nothing of its line: being hit never makes it harder to hit.
## The brain steps on a 60 Hz grid (STEP) whatever the frame rate; the position shown between steps is carried on at
## its velocity (a pass is the same at 30, 60 and 144 Hz).
## T-368 also: a glow and a trail that read at range (build_fx), and `remote` (a mirror of a demon another machine
## simulates: DemonMirror).

enum St { FORM, TELL, RUN, BREAK, TAIL, FALLING }

const STEP: float = 1.0 / 60.0
const MAX_STEPS: int = 8

const MODEL: String = "nachtmahr"

var flight: Node3D = null              # the JetFlight it hunts (target_pos / target_fwd / target_vel / take_damage)
var cfg: Dictionary = {}
var hp: float = 260.0
var max_hp: float = 260.0
var state: int = St.FORM
var vel: Vector3 = Vector3.ZERO
var claws: int = 0                     # claw hits it landed (tests)
var bolts_fired: int = 0
var last_hit_by: int = 0
var hits_taken: int = 0                # rounds that struck it (tests)
var passes: int = 0                    # attack runs begun (tests, the probe)
var tail_time: float = 0.0             # seconds on the tail this stint (tests)
var manual: bool = false               # tests: tick() is called by hand, not by the physics loop
# the pass loop (T-368b)
var slot_side: float = 1.0             # +1: its slot is right of the jet's heading, -1 left
var slot_out: float = 80.0             # metres to that side
var slot_up: float = 0.0               # metres up (+) or down
var _t: float = 0.0                    # seconds in this state
var _claw_cd: float = 0.0
var _bolt_cd: float = 0.0
var _screech_cd: float = 0.0
var _in_slot_t: float = 0.0            # FORM: seconds held inside form_tol_m of the slot
var _run_ref: Vector3 = Vector3.ZERO   # RUN: the jet's velocity when the run began (the run's frame)
var _run_rel: Vector3 = Vector3.ZERO   # RUN: its velocity in that frame (closing_mps toward the jet)
var _run_off: Vector3 = Vector3.ZERO   # RUN: where it aims, off the jet (world metres)
var _run_bolt: bool = false            # RUN: its one bolt is spent
var _break_dir: Vector3 = Vector3.RIGHT   # BREAK: its direction relative to the jet
var _hard_g_t: float = 0.0             # TAIL: seconds of a break turn over tail_break_g
var _slot_prev: Vector3 = Vector3.INF  # the slot (or tail spot) one step ago: its velocity
var _slot_h: Vector3 = Vector3.ZERO    # FORM: the heading its slot is laid on (the jet's, eased: form_heading_rate)
var _leave_t: float = 0.0
var _flinch: float = 0.0               # seconds of flinch left (a hit: the wings jolt, the line is kept)
var _face: Vector3 = Vector3.FORWARD   # where its body points (eased toward where it looks)
var _bank: float = 0.0
var _acc: float = 0.0                  # time past the last 60 Hz step
var _sim_pos: Vector3 = Vector3.ZERO   # its position on the 60 Hz grid
var _shown: Vector3 = Vector3.INF      # the position last shown (moved from outside: the grid starts there)
var _flap: float = 0.0
var _spin: Vector3 = Vector3.ZERO
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _model: Node3D = null
# UPDATE 27 (T-368)
var remote: bool = false               # a mirror of a demon another machine simulates (DemonMirror): no brain, jet_target "remote"
var owner_pid: int = 0                 # the pilot whose machine simulates it (a mirror)
var _tell_amt: float = 0.0             # 0..1 how far the wings are flared (the tell's look)
var _net_pos: Vector3 = Vector3.ZERO   # a mirror: where the owner last said it was, carried on at its velocity
var _net_vel: Vector3 = Vector3.ZERO
var _net_seen: float = 0.0
var _glow: MeshInstance3D = null
var _trail: MultiMeshInstance3D = null
var _trail_pos: PackedVector3Array = PackedVector3Array()   # the last trail_n positions, newest first
var _trail_acc: float = 0.0
var _fx_t: float = 0.0
static var _glow_tex: GradientTexture2D = null
# UPDATE 27b (T-376, the fall): a demon round a pilot under the canopy is flown by the fall's director (FallDemons)
var driver: Object = null              # set: each 60 Hz step calls driver.drive_demon(self, dt) instead of the pass loop
var glow_mult: float = 1.0             # the glow's and the trail's opacity (the fall keeps them dark until a tell)


func setup(f: Node3D, c: Dictionary, round_n: int) -> void:
	flight = f
	cfg = c
	max_hp = float(_lv("health", 260.0)) + float(c.get("health_per_round", 18.0)) * maxi(0, round_n - 1)
	hp = max_hp
	_bolt_cd = randf_range(0.5, 1.5)
	_claw_cd = 0.5
	# its slot ahead of the jet, seeded per demon
	slot_side = 1.0 if randf() < 0.5 else -1.0
	slot_out = randf_range(float(c.get("form_side_min_m", 40.0)), float(c.get("form_side_max_m", 120.0)))
	var up_m: float = float(c.get("form_up_m", 40.0))
	slot_up = randf_range(-up_m, up_m)


func _ready() -> void:
	add_to_group(&"nachtmahr")
	add_to_group(JetTargets.GROUP)   # UPDATE 27 (T-365): the jet's weapons, lock and marks see it (JetTargets)
	_model = WorldArt.instance(MODEL) if WorldArt.has(MODEL) else null
	if _model == null:
		_model = _fallback_model()
	add_child(_model)
	_wing_l = WorldArt.part(_model, "WingL")
	_wing_r = WorldArt.part(_model, "WingR")
	if vel == Vector3.ZERO:
		vel = -global_basis.z * float(cfg.get("speed", 62.0))
	_face = -global_basis.z
	_net_pos = global_position
	_net_vel = vel
	build_fx()
	_silhouette()
	if remote and not GLBus.weapon_fired.is_connected(_on_hand_shot):
		GLBus.weapon_fired.connect(_on_hand_shot)   # (T-376: a partner on the ground shoots it off a falling pilot)


func _exit_tree() -> void:
	if GLBus.weapon_fired.is_connected(_on_hand_shot):
		GLBus.weapon_fired.disconnect(_on_hand_shot)


## UPDATE 27b (T-376): a mirror struck by this machine's own player's hand gun (a partner shooting the demons off a
## falling pilot, from the ground or anywhere): the hit goes to the machine that simulates it (T-365's path,
## JetHub.send_target_hit). FallDemons.shot_hits is the one rule for a shot against a demon.
func _on_hand_shot(pid: int, wid: StringName, _up: bool, origin: Vector3, dir: Vector3) -> void:
	if not remote or not is_alive() or not is_inside_tree() or pid != Net.local_player_id():
		return
	var dmg: float = FallDemons.shot_damage(get_tree(), pid, wid)
	if dmg <= 0.0 or not FallDemons.ray_hits(origin, dir, global_position, FallDemons.hit_radius_for(null), FallDemons.gun_range()):
		return
	var hub: JetHub = JetHub.find(get_tree())
	if hub != null:
		hub.send_target_hit(self, dmg, pid, &"bullet")


## A number of jet.json demons for this flight's assist level (a plain value is every level's).
func _lv(key: String, default: Variant) -> Variant:
	return JetAssist.pick(flight if is_instance_valid(flight) else null, cfg.get(key, null), default)


func is_alive() -> bool:
	return state != St.FALLING and hp > 0.0


## UPDATE 27 (T-365, JetTargets; T-368): what the jet's weapons, lock and marks know of it. `radius` is the hit volume
## (jet.json demons.hit_radius, per level: 6.5 / 5.5 / 4.5 m, up from 2.4); a mirror says "remote" and its hits go to its owner's machine.
func jet_target_info() -> Dictionary:
	var hr: float = float(_lv("hit_radius", 4.5))   # (T-368b: per level, Easy 6.5 / Assisted 5.5 / Direct 4.5)
	return {"pos": global_position, "vel": _net_vel if remote else vel, "radius": hr, "kind": &"demon", "hostile": true,
		"lock": true, "lock_mult": 1.0, "air": true, "label": "", "remote": remote}


## A hit from the jet's cannon (or anything else of a player's). True when it killed. One Irrlicht (kind missile)
## kills an ordinary demon whatever its health (UPDATE 27). T-368b: a hit only flinches it (flinch_s); its line holds.
func take_hit(amount: float, by_player: int, kind: StringName = &"cannon") -> bool:
	if remote or not is_alive():
		return false
	if kind == &"missile":
		amount = maxf(amount, hp)
	hp -= amount
	last_hit_by = by_player
	hits_taken += 1
	if hp <= 0.0:
		_shot_down()
		return true
	_flinch = float(cfg.get("flinch_s", 0.4))
	return false


func _shot_down() -> void:
	state = St.FALLING
	_t = 0.0
	_spin = Vector3(randf_range(-4, 4), randf_range(-6, 6), randf_range(-8, 8))
	AudioDirector.play_3d("screamer_scream", global_position, 4.0, 0.12)
	if flight != null and is_instance_valid(flight) and flight.has_method(&"on_demon_killed"):
		flight.call(&"on_demon_killed", self)


func _physics_process(delta: float) -> void:
	if not manual:
		tick(delta)


## One frame of its brain and body (called by the physics loop; tests call it directly). The brain steps on the
## 60 Hz grid; what is shown is the last step carried on at its velocity for the time since.
func tick(delta: float) -> void:
	if state == St.FALLING:
		_t += delta
		_fall(delta)
		return
	if remote:
		_tell_amt = move_toward(_tell_amt, 1.0 if state == St.TELL else 0.0, delta / 0.15)
		_mirror_step(delta)
		return
	if not _shown.is_equal_approx(global_position):
		_sim_pos = global_position   # (placed from outside: a spawn, a test)
	_acc += delta
	var n_due: int = mini(int(floor((_acc + 0.000001) / STEP)), MAX_STEPS)
	var n: int = 0
	while n < n_due:
		_acc -= STEP
		n += 1
		# (the jet is sampled once a frame: a step that falls earlier in the frame sees it where it was then)
		_step(STEP, maxf(0.0, _acc))
		if state == St.FALLING or is_queued_for_deletion():
			break
	_acc = clampf(_acc, 0.0, STEP)
	if state == St.FALLING:
		return
	global_position = _sim_pos + vel * _acc
	_shown = global_position
	_pose(delta)


## One 60 Hz step of the pass loop; `back`: how long before this frame's sample of the jet the step falls.
func _step(dt: float, back: float = 0.0) -> void:
	_t += dt
	_claw_cd -= dt
	_bolt_cd -= dt
	_screech_cd -= dt
	_flinch = maxf(0.0, _flinch - dt)
	_tell_amt = move_toward(_tell_amt, 1.0 if state == St.TELL else 0.0, dt / 0.15)
	if driver != null:
		driver.call(&"drive_demon", self, dt)   # (T-376: the fall's director flies it; fly() / set_sim() below)
		return
	var speed: float = float(cfg.get("speed", 62.0))
	var top: float = float(cfg.get("boost_speed", 88.0)) * float(cfg.get("reform_speed_mult", 1.0))
	var accel: float = float(cfg.get("form_accel", 45.0))
	var alive_target: bool = flight != null and is_instance_valid(flight) and bool(flight.call(&"is_hunted"))
	if not alive_target:
		# nothing to hunt (landed, taxiing, on the auto-land's approach, bailed): climb away and go
		_leave_t += dt
		var away: Vector3 = Vector3(vel.x, 0.0, vel.z).normalized() if Vector2(vel.x, vel.z).length() > 1.0 else -global_basis.z
		_fly((away + Vector3.UP * 0.6).normalized() * speed, accel, dt, vel)
		if _leave_t > 6.0:
			queue_free()
		return
	_leave_t = 0.0
	var tp: Vector3 = flight.call(&"target_pos")
	var tf: Vector3 = flight.call(&"target_fwd")
	var tv: Vector3 = flight.call(&"target_vel")
	tp -= tv * back
	var h: Vector3 = _flat(tf)
	var r: Vector3 = h.cross(Vector3.UP)   # (the jet's right on the flat)
	var rel: Vector3 = _sim_pos - tp
	var dist: float = rel.length()
	var vdes: Vector3 = vel
	var look: Vector3 = Vector3.ZERO      # where the body points (ZERO: along its path)
	match state:
		St.FORM, St.TELL:
			# the slot hangs off the jet's heading eased over a few seconds, so a pilot who turns for it meets it
			# (laid on the heading itself, it would swing away as fast as the nose comes round)
			var sh: Vector3 = _flat(flight.call(&"target_slot_heading", float(_lv("form_m", 350.0)), float(_lv("form_bounds_margin_m", 0.0)))) if flight.has_method(&"target_slot_heading") else h
			if _slot_h == Vector3.ZERO:
				_slot_h = sh
			elif _slot_h.angle_to(sh) > 0.0001:
				_slot_h = _slot_h.slerp(sh, 1.0 - exp(-float(cfg.get("form_heading_rate", 0.25)) * dt)).normalized()
			# held in its slot it drifts in toward the nose line (form_center_s, down to form_center_keep of its offset)
			var keep: float = float(_lv("form_center_keep", 1.0))
			var cs: float = maxf(0.01, float(cfg.get("form_center_s", 3.0)))
			var shrink: float = lerpf(1.0, keep, clampf(maxf(_in_slot_t, _t - float(cfg.get("form_center_after_s", 3.0))) / cs, 0.0, 1.0))
			var slot: Vector3 = _slot(tp, _slot_h, _slot_h.cross(Vector3.UP), shrink)
			var sv: Vector3 = (slot - _slot_prev) / dt if _slot_prev.is_finite() else tv
			_slot_prev = slot
			var go: Vector3 = slot
			var along: float = rel.dot(h)
			var fm: float = float(_lv("form_m", 350.0))
			if along < fm * 0.5 and state == St.FORM:
				# still overtaking: wide of the jet on its own side, pulling ahead
				var wide: float = maxf(float(cfg.get("reform_wide_m", 70.0)), slot_out)
				_slot_h = h   # (overtaking: on the heading as it is now)
				go = tp + h * minf(along + fm * 0.5, fm) + r * slot_side * wide + Vector3.UP * slot_up
			vdes = (sv + (go - _sim_pos) * float(cfg.get("form_gain", 0.6))).limit_length(top)
			look = (vel - tv) if (vel - tv).length() > float(cfg.get("face_rel_mps", 25.0)) else -rel
			if state == St.FORM:
				if _sim_pos.distance_to(slot) < float(cfg.get("form_tol_m", 40.0)):
					_in_slot_t += dt
				var held: bool = _in_slot_t >= float(_lv("form_hold_s", 2.0))
				var waited: bool = _t >= float(cfg.get("form_max_s", 8.0))
				var cone: float = float(_lv("run_cone_deg", 40.0))
				if waited:
					cone = maxf(cone, float(cfg.get("run_cone_late_deg", 40.0)))   # (waited long: from anywhere well ahead)
				var in_cone: bool = rad_to_deg(tf.angle_to(rel)) < cone   # (the run comes from ahead)
				var free: bool = bool(flight.call(&"target_free")) if flight.has_method(&"target_free") else true
				if (held or waited) and in_cone and free and _my_turn():
					_start_tell()
			elif _t >= float(cfg.get("tell_s", 0.0)):
				_start_run(tp, tv, h, r)
		St.RUN:
			var aimp: Vector3 = tp + _run_off
			var want: Vector3 = (aimp - _sim_pos).normalized()
			var cl: float = float(_lv("closing_mps", 80.0))
			var cur: Vector3 = _run_rel.normalized() if _run_rel.length() > 0.1 else want
			var ang: float = cur.angle_to(want)
			var rate: float = float(cfg.get("turn_rate", 0.42)) * float(cfg.get("run_turn_mult", 0.25)) * dt
			if ang > 0.0001 and (_sim_pos - aimp).dot(cur) < 0.0:   # (not once it has passed)
				cur = cur.slerp(want, minf(1.0, rate / ang)).normalized()
			_run_rel = cur * cl
			vdes = _run_ref + _run_rel
			accel = float(cfg.get("run_accel", 120.0))
			look = _run_rel
			if not _run_bolt and dist < float(cfg.get("run_bolt_m", 220.0)) and float(cfg.get("bolt_damage", 0.0)) > 0.0:
				_run_bolt = true
				_spit(tp, tv)
			if dist < float(cfg.get("claw_m", 5.0)) and _claw_cd <= 0.0:
				_claw(tp)
			if rel.dot(_run_rel) > 0.0 or _t >= float(_lv("run_cap_s", 8.0)):
				begin_break(rel, h, r)   # it passed (or the run ran out)
		St.BREAK:
			vdes = tv + _break_dir * float(cfg.get("break_mps", 50.0))
			if _t >= float(cfg.get("break_s", 1.5)):
				_after_break()
		St.TAIL:
			tail_time += dt
			var lim: float = maxf(0.01, float(_lv("tail_s", 6.0)))
			var behind_m: float = float(cfg.get("tail_m", 26.0)) * (1.0 - clampf(tail_time / lim, 0.0, 1.0))
			var spot: Vector3 = tp - tf * behind_m + Vector3.UP * float(cfg.get("tail_up_m", 3.0)) * behind_m / maxf(1.0, float(cfg.get("tail_m", 26.0)))
			var sv2: Vector3 = (spot - _slot_prev) / dt if _slot_prev.is_finite() else tv
			_slot_prev = spot
			vdes = (sv2 + (spot - _sim_pos) * float(cfg.get("form_gain", 0.6))).limit_length(top)
			look = -rel
			var cone: float = cos(deg_to_rad(float(cfg.get("bolt_cone_deg", 9.0))))
			if _bolt_cd <= 0.0 and dist < float(cfg.get("bolt_range", 90.0)) and _face.dot(-rel / maxf(dist, 0.01)) > cone:
				_spit(tp, tv)
			var g: float = float(flight.call(&"target_g")) if flight.has_method(&"target_g") else 1.0
			_hard_g_t = _hard_g_t + dt if absf(g) > float(cfg.get("tail_break_g", 3.0)) else 0.0
			if dist < float(cfg.get("claw_m", 5.0)) and _claw_cd <= 0.0:
				_claw(tp)
				_overshoot(rel, h, r)
			elif _hard_g_t >= float(cfg.get("tail_break_s", 1.5)) or tail_time >= lim:
				_overshoot(rel, h, r)
	# never into the ground: climb when low
	var floor_y: float = _ground_below_at(_sim_pos)
	if _sim_pos.y < floor_y + float(cfg.get("floor_m", 10.0)):
		vdes.y = maxf(vdes.y, float(cfg.get("floor_climb_mps", 25.0)))
	_fly(vdes, accel, dt, tv if look != Vector3.ZERO else Vector3.ZERO, look)


## Velocity toward `vdes` at no more than `accel` m/s/s, then on along it; the body eases toward `look` (or its path
## relative to `frame_v`, the jet's velocity, or its own path when `frame_v` is zero).
func _fly(vdes: Vector3, accel: float, dt: float, frame_v: Vector3, look: Vector3 = Vector3.ZERO) -> void:
	var v0: Vector3 = vel
	vel = vel.move_toward(vdes, accel * dt)
	_sim_pos += vel * dt
	var want: Vector3 = look
	if want.length() < 0.01:
		want = vel - frame_v
	if want.length() < 0.01:
		want = _face
	want = want.normalized()
	var k: float = 1.0 - exp(-float(cfg.get("face_rate", 5.0)) * dt)
	if _face.angle_to(want) > 0.0001:
		_face = _face.slerp(want, k).normalized()
	# the bank: into its sideways acceleration
	var side_a: float = ((vel - v0) / dt).dot(_face.cross(Vector3.UP).normalized()) if absf(_face.dot(Vector3.UP)) < 0.98 else 0.0
	_bank = lerpf(_bank, clampf(side_a / 9.8 * 0.35, -1.1, 1.1), k)


## UPDATE 27b (T-376): the fall's director's controls. fly(): toward `vdes` at no more than `accel`, the body easing
## toward `look` (ZERO: along its path). set_sim(): put it at `p` moving at `v`, the body facing `face` at once (the latch).
## The position is the 60 Hz grid's (what tick() shows between steps is carried on from it).
func fly(vdes: Vector3, accel: float, dt: float, look: Vector3 = Vector3.ZERO) -> void:
	_fly(vdes, accel, dt, Vector3.ZERO, look)


func set_sim(p: Vector3, v: Vector3, face: Vector3 = Vector3.ZERO) -> void:
	_sim_pos = p
	vel = v
	if face.length() > 0.01:
		_face = face.normalized()


func sim_pos() -> Vector3:
	return _sim_pos


## Its slot ahead of the jet: form_m out along the flat heading, slot_out to its side, slot_up up, never low.
func _slot(tp: Vector3, h: Vector3, r: Vector3, shrink: float = 1.0) -> Vector3:
	var p: Vector3 = tp + h * float(_lv("form_m", 350.0)) + (r * slot_side * slot_out + Vector3.UP * slot_up) * shrink
	var gy: float = _ground_below_at(p) + float(cfg.get("form_floor_m", 40.0))
	p.y = maxf(p.y, gy)
	return p


## Its turn to attack: fewer than `attackers` of this flight's demons are in a TELL or a RUN.
func _my_turn() -> bool:
	if flight == null or not flight.has_method(&"demon_list"):
		return true
	var busy: int = 0
	for v: Variant in flight.call(&"demon_list"):
		if is_instance_valid(v) and v != self and v is Nachtmahr and (v as Nachtmahr).is_alive() and (v as Nachtmahr).state in [St.TELL, St.RUN]:
			busy += 1
	return busy < int(_lv("attackers", 1))


func _tail_free() -> bool:
	if flight == null or not flight.has_method(&"demon_list"):
		return true
	for v: Variant in flight.call(&"demon_list"):
		if is_instance_valid(v) and v != self and v is Nachtmahr and (v as Nachtmahr).is_alive() and (v as Nachtmahr).state == St.TAIL:
			return false
	return true


## The cue before a run: tell_s holding its slot, wings flared, the screech.
func _start_tell() -> void:
	state = St.TELL
	_t = 0.0
	_screech(true)
	if float(cfg.get("tell_s", 0.0)) <= 0.0:
		var tp: Vector3 = flight.call(&"target_pos")
		var h: Vector3 = _flat(flight.call(&"target_fwd"))
		_start_run(tp, flight.call(&"target_vel"), h, h.cross(Vector3.UP))


## The run: the jet's velocity now plus closing_mps at a point run_aim_off_m (x 0..2) off the jet.
func _start_run(tp: Vector3, tv: Vector3, h: Vector3, r: Vector3) -> void:
	state = St.RUN
	_t = 0.0
	passes += 1
	_run_bolt = false
	_run_ref = tv
	var off: float = float(_lv("run_aim_off_m", 6.0)) * randf_range(0.0, 2.0)
	var a: float = randf() * TAU
	_run_off = (r * cos(a) + Vector3.UP * sin(a)) * off
	_run_rel = (tp + _run_off - _sim_pos).normalized() * float(_lv("closing_mps", 80.0))


## Past the jet (or out of time): peel off to the side it is on, climbing or diving, for break_s.
func begin_break(rel: Vector3 = Vector3.ZERO, h: Vector3 = Vector3.FORWARD, r: Vector3 = Vector3.RIGHT) -> void:
	var lat: float = rel.dot(r)
	var side: float = signf(lat) if absf(lat) > 2.0 else (1.0 if randf() < 0.5 else -1.0)
	slot_side = side
	var vs: float = 1.0 if randf() < 0.5 else -1.0
	_break_dir = (r * side + Vector3.UP * vs * float(cfg.get("break_climb", 0.6)) - h * 0.2).normalized()
	state = St.BREAK
	_t = 0.0
	_screech(true)


## From the tail: it overshoots, out to one side and ahead of the jet, then breaks.
func _overshoot(rel: Vector3, h: Vector3, r: Vector3) -> void:
	var lat: float = rel.dot(r)
	var side: float = signf(lat) if absf(lat) > 1.0 else (1.0 if randf() < 0.5 else -1.0)
	slot_side = side
	_break_dir = (r * side + h * 0.6 + Vector3.UP * 0.3).normalized()
	state = St.BREAK
	_t = 0.0
	_hard_g_t = 0.0
	_screech(true)


## After the break: FORM again ahead of the jet, or (Assisted, Direct; one at a time) the tail.
func _after_break() -> void:
	_t = 0.0
	_in_slot_t = 0.0
	_slot_prev = Vector3.INF
	if float(_lv("tail_s", 0.0)) > 0.0 and randf() < float(_lv("tail_chance", 0.0)) and _tail_free():
		state = St.TAIL
		tail_time = 0.0
		_hard_g_t = 0.0
		return
	state = St.FORM


func _claw(_tp: Vector3) -> void:
	_claw_cd = float(cfg.get("claw_cd", 2.2))
	claws += 1
	flight.call(&"take_damage", float(cfg.get("claw_damage", 11.0)), self)
	AudioDirector.play_3d("knife_swing", _sim_pos, 2.0, 0.1)


func _screech(force: bool = false) -> void:
	if _screech_cd <= 0.0 or force:
		_screech_cd = 4.0
		AudioDirector.play_3d("jet_fall_screech", global_position, 0.0, 0.15)   # T-376: "screamer" was an event name, not a sound (silent)


static func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


## The body: along `_face`, banked; the wings beat, flare in a TELL and jolt in a flinch (per frame: looks only).
func _pose(delta: float) -> void:
	if absf(_face.dot(Vector3.UP)) < 0.98:
		var right: Vector3 = _face.cross(Vector3.UP).normalized()
		var up: Vector3 = (Vector3.UP + right * _bank).normalized()
		global_basis = Basis.looking_at(_face, up)
	_flap += delta * (9.0 if state == St.RUN or state == St.TAIL else 6.0)
	var a: float = lerpf(sin(_flap) * 0.55, float(cfg.get("tell_flare", 0.9)), _tell_amt)
	var fs: float = float(cfg.get("flinch_s", 0.4))
	if _flinch > 0.0 and fs > 0.0:
		a += sin(_flinch / fs * PI) * 0.7
	if _wing_l != null:
		_wing_l.rotation.z = -a
	if _wing_r != null:
		_wing_r.rotation.z = a


# ================================================================== UPDATE 27 (T-368): seen and mirrored

## A mirror (remote): where its owner says it is now. The position is carried on at the owner's velocity between
## snapshots and eased to by an exact exponential (frame-rate independent).
func apply_snapshot(pos: Vector3, v: Vector3, st: int, hp_frac: float, now: float) -> void:
	_net_pos = pos
	_net_vel = v
	_net_seen = now
	hp = maxf(1.0, max_hp * hp_frac)
	if state != St.FALLING:
		state = st


## A mirror's step: no brain. Its owner's last word, carried on, and the model turned along its path.
func _mirror_step(delta: float) -> void:
	_net_pos += _net_vel * delta
	var k: float = 1.0 - exp(-float(cfg.get("mirror_rate", 9.0)) * delta)
	var before: Vector3 = global_position
	global_position = before.lerp(_net_pos, k)
	vel = _net_vel
	if _net_vel.length() > 1.0 and absf(_net_vel.normalized().dot(Vector3.UP)) < 0.98:
		var nd: Vector3 = _net_vel.normalized()
		var cur: Vector3 = -global_basis.z
		var ang: float = cur.angle_to(nd)
		if ang > 0.0001:
			nd = cur.slerp(nd, minf(1.0, (1.0 - exp(-8.0 * delta)) * 3.14 / maxf(ang, 0.01))).normalized()
		global_basis = Basis.looking_at(nd, Vector3.UP)
	_flap += delta * 8.0
	var a: float = lerpf(sin(_flap) * 0.55, float(cfg.get("tell_flare", 0.9)), _tell_amt)
	if _wing_l != null:
		_wing_l.rotation.z = -a
	if _wing_r != null:
		_wing_r.rotation.z = a
	if Time.get_ticks_msec() / 1000.0 - _net_seen > float(cfg.get("mirror_ttl_s", 2.5)) and _net_seen > 0.0:
		queue_free()   # (its owner stopped talking: the flight is over)


## JetTargets: this mirror's owner says it was destroyed (JetHub.net_target_killed / net_demon_gone).
func jet_target_killed() -> void:
	if state != St.FALLING:
		hp = 0.0
		_shot_down()


## The glow and the trail (cheap: one unshaded billboard quad, one MultiMesh of a few billboards, no light). Built
## once from jet.json demons.glow_* / trail_*.
func build_fx() -> void:
	if _glow != null:
		return
	if _glow_tex == null:
		var g: Gradient = Gradient.new()
		# T-368b: a warm core and a dark ring round it, so it reads on the bright snow sky (the ring darkens) and at
		# night (the core); mixed alpha, not additive (additive cannot darken)
		g.offsets = PackedFloat32Array([0.0, 0.18, 0.36, 0.52, 0.72, 1.0])
		g.colors = PackedColorArray([Color(1, 0.97, 0.8, 1.0), Color(1.0, 0.62, 0.2, 1.0), Color(0.95, 0.22, 0.05, 0.95),
			Color(0.03, 0.0, 0.0, 0.95), Color(0.015, 0.0, 0.0, 0.6), Color(0.0, 0.0, 0.0, 0.0)])   # (the ring near black: glow_hdr lifts it too)
		var gt: GradientTexture2D = GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_glow_tex = gt
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # (mixed, not additive: additive vanishes on the snow-cloud sky by day)
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.billboard_keep_scale = true   # (a billboard drops its node's scale otherwise: the glow is sized by scale)
	gm.albedo_texture = _glow_tex
	gm.disable_fog = true
	gm.disable_receive_shadows = true
	gm.no_depth_test = false
	quad.material = gm
	_glow = MeshInstance3D.new()
	_glow.name = "Glow"
	_glow.mesh = quad
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_glow.scale = Vector3.ONE * float(cfg.get("glow_m", 3.0))
	add_child(_glow)
	# the trail: trail_n billboards at the last positions, fading and thinning with age
	var n: int = int(cfg.get("trail_n", 10))
	if n <= 0:
		return
	var tm: StandardMaterial3D = gm.duplicate() as StandardMaterial3D
	tm.billboard_keep_scale = true
	tm.vertex_color_use_as_albedo = true
	var tq: QuadMesh = QuadMesh.new()
	tq.size = Vector2.ONE
	tq.material = tm
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tq
	mm.instance_count = n
	mm.visible_instance_count = 0
	_trail = MultiMeshInstance3D.new()
	_trail.name = "Trail"
	_trail.multimesh = mm
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_trail.custom_aabb = AABB(Vector3(-4000, -1000, -4000), Vector3(8000, 3000, 8000))
	add_child(_trail)
	_trail.global_transform = Transform3D.IDENTITY


## The glow keeps a size that reads at range (it grows with the distance to the camera, to glow_max_m), pulses in a
## TELL; the trail lays a point every trail_dt seconds (time, not frames).
func _process(delta: float) -> void:
	if _glow == null:
		return
	_fx_t += delta
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var d: float = global_position.distance_to(cam.global_position) if cam != null else 0.0
	var base: float = minf(float(cfg.get("glow_m", 3.0)) + d * float(cfg.get("glow_per_m", 0.011)), float(cfg.get("glow_max_m", 16.0)))
	base = maxf(base, min_glow_m(d, cam.fov if cam != null else 75.0, 720.0, float(_lv("glow_min_px", 12.0))))   # (pixels at 720p: the same share of the screen at any resolution)
	var pulse: float = 1.0 + _tell_amt * (0.55 + 0.35 * sin(_fx_t * 22.0))
	_glow.scale = Vector3.ONE * base * pulse
	if cam != null and d > 0.01:   # T-368b: the glow sits a little toward the camera, in front of the body (the body hid its core)
		_glow.global_position = global_position + (cam.global_position - global_position) / d * minf(float(cfg.get("glow_front_m", 3.0)), d * 0.5)
	var live: float = 0.0 if state == St.FALLING and _t > 6.0 else 1.0
	var hdr: float = float(cfg.get("glow_hdr", 1.0))   # T-368b: over 1 (HDR) so the core stays warm under the day's low exposure
	(_glow.mesh as QuadMesh).material.set("albedo_color", Color(hdr, hdr * (0.5 + 0.35 * _tell_amt), hdr * (0.3 + 0.3 * _tell_amt), live * glow_mult))
	if _trail == null:
		return
	var tdt: float = float(cfg.get("trail_dt", 0.07))
	_trail_acc += delta
	if _trail_pos.is_empty():
		_trail_pos.append(global_position)
	while _trail_acc >= tdt:
		_trail_acc -= tdt
		_trail_pos.insert(0, global_position)
		if _trail_pos.size() > int(cfg.get("trail_n", 10)):
			_trail_pos.resize(int(cfg.get("trail_n", 10)))
	var mm: MultiMesh = _trail.multimesh
	var n: int = _trail_pos.size()
	mm.visible_instance_count = n
	var w: float = float(cfg.get("trail_width_m", 1.4)) + d * 0.004
	for i: int in n:
		var fr: float = 1.0 - float(i) / float(maxi(1, n))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * w * (0.35 + 0.65 * fr)), _trail_pos[i]))
		mm.set_instance_color(i, Color(1.0, 0.32 + 0.2 * fr, 0.08, 0.55 * fr * fr * glow_mult))


## T-368b: the glow's size in metres that keeps it `px` pixels across at `d` m on a screen `vh` pixels high seen
## through a vertical field of view of `fov_deg`.
static func min_glow_m(d: float, fov_deg: float, vh: float, px: float) -> float:
	return 2.0 * d * tan(deg_to_rad(fov_deg) * 0.5) * px / maxf(1.0, vh)


## T-368b: the body reads as a dark shape against the bright sky: its materials (shared copies, made once) ignore the
## fog, which washed it to white at 100 to 300 m, and carry a faint ember emission (silhouette_emit) so it is not
## a hole at night.
static var _sil_cache: Dictionary = {}


func _silhouette() -> void:
	if _model == null or not bool(cfg.get("silhouette", true)):
		return
	var ec: Array = cfg.get("silhouette_emit", [0.25, 0.05, 0.02])
	var e: Color = Color(float(ec[0]), float(ec[1]), float(ec[2]))
	for n: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		if m.mesh == null:
			continue
		for i: int in m.mesh.get_surface_count():
			var src: Material = m.get_active_material(i)
			if not (src is BaseMaterial3D):
				continue
			var key: int = src.get_instance_id()
			if not _sil_cache.has(key):
				var c: BaseMaterial3D = (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				c.disable_fog = true
				c.emission_enabled = true
				c.emission = e
				c.emission_energy_multiplier = float(cfg.get("silhouette_emit_energy", 1.0))
				_sil_cache[key] = c
			m.set_surface_override_material(i, _sil_cache[key])


## A bolt of hellfire at where the jet will be (laid in its own frame: it leaves at bolt_speed on top of its velocity).
func _spit(tp: Vector3, tv: Vector3) -> void:
	_bolt_cd = float(cfg.get("bolt_cd", 1.6))
	bolts_fired += 1
	var b: DemonBolt = DemonBolt.new()
	b.flight = flight
	b.damage = float(cfg.get("bolt_damage", 5.0))
	var from: Vector3 = _sim_pos + _face * 1.2 + Vector3.UP * 0.2
	var sp: float = maxf(1.0, float(cfg.get("bolt_speed", 70.0)))
	var rp: Vector3 = tp - from
	var rv: Vector3 = tv - vel
	var t_hit: float = rp.length() / sp
	for _i: int in 4:
		t_hit = (rp + rv * t_hit).length() / sp
	b.vel = vel + (rp + rv * t_hit).normalized() * sp
	get_parent().add_child(b)
	b.global_position = from
	AudioDirector.play_3d("perk_overclock_arc", from, -2.0, 0.15)


func _fall(delta: float) -> void:
	vel += Vector3.DOWN * float(cfg.get("fall_g", 14.0)) * delta
	global_position += vel * delta
	rotate_x(_spin.x * delta)
	rotate_y(_spin.y * delta)
	rotate_z(_spin.z * delta)
	if global_position.y <= _ground_below() + 0.5 or _t > 12.0:
		Effects.explosion(global_position, 3.0, "small")
		Effects.blood(global_position, Vector3.UP)
		queue_free()


func _ground_below() -> float:
	return _ground_below_at(global_position)


func _ground_below_at(p: Vector3) -> float:
	if not is_inside_tree():
		return -1000.0
	if flight != null and is_instance_valid(flight) and flight.has_method(&"ground_at"):
		return float(flight.call(&"ground_at", p))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 300.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else -1000.0
	return maxf(y, JetHub.terrain_height(get_tree(), p.x, p.z))


static func _fallback_model() -> Node3D:
	var n: Node3D = Node3D.new()
	var m: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.8
	m.mesh = cm
	m.rotation_degrees = Vector3(90, 0, 0)
	n.add_child(m)
	return n


## A demon's bolt: a burning mote that flies straight and burns the airframe it meets.
class DemonBolt extends Node3D:
	var flight: Node3D = null
	var vel: Vector3 = Vector3.ZERO
	var damage: float = 5.0
	var life: float = 3.0

	func _ready() -> void:
		var m: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		m.mesh = sm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.35, 0.08)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.3, 0.05)
		mat.emission_energy_multiplier = 4.0
		m.material_override = mat
		add_child(m)

	func _physics_process(delta: float) -> void:
		step(delta)

	func step(delta: float) -> void:
		life -= delta
		global_position += vel * delta
		if flight != null and is_instance_valid(flight) and bool(flight.call(&"is_hunted")):
			var tp: Vector3 = flight.call(&"target_pos")
			if global_position.distance_to(tp) < 3.2:
				flight.call(&"take_damage", damage, self)
				queue_free()
				return
		if life <= 0.0:
			queue_free()
