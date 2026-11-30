class_name MedalJudge
extends RefCounted
## UPDATE 22 section 3 (T-299; docs/gravelight/MULTIPLAYER_PROGRESSION.md section 6): the host's in-match medal judge.
## Rules live in data/gravelight/medals.json; this class turns a stream of small game events into awards. It is pure
## (no autoloads, no scene reads): feed() takes one event and returns the awards it caused, judge() runs a whole
## scripted list, so every rule is tested from an event array (test_medal_judge). The live wiring (ProfileSave)
## builds the events from GLBus on the host / solo only and sends each award to everyone (Net._rpc_medal).
##
## Events (dictionaries; "t" is seconds on any clock that only goes forward):
##   {type: "round_start", t, round, players: [pid...]}   everyone in the match, bots too (a new round: all up again)
##   {type: "round_end",   t, round}
##   {type: "down",   t, pid, pos: [x, y, z]}
##   {type: "revive", t, pid, by, bleed_left}              bleed_left: seconds left on the clock (-1 = unknown)
##   {type: "hurt",   t, pid}
##   {type: "kill",   t, pid, head: bool, pos: [x, y, z] or null}
##   {type: "door",   t, pid, afford_s}                     seconds since the buyer's Scrip first covered the price
## Awards: {pid, id, t}. Cheap by design: a few dictionaries per player, nothing scans the zombies.

const PATH: String = "res://data/gravelight/medals.json"

static var _table: Dictionary = {}

var rows: Array = []
## pids that never earn (bots, unless medals.json bots_earn); they still count as players in the round rules.
var no_award: Dictionary = {}
var _players: Array = []
var _down: Dictionary = {}          # pid -> {t, pos}
var _downs_recent: Array = []       # [{pid, t, pos}] for trades
var _hurt: Dictionary = {}          # pid -> last hurt t
var _round_kills: Dictionary = {}   # pid -> kills this round
var _streak: Dictionary = {}        # pid -> head kills in a row
var _cool: Dictionary = {}          # "pid|id" -> t of the last award


static func table() -> Dictionary:
	if _table.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(text) if text != "" else null
		_table = parsed if parsed is Dictionary else {"medals": []}
	return _table


static func medal_rows() -> Array:
	return table().get("medals", [])


static func medal_def(id: String) -> Dictionary:
	for r: Variant in medal_rows():
		if r is Dictionary and str((r as Dictionary).get("id", "")) == id:
			return r
	return {}


static func bots_earn() -> bool:
	return bool(table().get("bots_earn", false))


func _init(medal_table: Array = []) -> void:
	rows = medal_table if not medal_table.is_empty() else medal_rows()


## Runs a whole scripted event list through a fresh judge (pure).
static func judge(events: Array, medal_table: Array = [], skip: Array = []) -> Array:
	var j: MedalJudge = MedalJudge.new(medal_table)
	for pid: Variant in skip:
		j.no_award[int(pid)] = true
	var out: Array = []
	for e: Variant in events:
		if e is Dictionary:
			out.append_array(j.feed(e as Dictionary))
	return out


## One event in, the awards it caused out.
func feed(e: Dictionary) -> Array:
	var t: float = float(e.get("t", 0.0))
	var out: Array = []
	match str(e.get("type", "")):
		"round_start":
			_players = (e.get("players", []) as Array).map(func(x: Variant) -> int: return int(x))
			_down.clear()
			_round_kills.clear()
		"round_end":
			_on_round_end(int(e.get("round", 0)), t, out)
		"down":
			var pid: int = int(e.get("pid", 0))
			_down[pid] = {"t": t, "pos": e.get("pos", null)}
			_downs_recent.append({"pid": pid, "t": t, "pos": e.get("pos", null)})
			_streak[pid] = 0
			_add_player(pid)
		"revive":
			_on_revive(e, t, out)
		"hurt":
			_hurt[int(e.get("pid", 0))] = t
		"kill":
			_on_kill(e, t, out)
		"door":
			for r: Dictionary in _rules("door_crew"):
				if float(e.get("afford_s", INF)) <= float(r["rule"].get("window_s", 10.0)):
					_award(int(e.get("pid", 0)), r, t, out)
	return out


func _add_player(pid: int) -> void:
	if not _players.has(pid):
		_players.append(pid)


func _rules(kind: String) -> Array:
	var out: Array = []
	for r: Variant in rows:
		if r is Dictionary and str(((r as Dictionary).get("rule", {}) as Dictionary).get("type", "")) == kind:
			out.append(r)
	return out


func _award(pid: int, row: Dictionary, t: float, out: Array) -> void:
	if pid <= 0 or no_award.has(pid):
		return
	var id: String = str(row.get("id", ""))
	var key: String = "%d|%s" % [pid, id]
	var cd: float = float(row.get("cooldown_s", 0.0))
	if _cool.has(key) and cd > 0.0 and t - float(_cool[key]) < cd:
		return
	_cool[key] = t
	out.append({"pid": pid, "id": id, "t": t})


func _up() -> Array:
	var out: Array = []
	for pid: int in _players:
		if not _down.has(pid):
			out.append(pid)
	return out


func _on_round_end(round_n: int, t: float, out: Array) -> void:
	var up: Array = _up()
	for r: Dictionary in _rules("last_one_standing"):
		if _players.size() >= int(r["rule"].get("min_players", 2)) and up.size() == 1:
			_award(int(up[0]), r, t, out)
	for r2: Dictionary in _rules("carry"):
		if _players.size() < int(r2["rule"].get("min_players", 2)):
			continue
		var best: int = 0
		var top: Array = []
		for pid: Variant in _round_kills.keys():
			var k: int = int(_round_kills[pid])
			if k > best:
				best = k
				top = [int(pid)]
			elif k == best:
				top.append(int(pid))
		if top.size() == 1 and best >= int(r2["rule"].get("min_kills", 10)):
			_award(int(top[0]), r2, t, out)
	for r3: Dictionary in _rules("round_milestone"):
		if round_n == int(r3["rule"].get("round", 0)):
			for pid2: int in up:
				_award(pid2, r3, t, out)
	_round_kills.clear()


func _on_revive(e: Dictionary, t: float, out: Array) -> void:
	var target: int = int(e.get("pid", 0))
	var by: int = int(e.get("by", 0))
	_down.erase(target)
	if by <= 0 or by == target:
		return
	var left: float = float(e.get("bleed_left", -1.0))
	for r: Dictionary in _rules("clutch_revive"):
		if left >= 0.0 and left < float(r["rule"].get("bleed_left_lt", 3.0)):
			_award(by, r, t, out)
	for r2: Dictionary in _rules("revive_under_fire"):
		if _hurt.has(by) and t - float(_hurt[by]) <= float(r2["rule"].get("window_s", 4.0)):
			_award(by, r2, t, out)


func _on_kill(e: Dictionary, t: float, out: Array) -> void:
	var pid: int = int(e.get("pid", 0))
	if pid <= 0:
		return
	_add_player(pid)
	_round_kills[pid] = int(_round_kills.get(pid, 0)) + 1
	if bool(e.get("head", false)):
		_streak[pid] = int(_streak.get(pid, 0)) + 1
		for r: Dictionary in _rules("headshot_streak"):
			if int(_streak[pid]) == int(r["rule"].get("count", 5)):
				_award(pid, r, t, out)
	else:
		_streak[pid] = 0
	var pos: Variant = e.get("pos", null)
	for r2: Dictionary in _rules("trade"):
		var win: float = float(r2["rule"].get("window_s", 5.0))
		var rad: float = float(r2["rule"].get("radius_m", 4.0))
		for d: Dictionary in _downs_recent:
			if int(d["pid"]) == pid or t - float(d["t"]) > win or t < float(d["t"]):
				continue
			if pos is Array and d["pos"] is Array and _dist(pos as Array, d["pos"] as Array) <= rad:
				_award(pid, r2, t, out)
				break
	# forget downs too old to trade for (the longest trade window)
	var keep: Array = []
	for d2: Dictionary in _downs_recent:
		if t - float(d2["t"]) <= 30.0:
			keep.append(d2)
	_downs_recent = keep


static func _dist(a: Array, b: Array) -> float:
	if a.size() < 3 or b.size() < 3:
		return INF
	return Vector3(float(a[0]), float(a[1]), float(a[2])).distance_to(Vector3(float(b[0]), float(b[1]), float(b[2])))


## How long ago the buyer's Scrip first covered `cost` (pure, for door_crew): `history` = [[t, total] ...] oldest
## first, the last entry being the total right before the purchase. INF when the history never dips below the cost
## (it was affordable before it starts, i.e. long ago) or never reaches it.
static func afford_since(history: Array, cost: int, now: float) -> float:
	if history.is_empty():
		return INF
	var since: float = -1.0
	for i: int in range(history.size() - 1, -1, -1):
		var e: Array = history[i]
		if int(e[1]) < cost:
			if i + 1 < history.size():
				since = float((history[i + 1] as Array)[0])
			break
	if since < 0.0:
		return INF
	return maxf(0.0, now - since)
