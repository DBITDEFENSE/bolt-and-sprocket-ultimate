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
## is set (smoke_shop_floors.tscn, Map 0): then RESULT: PASS only when every walk test ends "used" and there was
## at least one (judged_pass), exit 0/1.
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_shop_floors.tscn -- --map=map00
##
## T-391 (the review of UPDATE 28: "bots buy through a wall"), two more modes:
## `--walls`: no walk tests. For every shop, the ring spots BotBrain.shop_stand tries (its own candidates and snaps)
## and what a ray from sight height to the use box meets from each: a spot whose ray is stopped by a body that is not
## the shop's own, and whose walk to the shop's front is longer than OTHER_ROOM_PATH_M (or does not exist), is in
## another room. Prints one "WALL" row per such shop and the map's count: shops that share a wall with another room,
## and how many of them the brain's sight rule still accepts a spot behind the wall for (0 is the answer wanted).
## `--wallbuy`: the doors stay as a match starts. Every wall-buy with a ring spot behind its wall that the bot can
## walk to while the wall-buy's own front is out of reach (its room is shut) is tried from that spot, with Scrip in
## hand, the errand run to its end: "BOUGHT THROUGH THE WALL" when Scrip was paid and something that is not the
## wall-buy stands between the bot and the use box where the errand ended (exit 1); "bought from its own side" when
## it paid with nothing in between (it found a way round: not the finding); "not offered" when shop_stand gives no
## spot. Each wall-buy is tried before the next one's doors are opened. Exit 0 when nothing was bought through a wall.
## `--slack=<m>`: shop_reach.sight_slack_m for this run only (0.6 is the merge's value; the shop's own body still
## counts as in sight, which the merge's rule did not need at that slack).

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
const OTHER_ROOM_PATH_M: float = 6.0   # T-391: a ring spot (at most 1.5 m off the use box) this far from the shop's front by foot is another room
const WALLBUY_S: float = 12.0          # T-391 --wallbuy: game seconds an errand from behind the wall may take
const WALLBUY_SCRIP: int = 50000
const MERGE_SLACK_M: float = 0.6       # T-391: UPDATE 28's sight rule, for the before column (any hit this near the use point counted as seen)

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
var _walls: bool = false      # T-391 --walls
var _wallbuy: bool = false    # T-391 --wallbuy
var _bought: int = 0
var _scrip0: int = 0
var _wb_cands: Array = []     # --wallbuy: {shop index, front, spots behind its wall}
var _wb_i: int = -1           # the candidate being tried
var _wb_home: Vector3 = Vector3.INF   # where the bot stood when the survey began (each candidate is judged from there)
var _own_side: int = 0        # bought, but from the gun's own side (a way round was open): not the finding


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
		elif a == "--walls":
			_walls = true
		elif a == "--wallbuy":
			_wallbuy = true
		elif a.begins_with("--slack="):
			# T-391: the run's sight slack in place of the table's (0.6: the merge's rule, to show what it bought)
			BotBrain.shop_reach_cfg()["sight_slack_m"] = float(a.substr(8))
			_note("sight_slack_m for this run: %s" % a.substr(8))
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
		if n is BuyDoor and not (n as BuyDoor).is_open and not _wallbuy:   # (--wallbuy: the rooms stay shut, as a match starts)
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


# ---------------------------------------------------------------- T-391: shops that share a wall with another room

## The ring spots BotBrain.shop_stand tries for `n` (the spot under the use box, then its rings; each snapped from
## under the box, kept on the shop's floor and within stand_max_flat_m), with what the sight ray meets from each:
## {s, d: metres from the hit to the use point (INF = nothing in the way), own: the hit is the shop's own body,
## col: the collider's name}.
func _ring_spots(n: Node3D) -> Array:
	var c: Dictionary = BotBrain.shop_reach_cfg()
	var lo: float = float(c.get("use_dy_min", -0.6))
	var hi: float = float(c.get("use_dy_max", 2.6))
	var max_flat: float = float(c.get("stand_max_flat_m", 2.0))
	var up: Vector3 = _use_point(n)
	var base: Vector3 = n.global_position
	var cands: Array[Vector3] = [Vector3(up.x, base.y, up.z)]
	for r: Variant in c.get("ring_m", [0.9, 1.5]):
		for k: int in 8:
			var a: float = float(k) / 8.0 * TAU
			cands.append(Vector3(up.x + cos(a) * float(r), base.y, up.z + sin(a) * float(r)))
	var space: PhysicsDirectSpaceState3D = _bot.player.get_world_3d().direct_space_state
	var out: Array = []
	for cand: Vector3 in cands:
		for dy: Variant in c.get("snap_drops_m", [0.3, 1.0, 1.7]):
			var s: Vector3 = _bot.snap(Vector3(cand.x, up.y - float(dy), cand.z))
			if Vector2(s.x - up.x, s.z - up.z).length() > max_flat or not BotBrain.use_dy_ok(up.y, s.y, lo, hi):
				continue
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(s + Vector3.UP * float(c.get("sight_height_m", 1.3)), up, 1, [_bot.player.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			var col: Node = hit.get("collider") as Node
			out.append({"s": s, "d": INF if hit.is_empty() else (hit["position"] as Vector3).distance_to(up),
				"own": col != null and (col == n or n.is_ancestor_of(col)), "col": str(col.name) if col != null else "-"})
			break
	return out


## T-391: where shop_stand sends the bot for `n` with the sight slack of the table (`slack` < 0) or with `slack` in
## its place (the merge's 0.6 m, to count the shops the smaller slack costs a spot). The table is put back.
func _stand_with_slack(n: Node3D, slack: float) -> Vector3:
	var c: Dictionary = BotBrain.shop_reach_cfg()
	var had: bool = c.has("sight_slack_m")
	var was: Variant = c.get("sight_slack_m")
	if slack >= 0.0:
		c["sight_slack_m"] = slack
	_bot.forget_reach()
	var st: Vector3 = _bot.shop_stand(n)
	if slack >= 0.0:
		if had:
			c["sight_slack_m"] = was
		else:
			c.erase("sight_slack_m")
	_bot.forget_reach()
	return st


## The brain's own sight rule for a spot (the build's: two arguments before T-391, the shop as the third since).
func _rule_accepts(s: Vector3, up: Vector3, n: Node3D) -> bool:
	if _bot.has_method("sight_hit_ok"):
		return bool(_bot.call("_sees_use_point", s, up, n))
	return bool(_bot.call("_sees_use_point", s, up))


## Metres by foot from `s` to `goal` on the open navmesh; INF when the walk does not get there.
func _walk_m(s: Vector3, goal: Vector3) -> float:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_bot.player.get_world_3d().navigation_map, s, goal, true, _bot.squad.nav_mask())
	if not BotLocomotion.path_reaches(path, goal, 1.5, 1.5):
		return INF
	var m: float = 0.0
	for i: int in path.size() - 1:
		m += path[i].distance_to(path[i + 1])
	return m


## `--walls` / `--wallbuy`: every shop's ring spots; the rows, the count, and (--wallbuy) the tests from behind a wall.
func _wall_survey() -> void:
	var shared: int = 0
	var accepted: int = 0
	var accepted_merge: int = 0
	var exposed: int = 0
	var exposed_merge: int = 0
	var near_spots: int = 0
	var near_lost: int = 0
	var d_min: float = INF
	var near_ds: PackedStringArray = []
	var none_now: PackedStringArray = []     # shops shop_stand gives no spot for, every door open
	var none_merge: PackedStringArray = []   # the same with the merge's 0.6 m slack
	var moved: int = 0
	for i: int in _shops.size():
		var sh: Dictionary = _shops[i]
		_place(sh)
		var n: Node3D = sh["node"]
		var st_now: Vector3 = _stand_with_slack(n, -1.0)
		var st_merge: Vector3 = _stand_with_slack(n, MERGE_SLACK_M)
		if st_now == Vector3.INF:
			none_now.append(str(sh["label"]))
		if st_merge == Vector3.INF:
			none_merge.append(str(sh["label"]))
		if st_now != Vector3.INF and st_merge != Vector3.INF and st_now.distance_to(st_merge) > 0.3:
			moved += 1
		if not (n is Interactable):
			continue
		var up: Vector3 = _use_point(n)
		var front: Vector3 = _bot.snap(BotBrain._front_of(n as Interactable))
		var other: Array = []
		var ok: int = 0
		var ok_merge: int = 0
		var tries: int = int(BotBrain.shop_reach_cfg().get("reach_tries", 3))
		var order: int = 1          # path checks shop_stand has spent before this spot (its front took the first)
		var order_merge: int = 1
		var open_now: bool = false  # a spot behind the wall gets a path check (when the room's own spots cannot be walked to)
		var open_merge: bool = false
		for sp: Variant in _ring_spots(n):
			var d: Dictionary = sp
			var stopped: bool = not is_inf(float(d["d"])) and not bool(d["own"])
			var acc: bool = _rule_accepts(d["s"], up, n)
			var acc_merge: bool = is_inf(float(d["d"])) or float(d["d"]) <= MERGE_SLACK_M
			if stopped and _walk_m(d["s"], front) > OTHER_ROOM_PATH_M:
				other.append(d)
				d_min = minf(d_min, float(d["d"]))
				if acc:
					ok += 1
					open_now = open_now or order < tries
				if acc_merge:
					ok_merge += 1
					open_merge = open_merge or order_merge < tries
			elif stopped:
				# the same room: a counter, a crate or the wall's own trim in the way
				near_spots += 1
				near_ds.append("%.2f %s" % [float(d["d"]), str(d["col"])])
				if not acc:
					near_lost += 1
			if acc:
				order += 1
			if acc_merge:
				order_merge += 1
		if other.is_empty():
			continue
		shared += 1
		if ok > 0:
			accepted += 1
		if ok_merge > 0:
			accepted_merge += 1
		if open_now:
			exposed += 1
		if open_merge:
			exposed_merge += 1
		var ds: PackedStringArray = []
		for o: Variant in other:
			ds.append("%.2f (%s)" % [float((o as Dictionary)["d"]), str((o as Dictionary)["col"])])
		_note("WALL %-34s use %s: %d ring spots in another room; the sight rule accepts %d (the merge's 0.6 m rule: %d)%s; the ray stops this far from the use point: %s" % [
			str(sh["label"]), str(up.snapped(Vector3(0.1, 0.1, 0.1))), other.size(), ok, ok_merge,
			", one of them within the path budget" if open_now else (", was within the path budget" if open_merge else ""), ", ".join(ds)])
		if _wallbuy and n is WallBuy:
			_wb_cands.append({"shop": i, "front": front, "spots": other})
	_note("walls: map %s, %d shops, %d share a wall with another room (a ring spot behind it). The sight rule accepts a spot behind the wall for %d of them (the merge's 0.6 m rule: %d); such a spot comes within shop_stand's path budget when the room's own spots cannot be walked to for %d (the merge: %d). Nearest stop behind a wall %s m from a use point." % [
		_key, _shops.size(), shared, accepted, accepted_merge, exposed, exposed_merge, ("%.2f" % d_min) if not is_inf(d_min) else "-"])
	_note("walls: where the errand stands, every door open: no spot for %d of %d shops [%s] (with the merge's 0.6 m slack: %d [%s]); %d shops get another spot than with 0.6 m" % [
		none_now.size(), _shops.size(), ", ".join(none_now), none_merge.size(), ", ".join(none_merge), moved])
	_note("walls: same-room spots with something in the way: %d, of which the rule turns down %d (their stops, m from the use point: %s)" % [near_spots, near_lost, ", ".join(near_ds)])
	if not _wallbuy:
		Engine.time_scale = 1.0
		get_tree().quit(0)
		return
	Economy.grant_raw(_bot.player.player_id, WALLBUY_SCRIP)
	_wb_home = _bot.player.global_position
	_next()


## --wallbuy: the next wall-buy to try, or false when none is left. One at a time, and each is tried before the
## next one's doors are opened: a door opened for a later wall-buy's way round can be the door of an earlier one's
## room (Totenhafen: the cannery door for the BAR opens the trench gun's room), and a bot that then walks round
## and buys from the front has bought nothing through a wall. The doors on the way to the far side of the wall
## are opened (as a squad opens the yard before the stable); the wall-buy's own room stays shut.
func _wb_prepare_next() -> bool:
	while _wb_i + 1 < _wb_cands.size():
		_wb_i += 1
		var c: Dictionary = _wb_cands[_wb_i]
		var label: String = str((_shops[int(c["shop"])] as Dictionary)["label"])
		_bot.player.global_position = _wb_home
		_bot.player.velocity = Vector3.ZERO
		_bot.player.reset_physics_interpolation()
		var opened: PackedStringArray = []
		var behind: Vector3 = Vector3.INF
		for step: int in 6:
			_bot.forget_reach()
			if _bot.reachable(c["front"]):
				break
			for o2: Variant in c["spots"]:
				if behind == Vector3.INF and _bot.reachable((o2 as Dictionary)["s"]):
					behind = (o2 as Dictionary)["s"]
			if behind != Vector3.INF:
				break
			var door: BuyDoor = _bot.economy.door_toward(((c["spots"] as Array)[0] as Dictionary)["s"])
			if door == null or door.is_open:
				break
			door.open(1)
			opened.append(BotBrain.door_label(door))
		_bot.forget_reach()
		var front_open: bool = _bot.reachable(c["front"])
		_note("     %s: doors opened on the way round [%s]; its front %s, a spot behind its wall %s" % [label, ", ".join(opened),
			"can be walked to (its room is open: bought from the front)" if front_open else "is shut off", "can be walked to" if behind != Vector3.INF else "cannot"])
		if not front_open and behind != Vector3.INF:
			_tests.append({"shop": int(c["shop"]), "from": behind, "side": "behind its wall"})
			return true
	return false


func _survey() -> void:
	_collect()
	if _walls or _wallbuy:
		_wall_survey()
		return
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
	if _wallbuy:
		if not _wb_prepare_next():
			_finish()
			return
		_ti = _tests.size() - 1
	else:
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
	_scrip0 = Economy.get_scrip(_bot.player.player_id)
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
		_report(te, sh, "not offered (no spot on its floor)" if _wallbuy else "no stand", _bot.player.global_position)   # T-382: no spot on its own floor: the economy never offers it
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
	if _wallbuy:
		# T-391: the errand runs to its end (the hold too): did the bot end up with the wall's gun?
		if st == "done" or st == "failed" or _tt > WALLBUY_S:
			var wb: WallBuy = sh["node"] as WallBuy
			# what stands between the bot and the use box where the errand ended: a purchase with a wall in between
			# is the finding; one with nothing in between was a purchase from the gun's own side
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(me + Vector3.UP * float(BotBrain.shop_reach_cfg().get("sight_height_m", 1.3)), up, 1, [_bot.player.get_rid()])
			var hit: Dictionary = _bot.player.get_world_3d().direct_space_state.intersect_ray(q)
			var col: Node = hit.get("collider") as Node
			var clear: bool = hit.is_empty() or (wb != null and col != null and (col == wb or wb.is_ancestor_of(col)))
			var paid: int = _scrip0 - Economy.get_scrip(_bot.player.player_id)
			if wb != null and paid > 0 and not clear:
				outcome = "BOUGHT THROUGH THE WALL (%d Scrip paid, the gun in hand: %s)" % [paid, str(_bot.player.weapons.find_weapon_base(wb.weapon_id) != null)]
				_bought += 1
			elif wb != null and paid > 0:
				outcome = "bought from its own side (%d Scrip paid: a way round to its front was open)" % paid
				_own_side += 1
			else:
				outcome = "not bought (%s)" % (str(_task.get("why", st)) if st != "running" else "still walking")
			outcome += "; the errand's spot %s, %.1f m from where it began; from where it ended the ray to the use box %s" % [
				str((_task.get("stand", Vector3.INF) as Vector3).snapped(Vector3(0.1, 0.1, 0.1))), me.distance_to(te["from"] as Vector3),
				"is free" if hit.is_empty() else "stops at %s, %.2f m from it" % [str(col.name) if col != null else "?", (hit["position"] as Vector3).distance_to(up)]]
	elif float(_task.get("hold", 0.0)) > 0.0:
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


## T-391 (pure): a judged run passes when it ran at least one walk test and every one of them ended "used",
## "excused" or "gave up far off" (at most `max_far` of the last). Before, the counts were only compared with the
## number of tests: a run that found no test at all (a map change that left no stacked shop, a label filter that
## matched nothing) was 0 == 0 and a PASS.
static func judged_pass(counts: Dictionary, tests: int, max_far: int) -> bool:
	var far: int = int(counts.get("gave up far off", 0))
	return tests > 0 and int(counts.get("used", 0)) + int(counts.get("excused", 0)) + far == tests and far <= max_far


func _finish() -> void:
	if _wallbuy:
		_note("RESULT: %s map %s, %d wall-buys tried from behind their wall with their room shut, %d bought through the wall, %d bought from their own side" % [
			"FAIL" if _bought > 0 else "PASS", _key, _tests.size(), _bought, _own_side])
		Engine.time_scale = 1.0
		get_tree().quit(1 if _bought > 0 else 0)
		return
	var parts: PackedStringArray = []
	for k: Variant in _counts.keys():
		parts.append("%s %d" % [str(k), int(_counts[k])])
	var all_used: bool = judged_pass(_counts, _tests.size(), max_far_giveups)
	var verdict: String = ("PASS " if all_used else "FAIL ") if judge else ""
	_note("RESULT: %smap %s, %d shops, %d stacked, %d walk tests: %s" % [verdict, _key, _shops.size(), _stacked, _tests.size(), ", ".join(parts)])
	Engine.time_scale = 1.0
	get_tree().quit(1 if judge and not all_used else 0)
