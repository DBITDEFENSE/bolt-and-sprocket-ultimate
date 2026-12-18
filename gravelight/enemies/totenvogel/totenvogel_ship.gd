class_name TotenvogelShip
extends Node3D
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL as a moving node: its path (the arrival from beyond the
## north-east edge, then the racetrack; it sinks for the spine; the fall to the crash point), its parts (children,
## each a jet_target: TotenvogelPart), the phases and their fail-safes, the hull's colliders (the spine deck the bomb's
## ray, the bomb sight and a parachute all see), the hits (host_hit), the attacks (TotenvogelAttacks, a child) and the
## look (TotenvogelModel). Numbers: data/gravelight/bosses/totenvogel.json through TotenvogelRules.
##
## Online: the HOST owns it (phase, path distance, height, every part's health, every hit). Every peer builds the same
## ship at the same path (the encounter's child "Totenvogel"); a client's copy is a puppet that flies the same path on
## its own clock and is corrected by the host's snapshot every net.snap_s (net_snap), the phase changes and the kills
## come mirrored (net_phase, net_part_dead). A client's hit on a part goes to the host through the JetHub (T-365).

signal phase_changed(phase: int)
signal part_destroyed(part: TotenvogelPart, by_player: int)
signal came_down(air_kill: bool)

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")

var encounter: Node = null            # TotenvogelEncounter
var puppet: bool = false
var humans: int = 1
var phase: int = R.ESCORT
var phase_t: float = 0.0              # seconds in this phase
var t: float = 0.0                    # seconds since it came
var d: float = 0.0                    # metres along its path
var alt: float = 320.0                # its axis' height
var alt_from: float = 320.0           # where the sink for the spine began
var vel: Vector3 = Vector3.ZERO
var heading: Vector3 = Vector3.FORWARD   # flat, eased (the hull's yaw)
var fall_p0: Vector3 = Vector3.ZERO
var fall_t: float = 0.0
var land_h: float = 9.0
var parts: Array[TotenvogelPart] = []
var dead: Dictionary = {&"flak": 0, &"engine": 0, &"gas_cell": 0, &"gondola": 0}
var forced: int = 0                   # parts the current phase's fail-safe gave out
var since_kill: float = 0.0
var air_kill: bool = false
var departing: bool = false
var depart_t: float = 0.0
var damage_mult: float = 1.0          # bots alone: its attacks' damage x this
var lit_fn: Callable = Callable()     # (part) -> bool: held in a searchlight's beam (the encounter's stations)
var hull: AnimatableBody3D = null
var model: Node3D = null
var attacks: Node = null              # TotenvogelAttacks
var hits_by_kind: Dictionary = {}     # weapon kind -> damage dealt (host; the note's numbers)
var side_quiet_until: Dictionary = {}  # hull side (-1 port, 1 starboard) -> ship time its turrets are without power to
var log_lines: PackedStringArray = []  # what happened, in order (tests, smokes)
var _snap_t: float = 0.0
var _pos_prev: Vector3 = Vector3.INF
var _c: Dictionary = {}


func setup(enc: Node, humans_n: int, is_puppet: bool) -> void:
	encounter = enc
	humans = maxi(1, humans_n)
	puppet = is_puppet


func _ready() -> void:
	name = "Totenvogel"
	_c = R.cfg()
	add_to_group(&"totenvogel")
	var pp: Array = R.path_point(0.0, _c)
	alt = (pp[0] as Vector3).y
	alt_from = alt
	heading = pp[1]
	_build_hull()
	_build_parts()
	_build_model()
	var atk: GDScript = load("res://gravelight/enemies/totenvogel/totenvogel_attacks.gd") as GDScript if ResourceLoader.exists("res://gravelight/enemies/totenvogel/totenvogel_attacks.gd") else null
	if atk != null:
		attacks = atk.new()
		attacks.name = "Attacks"
		attacks.set(&"ship", self)
		add_child(attacks)
	_place(0.0)


# ================================================================== the build

func _build_hull() -> void:
	var s: Dictionary = R.sec("ship", _c)
	var r: float = float(s.get("radius_m", 13.5))
	var length: float = float(s.get("length_m", 170.0))
	hull = AnimatableBody3D.new()
	hull.name = "Hull"
	hull.sync_to_physics = false
	hull.collision_layer = int(s.get("hull_layer", 1))
	hull.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = r
	cap.height = length
	cs.shape = cap
	cs.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hull.add_child(cs)
	# the spine deck: a thin plate along the top (the bomb's ray, the bomb sight, the parachute)
	var dk: CollisionShape3D = CollisionShape3D.new()
	dk.name = "Deck"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(float(s.get("deck_w_m", 6.0)), 0.3, float(s.get("deck_len_m", 120.0)))
	dk.shape = box
	dk.position = Vector3(0.0, r + 0.15, 0.0)
	hull.add_child(dk)
	# the gondola under the bow third
	var gd: CollisionShape3D = CollisionShape3D.new()
	gd.name = "GondolaBox"
	var gb: BoxShape3D = BoxShape3D.new()
	gb.size = Vector3(float(s.get("gondola_w_m", 6.0)), float(s.get("gondola_h_m", 5.0)), float(s.get("gondola_len_m", 26.0)))
	gd.shape = gb
	gd.position = Vector3(0.0, float(s.get("gondola_y", -16.5)), float(s.get("gondola_z", -48.0)))
	hull.add_child(gd)
	add_child(hull)


func _build_parts() -> void:
	var slot: int = 0
	for k: StringName in R.KINDS:
		var n: int = R.count(k, _c)
		for i: int in n:
			var p: TotenvogelPart = TotenvogelPart.new()
			p.name = TotenvogelPart.node_name(k, i)
			p.ship = self
			p.kind = k
			p.index = i
			p.slot = slot
			p.max_hp = R.part_hp(k, humans, _c)
			p.hp = p.max_hp
			p.position = R.part_at(k, i, _c)
			add_child(p)
			parts.append(p)
			slot += 1


## The look: TotenvogelModel when it is there (step 6), else a plain grey box hull.
func _build_model() -> void:
	var mscript: Variant = load("res://gravelight/enemies/totenvogel/totenvogel_model.gd") if ResourceLoader.exists("res://gravelight/enemies/totenvogel/totenvogel_model.gd") else null
	if mscript is GDScript:
		model = (mscript as GDScript).new()
		model.set(&"ship", self)
		model.name = "Model"
		add_child(model)
		return
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var s: Dictionary = R.sec("ship", _c)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = float(s.get("radius_m", 13.5))
	cm.height = float(s.get("length_m", 170.0))
	mi.mesh = cm
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.06, 0.07)
	mi.material_override = mat
	model.add_child(mi)
	for p: TotenvogelPart in parts:
		var pm: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		var rr: float = float(R.part_cfg(p.kind, _c).get("radius", 4.0)) * 0.9
		bm.size = Vector3(rr, rr, rr)
		pm.mesh = bm
		var m2: StandardMaterial3D = StandardMaterial3D.new()
		m2.albedo_color = {&"flak": Color(0.3, 0.3, 0.3), &"engine": Color(0.4, 0.35, 0.3), &"gas_cell": Color(0.9, 0.6, 0.25), &"gondola": Color(0.25, 0.22, 0.2)}.get(p.kind, Color.GRAY)
		pm.material_override = m2
		p.add_child(pm)
		p.visual = pm
		pm.visible = p.kind != &"gas_cell"


# ================================================================== the clock

func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	t += delta
	phase_t += delta
	_move(delta)
	if not puppet:
		_rules(delta)
		_snap(delta)
	if attacks != null and attacks.has_method(&"step"):
		attacks.call(&"step", delta)
	if (phase >= R.DOWN or departing) and not puppet and phase_t > linger_s() and not _ground_fight():
		queue_free()
	if model != null and model.has_method(&"step"):
		model.call(&"step", delta)


## How long the wreck (or the departing ship) stays before it is gone: the pieces of an air kill fall, a landed wreck
## burns (ground_wave.burn_s), a departing ship flies out of sight.
func _ground_fight() -> bool:
	return phase == R.DOWN and not air_kill and is_instance_valid(encounter) and encounter.get("outcome") == &""


func linger_s() -> float:
	if departing:
		return 60.0 if depart_t > 0.0 else INF
	if air_kill:
		return 30.0
	return R.f("ground_wave", "burn_s", 240.0, _c)


func dead_engines() -> int:
	return int(dead.get(&"engine", 0))


func arriving() -> bool:
	return phase < R.SPINE and R.arriving(d, _c)


func cur_speed() -> float:
	if phase >= R.FALL:
		return vel.length()
	return R.speed(dead_engines(), R.ARRIVAL if arriving() else phase, _c)


func _move(delta: float) -> void:
	var flat: Vector3
	var tangent: Vector3 = heading
	var tilt: float = 0.0
	var roll: float = 0.0
	if departing:
		depart_t += delta
		flat = Vector3(global_position.x, 0.0, global_position.z) + heading * R.f("path", "arrive_speed", 36.0, _c) * delta
		alt += R.f("path", "sink_mps", 4.0, _c) * delta
	elif phase <= R.SPINE:
		d += cur_speed() * delta
		var pp: Array = R.path_point(d, _c)
		flat = pp[0]
		tangent = pp[1]
		if phase >= R.SPINE:
			alt = R.sunk_height(alt_from, R.cruise_height(phase, _c), phase_t, _c)
		else:
			alt = (pp[0] as Vector3).y
	elif phase == R.FALL:
		fall_t += delta
		var k: float = fall_t / maxf(1.0, R.f("fall", "seconds", 120.0, _c))
		var fp: Array = R.fall_point(fall_p0, R.crash_point(_c), land_h, k, _c)
		flat = fp[0]
		alt = (fp[0] as Vector3).y
		tangent = fp[1]
		tilt = deg_to_rad(R.f("fall", "tilt_deg", 7.0, _c)) * clampf(k * 4.0, 0.0, 1.0)
		roll = deg_to_rad(R.f("fall", "list_deg", 0.0, _c)) * clampf(k * 3.0, 0.0, 1.0)
	else:
		if not air_kill:
			vel = Vector3.ZERO
			return
		flat = global_position
		if air_kill:
			alt = maxf(land_h - 30.0, alt - R.f("path", "sink_mps", 4.0, _c) * 6.0 * delta)   # breaking up: it drops fast
		tilt = deg_to_rad(R.f("fall", "tilt_deg", 7.0, _c))
		roll = deg_to_rad(R.f("fall", "list_deg", 0.0, _c))
	# the hull's heading follows the path's, eased over turn_s (an exact first-order lag: frame-rate independent)
	var tf: Vector3 = Vector3(tangent.x, 0.0, tangent.z)
	if tf.length() > 0.001:
		var k2: float = 1.0 - exp(-delta / maxf(0.05, R.f("path", "turn_s", 2.5, _c)))
		heading = heading.slerp(tf.normalized(), k2).normalized() if heading.dot(tf.normalized()) > -0.99 else tf.normalized()
	if phase == R.FALL and not departing:
		var settle := smoothstep(0.75, 1.0, fall_t / maxf(1.0, R.f("fall", "seconds", 120.0, _c)))
		tilt *= 1.0 - settle
		roll *= 1.0 - settle
		heading = heading.slerp(R.fall_heading(_c), settle).normalized()
	_place(tilt, Vector3(flat.x, alt, flat.z), delta, roll)


func _place(tilt: float, at: Vector3 = Vector3.INF, delta: float = 0.0, roll: float = 0.0) -> void:
	if at == Vector3.INF:
		var pp: Array = R.path_point(d, _c)
		at = Vector3((pp[0] as Vector3).x, alt, (pp[0] as Vector3).z)
	var b: Basis = Basis.looking_at(heading, Vector3.UP) if absf(heading.y) < 0.99 else Basis.IDENTITY
	if tilt != 0.0:
		b = b.rotated(b.x, -tilt)
	if roll != 0.0:
		b = b.rotated(-b.z, roll)   # (T-369 second round: the fall lists it onto one side)
	global_transform = Transform3D(b, at)
	if _pos_prev.is_finite() and delta > 0.0:
		vel = (at - _pos_prev) / delta
	_pos_prev = at


# ================================================================== the rules (host)

func _rules(delta: float) -> void:
	since_kill += delta
	if departing or phase >= R.DOWN:
		return
	if phase <= R.SPINE:
		if R.phase_done(phase, dead, _c):
			advance()
			return
		if R.failsafe_due(phase, phase_t, forced, _c) or R.stall_due(since_kill, _c):
			_failsafe_one()
	elif phase == R.FALL:
		if fall_t >= R.f("fall", "seconds", 120.0, _c):
			_landed()


## The next phase (host): the spine sinks, the fall begins.
func advance() -> void:
	set_phase(R.next_phase(phase))


func set_phase(p: int) -> void:
	if puppet:
		return
	var land: float = land_h
	if p == R.FALL:
		# The tail extends beyond the perimeter. Seat the gondola on the
		# playable field, independent of the terrain under the hull centre.
		var touchdown := R.crash_point(_c) - R.fall_heading(_c) * R.f("ship", "gondola_z", -48.0, _c)
		land = _ground_y(touchdown) + R.f("fall", "land_y", 19.0, _c)
	_apply_phase(p, global_position, alt, land, d)
	if Net.replicating():
		Net.mirror(self, &"net_phase", [p, global_position, alt, land, d])


func net_phase(p: int, at: Vector3, alt_now: float, land: float, d_now: float) -> void:
	if not puppet:
		return
	d = d_now
	_apply_phase(p, at, alt_now, land, d_now)


func _apply_phase(p: int, at: Vector3, alt_now: float, land: float, _d_now: float) -> void:
	var was: int = phase
	phase = p
	phase_t = 0.0
	forced = 0
	since_kill = 0.0
	alt = alt_now
	alt_from = alt_now
	land_h = land
	if p == R.FALL:
		fall_p0 = Vector3(at.x, alt_now, at.z)
		fall_t = 0.0
	log_lines.append("t=%.1f phase %d -> %d" % [t, was, p])
	phase_changed.emit(p)
	if model != null and model.has_method(&"on_phase"):
		model.call(&"on_phase", p)
	if p == R.SPINE:
		for part: TotenvogelPart in parts:
			if part.kind == &"gas_cell" and part.visual != null and not (model != null and model.has_method(&"on_phase")):
				part.visual.visible = true


## The fail-safe gives out one part of the phase's kind (the turrets overheat, a pod seizes, a cell bursts).
func _failsafe_one() -> void:
	var k: StringName = R.failsafe_kind(phase, _c)
	if k == &"":
		k = StringName(str(R.phase_cfg(phase, _c).get("end_kind", "")))
	for p: TotenvogelPart in parts:
		if p.kind == k and not p.dead:
			forced += 1
			since_kill = 0.0
			p.forced = true
			_kill(p, 0)
			return
	since_kill = 0.0


func _landed() -> void:
	air_kill = false
	_apply_down(false)
	if Net.replicating():
		Net.mirror(self, &"net_down", [false])


func net_down(air: bool) -> void:
	if puppet:
		_apply_down(air)


func _apply_down(air: bool) -> void:
	air_kill = air
	phase = R.DOWN
	phase_t = 0.0
	log_lines.append("t=%.1f down (%s)" % [t, "air kill" if air else "landed"])
	if model != null and model.has_method(&"on_down"):
		model.call(&"on_down", air)
	if not air and hull != null:
		heading = R.fall_heading(_c)
		alt = land_h
		_place(0.0, R.crash_point(_c) + Vector3.UP * land_h)
		vel = Vector3.ZERO
		var box := hull.get_node("GondolaBox") as CollisionShape3D
		part_of(&"gondola", 0).enable_ground_target(box.shape as BoxShape3D)
	elif hull != null:
		hull.collision_layer = 0   # breaking up in the air: nothing solid is left to fly into
	came_down.emit(air)


# ================================================================== hits

## The solid hull also catches missiles aimed between parts. Keep the normal
## per-part damage path, including JetHub forwarding on a client.
func missile_recipient(at: Vector3, guided: Node = null) -> TotenvogelPart:
	if departing or phase >= R.DOWN:
		return null
	var goal := StringName(str(R.phase_cfg(phase, _c).get("end_kind", "")))
	var best: TotenvogelPart
	var distance := INF
	for p in parts:
		if p.kind != goal or not p.is_alive():
			continue
		if p == guided:
			return p
		var score := p.global_position.distance_squared_to(at)
		if score < distance:
			best = p
			distance = score
	return best


## Seeing our hull counts as seeing an aim point on this ship only.
func jet_lock_point(at: Vector3) -> bool:
	for p in parts:
		if p.global_position.is_equal_approx(at):
			return true
	return false


## Host: a hit on `part`. Armour by phase, the weapon's multiplier, a searchlight's beam. True when it destroyed it.
func host_hit(part: TotenvogelPart, amount: float, by_player: int, hit_kind: StringName) -> bool:
	if puppet or part == null or part.dead or departing or not part.exposed():
		return false
	var lit: bool = lit_fn.is_valid() and bool(lit_fn.call(part))
	var dmg: float = R.damage(part.kind, mini(phase, R.FALL), amount, hit_kind, lit, _c)
	# Preserve a final weak point even if boarding and repeated early
	# impacts exhausted the armoured gondola before the fall.
	if part.kind == &"gondola" and phase < R.FALL:
		dmg = minf(dmg, part.hp - 1.0)
	if dmg <= 0.0:
		return false
	part.hp -= dmg
	part.hits += 1
	hits_by_kind[hit_kind] = float(hits_by_kind.get(hit_kind, 0.0)) + dmg
	if by_player != 0:
		part.damagers[by_player] = float(part.damagers.get(by_player, 0.0)) + dmg
	if part.hp > 0.0:
		return false
	_kill(part, by_player)
	return true


## A part is destroyed (host): counted, shown everywhere, the phase's end checked next tick.
func _kill(part: TotenvogelPart, by_player: int) -> void:
	if part.dead:
		return
	since_kill = 0.0
	_apply_kill(part.slot, by_player)
	if Net.replicating():
		Net.mirror(self, &"net_part_dead", [part.slot, by_player])
	if part.kind == &"gondola" and phase == R.FALL:
		air_kill = true
		_apply_down(true)
		if Net.replicating():
			Net.mirror(self, &"net_down", [true])


func net_part_dead(slot: int, by_player: int) -> void:
	if puppet:
		_apply_kill(slot, by_player)


func _apply_kill(slot: int, by_player: int) -> void:
	if slot < 0 or slot >= parts.size():
		return
	var part: TotenvogelPart = parts[slot]
	if part.dead:
		return
	part.dead = true
	part.hp = 0.0
	dead[part.kind] = int(dead.get(part.kind, 0)) + 1
	if part.kind == &"engine":
		# the turrets on that side lose power for a while (the gap in its fire)
		var side: int = 1 if part.position.x >= 0.0 else -1
		side_quiet_until[side] = t + float((R.sec("attacks", _c).get("flak", {}) as Dictionary).get("engine_quiet_s", 15.0))
	log_lines.append("t=%.1f %s destroyed%s" % [t, part.name, " (fail-safe)" if part.forced else ""])
	if model != null and model.has_method(&"on_part_dead"):
		model.call(&"on_part_dead", part)
	elif part.visual != null:
		part.visual.visible = false
	if is_inside_tree() and DisplayServer.get_name() != "headless" and is_instance_valid(Effects):
		Effects.explosion(part.global_position, 3.5, "air")
	part_destroyed.emit(part, by_player)


## Is the turret `part` without power (an engine on its side died lately)? Bow, stern and the centre line keep theirs.
func turret_quiet(part: TotenvogelPart) -> bool:
	if absf(part.position.x) < 1.0:
		return false
	var side: int = 1 if part.position.x > 0.0 else -1
	return t < float(side_quiet_until.get(side, -1.0))


## Host: the boarders killed the Kapitan: `fraction` of the gondola's health off (no armour; never its kill: the
## gondola is the fall's target).
func boarding_blow(fraction: float) -> void:
	if puppet:
		return
	var g: TotenvogelPart = part_of(&"gondola", 0)
	if g == null or g.dead:
		return
	g.hp = maxf(1.0, g.hp - g.max_hp * fraction)
	log_lines.append("t=%.1f the Kapitan is dead: the gondola at %.0f / %.0f" % [t, g.hp, g.max_hp])


## Bots alone (the encounter): the gondola and the parts keep their fraction, the attacks hurt less.
func set_squad_scale(hp_mult: float, dmg_mult: float) -> void:
	damage_mult = dmg_mult
	if puppet:
		return
	for p: TotenvogelPart in parts:
		var full: float = R.part_hp(p.kind, humans, _c) * hp_mult
		var frac: float = p.hp_fraction()
		p.max_hp = full
		p.hp = full * frac if not p.dead else 0.0


# ================================================================== the boss bar

## The whole ship as one bar: a quarter per phase (the bar's quarter ticks), each quarter emptied by its parts.
func hp_fraction() -> float:
	if phase >= R.FALL:
		var g := part_of(&"gondola", 0)
		return 0.25 * g.hp_fraction() if g != null and not air_kill else 0.0
	if phase < R.ESCORT:
		return 1.0
	# Count the most damaged required parts, including partial hits. Two
	# spare escort turrets do not need to die to complete the phase.
	var goal := R.phase_cfg(phase, _c)
	var kind := StringName(str(goal["end_kind"]))
	var need := maxi(1, int(goal["end_dead"]))
	var fractions: Array[float] = []
	for part: TotenvogelPart in parts:
		if part.kind == kind:
			fractions.append(part.hp_fraction())
	fractions.sort()
	var remaining := 0.0
	for i: int in mini(need, fractions.size()):
		remaining += fractions[i]
	return (float(R.FALL - phase) + remaining / need) * 0.25


func pips() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if phase >= R.FALL:
		return out
	var k: StringName = StringName(str(R.phase_cfg(phase, _c).get("end_kind", "flak")))
	for p: TotenvogelPart in parts:
		if p.kind != k:
			continue
		out.append(0 if p.dead else (2 if R.armour(k, phase, _c) < 0.5 else 1))
	return out


func part_of(k: StringName, i: int) -> TotenvogelPart:
	for p: TotenvogelPart in parts:
		if p.kind == k and p.index == i:
			return p
	return null


func alive_of(k: StringName) -> Array[TotenvogelPart]:
	var out: Array[TotenvogelPart] = []
	for p: TotenvogelPart in parts:
		if p.kind == k and not p.dead:
			out.append(p)
	return out


func phase_name() -> String:
	return str(R.phase_cfg(phase, _c).get("name", ""))


func phase_goal() -> String:
	return str(R.phase_cfg(phase, _c).get("goal", ""))


# ================================================================== online

func _snap(delta: float) -> void:
	if not Net.replicating():
		return
	_snap_t += delta
	if _snap_t < R.f("net", "snap_s", 0.5, _c):
		return
	_snap_t = 0.0
	var hps: PackedFloat32Array = PackedFloat32Array()
	for p: TotenvogelPart in parts:
		hps.append(p.hp)
	Net.mirror(self, &"net_snap", [phase, phase_t, d, alt, fall_t, hps])


func net_snap(p: int, pt: float, dd: float, a: float, ft: float, hps: PackedFloat32Array) -> void:
	if not puppet or p != phase:
		return
	phase_t = pt
	d = dd
	if phase != R.SPINE:
		alt = a
	fall_t = ft
	for i: int in mini(hps.size(), parts.size()):
		if not parts[i].dead:
			parts[i].hp = hps[i]


## The fail-safe sent it away (every peer): it turns north and climbs out, then is gone.
func depart() -> void:
	departing = true
	heading = Vector3(0.0, 0.0, -1.0)
	if hull != null:
		hull.collision_layer = 0
	log_lines.append("t=%.1f departs" % t)


func _ground_y(at: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, 600.0, at.z), Vector3(at.x, -200.0, at.z), 1)
	if hull != null:
		q.exclude = [hull.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var th: float = JetHub.terrain_height(get_tree(), at.x, at.z)
	if hit.is_empty():
		return th if th > -INF else 0.0
	return maxf((hit["position"] as Vector3).y, th)
