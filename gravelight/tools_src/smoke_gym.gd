extends Node
## T-357 (UPDATE 25 section 8) smoke: the Gun Feel Gym as a real match. Loads gravelight/maps/test_gym/test_gym.tscn,
## walks the stations (the spawn, the corridor, every pad's footstep surface read by the player's own classifier, the
## ledge, the pit and its ramp), shoots the 10 m target, and resets the five dummy zombies (a dead one comes back
## alive at its mark; the staggered one stays staggered).
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_gym.tscn [-- --feel=heavy]
## Prints "[gym] ..." lines and "[gym] RESULT PASS|FAIL".

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"

var _map: Node3D
var _p: Player
var _cfg: Dictionary
var _fails: PackedStringArray = []
var _shots: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GameState.god_mode = true
	_cfg = GLData.load_json("res://data/gravelight/test_gym.json")
	print("[gym] feel preset: %s" % GLFeel.current())
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	GLBus.weapon_fired.connect(func(_pid: int, _w: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void: _shots += 1)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[gym] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _release_all() -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire", &"ads", &"crouch", &"jump"]:
		Input.action_release(a)


func _place(pos: Vector3, yaw_deg: float) -> void:
	_release_all()
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", 0.0)
	_p.crouching = false
	_p.prone = false
	_p.set("_stamina", 4.0)
	await _frames(6)


func _station(id: String) -> Vector3:
	var a: Array = _cfg["stations"][id]
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _surface_under() -> String:
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var from: Vector3 = _p.global_position + Vector3.UP * 0.3
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.9, 1 | (1 << 8), [_p.get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	return _p._floor_surface(hit.get("collider") as Object) if not hit.is_empty() else "none"


func _run() -> void:
	await _frames(30)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	_check(_map.get("map_id") == &"test_gym", "the map is the gym")
	var sp: Array = _cfg["spawn"]["pos"]
	_check(Vector2(_p.global_position.x - float(sp[0]), _p.global_position.z - float(sp[2])).length() < 3.0, "the player spawns in the spawn hall (%.1f, %.1f)" % [_p.global_position.x, _p.global_position.z])
	_check(_p.is_on_floor(), "and stands on the floor")

	# ---- the corridor: 30 m, walked end to end at the walk speed
	await _place(Vector3(1.0, 0.05, 2.5), -90.0)
	Input.action_press(&"move_forward")
	await _frames(240)
	Input.action_release(&"move_forward")
	_check(_p.global_position.x > 15.0 and absf(_p.global_position.z - 2.5) < 1.4, "walks down the corridor (x %.1f, z %.1f after 4 s)" % [_p.global_position.x, _p.global_position.z])
	_release_all()

	# ---- every pad: the player's own footstep classifier reads the surface the pad names
	for s: Variant in _cfg["surfaces"]:
		var id: String = str((s as Dictionary)["id"])
		var pad: Node3D = _map.find_child("Pad_" + id, true, false) as Node3D
		if pad == null:
			_check(false, "pad " + id)
			continue
		await _place(pad.global_position + Vector3(0, 0.1, 0), 0.0)
		_check(_p.is_on_floor() and _surface_under() == id, "pad %s: standing on it reads '%s' (got '%s')" % [id, id, _surface_under()])

	# ---- the stations: stand at each, on the floor, not inside geometry
	for k: String in (_cfg["stations"] as Dictionary).keys():
		var at: Vector3 = _station(k)
		if k in ["pit", "ledge", "stairs", "wall_buys", "perks"]:
			continue
		await _place(at + Vector3(0, 0.1, 0), 0.0)
		_check(_p.is_on_floor() and absf(_p.global_position.y - at.y) < 0.4, "station %-10s: stands at y %.2f" % [k, _p.global_position.y])

	# ---- the ledge, the drop and the ramp out of the pit
	var pit: Dictionary = _cfg["pit"]
	await _place(Vector3((float(pit["x0"]) + float(pit["x1"])) * 0.5, 0.05, float(pit["z0"]) - 1.0), 0.0)
	_check(_p.is_on_floor(), "on the ledge strip north of the pit")
	_p.global_position = Vector3(45.0, 0.2, 9.0)   # over the hole
	_p.velocity = Vector3.ZERO
	await _frames(90)
	_check(_p.global_position.y < -6.0, "stepping off falls the full depth of the pit (y %.1f)" % _p.global_position.y)
	_p.rotation.y = deg_to_rad(90.0)   # face west: the ramp climbs toward the west edge
	_p.global_position = Vector3(52.5, -6.9, 15.8)
	_p.velocity = Vector3.ZERO
	await _frames(10)
	Input.action_press(&"move_forward")
	await _frames(300)
	Input.action_release(&"move_forward")
	_check(_p.global_position.y > -1.0, "the ramp takes the player out of the pit (y %.2f, x %.1f)" % [_p.global_position.y, _p.global_position.x])
	_release_all()

	# ---- the 10 m target shows the hits
	var t10: GymTarget = _map.find_child("Target_10", true, false) as GymTarget
	var lane: Dictionary = _cfg["lane"]
	var from: Vector3 = Vector3(float(lane["firing_x"]), 0.05, float(lane["firing_z"]))
	await _place(from, 0.0)
	var tpos: Vector3 = t10.global_position + Vector3(0, 0.95, 0)
	var eye: Vector3 = _p.camera.global_position
	var dx: float = tpos.x - eye.x
	var dz: float = tpos.z - eye.z
	_p.rotation.y = atan2(-dx, -dz)
	_p.set("_pitch", atan2(tpos.y - eye.y, Vector2(dx, dz).length()))
	_p.weapons.give_weapon(&"thompson")
	_p.weapons.current().refill()
	_p.weapons.set("_swap_t", 0.0)
	await _frames(40)
	var s0: int = _shots
	Input.action_press(&"ads")
	await _frames(30)
	for i: int in 6:
		Input.action_press(&"fire")
		await _frames(3)
		Input.action_release(&"fire")
		await _frames(8)
	_release_all()
	_check(_shots - s0 >= 3, "fired at the 10 m target (%d shots)" % (_shots - s0))
	_check(t10.hits >= 1, "the 10 m target shows its hits (%d)" % t10.hits)

	# ---- the dummies: five of them, alive at their marks; a killed one comes back; the staggered one stays staggered
	var dm: GymDummies = _map.find_child("Dummies", true, false) as GymDummies
	var waited: int = 0
	while waited < 900 and (dm.is_pending() or _alive_count(dm) < 5):
		await _frames(10)
		waited += 10
	_check(_alive_count(dm) == 5, "five dummy zombies stand ready (%d)" % _alive_count(dm))
	var marks: Array[Dictionary] = dm.marks()
	for m: Dictionary in marks:
		var z: Zombie = dm.dummy(str(m["id"]))
		var holds: bool = StringName(m["mode"]) in [&"idle", &"stagger"]   # the others walk at you as soon as they are up
		_check(z != null and z.is_active() and (not holds or z.global_position.distance_to(m["pos"]) < 2.0), "dummy %-8s (%s) is up%s" % [str(m["id"]), str(m["mode"]), " at its mark" if holds else ""])
	var staggered: int = 0
	for i: int in 30:
		await _frames(10)
		var zs: Zombie = dm.dummy("stagger")
		if zs != null and zs.state == Zombie.State.STAGGER:
			staggered += 1
	_check(staggered >= 20, "the staggered dummy stays staggered (%d of 30 samples)" % staggered)
	var idle: Zombie = dm.dummy("idle")
	var idle_at: Vector3 = idle.global_position
	await _frames(120)
	_check(idle.global_position.distance_to(idle_at) < 0.3, "the idle dummy does not move")
	var free1: Zombie = dm.dummy("free1")
	free1.take_damage(free1.hp + 1000.0, &"torso", &"m1911", 1)
	await _frames(30)
	_check(not free1.is_active(), "a dummy can be killed")
	t10.on_decor_shot(t10.get_node("BodyHit") as Area3D, t10.global_position, Vector3.FORWARD)
	dm.reset_all()
	_check(t10.hits == 0, "the reset wipes the target boards")
	waited = 0
	while waited < 900 and (dm.is_pending() or _alive_count(dm) < 5):
		await _frames(10)
		waited += 10
	_check(_alive_count(dm) == 5, "after the reset all five are back alive (%d)" % _alive_count(dm))
	var f2: Zombie = dm.dummy("free1")
	_check(f2 != null and f2.is_active() and f2.hp > 100.0, "the killed dummy is up again, alive, with its health")

	print("[gym] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _alive_count(dm: GymDummies) -> int:
	var n: int = 0
	for m: Dictionary in dm.marks():
		var z: Zombie = dm.dummy(str(m["id"]))
		if z != null and z.is_active():
			n += 1
	return n
