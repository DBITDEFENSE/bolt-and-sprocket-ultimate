extends Node
## UPDATE 29 (T-394): do bodies catch on a flak emplacement? Map 0's navmesh does not know the emplacements (the
## map was not regenerated), so a path may run straight through one. For the emplacement --gun=<id> (default inn) a
## zombie is raised 9 m on one side with the player 9 m on the other, the line between them passing the centre at
## each of --offsets (metres, default 0,0.3,0.8,1.6), along both axes; first the same walk on open ground beside it.
## Printed per walk: the seconds to reach the player, the longest stall (the most seconds without half a metre made)
## and whether the zombie was recycled as stuck on the way.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_flak_walk.tscn [-- --gun=inn --offsets=0,0.5]

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const DT: float = 1.0 / 60.0   # literal-ok: the physics tick
const REACH: float = 9.0   # literal-ok: metres either side of the centre
const LIMIT_S: float = 60.0   # literal-ok: seconds a walk may take

var _map: Node3D
var _p: Player
var _hits: int = 0
var _gun: String = "inn"
var _offsets: PackedFloat32Array = [0.0, 0.3, 0.8, 1.6]


func _ready() -> void:
	ProfileSave.path = "user://_qa_flak_walk_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--gun="):
			_gun = a.trim_prefix("--gun=")
		elif a.begins_with("--offsets="):
			_offsets = PackedFloat32Array()
			for s: String in a.trim_prefix("--offsets=").split(","):
				_offsets.append(float(s))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _on_damaged(pid: int, _amount: float) -> void:
	if _p != null and pid == _p.player_id:
		_hits += 1


func _nav_gap(pos: Vector3) -> float:
	var near: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, pos)
	return Vector2(pos.x - near.x, pos.z - near.z).length()


## An end that lies up to PULL_M beyond the navmesh's edge is pulled onto it and the walk says by how much (the east
## emplacement stands in a corner of its field: 9 m east or north of it is beyond the fence. Before Map 0's second
## navmesh was rebaked those ends lay on stray navmesh out there and the walks ran through the fence line's far side).
const PULL_M: float = 5.0   # literal-ok: metres an end may be pulled

func _walk(label: String, a: Vector3, b: Vector3) -> void:
	var pulled: float = maxf(_nav_gap(a), _nav_gap(b))
	if pulled > PULL_M:
		print("[flakwalk] %-34s skipped (an end is %.1f m off the navmesh)" % [label, pulled])
		return
	if pulled > 0.5:   # literal-ok: on the navmesh
		var m: RID = _p.get_world_3d().navigation_map
		a = NavigationServer3D.map_get_closest_point(m, a)
		b = NavigationServer3D.map_get_closest_point(m, b)
		label = "%s (an end pulled %.1f m)" % [label, pulled]
	var dir: ZombieDirector = _map.get("director")
	dir.kill_all(true)
	await _frames(20)
	_p.global_position = a + Vector3(0.0, 0.05, 0.0)   # literal-ok: a hair over the floor
	_p.velocity = Vector3.ZERO
	await _frames(3)
	_hits = 0
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([b], 1)
	var z: Zombie = null
	for zz: Zombie in dir.active_zombies():
		if not before.has(zz):
			z = zz
	if z == null:
		print("[flakwalk] %-34s no zombie rose" % label)
		return
	var n: int = 0
	var mark: Vector3 = z.global_position
	var mark_n: int = 0
	var stall_n: int = 0
	var jumped: bool = false
	var last: Vector3 = z.global_position
	while _hits == 0 and n < int(LIMIT_S / DT):
		await get_tree().physics_frame
		n += 1
		if not is_instance_valid(z) or not z.is_active():
			jumped = true
			break
		if z.global_position.distance_to(last) > 3.0:   # literal-ok: a recycle moves it to a spawn in one frame
			jumped = true
		last = z.global_position
		if z.global_position.distance_to(mark) >= 0.5:   # literal-ok: half a metre of progress
			mark = z.global_position
			mark_n = n
		elif z.global_position.distance_to(_p.global_position) > 2.5:   # literal-ok: not yet at the player
			stall_n = maxi(stall_n, n - mark_n)
	print("[flakwalk] %-54s %s in %4.1f s, longest stall %4.1f s%s" % [label, "reached" if _hits > 0 else "NOT REACHED", float(n) * DT, float(stall_n) * DT, ", RECYCLED on the way" if jumped else ""])


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	GameState.god_mode = true
	GLBus.player_damaged.connect(_on_damaged)
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(120)
	_p = _map.get_node("Player1") as Player
	_p.set_process_unhandled_input(false)
	RoundManager.stop()
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	GLConsole.run("open_doors")
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	var fl: FlakLine = FlakLine.find(get_tree())
	var g: FlakEmplacement = fl.gun_by_id(_gun) if fl != null else null
	if g == null:
		print("[flakwalk] RESULT: no emplacement '%s'" % _gun)
		get_tree().quit(1)
		return
	var c: Vector3 = g.global_position
	var front: Vector3 = g.front()
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	print("[flakwalk] %s at %s; avoidance obstacles %d" % [_gun, str(c), g.find_children("*", "NavigationObstacle3D", true, false).size()])
	# the same walk on open ground beside it
	for far: Vector3 in [side * 22.0, -side * 22.0, front * 22.0]:   # literal-ok: clear of the ring
		if _nav_gap(c + far + side * REACH) < 0.5 and _nav_gap(c + far - side * REACH) < 0.5:   # literal-ok: on the navmesh
			await _walk("open ground", c + far + side * REACH, c + far - side * REACH)
			break
	for axis_i: int in 2:
		var axis: Vector3 = side if axis_i == 0 else front
		var perp: Vector3 = front if axis_i == 0 else side
		for off: float in _offsets:
			await _walk("%s axis, %.1f m off the centre" % ["side" if axis_i == 0 else "front", off], c + axis * REACH + perp * off, c - axis * REACH + perp * off)
	print("[flakwalk] RESULT: done")
	get_tree().quit(0)
