class_name FriendsStrip
extends BoxContainer
## UPDATE 30 (T-398): the compact friends control for the main menu and the Co-op page: a button that says how
## many friends are online ("3 friends online", plus requests and invites waiting) and the cards of the first few
## (friends.json ui.strip_cards). Pressing the button emits `open_requested`; whoever places the strip opens the
## page (the main menu: `strip.open_requested.connect(open_screen.bind(MenuFriends))`). It redraws itself when the
## list changes and never wakes the hub: a profile that never used an online feature just sees "Friends".
##
## FriendsStrip.new() lays the cards beside the button; FriendsStrip.new(true) stacks them under it.

signal open_requested

var max_cards: int = -1   # -1 = friends.json ui.strip_cards
var _button: Button = null
var _cards: BoxContainer = null


func _init(stacked: bool = false) -> void:
	vertical = stacked
	name = "FriendsStrip"
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	_button = MenuKit.button("Friends", func() -> void: open_requested.emit(), 22)
	_button.name = "Open"
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_button)
	_cards = BoxContainer.new()
	_cards.name = "Cards"
	_cards.vertical = vertical
	_cards.add_theme_constant_override("separation", 8)
	add_child(_cards)
	Friends.friends_changed.connect(refresh)
	Friends.status_changed.connect(refresh)
	refresh()


## The button's words for a state: "Friends", "3 friends online", "... · 2 requests · 1 invite". Pure (tests).
static func label_for(registered: bool, online: int, requests: int, invites: int) -> String:
	var parts: PackedStringArray = ["Friends" if not registered else FriendsRules.online_line(online)]
	if requests > 0:
		parts.append("%d request%s" % [requests, "" if requests == 1 else "s"])
	if invites > 0:
		parts.append("%d invite%s" % [invites, "" if invites == 1 else "s"])
	return "  ·  ".join(parts)


func refresh() -> void:
	if _button == null:
		return
	var on: bool = Friends.online_on() and Friends.is_registered()
	_button.text = label_for(on, Friends.online_count(), Friends.incoming.size() if on else 0, Friends.invites.size() if on else 0)
	for c: Node in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	if not on:
		return
	var cap: int = max_cards if max_cards >= 0 else int(FriendsRules.ui_cfg().get("strip_cards", 3))
	var n: int = 0
	for f: Dictionary in Friends.online_friends():
		if n >= cap:
			break
		n += 1
		var card: PlayerCardView = PlayerCardView.new(f["card"], str(f["name"]), PlayerCard.Size.SMALL)
		card.name = "Card_%s" % str(f["code"])
		card.tooltip_text = FriendsRules.presence_text(Friends.presence_of(str(f["code"])))
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		_cards.add_child(card)
