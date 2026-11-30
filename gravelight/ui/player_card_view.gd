class_name PlayerCardView
extends TextureRect
## UPDATE 22 section 2 (T-301): a Player Card as a Control (the lobby rows, the editor's preview, the exfil end
## card). It only shows PlayerCard's cached textures: set_card() once, and an animated background steps through its
## cached frames while the view is visible (never while hidden, and a still card does no work at all).

var identity: Dictionary = {}
var display_name: String = ""
var card_size: int = PlayerCard.Size.MEDIUM
var _t: float = 0.0
var _frame: int = -1


func _init(id: Dictionary = {}, nm: String = "", size_kind: int = PlayerCard.Size.MEDIUM) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not id.is_empty():
		set_card(id, nm, size_kind)


## Shows the card for `id` + `nm` at a PlayerCard.Size (its pixel size is the minimum size).
func set_card(id: Dictionary, nm: String, size_kind: int = PlayerCard.Size.MEDIUM) -> void:
	identity = id
	display_name = nm
	card_size = size_kind
	custom_minimum_size = Vector2(PlayerCard.size_px(size_kind))
	_frame = -1
	_t = 0.0
	_show(0)
	set_process(PlayerCard.is_animated(identity))


func _show(f: int) -> void:
	if f == _frame:
		return
	_frame = f
	texture = PlayerCard.texture(identity, display_name, card_size, f)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_show(PlayerCard.frame_at(identity, _t))
