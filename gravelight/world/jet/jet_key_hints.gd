class_name JetKeyHints
extends Control
## UPDATE 27b (T-374): the keys on the screen while flying the Ho 229 (the owner: "its not clear how to drop bombs or
## change view"). A strip of rows on the right edge of the jet's HUD layer, each `[key] what`, the key read from the
## live binding on the device in use (GLSettings.binding_label; the pad's names on a pad; a row whose action has no
## binding on that device is left out). A row is bright when it can be used now and dim when it cannot (no bombs, no
## missiles, on the ground); a row may carry an alert (red, pulsing) instead of its label. Under the strip's place: the
## warnings at the top, the reticles in the middle, the assist readout bottom left, the weapons panel bottom right.
## Also the toast (which view the camera went to, "NO BOMBS LEFT") and the bomb row's one-time pulse. Made by
## JetControlsMod for the local pilot; numbers in jet_controls.json `hints`.
##
## Other sections add rows (the contract): JetKeyHints.add_row(flight, id, action, label, when). `when` is a Callable
## (no arguments, or one: the flight) returning true (usable: bright), false (dim) or a non-empty String (an alert shown
## in place of the label, e.g. T-376's "EJECT NOW"). A row with an id that is already there replaces it in place
## (the eject row is T-374's plain one until T-376 replaces it). Rows are rebuilt every refresh_s, not every frame.

const PAPER: Color = Color(0.93, 0.89, 0.8)
const GOLD: Color = Color(0.95, 0.82, 0.45)
const RED: Color = Color(0.95, 0.27, 0.2)
const DARK: Color = Color(0.03, 0.03, 0.04, 0.85)
const KEY_BG: Color = Color(0.06, 0.06, 0.07, 0.78)

var flight: JetFlight = null
var hc: Dictionary = {}                  # jet_controls.json hints
var rows: Array = []                     # [{id, action, label, when, text_fn}] in the order shown
var lines: Array = []                    # the rows as last built: [{id, key, text, state (0 dim, 1 lit, 2 alert)}]
var shown: bool = true                   # the setting lets the strip show on this flight
var toast_text: String = ""
var toast_t: float = 0.0
var pulse_t: float = 0.0                 # the bomb row's pulse, seconds left
var _refresh_t: float = 0.0
var _sig: int = 0
var _type: Font = null
var _mono: Font = null
var _anim: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type = MenuKit.type_font()
	_mono = MenuKit.mono_font()


## The strip of `flight` (null when it has none: no HUD, or T-374's mod is not in).
static func of(flight: Node) -> JetKeyHints:
	var m: JetControlsMod = JetControlsMod.of(flight)
	if m == null:
		return null
	return m.hints if m.hints != null and is_instance_valid(m.hints) else null


## Is the strip on the screen for `flight` now (the setting lets it show)? JetTargetHud asks every frame: its own keys
## line over the weapons panel stands down while the strip shows the same keys.
static func showing(flight: Node) -> bool:
	var h: JetKeyHints = of(flight)
	return h != null and h.shown and h.visible


## The contract's door for other sections: a row `[key of action] label`, bright while `when` says so.
static func add_row(flight: Node, id: StringName, action: StringName, label: String, when: Callable) -> void:
	var h: JetKeyHints = of(flight)
	if h != null:
		h.set_row(id, action, label, when)


## A row (replacing the row with the same id in place, else added at the end). `text_fn` (Callable -> String, optional)
## builds the label when it carries a number.
func set_row(id: StringName, action: StringName, label: String, when: Callable, text_fn: Callable = Callable()) -> void:
	var row: Dictionary = {"id": id, "action": action, "label": label, "when": when, "text_fn": text_fn}
	for i: int in rows.size():
		if (rows[i] as Dictionary)["id"] == id:
			rows[i] = row
			_refresh_t = 0.0
			return
	rows.append(row)
	_refresh_t = 0.0


func remove_row(id: StringName) -> void:
	for i: int in rows.size():
		if (rows[i] as Dictionary)["id"] == id:
			rows.remove_at(i)
			_refresh_t = 0.0
			return


## The line in the middle of the screen for toast_s seconds ("VIEW: COCKPIT", "NO BOMBS LEFT"); shown even with the
## strip off. `seconds` (T-392): a line that takes longer to read stays that long instead.
func toast(text: String, seconds: float = -1.0) -> void:
	toast_text = text
	toast_t = seconds if seconds > 0.0 else float(hc.get("toast_s", 2.0))
	queue_redraw()


## The bomb row pulses pulse_count times (the first time the dead are under the nose with bombs aboard).
func pulse() -> void:
	pulse_t = float(hc.get("pulse_s", 1.6))


## A key's name as the strip prints it: the mouse buttons spelled out, a pad's buttons by the pad's names.
static func key_text(action: StringName, pad: bool) -> String:
	var raw: String = GLSettings.binding_label(action, pad)
	if raw == "-" or raw == "?" or raw == "":
		return ""
	if pad:
		return MenuSettings.pad_name(raw)
	match raw:
		"LMB": return "Left mouse"
		"RMB": return "Right mouse"
		"MMB": return "Middle mouse"
	return raw


## Rebuild the lines from the rows (the keys, the labels, the states). True when anything changed.
func rebuild() -> bool:
	var pad: bool = GLSettings.using_pad
	var out: Array = []
	var sig: int = 17 if pad else 3
	for rv: Variant in rows:
		var row: Dictionary = rv
		var act: StringName = row["action"]
		if not InputMap.has_action(act):
			continue
		var k: String = key_text(act, pad)
		if k == "":
			continue
		var text: String = str(row["label"])
		var tf: Callable = row["text_fn"]
		if tf.is_valid():
			text = str(tf.call())
		var state: int = 1
		var w: Callable = row["when"]
		if w.is_valid():
			var v: Variant = w.call(flight) if w.get_argument_count() >= 1 else w.call()
			if v is String and str(v) != "":
				state = 2
				text = str(v)
			elif not bool(v):
				state = 0
		out.append({"id": row["id"], "key": k, "text": text, "state": state})
		sig = hash([sig, k, text, state])
	lines = out
	var changed: bool = sig != _sig
	_sig = sig
	return changed


func _process(delta: float) -> void:
	if flight == null or not is_instance_valid(flight):
		return
	_refresh_t -= delta
	var redraw: bool = false
	if _refresh_t <= 0.0:
		_refresh_t = float(hc.get("refresh_s", 0.25))
		redraw = rebuild()
	if toast_t > 0.0:
		toast_t -= delta
		redraw = true
	if pulse_t > 0.0:
		pulse_t -= delta
		redraw = true
	var anim: bool = false
	for l: Variant in lines:
		if int((l as Dictionary)["state"]) == 2:
			anim = true
	if anim or _anim:
		redraw = true   # (an alert pulses; one more redraw after the last one ends)
	_anim = anim
	if redraw:
		queue_redraw()


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if toast_t > 0.0 and toast_text != "":
		var a: float = clampf(toast_t / maxf(0.01, float(hc.get("toast_fade_s", 0.4))), 0.0, 1.0)
		var px: int = JetHud.sz(int(hc.get("toast_px", 28)))
		var at: Vector2 = Vector2(0.0, float(hc.get("toast_y", 330)))
		draw_string_outline(_type, at, toast_text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, px, 6, Color(0, 0, 0, a))
		draw_string(_type, at, toast_text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, px, Color(GOLD.r, GOLD.g, GOLD.b, a))
	if not shown or lines.is_empty():
		return
	var m: Vector2 = MenuKit.hud_margin(vp)
	var kpx: int = JetHud.sz(int(hc.get("key_px", 18)))
	var lpx: int = JetHud.sz(int(hc.get("label_px", 18)))
	var pad_x: float = float(hc.get("pad_x", 10))
	var lay: Vector3 = layout(vp)
	var row_h: float = lay.y
	var box_h: float = lay.z
	var right: float = vp.x - m.x
	var y: float = lay.x
	var dim_a: float = float(hc.get("dim_alpha", 0.4))
	var t: float = Time.get_ticks_msec() / 1000.0
	for lv: Variant in lines:
		var l: Dictionary = lv
		var state: int = int(l["state"])
		var a: float = 1.0 if state > 0 else dim_a
		var col: Color = RED if state == 2 else PAPER
		if state == 2:
			a = 0.55 + 0.45 * absf(sin(t * 6.0))
		if l["id"] == &"bomb" and pulse_t > 0.0:
			var k: float = float(hc.get("pulse_count", 3)) * PI / maxf(0.1, float(hc.get("pulse_s", 1.6)))
			col = PAPER.lerp(GOLD, absf(sin(pulse_t * k)))
			a = 1.0
		var text: String = str(l["text"])
		var key: String = str(l["key"])
		var tw: float = _type.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx).x
		var kw: float = _mono.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kpx).x + 14.0
		var base: float = y + (box_h + float(maxi(kpx, lpx))) * 0.5 - 3.0
		var tx: float = right - tw
		draw_string_outline(_type, Vector2(tx, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx, 5, Color(DARK.r, DARK.g, DARK.b, DARK.a * a))
		draw_string(_type, Vector2(tx, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx, Color(col.r, col.g, col.b, a))
		var box: Rect2 = Rect2(tx - pad_x - kw, y, kw, box_h)
		draw_rect(box, Color(KEY_BG.r, KEY_BG.g, KEY_BG.b, KEY_BG.a * a))
		draw_rect(box, Color(GOLD.r, GOLD.g, GOLD.b, 0.85 * a), false, 1.5)
		draw_string(_mono, Vector2(box.position.x + 7.0, base), key, HORIZONTAL_ALIGNMENT_LEFT, -1, kpx, Color(GOLD.r, GOLD.g, GOLD.b, a))
		y += row_h


## The strip's rectangle on a `vp` canvas as last built (tests: it stays clear of the other HUD pieces).
func strip_rect(vp: Vector2) -> Rect2:
	var m: Vector2 = MenuKit.hud_margin(vp)
	var kpx: int = JetHud.sz(int(hc.get("key_px", 18)))
	var lpx: int = JetHud.sz(int(hc.get("label_px", 18)))
	var widest: float = 0.0
	for lv: Variant in lines:
		var l: Dictionary = lv
		var tw: float = _type.get_string_size(str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, lpx).x
		var kw: float = _mono.get_string_size(str(l["key"]), HORIZONTAL_ALIGNMENT_LEFT, -1, kpx).x + 14.0
		widest = maxf(widest, tw + kw + float(hc.get("pad_x", 10)))
	var lay: Vector3 = layout(vp)
	var h: float = lay.y * float(maxi(0, lines.size() - 1)) + lay.z if not lines.is_empty() else 0.0
	return Rect2(vp.x - m.x - widest, lay.x, widest, h)


## The strip's place on a `vp` canvas: (the first row's top, the row pitch, the key box's height). It starts top_frac
## of the height down (under the squad feed's five rows at the top right) and ends bottom_reserve_px over the HUD's
## bottom margin (the weapons panel and the airframe readout); rows that do not fit at the nominal pitch (the type
## plus box_pad_px plus row_gap) close up to box_pad_min_px and row_gap_min, and only then does the strip rise, never
## above top_min_frac.
func layout(vp: Vector2) -> Vector3:
	var m: Vector2 = MenuKit.hud_margin(vp)
	var tp: float = float(maxi(JetHud.sz(int(hc.get("key_px", 18))), JetHud.sz(int(hc.get("label_px", 18)))))
	var n: float = float(maxi(1, lines.size()))
	var box_h: float = tp + float(hc.get("box_pad_px", 8.0))
	var pitch: float = box_h + float(hc.get("row_gap", 4.0))
	var top: float = vp.y * float(hc.get("top_frac", 0.36))
	var bottom: float = vp.y - m.y - float(hc.get("bottom_reserve_px", 384.0))
	if top + pitch * (n - 1.0) + box_h > bottom:
		var box_min: float = tp + float(hc.get("box_pad_min_px", 5.0))
		var pitch_need: float = (bottom - top - box_min) / maxf(1.0, n - 1.0)
		box_h = clampf(pitch_need - float(hc.get("row_gap_min", 1.0)), box_min, box_h)
		pitch = clampf(pitch_need, box_min + float(hc.get("row_gap_min", 1.0)), pitch)
		top = maxf(vp.y * float(hc.get("top_min_frac", 0.18)), minf(top, bottom - pitch * (n - 1.0) - box_h))
	return Vector3(top, pitch, box_h)
