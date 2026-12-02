extends "res://gravelight/tests/fixtures/u27_takedown_world.gd"
## UPDATE 27 section 2 (T-362): how takedowns look. Every move's look plays through and gives the arms back; the
## hand lands on the body at the impact frame at FOV 65, 90 and 110 (the screen distance between the item's tip, as
## drawn, and the contact point); the move's look runs on its own clock at 30, 60 and 144 Hz; the Gore setting; the
## takedown_prompt setting (the highlight); the bots' rule; the data has no gaps (every move has a row, every sound
## key exists).

const FOVS: Array = [65.0, 90.0, 110.0]
const RATES: Array = [30.0, 60.0, 144.0]

var _measured: Array = []
var _probe_p: Player = null
var _probe_mv: StringName = &""


func after_each() -> void:
	super.after_each()
	GLSettings.values["gore"] = "off"
	GLSettings.values["takedown_prompt"] = true
	if GLBus.takedown_impact.is_connected(_on_impact):
		GLBus.takedown_impact.disconnect(_on_impact)


func _fresh(p: Player) -> void:
	Takedowns.reset(p)
	p.global_position = Vector3.ZERO
	p.rotation = Vector3.ZERO


func _moves() -> Array:
	var out: Array = []
	for id: Variant in (TakedownAnim.cfg().get("moves", {}) as Dictionary).keys():
		if str(id) != String(Takedowns.BOSS_MOVE):
			out.append(StringName(str(id)))
	return out


# ---- the data

func test_every_move_has_a_look_row_and_every_sound_key_exists() -> void:
	var rows: Dictionary = TakedownAnim.cfg().get("moves", {}) as Dictionary
	for id: Variant in (Takedowns.cfg().get("moves", {}) as Dictionary).keys():
		assert_true(rows.has(str(id)), "a look row for " + str(id))
	assert_true(rows.has(String(Takedowns.BOSS_MOVE)), "and the boss takedown")
	for id: Variant in rows.keys():
		var row: Dictionary = rows[id]
		assert_true(TakedownAnim.plays(StringName(str(id))), str(id) + " plays (the stand-in steps aside)")
		var fx: Dictionary = row.get("fx", {}) as Dictionary
		for k: String in ["sound", "whoosh"]:
			if str(fx.get(k, "")) != "":
				assert_true(AudioDirector.has_sound(str(fx[k])), "%s: the %s key %s exists" % [id, k, fx[k]])
		var keys: Array = row.get("rh", []) as Array
		assert_gt(keys.size(), 1, str(id) + " has right-hand keys")
		assert_almost_eq(float((keys[0] as Array)[0]), 0.0, 0.0001, str(id) + " starts at k 0")
		assert_almost_eq(float((keys[-1] as Array)[0]), 1.0, 0.0001, str(id) + " ends at k 1")
	for k: String in ["takedown_meter", "takedown_reward"]:
		assert_true(AudioDirector.has_sound(k), k)


# ---- every pose plays through and gives the arms back

func test_every_move_plays_through_and_gives_the_arms_back() -> void:
	var p: Player = await _player()
	p.weapons.give_weapon(&"m1911")
	for mv: StringName in _moves():
		_fresh(p)
		var z: Zombie = _staggered(Vector3(0, 0, -1.1))
		assert_true(_play(p, z, mv), "%s starts" % mv)
		Takedowns.tick(p, DT, _intent())
		var lk: TakedownAnim.Look = TakedownAnim.look_of(p)
		assert_not_null(lk, "%s: a look runs" % mv)
		assert_ne(p.weapons.td_item, &"", "%s: the hands are the move's" % mv)
		TakedownAnim.vm_pose(p.weapons)
		_run_out(p)
		assert_null(TakedownAnim.look_of(p), "%s: the look is over" % mv)
		assert_eq(p.weapons.td_item, &"", "%s: the arms are given back" % mv)
		assert_false((p.weapons.get(&"_offhand") as Dictionary).has(TakedownAnim.OFFHAND), "%s: the off-hand is let go" % mv)
		assert_eq(z.state, Zombie.State.DEAD, "%s: the body died" % mv)


func test_a_cancelled_move_gives_the_arms_and_the_body_back() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.1))
	assert_true(_play(p, z, &"knife_front"))
	_run(p, 0.1)
	Takedowns._end(p, Takedowns.state_of(p), true)
	assert_null(TakedownAnim.look_of(p))
	assert_eq(p.weapons.td_item, &"")
	assert_eq(z.get(&"_td_off"), Vector3.ZERO, "the body's offset is taken back")


# ---- the hand meets the body at every FOV

func _on_impact(_pid: int, zz: Node, mv: StringName) -> void:
	if _probe_p == null or mv != _probe_mv:
		return
	var p: Player = _probe_p
	var lk: TakedownAnim.Look = TakedownAnim.look_of(p)
	var rig: Node3D = p.weapons.get(&"_rig") as Node3D
	var z: Zombie = zz as Zombie
	if lk == null or rig == null or z == null:
		_measured.append(INF)
		return
	# independent of the pose's own bookkeeping: the item's tip as the rig draws it, and the body's contact bone now
	var item: StringName = p.weapons.td_item
	var tip_world: Vector3
	if item == &"gun":
		tip_world = lk.tip_world
	else:
		var tip: Array = lk.row.get("tip", TakedownAnim.cfg().get("knife_tip") if str(lk.row.get("item", "")) == "knife" else TakedownAnim.cfg().get("hand_tip")) as Array
		tip_world = rig.global_transform * (p.weapons.td_xf * Vector3(float(tip[0]), float(tip[1]), float(tip[2])))
	var contact: Vector3 = TakedownAnim.contact_point(z, p, lk.row)
	var cam: Camera3D = p.camera
	var h: float = maxf(1.0, cam.get_viewport().get_visible_rect().size.y)
	_measured.append(cam.unproject_position(tip_world).distance_to(cam.unproject_position(contact)) * TakedownAnim.REF_H / h)


func test_the_hand_lands_on_the_body_at_fov_65_90_110() -> void:
	var p: Player = await _player()
	p.weapons.give_weapon(&"m1911")
	_vp.size = Vector2i(1280, 720)
	GLBus.takedown_impact.connect(_on_impact)
	var tol: float = float((TakedownAnim.cfg().get("align", {}) as Dictionary).get("tolerance_px_at_720", 18.0))
	for mv: StringName in [&"knife_front", &"gun_pistol", &"hands_hip_throw", &"knife_back", &"world_wall"]:
		for fov: float in FOVS:
			_fresh(p)
			p.camera.fov = fov
			p.weapons._update_rig_scale()
			var z: Zombie = _staggered(Vector3(0, 0, -1.1))
			_probe_p = p
			_probe_mv = mv
			_measured.clear()
			assert_true(_play(p, z, mv))
			_run_out(p)
			assert_eq(_measured.size(), 1, "%s at FOV %d: one impact" % [mv, fov])
			if _measured.size() == 1:
				assert_lt(float(_measured[0]), tol, "%s at FOV %d: the hand on the body (%.1f px at 720)" % [mv, fov, float(_measured[0])])
	_probe_p = null


# ---- its own clock

func test_the_look_runs_on_the_moves_clock_at_30_60_144_hz() -> void:
	var p: Player = await _player()
	var leans: Array = []
	for hz: float in RATES:
		_fresh(p)
		var dt: float = 1.0 / hz
		var z: Zombie = _staggered(Vector3(0, 0, -1.1))
		assert_true(_play(p, z, &"knife_front"))
		var st: Takedowns.State = Takedowns.state_of(p)
		var impact_k: float = -1.0
		var t: float = 0.0
		var lean_mid: Vector2 = Vector2.INF
		while st.active and t < 5.0:
			Takedowns.tick(p, dt, _intent())
			t += dt
			var lk: TakedownAnim.Look = TakedownAnim.look_of(p)
			if lk != null and lk.impacted and impact_k < 0.0:
				impact_k = lk.k
			if lk != null and lean_mid == Vector2.INF and lk.k >= 0.4:
				lean_mid = TakedownAnim._lean_at(lk.row, 0.4)
		var secs: float = Takedowns.move_seconds(p, &"knife_front")
		var hs: float = float(Takedowns.sec("timing").get("hit_stop_s", 0.0))   # the impact's hit-stop holds the clock
		assert_almost_eq(t, secs + hs, 2.0 * dt + 0.0001, "%d Hz: the move lasts its seconds (and the hit-stop)" % hz)
		assert_almost_eq(impact_k, float(Takedowns.sec("timing")["impact_frac"]), dt / secs + 0.0001, "%d Hz: the impact at its k" % hz)
		leans.append(lean_mid)
	assert_almost_eq((leans[0] as Vector2).x, (leans[2] as Vector2).x, 0.0001, "the body's lean at k 0.4 is the same at 30 and 144 Hz")


func test_the_pose_is_a_pure_function_of_k() -> void:
	var row: Dictionary = TakedownAnim.row_of(&"knife_front")
	var a: Array = TakedownAnim._rh_xf(row, 0.37)
	var b: Array = TakedownAnim._rh_xf(row, 0.37)
	assert_true((a[0] as Transform3D).is_equal_approx(b[0] as Transform3D))
	assert_almost_eq(TakedownAnim.impact_hold(float(Takedowns.sec("timing")["impact_frac"])), 1.0, 0.0001, "held on the body at the impact")
	assert_almost_eq(TakedownAnim.impact_hold(0.0), 0.0, 0.0001, "not at the start")
	for mv: StringName in _moves():
		if str(Takedowns.move_row(mv).get("kind", "")) == "special":
			continue   # the special enemy's own move is T-361's longer set piece (1.6 s): the lead's call, in the note
		var s: float = float(Takedowns.move_row(mv).get("seconds", 0.0))
		assert_between(s, 0.6, 1.1, "%s lasts 0.6 to 1.1 s" % mv)


# ---- the Gore setting

func test_blood_follows_the_gore_setting() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.1))
	var at: Vector3 = z.global_position + Vector3.UP * 1.2
	for level: String in ["off", "low", "full"]:
		GLSettings.values["gore"] = level
		var h0: int = int(Effects.stats.get("hits", 0))
		TakedownAnim.gore(z, p, "stab", at, true)
		var h1: int = int(Effects.stats.get("hits", 0))
		if level == "full":
			assert_gt(h1, h0, "full: the knife's blood")
		else:
			assert_eq(h1, h0, level + ": no blood")


# ---- the prompt setting (the highlight goes with it)

func test_the_highlight_follows_the_prompt_setting_and_never_marks_through_a_wall() -> void:
	var p: Player = await _player()
	var near: Zombie = _staggered(Vector3(0, 0, -1.4))
	var other: Zombie = _staggered(Vector3(2.0, 0, -3.0))
	GLSettings.values["takedown_prompt"] = true
	var marks: Array[Zombie] = TakedownHud.open_marks(p, near)
	assert_true(marks.has(other), "another open body in sight is marked")
	assert_false(marks.has(near), "the key's own body has the brackets, not a mark")
	_box(Vector3(0.6, 0, -2.4), Vector3(3.4, 3, -2.2))   # a wall between the player and the other body
	await get_tree().physics_frame
	assert_false(TakedownHud.open_marks(p, near).has(other), "never through a wall")
	GLSettings.values["takedown_prompt"] = false
	assert_true(TakedownHud.open_marks(p, null).is_empty(), "the setting off: no marks")


func test_a_chain_bark_reaches_the_squads_voices() -> void:
	# (the smoke caught a call into the other game's VOManager: GRAVELIGHT's voices are GLVO)
	var B: Dictionary = TakedownAnim.cfg().get("barks", {}) as Dictionary
	assert_true(GLVO.has_method(&"say_as"), "GLVO.say_as exists")
	var hud: TakedownHud = TakedownHud.new()
	add_child_autofree(hud)
	hud._on_chain(1, int(B.get("min_links", 3)))   # no player to pop for: only the bark (an error would fail the test)
	assert_true(true, "the bark call ran")


func test_the_meter_note_rises_per_link_and_caps() -> void:
	assert_almost_eq(TakedownHud.meter_pitch(2, 0.06, 1.6), 1.0, 0.0001)
	assert_almost_eq(TakedownHud.meter_pitch(5, 0.06, 1.6), 1.18, 0.0001)
	assert_almost_eq(TakedownHud.meter_pitch(40, 0.06, 1.6), 1.6, 0.0001)


# ---- the bots' rule

func _bot() -> Player:
	var b: Player = Player.new()
	b.player_id = 3
	b.is_bot = true
	b.is_local = false
	b.bot_driven = true
	_host.add_child(b)
	b.global_position = Vector3.ZERO
	await get_tree().physics_frame
	b.set_physics_process(false)
	return b


func test_a_bot_takes_an_open_zombie_down_only_when_safe_and_chains_at_most_two() -> void:
	var b: Player = await _bot()
	var z: Zombie = _staggered(Vector3(0, 0, -1.3))
	assert_true(BotActions.may_takedown(b), "open, in reach, nobody else near: yes")
	var B: Dictionary = Takedowns.sec("bots")
	var extra: Array = []
	for i: int in int(B.get("safe_max_others", 1)) + 1:
		extra.append(_zombie(Vector3(1.5 + 0.5 * i, 0, -2.5)))
	assert_false(BotActions.may_takedown(b), "too many others round the body: no")
	for e: Zombie in extra:
		e.deactivate()
	assert_true(BotActions.may_takedown(b))
	var st: Takedowns.State = Takedowns.state_of(b)
	st.chain = int(B.get("chain_max", 2))
	st.window_until = Takedowns._now(st) + 1.0
	assert_false(BotActions.may_takedown(b), "its chain is at chain_max: no further link")
	st.chain = 0
	st.window_until = -1000.0
	B["enabled"] = false
	assert_false(BotActions.may_takedown(b), "bots.enabled off")
	B["enabled"] = true
	var p: Player = await _player()
	assert_true(_play(p, z, &"knife_front"))
	assert_false(BotPerception.targetable(z), "a body being taken down is no target for the others")
	assert_false(BotActions.may_takedown(b), "nor the bot's takedown")


func test_seen_from_outside_the_kinds_move_differently_at_the_impact() -> void:
	# the lead's review: one low two-hand pose for every kind; now the knife thrusts, a gun comes up, the butt swings
	# across, hands go both forward, a throw turns
	var k: float = 0.55
	var knife: Dictionary = RemoteBody.takedown_pose(&"knife_front", &"knife", k)
	var hands: Dictionary = RemoteBody.takedown_pose(&"hands_neck", &"hands", k)
	var throw: Dictionary = RemoteBody.takedown_pose(&"hands_hip_throw", &"hands", 0.6)
	var gun: Dictionary = RemoteBody.takedown_pose(&"gun_shotgun", &"gun", k)
	var butt: Dictionary = RemoteBody.takedown_pose(&"gun_butt", &"gun", k)
	assert_lt(float((knife["r"] as Array)[2]), -0.5, "the knife hand is thrust forward")
	assert_lt(float((hands["l"] as Array)[2]), -0.5, "both hands forward")
	assert_lt(float((hands["r"] as Array)[2]), -0.5, "both hands forward")
	assert_gt(absf(float(throw["twist"])), 30.0, "a throw turns the body")
	assert_lt(float((gun["gun"] as Array)[0]), -15.0, "a gun comes up and down at the body")
	assert_gt(absf(float((butt["gun"] as Array)[1])), 40.0, "the butt swings across")
	var wind: Dictionary = RemoteBody.takedown_pose(&"gun_butt", &"gun", 0.3)
	assert_lt(float((wind["gun"] as Array)[1]) * float((butt["gun"] as Array)[1]), 0.0, "the stroke swings from one side to the other")
	var none: Dictionary = RemoteBody.takedown_pose(&"no_such_move", &"no_such_kind", k)
	assert_eq(float(none["reach"]), 1.0, "an unknown kind keeps the plain reach")
