extends Node
## UPDATE 27b (T-377): bot mode (F6) in the Ho 229. Map 0, the airfield, every part installed, god mode, headless, silent:
##   1. the player climbs into the jet; F6 (the bot_mode action) switches bot mode on: a JetBotPilot flies through the
##      flight's input_override, the on-foot brain sleeps (its look would be the mouse-aim), the HUD tag says so
##   2. it takes off and climbs (Assisted), with no crash and inside the bounds' warning ring
##   3. takeover: the throttle-down key pressed hands the jet back on the next physics frame (bot mode off, the override
##      cleared, the human's own key moves the lever)
##   4. F6 again in the air: it flies on (the patrol or a fight), then a mouse-wheel notch hands back too
## Prints "[smoke_botmode_jet] ..." lines and RESULT PASS/FAIL (exit code 0/1).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_botmode_jet.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0
const TIMEOUT: float = 600.0

var _map: MapRoot
var _fails: PackedStringArray = []
var _checks: int = 0
var _wall: float = 0.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_botmode_jet_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_botmode_jet_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["jet_assist_level"] = "assisted"
	GameState.character_id = &"dutch"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	Campaign.reset()
	_run.call_deferred()


func _process(delta: float) -> void:
	_wall += delta
	if _wall > TIMEOUT:
		_check(false, "finished in time")
		_finish()


func _check(cond: bool, what: String) -> void:
	_checks += 1
	print("[smoke_botmode_jet] %-90s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _finish() -> void:
	Engine.time_scale = 1.0
	print("[smoke_botmode_jet] RESULT: %s (%d checks%s)" % ["PASS" if _fails.is_empty() else "FAIL", _checks, "" if _fails.is_empty() else "; failed: " + "; ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)
	set_process(false)


func _until(pred: Callable, seconds: float, each: Callable = Callable()) -> bool:
	var t: float = 0.0
	while t < seconds:
		if each.is_valid():
			each.call()
		if pred.call():
			return true
		await get_tree().physics_frame
		t += TICK
	return pred.call()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _press(action: StringName, on: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)
	Input.flush_buffered_events()   # (delivered now, as a real key is at the frame's input flush, before physics)
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _toggle() -> void:
	_press(PlayerBot.ACTION, true)
	await get_tree().physics_frame
	_press(PlayerBot.ACTION, false)
	await _frames(2)
	var pb: PlayerBot = PlayerBot.of(get_tree())
	await _until(func() -> bool: return not pb.is_on() or pb.vehicle_pilot != null, 0.5)


func _run() -> void:
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _map.player != null and _map.player.is_inside_tree() and GameState.phase == GameState.Phase.PLAYING, 20.0)
	await _frames(30)
	var p: Player = _map.player
	GameState.god_mode = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_map.director.kill_all(true)
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_check(af != null, "map 0 has the Ho 229")
	if af == null:
		_finish()
		return
	for z: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI", &"YARD"]:
		GameState.open_zone(z)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	JetHub.find(get_tree()).set_turnaround(af, 0.0)
	await _frames(5)
	p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	af.interact(p)
	await _frames(3)
	var f: JetFlight = p.carry as JetFlight
	_check(f != null, "the player sits in the cockpit")
	if f == null:
		_finish()
		return
	f.demons_enabled = false
	# 1. F6 in the cockpit
	var pb: PlayerBot = PlayerBot.of(get_tree())
	await _toggle()
	_check(pb.is_on() and p.bot_driven, "F6 switches bot mode on in the jet")
	_check(pb.vehicle_pilot is JetBotPilot, "a JetBotPilot flies (%s)" % str(pb.vehicle_pilot))
	_check(f.input_override is Dictionary and (f.input_override as Dictionary).has("aim"), "through the flight's input_override (an aim)")
	_check(pb.brain != null and pb.brain.process_mode == Node.PROCESS_MODE_DISABLED, "the on-foot brain sleeps")
	_check(pb.status_text().begins_with("flying the Ho 229"), "the HUD tag: '%s'" % pb.status_text())
	# T-379: the agent flies on the table's level (Easy); the setting stays the pilot's
	_check(JetAssist.of(f) == &"easy" and str(GLSettings.values["jet_assist_level"]) == "assisted", "the agent flies on Easy, the setting stays Assisted (%s)" % JetAssist.of(f))
	# 2. take-off and climb
	Engine.time_scale = 3.0
	var bc: Dictionary = GLData.table("jet").get("bounds", {})
	var cc: Array = bc.get("center", [12.0, 20.0])
	var worst: Array = [0.0]
	var up: bool = await _until(func() -> bool: return not is_instance_valid(f) or f.crashed or (f.phase == JetFlight.Phase.AIR and f.agl > 120.0), 60.0, func() -> void:
		if is_instance_valid(f):
			worst[0] = maxf(float(worst[0]), Vector2(f.s.pos.x - float(cc[0]), f.s.pos.z - float(cc[1])).length()))
	Engine.time_scale = 1.0
	_check(up and is_instance_valid(f) and not f.crashed, "it takes off and climbs past 120 m (agl %.0f, %s)" % [f.agl if is_instance_valid(f) else -1.0, (pb.vehicle_pilot as JetBotPilot).state_name if pb.vehicle_pilot is JetBotPilot else "-"])
	_check(float(worst[0]) < float(bc.get("warn_m", 800.0)), "inside the warning ring (%.0f m of %.0f)" % [worst[0], float(bc.get("warn_m", 800.0))])
	if not is_instance_valid(f) or f.crashed:
		_finish()
		return
	# 3. takeover by the throttle key, counted in physics frames
	var lever0: float = f.s.throttle
	var frames: int = 0
	_press(&"jet_throttle_down", true)
	while pb.is_on() and frames < 10:
		await get_tree().physics_frame
		frames += 1
	var same_frame_null: bool = f.input_override == null
	await _frames(20)
	_press(&"jet_throttle_down", false)
	_check(not pb.is_on() and frames == 1, "the throttle-down key takes the jet back on the next physics frame (%d)" % frames)
	_check(same_frame_null, "the override cleared on that frame")
	_check(f.s.throttle < lever0 - 0.02, "the human's key moves the lever (%.2f -> %.2f)" % [lever0, f.s.throttle])
	_check(pb.brain == null, "the brain is gone with bot mode")
	_check(JetAssist.of(f) == &"assisted", "the pilot's own level is back with the stick (%s)" % JetAssist.of(f))
	# 4. F6 again in the air, then the wheel hands back
	await _toggle()
	_check(pb.is_on() and pb.vehicle_pilot is JetBotPilot, "F6 in the air: the pilot flies on (%s)" % ((pb.vehicle_pilot as JetBotPilot).state_name if pb.vehicle_pilot is JetBotPilot else "-"))
	var st: String = (pb.vehicle_pilot as JetBotPilot).state_name if pb.vehicle_pilot is JetBotPilot else ""
	_check(st in ["patrol", "climb", "fight", "bomb run", "strafing"], "in the air it patrols or climbs (%s)" % st)
	await _frames(120)
	_check(is_instance_valid(f) and not f.crashed and f.input_override is Dictionary, "still flying it two seconds on")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	var wf: int = 0
	while pb.is_on() and wf < 10:
		await get_tree().physics_frame
		wf += 1
	_check(not pb.is_on() and wf == 1, "a mouse-wheel notch (the throttle) hands back too (%d frames)" % wf)
	_check(is_instance_valid(f) and f.input_override == null, "and the override is cleared")
	_finish()
