class_name FriendsJoinConfirm
extends CanvasLayer
## T-404 (review B): Join on an invite toast, or on a friend or an invite in the Friends page, while this player is in
## a lobby (or on the way into one) used to leave it without a word: Lobbies.join() leaves first, and a host's leave
## closes the lobby for the whole squad. Now it asks first: "Leave your lobby and join <name>?", with "Your squad's
## lobby closes." under it for a host, and Join / Stay. Stay has the focus, and B (Esc) is Stay.
##
## The menus had no confirm of their own to reuse here (the Friends page's "sure?" rows replace a row's buttons, and
## a toast has no row), so this is a small one from MenuKit's pieces: a shade over everything, one panel, two buttons,
## on its own layer above the toast. The focus stays on its two buttons while it is up, and goes back to where it
## was when Stay is pressed.
##
## One entry point: FriendsJoinConfirm.join_or_ask(parent, name, on_join): joins at once (on_join.call()) when there
## is no lobby to leave, else puts the question up as a child of `parent` and returns it.

const LAYER: int = 30

var who: String = ""
var on_join: Callable = Callable()
var _back_to: WeakRef = null
var _root: Control = null


static func must_ask() -> bool:
	if Lobbies.state in [LobbyService.State.CREATING, LobbyService.State.JOINING, LobbyService.State.IN_LOBBY, LobbyService.State.IN_MATCH]:
		return true
	return Net.is_online()   # a Local Network (LAN) lobby counts too


## Whether leaving now closes the lobby for the others (this player hosts it).
static func hosting() -> bool:
	return Net.is_host() and Net.is_online()


static func question(name_text: String) -> String:
	return "Leave your lobby and join %s?" % name_text


## Join now, or ask first when that would leave a lobby. Returns the question when it asked, null when it joined.
static func join_or_ask(parent: Node, name_text: String, join: Callable) -> FriendsJoinConfirm:
	if not must_ask():
		join.call()
		return null
	var c: FriendsJoinConfirm = FriendsJoinConfirm.new()
	c.who = name_text
	c.on_join = join
	parent.add_child(c)
	return c


func _init() -> void:
	name = "JoinConfirm"
	layer = LAYER


func _ready() -> void:
	var f: Control = get_viewport().gui_get_focus_owner()
	_back_to = weakref(f) if f != null else null
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under it takes a click while it asks
	MenuKit.apply_theme(_root)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.015, float(MenuKit.menu("shade_alpha", 0.6)))
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var panel: PanelContainer = MenuKit.panel()
	panel.name = "Panel"
	centre.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", MenuKit.gap("m"))
	panel.add_child(v)
	var line: Label = MenuKit.text("subheading", question(who), MenuKit.PAPER)
	line.name = "Line"
	line.custom_minimum_size.x = 420
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	if hosting():
		var sub: Label = MenuKit.text("body_large", "Your squad's lobby closes.", MenuKit.GOLD)
		sub.name = "Hosting"
		v.add_child(sub)
	var h: HBoxContainer = HBoxContainer.new()
	h.name = "Buttons"
	h.add_theme_constant_override("separation", MenuKit.gap("l"))
	v.add_child(h)
	var join: Button = MenuKit.button("Join", _on_join, MenuKit.size("button"), "ui_confirm")
	join.name = "Join"
	h.add_child(join)
	var stay: Button = MenuKit.button("Stay", stay_here, MenuKit.size("button"), "ui_back")
	stay.name = "Stay"
	h.add_child(stay)
	# the focus stays on these two while the question is up (the page under it is still in the same viewport)
	for b: Button in [join, stay]:
		var other: Button = stay if b == join else join
		for side: String in ["focus_neighbor_left", "focus_neighbor_right", "focus_next", "focus_previous"]:
			b.set(side, b.get_path_to(other))
		for side2: String in ["focus_neighbor_top", "focus_neighbor_bottom"]:
			b.set(side2, b.get_path_to(b))
	MenuKit.quiet()
	stay.grab_focus()


## B / Esc is Stay, and it goes no further (the lobby page under it would leave the lobby on B).
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		stay_here()


func stay_here() -> void:
	if is_queued_for_deletion():
		return
	var back: Control = _back_to.get_ref() as Control if _back_to != null else null
	queue_free()
	if back != null and back.is_inside_tree() and back.is_visible_in_tree() and back.focus_mode == Control.FOCUS_ALL:
		MenuKit.quiet()
		back.grab_focus()


func _on_join() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	if Lobbies.state == LobbyService.State.IDLE and Net.is_online():
		Net.leave("")   # a LAN lobby: Lobbies.join() would not leave it by itself
	if on_join.is_valid():
		on_join.call()
