extends Node
## T-355 (UPDATE 25 section 6): the shove headless. A small floor of its own: a shove on the flat (distance, stagger,
## no Scrip per hit), a resisted type (Glasshide: a short push, no stagger), an immune boss (a real Foreman: nothing).
## Then each authored shove gap on Totenhafen (map02: the quay parapet, pier 1, pier 2) and the Kranich (map04b: the
## wing walk, the wingtip): a zombie shoved out through it goes over the rail, falls, dies for the shover (the normal
## kill pay) and is never put back in the round alive below the map; test_map02_edges' stage kerbs still hold.
## The Gun Feel Gym (T-357's test_gym): the idle dummy (Zombie.hold_still) takes a shove, and a dummy shoved into the
## pit (7 m, no rail) dies for the shover. The gym's pit proves nothing about the railed quay and wing: those follow.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_shove.tscn

const MAPS: Dictionary = {"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn", "map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn"}

var _fails: PackedStringArray = []
var _notes: PackedStringArray = []
var _host: Node3D


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile_shove.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print("[shove] %-70s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _box(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	body.global_position = (a + b) * 0.5


func _zombie(parent: Node3D, at: Vector3, id: String = "ganger") -> Zombie:
	var sp: ZombieSpawn = ZombieSpawn.new()
	sp.kind = &"ground"
	parent.add_child(sp)
	var z: Zombie = Zombie.new()
	parent.add_child(z)
	z.activate({"enemy_id": id, "tier": "walk", "health": 3000.0, "variant": "soldier"}, sp, null)
	z.global_position = at
	z._react_len = 30.0
	z._enter(Zombie.State.STAGGER)   # (stands still: there is no navmesh on the test floor)
	return z


func _run() -> void:
	GameState.player_ids = [1]
	Economy.reset([1])
	GameState.phase = GameState.Phase.PLAYING
	RoundManager.current_round = 5
	await _flat()
	await _gym()
	for m: String in ["map02", "map04b"]:
		await _ledges(m)
	for n: String in _notes:
		print("[shove] " + n)
	print("RESULT smoke_shove %s (%d checks failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _flat() -> void:
	_host = Node3D.new()
	add_child(_host)
	_box(_host, Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = Player.new()
	p.player_id = 1
	p.bot_driven = true
	_host.add_child(p)
	await _frames(3)
	var z: Zombie = _zombie(_host, Vector3(0, 0, -1.2))
	z._enter(Zombie.State.CHASE)
	z._react_len = 0.0
	var g: Zombie = _zombie(_host, Vector3(4, 0, -1.2), "glasshide")
	g._enter(Zombie.State.CHASE)
	var f: Foreman = Foreman.new()
	_host.add_child(f)
	f.global_position = Vector3(-4, 0, -1.2)
	f.set_physics_process(false)
	f.state = Zombie.State.CHASE   # (on its feet for the test: the Foreman's own encounter is not running)
	await _frames(3)
	var scrip0: int = Economy.get_scrip(1)
	var z0: Vector3 = z.global_position
	var shoved: bool = z.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 15.0)
	await _frames(30)
	var d: float = Vector2(z.global_position.x - z0.x, z.global_position.z - z0.z).length()
	_notes.append("flat: pushed %.2f m, state %s, hp %.0f" % [d, Zombie.State.keys()[z.state], z.hp])
	_check(shoved and absf(d - 1.5) < 0.15, "a shove on the flat: about 1.5 m (%.2f)" % d)
	_check(z.state == Zombie.State.STAGGER, "and staggered")
	_check(Economy.get_scrip(1) == scrip0, "no Scrip per hit")
	var g0: Vector3 = g.global_position
	g.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 0.0)
	await _frames(30)
	var dg: float = Vector2(g.global_position.x - g0.x, g.global_position.z - g0.z).length()
	_check(dg < 0.8 and dg > 0.2 and g.state != Zombie.State.STAGGER, "a resisted Glasshide: a short push, no stagger (%.2f m)" % dg)
	var f0: Vector3 = f.global_position
	var fhp: float = f.hp
	var fr: bool = f.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 15.0)
	await _frames(20)
	_check(not fr and f.hp == fhp and f.global_position.distance_to(f0) < 0.05, "an immune boss (the Foreman): nothing")
	_host.queue_free()
	await _frames(2)


func _spawn_at(at: Vector3) -> ZombieSpawn:
	var sp: ZombieSpawn = ZombieSpawn.new()
	sp.kind = &"ground"
	_host.add_child(sp)
	sp.global_position = at
	return sp


func _ledges(which: String) -> void:
	var map: Node3D = (load(MAPS[which]) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(20)
	GameState.god_mode = true
	var dir: ZombieDirector = get_tree().get_first_node_in_group(&"director") as ZombieDirector
	if dir != null:
		dir.set_physics_process(false)
		for zz: Zombie in dir.active_zombies():
			zz.kill_silently()
	var mr: MapRoot = map as MapRoot
	var p: Player = mr.player if mr != null else null
	_check(p != null, "%s: the map's player" % which)
	if p == null:
		return
	var rows: Array = CloseQuarters.ledges_for(GameState.map_id)
	_check(rows.size() >= 2, "%s: at least two authored shove gaps (%d)" % [which, rows.size()])
	Zombie.recycled_why.clear()
	for o: Variant in rows:
		var r: Dictionary = o
		var a: Vector2 = CloseQuarters._v2(r["a"])
		var b: Vector2 = CloseQuarters._v2(r["b"])
		var nrm: Vector2 = CloseQuarters._v2(r["normal"]).normalized()
		var mid: Vector2 = a.lerp(b, 0.5)
		var y: float = float(r["y"])
		var zpos: Vector3 = Vector3(mid.x - nrm.x * 0.7, y + 0.05, mid.y - nrm.y * 0.7)
		var z: Zombie = _zombie(map, zpos)
		p.global_position = Vector3(mid.x - nrm.x * 1.9, y + 0.05, mid.y - nrm.y * 1.9)
		p.rotation.y = atan2(-nrm.x, -nrm.y)
		await _frames(3)
		var scrip0: int = Economy.get_scrip(1)
		z.shove(p, Vector3(nrm.x, 0, nrm.y), 1.5, 1.2, 0.0)
		var died: bool = false
		var t: int = 0
		while t < 240:
			await get_tree().physics_frame
			t += 1
			if z.state == Zombie.State.DEAD:
				died = true
				break
		var paid: int = Economy.get_scrip(1) - scrip0
		var want: int = Economy.kill_value(&"torso", false, GLData.table("economy"))
		_notes.append("%s %s: %s after %d ticks at y %.2f (from %.2f), paid %d" % [which, r["name"], "dead" if died else Zombie.State.keys()[z.state], t, z.global_position.y, y, paid])
		_check(died, "%s %s: over the rail, a fall, dead" % [which, r["name"]])
		_check(paid == want, "%s %s: the shover is paid the normal kill (%d)" % [which, r["name"], want])
		await _frames(30)
		_check(z.global_position.y < y - 1.0, "%s %s: the body went on falling (%.2f)" % [which, r["name"], z.global_position.y])
	_check(int(Zombie.recycled_why.get(&"fell", 0)) == 0, "%s: nobody put back in the round from below the map" % which)
	# a flat shove elsewhere on the rail (outside the gap) is held by it
	if which == "map02":
		var zr: Zombie = _zombie(map, Vector3(5.0, 0.05, 0.7))
		p.global_position = Vector3(5.0, 0.05, 2.0)
		await _frames(3)
		zr.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 0.0)
		await _frames(90)
		_check(zr.state != Zombie.State.DEAD and zr.global_position.z > -0.2, "map02: the parapet outside the gap still holds (z %.2f)" % zr.global_position.z)
	map.queue_free()
	get_tree().current_scene = self
	await _frames(5)


const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"


func _gym() -> void:
	var map: Node3D = (load(GYM) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	var g: GymDummies = null
	for i: int in 900:
		await get_tree().physics_frame
		g = get_tree().get_first_node_in_group(GymDummies.GROUP) as GymDummies
		if g != null and not g.is_pending() and g.dummy("idle") != null and g.dummy("free1") != null and g.dummy("idle").hold_still 				and g.dummy("free1").state == Zombie.State.CHASE:
			break   # (risen and on their feet)
	_check(g != null and g.dummy("idle") != null, "gym: the dummies are up")
	var p: Player = (map as MapRoot).player if map is MapRoot else null
	if g == null or p == null or g.dummy("idle") == null:
		map.queue_free()
		get_tree().current_scene = self
		return
	var idle: Zombie = g.dummy("idle")
	_check(idle.hold_still and idle.is_physics_processing(), "gym: the idle dummy stands still with its physics on (hold_still)")
	var at: Vector3 = idle.global_position
	p.global_position = at + Vector3(0, 0.05, 1.3)
	p.rotation.y = 0.0
	await _frames(3)
	idle.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 0.0)
	await _frames(40)
	var d: float = Vector2(idle.global_position.x - at.x, idle.global_position.z - at.z).length()
	_check(absf(d - 1.5) < 0.2, "gym: the idle dummy takes the shove (%.2f m)" % d)
	await _frames(90)
	_check(Vector2(idle.global_position.x - at.x, idle.global_position.z - at.z).length() < d + 0.3, "gym: and stays where it was shoved (no chase)")
	var pit: Dictionary = (GLData.load_json("res://data/gravelight/test_gym.json") as Dictionary)["pit"]
	var edge_z: float = float(pit["z1"])
	var mid_x: float = (float(pit["x0"]) + float(pit["x1"])) * 0.5
	var f: Zombie = g.dummy("free1")
	f.hold_still = true
	f.global_position = Vector3(mid_x, 0.05, edge_z + 0.6)
	p.global_position = Vector3(mid_x, 0.05, edge_z + 1.9)
	await _frames(5)
	var scrip0: int = Economy.get_scrip(p.player_id)
	f.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 0.0)
	var died: bool = false
	for i2: int in 200:
		await get_tree().physics_frame
		if f.state == Zombie.State.DEAD:
			died = true
			break
	_check(died, "gym: a dummy shoved into the pit dies (y %.2f)" % f.global_position.y)
	_check(Economy.get_scrip(p.player_id) - scrip0 == Economy.kill_value(&"torso", false, GLData.table("economy")), "gym: the shover is paid the normal kill")
	# the dolphin dive's landing knock (Player.dive_knock_hook -> CloseQuarters.dive_knock): a real dive along a row of
	# three standing dummies (hold_still); the ones within dive_knock.radius_m of the belly landing are knocked back
	var row: Array[Zombie] = []
	for n: String in ["idle", "walker", "free2"]:
		var dz: Zombie = g.dummy(n)
		if dz != null and dz.is_active():
			dz.hold_still = true
			row.append(dz)
	var base: Vector3 = Vector3(12.0, 0.05, 22.0)
	p.global_position = base
	p.rotation.y = 0.0
	for i3: int in row.size():
		row[i3].global_position = base + Vector3(0.3 * float(i3 % 2), 0.0, -2.6 - 1.1 * float(i3))
		row[i3]._react_clip = ""
		row[i3]._enter(Zombie.State.CHASE)
	await _frames(10)
	var dived: bool = p.try_dive(Vector3(0, 0, -1), float(GLData.table("player")["sprint_speed"]))
	var knocked: int = 0
	for i4: int in 150:
		await get_tree().physics_frame
		if not p.diving and i4 > 10:
			break
	await _frames(3)
	for dz2: Zombie in row:
		if dz2.state == Zombie.State.STAGGER:
			knocked += 1
	_notes.append("gym dive: took off %s, landed at %s, %d of %d dummies knocked" % [dived, p.global_position, knocked, row.size()])
	_check(dived and knocked >= 1, "gym: a dive's belly landing knocks the dummies there back (dive_knock_hook)")
	map.queue_free()
	get_tree().current_scene = self
	await _frames(5)
