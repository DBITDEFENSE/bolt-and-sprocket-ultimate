class_name ShieldHud
extends Control
## UPDATE 25 section 6 (T-355): the body shield's health as a thin arc under the crosshair while a body is held, and
## the shove's cooldown as a small ring segment beside it that fills back and fades out when the shove is ready.
## Low-centre, round the crosshair (clear of the top weapon bar, WeaponBar.layout_bottom). Reads the local player's
## CloseQuarters.State each frame; draws nothing otherwise. Numbers: melee.json "hud".
## The HUD adds it with one line (the lead wires it at merge; T-356 owns hud.gd):
##   root.add_child(ShieldHud.new())        # in Hud._ready, after `add_child(root)`; it finds the player itself

## Segments of the arcs (smoothness only).
const ARC_SEGMENTS: int = 32
const RING_SEGMENTS: int = 12

var player: Player = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "ShieldHud"


func _cfg() -> Dictionary:
	return GLData.table("melee").get("hud", {}) as Dictionary


func _local() -> Player:
	if player != null and is_instance_valid(player):
		return player
	var h: Node = get_parent()
	while h != null and not (h is Hud):
		h = h.get_parent()
	if h is Hud and (h as Hud).player != null:
		player = (h as Hud).player
		return player
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_local and not p.is_bot:
			player = p
			return p
	return null


func _process(_delta: float) -> void:
	queue_redraw()


## Pure: the shove's cooldown share left (1 = just used, 0 = ready).
static func cooldown_left(st: CloseQuarters.State, cooldown_s: float) -> float:
	if st == null or cooldown_s <= 0.0:
		return 0.0
	return clampf(1.0 - (st.clock - st.shove_at) / cooldown_s, 0.0, 1.0)


func _draw() -> void:
	var p: Player = _local()
	if p == null or not p.has_meta(CloseQuarters.META):
		return
	var st: CloseQuarters.State = CloseQuarters.state_of(p)
	var H: Dictionary = _cfg()
	var c: Vector2 = size * 0.5
	var col: Color = Color(str(H.get("color", "#d8cfb8")))
	var low: Color = Color(str(H.get("color_low", "#c0392b")))
	var back: Color = Color(str(H.get("color_back", "#00000066")))
	if st.held != null and is_instance_valid(st.held):
		var r: float = float(H.get("shield_radius_px", 46.0))
		var w: float = float(H.get("shield_width_px", 4.0))
		var span: float = deg_to_rad(float(H.get("shield_span_deg", 100.0)))
		var mid: float = PI * 0.5   # under the crosshair
		draw_arc(c, r, mid - span * 0.5, mid + span * 0.5, ARC_SEGMENTS, back, w + 2.0, true)
		var k: float = clampf(st.shield_k, 0.0, 1.0)
		if k > 0.0:
			draw_arc(c, r, mid - span * 0.5 * k, mid + span * 0.5 * k, ARC_SEGMENTS, col.lerp(low, 1.0 - k), w, true)
	var left: float = cooldown_left(st, float(CloseQuarters.shove_cfg().get("cooldown_s", 0.9)))
	if left > 0.0:
		var rr: float = float(H.get("cooldown_radius_px", 18.0))
		var a0: float = deg_to_rad(float(H.get("cooldown_from_deg", 200.0)))
		var a1: float = a0 + deg_to_rad(float(H.get("cooldown_span_deg", 60.0))) * (1.0 - left)
		var fade: Color = col
		fade.a = float(H.get("cooldown_alpha", 0.55)) * left
		draw_arc(c, rr, a0, a1, RING_SEGMENTS, fade, float(H.get("cooldown_width_px", 2.0)), true)
