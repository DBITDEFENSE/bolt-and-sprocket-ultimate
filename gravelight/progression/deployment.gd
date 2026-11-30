class_name Deployment
extends RefCounted
## UPDATE 22 section 3 (T-299; docs/gravelight/MULTIPLAYER_PROGRESSION.md): the Deployment, a free 50-tier reward
## track (the UI says "Deployment", subtitle "Marching Orders"), defined in data/gravelight/deployments.json and filled
## by match XP. Pure and static over the profile's `deployment` dictionary ({id, xp, claimed}) and a local date string
## ("YYYY-MM-DD"), so the tests can move the clock:
##   active(today)           the row whose start..end (inclusive) holds today; before the first start, the first one;
##                           after the last end, the list runs again from the first, each row for its own length, back
##                           to back (the id gets "_r<n>", so the track starts over and earned rewards stay earned)
##   sync(dep, today)        rollover: a new active id resets xp and claimed
##   tier(dep, row)          tiers reached from xp (xp_per_tier each, capped at tier_count)
##   claimable(dep, row)     reached tiers not claimed yet (missed ones stay claimable until the end date)
##   claim(dep, row, n)      marks tier n claimed and returns its reward ({} when it can't be claimed)
## ProfileSave grants the reward (cosmetic id -> profile.unlocked, token -> tokens.available).

const PATH: String = "res://data/gravelight/deployments.json"

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(text) if text != "" else null
		_table = parsed if parsed is Dictionary else {"deployments": []}
	return _table


static func rows(t: Dictionary = {}) -> Array:
	return (t if not t.is_empty() else table()).get("deployments", [])


static func tier_count(t: Dictionary = {}) -> int:
	return int((t if not t.is_empty() else table()).get("tier_count", 50))


## Today's local date as "YYYY-MM-DD".
static func today() -> String:
	return Time.get_date_string_from_system(false)


static func _unix(date: String) -> int:
	return Time.get_unix_time_from_datetime_string(date + "T00:00:00")


static func _date(unix: int) -> String:
	return Time.get_date_string_from_unix_time(unix)


static func _days(a: String, b: String) -> int:
	return int(round(float(_unix(b) - _unix(a)) / 86400.0))


static func _add_days(date: String, n: int) -> String:
	return _date(_unix(date) + n * 86400)


## The active Deployment row for `date` (a copy, with start/end/id adjusted on a re-run); {} when there are none.
static func active(date: String, t: Dictionary = {}) -> Dictionary:
	var list: Array = rows(t)
	if list.is_empty():
		return {}
	for r: Variant in list:
		var d: Dictionary = r
		if date >= str(d["start"]) and date <= str(d["end"]):
			return d.duplicate(true)
	var first: Dictionary = list[0]
	if date < str(first["start"]):
		return first.duplicate(true)
	# past the last end: run the list again, back to back, until a row covers the date
	var cursor: String = _add_days(str((list[list.size() - 1] as Dictionary)["end"]), 1)
	var run: int = 1
	var guard: int = 0
	while guard < 10000:
		for r2: Variant in list:
			var d2: Dictionary = (r2 as Dictionary).duplicate(true)
			var length: int = _days(str(d2["start"]), str(d2["end"]))
			d2["start"] = cursor
			d2["end"] = _add_days(cursor, length)
			d2["id"] = "%s_r%d" % [str(d2["id"]), run]
			if date >= str(d2["start"]) and date <= str(d2["end"]):
				return d2
			cursor = _add_days(str(d2["end"]), 1)
			guard += 1
		run += 1
	return first.duplicate(true)


## The tier rows' source id: a re-run ("<id>_r<n>") pays the same rewards as its original.
static func base_id(id: String) -> String:
	var cut: int = id.rfind("_r")
	if cut > 0 and id.substr(cut + 2).is_valid_int():
		return id.substr(0, cut)
	return id


## Rollover: when the active id differs from the profile's, the track starts over. Returns true when it reset.
static func sync(dep: Dictionary, date: String, t: Dictionary = {}) -> bool:
	var row: Dictionary = active(date, t)
	if row.is_empty():
		return false
	if str(dep.get("id", "")) == str(row["id"]):
		return false
	dep["id"] = str(row["id"])
	dep["xp"] = 0
	dep["claimed"] = []
	return true


static func add_xp(dep: Dictionary, amount: int) -> void:
	dep["xp"] = int(dep.get("xp", 0)) + maxi(0, amount)


static func tier(dep: Dictionary, row: Dictionary, t: Dictionary = {}) -> int:
	var per: int = maxi(1, int(row.get("xp_per_tier", 6000)))
	return clampi(int(dep.get("xp", 0)) / per, 0, tier_count(t))


## 0..1 toward the next tier (1.0 at the top).
static func tier_progress(dep: Dictionary, row: Dictionary, t: Dictionary = {}) -> float:
	var per: int = maxi(1, int(row.get("xp_per_tier", 6000)))
	if tier(dep, row, t) >= tier_count(t):
		return 1.0
	return float(int(dep.get("xp", 0)) % per) / float(per)


static func tier_row(row: Dictionary, n: int) -> Dictionary:
	for tr: Variant in row.get("tiers", []):
		if tr is Dictionary and int((tr as Dictionary).get("tier", 0)) == n:
			return tr
	return {}


static func claimable(dep: Dictionary, row: Dictionary, t: Dictionary = {}) -> Array:
	var out: Array = []
	var claimed: Array = dep.get("claimed", []) if dep.get("claimed", []) is Array else []
	for n: int in range(1, tier(dep, row, t) + 1):
		if not claimed.has(n) and not tier_row(row, n).is_empty():
			out.append(n)
	return out


## Claims tier n on `date`: reached, not claimed, the Deployment still running. Returns the tier's reward ({} when
## it can't be claimed). The caller grants the reward.
static func claim(dep: Dictionary, row: Dictionary, n: int, date: String, t: Dictionary = {}) -> Dictionary:
	if row.is_empty() or str(dep.get("id", "")) != str(row.get("id", "")):
		return {}
	if date > str(row.get("end", "")) or date < str(row.get("start", "")):
		return {}
	if not claimable(dep, row, t).has(n):
		return {}
	if not (dep.get("claimed", null) is Array):
		dep["claimed"] = []
	(dep["claimed"] as Array).append(n)
	return (tier_row(row, n).get("reward", {}) as Dictionary).duplicate()


## Days left on `date` (the end day counts).
static func days_left(row: Dictionary, date: String) -> int:
	if row.is_empty():
		return 0
	return maxi(0, _days(date, str(row["end"])) + 1)
