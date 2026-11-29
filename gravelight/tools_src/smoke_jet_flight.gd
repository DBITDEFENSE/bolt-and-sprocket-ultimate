extends Node
## T-295: the Ho 229 on real Map 0, flown by an autopilot through JetFlight.input_override (the stand-in airframe
## until the airfield's Ho229Airframe merges; its strip is a raised slab the smoke lays west of the grounds where the
## airfield will be). Checks: the map has a JetHub; JetFlight.begin seats the pilot with the jet's camera, HUD and the
## how-to; the take-off roll and rotation; a climbing circuit inside the bounds; strafing the dead on the grounds with
## the cannon; a bomb on a pack (the pilot's kills); a Nachtmahr wave and a dogfight (they hit the jet, the jet shoots
## one down); the approach and landing on the strip (the airframe stands where it stopped, the pilot is out, the
## ground crew's turnaround holds the next take-off).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_flight.tscn

const STRIP_C: Vector3 = Vector3(-105.0, 0.0, 30.0)
const STRIP_LEN: float = 240.0

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Node3D                 # the airfield's Ho229Airframe (the stand-in only when the map has none)
var _strip: Dictionary = {}
var _ended: Array = []
var _f: JetFlight
var _y: float = 0.0
var _killed_by: Array = []
var _booms: Array = []
var _log: FlightLog = null


func _ready() -> void:
	ProfileSave.path = "user://_qa_jet_flight_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	if FlightLog.arg_path() != "":
		_log = FlightLog.attach(get_tree(), FlightLog.arg_path())   # (-- --flight-log=<path>: the flight recorder)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[jet] %-74s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_killed(_e: StringName, _l: StringName, w: StringName, by: int) -> void:
	_killed_by.append([w, by])


func _on_boom(pos: Vector3, _r: float) -> void:
	_booms.append(pos)


## The strip: a slab over the open country's highest point under it (the country itself has no colliders).
func _lay_strip() -> void:
	var top: float = -INF
	var x: float = STRIP_C.x - 20.0
	while x <= STRIP_C.x + 20.0:
		var z: float = STRIP_C.z - STRIP_LEN * 0.5 - 40.0
		while z <= STRIP_C.z + STRIP_LEN * 0.5 + 40.0:
			top = maxf(top, LandscapeTerrain.height(x, z))
			z += 5.0
		x += 5.0
	_y = top + 0.3
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(40.0, 4.0, STRIP_LEN + 80.0)
	cs.shape = bs
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	body.add_child(mi)
	_map.add_child(body)
	body.global_position = Vector3(STRIP_C.x, _y - 2.0, STRIP_C.z)


func _alt() -> float:
	return _f.s.pos.y - _f.ground_at(_f.s.pos)


## The autopilot's stick toward a world direction `want` (roll the lift onto it, then pull), throttle `thr`.
func _steer_to(want: Vector3, thr: float, fire: bool = false) -> Dictionary:
	var b: Basis = _f.s.basis
	var local: Vector3 = b.inverse() * want.normalized()
	var bank: float = JetRules.bank_angle(b)
	if local.z < 0.0 and Vector2(local.x, local.y).length() < 0.34:
		# within ~20 degrees of the nose: fine aim with the rudder and the elevator, the wings near level
		return {"pitch": clampf(local.y * 7.0, -1.0, 1.0), "yaw": clampf(local.x * 7.0, -1.0, 1.0),
			"roll": clampf(-bank * 1.5 + local.x * 1.5, -1.0, 1.0), "throttle": thr, "fire": fire}
	var want_bank: float = clampf(atan2(local.x, maxf(0.2, local.y + 0.6)) * 1.2, -1.1, 1.1)
	var roll: float = clampf((want_bank - bank) * 2.0, -1.0, 1.0)
	var pitch: float = clampf(local.y * 2.5 + 0.35 * absf(sin(bank)) + (0.3 if local.z > 0.0 else 0.0), -0.8, 0.8)
	return {"pitch": pitch, "roll": roll, "throttle": thr, "fire": fire}


## Holds `alt` m over the ground on heading `head` (a flat unit vector).
func _hold(alt: float, head: Vector3, thr: float = 0.6, fire: bool = false) -> Dictionary:
	var want: Vector3 = head + Vector3.UP * clampf((alt - _alt()) * 0.03 - _f.s.velocity().y * 0.02, -0.5, 0.5)
	return _steer_to(want, thr, fire)


func _place_jet(pos: Vector3, fwd: Vector3, speed: float) -> void:
	_f.phase = JetFlight.Phase.AIR
	_f.s.on_ground = false
	_f.s.pos = pos
	_f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	_f.s.speed = speed
	_f.s.sink = 0.0


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


func _run() -> void:
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	GLBus.enemy_killed.connect(_on_killed)
	GLBus.explosion.connect(_on_boom)
	var hub: JetHub = JetHub.find(get_tree())
	_check(hub != null and hub.terrain, "Map 0 has a JetHub (its open country counts as ground)")
	var real: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if real != null:
		# the airfield's own Ho 229: the field open, all five parts fitted, its runway the strip
		for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
			GameState.open_zone(zn)
		for pid: StringName in Ho229Airframe.PARTS:
			real.install(pid, true)
		await _frames(5)
		_af = real
		_strip = real.runway()
		_y = (_strip["center"] as Vector3).y
		_check(real.is_flyable() and not _strip.is_empty(), "the airfield's Ho 229 is repaired and has its runway (%.0f x %.0f m)" % [float(_strip["length"]), float(_strip["width"])])
		_p.global_position = real.global_position + real.global_basis.x * -6.0 + Vector3.UP * 0.2
	else:
		_lay_strip()
		var sb: JetStandIn = JetStandIn.new()
		_map.add_child(sb)
		sb.global_position = Vector3(STRIP_C.x, _y, STRIP_C.z + STRIP_LEN * 0.5 - 15.0)
		sb.strip = {"center": Vector3(STRIP_C.x, _y, STRIP_C.z), "dir": Vector3(0, 0, -1), "length": STRIP_LEN, "width": 26.0}
		_af = sb
		_strip = sb.strip
		_check(false, "the airfield's Ho 229 is on the map (flying the stand-in instead)")
		_p.global_position = sb.global_position + Vector3(-8, 0.2, 0)
	await _frames(5)
	# ---- board (the airframe's own use: interact, as the held Use ends in)
	if _af is Ho229Airframe:
		(_af as Ho229Airframe).interact(_p)
	else:
		JetFlight.begin(_p, _af)
	await _frames(3)
	_f = _p.carry as JetFlight
	_check(_f != null, "JetFlight.begin seats the pilot in the jet")
	if _f == null:
		_finish()
		return
	_check(hub.is_flying(_p.player_id), "the hub knows the flight")
	_check(get_viewport().get_camera_3d() is JetCamera, "the jet's camera is the view")
	_check(_f.hud != null and _f.hud.howto != "", "the HUD is up with the how-to on a first flight")
	_check(not _af.visible, "the parked airframe gives way to the flying one")
	_f.ended.connect(func(l: bool) -> void: _ended.append(l))
	var sd: Vector3 = _strip["dir"]
	_check(_f.s.pos.distance_to(_strip["center"] - sd * float(_strip["length"]) * 0.5) < 12.0, "the flight starts at the runway's threshold (%s)" % _f.s.pos)
	# ---- take-off
	var t: float = 0.0
	var rot: float = float(GLData.table("jet")["flight"]["rotate_speed"])
	while t < 20.0 and _f.phase == JetFlight.Phase.ROLL:
		_f.input_override = {"throttle": 1.0, "pitch": 0.6 if _f.s.speed > rot + 1.0 else 0.0}
		await _frames(1)
		t += 1.0 / 60.0
	_check(_f.phase == JetFlight.Phase.AIR, "the take-off roll lifts off past rotate speed (%.0f m/s after %.1f s)" % [_f.s.speed, t])
	t = 0.0
	while t < 12.0 and _alt() < 40.0 and _f.phase == JetFlight.Phase.AIR:
		_f.input_override = {"throttle": 1.0, "pitch": 0.35}
		await _frames(1)
		t += 1.0 / 60.0
	_check(_alt() >= 40.0 and not _f.crashed, "it climbs away (%.0f m)" % _alt())
	# ---- a circuit: once round, banked, at 90 m
	var fuel0: float = _f.s.fuel
	var head0: Vector3 = Vector3(_f.s.fwd().x, 0, _f.s.fwd().z).normalized()
	var turned: float = 0.0
	var prev: Vector3 = head0
	var max_b: int = 0
	t = 0.0
	while t < 60.0 and turned < TAU and _f.phase == JetFlight.Phase.AIR:
		var h: Vector3 = Vector3(_f.s.fwd().x, 0, _f.s.fwd().z).normalized()
		var side: Vector3 = h.rotated(Vector3.UP, -0.5)
		_f.input_override = _hold(90.0, side, 0.75)
		await _frames(1)
		t += 1.0 / 60.0
		var nh: Vector3 = Vector3(_f.s.fwd().x, 0, _f.s.fwd().z).normalized()
		turned += absf(prev.signed_angle_to(nh, Vector3.UP))
		prev = nh
		max_b = maxi(max_b, JetRules.bounds_state(_f.s.pos, GLData.table("jet")["bounds"]))
	_check(turned >= TAU and _f.phase == JetFlight.Phase.AIR, "a full banked circuit (%.0f degrees in %.0f s, %.0f m up)" % [rad_to_deg(turned), t, _alt()])
	_check(max_b < 2, "it stayed inside the bounds")
	_check(_f.s.fuel < fuel0, "fuel burns (%.1f -> %.1f)" % [fuel0, _f.s.fuel])
	# ---- strafe: the dead in the Carters' Yard
	var tgt: Vector3 = Vector3(28.9, 0.0, 42.1)
	var z1: Zombie = _raise(tgt)
	await _frames(30)
	_check(z1 != null, "a zombie rises in the yard to strafe")
	if z1 != null:
		var kills0: int = _f.kills
		var hp0: float = z1.hp
		var from: Vector3 = z1.global_position + Vector3(0, 45, 160)
		_place_jet(from, (z1.global_position + Vector3.UP) - from, 55.0)
		t = 0.0
		while t < 3.0 and _f.phase == JetFlight.Phase.AIR and is_instance_valid(z1) and z1.is_active() and _f.s.pos.distance_to(z1.global_position) > 55.0:
			var aim: Vector3 = (z1.global_position + Vector3.UP * 0.9) - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			_f.input_override = _steer_to(aim, 0.3, true)
			await _frames(1)
			t += 1.0 / 60.0
		_check(not z1.is_active() or z1.hp < hp0 or _f.kills > kills0, "the cannon strafes a zombie on the ground (%d killed)" % (_f.kills - kills0))
		_place_jet(_f.s.pos + Vector3.UP * 30.0, Vector3(0, 0.2, -1), 60.0)
	# ---- bombs: a pack in the yard
	var pack: Array[Zombie] = []
	for i: int in 3:
		var zz: Zombie = _raise(tgt + Vector3(-2.0 + 2.0 * i, 0, 3.0))
		if zz != null:
			pack.append(zz)
	await _frames(20)
	var centre: Vector3 = tgt + Vector3(0, 0, 3.0)
	var vel: Vector3 = Vector3(0, 0, -50.0)
	var drop_alt: float = 45.0
	var imp: Array = JetRules.bomb_impact(Vector3(0, drop_alt, 0), vel, 0.0, 9.8, float(GLData.table("jet")["bombs"]["drag"]))
	var off: Vector3 = imp[0]
	_place_jet(centre + Vector3(-off.x, drop_alt, -off.z) - Vector3(0, 0.6, 0.2), Vector3(0, 0, -1), 50.0)
	_killed_by.clear()
	_booms.clear()
	_f.input_override = {"throttle": 0.6, "bomb": true}
	var drop_from: Vector3 = _f.s.pos
	await _frames(1)
	_f.input_override = _hold(60.0, Vector3(0, 0, -1), 0.8)
	var bp: Vector3 = Vector3.INF
	for i: int in 300:
		_f.input_override = _hold(60.0, Vector3(0, 0, -1), 0.8)
		await _frames(1)
		if not _booms.is_empty():
			bp = _booms[0]
			break
	var bomb_kills: int = 0
	for k: Array in _killed_by:
		if k[0] == &"jet_bomb" and int(k[1]) == _p.player_id:
			bomb_kills += 1
	_check(bp.is_finite() and Vector2(bp.x - centre.x, bp.z - centre.z).length() < 15.0, "the bomb bursts on the pack (%.1f m from it; dropped at %s, burst at %s, aimed at %s)" % [(Vector2(bp.x - centre.x, bp.z - centre.z).length() if bp.is_finite() else -1.0), drop_from, bp, centre])
	_check(bomb_kills >= 1, "the bomb's kills are the pilot's (%d)" % bomb_kills)
	(_map.get("director") as ZombieDirector).kill_all(true)
	# ---- demons: a wave and a dogfight
	_place_jet(Vector3(0, 110, 40), Vector3(0, 0, -1), 70.0)
	_f.health = 100.0
	_f.ammo = 360
	seed(29501)   # (the demons' choices are random: one fight, the same every run)
	_f.spawn_wave()
	var spawned: int = _f.demons.size()
	_check(spawned >= 2, "a Nachtmahr wave rises (%d)" % spawned)
	var hit_jet: bool = false
	t = 0.0
	var hp_min: float = _f.health
	var sight_frames: int = 0
	var min_ang: float = 180.0
	var ammo0: int = _f.ammo
	while t < 150.0 and is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR and (_f.demon_kills < 1 or not hit_jet):
		if _f.demons.filter(func(d: Variant) -> bool: return is_instance_valid(d) and (d as Nachtmahr).is_alive()).is_empty():
			_f.spawn_wave()   # (the wave flew off or fell: the next comes)
		# the target: the demon nearest the nose among those ahead within 450 m (the one coming head-on), else
		# the nearest (turn after the one on the tail)
		var target: Nachtmahr = null
		var best: float = INF
		var best_ang: float = INF
		for d: Variant in _f.demons:
			if is_instance_valid(d) and (d as Nachtmahr).is_alive():
				var dd: float = (d as Nachtmahr).global_position.distance_to(_f.s.pos)
				var ang: float = _f.s.fwd().angle_to((d as Nachtmahr).global_position - _f.s.pos)
				if ang < deg_to_rad(70.0) and dd < 450.0:
					if ang < best_ang:
						best_ang = ang
						best = dd
						target = d
				elif best_ang == INF and dd < best:
					best = dd
					target = d
		var inp: Dictionary
		if target != null:
			# the cannon is hitscan: aim at where it is (no lead), fire only inside the hit cone
			var to_d: Vector3 = target.global_position - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var cone: float = maxf(deg_to_rad(1.2), atan(2.0 / maxf(1.0, best)))
			var in_sight: bool = _f.s.fwd().angle_to(to_d) < cone and best < 400.0
			min_ang = minf(min_ang, rad_to_deg(_f.s.fwd().angle_to(to_d)))
			if in_sight:
				sight_frames += 1
			inp = _steer_to(to_d, 0.85, in_sight)
			if _alt() < 40.0 or _f.ground_ahead_clearance(3.0) < 35.0:
				inp = _steer_to(Vector3(_f.s.fwd().x, 0, _f.s.fwd().z).normalized() + Vector3.UP * 0.8, 1.0, in_sight)   # (the ground first)
		else:
			inp = _hold(100.0, Vector3(_f.s.fwd().x, 0, _f.s.fwd().z).normalized().rotated(Vector3.UP, 0.3), 0.8)
		_f.input_override = inp
		_f.health = maxf(_f.health, 40.0)   # (the smoke wants the whole fight; the airframe's loss is unit-tested)
		var was: Vector3 = _f.s.pos
		await _frames(1)
		if not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
			print("[jet]   the fight ended the flight at %s (alt %.0f, ground %.0f)" % [was, was.y, JetHub.terrain_height(get_tree(), was.x, was.z)])
			break
		t += 1.0 / 60.0
		hp_min = minf(hp_min, _f.health)
		if _f.health < 100.0:
			hit_jet = true
	if not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
		_check(false, "the jet survives the dogfight")
		_finish()
		return
	print("[jet]   dogfight: %d frames with a demon in the sight, nearest %.1f deg, %d rounds fired" % [sight_frames, min_ang, ammo0 - _f.ammo])
	var attacks: int = 0
	for d2: Variant in get_tree().get_nodes_in_group(&"nachtmahr"):
		attacks += (d2 as Nachtmahr).claws + (d2 as Nachtmahr).bolts_fired
	_check(hit_jet, "the demons get at the jet (airframe down to %d%%)" % int(hp_min))
	_check(_f.demon_kills >= 1, "the cannon shoots a demon down in the dogfight (%d in %.0f s)" % [_f.demon_kills, t])
	_check(_f.phase == JetFlight.Phase.AIR, "the jet is still flying after the fight")
	# ---- the approach and landing
	_f.demons_enabled = false
	for d3: Variant in _f.demons:
		if is_instance_valid(d3):
			(d3 as Nachtmahr).queue_free()
	_f.demons.clear()
	# landing against the take-off heading, from the open east end over the firebreak (the country west of the field
	# stands ~16 m high right up to the threshold: an approach from there arrives too high for 116 m of strip)
	var sdir: Vector3 = -(_strip["dir"] as Vector3)
	sdir = Vector3(sdir.x, 0.0, sdir.z).normalized()
	var s_start: Vector3 = (_strip["center"] as Vector3) - sdir * float(_strip["length"]) * 0.5
	var thr_pt: Vector3 = s_start + sdir * 5.0   # over the threshold at 3 m, then the flare
	var right: Vector3 = sdir.cross(Vector3.UP)
	# the approach starts 170 m out, on the glide path or clear of the country under it, whichever is higher
	var app: Vector3 = thr_pt - sdir * 200.0
	app.y = maxf(_y + 3.0 + 200.0 * 0.08, JetHub.terrain_height(get_tree(), app.x, app.z) + 10.0)   # on the glide path
	_place_jet(app, sdir + Vector3.DOWN * 0.06, 44.0)
	_f.s.throttle = 0.3
	t = 0.0
	var last_pos: Vector3 = _f.s.pos
	while t < 60.0 and is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR:
		last_pos = _f.s.pos
		var to_td: Vector3 = thr_pt - _f.s.pos
		var along: float = to_td.dot(sdir)                  # metres still to go to the touchdown point
		var want_alt: float = clampf(maxf(0.0, along) * 0.08 + 3.0, 0.0, 40.0)
		var clear: float = JetHub.terrain_height(get_tree(), _f.s.pos.x + sdir.x * 30.0, _f.s.pos.z + sdir.z * 30.0) + 6.0 - _y
		want_alt = maxf(want_alt, clear if along > 60.0 else want_alt)
		var alt: float = _f.s.pos.y - _y
		var vy: float = _f.s.velocity().y
		var want_vy: float = clampf((want_alt - alt) * 0.8 - _f.s.speed * 0.08, -5.5, 1.0)   # (the path's own sink, plus the error)
		if alt < 2.5:
			want_vy = -1.8                                    # the flare: settle on
		var pitch: float = clampf((want_vy - vy) * 0.5, -0.6, 0.6)
		var off_c: float = -(to_td.dot(right))               # metres right of the centre line
		var fwd_flat: Vector3 = Vector3(_f.s.fwd().x, 0.0, _f.s.fwd().z).normalized()
		var head_err: float = fwd_flat.signed_angle_to(sdir, Vector3.UP)   # + = the strip is to the left
		var want_bank: float = clampf(-off_c * 0.02 - head_err * 1.2, -0.35, 0.35)
		var roll: float = clampf((want_bank - JetRules.bank_angle(_f.s.basis)) * 2.0, -0.7, 0.7)
		var thr: float = clampf((33.0 - _f.s.speed) * 0.3, -1.0, 1.0)
		_f.input_override = {"pitch": pitch, "roll": roll, "throttle": thr}
		await _frames(1)
		t += 1.0 / 60.0
		if not is_instance_valid(_f):
			print("[jet]   the approach crashed at %s (country %.1f, strip %.1f)" % [last_pos, JetHub.terrain_height(get_tree(), last_pos.x, last_pos.z), _y])
			break
		if int(round(t * 60.0)) % 60 == 0:
			print("[jet]   approach t=%.0f along %.0f off %.1f alt %.1f speed %.1f vy %.1f pitch %.1f bank %.1f phase %d" % [t, along, off_c, alt, _f.s.speed, vy, rad_to_deg(JetRules.pitch_angle(_f.s.basis)), rad_to_deg(JetRules.bank_angle(_f.s.basis)), _f.phase])
	if not is_instance_valid(_f):
		_check(false, "a careful approach touches down on the strip (the jet is gone: crashed)")
		_finish()
		return
	_check(_f.phase == JetFlight.Phase.ROLLOUT or _f.landed, "a careful approach touches down on the strip (after %.0f s; crashed %s)" % [t, _f.crashed])
	var stop_at: Vector3 = _f.s.pos
	t = 0.0
	while t < 20.0 and is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE:
		stop_at = _f.s.pos
		await _frames(1)
		t += 1.0 / 60.0
	_check(not _ended.is_empty() and bool(_ended[0]), "it rolls out and stops: a landing (stopped %.0f m past the touchdown point)" % (stop_at - thr_pt).dot(sdir))
	_check(_af.visible, "the airframe stands in its hangar again")
	_check(_p.carry == null and _p.global_position.distance_to(stop_at) < 15.0 and _p.global_position.y < stop_at.y + 1.0, "the pilot climbs out beside the jet")
	_check(not hub.is_flying(_p.player_id) and hub.ready_in(_af) > 0.0, "the ground crew's turnaround starts (%.0f s)" % hub.ready_in(_af))
	_check(not JetFlight.can_fly(_p, _af), "no take-off again until the crew is done")
	_check(get_viewport().get_camera_3d() == _p.camera, "the pilot's own view is back")
	_finish()


func _finish() -> void:
	if _log != null:
		_log.save()
	print("[jet] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[jet]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
