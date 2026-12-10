class_name PlayerIdentity
extends RefCounted
## UPDATE 22 (T-297; docs/gravelight/MULTIPLAYER_PROGRESSION.md section 5): one player's identity as the squad sees
## it: player card, rank, outfits, weapon cosmetics, gestures, chalk mark, quick-chat set. Ids only; the only free
## text is the squad tag (and the display name, which stays in the roster's "name"). UPDATE 30 (T-398): plus the
## friend code (FriendsRules: 9 characters of its own alphabet or nothing), so a squadmate can send a friend request
## after the match. The profile's friends secret and player id never go in here.
##
## build_local() makes it from the local profile; the host runs sanitize() on every blob a peer sends (unknown ids
## -> the slot's default, numbers clamped, the tag charset-limited and word-filtered, anything over SIZE_CAP
## rejected) and keeps it in Net.roster[pid]["identity"]; Net.identity(pid) is how everyone reads it. Bots get
## bot_identity() from data/gravelight/cosmetics/bot_cards.json. Trust: cosmetics and rank come from each peer's own
## profile (docs/ONLINE.md); nothing here has a gameplay effect.

const VERSION: int = 1
const SIZE_CAP: int = 4096
const TAG_MAX: int = 4
const SHOWCASE_SLOTS: int = 3
const GESTURE_SLOTS: int = 4
const QUICK_CHAT_MAX: int = 8
const WEAPONS_MAX: int = 48
const TALLY_MAX: int = 999999
const VETERAN_MAX: int = 1000
## T-301: card.values, the number shown under each stat showcase slot (0 for a slot that isn't a stat).
const SHOWCASE_VALUE_MAX: int = 9999999
## Showcase entries are ids from cards.json "showcase" rows, or a map medal / camo / egg badge / medal id.
const SHOWCASE_PREFIXES: PackedStringArray = ["stat_", "mapmedal_", "camo_", "egg_", "medal_", "title_"]
const BOT_CARDS: String = "res://data/gravelight/cosmetics/bot_cards.json"
const NAME_FILTER: String = "res://data/gravelight/cosmetics/name_filter.json"

static var _words: PackedStringArray = []
static var _exact: PackedStringArray = []
static var _words_loaded: bool = false


# ================================================================== build

## Everyone's starting identity (also what a reader gets for a pid without one).
static func default_identity() -> Dictionary:
	var outfits: Dictionary = {}
	for s: String in Cosmetics.SURVIVORS:
		outfits[s] = "default"
	return {"v": VERSION, "tag": "", "friend_code": "", "rank": 1, "prestige": 0, "veteran": 0,
		"card": {"bg": Cosmetics.default_of("calling_card"), "emblem": Cosmetics.default_of("emblem"), "title": "",
			"showcase": ["", "", ""], "values": [0, 0, 0], "favorite": ""},
		"outfits": outfits, "weapons": {},
		"gestures": Cosmetics.default_list("gesture", GESTURE_SLOTS),
		"chalk": Cosmetics.default_of("chalk"),
		"quick_chat": Cosmetics.default_list("quick_chat", QUICK_CHAT_MAX)}


## This peer's identity, from the profile (`p` defaults to ProfileSave.profile; tests pass their own).
static func build_local(p: Variant = null) -> Dictionary:
	var local: bool = not (p is Dictionary)
	var prof: Dictionary = (p as Dictionary) if not local else ProfileSave.profile
	var d: Dictionary = default_identity()
	var card: Dictionary = prof.get("card", {}) if prof.get("card", {}) is Dictionary else {}
	var eq: Dictionary = prof.get("equipped", {}) if prof.get("equipped", {}) is Dictionary else {}
	d["tag"] = str(card.get("tag", ""))
	d["friend_code"] = FriendsRules.shared_code(prof)   # UPDATE 30 (T-398): how a squadmate can add this player afterwards
	d["rank"] = int(prof.get("rank", 1))
	d["prestige"] = int(prof.get("prestige", 0))
	d["veteran"] = veteran_level_of(prof)
	# UPDATE 32 (T-405): a calling card or emblem made from the player's own moment never leaves the PC as itself: it
	# goes out as its stock stand-in ("Field Photo"). Every outgoing path (co-op hello and updates, the host's own
	# roster row, the lobby row, the friends service) builds from here.
	d["card"] = {"bg": CustomCards.public_id("calling_card", str(eq.get("calling_card", ""))),
		"emblem": CustomCards.public_id("emblem", str(eq.get("emblem", ""))), "title": str(card.get("title", "")),
		"showcase": (card.get("showcase", ["", "", ""]) as Array).duplicate() if card.get("showcase", null) is Array else ["", "", ""],
		"favorite": str(card.get("favorite", ""))}
	(d["card"] as Dictionary)["values"] = showcase_values(prof, d["card"]["showcase"])
	if prof.get("outfits", null) is Dictionary:
		d["outfits"] = (prof["outfits"] as Dictionary).duplicate()
	var weapons: Dictionary = {}
	var wc: Dictionary = prof.get("weapon_cosmetics", {}) if prof.get("weapon_cosmetics", {}) is Dictionary else {}
	var wk: Dictionary = prof.get("weapon_kills", {}) if prof.get("weapon_kills", {}) is Dictionary else {}
	for w: Variant in wc.keys():
		var e: Dictionary = wc[w] if wc[w] is Dictionary else {}
		weapons[str(w)] = {"camo": str(e.get("camo", "")), "charm": str(e.get("charm", "")), "stamp": str(e.get("stamp", "")),
			"tally": int(wk.get(w, 0))}
	if local:
		_fill_auto_camos(weapons, wk)
	d["weapons"] = weapons
	if prof.get("gestures", null) is Array:
		d["gestures"] = (prof["gestures"] as Array).duplicate()
	if prof.has("chalk"):
		d["chalk"] = str(prof["chalk"])
	if prof.get("quick_chat", null) is Array:
		d["quick_chat"] = (prof["quick_chat"] as Array).duplicate()
	fit_weapons(d)
	return d


## T-302: keeps the blob under SIZE_CAP (with room to spare for the host's own fields) by dropping the least telling
## weapon entries first: entries with nothing on them, then those with only a camo, fewest kills first. A charm or a
## kill stamp is kept longest (teammates see those). Without this a player with many weapons, charms and stamps could
## send a blob the host rejects whole.
static func fit_weapons(d: Dictionary, budget: int = SIZE_CAP - 256) -> void:
	var weps: Dictionary = d.get("weapons", {}) if d.get("weapons", {}) is Dictionary else {}
	for w: Variant in weps.keys():
		var e: Dictionary = weps[w] if weps[w] is Dictionary else {}
		if str(e.get("camo", "")) == "" and str(e.get("charm", "")) == "" and str(e.get("stamp", "")) == "":
			weps.erase(w)
	if JSON.stringify(d).length() <= budget:
		return
	var order: Array = weps.keys()
	order.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ea: Dictionary = weps[a]
		var eb: Dictionary = weps[b]
		var ra: int = (2 if str(ea.get("charm", "")) != "" or str(ea.get("stamp", "")) != "" else 0)
		var rb: int = (2 if str(eb.get("charm", "")) != "" or str(eb.get("stamp", "")) != "" else 0)
		if ra != rb:
			return ra < rb
		return int(ea.get("tally", 0)) < int(eb.get("tally", 0)))
	for w2: Variant in order:
		if JSON.stringify(d).length() <= budget:
			return
		weps.erase(w2)


## T-301: the numbers for the stat showcase slots, from a profile ("stat_kills" -> stats.kills; best_round is the
## best over every map, prestige the prestige). A slot that isn't a stat gets 0.
static func showcase_values(prof: Dictionary, showcase: Variant) -> Array:
	var out: Array = [0, 0, 0]
	if not (showcase is Array):
		return out
	var stats: Dictionary = prof.get("stats", {}) if prof.get("stats", {}) is Dictionary else {}
	for i: int in mini((showcase as Array).size(), SHOWCASE_SLOTS):
		var id: String = str((showcase as Array)[i])
		if not id.begins_with("stat_"):
			continue
		var key: String = str(Cosmetics.row("showcase", id).get("stat", id.trim_prefix("stat_")))
		var v: int = 0
		match key:
			"best_round":
				for m: Variant in (prof.get("best_round", {}) as Dictionary).values():
					v = maxi(v, int(m))
			"prestige":
				v = int(prof.get("prestige", 0))
			_:
				v = int(stats.get(key, 0))
		out[i] = clampi(v, 0, SHOWCASE_VALUE_MAX)
	return out


## T-301: the few card fields a lobby row carries (the lobby browser shows the host's card before you join): tag,
## rank, prestige, veteran and the card block without the showcase. Readers run it through sanitize() like any blob.
static func lobby_card(identity: Dictionary) -> Dictionary:
	var c: Dictionary = identity.get("card", {}) if identity.get("card", {}) is Dictionary else {}
	return {"tag": str(identity.get("tag", "")), "rank": int(identity.get("rank", 1)), "prestige": int(identity.get("prestige", 0)),
		"veteran": int(identity.get("veteran", 0)), "card": {"bg": str(c.get("bg", "")), "emblem": str(c.get("emblem", "")),
		"title": str(c.get("title", "")), "favorite": str(c.get("favorite", ""))}}


## A weapon with no chosen camo shows the best one earned (ProfileSave.camo_for), so teammates see it too.
static func _fill_auto_camos(weapons: Dictionary, wk: Dictionary) -> void:
	for w: Variant in wk.keys():
		var id: String = str(w)
		if weapons.size() >= WEAPONS_MAX:
			return
		var e: Dictionary = weapons.get(id, {"camo": "", "charm": "", "stamp": "", "tally": int(wk[w])})
		if str(e.get("camo", "")) == "":
			e["camo"] = String(ProfileSave.camo_for(StringName(id)))
		weapons[id] = e


## Veteran level from a profile dictionary (UPDATE 22 section 3 fills in the curve; 0 until then).
static func veteran_level_of(prof: Dictionary) -> int:
	var per: int = int((GLData.load_json("res://data/gravelight/progression.json").get("veteran", {}) as Dictionary).get("xp_per_level", 0))
	if per <= 0:
		return 0
	return clampi(int(prof.get("veteran_xp", 0)) / per, 0, VETERAN_MAX)


## A bot's card and kit (never empty slots): the bot_cards.json row for its survivor, else the default.
static func bot_identity(pid: int, survivor: String) -> Dictionary:
	var d: Dictionary = default_identity()
	var t: Dictionary = GLData.load_json(BOT_CARDS) if FileAccess.file_exists(BOT_CARDS) else {}
	var rows: Array = t.get("bots", [])
	var pick: Dictionary = {}
	for r: Variant in rows:
		if r is Dictionary and str((r as Dictionary).get("survivor", "")) == survivor:
			pick = r
			break
	if pick.is_empty() and not rows.is_empty():
		pick = rows[posmod(pid, rows.size())]
	if not pick.is_empty():
		var card: Dictionary = d["card"]
		for k: String in ["bg", "emblem", "title"]:
			if pick.has(k):
				card[k] = str(pick[k])
		card["favorite"] = survivor
		for k2: String in ["showcase", "values"]:   # T-301: a bot's card shows a few numbers too
			if pick.get(k2, null) is Array:
				card[k2] = (pick[k2] as Array).duplicate()
		d["tag"] = str(pick.get("tag", ""))
		d["rank"] = int(pick.get("rank", 1))
		d["prestige"] = int(pick.get("prestige", 0))
	d["bot"] = true
	return sanitize(d)


# ================================================================== sanitize (the host runs this on every blob)

## A clean identity from anything a peer sent. Never fails: unknown or bad fields become their defaults. A blob over
## SIZE_CAP (as JSON) comes back as {} so the caller keeps what it had. UPDATE 32 (T-405): a custom id
## ("custom_card_3") arriving from anyone is not a known id and falls back to the default like any other unknown id.
static func sanitize(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return default_identity()
	var src: Dictionary = raw
	if JSON.stringify(src).length() > SIZE_CAP:
		return {}
	var d: Dictionary = default_identity()
	d["tag"] = clean_tag(src["tag"] if src.get("tag", null) is String else "")   # T-298: a non-string tag is no tag
	d["friend_code"] = FriendsRules.clean_code(src.get("friend_code", ""))   # T-398: exactly a friend code, else none
	d["rank"] = clampi(_int(src.get("rank", 1), 1), 1, _max_rank())
	d["prestige"] = clampi(_int(src.get("prestige", 0), 0), 0, _max_prestige())
	d["veteran"] = clampi(_int(src.get("veteran", 0), 0), 0, VETERAN_MAX)
	var card_in: Dictionary = src.get("card", {}) if src.get("card", {}) is Dictionary else {}
	var card: Dictionary = d["card"]
	card["bg"] = _pick("calling_card", card_in.get("bg", ""))
	card["emblem"] = _pick("emblem", card_in.get("emblem", ""))
	card["title"] = _pick("title", card_in.get("title", ""))
	var sc: Array = ["", "", ""]
	var sc_in: Array = card_in.get("showcase", []) if card_in.get("showcase", []) is Array else []
	for i: int in mini(sc_in.size(), SHOWCASE_SLOTS):
		sc[i] = str(sc_in[i]) if is_showcase_id(str(sc_in[i])) else ""
	card["showcase"] = sc
	var vals: Array = [0, 0, 0]
	var v_in: Array = card_in.get("values", []) if card_in.get("values", []) is Array else []
	for j: int in mini(v_in.size(), SHOWCASE_SLOTS):
		vals[j] = clampi(_int(v_in[j], 0), 0, SHOWCASE_VALUE_MAX) if str(sc[j]).begins_with("stat_") else 0
	card["values"] = vals
	var fav: String = str(card_in.get("favorite", ""))
	card["favorite"] = fav if Cosmetics.SURVIVORS.has(fav) else ""
	var out_in: Dictionary = src.get("outfits", {}) if src.get("outfits", {}) is Dictionary else {}
	var outfits: Dictionary = d["outfits"]
	for s: String in Cosmetics.SURVIVORS:
		var o: String = str(out_in.get(s, "default"))
		outfits[s] = o if Cosmetics.outfit_fits(s, o) else "default"
	var w_in: Dictionary = src.get("weapons", {}) if src.get("weapons", {}) is Dictionary else {}
	var weps: Dictionary = {}
	var known_w: Dictionary = _weapon_table()
	for w: Variant in w_in.keys():
		if weps.size() >= WEAPONS_MAX:
			break
		var wid: String = str(w)
		if not known_w.has(wid) or not (w_in[w] is Dictionary):
			continue
		var e: Dictionary = w_in[w]
		weps[wid] = {"camo": _pick_or_blank("camo", e.get("camo", "")), "charm": _pick_or_blank("charm", e.get("charm", "")),
			"stamp": _pick_or_blank("stamp", e.get("stamp", "")), "tally": clampi(_int(e.get("tally", 0), 0), 0, TALLY_MAX)}
	d["weapons"] = weps
	d["gestures"] = _pick_list("gesture", src.get("gestures", null), GESTURE_SLOTS, d["gestures"])
	d["chalk"] = _pick("chalk", src.get("chalk", ""))
	d["quick_chat"] = _pick_list("quick_chat", src.get("quick_chat", null), QUICK_CHAT_MAX, d["quick_chat"])
	if bool(src.get("bot", false)):
		d["bot"] = true
	return d


## What the host runs on a blob a peer sent (T-298): sanitize(), and a human can never claim to be a bot (the "bot"
## flag is only ever set by the host, in bot_identity()). {} (over the cap) stays {}.
static func sanitize_peer(raw: Variant) -> Dictionary:
	var d: Dictionary = sanitize(raw)
	d.erase("bot")
	return d


static func _int(v: Variant, fallback: int) -> int:
	return int(v) if (v is int or v is float) else fallback


## A known id of `kind`, else the kind's default.
static func _pick(kind: String, v: Variant) -> String:
	var s: String = str(v) if v is String or v is StringName else ""
	return s if s != "" and Cosmetics.known(kind, s) else Cosmetics.default_of(kind)


static func _pick_or_blank(kind: String, v: Variant) -> String:
	var s: String = str(v) if v is String or v is StringName else ""
	return s if s != "" and Cosmetics.known(kind, s) else ""


## A list of known ids, as long as the default list (at most n); a bad entry becomes the default's entry in that slot.
static func _pick_list(kind: String, v: Variant, n: int, fallback: Array) -> Array:
	if not (v is Array):
		return fallback.duplicate()
	var src: Array = v
	var out: Array = []
	for i: int in mini(src.size(), n):
		var s: String = str(src[i])
		if Cosmetics.known(kind, s):
			out.append(s)
		elif i < fallback.size():
			out.append(fallback[i])
	while out.size() < mini(n, fallback.size()):
		out.append(fallback[out.size()])   # a short list is filled from the defaults (the wheel is never half empty)
	return out


static func is_showcase_id(s: String) -> bool:
	if s == "":
		return true
	if not Cosmetics.is_id(s):
		return false
	if Cosmetics.known("showcase", s):
		return true
	for p: String in SHOWCASE_PREFIXES:
		if s.begins_with(p):
			return true
	return false


static func _weapon_table() -> Dictionary:
	return GLData.table("weapons").get("weapons", {}) as Dictionary


static func _max_rank() -> int:
	return int((GLData.load_json("res://data/gravelight/progression.json").get("rank_curve", {}) as Dictionary).get("max_rank", 60))


static func _max_prestige() -> int:
	return int(GLData.load_json("res://data/gravelight/progression.json").get("max_prestige", 10))


# ================================================================== text (squad tag, display names)

## The squad tag: upper-cased, A-Z 0-9 only, at most 4; "" when it hits the word filter.
static func clean_tag(s: String) -> String:
	var out: String = ""
	for ch: String in s.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
		if out.length() >= TAG_MAX:
			break
	return "" if is_filtered(out) else out


## A display name as the host keeps it: Net.clean_name (trimmed, 24 chars), printable characters only, and "Player"
## when it hits the word filter.
static func clean_name(s: String) -> String:
	var kept: String = ""
	for ch: String in s:
		var c: int = ch.unicode_at(0)
		if c >= 32 and c != 127:
			kept += ch
	var n: String = Net.clean_name(kept)
	return "Player" if is_filtered(n) else n


## True when `s` holds a filtered word: name_filter.json "words" anywhere (case- and leetspeak-insensitive: 0->o 1->i
## 3->e 4->a 5->s 7->t, spaces and punctuation dropped), "exact" only as a whole word (or the whole tag).
static func is_filtered(s: String) -> bool:
	if s == "":
		return false
	filter_words()
	var flat: String = _flatten(s)
	for w: String in _words:
		if w != "" and flat.contains(w):
			return true
	var tokens: PackedStringArray = [flat]
	var cur: String = ""
	for ch: String in s.to_lower() + " ":
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			cur += ch
		elif cur != "":
			tokens.append(cur)
			cur = ""
	for t: String in tokens:
		if _exact.has(t) or _exact.has(_flatten(t)):
			return true
	return false


static func _flatten(s: String) -> String:
	var subs: Dictionary = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}
	var out: String = ""
	for ch: String in s.to_lower():
		if subs.has(ch):
			out += str(subs[ch])
		elif ch >= "a" and ch <= "z":
			out += ch
	return out


static func filter_words() -> PackedStringArray:
	if not _words_loaded:
		_words_loaded = true
		_words = []
		_exact = []
		if FileAccess.file_exists(NAME_FILTER):
			var t: Dictionary = GLData.load_json(NAME_FILTER)
			for w: Variant in t.get("words", []):
				_words.append(_flatten(str(w)))
			for e: Variant in t.get("exact", []):
				_exact.append(str(e).to_lower())
	return _words
