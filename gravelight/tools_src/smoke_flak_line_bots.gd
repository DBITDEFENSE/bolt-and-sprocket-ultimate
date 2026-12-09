extends Node
## T-394 headless smoke: the squad bots crew the flak line on Map 0 (BotFlak). Silent, solo, a god-mode human who
## buys nothing, three bots with 6,000 Scrip each, every door open, a held break (the rule under test is what they
## buy and how they walk there, not the fight on the way).
## Three scenes run this script, one match each (an emplacement is never un-bought):
##   smoke_flak_line_bots.tscn, the airship DUE: the jet has flown and the round is the one before its visit. At
##           least two emplacements are crewed, each by a different bot (per_bot 1), each paid from a spot on the
##           ground outside the ring and at its price board; no bot stands still on the way, none gives one up.
##   smoke_flak_line_bots_sky.tscn (`sky` on), the airship IN THE SKY (round 2, the lead's scenario): nothing is
##           bought before the siren and nobody human buys or sits anywhere. All three emplacements are crewed
##           during the visit, each by a bot on foot from where the squad stood (the three times); no station seats
##           a bot before it has crewed one (BotFlak.keeps_from_seat); then the stations seat whoever is left; and
##           the run goes on to the ship's outcome.
##   smoke_flak_line_bots_agent.tscn (`agent` on), the BOT-MODE AGENT: no squad, bot mode on, the human's own 6,000
##           Scrip, the airship due: the agent crews the nearest emplacement (the Inn's) the same way.
## Prints "[flakbots] ..." and "[flakbots] RESULT PASS/FAIL"; exit code 0/1.
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_flak_line_bots[_sky|_agent].tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const POCKET: int = 6000          # literal-ok: the brief's pocket for every bot
const DUE_MAX_S: float = 240.0    # literal-ok: game seconds part 1 may take
const SKY_BUY_S: float = 240.0    # literal-ok: game seconds the three purchases may take in the sky
const SKY_MAX_S: float = 900.0    # literal-ok: and the whole visit (past the ship's last fail-safe at one human)
const STUCK_S: float = 12.0       # literal-ok: a bot on a flak errand that has not moved for this long is stuck
const STUCK_M: float = 0.8        # literal-ok: "not moved"
const SPEED: float = 4.0          # literal-ok: the run's time scale

var _map: MapRoot
var _line: FlakLine
@export var sky: bool = false     # the second scene: the airship in the sky, nothing bought before the siren
@export var agent: bool = false   # the third scene: the bot-mode agent alone, the airship due
var _fails: int = 0
var _t: float = 0.0
var _stage: int = 0
var _t_stage: float = 0.0
var _who: Dictionary = {}        # pid -> name
var _buys: Array = []            # {pid, gun, cost, feet, stand, part}
var _track: Dictionary = {}      # pid -> {at: Vector3, since: float}
var _stuck: PackedStringArray = []
var _gave_up: Dictionary = {}    # pid -> the last give-up line seen
var _give_ups: PackedStringArray = []
var _poll_t: float = 0.0
var _diag_t: float = 0.0
var _part: int = 1
var _last_buy_t: float = 0.0
var _enc: TotenvogelEncounter = null
var _seat_t: Dictionary = {}     # pid -> game seconds after the siren a station first held it
var _buy_t: Dictionary = {}      # pid -> when it crewed its emplacement
var _all_t: float = -1.0         # when the third emplacement was crewed
var _phase_t: Dictionary = {}    # the ship's phase -> when it began
var _ship_seen: bool = false
var _outcome: String = ""
var _outcome_t: float = -1.0
var _ship_left: float = 1.0      # the gondola's health fraction when last seen
var _walk_t: Dictionary = {}      # pid -> when its walk was last printed
var _seated_errands: int = 0     # polls that found a seated bot still holding a flak errand


func _ready() -> void:
	ProfileSave.path = "user://_qa_flakbots%s_profile.json" % ("_sky" if sky else ("_agent" if agent else ""))
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_flakbots_settings.cfg"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["bot_ee_help"] = "off"
	GLSettings.values["bot_local_ai"] = false   # the scripted planner: no Ollama (bot mode would start `ollama serve` and leave it running)
	GameState.bot_count = 0 if agent else 3
	GameState.god_mode = true
	Campaign.reset()
	GLBus.purchase_made.connect(_on_purchase)
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)


func _note(s: String) -> void:
	print("[flakbots] " + s)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("[flakbots] %-92s %s" % [what, "ok" if ok else "FAIL"])


func _brain_of(pid: int) -> BotBrain:
	if _map.squad == null:
		return null
	for b: BotBrain in _map.squad.brains:
		if b.player.player_id == pid:
			return b
	var pb: BotBrain = _map.squad.player_bot
	return pb if pb != null and pb.player.player_id == pid else null


func _on_purchase(pid: int, item: StringName, cost: int) -> void:
	if not _who.has(pid):
		if String(item) == str(FlakLine.cfg().get("item_id", "flak_emplacement")):
			_buys.append({"pid": pid, "gun": "?", "cost": cost, "part": _part, "human": true})
		return
	_note("%s bought %s for %d (pocket %d)" % [_who[pid], String(item), cost, Economy.get_scrip(pid)])
	if String(item) != str(FlakLine.cfg().get("item_id", "flak_emplacement")):
		return
	_last_buy_t = _t
	var b: BotBrain = _brain_of(pid)
	var g: FlakEmplacement = b.task.get("node") as FlakEmplacement if b != null else null
	if g == null and b != null and b.mark != null:
		g = b.mark.order.get("node") as FlakEmplacement
	_buys.append({"pid": pid, "gun": g.spot_id if g != null else "?", "node": g, "cost": cost, "part": _part, "feet": b.player.global_position if b != null else Vector3.INF,
		"stand": b.task.get("stand", Vector3.INF) if b != null else Vector3.INF, "t": _t - _t_stage})
	_buy_t[pid] = _t - _t_stage
	# (the purchase is heard before the emplacement counts as bought: count the purchases)
	if _line != null and _all_t < 0.0 and (_line.bought_count() >= _line.guns.size() or _bot_buys(_part) >= _line.guns.size()):
		_all_t = _t - _t_stage


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree():
		return
	_t += delta
	match _stage:
		0:
			if _t > 3.0:   # literal-ok: the map and the squad are up
				_setup()
				if _stage == 3:
					return
				_stage = 2 if sky else 1
				_t_stage = _t
				if sky:
					_call_the_airship()
				Engine.time_scale = SPEED
		1:
			_hold_break()
			_poll()
			if (_bot_buys(1) >= (1 if agent else 2) and _t - _last_buy_t > 15.0) or _t - _t_stage > DUE_MAX_S:   # literal-ok: a little longer, for a second buy by one bot that should not come
				if agent:
					_judge_agent()
				else:
					_judge_due()
				_finish()
		2:
			_hold_break()
			_poll()
			_poll_sky()
			var since: float = _t - _t_stage
			if _outcome != "" or since > SKY_MAX_S or (_all_t < 0.0 and since > SKY_BUY_S):
				_judge_sky()
				_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	_stage = 3
	print("[flakbots] RESULT %s (%d failed)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _hold_break() -> void:
	if RoundManager.state != RoundManager.State.BREAK:
		RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0   # literal-ok: the break never ends
	_map.director.kill_all(true)


func _bot_buys(part: int) -> int:
	var n: int = 0
	for r: Variant in _buys:
		if int((r as Dictionary)["part"]) == part and not bool((r as Dictionary).get("human", false)):
			n += 1
	return n


## The map's second main navmesh (NavigationBreachOpen: on once both cellars are open, as they are here with every
## door bought) is walkable west of the grounds' fence in this branch, through the trees between the zombie pocket at
## (-20, 15.6) and the firebreak: the shortest way to the airfield then runs through the fence there instead of the
## gate at (-20, 30), BotLocomotion.cut_at_edge rightly cuts it, and a bot's errand to the airfield ends in "no way
## there". The first mesh (Navigation) takes the gate. The bake is another worker's fix in UPDATE 29 (the map is not
## regenerated here), so the smoke walks on the first mesh; `-- --as-loaded` leaves the map's own choice in place,
## for the run after that fix.
func _first_mesh_on() -> String:
	var first: NavigationRegion3D = _map.get_node_or_null("Navigation") as NavigationRegion3D
	var second: NavigationRegion3D = _map.get_node_or_null("NavigationBreachOpen") as NavigationRegion3D
	if first == null or second == null:
		return "the map has one main navmesh"
	if not second.enabled:
		return "on the first navmesh (the breach is shut)"
	if OS.get_cmdline_user_args().has("--as-loaded"):
		return "on the breach-open navmesh, as the map chose it (--as-loaded)"
	second.enabled = false
	first.enabled = true
	return "the breach is open and the map chose its second navmesh; the smoke puts the first back on (the second runs through the west fence at (-20, 15.6): see _first_mesh_on)"


## Where the squad starts in the two squad scenes: the lawn north of the Inn. From the map's spawn (the taproom) the
## shortest way west to the airfield runs across the open side of the ramp down to the well (WellStepsN: x 2.0 to
## 4.9, z -4.65 to -2.15, down to 1.3 m, no kerb; the baked navmesh joins the ramp to the ground beside it): a bot on
## an errand dropped 0.4 m onto the ramp at (2.4, -3.8), could not step up its side and gave the errand up ("stuck on
## the way", the shop rule's 60 s). That is the map's (the note's owner section), not the flak line's; `-- --from-spawn`
## starts in the taproom as the map does, for the run after the map's fix.
const START: Vector3 = Vector3(0.0, 0.0, -12.0)

func _move_squad() -> String:
	if agent or OS.get_cmdline_user_args().has("--from-spawn"):
		return "the map's spawn"
	var at: Vector3 = NavigationServer3D.map_get_closest_point(get_tree().root.get_world_3d().navigation_map, START)
	if Vector2(at.x - START.x, at.z - START.z).length() > 2.0:   # literal-ok: the navmesh has no ground there
		return "the map's spawn (no ground at %s)" % str(START)
	_map.player.global_position = at + Vector3.UP * 0.05   # literal-ok: a hair over the ground
	_map.player.velocity = Vector3.ZERO
	var moved: int = 0
	for b: BotBrain in _map.squad.brains:
		if not b.player.is_bot or b.is_player_bot:
			continue
		var lo: Object = b.loco as Object
		if lo != null and lo.has_method(&"teleport_near") and bool(lo.call(&"teleport_near", _map.player, 2)):
			moved += 1
		else:
			b.player.global_position = at + Vector3(1.5 * float(moved + 1), 0.05, 1.5)   # literal-ok: beside the human
			b.player.velocity = Vector3.ZERO
			moved += 1
	return "the lawn north of the Inn at %s, %d bots beside the human (the taproom's way west crosses the well's ramp: see START)" % [str(at.snapped(Vector3(0.1, 0.1, 0.1))), moved]


func _fill_pockets() -> void:
	for pid: Variant in _who.keys():
		Economy.grant_raw(int(pid), POCKET - Economy.get_scrip(int(pid)))


func _setup() -> void:
	_map.director.kill_all(true)
	_line = FlakLine.find(get_tree())
	var enc: TotenvogelEncounter = TotenvogelEncounter.find(get_tree())
	if _line == null or enc == null:
		_check(false, "Map 0 has the flak line and the airship")
		_finish()
		return
	_enc = enc
	var opened: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		if n is BuyDoor and not (n as BuyDoor).is_open:
			(n as BuyDoor).open(1)
			opened += 1
	var mesh: String = _first_mesh_on()
	var start: String = _move_squad()
	# the airship is due: the jet has flown, the round is the one before its visit
	var sch: Dictionary = TotenvogelRules.sec("schedule", enc.cfg)
	GameState.set_flag(StringName(str(sch.get("need_flag", "ho229_flown"))), true)
	RoundManager.debug_set_round(enc.next_round - 1)
	RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0   # literal-ok: the break never ends
	if agent:
		var pb: PlayerBot = PlayerBot.of(get_tree())
		var on: bool = pb != null and pb.set_on(true, "smoke")
		_check(on and _map.squad != null and _map.squad.player_bot != null, "bot mode is on: the agent plays the human's own body")
		if not on or _map.squad == null or _map.squad.player_bot == null:
			_finish()
			return
		_who[_map.player.player_id] = "the agent"
		Economy.grant_raw(_map.player.player_id, -Economy.get_scrip(_map.player.player_id))
		_fill_pockets()
		_map.squad.player_bot.on_round_started()
	else:
		for b: BotBrain in _map.squad.brains:
			if b.player.is_bot and not b.player.is_companion and not b.is_player_bot:
				_who[b.player.player_id] = Net.display_name(b.player.player_id)
		_fill_pockets()
		Economy.grant_raw(1, -Economy.get_scrip(1))   # the human holds nothing and buys nothing
		for b2: BotBrain in _map.squad.brains:
			b2.on_round_started()
	var st: Dictionary = BotFlak.ship_state(get_tree())
	_note("set up: round %d (the airship's next visit: round %d), %d doors opened, bots %s with %d Scrip each, the human at %s" % [RoundManager.current_round, enc.next_round, opened,
		str(_who.values()), POCKET, str(_map.player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
	_note("  the walk: %s" % mesh)
	_note("  the start: %s" % start)
	if not agent:
		_check(_who.size() == 3, "three squad bots are in the match (%d)" % _who.size())
	if not sky:
		_check(bool(st["due"]) and not bool(st["here"]), "the airship is due and not here (%s)" % str(st))
	_check(_line.bought_count() == 0 and _line.guns.size() == 3, "three emplacements, none crewed")
	for g: FlakEmplacement in _line.guns:
		var b3: BotBrain = _brain_of(int(_who.keys()[0]))
		_note("  %s at %s: %.0f m from the squad; the shop rule's spot for a bot: %s" % [g.spot_id, str(g.global_position.snapped(Vector3(0.1, 0.1, 0.1))),
			Vector2(g.global_position.x - b3.player.global_position.x, g.global_position.z - b3.player.global_position.z).length(), str(b3.shop_stand(g).snapped(Vector3(0.1, 0.1, 0.1)))])


func _poll() -> void:
	if _t - _poll_t < 0.5:   # literal-ok: twice a second
		return
	_poll_t = _t
	for pid: Variant in _who.keys():
		var b: BotBrain = _brain_of(int(pid))
		if b == null:
			continue
		if b.last_give_up != "" and str(_gave_up.get(pid, "")) != b.last_give_up:
			_gave_up[pid] = b.last_give_up
			_give_ups.append("%s %s" % [_who[pid], b.last_give_up])
			_note("%s at %s: %s" % [_who[pid], str(b.player.global_position.snapped(Vector3(0.1, 0.1, 0.1))), b.last_give_up])
		var on_flak: bool = str(b.task.get("kind", "")) == BotFlak.KIND
		var me: Vector3 = b.player.global_position
		if on_flak and b.player.carry != null:
			_seated_errands += 1
		if on_flak and _t - float(_walk_t.get(pid, -99.0)) > 4.0:   # literal-ok: the walk, a line every 4 s
			_walk_t[pid] = _t
			var path: PackedVector3Array = b.loco.debug_path()
			_note("  t=%3.0f %s walks to '%s': at %s, %d corners left%s, speed %.1f%s" % [_t - _t_stage, _who[pid], (b.task["node"] as FlakEmplacement).spot_id, str(me.snapped(Vector3(0.1, 0.1, 0.1))),
				path.size() - 1, (", next %s" % str(path[1].snapped(Vector3(0.1, 0.1, 0.1)))) if path.size() > 1 else "", b.player.horizontal_speed(), ", no way" if b.loco.no_way() else ""])
		var tr: Dictionary = _track.get(pid, {})
		var st: Vector3 = b.task.get("stand", Vector3.INF)
		var at_stand: bool = st != Vector3.INF and Vector2(st.x - me.x, st.z - me.z).length() < 1.2   # literal-ok: at its spot (holding Use)
		if not on_flak or at_stand or tr.is_empty() or (tr["at"] as Vector3).distance_to(me) > STUCK_M:
			_track[pid] = {"at": me, "since": _t, "said": false}
		elif _t - float(tr["since"]) > STUCK_S and not bool(tr.get("said", false)):
			tr["said"] = true
			_stuck.append("%s at %s for %.0f s (errand: %s)" % [_who[pid], str(me.snapped(Vector3(0.1, 0.1, 0.1))), _t - float(tr["since"]), str(b.task.get("label", ""))])
			_note("STUCK %s" % _stuck[_stuck.size() - 1])
	if _t - _diag_t > 15.0:   # literal-ok: a status line now and then
		_diag_t = _t
		for pid2: Variant in _who.keys():
			var b2: BotBrain = _brain_of(int(pid2))
			var best: Dictionary = b2.economy.best(b2.squad.time()).get("buy", {})
			_note("t=%3.0f %s: action %s, errand '%s' (%s), at %s, pocket %d, best buy '%s' %.2f, pressure %.2f" % [_t - _t_stage, _who[pid2], b2.action, str(b2.task.get("label", "")),
				str(b2.task.get("state", "")), str(b2.player.global_position.snapped(Vector3(0.1, 0.1, 0.1))), Economy.get_scrip(int(pid2)), str(best.get("label", "")), float(best.get("value", 0.0)),
				b2.perception.pressure if b2.perception != null else 0.0])


## Each buy of `part`: paid by a bot from the ground, outside the ring, at the price board.
func _judge_buys(part: int) -> void:
	var m: Dictionary = FlakLine.sec("model")
	var ring: float = float(m.get("ring_r_m", 2.6)) + float(m.get("bag_w_m", 0.45))
	var reach: Dictionary = BotBrain.shop_reach_cfg()
	for r: Variant in _buys:
		var d: Dictionary = r
		if int(d["part"]) != part:
			continue
		if bool(d.get("human", false)):
			_check(false, "nobody but a bot buys (pid %d did)" % int(d["pid"]))
			continue
		var g: FlakEmplacement = d.get("node") as FlakEmplacement
		if g == null:
			_check(false, "%s's purchase names its emplacement" % _who[d["pid"]])
			continue
		var feet: Vector3 = d["feet"]
		var from_mid: float = Vector2(feet.x - g.global_position.x, feet.z - g.global_position.z).length()
		var up: Vector3 = BotBrain.use_point(g)
		var to_board: float = Vector2(feet.x - up.x, feet.z - up.z).length()
		_check(absf(feet.y - g.global_position.y) < 0.5 and from_mid > ring - 0.1 and to_board <= float(reach.get("stand_max_flat_m", 2.0)) + 1.0,   # literal-ok: the walk's own arrival tolerance on top
			"%s crewed '%s' after %.0f s from the ground at its board (feet %.2f m over its ground, %.1f m from the middle, %.1f m from the board), paid %d" % [_who[d["pid"]],
			g.spot_id, float(d["t"]), feet.y - g.global_position.y, from_mid, to_board, int(d["cost"])])


func _judge_due() -> void:
	_note("part 1 over after %.0f s: %d crewed (%s)" % [_t - _t_stage, _line.bought_count(), str(_buys.map(func(x: Dictionary) -> String: return "%s by %s" % [str(x["gun"]), str(_who.get(x["pid"], x["pid"]))]))])
	_check(_bot_buys(1) >= 2, "the airship due: the bots crew at least two emplacements (%d)" % _bot_buys(1))
	_judge_buys(1)
	var buyers: Dictionary = {}
	var twice: bool = false
	for r: Variant in _buys:
		if buyers.has((r as Dictionary)["pid"]):
			twice = true
		buyers[(r as Dictionary)["pid"]] = true
	_check(not twice, "no bot buys two while the airship is only due (per_bot %d)" % int(BotFlak.cfg().get("per_bot", 1)))
	_check(_stuck.is_empty(), "no bot stood still on the way (%s)" % ("none" if _stuck.is_empty() else "; ".join(_stuck)))
	var flak_give_ups: PackedStringArray = []
	for s: String in _give_ups:
		if s.contains("flak"):
			flak_give_ups.append(s)
	_check(flak_give_ups.is_empty(), "no bot gave an emplacement up (%s)" % ("none" if flak_give_ups.is_empty() else "; ".join(flak_give_ups)))
	for pid: Variant in _who.keys():
		_note("  %s: pocket %d, crewed %d" % [_who[pid], Economy.get_scrip(int(pid)), BotFlak.bought_by(_line, int(pid))])


## The agent scene: the bot-mode agent crews the nearest emplacement while the airship is due.
func _judge_agent() -> void:
	_note("the agent's run over after %.0f s: %d crewed (%s)" % [_t - _t_stage, _line.bought_count(), str(_buys.map(func(x: Dictionary) -> String: return "%s by %s" % [str(x["gun"]), str(_who.get(x["pid"], x["pid"]))]))])
	var near: FlakEmplacement = null
	for g: FlakEmplacement in _line.guns:
		if near == null or g.global_position.distance_to(_map.player.global_position) < near.global_position.distance_to(_map.player.global_position):
			near = g
	_check(_bot_buys(1) == 1 and _buys.size() == 1, "the airship due: the bot-mode agent crews one emplacement (%d)" % _bot_buys(1))
	_check(_buys.size() >= 1 and str((_buys[0] as Dictionary)["gun"]) == "inn", "it is the Inn's (%s)" % (str((_buys[0] as Dictionary)["gun"]) if _buys.size() >= 1 else "none"))
	_judge_buys(1)
	_check(_stuck.is_empty(), "the agent did not stand still on the way (%s)" % ("none" if _stuck.is_empty() else "; ".join(_stuck)))
	var flak_give_ups: PackedStringArray = []
	for s: String in _give_ups:
		if s.contains("flak"):
			flak_give_ups.append(s)
	_check(flak_give_ups.is_empty(), "the agent gave no emplacement up (%s)" % ("none" if flak_give_ups.is_empty() else "; ".join(flak_give_ups)))
	_note("  the agent: pocket %d, now nearest to '%s'" % [Economy.get_scrip(_map.player.player_id), near.spot_id if near != null else "-"])


## The sky scene: the airship comes now. Nothing is bought, nobody human buys or sits anywhere.
func _call_the_airship() -> void:
	_part = 2
	var enc: TotenvogelEncounter = TotenvogelEncounter.dev_start(get_tree())
	_check(enc != null and _line.bought_count() == 0, "the airship is called with nothing bought (%d stations, the human on none)" % (enc.stations.size() if enc != null else 0))
	_note("  the squad stands at %s with %d Scrip each; here_range_m %.0f" % [str(_map.player.global_position.snapped(Vector3(0.1, 0.1, 0.1))), POCKET,
		float(BotFlak.cfg().get("here_range_m", 0.0))])


## The sky scene's own watch: who is seated and when, the ship's phases and its end.
func _poll_sky() -> void:
	var since: float = _t - _t_stage
	for pid: Variant in _who.keys():
		var b: BotBrain = _brain_of(int(pid))
		if b != null and b.player.carry != null and not _seat_t.has(pid):
			_seat_t[pid] = since
			_note("t=%3.0f a station seats %s (pocket %d, crewed %d)" % [since, _who[pid], Economy.get_scrip(int(pid)), BotFlak.bought_by(_line, int(pid))])
	var ship: TotenvogelShip = _enc.ship as TotenvogelShip if _enc != null and _enc.ship != null and is_instance_valid(_enc.ship) else null
	if ship == null:
		if _ship_seen and _outcome == "":
			_outcome = "gone"
			_outcome_t = since
		return
	_ship_seen = true
	if not _phase_t.has(ship.phase):
		_phase_t[ship.phase] = since
		_note("t=%3.0f the airship: phase %d" % [since, ship.phase])
	for q: TotenvogelPart in ship.parts:
		if q.kind == &"gondola":
			_ship_left = 0.0 if q.dead else q.hp_fraction()
	if _outcome == "" and ship.phase >= TotenvogelRules.DOWN:
		_outcome = "down in the air" if ship.air_kill else "landed"
		_outcome_t = since
	elif _outcome == "" and ship.departing:
		_outcome = "left"
		_outcome_t = since


func _judge_sky() -> void:
	var since: float = _t - _t_stage
	var times: PackedStringArray = []
	for r: Variant in _buys:
		var d: Dictionary = r
		if not bool(d.get("human", false)):
			times.append("%s by %s at %.0f s" % [str(d["gun"]), str(_who.get(d["pid"], d["pid"])), float(d["t"])])
	_note("the sky run over after %.0f s: %d of %d crewed (%s)" % [since, _line.bought_count(), _line.guns.size(), "; ".join(times)])
	_check(_line.bought_count() == _line.guns.size() and _bot_buys(2) == _line.guns.size(), "the airship in the sky: the bots crew all three emplacements during the visit (%d; the third at %.0f s)" % [_bot_buys(2), _all_t])
	_judge_buys(2)
	_check(_stuck.is_empty(), "no bot stood still on the way (%s)" % ("none" if _stuck.is_empty() else "; ".join(_stuck)))
	var flak_give_ups: PackedStringArray = []
	for s: String in _give_ups:
		if s.contains("flak"):
			flak_give_ups.append(s)
	_check(flak_give_ups.is_empty(), "no bot gave an emplacement up (%s)" % ("none" if flak_give_ups.is_empty() else "; ".join(flak_give_ups)))
	# a station takes a bot only after it has crewed one (or could not)
	var early: PackedStringArray = []
	var seats: PackedStringArray = []
	for pid: Variant in _who.keys():
		if _seat_t.has(pid):
			seats.append("%s at %.0f s" % [_who[pid], float(_seat_t[pid])])
			if (not _buy_t.has(pid) or float(_seat_t[pid]) < float(_buy_t[pid])) and not _gave_up.has(pid):
				early.append(str(_who[pid]))   # (a bot that gave its errand up cannot start one: the stations take it, as the rule says)
	_check(early.is_empty(), "no station seats a bot before it has crewed its emplacement (%s)" % ("none" if early.is_empty() else ", ".join(early)))
	_note("  first seated: %s" % (", ".join(seats) if not seats.is_empty() else "nobody"))
	_check(_seat_t.size() == _who.size(), "then the stations seat whoever is left: every bot was seated after its purchase (%d of %d)" % [_seat_t.size(), _who.size()])
	_check(_seated_errands <= 1, "a seated bot keeps no errand to an emplacement (polls with one: %d)" % _seated_errands)
	var ph: PackedStringArray = []
	for k: Variant in _phase_t.keys():
		ph.append("%d at %.0f s" % [int(k), float(_phase_t[k])])
	_note("  the airship: %s at %.0f s after the siren; phases %s; the gondola at %.0f %% when last seen" % [_outcome if _outcome != "" else "still up", _outcome_t if _outcome != "" else since,
		", ".join(ph), _ship_left * 100.0])
	if _all_t >= 0.0:
		_check(_outcome != "", "the visit comes to its end within %.0f s (%s)" % [SKY_MAX_S, _outcome if _outcome != "" else "it did not"])
	else:
		_note("  (stopped %.0f s after the siren: not every emplacement was crewed, the visit's end was not waited for)" % since)
	for pid2: Variant in _who.keys():
		_note("  %s: pocket %d, crewed %d this match" % [_who[pid2], Economy.get_scrip(int(pid2)), BotFlak.bought_by(_line, int(pid2))])
