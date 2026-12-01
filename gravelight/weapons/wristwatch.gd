extends Node3D
## UPDATE 25 (T-353): the wristwatch on the first-person left wrist. Our own procedural mesh (no asset, no brand):
## a 1940s field watch, a steel case on a dark leather strap, a black dial with white hour bars, cream hands, and
## a small window at six o'clock that shows the current round. All sizes and colours are gunfeel.json `watch`.
##
## Frame: the node sits on the forearm's axis (WeaponHolder rolls it about the forearm so the case is on the back of
## the wrist, _tick_watch); +Y runs up the forearm (the forearm mesh's frame), +Z is out of the case (the dial's
## face). The strap wraps round Y; on the dial three o'clock points at the hand (-Y), twelve along +X.
## No class_name: the holder preloads it (a checkout that pulls this file needs no class-cache pass).

const HOURS_ON_DIAL: float = 12.0

var _hour_hand: Node3D
var _minute_hand: Node3D
var _round_label: Label3D
var _shown_round: int = -1
var _cfg: Dictionary = {}


## Builds the watch from gunfeel.json `watch`. Call once; the holder puts it under the left forearm.
func build(cfg: Dictionary) -> void:
	_cfg = cfg
	name = "Wristwatch"
	var strap_r: float = float(cfg.get("strap_r", 0.026))
	var strap_w: float = float(cfg.get("strap_w", 0.016))
	var case_r: float = float(cfg.get("case_r", 0.0165))
	var case_h: float = float(cfg.get("case_h", 0.008))
	var strap: MeshInstance3D = _cyl(strap_r, strap_r, strap_w, _mat(cfg, "strap_color", 0.85, 0.0))
	strap.name = "Strap"
	add_child(strap)
	# the case: a short cylinder whose axis is +Z, standing on the strap
	var face: Node3D = Node3D.new()
	face.name = "Face"
	face.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0, 0, strap_r + case_h * 0.5 - 0.001))
	add_child(face)
	var case_mi: MeshInstance3D = _cyl(case_r, case_r, case_h, _mat(cfg, "case_color", 0.35, 0.9))
	case_mi.rotation = Vector3(PI * 0.5, 0, 0)   # cylinder axis Y -> the face normal Z
	face.add_child(case_mi)
	var dial_r: float = case_r * float(cfg.get("dial_share", 0.86))
	var dial: MeshInstance3D = _cyl(dial_r, dial_r, 0.0008, _mat(cfg, "dial_color", 0.7, 0.0))
	dial.rotation = Vector3(PI * 0.5, 0, 0)
	dial.position = Vector3(0, 0, case_h * 0.5 + 0.0002)
	face.add_child(dial)
	var top: float = case_h * 0.5 + 0.0008
	var mark_mat: StandardMaterial3D = _mat(cfg, "mark_color", 0.5, 0.0)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var big: bool = i % 3 == 0
		var m: MeshInstance3D = _box(Vector3(0.0011 if big else 0.0007, dial_r * (0.24 if big else 0.16), 0.0005), mark_mat)
		var rr: float = dial_r * (0.8 if big else 0.84)
		m.position = Vector3(sin(a) * rr, cos(a) * rr, top)
		m.rotation = Vector3(0, 0, -a)
		face.add_child(m)
	# the round window at six o'clock: a cream disc with the round in black
	var win_r: float = dial_r * float(cfg.get("window_share", 0.3))
	var win_y: float = -dial_r * float(cfg.get("window_at", 0.45))
	var win: MeshInstance3D = _cyl(win_r, win_r, 0.0004, _mat(cfg, "window_color", 0.6, 0.0))
	win.rotation = Vector3(PI * 0.5, 0, 0)
	win.position = Vector3(0, win_y, top)
	face.add_child(win)
	_round_label = Label3D.new()
	_round_label.name = "Round"
	_round_label.text = "1"
	_round_label.pixel_size = float(cfg.get("label_pixel", 0.00012))
	_round_label.font_size = int(cfg.get("label_font", 64))
	_round_label.outline_size = 0
	_round_label.modulate = _color(cfg, "label_color")
	_round_label.shaded = false
	_round_label.double_sided = false
	_round_label.position = Vector3(0, win_y, top + 0.0004)
	face.add_child(_round_label)
	var hand_mat: StandardMaterial3D = _mat(cfg, "hand_color", 0.5, 0.0)
	_hour_hand = _hand(dial_r * 0.5, 0.0016, hand_mat, top + 0.0006)
	_minute_hand = _hand(dial_r * 0.78, 0.0011, hand_mat, top + 0.001)
	face.add_child(_hour_hand)
	face.add_child(_minute_hand)
	var cap: MeshInstance3D = _cyl(0.0012, 0.0012, 0.0008, _mat(cfg, "case_color", 0.35, 0.9))
	cap.rotation = Vector3(PI * 0.5, 0, 0)
	cap.position = Vector3(0, 0, top + 0.0012)
	face.add_child(cap)
	var crown: MeshInstance3D = _cyl(0.0022, 0.0022, 0.003, _mat(cfg, "case_color", 0.35, 0.9))
	crown.rotation = Vector3(0, 0, PI * 0.5)   # along the dial's x: three o'clock
	crown.position = Vector3(case_r + 0.0012, 0, 0)
	face.add_child(crown)
	for c: Node in find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The hands: `hours` on a 12-hour dial (fractional), the minute hand from the fraction of the hour.
func set_time(hours: float) -> void:
	if _hour_hand == null:
		return
	var h: float = fposmod(hours, HOURS_ON_DIAL)
	_hour_hand.rotation = Vector3(0, 0, -TAU * h / HOURS_ON_DIAL)
	_minute_hand.rotation = Vector3(0, 0, -TAU * fposmod(hours, 1.0))


func set_round(n: int) -> void:
	if _round_label == null or n == _shown_round:
		return
	_shown_round = n
	_round_label.text = str(maxi(0, n))


func shown_round() -> int:
	return _shown_round


## The minute hand's angle on the dial (radians, clockwise from twelve): tests read it.
func minute_angle() -> float:
	return -_minute_hand.rotation.z if _minute_hand != null else 0.0


func _hand(length: float, width: float, mat: Material, z: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	var m: MeshInstance3D = _box(Vector3(width, length, 0.0004), mat)
	m.position = Vector3(0, length * 0.5 - length * 0.12, z)
	pivot.add_child(m)
	return pivot


static func _cyl(r_top: float, r_bot: float, h: float, mat: Material) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	return mi


static func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	return mi


static func _color(cfg: Dictionary, key: String) -> Color:
	var a: Variant = cfg.get(key, [1, 1, 1])
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color.WHITE


static func _mat(cfg: Dictionary, key: String, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = _color(cfg, key)
	m.roughness = rough
	m.metallic = metal
	return m
