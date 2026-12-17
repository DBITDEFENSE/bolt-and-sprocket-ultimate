extends GutTest

const Feedback := preload("res://gravelight/ui/combat_feedback.gd")


func test_highlight_keeps_the_visible_edge_and_skips_invalid_projections() -> void:
	var viewport := Rect2(0, 0, 1920, 1080)
	assert_true(TakedownHud.diamond_visible(Vector2(960, 540), 9.0, viewport))
	assert_true(TakedownHud.diamond_visible(Vector2(-8, 540), 9.0, viewport))
	assert_false(TakedownHud.diamond_visible(Vector2(-10, 540), 9.0, viewport))
	assert_false(TakedownHud.diamond_visible(Vector2(1e12, 0), 9.0, viewport))
	assert_false(TakedownHud.diamond_visible(Vector2(NAN, INF), 9.0, viewport))
	assert_false(TakedownHud.diamond_visible(Vector2.ONE, 0.0, viewport))


func test_console_ignores_events_before_the_mode_installs_its_bindings() -> void:
	var key := &"dev_console"
	var bound := InputMap.has_action(key)
	var bindings: Array = InputMap.action_get_events(key) if bound else []
	var deadzone := InputMap.action_get_deadzone(key) if bound else 0.0
	if bound:
		InputMap.erase_action(key)
	var was_open := GLConsole.is_open()
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_QUOTELEFT
	GLConsole._unhandled_input(press)
	if bound:
		InputMap.add_action(key, deadzone)
		for binding: InputEvent in bindings:
			InputMap.action_add_event(key, binding)
	assert_eq(GLConsole.is_open(), was_open)


func test_enabled_hit_cues_are_distinct_and_available() -> void:
	var expected := {
		Feedback.HIT: ["hitmarker"],
		Feedback.HEAD: ["headshot"],
		Feedback.KILL: ["kill_confirm"],
		Feedback.HEAD_KILL: ["kill_confirm", "headshot"],
	}
	for priority: int in expected:
		var keys := []
		for cue: Array in Feedback.cues(priority, {}):
			keys.append(cue[0])
			assert_true(AudioDirector.has_sound(str(cue[0])))
		assert_eq(keys, expected[priority])
		assert_true(Feedback.cues(priority, {"hit_sounds": false}).is_empty())


func test_strongest_confirmation_wins_across_one_burst() -> void:
	var priority := 0
	for event: Array in [[false, false], [false, true], [true, false], [true, true], [false, false]]:
		priority = maxi(priority, Feedback.rank(event[0], event[1]))
	assert_eq(priority, Feedback.HEAD_KILL)
	assert_eq(Feedback.rank(true, false), Feedback.KILL)
	assert_eq(Feedback.rank(false, true), Feedback.HEAD)
	assert_eq(Feedback.rank(false, false), Feedback.HIT)


func test_local_burst_flushes_once_and_reduced_motion_suppresses_the_punch() -> void:
	var saved := GLSettings.values.duplicate(true)
	GLSettings.values.merge({"hit_sounds": false, "impact_effects": true,
		"reduce_motion": false, "reduce_camera_motion": false, "screen_shake": 1.0, "camera_sway": "full"}, true)
	var hud := Hud.new()
	add_child_autofree(hud)
	# The actor only receives signals here. Do not run the separate world-space
	# takedown or shield probes on a fixture that has no physical map.
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	var player := Player.new()
	autofree(player)
	hud.player = player
	GLBus.enemy_hit_feedback.emit(2, true, true)
	assert_eq(hud._hit_rank, 0)
	GLBus.enemy_hit_feedback.emit(1, false, false)
	GLBus.enemy_hit_feedback.emit(1, true, true)
	GLBus.enemy_hit_feedback.emit(1, true, false)
	GLBus.enemy_hit_feedback.emit(1, false, false)
	assert_eq(hud._hit_rank, Feedback.HEAD_KILL)
	assert_true(hud._hitmarker._kill and hud._hitmarker._head)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(hud._hit_rank, 0)
	assert_gt(player._shake, 0.0)
	GLBus.enemy_hit_feedback.emit(1, true, false)
	assert_true(hud._hitmarker._kill and not hud._hitmarker._head)
	player._shake = 0.0
	GLSettings.values.reduce_motion = true
	GLBus.enemy_hit_feedback.emit(1, true, true)
	await get_tree().process_frame
	assert_eq(player._shake, 0.0)
	hud.player = null
	GLSettings.values = saved


func test_reduced_motion_and_shake_disable_extra_motion_and_marks() -> void:
	for settings: Dictionary in [{"impact_effects": false}, {"reduce_motion": true}, {"reduce_camera_motion": true},
			{"screen_shake": 0.0}, {"camera_sway": "off"}]:
		assert_eq(Feedback.strength(settings), 0.0)
		assert_eq(Feedback.spatter(1.0, settings), Vector2.ZERO)
	assert_eq(Feedback.strength({"screen_shake": 1.5}), 1.0)
	assert_eq(Feedback.strength({"camera_sway": "reduced"}), 0.5)


func test_only_a_nearby_blast_can_add_blood_and_gore_is_respected() -> void:
	assert_eq(Feedback.spatter(0.23, {}), Vector2.ZERO)
	var near := Feedback.spatter(0.5, {})
	assert_true(near.x > 0.0)
	assert_eq(near.y, 0.0)
	var close := Feedback.spatter(1.0, {"gore": "full"})
	assert_true(close.x > near.x and close.y > 0.0)
	for mode: String in ["off", "low"]:
		assert_eq(Feedback.spatter(1.0, {"gore": mode}), Vector2(close.x, 0))


func test_gain_and_purchase_totals_never_cancel() -> void:
	assert_eq(Feedback.slip_amount(10, 20, 100), 30)
	assert_eq(Feedback.slip_amount(-10, -20, 100), -30)
	assert_eq(Feedback.slip_amount(10, -25, 100), -25)
	assert_eq(Feedback.slip_amount(10, 20, Feedback.SLIP_MERGE_MS + 1), 20)


func test_scrip_popups_reuse_one_label_per_sign() -> void:
	var hud := Hud.new()
	add_child_autofree(hud)
	for i in range(30):
		hud._scrip_pop(10)
		hud._scrip_pop(-10)
	assert_eq(hud._scrip_anchor.get_child_count(), 2)
	assert_true(hud._slips[0].text.begins_with("+"))
	assert_true(hud._slips[1].text.begins_with("-"))
	assert_ne(hud._slips[0].position.y, hud._slips[1].position.y)


func test_round_transition_does_not_capture_input_or_run_under_reduced_motion() -> void:
	var light := Feedback.RoundLight.new()
	add_child_autofree(light)
	assert_eq(light.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	light.pulse(true, 0.5, 0.0)
	assert_false(light.visible)
	assert_null(light._fade)
	light.pulse(true, 0.5, 1.0)
	assert_true(light._fade.is_valid())
	light.pulse(false, 0.0, 0.0)
	assert_false(light.visible)
	assert_false(light._fade.is_valid())
