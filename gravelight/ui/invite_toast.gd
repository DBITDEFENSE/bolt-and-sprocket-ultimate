class_name InviteToast
extends CanvasLayer
## UPDATE 30 (T-398): a friend's invite as a toast in the menus: their card, "invited you to <map>", Join and
## Dismiss. One entry point: `add_child(InviteToast.new())` in a menu's root. It sits on its own layer above the
## pages, shows one invite at a time (the next one after it), goes by itself after friends.json ui.toast_s (the
## invite then waits in the Friends page until it lapses with its lobby), and NEVER shows over a match in play:
## outside the menus it stays hidden and the invite waits in the list. Join uses the existing join-by-code path
## (Friends.accept_invite -> Lobbies.join; the menu opens the lobby screen on Friends.join_started).
## A controller answers an invite in the Friends page (the strip says "1 invite"): the toast does not take the focus.
## T-404 (review B): it may still show in a lobby, but Join there asks first (FriendsJoinConfirm: leaving the lobby,
## and closing it for the squad when this player hosts, is never silent). Stay keeps the lobby and the invite.

const LAYER: int = 20

## The invite on screen ({} = none).
var current: Dictionary = {}
var _queue: Array = []
var _left: float = 0.0
var _root: Control = null


func _init() -> void:
	name = "InviteToast"
	layer = LAYER


func _ready() -> void:
	Friends.invite_received.connect(_on_invite)
	Friends.friends_changed.connect(_on_changed)
	if not Friends.invites.is_empty():
		_on_invite(Friends.invites[Friends.invites.size() - 1])   # back in the menus with an invite still waiting


## Whether a toast may show now: only in the menus, never over a match (in a lobby it may: Join then asks first).
static func may_show() -> bool:
	return GameState.phase == GameState.Phase.MENU and not Net.in_match


func _on_invite(inv: Dictionary) -> void:
	if inv.is_empty():
		return
	_queue.append(inv)
	if current.is_empty():
		_next()


static func _is_live(inv: Dictionary) -> bool:
	for iv: Dictionary in Friends.invites:
		if iv["code"] == inv.get("code", "") and iv["lobby"] == inv.get("lobby", ""):
			return true
	return false


## An invite that lapsed or was answered elsewhere goes from the toast too.
func _on_changed() -> void:
	_queue = _queue.filter(_is_live)
	if not current.is_empty() and not _is_live(current):
		_next()


## The next waiting invite, if a toast may show (in a match nothing shows: the invites wait in Friends.invites).
func _next() -> void:
	_hide()
	while not _queue.is_empty():
		var inv: Dictionary = _queue.pop_front()
		if may_show():
			_show(inv)
			return


func _hide() -> void:
	current = {}
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null


func _show(inv: Dictionary) -> void:
	current = inv
	_left = float(FriendsRules.ui_cfg().get("toast_s", 20))
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuKit.apply_theme(_root)
	add_child(_root)
	var panel: PanelContainer = MenuKit.panel()
	panel.name = "Toast"
	_root.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(MenuKit.label("Invite", 18, MenuKit.GOLD))
	var card: PlayerCardView = PlayerCardView.new(inv.get("card", PlayerIdentity.default_identity()), str(inv.get("name", "Player")), PlayerCard.Size.SMALL)
	card.name = "Card"
	v.add_child(card)
	var where: String = LobbyService.map_name(str(inv.get("map", ""))) if str(inv.get("map", "")) != "" else "their lobby"
	var line: Label = MenuKit.label("%s invited you to %s" % [str(inv.get("name", "A friend")), where], 20, MenuKit.PAPER)
	line.name = "Line"
	line.custom_minimum_size.x = 360
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	var h: HBoxContainer = HBoxContainer.new()
	h.name = "Buttons"
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var join: Button = MenuKit.button("Join", _join, 20, "ui_confirm")
	join.name = "Join"
	join.focus_mode = Control.FOCUS_NONE
	h.add_child(join)
	var no: Button = MenuKit.button("Dismiss", _dismiss, 20, "ui_back")
	no.name = "Dismiss"
	no.focus_mode = Control.FOCUS_NONE
	h.add_child(no)
	# top right, growing left and down from the corner
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.offset_right = -24.0
	panel.offset_left = -24.0
	panel.offset_top = 24.0
	panel.offset_bottom = 24.0


func _process(delta: float) -> void:
	if current.is_empty():
		return
	if not may_show():
		_hide()
		return
	_left -= delta
	if _left <= 0.0:
		_next()


func _join() -> void:
	var inv: Dictionary = current
	_queue.clear()
	_hide()
	FriendsJoinConfirm.join_or_ask(self, str(inv.get("name", "your friend")), Friends.accept_invite.bind(inv))


func _dismiss() -> void:
	var inv: Dictionary = current
	Friends.dismiss_invite(inv)
	if not current.is_empty():
		_next()
