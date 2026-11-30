class_name SquadLineup
extends CanvasLayer
## UPDATE 22 section 7 (T-304): the match-start squad lineup. For a few seconds as a match with a squad (two or more
## players, bots included) begins, the squad's Player Cards stand in a column over the picture with each one's
## survivor underneath. It is an overlay and nothing else: it never pauses the tree, never blocks input, never touches
## RoundManager, so the first round's timers run exactly as without it. Skippable with any key, mouse button or pad
## button (the first 0.3 s are ignored: a key still held from the loading screen isn't a skip). Never longer than
## the map's own opening (squad_social.json lineup.opening_cap_s = the 3.5 s intro banner); 3.5 s by default. Off in
## Settings > Gameplay > Squad intro. Cards are the cached textures (PlayerCard); nothing is built per frame.

var seconds_total: float = 0.0
var elapsed: float = 0.0
var skipped: bool = false
var entries: Array[Dictionary] = []   # {pid, name, survivor, tex, col}
var _canvas: Canvas = null
var _cfg: Dictionary = {}


func _init() -> void:
	layer = 14
	set_process(false)


## How long it runs (pure): the configured seconds, never past the opening's own length.
static func duration(seconds: float, opening_s: float) -> float:
	return minf(seconds, opening_s) if opening_s > 0.0 else seconds


## Whether a lineup shows (pure): the Settings toggle and a squad of two or more.
static func should_show(squad_size: int, enabled: bool) -> bool:
	return enabled and squad_size >= 2


## The pids on show: every player in the match (humans and bots) in pid order, not the map's companions.
static func pids_now() -> Array[int]:
	var out: Array[int] = []
	if Net.is_online():
		out = Net.player_ids()
	else:
		for pid: int in GameState.player_ids:
			out.append(pid)
	out.sort()
	return out


func begin() -> void:
	_cfg = SquadSocial.cfg().get("lineup", {})
	var pids: Array[int] = pids_now()
	if Net.rejoining or not should_show(pids.size(), bool(GLSettings.values.get("squad_intro", true))):
		queue_free()
		return
	seconds_total = duration(float(_cfg.get("seconds", 3.5)), float(_cfg.get("opening_cap_s", 3.5)))
	for pid: int in pids:
		entries.append({"pid": pid, "name": Net.label_name(pid), "survivor": Net.display_name(pid).to_upper(),
			"tex": PlayerCard.for_pid(pid, PlayerCard.Size.MEDIUM, 0.0), "col": Net.player_color(pid)})
	_canvas = Canvas.new()
	_canvas.lineup = self
	_canvas.font = MenuKit.type_font()
	_canvas.body_font = MenuKit.mono_font()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	set_process(true)


func is_showing() -> bool:
	return _canvas != null and not skipped and elapsed < seconds_total


## Fade in (stagger per card), hold, fade out: 0..1 for card `i`.
func alpha_of(i: int) -> float:
	var fade: float = float(_cfg.get("fade_s", 0.45))
	var t_in: float = elapsed - float(i) * float(_cfg.get("stagger_s", 0.18))
	return clampf(t_in / maxf(fade, 0.01), 0.0, 1.0) * clampf((seconds_total - elapsed) / maxf(fade, 0.01), 0.0, 1.0)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= seconds_total or skipped:
		queue_free()
		return
	_canvas.queue_redraw()


func skip() -> void:
	skipped = true


func _input(event: InputEvent) -> void:
	if elapsed < 0.3 or skipped:
		return
	if (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
			or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed):
		skip()   # (not marked handled: the key still does its job)


class Canvas extends Control:
	var lineup: SquadLineup
	var font: Font
	var body_font: Font
	const GAP: float = 30.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if lineup == null or lineup.entries.is_empty():
			return
		var vp: Vector2 = get_viewport_rect().size
		var card: Vector2 = Vector2(PlayerCard.size_px(PlayerCard.Size.MEDIUM))
		var n: int = lineup.entries.size()
		var total_h: float = float(n) * (card.y + GAP)
		var top: float = roundf((vp.y - total_h) * 0.5)
		var back_a: float = lineup.alpha_of(0)
		draw_rect(Rect2(0.0, top - 36.0, vp.x, total_h + 72.0), Color(0.03, 0.025, 0.02, 0.5 * back_a))
		if font != null:
			var t: String = "THE SQUAD"
			var tw: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2((vp.x - tw) * 0.5, top - 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(CoopHud.PAPER, back_a))
		for i: int in n:
			var e: Dictionary = lineup.entries[i]
			var a: float = lineup.alpha_of(i)
			var slide: float = (1.0 - a) * 60.0
			var x: float = roundf((vp.x - card.x) * 0.5) - slide
			var y: float = top + float(i) * (card.y + GAP)
			draw_texture_rect(e["tex"] as Texture2D, Rect2(x, y, card.x, card.y), false, Color(1, 1, 1, a))
			draw_rect(Rect2(x - 5.0, y, 4.0, card.y), Color(e["col"] as Color, a))
			if body_font != null:
				draw_string(body_font, Vector2(x, y + card.y + 20.0), str(e["survivor"]), HORIZONTAL_ALIGNMENT_LEFT, card.x, 17, Color(CoopHud.SCRIP_COL, a))
