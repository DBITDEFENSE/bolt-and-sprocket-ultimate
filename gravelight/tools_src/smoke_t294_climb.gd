extends Node
## T-294 on Map 0's real fences: with Marathon Malt / Skyhook Sekt the yard's 2.3 m fence is climbed over into the
## grounds only while the grounds are open; without a movement perk it never is; the grounds' boundary fences (the
## map's edge) never are; every spot a perk climb lands on is on the baked navmesh. Headless, silent.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_t294_climb.tscn

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player


func _ready() -> void:
	ProfileSave.path = "user://_qa_t294_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[t294-climb] %-66s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_nav(pos: Vector3, tol: float = 1.2) -> bool:
	var near: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, pos)
	return Vector2(near.x - pos.x, near.z - pos.z).length() < tol and absf(near.y - pos.y) < 1.0


## Stand at `pos` facing `dir` (horizontal) and ask the mantle probe what a jump would do.
func _probe(pos: Vector3, dir: Vector3) -> Dictionary:
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = atan2(-dir.x, -dir.z)
	await _frames(4)
	return _p.probe_mantle()


func _run() -> void:
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	_p.pk_test = true
	var pid: int = _p.player_id
	GameState.open_zone(&"YARD")
	var grounds_open: bool = GameState.is_zone_open(&"GROUNDS")
	GameState.open_zones.erase(&"GROUNDS")

	# the yard's east fence at x 34 (z 34..40.2): inside the yard at x 33.4, facing east
	var yard_in: Vector3 = Vector3(33.35, 0.02, 37.0)
	var there: StringName = ZoneVolume.zone_at(get_tree(), Vector3(35.4, 0.2, 37.0))
	print("[t294-climb] zone here %s, beyond the east fence %s (grounds open at start: %s)" % [ZoneVolume.zone_at(get_tree(), yard_in + Vector3.UP * 0.2), there, grounds_open])
	var plan: Dictionary = await _probe(yard_in, Vector3.RIGHT)
	_check(plan.is_empty(), "no perk: the yard fence is not climbed")
	PerkManager.grant(pid, &"marathon_malt", true)
	plan = await _probe(yard_in, Vector3.RIGHT)
	_check(plan.is_empty(), "Marathon Malt, grounds shut: the fence is not climbed (no paid door skipped)")
	GameState.open_zone(&"GROUNDS")
	plan = await _probe(yard_in, Vector3.RIGHT)
	_check(not plan.is_empty() and bool(plan.get("vault", false)), "Marathon Malt, grounds open: over the yard fence")
	if not plan.is_empty():
		var land: Vector3 = (plan["points"] as PackedVector3Array)[2]
		_check(land.x > 34.2 and _on_nav(land), "lands beyond the fence on the navmesh (%s)" % str(land))
		# the real climb, end to end
		_p.global_position = yard_in
		_p.velocity = Vector3.ZERO
		_p.rotation.y = atan2(-1.0, 0.0)
		await _frames(3)
		_p.call("_try_mantle")
		var n: int = 0
		while _p.mantling and n < 240:
			await _frames(1)
			n += 1
		await _frames(10)
		_check(not _p.mantling and _p.global_position.x > 34.2, "the climb ends on the far side (x %.2f, %d ticks)" % [_p.global_position.x, n])
		_check(_p.global_position.y < 0.6, "on the ground (y %.2f)" % _p.global_position.y)

	# every boundary fence segment on the edge line: walk along them and probe from the inside
	var edge_hits: int = 0
	var edge_tries: int = 0
	PerkManager.grant(pid, &"skyhook_sekt", true)
	for n2: Node in _map.find_children("*", "StaticBody3D", true, false):
		var sb: StaticBody3D = n2 as StaticBody3D
		if sb.collision_layer != (1 << 10) or sb.get_child_count() == 0:
			continue                                 # the edge-only bodies are the map's boundary
		var cs: CollisionShape3D = sb.get_child(0) as CollisionShape3D
		var bs: BoxShape3D = cs.shape as BoxShape3D if cs != null else null
		if bs == null or bs.size.y < 1.5 or minf(bs.size.x, bs.size.z) > 0.5:
			continue                                 # a fence or the edge wall: tall and thin
		var c: Vector3 = sb.global_position
		var along_x: bool = bs.size.x > bs.size.z
		for side: float in [-1.0, 1.0]:
			var off: Vector3 = (Vector3(0, 0, side) if along_x else Vector3(side, 0, 0)) * (0.7 + minf(bs.size.x, bs.size.z) * 0.5)
			var at: Vector3 = Vector3(c.x, 0.02, c.z) + off
			if not _on_nav(at, 0.3):
				continue                             # only from where a player can stand
			edge_tries += 1
			var pl: Dictionary = await _probe(at, -off.normalized())
			if not pl.is_empty():
				edge_hits += 1
				print("[t294-climb]   boundary climbed at %s -> %s" % [str(at), str((pl["points"] as PackedVector3Array)[2])])
	print("[t294-climb] boundary probes %d" % edge_tries)
	_check(edge_tries > 0, "boundary fences were probed")
	_check(edge_hits == 0, "Skyhook never climbs a boundary fence (%d of %d)" % [edge_hits, edge_tries])

	PerkManager.remove(pid, &"marathon_malt")
	PerkManager.remove(pid, &"skyhook_sekt")
	print("[t294-climb] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
