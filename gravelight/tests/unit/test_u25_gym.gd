extends GutTest
## UPDATE 25 section 8 (T-357): the Gun Feel Gym (gravelight/maps/test_gym/test_gym.tscn, made by
## gravelight/tools_src/gen_test_gym.gd from data/gravelight/test_gym.json). Every required station is in the scene,
## the navmesh links the flat parts, the pit is deep enough for a ledge kill, there is a pad for every footstep
## surface (and the player's own classifier reads it), a wall-buy for every gun and a machine for every perk, the
## five dummies are marked, and the map id is wired where a map id must be known.

const SCENE: String = "res://gravelight/maps/test_gym/test_gym.tscn"

var _map: Node
var _cfg: Dictionary


func before_all() -> void:
	_cfg = GLData.load_json("res://data/gravelight/test_gym.json")
	_map = (load(SCENE) as PackedScene).instantiate()   # not in the tree: nothing of the match runs


func after_all() -> void:
	if _map != null:
		_map.free()


func _box_of(node_name: String) -> Dictionary:
	var n: Node3D = _map.find_child(node_name, true, false) as Node3D
	assert_not_null(n, node_name + " is in the gym")
	if n == null:
		return {}
	var cs: CollisionShape3D = n.get_node("Shape") as CollisionShape3D
	var sz: Vector3 = (cs.shape as BoxShape3D).size
	return {"node": n, "size": sz, "top": n.position.y + sz.y * 0.5, "center": n.position}


# ---- the map and its ids ----

func test_it_is_a_map_with_its_own_id_and_the_range_is_untouched() -> void:
	assert_eq(_map.get("map_id"), &"test_gym")
	assert_eq(_map.get("display_name"), "Gun Feel Gym")
	assert_true(bool(_map.get("power_on_at_start")))
	assert_false(bool(_map.get("auto_rounds")))
	assert_true(FileAccess.file_exists("res://gravelight/maps/test_range/test_range.tscn"), "test_range stays where it is")


func test_the_map_id_is_wired_everywhere_it_must_be_known() -> void:
	assert_true((GLData.load_json("res://data/gravelight/progression.json")["no_progress_maps"] as Array).has("test_gym"), "no progress")
	var vo: Dictionary = GLData.load_json("res://data/gravelight/vo_rooms.json")
	assert_true(JSON.stringify(vo).contains("\"test_gym\""), "a voice room row")
	var launcher_has: bool = false
	for m: Array in DevLauncher.GL_MAPS:
		launcher_has = launcher_has or str(m[1]) == SCENE
	assert_true(launcher_has, "the dev launcher lists it")
	var src: String = FileAccess.get_file_as_string("res://gravelight/maps/map_root.gd")
	assert_true(src.contains("&\"test_gym\""), "MapRoot knows it (no intel)")
	assert_true(FileAccess.get_file_as_string("res://gravelight/world/jakub_companion.gd").contains("&\"test_gym\""), "no companions")


# ---- the stations ----

func test_a_wall_buy_for_every_gun_and_a_machine_for_every_perk() -> void:
	var weapons: Dictionary = GLData.table("weapons")["weapons"]
	assert_gt(weapons.size(), 30)
	var plan: Dictionary = preload("res://gravelight/tools_src/gen_test_gym.gd").wall_plan(_cfg["wall_buys"], weapons.keys())
	var ids := weapons.keys()
	ids.append_array(_cfg["wall_buys"]["extra"])
	assert_eq(plan.size(), ids.size())
	var spots: Array[Vector3] = []
	for id: String in ids:
		var wb: Node3D = _map.find_child("WallBuy_" + id, true, false) as Node3D
		assert_not_null(wb, "a wall-buy for " + id)
		if wb != null:
			assert_eq(str(wb.get("weapon_id")), id)
			assert_almost_eq(wb.position, plan[id], Vector3.ONE * 0.001, id + " survives regeneration in place")
			assert_gt((-wb.basis.z).dot(Vector3.LEFT), 0.999, id + " faces the hall")
			spots.append(wb.position)
	# the grid fits: no two boards closer than 0.9 m (a board is 1.3 m wide, 0.95 m apart in a column), all on the east wall, inside the hall
	for i: int in spots.size():
		assert_lt(spots[i].z, 32.0)
		assert_gt(spots[i].z, 0.0)
		assert_lt(spots[i].y, 3.6)
		for j: int in range(i + 1, spots.size()):
			assert_gt(spots[i].distance_to(spots[j]), 0.9, "boards %d and %d do not overlap" % [i, j])
	var perks: Dictionary = GLData.table("perks")["perks"]
	var xs: Array[float] = []
	for pid: String in perks.keys():
		var pm: Node3D = _map.find_child("Perk_" + pid, true, false) as Node3D
		assert_not_null(pm, "a machine for " + pid)
		if pm != null:
			xs.append(pm.position.x)
			assert_lt(pm.position.x, 56.0 - 0.8, pid + " stands inside the hall")
	xs.sort()
	for i2: int in range(1, xs.size()):
		assert_gt(xs[i2] - xs[i2 - 1], 1.7, "machines do not overlap")


func test_the_pit_is_deep_enough_for_a_ledge_kill_and_has_a_way_out_and_a_floor() -> void:
	var floor_b: Dictionary = _box_of("PitFloor")
	assert_lt(float(floor_b["top"]), -6.0 + 0.001, "the pit floor is at least 6 m down (a 2.5 m drop kills a shoved body)")
	assert_gt(float(floor_b["top"]), -15.0, "above the zombie kill plane: a floor to recycle from, not an endless fall")
	assert_gt(float(_cfg["pit"]["depth"]), 6.0)
	var ramp: Dictionary = _box_of("PitRamp")
	var rn: Node3D = ramp["node"]
	var slope_deg: float = rad_to_deg(absf(rn.rotation.z))
	assert_lt(slope_deg, 35.0, "a walkable ramp out (%.0f degrees)" % slope_deg)
	var run: float = float(_cfg["pit"]["x1"]) - float(_cfg["pit"]["x0"])
	assert_almost_eq(tan(deg_to_rad(slope_deg)) * run, float(_cfg["pit"]["depth"]), 0.05, "it spans the whole depth")
	# no rail on the ledge: the floor boxes stop at the hole and nothing stands on its rim
	for n: Node in _map.find_children("*", "StaticBody3D", true, false):
		assert_false(String(n.name).to_lower().contains("rail"), "no rail at the ledge")


func test_kerbs_stairs_low_walls_and_the_wall_run_wall() -> void:
	var heights: Array = _cfg["kerbs"]["heights"]
	for i: int in heights.size():
		assert_almost_eq(float(_box_of("Kerb%d" % i)["top"]), float(heights[i]), 0.001, "kerb %d" % i)
	var st: Dictionary = _cfg["stairs"]
	for i2: int in int(st["steps"]):
		var step: Dictionary = _box_of("Step%d" % i2)
		assert_almost_eq(float(step["top"]), float(st["rise"]) * float(i2 + 1), 0.001, "step %d" % i2)
	assert_lt(float(st["rise"]), float(GLData.table("movement")["step"]["max_h"]), "a stair riser is under the step assist")
	var lw: Array = _cfg["low_walls"]["heights"]
	for h: Variant in lw:
		assert_almost_eq(float(_box_of("LowWall_%d" % roundi(float(h) * 100.0))["top"]), float(h), 0.001, "low wall %s" % str(h))
	var wr: Dictionary = _box_of("WallRunWall")
	assert_gte(float((wr["size"] as Vector3).y), 3.0, "3 m tall")
	assert_gte(float((wr["size"] as Vector3).z), 12.0, "12 m long")
	var min_h: float = float(GLData.table("movement")["parkour"].get("wallrun_min_height", 2.0))
	assert_gte(float((wr["size"] as Vector3).y), min_h)
	# clear floor along the wall: nothing else stands within 4 m of its east face over its length
	var wc: Vector3 = wr["center"]
	for n2: Node in _map.find_child("Geometry", true, false).get_children():
		var b3: Node3D = n2 as Node3D
		if b3 == null or String(b3.name).begins_with("Floor") or String(b3.name).begins_with("Ground") or String(b3.name).begins_with("Wall") \
				or String(b3.name) in ["WallRunWall", "Roof", "Backstop"] or String(b3.name).begins_with("Pit"):
			continue
		var in_zone: bool = b3.position.x > wc.x + 0.3 and b3.position.x < wc.x + 6.0 and b3.position.z > wc.z - 6.0 and b3.position.z < wc.z + 6.0
		assert_false(in_zone, "%s does not stand in the wall-run lane" % b3.name)


func test_the_corridor_and_the_lane_are_marked_and_long_enough() -> void:
	var cor: Dictionary = _cfg["corridor"]
	assert_almost_eq(float(cor["x1"]) - float(cor["x0"]), 30.0, 0.001)
	assert_almost_eq(float(cor["z1"]) - float(cor["z0"]), 3.0, 0.001)
	var marks: Node = _map.find_child("Marks", true, false)
	assert_not_null(marks)
	for m: int in [0, 5, 10, 15, 20, 25, 30]:
		assert_not_null(marks.find_child("CorridorLine_%d" % m, true, false), "corridor mark every 5 m: %d" % m)
	assert_gte(float(_cfg["lane"]["backstop_x"]) - float(_cfg["lane"]["firing_x"]), 55.0, "a lane of at least 55 m")
	assert_not_null(marks.find_child("FiringLine", true, false))
	for d: int in [5, 10, 25, 50]:
		assert_not_null(marks.find_child("LaneLine_%d" % d, true, false), "lane mark at %d m" % d)


func test_the_targets_stand_at_10_25_and_50_m_and_show_hits() -> void:
	var fx: float = float(_cfg["lane"]["firing_x"])
	for d: int in [10, 25, 50]:
		var t: Node3D = _map.find_child("Target_%d" % d, true, false) as Node3D
		assert_not_null(t, "target %d m" % d)
		assert_almost_eq(t.position.x - fx, float(d), 0.001)
		assert_true(t.has_method(&"on_decor_shot"), "it reacts to a bullet (the DecorHit protocol)")
		assert_not_null(t.get_node("BodyHit"), "a hit volume")
		assert_eq((t.get_node("BodyHit") as Area3D).collision_layer, DecorHit.LAYER)
	# a hit counts, leaves a mark, and clear_hits wipes them
	var gt: GymTarget = GymTarget.new()
	add_child_autofree(gt)
	var hit: Area3D = Area3D.new()
	hit.name = "HeadHit"
	gt.add_child(hit)
	gt.on_decor_shot(hit, Vector3(1, 2, 3), Vector3.FORWARD)
	assert_eq(gt.hits, 1)
	assert_eq(gt.head_hits, 1)
	assert_eq(gt.last_hit, Vector3(1, 2, 3))
	gt.clear_hits()
	assert_eq(gt.hits, 0)


func test_a_pad_for_every_footstep_surface_and_the_player_reads_it() -> void:
	var sounds: Dictionary = GLData.load_json("res://data/gravelight/audio.json")["sounds"]
	var listed: Array = []
	for s: Variant in _cfg["surfaces"]:
		var id: String = str((s as Dictionary)["id"])
		listed.append(id)
		var pad: StaticBody3D = _map.find_child("Pad_" + id, true, false) as StaticBody3D
		assert_not_null(pad, "a pad for " + id)
		if pad == null:
			continue
		assert_eq(str(pad.get_meta("surface")), id)
		assert_true(sounds.has("footstep_" + id), "the sound footstep_%s exists" % id)
		var p: Player = Player.new()
		assert_eq(p._classify_floor(pad), id, "the footstep classifier reads the pad")
		p.free()
		if bool((s as Dictionary).get("outdoor", false)):
			assert_gt(pad.position.x, 56.0, "%s stands under open sky (outside the roofed hall)" % id)
		else:
			assert_lt(pad.position.x, 56.0)
	for key: String in sounds.keys():
		if key.begins_with("footstep_"):
			assert_true(listed.has(key.trim_prefix("footstep_")), "%s has a pad" % key)
	# a new surface is one entry in the list: pads are placed from it only
	assert_eq(_map.find_children("Pad_*", "StaticBody3D", true, false).size(), listed.size())


func test_five_dummies_with_the_modes_and_a_reset_board() -> void:
	var holder: GymDummies = _map.find_child("Dummies", true, false) as GymDummies
	assert_not_null(holder)
	var modes: Array = []
	for c: Node in holder.get_children():
		if c is Marker3D:
			modes.append(str(c.get_meta("mode")))
	modes.sort()
	assert_eq(modes, ["free", "free", "idle", "stagger", "walk"], "idle, walking, one staggered, two free")
	assert_not_null(_map.find_child("ResetBoard", true, false) as GymResetBoard)


func test_the_surface_checker_marks_every_5_m() -> void:
	var sh: Shader = load("res://gravelight/maps/test_gym/gym_checker.gdshader") as Shader
	assert_not_null(sh)
	var floor_node: Node3D = _map.find_child("Floor_N", true, false) as Node3D
	var mat: ShaderMaterial = (floor_node.get_node("Mesh") as MeshInstance3D).material_override as ShaderMaterial
	assert_not_null(mat)
	assert_almost_eq(float(mat.get_shader_parameter("cell_m")), 1.0, 0.0001, "1 m checks")
	assert_almost_eq(float(mat.get_shader_parameter("line_every_m")), 5.0, 0.0001, "a darker line every 5 m")


# ---- the navmesh ----

func test_the_navmesh_links_the_flat_parts_and_the_ramp_out_of_the_pit() -> void:
	var src: Node = (load(SCENE) as PackedScene).instantiate()
	var region: NavigationRegion3D = src.find_child("Navigation", false, false) as NavigationRegion3D
	assert_not_null(region)
	if region == null:
		src.free()
		return
	assert_gt(region.navigation_mesh.get_polygon_count(), 10)
	# the region alone goes into the tree (not the MapRoot, which would start a match); the world's map answers
	src.remove_child(region)
	region.owner = null
	src.free()
	add_child_autofree(region)
	var map_rid: RID = region.get_world_3d().navigation_map
	var spawn: Vector3 = Vector3(8, 0, 28)
	var synced: bool = false
	for i: int in 40:
		await wait_physics_frames(3)
		if NavigationServer3D.map_get_iteration_id(map_rid) > 0 and NavigationServer3D.map_get_closest_point(map_rid, spawn).distance_to(spawn) < 1.0:
			synced = true
			break
	assert_true(synced, "the navigation map synced with the spawn hall's floor on it")
	var goals: Dictionary = {
		"the corridor's end": Vector3(29, 0, 2.5), "a dummy mark": Vector3(28, 0, 15), "the lane's 50 m target": Vector3(50, 0, 36),
		"the ledge": Vector3(45, 0, 3), "the stair landing": Vector3(33.2, 2.1, 10.0), "the snow strip": Vector3(60, 0, 20), "the open room": Vector3(23, 0, 20),
	}
	for k: String in goals.keys():
		var g: Vector3 = goals[k]
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, spawn, g, true)
		assert_gt(path.size(), 1, "a path to " + k)
		if path.size() > 1:
			var end: Vector3 = path[path.size() - 1]
			assert_lt(Vector2(end.x - g.x, end.z - g.z).length(), 1.2, "it arrives at " + k)
	# out of the pit: a dummy that falls in can walk back up the ramp
	var from_pit: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(45, -7, 8), Vector3(23, 0, 20), true)
	assert_gt(from_pit.size(), 2, "a way out of the pit")
	if from_pit.size() > 2:
		assert_lt(Vector2(from_pit[from_pit.size() - 1].x - 23.0, from_pit[from_pit.size() - 1].z - 20.0).length(), 1.2)
	# the low walls and the 0.45 m kerb are not linked (dummies stay where they are put): the top of the 2 m wall is no walkway
	var on_wall: Vector3 = NavigationServer3D.map_get_closest_point(map_rid, Vector3(50.0 + 1.5, 2.0, 19.7))
	assert_gt(on_wall.distance_to(Vector3(51.5, 2.0, 19.7)), 0.5, "no navmesh on top of a 2 m wall")
