extends Node
## Render every resting weapon and arms on layer 20 over transparency.
## godot --audio-driver Dummy --position -4000,-4000 --resolution 640x360 --path . res://gravelight/tools_src/vm_coverage.tscn -- --out=res://.smoke_logs/vm_coverage --sheets
## Bounds are inclusive pixels. lower_right_pct is the share of occupied
## pixels in that quadrant. Center clearance uses each pixel's center.

const AdsCheck = preload("res://gravelight/tools_src/ads_check.gd")
const W := 640
const H := 360
const COLS := 4
const ROWS := 6

var _out := "res://.smoke_logs/vm_coverage"
var _sheets := false
var _view: SubViewport
var _cam: Camera3D
var _fake: Player
var _holder: WeaponHolder
var _csv: FileAccess
var _sheet: Image
var _errors := 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--sheets":
			_sheets = true
	if DisplayServer.get_name() == "headless":
		push_error("vm_coverage needs a renderer")
		get_tree().quit(1)
		return
	_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	_csv = FileAccess.open(_out.path_join("coverage.csv"), FileAccess.WRITE)
	if _csv == null:
		push_error("Cannot write coverage.csv in " + _out)
		get_tree().quit(1)
		return
	_csv.store_line("feel,id,coverage_pct,min_center_px,left,top,right,bottom,lower_right_pct,hip_x,hip_y,hip_z,pitch_deg,yaw_deg,roll_deg,scale_x,scale_y,scale_z,cam_fov,vm_fov")
	_view = SubViewport.new()
	_view.size = Vector2i(W, H)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = 80.0
	_cam.near = 0.01
	_cam.cull_mask = WeaponHolder.VM_LAYER
	_view.add_child(_cam)
	_cam.make_current()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.2
	_cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 20, 0)
	sun.light_energy = 1.2
	_view.add_child(sun)
	_fake = Player.new()
	_fake.camera = _cam
	_holder = WeaponHolder.new()
	_cam.add_child(_holder)
	_holder.setup(_fake)
	_holder.steady = true
	_holder._flash_light.hide()  # idle only, no world flash to pair with transient meshes
	_run.call_deferred()


func _run() -> void:
	var ids := AdsCheck.all_weapon_ids()
	for feel: String in ["heavy", "classic"]:
		GLFeel.apply_preset(feel)
		for i: int in ids.size():
			var id := ids[i]
			_holder.slots.clear()
			_holder.give_weapon(StringName(id))
			_holder._swap_t = 0.0
			_holder.ads_t = 0.0
			_holder.tick(1.0 / 60.0, {"ads": false})
			# Flush the previous model's queue_free before the draw.
			await get_tree().process_frame
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var img := _view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			_measure(img, feel, id)
			if _sheets:
				_tile(img, feel, i, i == ids.size() - 1)
		_csv.flush()
		print("[vm_coverage] %s: %d poses" % [feel, ids.size()])
	_csv.close()
	_holder.hide()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_view.queue_free()
	await get_tree().process_frame
	_fake.free()
	print("[vm_coverage] %s/coverage.csv (%d invalid)" % [_out, _errors])
	get_tree().quit(0 if _errors == 0 else 1)


func _measure(img: Image, feel: String, id: String) -> void:
	var pixels := img.get_data()
	var left := W
	var top := H
	var right := -1
	var bottom := -1
	var count := 0
	var quadrant := 0
	var d2 := INF
	for y: int in H:
		var dy := y + 0.5 - H * 0.5
		var row := y * W * 4 + 3
		for x: int in W:
			if pixels[row + x * 4] < 128:
				continue
			count += 1
			left = mini(x, left)
			top = mini(y, top)
			right = maxi(x, right)
			bottom = maxi(y, bottom)
			var dx := x + 0.5 - W * 0.5
			d2 = minf(d2, dx * dx + dy * dy)
			if dx > 0.0 and dy > 0.0:
				quadrant += 1
	if count == 0 or count == W * H:
		push_error("Invalid alpha mask for %s %s" % [feel, id])
		_errors += 1
	elif count * 4 > W * H or d2 < 8.0 * 8.0:
		# At 640 x 360 reserve the center reticle, including its arms.
		push_error("%s %s covers %.2f%%, %.2f px to reticle" % [feel,id,100.0*count/(W*H),sqrt(d2)])
		_errors += 1
	var pos := _holder._vm.position
	var rot := _holder._vm.rotation_degrees
	var scale := _holder._rig.scale
	var fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(_cam.fov) * 0.5) * scale.z / scale.y))
	_csv.store_line("%s,%s,%.3f,%.2f,%d,%d,%d,%d,%.2f,%.4f,%.4f,%.4f,%.2f,%.2f,%.2f,%.4f,%.4f,%.4f,%.1f,%.2f" % [
		feel, id, 100.0 * count / (W * H), sqrt(d2), left, top, right, bottom, 100.0 * quadrant / maxi(count, 1),
		pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, scale.x, scale.y, scale.z, _cam.fov, fov])


func _tile(img: Image, feel: String, i: int, last: bool) -> void:
	var index := i % (COLS * ROWS)
	if index == 0:
		_sheet = Image.create(COLS * 320, ROWS * 180, false, Image.FORMAT_RGBA8)
		_sheet.fill(Color(0.22, 0.25, 0.29))
	img.resize(320, 180)
	var corner := Vector2i(index % COLS * 320, index / COLS * 180)
	_sheet.blend_rect(img, Rect2i(0, 0, 320, 180), corner)
	_sheet.fill_rect(Rect2i(corner + Vector2i(159, 89), Vector2i(2, 2)), Color.GREEN)
	if last or index == COLS * ROWS - 1:
		if _sheet.save_png(_out.path_join("%s_%d.png" % [feel, i / (COLS * ROWS)])) != OK:
			_errors += 1
