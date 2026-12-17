class_name PlayerBot
extends Node
## Player bot mode (T-071): a local agent plays the human's own survivor while they watch in first person.
## One per match (MapRoot child, PlayerBot.attach), off by default. While on, the local Player is `bot_driven`: it
## reads no input, and a BotBrain (the Update 03 stack: perception without wallhacks, the utility actions, the aim
## layer, the economy, revives, BotLocomotion on the player's own MoveIntent) moves, aims and fires it. Its fight
## is BotTrainer (the lead_train action): training the round's horde round the map's loop. The view follows the
## brain's look on a damped turn (player_bot.json "turn"). The optional strategy layer is a BotPlanner on the same
## brain (the local LLM through LocalAI / Ollama when the Bot Local AI setting is on; the scripted planner
## otherwise and whenever Ollama isn't running). The bots (and Jakub) follow it as their leader, as they follow
## the human; with nobody human leading, the T-058 self-led rules apply (it opens the way, throws the power,
## drinks, upgrades, pulls the crate, buys ammo).
##
## Toggle: the bot_mode action (F6, Settings > Controls), the pause menu (Settings page), the dev console
## (`botmode on|off|toggle|status`), `--botmode` on the command line or PlayerBot.pending_on (the launcher scene
## gravelight/tools_src/play_botmode.tscn). Any real movement / fire / aim input hands control back at once
## (takeover(); the inputs held at the moment it was switched on must be let go first). Solo with or without bots;
## online co-op on the host only (a client's world is the host's: its shots, buys and revives would need relaying).
## The HUD tag "BOT MODE — press F6 to take over" shows while it is on. Tuning: data/gravelight/ai/player_bot.json.
## UPDATE 27b (T-377): in the vehicles too. With the player in the Ho 229 a JetBotPilot flies it, in the Sherman's
## hatch a TankBotDriver drives it and works its guns, under a parachute that can be defended (T-376's aim_override)
## it looks at the nearest demon and fires; the on-foot brain is paused meanwhile (it would steer the jet through
## the body's look, BEFORE in docs/u27b/t377_vehicle_bots.md) and carries on once the player is out. They go in only
## through JetFlight.input_override and ShermanTank.input_override (with the tank's aim / fire / machine-gun /
## dismount doors), set here on the physics frame before the vehicle's own, so a takeover gives the human the
## controls on that same frame. The vehicle keys hand back too (vehicle_bots.json takeover). With board_tank (or
## `botmode board on`) the agent on foot walks to a ready Sherman and climbs in. Tuning: data/gravelight/vehicle_bots.json.

signal changed(on: bool, reason: String)

const ACTION: StringName = &"bot_mode"

## Switch on as soon as the match runs (the launcher scene, tests). Cleared when used.
static var pending_on: bool = false

var map: MapRoot = null
var on: bool = false
var brain: BotBrain = null
var trainer: BotTrainer = null
var planner: BotPlanner = null
## Counters (tests, the soak): switch-ons, hand-backs by input, the reason of the last change.
var enables: int = 0
var handbacks: int = 0
var last_reason: String = ""
## The trainer's numbers kept when bot mode goes off (BotTrainer.summary()).
var last_summary: Dictionary = {}

var _cfg: Dictionary = {}
var _tcfg: Dictionary = {}
var _grace: float = 0.0
var _held: Dictionary = {}   # actions still held since the switch-on (they don't count until let go)
var _mouse_px: float = 0.0
var _want_on: bool = false
var _tag: CanvasLayer = null
var _label: Label = null
var _sub: Label = null
var _tag_t: float = 0.0
## T-377: the vehicle the agent is working now (JetBotPilot / TankBotDriver; null on foot) and its seed (the probe's).
var vehicle_pilot: RefCounted = null
var vehicle_seed: int = 0
var vehicle_us: float = 0.0             # the last vehicle tick's cost, microseconds (the note's per-frame numbers)
var _vcfg: Dictionary = {}
var _level_was: StringName = &""          # T-379: the pilot's own assist level while the agent flies on `jet.fly_level`
var _vehicle: Node = null               # the JetFlight / ShermanTank / Parachute the pilot is for
var _brain_paused: bool = false
var _wheel: bool = false                # a mouse-wheel notch this frame (the jet's throttle)
var _board: ShermanTank = null          # walking to the hull to climb in (board_tank)
var _board_t: float = 0.0
var _board_retry: float = 0.0
var _acts: Dictionary = {}              # the takeover lists (on foot, in the jet, in the tank, every one), built once
## T-406: the agent's way out when stuck (Rocket Man's rocket jump; player_bot.json rocket_unstick). One per match:
## its counts (stuck episodes, flights) outlive a hand-back.
var rocket: BotRocketJump = null


## The match's bot mode node (made once per map).
static func attach(m: MapRoot) -> PlayerBot:
	var pb: PlayerBot = PlayerBot.new()
	pb.name = "PlayerBot"
	pb.map = m
	m.add_child(pb)
	return pb


static func of(tree: SceneTree) -> PlayerBot:
	return tree.get_first_node_in_group(&"player_bot") as PlayerBot if tree != null else null


## Pure: may bot mode be switched on? {ok, reason}.
static func can_enable(online: bool, is_host: bool, has_player: bool, spectating: bool) -> Dictionary:
	if not has_player:
		return {"ok": false, "reason": "No survivor to play."}
	if online and not is_host:
		return {"ok": false, "reason": "Bot mode: in co-op only the host can hand their survivor to the agent."}
	if spectating:
		return {"ok": false, "reason": "Bot mode: you are out until the next round."}
	return {"ok": true, "reason": ""}


## True while the input is not the player playing (a menu, a command wheel, the gesture / quick-chat wheel): the wheels
## are picked with the right stick, which must not hand the survivor back (T-350 review).
static func input_is_not_play() -> bool:
	return GameState.input_blocked or BotCommandWheel.capturing or SquadWheel.capturing


## Pure: does this frame's real input take control back? `move_len` the move stick, `pressed` the takeover
## actions pressed (not the ones still held since the switch-on), `mouse_px` the largest mouse move this frame,
## `look_len` the pad's look stick, `grace_left` seconds since the switch-on still to wait.
static func takeover(move_len: float, pressed: Array, mouse_px: float, look_len: float, grace_left: float, cfg: Dictionary) -> bool:
	if grace_left > 0.0:
		return false
	if move_len > float(cfg.get("move_dead", 0.3)):
		return true
	if not pressed.is_empty():
		return true
	if mouse_px > float(cfg.get("mouse_px", 4.0)):
		return true
	return look_len > float(cfg.get("pad_look_dead", 0.35))


func _ready() -> void:
	add_to_group(&"player_bot")
	process_physics_priority = -20   # the hand-back poll runs before the Player's own frame
	_cfg = BotAIData.table("player_bot")
	_tcfg = _cfg.get("takeover", {}) as Dictionary
	_vcfg = GLData.table("vehicle_bots")
	_build_tag()
	var con: Node = get_node_or_null("/root/GLConsole")
	if con != null and con.has_method("register"):
		con.call("register", "botmode", _cmd, "botmode on|off|toggle|status|board on|off: an AI agent plays your survivor (trains the horde, flies the jet, drives the tank); any move / fire takes over")
	_want_on = pending_on or OS.get_cmdline_user_args().has("--botmode")
	pending_on = false


func _exit_tree() -> void:
	_vehicle_release()
	if on and map != null and is_instance_valid(map) and map.player != null and is_instance_valid(map.player):
		map.player.bot_driven = false


func is_on() -> bool:
	return on


## Switches bot mode; returns whether it is now in the state asked for. `reason` goes to the log / signal.
func set_on(v: bool, reason: String = "") -> bool:
	if v == on:
		return true
	if v:
		return _enable(reason)
	_disable(reason)
	return true


func toggle(reason: String = "toggle") -> bool:
	return set_on(not on, reason)


func _enable(reason: String) -> bool:
	var p: Player = map.player if map != null else null
	var chk: Dictionary = can_enable(Net.is_online() and Net.in_match, Net.is_host(), p != null and is_instance_valid(p), p != null and p.spectating)
	if not bool(chk["ok"]):
		last_reason = str(chk["reason"])
		_banner(last_reason)
		return false
	var squad: BotSquad = map.squad
	if squad == null:
		squad = BotSquad.new()   # solo without bots: a squad for the agent's brain (no co-op session: the solo rules stay)
		squad.name = "BotSquad"
		map.add_child(squad)
		squad.setup(map)
		map.squad = squad
	var opts: Dictionary = (_cfg.get("brain", {}) as Dictionary).duplicate()
	opts.erase("_doc")
	opts["skill"] = str(_cfg.get("skill", ""))
	opts["personality"] = str(_cfg.get("personality", "player_agent"))
	p.bot_driven = true
	brain = squad.add_player_brain(p, opts)
	trainer = BotTrainer.new()
	trainer.setup(brain)
	brain.trainer = trainer
	brain.crawler = AgentCrawler.new()   # T-071 pass 3: the crawler break
	brain.crawler.setup(brain)
	if squad.ee != null:
		squad.ee.attach(brain)   # T-086: the agent works the easter egg through the squad's hub (AgentPlan.tick_egg)
	if brain.loco is BotLocomotion:
		(brain.loco as BotLocomotion).skill_override = str(_cfg.get("skill", ""))
		var turn: Dictionary = (_cfg.get("turn", {}) as Dictionary).duplicate()
		turn.erase("_doc")
		(brain.loco as BotLocomotion).smooth_turn = turn
		if rocket == null:
			rocket = BotRocketJump.new()
		rocket.setup(p)
		(brain.loco as BotLocomotion).rocket = rocket   # T-406: the agent only (squad bots keep null)
	var pc: Dictionary = _cfg.get("planner", {}) as Dictionary
	if bool(pc.get("enabled", true)):
		planner = BotPlanner.new()
		planner.name = "Planner"
		brain.add_child(planner)
		planner.setup(brain, squad, bool(pc.get("local_ai", true)) and wants_local_ai())
		brain.planner = planner
	p.sprinting = false
	p.interact_progress = 0.0
	on = true
	enables += 1
	last_reason = reason
	_grace = float(_tcfg.get("grace_s", 0.35))
	_held.clear()
	for a: Variant in takeover_actions(true):
		if InputMap.has_action(StringName(str(a))) and Input.is_action_pressed(StringName(str(a))):
			_held[str(a)] = true
	_wheel = false
	if _tag != null:
		_tag.visible = true
	_refresh_tag()
	print("[botmode] on (%s): the agent plays %s" % [reason, Net.display_name(p.player_id)])
	changed.emit(true, reason)
	return true


## Bot mode is LLM-planned when the Bot Local AI setting (or the match's bot AI mode) asks for it.
static func wants_local_ai() -> bool:
	return GameState.bot_ai_mode == "local" or bool(GLSettings.values.get("bot_local_ai", false))


func _disable(reason: String) -> void:
	var p: Player = map.player if map != null else null
	_vehicle_release()   # (T-377: first, so the vehicle reads the human's own keys on this same frame)
	_board = null
	if trainer != null:
		last_summary = trainer.summary()
	if p != null and is_instance_valid(p):
		p.bot_driven = false
		p.set("_mi", MoveIntent.new())
		p.set("_pitch", clampf(p.head.rotation.x - float((p.get("_rk_show") as Vector2).x), deg_to_rad(-88.0), deg_to_rad(88.0)))
		if p.weapons != null:
			p.weapons.bot_view_release()
	if map != null and map.squad != null:
		map.squad.remove_player_brain()
	_brain_paused = false
	brain = null
	trainer = null
	planner = null
	on = false
	last_reason = reason
	if reason == "takeover":
		handbacks += 1
	if _tag != null:
		_tag.visible = false
	print("[botmode] off (%s)" % reason)
	changed.emit(false, reason)


func _physics_process(delta: float) -> void:
	if _want_on and map != null and map.player != null and map.player.is_inside_tree() and GameState.phase == GameState.Phase.PLAYING:
		_want_on = false
		set_on(true, "launch")
	if not on:
		return
	var p: Player = map.player
	if p == null or not is_instance_valid(p) or brain == null or not is_instance_valid(brain):
		_disable("lost the player")
		return
	if not _brain_paused:
		AgentPlan.tick_egg(brain)   # T-086: the easter egg between the fights
	_grace = maxf(0.0, _grace - delta)
	var pressed: Array = []
	var move_held: bool = false
	for a: Variant in takeover_actions(false):
		var an: StringName = StringName(str(a))
		if not InputMap.has_action(an):
			continue
		if Input.is_action_pressed(an):
			if _held.has(str(a)):
				if str(a).begins_with("move_"):
					move_held = true
				continue
			pressed.append(str(a))
		else:
			_held.erase(str(a))
	var mv: float = 0.0 if move_held or GameState.input_blocked else Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.2).length()
	var look: float = 0.0
	if InputMap.has_action(&"look_left"):
		look = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.15).length()
	if _wheel and p.carry is JetFlight and bool((_vcfg.get("takeover", {}) as Dictionary).get("wheel_takes_jet", true)):
		pressed.append("wheel")   # (T-377: the wheel is the jet's throttle)
	_wheel = false
	if input_is_not_play():
		pressed.clear()
		look = 0.0
	if takeover(mv, pressed, _mouse_px, look, _grace, _tcfg):
		_disable("takeover")
		_mouse_px = 0.0
		return
	_mouse_px = 0.0
	_vehicle_tick(p, delta)
	_tag_t -= delta
	if _tag_t <= 0.0:
		_tag_t = 0.25
		_refresh_tag()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		toggle("key")
		get_viewport().set_input_as_handled()
		return
	if on and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_px = maxf(_mouse_px, (event as InputEventMouseMotion).relative.length())
	elif on and event is InputEventMouseButton and event.is_pressed():
		var bi: int = (event as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_WHEEL_UP or bi == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel = true


# ================================================================== the vehicles (T-377)

## The actions that hand control back now: the on-foot list, plus the vehicle's own keys while the player sits in it
## (`all`: every list, for what is held at the switch-on).
func takeover_actions(all: bool) -> Array:
	if _acts.is_empty():
		# (built once: the poll runs every physics frame and must not allocate)
		var tc: Dictionary = _vcfg.get("takeover", {}) as Dictionary
		var foot: Array = (_tcfg.get("actions", []) as Array).duplicate()
		var jet: Array = foot.duplicate()
		jet.append_array(tc.get("jet_actions", []))
		var tank: Array = foot.duplicate()
		tank.append_array(tc.get("tank_actions", []))
		var every: Array = jet.duplicate()
		every.append_array(tc.get("tank_actions", []))
		_acts = {"foot": foot, "jet": jet, "tank": tank, "all": every}
	if all:
		return _acts["all"]
	var c: Node = map.player.carry if map != null and map.player != null and is_instance_valid(map.player) else null
	if c is JetFlight:
		return _acts["jet"]
	if c is ShermanTank:
		return _acts["tank"]
	return _acts["foot"]


## What the player's body is in now that the agent can work: the flight, the tank (seated or climbing in), the
## parachute; else null (on foot, or a ladder, a zip line, a horse: the brain's own business).
static func vehicle_of(p: Player) -> Node:
	if p == null or not is_instance_valid(p) or p.carry == null or not is_instance_valid(p.carry):
		return null
	if p.carry is JetFlight or p.carry is Parachute:
		return p.carry
	if p.carry is ShermanTank and (p.carry as ShermanTank).driver == p:
		return p.carry
	return null


func _vehicle_tick(p: Player, delta: float) -> void:
	var v: Node = vehicle_of(p)
	if v != _vehicle:
		_vehicle_release()
		_vehicle = v
		if v is JetFlight:
			# T-379: the agent flies on the table's level (Easy: the only one it lands on, 5 of 5 against 0 of 5); the
			# flight goes back to the pilot's own level the moment they take the jet back (_vehicle_release). The
			# setting is not touched (JetAssist.apply changes this flight only, as the cockpit key does).
			var want: StringName = StringName(str((_vcfg.get("jet", {}) as Dictionary).get("fly_level", "")))
			var have: StringName = JetAssist.of(v as JetFlight)
			if want != &"" and JetAssist.LEVELS.has(want) and have != want:
				_level_was = have
				JetAssist.apply(v as JetFlight, want)
				print("[botmode] the agent flies on %s (the pilot's level, %s, comes back with the stick)" % [want, have])
			vehicle_pilot = JetBotPilot.new(v as JetFlight, vehicle_seed)
			print("[botmode] the agent flies the Ho 229 (%s)" % (vehicle_pilot as JetBotPilot).state_name)
		elif v is ShermanTank:
			vehicle_pilot = TankBotDriver.new(v as ShermanTank, p)
			print("[botmode] the agent drives the Sherman")
		elif v is Parachute:
			vehicle_pilot = JetBotPilot.Chute.new(_vcfg.get("jet", {}) as Dictionary, vehicle_seed)
			print("[botmode] the agent defends the fall")
		if v != null:
			_board = null
	if v == null:
		_board_tick(p, delta)
		_pause_brain(_board != null)   # (asleep only while it walks to the hull: its locomotion is driven from here)
		return
	_pause_brain(true)
	var t0: int = Time.get_ticks_usec()
	if v is JetFlight and vehicle_pilot is JetBotPilot:
		var ov: Variant = (vehicle_pilot as JetBotPilot).tick(delta)
		(v as JetFlight).input_override = ov   # (null in WAIT: the human's own stick)
	elif v is ShermanTank and vehicle_pilot is TankBotDriver:
		(vehicle_pilot as TankBotDriver).tick(delta)
	elif v is Parachute:
		if (v as Parachute).get(&"fall") is FallDemons and vehicle_pilot is JetBotPilot.Chute:
			(vehicle_pilot as JetBotPilot.Chute).tick(v as Parachute, delta)
		else:
			JetBotPilot.defend_chute(v, p, _vcfg.get("jet", {}) as Dictionary)
	vehicle_us = float(Time.get_ticks_usec() - t0)


## Hands the vehicle's doors back (the overrides cleared) and forgets the pilot.
func _vehicle_release() -> void:
	if _vehicle != null and is_instance_valid(_vehicle):
		if _vehicle is JetFlight:
			(_vehicle as JetFlight).input_override = null
			if _level_was != &"":
				JetAssist.apply(_vehicle as JetFlight, _level_was)
		elif _vehicle is Parachute:
			JetBotPilot.Chute.release(_vehicle)
	if vehicle_pilot is TankBotDriver:
		(vehicle_pilot as TankBotDriver).release()
	vehicle_pilot = null
	_vehicle = null
	_level_was = &""


## The on-foot brain sleeps while a vehicle pilot works (its locomotion and look would drive the body the vehicle
## carries; in the jet the body's look IS the mouse-aim) and wakes when the player is out.
func _pause_brain(paused: bool) -> void:
	if brain == null or not is_instance_valid(brain) or paused == _brain_paused:
		return
	_brain_paused = paused
	if paused:
		if brain.loco != null:
			brain.loco.stop()
		brain.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		brain.process_mode = Node.PROCESS_MODE_INHERIT
		brain.forget_reach()


## board_tank: on foot, a ready Sherman within board_m while the dead are up: walk to the hull (the brain's own
## locomotion, the brain asleep) and climb in through the hull's Use, as a player does.
func _board_tick(p: Player, delta: float) -> void:
	_board_retry = maxf(0.0, _board_retry - delta)
	var tc: Dictionary = _vcfg.get("tank", {}) as Dictionary
	if _board == null:
		if not TankBotDriver.may_board() or _board_retry > 0.0 or RoundManager.state != RoundManager.State.ROUND:
			return
		var ev: Node = map.get_node_or_null("ShermanEvent")
		var tk: ShermanTank = ev.get(&"tank") as ShermanTank if ev != null else null
		if tk == null or not is_instance_valid(tk) or not tk.can_use(p) \
				or tk.global_position.distance_to(p.global_position) > float(tc.get("board_m", 45.0)):
			return
		_board = tk
		_board_t = 0.0
		print("[botmode] the agent goes for the Sherman")
	if not is_instance_valid(_board) or not _board.can_use(p):
		_board = null
		_board_retry = float(tc.get("board_retry_s", 30.0))
		return
	_board_t += delta
	if _board_t > float(tc.get("board_walk_s", 20.0)):
		_board = null
		_board_retry = float(tc.get("board_retry_s", 30.0))
		return
	if not _brain_paused:
		_pause_brain(true)
	var side: Vector3 = _board.global_transform * Vector3(2.2, 0.0, 0.3)
	if p.global_position.distance_to(side) <= float(tc.get("board_reach_m", 2.6)) or p.global_position.distance_to(_board.global_position) <= 3.4:
		brain.loco.stop()
		p.use_interactable(_board.use)   # (the hull's Use: the host decides, as for a player)
		_board = null
		_board_retry = float(tc.get("board_retry_s", 30.0))
		return
	brain.loco.clear_look()
	brain.loco.look_at_dir(side - p.global_position)
	brain.loco.move_to(side, 0.8, 1.0)
	brain.loco.tick(delta)
	brain.call(&"_local_view", delta)   # (the camera and the viewmodel follow the walk, as the brain's own frame does)


# ================================================================== the HUD tag

func _build_tag() -> void:
	_tag = CanvasLayer.new()
	_tag.name = "BotModeTag"
	_tag.layer = 40
	_tag.visible = false
	add_child(_tag)
	var box: VBoxContainer = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.offset_top = 64.0
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_child(box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_label)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 15)
	_sub.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78, 0.85))
	_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	_sub.add_theme_constant_override("outline_size", 4)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_sub)


func key_label() -> String:
	if InputMap.has_action(ACTION):
		var l: String = GLSettings.binding_label(ACTION, false)
		if l != "":
			return l
	return "F6"


func tag_text() -> String:
	var hc: Dictionary = _cfg.get("hud", {}) as Dictionary
	return str(hc.get("text", "BOT MODE — press %s to take over")) % key_label()


func status_text() -> String:
	if not on or brain == null:
		return "off"
	# 2026-12-11 cleanup: the vehicle can be freed under the pilot (a jet lost, a chute landed); an `is` test on a freed
	# object is a script error (1,973 of them in one session of the owner's, 4 a second, each aborting this text)
	var veh: Node = _vehicle if is_instance_valid(_vehicle) else null
	if vehicle_pilot is JetBotPilot:
		return "flying the Ho 229%s: %s" % [(" on %s" % String(JetAssist.of(veh as JetFlight)).capitalize()) if _level_was != &"" and veh is JetFlight else "", (vehicle_pilot as JetBotPilot).state_name]
	if vehicle_pilot is TankBotDriver:
		return "driving the Sherman: %s" % (vehicle_pilot as TankBotDriver).state_name
	if veh is Parachute:
		return "defending the fall"
	if _board != null:
		return "going for the Sherman"
	if brain.action == "crossroads" and brain.crossroads != null:
		return brain.crossroads.label
	var s: String = brain.action
	if brain.action == "lead_train" and trainer != null:
		s = "training: %s" % trainer.phase_name()
		if trainer.followers > 0:
			s += ", %d following" % trainer.followers
		if trainer.route != null:
			s += " (%s)" % trainer.route.label
	elif not brain.task.is_empty():
		s = str(brain.task.get("label", brain.action))
	if planner != null and not planner.directive.is_empty() and str(planner.directive.get("kind", "")) != "follow":
		s += " | plan: %s" % str(planner.directive.get("label", ""))
	if brain.ee != null and brain.ee.active():
		s += " | egg: %s" % str(brain.ee.describe().get("label", ""))   # T-086
	return s


func _refresh_tag() -> void:
	if _label == null or not on:
		return
	_label.text = tag_text()
	_sub.text = status_text()


func _banner(text: String) -> void:
	var hud: Node = get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method("show_banner"):
		hud.call("show_banner", text, 2.2)
	print("[botmode] ", text)


# ================================================================== the dev console

func _cmd(a: PackedStringArray) -> String:
	var arg: String = a[0].to_lower() if a.size() > 0 else "toggle"
	match arg:
		"on", "1":
			return "bot mode on" if set_on(true, "console") else last_reason
		"off", "0":
			set_on(false, "console")
			return "bot mode off"
		"toggle":
			toggle("console")
			return "bot mode %s" % ("on" if on else "off")
		"status", "stats":
			var line: String = "bot mode %s: %s" % ["on" if on else "off", status_text()]
			var s: Dictionary = trainer.summary() if trainer != null else last_summary
			if not s.is_empty():
				line += "\n" + str(s)
			if rocket != null:
				line += "\n" + rocket.status_text()   # T-406
			return line
		"board":
			# T-377: may the agent on foot climb into a ready Sherman by itself (this session; the table's board_tank
			# is the default). The jet's boarding is not built (vehicle_bots.json _doc).
			var w: String = a[1].to_lower() if a.size() > 1 else ""
			if w in ["on", "1"]:
				TankBotDriver.board_override = true
			elif w in ["off", "0"]:
				TankBotDriver.board_override = false
			elif w != "":
				return "usage: botmode board on|off"
			return "bot mode boards the Sherman: %s (the jet: not built)" % ("on" if TankBotDriver.may_board() else "off")
	return "usage: botmode on|off|toggle|status|board on|off"
