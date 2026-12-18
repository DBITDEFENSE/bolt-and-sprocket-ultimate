extends RefCounted
const Chart := preload("res://gravelight/world/rocket/strike_chart.gd")
static var tuning := {}

static func config() -> Dictionary:
	if tuning.is_empty():
		tuning = GLData.load_json("res://data/gravelight/strike_routes.json")
	return tuning

static func district(id: StringName, at: Vector3) -> String:
	var pos := Vector2(at.x, at.z)
	if id == Chart.HOME and Chart.INN.has_point(pos):
		return ""
	var nearest := ""
	var best := INF
	var sites: Dictionary = Chart.LANDMARKS.get(id, {})
	for label: String in sites:
		if label == "INN":
			continue
		var d := pos.distance_squared_to(sites[label])
		if d < best:
			best = d
			nearest = label
	return nearest

static func reveal(map: MapRoot, at: Vector3) -> String:
	var site := district(map.map_id, at)
	if site.is_empty():
		return ""
	var name := "Strike_" + site.replace(" ","_")
	if map.has_node(name):
		return ""
	var spec: Dictionary = config().sites[map.map_id][site]
	# Surveyed pairs give late joiners the same interaction paths and
	# positions, even when a player or a moving vehicle occupies a pad.
	var group := Node3D.new()
	group.name = name
	map.add_child(group)
	var points := [Vector3(spec.a[0],spec.a[1],spec.a[2]), Vector3(spec.b[0],spec.b[1],spec.b[2])]
	for i in 2:
		var hatch := preload("res://gravelight/world/rocket/strike_passage.gd").new()
		hatch.map = map
		hatch.site = site
		hatch.name = "Entry" if i == 0 else "Return"
		hatch.position = points[i]
		hatch.destination = points[1-i]
		hatch.zone = StringName(spec.zones[1-i])
		hatch.exit_name = spec.exit if i == 0 else site.capitalize()
		group.add_child(hatch)
		Minimap.add_marker({"pos": points[i], "kind":"note", "label": "Passage to " + hatch.exit_name, "color":Color("ffb74f"), "owner":0, "target":"any"})
	return site
