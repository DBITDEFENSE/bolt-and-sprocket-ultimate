extends Node
## Crossroads environmental event. The console and the interceptable airfield
## launch keep their own state, even during an incoming round-eight strike.
const Chart := preload("res://gravelight/world/rocket/strike_chart.gd")
const INTERVAL := 8
const NOTICE := 5.0
const DESCENT := 0.90
signal arrived(point: Vector3)

var last_round := 0
var point := Vector3.INF
var seconds := -1.0
var _marker := -1
var _visual: Node3D
var _descending := false
var _map: MapRoot
var _rng := RandomNumberGenerator.new()


static func due(number: int, previous: int) -> bool:
	return number > previous and number > 0 and number % INTERVAL == 0


## The returning prop is inverted. Both views use the same accelerating
## animation, sampled from the host countdown rather than accumulated speed.
static func approach(at: Vector3, left: float) -> Vector3:
	var u := clampf(left / DESCENT, 0.0, 1.0)
	return at + Vector3.UP * (13.9 + 117.0 * u * (1.75 - 0.75 * u))


static func incoming_visual(parent: Node, at: Vector3, left: float) -> Node3D:
	var model := V2Model.rocket()
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(model)
	model.global_rotation.z = PI
	model.global_position = approach(at, left)
	Props.smoke(model, Vector3(0,-0.2,0), 0.94, 4.5, 23)
	return model


## Pick a surface district first so the long runway does not absorb most hits.
## The minimap polygons exclude blank margins, cellars and the distant skybox.
static func pick(data: MapData, rng: RandomNumberGenerator, previous := Vector2.INF) -> Vector2:
	if data == null:
		return Vector2.INF
	var districts: Array = []
	for zone: Dictionary in data.zones:
		if zone.y_min > 0.35 or zone.y_max < 0.35:
			continue
		var sections: Array[PackedVector2Array] = []
		var levels: Array = zone.get("ys", [])
		for i in zone.polys.size():
			if i < levels.size() and (levels[i][0] > 0.35 or levels[i][1] < 0.35):
				continue
			var poly: PackedVector2Array = zone.polys[i]
			if poly.size() >= 3:
				sections.append(poly)
		if not sections.is_empty():
			districts.append(sections)
	var fallback := Vector2.INF
	while not districts.is_empty():
		var regions: Array = districts.pop_at(rng.randi_range(0, districts.size() - 1))
		var polygon: PackedVector2Array = regions[rng.randi_range(0, regions.size() - 1)]
		var rect := Rect2(polygon[0], Vector2.ZERO)
		for vertex in polygon:
			rect = rect.expand(vertex)
		for attempt in 12:
			var at := rect.position + rect.size * Vector2(rng.randf(), rng.randf())
			if not Geometry2D.is_point_in_polygon(at, polygon) or not Chart.on_chart(data, at):
				continue
			if not previous.is_finite() or at.distance_squared_to(previous) >= 144.0:
				return at
			fallback = at
	return fallback


static func surface(root: Node3D, at: Vector2) -> Vector3:
	var ground := Vector3(at.x, 0.0, at.y)
	var ray := PhysicsRayQueryParameters3D.create(ground + Vector3.UP * 72.0, ground - Vector3.UP * 0.4, 1)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("position", ground)


func _ready() -> void:
	_map = get_parent().get_parent() as MapRoot
	set_process(false)
	if Net.is_authority():
		GLBus.round_started.connect(_round)


func _round(number: int, _special: bool) -> void:
	if not Net.is_authority() or not due(number, last_round) or _departing():
		return
	var at := pick(MapData.for_map(Chart.HOME), _rng, Vector2(point.x, point.z))
	if not at.is_finite():
		return
	last_round = number
	var site := surface(_map, at)
	net_warning(site, NOTICE)
	Net.mirror(self, &"net_warning", [site, NOTICE])


func _departing() -> bool:
	return get_parent().bomber.departing or GameState.phase != GameState.Phase.PLAYING


func net_warning(site: Vector3, duration: float) -> void:
	finish()
	point = site
	seconds = duration
	var data := MapData.for_map(Chart.HOME)
	var district := data.zone_label_at(Vector3(site.x, 0.35, site.z))
	_marker = Minimap.add_marker({"pos":site, "kind":"danger", "label":"Incoming", "color":Color("ff8051"), "owner":0, "target":"any"})
	var inn: bool = Chart.INN.has_point(Vector2(site.x, site.z)) and not get_parent().destroyed
	var label := "INN COLLAPSE   /   GET OUTSIDE" if inn else "INCOMING   /   " + district.to_upper()
	_map.hud.show_banner(label, minf(duration, 3.0))
	AudioDirector.play_2d("a1_siren", -6.0)
	set_process(true)


func _process(delta: float) -> void:
	if _departing():
		finish()
		return
	seconds = maxf(seconds - delta, 0.0)
	if seconds <= DESCENT and not _descending:
		_descending = true
		AudioDirector.play_3d("war_plane_down", point, 3.0)
		if seconds > 0.0 and DisplayServer.get_name() != "headless":
			_visual = incoming_visual(self, point, seconds)
	if is_instance_valid(_visual):
		_visual.global_position = approach(point, seconds)
	if seconds <= 0.0:
		finish()
		if Net.is_authority():
			arrived.emit(point)


func finish() -> void:
	set_process(false)
	if _marker >= 0 and MapState.current() != null:
		MapState.current().remove_marker(_marker)
	_marker = -1
	if is_instance_valid(_visual):
		_visual.queue_free()
	_visual = null
	_descending = false
	seconds = -1.0
