extends GutTest
## T-383 (UPDATE 28, the owner's list item 4: "today only the Inn deals its tonic machines to new places every match.
## The other maps should too."). The deal (T-251 PerkLayout / PerkShuffle) reached Kaltenbrunn (T-272), Totenhafen
## (T-273) and the four Fernflug acts (T-274) after the owner wrote the list; this pins it for every map but the Inn:
## every map with tonic machines has a row in perk_layout.json and more candidate places than dealt machines; every
## machine the row deals is in the scene; every place is legal (its floor is cut out of the baked navmesh, the floor in
## front of it is on it, it takes a machine on some seed, the deal keeps the rules on every seed); two seeds give two
## layouts; and a co-op late joiner, who dealt from another seed, ends with the host's layout as soon as it reads the
## host's seed (NetMatch "pl" -> PerkLayout._net_apply). The live walk of every place on every map (the use point
## reached on the navmesh from the spawn, room to stand, the machine in sight) is smoke_u28_tonic_places.

const MAPS: Dictionary = {
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
const SPOT_D: float = 1.2
const SEEDS: int = 300

var _rules: Dictionary = {}
var _rows: Dictionary = {}        # map key -> spot rows read from the scene file (PerkSpot nodes only)


func before_all() -> void:
	_rules = PerkLayout.rules()
	for key: String in MAPS.keys():
		_rows[key] = PerkLayout.scene_spot_rows(str(MAPS[key]))


func test_every_map_but_the_inn_deals_its_machines() -> void:
	var maps: Dictionary = _rules.get("maps", {})
	for key: String in MAPS.keys():
		assert_true(maps.has(key), "%s has a row in perk_layout.json" % key)
		var ids: Array = (maps.get(key, {}) as Dictionary).get("perks", [])
		var spots: Array = _rows[key]
		assert_gt(ids.size(), 3, "%s deals its machines (%d)" % [key, ids.size()])
		assert_gt(spots.size(), ids.size(), "%s: more candidate places (%d) than dealt machines (%d)" % [key, spots.size(), ids.size()])
		# every dealt machine is in the scene
		var st: SceneState = (load(str(MAPS[key])) as PackedScene).get_state()
		var in_scene: Dictionary = {}
		for i: int in st.get_node_count():
			var machine: bool = false
			var pid0: String = "ironhide_stout"   # PerkMachine.perk_id's default is not written to the scene
			for j: int in st.get_node_property_count(i):
				var pn: String = String(st.get_node_property_name(i, j))
				var pv: Variant = st.get_node_property_value(i, j)
				if pn == "script" and pv is Script and (pv as Script).resource_path.ends_with("perk_machine.gd"):
					machine = true
				elif pn == "perk_id":
					pid0 = String(pv)
			if machine:
				in_scene[pid0] = true
		for pid: String in ids:
			assert_true(in_scene.has(pid), "%s: the dealt machine %s is in the scene" % [key, pid])


func test_every_place_is_legal_on_every_seed() -> void:
	for key: String in MAPS.keys():
		var spots: Array = _rows[key]
		var perks: Array = PerkLayout.map_perk_rows(key)
		var used: Dictionary = {}
		var bad: PackedStringArray = []
		for k: int in SEEDS:
			var s: int = k * 104729 + 7
			var deal: Dictionary = PerkShuffle.assign(s, spots, perks, _rules)
			if deal.size() != perks.size() or not PerkShuffle.valid(deal, spots, perks, _rules):
				bad.append("seed %d: no valid deal" % s)
				continue
			for pid: String in deal.keys():
				used[str(deal[pid])] = true
		assert_eq(bad.size(), 0, "%s: %s" % [key, "; ".join(bad.slice(0, 4))])
		assert_eq(used.size(), spots.size(), "%s: every place takes a machine on some seed (%d of %d)" % [key, used.size(), spots.size()])
		var ids: Dictionary = {}
		for r: Dictionary in spots:
			assert_false(ids.has(r["id"]), "%s: the place id %s is unique" % [key, r["id"]])
			ids[r["id"]] = true


func test_every_place_has_its_floor_off_the_navmesh_and_its_front_on_it() -> void:
	for key: String in MAPS.keys():
		var map: Node = (load(str(MAPS[key])) as PackedScene).instantiate()
		var regions: Array = map.find_children("*", "NavigationRegion3D", true, false)
		var bad: PackedStringArray = []
		for n: Node in map.find_children("*", "", true, false):
			var ps: PerkSpot = n as PerkSpot
			if ps == null:
				continue
			var xf: Transform3D = _gxf(ps)
			var floor_p: Vector3 = xf.origin
			# (where a player stands to use it: 0.7 m past the deepest machine's face, or 1 m past a use box, Totenhafen's
			# tower floor reaches the second only)
			var front: Vector3 = xf * Vector3(0, 0, -(SPOT_D * 0.5 + 0.7))
			if not _on_any(regions, front):
				front = xf * Vector3(0, 0, -(SPOT_D * 0.5 + 1.0))
			if _on_any(regions, floor_p):
				bad.append("%s: its floor is on the navmesh" % ps.spot_id)
			if not _on_any(regions, front):
				bad.append("%s: the floor in front of it is off the navmesh" % ps.spot_id)
		map.free()
		assert_eq(bad.size(), 0, "%s: %s" % [key, "; ".join(bad)])


func test_two_seeds_give_two_layouts() -> void:
	for key: String in MAPS.keys():
		var spots: Array = _rows[key]
		var perks: Array = PerkLayout.map_perk_rows(key)
		var a: Dictionary = PerkShuffle.assign(1001, spots, perks, _rules)
		var b: Dictionary = PerkShuffle.assign(1002, spots, perks, _rules)
		assert_eq(a, PerkShuffle.assign(1001, spots, perks, _rules), "%s: the same seed deals the same" % key)
		var moved: int = 0
		for pid: String in a.keys():
			if a[pid] != b.get(pid, ""):
				moved += 1
		assert_gte(moved, 2, "%s: another seed puts machines elsewhere (%d of %d moved)" % [key, moved, a.size()])


## Two copies of Totenhafen's places and machines (a host's and a late joiner's), each with its own PerkLayout.
func test_a_late_joiner_reads_the_hosts_layout() -> void:
	var host: Node3D = _holder("map02")
	var joiner: Node3D = _holder("map02")
	await get_tree().process_frame
	var pl_h: PerkLayout = _layout(host)
	var pl_j: PerkLayout = _layout(joiner)
	pl_h.apply(4242)
	pl_j.apply(77)   # the joiner started from its own seed
	assert_ne(pl_h.deal, pl_j.deal, "two seeds, two deals")
	pl_j._net_apply(pl_h.seed_value)   # what NetMatch does when the host's snapshot names another seed ("pl")
	assert_eq(pl_j.seed_value, 4242, "the joiner took the host's seed")
	assert_eq(pl_j.deal, pl_h.deal, "and deals what the host dealt")
	var same: int = 0
	for pid: String in pl_h.deal.keys():
		var mh: Node3D = _machine(host, pid)
		var mj: Node3D = _machine(joiner, pid)
		if mh != null and mj != null and (host.global_transform.affine_inverse() * mh.global_position).distance_to(joiner.global_transform.affine_inverse() * mj.global_position) < 0.01:
			same += 1
	assert_eq(same, pl_h.deal.size(), "every machine stands where the host's does (%d of %d)" % [same, pl_h.deal.size()])
	pl_j._net_apply(4242)
	assert_eq(pl_j.deal, pl_h.deal, "a repeat of the same seed changes nothing")
	assert_true((load("res://gravelight/net/net_match.gd") as GDScript).get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "_perk_seed"),
		"the host's state snapshot carries the deal's seed")


func _holder(key: String) -> Node3D:
	var gd: GDScript = GDScript.new()
	gd.source_code = "extends Node3D\nvar map_id: StringName = &\"%s_test\"\n" % key
	gd.reload()
	var h: Node3D = Node3D.new()
	h.set_script(gd)
	add_child_autofree(h)
	var map: Node = (load(str(MAPS[key])) as PackedScene).instantiate()
	var keep: Array[Node] = []
	for n: Node in map.find_children("*", "", true, false):
		if n is PerkSpot or n is PerkMachine:
			keep.append(n)
	for n2: Node in keep:
		var xf: Transform3D = _gxf(n2 as Node3D)
		n2.get_parent().remove_child(n2)
		n2.owner = null
		h.add_child(n2)
		(n2 as Node3D).transform = xf
	map.free()
	return h


func _layout(h: Node3D) -> PerkLayout:
	var pl: PerkLayout = PerkLayout.new()
	pl._map = h
	h.add_child(pl)
	pl._collect()
	return pl


func _machine(h: Node3D, pid: String) -> Node3D:
	for c: Node in h.get_children():
		if c is PerkMachine and String((c as PerkMachine).perk_id) == pid:
			return c as Node3D
	return null


static func _gxf(n: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _on_any(regions: Array, p: Vector3) -> bool:
	for r: Node in regions:
		var reg: NavigationRegion3D = r as NavigationRegion3D
		if reg == null or not reg.enabled or reg.navigation_mesh == null:
			continue
		var rx: Transform3D = _gxf(reg)
		var nm: NavigationMesh = reg.navigation_mesh
		var v: PackedVector3Array = nm.get_vertices()
		for i: int in nm.get_polygon_count():
			var poly: PackedInt32Array = nm.get_polygon(i)
			var pts: PackedVector2Array = []
			var ys: float = 0.0
			for k: int in poly:
				var w: Vector3 = rx * v[k]
				pts.append(Vector2(w.x, w.z))
				ys += w.y
			if absf(ys / float(poly.size()) - p.y) > 0.6:
				continue
			if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), pts):
				return true
	return false
