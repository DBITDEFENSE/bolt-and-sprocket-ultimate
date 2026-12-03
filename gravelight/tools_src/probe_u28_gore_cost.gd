extends Node
## T-386: what the gore second pass costs on the CPU in a fight (docs/u28/t386_gore.md). Headless:
##   "$GODOT" --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_u28_gore_cost.tscn
## A floor of snow and boards, every mark ring full (the worst case: old marks reused), then 600 physics frames of a
## fight: four players' footfalls (with their own foot ray, as Player._footstep passes it) and teammates' without one,
## ten bloody walkers, 24 zombies' clip footfalls, a hit a frame, a pool every half second, the weapon in hand bloody
## and ageing. Prints the mean and the worst microseconds a frame for GoreFx's own work and for GunBlood, and the
## mesh count each gun's overlay adds while it is bloody.

var _world: Node3D


func _ready() -> void:
	ProfileSave.path = "user://_qa_probe_u28_gore_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_probe_u28_gore_settings.cfg"
	GLSettings.values["gore"] = "full"
	GLSettings.values["vfx_quality"] = "high"
	GameState.map_id = &"map00_crossroads"
	for ms: Node in Effects.find_children("*", "MoveSound", true, false):
		ms.set_process(false)   # it looks for the local player among "players"; this probe's stand-ins are bare nodes
	_run.call_deferred()


func _box(name: String, at: Vector3, size: Vector3, surface: String) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.set_meta("surface", surface)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	_world.add_child(body)
	body.global_position = at


func _run() -> void:
	_world = Node3D.new()
	add_child(_world)
	_box("Snow", Vector3(-20, -0.5, 0), Vector3(40, 1, 40), "snow")
	_box("Boards", Vector3(20, -0.5, 0), Vector3(40, 1, 40), "wood")
	_box("WallW", Vector3(4.5, 2.0, 0), Vector3(1, 4, 40), "stone")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var g: GoreFx = Effects.gore
	Effects.clear_marks()
	RoundManager.alive = 24
	# fill every ring
	for i: int in 3000:
		g.new_frame()
		var x: float = float(i % 70) * 0.5 - 17.0
		g.pool_under(Vector3(x, 0.5, float(i % 37) * 0.8 - 14.0))
		Effects.zombie_hit(Vector3(3.2, 1.2, float(i % 60) * 0.5 - 15.0), Vector3(-1, 0, 0), &"trench_gun", false)
	var players: Array[Node3D] = []
	for i: int in 4:
		var p: Node3D = Node3D.new()
		p.add_to_group(&"players")
		_world.add_child(p)
		players.append(p)
	var zs: Array[Node3D] = []
	for i: int in 24:
		var z: Node3D = Node3D.new()
		_world.add_child(z)
		zs.append(z)
		if i < 6:
			g.track(z, GoreFx.PRINT, 9)
	for i: int in 4:
		g.track(players[i], GoreFx.PRINT, 9)
	var gb: GunBlood = GunBlood.new()
	var c: Dictionary = (Effects.vfx["gore"]["weapon"] as Dictionary).duplicate()
	c["warm_frames"] = 0
	gb.setup(c)
	add_child(gb)
	var gun: Node3D = WeaponModels.build(&"m1_garand")
	add_child(gun)
	gb.dress(gun, &"m1_garand", GunBlood.GUN)
	gb.kill_at(Vector3(0, 1.6, -1), Vector3(0, 1.6, 0))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var total: float = 0.0
	var worst: int = 0
	var gb_total: float = 0.0
	var frames: int = 600
	for f: int in frames:
		await get_tree().physics_frame
		var t0: int = Time.get_ticks_usec()
		g._physics_process(1.0 / 60.0)
		# footfalls: each player about every 0.35 s, each zombie about every 0.45 s
		for i: int in 4:
			var p: Node3D = players[i]
			p.global_position = Vector3(-20.0 + 10.0 * float(i) + float(f % 40) * 0.4, 0.0, float(f % 30) * 0.4 - 6.0)
			if (f + i * 5) % 21 == 0:
				q.from = p.global_position + Vector3.UP * 0.3
				q.to = q.from + Vector3.DOWN * 0.9
				var hit: Dictionary = space.intersect_ray(q)
				g.footfall(p, p.global_position, Vector3.FORWARD, f & 1, "snow" if i < 2 else "wood", hit)
		for i: int in 24:
			if (f + i * 3) % 27 == 0:
				var z: Node3D = zs[i]
				z.global_position = Vector3(float(i) * 1.5 - 18.0, 0.0, float(f % 50) * 0.3 - 7.0)
				if g.tracked() > 0:
					g.footfall(z, z.global_position, Vector3.RIGHT, (f / 27) & 1)
		Effects.zombie_hit(Vector3(3.2, 1.2, float(f % 60) * 0.5 - 15.0), Vector3(-1, 0, 0), &"mp40", false)
		if f % 30 == 0:
			g.pool_under(Vector3(float(f % 70) * 0.5 - 17.0, 0.5, 2.0))
		var t1: int = Time.get_ticks_usec()
		gb.advance(1.0 / 60.0)
		if f % 10 == 0:
			gb.fired()
		var t2: int = Time.get_ticks_usec()
		total += float(t1 - t0)
		gb_total += float(t2 - t1)
		worst = maxi(worst, t1 - t0)
	print("[probe_u28_gore] GoreFx (footfalls, prints, pools, hits) mean %.1f us, worst %d us a frame over %d frames; marks live %d of %d" % [
		total / float(frames), worst, frames, g.live_total(), g._mm.instance_count])
	print("[probe_u28_gore] GunBlood mean %.2f us a frame; stats %s" % [gb_total / float(frames), str(g.stats)])
	var ids: Array = (GLData.table("weapons")["weapons"] as Dictionary).keys()
	ids.append_array((GLData.table("weapons")["melee"] as Dictionary).keys())
	var row: String = ""
	for id: Variant in ids:
		var m: Node3D = WeaponModels.build(StringName(str(id)))
		add_child(m)
		gb.dress(m, StringName(str(id)), GunBlood.GUN)
		row += "%s %d, " % [str(id), (gb._meshes[GunBlood.GUN] as Array).size()]
		m.queue_free()
	print("[probe_u28_gore] overlay meshes (extra draws while bloody): ", row)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit()
