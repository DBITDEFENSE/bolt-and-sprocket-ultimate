extends GutTest
## UPDATE 37 (T-432 / T-433): the one icon set. Every id in data/gravelight/icons.json loads as an SVG and rasterizes
## (its accent layer too) at the sizes the game draws; every tonic in perks.json has an icon (and PerkCap draws it);
## every legend entry, map kind and mark kind points at an icon; every SVG ships raw in an export (its .import says
## "keep"); the map hooks leave B&S (and no match) to MapIcons' own drawing.


func test_every_icon_loads() -> void:
	GLIcons.reload()
	var ids: PackedStringArray = GLIcons.ids()
	assert_gt(ids.size(), 45, "the set has the ids the work order lists")
	for id: String in ids:
		var path: String = GLIcons.svg_path(id)
		assert_true(FileAccess.file_exists(path), "%s: %s exists" % [id, path])
		for px: int in [12, 24, 64]:
			var img: Image = GLIcons.image(id, px)
			assert_not_null(img, "%s rasterizes at %d px" % [id, px])
			if img != null:
				assert_almost_eq(img.get_width(), px, 1, "%s is %d px wide" % [id, px])
				assert_true(img.get_used_rect().size.x > 0, "%s draws something at %d px" % [id, px])
		if GLIcons.entry(id).has("accent"):
			assert_true(FileAccess.file_exists(GLIcons.svg_path(id, true)), id + " has its accent layer")
			assert_not_null(GLIcons.image(id, 24, true), id + "'s accent layer rasterizes")
		assert_ne(GLIcons.category(id), "", id + " has a category")
		assert_ne(GLIcons.display_name(id), "", id + " has a name")
	assert_not_null(GLIcons.texture("door", 20.0), "a texture comes back")
	assert_eq(GLIcons.texture("door", 20.0), GLIcons.texture("door", 20.2), "and is cached per pixel size")


func test_the_ids_the_work_order_asks_for() -> void:
	for id: String in ["door", "wall_buy", "perk_spot", "crate", "crucible", "power", "quest", "objective", "intel", "bank",
			"trap", "ladder", "zip_line", "sherman", "jet", "horse", "motorcycle", "player", "bot", "downed",
			"go_here", "defend", "danger", "regroup", "note", "buy", "collect"]:
		assert_true(GLIcons.has(id), id + " is in the set")


func test_every_perk_has_an_icon() -> void:
	var perks: Dictionary = GLData.table("perks")["perks"]
	for id: String in perks.keys():
		assert_true(GLIcons.has(id), id + " has an icon")
		assert_eq(GLIcons.category(id), "tonic", id + " is a tonic icon")
		assert_true(PerkCap.has_glyph(StringName(id)), id + ": the cap draws the icon")
	for g: String in PerkCap.GLYPHS:
		assert_true(GLIcons.has(g), g + " (PerkCap.GLYPHS) is in the set")


func test_no_legend_entry_lacks_an_icon() -> void:
	var colors: Dictionary = (GLData.load_json("res://data/maps/minimap.json").get("icons", {}) as Dictionary).get("ink", {})
	var rows: Array = GLIcons.legend()
	assert_gt(rows.size(), 10, "the key has its rows")
	for r: Variant in rows:
		var row: Array = r
		assert_eq(row.size(), 3, "[icon, kind, word]: %s" % [row])
		assert_true(GLIcons.has(str(row[0])), "the key's %s has an icon" % row[2])
		assert_ne(str(row[2]), "", "and a word")
		var kind: String = str(row[1])
		if kind != "" and kind != "bot":
			assert_true(colors.has(kind), "the key's %s takes the map colour of %s" % [row[2], kind])


func test_map_kinds_and_marks_point_at_icons() -> void:
	for kind: String in (GLIcons.cfg().get("map_kinds", {}) as Dictionary).keys():
		assert_true(GLIcons.has(GLIcons.for_map_kind(kind)), "the map kind %s has an icon" % kind)
	var marks: Dictionary = GLData.load_json("res://data/maps/marks.json").get("colors", {})
	assert_false(marks.is_empty(), "marks.json has its kinds")
	for k: String in marks.keys():
		assert_true(GLIcons.has(GLIcons.for_mark(k)), "the mark kind %s has a glyph" % k)
	for k2: String in MapIcons.MARK_LETTERS.keys():
		assert_true(GLIcons.has(GLIcons.for_mark(k2)), "MapIcons' mark %s has a glyph" % k2)


func test_svgs_ship_raw() -> void:
	var dir: String = str(GLIcons.cfg().get("dir", ""))
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".svg"):
			continue
		var imp: String = FileAccess.get_file_as_string(dir.path_join(f + ".import"))
		assert_true(imp.contains("importer=\"keep\""), f + ": its .import keeps the file as is (FileAccess reads it in an export)")
	assert_true(FileAccess.file_exists(dir.path_join("LICENSE.txt")) and FileAccess.file_exists(dir.path_join("SOURCE.txt")), "the folder has its licence")


func test_hooks_pass_on_without_a_gravelight_match() -> void:
	GLIcons.always = false
	assert_null(MapState.current(), "no match in a unit test")
	assert_false(GLIcons.map_hook(null, "perk", Vector2.ZERO, 16.0, Color.RED, {}), "no match: MapIcons draws")
	assert_false(GLIcons.player_hook(null, Vector2.ZERO, Vector2.UP, 16.0, Color.RED), "nor the player")
	assert_false(GLIcons.map_hook(null, "zombie", Vector2.ZERO, 16.0, Color.RED, {}), "zombies are never the set's")


func test_screen_scale_outside_the_tree() -> void:
	assert_eq(GLIcons.screen_scale(null), 1.0)
	var c: Control = Control.new()
	assert_eq(GLIcons.screen_scale(c), 1.0, "a control not in the tree draws at 1:1")
	c.free()
