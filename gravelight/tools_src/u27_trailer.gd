extends Node
## UPDATE 27 (T-371) trailer takes, the way UPDATE 25's u25_trailer does it: one off-screen, silent run drives the real
## game through scripted beats while the movie writer records (the game's own sound goes into the AVI); each beat prints
## "[trailer] BEGIN <beat> frame N" / "END" (a movie frame = a process frame at --fixed-fps) and tools/u27_trailer.py cuts
## the AVI from those lines, adds the title card, the lower-third captions and the end card.
##   --trailer=takedowns   the Gun Feel Gym's takedown dummies: knife, gun, bare hands, the wall, then a chain of five
##   --trailer=jet         Map 0 on Easy: take-off, a demon pass, a missile lock and kill, the bomb view and a hit,
##                         the rocket shot down in its climb, the auto-land
##   --trailer=totenvogel  Map 0: the airship's arrival, an Irrlicht into an engine pod, the flak gun at night, the spine, the fall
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
	"totenvogel": ["arrival", "engine", "flak", "spine", "fall"],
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
		"totenvogel":
			await _setup_totenvogel()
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


# ================================================================ the jet trailer

const YARD: Vector3 = Vector3(28.9, 0.0, 42.1)
const DEMON_START: Vector3 = Vector3(12, 280, 760)    # (the far side of the bounds disc: 1.5 km of straight flight north)
const NORTH: Vector3 = Vector3(0, 0, -1)


func _setup_jet() -> void:
	Campaign.reset()
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	await get_tree().create_timer(8.0).timeout
	_p = _map.get_node("Player1") as Player
	_p.set_process_unhandled_input(false)
	RoundManager.stop()
	if (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	_hide_hud_layers = true
	_hide_other_layers()
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(12.0)
	await _secs(3.0)
	GameState.phase = GameState.Phase.PLAYING
	print("[trailer] jet ready: %s %s" % [str(_hub != null), str(_af != null)])


func _hide_other_layers() -> void:
	for c: Node in get_tree().root.get_children():
		_hide_layers_in(c)


func _hide_layers_in(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_layers_in(c)


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _ticks(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _ticks(3)
	_af.interact(_p)
	await _ticks(3)
	_f = _p.carry as JetFlight
	if _f == null:
		return false
	_f.demons_enabled = false
	_pilot = JetTestPilot.new(_f, false, true)   # Easy: only points and works the throttle keys
	_pilot.lead_deg = 60.0
	_hide_other_layers()
	return true


## Out of the jet (if in it) and into a fresh one at the turnaround, on the assist level now set.
func _reboard() -> void:
	if _alive():
		_f.bail()
	for i: int in 600:
		await get_tree().physics_frame
		if _p.carry == null:
			break
	await _secs(1.5)
	var ok: bool = await _board()
	print("[trailer] re-boarded: %s (%s)" % [str(ok), str(GLSettings.values.get("jet_assist_level", ""))])


func _ensure_boarded() -> void:
	if not _alive():
		await _board()


func _view(cockpit: bool) -> void:
	if _f.cam != null and _f.cam.cockpit != cockpit:
		_f.cam.toggle()


func _place(pos: Vector3, fwd: Vector3, speed: float, throttle: float = 0.6) -> void:
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = pos
	_f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, speed, _f.fm)
	_f.s.throttle = throttle
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * throttle
	_f.s.eng_n = [n, n]
	_f.aim_dir = fwd.normalized()
	_f.global_transform = Transform3D(_f.s.basis, _f.s.pos)
	_f.health = 100.0
	if _f.has_method(&"repair_all"):
		_f.call(&"repair_all")
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


func _w() -> JetWeapons:
	return JetMods.find(_f, &"JetWeapons") as JetWeapons if _alive() else null


func _clear_demons() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.queue_free()
	if _f != null:
		_f.demons.clear()
	await _ticks(2)


func _beat_takeoff() -> void:
	await _reboard()
	_view(false)
	var strip: Dictionary = _af.runway()
	var head: Vector3 = JetTestPilot.flat(strip["dir"])   # (the take-off heading: west, the long way)
	await _secs(1.0)
	_mark("takeoff", true)
	var t: float = 0.0
	var lifted: float = -1.0
	var lift_frame: int = 0
	var end1: bool = false
	while t < 40.0 and _alive():
		_f.input_override = _pilot.take_off(head)
		await get_tree().physics_frame
		t += _dt
		if not end1 and t > 2.2:
			end1 = true
			_mark("takeoff", false)   # the first seconds of the roll; the lift-off is its own beat
		if lifted < 0.0 and _f.phase == JetFlight.Phase.AIR:
			lifted = t
			lift_frame = Engine.get_process_frames()
			print("[trailer] takeoff: wheels up after %.1f s, %.0f m/s" % [t, _f.s.speed])
		if lifted >= 0.0 and t > lifted + 3.0:
			break
	if lifted >= 0.0:
		print("[trailer] BEGIN liftoff frame %d" % (lift_frame - 2 * FPS))
		print("[trailer] END liftoff frame %d" % Engine.get_process_frames())
	print("[trailer] takeoff total %.1f s, wheels up %.1f s" % [t, lifted])


func _beat_demon() -> void:
	await _ensure_boarded()
	await _clear_demons()
	_f.demons_enabled = false
	_place(DEMON_START, NORTH, 85.0)
	_view(false)   # (the chase view: the jet and the demon in one frame; the cockpit shot hid it behind the sight)
	await _ticks(3)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + NORTH * 220.0 + Vector3(70, 20, 0))
	var c: Dictionary = d.cfg.duplicate(true)
	c["form_m"] = 220.0
	c["form_hold_s"] = 1.5
	c["form_center_keep"] = 1.0      # (off the nose line: dead ahead it hides behind the gunsight's head)
	c["form_center_after_s"] = 999.0
	d.cfg = c
	d.slot_side = 1.0
	d.slot_out = 80.0
	d.slot_up = 25.0
	d.vel = _f.s.velocity()
	_pilot.lead_deg = 25.0   # (a gentler turn: the demon stays in the frame)
	await _secs(1.5)
	_mark("demon", true)
	var t: float = 0.0
	var killed: float = -1.0
	while t < 14.0 and _alive():
		if is_instance_valid(d) and d.is_alive():
			if d.state == Nachtmahr.St.RUN and d._run_off.length() < 20.0:
				d._run_off = Vector3(22.0, 9.0, 0.0)
			var to: Vector3 = d.global_position - _f.s.pos
			var ang: float = _f.s.fwd().angle_to(to)
			_f.input_override = _pilot.toward(to, 0.7, {"fire": to.length() < 260.0 and ang < deg_to_rad(5.0)})
		else:
			if killed < 0.0:
				killed = t
			_f.input_override = _pilot.toward(NORTH, 0.7)
		await get_tree().physics_frame
		t += _dt
		if killed >= 0.0 and t > killed + 1.6:
			break
	_mark("demon", false)
	print("[trailer] demon: killed %s after %.1f s" % [str(killed >= 0.0), killed])


func _beat_missile() -> void:
	await _ensure_boarded()
	await _clear_demons()
	var w: JetWeapons = _w()
	_place(Vector3(0, 240, 260), Vector3(0, 0.05, -1), 85.0, 0.7)
	_view(false)
	await _ticks(2)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + Vector3(-25, 25, -330))
	d.manual = true
	d.vel = Vector3(30, 0, 0)
	_mark("missile", true)
	var t: float = 0.0
	while t < 6.0 and _alive() and not w.lock.locked:
		_f.input_override = _pilot.toward(d.global_position - _f.s.pos, 0.7)
		await get_tree().physics_frame
		d.global_position += d.vel * _dt
		t += _dt
	await _secs(0.4)
	w.fire_missile()   # (what R does on the next tick)
	t = 0.0
	while t < 4.0 and _alive() and is_instance_valid(d) and d.is_alive():
		_f.input_override = _pilot.toward(d.global_position - _f.s.pos, 0.7)
		await get_tree().physics_frame
		d.global_position += d.vel * _dt
		t += _dt
	var burst: float = 0.0
	while burst < 1.4 and _alive():
		_f.input_override = _pilot.toward(JetTestPilot.flat(_f.s.fwd()), 0.7)
		await get_tree().physics_frame
		burst += _dt
	_mark("missile", false)
	print("[trailer] missile: locked %s, target alive %s" % [str(w.lock.locked), str(is_instance_valid(d) and d.is_alive())])
	if is_instance_valid(d):
		d.queue_free()


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


func _beat_bomb() -> void:
	await _ensure_boarded()
	await _clear_demons()
	var w: JetWeapons = _w()
	var spot: Vector3 = YARD
	spot.y = JetHub.terrain_height(get_tree(), spot.x, spot.z)
	var pack: Array[Zombie] = []
	for i: int in 4:
		var z: Zombie = _raise(spot + Vector3(-3.0 + 2.0 * i, 0, 0))
		if z != null:
			pack.append(z)
	await _ticks(20)
	for z2: Zombie in pack:
		z2.set_physics_process(false)
	print("[trailer] bomb: %d dead in the yard at %s" % [pack.size(), str(spot)])
	var lev: JetTestPilot = JetTestPilot.new(_f)   # (the levers pilot, as the weapon shots fly the bomb run)
	lev.lead_deg = 60.0
	_place(spot + Vector3(0, 80, 600), NORTH, 70.0, 0.45)
	_view(false)
	_mark("bomb", true)
	var t: float = 0.0
	var dropped: bool = false
	var view_t: float = -1.0
	var tick: int = 0
	while t < 14.0 and _alive():
		_f.input_override = lev.cruise(NORTH, spot.y + 80.0, 70.0)
		await get_tree().physics_frame
		t += _dt
		tick += 1
		if tick % 60 == 0:
			print("[trailer] bomb run: %.0f m out, %.0f m up, %.0f m/s, hot %s" % [Vector2(_f.s.pos.x - spot.x, _f.s.pos.z - spot.z).length(), _f.agl, _f.s.speed, str(w.sight.hot)])
		if not dropped and view_t < 0.0 and w.sight.hot and t > 2.5:
			view_t = t
			w.sight.toggle_view()   # (what jet_bomb_view does)
		elif not dropped and view_t >= 0.0 and ((w.sight.hot and t > view_t + 0.25) or t > view_t + 3.0):
			dropped = true
			_f.drop_bomb()   # (what the bomb key does)
			t = 0.0
		if dropped and (not w.sight.sticks.is_empty() or t > 9.0):
			break
	await _secs(0.8)
	w.sight.close_view()
	await _secs(1.8)
	_mark("bomb", false)
	print("[trailer] bomb: dropped %s, %s" % [str(dropped), w.sight.result_text])


func _beat_rocket() -> void:
	# the cannon's lead needs the stick worked by the instructor and the lever pilot (as the rocket smoke does): the
	# jet is re-boarded on Assisted for this beat (the Easy pointing does not hold the lead through the dive)
	await _ensure_boarded()
	JetAssist.apply(_f, &"assisted")   # (what the cockpit key does mid-flight)
	await _clear_demons()
	var rl: RocketLaunch = _map.find_child("RocketLaunch", true, false) as RocketLaunch
	if rl == null:
		print("[trailer] no rocket site")
		return
	rl.cfg = rl.cfg.duplicate(true)
	rl.cfg.merge({"delay": 20.0, "count_at": 900.0, "ignite_at": 910.0, "main_at": 912.0, "liftoff_at": 913.0, "gone_after": 34.0}, true)
	var site: Vector3 = rl.global_position
	var lev: JetTestPilot = JetTestPilot.new(_f)   # (the levers pilot, as the rocket smoke flies it: it works the airbrake)
	lev.lead_deg = 22.0
	var from: Vector3 = site + Vector3(-1000.0, 0, 0)   # (west of the site, heading east)
	from.y = site.y + 170.0
	var east: Vector3 = Vector3(1, 0, 0)
	_place(from, east, 85.0, 0.8)
	_view(false)
	rl.begin_launch(false)
	await _ticks(2)
	var go_in: float = 5.5
	var lift_set: float = rl.t + go_in
	rl.cfg["count_at"] = lift_set - 3.0
	rl.cfg["ignite_at"] = lift_set - 1.0
	rl.cfg["main_at"] = lift_set - 0.5
	rl.cfg["liftoff_at"] = lift_set
	_mark("rocket", true)
	var t: float = 0.0
	var firing: bool = false
	var missile_sent: bool = false
	var rw: JetWeapons = _w()
	var after: float = -1.0
	while t < 40.0 and _alive():
		var to_site: Vector3 = site - _f.s.pos
		var inp: Dictionary
		if rl._lift_t >= 0.0 and rl.target_mode() == &"air":
			var aim_at: Vector3 = rl.rocket_center() + rl.rocket_velocity() * clampf((rl.rocket_center() - _f.s.pos).length() / 620.0, 0.05, 1.0)
			var to_t: Vector3 = aim_at - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var rd: float = to_t.length()
			var cone: float = maxf(deg_to_rad(1.6), atan(4.0 / maxf(1.0, rd)))
			if not missile_sent and rw != null and rw.lock.locked:
				missile_sent = true
				rw.fire_missile()   # (what R does): "cannon, or R for a missile" is the site's own hint
				print("[trailer] rocket: missile away at %.0f m" % rd)
			firing = _f.s.fwd().angle_to(to_t) < cone * (2.0 if firing else 1.0) and rd < 480.0
			inp = lev.toward(to_t, 0.25 if rd < 600.0 else 0.8, {"fire": firing, "airbrake_set": _f.s.speed > 52.0})
		else:
			inp = lev.toward(to_site + Vector3(0, 150.0, 0), 0.8, {"airbrake_set": _f.s.speed > 90.0})   # (above the site: the rocket climbs into the sight)
		_f.input_override = inp
		_f.health = maxf(_f.health, 60.0)
		await get_tree().physics_frame
		t += _dt
		if int(t * 60.0) % 120 == 0:
			print("[trailer] rocket: t %.0f, table %.1f of lift %.1f, phase %s, lift timer %.1f, %.0f m from the site, %.0f m up, mode %s" % [t, rl.t, lift_set, str(rl.phase), rl._lift_t, Vector2(to_site.x, to_site.z).length(), _f.agl, str(rl.target_mode())])
		if rl.intercepts > 0 and after < 0.0:
			after = t
		if after >= 0.0 and t > after + 2.2:
			break
	_mark("rocket", false)
	JetAssist.apply(_f, &"easy")
	print("[trailer] rocket: intercepts %d, shot_down %s, %.1f s" % [rl.intercepts, str(rl.shot_down), t])


func _beat_land() -> void:
	await _ensure_boarded()
	JetAssist.apply(_f, &"easy")
	await _clear_demons()
	var strip: Dictionary = _af.runway()
	var ends: Array = JetAutoland.ends(strip)
	var e: Dictionary = ends[0]
	var d: Vector3 = e["dir"]
	var right: Vector3 = d.cross(Vector3.UP)
	var pos: Vector3 = (e["thr"] as Vector3) - d * 520.0 + right * 12.0
	pos.y = (strip["center"] as Vector3).y + 45.0
	_place(pos, d, 62.0, 0.5)
	_view(false)
	_mark("land", true)
	_f.input_override = {"autoland_key": true}
	await _ticks(2)
	_f.input_override = {}   # (hands off: the auto-land flies it)
	var t: float = 0.0
	var down: float = -1.0
	while t < 60.0 and _alive():
		await get_tree().physics_frame
		t += _dt
		if down < 0.0 and _f.phase == JetFlight.Phase.ROLLOUT:
			down = t
			print("[trailer] land: touchdown after %.1f s" % t)
		if down >= 0.0 and t > down + 3.0:
			break
	_mark("land", false)
	print("[trailer] land: touchdown %.1f s, alive %s" % [down, str(_alive())])


# ================================================================ the Totenvogel trailer

const FIELD: Vector3 = Vector3(-200.0, 0.0, 40.0)
const TR = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
var _enc: TotenvogelEncounter
var _wcam: Camera3D = null
var _track: Node3D = null       # the witness camera looks at this every tick
var _hud_boss: bool = true


func _tship() -> TotenvogelShip:
	if _enc == null or _enc.ship == null or not is_instance_valid(_enc.ship):
		return null
	return _enc.ship


func _hour(h: float) -> void:
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(h)


func _jet_hud(on: bool) -> void:
	if _f != null and is_instance_valid(_f) and _f.hud != null:
		_f.hud.visible = on


func _ground(x: float, z: float) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 500.0, z), Vector3(x, -60.0, z), JetFlight.MASK_GROUND)
	var sh: TotenvogelShip = _tship()
	if sh != null:
		q.exclude = [sh.hull.get_rid()]
	var hit: Dictionary = _map.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return JetHub.terrain_height(get_tree(), x, z)
	return float((hit["position"] as Vector3).y)


func _field_eye(height: float = 2.0) -> Vector3:
	return Vector3(FIELD.x, _ground(FIELD.x, FIELD.z) + height, FIELD.z)


func _wit(at: Vector3, fov: float = 55.0, keep_jet: bool = false) -> void:
	if not keep_jet and _alive() and _f.phase == JetFlight.Phase.AIR:
		_f.bail()   # (nobody flies the jet while the witness camera is on: it would crash into the shot)
		await _ticks(5)
		if _p.carry is Parachute:
			(_p.carry as Parachute)._land()
			await _ticks(2)
	if _wcam == null or not is_instance_valid(_wcam):
		_wcam = Camera3D.new()
		_wcam.far = 8000.0
		_wcam.add_to_group(&"flight_camera")
		_map.add_child(_wcam)
	_wcam.fov = fov
	_wcam.global_position = at
	_wcam.make_current()
	_jet_hud(false)


func _wit_end() -> void:
	_track = null
	if _wcam != null and is_instance_valid(_wcam):
		_wcam.queue_free()
	_wcam = null
	if _f != null and is_instance_valid(_f) and _f.cam != null:
		_f.cam.make_current()
	elif _p != null:
		_p.camera.make_current()
	_jet_hud(true)


func _process_track() -> void:
	if _wcam != null and is_instance_valid(_wcam):
		_wcam.make_current()
	if _track != null and is_instance_valid(_track) and _wcam != null and is_instance_valid(_wcam):
		_wcam.look_at(_track.global_position, Vector3.UP)


## The free camera's place for a rig (the capture tool's own: "witness" beside the ship, "above" the spine from above and behind).
func _rig(sh: TotenvogelShip, mode: String, side: float) -> void:
	var at: Vector3 = sh.global_position
	if mode == "witness":
		at += sh.global_basis.x * 260.0 * side + Vector3.UP * 40.0 - sh.global_basis.z * 40.0
	else:
		at += Vector3.UP * 70.0 + sh.global_basis.z * 90.0
	_wcam.global_position = at
	_wcam.look_at(sh.global_position, Vector3.UP)
	_wcam.make_current()


func _setup_totenvogel() -> void:
	Campaign.reset()
	GameState.bot_count = 2   # (the two bots man the flak gun and the searchlights)
	seed(369)
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	await get_tree().create_timer(8.5).timeout
	_p = _map.get_node("Player1") as Player
	_p.set_process_unhandled_input(false)
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_enc = TotenvogelEncounter.find(get_tree())
	if _af == null or _hub == null or _enc == null:
		print("[trailer] no jet or airship encounter on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	_hour(15.5)
	GameState.set_flag(&"ho229_flown", true)
	(_map as MapRoot).director.kill_all(true)
	var t0: float = 0.0
	while RoundManager.state != RoundManager.State.ROUND and t0 < 30.0:
		await get_tree().physics_frame
		t0 += _dt
	RoundManager.to_spawn = 0
	RoundManager.set_hold(&"u27_trailer", true)
	(_map as MapRoot).director.kill_all(true)
	(_map as MapRoot).director.set_physics_process(false)
	_hide_hud_layers = true
	for c: Node in get_tree().root.get_children():
		_hide_layers_keep_boss(c)
	GameState.phase = GameState.Phase.PLAYING
	print("[trailer] totenvogel ready")


func _hide_layers_keep_boss(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud) and not (c is BossHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_layers_keep_boss(c)


func _beat_arrival() -> void:
	await _wit(_field_eye(), 50.0)
	_p.global_position = _field_eye(0.2) + Vector3(3, 0, 3)
	_enc.start_now()
	_mark("arrival", true)
	var t: float = 0.0
	while t < 11.0:
		_track = _tship()
		_process_track()
		if _track != null and _wcam != null:
			_wcam.fov = clampf(rad_to_deg(2.0 * atan(110.0 / maxf(1.0, _field_eye().distance_to(_track.global_position)))), 22.0, 55.0)
		await get_tree().physics_frame
		t += _dt
	_mark("arrival", false)
	var sh: TotenvogelShip = _tship()
	print("[trailer] arrival: ship %s, %.0f m off" % [str(sh != null), _field_eye().distance_to(sh.global_position) if sh != null else -1.0])
	_wit_end()


func _jet_ready() -> void:
	if not _alive():
		var ok: bool = await _board()
		print("[trailer] boarded %s" % str(ok))
	_jet_hud(true)


func _jet_run_at(part: TotenvogelPart, from_m: float, above: float, seconds: float, fire_m: float, cockpit: bool, mark_name: String = "", mark_m: float = 99999.0, rig: String = "") -> void:
	var marked: bool = false
	var sh: TotenvogelShip = _tship()
	var tp: Vector3 = part.global_position
	var out: Vector3 = tp - sh.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 1.0 else sh.global_basis.x
	_place(tp + out * from_m + Vector3.UP * above, -out, 72.0, 0.45)
	_view(cockpit)
	var w: JetWeapons = _w()
	if w != null:
		w.missiles = maxi(w.missiles, 4)
		w._selected = part
	var side: float = signf((part.global_position - sh.global_position).dot(sh.global_basis.x))
	if side == 0.0:
		side = 1.0
	if rig != "":
		await _wit(sh.global_position, 55.0, true)
		_rig(sh, rig, side)
	var t: float = 0.0
	var fired: bool = false
	var after: float = -1.0
	while t < seconds and _alive():
		var to_t: Vector3 = TR.lead_point(_f.s.pos, part.global_position, sh.vel, 620.0) - _f.s.pos
		_f.input_override = _pilot.toward(to_t.normalized(), 0.45, {})
		_f.health = maxf(_f.health, 80.0)
		await get_tree().physics_frame
		t += _dt
		if rig != "":
			_rig(sh, rig, side)
		if mark_name != "" and not marked and to_t.length() < mark_m:
			marked = true
			_mark(mark_name, true)
		if not fired and w != null and to_t.length() < fire_m:
			w._selected = part
			if w.lock.locked or t > seconds * 0.6:
				fired = w.fire_missile()
				print("[trailer] missile %s at %.0f m (locked %s)" % [str(fired), to_t.length(), str(w.lock.locked)])
		if (part.dead or fired) and after < 0.0:
			after = t
		if after >= 0.0 and t > after + 2.6:
			break
	if mark_name != "":
		_mark(mark_name, false)
	if rig != "":
		_wit_end()
	print("[trailer] %s %s: fired %s, dead %s, %.1f s" % [String(part.kind), part.name, str(fired), str(part.dead), t])


func _beat_engine() -> void:
	await _jet_ready()
	var sh: TotenvogelShip = _tship()
	_enc.jump_to_phase(2)
	for i: int in 2:
		sh._kill(sh.part_of(&"engine", i), 1)
	await _secs(2.0)
	await _jet_run_at(sh.part_of(&"engine", 2), 900.0, 25.0, 15.0, 450.0, false, "engine", 700.0, "witness")


func _beat_flak() -> void:
	_hour(23.0)
	_enc.jump_to_phase(3)
	await _secs(3.0)
	await _wit(_field_eye(), 55.0)
	var sts: Array = get_tree().get_nodes_in_group(&"totenvogel_stations")
	var gun: TotenvogelStation = null
	for st: Node in sts:
		if String(st.name).to_lower().contains("flak") or gun == null:
			gun = st as TotenvogelStation
	await _secs(2.0)
	if gun != null:
		var at: Vector3 = gun.global_position
		_wcam.global_position = at + gun.global_basis * Vector3(6.0, 3.0, 9.0)
		_wcam.look_at(at + Vector3.UP * 1.5, Vector3.UP)
	_mark("flak", true)
	var t: float = 0.0
	while t < 5.0:
		if gun != null and _tship() != null:
			var tgt: Vector3 = gun.global_position + (_tship().global_position - gun.global_position).normalized() * 40.0 + Vector3.UP * 12.0
			_wcam.look_at(tgt, Vector3.UP)
		_wcam.make_current()
		await get_tree().physics_frame
		t += _dt
	_mark("flak", false)
	print("[trailer] flak: station %s operator %d shots %d" % [str(gun.name) if gun else "-", gun.operator_id if gun else -1, gun.shots if gun else -1])
	_wit_end()


func _beat_spine() -> void:
	await _jet_ready()
	var sh: TotenvogelShip = _tship()
	var cell: TotenvogelPart = null
	for i: int in 5:
		var c: TotenvogelPart = sh.part_of(&"gas_cell", i)
		if c != null and not c.dead:
			cell = c
			break
	if cell == null:
		print("[trailer] no gas cell")
		return
	await _jet_run_at(cell, 560.0, 150.0, 12.0, 400.0, false, "spine", 99999.0, "above")


func _beat_fall() -> void:
	var sh: TotenvogelShip = _tship()
	_enc.jump_to_phase(4)
	await _secs(2.0)
	await _wit(sh.global_position, 55.0)
	for c: Node in get_tree().root.get_children():
		_hide_layers_keep_boss(c)
	var hud: Node = get_tree().get_first_node_in_group(&"hud")   # (the game's own HUD back on: the kill banner and the reward show there; not the pause screens)
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = true
	_jet_hud(false)
	_mark("fall", true)
	var t: float = 0.0
	var killed: float = -1.0
	while t < 22.0:
		var stern: Vector3 = sh.global_basis.z
		_wcam.global_position = sh.global_position + sh.global_basis.x * 90.0 + Vector3.UP * 12.0 + stern * 60.0
		_wcam.look_at(sh.global_position + stern * 40.0, Vector3.UP)
		_wcam.make_current()
		await get_tree().physics_frame
		t += _dt
		if killed < 0.0 and t > 3.0:
			killed = t
			JetTargets.hit(sh.part_of(&"gondola", 0), 99999.0, _p.player_id, &"missile")
		if killed >= 0.0 and t > killed + 6.0:
			break
	_mark("fall", false)
	print("[trailer] fall: gondola finished %s, outcome %s" % [str(killed >= 0.0), str(_enc.outcome)])
	_wit_end()


func _show_layers(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = true
		elif not (c is CanvasLayer):
			_show_layers(c)
