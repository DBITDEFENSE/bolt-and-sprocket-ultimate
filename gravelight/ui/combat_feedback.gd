extends RefCounted
## Shared presentation policy. No damage, score, camera rotation, timing or network state.
const HIT := 1
const HEAD := 2
const KILL := 3
const HEAD_KILL := 4
const SLIP_MERGE_MS := 165


static func strength(settings: Dictionary) -> float:
	if not bool(settings.get("impact_effects", true)):
		return 0.0
	if bool(settings.get("reduce_motion", false)) or bool(settings.get("reduce_camera_motion", false)):
		return 0.0
	var k := clampf(float(settings.get("screen_shake", 1.0)), 0.0, 1.0)
	match str(settings.get("camera_sway", "full")):
		"off":
			return 0.0
		"reduced":
			return 0.5 * k
	return k


static func rank(killed: bool, headshot: bool) -> int:
	if killed:
		return HEAD_KILL if headshot else KILL
	return HEAD if headshot else HIT


static func cues(priority: int, settings: Dictionary) -> Array:
	if not bool(settings.get("hit_sounds", true)):
		return []
	match priority:
		HEAD_KILL:
			return [["kill_confirm", -3.0, 0.03], ["headshot", -6.0, 0.04]]
		KILL:
			return [["kill_confirm", -3.0, 0.03]]
		HEAD:
			return [["headshot", -3.0, 0.04]]
		HIT:
			return [["hitmarker", -4.0, 0.04]]
	return []


## X is dust, Y is blood. The existing blast pass supplies the camera distance falloff.
static func spatter(near: float, settings: Dictionary) -> Vector2:
	var k := strength(settings)
	var dirt := 0.44 * smoothstep(0.25, 0.92, near)
	var blood := 0.26 * smoothstep(0.58, 1.0, near) if str(settings.get("gore", "full")) == "full" else 0.0
	return Vector2(dirt, blood) * k


static func slip_amount(previous: int, delta: int, elapsed_ms: int) -> int:
	if elapsed_ms >= 0 and elapsed_ms <= SLIP_MERGE_MS and signi(previous) == signi(delta):
		return previous + delta
	return delta


## A short shift at the edges on the same downbeat as the existing round stamp.
## This uses a cached radial mask under the HUD, leaving the map grade and night lift intact.
class RoundLight extends TextureRect:
	var _fade: Tween

	func _init() -> void:
		name = "RoundLight"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color.WHITE])
		var mask := GradientTexture2D.new()
		mask.width = 160
		mask.height = 90
		mask.gradient = gradient
		mask.fill = GradientTexture2D.FILL_RADIAL
		mask.fill_from = Vector2(0.5, 0.5)
		mask.fill_to = Vector2(1, 1)
		texture = mask
		hide()

	func pulse(begin: bool, beat: float, intensity: float) -> void:
		if _fade != null and _fade.is_valid():
			_fade.kill()
		hide()
		if intensity <= 0.0:
			return
		var tone := Color("e3aa68") if begin else Color("50637b")
		tone.a = 0.0
		self_modulate = tone
		_fade = create_tween()
		_fade.tween_interval(maxf(0.0, beat - 0.18))
		_fade.tween_callback(show)
		_fade.tween_property(self, "self_modulate:a", 0.13 * intensity, 0.18).set_trans(Tween.TRANS_SINE)
		_fade.tween_property(self, "self_modulate:a", 0.0, 0.83).set_trans(Tween.TRANS_SINE)
		_fade.tween_callback(hide)
