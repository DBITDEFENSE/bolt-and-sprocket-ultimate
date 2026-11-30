extends RefCounted
## T-334 (UPDATE 23 §4): what of the map a flight camera does not see, and why. One call per camera position;
## flight_capture.gd (the BEFORE / AFTER sets) and smoke_flight_census.gd (the acceptance) both use it. Headless: it
## reads the scene tree and the culling systems' own state, never the renderer, so the same numbers come out with or
## without a window. No class_name on purpose (a tool); preload it.
##
## Causes, each counted per thing it hides:
##   viewcells       a ViewCells group hidden (ViewCells.is_shown)
##   detail_range    a plain cut-off (an end distance, no begin) under the generators' containers (DetailRange.CONTAINERS)
##                   that the camera is past
##   shadow_proxy    a ShadowProxies batch past its far cut (shadow only: the lit pass is not affected)
##   landscape_range a visibility range under the Landscape past which it is gone (LOD chains that hand over excluded)
##   range:<top>     any other plain cut-off (props, dressing a script built), by the map child it hangs under
##   far_plane       nearer edge of its box beyond the camera's far plane
##   lamp_fade       a lamp faded out by its distance fade (LightRange on Low / Medium)
##   sun_shadow      the key light's shadow reach shorter than the camera's height over the ground
##   occlusion       the viewport culls by occluders (OcclusionWalls)
##   fog             how much of the ground the Environment's fog lets through, and the distance at which it is opaque
##   mist            Landscape mist cards in view lying between the camera and the ground
##   edge            rays through the frustum that point down, would meet the ground plane before the fog closes, and
##                   meet no drawn ground (the map's colliders or the Landscape's terrain meshes) before the far plane

const CONTAINERS: PackedStringArray = ["StaticBatches", "DressBatches", "Dressing", "Dress"]
## Landscape meshes that are ground (what the edge rays may land on).
const GROUND_MESHES: PackedStringArray = ["Terrain", "RidgeBand0", "RidgeBand1"]
const GROUND_META: StringName = &"flight_ground"
const OPAQUE_T: float = 0.02      # the fog lets through less than this: as good as opaque
const RAYS_X: int = 24
const RAYS_Y: int = 14

static var _space: RID = RID()
static var _body: RID = RID()
static var _shapes: Array = []
static var _space_for: int = 0


## The census of `map` from `cam` (current or not). `exclude`: nodes whose subtrees are skipped (the jet, the pilot).
static func run(map: Node3D, cam: Camera3D, exclude: Array = []) -> Dictionary:
	var eye: Vector3 = cam.global_position
	var planes: Array[Plane] = cam.get_frustum()
	var r: Dictionary = {"eye": [snappedf(eye.x, 0.1), snappedf(eye.y, 0.1), snappedf(eye.z, 0.1)], "far": cam.far,
		"alt": snappedf(eye.y - _ground_y(map, eye), 0.1), "causes": {}, "groups": {}, "lamps": {}, "notes": []}
	var env0: Environment = env_of(map, cam)
	var fog_opaque: float = opaque_distance(env0) if env0 != null else INF   # past it the far plane cuts nothing that shows
	var fv: FlightView = FlightView.of(map.get_tree())
	r["profile"] = "flight" if fv != null and fv.active else "ground"
	var mists: Array[Node] = FlightView.mist_cards(map.get_node_or_null("Landscape") as Landscape)
	var skip: Dictionary = {}
	for n: Variant in exclude:
		if is_instance_valid(n):
			skip[(n as Node).get_instance_id()] = true
	var causes: Dictionary = r["causes"]
	var groups: Dictionary = r["groups"]
	var lod_begins: Array = []   # [center, begin] of every far LOD partner (begin > 0)
	var cuts: Array = []          # [gi, cause, group, d]
	var stack: Array[Node] = [map]
	var lamps_on: int = 0
	var lamps_faded: int = 0
	var lamps_view: int = 0
	var viewcells: Array = []
	var suns: Array = []
	var mist_between: int = 0
	var mist_view: int = 0
	var geo_view: int = 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if skip.has(n.get_instance_id()) or n is Player:
			continue
		if n is ViewCells:
			viewcells.append(n)
		for c: Node in n.get_children():
			stack.append(c)
		if n is DirectionalLight3D:
			suns.append(n)
			continue
		if n is OmniLight3D or n is SpotLight3D:
			var l: Light3D = n as Light3D
			if not l.is_visible_in_tree() or l.light_energy <= 0.0:
				continue
			var reach: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
			if not _sphere_in(planes, l.global_position, reach):
				continue
			lamps_view += 1
			var dl: float = eye.distance_to(l.global_position)
			if l.distance_fade_enabled and dl > l.distance_fade_begin + l.distance_fade_length:
				lamps_faded += 1
			else:
				lamps_on += 1
			continue
		if not (n is GeometryInstance3D):
			continue
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var box: AABB = gi.global_transform * _aabb(gi)
		if box.size == Vector3.ZERO:
			continue
		if gi.visibility_range_begin > 0.0:
			lod_begins.append([box.get_center(), gi.visibility_range_begin])
		if not _in_frustum(planes, box):
			continue
		var mi: MeshInstance3D = gi as MeshInstance3D
		if mi != null and mists.has(mi):
			mist_view += 1
			if eye.y > box.end.y + 3.0:
				mist_between += 1
		geo_view += 1
		var d: float = eye.distance_to(box.get_center())
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end and gi.visibility_range_begin <= 0.0:
			cuts.append([gi, _cause(map, gi), _group(map, gi), d])
		elif gi.visibility_range_begin > 0.0 and d < gi.visibility_range_begin:
			pass   # a far LOD while its near partner draws
		elif _near_dist(box, eye) > cam.far and _near_dist(box, eye) < fog_opaque and not (mi != null and String(mi.name) == "SkyDome"):
			_add(causes, groups, "far_plane", _group(map, gi))
	var px_reach: float = FlightView.pixel_reach(cam.fov, float(FlightView.config().get("min_pixels", 1.5)))
	var subpixel: int = 0
	for c: Array in cuts:
		var gi2: GeometryInstance3D = c[0]
		var box2: AABB = gi2.global_transform * _aabb(gi2)
		if _handed_over(lod_begins, box2, gi2.visibility_range_end):
			continue
		if box2.get_longest_axis_size() * px_reach < float(c[3]):
			subpixel += 1   # under min_pixels where it is: nothing a player could see is missing
			continue
		_add(causes, groups, str(c[1]), str(c[2]))
	r["subpixel_cuts"] = subpixel
	for vc: Variant in viewcells:
		var cells: ViewCells = vc as ViewCells
		for g: Variant in cells.groups():
			if not cells.is_shown(str(g)):
				_add(causes, groups, "viewcells", str(g), (cells.members(str(g)) as Array).size())
	r["lamps"] = {"in_view": lamps_view, "lit": lamps_on, "faded": lamps_faded}
	if lamps_faded > 0:
		causes["lamp_fade"] = lamps_faded
	r["geometry_in_view"] = geo_view
	# the key light's shadow
	for s: Variant in suns:
		var sun: DirectionalLight3D = s as DirectionalLight3D
		if not sun.is_visible_in_tree() or not sun.shadow_enabled or sun.light_energy <= 0.0:
			continue
		var reach_m: float = sun.directional_shadow_max_distance
		r["sun"] = {"reach_m": reach_m, "splits": [1, 2, 4][clampi(int(sun.directional_shadow_mode), 0, 2)]}
		if float(r["alt"]) > reach_m * 0.9:
			causes["sun_shadow"] = 1
			(r["notes"] as Array).append("no sun shadow on the ground: reach %.0f m, camera %.0f m up" % [reach_m, float(r["alt"])])
	# occlusion culling
	var vp: Viewport = cam.get_viewport()
	if vp != null and vp.use_occlusion_culling:
		causes["occlusion"] = 1
	# fog
	var env: Environment = env_of(map, cam)
	var inn: Vector3 = Vector3(12.0, 1.0, 20.0)
	var center_hit: Vector3 = eye + (-cam.global_basis.z) * maxf(1.0, eye.y / maxf(0.05, -(-cam.global_basis.z).y))
	r["fog"] = {"mode": "none"}
	if env != null:
		var opaque: float = opaque_distance(env)
		r["fog"] = {"mode": _fog_mode(env), "density": env.fog_density, "volumetric": env.volumetric_fog_density if env.volumetric_fog_enabled else 0.0,
			"to_inn_m": snappedf(eye.distance_to(inn), 1.0), "inn_through": snappedf(transmit(env, eye.distance_to(inn)), 0.001),
			"view_ground_through": snappedf(transmit(env, eye.distance_to(center_hit)), 0.001), "opaque_m": snappedf(opaque, 1.0)}
		if transmit(env, eye.distance_to(inn)) < 0.25:
			causes["fog"] = 1
	if mist_between > 0:
		causes["mist"] = mist_between
	r["mist_in_view"] = mist_view
	# the edge rays
	var e: Dictionary = edge_rays(map, cam, env, exclude)
	r["edge"] = e
	if int(e.get("edge", 0)) > 0:
		causes["edge"] = int(e["edge"])
	return r


## Map groups hidden by ViewCells or a DetailRange cut-off in a census (the acceptance's number).
static func hidden_groups(r: Dictionary) -> int:
	var c: Dictionary = r.get("causes", {})
	return int(c.get("viewcells", 0)) + int(c.get("detail_range", 0))


# ================================================================== the fog

static func env_of(map: Node, cam: Camera3D) -> Environment:
	if cam != null and cam.environment != null:
		return cam.environment
	var we: WorldEnvironment = map.find_child("WorldEnvironment", false, false) as WorldEnvironment if map != null else null
	return we.environment if we != null else null


static func _fog_mode(env: Environment) -> String:
	if not env.fog_enabled:
		return "off"
	return "depth" if env.fog_mode == Environment.FOG_MODE_DEPTH else "exponential"


## The share of the light from `d` metres away that reaches the eye through the Environment's fog (distance fog, and
## the volumetric fog's froxel volume, which everything past its length sees whole). Pure.
static func transmit(env: Environment, d: float) -> float:
	var fog: float = 0.0
	if env.fog_enabled:
		if env.fog_mode == Environment.FOG_MODE_DEPTH:
			var t: float = smoothstep(env.fog_depth_begin, maxf(env.fog_depth_begin + 0.01, env.fog_depth_end), d)
			fog = pow(t, env.fog_depth_curve) * env.fog_density
		else:
			fog = 1.0 - exp(-d * env.fog_density)
	var vol: float = 0.0
	if env.volumetric_fog_enabled:
		vol = 1.0 - exp(-env.volumetric_fog_density * minf(d, env.volumetric_fog_length))
	return clampf((1.0 - fog) * (1.0 - vol), 0.0, 1.0)


## The distance at which the fog lets through less than OPAQUE_T (INF: never).
static func opaque_distance(env: Environment) -> float:
	var d: float = 1.0
	while d < 20000.0:
		if transmit(env, d) < OPAQUE_T:
			return d
		d *= 1.05
	return INF


# ================================================================== the edge rays

## Rays on a RAYS_X x RAYS_Y grid through the frustum. A ray pointing down that would meet the ground plane (y = 0)
## nearer than the fog's opaque distance and the far plane must meet drawn ground first: else it is an edge in frame.
static func edge_rays(map: Node3D, cam: Camera3D, env: Environment, exclude: Array = []) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _land_space(map)
	var world: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	var eye: Vector3 = cam.global_position
	var opaque: float = opaque_distance(env) if env != null else INF
	var limit: float = minf(cam.far, opaque)
	var vp_size: Vector2 = cam.get_viewport().get_visible_rect().size if cam.get_viewport() != null else Vector2(1280, 720)
	var ex: Array[RID] = []
	for n: Variant in exclude:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	var down: int = 0
	var hit_n: int = 0
	var hazed: int = 0
	var edge: int = 0
	var first: Array = []
	for j: int in RAYS_Y:
		for i: int in RAYS_X:
			var px: Vector2 = Vector2((float(i) + 0.5) / RAYS_X * vp_size.x, (float(j) + 0.5) / RAYS_Y * vp_size.y)
			var dir: Vector3 = cam.project_ray_normal(px)
			if dir.y > -0.002:
				continue
			down += 1
			var plane_t: float = eye.y / -dir.y
			var d: float = INF
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + dir * cam.far, 1)
			q.exclude = ex
			var h: Dictionary = world.intersect_ray(q)
			if not h.is_empty() and (h["normal"] as Vector3).y > 0.3:
				d = eye.distance_to(h["position"])
			if space != null:
				var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + dir * cam.far)
				q2.hit_back_faces = true
				var h2: Dictionary = space.intersect_ray(q2)
				if not h2.is_empty():
					d = minf(d, eye.distance_to(h2["position"]))
				# a ray down a shared triangle edge of the concave shape can slip through: a miss is tried twice more,
				# a hair to either side (a real hole is metres wide)
				for jit: Vector3 in [Vector3(0.0007, 0.0, 0.0004), Vector3(-0.0004, 0.0, -0.0007)]:
					if d <= cam.far:
						break
					var q3: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + (dir + jit).normalized() * cam.far)
					q3.hit_back_faces = true
					var h3: Dictionary = space.intersect_ray(q3)
					if not h3.is_empty():
						d = minf(d, eye.distance_to(h3["position"]))
			var at0: Vector3 = eye + dir * plane_t
			if d > limit and plane_t <= limit and LandscapeTerrain.slab_distance(at0.x, at0.z) < 6.0:
				d = plane_t   # the map's own flat ground (the slab and its annexes): drawn by the map's batches
			if d <= limit:
				hit_n += 1
			elif plane_t >= limit:
				hazed += 1   # the horizon band: the fog has closed before any ground could be there
			else:
				edge += 1
				if first.size() < 4:
					var at: Vector3 = eye + dir * plane_t
					first.append("ray to (%.0f, %.0f) %.0f m away, limit %.0f m, drawn ground %.0f m, eye (%.0f, %.0f, %.0f) dir %s" % [at.x, at.z, plane_t, limit, d,
						eye.x, eye.y, eye.z, str(dir.snapped(Vector3.ONE * 0.001))])
	return {"down": down, "ground": hit_n, "hazed": hazed, "edge": edge, "limit_m": snappedf(limit, 1.0), "examples": first}


## A physics space of its own holding the Landscape's drawn ground (never the game's world: nothing collides with it,
## no navmesh sees it), built once per Landscape.
static func _land_space(map: Node3D) -> PhysicsDirectSpaceState3D:
	var land: Node = map.get_node_or_null("Landscape")
	if land == null:
		return null
	var meshes: Array[MeshInstance3D] = []
	var key: int = land.get_instance_id()
	for n: Node in land.find_children("*", "MeshInstance3D", true, false):
		var mi0: MeshInstance3D = n as MeshInstance3D
		if mi0.mesh != null and mi0.is_visible_in_tree() and (GROUND_MESHES.has(String(mi0.name)) or mi0.has_meta(GROUND_META)):
			meshes.append(mi0)
			key = hash([key, mi0.get_instance_id()])
	if _space.is_valid() and _space_for == key:
		return PhysicsServer3D.space_get_direct_state(_space)
	free_space()
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(_body, _space)
	_space_for = key
	for mi: MeshInstance3D in meshes:
		var sh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(mi.mesh.get_faces())
		_shapes.append(sh)
		PhysicsServer3D.body_add_shape(_body, sh.get_rid(), mi.global_transform)
	return PhysicsServer3D.space_get_direct_state(_space)


static func free_space() -> void:
	if _body.is_valid():
		PhysicsServer3D.free_rid(_body)
	if _space.is_valid():
		PhysicsServer3D.free_rid(_space)
	_body = RID()
	_space = RID()
	_shapes.clear()
	_space_for = 0


# ================================================================== helpers

static func _add(causes: Dictionary, groups: Dictionary, cause: String, group: String, n: int = 1) -> void:
	causes[cause] = int(causes.get(cause, 0)) + n
	if not groups.has(cause):
		groups[cause] = {}
	(groups[cause] as Dictionary)[group] = int((groups[cause] as Dictionary).get(group, 0)) + n


static func _aabb(gi: GeometryInstance3D) -> AABB:
	if gi is VisualInstance3D:
		return (gi as VisualInstance3D).get_aabb()
	return AABB()


static func _top(map: Node, n: Node) -> String:
	var p: Node = n
	while p != null and p.get_parent() != map:
		p = p.get_parent()
	return String(p.name) if p != null else "?"


static func _cause(map: Node, gi: GeometryInstance3D) -> String:
	if String(gi.name).begins_with("ShadowProxy_"):
		return "shadow_proxy"
	var top: String = _top(map, gi)
	if CONTAINERS.has(top):
		return "detail_range"
	if top == "Landscape":
		return "landscape_range"
	return "range:" + top


## The group a node counts in: its map child and the next level down (StaticBatches/VisGroup_x, Dressing/Cell_3...).
static func _group(map: Node, n: Node) -> String:
	var p: Node = n
	var below: Node = null
	while p != null and p.get_parent() != map:
		below = p
		p = p.get_parent()
	if p == null:
		return "?"
	return String(p.name) + ("/" + String(below.name) if below != null and below != n else "/" + String(n.name))


static func _handed_over(begins: Array, box: AABB, end: float) -> bool:
	var c: Vector3 = box.get_center()
	for b: Array in begins:
		if absf(float(b[1]) - end) < 1.5 and (b[0] as Vector3).distance_to(c) < maxf(4.0, box.size.length() * 0.5):
			return true
	return false


static func _in_frustum(planes: Array[Plane], box: AABB) -> bool:
	for pl: Plane in planes:
		if pl.distance_to(box.get_support(-pl.normal)) > 0.0:
			return false
	return true


static func _sphere_in(planes: Array[Plane], c: Vector3, rad: float) -> bool:
	for pl: Plane in planes:
		if pl.distance_to(c) > rad:
			return false
	return true


static func _near_dist(box: AABB, p: Vector3) -> float:
	var q: Vector3 = p.clamp(box.position, box.end)
	return q.distance_to(p)


static func _ground_y(map: Node3D, p: Vector3) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3000.0, 1)
	var h: Dictionary = map.get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (h["position"] as Vector3).y if not h.is_empty() else -INF
	return maxf(y, LandscapeTerrain.ground_height(p.x, p.z))


## A readable table of census rows ([{name, view, census}]).
static func table(rows: Array) -> String:
	var lines: PackedStringArray = []
	lines.append("%-14s %-7s %6s %5s %6s %7s %6s %6s %5s %5s %5s %5s %5s  %s" % ["point", "view", "alt", "far", "fogT", "opaque", "detail", "range*", "farpl", "lamp-", "edge", "mist", "sunsh", "other"])
	for row: Dictionary in rows:
		var c: Dictionary = row["census"]
		var cs: Dictionary = c["causes"]
		var other_range: int = 0
		var others: PackedStringArray = []
		for k: String in cs:
			if k.begins_with("range:") or k == "landscape_range" or k == "shadow_proxy":
				other_range += int(cs[k])
				others.append("%s %d" % [k, int(cs[k])])
			elif k in ["viewcells", "occlusion", "fog"]:
				others.append("%s %d" % [k, int(cs[k])])
		var fog: Dictionary = c.get("fog", {})
		lines.append("%-14s %-7s %6.0f %5.0f %6.3f %7s %6d %6d %5d %5d %5d %5d %5s  %s" % [str(row["name"]), str(row["view"]), float(c["alt"]), float(c["far"]),
			float(fog.get("inn_through", 1.0)), str(fog.get("opaque_m", "-")), int(cs.get("detail_range", 0)), other_range, int(cs.get("far_plane", 0)),
			int(cs.get("lamp_fade", 0)), int(cs.get("edge", 0)), int(cs.get("mist", 0)), "yes" if cs.has("sun_shadow") else "-", ", ".join(others)])
	return "\n".join(lines)
