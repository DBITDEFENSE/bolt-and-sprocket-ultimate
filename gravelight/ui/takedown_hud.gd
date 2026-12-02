class_name TakedownHud
extends Control
## UPDATE 27 section 1 (T-361): the takedowns on the HUD, small and clear:
##   - the combo meter: "x2", "x3" ... with the move's name under it, low-centre under the crosshair, from
##     chain.meter_shows_from links, held while the chain runs and meter_hold_s after the last kill, then faded;
##   - the key prompt over the body the key would take now ("[4] Takedown", the bound key read from the InputMap),
##     with the takedown_prompt setting on.
## Reads the local player's Takedowns.State; numbers in takedowns.json "hud" (T-362's takedown_fx.json meter / prompt
## blocks override them when present, and T-362 adds the highlight on the body). Wired with one line in Hud._ready:
##   root.add_child(TakedownHud.new())

## How often the prompt looks for a target (s): target_for casts a sight ray per candidate.
const PROBE_S: float = 0.05
const EPS: float = 0.0001

var player: Player = null
var _target: Zombie = null
var _probe_t: float = 0.0
var _key_text: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "TakedownHud"


func _cfg() -> Dictionary:
	var c: Dictionary = (Takedowns.sec("hud") as Dictionary).duplicate()
	var fx: Dictionary = GLData.table("takedown_fx")
	c.merge(fx.get("meter", {}) as Dictionary, true)
	c.merge(fx.get("prompt", {}) as Dictionary, true)
	return c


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


## The key the takedown action is bound to, for the prompt ("4"); the melee key's hold when none.
static func key_text() -> String:
	if not InputMap.has_action(&"takedown"):
		return "Hold Melee"
	for e: InputEvent in InputMap.action_get_events(&"takedown"):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code)
	return "Hold Melee"


## Pure: how strong the meter shows `since` seconds after the last kill (1 while the chain runs, then a fade).
static func meter_alpha(active: bool, window_left: float, since: float, hold_s: float, fade_s: float) -> float:
	if active or window_left > 0.0:
		return 1.0
	if since <= hold_s:
		return 1.0
	return clampf(1.0 - (since - hold_s) / maxf(EPS, fade_s), 0.0, 1.0)


func _process(delta: float) -> void:
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = PROBE_S
		var p: Player = _local()
		_target = null
		if p != null and bool(GLSettings.values.get("takedown_prompt", true)) and (Takedowns.enabled() or Net.is_client()) and p.is_alive():
			var st: Takedowns.State = Takedowns.state(p)
			if not st.active and st.cooldown_left <= 0.0:
				_target = Takedowns.target_for(p)
		if _key_text == "":
			_key_text = key_text()
	queue_redraw()


func _draw() -> void:
	var p: Player = _local()
	if p == null or not p.has_meta(Takedowns.META) and _target == null:
		return
	var H: Dictionary = _cfg()
	var font: Font = get_theme_default_font()
	if p.has_meta(Takedowns.META):
		var st: Takedowns.State = Takedowns.state(p)
		var shows: int = int(Takedowns.sec("chain").get("meter_shows_from", 2))
		var n: int = st.chain
		var since: float = (st.clock if st.self_ticked else Takedowns.now_s()) - st.last_kill_clock
		var a: float = meter_alpha(st.active, st.window_left, since, float(H.get("meter_hold_s", 1.4)), float(H.get("meter_fade_s", 0.4)))
		if n <= 0:
			n = _last_chain
		else:
			_last_chain = n
		if n >= shows and a > 0.0:
			var col: Color = Color(str(H.get("meter_color", "#f0e6c8")))
			var acc: Color = Color(str(H.get("meter_accent", "#e8a33c")))
			col.a *= a
			acc.a *= a
			var y: float = size.y * float(H.get("meter_y_frac", 0.62))
			var big: int = int(H.get("meter_font_px", 30))
			var small: int = int(H.get("meter_name_px", 15))
			var txt: String = "x%d" % n
			var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			draw_string_outline(font, Vector2(size.x * 0.5 - w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 4, Color(0, 0, 0, 0.7 * a))
			draw_string(font, Vector2(size.x * 0.5 - w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, big, acc)
			var nm: String = st.last_name
			if nm != "":
				var w2: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
				draw_string_outline(font, Vector2(size.x * 0.5 - w2 * 0.5, y + float(small) + 4.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 3, Color(0, 0, 0, 0.7 * a))
				draw_string(font, Vector2(size.x * 0.5 - w2 * 0.5, y + float(small) + 4.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, small, col)
		elif a <= 0.0:
			_last_chain = 0
	if _target != null and is_instance_valid(_target) and _target.is_active():
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null:
			return
		var top: Vector3 = _target.global_position + Vector3.UP * float(H.get("prompt_h_m", 1.9))
		if cam.is_position_behind(top):
			return
		var at: Vector2 = cam.unproject_position(top)
		var px: int = int(H.get("prompt_font_px", 15))
		var label: String = "[%s] Takedown" % _key_text
		var sz: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var box: Rect2 = Rect2(at - Vector2(sz.x * 0.5 + 6.0, sz.y + 2.0), Vector2(sz.x + 12.0, sz.y + 6.0))
		draw_rect(box, Color(str(H.get("prompt_back", "#000000aa"))))
		draw_string(font, Vector2(box.position.x + 6.0, box.position.y + sz.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(str(H.get("prompt_color", "#f0e6c8"))))


var _last_chain: int = 0
