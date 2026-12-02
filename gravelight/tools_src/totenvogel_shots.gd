extends Node
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL captured on real Map 0: the arrival with its title card and the
## bar with the part pips, every phase from the cockpit, the chase view and the ground, the airfield's flak gun and
## searchlights, the gondola's cabin, the fall, the air kill's break-up and (--ground) the wreck on the field.
## Usage (off-screen, silent; one Godot at a time):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/totenvogel_shots.tscn -- --out=<dir> [--night] [--ground]
## PNGs <out>/<name>.png and a line `[tv_shots] shot <name> ...` each.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const FIELD: Vector3 = Vector3(-200.0, 0.0, 40.0)

var _out: String = "user://tv_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _enc: TotenvogelEncounter
var _f: JetFlight
var _pilot: JetTestPilot
var _dt: float = 1.0 / 60.0
var _size: Vector2i = Vector2i(1280, 720)
var _night: bool = false
var _ground_run: bool = false
var _tag: String = "day"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--night":
			_night = true
		elif a == "--ground":
			_ground_run = true
	_tag = "night" if _night else "day"
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	_force_window()
	seed(369)
	ProfileSave.path = "user://_qa_tv_shots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "easy"
	_run.call_deferred()


func _force_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(_size)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless" and (DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED or DisplayServer.window_get_size() != _size):
		_force_window()


func _physics_process(delta: float) -> void:
	_dt = delta
	if is_instance_valid(_f):
		_f.health = maxf(_f.health, 80.0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	var t: float = 0.0
	while t < s:
		await get_tree().physics_frame
		t += _dt


func _until(pred: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while t < seconds:
		if pred.call():
			return true
		await get_tree().physics_frame
		t += _dt
	return pred.call()


func _shoot(nm: String, note: String = "") -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	var full: String = "tv_%s_%s" % [nm, _tag]
	img.save_png(_out.path_join(full + ".png"))
	print("[tv_shots] shot %s  %s" % [full, note])


func _hide_hud(n: Node, keep_boss: bool) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud) and not (keep_boss and c is BossHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c, keep_boss)


func _show_boss(on: bool) -> void:
	if _enc != null and _enc.hud != null and is_instance_valid(_enc.hud):
		_enc.hud.visible = on


func _cam(at: Vector3, target: Vector3, fov: float = 60.0) -> Camera3D:
	var c: Camera3D = Camera3D.new()
	c.far = 8000.0
	c.fov = fov
	c.add_to_group(&"flight_camera")
	_map.add_child(c)
	c.global_position = at
	c.look_at(target, Vector3.UP)
	c.make_current()
	return c


func _ground(x: float, z: float) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 500.0, z), Vector3(x, -60.0, z), JetFlight.MASK_GROUND)
	var s: TotenvogelShip = _ship()
	if s != null:
		q.exclude = [s.hull.get_rid()]
	var hit: Dictionary = _map.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return JetHub.terrain_height(get_tree(), x, z)
	return float((hit["position"] as Vector3).y)


func _ship() -> TotenvogelShip:
	if _enc == null or _enc.ship == null or not is_instance_valid(_enc.ship):
		return null
	return _enc.ship


func _place(pos: Vector3, fwd: Vector3, speed: float, throttle: float) -> void:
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
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		return false
	_f.demons_enabled = false
	_pilot = JetTestPilot.new(_f, false, true)
	_pilot.lead_deg = 40.0
	return true


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 2
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await get_tree().create_timer(8.0).timeout
	_force_window()
	await get_tree().create_timer(0.5).timeout
	_p = _map.get_node("Player1") as Player
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_enc = TotenvogelEncounter.find(get_tree())
	if _af == null or _hub == null or _enc == null:
		print("[tv_shots] no jet or airship encounter on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(23.0 if _night else 15.5)
	GameState.set_flag(&"ho229_flown", true)
	(_map as MapRoot).director.kill_all(true)
	await _until(func() -> bool: return RoundManager.state == RoundManager.State.ROUND, 30.0)
	RoundManager.to_spawn = 0
	RoundManager.set_hold(&"tv_shots", true)
	(_map as MapRoot).director.kill_all(true)
	(_map as MapRoot).director.set_physics_process(false)
	for c: Node in get_tree().root.get_children():
		_hide_hud(c, true)
	_enc.start_now()
	await _until(func() -> bool: return _ship() != null, 10.0)
	if _ship() == null:
		print("[tv_shots] the airship never came")
		get_tree().quit(1)
		return
	if _night:
		await _night_shots()
		print("[tv_shots] done")
		get_tree().quit()
		return
	await _arrival_shots()
	await _phase_shots()
	print("[tv_shots] done")
	get_tree().quit()


func _field_eye(height: float = 2.0) -> Vector3:
	return Vector3(FIELD.x, _ground(FIELD.x, FIELD.z) + height, FIELD.z)


func _arrival_shots() -> void:
	var s: TotenvogelShip = _ship()
	var c: Camera3D = _cam(_field_eye(), s.global_position, 50.0)
	_p.global_position = _field_eye(0.2) + Vector3(3, 0, 3)
	await _until(func() -> bool: return _enc.hud != null and _enc.hud.has_bar("totenvogel"), 12.0)
	await _secs(0.8)
	c.look_at(s.global_position, Vector3.UP)
	await _shoot("arrival_card", "the title card over the field; the ship %.0f m off" % _field_eye().distance_to(s.global_position))
	await _secs(5.0)
	c.look_at(s.global_position, Vector3.UP)
	await _shoot("arrival_bar_pips", "the bar with six pips and the goal; the ship %.0f m off" % _field_eye().distance_to(s.global_position))
	c.queue_free()
	_p.camera.make_current()


func _ship_cams(nm: String, note: String) -> void:
	var s: TotenvogelShip = _ship()
	# from the ground (the field), a long lens on it
	var gc: Camera3D = _cam(_field_eye(), s.global_position, clampf(rad_to_deg(2.0 * atan(110.0 / maxf(1.0, _field_eye().distance_to(s.global_position)))), 18.0, 60.0))
	await _frames(3)
	await _shoot(nm + "_ground", note)
	# a witness abeam and a little above, close
	var side: Vector3 = s.global_basis.x
	gc.global_position = s.global_position + side * 260.0 + Vector3.UP * 40.0 - s.global_basis.z * 40.0
	gc.fov = 55.0
	gc.look_at(s.global_position, Vector3.UP)
	await _frames(3)
	await _shoot(nm + "_witness", note)
	gc.queue_free()


func _cockpit_pass(nm: String, part: TotenvogelPart, seconds: float = 5.0, chase: bool = true) -> void:
	if not is_instance_valid(_f) or _f.phase == JetFlight.Phase.DONE:
		if not await _board():
			print("[tv_shots] could not board")
			return
	var s: TotenvogelShip = _ship()
	var tp: Vector3 = part.global_position if part != null else s.global_position
	var out: Vector3 = tp - s.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 1.0 else s.global_basis.x
	_place(tp + out * 520.0 + Vector3.UP * 25.0, -out, 72.0, 0.45)
	if _f.cam != null and not _f.cam.cockpit:
		_f.cam.toggle()
	var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
	if w != null and part != null:
		w._selected = part
	var t: float = 0.0
	var shot: bool = false
	while t < seconds:
		var to_t: Vector3 = R.lead_point(_f.s.pos, part.global_position if part != null else s.global_position, s.vel, 620.0) - _f.s.pos
		_f.input_override = _pilot.toward(to_t.normalized(), 0.45, {"fire": to_t.length() < 420.0})
		await _frames(1)
		t += _dt
		if not shot and (to_t.length() < 330.0 or t > seconds - 0.1):
			shot = true
			await _shoot(nm + "_cockpit", "%.0f m off %s" % [to_t.length(), part.name if part != null else "the ship"])
			if not chase or _f == null or not is_instance_valid(_f) or _f.cam == null:
				break   # (the jet went down during the cockpit shot: no chase view)
			_f.cam.toggle()
			await _frames(8)
			await _shoot(nm + "_chase", "chase view")
			break
	if _f.cam != null and _f.cam.cockpit:
		_f.cam.toggle()
	_f.input_override = _pilot.cruise(JetTestPilot.flat(Vector3(12, 0, 20) - _f.s.pos), 300.0, 75.0)


func _phase_shots() -> void:
	var s: TotenvogelShip = _ship()
	# phase 1: let the flak come into range and its tells show
	await _secs(12.0)
	await _ship_cams("p1", "phase 1, flak lamps; %s" % str(s.global_position.round()))
	await _cockpit_pass("p1", s.part_of(&"flak", 2), 7.0)
	await _stations_shots()
	# phase 2: two engines burning
	_enc.jump_to_phase(2)
	for i: int in 2:
		s._kill(s.part_of(&"engine", i), 1)
	await _secs(4.0)
	await _ship_cams("p2", "phase 2, two engines burning")
	await _cockpit_pass("p2", s.part_of(&"engine", 2))
	# phase 3: the plates off, the cells glowing, the ring over the hatch
	_enc.jump_to_phase(3)
	await _secs(4.0)
	await _ship_cams("p3", "phase 3, the spine open")
	var top: Camera3D = _cam(s.global_position + Vector3.UP * 70.0 + s.global_basis.z * 90.0, s.global_position, 55.0)
	await _frames(3)
	await _shoot("p3_spine_above", "the spine from above: the cells and the hatch's ring")
	top.queue_free()
	await _gondola_shot()
	# phase 4: the fall
	_enc.jump_to_phase(4)
	await _secs(6.0)
	await _ship_cams("p4_fall", "phase 4, the fall: stern burning, debris")
	if _ground_run:
		_enc._cmd(PackedStringArray(["land"]))
		await _until(func() -> bool: return s.phase == R.DOWN, 10.0)
		await _secs(4.0)
		var wc: Camera3D = _cam(s.global_position + s.global_basis.x * 160.0 + Vector3.UP * 25.0, s.global_position, 55.0)
		await _frames(3)
		await _shoot("landed_wreck", "the wreck burning on the field, the crew coming")
		wc.global_position = _field_eye()
		wc.look_at(s.global_position, Vector3.UP)
		await _frames(3)
		await _shoot("landed_from_field", "the wreck from the field")
		wc.queue_free()
		return
	await _cockpit_pass("p4", s.part_of(&"gondola", 0))
	JetTargets.hit(s.part_of(&"gondola", 0), 99999.0, _p.player_id, &"missile")
	await _secs(1.5)
	await _ship_cams("airkill", "the air kill: breaking up")
	await _secs(8.0)
	await _ship_cams("airkill_late", "the air kill +9 s: falling")


## --night (T-369 second round, the lead's four): the arrival, phase 2 from the cockpit, phase 3 from the field with
## the searchlights on it (the bots man them), the fall from the field. Whether the ship can be found without the HUD
## is judged on these (the boss bar stays; the jet's HUD is the cockpit shot's own).
func _night_shots() -> void:
	var s: TotenvogelShip = _ship()
	var c: Camera3D = _cam(_field_eye(), s.global_position, 50.0)
	_p.global_position = _field_eye(0.2) + Vector3(3, 0, 3)
	await _until(func() -> bool: return _enc.hud != null and _enc.hud.has_bar("totenvogel"), 12.0)
	await _secs(1.0)
	c.look_at(s.global_position, Vector3.UP)
	await _shoot("arrival_card", "night: the arrival over the field; the ship %.0f m off" % _field_eye().distance_to(s.global_position))
	c.queue_free()
	_p.camera.make_current()
	_enc.jump_to_phase(2)
	for i: int in 2:
		s._kill(s.part_of(&"engine", i), 1)
	await _secs(4.0)
	await _cockpit_pass("p2", s.part_of(&"engine", 2), 5.0, false)
	if is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR:
		_f.bail()
		await _frames(5)
	if _p.carry is Parachute:
		(_p.carry as Parachute)._land()
		await _frames(2)
	_p.global_position = _field_eye(0.2) + Vector3(3, 0, 3)
	_enc.jump_to_phase(3)
	await _secs(8.0)   # (the bots take the searchlights after bot_after_s and swing them onto it)
	var lit: int = 0
	for st: Node in get_tree().get_nodes_in_group(&"totenvogel_stations"):
		if (st as TotenvogelStation).operator_id != 0:
			lit += 1
	var gc: Camera3D = _cam(_field_eye(), s.global_position, clampf(rad_to_deg(2.0 * atan(120.0 / maxf(1.0, _field_eye().distance_to(s.global_position)))), 18.0, 60.0))
	await _frames(3)
	await _shoot("p3_ground", "night: phase 3 from the field, %d stations manned" % lit)
	_enc.jump_to_phase(4)
	await _secs(6.0)
	gc.fov = clampf(rad_to_deg(2.0 * atan(130.0 / maxf(1.0, _field_eye().distance_to(s.global_position)))), 18.0, 60.0)
	gc.look_at(s.global_position, Vector3.UP)
	await _frames(3)
	await _shoot("p4_fall_ground", "night: the fall from the field")
	gc.queue_free()


func _stations_shots() -> void:
	var sts: Array = get_tree().get_nodes_in_group(&"totenvogel_stations")
	await _secs(6.0)   # (the bots take the free stations after bot_after_s)
	for st: Node in sts:
		var stn: TotenvogelStation = st as TotenvogelStation
		var at: Vector3 = stn.global_position
		var c: Camera3D = _cam(at + stn.global_basis * Vector3(6.0, 3.0, 9.0), at + Vector3.UP * 1.5, 55.0)
		await _frames(3)
		await _shoot("station_%s" % String(stn.name).to_lower(), "operator %d, %d shots, %d hits" % [stn.operator_id, stn.shots, stn.shell_hits])
		c.queue_free()
	_p.camera.make_current()


func _gondola_shot() -> void:
	var g: TotenvogelGondola = _enc.gondola_set as TotenvogelGondola
	if g == null:
		return
	var s: TotenvogelShip = _ship()
	if is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR:
		_f.bail()
		await _frames(5)
	if _p.carry is Parachute:
		(_p.carry as Parachute)._land()
		await _frames(2)
	var hatch: Vector3 = s.global_transform * (R.v3(R.sec("boarding").get("hatch", [0.0, 13.9, -12.0])) + Vector3.UP * 3.0)
	Parachute.drop(_p, hatch, s.vel)
	await _until(func() -> bool: return g.inside.has(_p.player_id), 8.0)
	await _secs(1.5)
	var cab: Vector3 = R.v3(R.sec("boarding").get("cabin", [12.0, 3.2, 5.0]))
	var c: Camera3D = _cam(g.interior() + Vector3(-cab.x * 0.45, 1.7, 0.0), g.interior() + Vector3(cab.x * 0.5, 1.2, 0.0), 75.0)
	await _frames(4)
	await _shoot("gondola_cabin", "the cabin: crew %d, the Kapitan %s" % [g.crew.size(), str(g.kapitan != null)])
	c.queue_free()
	g.throw_clear()
	await _frames(3)
	if _p.carry is Parachute:
		(_p.carry as Parachute)._land()
	_p.camera.make_current()
