class_name Cosmetics
extends RefCounted
## UPDATE 22 (T-297, docs/gravelight/MULTIPLAYER_PROGRESSION.md sections 3-5): the catalogue of every cosmetic id a
## profile can equip and the identity payload can carry. Rows live in data/gravelight/cosmetics/*.json, one file per
## family so the section branches don't collide:
##   cards.json       calling_card, emblem, title, showcase   (UPDATE 22 section 2)
##   camos.json       camo (challenge and class mastery camos; the kill camos come from progression.json)   (3)
##   outfits.json     outfit (each row names its survivor)   (5)
##   charms.json      charm   (5)
##   stamps.json      stamp   (5)
##   chalk.json       chalk   (7)
##   gestures.json    gesture   (7)
##   quick_chat.json  quick_chat   (7)
##   challenge_rewards.json  calling_card, emblem, title, charm paid by challenges and Sealed Orders   (4)
## Each file: {"_doc": ..., "<kind>": [{"id": ..., "name": ..., "unlock": {...}?}, ...], "defaults": {kind: id}}.
## The pre-UPDATE 22 ids (progression.json unlocks, Commendation emblems, challenge cards, kill camos, Nachtglas) are
## folded in, so every id an old profile has equipped stays valid. Static and cached: call reload() after editing a
## table at runtime (tests).

const DIR: String = "res://data/gravelight/cosmetics/"
const FILES: PackedStringArray = ["cards", "camos", "outfits", "charms", "stamps", "chalk", "gestures", "quick_chat", "challenge_rewards"]
const KINDS: PackedStringArray = ["calling_card", "emblem", "title", "showcase", "camo", "outfit", "charm", "stamp",
	"chalk", "gesture", "quick_chat"]
const SURVIVORS: PackedStringArray = ["dutch", "peg", "deacon", "wren"]
## Ids are short lower-case words: anything else is never a known id (and never reaches a lookup).
const ID_MAX: int = 48

static var _rows: Dictionary = {}       # kind -> {id: row}
static var _order: Dictionary = {}      # kind -> [ids] in table order
static var _defaults: Dictionary = {}   # kind -> id
static var _loaded: bool = false


static func reload() -> void:
	_rows.clear()
	_order.clear()
	_defaults.clear()
	for k: String in KINDS:
		_rows[k] = {}
		_order[k] = []
	for f: String in FILES:
		var path: String = DIR + f + ".json"
		if not FileAccess.file_exists(path):
			continue
		var d: Dictionary = GLData.load_json(path)
		for k: String in KINDS:
			for v: Variant in d.get(k, []):
				if v is Dictionary and (v as Dictionary).has("id"):
					_add(k, v as Dictionary)
		var defs: Variant = d.get("defaults", {})
		if defs is Dictionary:
			for k2: Variant in (defs as Dictionary).keys():
				_defaults[str(k2)] = str((defs as Dictionary)[k2])
	_fold_legacy()
	_loaded = true


static func _ensure() -> void:
	if not _loaded:
		reload()


static func _add(kind: String, row: Dictionary) -> void:
	var id: String = str(row["id"])
	if not is_id(id):
		push_warning("Cosmetics: bad %s id %s" % [kind, id])
		return
	if not (_rows[kind] as Dictionary).has(id):
		(_order[kind] as Array).append(id)
	(_rows[kind] as Dictionary)[id] = row


## The ids that existed before UPDATE 22: rank unlocks, Commendation emblems, challenge cards, kill camos.
static func _fold_legacy() -> void:
	var prog: Dictionary = GLData.load_json("res://data/gravelight/progression.json")
	for u: Variant in prog.get("unlocks", []) + prog.get("commendations", []):
		var r: Dictionary = u as Dictionary
		var kind: String = str(r.get("kind", ""))
		if kind == "calling_card" or kind == "emblem":
			if not (_rows[kind] as Dictionary).has(str(r["id"])):
				_add(kind, {"id": str(r["id"]), "name": str(r.get("name", r["id"])), "legacy": true,
					"unlock": {"rank": int(r.get("rank", 0)), "prestige": int(r.get("prestige", 0))}})
	for c: Variant in (prog.get("challenges", {}) as Dictionary).get("pool", []):
		var cr: Dictionary = c as Dictionary
		var card: String = str(cr.get("card", ""))
		if card != "" and not (_rows["calling_card"] as Dictionary).has(card):
			_add("calling_card", {"id": card, "name": str(cr.get("name", card)), "legacy": true, "unlock": {"challenge": str(cr["id"])}})
	var camos: Dictionary = prog.get("camos", {})
	for t: Variant in camos.get("thresholds", []):
		var tr: Dictionary = t as Dictionary
		if not (_rows["camo"] as Dictionary).has(str(tr["id"])):
			_add("camo", {"id": str(tr["id"]), "name": str(tr.get("name", tr["id"])), "kind": "kills", "legacy": true})
	var meta: Dictionary = camos.get("meta", {})
	if meta.has("id") and not (_rows["camo"] as Dictionary).has(str(meta["id"])):
		_add("camo", {"id": str(meta["id"]), "name": str(meta.get("name", meta["id"])), "kind": "meta", "legacy": true})


## True for a string that can be an id: 1..48 of a-z 0-9 _.
static func is_id(s: String) -> bool:
	if s.is_empty() or s.length() > ID_MAX:
		return false
	for ch: String in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


static func known(kind: String, id: String) -> bool:
	_ensure()
	if id == default_of(kind) and id != "":
		return true
	return is_id(id) and (_rows.get(kind, {}) as Dictionary).has(id)


static func row(kind: String, id: String) -> Dictionary:
	_ensure()
	return (_rows.get(kind, {}) as Dictionary).get(id, {})


## Every row of a kind, in table order.
static func rows(kind: String) -> Array:
	_ensure()
	var out: Array = []
	for id: Variant in _order.get(kind, []):
		out.append(_rows[kind][id])
	return out


## The free item of a slot ("" when a kind has none, e.g. title: no title).
static func default_of(kind: String) -> String:
	_ensure()
	match kind:
		"outfit":
			return "default"
	return str(_defaults.get(kind, ""))


## A survivor's outfit ids (the default first).
static func outfits_for(survivor: String) -> Array:
	var out: Array = ["default"]
	for r: Dictionary in rows("outfit"):
		if str(r.get("survivor", "")) == survivor:
			out.append(str(r["id"]))
	return out


static func outfit_fits(survivor: String, id: String) -> bool:
	return id == "default" or (known("outfit", id) and str(row("outfit", id).get("survivor", "")) == survivor)


## The default gesture wheel and quick-chat set (ids), from the tables' "defaults" lists.
static func default_list(kind: String, n: int) -> Array:
	_ensure()
	var out: Array = []
	for r: Dictionary in rows(kind):
		if bool(r.get("default", false)) and out.size() < n:
			out.append(str(r["id"]))
	return out
