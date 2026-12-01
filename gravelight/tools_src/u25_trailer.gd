extends Node
## UPDATE 25 (T-359a) trailer takes: one run drives the real local Player on the Gun Feel Gym (T-357's test_gym)
## through six scripted beats, recorded with the movie writer (the game's own sound goes into the AVI). Each beat
## prints "[trailer] BEAT <name> frames <first> <last>" (movie frames at --fixed-fps; cut the AVI there).
##   sway     weapon sway while turning (first person, Thompson, the firing lane)
##   ads      sprint into aiming down sights (first person, M1 Garand)
##   garand   the M1 Garand's last round and the clip's ping (first person, ADS)
##   shove    a shove sends a zombie off the pit's ledge (first person for the push, a side camera for the fall)
##   shield   a body shield: grab a staggered zombie, hold it, M1911 one-handed, throw it (first person)
##   dive     the dolphin dive (first person run-up, a side camera for the dive and the belly landing)
## No caption, no GOD MODE text. Off-screen and silent:
##   godot_w --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --write-movie <abs>/x.avi --fixed-fps 60
##           --path . res://gravelight/tools_src/u25_trailer.tscn -- --offscreen --feel=heavy [--beats=sway,ads,...]
## tools/u25_trailer.sh runs it and cuts the takes; prints "[trailer] DONE" at the end.

const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const FPS: int = 60
const ALL_BEATS: Array[String] = ["sway", "ads", "garand", "dive", "shove", "shield"]   # (the dive before the fights: no corpses in its background)
const LANE_POS: Vector3 = Vector3(4.0, 0.05, 36.0)    # the firing line, looking down the lane (+x)
const LANE_YAW: float = -90.0
const ROOM_POS: Vector3 = Vector3(16.0, 0.05, 22.0)   # the open room, looking east across it
const PARK_AT: Vector3 = Vector3(3.0, 0.05, 2.5)      # the corridor: where the dummies wait out of sight
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire",
	&"ads", &"crouch", &"jump", &"prone", &"shove", &"look_left", &"look_right"]

var _beats: Array[String] = []
var _map: Node3D
var _g: GymDummies
var _p: Player
var _rb: RemoteBody
var _side: Camera3D
var _follow: bool = false
var _follow_off: Vector3 = Vector3(0, 0.7, 0)
var _god_label: Label = null
var _held: Dictionary = {}
var _sweeps: Array = []         # [[start s, length s, yaw degrees], ...]: the hand's mouse movement, eased (the sway beat)
var _sweep_t: float = -1.0      # < 0: no sweep running
var _sweep_prev: Vector2 = Vector2.ZERO


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beats="):
			for b: String in a.trim_prefix("--beats=").split(","):
				_beats.append(b)
	if _beats.is_empty():
		_beats.assign(ALL_BEATS)
	ProfileSave.path = "user://_qa_profile_trailer.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	GLSettings.values["body_shield"] = "on"
	GLSettings.values["bots"] = 0
	GLSettings.values["subtitles"] = false
	GLSettings.values["fov"] = 80.0
	GLSettings.values["sprint_mode"] = "hold"
	GLSettings.values["prone_enabled"] = true
	GLSettings.values["smooth_motion"] = true
	GLSettings.apply_input_defaults(GLData.table("input_defaults"))   # (the data's keys; never the owner's own binds)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never capture the owner's mouse
	if _god_label == null or not is_instance_valid(_god_label):
		_god_label = null
		if Engine.get_process_frames() % 20 == 0:
			_god_label = _find_god_label(get_tree().root)
	if _god_label != null:
		_god_label.visible = false   # no debug text in the trailer
	if Engine.get_process_frames() % 30 == 0:
		_hide_labels(get_tree().root)   # the gym's station signs and the puppet's name plate: nothing written but the HUD


func _hide_labels(n: Node) -> void:
	var l3: Label3D = n as Label3D
	if l3 != null:
		l3.visible = false
		return
	for c: Node in n.get_children():
		_hide_labels(c)


func _find_god_label(n: Node) -> Label:
	var l: Label = n as Label
	if l != null and l.text.begins_with("GOD MODE"):
		return l
	for c: Node in n.get_children():
		var r: Label = _find_god_label(c)
		if r != null:
			return r
	return null


func _physics_process(delta: float) -> void:
	if _p == null:
		return
	if _sweep_t >= 0.0:   # the mouse: the Player's own path (Player.mouse_look), so the viewmodel's sway reads it
		_sweep_t += delta
		var cur: Vector2 = _sweep_at(_sweep_t)
		_p.mouse_look(cur - _sweep_prev)
		_sweep_prev = cur
	if _rb != null and is_instance_valid(_rb):
		if _side != null and _side.current:
			_rb.global_position = _p.global_position
			_rb.rotation.y = _p.rotation.y
			_rb.update_pose(delta, _p.horizontal_speed(), _p.look_angles().x, NetMatch.local_flags(_p))
		else:
			_rb.global_position = Vector3(0.0, -500.0, 0.0)   # (the first-person camera sits inside the puppet: keep it away)
	if _follow and _side != null and _side.current:
		_side.look_at(_p.global_position + _follow_off, Vector3.UP)


## Where the hand has moved the mouse by this time, in counts (x right).
func _sweep_at(t: float) -> Vector2:
	var cm: Dictionary = (GLData.table("gunfeel") as Dictionary).get("camera", {}) as Dictionary
	var px_per_rad: float = 1.0 / (float(cm.get("mouse_rad_per_count", 0.0022)) * GLSettings.get_f("sensitivity"))
	var yaw: float = 0.0
	for s: Array in _sweeps:
		var k: float = clampf((t - float(s[0])) / float(s[1]), 0.0, 1.0)
		yaw += float(s[2]) * (0.5 - 0.5 * cos(PI * k))
	return Vector2(deg_to_rad(yaw), 0.0) * px_per_rad


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _ticks(int(round(s * float(FPS))))


func _hold(a: StringName, on: bool) -> void:
	if not InputMap.has_action(a):
		return
	if on and not bool(_held.get(a, false)):
		Input.action_press(a)
		_held[a] = true
	elif not on and bool(_held.get(a, false)):
		Input.action_release(a)
		_held[a] = false


func _release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_held.clear()


func _tap(action: StringName, ticks: int = 2) -> void:
	Input.action_press(action)
	await _ticks(ticks)
	Input.action_release(action)


func _run() -> void:
	_map = (load(GYM) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	for i: int in 900:
		await get_tree().physics_frame
		_g = get_tree().get_first_node_in_group(GymDummies.GROUP) as GymDummies
		if _g != null and not _g.is_pending() and _g.dummy("idle") != null and _g.dummy("idle").hold_still and _g.dummy("free1") != null \
				and _g.dummy("free1").state == Zombie.State.CHASE:
			break
	_p = (_map as MapRoot).player
	for bi: int in AudioServer.bus_count:
		var bn: String = AudioServer.get_bus_name(bi).to_lower()
		print("[trailer] bus %s" % bn)
		if bn.contains("music") or bn.begins_with("vo"):
			AudioServer.set_bus_mute(bi, true)   # (the game's sound: guns, steps, hits; not the operator's line or the music bed)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_p.set_process_unhandled_input(false)
	GameState.phase = GameState.Phase.PLAYING
	_side = Camera3D.new()
	_side.fov = 58.0
	_side.cull_mask = _side.cull_mask & ~(1 << 19)   # (not the first-person viewmodel)
	add_child(_side)
	_rb = RemoteBody.new()
	add_child(_rb)
	_rb.setup(&"dutch", 2)
	_rb.visible = false
	_park_all()
	await _ticks(90)
	for b: String in _beats:
		_release_all()
		_to_fp()
		match b:
			"sway":
				await _beat_sway()
			"ads":
				await _beat_ads()
			"garand":
				await _beat_garand()
			"shove":
				await _beat_shove()
			"shield":
				await _beat_shield()
			"dive":
				await _beat_dive()
	_release_all()
	print("[trailer] DONE")
	get_tree().quit(0)


# ---------------------------------------------------------------- helpers

func _mark(name_: String, first: bool) -> void:
	print("[trailer] %s %s frame %d (game t %.2f)" % ["BEGIN" if first else "END", name_, Engine.get_process_frames(), float(Time.get_ticks_msec()) / 1000.0])


func _to_fp() -> void:
	_follow = false
	_rb.visible = false
	_p.camera.current = true


func _to_side(at: Vector3, look: Vector3, follow: bool, fov: float = 58.0) -> void:
	_side.fov = fov
	_side.global_position = at
	_side.look_at(look, Vector3.UP)
	_follow = follow
	_rb.visible = true
	_side.current = true


func _park_all() -> void:
	var i: int = 0
	for id: String in ["idle", "stagger", "walker", "free1", "free2"]:
		var z: Zombie = _g.dummy(id)
		if z != null:
			z.hold_still = true
			z.global_position = PARK_AT + Vector3(1.4 * float(i), 0.0, 0.0)
			i += 1


func _place(pos: Vector3, yaw_deg: float, pitch_deg: float = -2.0) -> void:
	_release_all()
	_p.call("_cancel_dive")
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", deg_to_rad(pitch_deg))
	_p.prone = false
	_p.crouching = false
	_p.sliding = false
	_p.sprinting = false
	_p.set("_stamina", 4.0)
	_p.set("_dive_cd", 0.0)
	CloseQuarters.state_of(_p).shove_at = -1000.0
	CloseQuarters.state_of(_p).grab_at = -1000.0


func _weapon(id: StringName) -> void:
	var h: WeaponHolder = _p.weapons
	if h.current() == null or h.current().id != id:
		h.give_weapon(id)
	h.current().refill()
	h.set("_swap_t", 0.0)


# ---------------------------------------------------------------- the beats

func _beat_sway() -> void:
	_place(ROOM_POS, LANE_YAW)
	_weapon(&"thompson")
	await _secs(1.2)   # (the draw settles, off the cut)
	_mark("sway", true)
	_sweeps = [[0.3, 0.8, 55.0], [1.4, 0.7, -100.0], [2.4, 0.25, 85.0], [2.85, 0.25, -35.0]]
	_sweep_prev = Vector2.ZERO
	_sweep_t = 0.0
	await _secs(3.6)
	_sweep_t = -1.0
	_mark("sway", false)


func _beat_ads() -> void:
	_place(LANE_POS, LANE_YAW)
	_weapon(&"m1_garand")
	await _secs(1.2)
	_mark("ads", true)
	var t: float = 0.0
	while t < 3.4:
		_hold(&"move_forward", t > 0.2 and t < 2.9)
		_hold(&"sprint", t > 0.2 and t < 1.6)
		_hold(&"ads", t > 1.6 and t < 3.3)
		await get_tree().physics_frame
		t += 1.0 / float(FPS)
	_release_all()
	_mark("ads", false)


func _beat_garand() -> void:
	_place(Vector3(4.0, 0.05, 36.5), LANE_YAW)
	_weapon(&"m1_garand")
	_p.weapons.current().mag = 3   # the last three rounds: the clip empties on the third
	await _secs(1.0)
	_mark("garand", true)
	var t: float = 0.0
	while t < 4.0:
		_hold(&"ads", t > 0.15 and t < 3.8)
		_hold(&"fire", t > 0.6 and fmod(t - 0.6, 0.55) < 0.07 and t < 2.4)
		await get_tree().physics_frame
		t += 1.0 / float(FPS)
	_release_all()
	_mark("garand", false)
	print("[trailer] garand mag left %d" % _p.weapons.current().mag)


func _beat_shove() -> void:
	var pit: Dictionary = (GLData.load_json("res://data/gravelight/test_gym.json") as Dictionary)["pit"]
	var edge_z: float = float(pit["z1"])
	var mid_x: float = (float(pit["x0"]) + float(pit["x1"])) * 0.5
	var z: Zombie = _g.dummy("free1")
	z.hold_still = true
	z.global_position = Vector3(mid_x, 0.05, edge_z + 0.6)
	z.rotation.y = PI
	_weapon(&"m1911")
	_place(Vector3(mid_x, 0.05, edge_z + 1.9), 0.0, -8.0)
	await _secs(1.2)
	_mark("shove", true)
	await _secs(0.9)   # (the zombie at the edge, the pit behind it)
	await _tap(&"shove")
	await _secs(0.25)
	_to_side(Vector3(mid_x + 2.0, -3.0, edge_z - 5.0), Vector3(mid_x, -0.3, edge_z - 0.5), false, 66.0)   # from inside the pit, looking up at the lip
	var n: int = 0
	var low: float = 99.0
	while n < int(2.6 * float(FPS)):
		low = minf(low, z.global_position.y)
		await get_tree().physics_frame
		n += 1
	_mark("shove", false)
	print("[trailer] shove: zombie y low %.2f, now %.2f, state %s" % [low, z.global_position.y, Zombie.State.keys()[z.state]])
	_to_fp()


func _beat_shield() -> void:
	var z: Zombie = _g.dummy("stagger")
	var idle: Zombie = _g.dummy("idle")
	var at: Vector3 = Vector3(23.0, 0.0, 28.5)
	z.global_position = at
	_weapon(&"m1911")
	_place(at + Vector3(0, 0.05, 1.3), 0.0, -4.0)
	idle.global_position = at + Vector3(0.2, 0, -3.2)
	idle.rotation.y = PI
	await _secs(1.0)
	for i: int in 180:   # the gym keeps it staggered: grab when it is
		if z.state == Zombie.State.STAGGER:
			break
		await get_tree().physics_frame
	_mark("shield", true)
	await _secs(0.4)
	await _tap(&"shove")   # the grab
	await _secs(0.9)       # (held: the zombie at the left of the view)
	for k: int in 2:
		await _tap(&"fire", 3)   # the M1911, one-handed
		await _secs(0.35)
	await _secs(0.2)
	await _tap(&"shove")   # the throw
	await _secs(1.0)
	_mark("shield", false)
	print("[trailer] shield: idle state %s" % Zombie.State.keys()[idle.state])


func _beat_dive() -> void:
	_weapon(&"thompson")
	_place(Vector3(14.0, 0.05, 22.0), -90.0, -3.0)   # facing +x: down the open room
	await _secs(1.0)
	_mark("dive", true)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _secs(0.8)   # (first person: the run-up)
	var at: Vector3 = _p.global_position
	_to_side(Vector3(at.x + 2.5, 1.3, at.z - 4.6), at + Vector3(2.5, 0.6, 0.0), true, 55.0)
	for zz: Node in get_tree().get_nodes_in_group(&"zombies"):
		print("[trailer] zombie %s at %s" % [zz.name, str((zz as Node3D).global_position)])
	await _secs(0.35)
	Input.action_press(&"prone")
	await _ticks(2)
	Input.action_release(&"prone")
	await _secs(0.9)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	await _secs(1.4)
	_release_all()
	_mark("dive", false)
	print("[trailer] dive: drop %.2f, ended at %s, diving %s prone %s" % [_p.last_dive_drop, str(_p.global_position), _p.diving, _p.prone])
	_to_fp()
