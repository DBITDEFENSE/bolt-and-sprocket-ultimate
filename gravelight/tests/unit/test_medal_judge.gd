extends GutTest
## UPDATE 22 section 3 (T-299): every medal rule of data/gravelight/medals.json from a scripted event list
## (MedalJudge is pure: events in, awards out), the cooldowns, bots, and the door crew's afford clock.


func _ids(awards: Array, pid: int = -1) -> Array:
	var out: Array = []
	for a: Dictionary in awards:
		if pid < 0 or int(a["pid"]) == pid:
			out.append(str(a["id"]))
	return out


func _start(players: Array = [1, 2, 3], t: float = 0.0) -> Dictionary:
	return {"type": "round_start", "t": t, "round": 1, "players": players}


func test_table_is_complete() -> void:
	var rows: Array = MedalJudge.medal_rows()
	assert_gt(rows.size(), 8)
	var kinds: Dictionary = {}
	for r: Dictionary in rows:
		var id: String = str(r["id"])
		assert_true(id.begins_with("medal_"), "%s: showcase-able id" % id)
		assert_true(PlayerIdentity.is_showcase_id(id), "%s passes the showcase check" % id)
		for k: String in ["name", "icon", "rule", "xp", "cooldown_s"]:
			assert_true(r.has(k), "%s has %s" % [id, k])
		assert_gt(int(r["xp"]), 0)
		kinds[str(r["rule"]["type"])] = true
	for k2: String in ["clutch_revive", "revive_under_fire", "last_one_standing", "carry", "trade", "door_crew", "headshot_streak", "round_milestone"]:
		assert_true(kinds.has(k2), "the work order's medal %s is in the table" % k2)


func test_clutch_revive() -> void:
	var a: Array = MedalJudge.judge([_start(), {"type": "down", "t": 1.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "revive", "t": 40.0, "pid": 2, "by": 1, "bleed_left": 2.5}])
	assert_eq(_ids(a, 1), ["medal_clutch_revive"])
	var b: Array = MedalJudge.judge([_start(), {"type": "down", "t": 1.0, "pid": 2},
		{"type": "revive", "t": 10.0, "pid": 2, "by": 1, "bleed_left": 30.0}])
	assert_eq(_ids(b), [], "plenty of clock left")
	var c: Array = MedalJudge.judge([_start(), {"type": "revive", "t": 10.0, "pid": 2, "by": 1, "bleed_left": -1.0}])
	assert_eq(_ids(c), [], "an unknown clock never counts")


func test_revive_under_fire() -> void:
	var a: Array = MedalJudge.judge([_start(), {"type": "down", "t": 1.0, "pid": 2}, {"type": "hurt", "t": 9.0, "pid": 1},
		{"type": "revive", "t": 10.0, "pid": 2, "by": 1, "bleed_left": 20.0}])
	assert_eq(_ids(a, 1), ["medal_under_fire"])
	var b: Array = MedalJudge.judge([_start(), {"type": "hurt", "t": 2.0, "pid": 1},
		{"type": "revive", "t": 10.0, "pid": 2, "by": 1, "bleed_left": 20.0}])
	assert_eq(_ids(b), [], "hurt too long before")
	var c: Array = MedalJudge.judge([_start(), {"type": "hurt", "t": 9.5, "pid": 3},
		{"type": "revive", "t": 10.0, "pid": 2, "by": 1, "bleed_left": 20.0}])
	assert_eq(_ids(c), [], "someone else being hurt doesn't count")


func test_last_one_standing() -> void:
	var a: Array = MedalJudge.judge([_start([1, 2, 3]), {"type": "down", "t": 5.0, "pid": 2}, {"type": "down", "t": 6.0, "pid": 3},
		{"type": "round_end", "t": 30.0, "round": 1}])
	assert_true(_ids(a, 1).has("medal_last_standing"))
	var b: Array = MedalJudge.judge([_start([1]), {"type": "round_end", "t": 30.0, "round": 1}])
	assert_false(_ids(b).has("medal_last_standing"), "solo is not alone in a squad")
	var c: Array = MedalJudge.judge([_start([1, 2, 3]), {"type": "down", "t": 5.0, "pid": 2},
		{"type": "round_end", "t": 30.0, "round": 1}])
	assert_false(_ids(c).has("medal_last_standing"), "two still up")
	var d: Array = MedalJudge.judge([_start([1, 2]), {"type": "down", "t": 5.0, "pid": 2},
		{"type": "revive", "t": 8.0, "pid": 2, "by": 1, "bleed_left": 20.0}, {"type": "round_end", "t": 30.0, "round": 1}])
	assert_false(_ids(d).has("medal_last_standing"), "a revived teammate is up again")


func test_carry() -> void:
	var ev: Array = [_start([1, 2])]
	for i: int in 12:
		ev.append({"type": "kill", "t": 1.0 + i, "pid": 1, "head": false})
	for i2: int in 3:
		ev.append({"type": "kill", "t": 1.0 + i2, "pid": 2, "head": false})
	ev.append({"type": "round_end", "t": 40.0, "round": 1})
	assert_eq(_ids(MedalJudge.judge(ev), 1), ["medal_carry"])
	var tie: Array = [_start([1, 2])]
	for i3: int in 12:
		tie.append({"type": "kill", "t": 1.0, "pid": 1, "head": false})
		tie.append({"type": "kill", "t": 1.0, "pid": 2, "head": false})
	tie.append({"type": "round_end", "t": 40.0, "round": 1})
	assert_eq(_ids(MedalJudge.judge(tie)), [], "a tie at the top is nobody's carry")
	var few: Array = [_start([1, 2]), {"type": "kill", "t": 1.0, "pid": 1}, {"type": "round_end", "t": 40.0, "round": 1}]
	assert_eq(_ids(MedalJudge.judge(few)), [], "below min_kills")


func test_trade() -> void:
	var a: Array = MedalJudge.judge([_start(), {"type": "down", "t": 10.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "kill", "t": 13.0, "pid": 1, "head": false, "pos": [1.0, 0.0, 1.0]}])
	assert_eq(_ids(a, 1), ["medal_trade"])
	var late: Array = MedalJudge.judge([_start(), {"type": "down", "t": 10.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "kill", "t": 16.0, "pid": 1, "pos": [1.0, 0.0, 1.0]}])
	assert_eq(_ids(late), [], "after the window")
	var far: Array = MedalJudge.judge([_start(), {"type": "down", "t": 10.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "kill", "t": 11.0, "pid": 1, "pos": [20.0, 0.0, 0.0]}])
	assert_eq(_ids(far), [], "not what downed them")
	var nopos: Array = MedalJudge.judge([_start(), {"type": "down", "t": 10.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "kill", "t": 11.0, "pid": 1, "pos": null}])
	assert_eq(_ids(nopos), [], "a kill without a position never trades")
	var cool: Array = MedalJudge.judge([_start(), {"type": "down", "t": 10.0, "pid": 2, "pos": [0, 0, 0]},
		{"type": "kill", "t": 11.0, "pid": 1, "pos": [1, 0, 0]}, {"type": "down", "t": 12.0, "pid": 3, "pos": [5, 0, 0]},
		{"type": "kill", "t": 13.0, "pid": 1, "pos": [5, 0, 1]}])
	assert_eq(_ids(cool, 1), ["medal_trade"], "the 10 s cooldown holds the second one back")


func test_door_crew() -> void:
	assert_eq(_ids(MedalJudge.judge([{"type": "door", "t": 50.0, "pid": 1, "afford_s": 4.0}])), ["medal_door_crew"])
	assert_eq(_ids(MedalJudge.judge([{"type": "door", "t": 50.0, "pid": 1, "afford_s": 30.0}])), [])
	# the afford clock: Scrip 500 -> 900 at t=10 -> 1200 at t=20; a 750 door bought at t=24 became affordable at t=10
	var hist: Array = [[0.0, 500], [10.0, 900], [20.0, 1200]]
	assert_almost_eq(MedalJudge.afford_since(hist, 750, 24.0), 14.0, 0.001)
	assert_almost_eq(MedalJudge.afford_since(hist, 1000, 24.0), 4.0, 0.001)
	assert_eq(MedalJudge.afford_since([[0.0, 2000], [5.0, 2500]], 750, 24.0), INF, "affordable since before the log")
	assert_eq(MedalJudge.afford_since([], 750, 24.0), INF)


func test_headshot_streaks() -> void:
	var ev: Array = [_start()]
	for i: int in 4:
		ev.append({"type": "kill", "t": 1.0, "pid": 1, "head": true})
	ev.append({"type": "kill", "t": 1.0, "pid": 1, "head": false})
	for i2: int in 10:
		ev.append({"type": "kill", "t": 2.0, "pid": 1, "head": true})
	assert_eq(_ids(MedalJudge.judge(ev), 1), ["medal_headshots_5", "medal_headshots_10"], "a body kill resets the streak")
	var downed: Array = [_start()]
	for i3: int in 4:
		downed.append({"type": "kill", "t": 1.0, "pid": 1, "head": true})
	downed.append({"type": "down", "t": 2.0, "pid": 1})
	downed.append({"type": "kill", "t": 3.0, "pid": 1, "head": true})
	assert_eq(_ids(MedalJudge.judge(downed)), [], "going down resets it too")


func test_round_milestones() -> void:
	var ev: Array = [{"type": "round_start", "t": 0.0, "round": 10, "players": [1, 2, 3]}, {"type": "down", "t": 3.0, "pid": 2},
		{"type": "round_end", "t": 60.0, "round": 10}]
	var a: Array = MedalJudge.judge(ev)
	assert_true(_ids(a, 1).has("medal_round_10"))
	assert_true(_ids(a, 3).has("medal_round_10"))
	assert_false(_ids(a, 2).has("medal_round_10"), "down at the end of the round")
	var b: Array = MedalJudge.judge([{"type": "round_start", "t": 0.0, "round": 11, "players": [1]}, {"type": "round_end", "t": 60.0, "round": 11}])
	assert_eq(_ids(b), [], "only the milestone rounds")


func test_bots_never_earn_when_skipped() -> void:
	var a: Array = MedalJudge.judge([_start([1, 2]), {"type": "down", "t": 1.0, "pid": 1},
		{"type": "revive", "t": 40.0, "pid": 1, "by": 2, "bleed_left": 1.0}], [], [2])
	assert_eq(_ids(a), [], "bot 2's clutch revive is no medal")
	assert_false(MedalJudge.bots_earn(), "medals.json keeps bots out")


func test_judge_is_incremental() -> void:
	var j: MedalJudge = MedalJudge.new()
	assert_eq(j.feed(_start([1, 2])), [])
	assert_eq(j.feed({"type": "down", "t": 1.0, "pid": 2}), [])
	var out: Array = j.feed({"type": "revive", "t": 44.0, "pid": 2, "by": 1, "bleed_left": 0.5})
	assert_eq(_ids(out), ["medal_clutch_revive"])
