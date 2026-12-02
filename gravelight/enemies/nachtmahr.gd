class_name Nachtmahr
extends Node3D
## T-295: the flying demon that hunts the Ho 229 (the owner: "THEY WILL ALSO BE ATTACKED BY FLYING DEMONS AND THEY WILL
## GET INTO DOG FIGHTS"). Spawned in waves by JetFlight while its pilot is airborne, simulated on the pilot's machine
## (the cannon that kills it and the airframe it claws are both there). Numbers: data/gravelight/jet.json "demons".
## Model: assets/ours/world/nachtmahr (tools_src/blender/world/nachtmahr.py): Body, WingL, WingR, Eyes; the wings flap.
##
## The dogfight, as a small state machine:
##   PURSUE   flies for a point on the jet's tail (tail_m behind and a little above), boosted while far; inside 170 m
##            some (joust_chance) come at the jet head-on instead (JOUST): a short window in the gun's sight.
##   JOUST    straight at the jet's nose, spitting bolts; a claw if it gets there, else it passes and breaks.
##   ATTACK   on the tail and close: leads the jet, spits bolts when the jet is inside its cone and range, and dives in
##            for a claw pass when within claw_m; a pass (or a claw) sends it to BREAK.
##   BREAK    peels off to one side and climbs for break_s, then pursues again.
##   EVADE    hit by the cannon: jinks sideways for evade_s (a demon under fire is harder to keep in the sight).
##   FALLING  shot down: tumbles and burns down to the ground, where it bursts.
##   TELL     (UPDATE 27, T-368) before every break and every head-on turn-in it holds its heading for tell_s with its
##            wings flared, a screech and a glow pulse: the pilot's cue. An ATTACK or JOUST pass begins with a straight
##            run of run_s (its turn rate cut to run_turn_mult): the window in which it is easy to shoot.
## T-368 also: a glow and a trail that read at 800 m (build_fx), and `remote` (a mirror of a demon another machine
## simulates: DemonMirror).

enum St { PURSUE, ATTACK, BREAK, EVADE, FALLING, JOUST, TELL }

const MODEL: String = "nachtmahr"

var flight: Node3D = null              # the JetFlight it hunts (target_pos / target_fwd / target_vel / take_damage)
var cfg: Dictionary = {}
var hp: float = 260.0
var max_hp: float = 260.0
var state: int = St.PURSUE
var vel: Vector3 = Vector3.ZERO
var claws: int = 0                     # claw hits it landed (tests)
var bolts_fired: int = 0
var last_hit_by: int = 0
var _t: float = 0.0
var _claw_cd: float = 0.0
var _bolt_cd: float = 0.0
var _side: Vector3 = Vector3.RIGHT
var _flap: float = 0.0
var _spin: Vector3 = Vector3.ZERO
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _model: Node3D = null
var _screech_cd: float = 0.0
var manual: bool = false               # tests: tick() is called by hand, not by the physics loop
var _joust_in: bool = false            # JOUST: false while it runs out ahead of the jet, true once it has turned in
# UPDATE 27 (T-368)
var remote: bool = false               # a mirror of a demon another machine simulates (DemonMirror): no brain, jet_target "remote"
var owner_pid: int = 0                 # the pilot whose machine simulates it (a mirror)
var _run_left: float = 0.0             # seconds of straight attack run still to fly (turn rate cut)
var _tell_to: int = St.BREAK           # the state a TELL ends in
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


func setup(f: Node3D, c: Dictionary, round_n: int) -> void:
	flight = f
	cfg = c
	max_hp = float(c.get("health", 260.0)) + float(c.get("health_per_round", 18.0)) * maxi(0, round_n - 1)
	hp = max_hp
	_bolt_cd = randf_range(0.5, 1.5)
	_claw_cd = 0.5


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
	_net_pos = global_position
	_net_vel = vel
	build_fx()


func is_alive() -> bool:
	return state != St.FALLING and hp > 0.0


## UPDATE 27 (T-365, JetTargets; T-368): what the jet's weapons, lock and marks know of it. `radius` is the hit volume
## (jet.json demons.hit_radius: 4.5 m, up from 2.4); a mirror says "remote" and its hits go to its owner's machine.
func jet_target_info() -> Dictionary:
	var hr: float = float(cfg.get("hit_radius", (GLData.table("jet").get("demons", {}) as Dictionary).get("hit_radius", 4.5)))
	return {"pos": global_position, "vel": _net_vel if remote else vel, "radius": hr, "kind": &"demon", "hostile": true,
		"lock": true, "lock_mult": 1.0, "air": true, "label": "", "remote": remote}


## A hit from the jet's cannon (or anything else of a player's). True when it killed. One Irrlicht (kind missile)
## kills an ordinary demon whatever its health (UPDATE 27).
func take_hit(amount: float, by_player: int, kind: StringName = &"cannon") -> bool:
	if remote or not is_alive():
		return false
	if kind == &"missile":
		amount = maxf(amount, hp)
	hp -= amount
	last_hit_by = by_player
	if hp <= 0.0:
		_shot_down()
		return true
	if state != St.EVADE:
		state = St.EVADE
		_t = 0.0
		_side = (global_basis.x * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * randf_range(-0.4, 0.6)).normalized()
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


## One step of its brain and body (called by the physics loop; tests call it directly).
func tick(delta: float) -> void:
	_t += delta
	_claw_cd -= delta
	_bolt_cd -= delta
	_screech_cd -= delta
	_run_left = maxf(0.0, _run_left - delta)
	_tell_amt = move_toward(_tell_amt, 1.0 if state == St.TELL else 0.0, delta / 0.15)
	if state == St.FALLING:
		_fall(delta)
		return
	if remote:
		_mirror_step(delta)
		return
	var alive_target: bool = flight != null and is_instance_valid(flight) and bool(flight.call(&"is_hunted"))
	if not alive_target:
		# nothing to hunt: climb away and go
		_steer((-global_basis.z + Vector3.UP * 0.6).normalized(), float(cfg.get("speed", 62.0)), delta)
		if _t > 6.0:
			queue_free()
		return
	var tp: Vector3 = flight.call(&"target_pos")
	var tf: Vector3 = flight.call(&"target_fwd")
	var tv: Vector3 = flight.call(&"target_vel")
	var to_t: Vector3 = tp - global_position
	var dist: float = to_t.length()
	var speed: float = float(cfg.get("speed", 62.0))
	var boost: float = float(cfg.get("boost_speed", 88.0))
	var want: Vector3 = to_t / maxf(dist, 0.01)
	match state:
		St.PURSUE:
			var tail: Vector3 = tp - tf * float(cfg.get("tail_m", 26.0)) + Vector3.UP * 3.0
			want = (tail - global_position).normalized()
			if dist > 80.0:
				speed = boost
			else:
				speed = maxf(speed, tv.length() * 1.05)
			var behind: bool = tf.dot(-to_t / maxf(dist, 0.01)) < -0.25   # (the demon is aft of the jet's wing)
			if dist < 170.0 and not behind and _t > 1.0 and randf() < float(cfg.get("joust_chance", 0.4)) * 0.02:
				state = St.JOUST
				_t = 0.0
				_joust_in = tf.dot(-to_t) > 0.0   # already ahead of it: straight in
				if _joust_in:
					_run_left = float(cfg.get("run_s", 0.0))
				_screech()
			elif dist < float(cfg.get("tail_m", 26.0)) * 1.8 and behind:
				state = St.ATTACK
				_t = 0.0
				_run_left = float(cfg.get("run_s", 0.0))
				_screech()
		St.ATTACK:
			var lead: Vector3 = tp + tv * clampf(dist / maxf(1.0, boost), 0.0, 1.2)
			want = (lead - global_position).normalized()
			speed = boost
			var cone: float = cos(deg_to_rad(float(cfg.get("bolt_cone_deg", 9.0))))
			if _bolt_cd <= 0.0 and dist < float(cfg.get("bolt_range", 90.0)) and (-global_basis.z).dot(to_t / maxf(dist, 0.01)) > cone:
				_spit(tp, tv)
			if dist < float(cfg.get("claw_m", 5.0)) and _claw_cd <= 0.0:
				_claw_cd = float(cfg.get("claw_cd", 2.2))
				claws += 1
				flight.call(&"take_damage", float(cfg.get("claw_damage", 11.0)), self)
				AudioDirector.play_3d("knife_swing", global_position, 2.0, 0.1)
				_begin_break()
			elif _t > 7.0 or (dist < 12.0 and (-global_basis.z).dot(to_t) < 0.0):
				_begin_break()   # overshot it, or the pass took too long
		St.JOUST:
			if not _joust_in:
				# run out ahead of the jet and off to one side, fast, then turn in for a head-on pass
				want = (tp + tf * 170.0 + _side * 30.0 + Vector3.UP * 6.0 - global_position).normalized()
				speed = boost * float(cfg.get("extend_mult", 1.2))
				if tf.dot(-to_t) > 0.0 and dist > 120.0:
					_joust_in = true
					_start_tell(St.JOUST)   # it turns in head-on: the tell, then the straight run
					_screech(true)
				elif _t > 12.0:
					state = St.PURSUE
					_t = 0.0
				_steer(want, speed, delta)
				return
			want = (tp + tf * clampf(dist * 0.3, 0.0, 40.0) - global_position).normalized()
			speed = boost
			var jcone: float = cos(deg_to_rad(float(cfg.get("bolt_cone_deg", 9.0)) * 1.5))
			if _bolt_cd <= 0.0 and dist < float(cfg.get("bolt_range", 90.0)) * 1.5 and (-global_basis.z).dot(to_t / maxf(dist, 0.01)) > jcone:
				_spit(tp, tv)
			if dist < float(cfg.get("claw_m", 5.0)) and _claw_cd <= 0.0:
				_claw_cd = float(cfg.get("claw_cd", 2.2))
				claws += 1
				flight.call(&"take_damage", float(cfg.get("claw_damage", 11.0)), self)
				_begin_break()
			elif _t > 8.0 or (dist < 25.0 and (-global_basis.z).dot(to_t) < 0.0):
				_begin_break()   # it passed
		St.BREAK:
			want = (_side + Vector3.UP * 0.35 - global_basis.z * 0.4).normalized()
			if _t > float(cfg.get("break_s", 2.4)):
				# after a pass: come round for another on the tail, or run out ahead for a head-on (joust_chance)
				state = St.JOUST if randf() < float(cfg.get("joust_chance", 0.4)) else St.PURSUE
				_joust_in = false
				_t = 0.0
		St.EVADE:
			# T-368: the jink is half what it was (jink_side, evade_s): a demon under fire stays in the sight
			want = (_side * float(cfg.get("jink_side", 1.0)) - global_basis.z * 0.5).normalized()
			speed = boost
			if _t > float(cfg.get("evade_s", 1.4)):
				state = St.PURSUE
				_t = 0.0
		St.TELL:
			# holds its heading and speed, wings flared, until tell_s is up (JOUST's turn-in carries its run on)
			want = vel.normalized() if vel.length() > 0.1 else -global_basis.z
			speed = vel.length()
			if _t >= float(cfg.get("tell_s", 0.0)):
				state = _tell_to
				_t = 0.0
				if _tell_to == St.JOUST:
					_run_left = float(cfg.get("run_s", 0.0))
	# never into the ground: climb when low
	var floor_y: float = _ground_below()
	if global_position.y < floor_y + 10.0:
		want = (want + Vector3.UP * 1.5).normalized()
	_steer(want, speed, delta, float(cfg.get("run_turn_mult", 1.0)) if _run_left > 0.0 and state != St.EVADE else 1.0)


func _begin_break() -> void:
	_side = (global_basis.x * (1.0 if randf() < 0.5 else -1.0)).normalized()
	_start_tell(St.BREAK)
	_screech(true)


## T-368: the cue before a break or a turn-in: for tell_s it holds its heading, wings flared, the glow pulsing.
## (Without tell_s in the data it goes straight to `to`.)
func _start_tell(to: int) -> void:
	_t = 0.0
	_tell_to = to
	_run_left = 0.0
	state = St.TELL if float(cfg.get("tell_s", 0.0)) > 0.0 else to


func _screech(force: bool = false) -> void:
	if _screech_cd <= 0.0 or force:
		_screech_cd = 4.0
		AudioDirector.play_3d("screamer", global_position, 0.0, 0.15)


## Turns toward `want` at turn_rate (rad/s) and flies at `speed`, banking into the turn; the wings beat.
## `turn_mult` scales the turn rate (the straight attack run).
func _steer(want: Vector3, speed: float, delta: float, turn_mult: float = 1.0) -> void:
	var cur: Vector3 = vel.normalized() if vel.length() > 0.1 else -global_basis.z
	var ang: float = cur.angle_to(want)
	var rate: float = float(cfg.get("turn_rate", 2.2)) * delta * turn_mult
	var nd: Vector3 = cur
	if ang > 0.0001:
		nd = cur.slerp(want, minf(1.0, rate / ang)).normalized()
	var s: float = move_toward(vel.length(), speed, 30.0 * delta)
	vel = nd * s
	global_position += vel * delta
	var turn: float = cur.cross(nd).y / maxf(delta, 0.0001)
	var up: Vector3 = (Vector3.UP + global_basis.x * clampf(turn * 0.8, -1.2, 1.2)).normalized()
	if absf(nd.dot(Vector3.UP)) < 0.98:
		global_basis = Basis.looking_at(nd, up)
	_flap += delta * (9.0 if speed > float(cfg.get("speed", 62.0)) + 1.0 else 6.0)
	var a: float = lerpf(sin(_flap) * 0.55, float(cfg.get("tell_flare", 0.9)), _tell_amt)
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
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 0.95, 0.75, 1.0), Color(1.0, 0.45, 0.12, 0.85), Color(0.9, 0.12, 0.04, 0.3), Color(0.8, 0.05, 0.0, 0.0)])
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
	var pulse: float = 1.0 + _tell_amt * (0.55 + 0.35 * sin(_fx_t * 22.0))
	_glow.scale = Vector3.ONE * base * pulse
	var live: float = 0.0 if state == St.FALLING and _t > 6.0 else 1.0
	(_glow.mesh as QuadMesh).material.set("albedo_color", Color(1.0, 0.5 + 0.35 * _tell_amt, 0.3 + 0.3 * _tell_amt, live))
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
		mm.set_instance_color(i, Color(1.0, 0.32 + 0.2 * fr, 0.08, 0.55 * fr * fr))


## A bolt of hellfire at where the jet will be.
func _spit(tp: Vector3, tv: Vector3) -> void:
	_bolt_cd = float(cfg.get("bolt_cd", 1.6))
	bolts_fired += 1
	var b: DemonBolt = DemonBolt.new()
	b.flight = flight
	b.damage = float(cfg.get("bolt_damage", 5.0))
	var from: Vector3 = global_position - global_basis.z * 1.2 + Vector3.UP * 0.2
	var sp: float = float(cfg.get("bolt_speed", 70.0))
	var t_hit: float = from.distance_to(tp) / maxf(1.0, sp + 10.0)
	b.vel = ((tp + tv * t_hit) - from).normalized() * sp + vel * 0.5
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
	if not is_inside_tree():
		return -1000.0
	if flight != null and is_instance_valid(flight) and flight.has_method(&"ground_at"):
		return float(flight.call(&"ground_at", global_position))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.0, global_position + Vector3.DOWN * 300.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else -1000.0
	return maxf(y, JetHub.terrain_height(get_tree(), global_position.x, global_position.z))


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
