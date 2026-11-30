class_name MenuCardEditor
extends MenuScreen
## UPDATE 22 section 2 (T-301): Customize -> Player Card. The card as your squad sees it, live at the top (large,
## animated when the background is), and the pickers under it: squad tag (PlayerIdentity.clean_tag applied as you
## type), favourite survivor, title, calling card, emblem and the three showcase slots. Locked parts stay listed,
## greyed out, with their unlock rule in plain words (CardUnlocks.rule_text). Save writes the profile (card,
## equipped.calling_card, equipped.emblem) and sends the new identity (Net.send_identity) so the lobby sees it at
## once; Save as PNG writes a 1920 x 1080 and a 1080 x 1920 picture to user://cards/.

const THUMB_CARD: Vector2i = Vector2i(250, 50)
const THUMB_EMBLEM: Vector2i = Vector2i(72, 72)
const SURVIVORS: Array = [["", "None"], ["dutch", "Dutch"], ["peg", "Peg"], ["deacon", "Deacon"], ["wren", "Wren"]]

## The card being edited: {bg, emblem, title, tag, showcase [3], favorite}.
var draft: Dictionary = {}
var preview: PlayerCardView
var _status: String = ""
var _tag_field: LineEdit
var _section: String = "calling_card"


func _init() -> void:
	super("Player Card")
	subtitle = "Your card as your squad sees it in the lobby, on the scoreboard and at the end of a match."
	draft = draft_from_profile(ProfileSave.profile)


## The editable card from a profile dictionary (the equipped background and emblem, the v4 card block).
static func draft_from_profile(p: Dictionary) -> Dictionary:
	var card: Dictionary = p.get("card", {}) if p.get("card", {}) is Dictionary else {}
	var eq: Dictionary = p.get("equipped", {}) if p.get("equipped", {}) is Dictionary else {}
	var sc: Array = (card.get("showcase", ["", "", ""]) as Array).duplicate() if card.get("showcase", null) is Array else ["", "", ""]
	while sc.size() < 3:
		sc.append("")
	var bg: String = str(eq.get("calling_card", ""))
	var em: String = str(eq.get("emblem", ""))
	return {"bg": bg if bg != "" else Cosmetics.default_of("calling_card"), "emblem": em if em != "" else Cosmetics.default_of("emblem"),
		"title": str(card.get("title", "")), "tag": str(card.get("tag", "")), "showcase": sc.slice(0, 3), "favorite": str(card.get("favorite", ""))}


## The identity the draft makes (what everyone would see), from a copy of the profile.
static func identity_for(p: Dictionary, d: Dictionary) -> Dictionary:
	var prof: Dictionary = apply_draft(p.duplicate(true), d)
	return PlayerIdentity.sanitize(PlayerIdentity.build_local(prof))


## Writes the draft into a profile dictionary (returns it). Locked parts are never written: they fall back to what
## the profile had (the editor can't pick them; a hand-edited draft can't sneak them in).
static func apply_draft(p: Dictionary, d: Dictionary) -> Dictionary:
	if not (p.get("equipped", null) is Dictionary):
		p["equipped"] = {}
	if not (p.get("card", null) is Dictionary):
		p["card"] = {"title": "", "tag": "", "showcase": ["", "", ""], "favorite": ""}
	var eq: Dictionary = p["equipped"]
	var card: Dictionary = p["card"]
	if CardUnlocks.unlocked("calling_card", str(d.get("bg", "")), p) and Cosmetics.known("calling_card", str(d.get("bg", ""))):
		eq["calling_card"] = str(d["bg"])
	if CardUnlocks.unlocked("emblem", str(d.get("emblem", "")), p) and Cosmetics.known("emblem", str(d.get("emblem", ""))):
		eq["emblem"] = str(d["emblem"])
	var t: String = str(d.get("title", ""))
	if t == "" or (Cosmetics.known("title", t) and CardUnlocks.unlocked("title", t, p)):
		card["title"] = t
	card["tag"] = PlayerIdentity.clean_tag(str(d.get("tag", "")))
	var sc: Array = []
	for v: Variant in (d.get("showcase", []) as Array).slice(0, 3):
		var id: String = str(v)
		sc.append(id if id == "" or (PlayerIdentity.is_showcase_id(id) and CardUnlocks.unlocked("showcase", id, p)) else "")
	while sc.size() < 3:
		sc.append("")
	card["showcase"] = sc
	var fav: String = str(d.get("favorite", ""))
	card["favorite"] = fav if fav == "" or Cosmetics.SURVIVORS.has(fav) else ""
	return p


func display_name() -> String:
	return Net.label_name(Net.local_player_id())


func build_header() -> void:
	preview = PlayerCardView.new()
	preview.name = "Preview"
	header.add_child(preview)
	_refresh_preview()
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	header.add_child(row)
	for s: Array in [["Calling card", "calling_card"], ["Emblem", "emblem"], ["Title", "title"], ["Showcase", "showcase"], ["Tag and survivor", "tag"]]:
		var b: Button = MenuKit.button(("> " if _section == s[1] else "") + str(s[0]), _pick_section.bind(str(s[1])), 20)
		b.name = "Tab_" + str(s[1])
		row.add_child(b)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var save: Button = MenuKit.button("Save", save_card, 22, "ui_confirm")
	save.name = "Save"
	row.add_child(save)
	var png: Button = MenuKit.button("Save as PNG", save_png, 22, "ui_confirm")
	png.name = "SavePng"
	row.add_child(png)


func _refresh_preview() -> void:
	if preview == null:
		return
	preview.set_card(identity_for(ProfileSave.profile, draft), display_name(), PlayerCard.Size.LARGE)
	preview.custom_minimum_size = Vector2(1000, 200)


func _pick_section(s: String) -> void:
	_section = s
	for c: Node in header.get_children():
		if c is HBoxContainer:
			for b: Node in c.get_children():
				if b is Button and str(b.name).begins_with("Tab_"):
					var key: String = str(b.name).trim_prefix("Tab_")
					var label: String = (b as Button).text.trim_prefix("> ")
					(b as Button).text = ("> " if key == s else "") + label
	rebuild(false, true)


func page_key() -> String:
	return _section


func build() -> void:
	if _status != "":
		content.add_child(MenuKit.para(_status, 18, MenuKit.GOLD))
	match _section:
		"calling_card":
			_grid("calling_card", Cosmetics.rows("calling_card"), str(draft["bg"]), THUMB_CARD)
		"emblem":
			_grid("emblem", Cosmetics.rows("emblem"), str(draft["emblem"]), THUMB_EMBLEM)
		"title":
			var rows: Array = [{"id": "", "name": "No title", "free": true}]
			rows.append_array(Cosmetics.rows("title"))
			_grid("title", rows, str(draft["title"]), Vector2i.ZERO)
		"showcase":
			_build_showcase()
		"tag":
			_build_tag()


## One picker: every row of a kind, the chosen one marked, locked ones greyed with their rule under them.
func _grid(kind: String, rows: Array, chosen: String, thumb: Vector2i) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "Grid_" + kind
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 12)
	content.add_child(flow)
	var n_open: int = 0
	for r: Variant in rows:
		var id: String = str((r as Dictionary).get("id", ""))
		var open: bool = id == "" or CardUnlocks.unlocked(kind, id)
		n_open += 1 if open else 0
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(maxf(float(thumb.x), 200.0), 0)
		cell.add_theme_constant_override("separation", 2)
		var b: Button = Button.new()
		b.name = "Pick_" + (id if id != "" else "none")
		var shown_name: String = "???" if id != "" and CardUnlocks.hidden(kind, id) else PlayerCard.item_name(kind, id)   # a Sealed Order stays hidden
		b.text = ("> " if id == chosen else "") + shown_name if id != "" else ("> " if chosen == "" else "") + "No title"
		b.focus_mode = Control.FOCUS_ALL
		if thumb != Vector2i.ZERO and id != "" and not CardUnlocks.hidden(kind, id):
			b.icon = PlayerCard.art_texture(kind, id, thumb)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.disabled = not open
		if not open:
			b.modulate = Color(0.45, 0.45, 0.45)
		b.pressed.connect(_choose.bind(kind, id))
		cell.add_child(b)
		if not open:
			var rule: Label = MenuKit.para(CardUnlocks.rule_text(kind, id), 14, MenuKit.DIM)
			rule.name = "Rule"
			rule.custom_minimum_size = Vector2(maxf(float(thumb.x), 200.0), 0)
			cell.add_child(rule)
		elif kind == "calling_card" and PlayerCard.frame_count({"card": {"bg": id}}) > 1:
			cell.add_child(MenuKit.para("animated", 13, MenuKit.GOLD.darkened(0.2)))
		flow.add_child(cell)
	content.move_child(flow, content.get_child_count() - 1)
	var head: Label = MenuKit.para("%d of %d unlocked" % [n_open, rows.size()], 16, MenuKit.DIM)
	content.add_child(head)
	content.move_child(head, content.get_child_count() - 2)


func _build_showcase() -> void:
	content.add_child(MenuKit.para("Three things your squad sees on your card: a career number, an Easter egg, a camo, a map medal.", 18, MenuKit.DIM))
	var rows: Array = [{"id": "", "name": "Empty"}]
	rows.append_array(Cosmetics.rows("showcase"))
	for slot: int in 3:
		var items: PackedStringArray = []
		var sel: int = 0
		for i: int in rows.size():
			var id: String = str((rows[i] as Dictionary).get("id", ""))
			var nm: String = str((rows[i] as Dictionary).get("name", id))
			if id != "" and not CardUnlocks.unlocked("showcase", id):
				nm += "   (locked: %s)" % CardUnlocks.rule_text("showcase", id)
			items.append(nm)
			if id == str(draft["showcase"][slot]):
				sel = i
		var ob: OptionButton = MenuKit.options(items, sel, _choose_showcase.bind(slot, rows))
		ob.name = "Slot%d" % slot
		for j: int in rows.size():
			var jid: String = str((rows[j] as Dictionary).get("id", ""))
			ob.set_item_disabled(j, jid != "" and not CardUnlocks.unlocked("showcase", jid))
		content.add_child(MenuKit.row("Slot %d" % (slot + 1), ob, 160))


func _build_tag() -> void:
	content.add_child(MenuKit.para("A squad tag shows in front of your name: up to 4 letters or digits.", 18, MenuKit.DIM))
	_tag_field = LineEdit.new()
	_tag_field.name = "TagField"
	_tag_field.max_length = 8
	_tag_field.placeholder_text = "e.g. DBIT"
	_tag_field.text = str(draft["tag"])
	_tag_field.custom_minimum_size = Vector2(200, 44)
	_tag_field.text_changed.connect(_on_tag)
	content.add_child(MenuKit.row("Squad tag", _tag_field, 200))
	if MenuKit.wants_pad_keys():
		content.add_child(MenuKit.pad_keys(_tag_field, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", 12))
	content.add_child(MenuKit.label("Favourite survivor (their portrait is on your card)", 20, MenuKit.PAPER))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for s: Array in SURVIVORS:
		var b: Button = MenuKit.button(("> " if str(draft["favorite"]) == str(s[0]) else "") + str(s[1]), _choose.bind("favorite", str(s[0])), 20)
		b.name = "Fav_" + (str(s[0]) if str(s[0]) != "" else "none")
		if str(s[0]) != "":
			b.icon = PlayerCard.art_texture("portrait", str(s[0]), Vector2i(64, 64))
		row.add_child(b)


## The squad tag as typed: cleaned live (A-Z 0-9, 4 at most, the word filter), the field shows what will be saved.
func _on_tag(t: String) -> void:
	var clean: String = PlayerIdentity.clean_tag(t)
	draft["tag"] = clean
	if _tag_field != null and _tag_field.text != clean:
		var caret: int = mini(_tag_field.caret_column, clean.length())
		_tag_field.text = clean
		_tag_field.caret_column = caret
	_refresh_preview()


func _choose(kind: String, id: String) -> void:
	match kind:
		"calling_card":
			draft["bg"] = id
		"emblem":
			draft["emblem"] = id
		"title":
			draft["title"] = id
		"favorite":
			draft["favorite"] = id
	_status = ""
	_refresh_preview()
	rebuild(true)


func _choose_showcase(index: int, slot: int, rows: Array) -> void:
	var id: String = str((rows[clampi(index, 0, rows.size() - 1)] as Dictionary).get("id", ""))
	if id != "" and not CardUnlocks.unlocked("showcase", id):
		return
	(draft["showcase"] as Array)[slot] = id
	_refresh_preview()


## Save: the profile's card, equipped calling card and emblem; then the new identity to the host (lobby only).
func save_card() -> void:
	apply_draft(ProfileSave.profile, draft)
	ProfileSave.save_profile()
	Net.send_identity()
	draft = draft_from_profile(ProfileSave.profile)
	_status = "Saved. Your squad sees the new card."
	_refresh_preview()
	rebuild(true)


## Save as PNG: both pictures to user://cards/; the line says where.
func save_png() -> Dictionary:
	var out: Dictionary = PlayerCard.export_png(identity_for(ProfileSave.profile, draft), display_name())
	_status = ("Saved %s and %s" % [str(out["landscape"]).get_file(), str(out["portrait"]).get_file()] +
		"  (in %s)" % str(out["landscape"]).get_base_dir()) if not out.is_empty() else "Couldn't write the pictures."
	rebuild(true)
	return out
