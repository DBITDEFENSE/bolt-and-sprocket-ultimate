extends Node
## UPDATE 27b (T-376): the fall captured on real Map 0 (demon_shots' pattern): the repaired Ho 229 is boarded, put at
## 600 m and the bail key held; the fall then runs under this script (FallDemons.manual: it only moves when stepped,
## so the hour can change between shots), on Assisted. The player's own view, the fall's HUD up. Night, then day:
##   hang_{night,day}    the hang view in the quiet: the canopy's lines, the ground far below
##   tell_{night,day}    a demon in its tell (wings flared, the glow) 25 m out, looked at
##   flash_{night,day}   a dive inside 8 m, the frame the pistol fires (the muzzle flash lights it)
##   torn_{night,day}    looking up at a torn canopy (two gores open, the rags)
##   latch_{night,day}   one latched on, at the face (the red vignette, HAMMER [key])
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/fall_shots.tscn -- --out=<dir> [--night]

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0

var _out: String = "user://fall_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _c: Parachute
var _fd: FallDemons
var _dc: DayCycle
var _fired: bool = false
var _tags: Array = ["night", "day"]   # --night: the night frames only


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--night":
			_tags = ["night"]
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileSave.path = "user://_qa_fall_shots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["jet_assist_level"] = "assisted"
	GLSettings.values["fall_cues"] = true
	_run.call_deferred()


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shoot(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("[fall_shots] (headless dry run) %s (agl %.0f m, canopy %.0f %%, hp %.0f, latched %s)" % [nm, _c.agl(), _c.canopy * 100.0, _p.hp, str(_fd.latched != null)])
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	img.save_jpg(_out.path_join(nm + ".jpg"), 0.9)
	print("[fall_shots] shot %s (agl %.0f m, canopy %.0f %%, hp %.0f)" % [nm, _c.agl(), _c.canopy * 100.0, _p.hp])


## Steps the fall `secs` (one step a physics frame), `each` called before every step.
func _step(secs: float, each: Callable = Callable()) -> void:
	for i: int in int(secs * 60.0):
		await get_tree().physics_frame
		if not is_instance_valid(_fd):
			return
		if each.is_valid():
			each.call()
		_fd.advance(TICK)


func _hour(h: float) -> void:
	if _dc != null:
		_dc.hold_hour(h)
	await get_tree().create_timer(2.0).timeout


func _run() -> void:
	print("[fall_shots] loading Map 0")
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	_hub.set_turnaround(_af, 0.0)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		print("[fall_shots] could not board")
		get_tree().quit(1)
		return
	_dc = DayCycle.of(_map)
	print("[fall_shots] boarded")
	await _hour(0.0)
	var start: Vector3 = Vector3(60.0, 0.0, 300.0)
	var gy: float = _f.ground_at(start + Vector3.UP * 1000.0)
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = Vector3(start.x, gy + 600.0, start.z)
	_f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	FlightModel.trim_level(_f.s, 70.0, _f.fm)
	_f.demons_enabled = false
	_f.input_override = {"throttle_set": 0.6, "aim": Vector3(0, 0, -1), "bail": true}
	await _frames(45)
	_c = _p.carry as Parachute
	if _c == null or not (_c.fall is FallDemons):
		print("[fall_shots] no fall")
		get_tree().quit(1)
		return
	_fd = _c.fall as FallDemons
	_fd.manual = true
	print("[fall_shots] under the canopy at %.0f m" % _c.agl())
	_p.bot_driven = true     # (the canopy turns the view and works the gun for a script on a bot-driven body)
	GLBus.weapon_fired.connect(func(_a: Variant, _b: Variant, _c2: Variant, _d: Variant, _e: Variant) -> void: _fired = true)
	_c.aim_override = Vector3(0.2, 0.3, -1).normalized()   # (out and a little up: the lines, the canopy's edge)
	# the quiet
	await _step(3.5)
	_fd._gap_t = 999.0        # (the shots stage the dives themselves)
	await _shoot("hang_night")
	if _tags.has("day"):
		await _hour(12.0)
		await _shoot("hang_day")
	for tag: String in _tags:
		await _hour(0.0 if tag == "night" else 12.0)
		await _stage_tell(tag)
		await _stage_flash(tag)
	# the tears and the latch, night then day
	_c.tear(0.25, 3)
	_c.tear(0.25, 7)
	for tag: String in _tags:
		await _hour(0.0 if tag == "night" else 12.0)
		_c.aim_override = Vector3(0.15, 1.0, -0.2).normalized()
		await _step(1.2)
		await _shoot("torn_" + tag)
		await _stage_latch(tag)
	print("[fall_shots] done")
	get_tree().quit()


func _demon() -> Nachtmahr:
	for v: Variant in _fd.demons:
		if is_instance_valid(v) and (v as Nachtmahr).is_alive():
			return v
	return _fd.spawn(40.0)


func _stage_tell(tag: String) -> void:
	var d: Nachtmahr = _demon()
	var m: FallDemons.Dm = _fd._dm[d]
	var fwd: Vector3 = Vector3(-0.5, 0.15, -1).normalized()
	d.set_sim(_fd.eye_pos() + fwd * 25.0, Vector3.ZERO)
	d.global_position = d.sim_pos()
	m.outcome = FallDemons.Out.CLAWS
	_fd._tell(d, m)
	_c.aim_override = fwd + Vector3(0.12, -0.04, 0)
	await _step(0.55)
	await _shoot("tell_" + tag)


func _stage_flash(tag: String) -> void:
	var d: Nachtmahr = _demon()
	var m: FallDemons.Dm = _fd._dm[d]
	if m.mode != FallDemons.Dv.DIVE:
		_fd._go(d, m, FallDemons.Dv.DIVE)
	d.hp = 99999.0      # (the shots must not break it before the frame)
	m.hp_prev = d.hp
	_fired = false
	var got: bool = false
	for i: int in 240:
		await get_tree().physics_frame
		var to: Vector3 = d.global_position - _fd.eye_pos()
		_c.aim_override = to.normalized()
		_c.fire_override = to.length() < 8.0
		_fd.advance(TICK)
		if _fired and to.length() < 8.0:
			got = true
			break
	await _shoot("flash_" + tag)
	if not got:
		print("[fall_shots] (no shot fired in reach for flash_%s)" % tag)
	_c.fire_override = false
	# send it away
	m.outcome = FallDemons.Out.CLAWS
	await _step(2.0)


func _stage_latch(tag: String) -> void:
	var d: Nachtmahr = _demon()
	var m: FallDemons.Dm = _fd._dm[d]
	d.set_sim(_fd.eye_pos() + Vector3(4, 0, -4), Vector3.ZERO)
	d.global_position = d.sim_pos()
	m.outcome = FallDemons.Out.LATCH
	_fd._go(d, m, FallDemons.Dv.DIVE)
	_c.aim_override = Vector3(0.4, -0.05, -1).normalized()
	for i: int in 180:
		await get_tree().physics_frame
		_fd.advance(TICK)
		if _fd.latched != null:
			break
	await _step(0.5)
	await _shoot("latch_" + tag)
	# knife it off
	for i: int in 12:
		_c.melee_override = i % 2 == 0
		await _step(0.1)
	_c.melee_override = false
	await _step(1.0)
