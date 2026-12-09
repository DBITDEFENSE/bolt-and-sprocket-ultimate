class_name FriendRow
extends RefCounted
## UPDATE 30 (T-398): one line of a friends list, the same in the Friends page, the lobby's Invite list and the
## main menu's strip: the player's card (PlayerCard SMALL), one or two lines of text, then the line's buttons. Built
## only from MenuKit's pieces, so it follows whatever the menus look like.

## person: {code, name, card} (FriendsRules.clean_person). `buttons`: [[label, Callable, node name, sound]...].
## The row's node name is "<prefix>_<code>", its buttons keep their node names (the smoke presses them by path).
static func make(prefix: String, person: Dictionary, line: String, line_color: Color, buttons: Array, second: String = "") -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "%s_%s" % [prefix, str(person.get("code", ""))]
	row.add_theme_constant_override("separation", 14)
	var card: PlayerCardView = PlayerCardView.new(person.get("card", PlayerIdentity.default_identity()), str(person.get("name", "Player")),
		PlayerCard.Size.SMALL)
	card.name = "Card"
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(card)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "Text"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var l: Label = MenuKit.label(line, 20, line_color)
	l.name = "Line"
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(l)
	if second != "":
		var l2: Label = MenuKit.label(second, 16, MenuKit.DIM)
		l2.name = "Second"
		l2.clip_text = true
		l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(l2)
	for b: Variant in buttons:
		var spec: Array = b
		var btn: Button = MenuKit.button(str(spec[0]), spec[1] as Callable, 18, str(spec[3]) if spec.size() > 3 else "ui_click")
		btn.name = str(spec[2])
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.custom_minimum_size.x = 96
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(btn)
	return row


## A recent-squadmate entry (LobbyRules.mate_entry) as a person row: its name through the name filter, its card
## through the sanitizer.
static func person_of_mate(entry: Dictionary) -> Dictionary:
	var card: Variant = entry.get("card", {})
	var id: Dictionary = PlayerIdentity.sanitize({"tag": entry.get("tag", ""), "card": card if card is Dictionary else {}})
	return {"code": FriendsRules.clean_code(entry.get("code", "")), "name": PlayerIdentity.clean_name(str(entry.get("name", ""))),
		"card": id if not id.is_empty() else PlayerIdentity.default_identity()}
