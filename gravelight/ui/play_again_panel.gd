class_name PlayAgainPanel
extends VBoxContainer
## UPDATE 22 section 6 (T-303): the Play Again vote at the end of an online match: "Play again" (the same setup, the
## same squad, the same lobby code), "Back to lobby", "Leave". A majority of the humans decides (LobbyRules); the
## host's Net runs the count and restarts or takes everyone back. This is the minimal panel the game-over screen
## shows online; the After-Action Report (section 8) can put the same node on its own screen.
## Reads Net.play_again_tally() / Net.play_again_changed only; votes through Lobbies.play_again_vote.

## The player picked `choice` ("again" / "lobby" / "leave"): the screen leaves the match itself on "leave".
signal chose(choice: String)

var buttons: Dictionary = {}       # choice -> Button
var status: Label = null
var picked: String = ""


func _init() -> void:
	name = "PlayAgain"
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	var font: Font = MenuKit.type_font()
	var title: Label = Label.new()
	title.text = "What now? (the squad votes)"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", MenuKit.px(24))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuKit.outline(title, "menu")
	add_child(title)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	for c: String in LobbyRules.CHOICES:
		var b: Button = Button.new()
		b.name = c.capitalize()
		b.text = str(LobbyRules.CHOICE_LABELS[c])
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", MenuKit.size("subheading"))
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(220, 54)
		b.pressed.connect(vote.bind(c))
		row.add_child(b)
		buttons[c] = b
	status = Label.new()
	status.name = "Tally"
	status.add_theme_font_override("font", font)
	status.add_theme_font_size_override("font_size", MenuKit.px(20))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuKit.outline(status, "menu")
	add_child(status)
	Net.play_again_changed.connect(_on_changed)
	_on_changed(Net.play_again_tally())


func _exit_tree() -> void:
	if Net.play_again_changed.is_connected(_on_changed):
		Net.play_again_changed.disconnect(_on_changed)


func first_button() -> Button:
	return buttons.get("again", null) as Button


func vote(choice: String) -> void:
	if picked == "leave":
		return
	picked = choice
	Lobbies.play_again_vote(choice)
	chose.emit(choice)
	_on_changed(Net.play_again_tally())


## The status line from a tally (pure): who wants what, or what happens now.
static func status_text(t: Dictionary) -> String:
	var res: String = str(t.get("result", ""))
	if res == "again":
		return "Again! Same squad, same map."
	if res == "lobby":
		return "Back to the lobby..."
	if not bool(t.get("open", false)):
		return "Waiting for the host..."
	var line: String = "Play again %d  ·  Back to lobby %d  ·  Leave %d   (%d of %d voted)" % [int(t.get("again", 0)),
		int(t.get("lobby", 0)), int(t.get("leave", 0)), int(t.get("voted", 0)), int(t.get("humans", 0))]
	var left: float = float(t.get("seconds_left", -1.0))
	if left >= 0.0:
		line += "   %d s" % ceili(left)
	return line


func _on_changed(t: Dictionary) -> void:
	if status == null:
		return
	status.text = status_text(t)
	var open: bool = bool(t.get("open", false))
	var mine: String = picked if picked != "" else str(t.get("mine", ""))
	for c: Variant in buttons.keys():
		var b: Button = buttons[c]
		b.disabled = picked == "leave" or (not open and str(c) != "leave")   # Leave always works
		b.text = ("> " if mine == str(c) else "") + str(LobbyRules.CHOICE_LABELS[str(c)])
