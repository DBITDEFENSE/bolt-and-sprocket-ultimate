extends GutTest
const Pilot := preload("res://gravelight/bots/front_pilot.gd")
func test_wedge_moves_with_leader() -> void:
	var cfg: Dictionary = GLData.table("vehicle_bots").front_escort
	for direction: Vector3 in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT]:
		var a := Pilot.formation(Vector3.ZERO,direction,0,cfg)
		var b := Pilot.formation(Vector3.ZERO,direction,1,cfg)
		var c := Pilot.formation(Vector3.ZERO,direction,2,cfg)
		assert_lt(a.dot(direction),0.0)
		assert_lt(c.dot(direction),a.dot(direction))
		assert_almost_eq(a.distance_to(b),2.0*float(cfg.lateral_m),0.001)
		assert_gt(a.y,0.0)
func test_no_fire_near_crew_or_target() -> void:
	var lead := Vector3(200,80,0)
	var at := Vector3(0,80,0)
	for p: Vector3 in [Vector3(100,81,0),Vector3(205,80,9),Vector3(11,80,0)]:
		assert_false(Pilot.clear_shot(at,lead,PackedVector3Array([p]),35.0))
	assert_true(Pilot.clear_shot(at,lead,PackedVector3Array([Vector3.ZERO]),35.0))


class Aircrew extends Player:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED


# Recreate the last recorded position on the western approach to Kaltenbrunn.
# The outer ridge crosses the line as the pilot slows for the glideslope.
# Advance the real flight and escort regardless of how often frames draw.
func test_escort_clears_ridge_and_rolls_out() -> void:
	await _final(Vector3(-321.664,48.60643,220.7578), Vector3.RIGHT)


func test_escort_approach_from_north_of_centerline() -> void:
	await _final(Vector3(-274.3748,50.88989,154.368), Vector3(1,0,0.16))


func test_escort_late_intercept() -> void:
	await _final(Vector3(-66.04256,44.52542,153.2197), Vector3(1,0,0.24), 40.0)


func test_escort_high_intercept() -> void:
	await _final(Vector3(-198.559,50.03375,177.5339), Vector3(1,0,0.07), 39.0)


func _final(at: Vector3, heading: Vector3, speed: float = 45.0) -> void:
	var cfg: Dictionary = GLData.table("vehicle_bots").front_escort
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(8,8)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var h := JetHub.new()
	h.terrain = true
	vp.add_child(h)
	var field := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(340,2,16)
	var slab := CollisionShape3D.new()
	slab.shape = box
	field.add_child(slab)
	field.position = Vector3(440,-1,181)
	vp.add_child(field)
	var p := Aircrew.new()
	p.player_id = 2
	p.is_bot = true
	p.is_local = false
	vp.add_child(p)
	var af := JetStandIn.new()
	af.position = Vector3(270,0,181)
	af.strip = {"center": Vector3(440,0,181), "dir": Vector3.RIGHT, "length":340.0, "width":16.0, "side":1}
	vp.add_child(af)
	await get_tree().physics_frame
	var prev := LandscapeTerrain.front
	LandscapeTerrain.front = LandscapeTerrain.FrontRelief.new(GLData.load_json("res://data/gravelight/world_links.json"), GLData.load_json("res://data/gravelight/front_landscape.json"))
	var f := JetFlight.spawn_local(p,af,null)
	f.manual = true
	f.demons_enabled = false
	JetAssist.apply(f,StringName(cfg.approach_assist))
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = at
	f.s.basis = Basis.looking_at(heading.normalized(),Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s,speed,f.fm)
	f.s.throttle = 0.5
	f.s.eng_n = [0.65,0.65]
	f.aim_dir = heading.normalized()
	f.agl = f.s.pos.y - LandscapeTerrain.ground_height(f.s.pos.x,f.s.pos.z)
	var wing := Pilot.new(f,2)
	wing.order = cfg
	wing.cfg = wing.cfg.duplicate()
	wing.cfg.floor_agl_m = cfg.approach_floor_m
	wing.returning = true
	wing.state = JetBotPilot.St.HOME
	wing._pattern_setup()
	wing.leg = 2
	var lowest := INF
	var over_office := INF
	var over_yard := INF
	var dt := 1.0/60.0
	for _tick in 60*35:
		f.input_override = wing.tick(dt)
		f.step(dt)
		if f.phase == JetFlight.Phase.DONE:
			break
		if f.s.pos.x < -110:
			lowest = minf(lowest,f.agl)
		if f.s.pos.x >= 173.5 and f.s.pos.x <= 190.5:
			over_office = minf(over_office, f.s.pos.y)
		if f.s.pos.x >= 190.5 and f.s.pos.x <= 250.5:
			over_yard = minf(over_yard, f.s.pos.y)
	LandscapeTerrain.front = prev
	print("[wing] crest %.1f m, office %.1f m, yard %.1f m, stop %s" % [lowest, over_office, over_yard, f.s.pos])
	if at.x < -110:
		assert_gt(lowest, float(cfg.approach_floor_m), "clear the crest")
	assert_gt(over_office, 7.3, "clear the office roof")
	assert_gt(over_yard, 4.5, "clear the rail yard")
	assert_eq(wing.patterns, 0, "establish on the first circuit")
	assert_eq(wing.autoland_tries, 1, "enter the actual landing cone on the first approach")
	assert_true(f.landed and not f.crashed and not f.bailed, "rollout at %s, minimum %.2f m clearance"%[f.s.pos,lowest])
	assert_eq(af.returned,1)
	assert_true(JetRules.on_strip(f.s.pos,af.strip))
