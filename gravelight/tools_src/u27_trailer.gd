extends Node
## UPDATE 27 (T-371) trailer takes, the way UPDATE 25's u25_trailer does it: one off-screen, silent run drives the real
## game through scripted beats while the movie writer records (the game's own sound goes into the AVI); each beat prints
## "[trailer] BEGIN <beat> frame N" / "END" (a movie frame = a process frame at --fixed-fps) and tools/u27_trailer.py cuts
## the AVI from those lines, adds the title card, the lower-third captions and the end card.
##   --trailer=takedowns   the Gun Feel Gym's takedown dummies: knife, gun, bare hands, the wall, then a chain of five
##   --trailer=jet         Map 0 on Easy: take-off, a demon pass, a missile lock and kill, the bomb view and a hit,
##                         the rocket shot down in its climb, the auto-land
##   --trailer=airship     (not wired yet: a third beat list goes in BEATS and a _beat_<name> function)
##   --beats=a,b           only these beats of the trailer (default: all, in the list's order)
## godot_w --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --write-movie <abs>/x.avi --fixed-fps 60
##         --path . res://gravelight/tools_src/u27_trailer.tscn -- --offscreen --feel=heavy --trailer=takedowns
## Prints "[trailer] DONE" at the end.

const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const FPS: int = 60
## The beat lists (a third trailer adds a row here and its _beat_<name> functions).
const BEATS: Dictionary = {
	"takedowns": ["knife", "gun", "hands", "wall", "chain"],
	"jet": ["takeoff", "demon", "missile", "bomb", "rocket", "land"],
	"airship": [],
}
const PARK_AT: Vector3 = Vector3(3.0, 0.05, 2.5)
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire",
	&"ads", &"crouch", &"jump", &"prone", &"shove", &"takedown"]

var _trailer: String = "takedowns"
var _beats: Array[String] = []
var _map: Node3D
var _p: Player
var _held: Dictionary = {}
var _god_label: Label = null
var _hide_hud_layers: bool = false   # the jet beats: only the jet's own HUD stays (the map's other layers sit under it)
# gym
var _td: GymDummies
var _g: GymDummies
# jet
var _hub: JetHub
var _af: Ho229Airframe
var _f: JetFlight
var _pilot: JetTestPilot
var _dt: float = 1.0 / 60.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beats="):
			for b: String in a.trim_prefix("--beats=").split(","):
				_beats.append(b)
		elif a.begins_with("--trailer="):
			_trailer = a.trim_prefix("--trailer=")
	if _beats.is_empty():
		_beats.assign(BEATS.get(_trailer, []) as Array)
	ProfileSave.path = "user://_qa_profile_trailer27.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	GLSettings.values["bots"] = 0
	GLSettings.values["subtitles"] = false
	GLSettings.values["fov"] = 80.0
	GLSettings.values["takedowns"] = "on"
	GLSettings.values["jet_assist_level"] = "easy"
	GLSettings.apply_input_defaults(GLData.table("input_defaults"))   # (the data's keys; never the owner's own binds)
	GameState.bot_count = 0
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
		_hide_labels(get_tree().root)


func _physics_process(delta: float) -> void:
	_dt = delta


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


func _mark(name_: String, first: bool) -> void:
	print("[trailer] %s %s frame %d" % ["BEGIN" if first else "END", name_, Engine.get_process_frames()])


func _mute_music() -> void:
	for bi: int in AudioServer.bus_count:
		var bn: String = AudioServer.get_bus_name(bi).to_lower()
		if bn.contains("music") or bn.begins_with("vo"):
			AudioServer.set_bus_mute(bi, true)   # (the game's sound: guns, steps, hits, engines; not the operator's line or the music bed)


func _run() -> void:
	match _trailer:
		"takedowns":
			await _setup_gym()
		"jet":
			await _setup_jet()
		_:
			print("[trailer] no such trailer: %s" % _trailer)
			get_tree().quit(1)
			return
	_mute_music()
	for b: String in _beats:
		_release_all()
		var fn: StringName = StringName("_beat_" + b)
		if not has_method(fn):
			print("[trailer] no beat %s" % b)
			continue
		await call(fn)
	_release_all()
	print("[trailer] DONE")
	get_tree().quit(0)


# ================================================================ the takedown trailer

func _setup_gym() -> void:
	_map = (load(GYM) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	for i: int in 900:
		await get_tree().physics_frame
		_td = null
		_g = null
		for n: Node in get_tree().get_nodes_in_group(GymDummies.GROUP):
			var h: GymDummies = n as GymDummies
			if h.dummy("td_open") != null:
				_td = h
			elif h.dummy("idle") != null:
				_g = h
		if _td != null and not _td.is_pending() and _td.dummy("td_row5") != null and _td.dummy("td_wall") != null and _td.dummy("td_back") != null \
				and _td.dummy("td_crippled") != null:
			break
	_p = (_map as MapRoot).player
	_p.set_process_unhandled_input(false)
	GameState.phase = GameState.Phase.PLAYING
	if _g != null:
		var i2: int = 0
		for id: String in ["idle", "stagger", "walker", "free1", "free2"]:
			var z: Zombie = _g.dummy(id)
			if z != null:
				z.hold_still = true
				z.global_position = PARK_AT + Vector3(1.4 * float(i2), 0.0, 0.0)
				i2 += 1
	await _ticks(90)
	print("[trailer] gym ready: td %s g %s" % [str(_td != null), str(_g != null)])


func _td_place(pos: Vector3, yaw_deg: float, weapon: StringName, camera: String = "first_person") -> void:
	GLSettings.values["takedown_camera"] = camera
	_release_all()
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", deg_to_rad(-10.0))
	_p.prone = false
	_p.crouching = false
	_p.sliding = false
	_p.sprinting = false
	Takedowns.reset(_p)
	var h: WeaponHolder = _p.weapons
	h.give_weapon(weapon)
	var have: WeaponInstance = h.find_weapon(weapon)
	if have != null and h.current() != have:
		h.call("_select", h.slots.find(have))
	h.current().refill()
	h.set("_swap_t", 0.0)


## The view on the body's chest, as a player aiming at it would hold it.
func _aim(z: Zombie, low: bool = false) -> void:
	var eye: Vector3 = _p.camera.global_position
	var chest: Vector3 = z.global_position + Vector3.UP * (0.35 if low else 1.2)
	var flat: float = Vector2(chest.x - eye.x, chest.z - eye.z).length()
	_p.set_look_pitch(atan2(chest.y - eye.y, maxf(0.01, flat)))


## One takedown through the real key (the held direction picks the style as it does for a player). Returns the move.
func _td_one(id: String, dir: Array, low: bool = false) -> StringName:
	var z: Zombie = _td.dummy(id)
	_aim(z, low)
	await _ticks(45)   # (the body and the key prompt in view before the press)
	for a: Variant in dir:
		_hold(StringName(str(a)), true)
	await _ticks(6)
	await _tap(&"takedown", 3)
	var mv: StringName = Takedowns.state_of(_p).move_id if Takedowns.state_of(_p).active else &""
	print("[trailer] %s: move %s (state %s)" % [id, str(mv), Zombie.State.keys()[z.state]])
	return mv


func _beat_knife() -> void:
	_td_place(Vector3(15.0, 0.05, 23.2), 0.0, &"m1911")
	await _secs(1.2)
	_mark("knife", true)
	await _td_one("td_crippled", [], true)
	await _secs(1.4)
	_release_all()
	_mark("knife", false)


func _beat_gun() -> void:
	_td_place(Vector3(12.0, 0.05, 20.8), 180.0, &"m1911")   # (in front of the dummy: it faces -z)
	await _secs(1.2)
	_mark("gun", true)
	await _td_one("td_open", [])
	await _secs(1.4)
	_mark("gun", false)


func _beat_hands() -> void:
	_td_place(Vector3(18.0, 0.05, 23.2), 0.0, &"m1911")
	await _secs(1.2)
	_mark("hands", true)
	await _td_one("td_back", ["move_right"])
	_hold(&"move_right", false)
	await _secs(1.4)
	_mark("hands", false)


func _beat_wall() -> void:
	_td_place(Vector3(4.8, 0.05, 14.0), 90.0, &"m1911", "cinematic")
	await _secs(1.2)
	_mark("wall", true)
	await _td_one("td_wall", ["move_right"])
	_hold(&"move_right", false)
	await _secs(2.0)
	_mark("wall", false)


func _beat_chain() -> void:
	_td_place(Vector3(14.0, 0.05, 18.3), 0.0, &"m1911")
	await _secs(1.2)
	_mark("chain", true)
	var st: Takedowns.State = Takedowns.state_of(_p)
	var links: int = 0
	var t: float = 0.0
	var gap: float = 0.0
	while t < 9.0:
		var z: Zombie = Takedowns.target_for(_p)
		if z != null and not st.active and st.cooldown_left <= 0.0 and gap <= 0.0:
			_aim(z)
			await _tap(&"takedown", 3)
			gap = 0.25
		gap -= _dt
		await get_tree().physics_frame
		t += _dt
		if st.chain > links:
			links = st.chain
			print("[trailer] chain link %d: %s" % [links, str(st.recent.back()) if not st.recent.is_empty() else ""])
		if links >= 5 and not st.active and t > 1.0:
			break
	await _secs(1.2)
	_mark("chain", false)
	print("[trailer] chain: %d links, recent %s" % [links, str(st.recent)])


# ================================================================ the jet trailer (below)

func _setup_jet() -> void:
	pass
