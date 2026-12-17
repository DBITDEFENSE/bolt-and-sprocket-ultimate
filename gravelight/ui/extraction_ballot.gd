extends CanvasLayer
## A radio decision in the live match. Keep the crosshair, movement and
## weapon keys available while another teammate is weighing the offer.
var _choice: Callable
var _clock: Label
var _hint: Label
var _can_vote := false
var _last := ""


func setup(cfg: Dictionary, vote: Callable) -> void:
	_choice = vote
	layer = 14
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 106
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := MenuKit.panel(Vector2(540, 0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := MenuKit.label(str(cfg.title), 26, MenuKit.GOLD, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_clock = MenuKit.text("mono", "", MenuKit.PAPER)
	header.add_child(_clock)
	stack.add_child(MenuKit.rule(2, 0, MenuKit.BRASS))
	stack.add_child(MenuKit.text("body", "Transport on %s. Everyone standing must agree." % cfg.location))
	_hint = MenuKit.text("body_large", "", Color("b9ffd5"))
	stack.add_child(_hint)


func refresh(seconds: int, yes: int, total: int, standing: bool, voted: bool) -> void:
	_can_vote = standing and not voted and seconds > 0
	var text := "%d/%d YES    %02d s" % [yes, total, seconds]
	var hint := "Waiting for the squad" if voted else "Standing players are voting"
	if _can_vote:
		hint = "[5] Evacuate       [6] Keep fighting"
		if not Input.get_connected_joypads().is_empty():
			hint += "      View + ↑ / ↓"
	if text + hint != _last:
		_last = text + hint
		_clock.text = text
		_hint.text = hint


func _unhandled_input(event: InputEvent) -> void:
	if not _can_vote or GameState.input_blocked or get_tree().paused or not event.is_pressed() or event.is_echo():
		return
	var yes: bool
	if event is InputEventKey:
		if event.keycode not in [KEY_5, KEY_6, KEY_KP_5, KEY_KP_6] or event.is_command_or_control_pressed() or event.alt_pressed:
			return
		yes = event.keycode in [KEY_5, KEY_KP_5]
	elif event is InputEventJoypadButton and Input.is_joy_button_pressed(event.device, JOY_BUTTON_BACK):
		if event.button_index not in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			return
		yes = event.button_index == JOY_BUTTON_DPAD_UP
	else:
		return
	get_viewport().set_input_as_handled()
	_choice.call(yes)
