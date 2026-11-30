extends Node
## T-334 (UPDATE 23 §4): Map 0 from the Ho 229. Loads the real map, repairs the jet, starts a real JetFlight for the
## local player, then for every point of a route (data/gravelight/capture_cams.json sets "u23_flight" and
## "u23_flight_bounds": "route") freezes the jet there (JetFlight.manual: nothing steps it) and shoots the chase and
## the cockpit view, and writes the census of what the map hides there and why (flight_census.gd) as JSON and a table.
## Rendered, off-screen and silent (rendered runs are approved for UPDATE 23):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . \
##     res://gravelight/tools_src/flight_capture.tscn -- --out=morning/screenshots/u23/before/flight [--sets=u23_flight,u23_flight_bounds]
##     [--hours=0,12] [--views=chase,cockpit] [--only=a,b] [--census-only] [--perf] [--preset=low|high] [--profile=off]
## --perf measures draw calls, primitives and frame time (vsync off, 2 s a view) at each point instead of the census.
## --profile=off holds the ground render profile (FlightView.disabled) for the A/B.

const CENSUS: GDScript = preload("res://gravelight/tools_src/flight_census.gd")

var _out: String = "morning/screenshots/u23/flight"
var _sets: PackedStringArray = ["u23_flight", "u23_flight_bounds"]
var _hours: Array[float] = [0.0, 12.0]
var _views: PackedStringArray = ["chase", "cockpit"]
var _only: PackedStringArray = []
var _shots: bool = true
var _perf: bool = false
var _preset: String = ""
var _guard_off: bool = false
var _extra: Array = []
var _hide: PackedStringArray = []
var _map: MapRoot
var _p: Player
var _f: JetFlight


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--sets="):
			_sets = a.substr(7).split(",", false)
		elif a.begins_with("--hours="):
			_hours.clear()
			for h: String in a.substr(8).split(",", false):
				_hours.append(float(h))
		elif a.begins_with("--views="):
			_views = a.substr(8).split(",", false)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a == "--census-only":
			_shots = false
		elif a == "--perf":
			_perf = true
		elif a.begins_with("--preset="):
			_preset = a.substr(9)
			GLSettings.values["graphics_preset"] = _preset
			for k: Variant in (GLSettings.PRESETS.get(_preset, {}) as Dictionary).keys():
				GLSettings.values[str(k)] = GLSettings.PRESETS[_preset][k]
		elif a.begins_with("--point="):   # an extra route point: name,x,y,z,heading,pitch
			var f: PackedStringArray = a.substr(8).split(",")
			_extra.append({"name": f[0], "pos": [float(f[1]), float(f[2]), float(f[3])], "heading": float(f[4]), "pitch": float(f[5])})
		elif a.begins_with("--hide="):   # debug: map-relative node paths to hide (a trailing /* hides the children)
			_hide = a.substr(7).split(",", false)
		elif a == "--guard=off":
			_guard_off = true
		elif a == "--profile=off":
			_set_profile_disabled(true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_flight_capture_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.profile["hints_seen"] = {"jet_flights": 99}
	_run.call_deferred()


## FlightView may not exist (the BEFORE set on untouched master): the switch is looked up by name.
func _set_profile_disabled(on: bool) -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "FlightView":
			var sc: GDScript = load(str(c["path"])) as GDScript
			sc.set("disabled", on)


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _frames(n: int) -> void:
	for i: int in n:
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame   # (the dummy renderer never posts a frame)
		else:
			await RenderingServer.frame_post_draw


func _run() -> void:
	GameState.character_id = &"dutch"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	Campaign.reset()
	if _perf:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	await _secs(5.0)
	RoundManager.stop()
	_p = _map.player
	_p.set_process_unhandled_input(false)
	var jet: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if jet == null:
		print("FLIGHT ERROR no Ho 229 on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		jet.install(pid, true)
	await _secs(0.5)
	_p.global_position = jet.global_position + jet.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _secs(0.3)
	jet.interact(_p)
	await _secs(0.5)
	_f = _p.carry as JetFlight
	if _f == null:
		print("FLIGHT ERROR the jet did not take the pilot")
		get_tree().quit(1)
		return
	_f.manual = true
	_f.demons_enabled = false
	_f.input_override = {}
	# fca822fb's BoundsGuard "rescued" a pilot over the map's ceiling (23 m on Map 0) every 0.25 s with a black flash
	# (the BEFORE set was shot with the guard asleep; the lead's T-331 fix leaves pilots alone): --guard=off sleeps it
	var guard: Node = _map.get_node_or_null("BoundsGuard")
	if guard != null and _guard_off:
		guard.set("enabled", false)
	if _f.hud != null:
		_f.hud.visible = false
	if _map.hud != null:
		_map.hud.visible = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out) if not _out.is_absolute_path() else _out)
	for hp: String in _hide:
		var star: bool = hp.ends_with("/*")
		var hn: Node = _map.get_node_or_null(NodePath(hp.trim_suffix("/*")))
		if hn != null:
			for c: Node in (hn.get_children() if star else [hn]):
				if c is Node3D:
					(c as Node3D).visible = false
	var cfg: Dictionary = CensusMapCams.load_cams()
	var perf_rows: Array = []
	for h: float in _hours:
		var dc: DayCycle = DayCycle.of(_map)
		if dc != null:
			dc.hold_hour(h)
		await _secs(1.0)
		var rows: Array = []
		for sn: String in (["extra"] if not _extra.is_empty() else []) + Array(_sets):
			var route: Array = _extra if sn == "extra" else ((cfg.get("sets", {}) as Dictionary).get(sn, {}) as Dictionary).get("route", [])
			for pt: Dictionary in route:
				var nm: String = str(pt["name"])
				if not _only.is_empty() and not _only.has(nm):
					continue
				var pos: Array = pt["pos"]
				_place_jet(Vector3(float(pos[0]), float(pos[1]), float(pos[2])), float(pt.get("heading", 0.0)), float(pt.get("pitch", 0.0)),
					float(pt.get("bank", 0.0)), float(pt.get("speed", 85.0)))
				for v: String in _views:
					_f.cam.cockpit = v == "cockpit"
					_f.cam.set("_pos", Vector3.INF)
					await _secs(1.4 if _shots else 0.4)
					await _frames(2)
					var tag: String = "%s_%s_h%02d" % [nm, v, int(h)]
					if _perf:
						var m: Dictionary = await _measure()
						m["name"] = nm
						m["view"] = v
						m["hour"] = h
						perf_rows.append(m)
						print("FLIGHT_PERF %s preset=%s draw_calls=%d (colour %d, shadow %d) primitives=%d (shadow %d) objects=%d frame_ms=%.2f gpu_ms=%.2f cpu_ms=%.2f" % [tag, _preset_name(),
							int(m["dc"]), int(m["vis_dc"]), int(m["sh_dc"]), int(m["prim"]), int(m["sh_prim"]), int(m["obj"]), float(m["frame_ms"]), float(m["gpu_ms"]), float(m["cpu_ms"])])
						continue
					if _shots:
						var img: Image = get_viewport().get_texture().get_image()
						img.save_png(_abs(tag + ".png"))
					var c: Dictionary = CENSUS.run(_map, _f.cam, [_f, _p])
					rows.append({"name": nm, "view": v, "census": c})
					print("FLIGHT_CENSUS %s %s" % [tag, JSON.stringify(c["causes"])])
		if not rows.is_empty():
			_write(_abs("census_h%02d.json" % int(h)), JSON.stringify(rows, "  "))
			_write(_abs("census_h%02d.txt" % int(h)), CENSUS.table(rows))
			print(CENSUS.table(rows))
	if _perf:
		_write(_abs("perf_%s.json" % _preset_name()), JSON.stringify(perf_rows, "  "))
	CENSUS.free_space()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	GameState.god_mode = false
	print("FLIGHT DONE")
	get_tree().quit()


func _preset_name() -> String:
	return _preset if _preset != "" else str(GLSettings.values.get("graphics_preset", "high"))


## The jet frozen at `pos`, flying `heading_deg` (compass), `pitch_deg` nose up, `bank_deg` right wing down, at
## `speed` m/s. The only place this tool touches the flight's state (UPDATE 23's lead adapts it to the new model).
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


## Two seconds of frames at this view: draw calls, primitives and objects (the renderer's own counts), the mean
## frame time and the GPU / CPU render times.
func _measure() -> Dictionary:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _frames(20)
	var n: int = 0
	var acc: Dictionary = {"dc": 0.0, "prim": 0.0, "obj": 0.0, "gpu_ms": 0.0, "cpu_ms": 0.0, "vis_dc": 0.0, "sh_dc": 0.0, "sh_prim": 0.0}
	var t0: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 2000000:
		await RenderingServer.frame_post_draw
		n += 1
		acc["dc"] = float(acc["dc"]) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		acc["prim"] = float(acc["prim"]) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		acc["obj"] = float(acc["obj"]) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		acc["vis_dc"] = float(acc["vis_dc"]) + RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		acc["sh_dc"] = float(acc["sh_dc"]) + RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		acc["sh_prim"] = float(acc["sh_prim"]) + RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		acc["gpu_ms"] = float(acc["gpu_ms"]) + RenderingServer.viewport_get_measured_render_time_gpu(vp)
		acc["cpu_ms"] = float(acc["cpu_ms"]) + RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var secs: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	var out: Dictionary = {}
	for k: String in acc:
		out[k] = float(acc[k]) / maxf(1.0, float(n))
	out["frame_ms"] = secs * 1000.0 / maxf(1.0, float(n))
	out["frames"] = n
	return out


func _abs(file: String) -> String:
	var base: String = _out if _out.is_absolute_path() else ProjectSettings.globalize_path("res://" + _out)
	return base.path_join(file)


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


## capture_cams.json, as census_map.gd reads it.
class CensusMapCams:
	static func load_cams() -> Dictionary:
		var f: FileAccess = FileAccess.open("res://data/gravelight/capture_cams.json", FileAccess.READ)
		if f == null:
			return {}
		var d: Variant = JSON.parse_string(f.get_as_text())
		return d if d is Dictionary else {}
