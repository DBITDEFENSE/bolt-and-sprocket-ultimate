class_name MenuCustomize
extends MenuScreen
## UPDATE 22 (T-301; docs/gravelight/MULTIPLAYER_PROGRESSION.md section 3): main menu -> Customize. One list of what
## you can change about how your squad sees you. Section 2 made it with the Player Card live; section 5 (T-302) made
## Outfits, Camos, Charms, Kill Stamps, Gestures and Chalk Marks live (MenuCosmetics, one page each with a rotatable 3D
## preview); section 7 (T-304) made Quick Chat live (MenuSquadEditor; its gesture and chalk modes stay usable and tested).
## Add a row to SECTIONS and a case to _open().

## [label, plain line, live]
const SECTIONS: Array = [
	["Player Card", "Your calling card, emblem, title, squad tag and showcase: what your squad sees in the lobby and the scoreboard.", true],
	["Outfits", "What each survivor wears: winter whites, night raid, dress uniform and more. Your squad sees it.", true],
	["Camos", "The camo each weapon shows, to you and your squad.", true],
	["Charms", "Small keepsakes that hang off your weapons.", true],
	["Kill Stamps", "The kill tally your weapons keep, stamped on the stock in your ink.", true],
	["Gestures", "Your gesture wheel: four gestures your squad sees on your survivor.", true],
	["Chalk Marks", "The mark you leave on the walls.", true],
	["Quick Chat", "Your quick-chat lines: eight preset lines your survivor says out loud.", true],
]


## T-302: the section label -> its MenuCosmetics page.
const PAGES: Dictionary = {"Outfits": "outfit", "Camos": "camo", "Charms": "charm", "Kill Stamps": "stamp",
	"Gestures": "gesture", "Chalk Marks": "chalk"}


func _init() -> void:
	super("Customize")
	subtitle = "How your squad sees you: your Player Card, outfits, camos, charms, kill stamps, gestures and chalk marks."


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
		"Quick Chat":   # UPDATE 22 section 7 (T-304); Gestures and Chalk Marks use section 5's 3D-preview pages below
			var se: MenuSquadEditor = MenuSquadEditor.new("quick_chat")
			add_child(se)
			se.closed.connect(func() -> void: rebuild(true))
		_:
			if PAGES.has(section):   # T-302
				var c: MenuCosmetics = MenuCosmetics.new(str(PAGES[section]))
				c.name = "Page_" + str(PAGES[section])
				add_child(c)
				c.closed.connect(func() -> void: rebuild(true))
