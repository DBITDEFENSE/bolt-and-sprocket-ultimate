class_name BotRocketJump
extends RefCounted
## T-406 (the owner: "while in bot mode, if the bot ever gets stuck have it use jetpack perk if it needs too"). The
## game's jetpack is Rocket Man's Rocket Jump (perks.json rocket_man, RocketJump, Player.try_rocket_jump: a charge at
## the feet throws the holder up about 2.6 m and along the stick, on the ground or once per airtime in the air; each
## use spends a charge that comes back after the tier's cooldown). This is the bot-mode agent's use of it: the rung
## after BotLocomotion's own stuck ladder (re-plan, the nudge). Once the ladder has nudged and the body has not left
## the stuck spot for after_nudge_s, an agent holding Rocket Man presses it the way a player does (the stick toward
## the path point aim_ahead_m on, or toward the nearest navmesh point with no path), steers the flight, may press a
## second charge near the top when a wall still holds it, and re-plans from where it lands. Without the perk, being
## stuck buy_after_stuck times in the match puts Rocket Man next in the agent's plan (AgentPlan.current_for, when it
## fits the spend order). Numbers: data/gravelight/ai/player_bot.json "rocket_unstick" (its _doc). One per PlayerBot
## (kept across switch-ons: the counts are the match's); BotLocomotion.rocket points here for the agent only, so the
## squad bots never use it (the Player refuses their rocket jump anyway: Player.try_rocket_jump).
## The pure rules (verdict, buy_wanted, aim_along, landing_illegal) are unit-tested: test_t406_botmode_rocket.gd.

const PERK: StringName = &"rocket_man"
const MASK_WORLD: int = 1 | (1 << 8)   # world | doors (BotLocomotion.MASK_WORLD)
const HEAD_Y: float = 1.7              # the ray up starts here (in the capsule: hit_from_inside is off)
const EVAL_S: float = 0.25             # the full check (ray, navmesh, bounds) at most this often while stuck

enum F { IDLE, ARMED, FLYING, ROOF }

var player: Player = null
var c: Dictionary = {}
## The match's counts (tests, the note, the status line).
var episodes: int = 0              # stuck episodes (a ladder past after_nudge_s counts once), owned or not
var uses: int = 0                  # rocket jumps pressed to come free (an air second counts too)
var flights: int = 0               # flights started
var freed: int = 0                 # flights that landed free_m or more from the take-off
var put_back: int = 0              # landings that went back to the take-off (a shut zone, a roof)
var refused: Dictionary = {}       # verdict -> count (each episode's first "no" for an agent holding the perk)
var planned: bool = false          # the purchase went into the plan (logged once)
var bought_logged: bool = false
var last_line: String = ""

var _f: int = F.IDLE
var _aim: Vector3 = Vector3.INF
var _how: String = ""
var _from: Vector3 = Vector3.INF
var _from_zone: StringName = &""
var _fly_t: float = 0.0
var _gap_t: float = 0.0
var _counted: bool = false         # this ladder's episode is counted
var _told: bool = false            # this ladder's refusal is logged
var _buy_check_t: float = 0.0
var _roof_t: float = 0.0
var _eval_t: float = 0.0
var _reach: bool = false
var _reach_t: float = -INF
var _roofed: bool = false        # this flight has had its walk off a top


static func cfg() -> Dictionary:
	return BotAIData.table("player_bot").get("rocket_unstick", {}) as Dictionary


func setup(p: Player) -> void:
	player = p
	c = cfg()
	_f = F.IDLE


func _n(key: String, dflt: float) -> float:
	return float(c.get(key, dflt))


# ================================================================== the pure rules

## Pure: may the agent rocket-jump out now? &"use", or why not. `s`: stuck (the ladder has nudged and not escaped),
## since_nudge_s, downed, vehicle (carried: a vehicle, a ladder, a zip line, the horse), climbing (mantling, a wall
## run), event (&"cutscene" / &"takedown" / &"" ), playing, has_perk, charges, on_floor, headroom_m, aim_ok, in_bounds,
## zone_ok, gap_ok. `cc`: the rocket_unstick table.
static func verdict(s: Dictionary, cc: Dictionary) -> StringName:
	if not bool(cc.get("enabled", true)):
		return &"off"
	if not bool(s.get("stuck", false)):
		return &"not_stuck"
	if float(s.get("since_nudge_s", 0.0)) < float(cc.get("after_nudge_s", 2.0)):
		return &"not_yet"
	if not bool(s.get("playing", true)):
		return &"not_playing"
	if bool(s.get("downed", false)):
		return &"downed"
	if bool(s.get("vehicle", false)):
		return &"vehicle"
	if bool(s.get("climbing", false)):
		return &"climbing"
	if StringName(str(s.get("event", ""))) != &"":
		return StringName(str(s["event"]))
	if not bool(s.get("has_perk", false)):
		return &"no_perk"
	if int(s.get("charges", 0)) <= 0:
		return &"no_charge"
	if not bool(s.get("gap_ok", true)):
		return &"not_yet"
	if not bool(s.get("on_floor", true)):
		return &"airborne"
	if float(s.get("headroom_m", INF)) < float(cc.get("min_headroom_m", 2.0)):
		return &"no_headroom"
	if not bool(s.get("aim_ok", true)):
		return &"no_aim"
	if not bool(s.get("in_bounds", true)):
		return &"off_map"
	if not bool(s.get("zone_ok", true)):
		return &"shut_zone"
	return &"use"


## Pure: does Rocket Man go next in the plan? `episodes` stuck this match, `owns` it already, `on_map` its machine
## stands here, `cur_firm` the plan's current step is firm, `cap_left` perk slots free, `plan_perks_left` perks the
## plan still has to buy, `scrip` / `price` / `keep` (reserve.min_scrip), `round_n` / `min_round` (perk_min_round).
static func buy_wanted(episodes_n: int, owns: bool, on_map: bool, cur_firm: bool, cap_left: int, plan_perks_left: int,
		scrip: int, price: int, keep: int, round_n: int, min_round: int, cc: Dictionary) -> bool:
	if not bool(cc.get("enabled", true)) or not bool(cc.get("buy", true)):
		return false
	if owns or not on_map or cur_firm or price < 0:
		return false
	if episodes_n < int(cc.get("buy_after_stuck", 2)):
		return false
	if round_n < min_round:
		return false
	if cap_left <= plan_perks_left:
		return false   # (it would take the slot of a perk the plan still buys)
	return scrip >= price + keep + int(cc.get("buy_extra_keep", 0))


## Pure: the point `ahead_m` along `path` (path[0] is where the body stands: BotLocomotion.debug_path) on the flat,
## at the path's height there; its last point when shorter; INF with no path past the body.
static func aim_along(path: PackedVector3Array, ahead_m: float) -> Vector3:
	if path.size() < 2:
		return Vector3.INF
	var acc: float = 0.0
	for i: int in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
		if acc + seg >= ahead_m and seg > 0.0001:
			return a.lerp(b, (ahead_m - acc) / seg)
		acc += seg
	return path[path.size() - 1]


## Pure: a landing that must not stand (the human's chain-move rule, Player.pk_illegal_landing): a shut zone other
## than the one it took off from, outside every zone after taking off in one, or more than `dy` over the navmesh
## (`nav_y`) and over the take-off.
static func landing_illegal(from_zone: StringName, land_zone: StringName, land_zone_open: bool, has_zones: bool,
		land_y: float, nav_y: float, from_y: float, dy: float) -> bool:
	if has_zones:
		if land_zone == &"" and from_zone != &"":
			return true
		if land_zone != &"" and land_zone != from_zone and not land_zone_open:
			return true
	return land_y - nav_y > dy and land_y - from_y > dy


# ================================================================== the charges

## The holder's charges while the agent drives the body (Player.rocket_jump_tick does this for a human; the Player's
## own frame skips it while bot_driven): they follow the perk, recharge, and the air use comes back on the floor.
func tick_charges(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.carry != null and _f != F.IDLE:
		_f = F.IDLE   # (into a vehicle mid-flight: the vehicle's pilot drives now)
	var n: Dictionary = RocketJump.numbers(player.player_id)
	var want: int = int(n.get("charges", 0))
	if want != player.rj_max:
		player.rj_charges = want if player.rj_max <= 0 else clampi(player.rj_charges + (want - player.rj_max), 0, want)
		player.rj_max = want
		if player.rj_charges >= player.rj_max:
			player.rj_cd = 0.0
	if player.rj_max > 0 and player.rj_charges < player.rj_max:
		var r: Array = RocketJump.recharge(player.rj_charges, player.rj_max, player.rj_cd, float(n["cooldown"]), delta)
		player.rj_charges = int(r[0])
		player.rj_cd = float(r[1])
	if player.is_on_floor():
		player.set(&"_rj_air_used", false)
	_gap_t = maxf(0.0, _gap_t - delta)
	_buy_check_t -= delta
	if _buy_check_t <= 0.0:
		_buy_check_t = 0.5
		if planned and not bought_logged and PerkManager.has_perk(player.player_id, PERK):
			bought_logged = true
			_log("[botmode] bought %s for its rocket jump (stuck %d times this match): the next time it is stuck it jumps out" % [PerkManager.display_name(PERK), episodes])


# ================================================================== the locomotion's hooks

## The stuck ladder is counting (BotLocomotion._tick_stuck_ladder: it has nudged and the body is still in the stuck
## spot). Counts the episode and, when the verdict says so, arms the press for the next frame.
func stuck_tick(loco: BotLocomotion, delta: float) -> void:
	if _f != F.IDLE or player == null:
		return
	_eval_t -= delta
	var since: float = loco.ladder_s()
	if since < _n("after_nudge_s", 2.0):
		_counted = false
		_told = false
		return
	if not _counted:
		_counted = true
		episodes += 1
	var s: Dictionary = state(loco, false)   # (the cheap half first: no ray, no navmesh query for an agent without the perk)
	var v: StringName = verdict(s, c)
	if v == &"use":
		if _eval_t > 0.0:
			return   # (the ray and the navmesh queries at most every EVAL_S while it waits on them)
		_eval_t = EVAL_S
		s = state(loco, true)
		v = verdict(s, c)
	if v == &"use":
		_arm(loco, s)
		return
	if v == &"not_yet" or v == &"no_perk":
		return
	if not _told:
		_told = true
		refused[v] = int(refused.get(v, 0)) + 1
		_log("[botmode] stuck %.0f s at %s: no jetpack (%s)" % [loco.stuck_s(), _pos_text(player.global_position), _why_not(v, s)])


## The state the verdict reads, from the body and the world (`full` false: the body only; the aim, the ray and the
## bounds are taken as fine).
func state(loco: BotLocomotion, full: bool = true) -> Dictionary:
	var p: Player = player
	var aim: Dictionary = aim_for(loco) if full else {}
	var pt: Vector3 = aim.get("point", Vector3.INF)
	var ev: StringName = &""
	if GameState.has_flag(&"cutscene"):
		ev = &"cutscene"
	elif p.has_meta(Takedowns.META) and (p.get_meta(Takedowns.META) as Takedowns.State).active:
		ev = &"takedown"
	return {
		"stuck": loco.ladder_s() > 0.0, "since_nudge_s": loco.ladder_s(),
		"playing": GameState.phase == GameState.Phase.PLAYING,
		"downed": p.downed or p.last_stand or p.spectating,
		"vehicle": p.carry != null,
		"climbing": p.mantling or p.wallrunning or p.diving,
		"event": ev,
		"has_perk": PerkManager.has_perk(p.player_id, PERK) and p.rj_max > 0,
		"charges": p.rj_charges,
		"gap_ok": _gap_t <= 0.0,
		"on_floor": p.is_on_floor(),
		"headroom_m": headroom() if full else INF,
		"aim_ok": pt.is_finite() or not full,
		"in_bounds": not full or (pt.is_finite() and in_bounds(pt)),
		"zone_ok": not full or (pt.is_finite() and zone_ok(pt)),
		"aim": pt, "how": str(aim.get("how", "")),
	}


## Where to throw the body: the path point aim_ahead_m on; with no path past the body, the nearest navmesh point
## (to the body when it stands off the navmesh, else to the goal). {point, how}; point INF when there is nowhere.
func aim_for(loco: BotLocomotion) -> Dictionary:
	var me: Vector3 = player.global_position
	var a: Vector3 = aim_along(loco.debug_path(), _n("aim_ahead_m", 3.0))
	if a.is_finite() and Vector2(a.x - me.x, a.z - me.z).length() > 0.5:
		return {"point": a, "how": "toward the path %.0f m on" % _n("aim_ahead_m", 3.0)}
	var nav: RID = player.get_world_3d().navigation_map
	var here: Vector3 = NavigationServer3D.map_get_closest_point(nav, me)
	var q: Vector3 = here
	var how: String = "toward the navmesh beside it (no path)"
	if Vector2(here.x - me.x, here.z - me.z).length() <= 0.55 and loco.current_target().is_finite():
		q = NavigationServer3D.map_get_closest_point(nav, loco.current_target())
		how = "toward the nearest navmesh point to its goal (no path)"
	if Vector2(q.x - me.x, q.z - me.z).length() <= 0.5:
		return {"point": Vector3.INF, "how": ""}
	return {"point": q, "how": how}


## Metres clear over the head (one ray up, min_headroom_m long + a little; the full length when nothing is there).
func headroom() -> float:
	var want: float = _n("min_headroom_m", 2.0) + 0.5
	var from: Vector3 = player.global_position + Vector3.UP * HEAD_Y
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * want, MASK_WORLD, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	return want if hit.is_empty() else from.distance_to(hit["position"] as Vector3)


## The aim and the top of the throw stay on the map (BoundsGuard's bounds; any spot without a guard).
func in_bounds(pt: Vector3) -> bool:
	var g: BoundsGuard = player.get_tree().get_first_node_in_group(&"bounds_guard") as BoundsGuard
	if g == null or not g.ready_done or not g.enabled:
		return true
	var b: Dictionary = g.bounds()
	var top: Vector3 = player.global_position + Vector3.UP * 3.0
	return BoundsGuard.verdict(pt, 0.0, 0.0, false, b) == &"" and BoundsGuard.verdict(top, 0.0, 0.0, false, b) == &""


## The aim is not in a shut zone (other than the one it stands in), nor outside every zone when it stands in one.
func zone_ok(pt: Vector3) -> bool:
	var tree: SceneTree = player.get_tree()
	if tree.get_nodes_in_group(&"zone_volumes").is_empty():
		return true
	var here: StringName = ZoneVolume.zone_at(tree, player.global_position + Vector3.UP * 0.2)
	var there: StringName = ZoneVolume.zone_at(tree, pt + Vector3.UP * 0.2)
	return not landing_illegal(here, there, there == &"" or GameState.is_zone_open(there), true, 0.0, 0.0, 0.0, 1.0)


func _arm(loco: BotLocomotion, s: Dictionary) -> void:
	_f = F.ARMED
	_aim = s["aim"]
	_how = str(s["how"])
	_from = player.global_position
	_from_zone = ZoneVolume.zone_at(player.get_tree(), _from + Vector3.UP * 0.2)
	_fly_t = 0.0
	_roofed = false
	_log("[botmode] stuck %.0f s at %s: jetpack (%s's rocket jump, up and %s; charge %d of %d)" % [loco.stuck_s(), _pos_text(_from),
		PerkManager.display_name(PERK), _how, player.rj_charges, player.rj_max])


## The locomotion steers the body itself this frame (armed, in a flight's first max_burn_s, walking off a top).
func steering() -> bool:
	return _f == F.ARMED or _f == F.ROOF or (_f == F.FLYING and _fly_t < _n("max_burn_s", 2.0))


## The stick while steering: toward the aim, on the flat (world space).
func wish(me: Vector3) -> Vector3:
	if not _aim.is_finite():
		return Vector3.ZERO
	var d: Vector3 = Vector3(_aim.x - me.x, 0.0, _aim.z - me.z)
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


## After the body's movement this frame (Player.drive_bot read the stick toward the aim): the press, the air second,
## the landing.
func after_body(loco: BotLocomotion, delta: float) -> void:
	if _f == F.IDLE or player == null:
		return
	if player.downed or player.carry != null:
		_f = F.IDLE
		return
	if _f == F.ARMED:
		if not player.is_on_floor() or not player.try_rocket_jump():
			_f = F.IDLE   # (the Player said no this frame: the ladder carries on, the next try after the gap)
			_gap_t = _n("retry_gap_s", 0.6)
			return
		_f = F.FLYING
		_fly_t = 0.0
		uses += 1
		flights += 1
		return
	if _f == F.ROOF:
		# up on top of what held it (a wall, a crate stack): it walks off toward the aim; a top it is still on after
		# roof_walk_s is a roof, and the landing goes back as the human's chain-move rule sends it
		_roof_t += delta
		if not player.is_on_floor():
			_f = F.FLYING
			_fly_t = 0.16
		elif _roof_t > _n("roof_walk_s", 1.0):
			_put_back(loco, "it stayed up on top")
		return
	_fly_t += delta
	var flat_from: float = Vector2(player.global_position.x - _from.x, player.global_position.z - _from.z).length()
	if bool(c.get("air_second", true)) and _fly_t > 0.2 and _fly_t < _n("max_burn_s", 2.0) and not player.is_on_floor() \
			and player.velocity.y <= _n("air_press_vy", 0.5) and flat_from < _n("air_blocked_m", 0.8) and player.rj_charges > 0 \
			and not bool(player.get(&"_rj_air_used")):
		if player.try_rocket_jump():
			uses += 1
			_log("[botmode] still against it at the top: the second charge (%d left)" % player.rj_charges)
	if _fly_t > 0.15 and player.is_on_floor() and not player.mantling:
		_land(loco, flat_from)
	elif _fly_t > _n("max_burn_s", 2.0) * 3.0:
		_land(loco, flat_from)   # (still in the air long after: the bounds guard's business; the ladder takes over)


func _land(loco: BotLocomotion, flat_from: float) -> void:
	_f = F.IDLE
	_gap_t = _n("retry_gap_s", 0.6)
	var at: Vector3 = player.global_position
	var tree: SceneTree = player.get_tree()
	var has_zones: bool = not tree.get_nodes_in_group(&"zone_volumes").is_empty()
	var lz: StringName = ZoneVolume.zone_at(tree, at + Vector3.UP * 0.2) if has_zones else &""
	var nav_y: float = NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, at).y
	var dy: float = float(((GLData.table("movement") as Dictionary).get("parkour", {}) as Dictionary).get("nav_guard_dy", 1.8))
	if landing_illegal(_from_zone, lz, lz == &"" or GameState.is_zone_open(lz), has_zones, 0.0, 0.0, 0.0, 1.0):
		_put_back(loco, "a shut zone" if lz != &"" else "outside the zones")
		return
	if landing_illegal(_from_zone, lz, true, false, at.y, nav_y, _from.y, dy):
		if not _roofed:
			_roofed = true
			_f = F.ROOF
			_roof_t = 0.0
			_log("[botmode] up on top of it (%.1f m over the navmesh): it walks off toward the way out" % (at.y - nav_y))
			return
		_put_back(loco, "over the navmesh, a roof")
		return
	var gained: float = Vector2(_aim.x - _from.x, _aim.z - _from.z).length() - Vector2(_aim.x - at.x, _aim.z - at.z).length() if _aim.is_finite() else 0.0
	var free: bool = flat_from >= _n("free_m", 2.0) or gained >= _n("free_gain_m", 1.0)
	if free:
		freed += 1
		_log("[botmode] came free: landed %.1f m from the take-off (%.1f m on toward its way out) at %s; it plans again from there" % [flat_from, gained, _pos_text(at)])
	else:
		_log("[botmode] landed %.1f m from the take-off: still stuck, the next charge when it is back" % flat_from)
	loco.rocket_landed(free)


## A landing that may not stand: back to the take-off (Player._pk_landed does the same for a human's chain move).
func _put_back(loco: BotLocomotion, why: String) -> void:
	_f = F.IDLE
	_gap_t = _n("retry_gap_s", 0.6)
	player.global_position = _from
	player.velocity = Vector3.ZERO
	put_back += 1
	_log("[botmode] the rocket jump landed where it may not stand (%s): back where it took off" % why)
	loco.rocket_landed(false)


# ================================================================== the purchase (AgentPlan.current_for)

## The step that goes ahead of the plan's current one `cur` ({} none): Rocket Man, for its rocket jump, once the
## agent has been stuck buy_after_stuck times this match and it fits the spend order (buy_wanted). Logged once.
func plan_step(brain: BotBrain, cur: Dictionary, steps: Array, st: Dictionary) -> Dictionary:
	if player == null or not bool(c.get("buy", true)) or episodes < int(c.get("buy_after_stuck", 2)):
		return {}
	var pid: int = player.player_id
	if PerkManager.has_perk(pid, PERK) or PerkManager.perk_data(PERK).is_empty():
		return {}
	var machine: PerkMachine = null
	for n: Node in brain.get_tree().get_nodes_in_group(&"perk_machines"):
		if n is PerkMachine and (n as PerkMachine).perk_id == PERK:
			machine = n as PerkMachine
			break
	var on_map: bool = machine != null
	var left: int = 0
	for s: Variant in steps:
		var step: Dictionary = s as Dictionary
		if step.has("perk") and not AgentPlan.step_done(step, st):
			left += 1
	var eco: Dictionary = BotAIData.table("economy")
	var keep: int = int((eco.get("reserve", {}) as Dictionary).get("min_scrip", 300))
	var price: int = PerkManager.price(PERK)
	var cap_left: int = PerkManager.cap_for(pid) - PerkManager.capped_count(pid)
	if not buy_wanted(episodes, false, on_map, bool(cur.get("firm", false)), cap_left, left, Economy.get_scrip(pid), price, keep,
			RoundManager.current_round, int(eco.get("perk_min_round", 2)), c):
		return {}
	if not _reach_ok(brain, machine):
		return {}   # (a step it cannot walk to would hold back the plan's own: only once it can go there, or to the door on the way)
	var why: String = "stuck %d times this match: its rocket jump gets it out" % episodes
	if not planned:
		planned = true
		_log("[botmode] stuck %d times this match: %s goes next in the plan (%d Scrip of %d; the plan's own next step %s waits)" % [episodes,
			PerkManager.display_name(PERK), price, Economy.get_scrip(pid), str(cur) if not cur.is_empty() else "(none)"])
	return {"perk": String(PERK), "why": why}


## The machine (or the closed door on the way to it, AgentPlan.errand_for's rule) can be walked to from here and the
## agent has not given it up a moment ago (BotBrain.shop_skipped). BotBrain caches the stand; this asks every 2 s.
func _reach_ok(brain: BotBrain, pm: PerkMachine) -> bool:
	var now: float = brain.squad.time() if brain.squad != null else 0.0
	if now < _reach_t:
		return _reach
	_reach_t = now + 2.0
	_reach = false
	if pm == null or not pm.can_interact(player) or not pm.is_powered() or brain.shop_skipped(pm):
		return false
	if brain.shop_stand(pm) != Vector3.INF:
		_reach = true
	elif brain.economy != null:
		var gate: BuyDoor = brain.economy.door_toward(BotBrain._front_of(pm))
		_reach = gate != null and gate.can_interact(player)
	return _reach


# ================================================================== helpers

func status_text() -> String:
	return "rocket unstick: stuck %d, flights %d, free %d, back %d, presses %d, refused %s" % [episodes, flights, freed, put_back, uses, str(refused)]


func _why_not(v: StringName, s: Dictionary) -> String:
	match v:
		&"no_headroom":
			return "no headroom: %.1f m over the head" % float(s.get("headroom_m", 0.0))
		&"no_charge":
			return "Rocket Man is recharging"
		&"off_map":
			return "the throw would leave the map"
		&"shut_zone":
			return "the way out leads into a shut zone"
		&"no_aim":
			return "nowhere to aim"
		&"airborne":
			return "in the air"
	return String(v)


static func _pos_text(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z]


func _log(line: String) -> void:
	last_line = line
	print(line)
