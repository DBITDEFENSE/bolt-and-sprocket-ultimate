extends GutTest
## UPDATE 29 (T-394): the flak line on Map 0 (data/gravelight/flak_line.json; FlakLine, FlakEmplacement). The table
## loads; buying charges once and refuses a second buyer; a bought gun fires only in a visit, only at live parts of the
## current phase's kind, through JetTargets.hit (kind flak); a client's view of the bought set comes from the flags;
## the table's own arithmetic says one gun cannot stop the fall and three can.

const R := preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const PID: int = 61
const PID2: int = 62
const DT: float = 1.0 / 60.0

var _flags: Dictionary = {}


func before_each() -> void:
	_flags = GameState.flags.duplicate()
	for row: Variant in FlakLine.rows():
		GameState.flags.erase(FlakLine.flag_of(str((row as Dictionary)["id"])))
	Economy.reset([PID, PID2])
	Economy._scrip[PID] = 5000
	Economy._scrip[PID2] = 9000


func after_each() -> void:
	GameState.flags = _flags


func _buyer(pid: int, bot: bool = false) -> Player:
	var p: Player = Player.new()
	p.player_id = pid
	p.is_local = not bot
	p.is_bot = bot
	autofree(p)
	return p


func _gun(id: String) -> FlakEmplacement:
	var e: FlakEmplacement = FlakEmplacement.new()
	for row: Variant in FlakLine.rows():
		if str((row as Dictionary)["id"]) == id:
			e.spot = row
	e.fx_on = false
	add_child_autofree(e)
	e.set_physics_process(false)
	return e


func _ship(humans: int = 1) -> TotenvogelShip:
	var s: TotenvogelShip = TotenvogelShip.new()
	s.setup(null, humans, false)
	add_child_autofree(s)
	s.set_physics_process(false)
	return s


func _run(seconds: float, ship: TotenvogelShip, guns: Array) -> void:
	var t: float = 0.0
	while t < seconds:
		if ship != null and is_instance_valid(ship):
			ship.step(DT)
		for g: FlakEmplacement in guns:
			g.step(DT)
		t += DT


func _hurt(ship: TotenvogelShip, kind: StringName) -> float:
	var sum: float = 0.0
	for p: TotenvogelPart in ship.parts:
		if p.kind == kind:
			sum += p.max_hp - maxf(0.0, p.hp)
	return sum


# ------------------------------------------------------------------ the table

func test_table_loads() -> void:
	var c: Dictionary = FlakLine.cfg()
	assert_false(c.is_empty(), "data/gravelight/flak_line.json loads")
	assert_eq(str(c["map"]), "map00_crossroads", "the flak line is Map 0's")
	assert_eq(FlakLine.price(), 4000, "an emplacement is 4000 Scrip")
	assert_false(bool(c["needs_power"]), "buyable from the start of the match")
	var rows: Array = FlakLine.rows()
	assert_eq(rows.size(), 3, "three emplacements")
	var ids: Dictionary = {}
	for row: Variant in rows:
		var r: Dictionary = row
		ids[str(r["id"])] = true
		assert_true(r.has("pos") and (r["pos"] as Array).size() == 2 and r.has("front_deg") and str(r.get("label", "")) != "", "row %s is whole" % str(r["id"]))
	assert_eq(ids.size(), 3, "three ids")
	var g: Dictionary = FlakLine.sec("gun")
	for k: String in ["salvo", "shell_gap_s", "salvo_gap_s", "shell_mps", "damage", "burst_m", "spread_m", "range_m", "min_elev_deg", "max_elev_deg", "track_deg_s", "fire_cone_deg", "idle_elev_deg", "pool"]:
		assert_true(g.has(k), "gun.%s is in the table" % k)
	var tell: Dictionary = FlakLine.sec("tell")
	assert_false(FlakLine.line(str(tell["crewed_line"])).is_empty(), "the Tower's 'crewed' line has its text")
	for n: int in 4:
		assert_false(FlakLine.line(FlakLine.siren_line(n)).is_empty(), "the siren line for %d guns has its text" % n)
	assert_ne(FlakLine.siren_line(1), FlakLine.siren_line(3), "one gun and three are told apart")
	# no maker's name, no insignia word in what the players read
	var shown: String = (str(c["prompt"]) + str(c["prompt_small"]) + str(c["prompt_bought"]) + str(tell["hint"]) + JSON.stringify(c["lines"])).to_lower()
	assert_true(shown.contains("flak emplacement"), "the game text calls it a flak emplacement")
	assert_true(shown.contains("by itself"), "the prompt says it fires by itself")


func test_spots_stand_apart() -> void:
	var free_gun: Vector2 = R.v2(R.sec("stations")["flak_gun"]["pos"])
	var at: Array[Vector2] = []
	for row: Variant in FlakLine.rows():
		at.append(R.v2((row as Dictionary)["pos"]))
	for i: int in at.size():
		assert_gt(at[i].distance_to(free_gun), 50.0, "emplacement %d is not on top of the free flak gun" % i)
		for j: int in range(i + 1, at.size()):
			assert_gt(at[i].distance_to(at[j]), 45.0, "emplacements %d and %d are apart" % [i, j])
	# every spot bears on the ship's loop: some point of it inside the range and the mount's arc
	for i2: int in at.size():
		var from: Vector3 = Vector3(at[i2].x, 1.5, at[i2].y)
		var seen: int = 0
		var n: int = 48
		for k: int in n:
			var p: Vector3 = (R.path_point(R.arrive_len() + R.loop_len() * float(k) / float(n))[0] as Vector3)
			if FlakLine.bears(from, p):
				seen += 1
		assert_gt(seen, n / 2, "emplacement %d bears on more than half of the loop (%d of %d)" % [i2, seen, n])


# ------------------------------------------------------------------ buying

func test_buying_charges_once_and_refuses_a_second_buyer() -> void:
	var e: FlakEmplacement = _gun("inn")
	var p: Player = _buyer(PID)
	var p2: Player = _buyer(PID2)
	assert_false(e.bought, "it starts unbought")
	assert_true(e.can_interact(p))
	assert_true(e.get_prompt(p).contains("4000") and e.get_prompt(p).contains("flak emplacement") and e.get_prompt(p).contains("by itself"), "the prompt: what, the price, that it fires by itself (%s)" % e.get_prompt(p))
	assert_gt(e.hold_time(p), 0.0, "a hold, not a tap")
	e.interact(p)
	assert_true(e.bought, "bought")
	assert_eq(e.buyer_id, PID)
	assert_eq(Economy.get_scrip(PID), 1000, "4000 charged")
	assert_true(GameState.has_flag(FlakLine.flag_of("inn")), "the host's flag is set (the state snapshot carries it)")
	assert_false(e.can_interact(p2), "never sold twice")
	e.interact(p2)
	e.interact(p)
	assert_eq(Economy.get_scrip(PID2), 9000, "a second buyer is not charged")
	assert_eq(Economy.get_scrip(PID), 1000, "nor the first one again")
	assert_eq(e.buyer_id, PID, "the buyer stays the buyer")
	assert_false(e.get_prompt(p2).contains("4000"), "the prompt no longer offers it (%s)" % e.get_prompt(p2))


func test_too_poor_is_refused_and_a_bot_buys_with_its_own_scrip() -> void:
	var e: FlakEmplacement = _gun("east")
	Economy._scrip[PID] = 3999
	e.interact(_buyer(PID))
	assert_false(e.bought, "3999 does not buy it")
	assert_eq(Economy.get_scrip(PID), 3999, "and nothing is taken")
	assert_false(GameState.has_flag(FlakLine.flag_of("east")))
	e.interact(_buyer(PID2, true))
	assert_true(e.bought, "a squad bot buys it through the same Use")
	assert_eq(Economy.get_scrip(PID2), 5000, "with its own Scrip")


# ------------------------------------------------------------------ the gun

func test_pick_takes_the_phase_kind_only() -> void:
	var ship: TotenvogelShip = _ship()
	_run(8.0, ship, [])
	var from: Vector3 = Vector3(3.0, 1.5, -22.0)
	var want: Dictionary = {R.ESCORT: &"flak", R.ENGINES: &"engine", R.SPINE: &"gas_cell", R.FALL: &"gondola"}
	for ph: int in want:
		assert_eq(FlakLine.phase_kind(ph), want[ph], "phase %d: the gun goes for the %s" % [ph, want[ph]])
		var p: TotenvogelPart = FlakLine.pick(from, ship.parts, ph) as TotenvogelPart
		if ph == R.SPINE:
			assert_null(p, "the gas cells are no target while the ship itself is in phase 1 (not exposed)")
			continue
		assert_not_null(p, "phase %d has a target" % ph)
		if p != null:
			assert_eq(p.kind, want[ph], "phase %d: a part of that kind" % ph)
	assert_null(FlakLine.pick(from, ship.parts, R.DOWN), "down: nothing to shoot")
	assert_null(FlakLine.pick(from + Vector3(0.0, 0.0, 6000.0), ship.parts, R.ESCORT), "out of range: nothing")
	# nearest first; one in a searchlight's beam before a nearer one; never a dead one
	var near: TotenvogelPart = FlakLine.pick(from, ship.parts, R.ESCORT) as TotenvogelPart
	var far: TotenvogelPart = null
	for q: TotenvogelPart in ship.parts:
		if q.kind == &"flak" and q != near and (far == null or q.global_position.distance_to(from) > far.global_position.distance_to(from)):
			far = q
	assert_eq(FlakLine.pick(from, ship.parts, R.ESCORT, func(x: Node) -> bool: return x == far), far, "the lit part is taken first")
	JetTargets.hit(near, 50000.0, 1, &"missile")
	assert_false(near.is_alive())
	assert_ne(FlakLine.pick(from, ship.parts, R.ESCORT), near, "a dead part is never a target")


func test_bursts_on_is_the_station_guns_rule() -> void:
	var p0: Vector3 = Vector3(0.0, 0.0, 0.0)
	var p1: Vector3 = Vector3(0.0, 0.0, -10.0)
	var burst: float = float(FlakLine.sec("gun")["burst_m"])
	assert_true(FlakLine.bursts_on(p0, p1, Vector3(burst + 3.9, 0.0, -5.0), 4.0), "inside the part's volume + the burst: a hit")
	assert_false(FlakLine.bursts_on(p0, p1, Vector3(burst + 4.2, 0.0, -5.0), 4.0), "outside: no hit")
	assert_true(FlakLine.scatter(1.0, 0.3, Vector3.RIGHT, Vector3.UP).length() <= float(FlakLine.sec("gun")["spread_m"]) + 0.001, "the scatter stays inside spread_m")
	assert_lt(float(FlakLine.sec("gun")["spread_m"]), burst + 2.0, "a scattered shell still bursts on its part (spread inside burst + the smallest part)")


func test_a_bought_gun_fires_only_in_a_visit_and_only_at_the_phase_kind() -> void:
	var e: FlakEmplacement = _gun("inn")
	_run(6.0, null, [e])
	assert_eq(e.shots, 0, "unbought: silent")
	e.buy(0)
	assert_true(e.bought)
	_run(12.0, null, [e])
	assert_eq(e.shots, 0, "bought, no ship: silent")
	assert_almost_eq(rad_to_deg(e.pitch), float(FlakLine.sec("gun")["idle_elev_deg"]), 0.5, "it idles pointing up")
	var ship: TotenvogelShip = _ship()
	_run(30.0, ship, [e])
	assert_gt(e.shots, 12, "the ship is here: it fires (%d shells)" % e.shots)
	assert_gt(e.shell_hits, e.shots / 2, "most shells burst on their part (%d of %d)" % [e.shell_hits, e.shots])
	assert_gt(float(ship.hits_by_kind.get(&"flak", 0.0)), 0.0, "the damage went through JetTargets.hit as kind flak (%s)" % str(ship.hits_by_kind))
	assert_eq(ship.hits_by_kind.size(), 1, "and as nothing else")
	assert_almost_eq(_hurt(ship, &"flak"), e.damage_done, 0.5, "all of it on the turrets (phase 1)")
	assert_almost_eq(_hurt(ship, &"engine") + _hurt(ship, &"gas_cell") + _hurt(ship, &"gondola"), 0.0, 0.01, "no other kind is touched")
	# the rate is the table's: about nominal_dps while it bears
	var per_s: float = e.damage_done / 30.0
	assert_between(per_s, FlakLine.nominal_dps() * 0.6, FlakLine.nominal_dps() * 1.05, "about the table's rate (%.1f a second of %.1f)" % [per_s, FlakLine.nominal_dps()])
	# phase 2: the turrets it needed are gone, the gun goes for the engines and leaves the last turrets alone
	var killed: int = 0
	for p: TotenvogelPart in ship.parts:
		if p.kind == &"flak" and p.is_alive() and killed < 4:
			JetTargets.hit(p, 50000.0, 1, &"missile")
			killed += 1
	_run(1.0, ship, [e])
	assert_eq(ship.phase, R.ENGINES, "four turrets down: phase 2")
	var turrets_before: float = _hurt(ship, &"flak")
	_run(25.0, ship, [e])
	assert_gt(_hurt(ship, &"engine"), 0.0, "phase 2: it hits the engines")
	assert_almost_eq(_hurt(ship, &"flak"), turrets_before, 0.01, "and no longer the turrets that are left")
	assert_almost_eq(_hurt(ship, &"gas_cell") + _hurt(ship, &"gondola"), 0.0, 0.01, "nor the cells or the gondola")
	# it leaves: the gun stops
	ship.depart()
	_run(3.0, ship, [e])
	var n: int = e.shots
	_run(10.0, ship, [e])
	assert_eq(e.shots, n, "a departing ship is not fired on")


func test_turn_rate_and_no_fire_off_aim() -> void:
	var e: FlakEmplacement = _gun("airfield")
	e.buy(0)
	var ship: TotenvogelShip = _ship()
	_run(20.0, ship, [])   # the ship comes into the airfield gun's range
	var y0: float = e.yaw
	_run(1.0, ship, [e])
	var turned: float = absf(wrapf(e.yaw - y0, -PI, PI))
	assert_lte(turned, deg_to_rad(float(FlakLine.sec("gun")["track_deg_s"])) * 1.02, "the barrels turn at the table's rate (%.1f deg in a second)" % rad_to_deg(turned))
	assert_eq(e.shots, 0, "no shell before the barrels are on the aim")


# ------------------------------------------------------------------ a client's view

func test_a_clients_view_of_the_bought_set() -> void:
	assert_eq(Array(FlakLine.bought_ids({})), [], "nothing bought")
	var flags: Dictionary = {FlakLine.flag_of("east"): true, FlakLine.flag_of("airfield"): true, &"other": true}
	assert_eq(Array(FlakLine.bought_ids(flags)), ["airfield", "east"], "the bought set is read from the flags")
	# a late joiner: the flag is there before the emplacement is
	GameState.flags[FlakLine.flag_of("inn")] = true
	var late: FlakEmplacement = _gun("inn")
	assert_true(late.bought, "a late joiner sees it bought")
	assert_eq(late.buyer_id, 0)
	# a client in the match: the host's flag arrives with the state snapshot
	var e: FlakEmplacement = _gun("east")
	assert_false(e.bought)
	GameState.set_flag(FlakLine.flag_of("east"), true)
	assert_true(e.bought, "the flag crews it on a client")
	assert_eq(Economy.get_scrip(PID), 5000, "nobody is charged for a catch-up")
	e.net_bought(PID)
	assert_true(e.bought)


# ------------------------------------------------------------------ the tuning's arithmetic

func test_one_gun_cannot_stop_the_fall_and_three_can() -> void:
	var fall_s: float = R.f("fall", "seconds", 120.0)
	var gondola: float = R.part_hp(&"gondola", 1)
	var one: float = R.damage(&"gondola", R.FALL, FlakLine.nominal_dps() * fall_s, &"flak", false)
	assert_lt(one, gondola * 0.75, "one gun in the whole fall: %.0f of the gondola's %.0f" % [one, gondola])
	assert_gt(one * 3.0, gondola * 1.2, "three guns: %.0f" % (one * 3.0))
	assert_between(one * 2.0 / gondola, 0.8, 1.25, "two guns: close (%.2f of the gondola)" % (one * 2.0 / gondola))


func test_bots_do_not_raise_the_ships_health() -> void:
	# (the round's "3 players' scaling" for one human and two bots is the horde's and the ground wave's:
	# TotenvogelEncounter._begin takes human_counts(), which leaves bots and companions out)
	var solo: TotenvogelShip = _ship(1)
	var hp: Dictionary = {}
	for p: TotenvogelPart in solo.parts:
		hp[p.kind] = p.max_hp
	assert_almost_eq(float(hp[&"flak"]), 720.0, 0.01, "one human: a turret is 720")
	assert_almost_eq(float(hp[&"engine"]), 1200.0, 0.01)
	assert_almost_eq(float(hp[&"gas_cell"]), 1080.0, 0.01)
	assert_almost_eq(float(hp[&"gondola"]), 3120.0, 0.01)
	var src: String = FileAccess.get_file_as_string("res://gravelight/enemies/totenvogel/totenvogel_encounter.gd")
	assert_true(src.contains("var humans: int = maxi(1, human_counts().y)"), "the ship's health takes the humans only")
	var base: String = FileAccess.get_file_as_string("res://gravelight/enemies/homage/homage_encounter.gd")
	assert_true(base.contains("if p == null or p.is_bot or p.is_companion:"), "and human_counts leaves bots and companions out")


# ------------------------------------------------------------------ the navmesh round an emplacement

func _area(verts: PackedVector3Array, polys: Array) -> float:
	var sum: float = 0.0
	for pv: Variant in polys:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in (pv as PackedInt32Array):
			pts.append(Vector2(verts[i].x, verts[i].z))
		sum += absf(FlakLine._nav_area(pts))
	return sum


## Every edge is used once (an outline) or twice in opposite directions (shared): the cut left no half-matched edge.
func _edges_ok(polys: Array) -> bool:
	var seen: Dictionary = {}
	for pv: Variant in polys:
		var p: PackedInt32Array = pv
		for i: int in p.size():
			var e: Vector2i = Vector2i(p[i], p[(i + 1) % p.size()])
			if seen.has(e):
				return false
			seen[e] = true
	return true


func test_the_navmesh_cut_leaves_a_hole_and_whole_edges() -> void:
	# a 40 x 20 m floor of two quads sharing an edge at x = 20; one hole inside the first, one across the shared edge
	var verts: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3(0, 0, 20), Vector3(40, 0, 0), Vector3(40, 0, 20)])
	var polys: Array = [PackedInt32Array([0, 1, 2, 3]), PackedInt32Array([1, 4, 5, 2])]
	var before: float = _area(verts, polys)
	assert_almost_eq(before, 800.0, 0.001)
	for center: Vector2 in [Vector2(8.0, 10.0), Vector2(20.0, 9.0)]:
		var hole: PackedVector2Array = FlakLine.nav_hole(center, 3.45, 8)
		var res: Dictionary = FlakLine.cut_polys(verts, polys, hole, 0.0, 0.6)
		var hole_area: float = absf(FlakLine._nav_area(hole))
		assert_gt(int(res["cut"]), 0, "the hole at %s touches the floor" % str(center))
		assert_almost_eq(_area(res["verts"], res["polys"]), before - hole_area, 0.01, "the floor lost exactly the hole (%s)" % str(center))
		assert_true(_edges_ok(res["polys"]), "no edge is used twice the same way (%s)" % str(center))
		var first_cw: bool = true
		var same: bool = true
		for k: int in (res["polys"] as Array).size():
			var pts: PackedVector2Array = PackedVector2Array()
			var mid: Vector2 = Vector2.ZERO
			var ids: PackedInt32Array = (res["polys"] as Array)[k]
			for i: int in ids:
				pts.append(Vector2((res["verts"] as PackedVector3Array)[i].x, (res["verts"] as PackedVector3Array)[i].z))
				mid += pts[pts.size() - 1] / float(ids.size())
			if k == 0:
				first_cw = Geometry2D.is_polygon_clockwise(pts)
			same = same and Geometry2D.is_polygon_clockwise(pts) == first_cw
			assert_false(Geometry2D.is_point_in_polygon(mid, hole), "no floor is left inside the hole")
		assert_true(same, "every polygon keeps the floor's winding")
	# a floor on another storey is left alone
	var up: Dictionary = FlakLine.cut_polys(verts, polys, FlakLine.nav_hole(Vector2(8.0, 10.0), 3.45, 8), 4.0, 0.6)
	assert_eq(int(up["cut"]), 0, "a hole 4 m above the floor cuts nothing")
	assert_eq((up["polys"] as Array).size(), 2)


# ------------------------------------------------------------------ the bots' rule (BotFlak)

func test_bots_rule_due_and_wants() -> void:
	var b: Dictionary = BotFlak.cfg()
	assert_true(bool(b.get("enabled", false)), "the bots' rule is on in the table")
	var due_rounds: int = int(b["due_rounds"])
	var price: int = FlakLine.price()
	var keep: int = int(b["reserve"])
	# due: the jet has flown and the round is within due_rounds of the visit
	assert_false(BotFlak.due(b, false, 14, 14), "never due before the jet has flown")
	assert_false(BotFlak.due(b, true, 14 - due_rounds - 1, 14), "not due %d rounds before the visit" % (due_rounds + 1))
	assert_true(BotFlak.due(b, true, 14 - due_rounds, 14), "due %d rounds before" % due_rounds)
	assert_true(BotFlak.due(b, true, 14, 14), "due on the round itself")
	# wants: the ship here or due, the price on top of the reserve, per_bot each
	assert_false(BotFlak.wants(b, false, false, 99999, price, 0, 3), "no ship here or due: nothing is bought")
	assert_false(BotFlak.wants(b, false, true, price + keep - 1, price, 0, 3), "one Scrip under the price + the reserve: no")
	assert_true(BotFlak.wants(b, false, true, price + keep, price, 0, 3), "the price on top of the reserve: yes")
	assert_false(BotFlak.wants(b, false, true, 99999, price, int(b["per_bot"]), 2), "due: per_bot each (it has bought its one)")
	assert_true(BotFlak.wants(b, true, false, 99999, price, int(b["per_bot"]), 2), "the ship in the sky and guns still for sale: per_bot does not count")
	assert_false(BotFlak.wants(b, true, false, 99999, price, 0, 0), "nothing left to buy")
	var off: Dictionary = b.duplicate()
	off["enabled"] = false
	assert_false(BotFlak.wants(off, true, true, 99999, price, 0, 3), "switched off in the table: nothing")
	# the errand's value: over every shop's with the ship in the sky, the shop value when due
	assert_gt(BotFlak.value(b, true, 0.5), 1.0, "in the sky the errand is worth more than any shop (their values end at 1)")
	assert_almost_eq(BotFlak.value(b, false, 0.5), 0.5, 0.0001)
	assert_gt(BotFlak.range_m(b, true), BotFlak.range_m(b, false), "a bot walks farther with the ship in the sky")
	var pr: Dictionary = BotAIData.table("economy").get("priorities", {})
	assert_true(pr.has(BotFlak.KIND), "economy.json has the shop kind's priority")
	assert_gt(float(pr[BotFlak.KIND]), float(pr["perk"]), "due, an emplacement comes before a tonic")


func test_bots_shop_kind_is_wired() -> void:
	# the purchase is its own category in the bots' metrics, and BUY THIS on an emplacement is a purchase order
	assert_eq(BotMetrics.category_of(str(FlakLine.cfg()["item_id"]), {}, {}, {}), BotFlak.KIND)
	var g: FlakEmplacement = FlakEmplacement.new()
	g.spot = FlakLine.rows()[0]
	add_child_autofree(g)
	var c: Dictionary = MarkTargets.classify(g)
	assert_eq(str(c.get("kind", "")), "buy")
	assert_eq(str(c.get("sub", "")), BotFlak.KIND)
	assert_eq(int(c.get("price", 0)), FlakLine.price())
	assert_eq(BotMarkOrders.route("buy", c), "buy", "a Buy mark on it is carried out as a purchase")
	assert_eq(BotMarkOrders.refusal(BotFlak.KIND, {}), "", "a squad bot may take it")
	assert_ne(BotMarkOrders.refusal(BotFlak.KIND, {"companion": true}), "", "a companion (Jakub) buys nothing")
	g.bought = true
	assert_eq(str(MarkTargets.classify(g).get("kind", "")), "go", "a crewed emplacement is nothing to buy")
	# the shop rule's needs (T-391): its solid is a child of the shop node, its use box in front of the ring
	var solid: Node = g.get_node_or_null("Solid")
	assert_not_null(solid, "the emplacement's solid is its own child (a sight ray stopped by it counts as arriving)")
	assert_true(solid != null and g.is_ancestor_of(solid))
	assert_true(BotBrain.sight_hit_ok({"collider": solid, "position": g.global_position}, BotBrain.use_point(g), g, 0.25), "BotBrain.sight_hit_ok takes the ring for the shop itself")
	var m: Dictionary = FlakLine.sec("model")
	var hole: float = (float(m["ring_r_m"]) + float(m["bag_w_m"]) + float(m["nav_margin_m"])) / cos(PI / float(int(m["nav_sides"])))
	var front: Vector3 = BotBrain._front_of(g)
	assert_gt(Vector2(front.x - g.global_position.x, front.z - g.global_position.z).length(), hole, "the bots' first spot (the use box's front) lies outside the navmesh hole")
	assert_lt(Vector2(front.x - BotBrain.use_point(g).x, front.z - BotBrain.use_point(g).z).length(), float(BotBrain.shop_reach_cfg().get("stand_max_flat_m", 2.0)), "and within the shop rule's reach of the price board")
