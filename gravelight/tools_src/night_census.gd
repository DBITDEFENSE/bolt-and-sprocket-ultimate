extends Node
## T-337 (UPDATE 23 section 7): the night values every map ends up with, as numbers. Loads each map like the capture
## tool does (no bots, no round, god mode), holds the day at midnight, waits, and prints one NIGHT line per map with
## the Environment's tonemap, exposure, ambient, fog, volumetric fog and adjustment values and the key light
## ("Moon") as the frame draws them: what DayCycle writes over the grades (data/look/<map>.json) and the night table
## (data/gravelight/day_cycle.json `night`). The lead re-measures with it after a merge. Headless is enough:
##   "$GODOT" --headless --audio-driver Dummy --path . res://gravelight/tools_src/night_census.tscn [-- --only=map00,map01]

const MAPS: Array = [
	["map00", "res://gravelight/maps/map00_crossroads/map00.tscn"],
	["map01", "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"],
	["map02", "res://gravelight/maps/map02_totenhafen/map02.tscn"],
	["map04a", "res://gravelight/maps/map04_fernflug/map04a.tscn"],
	["map04b", "res://gravelight/maps/map04_fernflug/map04b.tscn"],
	["map04c", "res://gravelight/maps/map04_fernflug/map04c.tscn"],
	["map04d", "res://gravelight/maps/map04_fernflug/map04d.tscn"],
]

var _only: PackedStringArray = []
var _hour: float = 0.0
var _at: Vector3 = Vector3.INF


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a.begins_with("--hour="):
			_hour = float(a.substr(7))
		elif a.begins_with("--at="):
			var v: PackedStringArray = a.substr(5).split(",")
			if v.size() >= 3:
				_at = Vector3(float(v[0]), float(v[1]), float(v[2]))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_night_census_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	for m: Array in MAPS:
		if not _only.is_empty() and not _only.has(str(m[0])):
			continue
		GameState.character_id = &"dutch"
		GameState.bot_count = 0
		GameState.bot_ai_mode = "off"
		GameState.power_on = false
		Campaign.reset()
		var map: Node = (load(str(m[1])) as PackedScene).instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		GameState.god_mode = true
		await _secs(4.0)
		RoundManager.stop()
		var dc: DayCycle = DayCycle.of(map)
		if dc != null:
			dc.hold_hour(_hour)
		if _at != Vector3.INF and map.get("player") != null:
			(map.get("player") as Node3D).global_position = _at   # `--at=x,y,z`: the values a camera there gets (a cellar, a room)
			await _secs(3.0)
		await _secs(1.5)
		print("NIGHT " + JSON.stringify(snapshot(map)))
		map.queue_free()
		await _secs(1.0)
	print("NIGHT_DONE")
	get_tree().quit()


## The night values of `map` as plain numbers (rounded) for the table.
static func snapshot(map: Node) -> Dictionary:
	var out: Dictionary = {"map": str(map.get("map_id"))}
	var we: WorldEnvironment = LookGrade.find_env(map)
	if we != null and we.environment != null:
		var e: Environment = we.environment
		out["tonemap"] = e.tonemap_mode
		out["exposure"] = snappedf(e.tonemap_exposure, 0.001)
		out["white"] = snappedf(e.tonemap_white, 0.01)
		out["ambient_source"] = e.ambient_light_source
		out["ambient_color"] = "#" + e.ambient_light_color.to_html(false)
		out["ambient_energy"] = snappedf(e.ambient_light_energy, 0.001)
		out["ambient_sky"] = snappedf(e.ambient_light_sky_contribution, 0.01)
		out["fog"] = e.fog_enabled
		out["fog_density"] = snappedf(e.fog_density, 0.0001)
		out["fog_color"] = "#" + e.fog_light_color.to_html(false)
		out["fog_energy"] = snappedf(e.fog_light_energy, 0.01)
		out["fog_sky_affect"] = snappedf(e.fog_sky_affect, 0.01)
		out["vol"] = e.volumetric_fog_enabled
		out["vol_density"] = snappedf(e.volumetric_fog_density, 0.0001)
		out["vol_albedo"] = "#" + e.volumetric_fog_albedo.to_html(false)
		out["vol_emission"] = "#" + e.volumetric_fog_emission.to_html(false)
		out["vol_emission_energy"] = snappedf(e.volumetric_fog_emission_energy, 0.01)
		out["vol_ambient_inject"] = snappedf(e.volumetric_fog_ambient_inject, 0.01)
		out["adj"] = e.adjustment_enabled
		out["brightness"] = snappedf(e.adjustment_brightness, 0.001)
		out["contrast"] = snappedf(e.adjustment_contrast, 0.001)
		out["saturation"] = snappedf(e.adjustment_saturation, 0.001)
		out["sdfgi"] = e.sdfgi_enabled
		out["sdfgi_energy"] = snappedf(e.sdfgi_energy, 0.01)
		out["ssil"] = e.ssil_enabled
		out["bg_color"] = "#" + e.background_color.to_html(false)
		out["bg_mode"] = e.background_mode
	var dc: DayCycle = DayCycle.of(map)
	out["day_cycle"] = dc != null
	if dc != null:
		out["hour"] = snappedf(dc.hour, 0.01)
		out["day"] = snappedf(float(dc.now.get("day", 0.0)), 0.001)
		out["indoor"] = snappedf(dc.indoor, 0.01)
		out["below"] = snappedf(dc.cellar, 0.01)
		var cam: Camera3D = map.get_viewport().get_camera_3d()
		out["camera_y"] = snappedf(cam.global_position.y, 0.01) if cam != null else null
	var key: DirectionalLight3D = map.find_child("Moon", true, false) as DirectionalLight3D
	if key == null:
		for n: Node in map.find_children("*", "DirectionalLight3D", true, false):
			key = n as DirectionalLight3D
			break
	if key != null:
		out["key"] = str(key.name)
		out["key_energy"] = snappedf(key.light_energy, 0.001)
		out["key_color"] = "#" + key.light_color.to_html(false)
		out["key_indirect"] = snappedf(key.light_indirect_energy, 0.01)
		out["key_fog"] = snappedf(key.light_volumetric_fog_energy, 0.01)
		out["key_specular"] = snappedf(key.light_specular, 0.01)
		out["key_shadow"] = key.shadow_enabled
		out["key_elevation"] = snappedf(rad_to_deg(asin(clampf(key.global_basis.z.y, -1.0, 1.0))), 0.1)   # degrees above the horizon
	var dirs: int = map.find_children("*", "DirectionalLight3D", true, false).size()
	out["directional_lights"] = dirs
	return out
