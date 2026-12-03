class_name FallHud
extends CanvasLayer
## UPDATE 27b (T-376): what the falling pilot sees on the screen besides the world (the pilot's machine only; made by
## FallDemons). Kept to almost nothing: the fall is told by the ears. In the game's HUD look (JetHud's colours).
##   cloud      inside the cloud deck the view greys out (FlightView's cloud density at the pilot): sight drops to a
##              few metres, which is where they come from
##   cue        the setting fall_cues (on by default on Easy only): a faint darkening at the edge on the side a dive
##              comes from (no arrow, no text: no BEHIND YOU here)
##   latch      the latch: the screen darkens red round the face that fills it; HAMMER [melee] and the presses left
##   notes      TOO LOW (the late opening), the canopy torn, the flares left when the seat pack's pistol is the gun

const PAPER: Color = Color(0.93, 0.89, 0.8)
const RED: Color = Color(0.95, 0.27, 0.2)
const AMBER: Color = Color(1.0, 0.68, 0.22)
const FOG: Color = Color(0.72, 0.74, 0.76)

var fall: FallDemons = null
var _draw: Control = null
var _note: Label = null
var _note_t: float = 0.0
var _type: Font = null
var _mono: Font = null


func _ready() -> void:
	layer = 5
	_type = MenuKit.type_font()
	_mono = MenuKit.mono_font()
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_note = Label.new()
	_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note.position += Vector2(-450, 150)
	_note.size = Vector2(900, 60)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_override("font", _type)
	_note.add_theme_font_size_override("font_size", maxi(26, MenuKit.text_floor))
	_note.add_theme_color_override("font_color", AMBER)
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_note.add_theme_constant_override("outline_size", 6)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)


func note(text: String, secs: float) -> void:
	_note.text = text
	_note_t = secs


func _process(delta: float) -> void:
	if _note_t > 0.0:
		_note_t -= delta
		if _note_t <= 0.0:
			_note.text = ""
	_draw.queue_redraw()


## Where on the screen's edge a world direction `dir` lies for camera `cam`: the unit 2D direction from the centre
## (x right, y down); straight behind reads as the bottom.
static func edge_of(cam_basis: Basis, dir: Vector3) -> Vector2:
	var l: Vector3 = cam_basis.inverse() * dir.normalized()
	var v: Vector2 = Vector2(l.x, -l.y)
	if v.length() < 0.15:
		v = Vector2(0.0, 1.0) if l.z > 0.0 else Vector2.ZERO
	return v.normalized() if v.length() > 0.0001 else Vector2.ZERO


func _on_draw() -> void:
	if fall == null or not is_instance_valid(fall):
		return
	var vp: Vector2 = _draw.get_viewport_rect().size
	# the cloud: the view greys out
	if fall.cloud > 0.05:
		_draw.draw_rect(Rect2(Vector2.ZERO, vp), Color(FOG.r, FOG.g, FOG.b, minf(0.55, fall.cloud * 0.7)))
	# the cue: a faint dark band at the edge a dive comes from
	var cc: Dictionary = fall.cfg.get("cues", {})
	var cam: Camera3D = _draw.get_viewport().get_camera_3d()
	if fall.cue_k > 0.0 and fall.cue_dir != Vector3.ZERO and cam != null and fall.cues_on():
		var e: Vector2 = edge_of(cam.global_basis, fall.cue_dir)
		var a: float = float(cc.get("alpha", 0.35)) * fall.cue_k
		var w: float = float(cc.get("width_px", 260.0)) * vp.y / 1080.0
		_edge_band(vp, e, w, a)
	# the latch
	if fall.latched != null:
		_draw.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.25, 0.0, 0.0, 0.35))
		for i: int in 6:
			var k: float = float(i) / 6.0
			var inset: float = vp.y * 0.05 * float(i)
			_draw.draw_rect(Rect2(Vector2(inset, inset), vp - Vector2(inset, inset) * 2.0), Color(0.1, 0.0, 0.0, 0.18 * (1.0 - k)), false, vp.y * 0.05)
		var key: String = GLSettings.binding_label(&"melee", false)
		var s: String = "HAMMER [%s]" % key
		var fs: int = maxi(40, MenuKit.text_floor)
		var at: Vector2 = Vector2(vp.x * 0.5 - 200.0, vp.y * 0.78)
		_draw.draw_string(_type, at + Vector2(2, 2), s, HORIZONTAL_ALIGNMENT_CENTER, 400.0, fs, Color(0, 0, 0))
		_draw.draw_string(_type, at, s, HORIZONTAL_ALIGNMENT_CENTER, 400.0, fs, RED)
		var need: int = maxi(1, fall.latch_need)
		var pip: float = 26.0
		var x0: float = vp.x * 0.5 - pip * need * 0.5
		for i2: int in need:
			var r: Rect2 = Rect2(Vector2(x0 + pip * i2 + 3.0, vp.y * 0.82), Vector2(pip - 6.0, 14.0))
			_draw.draw_rect(r, PAPER if i2 < fall.latch_presses else Color(0.2, 0.05, 0.05, 0.8))
	# the notes: the flares, the canopy
	var fs2: int = maxi(22, MenuKit.text_floor)
	if fall.no_gun:
		_draw.draw_string(_mono, Vector2(vp.x - 340.0, vp.y - 60.0), "FLARES %d" % fall.flares_left, HORIZONTAL_ALIGNMENT_RIGHT, 300.0, fs2, PAPER if fall.flares_left > 0 else RED)
	if fall.chute != null and is_instance_valid(fall.chute) and fall.chute.canopy < 0.999:
		_draw.draw_string(_type, Vector2(40.0, vp.y - 60.0), "CANOPY TORN", HORIZONTAL_ALIGNMENT_LEFT, 400.0, fs2, AMBER if fall.chute.canopy >= 0.5 else RED)


## A dark band fading in from the edge in direction `e` (unit, screen space).
func _edge_band(vp: Vector2, e: Vector2, w: float, a: float) -> void:
	var col0: Color = Color(0, 0, 0, a)
	var col1: Color = Color(0, 0, 0, 0)
	var horiz: bool = absf(e.x) >= absf(e.y)
	var rect: Rect2
	if horiz:
		rect = Rect2(Vector2(0.0 if e.x < 0.0 else vp.x - w, 0.0), Vector2(w, vp.y))
	else:
		rect = Rect2(Vector2(0.0, 0.0 if e.y < 0.0 else vp.y - w), Vector2(vp.x, w))
	var p: PackedVector2Array = PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)])
	var c: PackedColorArray
	if horiz:
		c = PackedColorArray([col0, col1, col1, col0]) if e.x < 0.0 else PackedColorArray([col1, col0, col0, col1])
	else:
		c = PackedColorArray([col0, col0, col1, col1]) if e.y < 0.0 else PackedColorArray([col1, col1, col0, col0])
	_draw.draw_polygon(p, c)
