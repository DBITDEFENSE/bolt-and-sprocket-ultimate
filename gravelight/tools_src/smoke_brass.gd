extends Node
## T-354 (UPDATE 25 section 5) smoke: the brass in the Gun Feel Gym as a real match. Fires a magazine of the Thompson,
## the Garand to its last round (the clip and the ping), the Kar98k (the case leaves on the bolt's stroke, not on the
## shot), the Trench Gun and an MG42 belt (the pool cap holds), throws cases over the upper floor and into the 7 m pit
## (both come to rest on the floor under them) and over every pad (the tink is the pad's surface).
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_brass.tscn [-- --feel=heavy]
## Prints "[brass] ..." lines and "[brass] RESULT PASS|FAIL".

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"

var _map: Node3D
var _p: Player
var _cfg: Dictionary
var _fails: PackedStringArray = []
var _pool: CasingPool


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GLSettings.values["vfx_quality"] = "high"
	GameState.god_mode = true
	_cfg = GLData.load_json("res://data/gravelight/test_gym.json")
	print("[brass] feel preset: %s" % GLFeel.current())
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[brass] %-76s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _place(pos: Vector3, yaw_deg: float) -> void:
	Input.action_release(&"fire")
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", 0.0)
	await _frames(6)


func _arm(id: StringName) -> WeaponInstance:
	var h: WeaponHolder = _p.weapons
	h.give_weapon(id)
	h.current_index = h.slots.find(h.find_weapon(id))
	h.call("_rebuild_gun")
	h.set("_swap_t", 0.0)
	var w: WeaponInstance = h.current()
	w.refill()
	return w


func _aim_at_lane() -> void:
	var t10: Node3D = _map.find_child("Target_10", true, false) as Node3D
	var tpos: Vector3 = t10.global_position + Vector3(0, 0.95, 0)
	var eye: Vector3 = _p.camera.global_position
	var dx: float = tpos.x - eye.x
	var dz: float = tpos.z - eye.z
	_p.rotation.y = atan2(-dx, -dz)
	_p.set("_pitch", atan2(tpos.y - eye.y, Vector2(dx, dz).length()))


func _tap(frames_held: int = 3, frames_after: int = 12) -> void:
	Input.action_press(&"fire")
	await _frames(frames_held)
	Input.action_release(&"fire")
	await _frames(frames_after)


func _families_live() -> Dictionary:
	var out: Dictionary = {}
	for s: int in _pool.live_slots():
		var f: String = str(_pool.case_info(s)["family"])
		out[f] = int(out.get(f, 0)) + 1
	return out


func _run() -> void:
	await _frames(30)
	_p = _map.get_node("Player1") as Player
	_pool = Effects.casings
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	_pool.log_tinks = true
	var lane: Dictionary = _cfg["lane"]
	var firing: Vector3 = Vector3(float(lane["firing_x"]), 0.05, float(lane["firing_z"]))

	# ---- the Thompson: a magazine, a case per shot
	await _place(firing, 0.0)
	var w: WeaponInstance = _arm(&"thompson")
	_aim_at_lane()
	_pool.clear_all()
	var mag0: int = w.mag
	Input.action_press(&"fire")
	await _frames(70)
	Input.action_release(&"fire")
	var fired: int = mag0 - w.mag
	_check(fired >= 10, "the Thompson fired %d rounds" % fired)
	_check(_pool.ejected == fired, "a .45 case per shot (%d cases, %d shots)" % [_pool.ejected, fired])
	_check(_families_live().get("45", 0) == _pool.live_count() and _pool.live_count() > 0, "they are .45 cases: %s" % str(_families_live()))
	await _frames(240)
	_check(_pool.lying_count() == _pool.live_count(), "after four seconds every case lies on the floor (%d of %d)" % [_pool.lying_count(), _pool.live_count()])
	_check(_pool.live_count() > 0, "and they stay (%d)" % _pool.live_count())

	# ---- the Garand: the clip and the ping on the last round only
	w = _arm(&"m1_garand")
	_aim_at_lane()
	_pool.clear_all()
	w.mag = 2
	await _tap()
	_check(_pool.ejected == 1 and not _families_live().has("clip_enbloc"), "the first round: a case, the clip stays in (%s)" % str(_families_live()))
	var mag_part: Node3D = (_p.weapons.get("_parts") as Dictionary).get("Mag") as Node3D
	await _frames(40)
	await _tap()
	_check(w.mag == 0, "the last round is fired")
	_check(_pool.ejected == 3 and _families_live().get("clip_enbloc", 0) == 1, "the last round: a case and the clip leave (%s)" % str(_families_live()))
	_check(mag_part == null or not mag_part.visible, "the clip is out of the receiver")
	await _frames(240)
	var clip_slot: int = -1
	for s: int in _pool.live_slots():
		if _pool.case_info(s)["family"] == "clip_enbloc":
			clip_slot = s
	_check(clip_slot >= 0 and _pool.case_info(clip_slot)["state"] == "lay", "the clip lies on the floor")
	var clip_keys: Array = []
	for t: Dictionary in _pool.tink_log:
		clip_keys.append(str(t["key"]))
	_check(clip_keys.any(func(k: String) -> bool: return k.begins_with("clip_land_")), "and landed with its own sound %s" % str(clip_keys))

	# ---- the Kar98k: on the bolt's stroke
	w = _arm(&"kar98k")
	_aim_at_lane()
	_pool.clear_all()
	await _tap(3, 10)
	_check(_pool.ejected == 0, "the Kar98k's case does not leave on the shot")
	await _frames(90)
	_check(_pool.ejected == 1, "it leaves on the bolt's stroke (%d)" % _pool.ejected)

	# ---- the Trench Gun: the hull on the pump
	w = _arm(&"trench_gun")
	_aim_at_lane()
	_pool.clear_all()
	await _tap(3, 6)
	_check(_pool.ejected == 0, "the hull stays in on the shot")
	await _frames(70)
	_check(_pool.ejected == 1 and _families_live().get("12ga_red", 0) == 1, "and leaves on the pump: a red 12 gauge hull (%s)" % str(_families_live()))

	# ---- the MG42: a belt, the cap holds
	w = _arm(&"mg42")
	_aim_at_lane()
	_pool.clear_all()
	var cap: int = _pool.cap()
	var peak: int = 0
	Input.action_press(&"fire")
	for i: int in 240:
		await _frames(1)
		peak = maxi(peak, _pool.live_count())
	Input.action_release(&"fire")
	_check(_pool.ejected > cap, "a belt throws more than the cap (%d cases)" % _pool.ejected)
	_check(peak <= cap and peak == cap, "and the pool never holds more than %d (peak %d)" % [cap, peak])

	# ---- two floor heights: the upper floor and the pit
	await _place(Vector3(45.0, 0.05, 3.0), 0.0)
	_pool.clear_all()
	var up_slot: int = _pool.eject("9mm", Vector3(40.0, 1.0, 3.0), Vector3(0.5, 0.5, 0), Basis.IDENTITY)
	var pit_slot: int = _pool.eject("9mm", Vector3(45.0, 1.0, 11.0), Vector3(0.5, 0.5, 0), Basis.IDENTITY)
	await _frames(300)
	var up_y: float = (_pool.case_info(up_slot)["p"] as Vector3).y
	var pit_y: float = (_pool.case_info(pit_slot)["p"] as Vector3).y
	var depth: float = float(_cfg["pit"]["depth"])
	_check(_pool.case_info(up_slot)["state"] == "lay" and absf(up_y) < 0.05, "a case over the upper floor lies at its height (y %.3f)" % up_y)
	_check(_pool.case_info(pit_slot)["state"] == "lay" and absf(pit_y + depth) < 0.05, "a case over the pit falls to the pit floor (y %.3f, depth %.1f)" % [pit_y, depth])

	# ---- the pads: the tink is the pad's surface
	for s: Variant in _cfg["surfaces"]:
		var id: String = str((s as Dictionary)["id"])
		var pad: Node3D = _map.find_child("Pad_" + id, true, false) as Node3D
		if pad == null:
			_check(false, "pad " + id)
			continue
		await _place(pad.global_position + Vector3(0, 0.1, 1.2), 0.0)
		_pool.clear_all()
		_pool.eject("45", pad.global_position + Vector3(0, 1.4, 0), Vector3.ZERO, Basis.IDENTITY)
		await _frames(90)
		var keys: Array = []
		for t2: Dictionary in _pool.tink_log:
			keys.append(str(t2["key"]))
		_check(keys.has("brass_tink_" + id), "pad %-6s: the tink is %s (%s)" % [id, "brass_tink_" + id, str(keys)])

	print("[brass] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
