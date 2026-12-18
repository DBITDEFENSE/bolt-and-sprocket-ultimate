extends MenuScreen
## Local shooting range. Keep each edit pending until its own action is
## pressed so cycling through targets or guns never changes the match.
signal resume_requested

const Controls := preload("res://gravelight/maps/test_range/range_controls.gd")
const TIERS := {0: "Base", 1: "I   ·   Ember", 2: "II   ·   Storm", 3: "III   ·   Wild"}
var _controls := Controls.new()
var _grid: GridContainer
var _feedback: Label
var _current: Dictionary = {}
var _survivor: Label
var _loadout: Label
var _rules: Label


func _init() -> void:
	super._init("SHOOTING RANGE")
	name = "RangeSandbox"
	subtitle = "Sandbox settings apply only to this visit. Return to the range to try your changes."


func build() -> void:
	if not _controls.available():
		content.add_child(MenuKit.notice("The sandbox is available in the offline shooting range."))
		return
	_current = _controls.options()
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", MenuKit.gap("l"))
	_grid.add_theme_constant_override("v_separation", MenuKit.gap("l"))
	content.add_child(_grid)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_build_survivor()
	_build_weapon()
	_build_rules()
	_build_targets()
	var resume := MenuKit.primary("Return to range", resume_requested.emit)
	resume.name = "ResumeRange"
	footer.add_child(resume)
	_feedback = MenuKit.text("body_large", "Choose an action to apply a setting.", MenuKit.GOLD)
	_feedback.name = "Feedback"
	_feedback.clip_text = true
	_feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_feedback)
	_refresh()


func _layout() -> void:
	var area := get_viewport_rect().size
	_grid.columns = 2 if minf(area.x, area.y * 16.0 / 9.0) >= 1580 else 1


func _section(title: String, icon: String, accent: Color) -> VBoxContainer:
	var panel := MenuKit.card("xl")
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", MenuKit.gap("l"))
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", MenuKit.gap("m"))
	box.add_child(head)
	var badge := TextureRect.new()
	badge.texture = GLIcons.texture(icon, 84)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(42, 42)
	badge.modulate = accent
	head.add_child(badge)
	var heading := MenuKit.label(title, 30, MenuKit.PAPER, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(heading)
	head.add_child(MenuKit.chip("0%d" % _grid.get_child_count(), accent))
	box.add_child(MenuKit.rule(1, 0, MenuKit.BRASS_DARK))
	return box


func _row(box: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuKit.gap("s"))
	row.custom_minimum_size.y = 48
	box.add_child(row)
	var label := MenuKit.text("body_large", title)
	label.custom_minimum_size.x = 117
	row.add_child(label)
	return row


func _note(box: VBoxContainer, text := "") -> Label:
	var note := MenuKit.para(text, 18, MenuKit.DIM.lightened(0.2))
	note.add_theme_font_override("font", MenuKit.body_font())
	box.add_child(note)
	return note


func _picker(row: HBoxContainer, key: String, options: Dictionary, current: Variant) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = key
	picker.focus_mode = Control.FOCUS_ALL
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.get_popup().allow_search = true
	picker.get_popup().max_size.y = 540
	for id: Variant in options:
		var index := picker.item_count
		picker.add_item(str(options[id]))
		picker.set_item_metadata(index, id)
		if id == current:
			picker.select(index)
	picker.disabled = picker.item_count == 0
	row.add_child(picker)
	MenuMotion.feedback(picker)
	return picker


func _number(row: HBoxContainer, key: String, initial: float, lo: float, hi: float, step: float = 1.0) -> SpinBox:
	var number := SpinBox.new()
	number.name = key
	number.min_value = lo
	number.max_value = hi
	number.step = step
	number.value = initial
	number.alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size.x = 135
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# SpinBox commits edits on Enter or focus loss. Read Range.value on
	# actions, as a linked slider can already have changed it this frame.
	number.select_all_on_focus = true
	row.add_child(number)
	return number


func _button(row: HBoxContainer, key: String, title: String, action: Callable, width: float = 120.0) -> Button:
	var b := MenuKit.button(title, action, 20)
	b.name = key
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.x = width
	row.add_child(b)
	return b


func _build_survivor() -> void:
	var box := _section("SURVIVOR", "player", MenuKit.GOLD)
	var row := _row(box, "Character")
	var character := _picker(row, "Character", _current.characters, _current.character)
	focus_target = character
	_button(row, "SetCharacter", "Switch", func() -> void:
		_report(_controls.set_character(character.get_selected_metadata())))
	row = _row(box, "Ability")
	var ability := _picker(row, "Ability", _current.abilities, _current.ability)
	_button(row, "SetAbility", "Apply", func() -> void:
		_report(_controls.set_ability(ability.get_selected_metadata())))
	_survivor = _note(box)


func _build_weapon() -> void:
	var box := _section("ARMORY", "crucible", MenuKit.VIOLET.lightened(0.18))
	var gun := _picker(_row(box, "Weapon"), "Gun", _current.guns, _current.gun)
	var row := _row(box, "Crucible")
	var tier := _picker(row, "Tier", TIERS, int(_current.tier))
	_button(row, "Equip", "Equip", func() -> void:
		_report(_controls.equip(gun.get_selected_metadata(), int(tier.get_selected_metadata()))))
	_loadout = _note(box)


func _build_rules() -> void:
	var box := _section("RANGE RULES", "workbench", MenuKit.GOLD)
	var row := _row(box, "Damage")
	var damage := HSlider.new()
	damage.name = "Damage"
	damage.min_value = _current.min_damage
	damage.max_value = _current.max_damage
	damage.step = 0.1
	damage.value = _current.damage
	damage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	damage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	damage.custom_minimum_size = Vector2(150, 28)
	row.add_child(damage)
	var readout := _number(row, "DamageValue", damage.value, damage.min_value, damage.max_value, damage.step)
	readout.size_flags_horizontal = Control.SIZE_FILL
	readout.suffix = "×"
	damage.share(readout)
	_button(row, "DamageReset", "1×", func() -> void: damage.value = 1.0, 64)
	_button(row, "SetDamage", "Apply", func() -> void:
		_report(_controls.set_damage(damage.value)))
	row = _row(box, "Scrip")
	var money := _number(row, "Money", _current.money, 0, _current.max_money)
	_button(row, "ScripZero", "0", func() -> void: money.value = 0, 50)
	_button(row, "ScripMore", "+5k", func() -> void: money.value += 5000, 58)
	_button(row, "ScripMax", "Max", func() -> void: money.value = money.max_value, 76)
	_button(row, "SetMoney", "Apply", func() -> void:
		_report(_controls.set_money(roundi(money.value))))
	_rules = _note(box)


func _build_targets() -> void:
	var box := _section("TARGETS", "boss", MenuKit.BLOOD_EDGE.lightened(0.2))
	var enemy := _picker(_row(box, "Enemy"), "Enemy", _current.enemies, null)
	var row := _row(box, "Count")
	var count := _number(row, "Count", 1, 1, _current.max_count)
	_button(row, "CountDown", "−", func() -> void: count.value -= 1, 50)
	_button(row, "CountUp", "+", func() -> void: count.value += 1, 50)
	_button(row, "CountMax", "Max", func() -> void: count.value = count.max_value, 84)
	_button(row, "Spawn", "Spawn", func() -> void:
		_report(_controls.spawn(enemy.get_selected_metadata(), roundi(count.value))))
	_note(box, "Spawn up to %d enemies at a time. They move when you resume." % int(_current.max_count))


func _report(message: String) -> void:
	_feedback.text = message
	_feedback.tooltip_text = message
	_current = _controls.options()
	_refresh()


func _refresh() -> void:
	if _current.is_empty():
		return
	_survivor.text = "Active   ·   %s   /   %s" % [_current.characters.get(_current.character, "—"), _current.abilities.get(_current.ability, "None")]
	_loadout.text = "Equipped   ·   %s   /   %s" % [_current.guns.get(_current.gun, "—"), TIERS.get(int(_current.tier), "Base")]
	_rules.text = "In effect   ·   %.1f× damage   /   %d Scrip" % [float(_current.damage), int(_current.money)]
