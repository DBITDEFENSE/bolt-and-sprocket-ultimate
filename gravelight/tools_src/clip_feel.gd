extends Node
## Clip harness (Update 02 §1, extended by UPDATE 25 T-350): drives the real Player on the Test Range through the input
## actions a person would press, in scripted segments, so the same script can be recorded before and after a feel change.
## Segments, in this order (ids for --only):
##   sprint_fire  1  sprint at the north wall, press and hold fire while sprint is still held        (Update 02)
##   ads_strafe   2  aim, strafe right then left, tapping fire                                        (Update 02)
##   slide        3  sprint, crouch into a slide, fire from the hip near its end                      (Update 02)
##   mantle       4  walk at a 1.1 m cover block and press jump                                       (Update 02)
##   turn         5  stand still and sweep the view left / right / up / down at several speeds (gun sway and lag)
##   strafe       6  strafe left and right with stops and a quick reversal (gun tilt, stop)
##   sprint       7  sprint from standing, then ease to a walk (bob, sprint pose)
##   stop         8  sprint then release, walk then release (stopping distance against the floor marks)
##   ads          9  aim in and out several times, then while moving
##   mag         10  hold fire until the magazine is empty: from the hip, then aimed
##   reload      11  a tactical reload (half a mag), then an empty reload
##   melee       12  melee swings: standing, then on the move
## A caption shows the segment, the inputs held, speed and the shots fired (GLBus.weapon_fired) so an eaten input reads.
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --write-movie <abs>/x.avi --fixed-fps 60
##         --path . res://gravelight/tools_src/clip_feel.tscn -- --offscreen --tag=BEFORE [--only=turn,stop] [--weapon=thompson]
## Also runs headless (no movie): add `--fixed-fps 60` before `--path` so the render frames are on a fixed grid, and read
## the "[clip] seg ..." line and the "[clip] NUM ..." line per segment ("[clip] DONE" at the end).
## User args: --tag=NAME  --only=a,b,c (segment ids; default every segment)  --weapon=ID (default thompson; every
## segment uses it)  --out=<abs path>.json (the per-segment numbers as JSON)  --offscreen.
## Numbers per segment (physics ticks, so they do not depend on the render rate): path = horizontal metres walked,
## peak_v = top horizontal speed (m/s), stops = [release time s, speed m/s, time to stop s, stop distance m] per
## release, shots, first_shot_t, ads_in = [seconds from the press to ads_t 1] per aim, ads_out likewise to 0,
## reload = [seconds] per reload, mag = shots and seconds of a full magazine, melee = swing seconds, yaw_peak_dps,
## sway_peak_deg (the viewmodel look lag), vm_pos_peak_mm and vm_rot_peak_deg (how far the gun leaves where it started).
## The view sweeps go through the same code a mouse takes (Player._unhandled_input: sensitivity, _apply_look,
## _look_delta, _look_frame), fed from _process at the render rate from the segment clock, so a given --fixed-fps
## renders the same frames every time. The Player never sees the real mouse (its input is off and the mouse is never grabbed).

const SEGMENTS: Array = [
	# id, caption, start position, yaw (deg), max duration
	[&"sprint_fire", "1  SPRINT -> FIRE", Vector3(14.0, 0.05, 28.0), 0.0, 3.4],
	[&"ads_strafe", "2  ADS STRAFE", Vector3(22.0, 0.05, 25.0), 0.0, 3.2],
	[&"slide", "3  SLIDE (+ hip fire)", Vector3(14.0, 0.05, 28.0), 0.0, 3.0],
	[&"mantle", "4  MANTLE / VAULT", Vector3(10.75, 0.05, 21.2), 0.0, 3.0],
	[&"turn", "5  TURN (sway, lag)", Vector3(22.0, 0.05, 22.0), 0.0, 7.2],
	[&"strafe", "6  STRAFE + STOPS", Vector3(22.0, 0.05, 25.0), 0.0, 6.0],
	[&"sprint", "7  SPRINT", Vector3(14.0, 0.05, 28.0), 0.0, 3.8],
	[&"stop", "8  STOP (sprint, walk)", Vector3(14.0, 0.05, 28.0), 0.0, 5.0],
	[&"ads", "9  ADS IN / OUT", Vector3(22.0, 0.05, 24.0), 0.0, 7.6],
	[&"mag", "10  FULL MAGAZINE (hip, ADS)", Vector3(22.0, 0.05, 22.0), 0.0, 40.0],
	[&"reload", "11  RELOAD (half, empty)", Vector3(22.0, 0.05, 22.0), 0.0, 20.0],
	[&"melee", "12  MELEE", Vector3(14.0, 0.05, 28.0), 0.0, 5.0],
]
## View sweeps per segment: [start s, duration s, yaw degrees (+ = turn right), pitch degrees (+ = look up)]. A cosine
## ease on each, like a hand moving a mouse: the same path at any frame rate.
const SWEEPS: Dictionary = {
	&"turn": [
		[0.5, 1.2, 60.0, 0.0], [1.9, 1.2, -60.0, 0.0],        # slow
		[3.3, 0.5, -90.0, 0.0], [3.9, 0.5, 90.0, 0.0],        # medium
		[4.6, 0.15, 120.0, 0.0], [4.9, 0.15, -120.0, 0.0],    # a flick and back
		[5.4, 0.6, 0.0, 30.0], [6.1, 0.6, 0.0, -30.0],        # up, down
	],
	&"ads": [[2.2, 0.35, 12.0, 0.0], [2.6, 0.35, -12.0, 0.0]],   # a small aimed sweep while the sights are up
	&"mag": [],
}
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire",
	&"ads", &"crouch", &"jump", &"reload", &"melee"]
const MARK_STEP: float = 1.0       # floor marks every metre (a heavier one every 5 m)
const MARK_LEN: float = 8.0
const SEG_SEED: int = 4242
const YAW_WINDOW_S: float = 0.1

var _map: Node3D
var _p: Player
var _tag: String = "?"
var _only: PackedStringArray = []
var _weapon: StringName = &"thompson"
var _out_path: String = ""
var _order: Array = []           # indices into SEGMENTS that run
var _oi: int = -1                # position in _order
var _seg: int = -1               # index into SEGMENTS
var _t: float = 0.0              # segment clock, physics ticks
var _tick: int = 0
var _boot: float = 0.0
var _shots: int = 0
var _seg_shots: int = 0
var _first_shot_t: float = -1.0
var _fire_press_t: float = -1.0
var _caption: Label
var _inputs: Label
var _held: Dictionary = {}
var _taps: Dictionary = {}       # key -> ticks left pressed (a tap)
var _st: Dictionary = {}         # per-segment state of the adaptive segments (mag, reload)
var _num: Dictionary = {}        # the current segment's numbers
var _all: Array = []             # [id, numbers] per finished segment
var _prev_pos: Vector3 = Vector3.ZERO
var _prev_moving: bool = false
var _stop: Dictionary = {}       # an open stop watch: {t0, v0, p0}
var _ads_press_t: float = -1.0
var _ads_rel_t: float = -1.0
var _ads_prev_on: bool = false
var _reload_t0: float = -1.0
var _melee_t0: float = -1.0
var _melee_prev: float = 0.0
var _vm_rest_p: Vector3 = Vector3.ZERO
var _vm_rest_r: Vector3 = Vector3.ZERO
var _vt_prev: float = 0.0        # the view clock at the last _process, for the sweeps
var _yaw_prev: float = 0.0
var _yaw_acc: float = 0.0
var _yaw_hist: Array = []
var _marks_made: bool = false
var _gun_given: bool = false


func _ready() -> void:
	print("[clip] feel preset: %s (--feel=<name> after -- picks one)" % GLFeel.current())   # T-357
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a.begins_with("--weapon="):
			_weapon = StringName(a.substr(9))
		elif a.begins_with("--out="):
			_out_path = a.substr(6)
	for i: int in SEGMENTS.size():
		if _only.is_empty() or _only.has(String(SEGMENTS[i][0])):
			_order.append(i)
	for o: String in _only:
		if SEGMENTS.filter(func(s: Array) -> bool: return String(s[0]) == o).is_empty():
			print("[clip] unknown segment '%s' (ids: %s)" % [o, ", ".join(PackedStringArray(SEGMENTS.map(func(s: Array) -> String: return String(s[0]))))])
	GLSettings.values["bots"] = 0
	GLSettings.values["fov"] = 80.0
	GLSettings.values["screen_shake"] = 1.0
	GameState.god_mode = true
	_map = (load("res://gravelight/maps/test_range/test_range.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_caption = Label.new()
	_caption.position = Vector2(40, 30)
	_caption.add_theme_font_size_override("font_size", 44)
	_caption.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_caption.add_theme_constant_override("outline_size", 8)
	cl.add_child(_caption)
	_inputs = Label.new()
	_inputs.position = Vector2(40, 96)
	_inputs.add_theme_font_size_override("font_size", 30)
	_inputs.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_inputs.add_theme_constant_override("outline_size", 6)
	cl.add_child(_inputs)
	GLBus.weapon_fired.connect(func(_pid: int, _w: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void:
		_shots += 1
		_seg_shots += 1
		if _first_shot_t < 0.0:
			_first_shot_t = _t)


func _process(delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never grab the mouse (the Player captures it on _ready)
	if _p == null or _seg < 0:
		return
	seed(SEG_SEED + 17 * (_seg + 1) + 1000003 * Engine.get_process_frames())   # the render-rate dice (muzzle flash, brass) too
	_view_step(delta)


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree():
		return
	if _p == null:
		_p = _map.get_node_or_null("Player1") as Player
		if _p == null:
			return
		_p.set_process_unhandled_input(false)
		_floor_marks()
	_boot += delta
	if _boot < 2.0:
		GameState.phase = GameState.Phase.PLAYING
		if _boot >= 0.8 and not _gun_given:
			_gun_given = true   # the clip's gun is in hand and settled before the first segment samples its rest pose
			if _p.weapons.current() == null or _p.weapons.current().id != _weapon:
				_p.weapons.give_weapon(_weapon)
		return
	GameState.phase = GameState.Phase.PLAYING
	if _seg < 0 or _t >= float(SEGMENTS[_seg][4]) or bool(_st.get("done", false)):
		if _seg >= 0:
			_finish_segment()
		_oi += 1
		if _oi >= _order.size():
			_release_all()
			print("[clip] DONE total_shots=%d" % _shots)
			_write_json()
			get_tree().quit()
			return
		_seg = int(_order[_oi])
		_begin(_seg)
	_t += delta
	_tick += 1
	seed(SEG_SEED + 31 * (_seg + 1) + 7919 * _tick)   # every tick draws the same recoil jitter and spread, however the last one went
	_drive(StringName(SEGMENTS[_seg][0]), _t)
	_measure(delta)
	_caption.text = "%s   %s   %s" % [_tag, SEGMENTS[_seg][1], _weapon]
	var held: PackedStringArray = []
	for a: StringName in [&"sprint", &"move_forward", &"move_left", &"move_right", &"ads", &"fire", &"crouch", &"jump", &"reload", &"melee"]:
		if Input.is_action_pressed(a):
			held.append(String(a).replace("move_", "").to_upper())
	_inputs.text = "held: %s\nshots: %d   speed: %.1f m/s" % [" ".join(held), _seg_shots, _p.horizontal_speed()]
	_inputs.add_theme_color_override("font_color", Color(1, 0.45, 0.4) if Input.is_action_pressed(&"fire") and _seg_shots == 0 else Color(0.95, 0.95, 0.95))


func _begin(i: int) -> void:
	_release_all()
	var s: Array = SEGMENTS[i]
	seed(SEG_SEED + i)   # the same spread and recoil jitter in every run
	_t = 0.0
	_tick = 0
	_seg_shots = 0
	_first_shot_t = -1.0
	_fire_press_t = -1.0
	_st = {}
	_stop = {}
	_ads_press_t = -1.0
	_ads_rel_t = -1.0
	_ads_prev_on = false
	_reload_t0 = -1.0
	_melee_t0 = -1.0
	_melee_prev = 0.0
	_vt_prev = 0.0
	_p.global_position = s[2]
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(float(s[3]))
	_p.set("_pitch", deg_to_rad(-2.0))
	_p.crouching = false
	_p.sprinting = false
	if _p.sliding:
		_p.call("_end_slide", false)
	var h: WeaponHolder = _p.weapons
	if h.current() == null or h.current().id != _weapon:
		h.give_weapon(_weapon)
	h.current().refill()
	h.set("_swap_t", 0.0)
	h.set("_reloading", false)
	h.set("_reload_queued", false)
	h.ads_t = 0.0
	_prev_pos = _p.global_position
	_yaw_prev = _p.rotation.y
	_yaw_acc = 0.0
	_yaw_hist = []
	_prev_moving = false
	var vm: Variant = h.get("_vm")
	if vm is Node3D:
		_vm_rest_p = (vm as Node3D).position
		_vm_rest_r = (vm as Node3D).rotation
	_num = {"path": 0.0, "peak_v": 0.0, "stops": [], "ads_in": [], "ads_out": [], "reload": [], "melee": [],
		"yaw_peak_dps": 0.0, "sway_peak_deg": 0.0, "vm_pos_peak_mm": 0.0, "vm_rot_peak_deg": 0.0}
	if StringName(s[0]) == &"reload":
		_st["phase"] = 0
		h.current().mag = maxi(1, h.current().mag_size() / 2)


func _finish_segment() -> void:
	if not _stop.is_empty():
		_close_stop(false)
	_num["shots"] = _seg_shots
	_num["first_shot_t"] = snappedf(_first_shot_t, 0.001)
	_num["fire_press_t"] = snappedf(_fire_press_t, 0.001)
	_num["end"] = _p.global_position
	var id: StringName = StringName(SEGMENTS[_seg][0])
	_num["seconds"] = snappedf(_t, 0.001)
	_num["path"] = snappedf(float(_num["path"]), 0.01)
	_num["peak_v"] = snappedf(float(_num["peak_v"]), 0.01)
	_num["yaw_peak_dps"] = snappedf(float(_num["yaw_peak_dps"]), 1.0)
	_num["sway_peak_deg"] = snappedf(float(_num["sway_peak_deg"]), 0.01)
	_num["vm_pos_peak_mm"] = snappedf(float(_num["vm_pos_peak_mm"]), 0.1)
	_num["vm_rot_peak_deg"] = snappedf(float(_num["vm_rot_peak_deg"]), 0.01)
	for k: String in _st.keys():
		if k.begins_with("n_"):
			_num[k.substr(2)] = _st[k]
	print("[clip] seg %d %s shots=%d first_shot_t=%.2f end=%s" % [_seg + 1, SEGMENTS[_seg][1], _seg_shots, _first_shot_t, _p.global_position])
	print("[clip] NUM %s %s weapon=%s %s" % [id, _tag, _weapon, JSON.stringify(_num)])
	_all.append([String(id), _num.duplicate(true)])


func _write_json() -> void:
	if _out_path == "":
		return
	var f: FileAccess = FileAccess.open(_out_path, FileAccess.WRITE)
	if f == null:
		print("[clip] cannot write %s" % _out_path)
		return
	var d: Dictionary = {"tag": _tag, "weapon": String(_weapon), "segments": {}}
	for r: Array in _all:
		(d["segments"] as Dictionary)[r[0]] = r[1]
	f.store_string(JSON.stringify(d, "  ", true, true))
	f.close()


# ---------------------------------------------------------------- numbers

func _measure(delta: float) -> void:
	var h: WeaponHolder = _p.weapons
	var pos: Vector3 = _p.global_position
	var step: Vector3 = pos - _prev_pos
	step.y = 0.0
	_num["path"] = float(_num["path"]) + step.length()
	_prev_pos = pos
	var v: float = _p.horizontal_speed()
	_num["peak_v"] = maxf(float(_num["peak_v"]), v)
	# stopping: a watch opens when every movement key is up while still moving, closes under 5 cm/s
	var keys_down: bool = false
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		if Input.is_action_pressed(a):
			keys_down = true
	if keys_down:
		if not _stop.is_empty():
			_close_stop(false)
		_prev_moving = v > 0.5
	elif _stop.is_empty() and _prev_moving and v > 0.5:
		_stop = {"t0": _t, "v0": v, "p0": pos}
	elif not _stop.is_empty() and v < 0.05:
		_close_stop(true)
	# view look lag and how far the gun leaves its start pose
	var yaw: float = _p.rotation.y
	_yaw_acc += angle_difference(_yaw_prev, yaw)
	_yaw_prev = yaw
	_yaw_hist.append(_yaw_acc)
	var win: int = maxi(1, roundi(YAW_WINDOW_S / delta))   # the turn rate over 0.1 s: the mouse moves once a render frame, not a tick
	var nh: int = _yaw_hist.size()
	if nh > win:
		_num["yaw_peak_dps"] = maxf(float(_num["yaw_peak_dps"]), rad_to_deg(absf(float(_yaw_hist[nh - 1]) - float(_yaw_hist[nh - 1 - win])) / (float(win) * delta)))
	var sw: Variant = h.get("_sway")
	if sw is Vector2:
		_num["sway_peak_deg"] = maxf(float(_num["sway_peak_deg"]), rad_to_deg((sw as Vector2).length()))
	var vm: Variant = h.get("_vm")
	if vm is Node3D:
		var dp: float = ((vm as Node3D).position - _vm_rest_p).length() * 1000.0
		var dr: float = ((vm as Node3D).rotation - _vm_rest_r).length()
		_num["vm_pos_peak_mm"] = maxf(float(_num["vm_pos_peak_mm"]), dp)
		_num["vm_rot_peak_deg"] = maxf(float(_num["vm_rot_peak_deg"]), rad_to_deg(dr))
	# ADS in / out times from the key press
	var want: bool = Input.is_action_pressed(&"ads")
	if want and not _ads_prev_on:
		_ads_press_t = _t
		_ads_rel_t = -1.0
	elif not want and _ads_prev_on:
		_ads_rel_t = _t
		_ads_press_t = -1.0
	_ads_prev_on = want
	if _ads_press_t >= 0.0 and h.ads_t >= 0.999:
		(_num["ads_in"] as Array).append(snappedf(_t - _ads_press_t, 0.001))
		_ads_press_t = -1.0
	if _ads_rel_t >= 0.0 and h.ads_t <= 0.001:
		(_num["ads_out"] as Array).append(snappedf(_t - _ads_rel_t, 0.001))
		_ads_rel_t = -1.0
	# a reload, from the moment the gun starts it to the moment it is done
	var rl: bool = bool(h.get("_reloading"))
	if rl and _reload_t0 < 0.0:
		_reload_t0 = _t
	elif not rl and _reload_t0 >= 0.0:
		(_num["reload"] as Array).append(snappedf(_t - _reload_t0, 0.001))
		_reload_t0 = -1.0
	# a melee swing
	var mt: float = float(h.get("_melee_t"))
	if mt > 0.0 and _melee_prev <= 0.0:
		_melee_t0 = _t
	elif mt <= 0.0 and _melee_prev > 0.0 and _melee_t0 >= 0.0:
		(_num["melee"] as Array).append(snappedf(_t - _melee_t0, 0.001))
		_melee_t0 = -1.0
	_melee_prev = mt
	if Input.is_action_just_pressed(&"fire") and _fire_press_t < 0.0:
		_fire_press_t = _t


func _close_stop(done: bool) -> void:
	var p1: Vector3 = _p.global_position
	var p0: Vector3 = _stop["p0"]
	var d: float = Vector2(p1.x - p0.x, p1.z - p0.z).length()
	(_num["stops"] as Array).append([snappedf(float(_stop["t0"]), 0.001), snappedf(float(_stop["v0"]), 0.01),
		snappedf(_t - float(_stop["t0"]), 0.001) if done else -1.0, snappedf(d, 0.01)])
	_stop = {}


# ---------------------------------------------------------------- the view (a mouse)

## The view clock: the segment's physics clock plus how far the render frame is into the next tick.
func _view_clock() -> float:
	return _t + Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)


func _view_step(_delta: float) -> void:
	var id: StringName = StringName(SEGMENTS[_seg][0])
	if not SWEEPS.has(id) or _boot < 2.0:
		return
	var vt: float = _view_clock()
	if vt < _vt_prev:
		return
	var a: Vector2 = _sweep_at(id, _vt_prev)
	var b: Vector2 = _sweep_at(id, vt)
	_vt_prev = vt
	var d: Vector2 = b - a
	if d.length_squared() > 0.0:
		_mouse_rel(d)


## Where the hand has moved the mouse by this time, in pixels of relative motion summed up (x right, y down).
func _sweep_at(id: StringName, t: float) -> Vector2:
	var px_per_rad: float = 1.0 / (0.0022 * GLSettings.get_f("sensitivity"))
	var yaw: float = 0.0
	var pitch: float = 0.0
	for s: Array in SWEEPS[id]:
		var k: float = clampf((t - float(s[0])) / float(s[1]), 0.0, 1.0)
		var e: float = 0.5 - 0.5 * cos(PI * k)
		yaw += float(s[2]) * e
		pitch += float(s[3]) * e
	return Vector2(deg_to_rad(yaw), -deg_to_rad(pitch)) * px_per_rad


## One mouse movement through the same steps as Player._unhandled_input (which needs a captured mouse, and this tool
## never captures it): the look sensitivity, the ADS scale, _apply_look, and the look accumulators the sway reads.
func _mouse_rel(rel: Vector2) -> void:
	var sens: float = 0.0022 * GLSettings.get_f("sensitivity")
	if _p.weapons.ads_t > 0.5:
		sens *= GLSettings.get_f("ads_sensitivity")
	_p.call("_apply_look", rel * sens)
	_p.set("_look_delta", (_p.get("_look_delta") as Vector2) + rel)
	if _p.smooth_view:
		_p.set("_look_frame", (_p.get("_look_frame") as Vector2) + rel)


# ---------------------------------------------------------------- the scripts

func _drive(id: StringName, t: float) -> void:
	match id:
		&"sprint_fire":
			_hold(&"move_forward", t > 0.3)
			_hold(&"sprint", t > 0.3 and t < 2.6)
			_hold(&"fire", t > 1.3 and t < 2.4)
		&"ads_strafe":
			_hold(&"ads", t > 0.2 and t < 2.9)
			_hold(&"move_right", t > 0.5 and t < 1.6)
			_hold(&"move_left", t > 1.6 and t < 2.8)
			_hold(&"fire", t > 0.7 and fmod(t, 0.36) < 0.12 and t < 2.8)
		&"slide":
			_hold(&"move_forward", t > 0.2 and t < 2.4)
			_hold(&"sprint", t > 0.2 and t < 1.0)
			_tap(&"crouch", t > 0.9)
			_hold(&"fire", t > 1.45 and t < 2.4)
		&"mantle":
			_hold(&"move_forward", t > 0.3 and t < 2.4)
			_tap(&"jump", t > 0.62)
		&"turn":
			pass   # the view sweeps (SWEEPS) are the whole script
		&"strafe":
			_hold(&"move_left", (t > 0.4 and t < 1.4) or (t > 3.8 and t < 4.2))
			_hold(&"move_right", (t > 2.1 and t < 3.1) or (t > 4.2 and t < 4.7))
		&"sprint":
			_hold(&"move_forward", t > 0.3)
			_hold(&"sprint", t > 0.3 and t < 2.7)
		&"stop":
			_hold(&"move_forward", (t > 0.3 and t < 1.8) or (t > 3.0 and t < 3.9))
			_hold(&"sprint", t > 0.3 and t < 1.8)
		&"ads":
			_hold(&"ads", (t > 0.3 and t < 1.3) or (t > 2.0 and t < 3.0) or (t > 3.5 and t < 3.9) or (t > 4.4 and t < 6.8))
			_hold(&"move_forward", t > 4.9 and t < 5.8)
			_hold(&"move_right", t > 5.8 and t < 6.4)
		&"mag":
			_drive_mag()
		&"reload":
			_drive_reload(t)
		&"melee":
			_tap(&"melee", t > 0.6)
			_tap2(&"melee", t > 1.9, "b")
			_hold(&"move_forward", t > 2.8 and t < 3.9)
			_hold(&"sprint", t > 2.8 and t < 3.9)
			_tap2(&"melee", t > 3.3, "c")
	_tick_taps()


## Hold the trigger for an automatic gun, click it every sixth tick for anything else (the early click is buffered).
func _fire_on(on: bool) -> void:
	var w: WeaponInstance = _p.weapons.current()
	if w != null and w.fire_mode == "auto":
		_hold(&"fire", on)
	else:
		_hold(&"fire", on and (_tick % 6) < 2)


## A full magazine: hip until empty, a pause, a refill, then aimed until empty.
func _drive_mag() -> void:
	var h: WeaponHolder = _p.weapons
	var w: WeaponInstance = h.current()
	var phase: int = int(_st.get("phase", 0))
	var t: float = _t
	match phase:
		0:   # settle, then fire from the hip until the mag is empty
			if t > 0.4:
				_st["n_mag_size"] = w.mag_size()
				_st["phase0_t"] = t
				_st["shots0"] = _seg_shots
				_st["phase"] = 1
		1:
			_fire_on(true)
			if w.mag <= 0:
				_fire_on(false)
				_hold(&"fire", false)
				_st["n_hip_s"] = snappedf(t - float(_st["phase0_t"]), 0.001)
				_st["n_hip_shots"] = _seg_shots - int(_st["shots0"])
				_st["phase"] = 2
				_st["phase_t"] = t
		2:   # let any automatic reload run out, then refill
			if t - float(_st["phase_t"]) > 0.6 and not bool(h.get("_reloading")):
				w.refill()
				h.set("_fire_cd", 0.0)
				_st["phase"] = 3
				_st["phase_t"] = t
		3:
			_hold(&"ads", true)
			if t - float(_st["phase_t"]) > 0.6:
				_st["phase0_t"] = t
				_st["shots0"] = _seg_shots
				_st["phase"] = 4
		4:
			_hold(&"ads", true)
			_fire_on(true)
			if w.mag <= 0:
				_fire_on(false)
				_hold(&"fire", false)
				_st["n_ads_s"] = snappedf(t - float(_st["phase0_t"]), 0.001)
				_st["n_ads_shots"] = _seg_shots - int(_st["shots0"])
				_st["phase"] = 5
				_st["phase_t"] = t
		5:
			_hold(&"ads", false)
			if t - float(_st["phase_t"]) > 0.7:
				_st["done"] = true


## A tactical reload (half a magazine), then an empty one.
func _drive_reload(t: float) -> void:
	var h: WeaponHolder = _p.weapons
	var w: WeaponInstance = h.current()
	var phase: int = int(_st.get("phase", 0))
	match phase:
		0:
			if t > 0.6:
				_tap(&"reload", true)
				_st["phase"] = 1
				_st["phase_t"] = t
				_st["n_mag_before_1"] = w.mag
		1:
			if t - float(_st["phase_t"]) > 0.3 and not bool(h.get("_reloading")):
				_st["n_mag_after_1"] = w.mag
				_st["phase"] = 2
				_st["phase_t"] = t
		2:
			if t - float(_st["phase_t"]) > 0.7:
				w.mag = 0
				_st["phase"] = 3
				_st["phase_t"] = t
		3:
			if t - float(_st["phase_t"]) > 0.4:
				_tap2(&"reload", true, "e")
				_st["phase"] = 4
				_st["phase_t"] = t
		4:
			if t - float(_st["phase_t"]) > 0.3 and not bool(h.get("_reloading")):
				_st["n_mag_after_2"] = w.mag
				_st["phase"] = 5
				_st["phase_t"] = t
		5:
			if t - float(_st["phase_t"]) > 0.8:
				_st["done"] = true


func _hold(a: StringName, on: bool) -> void:
	if on and not bool(_held.get(a, false)):
		Input.action_press(a)
		_held[a] = true
	elif not on and bool(_held.get(a, false)):
		Input.action_release(a)
		_held[a] = false


## One press per segment once `when` turns true (held for 2 physics frames, then released).
func _tap(a: StringName, when: bool) -> void:
	_tap2(a, when, "")


## The same with a name for a second (third...) press of the same action in one segment.
func _tap2(a: StringName, when: bool, n: String) -> void:
	var key: String = "%d_%s_%s" % [_seg, n, a]
	if when and not _taps.has(key):
		_taps[key] = [2, a]
		Input.action_press(a)


func _tick_taps() -> void:
	for k: Variant in _taps.keys():
		var e: Array = _taps[k]
		if int(e[0]) > 0:
			e[0] = int(e[0]) - 1
			if int(e[0]) == 0:
				Input.action_release(e[1])


func _release_all() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	_held.clear()
	_taps.clear()


## Floor marks for reading distances in the clip: a line across every metre of the lanes the segments use (a heavier
## one every 5 m). Added here, to the tool's own scene tree; the map is not touched.
func _floor_marks() -> void:
	if _marks_made or _map == null:
		return
	_marks_made = true
	var root: Node3D = Node3D.new()
	root.name = "ClipFloorMarks"
	_map.add_child(root)
	var thin: StandardMaterial3D = StandardMaterial3D.new()
	thin.albedo_color = Color(0.92, 0.92, 0.88)
	thin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var thick: StandardMaterial3D = StandardMaterial3D.new()
	thick.albedo_color = Color(1.0, 0.55, 0.12)
	thick.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# lines across the z lanes (x = 14, 22) every metre of z, 4 m wide: z 10 .. 30
	for lane_x: float in [14.0, 22.0]:
		for zi: int in range(10, 31):
			var heavy: bool = zi % 5 == 0
			_mark(root, Vector3(lane_x, 0.012, float(zi)), Vector3(4.0 if heavy else 2.0, 0.006, 0.08 if heavy else 0.04), thick if heavy else thin)
	# lines across the x lane of the strafe (z = 25): every metre of x from 16 to 28
	for xi: int in range(16, 29):
		var heavy2: bool = xi % 5 == 0
		_mark(root, Vector3(float(xi), 0.012, 25.0), Vector3(0.08 if heavy2 else 0.04, 0.006, 3.0 if heavy2 else 1.6), thick if heavy2 else thin)


func _mark(parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
