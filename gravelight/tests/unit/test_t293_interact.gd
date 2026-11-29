extends GutTest
## T-293: the forgiving Use aim (Player._probe_interactable: the hold in progress sticks, the ray, then a cone with a
## clear line) and the extra people's short stroll round their spot (ExtraPerson._wander).

var _host: Node3D
var _p: Player


class UseThing extends Interactable:
	var prompt: String = "Use"

	func get_prompt(_player: Player) -> String:
		return prompt


func before_each() -> void:
	GameState.gravity_scale = 1.0
	_host = Node3D.new()
	add_child_autofree(_host)
	_box(Vector3(-20, -1, -20), Vector3(20, 0, 20))
	_p = Player.new()
	_p.bot_driven = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _frames(3)
	_p.global_position = Vector3.ZERO
	_p.rotation.y = 0.0          # looking down -Z
	_p.velocity = Vector3.ZERO
	_p.head.rotation.x = 0.0
	await _frames(2)


func after_each() -> void:
	Input.action_release(&"interact")


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## A use box of `size` whose middle is `dist` metres from the eye, `deg` degrees to the right of the view, at height `y`.
func _thing(dist: float, deg: float, y: float = 1.6, size: Vector3 = Vector3(0.4, 0.4, 0.4)) -> UseThing:
	var t: UseThing = UseThing.new()
	t.interact_size = size
	_host.add_child(t)
	var eye: Vector3 = _p.camera.global_position
	var dir: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, -deg_to_rad(deg))
	t.global_position = Vector3(eye.x, y, eye.z) + dir * dist
	return t


func _probe() -> Interactable:
	return _p.call("_probe_interactable") as Interactable


func test_data() -> void:
	var I: Dictionary = (GLData.table("player") as Dictionary).get("interact", {})
	assert_gt(float(I.get("range", 0.0)), Player.INTERACT_RANGE, "the reach is a little longer than the old 2.3 m")
	assert_gt(float(I.get("cone_deg", 0.0)), 10.0)
	assert_gt(float(I.get("near_cone_deg", 0.0)), float(I.get("cone_deg", 0.0)), "close up the cone is wider")
	assert_gt(float(I.get("sticky_deg", 0.0)), float(I.get("cone_deg", 0.0)), "a hold keeps its target in a wider cone")


func test_straight_on_and_off_axis() -> void:
	var t: UseThing = _thing(2.0, 0.0)
	await _frames(2)
	assert_eq(_probe(), t, "straight on: the ray finds it")
	t.global_position = _p.camera.global_position + Vector3(0, 0, -2.0).rotated(Vector3.UP, -deg_to_rad(14.0))
	await _frames(2)
	assert_eq(_probe(), t, "14 degrees off at 2 m (the thin ray misses it): the cone finds it")
	t.global_position = _p.camera.global_position + Vector3(0, 0, -2.4).rotated(Vector3.UP, -deg_to_rad(40.0))
	await _frames(2)
	assert_null(_probe(), "40 degrees off at 2.4 m: not what you are looking at")
	t.global_position = _p.camera.global_position + Vector3(0, 0, -1.1).rotated(Vector3.UP, -deg_to_rad(30.0))
	await _frames(2)
	assert_eq(_probe(), t, "30 degrees off but right beside you: found")
	t.global_position = _p.camera.global_position + Vector3(0, 0, -3.6)
	await _frames(2)
	assert_null(_probe(), "out of reach")


func test_low_crate_while_looking_ahead() -> void:
	# the Mystery Crate's front use box: 1.6 x 1.1 x 0.3 from the floor up; the eye level, 1.7 m away
	var t: UseThing = _thing(1.7, 0.0, 0.55, Vector3(1.6, 1.1, 0.3))
	await _frames(2)
	assert_eq(_probe(), t, "a waist-high box is used without looking down at it")


func test_not_through_a_wall() -> void:
	var t: UseThing = _thing(2.4, 12.0)
	_box(Vector3(-3, 0, -1.6), Vector3(3, 3, -1.4))
	await _frames(2)
	assert_null(_probe(), "a wall between: no prompt through it")


func test_nearest_to_the_crosshair_wins() -> void:
	var a: UseThing = _thing(2.0, 16.0)
	var b: UseThing = _thing(2.0, -6.0)
	await _frames(2)
	assert_eq(_probe(), b, "the one nearer the crosshair")
	assert_ne(_probe(), a)


func test_a_promptless_ray_hit_gives_way() -> void:
	var dead: UseThing = _thing(1.5, 0.0)
	dead.prompt = ""
	var live: UseThing = _thing(2.0, 12.0)
	await _frames(2)
	assert_eq(_probe(), live, "the box straight ahead has nothing to say: the one beside it is used")


func test_a_hold_sticks() -> void:
	var t: UseThing = _thing(2.0, 0.0)
	await _frames(2)
	assert_eq(_probe(), t)
	t.global_position = _p.camera.global_position + Vector3(0, 0, -2.0).rotated(Vector3.UP, -deg_to_rad(33.0))
	await _frames(2)
	assert_null(_probe(), "33 degrees off at 2 m: no target without a hold")
	Input.action_press(&"interact")
	_p.set("_hold_node", t)
	_p.set("_hold_t", 0.1)
	assert_eq(_probe(), t, "with the hold going it stays the target")
	t.global_position = _p.camera.global_position + Vector3(0, 0, -2.0).rotated(Vector3.UP, -deg_to_rad(60.0))
	await _frames(2)
	assert_null(_probe(), "turned well away: let go")
	_p.set("_hold_node", null)
	_p.set("_hold_t", 0.0)


func test_who_strolls() -> void:
	var ep: ExtraPerson = ExtraPerson.new()
	autofree(ep)
	var pb: PatronBody = PatronBody.new()
	autofree(pb)
	ep.bodies.append(pb)
	ep.cfg = {"bodies": [{"pose": "stand", "at": [0, 0, 0]}]}
	assert_true(ep.can_wander(), "a standing person talked to where they stand")
	ep.cfg = {"bodies": [{"pose": "stand"}], "talk_at": [1, 0, 1]}
	assert_false(ep.can_wander(), "behind a counter: stays")
	ep.cfg = {"bodies": [{"pose": "cower"}]}
	assert_false(ep.can_wander(), "hiding: stays")
	ep.cfg = {"bodies": [{"pose": "stand", "body": false}]}
	assert_false(ep.can_wander(), "no body of their own")
	ep.cfg = {"bodies": [{"pose": "stand"}], "wander": false}
	assert_false(ep.can_wander(), "kept put by the table")


func test_a_stroll_stays_near_and_out_of_walls() -> void:
	var was: int = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	# a world of its own: navmesh regions and bodies other tests leave in the shared world would refuse every goal
	var vp: SubViewport = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(8, 8)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	var host_was: Node3D = _host
	_host = Node3D.new()
	vp.add_child(_host)
	_box(Vector3(-20, -1, -20), Vector3(20, 0, 20))
	var ep: ExtraPerson = ExtraPerson.new()
	ep.cfg = {"bodies": [{"pose": "stand", "at": [6, 0, 6]}]}
	_host.add_child(ep)
	var pb: PatronBody = PatronBody.new()
	ep.add_child(pb)
	pb.setup({"id": "wiesner", "person": "wiesner", "look": {}, "pose": "stand"})
	pb.global_position = Vector3(6, 0, 6)
	ep.bodies.append(pb)
	_box(Vector3(7.0, 0, 3), Vector3(7.3, 3, 9))       # a wall a metre east of the spot
	await _frames(2)
	assert_true(ep.wander_on, "the stroll is on")
	var radius: float = float((ExtraPeople.cfg().get("wander", {}) as Dictionary).get("radius_m", 2.2))
	var far: float = 0.0
	var through: int = 0
	for i: int in 900:
		ep.set("_w_pause", minf(float(ep.get("_w_pause")), 0.3))
		await get_tree().physics_frame
		var at: Vector3 = pb.global_position
		far = maxf(far, Vector2(at.x - 6.0, at.z - 6.0).length())
		if at.x >= 6.85:
			through += 1
	assert_eq(through, 0, "never into the wall")
	assert_gt(ep.wander_legs, 1, "strolled more than once")
	assert_gt(far, 0.5, "walked off the spot")
	assert_lte(far, radius + 0.05, "and stayed within the radius")
	GameState.phase = was
	_host = host_was


func test_not_through_a_thin_wall_at_a_wall_buy() -> void:
	# a wall buy's board: its use box 0.22 deep, 0.12 off the far face of a 0.2 m wall; the player in the room behind
	_box(Vector3(-3, 0, -1.7), Vector3(3, 3, -1.5))
	var t: UseThing = UseThing.new()
	t.interact_size = Vector3(1.0, 0.8, 0.22)
	_host.add_child(t)
	t.global_position = Vector3(0.6, 1.5, -1.82)   # its near face 0.01 m past the wall's far face (z = -1.7)
	await _frames(2)
	assert_null(_probe(), "the board on the other side of the wall: no prompt")
	_p.global_position = Vector3(0, 0, -2.6)
	_p.rotation.y = PI   # now in its room, facing it
	await _frames(2)
	assert_eq(_probe(), t, "from its own side: found, its own wall behind it does not block it")


func test_bot_mode_ends_a_wall_run() -> void:
	_p.bot_driven = true
	_p.wallrunning = true
	_p.drive_bot(1.0 / 60.0, MoveIntent.new())
	assert_false(_p.wallrunning, "no parkour for a bot-driven body: the run is over")
