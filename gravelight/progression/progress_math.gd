class_name ProgressMath
extends RefCounted
## UPDATE 22 section 3 (T-299, docs/gravelight/MULTIPLAYER_PROGRESSION.md): the pure numbers behind the progression
## path, every one a static function over plain data so the tests can pin them: the Squad Bonus, Veteran Levels and
## their badge, Weapon Levels, and the camo mastery chain (kill tier -> class mastery -> Nachtglas). ProfileSave calls
## these with its profile and progression.json; nothing here reads an autoload.


# ================================================================== squad bonus

## The humans who count for the Squad Bonus in a roster (Net.roster shape: pid -> {bot, away, ...}): bots and away
## players never count. Sorted.
static func squad_humans(roster: Dictionary) -> Array:
	var out: Array = []
	for pid: Variant in roster.keys():
		var r: Dictionary = roster[pid] if roster[pid] is Dictionary else {}
		if bool(r.get("bot", false)) or bool(r.get("away", false)):
			continue
		out.append(int(pid))
	out.sort()
	return out


## The Squad Bonus for the local player: {others, pct, same_squad}. `start` / `end`: the humans (pids) at the start
## and the end of the match; `local_pid` is never one of the "others". +per_other_human_pct per other human at the end
## (capped at cap_pct), +same_squad_pct when the end squad is the start squad and at least one other human is in it.
static func squad_bonus(start: Array, end: Array, local_pid: int, cfg: Dictionary) -> Dictionary:
	var others: int = 0
	for pid: Variant in end:
		if int(pid) != local_pid:
			others += 1
	var pct: int = mini(others * int(cfg.get("per_other_human_pct", 5)), int(cfg.get("cap_pct", 15)))
	var a: Array = start.map(func(x: Variant) -> int: return int(x))
	var b: Array = end.map(func(x: Variant) -> int: return int(x))
	a.sort()
	b.sort()
	var same: bool = others > 0 and a == b
	if same:
		pct += int(cfg.get("same_squad_pct", 10))
	return {"others": others, "pct": pct, "same_squad": same}


## `xp` with `pct` percent on top (rounded down).
static func with_bonus(xp: int, pct: int) -> int:
	return xp + (xp * maxi(0, pct)) / 100


# ================================================================== veteran levels

static func veteran_level_for(veteran_xp: int, cfg: Dictionary) -> int:
	var per: int = int(cfg.get("xp_per_level", 0))
	if per <= 0:
		return 0
	return clampi(veteran_xp / per, 0, int(cfg.get("max_level", 1000)))


## 0..1 toward the next Veteran Level.
static func veteran_progress(veteran_xp: int, cfg: Dictionary) -> float:
	var per: int = int(cfg.get("xp_per_level", 0))
	if per <= 0 or veteran_level_for(veteran_xp, cfg) >= int(cfg.get("max_level", 1000)):
		return 1.0
	return float(veteran_xp % per) / float(per)


## The badge row for a Veteran Level ({} below the first badge, e.g. level 0).
static func veteran_badge_for(level: int, cfg: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for b: Variant in cfg.get("badges", []):
		if b is Dictionary and level >= int((b as Dictionary).get("level", 0)):
			best = b
	return best


## The milestone levels passed going from `before` to `after` (exclusive, inclusive): every `every` levels.
static func veteran_milestones(before: int, after: int, every: int) -> Array:
	var out: Array = []
	if every <= 0:
		return out
	for lvl: int in range(before + 1, after + 1):
		if lvl % every == 0:
			out.append(lvl)
	return out


# ================================================================== weapon levels

static func weapon_xp_to_next(level: int, cfg: Dictionary) -> int:
	return int(cfg.get("base", 500)) + int(cfg.get("linear", 150)) * (level - 1)


static func weapon_level_for(xp: int, cfg: Dictionary) -> int:
	var lvl: int = 1
	var t: int = 0
	var max_l: int = int(cfg.get("max_level", 30))
	while lvl < max_l:
		var need: int = weapon_xp_to_next(lvl, cfg)
		if t + need > xp:
			break
		t += need
		lvl += 1
	return lvl


static func weapon_kill_xp(headshot: bool, cfg: Dictionary) -> int:
	return int(cfg.get("xp_headshot", 15)) if headshot else int(cfg.get("xp_kill", 10))


# ================================================================== the camo mastery chain

## The base weapons of a weapons.json class that the mastery chain counts (the Loadout's optional sidearms never hold
## it back, as with Nachtglas).
static func class_weapons(cls: String, weapons: Dictionary) -> Array:
	var out: Array = []
	for w: Variant in weapons.keys():
		var d: Dictionary = weapons[w] if weapons[w] is Dictionary else {}
		if str(d.get("class", "")) == cls and not bool(d.get("muster_sidearm", false)):
			out.append(str(w))
	out.sort()
	return out


static func gold_kills(thresholds: Array) -> int:
	return int((thresholds[thresholds.size() - 1] as Dictionary)["kills"]) if not thresholds.is_empty() else 0


## True when every counted weapon of `cls` is Gold (`kills`: base weapon -> kills).
static func class_mastered(cls: String, kills: Dictionary, weapons: Dictionary, thresholds: Array) -> bool:
	var list: Array = class_weapons(cls, weapons)
	if list.is_empty():
		return false
	var gold: int = gold_kills(thresholds)
	for w: String in list:
		if int(kills.get(w, 0)) < gold:
			return false
	return true


## Every class mastered (the same thing as ProfileSave.nachtglas_unlocked: every counted weapon Gold).
static func all_classes_mastered(kills: Dictionary, weapons: Dictionary, thresholds: Array) -> bool:
	var classes: Dictionary = {}
	for w: Variant in weapons.keys():
		var d: Dictionary = weapons[w] if weapons[w] is Dictionary else {}
		if not bool(d.get("muster_sidearm", false)):
			classes[str(d.get("class", ""))] = true
	for c: Variant in classes.keys():
		if not class_mastered(str(c), kills, weapons, thresholds):
			return false
	return not classes.is_empty()


## The class mastery camo id of a class ("" when camos.json has none): `camo_rows` = Cosmetics.rows("camo").
static func class_camo_id(cls: String, camo_rows: Array) -> String:
	for r: Variant in camo_rows:
		if r is Dictionary and str((r as Dictionary).get("kind", "")) == "class_mastery" and str((r as Dictionary).get("class", "")) == cls:
			return str((r as Dictionary)["id"])
	return ""


## The best camo a weapon has earned along the chain: nachtglas (every class) > its class mastery camo > its kill
## tier ("" .. gold). Pure.
static func chain_camo(weapon: String, kills: Dictionary, weapons: Dictionary, thresholds: Array, camo_rows: Array, meta_id: String = "nachtglas") -> String:
	if all_classes_mastered(kills, weapons, thresholds):
		return meta_id
	var d: Dictionary = weapons.get(weapon, {}) if weapons.get(weapon, {}) is Dictionary else {}
	var cls: String = str(d.get("class", ""))
	if cls != "" and not bool(d.get("muster_sidearm", false)) and class_mastered(cls, kills, weapons, thresholds):
		var cid: String = class_camo_id(cls, camo_rows)
		if cid != "":
			return cid
	var best: String = ""
	for t: Variant in thresholds:
		if int(kills.get(weapon, 0)) >= int((t as Dictionary)["kills"]):
			best = str((t as Dictionary)["id"])
	return best
