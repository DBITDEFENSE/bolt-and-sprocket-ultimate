class_name TuningPanel
extends CanvasLayer
## UPDATE 25 section 8 (T-357): the live tuning panel. F1 (the `tuning_panel` action) opens it over the running game
## (it does not pause: the point is to feel a change while moving), `tuning_ab` (F2, held) flips to preset B while
## held. Everything is data driven: a slider for every row of the feel files' `schema` (GLFeel.schema_paths /
## describe), grouped by GLFeel.sections(); a per-weapon tab built from the held gun's own keys; the layer
## switches (gunfeel.json layers.<name>.on); presets (pick, save as, delete, reset, copy as JSON); A/B; readouts.
## The numbers of the panel itself (size, ranges, readout rate) are gunfeel.json `panel`.
##
## Input: the panel never captures what the game needs. Opened, it frees the cursor (movement keys stay live, the
## gun and the other actions are blocked only while the cursor is free so a click on a slider is not a shot).
## "Mouse to the game" (or a click in the world) pins the panel: it stays drawn, the mouse is the game's again, and
## the cursor key (F3) held frees it. F1 or Esc closes. All widgets are mouse-only (no keyboard focus), except the
## name box and the JSON box: while one has the focus the game's input is blocked, so typing does not walk.
##
## The gate is GLFeel.panel_allowed(): a dev run or the `tuning_panel` setting offline; online only in a private
## lobby with cheats on. A match in which a value was changed here is a practice match (ProfileSave.mark_practice)
## and shows the TUNING tag.

const GROUP: StringName = &"tuning_panel"
const SOURCE: StringName = &"tuning_panel"
const TAB_WEAPON: String = "weapon"
const TAB_LAYERS: String = "layers"
const TAB_PRESETS: String = "presets"

## True once a value was changed by hand in this run (the match is a practice match until the values are back).
static var edited: bool = false

var _open: bool = false
var _built: bool = false
var _root: Control
var _panel: PanelContainer
var _title: Label
var _readout: Label
var _springs: Label
var _tabs_row: HFlowContainer
var _scroll: ScrollContainer
var _pages: Dictionary = {}          # tab id -> VBoxContainer
var _tab_buttons: Dictionary = {}    # tab id -> Button
var _tab: String = ""
var _rows: Dictionary = {}           # path -> {slider, value, name, reset, lo, hi, step, is_int}
var _syncing: bool = false
var _basis: String = ""              # the preset "reset" returns to
var _weapon_key: String = ""
var _weapon_paths: PackedStringArray = []
var _weapon_head: Label
var _layer_checks: Dictionary = {}   # layer name -> CheckButton
var _preset_pick: OptionButton
var _preset_names: PackedStringArray = []
var _ab_a: OptionButton
var _ab_b: OptionButton
var _name_edit: LineEdit
var _json_box: TextEdit
var _pin_button: Button
var _delete_button: Button
var _status: Label
var _tag: Label
var _pinned: bool = false
var _cursor_held: bool = false
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _blocked_input: bool = false
var _dts: Array = []                 # [time_s, dt_s] over the last frame_window_s
var _clock: float = 0.0
var _avg_ms: float = 0.0
var _worst_ms: float = 0.0
var _readout_t: float = 0.0
var _ab_on: bool = false
var _ab_saved: Dictionary = {}
var _ab_label: String = ""
var _ui_scale: float = 1.0


func _init() -> void:
	layer = 26   # over the cards (25), under the pause page (30) and the game-over screens (40)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)


static func attach(map: Node) -> void:
	if map != null:
		map.add_child(TuningPanel.new())


static func panel_cfg() -> Dictionary:
	return (GLData.table("gunfeel") as Dictionary).get("panel", {})


func _ready() -> void:
	GLFeel.changed.connect(_on_feel_changed)
	_build_tag()
	_basis = GLFeel.current()


func _exit_tree() -> void:
	if _ab_on:
		ab_flip(false)
	_release_player()
	if _blocked_input:
		GameState.input_blocked = false
		_blocked_input = false


# ================================================================== the gate, open / close

func is_open() -> bool:
	return _open


## F1: open when the gate allows it, close when it is open.
func toggle() -> bool:
	if _open:
		close()
		return false
	return open()


func open() -> bool:
	if _open:
		return true
	if not GLFeel.panel_allowed():
		return false
	if not _built:
		_build()
	_open = true
	_root.visible = true
	_prev_mouse = Input.mouse_mode
	_pinned = false
	_cursor_held = false
	_apply_mouse()
	_layout()
	_refresh_all()
	return true


func close() -> void:
	if not _open:
		return
	_open = false
	if _root != null:
		_root.visible = false
	if _blocked_input:
		GameState.input_blocked = false
		_blocked_input = false
	_release_player()
	Input.mouse_mode = _prev_mouse


func _input(event: InputEvent) -> void:
	if InputMap.has_action(&"tuning_panel") and event.is_action_pressed(&"tuning_panel", false, true):
		if GLFeel.panel_allowed():
			toggle()
			get_viewport().set_input_as_handled()
		elif _open:
			close()
		return
	if InputMap.has_action(&"tuning_ab") and event.is_action(&"tuning_ab") and not event.is_echo():
		ab_flip(event.is_pressed())
		return
	if not _open or not (event is InputEventKey):
		return
	var k: InputEventKey = event as InputEventKey
	if k.echo:
		return
	if k.physical_keycode == OS.find_keycode_from_string(str(panel_cfg().get("cursor_key", "F3"))) \
			or k.keycode == OS.find_keycode_from_string(str(panel_cfg().get("cursor_key", "F3"))):
		_cursor_held = k.pressed
		_apply_mouse()
		get_viewport().set_input_as_handled()
	elif k.pressed and k.keycode == KEY_ESCAPE:
		if _name_edit != null and _name_edit.has_focus():
			_name_edit.release_focus()
		elif _json_box != null and _json_box.has_focus():
			_json_box.release_focus()
		else:
			close()
		get_viewport().set_input_as_handled()


func _apply_mouse() -> void:
	if not _open:
		return
	var free: bool = (not _pinned) or _cursor_held
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED
	if _pin_button != null:
		_pin_button.text = "Mouse to the game  (hold %s for the panel)" % str(panel_cfg().get("cursor_key", "F3")) if not _pinned \
			else "Panel mouse on"


func _local_player() -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_local and not p.is_bot:
			return p
	return null


func _release_player() -> void:
	var p: Player = _local_player()
	if p != null:
		p.set_fire_block(SOURCE, false)
		p.set_action_block(SOURCE, false)


# ================================================================== the A/B flip

## Hold F2: preset B plays; let go: back to A with the unsaved edits intact (kept as a set while B shows).
func ab_flip(on: bool) -> void:
	if on == _ab_on:
		return
	if on:
		if not GLFeel.panel_allowed():
			return
		_ab_saved = GLFeel.diff()
		_ab_label = GLFeel.current()
		_ab_on = true
		GLFeel.hold_b(true)
	else:
		_ab_on = false
		GLFeel.hold_b(false)
		GLFeel.apply_set(_ab_saved, _ab_label)
	_refresh_all()


func ab_active() -> bool:
	return _ab_on


# ================================================================== frame loop

func _process(delta: float) -> void:
	_clock += delta
	_tag.offset_top = WeaponBar.clear_y(26.0)   # literal-ok: the tag's own top (T-356: under the weapon bar): under the weapon bar
	_dts.append([_clock, delta])
	var window: float = float(panel_cfg().get("frame_window_s", 1.0))
	while not _dts.is_empty() and _clock - float((_dts[0] as Array)[0]) > window:
		_dts.pop_front()
	_readout_t += delta
	var period: float = 1.0 / maxf(0.5, float(panel_cfg().get("readout_hz", 4.0)))
	if _readout_t >= period:
		_readout_t = 0.0
		_tick_readouts()
	if _root != null:
		_root.visible = _open and not get_tree().paused
	if _open:
		_open_tick()


func _open_tick() -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var want_free: bool = (not _pinned) or _cursor_held
	if want_free and captured:
		if _cursor_held:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_pinned = true   # the player clicked back into the game: the panel stays, the mouse is the game's
			_apply_mouse()
		captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var p: Player = _local_player()
	if p != null:
		p.set_fire_block(SOURCE, not captured)
		p.set_action_block(SOURCE, not captured)


func _tick_readouts() -> void:
	var sum: float = 0.0
	var worst: float = 0.0
	for e: Variant in _dts:
		var dt: float = float((e as Array)[1])
		sum += dt
		worst = maxf(worst, dt)
	_avg_ms = (sum / float(_dts.size()) * 1000.0) if not _dts.is_empty() else 0.0
	_worst_ms = worst * 1000.0
	if not _open or _readout == null:
		return
	_readout.text = readout_text()
	_springs.text = springs_text()
	var key: String = _current_weapon_key()
	if key != _weapon_key:
		_rebuild_weapon_page()
	_refresh_marks()


## "speed 4.80 m/s   stamina 3.2 / 4.0 s   frame 16.7 ms avg, 21.0 worst"
func readout_text() -> String:
	var p: Player = _local_player()
	var speed: float = p.horizontal_speed() if p != null else 0.0
	var st: float = p.stamina_seconds() if p != null else 0.0
	var st_max: float = p.stamina_max() if p != null else 0.0
	return "speed %.2f m/s   stamina %.1f / %.1f s\nframe %.1f ms avg, %.1f ms worst (last %.0f s)" % [speed, st, st_max, _avg_ms, _worst_ms,
		float(panel_cfg().get("frame_window_s", 1.0))]


## The gun's spring states: WeaponHolder.feel_readout() -> Dictionary when it exists (T-353), else a note.
func springs_text() -> String:
	var p: Player = _local_player()
	if p == null or p.weapons == null or not p.weapons.has_method(&"feel_readout"):
		return "gun springs: no readout yet (WeaponHolder.feel_readout)"
	var d: Dictionary = p.weapons.call(&"feel_readout")
	var parts: PackedStringArray = []
	for k: Variant in d.keys():
		var v: Variant = d[k]
		parts.append("%s %s" % [str(k), ("%.3f" % float(v)) if (v is float or v is int) else str(v)])
	return "gun: " + "   ".join(parts)


func frame_ms() -> Vector2:
	return Vector2(_avg_ms, _worst_ms)


# ================================================================== building the panel

func _build_tag() -> void:
	_tag = Label.new()
	_tag.text = "TUNING (practice: no progress)"
	_tag.add_theme_font_size_override("font_size", 15)
	_tag.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35, 0.9))
	_tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tag.add_theme_constant_override("outline_size", 4)
	_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.offset_top = 26.0
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.visible = false
	_tag.name = "TuningTag"
	add_child(_tag)


func tag_visible() -> bool:
	return _tag != null and _tag.visible


func refresh_tag() -> void:
	if _tag != null:
		_tag.visible = GLFeel.deviates()


func _build() -> void:
	_built = true
	_root = Control.new()
	_root.name = "TuningRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuKit.apply_theme(_root)
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.name = "TuningBox"
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.06, 0.9)
	sb.border_color = MenuKit.BRASS_DARK
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	# header
	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)
	_title = MenuKit.label("TUNING", 20, MenuKit.GOLD, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	var x: Button = _button("Close", close, 16)
	head.add_child(x)
	_readout = MenuKit.label("", 15, MenuKit.PAPER)
	_readout.add_theme_font_override("font", MenuKit.mono_font())
	col.add_child(_readout)
	_springs = MenuKit.label("", 14, MenuKit.DIM)
	_springs.add_theme_font_override("font", MenuKit.mono_font())
	_springs.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	col.add_child(_springs)
	_pin_button = _button("", _toggle_pin, 15)
	col.add_child(_pin_button)
	_tabs_row = HFlowContainer.new()
	_tabs_row.add_theme_constant_override("h_separation", 4)
	_tabs_row.add_theme_constant_override("v_separation", 4)
	col.add_child(_tabs_row)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var pages: VBoxContainer = VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 0)
	_scroll.add_child(pages)
	_status = MenuKit.label("", 14, MenuKit.VIOLET)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	# one page per section that has rows, then the fixed tabs
	var by_section: Dictionary = {}
	for path: String in GLFeel.schema_paths():
		var sec: String = str(GLFeel.describe(path).get("section", "misc"))
		if not by_section.has(sec):
			by_section[sec] = []
		(by_section[sec] as Array).append(path)
	for sec2: String in GLFeel.sections():
		if not by_section.has(sec2):
			continue
		var page: VBoxContainer = _new_page(pages, sec2)
		for path2: Variant in by_section[sec2]:
			var d: Dictionary = GLFeel.describe(str(path2))
			_add_slider_row(page, str(path2), str(d.get("label", str(path2))), float(d.get("min", 0.0)), float(d.get("max", 1.0)),
				float(d.get("step", 0.01)), GLFeel.base_value(str(path2), 0.0) is int and float(d.get("step", 0.01)) >= 1.0)
	var wp: VBoxContainer = _new_page(pages, TAB_WEAPON, "Weapon")
	_weapon_head = MenuKit.label("", 15, MenuKit.GOLD)
	_weapon_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wp.add_child(_weapon_head)
	_build_layers_page(_new_page(pages, TAB_LAYERS, "Layers"))
	_build_presets_page(_new_page(pages, TAB_PRESETS, "Presets"))
	var first: String = ""
	for id: Variant in _pages.keys():
		first = str(id)
		break
	_show_tab(first)
	get_viewport().size_changed.connect(_layout)
	_rebuild_weapon_page()


func _new_page(parent: Control, id: String, label_text: String = "") -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.name = "Page_" + id
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 2)
	page.visible = false
	parent.add_child(page)
	_pages[id] = page
	var b: Button = _button(label_text if label_text != "" else id.capitalize(), _show_tab.bind(id), 15)
	b.toggle_mode = true
	b.name = "Tab_" + id
	_tabs_row.add_child(b)
	_tab_buttons[id] = b
	return page


func _button(text_str: String, cb: Callable, size: int = 16) -> Button:
	var b: Button = MenuKit.button(text_str, cb, size, "ui_click")
	b.focus_mode = Control.FOCUS_NONE   # mouse only: Space (jump) must not press a focused button
	b.custom_minimum_size = Vector2(0, float(MenuKit.px(size)) * 1.5)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


func _layout() -> void:
	if _panel == null:
		return
	var cfg: Dictionary = panel_cfg()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_ui_scale = clampf(float(MenuKit.size("body")) / float(cfg.get("ui_scale_ref_px", 18.0)), 1.0, float(cfg.get("ui_scale_max", 1.6)))
	var w: float = minf(float(cfg.get("width_px", 440.0)) * _ui_scale, vp.x * float(cfg.get("width_max_frac", 0.5)))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	var edge: float = float(cfg.get("edge_margin_px", 8.0))
	_panel.offset_left = -w - edge
	_panel.offset_right = -edge
	_panel.offset_top = float(cfg.get("top_margin", 56.0))
	_panel.offset_bottom = -float(cfg.get("bottom_margin", 24.0))


func _show_tab(id: String) -> void:
	_tab = id
	for k: Variant in _pages.keys():
		(_pages[k] as Control).visible = (str(k) == id)
		(_tab_buttons[k] as Button).set_pressed_no_signal(str(k) == id)
	if id == TAB_WEAPON:
		_rebuild_weapon_page()
	_scroll.scroll_vertical = 0


func tab() -> String:
	return _tab


## Scrolls the open page to its end (the weapon tab's recoil block is its last group; the capture tool uses it).
func scroll_to_end() -> void:
	if _scroll != null:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func tabs() -> PackedStringArray:
	return PackedStringArray(_pages.keys())


func show_tab(id: String) -> void:
	if not _built:
		_build()
	if _pages.has(id):
		_show_tab(id)


func _toggle_pin() -> void:
	_pinned = not _pinned
	_apply_mouse()


# ---------------------------------------------------------------- slider rows

func _decimals(step: float) -> int:
	if step >= 1.0:
		return 0
	return clampi(int(ceil(-log(step) / log(10.0) - 0.0001)), 1, 4)


func _fmt(v: float, step: float) -> String:
	return ("%." + str(_decimals(step)) + "f") % v


## One slider: the name and value on a line, the slider under it, a reset button that shows only on a changed value.
func _add_slider_row(parent: Control, path: String, label_text: String, lo: float, hi: float, step: float, is_int: bool, dflt: float = NAN, seed_v: Variant = null) -> void:
	var fallback: float = lo if is_nan(dflt) else dflt   # a key the row does not hold yet shows what the gun resolves
	var live: float = GLFeel.f(path, fallback)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.name = "Row_" + path.replace(".", "_")
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	var nm: Label = MenuKit.label(label_text, 15, MenuKit.PAPER)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.tooltip_text = path
	nm.mouse_filter = Control.MOUSE_FILTER_STOP
	head.add_child(nm)
	var val: Label = MenuKit.label(_fmt(live, step), 15, MenuKit.GOLD)
	val.add_theme_font_override("font", MenuKit.mono_font())
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size = Vector2(float(MenuKit.px(15)) * 5.0, 0)
	head.add_child(val)
	var reset: Button = _button("reset", _reset_row.bind(path), 13)
	reset.visible = false
	head.add_child(reset)
	var s: HSlider = MenuKit.slider(lo, hi, step, clampf(live, lo, hi), _on_slider.bind(path, is_int))
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(0, 22)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.name = "Slider"
	box.add_child(s)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	parent.add_child(box)
	_rows[path] = {"slider": s, "value": val, "name": nm, "reset": reset, "lo": lo, "hi": hi, "step": step, "is_int": is_int, "label": label_text,
		"dflt": fallback, "seed": seed_v}


func _on_slider(v: float, path: String, is_int: bool) -> void:
	if _syncing:
		return
	_ensure_parent(path)
	var val: Variant = int(roundf(v)) if is_int else v
	if GLFeel.set_live(path, val):
		_mark_edited()
	_sync_row(path)
	_refresh_marks()


## Makes the place a write goes to exist, through GLFeel.set_live so that reset takes it away again: the row's `feel` /
## `recoil` block when the gun has none, and the whole pose array when only a class default holds it (`seed`).
func _ensure_parent(path: String) -> void:
	var segs: PackedStringArray = path.split(".")
	var seed_v: Variant = (_rows[path] as Dictionary).get("seed") if _rows.has(path) else null
	if seed_v is Array:
		var container: String = ".".join(segs.slice(0, segs.size() - 1))
		if not GLFeel.has_path(container):
			_ensure_dict(".".join(segs.slice(0, segs.size() - 2)))
			GLFeel.set_live(container, (seed_v as Array).duplicate())
		return
	_ensure_dict(".".join(segs.slice(0, segs.size() - 1)))


func _ensure_dict(dict_path: String) -> void:
	if GLFeel.has_path(dict_path):
		return
	var segs: PackedStringArray = dict_path.split(".")
	if segs.size() < 3:   # literal-ok: a path is table.parent.leaf at least
		return
	_ensure_dict(".".join(segs.slice(0, segs.size() - 1)))
	GLFeel.set_live(dict_path, {})


func _sync_row(path: String) -> void:
	if not _rows.has(path):
		return
	var r: Dictionary = _rows[path]
	var live: float = GLFeel.f(path, float(r["dflt"]))
	_syncing = true
	(r["slider"] as HSlider).set_value_no_signal(clampf(live, float(r["lo"]), float(r["hi"])))
	_syncing = false
	(r["value"] as Label).text = _fmt(live, float(r["step"]))


## The value "reset" goes back to: the basis preset's write, else the files' value.
func reset_target(path: String) -> Variant:
	var t: Variant = GLFeel.preset_value(_basis, path)
	if t == null and _rows.has(path):
		return (_rows[path] as Dictionary).get("dflt")   # a key only the class holds: its resolved value
	return t


func _reset_row(path: String) -> void:
	var t: Variant = reset_target(path)
	if t == null:
		return
	GLFeel.set_live(path, t)
	_sync_row(path)
	_refresh_marks()


func row_changed(path: String) -> bool:
	var t: Variant = reset_target(path)
	if t == null:
		return false
	var live: Variant = GLFeel.value(path, null)
	if live == null and _rows.has(path):
		live = (_rows[path] as Dictionary).get("dflt")   # a key only the class holds is at its resolved value
	return not GLFeel._same(live, t)


func _refresh_marks() -> void:
	if _rows.is_empty():
		return
	for path: Variant in _rows.keys():
		var r: Dictionary = _rows[path]
		var changed: bool = row_changed(str(path))
		(r["reset"] as Button).visible = changed
		(r["name"] as Label).add_theme_color_override("font_color", MenuKit.GOLD if changed else MenuKit.PAPER)
		(r["name"] as Label).text = ("* " if changed else "") + str(r["label"])
	if _title != null:
		var n: int = GLFeel.differing(_basis).size()
		_title.text = "TUNING  %s%s" % [GLFeel.preset_label(_basis) if _basis != "" else "?", ("  +%d changed" % n) if n > 0 else ""]
	refresh_tag()


func _refresh_all() -> void:
	if not _built:
		return
	for path: Variant in _rows.keys():
		_sync_row(str(path))
	for ln: Variant in _layer_checks.keys():
		(_layer_checks[ln] as CheckButton).set_pressed_no_signal(GLFeel.layer_on(str(ln)))
	_refresh_presets()
	_refresh_marks()


func _on_feel_changed(path: String) -> void:
	refresh_tag()   # on a change, not every frame: a saved preset's file is read to tell
	if not _built:
		return
	if path == "":
		if GLFeel.is_shipped(GLFeel.current()) or GLFeel.is_user_preset(GLFeel.current()):
			if not _ab_on:
				_basis = GLFeel.current()
		_refresh_all()
	else:
		_sync_row(path)
		if path.begins_with("gunfeel.layers."):
			_refresh_all()


func _mark_edited() -> void:
	edited = true
	ProfileSave.mark_practice()


# ---------------------------------------------------------------- the per-weapon tab

func _current_weapon_key() -> String:
	var p: Player = _local_player()
	if p == null or p.weapons == null or p.weapons.current() == null:
		return ""
	var w: WeaponInstance = p.weapons.current()
	return "%s|%d" % [String(w.id), w.tier]


func _rebuild_weapon_page() -> void:
	if not _pages.has(TAB_WEAPON):
		return
	var page: VBoxContainer = _pages[TAB_WEAPON]
	for path: String in _weapon_paths:
		_rows.erase(path)
	_weapon_paths = []
	for c: Node in page.get_children():
		if c != _weapon_head:
			page.remove_child(c)
			c.queue_free()
	_weapon_key = _current_weapon_key()
	var p: Player = _local_player()
	var w: WeaponInstance = p.weapons.current() if (p != null and p.weapons != null) else null
	if w == null:
		_weapon_head.text = "No weapon in hand."
		return
	_weapon_head.text = "%s (%s)%s. Values are written to the weapon's data row; * = changed." % [str(w.data.get("name", w.id)), String(w.weapon_class()),
		"  [Crucible tier %d]" % w.tier if w.upgraded else ""]
	var last_group: String = ""
	for row: Dictionary in weapon_rows(w):
		var grp: String = str(row["group"])
		if grp != last_group:
			last_group = grp
			page.add_child(MenuKit.label(grp.to_upper(), 14, MenuKit.GOLD))
		_add_slider_row(page, str(row["path"]), str(row["label"]), float(row["min"]), float(row["max"]), float(row["step"]), bool(row["is_int"]),
			float(row["value"]), row.get("seed"))
		_weapon_paths.append(str(row["path"]))
	_refresh_marks()


## The slider rows of a held weapon, from its data: ads_time, sway, the feel and recoil blocks (the row's own keys plus
## what the gun resolves from its class, numbers and arrays element by element). Each path is the row that wins for
## that key, so a write is live. Pure (tests call it).
static func weapon_rows(w: WeaponInstance) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w == null:
		return out
	var base_id: String = String(w.base_id())
	var base: String = "weapons.weapons." + base_id
	var own: String = ("weapons.upgraded." + String(w.id)) if w.upgraded else base
	for key: String in ["ads_time", "sway"]:
		if w.data.has(key):
			out.append(_row_for(own + "." + key, key, key, float(w.data[key]), "main"))
	var feel: Dictionary = WeaponHolder.feel_for(w)
	for key2: Variant in feel.keys():
		var root_path: String = own if (w.upgraded and (w.data.get("feel", {}) as Dictionary).has(key2)) else base
		_leaf_rows(out, root_path + ".feel." + str(key2), str(key2), feel[key2], "feel")
	var rec: Dictionary = WeaponHolder.recoil_for(w)
	var rec_weapons: Dictionary = (GLData.table("weapons").get("recoil", {}) as Dictionary).get("weapons", {}).get(base_id, {})
	var base_rec: Dictionary = ((GLData.table("weapons")["weapons"] as Dictionary).get(base_id, {}) as Dictionary).get("recoil", {})
	for key3: Variant in rec.keys():
		var rp: String = base + ".recoil."
		if w.upgraded and (w.data.get("recoil", {}) as Dictionary).has(key3):
			rp = own + ".recoil."
		elif not base_rec.has(key3) and rec_weapons.has(key3):
			rp = "weapons.recoil.weapons.%s." % base_id
		_leaf_rows(out, rp + str(key3), str(key3), rec[key3], "recoil")
	return out


static func _leaf_rows(out: Array[Dictionary], path: String, key: String, v: Variant, group: String) -> void:
	if v is float or v is int:
		out.append(_row_for(path, key, key, float(v), group, v is int))
	elif v is Array:
		var arr: Array = v
		for i: int in arr.size():
			if arr[i] is float or arr[i] is int:
				var er: Dictionary = _row_for("%s.%d" % [path, i], key, "%s %s" % [key, "xyz"[i] if (arr.size() == 3 and i < 3) else str(i)], float(arr[i]), group, arr[i] is int)   # literal-ok: x y z names of a 3-vector
				er["seed"] = arr
				out.append(er)   # literal-ok: x y z names of a 3-vector
	elif v is Dictionary:
		for k: Variant in (v as Dictionary).keys():
			_leaf_rows(out, path + "." + str(k), str(k), (v as Dictionary)[k], group)


static func _row_for(path: String, key: String, label_text: String, v: float, group: String, is_int: bool = false) -> Dictionary:
	var rng: Dictionary = range_for(key, v, path)
	return {"path": path, "key": key, "label": label_text, "min": float(rng["min"]), "max": float(rng["max"]), "step": float(rng["step"]),
		"is_int": is_int, "group": group, "value": v}


## Slider range for a key: gunfeel.json panel.ranges by the key's name, the position / rotation rule for the pose
## arrays, else a range around the current value (panel.fallback). Always contains `v`.
static func range_for(key: String, v: float, _path: String = "") -> Dictionary:
	var cfg: Dictionary = panel_cfg()
	var ranges: Dictionary = cfg.get("ranges", {})
	var r: Dictionary = {}
	if ranges.has(key):
		r = (ranges[key] as Dictionary).duplicate()
	elif (cfg.get("pos_keys", []) as Array).has(key):
		r = (cfg.get("pos_range", {}) as Dictionary).duplicate()
	elif (cfg.get("rot_keys", []) as Array).has(key):
		r = (cfg.get("rot_range", {}) as Dictionary).duplicate()
	if r.is_empty():
		var fb: Dictionary = cfg.get("fallback", {})
		var span: float = maxf(absf(v), float(fb.get("min_span", 0.1))) * float(fb.get("span_mult", 1.0))
		var lo: float = v - span
		if v >= 0.0:
			lo = maxf(lo, 0.0)
		var steps: float = maxf(2.0, float(fb.get("steps", 100.0)))
		r = {"min": lo, "max": v + span, "step": pow(10.0, floorf(log(span / steps) / log(10.0)))}   # literal-ok: the step is a power of ten
	r["min"] = minf(float(r["min"]), v)
	r["max"] = maxf(float(r["max"]), v)
	return r


func weapon_paths() -> PackedStringArray:
	return _weapon_paths


# ---------------------------------------------------------------- layers

func _build_layers_page(page: VBoxContainer) -> void:
	page.add_child(MenuKit.label("Switch a layer off to feel the rest alone.", 14, MenuKit.DIM))
	var top: HBoxContainer = HBoxContainer.new()
	page.add_child(top)
	top.add_child(_button("All on", set_all_layers.bind(true), 15))
	top.add_child(_button("All off", set_all_layers.bind(false), 15))
	var layers: Dictionary = (GLData.table("gunfeel") as Dictionary).get("layers", {})
	for ln: Variant in layers.keys():
		var name_s: String = str(ln)
		if name_s.begins_with("_"):
			continue
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var c: CheckButton = MenuKit.check(name_s.replace("_", " "), GLFeel.layer_on(name_s), _on_layer_toggled.bind(name_s))
		c.focus_mode = Control.FOCUS_NONE
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_font_size_override("font_size", MenuKit.px(16))
		h.add_child(c)
		h.add_child(_button("only this", only_layer.bind(name_s), 14))
		page.add_child(h)
		_layer_checks[name_s] = c


func _on_layer_toggled(on: bool, layer_name: String) -> void:
	set_layer_on(layer_name, on)


func set_layer_on(layer_name: String, on: bool) -> void:
	if GLFeel.set_live("gunfeel.layers.%s.on" % layer_name, on):
		_mark_edited()
	_refresh_all()


func set_all_layers(on: bool) -> void:
	for ln: Variant in _layer_names():
		GLFeel.set_live("gunfeel.layers.%s.on" % str(ln), on)
	_mark_edited()
	_refresh_all()


func only_layer(layer_name: String) -> void:
	for ln: Variant in _layer_names():
		GLFeel.set_live("gunfeel.layers.%s.on" % str(ln), str(ln) == layer_name)
	_mark_edited()
	_refresh_all()


func _layer_names() -> Array:
	var out: Array = []
	for ln: Variant in ((GLData.table("gunfeel") as Dictionary).get("layers", {}) as Dictionary).keys():
		if not str(ln).begins_with("_"):
			out.append(ln)
	return out


# ---------------------------------------------------------------- presets, A/B, copy as JSON

func _build_presets_page(page: VBoxContainer) -> void:
	page.add_child(MenuKit.label("Preset", 15, MenuKit.GOLD))
	_preset_pick = MenuKit.options(PackedStringArray(["-"]), 0, _on_preset_picked)
	_preset_pick.focus_mode = Control.FOCUS_NONE
	page.add_child(_preset_pick)
	var r1: HBoxContainer = HBoxContainer.new()
	page.add_child(r1)
	r1.add_child(_button("Reset to the preset", reset_to_preset, 15))
	_delete_button = _button("Delete saved", delete_selected, 15)
	r1.add_child(_delete_button)
	page.add_child(MenuKit.label("Save what you have as", 15, MenuKit.GOLD))
	var r2: HBoxContainer = HBoxContainer.new()
	page.add_child(r2)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "preset name"
	_name_edit.max_length = 32
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.focus_entered.connect(_on_text_focus.bind(true))
	_name_edit.focus_exited.connect(_on_text_focus.bind(false))
	r2.add_child(_name_edit)
	r2.add_child(_button("Save", _save_clicked, 15))
	page.add_child(MenuKit.label("A / B  (hold F2 to see B)", 15, MenuKit.GOLD))
	var r3: HBoxContainer = HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	page.add_child(r3)
	r3.add_child(MenuKit.label("A", 15, MenuKit.PAPER))
	_ab_a = MenuKit.options(PackedStringArray(["-"]), 0, _on_ab_changed)
	_ab_a.focus_mode = Control.FOCUS_NONE
	_ab_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_child(_ab_a)
	r3.add_child(MenuKit.label("B", 15, MenuKit.PAPER))
	_ab_b = MenuKit.options(PackedStringArray(["-"]), 0, _on_ab_changed)
	_ab_b.focus_mode = Control.FOCUS_NONE
	_ab_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_child(_ab_b)
	page.add_child(MenuKit.label("Unsaved edits stay while B shows.", 13, MenuKit.DIM))
	page.add_child(MenuKit.label("Copy as JSON", 15, MenuKit.GOLD))
	var r4: HBoxContainer = HBoxContainer.new()
	page.add_child(r4)
	r4.add_child(_button("Copy the differences", copy_json, 15))
	r4.add_child(_button("Apply the box", apply_json, 15))
	_json_box = TextEdit.new()
	_json_box.custom_minimum_size = Vector2(0, 150)
	_json_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_json_box.add_theme_font_override("font", MenuKit.mono_font())
	_json_box.add_theme_font_size_override("font_size", MenuKit.px(13))
	_json_box.focus_entered.connect(_on_text_focus.bind(true))
	_json_box.focus_exited.connect(_on_text_focus.bind(false))
	page.add_child(_json_box)
	_refresh_presets()


func _on_text_focus(on: bool) -> void:
	_blocked_input = on
	GameState.input_blocked = on


func _refresh_presets() -> void:
	if _preset_pick == null:
		return
	_preset_names = GLFeel.presets()
	var cur: int = maxi(0, _preset_names.find(GLFeel.current()))
	for o: OptionButton in [_preset_pick, _ab_a, _ab_b]:
		o.clear()
		for n: String in _preset_names:
			o.add_item(GLFeel.preset_label(n) + ("  (saved)" if GLFeel.is_user_preset(n) else ""))
	_preset_pick.selected = cur if _preset_names.has(GLFeel.current()) else -1
	var ab: PackedStringArray = GLFeel.ab()
	_ab_a.selected = _preset_names.find(ab[0])
	_ab_b.selected = _preset_names.find(ab[1])
	_delete_button.disabled = not GLFeel.is_user_preset(GLFeel.current())


func _on_preset_picked(i: int) -> void:
	if i >= 0 and i < _preset_names.size():
		pick_preset(_preset_names[i])


func pick_preset(preset: String) -> bool:
	if not GLFeel.apply_preset(preset):
		return false
	_basis = preset
	if GLFeel.is_user_preset(preset):
		_mark_edited()
	_say("Preset: %s" % GLFeel.preset_label(preset))
	return true


func reset_to_preset() -> void:
	if _basis == "":
		_basis = "classic"
	GLFeel.apply_preset(_basis)
	_say("Back to %s." % GLFeel.preset_label(_basis))


func _save_clicked() -> void:
	save_as(_name_edit.text if _name_edit != null else "")


func save_as(preset_name: String) -> String:
	var path: String = GLFeel.save_user_preset(preset_name)
	if path == "":
		_say("Could not save (name empty or taken by a shipped preset).")
		return ""
	_basis = GLFeel.current()
	_refresh_all()
	_say("Saved: %s" % path.get_file())
	return path


func delete_selected() -> void:
	var cur: String = GLFeel.current()
	if GLFeel.is_user_preset(cur) and GLFeel.delete_user_preset(cur):
		GLFeel.apply_preset(GLFeel.default_preset())
		_basis = GLFeel.current()
		_say("Deleted %s." % cur)
	_refresh_all()


func _on_ab_changed(_i: int) -> void:
	if _ab_a.selected < 0 or _ab_b.selected < 0:
		return
	set_ab_pair(_preset_names[_ab_a.selected], _preset_names[_ab_b.selected])


## Choose the pair. A is what plays (applied now when it is not live already), B shows while F2 is held.
func set_ab_pair(a: String, b: String) -> void:
	GLFeel.set_ab(a, b)
	if a != GLFeel.current() and not _ab_on:
		pick_preset(a)


func copy_json() -> String:
	var text: String = GLFeel.to_json()
	DisplayServer.clipboard_set(text)
	if _json_box != null:
		_json_box.text = text
	_say("Copied %d value(s) as JSON." % GLFeel.diff().size())
	return text


## Parse the box (or `text`) as {path: value} and play it (GLFeel.apply_set).
func apply_json(text: String = "") -> bool:
	var src: String = text if text != "" else (_json_box.text if _json_box != null else "")
	var parser: JSON = JSON.new()
	var parsed: Variant = parser.data if parser.parse(src) == OK else null
	if not (parsed is Dictionary):
		_say("That is not a JSON object of path: value.")
		return false
	GLFeel.apply_set(parsed as Dictionary, "custom")
	_mark_edited()
	_say("Applied %d value(s)." % (parsed as Dictionary).size())
	return true


func _say(t: String) -> void:
	if _status != null:
		_status.text = t


# ================================================================== accessors for tests

func rows() -> Dictionary:
	return _rows


func slider_for(path: String) -> HSlider:
	return (_rows[path]["slider"] as HSlider) if _rows.has(path) else null


func basis() -> String:
	return _basis


func set_basis(preset: String) -> void:
	_basis = preset


func panel_rect() -> Rect2:
	return _panel.get_global_rect() if _panel != null else Rect2()


func build_now() -> void:
	if not _built:
		_build()
		_layout()
		_refresh_all()
