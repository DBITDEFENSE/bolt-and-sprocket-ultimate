class_name OutfitLook
extends RefCounted
## UPDATE 22 section 5 (T-302; docs/gravelight/MULTIPLAYER_PROGRESSION.md, docs/u22/t302_outfits.md): what an outfit
## looks like. An outfit row (data/gravelight/cosmetics/outfits.json, read through Cosmetics) is a colourway of its
## survivor's own kit: `look` maps a part key (characters.json part_keys: cloth, cloth2, helmet, hat, knit, glove ...)
## to {color [r,g,b] sRGB, roughness, wear}. PeopleBodies bakes it into the body's kit colours (one mesh per survivor
## and outfit, cached), RemoteBody's primitive fallback tints its boxes with it, and the first-person arms (Arms) take
## their sleeve and glove colours from it. "default" (or "", or an unknown id) is the survivor's own palette: no change.
## Pure and static: tests call it without a scene.

const DEFAULT: String = "default"


## The outfit row for an id ({} for "default", "" or an id that isn't an outfit).
static func row(outfit_id: String) -> Dictionary:
	if outfit_id == "" or outfit_id == DEFAULT:
		return {}
	return Cosmetics.row("outfit", outfit_id)


## The look table of an outfit: part key -> {color?, roughness?, wear?} ({} = the survivor's own palette).
static func look_of(outfit_id: String) -> Dictionary:
	var r: Dictionary = row(outfit_id)
	var l: Variant = r.get("look", {})
	return l if l is Dictionary else {}


## The outfit's colour for a part key as an sRGB Color (wear applied), or null when the outfit leaves that key alone.
static func srgb_of(outfit_id: String, key: String) -> Variant:
	var e: Variant = look_of(outfit_id).get(key, null)
	if not (e is Dictionary):
		return null
	var c: Variant = (e as Dictionary).get("color", null)
	if not (c is Array) or (c as Array).size() < 3:
		return null   # wear alone works on the palette colour (apply() needs the base)
	var col: Color = Color(float(c[0]), float(c[1]), float(c[2]))
	return worn(col, float((e as Dictionary).get("wear", 0.0)))


## A part key's look [colour (linear), roughness, metallic, emission] with the outfit's entry for that key laid over
## it: the colour (sRGB in the table, made linear here), the roughness, then the wear (pure).
static func apply(base: Array, entry: Variant) -> Array:
	var out: Array = base.duplicate()
	if not (entry is Dictionary):
		return out
	var e: Dictionary = entry
	var c: Variant = e.get("color", null)
	if c is Array and (c as Array).size() >= 3:
		out[0] = Color(float(c[0]), float(c[1]), float(c[2])).srgb_to_linear()
	if e.has("roughness"):
		out[1] = clampf(float(e["roughness"]), 0.0, 1.0)
	var w: float = clampf(float(e.get("wear", 0.0)), 0.0, 1.0)
	if w > 0.0:
		out[0] = worn(out[0] as Color, w)
		out[1] = clampf(float(out[1]) + w * float(wear_cfg().get("rough", 0.1)), 0.0, 1.0)
	return out


## A colour after `w` (0..1) of wear: darker and greyer (outfits.json "wear": darken, grey). Works the same on sRGB
## and linear colours (a multiply and a mix toward its own grey).
static func worn(c: Color, w: float) -> Color:
	if w <= 0.0:
		return c
	var cfg: Dictionary = wear_cfg()
	var lum: float = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var g: Color = c.lerp(Color(lum, lum, lum), clampf(w * float(cfg.get("grey", 0.35)), 0.0, 1.0))
	var k: float = 1.0 - clampf(w * float(cfg.get("darken", 0.28)), 0.0, 0.9)
	return Color(g.r * k, g.g * k, g.b * k, c.a)


static func wear_cfg() -> Dictionary:
	var d: Variant = _table().get("wear", {})
	return d if d is Dictionary else {}


## The part key whose colour a first-person arms slot ("sleeve", "glove") takes: the row's "arms", else outfits.json
## "arms_keys" (sleeve <- cloth, glove <- glove).
static func arms_key(outfit_id: String, slot: String) -> String:
	var r: Dictionary = row(outfit_id)
	var a: Variant = r.get("arms", {})
	if a is Dictionary and (a as Dictionary).has(slot):
		return str((a as Dictionary)[slot])
	var d: Variant = _table().get("arms_keys", {})
	return str((d as Dictionary).get(slot, "")) if d is Dictionary else ""


## The sRGB colour a first-person arms slot wears in this outfit, or null (the arms keep their own).
static func arms_color(outfit_id: String, slot: String) -> Variant:
	var key: String = arms_key(outfit_id, slot)
	if key == "":
		return null
	return srgb_of(outfit_id, key)


## The wear (0..1) an outfit puts on a first-person arms slot (a battle-worn outfit with no new colour).
static func arms_wear(outfit_id: String, slot: String) -> float:
	var key: String = arms_key(outfit_id, slot)
	var e: Variant = look_of(outfit_id).get(key, null) if key != "" else null
	return clampf(float((e as Dictionary).get("wear", 0.0)), 0.0, 1.0) if e is Dictionary else 0.0


## A short signature of everything that changes the look (cache keys): "" for the default.
static func signature(outfit_id: String) -> String:
	var r: Dictionary = row(outfit_id)
	if r.is_empty():
		return ""
	return outfit_id


## Dresses a built survivor rig in an outfit (section 6's SquadLineup.dresser hook, any other stand-in): the rig's
## mesh swaps to the outfit's colourway. An outfit that isn't this survivor's leaves the default.
static func dress_rig(rig: PersonRig, survivor: String, outfit_id: String) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	rig.set_outfit(outfit_id if Cosmetics.outfit_fits(survivor, outfit_id) else DEFAULT)


static var _cfg: Dictionary = {}


static func _table() -> Dictionary:
	if _cfg.is_empty():
		var p: String = Cosmetics.DIR + "outfits.json"
		_cfg = GLData.load_json(p) if FileAccess.file_exists(p) else {"_": true}
	return _cfg


## Drops the cached table (tests that edit it).
static func reload() -> void:
	_cfg = {}
