class_name MenuScreen
extends Control
## Base for full-screen menu pages: a titled panel with a Back button. Back / Esc / pad B closes it.
## T-397, one layout for every page: the title and its plain line, Back at the right; the violet rule; `header` (rows
## that never scroll); the scrolling `content` (with `side` beside it where a page has one); and a bottom line that
## never scrolls: `footer` at the left (the page's own pinned actions: the lobby room's Ready / Start) and the key
## or pad hints for the device in hand at the right (MenuKit.key_hints: the same on every page).
## T-144: the page comes in with a 0.25 s cross-fade and a 20 px slide over the live menu scene (a darker shade
## behind it), and fades out the same way when it closes.

signal closed

var content: VBoxContainer
var header: VBoxContainer   # T-218: rows that stay put above the scrolling content (Settings' tabs); fill in build_header()
var _title: String = ""
## T-267: one plain line under the title saying what the page is for ("" = none). Set it before _ready.
var subtitle: String = ""
## T-267: a page may keep a panel beside the scrolling list (the Loadout's 3D view of the sidearm): return it from
## build_side(); it stays put while `content` scrolls and rebuilds.
var side: Control = null
## T-267: build() may name the control that takes the focus when the page (re)opens; null = the first focusable.
var focus_target: Control = null
## T-397: actions that stay put under the scrolling list (the one thing to press now). Fill it in build(); rebuild()
## empties it with `content`. A page that puts nothing in it shows only the key hints on that line.
var footer: HBoxContainer
## T-397: the hints on the bottom line ([key, word] pairs of MenuKit.HINT_KEYS). Set before _ready to change them.
var hints: Array = MenuKit.HINTS_DEFAULT
var _scroll: ScrollContainer
var _page_root: Control = null
var _closing: bool = false
var _built_key: String = ""   # T-264: page_key() at the last build
const STICK_SCROLL_PX_S: float = 1100.0   # T-264: the right stick scrolls the page (a long text has nothing to focus)


func _init(title: String = "") -> void:
	_title = title
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	MenuKit.apply_theme(self)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.015, float(MenuKit.menu("shade_alpha", 0.6)))
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var edge: int = int(MenuKit.menu("page_margin", 56))
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, edge)
	add_child(margin)
	MenuKit.keep_centred(margin, float(edge))   # T-100: centred on ultrawide
	var p: PanelContainer = MenuKit.panel()
	var psb: StyleBoxFlat = p.get_theme_stylebox("panel") as StyleBoxFlat   # (panel() makes a box of its own per call)
	if psb != null:   # T-397: more air inside the page, a little darker over the scene, a thinner frame
		psb.set_content_margin_all(float(MenuKit.menu("page_pad", 28)))
		psb.content_margin_top = float(MenuKit.menu("page_pad", 28)) - float(MenuKit.gap("s"))
		psb.content_margin_bottom = float(MenuKit.gap("l"))
		psb.bg_color.a = float(MenuKit.menu("panel_alpha", 0.9))
		psb.set_border_width_all(1)
	margin.add_child(p)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", MenuKit.gap("m"))
	p.add_child(outer)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", MenuKit.gap("xl"))
	outer.add_child(head)
	var t: Label = MenuKit.label(_title, 46, MenuKit.PAPER, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if subtitle != "":   # T-267: the title with its plain line under it
		var tcol: VBoxContainer = VBoxContainer.new()
		tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tcol.add_theme_constant_override("separation", 0)
		head.add_child(tcol)
		tcol.add_child(t)
		var st: Label = MenuKit.para(subtitle, 18, MenuKit.DIM.lightened(0.12))
		st.name = "Subtitle"
		# one line, cut with an ellipsis if it ever does not fit: a wrapping label outside the scroll reports a huge
		# height before it knows its width, and the page (anchored to the screen) then stays taller than the screen
		st.autowrap_mode = TextServer.AUTOWRAP_OFF
		st.clip_text = true
		st.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tcol.add_child(st)
	else:
		head.add_child(t)
	var back: Button = MenuKit.button("Back", close, MenuKit.size("body_large"), "")   # close() plays ui_back
	back.name = "Back"
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.custom_minimum_size = Vector2(float(MenuKit.menu("back_w", 128)), float(MenuKit.menu("back_h", 40)))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # (it was as tall as the title block)
	head.add_child(back)
	var rule: ColorRect = MenuKit.rule(2.0)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(rule)
	header = VBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 6)
	outer.add_child(header)
	build_header()
	header.visible = header.get_child_count() > 0
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	side = build_side()
	if side != null:   # T-267: the list on the left, the page's fixed panel on the right
		var body: HBoxContainer = HBoxContainer.new()
		body.name = "Body"
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", MenuKit.gap("xl"))
		outer.add_child(body)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(scroll)
		body.add_child(side)
	else:
		outer.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	var line: ColorRect = MenuKit.rule(1.0, 1.0, MenuKit.BRASS_DARK)
	line.name = "BottomRule"
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(line)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.name = "Bottom"
	bottom.add_theme_constant_override("separation", MenuKit.gap("xl"))
	outer.add_child(bottom)
	footer = HBoxContainer.new()
	footer.name = "Footer"
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", MenuKit.gap("l"))
	bottom.add_child(footer)
	var keys: Control = MenuKit.key_hints(hints)
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(keys)
	build()
	_built_key = page_key()
	_focus_start.call_deferred()
	_scroll = scroll
	_page_root = margin
	_settle_scroll()
	MenuKit.transition_in.call_deferred(margin)
	MenuMotion.stagger.call_deferred(content)   # T-267: the rows arrive one after another


## A long page (the Muster) opened part-way down: follow_focus scrolled before the layout settled. Once it has,
## start at the top and keep the focused control in view.
func _settle_scroll() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_scroll):
		return
	_scroll.scroll_vertical = 0
	var f: Control = get_viewport().gui_get_focus_owner()
	# T-264: a bare spacer at the foot of a text page (Credits, the Service Record) holds the focus only so a
	# controller has something to stand on: the page opens at its top, and the right stick scrolls it
	if f != null and _scroll.is_ancestor_of(f) and f.get_class() != "Control":
		_scroll.ensure_control_visible(f)


## T-264: the right stick scrolls the page (any connected pad): pages of text have no control to walk down.
func _process(delta: float) -> void:
	if _closing or not is_instance_valid(_scroll) or not is_visible_in_tree():
		return
	var v: float = 0.0
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		pads = [0]
	for dev: int in pads:
		var a: float = Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
		if absf(a) > absf(v):
			v = a
	if absf(v) < 0.25:
		return
	for ch: Node in get_children():
		if ch is MenuScreen:
			return   # a page open over this one scrolls instead
	_scroll.scroll_vertical += int(v * STICK_SCROLL_PX_S * delta)


## Override (T-264): the sub-page shown now ("" = the screen has one page). rebuild() keeps the focused control's
## place only while this stays the same; a new sub-page starts at its first control.
func page_key() -> String:
	return ""


func _focus_start() -> void:
	if has_page_over():   # T-404: a page open over this one keeps the focus (this page's controls are under it)
		focus_target = null
		return
	MenuKit.quiet()
	if is_instance_valid(focus_target) and focus_target.is_inside_tree() and focus_target.focus_mode == Control.FOCUS_ALL:
		focus_target.grab_focus()
	elif not MenuKit.focusables(content).is_empty():
		MenuKit.focus_first(content)
	else:
		MenuKit.focus_first(footer)   # a page whose only controls are its pinned actions
	focus_target = null


## Override: fill `content`.
func build() -> void:
	pass


## Override (T-267): the panel that stays beside the scrolling list, or null for a page without one. Called once,
## before build().
func build_side() -> Control:
	return null


## Override (T-218): fill `header`, the rows above the scroll that never scroll away. Called once, before build().
func build_header() -> void:
	pass


func close() -> void:
	if _closing:
		return
	_closing = true
	AudioDirector.play_2d("ui_back", 0.0, 0.0)
	closed.emit()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_unhandled_input(false)
	if _page_root != null and is_inside_tree() and is_visible_in_tree():
		MenuKit.transition_out(_page_root, queue_free, 1.0, 0.16)
		var sh: Node = get_child(0)
		if sh is ColorRect:
			create_tween().tween_property(sh, "modulate:a", 0.0, 0.16)
	else:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Removes and rebuilds the page content (after a change). `keep_focus` (T-267): the control with the same name as
## the focused one takes the focus again, so a toggle in the middle of a long list does not jump to the top;
## `animate`: the new rows stagger in (a change of step, not a toggle).
## T-264, for every other rebuild (the lobby list refreshes every 5 s, a graphics choice rebuilds the Video tab): when
## build() names no focus_target and the sub-page is the same (page_key), the focus keeps its place in order and the
## scroll stays, so a controller player is not thrown back to the top; focus that sits outside the content (the
## Back button, a tab, a page open over this one) is left where it is.
func rebuild(keep_focus: bool = false, animate: bool = false) -> void:
	var was: String = ""
	var scroll_y: int = _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var idx: int = -1
	var kind: String = ""
	if f != null and content.is_ancestor_of(f):
		idx = MenuKit.focusables(content).find(f)
		kind = f.get_class()
		if keep_focus:
			was = str(content.get_path_to(f))
	# T-397: the focus on a pinned action (Ready, Start) goes back to the action of the same name after the rebuild
	var foot_was: String = str(footer.get_path_to(f)) if f != null and footer.is_ancestor_of(f) else ""
	var outside: bool = f != null and not content.is_ancestor_of(f) and foot_was == ""
	for holder: Node in [content, footer]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	focus_target = null
	build()
	var same_page: bool = page_key() == _built_key
	_built_key = page_key()
	var again: Control = content.get_node_or_null(was) as Control if was != "" else null
	if again == null and foot_was != "" and same_page:
		again = footer.get_node_or_null(foot_was) as Control
		if again != null and not _can_hold_focus(again):
			# T-404: the pinned action went grey (Start, when someone stopped being ready): the focus moves along the
			# pinned row to the next one that can take it, not to the top of the page with the scroll thrown back
			again = _next_in_footer(foot_was)
		if again == null:
			again = _first_in_footer()
	if has_page_over():
		pass   # T-404: a page open over this one (Friends from the lobby room) keeps the focus
	elif again != null and again.focus_mode == Control.FOCUS_ALL:
		MenuKit.quiet()
		again.grab_focus.call_deferred()
		if is_instance_valid(_scroll):
			_scroll.set_deferred("scroll_vertical", scroll_y)
	elif is_instance_valid(focus_target) or animate:
		_focus_start.call_deferred()
	elif outside:
		pass
	elif idx >= 0 and same_page:
		_refocus.call_deferred(idx, kind, scroll_y)
	else:
		_focus_start.call_deferred()
	if animate:
		MenuMotion.stagger.call_deferred(content)


static func _can_hold_focus(c: Control) -> bool:
	return c != null and c.focus_mode == Control.FOCUS_ALL and c.visible and not (c is BaseButton and (c as BaseButton).disabled)


## T-404: the pinned control after the one called `after` (or, when none after it can take the focus, the nearest
## before it) in the rebuilt footer; null when the footer has none.
func _next_in_footer(after: String) -> Control:
	var row: Array[Control] = []
	var at: int = -1
	for c: Node in footer.get_children():
		if c is Control:
			if str(c.name) == after:
				at = row.size()
			row.append(c as Control)
	if at < 0:
		return _first_in_footer()
	for i: int in range(at + 1, row.size()):
		if _can_hold_focus(row[i]):
			return row[i]
	for j: int in range(at - 1, -1, -1):
		if _can_hold_focus(row[j]):
			return row[j]
	return null


func _first_in_footer() -> Control:
	for c: Node in footer.get_children():
		if c is Control and _can_hold_focus(c as Control):
			return c as Control
	return null


## T-404: opens `page` over this one (the Friends page from the lobby room, the Loadout) and, when it closes, gives
## the focus back: to the control that opened it if it is still there, else to the control of the same path after a
## rebuild, else to this page's start. (Nothing did: a controller player was left with no focus at all, and the next
## B closed the lobby.)
func open_over(page: MenuScreen) -> MenuScreen:
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var opener: WeakRef = weakref(f) if f != null and is_ancestor_of(f) else null
	var path: String = str(get_path_to(f)) if opener != null else ""
	add_child(page)
	page.closed.connect(_focus_after_page.bind(opener, path))
	return page


## True while another page is open over this one (its controls are under it: nothing here may take the focus).
func has_page_over() -> bool:
	for ch: Node in get_children():
		if ch is MenuScreen and not (ch as MenuScreen)._closing:
			return true
	return false


## Whether `c` sits in a page open over this one (a closing one fades out for a few frames, its controls still there).
func _in_page_over(c: Node) -> bool:
	for ch: Node in get_children():
		if ch is MenuScreen and ch.is_ancestor_of(c):
			return true
	return false


func _focus_after_page(opener: WeakRef, path: String) -> void:
	# `closed` comes before the page is gone; a rebuild queued by its closing (the Loadout's kit) runs first
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or _closing or has_page_over():
		return
	var f: Control = get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f) and f.is_visible_in_tree() and not _in_page_over(f):
		return   # something here took it already
	var c: Control = opener.get_ref() as Control if opener != null else null
	if c == null or not c.is_inside_tree() or not c.is_visible_in_tree() or not _can_hold_focus(c):
		c = get_node_or_null(path) as Control if path != "" else null
	if c != null and c.is_inside_tree() and c.is_visible_in_tree() and _can_hold_focus(c):
		MenuKit.quiet()
		c.grab_focus()
	else:
		_focus_start()


func _refocus(idx: int, kind: String, scroll_at: int) -> void:
	var list: Array[Control] = MenuKit.focusables(content)
	if list.is_empty() or has_page_over():
		return
	var c: Control = list[mini(idx, list.size() - 1)]
	if c.get_class() != kind:
		_focus_start()
		return
	if is_instance_valid(_scroll):
		_scroll.follow_focus = false   # grab_focus would scroll before the new layout has its sizes
	MenuKit.quiet()
	c.grab_focus()
	if is_instance_valid(_scroll):
		await get_tree().process_frame
		if not is_instance_valid(_scroll):
			return
		_scroll.follow_focus = true
		_scroll.scroll_vertical = scroll_at
		if is_instance_valid(c) and c.is_inside_tree():
			_scroll.ensure_control_visible(c)
