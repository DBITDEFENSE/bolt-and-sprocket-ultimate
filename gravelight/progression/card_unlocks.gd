class_name CardUnlocks
extends RefCounted
## UPDATE 22 section 2 (T-301): whether a Player Card part (calling card, emblem, title, showcase entry) is unlocked,
## and its unlock rule in plain words ("Reach Prestige 3", "Finish Requiem for Kaltenbrunn"). The rule is the row's
## "unlock" in data/gravelight/cosmetics/cards.json (or the legacy rank / prestige / challenge rule Cosmetics folds
## in from progression.json).
##
## Section 3 owns ProfileSave.cosmetic_unlocked(kind, id); until it is on master this is a local evaluator over the
## profile dictionary (rank, prestige, veteran, challenges, eggs, exfils, best rounds, stats, dossiers, weapon kills,
## sealed orders, medals, camos). When ProfileSave has cosmetic_unlocked, the local profile asks it first (an id it
## granted is unlocked whatever the rule says), so the swap is one line. Anything in profile.unlocked is unlocked.

const RULE_KEYS: PackedStringArray = ["free", "rank", "prestige", "veteran", "challenge", "egg", "exfil", "best_round",
	"stat", "dossier", "weapon_kills", "sealed", "medal", "camo", "weekly_bonus",
	"mastery", "mapmedal", "deployment", "count", "store", "custom"]   # T-299's keys: ProfileSave.cosmetic_unlocked (CosmeticUnlocks) decides them
const STAT_WORDS: Dictionary = {"kills": "Get %d kills", "headshots": "Get %d headshots", "revives": "Revive %d teammates",
	"rounds": "Survive %d rounds", "doors": "Open %d doors", "boards": "Repair %d boards", "eggs": "Finish %d Easter eggs",
	"matches": "Play %d matches", "downs": "Go down %d times", "scrip": "Earn %d Scrip"}
const SURVIVOR_NAMES: Dictionary = {"dutch": "Dutch", "peg": "Peg", "deacon": "Deacon", "wren": "Wren"}


## True when the local profile (or `prof`) has `id` of `kind`.
static func unlocked(kind: String, id: String, prof: Variant = null) -> bool:
	if id == "":
		return true
	var local: bool = not (prof is Dictionary)
	var p: Dictionary = ProfileSave.profile if local else prof
	if (p.get("unlocked", []) as Array).has(id):
		return true
	if local and ProfileSave.has_method("cosmetic_unlocked") and bool(ProfileSave.call("cosmetic_unlocked", kind, id)):
		return true
	var row: Dictionary = Cosmetics.row(kind, id)
	if row.is_empty():
		return id == Cosmetics.default_of(kind)
	if bool(row.get("free", false)) or id == Cosmetics.default_of(kind):
		return true
	var rule: Variant = row.get("unlock", null)
	if not (rule is Dictionary) or (rule as Dictionary).is_empty():
		return kind == "showcase"   # a stat row has no rule: every player can show a stat
	return rule_met(rule as Dictionary, p)


## True when every key of `rule` holds for profile `p`.
static func rule_met(rule: Dictionary, p: Dictionary) -> bool:
	for k: Variant in rule.keys():
		if not _one(str(k), rule[k], p):
			return false
	return true


static func _one(key: String, v: Variant, p: Dictionary) -> bool:
	var prestige: int = int(p.get("prestige", 0))
	match key:
		"free":
			return true
		"rank":
			return int(v) <= 0 or int(p.get("rank", 1)) >= int(v) or prestige > 0
		"prestige":
			return prestige >= int(v)
		"veteran":
			return PlayerIdentity.veteran_level_of(p) >= int(v)
		"challenge":
			return (p.get("challenges_done", []) as Array).has(str(v)) or bool((p.get("challenge_career", {}) as Dictionary).get(str(v) + "_done", false))
		"egg":
			return _egg_done(p, str(v))
		"exfil":
			var mm: Dictionary = p.get("map_mastery", {}) if p.get("map_mastery", {}) is Dictionary else {}
			var e: Variant = mm.get(str(v), {})
			return e is Dictionary and bool((e as Dictionary).get("exfil", false))
		"best_round":
			var b: Dictionary = v if v is Dictionary else {}
			return int((p.get("best_round", {}) as Dictionary).get(str(b.get("map", "")), 0)) >= int(b.get("round", 1))
		"stat":
			var s: Dictionary = v if v is Dictionary else {}
			return int((p.get("stats", {}) as Dictionary).get(str(s.get("key", "")), 0)) >= int(s.get("min", 1))
		"dossier":
			var d: Dictionary = v if v is Dictionary else {}
			var xp: int = int((p.get("dossiers", {}) as Dictionary).get(str(d.get("survivor", "")), 0))
			return ProfileSave.dossier_level_for(xp, ProfileSave.dossier_thresholds()) >= int(d.get("level", 1))
		"weapon_kills":
			var wk: Dictionary = v if v is Dictionary else {}
			return int((p.get("weapon_kills", {}) as Dictionary).get(str(wk.get("weapon", "")), 0)) >= int(wk.get("kills", 1))
		"sealed":
			var cb: Dictionary = p.get("challenge_board", {}) if p.get("challenge_board", {}) is Dictionary else {}
			return (cb.get("sealed_done", []) as Array).has(str(v))
		"medal":
			var m: Dictionary = v if v is Dictionary else {"id": str(v), "count": 1}
			return int((p.get("medals", {}) as Dictionary).get(str(m.get("id", "")), 0)) >= int(m.get("count", 1))
		"camo":
			return _has_camo(p, str(v))
		"weekly_bonus":
			return false   # granted into profile.unlocked by the challenge board (section 4) when a week is done
		"count":
			return true   # a modifier of "medal"
		"store":   # UPDATE 30 (T-399): owned in the Store
			return StoreWallet.owns(p, str(v))
		"custom":   # UPDATE 32 (T-405): has made a calling card / emblem of this kind from one of their moments
			return CustomCards.has_kind(p, str(v))
		"mastery", "mapmedal", "deployment":
			if ProfileSave.has_method("cosmetic_unlocked") and p == ProfileSave.profile:
				return false   # the local profile already asked CosmeticUnlocks in unlocked()
			return CosmeticUnlocks.rule_met({key: v}, p, ProfileSave.unlock_context())
	return false


static func _egg_done(p: Dictionary, quest: String) -> bool:
	if bool((p.get("eggs_done", {}) as Dictionary).get(quest, false)) or bool((p.get("egg_rewards", {}) as Dictionary).get(quest, false)):
		return true
	return quest == "map04_kuendigung" and (bool(p.get("fernflug_beaten", false)) or (p.get("endings_seen", []) as Array).has("kuendigung"))


## Any base weapon at `camo` (a kill-camo tier id) or better; "nachtglas" = gold on every base weapon.
static func _has_camo(p: Dictionary, camo: String) -> bool:
	var camos: Dictionary = (GLData.load_json("res://data/gravelight/progression.json").get("camos", {}) as Dictionary)
	var tiers: Array = camos.get("thresholds", [])
	var wk: Dictionary = p.get("weapon_kills", {}) if p.get("weapon_kills", {}) is Dictionary else {}
	if camo == str((camos.get("meta", {}) as Dictionary).get("id", "nachtglas")):
		if wk.is_empty():
			return false
		var gold: int = int((tiers.back() as Dictionary).get("kills", 2000)) if not tiers.is_empty() else 2000
		for w: Variant in wk.keys():
			if int(wk[w]) < gold:
				return false
		return true
	var need: int = -1
	for t: Variant in tiers:
		if str((t as Dictionary).get("id", "")) == camo:
			need = int((t as Dictionary).get("kills", 0))
	if need < 0:
		return false
	for w2: Variant in wk.keys():
		if int(wk[w2]) >= need:
			return true
	return false


# ================================================================== plain words

## The unlock rule of a row in plain words; "" for a free item.
## UPDATE 30 (T-399): what a locked item sold in the Store says in Customize.
const STORE_RULE_TEXT: String = "In the Store"


static func rule_text(kind: String, id: String) -> String:
	var row: Dictionary = Cosmetics.row(kind, id)
	if bool(row.get("free", false)) or id == Cosmetics.default_of(kind):
		return ""
	var rule: Variant = row.get("unlock", null)
	if not (rule is Dictionary):
		return ""
	var parts: PackedStringArray = []
	for k: Variant in (rule as Dictionary).keys():
		var s: String = describe(str(k), (rule as Dictionary)[k])
		if s != "":
			parts.append(s)
	return " and ".join(parts)


static func describe(key: String, v: Variant) -> String:
	match key:
		"rank":
			return "Reach Rank %d" % int(v) if int(v) > 0 else ""
		"prestige":
			return "Reach Prestige %d" % int(v) if int(v) > 0 else ""
		"veteran":
			return "Reach Veteran Level %d" % int(v)
		"challenge":
			return "Complete the challenge \"%s\"" % _challenge_name(str(v))
		"egg":
			return "Finish %s" % _egg_name(str(v))
		"exfil":
			return "Escape from %s" % LobbyService.map_name(str(v))
		"best_round":
			var b: Dictionary = v if v is Dictionary else {}
			return "Reach round %d on %s" % [int(b.get("round", 1)), LobbyService.map_name(str(b.get("map", "")))]
		"stat":
			var s: Dictionary = v if v is Dictionary else {}
			var key2: String = str(s.get("key", ""))
			return str(STAT_WORDS.get(key2, "Reach %d " + key2)) % int(s.get("min", 1))
		"dossier":
			var d: Dictionary = v if v is Dictionary else {}
			return "Reach character level %d with %s" % [int(d.get("level", 1)), str(SURVIVOR_NAMES.get(str(d.get("survivor", "")), str(d.get("survivor", ""))))]
		"weapon_kills":
			var wk: Dictionary = v if v is Dictionary else {}
			return "Get %d kills with the %s" % [int(wk.get("kills", 1)), _weapon_name(str(wk.get("weapon", "")))]
		"sealed":
			return "Complete a Sealed Order (hidden until you earn it)"
		"store":   # UPDATE 30 (T-399)
			return STORE_RULE_TEXT
		"custom":   # UPDATE 32 (T-405)
			return "Make %s from one of your best moments in the Store" % ("a calling card" if str(v) == "calling_card" else "an emblem")
		"weekly_bonus":
			return "Complete every Standing Order of a week"
		"medal":
			var m: Dictionary = v if v is Dictionary else {"id": str(v), "count": 1}
			var mrow: Dictionary = Cosmetics.row("showcase", str(m.get("id", "")))
			return "Earn the medal %s%s" % [str(mrow.get("name", str(m.get("id", "")).trim_prefix("medal_").capitalize())),
				(" %d times" % int(m.get("count", 1))) if int(m.get("count", 1)) > 1 else ""]
		"camo":
			return "Earn the %s camo on a weapon" % str(v).capitalize() if str(v) != "nachtglas" else "Earn Gold on every weapon (Nachtglas)"
		"mastery":
			return "Reach the top character level with %s" % str(SURVIVOR_NAMES.get(str(v), str(v).capitalize()))
		"mapmedal":
			var ids: Array = v if v is Array else [v]
			var names: PackedStringArray = []
			for mid: Variant in ids:
				names.append(str(Cosmetics.row("showcase", str(mid)).get("name", str(mid).trim_prefix("mapmedal_").capitalize())))
			return "Earn the map medal%s %s" % ["s" if names.size() > 1 else "", ", ".join(names)]
		"deployment":
			return "Claim it on the Deployment track"
	return ""


static func _challenge_name(cid: String) -> String:
	for c: Variant in ((GLData.load_json("res://data/gravelight/progression.json").get("challenges", {}) as Dictionary).get("pool", [])):
		if str((c as Dictionary).get("id", "")) == cid:
			return str((c as Dictionary).get("name", cid))
	if FileAccess.file_exists("res://data/gravelight/challenges.json"):   # section 4's board: squad / career rows
		var board: Dictionary = GLData.load_json("res://data/gravelight/challenges.json")
		for list_key: String in ["squad", "career", "daily", "weekly"]:
			for c2: Variant in board.get(list_key, []):
				if c2 is Dictionary and str((c2 as Dictionary).get("id", "")) == cid:
					return str((c2 as Dictionary).get("name", cid))
	return cid.capitalize()


## Section 4: a Sealed Order's reward row (`sealed: true`) shows "???" for its name while it is locked.
static func hidden(kind: String, id: String, prof: Variant = null) -> bool:
	return bool(Cosmetics.row(kind, id).get("sealed", false)) and not unlocked(kind, id, prof)


static func _egg_name(quest: String) -> String:
	var eggs: Dictionary = GLData.load_json("res://data/gravelight/cosmetics/cards.json").get("eggs", {})
	return str(eggs.get(quest, "the Easter egg " + quest.capitalize()))


static func _weapon_name(w: String) -> String:
	var row: Variant = (GLData.table("weapons").get("weapons", {}) as Dictionary).get(w, {})
	return str((row as Dictionary).get("name", w.capitalize())) if row is Dictionary else w.capitalize()
