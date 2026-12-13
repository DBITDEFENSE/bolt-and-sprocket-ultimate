extends GutTest
## T-412 (the owner, 2026-12-10: "add a new Melee type perk that makes melees more effective and have more effects as
## tiers go up"): Cutthroat Kirsch (perks.json "cutthroat_kirsch", Cutthroat, gravelight/player/cutthroat.gd). The row
## and its kit (cap, cabinet, sounds, lore, descs), each tier's effects through PerkManager, the knife hooks (damage,
## swing, lunge, cleave, execute, the kill's heal and boost, the bleed, the terror stagger, the shove's knockdown), and
## the pin to the church (PerkSpot_Church) with and without that spot in the map.

const PID: int = 1
const OTHER: int = 2
const ID: StringName = &"cutthroat_kirsch"

var _gore0: String
var _host: Node3D
var _sp: ZombieSpawn


func before_each() -> void:
	GameState.player_ids = [PID, OTHER]
	GameState.power_on = true
	RoundManager.current_round = 20
	PerkManager.reset_match()
	PerkManager.meta_gate_override = 0
	_gore0 = str(GLSettings.values.get("gore", "full"))
	GLSettings.values["gore"] = "full"
	_host = Node3D.new()
	add_child_autofree(_host)
	_sp = ZombieSpawn.new()
	_host.add_child(_sp)


func after_each() -> void:
	GLSettings.values["gore"] = _gore0
	PerkManager.meta_gate_override = -1
	PerkManager.reset_match()
	GameState.power_on = false
	RoundManager.current_round = 0
	GameState.phase = GameState.Phase.MENU


func _hold(tier: int, pid: int = PID) -> void:
	if not PerkManager.has_perk(pid, ID):
		PerkManager.grant(pid, ID)
	if tier > 1:
		PerkManager.set_tier(pid, ID, tier)


func _zombie(at: Vector3 = Vector3.ZERO, health: float = 1000.0) -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	_sp.global_position = at
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": health, "variant": "soldier"}, _sp, null)
	z.global_position = at
	z.state = Zombie.State.CHASE
	return z


func _player(pid: int = PID) -> Player:
	var p: Player = Player.new()
	p.player_id = pid
	add_child_autofree(p)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	p.is_local = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return p


# ---------------------------------------------------------------- the row and its kit

func test_the_row_and_its_kit() -> void:
	var p: Dictionary = GLData.table("perks")["perks"][String(ID)]
	assert_eq(str(p["name"]), "Cutthroat Kirsch")
	assert_eq(int(p["cost"]), 2500)
	assert_true(bool(p.get("needs_power", false)), "needs the power like the other tonics")
	assert_eq(str(p["shape"]), "reliquary")
	var tiers: Dictionary = p["tiers"]
	assert_eq(int(tiers["2"]["cost"]), 3500)
	assert_eq(int(tiers["3"]["cost"]), 7000)
	assert_eq(int(tiers["4"]["cost"]), 13000)
	for t: String in ["2", "3", "4"]:
		assert_gt(str(tiers[t].get("desc", "")).length(), 20, "tier %s has its pause-menu line" % t)
		assert_ne(str(tiers[t].get("name", "")), "", "tier %s is named" % t)
	assert_true(PerkCap.has_glyph(ID), "the cap draws a glyph")
	assert_true(PerkCap.ENAMEL.has(String(ID)), "and has its own enamel")
	assert_gt(PauseMenu.perk_desc(ID).length(), 20)
	assert_true(AudioDirector.has_sound("perk_hum_cutthroat_kirsch") and AudioDirector.has_sound("jingle_cutthroat_kirsch"), "the hum and the jingle")
	assert_true(GLVO.PERK_TOKENS.has(ID), "a voice token")
	assert_true(ProfileSave.CABINET_PERKS.has(String(ID)), "the Archive files its panel")
	var eco: Dictionary = BotAIData.table("economy")
	assert_true((eco["perk_plan"] as Array).has(String(ID)) and (eco["perk_upgrades"]["plan"] as Array).has(String(ID)), "the bots know it")


func test_the_cabinet() -> void:
	var fp: Vector3 = PerkMachine._shape_footprint("reliquary")
	assert_eq(fp, Vector3(0.9, 2.3, 0.65))
	assert_lte(fp.x, 1.7, "fits a perk spot (the widest machine's 1.7 m)")
	assert_lte(fp.z, PerkSpot.DEPTH)
	var lay: Dictionary = InteractableArt.perk_layout("reliquary", fp)
	for k: String in ["sign", "win", "lamp", "price", "hatch", "slot"]:
		assert_true(lay.has(k), "the layout places %s" % k)
	assert_lt((lay["lamp"] as Vector3).y, fp.y + 0.2, "the lamp on the finial, not far over the top")
	GameState.power_on = false
	var m: PerkMachine = PerkMachine.new()
	m.perk_id = ID
	add_child_autofree(m)
	await get_tree().process_frame
	var art: Node3D = m.get_node_or_null("Greybox") as Node3D
	if art == null:
		art = m
	assert_gt(art.find_children("*", "MeshInstance3D", true, false).size(), 0, "the cabinet is drawn")


func test_the_lore() -> void:
	var lore: Dictionary = GLData.load_json("res://data/gravelight/perk_lore.json")["perks"]
	assert_true(lore.has(String(ID)))
	var r: Dictionary = lore[String(ID)]
	assert_true(str(r["plan_id"]).begins_with("DMS-VP-"))
	assert_gt((r["panel"] as Array).size(), 5)
	assert_ne(str(r["human"]), "")
	assert_ne(MachineLore.plate(&"map00_crossroads", "perk.cutthroat_kirsch"), "", "a maker's plate on Map 0")
	assert_ne(MachineLore.plate(&"map00_crossroads", "chalk.bowie"), "", "the Bowie's chalk line")


# ---------------------------------------------------------------- the tiers

func test_nobody_without_it() -> void:
	assert_almost_eq(Cutthroat.damage_mult(PID), 1.0, 0.0001)
	assert_almost_eq(Cutthroat.swing_mult(PID), 1.0, 0.0001)
	assert_almost_eq(Cutthroat.lunge_range_mult(PID), 1.0, 0.0001)
	assert_eq(Cutthroat.extra_targets(PID), 0)
	assert_almost_eq(Cutthroat.execute_frac(PID), 0.0, 0.0001)
	assert_false(Cutthroat.shove_knockdown(PID))
	_hold(4)
	assert_almost_eq(Cutthroat.damage_mult(OTHER), 1.0, 0.0001, "another player's knife is not touched")
	assert_almost_eq(Cutthroat.damage_mult(0), 1.0, 0.0001, "nobody's")


func test_base_tier() -> void:
	_hold(1)
	assert_almost_eq(Cutthroat.damage_mult(PID), 1.5, 0.0001, "half again as deep")
	assert_almost_eq(Cutthroat.swing_mult(PID), 0.8, 0.0001, "a fifth quicker")
	assert_almost_eq(Cutthroat.lunge_range_mult(PID), 1.15, 0.0001)
	assert_almost_eq(Cutthroat.lunge_distance_mult(PID), 1.2, 0.0001)
	assert_eq(Cutthroat.extra_targets(PID), 0)
	assert_almost_eq(float(PerkManager.stat(PID, "knife_kill_heal", 0.0)), 0.0, 0.0001, "no heal yet")


func test_tier_two_bloodletting() -> void:
	_hold(2)
	assert_almost_eq(Cutthroat.damage_mult(PID), 1.6, 0.0001)
	assert_almost_eq(float(PerkManager.stat(PID, "knife_kill_heal", 0.0)), 25.0, 0.0001)
	assert_almost_eq(float(PerkManager.stat(PID, "bleed_frac", 0.0)), 0.08, 0.0001)
	assert_almost_eq(Cutthroat.swing_mult(PID), 0.8, 0.0001, "keeps the base's swing")
	assert_eq(Cutthroat.extra_targets(PID), 0, "no cleave yet")


func test_tier_three_two_throats() -> void:
	_hold(3)
	assert_almost_eq(Cutthroat.damage_mult(PID), 1.75, 0.0001)
	assert_almost_eq(Cutthroat.swing_mult(PID), 0.75, 0.0001)
	assert_eq(Cutthroat.extra_targets(PID), 1, "the cleave")
	assert_true(Cutthroat.shove_knockdown(PID), "the shove knocks down")
	assert_almost_eq(float(PerkManager.stat(PID, "knife_kill_heal", 0.0)), 25.0, 0.0001, "keeps II")
	assert_almost_eq(Cutthroat.execute_frac(PID), 0.0, 0.0001, "no execute yet")


func test_tier_four_last_rites() -> void:
	_hold(4)
	assert_almost_eq(Cutthroat.damage_mult(PID), 2.0, 0.0001)
	assert_almost_eq(Cutthroat.execute_frac(PID), 0.25, 0.0001)
	assert_almost_eq(float(PerkManager.stat(PID, "takedown_time_mult", 1.0)), 0.8, 0.0001, "quicker takedowns (takedowns.json perk_hooks)")
	assert_eq(str(Takedowns.sec("perk_hooks").get("time_mult_stat", "")), "takedown_time_mult", "the hook the takedowns read")
	assert_almost_eq(float(PerkManager.stat(PID, "terror_radius_m", 0.0)), 4.0, 0.0001)
	assert_eq(Cutthroat.extra_targets(PID), 1, "keeps III")
	assert_eq(int(GLData.table("perks").get("upgrades", {}).get("permanent_tier", 4)), 4, "IV is the permanent tier")


# ---------------------------------------------------------------- the knife hooks

func test_execute_rule() -> void:
	assert_true(Cutthroat.executes(240.0, 1000.0, 0.25, false), "under a quarter")
	assert_true(Cutthroat.executes(250.0, 1000.0, 0.25, false), "at a quarter")
	assert_false(Cutthroat.executes(260.0, 1000.0, 0.25, false), "over")
	assert_false(Cutthroat.executes(10.0, 1000.0, 0.25, true), "never a boss")
	assert_false(Cutthroat.executes(10.0, 1000.0, 0.0, false), "not without the tier")
	var z: Zombie = _zombie(Vector3(0, 0, -1.5), 1000.0)
	z.hp = 200.0
	assert_almost_eq(Cutthroat.strike_damage(PID, 150.0, z), 150.0, 0.001, "no tonic: the knife's own")
	_hold(4)
	assert_gt(Cutthroat.strike_damage(PID, 150.0, z), z.hp, "Last Rites finishes it")
	z.hp = 900.0
	assert_almost_eq(Cutthroat.strike_damage(PID, 150.0, z), 300.0, 0.001, "a healthy one takes x2")


func test_a_knife_kill_heals_and_boosts() -> void:
	_hold(2)
	var p: Player = _player()
	p.hp = 50.0
	var z: Zombie = _zombie(Vector3(0, 0, -1.5))
	Cutthroat.on_hit(p, z, true, &"trench_knife")
	assert_almost_eq(p.hp, minf(p.max_hp, 75.0), 0.001, "25 back")
	assert_gt(float(PerkManager.stat(PID, "move_speed_mult", 1.0)), 1.0, "the short run of speed")
	var q: Player = _player(OTHER)
	q.hp = 50.0
	Cutthroat.on_hit(q, z, true, &"trench_knife")
	assert_almost_eq(q.hp, 50.0, 0.001, "nothing without the tonic")


func test_a_cut_bleeds_and_the_ticks_pay_nothing() -> void:
	_hold(2)
	var p: Player = _player()
	var z: Zombie = _zombie(Vector3(0, 0, -1.5), 1000.0)
	Economy.reset(GameState.player_ids)
	var scrip0: int = Economy.get_scrip(PID)
	Cutthroat.on_hit(p, z, false, &"trench_knife")
	assert_true(Cutthroat.bleeding(z), "it bleeds")
	var hp0: float = z.hp
	for i: int in 8:
		Cutthroat.tick(0.5)
	assert_almost_eq(hp0 - z.hp, z.max_hp * 0.08 * 3.0, 1.0, "8 %% of its health a second for 3 s (%.1f)" % (hp0 - z.hp))
	assert_false(Cutthroat.bleeding(z), "and it stops")
	assert_eq(Economy.get_scrip(PID), scrip0, "a bleed's ticks pay no Scrip")
	var z2: Zombie = _zombie(Vector3(2, 0, -1.5), 1000.0)
	Cutthroat.on_hit(p, z2, false, &"bowie")
	var hp1: float = z2.hp
	for i2: int in 8:
		Cutthroat.tick(0.5)
	assert_almost_eq(hp1 - z2.hp, z2.max_hp * 0.08 * 1.5 * 3.0, 1.0, "the Bowie's cut bleeds half again as much")


func test_the_terror_staggers_the_ordinary_dead_near_it() -> void:
	var near: Zombie = _zombie(Vector3(2, 0, 0))
	var far: Zombie = _zombie(Vector3(9, 0, 0))
	assert_eq(Cutthroat.terror(PID, Vector3.ZERO, null, [near, far]), 0, "nothing below tier IV")
	_hold(4)
	assert_eq(Cutthroat.terror(PID, Vector3.ZERO, null, [near, far]), 1, "only the one within 4 m")
	assert_eq(near.state, Zombie.State.STAGGER)
	assert_ne(far.state, Zombie.State.STAGGER)


func test_the_shove_knocks_down_at_tier_three() -> void:
	var p: Player = _player()
	var z: Zombie = _zombie(Vector3(0, 0, -1.2))
	await get_tree().physics_frame
	z.shove(p, Vector3(0, 0, -1), 1.0, 0.6, 0.0)
	assert_false(z._sp_knock.is_finite(), "no tonic: a plain shove")
	_hold(3)
	var z2: Zombie = _zombie(Vector3(3, 0, -1.2))
	await get_tree().physics_frame
	z2.shove(p, Vector3(0, 0, -1), 1.0, 0.6, 0.0)
	assert_true(z2._sp_knock.is_finite(), "Two Throats: the push will end on the floor")
	for i: int in 60:
		if z2._sp_total <= 0.0:
			break   # (the push is over: the body's own tick stops calling it then)
		z2._update_shove_push(1.0 / 60.0)
	assert_eq(z2.state, Zombie.State.KNOCKDOWN, "on the floor when the push ends")
	var z3: Zombie = _zombie(Vector3(6, 0, -1.2))
	await get_tree().physics_frame
	z3.shove(p, Vector3(0, 0, -1), 1.0, 0.6, 0.0, &"dive")
	assert_false(z3._sp_knock.is_finite(), "a dive is not a shove")


func test_a_bleed_tick_opens_no_wound_and_does_not_flinch() -> void:
	var z: Zombie = _zombie(Vector3(0, 0, -1.5), 1000.0)
	z.take_damage(10.0, &"torso", &"trench_knife", 0, Cutthroat.BLEED_KIND)
	var shown: int = 0
	for d: MeshInstance3D in z._decals:
		if is_instance_valid(d) and d.visible:
			shown += 1
	assert_eq(shown, 0, "no new wound per tick")
	assert_eq(z.state, Zombie.State.CHASE, "no stagger, no flinch state")


# ---------------------------------------------------------------- the pin to the church

func _spots(with_church: bool) -> Array:
	var out: Array = []
	for sp: Array in load("res://gravelight/tools_src/gen_map00.gd").PERK_SPOTS:
		if str(sp[0]).to_lower() == "church":
			continue  # (T-411's real spot: the stand-in below plays it, so both cases run on the same other spots)
		var f: Dictionary = sp[4]
		out.append({"id": str(sp[0]), "zone": str(sp[1]), "outdoor": bool(f.get("outdoor", false)), "start": bool(f.get("start", false)),
			"near": bool(f.get("near", false)), "node": "PerkSpot_" + str(sp[0])})
	# (T-418: the Deep always builds the Smugglers' Chapel's spot on Map 0, where Mole Rat Rum is pinned)
	out.append({"id": "chapel", "zone": "GALLERIES", "outdoor": false, "start": false, "near": false, "node": "PerkSpot_Chapel"})
	if with_church:
		# (the church worker's spot: its node is PerkSpot_Church, whatever its spot id)
		out.append({"id": "church", "zone": "CHURCH", "outdoor": false, "start": false, "near": false, "node": "PerkSpot_Church"})
	return out


func _perks() -> Array:
	var rules: Dictionary = PerkLayout.rules()
	var table: Dictionary = GLData.table("perks")["perks"]
	var out: Array = []
	for id: String in rules["maps"]["map00"]["perks"]:
		out.append({"id": id, "cost": int(table[id]["cost"]), "shape": str(table[id]["shape"])})
	return out


func test_the_pin_is_data() -> void:
	var rules: Dictionary = PerkLayout.rules()
	assert_eq(str(rules["fixed"].get("cutthroat_kirsch", "")), "PerkSpot_Church")
	assert_true((rules["maps"]["map00"]["perks"] as Array).has("cutthroat_kirsch"), "Map 0 deals it")
	assert_eq(PerkShuffle.fixed_spot("PerkSpot_Church", [{"id": "church", "node": "PerkSpot_Church"}]), "church", "by its node name")
	assert_eq(PerkShuffle.fixed_spot("PerkSpot_Church", [{"id": "Church"}]), "Church", "by PerkSpot_ + its id")
	assert_eq(PerkShuffle.fixed_spot("perkspot_church", [{"id": "church"}]), "church", "in any case")
	assert_eq(PerkShuffle.fixed_spot("launch_bunker", [{"id": "launch_bunker"}]), "launch_bunker", "by its id, as Rocket Man's")
	assert_eq(PerkShuffle.fixed_spot("PerkSpot_Church", [{"id": "attic"}]), "", "not there")


func test_with_the_church_it_always_stands_there() -> void:
	var rules: Dictionary = PerkLayout.rules()
	var spots: Array = _spots(true)
	var perks: Array = _perks()
	var free_perks: Array = perks.filter(func(p: Dictionary) -> bool: return str(p["id"]) != "cutthroat_kirsch")
	var free_spots: Array = spots.filter(func(s: Dictionary) -> bool: return str(s["id"]) != "church")
	for seed_v: int in [0, 1, 2, 7, 99, 12345, 4294967295]:
		var deal: Dictionary = PerkShuffle.assign(seed_v, spots, perks, rules)
		assert_eq(str(deal.get("cutthroat_kirsch", "")), "church", "seed %d: in the church" % seed_v)
		assert_eq(deal.size(), perks.size(), "seed %d: every tonic dealt" % seed_v)
		var rest: Dictionary = deal.duplicate()
		rest.erase("cutthroat_kirsch")
		assert_eq(rest, PerkShuffle.assign(seed_v, free_spots, free_perks, rules), "seed %d: the others as without it" % seed_v)
		assert_true(PerkShuffle.valid(deal, spots, perks, rules), "seed %d: valid" % seed_v)


func test_without_the_church_it_joins_the_deal_and_the_others_stay() -> void:
	var rules: Dictionary = PerkLayout.rules()
	var spots: Array = _spots(false)
	var perks: Array = _perks()
	var free_perks: Array = perks.filter(func(p: Dictionary) -> bool: return str(p["id"]) != "cutthroat_kirsch")
	var places: Dictionary = {}
	var lawful: int = 0
	for seed_v: int in range(0, 60):
		var deal: Dictionary = PerkShuffle.assign(seed_v, spots, perks, rules)
		var at: String = str(deal.get("cutthroat_kirsch", ""))
		assert_ne(at, "", "seed %d: still dealt (no church on this map)" % seed_v)
		places[at] = true
		var rest: Dictionary = deal.duplicate()
		rest.erase("cutthroat_kirsch")
		assert_eq(rest, PerkShuffle.assign(seed_v, spots, free_perks, rules), "seed %d: the other thirteen where they were" % seed_v)
		assert_false(rest.values().has(at), "seed %d: on a spot of its own" % seed_v)
		if not PerkShuffle.valid(deal, spots, perks, rules):
			# (the others leave it no spot under the rules on some seeds: an indoor spot outside the start room in a
			# zone under the cap; then the cap and the rules give way rather than leave it out of the map)
			assert_eq(_lawful_spots(rest, spots, perks, rules).size(), 0, "seed %d: relaxed only when no lawful spot was left" % seed_v)
		else:
			lawful += 1
	assert_gt(lawful, 40, "most seeds keep every rule (%d of 60)" % lawful)
	assert_gt(places.size(), 3, "it moves about from seed to seed (%d spots)" % places.size())


## The spots the others left free that would keep every rule for Cutthroat Kirsch.
func _lawful_spots(rest: Dictionary, spots: Array, perks: Array, rules: Dictionary) -> Array:
	var me: Dictionary = {}
	for p: Dictionary in perks:
		if str(p["id"]) == "cutthroat_kirsch":
			me = p
	var zone_n: Dictionary = {}
	var zone_of: Dictionary = {}
	for s: Dictionary in spots:
		zone_of[str(s["id"])] = str(s["zone"])
	for sid: Variant in rest.values():
		zone_n[zone_of[str(sid)]] = int(zone_n.get(zone_of[str(sid)], 0)) + 1
	var out: Array = []
	for s2: Dictionary in spots:
		if not rest.values().has(str(s2["id"])) and int(zone_n.get(str(s2["zone"]), 0)) < int(rules["max_per_zone"]) and PerkShuffle.allowed(me, s2, rules):
			out.append(str(s2["id"]))
	return out


func test_the_layout_builds_a_machine_the_scene_lacks() -> void:
	var map: Node3D = Node3D.new()
	map.set("name", "FakeMap")
	add_child_autofree(map)
	var gp: Node3D = Node3D.new()
	gp.name = "Gameplay"
	map.add_child(gp)
	var s: PerkSpot = PerkSpot.new()
	s.spot_id = &"church"
	s.name = "PerkSpot_Church"
	s.zone_id = &"CHURCH"
	gp.add_child(s)
	var pl: PerkLayout = PerkLayout.new()
	pl._map = map
	map.add_child(pl)
	var m: PerkMachine = pl.spawn_machine(ID)
	assert_not_null(m)
	assert_eq(m.name, "Perk_cutthroat_kirsch", "named as the generator names them (the same path on every peer)")
	assert_eq(m.get_parent(), gp, "beside the map's other gameplay nodes")
	assert_eq(pl.spawn_machine(ID), m, "built once")
	assert_eq(String(s.row()["node"]), "PerkSpot_Church", "the spot's row carries its node name for the pin")
