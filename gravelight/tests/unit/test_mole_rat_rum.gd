extends GutTest
## T-418 (Claude Zombies UPDATE 36 §5; the owner: "maybe even add a perk called Mole Rat"): Mole Rat Rum. The row and
## its kit (cap, cabinet model, sounds, lore), each tier's effects through PerkManager, crawl speed below ground only,
## blast walls one-shot at II, dig spots shut without the perk and their reward table, Burrow only in the Deep and
## only at IV, and the pin to the Smugglers' Chapel.

const PID: int = 1
const ID: StringName = &"mole_rat_rum"
const Wall := preload("res://gravelight/world/blast_wall.gd")
const Dig := preload("res://gravelight/world/dig_spot.gd")


func before_each() -> void:
	GameState.player_ids = [PID]
	GameState.power_on = true
	RoundManager.current_round = 20
	PerkManager.reset_match()
	PerkManager.meta_gate_override = 0


func after_each() -> void:
	PerkManager.meta_gate_override = -1
	PerkManager.reset_match()
	GameState.power_on = false
	RoundManager.current_round = 0
	GameState.phase = GameState.Phase.MENU


func _hold(tier: int) -> void:
	if not PerkManager.has_perk(PID, ID):
		PerkManager.grant(PID, ID)
	if tier > 1:
		PerkManager.set_tier(PID, ID, tier)


func test_the_row_and_its_kit() -> void:
	var row: Dictionary = GLData.table("perks")["perks"].get(String(ID), {})
	assert_false(row.is_empty(), "perks.json has the row")
	assert_eq(str(row.get("name")), "Mole Rat Rum")
	assert_true(bool(row.get("needs_power", false)))
	for t: String in ["2", "3", "4"]:
		assert_true((row["tiers"] as Dictionary).has(t), "tier %s" % t)
	var iv: int = int(row["tiers"]["4"]["cost"])
	assert_between(iv, 12000, 15000, "tier IV is priced as a perma tier")
	assert_true(ResourceLoader.exists("res://assets/ours/world/perk_mole_rat_rum/model.glb"), "the cabinet model")
	assert_true(FileAccess.file_exists("res://assets/ours/world/perk_mole_rat_rum/LICENSE.txt"), "its licence")
	var sounds: Dictionary = GLData.load_json("res://data/gravelight/audio.json")["sounds"]
	assert_true(sounds.has("jingle_mole_rat_rum") and sounds.has("perk_hum_mole_rat_rum"), "jingle and hum")
	var lore: Dictionary = GLData.load_json("res://data/gravelight/perk_lore.json")["perks"]
	assert_eq(str(lore.get(String(ID), {}).get("plan_name", "")), "SOFT GROUND", "the fine print")
	assert_true(PerkCap.GLYPHS.has(String(ID)), "its cap glyph")
	var rules: Dictionary = GLData.load_json(PerkShuffle.RULES_PATH)
	assert_eq(str(rules["fixed"].get(String(ID), "")), "PerkSpot_Chapel", "pinned to the chapel")
	assert_true((rules["maps"]["map00"]["perks"] as Array).has(String(ID)), "in Map 0's list")


func test_each_tier_adds_what_it_says() -> void:
	assert_eq(float(PerkManager.stat(PID, "crawl_speed_mult", 1.0)), 1.0, "nothing without it")
	_hold(1)
	assert_eq(float(PerkManager.stat(PID, "crawl_speed_mult", 1.0)), 1.5)
	assert_true(bool(PerkManager.stat(PID, "dust_guard", false)))
	assert_true(bool(PerkManager.stat(PID, "dig", false)))
	assert_false(bool(PerkManager.stat(PID, "one_frag", false)), "I does not one-shot walls")
	_hold(2)
	assert_true(bool(PerkManager.stat(PID, "one_frag", false)))
	assert_eq(float(PerkManager.stat(PID, "crack_m", 0.0)), 12.0)
	assert_eq(float(PerkManager.stat(PID, "tremor_m", 0.0)), 6.0)
	_hold(3)
	assert_eq(float(PerkManager.stat(PID, "grab_break_mult", 1.0)), 0.5)
	assert_true(bool(PerkManager.stat(PID, "dig_pistol", false)))
	assert_false(bool(PerkManager.stat(PID, "burrow", false)), "Burrow is IV")
	_hold(4)
	assert_true(bool(PerkManager.stat(PID, "burrow", false)))
	assert_true(bool(PerkManager.stat(PID, "dig", false)), "a tier keeps the ones below")


func test_one_frag_opens_any_wall_at_ii() -> void:
	for s: Dictionary in GLData.load_json("res://data/gravelight/map00.json").blast_walls:
		assert_gt(Wall.remaining(s, float(s.hp), "frag", 300.0, false), 0.0, "%s: one frag is not enough without II" % s.id)
		assert_eq(Wall.remaining(s, float(s.hp), "frag", 300.0, true), 0.0, "%s: one frag with II" % s.id)
		assert_eq(Wall.remaining(s, float(s.hp), "knife", 99999.0, true), float(s.hp), "%s: never a knife" % s.id)


func test_crawl_speed_only_below_ground() -> void:
	var deep: Node3D = (load("res://gravelight/world/inn_deep.gd") as GDScript).new()   # (not in the tree: no map)
	deep.ground = GLData.load_json("res://data/gravelight/map00.json")["deep_ground"]
	var p: Player = Player.new()
	p.player_id = PID
	add_child_autofree(p)
	p.global_position = Vector3(2, -10, 10)   # the Crawl
	p.crouching = true
	assert_eq(deep.speed_mult(p), 1.0, "nothing without it")
	_hold(1)
	assert_eq(deep.speed_mult(p), 1.5, "a crouch below ground")
	p.crouching = false
	assert_eq(deep.speed_mult(p), 1.0, "not on your feet")
	p.prone = true
	p.global_position = Vector3(2, 0, 10)
	assert_eq(deep.speed_mult(p), 1.0, "not on the surface")
	p.prone = false
	p.global_position = Vector3(10, -10, 18)   # the cistern
	assert_almost_eq(deep.speed_mult(p), float(deep.ground["wade_mult"]), 0.001, "wading slows, the perk or not")
	deep.free()


func test_dig_spots_stay_shut_without_the_perk() -> void:
	var p: Player = Player.new()
	p.player_id = PID
	add_child_autofree(p)
	var spot: Interactable = Dig.new()
	spot.cfg = GLData.load_json("res://data/gravelight/map00.json")["dig"]
	add_child_autofree(spot)
	GameState.set_flag(spot.flag(), false)
	assert_false(spot.can_interact(p), "no perk, no digging")
	assert_string_contains(spot.get_prompt(p), "Mole Rat")
	_hold(1)
	assert_true(spot.can_interact(p), "the holder can dig")
	GameState.set_flag(spot.flag())
	assert_false(spot.can_interact(p), "a dug pile is dug")
	GameState.set_flag(spot.flag(), false)


func test_the_dig_table() -> void:
	var p: Player = Player.new()
	p.player_id = PID
	add_child_autofree(p)
	var spot: Interactable = Dig.new()
	spot.cfg = GLData.load_json("res://data/gravelight/map00.json")["dig"]
	add_child_autofree(spot)
	_hold(1)
	var seen: Dictionary = {}
	for i: int in 100:
		seen[spot.roll(p, float(i) / 100.0)] = true
	assert_eq(seen.keys().size(), 4, "scrip, ammo, grenade and a power-up all come up: %s" % str(seen.keys()))
	assert_false(seen.has("webley"), "no revolver before Tunnel Rat")
	_hold(3)
	assert_eq(spot.roll(p, 0.01), "webley", "Tunnel Rat: the tunnel rat's revolver")
	assert_ne(spot.roll(p, 0.99), "webley")


func test_burrow_needs_iv_and_the_deep() -> void:
	var deep: Node3D = (load("res://gravelight/world/inn_deep.gd") as GDScript).new()   # (not in the tree: no map)
	var p: Player = Player.new()
	p.player_id = PID
	add_child_autofree(p)
	p.global_position = Vector3(0, -10, 0)
	_hold(3)
	assert_false(deep.burrow(p), "not before IV")
	_hold(4)
	p.global_position = Vector3(0, 0, 0)
	assert_false(deep.burrow(p), "not on the surface")
	deep.free()
