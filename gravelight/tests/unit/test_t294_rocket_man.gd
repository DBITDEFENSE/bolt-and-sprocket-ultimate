extends GutTest
## T-294: Rocket Man's rocket jump (RocketJump, Player.rocket_jump_tick / try_rocket_jump, perks.json rocket_jump_*,
## the `rocket_jump` action). The body is a player in bot mode with pk_test on (the shared movement code runs without
## the input map), in a world of its own (a SubViewport with own_world_3d), so no other test's floors get in the way.

const DT: float = 1.0 / 60.0
const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _mi: MoveIntent


func before_each() -> void:
	GameState.gravity_scale = 1.0
	GameState.player_ids = [PID]
	PerkManager.reset_match()
	PerkManager.meta_gate_override = 0
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(-40, -1, -40), Vector3(40, 0, 40))   # the floor
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_p.pk_test = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mi = MoveIntent.new()
	_p.global_position = Vector3(0, 0.02, 0)
	await _tick(10)


func after_each() -> void:
	PerkManager.meta_gate_override = -1
	PerkManager.reset_match()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


## One physics frame of the body, then the rocket tick (bot mode skips _physics_process's own call).
func _tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_p.drive_bot(DT, _mi)
		_p.rocket_jump_tick(DT)
		_mi.jump_pressed = false


func _press() -> void:
	_p.rj_test_press = true
	await _tick(1)


func _hold(tier: int = 1) -> void:
	PerkManager.grant(PID, &"rocket_man")
	if tier > 1:
		PerkManager.set_tier(PID, &"rocket_man", tier)


func test_the_numbers() -> void:
	var e: Dictionary = GLData.table("perks")["perks"]["rocket_man"]["effects"]
	for k: String in ["rocket_jump_up", "rocket_jump_air_up", "rocket_jump_push", "rocket_jump_cooldown", "rocket_jump_charges", "rocket_jump_radius", "rocket_jump_damage_frac"]:
		assert_true(e.has(k), k)
	var g: float = float(GLData.table("world")["gravity"]["player"])
	var h: float = float(e["rocket_jump_up"]) * float(e["rocket_jump_up"]) / (2.0 * g)
	assert_gt(h, 2.0, "a real lift (%.2f m), more than a jump" % h)
	assert_lt(h, 3.5, "not a flight")
	assert_true(str(GLData.table("perks")["perks"]["rocket_man"]["desc"]).contains("Rocket Jump"), "the machine says how")


func test_without_the_perk_nothing_happens() -> void:
	assert_eq(_p.rj_max, 0, "no charges")
	await _press()
	await _tick(2)
	assert_eq(_p.rj_fired, 0, "the action does nothing")
	assert_lt(_p.velocity.y, 0.5, "no lift")
	assert_eq(RocketJump.hud_text(_p.rj_charges, _p.rj_max, _p.rj_cd, false), "", "no HUD line")


func test_the_perk_launches_up_and_along_the_stick() -> void:
	_hold()
	await _tick(1)
	assert_eq(_p.rj_max, 1, "bought: one charge")
	assert_eq(_p.rj_charges, 1, "ready at once")
	_mi.move = Vector2(0, -1)   # stick forward (the body faces -z)
	await _press()
	assert_eq(_p.rj_fired, 1, "launched")
	var top: float = _p.global_position.y
	var moved: float = 0.0
	for i: int in 50:
		await _tick(1)
		top = maxf(top, _p.global_position.y)
	moved = -_p.global_position.z
	assert_gt(top, 1.8, "up (%.2f m)" % top)
	assert_gt(moved, 3.0, "and forward along the stick (%.2f m)" % moved)
	assert_eq(_p.rj_charges, 0, "the charge is spent")


func test_cooldown_brings_the_charge_back() -> void:
	_hold()
	await _tick(1)
	await _press()
	assert_eq(_p.rj_fired, 1)
	for i: int in 70:
		await _tick(1)   # land
	await _press()
	assert_eq(_p.rj_fired, 1, "spent: a second press does nothing while it recharges")
	var cd: float = float(GLData.table("perks")["perks"]["rocket_man"]["effects"]["rocket_jump_cooldown"])
	assert_almost_eq(_p.rj_cd, cd - 71.0 * DT, 0.1, "the clock runs from the take-off")
	assert_string_contains(RocketJump.hud_text(_p.rj_charges, _p.rj_max, _p.rj_cd, false), "ROCKET")
	var r: Array = RocketJump.recharge(0, 1, 0.05, cd, 0.1)
	assert_eq(int(r[0]), 1, "the clock out: a charge back")
	assert_eq(float(r[1]), 0.0, "full: the clock stops")
	_p.rj_cd = 0.02
	await _tick(2)
	assert_eq(_p.rj_charges, 1, "back after the cooldown")
	await _press()
	assert_eq(_p.rj_fired, 2, "and it flies again")


func test_once_in_the_air() -> void:
	_hold(3)   # tier III: two charges
	await _tick(1)
	assert_eq(_p.rj_max, 2, "III holds two")
	_mi.jump_pressed = true
	await _tick(8)
	assert_false(_p.is_on_floor(), "in the air")
	await _press()
	assert_eq(_p.rj_fired, 1, "one air use")
	assert_gt(_p.velocity.y, 5.0, "a real boost up in the air")
	await _tick(3)
	await _press()
	assert_eq(_p.rj_fired, 1, "not twice in one airtime, though a charge is left")
	assert_eq(_p.rj_charges, 1)
	for i: int in 90:
		await _tick(1)
	assert_true(_p.is_on_floor(), "landed")
	await _press()
	assert_eq(_p.rj_fired, 2, "the landing re-arms the air use; the second charge flies from the ground")


func test_tiers_shorten_the_cooldown() -> void:
	_hold(1)
	var c1: float = float(RocketJump.numbers(PID)["cooldown"])
	_hold(2)
	var c2: float = float(RocketJump.numbers(PID)["cooldown"])
	_hold(4)
	var n4: Dictionary = RocketJump.numbers(PID)
	assert_lt(c2, c1, "II recharges quicker")
	assert_lt(float(n4["cooldown"]), c2, "IV quicker still")
	assert_eq(int(n4["charges"]), 2, "IV keeps III's two charges")
	assert_true(RocketJump.numbers(2).is_empty(), "nobody else has it")


func test_the_launch_rule() -> void:
	var n: Dictionary = {"push": 6.0, "idle_push": 1.5, "up": 8.0, "air_up": 7.0}
	var v: Vector3 = RocketJump.launch_velocity(Vector3(1, 0, 0), Vector3(0, 0, -1), n, false)
	assert_almost_eq(v.x, 6.0, 0.001, "along the stick")
	assert_almost_eq(v.y, 8.0, 0.001, "up")
	var idle: Vector3 = RocketJump.launch_velocity(Vector3.ZERO, Vector3(0, 0, -1), n, true)
	assert_almost_eq(idle.z, -1.5, 0.001, "the stick idle: a little along the view")
	assert_almost_eq(idle.y, 7.0, 0.001, "in the air: air_up")
	var cfg: Dictionary = RocketJump.blast_cfg({"damage_frac": 0.5, "damage_min": 150.0, "radius": 3.0}, 100.0)
	assert_eq(float(cfg["damage"]), 150.0, "an early round: the floor")
	assert_true(bool(cfg["no_blast_jump"]), "no second throw from the T-276 blast jump")


func test_the_action_is_bound_on_keyboard_and_pad() -> void:
	GLSettings.apply_bindings()   # (the match applies them; a bare test run may not have)
	var t: Dictionary = GLData.table("input_defaults")
	assert_true(t.has("rocket_jump"), "in input_defaults")
	assert_true(InputMap.has_action(RocketJump.ACTION), "in the input map")
	var key: bool = false
	var pad: bool = false
	for ev: InputEvent in InputMap.action_get_events(RocketJump.ACTION):
		key = key or ev is InputEventKey
		pad = pad or ev is InputEventJoypadButton
	assert_true(key, "a keyboard key")
	assert_true(pad, "a controller button")
	assert_true(MenuSettings.ACTION_NAMES.has("rocket_jump"), "a readable row in Settings > Controls")
	# the keyboard default clashes with no other action's key
	var k: String = str(t["rocket_jump"]["key"])
	for a: Variant in t.keys():
		if str(a) != "rocket_jump" and not str(a).begins_with("_"):
			assert_ne(str((t[a] as Dictionary).get("key", "")), k, "%s does not share %s" % [a, k])


func test_the_hint_names_the_bound_key() -> void:
	GLSettings.apply_bindings()   # (the match applies them; a bare test run may not have)
	var kb: String = GLSettings.binding_label(RocketJump.ACTION, false)
	assert_ne(kb, "-")
	assert_string_contains(RocketJump.howto_text(false), "[%s]" % kb, "the how-to names the key")
	assert_string_contains(RocketJump.howto_text(true), "[D-pad left]", "and the pad button, as the pad reads it")
	assert_string_contains(RocketJump.ready_text(false), kb)
	# a rebind shows in the hint
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_J
	GLSettings._replace_slot(RocketJump.ACTION, "kb", ev)
	assert_string_contains(RocketJump.howto_text(false), "[J]", "the hint follows a rebind")
	GLSettings.apply_bindings()
	assert_string_contains(RocketJump.howto_text(false), "[%s]" % kb, "defaults back")


func test_a_shared_pad_button_goes_to_the_jump() -> void:
	var t: Dictionary = GLData.table("input_defaults")
	var pb: String = str(t["rocket_jump"]["pad"])
	for a: Variant in t.keys():
		if str(a) in ["rocket_jump", "minimap_zoom"] or str(a).begins_with("_"):
			continue
		assert_ne(str((t[a] as Dictionary).get("pad", "")), pb, "%s does not share %s" % [a, pb])
	var src: String = FileAccess.get_file_as_string("res://ui/map/minimap.gd")
	assert_string_contains(src, "RocketJump.local_armed", "the minimap's zoom yields while the perk is held")
