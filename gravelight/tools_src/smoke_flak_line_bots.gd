extends Node
## T-394 headless smoke: the squad bots crew the flak line on Map 0 (BotFlak). Silent, solo, a god-mode human who
## buys nothing, three bots with 6,000 Scrip each, every door open, a held break (the rule under test is what they
## buy and how they walk there, not the fight on the way).
##   part 1, the airship DUE: the jet has flown and the round is the one before its visit. At least two emplacements
##           are crewed, each by a different bot (per_bot 1), each paid from a spot on the ground outside the ring
##           and at its price board; no bot stands still on the way, none gives an emplacement up.
##   part 2, the airship IN THE SKY: the squad stands on the airfield, 6,000 each again, the human takes the free
##           flak gun. The airship's stations seat squad bots 5 s into a visit (their own rule); the bot no seat
##           holds crews the last emplacement (per_bot does not count with the ship in the sky), and no seated bot
##           keeps an errand to one.
## Prints "[flakbots] ..." and "[flakbots] RESULT PASS/FAIL"; exit code 0/1.
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_flak_line_bots.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const POCKET: int = 6000          # literal-ok: the brief's pocket for every bot
const DUE_MAX_S: float = 240.0    # literal-ok: game seconds part 1 may take
const SKY_MAX_S: float = 240.0    # literal-ok: and part 2
const STUCK_S: float = 12.0       # literal-ok: a bot on a flak errand that has not moved for this long is stuck
const STUCK_M: float = 0.8        # literal-ok: "not moved"
const SPEED: float = 4.0          # literal-ok: the run's time scale

var _map: MapRoot
var _line: FlakLine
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
var _sky_gun: FlakEmplacement = null   # part 2: the emplacement the squad stands by
var _walk_t: Dictionary = {}      # pid -> when its walk was last printed
var _seated_errands: int = 0     # polls that found a seated bot still holding a flak errand


func _ready() -> void:
	ProfileSave.path = "user://_qa_flakbots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_flakbots_settings.cfg"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["bot_ee_help"] = "off"
	GameState.bot_count = 3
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
	for b: BotBrain in _map.squad.brains:
		if b.player.player_id == pid:
			return b
	return null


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


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree():
		return
	_t += delta
	match _stage:
		0:
			if _t > 3.0:   # literal-ok: the map and the squad are up
				_setup()
				_stage = 1
				_t_stage = _t
				Engine.time_scale = SPEED
		1:
			_hold_break()
			_poll()
			if (_bot_buys(1) >= 2 and _t - _last_buy_t > 15.0) or _t - _t_stage > DUE_MAX_S:   # literal-ok: a little longer, for a second buy by one bot that should not come
				_judge_due()
				_to_the_airfield()
				_stage = 2
				_t_stage = _t
		2:
			_hold_break()
			_poll()
			if _sky_gun == null or (_sky_gun.bought and _t - _last_buy_t > 5.0) or _t - _t_stage > SKY_MAX_S:   # literal-ok: a little longer, to see the seated bots keep no errand
				Engine.time_scale = 1.0
				_judge_sky()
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


func _fill_pockets() -> void:
	for pid: Variant in _who.keys():
		Economy.grant_raw(int(pid), POCKET - Economy.get_scrip(int(pid)))


func _setup() -> void:
	_map.director.kill_all(true)
	_line = FlakLine.find(get_tree())
	var enc: TotenvogelEncounter = TotenvogelEncounter.find(get_tree())
	if _line == null or enc == null:
		_check(false, "Map 0 has the flak line and the airship")
		print("[flakbots] RESULT FAIL (%d failed)" % _fails)
		get_tree().quit(1)
		return
	var opened: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		if n is BuyDoor and not (n as BuyDoor).is_open:
			(n as BuyDoor).open(1)
			opened += 1
	# the airship is due: the jet has flown, the round is the one before its visit
	var sch: Dictionary = TotenvogelRules.sec("schedule", enc.cfg)
	GameState.set_flag(StringName(str(sch.get("need_flag", "ho229_flown"))), true)
	RoundManager.debug_set_round(enc.next_round - 1)
	RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0   # literal-ok: the break never ends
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
	_check(_who.size() == 3, "three squad bots are in the match (%d)" % _who.size())
	_check(bool(st["due"]) and not bool(st["here"]), "the airship is due and not here (%s)" % str(st))
	_check(_line.bought_count() == 0 and _line.guns.size() == 3, "three emplacements, none crewed")
	for g: FlakEmplacement in _line.guns:
		var b3: BotBrain = _map.squad.brains[0]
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


## Part 2: the squad stands on the airfield, the airship comes.
func _to_the_airfield() -> void:
	_part = 2
	_stuck.clear()
	var left: Array[FlakEmplacement] = _line.unbought()
	if left.is_empty():
		_note("part 2: nothing is left to crew")
		return
	var g: FlakEmplacement = left[0]
	_sky_gun = g
	var nav: RID = get_tree().root.get_world_3d().navigation_map
	var here_m: float = float(BotFlak.cfg().get("here_range_m", 160.0))
	var base: Vector3 = g.global_position + (_map.player.global_position - g.global_position).normalized() * here_m * 0.5   # literal-ok: half its reach away, toward the map's middle
	var i: int = 0
	for p: Player in [_map.player] + _map.squad.brains.map(func(b: BotBrain) -> Player: return b.player):
		var spot: Vector3 = NavigationServer3D.map_get_closest_point(nav, base + Vector3(float(i) * 1.5, 0.0, 0.0))   # literal-ok: a body apart
		p.global_position = spot + Vector3.UP * 0.1   # literal-ok: clear of the ground
		p.velocity = Vector3.ZERO
		i += 1
	_fill_pockets()
	var enc: TotenvogelEncounter = TotenvogelEncounter.dev_start(get_tree())
	var on_gun: bool = false
	for s: Variant in (enc.stations if enc != null else []):
		if s is TotenvogelStation and (s as TotenvogelStation).kind == &"flak":
			(s as TotenvogelStation).man(_map.player.player_id)
			on_gun = (s as TotenvogelStation).operator_id == _map.player.player_id
	_check(on_gun, "part 2: the airship is called and the human sits at the free flak gun (%d stations)" % (enc.stations.size() if enc != null else 0))
	_note("part 2: the squad stands %.0f m from '%s', %d Scrip each again" % [Vector2(base.x - g.global_position.x, base.z - g.global_position.z).length(), g.spot_id, POCKET])


func _judge_sky() -> void:
	var st: Dictionary = BotFlak.ship_state(get_tree())
	_note("part 2 over after %.0f s: %d of %d crewed; the airship %s" % [_t - _t_stage, _line.bought_count(), _line.guns.size(), str(st)])
	_check(_sky_gun != null and _sky_gun.bought and _bot_buys(2) >= 1, "the airship in the sky: a bot no seat holds crews '%s' (%d of %d on the line)" % [_sky_gun.spot_id if _sky_gun != null else "-", _line.bought_count(), _line.guns.size()])
	for r: Variant in _buys:
		if int((r as Dictionary)["part"]) == 2 and not bool((r as Dictionary).get("human", false)):
			_note("  it was %s, who had crewed %d before (per_bot %d)" % [_who[(r as Dictionary)["pid"]], BotFlak.bought_by(_line, int((r as Dictionary)["pid"])) - 1, int(BotFlak.cfg().get("per_bot", 1))])
	_judge_buys(2)
	_check(_stuck.is_empty(), "no bot stood still on the way (%s)" % ("none" if _stuck.is_empty() else "; ".join(_stuck)))
	var seated: PackedStringArray = []
	for pid0: Variant in _who.keys():
		var b0: BotBrain = _brain_of(int(pid0))
		if b0 != null and b0.player.carry != null:
			seated.append(str(_who[pid0]))
	_check(_seated_errands <= 1, "a bot the airship's stations seat keeps no errand to an emplacement (seated: %s; polls with one: %d)" % [", ".join(seated), _seated_errands])
	for pid: Variant in _who.keys():
		_note("  %s: pocket %d, crewed %d this match" % [_who[pid], Economy.get_scrip(int(pid)), BotFlak.bought_by(_line, int(pid))])
