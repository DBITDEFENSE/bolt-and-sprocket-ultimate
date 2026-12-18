extends Node
## T-383 (UPDATE 28, the owner's list item 4: "today only the Inn deals its tonic machines to new places every match.
## The other maps should too."): every map with perk spots, loaded as a match loads it, headless, solo, silent.
## Per map: the layout dealt from the pinned seed; every dealt machine stands on its spot; the machines that are not
## dealt (Kaltenbrunn's three) did not move; then, seed after seed, until every candidate place has held a machine:
## the place's use point (BotBrain._front_of, where a player or a bot stands to use it) is reached on the navmesh from
## the player's spawn (every zone open), a standing player fits there, and a player there looking at the machine gets
## its use box first (nothing in between); and another seed is another layout (the machines move, the deal keeps
## perk_layout.json's rules). Prints "[tonics] ..." and "[tonics] RESULT: PASS/FAIL"; exit code 0/1.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_u28_tonic_places.tscn [-- --maps=map02,map04c]

const MAPS: Dictionary = {
	"map00": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
const SEED: int = 383
const MAX_SEEDS: int = 400
## A body standing at a use point: the world, barricades, doors, the map's edge (a zombie is not in the way).
const STAND_MASK: int = 1 | (1 << 5) | (1 << 8) | (1 << 10)

var _map: Node3D
var _fails: PackedStringArray = []
var _checks: int = 0
var _keys: Array = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_u28_tonics_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_u28_tonics_settings.cfg"
	GameState.bot_count = 0
	_keys = MAPS.keys()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			_keys = Array(a.substr(7).split(",", false))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	_checks += 1
	print("[tonics] %-110s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _run() -> void:
	for key: String in _keys:
		if MAPS.has(key):
			await _one(key, str(MAPS[key]))
	print("[tonics] %d checks, %d failed" % [_checks, _fails.size()])
	for f: String in _fails:
		print("[tonics]   failed: %s" % f)
	print("[tonics] RESULT: %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	get_tree().quit(0 if _fails.is_empty() else 1)


func _machine_of(tree: SceneTree, pid: String) -> PerkMachine:
	for n: Node in tree.get_nodes_in_group(&"perk_machines"):
		if n is PerkMachine and String((n as PerkMachine).perk_id) == pid and _map.is_ancestor_of(n):
			return n as PerkMachine
	return null


func _spot(tree: SceneTree, sid: String) -> PerkSpot:
	for n: Node in tree.get_nodes_in_group(&"perk_spots"):
		if n is PerkSpot and String((n as PerkSpot).spot_id) == sid and _map.is_ancestor_of(n):
			return n as PerkSpot
	return null


func _one(key: String, path: String) -> void:
	Campaign.reset()
	PerkLayout.forced_seed = SEED
	_map = (load(path) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(14)
	RoundManager.stop()
	GameState.god_mode = true
	var tree: SceneTree = get_tree()
	var pl: PerkLayout = PerkLayout.current(tree)
	_check(pl != null and pl.seed_value == SEED, "%s: the map deals its tonic machines from the match seed (%s)" % [key, str(pl.seed_value) if pl != null else "no layout"])
	if pl == null:
		await _close()
		return
	var rule_ids: Array = ((PerkLayout.rules().get("maps", {}) as Dictionary).get(key, {}) as Dictionary).get("perks", [])
	var spots: Array = pl.spot_rows()
	print("[tonics] %s deal %d: %s" % [key, pl.seed_value, pl.describe()])
	_check(pl.deal.size() == rule_ids.size() and spots.size() > pl.deal.size(), "%s: %d machines dealt onto %d candidate places (more places than machines)" % [key, pl.deal.size(), spots.size()])
	_check(PerkShuffle.valid(pl.deal, spots, pl.perk_rows(), PerkLayout.rules()), "%s: the deal keeps perk_layout.json's rules" % key)
	# the machines that are not dealt stay where they stand
	var fixed_at: Dictionary = {}
	for n: Node in tree.get_nodes_in_group(&"perk_machines"):
		var pm0: PerkMachine = n as PerkMachine
		if pm0 != null and _map.is_ancestor_of(pm0) and not pl.deal.has(String(pm0.perk_id)):
			fixed_at[String(pm0.perk_id)] = pm0.global_position
	var first: Dictionary = {}
	for pid: String in pl.deal.keys():
		first[pid] = _machine_of(tree, pid).global_position if _machine_of(tree, pid) != null else Vector3.INF
	var on_spot: int = 0
	for pid2: String in pl.deal.keys():
		var pm: PerkMachine = _machine_of(tree, pid2)
		var sp: PerkSpot = _spot(tree, pl.spot_of(StringName(pid2)))
		if pm != null and sp != null and sp.machine == pm and pm.global_position.distance_to(sp.stand_transform(pm.depth()).origin) < 0.02:
			on_spot += 1
	_check(on_spot == pl.deal.size(), "%s: every dealt machine stands on its place (%d of %d)" % [key, on_spot, pl.deal.size()])
	# another seed, another layout
	var seed_b: int = SEED + 1
	pl.reshuffle(seed_b)
	await _frames(2)
	var moved: int = 0
	for pid3: String in pl.deal.keys():
		var pm3: PerkMachine = _machine_of(tree, pid3)
		if pm3 != null and pm3.global_position.distance_to(first.get(pid3, Vector3.INF)) > 0.5:
			moved += 1
	_check(pl.seed_value == seed_b and moved >= 2, "%s: seed %d is another layout (%d of %d machines stand elsewhere)" % [key, seed_b, moved, pl.deal.size()])
	# every candidate place, with a machine on it
	var spawn: Vector3 = Vector3.INF
	var sp_node: Node3D = tree.get_first_node_in_group(&"player_spawns") as Node3D
	if sp_node != null:
		spawn = sp_node.global_position
	var p1: Node3D = _map.get_node_or_null("Player1") as Node3D
	if p1 != null:
		spawn = p1.global_position
	if key == "map00":
		# All layers include the Inn's doors, but the chapel is in the Deep.
		# Its shaft link only comes online after the shared well purchase.
		var well: NavigationLink3D = _map.get_node("TheDeep").climbs["well"]
		GameState.set_flag(&"deep_well")
		for i in 60:
			if well.enabled:
				break
			await get_tree().physics_frame
		await _frames(2)
		_check(well.enabled and well.bidirectional, "map00: the purchased rope well connects the surface and the galleries")
	var nav: RID = _map.get_world_3d().navigation_map
	var space: PhysicsDirectSpaceState3D = _map.get_world_3d().direct_space_state
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	var seen: Dictionary = {}
	var bad: PackedStringArray = []
	var s: int = SEED + 2
	while seen.size() < spots.size() and s < SEED + MAX_SEEDS:
		var d: Dictionary = PerkShuffle.assign(s, spots, pl.perk_rows(), PerkLayout.rules())
		var fresh: bool = false
		for pid4: String in d.keys():
			if not seen.has(str(d[pid4])):
				fresh = true
		if fresh:
			pl.apply(s)
			await _frames(2)
			for pid5: String in pl.deal.keys():
				var sid: String = str(pl.deal[pid5])
				if seen.has(sid):
					continue
				var pm5: PerkMachine = _machine_of(tree, pid5)
				if pm5 == null:
					continue
				seen[sid] = pid5
				var why: String = _legal(pm5, spawn, nav, space, cap)
				if why != "":
					bad.append("%s (%s, %s): %s" % [sid, pid5, String(_spot(tree, sid).zone_id), why])
		s += 1
	_check(seen.size() == spots.size(), "%s: every candidate place takes a machine on some seed (%d of %d, seeds %d..%d)" % [key, seen.size(), spots.size(), SEED + 2, s - 1])
	for b: String in bad:
		print("[tonics]   %s: %s" % [key, b])
	_check(bad.is_empty(), "%s: every place's use point is on the navmesh from the spawn, clear to stand on and in sight of the machine (%d bad)" % [key, bad.size()])
	var stayed: int = 0
	for fid: String in fixed_at.keys():
		var pmf: PerkMachine = _machine_of(tree, fid)
		if pmf != null and pmf.global_position.distance_to(fixed_at[fid]) < 0.01:
			stayed += 1
	_check(stayed == fixed_at.size(), "%s: the machines that are not dealt stayed where they stand (%d of %d: %s)" % [key, stayed, fixed_at.size(), ", ".join(PackedStringArray(fixed_at.keys()))])
	await _close()


## "" when the machine's use point is legal where it stands now, else why not.
func _legal(pm: PerkMachine, spawn: Vector3, nav: RID, space: PhysicsDirectSpaceState3D, cap: CapsuleShape3D) -> String:
	var front: Vector3 = BotBrain._front_of(pm)
	var on: Vector3 = NavigationServer3D.map_get_closest_point(nav, front)
	if Vector2(on.x - front.x, on.z - front.z).length() > 0.45 or absf(on.y - front.y) > 0.6:
		return "the use point %s is off the navmesh (nearest %s)" % [front, on]
	if spawn != Vector3.INF:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav, spawn, on, true, 0xFFFFFFFF)
		if path.is_empty() or path[path.size() - 1].distance_to(on) > 0.6:
			return "no path from the spawn to the use point %s (the path ends at %s; nearest navmesh %s)" % [front, path[path.size() - 1] if not path.is_empty() else Vector3.INF, on]
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = STAND_MASK
	q.transform = Transform3D(Basis.IDENTITY, front + Vector3(0, 0.95, 0))
	var hits: Array = space.intersect_shape(q, 4)
	for h: Dictionary in hits:
		var c: Node = h.get("collider") as Node
		if c != null and not pm.is_ancestor_of(c):
			return "a standing player at the use point overlaps %s" % c.get_path()
	var eye: Vector3 = front + Vector3(0, 1.62, 0)
	var aim: Vector3 = pm.global_transform * (pm.interact_offset + Vector3(0, 0.1, 0))
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + (aim - eye) * 1.5, 1 | (1 << 8) | Interactable.LAYER_INTERACTABLE)
	rq.collide_with_areas = true
	var hit: Dictionary = space.intersect_ray(rq)
	var hn: Node = hit.get("collider") as Node if not hit.is_empty() else null
	if hn == null or not pm.is_ancestor_of(hn):
		return "looking at it from the use point meets %s first" % (hn.get_path() if hn != null else "nothing")
	return ""


func _close() -> void:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()
	_map = null
	await _frames(6)
