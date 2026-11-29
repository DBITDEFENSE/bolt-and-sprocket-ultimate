extends Node
## T-295: the Duesenlaeufer on the real Map 0 (JetpackZombies, enemies.json "duesenlaeufer").
##   1. the controller is on Map 0; the spawn hook tags Gangers from from_round, capped, each with the pack on its back
##   2. outdoors (the Carters' Yard, the grounds): a pair of spots 7-11 m apart the hop accepts is found, and every
##      accepted landing is on the navmesh in an open zone
##   3. indoors (the taproom, the stable, upstairs, the cellars, the airfield's two hangars): no pair is ever accepted (the roof)
##   4. a tagged zombie raised in the yard with the player standing outdoors hops on its own, lands on or near them and
##      the slam hits them (the player in god mode: GLBus.player_damaged still counts the hit)
##   5. the same zombie and player inside the inn: it walks, never hops
##   6. shot in the air, it comes down dead
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jetpack_zombie.tscn

const OUT_ZONES: PackedStringArray = ["YARD", "GROUNDS"]
const IN_ZONES: PackedStringArray = ["TAPROOM", "STABLE", "UPSTAIRS", "CELLAR", "HALLE_EINS", "HALLE_ZWEI"]   # (the airfield's hangars: roofs 7 m up)

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _j: JetpackZombies
var _dir: ZombieDirector
var _hits: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_jetpack_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[jetpack] %-78s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_damaged(pid: int, _amount: float) -> void:
	if _p != null and pid == _p.player_id:
		_hits += 1


func _zone(id: String) -> ZoneVolume:
	for n: Node in get_tree().get_nodes_in_group(&"zone_volumes"):
		var zv: ZoneVolume = n as ZoneVolume
		if zv != null and String(zv.zone_id) == id:
			return zv
	return null


func _floor(at: Vector3) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0, Zombie.LAYER_WORLD)
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _on_nav(at: Vector3) -> bool:
	var c: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, at)
	return Vector2(c.x - at.x, c.z - at.z).length() < 0.4 and absf(c.y - at.y) < 0.6


## Walkable floor spots on a grid inside a zone volume (each floor of it: rays from the volume's top down).
func _spots(zv: ZoneVolume, step: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h: Vector3 = zv.size * 0.5
	var x: float = -h.x + 1.0
	while x <= h.x - 1.0:
		var z: float = -h.z + 1.0
		while z <= h.z - 1.0:
			var top: Vector3 = zv.global_position + Vector3(x, zv.size.y - 0.3, z)
			var f: Vector3 = _floor_from(top, zv.size.y + 0.5)
			if f != Vector3.INF and zv.contains(f + Vector3.UP * 0.2) and _on_nav(f):
				out.append(f)
			z += step
		x += step
	return out


func _floor_from(top: Vector3, depth: float) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * depth, Zombie.LAYER_WORLD)
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _roof_h(at: Vector3) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 40.0, Zombie.LAYER_WORLD | Zombie.LAYER_DOOR)
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(q)
	return ((hit["position"] as Vector3).y - at.y) if not hit.is_empty() else INF


func _raise(at: Vector3) -> Zombie:
	var before: Array[Zombie] = _dir.active_zombies()
	_dir.spawn_burst([at], 1)
	for z: Zombie in _dir.active_zombies():
		if not before.has(z):
			return z
	return null


## A tagged zombie, standing, chasing, at `at`.
func _jetpacker(at: Vector3) -> Zombie:
	var z: Zombie = _raise(at)
	if z == null:
		return null
	z.global_position = at + Vector3.UP * 0.05
	z._enter(Zombie.State.CHASE)
	_j.make(z)
	await _frames(4)
	return z


func _place(at: Vector3) -> void:
	_p.global_position = at + Vector3.UP * 0.05
	_p.velocity = Vector3.ZERO
	await _frames(6)


func _run() -> void:
	Campaign.reset()
	GLBus.player_damaged.connect(_on_damaged)
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	_dir = _map.get("director")
	RoundManager.stop()
	GameState.god_mode = true
	_j = JetpackZombies.of(get_tree())
	_check(_j != null, "the Duesenlaeufer's controller is on Map 0")
	if _j == null:
		_finish()
		return
	_j.cfg = _j.cfg.duplicate(true)
	_j.cfg["first_jump_s"] = 0.5
	for n: Node in get_tree().get_nodes_in_group(&"zone_volumes"):
		GameState.open_zone((n as ZoneVolume).zone_id)
	await _frames(3)
	await _spawn_hook()
	var pair: Array = await _outdoor_pairs()
	await _indoor_pairs()
	if pair.size() == 2:
		await _live_outdoors(pair[0], pair[1])
		await _shot_in_the_air(pair[0], pair[1])
	await _live_indoors()
	_finish()


# ---- 1. the spawn hook

func _spawn_hook() -> void:
	var yard: ZoneVolume = _zone("YARD")
	if yard == null:
		_check(false, "the YARD zone volume")
		return
	var at: Vector3 = _floor(yard.global_position + Vector3(0, 0, 0))
	var c: Dictionary = _j.cfg
	c["chance"] = 1.0
	RoundManager.current_round = int(c["from_round"]) - 1
	var t0: int = int(_j.counts["tagged"])
	_dir.spawn_burst([at], 1)
	var made: Array[Zombie] = []
	for z: Zombie in _dir.active_zombies():
		made.append(z)
		_j._on_enemy_spawned(&"ganger", z.get_instance_id())
	_check(int(_j.counts["tagged"]) == t0, "before round %d: no Duesenlaeufer (%d tagged)" % [int(c["from_round"]), int(_j.counts["tagged"]) - t0])
	RoundManager.current_round = int(c["from_round"])
	_dir.spawn_burst([at, at + Vector3(2, 0, 0), at + Vector3(0, 0, 2)], 3)
	for z2: Zombie in _dir.active_zombies():
		_j._on_enemy_spawned(&"ganger", z2.get_instance_id())
	var cap: int = JetpackZombies.cap_for(c, RoundManager.current_round)
	_check(_j.active_count() == cap, "round %d: tagged up to the cap (%d of %d)" % [RoundManager.current_round, _j.active_count(), cap])
	var with_pack: int = 0
	for zv: Variant in _j.packs.keys():
		var z3: Zombie = zv as Zombie
		var pack: Node3D = (_j.packs[z3] as Dictionary).get("pack") as Node3D
		if pack != null and is_instance_valid(pack) and pack.is_inside_tree():
			var local: Vector3 = z3.global_transform.affine_inverse() * pack.global_position
			if local.z > 0.05 and local.y > 0.8 and local.y < 1.7:
				with_pack += 1
	_check(with_pack == _j.active_count() and with_pack > 0, "each wears the pack on its back at chest height (%d)" % with_pack)
	_check(WorldArt.has(JetpackZombies.PACK_FOLDER), "the pack is the model (assets/ours/world/jetpack), not the greybox")
	_dir.kill_all(true)
	await _frames(20)
	c["chance"] = 0.0   # (no more tagging behind the scripted checks)
	RoundManager.current_round = 12


# ---- 2 / 3. where it may hop

func _try_pairs(spots: Array[Vector3], z: Zombie, want_ok: bool, max_tries: int) -> Array:
	var tries: int = 0
	var ok_pairs: int = 0
	var first: Array = []
	var bad_land: int = 0
	for a: Vector3 in spots:
		for b: Vector3 in spots:
			var dd: float = Vector2(a.x - b.x, a.z - b.z).length()
			if dd < 7.0 or dd > 11.0 or absf(a.y - b.y) > 0.5:
				continue
			z.global_position = a + Vector3.UP * 0.02
			var plan: Dictionary = _j.plan_hop(z, b, Vector3.ZERO)
			tries += 1
			if not plan.is_empty():
				ok_pairs += 1
				var land: Vector3 = plan["land"]
				var zn: StringName = ZoneVolume.zone_at(get_tree(), land + Vector3.UP * 0.2)
				if not _on_nav(land) or zn == &"" or not GameState.is_zone_open(zn):
					bad_land += 1
				if first.is_empty() and dd >= 9.0 and _roof_h(a) == INF and _roof_h(b) == INF and _roof_h((a + b) * 0.5) == INF:
					first = [a, b]   # (the live check's pair: open sky the whole way, so only the hop's own rules decide)
				if not want_ok and ok_pairs <= 3:
					print("[jetpack]   diag accepted %s -> %s: roof over the take-off %.1f m, over the landing %.1f m, zone %s" % [a, plan["land"],
						_roof_h(a), _roof_h(plan["land"]), ZoneVolume.zone_at(get_tree(), a + Vector3.UP * 0.2)])
				if want_ok and ok_pairs >= 6 and not first.is_empty():
					return [tries, ok_pairs, first, bad_land]
			if tries >= max_tries:
				return [tries, ok_pairs, first, bad_land]
	return [tries, ok_pairs, first, bad_land]


func _outdoor_pairs() -> Array:
	var z: Zombie = _raise(_floor(_zone("YARD").global_position))
	if z == null:
		_check(false, "a zombie to plan with")
		return []
	z._enter(Zombie.State.CHASE)
	z.external_push(Vector3.ZERO, 999.0)   # (held: only its position is used)
	var best: Array = []
	for zid: String in OUT_ZONES:
		var zv: ZoneVolume = _zone(zid)
		if zv == null:
			continue
		var r: Array = _try_pairs(_spots(zv, 2.0), z, true, 4000)
		_check(int(r[1]) > 0, "%s (outdoors): pairs 7-11 m apart the hop accepts (%d of %d tried)" % [zid, int(r[1]), int(r[0])])
		_check(int(r[3]) == 0, "%s: every accepted landing is on the navmesh in an open zone (%d off)" % [zid, int(r[3])])
		if best.is_empty() and not (r[2] as Array).is_empty() and zid == "YARD":
			best = r[2]
		if best.is_empty() and not (r[2] as Array).is_empty():
			best = r[2]
	z.kill_silently()
	await _frames(10)
	return best


func _indoor_pairs() -> void:
	var z: Zombie = _raise(_floor(_zone("YARD").global_position))
	if z == null:
		return
	z._enter(Zombie.State.CHASE)
	z.external_push(Vector3.ZERO, 999.0)
	for zid: String in IN_ZONES:
		var zv: ZoneVolume = _zone(zid)
		if zv == null:
			print("[jetpack]   (no zone %s)" % zid)
			continue
		var spots: Array[Vector3] = _spots(zv, 1.5)
		var r: Array = _try_pairs(spots, z, false, 3000)
		if int(r[0]) == 0:
			print("[jetpack]   %s: no pair 7-11 m apart on one floor (%d spots)" % [zid, spots.size()])
			continue
		_check(int(r[1]) == 0, "%s (indoors): no hop ever accepted (%d pairs tried)" % [zid, int(r[0])])
	z.kill_silently()
	await _frames(10)


# ---- 4. on its own, outdoors

func _live_outdoors(a: Vector3, b: Vector3) -> void:
	await _place(b)
	var z: Zombie = await _jetpacker(a)
	if z == null:
		_check(false, "a Duesenlaeufer raised in the yard")
		return
	z.target = _p
	_hits = 0
	var j0: int = int(_j.counts["jumps"])
	var s0: int = int(_j.counts["slams"])
	var landed_near: float = INF
	var log: PackedStringArray = []
	var hit_by_slam: bool = false
	var t: float = 0.0
	while t < 25.0 and int(_j.counts["slams"]) == s0:
		var h0: int = _hits
		await _frames(6)
		t += 0.1
		if t < 2.5:
			log.append("t %.1f dist %.1f state %s refused %s" % [t, z.global_position.distance_to(_p.global_position), z.state, _j.last_refusal])
		if int(_j.counts["slams"]) > s0:
			var off: Vector3 = z.global_position - _p.global_position
			landed_near = Vector2(off.x, off.z).length()
			hit_by_slam = _hits > h0
	if int(_j.counts["jumps"]) == j0:
		for ln: String in log:
			print("[jetpack]   diag " + ln)
	_check(int(_j.counts["jumps"]) > j0, "outdoors it hops on its own (after %.1f s)" % t)
	_check(landed_near < 2.2, "it lands on or near the player (%.2f m)" % landed_near)
	_check(hit_by_slam, "and the slam hits them")
	_dir.kill_all(true)
	await _frames(20)


# ---- 6. shot in the air

func _shot_in_the_air(a: Vector3, b: Vector3) -> void:
	await _place(b)
	var z: Zombie = await _jetpacker(a)
	if z == null:
		return
	z.target = _p
	var d: Dictionary = _j.packs[z]
	var plan: Dictionary = {}
	for k: int in 10:
		z.global_position = a + Vector3.UP * 0.02
		plan = _j.plan_hop(z, b, Vector3.ZERO)
		if not plan.is_empty():
			break
	if plan.is_empty():
		print("[jetpack]   diag shoot: zombie %s state %s player %s land %s" % [z.global_position, z.state, b, _j.landing_spot(z, b)])
		_check(false, "a hop to shoot down")
		return
	_j.start_windup(z, d, plan)
	_j.launch(z, d)
	await _frames(12)
	var c0: int = int(_j.counts["crashes"])
	z.take_damage(25.0, &"torso", &"m1_garand", _p.player_id, &"bullet")
	await _frames(6)
	_check(int(_j.counts["crashes"]) == c0 + 1 and not z.is_active(), "shot in the air: the pack fails and it comes down dead")
	_dir.kill_all(true)
	await _frames(20)


# ---- 5. indoors it walks

func _live_indoors() -> void:
	var zv: ZoneVolume = _zone("TAPROOM")
	if zv == null:
		return
	var spots: Array[Vector3] = _spots(zv, 1.5)
	var pair: Array = []
	for a: Vector3 in spots:
		for b: Vector3 in spots:
			var dd: float = Vector2(a.x - b.x, a.z - b.z).length()
			if dd >= 6.0 and dd <= 10.0 and absf(a.y - b.y) < 0.3:
				pair = [a, b]
				break
		if not pair.is_empty():
			break
	if pair.is_empty():
		print("[jetpack]   (no taproom pair 6-10 m apart)")
		return
	await _place(pair[1])
	var z: Zombie = await _jetpacker(pair[0])
	if z == null:
		return
	z.target = _p
	var j0: int = int(_j.counts["jumps"])
	var r0: int = int(_j.counts["refused_roof"])
	var t: float = 0.0
	while t < 10.0:
		await _frames(6)
		t += 0.1
	_check(int(_j.counts["jumps"]) == j0, "inside the inn it never hops (%d refusals for the roof)" % (int(_j.counts["refused_roof"]) - r0))
	_dir.kill_all(true)
	await _frames(10)


func _finish() -> void:
	print("[jetpack] counts %s" % str(_j.counts if _j != null else {}))
	print("[jetpack] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[jetpack]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
