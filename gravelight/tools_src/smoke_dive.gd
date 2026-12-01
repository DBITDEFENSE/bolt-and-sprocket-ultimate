extends Node
## T-351 the dolphin dive, end to end through the real input: the local Player on a bare arena (a floor, a 6 m
## ledge, a 2 m ledge). Checks: sprint + the prone key dives on flat ground (no fire in the flight, a belly landing
## into prone, the get-up, then up again with sprint held); a dive off the 6 m ledge hurts by the fall_damage curve
## and one off the 2 m ledge does not; the zombie knock hook is called on every belly landing (T-355's
## CloseQuarters.dive_knock is wired to it by the lead); the controller's own bindings (the joypad events bound to
## sprint, crouch and the left stick: sprint, then HOLD B) dive; the prone key toggles prone standing still.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_dive.tscn [-- --feel=heavy]
## Prints "[dive] ..." lines and "[dive] RESULT PASS|FAIL".

const DT: float = 1.0 / 60.0


## The local player with a counter on the knock hook (the hook is an empty function until the lead wires T-355's).
class HookPlayer extends Player:
	var knocks: int = 0

	func dive_knock_hook() -> void:
		knocks += 1


var _p: HookPlayer
var _fails: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GLSettings.values["prone_enabled"] = true
	GameState.god_mode = false
	GameState.player_ids = [1]
	GLSettings.apply_bindings()
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _m(what: String, value: Variant) -> void:
	print("[dive] %-60s = %s" % [what, str(value)])


func _check(cond: bool, what: String) -> void:
	print("[dive] %-74s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.global_position = (a + b) * 0.5


func _release_all() -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire", &"ads", &"crouch", &"jump", &"prone"]:
		Input.action_release(a)


func _place(pos: Vector3) -> void:
	_release_all()
	_p.call("_cancel_dive")
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	_p.prone = false
	_p.crouching = false
	_p.sliding = false
	_p.sprinting = false
	_p.hp = _p.max_hp
	_p.set("_stamina", 4.0)
	_p.set("_dive_cd", 0.0)
	_p.set("_slide_cd", 0.0)
	await _ticks(12)


func _run() -> void:
	_box(Vector3(-60, -1, -120), Vector3(60, 0, 60))
	_box(Vector3(-5, 0, -10), Vector3(5, 6, 10))     # 6 m ledge, north edge z = -10
	_box(Vector3(20, 0, -10), Vector3(26, 2, 10))    # 2 m ledge
	_p = HookPlayer.new()
	_p.name = "Player1"
	add_child(_p)
	_p.global_position = Vector3(0, 0.05, 40)
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	_p.set_process_unhandled_input(false)
	await _ticks(20)
	_m("preset", GLFeel.current())
	await _flat()
	await _ledges()
	await _pad()
	await _prone_toggle()
	_release_all()
	print("[dive] RESULT %s%s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else " (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


## Sprint + the prone key on flat ground.
func _flat() -> void:
	await _place(Vector3(-30, 0.02, 40))
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _ticks(30)
	var z0: float = _p.global_position.z
	var k0: int = _p.knocks
	Input.action_press(&"prone")
	Input.action_press(&"fire")        # fire held through the take-off: nothing may leave the gun in the flight
	await _ticks(2)
	Input.action_release(&"prone")
	_check(_p.diving, "flat: sprint + prone key dives")
	var ammo0: int = _p.weapons.current().mag if _p.weapons.current() != null else 0
	var n: int = 0
	while _p.diving and n < 120:
		await _ticks(1)
		n += 1
	Input.action_release(&"fire")
	var ammo1: int = _p.weapons.current().mag if _p.weapons.current() != null else 0
	_check(ammo1 == ammo0, "flat: no shot in the flight (fire held)")
	_check(_p.prone, "flat: a belly landing into prone")
	_check(_p.knocks == k0 + 1, "flat: the zombie knock hook ran on the landing")
	_check(_p.fire_blocks.has(&"getup"), "flat: no fire in the get-up")
	var g: int = 0
	while _p.getup_k() > 0.0 and g < 120:
		await _ticks(1)
		g += 1
	_m("flat: flight ticks / get-up ticks", "%d / %d" % [n, g])
	await _ticks(30)
	_check(not _p.prone and not _p.crouching, "flat: sprint held through the get-up: up and running")
	_check(_p.sprinting, "flat: sprinting again")
	_m("flat: take-off to here (m)", "%.2f" % absf(_p.global_position.z - z0))


func _ledge_dive(x: float, h: float) -> void:
	await _place(Vector3(x, h + 0.02, -6.0))
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _ticks(10)
	Input.action_press(&"prone")
	await _ticks(2)
	Input.action_release(&"prone")
	var n: int = 0
	while _p.diving and n < 200:
		await _ticks(1)
		n += 1
	_release_all()
	await _ticks(2)


func _ledges() -> void:
	var curve: Array = ((GLData.table("movement") as Dictionary)["fall_damage"] as Dictionary)["curve"]
	await _ledge_dive(0.0, 6.0)
	_m("6 m ledge: drop m / damage / hp", "%.2f / %.1f / %.1f" % [_p.last_dive_drop, _p.last_fall_damage, _p.hp])
	_check(absf(_p.last_dive_drop - 6.0) < 0.15, "6 m ledge: the dive dropped 6 m")
	_check(_p.hp < _p.max_hp and absf((_p.max_hp - _p.hp) - Player.curve_at(curve, _p.last_dive_drop)) < 1.0, "6 m ledge: hurt by the curve")
	_check(_p.hp > 0.0 and not _p.downed, "6 m ledge: not lethal from full health")
	await _ledge_dive(23.0, 2.0)
	_m("2 m ledge: drop m / hp", "%.2f / %.1f" % [_p.last_dive_drop, _p.hp])
	_check(_p.hp == _p.max_hp, "2 m ledge: free (under dive.fall_free_m)")
	# a plain walk off the 6 m ledge stays free (all_falls off)
	await _place(Vector3(0, 6.02, -8.5))
	Input.action_press(&"move_forward")
	await _ticks(90)
	_release_all()
	_check(_p.global_position.y < 0.5 and _p.hp == _p.max_hp, "a walk off 6 m: ordinary falls stay free")


## The controller's own bindings: the joypad events InputMap has for sprint, crouch and forward.
func _joy(action: StringName, on: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			var b: InputEventJoypadButton = (ev as InputEventJoypadButton).duplicate()
			b.pressed = on
			Input.parse_input_event(b)
			return
		if ev is InputEventJoypadMotion:
			var m: InputEventJoypadMotion = (ev as InputEventJoypadMotion).duplicate()
			m.axis_value = signf(m.axis_value) * (1.0 if on else 0.0)
			Input.parse_input_event(m)
			return
	_check(false, "pad: %s has a joypad binding" % action)


func _pad() -> void:
	await _place(Vector3(-30, 0.02, 40))
	_joy(&"move_forward", true)
	_joy(&"sprint", true)
	await _ticks(2)
	_joy(&"sprint", false)            # (L3 is a click: Hold mode keeps it held here)
	_joy(&"sprint", true)
	await _ticks(30)
	_check(_p.sprinting, "pad: stick forward + L3 sprints")
	_joy(&"crouch", true)
	var n: int = 0
	while not _p.diving and n < 40:
		await _ticks(1)
		n += 1
	_joy(&"crouch", false)
	_m("pad: ticks from B down to the dive", n)
	_check(_p.diving, "pad: sprint, then HOLD B dives")
	while _p.diving:
		await _ticks(1)
	_joy(&"sprint", false)
	_joy(&"move_forward", false)
	_check(_p.prone, "pad: and lands prone")
	# a tap of B is a slide
	await _place(Vector3(-30, 0.02, 40))
	_joy(&"move_forward", true)
	_joy(&"sprint", true)
	await _ticks(30)
	var d0: int = _p.dives
	_joy(&"crouch", true)
	await _ticks(2)
	_joy(&"crouch", false)
	var slid: bool = _p.sliding
	await _ticks(30)
	_joy(&"sprint", false)
	_joy(&"move_forward", false)
	_check(slid and _p.dives == d0, "pad: a tap of B is still a slide")


func _prone_toggle() -> void:
	await _place(Vector3(-30, 0.02, 40))
	Input.action_press(&"prone")
	await _ticks(2)
	Input.action_release(&"prone")
	await _ticks(10)
	_check(_p.prone and _p.dives == _p.dives, "standing: the prone key goes prone")
	Input.action_press(&"prone")
	await _ticks(2)
	Input.action_release(&"prone")
	await _ticks(10)
	_check(not _p.prone, "and gets up again")
