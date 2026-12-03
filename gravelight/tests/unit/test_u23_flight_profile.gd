extends GutTest
## T-334 (UPDATE 23 §4): the flight render profile (FlightView). While a camera in group flight_camera (JetCamera) is
## current the map is drawn for the air: ViewCells show every group, the generators' cut-offs are lifted and the rest
## kept only under min_pixels, the sun's shadow reaches for altitude, the camera gets its own Environment with the
## flight fog (the map's own Environment untouched), the Landscape's mist cards hide, its far shaders take the flight
## fog, the far country and the cloud deck show. Leaving it (a landing: the player's camera back; a crash: the jet's
## camera freed; a bail: no camera; the flight node freed; the map freed) puts every value back exactly. Plus the
## drawn-ground rules the jet flies by (LandscapeTerrain.ground_height) and the cloud query.

var _vp: SubViewport
var _map: Node3D
var _fv: FlightView
var _ground: Camera3D
var _flight_node: Node3D
var _jet: JetCamera
var _env: Environment
var _moon: DirectionalLight3D
var _vc: ViewCells
var _batch: MeshInstance3D
var _small: MeshInstance3D
var _big: MeshInstance3D
var _land: Landscape


func before_each() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(320, 180)
	add_child_autofree(_vp)
	_map = Node3D.new()
	_map.name = "Map"
	_vp.add_child(_map)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	_env = Environment.new()
	_env.fog_enabled = true
	_env.fog_density = 0.022
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.03
	_env.sdfgi_enabled = true
	we.environment = _env
	_map.add_child(we)
	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.shadow_enabled = true
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_moon.directional_shadow_max_distance = 70.0
	_map.add_child(_moon)
	var sb: Node3D = Node3D.new()
	sb.name = "StaticBatches"
	_map.add_child(sb)
	var grp: Node3D = Node3D.new()
	grp.name = "VisGroup_A"
	grp.set_meta("vis_group", "A")
	sb.add_child(grp)
	_batch = _mesh(Vector3(2, 2, 2), 80.0)
	_batch.name = "Batch"
	grp.add_child(_batch)
	var props: Node3D = Node3D.new()
	props.name = "Gameplay"
	_map.add_child(props)
	_small = _mesh(Vector3(0.05, 0.05, 0.05), 30.0)   # 5 cm: under 1.5 px past ~16 m, keeps its cut-off
	props.add_child(_small)
	_big = _mesh(Vector3(3, 3, 3), 40.0)          # 3 m: drawn out to ~940 m in flight
	props.add_child(_big)
	_vc = ViewCells.new()
	_vc.cells = [{"name": "room", "aabb": AABB(Vector3(-10, -2, -10), Vector3(20, 8, 20)), "show": PackedStringArray([]), "moon": true}]
	_map.add_child(_vc)
	_vc.collect()
	_vc.set_process(false)
	_ground = Camera3D.new()
	_ground.far = 400.0
	_map.add_child(_ground)
	_flight_node = Node3D.new()
	_flight_node.name = "FakeFlight"
	_map.add_child(_flight_node)
	_jet = JetCamera.new()
	_flight_node.add_child(_jet)
	_jet.global_position = Vector3(0, 250, 0)
	_ground.make_current()
	_fv = FlightView.attach(_map)
	_fv.set_process(false)
	_vc.force_position(Vector3(0, 1, 0))   # the ground camera's cell: group A hidden


func _mesh(size: Vector3, end: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.visibility_range_end = end
	return mi


func _with_landscape() -> void:
	_land = Landscape.new()
	_land.name = "Landscape"
	_map.add_child(_land)   # (builds on ready)


## Every value the profile may touch, as plain data.
func _snapshot() -> Dictionary:
	var s: Dictionary = {
		"group_A": _vc.is_shown("A"), "batch_vis": _batch.visible, "batch_end": _batch.visibility_range_end,
		"small_end": _small.visibility_range_end, "big_end": _big.visibility_range_end,
		"sun_on": _moon.shadow_enabled, "sun_mode": _moon.directional_shadow_mode, "sun_dist": _moon.directional_shadow_max_distance, "sun_split": _moon.directional_shadow_split_1,
		"lod": _vp.mesh_lod_threshold, "jet_far": _jet.far if is_instance_valid(_jet) else -1.0,
		"jet_env": _jet.environment if is_instance_valid(_jet) else null,
		"env": [_env.fog_enabled, _env.fog_mode, _env.fog_density, _env.volumetric_fog_enabled, _env.volumetric_fog_density, _env.sdfgi_enabled,
			_env.fog_depth_begin, _env.fog_depth_end],
	}
	if _land != null:
		var mist: Array = []
		for n: Node in FlightView.mist_cards(_land):
			mist.append((n as Node3D).visible)
		s["mist"] = mist
		var mats: Array = []
		for m: ShaderMaterial in _land.far_mats.slice(0, 10):   # (the far country adds its own on the first flight)
			mats.append([m.get_shader_parameter("depth_mix"), m.get_shader_parameter("depth_fog")])
		s["far_mats"] = mats
		s["dome"] = [_land.sky_mat.get_shader_parameter("ground_haze"), _land.sky_mat.get_shader_parameter("cloud_cover"), _land.sky_mat.get_shader_parameter("haze_color")]
		var fires: Array = []
		for f: MeshInstance3D in _land.town_fires:
			fires.append(f.global_position)
		s["fires"] = fires
		s["far_country"] = _fv.far_country.visible if _fv.far_country != null else false
		s["clouds"] = _fv.clouds.visible if _fv.clouds != null else false
	return s


func _fly() -> void:
	_jet.make_current()
	_fv._process(0.016)
	_vc.force_position(null)
	_vc.update_now()
	_fv._process(0.016)   # the next frame


func _assert_restored(before: Dictionary, how: String) -> void:
	_fv._process(0.016)
	_vc.force_position(Vector3(0, 1, 0))
	assert_false(_fv.active, "%s: the profile is off" % how)
	var after: Dictionary = _snapshot()
	for k: String in before:
		if k in ["jet_far", "jet_env"] and not is_instance_valid(_jet):
			continue
		assert_eq(str(after[k]), str(before[k]), "%s: %s is back to %s" % [how, k, str(before[k])])


func test_enter_sets_the_flight_profile() -> void:
	var before: Dictionary = _snapshot()
	assert_false(bool(before["group_A"]), "on the ground the room's cell hides group A")
	_fly()
	assert_true(_fv.active, "a JetCamera made current enters the profile")
	assert_true(_jet.is_in_group(&"flight_camera"), "JetCamera is in group flight_camera")
	assert_true(_vc.is_shown("A") and _batch.is_visible_in_tree(), "ViewCells: every group shown in flight")
	assert_true(_batch.visibility_range_end == 0.0 or _batch.visibility_range_end > 400.0, "the generators' cut-off is lifted (T-373: a 2 m thing out to where it is 2 px, JetPerf.small_cut)")
	assert_gt(_big.visibility_range_end, 900.0, "a 3 m prop is drawn out to where it is still 1.5 px")
	assert_eq(_small.visibility_range_end, 30.0, "a 5 cm one keeps its cut-off (it is under 1.5 px there)")
	var rows: Dictionary = FlightView.config()["sun"]
	var lvl: String = str(GLSettings.gfx("gfx_shadows"))
	var row: Array = rows.get(lvl, rows["high"])
	if int(row[0]) <= 0:
		assert_false(_moon.shadow_enabled, "Shadows %s: no sun shadow in flight" % lvl)
	else:
		assert_almost_eq(_moon.directional_shadow_max_distance, float(row[1]), 0.01, "Shadows %s: the sun's shadow reaches for altitude" % lvl)
		assert_gt(_moon.directional_shadow_max_distance, 400.0, "farther than the ground's 70 m")
	assert_eq(_jet.far, float(FlightView.config()["far_m"]), "the flight camera's far plane")
	var fe: Environment = _jet.environment
	assert_not_null(fe, "the flight camera has its own Environment")
	assert_eq(fe.fog_mode, Environment.FOG_MODE_DEPTH, "depth fog in flight")
	assert_false(fe.volumetric_fog_enabled or fe.sdfgi_enabled, "no volumetric fog or SDFGI in flight")
	assert_eq(str(_snapshot()["env"]), str(before["env"]), "the map's own Environment is never touched")


func test_landing_restores_every_value() -> void:
	var before: Dictionary = _snapshot()
	_fly()
	assert_ne(str(_snapshot()), str(before), "the profile changed something")
	_ground.make_current()   # JetFlight._release_pilot: the player's camera back
	_assert_restored(before, "landing")


func test_crash_restores_when_the_jet_camera_is_freed() -> void:
	var before: Dictionary = _snapshot()
	_fly()
	_jet.current = false
	_jet.free()   # JetFlight._crash -> _release_pilot frees the camera
	_ground.make_current()
	_assert_restored(before, "crash")


func test_bail_with_no_camera_restores() -> void:
	var before: Dictionary = _snapshot()
	_fly()
	_jet.current = false   # nothing current for a frame
	_assert_restored(before, "bail")


func test_flight_node_freed_restores() -> void:
	var before: Dictionary = _snapshot()
	_fly()
	_flight_node.free()   # the whole JetFlight gone (queue_free at _done)
	_assert_restored(before, "flight freed")


func test_landscape_parts_restore() -> void:
	_with_landscape()
	_vc.force_position(Vector3(0, 1, 0))
	var before: Dictionary = _snapshot()
	assert_gt((before["mist"] as Array).size(), 0, "the Landscape has mist cards")
	_fly()
	assert_gt(FlightView.mist_cards(_land).size(), 40, "every mist card is found (by its material)")
	for n: Node in FlightView.mist_cards(_land):
		assert_false((n as Node3D).visible, "mist cards hide in flight")
	assert_true(_fv.far_country != null and _fv.far_country.visible, "the far country shows in flight")
	assert_true(_fv.clouds != null and _fv.clouds.visible, "the cloud deck shows in flight")
	assert_eq(float(_land.far_mats[0].get_shader_parameter("depth_mix")), 1.0, "the far shaders take the flight fog")
	_ground.make_current()
	_assert_restored(before, "landing over the Landscape")
	# and a second flight enters and leaves the same way (the far country and clouds are built once)
	var fc: FarCountry = _fv.far_country
	_fly()
	assert_same(_fv.far_country, fc, "built once")
	_ground.make_current()
	_assert_restored(before, "second landing")


func test_disabled_holds_the_ground_profile() -> void:
	FlightView.disabled = true
	_jet.make_current()
	_fv._process(0.016)
	FlightView.disabled = false
	assert_false(_fv.active, "FlightView.disabled keeps the ground profile (the A/B)")


func test_map_freed_while_flying_restores() -> void:
	_fly()
	var batch_ref: MeshInstance3D = _batch
	_batch.get_parent().remove_child(_batch)   # keep one victim alive past the map
	_map.free()   # FlightView._exit_tree leaves the profile
	assert_eq(batch_ref.visibility_range_end, 80.0, "a node outliving the map has its value back")
	batch_ref.free()


func test_ground_height_follows_the_drawn_surface() -> void:
	LandscapeTerrain.reset_profile()
	# inside the grid it is the terrain's own height
	assert_almost_eq(LandscapeTerrain.ground_height(-100.0, 150.0), LandscapeTerrain.height(-100.0, 150.0), 0.001)
	# on a ridge band it is the band's drawn surface, never under it (the old height() flew the jet through ridges)
	var hits_ridge: int = 0
	for b: int in range(0, 360, 15):
		var p: Vector3 = LandscapeTerrain.at_bearing(float(b), LandscapeTerrain.RIDGE_B.y)
		var g: float = LandscapeTerrain.ground_height(p.x, p.z)
		var crest: float = minf(LandscapeTerrain.ridge_crest(1, float(b)), LandscapeTerrain.strip_cap(p.x, p.z, 0.6))   # (T-364: where the long runway's trench cuts the range, the trench)
		assert_almost_eq(g, crest, maxf(1.5, crest * 0.06), "bearing %d: on the mountains' crest line the ground is the crest (or the runway's trench)" % b)
		if g > LandscapeTerrain.height(p.x, p.z) + 5.0:
			hits_ridge += 1
	assert_gt(hits_ridge, 12, "the drawn ridges stand over height(): the jet now meets them")
	# the far country: the mesh's own vertices are the ground there
	var mesh: ArrayMesh = LandscapeTerrain.build_far_mesh()
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst: float = 0.0
	for i: int in range(0, verts.size(), 97):
		var v: Vector3 = verts[i]
		if LandscapeTerrain.radius(v.x, v.z) > LandscapeTerrain.RIDGE_B.z + 2.0:
			worst = maxf(worst, absf(LandscapeTerrain.ground_height(v.x, v.z) - v.y))
	assert_lt(worst, 0.5, "the far country's ground agrees with its mesh (worst %.2f m)" % worst)
	# no gap anywhere out to the jet's turn-home radius
	for b2: int in range(0, 360, 10):
		for r: float in [295.0, 305.0, 330.0, 345.0, 360.0, 600.0, 900.0]:
			var q: Vector3 = LandscapeTerrain.at_bearing(float(b2), r)
			assert_true(is_finite(LandscapeTerrain.ground_height(q.x, q.z)), "ground at bearing %d, %.0f m" % [b2, r])


func test_highest_ground_inside_the_flight_space_is_far_below_the_floor_of_the_clouds() -> void:
	LandscapeTerrain.reset_profile()
	var top: Vector3 = LandscapeTerrain.highest_ground(900.0, 20.0)
	var base: float = float((FlightView.config()["clouds"] as Dictionary)["base_m"])
	assert_lt(top.y, base - 200.0, "the highest ground in the 900 m disc (%.0f m at %s) is well under the cloud base" % [top.y, top])
	assert_gt(top.y, 30.0, "the mountains are there")


func test_cloud_query() -> void:
	var c: FlightClouds = FlightClouds.build(_map, FlightView.config()["clouds"], false)
	assert_eq(c.density(Vector3(0, 100, 0)), 0.0, "under the deck: no cloud")
	assert_eq(c.density(Vector3(0, 900, 0)), 0.0, "over the deck: no cloud")
	var mid: float = (c.base_m + c.top_m) * 0.5
	var inside: int = 0
	var n: int = 0
	for x: int in range(-3000, 3000, 150):
		for z: int in range(-3000, 3000, 150):
			n += 1
			if c.density(Vector3(x, mid, z)) > 0.5:
				inside += 1
	var share: float = float(inside) / float(n)
	assert_between(share, 0.15, 0.75, "a broken deck: %.0f %% of the middle of the deck is cloud" % (share * 100.0))


func test_sun_per_shadows_setting() -> void:
	var had: bool = GLSettings.values.has("gfx_shadows")
	var old: Variant = GLSettings.values.get("gfx_shadows")
	var rows: Dictionary = FlightView.config()["sun"]
	for lvl: String in ["high", "low"]:
		GLSettings.values["gfx_shadows"] = lvl
		_fly()
		var row: Array = rows[lvl]
		if int(row[0]) <= 0:
			assert_false(_moon.shadow_enabled, "Shadows %s: no sun shadow in flight" % lvl)
		else:
			assert_true(_moon.shadow_enabled, "Shadows %s: the sun keeps its shadow" % lvl)
			assert_almost_eq(_moon.directional_shadow_max_distance, float(row[1]), 0.01, "Shadows %s: reach %.0f m" % [lvl, float(row[1])])
		_ground.make_current()
		_fv._process(0.016)
		assert_true(_moon.shadow_enabled and is_equal_approx(_moon.directional_shadow_max_distance, 70.0), "Shadows %s: the ground's sun back after the landing" % lvl)
	if had:
		GLSettings.values["gfx_shadows"] = old
	else:
		GLSettings.values.erase("gfx_shadows")
