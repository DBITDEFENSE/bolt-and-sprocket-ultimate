class_name TankBotDriver
extends RefCounted
## UPDATE 27b (T-377, the owner: "make bot mode work in tank and plane"): bot mode (PlayerBot, F6) in the Sherman's
## hatch. PlayerBot ticks it before the tank's own physics frame; it writes only the tank's test doors:
## ShermanTank.input_override (Vector3: steer, throttle), aim_override (the world point the turret is laid on),
## fire_wanted (the 75 mm), mg_wanted (the coaxial machine gun held) and dismount_wanted. release() clears them, so the
## human's keys are read on the same frame a takeover happens.
##
##   the guns    the tank's own gunner's picture of the dead (range, sight, under the guns, burning, the boss) and its
##               rules (ShermanRules.pick_shell / pick_mg / shell_allowed): never at, near or across a friendly (every
##               player but the driver, the bots, the companions and Jakub, the survivors). The 75 mm fires only with
##               the gun laid, when both the target and the point the barrel's line meets now are allowed; the machine
##               gun only while laid on its target with no friendly near its line. The shells and rounds are the
##               driver's as they are when a player fires (the tank's own kill counters).
##   the hull    every replan_s a place to stand: a grid point inside the map's drive boxes where the hull may stand,
##               standoff_m from the thickest pack, near the hull, clear of friendlies and of a downed one's revive;
##               it steers there, stops for a friendly ahead of the bow, backs off when stuck. The tank's own
##               may_be_at keeps it in the zones and stops it for players and bots whatever it asks.
##   bailing     under bail_hp_frac of its health with the dead on it, it climbs out as a player would.
## Numbers: data/gravelight/vehicle_bots.json "tank"; the guns' numbers are sherman.json "assist" (the tank's acfg).

enum St { WAIT, HOLD, DRIVE, BACK, OUT }
const NAMES: PackedStringArray = ["boarding", "holding", "driving", "backing off", "climbing out"]

var tk: ShermanTank = null
var driver: Player = null
var cfg: Dictionary = {}
var acfg: Dictionary = {}
var state: int = St.WAIT
var state_name: String:
	get:
		return NAMES[state]
var wants_move: bool = false
var dest: Vector3 = Vector3.INF
## Counters (tests, the probe, the note).
var shells_fired: int = 0
var shells_held: int = 0               # shells it did not ask for because the burst or the barrel's line was near a friendly
var mg_ticks: int = 0
var mg_held: int = 0                   # ticks it let go of the machine gun because a friendly was near its line
var stuck_s: float = 0.0
var unstick_count: int = 0             # times it found itself stuck and backed off for another point
var _yaw_prev: float = 0.0
var _back_dir: float = -1.0
var replans: int = 0

var _dead: Array = []
var _friends: Array = []               # [{pos, downed}]
var _friend_pts: Array = []            # the positions alone (ShermanRules' players list), brought up to date every tick
var _friend_nodes: Array = []          # the friendlies themselves, in _friend_pts' order
var _mg_z: Zombie = null
var _gun_at: Vector3 = Vector3.INF
var _scan_t: float = 0.0
var _replan_t: float = 0.0
var _still_t: float = 0.0
var _back_t: float = 0.0
var _black: Dictionary = {}            # grid point (Vector3i) -> seconds left
var _grid: PackedVector3Array = PackedVector3Array()
var _tree: SceneTree = null
var _dir: ZombieDirector = null


func _init(tank: ShermanTank, p: Player) -> void:
	tk = tank
	driver = p
	cfg = GLData.table("vehicle_bots").get("tank", {})
	acfg = tank.acfg if tank != null else {}
	if tk != null and tk.is_inside_tree():
		_tree = tk.get_tree()
		_dir = _tree.get_first_node_in_group(&"director") as ZombieDirector
		_grid = stand_grid(tk)
		var doors: PackedVector3Array = PackedVector3Array()
		for d: Node in _tree.get_nodes_in_group(&"doors"):
			if d is Node3D:
				doors.append((d as Node3D).global_position)
		_grid = without_near(_grid, doors, n("door_clear_m", 5.0))   # (never parked across a door)


func n(key: String, def: float) -> float:
	return float(cfg.get(key, def))


## Whether bot mode on foot may climb into a ready Sherman by itself (vehicle_bots.json board_tank, or the console's
## `botmode board on` for the session).
static var board_override: Variant = null

static func may_board() -> bool:
	if board_override != null:
		return bool(board_override)
	return bool(GLData.table("vehicle_bots").get("board_tank", false))


## Puts the tank's doors back: the driver's own keys again on this frame.
func release() -> void:
	if tk == null or not is_instance_valid(tk):
		return
	tk.input_override = null
	tk.aim_override = null
	tk.fire_wanted = false
	tk.mg_wanted = false
	tk.dismount_wanted = false


# ================================================================== the tick

func tick(delta: float) -> void:
	if tk == null or not is_instance_valid(tk) or tk.is_wreck() or tk.driver != driver:
		state = St.OUT
		wants_move = false
		return
	if tk.seat != ShermanTank.Seat.SEATED:
		state = St.WAIT if tk.seat == ShermanTank.Seat.IN else St.OUT
		wants_move = false
		tk.input_override = Vector3.ZERO
		return
	_scan_t -= delta
	_replan_t -= delta
	if _scan_t <= 0.0:
		var since: float = n("scan_s", 0.3) - _scan_t
		_scan_t = n("scan_s", 0.3)
		for k: Variant in _black.keys():   # (the dropped points age at the scan, not every frame)
			_black[k] = float(_black[k]) - since
			if float(_black[k]) <= 0.0:
				_black.erase(k)
		_scan()
	# bail out: low, with the dead on it
	if tk.hp_fraction() < n("bail_hp_frac", 0.12) and tk.can_be_attacked() and _dead_on_hull() > 0:
		state = St.OUT
		release()
		tk.dismount_wanted = true
		print("[botmode] the Sherman is nearly gone with the dead on it: the agent climbs out")
		return
	_guns()
	_drive(delta)


# ================================================================== the picture

## The friendlies, and the gunner's picture of the dead (ShermanTank._choose_targets' rules: the same rays, the same
## fields), then the two targets by ShermanRules.
func _scan() -> void:
	_friends.clear()
	_friend_pts.clear()
	_friend_nodes.clear()
	for g: StringName in [&"players", &"bots", &"companions", &"jakub_companion", &"extra_people"]:
		for nd: Node in _tree.get_nodes_in_group(g):
			if nd == driver or not (nd is Node3D):
				continue
			var pl: Player = nd as Player
			if pl != null and pl.spectating:
				continue
			var pos: Vector3 = (nd as Node3D).global_position
			if _friend_pts.has(pos):
				continue
			_friend_pts.append(pos)
			_friend_nodes.append(nd)
			_friends.append({"pos": pos, "downed": pl != null and pl.downed})
	_dead.clear()
	if _dir == null or not is_instance_valid(_dir):
		_mg_z = null
		_gun_at = Vector3.INF
		return
	var rng_m: float = float(acfg.get("range", 45.0))
	var know_m: float = maxf(rng_m, float(acfg.get("watch_m", 60.0)))
	var under_m: float = float(acfg.get("mg_min_m", 3.5)) - 1.3
	var xf: Transform3D = tk.global_transform
	var eye: Vector3 = xf * Vector3(0, 2.4, -0.3)
	var cur: int = -1
	var space: PhysicsDirectSpaceState3D = tk.get_world_3d().direct_space_state
	for z: Zombie in _dir.active_zombies():
		if not z.is_active() or z.state == Zombie.State.DEAD:
			continue
		var pos: Vector3 = z.global_position
		var d: float = ShermanRules.flat(pos, xf.origin)
		if d > know_m:
			continue
		var under: bool = ShermanRules.hull_dist(xf, pos) < under_m
		var lay: bool = false
		if d <= rng_m and not under:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, pos + Vector3.UP * 1.1, ShermanTank.MASK_LOS)
			lay = space.intersect_ray(q).is_empty()
		if z == _mg_z:
			cur = _dead.size()
		_dead.append({"pos": pos, "z": z, "ok": lay and z.state != Zombie.State.EMERGE, "lay": lay, "under": under,
			"fire": FireZombie.is_fire(z), "boss": ShermanTank.is_boss(z), "on_hull": is_instance_valid(z.prey) and z.prey is ShermanAttackPoint,
			"hp": z.hp / maxf(1.0, z.max_hp)})
	var i: int = ShermanRules.pick_mg(_dead, _friend_pts, xf, tk.coax(), acfg, cur)
	_mg_z = (_dead[i] as Dictionary)["z"] if i >= 0 else null
	var gun_t: float = float(tk.get(&"_gun_t"))
	if gun_t > float(acfg.get("gun_lay_lead_s", 2.5)):
		_gun_at = Vector3.INF
		return
	var pick: Dictionary = {}
	if _gun_at != Vector3.INF:
		pick = ShermanRules.pick_shell(_dead, _friend_pts, xf, tk.muzzle(), acfg, _gun_at, float(acfg.get("gun_follow_m", 5.0)))
	if pick.is_empty():
		pick = ShermanRules.pick_shell(_dead, _friend_pts, xf, tk.muzzle(), acfg)
	_gun_at = (pick["at"] as Vector3) + Vector3.UP * 0.6 if not pick.is_empty() else Vector3.INF


func _dead_on_hull() -> int:
	var k: int = 0
	for e: Dictionary in _dead:
		if bool(e.get("on_hull", false)):
			k += 1
	return k


# ================================================================== the guns

func _guns() -> void:
	tk.fire_wanted = false
	tk.mg_wanted = false
	# (where the friendlies stand now, in place: the scan's picture is up to scan_s old, the fire rules are not)
	for i: int in _friend_nodes.size():
		var fn: Variant = _friend_nodes[i]
		if is_instance_valid(fn):
			_friend_pts[i] = (fn as Node3D).global_position
	var mg_ok: bool = _mg_z != null and is_instance_valid(_mg_z) and _mg_z.is_active()
	if _gun_at != Vector3.INF:
		tk.aim_override = _gun_at
		var gun_t: float = float(tk.get(&"_gun_t"))
		if gun_t <= 0.0 and tk.gun_laid(_gun_at, float(acfg.get("aim_tolerance_deg", 3.0))):
			var xf: Transform3D = tk.global_transform
			var mz: Vector3 = tk.muzzle()
			var line_at: Vector3 = tk.gun_line_point()   # (the driver's shell goes along the barrel: where it meets now)
			var burst: Vector3 = tk.burst_point(mz, _gun_at)
			if shell_ok(burst, line_at, _dead, _friend_pts, xf, mz, acfg):
				tk.fire_wanted = true
				shells_fired += 1
				_gun_at = Vector3.INF
			else:
				shells_held += 1
				_gun_at = Vector3.INF
	elif mg_ok:
		tk.aim_override = _mg_z.global_position + Vector3.UP * 1.0
	else:
		var wy: float = ShermanRules.watch_yaw(_dead, tk.global_transform, acfg)
		if not is_nan(wy):
			# (watch_yaw is hull-frame: 0 over the bow, -z)
			tk.aim_override = tk.global_transform * (Vector3(-sin(wy), 0.0, -cos(wy)) * n("watch_m", 15.0) + Vector3.UP * 1.5)
	# the machine gun: laid on its target and nobody near its line
	if mg_ok and tk.laid_on(_mg_z.global_position, float(acfg.get("mg_aim_tolerance_deg", 5.0))):
		var from: Vector3 = tk.coax()
		var to: Vector3 = from - tk.gun.global_transform.basis.z.normalized() * float(acfg.get("range", 45.0))
		if mg_line_clear(from, to, _friend_pts, float(acfg.get("mg_lane_m", 1.0)) + n("mg_lane_extra_m", 1.0)):
			tk.mg_wanted = true
			mg_ticks += 1
		else:
			mg_held += 1


## Pure: may the driver's shell go? The gunner's own rule (ShermanRules.shell_allowed) on the burst the target would
## give AND on the point the barrel's line meets now (where the driver's shell really goes), and a target in it.
static func shell_ok(burst: Vector3, line_at: Vector3, dead: Array, friends: Array, hull: Transform3D, muzzle: Vector3, a: Dictionary) -> bool:
	if not ShermanRules.shell_allowed(burst, dead, friends, hull, muzzle, a):
		return false
	if not ShermanRules.shell_allowed(line_at, dead, friends, hull, muzzle, a):
		return false
	return ShermanRules.shell_has_target(line_at, dead, a) or ShermanRules.shell_has_target(burst, dead, a)


## Pure: no friendly within `lane` of the machine gun's line from..to (their chest height).
static func mg_line_clear(from: Vector3, to: Vector3, friends: Array, lane: float) -> bool:
	for p: Vector3 in friends:
		if ShermanRules.lane_dist(p + Vector3.UP * 1.0, from, to) < lane:
			return false
	return true


# ================================================================== the hull

## Every grid_m point of the map's drive boxes where the hull may stand (bow north or east), the zones looked up once.
static func stand_grid(tank: ShermanTank) -> PackedVector3Array:
	return stand_grid_for(tank.ground, tank.global_position.y, tank.get_tree(), float(GLData.table("vehicle_bots").get("tank", {}).get("grid_m", 4.0)))


## The same for a map's ground block `g` at height `y` (the zones looked up in `tree` when the block names zones).
static func stand_grid_for(g: Dictionary, y: float, tree: SceneTree, step: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var boxes: Array = g.get("drive_boxes", [])
	step = maxf(1.0, step)
	var zoned: bool = not (g.get("drive_zones", []) as Array).is_empty() and tree != null
	for b: Variant in boxes:
		var bx: Array = b
		if bx.size() < 4:
			continue
		var x: float = float(bx[0]) + step * 0.5
		while x < float(bx[2]):
			var z: float = float(bx[1]) + step * 0.5
			while z < float(bx[3]):
				var p: Vector3 = Vector3(x, y, z)
				for yaw: float in [0.0, PI * 0.5]:
					var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), p)
					var zones: Array = []
					if zoned:
						for pt: Vector3 in ShermanRules.footprint(xf):
							zones.append(ZoneVolume.zone_at(tree, pt + Vector3.UP * 0.6))
					if ShermanRules.may_stand(xf, zones, g):
						out.append(p)
						break
				z += step
			x += step
	return out


## Pure: what standing at `c` is worth (lower is better): standoff_m from the pack, travel from `from`, never within
## friend_clear_m of a friendly or revive_clear_m of a downed one (INF).
static func stand_score(c: Vector3, from: Vector3, pack: Vector3, friends: Array, k: Dictionary) -> float:
	for fr: Dictionary in friends:
		var d: float = ShermanRules.flat(c, fr["pos"])
		if d < float(k.get("friend_clear_m", 6.0)) or (bool(fr.get("downed", false)) and d < float(k.get("revive_clear_m", 7.0))):
			return INF
	var s: float = float(k.get("travel_w", 0.15)) * ShermanRules.flat(c, from)
	if pack != Vector3.INF:
		s += absf(ShermanRules.flat(c, pack) - float(k.get("standoff_m", 16.0)))
	return s


func _pack() -> Vector3:
	var pts: PackedVector3Array = PackedVector3Array()
	for e: Dictionary in _dead:
		pts.append(e["pos"])
	var p: Dictionary = JetBotPilot.thickest(pts, n("pack_r_m", 10.0), 1)
	return p["pos"] if not p.is_empty() else Vector3.INF


func _replan() -> void:
	replans += 1
	var here: Vector3 = tk.global_position
	var pk: Vector3 = _pack()
	var stay: float = stand_score(here, here, pk, _friends, cfg)
	# the best few by score, then the first the hull can drive to in a straight line (it has no path planner: a point
	# behind a wall would only get it stuck)
	var picks: Array = []
	for c: Vector3 in _grid:
		if _black.has(Vector3i(c)):
			continue
		var s: float = stand_score(c, here, pk, _friends, cfg)
		if is_finite(s) and (not is_finite(stay) or s < stay - n("move_gain", 3.0)):
			picks.append([s, c])
	dest = Vector3.INF   # (staying is as good, unless a pick below is reachable)
	if picks.is_empty():
		return
	picks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i: int in mini(picks.size(), int(n("line_tries", 5))):
		var c: Vector3 = picks[i][1]
		if _line_clear(here, c):
			dest = c
			return
		_black[Vector3i(c)] = n("blacklist_s", 12.0)


## Can the hull drive from `a` to `b` in a straight line (the tank's own may_be_at every line_step_m, on that heading)?
func _line_clear(a: Vector3, b: Vector3) -> bool:
	var d: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var len: float = d.length()
	if len < 0.5:
		return true
	var yaw: float = atan2(-d.x, -d.z)
	var step: float = maxf(0.5, n("line_step_m", 2.0))
	var t: float = step
	while t < len + step * 0.5:
		var p: Vector3 = a + d * minf(1.0, t / len)
		if not tk.may_be_at(Vector3(p.x, tk.global_position.y, p.z), yaw):
			return false
		t += step
	return true


## Pure: the points of `grid` not within `r` of any of `pts`.
static func without_near(grid: PackedVector3Array, pts: PackedVector3Array, r: float) -> PackedVector3Array:
	if pts.is_empty():
		return grid
	var out: PackedVector3Array = PackedVector3Array()
	for c: Vector3 in grid:
		var ok: bool = true
		for q: Vector3 in pts:
			if ShermanRules.flat(c, q) < r:
				ok = false
				break
		if ok:
			out.append(c)
	return out


func _drive(delta: float) -> void:
	if _replan_t <= 0.0:
		_replan_t = n("replan_s", 1.0)
		_replan()
	if _back_t > 0.0:
		_back_t -= delta
		state = St.BACK
		wants_move = true
		tk.input_override = Vector3(0.0, _back_dir, 0.0)
		_yaw_prev = tk.rotation.y
		return
	var here: Vector3 = tk.global_position
	if dest == Vector3.INF or ShermanRules.flat(here, dest) < n("arrive_m", 2.0):
		state = St.HOLD
		wants_move = false
		_still_t = 0.0
		tk.input_override = Vector3.ZERO
		return
	state = St.DRIVE
	var r: Vector2 = steer_to(here, tk.rotation.y, dest, cfg)
	var throttle: float = r.y
	if throttle > 0.0 and _friend_ahead():
		throttle = 0.0
	wants_move = absf(throttle) > 0.01 or absf(r.x) > 0.01
	tk.input_override = Vector3(r.x, throttle, 0.0)
	# stuck: asking to move (a roll or a pivot) and neither rolling nor turning (a refused pivot counts: it once sat
	# pivoting into a wall for the whole fight)
	var turned: float = absf(wrapf(tk.rotation.y - _yaw_prev, -PI, PI))
	_yaw_prev = tk.rotation.y
	if still_tick(wants_move, tk.speed, turned, cfg):
		_still_t += delta
		stuck_s += delta
		if _still_t > n("stuck_s", 2.0):
			_black[Vector3i(dest)] = n("blacklist_s", 12.0)
			dest = Vector3.INF
			_still_t = 0.0
			_back_t = n("reverse_s", 1.2)
			_replan_t = n("reverse_s", 1.2)
			# back off the way the hull may go: astern, else ahead
			var yaw: float = tk.rotation.y
			var fwd: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw)) * n("back_probe_m", 1.0)
			_back_dir = back_dir(tk.may_be_at(here - fwd, yaw), tk.may_be_at(here + fwd, yaw))
			unstick_count += 1
	else:
		_still_t = 0.0


## Pure: one tick of being stuck: asked to move (a roll or a pivot) and the hull neither rolling nor turning.
static func still_tick(wants: bool, speed: float, turned_rad: float, k: Dictionary) -> bool:
	return wants and absf(speed) < 0.15 and turned_rad < float(k.get("still_turn_rad", 0.001))


## Pure: which way to back off when stuck: astern (-1) if the hull may go there or may not go ahead either, else ahead.
static func back_dir(may_astern: bool, may_ahead: bool) -> float:
	return -1.0 if may_astern or not may_ahead else 1.0


## Pure: (steer, throttle) to drive a hull at `pos`, heading `yaw` (rotation.y), toward `to`: steer by the heading
## error (right positive: the hull turns by -steer), full throttle inside drive_cone_deg, else a pivot; slower near it.
static func steer_to(pos: Vector3, yaw: float, to: Vector3, k: Dictionary) -> Vector2:
	var d: Vector3 = to - pos
	d.y = 0.0
	var want: float = atan2(-d.x, -d.z)
	var err: float = wrapf(want - yaw, -PI, PI)
	var steer: float = clampf(-err * float(k.get("steer_gain", 2.0)), -1.0, 1.0)
	var thr: float = 0.0
	if absf(err) < deg_to_rad(float(k.get("drive_cone_deg", 35.0))):
		thr = clampf(d.length() / maxf(0.5, float(k.get("slow_m", 6.0))), 0.3, 1.0)
	return Vector2(steer, thr)


func _friend_ahead() -> bool:
	var inv: Transform3D = tk.global_transform.affine_inverse()
	for p: Vector3 in _friend_pts:
		var l: Vector3 = inv * p
		if absf(l.x) < n("stop_side_m", 2.2) and l.z < -2.9 and l.z > -2.9 - n("stop_ahead_m", 5.0):
			return true
	return false
