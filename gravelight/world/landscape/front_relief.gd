extends RefCounted
## One immutable cut for the Inn's terrain, flight height queries, treelines
## and mist. Inputs are copied once so the far-country jobs need no scene tree.
var _road := PackedVector2Array()
var _road_bounds: Rect2
var _shelf: Rect2
var _strip: Rect2
var _shafts: Array[Rect2] = []
var _bank_slope: float
var _approach_slope: float
var _road_cut: float
var _road_props: float


func _init(links: Dictionary, cfg: Dictionary) -> void:
	var offset := Vector2(links.valley_origin[0], links.valley_origin[2])
	_shelf = Rect2(KaltenTerrain.SHELF_MIN + offset, KaltenTerrain.SHELF_MAX - KaltenTerrain.SHELF_MIN).grow(cfg.shelf_pad_m)
	var r: Array = links.strip_rect
	_strip = Rect2(r[0], r[1], r[2], r[3]).grow(cfg.strip_pad_m)
	for s: Array in cfg.shafts:
		_shafts.append(Rect2(Vector2(s[0], s[1]) + offset, Vector2(s[2], s[3])))
	_bank_slope = cfg.bank_slope
	_approach_slope = cfg.approach_slope
	_road_cut = cfg.road_cut_m
	_road_props = cfg.road_props_m
	# The first point is already in the open Inn yard, inside the baked play space.
	for i: int in range(1, links.road.points.size()):
		var pt: Array = links.road.points[i]
		var xz := Vector2(pt[0], pt[2])
		_road_bounds = Rect2(xz, Vector2.ZERO) if _road.is_empty() else _road_bounds.expand(xz)
		_road.append(xz)
	_road_bounds = _road_bounds.grow(_road_cut + 50.0)


func _road_distance(p: Vector2) -> float:
	var distance := INF
	for i: int in range(1, _road.size()):
		distance = minf(distance, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, _road[i-1], _road[i])))
	return sqrt(distance)


func by_road(p: Vector3) -> bool:
	var xz := Vector2(p.x, p.z)
	return _road_bounds.has_point(xz) and _road_distance(xz) < _road_props


func open_shaft(p: Vector2) -> bool:
	for shaft: Rect2 in _shafts:
		if shaft.has_point(p):
			return true
	return false


func cap(x: float, z: float) -> float:
	var across := maxf(0.0, maxf(_strip.position.y - z, z - _strip.end.y))
	# The western final crosses the Inn's southwest ridge. Grade both
	# approaches through the mountains, blending back into the distant
	# range beyond the western circuit.
	var west := maxf(0.0, _strip.position.x - x)
	var along := maxf(west, x - _strip.end.x)
	var distant := maxf(0.0, west - _strip.size.x * 2.0)
	var runway := (across + distant) * _bank_slope + (along - distant) * _approach_slope
	var dx := maxf(0.0, maxf(_shelf.position.x - x, x - _shelf.end.x))
	var dz := maxf(0.0, maxf(_shelf.position.y - z, z - _shelf.end.y))
	var h := minf(runway, (dx + dz) * _bank_slope)
	var p := Vector2(x, z)
	if _road_bounds.has_point(p):
		h = minf(h, maxf(0.0, _road_distance(p) - _road_cut) * _bank_slope)
	return h
