class_name FriendsInviteList
extends VBoxContainer
## UPDATE 30 (T-398): "Invite friends" for the lobby room. One entry point: `content.add_child(FriendsInviteList.new())`.
## It lists the friends who are online and not already in this lobby, each with an Invite button (the friend gets a
## toast in their menus with Join / Dismiss; the invite lapses with the lobby), says so plainly when nobody is
## online, and offers the Friends page (`open_requested`; the lobby screen opens it over itself:
## `list.open_requested.connect(func() -> void: add_child(MenuFriends.new()))`). It redraws itself when the list or
## the presence changes. Outside an open online lobby it shows nothing.

signal open_requested


func _init() -> void:
	name = "FriendsInviteList"
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	Friends.friends_changed.connect(refresh)
	Friends.status_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var lobby: String = Friends.invite_lobby()
	if lobby == "":
		return
	add_child(MenuKit.section("Invite friends"))
	if not Friends.online_on() or not Friends.is_registered():
		add_child(MenuKit.help("Open Friends to get your friend code and add people. Until then, send them this lobby's code."))
	else:
		var shown: int = 0
		for f: Dictionary in Friends.online_friends():
			var code: String = f["code"]
			var p: Dictionary = Friends.presence_of(code)
			if str(p.get("lobby", "")) == lobby:
				continue   # already here
			shown += 1
			var sent: bool = Friends.was_invited(code)
			var row: HBoxContainer = FriendRow.make("InviteRow", f, FriendsRules.presence_text(p), MenuKit.PAPER,
				[["Invited" if sent else "Invite", _invite.bind(code), "Invite", "ui_confirm"]])
			(row.get_node("Invite") as Button).disabled = sent
			add_child(row)
		if shown == 0:
			add_child(MenuKit.help("None of your friends is online right now. Send them this lobby's code instead."))
	var open: Button = MenuKit.button("Friends", func() -> void: open_requested.emit(), 20)
	open.name = "OpenFriends"
	open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(open)


func _invite(code: String) -> void:
	Friends.invite(code)
	refresh.call_deferred()
