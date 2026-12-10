extends Node
## T-406 headless probe: in bot mode a wedged agent gets out with the jetpack (Rocket Man's rocket jump, BotRocketJump).
## Map 0, solo, bot mode on. The probe finds an open spot on the navmesh (sky above, nothing within 9 m) and builds a
## ring of colliders round the agent there (2.0 m high, open above, added after the navmesh bake, so every path out runs
## through it: the agent's own walk, re-plan and nudges cannot get it out, and a bot's mantle stops at 1.3 m). The
## agent's own BotLocomotion (stuck ladder and all) walks to a point 7 m off; its brain sleeps meanwhile, the way
## PlayerBot's board_tank walk drives it, so the goal stays put (the brain picks its own goals in play).
##   1. no Rocket Man: it does not crash, never presses a rocket jump, and does what it did before (the ladder's
##      re-plan and nudges), stuck in the ring
##   2. no Rocket Man, wedged a second time: two stuck episodes; with the Scrip and the machine in reach (the probe
##      stands it 3 m in front of the machine in the V2 dugout), Rocket Man goes next in its plan (AgentPlan.current_for
##      gives {perk: rocket_man, why: "stuck 2 times ..."}) and the errand's label names the reason
##   3. with Rocket Man: it comes out by rocket jump within a few seconds (the "[botmode] stuck N s at ...: jetpack"
##      line), lands outside the ring, plans again from there and walks on to its goal
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_botmode_rocket.tscn
## Prints "[t406] ..." lines and RESULT PASS/FAIL (exit code 0/1).

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const RING_R: float = 1.6       # inner radius
const RING_H: float = 2.0
const RING_T: float = 0.3
const RING_N: int = 16
const GOAL_M: float = 7.0
const FREE_WITHIN_S: float = 12.0

var _map: MapRoot
var _t: float = 0.0
var _phase: int = 0
var _phase_t: float = 0.0
var _fails: PackedStringArray = []
var _timeout: float = 240.0
var _done: bool = false
var _spot: Vector3 = Vector3.INF
var _goal: Vector3 = Vector3.INF
var _ring: StaticBody3D = null
var _kill_t: float = 0.0
var _fired0: int = 0
var _nudges0: int = 0
var _free_t: float = -1.0
var _loco: BotLocomotion = null
var _rj: BotRocketJump = null
var _trace_t: float = 0.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--timeout="):
			_timeout = float(a.substr(10))
	ProfileSave.path = "user://_qa_botmode_rocket_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_botmode_rocket_settings.cfg"
	GLSettings.values["bot_local_ai"] = false   # the scripted planner: no Ollama
	GLSettings.values["homage_bosses"] = false
	(GLData.table("squads")["global"] as Dictionary)["chance_per_round"] = 0.0   # no friendly patrol (T-395)
	GameState.character_id = &"peg"
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	GameState.god_mode = true   # (the probe measures the way out, not the fight)
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)


func _check(cond: bool, what: String) -> void:
	print("[t406] %-86s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _pb() -> PlayerBot:
	return PlayerBot.of(get_tree())


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _physics_process(delta: float) -> void:
	if _done or _map == null or not _map.is_inside_tree():
		return
	_t += delta
	_phase_t += delta
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _t > _timeout:
		_check(false, "finished within %.0f s (stuck in phase %d)" % [_timeout, _phase])
		_finish()
		return
	var p: Player = _map.player
	_kill_t -= delta
	if _phase >= 1 and _kill_t <= 0.0 and _map.director != null:
		_kill_t = 1.0
		_map.director.kill_all(true)
	match _phase:
		0:
			if p != null and p.is_inside_tree() and GameState.phase == GameState.Phase.PLAYING and _pb() != null and _phase_t > 1.5 \
					and NavigationServer3D.map_get_iteration_id(p.get_world_3d().navigation_map) > 0:
				_check(_pb().set_on(true, "smoke"), "bot mode on")
				var pb: PlayerBot = _pb()
				_loco = pb.brain.loco as BotLocomotion
				_rj = pb.rocket
				_check(_loco != null and _rj != null and _loco.rocket == _rj, "the agent's locomotion carries the rocket rung")
				pb.brain.process_mode = Node.PROCESS_MODE_DISABLED   # (the goal stays put: driven from here, as board_tank does)
				RoundManager.debug_set_round(3)
				if not _find_spot(p):
					_check(false, "an open spot on Map 0's navmesh")
					_finish()
					return
				print("[t406] the ring at %s, the goal at %s (%.1f m)" % [str(_spot.snapped(Vector3.ONE * 0.1)), str(_goal.snapped(Vector3.ONE * 0.1)), _flat(_spot, _goal)])
				_wedge(p)
				_fired0 = p.rj_fired
				_nudges0 = _loco.nudges
				_phase = 1
				_phase_t = 0.0
		1, 2:
			_drive(delta)
			var enough: bool = _phase_t >= 10.0 if _phase == 1 else (_rj.episodes >= 2 and _phase_t >= 1.0) or _phase_t >= 12.0
			if enough:
				_check(p.rj_fired == _fired0 and _rj.flights == 0, "no Rocket Man (wedge %d): no rocket jump pressed" % _phase)
				_check(_flat(p.global_position, _spot) < RING_R, "no Rocket Man: still in the ring after %.0f s (%.1f m from its middle)" % [_phase_t, _flat(p.global_position, _spot)])
				if _phase == 1:
					_check(_loco.nudges > _nudges0, "it does what it did before: %d nudges, re-plans (the ladder)" % (_loco.nudges - _nudges0))
					_check(_rj.episodes >= 1, "a stuck episode counted (%d)" % _rj.episodes)
					_wedge(p)   # a fresh goal: a second episode
					_phase = 2
					_phase_t = 0.0
				else:
					_check(_rj.episodes >= 2, "stuck twice this match (%d)" % _rj.episodes)
					Economy.grant_raw(1, 6000)
					var br: BotBrain = _pb().brain
					var far_step: Dictionary = AgentPlan.current_for(br)
					print("[t406] the plan's step from the ring (Scrip %d): %s" % [Economy.get_scrip(1), str(far_step)])
					var pm: PerkMachine = null
					for n: Node in get_tree().get_nodes_in_group(&"perk_machines"):
						if n is PerkMachine and (n as PerkMachine).perk_id == &"rocket_man":
							pm = n as PerkMachine
					_check(pm != null, "Rocket Man's machine stands on Map 0")
					if pm != null:
						var gate: BuyDoor = br.economy.door_toward(BotBrain._front_of(pm)) if br.economy != null else null
						print("[t406] Rocket Man's machine at %s: usable %s, powered %s; from the ring: a stand on its floor %s, the door on the way %s" % [
							str(pm.global_position.snapped(Vector3.ONE * 0.1)), str(pm.can_interact(p)), str(pm.is_powered()),
							str(br.shop_stand(pm) != Vector3.INF), (String(gate.door_id) if gate != null else "-")])
						# a step it cannot walk to is not planned (it would hold the plan's own back): from the far ring it may
						# not be; from beside the machine it must be
						var near: Vector3 = NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, BotBrain._front_of(pm) + (BotBrain._front_of(pm) - pm.global_position).normalized() * 3.0)
						p.global_position = near + Vector3.UP * 0.05
						br.forget_reach()
						_rj.set("_reach_t", -INF)
						var step: Dictionary = AgentPlan.current_for(br)
						var zn: StringName = ZoneVolume.zone_at(get_tree(), near + Vector3.UP * 0.2)
						print("[t406] from 3 m in front of it (%s, zone %s, open %s): the plan's step %s" % [str(near.snapped(Vector3.ONE * 0.1)), str(zn), str(GameState.is_zone_open(zn)), str(step)])
						_check(str(step.get("perk", "")) == "rocket_man" and str(step.get("why", "")).contains("stuck"), "stuck twice + the Scrip + the machine in reach: Rocket Man goes next in the plan, with its reason")
						_check(_rj.planned, "the plan line was logged")
						var e2: Dictionary = AgentPlan.errand_for(step, br)
						print("[t406] its errand (the planner's line carries this label): %s" % str(e2.get("label", "(no errand)")))
						_check(str(e2.get("label", "")).contains("stuck 2 times"), "the errand's label names the reason")
					PerkManager.grant(1, &"rocket_man")
					_wedge(p)
					_fired0 = p.rj_fired
					_phase = 3
					_phase_t = 0.0
		3:
			_drive(delta)
			if _rj.steering() or (not p.is_on_floor() and _phase_t < FREE_WITHIN_S + 10.0):
				_trace_t -= delta
				if _trace_t <= 0.0:
					_trace_t = 0.1
					print("[t406] flight t=%.2f pos %s off-middle %.2f vel %s floor %s mantling %s" % [_phase_t, str(p.global_position.snapped(Vector3.ONE * 0.01)),
						_flat(p.global_position, _spot), str(p.velocity.snapped(Vector3.ONE * 0.1)), str(p.is_on_floor()), str(p.mantling)])
			if _free_t < 0.0 and _flat(p.global_position, _spot) > RING_R + RING_T + 0.4 and p.is_on_floor():
				_free_t = _phase_t
				print("[t406] out of the ring at t=%.1f s, at %s" % [_free_t, str(p.global_position.snapped(Vector3.ONE * 0.1))])
			if _free_t >= 0.0 and (_loco.arrived() or _phase_t - _free_t > 10.0) or _phase_t > FREE_WITHIN_S + 10.0:
				_check(p.rj_fired > _fired0 and _rj.flights >= 1, "with Rocket Man: rocket jumps pressed (%d, %d flights)" % [p.rj_fired - _fired0, _rj.flights])
				_check(_free_t >= 0.0 and _free_t <= FREE_WITHIN_S, "out of the ring by rocket jump within %.0f s (%.1f s)" % [FREE_WITHIN_S, _free_t])
				_check(_rj.freed >= 1, "it landed free (%d) and plans again from there" % _rj.freed)
				_check(_rj.bought_logged, "the 'bought it for the rocket jump' line")
				_check(_loco.arrived() or _flat(p.global_position, _goal) < 2.0, "then on to its goal (%.1f m off)" % _flat(p.global_position, _goal))
				_check(not p.downed and p.global_position.y > _spot.y - 2.0, "on its feet, on the map")
				print("[t406] %s" % _rj.status_text())
				_finish()


## The agent's own walk toward the goal (its locomotion, the stuck ladder and the rocket rung), the brain asleep.
func _drive(delta: float) -> void:
	_loco.move_to(_goal, 0.6, 0.8)
	_loco.tick(delta)


## Back to the middle of a fresh ring, a fresh goal (the ladder starts over).
func _wedge(p: Player) -> void:
	if _ring != null and is_instance_valid(_ring):
		_ring.free()
	_ring = StaticBody3D.new()
	_ring.name = "T406Ring"
	_ring.collision_layer = 1
	_ring.collision_mask = 0
	_map.add_child(_ring)
	_ring.global_position = _spot
	var mid_r: float = RING_R + RING_T * 0.5
	var seg: float = TAU * mid_r / float(RING_N) + 0.12
	for i: int in RING_N:
		var a: float = TAU * float(i) / float(RING_N)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(seg, RING_H, RING_T)
		cs.shape = bs
		_ring.add_child(cs)
		cs.position = Vector3(sin(a) * mid_r, RING_H * 0.5, cos(a) * mid_r)
		cs.rotation.y = a
	_loco.stop()
	p.global_position = _spot + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO


## An open spot on the navmesh: open sky, nothing within 9 m at knee and chest height, a goal GOAL_M off on the
## navmesh at its height with a near-straight path, the same zone.
func _find_spot(p: Player) -> bool:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var nav: RID = p.get_world_3d().navigation_map
	var g: BoundsGuard = get_tree().get_first_node_in_group(&"bounds_guard") as BoundsGuard
	var lo: Vector3 = g.nav_lo if g != null and g.has_nav else p.global_position - Vector3(80, 10, 80)
	var hi: Vector3 = g.nav_hi if g != null and g.has_nav else p.global_position + Vector3(80, 10, 80)
	var mask: int = 1 | (1 << 8) | (1 << 10)
	var x: float = lo.x
	while x <= hi.x:
		var z: float = lo.z
		while z <= hi.z:
			var c: Vector3 = NavigationServer3D.map_get_closest_point(nav, Vector3(x, (lo.y + hi.y) * 0.5, z))
			z += 3.0
			if _flat(c, Vector3(x, 0, z - 3.0)) > 0.3:
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 0.5, c + Vector3.UP * 15.0, mask)).is_empty():
				continue
			var open: bool = true
			for k: int in 8:
				var d: Vector3 = Vector3(sin(TAU * k / 8.0), 0.0, cos(TAU * k / 8.0))
				for h: float in [0.5, 1.5]:
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * h, c + Vector3.UP * h + d * 9.0, mask)).is_empty():
						open = false
						break
				if not open:
					break
			if not open:
				continue
			var t: Vector3 = NavigationServer3D.map_get_closest_point(nav, c + Vector3(GOAL_M, 0.0, 0.0))
			if _flat(t, c + Vector3(GOAL_M, 0, 0)) > 0.3 or absf(t.y - c.y) > 0.3:
				continue
			var path: PackedVector3Array = NavigationServer3D.map_get_path(nav, c, t, true)
			var plen: float = 0.0
			for i: int in range(1, path.size()):
				plen += path[i].distance_to(path[i - 1])
			if path.size() < 2 or plen > GOAL_M * 1.2:
				continue
			if not get_tree().get_nodes_in_group(&"zone_volumes").is_empty() and ZoneVolume.zone_at(get_tree(), c + Vector3.UP * 0.2) != ZoneVolume.zone_at(get_tree(), t + Vector3.UP * 0.2):
				continue
			_spot = c
			_goal = t
			return true
		x += 3.0
	return false


func _finish() -> void:
	if _done:
		return
	_done = true
	print("[t406] RESULT %s%s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else " (" + "; ".join(_fails) + ")"])
	get_tree().quit(0 if _fails.is_empty() else 1)
