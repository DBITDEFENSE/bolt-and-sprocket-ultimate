class_name SquadFeed
extends CanvasLayer
## UPDATE 22 section 7 (T-304): the squad feed. A small stack of lines at the HUD corner opposite the minimap
## (`ui.json` hud grid, docs/gravelight/UI_KIT.md): a medal earned, a revive, a teammate down, a door opened, a
## gesture, and the quick-chat lines your squad says, each with the player's mini card. Settings > Gameplay > Squad
## feed off hides the events (a quick-chat line is something a person said to you, so it always shows).
## Cheap by construction: a row is a cached card texture (taken once when the row is added) and two strings made once
## (add), the layer draws only while a row is alive and costs nothing otherwise; nothing is built in _draw.

const KIND_EVENT: int = 0
const KIND_CHAT: int = 1

var social: SquadSocial = null
## Live rows, newest last: {pid, title, detail, color, kind, t (seconds left), tex (cached card or null)}.
var rows: Array[Dictionary] = []
var _canvas: Canvas = null
var _cfg: Dictionary = {}
var _font: Font = null


func _init() -> void:
	layer = 11


func _ready() -> void:
	_cfg = SquadSocial.cfg().get("feed", {})
	_font = MenuKit.mono_font()
	_canvas = Canvas.new()
	_canvas.feed = self
	_canvas.font = _font
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	set_process(false)
	GLBus.player_downed.connect(_on_downed)
	GLBus.player_revived.connect(_on_revived)
	GLBus.door_opened.connect(_on_door)
	ProfileSave.medal_awarded.connect(_on_medal)
	if social != null:
		social.gesture_played.connect(_on_gesture)
		social.quick_chat_said.connect(_on_chat)


func _exit_tree() -> void:
	for c: Array in [[GLBus.player_downed, _on_downed], [GLBus.player_revived, _on_revived], [GLBus.door_opened, _on_door],
			[ProfileSave.medal_awarded, _on_medal]]:
		var sig: Signal = c[0]
		if sig.is_connected(c[1] as Callable):
			sig.disconnect(c[1] as Callable)


static func enabled() -> bool:
	return bool(GLSettings.values.get("squad_feed", true))


func _allowed(event_kind: String) -> bool:
	return enabled() and (_cfg.get("events", []) as Array).has(event_kind)


## Adds a line. `pid` 0 = no card. A newer row pushes the oldest out beyond `rows` entries.
func add(pid: int, title: String, detail: String, color: Color, kind: int = KIND_EVENT) -> void:
	if kind == KIND_EVENT and not enabled():
		return
	var cap: int = int(_cfg.get("rows", 5))
	var tex: Texture2D = null
	if pid != 0 and CoopHud.has_card(pid):
		tex = PlayerCard.for_pid(pid, PlayerCard.Size.SMALL, 0.0)
	var secs: float = float(_cfg.get("show_s", 6.0)) if kind == KIND_EVENT else float((SquadSocial.cfg().get("quick_chat", {}) as Dictionary).get("show_s", 3.2))
	rows.append({"pid": pid, "title": title, "detail": detail, "color": color, "kind": kind, "t": secs, "tex": tex})
	while rows.size() > cap:
		rows.pop_front()
	set_process(true)
	_canvas.queue_redraw()


## Rows for tests / the smoke: the titles in order.
func titles() -> PackedStringArray:
	var out: PackedStringArray = []
	for r: Dictionary in rows:
		out.append(str(r["title"]))
	return out


func _process(delta: float) -> void:
	var i: int = rows.size() - 1
	while i >= 0:
		rows[i]["t"] = float(rows[i]["t"]) - delta
		if float(rows[i]["t"]) <= 0.0:
			rows.remove_at(i)
		i -= 1
	if rows.is_empty():
		set_process(false)
	_canvas.queue_redraw()


func _on_medal(pid: int, id: String) -> void:
	if not _allowed("medal"):
		return
	var def: Dictionary = MedalJudge.medal_def(id)
	add(pid, "MEDAL  %s" % str(def.get("name", id)).to_upper(), Net.label_name(pid), Color(0.95, 0.86, 0.55))


func _on_downed(pid: int) -> void:
	if _allowed("down"):
		add(pid, "DOWN", Net.label_name(pid), CoopHud.DOWN_COL)


func _on_revived(pid: int, by: int) -> void:
	if _allowed("revive") and by != 0 and by != pid:
		add(by, "REVIVED  %s" % Net.label_name(pid).to_upper(), Net.label_name(by), CoopHud.REVIVE_COL)


func _on_door(_door: StringName, by: int) -> void:
	if _allowed("door") and by > 0:
		add(by, "OPENED A DOOR", Net.label_name(by), CoopHud.PAPER)


func _on_gesture(pid: int, id: String) -> void:
	if _allowed("gesture"):
		add(pid, str(SquadSocial.gesture_row(id).get("text", "gestures")).to_upper(), Net.label_name(pid), CoopHud.PAPER)


func _on_chat(pid: int, _id: String, text: String) -> void:
	add(pid, "\"%s\"" % text, Net.label_name(pid), CoopHud.PAPER, KIND_CHAT)


## Where the stack starts: the HUD corner opposite the minimap, under the margin (a boss bar sits top-centre).
func origin(vp: Vector2, row_w: float) -> Vector2:
	var hm: Vector2 = MenuKit.hud_margin(vp)
	var left: bool = str(GLSettings.values.get("minimap_position", "tl")) == "tr"
	return Vector2(hm.x if left else vp.x - hm.x - row_w, hm.y + 64.0)


class Canvas extends Control:
	var feed: SquadFeed
	var font: Font
	const CARD_W: float = 230.0
	const ROW_H: float = 50.0
	const TEXT_W: float = 230.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if feed == null or feed.rows.is_empty():
			return
		var vp: Vector2 = get_viewport_rect().size
		var w: float = CARD_W + 10.0 + TEXT_W
		var o: Vector2 = feed.origin(vp, w)
		var fade: float = float(feed._cfg.get("fade_s", 0.6))
		var y: float = o.y
		for i: int in feed.rows.size():
			var r: Dictionary = feed.rows[i]
			var a: float = clampf(float(r["t"]) / maxf(fade, 0.01), 0.0, 1.0)
			var col: Color = r["color"] as Color
			draw_rect(Rect2(o.x - 4.0, y, w + 8.0, ROW_H), Color(0.05, 0.04, 0.03, 0.62 * a))
			draw_rect(Rect2(o.x - 4.0, y, 3.0, ROW_H), Color(col, a))
			var tex: Texture2D = r["tex"] as Texture2D
			var tx: float = o.x
			if tex != null:
				draw_texture_rect(tex, Rect2(o.x, y + 2.0, CARD_W, ROW_H - 4.0), false, Color(1, 1, 1, a))
				tx = o.x + CARD_W + 8.0
			if font != null:
				var tw: float = w - (tx - o.x) - 4.0
				draw_string(font, Vector2(tx, y + 21.0), str(r["title"]), HORIZONTAL_ALIGNMENT_LEFT, tw, 15, Color(col, a))
				draw_string(font, Vector2(tx, y + 40.0), str(r["detail"]), HORIZONTAL_ALIGNMENT_LEFT, tw, 13, Color(CoopHud.PAPER, 0.8 * a))
			y += ROW_H + float(feed._cfg.get("card_gap_px", 4.0))
