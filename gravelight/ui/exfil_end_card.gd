class_name ExfilEndCard
extends CanvasLayer
## UPDATE 22 section 2 (T-301): the exfil cutscene's end card. The squad who made it out, as Player Cards (medium,
## PlayerCardView: cached textures, animated backgrounds step only while shown), stacked down the right of the
## letterboxed frame under "MADE IT OUT", fading in over FADE_S. Bots get their bot cards; companions have none.

const FADE_S: float = 0.8

var pids: Array[int] = []
var _box: VBoxContainer


func _init() -> void:
	layer = 40


func _ready() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_box = VBoxContainer.new()
	_box.name = "Cards"
	_box.add_theme_constant_override("separation", 10)
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	var px: Vector2 = Vector2(PlayerCard.size_px(PlayerCard.Size.MEDIUM))
	var h: float = 40.0 + (px.y + 10.0) * float(pids.size())
	_box.offset_left = -px.x - 60.0
	_box.offset_right = -60.0
	_box.offset_top = -h * 0.5
	_box.offset_bottom = h * 0.5
	root.add_child(_box)
	var head: Label = MenuKit.label("MADE IT OUT", 30, MenuKit.GOLD, true)
	MenuKit.outline(head, "banner")
	_box.add_child(head)
	for pid: int in pids:
		var v: PlayerCardView = PlayerCardView.new(Net.identity(pid), Net.label_name(pid), PlayerCard.Size.MEDIUM)
		v.name = "Card%d" % pid
		_box.add_child(v)
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, FADE_S)


## Who gets a card: online every roster pid (humans and bots), offline you and your bots.
static func squad_pids() -> Array[int]:
	var out: Array[int] = []
	if Net.is_online():
		for pid: int in Net.player_ids():
			out.append(pid)
	else:
		out.append(Net.local_player_id())
		for b: int in GameState.bot_ids:
			if not out.has(b):
				out.append(b)
	return out
