class_name MenuStore
extends MenuScreen
## UPDATE 30 (T-399, docs/STORE.md): the Store ("The Canteen"). A tab per shelf (Featured, Camos, Outfits, Kill
## Stamps, Chalk Marks, Bundles, Weapons); the shelf's items on the left; on the right the picked item on the model
## it is for (MenuModelView: the camo or ink on a weapon, the outfit on its survivor, the chalk mark on a wall), what
## it is, what it costs, and Buy (with a confirm), or Owned and Equip. "Not enough" says how many Coupons are missing.
##
## GROUNDWORK, NO REAL MONEY: Coupons are earned by playing and the page has no way to pay for anything. Everything
## it knows comes through one StoreBackend (the seam, store_backend.gd); nothing is random: every item shows what it
## is and its price before you buy. Built from MenuKit's pieces only.
##   MenuStore.new()           opens on Featured
##   MenuStore.new("<item>")   opens on that item's shelf with it picked (Customize's "In the Store" link)
##   MenuStore.new(MenuStore.MOMENTS)   opens on Your Moments (the Player Card editor's link)
##
## UPDATE 32 (T-405, docs/u32/t405_moment_cards.md): the Your Moments shelf ("moments") sells a service: the player's
## own best-moment stills (T-402, user://moments/) made into a custom calling card or emblem. Pick a moment, a kind and
## one of three crops; the preview is the exact picture that will be made; the purchase goes through
## StoreBackend.make_custom with the same confirm, expected price and [store] lines as every other.

const SIDE_W: float = 560.0
const VIEW_SIZE: Vector2i = Vector2i(520, 320)
const ROTATE_STEP: float = 0.5
const CELL_W: float = 250.0
const DEMO_TALLY: int = 250          # the kill tally a Kill Stamp preview shows when the weapon has fewer kills
const TYPICAL_ROUND: int = 11        # "a match to round 11 with one challenge pays about N"
const MOMENTS: String = "moments"    # T-405: the Your Moments shelf's kind
const MOMENT_CELL_W: float = 420.0
const CARD_PREVIEW_W: int = 500      # the card crop is shown at half its file size (500 x 100)
const EMBLEM_PREVIEW_W: int = 200
const STILL_PREVIEW_W: int = 320

var backend: StoreBackend = null
var shelf_kind: String = "featured"
var selected: String = ""
var confirming: bool = false
## T-403: the price the confirm box showed (-1 = none open); the purchase is refused if the price is no longer this.
var confirm_price: int = -1
## The weapon a camo or an ink is shown on (and equipped on); "" = the item's own preview weapon.
var preview_weapon: String = ""
var view: MenuModelView = null
var badge: WalletBadge = null
var bought: int = 0
## How many times this page changed the profile (a purchase or an equip): Customize rereads it when the page closes.
var changed: int = 0
var _status: String = ""
var _side_box: VBoxContainer = null
var _rotate_row: HBoxContainer = null
var _tabs: Dictionary = {}   # shelf kind -> Button
## T-405: Your Moments. The saved moments with a picture (CustomCards.list_moments rows, read when the shelf is built),
## the picked one (its key), what is being made ("calling_card" / "emblem") and the crop position.
var moments: Array = []
var moment_key: String = ""
var make_kind: String = "calling_card"
var crop: String = ""
var _stills: Dictionary = {}   # still path -> Image (or null), so changing the crop does not read the file again


func _init(open_item: String = "") -> void:
	var st: Dictionary = StoreCatalog.cfg().get("store", {})
	super(str(st.get("name", "Store")))
	subtitle = str(st.get("line", ""))
	backend = StoreBackend.current()
	if open_item == MOMENTS:
		shelf_kind = MOMENTS
		selected = ""
		_load_moments()
	elif open_item != "" and backend.catalogue().has(open_item):
		shelf_kind = str(StoreCatalog.item(open_item).get("kind", "featured"))
		selected = open_item
	else:
		selected = _first_of(shelf_kind)


# ================================================================== what the shelves hold

## The item ids a shelf shows.
func shelf_items(kind: String) -> Array:
	if kind == "featured":
		return backend.featured()
	var out: Array = []
	for id: Variant in backend.catalogue():
		if str(StoreCatalog.item(str(id)).get("kind", "")) == kind:
			out.append(str(id))
	return out


func _first_of(kind: String) -> String:
	var ids: Array = shelf_items(kind)
	return str(ids[0]) if not ids.is_empty() else ""


static func shelf_title(kind: String) -> String:
	for s: Variant in StoreCatalog.shelves():
		if str((s as Dictionary).get("kind", "")) == kind:
			return str((s as Dictionary).get("title", kind.capitalize()))
	return kind.capitalize()


static func shelf_line(kind: String) -> String:
	for s: Variant in StoreCatalog.shelves():
		if str((s as Dictionary).get("kind", "")) == kind:
			return str((s as Dictionary).get("line", ""))
	return ""


## The cosmetic a single item hands over: {kind, id} ({} for a bundle or a weapon).
static func grant_of(item_id: String) -> Dictionary:
	var gs: Variant = StoreCatalog.item(item_id).get("grants", [])
	if gs is Array and not (gs as Array).is_empty() and (gs as Array)[0] is Dictionary:
		return (gs as Array)[0]
	return {}


## The weapon a camo or ink item is shown on: the one picked on the page, else the item's own.
func weapon_for(item_id: String) -> String:
	var weps: Dictionary = GLData.table("weapons")["weapons"]
	if preview_weapon != "" and weps.has(preview_weapon):
		return preview_weapon
	var w: String = str(StoreCatalog.item(item_id).get("preview", "m1911"))
	return w if weps.has(w) else "m1911"


## How the earn rates read in one plain sentence (from store.json).
static func earn_text() -> String:
	var e: Dictionary = StoreCatalog.cfg().get("earn", {})
	var c: String = str(StoreCatalog.currency().get("name", "Coupons"))
	var s: String = "Every round you survive pays %d %s and every challenge you finish pays %d." % [int(e.get("per_round_survived", 0)), c, int(e.get("per_challenge", 0))]
	if int(e.get("first_match_of_day", 0)) > 0:
		s += " Your first match of the day pays %d more." % int(e.get("first_match_of_day", 0))
	if int(e.get("match_cap", 0)) > 0:
		s += " One match pays at most %d." % int(e.get("match_cap", 0))
	return s


## What a plain match pays (to TYPICAL_ROUND with one challenge), for "about N matches".
static func typical_match() -> int:
	return int(StoreWallet.match_award(StoreCatalog.cfg().get("earn", {}), TYPICAL_ROUND, 1, false)["total"])


# ================================================================== layout

func build_header() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Tabs"
	row.add_theme_constant_override("separation", 10)
	header.add_child(row)
	for s: Variant in StoreCatalog.shelves():
		var kind: String = str((s as Dictionary).get("kind", ""))
		var b: Button = MenuKit.button(_tab_text(kind), pick_shelf.bind(kind), 20)
		b.name = "Tab_" + kind
		row.add_child(b)
		_tabs[kind] = b
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	badge = WalletBadge.new()
	row.add_child(badge)


func _tab_text(kind: String) -> String:
	return ("> " if kind == shelf_kind else "") + shelf_title(kind)


func build_side() -> Control:
	var p: PanelContainer = MenuKit.panel(Vector2(SIDE_W, 0))
	p.name = "ItemPanel"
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
	_rotate_row = rot
	# the words, the price and the buttons scroll inside the panel: a wrapping label outside a scroll reports a huge
	# height before it knows its width and would push the whole page taller than the screen (see MenuScreen)
	var sc: ScrollContainer = ScrollContainer.new()
	sc.name = "ItemScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size = Vector2(SIDE_W - 30.0, 0)
	v.add_child(sc)
	_side_box = VBoxContainer.new()
	_side_box.name = "Item"
	_side_box.add_theme_constant_override("separation", 6)
	_side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_side_box)
	refresh_side()
	return p


func page_key() -> String:
	return shelf_kind


func build() -> void:
	if _status != "":
		var st: Label = MenuKit.para(_status, 18, MenuKit.GOLD)
		st.name = "Status"
		content.add_child(st)
	content.add_child(MenuKit.para(shelf_line(shelf_kind), 18, MenuKit.DIM.lightened(0.12)))
	var ids: Array = shelf_items(shelf_kind)
	match shelf_kind:
		"featured":
			var pct: int = StoreCatalog.featured_discount_pct()
			if pct > 0 and not ids.is_empty():
				content.add_child(MenuKit.para("This week: %d%% off these %d. The row changes every Monday; everything stays on its own shelf at its usual price." % [pct, ids.size()], 17, MenuKit.PAPER))
			_grid(ids)
			var how: VBoxContainer = MenuKit.section("How you earn %s" % str(StoreCatalog.currency().get("name", "Coupons")))
			how.name = "HowToEarn"
			content.add_child(how)
			content.add_child(MenuKit.help(earn_text()))
			content.add_child(MenuKit.help("A match to round %d with one challenge done pays about %d. %s are only ever earned by playing: they cannot be bought, and nothing in the Store costs money." % [
				TYPICAL_ROUND, typical_match(), str(StoreCatalog.currency().get("name", "Coupons"))]))
		MOMENTS:
			_moments_shelf()
		"weapon":
			var soon: Label = MenuKit.label("Weapons: coming soon", 26, MenuKit.GOLD, true)
			soon.name = "ComingSoon"
			content.add_child(soon)
			content.add_child(MenuKit.para("How Store weapons will work: a weapon you own joins the Requisition Crate for your whole squad when you host the match (or play solo). It costs the crate's usual Scrip, and it is never stronger than the other weapons of its class. Owning one never makes you stronger than your squad.", 18, MenuKit.PAPER))
			if not ids.is_empty():
				content.add_child(MenuKit.para("Developer test item (the game was started with the store's developer switch):", 16, MenuKit.DIM))
				_grid(ids)
		_:
			_grid(ids)
	if MenuKit.focusables(content).is_empty() and _tabs.has(shelf_kind):
		focus_target = _tabs[shelf_kind]   # a shelf with nothing to pick (Weapons): the pad stands on its tab


## What a shelf cell says under an item's name: its price, or that it is yours.
func cell_line(item_id: String) -> String:
	if backend.owns(item_id):
		return "Owned" + ("  ·  equipped" if is_equipped(item_id) else "")
	var p: int = backend.price(item_id)
	var base: int = StoreCatalog.base_price(item_id, backend.owned())
	if p < base:
		return "%s  (usually %s)" % [StoreCatalog.amount_text(p), StoreCatalog.thousands(base)]
	return StoreCatalog.amount_text(p)


func _grid(ids: Array) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "Grid"
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	for v: Variant in ids:
		var id: String = str(v)
		var row: Dictionary = StoreCatalog.item(id)
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(CELL_W, 0)
		cell.add_theme_constant_override("separation", 2)
		var b: Button = MenuKit.button(("> " if id == selected else "") + str(row.get("name", id)), press_item.bind(id), 20)
		b.name = "Item_" + id
		b.custom_minimum_size.x = CELL_W
		b.icon = _icon_of(id)
		b.focus_entered.connect(select.bind(id))
		cell.add_child(b)
		var owned: bool = backend.owns(id)
		var pl: Label = MenuKit.para(cell_line(id), 15, MenuKit.GOLD if owned else MenuKit.PAPER)
		pl.name = "Price"
		pl.custom_minimum_size = Vector2(CELL_W, 0)
		cell.add_child(pl)
		if shelf_kind == "featured" or shelf_kind == "bundle":
			var kl: Label = MenuKit.para(_kind_word(id), 14, MenuKit.DIM)
			kl.custom_minimum_size = Vector2(CELL_W, 0)
			cell.add_child(kl)
		flow.add_child(cell)
		if id == selected:
			focus_target = b
	content.add_child(flow)


func _kind_word(item_id: String) -> String:
	var row: Dictionary = StoreCatalog.item(item_id)
	match str(row.get("kind", "")):
		"camo":
			return "Camo, every weapon"
		"outfit":
			return "Outfit for %s" % str(Cosmetics.row("outfit", str(grant_of(item_id).get("id", ""))).get("survivor", "")).capitalize()
		"stamp":
			return "Kill Stamp ink"
		"chalk":
			return "Chalk Mark"
		"bundle":
			return "%d items" % StoreCatalog.parts_of(item_id).size()
		"weapon":
			return "Weapon for the Requisition Crate"
	return ""


static var _swatches: Dictionary = {}


## A colour chip for a camo or an ink (the item's own colour, from its cosmetics row); null for the other kinds.
static func _icon_of(item_id: String) -> Texture2D:
	var g: Dictionary = grant_of(item_id)
	var c: Color = Color.TRANSPARENT
	match str(g.get("kind", "")):
		"camo":
			var cl: Dictionary = WeaponModels.camo_look(StringName(str(g.get("id", ""))))
			if cl.is_empty():
				return null
			c = cl["tint"]
		"stamp":
			c = WeaponCosmetics.ink_of(str(g.get("id", "")))
		_:
			return null
	var key: String = c.to_html()
	if not _swatches.has(key):
		var img: Image = Image.create(28, 28, false, Image.FORMAT_RGBA8)
		img.fill(Color(c.r, c.g, c.b, 1.0).clamp())
		_swatches[key] = ImageTexture.create_from_image(img)
	return _swatches[key]


# ================================================================== picking

func pick_shelf(kind: String) -> void:
	print("[store] shelf %s" % kind)
	if kind == shelf_kind:
		return
	shelf_kind = kind
	selected = _first_of(kind)
	if kind == MOMENTS:
		_load_moments()   # before the side panel asks for the picked moment
	confirming = false
	confirm_price = -1
	_status = ""
	for k: Variant in _tabs.keys():
		(_tabs[k] as Button).text = _tab_text(str(k))
	refresh_side()
	rebuild(false, true)


## Shows an item on the right (the focus moved onto it, or it was pressed). Does not rebuild the shelf.
func select(item_id: String) -> void:
	print("[store] select %s" % item_id)
	if item_id == selected or not backend.catalogue().has(item_id):
		return
	selected = item_id
	confirming = false
	confirm_price = -1
	_mark_selected()
	refresh_side()


## The "> " in front of the picked item's name on the shelf (the focus may be on Buy by then).
func _mark_selected() -> void:
	if content == null:
		return
	for n: Node in content.find_children("Item_*", "Button", true, false):
		var id: String = str(n.name).trim_prefix("Item_")
		(n as Button).text = ("> " if id == selected else "") + str(StoreCatalog.item(id).get("name", id))


## A shelf button was pressed: show the item and put the focus on what you can do with it (Buy or Equip).
func press_item(item_id: String) -> void:
	select(item_id)
	var act: Control = primary_action()
	if act != null and act.is_inside_tree():
		MenuKit.quiet()
		act.grab_focus()


func primary_action() -> Control:
	if _side_box == null:
		return null
	for nm: String in ["ConfirmYes", "Buy", "Equip"]:
		var c: Button = _side_box.find_child(nm, true, false) as Button
		if c != null and not c.disabled:
			return c
	return null


# ================================================================== the item panel (the right side)

func _clear_side() -> void:
	for c: Node in _side_box.get_children():
		_side_box.remove_child(c)
		c.queue_free()


## Rebuilds the right side for `selected`: the preview, the words, the price, and what you can do.
func refresh_side() -> void:
	if _side_box == null:
		return
	_clear_side()
	if shelf_kind == MOMENTS:   # T-405: no 3D preview; the crop that will be made
		if view != null:
			view.visible = false
		if _rotate_row != null:
			_rotate_row.visible = false
		_moment_side()
		return
	_refresh_preview()
	if view != null:
		view.visible = selected != ""
	if _rotate_row != null:
		_rotate_row.visible = selected != ""
	if selected == "":
		_side_box.add_child(MenuKit.para("Nothing on this shelf yet.", 18, MenuKit.DIM))
		return
	var row: Dictionary = StoreCatalog.item(selected)
	var kind: String = str(row.get("kind", ""))
	var nm: Label = MenuKit.label(str(row.get("name", selected)), 26, MenuKit.GOLD, true)
	nm.name = "Name"
	_side_box.add_child(nm)
	_side_box.add_child(MenuKit.para("%s. %s" % [_kind_word(selected), str(row.get("line", ""))], 17, MenuKit.PAPER))
	if kind == "camo" or kind == "stamp":
		_side_box.add_child(_weapon_picker())
	var owned: bool = backend.owns(selected)
	if owned:
		_owned_rows(kind)
	else:
		_buy_rows()
	if kind == "bundle":   # what is in it, under the price and Buy (so those never fall off the panel)
		_bundle_rows()


func _weapon_picker() -> Control:
	var weps: Array = MenuCosmetics.weapon_list()
	var items: PackedStringArray = []
	var sel: int = 0
	var cur: String = weapon_for(selected)
	for i: int in weps.size():
		items.append(MenuCosmetics.weapon_name(str(weps[i])))
		if str(weps[i]) == cur:
			sel = i
	var ob: OptionButton = MenuKit.options(items, sel, func(i: int) -> void: show_on(str(weps[clampi(i, 0, weps.size() - 1)])))
	ob.name = "ShowOn"
	return MenuKit.row("Shown on", ob, 120)


## Shows (and would equip) the picked camo or ink on another weapon.
func show_on(weapon_id: String) -> void:
	print("[store] shown on %s" % weapon_id)
	preview_weapon = weapon_id
	refresh_side()


func _bundle_rows() -> void:
	var have: Array = backend.owned()
	for p: Variant in StoreCatalog.parts_of(selected):
		var pr: Dictionary = StoreCatalog.item(str(p))
		var mine: bool = have.has(p)
		var b: Button = MenuKit.button("%s  ·  %s  ·  %s" % [str(pr.get("name", p)), _kind_word(str(p)),
			"owned" if mine else StoreCatalog.thousands(int(pr.get("price", 0)))], open_part.bind(str(p)), 16)
		b.name = "Part_" + str(p)
		_side_box.add_child(b)
	if not backend.owns(selected):
		var each: int = StoreCatalog.parts_price(selected, have)
		var price: int = backend.price(selected)
		_side_box.add_child(MenuKit.para("One by one the parts you do not own cost %s. Together: %s (you save %s)." % [
			StoreCatalog.thousands(each), StoreCatalog.thousands(price), StoreCatalog.thousands(each - price)], 16, MenuKit.DIM.lightened(0.12)))


## A bundle's part was pressed: go to that item on its own shelf.
func open_part(item_id: String) -> void:
	print("[store] bundle part %s" % item_id)
	var kind: String = str(StoreCatalog.item(item_id).get("kind", ""))
	shelf_kind = kind
	selected = item_id
	confirming = false
	confirm_price = -1
	_status = ""
	for k: Variant in _tabs.keys():
		(_tabs[k] as Button).text = _tab_text(str(k))
	refresh_side()
	rebuild(false, true)


func _buy_rows() -> void:
	var price: int = backend.price(selected)
	var base: int = StoreCatalog.base_price(selected, backend.owned())
	var have: int = backend.wallet()
	var pl: Label = MenuKit.label(StoreCatalog.amount_text(price), 24, MenuKit.PAPER, true)
	pl.name = "PriceLine"
	_side_box.add_child(pl)
	if price < base:
		_side_box.add_child(MenuKit.para("Featured this week: usually %s." % StoreCatalog.thousands(base), 15, MenuKit.DIM.lightened(0.12)))
	if price > have:
		var short: int = price - have
		var per: int = maxi(1, typical_match())
		var lack: Label = MenuKit.para("Not enough: you have %s and need %s more (about %d match%s to round %d)." % [
			StoreCatalog.thousands(have), StoreCatalog.amount_text(short), ceili(float(short) / float(per)),
			"" if ceili(float(short) / float(per)) == 1 else "es", TYPICAL_ROUND], 17, MenuKit.INK.lightened(0.35))
		lack.name = "NotEnough"
		_side_box.add_child(lack)
		var nb: Button = MenuKit.button("Buy for %s" % StoreCatalog.amount_text(price), Callable(), 22, "")
		nb.name = "Buy"
		nb.disabled = true
		_side_box.add_child(nb)
		return
	if confirming:
		if confirm_price < 0:
			confirm_price = price
		var ask: Label = MenuKit.para("Buy %s for %s? You will have %s left." % [str(StoreCatalog.item(selected).get("name", selected)),
			StoreCatalog.amount_text(confirm_price), StoreCatalog.thousands(have - confirm_price)], 18, MenuKit.GOLD)
		ask.name = "Confirm"
		_side_box.add_child(ask)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var yes: Button = MenuKit.button("Yes, buy it", buy_confirmed, 22, "ui_confirm")
		yes.name = "ConfirmYes"
		h.add_child(yes)
		var no: Button = MenuKit.button("No", cancel_buy, 22, "ui_back")
		no.name = "ConfirmNo"
		h.add_child(no)
		_side_box.add_child(h)
		return
	var b: Button = MenuKit.button("Buy for %s" % StoreCatalog.amount_text(price), ask_buy, 22)
	b.name = "Buy"
	_side_box.add_child(b)


func _owned_rows(kind: String) -> void:
	var ol: Label = MenuKit.label("Owned", 24, MenuKit.GOLD, true)
	ol.name = "Owned"
	_side_box.add_child(ol)
	match kind:
		"bundle":
			_side_box.add_child(MenuKit.para("Every part is yours. Pick a part above to wear or use it.", 16, MenuKit.DIM.lightened(0.12)))
		"weapon":
			_side_box.add_child(MenuKit.para("It is in the Requisition Crate for your whole squad whenever you host a match or play solo (not under Classic Rules).", 16, MenuKit.DIM.lightened(0.12)))
		_:
			var on: bool = is_equipped(selected)
			var b: Button = MenuKit.button(equip_text(selected, on), equip_selected, 22, "ui_confirm")
			b.name = "Equip"
			b.disabled = on
			_side_box.add_child(b)
			_side_box.add_child(MenuKit.para("You can change it any time in Customize.", 15, MenuKit.DIM))


func equip_text(item_id: String, on: bool) -> String:
	var g: Dictionary = grant_of(item_id)
	match str(g.get("kind", "")):
		"outfit":
			var s: String = str(Cosmetics.row("outfit", str(g.get("id", ""))).get("survivor", "")).capitalize()
			return "%s is wearing it" % s if on else "Wear it (%s)" % s
		"camo", "stamp":
			var w: String = MenuCosmetics.weapon_name(weapon_for(item_id))
			return "On your %s" % w if on else "Use it on the %s" % w
		"chalk":
			return "This is your chalk mark" if on else "Make it your chalk mark"
	return "Equipped" if on else "Equip"


func ask_buy() -> void:
	print("[store] ask to buy %s" % (selected if shelf_kind != MOMENTS else "a %s from %s (%s)" % [make_kind, moment_key, crop]))
	confirming = true
	# T-403: the price the confirm shows is the price the click may charge
	confirm_price = backend.custom_price(make_kind) if shelf_kind == MOMENTS else backend.price(selected)
	_refocus_side("ConfirmYes")


func cancel_buy() -> void:
	confirming = false
	confirm_price = -1
	_refocus_side("Buy")


func _refocus_side(node_name: String) -> void:
	refresh_side()
	var c: Control = _side_box.find_child(node_name, true, false) as Control
	if c != null and c.is_inside_tree() and c.focus_mode == Control.FOCUS_ALL:
		MenuKit.quiet()
		c.grab_focus()


## The confirmed purchase, through the backend. Returns its result dictionary.
func buy_confirmed() -> Dictionary:
	if shelf_kind == MOMENTS:
		return make_confirmed()
	print("[store] buy %s" % selected)
	confirming = false
	var res: Dictionary = backend.purchase(selected, confirm_price)   # (-1 when no confirm was shown: today's price)
	confirm_price = -1
	var nm: String = str(StoreCatalog.item(selected).get("name", selected))
	if str(res.get("reason", "")) == "price":
		# T-403: the price moved between the confirm and the click (the week turned on Monday): nothing was taken; the
		# confirm comes back with the new price, to be answered again
		var now_price: int = int(res.get("price", backend.price(selected)))
		_status = "The price of %s changed: it is %s now. Nothing was taken." % [nm, StoreCatalog.amount_text(now_price)]
		if now_price <= backend.wallet():
			confirming = true
			confirm_price = now_price
		refresh_side()
		rebuild(true)
		var again: Control = _side_box.find_child("ConfirmYes" if confirming else "Buy", true, false) as Control
		if again != null and again.is_inside_tree() and again.focus_mode == Control.FOCUS_ALL:
			MenuKit.quiet()
			_focus_later.call_deferred(again)
		return res
	if bool(res.get("ok", false)):
		if not bool(res.get("already", false)):
			bought += 1
			changed += 1
			AudioDirector.play_2d("ui_rank_up", -6.0, 0.0)
		_status = "%s is yours. %s left." % [nm, StoreCatalog.amount_text(int(res.get("balance", 0)))]
	elif str(res.get("reason", "")) == "funds":
		_status = "Not enough %s for %s: %d more needed. Nothing was taken." % [str(StoreCatalog.currency().get("name", "Coupons")), nm, int(res.get("short", 0))]
	else:
		_status = "%s could not be bought just now. Nothing was taken." % nm
	if badge != null:
		badge.refresh()
	refresh_side()
	rebuild(true)
	var act: Control = primary_action()
	if act != null and act.is_inside_tree():
		MenuKit.quiet()
		_focus_later.call_deferred(act)
	return res


# ================================================================== equip (the same checked setters Customize uses)

## Whether the picked single item is what the profile wears / uses now (a camo or ink: on the shown weapon).
func is_equipped(item_id: String) -> bool:
	var g: Dictionary = grant_of(item_id)
	var cid: String = str(g.get("id", ""))
	match str(g.get("kind", "")):
		"outfit":
			return ProfileSave.outfit_of(str(Cosmetics.row("outfit", cid).get("survivor", ""))) == cid
		"camo":
			return str(ProfileSave.weapon_cosmetic(StringName(weapon_for(item_id)))["camo"]) == cid
		"stamp":
			return str(ProfileSave.weapon_cosmetic(StringName(weapon_for(item_id)))["stamp"]) == cid
		"chalk":
			return str(ProfileSave.profile.get("chalk", "")) == cid
	return false


func equip_selected() -> void:
	equip(selected)


## Wears / uses an owned item: the outfit on its survivor, the camo or ink on the shown weapon, the chalk mark as
## yours. Goes through ProfileSave's checked setters (a locked item never lands), saves, and tells the squad.
func equip(item_id: String) -> bool:
	print("[store] equip %s" % item_id)
	if not backend.owns(item_id):
		return false
	var g: Dictionary = grant_of(item_id)
	var cid: String = str(g.get("id", ""))
	var ok: bool = false
	match str(g.get("kind", "")):
		"outfit":
			ok = ProfileSave.set_outfit(str(Cosmetics.row("outfit", cid).get("survivor", "")), cid)
		"camo":
			ok = ProfileSave.set_weapon_cosmetic(StringName(weapon_for(item_id)), "camo", cid)
		"stamp":
			ok = ProfileSave.set_weapon_cosmetic(StringName(weapon_for(item_id)), "stamp", cid)
		"chalk":
			if Cosmetics.known("chalk", cid) and ProfileSave.cosmetic_unlocked("chalk", cid):
				ProfileSave.profile["chalk"] = cid
				ok = true
	if not ok:
		return false
	changed += 1
	ProfileSave.save_profile()
	Net.send_identity()
	_status = "%s equipped. Your squad sees it now." % str(StoreCatalog.item(item_id).get("name", item_id))
	refresh_side()
	rebuild(true)
	return true


# ================================================================== the preview

## What the preview shows for an item: {mode: weapon / character / chalk / none, ...} (pure, so a test can read it).
func preview_plan(item_id: String) -> Dictionary:
	var row: Dictionary = StoreCatalog.item(item_id)
	var kind: String = str(row.get("kind", ""))
	if kind == "bundle":
		var parts: Array = StoreCatalog.parts_of(item_id)
		return preview_plan(str(parts[0])) if not parts.is_empty() else {"mode": "none"}
	if kind == "weapon":
		return {"mode": "weapon", "weapon": str((row.get("weapon", {}) as Dictionary).get("id", "m1911")), "entry": {"camo": "", "charm": "", "stamp": "", "tally": 0}}
	var g: Dictionary = grant_of(item_id)
	var cid: String = str(g.get("id", ""))
	match str(g.get("kind", "")):
		"camo":
			return {"mode": "weapon", "weapon": weapon_for(item_id), "entry": {"camo": cid, "charm": "", "stamp": "", "tally": 0}}
		"stamp":
			var w: String = weapon_for(item_id)
			return {"mode": "weapon", "weapon": w, "entry": {"camo": String(ProfileSave.camo_for(StringName(w))), "charm": "", "stamp": cid,
				"tally": maxi(ProfileSave.weapon_kills(StringName(w)), DEMO_TALLY)}}
		"outfit":
			return {"mode": "character", "survivor": str(Cosmetics.row("outfit", cid).get("survivor", "dutch")), "outfit": cid}
		"chalk":
			return {"mode": "chalk", "chalk": cid}
	return {"mode": "none"}


func _refresh_preview() -> void:
	if view == null or selected == "":
		return
	var plan: Dictionary = preview_plan(selected)
	print("[store] preview %s: %s" % [selected, str(plan)])   # T-401: before the 3D preview is built
	match str(plan.get("mode", "none")):
		"weapon":
			view.show_weapon(str(plan["weapon"]), &"", "", plan["entry"])
		"character":
			view.show_character(str(plan["survivor"]), str(plan["outfit"]))
		"chalk":
			view.show_node(chalk_wall(str(plan["chalk"])), "chalk|" + str(plan["chalk"]), "sway")
	print("[store] preview built")


## A patch of plaster wall with the chalk mark on it, drawn by the game's own chalk renderer (ChalkMark.texture_for:
## the same picture a match puts on a wall).
static func chalk_wall(chalk_id: String) -> Node3D:
	var wall: Node3D = Node3D.new()
	wall.name = "ChalkWall"
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.9, 0.9, 0.04)
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.27, 0.24)
	m.roughness = 1.0
	mi.material_override = m
	wall.add_child(mi)
	var tex: Texture2D = ChalkMark.texture_for(chalk_id)
	if tex != null:
		var mark: MeshInstance3D = MeshInstance3D.new()
		mark.name = "Mark"
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(0.78, 0.78)
		mark.mesh = qm
		var mm: StandardMaterial3D = StandardMaterial3D.new()
		mm.albedo_texture = tex
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		mark.material_override = mm
		mark.position = Vector3(0, 0, -0.022)
		mark.rotation = Vector3(0, PI, 0)   # the wall faces the camera along -Z, as a survivor does
		wall.add_child(mark)
	return wall


# ================================================================== Your Moments (T-405)

## The shelf: why there is nothing (no moment saved, the switch off) or the moments, newest match first.
## Reads the saved moments again; keeps the picked one when it is still there, else picks the newest.
func _load_moments() -> void:
	moments = CustomCards.list_moments()
	if _moment(moment_key).is_empty():
		moment_key = str((moments[0] as Dictionary)["key"]) if not moments.is_empty() else ""


func _moments_shelf() -> void:
	var was: String = moment_key
	_load_moments()
	if moment_key != was:
		refresh_side()
	if not MatchMoments.is_on():
		var off: Label = MenuKit.para("Save my best moments is off (Settings > Gameplay > Squad): new matches save no pictures. Moments you already have are below.", 17, MenuKit.GOLD.darkened(0.1))
		off.name = "MomentsOff"
		content.add_child(off)
	if moments.is_empty():
		var none: Label = MenuKit.label("Play a match: your best moments are saved here.", 24, MenuKit.GOLD, true)
		none.name = "NoMoments"
		content.add_child(none)
		content.add_child(MenuKit.para("A burst of kills, a takedown, a boss or the airship brought down, a last stand, a close call or a new best round: up to six pictures a match, on your own PC. Then the darkroom can print one as a calling card (%s) or an emblem (%s)." % [
			StoreCatalog.amount_text(backend.custom_price("calling_card")), StoreCatalog.amount_text(backend.custom_price("emblem"))], 17, MenuKit.PAPER))
		if _tabs.has(MOMENTS):
			focus_target = _tabs[MOMENTS]
		return
	content.add_child(MenuKit.para("A calling card costs %s and an emblem %s. You keep up to %d; delete one in Customize > Player Card." % [
		StoreCatalog.amount_text(backend.custom_price("calling_card")), StoreCatalog.amount_text(backend.custom_price("emblem")), CustomCards.cap()], 16, MenuKit.DIM.lightened(0.12)))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "Grid"
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	for i: int in moments.size():
		var m: Dictionary = moments[i]
		var key: String = str(m["key"])
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(MOMENT_CELL_W, 0)
		cell.add_theme_constant_override("separation", 2)
		var b: Button = MenuKit.button(_moment_button_text(m, key == moment_key), press_moment.bind(key), 17)
		b.name = "Moment_%d" % i
		b.custom_minimum_size.x = MOMENT_CELL_W
		b.clip_text = true
		b.tooltip_text = str(m.get("line", ""))
		b.focus_entered.connect(select_moment.bind(key))
		cell.add_child(b)
		var sub: Label = MenuKit.para(_moment_where(m), 14, MenuKit.DIM)
		sub.custom_minimum_size = Vector2(MOMENT_CELL_W, 0)
		cell.add_child(sub)
		flow.add_child(cell)
		if key == moment_key:
			focus_target = b
	content.add_child(flow)


func _moment_button_text(m: Dictionary, picked: bool) -> String:
	var line: String = str(m.get("line", ""))
	if line == "":
		line = str(m.get("kind", "moment")).capitalize()
	return ("> " if picked else "") + (line.left(58) + "..." if line.length() > 60 else line)


## "Crossroads Inn  ·  2026-12-09  ·  round 14"
func _moment_where(m: Dictionary) -> String:
	var parts: PackedStringArray = []
	var map_name: String = str(m.get("map_name", ""))
	parts.append(map_name if map_name != "" else str(m.get("map_id", "")))
	if str(m.get("date", "")) != "":
		parts.append(str(m["date"]))
	if int(m.get("round", 0)) > 0:
		parts.append("round %d" % int(m["round"]))
	return "  ·  ".join(parts)


func _moment(key: String) -> Dictionary:
	if key == "":
		return {}
	for m: Variant in moments:
		if str((m as Dictionary)["key"]) == key:
			return m
	return {}


## Picks a moment (the focus moved onto it). Does not rebuild the shelf.
func select_moment(key: String) -> void:
	if key == moment_key or _moment(key).is_empty():
		return
	print("[store] moment %s" % key)
	moment_key = key
	confirming = false
	confirm_price = -1
	if content != null:
		for n: Node in content.find_children("Moment_*", "Button", true, false):
			var i: int = int(str(n.name).trim_prefix("Moment_"))
			if i >= 0 and i < moments.size():
				(n as Button).text = _moment_button_text(moments[i], str((moments[i] as Dictionary)["key"]) == moment_key)
	refresh_side()


func press_moment(key: String) -> void:
	select_moment(key)
	var act: Control = primary_action()
	if act != null and act.is_inside_tree():
		MenuKit.quiet()
		act.grab_focus()


## Calling card or emblem.
func pick_make_kind(kind: String) -> void:
	if not CustomCards.KINDS.has(kind):
		return
	print("[store] make kind %s" % kind)
	make_kind = kind
	crop = CustomCards.default_crop(kind)
	confirming = false
	confirm_price = -1
	_refocus_side("Make_" + kind)


func pick_crop(pos: String) -> void:
	if not CustomCards.crops(make_kind).has(pos):
		return
	print("[store] crop %s" % pos)
	crop = pos
	confirming = false
	confirm_price = -1
	_refocus_side("Crop_" + pos)


## The still of a moment (cached on the page), null when its file is gone or unreadable.
func moment_still(m: Dictionary) -> Image:
	var p: String = str(m.get("path", ""))
	if not _stills.has(p):
		_stills[p] = CustomCards.load_still(p)
	return _stills[p]


## The picture the purchase would make now (the preview IS this), null without a still.
func crop_image() -> Image:
	var m: Dictionary = _moment(moment_key)
	if m.is_empty():
		return null
	return CustomCards.make_image(moment_still(m), make_kind, crop)


## The item already made from the picked moment, kind and crop ("" when none).
func made_id() -> String:
	var m: Dictionary = _moment(moment_key)
	if m.is_empty():
		return ""
	return CustomCards.find_by_source(ProfileSave.profile, CustomCards.request_key(CustomCards.request_for(m, make_kind, crop)))


func _moment_side() -> void:
	if not CustomCards.crops(make_kind).has(crop):
		crop = CustomCards.default_crop(make_kind)
	var m: Dictionary = _moment(moment_key)
	if m.is_empty():
		_side_box.add_child(MenuKit.para("Nothing to print yet. Play a match: your best moments are saved here.", 18, MenuKit.DIM))
		return
	var nm: Label = MenuKit.label("Your moment", 26, MenuKit.GOLD, true)
	nm.name = "Name"
	_side_box.add_child(nm)
	_side_box.add_child(MenuKit.para(str(m.get("line", "")), 17, MenuKit.PAPER))
	_side_box.add_child(MenuKit.para(_moment_where(m), 15, MenuKit.DIM))
	var kinds: HBoxContainer = HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 10)
	for k: String in CustomCards.KINDS:
		var kb: Button = MenuKit.button(("> " if k == make_kind else "") + ("Make a calling card" if k == "calling_card" else "Make an emblem"), pick_make_kind.bind(k), 18)
		kb.name = "Make_" + k
		kinds.add_child(kb)
	_side_box.add_child(kinds)
	var crops: HBoxContainer = HBoxContainer.new()
	crops.add_theme_constant_override("separation", 8)
	crops.add_child(MenuKit.label("Crop", 17, MenuKit.DIM))
	for pos: String in CustomCards.crops(make_kind):
		var cb: Button = MenuKit.button(("> " if pos == crop else "") + CustomCards.crop_word(pos), pick_crop.bind(pos), 16)
		cb.name = "Crop_" + pos
		crops.add_child(cb)
	_side_box.add_child(crops)
	var still: Image = moment_still(m)
	var pic: Image = CustomCards.make_image(still, make_kind, crop) if still != null else null
	if pic == null:
		var gone: Label = MenuKit.para("This picture is gone or cannot be read (only the newest matches are kept). Nothing can be made from it.", 17, MenuKit.INK.lightened(0.35))
		gone.name = "MomentMissing"
		_side_box.add_child(gone)
		return
	var shown: Image = pic.duplicate()
	var pw: int = CARD_PREVIEW_W if make_kind == "calling_card" else EMBLEM_PREVIEW_W
	shown.resize(pw, maxi(1, roundi(float(pw) * shown.get_height() / shown.get_width())), Image.INTERPOLATE_BILINEAR)
	var tr: TextureRect = TextureRect.new()
	tr.name = "CropPreview"
	tr.texture = ImageTexture.create_from_image(shown)
	tr.stretch_mode = TextureRect.STRETCH_KEEP
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_side_box.add_child(tr)
	_side_box.add_child(MenuKit.para("That is the %s you get (%d x %d), from this part of the picture:" % [CustomCards.kind_word(make_kind),
		CustomCards.file_size(make_kind).x, CustomCards.file_size(make_kind).y], 14, MenuKit.DIM))
	var whole: TextureRect = TextureRect.new()
	whole.name = "StillPreview"
	whole.texture = ImageTexture.create_from_image(still_with_crop(still, make_kind, crop, STILL_PREVIEW_W))
	whole.stretch_mode = TextureRect.STRETCH_KEEP
	whole.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_side_box.add_child(whole)
	var have: String = made_id()
	if have != "":
		_made_rows(have)
		return
	_moment_buy_rows()


## The whole still, small, with the crop outlined in the card's gold (what the three crop buttons move).
static func still_with_crop(still: Image, kind: String, pos: String, w: int) -> Image:
	var r: Rect2i = CustomCards.crop_rect(still.get_size(), kind, pos)
	var img: Image = still.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	var h: int = maxi(1, roundi(float(w) * img.get_height() / img.get_width()))
	var k: float = float(w) / float(img.get_width())
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var dim: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	dim.fill(Color(0, 0, 0, 0.45))
	var sr: Rect2i = Rect2i(roundi(r.position.x * k), roundi(r.position.y * k), maxi(2, roundi(r.size.x * k)), maxi(2, roundi(r.size.y * k)))
	sr = sr.intersection(Rect2i(0, 0, w, h))
	dim.fill_rect(sr, Color(0, 0, 0, 0))
	img.blend_rect(dim, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var col: Color = Color(0.72, 0.55, 0.25)
	img.fill_rect(Rect2i(sr.position, Vector2i(sr.size.x, 2)), col)
	img.fill_rect(Rect2i(sr.position + Vector2i(0, sr.size.y - 2), Vector2i(sr.size.x, 2)), col)
	img.fill_rect(Rect2i(sr.position, Vector2i(2, sr.size.y)), col)
	img.fill_rect(Rect2i(sr.position + Vector2i(sr.size.x - 2, 0), Vector2i(2, sr.size.y)), col)
	return img


func _moment_buy_rows() -> void:
	var price: int = backend.custom_price(make_kind)
	var have: int = backend.wallet()
	var word: String = CustomCards.kind_word(make_kind)
	var pl: Label = MenuKit.label(StoreCatalog.amount_text(price), 24, MenuKit.PAPER, true)
	pl.name = "PriceLine"
	_side_box.add_child(pl)
	_side_box.add_child(MenuKit.para("Only you see the picture. Your squad, the lobby and your friends see the Field Photo %s in its place." % word, 15, MenuKit.DIM.lightened(0.12)))
	if CustomCards.count(ProfileSave.profile) >= CustomCards.cap():
		var full: Label = MenuKit.para("You keep at most %d cards and emblems made from your moments. Delete one in Customize > Player Card to make another." % CustomCards.cap(), 17, MenuKit.INK.lightened(0.35))
		full.name = "CapReached"
		_side_box.add_child(full)
		_disabled_make(price, word)
		return
	if price > have:
		var short: int = price - have
		var per: int = maxi(1, typical_match())
		var lack: Label = MenuKit.para("Not enough: you have %s and need %s more (about %d match%s to round %d)." % [
			StoreCatalog.thousands(have), StoreCatalog.amount_text(short), ceili(float(short) / float(per)),
			"" if ceili(float(short) / float(per)) == 1 else "es", TYPICAL_ROUND], 17, MenuKit.INK.lightened(0.35))
		lack.name = "NotEnough"
		_side_box.add_child(lack)
		_disabled_make(price, word)
		return
	if confirming:
		if confirm_price < 0:
			confirm_price = price
		var ask: Label = MenuKit.para("Make a %s from this moment for %s? You will have %s left. Only you see the picture; your squad sees the Field Photo." % [
			word, StoreCatalog.amount_text(confirm_price), StoreCatalog.thousands(have - confirm_price)], 18, MenuKit.GOLD)
		ask.name = "Confirm"
		_side_box.add_child(ask)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var yes: Button = MenuKit.button("Yes, make it", buy_confirmed, 22, "ui_confirm")
		yes.name = "ConfirmYes"
		h.add_child(yes)
		var no: Button = MenuKit.button("No", cancel_buy, 22, "ui_back")
		no.name = "ConfirmNo"
		h.add_child(no)
		_side_box.add_child(h)
		return
	var b: Button = MenuKit.button("Make it for %s" % StoreCatalog.amount_text(price), ask_buy, 22)
	b.name = "Buy"
	_side_box.add_child(b)


func _disabled_make(price: int, _word: String) -> void:
	var nb: Button = MenuKit.button("Make it for %s" % StoreCatalog.amount_text(price), Callable(), 22, "")
	nb.name = "Buy"
	nb.disabled = true
	_side_box.add_child(nb)


## This moment, kind and crop were made already: it is yours; wear it here or in Customize.
func _made_rows(id: String) -> void:
	var ol: Label = MenuKit.label("Made", 24, MenuKit.GOLD, true)
	ol.name = "Owned"
	_side_box.add_child(ol)
	var eq: Dictionary = ProfileSave.profile.get("equipped", {}) if ProfileSave.profile.get("equipped", {}) is Dictionary else {}
	var on: bool = str(eq.get(make_kind, "")) == id
	var b: Button = MenuKit.button(("It is on your card" if on else "Wear it on your card"), equip_custom.bind(id), 22, "ui_confirm")
	b.name = "Equip"
	b.disabled = on
	_side_box.add_child(b)
	_side_box.add_child(MenuKit.para("It is in Customize > Player Card, marked as yours. Another crop or the other kind is a new one.", 15, MenuKit.DIM))


## Wears a custom item the profile owns (the picture on this screen; the squad gets the stand-in).
func equip_custom(id: String) -> bool:
	print("[store] equip %s" % id)
	var it: Dictionary = CustomCards.item(ProfileSave.profile, id)
	if it.is_empty():
		return false
	if not (ProfileSave.profile.get("equipped", null) is Dictionary):
		ProfileSave.profile["equipped"] = {}
	(ProfileSave.profile["equipped"] as Dictionary)[str(it["kind"])] = id
	changed += 1
	ProfileSave.save_profile()
	Net.send_identity()
	_status = "Your %s is on your card. Your squad sees the Field Photo in its place." % CustomCards.kind_word(str(it["kind"]))
	refresh_side()
	rebuild(true)
	return true


## The confirmed Your Moments purchase, through the backend. Returns its result dictionary.
func make_confirmed() -> Dictionary:
	var m: Dictionary = _moment(moment_key)
	print("[store] make %s from %s (%s)" % [make_kind, moment_key, crop])
	confirming = false
	var word: String = CustomCards.kind_word(make_kind)
	var res: Dictionary = backend.make_custom(CustomCards.request_for(m, make_kind, crop), confirm_price)
	confirm_price = -1
	var reason: String = str(res.get("reason", ""))
	print("[store] made: ok %s, reason %s, item %s, charged %d" % [str(res.get("ok", false)), reason, str(res.get("made", "")), int(res.get("charged", 0))])
	if reason == "price":
		var now_price: int = int(res.get("price", backend.custom_price(make_kind)))
		_status = "The price of a %s changed: it is %s now. Nothing was taken." % [word, StoreCatalog.amount_text(now_price)]
		if now_price <= backend.wallet():
			confirming = true
			confirm_price = now_price
	elif bool(res.get("ok", false)):
		if bool(res.get("already", false)):
			_status = "You made this one already. Nothing was taken."
		else:
			bought += 1
			changed += 1
			AudioDirector.play_2d("ui_rank_up", -6.0, 0.0)
			_status = "Your %s is made. %s left. Wear it here or in Customize > Player Card." % [word, StoreCatalog.amount_text(int(res.get("balance", 0)))]
	else:
		match reason:
			"funds":
				_status = "Not enough %s for a %s: %d more needed. Nothing was taken." % [str(StoreCatalog.currency().get("name", "Coupons")), word, int(res.get("short", 0))]
			"cap":
				_status = "You keep at most %d. Delete one in Customize > Player Card first. Nothing was taken." % int(res.get("cap", CustomCards.cap()))
			"missing":
				_status = "The picture of this moment is gone or cannot be read. Nothing was taken."
			"write":
				_status = "The %s could not be saved on this PC. Nothing was taken." % word
			_:
				_status = "The %s could not be made just now. Nothing was taken." % word
	if badge != null:
		badge.refresh()
	refresh_side()
	rebuild(true)
	var act: Control = primary_action()
	if act != null and act.is_inside_tree():
		MenuKit.quiet()
		_focus_later.call_deferred(act)
	return res


## Focus next frame, if the control is still on the page then (the panel may have been rebuilt in between).
func _focus_later(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.focus_mode != Control.FOCUS_NONE:
		c.grab_focus()
