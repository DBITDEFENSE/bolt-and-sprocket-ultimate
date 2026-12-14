extends Node
## T-422 (Claude Zombies UPDATE 36 §12): the Deep's pictures, taken through the player's own eyes in a real Map 0
## match (god mode, the round stopped, no zombies but the ones a shot asks for):
##   rooms   every room of Level -1 (the Inn's cellars, the map's power off and on) and of Levels -2..-4 (the Deep's
##           power on and off: GameState flag deep_light), one picture each
##   walls   the arch and the winze seals before, a second after and when the dust has settled
##   grab    a ceiling ambusher dropping onto you in Root Hall (the grip turns your view onto it)
##   snatch  the Nachtmahr from the ground (it takes a bot) and from the victim's eyes (the circle, the dive, the
##           carry, the fall with DEPLOY on screen)
##   clip    a 26 s walk-through for the launcher: frames to <out>/clip/NNNNN.jpg (tools/u36_shots.sh makes the mp4)
## Rendered and off-screen (the owner allowed rendered runs for UPDATE 36), silent, with --fixed-fps so game time is
## the same on every run:
##   "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --fixed-fps 30 --path . \
##       res://gravelight/tools_src/shots_u36.tscn -- --out=<abs dir> [--only=rooms,walls,grab,snatch,clip]
## JPEGs (q 0.88): <out>/<shot>.jpg. The profile and settings it writes are its own _qa_ files.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const Gen := preload("res://gravelight/tools_src/gen_map00_deep.gd")
const EYE: float = 1.62
## Level -1, the Inn's own cellars (docs/u36/DEEP_LAYOUT.md): [where you stand, what you look at].
const UPPER: Dictionary = {
	"m1_old_cellar": [Vector3(19.5, -3.2, 13.0), Vector3(3.0, -2.3, 4.0)],
	"m1_old_cellar_arch": [Vector3(5.5, -3.2, 12.5), Vector3(0.3, -2.2, 10.0)],
	"m1_store_tunnel": [Vector3(21.7, -3.2, -14.6), Vector3(21.7, -2.6, -20.0)],
	"m1_crypt_ossuary": [Vector3(22.0, -3.2, -44.0), Vector3(28.0, -3.0, -46.8)],
}
## The Drifts are long: one picture for each, from inside.
const DRIFTS: Dictionary = {
	"salt_drift": [Vector3(18.0, -10.0, -18.5), Vector3(18.0, -8.9, -30.0)],
	"well_drift": [Vector3(10.0, -10.0, 37.5), Vector3(10.0, -8.9, 24.0)],
}
## The seals worth a before/after (map00.json blast_walls): [where you stand, what you look at].
const WALLS: Dictionary = {
	"arch": [Vector3(4.2, -3.2, 11.2), Vector3(0.27, -2.3, 10.0)],
	"winze": [Vector3(18.4, -19.0, 10.8), Vector3(22.0, -18.1, 10.0)],
}
const YARD: Vector3 = Vector3(12.0, 0.0, -14.0)   # the open snow north of the inn: sky all round

var _out: String = ""
var _only: PackedStringArray = []
var _map: MapRoot
var _deep: Node
var _saved: int = 0
var _rec: bool = false
var _frame: int = 0
var _aim: Node3D = null   # the snatch shots: the view follows it


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
	if _out == "":
		_out = ProjectSettings.globalize_path("res://").path_join("docs/u36/shots")
	DirAccess.make_dir_recursive_absolute(_out)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_shots_u36_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shots_u36_settings.cfg"
	GLSettings.values["graphics_preset"] = "high"
	for k: Variant in (GLSettings.PRESETS.get("high", {}) as Dictionary).keys():
		GLSettings.values[str(k)] = GLSettings.PRESETS["high"][k]
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["bot_local_ai"] = false
	Campaign.reset()
	GameState.character_id = &"dutch"
	GameState.bot_count = 1 if _wants("snatch") or _wants("clip") else 0
	GameState.bot_ai_mode = "off"
	GameState.god_mode = true
	seed(4220)
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred()


func _wants(part: String) -> bool:
	return _only.is_empty() and part != "clip" or _only.has(part)


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _aim != null and is_instance_valid(_aim) and _map != null and _map.player != null:
		_look_at(_map.player, _aim.global_position)


func _skip(s: float) -> void:
	if s <= 0.0:
		return
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(s).timeout
	RenderingServer.render_loop_enabled = true
	await _frames(2)


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	_hide_layers()
	if DisplayServer.get_name() == "headless":
		print("[shots_u36] (headless: no picture) ", name)
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".jpg")
	img.save_jpg(path, 0.88)
	_saved += 1
	print("[shots_u36] ", path)


## Everything over the picture but the look (LookPost), the fear's own screen (DreadFx) and the freefall's DEPLOY.
func _hide_layers() -> void:
	for cl: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var keep: bool = cl is LookPost or str(cl.name) == "BlastScreen"
		var par: Node = cl.get_parent()
		if par != null and par.get_script() != null and str((par.get_script() as Script).resource_path).ends_with("snatch_fall.gd"):
			keep = true
		if cl.get_script() != null and str((cl.get_script() as Script).resource_path).ends_with("dread_fx.gd"):
			keep = true
		if not keep:
			(cl as CanvasLayer).visible = false


## Stand the player at `at` (the floor) looking at `look`.
func _stand(at: Vector3, look: Vector3) -> void:
	var p: Player = _map.player
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	_look_at(p, look)


func _look_at(p: Player, look: Vector3) -> void:
	var eye: Vector3 = p.global_position + Vector3.UP * EYE
	var d: Vector3 = look - eye
	var flat: float = Vector2(d.x, d.z).length()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set_look_pitch(atan2(d.y, maxf(flat, 0.01)))


func _power(on: bool) -> void:
	GameState.set_flag(&"deep_light", on)
	if _deep != null:
		(_deep.get(&"dying") as Dictionary).clear()
		_deep.set(&"was_lit", on)


func _run() -> void:
	await _skip(14.0)     # the map's opening plays out
	RoundManager.stop()
	_map.director.kill_all(true)
	_deep = _map.get_node_or_null("TheDeep")
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(17.0)
	if _deep == null:
		push_error("[shots_u36] no TheDeep on the map")
		get_tree().quit(1)
		return
	if _wants("rooms"):
		await _rooms()
	if _wants("walls"):
		await _walls()
	if _wants("grab"):
		await _grab()
	if _wants("snatch"):
		await _snatch()
	if _wants("clip"):
		await _clip()
	print("[shots_u36] %d pictures in %s" % [_saved, _out])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit()


func _rooms() -> void:
	GameState.power_on = false
	for name: String in UPPER.keys():
		_stand(UPPER[name][0], UPPER[name][1])
		await _skip(1.2)
		await _shot(name + "_mappower_off")
	GameState.power_on = true
	GLBus.power_activated.emit()
	await _skip(1.0)
	for name: String in UPPER.keys():
		_stand(UPPER[name][0], UPPER[name][1])
		await _skip(1.2)
		await _shot(name + "_mappower_on")
	var gen: RefCounted = Gen.new()
	var named: Dictionary = {}
	for c: Vector3 in Gen.ROOMS.keys():
		named[str(Gen.ROOMS[c]).to_lower().replace("'", "").replace(" ", "_")] = c
	for on: bool in [true, false]:
		_power(on)
		for name: String in named.keys():
			var c: Vector3 = named[name]
			var half: float = float(gen.call(&"bay_width", c)) - 1.4
			_stand(c + Vector3(-half, 0.0, half), c + Vector3(half, 1.0, -half))
			await _skip(0.8)
			_power(on)
			await _frames(3)
			await _shot("%s_power_%s" % [name, "on" if on else "off"])
		for name: String in DRIFTS.keys():
			_stand(DRIFTS[name][0], DRIFTS[name][1])
			await _skip(0.8)
			_power(on)
			await _frames(3)
			await _shot("%s_power_%s" % [name, "on" if on else "off"])
	_power(true)


func _walls() -> void:
	_power(true)
	var walls: Dictionary = _deep.get(&"walls")
	for id: String in WALLS.keys():
		var w: Node = walls.get(id)
		if w == null:
			print("[shots_u36] no wall ", id)
			continue
		_stand(WALLS[id][0], WALLS[id][1])
		await _skip(1.5)
		await _shot("wall_%s_before" % id)
		w.call(&"hit", "frag", 99999.0, _map.player.player_id)
		await _secs(0.35)
		await _shot("wall_%s_blast" % id)
		await _secs(1.4)
		await _shot("wall_%s_dust" % id)
		await _skip(6.0)
		_stand(WALLS[id][0], WALLS[id][1])
		await _frames(3)
		await _shot("wall_%s_after" % id)


func _grab() -> void:
	_power(true)
	var spot: Node = null
	for s: Node in _deep.fear.spots:
		if str(s.get(&"spot_id")) == "root_hall":
			spot = s
	if spot == null:
		print("[shots_u36] no root_hall spot")
		return
	var at: Vector3 = (spot as Node3D).global_position
	_stand(at + Vector3(0.6, 0, 0.4), at + Vector3(-3.0, 1.2, -3.0))
	await _skip(1.0)
	GameState.god_mode = false   # god mode can't be caught: the clutch needs it off (Normal never takes you under 1)
	GameState.set_flag(spot.call(&"flag"), true)
	spot.call(&"spring", _map.player)
	var waited: float = 0.0
	for t: float in [0.25, 0.55, 0.9, 1.4, 2.2]:
		await _secs(t - waited)
		waited = t
		await _shot("grab_ceiling_%03d" % int(t * 100.0))
	_map.director.kill_all(true)
	GameState.god_mode = true
	_map.player.hp = _map.player.max_hp
	await _skip(3.0)


func _snatch() -> void:
	var dc: DayCycle = DayCycle.of(_map)
	var bot: Player = null
	for v: Variant in _map.players.values():
		if v != _map.player and v is Player:
			bot = v
	var dir: Node = _deep.get(&"snatch")
	if dir == null:
		print("[shots_u36] no snatch director")
		return
	# from the ground: it takes the bot, you watch
	if bot != null:
		_stand(YARD, YARD + Vector3(0, 6, -10))
		bot.global_position = YARD + Vector3(-3.0, 0.1, -9.0)
		bot.velocity = Vector3.ZERO
		await _skip(1.0)
		var s: Node3D = dir.call(&"send", bot)
		_aim = s
		await _secs(2.0)
		await _shot("snatch_ground_circle")
		while is_instance_valid(s) and int(s.get(&"state")) == 0:
			await _frames(1)
		await _secs(1.4)
		await _shot("snatch_ground_dive")
		while is_instance_valid(s) and int(s.get(&"state")) == 1:
			await _frames(1)
		await _secs(1.2)
		await _shot("snatch_ground_carry")
		await _secs(2.0)
		await _shot("snatch_ground_carry_high")
		_aim = null
		if is_instance_valid(s):
			s.call(&"take", 9999.0, _map.player.player_id)   # shot down high: the bot falls and opens its chute
		await _skip(10.0)
		dir.set(&"cooldown", 0.0)
		dir.set(&"current", null)
	# from the victim's eyes
	_stand(YARD, YARD + Vector3(0, 8, -10))
	await _skip(1.0)
	var v: Node3D = dir.call(&"send", _map.player)
	_aim = v
	await _secs(2.2)
	await _shot("snatch_victim_circle")
	while is_instance_valid(v) and int(v.get(&"state")) == 0:
		await _frames(1)
	await _secs(1.6)
	await _shot("snatch_victim_dive")
	_aim = null   # the carry turns the view onto its face by itself
	while is_instance_valid(v) and int(v.get(&"state")) == 1:
		await _frames(1)
	await _secs(1.0)
	await _shot("snatch_victim_carry")
	await _secs(2.4)
	await _shot("snatch_victim_carry_high")
	if is_instance_valid(v):
		v.call(&"take", 9999.0, 2)   # a squadmate kills it high: it lets go
	await _secs(0.5)
	await _shot("snatch_victim_fall_deploy")
	await _skip(8.0)


## The walk-through: four beats in one take, each recorded only while it plays (the set-ups between are not).
func _clip() -> void:
	var dir: String = _out.path_join("clip")
	DirAccess.make_dir_recursive_absolute(dir)
	_power(true)
	# 1. down the Salt Drift, the lamps lit (6 s)
	var a: Vector3 = Vector3(18.0, -10.0, -10.5)
	var b: Vector3 = Vector3(18.0, -10.0, -34.0)
	_stand(a, b + Vector3.UP * 1.2)
	await _skip(1.2)
	await _record(dir, 6.0, func(t: float) -> void:
		var at: Vector3 = a.lerp(Vector3(18.0, -10.0, -18.0), t / 6.0)
		_stand(at, b + Vector3.UP * (1.2 + 0.25 * sin(t * 1.3))))
	# 2. the power dies, lamp by lamp, toward you (6 s)
	await _record(dir, 0.1, func(_t: float) -> void: pass)
	GameState.set_flag(&"deep_light", false)
	await _record(dir, 6.0, func(t: float) -> void:
		_stand(Vector3(18.0, -10.0, -18.0), b + Vector3.UP * (1.1 - 0.15 * t / 6.0)))
	# 3. Root Hall: the roof drops on you (5 s)
	_power(true)
	var spot: Node = null
	for s: Node in _deep.fear.spots:
		if str(s.get(&"spot_id")) == "root_hall":
			spot = s
	if spot != null:
		var at2: Vector3 = (spot as Node3D).global_position
		_stand(at2 + Vector3(0.6, 0, 0.4), at2 + Vector3(-3.0, 1.2, -3.0))
		await _skip(1.0)
		await _record(dir, 1.2, func(t: float) -> void:
			_stand(at2 + Vector3(0.6 + 0.3 * t, 0, 0.4 + 0.3 * t), at2 + Vector3(-3.0, 1.2, -3.0)))
		GameState.god_mode = false
		GameState.set_flag(spot.call(&"flag"), true)
		spot.call(&"spring", _map.player)
		await _record(dir, 3.8, func(_t: float) -> void: pass)
		_map.director.kill_all(true)
		GameState.god_mode = true
		_map.player.hp = _map.player.max_hp
	# 4. the winze seal goes (5 s)
	var w: Node = (_deep.get(&"walls") as Dictionary).get("winze")
	if w != null:
		_stand(WALLS["winze"][0], WALLS["winze"][1])
		await _skip(1.0)
		await _record(dir, 1.3, func(_t: float) -> void: pass)
		w.call(&"hit", "frag", 99999.0, _map.player.player_id)
		var w0: Vector3 = WALLS["winze"][0]
		var w1: Vector3 = WALLS["winze"][1]
		var flat: Vector3 = Vector3(w1.x, w0.y, w1.z)
		await _record(dir, 3.7, func(t: float) -> void:   # a slow step toward the opened seal through the dust
			_stand(w0.lerp(flat, 0.4 * t / 3.7), w1))
	# 5. outside, it takes you (the dive and the carry, 5 s)
	var sd: Node = _deep.get(&"snatch")
	if sd != null:
		_stand(YARD, YARD + Vector3(0, 8, -10))
		await _skip(1.0)
		var v: Node3D = sd.call(&"send", _map.player)
		_aim = v
		await _skip(3.2)
		await _record(dir, 5.5, func(_t: float) -> void:
			if is_instance_valid(v) and int(v.get(&"state")) >= 2:
				_aim = null)
		_aim = null
	print("[shots_u36] clip: %d frames in %s" % [_frame, dir])


## Record `secs` of game time (one JPEG a frame at the fixed fps), calling `step(t)` before each frame.
func _record(dir: String, secs: float, step: Callable) -> void:
	var t: float = 0.0
	var dt: float = 1.0 / 30.0   # the run's --fixed-fps 30: one frame is 1/30 s of game time
	while t < secs:
		step.call(t)
		_hide_layers()
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame   # no renderer: no draw to wait for (a dry run)
		else:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(dir.path_join("%05d.jpg" % _frame), 0.9)
		_frame += 1
		t += dt
