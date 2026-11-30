class_name MenuSquadEditor
extends MenuScreen
## UPDATE 22 section 7 (T-304): Customize -> Gestures / Chalk Marks / Quick Chat. One screen for the three:
##   gestures    the 4 wheel slots (profile.gestures), one pick per slot; hold gesture_wheel in a match
##   chalk       the mark you leave on a wall (profile.chalk), each with its picture; press chalk_mark in a match
##   quick_chat  the 8 slots of the quick-chat wheel (profile.quick_chat); preset lines only, no free text
## Locked rows stay listed, greyed, with their unlock rule in words (CardUnlocks.rule_text). A change is written to the
## profile at once (apply_slot / apply_one: a locked or unknown id is never written) and sent to the squad with
## Net.send_identity() when you leave the screen; the host still checks every gesture and line against the wheel it
## was sent (SquadSocial).

const TITLES: Dictionary = {"gesture": "Gestures", "chalk": "Chalk Marks", "quick_chat": "Quick Chat"}
const SLOTS: Dictionary = {"gesture": 4, "quick_chat": 8}

var kind: String = "gesture"
var _status: String = ""


func _init(k: String = "gesture") -> void:
	super(str(TITLES.get(k, "Gestures")))
	kind = k
	subtitle = {"gesture": "Four gestures on the wheel: hold the gesture key in a match and pick a direction.",
		"chalk": "The mark you leave on the wall you look at, one at a time; it fades after two rounds.",
		"quick_chat": "Eight lines on the quick-chat wheel. Your survivor says them out loud for the squad."}.get(k, "")


## The profile key a kind is stored under.
static func profile_key(k: String) -> String:
	return "chalk" if k == "chalk" else ("gestures" if k == "gesture" else "quick_chat")


## Puts `id` in wheel slot `slot` of a profile (pure). A locked or unknown id is refused (false); a slot the wheel
## doesn't have is refused. An id already on the wheel swaps places with what was in this slot.
static func apply_slot(p: Dictionary, k: String, slot: int, id: String) -> bool:
	if not SLOTS.has(k) or slot < 0 or slot >= int(SLOTS[k]):
		return false
	if not Cosmetics.known(k, id) or not CardUnlocks.unlocked(k, id, p):
		return false
	var key: String = profile_key(k)
	var list: Array = (p.get(key, []) as Array).duplicate() if p.get(key, null) is Array else []
	while list.size() < int(SLOTS[k]):
		list.append(Cosmetics.default_list(k, int(SLOTS[k]))[list.size()] if list.size() < Cosmetics.default_list(k, int(SLOTS[k])).size() else "")
	var at: int = list.find(id)
	if at >= 0 and at != slot:
		list[at] = list[slot]
	list[slot] = id
	p[key] = list
	return true


## Equips the chalk mark `id` (pure); false for a locked or unknown one.
static func apply_one(p: Dictionary, id: String) -> bool:
	if not Cosmetics.known("chalk", id) or not CardUnlocks.unlocked("chalk", id, p):
		return false
	p["chalk"] = id
	return true


func build() -> void:
	if _status != "":
		content.add_child(MenuKit.para(_status, 18, MenuKit.GOLD))
	if kind == "chalk":
		_build_chalk()
	else:
		_build_slots()
	content.add_child(MenuKit.help("Gestures, chalk and quick chat are only ever shown, never a gameplay advantage; the host checks each one against your own wheel."))


func _build_slots() -> void:
	var rows: Array = Cosmetics.rows(kind)
	var cur: Array = ProfileSave.profile.get(profile_key(kind), []) as Array
	for slot: int in int(SLOTS[kind]):
		var items: PackedStringArray = []
		var sel: int = 0
		for i: int in rows.size():
			var id: String = str((rows[i] as Dictionary)["id"])
			var nm: String = PlayerCard.item_name(kind, id) if kind != "quick_chat" else SquadSocial.line_text(id)
			if nm == "" or nm == id:
				nm = str((rows[i] as Dictionary).get("name", id))
			if not CardUnlocks.unlocked(kind, id):
				nm += "   (locked: %s)" % CardUnlocks.rule_text(kind, id)
			items.append(nm)
			if slot < cur.size() and str(cur[slot]) == id:
				sel = i
		var ob: OptionButton = MenuKit.options(items, sel, _pick_slot.bind(slot, rows))
		ob.name = "Slot%d" % slot
		for j: int in rows.size():
			ob.set_item_disabled(j, not CardUnlocks.unlocked(kind, str((rows[j] as Dictionary)["id"])))
		content.add_child(MenuKit.row(_slot_label(slot), ob, 200))


func _slot_label(slot: int) -> String:
	if kind == "gesture":
		return ["Up", "Right", "Down", "Left"][slot]
	return "Slot %d" % (slot + 1)


func _pick_slot(index: int, slot: int, rows: Array) -> void:
	var id: String = str((rows[clampi(index, 0, rows.size() - 1)] as Dictionary)["id"])
	if apply_slot(ProfileSave.profile, kind, slot, id):
		ProfileSave.save_profile()
		_status = "Saved."
		rebuild(true)


func _build_chalk() -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "Grid_chalk"
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 12)
	content.add_child(flow)
	var chosen: String = str(ProfileSave.profile.get("chalk", Cosmetics.default_of("chalk")))
	for r: Variant in Cosmetics.rows("chalk"):
		var id: String = str((r as Dictionary)["id"])
		var open: bool = CardUnlocks.unlocked("chalk", id)
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(200, 0)
		var b: Button = Button.new()
		b.name = "Pick_" + id
		b.text = ("> " if id == chosen else "") + str((r as Dictionary).get("name", id))
		var tex: ImageTexture = ChalkMark.texture_for(id)
		if tex != null:
			b.icon = tex
			b.expand_icon = false
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.disabled = not open
		if not open:
			b.modulate = Color(0.45, 0.45, 0.45)
		b.pressed.connect(_pick_chalk.bind(id))
		cell.add_child(b)
		if not open:
			cell.add_child(MenuKit.para(CardUnlocks.rule_text("chalk", id), 14, MenuKit.DIM))
		flow.add_child(cell)


func _pick_chalk(id: String) -> void:
	if apply_one(ProfileSave.profile, id):
		ProfileSave.save_profile()
		_status = "Saved."
		rebuild(true)


func close() -> void:
	Net.send_identity()   # the squad (the lobby) sees the new wheel
	super.close()
