extends Node3D
## Dev tool (headless): measures gun feel numerically for every weapon.
##   godot --headless --path . res://gravelight/tools_src/feel_probe.tscn
## Per weapon: shots fired in 2 s of held trigger at 30/60/144 fps vs the data rpm (auto) — cadence must not
## depend on frame rate; camera recoil peak and how much is left 0.5 s after the last shot; viewmodel kick
## peak and settle; that a semi-auto click 0.08 s early is buffered; that nothing goes NaN.
## UPDATE 25 (T-353): then the gun's layers under the --feel= preset, or Classic and Heavy ("[layers] ..." lines).
## Prints "[feel] RESULT PASS|FAIL".

var _p: Player
var _fails: int = 0


func _ready() -> void:
	print("[feel] feel preset: %s (--feel=<name> after -- picks one)" % GLFeel.current())   # T-357
	var floor_body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)
	_p = Player.new()
	add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_p.set_physics_process(false)
	await get_tree().process_frame
	GameState.god_mode = true
	var ids: Array = (GLData.table("weapons")["weapons"] as Dictionary).keys()
	for id: Variant in ids:
		_probe(StringName(str(id)))
	_probe(&"mp40_up")
	_probe(&"kar98k_up")
	# UPDATE 25 (T-353): the gun's layers per preset: the one --feel= named, else Classic and Heavy
	var named: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--feel="):
			named = a.trim_prefix("--feel=")
	for preset: String in ([named] if named != "" else ["classic", "heavy"]):
		_layers(preset)
	print("[feel] RESULT %s (%d problems)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("[feel] FAIL ", what)


func _reset(id: StringName) -> WeaponInstance:
	var h: WeaponHolder = _p.weapons
	h.give_weapon(id)
	h.current_index = h.slots.find(h.find_weapon(id))
	h.call("_rebuild_gun")
	var w: WeaponInstance = h.current()
	w.reserve = 9999
	w.mag = 9999 if w.data.has("stream") or w.mag_size() > 0 else w.mag
	h.set("_swap_t", 0.0)
	h.set("_fire_cd", 0.0)
	# UPDATE 25 (T-353): the wonder weapons' own fire logic keeps its cooldown and state per holder (the Lodestone's
	# lift / hold, the Undertow's harpoon): a fresh one per measurement, or a press lands in the last test's cooldown
	h.set("_lode", null)
	h.set("_harpoon", null)
	_p.set("_rk", Vector2.ZERO)
	_p.set("_rk_v", Vector2.ZERO)
	_p.set("_pitch", 0.0)
	return w


func _probe(id: StringName) -> void:
	var w: WeaponInstance = _reset(id)
	var row: Dictionary = w.data
	if row.has("bell"):
		return
	var rpm: float = w.f("rpm", 300.0)
	var auto: bool = w.fire_mode == "auto"
	var line: String = "%-14s %-8s rpm %4d" % [id, w.weapon_class(), int(rpm)]
	# cadence at three frame rates
	for fps: int in [30, 60, 144]:
		w = _reset(id)
		var dt: float = 1.0 / float(fps)
		var shots: int = 0
		var t: float = 0.0
		var prev: int = w.mag
		while t < 2.0:
			_p.weapons.tick(dt, {"fire_pressed": true, "fire_held": true} if auto else {"fire_pressed": true, "fire_held": true})
			if w.mag < prev:
				shots += prev - w.mag
			prev = w.mag
			w.mag = maxi(w.mag, 50)
			prev = w.mag
			t += dt
		var expect: float = rpm / 60.0 * 2.0
		line += "  %dfps:%d" % [fps, shots]
		if auto and not row.has("stream"):
			_check(absf(float(shots) - expect) <= maxf(2.0, expect * 0.04), "%s cadence at %d fps: %d shots, expected ~%.0f" % [id, fps, shots, expect])
	# recoil response: one shot, then watch the camera spring for 0.6 s at 60 fps
	w = _reset(id)
	_p.weapons.tick(1.0 / 60.0, {"fire_pressed": true, "fire_held": true})
	var peak: float = 0.0
	var vm_peak: float = 0.0
	var vm: Node3D = _p.weapons.get("_vm")
	var hip: Vector3 = _p.weapons.get("_hip")
	for i: int in 36:
		_p.weapons.tick(1.0 / 60.0, {})
		_p.call("_update_camera", 1.0 / 60.0)
		var rk: Vector2 = _p.get("_rk")
		peak = maxf(peak, rk.x)
		vm_peak = maxf(vm_peak, (_p.weapons.get("_vk_p") as Vector3).length())
		_check(not is_nan(rk.x) and not is_nan(vm.position.x), "%s NaN in recoil" % id)
	var left: float = (_p.get("_rk") as Vector2).x
	line += "  cam peak %.2f deg (left %.2f)  vm kick %.1f mm" % [rad_to_deg(peak), rad_to_deg(left), vm_peak * 1000.0]
	if not row.has("stream"):
		_check(peak > 0.0, "%s: no camera kick" % id)
		_check(absf(left) < peak * 0.35 + 0.0005, "%s: camera recoil not recovering (%.3f of %.3f)" % [id, left, peak])
	# semi-auto buffer: a click 0.08 s before the gun is ready still fires
	if not auto and not row.has("stream") and 60.0 / rpm > 0.12:
		w = _reset(id)
		_p.weapons.tick(1.0 / 60.0, {"fire_pressed": true, "fire_held": true})
		var m0: int = w.mag
		_p.weapons.set("_fire_cd", 0.08)
		if row.has("gravity"):
			_p.weapons.gravity_logic().set("_cd", 0.08)   # (their own cooldown, not the holder's)
		elif row.has("harpoon"):
			_p.weapons.harpoon_logic().set("_cd", 0.08)
		_p.weapons.tick(1.0 / 60.0, {"fire_pressed": true, "fire_held": true})
		for i: int in 8:
			_p.weapons.tick(1.0 / 60.0, {"fire_held": true})
		_check(w.mag == m0 - 1, "%s: early semi-auto click was dropped" % id)
	print("[feel] ", line)


## UPDATE 25 (T-353): the gun's layers measured under a preset (the boot preset, or each of Classic and Heavy when no
## --feel= was given): sway travel and turn at the cap, strafe tilt at a walk-speed strafe, the jump's and a 7 m/s
## landing's peak, the kick of the six pattern guns (peak and settle), the ADS time per class.
func _layers(preset: String) -> void:
	GLFeel.apply_preset(preset)
	var h: WeaponHolder = _p.weapons
	var line: String = "[layers] %-8s" % preset
	var cap: float = GLFeel.f("gunfeel.sway.cap")
	line += "  sway %.1f mm / %.2f deg" % [cap * GLFeel.f("gunfeel.sway.pos_x") * 1000.0, rad_to_deg(cap * GLFeel.f("gunfeel.sway.rot_yaw"))]
	_reset(&"thompson")
	h.set("_strafe", 0.0)
	h.set("_strafe_v", 0.0)
	_p.velocity = h.global_basis * Vector3(float(GLData.table("player")["walk_speed"]), 0.0, 0.0)
	for i: int in 90:
		h.call("_animate", 1.0 / 60.0, false)
	line += "  tilt %.2f deg" % rad_to_deg(absf(float(h.get("_strafe_show"))))
	_p.velocity = Vector3.ZERO
	for what: String in ["jump", "land"]:
		_reset(&"mp40")
		for n: String in ["_jl_p", "_jl_pv", "_jl_r", "_jl_rv", "_vk_p", "_vk_pv"]:
			h.set(n, Vector3.ZERO)
		if what == "jump":
			h.on_jump()
		else:
			h.on_landed(7.0)
		var hi: float = 0.0
		var lo: float = 0.0
		for j: int in 60:
			h.call("_animate", 1.0 / 60.0, false)
			var y: float = (h.get("_vk_p_show") as Vector3).y
			hi = maxf(hi, y)
			lo = minf(lo, y)
		line += "  %s %+.1f/%+.1f mm" % [what, hi * 1000.0, lo * 1000.0]
	_check(not is_nan(float(h.get("_strafe_show"))), "%s: layers NaN" % preset)
	print(line)
	var kl: String = "[layers] %-8s  kick" % preset
	for id: StringName in [&"thompson", &"m1_garand", &"kar98k", &"m1911", &"mg42", &"trench_gun"]:
		_reset(id)
		for n2: String in ["_vk_p", "_vk_pv", "_vk_r", "_vk_rv"]:
			h.set(n2, Vector3.ZERO)
		h._vm_kick(1.0)
		var peak: float = 0.0
		var vals: PackedFloat32Array = []
		for k: int in 90:
			h.call("_animate", 1.0 / 60.0, false)
			var z: float = (h.get("_vk_p_show") as Vector3).z
			vals.append(z)
			peak = maxf(peak, absf(z))
		var settle: float = 0.0
		for m: int in vals.size():
			if absf(vals[m]) > peak * 0.05:
				settle = float(m + 1) / 60.0
		kl += "  %s %.1f mm %.2f s" % [id, peak * 1000.0, settle]
	print(kl)
	var al: String = "[layers] %-8s  ads_time" % preset
	for id2: StringName in [&"m1911", &"thompson", &"m1_garand", &"kar98k", &"stg44", &"mg42", &"trench_gun", &"springfield"]:
		al += "  %s %.2f" % [id2, WeaponInstance.create(id2).f("ads_time", 0.0)]
	print(al)
	GLFeel.reset()
