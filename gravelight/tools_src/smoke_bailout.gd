extends Node
## UPDATE 27b (T-376): the fall on real Map 0. The repaired Ho 229 is boarded, placed at 400 m over the ground with a
## demon wave hunting it, and the bail key is held (JetFlight.input_override "bail"): the pilot goes out under the
## canopy, the jet's demons go with the fall (FallDemons), the canopy opens, the quiet passes, the dives come, and the
## pilot lands on legal ground. Twice:
##   1  defended, on Easy: FallDefender through the canopy's doors (aim_override / fire_override / melee_override),
##      the start loadout's pistol. Lands with at least half its health; dives were beaten off.
##   2  undefended, on Assisted, as the player's own body (the fall's HUD is up): lands hurt, or downed at the spot.
## The fall runs `--speed` (3) steps a physics frame (FallDemons.manual) to keep the smoke short.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_bailout.tscn
## One RESULT line.

const H: float = 400.0

var speed: int = 3
var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _notes: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_bailout_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--speed="):
			speed = maxi(1, int(a.trim_prefix("--speed=")))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[fall] %-84s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _run() -> void:
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = false
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_check(_hub != null and _af != null, "Map 0 has its JetHub and the Ho 229")
	if _hub == null or _af == null:
		_finish()
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	await _fall("easy", true)
	await _fall("assisted", false)
	_finish()


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	return _f != null


func _fall(level: String, defended: bool) -> void:
	var tag: String = "%s, %s" % [level, "defended" if defended else "undefended"]
	GLSettings.values["jet_assist_level"] = level
	_p.hp = _p.max_hp
	_p.weapons.reset_loadout()
	if not await _board():
		_check(false, "%s: boarding" % tag)
		return
	# 400 m over the ground, level, a wave of Nachtmahre round it
	var start: Vector3 = Vector3(60.0, 0.0, 40.0)
	var gy: float = _f.ground_at(start + Vector3.UP * 1000.0)
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = Vector3(start.x, gy + H, start.z)
	_f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	FlightModel.trim_level(_f.s, 70.0, _f.fm)
	_f.aim_dir = Vector3(0, 0, -1)
	_f.demons_enabled = true
	_f.input_override = {"throttle_set": 0.6, "aim": Vector3(0, 0, -1)}
	await _frames(2)
	_f.spawn_wave()
	await _frames(60)
	var hunting: int = _f.demons.size()
	_check(hunting >= 1, "%s: a wave hunts the jet (%d)" % [tag, hunting])
	if defended:
		_p.bot_driven = true   # (the canopy works the gun for a script on a bot-driven body)
	_f.input_override = {"throttle_set": 0.6, "aim": Vector3(0, 0, -1), "bail": true}
	var jet: JetFlight = _f
	await _frames(45)
	_check(jet.bailed and _p.carry is Parachute, "%s: holding the bail key puts the pilot out under the canopy" % tag)
	var c: Parachute = _p.carry as Parachute
	if c == null:
		_p.bot_driven = false
		return
	var fd: FallDemons = c.fall as FallDemons
	_check(fd != null, "%s: the fall has its director" % tag)
	if fd == null:
		return
	_check(fd.demons.size() >= mini(hunting, int(fd._lv("cap", 3))) and jet.demons.is_empty(), "%s: the jet's hunters go with the fall (%d)" % [tag, fd.demons.size()])
	_check(defended or fd.hud != null, "%s: the fall's HUD is up for the player's own body" % tag)
	fd.manual = true
	var dfd: FallDefender = FallDefender.new(3) if defended else null
	var out: Array = [{}]
	fd.finished.connect(func(s: Dictionary) -> void: out[0] = s.duplicate())
	var opened: bool = false
	var hunted: bool = false
	var frames: int = 0
	var went_in: float = -1.0
	while (out[0] as Dictionary).is_empty() and frames < 60 * 150:
		await get_tree().physics_frame
		if not is_instance_valid(fd):
			break
		for k: int in speed:
			if not is_instance_valid(fd) or not (out[0] as Dictionary).is_empty():
				break
			if dfd != null:
				dfd.tick(fd, 1.0 / 60.0)
			fd.advance(1.0 / 60.0)
			opened = opened or c.is_open()
			if went_in < 0.0 and (not is_instance_valid(jet) or jet.crashed):
				went_in = float(frames) / 60.0   # (the jet runs at the physics rate, the fall `speed` times faster)
			hunted = hunted or fd.stage == FallDemons.Stage.HUNT
		frames += 1
	var s: Dictionary = out[0]
	# the empty jet: it glides on and goes in (a long glide from 400 m is brought down here, to board again)
	var crashed: bool = not is_instance_valid(jet) or jet.crashed
	if is_instance_valid(jet) and not jet.crashed:
		print("[fall]   the empty jet still glides at %.0f m: put down" % jet.agl)
		jet.s.pos.y = jet.ground_at(jet.s.pos) + 2.0
		jet.s.vel = Vector3(0, -20, -40)
		for i: int in 240:
			await get_tree().physics_frame
			if not is_instance_valid(jet) or jet.crashed:
				break
		crashed = true
	_check(crashed, "%s: the empty jet went in" % tag)
	_check(went_in > 0.0 and went_in < 14.0, "%s: ... below the pilot, in the first seconds (%.1f s after the bail)" % [tag, went_in])
	_check(opened and hunted, "%s: the canopy opened, the quiet passed, they came" % tag)
	_check(not s.is_empty() and _p.carry == null, "%s: the pilot came down (%.1f s)" % [tag, float(s.get("length", 0.0))])
	_check(JetFlight.spot_legal(_map, _p.global_position) or _p.global_position.distance_to(c.home) < 30.0, "%s: on legal ground" % tag)
	var hp_frac: float = float(s.get("hp_land", 0.0)) / _p.max_hp
	var line: String = "%s: dives %d, beaten off %d, claws %d, tears %d, latches %d, health at landing %.0f %%, canopy %.0f %%, downed %s, %.1f s" % [tag,
		int(s.get("dives", 0)), int(s.get("beaten", 0)), int(s.get("claws", 0)), int(s.get("tears", 0)), int(s.get("latches", 0)),
		hp_frac * 100.0, float(s.get("canopy_land", 1.0)) * 100.0, str(bool(s.get("downed", false))), float(s.get("length", 0.0))]
	print("[fall]   " + line)
	_notes.append(line)
	_check(int(s.get("dives", 0)) >= 2, "%s: there was a fight (%d dives)" % [tag, int(s.get("dives", 0))])
	if defended:
		_check(hp_frac >= 0.5 and int(s.get("beaten", 0)) >= 1, "%s: the defender lands with most of its health, dives beaten off" % tag)
	else:
		_check(hp_frac < 1.0 or bool(s.get("downed", false)), "%s: the pilot who did nothing lands hurt" % tag)
	_p.bot_driven = false
	await _frames(30)


func _finish() -> void:
	print("[fall] RESULT %s (%d failed) %s" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size(), " | ".join(_notes).substr(0, 0)])
	for f: String in _fails:
		print("[fall]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
