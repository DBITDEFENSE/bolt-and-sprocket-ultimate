extends GutTest
## UPDATE 22 section 3 (T-299): the Deployment track: the active one from the local date, back-to-back re-runs after
## the last ends, rollover, tiers from XP, claiming (missed tiers until the end date), and Deployment 1's data.

const T: Dictionary = {"tier_count": 5, "deployments": [
	{"id": "dep_a", "name": "A", "start": "2026-01-01", "end": "2026-01-10", "xp_per_tier": 100,
		"tiers": [{"tier": 1, "reward": {"kind": "calling_card", "id": "card_a1"}}, {"tier": 2, "reward": {"kind": "token", "count": 1}},
			{"tier": 3, "reward": {"kind": "title", "id": "title_a3"}}, {"tier": 4, "reward": {"kind": "emblem", "id": "emblem_a4"}},
			{"tier": 5, "reward": {"kind": "calling_card", "id": "card_a5"}}]},
	{"id": "dep_b", "name": "B", "start": "2026-01-11", "end": "2026-01-20", "xp_per_tier": 100,
		"tiers": [{"tier": 1, "reward": {"kind": "calling_card", "id": "card_b1"}}]}]}


func test_active_by_date() -> void:
	assert_eq(str(Deployment.active("2026-01-05", T)["id"]), "dep_a")
	assert_eq(str(Deployment.active("2026-01-10", T)["id"]), "dep_a", "the end day still counts")
	assert_eq(str(Deployment.active("2026-01-11", T)["id"]), "dep_b", "the next starts when the last ends")
	assert_eq(str(Deployment.active("2025-06-01", T)["id"]), "dep_a", "before the first start: the first")
	assert_true(Deployment.active("2026-01-05", {"deployments": []}).is_empty())


func test_reruns_after_the_last_ends() -> void:
	var r: Dictionary = Deployment.active("2026-01-21", T)
	assert_eq(str(r["id"]), "dep_a_r1", "the list runs again, under a new id")
	assert_eq(str(r["start"]), "2026-01-21")
	assert_eq(str(r["end"]), "2026-01-30", "for its own length")
	assert_eq(str(Deployment.active("2026-01-31", T)["id"]), "dep_b_r1")
	assert_eq(str(Deployment.active("2026-02-10", T)["id"]), "dep_a_r2")
	assert_eq(Deployment.base_id("dep_a_r2"), "dep_a")
	assert_eq(Deployment.base_id("dep01_road_north"), "dep01_road_north", "'_road' is not a re-run suffix")


func test_rollover_resets_the_track() -> void:
	var dep: Dictionary = {"id": "", "xp": 0, "claimed": []}
	assert_true(Deployment.sync(dep, "2026-01-02", T))
	assert_eq(str(dep["id"]), "dep_a")
	Deployment.add_xp(dep, 250)
	dep["claimed"] = [1]
	assert_false(Deployment.sync(dep, "2026-01-09", T), "same Deployment: nothing changes")
	assert_eq(int(dep["xp"]), 250)
	assert_true(Deployment.sync(dep, "2026-01-12", T), "dep_b started")
	assert_eq(str(dep["id"]), "dep_b")
	assert_eq(int(dep["xp"]), 0)
	assert_eq(dep["claimed"], [])


func test_tiers_and_claiming() -> void:
	var dep: Dictionary = {"id": "dep_a", "xp": 0, "claimed": []}
	var row: Dictionary = Deployment.active("2026-01-03", T)
	assert_eq(Deployment.tier(dep, row, T), 0)
	Deployment.add_xp(dep, 350)
	assert_eq(Deployment.tier(dep, row, T), 3)
	assert_almost_eq(Deployment.tier_progress(dep, row, T), 0.5, 0.001)
	assert_eq(Deployment.claimable(dep, row, T), [1, 2, 3])
	assert_eq(Deployment.claim(dep, row, 2, "2026-01-03", T), {"kind": "token", "count": 1})
	assert_eq(Deployment.claim(dep, row, 2, "2026-01-03", T), {}, "once")
	assert_eq(Deployment.claim(dep, row, 4, "2026-01-03", T), {}, "not reached")
	assert_eq(Deployment.claimable(dep, row, T), [1, 3], "missed tiers stay claimable")
	assert_eq(str(Deployment.claim(dep, row, 1, "2026-01-10", T).get("id", "")), "card_a1", "until the end date")
	assert_eq(Deployment.claim(dep, row, 3, "2026-01-11", T), {}, "not after it")
	Deployment.add_xp(dep, 10000)
	assert_eq(Deployment.tier(dep, row, T), 5, "capped at tier_count")
	assert_eq(Deployment.days_left(row, "2026-01-10"), 1)
	assert_eq(Deployment.days_left(row, "2026-01-01"), 10)


func test_road_north_data() -> void:
	var t: Dictionary = Deployment.table()
	var rows: Array = Deployment.rows()
	assert_gt(rows.size(), 0)
	var d: Dictionary = rows[0]
	assert_eq(str(d["id"]), "dep01_road_north")
	assert_eq(str(d["name"]), "The Road North")
	assert_eq(Deployment.tier_count(), 50)
	assert_lt(str(d["start"]), str(d["end"]))
	var tiers: Array = d["tiers"]
	assert_eq(tiers.size(), 50)
	var tokens: int = 0
	for i: int in tiers.size():
		var tr: Dictionary = tiers[i]
		assert_eq(int(tr["tier"]), i + 1)
		var rw: Dictionary = tr["reward"]
		if str(rw["kind"]) == "token":
			tokens += 1
			continue
		var row: Dictionary = Cosmetics.row(str(rw["kind"]), str(rw["id"]))
		assert_false(row.is_empty(), "tier %d's reward %s is a known %s" % [i + 1, rw["id"], rw["kind"]])
		assert_eq(str((row.get("unlock", {}) as Dictionary).get("deployment", "")), "dep01_road_north")
	assert_between(tokens, 1, 3, "a token or two on the road")
	assert_eq(int(t.get("tier_count", 0)), 50)
