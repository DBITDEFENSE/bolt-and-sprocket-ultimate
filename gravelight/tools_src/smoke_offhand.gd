extends Node
## UPDATE 25 (T-353) off-hand interactions smoke on the Test Range: the real Player holds Use on a thing in front of
## it, for each off-hand kind (buy a wall gun, a perk, a door, the power lever, the Crucible, a revive, a part), with
## the Heavy preset: the left hand leaves the gun during the hold, the use lands on exactly the frame it lands with
## the off-hand layer switched off (the hand is presentation only; the hold's timing and prompt are the Player's), the
## act plays and the hand is back on the grip after. The stand-ins are Interactables that name their kind (the meta
## the class map resolves to: the class map itself is checked against the real classes). Also: the watch key.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_offhand.tscn
## Prints "[offhand] ..." lines and "[offhand] RESULT PASS|FAIL".


class StandIn extends Interactable:
	var used: int = 0
	var used_frame: int = -1
	var frame: int = 0

	func get_prompt(_player: Player) -> String:
		return "Use"

	func interact(_player: Player) -> void:
		used += 1
		used_frame = frame

	func _physics_process(_d: float) -> void:
		frame += 1


var _map: Node3D
var _p: Player
var _fails: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GameState.god_mode = true
	GLFeel.apply_preset("heavy")
	_map = (load("res://gravelight/maps/test_range/test_range.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[offhand] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _grip_gap() -> float:
	var h: WeaponHolder = _p.weapons
	var vm: Node3D = h.get("_vm")
	var model: Node3D = h.get("_model")
	var g: Vector3 = (vm.transform * (h.get("_gun") as Node3D).transform * model.transform) * (model.get_node("LeftHand") as Node3D).position
	return (h.get("_hand_l") as Node3D).position.distance_to(g)


## Holds Use on a stand-in of `kind` until it is used (or 3 s); returns [frames from the press to the use, the hand
## left the gun during the hold].
func _use(kind: String, hold_s: float) -> Array:
	var thing: StandIn = StandIn.new()
	thing.set_meta(&"offhand_kind", kind)
	thing.interact_size = Vector3(0.8, 0.8, 0.8)
	_map.add_child(thing)
	var cam: Camera3D = _p.camera
	thing.global_position = cam.global_position - cam.global_basis.z * 1.1
	await _frames(3)
	thing.frame = 0
	var left: bool = false
	Input.action_press(&"interact")
	for i: int in int(hold_s * 60.0) + 60:
		await _frames(1)
		if _p.weapons.offhand_source == &"interact" and _grip_gap() > 0.05:
			left = true
		if thing.used > 0:
			break
	Input.action_release(&"interact")
	var frames: int = thing.used_frame
	thing.queue_free()
	await _frames(2)
	return [frames, left]


func _run() -> void:
	await _frames(20)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	_p.global_position = Vector3(20.0, 0.05, 28.0)
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	_p.set("_pitch", 0.0)
	var h: WeaponHolder = _p.weapons
	h.give_weapon(&"kar98k")
	h.set("_swap_t", 0.0)
	await _frames(40)
	_check(_grip_gap() < 0.003, "the left hand starts on the grip (%.4f m, %s, reloading %s, swap %.2f)" % [_grip_gap(), String(h.current().id), h.is_reloading(), float(h.get("_swap_t"))])
	var hold: float = float(GLData.table("player")["interact_hold_seconds"])
	var OH: Dictionary = GLData.table("gunfeel")["offhand"]
	for kind: String in ["buy", "perk", "door", "lever", "crucible", "revive", "part"]:
		GLFeel.set_live("gunfeel.layers.offhand.on", false)
		var off: Array = await _use(kind, hold)
		GLFeel.set_live("gunfeel.layers.offhand.on", true)
		var on: Array = await _use(kind, hold)
		_check(int(on[0]) > 0 and int(on[0]) == int(off[0]), "%s: the use lands on the same frame with the hand on or off (%d / %d)" % [kind, int(on[0]), int(off[0])])
		_check(bool(on[1]), "%s: the left hand leaves the gun during the hold" % kind)
		_check(not bool(off[1]), "%s: with the layer off the hand stays on the gun" % kind)
		var act: Dictionary = OH["actions"][kind]
		await _frames(int(ceil((float(act["act_s"]) + float(act["return_s"])) * 60.0)) + 6)
		_check(h.offhand_source == &"" and _grip_gap() < 0.003, "%s: the hand is back on the grip (%.4f m)" % [kind, _grip_gap()])
	# the class map against the real classes
	var made: Array[Node] = []
	for pair: Array in [[WallBuy, "buy"], [PerkMachine, "perk"], [BuyDoor, "door"], [PowerSwitch, "lever"], [Crucible, "crucible"], [RevivePoint, "revive"], [BuildablePart, "part"]]:
		var n: Node = (pair[0] as Script).new()
		made.append(n)
		_check(WeaponHolder.interact_kind(n) == str(pair[1]), "class map: %s -> %s" % [str(pair[1]), WeaponHolder.interact_kind(n)])
	for n2: Node in made:
		n2.free()
	# the watch: hold O
	RoundManager.current_round = 12
	Input.action_press(&"check_watch")
	await _frames(30)
	_check(h.offhand_source == &"watch", "check_watch raises the watch")
	var watch: Node3D = h.get("_watch")
	_check(watch != null and watch.visible and int(watch.call("shown_round")) == 12, "the watch shows round 12")
	Input.action_press(&"ads")
	await _frames(20)
	_check(h.offhand_source != &"watch", "aiming puts it down")
	Input.action_release(&"ads")
	Input.action_release(&"check_watch")
	await _frames(20)
	_check(_grip_gap() < 0.003, "and the hand is back on the grip")
	GLFeel.reset()
	print("[offhand] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
