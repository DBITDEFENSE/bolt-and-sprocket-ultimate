extends GutTest
## UPDATE 25 section 7 (T-356): the weapon bar across the top of the HUD (gravelight/ui/weapon_bar.gd), its baked
## silhouettes, the `weapon_bar` setting, and its place next to the minimap and the boss bars.

const PID: int = 1

var _saved_mode: Variant
var _saved_classic: Variant


func before_each() -> void:
	_saved_mode = GLSettings.values.get("weapon_bar", "top")
	_saved_classic = GLSettings.values.get("classic_hud", false)
	GLSettings.values["weapon_bar"] = "top"
	GLSettings.values["classic_hud"] = false
	GameState.player_ids = [PID]
	PerkManager.reset_match()


func after_each() -> void:
	GLSettings.values["weapon_bar"] = _saved_mode
	GLSettings.values["classic_hud"] = _saved_classic
	PerkManager.reset_match()
	WeaponBar.layout_rect = Rect2()
	WeaponBar.layout_bottom = 0.0


func _player(parent: Node = null) -> Player:
	var p: Player = Player.new()
	p.player_id = PID
	(parent if parent != null else self).add_child(p)
	if parent == null:
		autofree(p)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return p


func _bar(p: Player) -> WeaponBar:
	var b: WeaponBar = WeaponBar.new()
	b.player = p
	add_child_autofree(b)
	return b


func _gun_cells(b: WeaponBar) -> Array:
	return b.cells.filter(func(c: Dictionary) -> bool: return c["kind"] in ["gun", "empty"])


# ---------------------------------------------------------------- the pictures

func test_one_picture_per_weapon_melee_and_grenade() -> void:
	var ids: PackedStringArray = []
	for k: Variant in (GLData.table("weapons")["weapons"] as Dictionary).keys():
		ids.append(String(k))
	ids.append_array(["trench_knife", "etool", "frag", "gramophone"])
	assert_gte(ids.size(), 35)
	for id: String in ids:
		assert_true(FileAccess.file_exists("res://assets/ours/ui/weapon_bar/%s.png" % id), id + ".png exists")
		assert_not_null(WeaponBar.icon(StringName(id)), id + " loads")
	for up: Variant in (GLData.table("weapons")["upgraded"] as Dictionary).keys():
		assert_not_null(WeaponBar.icon(StringName(up)), "%s uses its base picture" % up)


# ---------------------------------------------------------------- the model

func test_two_slots_three_with_packmule() -> void:
	var p: Player = _player()
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	assert_eq(_gun_cells(b).size(), 2, "two slots")
	assert_eq(str(_gun_cells(b)[1]["kind"]), "empty", "the second is empty at the start")
	PerkManager.grant(PID, &"packmule_porter")
	b._process(0.0)
	assert_eq(_gun_cells(b).size(), 3, "Packmule adds the third")
	PerkManager.reset_match()
	b._process(0.0)
	assert_eq(_gun_cells(b).size(), 2, "and losing it takes it away")


func test_active_highlight_follows_the_swap() -> void:
	var p: Player = _player()
	p.weapons.give_weapon(&"mp40")
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	var g: Array = _gun_cells(b)
	assert_eq(p.weapons.current_index, 1)
	assert_false(bool(g[0]["active"]))
	assert_true(bool(g[1]["active"]))
	p.weapons.current_index = 0
	b._process(0.0)
	g = _gun_cells(b)
	assert_true(bool(g[0]["active"]))
	assert_false(bool(g[1]["active"]))


func test_ammo_follows_fire_and_reload() -> void:
	var p: Player = _player()
	var w: WeaponInstance = p.weapons.current()
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	assert_eq(str(_gun_cells(b)[0]["ammo"]), "%d | %d" % [w.mag, w.reserve])
	w.mag -= 3
	b._process(0.0)
	assert_eq(str(_gun_cells(b)[0]["ammo"]), "%d | %d" % [w.mag, w.reserve], "a shot shows")
	var before: int = w.reserve
	w.reserve -= 3
	w.mag += 3
	b._process(0.0)
	assert_eq(str(_gun_cells(b)[0]["ammo"]), "%d | %d" % [w.mag, before - 3], "a reload shows")
	w.mag = 1
	b._process(0.0)
	assert_true(bool(_gun_cells(b)[0]["low"]), "low ammo is flagged (and drawn red)")


func test_crucible_pips_follow_the_tier() -> void:
	var p: Player = _player()
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	assert_eq(int(_gun_cells(b)[0]["pips"]), 0)
	for t: int in [1, 2, 3]:
		p.weapons.current().tier = t
		b._process(0.0)
		assert_eq(int(_gun_cells(b)[0]["pips"]), t, "tier %d" % t)
	assert_eq(WeaponInstance.max_tier(), 3)


func test_melee_and_grenades_at_the_end() -> void:
	var p: Player = _player()
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	var ks: Array = b.cells.map(func(c: Dictionary) -> String: return str(c["kind"]))
	assert_eq(ks.slice(-2), ["melee", "nade"])
	assert_eq(str(b.cells[-2]["id"]), "trench_knife")
	p.weapons.grenades = 3
	p.weapons.give_tactical(&"gramophone")
	b._process(0.0)
	assert_eq(str(b.cells[-2]["ammo"]), "x3")
	assert_eq(str(b.cells[-1]["kind"]), "tactical")


func test_wonder_weapon_state_shows_as_a_tag() -> void:
	var p: Player = _player()
	p.weapons.give_weapon(&"ashlight")
	var w: WeaponInstance = p.weapons.current()
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	var heat_ok: bool = w.can_overheat()
	if heat_ok:
		w.heat = w.f("overheat_seconds", 8.0) * 0.5
		b._process(0.0)
		assert_true(str(_gun_cells(b)[1]["tag"]).begins_with("HEAT"), "heat shows what the corner readout shows")
		w.overheat_lockout = 1.0
		b._process(0.0)
		assert_eq(str(_gun_cells(b)[1]["tag"]), "OVERHEATED")
	else:
		pass_test("ashlight does not overheat here")


func test_last_stand_shows_the_pistol_only() -> void:
	var p: Player = _player()
	p.weapons.give_weapon(&"mp40")
	PerkManager.grant(PID, &"packmule_porter")
	p.weapons.give_weapon(&"kar98k")
	var b: WeaponBar = _bar(p)
	b._process(0.0)
	assert_eq(_gun_cells(b).size(), 3)
	p.weapons.enter_last_stand()
	b._process(0.0)
	var g: Array = _gun_cells(b)
	assert_eq(g.size(), p.weapons.slots.size(), "only what the holder carries now")
	for c: Dictionary in g:
		assert_eq(WeaponInstance.create(StringName(c["id"])).weapon_class(), &"pistol")


func test_carry_limit_and_carried_body_grey_the_guns() -> void:
	var p: Player = _player()
	p.weapons.give_weapon(&"mp40")
	var b: WeaponBar = _bar(p)
	p.weapons.carry_limited = true
	b._process(0.0)
	var g: Array = _gun_cells(b)
	assert_false(bool(g[0]["grey"]), "the pistol stays")
	assert_true(bool(g[1]["grey"]), "the SMG greys")
	p.weapons.carry_limited = false
	p.carry_no_weapons = true
	b._process(0.0)
	for c: Dictionary in _gun_cells(b):
		assert_true(bool(c["grey"]))


# ---------------------------------------------------------------- the setting

func test_setting_values_show_and_hide_the_right_things() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	add_child_autofree(vp)
	var p: Player = _player(vp)
	var hud: Hud = Hud.new()
	vp.add_child(hud)
	hud.setup(p)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: WeaponBar = hud.get("_bar") as WeaponBar
	var wl: Label = hud.get("_weapon_label") as Label
	var al: Label = hud.get("_ammo_label") as Label
	var nl: Label = hud.get("_nade_label") as Label
	var sl: Label = hud.get("_scrip_label") as Label
	for mode: String in ["top", "corner", "off"]:
		GLSettings.values["weapon_bar"] = mode
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(bar.visible, mode == "top", "%s: the bar" % mode)
		for l: Label in [wl, al, nl]:
			assert_eq(l.visible, mode == "corner", "%s: the corner readout" % mode)
		assert_true(sl.visible, "%s: Scrip stays" % mode)
		assert_eq(WeaponBar.layout_bottom > 0.0, mode == "top", "%s: the bottom edge is published only while shown" % mode)


# ---------------------------------------------------------------- the place

func _layout_case(size: Vector2i, tr: bool) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	GLSettings.values["minimap_position"] = "tr" if tr else "tl"
	var p: Player = _player(vp)
	p.weapons.give_weapon(&"mp40")
	PerkManager.grant(PID, &"packmule_porter")
	p.weapons.give_weapon(&"kar98k")
	p.weapons.give_tactical(&"gramophone")
	var hud: Hud = Hud.new()
	vp.add_child(hud)
	hud.setup(p)
	var boss: BossHud = BossHud.new()
	vp.add_child(boss)
	boss.add_bar("a", Node.new(), "A", "a")
	boss.add_bar("b", Node.new(), "B", "b")
	for i: int in 3:
		await get_tree().process_frame
	var bar: WeaponBar = hud.get("_bar") as WeaponBar
	# no map in a unit test, so the minimap stays hidden: publish the rect it has (bezel 282 px, labels to ~340 px) at the HUD grid
	var mg: Vector2 = MenuKit.hud_margin(Vector2(size))
	var mmx: float = (float(size.x) - mg.x + 16.0 - 282.0) if tr else (mg.x - 16.0)
	Minimap.layout_rect = Rect2(mmx, mg.y - 16.0, 282.0, 340.0)
	bar._process(0.0)
	boss._process(0.0)
	var r: Rect2 = WeaponBar.layout_rect
	var tag: String = "%dx%d %s" % [size.x, size.y, "tr" if tr else "tl"]
	assert_gt(r.size.x, 0.0, tag + ": the bar is placed")
	assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(r), tag + ": on screen")
	var mm: Rect2 = Minimap.layout_rect
	assert_false(r.intersects(mm), tag + ": clear of the minimap %s vs %s" % [r, mm])
	var bars: Control = boss.get("_bars") as Control
	var br: Rect2 = Rect2(bars.global_position, bars.size)
	assert_false(r.intersects(br), tag + ": clear of the boss bars %s vs %s" % [r, br])
	assert_gte(bars.global_position.y, WeaponBar.layout_bottom, tag + ": the boss bars start under it")
	assert_lte(r.end.y, MenuKit.hud_margin(Vector2(size)).y + 80.0, tag + ": stays a slim strip")
	Minimap.layout_rect = Rect2()
	GLSettings.values["minimap_position"] = "tl"


func test_place_1280() -> void:
	await _layout_case(Vector2i(1280, 720), false)


func test_place_1920() -> void:
	await _layout_case(Vector2i(1920, 1080), false)


func test_place_ultrawide() -> void:
	await _layout_case(Vector2i(3440, 1440), false)


func test_place_minimap_right_mirrors() -> void:
	await _layout_case(Vector2i(1280, 720), true)
	await _layout_case(Vector2i(1920, 1080), true)
