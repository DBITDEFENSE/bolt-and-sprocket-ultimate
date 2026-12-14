extends Node
## T-295: Map 0's airfield (MapAirfieldGen) on the real map. The west gate opens the firebreak, the field and hangar
## one; both hangars are indoor zones (no roam) with a roof over them (a ray up hits it; out on the field it hits
## nothing); the runway is long and clear at wing height; the field has its own navmesh joined to the map's (a path
## from the taproom reaches every part and the jet); hangar two's door wants the field generator; the five parts are
## taken through the real Use (held interact, Player._probe_interactable) and fitted to the Ho 229, which then says it
## can fly; the dead walk out of the woods onto the field and reach a player there.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_airfield.tscn

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _hits: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_airfield_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[airfield] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_damaged(pid: int, _amount: float) -> void:
	if _p != null and pid == _p.player_id:
		_hits += 1


func _place(at: Vector3, look_at: Vector3) -> void:
	Input.action_release(&"interact")
	_p.global_position = at + Vector3(0, 0.05, 0)
	_p.velocity = Vector3.ZERO
	var d: Vector3 = look_at - at
	_p.rotation.y = atan2(-d.x, -d.z)
	await _frames(3)
	var eye: Vector3 = _p.camera.global_position
	var dd: Vector3 = look_at - eye
	_p.set_look_pitch(atan2(dd.y, Vector2(dd.x, dd.z).length()))
	await _frames(3)


## Holds the real interact action until `done` holds (or `max_s`). True when it did.
func _hold_use(done: Callable, max_s: float) -> bool:
	Input.action_press(&"interact")
	var t: float = 0.0
	while t < max_s and not bool(done.call()):
		await _frames(6)
		t += 0.1
	Input.action_release(&"interact")
	await _frames(3)
	return bool(done.call())


func _path_end_gap(from: Vector3, to: Vector3) -> float:
	var m: RID = _p.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(m, from, to, true)
	if path.is_empty():
		return INF
	var e: Vector3 = path[path.size() - 1]
	return Vector2(e.x - to.x, e.z - to.z).length()


func _ray(a: Vector3, b: Vector3, mask: int = 1) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, mask)
	q.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_ray(q)


func _run() -> void:
	Campaign.reset()
	GLBus.player_damaged.connect(_on_damaged)
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(20)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	var gp: Node = _map.get_node("Gameplay")
	var gate: Node = gp.get_node_or_null("Door_Airfield")
	var hd: Node = gp.get_node_or_null("Door_Hangar2")
	var jet: Ho229Airframe = gp.get_node_or_null("Ho229") as Ho229Airframe
	var gen: AirfieldGenerator = gp.get_node_or_null("AirfieldGenerator") as AirfieldGenerator
	_check(gate != null and hd != null and jet != null and gen != null, "the gate, hangar two's door, the Ho 229 and the generator are in the scene")
	if gate == null or hd == null or jet == null or gen == null:
		_finish()
		return
	# ---- zones and the gate
	_check(not GameState.is_zone_open(&"SCHNEISE") and not GameState.is_zone_open(&"FLUGFELD") and not GameState.is_zone_open(&"HALLE_EINS"),
		"the firebreak, the field and hangar one are shut at the start")
	_check(int(gate.get("cost")) == MapAirfieldGen.GATE_COST and int(hd.get("cost")) == MapAirfieldGen.H2_DOOR_COST, "the gate costs %d, hangar two's door %d" % [int(gate.get("cost")), int(hd.get("cost"))])
	GameState.open_zone(&"GROUNDS")
	Economy.award(_p.player_id, 20000)
	var gate_xf: Vector3 = (gate as Node3D).global_position
	await _place(gate_xf + Vector3(2.2, 0, 0), gate_xf + Vector3(0, 1.2, 0))
	var bought: bool = await _hold_use(func() -> bool: return GameState.is_zone_open(&"FLUGFELD"), 4.0)
	_check(bought and GameState.is_zone_open(&"SCHNEISE") and GameState.is_zone_open(&"HALLE_EINS"),
		"holding Use at the west gate buys it: the firebreak, the field and hangar one open")
	_check(not GameState.is_zone_open(&"HALLE_ZWEI"), "hangar two stays shut")
	# ---- indoor / outdoor
	for hz: Array in [[&"HALLE_EINS", MapAirfieldGen.HANGAR_1], [&"HALLE_ZWEI", MapAirfieldGen.HANGAR_2]]:
		var c: Vector2 = (hz[1] as Rect2).get_center()
		var inside: Vector3 = Vector3(c.x + 6.0, 1.0, c.y + 4.0)
		_check(ZoneVolume.zone_at(get_tree(), inside) == hz[0] and not ZoneVolume.roam_at(get_tree(), inside), "%s: an indoor zone (no roam) inside its walls" % hz[0])
		var up: Dictionary = _ray(inside, inside + Vector3(0, 12, 0))
		_check(not up.is_empty() and (up["position"] as Vector3).y > 6.5 and (up["position"] as Vector3).y < 8.0, "%s: a roof over it (ray up hits at %.1f m)" % [hz[0], (up["position"] as Vector3).y if not up.is_empty() else -1.0])
	var open_pt: Vector3 = Vector3(-120.0, 1.0, 45.0)
	_check(ZoneVolume.zone_at(get_tree(), open_pt) == &"FLUGFELD" and ZoneVolume.roam_at(get_tree(), open_pt), "the field is open ground (roam)")
	_check(_ray(open_pt, open_pt + Vector3(0, 30, 0)).is_empty(), "nothing over the field (a ray up hits nothing)")
	# ---- the runway: long, clear at wheel and wing height
	var rw: Rect2 = MapAirfieldGen.RUNWAY
	_check(rw.size.x >= 100.0, "the runway is %.0f m long" % rw.size.x)
	var clear: bool = true
	for zz: float in [rw.get_center().y - 3.0, rw.get_center().y, rw.get_center().y + 3.0]:
		for y: float in [0.6, 1.6, 3.0]:
			var hit: Dictionary = _ray(Vector3(rw.position.x + 0.5, y, zz), Vector3(rw.end.x - 0.5, y, zz))
			if not hit.is_empty():
				clear = false
				print("[airfield]   runway blocked at %s by %s" % [hit["position"], hit["collider"]])
	_check(clear, "the runway is clear along its length (3 lines x 3 heights)")
	# T-336 (the lead's request): the jet rolls off the strip's east end onto the grass and climbs out (or comes in)
	# down the approach lane: nothing on its ground mask (layers 1 and 9) across the axis from the strip's end to the
	# grounds' fence, and nothing over 2 m drawn in the lane (the trees are felled to stumps)
	var roll_clear: bool = true
	for zz2: float in [rw.get_center().y - 3.0, rw.get_center().y, rw.get_center().y + 3.0]:
		for y2: float in [0.4, 1.2, 2.5]:
			var hit2: Dictionary = _ray(Vector3(rw.end.x - 0.5, y2, zz2), Vector3(-20.5, y2, zz2), 1 | (1 << 8))
			if not hit2.is_empty():
				roll_clear = false
				print("[airfield]   the roll-off is blocked at %s by %s" % [hit2["position"], hit2["collider"]])
	_check(roll_clear, "the strip's east end is clear on the jet's ground mask to the grounds' fence")
	for gx: float in [-47.0, -40.0, -30.0, -22.0]:
		var dn: Dictionary = _ray(Vector3(gx, 3.0, rw.get_center().y), Vector3(gx, -3.0, rw.get_center().y), 1 | (1 << 8))
		print("[airfield]   ground under the lane at x %.0f: %s" % [gx, str(dn.get("position", "none")) + " " + str(dn.get("collider", ""))])
	var tall: int = 0
	var inside: Rect2 = Rect2(-20.0, MapAirfieldGen.APPROACH_LANE.position.y, 20.0, MapAirfieldGen.APPROACH_LANE.size.y)   # (just inside the fence: reported, not checked)
	var tall_in: int = 0
	for mm_n: Node in _map.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = mm_n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var top: float = mmi.multimesh.mesh.get_aabb().end.y
		for ii: int in mmi.multimesh.visible_instance_count if mmi.multimesh.visible_instance_count >= 0 else mmi.multimesh.instance_count:
			var gxf: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(ii)
			if MapAirfieldGen.APPROACH_LANE.has_point(Vector2(gxf.origin.x, gxf.origin.z)) and (gxf * Vector3(0, top, 0)).y > 2.0:
				tall += 1
				if tall <= 5:
					print("[airfield]   tall in the lane: %s at %s" % [mmi.name, gxf.origin])
			elif inside.has_point(Vector2(gxf.origin.x, gxf.origin.z)) and (gxf * Vector3(0, top, 0)).y > 2.0:
				tall_in += 1
				print("[airfield]   tall just inside the fence on the axis: %s at %s (top %.1f m)" % [mmi.name, gxf.origin, (gxf * Vector3(0, top, 0)).y])
	_check(tall == 0, "nothing over 2 m stands in the approach lane (%d found)" % tall)
	print("[airfield]   tall instanced things just inside the grounds' fence on the axis (x -20..0): %d" % tall_in)
	var t0: Vector3 = jet.takeoff_start()
	_check(rw.has_point(Vector2(t0.x, t0.z)) and jet.taxi_path().size() >= 3, "the jet knows its take-off spot (on the runway) and its taxi route")
	# ---- the navmesh: the field's own region, joined to the map's
	_check(_map.get_node_or_null("NavigationAirfield") != null, "the field has its own navigation region")
	var spawn: Vector3 = (_map.get_node("PlayerSpawn1") as Node3D).global_position if _map.has_node("PlayerSpawn1") else Vector3(12, 0, 12)
	var targets: Array = [["the Ho 229", MapAirfieldGen.JET_POS + Vector3(0, 0, 6.5)], ["the generator", MapAirfieldGen.GENERATOR + Vector3(0, 0, 1.5)]]
	for ps: Array in MapAirfieldGen.PART_SPOTS:
		targets.append([String(ps[0]), (ps[1] as Vector3) + Vector3(0, 0, 1.4).rotated(Vector3.UP, deg_to_rad(float(ps[2]) + 180.0)) * (2.4 if ps[3] == &"stand" else 1.4)])
	for tg: Array in targets:
		var gap: float = _path_end_gap(spawn, tg[1])
		_check(gap < 1.6, "a path from the taproom reaches %s (ends %.2f m from it)" % [tg[0], gap])
	# ---- hangar two's door wants the generator
	_check(not bool(hd.call("can_interact", _p)), "hangar two's door will not open before the generator runs (%s)" % str(hd.call("get_prompt", _p)))
	await _place(MapAirfieldGen.GENERATOR + Vector3(0, 0, 2.2), MapAirfieldGen.GENERATOR + Vector3(0, 0.7, 0))
	var cranked: bool = await _hold_use(func() -> bool: return AirfieldGenerator.is_running(), 6.0)
	_check(cranked, "holding Use at the field generator starts it")
	_check(bool(hd.call("can_interact", _p)), "then hangar two's door can be bought (%s)" % str(hd.call("get_prompt", _p)))
	var hdp: Vector3 = (hd as Node3D).global_position
	await _place(hdp + Vector3(0, 0, 1.8), hdp + Vector3(0, 1.2, 0))
	var opened: bool = await _hold_use(func() -> bool: return GameState.is_zone_open(&"HALLE_ZWEI"), 4.0)
	_check(opened, "holding Use at hangar two's door buys it: hangar two opens")
	# Reach the engine, both sides of each pallet and the window. Check the
	# matching solids too, so missing collision cannot yield a false pass.
	var inside_door := Vector3(-106,0,27.8)
	for goal: Vector3 in [Vector3(-112,0,21.1), Vector3(-118.1,0,19.3), Vector3(-114.7,0,19.3),
			Vector3(-105.3,0,18), Vector3(-102,0,18), Vector3(MapAirfieldGen.H2_WINDOW_X,0,12.8)]:
		_check(_path_end_gap(inside_door,goal) < 0.6, "hangar two aisle reaches %s" % str(goal))
	for row: Array in MapAirfieldGen.H2_SOLIDS:
		if str(row[0]).begins_with("AfH2Freight"):
			var c: Vector3 = row[1]
			var hit := _ray(c+Vector3.UP*2.6,c)
			_check(not hit.is_empty() and absf((hit["position"] as Vector3).y-(row[2] as Vector3).y)<0.05, "%s stack has collision" % row[0])
	# ---- the parts through the real Use, then fitted
	_check(not jet.is_flyable() and jet.fitted_count() == 0 and jet.get_prompt(_p).begins_with("Ho 229: missing"), "the jet starts stripped (%s)" % jet.get_prompt(_p))
	for ps2: Array in MapAirfieldGen.PART_SPOTS:
		var pid: StringName = ps2[0]
		var part: Ho229Part = gp.get_node_or_null("Ho229Part_" + String(pid)) as Ho229Part
		if part == null:
			_check(false, "%s's pickup is in the scene" % pid)
			continue
		var base: Vector3 = ps2[1]
		var side: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(float(ps2[2]))) * (1.6 if ps2[3] != &"stand" else 1.2)
		var stand_at: Vector3 = base + (Vector3(side.z, 0, -side.x) * 2.0 if ps2[3] == &"stand" else side + Vector3(0, 0, 0.3))
		await _place(stand_at, base + Vector3(0, 0.6, 0))
		var got: bool = await _hold_use(func() -> bool: return BuildablePart.has_part(pid), 4.0)
		_check(got and not part.is_live(), "%s taken through the real Use (prompt: %s)" % [pid, _p.prompt_text])
	_check(int(GameState.flags.get(&"ho229_found", 0)) == 5, "the squad holds all five parts (ho229_found %s)" % str(GameState.flags.get(&"ho229_found", 0)))
	var nose: Vector3 = jet.global_position + jet.global_basis * Vector3(0, 0, -5.2)
	await _place(nose, jet.global_position + Vector3(0, 1.4, 0))
	for i: int in 5:
		var want: int = i + 1
		var fit: bool = await _hold_use(func() -> bool: return jet.fitted_count() >= want, 5.0)
		if not fit:
			_check(false, "fitting part %d through the real Use at the nose (prompt: %s)" % [want, _p.prompt_text])
			break
	_check(jet.is_flyable() and GameState.has_flag(&"ho229_flyable"), "with all five fitted the Ho 229 is repaired")
	var fly_prompt: String = jet.get_prompt(_p)
	_check(fly_prompt.contains("fly the Ho 229") or fly_prompt.contains("Not ready to fly"), "and offers to fly (%s)" % fly_prompt)
	var vis_ok: bool = true
	for pid2: StringName in Ho229Airframe.PARTS:
		var n: Node3D = WorldArt.part(jet.model_root(), str(Ho229Airframe.PART_NODES[pid2]))
		if n != null and not n.visible:
			vis_ok = false
	var jacks: Node3D = WorldArt.part(jet.model_root(), "Jacks")
	_check(vis_ok and (jacks == null or not jacks.visible), "every fitted part shows on the jet and the jacks are gone")
	# ---- the dead come onto the field
	await _place(Vector3(-110.0, 0, 40.0), Vector3(-110.0, 1.4, 30.0))
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([MapAirfieldGen.EDGE_SPAWNS[7][1]], 1)
	var zl: Zombie = null
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			zl = z
	_hits = 0
	var tz: float = 0.0
	while zl != null and tz < 50.0 and _hits == 0:
		await _frames(6)
		tz += 0.1
	_check(_hits > 0, "a zombie out of the south woods reaches a player on the field and hits them (%.0f s)" % tz)
	dir.kill_all(true)
	_finish()


func _finish() -> void:
	print("[airfield] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[airfield]   - " + f)
	get_tree().quit(_fails.size())
