extends Node
## T-294: where every gun's barrel points at the hip. For each weapon (base + upgraded) the viewmodel is posed at the
## hip, steady (no sway / bob / kick), and the bore line (SightPoint -> FrontSight, parallel to the barrel) is compared
## with the line from the gun to the crosshair's point `--dist` m ahead (default 15). Prints the error in degrees
## (yaw: + = the barrel points left of the crosshair; pitch: + = above) and fails any gun past --tol degrees
## (default 12). Headless, no GPU:
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/hip_aim_check.tscn -- [--only=a,b] [--tol=12]

var _ids: PackedStringArray = []
var _tol: float = 12.0
var _dist: float = 15.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_ids = PackedStringArray(a.substr(7).split(","))
		elif a.begins_with("--tol="):
			_tol = float(a.substr(6))
		elif a.begins_with("--dist="):
			_dist = float(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	var root3: Node3D = Node3D.new()
	add_child(root3)
	var cam: Camera3D = Camera3D.new()
	root3.add_child(cam)
	var fake: Player = Player.new()
	fake.camera = cam
	var h: WeaponHolder = WeaponHolder.new()
	cam.add_child(h)
	h.setup(fake)
	h.steady = true
	if _ids.is_empty():
		var t: Dictionary = GLData.table("weapons")
		for k: Variant in (t["weapons"] as Dictionary).keys():
			_ids.append(str(k))
		for k2: Variant in (t.get("upgraded", {}) as Dictionary).keys():
			_ids.append(str(k2))
	var fails: int = 0
	print("[hip_aim] %-20s %7s %7s  %s" % ["weapon", "yaw", "pitch", "result"])
	for id_s: String in _ids:
		var id: StringName = StringName(id_s)
		var r: Dictionary = hip_error(h, id, _dist)
		if r.is_empty():
			print("[hip_aim] %-20s (not a gun, or no sight markers)" % id_s)
			continue
		var yaw: float = r["yaw"]
		var pitch: float = r["pitch"]
		var px: Vector2 = r["px"]
		var ok: bool = absf(yaw) <= _tol and absf(pitch) <= _tol
		if not ok:
			fails += 1
		print("[hip_aim] %-20s %7.1f %7.1f  %s  (front sight at %.0f, %.0f px from the crosshair at 720p)" % [id_s, yaw, pitch, "ok" if ok else "FAIL", px.x, px.y])
	print("[hip_aim] RESULT %s (%d over %.1f deg)" % ["PASS" if fails == 0 else "FAIL", fails, _tol])
	get_tree().quit(fails)


## The hip pose's aim error of gun `id` on holder `h` (its camera at the origin, looking down -Z): {yaw, pitch} in
## degrees between the bore (SightPoint -> FrontSight) and the line from the true-size front sight to the crosshair's
## point `dist` m ahead (yaw + = left, pitch + = up), and px: the front sight's offset from the crosshair at 720p,
## 80 degrees. Empty when the id is no gun or has no sight markers. Leaves `h` holding that gun at the hip.
static func hip_error(h: WeaponHolder, id: StringName, dist: float = 15.0) -> Dictionary:
	h.slots.clear()
	h.give_weapon(id)
	h.current_index = h.slots.find(h.find_weapon(id))
	if h.current_index < 0:
		return {}
	h.call("_rebuild_gun")
	h.set("_swap_t", 0.0)
	h.ads_t = 0.0
	for i: int in 40:
		h.tick(1.0 / 60.0, {"ads": false})
	var m: Array = h.sight_marks_camera(true)
	if m.size() < 2:
		return {}
	var rear: Vector3 = m[0]
	var front: Vector3 = m[1]
	var bore: Vector3 = (front - rear).normalized()
	# the compressed viewmodel back to its true size about the eye (directions are unchanged)
	var eye: Vector3 = h.get("_eye_off")
	var c: float = maxf(0.01, float(h.get("_vm_compress")))
	var true_front: Vector3 = eye + (front - eye) / c
	var want: Vector3 = (Vector3(0, 0, -dist) - true_front).normalized()
	return {
		"yaw": rad_to_deg(atan2(-bore.x, -bore.z) - atan2(-want.x, -want.z)),
		"pitch": rad_to_deg(asin(clampf(bore.y, -1, 1)) - asin(clampf(want.y, -1, 1))),
		"px": WeaponHolder.project_offset_px(front, 80.0, 720.0),
	}
