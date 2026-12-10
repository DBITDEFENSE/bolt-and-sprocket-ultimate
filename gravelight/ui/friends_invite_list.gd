class_name FriendsInviteList
extends VBoxContainer
## UPDATE 30 (T-398): "Invite friends" for the lobby room. One entry point: `content.add_child(FriendsInviteList.new())`.
## It lists the friends who are online and not already in this lobby, each with an Invite button (the friend gets a
## toast in their menus with Join / Dismiss; the invite lapses with the lobby), says so plainly when nobody is
## online, and offers the Friends page (`open_requested`; the lobby screen opens it over itself:
## `list.open_requested.connect(func() -> void: open_over(MenuFriends.new()))`). It redraws itself when the list or
## the presence changes. Outside an open online lobby it shows nothing.
## T-404 (review D1): it redraws only when what it shows changed (it rebuilt every row after every heartbeat, and a
## controller player's focus went with the old rows: the next B left the lobby), and when it does it gives the
## focus back to the same button of the same friend's row, else the nearest row, else the Friends button.

signal open_requested

var _shown: String = "-"   # what the rows show, as one string (the last redraw)


func _init() -> void:
	name = "FriendsInviteList"
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	Friends.friends_changed.connect(refresh)
	Friends.status_changed.connect(refresh)
	Friends.notice.connect(_on_notice)   # an invite's answer (it reads "Invited" only once the service took it)
	refresh()


func _on_notice(_text: String, _good: bool) -> void:
	refresh()


## What the list would show now, as one string: the lobby, whether the rows can be offered, and each row's friend,
## name, line and button.
func _what() -> String:
	var lobby: String = Friends.invite_lobby()
	if lobby == "":
		return ""
	var parts: Array = [lobby, Friends.online_on() and Friends.is_registered()]
	if Friends.online_on() and Friends.is_registered():
		for f: Dictionary in Friends.online_friends():
			var code: String = f["code"]
			var p: Dictionary = Friends.presence_of(code)
			if str(p.get("lobby", "")) == lobby:
				continue
			parts.append([code, str(f["name"]), JSON.stringify(f.get("card", {})), FriendsRules.presence_text(p), Friends.was_invited(code)])
	return JSON.stringify(parts)


func refresh() -> void:
	var what: String = _what()
	if what == _shown:
		return
	_shown = what
	# where the focus is, to give it back after the rows are made again
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had: bool = f != null and is_ancestor_of(f)
	var row_name: String = ""
	var btn_name: String = ""
	var row_at: int = -1
	if had:
		var row: Node = f
		while row != null and row.get_parent() != self:
			row = row.get_parent()
		if row != null:
			row_name = str(row.name)
			btn_name = str(f.name)
			row_at = row.get_index()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_build()
	if had:
		_give_focus_back(row_name, btn_name, row_at)


func _build() -> void:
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


## The same button of the same row; else that button on the nearest row (the one now at the old place, then the
## ones round it); else the Friends button.
func _give_focus_back(row_name: String, btn_name: String, row_at: int) -> void:
	var want: Control = null
	var same: Node = get_node_or_null(row_name) if row_name != "" else null
	if same != null:
		want = _usable(same.get_node_or_null(btn_name) as Control)
	if want == null and row_at >= 0 and btn_name != "OpenFriends":
		var n: int = get_child_count()
		for d: int in n:
			for i: int in [row_at + d, row_at - d - 1]:
				if i >= 0 and i < n and str(get_child(i).name).begins_with("InviteRow_"):
					want = _usable(get_child(i).get_node_or_null(btn_name) as Control)
					if want != null:
						break
			if want != null:
				break
	if want == null:
		want = _usable(get_node_or_null("OpenFriends") as Control)
	if want != null:
		MenuKit.quiet()
		want.grab_focus()


static func _usable(c: Control) -> Control:
	if c == null or c.focus_mode != Control.FOCUS_ALL or (c is BaseButton and (c as BaseButton).disabled):
		return null
	return c


func _invite(code: String) -> void:
	Friends.invite(code)
