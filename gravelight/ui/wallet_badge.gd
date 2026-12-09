class_name WalletBadge
extends HBoxContainer
## UPDATE 30 (T-399, docs/STORE.md): the wallet's balance as one small control ("Coupons  1,240") for a header: the
## Store page carries one, and the lead places one in the main menu. Built from MenuKit's pieces only (no styling of
## its own, so the menus' looking pass restyles it with everything else). It follows the wallet by itself: it asks the
## StoreBackend for the balance every frame (a dictionary read) and rewrites its text only when the number changes.
##   WalletBadge.new()        a label
##   WalletBadge.new(true)    a button that emits `pressed` (the main menu opens the Store from it)

signal pressed

var as_button: bool = false
var shown: int = -1
var _text: Label = null
var _button: Button = null


func _init(button: bool = false) -> void:
	as_button = button
	name = "WalletBadge"
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	if as_button:
		_button = MenuKit.button("", func() -> void: pressed.emit(), 20)
		_button.name = "Open"
		_button.tooltip_text = str(StoreCatalog.currency().get("line", ""))
		add_child(_button)
	else:
		_text = MenuKit.label("", 20, MenuKit.GOLD)
		_text.name = "Amount"
		_text.tooltip_text = str(StoreCatalog.currency().get("line", ""))
		_text.mouse_filter = Control.MOUSE_FILTER_STOP   # so the tooltip shows
		add_child(_text)
	refresh()   # the first read of the wallet also works out the one-time gift by rank


func _process(_delta: float) -> void:
	if StoreBackend.current().wallet() != shown:
		refresh()


## The badge's words: "Coupons  1,240".
static func text_for(amount: int) -> String:
	return "%s  %s" % [str(StoreCatalog.currency().get("name", "Coupons")), StoreCatalog.thousands(amount)]


func refresh() -> void:
	shown = StoreBackend.current().wallet()   # through the seam: a server-backed wallet shows here too
	var t: String = text_for(shown)
	if _button != null:
		_button.text = t
	if _text != null:
		_text.text = t
