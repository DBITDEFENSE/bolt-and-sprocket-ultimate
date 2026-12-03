extends GutTest
## UPDATE 27b (T-374): the key strip on the jet's HUD (JetKeyHints), its rows and states, the contract's add_row, the
## setting jet_key_hints, the view toast and NO BOMBS LEFT, the bomb row's one-time pulse, the strip's place clear of
## the other HUD pieces at 1280x720, 1920x1080 and 4K, and the how-to line. A world of its own (a SubViewport with
## own_world_3d), a real JetFlight with its HUD (the local pilot), stepped by hand.

const DT: float = 1.0 / 60.0
const PID: int = 1
const START: Vector3 = Vector3(12, 0, 700)
const ORDER: Array = [&"bomb", &"bomb_view", &"view", &"missile", &"weapon_mode", &"target_next", &"target_nearest", &"autoland", &"assist", &"airbrake", &"eject", &"bot"]

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}
var _keep_phase: int = 0
var _keep_pad: bool = false
var _keep_seen: Variant = null


func before_each() -> void:
	GLSettings.apply_bindings()
	_keep = {}
	for k: String in ["jet_assist_level", "jet_key_hints", "jet_ground_avoid", "jet_keys_w_climbs"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_key_hints"] = "always"
	GLSettings.values["gore"] = "off"
	_keep_phase = GameState.phase
	_keep_pad = GLSettings.using_pad
	var hs: Variant = ProfileSave.profile.get("hints_seen", null)
	_keep_seen = (hs as Dictionary).duplicate() if hs is Dictionary else null
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	GLSettings.using_pad = false
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	_p = Player.new()
	_p.player_id = PID
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]
	GameState.phase = _keep_phase
	GLSettings.using_pad = _keep_pad
	if _keep_seen is Dictionary:
		ProfileSave.profile["hints_seen"] = _keep_seen
	else:
		ProfileSave.profile.erase("hints_seen")


func _fly(level: String = "assisted") -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


func _airborne(f: JetFlight) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = Vector3(12, 200, 300)
	f.s.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	FlightModel.trim_level(f.s, 85.0, f.fm)
	f.aim_dir = Vector3.FORWARD
	f.agl = 200.0


func _step(f: JetFlight, ov: Dictionary, n: int = 1) -> void:
	for i: int in n:
		f.input_override = ov
		f.step(DT)


func _line(h: JetKeyHints, id: StringName) -> Dictionary:
	for l: Variant in h.lines:
		if (l as Dictionary)["id"] == id:
			return l
	return {}


func test_the_strip_has_the_rows_in_order_with_the_live_keys() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	assert_not_null(h, "the local pilot's flight has the strip")
	if h == null:
		return
	h.rebuild()
	var ids: Array = []
	for l: Variant in h.lines:
		ids.append((l as Dictionary)["id"])
	gut.p("MEASURE rows: %s" % str(h.lines))
	# (T-374's own rows in the brief's order; rows other sections add through add_row, such as the fall's eject_now,
	# may stand anywhere among them)
	var mine: Array = []
	for id: Variant in ids:
		if ORDER.has(id):
			mine.append(id)
	var want: Array = []
	for id: StringName in ORDER:
		if ids.has(id):
			want.append(id)
	assert_eq(mine, want, "T-374's rows in the brief's order")
	for id: StringName in [&"bomb", &"view", &"assist", &"airbrake", &"eject", &"bot"]:
		assert_true(ids.has(id), "a row for %s" % id)
	assert_eq(str(_line(h, &"bomb")["key"]), "Right mouse", "the bomb is the right mouse button, spelled out")
	assert_eq(str(_line(h, &"view")["key"]), JetKeyHints.key_text(&"jet_camera", false), "the view key is the live binding")
	assert_true(str(_line(h, &"bomb")["text"]).contains("(%d)" % f.bombs), "the bomb row carries the count: " + str(_line(h, &"bomb")["text"]))
	# a rebound key shows at once
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_N
	var old: Array = InputMap.action_get_events(&"jet_camera")
	InputMap.action_erase_events(&"jet_camera")
	InputMap.action_add_event(&"jet_camera", ev)
	h.rebuild()
	assert_eq(str(_line(h, &"view")["key"]), "N", "a rebound key shows on the next rebuild")
	InputMap.action_erase_events(&"jet_camera")
	for e: InputEvent in old:
		InputMap.action_add_event(&"jet_camera", e)
	# a pad shows the pad's names
	GLSettings.using_pad = true
	h.rebuild()
	assert_ne(str(_line(h, &"bomb")["key"]), "Right mouse", "on a pad, the pad's button")
	GLSettings.using_pad = false


func test_rows_dim_when_they_cannot_be_used() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null:
		fail_test("no strip")
		return
	h.rebuild()
	assert_eq(int(_line(h, &"bomb")["state"]), 0, "on the ground the bomb row is dim")
	assert_eq(int(_line(h, &"view")["state"]), 1, "the view key always works")
	_airborne(f)
	h.rebuild()
	assert_eq(int(_line(h, &"bomb")["state"]), 1, "airborne with bombs: lit")
	if not _line(h, &"target_next").is_empty():
		assert_eq(int(_line(h, &"target_next")["state"]), 0, "no targets: the next-target row is dim")
		assert_eq(int(_line(h, &"target_nearest")["state"]), 0, "no targets: the nearest-target row is dim")
	f.bombs = 0
	h.rebuild()
	assert_eq(int(_line(h, &"bomb")["state"]), 0, "no bombs left: dim")
	assert_true(str(_line(h, &"bomb")["text"]).contains("(0)"))
	assert_eq(str(_line(h, &"eject")["text"]), "hold: eject", "in the air the bail key ejects")


func test_add_row_replaces_by_id_in_place_and_appends_new_ids() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null:
		fail_test("no strip")
		return
	h.rebuild()
	var n0: int = h.lines.size()
	var at: int = -1
	for i: int in h.lines.size():
		if (h.lines[i] as Dictionary)["id"] == &"eject":
			at = i
	JetKeyHints.add_row(f, &"eject", &"jet_bail", "hold: eject", func() -> Variant: return "EJECT NOW")
	h.rebuild()
	assert_eq(h.lines.size(), n0, "the same id replaces the row")
	assert_eq((h.lines[at] as Dictionary)["id"], &"eject", "in its place")
	assert_eq(int((h.lines[at] as Dictionary)["state"]), 2, "a String from `when` is an alert")
	assert_eq(str((h.lines[at] as Dictionary)["text"]), "EJECT NOW", "shown in place of the label")
	JetKeyHints.add_row(f, &"flight_school", &"jet_gear", "gear", func(fl: JetFlight) -> bool: return fl.phase == JetFlight.Phase.AIR)
	h.rebuild()
	assert_eq((h.lines[h.lines.size() - 1] as Dictionary)["id"], &"flight_school", "a new id goes at the end")
	assert_eq(int((h.lines[h.lines.size() - 1] as Dictionary)["state"]), 0, "`when` may take the flight (on the ground: dim)")
	JetKeyHints.add_row(f, &"nothing", &"no_such_action", "x", Callable())
	h.rebuild()
	assert_true(_line(h, &"nothing").is_empty(), "a row whose action does not exist is left out")


func test_the_setting_always_first_off() -> void:
	GLSettings.values["jet_key_hints"] = "off"
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	assert_false(h != null and h.shown, "off: no strip")
	f.queue_free()
	await get_tree().physics_frame
	ProfileSave.profile["hints_seen"] = {}
	GLSettings.values["jet_key_hints"] = "first"
	var lim: int = int(GLData.table("jet_controls").get("hints", {}).get("first_flights", 3))
	var shown: Array = []
	for i: int in lim + 2:
		var g: JetFlight = _fly()
		var gh: JetKeyHints = JetKeyHints.of(g)
		shown.append(gh != null and gh.shown)
		g.queue_free()
		await get_tree().physics_frame
	gut.p("MEASURE first: %s" % str(shown))
	for i: int in shown.size():
		assert_eq(bool(shown[i]), i < lim, "first: the strip on the first %d flights only (%s)" % [lim, str(shown)])
	assert_true(GLSettings.values.has("jet_key_hints") and GLSettings.values.has("jet_ground_avoid") and GLSettings.values.has("jet_keys_w_climbs"),
		"the three settings are declared (saved and loaded)")


func test_the_view_key_and_an_empty_bomb_bay_say_so() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null or f.cam == null:
		fail_test("no strip or camera")
		return
	_airborne(f)
	_step(f, {"aim": Vector3.FORWARD, "camera": true})
	assert_eq(h.toast_text, "VIEW: COCKPIT" if f.cam.cockpit else "VIEW: CHASE", "the view key names the view")
	assert_gt(h.toast_t, 1.5, "for about two seconds")
	var first: String = h.toast_text
	_step(f, {"aim": Vector3.FORWARD, "camera": true})
	assert_ne(h.toast_text, first, "and the other view the next time")
	f.bombs = 0
	_step(f, {"aim": Vector3.FORWARD, "bomb": true})
	assert_eq(h.toast_text, "NO BOMBS LEFT", "a bomb with none left says so")
	GLSettings.values["jet_key_hints"] = "off"
	h.shown = false
	_step(f, {"aim": Vector3.FORWARD, "camera": true})
	assert_true(h.toast_text.begins_with("VIEW"), "the toast shows even with the strip off")


func test_the_bomb_row_pulses_once_when_the_dead_are_under_the_nose() -> void:
	var f: JetFlight = _fly()
	var m: JetControlsMod = JetControlsMod.of(f)
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null:
		fail_test("no strip")
		return
	_airborne(f)
	_step(f, {"aim": Vector3.FORWARD}, 30)
	assert_false(m.pulsed, "nobody under the nose: no pulse")
	var bp: Vector3 = f.bomb_point()
	assert_true(bp.is_finite(), "a bomb point")
	var z: Node3D = Node3D.new()
	_host.add_child(z)
	z.global_position = bp
	f.test_zombies = [z]
	_step(f, {"aim": Vector3.FORWARD}, 30)
	assert_true(m.pulsed, "the dead under the nose with bombs aboard: the bomb row pulses")
	assert_gt(h.pulse_t, 0.0)
	h.pulse_t = 0.0
	_step(f, {"aim": Vector3.FORWARD}, 30)
	assert_eq(h.pulse_t, 0.0, "only once a flight")
	z.queue_free()


func test_the_strip_is_clear_of_the_other_hud_pieces_and_readable() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null:
		fail_test("no strip")
		return
	_airborne(f)
	h.rebuild()
	var base0: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)), float(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	var hm: Vector2 = MenuKit.hud_margin(base0)
	var feed: Rect2 = Rect2(base0.x - hm.x - 474.0, hm.y + 64.0, 478.0, 3.0 * 54.0)   # SquadFeed with three rows (top right; it shows up to five for 6 s)
	var r10: Rect2 = h.strip_rect(base0)
	gut.p("MEASURE strip, its own %d rows: %s (the squad feed %s)" % [h.lines.size(), str(r10), str(feed)])
	assert_false(r10.intersects(feed), "the strip's own rows sit under a squad feed of three rows")
	# (two more rows, as other sections may add)
	JetKeyHints.add_row(f, &"extra1", &"jet_gear", "gear", Callable())
	JetKeyHints.add_row(f, &"extra2", &"jet_flaps", "flaps", Callable())
	h.rebuild()
	# (the project stretches canvas_items from a 1920x1080 base, aspect kept: a 1280x720 or a 4K window both draw the HUD
	# on the 1920x1080 canvas, scaled; the layout is checked there, the type's size on the real pixels below)
	var base: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)), float(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	for vp: Vector2 in [base]:
		var r: Rect2 = h.strip_rect(vp)
		var m: Vector2 = MenuKit.hud_margin(vp)
		var br: Vector2 = Vector2(vp.x - m.x, vp.y - m.y)
		var weapons: Rect2 = Rect2(br.x - 320.0, br.y - 374.0, 320.0, 396.0)           # JetTargetHud's panel and JetHud's right cluster
		var warnings: Rect2 = Rect2(vp.x * 0.5 - 420.0, 90.0, 840.0, 190.0)              # the warnings, the assist note, the landing calls
		var reticle: Rect2 = Rect2(vp * 0.5 - Vector2(160, 160), Vector2(320, 320))        # the aim and gun markers' usual place
		gut.p("MEASURE strip at %s: %s (rows %d)" % [str(vp), str(r), h.lines.size()])
		assert_true(Rect2(Vector2.ZERO, vp).encloses(r), "%s: on the screen" % str(vp))
		assert_false(r.intersects(weapons), "%s: clear of the weapons panel (%s vs %s)" % [str(vp), str(r), str(weapons)])
		assert_false(r.intersects(warnings), "%s: clear of the warnings" % str(vp))
		assert_false(r.intersects(reticle), "%s: clear of the middle" % str(vp))
		assert_lt(r.position.x + r.size.x, vp.x - m.x + 0.5, "%s: inside the safe margin" % str(vp))
	var px: int = mini(JetHud.sz(int(h.hc.get("label_px", 18))), JetHud.sz(int(h.hc.get("key_px", 18))))
	gut.p("MEASURE type: %d px on the canvas, %.1f px at 1280x720, %.1f px at 4K" % [px, px * 720.0 / base.y, px * 2160.0 / base.y])
	assert_gte(px * 720.0 / base.y, 14.0, "14 px at 1280x720")


func test_howto_names_the_bomb_the_view_the_missile_the_auto_land_and_the_eject() -> void:
	var t: String = JetFlight.howto_text(false)
	gut.p("MEASURE howto: %s" % t)
	for a: StringName in [&"jet_bomb", &"jet_camera", &"jet_missile", &"jet_autoland", &"jet_bail", &"jet_throttle_up", &"jet_bomb_view"]:
		assert_true(t.contains("[%s]" % JetFlight.key(a, false)), "the how-to names %s's key" % a)
	assert_true(t.contains("bomb") and t.contains("change view") and t.contains("eject"), "in plain words")
	var tp: String = JetFlight.howto_text(true)
	assert_true(tp.contains("[%s]" % JetFlight.key(&"jet_bail", true)) and tp.contains("[%s]" % JetFlight.key(&"jet_camera", true)), "the pad's names on a pad")


func test_the_old_keys_line_stands_down_while_the_strip_shows() -> void:
	var f: JetFlight = _fly()
	var h: JetKeyHints = JetKeyHints.of(f)
	if h == null:
		fail_test("no strip")
		return
	assert_true(JetKeyHints.showing(f), "the strip shows: JetTargetHud leaves its keys line out")
	h.shown = false
	assert_false(JetKeyHints.showing(f), "the strip off: the old line comes back")
