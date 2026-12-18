extends JetBotPilot
## Steering is an input override. Position, stall, fuel, damage and weapons are
## all simulated by the same JetFlight as the leader's fighter.
var order: Dictionary
var leader: Player
var slot := 0
var destination := 0
var joined := false
var escorted_s := 0.0
var fighting_s := 0.0
var reform := 0.0
var age := 0.0
var returning := false
var held := false

# The final is flown at about 38 m/s. The patrol's 62 m/s low-speed
# protection would hold the nose down through the entire intercept, below
# the minimum height for the landing key. Keep the ordinary stall margin
# for the landing configuration and allow for the glide controller's sink
# while tracking a minimum height above terrain.
func _pattern_setup() -> void:
	if f.strip.get("side", 0) == 1:
		# Aiming at the threshold lets the flare start on the roof of
		# Kaltenbrunn's two-storey office. Aim beyond the rail yard,
		# retaining enough concrete to brake. Never edit the shared table.
		_al = _al.merged(order.valley_approach, true)
		cfg.gate_head_deg = order.intercept_deg
		var landing := JetMods.find(f, &"JetLandingMod") as JetLandingMod
		if landing != null:
			landing._al = _al
	var approach := JetAutoland.approach_speed(f.fm, _al)
	var sink := approach * tan(deg_to_rad(_al.glide_deg))
	cfg.final_min_agl_m = maxf(cfg.final_min_agl_m, _al.min_agl_m + sink / cfg.final_h_gain + 3.0)
	super._pattern_setup()

func _safety(ov: Dictionary) -> void:
	if state != St.HOME or leg != 2 or not f.s.gear_down:
		super._safety(ov)
		return
	var patrol_speed: float = cfg.min_speed_mps
	cfg.min_speed_mps = FlightModel.stall_speed(1.0, f.fm) * _al.flare_k
	super._safety(ov)
	cfg.min_speed_mps = patrol_speed

static func formation(at: Vector3, velocity: Vector3, index: int, tuning: Dictionary) -> Vector3:
	var forward := Vector3(velocity.x,0,velocity.z).normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	var row := floori(index/2.0)+1
	var side := -1 if index%2==0 else 1
	return at - forward*row*float(tuning.trail_m) + forward.cross(Vector3.UP)*side*row*float(tuning.lateral_m) + Vector3.UP*row*float(tuning.vertical_m)

static func clear_shot(from: Vector3, at: Vector3, points: PackedVector3Array, distance: float) -> bool:
	if from.is_equal_approx(at):
		return false
	for p: Vector3 in points:
		if Geometry3D.get_closest_point_to_segment(p,from,at).distance_to(p)<distance:
			return false
	return true

func _formation() -> Dictionary:
	var heading := leader.velocity
	var lead: Variant = f.hub.flights.get(leader.player_id)
	if lead is JetFlight:
		heading = lead.s.vel
	elif heading.is_zero_approx() and is_instance_valid(lead):
		heading = -lead.global_basis.z*float(order.min_mps)
	var pos := formation(leader.global_position,heading,slot,order)
	var offset := pos - f.s.pos
	var speed := clampf(heading.length()+offset.dot(heading.normalized())*float(order.follow_gain),float(order.min_mps),float(order.max_mps))
	var head := offset + heading*float(order.lead_s)
	if offset.length() <= float(order.join_m):
		joined = true
	var alt := maxf(float(order.join_agl_m), f.agl+offset.y)
	return _cruise(Vector3(head.x,0,head.z).normalized(),alt,speed)

func _scan_ground() -> void:
	super._scan_ground()
	if pack.is_empty():
		return
	# Do not abandon an escort for an unrelated wave on the far side.
	for ally: Vector3 in _friends:
		if ally.distance_to(pack.pos)<=float(order.support_m):
			return
	pack = {}

func _guard(ov: Dictionary) -> void:
	if not ov.get("fire",false) and not ov.get("missile",false):
		return
	var friends := friend_points(_tree,f.pilot)
	var line := f.s.pos+f.s.fwd()*float(_cannon.range_m)
	var safe := clear_shot(f.s.pos,line,friends,float(order.air_clearance_m))
	if ov.get("missile",false):
		var weapons: Object = JetMods.find(f,&"JetWeapons")
		var lock_state: Object = weapons.get("lock") if weapons != null else null
		var locked: Node = lock_state.get("target") as Node if lock_state != null else null
		safe = safe and JetTargets.alive(locked) and clear_shot(f.s.pos,JetTargets.info(locked).pos,friends,float(order.air_clearance_m))
		if not safe and is_instance_valid(locked):
			_missiled.erase(locked.get_instance_id())
	if not safe:
		held_for_safety += 1
		if ov.erase("fire"):
			shots_ticks -= 1
		if ov.erase("missile"):
			missiles_fired -= 1

func tick(delta: float) -> Variant:
	age += delta
	if not is_instance_valid(f) or f.phase != JetFlight.Phase.AIR:
		return super.tick(delta)
	if returning or not is_instance_valid(leader):
		if state != St.LAND and state != St.HOME:
			state = St.HOME
			home_why = "squad"
		return super.tick(delta)
	if f.agl >= float(order.join_agl_m) and state in [St.CLIMB,St.TAKEOFF]:
		state = St.PATROL
	if state in [St.LAND,St.HOME,St.TAKEOFF,St.CLIMB]:
		return super.tick(delta)
	reform = maxf(0.0,reform-delta)
	# First join, then break for short attacks, then reform. Retain the
	# instructor's bounds and terrain corrections in every state.
	if not joined or f.s.pos.distance_to(leader.global_position)>float(order.leash_m) or held or reform>0.0:
		_idle_t = 0.0
		var join := _formation()
		_safety(join)
		escorted_s += delta
		return join
	var ov: Variant = super.tick(delta)
	if state == St.PATROL:
		fighting_s = 0.0
		_idle_t = 0.0
		ov = _formation()
		_safety(ov)
		escorted_s += delta
	elif state in [St.BOMB,St.STRAFE,St.FIGHT]:
		fighting_s += delta
		if fighting_s >= float(order.max_run_s):
			reform = float(order.reform_s)
			fighting_s = 0.0
		if ov is Dictionary:
			_guard(ov)
	return ov
