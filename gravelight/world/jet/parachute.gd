class_name Parachute
extends Node3D
## T-295: the pilot's way down after a bail out (or when a shot-up Ho 229 throws them): a short free fall, then a
## canopy that sinks at `sink` m/s and drifts where the move keys / stick push it; on the ground the carry ends.
## Numbers: data/gravelight/jet.json "parachute". The body is carried (Player.begin_carry), like a zip line's rider.
##
## UPDATE 27b (T-376, the fall): a jet's bail gives the canopy a FallDemons director (JetBailoutMod.on_bail), which
## steps it (sim_step, on the 60 Hz grid with everything else of the fall) and sets it up from jet_bailout.json:
## the sink that gives the fall its length from the height at ejection (sink_for), a late opening under min_open_alt,
## the canopy's health (tear: a panel opens, it sinks faster, the landing hurts more), the swing (a pendulum on the
## grid: the open's jolt, a claw's blow, the torn canopy's sway; the view rolls with it), the flare before the ground
## and the landing's sink handed to the director (on_landed). The airship's hatch drops (TotenvogelGondola) keep the
## plain canopy: no director, jet.json's numbers.
## For scripts (the contract): `input_override` (steering, a Vector2), `aim_override` (a world direction to look
## along, turned to at canopy.aim_turn_dps; null: the player's own look), `fire_override` (hold the trigger) and
## `melee_override` (a press each time it goes true: the latch's knife). On a bot-driven body (a test, a smoke, bot
## mode) the canopy works the weapon in hand itself while fire_override or aim_override is set.

const STEP: float = 1.0 / 60.0
const MAX_STEPS: int = 8

var player: Player = null
var cfg: Dictionary = {}
var vel: Vector3 = Vector3.ZERO
var landed: bool = false
var input_override: Variant = null      # tests / smokes: a Vector2 of steering instead of the keys
var home: Vector3 = Vector3.INF         # where to set the body down if it comes down where it may not stand
# UPDATE 27b (T-376)
var aim_override: Variant = null        # a world direction to look along (Vector3), or null
var fire_override: bool = false         # hold the trigger of the weapon in hand
var melee_override: bool = false        # the melee key (a press each time it goes true)
var fall: Node = null                   # the FallDemons director of a jet's bail (null: the plain canopy)
var manual_by_fall: bool = false        # the director steps this canopy (sim_step); its own physics tick does nothing
var manual: bool = false                # tests: step() is called by hand
var canopy: float = 1.0                 # the canopy's health, 0..1 (1 whole)
var low_open: bool = false              # bailed under min_open_alt: it opens late
var sink_base: float = 4.5              # m/s under a whole canopy (the plain canopy: jet.json's sink)
var open_s: float = 1.2
var land_sink: float = 0.0              # m/s down at the touchdown (the landing's harm)
var torn: Array = []                    # the panels a demon tore open
var _t: float = 0.0
var _acc: float = 0.0
var _canopy: Node3D = null
var _gores: Array[MeshInstance3D] = []
var _rags: Array[MeshInstance3D] = []
var _cc: Dictionary = {}                # jet_bailout.json canopy (the fall's numbers; defaults for the plain canopy)
var _ground_est: float = -INF           # the ground under the canopy, probed every ground_probe_s
var _probe_t: float = 0.0
var _swing: Vector2 = Vector2.ZERO      # the pendulum: (roll, pitch) radians
var _swing_v: Vector2 = Vector2.ZERO
var _view: Vector2 = Vector2.ZERO       # the view's own jolt (roll, pitch), a stiffer spring
var _view_v: Vector2 = Vector2.ZERO
var _was_open: bool = false
var _melee_prev: bool = false


static func drop(p: Player, at: Vector3, v: Vector3) -> Parachute:
	var c: Parachute = Parachute.new()
	c.player = p
	c.cfg = (GLData.table("jet") as Dictionary).get("parachute", {})
	c.vel = v * 0.35
	c.sink_base = float(c.cfg.get("sink", 4.5))
	c.open_s = float(c.cfg.get("open_s", 1.2))
	var host: Node = p.get_parent() if p.get_parent() != null else p.get_tree().current_scene
	host.add_child(c)
	c.global_position = at
	p.global_position = at
	p.begin_carry(c)
	return c


## BoundsGuard's question (group play_space): a body under the canopy is coming down on purpose.
func play_space_has(p: Player) -> bool:
	return p != null and p == player and p.carry == self


func _ready() -> void:
	add_to_group(&"play_space")
	_cc = (GLData.table("jet_bailout") as Dictionary).get("canopy", {})
	_build_canopy()


## T-376: the fall's numbers, from the height at ejection `h0` (the director calls it once).
func setup_fall(h0: float, t: Dictionary) -> void:
	_cc = t.get("canopy", {})
	var ej: Dictionary = t.get("eject", {})
	sink_base = sink_for(h0, t.get("length", {}))
	low_open = h0 < float(ej.get("min_open_alt", 60.0))
	open_s = float(ej.get("late_open_s", 3.2)) if low_open else float(_cc.get("free_fall_s", 1.6))


## T-376: the canopy's sink that makes a fall from `h` m last len_min_s .. len_max_s (jet_bailout.json length),
## inside sink_min .. sink_max.
static func sink_for(h: float, lc: Dictionary) -> float:
	var lo: float = float(lc.get("h_lo_m", 250.0))
	var hi: float = float(lc.get("h_hi_m", 1200.0))
	var k: float = clampf((h - lo) / maxf(1.0, hi - lo), 0.0, 1.0)
	var length: float = lerpf(float(lc.get("len_min_s", 45.0)), float(lc.get("len_max_s", 90.0)), k)
	return clampf(h / maxf(1.0, length), float(lc.get("sink_min", 4.5)), float(lc.get("sink_max", 12.0)))


func is_open() -> bool:
	return _t >= open_s


## m/s the canopy sinks now: faster with every tear; in the last flare_agl_m the pilot flares (a whole canopy comes
## down at flare_sink, a torn one keeps more of its sink).
func sink_now(agl_m: float = INF) -> float:
	var s: float = sink_base * (1.0 + float(_cc.get("tear_sink_mult", 0.8)) * (1.0 - canopy)) if fall != null else sink_base
	if fall != null and agl_m <= float(_cc.get("flare_agl_m", 12.0)):
		s = lerpf(minf(s, float(_cc.get("flare_sink", 3.0))), s, clampf((1.0 - canopy) * 2.0, 0.0, 1.0))
	return s


func canopy_h() -> float:
	return float(_cc.get("height_m", 6.0))


## Metres over the ground (the last probe).
func agl() -> float:
	if _ground_est == -INF:
		_probe_ground()
	return global_position.y - (_ground_est if _ground_est > -INF else global_position.y - 1000.0)


func ground_y() -> float:
	if _ground_est == -INF:
		_probe_ground()
	return _ground_est if _ground_est > -INF else global_position.y - 1000.0


func _probe_ground() -> void:
	if not is_inside_tree():
		return
	var at: Vector3 = global_position
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 3000.0, 1)
	if player != null and is_instance_valid(player):
		q.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
	_ground_est = maxf(y, JetHub.terrain_height(get_tree(), at.x, at.z))


func _physics_process(delta: float) -> void:
	if not manual and not manual_by_fall:
		step(delta)


## The plain canopy's tick: `delta` seconds on the 60 Hz grid.
func step(delta: float) -> void:
	_acc += delta
	var n: int = mini(int(floor((_acc + 0.000001) / STEP)), MAX_STEPS)
	for i: int in n:
		_acc -= STEP
		sim_step(STEP)
		if landed or is_queued_for_deletion():
			return
	_acc = clampf(_acc, 0.0, STEP)


## One 60 Hz step of the way down.
func sim_step(delta: float) -> void:
	if landed:
		return
	if player == null or not is_instance_valid(player) or player.carry != self:
		queue_free()
		return
	_t += delta
	var open: bool = is_open()
	_canopy.visible = open
	if open and not _was_open:
		_was_open = true
		_view_v.y -= deg_to_rad(float(_cc.get("open_jolt_deg", 10.0))) * 8.0   # (the jolt: the view snaps down)
		_swing_v.y += 0.6
	_probe_t -= delta
	if _probe_t <= 0.0 or _ground_est == -INF:
		_probe_t = float(_cc.get("ground_probe_s", 0.5))
		_probe_ground()
	var steer: Vector2 = Vector2.ZERO
	if input_override is Vector2:
		steer = input_override
	elif player.is_local and not GameState.input_blocked and not player.bot_driven:
		steer = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.2)
	var agl_m: float = global_position.y - _ground_est if _ground_est > -INF else INF
	if open:
		var basis_y: Basis = Basis(Vector3.UP, player.rotation.y)
		var wish: Vector3 = basis_y * Vector3(steer.x, 0.0, steer.y) * float(cfg.get("steer", _cc.get("steer", 4.0)))
		var sr: float = float(_cc.get("steer_rate", 6.0))
		vel.x = move_toward(vel.x, wish.x, sr * delta)
		vel.z = move_toward(vel.z, wish.z, sr * delta)
		vel.y = move_toward(vel.y, -sink_now(agl_m), float(_cc.get("sink_rate", 20.0)) * delta)
	else:
		vel.y -= 9.8 * delta
		vel.y = maxf(vel.y, -float(cfg.get("free_fall_drop", 8.0)) * 3.0)
	_swing_step(delta)
	_defend(delta)
	var from: Vector3 = global_position
	var to: Vector3 = from + vel * delta
	var hit: Dictionary = {}
	# the exact ray only near the ground (the probe knows where it is): one long ray every ground_probe_s otherwise
	if _ground_est == -INF or agl_m <= float(_cc.get("ground_near_m", 30.0)) or fall == null:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, to + Vector3.DOWN * 0.1, 1)
		q.exclude = [player.get_rid()]
		hit = get_world_3d().direct_space_state.intersect_ray(q)
	var th: float = JetHub.terrain_height(get_tree(), to.x, to.z)
	if hit.is_empty() and to.y <= th:
		hit = {"position": Vector3(to.x, th, to.z)}
	if hit.is_empty() and _ground_est > -INF and to.y <= _ground_est and fall != null:
		hit = {"position": Vector3(to.x, _ground_est, to.z)}
	if not hit.is_empty():
		land_sink = maxf(0.0, -vel.y)
		global_position = hit["position"]
		player.global_position = JetFlight.landing_spot(self, global_position, home if home.is_finite() else global_position)
		if fall != null and is_instance_valid(fall):
			fall.call(&"on_landed", land_sink)
		_land()
		return
	global_position = to
	player.global_position = global_position
	player.velocity = vel


## The pendulum (the canopy's swing and the view's roll with it) and the view's own jolt, stepped on the grid.
func _swing_step(dt: float) -> void:
	var w: float = TAU * float(_cc.get("swing_hz", 0.32))
	var amp: float = deg_to_rad(lerpf(float(_cc.get("swing_deg", 3.0)), float(_cc.get("swing_torn_deg", 9.0)), 1.0 - canopy))
	var drive: Vector2 = Vector2(sin(_t * w), sin(_t * w * 0.71 + 1.3) * 0.5) * amp if is_open() else Vector2.ZERO
	_swing_v += (-(w * w) * (_swing - drive) - 2.0 * 0.18 * w * _swing_v) * dt
	_swing += _swing_v * dt
	var vw: float = TAU * 1.8
	_view_v += (-(vw * vw) * _view - 2.0 * 0.45 * vw * _view_v) * dt
	_view += _view_v * dt
	if _canopy != null:
		_canopy.rotation = Vector3(-_swing.y, 0.0, -_swing.x)
	if player != null and is_instance_valid(player) and player.carry == self:
		player.carry_roll = _swing.x * 0.6 + _view.x
		player.carry_pitch = _view.y
		player.carry_head = Vector3(_swing.x * 0.25, 0.0, _swing.y * 0.25)


## A blow on the canopy or the pilot from `dir` (world): the pendulum swings, `k` strong.
func swing_kick(dir: Vector3, k: float) -> void:
	var local: Vector3 = Basis(Vector3.UP, player.rotation.y).inverse() * dir if player != null and is_instance_valid(player) else dir
	_swing_v += Vector2(-local.x, local.z) * 1.4 * k


## The view thrown away from a blow that came from `dir` (world, from the eye toward the attacker).
func throw_view(dir: Vector3) -> void:
	var local: Vector3 = Basis(Vector3.UP, player.rotation.y).inverse() * dir.normalized() if player != null and is_instance_valid(player) else dir
	var a: float = deg_to_rad(float(_cc.get("throw_view_deg", 14.0))) * 9.0
	_view_v += Vector2(local.x * a, -absf(local.z) * a * 0.6 - 0.3 * a)


## A demon tore the canopy: `amount` of its health, one panel open (seeded), the pendulum kicked.
func tear(amount: float, seed_v: int = 0) -> void:
	canopy = clampf(canopy - amount, 0.0, 1.0)
	var free: Array = []
	for i: int in _gores.size():
		if not torn.has(i):
			free.append(i)
	if not free.is_empty():
		var i2: int = int(free[absi(seed_v) % free.size()])
		torn.append(i2)
		_gores[i2].visible = false
		if i2 < _rags.size():
			_rags[i2].visible = true
	_swing_v += Vector2(0.8, 0.4)


## A script defends the pilot (aim_override / fire_override): the view turned along aim_override at aim_turn_dps,
## and on a bot-driven body the weapon in hand worked from here.
func _defend(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if aim_override is Vector3 and (aim_override as Vector3).length() > 0.01:
		var d: Vector3 = (aim_override as Vector3).normalized()
		var yaw_w: float = atan2(-d.x, -d.z)
		var pit_w: float = asin(clampf(d.y, -1.0, 1.0))
		var rate: float = deg_to_rad(float(_cc.get("aim_turn_dps", 720.0))) * dt
		var yaw: float = player.rotation.y + clampf(wrapf(yaw_w - player.rotation.y, -PI, PI), -rate, rate)
		var pit: float = player.look_angles().x
		pit += clampf(pit_w - pit, -rate, rate)
		player.rotation.y = yaw
		player.set_look_pitch(pit)
		if player.bot_driven and player.head != null:
			player.head.rotation.x = player.look_angles().x
	var scripted: bool = fire_override or aim_override != null or melee_override
	if scripted and player.bot_driven and player.weapons != null and not player.downed:
		var melee: bool = melee_override and not _melee_prev
		var intent: Dictionary = {"fire_pressed": fire_override, "fire_held": fire_override, "ads": false, "reload": false,
			"melee": melee, "lethal_held": false, "tactical": false, "alt_fire": false, "swap": false, "slot": -1,
			"sprinting": false, "look_delta": Vector2.ZERO, "action_block": false, "fire_block": not player.carry_fire, "mantle": false}
		player.weapons.tick(dt, intent)
	_melee_prev = melee_override


## The canopy: `panels` gores of a shallow dome (each its own mesh, so a tear opens one), a rag for each that shows
## when it is torn, and the suspension lines down to the harness. Built once.
func _build_canopy() -> void:
	_canopy = Node3D.new()
	_canopy.name = "Canopy"
	var n: int = maxi(4, int(_cc.get("panels", 10)))
	var r: float = float(_cc.get("radius_m", 3.4))
	var h: float = float(_cc.get("height_m", 6.0))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.76, 0.68)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	var mat2: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
	mat2.albedo_color = Color(0.62, 0.6, 0.53)   # (alternate gores darker: the panels read)
	var rag_mat: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
	rag_mat.albedo_color = Color(0.45, 0.42, 0.36)
	var rings: int = 4
	for g: int in n:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a0: float = TAU * float(g) / float(n)
		var a1: float = TAU * float(g + 1) / float(n)
		for k: int in rings:
			var p0: float = float(k) / float(rings)
			var p1: float = float(k + 1) / float(rings)
			var q00: Vector3 = _dome(a0, p0, r)
			var q01: Vector3 = _dome(a1, p0, r)
			var q10: Vector3 = _dome(a0, p1, r)
			var q11: Vector3 = _dome(a1, p1, r)
			for v: Vector3 in [q00, q10, q11, q00, q11, q01]:
				st.set_normal((v - Vector3(0, -r * 0.6, 0)).normalized())
				st.add_vertex(v)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat if g % 2 == 0 else mat2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_canopy.add_child(mi)
		_gores.append(mi)
		# the rag: what is left of the panel, hanging from the crown in strips
		var st2: SurfaceTool = SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		var am: float = (a0 + a1) * 0.5
		for sgn: float in [-0.3, 0.3]:
			var top: Vector3 = _dome(am + sgn * (a1 - a0) * 0.5, 0.25, r)
			var bot: Vector3 = _dome(am + sgn * (a1 - a0) * 0.3, 0.8, r) + Vector3.DOWN * 0.9
			var side: Vector3 = Vector3(cos(am + PI * 0.5), 0.0, sin(am + PI * 0.5)) * 0.25
			for v2: Vector3 in [top - side, bot - side, bot + side, top - side, bot + side, top + side]:
				st2.set_normal(Vector3.UP)
				st2.add_vertex(v2)
		var rag: MeshInstance3D = MeshInstance3D.new()
		rag.mesh = st2.commit()
		rag.material_override = rag_mat
		rag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rag.visible = false
		_canopy.add_child(rag)
		_rags.append(rag)
	# the lines: from the rim to the risers over the pilot's shoulders
	var lt: SurfaceTool = SurfaceTool.new()
	lt.begin(Mesh.PRIMITIVE_LINES)
	var harness: Vector3 = Vector3(0.0, -h + 2.1, 0.0)
	for g2: int in n:
		var rim: Vector3 = _dome(TAU * float(g2) / float(n), 1.0, r)
		lt.add_vertex(rim)
		lt.add_vertex(harness + Vector3(0.18 if cos(TAU * float(g2) / float(n)) > 0.0 else -0.18, 0.0, 0.0))
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.32, 0.3, 0.27)
	var lines: MeshInstance3D = MeshInstance3D.new()
	lines.mesh = lt.commit()
	lines.material_override = lmat
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canopy.add_child(lines)
	_canopy.position = Vector3(0.0, h, 0.0)
	_canopy.visible = false
	add_child(_canopy)


## A point on the canopy's dome: angle `a` round, `p` from the crown (0) to the rim (1).
static func _dome(a: float, p: float, r: float) -> Vector3:
	var rr: float = r * sin(p * PI * 0.42) / sin(PI * 0.42)
	var y: float = r * 0.45 * (cos(p * PI * 0.42) - cos(PI * 0.42)) / (1.0 - cos(PI * 0.42)) - r * 0.1
	return Vector3(cos(a) * rr, y, sin(a) * rr)


func _land() -> void:
	landed = true
	if player != null and is_instance_valid(player) and player.carry == self:
		player.end_carry(self)
		player.land_dip(4.0 if fall == null else maxf(4.0, land_sink))
	queue_free()
