extends GutTest
## T-336 (UPDATE 23 section 6): the airfield's lights (AirfieldLights, data/gravelight/airfield_lights.json, built by
## MapAirfieldGen.build_lights): the hangar lamps and the runway's lights per flag, hangar two dark before the field
## generator, the parts chalkboard ticking as parts are fitted, the lanterns going out as parts are taken, one
## shadowed lamp inside ShadowBudget on every level, the dressing clear of the jet and its tow path, the scene.

const FLAGS: Array[StringName] = [&"airfield_power", &"ho229_flyable"]

var _al: AirfieldLights


class FakeGen:
	extends RefCounted
	var map_root: Node3D

	func _scripted(type_node: Node3D, script_path: String, name_: String, props: Dictionary) -> Node3D:
		type_node.set_script(load(script_path))
		type_node.name = name_
		for k: String in props.keys():
			type_node.set(k, props[k])
		return type_node


func _clear_flags() -> void:
	for f: StringName in FLAGS:
		GameState.flags.erase(f)
	for ps: Array in MapAirfieldGen.PART_SPOTS:
		GameState.flags.erase(StringName("part_" + String(ps[0])))
		GameState.flags.erase(StringName("ho229_fit_" + String(ps[0])))


func before_each() -> void:
	_clear_flags()
	var root: Node3D = Node3D.new()
	var fg: FakeGen = FakeGen.new()
	fg.map_root = root
	MapAirfieldGen.build_lights(fg)
	add_child_autofree(root)
	_al = root.get_node("AirfieldLights") as AirfieldLights


func after_all() -> void:
	_clear_flags()


func _all_visible(ls: Array[Light3D]) -> bool:
	if ls.is_empty():
		return false
	for l: Light3D in ls:
		if not l.is_visible_in_tree():
			return false
	return true


func _none_visible(ls: Array[Light3D]) -> bool:
	for l: Light3D in ls:
		if l.is_visible_in_tree():
			return false
	return true


# ------------------------------------------------------------------ the table

func test_table_is_complete() -> void:
	var cfg: Dictionary = AirfieldLights.load_config()
	assert_false(cfg.is_empty(), "airfield_lights.json loads")
	var groups: Dictionary = cfg["groups"]
	var rules: Dictionary = cfg["rules"]
	for g: String in groups.keys():
		var row: Dictionary = groups[g]
		assert_true(rules.has(str(row.get("rule", ""))), "group %s names a known rule" % g)
		assert_gt(float(row.get("energy", 0.0)), 0.0, "group %s has an energy" % g)
		assert_gt(float(row.get("range", 0.0)), 0.0, "group %s has a range" % g)
	for k: String in (cfg["glows"] as Dictionary).keys():
		if not k.begins_with("_"):
			assert_true(rules.has(str(cfg["glows"][k].get("rule", ""))), "glow %s names a known rule" % k)
	# every tagged node of the built lights has its row
	for n: Node in _al.find_children("*", "", true, false):
		if n.has_meta(&"af_group"):
			assert_true(groups.has(str(n.get_meta(&"af_group"))), "%s's group %s is in the table" % [n.name, n.get_meta(&"af_group")])
		if n.has_meta(&"af_glow"):
			assert_true((cfg["glows"] as Dictionary).has(str(n.get_meta(&"af_glow"))), "%s's glow %s is in the table" % [n.name, n.get_meta(&"af_glow")])


func test_rule_holds() -> void:
	var none: Callable = func(_f: StringName) -> bool: return false
	var power: Callable = func(f: StringName) -> bool: return f == &"airfield_power"
	assert_true(AirfieldLights.rule_holds([], none), "an empty rule is always on")
	assert_false(AirfieldLights.rule_holds(["airfield_power"], none))
	assert_true(AirfieldLights.rule_holds(["airfield_power", "ho229_flyable"], power), "any flag of the list")


# ------------------------------------------------------------------ states per flag

func test_dark_field_before_power() -> void:
	assert_true(_all_visible(_al.lights_in("h1_shade")), "hangar one's shade lamps are on from the start")
	assert_true(_all_visible(_al.lights_in("h1_work_key")), "and its work light")
	assert_true(_none_visible(_al.lights_in("h2_shade")) and _none_visible(_al.lights_in("h2_work")), "hangar two is dark before the generator")
	assert_true(_none_visible(_al.lights_in("runway_edge")) and _none_visible(_al.lights_in("runway_end")), "the runway is dark")
	assert_almost_eq(_al.glow_material("edge_white").emission_energy_multiplier, 0.0, 0.001, "the edge domes do not glow")
	assert_almost_eq(_al.glow_material("h2_bulb").emission_energy_multiplier, 0.0, 0.001, "hangar two's bulbs do not glow")
	assert_gt(_al.glow_material("h1_bulb").emission_energy_multiplier, 0.0, "hangar one's bulbs glow")
	assert_false((_al.get_node("BeaconPivot") as Node3D).visible, "the beacon is off")


func test_generator_powers_hangar_two_and_the_runway() -> void:
	GameState.set_flag(&"airfield_power", true)
	assert_true(_all_visible(_al.lights_in("h2_shade")), "hangar two's lamps come up with the generator")
	# they strike lamp by lamp: on settle every one stands at its table energy
	_al.settle()
	var e: float = float(AirfieldLights.load_config()["groups"]["h2_shade"]["energy"])
	for l: Light3D in _al.lights_in("h2_shade"):
		assert_almost_eq(l.light_energy, e, 0.001, "%s at full energy after its strike" % l.name)
	assert_true(_all_visible(_al.lights_in("runway_edge")) and _all_visible(_al.lights_in("runway_end")), "the runway's lights are on")
	assert_gt(_al.glow_material("edge_amber").emission_energy_multiplier, 0.0, "the amber end domes glow")
	assert_gt(_al.glow_material("threshold_green").emission_energy_multiplier, 0.0, "the green threshold glows")
	assert_true((_al.get_node("BeaconPivot") as Node3D).visible, "the beacon turns")
	GameState.set_flag(&"airfield_power", false)
	assert_true(_none_visible(_al.lights_in("h2_shade")), "off again without power")


func test_flyable_jet_lights_the_strip_but_not_hangar_two() -> void:
	GameState.set_flag(&"ho229_flyable", true)
	_al.settle()
	assert_true(_all_visible(_al.lights_in("runway_edge")), "a flyable jet lights the runway")
	assert_true(_all_visible(_al.lights_in("approach")), "and the approach bars")
	assert_true(_none_visible(_al.lights_in("h2_shade")), "hangar two still waits for the generator")


func test_strike_flickers_up() -> void:
	GameState.set_flag(&"airfield_power", true)
	var lamps: Array[Light3D] = _al.lights_in("h2_shade")
	var dim: int = 0
	for l: Light3D in lamps:
		if l.light_energy < 0.01:
			dim += 1
	assert_eq(dim, lamps.size(), "struck lamps start dark and flicker up (not on at once)")


# ------------------------------------------------------------------ the chalkboard and the lanterns

func test_chalkboard_ticks_as_parts_are_fitted() -> void:
	for ps: Array in MapAirfieldGen.PART_SPOTS:
		assert_false(_al.board_ticked(ps[0]), "%s not ticked at the start" % ps[0])
	GameState.set_flag(&"ho229_fit_ho_canopy", true)
	assert_true(_al.board_ticked(&"ho_canopy"), "the canopy row ticks once it is fitted")
	assert_true((_al.get_node("PartsBoard/Strike_ho_canopy") as Node3D).visible, "and is struck through")
	assert_false(_al.board_ticked(&"ho_engine_l"), "the others stay open")
	for ps2: Array in MapAirfieldGen.PART_SPOTS:
		GameState.set_flag(StringName("ho229_fit_" + String(ps2[0])), true)
	for ps3: Array in MapAirfieldGen.PART_SPOTS:
		assert_true(_al.board_ticked(ps3[0]), "%s ticked with all five in" % ps3[0])


func test_board_reads_the_flags_at_load() -> void:
	# a late joiner: the flags are already set when the board readies
	GameState.set_flag(&"ho229_fit_ho_engine_r", true)
	var root: Node3D = Node3D.new()
	var fg: FakeGen = FakeGen.new()
	fg.map_root = root
	MapAirfieldGen.build_lights(fg)
	add_child_autofree(root)
	var al2: AirfieldLights = root.get_node("AirfieldLights") as AirfieldLights
	assert_true(al2.board_ticked(&"ho_engine_r"), "a board built after the fit shows it")
	assert_false(al2.board_ticked(&"ho_canopy"))


func test_part_lanterns_go_out_when_taken() -> void:
	var lamp: Node3D = _al.get_node("PartLamp_ho_main_gear") as Node3D
	assert_true(lamp.visible, "a lantern marks the main gear's spot")
	assert_eq(lamp.find_children("*", "OmniLight3D", true, false).size(), 1, "with a small light")
	GameState.set_flag(&"part_ho_main_gear", true)
	assert_false(lamp.visible, "it goes out once the part is taken")
	assert_eq(_al.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("PartLamp_")).size(), MapAirfieldGen.PART_SPOTS.size(),
		"one lantern per part")


# ------------------------------------------------------------------ shadows within the budget

func test_one_shadowed_spot_within_shadow_budget() -> void:
	var shadowed: Array[Light3D] = []
	for n: Node in _al.find_children("*", "Light3D", true, false):
		if (n as Light3D).shadow_enabled:
			shadowed.append(n as Light3D)
	assert_eq(shadowed.size(), 1, "exactly one shadowed lamp on the airfield")
	if shadowed.is_empty():
		return
	assert_true(shadowed[0] is SpotLight3D, "a spot: one shadow view")
	assert_eq(ShadowBudget.cost(shadowed[0], false), 1)
	assert_eq(ShadowBudget.cost(shadowed[0], true), 1, "one view even where omnis cost a cube")
	for lvl: String in ShadowBudget.LEVELS.keys():
		var r: Array = ShadowBudget.row(lvl)
		var keep: Array[bool] = ShadowBudget.pick([{"d": 0.0, "cost": 1, "on": false}], int(r[0]), float(r[1]))
		assert_true(keep[0], "on %s the hangar's work light keeps its shadow from inside the hangar" % lvl)


func test_glow_domes_are_grouped_for_the_flight_view() -> void:
	var glows: Array[Node] = get_tree().get_nodes_in_group(AirfieldLights.GLOW_GROUP)
	var kinds: Dictionary = {}
	for n: Node in glows:
		if _al.is_ancestor_of(n):
			kinds[str(n.get_meta(&"af_glow"))] = true
	for k: String in ["edge_white", "edge_amber", "threshold_green", "end_red", "approach_white", "approach_amber", "beacon_lens"]:
		assert_true(kinds.has(k), "the %s glow is in group %s" % [k, AirfieldLights.GLOW_GROUP])
		assert_true(_al.glow_material(k).disable_fog, "the %s lamps read through the distance fog" % k)
	var dome: BakedMultiMesh = _al.get_node("RunwayLights/EdgeWhite") as BakedMultiMesh
	assert_not_null(dome, "the domes are a BakedMultiMesh (their transforms survive a headless save)")
	if dome != null:
		assert_gt(dome.transforms.size(), 0)
		assert_eq(dome.multimesh.instance_count, dome.transforms.size(), "the domes are filled at load")


# ------------------------------------------------------------------ the dressing keeps clear of the jet

func test_dressing_clear_of_the_jet_and_its_tow_path() -> void:
	var jb: Basis = Basis(Vector3.UP, deg_to_rad(MapAirfieldGen.JET_YAW))
	var jet_rects: Array[Rect2] = []
	for row: Array in MapAirfieldGen.JET_BOXES:
		var c: Vector3 = MapAirfieldGen.JET_POS + jb * (row[0] as Vector3)
		var sz: Vector3 = row[1]
		jet_rects.append(Rect2(c.x - sz.x * 0.5, c.z - sz.z * 0.5, sz.x, sz.z))
	var nose: Vector3 = MapAirfieldGen.JET_POS + jb * Vector3(0, 0, -5.2)
	assert_true(MapAirfieldGen.H1_KEEP.has_point(Vector2(nose.x, nose.z)), "the fit spot at the nose is kept clear")
	for hs: Array in MapAirfieldGen.H1_SOLIDS:
		var c2: Vector3 = hs[1]
		var s2: Vector3 = hs[2]
		var r: Rect2 = Rect2(c2.x - s2.x * 0.5, c2.z - s2.z * 0.5, s2.x, s2.z)
		assert_true(MapAirfieldGen.hangar_inner(MapAirfieldGen.HANGAR_1).encloses(r), "%s inside hangar one" % hs[0])
		assert_false(r.intersects(MapAirfieldGen.H1_KEEP), "%s out of the jet's room and tow path" % hs[0])
		for jr: Rect2 in jet_rects:
			assert_false(r.intersects(jr), "%s clear of the jet's footprint" % hs[0])
	for hs2: Array in MapAirfieldGen.H2_SOLIDS:
		var c3: Vector3 = hs2[1]
		var s3: Vector3 = hs2[2]
		var r2: Rect2 = Rect2(c3.x - s3.x * 0.5, c3.z - s3.z * 0.5, s3.x, s3.z)
		assert_true(MapAirfieldGen.hangar_inner(MapAirfieldGen.HANGAR_2).encloses(r2), "%s inside hangar two" % hs2[0])
		assert_false(r2.has_point(Vector2(MapAirfieldGen.H2_WINDOW_X, MapAirfieldGen.HANGAR_2.position.y + 1.0)), "%s clear of the window" % hs2[0])
	# the span (16.8 m) goes out of the door straight south: the door is wider than the keep rect
	assert_true(MapAirfieldGen.H1_KEEP.position.x >= MapAirfieldGen.H1_DOOR.x and MapAirfieldGen.H1_KEEP.end.x <= MapAirfieldGen.H1_DOOR.y, "the tow path fits the door")
	assert_gte(MapAirfieldGen.H1_KEEP.size.x, 16.8 + 0.99, "with room either side of the span")


func test_runway_lights_layout() -> void:
	var pts: Array[Vector3] = MapAirfieldGen.edge_lamp_points()
	assert_gte(pts.size(), 20, "edge lamps along both sides")
	var amber: int = 0
	for p: Vector3 in pts:
		assert_false(MapAirfieldGen.RUNWAY.has_point(Vector2(p.x, p.z)), "an edge lamp beside the concrete, not on it")
		if MapAirfieldGen.edge_is_amber(p.x):
			amber += 1
	assert_gt(amber, 0, "amber at the ends")
	assert_lt(amber, pts.size(), "white along the middle")
	for q: Vector3 in MapAirfieldGen.approach_points():
		assert_true(q.x > MapAirfieldGen.RUNWAY.end.x or q.x < MapAirfieldGen.RUNWAY.position.x, "approach lamps beyond the strip's ends")


func test_approach_lights_down_the_lane() -> void:
	var lane: Rect2 = MapAirfieldGen.APPROACH_LANE
	assert_almost_eq(lane.end.x, -20.0, 0.01, "the lane runs to the grounds' west fence")
	assert_lte(lane.position.x, MapAirfieldGen.FIELD.end.x, "from the field's east edge")
	assert_true(lane.position.y <= MapAirfieldGen.RUNWAY.position.y - 4.9 and lane.end.y >= MapAirfieldGen.RUNWAY.end.y + 4.9, "the strip's width and 5 m either side")
	# T-364: the close rows stand east of the strip inside the felled lane (a jet landing heading west) and west of it on
	# the field's overrun (heading east); the far lanes run on out along the centre line to the flight bounds
	var rw: Rect2 = MapAirfieldGen.RUNWAY
	for ax: float in MapAirfieldGen.APPROACH_ROW_X:
		assert_gt(ax, rw.end.x, "the east close rows stand east of the strip (the jet lands heading west)")
		assert_true(ax <= -23.9, "and short of the grounds")
	for dw: float in MapAirfieldGen.APPROACH_CLOSE_W:
		assert_true(rw.position.x - dw > MapAirfieldGen.FIELD.position.x, "the west close rows stand on the field's overrun")
	var far_e: Array[Vector3] = MapAirfieldGen.approach_far_east()
	var far_w: Array[Vector3] = MapAirfieldGen.approach_far_west()
	assert_gte(far_e.size(), 15, "a long east lane")
	assert_gte(far_w.size(), 15, "and a west one")
	assert_gt(far_e.back().x - rw.end.x, 800.0, "the east lane reaches the edge of the flight bounds")
	assert_gt(rw.position.x - far_w.back().x, 800.0, "and the west one")
	for q: Vector3 in far_e:
		assert_gt(q.x, -20.0, "the far east lamps stand beyond the grounds' west fence")
		assert_almost_eq(q.z, rw.get_center().y, 0.01, "on the extended centre line")
	for q2: Vector3 in far_w:
		assert_lt(q2.x, MapAirfieldGen.FIELD.position.x, "the far west lamps stand beyond the field")
	for r: Vector3 in MapAirfieldGen.bar_points(MapAirfieldGen.END_X):
		assert_lt(r.x, rw.position.x, "the red end bar beyond the west end")
	for r2: Vector3 in MapAirfieldGen.bar_points(MapAirfieldGen.END_E_X):
		assert_gt(r2.x, rw.end.x, "and one beyond the east end")
	var greens: Array[Vector3] = MapAirfieldGen.threshold_points()
	assert_gt(greens.filter(func(v: Vector3) -> bool: return v.x > rw.end.x).size(), 5, "a green threshold bar at the east end")
	assert_gt(greens.filter(func(v: Vector3) -> bool: return v.x < rw.position.x).size(), 5, "and at the west end")


# ------------------------------------------------------------------ the saved map

## The lead's request: nothing over about 2 m in the approach lane (the forest's trees and the grounds' edge line).
func test_scene_approach_lane_is_felled() -> void:
	var st: SceneState = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).get_state()
	var lane: Rect2 = MapAirfieldGen.APPROACH_LANE
	var seen: int = 0
	for i: int in st.get_node_count():
		var nm: String = String(st.get_node_name(i))
		if nm != "AirfieldForest" and nm != "EdgeTrees":
			continue
		for k: int in st.get_node_property_count(i):
			var pn: String = String(st.get_node_property_name(i, k))
			if pn == "spruces" or pn == "birches":
				seen += 1
				for xf: Transform3D in st.get_node_property_value(i, k):
					assert_false(lane.has_point(Vector2(xf.origin.x, xf.origin.z)), "%s: no tree in the approach lane (%s)" % [nm, str(xf.origin)])
	assert_gte(seen, 4, "the forest's and the edge line's trees were read")

func test_scene_has_the_lights() -> void:
	var st: SceneState = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).get_state()
	var names: Dictionary = {}
	for i: int in st.get_node_count():
		names[String(st.get_node_name(i))] = true
	assert_true(names.has("AirfieldLights"), "the map has AirfieldLights")
	assert_true(names.has("PartsBoard"), "and the parts chalkboard")
	assert_true(names.has("AfH1WorkKey"), "and hangar one's work light")
	assert_true(names.has("AfH1Probe"), "and the reflection probe over the jet")
	for gone: String in ["AfHall1LampA", "AfHall2LampA", "OutAfRunwayLampE"]:
		assert_false(names.has(gone), "T-295's %s is replaced" % gone)
