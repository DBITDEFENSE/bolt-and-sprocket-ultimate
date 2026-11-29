extends GutTest
## T-295: Map 0's airfield (MapAirfieldGen) and the Ho 229 (Ho229Airframe, Ho229Part, AirfieldGenerator): the layout's
## rules, the parts and their fitting, the scene's doors, zones, navmesh region and pickups.

const FLAGS: Array[StringName] = [&"ho229_found", &"ho229_fitted", &"ho229_flyable", &"ho229_flown", &"airfield_power"]

var _scene_state: SceneState


func _clear_flags() -> void:
	for f: StringName in FLAGS:
		GameState.flags.erase(f)
	for pid: StringName in Ho229Airframe.PARTS:
		GameState.flags.erase(StringName("part_" + String(pid)))
		GameState.flags.erase(Ho229Airframe.fit_flag(pid))


func before_each() -> void:
	_clear_flags()


func after_all() -> void:
	_clear_flags()


# ------------------------------------------------------------------ the generator's copies and the layout

func test_the_generators_copies_match() -> void:
	assert_eq(MapAirfieldGen.JET_BOXES, Ho229Airframe.BODY_BOXES, "the bake footprint is the jet's collider")
	assert_eq(MapAirfieldGen.POWER_FLAG, AirfieldGenerator.FLAG, "hangar two's door waits for the generator's flag")


func test_layout() -> void:
	var f: Rect2 = MapAirfieldGen.FIELD
	var t: Rect2 = MapAirfieldGen.TRACK
	assert_almost_eq(t.position.x + t.size.x, -20.0, 0.01, "the firebreak starts at the grounds' west fence")
	assert_almost_eq(f.end.x, t.position.x, 0.01, "the field starts where the firebreak ends")
	assert_true(t.has_point(Vector2(MapAirfieldGen.GATE.x - 0.5, MapAirfieldGen.GATE.z)), "the gate opens onto the firebreak")
	for h: Rect2 in [MapAirfieldGen.HANGAR_1, MapAirfieldGen.HANGAR_2]:
		assert_true(f.encloses(h.grow(4.0)), "a hangar %s stands inside the field with room round it" % str(h))
		assert_false(h.intersects(MapAirfieldGen.RUNWAY), "no hangar on the runway")
	assert_false(MapAirfieldGen.HANGAR_1.intersects(MapAirfieldGen.HANGAR_2), "the hangars apart")
	assert_true(f.encloses(MapAirfieldGen.RUNWAY), "the runway is on the field")
	assert_gte(MapAirfieldGen.RUNWAY.size.x, 100.0, "a runway of 100 m or more")
	assert_true(MapAirfieldGen.RUNWAY.has_point(Vector2(MapAirfieldGen.TAKEOFF_POS.x, MapAirfieldGen.TAKEOFF_POS.z)), "the take-off spot is on the runway")
	assert_true(MapAirfieldGen.hangar_inner(MapAirfieldGen.HANGAR_1).has_point(Vector2(MapAirfieldGen.JET_POS.x, MapAirfieldGen.JET_POS.z)), "the jet stands in hangar one")
	# the jet fits through hangar one's door (its span across the opening)
	assert_gte(MapAirfieldGen.H1_DOOR.y - MapAirfieldGen.H1_DOOR.x, 17.5, "hangar one's door is wider than the jet's 16.8 m span")
	assert_lt(2.8, MapAirfieldGen.H1_DOOR_H, "and taller than it")


func test_pockets_and_annex() -> void:
	var a: Rect2 = MapAirfieldGen.ANNEX
	assert_true(LandscapeTerrain.DEFAULT_ANNEX.has(a), "the terrain has a hole under the airfield")
	assert_eq(fmod(a.position.x, LandscapeTerrain.CELL), 0.0, "on the terrain lattice")
	assert_eq(fmod(a.position.y, LandscapeTerrain.CELL), 0.0)
	assert_eq(fmod(a.size.x, LandscapeTerrain.CELL), 0.0)
	assert_eq(fmod(a.size.y, LandscapeTerrain.CELL), 0.0)
	var f: Rect2 = MapAirfieldGen.FIELD
	assert_true(a.encloses(Rect2(f.position.x, f.position.y, -45.0 - f.position.x, f.size.y)), "the flat ground covers the field west of the old slab")
	for pk: Rect2 in MapAirfieldGen.pockets():
		assert_true(a.encloses(pk) or pk.position.x > -45.0, "pocket %s on flat ground" % str(pk))
		assert_false(pk.intersects(MapAirfieldGen.FIELD.grow(-0.01)) or pk.intersects(MapAirfieldGen.TRACK.grow(-0.01)), "pocket %s outside the walls" % str(pk))
	# nothing of the airfield lies on the west road north of it
	assert_gt(a.position.y, -7.0, "the annex keeps clear of the west road (z about -8)")


func test_field_rects_tile_the_field_round_the_hangars() -> void:
	var area: float = 0.0
	for r: Rect2 in MapAirfieldGen.field_rects():
		area += r.get_area()
		for h: Rect2 in [MapAirfieldGen.HANGAR_1, MapAirfieldGen.HANGAR_2]:
			assert_false(r.intersects(h.grow(-0.01)), "open ground %s does not cover a hangar" % str(r))
	var want: float = MapAirfieldGen.FIELD.get_area() - MapAirfieldGen.HANGAR_1.get_area() - MapAirfieldGen.HANGAR_2.get_area()
	assert_almost_eq(area, want, 0.5, "the open ground is the field minus the hangars")


func test_part_spots() -> void:
	var ids: Array[StringName] = []
	for ps: Array in MapAirfieldGen.PART_SPOTS:
		ids.append(ps[0])
		var p: Vector3 = ps[1]
		var on_field: bool = MapAirfieldGen.FIELD.has_point(Vector2(p.x, p.z))
		var on_grounds: bool = p.x > -20.0 and p.x < 60.0 and p.z > -30.0 and p.z < 64.0
		assert_true(on_field or on_grounds, "%s lies on the field or the grounds" % ps[0])
		assert_false(MapAirfieldGen.RUNWAY.grow(1.0).has_point(Vector2(p.x, p.z)), "%s is not on the runway" % ps[0])
	ids.sort()
	var want: Array[StringName] = Ho229Airframe.PARTS.duplicate()
	want.sort()
	assert_eq(ids, want, "one spot per part")
	var in_h2: int = 0
	var on_grounds_n: int = 0
	for ps2: Array in MapAirfieldGen.PART_SPOTS:
		var q: Vector3 = ps2[1]
		if MapAirfieldGen.hangar_inner(MapAirfieldGen.HANGAR_2).has_point(Vector2(q.x, q.z)):
			in_h2 += 1
		if q.x > -20.0:
			on_grounds_n += 1
	assert_eq(in_h2, 1, "one part waits in hangar two (behind the generator task)")
	assert_eq(on_grounds_n, 1, "one part lies out on the grounds")


# ------------------------------------------------------------------ the parts and the jet

func test_the_buildable() -> void:
	assert_eq(BuildablePart.buildable_of(&"ho_canopy"), &"ho229")
	assert_eq(BuildablePart.parts_of(&"ho229"), Ho229Airframe.PARTS as Array, "the buildable's parts are the jet's")
	for pid: StringName in Ho229Airframe.PARTS:
		assert_true(BuildablePart.NAMES.has(pid), "%s has a name" % pid)
		assert_true(Ho229Airframe.PART_NODES.has(pid), "%s has a node on the model" % pid)


func test_fitting() -> void:
	var jet: Ho229Airframe = Ho229Airframe.new()
	add_child_autofree(jet)
	watch_signals(jet)
	assert_false(jet.is_flyable())
	assert_eq(jet.next_to_fit(), &"", "nothing to fit before a part is found")
	assert_false(jet.can_interact(null))
	assert_false(jet.install(&"ho_canopy"), "a part not found cannot be fitted")
	GameState.set_flag(&"part_ho_canopy", true)
	assert_eq(jet.next_to_fit(), &"ho_canopy")
	assert_true(jet.can_interact(null))
	jet.interact(null)
	assert_true(Ho229Airframe.is_fitted(&"ho_canopy"), "use fits the part found")
	assert_eq(int(GameState.flags.get(&"ho229_fitted", 0)), 1)
	assert_false(jet.install(&"ho_canopy"), "not twice")
	for pid: StringName in Ho229Airframe.PARTS:
		GameState.set_flag(StringName("part_" + String(pid)), true)
	for i: int in 4:
		jet.interact(null)
	assert_eq(Ho229Airframe.fitted_count(), 5)
	assert_true(jet.is_flyable(), "all five in: flyable")
	assert_true(GameState.has_flag(&"ho229_flyable"))
	assert_signal_emitted(jet, "repaired")
	assert_signal_emit_count(jet, "part_fitted", 5)
	assert_eq(jet.net_local(), false, "fitting and flying both run on the host (T-295 review: JetHub mirrors the start to the pilot's machine)")
	assert_almost_eq(jet.hold_time(null), Ho229Airframe.FLY_HOLD_SECONDS, 0.001)


func test_model_parts_show_as_fitted() -> void:
	var jet: Ho229Airframe = Ho229Airframe.new()
	add_child_autofree(jet)
	if jet.model_root() == null or WorldArt.part(jet.model_root(), "engine_l") == null:
		pending("the Ho 229 GLB is not imported in this checkout")
		return
	for pid: StringName in Ho229Airframe.PARTS:
		assert_false(WorldArt.part(jet.model_root(), str(Ho229Airframe.PART_NODES[pid])).visible, "%s hidden on the stripped jet" % pid)
	assert_true(WorldArt.part(jet.model_root(), "Jacks").visible, "it stands on jacks")
	for a: String in ["Seat", "Gun_L", "Gun_R", "Exhaust_L", "Exhaust_R", "Hardpoint_L", "Hardpoint_R", "NoseTip", "TailCentre"]:
		assert_not_null(jet.anchor(a), "anchor %s for the flight" % a)
	jet.install(&"ho_nose_gear", true)
	jet.install(&"ho_main_gear", true)
	assert_true(WorldArt.part(jet.model_root(), "nose_gear").visible)
	assert_false(WorldArt.part(jet.model_root(), "Jacks").visible, "on its own wheels: the jacks go")
	jet.set_solid(false)
	assert_eq((jet.get_node("Ho229Body") as StaticBody3D).collision_layer, 0, "set_solid(false) clears its collider")


func test_generator() -> void:
	var gen: AirfieldGenerator = AirfieldGenerator.new()
	add_child_autofree(gen)
	assert_false(AirfieldGenerator.is_running())
	assert_true(gen.can_interact(null))
	gen.interact(null)
	assert_true(AirfieldGenerator.is_running())
	assert_false(gen.can_interact(null), "a one-time task")
	assert_eq(gen.get_prompt(null), "")


# ------------------------------------------------------------------ the scene

func _state() -> SceneState:
	if _scene_state == null:
		_scene_state = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).get_state()
	return _scene_state


func _node_props(node_name: String) -> Dictionary:
	var st: SceneState = _state()
	for i: int in st.get_node_count():
		if String(st.get_node_name(i)) == node_name:
			var out: Dictionary = {}
			for k: int in st.get_node_property_count(i):
				out[String(st.get_node_property_name(i, k))] = st.get_node_property_value(i, k)
			return out
	return {}


func test_scene_doors_and_nodes() -> void:
	var gate: Dictionary = _node_props("Door_Airfield")
	assert_false(gate.is_empty(), "the west gate is in the scene")
	assert_eq(int(gate.get("cost", 0)), 1500, "the gate costs 1500")
	assert_eq(StringName(gate.get("opens_zone", &"")), &"SCHNEISE")
	assert_true(Array(gate.get("also_opens", PackedStringArray())).has("FLUGFELD") and Array(gate.get("also_opens", PackedStringArray())).has("HALLE_EINS"),
		"it opens the field and hangar one too")
	var hd: Dictionary = _node_props("Door_Hangar2")
	assert_eq(int(hd.get("cost", 0)), 1000, "hangar two's door costs 1000")
	assert_eq(StringName(hd.get("opens_zone", &"")), &"HALLE_ZWEI")
	assert_eq(StringName(hd.get("requires_flag", &"")), &"airfield_power", "and wants the generator")
	assert_false(_node_props("Ho229").is_empty(), "the Ho 229 is in the scene")
	assert_false(_node_props("AirfieldGenerator").is_empty(), "the generator is in the scene")
	for pid: StringName in Ho229Airframe.PARTS:
		assert_false(_node_props("Ho229Part_" + String(pid)).is_empty(), "%s's pickup is in the scene" % pid)
	assert_false(_node_props("NavigationAirfield").is_empty(), "the field's navigation region")
	assert_false(_node_props("AfMouthLink0").is_empty(), "the links across the firebreak's mouth")


func test_scene_zones() -> void:
	var st: SceneState = _state()
	var seen: Dictionary = {}
	for i: int in st.get_node_count():
		var nm: String = String(st.get_node_name(i))
		if not nm.begins_with("Zone_") or not nm.contains("_a"):
			continue
		var zid: StringName = &""
		var roam: bool = false
		for k: int in st.get_node_property_count(i):
			match String(st.get_node_property_name(i, k)):
				"zone_id": zid = st.get_node_property_value(i, k)
				"roam": roam = bool(st.get_node_property_value(i, k))
		if zid != &"":
			seen[zid] = seen.get(zid, []) + [roam]
	for z: StringName in [&"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		assert_true(seen.has(z), "zone %s has volumes" % z)
	for r: Variant in seen.get(&"HALLE_EINS", []) + seen.get(&"HALLE_ZWEI", []):
		assert_false(bool(r), "a hangar is indoors (no roam)")
	for r2: Variant in seen.get(&"FLUGFELD", []):
		assert_true(bool(r2), "the field is open ground")
	var ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gravelight/ui.json"))
	var cfg: Dictionary = ui.get("minimap", {})
	assert_true(Array(cfg.get("open_zones", {}).get("map00_crossroads", [])).has("FLUGFELD"), "the minimap counts the field as open ground")
