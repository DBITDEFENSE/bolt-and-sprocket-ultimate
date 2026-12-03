class_name JetPerf
extends RefCounted
## UPDATE 27b (T-373, the owner: "while flying theres some lag especially going fast"): the flight's performance
## helpers. Numbers: data/gravelight/jet_perf.json.
##
##   counters     the ground queries of the flight code count here (rays: physics ray casts; terrain: LandscapeTerrain
##                height samples), so a tool (gravelight/tools_src/perf_flight.gd) can say how many a tick costs.
##                Counting is an integer add; nothing here allocates.
##   terrain cap  the highest the open country can stand in a cell (terrain_cap.cell_m square): the highest of a grid
##                of samples over it, plus the largest step between two neighbouring samples (the most the ground can
##                rise between them where it is smooth), plus margin_m. Made the first time a query needs the cell (at
##                most cells_per_tick new cells a physics tick; past that the answer is INF, "not known": the caller
##                samples the ground as before), then kept for the map (the terrain is the same every flight). The bomb
##                sight (JetBombsight.predict) skips the terrain under every part of a bomb's path that is clear of
##                it. Not used while a test swaps the terrain's function (LandscapeTerrain.height_fn).

## Tools: hold this section's switches off (perf_flight --jetperf=off, the A/B): the bomb sight's old sweep.
static var disabled: bool = false
## Tests: the cells a tick may make (< 0: the table's cells_per_tick).
static var budget_override: int = -1
static var rays: int = 0
static var terrain: int = 0

static var _sp_frame: int = -1
static var _sp_max: float = 3.0
static var _sp_min_size: float = 0.05
static var _sp_floor: float = 40.0
static var _sp_groups: Array[StringName] = []
static var _cap: Dictionary = {}          # Vector2i cell -> metres
static var _cap_key: int = 0
static var _cap_frame: int = -1
static var _cap_built: int = 0
static var _cell_m: float = 0.0
static var _samples: int = 0
static var _margin: float = 0.0
static var _per_tick: int = 0


# ================================================================== flight-time switches

## T-373: metres of distance per metre of size at which a small thing is cut in flight (FlightView applies it as the
## flight camera comes on and puts every value back as it goes): small_props.min_px pixels at 720p under `fov_deg`;
## 0 when the switch is off (small_props.on false, or `disabled`).
static func small_reach(fov_deg: float) -> float:
	var c: Dictionary = cfg().get("small_props", {})
	if disabled or not bool(c.get("on", false)):
		return 0.0
	return FlightView.pixel_reach(fov_deg, float(c.get("min_px", 2.0)))


## T-373: the flight cut-off for a thing whose world box is `box` (`reach`: small_reach): its longest side x reach, never
## under floor_m; -1 when it is not small (max_m and over) or has no size to judge (a box under min_size_m).
static func small_cut(box: AABB, reach: float) -> float:
	_sp_read()
	var big: float = box.get_longest_axis_size()
	if reach <= 0.0 or big >= _sp_max or big < _sp_min_size:
		return -1.0
	return maxf(_sp_floor, big * reach)


## T-373: is `n` kept whole in flight (it and all under it keep their ranges): what the pilot fights (the dead, the
## demons, every air or ground target: JetTargets.GROUP) and what is drawn at any distance on purpose (small_props
## keep_groups: the airfield's lamps, group airfield_glow).
static func fought(n: Node) -> bool:
	if n is Zombie or n is Nachtmahr or n.is_in_group(JetTargets.GROUP):
		return true
	_sp_read()
	for g: StringName in _sp_groups:
		if n.is_in_group(g):
			return true
	return false


## small_props read once a frame (FlightView asks for every node of the map in one frame).
static func _sp_read() -> void:
	var fr: int = Engine.get_process_frames()
	if fr == _sp_frame:
		return
	_sp_frame = fr
	var c: Dictionary = cfg().get("small_props", {})
	_sp_max = float(c.get("max_m", 3.0))
	_sp_min_size = float(c.get("min_size_m", 0.05))
	_sp_floor = float(c.get("floor_m", 40.0))
	_sp_groups.clear()
	for g: Variant in c.get("keep_groups", []):
		_sp_groups.append(StringName(str(g)))


static func reset_counts() -> void:
	rays = 0
	terrain = 0


static func cfg() -> Dictionary:
	return GLData.table("jet_perf")


# ================================================================== the terrain cap

## The highest the open country can stand anywhere in the box between (ax, az) and (bx, bz); INF when that is not known
## (a cell not made yet and this tick's budget spent, or a test's own terrain function).
static func terrain_cap_box(ax: float, az: float, bx: float, bz: float) -> float:
	if not _cap_ready():
		return INF
	var ix0: int = floori(minf(ax, bx) / _cell_m)
	var ix1: int = floori(maxf(ax, bx) / _cell_m)
	var iz0: int = floori(minf(az, bz) / _cell_m)
	var iz1: int = floori(maxf(az, bz) / _cell_m)
	var m: float = -INF
	for iz: int in range(iz0, iz1 + 1):
		for ix: int in range(ix0, ix1 + 1):
			var c: float = _cell(ix, iz)
			if c == INF:
				return INF
			m = maxf(m, c)
	return m


## Makes the cells under the straight line from `a` to `b` (x, z) while this tick's budget lasts, nearest `a` first;
## the ones already made cost a lookup each. The bomb sight calls it on the ticks it does not predict, with its point
## and the drop point (a bomb's path is straight seen from above), so the next prediction finds its cells made.
static func warm_cap_line(a: Vector2, b: Vector2) -> void:
	if not _cap_ready() or not a.is_finite() or not b.is_finite():
		return
	var n: int = mini(400, int(ceil(a.distance_to(b) / (_cell_m * 0.5))) + 1)
	for i: int in n + 1:
		if _cap_built >= _per_tick:
			return
		var p: Vector2 = a.lerp(b, float(i) / float(maxi(1, n)))
		_cell(floori(p.x / _cell_m), floori(p.y / _cell_m))


## The cap of the cell holding (x, z) (INF: not known).
static func terrain_cap(x: float, z: float) -> float:
	if not _cap_ready():
		return INF
	return _cell(floori(x / _cell_m), floori(z / _cell_m))


## Cells made so far (tests, the tool).
static func cap_cells() -> int:
	return _cap.size()


## Forgets every cell (tests).
static func cap_clear() -> void:
	_cap.clear()
	_cap_key = 0
	_cap_frame = -1


static func _cap_ready() -> bool:
	if LandscapeTerrain.height_fn.is_valid():
		return false
	var fr: int = Engine.get_physics_frames()
	if fr != _cap_frame or _cell_m <= 0.0:
		_cap_frame = fr
		_cap_built = 0
		var c: Dictionary = cfg().get("terrain_cap", {})
		_cell_m = maxf(4.0, float(c.get("cell_m", 50.0)))
		_samples = maxi(2, int(c.get("samples", 6)))
		_margin = float(c.get("margin_m", 1.5))
		_per_tick = maxi(0, int(c.get("cells_per_tick", 3)))
		var key: int = hash([LandscapeTerrain.CENTER, LandscapeTerrain.ANNEX, LandscapeTerrain.STRIP_ON, _cell_m, _samples, _margin])
		if key != _cap_key:
			_cap.clear()
			_cap_key = key
	if budget_override >= 0:
		_per_tick = budget_override
	return true


static func _cell(ix: int, iz: int) -> float:
	var key: Vector2i = Vector2i(ix, iz)
	var got: Variant = _cap.get(key, null)
	if got != null:
		return float(got)
	if _cap_built >= _per_tick:
		return INF
	_cap_built += 1
	var n: int = _samples
	var step: float = _cell_m / float(n - 1)
	var x0: float = float(ix) * _cell_m
	var z0: float = float(iz) * _cell_m
	var hs: PackedFloat32Array = PackedFloat32Array()
	hs.resize(n * n)
	var top: float = -INF
	for j: int in n:
		for i: int in n:
			var h: float = LandscapeTerrain.ground_height(x0 + float(i) * step, z0 + float(j) * step)
			hs[j * n + i] = h
			top = maxf(top, h)
	var rise: float = 0.0
	for j: int in n:
		for i: int in n:
			if i + 1 < n:
				rise = maxf(rise, absf(hs[j * n + i + 1] - hs[j * n + i]))
			if j + 1 < n:
				rise = maxf(rise, absf(hs[(j + 1) * n + i] - hs[j * n + i]))
	var cap: float = top + rise + _margin
	_cap[key] = cap
	return cap
