extends Node
## UPDATE 25 (T-353) gun-feel clips: drives the real Player on the Test Range through scripted segments for the
## section 4 proof: turn sway, strafe tilt, the bob walking then sprinting, sprint to ADS, a full magazine with the
## Thompson, Garand (the ping), Kar98k and MG42, the M1911 (one-handed in Heavy), each off-hand reach (stand-ins
## that name their kind, held with the real Use), the watch raised, the gun at a wall. A caption names the preset and
## the segment. Off-screen and silent:
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --write-movie <abs>/x.avi --fixed-fps 60
##         --path . res://gravelight/tools_src/gun_clips.tscn -- --offscreen --feel=heavy [--set=feel|all|reach] [--tag=AFTER]
## --set=feel: only the sway, tilt and magazine segments (the 30 / 60 / 144 fps set). Headless it prints one
## "[clips] seg ..." line per segment and "[clips] DONE".


class StandIn extends Interactable:
	func get_prompt(_player: Player) -> String:
		return "Use"


const FEEL_SET: Array[String] = ["TURN SWAY", "STRAFE TILT", "MAG THOMPSON", "MAG GARAND", "MAG KAR98K", "MAG MG42"]
const SEGMENTS: Array = [
	# name, weapon, seconds, still times (s into the segment: --stills=<dir> saves a PNG at each)
	["TURN SWAY", &"thompson", 3.0, [0.75, 2.05]],
	["STRAFE TILT", &"thompson", 3.2, [1.2, 2.6]],
	["BOB WALK > SPRINT", &"thompson", 4.0, [1.5, 3.3]],
	["SPRINT > ADS", &"m1_garand", 3.0, [1.2, 2.4]],
	["MAG THOMPSON", &"thompson", 3.2, [1.5]],
	["MAG GARAND", &"m1_garand", 3.0, [0.45, 2.65]],
	["MAG KAR98K", &"kar98k", 4.2, [0.45, 0.9]],
	["MAG MG42", &"mg42", 2.8, [1.5]],
	["M1911", &"m1911", 3.0, [0.9, 2.4]],
	["REACH buy", &"kar98k", 1.6, [0.6, 1.0]],
	["REACH door", &"kar98k", 1.6, [0.6, 1.0]],
	["REACH perk", &"kar98k", 1.6, [0.6, 1.05]],
	["REACH lever", &"kar98k", 1.6, [0.6, 1.0]],
	["REACH crucible", &"kar98k", 1.6, [0.6, 1.0]],
	["REACH revive", &"kar98k", 3.6, [1.5, 3.0]],
	["REACH part", &"kar98k", 1.6, [0.6, 1.05]],
	["WATCH", &"thompson", 2.6, [1.0, 1.8]],
	["AT A WALL", &"thompson", 3.0, [1.1, 2.4]],
	["HIP m1911", &"m1911", 1.0, [0.8]],
	["HIP thompson", &"thompson", 1.0, [0.8]],
	["HIP m1_garand", &"m1_garand", 1.0, [0.8]],
	["HIP kar98k", &"kar98k", 1.0, [0.8]],
	["HIP stg44", &"stg44", 1.0, [0.8]],
	["HIP trench_gun", &"trench_gun", 1.0, [0.8]],
	["HIP mg42", &"mg42", 1.0, [0.8]],
	["HIP springfield", &"springfield", 1.0, [0.8]],
	["HIP panzerschreck", &"panzerschreck", 1.0, [0.8]],
	["HIP flamethrower", &"flamethrower", 1.0, [0.8]],
	["HIP ashlight", &"ashlight", 1.0, [0.8]],
]
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire",
	&"ads", &"crouch", &"jump", &"interact", &"check_watch", &"look_left", &"look_right"]
const START: Vector3 = Vector3(22.0, 0.05, 28.0)

var _map: Node3D
var _p: Player
var _tag: String = "AFTER"
var _set: String = "all"
var _segs: Array = []
var _seg: int = -1
var _t: float = 0.0
var _boot: float = 0.0
var _shots: int = 0
var _caption: Label
var _held: Dictionary = {}
var _prop: Node3D = null
var _stills: String = ""
var _map_path: String = "res://gravelight/maps/test_range/test_range.tscn"
var _start: Vector3 = START
var _taken: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.substr(6)
		elif a.begins_with("--set="):
			_set = a.substr(6)
		elif a == "--gym":   # T-357's grey checker Gun Feel Gym (the open room)
			_map_path = "res://gravelight/maps/test_gym/test_gym.tscn"
			_start = Vector3(14.5, 0.05, 30.0)
		elif a.begins_with("--stills="):
			_stills = a.substr(9)
			DirAccess.make_dir_recursive_absolute(_stills)
	for s: Array in SEGMENTS:
		var nm: String = str(s[0])
		if _set == nm or (_set == "hip" and nm.begins_with("HIP")) or _set == "all" or (_set == "feel" and FEEL_SET.has(nm)) or (_set == "reach" and (nm.begins_with("REACH") or nm == "WATCH" or nm == "M1911" or nm == "AT A WALL")):
			_segs.append(s)
	GLSettings.values["bots"] = 0
	GLSettings.values["fov"] = 80.0
	GameState.god_mode = true
	_map = (load(_map_path) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_caption = Label.new()
	_caption.position = Vector2(30, 24)
	_caption.add_theme_font_size_override("font_size", 34)
	_caption.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_caption.add_theme_constant_override("outline_size", 8)
	cl.add_child(_caption)
	GLBus.weapon_fired.connect(func(_pid: int, _w: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void: _shots += 1)


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree():
		return
	if _p == null:
		_p = _map.get_node_or_null("Player1") as Player
		if _p == null:
			return
		_p.set_process_unhandled_input(false)
	_boot += delta
	GameState.phase = GameState.Phase.PLAYING
	if _boot < 2.0:
		return
	if _seg < 0 or _t >= float(_segs[_seg][2]):
		if _seg >= 0:
			print("[clips] seg %s shots=%d offhand=%s" % [_segs[_seg][0], _shots, String(_p.weapons.offhand_source)])
		_seg += 1
		if _seg >= _segs.size():
			_release_all()
			print("[clips] DONE")
			get_tree().quit()
			return
		_begin(_seg)
	_t += delta
	_drive(str(_segs[_seg][0]), _t)
	if _stills != "" and DisplayServer.get_name() != "headless":
		for st: Variant in (_segs[_seg][3] as Array):
			var key: String = "%d_%.2f" % [_seg, float(st)]
			if _t >= float(st) and not _taken.has(key):
				_taken[key] = true
				var img: Image = get_viewport().get_texture().get_image()
				img.save_png(_stills.path_join("%s_%02d_%s_%.1f.png" % [GLFeel.current(), _seg, str(_segs[_seg][0]).replace(" ", "_").replace(">", "to"), float(st)]))
	_caption.text = "%s  %s   %s   %d fps" % [_tag, GLFeel.preset_label(GLFeel.current()), _segs[_seg][0], Engine.physics_ticks_per_second if Engine.get_frames_per_second() <= 0 else int(round(Engine.get_frames_per_second()))]


func _begin(i: int) -> void:
	_release_all()
	if _prop != null and is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null
	var s: Array = _segs[i]
	_t = 0.0
	_shots = 0
	_p.global_position = _start
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	_p.set("_pitch", deg_to_rad(-2.0))
	_p.crouching = false
	_p.sprinting = false
	var h: WeaponHolder = _p.weapons
	if h.current() == null or h.current().id != s[1]:
		h.give_weapon(s[1])
	h.current().refill()
	h.set("_swap_t", 0.0)
	var nm: String = str(s[0])
	var cam: Camera3D = _p.camera
	if nm.begins_with("REACH"):
		var thing: StandIn = StandIn.new()
		thing.set_meta(&"offhand_kind", nm.substr(6))
		thing.interact_size = Vector3(0.6, 0.6, 0.6)
		_map.add_child(thing)
		thing.global_position = cam.global_position - cam.global_basis.z * 1.0 + cam.global_basis.x * -0.1 + Vector3.DOWN * 0.15
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.3, 0.3, 0.05)
		mi.mesh = bm
		thing.add_child(mi)
		_prop = thing
	elif nm == "AT A WALL":
		var b: StaticBody3D = StaticBody3D.new()
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(3.0, 3.0, 0.2)
		cs.shape = bs
		b.add_child(cs)
		var mi2: MeshInstance3D = MeshInstance3D.new()
		var bm2: BoxMesh = BoxMesh.new()
		bm2.size = bs.size
		mi2.mesh = bm2
		b.add_child(mi2)
		_map.add_child(b)
		b.global_position = _start + Vector3(0, 1.5, -1.3)
		_prop = b


func _drive(nm: String, t: float) -> void:
	match nm:
		"TURN SWAY":
			_hold(&"look_right", t > 0.3 and t < 0.8)
			_hold(&"look_left", t > 1.6 and t < 2.1)
		"STRAFE TILT":
			_hold(&"move_right", t > 0.3 and t < 1.4)
			_hold(&"move_left", t > 1.7 and t < 2.8)
		"BOB WALK > SPRINT":
			_hold(&"move_forward", t > 0.2 and t < 3.8)
			_hold(&"sprint", t > 2.0 and t < 3.8)
		"SPRINT > ADS":
			_hold(&"move_forward", t > 0.2 and t < 2.6)
			_hold(&"sprint", t > 0.2 and t < 1.5)
			_hold(&"ads", t > 1.5 and t < 2.7)
		"MAG THOMPSON", "MAG MG42":
			_hold(&"fire", t > 0.3 and t < float(_segs[_seg][2]) - 0.4)
		"MAG GARAND":
			_hold(&"fire", t > 0.3 and fmod(t - 0.3, 0.3) < 0.06 and t < 2.7)
		"MAG KAR98K":
			_hold(&"fire", t > 0.3 and fmod(t - 0.3, 1.3) < 0.06 and t < 4.0)
		"M1911":
			_hold(&"ads", t > 1.6 and t < 2.9)
			_hold(&"fire", t > 0.3 and fmod(t - 0.3, 0.28) < 0.05 and t < 2.8)
		"WATCH":
			_hold(&"check_watch", t > 0.3 and t < 2.1)
		"AT A WALL":
			_hold(&"move_forward", t > 0.2 and t < 1.2)
			_hold(&"ads", t > 1.8 and t < 2.7)
		_:
			if nm.begins_with("REACH"):
				_hold(&"interact", t > 0.2 and t < (2.8 if nm.ends_with("revive") else 0.9))


func _hold(a: StringName, on: bool) -> void:
	if not InputMap.has_action(a):
		return
	if on and not bool(_held.get(a, false)):
		Input.action_press(a)
		_held[a] = true
	elif not on and bool(_held.get(a, false)):
		Input.action_release(a)
		_held[a] = false


func _release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_held.clear()
