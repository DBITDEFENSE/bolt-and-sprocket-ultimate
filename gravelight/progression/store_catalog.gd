class_name StoreCatalog
extends RefCounted
## UPDATE 30 (T-399, docs/STORE.md): the Store's catalogue, read from data/gravelight/store.json (its _doc explains
## every key). Static and cached; reload() after a test edits the table. Prices, the bundle rule, the Featured row of
## the week and the catalogue's own checks (validate) are pure functions of the table, so a test pins each of them.
## NO REAL MONEY: every price is in Coupons, the currency earned by playing.

const PATH: String = "res://data/gravelight/store.json"
const SKIN_KINDS: PackedStringArray = ["camo", "outfit", "stamp", "chalk"]
const KINDS: PackedStringArray = ["camo", "outfit", "stamp", "chalk", "bundle", "weapon"]
const DEV_ARG: String = "--store-dev"

static var _cfg: Dictionary = {}
static var _items: Dictionary = {}      # id -> row
static var _order: Array = []           # ids in table order
static var _by_grant: Dictionary = {}   # "kind|cosmetic id" -> item id
static var _loaded: bool = false
## Tests and tools turn the developer items on (1) or off (0); -1 = store.json dev_items or the --store-dev argument.
static var dev_override: int = -1


static func reload() -> void:
	_cfg = GLData.load_json(PATH)
	_items.clear()
	_order.clear()
	_by_grant.clear()
	for v: Variant in _cfg.get("items", []):
		if not (v is Dictionary) or not (v as Dictionary).has("id"):
			continue
		var row: Dictionary = v
		var id: String = str(row["id"])
		if _items.has(id):
			continue
		_items[id] = row
		_order.append(id)
		for g: Variant in row.get("grants", []):
			if g is Dictionary:
				_by_grant["%s|%s" % [str((g as Dictionary).get("kind", "")), str((g as Dictionary).get("id", ""))]] = id
	_loaded = true


static func _ensure() -> void:
	if not _loaded:
		reload()


static func cfg() -> Dictionary:
	_ensure()
	return _cfg


## The currency's words: {name "Coupons", one "Coupon", subtitle, line}.
static func currency() -> Dictionary:
	return cfg().get("currency", {"name": "Coupons", "one": "Coupon"})


## "1,240 Coupons" / "1 Coupon".
static func amount_text(n: int) -> String:
	var c: Dictionary = currency()
	return "%s %s" % [thousands(n), str(c.get("one", "Coupon")) if n == 1 else str(c.get("name", "Coupons"))]


static func thousands(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Developer items (the weapon pipe's test entry) are live: store.json dev_items, the --store-dev user argument, or
## dev_override.
## T-403: the --store-dev argument counts only for the owner's tools, never in a player's game. OS.is_debug_build()
## alone cannot tell them apart (Play.bat and the launcher start the same editor binary, a debug build), so the
## argument also needs a profile other than the player's own: a headless run (ProfileSave points it at
## _headless_profile, T-389) or a tool that set a _qa_ / test profile. A test item bought there stays in that profile.
static func dev_enabled() -> bool:
	if dev_override >= 0:
		return dev_override == 1
	return bool(cfg().get("dev_items", false)) or (OS.get_cmdline_user_args().has(DEV_ARG) and dev_arg_allowed(OS.is_debug_build(), ProfileSave.path))


## Pure, for the test: whether --store-dev may switch the developer items on in this run.
static func dev_arg_allowed(debug_build: bool, profile_path: String) -> bool:
	return debug_build and profile_path != ProfileSave.PATH


static func item(id: String) -> Dictionary:
	_ensure()
	return _items.get(id, {})


static func has_item(id: String) -> bool:
	_ensure()
	return _items.has(id)


## Every item id in table order (developer items only while they are live, unless `with_dev`).
static func ids(with_dev: bool = false) -> Array:
	_ensure()
	var out: Array = []
	var dev: bool = with_dev or dev_enabled()
	for id: Variant in _order:
		if dev or not bool((_items[id] as Dictionary).get("dev", false)):
			out.append(id)
	return out


## The item ids of one shelf (a kind), in table order.
static func shelf(kind: String) -> Array:
	var out: Array = []
	for id: Variant in ids():
		if str((_items[id] as Dictionary).get("kind", "")) == kind:
			out.append(id)
	return out


static func shelves() -> Array:
	return cfg().get("shelves", [])


## The store item that grants a cosmetic ("" when the Store does not sell it): Customize's "In the Store".
static func item_for(kind: String, cosmetic_id: String) -> String:
	_ensure()
	return str(_by_grant.get("%s|%s" % [kind, cosmetic_id], ""))


## The single items a purchase of `id` hands over: the item itself, or a bundle's parts.
static func parts_of(id: String) -> Array:
	var row: Dictionary = item(id)
	if str(row.get("kind", "")) != "bundle":
		return [id] if not row.is_empty() else []
	var out: Array = []
	for p: Variant in row.get("parts", []):
		if has_item(str(p)) and str(item(str(p)).get("kind", "")) != "bundle":
			out.append(str(p))
	return out


## Owned: a single item in `owned`; a bundle when every part is (or the bundle id itself is listed).
static func is_owned(id: String, owned: Array) -> bool:
	if owned.has(id):
		return true
	var row: Dictionary = item(id)
	if str(row.get("kind", "")) != "bundle":
		return false
	var parts: Array = parts_of(id)
	if parts.is_empty():
		return false
	for p: Variant in parts:
		if not owned.has(p):
			return false
	return true


## The price before this week's Featured discount: a single item's own price; a bundle = the prices of the parts
## not yet owned, less bundle_discount_pct, rounded down (0 with every part owned).
static func base_price(id: String, owned: Array = []) -> int:
	var row: Dictionary = item(id)
	if row.is_empty():
		return 0
	if str(row.get("kind", "")) != "bundle":
		return maxi(0, int(row.get("price", 0)))
	var sum: int = 0
	for p: Variant in parts_of(id):
		if not owned.has(p):
			sum += maxi(0, int(item(str(p)).get("price", 0)))
	var pct: int = clampi(int(cfg().get("bundle_discount_pct", 0)), 0, 90)
	return (sum * (100 - pct)) / 100


## What a bundle's parts cost bought one by one (the parts not yet owned), for "you save N".
static func parts_price(id: String, owned: Array = []) -> int:
	var sum: int = 0
	for p: Variant in parts_of(id):
		if not owned.has(p):
			sum += maxi(0, int(item(str(p)).get("price", 0)))
	return sum


## What `id` costs this profile this week: base_price, less the Featured discount when it is in the week's row.
static func price_of(id: String, owned: Array = [], week: int = -1) -> int:
	var p: int = base_price(id, owned)
	if week >= 0 and featured_ids(week).has(id):
		var pct: int = clampi(int((cfg().get("featured", {}) as Dictionary).get("discount_pct", 0)), 0, 90)
		p = (p * (100 - pct)) / 100
	return p


# ================================================================== Featured: a fixed list, turned by the calendar week

## Whole weeks from the table's epoch (a Monday) to `date` {year, month, day}; 0 before the epoch.
static func week_index(date: Dictionary) -> int:
	var f: Dictionary = cfg().get("featured", {})
	var ep: PackedStringArray = str(f.get("epoch", "2026-01-05")).split("-")
	if ep.size() != 3:
		return 0
	var e: int = int(Time.get_unix_time_from_datetime_dict({"year": int(ep[0]), "month": int(ep[1]), "day": int(ep[2]), "hour": 0, "minute": 0, "second": 0}))
	var d: int = int(Time.get_unix_time_from_datetime_dict({"year": int(date.get("year", 1970)), "month": int(date.get("month", 1)),
		"day": int(date.get("day", 1)), "hour": 0, "minute": 0, "second": 0}))
	return maxi(0, (d - e) / (7 * 86400))


## This week's Featured row (item ids that exist and are on the shelves), from the fixed list.
static func featured_ids(week: int) -> Array:
	var weeks: Array = (cfg().get("featured", {}) as Dictionary).get("weeks", [])
	if weeks.is_empty() or week < 0:
		return []
	var out: Array = []
	var live: Array = ids()
	for id: Variant in weeks[week % weeks.size()]:
		if live.has(str(id)) and not out.has(str(id)):
			out.append(str(id))
	return out


static func featured_discount_pct() -> int:
	return clampi(int((cfg().get("featured", {}) as Dictionary).get("discount_pct", 0)), 0, 90)


# ================================================================== weapons: entitlements, never stronger guns

## The Requisition Crate rows the weapon items in `owned` add ({id, tier, weight}); developer items only while they
## are live; an item whose weapon is not in weapons.json adds nothing.
static func crate_rows(owned: Array) -> Array:
	var out: Array = []
	var weps: Dictionary = GLData.table("weapons").get("weapons", {})
	for id: Variant in ids():
		var row: Dictionary = item(str(id))
		if str(row.get("kind", "")) != "weapon" or not owned.has(id):
			continue
		var w: Dictionary = row.get("weapon", {}) if row.get("weapon", {}) is Dictionary else {}
		var wid: String = str(w.get("id", ""))
		if not weps.has(wid):
			continue
		var cr: Dictionary = w.get("crate", {}) if w.get("crate", {}) is Dictionary else {}
		out.append({"id": wid, "tier": str(cr.get("tier", "C")), "weight": maxf(0.0, float(cr.get("weight", 1.0))), "store_item": str(id)})
	return out


# ================================================================== the catalogue's own checks (test_u30_store)

## Every fault in the table, in plain words ([] = a sound catalogue): unique ids, known kinds, a name and a line,
## whole prices above 0, every grant a real cosmetic row whose unlock is exactly {"store": <item id>} (so nothing
## another rule already unlocks is sold), no cosmetic sold twice, bundles of two or more real single items, a
## weapon item naming a real weapon, Featured rows naming real items, the earn and grant numbers sane.
static func validate() -> PackedStringArray:
	var bad: PackedStringArray = []
	var d: Dictionary = GLData.load_json(PATH)
	var seen: Dictionary = {}
	var granted: Dictionary = {}
	var rows: Dictionary = {}
	for v: Variant in d.get("items", []):
		if not (v is Dictionary):
			bad.append("an item is not an object")
			continue
		var r: Dictionary = v
		var id: String = str(r.get("id", ""))
		if not Cosmetics.is_id(id) or not id.begins_with("store_"):
			bad.append("%s: an item id is store_ and lower-case words" % id)
		if seen.has(id):
			bad.append("%s: listed twice" % id)
		seen[id] = true
		rows[id] = r
		var kind: String = str(r.get("kind", ""))
		if not KINDS.has(kind):
			bad.append("%s: unknown kind %s" % [id, kind])
		if str(r.get("name", "")) == "" or str(r.get("line", "")) == "":
			bad.append("%s: needs a name and a plain line" % id)
		if kind != "bundle":
			var pr: Variant = r.get("price", null)
			if not (pr is float or pr is int) or float(pr) <= 0.0 or float(pr) != floorf(float(pr)):
				bad.append("%s: the price is a whole number above 0" % id)
		if SKIN_KINDS.has(kind):
			var gs: Array = r.get("grants", []) if r.get("grants", []) is Array else []
			if gs.is_empty():
				bad.append("%s: grants nothing" % id)
			for g: Variant in gs:
				var gk: String = str((g as Dictionary).get("kind", "")) if g is Dictionary else ""
				var gid: String = str((g as Dictionary).get("id", "")) if g is Dictionary else ""
				if gk != kind:
					bad.append("%s: grants a %s from a %s shelf" % [id, gk, kind])
				var crow: Dictionary = Cosmetics.row(gk, gid)
				if crow.is_empty():
					bad.append("%s: grants %s %s, which is not in its cosmetics table" % [id, gk, gid])
					continue
				var u: Variant = crow.get("unlock", null)
				if bool(crow.get("free", false)) or not (u is Dictionary) or (u as Dictionary).size() != 1 or str((u as Dictionary).get("store", "")) != id:
					bad.append("%s: %s must unlock by exactly {\"store\": \"%s\"} (nothing another rule unlocks is sold)" % [id, gid, id])
				if granted.has(gk + "|" + gid):
					bad.append("%s: %s is already sold by %s" % [id, gid, granted[gk + "|" + gid]])
				granted[gk + "|" + gid] = id
		if kind == "weapon":
			var w: Dictionary = r.get("weapon", {}) if r.get("weapon", {}) is Dictionary else {}
			if not (GLData.table("weapons").get("weapons", {}) as Dictionary).has(str(w.get("id", ""))):
				bad.append("%s: weapon %s is not in weapons.json" % [id, str(w.get("id", ""))])
			var cr: Dictionary = w.get("crate", {}) if w.get("crate", {}) is Dictionary else {}
			if not ["A", "B", "C"].has(str(cr.get("tier", ""))) or float(cr.get("weight", 0.0)) <= 0.0:
				bad.append("%s: the crate row needs a tier A/B/C and a weight above 0" % id)
	for id2: Variant in rows.keys():
		var r2: Dictionary = rows[id2]
		if str(r2.get("kind", "")) != "bundle":
			continue
		var parts: Array = r2.get("parts", []) if r2.get("parts", []) is Array else []
		if parts.size() < 2:
			bad.append("%s: a bundle has two or more parts" % id2)
		var pseen: Dictionary = {}
		for p: Variant in parts:
			if not rows.has(str(p)) or not SKIN_KINDS.has(str((rows[str(p)] as Dictionary).get("kind", ""))):
				bad.append("%s: part %s is not a single skin on the shelves" % [id2, p])
			if pseen.has(str(p)):
				bad.append("%s: part %s twice" % [id2, p])
			pseen[str(p)] = true
			if rows.has(str(p)) and bool((rows[str(p)] as Dictionary).get("dev", false)):
				bad.append("%s: part %s is a developer item" % [id2, p])
	# every store-unlocked cosmetic row is sold by the item it names
	for ck: String in SKIN_KINDS:
		for crow2: Dictionary in Cosmetics.rows(ck):
			var u2: Variant = crow2.get("unlock", null)
			if u2 is Dictionary and (u2 as Dictionary).has("store"):
				var item_id: String = str((u2 as Dictionary)["store"])
				if str(granted.get(ck + "|" + str(crow2["id"]), "")) != item_id:
					bad.append("%s names store item %s, which does not grant it" % [crow2["id"], item_id])
	var f: Dictionary = d.get("featured", {}) if d.get("featured", {}) is Dictionary else {}
	var weeks: Array = f.get("weeks", []) if f.get("weeks", []) is Array else []
	if weeks.is_empty():
		bad.append("featured: no weeks")
	for i: int in weeks.size():
		var wk: Array = weeks[i] if weeks[i] is Array else []
		if wk.is_empty():
			bad.append("featured week %d is empty" % i)
		for fid: Variant in wk:
			if not rows.has(str(fid)) or bool((rows[str(fid)] as Dictionary).get("dev", false)) or str((rows[str(fid)] as Dictionary).get("kind", "")) == "weapon":
				bad.append("featured week %d: %s is not a skin or bundle on the shelves" % [i, fid])
	if int(f.get("discount_pct", 0)) < 0 or int(f.get("discount_pct", 0)) > 50:
		bad.append("featured: discount_pct is 0..50")
	if int(d.get("bundle_discount_pct", 0)) < 0 or int(d.get("bundle_discount_pct", 0)) > 50:
		bad.append("bundle_discount_pct is 0..50")
	var e: Dictionary = d.get("earn", {}) if d.get("earn", {}) is Dictionary else {}
	for k: String in ["per_round_survived", "per_challenge", "first_match_of_day", "match_cap"]:
		if int(e.get(k, -1)) < 0:
			bad.append("earn.%s is missing or negative" % k)
	if int(e.get("per_round_survived", 0)) <= 0:
		bad.append("earn.per_round_survived must pay something")
	var g2: Dictionary = d.get("grant", {}) if d.get("grant", {}) is Dictionary else {}
	for k2: String in ["min_matches", "per_rank", "per_prestige", "cap"]:
		if int(g2.get(k2, -1)) < 0:
			bad.append("grant.%s is missing or negative" % k2)
	for word: String in ["name", "one"]:
		if str((d.get("currency", {}) as Dictionary).get(word, "")) == "":
			bad.append("currency.%s is missing" % word)
	return bad
