class_name CosmeticUnlocks
extends RefCounted
## UPDATE 22 section 3 (T-299; docs/gravelight/MULTIPLAYER_PROGRESSION.md section 4b): the ONE unlock evaluator for
## every cosmetic row (cards, emblems, titles, showcase entries, outfits, charms, stamps, chalk, gestures, quick chat).
## ProfileSave.cosmetic_unlocked(kind, id) is the entry point the screens call; this class is its pure part, over a
## profile dictionary and a context of data (ProfileSave.unlock_context()), so the tests can pin every rule.
##
## A row is unlocked when any of these holds:
##   - it is the slot's free default (Cosmetics.default_of), or "" (an empty slot);
##   - its id is in profile.unlocked (granted: rank rewards, challenge cards, claimed Deployment tiers ...);
##   - it has "free": true, or no "unlock" dict at all;
##   - EVERY key of its "unlock" dict holds (an unknown key never holds: a typo locks, it never unlocks):
##       rank N         the rank the Loadout sees (Muster.effective_rank: rank 60 once you hold a Prestige)
##       prestige N     prestige >= N
##       veteran N      Veteran Level >= N
##       challenge ID   a finished challenge (challenges_done, or the challenge board's done lists / career rows)
##       sealed ID      a finished Sealed Order (challenge_board.sealed_done)
##       medal ID       profile.medals[ID] >= 1 (or >= unlock.count)
##       mastery S      survivor S's dossier at its top level
##       dossier N      the row's survivor's dossier level >= N; or {"survivor": S, "level": N}
##       mapmedal ID    that map medal earned; a list = every one of them
##       deployment ID  only by claiming the tier (the claim puts the id in profile.unlocked)
##       weekly_bonus   only by the week's bonus (section 4 grants the id into profile.unlocked)
##       free true      always
##       store ID       owned in the Store (UPDATE 30, T-399): store item ID is in profile.store.owned (StoreWallet)
## A row with "sealed": true keeps its name hidden ("???", display_name) until it is unlocked.

const RULE_KEYS: PackedStringArray = ["rank", "prestige", "veteran", "challenge", "sealed", "medal", "mastery", "dossier",
	"mapmedal", "deployment", "weekly_bonus", "free", "count", "store", "custom"]
const HIDDEN_NAME: String = "???"


## Every key of `unlock` holds for `prof` (`row` supplies the survivor for a bare "dossier" rule). `ctx`: curve,
## max_prestige, veteran (cfg), dossier_thresholds, map_mastery (cfg).
static func rule_met(unlock: Dictionary, prof: Dictionary, ctx: Dictionary, row: Dictionary = {}) -> bool:
	for k: Variant in unlock.keys():
		var key: String = str(k)
		var v: Variant = unlock[k]
		match key:
			"free":
				if not bool(v):
					return false
			"count":
				pass   # read with "medal"
			"rank":
				if effective_rank(prof, ctx) < int(v):
					return false
			"prestige":
				if int(prof.get("prestige", 0)) < int(v):
					return false
			"veteran":
				if ProgressMath.veteran_level_for(int(prof.get("veteran_xp", 0)), ctx.get("veteran", {})) < int(v):
					return false
			"challenge":
				if not challenge_done(str(v), prof):
					return false
			"sealed":
				if not challenge_done(str(v), prof):   # sealed_done, or its progress in challenge_board.sealed
					return false
			"medal":
				var need: int = maxi(1, int(unlock.get("count", 1)))
				if int(_dict(prof.get("medals", {})).get(str(v), 0)) < need:
					return false
			"mastery":
				if not survivor_mastered(str(v), prof, ctx):
					return false
			"dossier":
				var surv: String = str(row.get("survivor", ""))
				var lvl: int = 0
				if v is Dictionary:
					surv = str((v as Dictionary).get("survivor", surv))
					lvl = int((v as Dictionary).get("level", 0))
				else:
					lvl = int(v)
				if surv == "" or dossier_level(surv, prof, ctx) < lvl:
					return false
			"mapmedal":
				var ids: Array = v if v is Array else [v]
				if ids.is_empty():
					return false
				for mid: Variant in ids:
					if not map_medal_earned(str(mid), prof, ctx.get("map_mastery", {})):
						return false
			"store":   # UPDATE 30 (T-399): bought in the Store with Coupons (docs/STORE.md)
				if not StoreWallet.owns(prof, str(v)):
					return false
			"custom":   # UPDATE 32 (T-405): the stand-ins: has made one of this kind from a moment
				if not CustomCards.has_kind(prof, str(v)):
					return false
			"deployment", "weekly_bonus":
				return false   # granted into profile.unlocked (a claimed tier, the week's bonus), checked before the rules
			_:
				return false
	return true


## The row decides (the id-in-unlocked and default checks are the caller's).
static func row_met(row: Dictionary, prof: Dictionary, ctx: Dictionary) -> bool:
	if bool(row.get("free", false)):
		return true
	var u: Variant = row.get("unlock", null)
	if not (u is Dictionary):
		return true   # no rule: a free item (showcase stats, defaults)
	if (u as Dictionary).is_empty():
		return true
	return rule_met(u as Dictionary, prof, ctx, row)


static func effective_rank(prof: Dictionary, ctx: Dictionary) -> int:
	var c: Dictionary = ctx.get("curve", {"base": 800, "linear": 120, "quad": 6, "max_rank": 60})
	if int(prof.get("prestige", 0)) > 0:
		return int(c.get("max_rank", 60))
	return ProfileSave.rank_for_xp(int(prof.get("xp", 0)), c)


static func challenge_done(cid: String, prof: Dictionary) -> bool:
	if _arr(prof.get("challenges_done", [])).has(cid):
		return true
	var b: Dictionary = _dict(prof.get("challenge_board", {}))
	if _arr(b.get("sealed_done", [])).has(cid):
		return true
	for tab: String in ["daily", "weekly"]:
		if _arr(_dict(b.get(tab, {})).get("done", [])).has(cid):
			return true
	# section 4 (ChallengeBoard): squad / career / sealed stores hold {id: progress}; done = progress >= the row's target
	var target: int = int(ChallengeBoard.row(cid).get("target", 0))
	for tab2: String in ["career", "squad", "sealed"]:
		var e: Variant = _dict(b.get(tab2, {})).get(cid, null)
		if e is Dictionary and bool((e as Dictionary).get("done", false)):
			return true
		if e is bool and bool(e):
			return true
		if (e is int or e is float) and target > 0 and int(e) >= target:
			return true
	return false


## The name a list shows for a row: "???" for a sealed row ("sealed": true) until it is unlocked.
static func display_name(row: Dictionary, unlocked: bool) -> String:
	if bool(row.get("sealed", false)) and not unlocked:
		return HIDDEN_NAME
	return str(row.get("name", row.get("id", "")))


static func dossier_level(survivor: String, prof: Dictionary, ctx: Dictionary) -> int:
	var th: Array = ctx.get("dossier_thresholds", [0])
	return ProfileSave.dossier_level_for(int(_dict(prof.get("dossiers", {})).get(survivor, 0)), th)


static func survivor_mastered(survivor: String, prof: Dictionary, ctx: Dictionary) -> bool:
	var th: Array = ctx.get("dossier_thresholds", [0])
	return dossier_level(survivor, prof, ctx) >= th.size()


# ================================================================== map medals (Field Record)

## The map medal ids a map can give (data order): mapmedal_<map>_round / _exfil / _egg / _setpieces.
static func map_medal_ids(map_id: String, mm_cfg: Dictionary) -> Array:
	var m: Dictionary = _dict(_dict(mm_cfg.get("maps", {})).get(map_id, {}))
	if m.is_empty():
		return []
	var out: Array = ["mapmedal_%s_round" % map_id]
	if bool(m.get("exfil", true)):
		out.append("mapmedal_%s_exfil" % map_id)
	if str(m.get("main_egg", "")) != "":
		out.append("mapmedal_%s_egg" % map_id)
	if not _arr(m.get("set_pieces", [])).is_empty():
		out.append("mapmedal_%s_setpieces" % map_id)
	return out


## Splits "mapmedal_<map>_<what>" into [map, what] (["", ""] when it isn't one).
static func split_map_medal(id: String) -> Array:
	if not id.begins_with("mapmedal_"):
		return ["", ""]
	var rest: String = id.substr(9)
	var cut: int = rest.rfind("_")
	if cut <= 0:
		return ["", ""]
	return [rest.substr(0, cut), rest.substr(cut + 1)]


static func map_medal_earned(id: String, prof: Dictionary, mm_cfg: Dictionary) -> bool:
	var parts: Array = split_map_medal(id)
	var map_id: String = str(parts[0])
	var m: Dictionary = _dict(_dict(mm_cfg.get("maps", {})).get(map_id, {}))
	if m.is_empty() or not map_medal_ids(map_id, mm_cfg).has(id):
		return false
	var rec: Dictionary = _dict(_dict(prof.get("map_mastery", {})).get(map_id, {}))
	match str(parts[1]):
		"round":
			return int(_dict(prof.get("best_round", {})).get(map_id, 0)) >= int(m.get("round", 30))
		"exfil":
			return bool(rec.get("exfil", false))
		"egg":
			return bool(rec.get("egg", false))
		"setpieces":
			var seen: Array = _arr(rec.get("set_pieces", []))
			for sp: Variant in _arr(m.get("set_pieces", [])):
				if not seen.has(str((sp as Dictionary).get("id", ""))):
					return false
			return true
	return false


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _arr(v: Variant) -> Array:
	return v if v is Array else []
