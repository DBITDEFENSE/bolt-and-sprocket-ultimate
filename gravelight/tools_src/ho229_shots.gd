extends Node
## T-335 (UPDATE 23 §5): the Ho 229's turntable and pose captures, and the jet where it lives (hangar one on Map 0).
##   studio  the model alone on a neutral grey floor under Map 0's night light (its WorldEnvironment and Moon, read from
##           the scene) and a day light built from data/gravelight/day_cycle.json (the map's noon sun and ambient):
##           8 turntable angles + top + underside (day and night), the chase camera's view, each moving part at both
##           ends (Ho229Model.set_pose; gear also mid-sequence), the cockpit view from the Eye anchor, each LOD, each
##           state (stripped on jacks, parked with snow, flying, damaged smoke / fire, wreck).
##   map     Map 0 itself: hangar one's jet repaired and parked, by day (DayCycle.hold_hour(12)) and at night (0).
## The same cameras shoot the old model (BEFORE: shots that need Ho229Model are skipped and logged) and the new one.
## Usage (off-screen, silent; one Godot at a time):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/ho229_shots.tscn \
##     -- --out=<dir> [--tag=after] [--sets=studio,map] [--only=name,name] [--no-day] [--no-night]
## JPGs <out>/<set>_<name>.jpg; a line `[ho229_shots] shot <name>` per image, `[ho229_shots] skip <name>: <why>` per skip.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"

var _out: String = "user://ho229_shots"
var _sets: PackedStringArray = ["studio", "map"]
var _only: PackedStringArray = []
var _day: bool = true
var _night: bool = true
var _cam: Camera3D
var _studio: Node3D
var _env: WorldEnvironment
var _env_night: Environment
var _env_day: Environment
var _moon: DirectionalLight3D
var _sun: DirectionalLight3D
var _ground: MeshInstance3D
var _lamp: OmniLight3D
var _jet: Node3D          # the current subject (a Ho229Airframe or a flight copy)
var _model: Node3D        # its model root (Ho229Model when the new model is in)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--sets="):
			_sets = a.substr(7).split(",", false)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a == "--no-day":
			_day = false
		elif a == "--no-night":
			_night = false
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1280, 720)
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	_run.call_deferred()


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # D-058: never hold the mouse


func _run() -> void:
	if _sets.has("studio"):
		await _studio_set()
	if _sets.has("map"):
		await _map_set()
	print("[ho229_shots] done")
	get_tree().quit()


# ================================================================== helpers

func _want(nm: String) -> bool:
	if _only.is_empty():
		return true
	for o: String in _only:
		if nm.begins_with(o):
			return true
	return false


func _shoot(nm: String, settle_s: float = 0.35) -> void:
	await get_tree().create_timer(settle_s).timeout
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	var path: String = _out.path_join(nm + ".jpg")
	img.save_jpg(path, 0.86)
	print("[ho229_shots] shot %s" % nm)


func _look(eye: Vector3, at: Vector3, fov: float = 50.0) -> void:
	_cam.fov = fov
	var up: Vector3 = Vector3.UP if absf((at - eye).normalized().y) < 0.98 else Vector3.FORWARD
	_cam.look_at_from_position(eye, at, up)
	_cam.make_current()


func _has(m: String) -> bool:
	return _model != null and _model.has_method(m)


func _pose(p: Dictionary, settle: bool = true) -> void:
	if _has("set_pose"):
		_model.call("set_pose", p)
		if settle and _has("settle"):
			_model.call("settle")


func _state(s: StringName) -> void:
	if _has("set_state"):
		_model.call("set_state", s)


func _clear_flags() -> void:
	for pid: StringName in Ho229Airframe.PARTS:
		GameState.flags.erase(StringName("part_" + String(pid)))
		GameState.flags.erase(Ho229Airframe.fit_flag(pid))
	for f: StringName in [&"ho229_found", &"ho229_fitted", &"ho229_flyable", &"ho229_flown"]:
		GameState.flags.erase(f)


func _install(pids: Array) -> void:
	for pid: Variant in pids:
		if _jet is Ho229Airframe:
			(_jet as Ho229Airframe).install(StringName(pid), true)


# ================================================================== studio

func _studio_lights() -> void:
	var st: SceneState = (load(MAP) as PackedScene).get_state()
	for i: int in st.get_node_count():
		var nm: String = String(st.get_node_name(i))
		if nm != "WorldEnvironment" and nm != "Moon":
			continue
		for k: int in st.get_node_property_count(i):
			var pn: String = String(st.get_node_property_name(i, k))
			var pv: Variant = st.get_node_property_value(i, k)
			if nm == "WorldEnvironment" and pn == "environment":
				_env_night = (pv as Environment).duplicate(true)
			elif nm == "Moon" and pn != "script":
				_moon.set(pn, pv)
	if _env_night == null:
		_env_night = Environment.new()
		_env_night.background_mode = Environment.BG_COLOR
		_env_night.background_color = Color(0.03, 0.035, 0.05)
	# the day: the map's noon from day_cycle.json (defaults + maps.map00_crossroads)
	var c: Dictionary = DayCycle.config_for("map00_crossroads")
	_env_day = _env_night.duplicate(true)
	_env_day.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env_day.ambient_light_color = DayCycle.col(c.get("ambient_day", [0.6, 0.68, 0.8]))
	_env_day.ambient_light_energy = float(c.get("ambient_energy_day", 0.85))
	_env_day.tonemap_exposure = float(c.get("exposure_day", 1.0))
	_env_day.fog_light_color = DayCycle.col(c.get("fog_day", [0.36, 0.41, 0.48]))
	_env_day.background_mode = Environment.BG_COLOR
	_env_day.background_color = DayCycle.col(c.get("background_day", [0.3, 0.45, 0.72]))
	_env_day.volumetric_fog_enabled = false
	_env_day.fog_enabled = false   # (the map's fog is tuned for its night: by day it greys the model out at 16 m)
	_sun.light_color = DayCycle.col(c.get("sun_color", "#fff1dc"))
	_sun.light_energy = float(c.get("sun_energy", 1.3))
	_sun.rotation_degrees = Vector3(-float(c.get("noon_elevation", 30.0)), -35.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 80.0


func _light(day: bool) -> void:
	_env.environment = _env_day if day else _env_night
	_sun.visible = day
	_moon.visible = not day


func _studio_set() -> void:
	_studio = Node3D.new()
	_studio.name = "Studio"
	get_tree().root.add_child(_studio)
	_env = WorldEnvironment.new()
	_studio.add_child(_env)
	_moon = DirectionalLight3D.new()
	_studio.add_child(_moon)
	_sun = DirectionalLight3D.new()
	_studio.add_child(_sun)
	_studio_lights()
	_ground = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(400, 400)
	_ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.32, 0.31)
	gm.roughness = 0.92
	_ground.material_override = gm
	_studio.add_child(_ground)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.78, 0.5)
	_lamp.light_energy = 3.0
	_lamp.omni_range = 14.0
	_lamp.shadow_enabled = true
	_lamp.position = Vector3(5.0, 5.5, -6.0)
	_lamp.visible = false
	_studio.add_child(_lamp)
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.far = 2000.0
	_studio.add_child(_cam)

	# ---- the parked airframe: stripped first, then part by part, then repaired
	_clear_flags()
	_jet = Ho229Airframe.new()
	_studio.add_child(_jet)
	_model = (_jet as Ho229Airframe).model_root()
	if _model != null and "frozen" in _model:
		_model.set("frozen", true)   # the shots step the easing themselves
	await get_tree().create_timer(0.5).timeout
	if _day and _want("state_stripped"):
		_light(true)
		_look(Vector3(-11.0, 4.2, -10.5), Vector3(0, 1.2, 0.3))
		await _shoot("studio_state_stripped_day")
	if _want("state_stripped_gear"):
		_install([&"ho_nose_gear", &"ho_main_gear"])
		_light(true)
		_look(Vector3(-11.0, 4.2, -10.5), Vector3(0, 1.2, 0.3))
		await _shoot("studio_state_stripped_gear_in_day")
	_install(Ho229Airframe.PARTS)
	_state(&"parked")
	# ---- the turntable, parked and repaired (no snow: the clean airframe; the snow has its own shot)
	if _has("set_snow"):
		_model.call("set_snow", 0.0)
	for lit: Array in [["day", true], ["night", false]]:
		if (lit[1] and not _day) or (not lit[1] and not _night):
			continue
		_light(lit[1])
		for k: int in 8:
			var nm: String = "studio_turn%d_%s" % [k * 45, lit[0]]
			if not _want(nm):
				continue
			var a: float = deg_to_rad(float(k) * 45.0)
			_look(Vector3(sin(a) * 16.0, 3.6, -cos(a) * 16.0) + Vector3(0, 0, 0.6), Vector3(0, 1.3, 0.6))
			await _shoot(nm)
		if _want("studio_top_" + lit[0]):
			_look(Vector3(0.0, 26.0, 0.8), Vector3(0, 1.4, 0.8), 45.0)
			await _shoot("studio_top_" + lit[0])
		if _want("studio_under_" + lit[0]):
			_ground.visible = false
			_look(Vector3(0.0, -14.0, 1.0), Vector3(0, 1.4, 0.9), 50.0)
			await _shoot("studio_under_" + lit[0])
			_ground.visible = true
	if _day and _want("studio_intake"):
		_light(true)
		_look(Vector3(3.6, 1.9, -6.2), Vector3(1.05, 1.35, -3.3), 40.0)
		await _shoot("studio_intake_close_day")
		_look(Vector3(0.6, 1.45, -5.6), Vector3(1.05, 1.38, -3.0), 30.0)
		await _shoot("studio_intake_down_the_duct_day")
	if _night and _want("studio_night_worklight"):
		_light(false)
		_lamp.visible = true
		_look(Vector3(9.0, 3.0, -9.0), Vector3(0, 1.4, 0.0))
		await _shoot("studio_night_worklight")
		_look(Vector3(2.4, 2.6, -4.6), Vector3(0, 1.8, -1.2), 45.0)
		await _shoot("studio_night_worklight_cockpit")
		_look(Vector3(3.6, 1.9, -6.2), Vector3(1.05, 1.35, -3.3), 40.0)
		await _shoot("studio_night_worklight_intake")
		_lamp.visible = false
	_light(true)
	# ---- the parked states
	if _want("state_parked_snow"):
		if _has("set_snow"):
			_model.call("set_snow", 1.0)
			_pose({"canopy": 1.0})
			_look(Vector3(-10.0, 6.5, -9.0), Vector3(0, 1.4, 0.3))
			await _shoot("studio_state_parked_snow_day")
			_light(false)
			_lamp.visible = true
			await _shoot("studio_state_parked_snow_night")
			_lamp.visible = false
			_light(true)
			_model.call("set_snow", 0.0)
			_pose({"canopy": 0.0})
		else:
			print("[ho229_shots] skip state_parked_snow: no Ho229Model")
	# ---- the cockpit from the Eye anchor (the parked jet, instruments at rest)
	await _cockpit_shots("parked")
	# ---- the moving parts, one at a time, on the parked jet
	await _part_shots()
	# ---- the LODs
	await _lod_shots()
	_jet.queue_free()
	_jet = null
	_model = null
	await get_tree().process_frame

	# ---- the flight copy (what JetFlight flies): gear up, in the air over the floor
	var src: Ho229Airframe = Ho229Airframe.new()
	_studio.add_child(src)
	await get_tree().process_frame
	var fm: Node3D = src.build_flight_model()
	src.queue_free()
	if fm == null:
		print("[ho229_shots] skip flight: no model")
		return
	_studio.add_child(fm)
	_jet = fm
	_model = fm
	fm.position = Vector3(0.0, 5.0, 0.0)
	if "frozen" in fm:
		fm.set("frozen", true)
	_state(&"flying")
	_pose({"gear": 0.0, "flaps": 0.0, "canopy": 0.0, "spool_l": 0.85, "spool_r": 0.85, "speed": 80.0, "on_ground": false})
	await get_tree().create_timer(0.6).timeout
	if _want("flight_chase"):
		_light(true)
		# JetCamera's chase: 15 m back, 4.2 m up, looking 30 m ahead
		_look(Vector3(0.0, 5.0 + 4.2, 15.0), Vector3(0.0, 5.0, -30.0), 75.0)
		await _shoot("studio_flight_chase_day")
		_look(Vector3(-9.0, 7.5, 12.0), Vector3(0.0, 5.0, 0.0), 55.0)
		await _shoot("studio_flight_gearup_day")
		_light(false)
		_look(Vector3(0.0, 5.0 + 4.2, 15.0), Vector3(0.0, 5.0, -30.0), 75.0)
		await _shoot("studio_flight_chase_night")
		_light(true)
	if _want("flight_fx"):
		if _has("set_pose"):
			fm.set("frozen", false)
			_pose({"spool_l": 1.0, "spool_r": 1.0, "vapour": 1.0, "g": 6.0}, false)
			await get_tree().create_timer(1.4).timeout
			_look(Vector3(6.0, 7.0, 13.0), Vector3(0.0, 5.0, 1.0), 55.0)
			await _shoot("studio_flight_full_power_vapour_day")
			_light(false)
			await _shoot("studio_flight_full_power_vapour_night")
			_light(true)
			_pose({"vapour": 0.0, "g": 1.0, "dmg": {"engine_l": 1, "engine_r": 2, "fuel_leak": true}}, false)
			await get_tree().create_timer(2.0).timeout
			_look(Vector3(-8.0, 8.0, 14.0), Vector3(0.0, 5.0, 2.0), 55.0)
			await _shoot("studio_state_damaged_smoke_fire_day")
			_light(false)
			await _shoot("studio_state_damaged_smoke_fire_night")
			_light(true)
			# the wings shot up: the port wing at 0.5, the starboard at 1.0 (dmg.wing_l / wing_r)
			_pose({"dmg": {"engine_l": 0, "engine_r": 0, "fuel_leak": false, "wing_l": 0.5, "wing_r": 1.0}}, false)
			await get_tree().create_timer(0.6).timeout
			_look(Vector3(0.0, 13.0, 9.0), Vector3(0.0, 5.0, 0.6), 55.0)
			await _shoot("studio_state_wing_damage_day")
			_look(Vector3(7.5, 7.6, 3.5), Vector3(4.6, 5.6, 0.8), 50.0)
			await _shoot("studio_state_wing_damage_close")
			_look(Vector3(0.0, 60.0, 90.0), Vector3(0.0, 5.0, 0.6), 9.0)
			await _shoot("studio_state_wing_damage_far_lod1", 0.8)
			_light(false)
			_look(Vector3(0.0, 13.0, 9.0), Vector3(0.0, 5.0, 0.6), 55.0)
			await _shoot("studio_state_wing_damage_night")
			_light(true)
			_pose({"dmg": {"wing_l": 0.0, "wing_r": 0.0}, "spool_l": 0.0, "spool_r": 0.0}, false)
			await get_tree().create_timer(1.0).timeout
			# a cold start: the spools rise from zero
			_pose({"spool_l": 0.3, "spool_r": 0.3}, false)
			await get_tree().create_timer(0.9).timeout
			_look(Vector3(7.0, 6.5, 11.0), Vector3(0.0, 5.0, 1.0), 55.0)
			await _shoot("studio_fx_start_smoke_day")
		else:
			print("[ho229_shots] skip flight_fx: no Ho229Model")
	if _model != null and "frozen" in _model:
		_model.set("frozen", false)
	if _want("flight_cockpit"):
		_pose({"spool_l": 0.9, "spool_r": 0.9}, false)
		await _cockpit_shots("flying")
	if _want("flight_dust"):
		if _has("set_pose"):
			fm.position = Vector3.ZERO
			_pose({"gear": 1.0, "on_ground": true, "speed": 30.0, "spool_l": 0.8, "spool_r": 0.8})
			await get_tree().create_timer(1.2).timeout
			_look(Vector3(-7.0, 2.5, 9.0), Vector3(0.0, 0.6, 0.0), 55.0)
			await _shoot("studio_fx_gear_dust_day")
			fm.position = Vector3(0.0, 5.0, 0.0)
			_pose({"gear": 0.0, "on_ground": false, "speed": 80.0})
		else:
			print("[ho229_shots] skip flight_dust: no Ho229Model")
	if _want("state_wreck"):
		if _has("set_state"):
			fm.position = Vector3.ZERO
			_state(&"wreck")
			await get_tree().create_timer(1.2).timeout
			_look(Vector3(-11.0, 5.0, -9.0), Vector3(0.0, 0.8, 0.5))
			await _shoot("studio_state_wreck_day")
			_look(Vector3(8.0, 4.0, 10.0), Vector3(0.0, 0.8, 0.5))
			await _shoot("studio_state_wreck_rear_day")
			_light(false)
			await _shoot("studio_state_wreck_night")
			_light(true)
		else:
			print("[ho229_shots] skip state_wreck: no Ho229Model")
	fm.queue_free()
	_jet = null
	_model = null
	_studio.queue_free()
	await get_tree().process_frame


func _eye_xf() -> Transform3D:
	var e: Node3D = WorldArt.part(_model, "Eye")
	if e == null:
		e = WorldArt.part(_model, "Seat")
	if e == null:
		return Transform3D(Basis.IDENTITY, Vector3(0, 2.2, -1.2))
	return e.global_transform


func _cockpit_shots(tag: String) -> void:
	if not _want("cockpit") and not _want("flight_cockpit"):
		return
	var xf: Transform3D = _eye_xf()
	var eye: Vector3 = xf.origin
	if _has("set_instruments"):
		if tag == "parked":
			_model.call("set_instruments", {"ias_kmh": 0.0, "alt_m": 0.0, "slip": 0.0, "turn": 0.0, "fuel": 1.0, "rpm_l": 0.0, "rpm_r": 0.0})
		else:
			_model.call("set_instruments", {"ias_kmh": 520.0, "alt_m": 240.0, "slip": 0.3, "turn": 0.5, "fuel": 0.62, "rpm_l": 0.9, "rpm_r": 0.85})
	if _has("set_pose"):
		_pose({"pitch": 0.0, "roll": 0.0}, false)
	_light(true)
	await get_tree().create_timer(0.8).timeout
	_look(eye, eye + Vector3(0, 0, -10.0), 75.0)
	await _shoot("studio_cockpit_%s_day" % tag)
	if tag == "flying":
		_light(false)
		await _shoot("studio_cockpit_flying_night")
		_light(true)
		if _has("set_pose"):
			_pose({"pitch": 1.0, "roll": -1.0}, true)
			_look(eye + Vector3(0.12, 0.0, 0.1), eye + Vector3(0.0, -3.4, -1.6), 75.0)
			await _shoot("studio_cockpit_stick_pulled_left")
			_pose({"pitch": 0.0, "roll": 0.0}, true)
		_look(eye + Vector3(0.0, 0.02, 0.0), eye + Vector3(0, -2.4, -3.0), 60.0)
		await _shoot("studio_cockpit_panel_close")
	else:
		_look(eye + Vector3(0.0, 1.3, 1.8), eye + Vector3(0, -0.4, -0.8), 55.0)
		await _shoot("studio_cockpit_over_shoulder")


func _part_shots() -> void:
	if not _has("set_pose"):
		print("[ho229_shots] skip parts: no Ho229Model (set_pose)")
		return
	_light(true)
	# [name, camera eye, target, pose A, pose B]
	var rear_r: Vector3 = Vector3(9.0, 3.6, 9.0)
	var rows: Array = [
		["part_elevons_pitch", rear_r, Vector3(5.0, 1.6, 3.4), {"pitch": 1.0}, {"pitch": -1.0}],
		["part_elevons_roll", Vector3(0.0, 4.5, 13.0), Vector3(0.0, 1.6, 3.0), {"roll": 1.0}, {"roll": -1.0}],
		["part_drag_rudders", Vector3(11.0, 3.4, 4.0), Vector3(7.0, 1.7, 3.2), {"yaw": 1.0}, {"yaw": -1.0}],
		["part_flaps", Vector3(6.0, 0.9, 9.0), Vector3(3.0, 1.2, 2.6), {"flaps": 0.0}, {"flaps": 1.0}],
		["part_airbrake", Vector3(-6.0, 0.8, 7.0), Vector3(-3.0, 1.1, 0.6), {"airbrake": 0.0}, {"airbrake": 1.0}],
		["part_canopy", Vector3(-4.0, 3.4, -3.5), Vector3(0.0, 2.1, -1.0), {"canopy": 0.0}, {"canopy": 1.0}],
		["part_nosewheel", Vector3(-2.6, 1.2, -5.2), Vector3(0.0, 0.6, -2.0), {"nosewheel": -1.0}, {"nosewheel": 1.0}],
	]
	for r: Array in rows:
		if not _want(str(r[0])):
			continue
		_look(r[1], r[2], 50.0)
		_pose(r[3])
		await _shoot("studio_%s_a" % r[0])
		_pose(r[4])
		await _shoot("studio_%s_b" % r[0])
		_pose({"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "flaps": 0.0, "airbrake": 0.0, "canopy": 0.0, "nosewheel": 0.0})
	if _want("part_gear"):
		# raised on stands of air so the gear can go up: the model lifted 2.5 m
		_model.position.y = 2.5
		_ground.position.y = 0.0
		var views: Array = [["side", Vector3(-12.0, 2.8, 2.0), Vector3(0.0, 2.6, -0.6)], ["under", Vector3(-7.0, 0.4, -6.0), Vector3(0.0, 3.0, -0.4)]]
		for v: Array in views:
			_look(v[1], v[2], 50.0)
			_pose({"gear": 1.0})
			await _shoot("studio_part_gear_%s_down" % v[0])
			_model.call("set_pose", {"gear": 0.0})
			_model.call("advance", 0.45)
			await _shoot("studio_part_gear_%s_doors_opening" % v[0])
			_model.call("advance", 1.05)
			await _shoot("studio_part_gear_%s_mid" % v[0])
			_model.call("advance", 1.6)
			await _shoot("studio_part_gear_%s_up" % v[0])
		_pose({"gear": 1.0})
		_model.position.y = 0.0


func _lod_shots() -> void:
	if not _has("force_lod"):
		print("[ho229_shots] skip lods: no Ho229Model (force_lod)")
		return
	_light(true)
	for i: int in 3:
		if not _want("lod%d" % i):
			continue
		_model.call("force_lod", i)
		_look(Vector3(-10.0, 5.0, -10.0), Vector3(0, 1.3, 0.3))
		await _shoot("studio_lod%d_near" % i)
		_look(Vector3(-50.0, 25.0, -50.0), Vector3(0, 1.3, 0.3), 20.0)
		await _shoot("studio_lod%d_far_zoom" % i)
	_model.call("force_lod", -1)
	# the automatic switch: the same framing at growing distances (fov narrowed to keep the size)
	if _want("lod_auto"):
		for d: float in [30.0, 70.0, 140.0, 300.0]:
			var fov: float = clampf(2.0 * rad_to_deg(atan(11.0 / d)), 1.0, 60.0)
			_look(Vector3(-d * 0.7, d * 0.3, -d * 0.7), Vector3(0, 1.3, 0.3), fov)
			await _shoot("studio_lod_auto_%dm" % int(d), 0.8)


# ================================================================== the map

func _map_set() -> void:
	_clear_flags()
	var map: Node3D = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(map)
	await get_tree().create_timer(8.0).timeout
	var p: Player = (map as MapRoot).player if map is MapRoot else null
	if p != null:
		p.global_position = Vector3(12.0, 0.1, 8.0)
		p.set_physics_process(false)
	RoundManager.stop()
	if map is MapRoot and (map as MapRoot).director != null:
		(map as MapRoot).director.kill_all(true)
	_hide_hud(get_tree().root)
	var jet: Ho229Airframe = get_tree().get_first_node_in_group(&"ho229") as Ho229Airframe
	if jet == null:
		print("[ho229_shots] skip map: no Ho229 in the map")
		map.queue_free()
		return
	for pid: StringName in Ho229Airframe.PARTS:
		jet.install(pid, true)
	_model = jet.model_root()
	_state(&"parked")
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 1600.0
	map.add_child(_cam)
	var xf: Transform3D = jet.global_transform
	var dc: DayCycle = DayCycle.of(map)
	# [name, local eye, local target, fov] in the jet's frame (nose toward -Z; the hangar door is ahead of the nose)
	var views: Array = [
		["door", Vector3(3.0, 1.7, -17.0), Vector3(0.0, 1.5, 0.0), 62.0],
		["door_in", Vector3(2.5, 1.7, -8.6), Vector3(0.0, 1.4, 0.4), 70.0],
		["close_nose", Vector3(-4.2, 1.7, -6.5), Vector3(0.0, 1.6, -1.0), 55.0],
		["close_wing", Vector3(7.5, 2.2, -3.5), Vector3(3.0, 1.5, 1.2), 55.0],
		["rear_quarter", Vector3(-7.0, 2.4, 7.5), Vector3(0.0, 1.5, 0.5), 60.0],
	]
	for lit: Array in [["day", 12.0], ["night", 0.0]]:
		if (lit[0] == "day" and not _day) or (lit[0] == "night" and not _night):
			continue
		if dc != null:
			dc.hold_hour(float(lit[1]))
		await get_tree().create_timer(2.5).timeout
		for v: Array in views:
			var nm: String = "map_hangar1_%s_%s" % [v[0], lit[0]]
			if not _want(nm):
				continue
			_cam.fov = float(v[3])
			_cam.look_at_from_position(xf * (v[1] as Vector3), xf * (v[2] as Vector3), Vector3.UP)
			_cam.make_current()
			await _shoot(nm, 1.0)
	# hangar one's lamps are §6's (u23-6-hangars): a capture-only work light so the jet itself can be judged at night
	if _night and _want("map_hangar1_lamp"):
		if dc != null:
			dc.hold_hour(0.0)
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.8, 0.55)
		lamp.light_energy = 4.0
		lamp.omni_range = 16.0
		lamp.shadow_enabled = true
		map.add_child(lamp)
		lamp.global_position = xf * Vector3(-3.5, 5.0, -5.5)
		await get_tree().create_timer(1.5).timeout
		for v2: Array in views:
			_cam.fov = float(v2[3])
			_cam.look_at_from_position(xf * (v2[1] as Vector3), xf * (v2[2] as Vector3), Vector3.UP)
			_cam.make_current()
			await _shoot("map_hangar1_lamp_%s_night" % v2[0], 1.0)
		lamp.queue_free()
	# out on the runway's threshold under the map's own sky (the flight's copy, gear down, engines idling): the honest
	# daylight look of the paint, not the studio's
	if _want("map_apron"):
		var fm: Node3D = jet.build_flight_model()
		if fm != null:
			map.add_child(fm)
			fm.global_transform = jet.flight_start_transform()
			if fm.has_method("set_pose"):
				fm.call("set_pose", {"gear": 1.0, "on_ground": true, "spool_l": 0.25, "spool_r": 0.25})
				fm.call("settle")
			var fxf: Transform3D = fm.global_transform
			var aviews: Array = [["front_quarter", Vector3(-8.5, 2.4, -10.5), Vector3(0.0, 1.3, 0.0), 55.0],
				["rear_quarter", Vector3(9.0, 3.2, 10.0), Vector3(0.0, 1.3, 0.5), 55.0],
				["side_high", Vector3(14.0, 8.0, 3.0), Vector3(0.0, 1.2, 0.0), 55.0]]
			for lit2: Array in [["day", 12.0], ["night", 0.0]]:
				if (lit2[0] == "day" and not _day) or (lit2[0] == "night" and not _night):
					continue
				if dc != null:
					dc.hold_hour(float(lit2[1]))
				await get_tree().create_timer(2.5).timeout
				for av: Array in aviews:
					_cam.fov = float(av[3])
					_cam.look_at_from_position(fxf * (av[1] as Vector3), fxf * (av[2] as Vector3), Vector3.UP)
					_cam.make_current()
					await _shoot("map_apron_%s_%s" % [av[0], lit2[0]], 1.0)
			fm.queue_free()
	map.queue_free()
	await get_tree().process_frame


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		else:
			_hide_hud(c)
