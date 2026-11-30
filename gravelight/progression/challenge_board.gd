class_name ChallengeBoard
extends RefCounted
## UPDATE 22 section 4 (T-300): the challenge system for squads. Pure, static functions over data/gravelight/challenges.json
## and the profile's `challenge_board` dictionary (ProfileSave owns the wiring to the game's events):
##   daily    3 of a pool, rotated from the local date (seed = "YYYY-MM-DD")
##   weekly   5 of a pool, rotated from the ISO year-week (seed = "YYYY-Www"; a week runs Monday to Sunday)
##   squad    Squad Orders: the host counts every human's events together, each peer credits the final totals
##   career   per survivor, per map, per wonder weapon and lifetime goals
##   sealed   Sealed Orders: only `public_view()` may reach a screen or the network; name and desc stay in the data file
## The same date gives the same set on every PC: the pick sorts the pool by a platform-independent hash (no RNG state).

const PATH: String = "res://data/gravelight/challenges.json"
const TABS: PackedStringArray = ["daily", "weekly", "squad", "career", "sealed"]
const TAB_NAMES: Dictionary = {"daily": "Daily", "weekly": "Weekly", "squad": "Squad", "career": "Career", "sealed": "Sealed"}
const KIND_NAMES: Dictionary = {"calling_card": "Calling card", "emblem": "Emblem", "title": "Title", "charm": "Charm"}
const DAY_SECONDS: int = 86400

static var _data: Dictionary = {}
static var _by_id: Dictionary = {}   # id -> {"tab": String, "row": Dictionary}
static var _loaded: bool = false


static func reload() -> void:
	_data = GLData.load_json(PATH)
	_by_id.clear()
	for tab: String in TABS:
		for v: Variant in _data.get(tab, []):
			var row: Dictionary = v as Dictionary
			_by_id[str(row["id"])] = {"tab": tab, "row": row}
	_loaded = true


static func _ensure() -> void:
	if not _loaded:
		reload()


static func data() -> Dictionary:
	_ensure()
	return _data


## Every row of a tab, in file order.
static func rows(tab: String) -> Array:
	_ensure()
	return _data.get(tab, [])


static func row(id: String) -> Dictionary:
	_ensure()
	return (_by_id.get(id, {}) as Dictionary).get("row", {})


static func tab_of(id: String) -> String:
	_ensure()
	return str((_by_id.get(id, {}) as Dictionary).get("tab", ""))


static func rotation() -> Dictionary:
	_ensure()
	return _data.get("rotation", {})


static func counts_bots() -> bool:
	_ensure()
	return bool((_data.get("squad_rules", {}) as Dictionary).get("count_bots", false))


# ================================================================== dates (pure)

## Days since 1970-01-01 for a proleptic Gregorian date (Howard Hinnant's algorithm).
static func days_from_civil(y: int, m: int, d: int) -> int:
	var yy: int = y - (1 if m <= 2 else 0)
	var era: int = (yy if yy >= 0 else yy - 399) / 400
	var yoe: int = yy - era * 400
	var mp: int = (m + 9) % 12
	var doy: int = (153 * mp + 2) / 5 + d - 1
	var doe: int = yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


## 0 = Monday .. 6 = Sunday.
static func weekday(y: int, m: int, d: int) -> int:
	return posmod(days_from_civil(y, m, d) + 3, 7)   # 1970-01-01 was a Thursday (3)


static func _ymd(date: Dictionary) -> Array:
	return [int(date.get("year", 1970)), int(date.get("month", 1)), int(date.get("day", 1))]


## "2026-11-29": the daily seed.
static func date_key(date: Dictionary) -> String:
	var t: Array = _ymd(date)
	return "%04d-%02d-%02d" % [t[0], t[1], t[2]]


## [ISO year, ISO week 1..53] of a date: weeks start on Monday, week 1 holds the year's first Thursday.
static func iso_week(date: Dictionary) -> Array:
	var t: Array = _ymd(date)
	var days: int = days_from_civil(t[0], t[1], t[2])
	var wd: int = posmod(days + 3, 7)
	var thursday: int = days - wd + 3   # the Thursday of this week decides the ISO year
	var y: int = int(date.get("year", 1970))
	var jan1_next: int = days_from_civil(y + 1, 1, 1)
	var iso_year: int = y + 1 if thursday >= jan1_next else (y - 1 if thursday < days_from_civil(y, 1, 1) else y)
	var week: int = (thursday - days_from_civil(iso_year, 1, 1)) / 7 + 1
	return [iso_year, week]


## "2026-W49": the weekly seed.
static func week_key(date: Dictionary) -> String:
	var w: Array = iso_week(date)
	return "%04d-W%02d" % [w[0], w[1]]


## Seconds until the daily ("daily") or weekly ("weekly") set rotates, from a local date dictionary with
## hour / minute / second (Time.get_datetime_dict_from_system).
static func seconds_left(kind: String, now: Dictionary) -> int:
	var into_day: int = int(now.get("hour", 0)) * 3600 + int(now.get("minute", 0)) * 60 + int(now.get("second", 0))
	var left: int = DAY_SECONDS - into_day
	if kind == "weekly":
		var t: Array = _ymd(now)
		left += (6 - weekday(t[0], t[1], t[2])) * DAY_SECONDS
	return maxi(left, 1)


## "5 h 12 min", "2 days 3 h", "40 min".
static func left_text(seconds: int) -> String:
	var d: int = seconds / DAY_SECONDS
	var h: int = (seconds % DAY_SECONDS) / 3600
	var m: int = (seconds % 3600) / 60
	if d > 0:
		return "%d day%s %d h" % [d, "" if d == 1 else "s", h]
	if h > 0:
		return "%d h %d min" % [h, m]
	return "%d min" % maxi(1, m)


# ================================================================== the deterministic pick (pure)

## A 32-bit FNV-1a hash with a murmur finaliser: the same on every platform and engine build.
static func hash32(s: String) -> int:
	var h: int = 2166136261
	for b: int in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	h ^= h >> 16
	h = (h * 0x85EBCA6B) & 0xFFFFFFFF
	h ^= h >> 13
	h = (h * 0xC2B2AE35) & 0xFFFFFFFF
	h ^= h >> 16
	return h


## `count` ids from `pool` for a seed key: the pool sorted by hash(salt|key|id), at most one row per `group`.
static func pick(pool: Array, count: int, key: String, salt: String) -> Array:
	var order: Array = []
	for v: Variant in pool:
		var r: Dictionary = v as Dictionary
		order.append([hash32("%s|%s|%s" % [salt, key, r["id"]]), str(r["id"]), str(r.get("group", r["id"]))])
	order.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and str(a[1]) < str(b[1])))
	var out: Array = []
	var used: Dictionary = {}
	for o: Array in order:
		if out.size() >= count:
			break
		if used.has(str(o[2])):
			continue
		used[str(o[2])] = true
		out.append(str(o[1]))
	return out


static func daily_ids(key: String) -> Array:
	return pick(rows("daily"), int(rotation().get("daily_count", 3)), key, "daily")


static func weekly_ids(key: String) -> Array:
	return pick(rows("weekly"), int(rotation().get("weekly_count", 5)), key, "weekly")


## The ids shown in a tab right now: the rotated set for daily / weekly, every row for the others.
static func active_ids(tab: String, board: Dictionary) -> Array:
	match tab:
		"daily":
			return daily_ids(str((board.get("daily", {}) as Dictionary).get("key", "")))
		"weekly":
			return weekly_ids(str((board.get("weekly", {}) as Dictionary).get("key", "")))
	var out: Array = []
	for r: Dictionary in rows(tab):
		out.append(str(r["id"]))
	return out


# ================================================================== the board dictionary (pure)

## Fills every missing key of a `challenge_board` (older v4 profiles lack `sealed`, `bonus`). Returns the same dictionary.
static func ensure_shape(board: Dictionary) -> Dictionary:
	for k: String in ["daily", "weekly"]:
		if not (board.get(k, null) is Dictionary):
			board[k] = {}
		var p: Dictionary = board[k]
		if not (p.get("key", null) is String):
			p["key"] = ""
		if not (p.get("progress", null) is Dictionary):
			p["progress"] = {}
		if not (p.get("done", null) is Array):
			p["done"] = []
		if not p.has("bonus"):
			p["bonus"] = false
	for k2: String in ["squad", "career", "sealed"]:
		if not (board.get(k2, null) is Dictionary):
			board[k2] = {}
	if not (board.get("sealed_done", null) is Array):
		board["sealed_done"] = []
	return board


## A new day or week starts a clean list. Returns true when something rotated.
static func rotate(board: Dictionary, now: Dictionary) -> bool:
	ensure_shape(board)
	var changed: bool = false
	for pair: Array in [["daily", date_key(now)], ["weekly", week_key(now)]]:
		var p: Dictionary = board[pair[0]]
		if str(p["key"]) != str(pair[1]):
			p["key"] = str(pair[1])
			p["progress"] = {}
			p["done"] = []
			p["bonus"] = false
			changed = true
	return changed


## The progress dictionary (id -> int) a row of `tab` lives in.
static func store_of(board: Dictionary, tab: String) -> Dictionary:
	ensure_shape(board)
	match tab:
		"daily", "weekly":
			return (board[tab] as Dictionary)["progress"]
	return board[tab]


static func progress_of(board: Dictionary, tab: String, id: String) -> int:
	return int(store_of(board, tab).get(id, 0))


static func is_done(board: Dictionary, tab: String, id: String) -> bool:
	var r: Dictionary = row(id)
	return not r.is_empty() and progress_of(board, tab, id) >= int(r["target"])


# ================================================================== matching and progress (pure)

## Does the row apply on this map ("maps" absent or "any" = every map)?
static func applies(r: Dictionary, map_id: String) -> bool:
	var maps: Array = r.get("maps", ["any"])
	return maps.has("any") or maps.has(map_id)


## Does an event (name + info: weapon_id, weapon_base, weapon_class, headshot, melee, quest, owned, all_alive) satisfy a row?
## `state` is the match flags: perks, doors, downed, purchased, jumped, character.
static func matches(r: Dictionary, event: String, info: Dictionary, state: Dictionary) -> bool:
	if str(r["event"]) != event:
		return false
	var f: Dictionary = r.get("filter", {})
	if f.has("headshot") and bool(info.get("headshot", false)) != bool(f["headshot"]):
		return false
	if f.has("melee") and bool(info.get("melee", false)) != bool(f["melee"]):
		return false
	if f.has("weapon_prefix") and not str(info.get("weapon_id", "")).begins_with(str(f["weapon_prefix"])):
		return false
	if f.has("weapon_class") and str(info.get("weapon_class", "")) != str(f["weapon_class"]):
		return false
	if f.has("weapon_in") and not (f["weapon_in"] as Array).has(str(info.get("weapon_id", ""))):
		return false
	if f.has("base_in") and not (f["base_in"] as Array).has(str(info.get("weapon_base", ""))):
		return false
	if f.has("survivor") and str(f["survivor"]) != str(state.get("character", "")):
		return false
	if f.has("quest") and str(f["quest"]) != str(info.get("quest", "")):
		return false
	if f.has("owned_min") and int(info.get("owned", 0)) < int(f["owned_min"]):
		return false
	if f.has("all_alive") and bool(info.get("all_alive", false)) != bool(f["all_alive"]):
		return false
	if bool(f.get("no_perks", false)) and bool(state.get("perks", false)):
		return false
	if bool(f.get("no_doors", false)) and bool(state.get("doors", false)):
		return false
	if bool(f.get("no_downs", false)) and bool(state.get("downed", false)):
		return false
	if bool(f.get("no_purchase", false)) and bool(state.get("purchased", false)):
		return false
	if bool(f.get("no_jumps", false)) and bool(state.get("jumped", false)):
		return false
	return true


## One event's effect on one row. `store` holds id -> progress, `mp` the per-match counters. A `round` event carries the
## round number (the highest counts); scope "match" is the best single match, "total" adds up. Progress stops at the
## target. Returns {"before", "after", "done_now"}.
static func advance(r: Dictionary, store: Dictionary, mp: Dictionary, event: String, amount: int) -> Dictionary:
	var id: String = str(r["id"])
	var target: int = int(r["target"])
	var before: int = int(store.get(id, 0))
	if before >= target:
		return {"before": before, "after": before, "done_now": false}
	var after: int
	if event == "round":
		mp[id] = maxi(int(mp.get(id, 0)), amount)
		after = maxi(before, int(mp[id]))
	elif str(r.get("scope", "total")) == "match":
		mp[id] = int(mp.get(id, 0)) + amount
		after = maxi(before, int(mp[id]))
	else:
		after = before + amount
	after = mini(after, target)
	store[id] = after
	return {"before": before, "after": after, "done_now": after >= target}


## Squad Orders at the match end: one row's final squad total credited to a profile's `squad` store.
static func credit_squad(r: Dictionary, store: Dictionary, total: int) -> Dictionary:
	var id: String = str(r["id"])
	var target: int = int(r["target"])
	var before: int = int(store.get(id, 0))
	if before >= target or total <= 0:
		return {"before": before, "after": before, "done_now": false}
	var after: int = before + total if str(r.get("scope", "total")) == "total" else maxi(before, total)
	after = mini(after, target)
	store[id] = after
	return {"before": before, "after": after, "done_now": after >= target}


# ================================================================== what a screen or a peer may see

## The reward as {kind, id, name} ({} = none).
static func reward_of(r: Dictionary) -> Dictionary:
	var rw: Variant = r.get("reward", {})
	return rw as Dictionary if rw is Dictionary else {}


## "Calling card: Roll Call", "Title: Samaritan" ("" = no cosmetic).
static func reward_text(r: Dictionary) -> String:
	var rw: Dictionary = reward_of(r)
	if rw.is_empty():
		return ""
	return "%s: %s" % [KIND_NAMES.get(str(rw["kind"]), "Reward"), str(rw["name"])]


## The ONLY view of a Sealed Order that may reach a screen, a summary or the network: until it is earned it is an
## envelope with the vague hint; name, description, reward name and target never appear. Non-sealed rows are returned in full.
static func public_view(r: Dictionary, done: bool) -> Dictionary:
	if tab_of(str(r["id"])) != "sealed":
		return {"id": r["id"], "name": r["name"], "desc": r["desc"], "target": int(r["target"]), "xp": int(r.get("xp", 0)),
			"reward": reward_text(r), "sealed": false, "done": done}
	if done:
		return {"id": r["id"], "name": r["name"], "desc": r["desc"], "target": int(r["target"]), "xp": int(r.get("xp", 0)),
			"reward": reward_text(r), "sealed": false, "done": true, "hint": str(r.get("hint", ""))}
	var rw: Dictionary = reward_of(r)
	return {"id": "", "name": "Sealed Order", "desc": str(r.get("hint", "")), "target": 0, "xp": 0,
		"reward": ("Pays a %s" % str(KIND_NAMES.get(str(rw.get("kind", "")), "reward")).to_lower()) if not rw.is_empty() else "",
		"sealed": true, "done": false, "hint": str(r.get("hint", ""))}
