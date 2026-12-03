extends Node
## UPDATE 27b (T-377): bot mode (F6) in the Sherman. Map 0, solo with one squad bot, god mode, headless, silent:
##   1. round 30: the tank parks; the player climbs in at the hull; F6 (the bot_mode action) switches bot mode on: a
##      TankBotDriver drives (the tank's input_override), the on-foot brain sleeps, the HUD tag says so
##   2. the assault: it lays and fires the guns by the gunner's rules: shells / machine-gun rounds fired, none near a
##      friendly (the squad bot counts), the hull never out of the drive zones and boxes
##   3. takeover: a move key pressed hands the tank back on the next physics frame (bot mode off, every override
##      cleared, the human's keys move the hull)
##   4. board_tank (`botmode board on`): out of the tank with bot mode on, the agent walks to the hull and climbs back in
## Prints "[smoke_botmode_tank] ..." lines and RESULT PASS/FAIL (exit code 0/1).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_botmode_tank.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TICK: float = 1.0 / 60.0
const TIMEOUT: float = 900.0

var _map: MapRoot
var _fails: PackedStringArray = []
var _checks: int = 0
var _wall: float = 0.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_botmode_tank_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_botmode_tank_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	GameState.character_id = &"dutch"
	GameState.bot_count = 1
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
	print("[smoke_botmode_tank] %-90s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _finish() -> void:
	Engine.time_scale = 1.0
	print("[smoke_botmode_tank] RESULT: %s (%d checks%s)" % ["PASS" if _fails.is_empty() else "FAIL", _checks, "" if _fails.is_empty() else "; failed: " + "; ".join(_fails)])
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


func _run() -> void:
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _map.player != null and _map.player.is_inside_tree() and GameState.phase == GameState.Phase.PLAYING, 20.0)
	await _until(func() -> bool: return NavigationServer3D.map_get_iteration_id(_map.player.get_world_3d().navigation_map) > 0, 10.0)
	var p: Player = _map.player
	GameState.god_mode = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_map.director.kill_all(true)
	GLConsole.run("open_doors")
	for z: String in ["YARD", "GROUNDS", "STABLE", "UPSTAIRS", "CELLAR"]:
		GameState.open_zone(StringName(z))
	p.global_position = Vector3(14.0, 0.05, 41.0)
	var ev: ShermanEvent = _map.get_node_or_null("ShermanEvent") as ShermanEvent
	_check(ev != null, "map 0 has the Sherman event")
	if ev == null:
		_finish()
		return
	ev.cfg = ev.cfg.duplicate(true)
	ev.cfg["arrival"]["assault_after_park"] = 600.0
	RoundManager.debug_set_round(30)
	await _until(func() -> bool: return ev.tank != null, 8.0)
	var tk: ShermanTank = ev.tank
	Engine.time_scale = 3.0
	var parked: bool = await _until(func() -> bool: return tk != null and tk.parked() and tk.route.is_empty() and tk.drivable, 70.0)
	_check(parked, "round 30: the Sherman parks and may be driven")
	if not parked:
		_finish()
		return
	# 1. in, then F6
	p.global_position = tk.global_transform * Vector3(2.4, 0.05, 0.3)
	await get_tree().physics_frame
	tk.on_use(p)
	await _until(func() -> bool: return tk.seat == ShermanTank.Seat.SEATED, 4.0)
	_check(tk.driver == p and tk.seat == ShermanTank.Seat.SEATED, "the player sits in the hatch")
	var pb: PlayerBot = PlayerBot.of(get_tree())
	_press(PlayerBot.ACTION, true)
	await get_tree().physics_frame
	_press(PlayerBot.ACTION, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(pb.is_on() and p.bot_driven, "F6 switches bot mode on in the tank")
	_check(pb.vehicle_pilot is TankBotDriver, "a TankBotDriver drives (%s)" % str(pb.vehicle_pilot))
	_check(tk.input_override is Vector3, "through the tank's input_override")
	_check(pb.brain != null and pb.brain.process_mode == Node.PROCESS_MODE_DISABLED, "the on-foot brain sleeps")
	_check(pb.status_text().begins_with("driving the Sherman"), "the HUD tag: '%s'" % pb.status_text())
	# 2. the assault, bot mode driving
	ev._sched.clear()
	ev.begin_assault()
	var shells0: int = tk.shots_main
	var mg0: int = tk.shots_mg
	var near: Array = [0]
	var out_ticks: Array = [0]
	var sh_prev: Array = [tk.shots_main]
	var mg_prev: Array = [tk.shots_mg]
	var acfg: Dictionary = tk.acfg
	var moved: Array = [0.0]
	var last: Array = [tk.global_position]
	await _until(func() -> bool: return tk.is_wreck() or not tk.is_driven() or (tk.shots_main - shells0 >= 3 and tk.shots_mg - mg0 >= 20), 70.0, func() -> void:
		var xf: Transform3D = tk.global_transform
		var zones: Array = []
		for pt: Vector3 in ShermanRules.footprint(xf):
			zones.append(ZoneVolume.zone_at(get_tree(), pt + Vector3.UP * 0.6))
		if not ShermanRules.may_stand(xf, zones, tk.ground):
			out_ticks[0] += 1
		moved[0] += ShermanRules.flat(last[0], xf.origin)
		last[0] = xf.origin
		if tk.shots_main > int(sh_prev[0]) and VehicleBotsNear.nearest(get_tree(), p, tk.last_burst) < float(acfg.get("gun_player_clear_m", 5.0)):
			near[0] += 1
		if tk.shots_mg > int(mg_prev[0]):
			var from: Vector3 = tk.coax()
			var to: Vector3 = from - tk.gun.global_transform.basis.z.normalized() * float(acfg.get("range", 45.0))
			if not TankBotDriver.mg_line_clear(from, to, VehicleBotsNear.points(get_tree(), p), float(acfg.get("mg_lane_m", 1.0))):
				near[0] += 1
		sh_prev[0] = tk.shots_main
		mg_prev[0] = tk.shots_mg)
	var drv: TankBotDriver = pb.vehicle_pilot as TankBotDriver
	print("[smoke_botmode_tank] the fight: %d shells, %d machine-gun rounds, %d kills, %.1f m driven, state %s, held: %d shells %d mg ticks" % [
		tk.shots_main - shells0, tk.shots_mg - mg0, tk.kills, moved[0], drv.state_name if drv != null else "-", drv.shells_held if drv != null else 0, drv.mg_held if drv != null else 0])
	_check(tk.shots_main - shells0 + tk.shots_mg - mg0 > 0, "it lays and fires the guns (%d shells, %d rounds)" % [tk.shots_main - shells0, tk.shots_mg - mg0])
	_check(int(near[0]) == 0, "no shell or burst near a friendly (%d)" % near[0])
	_check(int(out_ticks[0]) == 0, "the hull never out of the drive zones (%d ticks)" % out_ticks[0])
	_check(tk.is_driven() and tk.driver == p, "still in the hatch")
	# 3. takeover: a move key, counted in physics frames
	var frames: int = 0
	_press(&"move_forward", true)
	while pb.is_on() and frames < 10:
		await get_tree().physics_frame
		frames += 1
	var sp0: float = tk.speed
	await _until(func() -> bool: return tk.speed > sp0 + 0.2, 2.0)
	_check(not pb.is_on() and frames == 1, "a move key takes the tank back on the next physics frame (%d)" % frames)
	_check(tk.input_override == null and tk.aim_override == null and not tk.fire_wanted and not tk.mg_wanted, "every override cleared")
	_check(tk.speed > sp0 + 0.2, "the human's key drives the hull (%.2f -> %.2f m/s)" % [sp0, tk.speed])
	_press(&"move_forward", false)
	await _until(func() -> bool: return absf(tk.speed) < 0.05, 4.0)
	# 4. board_tank: out with bot mode on, it walks back and climbs in
	tk.dismount_wanted = true
	await _until(func() -> bool: return not tk.is_driven() and p.carry == null, 4.0)
	_check(p.carry == null and not tk.is_driven(), "out beside the hull")
	_check(not tk.can_use(p) or not p.bot_driven, "(on foot, the human's own body may climb in)")
	GLConsole.run("botmode board on")
	pb.set_on(true, "smoke")
	_check(tk.can_use(p), "with board on, a bot-driven body may climb in")
	var boarded: bool = await _until(func() -> bool: return tk.driver == p and tk.seat == ShermanTank.Seat.SEATED, 25.0)
	_check(boarded, "board_tank: bot mode walks to the hull and climbs in (%s)" % pb.status_text())
	_check(boarded and pb.vehicle_pilot is TankBotDriver, "and drives again")
	GLConsole.run("botmode board off")
	pb.set_on(false, "smoke")
	_check(tk.input_override == null, "off: the overrides go with it")
	_finish()


## Every friendly but the driver, and how near the nearest is to a point.
class VehicleBotsNear:
	static func points(tree: SceneTree, except: Node) -> Array:
		var out: Array = []
		for g: StringName in [&"players", &"bots", &"companions", &"extra_people"]:
			for nd: Node in tree.get_nodes_in_group(g):
				if nd != except and nd is Node3D:
					out.append((nd as Node3D).global_position)
		return out

	static func nearest(tree: SceneTree, except: Node, at: Vector3) -> float:
		var best: float = INF
		for q: Vector3 in points(tree, except):
			best = minf(best, q.distance_to(at))
		return best
