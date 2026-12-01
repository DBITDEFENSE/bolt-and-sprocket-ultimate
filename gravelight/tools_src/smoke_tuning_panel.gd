extends Node
## T-357 (UPDATE 25 section 8) smoke: the tuning panel in the Gun Feel Gym, driven through the real input actions.
## F1 opens it (a dev run), the player keeps walking, a click on the panel is no shot, a slider changes the walk
## speed live, holding F2 flips to preset B and back with the unsaved edit intact, a preset is saved to user:// and
## loaded again, the match is a practice match with the TUNING tag, F1 closes it and gives the mouse back.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_tuning_panel.tscn
## Prints "[tuning] ..." lines and "[tuning] RESULT PASS|FAIL".

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const PRESET: String = "smoke_t357"

var _map: Node3D
var _p: Player
var _panel: TuningPanel
var _fails: PackedStringArray = []
var _shots: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GameState.god_mode = true
	GLFeel.apply_preset("classic")   # the numbers below are Classic's
	DevLauncher.used = true   # this process is a dev run
	print("[tuning] feel preset: %s" % GLFeel.current())
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	GLBus.weapon_fired.connect(func(_pid: int, _w: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void: _shots += 1)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[tuning] %-76s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _action(name_: StringName, pressed: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = name_
	ev.pressed = pressed
	Input.parse_input_event(ev)
	await _frames(2)


func _release_all() -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire", &"ads", &"crouch", &"jump"]:
		Input.action_release(a)


## Walks forward from the open room's west side and returns the steady speed after `frames` physics frames.
func _speed_after(frames: int) -> float:
	_release_all()
	_p.global_position = Vector3(14.0, 0.05, 20.0)
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(-90.0)
	_p.set("_stamina", 4.0)
	await _frames(10)
	Input.action_press(&"move_forward")
	await _frames(frames)
	var v: float = _p.horizontal_speed()
	Input.action_release(&"move_forward")
	await _frames(20)
	return v


func _run() -> void:
	await _frames(30)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	_panel = get_tree().get_first_node_in_group(TuningPanel.GROUP) as TuningPanel
	_check(_panel != null, "the map carries the tuning panel node")
	_check(GLFeel.panel_allowed(), "the gate is open in a dev run")
	_check(not _panel.is_open(), "it starts closed")
	_check(_p.weapons.current() != null, "the player holds a gun (%s)" % str(_p.weapons.current().id if _p.weapons.current() != null else "none"))

	# ---- F1 opens it; the game keeps running
	var v0: float = await _speed_after(70)
	_check(v0 > 3.0, "walk speed without the panel: %.2f m/s" % v0)
	var mouse_before: Input.MouseMode = Input.mouse_mode
	await _action(&"tuning_panel", true)
	await _action(&"tuning_panel", false)
	_check(_panel.is_open(), "F1 opens the panel")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the cursor is free while it is open")
	var v1: float = await _speed_after(70)
	_check(absf(v1 - v0) < 0.15, "movement keys stay live with the panel open (%.2f m/s)" % v1)
	_check(_p.fire_blocks.has(TuningPanel.SOURCE) and _p.action_blocks.has(TuningPanel.SOURCE), "the gun is blocked while the cursor is free")
	var s0: int = _shots
	Input.action_press(&"fire")
	await _frames(12)
	Input.action_release(&"fire")
	await _frames(10)
	_check(_shots == s0, "a click on the panel is no shot (%d shots)" % (_shots - s0))
	_check(_panel.rows().size() >= 5, "the panel has its slider rows (%d)" % _panel.rows().size())

	# ---- a slider changes the speed
	var path: String = "player.walk_speed"
	var sl: HSlider = _panel.slider_for(path)
	_check(sl != null, "the walk speed has a slider")
	sl.value = 6.0
	_check(is_equal_approx(GLFeel.f(path), 6.0), "the slider wrote the table (%.2f)" % GLFeel.f(path))
	_check(ProfileSave.practice, "a changed value makes it a practice match")
	_panel.refresh_tag()
	_check(_panel.tag_visible(), "and the TUNING tag shows")
	var v2: float = await _speed_after(70)
	_check(v2 > v1 * 1.25, "the player's speed changed live (%.2f -> %.2f m/s)" % [v1, v2])
	_check(_panel.row_changed(path), "the row is marked changed")

	# ---- A/B: hold F2 for Heavy, let go for Classic with the edit intact
	GLFeel.set_ab("classic", "heavy")
	var edit: float = GLFeel.f(path)
	await _action(&"tuning_ab", true)
	_check(_panel.ab_active() and is_equal_approx(GLFeel.f(path), float(GLFeel.preset_value("heavy", path))), "holding F2 plays preset B (walk %.2f)" % GLFeel.f(path))
	var vb: float = await _speed_after(70)
	_check(vb < v2 * 0.9, "and the player really walks at B's speed (%.2f m/s)" % vb)
	await _action(&"tuning_ab", false)
	_check(not _panel.ab_active() and is_equal_approx(GLFeel.f(path), edit), "letting go brings A back with the unsaved edit (%.2f)" % GLFeel.f(path))

	# ---- save a preset, wipe, load it
	var saved: String = _panel.save_as(PRESET)
	_check(saved != "" and FileAccess.file_exists(saved), "the preset is saved under user://feel_presets/")
	GLFeel.reset()
	_check(not is_equal_approx(GLFeel.f(path), edit), "reset puts the files back")
	_check(_panel.pick_preset(PRESET) and is_equal_approx(GLFeel.f(path), edit), "the saved preset loads again (%.2f)" % GLFeel.f(path))
	_panel.delete_selected()
	_check(not GLFeel.is_user_preset(PRESET), "and can be deleted")

	# ---- close: F1 again; the mouse and the gun are the game's
	await _action(&"tuning_panel", true)
	await _action(&"tuning_panel", false)
	_check(not _panel.is_open(), "F1 closes the panel")
	_check(Input.mouse_mode == mouse_before, "the mouse goes back to what the game had")
	_check(not _p.fire_blocks.has(TuningPanel.SOURCE) and not _p.action_blocks.has(TuningPanel.SOURCE), "the gun is free again")
	_check(not GameState.input_blocked, "no input stays blocked")
	GLFeel.reset()
	print("[tuning] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
