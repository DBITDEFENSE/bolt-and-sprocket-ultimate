extends CanvasLayer
## The live garage menu. The garage owns prices, levels and purchases.
## Refresh the contents in place so a co-op upgrade doesn't move focus.

var garage
var player: Player

var _balance: Label
var _status: Label
var _controls := {}
var _shown := {}
var _funds := -1
var _poll := 0.0
var _message_time := 0.0
var _was_blocked := false
var _mouse_mode: Input.MouseMode
var _preview


func _ready() -> void:
	layer = 25
	_was_blocked = GameState.input_blocked
	_mouse_mode = Input.mouse_mode
	GameState.input_blocked = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_refresh()
	GLBus.player_damaged.connect(_on_damaged)


func _exit_tree() -> void:
	GameState.input_blocked = _was_blocked
	if DisplayServer.get_name() != "headless" and GameState.phase == GameState.Phase.PLAYING:
		Input.mouse_mode = _mouse_mode


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.01, 0.005, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	MenuKit.apply_theme(dim)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := MenuKit.panel(Vector2(1040, 0))
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", MenuKit.gap("m"))
	panel.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", MenuKit.gap("l"))
	stack.add_child(header)
	var icon := TextureRect.new()
	icon.texture = GLIcons.texture("motorcycle", 96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size.x = 72
	icon.modulate = MenuKit.GOLD
	header.add_child(icon)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	title.add_child(MenuKit.text("title_small", "KRAD GARAGE", MenuKit.PAPER))
	title.add_child(MenuKit.text("body", "Upgrades stay on the Krad for the rest of this match.", MenuKit.DIM))
	_balance = MenuKit.text("counter", "", MenuKit.GOLD)
	_balance.name = "Balance"
	header.add_child(_balance)
	stack.add_child(MenuKit.rule(2, 0, MenuKit.BRASS))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", MenuKit.gap("l"))
	stack.add_child(body)
	var offers := VBoxContainer.new()
	offers.custom_minimum_size.x = 1004
	offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offers.add_theme_constant_override("separation", MenuKit.gap("m"))
	body.add_child(offers)
	var first: Button
	for row: Dictionary in garage.rows(player):
		var button := _make_row(row)
		offers.add_child(button)
		if first == null:
			first = button

	if DisplayServer.get_name() != "headless":
		_preview = preload("res://gravelight/ui/krad_preview.gd").new()
		body.add_child(_preview)
		get_viewport().size_changed.connect(_layout_preview)
		_layout_preview()

	stack.add_child(MenuKit.rule(1, 0, MenuKit.BRASS_DARK))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", MenuKit.gap("xl"))
	stack.add_child(footer)
	_status = MenuKit.text("body", "", MenuKit.DIM)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	_message("", MenuKit.DIM)
	footer.add_child(MenuKit.key_hints([["accept", "buy"], ["back", "leave"]]))
	var leave := MenuKit.quiet_button("LEAVE", close, "ui_back")
	footer.add_child(leave)
	if first != null:
		first.grab_focus()
	else:
		leave.grab_focus()


func _layout_preview() -> void:
	var area := get_viewport().get_visible_rect().size
	_preview.visible = area.x >= 1720 and area.y >= 730


func _make_row(row: Dictionary) -> Button:
	var id := str(row.id)
	var button := MenuKit.row_button(buy.bind(id), "")
	button.name = "Buy_" + id
	var line := MenuKit.row_body(button)
	var title := VBoxContainer.new()
	title.custom_minimum_size.x = 246
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(title)
	title.add_child(MenuKit.label(str(row.title).to_upper(), 24, MenuKit.PAPER, true))
	var level_row := HBoxContainer.new()
	level_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(level_row)
	var ticks: Array[ColorRect] = []
	for i: int in 3:
		var tick := MenuKit.rule(8, 27, MenuKit.BRASS_DARK)
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		level_row.add_child(tick)
		ticks.append(tick)
	var level := MenuKit.text("mono", "", MenuKit.DIM)
	level_row.add_child(level)
	var effect := MenuKit.para("", 20, MenuKit.PAPER)
	line.add_child(effect)
	var price := MenuKit.text("mono", "", MenuKit.GOLD)
	price.custom_minimum_size.x = 184
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_theme_font_size_override("font_size", MenuKit.size("body_large"))
	line.add_child(price)
	_controls[id] = {"level": level, "ticks": ticks, "effect": effect, "price": price}
	return button


func _refresh() -> void:
	var funds := Economy.get_scrip(player.player_id)
	if funds != _funds:
		_balance.text = "%d SCRIP" % funds
	for row: Dictionary in garage.rows(player):
		var id := str(row.id)
		var old: Dictionary = _shown.get(id, {})
		if old == row and funds == _funds:
			continue
		var cells: Dictionary = _controls[id]
		var level := int(row.level)
		var cost := int(row.cost)
		var full := level >= 3
		cells.level.text = "  LV %d / 3" % level
		for i: int in 3:
			cells.ticks[i].color = MenuKit.GOLD if i < level else MenuKit.BRASS_DARK
		cells.effect.text = ("Installed   " if full else "Next   ") + str(row.effect)
		var price: Label = cells.price
		price.text = "MAX LEVEL" if full else "BUY   %d" % cost
		var color := MenuKit.READY if full else MenuKit.GOLD
		if not full and cost > funds:
			price.text = "%d SCRIP\n%d SHORT" % [cost, cost - funds]
			color = MenuKit.BLOOD_EDGE.lightened(0.3)
		price.add_theme_color_override("font_color", color)
		if not old.is_empty() and level > int(old.level):
			_message("%s fitted at level %d" % [row.title, level], MenuKit.READY)
			AudioDirector.play_2d("ui_confirm")
		_shown[id] = row.duplicate()
	_funds = funds
	if _preview != null and _preview.visible:
		_preview.show_fitted(garage.bike.vis, garage.levels)


func buy(id: String) -> void:
	if is_queued_for_deletion() or not _shown.has(id):
		return
	if not _in_range():
		close()
		return
	# A teammate might have fitted this level since the last displayed quote.
	var quote: Dictionary = _shown[id]
	_refresh()
	if quote != _shown[id]:
		_message("Offer changed. Check the new price.", MenuKit.GOLD)
	elif int(quote.level) >= 3:
		_message("Already at the highest level.", MenuKit.DIM)
	elif int(quote.cost) > _funds:
		_message("You need %d more Scrip." % (int(quote.cost) - _funds), MenuKit.GOLD)
	else:
		garage.purchase(player, id, int(quote.level))
		_refresh()


func _message(text: String, color: Color) -> void:
	_status.text = "Taking damage closes the garage." if text.is_empty() else text
	_status.add_theme_color_override("font_color", color)
	_message_time = 0.0 if text.is_empty() else 2.5


func _in_range() -> bool:
	return is_instance_valid(player) and is_instance_valid(garage) and not player.downed \
		and not player.spectating and GameState.phase != GameState.Phase.GAME_OVER and garage.bike.health > 0.0 and garage.can_interact(player)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.1
		if not _in_range():
			close()
			return
		_refresh()
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message("", MenuKit.DIM)


func _on_damaged(pid: int, amount: float) -> void:
	if is_instance_valid(player) and pid == player.player_id and amount > 0.0:
		close()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"crouch"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	queue_free()
