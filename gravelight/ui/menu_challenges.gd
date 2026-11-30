class_name MenuChallenges
extends MenuScreen
## UPDATE 22 section 4 (T-300): the Challenges screen. Tabs Daily / Weekly / Squad / Career / Sealed (and Rewards, where
## the unlocked cosmetics are equipped, as before): progress bars, the reward's name, the time left before the daily and
## weekly sets rotate. Q / E or LB / RB switch tabs. A Sealed Order shows as an envelope with its vague hint until it is
## earned (ChallengeBoard.public_view is the only way its row reaches this page).

const MAPS: Array = [["map00_crossroads", "Crossroads Inn"], ["map01_kaltenbrunn", "Kaltenbrunn"]]
const KIND_NAMES: Dictionary = {"calling_card": "Calling cards", "emblem": "Emblems", "title": "Titles", "cap_style": "Bottle-cap styles",
	"menu_theme": "Menu themes", "stamp_ink": "Round-stamp inks"}
const TABS: PackedStringArray = ["Daily", "Weekly", "Squad", "Career", "Sealed", "Rewards"]
const TAB_IDS: PackedStringArray = ["daily", "weekly", "squad", "career", "sealed", "rewards"]
const CAREER_SECTIONS: Array = [["survivor", "Per survivor"], ["map", "Per map"], ["wonder", "Wonder weapons"], ["career", "Lifetime"]]

static var last_tab: int = 0   # the page reopens on the tab it was left on

var _tab: int = 0
var _tab_bar: HBoxContainer
var _tab_buttons: Array[Button] = []


func _init() -> void:
	super._init("Challenges")
	subtitle = "Daily and weekly orders, squad orders, career goals and sealed orders. They pay XP, cards, emblems and titles."
	_tab = clampi(last_tab, 0, TABS.size() - 1)


func build_header() -> void:
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Tabs"
	_tab_bar.add_theme_constant_override("separation", 8)
	header.add_child(_tab_bar)
	_refresh_tabs()


func _refresh_tabs() -> void:
	for c: Node in _tab_bar.get_children():
		_tab_bar.remove_child(c)
		c.queue_free()
	_tab_buttons.clear()
	_tab_bar.add_child(_tab_hint("Q / LB  <"))
	for i: int in TABS.size():
		var b: Button = MenuKit.button(TABS[i], _set_tab.bind(i), 20)
		b.name = "Tab_" + TABS[i]
		b.custom_minimum_size = Vector2(150, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i == _tab:
			var sb: StyleBoxFlat = StyleBoxFlat.new()
			sb.bg_color = Color(MenuKit.GOLD, 0.13)
			sb.border_color = MenuKit.GOLD
			sb.border_width_bottom = 3
			sb.content_margin_left = 14
			sb.content_margin_right = 14
			for st: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, sb)
			for cs: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
				b.add_theme_color_override(cs, MenuKit.GOLD)
		else:
			b.add_theme_color_override("font_color", MenuKit.PAPER.darkened(0.3))
		_tab_bar.add_child(b)
		_tab_buttons.append(b)
	_tab_bar.add_child(_tab_hint(">  RB / E"))


static func _tab_hint(text_str: String) -> Label:
	var l: Label = MenuKit.label(text_str, 15, MenuKit.DIM)
	l.add_theme_font_override("font", MenuKit.mono_font())
	l.custom_minimum_size = Vector2(96, 44)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _set_tab(i: int) -> void:
	_tab = posmod(i, TABS.size())
	last_tab = _tab
	_refresh_tabs()
	rebuild()
	var b: Button = _tab_buttons[_tab]
	(func() -> void:   # after rebuild's own focus_first: the open tab keeps the focus
		if is_instance_valid(b):
			b.grab_focus()).call_deferred()


func page_key() -> String:
	return TAB_IDS[_tab]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_Q or kc == KEY_E:
			_set_tab(_tab + (1 if kc == KEY_E else -1))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.is_pressed():
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_set_tab(_tab - 1)
			get_viewport().set_input_as_handled()
			return
		if jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_set_tab(_tab + 1)
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func build() -> void:
	ProfileSave.refresh_board()
	match TAB_IDS[_tab]:
		"daily", "weekly":
			_rotating(TAB_IDS[_tab])
		"squad":
			_squad()
		"career":
			_career()
		"sealed":
			_sealed()
		"rewards":
			_rewards()


# ================================================================== tabs

func _rotating(tab: String) -> void:
	var left: int = ChallengeBoard.seconds_left(tab, ProfileSave.board_now())
	var what: String = "Today's orders" if tab == "daily" else "This week's orders"
	var rot: String = "a new set at midnight" if tab == "daily" else "a new set on Monday"
	content.add_child(MenuKit.label("%s: new orders in %s (%s)" % [what, ChallengeBoard.left_text(left), rot], 20, MenuKit.GOLD))
	var done_n: int = 0
	var ids: Array = ProfileSave.board_ids(tab)
	for id: Variant in ids:
		var r: Dictionary = ChallengeBoard.row(str(id))
		if ProfileSave.board_done(tab, str(id)):
			done_n += 1
		content.add_child(_order_row(r, tab, ProfileSave.board_progress(tab, str(id))))
	var bonus: Dictionary = ChallengeBoard.rotation().get(tab + "_bonus", {})
	var bonus_line: String = "Finish all %d for %d bonus XP" % [ids.size(), int(bonus.get("xp", 0))]
	var rw: Variant = bonus.get("reward", {})
	if rw is Dictionary and (rw as Dictionary).has("name"):
		bonus_line += " and the card %s" % str((rw as Dictionary)["name"])
	content.add_child(MenuKit.label("%s.  Done: %d of %d" % [bonus_line, done_n, ids.size()], 18, MenuKit.DIM))


func _squad() -> void:
	content.add_child(MenuKit.para("Squad Orders count everyone in the match together. The host keeps the tally and, when the match ends, each player's own profile is credited. Playing solo, they count your own kills and deeds.", 18, MenuKit.DIM))
	for r: Dictionary in ChallengeBoard.rows("squad"):
		var scope: String = "all matches" if str(r.get("scope", "total")) == "total" else "one match"
		content.add_child(_order_row(r, "squad", ProfileSave.board_progress("squad", str(r["id"])), scope))


func _career() -> void:
	for sec: Array in CAREER_SECTIONS:
		content.add_child(MenuKit.label(str(sec[1]), 24, MenuKit.VIOLET, true))
		for r: Dictionary in ChallengeBoard.rows("career"):
			if str(r.get("group", "")) == str(sec[0]):
				content.add_child(_order_row(r, "career", ProfileSave.board_progress("career", str(r["id"]))))
	content.add_child(MenuKit.label("Map challenges", 24, MenuKit.VIOLET, true))   # the original three-a-map list
	for m: Array in MAPS:
		content.add_child(MenuKit.label(str(m[1]), 20, MenuKit.GOLD))
		for cid: Variant in ProfileSave.active_challenges(StringName(m[0])):
			content.add_child(_legacy_row(str(cid)))
	content.add_child(MenuKit.label("Map challenges done: %d" % (ProfileSave.profile.get("challenges_done", []) as Array).size(), 18, MenuKit.DIM))


func _sealed() -> void:
	var rows_all: Array = ChallengeBoard.rows("sealed")
	var opened: int = 0
	for r: Dictionary in rows_all:
		if ProfileSave.board_done("sealed", str(r["id"])):
			opened += 1
	content.add_child(MenuKit.para("Sealed Orders stay shut until you earn them. Each one pays a card, a title or an emblem nobody can buy. All you get is a hint.", 18, MenuKit.DIM))
	content.add_child(MenuKit.label("Opened: %d of %d" % [opened, rows_all.size()], 20, MenuKit.GOLD))
	for r2: Dictionary in rows_all:
		var done: bool = ProfileSave.board_done("sealed", str(r2["id"]))
		var v: Dictionary = ChallengeBoard.public_view(r2, done)
		if bool(v["sealed"]):
			content.add_child(_envelope_row(v))
		else:
			content.add_child(_order_row(r2, "sealed", int(r2["target"])))


func _rewards() -> void:
	var by_kind: Dictionary = {}
	for u: Dictionary in ProfileSave.unlock_rows():
		if ProfileSave.is_unlocked(str(u["id"])):
			_add_reward(by_kind, str(u["kind"]), str(u["id"]), str(u["name"]))
	for c2: Dictionary in GLData.load_json("res://data/gravelight/progression.json")["challenges"]["pool"]:
		if c2.has("card") and ProfileSave.is_unlocked(str(c2["card"])):
			_add_reward(by_kind, "calling_card", str(c2["card"]), str(c2["name"]))
	for kind: String in ["calling_card", "emblem", "title"]:
		for cr: Dictionary in Cosmetics.rows(kind):
			if ProfileSave.is_unlocked(str(cr["id"])):
				_add_reward(by_kind, kind, str(cr["id"]), str(cr.get("name", cr["id"])))
	content.add_child(MenuKit.label("Rewards", 26, MenuKit.VIOLET, true))
	if by_kind.is_empty():
		content.add_child(MenuKit.para("Nothing unlocked yet. Ranks and challenges unlock calling cards, emblems and more.", 18, MenuKit.DIM))
	for k: String in KIND_NAMES.keys():
		if not by_kind.has(k):
			continue
		content.add_child(MenuKit.label(str(KIND_NAMES.get(k, k)), 20, MenuKit.GOLD))
		var cur: String = _equipped_id(k)
		for u2: Dictionary in by_kind[k]:
			var on: bool = cur == str(u2["id"])
			content.add_child(MenuKit.button(("[equipped] " if on else "") + str(u2["name"]), _equip.bind(k, str(u2["id"])), 18))


static func _add_reward(by_kind: Dictionary, kind: String, id: String, name_s: String) -> void:
	if not by_kind.has(kind):
		by_kind[kind] = []
	for e: Dictionary in by_kind[kind]:
		if str(e["id"]) == id:
			return
	(by_kind[kind] as Array).append({"id": id, "name": name_s})


static func _equipped_id(kind: String) -> String:
	if kind == "title":
		return str((ProfileSave.profile.get("card", {}) as Dictionary).get("title", ""))
	return str((ProfileSave.profile.get("equipped", {}) as Dictionary).get(kind, ""))


# ================================================================== rows

## A challenge row: name, description, bar, count, then what it pays.
func _order_row(r: Dictionary, tab: String, prog: int, scope_note: String = "") -> Control:
	var target: int = int(r["target"])
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(MenuKit.label(str(r["name"]), 20, MenuKit.GOLD if prog >= target else MenuKit.PAPER))
	var d: Label = MenuKit.para(str(r["desc"]), 16, MenuKit.DIM)
	info.add_child(d)
	h.add_child(info)
	h.add_child(MenuKit.bar(float(prog) / float(maxi(1, target)), 180))
	var cnt: Label = MenuKit.label("done" if prog >= target else "%d/%d" % [mini(prog, target), target], 18, MenuKit.GOLD)
	cnt.custom_minimum_size = Vector2(110, 0)
	h.add_child(cnt)
	box.add_child(h)
	var pays: PackedStringArray = ["%d XP" % int(r.get("xp", 0))]
	var rt: String = ChallengeBoard.reward_text(r)
	if rt != "":
		pays.append(rt)
	if scope_note != "":
		pays.append("counts over " + scope_note)
	var rl: Label = MenuKit.label("Pays: " + ", ".join(pays), 15, MenuKit.VIOLET)
	box.add_child(rl)
	return box


## A Sealed Order that is still shut: the envelope and its hint, nothing else.
func _envelope_row(v: Dictionary) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(MenuKit.label("[ sealed ]  " + str(v["name"]), 20, MenuKit.BRASS))
	if str(v["hint"]) != "":
		box.add_child(MenuKit.para("Hint: " + str(v["hint"]), 16, MenuKit.DIM))
	if str(v["reward"]) != "":
		box.add_child(MenuKit.label(str(v["reward"]), 15, MenuKit.VIOLET))
	return box


func _legacy_row(cid: String) -> Control:
	var c: Dictionary = ProfileSave.challenge_def(cid)
	var prog: int = ProfileSave.challenge_progress(cid)
	var target: int = int(c["target"])
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var b: Button = MenuKit.button("%s: %s  (%s, %d XP)" % [c["name"], c["desc"], "one match" if str(c.get("scope", "")) == "match" else "career", int(c.get("xp", 0))], Callable(), 18)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	h.add_child(MenuKit.bar(float(prog) / float(maxi(1, target)), 180))
	h.add_child(MenuKit.label("%d/%d" % [mini(prog, target), target], 18, MenuKit.GOLD))
	return h


func _equip(kind: String, item_id: String) -> void:
	if kind == "title":
		if not (ProfileSave.profile.get("card", null) is Dictionary):
			ProfileSave.profile["card"] = {}
		ProfileSave.profile["card"]["title"] = item_id
	else:
		if not ProfileSave.profile.has("equipped"):
			ProfileSave.profile["equipped"] = {}
		ProfileSave.profile["equipped"][kind] = item_id
	ProfileSave.save_profile()
	rebuild()
