extends Node
## T-386 frames (docs/u28/t386_gore.md) on Map 0, through the calls the game makes: the same pool and spatter laid on
## the snow by the road lamp north of the inn, the taproom's dark boards and the cellar's stone (by the lantern), each by
## day and at night, fresh and dried; a line of boot prints leaving each pool (footfalls) and plain prints in the
## snow; the pistol and the rifle in hand after three close kills, at the hip and aimed (the sights must stay clear).
## Untyped calls into GoreFx on purpose: the same script runs on the code before T-386 for the "before" frames (it
## skips what that code has not got: prints at footfalls, the weapon's blood).
##   tools/wsl_u28_gore_shots.sh <tag> [--only=floors,prints,weapon]
## Frames: <out>/<scene>_<ground>_<when>.png; the log prints each mark's ground look.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const NIGHT: float = 1.0
const DAY: float = 12.5

var _out: String = ""
var _only: PackedStringArray = PackedStringArray()
var _scale: float = 0.67
var _map: MapRoot
var _cam: Camera3D
var _saved: int = 0
var _dc: DayCycle
## [name, pool spot (floor height found by a ray), camera from (offset), look at (offset), the way the prints go,
##  has daylight]
var _spots: Array = [
	["snow", Vector3(36.2, 6.0, -9.6), Vector3(-2.4, 2.0, 2.5), Vector3(0.3, 0.0, -0.4), Vector3(-1, 0, -0.35), true],
	["boards", Vector3(20.4, 1.5, 7.0), Vector3(-0.9, 2.0, 2.9), Vector3(-0.6, 0.0, -0.2), Vector3(-1, 0, 0.15), true],
	["stone", Vector3(25.7, -2.0, 24.1), Vector3(1.6, 1.6, -2.3), Vector3(0.6, 0.0, 0.1), Vector3(1, 0, -0.1), false],
]
var _floor_y: Dictionary = {}


func _ready() -> void:
	ProfileSave.path = "user://_qa_shots_u28_gore_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--scale="):
			_scale = float(a.substr(8))
	if _out == "":
		_out = ProjectSettings.globalize_path("res://").path_join("morning/screenshots/u28/gore/after")
	DirAccess.make_dir_recursive_absolute(_out)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	GLSettings.path = "user://_qa_shots_u28_gore_settings.cfg"
	GLSettings.values["vfx_quality"] = "high"
	GLSettings.values["gore"] = "full"
	GLSettings.values["homage_bosses"] = false
	Campaign.reset()
	GameState.character_id = &"dutch"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	GameState.god_mode = true
	seed(4711)
	get_viewport().scaling_3d_scale = _scale
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


## `s` seconds of game time without drawing them (software rendering is slow).
func _skip(s: float) -> void:
	if s <= 0.0:
		return
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(s).timeout
	RenderingServer.render_loop_enabled = true
	await _frames(2)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("[shots_u28_gore] (headless: no picture) ", name, _stats())
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	_saved += 1
	print("[shots_u28_gore] ", path, _stats())


func _stats() -> String:
	var g: Object = Effects.get("gore") as Object
	if g == null:
		return ""
	var s: Dictionary = g.get("stats")
	return "  marks %d (snow %s, wood %s), prints %s, snow prints %s" % [int(s.get("marks", 0)), str(s.get("snow", "-")), str(s.get("wood", "-")),
		str(s.get("prints", "-")), str(s.get("snow_prints", "-"))]


func _wants(scene: String) -> bool:
	return _only.is_empty() or _only.has(scene)


func _hide_layers() -> void:
	for cl: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not (cl is LookPost) and str(cl.name) != "Screen":
			(cl as CanvasLayer).visible = false


func _ray_floor(at: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, 1)
	return _map.get_world_3d().direct_space_state.intersect_ray(q)


func _hour(h: float) -> void:
	if _dc != null:
		_dc.hold_hour(h)
	await _skip(1.0)
	await _frames(3)


func _look(from: Vector3, at: Vector3, fov: float = 60.0) -> void:
	_cam.fov = fov
	_cam.global_position = from
	_cam.look_at(at, Vector3.UP)
	_cam.make_current()


## The same blood on each ground: a pool, its cast-off spatter, a shotgun's floor drops round it.
func _lay(spot: Vector3) -> void:
	var g: Object = Effects.get("gore") as Object
	g.call("new_frame")
	g.call("pool_under", spot + Vector3.UP * 0.4, 1.15)
	if g.has_method("last_ground"):
		print("[shots_u28_gore] pool at %s: ground look %d (0 stone, 1 snow, 2 wood)" % [str(spot), int(g.call("last_ground"))])
	for i: int in 6:
		g.call("new_frame")
		var at: Vector3 = spot + Vector3(randf_range(-0.6, 0.6), 1.1, randf_range(-0.6, 0.6))
		Effects.zombie_hit(at, Vector3(randf_range(-0.3, 0.3), -1.0, randf_range(-0.3, 0.3)).normalized(), &"trench_gun", false)


## Boot prints leaving the pool along `way`: the player trod in it; nine footfalls, left and right.
func _prints(spot: Vector3, way: Vector3, p: Node3D) -> void:
	var g: Object = Effects.get("gore") as Object
	if not g.has_method("footfall"):
		return
	g.call("track", p, 3, 9)    # GoreFx.PRINT
	var dir: Vector3 = way.normalized()
	var pos: Vector3 = spot + dir * 0.55
	for i: int in 16:
		g.call("new_frame")
		g.call("footfall", p, pos + Vector3.UP * 0.05, dir, i % 2, "")
		pos += dir * 0.38
		await get_tree().physics_frame


func _run() -> void:
	await _skip(14.0)     # the map's opening plays out
	RoundManager.stop()
	_map.director.kill_all(true)
	_hide_layers()
	_dc = DayCycle.of(_map)
	_cam = Camera3D.new()
	_map.add_child(_cam)
	var p: Player = _map.player
	if p != null:
		p.global_position = Vector3(8.0, 0.2, 3.0)   # out of every frame
	await get_tree().physics_frame
	if _wants("probe"):
		# what the footsteps (and now the blood) take the ground to be, on a grid round the inn
		var space: PhysicsDirectSpaceState3D = _map.get_world_3d().direct_space_state
		for zi: int in range(-40, 64, 4):
			var row: String = ""
			for xi: int in range(-24, 64, 4):
				var h: Dictionary = _ray_floor(Vector3(float(xi), 8.0, float(zi)))
				var c: Node = h.get("collider") as Node
				row += (SurfaceTable.resolve(c, h["position"], space).substr(0, 2) if c != null else "..") + " "
			print("[shots_u28_gore] z %4d: %s" % [zi, row])
		for at: Vector3 in [Vector3(13.6, 8, 37.6), Vector3(0, 8, 50), Vector3(20.4, 1.5, 7.0), Vector3(12, 8, -14), Vector3(30, 8, 30)]:
			var h2: Dictionary = _ray_floor(at)
			var c2: Node = h2.get("collider") as Node
			if c2 != null:
				print("[shots_u28_gore] %s -> %s (parent %s, meta %s)" % [str(at), str(c2.get_path()), str(c2.get_parent().name), str(c2.get_meta("surface", "")) + "/" + str(c2.get_parent().get_meta("surface", ""))])
	for s: Array in _spots:
		var hit: Dictionary = _ray_floor(s[1] as Vector3)
		var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else (s[1] as Vector3).y
		_floor_y[s[0]] = y
		var col: Node = hit.get("collider") as Node
		print("[shots_u28_gore] %s floor y %.2f on %s (SurfaceTable: %s)" % [s[0], y, str(col.name) if col != null else "-",
			SurfaceTable.resolve(col, hit.get("position", Vector3.ZERO), _map.get_world_3d().direct_space_state) if col != null else "-"])
	if _wants("floors") or _wants("prints"):
		for s: Array in _spots:
			var spot: Vector3 = Vector3((s[1] as Vector3).x, float(_floor_y[s[0]]), (s[1] as Vector3).z)
			_lay(spot)
			if _wants("prints") and p != null:
				await _prints(spot, s[4] as Vector3, p)
		await _skip(11.0)     # the pools spread
		for s: Array in _spots:
			var spot2: Vector3 = Vector3((s[1] as Vector3).x, float(_floor_y[s[0]]), (s[1] as Vector3).z)
			_look(spot2 + (s[2] as Vector3), spot2 + (s[3] as Vector3), 58.0)
			if bool(s[5]):
				await _hour(DAY)
				await _shot("floor_%s_day_wet" % s[0])
			await _hour(NIGHT)
			await _shot("floor_%s_night_wet" % s[0])
		await _skip(70.0)     # dried
		for s: Array in _spots:
			var spot3: Vector3 = Vector3((s[1] as Vector3).x, float(_floor_y[s[0]]), (s[1] as Vector3).z)
			_look(spot3 + (s[2] as Vector3), spot3 + (s[3] as Vector3), 58.0)
			await _hour(NIGHT)
			await _shot("floor_%s_night_dry" % s[0])
	if _wants("snowprints") and p != null:
		# plain prints in bare snow: the player walks a line by the road lamp
		var g: Object = Effects.get("gore") as Object
		if g.has_method("footfall"):
			var start: Vector3 = Vector3(34.0, float(_floor_y["snow"]), -12.4)
			for i: int in 14:
				g.call("new_frame")
				g.call("footfall", p, start + Vector3(0.36 * float(i), 0.05, -0.12 * float(i)), Vector3(1, 0, -0.33), i % 2, "")
				await get_tree().physics_frame
			_look(start + Vector3(-1.4, 1.8, 2.0), start + Vector3(2.2, 0.0, -0.8), 58.0)
			await _hour(DAY)
			await _shot("snowprints_day")
			await _hour(NIGHT)
			await _shot("snowprints_night")
	if _wants("weapon") and p != null and p.weapons != null and p.weapons.get("blood") != null:
		await _hour(NIGHT)
		p.global_position = Vector3(19.0, 0.1, 9.5)
		p.rotation.y = -PI * 0.5      # facing east, the taproom's lamps
		var pc: Array[Node] = p.find_children("*", "Camera3D", true, false)
		if not pc.is_empty():
			(pc[0] as Camera3D).make_current()
		for wid: StringName in [&"m1911", &"m1_garand"]:
			p.weapons.give_weapon(wid)
			await _skip(1.2)
			var gb: Object = p.weapons.get("blood") as Object
			var eye: Vector3 = p.camera.global_position
			var fwd: Vector3 = -p.camera.global_basis.z
			await _shot("weapon_%s_clean" % wid)
			for k: int in 3:
				gb.call("kill_at", eye + fwd * 0.9, eye)
			await _frames(4)
			await _shot("weapon_%s_hip" % wid)
			Input.action_press(&"ads")
			await _secs(0.9)
			await _shot("weapon_%s_ads" % wid)
			Input.action_release(&"ads")
			await _secs(0.6)
			print("[shots_u28_gore] %s blood %.2f shown %s" % [wid, float(gb.call("amount", 0)), str(gb.call("shown", 0))])
	print("[shots_u28_gore] %d screenshots in %s" % [_saved, _out])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit()
