class_name DemonWarning
extends Control
## UPDATE 27 (T-368): the local pilot's two demon cues, one Control under the JetHud (JetFlight.demon_warning()):
##   BEHIND YOU   a red arrow low on the screen, tilted to the side the demon is on, and its own tone (T-368b:
##                jet_demon_warn, jet.json demons.warn_sound / warn_db), while a demon
##                sits on the tail (inside the demons' warn_range_m, within warn_cone_deg of straight behind);
##   a note       "WAVE CLEAR" for a few seconds when the last demon of a wave falls.
## The target diamonds, distances, off-screen arrows and lead markers are T-365's (JetTargetHud); this adds only what
## the demons need. Colours are JetHud's; numbers are jet.json demons.warn_*.

var flight: Node3D = null
var active: bool = false            # a demon is on the tail
var bearing: float = 0.0            # radians, 0 = dead astern, + = to the jet's right
var nearest_m: float = 0.0
var beeps: int = 0                  # ticks played (tests)
var _note: String = ""
var _note_t: float = 0.0
var _beep_cd: float = 0.0
var _t: float = 0.0


func _init() -> void:
	name = "DemonWarning"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Is a demon at `local` (in the jet's frame: -z ahead) on its tail?
static func behind(local: Vector3, range_m: float, cone_deg: float) -> bool:
	var d: float = local.length()
	if d < 0.5 or d > range_m:
		return false
	return local.normalized().dot(Vector3(0.0, 0.0, 1.0)) >= cos(deg_to_rad(cone_deg))


## The side the demon is on as an angle from dead astern (radians, + to the right).
static func bearing_of(local: Vector3) -> float:
	return atan2(local.x, local.z)


## T-368b: the warning's own tone (gen_audio_jet.py jet_demon_warn), the old ui_tick only if it is missing.
static func sound_key() -> String:
	var k: String = str((GLData.table("jet").get("demons", {}) as Dictionary).get("warn_sound", "jet_demon_warn"))
	return k if AudioDirector.has_sound(k) else "ui_tick"


func note(text: String, secs: float) -> void:
	_note = text
	_note_t = secs


func _process(delta: float) -> void:
	_t += delta
	_note_t = maxf(0.0, _note_t - delta)
	_beep_cd = maxf(0.0, _beep_cd - delta)
	scan()
	if active and _beep_cd <= 0.0:
		var dc: Dictionary = GLData.table("jet").get("demons", {})
		_beep_cd = float(dc.get("warn_beep_s", 0.7))
		beeps += 1
		if DisplayServer.get_name() != "headless":
			AudioDirector.play_2d(sound_key(), float(dc.get("warn_db", 0.0)), 0.0)
	queue_redraw()


## Looks for the nearest demon on the tail.
func scan() -> void:
	active = false
	if flight == null or not is_instance_valid(flight) or not flight.is_inside_tree():
		return
	var dc: Dictionary = GLData.table("jet").get("demons", {})
	var xf: Transform3D = flight.call(&"xf_now") if flight.has_method(&"xf_now") else flight.global_transform
	var inv: Transform3D = xf.affine_inverse()
	var best: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		var d: Nachtmahr = n as Nachtmahr
		if d == null or not d.is_alive():
			continue
		var local: Vector3 = inv * d.global_position
		if behind(local, float(dc.get("warn_range_m", 110.0)), float(dc.get("warn_cone_deg", 75.0))) and local.length() < best:
			best = local.length()
			bearing = bearing_of(local)
			nearest_m = best
			active = true


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if active:
		var c: Vector2 = Vector2(size.x * 0.5 + sin(bearing) * size.x * 0.12, size.y * 0.78)
		var pulse: float = 0.65 + 0.35 * sin(_t * 12.0)
		var col: Color = Color(0.95, 0.27, 0.2, pulse)
		var ang: float = bearing * 0.6
		var pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in [Vector2(0, 38), Vector2(-26, -14), Vector2(0, -2), Vector2(26, -14)]:
			pts.append(c + p.rotated(ang))
		draw_colored_polygon(pts, col)
		var txt: String = "BEHIND YOU"
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(font, Vector2(size.x * 0.5 - w * 0.5, size.y * 0.78 - 34.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, col)
	if _note_t > 0.0 and _note != "":
		var a: float = clampf(_note_t, 0.0, 1.0)
		var w2: float = font.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(font, Vector2(size.x * 0.5 - w2 * 0.5, size.y * 0.32), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.95, 0.82, 0.45, a))
