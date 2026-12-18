extends GutTest
## UPDATE 28 (T-384, the owner's list item 8): Jakub's breakout, protected. The zombie that comes for his cage is his
## (Zombie.reserved_for): friends' hits pass through it, the relief patrols leave it out of their sight, a human's hit
## counts (the clean rule: then another comes through the coal window for him, JakubCompanion.lost_rule). The live
## proof, twenty seeded breakouts with a patrol at the cage: smoke_u28_jakub_breakouts.

const JAKUB_PID: int = 9


func test_whose_hits_count_on_his_zombie() -> void:
	var humans: Array = [1, 2]
	var bots: Array = [2]
	assert_true(Zombie.reserved_hit_counts(JAKUB_PID, JAKUB_PID, humans, bots), "his own shovel")
	assert_true(Zombie.reserved_hit_counts(JAKUB_PID, 1, humans, bots), "a human player's shot (the clean rule)")
	assert_false(Zombie.reserved_hit_counts(JAKUB_PID, 2, humans, bots), "a squad bot's: it passes")
	assert_false(Zombie.reserved_hit_counts(JAKUB_PID, 0, humans, bots), "a relief soldier's, the tank's, a trap's, fire nobody human set (by 0)")
	assert_false(Zombie.reserved_hit_counts(JAKUB_PID, 12, humans, bots), "a companion's (no player id)")


func test_a_friends_hit_passes_and_is_counted() -> void:
	var z: Zombie = autofree(Zombie.new())
	var jakub: Player = autofree(Player.new())
	jakub.player_id = JAKUB_PID
	z.reserved_for = jakub
	assert_true(z.is_reserved())
	assert_false(z.take_damage(9999.0, &"head", &"kar98k", 0, &"bullet"), "a patrol's bullet does nothing")
	assert_false(z.take_damage(9999.0, &"torso", &"molotov", 0, &"fire"), "nor the fire")
	assert_eq(z.held_hits, 2, "both held")
	z.reserved_for = null
	assert_false(z.is_reserved(), "released when his moment ends")


func test_the_patrols_do_not_see_his_zombie() -> void:
	var a: Zombie = autofree(Zombie.new())
	var b: Zombie = autofree(Zombie.new())
	var all: Array[Zombie] = [a, b]
	assert_same(ReliefSquad.without_reserved(all), all, "nobody reserved: the director's own list, no copy")
	var jakub: Player = autofree(Player.new())
	b.reserved_for = jakub
	var seen: Array[Zombie] = ReliefSquad.without_reserved(all)
	assert_eq(seen.size(), 1)
	assert_true(seen.has(a) and not seen.has(b), "his zombie is left out")
	assert_eq(all.size(), 2, "the director's list is not changed")


func test_lost_before_his_shovel_another_comes() -> void:
	assert_eq(JakubCompanion.lost_rule(0, 3), "replace")
	assert_eq(JakubCompanion.lost_rule(2, 3), "replace")
	assert_eq(JakubCompanion.lost_rule(3, 3), "give_up", "after three the hinge gives to his shoulder, as before")
	var b: Dictionary = JakubCompanion.cfg().get("breakout", {})
	assert_eq(int(b.get("replace_max", 0)), 3)
	assert_almost_eq(float(b.get("replace_delay_s", 0.0)), 2.0, 0.001)


## smoke_jakub's tonic errand pins a deal with every machine shut away in the Helvetia cellar (PerkLayout.seed_where,
## which reads the spots off the packed scene). Only perk spots count: Map 0's Ho 229 part stands carry a spot_id too.
func test_the_pinned_deal_reads_only_perk_spots() -> void:
	var rows: Array = PerkLayout.scene_spot_rows("res://gravelight/maps/map00_crossroads/map00.tscn")
	assert_gt(rows.size(), 10)
	for r: Dictionary in rows:
		assert_false(str(r["id"]).begins_with("af_ho_"), "%s is a perk spot" % r["id"])
		assert_ne(str(r["zone"]), "", "%s has its zone" % r["id"])


func test_jakub_can_pin_a_closed_cellar_deal_with_the_runtime_chapel() -> void:
	var seed_value := PerkLayout.seed_where("res://gravelight/maps/map00_crossroads/map00.tscn",
		func(zones: Dictionary, deal: Dictionary) -> bool:
			var z := zones.values()
			return deal.get("mole_rat_rum") == "chapel" and zones.get("mole_rat_rum") == "GALLERIES" \
				and z.has("CELLAR") and not z.has("TAPROOM") and not z.has("OLD_CELLAR"))
	assert_gte(seed_value, 0, "missing fixture seeds silently fall back to the random match deal")
