extends GutTest
## T-382 (UPDATE 28, the owner: "no standing under a tonic machine on another floor; reliable use of the
## workbench"): the arrival rule for every shop (its use box within reach of the feet: the same floor), the give-up
## memory with its reason, and the Armorer's Bench numbers (BotEconomy.bench_keep, the bank's buffer). The walks on
## the real maps are smoke_shop_floors (Map 0) and tools probe_shop_floors (every map).

var eco: Dictionary = {}


func before_all() -> void:
	eco = BotAIData.table("economy")


# ---------------------------------------------------------------- the same floor

func test_the_use_box_must_be_on_the_feet_floor() -> void:
	var c: Dictionary = eco["shop_reach"]
	var lo: float = float(c["use_dy_min"])
	var hi: float = float(c["use_dy_max"])
	# the use boxes of the game's shops sit 0.5 (an ammo box) to 1.5 m (a wall-buy's board) over their floor
	for h: float in [0.5, 0.55, 0.9, 1.0, 1.5]:
		assert_true(BotBrain.use_dy_ok(10.0 + h, 10.0, lo, hi), "a use box %.2f m over the feet is in reach" % h)
	# a storey is about 3 m on every map (the Inn's taproom to its guest floor, the cellars below)
	assert_false(BotBrain.use_dy_ok(13.0 + 1.0, 10.0, lo, hi), "a tonic machine on the floor above: not from here")
	assert_false(BotBrain.use_dy_ok(7.0 + 1.0, 10.0, lo, hi), "a machine in the cellar under the feet: not from here")
	assert_false(BotBrain.use_dy_ok(7.0 + 1.5, 10.0, lo, hi), "a wall-buy's board on the floor below: not from here")
	assert_lt(hi - lo, 3.4, "the window is narrower than a storey plus a use box")


func test_the_use_point_is_the_use_box() -> void:
	var it: Interactable = Interactable.new()
	it.interact_offset = Vector3(0.0, 1.0, -0.6)
	it.position = Vector3(2.0, 3.0, 4.0)
	it.rotation.y = PI
	add_child_autofree(it)
	var up: Vector3 = BotBrain.use_point(it)
	assert_almost_eq(up, Vector3(2.0, 4.0, 4.6), Vector3(0.001, 0.001, 0.001), "the box's centre in the world (turned with the thing)")
	var n: Node3D = Node3D.new()
	n.position = Vector3(1.0, 2.0, 3.0)
	add_child_autofree(n)
	assert_eq(BotBrain.use_point(n), Vector3(1.0, 2.0, 3.0), "anything else: its origin")


# ---------------------------------------------------------------- giving up, and saying why

func test_a_shop_it_could_not_reach_is_left_for_a_while() -> void:
	var squad: BotSquad = BotSquad.new()
	var b: BotBrain = BotBrain.new()
	b.squad = squad
	var shop: Node3D = Node3D.new()
	add_child_autofree(shop)
	squad._t = 100.0
	assert_false(b.shop_skipped(shop), "nothing given up yet")
	b.give_up_shop(shop, "drink Ironhide Stout (2500 Scrip)", "no way there")
	assert_true(b.shop_skipped(shop), "given up: the errand list leaves it out")
	assert_string_contains(b.give_up_note(), "no way there", "the plan line says why")
	assert_string_contains(b.give_up_note(), "Ironhide", "and what")
	squad._t = 100.0 + float(eco["shop_reach"]["give_up_s"]) + 0.1
	assert_false(b.shop_skipped(shop), "after give_up_s it is tried again")
	assert_eq(b.give_up_note(), "", "and the plan line is clear")
	b.free()
	squad.free()


# ---------------------------------------------------------------- the Armorer's Bench

func test_a_first_part_does_not_wait_on_the_crucible_saving() -> void:
	var bc: Dictionary = eco["bench"]
	var keep: int = int(bc["keep_scrip"])
	# a bot with a taught Thompson: reserve = Second Wind 1,500 + a taught gun's box 2,500; saving 10,000 for the third teaching
	assert_eq(BotEconomy.bench_keep(bc, 4000, 10000, true), 4000 + keep, "the gun's first part: reserve + keep only")
	assert_eq(BotEconomy.bench_keep(bc, 4000, 10000, false), 4000 + keep + 10000, "a second part waits for the teaching")
	assert_eq(BotEconomy.bench_keep(bc, 1750, 0, false), 1750 + keep, "nothing saved for: reserve + keep")
	# smoke_bots_shop_m0's bots after their teachings: 8,500 in hand (saving for III), 5,000 (done) -> an SMG part (600 .. 1,250)
	assert_true(8500 - BotEconomy.bench_keep(bc, 4000, 10000, true) >= 1250, "8,500 in hand while saving: an extended mag")
	assert_true(5000 - BotEconomy.bench_keep(bc, 4000, 0, true) >= 0, "5,000 in hand: the reserve is still kept")
	assert_lte(keep, 1000, "the keep is small: the reserve already holds a revive tonic and a box")


func test_parts_fitted_counts_the_rows() -> void:
	var rows: Array = [
		{"slot": "sights", "option": "radium", "installed": true, "price": 600},
		{"slot": "sights", "option": "aperture", "installed": false, "price": 750},
		{"slot": "mag", "option": "extended", "installed": false, "price": 1250},
	]
	assert_eq(BotEconomy.parts_fitted(rows), 1)
	assert_eq(BotEconomy.parts_fitted([]), 0)
	rows[0]["installed"] = false
	assert_eq(BotEconomy.parts_fitted(rows), 0, "no part yet: the first is the one that skips the saving")


func test_the_data() -> void:
	var c: Dictionary = eco["shop_reach"]
	for k: String in ["use_dy_min", "use_dy_max", "stand_max_flat_m", "sight_height_m", "sight_slack_m", "ring_m", "snap_drops_m", "reach_tries", "wrong_floor_s", "give_up_s"]:
		assert_true(c.has(k), "shop_reach.%s" % k)
	assert_lt(float(c["use_dy_min"]), 0.5, "an ammo box's box (0.5 m up) is in reach")
	assert_gt(float(c["use_dy_max"]), 1.5, "a wall-buy's board (1.5 m up) is in reach")
	assert_gt(float(c["give_up_s"]), 10.0, "a give-up lasts more than a few thinks")
	assert_true(bool(eco["bench"]["first_part_skips_reteach_save"]))
	assert_true(bool(eco["bench"]["first_part_before_reteach"]), "a taught gun's first part comes before its next teaching")


# ---------------------------------------------------------------- the power-up nobody can take (the round-8 stall)

func test_a_powerup_whose_pickup_was_never_found_leaves_the_board() -> void:
	var bb: BotBlackboard = BotBlackboard.new()
	bb.add_powerup(null, &"resupply", Vector3(9.3, 0.3, 6.8), 100.0)
	bb.prune_powerups(100.0 + 30.0)
	assert_eq(bb.powerups.size(), 1, "within a pickup's lifetime it may still be there")
	bb.prune_powerups(100.0 + BotBlackboard.powerup_max_age() + 0.1)
	assert_eq(bb.powerups.size(), 0, "past the longest lifetime it cannot be: off the board")
	bb.add_powerup(null, &"resupply", Vector3(1, 0, 1), 0.0)
	bb.prune_powerups()
	assert_eq(bb.powerups.size(), 1, "a prune with no clock keeps the old behaviour")
	assert_gt(BotBlackboard.powerup_max_age(), 60.0, "longer than a milestone drop lasts")


func test_the_empty_spot_numbers() -> void:
	var pc: Dictionary = BotAIData.combat("powerups")
	assert_lt(float(pc["empty_spot_m"]), float(GLData.table("powerups")["pickup_radius"]), "on the spot means inside the pickup's touch radius")
	assert_gt(float(pc["empty_spot_s"]), 0.0)
