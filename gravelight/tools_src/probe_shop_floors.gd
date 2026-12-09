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
## T-391 follow-up (Kaltenbrunn's Crucible "has no bot spot"): the survey opened every door, but a zone that no door
## opens stayed shut (Kaltenbrunn's Core Vault, I_CORE, opens when the Resonance Pylons are attuned: pylon.gd), its
## navmesh layer out of the bots' mask, so every shop in it read "no spot". The survey now opens every zone of the
## map (a line says which no door had opened); `--door-zones` keeps the zones as the doors leave them, and
## `--shut=<door_id,...>` leaves those doors and their zones shut (Map 0's `door_old_cellar` keeps the cellar breach
## shut, and with it the map's first navmesh). With `--only=<label>` each matching shop also gets a "why" row per
## candidate of BotBrain.shop_stand (flat distance, use height, sight, reach; for a spot with no way there: where the
## navmesh path ends, a shut door on it, the map-edge collider that cuts it and the navmesh beyond that edge) and,
## when it is not a stacked shop, walk tests from 8 m off on its own floor (each of eight directions a path joins).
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
var _door_zones: bool = false # --door-zones: only the zones a door opens (the survey before the follow-up)
var _shut_doors: PackedStringArray = []   # --shut=<door_id,...>: these doors and their zones stay shut
var _keep_shut: PackedStringArray = []    # the zones of the doors left shut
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
		elif a == "--door-zones":
			_door_zones = true
		elif a.begins_with("--shut="):
			_shut_doors = a.substr(7).split(",", false)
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
			if _shut_doors.has(str((n as BuyDoor).door_id)):
				_keep_shut.append(str((n as BuyDoor).opens_zone))
				_keep_shut.append_array((n as BuyDoor).also_opens)
				continue
			(n as BuyDoor).open(1)
	_open_zones()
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


## "Every door open" is every zone open: a zone no BuyDoor opens (a quest, a set piece: Kaltenbrunn's Core Vault,
## the Inn's grounds) is opened here too, or its shops read "no spot" for a reason that is no fault of theirs.
func _open_zones() -> void:
	if _wallbuy:
		return   # (the rooms stay shut, as a match starts)
	var open: Array = []
	for z: Variant in _map.nav_zone_bits.keys():
		if GameState.is_zone_open(StringName(z)):
			open.append(str(z))
	var shut: PackedStringArray = zones_to_open(_map.nav_zone_bits.keys(), open, _keep_shut)
	if _door_zones:
		_note("zones no door opened, left shut (--door-zones): [%s]" % ", ".join(shut))
		return
	for z2: String in shut:
		GameState.open_zone(StringName(z2))
	_note("zones no door opened, opened for the survey: [%s]" % ", ".join(shut))
	if not _keep_shut.is_empty():
		_note("doors left shut (--shut): [%s], their zones: [%s]" % [", ".join(_shut_doors), ", ".join(_keep_shut)])


## T-391 follow-up (pure): the zones the survey has to open itself: every zone of the map that is not open once the
## doors are (no door opens it), but for the zones of the doors `--shut` left shut. Kaltenbrunn: ["I_CORE"].
static func zones_to_open(zones: Array, open: Array, keep_shut: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for z: Variant in zones:
		if not open.has(str(z)) and not keep_shut.has(str(z)):
			out.append(str(z))
	return out


## --only: which candidate of BotBrain.shop_stand fails which test for `n` (the same candidates in the same order,
## the same tests: within stand_max_flat_m, the use box at a usable height, in sight, then a path; at most
## reach_tries path checks).
func _why(n: Node3D) -> void:
	var c: Dictionary = BotBrain.shop_reach_cfg()
	var lo: float = float(c.get("use_dy_min", -0.6))
	var hi: float = float(c.get("use_dy_max", 2.6))
	var max_flat: float = float(c.get("stand_max_flat_m", 2.0))
	var up: Vector3 = _use_point(n)
	var base: Vector3 = n.global_position
	var cands: Array[Vector3] = []
	var names: PackedStringArray = []
	if n is Interactable:
		cands.append(BotBrain._front_of(n as Interactable))
		names.append("front")
	cands.append(Vector3(up.x, base.y, up.z))
	names.append("under the use box")
	for r: Variant in c.get("ring_m", [0.9, 1.5]):
		for k: int in 8:
			var a: float = float(k) / 8.0 * TAU
			cands.append(Vector3(up.x + cos(a) * float(r), base.y, up.z + sin(a) * float(r)))
			names.append("ring %.1f m, %d" % [float(r), k])
	var space: PhysicsDirectSpaceState3D = _bot.player.get_world_3d().direct_space_state
	var tries: int = int(c.get("reach_tries", 3))
	var zone: StringName = ZoneVolume.zone_at(get_tree(), up + Vector3.UP * 0.3)
	_note("        why: zone %s (open %s), nav mask %d, the bot at %s, %d path checks at most" % [str(zone), str(GameState.is_zone_open(zone)),
		_bot.squad.nav_mask(), str(_bot.player.global_position.snapped(Vector3(0.1, 0.1, 0.1))), tries])
	var live: PackedStringArray = []
	for r: Node in _map.find_children("*", "NavigationRegion3D", true, false):
		if (r as NavigationRegion3D).enabled:
			live.append(str(r.name))
	_note("        why: navigation regions live: %s" % ", ".join(live))
	_bot.forget_reach()
	for i: int in cands.size():
		if tries <= 0:
			_note("        why: (no path checks left: the rest is not tried)")
			break
		var said: String = "no spot within %.1f m at a usable height" % max_flat
		for dy: Variant in c.get("snap_drops_m", [0.3, 1.0, 1.7]):
			var s: Vector3 = _bot.snap(Vector3(cands[i].x, up.y - float(dy), cands[i].z))
			var flat: float = Vector2(s.x - up.x, s.z - up.z).length()
			if flat > max_flat or not BotBrain.use_dy_ok(up.y, s.y, lo, hi):
				said = "snaps to %s: %.2f m off on the flat (max %.1f), use dy %.2f (%.1f to %.1f)" % [str(s.snapped(Vector3(0.1, 0.1, 0.1))), flat, max_flat, up.y - s.y, lo, hi]
				continue
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(s + Vector3.UP * float(c.get("sight_height_m", 1.3)), up, 1, [_bot.player.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			var col: Node = hit.get("collider") as Node
			var sight: String = "free" if hit.is_empty() else "stops at %s %.2f m from the use box" % [str(col.name) if col != null else "?", (hit["position"] as Vector3).distance_to(up)]
			if i > 0 and not _rule_accepts(s, up, n):
				said = "spot %s: flat %.2f, use dy %.2f, sight %s: NOT IN SIGHT" % [str(s.snapped(Vector3(0.1, 0.1, 0.1))), flat, up.y - s.y, sight]
				continue
			tries -= 1
			var ok: bool = _bot.reachable(s)
			said = "spot %s: flat %.2f, use dy %.2f, sight %s%s, path %s" % [str(s.snapped(Vector3(0.1, 0.1, 0.1))), flat, up.y - s.y, sight,
				" (not asked of the first candidate)" if i == 0 else "", "YES: this is the spot" if ok else "NO WAY THERE"]
			if ok:
				tries = 0
			else:
				said += _why_no_path(s)
			break
		_note("        why: %-18s %s" % [names[i], said])


## The navmesh round a leg of a path, as rows of a 1 m grid ('#' navmesh under the cell's centre, '.' none): the box
## of the leg grown by 6 m, and the navigation region the leg's middle lies on. For a leg that runs where no body may
## walk (beyond a map's edge fence).
func _nav_cells(a: Vector3, b: Vector3) -> String:
	var x0: int = floori(minf(a.x, b.x)) - 6
	var x1: int = ceili(maxf(a.x, b.x)) + 6
	var z0: int = floori(minf(a.z, b.z)) - 6
	var z1: int = ceili(maxf(a.z, b.z)) + 6
	var rows: PackedStringArray = []
	for z: int in range(z0, z1 + 1):
		var row: String = ""
		for x: int in range(x0, x1 + 1):
			var c: Vector3 = Vector3(float(x) + 0.5, a.y, float(z) + 0.5)
			var n: Vector3 = _bot.snap(c)
			row += "#" if Vector2(n.x - c.x, n.z - c.z).length() < 0.05 and absf(n.y - a.y) < 1.0 else "."
		rows.append("        why:   z %4d  %s" % [z, row])
	var mid: Vector3 = a.lerp(b, 0.5)
	var owner_rid: RID = NavigationServer3D.map_get_closest_point_owner(_bot.player.get_world_3d().navigation_map, mid)
	var who: String = "?"
	for r: Node in get_tree().root.find_children("*", "NavigationRegion3D", true, false):
		if (r as NavigationRegion3D).get_rid() == owner_rid:
			who = "%s (layers %d)" % [str(_map.get_path_to(r)), (r as NavigationRegion3D).navigation_layers]
	return "        why:   the leg %s to %s beyond the edge lies on region %s; the navmesh round it, x %d to %d left to right:\n%s" % [
		_p(a), _p(b), who, x0, x1, "\n".join(rows)]


func _p(v: Vector3) -> String:
	return str(v.snapped(Vector3(0.1, 0.1, 0.1)))


## Why BotBrain.reachable says no for `dest`: the navmesh path on the bots' layers and where it ends, a shut door on
## it, and where the map-edge cut (BotLocomotion.cut_at_edge) stops it: the edge collider the path runs through, the
## path's points from there on, and the navmesh round the longest of the next legs (a path that leaves the map
## through a spawn pocket runs over navmesh the bake should have carved away).
func _why_no_path(dest: Vector3) -> String:
	var from: Vector3 = _bot.player.global_position
	var raw: PackedVector3Array = NavigationServer3D.map_get_path(_bot.player.get_world_3d().navigation_map, from, dest, true, _bot.squad.nav_mask())
	if raw.is_empty():
		return " [no navmesh path at all]"
	var out: String = " [the navmesh path (%d points) ends at %s, %.1f m from the spot" % [raw.size(), _p(raw[raw.size() - 1]), raw[raw.size() - 1].distance_to(dest)]
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		if d is BuyDoor and not (d as BuyDoor).is_open and ZombieDirector.door_crossed(d as BuyDoor, raw):
			out += "; it crosses the shut door %s" % BotBrain.door_label(d as BuyDoor)
	var space: PhysicsDirectSpaceState3D = _bot.player.get_world_3d().direct_space_state
	for i: int in range(1, raw.size()):
		if raw[i - 1].distance_squared_to(raw[i]) < 0.0025:
			continue
		var h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(raw[i - 1] + Vector3.UP * 1.0, raw[i] + Vector3.UP * 1.0, BotLocomotion.MASK_EDGE))
		if h.is_empty():
			continue
		var at: Vector3 = (h["position"] as Vector3) - Vector3.UP * 1.0
		var pts: PackedStringArray = []
		for j: int in range(i - 1, mini(raw.size(), i + 5)):
			pts.append(_p(raw[j]))
		out += "; the map-edge cut stops it at %s, %.1f m from the spot, on %s; the path from there: %s" % [_p(at), at.distance_to(dest),
			str(_map.get_path_to(h["collider"] as Node)), " ".join(pts)]
		var la: int = -1   # the longest of the next legs
		for j2: int in range(i, mini(raw.size() - 1, i + 5)):
			if la < 0 or raw[j2].distance_to(raw[j2 + 1]) > raw[la].distance_to(raw[la + 1]):
				la = j2
		if la >= 0:
			out += "\n" + _nav_cells(raw[la], raw[la + 1])
		break
	return out + "]"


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
			_why(n)
			if not stacked and tgt != Vector3.INF and _errand_stand(str(sh["kind"]), n) != Vector3.INF:
				# walk tests all the same: from 8 m off on its own floor, each of eight directions a path joins
				for k2: int in 8:
					var a2: float = float(k2) / 8.0 * TAU
					var from: Vector3 = _bot.snap(Vector3(tgt.x + cos(a2) * 8.0, tgt.y, tgt.z + sin(a2) * 8.0))
					var pth: PackedVector3Array = NavigationServer3D.map_get_path(_bot.player.get_world_3d().navigation_map, from, tgt, true, _bot.squad.nav_mask())
					if absf(from.y - tgt.y) < 1.0 and from.distance_to(tgt) > 5.0 and BotLocomotion.path_reaches(pth, tgt, 1.5, 1.5):
						_tests.append({"shop": i, "from": from, "side": "8 m off, %s" % ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][k2]})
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
