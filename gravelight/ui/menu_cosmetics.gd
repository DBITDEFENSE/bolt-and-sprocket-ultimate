class_name MenuCosmetics
extends MenuScreen
## UPDATE 22 section 5 (T-302; docs/u22/t302_outfits.md): the Customize pages besides the Player Card. One page per
## section, the same shape for all: the pickers on the left (locked items greyed with their unlock rule in plain words),
## the 3D preview on the right (MenuModelView, rotatable: drag it, or the Rotate buttons), Save at the top.
##   outfit   Outfits: a tab per survivor, their outfits; the survivor turns in the chosen one.
##   camo     Camos: pick a weapon, then a camo earned on it ("Best earned" = the mastery chain's pick).
##   charm    Charms: pick a weapon, then the charm that hangs on it (or none).
##   stamp    Kill Stamps: pick a weapon, then the ink of its kill tally (or none: a clean gun).
##   gesture  Gestures: the four slots of the gesture wheel (section 7 plays them in a match).
##   chalk    Chalk Marks: the mark you leave on walls (section 7 draws it in a match).
## Every choice is a draft until Save: Save writes the profile (outfits, weapon_cosmetics, gestures, chalk) through
## ProfileSave's checked setters, saves it and calls Net.send_identity(), so in a lobby the other peers see the change
## at once. Nothing here changes a match: cosmetics only (Classic Rules never touches them).

const SECTION_TITLES: Dictionary = {"outfit": "Outfits", "camo": "Camos", "charm": "Charms", "stamp": "Kill Stamps",
	"gesture": "Gestures", "chalk": "Chalk Marks"}
const SECTION_LINES: Dictionary = {
	"outfit": "What each survivor wears. Your squad sees it in the lobby and in the match.",
	"camo": "The camo each weapon shows, to you and your squad.",
	"charm": "A small keepsake that hangs off each weapon and swings as you move.",
	"stamp": "Each weapon keeps a tally of its kills, stamped on the stock in the ink you choose.",
	"gesture": "The four gestures on your wheel.",
	"chalk": "The mark you leave on walls.",
}
const SIDE_W: float = 560.0
const VIEW_SIZE: Vector2i = Vector2i(520, 420)
const ROTATE_STEP: float = 0.5

var section: String = "outfit"
## The edits not yet saved: {outfits: {survivor: id}, weapons: {base: {camo, charm, stamp}}, gestures: [4], chalk: id}.
var draft: Dictionary = {}
var survivor: String = "dutch"
var weapon: String = "m1911"
var view: MenuModelView = null
var saved: int = 0
var _status: String = ""
var _info: Label = null


func _init(which: String = "outfit") -> void:
	section = which if SECTION_TITLES.has(which) else "outfit"
	super(str(SECTION_TITLES[section]))
	subtitle = str(SECTION_LINES[section])
	draft = draft_from_profile(ProfileSave.profile)
	var fav: String = str((ProfileSave.profile.get("card", {}) as Dictionary).get("favorite", "")) if ProfileSave.profile.get("card", {}) is Dictionary else ""
	survivor = fav if Cosmetics.SURVIVORS.has(fav) else "dutch"
	var weps: Array = weapon_list()
	if not weps.is_empty():
		weapon = str(weps[0])


## The editable copy of a profile's cosmetics.
static func draft_from_profile(p: Dictionary) -> Dictionary:
	var outs: Dictionary = {}
	var po: Dictionary = p.get("outfits", {}) if p.get("outfits", {}) is Dictionary else {}
	for s: String in Cosmetics.SURVIVORS:
		var o: String = str(po.get(s, "default"))
		outs[s] = o if Cosmetics.outfit_fits(s, o) else "default"
	var weps: Dictionary = {}
	var pw: Dictionary = p.get("weapon_cosmetics", {}) if p.get("weapon_cosmetics", {}) is Dictionary else {}
	for w: Variant in pw.keys():
		if pw[w] is Dictionary:
			var e: Dictionary = pw[w]
			weps[str(w)] = {"camo": str(e.get("camo", "")), "charm": str(e.get("charm", "")), "stamp": str(e.get("stamp", ""))}
	var g: Array = (p.get("gestures", []) as Array).duplicate() if p.get("gestures", null) is Array else []
	var dg: Array = Cosmetics.default_list("gesture", PlayerIdentity.GESTURE_SLOTS)
	while g.size() < dg.size():
		g.append(dg[g.size()])
	return {"outfits": outs, "weapons": weps, "gestures": g.slice(0, PlayerIdentity.GESTURE_SLOTS),
		"chalk": str(p.get("chalk", Cosmetics.default_of("chalk")))}


## The weapons a weapon page lists: the ones you have kills with first (most first), then the rest in table order.
static func weapon_list() -> Array:
	var weps: Dictionary = GLData.table("weapons")["weapons"]
	var wk: Dictionary = ProfileSave.profile.get("weapon_kills", {}) if ProfileSave.profile.get("weapon_kills", {}) is Dictionary else {}
	var used: Array = []
	var rest: Array = []
	for w: Variant in weps.keys():
		if int(wk.get(w, 0)) > 0:
			used.append(str(w))
		else:
			rest.append(str(w))
	used.sort_custom(func(a: String, b: String) -> bool: return int(wk.get(a, 0)) > int(wk.get(b, 0)))
	return used + rest


static func weapon_name(w: String) -> String:
	var row: Variant = (GLData.table("weapons")["weapons"] as Dictionary).get(w, {})
	return str((row as Dictionary).get("name", w.capitalize())) if row is Dictionary else w.capitalize()


## The plain words for how to unlock an item ("" when it's open).
static func rule_text(kind: String, id: String) -> String:
	if kind == "camo":
		var row: Dictionary = Cosmetics.row("camo", id)
		match str(row.get("kind", "")):
			"kills":
				for t: Variant in (GLData.load_json("res://data/gravelight/progression.json").get("camos", {}) as Dictionary).get("thresholds", []):
					if str((t as Dictionary).get("id", "")) == id:
						return "Get %d kills with this weapon" % int((t as Dictionary).get("kills", 0))
			"meta":
				return "Earn Gold on every weapon"
			"challenge":
				return "%s: %d with this weapon" % [str(row.get("name", id)), int(row.get("target", 1))]
			"class_mastery":
				return "Earn Gold on every weapon of its class"
			"store":   # UPDATE 30 (T-399)
				return CardUnlocks.STORE_RULE_TEXT
		return "Earn it on this weapon"
	var r: String = CardUnlocks.rule_text(kind, id)
	return r if r != "" else "Locked"


# ================================================================== layout

func build_header() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Tabs"
	row.add_theme_constant_override("separation", 10)
	header.add_child(row)
	match section:
		"outfit", "gesture":
			if section == "outfit":
				for s: String in Cosmetics.SURVIVORS:
					var b: Button = MenuKit.button(("> " if s == survivor else "") + s.capitalize(), _pick_survivor.bind(s), 20)
					b.name = "Tab_" + s
					b.icon = PlayerCard.art_texture("portrait", s, Vector2i(40, 40))
					row.add_child(b)
		"camo", "charm", "stamp":
			var items: PackedStringArray = []
			var weps: Array = weapon_list()
			var sel: int = 0
			for i: int in weps.size():
				var k: int = ProfileSave.weapon_kills(StringName(str(weps[i])))
				items.append(weapon_name(str(weps[i])) + ("   (%d kills)" % k if k > 0 else ""))
				if str(weps[i]) == weapon:
					sel = i
			var ob: OptionButton = MenuKit.options(items, sel, _pick_weapon_index.bind(weps))
			ob.name = "WeaponPick"
			row.add_child(MenuKit.label("Weapon", 20, MenuKit.PAPER))
			row.add_child(ob)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var save_b: Button = MenuKit.button("Save", save, 22, "ui_confirm")
	save_b.name = "Save"
	row.add_child(save_b)


func build_side() -> Control:
	var p: PanelContainer = PanelContainer.new()
	p.name = "PreviewPanel"
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.045, 0.72)
	sb.border_color = MenuKit.BRASS_DARK
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(SIDE_W, 0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	view = MenuModelView.new(VIEW_SIZE)
	view.name = "Preview"
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.make_interactive()
	v.add_child(view)
	var rot: HBoxContainer = HBoxContainer.new()
	rot.name = "Rotate"
	rot.alignment = BoxContainer.ALIGNMENT_CENTER
	rot.add_theme_constant_override("separation", 10)
	v.add_child(rot)
	var l: Button = MenuKit.button("< Turn", func() -> void: view.nudge(-ROTATE_STEP), 18)
	l.name = "TurnLeft"
	rot.add_child(l)
	rot.add_child(MenuKit.label("drag to turn", 16, MenuKit.DIM))
	var r: Button = MenuKit.button("Turn >", func() -> void: view.nudge(ROTATE_STEP), 18)
	r.name = "TurnRight"
	rot.add_child(r)
	_info = MenuKit.para("", 19, MenuKit.PAPER)
	_info.name = "Info"
	_info.custom_minimum_size = Vector2(SIDE_W - 30.0, 0)
	v.add_child(_info)
	_refresh_preview()
	return p


func page_key() -> String:
	return "%s|%s|%s" % [section, survivor, weapon]


func build() -> void:
	if _status != "":
		content.add_child(MenuKit.para(_status, 18, MenuKit.GOLD))
	match section:
		"outfit":
			var rows: Array = [{"id": "default", "name": "Standard Issue", "subtitle": "%s's own kit" % survivor.capitalize()}]
			for id: Variant in Cosmetics.outfits_for(survivor):
				if str(id) != "default":
					rows.append(Cosmetics.row("outfit", str(id)))
			_grid("outfit", rows, str((draft["outfits"] as Dictionary).get(survivor, "default")))
		"camo":
			var rows2: Array = [{"id": "", "name": "Best earned", "subtitle": "The best camo this weapon has earned (%s)" % _camo_name(String(ProfileSave.camo_for(StringName(weapon))))}]
			rows2.append_array(Cosmetics.rows("camo"))
			_grid("camo", rows2, _wdraft("camo"))
		"charm":
			var rows3: Array = [{"id": "", "name": "No charm"}]
			rows3.append_array(Cosmetics.rows("charm"))
			_grid("charm", rows3, _wdraft("charm"))
		"stamp":
			var rows4: Array = [{"id": "", "name": "No tally", "subtitle": "A clean gun"}]
			rows4.append_array(Cosmetics.rows("stamp"))
			content.add_child(MenuKit.para("This weapon's kills: %d" % ProfileSave.weapon_kills(StringName(weapon)), 17, MenuKit.DIM))
			_grid("stamp", rows4, _wdraft("stamp"))
		"gesture":
			_build_gestures()
		"chalk":
			_grid("chalk", Cosmetics.rows("chalk"), str(draft["chalk"]))


func _camo_name(id: String) -> String:
	if id == "":
		return "none yet"
	return str(Cosmetics.row("camo", id).get("name", id.capitalize()))


## Whether an item is open for the page (a camo: earned on this weapon; anything else: cosmetic_unlocked).
func item_open(kind: String, id: String) -> bool:
	if id == "" or (kind == "outfit" and id == "default"):
		return true
	if kind == "camo":
		return ProfileSave.camo_unlocked_on(StringName(weapon), id)
	return ProfileSave.cosmetic_unlocked(kind, id)


func _grid(kind: String, rows: Array, chosen: String) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "Grid_" + kind
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	var n_open: int = 0
	for r: Variant in rows:
		var row: Dictionary = r
		var id: String = str(row.get("id", ""))
		var open: bool = item_open(kind, id)
		n_open += 1 if open else 0
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(230, 0)
		cell.add_theme_constant_override("separation", 2)
		var b: Button = Button.new()
		b.name = "Pick_" + (id if id != "" else "none")
		var nm: String = ProfileSave.cosmetic_name(kind, id) if id != "" and id != "default" and Cosmetics.known(kind, id) else str(row.get("name", id))
		b.text = ("> " if id == chosen else "") + nm
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(230, 44)
		if kind == "stamp" and id != "":
			b.icon = _swatch(WeaponCosmetics.ink_of(id))
		elif kind == "camo" and id != "":
			var cl: Dictionary = WeaponModels.camo_look(StringName(id))
			if not cl.is_empty():
				b.icon = _swatch(cl["tint"] as Color)
		b.disabled = not open
		if not open:
			b.modulate = Color(0.45, 0.45, 0.45)
		b.pressed.connect(_choose.bind(kind, id))
		b.focus_entered.connect(_hover.bind(kind, id))
		cell.add_child(b)
		var sub: String = str(row.get("subtitle", ""))
		if not open:
			var rule: Label = MenuKit.para(rule_text(kind, id), 14, MenuKit.DIM)
			rule.name = "Rule"
			rule.custom_minimum_size = Vector2(230, 0)
			cell.add_child(rule)
			var store_item: String = StoreCatalog.item_for(kind, id)
			if store_item != "":   # UPDATE 30 (T-399): a locked item the Store sells: the way there
				var sb: Button = MenuKit.button("See it in the Store", open_store.bind(store_item), 15)
				sb.name = "ToStore_" + id
				cell.add_child(sb)
		elif sub != "" and not (bool(row.get("sealed", false)) and not open):
			var sl: Label = MenuKit.para(sub, 14, MenuKit.DIM.lightened(0.1))
			sl.custom_minimum_size = Vector2(230, 0)
			cell.add_child(sl)
		flow.add_child(cell)
	content.add_child(MenuKit.para("%d of %d unlocked" % [n_open, rows.size()], 16, MenuKit.DIM))
	content.add_child(flow)


## UPDATE 30 (T-399): opens the Store over this page on `store_item`; what was bought there is open here when it closes.
func open_store(store_item: String) -> MenuStore:
	var st: MenuStore = MenuStore.new(store_item)
	st.name = "Store"
	add_child(st)
	var before: Dictionary = draft_from_profile(ProfileSave.profile)
	st.closed.connect(func() -> void:
		if st.changed > 0:   # T-403: only what the Store equipped joins the draft; edits not yet saved here stay
			draft = merge_profile_changes(draft, before, draft_from_profile(ProfileSave.profile))
		_refresh_preview()
		rebuild(true))
	return st


## T-403 (pure): the draft with every choice the profile changed between `before` and `after` (both
## draft_from_profile shapes) taken over, and every other choice left as the draft has it. A purchase changes no
## choice (it only unlocks), so after the Store only what it equipped moves.
static func merge_profile_changes(d: Dictionary, before: Dictionary, after: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	var bo: Dictionary = before.get("outfits", {})
	for s: Variant in (after.get("outfits", {}) as Dictionary).keys():
		if str(after["outfits"][s]) != str(bo.get(s, "")):
			(out["outfits"] as Dictionary)[s] = after["outfits"][s]
	var bw: Dictionary = before.get("weapons", {})
	for w: Variant in (after.get("weapons", {}) as Dictionary).keys():
		var aw: Dictionary = after["weapons"][w]
		var pw: Dictionary = bw.get(w, {}) if bw.get(w, null) is Dictionary else {}
		for slot: Variant in aw.keys():
			if str(aw[slot]) != str(pw.get(slot, "")):
				var all: Dictionary = out["weapons"]
				if not (all.get(w, null) is Dictionary):
					all[w] = {"camo": "", "charm": "", "stamp": ""}
				(all[w] as Dictionary)[slot] = aw[slot]
	var bg: Array = before.get("gestures", [])
	var ag: Array = after.get("gestures", [])
	var og: Array = out["gestures"]
	for i: int in mini(ag.size(), og.size()):
		if i >= bg.size() or str(ag[i]) != str(bg[i]):
			og[i] = ag[i]
	if str(after.get("chalk", "")) != str(before.get("chalk", "")):
		out["chalk"] = after["chalk"]
	return out


static var _swatches: Dictionary = {}


static func _swatch(c: Color) -> Texture2D:
	var key: String = c.to_html()
	if not _swatches.has(key):
		var img: Image = Image.create(28, 28, false, Image.FORMAT_RGBA8)
		img.fill(Color(c.r, c.g, c.b, 1.0).clamp())
		_swatches[key] = ImageTexture.create_from_image(img)
	return _swatches[key]


func _build_gestures() -> void:
	content.add_child(MenuKit.para("Your wheel holds four gestures. Hold the gesture key in a match to pick one.", 18, MenuKit.DIM))
	var rows: Array = Cosmetics.rows("gesture")
	for slot: int in PlayerIdentity.GESTURE_SLOTS:
		var items: PackedStringArray = []
		var sel: int = 0
		for i: int in rows.size():
			var id: String = str((rows[i] as Dictionary)["id"])
			var nm: String = ProfileSave.cosmetic_name("gesture", id)
			if not item_open("gesture", id):
				nm += "   (locked: %s)" % rule_text("gesture", id)
			items.append(nm)
			if slot < (draft["gestures"] as Array).size() and id == str((draft["gestures"] as Array)[slot]):
				sel = i
		var ob: OptionButton = MenuKit.options(items, sel, _choose_gesture.bind(slot, rows))
		ob.name = "Slot%d" % slot
		for j: int in rows.size():
			ob.set_item_disabled(j, not item_open("gesture", str((rows[j] as Dictionary)["id"])))
		content.add_child(MenuKit.row("Slot %d" % (slot + 1), ob, 160))


# ================================================================== choices

func _wdraft(slot: String) -> String:
	var e: Variant = (draft["weapons"] as Dictionary).get(weapon, {})
	return str((e as Dictionary).get(slot, "")) if e is Dictionary else ""


## The cosmetics the preview gun shows: the draft's camo (blank = best earned), charm, stamp, and the real tally.
func preview_entry() -> Dictionary:
	var camo: String = _wdraft("camo")
	if camo == "":
		camo = String(ProfileSave.camo_for(StringName(weapon)))
	return {"camo": camo, "charm": _wdraft("charm"), "stamp": _wdraft("stamp"), "tally": maxi(ProfileSave.weapon_kills(StringName(weapon)), 1 if section == "stamp" else 0)}


func _pick_survivor(s: String) -> void:
	survivor = s
	_relabel_tabs()
	_refresh_preview()
	rebuild(false, true)


func _relabel_tabs() -> void:
	var row: Node = header.get_node_or_null("Tabs")
	if row == null:
		return
	for b: Node in row.get_children():
		if b is Button and str(b.name).begins_with("Tab_"):
			var key: String = str(b.name).trim_prefix("Tab_")
			(b as Button).text = ("> " if key == survivor else "") + key.capitalize()


func _pick_weapon_index(i: int, weps: Array) -> void:
	pick_weapon(str(weps[clampi(i, 0, weps.size() - 1)]))


func pick_weapon(w: String) -> void:
	weapon = w
	_status = ""
	_refresh_preview()
	rebuild(false, true)


## Picks an item for the page's section (the current survivor / weapon / slot). A locked item is refused.
func _choose(kind: String, id: String) -> void:
	choose(kind, id)


func choose(kind: String, id: String) -> bool:
	if not item_open(kind, id):
		return false
	match kind:
		"outfit":
			(draft["outfits"] as Dictionary)[survivor] = id
		"camo", "charm", "stamp":
			var all: Dictionary = draft["weapons"]
			var e: Dictionary = all.get(weapon, {"camo": "", "charm": "", "stamp": ""})
			e[kind] = id
			all[weapon] = e
		"chalk":
			draft["chalk"] = id
	_status = ""
	_refresh_preview()
	rebuild(true)
	return true


func _choose_gesture(index: int, slot: int, rows: Array) -> void:
	var id: String = str((rows[clampi(index, 0, rows.size() - 1)] as Dictionary)["id"])
	choose_gesture(slot, id)


func choose_gesture(slot: int, id: String) -> bool:
	if not item_open("gesture", id) or slot < 0 or slot >= PlayerIdentity.GESTURE_SLOTS:
		return false
	(draft["gestures"] as Array)[slot] = id
	_refresh_preview()
	return true


func _hover(_kind: String, _id: String) -> void:
	pass


func _refresh_preview() -> void:
	if view == null:
		return
	match section:
		"outfit":
			var o: String = str((draft["outfits"] as Dictionary).get(survivor, "default"))
			view.show_character(survivor, o)
			var r: Dictionary = Cosmetics.row("outfit", o)
			_set_info("%s  -  %s" % [survivor.capitalize(), str(r.get("name", "Standard Issue"))], str(r.get("subtitle", "")))
		"camo", "charm", "stamp":
			var e: Dictionary = preview_entry()
			view.show_weapon(weapon, &"", "", e)
			var bits: PackedStringArray = [_camo_name(str(e["camo"]))]
			if str(e["charm"]) != "":
				bits.append(str(Cosmetics.row("charm", str(e["charm"])).get("name", "")))
			if str(e["stamp"]) != "":
				bits.append("%s tally (%d marks)" % [str(Cosmetics.row("stamp", str(e["stamp"])).get("name", "")), WeaponCosmetics.tally_marks(int(e["tally"]))])
			_set_info(weapon_name(weapon), "  /  ".join(bits))
		"gesture":
			view.show_character(survivor, str((draft["outfits"] as Dictionary).get(survivor, "default")))
			var names: PackedStringArray = []
			for g: Variant in draft["gestures"]:
				names.append(str(Cosmetics.row("gesture", str(g)).get("name", g)))
			_set_info("Gesture wheel", ", ".join(names))
		"chalk":
			show_chalk(str(draft["chalk"]))
			_set_info(str(Cosmetics.row("chalk", str(draft["chalk"])).get("name", "")), "Drawn on a wall in the match (never on an Easter egg or a prompt).")


func _set_info(head: String, line: String) -> void:
	if _info != null:
		_info.text = head + ("\n" + line if line != "" else "")


## The chalk mark on a patch of plaster wall (the mark's art is section 7's: until a row has its picture, its name is
## drawn in chalk letters).
func show_chalk(id: String) -> void:
	var wall: Node3D = Node3D.new()
	wall.name = "ChalkWall"
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.9, 0.6, 0.04)
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.38, 0.33)
	m.roughness = 1.0
	mi.material_override = m
	wall.add_child(mi)
	var lab: Label3D = Label3D.new()
	lab.text = str(Cosmetics.row("chalk", id).get("name", id))
	lab.modulate = Color(0.92, 0.9, 0.84)
	lab.pixel_size = 0.0016
	lab.font_size = 64
	lab.position = Vector3(0, 0, -0.025)
	lab.rotation = Vector3(0, PI, 0)
	lab.width = 520.0
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wall.add_child(lab)
	view.show_node(wall, "chalk|" + id, "sway")


# ================================================================== save

## Writes the draft into the profile through the checked setters (a locked item never lands), saves, and sends the
## identity (in a lobby every peer sees it at once). Returns how many choices were written.
func save() -> int:
	var n: int = apply_draft(draft)
	ProfileSave.save_profile()
	Net.send_identity()
	saved += 1
	draft = draft_from_profile(ProfileSave.profile)
	_status = "Saved. Your squad sees it now."
	_refresh_preview()
	rebuild(true)
	return n


## The draft into ProfileSave.profile (static so tests and the smoke can use it): outfits, weapon cosmetics, the
## gesture wheel, the chalk mark. Locked or unknown ids are skipped.
static func apply_draft(d: Dictionary) -> int:
	var n: int = 0
	for s: Variant in (d.get("outfits", {}) as Dictionary).keys():
		if ProfileSave.set_outfit(str(s), str(d["outfits"][s])):
			n += 1
	for w: Variant in (d.get("weapons", {}) as Dictionary).keys():
		var e: Dictionary = d["weapons"][w]
		for slot: String in ["camo", "charm", "stamp"]:
			if ProfileSave.set_weapon_cosmetic(StringName(str(w)), slot, str(e.get(slot, ""))):
				n += 1
	var g: Array = []
	var dg: Array = Cosmetics.default_list("gesture", PlayerIdentity.GESTURE_SLOTS)
	var src: Array = d.get("gestures", []) as Array
	for i: int in dg.size():
		var id: String = str(src[i]) if i < src.size() else str(dg[i])
		g.append(id if Cosmetics.known("gesture", id) and ProfileSave.cosmetic_unlocked("gesture", id) else str(dg[i]))
	ProfileSave.profile["gestures"] = g
	n += 1
	var c: String = str(d.get("chalk", ""))
	if Cosmetics.known("chalk", c) and ProfileSave.cosmetic_unlocked("chalk", c):
		ProfileSave.profile["chalk"] = c
		n += 1
	return n
