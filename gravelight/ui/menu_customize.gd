class_name MenuCustomize
extends MenuScreen
## UPDATE 22 (T-301; docs/gravelight/MULTIPLAYER_PROGRESSION.md section 3): main menu -> Customize. One list of what
## you can change about how your squad sees you. Section 2 made it with the Player Card live; the rest say "coming
## soon" until their section fills them in (section 5: Outfits, Camos, Charms, Kill Stamps; section 7, T-304: Gestures,
## Chalk Marks and Quick Chat are live). Add a row to SECTIONS and a case to _open() to make one live.

## [label, plain line, live]
const SECTIONS: Array = [
	["Player Card", "Your calling card, emblem, title, squad tag and showcase: what your squad sees in the lobby and the scoreboard.", true],
	["Outfits", "Your survivors' outfits.", false],
	["Weapon Camos", "The camo each weapon shows, to you and your squad.", false],
	["Charms", "Small keepsakes that hang off your weapons.", false],
	["Kill Stamps", "The tally your weapons keep.", false],
	["Gestures", "Your gesture wheel: four gestures your squad sees on your survivor.", true],
	["Chalk Marks", "The mark you leave on the walls.", true],
	["Quick Chat", "Your quick-chat lines: eight preset lines your survivor says out loud.", true],
]


func _init() -> void:
	super("Customize")
	subtitle = "How your squad sees you: your Player Card now; outfits, camos and the rest are coming."


func build() -> void:
	for s: Array in SECTIONS:
		var live: bool = bool(s[2])
		var b: Button = MenuKit.button(str(s[0]) if live else "%s  (coming soon)" % str(s[0]), _open.bind(str(s[0])), 26, "ui_confirm")
		b.name = str(s[0]).replace(" ", "")
		b.disabled = not live
		content.add_child(b)
		content.add_child(MenuKit.para(str(s[1]), 17, MenuKit.DIM))


func _open(section: String) -> void:
	match section:
		"Player Card":
			var e: MenuCardEditor = MenuCardEditor.new()
			add_child(e)
			e.closed.connect(func() -> void: rebuild(true))
		"Gestures", "Chalk Marks", "Quick Chat":   # UPDATE 22 section 7 (T-304)
			var k: String = {"Gestures": "gesture", "Chalk Marks": "chalk", "Quick Chat": "quick_chat"}[section]
			var se: MenuSquadEditor = MenuSquadEditor.new(k)
			add_child(se)
			se.closed.connect(func() -> void: rebuild(true))
