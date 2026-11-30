extends Node
## T-334 (UPDATE 23 §4): the world from the air, on real Map 0, headless. The Ho 229 repaired and a real JetFlight
## started for the local player; the jet is then frozen (JetFlight.manual) at every point of a route through the whole
## flight space (jet.json bounds: out to the turn-home radius, up to the ceiling; every compass sector, looking in,
## out and across, chase and cockpit views, plus the capture routes u23_flight / u23_flight_bounds) and the census
## (flight_census.gd) is taken there. Checks: the flight render profile is on while the jet's camera is current; no
## map group is hidden by ViewCells or a DetailRange cut-off from any point; no edge of the drawn world (no ray through
## the frustum meets the ground plane short of the fog with no drawn ground on the way) and nothing past the far
## plane; no mist card between the jet and the ground; the fog lets the map through from every point outside cloud;
## the jet's ground (JetHub.terrain_height) agrees with the drawn ground; and after the landing every value the
## profile changed is back (the ground profile).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_flight_census.tscn

const CENSUS: GDScript = preload("res://gravelight/tools_src/flight_census.gd")

var _fails: PackedStringArray = []
var _map: MapRoot
var _p: Player
var _f: JetFlight


func _ready() -> void:
	ProfileSave.path = "user://_qa_flight_census_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.profile["hints_seen"] = {"jet_flights": 99}
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _check(cond: bool, what: String) -> void:
	print("[flightcensus] %-76s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


## The same placement as flight_capture.gd's (the only place the smoke touches the flight's state).
func _place_jet(pos: Vector3, heading_deg: float, pitch_deg: float, bank_deg: float, speed: float) -> void:
	var fwd: Vector3 = LandscapeTerrain.dir_of(heading_deg)
	var b: Basis = Basis.looking_at(fwd, Vector3.UP)
	b = b.rotated(b.x, deg_to_rad(pitch_deg))
	b = b.rotated(-b.z, deg_to_rad(bank_deg))
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = pos
	_f.s.basis = b
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, speed, _f.fm)   # (the path along the given heading and pitch, the nose up by the trim's AoA)
	_f.s.throttle = 0.6
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * 0.6
	_f.s.eng_n = [n, n]
	_f.aim_dir = (-b.z).normalized()
	b = _f.s.basis
	_f.global_transform = Transform3D(b, pos)
	_f.set("_xf_prev", _f.global_transform)
	_f.set("_xf_cur", _f.global_transform)
	_f.call("_place_pilot")


## The route: [name, pos, heading, pitch].
func _route() -> Array:
	var bounds: Dictionary = GLData.table("jet")["bounds"]
	var c: Array = bounds["center"]
	var ctr: Vector3 = Vector3(float(c[0]), 0.0, float(c[1]))
	var turn: float = float(bounds["turn_m"]) - 20.0
	var ceil_y: float = float(bounds["ceiling"]) - 10.0
	var out: Array = []
	var alts: Array = [50.0, 150.0, 250.0, 440.0, ceil_y]
	for alt: float in alts:
		out.append(["c_%d_down" % int(alt), ctr + Vector3(0, alt, 0), 0.0, -60.0])
		for b: int in range(0, 360, 45):
			for rr: float in [turn * 0.4, turn * 0.75, turn]:
				var pos: Vector3 = ctr + LandscapeTerrain.dir_of(float(b)) * rr + Vector3.UP * alt
				var inward: float = fposmod(float(b) + 180.0, 360.0)
				var pitch_in: float = -rad_to_deg(atan2(alt, rr)) + 8.0
				out.append(["b%03d_r%d_a%d_in" % [b, int(rr), int(alt)], pos, inward, clampf(pitch_in, -70.0, -3.0)])
				if rr >= turn * 0.75:
					out.append(["b%03d_r%d_a%d_out" % [b, int(rr), int(alt)], pos, float(b), -8.0])
					out.append(["b%03d_r%d_a%d_across" % [b, int(rr), int(alt)], pos, fposmod(float(b) + 90.0, 360.0), -14.0])
	var cfg: Dictionary = CensusCams.load_cams()
	for sn: String in ["u23_flight", "u23_flight_bounds"]:
		for pt: Dictionary in ((cfg.get("sets", {}) as Dictionary).get(sn, {}) as Dictionary).get("route", []):
			var a: Array = pt["pos"]
			out.append([str(pt["name"]), Vector3(float(a[0]), float(a[1]), float(a[2])), float(pt.get("heading", 0.0)), float(pt.get("pitch", 0.0))])
	return out


## Every value the profile may change on the map (for the after-landing comparison).
func _ground_state() -> Dictionary:
	var s: Dictionary = {}
	for n: Node in _map.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if gi.visibility_range_end > 0.0 or gi.has_meta("range_base"):
			s[str(_map.get_path_to(gi))] = gi.visibility_range_end
	var moon: DirectionalLight3D = _map.get_node_or_null("Moon") as DirectionalLight3D
	if moon != null:
		s["moon"] = [moon.directional_shadow_mode, moon.directional_shadow_max_distance, moon.directional_shadow_split_1]
	var land: Landscape = _map.get_node_or_null("Landscape") as Landscape
	if land != null:
		var mist: int = 0
		for n2: Node in FlightView.mist_cards(land):
			if (n2 as Node3D).visible:
				mist += 1
		s["mist_visible"] = mist
		s["dome_haze"] = land.sky_mat.get_shader_parameter("ground_haze")
		var fires: Array = []
		for f: MeshInstance3D in land.town_fires:
			fires.append(f.global_position.snapped(Vector3.ONE * 0.01))
		s["fires"] = fires
	s["lod"] = get_viewport().mesh_lod_threshold
	return s


## The map's own Environment (the profile never writes it; LookZones changes its fog by the camera's zone).
func _env_state() -> String:
	var we: WorldEnvironment = _map.find_child("WorldEnvironment", false, false) as WorldEnvironment
	if we == null:
		return ""
	var e: Environment = we.environment
	return str([e.fog_mode, e.fog_density, e.fog_depth_begin, e.fog_depth_end, e.volumetric_fog_enabled, e.sdfgi_enabled, e.ssil_enabled])


func _run() -> void:
	GameState.character_id = &"dutch"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	await _frames(30)
	RoundManager.stop()
	_p = _map.player
	var fv: FlightView = FlightView.of(get_tree())
	_check(fv != null and not fv.active, "Map 0 has a FlightView, off on the ground")
	var jet: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if jet == null or fv == null:
		_check(false, "the Ho 229 is on the map")
		_finish()
		return
	await _frames(10)
	var ground: Dictionary = _ground_state()
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		jet.install(pid, true)
	await _frames(5)
	_p.global_position = jet.global_position + jet.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	jet.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	_check(_f != null and get_viewport().get_camera_3d() is JetCamera, "the jet takes the pilot, its camera is the view")
	if _f == null:
		_finish()
		return
	_f.manual = true
	_f.demons_enabled = false
	_f.input_override = {}
	var guard: Node = _map.get_node_or_null("BoundsGuard")
	var rescues0: int = BoundsGuard.rescues_total
	await _frames(2)
	_check(fv.active and get_viewport().get_camera_3d().is_in_group(&"flight_camera"), "the flight render profile is on with the jet's camera")
	await get_tree().create_timer(1.2).timeout   # (LookZones' 0.4 s blend from the hangar's air to the field's)
	var env_in_flight: String = _env_state()
	# the jet's ground agrees with the drawn ground (the open country, the ridges, the far country)
	var gaps: Array = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 334
	var ray_space: Dictionary = {}
	for i: int in 160:
		var b: float = rng.randf() * 360.0
		var r: float = rng.randf_range(160.0, 1400.0)
		var q: Vector3 = LandscapeTerrain.at_bearing(b, r)
		var drawn: float = _drawn_ground(q)
		var jet_g: float = JetHub.terrain_height(get_tree(), q.x, q.z)
		if is_finite(drawn) and absf(drawn - jet_g) > 1.5:
			gaps.append("(%.0f, %.0f): drawn %.1f, jet %.1f" % [q.x, q.z, drawn, jet_g])
	_check(gaps.is_empty(), "the jet's ground is the drawn ground at 160 points over the open country %s" % (str(gaps.slice(0, 3)) if not gaps.is_empty() else ""))
	var top: Vector3 = LandscapeTerrain.highest_ground(900.0, 20.0)
	print("[flightcensus] highest drawn ground inside 900 m of the centre: %.1f m at (%.0f, %.0f)" % [top.y, top.x, top.z])
	# the route
	var route: Array = _route()
	var worst: Dictionary = {}
	var hidden_total: int = 0
	var edges_total: int = 0
	var far_total: int = 0
	var mist_total: int = 0
	var fog_bad: Array = []
	var points: int = 0
	var t0: int = Time.get_ticks_msec()
	for pt: Array in route:
		_place_jet(pt[1], float(pt[2]), float(pt[3]), 0.0, 85.0)
		for view: String in (["chase", "cockpit"] if points % 4 == 0 else ["chase"]):
			_f.cam.cockpit = view == "cockpit"
			_f.cam.set("_pos", Vector3.INF)
			await _frames(2)
			var c: Dictionary = CENSUS.run(_map, _f.cam, [_f, _p])
			points += 1
			var hidden: int = CENSUS.hidden_groups(c)
			var cs: Dictionary = c["causes"]
			hidden_total += hidden
			edges_total += int(cs.get("edge", 0))
			far_total += int(cs.get("far_plane", 0))
			mist_total += int(cs.get("mist", 0))
			if str(c["profile"]) != "flight":
				_check(false, "%s %s: the profile is on" % [pt[0], view])
			var fog: Dictionary = c.get("fog", {})
			var in_cloud: bool = fv.in_cloud > 0.05 or FlightView.cloud_at(get_tree(), _f.cam.global_position) > 0.05
			if not in_cloud and float(fog.get("inn_through", 1.0)) < 0.25 and Vector2(_f.cam.global_position.x - 12.0, _f.cam.global_position.z - 20.0).length() < 950.0:
				fog_bad.append("%s %.2f" % [pt[0], float(fog.get("inn_through", 1.0))])
			if hidden > 0 or int(cs.get("edge", 0)) > 0 or int(cs.get("far_plane", 0)) > 0:
				worst["%s_%s" % [pt[0], view]] = {"causes": cs, "groups": c["groups"], "edge": c["edge"]}
	print("[flightcensus] %d census views in %.1f s" % [points, float(Time.get_ticks_msec() - t0) / 1000.0])
	for k: String in worst.keys().slice(0, 6):
		print("[flightcensus]   %s %s" % [k, JSON.stringify(worst[k])])
	_check(hidden_total == 0, "no map group hidden by ViewCells or DetailRange from %d views (%d)" % [points, hidden_total])
	_check(edges_total == 0, "no edge of the drawn world in frame from any view (%d edge rays)" % edges_total)
	_check(far_total == 0, "nothing of the map past the far plane (%d)" % far_total)
	_check(mist_total == 0, "no mist card between the jet and the ground (%d)" % mist_total)
	_check(fog_bad.is_empty(), "the fog lets the map through from every view outside cloud %s" % str(fog_bad.slice(0, 4)))
	# into the cloud deck: the in-cloud query answers
	var deck: Dictionary = (FlightView.config()["clouds"] as Dictionary)
	var found: bool = false
	for i2: int in 400:
		var probe: Vector3 = Vector3(rng.randf_range(-800, 800), (float(deck["base_m"]) + float(deck["top_m"])) * 0.5, rng.randf_range(-800, 800))
		if FlightView.cloud_at(get_tree(), probe) > 0.8:
			found = true
			break
	_check(found, "FlightView.cloud_at finds cloud in the middle of the deck")
	_check(FlightView.cloud_at(get_tree(), Vector3(12, 150, 20)) == 0.0, "and none under it")
	await get_tree().create_timer(0.6).timeout   # (BoundsGuard checks every 0.25 s)
	var rescues: int = BoundsGuard.rescues_total - rescues0
	_check(guard != null and rescues == 0, "BoundsGuard rescued nobody through the whole route, the ceiling's 700 m included (%d)" % rescues)
	_check(_env_state() == env_in_flight, "the map's own Environment is never written in flight (the jet's camera has its own)")
	# the landing: the ground profile is back
	_place_jet(Vector3(-105, 1.0, 66), 90.0, 0.0, 0.0, 0.0)
	_f.call("_land_end")
	await _frames(3)
	_check(not fv.active and not (get_viewport().get_camera_3d() is JetCamera), "after the landing the profile is off (the player's camera)")
	var after: Dictionary = _ground_state()
	var diffs: Array = []
	for k2: String in ground:
		if str(after.get(k2, "?")) != str(ground[k2]):
			diffs.append("%s: %s -> %s" % [k2, str(ground[k2]), str(after.get(k2, "?"))])
	_check(diffs.is_empty(), "every value the profile changed is back after the landing (%d keys) %s" % [ground.size(), str(diffs.slice(0, 4))])
	_finish()


## The drawn ground under `q`: the map's colliders, else the Landscape's ground meshes (flight_census's own space).
func _drawn_ground(q: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = CENSUS._land_space(_map)
	if space == null:
		return INF
	var h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 2000.0, q + Vector3.DOWN * 200.0))
	return (h["position"] as Vector3).y if not h.is_empty() else INF


func _finish() -> void:
	CENSUS.free_space()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	GameState.god_mode = false
	print("[flightcensus] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[flightcensus]   - " + f)
	get_tree().quit(_fails.size())


class CensusCams:
	static func load_cams() -> Dictionary:
		var f: FileAccess = FileAccess.open("res://data/gravelight/capture_cams.json", FileAccess.READ)
		if f == null:
			return {}
		var d: Variant = JSON.parse_string(f.get_as_text())
		return d if d is Dictionary else {}
