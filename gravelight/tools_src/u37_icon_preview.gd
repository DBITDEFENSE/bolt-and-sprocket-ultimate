extends Node
## UPDATE 37 (T-432/T-433): one picture of the icon set as the game draws it: every tonic's cap at the HUD sizes and
## tiers, the map icons (places, doors open / closed / locked, squad rings, mark pins, the player's arrow and cone,
## state badges) at the minimap and pause-map sizes on the map paper. Rendered (not headless): run it off-screen and
## silent:
##   "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1600x760 --path . \
##     res://gravelight/tools_src/u37_icon_preview.tscn -- --out=.smoke_logs/u37/icon_preview.png

var _out: String = "res://.smoke_logs/u37/icon_preview.png"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	ProfileSave.path = "user://_qa_u37_preview_profile.json"   # windowed: never the owner's profile or settings
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_u37_preview_settings.cfg"
	GLIcons.always = true
	GLIcons.install()
	var board: Board = Board.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(board)
	_run.call_deferred()


func _run() -> void:
	for i: int in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out if _out.contains("://") else "res://" + _out
	img.save_png(ProjectSettings.globalize_path(path))
	print("[u37] preview %s -> %s" % [img.get_size(), path])
	get_tree().quit()


class Board extends Control:
	func _draw() -> void:
		var paper: Color = Color("#e9dfc6")
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1c1714"))
		var perks: Array = (GLData.table("perks")["perks"] as Dictionary).keys()
		var f: Font = MenuKit.stamp_font()
		# row 1-2: caps on the dark HUD background at r 8 / 11 / 20, tiers 1 / 2 / 3, a dim one
		for i: int in perks.size():
			var id: StringName = StringName(str(perks[i]))
			var x: float = 40.0 + float(i) * 108.0
			PerkCap.draw_cap(self, Vector2(x, 36), 8.0, id, false, f, 1.0, 1)
			PerkCap.draw_cap(self, Vector2(x + 30, 36), 11.0, id, false, f, 1.0, 2)
			PerkCap.draw_cap(self, Vector2(x + 18, 90), 20.0, id, i == 3, f, 1.0, 3 if i % 3 == 0 else 1)
			PerkCap.draw_cap(self, Vector2(x + 30, 160), 34.0, id, false, f, 1.0, 1, i % 5 == 4)
		# the map paper
		var pr: Rect2 = Rect2(Vector2(0, 210), Vector2(size.x, size.y - 210))
		draw_rect(pr, paper)
		var kinds: Array = ["perk", "wall_buy", "ammo_box", "door", "crate_spot", "crucible", "workbench", "trap", "bank",
			"power_switch", "lift", "objective", "powerup", "boss"]
		var cols: Dictionary = {"door": "#5b3a1e", "perk": "#9e1b17", "wall_buy": "#2a2118", "ammo_box": "#4b5320",
			"crate_spot": "#7a4a12", "crucible": "#6a2a8a", "workbench": "#3c4a5a", "trap": "#b04a10", "power_switch": "#b08a10",
			"lift": "#2a2118", "objective": "#7d3fc9", "powerup": "#e0a400", "boss": "#9e1b17", "bank": "#2a2118", "player": "#9e1b17"}
		for row: int in 2:
			var s: float = 16.0 * (1.0 if row == 0 else 1.4)
			var y: float = 250.0 + float(row) * 70.0
			for i: int in kinds.size():
				var k: String = kinds[i]
				var o: Dictionary = {"sub": "hawkeye_brandy"} if k == "perk" and row == 1 else {}
				MapIcons.draw(self, k, Vector2(40.0 + float(i) * 70.0, y), s, Color(str(cols.get(k, "#444444"))), o)
				draw_string(f, Vector2(18.0 + float(i) * 70.0, y + 34.0), k.left(9), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#2a2118"))
		# doors: closed / open / locked / unpowered, and a dim (no power) perk
		var y2: float = 420.0
		var dc: Color = Color("#5b3a1e")
		MapIcons.draw(self, "door", Vector2(40, y2), 16.0 * 1.4 * 0.8, dc, {})
		MapIcons.draw(self, "door", Vector2(110, y2), 16.0 * 1.4 * 0.8, Color("#7a6a4f"), {"open": true})
		MapIcons.draw(self, "door", Vector2(180, y2), 16.0 * 1.4 * 0.8, dc, {"locked": true})
		MapIcons.draw(self, "perk", Vector2(250, y2), 16.0 * 1.4, Color("#9e1b17", 0.5), {"sub": "marathon_malt"})
		MapIcons.draw(self, "objective", Vector2(320, y2), 16.0 * 1.4 * 0.95, Color("#7d3fc9", 0.45), {"up": true})
		# the squad, marks, the player
		var sq: Array = [["bot", "#3f7fbf", "P"], ["bot", "#d0453a", "D"], ["bot", "#4f9a3a", "W"], ["jakub", "#c9a227", "J"], ["ally", "#8a5ac0", "M"]]
		for i: int in sq.size():
			MapIcons.draw(self, str(sq[i][0]), Vector2(420.0 + float(i) * 60.0, y2), 16.0 * 1.4, Color(str(sq[i][1])), {"initial": str(sq[i][2])})
		var marks: Array = ["go", "defend", "danger", "regroup", "note", "buy", "collect"]
		var mcol: Dictionary = {"go": "#2f6fd6", "defend": "#2e8b3a", "danger": "#c4241c", "regroup": "#d9a21b", "note": "#5a4a3a", "buy": "#b8860b", "collect": "#7d3fc9"}
		for i: int in marks.size():
			MapIcons.draw(self, "marker", Vector2(760.0 + float(i) * 60.0, y2), 16.0 * 1.4 * 1.1, Color(str(mcol[marks[i]])), {"mark": marks[i]})
		MapIcons.draw_player(self, Vector2(200, 560), Vector2(0.6, -1.0), 16.0 * 1.4 * 1.15, Color("#9e1b17"))
		MapIcons.draw_player(self, Vector2(420, 560), Vector2.UP, 16.0 * 1.15, Color("#9e1b17"))
		# a stack: the player inside the squad (the before shots buried the arrow)
		var c: Vector2 = Vector2(700, 580)
		MapIcons.draw(self, "bot", c + Vector2(-10, 6), 16.0 * 1.4, Color("#3f7fbf"), {"initial": "P"})
		MapIcons.draw(self, "bot", c + Vector2(12, 2), 16.0 * 1.4, Color("#d0453a"), {"initial": "D"})
		MapIcons.draw_player(self, c, Vector2(1, -0.3), 16.0 * 1.4 * 1.15, Color("#9e1b17"))
		# badges and the legend glyphs
		var bx: float = 900.0
		for id: String in ["lock", "check", "no_power"]:
			GLIcons.token(self, "perk_spot", Vector2(bx, 580), 30.0, Color("#9e1b17"))
			GLIcons.badge(self, id, Vector2(bx, 580), 30.0, GLIcons.dark() if id != "check" else Color("#2e6b30"))
			bx += 70.0
		var lx: float = 40.0
		for e: Variant in GLIcons.legend():
			var row2: Array = e
			GLIcons.draw(self, str(row2[0]), Vector2(lx, 680), 22.0, Color("#2a2118"))
			lx += 40.0
		for id2: String in ["sherman", "jet", "horse", "motorcycle", "ladder", "zip_line", "quest", "intel"]:
			GLIcons.token(self, id2, Vector2(lx, 680), 30.0, GLIcons.tint(id2))
			lx += 44.0
