extends GutTest

func test_joined_pairs_keep_both_origin_maps_independent() -> void:
	var rules := PerkLayout.rules()
	var every: Dictionary = GLData.table("perks").perks
	assert_eq(rules.one_front.size(), 15)
	assert_eq(rules.one_front.size(), every.size())
	assert_eq(rules.maps.map00.perks.size(), 15)
	assert_eq(rules.maps.map01.perks.size(), 8)
	var fixed := []
	for side: String in ["inn", "valley"]:
		var taken := []
		for id: String in every.keys():
			assert_true(rules.one_front.has(id), id)
			var spot: String = rules.one_front[id][side]
			assert_false(taken.has(spot), "%s %s only once" % [side, spot])
			taken.append(spot)
			if spot.begins_with("Perk_"):
				assert_eq(side, "valley")
				assert_eq(spot, "Perk_" + id)
				fixed.append(id)
	assert_eq_deep(fixed, ["overclock_cordial","skyhook_sekt","ledger_lager"])
	assert_eq(rules.one_front.mole_rat_rum.inn, "chapel")
	assert_eq(rules.one_front.cutthroat_kirsch.inn, "Church")
	assert_eq(rules.one_front.rocket_man.inn, "launch_bunker")


func test_classic_seed_deals_do_not_depend_on_front_pins() -> void:
	var classic := PerkLayout.rules().duplicate(true)
	classic.erase("one_front")
	var links := GLData.load_json("res://data/gravelight/world_links.json")
	for key: String in ["map00","map01"]:
		var rows := PerkLayout.scene_spot_rows(links.inn_scene if key == "map00" else links.valley_scene)
		if key == "map00":
			rows.append({"id":"chapel","zone":"GALLERIES","node":"PerkSpot_Chapel"})
		var perks := PerkLayout.map_perk_rows(key)
		var first := PerkShuffle.assign(0, rows, perks, classic)
		var moved := false
		for seed_now in [0,1,383,1944]:
			var dealt := PerkShuffle.assign(seed_now, rows, perks, PerkLayout.rules())
			assert_eq_deep(dealt, PerkShuffle.assign(seed_now, rows, perks, classic))
			assert_eq(dealt.size(), perks.size())
			moved = moved or first != dealt
		assert_true(moved, key + " still shuffles")
