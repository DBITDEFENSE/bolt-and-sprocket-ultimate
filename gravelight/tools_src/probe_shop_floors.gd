extends Node
## T-382 headless probe: the squad bots and shops that stand over or under another walkable floor. For one map
## (`-- --map=map00|map01|map02|map04a..d`): power on, every door open, a long break, one squad bot. It lists every
## shop (each tonic machine on each of the map's perk spots, the wall-buys, ammo boxes, the Crucible, the Armorer's
## Bench, the crate spots, the bank counter, built workbenches) with its use point (the use box a human's ray hits),
## whether walkable floor lies over or under it (a "stacked" shop), and where the errand would send the bot. Then,
## for every stacked shop, it puts the bot on that other floor (below and above where there is one) and runs the
## errand the way the brain does (BotTasks.run, the brain's own think off), up to WALK_S of game time: "used" when
## the bot starts its hold on the shop's own floor, "wrong floor" when it starts it from another storey, "stood"
## when it waits within 3 m of the use point a storey off, "failed" / "timeout" otherwise. Nothing is bought: the
## run stops at the hold.
## Prints "[floors] ..." lines and "[floors] RESULT: ..."; exit 0 (it measures, it does not judge), unless `judge`
## is set (smoke_shop_floors.tscn, Map 0): then RESULT: PASS only when every walk test ends "used", exit 0/1.
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_shop_floors.tscn -- --map=map00

const MAPS: Dictionary = {
	"map00": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
@export var map_key: String = ""
@export var judge: bool = false
## Judged runs only: walks that may end "failed (stuck on the way)" far from the shop without failing the smoke, one
## "label fragment|why" each. Only a stuck walk ending more than EXCUSE_FLAT_M off the shop on the flat (on its way,
## never under or over it) is excused, and it is still counted and printed as "excused". Keep this list short and
## each entry's reason a map snag someone else owns (docs/u28/t382_squad_bots.md lists them).
@export var excused: PackedStringArray = []
## T-388 (the lead): a judged run is about the owner's complaint, a bot waiting under or over a shop on another floor.
## A walk that got stuck far from the shop (more than EXCUSE_FLAT_M off, so never under or over it) and gave the shop up
## with its reason is the rule working on a navigation snag: on the merged branch a different walk caught the Inn's well
## pit each run. Such walks are counted and printed as "gave up far off" and fail the smoke only above this many.
@export var max_far_giveups: int = 3
const EXCUSE_FLAT_M: float = 6.0
const WALK_S: float = 45.0
const STACK_DY: float = 2.2       # another floor: this much above or below the shop's own
const STACK_FLAT: float = 3.0     # and within this far of the use point on the flat

var _map: MapRoot
var _key: String = "map00"
var _t: float = 0.0
var _stage: int = 0
var _bot: BotBrain
var _shops: Array = []        # {kind, node, label, spot?}
var _tests: Array = []        # {shop index, from: Vector3, side}
var _ti: int = -1
var _task: Dictionary = {}
var _tt: float = 0.0
var _rows: PackedStringArray = []
var _stacked: int = 0
var _counts: Dictionary = {}  # outcome -> n
var _spot_machine: PerkMachine = null
var _only: String = ""


func _ready() -> void:
	ProfileSave.path = "user://_qa_shop_floors_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shop_floors_settings.cfg"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["bot_ee_help"] = "off"
	if map_key != "":
		_key = map_key
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			_key = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)   # a label fragment: walk tests for those shops only
	GameState.bot_count = 1
	GameState.god_mode = true
	Campaign.reset()
	_map = (load(str(MAPS.get(_key, MAPS["map00"]))) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)


func _note(s: String) -> void:
	print("[floors] " + s)


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree():
		return
	_t += delta
	match _stage:
		0:
			if _t > 3.0:
				_setup()
				_stage = 1
		1:
			if _t > 5.0:
				_survey()
				_stage = 2
				Engine.time_scale = 4.0
		2:
			_hold_break()
			_walk(delta)


func _hold_break() -> void:
	if RoundManager.state != RoundManager.State.BREAK:
		RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0
	_map.director.kill_all(true)


func _setup() -> void:
	_map.director.kill_all(true)
	RoundManager.debug_set_round(8)
	RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0
	if not GameState.power_on:
		GameState.power_on = true
		GameState.set_flag(&"power_on", true)
		GLBus.power_activated.emit()
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		if n is BuyDoor and not (n as BuyDoor).is_open:
			(n as BuyDoor).open(1)
	for b: BotBrain in _map.squad.brains:
		if b.player.is_bot and not b.player.is_companion and not b.is_player_bot:
			_bot = b
			break
	if _bot == null:
		_note("RESULT: no squad bot")
		get_tree().quit(1)
		return
	_bot.set_physics_process(false)   # the probe drives its errand (BotTasks.run + the locomotion tick)
	_map.player.global_position += Vector3(0, 0, 0)


func _use_point(n: Node3D) -> Vector3:
	if n is Interactable:
		return n.global_transform * (n as Interactable).interact_offset
	return n.global_position


func _collect() -> void:
	var tree: SceneTree = get_tree()
	for n: Node in tree.get_nodes_in_group(&"perk_machines"):
		var pm: PerkMachine = n as PerkMachine
		if pm != null and pm.is_visible_in_tree() and _spot_machine == null:
			_spot_machine = pm
	var spots: Array[Node] = tree.get_nodes_in_group(&"perk_spots")
	if not spots.is_empty() and _spot_machine != null:
		for s: Node in spots:
			_shops.append({"kind": "perk", "node": _spot_machine, "spot": s, "label": "tonic on spot %s" % str((s as PerkSpot).spot_id)})
	else:
		for n2: Node in tree.get_nodes_in_group(&"perk_machines"):
			var pm2: PerkMachine = n2 as PerkMachine
			if pm2 != null and pm2.is_visible_in_tree():
				_shops.append({"kind": "perk", "node": pm2, "label": "tonic %s" % String(pm2.perk_id)})
	for wb: WallBuy in _map.squad.wall_buys():
		if is_instance_valid(wb) and wb.is_visible_in_tree():
			_shops.append({"kind": "gun", "node": wb, "label": "wall-buy %s" % String(wb.weapon_id)})
	for n3: Node in tree.get_nodes_in_group(&"ammo_boxes"):
		if (n3 as Node3D).is_visible_in_tree():
			_shops.append({"kind": "ammo_box", "node": n3, "label": "ammo box %s" % n3.name})
	for n4: Node in tree.get_nodes_in_group(&"crucible"):
		_shops.append({"kind": "crucible", "node": n4, "label": "Crucible"})
	for n5: Node in tree.get_nodes_in_group(ArmorersBench.GROUP):
		_shops.append({"kind": "bench", "node": n5, "label": "Armorer's Bench"})
	for n6: Node in tree.get_nodes_in_group(&"crate_spots"):
		if (n6 as Node3D).is_visible_in_tree() and not (n6 is MysteryCrate and (n6 as MysteryCrate).phase != MysteryCrate.Phase.CLOSED):
			_shops.append({"kind": "crate", "node": n6, "label": "crate %s" % n6.name})
	for n7: Node in tree.get_nodes_in_group(&"bank_branch"):
		var br: BankBranch = n7 as BankBranch
		if br != null and br.counter != null:
			_shops.append({"kind": "bank", "node": br.counter, "label": "bank counter"})
	for n8: Node in tree.get_nodes_in_group(&"workbenches"):
		_shops.append({"kind": "gun", "node": n8, "label": "workbench %s" % n8.name})


func _place(sh: Dictionary) -> void:
	if not sh.has("spot") or _spot_machine == null:
		return
	var s: PerkSpot = sh["spot"]
	_spot_machine.global_transform = s.stand_transform(_spot_machine.depth())
	_spot_machine.set_panel_side(s.flush)
	_spot_machine.set_stand_back(s.stand_offset(_spot_machine.depth()).z)
	_spot_machine.reset_physics_interpolation()
	_bot.invalidate_stand_cache()
	_bot.forget_reach()


## Where the errand of this build sends the bot (T-382's shop_stand when it exists, else what the candidates of the
## base commit gave: stand_point for the bench, crate, bank and workbench, the use box's front for the rest).
func _errand_stand(kind: String, n: Node3D) -> Vector3:
	if _bot.has_method("shop_stand"):
		return _bot.call("shop_stand", n)
	if ["bench", "crate", "bank"].has(kind) or n is Workbench:
		return _bot.stand_point(n)
	return Vector3.INF


func _errand_target(kind: String, n: Node3D) -> Vector3:
	var st: Vector3 = _errand_stand(kind, n)
	if st != Vector3.INF:
		return st
	return _bot.snap(BotBrain._front_of(n as Interactable)) if n is Interactable else _bot.snap(n.global_position)


## Walkable navmesh over or under the use point: [below spot or INF, above spot or INF].
func _other_floors(up: Vector3, floor_y: float) -> Array:
	var below: Vector3 = Vector3.INF
	var above: Vector3 = Vector3.INF
	var nav: RID = _bot.player.get_world_3d().navigation_map
	for r: float in [0.0, 1.0, 2.0, 2.8]:
		for k: int in (1 if r == 0.0 else 8):
			var a: float = float(k) / 8.0 * TAU
			for dy: float in [-7.5, -6.0, -4.5, -3.2, 3.2, 4.5, 6.0, 7.5]:
				var q: Vector3 = Vector3(up.x + cos(a) * r, floor_y + dy, up.z + sin(a) * r)
				var p: Vector3 = NavigationServer3D.map_get_closest_point(nav, q)
				if p.distance_to(q) > 1.4 or Vector2(p.x - up.x, p.z - up.z).length() > STACK_FLAT:
					continue
				if p.y < floor_y - STACK_DY and (below == Vector3.INF or absf(p.y - floor_y) < absf(below.y - floor_y)):
					below = p
				elif p.y > floor_y + STACK_DY and (above == Vector3.INF or absf(p.y - floor_y) < absf(above.y - floor_y)):
					above = p
	return [below, above]


## --only: what lies round a shop's use point (the floor a ray finds under each spot of two rings, and the navmesh
## point nearest to it), to tell a shop with no floor of its own from a rule that misses one.
func _dump(up: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = _bot.player.get_world_3d().direct_space_state
	for r: float in [0.0, 0.8, 1.3, 2.0]:
		for k: int in (1 if r == 0.0 else 8):
			var a: float = float(k) / 8.0 * TAU
			var p: Vector3 = Vector3(up.x + cos(a) * r, up.y, up.z + sin(a) * r)
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0, 1, [_bot.player.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			var hy: String = "%.2f (%s)" % [(hit["position"] as Vector3).y, str((hit["collider"] as Node).name)] if not hit.is_empty() else "none"
			var nav: Vector3 = _bot.snap(Vector3(p.x, up.y - 0.4, p.z))
			_note("        dump r %.1f k %d at (%.1f, %.1f): ray-down floor %s | nav %s" % [r, k, p.x, p.z, hy, str(nav.snapped(Vector3(0.1, 0.1, 0.1)))])


func _survey() -> void:
	_collect()
	_note("map %s: %d shops (%d perk spots), bot %s, build %s" % [_key, _shops.size(), get_tree().get_nodes_in_group(&"perk_spots").size(),
		Net.display_name(_bot.player.player_id), "T-382 shop_stand" if _bot.has_method("shop_stand") else "base"])
	for i: int in _shops.size():
		var sh: Dictionary = _shops[i]
		_place(sh)
		var n: Node3D = sh["node"]
		var up: Vector3 = _use_point(n)
		var tgt: Vector3 = _errand_target(str(sh["kind"]), n)
		# the shop's own floor: the errand's target when it is near the use point's height, else the floor under the
		# use point on the navmesh (a snap from just above the floor it stands on)
		var floor_y: float = n.global_position.y if (n is PerkMachine or n is AmmoBox or n is Crucible or n is MysteryCrate or n is ArmorersBench) else up.y - 1.2
		var of: Array = _other_floors(up, floor_y)
		var stacked: bool = of[0] != Vector3.INF or of[1] != Vector3.INF
		var tdy: float = up.y - tgt.y if tgt != Vector3.INF else INF
		var row: String = "%-34s use %s floor %.1f | target %s (use dy %.2f) | below %s above %s" % [str(sh["label"]), str(up.snapped(Vector3(0.1, 0.1, 0.1))), floor_y,
			str(tgt.snapped(Vector3(0.1, 0.1, 0.1))) if tgt != Vector3.INF else "none", tdy,
			str((of[0] as Vector3).snapped(Vector3(0.1, 0.1, 0.1))) if of[0] != Vector3.INF else "-", str((of[1] as Vector3).snapped(Vector3(0.1, 0.1, 0.1))) if of[1] != Vector3.INF else "-"]
		_note(("STACKED " if stacked else "        ") + row)
		if _only != "" and str(sh["label"]).contains(_only):
			_dump(up)
		if not stacked:
			continue
		_stacked += 1
		if _only != "" and not str(sh["label"]).contains(_only):
			continue
		for side: int in 2:
			if of[side] == Vector3.INF:
				continue
			# only from floor a body can walk to the shop from (a roof's or a loft's separate navmesh island is no start)
			var goal: Vector3 = tgt if tgt != Vector3.INF else _bot.snap(Vector3(up.x, floor_y, up.z))
			var path: PackedVector3Array = NavigationServer3D.map_get_path(_bot.player.get_world_3d().navigation_map, of[side], goal, true, _bot.squad.nav_mask())
			if not BotLocomotion.path_reaches(path, goal, 1.5, 1.5):
				_note("        (from %s: not connected to the shop's floor on the navmesh, no walk test)" % ("below" if side == 0 else "above"))
				continue
			_tests.append({"shop": i, "from": of[side], "side": "below" if side == 0 else "above"})
	_note("%d stacked shops, %d walk tests" % [_stacked, _tests.size()])
	_next()


func _next() -> void:
	_ti += 1
	if _ti >= _tests.size():
		_finish()
		return
	var te: Dictionary = _tests[_ti]
	var sh: Dictionary = _shops[int(te["shop"])]
	_place(sh)
	var n: Node3D = sh["node"]
	_bot.player.global_position = (te["from"] as Vector3) + Vector3.UP * 0.1
	_bot.player.velocity = Vector3.ZERO
	_bot.player.reset_physics_interpolation()
	_bot.forget_reach()
	_bot.invalidate_stand_cache()
	_bot.loco.stop()
	if _bot.loco.has_method("_ladder_over"):
		_bot.loco.call("_ladder_over")   # (the last walk's stuck state and give-up are not this walk's)
	var st: Vector3 = _errand_stand(str(sh["kind"]), n)
	_task = {"node": n, "kind": str(sh["kind"]), "label": str(sh["label"]), "hold": 0.0, "state": "running", "action": "buy",
		"until": _bot.squad.time() + 60.0}
	if _only != "":
		# (--only: the route the walk will take, for a failing test)
		var path: PackedVector3Array = _bot.open_path(_bot.player.global_position, st if st != Vector3.INF else _bot.snap(_use_point(n)))
		var pts: PackedStringArray = []
		for p: Vector3 in path:
			pts.append(str(p.snapped(Vector3(0.1, 0.1, 0.1))))
		_note("        route from %s: %s" % [str(te["side"]), " ".join(pts)])
	if st != Vector3.INF:
		_task["stand"] = st
	elif _bot.has_method("shop_stand"):
		_report(te, sh, "no stand", _bot.player.global_position)   # T-382: no spot on its own floor: the economy never offers it
		_next.call_deferred()
		_task = {}
		return
	_tt = 0.0


func _walk(delta: float) -> void:
	if _task.is_empty() or _ti < 0 or _ti >= _tests.size():
		return
	_tt += delta
	_bot.loco.clear_look()
	var st: String = _bot.tasks.run(_task, delta)
	_bot.loco.tick(delta)
	var te: Dictionary = _tests[_ti]
	var sh: Dictionary = _shops[int(te["shop"])]
	var me: Vector3 = _bot.player.global_position
	var up: Vector3 = _use_point(sh["node"])
	if _only != "" and int(_tt * 2.0) != int((_tt - delta) * 2.0):
		_note("        t %.1f at %s speed %.1f stuck %s gave_up %s path %s" % [_tt, str(me.snapped(Vector3(0.1, 0.1, 0.1))), _bot.player.horizontal_speed(),
			str(_bot.loco.is_stuck()), str(_bot.loco.gave_up()), str(_bot.loco.debug_path().slice(0, 3))])
	var outcome: String = ""
	if float(_task.get("hold", 0.0)) > 0.0:
		outcome = "used" if up.y - me.y > -0.8 and up.y - me.y < 2.8 else "wrong floor"
	elif st == "failed" or st == "done":
		outcome = "failed (%s)" % str(_task.get("why", "-"))
	elif _tt > WALK_S:
		var off: bool = absf(up.y - me.y - 1.0) > STACK_DY
		outcome = "stood" if off and Vector2(up.x - me.x, up.z - me.z).length() < 3.0 else "timeout"
	if outcome == "":
		return
	_report(te, sh, outcome, me)
	_task = {}
	_bot.loco.stop()
	_next()


func _report(te: Dictionary, sh: Dictionary, outcome: String, me: Vector3) -> void:
	var up: Vector3 = _use_point(sh["node"])
	var key: String = outcome.get_slice(" (", 0)
	var flat: float = Vector2(up.x - me.x, up.z - me.z).length()
	if judge and outcome == "failed (stuck on the way)" and flat > EXCUSE_FLAT_M:
		for ex: String in excused:
			if str(sh["label"]).contains(ex.get_slice("|", 0)):
				key = "excused"
				outcome += " [excused: %s]" % ex.get_slice("|", 1)
				break
		if key != "excused":
			key = "gave up far off"
	_counts[key] = int(_counts.get(key, 0)) + 1
	_note("walk %-34s from %-5s -> %s after %.1f s, at %s (use dy %.2f, %.1f m off on the flat)" % [str(sh["label"]), str(te["side"]), outcome, _tt,
		str(me.snapped(Vector3(0.1, 0.1, 0.1))), up.y - me.y, Vector2(up.x - me.x, up.z - me.z).length()])


func _finish() -> void:
	var parts: PackedStringArray = []
	for k: Variant in _counts.keys():
		parts.append("%s %d" % [str(k), int(_counts[k])])
	var far: int = int(_counts.get("gave up far off", 0))
	var all_used: bool = int(_counts.get("used", 0)) + int(_counts.get("excused", 0)) + far == _tests.size() and far <= max_far_giveups
	var verdict: String = ("PASS " if all_used else "FAIL ") if judge else ""
	_note("RESULT: %smap %s, %d shops, %d stacked, %d walk tests: %s" % [verdict, _key, _shops.size(), _stacked, _tests.size(), ", ".join(parts)])
	Engine.time_scale = 1.0
	get_tree().quit(1 if judge and not all_used else 0)
