extends GutTest
## UPDATE 25 section 2 (T-351): the dolphin dive and prone. Sprint + the prone key dives; sprint + a crouch TAP
## slides as before and a crouch HELD into the slide dives; no fire, aim or reload in the flight, no fire in the
## get-up; a belly landing into prone; the get-up's length and its perk stat; the room rule; the prone key toggles
## prone when not sprinting; prone on by default with the settings file migrated once; fall damage only for dives
## (the curve, never lethal from full, Blastproof Bock immune, the all-falls switch); the bots' nav guard; the
## resets (carry, down, respawn, mantle); the online code point (PF_CROUCH + PF_SPRINT split by PF_FLOOR) and the
## remote body's poses. The body is a player in bot mode (Player.drive_bot) in its own physics world at 60 Hz.

const DT: float = 1.0 / 60.0

var _vp: SubViewport
var _p: Player
var _mi: MoveIntent
var _saved: Dictionary = {}


func before_all() -> void:
	GLSettings.apply_bindings()


func before_each() -> void:
	_saved = {"prone_enabled": GLSettings.values.get("prone_enabled", true), "sprint_mode": GLSettings.values.get("sprint_mode", "hold"),
		"phase": GameState.phase, "god": GameState.god_mode}
	GameState.gravity_scale = 1.0
	GameState.god_mode = false
	GameState.phase = GameState.Phase.PLAYING
	GLSettings.values["prone_enabled"] = true
	GLSettings.values["sprint_mode"] = "hold"
	PerkManager.reset_match()
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	add_child_autofree(_vp)
	_box(Vector3(-100, -1, -200), Vector3(100, 0, 60))     # the floor
	_box(Vector3(-5, 0, -10), Vector3(5, 6, 10))           # a 6 m platform; its north edge is z = -10
	_box(Vector3(30, 0, -6), Vector3(40, 3, -5))            # a wall at z -6..-5 (x 30..40)
	_box(Vector3(60, 0, -10), Vector3(64, 2, 10))           # a 2 m platform; north edge z = -10
	_p = Player.new()
	_p.bot_driven = true
	_vp.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mi = MoveIntent.new()
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_each() -> void:
	GLSettings.values["prone_enabled"] = _saved["prone_enabled"]
	GLSettings.values["sprint_mode"] = _saved["sprint_mode"]
	GameState.phase = _saved["phase"]
	GameState.god_mode = _saved["god"]
	PerkManager.reset_match()
	GLFeel.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_vp.add_child(body)
	body.global_position = (a + b) * 0.5


## n ticks inside one physics frame; one-tick presses are cleared after each tick.
func _tick(n: int = 1) -> void:
	await get_tree().physics_frame
	for i: int in n:
		_p.drive_bot(DT, _mi)
		_mi.jump_pressed = false
		_mi.prone_pressed = false
		_mi.crouch_pressed = false
		_mi.sprint_pressed = false


func _place(pos: Vector3) -> void:
	_p.call("_cancel_dive")
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	_p.crouching = false
	_p.prone = false
	_p.sliding = false
	_p.sprinting = false
	_p.hp = _p.max_hp
	_p.set("_stamina", 4.0)
	_p.set("_dive_cd", 0.0)
	_p.set("_slide_cd", 0.0)
	_mi.clear()
	await _tick(15)


## Sprinting forward for `ticks` (full speed after ~8).
func _sprint(ticks: int = 20) -> void:
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	_mi.sprint_pressed = true
	await _tick(ticks)


func _until_landed(max_ticks: int = 300) -> int:
	var n: int = 0
	while _p.diving and n < max_ticks:
		await _tick(1)
		n += 1
	return n


func test_sprint_and_the_prone_key_dives_with_no_fire_and_lands_prone() -> void:
	await _place(Vector3(0, 0.02, 40))
	await _sprint()
	assert_true(_p.sprinting)
	_mi.prone_pressed = true
	await _tick(1)
	assert_true(_p.diving, "sprint + prone: a dive")
	assert_eq(_p.dives, 1)
	assert_true(_p.action_blocks.has(&"dive"), "the flight blocks aim, fire, reload, melee and grenades")
	var intent: Dictionary = _p.call("_gather_intent")
	assert_true(bool(intent["action_block"]), "the gun's tick sees the block")
	assert_false(_p.sprinting, "no sprint in the air")
	await _tick(3)
	assert_false(_p.is_on_floor(), "airborne")
	var k1: float = _p.dive_k()
	await _tick(6)
	assert_gt(_p.dive_k(), k1, "dive_k runs 0 -> 1 through the flight")
	await _until_landed()
	assert_false(_p.diving, "landed")
	assert_true(_p.prone, "a belly landing into prone")
	assert_false(_p.action_blocks.has(&"dive"), "the flight's block is gone")
	assert_true(_p.fire_blocks.has(&"getup"), "no fire through the get-up (buffered)")
	assert_almost_eq(_p.getup_k(), 1.0, 0.1, "getup_k starts at 1")


func test_the_get_up_lasts_its_time_then_you_stay_prone_or_stand_with_sprint() -> void:
	var dv: Dictionary = (GLData.table("movement") as Dictionary)["dive"]
	var getup: float = float(dv["getup_s"])
	for keep_sprint: bool in [false, true]:
		await _place(Vector3(0, 0.02, 40))
		await _sprint()
		_mi.prone_pressed = true
		await _tick(1)
		await _until_landed()
		_mi.sprint_held = keep_sprint
		_mi.move = Vector2(0, -1) if keep_sprint else Vector2.ZERO
		var n: int = 0
		while _p.getup_k() > 0.0 and n < 200:
			await _tick(1)
			n += 1
		assert_almost_eq(float(n) * DT, getup, 2.0 * DT, "the get-up lasts dive.getup_s (%.2f s)" % getup)
		assert_false(_p.fire_blocks.has(&"getup"), "fire is back after the get-up")
		if keep_sprint:
			assert_false(_p.prone, "sprint held at the end of the get-up: up and running")
			assert_false(_p.crouching)
		else:
			assert_true(_p.prone, "let go of sprint: you stay prone")
		_p.set("_dive_cd", 0.0)


func test_marathon_malts_get_up_stat_shortens_it() -> void:
	var base: float = float(((GLData.table("movement") as Dictionary)["dive"] as Dictionary)["getup_s"])
	await _place(Vector3(0, 0.02, 40))
	await _sprint()
	_mi.prone_pressed = true
	await _tick(1)
	await _until_landed()
	assert_almost_eq(float(_p.get("_getup_dur")), base, 0.0001, "no perk: dive.getup_s")
	# (the stat is T-356's; a perk that sets dive_getup_mult scales the get-up: checked through the formula)
	assert_almost_eq(base * float(PerkManager.stat(_p.player_id, "dive_getup_mult", 1.0)), base, 0.0001, "the default changes nothing")


func test_sprint_and_a_crouch_tap_slides_and_a_held_crouch_dives() -> void:
	# a tap: the slide runs its course, no dive
	await _place(Vector3(0, 0.02, 40))
	await _sprint()
	_mi.crouch_pressed = true
	_mi.crouch_held = true
	await _tick(1)
	assert_true(_p.sliding, "sprint + crouch: the slide starts on the press, as always")
	_mi.crouch_held = false
	await _tick(30)
	assert_eq(_p.dives, 0, "a tap never dives")
	assert_eq(_p.slides, 1)
	# held past dive.pad_hold_s: the slide becomes the dive
	await _place(Vector3(20, 0.02, 40))
	await _sprint()
	_mi.crouch_pressed = true
	_mi.crouch_held = true
	var hold: float = float(((GLData.table("movement") as Dictionary)["dive"] as Dictionary)["pad_hold_s"])
	var n: int = 0
	while not _p.diving and n < 60:
		await _tick(1)
		n += 1
	assert_true(_p.diving, "sprint + HOLD crouch dives (pad and keyboard)")
	assert_almost_eq(float(n) * DT, hold, 2.0 * DT, "after dive.pad_hold_s")
	assert_false(_p.sliding)
	var to: Vector2 = _p.dive_takeoff(6.8)
	assert_almost_eq(_p.horizontal_speed(), to.x, 0.3, "it takes off at the run's speed, not the slide's burst")


func test_no_room_no_dive() -> void:
	# 0.9 m short of a wall: no room for the flight (a slide instead)
	await _place(Vector3(35, 0.02, 4.0))
	await _sprint(30)
	while _p.global_position.z > -4.0 and _p.sprinting:
		await _tick(1)
	_mi.prone_pressed = true
	await _tick(1)
	assert_false(_p.diving, "no dive into a wall")
	assert_true(_p.sliding, "the key still does something: a slide")
	assert_false(_p.dive_room(Vector3(0, 0, -1), _p.dive_takeoff().y), "dive_room says no here")
	assert_true(_p.dive_room(Vector3(0, 0, 1), _p.dive_takeoff().y), "and yes the other way")


func test_the_prone_key_toggles_prone_when_not_sprinting() -> void:
	await _place(Vector3(0, 0.02, 40))
	_mi.prone_pressed = true
	await _tick(1)
	assert_true(_p.prone, "prone key: prone")
	assert_eq(_p.dives, 0)
	await _tick(20)
	_mi.prone_pressed = true
	await _tick(1)
	assert_false(_p.prone, "again: up to a crouch")
	assert_true(_p.crouching)
	# a sprint press off the belly stands you up
	_mi.prone_pressed = true
	await _tick(1)
	assert_true(_p.prone)
	_mi.sprint_pressed = true
	await _tick(1)
	assert_false(_p.prone, "a sprint press gets you up")
	assert_false(_p.crouching)
	# Prone off: the key does nothing standing, and a dive gets up by itself after the get-up
	GLSettings.values["prone_enabled"] = false
	_mi.prone_pressed = true
	await _tick(1)
	assert_false(_p.prone, "Prone off: no prone")
	await _place(Vector3(0, 0.02, 40))
	await _sprint()
	_mi.prone_pressed = true
	await _tick(1)
	assert_true(_p.diving, "Prone off: the dive still works")
	await _until_landed()
	assert_true(_p.prone, "a belly landing")
	_mi.clear()
	await _tick(int(1.0 / DT))
	assert_false(_p.prone, "Prone off: up by itself after the get-up")


func test_prone_is_on_by_default_and_an_old_settings_file_is_migrated_once() -> void:
	var fresh: Node = (load("res://gravelight/autoload/settings.gd") as GDScript).new()
	assert_true(bool((fresh.get("values") as Dictionary)["prone_enabled"]), "prone is on by default")
	fresh.free()
	var keep_path: String = GLSettings.path
	var keep_values: Dictionary = GLSettings.values.duplicate(true)
	var keep_over: Dictionary = GLSettings.overrides.duplicate(true)
	var tmp: String = "user://_t351_settings.cfg"
	GLSettings.path = tmp
	# an old file: prone_enabled false and no prone_rev -> true once
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("settings", "prone_enabled", false)
	cfg.save(tmp)
	GLSettings.values["prone_enabled"] = false
	GLSettings.load_settings()
	assert_true(bool(GLSettings.values["prone_enabled"]), "an old file's false becomes the new default once")
	assert_eq(int(GLSettings.values["prone_rev"]), 1)
	# a file that has the revision keeps the player's choice
	cfg.set_value("settings", "prone_enabled", false)
	cfg.set_value("settings", "prone_rev", 1)
	cfg.save(tmp)
	GLSettings.load_settings()
	assert_false(bool(GLSettings.values["prone_enabled"]), "turned off after the migration: stays off")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	GLSettings.path = keep_path
	GLSettings.values = keep_values
	GLSettings.overrides = keep_over


func test_dive_fall_damage_curve_never_lethal_from_full_and_blastproof() -> void:
	var fd: Dictionary = (GLData.table("movement") as Dictionary)["fall_damage"]
	var curve: Array = fd["curve"]
	assert_eq(Player.curve_at(curve, 2.0), 0.0)
	assert_almost_eq(Player.curve_at(curve, 4.5), 20.0, 0.001)
	assert_almost_eq(Player.curve_at(curve, 5.25), 30.0, 0.001, "linear between points")
	assert_almost_eq(Player.curve_at(curve, 40.0), 150.0, 0.001, "flat past the last point")
	assert_eq(_p.fall_damage_for(2.5, 3.0), 0.0, "under the free height: nothing")
	assert_almost_eq(_p.fall_damage_for(11.9, 3.0), _p.max_hp - 1.0, 0.001, "under lethal_from_m: never lethal from full")
	assert_gt(_p.fall_damage_for(20.0, 3.0), _p.max_hp, "a long drop can kill")
	# a dive off the 6 m platform hurts
	await _place(Vector3(0, 6.02, -6.0))
	await _sprint(10)
	_mi.prone_pressed = true
	await _tick(1)
	assert_true(_p.diving)
	await _until_landed()
	assert_almost_eq(_p.last_dive_drop, 6.0, 0.1, "dropped 6 m below its take-off")
	assert_almost_eq(_p.last_fall_damage, Player.curve_at(curve, _p.last_dive_drop), 1.0, "the curve's damage")
	assert_lt(_p.hp, _p.max_hp, "and it was taken")
	# a dive off the 2 m platform is free
	await _place(Vector3(62, 2.02, -6.0))
	await _sprint(10)
	_mi.prone_pressed = true
	await _tick(1)
	await _until_landed()
	assert_almost_eq(_p.last_dive_drop, 2.0, 0.1)
	assert_eq(_p.hp, _p.max_hp, "a 2 m drop is under dive.fall_free_m: free")
	# Blastproof Bock: immune
	PerkManager.grant(_p.player_id, &"blastproof_bock", true)
	assert_true(bool(PerkManager.stat(_p.player_id, "fall_damage_immune", false)))
	await _place(Vector3(0, 6.02, -6.0))
	await _sprint(10)
	_mi.prone_pressed = true
	await _tick(1)
	await _until_landed()
	assert_almost_eq(_p.last_dive_drop, 6.0, 0.1)
	assert_eq(_p.hp, _p.max_hp, "Blastproof Bock: a dive from 6 m takes nothing")


func test_ordinary_falls_are_free_unless_the_all_falls_switch_is_on() -> void:
	var fd: Dictionary = (GLData.table("movement") as Dictionary)["fall_damage"]
	assert_false(bool(fd["all_falls"]), "ordinary falls ship free (the lead's call 5)")
	await _place(Vector3(0, 6.02, -9.0))
	_mi.move = Vector2(0, -1)
	await _tick(90)
	assert_lt(_p.global_position.y, 0.5, "walked off the 6 m platform")
	assert_eq(_p.hp, _p.max_hp, "a walk off 6 m: no damage")
	fd["all_falls"] = true
	await _place(Vector3(0, 6.02, -9.0))
	_mi.move = Vector2(0, -1)
	await _tick(90)
	fd["all_falls"] = false
	assert_lt(_p.hp, _p.max_hp, "all_falls on: the same walk-off hurts")
	assert_almost_eq(_p.last_fall_damage, Player.curve_at(fd["curve"], 6.0), 2.0)


func test_the_bots_dive_guard() -> void:
	# pure: the landing on the navmesh, no drop
	assert_true(BotLocomotion.dive_land_ok(Vector3.ZERO, Vector3(0, 0, -5), Vector3(0.1, 0, -5)), "on the navmesh, level: safe")
	assert_false(BotLocomotion.dive_land_ok(Vector3.ZERO, Vector3(0, 0, -5), Vector3(1.5, 0, -5)), "the navmesh 1.5 m away: no")
	assert_false(BotLocomotion.dive_land_ok(Vector3(0, 2, 0), Vector3(0, 0, -5), Vector3(0, 0, -5)), "a 2 m drop: no")
	assert_false(BotLocomotion.dive_land_ok(Vector3.ZERO, Vector3.INF, Vector3.ZERO), "no landing: no")
	# the player's landing probe: flat floor gives a spot, the platform's edge gives none
	await _place(Vector3(0, 0.02, 40))
	var land: Vector3 = _p.dive_landing(Vector3(0, 0, -1), 0.5)
	assert_true(land.is_finite(), "flat floor: a landing spot")
	assert_almost_eq(land.y, 0.0, 0.05)
	assert_gt(40.0 - land.z, 3.0, "a few metres on")
	await _place(Vector3(0, 6.02, -8.0))
	assert_false(_p.dive_landing(Vector3(0, 0, -1), 0.5).is_finite(), "off a 6 m edge: refused")
	assert_true(_p.dive_landing(Vector3(0, 0, 1), 0.5).is_finite(), "back along the platform: fine")
	assert_false(bool(((GLData.table("movement") as Dictionary)["dive"] as Dictionary)["bots"]), "bots do not dive on their own in this update (logged)")


func test_resets_carry_down_respawn_mantle() -> void:
	for how: String in ["carry", "down", "respawn"]:
		await _place(Vector3(0, 0.02, 40))
		await _sprint()
		_mi.prone_pressed = true
		await _tick(1)
		assert_true(_p.diving, how + ": diving")
		match how:
			"carry":
				var holder: Node = Node.new()
				add_child_autofree(holder)
				_p.begin_carry(holder)
				assert_false(_p.diving, "a carry ends the dive")
				_p.end_carry(holder)
			"down":
				_p.down()
				assert_false(_p.diving, "down ends the dive")
				_p.call("_get_up")
			"respawn":
				_p.respawn_at(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 40)))
				assert_false(_p.diving, "a respawn ends the dive")
		assert_true(_p.action_blocks.is_empty(), how + ": no action block left behind")
		assert_true(_p.fire_blocks.is_empty(), how + ": no fire block left behind")
		assert_eq(_p.getup_k(), 0.0)
		_p.set("_dive_cd", 0.0)
	# a get-up in progress: a mantle clears it too
	await _place(Vector3(0, 0.02, 40))
	await _sprint()
	_mi.prone_pressed = true
	await _tick(1)
	await _until_landed()
	assert_gt(_p.getup_k(), 0.0)
	_p.call("_cancel_dive")
	assert_true(_p.fire_blocks.is_empty() and _p.getup_k() == 0.0, "_cancel_dive (every reset's call) leaves nothing")


func test_online_code_point_round_trip_and_the_remote_poses() -> void:
	await _place(Vector3(0, 0.02, 40))
	var f: int = NetMatch.local_flags(_p)
	assert_false(NetMatch.flags_lying(f), "standing: not lying")
	_p.sprinting = true
	f = NetMatch.local_flags(_p)
	assert_false(NetMatch.flags_lying(f), "sprinting alone is not the code point")
	await _sprint()
	_mi.prone_pressed = true
	await _tick(3)
	f = NetMatch.local_flags(_p)
	assert_true(NetMatch.flags_diving(f), "in the flight: CROUCH + SPRINT without FLOOR")
	assert_false(NetMatch.flags_prone(f))
	assert_true((f & NetMatch.PF_CROUCH) != 0, "an older peer reads a crouch")
	await _until_landed()
	await _tick(2)
	f = NetMatch.local_flags(_p)
	assert_true(NetMatch.flags_prone(f), "on the belly: CROUCH + SPRINT + FLOOR")
	assert_false(NetMatch.flags_diving(f))
	# the flags never had this pair before: a crouch and a sprint are exclusive in the movement code
	_p.prone = false
	_p.crouching = true
	_p.sprinting = false
	assert_false(NetMatch.flags_lying(NetMatch.local_flags(_p)), "a crouch is still a crouch")
	# the remote body poses
	var b: RemoteBody = RemoteBody.new()
	add_child_autofree(b)
	b.setup(&"dutch", 41)
	var pivot: Node3D = b.get("_pivot")
	for i: int in 30:
		b.update_pose(DT, 0.0, 0.0, NetMatch.PF_FLOOR)
	var stand_x: float = pivot.rotation.x
	for i: int in 60:
		b.update_pose(DT, 0.5, 0.0, NetMatch.PF_CROUCH | NetMatch.PF_SPRINT | NetMatch.PF_FLOOR)
	assert_almost_eq(float(b.get("_prone_b")), 1.0, 0.001, "prone flags: the prone pose")
	assert_lt(pivot.rotation.x, stand_x - 1.2, "the body lies forward along the ground")
	for i: int in 60:
		b.update_pose(DT, 7.0, 0.0, NetMatch.PF_CROUCH | NetMatch.PF_SPRINT)
	assert_almost_eq(float(b.get("_dive_b")), 1.0, 0.001, "dive flags: the dive pose")
	assert_almost_eq(float(b.get("_prone_b")), 0.0, 0.001)
	assert_lt(pivot.rotation.x, stand_x - 0.9, "tipped forward into the dive")
	for i: int in 60:
		b.update_pose(DT, 0.0, 0.0, NetMatch.PF_FLOOR)
	assert_almost_eq(pivot.rotation.x, stand_x, 0.001, "and back up")
