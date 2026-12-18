extends Node
## Host combat only. BellGuardian supplies the same-floor quarry, intro and
## settlement. The existing enemy still owns physics, hitboxes, death and net ID.
signal changed(info: Dictionary)

const NearSpawn := preload("res://gravelight/enemies/near_spawn.gd")
enum Bell { CANTOR, WARDEN, TOLL }

var actor: Zombie
var stage: int
var phase := 0
var state: StringName = &"arriving"
var remaining := 0.0
var duration := 0.0
var weak_limb: StringName
var origin: Vector3
var direction := Vector3.FORWARD
var live := false
var _cfg: Dictionary
var _attack: Dictionary
var _weak: Hitbox
var _side := 1.0
var _break_damage := 0.0
var _struck := {}
var _second := false


## BellPresence's bronze throat knot is tied to the Chest, in front of
## the anatomical neck. Match its glass tip and bronze shell on both peers.
## Keep the original neck box so the body has no gap when it bends.
static func fit_throat(z: Zombie, cfg: Dictionary) -> Hitbox:
	var anchor := z.bone_attachment("Chest")
	var hb := anchor.get_node_or_null("KnotHit") as Hitbox
	if hb == null:
		var size: Array = cfg.knot_box_m
		var center: Array = cfg.knot_center_m
		hb = Hitbox.new()
		hb.name = "KnotHit"
		hb.setup(z, &"neck", Vector3(size[0], size[1], size[2]))
		hb.bone = "Neck"
		hb.position = Vector3(center[0], center[1], center[2])
		anchor.add_child(hb)
		z._hitboxes.append(hb)
	return hb


func setup(z: Zombie, index: int, row: Dictionary) -> void:
	actor = z
	stage = index
	_cfg = row.combat
	_attack = _cfg.phases[phase]
	weak_limb = StringName(_cfg.weak_limb)
	if stage == Bell.CANTOR:
		_weak = fit_throat(actor, _cfg)
	else:
		for hb: Hitbox in actor._hitboxes:
			if hb.limb == weak_limb:
				_weak = hb
				break
	actor.set_meta(&"bell_stage", stage)
	actor.set("bell_combat", self)
	actor.damaged.connect(_on_damage)
	set_live(true)


func set_live(enabled: bool) -> void:
	live = enabled
	origin = actor.global_position
	# This fight has a bespoke arrival. Do not stack the stock 5.6 s
	# underground emergence and its separate combat clock on top of it.
	actor._pivot.position.y = 0.0
	_change(&"hunt" if live else &"arriving", float(_attack.hunt_s) if live else 0.0)


func weak_hitbox() -> Hitbox:
	return _weak


func weak_position() -> Vector3:
	return _weak.global_position if is_instance_valid(_weak) else actor.global_position


func weak_open() -> bool:
	return live and actor.hp > 0.0 and state in [&"open", &"tell"]


func damage_mult(limb: StringName) -> float:
	if not live:
		return 0.0
	if weak_open():
		if limb == weak_limb:
			return float(_cfg.weak_mult)
		if stage == Bell.CANTOR and limb == &"head":
			return float(_cfg.head_mult)
	return float(_cfg.armor_mult)


func snapshot() -> Dictionary:
	return {
		"stage": stage, "phase": phase, "state": state, "duration": duration,
		"remaining": remaining, "weak_limb": weak_limb, "weak_open": weak_open(),
		"weak_position": weak_position(), "origin": origin, "direction": direction,
		"radius": _attack.radius, "half_width": _attack.half_width,
		"safe_degrees": _attack.safe_degrees, "pulse_fraction": _cfg.get("pulse_fraction", 0.5),
		"wave_width_m": _cfg.get("wave_width_m", 0.0)
	}


func _change(next: StringName, seconds: float) -> void:
	state = next
	duration = seconds
	remaining = seconds
	# Mirror the action through each actor's ordinary pose replication.
	if actor is Screamer:
		var singer := actor as Screamer
		singer._set_s(Screamer.S.WINDUP if state == &"tell" else Screamer.S.REPOSITION)
	else:
		var iron := actor as Foreman
		iron._ft = 0.0
		match state:
			&"tell":
				iron.fstate = Foreman.F.CHARGE_WINDUP if stage == Bell.WARDEN else Foreman.F.VENT
			&"strike":
				iron.fstate = Foreman.F.CHARGE if stage == Bell.WARDEN else Foreman.F.SLAM
			&"open":
				iron.fstate = Foreman.F.STUNNED
			_:
				iron.fstate = Foreman.F.STALK
	changed.emit(snapshot())


func _on_damage(amount: float, limb: StringName, pid: int, kind: StringName) -> void:
	if not live or actor.hp <= 0.0:
		return
	var old := phase
	while phase < _cfg.hp_thresholds.size() and actor.hp <= actor.max_hp * float(_cfg.hp_thresholds[phase]):
		phase += 1
	if phase != old:
		# Cracking a layer ends any attack. Never widen a strike after its tell.
		_attack = _cfg.phases[phase]
		_expose()
	elif state == &"tell" and pid > 0 and limb == weak_limb and kind in [&"bullet", &"melee"]:
		_break_damage += amount
		if _break_damage >= actor.max_hp * float(_cfg.interrupt_fraction):
			_expose()


func _expose() -> void:
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	var seconds := float(_attack.open_s)
	if stage == Bell.WARDEN and state == &"strike" and _struck.is_empty():
		seconds += float(_cfg.miss_bonus_s)
	_change(&"open", seconds)


func tick(delta: float) -> void:
	if not live:
		actor._halt(delta)
		return
	remaining = maxf(0.0, remaining - delta)
	match state:
		&"hunt":
			_hunt(delta)
		&"tell":
			actor._halt(delta)
			actor._face(origin + direction)
			if remaining <= 0.0:
				_struck.clear()
				_second = false
				_change(&"strike", _attack.strike_s)
				if stage == Bell.CANTOR:
					_pulse()
		&"strike":
			if stage == Bell.WARDEN:
				_charge(delta)
			else:
				actor._halt(delta)
				if stage == Bell.TOLL:
					_sweep()
				elif not _second and duration - remaining >= duration * float(_cfg.pulse_fraction):
					_second = true
					_pulse()
			if state == &"strike" and remaining <= 0.0:
				_expose()
		&"open":
			actor._halt(delta)
			if remaining <= 0.0:
				_side *= -1.0
				_change(&"hunt", _attack.hunt_s)


func _hunt(delta: float) -> void:
	var p := actor.forced_target
	if not is_instance_valid(p) or not p.is_alive() or p.downed:
		actor._halt(delta)
		return
	actor.target = p
	var offset := _flat(p.global_position - actor.global_position)
	var metres := offset.length()
	var clear := metres <= float(_attack.radius) and _clear(actor.global_position, p.global_position)
	if clear and remaining <= 0.0 and not offset.is_zero_approx():
		origin = actor.global_position
		direction = offset.normalized()
		if stage == Bell.TOLL:
			# The target starts just outside the dry lane. Alternate the gap,
			# then hold it fixed all the way through the expanding shockwave.
			var angle := float(_attack.safe_degrees) + float(_cfg.edge_deg)
			direction = direction.rotated(Vector3.UP, deg_to_rad(angle * _side))
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		actor._halt(delta)
		_break_damage = 0.0
		_change(&"tell", _attack.tell_s)
		return
	var goal := p.global_position
	if clear and metres <= float(_cfg.stand_m):
		if stage != Bell.CANTOR:
			actor._face(goal)
			actor._halt(delta)
			return
		# Step across the aisle, keeping a little space for the paired notes.
		var aim := offset.normalized()
		goal -= aim * float(_cfg.stand_m)
		goal += aim.cross(Vector3.UP) * _side * float(_cfg.sidestep_m)
	actor._nav_move(goal, _attack.speed, delta, _cfg.repath_s)


## Both the bot's avoidance and the hit test use the locked warning footprint.
## For Toll, direction is the centre of the SAFE cone and safe_degrees its half-angle.
func hazard(at: Vector3) -> bool:
	if state not in [&"tell", &"strike"] or absf(at.y - origin.y) > float(_cfg.height_m):
		return false
	var v := _flat(at - origin)
	if stage == Bell.TOLL:
		return v.length() <= float(_attack.radius) and v.dot(direction) < v.length() * cos(deg_to_rad(_attack.safe_degrees))
	var forward := v.dot(direction)
	return forward >= 0.0 and forward <= float(_attack.radius) and absf(v.dot(direction.cross(Vector3.UP))) <= float(_attack.half_width)


func dodge_from(at: Vector3) -> Vector3:
	if not hazard(at):
		return Vector3.ZERO
	var v := _flat(at - origin)
	if stage == Bell.TOLL:
		return (direction * v.length() - v).normalized()
	var side := direction.cross(Vector3.UP)
	return side if v.dot(side) >= 0.0 else -side


func _pulse() -> void:
	(actor as Screamer)._scream_fx()
	_struck.clear()
	_sweep()


func _charge(delta: float) -> void:
	var speed := float(_attack.radius) / duration
	actor.velocity.x = direction.x * speed
	actor.velocity.z = direction.z * speed
	actor._apply_gravity(delta)
	actor.move_and_slide()
	_sweep()
	# A missed charge jams against the first obstruction, never sliding
	# round a corner into a lane that was not warned.
	if actor.is_on_wall() or actor.get_position_delta().dot(direction) <= 0.0:
		_expose()


func _sweep() -> void:
	var front := float(_attack.radius) * (1.0 - remaining / duration)
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if _struck.has(p.player_id) or not p.is_alive() or p.downed or not hazard(p.global_position):
			continue
		var from := origin
		if stage == Bell.WARDEN:
			from = actor.global_position
			if absf((p.global_position - from).dot(direction)) > float(_cfg.sweep_reach_m):
				continue
		elif stage == Bell.TOLL:
			if absf(_flat(p.global_position - origin).length() - front) > float(_cfg.wave_width_m):
				continue
		if _clear(from, p.global_position):
			_struck[p.player_id] = true
			p.take_hit(float(_attack.damage), actor)


func _clear(a: Vector3, b: Vector3) -> bool:
	var chest := Vector3.UP * float(_cfg.sight_m)
	var q := PhysicsRayQueryParameters3D.create(a + chest, b + chest, NearSpawn.SOLIDS)
	return actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
